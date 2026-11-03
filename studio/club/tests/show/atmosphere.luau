--!strict
-- Offline tests for the room's atmosphere (studio/club/client/Show/Atmosphere.luau): the analytic walk against many
-- small steps, seek invariance, each preset's behaviour, BASELINE spans, zones, the puffs (stable, inside their spans,
-- capped, cooled, unique ids, never replayed by EventCursor after a backward seek) and a sample that allocates
-- nothing, and two tracks sampled interleaved. Run from the repo root:
--     luau studio/club/tests/show/atmosphere.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The tests use their
-- own small calibration, so the expectations don't move when the venue's is tuned.
local Atmosphere = require("../../client/Show/Atmosphere")
local BeatMap = require("../../client/Show/BeatMap")
local EventCursor = require("../../client/Show/EventCursor")
local RoomMath = require("../../client/Show/RoomMath")
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")

type AtmosphereSpan = RoomTypes.AtmosphereSpan
type AtmosphereParams = RoomTypes.AtmosphereParams
type AtmosphereZone = RoomTypes.AtmosphereZone
type AtmospherePreset = RoomTypes.AtmospherePreset
type AtmosphereTrack = Atmosphere.AtmosphereTrack

local PRESET = RoomNames.AtmospherePreset
local ROLE = RoomNames.ColourRole

-- the analytic walk agrees with many small exact steps to this
local TOLERANCE = 1e-9
-- the small steps of the composition check, in seconds
local SMALL_STEP = 0.01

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

local function check(condition: boolean, what: string)
	if not condition then
		error(what, 2)
	end
end

local function near(a: number, b: number, what: string)
	if not (math.abs(a - b) <= TOLERANCE) then
		error(string.format("%s: expected %.17g, got %.17g", what, b, a), 2)
	end
end

local function shape(target: number, drift: number): RoomTypes.PresetShape
	return { target = target, drift = drift, lift = 0.5, mistShare = 0.25 }
end

local function params(): AtmosphereParams
	return {
		presets = {
			[PRESET.Clear] = shape(0.2, 0.01),
			[PRESET.Veil] = shape(1, 0.02),
			[PRESET.Velvet] = { target = 0.8, drift = 0.005, lift = 0.3, mistShare = 0.1 },
			[PRESET.Pressure] = shape(1.2, 0.03),
			[PRESET.PulseClouds] = shape(0.9, 0.04),
			[PRESET.Residual] = shape(0.5, 0.01),
			[PRESET.ImpactPlume] = shape(1.1, 0.05),
			[PRESET.FadeOut] = shape(0.3, 0.01),
		},
		sourceCap = 10,
		initialDensity = 0.4,
		baselineResponseSeconds = 20,
		fadeSteps = 8,
		transitionSeconds = 2,
		noiseInterval = 4,
		noiseDepth = 0.2,
		puffs = {
			enabled = true,
			share = 0.6,
			maxPerSong = 6,
			cooldown = 3,
			maxLate = 0.25,
			duration = 1.5,
			pulseIntensity = 0.5,
			impactIntensity = 1,
			emitterIds = { "n1", "n2" },
			seedKey = "track-a",
		},
	}
end

local function row(preset: AtmospherePreset, multiplier: number, responseSeconds: number): RoomTypes.AtmosphereRow
	return { preset = preset, multiplier = multiplier, responseSeconds = responseSeconds }
end

local function span(startTime: number, endTime: number, r: RoomTypes.AtmosphereRow?, puffTimes: { number }?)
	local s: AtmosphereSpan = { startTime = startTime, endTime = endTime, row = r, puffTimes = puffTimes }
	return s
end

local function every(startTime: number, endTime: number, step: number): { number }
	local out = {}
	local t = startTime
	while t < endTime do
		table.insert(out, t)
		t += step
	end
	return out
end

-- a track through every preset, a BASELINE span and a gap
local function showSpans(): { AtmosphereSpan }
	return {
		span(0, 10, row(PRESET.Clear, 0.5, 8)),
		span(10, 30, row(PRESET.Velvet, 0.8, 12)),
		span(30, 40, row(PRESET.Pressure, 1.15, 10)),
		span(40, 60, row(PRESET.PulseClouds, 0.95, 7), every(40, 60, 2)),
		span(60, 64, row(PRESET.ImpactPlume, 1.1, 6)),
		span(64, 70, row(PRESET.ImpactPlume, 1.15, 8)),
		span(70, 80, nil),
		span(85, 100, row(PRESET.Residual, 1, 12)),
		span(100, 120, row(PRESET.FadeOut, 0.7, 14)),
	}
