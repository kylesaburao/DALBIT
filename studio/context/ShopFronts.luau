--!strict
-- The district buildings' shopfronts (Shophouse's siblings build them): the glazing with its mullions, risers, sills,
-- door and door pulls, the lit interior read behind a front that is not enterable (a floor, a back wall, a ceiling with
-- a glow strip, and the room's kind: shelves, a counter, tables, a café, a salon or a tailor), and the shade pocket in
-- the head reveal.
--
-- Contract:
--   ShopFronts.glazing(f, m, a0, a1, gd, z0, zs, zh, da0, da1, zd, bay, riser, open?)   a shopfront's glazing in frame f
--   ShopFronts.interiorRead(f, m, a0, a1, d0, d1, z0, z1, rng, kind?)   the lit interior read behind a front
--   ShopFronts.shadePocket(f, m, a0, a1, gd, zh)                         the shade pocket under the head zh
-- ModuleScript at ServerStorage.DalbitContext.ShopFronts. Mirror of studio/context/ShopFronts.luau in the project
-- folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local Fitout = require(BuildRoot.Build.Fitout) :: BuildRoot.Fitout
local Furniture = require(BuildRoot.Build.Furniture) :: BuildRoot.Furniture
local Props = require(BuildRoot.Build.Props) :: BuildRoot.Props
local DP = require("./DistrictPlan")
local Parts = require("./ShophouseParts")

local Plan = Kit.Plan
local P = Kit.Palette
local D = Kit.Detail
local F = Kit.Finish
local B = DP.DETAIL_BUILDINGS
local X = DP.DETAIL_POLISH -- 5g's polish values (district_plan.py's step 5g SHOPS block)
local XF = X.front
local G = DP.GROUND_Z -- the street's world height; every z below is above the street
local GT = D.GLASS_T
local MD = D.MULLION_D
local MW = D.MULLION
local FT = D.FINISH_T
local DT = D.DIFFUSER_T
local ALL_DAY = Kit.Atmosphere.DayNight.allDay -- the lit faces' and lights' OnAt: lit at every hour (Kit.dayNight)
local pick = Parts.pick
local fbox = Parts.fbox
local finishOf = Parts.finishOf
local BANNER = Parts.BANNER
local GOODS = Parts.GOODS

type Finish = Parts.Finish
type Frame = Parts.Frame

local ShopFronts = {}

-- ---------------------------------------------------------------- shopfronts
-- A brass pull bar (I4) at a on a glass leaf whose face is the plane d = dFace, standing toward s (+1: +d, -1: -d)
-- on two standoffs, centred at counter height over the floor z0. Unlocked, as the house's door hardware.
local function pull(f: Frame, m: Instance, a: number, dFace: number, s: number, z0: number)
	local r, zc, hl, set = D.DOOR_PULL_R, z0 + Plan.COUNTER_Z, D.DOOR_PULL_L / 2, D.DOOR_PULL_SET
	local function at(o0: number, o1: number): (number, number)
		return math.min(dFace + s * o0, dFace + s * o1), math.max(dFace + s * o0, dFace + s * o1)
	end
	local b0, b1 = at(set, set + 2 * r)
	fbox(f, m, "DoorPull", a - r, b0, zc - hl, a + r, b1, zc + hl, F.ArchTrim)
	local s0, s1 = at(0, set)
	for _, e in { -1, 1 } do
		local zs = zc + e * (hl - D.DOOR_PULL_IN)
		fbox(f, m, "PullStandoff", a - r, s0, zs - r, a + r, s1, zs + r, F.ArchTrim)
	end
end

