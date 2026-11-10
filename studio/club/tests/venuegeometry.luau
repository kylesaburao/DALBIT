--!strict
-- Offline tests for a venue plan's crowd geometry in the plan's own shape (studio/club/VenueGeometry.luau, brief 42
-- answers 143 and 144). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/venuegeometry.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau in as `...`; KitShim (beside this test) loads Kit
-- behind those stubs. It checks:
--   - fromPlan on a small plan-shaped table: the sets in order, each Facing in radians, the walk band, a turned
--     exclusion as the plan-aligned box holding it, gate keys resolved at the floor's height, Zone { Min, Max } as
--     { min, max }; an unknown gate key and a malformed set or walk band are refused with their reasons;
--   - walk: an entry's own Lane and Step pass through, the shares derive the two, and an entry with neither, or a
--     geometry with no set of two stands, is refused;
--   - the real stadium (Kit.ShowVenues.hanmadang over the real SeoulPlan, as VenueStage reads it): its geometry reads
--     (every set and stand, entrance and exit, each exclusion a box), each set's Facing agrees with the Stadium
--     section's djSets yaw, every gate is its entrance record raised by Root.z, the derived Lane and Step are the
--     rule's numbers and every walk between the sets keeps to the walk band; and the stage's whole data path runs with
--     no warning: the venue (ClubLifeVenue.new), the crowd
--     (VenueRun.crowd), the cast in SeoulLookData's DJ looks, the DJs' data (VenueRun.djs) and a VenueDjs runner on
--     fake adapters.
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local SeoulPlan = require("../../context/SeoulPlan")
local SeoulLookData = require("../SeoulLookData")
local ClubNames = require("../client/ClubNames")
local VenueNames = require("../client/VenueNames")
local KeyedRandom = require("../client/Show/KeyedRandom")
local ClubSpots = require("../../npc/ClubSpots")
local Venue = require("../ClubLifeVenue")
local DjRotation = require("../DjRotation")
local VenueDjs = require("../VenueDjs")
local VenueGeometry = require("../VenueGeometry")
local VenueRun = require("../VenueRun")

type Point = VenueRun.Point

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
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
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function near(a: number, b: number, what: string, eps: number?)
	if math.abs(a - b) > (eps or 1e-6) then
		error(string.format("%s: expected %.6f, got %.6f", what, b, a), 2)
	end
end

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local function contains(s: string?, part: string): boolean
	return s ~= nil and string.find(s, part, 1, true) ~= nil
end

-- the plan's three-place rounding (seoul_plan.py's PRECISION), the tolerance its rounded points meet
local PLAN_EPS = 2e-3
local TAU = 2 * math.pi
local HANMADANG = Kit.ShowVenues.hanmadang
local GEO = HANMADANG.Geometry

-- the angle in (-pi, pi] equal to d round the circle
local function wrap(d: number): number
	d = d % TAU
	if d > math.pi then
		d -= TAU
	end
	return d
end

local function radius(p: Point, centre: Point): number
	return math.sqrt((p.x - centre.x) ^ 2 + (p.y - centre.y) ^ 2)
end

-- a small venue in the plan's shape: two sets west and east of the origin, two stands each 4 apart on a 10 ring,
-- facing out, and a walk band 8 to 12 passing north
local function smallPlan(): { [string]: any }
	return {
		Sets = {
			{ Id = "a", Set = 1, Facing = 180, Stands = { { -10, -2, 2 }, { -10, 2, 2 } } },
			{ Id = "b", Set = 2, Facing = 0, Stands = { { 10, 2, 2 }, { 10, -2, 2 } } },
		},
		Walk = { R0 = 8, R1 = 12, Via = 90 },
		Stage = { ParapetR = 11, ParapetTop = 3 },
		Floor = {
			Centre = { 0, 0, 0 },
			InnerR = 12,
			OuterR = 50,
			Z = 0,
			Exclusions = { { Id = "box", C = { 30, 0, 1 }, S = { 4, 2, 2 }, Yaw = 90 } },
		},
		Entrances = { "North" },
		Exits = { "South", "North" },
		Zone = { Min = { -50, -50, 0 }, Max = { 50, 50, 20 } },
	}
end
local SMALL_GATES = {
	{ key = "North", x = 0, y = 55, kind = "joint" },
	{ key = "South", x = 0, y = -55, kind = "exit" },
}

