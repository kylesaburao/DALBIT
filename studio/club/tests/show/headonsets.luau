--!strict
-- Offline tests for the show core's head flash onsets (studio/club/client/Show/HeadOnsets.luau, through ShowCore's
-- show.onsets) on the tests' synthetic
-- rig (rig.luau) and the catalogue's heads rows (specs.luau): for every pulsing envelope (soft_pulse, alternating,
-- paired_pulse, event_pulse, impact), HAMMER without a spec and MACHINE, with the default transition windows, at a
-- constant and a changing tempo and at the stock and a slowed flash cap, every listed onset starts a pulse in
-- show.evaluate (a fixture's pulse share, its intensity less its intensity with pulses held, larger a hair after than
-- a hair before) and every pulse start a frame scan of the pulse shares finds is listed; MACHINE's move ceiling, a
-- dark word and a freeze drop pulses, a crossfade keeps the fading ones, and no windows list at least as many;
-- non-pulsing scenes list none; reduced motion lists none and a lower cap fewer; ids are deterministic, unique and
-- sorted; inside a cue no group's onsets come faster than the cap; each onset names its heads (manifest fixture ids,
-- once each) and HAMMER's and paired_pulse's two sides name no head in common; and on every list a test takes,
-- show.onsets equals, id, time, priority and emitters exactly, HeadOnsets.fromCompiled over a second, independent
-- compile of the same config.
-- Run from the repo root:
--     luau studio/club/tests/show/headonsets.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local ShowCore = require("../../client/Show/ShowCore")
local BeatMap = require("../../client/Show/BeatMap")
local HeadOnsets = require("../../client/Show/HeadOnsets")
local ShowCompile = require("../../client/Show/ShowCompile")
local Patterns = require("../../client/Show/Patterns")
local Transitions = require("../../client/Show/Transitions")
local Motion = require("../../client/Show/Motion")
local Rig = require("./rig")
local Specs = require("./specs")

type ShowConfig = ShowTypes.ShowConfig
type Show = ShowTypes.Show
type SceneId = ShowTypes.SceneId
type Onset = ShowTypes.Onset
type FixtureIntent = ShowTypes.FixtureIntent
type ComfortPolicy = ShowTypes.ComfortPolicy
type BeatMap = BeatMap.BeatMap

local SCENE = ShowNames.SceneId
local ENVELOPE = ShowNames.Envelope
local SIDE = Patterns.PairGroup
local NORMAL: ComfortPolicy = { flashMaxRate = 3, reduceMotion = false }
-- a cap that slows the rig's one-beat pulses at 128 BPM to four beats
local SLOW: ComfortPolicy = { flashMaxRate = 1, reduceMotion = false }
local CALM: ComfortPolicy = { flashMaxRate = 3, reduceMotion = true }
-- beats either side of an onset the frame is sampled at, well under every pulse width here
local HAIR = 0.02
-- the least rise in pulse share across a listed onset that counts as a pulse start (float error)
local RISE = 1e-9
-- the configs' calm share: reduced motion moves as full motion, so it differs from the frame by its pulses alone
local FULL_MOTION = 1
-- the frame scan's step in beats, a sample that keeps the suite inside the 5 s test budget (a pulse narrower than a
-- step may fall between two, and every start the scan does find is checked), and its rise tolerance
local SCAN_STEP = 0.25
local SCAN_TOLERANCE = 1e-9
-- seconds of float error a cap check absorbs
local RATE_SLACK = 1e-9
-- the changing tempo: the rig's beats to this beat, then this many seconds a beat (above the stock cap's rate)
local TEMPO_CHANGE_BEAT = 96
local FAST_BEAT = 0.3
-- the event mask: events closer than a beat, so the thinning bites
local EVENT_STEP = 0.75
-- the share of heads a partly lit scene lights
local PARTIAL_SHARE = 0.25
local WORD = ShowNames.Transition
-- MACHINE's slow heads: the share of the rig's caps they move at
local SLOW_HEADS = 0.2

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

local function build(config: ShowConfig): Show
	local made = ShowCore.new(config)
	if not made.ok then
		error("ShowCore.new failed: " .. made.reason, 2)
	end
	return made.value
