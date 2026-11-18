--!strict
-- The tea shop (Shops.build's interior for DETAIL_SHOPS' "tea shop"):
-- A timber counter on the left wall before a tea wall of shelved jars; low tables (soban) with floor cushions; a hanji
-- screen (Fitout.screen, kumiko) between the counter and the tables; a window garden behind the glass either side of
-- the door; oak slats on the right wall; a lantern over the counter and two downlights.
-- The shop's interior is the one function Shops.build calls after the shell: its fittings, goods and furniture in the
-- shop's frame (ShopsFrame), from DistrictPlan.DETAIL_SHOPS' kind table (c.S); the lights are tagged lit all day
-- (Kit.dayNight, Kit.Atmosphere.DayNight.allDay).
--
-- Contract:
--   Tea.build(c)   builds the shop's interior into c.m; c is the shop's context (ShopsFrame.Ctx, made by Shops.build)
-- ModuleScript at ServerStorage.DalbitContext.ShopsTea. Mirror of studio/context/ShopsTea.luau in the project folder.

local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit) :: DalbitBuild.Kit
local Fitout = require(DalbitBuild.Build.Fitout) :: DalbitBuild.Fitout
local Props = require(DalbitBuild.Build.Props) :: DalbitBuild.Props
local Values = require(script.Parent.ShopsValues)
local Frames = require(script.Parent.ShopsFrame)
local Fixtures = require(script.Parent.ShopsFixtures)
local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish

type Ctx = Frames.Ctx

local Q, G, FT, MW, DECOR, fin, fins, pick, spread =
	Values.Q, Values.G, Values.FT, Values.MW, Values.DECOR, Values.fin, Values.fins, Values.pick, Values.spread
local yaw, wbox, wxy, wrect, wcyl = Frames.yaw, Frames.wbox, Frames.wxy, Frames.wrect, Frames.wcyl
local downlights, shelving, counter, frontSpans, slats, lantern =
	Fixtures.downlights, Fixtures.shelving, Fixtures.counter, Fixtures.frontSpans, Fixtures.slats, Fixtures.lantern

