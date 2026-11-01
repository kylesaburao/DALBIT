-- Offline tests for the walla's pure rules (studio/sound/WallaRules.luau): a zone is known only as a key of the zones
-- table, a WallaLevel may be unset or a number, the level a value stands for is clamped to 0..1 with anything else at
-- the floor, and the volume runs from the floor at level 0 to full at level 1. Run from the repo root:
--     luau studio/sound/tests/wallarules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local WallaRules = require("../WallaRules")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- a stand-in for Kit.Sound.Walla's shape: the tests need only its form, not the game's values
local ZONES = { Near = "NearKey", Far = "FarKey" }
local FLOOR, FULL = 0.25, 0.75

test("the module is frozen", function()
	eq(table.isfrozen(WallaRules), true, "WallaRules frozen")
end)

test("a zone is known only as a key of the zones table", function()
	eq(WallaRules.isZone(ZONES, "Near"), true, "Near")
	eq(WallaRules.isZone(ZONES, "Far"), true, "Far")
	eq(WallaRules.isZone(ZONES, "NearKey"), false, "a sound key is not a zone")
	eq(WallaRules.isZone(ZONES, ""), false, "empty")
	eq(WallaRules.isZone({}, "Near"), false, "no zones")
end)

test("a WallaLevel may be unset or a number", function()
	eq(WallaRules.isLevel(nil), true, "nil")
	eq(WallaRules.isLevel(0.5), true, "a number")
	eq(WallaRules.isLevel(-3), true, "a number out of range")
	eq(WallaRules.isLevel("0.5"), false, "a string")
	eq(WallaRules.isLevel(true), false, "a boolean")
	eq(WallaRules.isLevel({}), false, "a table")
end)

test("a number is clamped to 0..1", function()
	eq(WallaRules.level(0), 0, "0")
	eq(WallaRules.level(0.4), 0.4, "inside")
	eq(WallaRules.level(1), 1, "1")
	eq(WallaRules.level(-0.5), 0, "below")
	eq(WallaRules.level(7), 1, "above")
	eq(WallaRules.level(math.huge), 1, "inf")
	eq(WallaRules.level(-math.huge), 0, "-inf")
end)

test("anything but a number stands for the floor, level 0", function()
	eq(WallaRules.level(nil), 0, "nil")
	eq(WallaRules.level("1"), 0, "a string")
	eq(WallaRules.level(true), 0, "a boolean")
	eq(WallaRules.level(0 / 0), 0, "NaN")
end)

test("the volume runs from the floor at level 0 to full at level 1", function()
	eq(WallaRules.volume(0, FLOOR, FULL), FLOOR, "level 0")
	eq(WallaRules.volume(1, FLOOR, FULL), FULL, "level 1")
	eq(WallaRules.volume(0.5, FLOOR, FULL), (FLOOR + FULL) / 2, "level 0.5")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("wallarules: " .. table.concat(failed, ", "))
end
