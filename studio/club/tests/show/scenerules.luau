--!strict
-- Offline tests for the show core's scene rule (studio/club/client/Show/SceneRules.luau, through ScenePlan.compile):
-- on synthetic tracks each clause (TrackCues' breaks and their hold to the next drop, builds, drops by set and mapped
-- onto the set's fit range, a short trailing phrase joining FINALE's, IGNITION on the first phrase of each drop run
-- only, SUPERNOVA on the peak with its tie and no-drop rules, AFTERGLOW after it unless that is the last phrase,
-- FINALE last, otherwise BASELINE or HYPNOSIS), no scene back to back, the empty-set and unplayable fallbacks with
-- their notes, a missing set read as the club set with a note, IGNITION's cue ids, determinism and BASELINE alone; then
-- every ECLIPSE
-- track of Show/TrackData with its set (Kit.Sound.Party.Eclipse the hard set, Kit.Sound.Playlists.Eclipse the club set)
-- follows the rule, printed as one TRACK line per track with its scene sequence. The fits are the tests' own, the
-- scene catalogue's feature centres (archive examples/presets.json), as Kit has none yet. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/scenerules.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs. It prints one line per test and ends with the totals; it exits with an error when a test
-- fails.
local ScenePlan = require("../../client/Show/ScenePlan")
local SceneRules = require("../../client/Show/SceneRules")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local BeatMap = require("../../client/Show/BeatMap")
local Energy = require("../../client/Show/Energy")
local KeyedRandom = require("../../client/Show/KeyedRandom")
local TrackData = require("../../client/Show/TrackData")
local Rig = require("./rig")
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

type ShowConfig = ShowTypes.ShowConfig
type ShowScore = ShowTypes.ShowScore
type ScoreCue = ShowTypes.ScoreCue
type SceneId = ShowTypes.SceneId
type SetKind = ShowTypes.SetKind
type SectionLabel = ShowTypes.SectionLabel
type Section = ShowTypes.Section
type SceneFit = ShowTypes.SceneFit
type TrackAnalysis = ShowTypes.TrackAnalysis

local SCENE = ShowNames.SceneId
local LABEL = ShowNames.SectionLabel
local SET = ShowNames.SetKind
local REASON = ShowNames.Reason

-- the tests' IGNITION length in beats (the catalogue's), and their phrase length
local IGNITION_BEATS = 4
local PHRASE = 32
-- the synthetic tracks' tempo
local BPM = 128
-- a label and energy shorthand for the synthetic tracks
local D: SectionLabel = LABEL.Drop
local B: SectionLabel = LABEL.Build
local K: SectionLabel = LABEL.Breakdown
local M: SectionLabel = LABEL.Main

local SETS: { SetKind } = { SET.Hard, SET.Club }

local FITS: { [SceneId]: SceneFit } = {
	[SCENE.Baseline] = { energy = 0.5, fluidity = 0.5, rare = false },
	[SCENE.Rest] = { energy = 0.08, fluidity = 0.9, rare = false },
	[SCENE.Nocturne] = { energy = 0.18, fluidity = 0.95, rare = false },
	[SCENE.Orbit] = { energy = 0.4, fluidity = 0.95, rare = false },
	[SCENE.Tidal] = { energy = 0.5, fluidity = 0.9, rare = false },
	[SCENE.Hypnosis] = { energy = 0.55, fluidity = 0.65, rare = false },
	[SCENE.Machine] = { energy = 0.78, fluidity = 0.25, rare = false },
	[SCENE.Hammer] = { energy = 0.9, fluidity = 0.12, rare = false },
	[SCENE.Fracture] = { energy = 0.8, fluidity = 0.3, rare = false },
	[SCENE.Convergence] = { energy = 0.65, fluidity = 0.45, rare = false },
	[SCENE.Void] = { energy = 0.08, fluidity = 0.7, rare = false },
	[SCENE.Bloom] = { energy = 0.92, fluidity = 0.85, rare = false },
	[SCENE.Ignition] = { energy = 0.98, fluidity = 0.35, rare = false },
	[SCENE.Supernova] = { energy = 1, fluidity = 0.5, rare = true },
	[SCENE.Afterglow] = { energy = 0.35, fluidity = 0.95, rare = false },
	[SCENE.Counterpoint] = { energy = 0.65, fluidity = 0.7, rare = false },
	[SCENE.Finale] = { energy = 0.55, fluidity = 0.8, rare = false },
}

