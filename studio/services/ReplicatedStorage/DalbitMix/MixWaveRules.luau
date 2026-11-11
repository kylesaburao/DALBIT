--!strict
-- MixWaveRules: the arithmetic of the DJ panel's waveforms, overview, level meters and phase meter, pure (values passed in, no
-- Roblox API); requires MixBeat and MixConfig. MixWave (the client glue) draws what these return. Every window number is
-- MixConfig.Wave; the HIGH colour is passed in (Kit.Display.Led), LOW and MID are MixConfig.Wave.Colors.
-- docs/detail-notes/61/dj-workflow.md "The waveform", brief 61 items 116 and 117.
--   barSeconds()                          -- WindowSeconds / WindowBars: the song time one bar spans (the curves' 0.25 s hop)
--   windowStart(pos)                      -- the song time at the strip's left edge: the playhead sits PlayheadShare in
--   stripOffset(windowStartSeconds)       -- the strip's Position.X scale: the strip is duration / WindowSeconds of the lane wide
--   binRange(windowStartSeconds)          -- (lo, hi): the first and last bin the window touches (bin k spans k x barSeconds on)
--   enterRange(oldLo, oldHi, lo, hi)      -- (from, to): the bins to draw when the window moves from the old range to the new one
--                                            (only the entering ones when it moved forward, all when it jumped or moved back)
--   profile(track, duration)              -- Profile: per 0.25 s bin the rms and the bass, mid and high shares, made once per track
--   binStack(profile, bin)                -- (low, mid, high): the three band heights of one bar as shares of the lane, bottom up,
--                                            summing to the rms (all 0 outside the track)
--   blendRgb(low, mid, high, colors)      -- (r, g, b): the colour of a bar with those band shares, a weighted mean of the colours
--   overview(profile, bars, colors)       -- Overview: bars heights and colours, each the mean of its stretch of bins
--   playedBars(pos, duration, bars)       -- how many overview bars the playhead has passed (they are dimmed)
--   markRange(times, from, to)            -- (first, last): the indices of the ascending times inside [from, to], first > last
--                                            when none (beat ticks and phrase marks)
--   litCells(level, cells)                -- how many of a meter's cells a level 0..1 lights, from the bottom
--   phaseOffset(incoming, other)          -- PhaseOffset: how far the incoming deck's beat is behind the other's, in the faster
--                                            deck's beats (-0.5..0.5) and in ms, positive when late; the half or double tempo
--                                            pairing the judge's cut uses (the Sync.Multipliers nearest the tempos), so the
--                                            meter and the judge read the same gap
--   phaseBars(beats)                      -- (reference, moving): the two phase meter bars' centres across the meter, 0..1
--   phaseText(deckId, ms)                 -- "B +12 MS": the deck, its sign and the whole ms
-- Types: Profile, Overview, Colors, Side, PhaseOffset. Tested by tests/mix_wave_rules.luau.
local MixBeat = require("./MixBeat")
local MixConfig = require("./MixConfig")

export type Rgb = MixConfig.Rgb
export type Colors = { Low: Rgb, Mid: Rgb, High: Rgb }
export type Profile = {
	count: number,
	rms: { number },
	low: { number },
	mid: { number },
	high: { number },
}
export type Overview = { height: { number }, r: { number }, g: { number }, b: { number } }
export type Side = { track: MixBeat.Track, pos: number, bpm: number }
export type PhaseOffset = { beats: number, ms: number }

local MS = 1000
local SECONDS_PER_MINUTE = 60
local Wave = MixConfig.Wave

-- The panel's own drawing numbers; they follow the boards (docs/detail-notes/61/dj-ui/Main and Metrics).
local Look = table.freeze({
	BarFill = 0.8, -- the share of a bin's width a bar fills, the rest the gap between bars
	TickPixels = 1, -- a beat tick's width in px
	PhrasePixels = 3, -- a phrase mark's width in px
	TickTransparency = 0.75,
	PlayedTransparency = 0.65, -- the overview's played part
	ReferenceTransparency = 0.5, -- the phase meter's fixed bar (the moving bar is lit)
	BarPixels = 3, -- the phase meter bars' width in px
	MaxMarks = 64, -- beat ticks drawn at once: 16 s holds 54 beats at 200 BPM
	MaxPhraseMarks = 4,
})
-- The word after a phase readout's number.
local Words = table.freeze({ Ms = "MS", Plus = "+", Minus = "-" })

local MixWaveRules = { Look = Look, Words = Words }

function MixWaveRules.barSeconds(): number
	return Wave.WindowSeconds / Wave.WindowBars
end

function MixWaveRules.windowStart(pos: number): number
	return pos - Wave.PlayheadShare * Wave.WindowSeconds
end

function MixWaveRules.stripOffset(windowStartSeconds: number): number
	return -windowStartSeconds / Wave.WindowSeconds
end

function MixWaveRules.binRange(windowStartSeconds: number): (number, number)
	local seconds = MixWaveRules.barSeconds()
	return math.floor(windowStartSeconds / seconds), math.floor((windowStartSeconds + Wave.WindowSeconds) / seconds)
end

function MixWaveRules.enterRange(oldLo: number?, oldHi: number?, lo: number, hi: number): (number, number)
	if oldLo == nil or oldHi == nil or lo < oldLo or lo > oldHi + 1 then
		return lo, hi
	end
	return math.max(lo, oldHi + 1), hi
end

function MixWaveRules.profile(track: MixBeat.Track, duration: number): Profile
	local seconds = MixWaveRules.barSeconds()
	local count = math.max(math.ceil(duration / seconds), 0)
	local profile: Profile = { count = count, rms = {}, low = {}, mid = {}, high = {} }
	for index = 1, count do
		local curves = MixBeat.curvesAt(track, (index - 0.5) * seconds)
		local total = curves.bass + curves.mid + curves.high
		profile.rms[index] = math.clamp(curves.rms, 0, 1)
		profile.low[index] = if total > 0 then curves.bass / total else 0
		profile.mid[index] = if total > 0 then curves.mid / total else 0
		profile.high[index] = if total > 0 then curves.high / total else 0
	end
	return profile
end

function MixWaveRules.binStack(profile: Profile, bin: number): (number, number, number)
	local index = bin + 1
	if bin < 0 or index > profile.count then
		return 0, 0, 0
	end
	local height = profile.rms[index]
	return height * profile.low[index], height * profile.mid[index], height * profile.high[index]
end

function MixWaveRules.blendRgb(low: number, mid: number, high: number, colors: Colors): (number, number, number)
	local total = low + mid + high
	if total <= 0 then
		return colors.Low.r, colors.Low.g, colors.Low.b
	end
	local l, m, h = colors.Low, colors.Mid, colors.High
	return (low * l.r + mid * m.r + high * h.r) / total,
		(low * l.g + mid * m.g + high * h.g) / total,
		(low * l.b + mid * m.b + high * h.b) / total
end

function MixWaveRules.overview(profile: Profile, bars: number, colors: Colors): Overview
	local out: Overview = { height = {}, r = {}, g = {}, b = {} }
	for bar = 1, bars do
		local first = math.floor((bar - 1) * profile.count / bars) + 1
		local last = math.max(math.floor(bar * profile.count / bars), first)
		local rms, low, mid, high, n = 0, 0, 0, 0, 0
		for index = first, math.min(last, profile.count) do
			local height = profile.rms[index]
			rms += height
			low += height * profile.low[index]
			mid += height * profile.mid[index]
			high += height * profile.high[index]
			n += 1
		end
		out.height[bar] = if n > 0 then rms / n else 0
		out.r[bar], out.g[bar], out.b[bar] = MixWaveRules.blendRgb(low, mid, high, colors)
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

-- The signed distance to the nearest whole number, in -0.5 up to 0.5.
local function wrapUnit(x: number): number
	return x - math.floor(x + 0.5)
end

-- The multiplier in Sync.Multipliers (incoming tempo = other tempo x it) nearest the pair.
local function nearestMultiplier(bpmIn: number, bpmOther: number): number
	local best, bestShare = 1, math.huge
	for _, multiplier in MixConfig.Sync.Multipliers do
		local share = math.abs(bpmIn / (bpmOther * multiplier) - 1)
		if share < bestShare then
			best, bestShare = multiplier, share
		end
	end
	return best
end

function MixWaveRules.phaseOffset(incoming: Side, other: Side): PhaseOffset
	local multiplier = nearestMultiplier(incoming.bpm, other.bpm)
	local posIn = MixBeat.beatNumberAt(incoming.track, incoming.pos)
	local posOther = MixBeat.beatNumberAt(other.track, other.pos)
	local beats, beatSeconds
	if multiplier >= 1 then
		beats, beatSeconds = wrapUnit(multiplier * posOther - posIn), SECONDS_PER_MINUTE / incoming.bpm
	else
		beats, beatSeconds = wrapUnit(posOther - posIn / multiplier), SECONDS_PER_MINUTE / other.bpm
	end
	return { beats = beats, ms = beats * beatSeconds * MS }
end

function MixWaveRules.phaseBars(beats: number): (number, number)
	local centre = 0.5
	return centre, math.clamp(centre + beats, 0, 1)
end

function MixWaveRules.phaseText(deckId: string, ms: number): string
	local whole = math.floor(math.abs(ms) + 0.5)
	local sign = if ms < 0 and whole > 0 then Words.Minus else Words.Plus
	return `{deckId} {sign}{whole} {Words.Ms}`
end

return table.freeze(MixWaveRules)