end

local function zones(): { AtmosphereZone }
	return { { id = "pit", weight = 1, bias = 0 }, { id = "field", weight = 0.5, bias = 0.1 } }
end

local function compile(spans: { AtmosphereSpan }, p: AtmosphereParams?): AtmosphereTrack
	local outcome = Atmosphere.compile({ spans = spans, zones = zones(), params = if p ~= nil then p else params() })
	if not outcome.ok then
		error("compile failed: " .. outcome.reason, 2)
	end
	return outcome.value
end

local function sampleAt(track: AtmosphereTrack, zone: number, t: number): RoomTypes.AtmosphereSample?
	local out = Atmosphere.newSample()
	if Atmosphere.sample(track, zone, t, ROLE.Base, out) then
		return out
	end
	return nil
end

test("the analytic walk equals many small exact steps within 1e-9", function()
	local track = compile(showSpans())
	local rho, t = params().initialDensity, 0
	while t < 125 do
		local k = BeatMap.bisectRight(track.times, t)
		local stepEnd = math.min(t + SMALL_STEP, if track.times[k + 1] ~= nil then track.times[k + 1] else math.huge)
		rho = RoomMath.densityAt(rho, track.sources[k], track.losses[k], stepEnd - t)
		t = stepEnd
		near(Atmosphere.density(track, t), rho, string.format("density at %.3f", t))
	end
end)

test("the density is continuous at every segment start", function()
	local track = compile(showSpans())
	for k = 2, #track.times do
		local start = track.times[k]
		local before = RoomMath.densityAt(
			track.checkpoints[k - 1],
			track.sources[k - 1],
			track.losses[k - 1],
			start - track.times[k - 1]
		)
		near(track.checkpoints[k], before, "checkpoint " .. k)
		near(Atmosphere.density(track, start), before, "density at segment " .. k)
	end
end)

test("a sample is the same however its time is reached", function()
	local track = compile(showSpans())
	for _, t in { 5, 22.5, 35, 41.3, 62, 90, 110 } do
		local fresh = sampleAt(compile(showSpans()), 2, t)
		local out = Atmosphere.newSample()
		for _, other in { 119, 1, t + 3, t - 3, 50 } do
			Atmosphere.sample(track, 2, other, ROLE.Base, out)
		end
		check(Atmosphere.sample(track, 2, t, ROLE.Base, out), "sample at " .. t)
		check(fresh ~= nil, "fresh sample at " .. t)
		local f = fresh :: RoomTypes.AtmosphereSample
		check(out.density == f.density and out.lift == f.lift, "density and lift at " .. t)
		check(out.patchPhase == f.patchPhase and out.mistShare == f.mistShare, "phase and mist at " .. t)
	end
end)

test("clear settles lower than veil at the same multiplier", function()
	local clear = compile({ span(0, 100, row(PRESET.Clear, 1, 2)) })
	local veil = compile({ span(0, 100, row(PRESET.Veil, 1, 2)) })
	check(Atmosphere.density(clear, 99) < Atmosphere.density(veil, 99), "clear below veil")
	near(Atmosphere.density(veil, 99), params().presets[PRESET.Veil].target, "veil settles on its target")
end)

test("a steady preset settles on target times the multiplier", function()
	local track = compile({ span(0, 200, row(PRESET.Velvet, 0.8, 4)) })
	near(Atmosphere.density(track, 199), 0.8 * params().presets[PRESET.Velvet].target, "velvet target")
end)

test("residual decays monotonically", function()
	local track = compile({ span(0, 30, row(PRESET.Veil, 1, 2)), span(30, 90, row(PRESET.Residual, 1, 12)) })
	local last = Atmosphere.density(track, 30)
	for t = 31, 89 do
		local d = Atmosphere.density(track, t)
		check(d < last, "residual down at " .. t)
		last = d
	end
end)

test("pressure reaches the next span's target by its start when the cap allows", function()
	local track = compile({ span(0, 10, row(PRESET.Pressure, 1, 10)), span(10, 30, row(PRESET.Veil, 1.5, 8)) })
	near(Atmosphere.density(track, 10), 1.5 * params().presets[PRESET.Veil].target, "prepared at the reveal")
end)

