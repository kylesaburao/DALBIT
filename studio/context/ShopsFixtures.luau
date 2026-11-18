--!strict
-- The pieces the shops share (Shops and its siblings): the interior shell (locked), the downlights, packs of goods,
-- wall shelving, glass-door coolers, counters, stools, the window counter, slats, hanging rods and lanterns and the
-- steam off a pot. Each builds into the shop's context (ShopsFrame.Ctx) in its frame.
--
-- Contract:
--   Fixtures.shell(c)                              the floor, linings, skirting and ceiling plate (locked)
--   Fixtures.downlights(c, n, d)                   n ceiling downlights in a row across the shop at depth d
--   Fixtures.packs(c, bx, u0, u1, v0, v1, zb, zt)  packs of goods side by side in a cell, built by bx
--   Fixtures.goods(c, w, u0, u1, v0, v1, zb, zt)   the goods in a cell of wall w
--   Fixtures.shelving(c, w, u0, u1, sh, f, split, fill) -> tops   wall shelving; returns the boards' tops
--   Fixtures.cooler(c, w, u0, u1, fr, split, fill) -> back        a glass-door cooler; returns its glow back
--   Fixtures.counter(c, w, name, u0, u1, v0, v1, top, f, doors)   a counter on a kick (Fitout.counter), with doors
--   Fixtures.stool(c, w, u, v, dir)                a stool (Furniture.stool "post") at (u, v) on wall w, facing dir
--   Fixtures.stools(c, w, u0, u1, v, dir) -> us    stools along a bar front, STOOL_PITCH apart; returns their u
--   Fixtures.windowCounter(c, u0, u1) -> us        a counter along the shopfront glass with its stools
--   Fixtures.frontSpans(c)                         the front wall's spans each side of the door's parked leaves
--   Fixtures.slats(c, w, u0, u1, sl, f)            vertical slats from sl.z up to the ceiling
--   Fixtures.rod(c, a, d, z)                       a hanging rod from the ceiling down to z
--   Fixtures.lantern(c, a, d, lt)                  a square lantern hung under the ceiling, with its ShopLantern light
--   Fixtures.steam(part) -> ParticleEmitter        the steam off a pot's broth (Kit.Motion's stone-pot values)
-- ModuleScript at ServerStorage.DalbitContext.ShopsFixtures. Mirror of studio/context/ShopsFixtures.luau in the project
-- folder.

local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit) :: DalbitBuild.Kit
local Fitout = require(DalbitBuild.Build.Fitout) :: DalbitBuild.Fitout
local Furniture = require(DalbitBuild.Build.Furniture) :: DalbitBuild.Furniture
local Values = require(script.Parent.ShopsValues)
local Frames = require(script.Parent.ShopsFrame)
local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish

type Spec = Frames.Spec
type Finish = Frames.Finish
type Wall = Frames.Wall
type Ctx = Frames.Ctx
type PackBuilder = Frames.PackBuilder
type Filler = Frames.Filler

local Q, X, G, FT, DT, GT, MW, MD, ST, DECOR, GLOW, ALL_DAY, GOODS, DOWNLIGHT, fin, pick, spread =
	Values.Q,
	Values.X,
	Values.G,
	Values.FT,
	Values.DT,
	Values.GT,
	Values.MW,
	Values.MD,
	Values.ST,
	Values.DECOR,
	Values.GLOW,
	Values.ALL_DAY,
	Values.GOODS,
	Values.DOWNLIGHT,
	Values.fin,
	Values.pick,
	Values.spread
local compass, face, yaw, box, wbox, wxy, wrect =
	Frames.compass, Frames.face, Frames.yaw, Frames.box, Frames.wbox, Frames.wxy, Frames.wrect

-- The interior shell (locked): the floor finish over the whole floor, wall linings on the side and back walls (the
-- side linings run the full depth; the back lining butts between them), a skirting round the three walls from shared
-- corner points (Kit.trimRun), and the ceiling plate under the ceiling plane.
local function shell(c: Ctx)
	local I, S = c.I, c.S
	local zf, zc = c.zf, c.zc
	local wall = fin(S.wall)
	Kit.structural(box(c, "ShopFloor", I.a0, I.d0, I.z0, I.a1, I.d1, zf, fin(S.floor)))
	Kit.structural(box(c, "ShopLining", I.a0, I.d0, zf, I.a0 + FT, I.d1, zc, wall))
	Kit.structural(box(c, "ShopLining", I.a1 - FT, I.d0, zf, I.a1, I.d1, zc, wall))
	Kit.structural(box(c, "ShopLining", I.a0 + FT, I.d1 - FT, zf, I.a1 - FT, I.d1, zc, wall))
	Kit.structural(box(c, "ShopCeiling", I.a0, I.d0, zc, I.a1, I.d1, I.z1, fin(S.ceiling)))
	local k = Q.skirting
	local aL, aR, dB = I.a0 + FT + k.t / 2, I.a1 - FT - k.t / 2, I.d1 - FT - k.t / 2
	local z = G + zf + k.h / 2
	local pts = {}
	for _, p in { { aL, I.d0 }, { aL, dB }, { aR, dB }, { aR, I.d0 } } do
		local x, y = c.pt(p[1], p[2])
		table.insert(pts, { x, y, z })
	end
	for _, p in Kit.trimRun(c.m, "ShopSkirting", pts, { 0, 0, 1 }, k.t, k.h, fin(S.skirting or S.wall)) do
		Kit.structural(p)
	end
