--!strict
-- DjPlanGrid: the DJs' gear schedule's beat grid (brief 41 item 20), pure Luau, no Roblox API: the one place DjPlan's
-- crate dig and idle chain find their bar lines, whether the grid is the show's shared beat (a beat map) or a constant
-- tempo from the first downbeat. Times are server times; beats are counted from the grid's zero (the first downbeat),
-- so bar k starts at beat k * barBeats.
--   DjPlanGrid.Grid                       -- { beatsAt (server time) -> beats?, timeAt (beats) -> server time? }
--   DjPlanGrid.gridFrom(trackStart, beatsOf, timeOf) -> Grid
--       -- over a beat map's song-second functions (ClubBeat.beats and ClubBeat.timeAt of a track), the song's second
--       -- 0 at trackStart
--   DjPlanGrid.linear(origin, bpm) -> Grid
--       -- a constant tempo: beat 0 at server time origin (TrackStart plus the first downbeat), 60 / bpm seconds a beat
--   DjPlanGrid.beatsAfter(grid, t, n) -> number?   -- the server time n beats after t (n may be negative)
--   DjPlanGrid.barUp(grid, t, barBeats) -> number?  -- the bar line at or after t
--   DjPlanGrid.nearestBar(grid, first, last, middle, barBeats, fits) -> number?
--       -- the server time of the bar line nearest beat `middle` (the earlier first on a tie of distance) for which
--       -- fits(time) is true, among the bars from beat `first` to beat `last` (the bars a beat map holds); nil when
--       -- none fits
--   DjPlanGrid.slotEnd(grid, t, beats, barBeats, nextStart) -> number
--       -- a slot from t lasting `beats` beats, ended on the next bar line, capped at nextStart; nextStart when the
--       -- grid gives no later bar line
-- A grid answer of nil (outside a beat map, a non-finite time) is passed on, so the caller plans nothing there.
-- Tested by studio/club/tests/djplangrid.luau, and through DjPlan by djplan.luau and djbeat.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.DjPlanGrid. Mirror of studio/club/client/DjPlanGrid.luau in the
-- project folder.
local DjPlanGrid = {}

export type Grid = { beatsAt: (number) -> number?, timeAt: (number) -> number? }

local SECONDS_A_MINUTE = 60 -- a BPM's minute
local TIE = 1e-9 -- a beat count this close over a whole bar is on it (float rounding through the beat map)

function DjPlanGrid.gridFrom(trackStart: number, beatsOf: (number) -> number?, timeOf: (number) -> number?): Grid
	return {
		beatsAt = function(t: number): number?
			return beatsOf(t - trackStart)
		end,
		timeAt = function(b: number): number?
			local song = timeOf(b)
			return if song ~= nil then trackStart + song else nil
		end,
	}
end

function DjPlanGrid.linear(origin: number, bpm: number): Grid
	local beat = SECONDS_A_MINUTE / bpm
	return {
		beatsAt = function(t: number): number?
			return (t - origin) / beat
		end,
		timeAt = function(b: number): number?
			return origin + b * beat
		end,
	}
end

function DjPlanGrid.beatsAfter(grid: Grid, t: number, n: number): number?
	local b = grid.beatsAt(t)
	return if b ~= nil then grid.timeAt(b + n) else nil
end

function DjPlanGrid.barUp(grid: Grid, t: number, barBeats: number): number?
	local b = grid.beatsAt(t)
	return if b ~= nil then grid.timeAt(math.ceil(b / barBeats - TIE) * barBeats) else nil
end

function DjPlanGrid.nearestBar(
	grid: Grid,
	first: number,
	last: number,
	middle: number,
	barBeats: number,
	fits: (number) -> boolean
): number?
	local mid = math.floor(middle / barBeats + 0.5)
	local lo, hi = math.ceil(first / barBeats - TIE), math.floor(last / barBeats + TIE)
	for d = 0, hi - lo do
		local bars: { number } = if d == 0 then { mid } else { mid - d, mid + d }
		for _, k in bars do
			local at = if k >= lo and k <= hi then grid.timeAt(k * barBeats) else nil
			if at ~= nil and fits(at) then
				return at
			end
		end
	end
	return nil
end

function DjPlanGrid.slotEnd(grid: Grid, t: number, beats: number, barBeats: number, nextStart: number): number
	local want = DjPlanGrid.beatsAfter(grid, t, beats)
	local e = if want ~= nil then DjPlanGrid.barUp(grid, want, barBeats) else nil
	return if e ~= nil and e > t then math.min(e, nextStart) else nextStart
end

return table.freeze(DjPlanGrid)
