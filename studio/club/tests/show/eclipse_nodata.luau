--!strict
-- Offline tests for a listed ECLIPSE track with no Show/TrackData analysis (brief 41 item 18 and answer 13) through the
-- show adapter (studio/club/client/EclipseShow.luau) and RaveShow, on the real Plan, Kit and Show/TrackData: a listed
-- key withheld from the analyses (EclipseShow.withhold, the Play check's attribute) plays BASELINE alone, every head
-- stepped with no reason and no error, with and without a Kit tempo and a hand cue map; its analysis is
-- EclipseAnalysis.steady's, on the track's Kit tempo or else the club set's nominal tempo, under one section at the
-- default energy; it warns exactly once, naming the key, however many frames and lengths it is stepped with; a seek
-- and a late join give the same scene and intents as playing in order; RaveShow fills the bus for it from the venue session
-- (VenueShow through VenueStep, as RaveRig runs them) with no reason, the session warning once, naming the key;
-- withhold copies the analyses without the key and names it, and leaves them for nil or a key they don't hold. Run
-- from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/eclipse_nodata.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs and gives back studio/build/Plan.luau. It prints one line per test and ends with the totals;
-- it exits with an error when a test fails.
local EclipseShow = require("../../client/EclipseShow")
local EclipseManifest = require("../../client/EclipseManifest")
local RaveShow = require("../../client/RaveShow")
local VenueShow = require("../../client/VenueShow")
local VenueStep = require("../../client/VenueStep")
local Names = require("../../client/EclipseShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local TrackData = require("../../client/Show/TrackData")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type FixtureIntent = ShowTypes.FixtureIntent
type BaselineLight = ShowTypes.BaselineLight
type ComfortPolicy = ShowTypes.ComfortPolicy
type TrackAnalysis = ShowTypes.TrackAnalysis
type Adapter = EclipseShow.Adapter
type Vec3 = ShowTypes.Vec3

-- seconds: a stand-in length for a track with no data (at runtime the AudioPlayer's TimeLength), and a second one the
-- warning test steps with too (a length change recompiles)
local STAND_IN_LENGTH = 180
local OTHER_LENGTH = 200
-- song times sampled: the start, inside, and near the stand-in's end
local SAMPLES = { 0, 0.5, 7.25, 16.05, 33.3, 61, 119.9, 179.5 }
-- seconds between the in-order run's frames
local FRAME = 1 / 30
-- the BASELINE light every head's source gives
local LIGHT = 0.4
local TOL = 1e-9
-- a tempo's unit: beats a minute
local SECONDS_PER_MINUTE = 60
-- a key Show/TrackData doesn't hold
local NOT_LOGGED = "EclipseNoDataTestKey"
local SCENE = ShowNames.SceneId
local SOURCE = EclipseShow.Source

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

local manifest = EclipseManifest.build(Plan, Kit)
local SHOW = Kit.ClubLife.Show
local comfort: ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_MAX_RATE, reduceMotion = false }

local LIT: BaselineLight = table.freeze({ intensity = LIGHT })
local function lit(_id: string, _t: number, _b: number): BaselineLight
	return LIT
end

-- one listed key from each list, both with data in Show/TrackData
local CLUB_KEY: string = Kit.Sound.Playlists.Eclipse[1]
local HARD_KEY: string = Kit.Sound.Party.Eclipse[1]
assert(TrackData[CLUB_KEY] ~= nil and TrackData[HARD_KEY] ~= nil, "the listed keys have no data to withhold")

-- the analyses with key withheld, as the Play check's attribute gives them
local function withheld(key: string): { [string]: TrackAnalysis }
	local tracks = EclipseShow.withhold(TrackData, key)
	return tracks
end

-- Kit with ClubLife's Tempo or Cues replaced
local function kitWith(tempo: { [string]: number }?, cues: { [string]: string }?): any
	local life = Kit.ClubLife
	return {
		Detail = Kit.Detail,
		ClubLife = {
			Tempo = if tempo ~= nil then tempo else life.Tempo,
			Cues = if cues ~= nil then cues else life.Cues,
			Rave = life.Rave,
			Show = life.Show,
		},
		Sound = Kit.Sound,
	}
end

-- the four Kit views a no-data track may meet: with and without its Kit tempo and its hand cue map
local VIEWS: { { name: string, kit: any } } = {
	{ name = "Kit's tempo and cue map", kit = Kit },
	{ name = "no tempo", kit = kitWith({}, nil) },
	{ name = "no cue map", kit = kitWith(nil, {}) },
	{ name = "no tempo and no cue map", kit = kitWith({}, {}) },
}

-- an adapter over a Kit view and analyses, its warnings collected
local function adapterOf(kit: any, analyses: { [string]: TrackAnalysis }): (Adapter, { string })
	local warnings: { string } = {}
	local made = EclipseShow.new({
		manifest = manifest,
		kit = kit,
		tracks = analyses,
		baselineSource = lit,
		warn = function(message: string)
			table.insert(warnings, message)
		end,
	})
	assert(made.ok, "EclipseShow.new failed")
	return made.value, warnings
end

-- a copy of the intents' fields
local function snapshot(out: { FixtureIntent }, count: number): { { [string]: any } }
	local copy = {}
	for i = 1, count do
		local o = out[i]
		copy[i] = {
			pan = o.pan,
			tilt = o.tilt,
			speed = o.speed,
			intensity = o.intensity,
			valid = o.valid,
			reason = o.reason,
		}
	end
	return copy
end

local function sameIntents(a: { { [string]: any } }, b: { { [string]: any } }, what: string)
	eq(#a, #b, what .. " count")
	for i, x in a do
		for field, value in x do
			local other = b[i][field]
			if type(value) == "number" and type(other) == "number" then
				assert(math.abs(value - other) <= TOL, string.format("%s: head %d %s differs", what, i, field))
			else
				eq(other, value, string.format("%s: head %d %s", what, i, field))
			end
		end
	end
end

-- the scene is BASELINE (nil: no cue covers the beat, where the core plays BASELINE)
local function isBaseline(scene: ShowTypes.SceneId?): boolean
	return scene == nil or scene == SCENE.Baseline
end

test("withhold copies the analyses without a listed key and names it; nil or an unlogged key leaves them", function()
	local tracks, line = EclipseShow.withhold(TrackData, CLUB_KEY)
	eq(tracks[CLUB_KEY], nil, "the withheld key")
	assert(line ~= nil and string.find(line, CLUB_KEY, 1, true) ~= nil, "the line doesn't name the key")
	assert(string.find(line, Names.Attr.NoData, 1, true) ~= nil, "the line doesn't name the attribute")
	assert(TrackData[CLUB_KEY] ~= nil, "TrackData itself lost the key")
	for key, analysis in TrackData do
		if key ~= CLUB_KEY then
			assert(rawequal(tracks[key], analysis), key .. " is not TrackData's own analysis")
		end
	end
	local same, none = EclipseShow.withhold(TrackData, nil)
	assert(rawequal(same, TrackData) and none == nil, "nil changed the analyses or warned")
	local kept, unknown = EclipseShow.withhold(TrackData, NOT_LOGGED)
	assert(rawequal(kept, TrackData), "an unlogged key changed the analyses")
	assert(unknown ~= nil and string.find(unknown, NOT_LOGGED, 1, true) ~= nil, "an unlogged key isn't named")
	local _, notString = EclipseShow.withhold(TrackData, 7)
	assert(notString ~= nil, "a value that is no string isn't warned")
end)

for _, key in { CLUB_KEY, HARD_KEY } do
	for _, view in VIEWS do
		test(key .. " with no data (" .. view.name .. ") plays BASELINE on every head, no reason", function()
			local analyses = withheld(key)
			local adapter = adapterOf(view.kit, analyses)
			eq(adapter:sourceOf(key), SOURCE.Interim, "source")
			for _, t in SAMPLES do
				local ok, out, count, reason = pcall(adapter.step, adapter, key, t, STAND_IN_LENGTH, comfort)
				assert(ok, "step raised at " .. t .. ": " .. tostring(out))
				eq(reason, nil, "reason at " .. t)
				eq(count, #manifest.fixtures, "count at " .. t)
				assert(isBaseline(adapter:sceneAt(key, t)), "not BASELINE at " .. t)
				for i = 1, count do
					local o = out[i]
					assert(math.abs(o.intensity - math.min(LIGHT, SHOW.HardMax)) <= TOL, "head " .. i .. "'s light")
				end
			end
			local forced = adapter:step(key, SAMPLES[3], STAND_IN_LENGTH, comfort, SCENE.Hammer)
			assert(forced ~= nil, "a forced scene's step gave nothing")
			assert(isBaseline(adapter:sceneAt(key, SAMPLES[3], SCENE.Hammer)), "a forced scene left BASELINE")
		end)
	end
end

test("the analysis: a grid at Kit's tempo, else the nominal one, under one section at the default energy", function()
	local key = CLUB_KEY
	local analyses = withheld(key)
	local tempo = Kit.ClubLife.Tempo[key]
	for _, case in { { kit = Kit, bpm = tempo }, { kit = kitWith({}, nil), bpm = Kit.Detail.WASH_BPM } } do
		if case.bpm ~= nil then
			local cfg = EclipseShow.config(manifest, case.kit, analyses, key, STAND_IN_LENGTH, lit, function() end)
			assert(cfg.ok, "config failed")
			local a = cfg.value.analysis
			eq(a.key, key, "key")
			eq(a.duration, STAND_IN_LENGTH, "duration")
			eq(#cfg.value.scenes, 1, "scenes")
			eq(cfg.value.scenes[1], SCENE.Baseline, "scene")
			local beat = SECONDS_PER_MINUTE / case.bpm
			for i = 2, #a.beats do
				assert(math.abs(a.beats[i] - a.beats[i - 1] - beat) <= 1e-6, "a beat gap isn't the tempo's")
			end
			assert(a.beats[1] <= 0 and a.beats[#a.beats] >= STAND_IN_LENGTH, "the grid doesn't span the track")
			eq(#a.sections, 1, "sections")
			eq(a.sections[1].energy, SHOW.Energy.Main, "the section's energy")
			eq(a.sections[1].label, ShowNames.SectionLabel.Unknown, "the section's label")
		end
	end
end)

test("a track with no data warns exactly once, naming its key, across frames, lengths and a forced scene", function()
	local key = CLUB_KEY
	local adapter, warnings = adapterOf(kitWith({}, {}), withheld(key))
	for _ = 1, 3 do
		for _, t in SAMPLES do
			adapter:step(key, t, STAND_IN_LENGTH, comfort)
		end
	end
	adapter:step(key, SAMPLES[2], OTHER_LENGTH, comfort)
	adapter:prepare(key, OTHER_LENGTH)
	adapter:step(key, SAMPLES[2], OTHER_LENGTH, comfort, SCENE.Baseline)
	eq(#warnings, 1, "warnings: " .. table.concat(warnings, " | "))
	assert(string.find(warnings[1], key, 1, true) ~= nil, "the warning doesn't name the key")
end)

test("a seek and a late join give the same scene and intents as playing in order", function()
	local key = HARD_KEY
	local kit = kitWith({}, nil)
	local analyses = withheld(key)
	local playing = adapterOf(kit, analyses)
	local want: { { { [string]: any } } } = {}
	local scenes: { ShowTypes.SceneId? } = {}
	local t = 0
	for k, target in SAMPLES do
		while t < target do
			playing:step(key, t, STAND_IN_LENGTH, comfort)
			t += FRAME
		end
		local out, count = playing:step(key, target, STAND_IN_LENGTH, comfort)
		want[k], scenes[k] = snapshot(out, count), playing:sceneAt(key, target)
	end
	for i = 1, #SAMPLES do
		local late = adapterOf(kit, analyses)
		local out, count = late:step(key, SAMPLES[i], STAND_IN_LENGTH, comfort)
		sameIntents(want[i], snapshot(out, count), "a late join at " .. SAMPLES[i])
		eq(late:sceneAt(key, SAMPLES[i]), scenes[i], "a late join's scene at " .. SAMPLES[i])
	end
	local seeking = adapterOf(kit, analyses)
	for i = #SAMPLES, 1, -1 do
		local out, count = seeking:step(key, SAMPLES[i], STAND_IN_LENGTH, comfort)
		sameIntents(want[i], snapshot(out, count), "a seek back to " .. SAMPLES[i])
		eq(seeking:sceneAt(key, SAMPLES[i]), scenes[i], "a seek's scene at " .. SAMPLES[i])
	end
end)

test("RaveShow fills the bus from the venue session for a track with no data, with no reason", function()
	local key = CLUB_KEY
	local heads: { [number]: number } = {}
	local bus: RaveShow.Target<Vec3> = { heads = heads, aim = {}, headWhite = {} }
	local warnings: { string } = {}
	local function emit(message: string)
		table.insert(warnings, message)
	end
	local function levels(_n: number): (number?, boolean)
		return LIGHT, false
	end
	local kit = kitWith({}, {})
	local tracks = withheld(key)
	local source = RaveShow.baselineSource(manifest, levels, emit)
	assert(source ~= nil, "RaveShow.baselineSource failed")
	local session = VenueShow.new({
		venueId = Names.Venue,
		show = kit.ClubLife.Show,
		kit = kit,
		manifest = manifest,
		hardTracks = Kit.Sound.Party.Eclipse,
		tracks = tracks,
		baselineSource = source,
		warn = emit,
	})
	local made = RaveShow.new({
		manifest = manifest,
		kit = kit,
		tracks = tracks,
		levels = levels,
		point = function(x: number, y: number, z: number): Vec3
			return { x = x, y = y, z = z }
		end,
		capShare = Kit.ClubLife.Rave.Cones.MomentSpeed,
		warn = emit,
		scenes = session,
	})
	assert(made.ok, "RaveShow.new failed")
	local show = made.value
	local stepper = VenueStep.new(session, tracks, comfort)
	for _, t in SAMPLES do
		VenueStep.begin(stepper, key, t, STAND_IN_LENGTH, false, nil)
		eq(show.fill(bus, VenueStep.frame(stepper), t, comfort), nil, "fill's reason at " .. t)
		assert(isBaseline(show.sceneAt(key, t)), "not BASELINE at " .. t)
	end
	assert(next(heads) ~= nil, "no head level written")
	eq(#warnings, 1, "warnings: " .. table.concat(warnings, " | "))
	assert(string.find(warnings[1], key, 1, true) ~= nil, "the warning doesn't name the key")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("eclipse_nodata: " .. table.concat(failed, ", "))
end
