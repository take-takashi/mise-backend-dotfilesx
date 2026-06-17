package.path = table.concat({
    RUNTIME.pluginDirPath .. "/lib/?.lua",
    RUNTIME.pluginDirPath .. "/lib/?/init.lua",
    package.path,
}, ";")

-- install では、明示 version を GitHub tag として直接扱う。
function PLUGIN:BackendInstall(ctx)
    local github = require("dotfilesx.github")
    github.install(ctx.tool, ctx.version, ctx.install_path, ctx.download_path)
    return {}
end

