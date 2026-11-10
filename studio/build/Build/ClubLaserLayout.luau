--!strict
-- ECLIPSE's laser-engine units and their mounts as plain data (brief 55 items 5, 10, 11, 12 and 14; brief 51 items 45,
-- 77 and 81): the pieces Build/ClubLasers makes into parts. Pure: no Roblox API; every size comes in (Dims, from
-- Kit.Detail), every position in plan studs (x east, y north, z up) and every yaw in plan degrees counter-clockwise from
-- +x. A piece is a Box (centre, sizes along its yaw, across it and up) or a Post (a vertical cylinder: centre, its
-- diameter as sa and sb, its length as sz), with the finish role the glue gives it.
-- Two units, each a Unit record (below) the mounts take:
--   - the yoke unit (the stacks', today's lasers): Club.laser's seven parts, a Base plate (the yoke's thickness), two
--     YokeArms either side of the Emitter, two cooling Fins on the emitter's far side and the Lens on its front;
--   - the bar unit (the booth's and the walls', brief 51 item 48; Kit.Detail's bar unit gives the rule): a Base plate,
--     a Stem (HANG_BOLT_L long) from its centre to a level Housing across the aim, and the row of LASER_UNIT_LENSES
--     lenses on the housing's front face at its mid-height, LASER_UNIT_PITCH apart: the centre one the Lens, its
--     row-mates LensRow pieces of the same glass.
-- Standing, a unit's base lies on the mount face and its body above it; hung, the base lies under the mount face and the
-- body below it.
--   ClubLaserLayout.Names, .Shape, .Role                 -- the pieces' names (the lens's BuildNames.Rig.Lens), shapes
--                                                           and finish roles
--   ClubLaserLayout.dimsOf(detail) -> Dims             -- the sizes from Kit.Detail (its keys below, beside each field)
--   ClubLaserLayout.yoke(d) -> Unit                      -- the yoke unit
--   ClubLaserLayout.barUnit(d) -> Unit                   -- the bar unit
--   ClubLaserLayout.lensAhead(d) -> number               -- the yoke unit's lens centre ahead of its centre
--   ClubLaserLayout.lensRise(d) -> number                -- its lens centre over (standing) or under (hung) the mount face
--   ClubLaserLayout.unit(d, x, y, z, yaw, hung) -> ({Piece}, Point)
--     the yoke unit whose mount face is centred on (x, y, z), aimed along yaw, and its lens's centre
--   ClubLaserLayout.centreOf(u, lens, yaw) -> (number, number)
--     the plan point of unit u's centre whose lens's centre is lens
--   ClubLaserLayout.onTop(d, x, y, z, yaw) -> ({Piece}, Point)
--     a yoke unit standing on a top at z, its centre over (x, y): today's place on a speaker stack
--   ClubLaserLayout.bracket(d, u, lens, yaw, standoff) -> {Piece}
--     a standing unit u whose lens's centre is lens, on a stand-off bracket from the wall face `standoff` behind the lens
--     (brief 51 item 77): two flat arms (the clamp bar's thickness, the yoke's width) under the unit's base (Unit's arm
--     fields), from the wall face to their front ends. Errors when the unit's back would reach the wall
--   ClubLaserLayout.pendant(d, u, lens, yaw, zCeil) -> {Piece}
--     a hung unit u whose lens's centre is lens, on a pendant from the ceiling at zCeil matching the halo's hangers
--     (brief 55 item 10): a CableGrip on the base, a fine Cable up to a CeilingCup. Errors when the cable has no length
--   ClubLaserLayout.bar(d, u, lenses, yaw, from, to, zTop) -> (Piece, {{Piece}})
--     a slim bar (brief 55 item 11) from plan point from to plan point to, its top at zTop, and in lenses' order the hung
--     units u whose lenses' centres are lenses, all aimed along yaw, each on a HangBolt from its base up to the bar.
--     Errors when a unit's centre is off the bar's line or its bolt has no length
-- Allocation: each call builds its pieces. State: none. ModuleScript at
-- ServerStorage.DalbitBuild.Build.ClubLaserLayout. Mirror of studio/build/Build/ClubLaserLayout.luau. Test:
-- studio/build/tests/club_lasers.luau.
local BuildNames = require("../BuildNames")

