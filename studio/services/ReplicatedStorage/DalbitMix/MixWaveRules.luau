--!strict
-- MixWaveRules: the arithmetic of the DJ panel's waveform bars, overview, level meters and phase offset, pure (values passed in,
-- no Roblox API); requires MixBeat, MixConfig and MixJudge (the grid gap). MixWave (the client glue) draws what these return. The
-- time axis and the strip's own rules are MixStripAxis, MixStripPhase, MixStripState and MixStripMarks. Every window number is
-- MixConfig.Wave; the HIGH colour is passed in (Kit.Display.Led), LOW and MID are MixConfig.Wave.Colors.
-- docs/detail-notes/61/dj-workflow.md "The waveform", brief 61 items 116 and 117.
--   playback(read, draw, connect)         -- show or suspend a retained mount, refreshing immediately on each reopen
--   enterRange(oldLo, oldHi, lo, hi)      -- (from, to): the bins to draw when the window moves from the old range to the new one
--                                            (only the entering ones when it moved forward, all when it jumped or moved back)
--   poolSlot(index, size)                 -- the pool slot (1..size) a mark index draws into, the same while it stays in the window
--   markChanges(oldFirst, oldLast, first, last, size)
--                                         -- (hide, draw): when a mark range moves, the pool slots to hide (marks that left, unless
--                                            an entering mark takes the slot) and the mark indices to draw (the entering ones);
--                                            marks that stay are untouched, so no mark is hidden and shown again
--   profile(track, duration)              -- Profile: per bin (one hop of the track's own rms curve, Profile.hop, so a finer analysis
--                                            draws finer bars) the rms and the bass, mid and high shares, and the track's
--                                            peak rms, made once per track; count 0 and hop 0 when the track has no rms curve
--   binLayers(profile, bin)               -- (low, mid, high): one bar's three band layers as shares of the lane's height, each
--                                            centred on the lane and drawn LOW first, HIGH on top (the Main board's 3-band bar):
--                                            LOW is the bar's whole height, the rms over the track's peak, so the loudest bin
--                                            fills the lane; MID is the MID and HIGH shares of it, HIGH the HIGH share; all 0
--                                            outside the track or on a silent one
--   overview(profile, bars)               -- Overview: each bar's three stacked band layers as binLayers' (height the LOW layer,
--                                            mid and high), from the mean of its stretch of bins, the height over the track's
--                                            peak rms as the lane's are (the boards' 3-band overview, BC-DJ-20)
--   playedBars(pos, duration, bars)       -- how many overview bars the playhead has passed (they are dimmed)
--   markRange(times, from, to)            -- (first, last): the indices of the ascending times inside [from, to], first > last
--                                            when none (beat ticks and phrase marks)
--   litCells(level, cells)                -- how many of a meter's cells a level 0..1 lights, from the bottom
--   phaseOffset(incoming, other)          -- PhaseOffset: how far the incoming deck's beat is behind the other's, in the faster
--                                            deck's beats (-0.5..0.5) and in ms, positive when late; the half or double tempo
--                                            pairing the judge's cut uses (the Sync.Multipliers nearest the tempos), so the
--                                            meter and the judge read the same gap
--   laneMarks(deck, duration)             -- LaneMarks: the cue point, the loop's span (x, w) and each set hot cue (index, x), in
--                                            pad order, as shares of the track (the strip's width); nil or left out when
--                                            outside it (the Main board's lane marks, BC-DJ-6)
-- Types: Profile, Overview, Colors, Side, PhaseOffset, MarkDeck, LaneMarks. Tested by tests/mix_wave_rules.luau.
local MixBeat = require("./MixBeat")
local MixConfig = require("./MixConfig")
local MixJudge = require("./MixJudge")

export type Rgb = MixConfig.Rgb
export type Colors = { Low: Rgb, Mid: Rgb, High: Rgb }
export type Profile = {
	hop: number, -- the song seconds one bin spans: the rms curve's hop, 0 with no rms curve
	count: number,
	peak: number, -- the loudest bin's rms, 0 for a silent track
	rms: { number },
	low: { number },
	mid: { number },
	high: { number },
}
export type Overview = { height: { number }, mid: { number }, high: { number } }
export type Side = { track: MixBeat.Track, pos: number, bpm: number }
export type PhaseOffset = { beats: number, ms: number }
export type MarkDeck = { cue: number, hotCues: { [number]: number }, loop: { start: number, length: number }? }
export type LaneMarks = { cue: number?, loop: { x: number, w: number }?, hots: { { index: number, x: number } } }

local MS = 1000
-- The overview's and waveform's own drawing numbers; the strip's lines and marks are MixStripConfig's.
local Look = table.freeze({
	BarFill = 0.8, -- the share of a bin's width a bar fills, the rest the gap between bars
	CuePixels = 2, -- the overview's cue line width in px
	DotPixels = 4, -- a hot cue's dot over the overview, square
	PlayedTransparency = 0.65, -- the overview's played part
	MaxMarks = 64, -- beat lines drawn at once: 16 s at the fastest speed (MixStripAxis) holds 60 beats at 200 BPM
	MaxPhraseMarks = 4,
})

local MixWaveRules = { Look = Look }

function MixWaveRules.enterRange(oldLo: number?, oldHi: number?, lo: number, hi: number): (number, number)
	if oldLo == nil or oldHi == nil or lo < oldLo or lo > oldHi + 1 then
		return lo, hi
	end
	return math.max(lo, oldHi + 1), hi
end

function MixWaveRules.poolSlot(index: number, size: number): number
	return index % size + 1
end

function MixWaveRules.markChanges(
	oldFirst: number,
	oldLast: number,
	first: number,
	last: number,
	size: number
): ({ number }, { number })
	local draw, taken = {}, {}
	for index = first, last do
		if index < oldFirst or index > oldLast then
			table.insert(draw, index)
			taken[MixWaveRules.poolSlot(index, size)] = true
		end
	end
	local hide = {}
	for index = oldFirst, oldLast do
		local slot = MixWaveRules.poolSlot(index, size)
		if (index < first or index > last) and not taken[slot] then
			table.insert(hide, slot)
		end
	end
	return hide, draw
end

function MixWaveRules.profile(track: MixBeat.Track, duration: number): Profile
	local rms = track.curves.rms
	local seconds = if rms ~= nil then rms.hop else 0
	local count = if seconds > 0 then math.max(math.ceil(duration / seconds), 0) else 0
	local profile: Profile = { hop = seconds, count = count, peak = 0, rms = {}, low = {}, mid = {}, high = {} }
	for index = 1, count do
		local curves = MixBeat.curvesAt(track, (index - 0.5) * seconds)
		local total = curves.bass + curves.mid + curves.high
		profile.rms[index] = math.clamp(curves.rms, 0, 1)
		profile.peak = math.max(profile.peak, profile.rms[index])
		profile.low[index] = if total > 0 then curves.bass / total else 0
		profile.mid[index] = if total > 0 then curves.mid / total else 0
		profile.high[index] = if total > 0 then curves.high / total else 0
	end
	return profile
end

-- A bin's rms as a share of the lane: over the track's peak, so the loudest bin fills it.
local function normalised(profile: Profile, rms: number): number
	if profile.peak <= 0 then
		return 0
	end
	return rms / profile.peak
end

function MixWaveRules.binLayers(profile: Profile, bin: number): (number, number, number)
	local index = bin + 1
	if bin < 0 or index > profile.count then
		return 0, 0, 0
	end
	local height = normalised(profile, profile.rms[index])
	local high = height * profile.high[index]
	return height, high + height * profile.mid[index], high
end

function MixWaveRules.overview(profile: Profile, bars: number): Overview
	local out: Overview = { height = {}, mid = {}, high = {} }
	for bar = 1, bars do
		local first = math.floor((bar - 1) * profile.count / bars) + 1
		local last = math.max(math.floor(bar * profile.count / bars), first)
		local rms, mid, high, n = 0, 0, 0, 0
		for index = first, math.min(last, profile.count) do
			rms += profile.rms[index]
			mid += profile.mid[index]
			high += profile.high[index]
			n += 1
		end
		local height = if n > 0 then normalised(profile, rms / n) else 0
		local midShare, highShare = if n > 0 then mid / n else 0, if n > 0 then high / n else 0
		out.height[bar] = height
		out.high[bar] = height * highShare
		out.mid[bar] = height * (midShare + highShare)
	end
	return out
end

function MixWaveRules.playedBars(pos: number, duration: number, bars: number): number
	if duration <= 0 then
		return 0
	end
	return math.clamp(math.floor(pos / duration * bars), 0, bars)
end

-- The index of the first time at or after the value, #times + 1 when none.
local function firstAtOrAfter(times: { number }, value: number): number
	local lo, hi = 1, #times + 1
	while lo < hi do
		local mid = (lo + hi) // 2
		if times[mid] < value then
			lo = mid + 1
		else
			hi = mid
		end
	end
	return lo
end

function MixWaveRules.markRange(times: { number }, from: number, to: number): (number, number)
	local first = firstAtOrAfter(times, from)
	local after = firstAtOrAfter(times, to)
	if times[after] ~= nil and times[after] <= to then
		after += 1
	end
	return first, after - 1
end

function MixWaveRules.litCells(level: number, cells: number): number
	return math.clamp(math.floor(level * cells + 0.5), 0, cells)
end

function MixWaveRules.phaseOffset(incoming: Side, other: Side): PhaseOffset
	local multiplier = MixJudge.nearestMultiplier(incoming.bpm, other.bpm)
	local gap, beatSeconds = MixJudge.gridGap(incoming, other, multiplier)
	-- from the incoming deck's tempo up the judge's gap is the incoming grid ahead of the other's, the meter's sign the reverse;
	-- below it the two read the other grid ahead of the incoming one, the same
	local beats = if multiplier >= 1 then -gap else gap
	return { beats = beats, ms = beats * beatSeconds * MS }
end

local function share(seconds: number, duration: number): number?
	if duration <= 0 or seconds < 0 or seconds > duration then
		return nil
	end
	return seconds / duration
end

function MixWaveRules.laneMarks(deck: MarkDeck, duration: number): LaneMarks
	local marks: LaneMarks = { cue = share(deck.cue, duration), loop = nil, hots = {} }
	local loop = deck.loop
	if loop ~= nil then
		local x = share(loop.start, duration)
		if x ~= nil then
			marks.loop = { x = x, w = math.min(loop.length, duration - loop.start) / duration }
		end
	end
	for index = 1, MixConfig.HotCue.Count do
		local at = deck.hotCues[index]
		local x = if at ~= nil then share(at, duration) else nil
		if x ~= nil then
			table.insert(marks.hots, { index = index, x = x })
		end
	end
	return marks
end

function MixWaveRules.playback(read: () -> (), draw: () -> (), connect: ((number) -> ()) -> () -> ()): (boolean) -> ()
	local interval = 1 / MixConfig.Wave.StateHz
	local elapsed = 0
	local disconnect: (() -> ())? = nil
	local function frame(dt: number)
		elapsed += dt
		if elapsed >= interval then
			elapsed = 0
			read()
		end
		draw()
	end
	return function(visible)
		local stop = disconnect
		if visible and stop == nil then
			elapsed = 0
			read()
			draw()
			disconnect = connect(frame)
		elseif not visible and stop ~= nil then
			stop()
			disconnect = nil
		end
	end
end

return table.freeze(MixWaveRules)
