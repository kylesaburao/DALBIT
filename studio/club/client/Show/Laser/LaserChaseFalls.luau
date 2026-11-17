--!strict
-- LaserChaseFalls: the chase shapes that pick a beam of each laser's fan and how bright it glows (brief 76 item 14;
-- LaserChaseShapes' header is the contract): the waterfall and the starfield. Each shape is a rule for member i's beam at
-- the frame (its fan place, 0 for dark, a pitch offset in degrees and a level), over the drawing members' places round
-- the room (LaserChaseCommon), and its cycle: the step (bars) and steps in which every beam it lights is lit at some
-- step's middle.
--   waterfall -- each member's fan beams lit one at a time from the top beam to the bottom, a chase step each, the fan
--             -- turned upright: beam c raised from WaterfallFallShare of Fan.Wave over the meeting point down to as far
--             -- under it. Each member's cascade starts WaterfallLagSteps after the one before it round the room
--             -- (waveRank), and the room's round (at least FanBeams steps) repeats; with the lag at most a fan's beams
--             -- some laser always falls
--   starfield -- one star a StarfieldStepBeats step: each member's star is one fixed beam of its fan (its place round
--             -- the room's turn through the fan), lit in a fixed scattered order (the members' places round the room
--             -- stepped by a stride coprime to their count, nearest the golden ratio's share of it: neighbours never
--             -- follow each other), glowing StarfieldTwinkleSteps steps on a soft rise and fall (BeamOut.level from 0 up
--             -- to 1 and back, never a hard flash). A still frame (REDUCE MOTION holds bar still) draws one still
--             -- picture
-- A laser's lit runs start at least two steps apart: what holds each laser's flash gap (1 / MaxRate) at the fastest
-- tempo (laser_chase_shapes.luau measures it in seconds).
--
-- API:
--   LaserChaseFalls.Shapes: { Shape }                   the shapes drawn here
--   LaserChaseFalls.beam(shape, place, layout, frame, list, i, tuning) -> (c, pitch, level)
--     member i's fan place to light (0: dark), its pitch offset (degrees) and level
--   LaserChaseFalls.cycle(shape, layout, frame, count, tuning) -> (stepBars, steps)  the shape's cycle over count members
-- Pure: no Roblox API, no Kit, no random source. Allocation: none. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserChaseFalls. Mirror of studio/club/client/Show/Laser/LaserChaseFalls.luau.
-- Test: studio/club/tests/show/laser_chase_shapes.luau.
local LaserChaseCommon = require("./LaserChaseCommon")
local LaserField = require("./LaserField")
local LaserFieldTypes = require("./LaserFieldTypes")
local LaserNames = require("./LaserNames")

type Layout = LaserFieldTypes.Layout
type Frame = LaserFieldTypes.Frame
type SyncPlace = LaserFieldTypes.SyncPlace
type Shape = LaserNames.Shape
type Tuning = LaserChaseCommon.Tuning

type Beam = (
	place: SyncPlace,
	layout: Layout,
	frame: Frame,
	list: { number },
	i: number,
	tuning: Tuning
) -> (number, number, number)
type Cycle = (layout: Layout, frame: Frame, count: number, tuning: Tuning) -> (number, number)

local SHAPE = LaserNames.Shape
-- the golden ratio's share (the starfield's scatter, the header): a constant of the order, not a tuning value
local GOLDEN_SHARE = (math.sqrt(5) - 1) / 2

local function coprime(s: number, count: number): boolean
	local a, b = s, count
	while b ~= 0 do
		a, b = b, a % b
	end
	return a == 1
end

-- the stride coprime to count nearest count's golden share (1 for a count of 2 or less)
local function stride(count: number): number
	local want = math.max(1, math.floor(count * GOLDEN_SHARE + 1 / 2))
	for d = 0, count do
		if want + d < count and coprime(want + d, count) then
			return want + d
		elseif want - d >= 1 and coprime(want - d, count) then
			return want - d
		end
	end
	return 1
end

local BEAMS: { [Shape]: Beam } = {
	[SHAPE.Waterfall] = function(place, layout, frame, list, i, tuning)
		local rank, count = LaserChaseCommon.ringRank(place, layout, list, i)
		local _, fan = LaserField.fanBeams(layout, i)
		local lag = tuning.WaterfallLagSteps
		local round = math.max(count * lag, layout.tuning.FanBeams)
		local step = math.floor(frame.bar / frame.chaseStep)
		local into = (step - rank * lag) % round
		if into >= fan then
			return 0, 0, 1
		end
		local c = into + 1
		local fall = tuning.WaterfallFallShare * layout.tuning.Fan.Wave
		return c, -LaserField.spread(c, fan) * fall, 1
	end,
	[SHAPE.Starfield] = function(place, layout, frame, list, i, tuning)
		local rank, count = LaserChaseCommon.ringRank(place, layout, list, i)
		local _, fan = LaserField.fanBeams(layout, i)
		local slot = (rank * stride(count)) % count
		local twinkle = tuning.StarfieldTwinkleSteps
		local step = LaserChaseCommon.beats(frame) / tuning.StarfieldStepBeats
		-- the glow's middle on its slot's step middle
		local u = ((step - slot - 1 / 2 + twinkle / 2) % count) / twinkle
		if u >= 1 then
			return 0, 0, 1
		end
		return rank % fan + 1, 0, math.sin(math.pi * u)
	end,
}

local CYCLES: { [Shape]: Cycle } = {
	[SHAPE.Waterfall] = function(layout, frame, count, tuning)
		return frame.chaseStep, math.max(count * tuning.WaterfallLagSteps, layout.tuning.FanBeams)
	end,
	[SHAPE.Starfield] = function(_layout, frame, count, tuning)
		return tuning.StarfieldStepBeats / frame.barBeats, count
	end,
}

local SHAPES: { Shape } = {}
for shape in BEAMS do
	table.insert(SHAPES, shape)
end
table.sort(SHAPES)

local LaserChaseFalls = {}

LaserChaseFalls.Shapes = table.freeze(SHAPES)

function LaserChaseFalls.beam(
	shape: Shape,
	place: SyncPlace,
	layout: Layout,
	frame: Frame,
	list: { number },
	i: number,
	tuning: Tuning
): (number, number, number)
	return BEAMS[shape](place, layout, frame, list, i, tuning)
end

function LaserChaseFalls.cycle(
	shape: Shape,
	layout: Layout,
	frame: Frame,
	count: number,
	tuning: Tuning
): (number, number)
	return CYCLES[shape](layout, frame, count, tuning)
end

return table.freeze(LaserChaseFalls)