export type Dims = {
	-- the emitter: length along its aim, width, height (LASER_L, LASER_W, LASER_H) and the yoke's plate (HEAD_YOKE_T)
	length: number,
	width: number,
	height: number,
	yoke: number,
	-- the fins (HEAD_FIN_H, HEAD_FIN_T), the lens's depth (CLUB_LINE) and its aperture's side (LASER_LENS)
	finH: number,
	finT: number,
	line: number,
	lens: number,
	-- a bracket arm's flat bar (CLAMP_T); the booth bar's section (LASER_BAR_W, LASER_BAR_H)
	armT: number,
	barW: number,
	barH: number,
	-- the bar unit: its housing's length, height and depth (LASER_UNIT_L, LASER_UNIT_H, LASER_UNIT_D), its lenses' count
	-- and pitch (LASER_UNIT_LENSES, LASER_UNIT_PITCH) and its stem's section (LASER_STAND; its length is boltL)
	unitL: number,
	unitH: number,
	unitD: number,
	lenses: number,
	pitch: number,
	stem: number,
	-- the hang bolt and the halo's hanger: bolt length and radius (HANG_BOLT_L, HANG_BOLT_R), the cable's radius
	-- (RIG_CABLE_R), the ceiling cup's radius and height (HALO_CUP_R, HALO_CUP_H)
	boltL: number,
	boltR: number,
	cableR: number,
	cupR: number,
	cupH: number,
}
-- the Kit.Detail keys dimsOf reads
export type Detail = {
	LASER_L: number,
	LASER_W: number,
	LASER_H: number,
	HEAD_YOKE_T: number,
	HEAD_FIN_H: number,
	HEAD_FIN_T: number,
	CLUB_LINE: number,
	LASER_LENS: number,
	CLAMP_T: number,
	LASER_BAR_W: number,
	LASER_BAR_H: number,
	LASER_UNIT_L: number,
	LASER_UNIT_H: number,
	LASER_UNIT_D: number,
	LASER_UNIT_LENSES: number,
	LASER_UNIT_PITCH: number,
	LASER_STAND: number,
	HANG_BOLT_L: number,
	HANG_BOLT_R: number,
	RIG_CABLE_R: number,
	HALO_CUP_R: number,
	HALO_CUP_H: number,
}
export type Point = { x: number, y: number, z: number }
export type Piece = {
	name: string,
	shape: string,
	role: string,
	x: number,
	y: number,
	z: number,
	sa: number,
	sb: number,
	sz: number,
	yaw: number,
}
-- a unit as its mounts see it: its lens's centre ahead of the unit's centre and over (standing) or under (hung) its
-- mount face; its back behind its centre; the bracket arms' front ends ahead of its centre and their offset either side
-- of its axis; and its pieces, its mount face centred on (x, y, z), aimed along yaw, with its lens's centre
export type Unit = {
	ahead: number,
	rise: number,
	back: number,
	armFront: number,
	armSide: number,
	pieces: (x: number, y: number, z: number, yaw: number, hung: boolean) -> ({ Piece }, Point),
}

local ClubLaserLayout = {}

ClubLaserLayout.Names = table.freeze({
	Base = "Base",
	YokeArm = "YokeArm",
	Fin = "Fin",
	Emitter = "Emitter",
	Housing = "Housing",
	Stem = "Stem",
	Lens = BuildNames.Rig.Lens,
	LensRow = "LensRow",
	BracketArm = "BracketArm",
	CableGrip = "CableGrip",
	Cable = "Cable",
	CeilingCup = "CeilingCup",
	LaserBar = "LaserBar",
	HangBolt = "HangBolt",
})
ClubLaserLayout.Shape = table.freeze({ Box = "Box", Post = "Post" })
-- Housing: the black body and mounts; Metal: the fins; Lens: the lens (decor); Cable: the fine cable (decor); Cup: the
-- ceiling cup; Grip: the cable's grip (the halo's)
ClubLaserLayout.Role = table.freeze({
	Housing = "Housing",
	Metal = "Metal",
	Lens = "Lens",
	Cable = "Cable",
	Cup = "Cup",
	Grip = "Grip",
})

local N, SHAPE, ROLE = ClubLaserLayout.Names, ClubLaserLayout.Shape, ClubLaserLayout.Role
-- studs: float tolerance for a unit's centre on the bar's line
local ON_LINE = 1e-6

-- the plan point (a, b, z) of the frame at (x, y, z) turned to yaw (a along the yaw, b to its left)
local function local3(x: number, y: number, z: number, yaw: number, a: number, b: number, dz: number): Point
	local t = math.rad(yaw)
	local c, s = math.cos(t), math.sin(t)
	return { x = x + a * c - b * s, y = y + a * s + b * c, z = z + dz }
end

local function box(name: string, role: string, p: Point, sa: number, sb: number, sz: number, yaw: number): Piece
	return {
		name = name,
		shape = SHAPE.Box,
		role = role,
		x = p.x,
		y = p.y,
		z = p.z,
		sa = sa,
		sb = sb,
		sz = sz,
		yaw = yaw,
	}
end

-- a vertical post of radius r at plan (x, y) from z0 to z1
local function post(name: string, role: string, x: number, y: number, z0: number, z1: number, r: number): Piece
	return {
		name = name,
		shape = SHAPE.Post,
		role = role,
		x = x,
		y = y,
		z = (z0 + z1) / 2,
		sa = 2 * r,
		sb = 2 * r,
		sz = z1 - z0,
		yaw = 0,
	}
