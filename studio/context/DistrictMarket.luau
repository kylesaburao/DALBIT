--!strict
-- Dalbit's south side, the sunken market and the transit stop (District.build calls them): the market's floor, walls,
-- caps, units and ceilings, the guard round the opening, its paving joints, the pojangmacha tent stalls, the tables with
-- stools and the strings of bulbs over the pit (DistrictPlan.GROUND.market, PLACES.market), and the transit stop with
-- its posts, roof, glass back, bench, route board and glow strips (DistrictPlan.GROUND.shelter).
--
-- Contract:
--   DistrictMarket.market(sinks)    the sunken market, into its region's Plaza (fixed) and PlazaProps chunks
--   DistrictMarket.shelter(sinks)   the transit stop, into its region's Plaza (fixed) and PlazaProps chunks
-- ModuleScript at ServerStorage.DalbitContext.DistrictMarket. Mirror of studio/context/DistrictMarket.luau in the
-- project folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local Fitout = require(BuildRoot.Build.Fitout) :: BuildRoot.Fitout
local Furniture = require(BuildRoot.Build.Furniture) :: BuildRoot.Furniture
local Props = require(BuildRoot.Build.Props) :: BuildRoot.Props
local DP = require("./DistrictPlan")
local GroundParts = require("./GroundParts")
local Base = require("./DistrictBase")
local DistrictSinks = require("./DistrictSinks")

type Sinks = DistrictSinks.Sinks
type Rect = Base.Rect

local G = DP.GROUND
local D = G.D
local P = Kit.Palette
local KD = Kit.Detail
local Plan = Kit.Plan
local PL = DP.PLACES
local PD = PL.D
local W = GroundParts
local GZ = GroundParts.Z
local F = Base.Finish
local DECOR = Base.DECOR
local ROAD_Z = Base.ROAD_Z
local rect, guard, slope, lettering = Base.rect, Base.guard, Base.slope, Base.lettering
local regionAt, dusk, pavingLine = Base.regionAt, Base.dusk, Base.pavingLine

local DistrictMarket = {}

