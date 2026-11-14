--!strict
-- The sky car template's additions (brief 69 items 36, 37, 64 and 72; docs/detail-notes/68/item64-design.md with its
-- corrections): the tail plates, the end lamps and the landing light, as entries in the recipes' record shape and frame
-- (SkyCarRecipes, the accepted Lens car's, byte-locked, so these live apart), which Build/SkyCar builds after the
-- recipes through the same element builder, finish and Fingerprint. Names are SkyCarNames.Part's Plates, Lamps and
-- Landing; the recipes' vocabulary (a primitive's op, a shape) is this module's Op and Shape, which Build/SkyCar reads
-- too. No Roblox API beyond the require of SkyCarNames.
--   SkyCarAdditions.entries(recipeUnions) -> Additions
--       { unions, parts }, each in build order, from the recipes' unions (for the cutters, below); errors naming a
--       cutter the recipes lack.
--   SkyCarAdditions.Op, SkyCarAdditions.Shape   the recipes' ops and shapes, as the recipes write them
-- The numbers are end A's (CruiseA's, the recipes' +x), in the recipes' frame (x along the car, y up, z across: Root's
-- -Z, Y and X). End B's entries are end A's turned a half turn about the car's up (x negated, the turn's Y plus 180, as
-- the design's correction 4 asks: never mirrored), so every piece faces out on its Right side at both ends and the
-- plate's text reads true. The cutters that keep a piece out of the car's own shapes are the recipes' own primitives,
-- each found by its union, op, shape and end and cut as a negate: the spine's outer ball (DomeSpine's add Ball) and the
-- cabin's hollow (BellyShell's tool-add Ball).
--   - Plate (PlateA, PlateB): reclined Tilt degrees on the spine's foot just above the belt line. Its Bezel (brass) is
--     placed by its centre; its Face (lacquer, carrying the plate's SurfaceGui) sits on the bezel's front, standing half
--     its own thickness proud; its Plinth (lacquer) is a block on the bezel's back, less the spine's outer ball and less
--     everything below its floor (clear of the belt line), so it fills the wedge to the dome and never cuts the spine
--     or the glass.
--   - Lamp (LampAL, LampAR, LampBL, LampBR): flanking the sensor pane under the running light, L at -z and R at +z. Its
--     Housing (lacquer) is a barrel along the car, less the cabin's hollow, so its back stays in the nose's shell; its
--     Bezel (brass) a ring round the barrel's mouth; its Tail (red Neon) a disc in the ring and its Head (white Neon) a
--     disc in front of it.
--   - Landing light (LandingLight): under the belly's flat centre, its parts turned so their Right side faces down: the
--     Housing (lacquer) disc sunk into the belly, the Bezel (brass) ring and the Lens (warm Glow Neon) in it.
-- Types: Triple, Prim, Union, Part, Additions, Cutter (a recipe union as entries reads it: its name and primitives).
-- ModuleScript at ServerStorage.DalbitBuild.SkyCarAdditions. Mirror of studio/build/SkyCarAdditions.luau. Test:
-- studio/build/tests/sky_car.luau (its harness builds and checks every entry).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SkyCarNames = require(ReplicatedStorage.DalbitSkyCar.SkyCarNames)

export type Triple = { number }
export type Prim = { shape: string, op: string, size: Triple, pos: Triple, rot: Triple }
export type Union = { name: string, group: string, palette: string, material: string, prims: { Prim } }
export type Part = {
	name: string,
	group: string,
	shape: string,
	size: Triple,
	pos: Triple,
	rot: Triple,
	palette: string,
	material: string,
}
export type Additions = { unions: { Union }, parts: { Part } }
export type Cutter = { name: string, prims: { Prim } }

local MODULE = "SkyCarAdditions: "
local P = SkyCarNames.Part

local Op = table.freeze({ Add = "add", Negate = "negate", ToolAdd = "tool-add", ToolNegate = "tool-negate" })
local Shape = table.freeze({ Block = "Block", Ball = "Ball", Cylinder = "Cylinder" })

-- each piece's palette name (Kit.Palette, else Kit.Finish) and material (an Enum.Material name)
type Finish = { palette: string, material: string }
local FINISH = table.freeze({
	Brass = { palette = "Brass", material = "Metal" },
	Lacquer = { palette = "Lacquer", material = "SmoothPlastic" },
	Head = { palette = "LedWhite", material = "Neon" },
	Tail = { palette = "LaserRed", material = "Neon" },
	Lens = { palette = "Glow", material = "Neon" },
})
-- the entries' groups, as the recipes group their pieces
local GROUP = table.freeze({ Plate = "Tail plates", Lamp = "End lamps", Landing = "Landing light" })

-- a half turn, degrees: end B's turn about the car's up
local HALF_TURN = 180
-- the unturned and a turn's axes
local NO_TURN: Triple = { 0, 0, 0 }

-- the plate (end A): reclined Tilt degrees (item 72: "tilted back"), its bezel's centre at Bezel, its pieces' sizes as
-- the recipes give a Block's (x the thickness along the face's normal, y the height, z the width)
local PLATE = table.freeze({
	Tilt = 30,
	Bezel = { size = { 0.06, 1.2, 2.8 }, pos = { 13.074, 1.105, 0 } },
	Face = { 0.04, 1.1, 2.7 },
	Plinth = { 1, 1.2, 2.8 },
	-- the plinth's floor cut, everything under its top: the top at y 0.56, over the belt line's top (y 0.54)
	Floor = { size = { 30, 8, 16 }, pos = { 0, -3.44, 0 } },
})
-- a lamp (end A): its centre's height and its distance across from the car's centre line; each piece's station along
-- the car (its centre's x), its length and diameter. The Housing runs back into the shell to where the cabin's hollow cuts
-- it; the Bezel is a ring, Hole across inside, round the discs
type Disc = { x: number, length: number, dia: number }
local LAMP = table.freeze({
	Y = -0.95,
	Across = 1.75,
	Housing = { x = 12.6, length = 0.9, dia = 0.74 },
	Bezel = { x = 13.035, length = 0.05, dia = 0.78, hole = 0.62 },
	Tail = { x = 13.04, length = 0.06, dia = 0.6 },
	Head = { x = 13.06, length = 0.06, dia = 0.6 },
})
-- the landing light, on the car's centre under the belly (whose flat underside is at y -4.7): each piece's height, length
-- and diameter, the pieces turned a quarter about z so their Right side faces down
local LANDING = table.freeze({
	Turn = { 0, 0, -90 },
	Housing = { y = -4.74, length = 0.12, dia = 1 },
	Bezel = { y = -4.8, length = 0.05, dia = 1.08, hole = 0.82 },
	Lens = { y = -4.81, length = 0.06, dia = 0.8 },
})
-- a ring's hole cutter is this many times the ring's length, so the cut passes clean through both faces
local CUT_THROUGH = 2

-- end A's sign along the recipes' x (SkyCarNames.thrusterEnd: A is the +x end)
local A = SkyCarNames.thrusterEnd(1)
-- L's side and R's across the car (the recipes' z: Root's X)
local L, R = -1, 1

local SkyCarAdditions = {}
SkyCarAdditions.Op = Op
SkyCarAdditions.Shape = Shape

-- a point at end ends: x by the end's sign
local function at(ends: number, x: number, y: number, z: number): Triple
	return { ends * x, y, z }
end

-- a turn at end ends: end B's a half turn more about the car's up
local function turn(ends: number, rot: Triple): Triple
	return if ends == A then { rot[1], rot[2], rot[3] } else { rot[1], rot[2] + HALF_TURN, rot[3] }
end

local function prim(shape: string, op: string, size: Triple, pos: Triple, rot: Triple): Prim
	return { shape = shape, op = op, size = size, pos = pos, rot = rot }
end

local function part(name: string, group: string, f: Finish, shape: string, size: Triple, pos: Triple, rot: Triple): Part
	return {
		name = name,
		group = group,
		shape = shape,
		size = size,
		pos = pos,
		rot = rot,
		palette = f.palette,
		material = f.material,
	}
end

local function union(name: string, group: string, f: Finish, prims: { Prim }): Union
	return { name = name, group = group, palette = f.palette, material = f.material, prims = prims }
end

-- the recipes' primitive of union `name` with op and shape at end ends (its x on the end's side), as a cutter: its
-- shape, size, place and turn, negated; an error if none
local function cutter(unions: { Cutter }, name: string, op: string, shape: string, ends: number): Prim
	for _, u in unions do
		if u.name == name then
			for _, p in u.prims do
				if p.op == op and p.shape == shape and math.sign(p.pos[1]) == ends then
					return prim(p.shape, Op.Negate, p.size, p.pos, p.rot)
				end
			end
		end
	end
	error(MODULE .. "the recipes have no " .. op .. " " .. shape .. " in " .. name .. " at the end " .. ends)