end

function ClubLaserLayout.dimsOf(detail: Detail): Dims
	return {
		length = detail.LASER_L,
		width = detail.LASER_W,
		height = detail.LASER_H,
		yoke = detail.HEAD_YOKE_T,
		finH = detail.HEAD_FIN_H,
		finT = detail.HEAD_FIN_T,
		line = detail.CLUB_LINE,
		lens = detail.LASER_LENS,
		armT = detail.CLAMP_T,
		barW = detail.LASER_BAR_W,
		barH = detail.LASER_BAR_H,
		unitL = detail.LASER_UNIT_L,
		unitH = detail.LASER_UNIT_H,
		unitD = detail.LASER_UNIT_D,
		lenses = detail.LASER_UNIT_LENSES,
		pitch = detail.LASER_UNIT_PITCH,
		stem = detail.LASER_STAND,
		boltL = detail.HANG_BOLT_L,
		boltR = detail.HANG_BOLT_R,
		cableR = detail.RIG_CABLE_R,
		cupR = detail.HALO_CUP_R,
		cupH = detail.HALO_CUP_H,
	}
end

function ClubLaserLayout.lensAhead(d: Dims): number
	return d.length / 2 + d.line / 2
end

function ClubLaserLayout.lensRise(d: Dims): number
	return d.yoke + d.height / 2
end

function ClubLaserLayout.unit(d: Dims, x: number, y: number, z: number, yaw: number, hung: boolean): ({ Piece }, Point)
	local s = if hung then -1 else 1
	local l, w, h, t = d.length, d.width, d.height, d.yoke
	local zc = ClubLaserLayout.lensRise(d)
	local function at(a: number, b: number, dz: number): Point
		return local3(x, y, z, yaw, a, b, s * dz)
	end
	local pieces = { box(N.Base, ROLE.Housing, at(0, 0, t / 2), l, w + 2 * t, t, yaw) }
	for _, side in { -1, 1 } do
		table.insert(pieces, box(N.YokeArm, ROLE.Housing, at(0, side * (w / 2 + t / 2), zc), l / 2, t, h, yaw))
		table.insert(pieces, box(N.Fin, ROLE.Metal, at(0, side * w / 4, t + h + d.finH / 2), l, d.finT, d.finH, yaw))
	end
	table.insert(pieces, box(N.Emitter, ROLE.Housing, at(0, 0, zc), l, w, h, yaw))
	local lens = at(ClubLaserLayout.lensAhead(d), 0, zc)
	table.insert(pieces, box(N.Lens, ROLE.Lens, lens, d.line, d.lens, d.lens, yaw))
	return pieces, lens
end

function ClubLaserLayout.yoke(d: Dims): Unit
	local t = d.yoke
	return {
		ahead = ClubLaserLayout.lensAhead(d),
		rise = ClubLaserLayout.lensRise(d),
		back = d.length / 2,
		-- under the yoke arms, to their front ends
		armFront = d.length / 4,
		armSide = d.width / 2 + t / 2,
		pieces = function(x: number, y: number, z: number, yaw: number, hung: boolean): ({ Piece }, Point)
			return ClubLaserLayout.unit(d, x, y, z, yaw, hung)
		end,
	}
end

-- the bar unit's plate: the stem's section and a plate's thickness either side (the yoke base's rule)
local function barPlate(d: Dims): number
	return d.stem + 2 * d.yoke
end

-- the bar unit's pieces (the header), its mount face centred on (x, y, z)
local function barPieces(d: Dims, x: number, y: number, z: number, yaw: number, hung: boolean): ({ Piece }, Point)
	local s = if hung then -1 else 1
	local h, t, stem, plate = d.unitH, d.yoke, d.boltL, barPlate(d)
	local zc = t + stem + h / 2
	local function at(a: number, b: number, dz: number): Point
		return local3(x, y, z, yaw, a, b, s * dz)
	end
	local pieces = {
		box(N.Base, ROLE.Housing, at(0, 0, t / 2), plate, plate, t, yaw),
		box(N.Stem, ROLE.Housing, at(0, 0, t + stem / 2), d.stem, d.stem, stem, yaw),
		box(N.Housing, ROLE.Housing, at(0, 0, zc), d.unitD, d.unitL, h, yaw),
	}
	local ahead = d.unitD / 2 + d.line / 2
	local lens = at(ahead, 0, zc)
	local n = d.lenses
	for k = 1, n do
		local name = if 2 * k == n + 1 then N.Lens else N.LensRow
		local p = at(ahead, (k - (n + 1) / 2) * d.pitch, zc)
		table.insert(pieces, box(name, ROLE.Lens, p, d.line, d.lens, d.lens, yaw))
	end
	return pieces, lens
