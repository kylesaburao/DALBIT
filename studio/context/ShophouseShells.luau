--!strict
-- The district buildings' enterable shops' shells and the sunken market's fronts (Shophouse's siblings build them):
-- an enterable shop's shell in its building's ground storey (its own chunk, kept in ShophouseState's pending), and a
-- sunken-market unit's shopfront; Shops.build fills an enterable shop's interior and Shops.fascia lights a fascia sign,
-- when Shops loads.
--
-- Contract:
--   ShophouseShells.partsIn(m) -> number                                the parts under a model
--   ShophouseShells.enterableShell(m, b, f, s, fin, fo, rng, name)      an enterable shop's shell (m and f unused: the
--                                                                       shell builds into its own chunk and frame)
--   ShophouseShells.marketFront(m, b, rng, name, shop?)                 a sunken-market unit's shopfront
-- ModuleScript at ServerStorage.DalbitContext.ShophouseShells. Mirror of studio/context/ShophouseShells.luau in the
-- project folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local Surfaces = require(BuildRoot.Build.Surfaces) :: BuildRoot.Surfaces
local Context = require("./Context")
local DP = require("./DistrictPlan")
local ShophouseState = require("./ShophouseState")
local Parts = require("./ShophouseParts")
local ShopFronts = require("./ShopFronts")
local ShophouseUpper = require("./ShophouseUpper")

local Plan = Kit.Plan
local P = Kit.Palette
local D = Kit.Detail
local CF = Context.Finish
local B = DP.DETAIL_BUILDINGS
local X = DP.DETAIL_POLISH -- 5g's polish values (district_plan.py's step 5g SHOPS block)
local XF = X.front
local S = B.sign
local H0 = DP.STOREY.ground
local GT = D.GLASS_T
local MD = D.MULLION_D
local state = ShophouseState.state
local box = Parts.box
local pick = Parts.pick
local frame = Parts.frame
local fbox = Parts.fbox
local slope = Parts.slope
local sign = Parts.sign
local blade = Parts.blade
local AWNING = Parts.AWNING

type Finish = Parts.Finish
type Opts = Parts.Opts
type Rect = Parts.Rect
type Frame = Parts.Frame
type Name = Parts.Name
local glazing = ShopFronts.glazing
local shadePocket = ShopFronts.shadePocket
local interiorRead = ShopFronts.interiorRead

type Building = ShophouseUpper.Building
-- an enterable shop (DistrictPlan.SHOPS): its kind, its building's id, its plan rect, street face and door point
export type Shop = { kind: string, building: number, rect: Rect, front: string, door: { number } }

local ShophouseShells = {}

-- ---------------------------------------------------------------- the enterable shops' shells
-- Shops.luau (5o-shops) builds the six walk-in interiors into the shell's chunk; without it the shell stands empty.
local okShops, Shops = pcall(function()
	return require("./Shops")
end)

-- parts under a model
local function partsIn(m: Instance): number
	local n = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

-- the interior's volume and door for Shops.build, in frame(s.rect, s.front) terms
local function callShops(m: Instance, s: Shop, inner: { [string]: any })
	if okShops then
		Shops.build(m, s, inner)
	else
		warn("Shophouse: Shops.luau did not load; the " .. s.kind .. "'s shell stands empty: " .. tostring(Shops))
	end
end