test("fromPlan: the plan's shape becomes VenueRun's", function()
	local raw, why = VenueGeometry.fromPlan(smallPlan(), SMALL_GATES)
	check(raw ~= nil, "adapted: " .. tostring(why))
	local geo, whyGeo = VenueRun.geometry(raw, 0)
	check(geo ~= nil, "VenueRun reads it: " .. tostring(whyGeo))
	local g = geo :: VenueRun.Geometry
	eq(#g.Sets, 2, "both sets")
	eq(g.Sets[1].Id, "a", "the main set first")
	near(g.Sets[1].Facing, math.pi, "the west set faces west, in radians")
	near(g.Sets[2].Facing, 0, "the east set faces east")
	eq(#g.Sets[2].Stands, 2, "its stands")
	eq(g.Sets[2].Stands[1].y, 2, "left to right as given")
	eq(g.Walk.R0, 8, "the walk band")
	near(g.Walk.Via, math.pi / 2, "the walk's side, in radians")
	local box = g.Floor.Exclusions[1]
	near(box.min.x, 29, "a quarter-turned box swaps its extents (x)")
	near(box.max.y, 2, "a quarter-turned box swaps its extents (y)")
	near(box.min.z, 0, "the box's foot")
	eq(#g.Entrances, 1, "one entrance")
	eq(g.Entrances[1].y, 55, "the entrance is its gate record")
	eq(g.Entrances[1].z, 0, "at the floor's height")
	eq(#g.Exits, 2, "two exits, each key resolved")
	eq(g.Exits[1].y, -55, "the first exit's gate")
	eq(g.Zone.max.z, 20, "Zone Max as max")
	local raised = assert(VenueRun.geometry(raw, 100))
	eq(raised.Entrances[1].z, 100, "the base raises the gates with the rest")
end)

test("fromPlan refuses an unknown gate key, a malformed set or no walk band", function()
	local plan = smallPlan()
	plan.Exits = { "South", "Nowhere" }
	local raw, why = VenueGeometry.fromPlan(plan, SMALL_GATES)
	eq(raw, nil, "an unknown gate key")
	check(contains(why, VenueGeometry.Reason.NoGate) and contains(why, "Nowhere"), "the reason names the key")
	plan = smallPlan()
	plan.Sets[2].Stands = { { 1, 2 } }
	raw, why = VenueGeometry.fromPlan(plan, SMALL_GATES)
	eq(raw, nil, "a stand that is no point")
	check(contains(why, VenueGeometry.Reason.BadField) and contains(why, "Sets"), "its reason names the field")
	plan = smallPlan()
	plan.Walk = nil
	raw, why = VenueGeometry.fromPlan(plan, SMALL_GATES)
	eq(raw, nil, "no walk band")
	check(contains(why, "Walk"), "its reason names the field")
	plan = smallPlan()
	plan.Walk.Via = nil
	raw, why = VenueGeometry.fromPlan(plan, SMALL_GATES)
	eq(raw, nil, "a walk band without its side")
	check(contains(why, "Walk"), "its reason names the field")
	eq((VenueGeometry.fromPlan(nil, SMALL_GATES)), nil, "no spots")
end)

test("walk: the entry's own values, the shares' derivation, or refused", function()
	local geo = assert(VenueRun.geometry(assert(VenueGeometry.fromPlan(smallPlan(), SMALL_GATES)), 0))
	local own = assert(VenueGeometry.walk({ Lane = -1, Step = 2 }, geo))
	eq(own.Lane, -1, "the entry's Lane")
	eq(own.Step, 2, "the entry's Step")
	-- stands at root 104 from the centre, the band 8 to 12: a quarter across is 9, the stands 4 apart
	local standR = math.sqrt(104)
	local derived = assert(VenueGeometry.walk({ LaneShare = 0.25, StepShare = 0.5 }, geo))
	near(derived.Lane, 9 - standR, "Lane a quarter across the band, from the stands' radius")
	near(derived.Step, 2, "Step half the stands' gap")
	local none, why = VenueGeometry.walk({}, geo)
	eq(none, nil, "neither")
	eq(why, VenueGeometry.Reason.NoWalk, "its reason")
	local lone = smallPlan()
	lone.Sets = { { Id = "a", Set = 1, Facing = 0, Stands = { { 10, 0, 2 } } } }
	local loneGeo = assert(VenueRun.geometry(assert(VenueGeometry.fromPlan(lone, SMALL_GATES)), 0))
	none, why = VenueGeometry.walk({ LaneShare = 0.5, StepShare = 1 }, loneGeo)
	eq(none, nil, "no set of two stands")
	eq(why, VenueGeometry.Reason.NoStands, "its reason")
end)

-- the stadium's geometry as VenueStage reads it from the real SeoulPlan
local function stadium(): VenueRun.Geometry
	check(GEO ~= nil and GEO.Gates ~= nil, "Kit.ShowVenues.hanmadang names its plan's geometry and gates")
	local raw, why = VenueGeometry.fromPlan(VenueRun.find(SeoulPlan, GEO.Path), VenueRun.find(SeoulPlan, GEO.Gates))
	check(raw ~= nil, "adapted: " .. tostring(why))
	local base = VenueRun.find(SeoulPlan, GEO.Base)
	check(type(base) == "number", "the plan's Base is a number")
	local geo, whyGeo = VenueRun.geometry(raw, base :: number)
	check(geo ~= nil, "VenueRun reads it: " .. tostring(whyGeo))
	return geo :: VenueRun.Geometry
end

test("the real stadium's geometry reads, every gate resolved", function()
	local g = stadium()
	local spots = SeoulPlan.Production.Spots
	eq(#g.Sets, #spots.Sets, "every set")
	for i, set in g.Sets do
		eq(#set.Stands, #spots.Sets[i].Stands, "every stand of set " .. i)
	end
	eq(#g.Entrances, #spots.Entrances, "every entrance")
	eq(#g.Exits, #spots.Exits, "every exit")
	eq(#g.Floor.Exclusions, #spots.Floor.Exclusions, "every exclusion")
	for i, box in g.Floor.Exclusions do
		check(box.min.x < box.max.x and box.min.y < box.max.y, "exclusion " .. i .. " is a box")
	end
	check(g.Zone.min.x < g.Zone.max.x and g.Zone.min.z < g.Zone.max.z, "the zone is a box")
	local gates: { [string]: { x: number, y: number } } = {}
	for _, r in SeoulPlan.Stadium.entrances do
		gates[r.key] = r
	end
	local z = spots.Floor.Z + SeoulPlan.Root.z
	local function resolved(points: { Point }, keys: { string })
		for i, key in keys do
			local p, r = points[i], gates[key]
			check(r ~= nil and p.x == r.x and p.y == r.y and p.z == z, key .. " is its record at the floor")
		end
	end
	resolved(g.Entrances, spots.Entrances)
	resolved(g.Exits, spots.Exits)
end)

test("each stadium set faces as the Stadium's djSets say", function()
	local g = stadium()
	local byId: { [string]: number } = {}
	for _, r in SeoulPlan.Stadium.interfaces.djSets do
		byId[r.id] = math.rad(r.yaw)
	end
	for _, set in g.Sets do
		local yaw = byId[set.Id]
		check(yaw ~= nil, set.Id .. " is in the djSets")
		near(wrap(set.Facing - yaw), 0, set.Id .. "'s facing", PLAN_EPS)
	end
end)

test("the stadium's walk: Lane and Step by the rule, every walk between the sets in the walk band", function()
	local g = stadium()
	local djs = HANMADANG.Djs
	local walk = assert(VenueGeometry.walk(djs, g))
	local centre, band = g.Floor.Centre, g.Walk
	near(wrap(band.Via - math.rad(SeoulPlan.Stadium.interfaces.djWalkVia)), 0, "the walk's side is s2's", PLAN_EPS)
	local standSum, stands, gapSum, gaps = 0, 0, 0, 0
	for _, set in g.Sets do
		for i, p in set.Stands do
			standSum += radius(p, centre)
			stands += 1
			if i > 1 then
				local q = set.Stands[i - 1]
				gapSum += math.sqrt((p.x - q.x) ^ 2 + (p.y - q.y) ^ 2)
				gaps += 1
			end
		end
	end
	local standR = standSum / stands
	near(walk.Lane, band.R0 + djs.LaneShare * (band.R1 - band.R0) - standR, "Lane", PLAN_EPS)
	near(walk.Step, djs.StepShare * gapSum / gaps, "Step", PLAN_EPS)
	print(
		string.format(
			"      stands %.3f, band %.3f to %.3f: Lane %.3f, Step %.3f",
			standR,
			band.R0,
			band.R1,
			walk.Lane,
			walk.Step
		)
	)
	for _, a in g.Sets do
		for _, b in g.Sets do
			if a ~= b then
				for i = 1, math.min(#a.Stands, #b.Stands) do
					local path = assert(DjRotation.bandPath(a.Stands[i], b.Stands[i], centre, walk, band.Via))
					for _, p in path do
						local r = radius(p, centre)
						check(r >= band.R0 - PLAN_EPS and r <= band.R1 + PLAN_EPS, "a walk point off the band: " .. r)
					end
				end
			end
		end
	end
end)

test("the stadium's whole data path runs with no warning", function()
	local warnings: { string } = {}
	local function note(m: string, detail: string?)
		table.insert(warnings, m .. " " .. tostring(detail))
	end
	local venue, why = Venue.new({
		entry = HANMADANG,
		sound = Kit.Sound,
		defaultVenue = VenueNames.Default,
		defaultConfig = ClubNames.Inst.ClubLife,
		seatZone = {},
		claimKey = ClubSpots.claimKey,
		kinds = ClubSpots.KIND,
	})
	check(venue ~= nil, "the venue: " .. tostring(why))
	local v = venue :: Venue.Venue
	eq(v.names.crowd, HANMADANG.Names.Crowd, "its own crowd folder")
	check(v.names.config ~= ClubNames.Inst.ClubLife, "its own Configuration, not ECLIPSE's")
	check(v.names.crowd ~= Kit.ShowVenues[VenueNames.Default].Names.Crowd, "its own crowd folder, not ECLIPSE's")
	local g = stadium()
	local crowd, whyCrowd = VenueRun.crowd({
		id = HANMADANG.Id,
		crowd = HANMADANG.Crowd,
		geometry = g,
		spacing = Kit.ClubLife.SpotSpacing,
		inset = Kit.ClubLife.SpotInset,
		keyed = KeyedRandom,
		warn = note,
	})
	check(crowd ~= nil, "the crowd: " .. tostring(whyCrowd))
	check(#(crowd :: VenueRun.CrowdData).spots >= HANMADANG.Crowd.Counts.Full, "a spot for every dancer at Full")
	local function nameOf(look: SeoulLookData.Look): string
		return look.name
	end
	local cast, missing = VenueRun.cast(HANMADANG.Djs.Cast, SeoulLookData.DJ_LOOKS, nameOf)
	eq(#missing, 0, "every cast name is a DJ look")
	check(cast ~= nil, "the cast")
	eq(1 + #(cast :: VenueRun.Cast<SeoulLookData.Look>).Hype, HANMADANG.Djs.Count, "Djs.Count is the cast")
	local walk = assert(VenueGeometry.walk(HANMADANG.Djs, g))
	local values = table.clone(HANMADANG.Djs)
	values.Lane, values.Step = walk.Lane, walk.Step
	local data, whyDjs = VenueRun.djs({
		id = HANMADANG.Id,
		djs = values,
		geometry = g,
		cast = cast :: VenueRun.Cast<SeoulLookData.Look>,
		lists = v.lists,
		rotation = Kit.ShowVenueRotation,
	})
	check(data ~= nil, "the DJs' data: " .. tostring(whyDjs))
	local d = data :: VenueRun.DjData<SeoulLookData.Look>
	local spawned = 0
	local runner, reason = VenueDjs.new({
		id = d.id,
		sets = d.sets,
		centre = d.centre,
		djs = d.djs,
		lists = d.lists,
		dropMove = d.dropMove,
		track = nil,
		keyed = KeyedRandom,
		rotation = d.rotation,
		adapters = {
			enabled = function(): boolean
				return true
			end,
			spawn = function(_look: SeoulLookData.Look, _at: Point, _yaw: number, _playing: boolean): { [string]: any }
				spawned += 1
				return {}
			end,
			remove = function(_body: { [string]: any }) end,
			walkPath = function(_body: { [string]: any }, _points: { Point }, done: () -> ())
				done()
			end,
			place = function(_body: { [string]: any }, _at: Point, _yaw: number) end,
			face = function(_body: { [string]: any }, _yaw: number) end,
			play = function(_body: { [string]: any }, _move: string) end,
			role = function(_body: { [string]: any }, _playing: boolean) end,
			stage = function(_set: number, _stand: number) end,
			trackChanged = function(_callback: (VenueDjs.TrackId) -> ()): () -> ()
				return function() end
			end,
			onDrop = function(_callback: () -> ()): () -> ()
				return function() end
			end,
			warn = function(m: string)
				note(m)
			end,
		},
	})
	check(runner ~= nil, "the DJs' runner: " .. tostring(reason))
	eq(spawned, HANMADANG.Djs.OnStage, "every DJ on stage spawned on a stand")
	check(HANMADANG.Djs.OnStage < HANMADANG.Djs.Count, "the rest of the cast stays off stage")
	local started = runner :: VenueDjs.Runner
	started.stop()
	eq(#warnings, 0, "no warning: " .. table.concat(warnings, "; "))
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("venuegeometry: " .. table.concat(failed, ", "))
end