local function build(c: Ctx)
	local I, S, W = c.I, c.S, c.walls
	local L = W.left
	local k = c.counter
	local t0, t1, tv = k.u0, k.u1, k.v0
	local wood = fin(S.counter)
	-- the tea wall: jars on shelves behind the counter
	shelving(c, L, t0, t1, S.shelf, wood, S.jars, function(cc, w, u0, u1, v0, v1, zb, zt)
		local r = math.min(u1 - u0, v1 - v0) / 2 - MW
		local x, y = wxy(cc, w, (u0 + u1) / 2, (v0 + v1) / 2)
		Props.onggi(cc.m, x, y, G + zb, r, (zt - zb) * Q.fill, pick(cc.rng, fins(S.jar_finishes)))
	end)
	counter(c, L, "TeaCounter", t0, t1, tv, tv + Q.counter_d, Plan.COUNTER_Z, wood)
	-- a tea set on the counter: a tray, a pot and cups
	local zt = c.zf + Plan.COUNTER_Z
	local ts = S.teaset
	local um = (t0 + t1) / 2
	local vm = tv + Q.counter_d / 2
	wbox(
		c,
		L,
		"TeaTray",
		um - ts.tray / 2,
		vm - ts.tray / 2,
		zt,
		um + ts.tray / 2,
		vm + ts.tray / 2,
		zt + ts.t,
		P.Walnut,
		DECOR
	)
	wcyl(c, L, "TeaPot", um, vm, zt + ts.t, zt + ts.t + ts.pot_h, ts.pot_r, P.Ceramic, DECOR)
	for _, u in spread(um - ts.tray / 2, um + ts.tray / 2, ts.cups) do
		wcyl(
			c,
			L,
			"TeaCup",
			u,
			vm + ts.tray / 2 - ts.cup_r - MW,
			zt + ts.t,
			zt + ts.t + ts.cup_h,
			ts.cup_r,
			P.Ceramic,
			DECOR
		)
	end
	local la, ld = L.pt(um, vm) -- over the counter, out of the low ceiling's walkway
	lantern(c, la, ld, Q.lantern)
	-- the hanji screen across the shop's depth, an aisle out from the counter
	local sa = I.a0 + FT + tv + Q.counter_d + Q.aisle
	local x0, y0 = c.pt(sa, t0)
	local x1, y1 = c.pt(sa, t1)
	local axis = x0 == x1 and "y" or "x"
	if axis == "y" then
		Fitout.screen(
			c.m,
			"Hanji",
			"y",
			math.min(y0, y1),
			math.max(y0, y1),
			x0,
			G + c.zf,
			G + c.zf + S.screen_h,
			{ kumiko = F.ScreenFrame }
		)
	else
		Fitout.screen(
			c.m,
			"Hanji",
			"x",
			math.min(x0, x1),
			math.max(x0, x1),
			y0,
			G + c.zf,
			G + c.zf + S.screen_h,
			{ kumiko = F.ScreenFrame }
		)
	end
	-- low tables (soban) in a row along d beyond the screen, each with two floor cushions on each long side
	local tb = S.table
	local am = (sa + Q.aisle / 2 + I.a1 - FT) / 2
	local cushion = { seat = fin(S.cushion), piping = F.HwaPiping, tassel = P.Brass }
	local lowTop = { field = P.Walnut, border = P.Walnut, inlay = P.Oak, frame = P.Walnut }
	local dLo, dHi = I.d0 + Q.aisle, I.d1 - FT
	for _, d in spread(dLo, dHi, S.tables) do
		local r = { am - tb.d / 2, d - tb.w / 2, am + tb.d / 2, d + tb.w / 2 }
		local xa, ya = c.pt(r[1], r[2])
		local xb, yb = c.pt(r[3], r[4])
		Fitout.soban(c.m, { math.min(xa, xb), math.min(ya, yb), math.max(xa, xb), math.max(ya, yb) }, G + c.zf, lowTop)
		local off = tb.d / 2 + Plan.FLOOR_CUSHION / 2 + tb.gap
		local zTop = c.zf + Plan.SOBAN_Z + Plan.TABLE_TOP_T
		for _, s in { -1, 1 } do
			-- two cushions a side, a cushion and the gap apart, so their corner tassels stay clear of each other
			for _, dd in { d - (Plan.FLOOR_CUSHION + tb.gap) / 2, d + (Plan.FLOOR_CUSHION + tb.gap) / 2 } do
				local x, y = c.pt(am + s * off, dd)
				Fitout.floorCushion(c.m, x, y, yaw(c, s < 0 and "+a" or "-a"), G + c.zf, cushion)
				-- a cup at the seat on the table's top
				local xc, yc = c.pt(am + s * (tb.d / 2 - ts.cup_r * 2), dd)
				Kit.cylinder(c.m, "TeaCup", xc, yc, G + zTop, G + zTop + ts.cup_h, ts.cup_r, P.Ceramic, DECOR)
			end
		end
		local x, y = c.pt(am, d)
		Kit.cylinder(c.m, "TeaPot", x, y, G + zTop, G + zTop + ts.pot_h, ts.pot_r, P.Ceramic, DECOR)
	end
	-- the window garden either side of the door: a planter box with moss, stones and small shrubs
	local gd = S.garden
	local F_ = W.front
	for _, span in { frontSpans(c) } do
		local u0, u1 = span[1], span[2]
		local zs = Fitout.planter(
			c.m,
			wrect(c, F_, u0, 0, u1, gd.d),
			G + c.zf,
			{ box = P.Walnut, lip = P.Oak, soil = P.Bark }
		) - G
		wbox(
			c,
			F_,
			"Moss",
			u0 + D.PLANTER_WALL,
			D.PLANTER_WALL,
			zs,
			u1 - D.PLANTER_WALL,
			gd.d - D.PLANTER_WALL,
			zs + gd.moss,
			P.Lawn,
			DECOR
		)
		for i, u in spread(u0 + gd.d, u1 - gd.d, gd.plants) do
			local v = gd.d / 2
			if i % 2 == 0 then
				wbox(
					c,
					F_,
					"GardenStone",
					u - gd.stone,
					v - gd.stone / 2,
					zs,
					u + gd.stone,
					v + gd.stone / 2,
					zs + gd.stone,
					pick(c.rng, { P.Stone, P.BlackStone }),
					DECOR
				)
			else
				wbox(
					c,
					F_,
					"ShrubStem",
					u - MW / 2,
					v - MW / 2,
					zs,
					u + MW / 2,
					v + MW / 2,
					zs + gd.shrub,
					P.Bark,
					DECOR
				)
				wbox(
					c,
					F_,
					"Shrub",
					u - gd.leaf,
					v - gd.leaf,
					zs + gd.shrub - gd.leaf,
					u + gd.leaf,
					v + gd.leaf,
					zs + gd.shrub + gd.leaf,
					P.Foliage,
					DECOR
				)
			end
		end
	end
	-- oak slats on the right wall above a wainscot
	slats(c, W.right, W.right.u0, W.right.u1, S.slats, P.Oak)
	downlights(c, Q.down, (dLo + dHi) / 2)
end

return table.freeze({
	build = build,
})
