--!strict
-- Offline tests for the free mouse's rule: studio/player/client/HudModalRules.luau, which HudModal draws from. It fails
-- when a key held twice isn't freed by one release, when a release of a key that never held changes anything or isn't reported, or when
-- two keys don't hold independently. Run from the repo root:
--     luau studio/player/tests/hud_modal.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local HudModalRules = require("../client/HudModalRules")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

test("a new set is not free", function()
	eq(HudModalRules.isFree(HudModalRules.new()), false, "free")
end)

test("hold frees the mouse and release returns it", function()
	local h = HudModalRules.new()
	eq(HudModalRules.hold(h, "Work", true), true, "hold changed")
	eq(HudModalRules.isFree(h), true, "free held")
	eq(HudModalRules.hold(h, "Work", false), true, "release changed")
	eq(HudModalRules.isFree(h), false, "free released")
end)

test("a key held twice is freed by one release", function()
	local h = HudModalRules.new()
	HudModalRules.hold(h, "Work", true)
	eq(HudModalRules.hold(h, "Work", true), false, "second hold changed")
	HudModalRules.hold(h, "Work", false)
	eq(HudModalRules.isFree(h), false, "free after one release")
end)

test("a release of a key never held changes nothing and is reported", function()
	local h = HudModalRules.new()
	local changed, stray = HudModalRules.hold(h, "Work", false)
	eq(changed, false, "changed")
	eq(stray, true, "stray")
	eq(HudModalRules.isFree(h), false, "free")
end)

test("a stray release does not cancel another key's hold", function()
	local h = HudModalRules.new()
	HudModalRules.hold(h, "Work", true)
	HudModalRules.hold(h, "Menu", false)
	eq(HudModalRules.isFree(h), true, "still free")
end)

test("a held key's release is not stray", function()
	local h = HudModalRules.new()
	HudModalRules.hold(h, "Work", true)
	local _, stray = HudModalRules.hold(h, "Work", false)
	eq(stray, false, "stray")
end)

test("two keys hold independently", function()
	local h = HudModalRules.new()
	HudModalRules.hold(h, "Work", true)
	HudModalRules.hold(h, "Menu", true)
	eq(HudModalRules.hold(h, "Work", false), false, "first release changed")
	eq(HudModalRules.isFree(h), true, "free with Menu")
	eq(HudModalRules.hold(h, "Menu", false), true, "last release changed")
	eq(HudModalRules.isFree(h), false, "free after both")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hud_modal: " .. table.concat(failed, "; "))
end
