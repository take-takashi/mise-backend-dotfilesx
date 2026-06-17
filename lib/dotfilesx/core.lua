local M = {}

local function is_non_empty_string(value)
    return type(value) == "string" and value ~= ""
end

-- list_versions で扱う SemVer は安定版だけに限定する。
-- install では非 SemVer tag も許可するため、この parser は一覧取得専用の判定として使う。
local function parse_semver_tag(tag)
    if type(tag) ~= "string" then
        return nil
    end

    local major, minor, patch = tag:match("^v?(%d+)%.(%d+)%.(%d+)$")
    if not major then
        return nil
    end

    return {
        original = tag,
        key = tostring(tonumber(major)) .. "." .. tostring(tonumber(minor)) .. "." .. tostring(tonumber(patch)),
        major = tonumber(major),
        minor = tonumber(minor),
        patch = tonumber(patch),
        has_v = tag:sub(1, 1) == "v",
    }
end

-- mise から渡される ctx.tool は backend prefix を除いた tool 名である。
-- dotfilesx では、この値だけを GitHub repository 識別子として扱う。
function M.parse_repo(tool)
    if not is_non_empty_string(tool) then
        error("tool must be in owner/repo format")
    end

    if tool:match("%.git$") then
        error("tool must be in owner/repo format; .git suffix is unsupported")
    end

    local owner, repo = tool:match("^([A-Za-z0-9._-]+)/([A-Za-z0-9._-]+)$")
    if not owner or not repo then
        error("tool must be in owner/repo format")
    end

    return {
        owner = owner,
        name = repo,
        full_name = owner .. "/" .. repo,
    }
end

-- 明示 version は SemVer に限定しない。
-- ただし GitHub archive URL と fallback command に渡すため、安全な path segment だけを受け付ける。
function M.validate_version(version)
    if not is_non_empty_string(version) then
        error("version cannot be empty")
    end

    if not version:match("^[A-Za-z0-9._-]+$") then
        error("version contains unsupported characters")
    end

    return version
end

-- GitHub tag 一覧から latest 解決候補だけを作る。
-- 同じ SemVer を表す `1.2.3` と `v1.2.3` が両方ある場合は、推奨形式の `v` 付きを採用する。
function M.filter_versions(tags)
    local by_key = {}

    for _, tag in ipairs(tags or {}) do
        local parsed = parse_semver_tag(tag)
        if parsed then
            local current = by_key[parsed.key]
            if not current or (parsed.has_v and not current.has_v) then
                by_key[parsed.key] = parsed
            end
        end
    end

    local parsed_versions = {}
    for _, parsed in pairs(by_key) do
        table.insert(parsed_versions, parsed)
    end

    table.sort(parsed_versions, function(left, right)
        if left.major ~= right.major then
            return left.major < right.major
        end
        if left.minor ~= right.minor then
            return left.minor < right.minor
        end
        return left.patch < right.patch
    end)

    local versions = {}
    for _, parsed in ipairs(parsed_versions) do
        table.insert(versions, parsed.original)
    end

    return versions
end

-- install は GitHub が tag から自動生成する archive を直接取得する。
function M.archive_url(repo, version)
    return "https://github.com/" .. repo.owner .. "/" .. repo.name .. "/archive/refs/tags/" .. version .. ".tar.gz"
end

return M

