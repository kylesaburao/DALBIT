--!strict
-- The district buildings' families (Shophouse.build calls them per building): a shophouse (its ground storey, or the
-- enterable shop's shell, its upper storeys, vista bands, downpipe, blade sign and roof), a back building in a block's
-- interior and an edge-frontage building, with the fronts that spill café tables and the vista faces.
--
-- Contract:
--   ShophouseFamilies.CAFES                                 { [building id]: true } for the fronts with café tables
--   ShophouseFamilies.shophouse(m, b, rng, name, shop?)     a shophouse; shop: the enterable shop it holds
--   ShophouseFamilies.backBuilding(m, b, rng, self)         a back building
--   ShophouseFamilies.edgeBuilding(m, b, rng, name)         an edge-frontage building
-- ModuleScript at ServerStorage.DalbitContext.ShophouseFamilies. Mirror of studio/context/ShophouseFamilies.luau in the
-- project folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local Context = require("./Context")
local DP = require("./DistrictPlan")
local Parts = require("./ShophouseParts")
local ShopFronts = require("./ShopFronts")
local ShophouseUpper = require("./ShophouseUpper")
local ShophouseShells = require("./ShophouseShells")

local Plan = Kit.Plan
local P = Kit.Palette
local D = Kit.Detail
local CF = Context.Finish
local B = DP.DETAIL_BUILDINGS
local X = DP.DETAIL_POLISH -- 5g's polish values (district_plan.py's step 5g SHOPS block)
local S = B.sign
local G = DP.GROUND_Z -- the street's world height; every z below is above the street
local H0 = DP.STOREY.ground
local FL = DP.STOREY.upper
local GT = D.GLASS_T
local MD = D.MULLION_D
local MW = D.MULLION
local add = Parts.add
local box = Parts.box
local pick = Parts.pick
local frame = Parts.frame
local frect = Parts.frect
local fbox = Parts.fbox
local slope = Parts.slope
local fcyl = Parts.fcyl
local sign = Parts.sign
local blade = Parts.blade
local finishOf = Parts.finishOf
local AWNING = Parts.AWNING

type Finish = Parts.Finish
type Opts = Parts.Opts
type Name = Parts.Name
local glazing = ShopFronts.glazing
local shadePocket = ShopFronts.shadePocket
local interiorRead = ShopFronts.interiorRead
local windows = ShophouseUpper.windows
local punched = ShophouseUpper.punched
local curtainWall = ShophouseUpper.curtainWall
local balcony = ShophouseUpper.balcony
local acUnit = ShophouseUpper.acUnit
local ringRuns = ShophouseUpper.ringRuns
local roof = ShophouseUpper.roof
local overStair = ShophouseUpper.overStair
local enterableShell = ShophouseShells.enterableShell

type Building = ShophouseUpper.Building
type Shop = ShophouseShells.Shop

local ShophouseFamilies = {}

-- and a café or food name
local CAFES: { [number]: boolean } = {}
local cafes: { number } = (DP.GROUND and DP.GROUND.street and DP.GROUND.street.cafes) or {}
for _, i in cafes do
	CAFES[i] = true
end

-- the vista faces per building (DistrictPlan.DETAIL_POLISH.vista: {building id, face})
local VISTA: { [number]: { string } } = {}
local vista: { { any } } = X.vista or {}
for _, v in vista do
	VISTA[v[1]] = VISTA[v[1]] or {}
	table.insert(VISTA[v[1]], v[2])
end

-- a building's facade finish and its tone (brick-like runs of the house's toned concrete)
local function facade(rng: Random): (Finish, Opts)
	local fin = finishOf(pick(rng, B.finishes))
	return fin, { color = Kit.tone(fin[2], pick(rng, B.tones)) }
end