end

-- n ceiling downlights (Fitout.downlight, Kit.Light.ShopDown) in a row across the shop at depth d
local function downlights(c: Ctx, n: number, d: number)
	local I = c.I
	for _, a in spread(I.a0, I.a1, n) do
		local x, y = c.pt(a, d)
		Kit.dayNight(Fitout.downlight(c.m, x, y, G + c.zc, DOWNLIGHT, "ShopDown"), ALL_DAY)
	end
end

-- the goods in a cell u0..u1 (along a run), v0..v1, standing on zb under zt: X.goods.facings packs side by side, a
-- MULLION apart, each in its own goods colour, Q.fill of the height up to zt and every other one X.goods.low of that
-- (finer than one block a cell). bx(name, u0, v0, z0, u1, v1, z1, finish) builds one.
local function packs(c: Ctx, bx: PackBuilder, u0: number, u1: number, v0: number, v1: number, zb: number, zt: number)
	local g = X.goods
	local pw = (u1 - u0 - MW) / g.facings
	for k = 0, g.facings - 1 do
		local h = (zt - zb) * Q.fill * (k % 2 == 0 and 1 or g.low)
		bx("Goods", u0 + MW + k * pw, v0 + MW, zb, u0 + (k + 1) * pw, v1 - MW, zb + h, pick(c.rng, GOODS))
	end
end

-- the goods (packs) in the cell u0..u1, v0..v1 of wall w, standing on zb under zt
local function goods(c: Ctx, w: Wall, u0: number, u1: number, v0: number, v1: number, zb: number, zt: number)
	packs(c, function(name, a0, b0, z0, a1, b1, z1, f)
		wbox(c, w, name, a0, b0, z0, a1, b1, z1, f, DECOR)
	end, u0, u1, v0, v1, zb, zt)
end

-- Wall shelving against wall w from u0 to u1, sh.d deep and sh.h tall on the floor: an end panel at each end, a kick
-- KICK_H high set back KICK_D, `tiers` boards (the lowest on the kick) and a top board, all between the ends; on each
-- board, sh.bay-wide bays split `split` ways, each cell filled by fill(c, w, u0, u1, v0, v1, zb, zt) (default goods).
-- Returns the boards' tops.
local function shelving(c: Ctx, w: Wall, u0: number, u1: number, sh: Spec, f: Finish, split: number, fill: Filler?)
	local fillCell: Filler = fill or goods
	local z0 = c.zf
	wbox(c, w, "ShelfEnd", u0, 0, z0, u0 + ST, sh.d, z0 + sh.h, f)
	wbox(c, w, "ShelfEnd", u1 - ST, 0, z0, u1, sh.d, z0 + sh.h, f)
	wbox(c, w, "ShelfKick", u0 + ST, 0, z0, u1 - ST, sh.d - D.KICK_D, z0 + D.KICK_H, f)
	wbox(c, w, "ShelfTop", u0 + ST, 0, z0 + sh.h - ST, u1 - ST, sh.d, z0 + sh.h, f)
	local step = (sh.h - D.KICK_H) / sh.tiers
	local bays = math.max(1, math.round((u1 - u0) / sh.bay))
	local tops = {}
	for k = 0, sh.tiers - 1 do
		local zb = z0 + D.KICK_H + k * step
		wbox(c, w, "ShelfBoard", u0 + ST, 0, zb, u1 - ST, sh.d, zb + ST, f)
		table.insert(tops, zb + ST)
		local cells = bays * split
		local cw = (u1 - u0 - 2 * ST) / cells
		for j = 0, cells - 1 do
			local a = u0 + ST + j * cw
			fillCell(c, w, a, a + cw, 0, sh.d, zb + ST, zb + step)
		end
	end
	return tops
end

