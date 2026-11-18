--!strict
-- The phone repair (Shops.build's interior for DETAIL_SHOPS' "phone repair"):
-- A glass display counter across the shop (devices on two levels inside, a glow strip under its top), the staff's
-- strip behind it and a workbench on the back wall (a mat, tools, an opened phone, parts bins on a shelf, a bench
-- lamp, a stool); a wall of phone cases on the right wall; two waiting stools by the left wall.
-- The shop's interior is the one function Shops.build calls after the shell: its fittings, goods and furniture in the
-- shop's frame (ShopsFrame), from DistrictPlan.DETAIL_SHOPS' kind table (c.S); the lights are tagged lit all day
-- (Kit.dayNight, Kit.Atmosphere.DayNight.allDay).
--
-- Contract:
--   Phone.build(c)   builds the shop's interior into c.m; c is the shop's context (ShopsFrame.Ctx, made by Shops.build)
-- ModuleScript at ServerStorage.DalbitContext.ShopsPhone. Mirror of studio/context/ShopsPhone.luau in the project folder.

local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit) :: DalbitBuild.Kit
local Values = require(script.Parent.ShopsValues)
local Frames = require(script.Parent.ShopsFrame)
local Fixtures = require(script.Parent.ShopsFixtures)
local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail

type Ctx = Frames.Ctx

local Q, FT, DT, GT, MW, ST, DECOR, GLOW, ALL_DAY, fin, fins, pick, spread =
	Values.Q,
	Values.FT,
	Values.DT,
	Values.GT,
	Values.MW,
	Values.ST,
	Values.DECOR,
	Values.GLOW,
	Values.ALL_DAY,
	Values.fin,
	Values.fins,
	Values.pick,
	Values.spread
local wbox, wcyl = Frames.wbox, Frames.wcyl
local downlights, counter, stool = Fixtures.downlights, Fixtures.counter, Fixtures.stool