local ALL: { SceneId } = {}
for id in FITS do
	table.insert(ALL, id)
end
table.sort(ALL)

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

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

-- IGNITION's spec: only its durationBeats matters to the plan
local function ignitionSpec(): ShowTypes.SceneSpec
	return {
		pattern = ShowNames.Pattern.HoldFan,
		grouping = ShowNames.Grouping.All,
		periodBeats = IGNITION_BEATS,
		envelope = ShowNames.Envelope.Impact,
		floor = 0.3,
		peak = 1,
		activeShare = 1,
		entry = ShowNames.Transition.BlackoutReveal,
		exit = ShowNames.Transition.Crossfade,
		durationBeats = IGNITION_BEATS,
		rare = false,
		zoneId = Rig.PIT,
		spreadShare = 0.7,
		groups = 1,
		pulseEvery = 1,
		pulseWidth = 0.5,
	}
end

-- a synthetic track: one section and one phrase per label, each at its energy; lead beats before the first phrase
local function analysis(labels: { SectionLabel }, energies: { number }, lead: number, tail: number?): TrackAnalysis
	local beat = 60 / BPM
	local extra = if tail ~= nil then tail else 0
	local count = lead + #labels * PHRASE + extra
	local beats, phrases, downbeats, sections = {}, {}, {}, {} :: { Section }
	for i = 0, count do
		table.insert(beats, i * beat)
		if i % 4 == 0 and i < count then
			table.insert(downbeats, i)
		end
	end
	if lead > 0 then
		table.insert(sections, { startBeat = 0, endBeat = lead, label = LABEL.Intro, energy = 0, confidence = 1 })
	end
	for k, label: SectionLabel in labels do
		local start = lead + (k - 1) * PHRASE
		table.insert(phrases, start)
		table.insert(
			sections,
			{ startBeat = start, endBeat = start + PHRASE, label = label, energy = energies[k], confidence = 1 }
		)
	end
	if extra > 0 then
		local start = lead + #labels * PHRASE
		table.insert(phrases, start)
		table.insert(sections, { startBeat = start, endBeat = count, label = LABEL.Outro, energy = 0, confidence = 1 })
	end
	local a = Rig.analysis(BPM)
	a.duration, a.beats, a.downbeats, a.phrases, a.sections = count * beat, beats, downbeats, phrases, sections
	return a
end

local function config(a: TrackAnalysis, set: SetKind?, scenes: { SceneId }?): ShowConfig
	local c = Rig.config(if scenes ~= nil then scenes else ALL)
	c.analysis = a
	c.fits = FITS
	c.specs = { [SCENE.Ignition] = ignitionSpec() }
	c.set = set
	return c
end

local function compile(c: ShowConfig): ShowScore
	local map = BeatMap.fromAnalysis(c.analysis)
	assert(map.ok, "beat map")
	return ScenePlan.compile(c, map.value, Energy.build(c.analysis, map.value))
end

