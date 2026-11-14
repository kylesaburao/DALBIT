--!strict
-- MixGridRules: the beat grid's arithmetic for the hall player DJ's size picker, QUANTIZE, loops and beat jumps, and the
-- phrase countdown; pure (values passed in, no Roblox API); requires MixBeat and MixConfig. DeckMath calls it for the
-- Loop, LoopHalve, LoopDouble, JumpBack and JumpFwd verbs and the panel for its settings and the countdown, so the server, the
-- DJ's prediction and the readout agree. Every limit is MixConfig.Grid's, and the phrase is the judge's (MixConfig.Judge.Phrase.Units).
-- A beat list is the track's beat times in seconds; an index is a position in it (1 the first beat).
--   new()                               -- Settings { size, quantize } at MixConfig.Grid.DefaultSize and Quantize (the DJ's, kept per deck)
--   cycleSize(size)                     -- the next size of MixConfig.Grid.Sizes after `size`, the first after the last
--   validSize(size)                     -- whether `size` is one of MixConfig.Grid.Sizes
--   spacing(beats)                      -- the mean seconds between beats, nil with fewer than two
--   beatTime(beats, index)              -- the time of the beat at index, extended past either end at the mean spacing
--   loopOf(beats, index, pos, size, quantize)  -- a Loop of `size` beats from beat `index` (quantize) or from `pos`, long as the beats
--                                          from `index` run; nil without a spacing
--   resized(loop, beats, halve)         -- the loop halved or doubled, nil past MixConfig.Grid.MinLoopBeats or MaxLoopBeats
--   jumpTarget(beats, index, pos, size, direction, quantize, duration)  -- the song time `size` beats before (-1) or after (1): from
--                                          beat `index` when quantize, from `pos` otherwise; clamped to 0..duration
--   beatsToPhrase(grid, songTime, unit) -- whole beats left to the next phrase line (unit down to 1, so a line reads unit)
-- Types: Settings. Tested by tests/mix_grid_rules.luau.
local MixBeat = require("./MixBeat")
local MixConfig = require("./MixConfig")

export type Loop = { start: number, length: number } -- the shape of MixState.Loop
export type Settings = { size: number, quantize: boolean }

local LIMIT_EPSILON = 1e-6 -- beats: a loop at a limit is this close to it
local COUNT_EPSILON = 1e-6 -- beats: a phrase line is this close to the whole beat the count reads

local MixGridRules = {}

function MixGridRules.new(): Settings
	return { size = MixConfig.Grid.DefaultSize, quantize = MixConfig.Grid.Quantize }
end

function MixGridRules.validSize(size: number): boolean
	return table.find(MixConfig.Grid.Sizes, size) ~= nil
end

function MixGridRules.cycleSize(size: number): number
	local sizes = MixConfig.Grid.Sizes
	local at = table.find(sizes, size)
	if at == nil then
		return MixConfig.Grid.DefaultSize
	end
	return sizes[at % #sizes + 1]
end

function MixGridRules.spacing(beats: { number }): number?
	local count = #beats
	if count < 2 or beats[count] <= beats[1] then
		return nil
	end
	return (beats[count] - beats[1]) / (count - 1)
end

function MixGridRules.beatTime(beats: { number }, index: number): number
	local count = #beats
	local spacing = MixGridRules.spacing(beats)
	if index >= 1 and index <= count then
		return beats[index]
	elseif spacing == nil then
		return beats[math.clamp(index, 1, math.max(count, 1))]
	elseif index > count then
		return beats[count] + (index - count) * spacing
	end
	return beats[1] + (index - 1) * spacing
end

function MixGridRules.loopOf(beats: { number }, index: number, pos: number, size: number, quantize: boolean): Loop?
	if MixGridRules.spacing(beats) == nil then
		return nil
	end
	local from = MixGridRules.beatTime(beats, index)
	local length = MixGridRules.beatTime(beats, index + size) - from
	return { start = if quantize then from else pos, length = length }
end

function MixGridRules.resized(loop: Loop, beats: { number }, halve: boolean): Loop?
	local spacing = MixGridRules.spacing(beats)
	if spacing == nil then
		return nil
	end
	local grid = MixConfig.Grid
	local length = if halve then loop.length / 2 else loop.length * 2
	local inBeats = length / spacing
	if inBeats < grid.MinLoopBeats - LIMIT_EPSILON or inBeats > grid.MaxLoopBeats + LIMIT_EPSILON then
		return nil
	end
	return { start = loop.start, length = length }
end

function MixGridRules.jumpTarget(
	beats: { number },
	index: number,
	pos: number,
	size: number,
	direction: number,
	quantize: boolean,
	duration: number?
): number
	local target: number
	if quantize then
		target = MixGridRules.beatTime(beats, index + direction * size)
	else
		target = pos + direction * (MixGridRules.beatTime(beats, index + size) - MixGridRules.beatTime(beats, index))
	end
	return math.clamp(target, 0, if duration ~= nil then duration else math.huge)
end

function MixGridRules.beatsToPhrase(grid: MixBeat.Grid, songTime: number, unit: number): number
	local left = unit - MixBeat.phrasePosition(grid, songTime, unit)
	return math.clamp(math.ceil(left - COUNT_EPSILON), 1, unit)
end

return table.freeze(MixGridRules)
