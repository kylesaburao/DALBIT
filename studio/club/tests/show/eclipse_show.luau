--!strict
-- Offline tests for ECLIPSE's show adapter (studio/club/client/EclipseShow.luau) and the shadow run's counts
-- (studio/club/client/EclipseShadowStats.luau) on the real Plan and Kit and Show/TrackData: for every ECLIPSE track
-- (both lists, each with a Kit tempo) its source TrackData, a valid config and Show from its logged analysis, prepared
-- ahead and stepped with no duration, one intent per head at sampled times; the same track with its key left out of
-- the analyses on the interim analysis instead (only then); the same intents at a song time whether reached in order
-- or after a seek either way on each source (I05, I06); each track's source printed as a SOURCE line; every world aim
-- point finite and within Throw (the core's
-- intents, and a sweep of poses on every head, so the check bites while the core gives no aim), a track with no cue
-- map calm (no aim or BASELINE's light only), a track with no tempo refused with one warning, a track before its length
-- is known waiting with none, an unknown scene name refused, HAMMER's mirror plane along the pit's length, the scene
-- set from Kit, and no new table per step after a track's first. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/eclipse_show.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs and gives back studio/build/Plan.luau. It prints one line per test and ends with the totals;
-- it exits with an error when a test fails.
local EclipseShow = require("../../client/EclipseShow")
local EclipseManifest = require("../../client/EclipseManifest")
local Stats = require("../../client/EclipseShadowStats")
local Names = require("../../client/EclipseShowNames")
local Manifest = require("../../client/Show/Manifest")
local ShowCore = require("../../client/Show/ShowCore")
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local TrackData = require("../../client/Show/TrackData")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type FixtureIntent = ShowTypes.FixtureIntent
type BaselineLight = ShowTypes.BaselineLight
type ComfortPolicy = ShowTypes.ComfortPolicy
type Adapter = EclipseShow.Adapter
type TrackAnalysis = ShowTypes.TrackAnalysis

-- seconds: a stand-in length for an interim track, whose TimeLength the tests don't know (Kit holds no lengths; at
-- runtime the shadow passes the playing track's)
local STAND_IN_LENGTH = 180
-- seconds between the in-order run's frames, and how far it runs
local FRAME = 1 / 30
local RUN = 40
-- song times sampled on each track: its start, inside and at its end
local SAMPLES = { 0, 0.5, 7.25, 16.05, 33.3, 61, 119.9 }
-- the BASELINE light the calm check's source gives every head
local LIGHT = 0.4
local TOL = 1e-9
-- the poses swept on every head for the aim check: pan and tilt shares of each axis' range
local POSE_SHARES = { 0, 0.25, 0.5, 0.75, 1 }
-- a key on neither list, with no tempo and no cue map
local NO_TEMPO_KEY = "EclipseShowTestNoTempo"
-- no logged analyses: every track on the interim one
local NO_TRACKS: { [string]: TrackAnalysis } = table.freeze({})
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

local function finite(x: number): boolean
	return x == x and x ~= math.huge and x ~= -math.huge
end

local manifest = EclipseManifest.build(Plan, Kit)
local SHOW = Kit.ClubLife.Show
local comfort: ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_MAX_RATE, reduceMotion = false }

local DARK: BaselineLight = table.freeze({ intensity = 0 })
local LIT: BaselineLight = table.freeze({ intensity = LIGHT })
local function dark(_id: string, _t: number, _b: number): BaselineLight
	return DARK
end
local function lit(_id: string, _t: number, _b: number): BaselineLight
	return LIT
end

-- the logged analyses with one key left out
local function without(key: string): { [string]: TrackAnalysis }
	local copy = table.clone(TrackData)
	copy[key] = nil
	return copy
end

-- an adapter over the given Kit view and analyses (TrackData when nil), its warnings collected
local function adapterOf(
	kit: any,
	source: ShowTypes.BaselineSource?,
	analyses: { [string]: TrackAnalysis }?
): (Adapter, { string })
	local warnings: { string } = {}
	local made = EclipseShow.new({
		manifest = manifest,
		kit = kit,
		tracks = if analyses ~= nil then analyses else TrackData,
		baselineSource = if source ~= nil then source else dark,
		warn = function(message: string)
			table.insert(warnings, message)
		end,
	})
	assert(made.ok, "EclipseShow.new failed")
	return made.value, warnings
