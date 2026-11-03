--!strict
-- Offline tests for ECLIPSE's heads through the show core (studio/club/client/RaveShow.luau) on the real Plan, Kit and
-- Show/TrackData, filling a plain table shaped as RaveBus: on every logged track, at sampled song times, every head
-- gets a finite world aim within Kit.ClubLife.Show.Throw of its fixture's position, its level equal to the BASELINE
-- source's (the reader's) and its white the reader's, blend 1, accel nil and speed the largest share any intent asks
-- for times Kit.ClubLife.Rave.Cones.MomentSpeed (the manifest's caps over ClubRig's own); a head the reader doesn't know is left alone; a track not yet warmed, a refused track (no tempo) and an interim
-- track whose length isn't known each return a reason and leave the bus untouched; a fixture key that names no head
-- fails new with one warning; a logged track's heads' cue list is its builder's, made once (a nil answer too), and none
-- without it; through RaveShow.trackCues with Kit.ClubLife.Show.Cues (RaveRig's wiring) every ECLIPSE track (its
-- Kit.ShowVenues entry's club and hard sets, VenueLists.keys over VenueNames.Default's venue alone) gets a list
-- with drops and at least one peak (one line per track gives its drop, peak, break, build and burst counts), and a
-- report with a reason gives nil (the Kit cue map) with one warning naming RaveShow. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/rave_show.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs and gives back studio/build/Plan.luau. It prints one line per test and ends with the totals;
-- it exits with an error when a test fails.
local RaveShow = require("../../client/RaveShow")
local EclipseShow = require("../../client/EclipseShow")
local EclipseManifest = require("../../client/EclipseManifest")
local Names = require("../../client/EclipseShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local TrackData = require("../../client/Show/TrackData")
local ClubRave = require("../../client/ClubRave")
local ClubCues = require("../../client/ClubCues")
local ClubWarn = require("../../client/ClubWarn")
local VenueLists = require("../../client/VenueLists")
local VenueNames = require("../../client/VenueNames")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type Vec3 = ShowTypes.Vec3
type Bus = RaveShow.Target<Vec3>
type TrackAnalysis = ShowTypes.TrackAnalysis

-- song times sampled on each track: its start, inside and near its end
local SAMPLES = { 0, 0.5, 7.25, 16.05, 33.3, 61, 119.9 }
-- how far past Throw a world aim may sit (rounding)
local TOL = 1e-6
-- a key on neither list, with no tempo and no cue map
local NO_TEMPO_KEY = "RaveShowTestNoTempo"
-- the bus's values before a fill, to see a failed fill leaves them
local BEFORE_LEVEL = 0.37
local BEFORE_SPEED = 0.5
local BEFORE_BLEND = 0.25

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

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function finite(x: number): boolean
	return x == x and x ~= math.huge and x ~= -math.huge
end

local manifest = EclipseManifest.build(Plan, Kit)
local SHOW = Kit.ClubLife.Show
local comfort: ShowTypes.ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_MAX_RATE, reduceMotion = false }