test("pressure clamps to the cap when the need exceeds it", function()
	local p = params()
	p.sourceCap = 0.05
	local track = compile({ span(0, 10, row(PRESET.Pressure, 1, 10)), span(10, 30, row(PRESET.Veil, 1.5, 8)) }, p)
	check(track.sources[1] == p.sourceCap, "source at the cap")
	check(Atmosphere.density(track, 10) < 1.5 * p.presets[PRESET.Veil].target, "short of the target")
end)

test("pressure never asks for negative fog", function()
	local p = params()
	p.initialDensity = 5
	local track = compile({ span(0, 2, row(PRESET.Pressure, 1, 10)), span(2, 30, row(PRESET.Clear, 0.5, 8)) }, p)
	check(track.sources[1] == 0, "source clamped to 0")
	check(Atmosphere.density(track, 2) > 0.5 * p.presets[PRESET.Clear].target, "clearing needs more time")
end)

test("fade_out steps its source down and its density monotonically down", function()
	local track = compile({ span(0, 40, row(PRESET.Veil, 1.2, 4)), span(40, 80, row(PRESET.FadeOut, 0.7, 14)) })
	local last = Atmosphere.density(track, 40)
	for t = 40.5, 79.5, 0.5 do
		local d = Atmosphere.density(track, t)
		check(d <= last, "fade down at " .. t)
		last = d
	end
	local previous = math.huge
	for k, s in track.sources do
		if track.spanOf[k] == 2 then
			check(s <= previous, "source step " .. k)
			previous = s
		end
	end
	check(#track.sources >= params().fadeSteps, "fade steps present")
end)

test("BASELINE spans, gaps and the end return false but the density still decays", function()
	local track = compile(showSpans())
	for _, t in { 70, 75, 79.9, 82, 120, 500 } do
		check(sampleAt(track, 1, t) == nil, "no intent at " .. t)
	end
	check(sampleAt(track, 1, 69.9) ~= nil, "intent before BASELINE")
	check(Atmosphere.density(track, 84) < Atmosphere.density(track, 70), "decays across BASELINE and the gap")
	check(Atmosphere.density(track, 84) > 0, "decays, never cleared")
end)

test("zone weight and bias", function()
	local track = compile(showSpans())
	local pit = sampleAt(track, 1, 25) :: RoomTypes.AtmosphereSample
	local field = sampleAt(track, 2, 25) :: RoomTypes.AtmosphereSample
	local d = Atmosphere.density(track, 25)
	near(pit.density, d, "weight 1")
	near(field.density, d * 0.5 + 0.1, "weight 0.5 bias 0.1")
	local outcome = Atmosphere.compile({
		spans = { span(0, 10, row(PRESET.Clear, 0.1, 8)) },
		zones = { { id = "low", weight = 1, bias = -10 } },
		params = params(),
	})
	check(outcome.ok, "compile")
	if outcome.ok then
		check((sampleAt(outcome.value, 1, 5) :: RoomTypes.AtmosphereSample).density == 0, "clamped at 0")
	end
end)

test("lift, mistShare and patchPhase are continuous across adjacent scenes", function()
	local track = compile(showSpans())
	local epsilon = 1e-7
	local a = sampleAt(track, 1, 10 - epsilon) :: RoomTypes.AtmosphereSample
	local b = sampleAt(track, 1, 10) :: RoomTypes.AtmosphereSample
	check(math.abs(a.lift - b.lift) < 1e-6 and math.abs(a.mistShare - b.mistShare) < 1e-6, "crossing starts")
	check(math.abs(a.patchPhase - b.patchPhase) < 1e-6, "phase continuous")
	local settled = sampleAt(track, 1, 20) :: RoomTypes.AtmosphereSample
	near(settled.lift, params().presets[PRESET.Velvet].lift, "lift crossed")
	check(settled.role == ROLE.Base, "role copied")
	local out = Atmosphere.newSample()
	Atmosphere.sample(track, 1, 20, ROLE.Accent, out)
	check(out.role == ROLE.Accent, "accent role copied")
end)

test("invalid sample arguments return false", function()
	local track = compile(showSpans())
	local out = Atmosphere.newSample()
	check(not Atmosphere.sample(track, 0, 5, ROLE.Base, out), "zone 0")
	check(not Atmosphere.sample(track, 3, 5, ROLE.Base, out), "zone 3")
	check(not Atmosphere.sample(track, 1.5, 5, ROLE.Base, out), "zone 1.5")
	check(not Atmosphere.sample(track, 1, 0 / 0, ROLE.Base, out), "NaN time")
	check(not Atmosphere.sample(track, 1, math.huge, ROLE.Base, out), "infinite time")
	check(Atmosphere.sample(track, 1, -5, ROLE.Base, out), "before 0 reads as 0")
	near(out.density, params().initialDensity, "the initial density at 0")
end)

test("compile rejects invalid input", function()
	local function rejects(spans: { AtmosphereSpan }, p: AtmosphereParams, z: { AtmosphereZone }, what: string)
		local outcome = Atmosphere.compile({ spans = spans, zones = z, params = p })
		check(not outcome.ok, what)
		if not outcome.ok then
			check(outcome.reason == ShowNames.Reason.InvalidInput, what .. " reason")
		end
	end
	local good = { span(0, 10, row(PRESET.Clear, 1, 8)) }
	rejects({ span(5, 5, row(PRESET.Clear, 1, 8)) }, params(), zones(), "empty span")
	rejects({ span(0, 10, nil), span(5, 20, nil) }, params(), zones(), "overlap")
	rejects({ span(-1, 10, nil) }, params(), zones(), "before 0")
	rejects({ span(0, 10, row(PRESET.Clear, 1, 0)) }, params(), zones(), "response 0")
	rejects({ span(0, 10, row(PRESET.Clear, -1, 8)) }, params(), zones(), "negative multiplier")
	rejects({ span(0, 10, row(PRESET.PulseClouds, 1, 8), { 12 }) }, params(), zones(), "puff outside")
	local missing = params()
	missing.presets[PRESET.Clear] = nil
	rejects(good, missing, zones(), "missing shape")
	local steps = params()
	steps.fadeSteps = 0
	rejects(good, steps, zones(), "no fade steps")
	rejects(good, params(), { { id = "a", weight = 1, bias = 0 }, { id = "a", weight = 1, bias = 0 } }, "repeat id")
	rejects(good, params(), { { id = "a", weight = -1, bias = 0 } }, "negative weight")
end)

local function puffsOf(track: AtmosphereTrack): { RoomTypes.RoomEvent }
	return Atmosphere.puffs(track)
end

test("puffs are stable across compiles and inside their spans", function()
	local a, b = puffsOf(compile(showSpans())), puffsOf(compile(showSpans()))
	check(#a > 0 and #a == #b, "same count")
	local spans = showSpans()
	for i, e in a do
		local f = b[i]
		check(e.id == f.id and e.time == f.time and e.seed == f.seed and e.intensity == f.intensity, "same puff " .. i)
		check(e.family == RoomNames.EventFamily.Puffs, "family")
		check(e.recovery == ShowNames.Recovery.SkipOnSeek, "recovery")
		check(e.maxLate == params().puffs.maxLate and e.duration == params().puffs.duration, "maxLate and duration")
		local inside = false
		for _, s in spans do
			local r = s.row
			local puffing = r ~= nil and (r.preset == PRESET.PulseClouds or r.preset == PRESET.ImpactPlume)
			if puffing and e.time >= s.startTime and e.time < s.endTime then
				inside = true
			end
		end
		check(inside, "puff " .. e.id .. " inside a puffing span")
	end
end)

test("puffs keep the cap, the cooldown and unique ids", function()
	local list = puffsOf(compile(showSpans()))
	local p = params().puffs
	check(#list <= p.maxPerSong, "cap")
	local ids: { [string]: boolean } = {}
	for i, e in list do
		check(ids[e.id] == nil, "unique " .. e.id)
		ids[e.id] = true
		if i > 1 then
			check(e.time - list[i - 1].time >= p.cooldown, "cooldown before " .. e.id)
		end
	end
	local tight = params()
	tight.puffs.maxPerSong = 2
	check(#puffsOf(compile(showSpans(), tight)) == 2, "a smaller cap")
end)

test("impact_plume puffs at its span start and enabled false gives none", function()
	local list = puffsOf(compile({ span(0, 10, row(PRESET.ImpactPlume, 1, 6)) }))
	check(#list == 1 and list[1].time == 0, "one impact at the start")
	check(list[1].intensity == params().puffs.impactIntensity, "impact intensity")
	local off = params()
	off.puffs.enabled = false
	check(#puffsOf(compile(showSpans(), off)) == 0, "disabled")
end)

test("EventCursor over the puffs never replays an old puff after a backward seek", function()
	local list = puffsOf(compile(showSpans()))
	-- EventCursor reads a ShowEvent's own fields, so the cursor runs over each puff's ShowEvent view
	local views: { ShowTypes.ShowEvent } = table.create(#list)
	for i, e in list do
		views[i] = { id = e.id, time = e.time, maxLate = e.maxLate, recovery = e.recovery }
	end
	local made = EventCursor.new(views)
	check(made.ok, "cursor")
	if not made.ok then
		return
	end
	local cursor = made.value
	local fired: { [string]: number } = {}
	local function run(from: number, to: number, firstJumps: boolean)
		local t = from
		local jump = firstJumps
		while t <= to do
			local events = cursor.advance(1, t, jump)
			check(events ~= nil, "advance")
			for _, e in events :: { ShowTypes.ShowEvent } do
				fired[e.id] = (if fired[e.id] ~= nil then fired[e.id] else 0) + 1
			end
			jump = false
			t += 0.05
		end
	end
	cursor.reset(1, -0.01)
	run(0, 65, false)
	local count = 0
	for _, n in fired do
		check(n == 1, "fired once")
		count += 1
	end
	check(count > 0, "some fired")
	local seekTo = 30
	run(seekTo, 65, false) -- the first advance is backward: it resets the cursor there and fires nothing
	for _, e in list do
		local n = if fired[e.id] ~= nil then fired[e.id] else 0
		if e.time <= seekTo then
			check(n <= 1, "no replay of " .. e.id)
		else
			check(n <= 2, "once per pass " .. e.id)
		end
	end
	table.clear(fired)
	local landing = 10
	run(landing, 65, true) -- a jump: skip_on_seek, nothing at the landing
	for _, e in list do
		if e.time <= landing then
			check(fired[e.id] == nil, "nothing at or before the landing: " .. e.id)
		end
	end
end)

test("two tracks from different inputs sample independently when interleaved", function()
	local otherParams = params()
	otherParams.initialDensity = 2
	otherParams.noiseDepth = 0.7
	otherParams.puffs.seedKey = "track-b"
	local otherSpans = { span(0, 50, row(PRESET.Veil, 1.3, 4)), span(50, 120, row(PRESET.Residual, 1, 9)) }
	local times = { 3, 12.5, 33, 47, 61, 88, 111 }
	local function separate(spans: { AtmosphereSpan }, p: AtmosphereParams): { RoomTypes.AtmosphereSample }
		local track = compile(spans, p)
		local out = {}
		for i, t in times do
			out[i] = sampleAt(track, 2, t) :: RoomTypes.AtmosphereSample
		end
		return out
	end
	local aAlone, bAlone = separate(showSpans(), params()), separate(otherSpans, otherParams)
	local a, b = compile(showSpans()), compile(otherSpans, otherParams)
	local outA, outB = Atmosphere.newSample(), Atmosphere.newSample()
	for i, t in times do
		check(Atmosphere.sample(a, 2, t, ROLE.Base, outA), "a at " .. t)
		check(Atmosphere.sample(b, 2, t, ROLE.Accent, outB), "b at " .. t)
		local ea, eb = aAlone[i], bAlone[i]
		check(outA.density == ea.density and outA.patchPhase == ea.patchPhase and outA.lift == ea.lift, "a at " .. t)
		check(outB.density == eb.density and outB.patchPhase == eb.patchPhase and outB.lift == eb.lift, "b at " .. t)
		check(outA.role == ROLE.Base and outB.role == ROLE.Accent, "roles at " .. t)
	end
	local puffsA = puffsOf(a)
	check(#puffsOf(b) == 0 and #puffsA == #puffsOf(compile(showSpans())), "puffs per track")
end)

test("sample fills its buffer and allocates nothing", function()
	local track = compile(showSpans())
	local out = Atmosphere.newSample()
	local before = gcinfo()
	local hits = 0
	for _ = 1, 20 do
		for i = 0, 12000 do
			if Atmosphere.sample(track, 2, i * 0.01, ROLE.Base, out) then
				hits += 1
			end
		end
	end
	local after = gcinfo()
	check(hits > 0, "samples hit")
	check(after - before < 1, string.format("allocation grew %.3f KB", after - before))
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("atmosphere: " .. table.concat(failed, ", "))
end