end

function ClubLaserLayout.barUnit(d: Dims): Unit
	assert(d.lenses % 2 == 1, "ClubLaserLayout.barUnit: an even row of lenses has no centre Lens")
	local plate = barPlate(d)
	return {
		ahead = d.unitD / 2 + d.line / 2,
		rise = d.yoke + d.boltL + d.unitH / 2,
		-- the housing's back face
		back = d.unitD / 2,
		-- under the plate's sides, to its front edge
		armFront = plate / 2,
		armSide = plate / 2 - d.yoke / 2,
		pieces = function(x: number, y: number, z: number, yaw: number, hung: boolean): ({ Piece }, Point)
			return barPieces(d, x, y, z, yaw, hung)
		end,
	}
end

function ClubLaserLayout.centreOf(u: Unit, lens: Point, yaw: number): (number, number)
	local p = local3(lens.x, lens.y, lens.z, yaw, -u.ahead, 0, 0)
	return p.x, p.y
end

-- the unit (standing or hung) whose lens's centre is lens, and its mount face's height
local function fromLens(u: Unit, lens: Point, yaw: number, hung: boolean): ({ Piece }, number)
	local x, y = ClubLaserLayout.centreOf(u, lens, yaw)
	local z = lens.z + (if hung then 1 else -1) * u.rise
	local pieces = u.pieces(x, y, z, yaw, hung)
	return pieces, z
end

function ClubLaserLayout.onTop(d: Dims, x: number, y: number, z: number, yaw: number): ({ Piece }, Point)
	return ClubLaserLayout.unit(d, x, y, z, yaw, false)
end

function ClubLaserLayout.bracket(d: Dims, u: Unit, lens: Point, yaw: number, standoff: number): { Piece }
	local pieces, z = fromLens(u, lens, yaw, false)
	local x, y = ClubLaserLayout.centreOf(u, lens, yaw)
	-- along the unit from its centre: the wall face, and the arms' front ends
	local wall, front = u.ahead - standoff, u.armFront
	assert(wall < -u.back, "ClubLaserLayout.bracket: the unit's back reaches the wall (the stand-off is short)")
	for _, side in { -1, 1 } do
		local p = local3(x, y, z, yaw, (wall + front) / 2, side * u.armSide, -d.armT / 2)
		table.insert(pieces, box(N.BracketArm, ROLE.Housing, p, front - wall, d.yoke, d.armT, yaw))
	end
	return pieces
end

function ClubLaserLayout.pendant(d: Dims, u: Unit, lens: Point, yaw: number, zCeil: number): { Piece }
	local pieces, z = fromLens(u, lens, yaw, true)
	local x, y = ClubLaserLayout.centreOf(u, lens, yaw)
	local zGrip, zCup = z + d.boltL, zCeil - d.cupH
	assert(zCup > zGrip, "ClubLaserLayout.pendant: the unit hangs at the ceiling (no cable)")
	table.insert(pieces, post(N.CableGrip, ROLE.Grip, x, y, z, zGrip, d.boltR))
	table.insert(pieces, post(N.Cable, ROLE.Cable, x, y, zGrip, zCup, d.cableR))
	table.insert(pieces, post(N.CeilingCup, ROLE.Cup, x, y, zCup, zCeil, d.cupR))
	return pieces
end

function ClubLaserLayout.bar(
	d: Dims,
	u: Unit,
	lenses: { Point },
	yaw: number,
	from: { number },
	to: { number },
	zTop: number
): (Piece, { { Piece } })
	local dx, dy = to[1] - from[1], to[2] - from[2]
	local run = math.sqrt(dx * dx + dy * dy)
	local zBar = zTop - d.barH
	local centre = { x = (from[1] + to[1]) / 2, y = (from[2] + to[2]) / 2, z = zTop - d.barH / 2 }
	local bar = box(N.LaserBar, ROLE.Housing, centre, run, d.barW, d.barH, math.deg(math.atan2(dy, dx)))
	local units: { { Piece } } = {}
	for _, lens in lenses do
		local pieces, z = fromLens(u, lens, yaw, true)
		local x, y = ClubLaserLayout.centreOf(u, lens, yaw)
		local off = math.abs((x - from[1]) * dy - (y - from[2]) * dx) / run
		assert(off <= ON_LINE, "ClubLaserLayout.bar: a laser's centre is off the bar's line")
		assert(zBar > z, "ClubLaserLayout.bar: a laser hangs into the bar (no bolt)")
		table.insert(pieces, post(N.HangBolt, ROLE.Housing, x, y, z, zBar, d.boltR))
		table.insert(units, pieces)
	end
	return bar, units
end

return table.freeze(ClubLaserLayout)
