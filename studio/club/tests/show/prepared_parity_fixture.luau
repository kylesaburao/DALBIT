--!strict
-- Exact observations and independent boundary cases for prepared_parity.luau.
-- Run through that test's documented luau_bundle command; this module never plans a show.
local BeatMap = require("../../client/Show/BeatMap")
local Transitions = require("../../client/Show/Transitions")
local ShowTypes = require("../../client/Show/ShowTypes")
local VenueShow = require("../../client/VenueShow")
local VenueTrack = require("../../client/VenueTrack")

type Plain = { [unknown]: unknown }
export type Observation = { [string]: unknown }

local Fixture = {}

-- This is deliberately exact: equal infinities pass, finite rounding and NaN do not.
local function leafDifference(actual: unknown, expected: unknown): string?
	if actual ~= expected then
		return string.format(": expected %s, got %s", tostring(expected), tostring(actual))
	end
	if type(actual) == "number" and type(expected) == "number" and actual == 0 and expected == 0 then
		if 1 / actual ~= 1 / expected then
			return ": signed zero differs"
		end
	end
	return nil
end

-- Returns the text after the caller's path for the first difference, or nil. The path is
-- assembled only as a failure unwinds, so a passing comparison builds no strings.
local function difference(actual: unknown, expected: unknown): string?
	if type(actual) == "table" and type(expected) == "table" then
		local a, b = actual :: Plain, expected :: Plain
		for key, value in b do
			local found = difference(a[key], value)
			if found ~= nil then
				return "." .. tostring(key) .. found
			end
		end
		for key in a do
			if b[key] == nil then
				return "." .. tostring(key) .. ": unexpected key"
			end
		end
		return nil
	end
	return leafDifference(actual, expected)
end

Fixture.difference = difference

-- difference over two Fixture.copy results, without making them: a function value counts as absent on either side.
local function liveDifference(actual: unknown, expected: unknown): string?
	if type(actual) == "table" and type(expected) == "table" then
		local a, b = actual :: Plain, expected :: Plain
		for key, value in b do
			if type(value) ~= "function" then
				local item = a[key]
				local found = liveDifference(if type(item) == "function" then nil else item, value)
				if found ~= nil then
					return "." .. tostring(key) .. found
				end
			end
		end
		for key, item in a do
			if type(item) ~= "function" and (b[key] == nil or type(b[key]) == "function") then
				return "." .. tostring(key) .. ": unexpected key"
			end
		end
		return nil
	end
	return leafDifference(actual, expected)
end

-- The raised text carries the chunk:line position prefix Luau's error and assert both add.
function Fixture.same(actual: unknown, expected: unknown, path: string)
	local found = difference(actual, expected)
	if found ~= nil then
		error(path .. found)
	end
end

-- Fixture.same for values no later step can rewrite before this call returns, compared without copying them. An
-- expected value that a step could still rewrite is copied first (Fixture.frame), which is what exposes a shared buffer.
function Fixture.sameLive(actual: unknown, expected: unknown, path: string)
	local found = liveDifference(actual, expected)
	if found ~= nil then
		error(path .. found)
	end
end

-- Copy values before another step can rewrite an output buffer. Functions have identity,
-- not serialized state; cursor closures are observed separately through their public API.
function Fixture.copy(value: unknown): unknown
	if type(value) ~= "table" then
		return value
	end
	local copied: Plain = {}
	for key, item in value :: Plain do
		if type(item) ~= "function" then
			copied[key] = Fixture.copy(item)
		end
	end
	return copied
end

function Fixture.assertFrozen(value: unknown)
	local seen: { [unknown]: boolean } = {}
	local function visit(item: unknown)
		if type(item) ~= "table" or seen[item] then
			return
		end
		seen[item] = true
		assert(table.isfrozen(item :: Plain), "generated payload contains mutable table")
		for _, child in item :: Plain do
			visit(child)
		end
	end
	visit(value)
end

-- Freezes value and every table under it, including those under an already frozen parent.
function Fixture.freezeAll(value: unknown)
	local seen: { [unknown]: boolean } = {}
	local function visit(item: unknown)
		if type(item) ~= "table" or seen[item] then
			return
		end
		seen[item] = true
		for _, child in item :: Plain do
			visit(child)
		end
		if not table.isfrozen(item :: Plain) then
			table.freeze(item :: Plain)
		end
	end
	visit(value)
end

local function cursorState(value: VenueTrack.Cursor): Observation
	local cursor = value.cursor
	return {
		previous = if cursor ~= nil then cursor.previous() else nil,
		epoch = if cursor ~= nil then cursor.epoch() else nil,
		byId = value.byId,
	}
end

