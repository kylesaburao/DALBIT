--!strict
-- Offline tests for a venue's client values (studio/club/VenueConfig.luau) and which venue a point is in
-- (studio/club/client/VenueHereRules.luau, brief 46 item 42). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/venueconfig.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau in as `...`; KitShim (beside this test) loads Kit behind
-- those stubs. It checks, on the real Kit, TrackData and SeoulPlan:
--   - overrides: ECLIPSE's entry gives ECLIPSE's Client values, so moving them to the entry changes nothing; a synthetic
--     entry's own values come through; each override is a Kit.ClubLife.Client key named in ClubClientNames.Config;
--   - tracks: ECLIPSE's are CueMaps.resolve's maps and a tempo only where Kit has none, a track with no beat knots warned;
--   - attributes for the stadium: every Client entry, the overrides, its tracks' and its geometry, printed;
--   - geometry: the Zone's plate box on the site ordered min to max and its inverted vestibule, which ClubZone.inClub and
--     DanceHudLayout.inClub treat as no vestibule; the floor's centre and outer radius; a site point back through
--     Kit.Site exactly;
--   - VenueHereRules: ECLIPSE first and then by id, a venue without a Config left out, each row's frame (ECLIPSE the
--     building's, the rest the site's), a box not arrived yet is not in that venue, overlapping boxes answer ECLIPSE,
--     the point taken into each row's frame (identity and a turned, raised frame, where a world-corner mix is outside),
--     each venue's real box answers its own id.
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("./KitShim")(kitSrc, stubsHostSrc)
local SeoulPlan = require("../../context/SeoulPlan")
local BeatMap = require("../client/Show/BeatMap")
local BuildingFrame = require("../../build/BuildingFrame")
local ClubClientNames = require("../client/ClubClientNames")
local ClubNames = require("../client/ClubNames")
local ClubSpots = require("../../npc/ClubSpots")
local ClubZone = require("../client/ClubZone")
local CueMaps = require("../client/CueMaps")
local DjGearConfig = require("../client/DjGearConfig")
local DanceHudLayout = require("../client/DanceHudLayout")
local TrackData = require("../client/Show/TrackData")
local Venue = require("../ClubLifeVenue")
local VenueConfig = require("../VenueConfig")
local VenueGeometry = require("../VenueGeometry")
local VenueHereRules = require("../client/VenueHereRules")
local VenueNames = require("../client/VenueNames")
local VenueRun = require("../VenueRun")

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

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local DEPS: any = {
	Kit = Kit,
	ClubNames = ClubNames,
	CueMaps = CueMaps,
	TrackData = TrackData,
	BeatMap = BeatMap,
}
local VECTORS: any = {
	vector3 = function(x: number, y: number, z: number): any
		return { X = x, Y = y, Z = z }
	end,
	vector2 = function(x: number, y: number): any
		return { X = x, Y = y }
	end,
}
local C = Kit.ClubLife
local G = ClubNames.Geometry
local STADIUM = Kit.ShowVenues.hanmadang
local ECLIPSE = Kit.ShowVenues[VenueNames.Default]

local function venueOf(entry: any, seatZone: { string }): Venue.Venue
	return assert(Venue.new({
		entry = entry,
		sound = Kit.Sound,
		defaultVenue = VenueNames.Default,
		defaultConfig = ClubNames.Inst.ClubLife,
		seatZone = seatZone,
		claimKey = ClubSpots.claimKey,
		kinds = ClubSpots.KIND,
	}))
end

-- the stadium's geometry as VenueStage reads it from the real SeoulPlan
local function stadiumGeometry(): VenueRun.Geometry
	local g = STADIUM.Geometry
	local raw = assert(VenueGeometry.fromPlan(VenueRun.find(SeoulPlan, g.Path), VenueRun.find(SeoulPlan, g.Gates)))
	return assert(VenueRun.geometry(raw, VenueRun.find(SeoulPlan, g.Base) :: number))
end

local function show(p: any): string
	return string.format("(%.3f, %.3f, %.3f)", p.X, p.Y, p.Z)
end

-- ---------------------------------------------------------------- overrides
test("overrides: ECLIPSE's entry gives ECLIPSE's Client values", function()
	for name, value in VenueConfig.overrides(ECLIPSE) do
		eq(value, C.Client[name], name)
		eq(ClubClientNames.Config[name], name, "ClubClientNames.Config." .. name)
	end
end)

