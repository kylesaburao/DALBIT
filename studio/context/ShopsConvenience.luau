--!strict
-- The convenience store (Shops.build's interior for DETAIL_SHOPS' "convenience store"):
-- A fridge wall across the back; a ramen station bar with stools along the left wall; the till counter with the staff's
-- strip and a goods wall along the right wall; gondolas between, an aisle apart; a window counter with stools left of
-- the door; aisle signs hung over the gondolas.
-- The shop's interior is the one function Shops.build calls after the shell: its fittings, goods and furniture in the
-- shop's frame (ShopsFrame), from DistrictPlan.DETAIL_SHOPS' kind table (c.S); the lights are tagged lit all day
-- (Kit.dayNight, Kit.Atmosphere.DayNight.allDay).
--
-- Contract:
--   Convenience.build(c)   builds the shop's interior into c.m; c is the shop's context (ShopsFrame.Ctx, made by Shops.build)
-- ModuleScript at ServerStorage.DalbitContext.ShopsConvenience. Mirror of studio/context/ShopsConvenience.luau in the project folder.

local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit) :: DalbitBuild.Kit
local Values = require(script.Parent.ShopsValues)
local Frames = require(script.Parent.ShopsFrame)
local Signs = require(script.Parent.ShopsSign)
local Fixtures = require(script.Parent.ShopsFixtures)
local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail

type Ctx = Frames.Ctx

local Q, SIGN, FT, MW, ST, DECOR, fin = Values.Q, Values.SIGN, Values.FT, Values.MW, Values.ST, Values.DECOR, Values.fin
local face, box, wbox = Frames.face, Frames.box, Frames.wbox
local lettering = Signs.lettering
local downlights, packs, goods, shelving, cooler, counter, stools, windowCounter, frontSpans, rod =
	Fixtures.downlights,
	Fixtures.packs,
	Fixtures.goods,
	Fixtures.shelving,
	Fixtures.cooler,
	Fixtures.counter,
	Fixtures.stools,
	Fixtures.windowCounter,
	Fixtures.frontSpans,
	Fixtures.rod