local function build(c: Ctx)
	local I, S, W = c.I, c.S, c.walls
	local B = W.back
	local ink = P.Hood
	-- the workbench on the back wall: a counter at COUNTER_Z with a stool, its tools, the lamp and a bins shelf over it
	local wb = S.bench
	local b0, b1 = B.u0 + wb.start, B.u0 + wb.start + wb.len
	counter(c, B, "Workbench", b0, b1, 0, Q.counter_d, Plan.COUNTER_Z, fin(S.counter))
	local zt = c.zf + Plan.COUNTER_Z
	local bm = (b0 + b1) / 2
	wbox(
		c,
		B,
		"WorkMat",
		bm - wb.mat[1] / 2,
		Q.counter_d - wb.mat[2] - MW,
		zt,
		bm + wb.mat[1] / 2,
		Q.counter_d - MW,
		zt + DT,
		P.Charcoal,
		DECOR
	)
	wbox(
		c,
		B,
		"OpenPhone",
		bm - wb.phone[1] / 2,
		Q.counter_d - wb.mat[2] / 2 - wb.phone[2] / 2,
		zt + DT,
		bm + wb.phone[1] / 2,
		Q.counter_d - wb.mat[2] / 2 + wb.phone[2] / 2,
		zt + DT + wb.phone[3],
		P.Fin,
		DECOR
	)
	local sx = bm + wb.phone[1] / 2 + MW -- its screen, lifted off, beside it
	wbox(
		c,
		B,
		"PhoneScreen",
		sx,
		Q.counter_d - wb.mat[2] / 2 - wb.phone[2] / 2,
		zt + DT,
		sx + wb.phone[1],
		Q.counter_d - wb.mat[2] / 2 + wb.phone[2] / 2,
		zt + DT + wb.phone[3] / 2,
		ink,
		DECOR
	)
	for i, u in spread(bm - wb.mat[1] / 2, bm - wb.phone[1], wb.tools) do
		wbox(
			c,
			B,
			i % 2 == 0 and "Tweezers" or "Screwdriver",
			u - MW / 4,
			Q.counter_d - wb.mat[2] + MW,
			zt + DT,
			u + MW / 4,
			Q.counter_d - wb.mat[2] + MW + wb.tool,
			zt + DT + MW / 2,
			i % 2 == 0 and P.Stainless or P.Brass,
			DECOR
		)
	end
	for _, u in spread(b0, bm - wb.mat[1] / 2, wb.trays) do
		wbox(
			c,
			B,
			"PartsTray",
			u - wb.tray / 2,
			MW,
			zt,
			u + wb.tray / 2,
			MW + wb.tray,
			zt + wb.tray / 2,
			P.Charcoal,
			DECOR
		)
	end
	-- the bench lamp: a base, an upright, an arm over the mat and its head with the ShopTask light
	local lp = S.lamp
	local lu = bm + wb.mat[1] / 2 + lp.base
	wcyl(c, B, "LampBase", lu, lp.base, zt, zt + ST, lp.base, P.Hood, DECOR)
	wbox(
		c,
		B,
		"LampPost",
		lu - MW / 2,
		lp.base - MW / 2,
		zt + ST,
		lu + MW / 2,
		lp.base + MW / 2,
		zt + lp.h,
		P.Hood,
		DECOR
	)
	wbox(c, B, "LampArm", bm, lp.base - MW / 2, zt + lp.h - MW, lu + MW / 2, lp.base + MW / 2, zt + lp.h, P.Hood, DECOR)
	local head = wbox(
		c,
		B,
		"LampHead",
		bm - lp.head / 2,
		lp.base - lp.head / 2,
		zt + lp.h - MW - lp.head / 2,
		bm + lp.head / 2,
		lp.base + lp.head / 2,
		zt + lp.h - MW,
		P.Hood,
		DECOR
	)
	Kit.light(head, "ShopTask")
	Kit.dayNight(head, ALL_DAY)
	-- the parts bins over the bench: a shelf of small drawers
	local pb = S.bins
	local zb = zt + pb.z
	wbox(c, B, "BinShelf", b0, 0, zb - ST, b1, pb.d, zb, fin(S.counter))
	for row = 0, pb.rows - 1 do
		local z = zb + row * pb.h
		for _, u in spread(b0, b1, pb.cols) do
			local w = (b1 - b0) / pb.cols
			wbox(
				c,
				B,
				"Bin",
				u - w / 2 + MW / 2,
				0,
				z,
				u + w / 2 - MW / 2,
				pb.d,
				z + pb.h - MW / 2,
				pick(c.rng, fins(pb.finishes)),
				DECOR
			)
		end
	end
	stool(c, B, bm, Q.counter_d + Plan.BAR_STOOL_SET, "+d")
	-- the glass counter across the shop (the keeper's counter, DistrictPlan.KEEPERS): the staff's strip between it and
	-- the bench's stool
	local gc = S.case
	local k = c.counter
	local v0, v1, c0, c1 = k.v0, k.v1, k.u0, k.u1
	local zc = c.zf + gc.h
	wbox(c, B, "CaseBase", c0, v0, c.zf, c1, v1, c.zf + gc.base, fin(S.counter))
	wbox(c, B, "CaseTop", c0, v0, zc - GT, c1, v1, zc, P.Glass)
	wbox(c, B, "CaseFront", c0, v1 - GT, c.zf + gc.base, c1, v1, zc - GT, P.Glass)
	wbox(c, B, "CaseBack", c0, v0, c.zf + gc.base, c1, v0 + GT, zc - GT, P.Glass)
	wbox(c, B, "CaseEnd", c0, v0 + GT, c.zf + gc.base, c0 + GT, v1 - GT, zc - GT, P.Glass)
	wbox(c, B, "CaseEnd", c1 - GT, v0 + GT, c.zf + gc.base, c1, v1 - GT, zc - GT, P.Glass)
	local zs = c.zf + (gc.base + gc.h) / 2
	wbox(c, B, "CaseShelf", c0 + GT, v0 + GT, zs - GT, c1 - GT, v1 - GT, zs, P.Glass)
	Kit.dayNight(
		wbox(c, B, "CaseGlow", c0 + GT, v0 + GT, zc - GT - DT, c1 - GT, v0 + GT + D.GLOW_W, zc - GT, P.Glow, GLOW),
		ALL_DAY
	)
	-- devices on both levels: a phone lying on a small stand, its screen up
	local dv = S.device
	local n = math.max(1, math.floor((c1 - c0) / dv.pitch))
	for _, z in { c.zf + gc.base, zs } do
		for _, u in spread(c0, c1, n) do
			for _, vm in spread(v0, v1, dv.rows) do
				wbox(
					c,
					B,
					"DeviceStand",
					u - dv.w / 2,
					vm - dv.l / 2,
					z,
					u + dv.w / 2,
					vm + dv.l / 2,
					z + dv.stand,
					P.Stainless,
					DECOR
				)
				wbox(
					c,
					B,
					"Device",
					u - dv.w / 2 + MW / 2,
					vm - dv.l / 2 + MW / 2,
					z + dv.stand,
					u + dv.w / 2 - MW / 2,
					vm + dv.l / 2 - MW / 2,
					z + dv.stand + dv.t,
					pick(c.rng, fins(dv.finishes)),
					DECOR
				)
			end
		end
	end
	-- the wall of cases on the right wall: a board with rows of cases on pegs
	local R = W.right
	local cs = S.cases
	local u0, u1 = I.d0 + Q.aisle / 2, I.d1 - FT - Q.counter_d - Q.aisle / 2
	wbox(c, R, "CaseWall", u0, 0, c.zf + cs.z0, u1, cs.board, c.zf + cs.z1, fin(S.counter))
	local cols = math.max(1, math.floor((u1 - u0) / cs.pitch))
	local rows = math.max(1, math.floor((cs.z1 - cs.z0) / cs.row))
	for row = 0, rows - 1 do
		local z = c.zf + cs.z0 + row * cs.row + (cs.row - cs.h) / 2
		for _, u in spread(u0, u1, cols) do
			wbox(
				c,
				R,
				"PhoneCase",
				u - cs.w / 2,
				cs.board,
				z,
				u + cs.w / 2,
				cs.board + cs.t,
				z + cs.h,
				pick(c.rng, fins(cs.finishes)),
				DECOR
			)
		end
	end
	-- two waiting stools by the left wall
	local L = W.left
	for _, u in spread(I.d0, I.d1 - FT - v1, S.waiting) do
		stool(c, L, u, Plan.STOOL_HALF + MW, "+a")
	end
	downlights(c, Q.down, (I.d0 + I.d1) / 2)
end

return table.freeze({
	build = build,
})