test("overrides: a venue's own values come from its entry", function()
	local out = VenueConfig.overrides({
		Beat = { Shake = false, Djs = true, Dancers = false, Npcs = true, EnergyStep = 11, MaxLate = 12 },
		Crowd = { Shake = { Club = 13, Pit = 14, Rim = 15 } },
		Names = { Crowd = "Folder", Config = "Config" },
	})
	local N = ClubClientNames.Config
	eq(out[N.ShowBeatShake], false, "Shake")
	eq(out[N.ShowBeatDjs], true, "Djs")
	eq(out[N.ShowBeatDancers], false, "Dancers")
	eq(out[N.ShowBeatNpcs], true, "Npcs")
	eq(out[N.ShowBeatEnergyStep], 11, "EnergyStep")
	eq(out[N.ShowBeatMaxLate], 12, "MaxLate")
	eq(out[N.ShakeClub], 13, "Club")
	eq(out[N.ShakePit], 14, "Pit")
	eq(out[N.ShakeRim], 15, "Rim")
	eq(out[N.CrowdFolder], "Folder", "Crowd")
end)

test("overrides: the stadium's beat switches are ECLIPSE's", function()
	local out = VenueConfig.overrides(STADIUM)
	local N = ClubClientNames.Config
	eq(out[N.ShowBeatShake], C.ShowBeat.Shake, "Shake")
	eq(out[N.ShowBeatDjs], C.ShowBeat.Djs, "Djs")
	eq(out[N.ShowBeatDancers], C.ShowBeat.Dancers, "Dancers")
	eq(out[N.ShowBeatNpcs], C.ShowBeat.Npcs, "Npcs")
	eq(out[N.CrowdFolder], STADIUM.Names.Crowd, "the crowd folder")
end)

-- ---------------------------------------------------------------- tracks
test("tracks: ECLIPSE's cue maps are CueMaps.resolve's, a tempo only where Kit has none", function()
	local lists = venueOf(ECLIPSE, { "a" }).lists
	local attributes = VenueConfig.tracks(lists, DEPS)
	local maps = CueMaps.resolve(lists, C.Cues, TrackData, CueMaps.params(C.Show.Cues))
	for key, map in maps do
		eq(attributes[C.CueMapAttribute .. key], map, key)
	end
	for _, list in lists do
		for _, key in list do
			if C.Tempo[key] ~= nil then
				eq(attributes[C.TempoAttribute .. key], nil, key .. "'s Kit tempo")
			end
		end
	end
end)

