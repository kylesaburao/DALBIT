--!strict
-- Offline tests for the glowsticks Tool's pure parts: ClubStickToolRules (studio/club/ClubStickToolRules.luau: a set
-- call's act, whether the sticks are held), ClubNames' Tool and Module names, and the Kit gear names the Tool carries
-- (Kit.Food.Tools.GearAttribute and GearDance, which the food hotbar's ToolRules.isGear reads). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/sticktool.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim
-- (beside this test) loads Kit behind those stubs.
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
-- Not covered: ClubStickTool's runtime (the Tool, its equip events, the respawn), which needs the place.
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local Rules = require("../ClubStickToolRules")
local ClubNames = require("../client/ClubNames")

local ACT = Rules.ACT

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: any, b: any, what: string)
	assert(a == b, what .. ": expected " .. tostring(b) .. ", got " .. tostring(a))
end

local function nonEmpty(s: any, what: string)
	assert(type(s) == "string" and s ~= "", what .. " is a non-empty string")
end

test("act: on equips a Tool not in hand on a living character", function()
	eq(Rules.act(true, false, true), ACT.Equip, "want, not in hand, alive")
end)

test("act: on with no living character does nothing", function()
	eq(Rules.act(true, false, false), ACT.None, "want, not in hand, dead")
end)

test("act: on with the Tool already in hand does nothing", function()
	eq(Rules.act(true, true, true), ACT.None, "want, in hand, alive")
	eq(Rules.act(true, true, false), ACT.None, "want, in hand, dead")
end)

test("act: off unequips only when this Tool is in hand", function()
	eq(Rules.act(false, true, true), ACT.Unequip, "off, in hand, alive")
	eq(Rules.act(false, true, false), ACT.Unequip, "off, in hand, dead")
	eq(Rules.act(false, false, true), ACT.None, "off, not in hand (another tool may be), alive")
	eq(Rules.act(false, false, false), ACT.None, "off, not in hand, dead")
end)

test("held: in hand and alive only", function()
	eq(Rules.held(true, true), true, "in hand, alive")
	eq(Rules.held(true, false), false, "in hand, dead")
	eq(Rules.held(false, true), false, "not in hand, alive")
	eq(Rules.held(false, false), false, "not in hand, dead")
end)

test("ACT: three distinct acts, frozen", function()
	assert(table.isfrozen(ACT), "ACT is frozen")
	assert(ACT.Equip ~= ACT.Unequip and ACT.Equip ~= ACT.None and ACT.Unequip ~= ACT.None, "acts are distinct")
end)

test("ClubNames: the Tool's and the module's names", function()
	assert(table.isfrozen(ClubNames.Tool), "ClubNames.Tool is frozen")
	assert(table.isfrozen(ClubNames.Module), "ClubNames.Module is frozen")
	nonEmpty(ClubNames.Tool.Glowsticks, "ClubNames.Tool.Glowsticks")
	nonEmpty(ClubNames.Module.ClubStickTool, "ClubNames.Module.ClubStickTool")
end)

test("Kit: the gear attribute and the DANCE gear value", function()
	nonEmpty(Kit.Food.Tools.GearAttribute, "Kit.Food.Tools.GearAttribute")
	nonEmpty(Kit.Food.Tools.GearDance, "Kit.Food.Tools.GearDance")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("sticktool: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