-- A glass-door cooler against wall w from u0 to u1 (a fridge wall or a flower chiller), fr.d deep and fr.h tall: a
-- plinth fr.plinth high and a head fr.head deep at the top, end panels, a Glow back panel (its ShopCase light shines
-- into the room), doors about fr.door wide between mullions (the ends against the end panels), a glass leaf and a
-- bar handle on each, and fr.tiers - 1 shelves; each door's tier filled by fill (default goods).
local function cooler(c: Ctx, w: Wall, u0: number, u1: number, fr: Spec, split: number, fill: Filler?)
	local fillCell: Filler = fill or goods
	local z0, z1 = c.zf + fr.plinth, c.zf + fr.h - fr.head
	local f = fin(fr.finish)
	wbox(c, w, "CoolerPlinth", u0, 0, c.zf, u1, fr.d, z0, f)
	wbox(c, w, "CoolerHead", u0, 0, z1, u1, fr.d, c.zf + fr.h, f)
	wbox(c, w, "CoolerEnd", u0, 0, z0, u0 + MW, fr.d, z1, f)
	wbox(c, w, "CoolerEnd", u1 - MW, 0, z0, u1, fr.d, z1, f)
	local back = wbox(c, w, "CoolerGlow", u0 + MW, 0, z0, u1 - MW, DT, z1, P.Glow, GLOW)
	Kit.light(back, "ShopCase", face(c, w.room))
	Kit.dayNight(back, ALL_DAY)
	local n = math.max(1, math.round((u1 - u0) / fr.door))
	local e = {}
	for k = 0, n do
		e[k] = u0 + MW / 2 + k * (u1 - u0 - MW) / n
	end
	local vm0, vm1 = fr.d - MD, fr.d
	local vg = fr.d - MD / 2 - GT / 2
	local step = (z1 - z0) / fr.tiers
	for k = 1, fr.tiers - 1 do
		wbox(c, w, "CoolerShelf", u0 + MW, DT, z0 + k * step - ST, u1 - MW, vm0, z0 + k * step, f)
	end
	for k = 0, n - 1 do
		local g0, g1 = e[k] + MW / 2, e[k + 1] - MW / 2
		if k > 0 then
			wbox(c, w, "CoolerMullion", e[k] - MW / 2, vm0, z0, e[k] + MW / 2, vm1, z1, f)
		end
		wbox(c, w, "CoolerDoor", g0, vg, z0, g1, vg + GT, z1, P.Glass)
		local uh = k % 2 == 0 and g1 - MW * 2 or g0 + MW
		wbox(
			c,
			w,
			"CoolerHandle",
			uh,
			vm1,
			(z0 + z1) / 2 - fr.handle / 2,
			uh + MW,
			vm1 + D.HANDLE_D,
			(z0 + z1) / 2 + fr.handle / 2,
			P.Stainless,
			DECOR
		)
		for t = 0, fr.tiers - 1 do
			local zb = z0 + t * step
			local cw = (g1 - g0) / split
			for j = 0, split - 1 do
				fillCell(c, w, g0 + j * cw, g0 + (j + 1) * cw, DT, vm0, zb, zb + step - ST)
			end
		end
	end
	return back
end

-- A counter (Fitout.counter: a body on a kick, its top at `top` above the floor) against wall w from u0 to u1 and
-- v0 to v1, its kick on the side facing the room; with `doors`, undercounter doors in that finish on that side
-- (Fitout.doors, about PANEL_W wide)
local function counter(
	c: Ctx,
	w: Wall,
	name: string,
	u0: number,
	u1: number,
	v0: number,
	v1: number,
	top: number,
	f: Finish,
	doors: Spec?
)
	local side = compass(c, w.room)
	local r = wrect(c, w, u0, v0, u1, v1)
	Fitout.counter(
		c.m,
		name,
		r,
		G + c.zf,
		G + c.zf + top,
		f,
		{ kick = { [side] = true }, fronts = doors and { [side] = true } or nil }
	)
	if doors then
		local alongX = side == "N" or side == "S"
		Fitout.doors(
			c.m,
			name .. "Door",
			r,
			side,
			alongX and r[1] or r[2],
			alongX and r[3] or r[4],
			G + c.zf + D.KICK_H,
			G + c.zf + top - D.TOP_T - D.SEAM_W,
			doors
		)
	end
end

-- a stool (Furniture.stool "post", its Seat at BAR_SEAT_Z) at (u, v) on wall w, facing `dir`
local function stool(c: Ctx, w: Wall, u: number, v: number, dir: string)
	local x, y = wxy(c, w, u, v)
	Furniture.stool(c.m, "Stool", x, y, yaw(c, dir), G + c.zf, G + c.zf + Plan.BAR_SEAT_Z, "post", c.stool)
end

-- stools along a bar front from u0 to u1 at v, STOOL_PITCH apart and centred, facing `dir`; returns their u
local function stools(c: Ctx, w: Wall, u0: number, u1: number, v: number, dir: string)
	local n = math.max(1, math.floor((u1 - u0) / Plan.STOOL_PITCH))
	local us = spread(u0, u1, n)
	for _, u in us do
		stool(c, w, u, v, dir)
	end
	return us