-- each span's [start, end) as compile clips them, and their energies (Energy.mean over each)
local function spansOf(c: ShowConfig): ({ { number } }, { number })
	local mapped = BeatMap.fromAnalysis(c.analysis)
	assert(mapped.ok, "beat map")
	local map = mapped.value
	local energy = Energy.build(c.analysis, map)
	local spans = ScenePlan.phraseSpans(c.analysis.phrases, map.firstBeat, map.firstBeat + #map.times - 1)
	assert(spans ~= nil, "spans")
	local energies = {}
	for _, span in spans do
		local t0, t1 = BeatMap.timeAt(map, span[1]), BeatMap.timeAt(map, span[2])
		table.insert(energies, if t0 ~= nil and t1 ~= nil then Energy.mean(energy, t0, t1) else 0)
	end
	return spans, energies
end

local function byId(score: ShowScore): { [string]: ScoreCue }
	local out: { [string]: ScoreCue } = {}
	for _, c in score.cues do
		out[c.id] = c
	end
	return out
end

local function noteOn(score: ShowScore, id: string?): boolean
	local notes = score.notes
	if notes == nil then
		return false
	end
	for _, n in notes do
		if n.cueId == id then
			return true
		end
	end
	return false
end

-- the phrase cues' scenes in phrase order
local function scenesOf(score: ShowScore, n: number): { SceneId }
	local cues = byId(score)
	local out: { SceneId } = {}
	for k = 1, n do
		out[k] = cues[KeyedRandom.fromInt(k)].sceneId
	end
	return out
end

local function inSet(scene: SceneId, set: { SceneId }): boolean
	return table.find(set, scene) ~= nil
end

-- the score follows the rule (SceneRules' header), checked from the spans and labels on their own
local function follows(c: ShowConfig, score: ShowScore, set: SetKind)
	eq(score.fallback, nil, "fallback")
	local spans, energies = spansOf(c)
	local n = #spans
	local cues = byId(score)
	-- coverage, distinct ids and no scene back to back
	eq(score.cues[1].startBeat, c.analysis.firstBeat, "first cue at the first knot")
	eq(score.cues[#score.cues].endBeat, c.analysis.firstBeat + #c.analysis.beats - 1, "last cue at the last knot")
	for i = 2, #score.cues do
		local a, b = score.cues[i - 1], score.cues[i]
		eq(b.startBeat, a.endBeat, "cue " .. i .. " starts where the previous ends")
		check(b.endBeat > b.startBeat, "cue " .. i .. " empty")
		check(a.sceneId ~= b.sceneId or noteOn(score, b.id), "cue " .. i .. " repeats " .. b.sceneId)
	end
	local mapped = BeatMap.fromAnalysis(c.analysis)
	assert(mapped.ok, "beat map")
	local labelled, isDrop = SceneRules.labelSets(c.analysis, spans, mapped.value, set)
	local anyDrop, peak = false, nil :: number?
	for k = 1, n - 1 do
		anyDrop = anyDrop or isDrop[k]
	end
	for k = 1, n - 1 do
		if (isDrop[k] or not anyDrop) and (peak == nil or energies[k] > energies[peak]) then
			peak = k
		end
	end
	local supernovas = 0
	for k = 1, n do
		local id = KeyedRandom.fromInt(k)
		local cue = cues[id]
		check(cue ~= nil, "phrase " .. k .. " has its cue")
		local runStart = isDrop[k] and (k == 1 or not isDrop[k - 1]) and k < n
		local ignition = cues[KeyedRandom.fromInt(ScenePlan.ignitionIndex(k))]
		if runStart then
			check(ignition ~= nil, "phrase " .. k .. " starts a drop run: IGNITION")
			eq(ignition.sceneId, SCENE.Ignition, "phrase " .. k .. " IGNITION scene")
			eq(ignition.startBeat, spans[k][1], "IGNITION at the phrase start")
			eq(ignition.endBeat - ignition.startBeat, IGNITION_BEATS, "IGNITION's beats")
			eq(cue.startBeat, ignition.endBeat, "the phrase's scene after IGNITION")
		else
			eq(ignition, nil, "phrase " .. k .. " has no IGNITION")
		end
		local scene: SceneId = cue.sceneId
		supernovas += if scene == SCENE.Supernova then 1 else 0
		local want: { SceneId }
		if k == n then
			want = { SCENE.Finale }
		elseif k == peak then
			want = { SCENE.Supernova }
		elseif peak ~= nil and k == peak + 1 then
			want = { SCENE.Afterglow }
		else
			want = labelled[k]
		end
		check(
			inSet(scene, want) or (scene == SCENE.Baseline and noteOn(score, id)),
			"phrase " .. k .. " plays " .. scene
		)
	end
	eq(supernovas, if n > 1 then 1 else 0, "SUPERNOVA once")
end

local function line(score: ShowScore): string
	local parts = {}
	for _, cue in score.cues do
		table.insert(parts, if cue.sceneId == SCENE.Ignition then cue.sceneId .. "+" else cue.sceneId .. " ")
	end
	return (string.gsub(table.concat(parts), "%+ ", "+"))
end

test("each section plays its set: TrackCues' breaks and their hold, builds, drops by set, otherwise", function()
	local labels = { M, K, B, D, D, D, K, M, D, B, M }
	local energies = { 0.5, 0.1, 0.6, 0.9, 0.8, 0.8, 0.1, 0.3, 0.8, 0.6, 0.4 }
	for _, set: SetKind in SETS do
		local c = config(analysis(labels, energies, 0), set)
		local score = compile(c)
		follows(c, score, set)
		local scenes = scenesOf(score, #labels)
		check(inSet(scenes[2], SceneRules.BREAKS), "a breakdown starts a break, drop or no drop before it")
		check(inSet(scenes[7], SceneRules.BREAKS), "a breakdown after a drop run breaks")
		check(inSet(scenes[8], SceneRules.BREAKS) and scenes[8] ~= scenes[7], "the break holds to the next drop")
		eq(scenes[10], SCENE.Convergence, "a build after a drop is a build")
		eq(scenes[3], SCENE.Convergence, "build")
		eq(scenes[4], SCENE.Supernova, "the peak drop")
		eq(scenes[5], SCENE.Afterglow, "after the peak")
		check(inSet(scenes[6], SceneRules.DROPS[set]), set .. " drop")
		check(inSet(scenes[1], SceneRules.OTHERS), "otherwise")
		eq(scenes[11], SCENE.Finale, "the last phrase")
		eq(score.notes ~= nil and #score.notes, 0, "no notes")
	end
end)

test("IGNITION on the first phrase of each drop run only, the drop scene after it", function()
	local c = config(analysis({ M, D, D, D, M, D, D, M }, { 0.5, 0.9, 0.7, 0.7, 0.4, 0.8, 0.7, 0.5 }, 0), SET.Hard)
	local score = compile(c)
	follows(c, score, SET.Hard)
	local ignitions = 0
	for _, cue in score.cues do
		ignitions += if cue.sceneId == SCENE.Ignition then 1 else 0
	end
	eq(ignitions, 2, "one IGNITION per drop run")
	eq(byId(score)[KeyedRandom.fromInt(2)].sceneId, SCENE.Supernova, "the peak opens the first run, after IGNITION")
end)

test("SUPERNOVA once on the peak, the earlier on a tie, then AFTERGLOW; none after it on the last phrase", function()
	local tie = config(analysis({ M, D, M, D, M, M }, { 0.3, 0.9, 0.3, 0.9, 0.3, 0.3 }, 0), SET.Club)
	local scenes = scenesOf(compile(tie), 6)
	eq(scenes[2], SCENE.Supernova, "the earlier tie")
	eq(scenes[3], SCENE.Afterglow, "afterglow next")
	check(scenes[4] ~= SCENE.Supernova, "once")
	local late = config(analysis({ M, M, D, M }, { 0.3, 0.3, 0.9, 0.3 }, 0), SET.Club)
	local lateScenes = scenesOf(compile(late), 4)
	eq(lateScenes[3], SCENE.Supernova, "peak before the last")
	eq(lateScenes[4], SCENE.Finale, "FINALE, not AFTERGLOW, on the last phrase")
end)

test("the peak is among the drops when any, else among all phrases; the last phrase is never the peak", function()
	local drops = config(analysis({ M, D, M, M }, { 1, 0.6, 0.2, 0.2 }, 0), SET.Hard)
	eq(scenesOf(compile(drops), 4)[2], SCENE.Supernova, "the drop, not the louder main")
	local none = config(analysis({ M, K, M, M }, { 0.2, 0.1, 0.8, 1 }, 0), SET.Hard)
	local scenes = scenesOf(compile(none), 4)
	eq(scenes[3], SCENE.Supernova, "the loudest phrase but the last")
	eq(scenes[4], SCENE.Finale, "the last phrase")
end)

test("FINALE wins over everything on the last phrase, IGNITION included", function()
	local c = config(analysis({ M, M, D }, { 0.2, 0.3, 1 }, 0), SET.Hard)
	local score = compile(c)
	follows(c, score, SET.Hard)
	eq(scenesOf(score, 3)[3], SCENE.Finale, "finale")
	eq(byId(score)[KeyedRandom.fromInt(ScenePlan.ignitionIndex(3))], nil, "no IGNITION on the last phrase")
end)

test("no scene back to back: two builds give one a BASELINE downgrade with a note, drop runs alternate", function()
	local c = config(analysis({ M, B, B, D, D, D, D, M }, { 0.4, 0.6, 0.6, 1, 0.8, 0.8, 0.8, 0.4 }, 0), SET.Hard)
	local score = compile(c)
	follows(c, score, SET.Hard)
	local scenes = scenesOf(score, 8)
	check(scenes[2] ~= scenes[3], "the builds differ")
	check(scenes[2] == SCENE.Convergence or scenes[3] == SCENE.Convergence, "one build plays CONVERGENCE")
	local downgraded = if scenes[2] == SCENE.Convergence then 3 else 2
	eq(scenes[downgraded], SCENE.Baseline, "the other plays BASELINE")
	check(noteOn(score, KeyedRandom.fromInt(downgraded)), "with a note")
	for k = 5, 7 do
		check(scenes[k] ~= scenes[k - 1], "drop " .. k .. " differs from the one before")
	end
end)

test("an empty set falls back to BASELINE with a note; unplayable forced scenes give way to the label set", function()
	local scenes = { SCENE.Baseline, SCENE.Hypnosis, SCENE.Hammer, SCENE.Machine }
	local c = config(analysis({ M, D, D, K, M }, { 0.4, 1, 0.8, 0.1, 0.4 }, 0), SET.Hard, scenes)
	local score = compile(c)
	local got = scenesOf(score, 5)
	check(inSet(got[2], SceneRules.DROPS[SET.Hard]), "SUPERNOVA unplayable: the drop set")
	check(noteOn(score, KeyedRandom.fromInt(2)), "the peak's note (and IGNITION's)")
	check(inSet(got[3], SceneRules.DROPS[SET.Hard]) and got[3] ~= got[2], "no AFTERGLOW without SUPERNOVA")
	eq(got[4], SCENE.Baseline, "no break scene plays: BASELINE")
	check(noteOn(score, KeyedRandom.fromInt(4)), "the break's note")
	check(inSet(got[5], SceneRules.OTHERS), "FINALE unplayable: the label set")
	check(noteOn(score, KeyedRandom.fromInt(5)), "the last phrase's note")
	eq(byId(score)[KeyedRandom.fromInt(ScenePlan.ignitionIndex(2))], nil, "no IGNITION cue without IGNITION")
	for _, n in score.notes :: { ShowTypes.ScoreNote } do
		eq(n.reason, REASON.Downgraded, "note reason")
	end
end)

test("a missing set plays the club set with a whole-score note", function()
	local c = config(analysis({ M, D, D, D, M }, { 0.4, 1, 0.8, 0.8, 0.4 }, 0), nil)
	local score = compile(c)
	follows(c, score, SET.Club)
	check(noteOn(score, nil), "the whole-score note")
	for _, n in score.notes :: { ShowTypes.ScoreNote } do
		if n.cueId == nil then
			eq(n.reason, REASON.Unknown, "reason")
		end
	end
	check(inSet(scenesOf(score, 5)[4], SceneRules.DROPS[SET.Club]), "a club drop")
end)

test("after the BASELINE lead cue the first phrase doesn't repeat BASELINE", function()
	local c = config(analysis({ M, M, M, M }, { 0.5, 0.5, 0.9, 0.5 }, IGNITION_BEATS * 2), SET.Hard)
	local score = compile(c)
	follows(c, score, SET.Hard)
	eq(score.cues[1].sceneId, SCENE.Baseline, "the lead")
	eq(scenesOf(score, 4)[1], SCENE.Hypnosis, "HYPNOSIS after it")
end)

test("IGNITION cues key on their own index: every other cue keeps its id and variation without them", function()
	local a = analysis({ M, D, D, M, D, M }, { 0.4, 1, 0.8, 0.4, 0.8, 0.4 }, IGNITION_BEATS)
	local with = compile(config(a, SET.Hard))
	local without: { SceneId } = {}
	for _, id in ALL do
		if id ~= SCENE.Ignition then
			table.insert(without, id)
		end
	end
	local plain = compile(config(a, SET.Hard, without))
	local cues = byId(with)
	for _, cue in plain.cues do
		local same = cues[cue.id]
		check(same ~= nil, "cue " .. cue.id .. " in both")
		eq(same.sceneId, cue.sceneId, "cue " .. cue.id .. " scene")
		eq(same.variationKey, cue.variationKey, "cue " .. cue.id .. " variation")
	end
	eq(#with.cues, #plain.cues + 2, "two IGNITION cues more")
	for _, k in { 2, 5 } do
		local id = KeyedRandom.fromInt(ScenePlan.ignitionIndex(k))
		check(cues[id] ~= nil, "IGNITION of phrase " .. k)
		check(ScenePlan.ignitionIndex(k) < ScenePlan.FORCED_INDEX, "below the forced index")
		check(ScenePlan.ignitionIndex(k) < ScenePlan.LEAD_INDEX, "below the lead index")
	end
end)

test("deterministic: two compiles give the same cues and notes", function()
	local c = config(analysis({ M, B, D, D, K, D, M }, { 0.4, 0.6, 1, 0.8, 0.1, 0.9, 0.4 }, IGNITION_BEATS), SET.Club)
	local a, b = compile(c), compile(c)
	eq(#a.cues, #b.cues, "cue count")
	for i, cue in a.cues do
		eq(cue.id, b.cues[i].id, "id " .. i)
		eq(cue.sceneId, b.cues[i].sceneId, "scene " .. i)
		eq(cue.startBeat, b.cues[i].startBeat, "start " .. i)
		eq(cue.variationKey, b.cues[i].variationKey, "variation " .. i)
	end
	eq(line(a), line(b), "sequence")
end)

test("BASELINE alone stays all BASELINE with no notes", function()
	local c = config(analysis({ M, D, D, B, K }, { 0.4, 1, 0.8, 0.6, 0.1 }, 0), SET.Hard, { SCENE.Baseline })
	local score = compile(c)
	eq(score.fallback, nil, "fallback")
	for i, cue in score.cues do
		eq(cue.sceneId, SCENE.Baseline, "cue " .. i)
	end
	eq(score.notes ~= nil and #score.notes, 0, "no notes")
end)

test("the drop phrases map onto the set's fit range: the hardest to HAMMER, the softest to MACHINE", function()
	local c = config(analysis({ M, D, M, D, D, M, M }, { 0.3, 0.6, 0.3, 0.5, 0.55, 0.3, 0.3 }, 0), SET.Hard)
	local score = compile(c)
	follows(c, score, SET.Hard)
	local scenes = scenesOf(score, 7)
	eq(scenes[2], SCENE.Supernova, "the peak")
	eq(scenes[3], SCENE.Afterglow, "after it")
	eq(scenes[4], SCENE.Machine, "the softest drop left takes the range's bottom")
	eq(scenes[5], SCENE.Hammer, "the hardest drop left takes the range's top")
	local club = config(analysis({ M, D, M, D, D, M, M }, { 0.3, 0.6, 0.3, 0.5, 0.55, 0.3, 0.3 }, 0), SET.Club)
	local clubScenes = scenesOf(compile(club), 7)
	eq(clubScenes[5], SCENE.Bloom, "the club set's top")
	eq(clubScenes[4], SCENE.Orbit, "the club set's bottom")
end)

test("a trailing phrase shorter than half a phrase joins the one before, so FINALE takes the tail", function()
	local short = config(analysis({ M, D, D, M }, { 0.3, 0.9, 0.7, 0.4 }, 0, PHRASE / 2 - 1), SET.Hard)
	local score = compile(short)
	follows(short, score, SET.Hard)
	local last = score.cues[#score.cues]
	eq(last.sceneId, SCENE.Finale, "FINALE last")
	eq(last.startBeat, 3 * PHRASE, "on the last full phrase")
	eq(last.endBeat, 4 * PHRASE + PHRASE / 2 - 1, "through the tail")
	eq(byId(score)[KeyedRandom.fromInt(5)], nil, "no fragment cue")
	local half = config(analysis({ M, D, D, M }, { 0.3, 0.9, 0.7, 0.4 }, 0, PHRASE / 2), SET.Hard)
	local kept = compile(half)
	follows(half, kept, SET.Hard)
	eq(kept.cues[#kept.cues].startBeat, 4 * PHRASE, "half a phrase keeps its own cue")
end)

test("every ECLIPSE track follows the rule with its set", function()
	local hard: { string } = Kit.Sound.Party.Eclipse
	local club: { string } = Kit.Sound.Playlists.Eclipse
	local count = 0
	for _, list in { club, hard } do
		for _, key in list do
			local a = TrackData[key]
			check(a ~= nil, key .. ": no analysis")
			local set: SetKind = if table.find(hard, key) ~= nil then SET.Hard else SET.Club
			local c = config(a, set)
			local score = compile(c)
			follows(c, score, set)
			count += 1
			print(string.format("TRACK %s %s: %s", key, set, line(score)))
		end
	end
	check(count > 0, "some track")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("scenerules tests failed: " .. table.concat(failed, ", "))
end
