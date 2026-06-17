local core = require("dotfilesx.core")

local M = {}

-- mise/vfox だけで足りない処理は外部コマンドへ fallback する。
-- 文字列 command しか使えない環境でも危険な shell 展開を避けるため、入力値は必ず quote する。
local function read_all(handle)
    local output = handle:read("*a")
    local ok, _, status = handle:close()
    return output, ok, status
end

local function quote(value)
    return "'" .. tostring(value):gsub("'", "'\\''") .. "'"
end

local function command_exists(name)
    local _, ok = read_all(io.popen("command -v " .. quote(name) .. " >/dev/null 2>&1"))
    return ok == true
end

local function require_command(name)
    if not command_exists(name) then
        error("required command not found: " .. name)
    end
end

local function exec(command)
    local output, ok, status = read_all(io.popen(command .. " 2>&1"))
    if ok ~= true then
        error("command failed with status " .. tostring(status) .. ": " .. output)
    end
    return output
end

local function trim(value)
    return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function decode_tag_names(body)
    local json = require("json")
    local data = json.decode(body)
    local names = {}

    for _, item in ipairs(data or {}) do
        if type(item) == "table" and type(item.name) == "string" then
            table.insert(names, item.name)
        end
    end

    return names
end

-- curl は body と HTTP status を同じ stdout に返すため、GitHub の JSON message を拾って原因を補足する。
local function github_response_detail(body)
    if body and body ~= "" then
        local message = body:match('"message"%s*:%s*"([^"]+)"')
        if message then
            return ": " .. message
        end
    end
    return ""
end

-- list_versions 用の GitHub API エラーは、repository 不存在と rate limit が分かる文言にする。
local function github_api_error(status, body, repo)
    local detail = github_response_detail(body)

    if status == "404" then
        error("GitHub repository not found or inaccessible: " .. repo.full_name .. detail)
    elseif status == "403" then
        error("GitHub API rate limited or forbidden for " .. repo.full_name .. detail)
    end

    error("GitHub API request failed with status " .. tostring(status) .. " for " .. repo.full_name .. detail)
end

-- install 用の archive 取得エラーは、tag 不存在と repository 不存在を同じ候補として扱う。
local function github_archive_error(status, repo, version)
    if status == "404" then
        error("failed to download tag archive for " .. repo.full_name .. "@" .. version .. ": tag not found or repository not found")
    elseif status == "403" then
        error("failed to download tag archive for " .. repo.full_name .. "@" .. version .. ": rate limited or forbidden")
    end

    error("failed to download tag archive for " .. repo.full_name .. "@" .. version .. " with status " .. tostring(status))
end

-- GitHub tags API は Link header ではなく page を増やして空配列まで取得する。
-- ここでは SemVer filter を行わず、API が返した tag 名をそのまま返す。
function M.list_tags(repo)
    require_command("curl")

    local tags = {}
    local page = 1

    while true do
        local url = "https://api.github.com/repos/"
            .. repo.owner
            .. "/"
            .. repo.name
            .. "/tags?per_page=100&page="
            .. tostring(page)
        local command = "curl -sSL -w '\\n%{http_code}' " .. quote(url)
        local output = exec(command)
        local body, status = output:match("^(.*)\n(%d%d%d)%s*$")
        body = body or output
        status = status or "000"

        if status ~= "200" then
            github_api_error(status, body, repo)
        end

        local names = decode_tag_names(body)
        if #names == 0 then
            break
        end

        for _, name in ipairs(names) do
            table.insert(tags, name)
        end

        page = page + 1
    end

    return tags
end

local function ensure_dir(path)
    require_command("mkdir")
    exec("mkdir -p " .. quote(path))
end

-- install_path 自体は削除しない。mise が渡した directory の中身だけを空にする。
local function clear_dir_contents(path)
    ensure_dir(path)
    require_command("find")
    require_command("rm")
    exec("find " .. quote(path) .. " -mindepth 1 -maxdepth 1 -exec rm -rf -- {} +")