-- Shopfront glazing in frame f across a0..a1 with its glass on d = gd..gd + GLASS_T: a stall riser from z0 up to zs,
-- glass up to the head zh, bronze mullions (MULLION wide, MULLION_D deep, centred on the glass) at bay edges about
-- `bay` apart, the end mullions flush with a0 and a1; a door opening da0..da1 from z0 up to its head bar at zd and a
-- transom light over it (zd = zh: the door runs up to the head, with neither). open: a pair of glass leaves slid open behind the glass beside the opening (unlocked);
-- otherwise one closed glass leaf standing on the threshold, a brass pull bar on standoffs on its street face (I4,
-- unlocked as the house's door hardware). A brass threshold across the opening (I9) and a dark-stone sill cap on each
-- stall riser, proud of the mullions both ways (I10).
local function glazing(
	f: Frame,
	m: Instance,
	a0: number,
	a1: number,
	gd: number,
	z0: number,
	zs: number,
	zh: number,
	da0: number,
	da1: number,
	zd: number,
	bay: number,
	riser: Finish,
	open: boolean?
)
	local m0, m1 = gd + GT / 2 - MD / 2, gd + GT / 2 + MD / 2
	local function mullion(a: number, zb: number)
		fbox(f, m, "Mullion", a - MW / 2, m0, zb, a + MW / 2, m1, zh, P.Fin, true)
	end
	local function run(s0: number, s1: number, c0: number, c1: number)
		-- a fixed run from s0 to s1 (its outer ends), mullions centred at c0 and c1 at its ends; the riser between
		-- the end mullions' faces
		if c1 - c0 - MW <= D.JOINT_TOL then
			return -- the end mullion and the jamb stand side by side
		end
		fbox(f, m, "Riser", c0 + MW / 2, m0, z0, c1 - MW / 2, m1, zs, riser, true)
		local sl = XF.sill
		-- inside, half as proud: clear of an open door's parked leaves' faces
		fbox(
			f,
			m,
			"Sill",
			c0 + MW / 2,
			m0 - sl.proj,
			zs - sl.t / 2,
			c1 - MW / 2,
			m1 + sl.proj / 2,
			zs + sl.t / 2,
			F.Sill,
			true
		)
		local n = math.max(1, math.floor((s1 - s0) / bay + 1 / 2))
		for k = 0, n do
			local c = c0 + (c1 - c0) * k / n
			if k > 0 and k < n then
				mullion(c, zs)
			end
			if k < n then
				fbox(f, m, "ShopGlass", c, gd, zs, c0 + (c1 - c0) * (k + 1) / n, gd + GT, zh, P.Glass, true)
			end
		end
	end
	-- the end mullions and the door jambs stand on z0
	mullion(a0 + MW / 2, z0)
	mullion(a1 - MW / 2, z0)
	mullion(da0 - MW / 2, z0)
	mullion(da1 + MW / 2, z0)
	run(a0, da0 - MW, a0 + MW / 2, da0 - MW / 2)
	run(da1 + MW, a1, da1 + MW / 2, a1 - MW / 2)
	if zd < zh then
		fbox(f, m, "DoorHead", da0, m0, zd, da1, m1, zd + MW, P.Fin, true)
		fbox(f, m, "Transom", da0, gd, zd + MW, da1, gd + GT, zh, P.Glass, true)
	end
	local zt0 = z0 + D.THRESHOLD_T
	fbox(f, m, "Threshold", da0, m0, z0, da1, m1, zt0, F.ArchTrim, true)
	if open then
		local w = (da1 - da0) / 2
		-- the parked leaves stand COPLANAR_SET over z0, off the floor finish laid inside; without a head they stop
		-- under the interior's ceiling finish
		local zt = zd < zh and zd or zh - FT
		fbox(f, m, "DoorLeaf", da0 - w, m1, z0 + D.COPLANAR_SET, da0, m1 + D.LEAF_T, zt, P.Glass)
		fbox(f, m, "DoorLeaf", da1, m1, z0 + D.COPLANAR_SET, da1 + w, m1 + D.LEAF_T, zt, P.Glass)
		-- each parked leaf's pull on its room face at its leading edge
		pull(f, m, da0 - D.DOOR_PULL_IN, m1 + D.LEAF_T, 1, z0)
		pull(f, m, da1 + D.DOOR_PULL_IN, m1 + D.LEAF_T, 1, z0)
	else
		local l0 = gd + GT / 2 - D.LEAF_T / 2
		fbox(f, m, "DoorLeaf", da0, l0, zt0, da1, l0 + D.LEAF_T, zd, P.Glass, true)
		-- the pull at the leaf's free end (away from the jamb nearer the frontage's middle)
		local ap = (da0 + da1) / 2 < (a0 + a1) / 2 and da0 + D.DOOR_PULL_IN or da1 - D.DOOR_PULL_IN
		pull(f, m, ap, l0, -1, z0)
	end
