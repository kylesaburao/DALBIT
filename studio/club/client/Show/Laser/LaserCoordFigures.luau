--!strict
-- LaserCoordFigures: the laser figures brief 85's six patterns draw (item 13; the accepted spec,
-- docs/detail-notes/85-coordinated-firing: its READMEs and spec/patterns.py), a shape module in LaserDraw's dispatch by
-- shape. A pattern's LayerPlan.look names one (CoordNames.LaserLook, LaserNames.Shape's values); its parts give the
-- geometry: LaserCoordEclipse ECLIPSE's figures, LaserCoordStadium the stadium's (each part's header lists its figures
-- and their rules). A figure picks its own lasers (a set and place, or an aim class and ring), so on the other venue it
-- lights nothing, and on its own venue a member outside it stays dark.
-- The frame's coord (LaserField.Frame.coord, set by LaserFrame for a pattern's draw) gives the figure's input: value[i]
-- (0 to 1) the moving value emitter i takes (RISER's iris radius, CANOPY's far-end height; 1 with no coord or no value
-- for i, the figure open) and beams, the figure's beams the plan lights, 1-based per laser (every beam when nil).
-- Figures are still: they read no beat, turn or hold step, and draw with layout.shift at 0 (restored after). Every beam
-- goes through LaserField.put, so the clearance (LaserHeadroom) and each laser's aim window (its Pan either side of its
-- facing, Low and High) hold it, and a target behind its laser stays dark. A target over the stadium's ring rig is first
-- slid back along its beam to the rig's lowest underside, so the beam keeps the figure's line (the deck's fans); where
-- the clearance still binds (ECLIPSE's far ends over the overhead rig's underside, the inner ring's lenses over the
-- rig's underside) put lowers the target and the beam keeps its plan line. The beam caps stay LaserPlanRig's and
-- LaserFrame's: a figure lights every beam it names on every member.
-- Kit: Kit.LaserEngine.Shapes.Room.Coord (Tuning: the parts' fields), read off the layout's tuning.
-- API:
--   LaserCoordFigures.Shapes: { Shape }          the figures (LaserDraw dispatches each here by shape)
--   LaserCoordFigures.Ready: { [Shape]: true }   every figure: drawn in full
--   LaserCoordFigures.OneBeam: { [Shape]: true } none (a figure lights its own beam count per laser)
--   LaserCoordFigures.Still: { [Shape]: true }   the figures whose targets hold (every figure but its part's Moving
--                                                ones): a ring laser's beam in one rides its ring (BeamOut.ride)
--   LaserCoordFigures.evaluate(shape, layout, frame, members) -> boolean
--     writes every member's beams for the frame (members: emitter indices, nil every live one): the figure's beams the
--     coord lights, the rest dark; false, writing nothing, for a shape it doesn't draw
--   LaserCoordFigures.count(shape, layout, beams?) -> number
--     the beams the figure lights on the venue's live lasers with beams (nil: every beam): what a pattern's beam-cap
--     check reads; 0 for a shape it doesn't draw
--   LaserCoordFigures.perLaser(shape, layout, i) -> number   the beams emitter i has in the figure (0: none)
--   LaserCoordFigures.lights(shape, layout, i, beams?) -> boolean   whether emitter i is in the figure: it has a beam the
--     plan's beams list lights (nil: every beam); false for a shape it doesn't draw
-- Types: Tuning (Kit.LaserEngine.Shapes.Room.Coord).
-- Pure: no Roblox API, no Kit, no random source. Allocation: none. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserCoordFigures. Mirror of
-- studio/club/client/Show/Laser/LaserCoordFigures.luau. Test: studio/club/tests/show/laser_coord_figures.luau.
local LaserCoordEclipse = require("./LaserCoordEclipse")
local LaserCoordStadium = require("./LaserCoordStadium")
local LaserField = require("./LaserField")
local LaserNames = require("./LaserNames")

type Shape = LaserNames.Shape
type Layout = LaserField.Layout
type Frame = LaserField.Frame

export type Tuning = LaserCoordEclipse.Tuning & LaserCoordStadium.Tuning

-- a part: its figures, each laser's beam count and each beam's target
type Part = {
	Shapes: { Shape },
	Moving: { [Shape]: true },
	count: (shape: Shape, tuning: Tuning, layout: Layout, i: number) -> number,
	target: (
		shape: Shape,
		tuning: Tuning,
		layout: Layout,
		i: number,
		k: number,
		value: number
	) -> (number, number, number),
}

-- a figure's value with no coord, or none for the laser: the figure open
local OPEN = 1

local PART: { [Shape]: Part } = {}
local SHAPES: { Shape } = {}
local READY: { [Shape]: true } = {}
local STILL: { [Shape]: true } = {}
local PARTS: { Part } = { LaserCoordEclipse, LaserCoordStadium }
for _, part in PARTS do
	for _, shape: Shape in part.Shapes do
		PART[shape] = part
		READY[shape] = true
		if part.Moving[shape] == nil then
			STILL[shape] = true
		end
		table.insert(SHAPES, shape)
	end
end
table.sort(SHAPES)

local function tuningOf(layout: Layout): Tuning
	return layout.tuning.Room.Coord
end

-- a target over the ring rig's lowest underside (LaserHeadroom's rigUnder), from a lens under it, slid back along its
-- beam to that height: the beam keeps its line and carries on to its first hit, where put would lower the target and
-- tilt the beam
local function underRig(layout: Layout, i: number, x: number, y: number, z: number): (number, number, number)
	local under, p = layout.bounds.rigLow, layout.emitters[i].position
	if under == nil or z <= under or p.z >= under then
		return x, y, z
	end
	local t = (under - p.z) / (z - p.z)
	return p.x + (x - p.x) * t, p.y + (y - p.y) * t, under
end

-- whether a plan's beams list lights beam k (every beam when nil)
local function wanted(beams: { number }?, k: number): boolean
	return beams == nil or table.find(beams, k) ~= nil
end

local LaserCoordFigures = {}

LaserCoordFigures.Shapes = table.freeze(SHAPES)
LaserCoordFigures.Ready = table.freeze(READY)
LaserCoordFigures.OneBeam = table.freeze({} :: { [Shape]: true })
LaserCoordFigures.Still = table.freeze(STILL)

function LaserCoordFigures.perLaser(shape: Shape, layout: Layout, i: number): number
	local part = PART[shape]
	if part == nil then
		return 0
	end
	return math.min(part.count(shape, tuningOf(layout), layout, i), #layout.beams[i])
end

function LaserCoordFigures.lights(shape: Shape, layout: Layout, i: number, beams: { number }?): boolean
	for k = 1, LaserCoordFigures.perLaser(shape, layout, i) do
		if wanted(beams, k) then
			return true
		end
	end
	return false
end

function LaserCoordFigures.count(shape: Shape, layout: Layout, beams: { number }?): number
	local total = 0
	for _, i in layout.order do
		for k = 1, LaserCoordFigures.perLaser(shape, layout, i) do
			if wanted(beams, k) then
				total += 1
			end
		end
	end
	return total
end

function LaserCoordFigures.evaluate(shape: Shape, layout: Layout, frame: Frame, members: { number }?): boolean
	local part = PART[shape]
	if part == nil then
		return false
	end
	local tuning = tuningOf(layout)
	local coord = frame.coord
	local beams = if coord ~= nil then coord.beams else nil
	local shift = layout.shift
	layout.shift = 0
	for _, i in LaserField.select(layout, members) do
		if not layout.member[i] then
			continue
		end
		local n = LaserCoordFigures.perLaser(shape, layout, i)
		local value = if coord ~= nil and coord.value[i] ~= nil then coord.value[i] else OPEN
		for k, b in layout.beams[i] do
			if k <= n and wanted(beams, k) then
				local x, y, z = underRig(layout, i, part.target(shape, tuning, layout, i, k, value))
				LaserField.put(layout, i, k, x, y, z, true, false, false)
			else
				b.lit, b.hit = false, false
			end
		end
	end
	layout.shift = shift
	return true
end

return table.freeze(LaserCoordFigures)
