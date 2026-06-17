package.path = table.concat({
    RUNTIME.pluginDirPath .. "/lib/?.lua",
    RUNTIME.pluginDirPath .. "/lib/?/init.lua",
    package.path,
}, ";")

-- Hook 側は mise の ctx を受け取り、実処理は lib に寄せる。
function PLUGIN:BackendListVersions(ctx)
    local github = require("dotfilesx.github")
    return {
        versions = github.list_versions(ctx.tool),
    }
end

