--!strict
-- LaserChaseRuns: the chase shapes that pick which lasers fire, each lit laser its fan's middle beam (brief 76 items 3
-- and 14; LaserChaseShapes' header is the contract): room chase, call and response, stack-up and lightning zig-zag. Each
-- shape is a rule for whether member i fires at the frame (lit), over the drawing members' places (LaserChaseCommon),
-- and its cycle: the step (bars) and steps in which every member it lights fires at some step's middle.
--   room_chase    -- one beam a chase step round the room by waveRank, RoomChaseLaps laps; then two beams half a ring
--                 -- apart running back as many laps (doubling and reversing), and again. Its step is the frame's
--                 -- chaseStep scaled by the turn's speed against a main section's (TurnBars.Main over turnBars), so it
--                 -- speeds up through a build as the build's turn quickens (LaserField.turnBars), and doubled until
--                 -- a laser's lit step holds a flash (brief 76 item 24: the frame's flashOn, LaserField.flashStep)
--   call_response -- in phrases of CallBars + AnswerBars + TogetherBars: the left half fires, then the right half, then
--                 -- every member; a part whose side has no drawing member fires every member
--   stack_up      -- members join round the room on each beat until all fire: one a beat, more a beat when the shape's
--                 -- beats (but its last, the build's dark beat LaserFrame draws) are fewer than its members
--   zigzag        -- one beam jumping across the room, left and right in turn outward from the stage and back, a
--                 -- ZigzagStepBeats jump each
-- A laser's lit runs start at least two steps apart in every shape: what holds each laser's flash gap (1 / MaxRate) at
-- the fastest tempo (laser_chase_shapes.luau measures it in seconds).
--
-- API:
--   LaserChaseRuns.Shapes: { Shape }                    the shapes drawn here
--   LaserChaseRuns.fires(shape, place, layout, frame, list, i, tuning) -> boolean   whether member i fires
--   LaserChaseRuns.cycle(shape, layout, frame, count, tuning) -> (stepBars, steps)  the shape's cycle over count members
-- Pure: no Roblox API, no Kit, no random source. Allocation: none. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserChaseRuns. Mirror of studio/club/client/Show/Laser/LaserChaseRuns.luau.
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

type Fires = (place: SyncPlace, layout: Layout, frame: Frame, list: { number }, i: number, tuning: Tuning) -> boolean
type Cycle = (layout: Layout, frame: Frame, count: number, tuning: Tuning) -> (number, number)

local SHAPE = LaserNames.Shape
-- the left side's mark in SyncPlace.side (LaserFieldTypes); the right is its negative
local LEFT = 1

-- a room chase's step, bars: the turn's speed's, doubled until it holds a flash (brief 76 item 24, LaserField.flashStep)
local function chaseBars(layout: Layout, frame: Frame): number
	return LaserField.flashStep(frame.chaseStep * frame.turnBars / layout.tuning.TurnBars.Main, frame)
end

-- the place 0..count-1 a there-and-back run stands at, step steps in
local function backAndForth(step: number, count: number): number
	if count <= 1 then
		return 0
	end
	local period = 2 * (count - 1)
	local at = step % period
	return if at < count then at else period - at
end

local FIRES: { [Shape]: Fires } = {
	[SHAPE.RoomChase] = function(place, layout, frame, list, i, tuning)
		local rank, count = LaserChaseCommon.ringRank(place, layout, list, i)
		local step = math.floor(frame.bar / chaseBars(layout, frame))
		local lap = step // (count * tuning.RoomChaseLaps)
		local at = step % count
		if lap % 2 == 0 then
			return rank == at
		end
		local back = count - 1 - at
		return rank == back or rank == (back + count // 2) % count
	end,
	[SHAPE.CallResponse] = function(place, layout, frame, list, i, tuning)
		local phrase = tuning.CallBars + tuning.AnswerBars + tuning.TogetherBars
		local into = frame.bar % phrase
		local side = if into < tuning.CallBars then LEFT elseif into < phrase - tuning.TogetherBars then -LEFT else 0
		return side == 0 or place.side[i] == side or LaserChaseCommon.sideCount(place, layout, list, side) == 0
	end,
	[SHAPE.StackUp] = function(place, layout, frame, list, i)
		local rank, count = LaserChaseCommon.ringRank(place, layout, list, i)
		local beats = math.max(1, frame.length * frame.barBeats - 1)
		local each = math.max(1, math.ceil(count / beats))
		return rank < (math.floor(LaserChaseCommon.beats(frame)) + 1) * each
	end,
	[SHAPE.Zigzag] = function(place, layout, frame, list, i, tuning)
		local rank, mine, others = LaserChaseCommon.sideRank(place, layout, list, i, true)
		-- left and right in turn from the left's first; a side's leftovers run on once the other's are spent
		local before = if place.side[i] == LEFT then math.min(rank, others) else math.min(rank + 1, others)
		local step = math.floor(LaserChaseCommon.beats(frame) / tuning.ZigzagStepBeats)
		return backAndForth(step, mine + others) == rank + before
	end,
}

local CYCLES: { [Shape]: Cycle } = {
	[SHAPE.RoomChase] = function(layout, frame, count, tuning)
		return chaseBars(layout, frame), 2 * count * tuning.RoomChaseLaps
	end,
	[SHAPE.CallResponse] = function(_layout, frame, _count, tuning)
		return 1 / frame.barBeats, (tuning.CallBars + tuning.AnswerBars + tuning.TogetherBars) * frame.barBeats
	end,
	[SHAPE.StackUp] = function(_layout, frame, count)
		return 1 / frame.barBeats, count
	end,
	[SHAPE.Zigzag] = function(_layout, frame, count, tuning)
		return tuning.ZigzagStepBeats / frame.barBeats, count
	end,
}

local SHAPES: { Shape } = {}
for shape in FIRES do
	table.insert(SHAPES, shape)
end
table.sort(SHAPES)

local LaserChaseRuns = {}

LaserChaseRuns.Shapes = table.freeze(SHAPES)

function LaserChaseRuns.fires(
	shape: Shape,
	place: SyncPlace,
	layout: Layout,
	frame: Frame,
	list: { number },
	i: number,
	tuning: Tuning
): boolean
	return FIRES[shape](place, layout, frame, list, i, tuning)
end

function LaserChaseRuns.cycle(
	shape: Shape,
	layout: Layout,
	frame: Frame,
	count: number,
	tuning: Tuning
): (number, number)
	return CYCLES[shape](layout, frame, count, tuning)
end

return table.freeze(LaserChaseRuns)
