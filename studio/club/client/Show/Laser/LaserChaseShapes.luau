--!strict
-- LaserChaseShapes: the coordinated shapes that run laser to laser round the whole venue (brief 76 items 3, 6, 14
-- and 15).
--   room_chase    -- one beam fires laser by laser round the venue in beat time, a ring of light running round
--                 -- the room, then doubling and reversing (main and builds, speeding up through a build)
--   call_response -- the left half fires, the right half answers, then everything hits together, in bar phrases
--                 -- (left and right as seen from the stage's front, mirrored about the venue's axis; main)
--   zigzag        -- one bright beam jumps across the room laser to laser in a zig-zag on sixteenth notes, within each
--                 -- laser's flash gap (drops)
--   waterfall     -- each laser's beams cascade from high to low in turn, round the room (main and drops)
--   starfield     -- single beams flick on and off in a fixed sparkling order across the whole room, calm but alive
--                 -- (breakdowns and calm sections; no flashes under REDUCE MOTION)
--   stack_up      -- in a build, lasers join one by one on each beat until the whole room fires, then the build's dark
--                 -- last beat
-- Each shape's rule is in its part: LaserChaseRuns (room chase, call and response, stack-up, zig-zag: which lasers
-- fire, each its fan's middle beam) and LaserChaseFalls (waterfall and starfield: which beam of each fan, its height
-- and its level); LaserChaseCommon holds their tuning, the members' places and the beam writes. Every shape lights at
-- most one beam per laser (OneBeam: a venue's record budgets it so, LaserDraw.oneBeam), on the laser's own fan at the
-- meeting point (LaserField.fanAim) through LaserField.put, and writes every other beam of its members dark; the
-- lasers' order round the room and their side are the layout's syncPlace (LaserFieldLayout), over the drawing members
-- only. A layout with no syncPlace draws nothing, warned (Reason.NoPlace). Every shape reads one clock, frame.bar
-- (beats are bar times barBeats); a still frame draws a still picture.
-- Kit: Kit.LaserEngine.Shapes.Room.Chase (RoomChaseLaps, CallBars, AnswerBars, TogetherBars, ZigzagStepBeats,
-- WaterfallFallShare, WaterfallLagSteps, StarfieldStepBeats, StarfieldTwinkleSteps), and the layout's Fan.Spread,
-- Fan.Wave, FanBeams and TurnBars.Main.
--
-- API:
--   LaserChaseShapes.Shapes: { Shape }         the shapes this module draws (LaserDraw dispatches each here by shape)
--   LaserChaseShapes.Ready: { [Shape]: true }  the shapes it draws in full: a venue's record holds their members
--                                    (LaserDraw.isReady) and the aim windows' derivation counts their beams
--   LaserChaseShapes.OneBeam: { [Shape]: true } the shapes lighting at most one beam per laser: all of them
--   LaserChaseShapes.Reason                    the warnings' reasons: NoPlace (the layout has no syncPlace)
--   LaserChaseShapes.evaluate(shape, layout, frame, members) -> boolean
--     writes every member's beams for the frame (members: emitter indices, nil every live one); false, writing nothing,
--     for a shape it doesn't draw
--   LaserChaseShapes.cycle(shape, layout, frame, members) -> (stepBars, steps)
--     the shape's cycle over the members (nil every live one) at the frame: every beam it lights over its life is lit
--     at the middle of one of steps steps of stepBars bars from bar 0 (the aim windows' derivation draws those)
-- Pure: no Roblox API, no Kit, no random source. Allocation: none. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserChaseShapes. Mirror of
-- studio/club/client/Show/Laser/LaserChaseShapes.luau. Test: studio/club/tests/show/laser_chase_shapes.luau.
local LaserChaseCommon = require("./LaserChaseCommon")
local LaserChaseFalls = require("./LaserChaseFalls")
local LaserChaseRuns = require("./LaserChaseRuns")
local LaserField = require("./LaserField")
local LaserFieldTypes = require("./LaserFieldTypes")
local LaserNames = require("./LaserNames")

type Shape = LaserNames.Shape
type Layout = LaserFieldTypes.Layout
type Frame = LaserFieldTypes.Frame

local SHAPE = LaserNames.Shape

local SHAPES: { Shape } =
	{ SHAPE.RoomChase, SHAPE.CallResponse, SHAPE.Zigzag, SHAPE.Waterfall, SHAPE.Starfield, SHAPE.StackUp }
table.sort(SHAPES)
-- each shape's part: true LaserChaseRuns, false LaserChaseFalls
local RUNS: { [Shape]: boolean } = {
	[SHAPE.RoomChase] = true,
	[SHAPE.CallResponse] = true,
	[SHAPE.StackUp] = true,
	[SHAPE.Zigzag] = true,
	[SHAPE.Waterfall] = false,
	[SHAPE.Starfield] = false,
}
local READY: { [Shape]: true } = {}
for shape: Shape in RUNS do
	READY[shape] = true
end
local ONE_BEAM: { [Shape]: true } = table.clone(READY)

local LaserChaseShapes = {}

LaserChaseShapes.Shapes = table.freeze(SHAPES)
LaserChaseShapes.Ready = table.freeze(READY)
LaserChaseShapes.OneBeam = table.freeze(ONE_BEAM)
LaserChaseShapes.Reason = table.freeze({
	NoPlace = "the layout has no syncPlace (the lasers' order round the room); a chase shape draws nothing",
})

function LaserChaseShapes.evaluate(shape: Shape, layout: Layout, frame: Frame, members: { number }?): boolean
	local runs = RUNS[shape]
	if runs == nil then
		return false
	end
	local list = LaserField.select(layout, members)
	local place = layout.syncPlace
	if place == nil then
		layout.warn(LaserChaseShapes.Reason.NoPlace, shape)
		for _, i in list do
			LaserChaseCommon.dark(layout, i)
		end
		return true
	end
	local tuning = LaserChaseCommon.tuning(layout)
	for _, i in list do
		if not layout.member[i] then
			continue
		end
		if runs then
			if LaserChaseRuns.fires(shape, place, layout, frame, list, i, tuning) then
				LaserChaseCommon.light(layout, frame, i, LaserChaseCommon.middle(layout, i), 0, 1)
			else
				LaserChaseCommon.dark(layout, i)
			end
		else
			local c, pitch, level = LaserChaseFalls.beam(shape, place, layout, frame, list, i, tuning)
			if c > 0 then
				LaserChaseCommon.light(layout, frame, i, c, pitch, level)
			else
				LaserChaseCommon.dark(layout, i)
			end
		end
	end
	return true
end

function LaserChaseShapes.cycle(shape: Shape, layout: Layout, frame: Frame, members: { number }?): (number, number)
	local list = LaserField.select(layout, members)
	local count = 0
	for _, i in list do
		if layout.member[i] then
			count += 1
		end
	end
	local tuning = LaserChaseCommon.tuning(layout)
	if RUNS[shape] == true then
		return LaserChaseRuns.cycle(shape, layout, frame, count, tuning)
	end
	return LaserChaseFalls.cycle(shape, layout, frame, count, tuning)
end

return table.freeze(LaserChaseShapes)
