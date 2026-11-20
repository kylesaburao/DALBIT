--!strict
-- The park lift's moving cab (brief 82 items 1 and 7) on plain numbers: the parts ParkLift builds in the car model, in
-- plate terms on the park lift's frame (Kit.Lifts.Park.Frame), from the car's footprint, the home stop's level and each
-- stop's door. Pure Luau: no Roblox API, values passed in, so the offline test drives it (studio/lifts/tests/parkcab.luau).
--   ParkCab.layout(cfg, inner, z, doors, doorH) -> { Piece }   the cab's parts: a floor plate under the footprint (its top
--       z), a ceiling panel over the riding volume (cfg.CabH over z), and on each of the footprint's four faces, flush
--       with its edge: a clear glass wall when no stop's door opens on that face (a blind face), or, on a door's face,
--       a jamb each side of the door's span, a head over it (doorH over z) and the door's two car leaves (Leaf, each half
--       the span, stop = that door's key). doors: stop key -> its landing door (ParkGeometry.door); inner: the footprint
--       (LiftGeometry.Rect), the shaft's inner rect
--   ParkCab.swept(pieces, drop) -> Box   the box the cab sweeps through a straight drop (the car is built at the upper
--       stop): its parts' extent, the bottom lowered by drop
-- Types: Piece (kind: a key of Cfg.Parts, that kind's name and Kit.SeoulTowers.Finish entry, its box), Cfg
-- (Kit.Lifts.Park's values read here).
-- ModuleScript at ServerScriptService.DalbitLifts.ParkCab. Mirror of studio/lifts/ParkCab.luau in the project folder.
local LiftGeometry = require("./LiftGeometry")

local ParkCab = {}

type Door = LiftGeometry.Door
type Rect = LiftGeometry.Rect
local Axis = LiftGeometry.Axis

-- a box in plate terms: x0 to x1, y0 to y1, z0 to z1
export type Box = { x0: number, y0: number, x1: number, y1: number, z0: number, z1: number }
export type Piece = { kind: string, name: string, finish: string, box: Box, stop: string? }
-- a part kind's name in the car and its finish
export type Part = { name: string, finish: string }
export type Cfg = {
	CabH: number,
	Cab: {
		FloorT: number,
		CeilT: number,
		WallT: number,
		LeafT: number,
		Parts: { [string]: Part },
	},
}

local KIND = table.freeze({
	Floor = "Floor",
	Ceiling = "Ceiling",
	Wall = "Wall",
	Jamb = "Jamb",
	Head = "Head",
	Leaf = "Leaf",
})
ParkCab.Kind = KIND

local FACES = table.freeze({
	{ axis = Axis.X, side = -1 },
	{ axis = Axis.X, side = 1 },
	{ axis = Axis.Y, side = -1 },
	{ axis = Axis.Y, side = 1 },
})

-- the box of a part standing on a face: u across the face (along its normal) and v along it, in plate x and y by axis
local function onFace(axis: string, u0: number, u1: number, v0: number, v1: number, z0: number, z1: number): Box
	if axis == Axis.X then
		return { x0 = u0, y0 = v0, x1 = u1, y1 = v1, z0 = z0, z1 = z1 }
	end
	return { x0 = v0, y0 = u0, x1 = v1, y1 = u1, z0 = z0, z1 = z1 }
end

function ParkCab.layout(cfg: Cfg, inner: Rect, z: number, doors: { [string]: Door }, doorH: number): { Piece }
	local c = cfg.Cab
	assert(doorH < cfg.CabH, "ParkCab.layout: the doors reach the cab's ceiling")
	local out: { Piece } = {}
	local function add(kind: string, box: Box, stop: string?)
		local part = c.Parts[kind]
		table.insert(out, { kind = kind, name = part.name, finish = part.finish, box = box, stop = stop })
	end
	add(KIND.Floor, { x0 = inner[1], y0 = inner[2], x1 = inner[3], y1 = inner[4], z0 = z - c.FloorT, z1 = z }, nil)
	add(
		KIND.Ceiling,
		{ x0 = inner[1], y0 = inner[2], x1 = inner[3], y1 = inner[4], z0 = z + cfg.CabH, z1 = z + cfg.CabH + c.CeilT },
		nil
	)
	local top = z + cfg.CabH
	for _, face in FACES do
		local k = if face.axis == Axis.X then 1 else 2
		local w = 3 - k
		local v0, v1 = inner[w], inner[w + 2]
		-- thickness t from the footprint's edge on this face, inward
		local function across(t: number): (number, number)
			if face.side > 0 then
				return inner[k + 2] - t, inner[k + 2]
			end
			return inner[k], inner[k] + t
		end
		local key: string? = nil
		for stop, door in doors do
			if door.axis == face.axis and door.inward == face.side then
				key = stop
			end
		end
		local u0, u1 = across(c.WallT)
		if key == nil then
			add(KIND.Wall, onFace(face.axis, u0, u1, v0, v1, z, top), nil)
		else
			local door = doors[key]
			add(KIND.Jamb, onFace(face.axis, u0, u1, v0, door.a0, z, top), key)
			add(KIND.Jamb, onFace(face.axis, u0, u1, door.a1, v1, z, top), key)
			add(KIND.Head, onFace(face.axis, u0, u1, door.a0, door.a1, z + doorH, top), key)
			local l0, l1 = across(c.LeafT)
			add(KIND.Leaf, onFace(face.axis, l0, l1, door.a0, door.mid, z, z + doorH), key)
			add(KIND.Leaf, onFace(face.axis, l0, l1, door.mid, door.a1, z, z + doorH), key)
		end
	end
	return out
end

function ParkCab.swept(pieces: { Piece }, drop: number): Box
	local b: Box = { x0 = math.huge, y0 = math.huge, x1 = -math.huge, y1 = -math.huge, z0 = math.huge, z1 = -math.huge }
	for _, p in pieces do
		b.x0, b.y0 = math.min(b.x0, p.box.x0), math.min(b.y0, p.box.y0)
		b.x1, b.y1 = math.max(b.x1, p.box.x1), math.max(b.y1, p.box.y1)
		b.z0, b.z1 = math.min(b.z0, p.box.z0), math.max(b.z1, p.box.z1)
	end
	b.z0 -= drop
	return b
end

return table.freeze(ParkCab)
