--!strict
-- The noodle bar (Shops.build's interior for DETAIL_SHOPS' "noodle bar"):
-- An open kitchen along the back wall (the range with its pots, steam over one, the hood with a glow strip, prep trays,
-- a ladle rail and a noodle rack), a long counter with a raised pass facing it and stools, place settings,
-- painted menu boards hung over the pass, walnut slats on the side walls and three lanterns over the counter.
-- The shop's interior is the one function Shops.build calls after the shell: its fittings, goods and furniture in the
-- shop's frame (ShopsFrame), from DistrictPlan.DETAIL_SHOPS' kind table (c.S); the lights are tagged lit all day
-- (Kit.dayNight, Kit.Atmosphere.DayNight.allDay).
--
-- Contract:
--   Noodle.build(c)   builds the shop's interior into c.m; c is the shop's context (ShopsFrame.Ctx, made by Shops.build)
-- ModuleScript at ServerStorage.DalbitContext.ShopsNoodle. Mirror of studio/context/ShopsNoodle.luau in the project folder.

local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit) :: DalbitBuild.Kit
local Props = require(DalbitBuild.Build.Props) :: DalbitBuild.Props
local Values = require(script.Parent.ShopsValues)
local Frames = require(script.Parent.ShopsFrame)
local Signs = require(script.Parent.ShopsSign)
local Fixtures = require(script.Parent.ShopsFixtures)
local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail

type Ctx = Frames.Ctx

local Q, X, SIGN, G, DT, MW, ST, DECOR, GLOW, ALL_DAY, fin, fins, pick, spread =
	Values.Q,
	Values.X,
	Values.SIGN,
	Values.G,
	Values.DT,
	Values.MW,
	Values.ST,
	Values.DECOR,
	Values.GLOW,
	Values.ALL_DAY,
	Values.fin,
	Values.fins,
	Values.pick,
	Values.spread
local face, heading, wbox, wxy, wcyl = Frames.face, Frames.heading, Frames.wbox, Frames.wxy, Frames.wcyl
local lettering = Signs.lettering
local counter, stools, frontSpans, slats, lantern, steam =
	Fixtures.counter, Fixtures.stools, Fixtures.frontSpans, Fixtures.slats, Fixtures.lantern, Fixtures.steam

