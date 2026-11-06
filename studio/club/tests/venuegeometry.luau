--!strict
-- Offline tests for a venue plan's crowd geometry in the plan's own shape (studio/club/VenueGeometry.luau, brief 42
-- answers 143 and 144). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/venuegeometry.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau in as `...`; KitShim (beside this test) loads Kit
-- behind those stubs. It checks:
--   - fromPlan on a small plan-shaped table: numeric stations as strings, each counter facing the way its approach
--     ends, the approach rows as a map, a turned exclusion as the plan-aligned box holding it, gate keys resolved at
--     the floor's height, Zone { Min, Max } as { min, max }; an unknown gate key and a counter without an approach are
--     refused with their reasons;
--   - walk: an entry's own Lane and Step pass through, the shares derive the two, and an entry with neither is refused;
--   - the real stadium (Kit.ShowVenues.hanmadang over the real SeoulPlan, as VenueStage reads it): its geometry reads
--     (every counter, entrance and exit, each exclusion a box), each counter's Facing agrees with the Stadium
--     section's StageRecord facingYaw, every gate is its entrance record raised by Root.z, the derived Lane and Step
--     are the rule's numbers and every headliner walk between two counters keeps to the deck between the stair's head
--     and the stands; and the stage's whole data path runs with no warning: the venue (ClubLifeVenue.new), the crowd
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

-- a small venue in the plan's shape: two counters east and north of the origin, approached outward from the centre
local function smallPlan(): { [string]: any }
	return {
		Counters = {
			{ Id = "a", Station = 1, Stand = { 10, 0, 2 } },
			{ Id = "b", Station = 2, Stand = { 0, 10, 2 } },
		},
		Approach = {
			{ Station = 1, Points = { { 4, 0, 2 }, { 10, 0, 2 } } },
			{ Station = 2, Points = { { 0, 4, 2 }, { 0, 10, 2 } } },
		},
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
	eq(g.Counters[1].Station, "1", "a numeric station as a string")
	near(g.Counters[1].Facing, 0, "the east counter faces east, the way its approach ends")
	near(g.Counters[2].Facing, math.pi / 2, "the north counter faces north")
	eq(#g.Approach["2"], 2, "the approach rows as a map by station")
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

test("fromPlan refuses an unknown gate key or a counter without an approach", function()
	local plan = smallPlan()
	plan.Exits = { "South", "Nowhere" }
	local raw, why = VenueGeometry.fromPlan(plan, SMALL_GATES)
	eq(raw, nil, "an unknown gate key")
	check(contains(why, VenueGeometry.Reason.NoGate) and contains(why, "Nowhere"), "the reason names the key")
	plan = smallPlan()
	table.remove(plan.Approach, 2)
	raw, why = VenueGeometry.fromPlan(plan, SMALL_GATES)
	eq(raw, nil, "a counter without an approach")
	check(contains(why, VenueGeometry.Reason.NoApproach), "its reason")
	eq((VenueGeometry.fromPlan(nil, SMALL_GATES)), nil, "no spots")
end)

test("walk: the entry's own values, the shares' derivation, or refused", function()
	local geo = assert(VenueRun.geometry(assert(VenueGeometry.fromPlan(smallPlan(), SMALL_GATES)), 0))
	local own = assert(VenueGeometry.walk({ Lane = -1, Step = 2 }, geo))
	eq(own.Lane, -1, "the entry's Lane")
	eq(own.Step, 2, "the entry's Step")
	-- stands at 10, approaches from 4: half way back is -3, and one counter's spacing round a radius of 7 of two
	local derived = assert(VenueGeometry.walk({ LaneShare = 0.5, StepShare = 1 }, geo))
	near(derived.Lane, -3, "Lane half way from the stands back to the approaches' start")
	near(derived.Step, TAU * 7 / 2, "Step one counter's spacing round the lane")
	local none, why = VenueGeometry.walk({}, geo)
	eq(none, nil, "neither")
	eq(why, VenueGeometry.Reason.NoWalk, "its reason")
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
	eq(#g.Counters, #spots.Counters, "every counter")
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
	for _, c in g.Counters do
		check(g.Approach[c.Station] ~= nil, "counter " .. c.Station .. " has its approach")
	end
end)

test("each stadium counter faces as the Stadium's StageRecord says", function()
	local g = stadium()
	local byStation: { [string]: number } = {}
	for _, s in SeoulPlan.Stadium.StageRecord.stations do
		byStation[tostring(s.station)] = math.rad(s.facingYaw)
	end
	for _, c in g.Counters do
		local yaw = byStation[c.Station]
		check(yaw ~= nil, "station " .. c.Station .. " is in the StageRecord")
		near(wrap(c.Facing - yaw), 0, "station " .. c.Station .. "'s facing", PLAN_EPS)
	end
end)

test("the stadium's walk: Lane and Step by the rule, every walk on the deck", function()
	local g = stadium()
	local djs = HANMADANG.Djs
	local walk = assert(VenueGeometry.walk(djs, g))
	local centre = g.Floor.Centre
	local standR = radius(g.Counters[1].Stand, centre)
	local startR = radius(g.Approach[g.Counters[1].Station][1], centre)
	near(walk.Lane, djs.LaneShare * (startR - standR), "Lane", PLAN_EPS)
	near(walk.Step, djs.StepShare * TAU * (standR + walk.Lane) / #g.Counters, "Step", PLAN_EPS)
	print(
		string.format(
			"      stands %.3f, stair's head %.3f: Lane %.3f, Step %.3f",
			standR,
			startR,
			walk.Lane,
			walk.Step
		)
	)
	local ring: { DjRotation.Counter } = {}
	for _, c in g.Counters do
		table.insert(ring, { Station = c.Station, Stand = c.Stand })
	end
	for _, a in g.Counters do
		for _, b in g.Counters do
			if a.Station ~= b.Station then
				local path = assert(DjRotation.ringPath(ring, centre, a.Station, b.Station, walk))
				-- the first and last points are the two Stands; every point between, and every leg's midpoint, on
				-- the deck between the stair's head and the stands
				for i = 2, #path - 1 do
					local r = radius(path[i], centre)
					check(r > startR and r < standR, "a lane point off the deck: " .. r)
				end
				for i = 1, #path - 1 do
					local m = { x = (path[i].x + path[i + 1].x) / 2, y = (path[i].y + path[i + 1].y) / 2, z = 0 }
					check(radius(m, centre) > startR, "a leg crosses the stair's head")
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
		counters = d.counters,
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
			spawn = function(_look: SeoulLookData.Look, _at: Point, _yaw: number): { [string]: any }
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
	eq(spawned, HANMADANG.Djs.OnStage, "every DJ on stage spawned on a counter")
	check(HANMADANG.Djs.OnStage < HANMADANG.Djs.Count, "the rest of the cast stays off stage")
	local started = runner :: VenueDjs.Runner
	started.stop()
	eq(#warnings, 0, "no warning: " .. table.concat(warnings, "; "))
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("venuegeometry: " .. table.concat(failed, ", "))
end
