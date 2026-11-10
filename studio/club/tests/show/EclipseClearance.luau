--!strict
-- ECLIPSE's clearance obstacles (brief 51 items 46, 63 and 69) as LaserClearance's Venue, in Plan's frame, from Plan
-- and Kit.Detail passed in: no position is copied here. Pure Luau, no Roblox API; offline, beside the tests, as its
-- stadium twin (StadiumClearance) is.
--   EclipseClearance.venue(plan, detail, rig) -> Venue
--     plan is Plan, detail Kit.Detail, rig Kit.ShowVenues.eclipse.Rig (its Clearance.OverFloor and Under, studs over
--     the club's floor, Plan.Z_LOWER). The venue holds:
--     - the room: the club's box as Build lays it (the west wall's face, the south partition's face, and the glass
--       lines less the mullions' half depth, PLATE - GLASS_IN - MULLION_D / 2), from the pit's floor to Z_LOWER_CEIL;
--     - the halo's two bands (Plan.HALO_OUTER and HALO_INNER, HALO_W wide about each oval, HALO_Z to HALO_TOP; each
--       band between the ovals HALO_W / 2 inside and outside its own);
--     - the corona (Plan.CORONA, GLOW_W wide, DIFFUSER_T under the ceiling);
--     - the halo's fixtures at their angles round its ovals, as Build hangs them (the outer oval carries
--       HALO_OUTER_HEADS, Kit.Detail.HALO_FLOODS, HALO_OUTER_STROBES and WASH_PARS, the inner HALO_INNER_HEADS and
--       HALO_INNER_STROBES), each an upright cylinder round its widest reach at any pan and tilt, from the rig's lowest
--       point (CLUB_RIG_MIN_Z) to the halo's underside; and its cables (HALO_*_CABLES) from the halo to the ceiling;
--     - the four line arrays (Plan.CLUB_ARRAYS), each an upright cylinder round its cabinets' widest reach as they turn
--       down, from CLUB_RIG_MIN_Z to the ceiling (its cables);
--     - the mega-columns inside the room (Plan.COLS, radius COL_R), floor to ceiling;
--     - crowd: the room's footprint from the pit's floor to Clearance.OverFloor over the club's floor (the pit, lower,
--       only gains margin under it), its top open (LaserClearance.under: a beam at exactly the clearance is clear);
--     - band: the room's footprint from Clearance.Under over the club's floor to the ceiling (a rig without Under
--       errors, naming this module).
--     Not included: the DJ booth, the speaker stacks and the LED wall (behind the booth's lenses), the banquettes and
--     the haze machines (low, under the crowd's clearance), and the VIP ledge's own raised clearance (VIP_RISE; its
--     rect is no one plan value).
-- Allocation: each call builds the venue. State: none. Test: studio/club/tests/show/laser_clearance.luau.
local LaserClearance = require("../../client/LaserClearance")
local RigTypes = require("../../client/RigTypes")

type Shape = LaserClearance.Shape
type Obstacle = LaserClearance.Obstacle
type Tuple = { number }

-- the Plan and Kit.Detail values ECLIPSE reads
export type ClubPlan = {
	Z_LOWER: number,
	Z_LOWER_CEIL: number,
	PIT_DEPTH: number,
	INT_X: number,
	INT_WALL: number,
	PARTITION_Y: number,
	PARTITION_T: number,
	PLATE: number,
	GLASS_IN: number,
	CLUB_RIG_MIN_Z: number,
	HALO_OUTER: Tuple,
	HALO_INNER: Tuple,
	HALO_OUTER_HEADS: Tuple,
	HALO_INNER_HEADS: Tuple,
	HALO_OUTER_STROBES: Tuple,
	HALO_INNER_STROBES: Tuple,
	HALO_OUTER_CABLES: Tuple,
	HALO_INNER_CABLES: Tuple,
	WASH_PARS: Tuple,
	CORONA: Tuple,
	CLUB_ARRAYS: { Tuple },
	COLS: { Tuple },
	COL_R: number,
}
export type ClubDetail = {
	HALO_Z: number,
	HALO_TOP: number,
	HALO_W: number,
	GLOW_W: number,
	DIFFUSER_T: number,
	MULLION_D: number,
	HEAD_BASE_L: number,
	HEAD_BASE_W: number,
	HEAD_SWING: number,
	HALO_FLOODS: Tuple,
	STROBE_L: number,
	STROBE_W: number,
	STROBE_CAP: number,
	PAR_R: number,
	HEAD_BEZEL: number,
	RIG_CABLE_R: number,
	ARRAY_CABS: number,
	ARRAY_CAB_W: number,
	ARRAY_CAB_D: number,
	ARRAY_CAB_H: number,
	ARRAY_TILT: number,
	ARRAY_SPLAY: number,
	ARRAY_PLATE_T: number,
	GRILLE_T: number,
}

local KIND = LaserClearance.Kind
local HALO, TUPLE = RigTypes.HALO, RigTypes.TUPLE
local post = LaserClearance.post

local EclipseClearance = {}

-- each piece's id, by the Plan or Kit.Detail name it comes from (a fixture's adds its angle, an array's or column's its
-- place in its list), and the crowd's zone and the band
EclipseClearance.Id = table.freeze({
	Room = "Plan.CLUB",
	HaloOuter = "Plan.HALO_OUTER",
	HaloInner = "Plan.HALO_INNER",
	Corona = "Plan.CORONA",
	HeadsOuter = "Plan.HALO_OUTER_HEADS",
	HeadsInner = "Plan.HALO_INNER_HEADS",
	Floods = "Detail.HALO_FLOODS",
	StrobesOuter = "Plan.HALO_OUTER_STROBES",
	StrobesInner = "Plan.HALO_INNER_STROBES",
	Pars = "Plan.WASH_PARS",
	CablesOuter = "Plan.HALO_OUTER_CABLES",
	CablesInner = "Plan.HALO_INNER_CABLES",
	Arrays = "Plan.CLUB_ARRAYS",
	Columns = "Plan.COLS",
	Crowd = "Crowd",
	Band = "RigBand",
})
local ID = EclipseClearance.Id

-- the point of oval o at parametric angle deg (Build's Club.oval)
local function ovalAt(o: Tuple, deg: number): (number, number)
	local th = math.rad(deg)
	return o[HALO.X] + o[HALO.RX] * math.cos(th), o[HALO.Y] + o[HALO.RY] * math.sin(th)
end

-- a band of width w about oval o, z0 to z1
local function ovalBand(o: Tuple, w: number, z0: number, z1: number): Shape
	local rx, ry = o[HALO.RX], o[HALO.RY]
	return LaserClearance.slab(o[HALO.X], o[HALO.Y], rx - w / 2, ry - w / 2, rx + w / 2, ry + w / 2, z0, z1)
end

-- one post of radius r, z0 to z1, at each angle round oval o, its id "<id> <angle>"
local function posts(
	out: { Obstacle },
	id: string,
	kind: string,
	o: Tuple,
	angles: Tuple,
	r: number,
	z0: number,
	z1: number
)
	for _, deg in angles do
		local x, y = ovalAt(o, deg)
		table.insert(out, { id = string.format("%s %g", id, deg), kind = kind, shape = post(x, y, r, z0, z1) })
	end
end

-- the halo's fixtures, each kind's widest reach about its hang point at any pan and tilt, and its cables
local function haloFixtures(p: ClubPlan, d: ClubDetail, out: { Obstacle })
	local z0, z1 = p.CLUB_RIG_MIN_Z, d.HALO_Z
	local head = math.max(math.sqrt((d.HEAD_BASE_L / 2) ^ 2 + (d.HEAD_BASE_W / 2) ^ 2), d.HEAD_SWING)
	local strobe = math.sqrt((d.STROBE_L / 2 + d.STROBE_CAP) ^ 2 + ((d.STROBE_W + d.STROBE_CAP) / 2) ^ 2)
	local par = d.PAR_R + d.HEAD_BEZEL
	local outer, inner = p.HALO_OUTER, p.HALO_INNER
	posts(out, ID.HeadsOuter, KIND.Fixture, outer, p.HALO_OUTER_HEADS, head, z0, z1)
	posts(out, ID.Floods, KIND.Fixture, outer, d.HALO_FLOODS, head, z0, z1)
	posts(out, ID.StrobesOuter, KIND.Fixture, outer, p.HALO_OUTER_STROBES, strobe, z0, z1)
	posts(out, ID.Pars, KIND.Fixture, outer, p.WASH_PARS, par, z0, z1)
	posts(out, ID.HeadsInner, KIND.Fixture, inner, p.HALO_INNER_HEADS, head, z0, z1)
	posts(out, ID.StrobesInner, KIND.Fixture, inner, p.HALO_INNER_STROBES, strobe, z0, z1)
	posts(out, ID.CablesOuter, KIND.Cable, outer, p.HALO_OUTER_CABLES, d.RIG_CABLE_R, d.HALO_Z, p.Z_LOWER_CEIL)
	posts(out, ID.CablesInner, KIND.Cable, inner, p.HALO_INNER_CABLES, d.RIG_CABLE_R, d.HALO_Z, p.Z_LOWER_CEIL)
end

-- a line array's widest reach about its hang point: its cabinets hang from the bumper's back edge in a chain that turns
-- down to the last cabinet's angle, each a cabinet deep with its grille and waveguide proud of it, its rigging plates
-- either side
local function arrayReach(d: ClubDetail): number
	local lastTurn = math.rad(d.ARRAY_TILT + (d.ARRAY_CABS - 1) * d.ARRAY_SPLAY)
	local forward = d.ARRAY_CABS * d.ARRAY_CAB_H * math.sin(lastTurn) + d.ARRAY_CAB_D / 2 + 2 * d.GRILLE_T
	local deep = math.max(d.ARRAY_CAB_D / 2, forward)
	return math.sqrt((d.ARRAY_CAB_W / 2 + d.ARRAY_PLATE_T) ^ 2 + deep ^ 2)
end

function EclipseClearance.venue(p: ClubPlan, d: ClubDetail, rig: RigTypes.KitRig): LaserClearance.Venue
	local glass = p.PLATE - (p.GLASS_IN + d.MULLION_D / 2)
	local x0, y0, x1, y1 = p.INT_X + p.INT_WALL, p.PARTITION_Y + p.PARTITION_T, glass, glass
	local floor, pit, ceil = p.Z_LOWER, p.Z_LOWER - p.PIT_DEPTH, p.Z_LOWER_CEIL
	local room = LaserClearance.room({ x = x0, y = y0, z = pit }, { x = x1, y = y1, z = ceil })
	local obstacles: { Obstacle } = {
		{ id = ID.Room, kind = KIND.Room, shape = room },
		{ id = ID.HaloOuter, kind = KIND.Halo, shape = ovalBand(p.HALO_OUTER, d.HALO_W, d.HALO_Z, d.HALO_TOP) },
		{ id = ID.HaloInner, kind = KIND.Halo, shape = ovalBand(p.HALO_INNER, d.HALO_W, d.HALO_Z, d.HALO_TOP) },
		{ id = ID.Corona, kind = KIND.Corona, shape = ovalBand(p.CORONA, d.GLOW_W, ceil - d.DIFFUSER_T, ceil) },
	}
	haloFixtures(p, d, obstacles)
	local reach = arrayReach(d)
	for i, q in p.CLUB_ARRAYS do
		local shape = post(q[TUPLE.X], q[TUPLE.Y], reach, p.CLUB_RIG_MIN_Z, ceil)
		table.insert(obstacles, { id = string.format("%s[%d]", ID.Arrays, i), kind = KIND.Array, shape = shape })
	end
	for i, q in p.COLS do
		local x, y = q[TUPLE.X], q[TUPLE.Y]
		if x > x0 and x < x1 and y > y0 and y < y1 then
			local shape = post(x, y, p.COL_R, pit, ceil)
			table.insert(obstacles, { id = string.format("%s[%d]", ID.Columns, i), kind = KIND.Column, shape = shape })
		end
	end
	local clearance = rig.Clearance
	local crowd = LaserClearance.under({ x = x0, y = y0, z = pit }, { x = x1, y = y1, z = floor + clearance.OverFloor })
	local under = clearance.Under
	if under == nil then
		error("EclipseClearance: the rig has no Clearance.Under, so its overhead band can't be held")
	end
	local band = LaserClearance.aabb({ x = x0, y = y0, z = floor + under }, { x = x1, y = y1, z = ceil })
	return {
		groups = { { obstacles = obstacles } },
		crowd = { { id = ID.Crowd, kind = KIND.Crowd, shape = crowd } },
		band = { id = ID.Band, kind = KIND.RigBand, shape = band },
	}
end

return table.freeze(EclipseClearance)