-- ---------------------------------------------------------------- the families
-- A shophouse: the ground storey (a lit shopfront under a fascia sign and the first floor's slab band, an awning, on
-- some a fixed canopy over the sign), the upper storeys (punched windows in a seeded rhythm with balconies, outdoor
-- units and stacked signs, or a glass facade), blade signs and banners, and the roof. shop: the enterable shop's
-- record when this building holds one (its ground storey is then built by the shop).
local function shophouse(m: Instance, b: Building, rng: Random, name: Name, shop: Shop?)
	local f = frame(b.rect, b.front)
	local W, Dp = f.W, f.D
	local n = b.storeys
	local top = H0 + (n - 1) * FL
	local fin, fo = facade(rng)
	local pr, gd = B.pier, B.reveal
	local idp = gd + GT + B.interior
	local zb = H0 - B.band
	local bannerA: number? = nil
	if not shop then
		fbox(f, m, "Mass", 0, idp, 0, W, Dp, B.shop_h, fin, true, fo)
		fbox(f, m, "ShopPier", 0, 0, 0, pr, idp, B.shop_h, fin, true, fo)
		fbox(f, m, "ShopPier", W - pr, 0, 0, W, idp, B.shop_h, fin, true, fo)
		fbox(f, m, "Fascia", 0, 0, B.shop_h, W, Dp, zb, fin, true, fo)
		fbox(f, m, "SlabBand", 0, 0, zb, W, Dp, H0, CF.SlabEdge, true)
		-- the door at the middle or at one end
		local dw = B.door_w
		local spots = { (W - dw) / 2, pr + MW * 2, W - pr - MW * 2 - dw }
		local da0 = pick(rng, spots)
		glazing(f, m, pr, W - pr, gd, 0, B.stall, B.shop_h, da0, da0 + dw, Plan.DOOR_H, B.bay, P.BlackStone)
		shadePocket(f, m, pr, W - pr, gd, B.shop_h)
		interiorRead(f, m, pr, W - pr, gd + MD, idp, 0, B.shop_h, rng, CAFES[b.i] and "tables" or nil)
		-- the fascia sign: the building's light box, else brass or painted
		local style = b.sign == "lit" and "lit" or pick(rng, S.styles)
		sign(
			f,
			m,
			pr + S.inset,
			W - pr - S.inset,
			B.shop_h + S.inset,
			zb - S.inset,
			0,
			style == "lit" and "lit" or (style == "brass" and "brass" or "painted"),
			name,
			rng
		)
		local aw = B.awning
		if rng:NextNumber() < aw.share then
			local fab = pick(rng, AWNING)
			local zl = B.shop_h - aw.drop
			slope(f, m, "Awning", pr, W - pr, 0, B.shop_h, -aw.proj, zl, aw.t, fab, true)
			fbox(f, m, "AwningValance", pr, -aw.proj - aw.t, zl - aw.valance, W - pr, -aw.proj, zl, fab, true)
		end
		-- no canopy where a deck stair or escalator climbs past the front (its steps would cut through it)
		if rng:NextNumber() < B.canopy.share and not overStair(frect(f, 0, -B.canopy.proj, W, 0)) then
			fbox(f, m, "Canopy", 0, -B.canopy.proj, zb - B.canopy.t, W, 0, zb, P.Fin, true)
		end
		if style == "banner" then
			local q = S.banner
			local banner = da0 > W / 2 and pr / 2 or W - pr / 2
			bannerA = banner
			-- hung under the next floor's string course, clear of it
			local zt = H0 + FL - MW * 2
			blade(f, m, banner, zt - q.h, zt, q.w, MW, MW, name, rng, "fabric")
		end
	else
		enterableShell(m, b, f, shop, fin, fo, rng, name)
	end
	if n < 2 then
		roof(m, b.rect, H0, fin, fo, rng, b.i)
		return
	end
	-- upper storeys
	fbox(f, m, "Mass", 0, B.win_reveal, H0, W, Dp, top, fin, true, fo)
	local glass = rng:NextNumber() < B.glass_share
	local wins = windows(W, rng)
	local upper = rng:NextNumber() < S.upper.share
	for s = 2, n do
		local z0 = H0 + (s - 2) * FL
		if glass then
			curtainWall(f, m, z0)
		else
			local stacked = upper and s <= 1 + S.upper.storeys
			-- a balcony over one window (not on a storey with a stacked sign, whose plate spans the windows)
			local bal: { number }? = nil
			if s > 2 and not stacked and rng:NextNumber() < B.balcony.share then
				local w = pick(rng, wins)
				bal = { math.max(0, w[1] - B.win_gap / 2), math.min(W, w[2] + B.win_gap / 2) }
			end
			punched(f, m, z0, wins, fin, fo, rng, bal)
			local zs = z0 + B.win[1]
			if stacked then
				-- a stacked sign across the spandrel: another business upstairs
				sign(
					f,
					m,
					wins[1][1],
					wins[#wins][2],
					zs - MW - S.upper.h,
					zs - MW,
					0,
					"painted",
					pick(rng, B.names),
					rng
				)
			else
				for _, w in wins do
					if rng:NextNumber() < B.ac.share / #wins then
						acUnit(f, m, (w[1] + w[2]) / 2, zs - MW)
					end
				end
			end
			if bal then
				balcony(f, m, bal[1], bal[2], z0)
			end
		end
	end
	-- the blank end walls that close a walkway's axis (DETAIL_POLISH.vista): a glass band per upper storey with its
	-- sill and bronze mullions, as the edge frontage's
	-- where two meet at a corner, the north or south face's band and sill run on over the other's ends
	local vistaOf: { string } = VISTA[b.i] or {}
	local vfaces: { [string]: boolean } = {}
	for _, face in vistaOf do
		vfaces[face] = true
	end
	-- the faces at a north or south face's a = 0 and a = W ends
	local ENDS: { [string]: { string } } = { S = { "W", "E" }, N = { "E", "W" } }
	for _, face in vistaOf do
		local fs = frame(b.rect, face)
		local Wf = fs.W
		local nm = math.max(1, math.floor(Wf / B.bay + 1 / 2))
		local e = ENDS[face]
		local over0, over1 = e and vfaces[e[1]], e and vfaces[e[2]]
		for s = 2, n do
			local z0 = H0 + (s - 2) * FL
			local zs, zh = z0 + B.win[1], z0 + B.win[2]
			fbox(fs, m, "WindowBand", over0 and -GT or 0, -GT, zs, over1 and Wf + GT or Wf, 0, zh, CF.TowerGlass, true)
			fbox(
				fs,
				m,
				"Sill",
				over0 and -GT - MW or 0,
				-GT - MW,
				zs - MW,
				over1 and Wf + GT + MW or Wf,
				0,
				zs,
				CF.SlabEdge,
				true
			)
			for k = 1, nm - 1 do
				local a = k * Wf / nm
				fbox(fs, m, "Mullion", a - MW / 2, -GT - MW, zs, a + MW / 2, -GT, zh, P.Fin, true)
			end
		end
	end
	-- a downpipe from the roof to the slab band at the right-hand end of the facade
	fcyl(f, m, "Downpipe", W - MW, -MW, H0, top, MW / 2, CF.SlabEdge, true)
	-- a blade sign on the upper floors at one end of the facade
	local q = S.blade
	if rng:NextNumber() < q.share then
		local h = math.min(rng:NextNumber(q.h[1], q.h[2]), top - H0 - MW * 2)
		-- the arms clear every storey's string course (punched's z0 - MW .. z0, z0 = H0 + k FL) by MW: the bottom arm
		-- (H0 + 2 MW up) by its height; the top arm (H0 + h - MW .. H0 + h) hangs MW under a course it would reach
		local k = math.floor(h / FL + 1 / 2)
		if math.abs(h - k * FL) < MW * 2 then
			h = k * FL - MW * 2
		end
		local a = rng:NextNumber() < 1 / 2 and pr / 2 or W - pr / 2
		if bannerA then
			-- the other end from the banner
			a = W - bannerA
		end
		local kind = b.sign == "lit" and "lit" or pick(rng, { "brass", "painted" })
		blade(f, m, a, H0 + MW, H0 + MW + h, q.w, q.t, q.arm, name, rng, kind)
	end
	roof(m, b.rect, top, fin, fo, rng, b.i)
