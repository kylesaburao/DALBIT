--!strict
-- A shop's frame and its boxes (Shops and its siblings): the types of a shop's build context, the compass and the
-- directions "+a", "-a", "+d", "-d" per frontage, the frame on plan rect r (a along the street face, d inward, z above
-- the street), the four wall frames (u along a wall, v out from its inside face) and the boxes and cylinders built in
-- them (Kit.box, Kit.cylinder).
--
-- Contract:
--   Frames.frame(r, front) -> pt       the frame's point function: (a, d) -> plan (x, y)
--   Frames.compass(c, dir)             the compass side a direction names for c.front
--   Frames.face(c, dir)                the Enum.NormalId of an unturned part's face looking that way
--   Frames.yaw(c, dir)                 Fitout.FACING of that side
--   Frames.heading(c, dir)             the plan yaw (Props' heading: 0 along plan x) of that side
--   Frames.OPPOSITE                    each direction's opposite
--   Frames.box(c, name, a0, d0, z0, a1, d1, z1, f, opts)   a box in the frame, z above the street
--   Frames.walls(I)                    the four wall frames { back, front, left, right } of an interior volume
--   Frames.wbox, wxy, wrect, wcyl      a box, a point, a plan rect and a cylinder in a wall's (u, v) frame
--   exported types: Spec, Finish, Opts, Rect, Frame, Inner, Wall, Placement, Ctx, PackBuilder, Filler
-- ModuleScript at ServerStorage.DalbitContext.ShopsFrame. Mirror of studio/context/ShopsFrame.luau in the project folder.

local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit) :: DalbitBuild.Kit
local Fitout = require(DalbitBuild.Build.Fitout) :: DalbitBuild.Fitout
local Values = require(script.Parent.ShopsValues)

local G, FT = Values.G, Values.FT

-- A shop's own tables (Q.kinds[kind], its fittings and levels) differ by kind, so a Spec is read by name.
export type Spec = { [string]: any }
export type Finish = { [string]: any }
export type Opts = { [string]: any }
export type Rect = { number }
export type Frame = (number, number) -> (number, number)
-- the interior volume Shophouse.shop gives Shops.build (Shops.build's header)
export type Inner = {
	a0: number,
	a1: number,
	d0: number,
	d1: number,
	z0: number,
	z1: number,
	door: { number },
	zd: number,
}
-- a wall frame: u along it between u0 and u1, v out from its inside face into the room
export type Wall = { u0: number, u1: number, room: string, along: string, pt: Frame }
-- what box and the direction helpers need of a context: the model, the frame and the frontage
export type Placement = { m: Instance, pt: Frame, front: string }
export type Ctx = {
	m: Instance,
	pt: Frame,
	front: string,
	I: Inner,
	S: Spec,
	zf: number,
	zc: number,
	rng: Random,
	stool: { seat: Finish, post: Finish },
	counter: Spec,
	walls: { [string]: Wall },
}
export type PackBuilder = (string, number, number, number, number, number, number, Finish) -> ()
export type Filler = (Ctx, Wall, number, number, number, number, number, number) -> ()

-- ---------------------------------------------------------------- frame
-- A shop's frame on plan rect r (Shophouse's): a along its street face (left to right seen from the street), d inward
-- from the face, z above the street. Directions "+a", "-a", "+d", "-d" name a compass side per frontage; FACE gives
-- an unturned part's face looking that way.
local COMPASS = {
	S = { ["+a"] = "E", ["-a"] = "W", ["+d"] = "N", ["-d"] = "S" },
	N = { ["+a"] = "W", ["-a"] = "E", ["+d"] = "S", ["-d"] = "N" },
	W = { ["+a"] = "S", ["-a"] = "N", ["+d"] = "E", ["-d"] = "W" },
	E = { ["+a"] = "N", ["-a"] = "S", ["+d"] = "W", ["-d"] = "E" },
}
local FACE = { N = Enum.NormalId.Front, S = Enum.NormalId.Back, E = Enum.NormalId.Right, W = Enum.NormalId.Left }
local OPPOSITE = { ["+a"] = "-a", ["-a"] = "+a", ["+d"] = "-d", ["-d"] = "+d" }