end

-- Shelves against the plane d = d1 (their backs) from a0 to a1: a carcass shelf_d deep and h tall in `fin`, and
-- `tiers` rows of goods on its front, each split into `split` blocks of goods colours.
local function shelving(
	f: Frame,
	m: Instance,
	a0: number,
	a1: number,
	d1: number,
	z0: number,
	h: number,
	depth: number,
	tiers: number,
	split: number,
	fin: Finish,
	rng: Random
)
	fbox(f, m, "Shelf", a0, d1 - depth / 2, z0, a1, d1, z0 + h, fin)
	local tier = h / tiers
	for k = 0, tiers - 1 do
		local zb = z0 + k * tier
		fbox(f, m, "ShelfBoard", a0, d1 - depth, zb, a1, d1 - depth / 2, zb + MW, fin)
		local w = (a1 - a0) / split
		for j = 0, split - 1 do
			fbox(
				f,
				m,
				"Goods",
				a0 + j * w + MW,
				d1 - depth + MW,
				zb + MW,
				a0 + (j + 1) * w - MW,
				d1 - depth / 2,
				zb + tier - MW,
				pick(rng, GOODS)
			)
		end
	end
end

-- the plan side facing into a frame's building from its street face, and a piece's yaw facing it (Fitout.FACING)
local INTO = { S = "N", N = "S", W = "E", E = "W" }

-- the plan point of frame point (a, d)
local fxy = function(f: Frame, a: number, d: number): (number, number)
	return f.pt(a, d)
end