end

-- a point d along the plate's face normal from p (end A's frame): the normal is the recipes' +x reclined Tilt toward +y
local function along(p: Triple, d: number): Triple
	local t = math.rad(PLATE.Tilt)
	return { p[1] + d * math.cos(t), p[2] + d * math.sin(t), p[3] }
end

-- a cylinder along the car (its axis the recipes' x): its size from length and diameter
local function rod(length: number, dia: number): Triple
	return { length, dia, dia }
end

-- the plate at Cruise[i]'s end
local function plate(i: number, unions: { Cutter }, out: Additions)
	local names, ends = P.Plates[i], SkyCarNames.thrusterEnd(i)
	local rot = turn(ends, { 0, 0, PLATE.Tilt })
	local bezel = PLATE.Bezel
	local back = bezel.size[1] / 2
	local face = along(bezel.pos, back)
	local plinth = along(bezel.pos, -(back + PLATE.Plinth[1] / 2))
	local function here(p: Triple): Triple
		return at(ends, p[1], p[2], p[3])
	end
	table.insert(out.parts, part(names.Bezel, GROUP.Plate, FINISH.Brass, Shape.Block, bezel.size, here(bezel.pos), rot))
	table.insert(out.parts, part(names.Face, GROUP.Plate, FINISH.Lacquer, Shape.Block, PLATE.Face, here(face), rot))
	table.insert(
		out.unions,
		union(names.Plinth, GROUP.Plate, FINISH.Lacquer, {
			prim(Shape.Block, Op.Add, PLATE.Plinth, here(plinth), rot),
			cutter(unions, P.Body.Spine, Op.Add, Shape.Ball, ends),
			prim(Shape.Block, Op.Negate, PLATE.Floor.size, PLATE.Floor.pos, NO_TURN),
		})
	)
end

-- a ring along its axis: a cylinder less its hole, both turned rot at pos
local function ring(length: number, dia: number, hole: number, pos: Triple, rot: Triple): { Prim }
	return {
		prim(Shape.Cylinder, Op.Add, rod(length, dia), pos, rot),
		prim(Shape.Cylinder, Op.Negate, rod(CUT_THROUGH * length, hole), pos, rot),
	}
end

-- the lamp named names, at end ends on side `side`
local function lamp(names: SkyCarNames.LampNames, side: number, unions: { Cutter }, out: Additions)
	local ends = names.End
	local rot = turn(ends, NO_TURN)
	local function station(x: number): Triple
		return at(ends, x, LAMP.Y, side * LAMP.Across)
	end
	local h, b = LAMP.Housing, LAMP.Bezel
	table.insert(
		out.unions,
		union(names.Housing, GROUP.Lamp, FINISH.Lacquer, {
			prim(Shape.Cylinder, Op.Add, rod(h.length, h.dia), station(h.x), rot),
			cutter(unions, P.Body.Shell, Op.ToolAdd, Shape.Ball, ends),
		})
	)
	table.insert(
		out.unions,
		union(names.Bezel, GROUP.Lamp, FINISH.Brass, ring(b.length, b.dia, b.hole, station(b.x), rot))
	)
	local discs: { { name: string, d: Disc, f: Finish } } = {
		{ name = names.Tail, d = LAMP.Tail, f = FINISH.Tail },
		{ name = names.Head, d = LAMP.Head, f = FINISH.Head },
	}
	for _, disc in discs do
		local d = disc.d
		table.insert(
			out.parts,
			part(disc.name, GROUP.Lamp, disc.f, Shape.Cylinder, rod(d.length, d.dia), station(d.x), rot)
		)
	end
end

local function landing(out: Additions)
	local names = P.Landing
	local function centre(y: number): Triple
		return { 0, y, 0 }
	end
	local h, b, l = LANDING.Housing, LANDING.Bezel, LANDING.Lens
	local rot = LANDING.Turn
	table.insert(
		out.parts,
		part(names.Housing, GROUP.Landing, FINISH.Lacquer, Shape.Cylinder, rod(h.length, h.dia), centre(h.y), rot)
	)
	table.insert(
		out.unions,
		union(names.Bezel, GROUP.Landing, FINISH.Brass, ring(b.length, b.dia, b.hole, centre(b.y), rot))
	)
	table.insert(
		out.parts,
		part(names.Lens, GROUP.Landing, FINISH.Lens, Shape.Cylinder, rod(l.length, l.dia), centre(l.y), rot)
	)
end

function SkyCarAdditions.entries(recipeUnions: { Cutter }): Additions
	local out: Additions = { unions = {}, parts = {} }
	for i in P.Plates do
		plate(i, recipeUnions, out)
	end
	for _, names in P.Lamps do
		local side = if string.sub(names.name, -1) == "L" then L else R
		lamp(names, side, recipeUnions, out)
	end
	landing(out)
	return out
end

return table.freeze(SkyCarAdditions)