-- each fixture's head number, from its bindingKey
local headOf: { number } = {}
for i, f in manifest.fixtures do
	local n = tonumber(string.sub(f.bindingKey, #Names.HeadPrefix + 1))
	assert(n ~= nil, f.bindingKey .. ": no head number")
	headOf[i] = n
end

-- the logged tracks, sorted
local keys: { string } = {}
for key in TrackData do
	table.insert(keys, key)
end
table.sort(keys)
assert(#keys > 0, "Show/TrackData holds no track")

-- ECLIPSE's own tracks, in list order: its Kit.ShowVenues entry's club and hard sets (the venue the heads' rig wires)
local eclipseVenue = Kit.ShowVenues[VenueNames.Default]
assert(eclipseVenue ~= nil, "no Kit.ShowVenues entry " .. VenueNames.Default .. " (VenueNames.Default)")
local eclipseKeys =
	VenueLists.keys({ [VenueNames.Default] = eclipseVenue }, Kit.Sound.Playlists, Kit.Sound.Party, VenueNames.Default)
assert(#eclipseKeys > 0, "ECLIPSE lists no track")

local function newBus(): Bus
	return { heads = {}, aim = {}, headWhite = {} }
end

-- the bus as RaveRig leaves it before a fill: every head's level and white (white on even heads), a speed and a blend
local function prefilled(): Bus
	local bus = newBus()
	for i, n in headOf do
		bus.heads[n] = BEFORE_LEVEL * i / #headOf
		bus.headWhite[n] = n % 2 == 0
	end
	bus.speed, bus.blend = BEFORE_SPEED, BEFORE_BLEND
	return bus
end

local function point(x: number, y: number, z: number): Vec3
	return { x = x, y = y, z = z }
end

-- a RaveShow reading the bus's levels (as RaveRig's reader does), its warnings collected
local function showOf(bus: Bus, analyses: { [string]: TrackAnalysis }?): (RaveShow.RaveShow<Vec3>, { string })
	local warnings: { string } = {}
	local made = RaveShow.new({
		manifest = manifest,
		kit = Kit,
		tracks = if analyses ~= nil then analyses else TrackData,
		levels = function(n: number): (number?, boolean)
			return bus.heads[n], bus.headWhite[n] == true
		end,
		point = point,
		capShare = Kit.ClubLife.Rave.Cones.MomentSpeed,
		warn = function(message: string)
			table.insert(warnings, message)
		end,
	})
	assert(made.ok, "RaveShow.new failed")
	return made.value, warnings
end

-- a copy of the bus's fields, to compare
local function snapshot(bus: Bus): string
	local parts: { string } = {}
	for _, n in headOf do
		local a = bus.aim[n]
		table.insert(
			parts,
			string.format(
				"%d %s %s %s",
				n,
				tostring(bus.heads[n]),
				tostring(bus.headWhite[n]),
				if a ~= nil then string.format("%g,%g,%g", a.x, a.y, a.z) else "-"
			)
		)
	end
	table.insert(parts, string.format("%s %s %s", tostring(bus.speed), tostring(bus.accel), tostring(bus.blend)))
	return table.concat(parts, ";")
end

test("fill: every head aimed within Throw, levels and white the reader's, blend 1, accel nil, speed the max", function()
	for _, key in keys do
		local bus = prefilled()
		local show = showOf(bus)
		assert(show.warm(key), key .. ": warm failed")
		-- the same intents from an adapter with the reader's light, to read the speeds the fill folds into one
		local light: ShowTypes.BaselineLight = { intensity = 0 }
		local made = EclipseShow.new({
			manifest = manifest,
			kit = Kit,
			tracks = TrackData,
			baselineSource = function(id: string, _t: number, _b: number): ShowTypes.BaselineLight
				for i, f in manifest.fixtures do
					if f.id == id then
						light.intensity = bus.heads[headOf[i]]
					end
				end
				return light
			end,
			warn = function(_message: string) end,
		})
		assert(made.ok, "EclipseShow.new failed")
		for _, t in SAMPLES do
			local levels: { [number]: number } = table.clone(bus.heads)
			local whites: { [number]: boolean } = table.clone(bus.headWhite)
			local out, count = made.value:step(key, t, nil, comfort)
			local reason = show.fill(bus, key, t, nil, comfort)
			eq(reason, nil, key .. " at " .. t .. ": reason")
			eq(count, #manifest.fixtures, key .. ": intents")
			local fastest: number? = nil
			for i, f in manifest.fixtures do
				local n = headOf[i]
				local what = key .. " at " .. t .. ", " .. f.bindingKey
				local a = bus.aim[n]
				assert(a ~= nil, what .. ": no aim")
				assert(finite(a.x) and finite(a.y) and finite(a.z), what .. ": aim not finite")
				local d = math.sqrt((a.x - f.position.x) ^ 2 + (a.y - f.position.y) ^ 2 + (a.z - f.position.z) ^ 2)
				assert(d <= SHOW.Throw + TOL, what .. ": aim " .. d .. " from the head, past Throw")
				eq(bus.heads[n], levels[n], what .. ": level")
				eq(bus.headWhite[n], whites[n], what .. ": white")
				local share = out[i].speed
				if share ~= nil and (fastest == nil or share > fastest) then
					fastest = share
				end
			end
			local share = if fastest ~= nil then fastest * Kit.ClubLife.Rave.Cones.MomentSpeed else nil
			eq(bus.speed, share, key .. " at " .. t .. ": speed")
			eq(bus.blend, 1, key .. ": blend")
			eq(bus.accel, nil, key .. ": accel")
		end
	end
end)

test("fill: a head the reader doesn't know is left alone", function()
	local bus = prefilled()
	local gone = headOf[1]
	bus.heads[gone], bus.headWhite[gone] = nil, nil
	local show = showOf(bus)
	assert(show.warm(keys[1]), "warm failed")
	eq(show.fill(bus, keys[1], SAMPLES[3], nil, comfort), nil, "reason")
	eq(bus.aim[gone], nil, "an unknown head aimed")
	eq(bus.heads[gone], nil, "an unknown head lit")
	assert(bus.aim[headOf[2]] ~= nil, "a known head not aimed")
end)

test("fill: a failing step leaves the bus untouched and returns a reason", function()
	-- a logged track not yet warmed: no compile in a frame
	local bus = prefilled()
	local show, warnings = showOf(bus)
	local before = snapshot(bus)
	eq(show.fill(bus, keys[1], SAMPLES[3], nil, comfort), ShowNames.Reason.Unknown, "unwarmed: reason")
	eq(snapshot(bus), before, "unwarmed: the bus")
	-- a track with no tempo: refused, warned once
	local refused = show.fill(bus, NO_TEMPO_KEY, SAMPLES[3], SHOW.Throw, comfort)
	assert(refused ~= nil, "no tempo: no reason")
	eq(snapshot(bus), before, "no tempo: the bus")
	eq(#warnings, 1, "no tempo: warnings")
	-- an interim track (a logged one's analysis left out) before its length is known
	local analyses = table.clone(TrackData)
	analyses[keys[1]] = nil
	local interim = showOf(bus, analyses)
	eq(interim.fill(bus, keys[1], SAMPLES[3], nil, comfort), ShowNames.Reason.Unknown, "no length: reason")
	eq(snapshot(bus), before, "no length: the bus")
end)

test("new: a fixture key that names no head fails with one warning", function()
	local fixtures = table.clone(manifest.fixtures)
	local broken = table.clone(fixtures[1])
	broken.bindingKey = Names.Venue
	fixtures[1] = broken
	local warnings: { string } = {}
	local made = RaveShow.new({
		manifest = {
			schemaVersion = manifest.schemaVersion,
			venueId = manifest.venueId,
			revision = manifest.revision,
			units = manifest.units,
			fixtures = fixtures,
			zones = manifest.zones,
		},
		kit = Kit,
		tracks = TrackData,
		levels = function(_n: number): (number?, boolean)
			return nil, false
		end,
		point = point,
		capShare = Kit.ClubLife.Rave.Cones.MomentSpeed,
		warn = function(message: string)
			table.insert(warnings, message)
		end,
	})
	assert(not made.ok, "new took a key with no head number")
	eq(made.reason, ShowNames.Reason.InvalidInput, "reason")
	eq(#warnings, 1, "warnings")
end)

test(
	"cuesOf: a logged track's cue list made once from its analysis; none without the builder or the analysis",
	function()
		local bus = prefilled()
		local plain = showOf(bus)
		eq(plain.cuesOf(keys[1]), nil, "a list with no builder")
		local calls, emptyCalls = 0, 0
		local list: { ClubRave.Cue } = { { t = 0, kind = ClubCues.KIND.drop } }
		local made = RaveShow.new({
			manifest = manifest,
			kit = Kit,
			tracks = TrackData,
			levels = function(_n: number): (number?, boolean)
				return nil, false
			end,
			point = point,
			capShare = Kit.ClubLife.Rave.Cones.MomentSpeed,
			cues = function(trackKey: string, analysis: TrackAnalysis): { ClubRave.Cue }?
				eq(analysis, TrackData[trackKey], "the analysis passed")
				if trackKey ~= keys[1] then
					emptyCalls += 1
					return nil
				end
				calls += 1
				return list
			end,
			warn = function(_message: string) end,
		})
		assert(made.ok, "RaveShow.new failed")
		eq(made.value.cuesOf(keys[1]), list, "the logged track's list")
		eq(made.value.cuesOf(keys[1]), list, "the list again")
		eq(calls, 1, "the builder's calls")
		eq(made.value.cuesOf(NO_TEMPO_KEY), nil, "a list for a track with no analysis")
		if #keys > 1 then
			eq(made.value.cuesOf(keys[2]), nil, "a nil answer's list")
			eq(made.value.cuesOf(keys[2]), nil, "a nil answer's list again")
			eq(emptyCalls, 1, "the builder's calls for a nil answer")
		end
	end
)

-- a RaveShow with RaveRig's cue wiring (RaveShow.trackCues over cueKit), its warnings collected
local function wiredOf(cueKit: RaveShow.CueKit): (RaveShow.RaveShow<Vec3>, { string })
	local warnings: { string } = {}
	local function emit(message: string)
		table.insert(warnings, message)
	end
	local made = RaveShow.new({
		manifest = manifest,
		kit = Kit,
		tracks = TrackData,
		levels = function(_n: number): (number?, boolean)
			return nil, false
		end,
		point = point,
		capShare = Kit.ClubLife.Rave.Cones.MomentSpeed,
		cues = RaveShow.trackCues(cueKit, ClubWarn.new("RaveShow", emit)),
		warn = emit,
	})
	assert(made.ok, "RaveShow.new failed")
	return made.value, warnings
end

test("trackCues: every ECLIPSE track's heads' list through RaveRig's wiring has drops and a peak", function()
	local show = wiredOf(SHOW.Cues)
	for _, key in eclipseKeys do
		local list = show.cuesOf(key)
		assert(list ~= nil, key .. ": no list")
		local count: { [string]: number } = {}
		for kind in ClubCues.KINDS do
			count[kind] = 0
		end
		local peaks, last = 0, -math.huge
		for _, cue in list do
			assert(ClubCues.KINDS[cue.kind] ~= nil, key .. ": a cue of kind " .. tostring(cue.kind))
			assert(cue.t >= last, key .. ": cues out of order")
			last = cue.t
			count[cue.kind] += 1
			if cue.peak == true then
				eq(cue.kind, ClubCues.KIND.drop, key .. ": a peak's kind")
				peaks += 1
			end
		end
		local K = ClubCues.KIND
		assert(count[K.drop] > 0, key .. ": no drop")
		assert(peaks >= 1 and peaks <= Kit.ClubLife.CuePeaks, key .. ": peaks " .. peaks)
		eq(show.cuesOf(key), list, key .. ": the list again")
		print(
			string.format(
				"      %s: %d drops, %d peaks, %d breaks, %d builds, %d bursts",
				key,
				count[K.drop],
				peaks,
				count[K["break"]],
				count[K.build],
				count[K.burst]
			)
		)
	end
end)

test("trackCues: a report with a reason gives nil (the Kit cue map), warned once naming RaveShow", function()
	local spoiled = table.clone(SHOW.Cues)
	spoiled.BurstWindow = 0
	local show, warnings = wiredOf(spoiled)
	eq(show.cuesOf(keys[1]), nil, "a list from a failing report")
	eq(show.cuesOf(keys[1]), nil, "a list again")
	eq(#warnings, 1, "warnings")
	eq(string.sub(warnings[1], 1, #"RaveShow: "), "RaveShow: ", "the warning's module")
	assert(string.find(warnings[1], keys[1], 1, true) ~= nil, "the warning names no track")
	assert(string.find(warnings[1], ShowNames.Reason.InvalidInput, 1, true) ~= nil, "the warning names no reason")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("rave_show: " .. table.concat(failed, ", "))
end
