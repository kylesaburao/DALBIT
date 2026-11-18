--!strict
-- The bookshop (Shops.build's interior for DETAIL_SHOPS' "bookshop"):
-- Tall walnut shelves of book spines on the back and left walls (Fitout.wallShelves) with a rolling ladder on the
-- back run; a reading nook with a wing armchair, a side table and a lantern in the front right corner; a counter
-- with its till on the right wall; a display table of books laid flat in the middle.
-- The shop's interior is the one function Shops.build calls after the shell: its fittings, goods and furniture in the
-- shop's frame (ShopsFrame), from DistrictPlan.DETAIL_SHOPS' kind table (c.S); the lights are tagged lit all day
-- (Kit.dayNight, Kit.Atmosphere.DayNight.allDay).
--
-- Contract:
--   Books.build(c)   builds the shop's interior into c.m; c is the shop's context (ShopsFrame.Ctx, made by Shops.build)
-- ModuleScript at ServerStorage.DalbitContext.ShopsBooks. Mirror of studio/context/ShopsBooks.luau in the project folder.

local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit) :: DalbitBuild.Kit
local Fitout = require(DalbitBuild.Build.Fitout) :: DalbitBuild.Fitout
local Values = require(script.Parent.ShopsValues)
local Frames = require(script.Parent.ShopsFrame)
local Fixtures = require(script.Parent.ShopsFixtures)
local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish

type Spec = Frames.Spec
type Wall = Frames.Wall
type Ctx = Frames.Ctx

local Q, G, FT, MW, ST, DECOR, fin, spread =
	Values.Q, Values.G, Values.FT, Values.MW, Values.ST, Values.DECOR, Values.fin, Values.spread
local compass, box, wbox, wxy = Frames.compass, Frames.box, Frames.wbox, Frames.wxy
local downlights, counter, frontSpans, lantern =
	Fixtures.downlights, Fixtures.counter, Fixtures.frontSpans, Fixtures.lantern