-- A pojangmacha tent stall on plan rect r on the floor zs, its counter along the edge facing `face` ("N" or "S", toward
-- the pit): corner and gable posts with eave rails between them, a ridge pole, the canvas roof in two slopes from the
-- eaves to the ridge, each in lapped panels of the stall's two cloths in turn under a ridge cap, the back flap, one
-- side flap down and the other rolled up under a valance (in turn), the front valance with a scalloped edge, a walnut
-- counter with a stainless top set with a griddle, a pot and a tray of food, a painted name board under the valance,
-- counter stools, a bulb on a cord under the ridge (on at dusk), and behind the counter a stack of plastic stools,
-- bottle crates and a strip of menu tags on the back flap. i picks its name, cloths, food and rolled side.
local CLOTHS = { Kit.Finish.DiningWear, P.OatmealLinen, P.CharcoalWool }
local FOODS = { P.Kimchi, P.Pork, P.Greens, P.Beef }
local function tent(m: Instance, r: Rect, zs: number, i: number, face: string)
	local S, T, C = D.market, PD.tent, PD.canvas
	local cloth = CLOTHS[(i - 1) % #CLOTHS + 1]
	local cloth2 = CLOTHS[i % #CLOTHS + 1]
	local ze, zr = zs + S.stall_h, zs + S.stall_h + T.rise
	local ym = (r[2] + r[4]) / 2
	local hp = T.post / 2
	-- depths from the front edge (the counter's) toward the back, as world y spans
	local sg = face == "S" and 1 or -1
	local yf = face == "S" and r[2] or r[4]
	local depth = r[4] - r[2]
	local function Y(a: number, b: number): (number, number)
		local ya, yb = yf + sg * a, yf + sg * b
		return math.min(ya, yb), math.max(ya, yb)
	end
	local sideFace = Fitout.SIDE_FACE[face]
	for _, x in { r[1] + hp, r[3] - hp } do
		for _, y in { r[2] + hp, r[4] - hp } do
			W.boxAt(m, "TentPost", x, y, (zs + ze) / 2, T.post, T.post, ze - zs, 0, F.Metal)
		end
		W.boxAt(m, "TentPost", x, ym, (zs + zr - T.ridge) / 2, T.post, T.post, zr - T.ridge - zs, 0, F.Metal)
		-- the side rails from the corner posts to the gable post
		W.box(m, "TentRail", x - hp, r[2] + T.post, ze - T.post, x + hp, ym - hp, ze, F.Metal)
		W.box(m, "TentRail", x - hp, ym + hp, ze - T.post, x + hp, r[4] - T.post, ze, F.Metal)
	end
	for _, y in { r[2] + hp, r[4] - hp } do
		W.box(m, "TentRail", r[1] + T.post, y - hp, ze - T.post, r[3] - T.post, y + hp, ze, F.Metal)
	end
	W.box(m, "TentRidge", r[1], ym - T.ridge / 2, zr - T.ridge, r[3], ym + T.ridge / 2, zr, F.Metal)
	-- the roof: each slope in panels across x, every other one lapped over its neighbours (lifted a cloth off the slope,
	-- a cloth wider each side, and slid a cloth down it so no face of it lies in a neighbour's plane), a cap on the ridge
	local wide = r[3] - r[1]
	local n = math.max(1, math.floor(wide / C.panel))
	local pw = wide / n
	for _, yy in { r[2], r[4] } do
		local dy, dz = ym - yy, zr - ze
		local len = math.sqrt(dy * dy + dz * dz)
		local uy, uz = dy / len, dz / len -- up the slope
		local ny, nz = -uz, uy -- off the slope, upward
		if nz < 0 then
			ny, nz = -ny, -nz
		end
		local c = T.cloth
		for k = 1, n do
			local xc = r[1] + (k - 1 / 2) * pw
			if k % 2 == 1 then
				slope(m, "TentRoof", { xc, yy, ze }, { xc, ym, zr }, pw, c, cloth, DECOR)
			else
				local oy, oz = c * (ny - uy), c * (nz - uz)
				slope(
					m,
					"TentRoofLap",
					{ xc, yy + oy, ze + oz },
					{ xc, ym + oy, zr + oz },
					pw + 2 * c,
					c,
					cloth2,
					DECOR
				)
			end
		end
	end
	W.box(m, "TentRidgeCap", r[1], ym - C.cap / 2, zr, r[3], ym + C.cap / 2, zr + T.cloth, cloth2, DECOR)
	-- the back flap and the side flaps hang inside the posts (their outer faces on the posts' inner faces), the side
	-- flaps from the valance's back face to the back flap's inner face; one side rolled up under a valance
	local p0, p1 = r[1] + T.post, r[3] - T.post
	local b0, b1 = Y(depth - T.post - T.cloth, depth - T.post)
	W.box(m, "TentFlap", p0, b0, ze - T.flap, p1, b1, ze, cloth, DECOR)
	local s0, s1 = Y(T.post + T.cloth, depth - T.post - T.cloth)
	local rolled = i % 2 == 0 and p0 or p1 - T.cloth
	for _, x in { p0, p1 - T.cloth } do
		if x == rolled then
			W.box(m, "TentValance", x, s0, ze - T.valance, x + T.cloth, s1, ze, cloth, DECOR)
			local xr, zroll = x + T.cloth / 2, ze - T.valance - C.roll
			Kit.tube(m, "TentRoll", xr, s0, GZ + zroll, xr, s1, GZ + zroll, C.roll, cloth, DECOR)
		else
			W.box(m, "TentFlap", x, s0, ze - T.flap, x + T.cloth, s1, ze, cloth, DECOR)
		end
	end
	local v0, v1 = Y(T.post, T.post + T.cloth)
	W.box(m, "TentValance", p0, v0, ze - T.valance, p1, v1, ze, cloth, DECOR)
	-- the name board under the valance at the front, and the valance's scallops either side of it, every other one
	local Bd = PD.board
	local xm = (r[1] + r[3]) / 2
	local d0, d1 = Y(T.post, T.post + Bd.t)
	local board = W.box(
		m,
		"StallBoard",
		xm - Bd.w / 2,
		d0,
		ze - T.valance - Bd.h,
		xm + Bd.w / 2,
		d1,
		ze - T.valance,
		F.Blade,
		DECOR
	)
	lettering(board, sideFace, PD.stall_names[(i - 1) % #PD.stall_names + 1], Bd.pps, Bd.text)
	for k = 0, math.floor((p1 - p0) / C.scallop) - 1, 2 do
		local x0 = p0 + k * C.scallop
		local x1 = x0 + C.scallop
		if x1 <= xm - Bd.w / 2 or x0 >= xm + Bd.w / 2 then
			W.box(m, "TentScallop", x0, v0, ze - T.valance - C.drop, x1, v1, ze - T.valance, cloth2, DECOR)
		end
	end
	-- the counter
	local x0, x1 = p0, p1
	local y0, y1 = Y(T.post, T.post + S.counter_d)
	local zc = zs + S.counter_h
	W.box(m, "StallCounter", x0, y0, zs, x1, y1, zc - KD.TOP_T, P.Walnut)
	W.box(m, "StallTop", x0, y0, zc - KD.TOP_T, x1, y1, zc, P.Stainless)
	local cy = (y0 + y1) / 2
	local pr = S.counter_d / 2 - KD.TOP_T -- the pot's radius: inside the counter's depth
	local fittings = {
		function(x: number)
			W.box(
				m,
				"Griddle",
				x - S.counter_d / 2,
				y0 + KD.TOP_T,
				zc,
				x + S.counter_d / 2,
				y1 - KD.TOP_T,
				zc + KD.TOP_T,
				P.Grate
			)
		end,
		function(x: number)
			local zp = Props.disc(m, "StallPot", x, cy, GZ + zc, pr, S.counter_d / 2, P.Stainless)
			Props.disc(m, "StallPotLid", x, cy, zp, pr, KD.TOP_T, P.Hood)
		end,
		function(x: number)
			Props.gastronorm(m, x, cy, GZ + zc, 0, FOODS[(i - 1) % #FOODS + 1])
		end,
	}
	for k, x in Props.spread(x0, x1, #fittings) do
		fittings[k](x)
	end
	-- counter stools along its front, facing it
	local back = face == "S" and "N" or "S"
	local nst = math.floor((x1 - x0) / Plan.SEAT_PITCH)
	for _, x in Props.spread(x0, x1, nst) do
		Furniture.stool(
			m,
			"CounterStool",
			x,
			yf - sg * Plan.STOOL_HALF,
			Fitout.FACING[back],
			GZ + zs,
			GZ + zs + Plan.BAR_SEAT_Z,
			"post",
			{ seat = P.CharcoalWool, post = F.Metal }
		)
	end
	-- the bulb on its cord under the ridge, over the counter's back
	local Bu = PD.bulb
	local zb = zr - T.ridge - Bu.cord
	local w2 = KD.STRING_WIRE / 2
	W.box(m, "TentCord", xm - w2, ym - w2, zb, xm + w2, ym + w2, zr - T.ridge, P.Hood, DECOR)
	local bulb = W.boxAt(
		m,
		"TentBulb",
		xm,
		ym,
		zb - KD.STRING_BULB / 2,
		KD.STRING_BULB,
		KD.STRING_BULB,
		KD.STRING_BULB,
		0,
		P.Glow,
		DECOR
	)
	Kit.light(bulb, "StringLight")
	dusk(bulb)
	-- behind the counter: a stack of plastic stools in the back corner on the rolled side, the crates in the other
	local St, Cr = PD.stack, PD.crate
	local inner = depth - T.post - T.cloth -- the back flap's inner face, from the front
	local sx = rolled == p0 and p0 + St.r or p1 - St.r
	local _, syc = Y(inner - St.r, inner - St.r)
	local z = GZ + zs
	for _ = 1, St.n do
		z = Props.disc(m, "StoolStack", sx, syc, z, St.r, St.h, P.Hood)
	end
	local cx0 = rolled == p0 and p1 - T.cloth - Cr.w or p0 + T.cloth
	local c0, c1 = Y(inner - Cr.d, inner)
	for k = 0, Cr.n - 1 do
		local za = zs + k * Cr.h
		W.box(m, "Crate", cx0, c0, za, cx0 + Cr.w, c1, za + Cr.h - Cr.band, P.Oak)
		W.box(m, "CrateBand", cx0, c0, za + Cr.h - Cr.band, cx0 + Cr.w, c1, za + Cr.h, P.Walnut)
	end
	-- the menu tags on the back flap's inner face, their tops at the valance's foot
	local Mn = PD.menu
	local nm = math.floor((p1 - p0 + Mn.gap) / (Mn.w + Mn.gap))
	local t0, t1 = Y(inner - Mn.t, inner)
	for k, x in Props.spread(p0, p1, nm) do
		local tag = W.box(
			m,
			"MenuTag",
			x - Mn.w / 2,
			t0,
			ze - T.valance - Mn.h,
			x + Mn.w / 2,
			t1,
			ze - T.valance,
			F.Blade,
			DECOR
		)
		lettering(tag, sideFace, PD.menu_items[((i - 1) * nm + k - 1) % #PD.menu_items + 1], Mn.pps, Mn.text)
	end
end

-- A strings' wire's height at plan x: a parabola sagging STRING_SAG from its ends at za to its middle.
local function stringZ(x: number, x0: number, x1: number, za: number): number
	local t = (x - (x0 + x1) / 2) / ((x1 - x0) / 2)
	return za - KD.STRING_SAG + KD.STRING_SAG * t * t
end

-- The sunken market: floor, walls, caps, units and their ceilings, the guard round the opening (as built in 5o);
-- a brass line along each cap's pit-side top edge, the floor's joints, the tent stalls, tables with stools, and the
-- strings of bulbs from guard to guard over the pit, its one visible light (on at dusk).
function DistrictMarket.market(B: Sinks)
	local K = G.market
	local name = regionAt(K.floor[1], K.floor[2])
	local m = function()
		return B:sink(name, "Plaza", true)
	end
	local zs = DP.SUNKEN.z
	rect(m(), "MarketFloor", K.floor, zs - D.market.slab, zs, F.Stone)
	for _, w in K.walls do
		rect(m(), "RetainingWall", w, zs, G.unit_ceiling_z, F.Structure)
	end
	local pit = DP.SUNKEN.rect
	for _, c in K.caps do
		rect(m(), "WallCap", c, G.unit_ceiling_z, 0, F.Structure)
		-- the cap's face toward the pit: its south face on the north wall, its north face on the south wall
		local north = (c[2] + c[4]) / 2 > (pit[2] + pit[4]) / 2
		local f = north and c[2] or c[4]
		local o = north and -KD.BRASS_LINE_D or KD.BRASS_LINE_D
		W.box(m(), "CopingBrass", c[1], math.min(f, f + o), -KD.BRASS_LINE, c[3], math.max(f, f + o), 0, P.Brass, DECOR)
	end
	for _, w in K.units do
		rect(m(), "UnitWall", w, zs, G.unit_ceiling_z, F.Structure)
	end
	for _, r in K.ceilings do
		rect(m(), "UnitCeiling", r, G.unit_ceiling_z, ROAD_Z, F.Structure)
	end
	for _, run in K.guards do
		guard(m(), run, 0)
	end
	for _, q in PL.plaza.pit do
		pavingLine(m(), q, zs)
	end
	local Mk = PL.market
	for i, r in Mk.stalls do
		tent(B:sink(name, "PlazaProps", false, true), r, zs, i, Mk.faces[i])
	end
	-- tables: a stainless table with a stool at each side, a bottle, two plates and a banchan dish on it
	local T = PD.table
	local reach = T.side / 2 + T.gap + Plan.STOOL_HALF
	for i, q in Mk.tables do
		local p = B:sink(name, "PlazaProps", false, true)
		local h = T.side / 2
		Fitout.loungeTable(
			p,
			{ q[1] - h, q[2] - h, q[1] + h, q[2] + h },
			GZ + zs,
			GZ + zs + Plan.TABLE_TOP_Z,
			P.Stainless
		)
		for side, v in { N = { 0, 1 }, S = { 0, -1 }, E = { 1, 0 }, W = { -1, 0 } } :: { [string]: { number } } do
			local faces = ({ N = "S", S = "N", E = "W", W = "E" })[side]
			Furniture.stool(
				p,
				"Stool",
				q[1] + v[1] * reach,
				q[2] + v[2] * reach,
				Fitout.FACING[faces],
				GZ + zs,
				GZ + zs + Plan.SEAT_Z,
				"post",
				{ seat = CLOTHS[(i - 1) % #CLOTHS + 1], post = F.Metal }
			)
		end
		local zt = GZ + zs + Plan.TABLE_TOP_Z
		local q4 = T.side / 2 / 2 -- a quarter of the table in from its centre
		Props.bottle(p, q[1], q[2], zt, P.SojuGlass)
		Props.plate(p, q[1] - q4, q[2] - q4, zt)
		Props.plate(p, q[1] + q4, q[2] + q4, zt)
		Props.banchan(p, q[1] + q4, q[2] - q4, zt, FOODS[(i - 1) % #FOODS + 1])
	end
	-- the strings: a wire in STRING_SEGS pieces from a brass eye plate on each guard's rail, bulbs about
	-- STRING_BULB_PITCH apart hanging under it, `lights` of them carrying a StringLight
	local x0, x1 = Mk.span[1], Mk.span[2]
	local za = D.guard_h + KD.STRING_PLATE / 2
	for _, y in Mk.strings do
		local p = B:sink(name, "PlazaProps", false, true)
		local pts = {}
		for k = 0, KD.STRING_SEGS do
			local x = x0 + (x1 - x0) * k / KD.STRING_SEGS
			table.insert(pts, { x, y, stringZ(x, x0, x1, za) })
		end
		W.run(
			p,
			"StringWire",
			pts,
			{ across = KD.STRING_WIRE, depth = KD.STRING_WIRE, normal = { 0, 1, 0 } },
			P.Hood,
			{ decor = true, CastShadow = false }
		)
		local e = KD.STRING_PLATE / 2
		for _, x in { x0, x1 } do
			W.box(
				p,
				"StringPlate",
				x - KD.STRING_PLATE_T / 2,
				y - e,
				D.guard_h,
				x + KD.STRING_PLATE_T / 2,
				y + e,
				D.guard_h + KD.STRING_PLATE,
				P.Brass,
				DECOR
			)
		end
		local n = math.floor((x1 - x0) / KD.STRING_BULB_PITCH)
		local xs = Props.spread(x0, x1, n)
		local every = math.max(1, math.floor(#xs / (PD.strings.lights + 1)))
		for k, x in xs do
			local bulb = W.boxAt(
				p,
				"StringBulb",
				x,
				y,
				stringZ(x, x0, x1, za) - KD.STRING_BULB_DROP,
				KD.STRING_BULB,
				KD.STRING_BULB,
				KD.STRING_BULB,
				0,
				P.Glow,
				{ decor = true, CastShadow = false }
			)
			if k % every == 0 and k < #xs then
				Kit.light(bulb, "StringLight")
			end
			dusk(bulb)
		end
	end
end

-- The transit stop: posts, roof, glass back, bench, route board; under the roof two Glow strips recessed between
-- dark lips (the first carries the stop's Lamp light), on at dusk.
function DistrictMarket.shelter(B: Sinks)
	local r = G.shelter.rect
	local S = D.shelter
	local name = regionAt((r[1] + r[3]) / 2, (r[2] + r[4]) / 2)
	local m = B:sink(name, "Plaza", true)
	local h = S.post / 2
	for _, x in { r[1] + h, r[3] - h } do
		for _, y in { r[2] + h, r[4] - h } do
			W.boxAt(m, "ShelterPost", x, y, (S.h - S.roof_t) / 2, S.post, S.post, S.h - S.roof_t, 0, F.Metal)
		end
	end
	W.box(m, "ShelterRoof", r[1], r[2], S.h - S.roof_t, r[3], r[4], S.h, F.Metal)
	-- the glass back along the walk's back edge, between the posts
	W.box(m, "ShelterGlass", r[1] + S.post, r[4] - S.post, 0, r[3] - S.post, r[4], S.h - S.roof_t, F.Glass)
	local p = B:sink(name, "PlazaProps", false, true)
	-- the bench along the glass, its sitter facing the street (south, away from the glass)
	local seatZ = Plan.SEAT_Z
	local sx0, sx1 = r[1] + S.post, r[3] - S.post
	local sy0, sy1 = r[4] - S.post - D.bench.d, r[4] - S.post
	W.boxAt(
		p,
		"Seat",
		(sx0 + sx1) / 2,
		(sy0 + sy1) / 2,
		seatZ - KD.SEAT_T / 2,
		sx1 - sx0,
		sy1 - sy0,
		KD.SEAT_T,
		Fitout.FACING.S,
		F.Seat,
		{ className = "Seat" }
	)
	-- the route board: an unlit painted panel at the west end, facing the street
	local B_ = S.board
	local board = W.box(
		p,
		"RouteBoard",
		r[1] + S.post,
		r[2] + S.post,
		B_.h / 2,
		r[1] + S.post + B_.w,
		r[2] + S.post + B_.t,
		B_.h / 2 + B_.h,
		F.Blade
	)
	lettering(board, Enum.NormalId.Back, { "달빛 정류장", "MOONLIGHT STOP" }, D.blade.pps, D.blade.text / 2)
	local zr = S.h - S.roof_t
	local g, l = KD.GLOW_W / 2, PD.strip.lip
	local n = PD.strip.shelter
	for k = 1, n do
		local y = r[2] + (r[4] - r[2]) * k / (n + 1)
		local strip = W.box(
			p,
			"ShelterGlow",
			r[1] + S.post,
			y - g,
			zr - KD.DIFFUSER_T,
			r[3] - S.post,
			y + g,
			zr,
			F.LampLens,
			DECOR
		)
		if k == 1 then
			Kit.light(strip, "Lamp")
		end
		dusk(strip)
		for _, s in { -1, 1 } do
			local ya, yb = y + s * g, y + s * (g + l)
			W.box(
				m,
				"ShelterLip",
				r[1] + S.post,
				math.min(ya, yb),
				zr - PD.strip.drop,
				r[3] - S.post,
				math.max(ya, yb),
				zr,
				P.Hood,
				DECOR
			)
		end
	end
end

return table.freeze(DistrictMarket)
