--!strict
-- LaserSnapShapes: the coordinated shapes that snap, sheet and burst across the whole venue on the beat (brief
-- 76 items 3, 6, 14 and 15).
--   beat_snaps     -- no sweeping: every laser snaps to a new still shape on each beat (a fan, a cross, a star, a
--                  -- sheet), like frames of a sequence (main and drops)
--   strobe_lattice -- crossing sheets of beams over the crowd that flash together (only a drop's peak moments)
--   shockwave      -- on a drop's downbeat, a ring of beams bursts outward from the room's centre, opening like a wave
--   pinwheel       -- beams from every laser meet at the stage and rotate round it like a wheel, stepping on each beat
--                  -- (main and drops)
--   wipe           -- a sheet of beams wipes across the venue from one side to the other on each bar, then back
--                  -- (main and drops)
--
-- evaluate draws nothing for now: the snap shapes package fills in each shape and lists it in Ready as it
-- does. Until a shape is in Ready no venue's record holds its members (LaserPlanRig) and no score menu names it.
--
-- API:
--   LaserSnapShapes.Shapes: { Shape }         the shapes this module draws (LaserDraw dispatches each here by shape)
--   LaserSnapShapes.Ready: { [Shape]: true }  the shapes it draws in full: a venue's record holds their members
--                                    (LaserDraw.isReady) and the aim windows' derivation counts their beams
--   LaserSnapShapes.evaluate(shape, layout, frame, members) -> boolean
--     writes every member's beams for the frame (members: emitter indices, nil every live one); false, writing nothing,
--     for a shape it doesn't draw
-- Pure: no Roblox API, no Kit, no random source. Allocation: none. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserSnapShapes. Mirror of
-- studio/club/client/Show/Laser/LaserSnapShapes.luau. Test: studio/club/tests/show/laser_shape_wiring.luau.
local LaserFieldTypes = require("./LaserFieldTypes")
local LaserNames = require("./LaserNames")

type Shape = LaserNames.Shape
type Layout = LaserFieldTypes.Layout
type Frame = LaserFieldTypes.Frame

local SHAPE = LaserNames.Shape

local SHAPES: { Shape } = { SHAPE.BeatSnaps, SHAPE.StrobeLattice, SHAPE.Shockwave, SHAPE.Pinwheel, SHAPE.Wipe }
table.sort(SHAPES)
local READY: { [Shape]: true } = {}

local LaserSnapShapes = {}

LaserSnapShapes.Shapes = table.freeze(SHAPES)
LaserSnapShapes.Ready = table.freeze(READY)
-- the shapes it lights at one beam per laser (LaserDraw.oneBeam): a venue's record budgets them at one
LaserSnapShapes.OneBeam = table.freeze({}) :: { [Shape]: true }

function LaserSnapShapes.evaluate(_shape: Shape, _layout: Layout, _frame: Frame, _members: { number }?): boolean
	return false
end

return table.freeze(LaserSnapShapes)
