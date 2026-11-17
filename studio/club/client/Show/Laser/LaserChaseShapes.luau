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
--
-- evaluate draws nothing for now: the chase shapes package fills in each shape and lists it in Ready as it
-- does. Until a shape is in Ready no venue's record holds its members (LaserPlanRig) and no score menu names it.
--
-- API:
--   LaserChaseShapes.Shapes: { Shape }         the shapes this module draws (LaserDraw dispatches each here by shape)
--   LaserChaseShapes.Ready: { [Shape]: true }  the shapes it draws in full: a venue's record holds their members
--                                    (LaserDraw.isReady) and the aim windows' derivation counts their beams
--   LaserChaseShapes.evaluate(shape, layout, frame, members) -> boolean
--     writes every member's beams for the frame (members: emitter indices, nil every live one); false, writing nothing,
--     for a shape it doesn't draw
-- Pure: no Roblox API, no Kit, no random source. Allocation: none. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserChaseShapes. Mirror of
-- studio/club/client/Show/Laser/LaserChaseShapes.luau. Test: studio/club/tests/show/laser_shape_wiring.luau.
local LaserFieldTypes = require("./LaserFieldTypes")
local LaserNames = require("./LaserNames")

type Shape = LaserNames.Shape
type Layout = LaserFieldTypes.Layout
type Frame = LaserFieldTypes.Frame

local SHAPE = LaserNames.Shape

local SHAPES: { Shape } =
	{ SHAPE.RoomChase, SHAPE.CallResponse, SHAPE.Zigzag, SHAPE.Waterfall, SHAPE.Starfield, SHAPE.StackUp }
table.sort(SHAPES)
local READY: { [Shape]: true } = {}

local LaserChaseShapes = {}

LaserChaseShapes.Shapes = table.freeze(SHAPES)
LaserChaseShapes.Ready = table.freeze(READY)
-- the shapes it lights at one beam per laser (LaserDraw.oneBeam): a venue's record budgets them at one
LaserChaseShapes.OneBeam = table.freeze({}) :: { [Shape]: true }

function LaserChaseShapes.evaluate(_shape: Shape, _layout: Layout, _frame: Frame, _members: { number }?): boolean
	return false
end

return table.freeze(LaserChaseShapes)
