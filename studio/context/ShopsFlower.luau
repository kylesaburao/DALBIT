--!strict
-- The flower shop (Shops.build's interior for DETAIL_SHOPS' "flower shop"):
-- Tiered stands of buckets of blooms on both side walls, a chiller of bloom buckets on the back wall, a work table in
-- the middle, a counter with a till by the back wall, plants hung from the ceiling.
-- The shop's interior is the one function Shops.build calls after the shell: its fittings, goods and furniture in the
-- shop's frame (ShopsFrame), from DistrictPlan.DETAIL_SHOPS' kind table (c.S); the lights are tagged lit all day
-- (Kit.dayNight, Kit.Atmosphere.DayNight.allDay).
--
-- Contract:
--   Flower.build(c)   builds the shop's interior into c.m; c is the shop's context (ShopsFrame.Ctx, made by Shops.build)
-- ModuleScript at ServerStorage.DalbitContext.ShopsFlower. Mirror of studio/context/ShopsFlower.luau in the project folder.

local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit) :: DalbitBuild.Kit
local Props = require(DalbitBuild.Build.Props) :: DalbitBuild.Props
local Context = require(script.Parent.Context)
local Values = require(script.Parent.ShopsValues)
local Frames = require(script.Parent.ShopsFrame)
local Fixtures = require(script.Parent.ShopsFixtures)
local Plan, P, D, F, CF = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish, Context.Finish

type Ctx = Frames.Ctx

local Q, G, FT, MW, ST, DECOR, fin, pick, spread =
	Values.Q, Values.G, Values.FT, Values.MW, Values.ST, Values.DECOR, Values.fin, Values.pick, Values.spread
local heading, box, wbox, wcyl = Frames.heading, Frames.box, Frames.wbox, Frames.wcyl
local downlights, cooler, counter, rod = Fixtures.downlights, Fixtures.cooler, Fixtures.counter, Fixtures.rod

