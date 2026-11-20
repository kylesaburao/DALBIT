--!strict
-- Offline tests for the sky cars' collision groups and the walk out of a seat (ServerScriptService.DalbitSkyCar:
-- SkyCarBodyGroups and SkyCarLeave; brief 69 item 73, brief 75) with the real Kit.SkyCar.Bodies. They catch:
--   - the groups: an underside part not in the collision hull, so it would never collide at all; the belly shell, a
--     nozzle, a leg strut or a pad left out of the underside, so a person under it could hold the car up; the cabin floor
--     out of the default group, so a rider could fall through it; a dome, spine, hoop or door part outside the interior;
--     two groups sharing a name or a group left unregistered; the underside meeting a character, leaving or not; the
--     interior meeting a leaving character, or kept from an ordinary one (other characters' collisions unchanged);
--   - the window: a character sent back before LeaveWindow, kept past it once clear, or sent back while it still
--     overlaps the interior; a recheck that waits other than LeaveRecheck; the box test calling a box inside when it is
--     clear along any one axis, or clear when it overlaps.
-- Kit comes in as source text with the stubs' host (studio/npc/tests/kitload.luau loads it). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_bodies.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Plan = require("../../../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local SkyCarNames = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarVec = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")
local SkyCarBodyGroups = require("../SkyCarBodyGroups")
local SkyCarLeave = require("../SkyCarLeave")

local B = Kit.SkyCar.Bodies
local G: SkyCarBodyGroups.Groups = B.Groups
local PART = SkyCarNames.Part
local v = SkyCarVec.new

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

-- whether the rules keep groups a and b apart
local function apart(a: string, b: string): boolean
	for _, rule in SkyCarBodyGroups.rules(G) do
		if ((rule.a == a and rule.b == b) or (rule.a == b and rule.b == a)) and not rule.collide then
			return true
		end
	end
	return false
end

-- ---------------------------------------------------------------- the groups

test("the underside is the shell, every nozzle, every leg strut and pad, all in the collision hull", function()
	local hull: { [string]: boolean } = {}
	for _, name in SkyCarNames.Hull do
		hull[name] = true
	end
	for _, name in SkyCarBodyGroups.Underside do
		check(hull[name] == true, name .. " is underside but not in the collision hull")
		check(SkyCarBodyGroups.groupOf(name, G) == G.Underside, name .. " is not in the underside group")
	end
	local want = { PART.Body.Shell }
	for _, group in { PART.Pods, PART.Cruise } do
		for _, t in group do
			table.insert(want, t.Nozzle)
		end
	end
	for _, l in PART.Legs do
		table.insert(want, l.Strut)
		table.insert(want, l.Pad)
	end
	for _, name in want do
		check(SkyCarBodyGroups.groupOf(name, G) == G.Underside, name .. " is not underside")
	end
end)

test("the cabin floor stays default; the dome and the doors are interior; every other hull part has a group", function()
	check(SkyCarBodyGroups.groupOf(PART.Body.Floor, G) == nil, "the cabin floor left the default group")
	local body = PART.Body
	for _, name in { body.Dome, body.Spine, body.Hoops } do
		check(SkyCarBodyGroups.groupOf(name, G) == G.Interior, name .. " is not interior")
	end
	for _, d in PART.Doors do
		check(SkyCarBodyGroups.groupOf(d.Panel, G) == G.Interior, d.Panel .. " is not interior")
		check(SkyCarBodyGroups.groupOf(d.Glass, G) == G.Interior, d.Glass .. " is not interior")
	end
	for _, name in SkyCarNames.Hull do
		check(name == body.Floor or SkyCarBodyGroups.groupOf(name, G) ~= nil, name .. " has no group")
	end
end)

test(
	"the groups are distinct and registered, and only the pairs brief 69 item 73 and brief 75 name are apart",
	function()
		local seen: { [string]: boolean } = {}
		for _, name in SkyCarBodyGroups.order(G) do
			check(not seen[name], name .. " registered twice")
			seen[name] = true
		end
		for _, name in { G.Underside, G.Interior, G.Characters, G.Leaving } do
			check(seen[name] == true, name .. " is a group but never registered")
		end
		for _, rule in SkyCarBodyGroups.rules(G) do
			check(seen[rule.a] == true and seen[rule.b] == true, "a rule names an unregistered group")
		end
		check(apart(G.Underside, G.Characters), "the underside meets characters")
		check(apart(G.Underside, G.Leaving), "the underside meets a leaving character")
		check(apart(G.Interior, G.Leaving), "the interior meets a leaving character")
		check(not apart(G.Interior, G.Characters), "the interior no longer meets other characters")
		check(not apart(G.Characters, G.Leaving), "a leaving character no longer meets other characters")
	end
)

-- ---------------------------------------------------------------- the window

test("a leaver goes back only after the window and only once clear, rechecked at LeaveRecheck", function()
	check(B.LeaveWindow > 0 and B.LeaveRecheck > 0, "the window or the recheck is not positive")
	local half = B.LeaveWindow / 2
	check(SkyCarLeave.after(0, true, B) == B.LeaveWindow, "a fresh leaver doesn't wait the whole window")
	check(SkyCarLeave.after(half, true, B) == B.LeaveWindow - half, "mid-window it doesn't wait the rest")
	check(SkyCarLeave.after(B.LeaveWindow, true, B) == nil, "clear at the window's end, it isn't sent back")
	check(SkyCarLeave.after(B.LeaveWindow, false, B) == B.LeaveRecheck, "still inside, it isn't rechecked")
	check(SkyCarLeave.after(B.LeaveWindow * 3, false, B) == B.LeaveRecheck, "still inside later, it snaps back")
end)

test("the clear check: a box overlapping a part is inside; one clear along any single axis is not", function()
	local half, reach = v(2, 3, 4), v(1, 1, 1)
	check(SkyCarLeave.inside(v(0, 0, 0), half, reach), "a box at the part's centre is clear")
	check(SkyCarLeave.inside(v(2.5, -3.5, 4.5), half, reach), "an overlapping box at a corner is clear")
	for _, at in { v(3.5, 0, 0), v(0, -4.5, 0), v(0, 0, 5.5), v(3, 0, 0) } do
		check(
			not SkyCarLeave.inside(at, half, reach),
			string.format("a box clear at %g %g %g is inside", at.x, at.y, at.z)
		)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_bodies: " .. table.concat(failed, ", "))
end
