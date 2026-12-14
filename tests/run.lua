-- tests/run.lua
-- A tiny test runner (no outside tools needed). From the repo root:   lua tests/run.lua
-- Exit code is non-zero when any test fails, so CI can use it.
local T = { passed = 0, failed = 0, failures = {} }

function T.test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        T.passed = T.passed + 1
    else
        T.failed = T.failed + 1
        T.failures[#T.failures + 1] = name .. "\n      " .. tostring(err)
    end
end

function T.eq(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message or "values differ", tostring(expected), tostring(actual)), 2)
    end
end

function T.truthy(value, message)
    if not value then error(message or "expected a true value", 2) end
end

function T.falsy(value, message)
    if value then error(message or "expected a false value", 2) end
end

function T.throws(fn, message)
    local ok = pcall(fn)
    if ok then error(message or "expected an error to be thrown", 2) end
end

local H = dofile("tests/helpers.lua")

local TEST_FILES = {
    "tests/test_settings.lua",
    "tests/test_log.lua",
    "tests/test_records.lua",
    "tests/test_classify.lua",
    "tests/test_format.lua",
    "tests/test_price.lua",
}

for _, path in ipairs(TEST_FILES) do
    dofile(path)(T, H)
end

print(string.format("%d passed, %d failed", T.passed, T.failed))
for _, failure in ipairs(T.failures) do print("  FAIL " .. failure) end
if T.failed > 0 then os.exit(1) end