end

-- Kit with ClubLife's Tempo, Cues or Show replaced
local function kitWith(tempo: { [string]: number }?, cues: { [string]: string }?, show: { [string]: any }?): any
	local life = Kit.ClubLife
	return {
		Detail = Kit.Detail,
		ClubLife = {
			Tempo = if tempo ~= nil then tempo else life.Tempo,
			Cues = if cues ~= nil then cues else life.Cues,
			Rave = life.Rave,
			Show = if show ~= nil then show else life.Show,
		},
	}
end

-- every track ECLIPSE plays, both lists
local tracks: { string } = {}
for _, list in { Kit.Sound.Playlists.Eclipse, Kit.Sound.Party.Eclipse } do
	for _, key in list do
		table.insert(tracks, key)
	end
end

-- a copy of the intents' fields
local function snapshot(out: { FixtureIntent }, count: number): { { [string]: any } }
	local copy = {}
	for i = 1, count do
		local o = out[i]
		copy[i] = {
			fixtureId = o.fixtureId,
			pan = o.pan,
			tilt = o.tilt,
			speed = o.speed,
			intensity = o.intensity,
			beamWidth = o.beamWidth,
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
		for field in b[i] do
			eq(x[field] ~= nil, true, string.format("%s: head %d %s only after the seek", what, i, field))
		end
	end
end

-- every aim point an adapter gives is finite and within Throw of its head
local function checkAims(adapter: Adapter, out: { FixtureIntent }, count: number, what: string)
	local stats = Stats.new(manifest.fixtures)
	for i = 1, count do
		local point = adapter:worldAim(i, out[i])
		if point ~= nil then
			local fits = Stats.aimFits(stats, manifest.fixtures[i].position, point, SHOW.Throw)
			assert(fits, what .. ": head " .. i .. "'s aim point is not finite or beyond Throw")
		end
	end
end

test("the manifest passes the core's validation and the schema version is the core's", function()
	assert(Manifest.validate(manifest).ok, "Manifest.validate failed")
	eq(manifest.schemaVersion, ShowNames.SchemaVersion, "schemaVersion")
end)

-- ShowNames' scenes by their field names, as Kit names them
local SCENE_BY_NAME: { [string]: ShowTypes.SceneId } = {
	Baseline = ShowNames.SceneId.Baseline,
	Orbit = ShowNames.SceneId.Orbit,
	Hammer = ShowNames.SceneId.Hammer,
}

test("Kit's scene set names ShowNames scenes, and every fit does", function()
	local cfg = EclipseShow.config(manifest, Kit, TrackData, tracks[1], STAND_IN_LENGTH, dark, function() end)
	assert(cfg.ok, "config failed")
	eq(#cfg.value.scenes, #SHOW.Scenes, "scenes")
	for i, name in SHOW.Scenes do
		eq(cfg.value.scenes[i], SCENE_BY_NAME[name], "scene " .. name)
	end
	for name in SHOW.Fits do
		assert(cfg.value.fits[SCENE_BY_NAME[name]] ~= nil, "fit " .. name)
	end
end)

-- the intents an adapter gives at the sampled times all fit: one per head in order, finite, aims within Throw
local function checkSamples(adapter: Adapter, key: string, duration: number?)
	for _, t in SAMPLES do
		local out, count, reason = adapter:step(key, t, duration, comfort)
		eq(reason, nil, "reason at " .. t)
		eq(count, #manifest.fixtures, "count at " .. t)
		for i = 1, count do
			eq(out[i].fixtureId, manifest.fixtures[i].id, "fixture order")
			assert(finite(out[i].intensity), "intensity finite")
		end
		checkAims(adapter, out, count, key .. " at " .. t)
	end
end

-- the same song time gives the same intents in order and after a seek either way
local function checkSeeks(analyses: { [string]: TrackAnalysis }, key: string, duration: number?)
	local inOrder = adapterOf(Kit, nil, analyses)
	local seeking = adapterOf(Kit, nil, analyses)
	local want: { [number]: { { [string]: any } } } = {}
	local t = 0
	local frame = 0
	while t <= RUN do
		local out, count = inOrder:step(key, t, duration, comfort)
		if frame % 97 == 0 then
			want[frame] = snapshot(out, count)
		end
		frame += 1
		t = frame * FRAME
	end
	-- the seeking adapter visits the kept frames last first, then first again, never in order
	local frames: { number } = {}
	for f in want do
		table.insert(frames, f)
	end
	table.sort(frames, function(a, b)
		return a > b
	end)
	for _, f in frames do
		local out, count = seeking:step(key, f * FRAME, duration, comfort)
		sameIntents(want[f], snapshot(out, count), key .. " backward seek to frame " .. f)
	end
	local first = frames[#frames]
	local out, count = seeking:step(key, first * FRAME, duration, comfort)
	sameIntents(want[first], snapshot(out, count), key .. " forward seek to frame " .. first)
end

for _, key in tracks do
	test(
		key .. ": TrackData's analysis gives a valid config and Show, prepared ahead, stepped with no duration",
		function()
			assert(Kit.ClubLife.Tempo[key] ~= nil, "no tempo")
			local logged = TrackData[key]
			assert(logged ~= nil, "no TrackData analysis")
			eq(EclipseShow.sourceOf(TrackData, key), SOURCE.TrackData, "source")
			local cfg = EclipseShow.config(manifest, Kit, TrackData, key, nil, dark, function() end)
			assert(cfg.ok, "config failed")
			assert(rawequal(cfg.value.analysis, logged), "the config's analysis isn't TrackData's")
			eq(cfg.value.baselineScan.zoneId, Names.Zone.Pit, "scan zone")
			eq(cfg.value.baselineScan.alternateDuty, SHOW.AlternateDuty, "alternate duty")
			local built = ShowCore.new(cfg.value)
			assert(built.ok, "ShowCore.new failed: " .. (if not built.ok then built.reason else ""))
			eq(built.value.score.fallback, nil, "the plan fell back")
			local adapter, warnings = adapterOf(Kit)
			eq(adapter:sourceOf(key), SOURCE.TrackData, "adapter source")
			local prepared = adapter:prepare(key)
			assert(prepared.ok, "prepare failed")
			local again = adapter:prepare(key, STAND_IN_LENGTH)
			assert(again.ok and rawequal(again.value, prepared.value), "a duration recompiled a TrackData track")
			checkSamples(adapter, key, nil)
			local _, count = adapter:step(key, 1, 0, comfort)
			eq(count, #manifest.fixtures, "a TrackData track waits on no TimeLength")
			eq(#warnings, 0, "warnings")
			print("SOURCE  " .. key .. ": " .. adapter:sourceOf(key))
		end
	)

	test(key .. ": left out of the analyses, the interim analysis gives a valid config and Show", function()
		local analyses = without(key)
		eq(EclipseShow.sourceOf(analyses, key), SOURCE.Interim, "source")
		local cfg = EclipseShow.config(manifest, Kit, analyses, key, STAND_IN_LENGTH, dark, function() end)
		assert(cfg.ok, "config failed")
		eq(cfg.value.analysis.key, key, "analysis key")
		assert(not rawequal(cfg.value.analysis, TrackData[key]), "the interim config took TrackData's analysis")
		eq(cfg.value.analysis.duration, STAND_IN_LENGTH, "the interim analysis's length is the duration passed")
		local built = ShowCore.new(cfg.value)
		assert(built.ok, "ShowCore.new failed")
		eq(built.value.score.fallback, nil, "the plan fell back")
		local adapter, warnings = adapterOf(Kit, nil, analyses)
		eq(adapter:sourceOf(key), SOURCE.Interim, "adapter source")
		checkSamples(adapter, key, STAND_IN_LENGTH)
		eq(#warnings, 0, "warnings")
	end)

	test(key .. ": the same song time gives the same intents in order and after a seek, on TrackData", function()
		checkSeeks(TrackData, key, nil)
	end)

	test(key .. ": the same song time gives the same intents in order and after a seek, on the interim", function()
		checkSeeks(without(key), key, STAND_IN_LENGTH)
	end)
end

test("only a key absent from TrackData uses the interim analysis", function()
	local adapter = adapterOf(Kit)
	for key in TrackData do
		eq(adapter:sourceOf(key), SOURCE.TrackData, key .. "'s source")
	end
	eq(TrackData[NO_TEMPO_KEY], nil, "the no-tempo key has an analysis")
	eq(adapter:sourceOf(NO_TEMPO_KEY), SOURCE.Interim, "an absent key's source")
end)

test("every head's world aim point at a sweep of poses is finite and exactly Throw along its beam", function()
	local adapter = adapterOf(Kit)
	local stats = Stats.new(manifest.fixtures)
	for i, f in manifest.fixtures do
		local l = f.limits
		assert(l ~= nil, f.id .. " has no limits")
		for _, ps in POSE_SHARES do
			for _, ts in POSE_SHARES do
				local intent: FixtureIntent = {
					fixtureId = f.id,
					pan = l.panMin + ps * (l.panMax - l.panMin),
					tilt = l.tiltMin + ts * (l.tiltMax - l.tiltMin),
					intensity = 0,
					valid = true,
				}
				local point = adapter:worldAim(i, intent)
				assert(point ~= nil, "no point")
				assert(Stats.aimFits(stats, f.position, point, SHOW.Throw), f.id .. ": beyond Throw or not finite")
				local d = math.sqrt(
					(point.x - f.position.x) ^ 2 + (point.y - f.position.y) ^ 2 + (point.z - f.position.z) ^ 2
				)
				assert(math.abs(d - SHOW.Throw) <= 1e-6 * SHOW.Throw, f.id .. ": not at Throw")
			end
		end
		eq(adapter:worldAim(i, { fixtureId = f.id, intensity = 0, valid = true }), nil, "no aim gives no point")
	end
	eq(stats.badAim, 0, "badAim")
end)

test("a track with no cue map stays calm: no aim, or BASELINE's light only", function()
	local key = tracks[1]
	local adapter, warnings = adapterOf(kitWith(nil, {}, nil), lit, NO_TRACKS)
	for _, t in SAMPLES do
		local out, count, reason = adapter:step(key, t, STAND_IN_LENGTH, comfort)
		eq(reason, nil, "reason")
		eq(count, #manifest.fixtures, "count")
		for i = 1, count do
			local o = out[i]
			local calm = (o.pan == nil and o.tilt == nil)
				or math.abs(o.intensity - math.min(LIGHT, SHOW.HardMax)) <= TOL
			assert(calm, "head " .. i .. " at " .. t .. " is neither unaimed nor BASELINE's light")
		end
	end
	eq(#warnings, 0, "warnings")
end)

test("a track with no tempo is refused with one warning, every step", function()
	local adapter, warnings = adapterOf(kitWith({}, nil, nil))
	for _, t in SAMPLES do
		local _, count, reason = adapter:step(NO_TEMPO_KEY, t, STAND_IN_LENGTH, comfort)
		eq(count, 0, "count")
		eq(reason, ShowNames.Reason.Unknown, "reason")
	end
	eq(#warnings, 1, "warnings")
	eq(adapter:sceneAt(NO_TEMPO_KEY, 1), nil, "scene")
end)

test("an interim track before its length is known waits with no warning, then compiles", function()
	local key = tracks[1]
	local adapter, warnings = adapterOf(Kit, nil, without(key))
	local _, count, reason = adapter:step(key, 0, 0, comfort)
	eq(count, 0, "count while waiting")
	eq(reason, ShowNames.Reason.Unknown, "reason while waiting")
	local _, empty, unknown = adapter:step(key, 0, nil, comfort)
	eq(empty, 0, "count with no duration")
	eq(unknown, ShowNames.Reason.Unknown, "reason with no duration")
	local early = adapter:prepare(key)
	eq(early.ok, false, "prepare with no duration")
	eq(#warnings, 0, "warnings while waiting")
	local _, after, none = adapter:step(key, 0, STAND_IN_LENGTH, comfort)
	eq(after, #manifest.fixtures, "count once known")
	eq(none, nil, "reason once known")
end)

test("an unknown scene name is refused as invalid input", function()
	local show = table.clone(SHOW)
	show.Scenes = { "NotAScene" }
	local cfg = EclipseShow.config(
		manifest,
		kitWith(nil, nil, show),
		TrackData,
		tracks[1],
		STAND_IN_LENGTH,
		dark,
		function() end
	)
	eq(cfg.ok, false, "ok")
	if not cfg.ok then
		eq(cfg.reason, ShowNames.Reason.InvalidInput, "reason")
	end
end)

test("HAMMER's mirror plane runs through the pit's middle along its length", function()
	local cfg = EclipseShow.config(manifest, Kit, TrackData, tracks[1], STAND_IN_LENGTH, dark, function() end)
	assert(cfg.ok, "config failed")
	local h = cfg.value.hammer
	local pit
	for _, z in manifest.zones do
		if z.id == Names.Zone.Pit then
			pit = z
		end
	end
	assert(pit ~= nil, "no pit")
	eq(h.zoneId, pit.id, "zone")
	eq(h.planePoint.x, pit.center.x, "plane x")
	eq(h.planePoint.z, pit.center.z, "plane z")
	local long = if pit.halfExtents.x >= pit.halfExtents.z then pit.halfExtents.x else pit.halfExtents.z
	local alongX = long == pit.halfExtents.x
	eq(h.planeNormal.x, if alongX then 0 else 1, "normal x")
	eq(h.planeNormal.z, if alongX then 1 else 0, "normal z")
	eq(h.maximumMismatch, SHOW.Hammer.MaximumMismatchMeters / SHOW.MetersPerStud, "mismatch in studs")
end)

test("a step allocates no new intents table or intent after its track's first", function()
	local key = tracks[1]
	local adapter = adapterOf(Kit)
	local first, count = adapter:step(key, 1, STAND_IN_LENGTH, comfort)
	local held = table.clone(first)
	for k = 2, 50 do
		local again, n = adapter:step(key, k * FRAME, STAND_IN_LENGTH, comfort)
		assert(rawequal(again, first), "a new intents table")
		eq(n, count, "count")
		for i = 1, n do
			assert(rawequal(again[i], held[i]), "a new intent for head " .. i)
		end
	end
end)

test("the shadow's counts: aimed, the rate share, forget, jumps and aim checks", function()
	local stats = Stats.new(manifest.fixtures)
	local f = manifest.fixtures[1]
	local l = f.limits
	assert(l ~= nil, "no limits")
	local out: { FixtureIntent } = {}
	for i, fx in manifest.fixtures do
		out[i] = { fixtureId = fx.id, intensity = 0, valid = true }
	end
	out[1].pan, out[1].tilt = 0, l.tiltMin
	Stats.observe(stats, out, #out, FRAME)
	eq(stats.aimed, 1, "aimed")
	eq(stats.rate, 0, "no step on the first aimed frame")
	-- half the pan cap's step in one frame
	out[1].pan = 0.5 * l.panVelocity * FRAME
	Stats.observe(stats, out, #out, FRAME)
	assert(math.abs(Stats.take(stats) - 0.5) <= TOL, "rate share")
	eq(stats.rate, 0, "take starts a new window")
	Stats.forget(stats)
	out[1].pan = 10
	Stats.observe(stats, out, #out, FRAME)
	eq(stats.rate, 0, "a forgotten pose measures no step")
	eq(stats.frames, 3, "frames")
	assert(Stats.jumped(10, 5, FRAME, 1, 0.5), "a seek is a jump")
	assert(not Stats.jumped(5 + FRAME, 5, FRAME, 1, 0.5), "a frame's run is no jump")
	local far = { x = f.position.x + 2 * SHOW.Throw, y = f.position.y, z = f.position.z }
	assert(not Stats.aimFits(stats, f.position, far, SHOW.Throw), "beyond Throw")
	local nan = { x = 0 / 0, y = 0, z = 0 }
	assert(not Stats.aimFits(stats, f.position, nan, SHOW.Throw), "not finite")
	eq(stats.badAim, 2, "badAim")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("eclipse_show: " .. table.concat(failed, ", "))
end
