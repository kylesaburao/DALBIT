--!strict
-- Offline tests for the STAFF panel's build version (the pure module studio/sky/client/VersionText.luau): the header
-- text from a good value, with surrounding whitespace and the file's trailing newline, and nil for a missing, empty or
-- malformed one (a wrong sha length, non-hex, a non-numeric count, extra fields). The word and values are the tests'
-- own. Run from the repo root:
--     luau studio/sky/tests/versiontext.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local VersionText = require("../client/VersionText")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ...unknown)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: unknown, expected: unknown, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- the tests' own word and values
local WORD = "w-build"
local GOOD = "3419 a67615f8"
local SHOWN = WORD .. " 3419" .. VersionText.GAP .. "a67615f8"

test("a good value: the word, the count, the gap and the sha8", function()
	eq(VersionText.header(GOOD, WORD), SHOWN, "good")
	eq(VersionText.header("7 ABCDEF01", WORD), WORD .. " 7" .. VersionText.GAP .. "ABCDEF01", "capital hex")
end)

test("extra whitespace: trimmed, and the fields' gap may be any whitespace", function()
	eq(VersionText.header(GOOD .. "\n", WORD), SHOWN, "trailing newline")
	eq(VersionText.header("  \t3419   a67615f8 \r\n", WORD), SHOWN, "spaces, tabs and CRLF")
	eq(VersionText.header("3419\ta67615f8", WORD), SHOWN, "a tab between")
end)

test("missing or empty: nil", function()
	eq(VersionText.header(nil, WORD), nil, "nil")
	eq(VersionText.header("", WORD), nil, "empty")
	eq(VersionText.header(" \n\t ", WORD), nil, "whitespace only")
end)

test("a wrong sha length: nil", function()
	eq(VersionText.header("3419 a67615f", WORD), nil, "7 characters")
	eq(VersionText.header("3419 a67615f8a", WORD), nil, "9 characters")
	eq(VersionText.header("3419 a67615f8a67615f8a67615f8a67615f8a67615f8", WORD), nil, "a full sha")
end)

test("a non-hex sha: nil", function()
	eq(VersionText.header("3419 a67615g8", WORD), nil, "g")
	eq(VersionText.header("3419 a676-5f8", WORD), nil, "a dash")
end)

test("a non-numeric count: nil", function()
	eq(VersionText.header("34x9 a67615f8", WORD), nil, "a letter")
	eq(VersionText.header("-3419 a67615f8", WORD), nil, "a sign")
	eq(VersionText.header("3.5 a67615f8", WORD), nil, "a decimal")
	eq(VersionText.header("a67615f8", WORD), nil, "no count")
end)

test("extra fields: nil", function()
	eq(VersionText.header("3419 a67615f8 main", WORD), nil, "a third field")
	eq(VersionText.header("3419 a67615f8\n3420 b67615f8", WORD), nil, "a second line")
	eq(VersionText.header("v 3419 a67615f8", WORD), nil, "a leading field")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
