--!strict
-- RoomCue: a track's score cues as the room composer reads them (brief 41 item 19). It ties each cue of a ShowScore to
-- its span in song seconds and its scene's room row, once per track, then finds the cue at a song time and fills the
-- frame's RoomContext in place. Pure Luau: no Roblox API, no Kit and no venue names; values passed in.
--
--   RoomCue.new(score: ShowScore, map: BeatMap, rows: { [string]: RoomRow }) -> Outcome<RoomCues>
--       one RoomCueEntry per score cue, in order: its beats [startBeat, endBeat), the song seconds of both edges
--       (BeatMap.timeAt, so a beat outside the map holds at its endpoint), its scene, variation and row. The row is
--       nil for a BASELINE cue (the venue's own look) and for a scene rows has no entry; each such scene other than
--       BASELINE is listed once in missing, for the adapter to warn about. rows is keyed by scene preset id. Fails
--       with Reason.InvalidInput for a score with no cues, a non-finite beat, a cue whose end isn't after its start,
--       or a cue that starts before the previous one ends. The result and its arrays are frozen.
--   RoomCue.find(cues: RoomCues, songTime: number) -> number
--       the index of the cue whose [startTime, endTime) holds songTime, or 0 when none does: before the first cue,
--       at or after the last cue's end, in a zero-length span or for a non-finite time. Binary search, O(log n).
--   RoomCue.fill(cues: RoomCues, songTime: number, inputs: RoomInputs, out: RoomContext) -> RoomRow?
--       finds the cue at songTime; with one, writes every field of out (songTime, the inputs, and the cue's beats
--       and variation) and returns the cue's row, nil meaning the room has no intent this frame (BASELINE or a scene
--       with no row). With no cue it returns nil and leaves out untouched.
-- find and fill allocate nothing, so they are safe per frame.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.RoomCue. Mirror of studio/club/client/Show/RoomCue.luau.
local BeatMap = require("./BeatMap")
local RoomTypes = require("./RoomTypes")
local ShowNames = require("./ShowNames")
local ShowTypes = require("./ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type ShowScore = ShowTypes.ShowScore
type ScoreCue = ShowTypes.ScoreCue
type SceneId = ShowTypes.SceneId
type RoomRow = RoomTypes.RoomRow
type RoomInputs = RoomTypes.RoomInputs
type RoomContext = RoomTypes.RoomContext
type RoomCueEntry = RoomTypes.RoomCueEntry
type RoomCues = RoomTypes.RoomCues

local RoomCue = {}

local function invalid(): Outcome<RoomCues>
	return { ok = false, reason = ShowNames.Reason.InvalidInput }
end

-- the cue's entry, or nil when its beats are non-finite or out of order
local function entryOf(cue: ScoreCue, map: BeatMap.BeatMap, rows: { [string]: RoomRow }): RoomCueEntry?
	if not BeatMap.isFinite(cue.startBeat) or not BeatMap.isFinite(cue.endBeat) or cue.endBeat <= cue.startBeat then
		return nil
	end
	local startTime = BeatMap.timeAt(map, cue.startBeat)
	local endTime = BeatMap.timeAt(map, cue.endBeat)
	if startTime == nil or endTime == nil then
		return nil
	end
	local row: RoomRow? = nil
	if cue.sceneId ~= ShowNames.SceneId.Baseline then
		row = rows[cue.sceneId]
	end
	return table.freeze({
		id = cue.id,
		startBeat = cue.startBeat,
		endBeat = cue.endBeat,
		startTime = startTime,
		endTime = endTime,
		sceneId = cue.sceneId,
		variation = cue.variation,
		row = row,
	})
end

function RoomCue.new(score: ShowScore, map: BeatMap.BeatMap, rows: { [string]: RoomRow }): Outcome<RoomCues>
	if #score.cues == 0 then
		return invalid()
	end
	local entries: { RoomCueEntry } = table.create(#score.cues)
	local startTimes: { number } = table.create(#score.cues)
	local missing: { SceneId } = {}
	local listed: { [string]: boolean } = {}
	local previousEnd = -math.huge
	for _, cue in score.cues do
		local entry = entryOf(cue, map, rows)
		if entry == nil or cue.startBeat < previousEnd then
			return invalid()
		end
		previousEnd = cue.endBeat
		table.insert(entries, entry)
		table.insert(startTimes, entry.startTime)
		if entry.row == nil and cue.sceneId ~= ShowNames.SceneId.Baseline and listed[cue.sceneId] == nil then
			listed[cue.sceneId] = true
			table.insert(missing, cue.sceneId)
		end
	end
	local cues: RoomCues =
		{ entries = table.freeze(entries), startTimes = table.freeze(startTimes), missing = table.freeze(missing) }
	return { ok = true, value = table.freeze(cues) }
end

function RoomCue.find(cues: RoomCues, songTime: number): number
	if not BeatMap.isFinite(songTime) then
		return 0
	end
	local k = BeatMap.bisectRight(cues.startTimes, songTime)
	if k == 0 or songTime >= cues.entries[k].endTime then
		return 0
	end
	return k
end

function RoomCue.fill(cues: RoomCues, songTime: number, inputs: RoomInputs, out: RoomContext): RoomRow?
	local k = RoomCue.find(cues, songTime)
	if k == 0 then
		return nil
	end
	local entry = cues.entries[k]
	out.songTime = songTime
	out.beat = inputs.beat
	out.beatSeconds = inputs.beatSeconds
	out.cueStartBeat = entry.startBeat
	out.cueEndBeat = entry.endBeat
	out.variation = entry.variation
	out.accent = inputs.accent
	out.allAccent = inputs.allAccent
	out.energy = inputs.energy
	out.reduceMotion = inputs.reduceMotion
	out.flashMaxRate = inputs.flashMaxRate
	return entry.row
end

return table.freeze(RoomCue)