local function build(c: Ctx)
	local I, S, W = c.I, c.S, c.walls
	local fr = S.fridge
	cooler(c, W.back, W.back.u0, W.back.u1, fr, S.split)
	local dFridge = I.d1 - FT - fr.d -- the fridge wall's front
	-- the ramen station: a counter on the left wall, a hot-water dispenser at its back end, cup-noodle shelves over it
	local L = W.left
	local r0, r1 = I.d0 + Q.aisle, dFridge - Q.aisle
	counter(c, L, "RamenCounter", r0, r1, 0, Q.counter_d, Plan.COUNTER_Z, fin(S.counter))
	local zt = c.zf + Plan.COUNTER_Z
	local dp = S.dispenser
	wbox(c, L, "Dispenser", r1 - dp.w, 0, zt, r1, dp.d, zt + dp.h, P.Stainless)
	wbox(c, L, "DispenserTray", r1 - dp.w, dp.d, zt, r1, dp.d + dp.tray, zt + ST, P.Grate, DECOR)
	wbox(
		c,
		L,
		"DispenserTap",
		r1 - dp.w / 2 - MW,
		dp.d,
		zt + dp.tap,
		r1 - dp.w / 2 + MW,
		dp.d + dp.tray,
		zt + dp.tap + MW,
		P.Brass,
		DECOR
	)
	for _, z in S.ramen_shelves do
		local zb = zt + z
		wbox(c, L, "RamenShelf", r0, 0, zb - ST, r1 - dp.w, Q.shelf.d, zb, fin(S.counter))
		local n = math.max(1, math.round((r1 - dp.w - r0) / Q.shelf.bay)) * S.split
		local cw = (r1 - dp.w - r0) / n
		for j = 0, n - 1 do
			goods(c, L, r0 + j * cw, r0 + (j + 1) * cw, 0, Q.shelf.d, zb, zb + S.ramen_gap)
		end
	end
	local ramenStools = stools(c, L, r0, r1 - dp.w, Q.counter_d + Plan.BAR_STOOL_SET, "-a")
	-- the till: a counter on the right wall, the staff's strip behind it and a goods wall against the wall
	local R = W.right
	local k = c.counter
	local t0, t1, tv = k.u0, k.u1, k.v0
	shelving(c, R, t0, t1, Q.shelf, fin(S.counter), S.split)
	counter(c, R, "TillCounter", t0, t1, tv, tv + Q.counter_d, Plan.COUNTER_Z, fin(S.counter))
	local tl = S.till
	local um = (t0 + t1) / 2
	wbox(c, R, "Till", um - tl.w / 2, tv + MW, zt, um + tl.w / 2, tv + MW + tl.d, zt + tl.base, P.Hood)
	wbox(
		c,
		R,
		"TillScreen",
		um - tl.w / 2,
		tv + MW,
		zt + tl.base,
		um + tl.w / 2,
		tv + MW + MW,
		zt + tl.base + tl.screen,
		P.Hood
	)
	wbox(
		c,
		R,
		"CardReader",
		um + tl.w / 2 + MW,
		tv + Q.counter_d - tl.reader - MW,
		zt,
		um + tl.w / 2 + MW + tl.reader,
		tv + Q.counter_d - MW,
		zt + tl.reader / 2,
		P.Fin,
		DECOR
	)
	-- gondolas along a between the ramen stools and the till counter, an aisle from each, spread in depth with equal
	-- aisles between the door's approach and the fridge's
	local g = S.gondola
	local aLo = I.a0 + FT + Q.counter_d + Plan.BAR_STOOL_SET + Plan.STOOL_HALF + Q.aisle
	local aHi = I.a1 - FT - k.v1 - Q.aisle
	local p, q = I.d0 + Q.aisle, dFridge - Q.aisle
	local gap = (q - p - g.n * g.d) / math.max(1, g.n - 1)
	assert(gap >= Q.aisle, "Shops: the convenience store's gondolas leave less than an aisle between them")
	local f = fin(S.counter)
	for gi = 0, g.n - 1 do
		local d0 = p + gi * (g.d + gap)
		local d1 = d0 + g.d
		local dm = (d0 + d1) / 2
		box(c, "GondolaKick", aLo + ST, d0 + D.KICK_D, c.zf, aHi - ST, d1 - D.KICK_D, c.zf + D.KICK_H, f)
		box(c, "GondolaSpine", aLo + ST, dm - ST / 2, c.zf + D.KICK_H, aHi - ST, dm + ST / 2, c.zf + g.h, f)
		box(c, "GondolaEnd", aLo, d0, c.zf, aLo + ST, d1, c.zf + g.h, f)
		box(c, "GondolaEnd", aHi - ST, d0, c.zf, aHi, d1, c.zf + g.h, f)
		local step = (g.h - D.KICK_H) / g.tiers
		local cells = math.max(1, math.round((aHi - aLo) / g.bay)) * S.split
		local cw = (aHi - aLo - 2 * ST) / cells
		for t = 0, g.tiers - 1 do
			local zb = c.zf + D.KICK_H + t * step
			for _, side in { { d0, dm - ST / 2 }, { dm + ST / 2, d1 } } do
				box(c, "GondolaBoard", aLo + ST, side[1], zb, aHi - ST, side[2], zb + ST, f)
				for j = 0, cells - 1 do
					local a = aLo + ST + j * cw
					packs(c, function(name, a0, b0, z0, a1, b1, z1, fn)
						box(c, name, a0, b0, z0, a1, b1, z1, fn, DECOR)
					end, a, a + cw, side[1], side[2], zb + ST, zb + step)
				end
			end
		end
		-- the aisle's sign hung over the gondola's middle: a painted panel, Korean over English on both faces
		local sg = S.sign
		local am = (aLo + aHi) / 2
		local zs = c.zc - sg.drop
		for _, a in { am - sg.w / 2 + MW, am + sg.w / 2 - MW } do
			rod(c, a, dm, zs)
		end
		local panel = box(
			c,
			"AisleSign",
			am - sg.w / 2,
			dm - ST / 2,
			zs - sg.h,
			am + sg.w / 2,
			dm + ST / 2,
			zs,
			P.Charcoal,
			DECOR
		)
		local item = S.aisles[gi + 1]
		for _, dir in { "-d", "+d" } do
			lettering(panel, face(c, dir), { { item[1], SIGN.kr }, { item[2], SIGN.en } }, P.Stone[2])
		end
	end
	-- the window counter left of the door
	local left = frontSpans(c)
	windowCounter(c, left[1], left[2])
	downlights(c, Q.down, (p + q) / 2)
	return ramenStools
end

return table.freeze({
	build = build,
})
