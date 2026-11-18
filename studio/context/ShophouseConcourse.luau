--!strict
-- Dalbit's G lobby hall's concourse (ShophouseHall.hall calls it): the trees in planters, the water channels with
-- stepping cubes and seokdeung, two lounge groups, the coffee counter with stools and its menu, the newsstand, the
-- concierge desk's props and the hanji moon on the core's south face, each in its own chunk flushed into the block.
--
-- Contract:
--   ShophouseConcourse.concourse(parent, m, desk, zc, zbm)   the concourse: the planters into the hall's chunk m, every
--                                                            other piece in its own chunk flushed into parent; desk: the
--                                                            concierge desk's plan rect; zbm: the coffer beams'
--                                                            underside (zc unused)
-- ModuleScript at ServerStorage.DalbitContext.ShophouseConcourse. Mirror of studio/context/ShophouseConcourse.luau in
-- the project folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local Hall = require(BuildRoot.Build.Hall) :: BuildRoot.Hall
local Fitout = require(BuildRoot.Build.Fitout) :: BuildRoot.Fitout
local Furniture = require(BuildRoot.Build.Furniture) :: BuildRoot.Furniture
local Props = require(BuildRoot.Build.Props) :: BuildRoot.Props
local DP = require("./DistrictPlan")
local Parts = require("./ShophouseParts")
local StreetKit = require("./StreetKit")

local Plan = Kit.Plan
local P = Kit.Palette
local D = Kit.Detail
local F = Kit.Finish
local B = DP.DETAIL_BUILDINGS
local X = DP.DETAIL_POLISH -- 5g's polish values (district_plan.py's step 5g SHOPS block)
local XF = X.front
local S = B.sign
local G = DP.GROUND_Z -- the street's world height; every z below is above the street
local MW = D.MULLION
local FT = D.FINISH_T
local ALL_DAY = Kit.Atmosphere.DayNight.allDay -- the lit faces' and lights' OnAt: lit at every hour (Kit.dayNight)
local lettering = Parts.lettering
local OUT = Parts.OUT
local PAINTED_FONT = Parts.PAINTED_FONT

type Rect = Parts.Rect

-- the coffee counter's menu, Korean over English
local MENU = { "커피  차  빵", "COFFEE  TEA  PASTRY" }

local ShophouseConcourse = {}

