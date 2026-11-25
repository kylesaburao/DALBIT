--!strict
-- Offline tests for brief 85's skeleton of the show coordination layer (studio/club/client/Show/Coord): every module
-- loads and each stub raises CoordStub's one message until its package is built; every names table is frozen with
-- distinct values, the sections hold every laser score phase, and the layers are the rig families' own names;
-- Kit.ShowCoord's flags ship off (the landing light and the pattern slot), its landing light is at least 60 degrees
-- wide on the user's budget of 64, its orders are keyed by Kit.ShowVenues ids and its ring sort keys are CoordNames';
-- the test pattern uses only CoordNames' names, plays no between, and holds every layer still in REDUCE MOTION.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_skeleton.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit from them. It prints one line per test and ends with the totals; it exits with an error when a test fails.
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordStub = require("../../client/Show/Coord/CoordStub")
local CoordTestPattern = require("../../client/Show/Coord/CoordTestPattern")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local FixtureOrders = require("../../client/Show/Coord/FixtureOrders")
local HeadLooks = require("../../client/Show/Coord/HeadLooks")
local LandingLights = require("../../client/Show/Coord/LandingLights")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local MovePlan = require("../../client/Show/Coord/MovePlan")
local PatternSlot = require("../../client/Show/Coord/PatternSlot")
local PhaseRule = require("../../client/Show/Coord/PhaseRule")
local RigFamilies = require("../../client/RigFamilies")
local SongGrid = require("../../client/Show/Coord/SongGrid")
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

-- the user's budget of shadowed landing lights, and the narrowest landing light that moves smoothly (brief 85)
local LANDING_BUDGET = 64
local LANDING_MIN_ANGLE = 60

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

-- true when calling fn raises CoordStub's message
local function stubs(fn: () -> ()): boolean
	local ok: boolean, err: unknown = pcall(fn)
	return not ok and string.find(tostring(err), CoordStub.Message, 1, true) ~= nil
end

-- true when t is frozen and its values are distinct
local function distinctFrozen<V>(t: { [string]: V }): boolean
	if not table.isfrozen(t) then
		return false
	end
	local seen: { [V]: boolean } = {}
	for _, v in t do
		if seen[v] then
			return false
		end
		seen[v] = true
	end
	return true
end

-- true when v is one of t's values
local function has<V>(t: { [string]: V }, v: unknown): boolean
	for _, x in t do
		if x == v then
			return true
		end
	end
	return false
end

-- names ------------------------------------------------------------------------------------------------------------

check(table.isfrozen(CoordNames), "CoordNames is frozen")
local function namesOk<V>(key: string, names: { [string]: V })
	check(distinctFrozen(names), "CoordNames." .. key .. " is frozen with distinct values")
end
namesOk("Section", CoordNames.Section)
namesOk("Layer", CoordNames.Layer)
namesOk("Role", CoordNames.Role)
namesOk("Order", CoordNames.Order)
namesOk("Rule", CoordNames.Rule)
namesOk("PointerMode", CoordNames.PointerMode)
namesOk("Parity", CoordNames.Parity)
namesOk("Move", CoordNames.Move)
namesOk("HeadLook", CoordNames.HeadLook)
namesOk("SortKey", CoordNames.SortKey)
do
	local all = true
	for _, phase in LaserNames.Phase do
		all = all and has(CoordNames.Section, phase)
	end
	check(all, "CoordNames.Section holds every LaserNames.Phase")
	check(
		has(RigFamilies.Name, CoordNames.Layer.Lasers)
			and has(RigFamilies.Name, CoordNames.Layer.Heads)
			and has(RigFamilies.Name, CoordNames.Layer.Strobes)
			and has(RigFamilies.Name, CoordNames.Layer.Wash)
			and has(RigFamilies.Name, CoordNames.Layer.Led)
			and not has(RigFamilies.Name, CoordNames.Layer.Landing),
		"CoordNames.Layer's fixture layers are RigFamilies' names; Landing is its own"
	)
end

-- stubs ------------------------------------------------------------------------------------------------------------