local function build(c: Ctx)
	local S, W = c.S, c.walls
	local B = W.back
	local zt = c.zf + Plan.COUNTER_Z
	local steel = P.Stainless
	-- the range: a counter on the back wall with undercounter doors, burner plates and pots on its left part
	counter(c, B, "Range", B.u0, B.u1, 0, Q.counter_d, Plan.COUNTER_Z, steel, steel)
	local pots = spread(B.u0, B.u0 + (B.u1 - B.u0) / 2, S.pots.n)
	for i, u in pots do
		local pt = S.pots
		wcyl(c, B, "Burner", u, Q.counter_d / 2, zt, zt + MW, pt.r + MW, P.Grate, DECOR)
		wcyl(c, B, "Pot", u, Q.counter_d / 2, zt + MW, zt + MW + pt.h, pt.r, steel, DECOR)
		local broth = wcyl(
			c,
			B,
			"Broth",
			u,
			Q.counter_d / 2,
			zt + MW + pt.h - pt.broth - ST,
			zt + MW + pt.h - pt.broth,
			pt.r - MW,
			fin(S.broth),
			DECOR
		)
		if i == (#pots + 1) // 2 then
			steam(broth)
		end
	end
	-- prep on the right part: gastronorm trays of toppings, a board and knife, a utensil crock
	local u2 = (B.u0 + B.u1) / 2
	local preps = spread(u2, B.u1, S.preps)
	for i, u in preps do
		local x, y = wxy(c, B, u, Q.counter_d / 2)
		if i == #preps then
			Props.crock(c.m, x, y, G + zt)
		elseif i == #preps - 1 then
			Props.board(c.m, x, y, G + zt, heading(c, B.along))
			Props.knife(c.m, x, y, G + zt + D.BOARD_T, heading(c, B.along))
		else
			Props.gastronorm(c.m, x, y, G + zt, heading(c, B.along), pick(c.rng, fins(S.toppings)))
		end
	end
	-- the hood over the range up to the ceiling, its glow strip along its underside (the kitchen's own light)
	local hd = S.hood
	-- matte black, as HWA's hoods: a face this large in Metal mirrors the sky indoors (the TestPlace2 captures)
	wbox(c, B, "Hood", B.u0, 0, c.zf + hd.z, B.u1, hd.d, c.zc, fin(X.hood))
	Kit.dayNight(
		wbox(
			c,
			B,
			"HoodGlow",
			B.u0 + MW,
			hd.d - MW - D.GLOW_W,
			c.zf + hd.z - DT,
			B.u1 - MW,
			hd.d - MW,
			c.zf + hd.z,
			P.Glow,
			GLOW
		),
		ALL_DAY
	)
	-- grease filters along the hood's underside behind the glow strip, about PANEL_W each
	local nf = math.max(1, math.round((B.u1 - B.u0) / D.PANEL_W))
	local fw = (B.u1 - B.u0 - 2 * MW) / nf
	for k = 0, nf - 1 do
		local u = B.u0 + MW + k * fw
		wbox(
			c,
			B,
			"HoodFilter",
			u + D.SEAM_W / 2,
			MW,
			c.zf + hd.z - DT,
			u + fw - D.SEAM_W / 2,
			hd.d - 2 * MW - D.GLOW_W,
			c.zf + hd.z,
			P.Grate,
			DECOR
		)
	end
	-- a ladle rail along the hood's front with ladles hung on it
	local lr = S.ladles
	local r = D.LEDGE_RAIL_R
	local zr = c.zf + hd.z - lr.drop
	local xa, ya = wxy(c, B, B.u0 + lr.start, hd.d + r)
	local xb, yb = wxy(c, B, B.u0 + lr.start + lr.len, hd.d + r)
	Kit.tube(c.m, "LadleRail", xa, ya, G + zr, xb, yb, G + zr, r, steel, DECOR)
	for _, u in spread(B.u0 + lr.start, B.u0 + lr.start + lr.len, lr.n) do
		wbox(c, B, "LadleHandle", u - r, hd.d, zr - lr.handle, u + r, hd.d + 2 * r, zr + r, steel, DECOR)
		wcyl(c, B, "Ladle", u, hd.d + r, zr - lr.handle - lr.bowl, zr - lr.handle, lr.bowl, steel, DECOR)
	end
	-- a noodle rack (two posts, a rail, hanks of noodles) at the kitchen aisle's right end, past the pots and prep
	local nr = S.rack
	local kv = (Q.counter_d + S.kitchen) / 2 -- the kitchen aisle's middle
	local ra0 = B.u1 - nr.len
	for _, u in { ra0, ra0 + nr.len } do
		wbox(c, B, "RackPost", u - MW / 2, kv - MW / 2, c.zf, u + MW / 2, kv + MW / 2, c.zf + nr.h, P.Walnut)
	end
	wbox(
		c,
		B,
		"RackRail",
		ra0 + MW / 2,
		kv - MW / 2,
		c.zf + nr.h - MW,
		ra0 + nr.len - MW / 2,
		kv + MW / 2,
		c.zf + nr.h,
		P.Walnut
	)
	for _, u in spread(ra0 + MW, ra0 + nr.len - MW, nr.hanks) do
		wbox(
			c,
			B,
			"Noodles",
			u - nr.hank / 2,
			kv - nr.hank / 2,
			c.zf + nr.h - MW - nr.drop,
			u + nr.hank / 2,
			kv + nr.hank / 2,
			c.zf + nr.h - MW,
			fin(S.noodles),
			DECOR
		)
	end
	-- the long counter: its kitchen face S.kitchen from the back wall, a raised pass on its kitchen side, its customer
	-- end a staff gap short of the left wall (the way into the kitchen), stools facing the kitchen
	local k = c.counter
	local v0, v1, c0 = k.v0, k.v1, k.u0
	counter(c, B, "Bar", c0, B.u1, v0, v1, Plan.COUNTER_Z, fin(S.counter))
	wbox(c, B, "Pass", c0, v0, zt, B.u1, v0 + S.ledge.d, zt + S.ledge.h, fin(S.counter))
	local fr = D.FOOT_RAIL / 2
	local xf0, yf0 = wxy(c, B, c0, v1 + fr)
	local xf1, yf1 = wxy(c, B, B.u1, v1 + fr)
	Kit.tube(c.m, "FootRail", xf0, yf0, G + c.zf + Plan.FOOTREST_Z, xf1, yf1, G + c.zf + Plan.FOOTREST_Z, fr, P.Brass)
	local seats = stools(c, B, c0, B.u1, v1 + Plan.BAR_STOOL_SET, "+d")
	-- a place setting at each seat: a utensil box, a water cup and a served bowl; a napkin box and
	-- a sauce trio between every other pair of seats; bowls on the pass
	local vs = v1 - S.setting
	for i, u in seats do
		local x, y = wxy(c, B, u, vs)
		Props.utensilBox(c.m, x, y, G + zt, heading(c, B.along))
		local xc, yc = wxy(c, B, u + S.cup, vs)
		Props.waterCup(c.m, xc, yc, G + zt)
		-- a served bowl of noodles with chopsticks across it on the other side of the utensil box
		local xw, yw = wxy(c, B, u - S.cup, vs)
		local zb = Props.footed(c.m, "NoodleBowl", xw, yw, G + zt, D.BOWL_R, D.BOWL_H, P.Ceramic)
		Props.disc(c.m, "Noodles", xw, yw, zb - D.FOOT_H, D.BOWL_R - D.FOOT_INSET, D.FOOT_H, fin(S.noodles))
		Props.chopsticks(c.m, xw, yw, zb, heading(c, B.along))
		if i % 2 == 0 then
			local xn, yn = wxy(c, B, u - Plan.STOOL_PITCH / 2, vs)
			Props.napkinBox(c.m, xn, yn, G + zt, heading(c, B.along))
			local xs, ys = wxy(c, B, u - Plan.STOOL_PITCH / 2, vs - S.setting)
			Props.sauceTrio(c.m, xs, ys, G + zt, heading(c, B.along))
		end
		local xb2, yb2 = wxy(c, B, u, v0 + S.ledge.d / 2)
		Props.bowlStack(c.m, xb2, yb2, G + zt + S.ledge.h)
	end
	-- menu boards hung over the pass, facing the seats: painted panels, Korean over English
	local mb = S.menu
	local zm = c.zc - mb.drop
	local vm = v0 + S.ledge.d / 2
	for i, u in spread(c0, B.u1, #mb.items) do
		for _, s in { -1, 1 } do
			local xr, yr = wxy(c, B, u + s * (mb.w / 2 - MW), vm)
			local h = D.ROD / 2
			Kit.box(c.m, "HangRod", xr - h, yr - h, G + zm, xr + h, yr + h, G + c.zc, P.Fin, DECOR)
		end
		local board = wbox(
			c,
			B,
			"MenuBoard",
			u - mb.w / 2,
			vm - mb.t / 2,
			zm - mb.h,
			u + mb.w / 2,
			vm + mb.t / 2,
			zm,
			fin(S.menu_finish),
			DECOR
		)
		local item = mb.items[i]
		lettering(board, face(c, B.room), { { item[1], SIGN.kr }, { item[2], SIGN.en } }, P.Walnut[2])
	end
	-- walnut slats on both side walls above a wainscot, and three lanterns over the counter
	for _, w in { W.left, W.right } do
		slats(c, w, w.u0, w.u1 - math.max(Q.counter_d, hd.d), S.slats, P.Walnut)
	end
	for _, u in spread(c0, B.u1, S.lanterns) do
		local a, d = B.pt(u, v1) -- over the bar's front edge, clear of the menu boards
		lantern(c, a, d, Q.lantern)
	end
	-- a noren over the way into the kitchen: a rod from the left wall's slats to the bar's end at the door head, fabric
	-- panels
	local nr2 = S.noren
	local zd = c.zf + Plan.DOOR_H
	local n0 = B.u0 + S.slats.t
	wbox(
		c,
		B,
		"NorenRod",
		n0,
		v0 + Q.counter_d / 2 - D.ROD / 2,
		zd - D.ROD,
		c0,
		v0 + Q.counter_d / 2 + D.ROD / 2,
		zd,
		P.Fin,
		DECOR
	)
	local pw = (c0 - n0) / nr2.panels
	for ni = 0, nr2.panels - 1 do
		local u = n0 + ni * pw
		wbox(
			c,
			B,
			"Noren",
			u + D.SEAM_W / 2,
			v0 + Q.counter_d / 2 - D.FABRIC_T / 2,
			zd - D.ROD - nr2.h,
			u + pw - D.SEAM_W / 2,
			v0 + Q.counter_d / 2 + D.FABRIC_T / 2,
			zd - D.ROD,
			fin(nr2.finish),
			DECOR
		)
	end
	-- onggi jars along the glass left of the door
	local left = frontSpans(c)
	local og = S.onggi
	for i, u in spread(left[1], left[2], og.n) do
		local x, y = wxy(c, W.front, u, og.r + MW)
		Props.onggi(
			c.m,
			x,
			y,
			G + c.zf,
			og.r * (i % 2 == 0 and D.ONGGI_SMALL or 1),
			og.h * (i % 2 == 0 and D.ONGGI_SMALL or 1)
		)
	end
end

return table.freeze({
	build = build,
})
