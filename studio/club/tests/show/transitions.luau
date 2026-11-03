--!strict
-- Offline tests for the show core's scene entries and exits (studio/club/client/Show/Transitions.luau, through
-- ShowCore, and the light ceiling of CueFrame.cap) on the tests' synthetic rig (rig.luau) and the catalogue's heads
-- rows (specs.luau): the word resolution over every catalogue exit and entry, each transition word on the orbit and
-- hold_fan families (ORBIT and HAMMER as specs) and on COUNTERPOINT's row, deterministic and seek-equal across each
-- window, the heads' caps held or the window Downgraded, dark where the word says dark, every intensity within
-- [0, hardMax], reduced motion never raising an intensity, the window clipped to half a 4-beat cue, a track with
-- transitionBeats 0 equal to the default outside the windows, evaluateForced untouched, and a stub family's ceiling
-- capping its cue's light. Run from the repo root:
--     luau studio/club/tests/show/transitions.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local ShowCore = require("../../client/Show/ShowCore")
local ShowCompile = require("../../client/Show/ShowCompile")
local CueFrame = require("../../client/Show/CueFrame")
local Transitions = require("../../client/Show/Transitions")
local BeatMap = require("../../client/Show/BeatMap")
local SceneTypes = require("../../client/Show/SceneTypes")
local Rows = require("./fixtures/scenespecs")
local Rig = require("./rig")
local Specs = require("./specs")

type ShowConfig = ShowTypes.ShowConfig
type Show = ShowTypes.Show
type SceneId = ShowTypes.SceneId
type SceneSpec = ShowTypes.SceneSpec
type FixtureIntent = ShowTypes.FixtureIntent
type ComfortPolicy = ShowTypes.ComfortPolicy
type Word = ShowTypes.Transition
type Zone = ShowTypes.Zone
type CuePlan = ShowCompile.CuePlan
type Compiled = ShowCompile.Compiled

