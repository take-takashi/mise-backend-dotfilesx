#!/usr/bin/env bash
set -euo pipefail

project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
repo="${DOTFILESX_FIXTURE_REPO:?DOTFILESX_FIXTURE_REPO is required}"
version="${DOTFILESX_FIXTURE_VERSION:?DOTFILESX_FIXTURE_VERSION is required}"
tool="dotfilesx:${repo}"

test_root="$(mktemp -d "${TMPDIR:-/tmp}/dotfilesx-integration.XXXXXX")"
cleanup() {
  rm -rf "${test_root}"
}
trap cleanup EXIT

export MISE_DATA_DIR="${test_root}/mise-data"
export MISE_CACHE_DIR="${test_root}/mise-cache"
export MISE_CONFIG_DIR="${test_root}/mise-config"

mkdir -p "${MISE_CONFIG_DIR}"
mise trust "${project_root}/mise.toml"

fixture_root="${test_root}/fixture/${repo##*/}-${version}"
mkdir -p "${fixture_root}/.config/dotfilesx"
printf 'fixture content\n' > "${fixture_root}/.config/dotfilesx/test.txt"
printf 'hidden fixture\n' > "${fixture_root}/.hidden"
archive_path="${test_root}/fixture.tar.gz"
tar -czf "${archive_path}" -C "${test_root}/fixture" "${repo##*/}-${version}"

fake_bin="${test_root}/bin"
mkdir -p "${fake_bin}"
cat > "${fake_bin}/curl" <<FAKE_CURL
#!/usr/bin/env bash
set -euo pipefail

archive_path='${archive_path}'
output=''
args=()
while [[ \$# -gt 0 ]]; do
  case "\$1" in
    -o)
      output="\$2"
      shift 2
      ;;
    *)
      args+=("\$1")
      shift
      ;;
  esac
done

url="\${args[\${#args[@]}-1]}"

if [[ "\${url}" == *'/tags?per_page=100&page=1' ]]; then
  cat <<'JSON'
[{"name":"v1.0.0"},{"name":"1.0.0"},{"name":"v1.2.0"},{"name":"v1.1.0-rc.1"},{"name":"not-semver"}]
JSON
  printf '\n200'
elif [[ "\${url}" == *'/tags?per_page=100&page=2' ]]; then
  printf '[]\n200'
elif [[ "\${url}" == *'/archive/refs/tags/${version}.tar.gz' ]]; then
  cp "\${archive_path}" "\${output}"
  printf '\n200'
else
  printf '{"message":"not found"}\n404'
fi
FAKE_CURL
chmod +x "${fake_bin}/curl"
export PATH="${fake_bin}:${PATH}"

mise plugin link --force dotfilesx "${project_root}"

versions="$(mise ls-remote "${tool}")"
printf '%s\n' "${versions}" | grep -Fx "v1.0.0" >/dev/null
printf '%s\n' "${versions}" | grep -Fx "v1.2.0" >/dev/null
if printf '%s\n' "${versions}" | grep -Fx "1.0.0" >/dev/null; then
  echo "expected v-prefixed duplicate to be preferred" >&2
  exit 1
fi
if printf '%s\n' "${versions}" | grep -Fx "v1.1.0-rc.1" >/dev/null; then
  echo "expected prerelease tags to be ignored by list_versions" >&2
  exit 1
fi

mise install "${tool}@${version}"

install_path="$(mise where "${tool}@${version}")"
test -f "${install_path}/.config/dotfilesx/test.txt"
test -f "${install_path}/.hidden"

echo "integration test passed: ${tool}@${version}"