end

-- A counter along the shopfront glass from u0 to u1, Q.window_d deep, its top at COUNTER_Z: the top, a modesty panel
-- under it against the glass and a foot rail, with its stools facing the glass (BAR_STOOL_SET out from its front)
local function windowCounter(c: Ctx, u0: number, u1: number)
	local w = c.walls.front
	local zt = c.zf + Plan.COUNTER_Z
	local f = fin(c.S.window)
	wbox(c, w, "WindowTop", u0, 0, zt - D.TOP_T, u1, Q.window_d, zt, f)
	wbox(c, w, "WindowPanel", u0, 0, c.zf, u1, D.BACK_T, zt - D.TOP_T, f)
	local r = D.FOOT_RAIL / 2
	local x0, y0 = wxy(c, w, u0, D.BACK_T + r)
	local x1, y1 = wxy(c, w, u1, D.BACK_T + r)
	Kit.tube(c.m, "FootRail", x0, y0, G + c.zf + Plan.FOOTREST_Z, x1, y1, G + c.zf + Plan.FOOTREST_Z, r, P.Brass)
	return stools(c, w, u0, u1, Q.window_d + Plan.BAR_STOOL_SET, "-d")
end

-- the span of the front wall each side of the door clear of its parked leaves: {u0, u1} left and right
local function frontSpans(c: Ctx)
	local I, w = c.I, c.walls.front
	local leaf = (I.door[2] - I.door[1]) / 2
	return { w.u0, I.door[1] - leaf }, { I.door[2] + leaf, w.u1 }
end

-- vertical slats on wall w from u0 to u1, from sl.z above the floor up to the ceiling, about sl.pitch apart
local function slats(c: Ctx, w: Wall, u0: number, u1: number, sl: Spec, f: Finish)
	local n = math.max(1, math.floor((u1 - u0) / sl.pitch))
	for _, u in spread(u0, u1, n) do
		wbox(c, w, "Slat", u - sl.w / 2, 0, c.zf + sl.z, u + sl.w / 2, sl.t, c.zc, f)
	end
end

-- a hanging rod (ROD square) at (a, d) from the ceiling down to z
local function rod(c: Ctx, a: number, d: number, z: number)
	local h = D.ROD / 2
	box(c, "HangRod", a - h, d - h, z, a + h, d + h, c.zc, P.Fin, DECOR)
end

-- A square lantern hung at (a, d) lt.drop under the ceiling: its rod, a bronze cap, a cream fabric body lt.w square
-- and lt.h high with its ShopLantern light, and a bronze base
local function lantern(c: Ctx, a: number, d: number, lt: Spec)
	local zt = c.zc - lt.drop
	local h, b = lt.w / 2, lt.w / 2 - lt.inset
	rod(c, a, d, zt)
	box(c, "LanternCap", a - h, d - h, zt - lt.cap, a + h, d + h, zt, P.Fin, DECOR)
	local body = box(c, "Lantern", a - b, d - b, zt - lt.cap - lt.h, a + b, d + b, zt - lt.cap, F.Upholstery, GLOW)
	box(c, "LanternBase", a - h, d - h, zt - lt.h - 2 * lt.cap, a + h, d + h, zt - lt.cap - lt.h, P.Fin, DECOR)
	Kit.light(body, "ShopLantern")
	Kit.dayNight(body, ALL_DAY)
end

-- the steam off a pot's broth (a Kit.cylinder: its Right face looks up): one faint, slow ParticleEmitter with the
-- engine's built-in smoke texture and the house's stone-pot steam values (Kit.Motion), running from the build
local function steam(part: BasePart)
	local M = Kit.Motion
	local e = Instance.new("ParticleEmitter")
	e.Name = "Steam"
	e.Texture = D.HAZE_TEXTURE
	e.EmissionDirection = Enum.NormalId.Right
	e.Rate = M.SteamRate
	e.Lifetime = NumberRange.new(M.SteamLife)
	e.Speed = NumberRange.new(M.SteamSpeed)
	e.Size = NumberSequence.new(M.SteamSize, 2 * M.SteamSize)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1 / 2, M.SteamTransparency),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Parent = part
	return e
end

return table.freeze({
	shell = shell,
	downlights = downlights,
	packs = packs,
	goods = goods,
	shelving = shelving,
	cooler = cooler,
	counter = counter,
	stool = stool,
	stools = stools,
	windowCounter = windowCounter,
	frontSpans = frontSpans,
	slats = slats,
	rod = rod,
	lantern = lantern,
	steam = steam,
})