local function frame(r: Rect, front: string)
	local x0, y0, x1, y1 = r[1], r[2], r[3], r[4]
	if front == "S" then
		return function(a, d)
			return x0 + a, y0 + d
		end
	elseif front == "N" then
		return function(a, d)
			return x1 - a, y1 - d
		end
	elseif front == "W" then
		return function(a, d)
			return x0 + d, y1 - a
		end
	end
	return function(a, d)
		return x1 - d, y0 + a
	end
end

local function compass(c: Placement, dir: string)
	return COMPASS[c.front][dir]
end
local function face(c: Placement, dir: string)
	return FACE[compass(c, dir)]
end
local function yaw(c: Placement, dir: string)
	return Fitout.FACING[compass(c, dir)]
end
-- the plan yaw (Props' heading: 0 along plan x) of a direction
local HEADING = { E = 0, N = 90, W = 180, S = -90 }
local function heading(c: Placement, dir: string)
	return HEADING[compass(c, dir)]
end

-- a box in the shop's frame from (a0, d0, z0) to (a1, d1, z1)
local function box(
	c: Placement,
	name: string,
	a0: number,
	d0: number,
	z0: number,
	a1: number,
	d1: number,
	z1: number,
	f: Finish,
	opts: Opts?
)
	local xa, ya = c.pt(a0, d0)
	local xb, yb = c.pt(a1, d1)
	return Kit.box(
		c.m,
		name,
		math.min(xa, xb),
		math.min(ya, yb),
		G + math.min(z0, z1),
		math.max(xa, xb),
		math.max(ya, yb),
		G + math.max(z0, z1),
		f,
		opts
	)
end

-- The four wall frames: u along the wall, v out from its inside face (a lining's face; the glass's inside for the
-- front) into the room. room: the direction into the room; along: the direction of +u.
local function walls(I: Inner)
	local aL, aR, dB = I.a0 + FT, I.a1 - FT, I.d1 - FT
	return {
		back = {
			u0 = aL,
			u1 = aR,
			room = "-d",
			along = "+a",
			pt = function(u, v)
				return u, dB - v
			end,
		},
		front = {
			u0 = aL,
			u1 = aR,
			room = "+d",
			along = "+a",
			pt = function(u, v)
				return u, I.d0 + v
			end,
		},
		left = {
			u0 = I.d0,
			u1 = dB,
			room = "+a",
			along = "+d",
			pt = function(u, v)
				return aL + v, u
			end,
		},
		right = {
			u0 = I.d0,
			u1 = dB,
			room = "-a",
			along = "+d",
			pt = function(u, v)
				return aR - v, u
			end,
		},
	}
end

local function wbox(
	c: Ctx,
	w: Wall,
	name: string,
	u0: number,
	v0: number,
	z0: number,
	u1: number,
	v1: number,
	z1: number,
	f: Finish,
	opts: Opts?
)
	local a0, d0 = w.pt(u0, v0)
	local a1, d1 = w.pt(u1, v1)
	return box(c, name, a0, d0, z0, a1, d1, z1, f, opts)
end
local function wxy(c: Ctx, w: Wall, u: number, v: number)
	return c.pt(w.pt(u, v))
end
local function wrect(c: Ctx, w: Wall, u0: number, v0: number, u1: number, v1: number)
	local xa, ya = wxy(c, w, u0, v0)
	local xb, yb = wxy(c, w, u1, v1)
	return { math.min(xa, xb), math.min(ya, yb), math.max(xa, xb), math.max(ya, yb) }
end
local function wcyl(
	c: Ctx,
	w: Wall,
	name: string,
	u: number,
	v: number,
	z0: number,
	z1: number,
	r: number,
	f: Finish,
	opts: Opts?
)
	local x, y = wxy(c, w, u, v)
	return Kit.cylinder(c.m, name, x, y, G + z0, G + z1, r, f, opts)
end

return table.freeze({
	frame = frame,
	compass = compass,
	face = face,
	yaw = yaw,
	heading = heading,
	box = box,
	walls = walls,
	wbox = wbox,
	wxy = wxy,
	wrect = wrect,
	wcyl = wcyl,
	OPPOSITE = OPPOSITE,
})