end

-- the onsets of a second, independent compile of config: BeatMap, ShowCompile and Transitions as ShowCore.new runs them
local function recompiled(config: ShowConfig, comfort: ComfortPolicy): { Onset }
	local map = BeatMap.fromAnalysis(config.analysis)
	assert(map.ok, "beat map")
	local zones = ShowCompile.zonesOf(config)
	assert(ShowCompile.valid(config, zones), "valid config")
	local compiled = ShowCompile.compile(config, map.value, zones)
	if not compiled.ok then
		error("ShowCompile.compile failed: " .. compiled.reason, 3)
	end
	local made = HeadOnsets.fromCompiled(compiled.value, Transitions.compile(compiled.value), comfort)
	if not made.ok then
		error("HeadOnsets.fromCompiled failed: " .. made.reason, 3)
	end
	return made.value
end

-- show.onsets under comfort, checked equal (exactly) to a second compile's list
local function list(config: ShowConfig, show: Show, comfort: ComfortPolicy): { Onset }
	local made = show.onsets(comfort)
	if not made.ok then
		error("show.onsets failed: " .. made.reason, 2)
	end
	local onsets, again = made.value, recompiled(config, comfort)
	eq(#onsets, #again, "onsets as a second compile's")
	for i, o in onsets do
		local p = again[i]
		local named, again2 = o.emitters or {}, p.emitters or {}
		local same = #named == #again2
		for k, id in named do
			same = same and again2[k] == id
		end
		if o.id ~= p.id or o.time ~= p.time or o.priority ~= p.priority or not same then
			error(
				string.format(
					"onset %d: %s at %.17g differs from a second compile's %s at %.17g",
					i,
					o.id,
					o.time,
					p.id,
					p.time
				),
				2
			)
		end
	end
	return onsets
end

local function mapOf(config: ShowConfig): BeatMap
	local made = BeatMap.fromAnalysis(config.analysis)
	assert(made.ok, "beat map")
	return made.value
end

local function single(scene: SceneId): ShowConfig
	local config = Rig.config({ scene })
	config.calmShare = FULL_MOTION
	config.fits[scene] = { energy = 0.65, fluidity = 0.5, rare = false }
	if scene ~= SCENE.Hammer then
		config.specs = { [scene] = Specs.spec(scene, Rig.PIT, Specs.rigMirror()) }
	end
	return config
end

-- each pulsing kind's config, by name
local function pulsingConfigs(): { [string]: ShowConfig }
	local hammerSpec = Rig.config({ SCENE.Hammer })
	hammerSpec.calmShare = FULL_MOTION
	hammerSpec.specs = { [SCENE.Hammer] = Specs.spec(SCENE.Hammer, Rig.PIT, Specs.rigMirror()) }
	local alternating = single(SCENE.Fracture)
	local specs = alternating.specs
	assert(specs ~= nil, "alternating specs")
	specs[SCENE.Fracture].envelope = ENVELOPE.Alternating
	-- a quarter of the heads lit, dealt round four groups, so a group goes dark and lists nothing
	local partial = single(SCENE.Fracture)
	local partialSpecs = partial.specs
	assert(partialSpecs ~= nil, "partial specs")
	partialSpecs[SCENE.Fracture].envelope = ENVELOPE.Alternating
	partialSpecs[SCENE.Fracture].activeShare = PARTIAL_SHARE
	local events = single(SCENE.Fracture)
	local beats: { number } = {}
	for k = 0, #Rig.ENERGIES * Rig.PHRASE / EVENT_STEP - 1 do
		table.insert(beats, k * EVENT_STEP)
	end
	events.eventBeats = beats
	return {
		soft_pulse = single(SCENE.Bloom),
		event_pulse = events,
		event_every_beat = single(SCENE.Fracture),
		impact = single(SCENE.Ignition),
		impact_sectors = single(SCENE.Supernova),
		paired_pulse = hammerSpec,
		hammer = single(SCENE.Hammer),
		alternating = alternating,
		alternating_partial = partial,
		machine = single(SCENE.Machine),
	}
end

-- the config with its beats at the rig's tempo to TEMPO_CHANGE_BEAT and FAST_BEAT seconds a beat after
local function changingTempo(config: ShowConfig): ShowConfig
	local beats = config.analysis.beats
	for i = TEMPO_CHANGE_BEAT + 2, #beats do
		beats[i] = beats[i - 1] + FAST_BEAT
	end
	config.analysis.duration = beats[#beats]
	return config
end

-- the cue a beat falls in
local function cueAt(show: Show, beat: number): ShowTypes.ScoreCue?
	for _, cue in show.score.cues do
		if beat >= cue.startBeat and beat < cue.endBeat then
			return cue
		end
	end
	return nil
end

-- each fixture's pulse share at t: its intensity under comfort less its intensity with pulses held at floor (the
-- configs' calm share is 1, so reduced motion changes nothing else)
local function shares(show: Show, t: number, comfort: ComfortPolicy, out: { number })
	local live, held = {}, {}
	show.evaluate(t, comfort, live)
	show.evaluate(t, { flashMaxRate = comfort.flashMaxRate, reduceMotion = true }, held)
	for i, intent in live do
		out[i] = intent.intensity - held[i].intensity
	end
end

-- every listed onset starts a pulse: some fixture's pulse share a hair after is above its share a hair before. An
-- onset on the first knot has no frame before it (the clock holds there), so it is skipped
local function onsetsStartPulses(config: ShowConfig, show: Show, comfort: ComfortPolicy, what: string)
	local map = mapOf(config)
	local before: { number }, after: { number } = {}, {}
	for _, o in list(config, show, comfort) do
		local beat = BeatMap.beatAt(map, o.time)
		assert(beat ~= nil, "finite onset")
		if beat <= map.firstBeat then
			continue
		end
		local tb, ta = BeatMap.timeAt(map, beat - HAIR), BeatMap.timeAt(map, beat + HAIR)
		assert(tb ~= nil and ta ~= nil, "hair times")
		shares(show, tb, comfort, before)
		shares(show, ta, comfort, after)
		local rise = -math.huge
		for i, share in after do
			rise = math.max(rise, share - before[i])
		end
		assert(rise > RISE, string.format("%s: %s starts a pulse (rise %g)", what, o.id, rise))
	end
end

-- every pulse start a scan of the frames finds (a pulse share that rises after a step that didn't) is listed
local function pulsesAreListed(config: ShowConfig, show: Show, comfort: ComfortPolicy, what: string)
	local map = mapOf(config)
	local onsets = list(config, show, comfort)
	local times: { number } = {}
	for i, o in onsets do
		times[i] = o.time
	end
	local last = map.firstBeat + #map.times - 1
	local prev2: { number }, prev1: { number }, cur: { number } = {}, {}, {}
	local t2, t1 = 0, 0
	local steps = 0
	local beat = map.firstBeat
	while beat < last do
		local t = BeatMap.timeAt(map, beat)
		assert(t ~= nil, "scan time")
		shares(show, t, comfort, cur)
		if steps >= 2 then
			for i, share in cur do
				local rose = share > prev1[i] + SCAN_TOLERANCE
				local flat = prev1[i] <= prev2[i] + SCAN_TOLERANCE
				if rose and flat then
					local k = BeatMap.bisectRight(times, t + SCAN_TOLERANCE)
					local found = k > 0 and times[k] >= t2 - SCAN_TOLERANCE
					assert(found, string.format("%s: a pulse starts in [%g, %g] with no onset", what, t2, t))
				end
			end
		end
		prev2, prev1, cur = prev1, cur, prev2
		t2, t1 = t1, t
		steps += 1
		beat += SCAN_STEP
	end
	assert(steps > 2, "scanned")
end

test("every pulsing kind's onsets start pulses in the frames, at the stock and a slowed cap", function()
	for name, config in pulsingConfigs() do
		local show = build(config)
		eq(show.score.fallback, nil, name .. " planned")
		assert(cueAt(show, 0) ~= nil, name .. " plays")
		for _, comfort in { NORMAL, SLOW } do
			assert(#list(config, show, comfort) > 0, name .. " lists onsets")
			onsetsStartPulses(config, show, comfort, name .. " at " .. comfort.flashMaxRate)
		end
	end
end)

test("every pulse start the frames show is listed, at the stock and a slowed cap", function()
	for name, config in pulsingConfigs() do
		local show = build(config)
		for _, comfort in { NORMAL, SLOW } do
			pulsesAreListed(config, show, comfort, name .. " at " .. comfort.flashMaxRate)
		end
	end
end)

test("a changing tempo takes each pulse's own beat's subdivision", function()
	for name, config in pulsingConfigs() do
		local changed = changingTempo(config)
		local show = build(changed)
		onsetsStartPulses(changed, show, NORMAL, name .. " changing tempo")
		pulsesAreListed(changed, show, NORMAL, name .. " changing tempo")
	end
end)

test("non-pulsing scenes list no onsets", function()
	for _, scene: SceneId in { SCENE.Counterpoint, SCENE.Convergence, SCENE.Orbit } do
		local config = single(scene)
		eq(#list(config, build(config), NORMAL), 0, scene .. " lists none")
	end
	local plain = Rig.config({ SCENE.Baseline, SCENE.Orbit })
	eq(#list(plain, build(plain), NORMAL), 0, "BASELINE and ORBIT without a spec list none")
	local mixed = Rig.config({ SCENE.Counterpoint, SCENE.Bloom })
	mixed.fits[SCENE.Counterpoint] = { energy = 0.65, fluidity = 0.7, rare = false }
	mixed.fits[SCENE.Bloom] = { energy = 0.9, fluidity = 0.3, rare = false }
	mixed.specs = {
		[SCENE.Counterpoint] = Specs.spec(SCENE.Counterpoint, Rig.PIT),
		[SCENE.Bloom] = Specs.spec(SCENE.Bloom, Rig.PIT),
	}
	-- every phrase a drop, so the club set's drop scenes take turns
	for _, section in mixed.analysis.sections do
		section.label = ShowNames.SectionLabel.Drop
	end
	local show = build(mixed)
	local played: { [string]: boolean } = {}
	for _, cue in show.score.cues do
		played[cue.sceneId] = true
	end
	eq(played[SCENE.Counterpoint], true, "the mixed score plays COUNTERPOINT")
	eq(played[SCENE.Bloom], true, "the mixed score plays BLOOM")
	local map = mapOf(mixed)
	for _, o in list(mixed, show, NORMAL) do
		local beat = BeatMap.beatAt(map, o.time)
		assert(beat ~= nil, "finite onset")
		local cue = cueAt(show, beat)
		assert(cue ~= nil and cue.sceneId == SCENE.Bloom, o.id .. " inside a BLOOM cue")
	end
end)

test("reduced motion lists none and a lower cap fewer", function()
	for name, config in pulsingConfigs() do
		local show = build(config)
		eq(#list(config, show, CALM), 0, name .. " under reduced motion")
		local stock, slowed = #list(config, show, NORMAL), #list(config, show, SLOW)
		assert(slowed < stock, string.format("%s: %d at the slowed cap, %d at the stock", name, slowed, stock))
	end
end)

test("the same track always gives the same ids, unique and sorted by time then id", function()
	for name, config in pulsingConfigs() do
		local a = list(config, build(config), NORMAL)
		local b = list(config, build(config), NORMAL)
		eq(table.isfrozen(a), true, name .. " frozen")
		eq(#a, #b, name .. " count")
		local seen: { [string]: boolean } = {}
		for i, o in a do
			eq(o.id, b[i].id, name .. " id " .. i)
			eq(o.time, b[i].time, name .. " time " .. i)
			eq(o.priority, b[i].priority, name .. " priority " .. i)
			eq(seen[o.id], nil, name .. " unique " .. o.id)
			seen[o.id] = true
			if i > 1 then
				local p = a[i - 1]
				assert(p.time < o.time or (p.time == o.time and p.id < o.id), name .. " sorted at " .. i)
			end
		end
	end
end)

test("priorities rank impact over the pairs over events over soft pulses", function()
	local p = HeadOnsets.Priority
	eq(table.isfrozen(p), true, "frozen")
	assert(p[ENVELOPE.Impact] > p[ENVELOPE.PairedPulse], "impact over paired")
	eq(p[ENVELOPE.PairedPulse], p[ENVELOPE.Alternating], "paired and alternating share a tier")
	assert(p[ENVELOPE.Alternating] > p[ENVELOPE.EventPulse], "alternating over events")
	assert(p[ENVELOPE.EventPulse] > p[ENVELOPE.SoftPulse], "events over soft")
	local configs = pulsingConfigs()
	local function first(name: string): number
		local config = configs[name]
		return list(config, build(config), NORMAL)[1].priority
	end
	eq(first("impact"), p[ENVELOPE.Impact], "IGNITION's onsets")
	eq(first("impact_sectors"), p[ENVELOPE.Impact], "SUPERNOVA's onsets")
	eq(first("hammer"), p[ENVELOPE.PairedPulse], "HAMMER takes paired_pulse's")
	eq(first("soft_pulse"), p[ENVELOPE.SoftPulse], "BLOOM's onsets")
end)

-- the onsets' beats
local function beatsOf(config: ShowConfig, onsets: { Onset }): { number }
	local map = mapOf(config)
	local out: { number } = {}
	for i, o in onsets do
		local beat = BeatMap.beatAt(map, o.time)
		assert(beat ~= nil, "finite onset")
		out[i] = beat
	end
	return out
end

test("MACHINE's move ceiling drops the pulses its moves cover", function()
	local config = single(SCENE.Machine)
	config.transitionBeats = 0
	-- slow heads, so a step's move runs over several beats' pulses
	for _, fixture in config.manifest.fixtures do
		local limits = fixture.limits
		if limits ~= nil then
			fixture.limits = Motion.scaledLimits(limits, SLOW_HEADS)
		end
	end
	local show = build(config)
	local beats = beatsOf(config, list(config, show, NORMAL))
	local listed: { [number]: boolean } = {}
	for _, beat in beats do
		listed[beat] = true
	end
	-- every head lit in two mirror groups taking turns: every beat of every cue has a group pulsing
	local dropped = 0
	for _, cue in show.score.cues do
		for beat = cue.startBeat, cue.endBeat - 1 do
			if not listed[beat] then
				dropped += 1
			end
		end
	end
	assert(dropped > 0, "some pulses held at floor by a move")
	assert(#beats > 0, "the rest listed")
	onsetsStartPulses(config, show, NORMAL, "MACHINE without windows")
	pulsesAreListed(config, show, NORMAL, "MACHINE without windows")
end)

-- BLOOM with both words set to word
local function bloomWith(word: ShowTypes.Transition): ShowConfig
	local config = single(SCENE.Bloom)
	local specs = config.specs
	assert(specs ~= nil, "bloom specs")
	specs[SCENE.Bloom].entry = word
	specs[SCENE.Bloom].exit = word
	return config
end

-- how many onsets fall in the windows that end each cue but the last
local function inWindows(config: ShowConfig, show: Show): number
	local count = 0
	local cues = show.score.cues
	for _, beat in beatsOf(config, list(config, show, NORMAL)) do
		for k = 1, #cues - 1 do
			if beat >= cues[k].endBeat - Transitions.DEFAULT_BEATS and beat < cues[k].endBeat then
				count += 1
			end
		end
	end
	return count
end

test("a dark window drops the outgoing cue's pulses, a crossfade fades them", function()
	local dark, fade = bloomWith(WORD.BlackoutReveal), bloomWith(WORD.Crossfade)
	local darkShow, fadeShow = build(dark), build(fade)
	eq(inWindows(dark, darkShow), 0, "blackout_reveal lists none in its windows")
	assert(inWindows(fade, fadeShow) > 0, "crossfade lists the fading pulses")
	local freeze = bloomWith(WORD.Freeze)
	eq(inWindows(freeze, build(freeze)), 0, "freeze holds the look")
	local configs: { [string]: ShowConfig } = { dark = dark, fade = fade, freeze = freeze }
	for name, config in configs do
		local show = build(config)
		onsetsStartPulses(config, show, NORMAL, name)
		pulsesAreListed(config, show, NORMAL, name)
	end
end)

test("no windows list at least as many onsets as the default windows", function()
	local fewer = 0
	for name, config in pulsingConfigs() do
		local windowed = #list(config, build(config), NORMAL)
		config.transitionBeats = 0
		local bare = #list(config, build(config), NORMAL)
		assert(bare >= windowed, string.format("%s: %d without windows, %d with", name, bare, windowed))
		if bare > windowed then
			fewer += 1
		end
	end
	assert(fewer > 0, "some windows drop pulses")
end)

-- the group tags an id covers
local function tagsOf(o: Onset): { string }
	local parts = string.split(o.id, HeadOnsets.Id.Separator)
	return string.split(parts[#parts - 1], HeadOnsets.Id.Joiner)
end

local function cueOf(o: Onset): string
	return string.split(o.id, HeadOnsets.Id.Separator)[1]
end

test("inside a cue no group's onsets come faster than the flash cap", function()
	for name, config in pulsingConfigs() do
		for _, comfort in { NORMAL, SLOW } do
			local gap = 1 / comfort.flashMaxRate - RATE_SLACK
			local lastAny: { [string]: number } = {}
			local lastGroup: { [string]: number } = {}
			for _, o in list(config, build(config), comfort) do
				local cue = cueOf(o)
				local any = lastAny[cue]
				assert(
					any == nil or o.time - any >= gap,
					string.format("%s: %s %g s after", name, o.id, o.time - (any or 0))
				)
				lastAny[cue] = o.time
				for _, tag in tagsOf(o) do
					local key = cue .. HeadOnsets.Id.Separator .. tag
					local was = lastGroup[key]
					assert(was == nil or o.time - was >= gap, string.format("%s: group %s too fast", name, key))
					lastGroup[key] = o.time
				end
			end
		end
	end
end)

test("paired groups take turns and coinciding groups share one onset", function()
	local configs = pulsingConfigs()
	for _, name in { "hammer", "paired_pulse" } do
		local config = configs[name]
		local onsets = list(config, build(config), NORMAL)
		local a, b = 0, 0
		for _, o in onsets do
			local tags = tagsOf(o)
			eq(#tags, 1, name .. " one side an instant")
			if tags[1] == SIDE.A then
				a += 1
			else
				b += 1
			end
		end
		assert(a > 0 and b > 0, name .. " both sides pulse")
	end
	local alternating = configs.alternating
	local seen: { [number]: boolean } = {}
	for _, o in list(alternating, build(alternating), NORMAL) do
		assert(not seen[o.time], "one onset an instant")
		seen[o.time] = true
	end
end)

test("each onset names its heads, and paired sides name none in common", function()
	for name, config in pulsingConfigs() do
		local ids: { [string]: boolean } = {}
		for _, f in config.manifest.fixtures do
			ids[f.id] = true
		end
		for _, o in list(config, build(config), NORMAL) do
			local named = o.emitters
			assert(named ~= nil and #named > 0, name .. ": " .. o.id .. " names no head")
			for k, id in named do
				assert(ids[id], name .. ": " .. o.id .. " names " .. id .. ", no head of the manifest")
				assert(k == 1 or named[k - 1] ~= id, name .. ": " .. o.id .. " names " .. id .. " twice")
			end
		end
	end
	local configs = pulsingConfigs()
	for _, name in { "hammer", "paired_pulse" } do
		local config = configs[name]
		local sides: { [string]: { [string]: boolean } } = { [SIDE.A] = {}, [SIDE.B] = {} }
		for _, o in list(config, build(config), NORMAL) do
			local side = sides[tagsOf(o)[1]]
			for _, id in o.emitters or {} do
				side[id] = true
			end
		end
		assert(next(sides[SIDE.A]) ~= nil and next(sides[SIDE.B]) ~= nil, name .. " both sides name heads")
		for id in sides[SIDE.A] do
			eq(sides[SIDE.B][id], nil, name .. " " .. id .. " on both sides")
		end
	end
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " headonsets test(s) failed: " .. table.concat(failed, "; "))
end
