--!strict
-- MixBeat: the one beat lookup over a track's analysis, pure (values passed in, no Roblox API; requires nothing). The server's
-- judge, the client's phase meter and the waveform all call it, so they agree on where the beat is.
-- A Track is HallTrackData's shape (ShowTypes.TrackAnalysis, already decoded by TrackCodec when that module loads: the curves are
-- number lists, the beats are song seconds), structurally: beats (strictly increasing, at least 2), firstBeat (the beat number
-- of the first knot), phrases (beat numbers) and curves (hop and start in seconds, values 0..1; an absent curve reads 0).
-- Callers pass a track that passes MixBeat.check; the lookups assume it. A HallTrackData analysis becomes a Track with
-- MixBeat.track (its curves are read-write tables with extra fields, which a nested structural type can't take, so they pass singly).
--   MixBeat.track(grid, rms, bass, mid, high) -- the Track of an analysis: grid is the analysis itself (beats, firstBeat, phrases),
--                                                the four curves are its curves.rms, .bass, .mid, .high
--   MixBeat.check(track)                    -- nil when the track can be read, else the reason it can't (fewer than 2 beats)
--   MixBeat.beats(track)                    -- the beat knots' song seconds
--   MixBeat.bpmOf(track)                    -- 60 x (knots - 1) / (last knot - first knot): the track's own tempo
--   MixBeat.beatNumberAt(grid, songTime)    -- (a Track or a Grid) the fractional beat number at the time (firstBeat at the first knot), extended past
--                                              either end at the end interval's pace
--   MixBeat.beatIndexAt(track, songTime)    -- the whole beat number the time is in
--   MixBeat.phaseAt(track, songTime)        -- 0..1 of the way to the next beat
--   MixBeat.phraseStarts(track, unit)       -- the song seconds of every unit-beat phrase line inside the knots, on the analysis's
--                                              phrase grid (the first listed phrase fixes the offset)
--   MixBeat.phrasePosition(grid, songTime, unit) -- (a Track or a Grid) beats since the last phrase line of that unit, 0 up to unit
--   MixBeat.curvesAt(track, songTime)       -- { rms, bass, mid, high } from the curves, interpolated at each curve's own hop, 0 where absent
-- Types: Curve, Track, Grid, Curves. Tested by studio/services/ReplicatedStorage/DalbitMix/tests/mix_beat.luau.

export type Curve = { hop: number, start: number, values: { number } }
export type Track = {
	beats: { number },
	firstBeat: number,
	phrases: { number },
	curves: { rms: Curve?, bass: Curve?, mid: Curve?, high: Curve? },
}
export type Grid = { beats: { number }, firstBeat: number, phrases: { number } }
export type Curves = { rms: number, bass: number, mid: number, high: number }

local MIN_BEATS = 2

local MixBeat = {}

function MixBeat.track(grid: Grid, rms: Curve?, bass: Curve?, mid: Curve?, high: Curve?): Track
	return {
		beats = grid.beats,
		firstBeat = grid.firstBeat,
		phrases = grid.phrases,
		curves = { rms = rms, bass = bass, mid = mid, high = high },
	}
end

function MixBeat.check(track: Track): string?
	if #track.beats < MIN_BEATS then
		return "track has fewer than " .. MIN_BEATS .. " beats"
	end
	return nil
end

function MixBeat.beats(track: Track): { number }
	return track.beats
end

function MixBeat.bpmOf(track: Track): number
	local beats = track.beats
	local count = #beats
	return 60 * (count - 1) / (beats[count] - beats[1])
end

-- The index of the last knot at or before the time, 1 when it is before them all.
local function knotAtOrBefore(beats: { number }, songTime: number): number
	local lo, hi = 1, #beats
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if beats[mid] <= songTime then
			lo = mid
		else
			hi = mid - 1
		end
	end
	return lo
end

function MixBeat.beatNumberAt(track: Grid, songTime: number): number
	local beats = track.beats
	local count = #beats
	local i = knotAtOrBefore(beats, songTime)
	local interval = if i < count then beats[i + 1] - beats[i] else beats[count] - beats[count - 1]
	return track.firstBeat + (i - 1) + (songTime - beats[i]) / interval
end

function MixBeat.beatIndexAt(track: Track, songTime: number): number
	return math.floor(MixBeat.beatNumberAt(track, songTime))
end

function MixBeat.phaseAt(track: Track, songTime: number): number
	local number = MixBeat.beatNumberAt(track, songTime)
	return number - math.floor(number)
end

-- The beat number a unit-beat phrase line falls on, mod unit.
local function phraseOffset(track: Grid, unit: number): number
	local first = track.phrases[1]
	if first == nil then
		first = track.firstBeat
	end
	return first % unit
end

function MixBeat.phrasePosition(track: Grid, songTime: number, unit: number): number
	return (MixBeat.beatNumberAt(track, songTime) - phraseOffset(track, unit)) % unit
end

function MixBeat.phraseStarts(track: Track, unit: number): { number }
	local starts: { number } = {}
	local offset = phraseOffset(track, unit)
	local first = track.firstBeat
	local last = first + #track.beats - 1
	local number = first + (offset - first) % unit
	while number <= last do
		table.insert(starts, track.beats[number - first + 1])
		number += unit
	end
	return starts
end

local function valueAt(curve: Curve?, songTime: number): number
	if curve == nil then
		return 0
	end
	local values = curve.values
	local count = #values
	if count == 0 then
		return 0
	end
	local at = math.clamp((songTime - curve.start) / curve.hop, 0, count - 1)
	local base = math.floor(at)
	local lower = values[base + 1]
	local upper = values[math.min(base + 2, count)]
	return lower + (upper - lower) * (at - base)
end

function MixBeat.curvesAt(track: Track, songTime: number): Curves
	local curves = track.curves
	return {
		rms = valueAt(curves.rms, songTime),
		bass = valueAt(curves.bass, songTime),
		mid = valueAt(curves.mid, songTime),
		high = valueAt(curves.high, songTime),
	}
end

return table.freeze(MixBeat)