-- The G hall's concourse (brief 17 answer 5) into the hall's chunk m and the block parent, on the floor G + FT: the
-- trees in planters (the street tree at the hall's scale; the lounges' two Korean maples), the water channels with stepping cubes
-- and seokdeung (the main hall's, on a low kerb), two lounge groups (the main floor's Main/Lounge recipe), the coffee
-- counter with stools and its menu, the newsstand, the concierge desk's props and the hanji moon on the core's south
-- face (Build/Hall's). Everything stays out of the aisle from the lift lobby to the doors (district_plan.py's check).
function ShophouseConcourse.concourse(parent: Instance, m: Instance, desk: Rect, _zc: number, zbm: number)
	local X5 = X.hall
	local zF = G + FT
	-- planters with trees
	local hp = DP.DETAIL_BUILDINGS.hall.planter / 2
	local ST = DP.GROUND.street
	local maple: { [number]: any } = {}
	for k, i in X5.maples do
		maple[i] = ST.hall_maples[k]
	end
	for i, c in X5.planters do
		local zSoil = Fitout.planter(
			m,
			{ c[1] - hp, c[2] - hp, c[1] + hp, c[2] + hp },
			zF,
			{ box = P.BlackStone, lip = P.Brass, soil = P.Bark }
		)
		-- each tree its own chunk (furniture, unlocked), keeping the hall's under the chunk size
		local tm, flush = Kit.chunk("HallTree_" .. i)
		if maple[i] then
			StreetKit.maple(tm, maple[i], zSoil, D.PLANTER_GRASS_DROP)
		else
			StreetKit.tree(tm, c[1], c[2], zSoil, D.TREE_SEED + i, ST.D.tree.hall, ST.hall_crowns[i])
		end
		flush(parent)
	end
	-- water channels on a low kerb (the slab under the hall has no recess), cubes and seokdeung
	local zK = zF + X5.rill
	local zWater = zK + X5.coping.t - Plan.CHANNEL_DROP -- the house's drop under the visible edge: the coping's top
	local hc = X5.cube / 2
	for k, ch in X5.channels do
		local cm, flush = Kit.chunk("WaterChannel_" .. k)
		local cubes: { Rect } = {}
		for _, c in X5.cubes do
			if c[1] > ch[1] and c[1] < ch[3] then
				table.insert(cubes, { c[1] - hc, c[2] - hc, c[1] + hc, c[2] + hc })
			end
		end
		-- the channel stands on the floor: structure, locked, its cubes included; a pale stone coping on its kerb, proud
		-- of the kerb's outer faces, its ring's inner faces on the kerb's
		local Cp = X5.coping
		local o = Cp.over
		Kit.trimRect(cm, "Coping", { ch[1] - o, ch[2] - o, ch[3] + o, ch[4] + o }, zK, zK + Cp.t, D.KERB + o, P.Paving)
		Kit.structural(Fitout.channel(cm, ch, zK, zWater, G, cubes))
		flush(parent)
	end
	for k, c in X5.lanterns do
		local sm, flush = Kit.chunk("Seokdeung_" .. k)
		local _, fire = Hall.seokdeung(sm, c, zK, X5.lantern, zWater - D.WATER_T)
		Kit.dayNight(fire, ALL_DAY)
		flush(parent)
	end
	-- two lounge groups as the main floor's (Build Zones.Main.Lounge): facing sofas across an oak table with a lamp,
	-- on a rug
	local tx = Plan.LOUNGE_TABLE_X
	local tc = (tx[1] + tx[2]) / 2
	local sx = Plan.LOUNGE_SOFA_X
	local backs = { "W", "E" }
	for k, g in X5.lounges do
		local lm, flush = Kit.chunk("LoungeGroup_" .. k)
		local gx, gy = g[1], g[2]
		local h, th = Plan.LOUNGE_SOFA_HALF, Plan.LOUNGE_TABLE_HALF
		for i, q in sx do
			local sofa = Instance.new("Model")
			sofa.Name = "Sofa_" .. backs[i]
			Fitout.sofa(
				sofa,
				{ gx + q[1] - tc, gy - h, gx + q[2] - tc, gy + h },
				backs[i],
				zF,
				zF + Plan.SEAT_Z,
				zF + Plan.LOUNGE_SOFA_H,
				F.MainSeat
			)
			sofa.Parent = lm
		end
		local zTable = zF + Plan.LOUNGE_TABLE_H
		Fitout.loungeTable(lm, { gx + tx[1] - tc, gy - th, gx + tx[2] - tc, gy + th }, zF, zTable)
		Fitout.lamp(lm, gx, gy + th - D.LAMP_INSET, zTable)
		local rug = Instance.new("Model")
		rug.Name = "Rug"
		Fitout.rug(rug, (sx[#sx][2] - sx[1][1]) / 2, zF, { field = F.MainSeat, band = F.Upholstery, line = F.RugLine })
		Fitout.place(rug, gx, gy, 0)
		rug.Parent = lm
		flush(parent)
	end
	-- the coffee counter in the north-west alcove: the back counter with the machine, cups and a crock, the menu over
	-- it, the front counter with a brass foot rail and stools
	local co = X5.coffee
	local km, kflush = Kit.chunk("CoffeeCounter")
	local zt = zF + Plan.COUNTER_Z
	Fitout.counter(km, "CoffeeBack", co.back, zF, zt, P.Walnut, { kick = { S = true } })
	local q = XF.cafe.machine
	local b = co.back
	Kit.box(km, "CoffeeMachine", b[1] + q[1], b[4] - q[2], zt, b[1] + 2 * q[1], b[4], zt + q[3], P.Stainless)
	local ym = (b[2] + b[4]) / 2
	for _, x in Props.spread(b[1] + 2 * q[1], b[3], XF.cafe.cups) do
		Props.waterCup(km, x, ym, zt)
	end
	Props.crock(km, b[1] + q[1] / 2, ym, zt)
	local mw, mh = co.menu[1], co.menu[2]
	local mx = (b[1] + b[3]) / 2
	local zm = zt + Plan.COUNTER_Z
	local menu = Kit.box(km, "Menu", mx - mw / 2, b[4] - S.t, zm, mx + mw / 2, b[4], zm + mh, P.Oak)
	lettering(menu, OUT.S, { { MENU[1], S.kr }, { MENU[2], S.en } }, P.Walnut[2], PAINTED_FONT, false)
	Fitout.counter(km, "CoffeeFront", co.front, zF, zt, P.Walnut, { kick = { S = true } })
	Fitout.footRail(km, co.front, "S", zF + Plan.FOOTREST_Z, P.Brass)
	local fr = co.front
	for i, x in Props.spread(fr[1], fr[3], co.stools) do
		Furniture.stool(
			km,
			"Stool_" .. i,
			x,
			fr[2] - Plan.BAR_STOOL_SET,
			Fitout.FACING.N,
			zF,
			zF + Plan.BAR_SEAT_Z,
			"counter",
			{ seat = F.MainSeat, piping = F.DiningPiping, frame = F.DiningFrame, trim = F.DiningTrim },
			{ back = true, swivel = true }
		)
	end
	kflush(parent)
	-- the newsstand in the north-east alcove: the kiosk counter, a stepped magazine rack on the wall, a stand of
	-- papers in stacks
	local nw = X5.news
	local nm, nflush = Kit.chunk("Newsstand")
	Fitout.block(nm, "Kiosk", nw.kiosk, zF, zt, P.Walnut, { kick = { S = true, W = true, E = true }, brass = "S" })
	local tones = F.Books
	local r = nw.rack
	local dd = (r[4] - r[2]) / nw.tiers
	local k = 0
	for tier = 0, nw.tiers - 1 do
		local y0 = r[2] + tier * dd
		local zs = zF + (tier + 1) * nw.rise
		Kit.box(nm, "RackStep", r[1], y0, zF, r[3], y0 + dd, zs, P.Walnut)
		local n = math.max(1, math.floor((r[3] - r[1]) / D.BOOK_D / 2))
		for _, x in Props.spread(r[1], r[3], n) do
			k += 1
			Kit.box(
				nm,
				"Magazine",
				x - D.BOOK_D / 2 + MW / 2,
				y0 + MW,
				zs,
				x + D.BOOK_D / 2 - MW / 2,
				y0 + 2 * MW,
				zs + nw.rise,
				tones[(k - 1) % #tones + 1],
				{ decor = true }
			)
		end
	end
	local st = nw.stand
	Fitout.block(nm, "PaperStand", st, zF, zF + Plan.TABLE_TOP_Z, P.Walnut, { kick = { S = true, N = true } })
	local n = math.max(1, math.floor((st[3] - st[1]) / D.BOOK_D))
	for _, x in Props.spread(st[1], st[3], n) do
		Props.stack(nw.tiers, zF + Plan.TABLE_TOP_Z, function(z)
			return Props.block(
				nm,
				"Papers",
				x,
				(st[2] + st[4]) / 2,
				z,
				D.BOOK_D - MW,
				st[4] - st[2] - 2 * MW,
				MW,
				0,
				F.Upholstery
			)
		end)
	end
	nflush(parent)
	-- the concierge desk's props: a stainless tray with a celadon vase, a tablet and a brass bell
	local dm, dflush = Kit.chunk("DeskProps")
	local zd = zF + Plan.COUNTER_Z
	local dy = (desk[2] + desk[4]) / 2
	local spots = Props.spread(desk[1], desk[3], X5.props)
	Props.tray(dm, spots[1], dy, zd, D.BOOK_D, D.BOOK_D, 0)
	Props.disc(dm, "Vase", spots[2], dy, zd, D.CUP_R, D.BOTTLE_H, F.Vase)
	Props.block(dm, "Tablet", spots[3], dy, zd, D.BOOK_D, D.BOOK_D / 2, MW / 2, 0, P.Hood)
	Props.disc(
		dm,
		"Bell",
		spots[4],
		dy,
		Props.disc(dm, "BellBase", spots[4], dy, zd, D.CUP_R, MW / 2, P.Brass),
		D.CUP_R / 2,
		MW,
		P.Brass
	)
	dflush(parent)
	-- the backlit hanji field and the moon on the core's south face (Build/Hall), under the coffer beams
	local zTop = G + zbm - X5.moon_gap
	Hall.moonField(parent, zF, zTop, zTop - X5.moon_gap - D.MOON_D)
end

return table.freeze(ShophouseConcourse)
