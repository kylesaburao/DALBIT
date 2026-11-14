--!strict
-- MixStripAxis: the wave strip's time axis, pure (values passed in, no Roblox API; requires MixBeat, MixConfig, MixStripConfig). Both lanes show MixConfig.Wave.WindowSeconds of played time across their width with the playhead
-- MixConfig.Wave.PlayheadShare in, so a deck playing faster shows fewer song seconds in the same width. Two synced decks
-- therefore draw their beat lines the same distance apart and a beat of each on one x when their phase is 0, whatever their
-- tracks' own tempos (the boards' aligned beats across the seam). A song time sits at x = PlayheadShare + (time - pos) /
-- span of the lane's width, span = WindowSeconds x speed.
--   speed(rate)                  the speed the axis scales by: rate (DeckMath.speed) no lower than the slowest a deck plays
--   span(speed)                  the song seconds the lane's width holds
--   window(pos, speed)           (from, to): the song seconds at the lane's left and right edges
--   stripOffset(pos, speed)      the scrolling strip's Position.X scale: the strip is stripSize of the lane wide
--   stripSize(duration, speed)   the strip's Size.X scale
--   laneShare(time, pos, speed)  the share of the lane's width a song time sits at
--   binRange(from, to, hop)      (lo, hi): the first and last waveform bin (a bin is hop song seconds, MixWaveRules.Profile.hop) the
--                                window touches
--   poolBins(hop)                the bins a pool must hold for the widest window (the fastest speed) at that hop
--   lineKind(grid, time)         a beat line's kind at the beat time: Kind.Phrase, Kind.Bar or Kind.Beat
-- Types: none. Tested by tests/mix_strip_axis.luau.
local MixBeat = require("./MixBeat")
local MixConfig = require("./MixConfig")
local MixStripConfig = require("./MixStripConfig")

local Wave = MixConfig.Wave
local Line = MixStripConfig.Line
local SLOWEST = 1 - MixConfig.Tempo.Range - MixConfig.Nudge.Bend
local FASTEST = 1 + MixConfig.Tempo.Range + MixConfig.Nudge.Bend
local POOL_SLACK = 2 -- bins either side of the window a bar may still be drawn at

-- the kind of a beat line: a phrase line, a bar line or a plain beat
local Kind = table.freeze({ Phrase = "Phrase", Bar = "Bar", Beat = "Beat" })

local MixStripAxis = { Kind = Kind }

function MixStripAxis.speed(rate: number): number
	return math.max(rate, SLOWEST)
end

function MixStripAxis.span(speed: number): number
	return Wave.WindowSeconds * speed
end

function MixStripAxis.window(pos: number, speed: number): (number, number)
	local span = MixStripAxis.span(speed)
	local from = pos - Wave.PlayheadShare * span
	return from, from + span
end

function MixStripAxis.stripOffset(pos: number, speed: number): number
	return Wave.PlayheadShare - pos / MixStripAxis.span(speed)
end

function MixStripAxis.stripSize(duration: number, speed: number): number
	return duration / MixStripAxis.span(speed)
end

function MixStripAxis.laneShare(time: number, pos: number, speed: number): number
	return Wave.PlayheadShare + (time - pos) / MixStripAxis.span(speed)
end

function MixStripAxis.binRange(from: number, to: number, hop: number): (number, number)
	return math.floor(from / hop), math.floor(to / hop)
end

function MixStripAxis.poolBins(hop: number): number
	return math.ceil(Wave.WindowSeconds / hop * FASTEST) + POOL_SLACK
end

-- The beat number is a whole number at a beat's own time; the phrase position counts from the phrase grid.
function MixStripAxis.lineKind(grid: MixBeat.Grid, time: number): string
	local place = math.floor(MixBeat.phrasePosition(grid, time, Line.PhraseBeats) + 0.5) % Line.PhraseBeats
	if place == 0 then
		return Kind.Phrase
	elseif place % Line.BarBeats == 0 then
		return Kind.Bar
	end
	return Kind.Beat
end

return table.freeze(MixStripAxis)