local SCENE = ShowNames.SceneId
local REASON = ShowNames.Reason
local WORD = ShowNames.Transition
local NORMAL: ComfortPolicy = { flashMaxRate = 3, reduceMotion = false }
local CALM: ComfortPolicy = { flashMaxRate = 3, reduceMotion = true }
-- the frame step the window checks sample at, in seconds
local STEP = 1 / 120
-- how far a frame-difference rate may pass the cap: the fit check samples the path more coarsely than these frames
local RATE_SLACK = 0.1
-- a frame just after a boundary, in seconds, and how far a pose may move in it (the incoming cue's own motion)
local SEAM = 1e-3
local POSE_SLACK = 1e-2
-- a stub family's light ceiling
local STUB_CAP = 0.05
-- the window length the clipping test asks for, longer than half IGNITION's 4-beat cue
local CLIP_ASK = 3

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

local function snapshot(show: Show, t: number, comfort: ComfortPolicy): { FixtureIntent }
	local out: { FixtureIntent } = {}
	show.evaluate(t, comfort, out)
	return out
end

local function sameIntents(a: { FixtureIntent }, b: { FixtureIntent }, what: string)
	for i, x in a do
		local y = b[i]
		eq(x.pan, y.pan, what .. " pan " .. i)
		eq(x.tilt, y.tilt, what .. " tilt " .. i)
		eq(x.speed, y.speed, what .. " speed " .. i)
		eq(x.intensity, y.intensity, what .. " intensity " .. i)
		eq(x.valid, y.valid, what .. " valid " .. i)
		eq(x.reason, y.reason, what .. " reason " .. i)
	end
end

local function beatMap(config: ShowConfig): BeatMap.BeatMap
	local made = BeatMap.fromAnalysis(config.analysis)
	assert(made.ok, "beat map")
	return made.value
end

local function timeOf(map: BeatMap.BeatMap, beat: number): number
	return assert(BeatMap.timeAt(map, beat))
end

-- the score's windows in song time: { t0, t1, from, to } for every boundary not between two BASELINE cues
type Span = { t0: number, t1: number, from: SceneId, to: SceneId }
local function spans(config: ShowConfig, show: Show): { Span }
	local map = beatMap(config)
	local ask = if config.transitionBeats ~= nil then config.transitionBeats else Transitions.DEFAULT_BEATS
	local out: { Span } = {}
	local cues = show.score.cues
	for k = 1, #cues - 1 do
		local a, b = cues[k], cues[k + 1]
		if not (a.sceneId == SCENE.Baseline and b.sceneId == SCENE.Baseline) and ask > 0 then
			local w = math.min(ask, (a.endBeat - a.startBeat) / 2, (b.endBeat - b.startBeat) / 2)
			table.insert(
				out,
				{ t0 = timeOf(map, a.endBeat - w), t1 = timeOf(map, a.endBeat), from = a.sceneId, to = b.sceneId }
			)
		end
	end
	return out
end

local function inAny(list: { Span }, t: number): boolean
	for _, s in list do
		if t >= s.t0 and t < s.t1 then
			return true
		end
	end
	return false
end

-- an orbit-pattern scene's row on the rig's ORBIT geometry
local function orbitSpec(config: ShowConfig, scene: SceneId): SceneSpec
	local spec = Specs.spec(scene, Rig.PIT)
	spec.spreadShare = config.orbit.radiusShare
	spec.periodBeats = config.orbit.periodBeats
	return spec
end

-- a hold_fan scene's row on the rig's HAMMER geometry
local function fanSpec(config: ShowConfig, scene: SceneId): SceneSpec
	local h = config.hammer
	local spec = Specs.spec(scene, Rig.PIT, Specs.rigMirror())
	spec.periodBeats, spec.spreadShare = h.holdBeats, h.spreadShare
	spec.floor, spec.peak, spec.pulseEvery, spec.pulseWidth = h.floor, h.peak, h.every, h.width
	return spec
end

-- a drop-set track: the first phrase unlabelled (BASELINE), every other a drop, so SceneRules alternates the set's two
-- listed drop scenes (and opens the drop run with IGNITION when it is listed), every exit and entry set to word
local function wordConfig(word: Word, set: ShowTypes.SetKind): ShowConfig
	local hard = set == ShowNames.SetKind.Hard
	local scenes: { SceneId } = if hard
		then { SCENE.Baseline, SCENE.Hammer, SCENE.Fracture, SCENE.Ignition }
		else { SCENE.Baseline, SCENE.Orbit, SCENE.Counterpoint }
	local config = Rig.config(scenes)
	config.set = set
	for k, section in config.analysis.sections do
		if k > 1 then
			section.label = ShowNames.SectionLabel.Drop
		end
	end
	local specs: { [SceneId]: SceneSpec } = {}
	for _, scene in scenes do
		if scene ~= SCENE.Baseline then
			local row = Specs.row(scene)
			config.fits[scene] = { energy = 0.8, fluidity = 0.5, rare = row.rare }
			local spec = if hard then fanSpec(config, scene) else orbitSpec(config, scene)
			spec.entry, spec.exit = word, word
			specs[scene] = spec
		end
	end
	config.specs = specs
	return config
end

local SETS: { ShowTypes.SetKind } = { ShowNames.SetKind.Club, ShowNames.SetKind.Hard }

local WORDS: { Word } = {
	WORD.Crossfade,
	WORD.Morph,
	WORD.DarkTravel,
	WORD.BlackoutReveal,
	WORD.Collapse,
	WORD.Expansion,
	WORD.LayerRemoval,
	WORD.Freeze,
}

local function dark(word: Word): boolean
	return word == WORD.DarkTravel or word == WORD.BlackoutReveal
end

local function blends(word: Word): boolean
	return word == WORD.Morph or word == WORD.Collapse or word == WORD.Expansion or word == WORD.DarkTravel
end

-- the frame-to-frame joint rates of a and b within the fixture's caps at the intent's speed share
local function withinCaps(f: ShowTypes.Fixture, a: FixtureIntent, b: FixtureIntent, what: string)
	local limits, speed = f.limits, b.speed
	local p0, t0, p1, t1 = a.pan, a.tilt, b.pan, b.tilt
	if limits == nil or speed == nil or p0 == nil or t0 == nil or p1 == nil or t1 == nil then
		return
	end
	local k = speed * (1 + RATE_SLACK) / STEP
	assert(math.abs(p1 - p0) <= limits.panVelocity * k, what .. " pan rate")
	assert(math.abs(t1 - t0) <= limits.tiltVelocity * k, what .. " tilt rate")
end

-- one word's windows: lit or dark as the word says, within the caps, the intensity in range
local function checkWindows(config: ShowConfig, word: Word): number
	local show = build(config)
	local fixtures = config.manifest.fixtures
	local windows, played = spans(config, show), 0
	for _, s in windows do
		local previous: { FixtureIntent }? = nil
		local t = s.t0 + STEP
		while t < s.t1 - STEP do
			local frame = snapshot(show, t, NORMAL)
			for i, intent in frame do
				local what = string.format("%s %s->%s t %.3f fixture %d", word, s.from, s.to, t, i)
				assert(intent.intensity >= 0 and intent.intensity <= Rig.HARD_MAX, what .. " intensity range")
				if s.from ~= SCENE.Baseline and s.to ~= SCENE.Baseline then
					eq(intent.color, nil, what .. " the venue's colour")
				end
				if intent.reason ~= REASON.Downgraded then
					played += 1
					if dark(word) then
						eq(intent.intensity, 0, what .. " dark")
					end
					if previous ~= nil and blends(word) then
						withinCaps(fixtures[i], previous[i], intent, what)
					end
				end
			end
			previous, t = frame, t + STEP
		end
	end
	assert(#windows > 0, word .. ": the track has windows")
	return played
end

test("every catalogue exit and entry pair resolves to one word by precedence", function()
	local rank: { [Word]: number } = {}
	for k, word in Transitions.PRECEDENCE do
		rank[word] = k
	end
	for _, word in WORDS do
		assert(rank[word] ~= nil, "ranked " .. word)
		eq(Transitions.resolve(word, word), word, "agreeing " .. word)
	end
	for _, from in Rows do
		for _, into in Rows do
			local got = Transitions.resolve(from.exit, into.entry)
			local want = if rank[from.exit] <= rank[into.entry] then from.exit else into.entry
			eq(got, want, from.sceneId .. " -> " .. into.sceneId)
		end
	end
	eq(Transitions.resolve(WORD.BlackoutReveal, WORD.BlackoutReveal), WORD.BlackoutReveal, "VOID -> IGNITION")
	eq(Transitions.resolve(WORD.Freeze, WORD.DarkTravel), WORD.DarkTravel, "MACHINE -> HAMMER")
	eq(Transitions.resolve(WORD.Collapse, WORD.Expansion), WORD.Expansion, "TIDAL -> BLOOM")
	eq(Transitions.resolve(WORD.Morph, WORD.Crossfade), WORD.Morph, "ORBIT -> COUNTERPOINT")
end)

test(
	"each word on orbit (ORBIT, COUNTERPOINT) and hold_fan (HAMMER, FRACTURE, IGNITION): dark, caps or Downgraded",
	function()
		for _, set in SETS do
			for _, word in WORDS do
				local played = checkWindows(wordConfig(word, set), word)
				assert(played > 0, set .. " " .. word .. " plays somewhere without a downgrade")
			end
		end
	end
)

test("a window is deterministic and seek-equal", function()
	for _, word in WORDS do
		local config = wordConfig(word, ShowNames.SetKind.Hard)
		local show, again = build(config), build(wordConfig(word, ShowNames.SetKind.Hard))
		local times: { number } = {}
		for _, s in spans(config, show) do
			for k = 0, 4 do
				table.insert(times, s.t0 + (s.t1 - s.t0) * k / 5)
			end
		end
		local forward: { { FixtureIntent } } = {}
		for k, t in times do
			forward[k] = snapshot(show, t, NORMAL)
		end
		for k = #times, 1, -1 do
			sameIntents(snapshot(again, times[k], NORMAL), forward[k], word .. " seek back " .. k)
			sameIntents(snapshot(show, times[k], NORMAL), forward[k], word .. " again " .. k)
		end
	end
end)

test("reduced motion never raises an intensity or a speed inside a window; a calm cut is Downgraded", function()
	local cuts = 0
	for _, word in WORDS do
		local config = wordConfig(word, ShowNames.SetKind.Hard)
		local show = build(config)
		for _, s in spans(config, show) do
			local t = s.t0
			while t < s.t1 do
				local normal, calm = snapshot(show, t, NORMAL), snapshot(show, t, CALM)
				for i, c in calm do
					assert(c.intensity <= normal[i].intensity + 1e-12, word .. " calm intensity")
					if c.reason == REASON.Downgraded then
						cuts += 1
					end
					local cs = c.speed
					if cs ~= nil then
						assert(cs <= Rig.CALM + 1e-12, word .. " calm speed")
					end
				end
				t += STEP * 6
			end
		end
	end
	assert(cuts > 0, "the calm caps cut some windows, reason Downgraded")
end)

test("reduced motion: a dark word that can't fit prepositions dark and reveals on the incoming pose", function()
	local prepositioned = 0
	for _, word in { WORD.DarkTravel, WORD.BlackoutReveal } do
		local config = wordConfig(word, ShowNames.SetKind.Hard)
		local show = build(config)
		for _, s in spans(config, show) do
			local last = snapshot(show, s.t1 - STEP, CALM)
			local after = snapshot(show, s.t1 + SEAM, CALM)
			local t = s.t0 + STEP
			while t < s.t1 do
				for i, intent in snapshot(show, t, CALM) do
					local what = string.format("%s %s->%s t %.3f fixture %d", word, s.from, s.to, t, i)
					eq(intent.intensity, 0, what .. " dark under reduced motion")
					if intent.reason == REASON.Downgraded then
						prepositioned += 1
						eq(intent.pan, last[i].pan, what .. " held on the incoming pose")
						eq(intent.tilt, last[i].tilt, what .. " held tilt")
					end
				end
				t += STEP * 6
			end
			for i, intent in after do
				local p0, p1, t0, t1 = last[i].pan, intent.pan, last[i].tilt, intent.tilt
				if last[i].reason == REASON.Downgraded and p0 ~= nil and p1 ~= nil and t0 ~= nil and t1 ~= nil then
					assert(
						math.abs(p1 - p0) <= POSE_SLACK and math.abs(t1 - t0) <= POSE_SLACK,
						word .. " no swing at B " .. i
					)
				end
			end
		end
	end
	assert(prepositioned > 0, "the calm caps preposition some dark windows")
end)

test("the window is clipped to half IGNITION's 4-beat cue", function()
	local config = wordConfig(WORD.DarkTravel, ShowNames.SetKind.Hard)
	config.transitionBeats = CLIP_ASK
	local show = build(config)
	local ignition: ShowTypes.ScoreCue? = nil
	for _, cue in show.score.cues do
		if cue.sceneId == SCENE.Ignition then
			ignition = cue
		end
	end
	assert(ignition ~= nil, "the drop run opens with IGNITION")
	local b0, b1 = ignition.startBeat, ignition.endBeat
	eq(b1 - b0, Specs.row(SCENE.Ignition).durationBeats, "IGNITION's 4 beats")
	local map = beatMap(config)
	local half = (b1 - b0) / 2
	local function lit(beat: number): boolean
		for _, intent in snapshot(show, timeOf(map, beat), NORMAL) do
			if intent.intensity > 0 then
				return true
			end
		end
		return false
	end
	local eps = 0.05
	eq(lit(b0 - half - eps), true, "lit before the clipped window into IGNITION")
	eq(lit(b0 - half + eps), false, "dark inside it")
	eq(lit(b0 + eps), true, "IGNITION lit from its start")
	eq(lit(b1 - half - eps), true, "lit before the window out of IGNITION")
	eq(lit(b1 - half + eps), false, "dark inside it")
	eq(lit(b1 + eps), true, "the next cue lit")
	local later = b1 + Rig.PHRASE - (b1 % Rig.PHRASE)
	eq(lit(later - CLIP_ASK - eps), true, "lit before an unclipped window")
	eq(lit(later - CLIP_ASK + eps), false, "an unclipped window takes the whole ask")
end)

test("transitionBeats 0 equals the default outside the windows; evaluateForced has none", function()
	local base = wordConfig(WORD.Morph, ShowNames.SetKind.Hard)
	local none = wordConfig(WORD.Morph, ShowNames.SetKind.Hard)
	none.transitionBeats = 0
	local a, b = build(base), build(none)
	local windows = spans(base, a)
	eq(#spans(none, b), 0, "no windows at 0")
	local t, inside = 0, 0
	while t < Rig.analysis(Rig.BPM).duration do
		for _, comfort in { NORMAL, CALM } do
			local x, y = snapshot(a, t, comfort), snapshot(b, t, comfort)
			if inAny(windows, t) then
				inside += 1
			else
				sameIntents(x, y, string.format("outside t %.2f", t))
			end
		end
		for _, scene: SceneId in { SCENE.Hammer, SCENE.Fracture } do
			local fx, fy = {}, {}
			a.evaluateForced(scene, t, NORMAL, fx)
			b.evaluateForced(scene, t, NORMAL, fy)
			sameIntents(fx, fy, "forced " .. scene)
		end
		t += 0.11
	end
	assert(inside > 0, "some frames fall inside a window")
	local bad = wordConfig(WORD.Morph, ShowNames.SetKind.Hard)
	bad.transitionBeats = -1
	eq(ShowCore.new(bad).ok, false, "a negative window fails new")
end)

-- a copy of cue whose spec cue's compiled aims carry a ceiling of STUB_CAP
local function stubbed(cue: CuePlan): CuePlan
	local spec = assert(cue.spec, "a spec cue")
	local function withCap(compiled: SceneTypes.CompiledCue): SceneTypes.CompiledCue
		return {
			aim = compiled.aim,
			cap = function(_index: number, _songTime: number, _beat: number): number
				return STUB_CAP
			end,
		}
	end
	local copy: ShowCompile.SpecCue = {
		full = withCap(spec.full),
		calm = withCap(spec.calm),
		envelope = spec.envelope,
		slots = spec.slots,
		lit = spec.lit,
		reason = spec.reason,
	}
	return { cue = cue.cue, direction = cue.direction, full = cue.full, calm = cue.calm, spec = copy }
end

test("a stub family's ceiling caps its cue's light, an uncapped cue unchanged", function()
	local config = wordConfig(WORD.Crossfade, ShowNames.SetKind.Club)
	local map = beatMap(config)
	local zones: { [string]: Zone } = {}
	for _, zone in config.manifest.zones do
		zones[zone.id] = zone
	end
	local made = ShowCompile.compile(config, map, zones)
	assert(made.ok, "compile")
	local c = made.value
	local cues: { CuePlan } = {}
	for k, cue in c.cues do
		cues[k] = if k % 2 == 1 and cue.spec ~= nil then stubbed(cue) else cue
	end
	local capped: Compiled = table.clone(c)
	capped.cues = cues
	for k, cue in cues do
		local beat = (cue.cue.startBeat + cue.cue.endBeat) / 2
		local t = timeOf(map, beat)
		for i = 1, #c.fixtures do
			eq(CueFrame.cap(i, cue, t, beat, 1), if cue ~= c.cues[k] then STUB_CAP else nil, "cap " .. k)
		end
	end
	local windows = Transitions.compile(capped)
	local checked = 0
	for k, window in windows do
		local span = window.span
		local beat = (span.startBeat + span.endBeat) / 2
		local t = timeOf(map, beat)
		local u = (beat - span.startBeat) / (span.endBeat - span.startBeat)
		for i, plan in c.fixtures do
			local _, _, _, _, light = Transitions.sample(capped, window, i, plan, t, beat, 0, NORMAL, 1)
			local outCap = if cues[k] ~= c.cues[k] then STUB_CAP else math.huge
			local intoCap = if cues[k + 1] ~= c.cues[k + 1] then STUB_CAP else math.huge
			if window.full.light == WORD.Crossfade then
				local bound = (1 - u) * math.min(1, outCap) + u * math.min(1, intoCap)
				assert(light <= bound + 1e-12, "a capped side never passes its ceiling")
				checked += 1
			end
		end
	end
	assert(checked > 0, "some crossfades checked")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " transitions test(s) failed: " .. table.concat(failed, "; "))
end