test("tracks: a track whose beat knots give no tempo has none and warns once", function()
	local deps: any = table.clone(DEPS)
	local key = "NoSuchTrack"
	deps.TrackData = { [key] = {} }
	deps.BeatMap = {
		meanBpm = function(): number?
			return nil
		end,
	}
	deps.CueMaps = {
		params = CueMaps.params,
		resolve = function(): ({ [string]: string }, { string })
			return {}, {}
		end,
	}
	local attributes, lines = VenueConfig.tracks({ { key }, { key } }, deps)
	eq(attributes[C.TempoAttribute .. key], nil, "no tempo")
	eq(#lines, 1, "one warning")
	check(string.find(lines[1], key, 1, true) ~= nil, "the warning names the track")
end)

-- ---------------------------------------------------------------- the stadium's whole Configuration
test("attributes: the stadium has every Client entry, its overrides, tracks and geometry", function()
	local venue = venueOf(STADIUM, {})
	local attributes, lines = VenueConfig.attributes(venue, STADIUM, stadiumGeometry(), VECTORS, DEPS)
	local overrides = VenueConfig.overrides(STADIUM)
	for name: string, value in C.Client do
		if overrides[name] == nil and string.find(name, C.CueMapAttribute, 1, true) ~= 1 then
			eq(attributes[name], value, name)
		end
	end
	for name, value in overrides do
		eq(attributes[name], value, name)
	end
	for _, name in { G.ClubMin, G.ClubMax, G.VestibuleMin, G.VestibuleMax, G.PitCenter, G.PitRadii } do
		check(attributes[name] ~= nil, name)
	end
	for name, id in C.Anim do
		eq(attributes[ClubNames.AnimPrefix .. name], id, name)
	end
	local tracks, tempos, kitTempos, hand, analysed = 0, 0, 0, 0, 0
	local seen = {}
	for _, list in venue.lists do
		for _, key in list do
			if seen[key] == nil then
				seen[key] = true
				tracks += 1
				local map = attributes[C.CueMapAttribute .. key]
				check(type(map) == "string", key .. " has a cue map attribute")
				if map ~= "" and map == C.Cues[key] then
					hand += 1
				elseif map ~= "" then
					analysed += 1
				end
				local tempo = attributes[C.TempoAttribute .. key]
				check(tempo ~= nil, key .. " has a tempo")
				if C.Tempo[key] ~= nil then
					kitTempos += 1
				elseif tempo ~= nil then
					tempos += 1
				end
			end
		end
	end
	local counts = "INFO  tracks %d: tempos %d Kit's, %d analysis's; cue maps %d hand, %d analysis's; warnings %d"
	print(string.format(counts, tracks, kitTempos, tempos, hand, analysed, #lines))
	for _, line in lines do
		print("INFO  warning: " .. line)
	end
end)

-- ---------------------------------------------------------------- geometry
test("DjGear: every value it reads is on the stadium's Configuration, the same as ECLIPSE's", function()
	local attributes = VenueConfig.attributes(venueOf(STADIUM, {}), STADIUM, stadiumGeometry(), VECTORS, DEPS)
	for key, name: string in DjGearConfig.Life do
		check(attributes[name] ~= nil, key .. " (" .. name .. ")")
	end
	local eclipse: { [string]: unknown } = table.clone(C.Client)
	for name, id in VenueConfig.anims(DEPS) do
		eclipse[name] = id
	end
	local function reader(from: { [string]: unknown }): DjGearConfig.Read
		return function(name: string): any
			return from[name]
		end
	end
	local here, there = DjGearConfig.read(reader(attributes)), DjGearConfig.read(reader(eclipse))
	for _, key in { "stepGap", "phonesHold", "mixPhrases", "peakDrop", "dropClear", "phraseBeats", "barBeats" } do
		check(here[key] ~= nil, key)
		eq(here[key], there[key], key)
	end
	for name in there.idle do
		check(here.idle[name] ~= nil, "idle " .. name)
	end
	check(next(here.idle) ~= nil, "an idle pool")
	eq(table.concat(DjGearConfig.players(reader(attributes)), ","), C.Client.DjPlayers, "the players")
end)

test("geometry: the Zone's plate box on the site, ordered, with no vestibule; the floor's centre and radius", function()
	local geometry = stadiumGeometry()
	local out: any = VenueConfig.geometry(geometry, VECTORS, G)
	local lo, hi, vLo, vHi = out[G.ClubMin], out[G.ClubMax], out[G.VestibuleMin], out[G.VestibuleMax]
	check(lo.X < hi.X and lo.Y < hi.Y and lo.Z < hi.Z, "ordered min to max")
	local floor = geometry.Floor
	local centre = out[G.PitCenter]
	eq(centre.X, floor.Centre.x, "centre plan x")
	eq(centre.Y, floor.Centre.y, "centre plan y")
	eq(centre.Z, floor.Centre.z, "centre plan z")
	eq(out[G.PitRadii].X, floor.OuterR, "radius X")
	eq(out[G.PitRadii].Y, floor.OuterR, "radius Y")
	print("INFO  Zone plate " .. show(lo) .. " .. " .. show(hi))
	local where = "INFO  Floor plate centre %s, outer radius %.3f, inner %.3f"
	print(string.format(where, show(centre), floor.OuterR, floor.InnerR))
	-- the floor's whole disc, feet on it, and every DJ's stand are in the club (plate points)
	local inClub = function(x: number, y: number, z: number): boolean
		local p = { X = x, Y = y, Z = z }
		local a = ClubZone.inClub(p, lo, hi, vLo, vHi)
		eq(ClubZone.inClubAt(x, y, z, lo, hi, vLo, vHi), a, "the number form")
		eq(
			DanceHudLayout.inClub(x, y, z, { clubMin = lo, clubMax = hi, vestMin = vLo, vestMax = vHi }),
			a,
			"both tests"
		)
		return a
	end
	local up = 1 -- studs: a point stood on a surface, the test's own
	for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local x, y = centre.X + d[1] * floor.OuterR, centre.Y + d[2] * floor.OuterR
		check(inClub(x, y, centre.Z + up), "the floor's edge is in the club")
	end
	check(inClub(centre.X, centre.Y, centre.Z + up), "the floor's centre is in the club")
	for _, set in geometry.Sets do
		for _, p in set.Stands do
			check(inClub(p.x, p.y, p.z + up), "a DJ's stand is in the club")
		end
	end
	-- outside the box is outside; corners and faces are inside, so nothing is cut out by the inverted vestibule
	check(not inClub(hi.X + up, centre.Y, centre.Z + up), "past the box")
	check(not inClub(centre.X, centre.Y, lo.Z - up), "under the floor")
	check(inClub(lo.X, lo.Y, lo.Z), "the low corner")
	check(inClub(hi.X, hi.Y, hi.Z), "the high corner")
	-- a world point on the site (Kit.world) comes back into these terms exactly through the site's frame
	local stand = Kit.world(centre.X, centre.Y, centre.Z + up)
	local x, y, z = BuildingFrame.worldToPlate(Kit.Site, stand.X, stand.Y, stand.Z)
	eq(x, centre.X, "the site frame's plan x")
	eq(y, centre.Y, "the site frame's plan y")
	eq(z, centre.Z + up, "the site frame's plan z")
end)

-- ---------------------------------------------------------------- VenueHereRules
local function point(x: number, y: number, z: number): any
	return { X = x, Y = y, Z = z }
end

-- a frame's own conversion that keeps a point as it is, for the synthetic boxes, and a turned, raised frame
local function same(_: string, x: number, y: number, z: number): (number, number, number)
	return x, y, z
end
local TURNED: BuildingFrame.Frame =
	{ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 }

test("rows: ECLIPSE first, then by id; a venue without a Config is left out; each row's frame", function()
	local rows = VenueHereRules.rows({
		zeta = { Names = { Config = "ZetaLife" } },
		alpha = { Names = { Config = "AlphaLife" } },
		none = { Names = {} },
		bare = {},
		home = { Names = {} },
	}, "home", "HomeLife", "building", "site")
	eq(#rows, 3, "rows")
	eq(rows[1].id, "home", "first")
	eq(rows[1].config, "HomeLife", "first's Configuration")
	eq(rows[1].frame, "building", "first's frame: the building's")
	eq(rows[2].id, "alpha", "second")
	eq(rows[2].frame, "site", "second's frame: the site's")
	eq(rows[3].id, "zeta", "third")
	eq(VenueHereRules.configName(rows, "alpha"), "AlphaLife", "alpha's name")
	eq(VenueHereRules.configName(rows, "none"), nil, "no name")
	eq(VenueHereRules.frameOf(rows, "HomeLife"), "building", "the frame by Configuration")
	eq(VenueHereRules.frameOf(rows, "ZetaLife"), "site", "another's")
	eq(VenueHereRules.frameOf(rows, "NoLife"), nil, "no such Configuration")
end)

test("rows: Kit's venues give ClubLife to ECLIPSE and Names.Config to the stadium", function()
	local rows =
		VenueHereRules.rows(Kit.ShowVenues, VenueNames.Default, ClubNames.Inst.ClubLife, Kit.Building, Kit.Site)
	eq(rows[1].id, VenueNames.Default, "ECLIPSE first")
	eq(rows[1].config, ClubNames.Inst.ClubLife, "ECLIPSE's")
	eq(rows[1].frame, Kit.Building, "ECLIPSE on the building frame")
	eq(VenueHereRules.configName(rows, STADIUM.Id), STADIUM.Names.Config, "the stadium's")
	eq(VenueHereRules.frameOf(rows, STADIUM.Names.Config), Kit.Site, "the stadium on the site's frame")
end)

test("at: the first box holding the point, a Configuration not arrived yet never", function()
	local rows = VenueHereRules.rows({ other = { Names = { Config = "B" } }, home = {} }, "home", "A", "a", "b")
	local boxes: { [string]: { any }? } = {
		A = { point(0, 0, 0), point(10, 10, 10), point(0, 0, 0), point(1, 1, 1) },
		B = { point(5, 5, 5), point(20, 20, 20), point(20, 20, 20), point(5, 5, 5) },
	}
	local function boxOf(name: string): (any, any, any, any)
		local box = boxes[name]
		if box == nil then
			return nil, nil, nil, nil
		end
		return box[1], box[2], box[3], box[4]
	end
	eq(VenueHereRules.at(point(3, 3, 3), rows, boxOf, same), "home", "only A")
	eq(VenueHereRules.at(point(7, 7, 7), rows, boxOf, same), "home", "both: ECLIPSE's box first")
	eq(VenueHereRules.at(point(15, 15, 15), rows, boxOf, same), "other", "only B")
	eq(VenueHereRules.at(point(0.5, 0.5, 0.5), rows, boxOf, same), nil, "in A's vestibule, outside B")
	eq(VenueHereRules.at(point(50, 50, 50), rows, boxOf, same), nil, "outside")
	boxes.B = nil
	eq(VenueHereRules.at(point(15, 15, 15), rows, boxOf, same), nil, "B not arrived")
end)

test("at: each row's point taken into its own frame (identity and a turned, raised frame)", function()
	local lo, hi = point(10, 20, 0), point(40, 30, 8)
	local none = point(1, 1, 1) -- an inverted vestibule: none
	local function boxOf(_: string): (any, any, any, any)
		return lo, hi, none, point(0, 0, 0)
	end
	local identity = BuildingFrame.worldToPlate
	for _, f in { Kit.Building, TURNED } do
		local rows = VenueHereRules.rows({}, "home", "A", f, f)
		local function at(x: number, y: number, z: number): string?
			local wx, wy, wz = BuildingFrame.plateToWorld(f, x, y, z)
			return VenueHereRules.at(point(wx, wy, wz), rows, boxOf, identity)
		end
		local what = if f == TURNED then "turned: " else "identity: "
		eq(at(25, 25, 4), "home", what .. "the box's middle")
		eq(at(10.1, 20.1, 0.1), "home", what .. "near its low corner")
		eq(at(39.9, 29.9, 7.9), "home", what .. "near its high corner")
		eq(at(41, 25, 4), nil, what .. "past plan x")
		eq(at(25, 19, 4), nil, what .. "before plan y")
		eq(at(25, 25, 9), nil, what .. "above it")
	end
	-- the turned frame's box is no world box: a world point inside the world corners' span but off the plate's box
	local rows = VenueHereRules.rows({}, "home", "A", TURNED, TURNED)
	local ax = BuildingFrame.plateToWorld(TURNED, 10, 20, 0)
	local bx, _, bz = BuildingFrame.plateToWorld(TURNED, 40, 30, 0)
	local _, wy = BuildingFrame.plateToWorld(TURNED, 0, 0, 4)
	local x, y = BuildingFrame.worldToPlate(TURNED, ax, wy, bz)
	check(x < 10 or x > 40 or y < 20 or y > 30, "the mixed corner is off the plate's box")
	eq(VenueHereRules.at(point(ax, wy, bz), rows, boxOf, identity), nil, "a world corner mix is outside")
	check(bx ~= ax, "the corners differ in world X")
end)

test("at: the floor's centre is in the stadium, whose box lies below all of ECLIPSE's", function()
	local rows =
		VenueHereRules.rows(Kit.ShowVenues, VenueNames.Default, ClubNames.Inst.ClubLife, Kit.Building, Kit.Site)
	local out: any = VenueConfig.geometry(stadiumGeometry(), VECTORS, G)
	local function boxOf(name: string): (any, any, any, any)
		if name == STADIUM.Names.Config then
			return out[G.ClubMin], out[G.ClubMax], out[G.VestibuleMin], out[G.VestibuleMax]
		end
		return nil, nil, nil, nil
	end
	local c = out[G.PitCenter]
	local cx, cy, cz = BuildingFrame.plateToWorld(Kit.Site, c.X, c.Y, c.Z)
	eq(VenueHereRules.at(point(cx, cy, cz), rows, boxOf, BuildingFrame.worldToPlate), STADIUM.Id, "the floor's centre")
	local _, eclipseFloor = BuildingFrame.plateToWorld(Kit.Building, 0, 0, Plan.Z_LOWER - Plan.PIT_DEPTH)
	local _, stadiumTop = BuildingFrame.plateToWorld(Kit.Site, 0, 0, out[G.ClubMax].Z)
	check(stadiumTop < eclipseFloor, "the stadium's box is under ECLIPSE's pit floor")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("venueconfig: " .. table.concat(failed, "; "))
end