do
	local origin = { x = 0, y = 0, z = 0 }
	local anchors: CoordTypes.Anchors = { dj = origin, centre = origin, mirrorNormal = origin }
	local map = { trackKey = "", bars = {}, starts = {}, endBeat = 0, dropBeats = {} }
	local calls: { () -> () } = {
		function()
			SongGrid.build(map, { BarBeats = 1, PhraseBeats = 1, StepBeats = 1 })
		end,
		function()
			FixtureOrders.build("", {}, anchors, {})
		end,
		function()
			PhaseRule.place({ kind = CoordNames.Rule.Unison }, 0, 1, 1)
		end,
		function()
			HeadLooks.build("", {}, anchors, {})
		end,
		function()
			MovePlan.decide({}, {}, {}, CoordNames.Move.Sweep, 1, 0, 1)
		end,
		function()
			LandingLights.pick({}, 0, origin, 0, LandingLights.newPick(0))
		end,
		function()
			PatternSlot.variant(CoordTestPattern.build({}, 0), 0)
		end,
	}
	local all = true
	for _, fn in calls do
		all = all and stubs(fn)
	end
	check(all, "every package stub raises CoordStub's message")
end

-- Kit.ShowCoord ----------------------------------------------------------------------------------------------------

local tuning: CoordTypes.Tuning = Kit.ShowCoord
check(tuning.Landing.Enabled == false, "Kit.ShowCoord.Landing.Enabled ships off (brief 85 item 12)")
check(tuning.Pattern.Enabled == false, "Kit.ShowCoord.Pattern.Enabled ships off")
check(tuning.Landing.Angle >= LANDING_MIN_ANGLE, "the landing light is at least 60 degrees wide")
check(tuning.Landing.Budget == LANDING_BUDGET, "the landing light's budget is the user's 64")
check(
	tuning.Landing.Brightness > 0 and tuning.Landing.Brightness <= tuning.Landing.BrightnessMax,
	"the landing light's brightness is within its cap"
)
check(
	tuning.Landing.DrawnPoolTone > 0 and tuning.Landing.DrawnPoolTone < 1,
	"a spot beyond the budget keeps a toned-down drawn pool"
)
check(tuning.Grid.StepBeats > 0 and 1 / tuning.Grid.StepBeats % 1 == 0, "the finest step is a whole fraction of a beat")
do
	local ids: { [string]: boolean } = {}
	for _, venue in Kit.ShowVenues do
		ids[venue.Id] = true
	end
	local keyed, sorted = true, true
	for id, rules in tuning.Orders do
		keyed = keyed and ids[id] == true
		local ring = rules.RingSort
		if ring ~= nil then
			for _, key in ring do
				sorted = sorted and has(CoordNames.SortKey, key)
			end
		end
	end
	check(keyed, "Kit.ShowCoord.Orders is keyed by Kit.ShowVenues ids")
	check(sorted, "Kit.ShowCoord's ring sort keys are CoordNames.SortKey values")
end

-- the test pattern -------------------------------------------------------------------------------------------------

do
	local venues = { Kit.ShowVenues.eclipse.Id, Kit.ShowVenues.hanmadang.Id }
	local pattern = CoordTestPattern.build(venues, tuning.Landing.Brightness)
	local named, between, stillReduced, everyVenue = true, false, true, true
	for _, entry in pattern.entries do
		named = named and has(CoordNames.Section, entry.section)
		between = between or entry.section == CoordNames.Section.Between
		for _, venue in venues do
			local plan = entry.venues[venue]
			everyVenue = everyVenue and plan ~= nil
			if plan ~= nil then
				for _, stage in plan.stages do
					for _, p in stage.plans do
						named = named and has(CoordNames.Layer, p.layer) and has(CoordNames.Role, p.role)
					end
				end
				for _, stage in plan.reduced do
					for _, p in stage.plans do
						stillReduced = stillReduced and p.role == CoordNames.Role.Hold and p.grid == nil
					end
				end
			end
		end
	end
	check(named, "the test pattern uses only CoordNames' sections, layers and roles")
	check(not between, "the test pattern plays no between")
	check(everyVenue, "the test pattern has a plan for every venue it is built for")
	check(stillReduced, "the test pattern's REDUCE MOTION form holds every layer still")
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_skeleton: " .. failed .. " failed")
end