local function build(c: Ctx)
	local I, S, W = c.I, c.S, c.walls
	local frame_ = { frame = fin(S.shelves), board = fin(S.shelves) }
	local tones = F.Books
	local bk = S.books
	-- spines on one shelf level of a Fitout.wallShelves run: varied widths, heights and tones, from alternate ends
	local function spines(axis: string, c0: number, out: number, lv: Spec)
		local b, i = lv.b0 + MW, 0
		local zmax = math.min(bk.h[2], D.WALL_SHELF_STEP - ST - MW)
		while true do
			local wdt = c.rng:NextNumber(bk.w[1], bk.w[2])
			if b + wdt > lv.b1 - MW or i >= bk.n then
				break
			end
			local h = c.rng:NextNumber(bk.h[1], zmax)
			local v0, v1 = c0 + out * (lv.depth - MW - D.BOOK_D), c0 + out * (lv.depth - MW)
			v0, v1 = math.min(v0, v1), math.max(v0, v1)
			if axis == "x" then
				Kit.box(c.m, "Book", b, v0, lv.z, b + wdt, v1, lv.z + h, tones[c.rng:NextInteger(1, #tones)], DECOR)
			else
				Kit.box(c.m, "Book", v0, b, lv.z, v1, b + wdt, lv.z + h, tones[c.rng:NextInteger(1, #tones)], DECOR)
			end
			b += wdt + bk.gap
			i += 1
		end
	end
	-- a shelf run on wall w from u0 to u1 (its plan axis, wall plane and the direction into the room from w); ladder:
	-- {u0, u1} along w for a rolling ladder's rail on its front
	local function run(w: Wall, u0: number, u1: number, ladder: { number }?)
		local xa, ya = wxy(c, w, u0, 0)
		local xb, yb = wxy(c, w, u1, 0)
		local xi, yi = wxy(c, w, u0, 1)
		local axis = ya == yb and "x" or "y"
		local lo, hi =
			axis == "x" and math.min(xa, xb) or math.min(ya, yb), axis == "x" and math.max(xa, xb) or math.max(ya, yb)
		local c0 = axis == "x" and ya or xa
		local out = axis == "x" and (yi > ya and 1 or -1) or (xi > xa and 1 or -1)
		local levels = Fitout.wallShelves(c.m, axis, lo, hi, c0, out, G + c.zf, G + c.zf + S.shelf_h, frame_, {
			depth = S.shelf_d,
			bay = S.bay,
		})
		for _, lv in levels do
			spines(axis, c0, out, lv)
		end
		if ladder then
			-- the ladder's rail between ladder[1] and ladder[2] along the run (Fitout.ladder), on the shelves' front
			local pa, pb = { wxy(c, w, ladder[1], S.shelf_d) }, { wxy(c, w, ladder[2], S.shelf_d) }
			local k = axis == "x" and 1 or 2
			local r0, r1 = math.min(pa[k], pb[k]), math.max(pa[k], pb[k])
			Fitout.ladder(
				c.m,
				axis,
				r0,
				r1,
				(r0 + r1) / 2,
				c0 + out * S.shelf_d,
				out,
				G + c.zf,
				G + c.zf + S.shelf_h,
				{ frame = frame_.frame, trim = P.Brass }
			)
		end
	end
	-- the back run's ladder rail stops a bracket clear of the left run's front (its brackets' tops would share the
	-- left run's top face) and of the right wall's lining
	local rr = D.LEDGE_RAIL_R
	run(W.back, W.back.u0, W.back.u1, { W.back.u0 + S.shelf_d + rr + D.COPLANAR_SET, W.back.u1 - rr })
	run(W.left, I.d0 + Q.aisle, I.d1 - FT - S.shelf_d)
	-- the counter on the right wall, the staff's strip behind it; a till and a stack of books on it
	local R = W.right
	local k = c.counter
	local t0, t1 = k.u0, k.u1
	counter(c, R, "BookCounter", t0, t1, k.v0, k.v1, Plan.COUNTER_Z, fin(S.shelves))
	local zt = c.zf + Plan.COUNTER_Z
	local tl = S.till
	local um = (t0 + t1) / 2
	wbox(c, R, "Till", um - tl.w / 2, k.v0 + MW, zt, um + tl.w / 2, k.v0 + MW + tl.d, zt + tl.base, P.Hood)
	wbox(
		c,
		R,
		"TillScreen",
		um - tl.w / 2,
		k.v0 + MW,
		zt + tl.base,
		um + tl.w / 2,
		k.v0 + MW + MW,
		zt + tl.base + tl.screen,
		P.Hood
	)
	-- the display table: a top on a plinth with stacks of books laid flat on it
	local dt = S.display
	local am = (I.a0 + FT + S.shelf_d + Q.aisle + I.a1 - FT - k.v1 - Q.aisle) / 2
	local dm = (I.d0 + Q.aisle + I.d1 - FT - S.shelf_d - Q.aisle) / 2
	local ztop = c.zf + Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T
	box(
		c,
		"DisplayTop",
		am - dt.w / 2,
		dm - dt.d / 2,
		ztop - Plan.TABLE_TOP_T,
		am + dt.w / 2,
		dm + dt.d / 2,
		ztop,
		fin(S.shelves)
	)
	box(
		c,
		"DisplayPlinth",
		am - dt.w / 2 + dt.inset,
		dm - dt.d / 2 + dt.inset,
		c.zf,
		am + dt.w / 2 - dt.inset,
		dm + dt.d / 2 - dt.inset,
		ztop - Plan.TABLE_TOP_T,
		fin(S.shelves)
	)
	local cols = math.max(1, math.floor(dt.w / dt.pitch))
	for _, a in spread(am - dt.w / 2, am + dt.w / 2, cols) do
		for _, d in spread(dm - dt.d / 2, dm + dt.d / 2, 2) do
			local z = ztop
			for _ = 1, dt.stack do
				local t = c.rng:NextNumber(dt.t[1], dt.t[2])
				box(
					c,
					"FlatBook",
					a - dt.book[1] / 2,
					d - dt.book[2] / 2,
					z,
					a + dt.book[1] / 2,
					d + dt.book[2] / 2,
					z + t,
					tones[c.rng:NextInteger(1, #tones)],
					DECOR
				)
				z += t
			end
		end
	end
	-- the reading nook in the front right corner: a wing armchair facing into the shop, a side table and a lantern
	local nk = S.nook
	local spans = { frontSpans(c) }
	local na0 = spans[2][1] + Q.aisle / 2
	local na1 = math.min(spans[2][2], na0 + Plan.CLUB_CHAIR_HALF * 2)
	local nd0 = I.d0 + nk.set
	local rect = { na0, nd0, na1, nd0 + Plan.CLUB_CHAIR_HALF * 2 }
	local xa, ya = c.pt(rect[1], rect[2])
	local xb, yb = c.pt(rect[3], rect[4])
	local chair = Instance.new("Model")
	chair.Name = "ReadingChair"
	Fitout.loungeChair(
		chair,
		{ math.min(xa, xb), math.min(ya, yb), math.max(xa, xb), math.max(ya, yb) },
		compass(c, "-d"),
		G + c.zf,
		G + c.zf + Plan.SEAT_Z,
		G + c.zf + D.NOOK_WING_H,
		{ frame = F.LowerSeat, seat = F.NookLeather, piping = F.HwaPiping, trim = F.HwaTrim, throw = F.HwaThrow },
		{ shape = "wing", seatD = D.CLUB_SEAT_D, throw = true }
	)
	chair.Parent = c.m
	local sa = na0 - nk.table - MW
	local zs = c.zf + D.SIDEBOARD_H
	box(c, "SideTable", sa, nd0, zs - ST, sa + nk.table, nd0 + nk.table, zs, P.Walnut)
	box(
		c,
		"SideTableLeg",
		sa + nk.table / 2 - MW,
		nd0 + nk.table / 2 - MW,
		c.zf,
		sa + nk.table / 2 + MW,
		nd0 + nk.table / 2 + MW,
		zs - ST,
		P.Walnut
	)
	box(c, "SideTableBase", sa, nd0, c.zf, sa + nk.table, nd0 + nk.table, c.zf + ST, P.Walnut)
	lantern(c, sa + nk.table / 2, nd0 + nk.table / 2, Q.lantern)
	downlights(c, Q.down, dm)
end

return table.freeze({
	build = build,
})
