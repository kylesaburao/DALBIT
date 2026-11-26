--!strict
-- LaserCoordStadium: the stadium's pattern figures (brief 85 item 13; the accepted spec's stadium laser figures,
-- docs/detail-notes/85-coordinated-firing/spec/patterns.py), LaserCoordFigures' stadium part. Each figure picks its own
-- lasers by aim class and ring, and gives each of their beams a target; LaserCoordFigures draws them.
--   DeckFan, DeckFanWide -- the deck's lasers (aim Deck): one beam per Offsets entry, turned that far off the laser's
--                        -- bearing from the floor's centre, rising Rise, its target Run out (KICK WAVE and BURST; RUNWAY)
--   HoopRim, HoopInner, HoopOuter, HoopPylonLow, HoopPylonHigh -- one beam per laser, at the lens of the next laser of
--                        -- its own ring by rising bearing. A ring is the live lasers of one aim class at one lens height.
--                        -- Rim the floor rim's (aim Rim); Outer the outer ring's (aim Down); of the Out class's rings,
--                        -- Inner the one nearest the floor's centre, PylonLow the lowest of the rest and PylonHigh the
--                        -- others (the pylons' upper lasers)
--   StadiumIris          -- the pylon rings and the outer ring, one beam each through the point value times Radius to
--                        -- the laser's left of the floor's centre at height Z (value 0: every beam through the centre)
--   CanopyTent           -- the outer ring, one beam per Pans entry, turned that far to one side of the line to the
--                        -- floor's centre, Dip below level, its target Run out
-- Each beam carries on past its target to its first hit (the renderer's cast; LaserHeadroom holds the line past it).
-- API:
--   LaserCoordStadium.Shapes: { Shape }   the figures this part draws
--   LaserCoordStadium.Moving: { [Shape]: true }   the figures whose targets follow the coord value (StadiumIris); the
--                                         rest hold their targets
--   LaserCoordStadium.count(shape, tuning, layout, i) -> number      beams emitter i has in the figure (0: none)
--   LaserCoordStadium.target(shape, tuning, layout, i, k, value) -> (x, y, z)   beam k's target (k <= count)
-- Types: Tuning (Kit.LaserEngine.Shapes.Room.Coord, the fields the stadium's figures read).
-- Pure: no Roblox API, no Kit, no random source. Allocation: none. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserCoordStadium. Mirror of
-- studio/club/client/Show/Laser/LaserCoordStadium.luau. Test: studio/club/tests/show/laser_coord_figures.luau.
local LaserField = require("./LaserField")
local LaserNames = require("./LaserNames")

type Shape = LaserNames.Shape
type Layout = LaserField.Layout

export type Fan = { Offsets: { number }, Rise: number, Run: number }
export type Tuning = {
	DeckFan: Fan,
	DeckFanWide: Fan,
	StadiumIris: { Radius: number, Z: number },
	CanopyTent: { Pans: { number }, Dip: number, Run: number },
}

local SHAPE = LaserNames.Shape

local SHAPES: { Shape } = {
	SHAPE.DeckFan,
	SHAPE.DeckFanWide,
	SHAPE.HoopRim,
	SHAPE.HoopInner,
	SHAPE.HoopOuter,
	SHAPE.HoopPylonLow,
	SHAPE.HoopPylonHigh,
	SHAPE.StadiumIris,
	SHAPE.CanopyTent,
}
table.sort(SHAPES)

local LaserCoordStadium = {}

LaserCoordStadium.Shapes = table.freeze(SHAPES)
LaserCoordStadium.Moving = table.freeze({ [SHAPE.StadiumIris] = true } :: { [Shape]: true })

-- emitter i's plan distance from the floor's centre
local function radius(layout: Layout, i: number): number
	local p, c = layout.emitters[i].position, layout.anchors.floorCentre
	return math.sqrt((p.x - c.x) ^ 2 + (p.y - c.y) ^ 2)
end

local function sameRing(layout: Layout, i: number, j: number): boolean
	local a, b = layout.emitters[i], layout.emitters[j]
	return a.aim == b.aim and a.position.z == b.position.z
end

-- whether Out laser i's ring is the Out class's nearest the floor's centre: nearer than every Out laser of another ring
local function isInner(layout: Layout, i: number): boolean
	local out, mine = layout.names.Aim.Out, radius(layout, i)
	for _, j in layout.order do
		if layout.emitters[j].aim == out and not sameRing(layout, i, j) and radius(layout, j) <= mine then
			return false
		end
	end
	return true
end

-- whether Out laser i (not the inner ring's) is on the lowest of the other Out rings
local function isLowest(layout: Layout, i: number): boolean
	local out, z = layout.names.Aim.Out, layout.emitters[i].position.z
	for _, j in layout.order do
		if layout.emitters[j].aim == out and layout.emitters[j].position.z < z and not isInner(layout, j) then
			return false
		end
	end
	return true
end

-- whether emitter i is one of a pylon ring's lasers (an Out ring other than the inner one)
local function onPylon(layout: Layout, i: number): boolean
	return layout.emitters[i].aim == layout.names.Aim.Out and not isInner(layout, i)
end

-- whether emitter i is in the hoop figure's ring
local function inHoop(shape: Shape, layout: Layout, i: number): boolean
	local aim, names = layout.emitters[i].aim, layout.names.Aim
	if shape == SHAPE.HoopRim then
		return aim == names.Rim
	elseif shape == SHAPE.HoopOuter then
		return aim == names.Down
	elseif shape == SHAPE.HoopInner then
		return aim == names.Out and isInner(layout, i)
	elseif shape == SHAPE.HoopPylonLow then
		return onPylon(layout, i) and isLowest(layout, i)
	elseif shape == SHAPE.HoopPylonHigh then
		return onPylon(layout, i) and not isLowest(layout, i)
	end
	return false
end

-- the next live laser of emitter i's ring by rising bearing (layout.order is the live lasers in azimuth order); nil when
-- it is alone in its ring
local function nextInRing(layout: Layout, i: number): number?
	local order = layout.order
	local at = table.find(order, i)
	if at == nil then
		return nil
	end
	for step = 1, #order - 1 do
		local j = order[(at - 1 + step) % #order + 1]
		if sameRing(layout, i, j) then
			return j
		end
	end
	return nil
end

function LaserCoordStadium.count(shape: Shape, tuning: Tuning, layout: Layout, i: number): number
	local aim, names = layout.emitters[i].aim, layout.names.Aim
	if shape == SHAPE.DeckFan or shape == SHAPE.DeckFanWide then
		local fan = if shape == SHAPE.DeckFan then tuning.DeckFan else tuning.DeckFanWide
		return if aim == names.Deck then #fan.Offsets else 0
	elseif shape == SHAPE.StadiumIris then
		return if aim == names.Down or onPylon(layout, i) then 1 else 0
	elseif shape == SHAPE.CanopyTent then
		return if aim == names.Down then #tuning.CanopyTent.Pans else 0
	end
	return if inHoop(shape, layout, i) and nextInRing(layout, i) ~= nil then 1 else 0
end

function LaserCoordStadium.target(
	shape: Shape,
	tuning: Tuning,
	layout: Layout,
	i: number,
	k: number,
	value: number
): (number, number, number)
	local p = layout.emitters[i].position
	local c = layout.anchors.floorCentre
	if shape == SHAPE.DeckFan or shape == SHAPE.DeckFanWide then
		local fan = if shape == SHAPE.DeckFan then tuning.DeckFan else tuning.DeckFanWide
		local b = layout.azimuth[i] + math.rad(fan.Offsets[k])
		return p.x + fan.Run * math.cos(b), p.y + fan.Run * math.sin(b), p.z + fan.Run * math.tan(math.rad(fan.Rise))
	elseif shape == SHAPE.StadiumIris then
		local iris = tuning.StadiumIris
		local dx, dy = c.x - p.x, c.y - p.y
		local n = math.sqrt(dx * dx + dy * dy)
		local r = iris.Radius * value
		return c.x - dy / n * r, c.y + dx / n * r, iris.Z
	elseif shape == SHAPE.CanopyTent then
		local tent = tuning.CanopyTent
		local a = layout.azimuth[i] + math.pi + math.rad(tent.Pans[k])
		return p.x + tent.Run * math.cos(a), p.y + tent.Run * math.sin(a), p.z - tent.Run * math.tan(math.rad(tent.Dip))
	end
	local j = nextInRing(layout, i) :: number
	local q = layout.emitters[j].position
	return q.x, q.y, q.z
end

return table.freeze(LaserCoordStadium)