-- The front room's kinds beyond the shelves, the counter and the tables (DistrictPlan.DETAIL_POLISH.front), each
-- in the room a0..a1, d0..back (the back wall's face) on the floor zf, built from the house's Props, Furniture and
-- Fitout pieces (unlocked furniture).
type Read = (Frame, Instance, number, number, number, number, number, Random) -> ()
local READS: { [string]: Read } = {}
-- a café: the back counter with an espresso machine and cups on it, two standing tables in the room
function READS.cafe(f: Frame, m: Instance, a0: number, a1: number, d0: number, back: number, zf: number, rng: Random)
	local q, c = B.props, XF.cafe
	local zt = zf + Plan.COUNTER_Z
	fbox(f, m, "Counter", a0, back - q.counter_d, zf, a1, back, zt, pick(rng, { P.Oak, P.Walnut, P.BlackStone }))
	local mw, md, mh = c.machine[1], c.machine[2], c.machine[3]
	local am = a0 + q.counter_d
	fbox(f, m, "CoffeeMachine", am, back - md, zt, am + mw, back, zt + mh, P.Stainless)
	for _, a in Props.spread(am + mw, a1, c.cups) do
		local x, y = fxy(f, a, back - q.counter_d / 2)
		Props.waterCup(m, x, y, G + zt)
	end
	local dm = (d0 + back - q.counter_d) / 2
	for _, a in Props.spread(a0, a1, c.tables) do
		local x, y = fxy(f, a, dm)
		Fitout.standingTable(m, x, y, G + zf)
	end
end
-- a salon: mirrors on the back wall over a ledge of bottles, a chair facing each
function READS.salon(f: Frame, m: Instance, a0: number, a1: number, d0: number, back: number, zf: number, rng: Random)
	local c = XF.salon
	local mw, mh = c.mirror[1], c.mirror[2]
	local zl = zf + c.z
	local ledge = B.props.shelf_d
	for _, a in Props.spread(a0, a1, c.chairs) do
		fbox(f, m, "Mirror", a - mw / 2, back - MW, zl, a + mw / 2, back, zl + mh, F.HallMirror)
		fbox(f, m, "Ledge", a - mw / 2, back - ledge, zl - MW, a + mw / 2, back, zl, P.Walnut)
		for _, b in Props.spread(a - mw / 2, a + mw / 2, c.bottles) do
			local x, y = fxy(f, b, back - ledge / 2)
			Props.bottle(m, x, y, G + zl, pick(rng, { F.BarSoju, F.BarBrown }))
		end
		local x, y = fxy(f, a, (d0 + back) / 2)
		Furniture.chair(
			m,
			"Chair",
			x,
			y,
			Fitout.FACING[INTO[f.front]],
			G + zf,
			G + zf + Plan.SEAT_Z,
			G + zf + Plan.COUNTER_Z,
			pick(rng, { P.Walnut, P.Oak })
		)
	end
end
-- a tailor: a cutting table with bolts of cloth on it, coat racks of garments behind
function READS.tailor(f: Frame, m: Instance, a0: number, a1: number, d0: number, back: number, zf: number, rng: Random)
	local c = XF.tailor
	local tw, td = c.table[1], c.table[2]
	local am, dm = (a0 + a1) / 2, d0 + (back - d0) / 2 - td / 2
	local zt = zf + Plan.COUNTER_Z
	fbox(f, m, "CuttingTable", am - tw / 2, dm - td / 2, zt - Plan.TABLE_TOP_T, am + tw / 2, dm + td / 2, zt, P.Oak)
	for _, s in { -1, 1 } do
		local a = am + s * (tw / 2 - MW)
		fbox(f, m, "TableLeg", a - MW / 2, dm - td / 2, zf, a + MW / 2, dm + td / 2, zt - Plan.TABLE_TOP_T, P.Walnut)
	end
	for _, a in Props.spread(am - tw / 2, am + tw / 2, c.bolts) do
		local xa, ya = fxy(f, a, dm - td / 2 + c.bolt)
		local xb, yb = fxy(f, a, dm + td / 2 - c.bolt)
		Kit.tube(m, "ClothBolt", xa, ya, G + zt + c.bolt, xb, yb, G + zt + c.bolt, c.bolt, pick(rng, BANNER)[1])
	end
	-- the garment rail along the back wall: two posts, a brass rail at a standing avatar's height, coats on it
	local dr = back - D.COAT_W / 2
	local zr = zf + D.COAT_RACK_H
	for _, a in { a0 + MW, a1 - MW } do
		fbox(f, m, "RailPost", a - MW / 2, dr - MW / 2, zf, a + MW / 2, dr + MW / 2, zr, P.Walnut)
	end
	fbox(f, m, "GarmentRail", a0 + MW + MW / 2, dr - MW / 2, zr - MW / 2, a1 - MW - MW / 2, dr + MW / 2, zr, P.Brass)
	for i, a in Props.spread(a0 + MW * 2, a1 - MW * 2, c.garments) do
		fbox(
			f,
			m,
			"Coat",
			a - D.COAT_T / 2,
			dr - D.COAT_W / 2,
			zr - MW / 2 - D.COAT_L,
			a + D.COAT_T / 2,
			dr + D.COAT_W / 2,
			zr - MW / 2,
			F.Coats[(i - 1) % #F.Coats + 1]
		)
	end
end

-- The lit interior read behind a shopfront (not enterable): a floor, a back wall panel, a dark ceiling with one warm
-- glow strip recessed in it across the room's middle (README section 7's hidden glow, no light), and the room's
-- kind (DETAIL_POLISH.front.kinds, or `kind` given: a café front gets the tables), between a0..a1 and d0..d1 under
-- the ceiling plane z1.
local function interiorRead(
	f: Frame,
	m: Instance,
	a0: number,
	a1: number,
	d0: number,
	d1: number,
	z0: number,
	z1: number,
	rng: Random,
	kind: string?
)
	local fin = finishOf(pick(rng, B.interiors))
	local q = B.props
	local zc = z1 - XF.ceil_t
	fbox(f, m, "ShopFloor", a0, d0, z0, a1, d1, z0 + FT, fin, true)
	fbox(f, m, "ShopWall", a0, d1 - FT, z0 + FT, a1, d1, zc, fin, true)
	local sm, sw = (d0 + d1 - FT) / 2, XF.strip_w / 2
	local ceil = finishOf(XF.ceiling)
	fbox(f, m, "ShopCeiling", a0, d0, zc, a1, sm - sw, z1, ceil, true)
	fbox(f, m, "ShopCeiling", a0, sm + sw, zc, a1, d1, z1, ceil, true)
	Kit.dayNight(
		fbox(f, m, "ShopGlow", a0, sm - sw, z1 - DT, a1, sm + sw, z1, P.Glow, false, { CastShadow = false }),
		ALL_DAY
	)
	local zf, back = z0 + FT, d1 - FT
	local read: string = kind or pick(rng, XF.kinds)
	if READS[read] then
		READS[read](f, m, a0, a1, d0, back, zf, rng)
	elseif read == "shelves" then
		shelving(f, m, a0, a1, back, zf, q.shelf_h, q.shelf_d * 2, 2, 2, P.Walnut, rng)
	elseif read == "counter" then
		local mid = (a0 + a1) / 2
		fbox(
			f,
			m,
			"Counter",
			a0,
			back - q.shelf_d - q.counter_d * 2,
			zf,
			mid,
			back - q.shelf_d - q.counter_d,
			zf + Plan.COUNTER_Z,
			pick(rng, { P.Oak, P.Walnut, P.BlackStone })
		)
		shelving(f, m, a0, a1, back, zf, q.shelf_h, q.shelf_d, 2, 1, P.Oak, rng)
	else
		local t = q.table / 2
		for k = 1, q.tables do
			local c = a0 + (a1 - a0) * k / (q.tables + 1)
			local dc = (d0 + back) / 2
			fbox(
				f,
				m,
				"Table",
				c - t,
				dc - t,
				zf + Plan.TABLE_TOP_Z - Plan.TABLE_TOP_T,
				c + t,
				dc + t,
				zf + Plan.TABLE_TOP_Z,
				P.Oak
			)
			fbox(
				f,
				m,
				"TableLeg",
				c - MW,
				dc - MW,
				zf,
				c + MW,
				dc + MW,
				zf + Plan.TABLE_TOP_Z - Plan.TABLE_TOP_T,
				P.Fin
			)
		end
		fbox(f, m, "Counter", a0, back - q.counter_d, zf, a1, back, zf + Plan.COUNTER_Z, P.Walnut)
	end
end

-- The shade pocket in a shopfront's head reveal (I10): a bronze box under the fascia from a mullion's width behind
-- the street face back to the glass at gd, across a0..a1 (between the piers), XF.reveal.h deep under the head zh.
local function shadePocket(f: Frame, m: Instance, a0: number, a1: number, gd: number, zh: number)
	fbox(f, m, "ShadePocket", a0, MW, zh - XF.reveal.h, a1, gd, zh, F.ShadePocket, true)
end

-- the fronts STREET spills café tables in front of (DP.GROUND.street.cafes: DP.BUILDINGS ids): a tables room

ShopFronts.glazing = glazing
ShopFronts.interiorRead = interiorRead
ShopFronts.shadePocket = shadePocket

return table.freeze(ShopFronts)