end

-- archive は install_path へ直接展開せず、download_path 配下の一時ディレクトリで処理する。
local function make_temp_dir(base_path)
    require_command("mktemp")
    ensure_dir(base_path)
    return trim(exec("mktemp -d " .. quote(base_path .. "/dotfilesx.XXXXXX")))
end

-- 展開後の root directory が 1 つだけかを確認するため、直下の entry だけを列挙する。
local function entries(path)
    local handle = io.popen("find " .. quote(path) .. " -mindepth 1 -maxdepth 1 -print")
    local output, ok, status = read_all(handle)
    if ok ~= true then
        error("failed to list directory entries with status " .. tostring(status) .. ": " .. output)
    end

    local result = {}
    for line in output:gmatch("[^\n]+") do
        table.insert(result, line)
    end
    return result
end

-- dotfiles backend なので、`.config` や `.vimrc` などの隠しファイルも含めてコピーする。
local function copy_contents(source, destination)
    require_command("cp")
    ensure_dir(destination)
    exec("cp -a " .. quote(source .. "/.") .. " " .. quote(destination .. "/"))
end

-- path traversal 対策として、tar 展開前に archive 内の path を確認する。
local function validate_archive_entries(archive_path)
    local output = exec("tar -tzf " .. quote(archive_path))
    for entry in output:gmatch("[^\n]+") do
        if entry:sub(1, 1) == "/" or entry:find("../", 1, true) or entry:find("/../", 1, true) then
            error("archive contains unsafe path: " .. entry)
        end
    end
end

-- download、検証、展開、配置を一連の install 単位として扱う。
-- 失敗時は一時ディレクトリを掃除し、install_path へのコピーは最後にだけ行う。
function M.install_archive(repo, version, install_path, download_path)
    require_command("curl")
    require_command("tar")

    local temp_base = download_path
    if not temp_base or temp_base == "" then
        temp_base = os.getenv("TMPDIR") or "/tmp"
    end

    local temp_dir = make_temp_dir(temp_base)
    local archive_path = temp_dir .. "/archive.tar.gz"
    local archive_url = core.archive_url(repo, version)

    local download_command = "curl -sSL -w '\n%{http_code}' -o " .. quote(archive_path) .. " " .. quote(archive_url)
    local output = exec(download_command)
    local status = output:match("(%d%d%d)%s*$") or "000"
    if status ~= "200" then
        exec("rm -rf -- " .. quote(temp_dir))
        github_archive_error(status, repo, version)
    end

    local ok, err = pcall(validate_archive_entries, archive_path)
    if not ok then
        exec("rm -rf -- " .. quote(temp_dir))
        error(err)
    end

    local extract_dir = temp_dir .. "/extract"
    ensure_dir(extract_dir)
    ok, err = pcall(exec, "tar -xzf " .. quote(archive_path) .. " -C " .. quote(extract_dir))
    if not ok then
        exec("rm -rf -- " .. quote(temp_dir))
        error(err)
    end

    -- GitHub archive は通常 `repo-tag/` という単一 root を持つ。
    local roots = entries(extract_dir)
    if #roots ~= 1 then
        exec("rm -rf -- " .. quote(temp_dir))
        error("archive must contain exactly one root directory")
    end

    clear_dir_contents(install_path)
    copy_contents(roots[1], install_path)
    exec("rm -rf -- " .. quote(temp_dir))
end

-- backend_list_versions hook から呼ぶ入口。
function M.list_versions(tool)
    local repo = core.parse_repo(tool)
    return core.filter_versions(M.list_tags(repo))
end

-- backend_install hook から呼ぶ入口。
function M.install(tool, version, install_path, download_path)
    local repo = core.parse_repo(tool)
    local safe_version = core.validate_version(version)

    if not install_path or install_path == "" then
        error("install_path cannot be empty")
    end

    M.install_archive(repo, safe_version, install_path, download_path)
end

return M

