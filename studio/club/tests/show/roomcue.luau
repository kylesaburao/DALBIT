--!strict
-- Offline tests for the room composer's cue lookup (studio/club/client/Show/RoomCue.luau): cue spans in song seconds,
-- the lookup at cue edges and before and after the track, BASELINE and row-less scenes giving no intent, the
-- RoomContext fields, and the score checks. Run from the repo root:
--     luau studio/club/tests/show/roomcue.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local BeatMap = require("../../client/Show/BeatMap")
local RoomCue = require("../../client/Show/RoomCue")
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local rows = require("./fixtures/roomspecs")

type RoomCues = RoomTypes.RoomCues
type RoomContext = RoomTypes.RoomContext
type RoomInputs = RoomTypes.RoomInputs
type RoomRow = RoomTypes.RoomRow
type ScoreCue = ShowTypes.ScoreCue
type ShowScore = ShowTypes.ShowScore
type SceneId = ShowTypes.SceneId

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

local SCENE = ShowNames.SceneId
local BEAT_SECONDS = 0.5 -- 120 BPM, so beat b is at b * BEAT_SECONDS
local KNOTS = 65 -- beats 0 to 64
local TINY = 1e-9

local function beatMap(): BeatMap.BeatMap
	local times = {}
	for i = 0, KNOTS - 1 do
		table.insert(times, i * BEAT_SECONDS)
	end
	local made = BeatMap.new(times, 0)
	assert(made.ok, "beat map")
	return made.value
end

local MAP = beatMap()

local function cue(i: number, sceneId: SceneId, startBeat: number, endBeat: number): ScoreCue
	return {
		id = "c" .. i,
		sceneId = sceneId,
		startBeat = startBeat,
		endBeat = endBeat,
		variation = i,
		variationKey = "v" .. i,
	}
end

local function score(cues: { ScoreCue }): ShowScore
	return {
		trackKey = "test",
		seed = 1,
		analysisRevision = 1,
		venueRevision = 1,
		presetRevision = 1,
		compilerVersion = 1,
		cues = cues,
	}
end

-- orbit [0, 8), baseline [8, 16), hammer [16, 32), orbit [32, 48)
local SCORE = score({
	cue(1, SCENE.Orbit, 0, 8),
	cue(2, SCENE.Baseline, 8, 16),
	cue(3, SCENE.Hammer, 16, 32),
	cue(4, SCENE.Orbit, 32, 48),
})

local function build(s: ShowScore, r: { [SceneId]: RoomRow }): RoomCues
	local made = RoomCue.new(s, MAP, r)
	assert(made.ok, "RoomCue.new failed")
	return made.value
end

local CUES = build(SCORE, rows)

local INPUTS: RoomInputs = {
	beat = 17.25,
	beatSeconds = BEAT_SECONDS,
	accent = RoomNames.Accent.AccentB,
	allAccent = true,
	energy = 0.75,
	reduceMotion = true,
	flashMaxRate = 3,
}

local function context(): RoomContext
	return {
		songTime = -1,
		beat = -1,
		beatSeconds = -1,
		cueStartBeat = -1,
		cueEndBeat = -1,
		variation = -1,
		accent = RoomNames.Accent.AccentA,
		allAccent = false,
		energy = -1,
		reduceMotion = false,
		flashMaxRate = -1,
	}
end

