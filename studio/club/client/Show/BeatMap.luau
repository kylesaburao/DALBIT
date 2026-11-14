--!strict
-- BeatMap: the strict beat map of the show core (brief 41 item 2), a port of the archive's psc/clock.py BeatMap. A map
-- is a strictly increasing list of beat knots in song seconds, one musical beat apart, the first knot being beat
-- firstBeat (ShowTypes: a beat number is a musical coordinate, never an array position). Between knots the beat is
-- linear in time; outside the map it holds at the nearest endpoint, with no extrapolation. The beat's rate jumps at
-- knots, so a motor path is validated in seconds, never assumed smooth. Pure Luau: no Roblox API, no Kit.
--
--   BeatMap.new(times: { number }, firstBeat: number) -> Outcome<BeatMap>
--       a frozen map over a frozen copy of times; fails with Reason.InvalidInput for fewer than two knots, a
--       non-finite knot or firstBeat, or knots that don't strictly increase
--   BeatMap.fromAnalysis(analysis: TrackAnalysis) -> Outcome<BeatMap>
--       the map of analysis.beats and analysis.firstBeat, validated as new
--   BeatMap.meanBpm(analysis: TrackAnalysis) -> number?
--       the analysis's own tempo: its beats per minute over the knots, 60 * (#beats - 1) / (last knot - first knot),
--       the derived BPM the Rust trackanalysis crate reports; nil with fewer than two knots or a span that isn't positive and
--       finite. The one formula for a track with no hand tempo (docs/ops/adding-music.md)
--   BeatMap.beatAt(map: BeatMap, time: number) -> number?
--       the beat at a song time, held at firstBeat before the first knot and at the last knot's beat after it;
--       nil when time is non-finite
--   BeatMap.timeAt(map: BeatMap, beat: number) -> number?
--       the song time of a beat, held at the endpoints; nil when beat is non-finite. As in the reference, the last
--       beat's time comes from the last segment's interpolation, so it can differ from the last knot by rounding.
--   BeatMap.bisectRight(sorted: { number }, x: number) -> number
--       how many leading elements of an ascending list are <= x (Python's bisect_right); O(log n)
--   BeatMap.isFinite(x: number) -> boolean
--       x is neither NaN nor infinite
-- Queries allocate nothing, so they are safe per frame.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.BeatMap. Mirror of studio/club/client/Show/BeatMap.luau.
local ShowNames = require("./ShowNames")
local ShowTypes = require("./ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type TrackAnalysis = ShowTypes.TrackAnalysis

-- the fewest knots a map needs: one segment
local MIN_KNOTS = 2
local SECONDS_PER_MINUTE = 60

export type BeatMap = { times: { number }, firstBeat: number }

local BeatMap = {}

function BeatMap.isFinite(x: number): boolean
	return x == x and x ~= math.huge and x ~= -math.huge
end

function BeatMap.bisectRight(sorted: { number }, x: number): number
	local lo, hi = 1, #sorted + 1
	while lo < hi do
		local mid = (lo + hi) // 2
		if x < sorted[mid] then
			hi = mid
		else
			lo = mid + 1
		end
	end
	return lo - 1
end

local function invalid(): Outcome<BeatMap>
	return { ok = false, reason = ShowNames.Reason.InvalidInput }
end

function BeatMap.new(times: { number }, firstBeat: number): Outcome<BeatMap>
	if #times < MIN_KNOTS or not BeatMap.isFinite(firstBeat) then
		return invalid()
	end
	local copy = table.create(#times)
	for i, t in ipairs(times) do
		if not BeatMap.isFinite(t) or (i > 1 and t <= times[i - 1]) then
			return invalid()
		end
		copy[i] = t
	end
	local map: BeatMap = table.freeze({ times = table.freeze(copy), firstBeat = firstBeat })
	return { ok = true, value = map }
end

function BeatMap.fromAnalysis(analysis: TrackAnalysis): Outcome<BeatMap>
	return BeatMap.new(analysis.beats, analysis.firstBeat)
end

function BeatMap.meanBpm(analysis: TrackAnalysis): number?
	local beats = analysis.beats
	local n = #beats
	if n < MIN_KNOTS then
		return nil
	end
	local span = beats[n] - beats[1]
	if not BeatMap.isFinite(span) or span <= 0 then
		return nil
	end
	return SECONDS_PER_MINUTE * (n - 1) / span
end

function BeatMap.beatAt(map: BeatMap, time: number): number?
	if not BeatMap.isFinite(time) then
		return nil
	end
	local times = map.times
	local n = #times
	if time <= times[1] then
		return map.firstBeat
	end
	if time >= times[n] then
		return map.firstBeat + n - 1
	end
	-- the knot at or before time; the guards above keep it in [1, n - 1]
	local k = BeatMap.bisectRight(times, time)
	return map.firstBeat + (k - 1) + (time - times[k]) / (times[k + 1] - times[k])
end

function BeatMap.timeAt(map: BeatMap, beat: number): number?
	if not BeatMap.isFinite(beat) then
		return nil
	end
	local times = map.times
	local n = #times
	-- x is the beat's offset from the first knot, i its segment's 0-based start, both as in the reference
	local x = math.min(math.max(beat - map.firstBeat, 0), n - 1)
	local i = math.min(math.floor(x), n - 2)
	return times[i + 1] + (x - i) * (times[i + 2] - times[i + 1])
end

return table.freeze(BeatMap)
