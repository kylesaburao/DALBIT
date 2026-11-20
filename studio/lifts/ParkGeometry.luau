--!strict
-- The park lift's geometry on plain numbers (brief 66 items 21.2, 21.3 and 21.33; Kit.Lifts.Park's comment has the
-- built names): from the boxes gust-hall's hall build gives each stop (its cab floor and its landing leaves, in the
-- park lift's frame's plate terms, Kit.Lifts.Park.Frame), the bank the lifts' runtime starts (ParkLift): each stop's
-- landing door (a LiftGeometry.Door on its own wall: the 151 door faces east, the park door north), the car's footprint,
-- each stop's doorway, its floors and look (LiftGeometry.Served) and its spec (LiftGeometry.BankSpec). Pure Luau: no
-- Roblox API, values passed in, so the offline tests drive it (studio/lifts/tests/parkgeometry.luau).
--   ParkGeometry.door(cab, leaves) -> Door        a stop's landing door: its wall's axis and inward by which way the
--       leaves stand from the cab floor's middle (the larger plate component), its face the leaves' outer face along
--       that normal, x their middle along it, its span (a0, a1, mid) theirs along the wall
--   ParkGeometry.shaft(cab, doors) -> Cab         the car's footprint: inner its cab floor's rect, outer that rect grown
--       to each door's face (the void net's footprint)
--   ParkGeometry.doorway(door, cab) -> Rect       where someone holds a stop's doors: the door's span along the wall,
--       across its normal from the cab floor's edge on the door's side to the door's face, the leaves between
--   ParkGeometry.served(cfg, levels, doorH) -> Served   the bank's floors (each stop's figure, names and counter number
--       from cfg, its level from levels: the built cab floor's), its car's number, the doors' height and the cab's
--   ParkGeometry.spec(cfg, levels) -> BankSpec    one car, both stops lowest first, no tickets, home cfg.MAIN, its
--       motion cfg's (Kind, Ride, Soft: the car glides its shaft)
-- Types: Box (a part's plate box), Cfg (Kit.Lifts.Park's values read here).
-- ModuleScript at ServerScriptService.DalbitLifts.ParkGeometry. Mirror of studio/lifts/ParkGeometry.luau in the project
-- folder.
local LiftGeometry = require("./LiftGeometry")

local ParkGeometry = {}

type Door = LiftGeometry.Door
type Rect = LiftGeometry.Rect
local Axis = LiftGeometry.Axis

-- a built part's box in plate terms: x0 to x1, y0 to y1, z0 to z1
export type Box = { x0: number, y0: number, x1: number, y1: number, z0: number, z1: number }
-- a stop's own values read here (Kit.Lifts.Park.Stops' entries): its figure, names and counter number
export type Stop = { label: string, ko: string, en: string, n: number }
-- Kit.Lifts.Park's values read here
export type Cfg = {
	Bank: string,
	CarName: string,
	Number: string,
	MAIN: string,
	CabH: number,
	Kind: string,
	Ride: number,
	Soft: number,
	Stops: { [string]: Stop },
}

-- the middle of a box's footprint
local function middle(b: Box): (number, number)
	return (b.x0 + b.x1) / 2, (b.y0 + b.y1) / 2
end

function ParkGeometry.door(cab: Box, leaves: { Box }): Door
	assert(#leaves > 0, "ParkGeometry.door: a stop has no leaves")
	local lo = { math.huge, math.huge }
	local hi = { -math.huge, -math.huge }
	for _, b in leaves do
		lo[1], lo[2] = math.min(lo[1], b.x0), math.min(lo[2], b.y0)
		hi[1], hi[2] = math.max(hi[1], b.x1), math.max(hi[2], b.y1)
	end
	local cx, cy = middle(cab)
	local dx, dy = (lo[1] + hi[1]) / 2 - cx, (lo[2] + hi[2]) / 2 - cy
	-- the normal: plate x (k 1) or y (k 2), whichever way the leaves stand further from the cab's middle
	local axis, k, d = Axis.X, 1, dx
	if math.abs(dy) > math.abs(dx) then
		axis, k, d = Axis.Y, 2, dy
	end
	local inward = if d >= 0 then 1 else -1
	local w = 3 - k -- the wall's way
	return {
		axis = axis,
		face = if inward > 0 then hi[k] else lo[k],
		inward = inward,
		a0 = lo[w],
		a1 = hi[w],
		mid = (lo[w] + hi[w]) / 2,
		x = (lo[k] + hi[k]) / 2,
	}
end

function ParkGeometry.shaft(cab: Box, doors: { Door }): LiftGeometry.Cab
	local inner = { cab.x0, cab.y0, cab.x1, cab.y1 }
	local outer = table.clone(inner)
	for _, door in doors do
		for _, p in { LiftGeometry.at(door, door.face, door.a0), LiftGeometry.at(door, door.face, door.a1) } do
			outer[1], outer[2] = math.min(outer[1], p[1]), math.min(outer[2], p[2])
			outer[3], outer[4] = math.max(outer[3], p[1]), math.max(outer[4], p[2])
		end
	end
	return { outer = outer, inner = inner }
end

function ParkGeometry.doorway(door: Door, cab: LiftGeometry.Cab): Rect
	local _, frontIn = LiftGeometry.depth(door, cab)
	local u0, u1 = math.min(frontIn, door.face), math.max(frontIn, door.face)
	local a = LiftGeometry.at(door, u0, door.a0)
	local b = LiftGeometry.at(door, u1, door.a1)
	return { math.min(a[1], b[1]), math.min(a[2], b[2]), math.max(a[1], b[1]), math.max(a[2], b[2]) }
end

function ParkGeometry.served(cfg: Cfg, levels: { [string]: number }, doorH: number): LiftGeometry.Served
	local floors: { [string]: LiftGeometry.FloorRec } = {}
	for key, stop in cfg.Stops do
		floors[key] = { z = levels[key], n = stop.n, ko = stop.ko, en = stop.en, label = stop.label, framed = false }
	end
	return {
		floors = floors,
		numbers = { [cfg.CarName] = cfg.Number },
		doorH = doorH,
		carH = cfg.CabH,
		home = cfg.MAIN,
	}
end

function ParkGeometry.spec(cfg: Cfg, levels: { [string]: number }): LiftGeometry.BankSpec
	local floors: { string } = {}
	for key in cfg.Stops do
		table.insert(floors, key)
	end
	table.sort(floors, function(a: string, b: string): boolean
		return levels[a] < levels[b]
	end)
	return {
		name = cfg.Bank,
		cars = { cfg.CarName },
		doors = { 1 },
		floors = floors,
		tickets = false,
		home = cfg.MAIN,
		service = false,
		motion = { kind = cfg.Kind, ride = cfg.Ride, soft = cfg.Soft },
	}
end

return table.freeze(ParkGeometry)
