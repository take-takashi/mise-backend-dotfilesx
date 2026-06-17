local core = require("dotfilesx.core")

local function assert_equal(actual, expected, message)
    if actual ~= expected then
        error((message or "values are not equal") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end

local function assert_table_equal(actual, expected, message)
    assert_equal(#actual, #expected, message or "table lengths differ")
    for i, expected_value in ipairs(expected) do
        assert_equal(actual[i], expected_value, (message or "table values differ") .. " at index " .. i)
    end
end

local function assert_error_contains(fn, pattern)
    local ok, err = pcall(fn)
    if ok then
        error("expected error containing " .. pattern, 2)
    end
    if not tostring(err):find(pattern, 1, true) then
        error("expected error containing " .. pattern .. ", got " .. tostring(err), 2)
    end
end

local tests = {}

function tests.parse_repo_accepts_owner_repo()
    local repo = core.parse_repo("take-takashi/tmux-config")
    assert_equal(repo.owner, "take-takashi")
    assert_equal(repo.name, "tmux-config")
end

function tests.parse_repo_rejects_invalid_shapes()
    assert_error_contains(function()
        core.parse_repo("")
    end, "owner/repo")
    assert_error_contains(function()
        core.parse_repo("https://github.com/take-takashi/tmux-config")
    end, "owner/repo")
    assert_error_contains(function()
        core.parse_repo("take-takashi/tmux-config.git")
    end, ".git")
    assert_error_contains(function()
        core.parse_repo("take-takashi/tmux-config/extra")
    end, "owner/repo")
end

function tests.validate_version_accepts_safe_explicit_tags()
    assert_equal(core.validate_version("v1.2.3"), "v1.2.3")
    assert_equal(core.validate_version("release_2026-06-17"), "release_2026-06-17")
end

function tests.validate_version_rejects_unsafe_tags()
    assert_error_contains(function()
        core.validate_version("")
    end, "version")
    assert_error_contains(function()
        core.validate_version("feature/foo")
    end, "unsupported")
    assert_error_contains(function()
        core.validate_version("v1.2.3+build.1")
    end, "unsupported")
end

function tests.filter_versions_returns_stable_semver_only_sorted()
    local versions = core.filter_versions({
        "v2.0.0",
        "v1.10.0",
        "1.2.0",
        "v1.0.1",
        "v1.0.0-rc.1",
        "v1.0.0+build.1",
        "release-1.0.0",
    })

    assert_table_equal(versions, { "v1.0.1", "1.2.0", "v1.10.0", "v2.0.0" })
end

function tests.filter_versions_prefers_v_prefixed_duplicates()
    local versions = core.filter_versions({
        "1.2.3",
        "v1.2.3",
        "1.2.4",
        "v1.2.5",
    })

    assert_table_equal(versions, { "v1.2.3", "1.2.4", "v1.2.5" })
end

return tests