-- An enterable shop's shell in its building's ground storey: the building's ground mass round the shop rect, and
-- in the shop rect (frame f = frame(s.rect, s.front)) the side walls (the piers, full depth), the back wall, the
-- fascia and slab band over the ceiling, the shopfront glazing with the door opening per the plan's door (two
-- glass leaves slid open), the fascia sign and the awning. The interior volume is left for Shops.build.
local function enterableShell(
	_: Instance,
	b: Building,
	_bf: Frame,
	s: Shop,
	fin: Finish,
	fo: Opts,
	rng: Random,
	_name: Name
)
	local m, flush = Kit.chunk("Shop_" .. string.gsub(s.kind, " ", ""))
	local before = state.made
	for _, q in Surfaces.minus(b.rect, { s.rect }) do
		box(m, "Mass", q[1], q[2], 0, q[3], q[4], H0 - B.band, fin, true, fo)
		box(m, "SlabBand", q[1], q[2], H0 - B.band, q[3], q[4], H0, CF.SlabEdge, true)
	end
	local f = frame(s.rect, s.front)
	local W, Dd = f.W, f.D
	local pr, gd, ceil = B.pier, B.reveal, B.shop.ceil
	local zb = H0 - B.band
	fbox(f, m, "ShopPier", 0, 0, 0, pr, Dd, ceil, fin, true, fo)
	fbox(f, m, "ShopPier", W - pr, 0, 0, W, Dd, ceil, fin, true, fo)
	fbox(f, m, "ShopBackWall", pr, Dd - B.shop.wall, 0, W - pr, Dd, ceil, fin, true, fo)
	fbox(f, m, "Fascia", 0, 0, ceil, W, Dd, zb, fin, true, fo)
	fbox(f, m, "SlabBand", 0, 0, zb, W, Dd, H0, CF.SlabEdge, true)
	-- the door: centred on the plan's door point, two shop doors wide
	local dx, dy = s.door[1], s.door[2]
	local mid: number? = nil
	for _, a in { 0, W } do
		local x, y = f.pt(a, 0)
		if mid == nil then
			mid = (s.front == "S" or s.front == "N") and math.abs(dx - x) or math.abs(dy - y)
		end
	end
	local at = mid :: number
	local da0, da1 = at - B.door_w, at + B.door_w
	glazing(f, m, pr, W - pr, gd, 0, B.stall, ceil, da0, da1, Plan.DOOR_H, B.bay, P.BlackStone, true)
	shadePocket(f, m, pr, W - pr, gd, ceil)
	local style = b.sign == "lit" and "lit" or pick(rng, { "brass", "painted" })
	sign(f, m, pr + S.inset, W - pr - S.inset, ceil + S.inset, zb - S.inset, 0, style, B.shops[s.kind], rng)
	local aw = B.awning
	local fab = pick(rng, AWNING)
	local zl = ceil - aw.drop
	slope(f, m, "Awning", pr, W - pr, 0, ceil, -aw.proj, zl, aw.t, fab, true)
	fbox(f, m, "AwningValance", pr, -aw.proj - aw.t, zl - aw.valance, W - pr, -aw.proj, zl, fab, true)
	state.made = before
	callShops(m, s, {
		a0 = pr,
		a1 = W - pr,
		d0 = gd + GT / 2 + MD / 2,
		d1 = Dd - B.shop.wall,
		z0 = 0,
		z1 = ceil,
		door = { da0, da1 },
		zd = Plan.DOOR_H,
	})
	table.insert(state.pending, { m = m, flush = flush, parent = b.parent })
end

-- A sunken-market unit's shopfront in its opening (the unit rect's front face; District builds the unit's side
-- walls, back wall, floor and ceiling): glazing between the side walls up to the ceiling with a door, a lit
-- interior read (not for the tea shop, whose interior Shops.build makes), and a blade sign hung from the ceiling on
-- a side wall's end. shop: the tea shop's record.
local function marketFront(m: Instance, b: Building, rng: Random, name: Name, shop: Shop?)
	local f = frame(b.rect, b.front)
	local W, Dd = f.W, f.D
	local GD = DP.GROUND
	local z0, ceil, wall = DP.SUNKEN.z, GD.unit_ceiling_z, GD.D.market.unit_wall
	local gd = B.reveal
	local da0, da1 = W / 2 - B.door_w / 2, W / 2 + B.door_w / 2
	if shop then
		da0, da1 = W / 2 - B.door_w, W / 2 + B.door_w
		name = B.shops[shop.kind]
	end
	-- the door runs up to the unit's ceiling: a transom over a door head would be too shallow to read
	glazing(f, m, wall, W - wall, gd, z0, z0 + B.stall, ceil, da0, da1, ceil, B.bay, P.BlackStone, shop ~= nil)
	if shop then
		callShops(m, shop, {
			a0 = wall,
			a1 = W - wall,
			d0 = gd + GT / 2 + MD / 2,
			d1 = Dd - GD.D.market.wall,
			z0 = z0,
			z1 = ceil,
			door = { da0, da1 },
			zd = ceil,
		})
	else
		-- a street-food alley's fronts: small restaurants and food counters
		shadePocket(f, m, wall, W - wall, gd, ceil)
		interiorRead(f, m, wall, W - wall, gd + MD, gd + GT + B.interior, z0, ceil, rng, pick(rng, XF.market_kinds))
	end
	local q = S.blade
	blade(f, m, wall / 2, ceil - S.upper.h, ceil, q.w, q.t, q.arm, name, rng, b.sign == "lit" and "lit" or "painted")
	-- a shop with a fascia sign (its kind's `fascia`, DETAIL_SHOPS: the boutique's, decision 27): Shops.fascia's lit
	-- box across the front between the unit's walls (an inset in), on the unit ceiling's face from fascia.drop under
	-- the ceiling to fascia.top under the plaza's edge
	local fa = shop and DP.DETAIL_SHOPS.kinds[shop.kind].fascia
	if shop and fa and okShops then
		Shops.fascia(m, shop, wall + S.inset, W - wall - S.inset, ceil - fa.drop, -fa.top, name)
	end
end

ShophouseShells.partsIn = partsIn
ShophouseShells.enterableShell = enterableShell
ShophouseShells.marketFront = marketFront

return table.freeze(ShophouseShells)
