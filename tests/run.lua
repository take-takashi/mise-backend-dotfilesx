package.path = table.concat({
    "./lib/?.lua",
    "./lib/?/init.lua",
    "./tests/?.lua",
    package.path,
}, ";")

local suites = {
    "unit.core_test",
}

local passed = 0
local failed = 0

for _, suite_name in ipairs(suites) do
    local suite = require(suite_name)
    for test_name, test_fn in pairs(suite) do
        local ok, err = pcall(test_fn)
        if ok then
            passed = passed + 1
            print("ok " .. suite_name .. "." .. test_name)
        else
            failed = failed + 1
            io.stderr:write("not ok " .. suite_name .. "." .. test_name .. "\n")
            io.stderr:write(tostring(err) .. "\n")
        end
    end
end

print(string.format("%d passed, %d failed", passed, failed))

if failed > 0 then
    os.exit(1)
end

