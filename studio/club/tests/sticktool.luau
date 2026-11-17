--!strict
-- Offline tests for the glowsticks Tool's pure parts: ClubStickToolRules (studio/club/ClubStickToolRules.luau: a set
-- call's act, whether the sticks are held), ToolFlip's step at most once per Kit.Emotes.SticksGap, driven here through
-- bursts of flips as ClubStickTool's sync and its waiting look use it,, ClubNames' Tool and Module names, and the Kit
-- gear names the Tool carries (Kit.Food.Tools.GearAttribute and GearDance, which the food hotbar's ToolRules.isGear
-- reads). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/sticktool.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim
-- (beside this test) loads Kit behind those stubs.
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
-- Not covered: ClubStickTool's runtime (the Tool, its equip events, the respawn), which needs the place.
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local Rules = require("../ClubStickToolRules")
local ToolFlip = require("../../services/ServerScriptService/DalbitFood/ToolFlip")
local ClubNames = require("../client/ClubNames")

local ACT = Rules.ACT
local STEP = ToolFlip.STEP
local GAP = Kit.Emotes.SticksGap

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

test("flip: the state already told does nothing", function()
	eq((ToolFlip.flip(true, true, 0, GAP / 2, GAP, false)), STEP.None, "on, told on")
	eq((ToolFlip.flip(false, false, nil, 0, GAP, false)), STEP.None, "off, never told")
end)

test("flip: the first change and one a gap after the last apply at once", function()
	eq((ToolFlip.flip(true, false, nil, 0, GAP, false)), STEP.Apply, "never told")
	eq((ToolFlip.flip(false, true, 10, 10 + GAP, GAP, false)), STEP.Apply, "a gap after")
end)

test("flip: a change within the gap waits out the rest of it, once", function()
	local step, wait = ToolFlip.flip(false, true, 10, 10 + GAP / 4, GAP, false)
	eq(step, STEP.Wait, "within the gap")
	assert(math.abs(wait - GAP * 3 / 4) < 1e-9, "waits the rest of the gap, got " .. tostring(wait))
	eq((ToolFlip.flip(false, true, 10, 10 + GAP / 2, GAP, true)), STEP.None, "a look is due already")
end)

-- ClubStickTool's sync and its waiting look over a list of flips ({ at, want }, in time order): returns the state told
-- last, how many times it was told, and the times between tells
local function burst(flips: { { at: number, want: boolean } }): (boolean, number, { number })
	local told, toldAt, tells, apart = false, nil :: number?, 0, {}
	local want, due = false, nil :: number?
	local function look(now: number)
		local step, wait = ToolFlip.flip(want, told, toldAt, now, GAP, due ~= nil)
		if step == STEP.Apply then
			if toldAt ~= nil then
				table.insert(apart, now - toldAt)
			end
			told, toldAt, tells = want, now, tells + 1
		elseif step == STEP.Wait then
			due = now + wait
		end
	end
	for _, f in flips do
		while due ~= nil and due <= f.at do
			local at = due
			due = nil
			look(at)
		end
		want = f.want
		look(f.at)
	end
	while due ~= nil do
		local at = due
		due = nil
		look(at)
	end
	return told, tells, apart
end

-- a burst of n flips each `step` seconds apart, starting on
local function flips(n: number, step: number): { { at: number, want: boolean } }
	local out = {}
	for i = 1, n do
		table.insert(out, { at = (i - 1) * step, want = i % 2 == 1 })
	end
	return out
end

test("flip: a burst ending on ends on, a burst ending off ends off", function()
	local fast = GAP / 10
	eq((burst(flips(9, fast))), true, "nine flips, the last on")
	eq((burst(flips(10, fast))), false, "ten flips, the last off")
	eq((burst(flips(2, fast))), false, "on then off within the gap")
end)

test("flip: a burst is told at most once per gap", function()
	local _, tells, apart = burst(flips(40, GAP / 10))
	assert(tells >= 2 and tells <= 40, "told a few times, got " .. tells)
	for _, dt in apart do
		assert(dt >= GAP - 1e-9, "tells a gap apart at least, got " .. dt)
	end
end)

test("flip: flips a gap apart are each told", function()
	local _, tells = burst(flips(5, GAP))
	eq(tells, 5, "each of five flips a gap apart")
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

test("Kit: the glowsticks' gap is a positive number of seconds", function()
	assert(type(GAP) == "number" and GAP > 0, "Kit.Emotes.SticksGap is positive")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("sticktool: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