end

-- A back building in a block's interior: a mass with a band of windows per storey round the faces seen over the
-- rows (ringRuns: Kit.run on a centre line half a band out from the mass, round the building or over its uncovered
-- faces), and its roof.
local function backBuilding(m: Instance, b: Building, rng: Random, self: number)
	local r = b.rect
	local fin, fo = facade(rng)
	local top = H0 + (b.storeys - 1) * FL
	box(m, "Mass", r[1], r[2], 0, r[3], r[4], top, fin, true, fo)
	local runs = ringRuns(r, self, GT / 2)
	for s = 1, b.storeys do
		local z0 = s == 1 and 0 or H0 + (s - 2) * FL
		local section = { across = GT, z0 = G + z0 + B.win[1], z1 = G + z0 + B.win[2] }
		for _, rn in runs do
			for _, q in Kit.run(m, "WindowBand", rn.pts, section, CF.TowerGlass, { closed = rn.closed }) do
				add(q, true)
			end
		end
	end
	roof(m, r, top, fin, fo, rng, self)
end

-- An edge-frontage building (the outer side of the edge streets): a glazed ground storey with a painted fascia sign
-- and, on some, an awning; banded upper windows with bronze mullions; a parapet and a tank.
local function edgeBuilding(m: Instance, b: Building, rng: Random, name: Name)
	local f = frame(b.rect, b.front)
	local W, Dp = f.W, f.D
	local fin, fo = facade(rng)
	local top = H0 + (b.storeys - 1) * FL
	local pr, gd = B.pier, B.reveal
	fbox(f, m, "Mass", 0, gd + GT, 0, W, Dp, H0, fin, true, fo)
	if top > H0 then
		fbox(f, m, "Mass", 0, 0, H0, W, Dp, top, fin, true, fo)
	end
	fbox(f, m, "ShopPier", 0, 0, 0, pr, gd + GT, B.shop_h, fin, true, fo)
	fbox(f, m, "ShopPier", W - pr, 0, 0, W, gd + GT, B.shop_h, fin, true, fo)
	fbox(f, m, "Fascia", 0, 0, B.shop_h, W, gd + GT, H0, fin, true, fo)
	fbox(f, m, "ShopGlass", pr, gd, B.stall, W - pr, gd + GT, B.shop_h, CF.TowerGlass, true)
	fbox(f, m, "Riser", pr, gd, 0, W - pr, gd + GT, B.stall, P.BlackStone, true)
	sign(
		f,
		m,
		pr + S.inset,
		W - pr - S.inset,
		B.shop_h + S.inset,
		H0 - B.band - S.inset,
		0,
		b.sign == "lit" and "lit" or "painted",
		name,
		rng
	)
	local aw = B.awning
	if rng:NextNumber() < aw.share then
		slope(f, m, "Awning", pr, W - pr, 0, B.shop_h, -aw.proj, B.shop_h - aw.drop, aw.t, pick(rng, AWNING), true)
	end
	local nm = math.max(1, math.floor(W / B.bay + 1 / 2))
	for s = 2, b.storeys do
		local z0 = H0 + (s - 2) * FL
		local zs, zh = z0 + B.win[1], z0 + B.win[2]
		fbox(f, m, "WindowBand", 0, -GT, zs, W, 0, zh, CF.TowerGlass, true)
		fbox(f, m, "Sill", 0, -GT - MW, zs - MW, W, 0, zs, CF.SlabEdge, true)
		for k = 1, nm - 1 do
			local a = k * W / nm
			fbox(f, m, "Mullion", a - MW / 2, -GT - MW, zs, a + MW / 2, -GT, zh, P.Fin, true)
		end
	end
	fbox(f, m, "Parapet", 0, 0, top, W, B.parapet_t, top + B.parapet, CF.SlabEdge, true)
	local tk = B.tank
	local a = rng:NextNumber(tk.r * 2, W - tk.r * 2)
	fcyl(f, m, "Tank", a, Dp / 2, top, top + tk.h, tk.r, P.Stainless, true)
end

ShophouseFamilies.CAFES = CAFES
ShophouseFamilies.shophouse = shophouse
ShophouseFamilies.backBuilding = backBuilding
ShophouseFamilies.edgeBuilding = edgeBuilding

return table.freeze(ShophouseFamilies)