local function build(c: Ctx)
	local I, S, W = c.I, c.S, c.walls
	local blooms = {}
	for _, n in S.blooms do
		table.insert(blooms, CF[n] or P[n] or F[n] or fin(S.bloom_fallback))
	end
	-- a bucket of blooms at (u, v) on wall w on zb: the bucket, a stem bunch and two bloom heads
	local bk = S.bucket
	local function bucket(cc, w, u, v, zb)
		wcyl(cc, w, "Bucket", u, v, zb, zb + bk.h, bk.r, P.Stainless, DECOR)
		wbox(
			cc,
			w,
			"Stems",
			u - bk.stems / 2,
			v - bk.stems / 2,
			zb + bk.h,
			u + bk.stems / 2,
			v + bk.stems / 2,
			zb + bk.h + bk.stem_h,
			P.Greens,
			DECOR
		)
		local colour = pick(cc.rng, blooms)
		for _, s in { -1, 1 } do
			local o = s * bk.bloom / 2
			wbox(
				cc,
				w,
				"Bloom",
				u + o - bk.bloom / 2,
				v - o - bk.bloom / 2,
				zb + bk.h + bk.stem_h,
				u + o + bk.bloom / 2,
				v - o + bk.bloom / 2,
				zb + bk.h + bk.stem_h + bk.bloom,
				colour,
				DECOR
			)
		end
	end
	-- the tiered stands: on each side wall, S.tiers steps rising toward the wall, each a riser and a tread, buckets on
	-- every tread
	local ts = S.stand
	local wood = fin(S.counter)
	for _, w in { W.left, W.right } do
		local u0, u1 = I.d0 + Q.aisle, w.u1
		for k = 0, ts.tiers - 1 do
			-- step k, a tread deep from k treads out, rising from the floor to (tiers - k) rises: highest at the wall
			local zt = c.zf + (ts.tiers - k) * ts.rise
			wbox(c, w, "StandStep", u0, k * ts.tread, c.zf, u1, (k + 1) * ts.tread, zt, wood)
			for _, u in spread(u0, u1, math.max(1, math.floor((u1 - u0) / ts.pitch))) do
				bucket(c, w, u, (k + 1 / 2) * ts.tread, zt)
			end
		end
		-- a brass kick plate along the lowest step's front
		wbox(
			c,
			w,
			"StandKick",
			u0,
			ts.tiers * ts.tread,
			c.zf,
			u1,
			ts.tiers * ts.tread + D.BRASS_LINE_D,
			c.zf + D.KICK_H,
			P.Brass,
			DECOR
		)
	end
	-- the chiller on the back wall, half an aisle left of the counter (an aisle from the left wall's stand)
	local B = W.back
	local ch = S.chiller
	local k = c.counter
	local cu1 = k.u0 - Q.aisle / 2
	local cu0 = cu1 - ch.len
	cooler(c, B, cu0, cu1, ch, ch.split, function(cc, w, u0, u1, v0, v1, zb, zt)
		local r = math.min(u1 - u0, v1 - v0) / 2 - MW
		local u, v = (u0 + u1) / 2, (v0 + v1) / 2
		wcyl(cc, w, "Bucket", u, v, zb, zb + (zt - zb) * Q.fill / 2, r, P.Stainless, DECOR)
		wbox(
			cc,
			w,
			"Bloom",
			u - r,
			v - r,
			zb + (zt - zb) * Q.fill / 2,
			u + r,
			v + r,
			zb + (zt - zb) * Q.fill,
			pick(cc.rng, blooms),
			DECOR
		)
	end)
	-- the counter with its till right of the chiller, the staff's strip against the back wall
	local k0, k1 = k.u0, k.u1
	counter(c, B, "FloristCounter", k0, k1, k.v0, k.v1, Plan.COUNTER_Z, wood)
	local zt = c.zf + Plan.COUNTER_Z
	local tl = S.till
	local km = (k0 + k1) / 2
	wbox(c, B, "Till", km - tl.w / 2, k.v0 + MW, zt, km + tl.w / 2, k.v0 + MW + tl.d, zt + tl.base, P.Hood)
	wbox(
		c,
		B,
		"TillScreen",
		km - tl.w / 2,
		k.v0 + MW,
		zt + tl.base,
		km + tl.w / 2,
		k.v0 + MW + MW,
		zt + tl.base + tl.screen,
		P.Hood
	)
	-- the work table in the middle: a top on four legs, a shelf under it, a paper roll, scissors and a bouquet in hand
	local wt = S.table
	local am, dm = (I.a0 + I.a1) / 2, (I.d0 + Q.aisle + I.d1 - FT - ch.d - Q.aisle) / 2
	local ztop = c.zf + Plan.COUNTER_Z
	box(c, "WorkTop", am - wt.w / 2, dm - wt.d / 2, ztop - D.TOP_T, am + wt.w / 2, dm + wt.d / 2, ztop, wood)
	for _, sa in { -1, 1 } do
		for _, sd in { -1, 1 } do
			local a, d = am + sa * (wt.w / 2 - wt.leg), dm + sd * (wt.d / 2 - wt.leg)
			box(
				c,
				"WorkLeg",
				a - wt.leg / 2,
				d - wt.leg / 2,
				c.zf,
				a + wt.leg / 2,
				d + wt.leg / 2,
				ztop - D.TOP_T,
				wood
			)
		end
	end
	-- the shelf's edges COPLANAR_SET inside the legs' outer faces, so no face is shared
	local sw, sd = wt.w / 2 - wt.leg / 2 - D.COPLANAR_SET, wt.d / 2 - wt.leg / 2 - D.COPLANAR_SET
	box(c, "WorkShelf", am - sw, dm - sd, c.zf + wt.shelf - ST, am + sw, dm + sd, c.zf + wt.shelf, wood)
	local xr0, yr0 = c.pt(am - wt.w / 2 + wt.leg, dm - wt.d / 2 + wt.roll)
	local xr1, yr1 = c.pt(am + wt.w / 2 - wt.leg, dm - wt.d / 2 + wt.roll)
	Kit.tube(c.m, "PaperRoll", xr0, yr0, G + ztop + wt.roll, xr1, yr1, G + ztop + wt.roll, wt.roll, F.Upholstery, DECOR)
	local xs, ys = c.pt(am + wt.w / 4, dm + wt.d / 4)
	Props.scissors(c.m, xs, ys, G + ztop, heading(c, "+a"))
	for i, a in spread(am - wt.w / 2 + wt.leg, am, S.bouquet) do
		box(c, "BouquetStem", a - MW / 2, dm - wt.d / 4, ztop, a + MW / 2, dm + wt.d / 4, ztop + MW, P.Greens, DECOR)
		box(
			c,
			"Bloom",
			a - bk.bloom / 2,
			dm + wt.d / 4,
			ztop,
			a + bk.bloom / 2,
			dm + wt.d / 4 + bk.bloom,
			ztop + bk.bloom,
			blooms[(i - 1) % #blooms + 1],
			DECOR
		)
	end
	-- plants hung from the ceiling over the aisles: a rod, a pot and trailing foliage
	local hp = S.hanging
	for _, a in spread(I.a0, I.a1, hp.n) do
		local d = I.d0 + Q.aisle / 2
		local zp = c.zc - hp.drop
		rod(c, a, d, zp)
		local x, y = c.pt(a, d)
		Kit.cylinder(c.m, "HangingPot", x, y, G + zp - hp.pot, G + zp, hp.pot / 2, P.Ceramic, DECOR)
		box(
			c,
			"Trailing",
			a - hp.pot / 2,
			d - hp.pot / 2,
			zp - hp.pot - hp.trail,
			a + hp.pot / 2,
			d + hp.pot / 2,
			zp - hp.pot,
			P.Foliage,
			DECOR
		)
		box(
			c,
			"Trailing",
			a - hp.pot / 2 - MW,
			d - MW,
			zp - hp.pot - hp.trail / 2,
			a - hp.pot / 2,
			d + MW,
			zp,
			P.Foliage,
			DECOR
		)
	end
	downlights(c, Q.down, dm)
end

return table.freeze({
	build = build,
})