test("each entry's span is its beats in song seconds, in score order", function()
	assert(#CUES.entries == #SCORE.cues, "entry count")
	for i, entry in CUES.entries do
		local c = SCORE.cues[i]
		assert(entry.id == c.id and entry.sceneId == c.sceneId and entry.variation == c.variation, "entry " .. i)
		assert(entry.startTime == c.startBeat * BEAT_SECONDS, "start time " .. i)
		assert(entry.endTime == c.endBeat * BEAT_SECONDS, "end time " .. i)
		assert(CUES.startTimes[i] == entry.startTime, "startTimes " .. i)
	end
	assert(table.isfrozen(CUES) and table.isfrozen(CUES.entries) and table.isfrozen(CUES.startTimes), "frozen")
end)

test("rows: a scene's row, nil for BASELINE, nothing missing", function()
	assert(CUES.entries[1].row == rows[SCENE.Orbit], "orbit row")
	assert(CUES.entries[2].row == nil, "baseline row")
	assert(CUES.entries[3].row == rows[SCENE.Hammer], "hammer row")
	assert(#CUES.missing == 0, "missing")
end)

test("find at cue edges: a start is its own cue, an end is the next cue's", function()
	assert(RoomCue.find(CUES, 0) == 1, "track start")
	assert(RoomCue.find(CUES, 4 - TINY) == 1, "just before cue 2")
	assert(RoomCue.find(CUES, 4) == 2, "cue 2 start")
	assert(RoomCue.find(CUES, 8) == 3, "cue 3 start")
	assert(RoomCue.find(CUES, 16 - TINY) == 3, "just before cue 4")
	assert(RoomCue.find(CUES, 16) == 4, "cue 4 start")
	assert(RoomCue.find(CUES, 24 - TINY) == 4, "just before the end")
end)

test("find before and after the track, and at a non-finite time, is 0", function()
	assert(RoomCue.find(CUES, -TINY) == 0, "before")
	assert(RoomCue.find(CUES, -100) == 0, "long before")
	assert(RoomCue.find(CUES, 24) == 0, "at the last cue's end")
	assert(RoomCue.find(CUES, 1000) == 0, "long after")
	assert(RoomCue.find(CUES, 0 / 0) == 0, "NaN")
	assert(RoomCue.find(CUES, math.huge) == 0, "inf")
end)

test("fill writes every context field and returns the row", function()
	local out = context()
	local row = RoomCue.fill(CUES, 9, INPUTS, out)
	assert(row == rows[SCENE.Hammer], "row")
	assert(out.songTime == 9, "songTime")
	assert(out.beat == INPUTS.beat and out.beatSeconds == INPUTS.beatSeconds, "beat")
	assert(out.cueStartBeat == 16 and out.cueEndBeat == 32, "cue beats")
	assert(out.variation == 3, "variation")
	assert(out.accent == INPUTS.accent and out.allAccent == INPUTS.allAccent, "accent")
	assert(out.energy == INPUTS.energy, "energy")
	assert(out.reduceMotion == INPUTS.reduceMotion and out.flashMaxRate == INPUTS.flashMaxRate, "comfort")
end)

test("fill on a BASELINE cue fills the context and gives no intent", function()
	local out = context()
	assert(RoomCue.fill(CUES, 5, INPUTS, out) == nil, "baseline row")
	assert(out.songTime == 5 and out.cueStartBeat == 8 and out.cueEndBeat == 16, "context")
end)

test("fill outside the track gives nil and leaves the context untouched", function()
	local out = context()
	assert(RoomCue.fill(CUES, -1, INPUTS, out) == nil, "before")
	assert(RoomCue.fill(CUES, 30, INPUTS, out) == nil, "after")
	local fresh = context()
	for k, v in (fresh :: unknown) :: { [string]: unknown } do
		assert(((out :: unknown) :: { [string]: unknown })[k] == v, "touched " .. k)
	end
end)

test("a scene with no row gives no intent and is listed once in missing", function()
	local only: { [SceneId]: RoomRow } = { [SCENE.Orbit] = rows[SCENE.Orbit] }
	local cues = build(SCORE, only)
	assert(cues.entries[3].row == nil, "hammer row")
	assert(#cues.missing == 1 and cues.missing[1] == SCENE.Hammer, "missing")
	assert(RoomCue.fill(cues, 9, INPUTS, context()) == nil, "fill")
	assert(RoomCue.fill(cues, 1, INPUTS, context()) == rows[SCENE.Orbit], "orbit still fills")
end)

test("new rejects an empty score, reversed beats, overlap and non-finite beats", function()
	local reason = ShowNames.Reason.InvalidInput
	local function rejects(cues: { ScoreCue }, label: string)
		local made = RoomCue.new(score(cues), MAP, rows)
		assert(not made.ok and made.reason == reason, label)
	end
	rejects({}, "empty")
	rejects({ cue(1, SCENE.Orbit, 8, 8) }, "zero length")
	rejects({ cue(1, SCENE.Orbit, 8, 4) }, "reversed")
	rejects({ cue(1, SCENE.Orbit, 0, 8), cue(2, SCENE.Hammer, 4, 16) }, "overlap")
	rejects({ cue(1, SCENE.Orbit, 0, 0 / 0) }, "NaN")
	rejects({ cue(1, SCENE.Orbit, -math.huge, 8) }, "inf")
end)

test("a cue past the beat map holds at its end and is never found", function()
	local cues = build(score({ cue(1, SCENE.Orbit, 0, 64), cue(2, SCENE.Hammer, 64, 80) }), rows)
	assert(cues.entries[2].startTime == cues.entries[2].endTime, "held span")
	assert(RoomCue.find(cues, 32) == 0, "after the map")
	assert(RoomCue.find(cues, 31) == 1, "inside")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("roomcue: " .. table.concat(failed, ", "))
end
