--!strict
-- Beat: the room's canonical beat clock (brief 41 item 19): one track's beat map with its downbeats and phrase starts,
-- compiled once, and a zero-allocation sample of the clock at a song time, so every room generator (lasers,
-- architecture, atmosphere, events, the semantic stream) and every venue adapter reads one beat, bar and phrase. Musical
-- beats only: no half-time and no subdivision (I04). Beat numbers are musical coordinates (ShowTypes), never array
-- positions.
--
--   Beat.build(analysis: TrackAnalysis, beatsPerBar: number) -> Outcome<BeatClock>
--       the frozen clock: BeatMap.fromAnalysis, plus frozen copies of analysis.downbeats and analysis.phrases (beat
--       numbers). Reason.InvalidInput when the beat map is invalid, beatsPerBar is not a positive integer, or the
--       downbeats or phrases are not finite and strictly increasing (either list may be empty)
--   Beat.newSample() -> BeatSample
--       a zeroed sample buffer for sample to fill
--   Beat.sample(clock: BeatClock, songTime: number, out: BeatSample) -> boolean
--       fills out at songTime and returns true; false with out unchanged when songTime is non-finite. The fields:
--         beat        BeatMap.beatAt (held at the map's ends);
--         beatIndex   floor(beat); phase beat - beatIndex, in [0, 1);
--         bar         how many downbeats are <= beat (1-based bar number; 0 before the first downbeat);
--         beatInBar   floor(beat - the last downbeat <= beat), 0-based; before the first downbeat, counted back from it
--                     modulo beatsPerBar; with no downbeats, counted from the map's firstBeat modulo beatsPerBar;
--         barPhase    (beat - that downbeat) / beatsPerBar clamped to [0, 1); before the first downbeat (or with none)
--                     the same modulo count as beatInBar, so the two agree;
--         period      seconds per beat at songTime: the width of the knot segment containing it, the nearest segment
--                     outside the map;
--         phrase      how many phrase starts are <= beat (1-based phrase number; 0 before the first).
-- Queries allocate nothing, so sample is safe per frame. Pure: no Roblox API, no Kit; requires BeatMap, ShowNames,
-- ShowTypes and RoomTypes. ModuleScript at ReplicatedStorage.DalbitClub.Show.Beat. Mirror of
-- studio/club/client/Show/Beat.luau.
local BeatMap = require("./BeatMap")
local RoomTypes = require("./RoomTypes")
local ShowNames = require("./ShowNames")
local ShowTypes = require("./ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type TrackAnalysis = ShowTypes.TrackAnalysis
type BeatClock = RoomTypes.BeatClock
type BeatSample = RoomTypes.BeatSample

-- the largest double below 1: barPhase's upper clamp, so it stays in [0, 1)
local BELOW_ONE = 1 - 2 ^ -53

local Beat = {}

local function invalid(): Outcome<BeatClock>
	return { ok = false, reason = ShowNames.Reason.InvalidInput }
end

-- a frozen copy of a list of beat numbers, or nil when one is non-finite or the list doesn't strictly increase
local function increasingCopy(list: { number }): { number }?
	local copy = table.create(#list)
	for i, x in ipairs(list) do
		if not BeatMap.isFinite(x) or (i > 1 and x <= list[i - 1]) then
			return nil
		end
		copy[i] = x
	end
	return table.freeze(copy)
end

function Beat.build(analysis: TrackAnalysis, beatsPerBar: number): Outcome<BeatClock>
	if not BeatMap.isFinite(beatsPerBar) or beatsPerBar < 1 or beatsPerBar ~= math.floor(beatsPerBar) then
		return invalid()
	end
	local mapOutcome = BeatMap.fromAnalysis(analysis)
	if not mapOutcome.ok then
		return invalid()
	end
	local downbeats = increasingCopy(analysis.downbeats)
	local phrases = increasingCopy(analysis.phrases)
	if downbeats == nil or phrases == nil then
		return invalid()
	end
	local clock: BeatClock = table.freeze({
		map = mapOutcome.value,
		downbeats = downbeats,
		phrases = phrases,
		beatsPerBar = beatsPerBar,
	})
	return { ok = true, value = clock }
end

function Beat.newSample(): BeatSample
	return { beat = 0, beatIndex = 0, phase = 0, bar = 0, beatInBar = 0, barPhase = 0, period = 0, phrase = 0 }
end

-- the seconds per beat of the knot segment containing time, the nearest segment outside the map
local function periodAt(times: { number }, time: number): number
	local k = math.clamp(BeatMap.bisectRight(times, time), 1, #times - 1)
	return times[k + 1] - times[k]
end

function Beat.sample(clock: BeatClock, songTime: number, out: BeatSample): boolean
	local beat = BeatMap.beatAt(clock.map, songTime)
	if beat == nil then
		return false
	end
	local perBar = clock.beatsPerBar
	local downbeats = clock.downbeats
	local bar = BeatMap.bisectRight(downbeats, beat)
	local beatIndex = math.floor(beat)
	out.beat = beat
	out.beatIndex = beatIndex
	out.phase = beat - beatIndex
	out.bar = bar
	if bar > 0 then
		local since = beat - downbeats[bar]
		out.beatInBar = math.floor(since)
		out.barPhase = math.min(since / perBar, BELOW_ONE)
	else
		local origin = if #downbeats > 0 then downbeats[1] else clock.map.firstBeat
		local since = beat - origin
		out.beatInBar = math.floor(since) % perBar
		out.barPhase = math.clamp((since % perBar) / perBar, 0, BELOW_ONE)
	end
	out.period = periodAt(clock.map.times, songTime)
	out.phrase = BeatMap.bisectRight(clock.phrases, beat)
	return true
end

return table.freeze(Beat)