-- The fields a state observation holds, still the track's own tables.
local function stateFields(track: VenueTrack.Track): Observation
	local forced: { [string]: unknown } = {}
	for scene, value in track.forced do
		if type(value) == "table" then
			forced[scene] = {
				events = cursorState(value.events),
				calmEvents = cursorState(value.calmEvents),
				puffs = cursorState(value.puffs),
			}
		end
	end
	return {
		sample = track.sample,
		semantic = track.state,
		inputs = track.inputs,
		events = cursorState(track.events),
		calmEvents = cursorState(track.calmEvents),
		puffs = cursorState(track.puffs),
		forced = forced,
		flashMaxRate = track.flashMaxRate,
		reduceMotion = track.reduceMotion,
	}
end

-- The fields a frame observation holds, still the frame's own tables.
local function frameFields(frame: VenueShow.Frame): Observation
	return {
		trackKey = frame.trackKey,
		heads = frame.heads,
		headCount = frame.headCount,
		headsHeld = frame.headsHeld,
		room = frame.room,
		row = frame.row,
		accent = frame.accent,
		allAccent = frame.allAccent,
		energy = frame.energy,
		events = frame.events,
		puffs = frame.puffs,
	}
end

function Fixture.state(track: VenueTrack.Track): Observation
	return Fixture.copy(stateFields(track)) :: Observation
end

-- Both tracks' states compared live: nothing steps between reading them and comparing them.
function Fixture.sameState(actual: VenueTrack.Track, expected: VenueTrack.Track, path: string)
	Fixture.sameLive(stateFields(actual), stateFields(expected), path)
end

function Fixture.frame(frame: VenueShow.Frame): Observation
	return Fixture.copy(frameFields(frame)) :: Observation
end

-- A frame compared live against an observation of the oracle's, copied before this frame was stepped.
function Fixture.sameFrame(actual: VenueShow.Frame, expected: Observation, path: string)
	Fixture.sameLive(frameFields(actual), expected, path)
end

-- Derive cases from the oracle's score, original beat knots and event lists, never
-- from the hydrated result. Neighbour samples distinguish either side of each edge.
function Fixture.times(track: VenueTrack.Track): { number }
	local show, map, config, room = track.heads, track.beats, track.config, track.room
	assert(show ~= nil and map ~= nil and config ~= nil and room ~= nil, "oracle did not compile the complete show")
	local edges: { [number]: boolean } = { [0] = true, [track.duration] = true }
	local function addTime(time: number?)
		if time ~= nil then
			edges[time] = true
		end
	end
	for _, cue in show.score.cues do
		addTime(BeatMap.timeAt(map, cue.startBeat))
		addTime(BeatMap.timeAt(map, (cue.startBeat + cue.endBeat) / 2))
		addTime(BeatMap.timeAt(map, cue.endBeat))
	end
	-- Window sizing is the documented transition contract, used only to choose test
	-- times. The authoritative compiler still supplies every expected output.
	local windowBeats = if config.transitionBeats ~= nil then config.transitionBeats else Transitions.DEFAULT_BEATS
	for i = 1, #show.score.cues - 1 do
		local cue, nextCue = show.score.cues[i], show.score.cues[i + 1]
		local span = math.min(windowBeats, (cue.endBeat - cue.startBeat) / 2, (nextCue.endBeat - nextCue.startBeat) / 2)
		addTime(BeatMap.timeAt(map, cue.endBeat - span))
		addTime(BeatMap.timeAt(map, cue.endBeat - span / 2))
	end
	for _, entry in room.cues.entries do
		addTime(entry.startTime)
		addTime(entry.endTime)
	end
	for _, events in { room.events, room.calmEvents, room.puffs } do
		for _, event in events do
			addTime(event.time)
			addTime(event.time + event.maxLate)
		end
	end
	for _, time in track.onsetTimes do
		addTime(time)
	end
	local shortest = math.huge
	for i = 2, #map.times do
		shortest = math.min(shortest, map.times[i] - map.times[i - 1])
	end
	-- One millionth of a beat separates edge probes without skipping a beat.
	local delta = shortest / 1000000
	local times: { number } = {}
	for time in edges do
		table.insert(times, time - delta)
		table.insert(times, time)
		table.insert(times, time + delta)
	end
	table.sort(times)
	local unique: { number } = {}
	for _, time in times do
		if unique[#unique] ~= time then
			table.insert(unique, time)
		end
	end
	return unique
end

function Fixture.scenes(track: VenueTrack.Track): { ShowTypes.SceneId }
	local scenes: { ShowTypes.SceneId } = {}
	for scene, enabled in track.scenes do
		if enabled then
			table.insert(scenes, scene)
		end
	end
	table.sort(scenes)
	return scenes
end

return table.freeze(Fixture)
