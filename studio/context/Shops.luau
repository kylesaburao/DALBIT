--!strict
-- Dalbit district shops (phase 5o, step E; 6c1): the seven enterable shop interiors (DistrictPlan.SHOPS, the user's
-- round 2 Q8 and 6c-design decision 27): a convenience store, a tea shop in the sunken market, a noodle bar, a flower
-- shop, a bookshop and a phone repair, each about 300 parts, and the MOONLIGHT boutique in the sunken market by the G
-- hall door. Shophouse.shop builds each shop's shell and shopfront and calls
-- Shops.build(parent, shop, inner) for its interior. Dimensions come from DistrictPlan.DETAIL_SHOPS
-- (district_plan.py's step E block); seat heights from Plan; finishes from Kit.Palette, Kit.Finish and
-- Context.Finish; furniture, shelving, the ladder, the screen, cushions, downlights and props from DalbitBuild's
-- Furniture, Fitout and Props, read-only. The interior shell (the floor finish, the wall linings, the skirting and
-- the ceiling) is locked (Kit.structural); fittings, goods, furniture and lights are not. The lights and the glow
-- strips are tagged lit all day (Kit.dayNight, Kit.Atmosphere.DayNight.allDay).
-- Mirror of studio/context/Shops.luau in the project folder.
local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit) :: DalbitBuild.Kit
local Fitout = require(DalbitBuild.Build.Fitout) :: DalbitBuild.Fitout
local Furniture = require(DalbitBuild.Build.Furniture) :: DalbitBuild.Furniture
local Props = require(DalbitBuild.Build.Props) :: DalbitBuild.Props
local Context = require(script.Parent.Context)
local DP = require(script.Parent.DistrictPlan)
local Plan, P, D, F, CF = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish, Context.Finish
local CollectionService = game:GetService("CollectionService")

local Shops = {}

-- A shop's own tables (Q.kinds[kind], its fittings and levels) differ by kind, so a Spec is read by name.
type Spec = { [string]: any }
type Finish = { [string]: any }
type Opts = { [string]: any }
type Rect = { number }
type Frame = (number, number) -> (number, number)
-- the interior volume Shophouse.shop gives Shops.build (Shops.build's header)
type Inner = { a0: number, a1: number, d0: number, d1: number, z0: number, z1: number, door: { number }, zd: number }
-- a wall frame: u along it between u0 and u1, v out from its inside face into the room
type Wall = { u0: number, u1: number, room: string, along: string, pt: Frame }
-- what box and the direction helpers need of a context: the model, the frame and the frontage
type Placement = { m: Instance, pt: Frame, front: string }
type Ctx = {
	m: Instance,
	pt: Frame,
	front: string,
	I: Inner,
	S: Spec,
	zf: number,
	zc: number,
	rng: Random,
	stool: { seat: Finish, post: Finish },
	counter: Spec,
	walls: { [string]: Wall },
}
type PackBuilder = (string, number, number, number, number, number, number, Finish) -> ()
type Filler = (Ctx, Wall, number, number, number, number, number, number) -> ()

local Q = DP.DETAIL_SHOPS
local X = DP.DETAIL_POLISH.shop -- 5g's polish of the shops (district_plan.py's step 5g SHOPS block)
local SIGN = DP.DETAIL_BUILDINGS.sign -- the district's lettering values (pixels per stud, line shares, margin)
local G = DP.GROUND_Z -- the street's world height; every z below is above the street
local FT, DT, GT, MW, MD = D.FINISH_T, D.DIFFUSER_T, D.GLASS_T, D.MULLION, D.MULLION_D
local ST = D.WALL_SHELF_T
local DECOR = { decor = true, CastShadow = false }
local GLOW = { decor = true, CastShadow = false }
local ALL_DAY = Kit.Atmosphere.DayNight.allDay -- the lights' and glow strips' OnAt: lit at every hour

-- finishes by name: a Kit palette entry, a Kit finish, a Context finish or one the boutique composes
-- (Kit.Profile.Display.Finish)
local DF = Kit.Profile.Display.Finish
local function fin(name: string)
	local f = P[name] or F[name] or CF[name] or DF[name]
	assert(f, "Shops: no finish " .. tostring(name))
	return f
end
local function fins(names: { string })
	local out = {}
	for _, n in names do
		table.insert(out, fin(n))
	end
	return out
end
local GOODS = fins(Q.goods)
local DOWNLIGHT = { ring = P.Hood, glow = P.Glow }

local function pick(rng: Random, list: { any })
	return list[rng:NextInteger(1, #list)]
end

-- Centres of n equal cells spanning u0..u1 (Props.spread)
local spread = Props.spread

-- ---------------------------------------------------------------- frame
-- A shop's frame on plan rect r (Shophouse's): a along its street face (left to right seen from the street), d inward
-- from the face, z above the street. Directions "+a", "-a", "+d", "-d" name a compass side per frontage; FACE gives
-- an unturned part's face looking that way.
local COMPASS = {
	S = { ["+a"] = "E", ["-a"] = "W", ["+d"] = "N", ["-d"] = "S" },
	N = { ["+a"] = "W", ["-a"] = "E", ["+d"] = "S", ["-d"] = "N" },
	W = { ["+a"] = "S", ["-a"] = "N", ["+d"] = "E", ["-d"] = "W" },
	E = { ["+a"] = "N", ["-a"] = "S", ["+d"] = "W", ["-d"] = "E" },
}
local FACE = { N = Enum.NormalId.Front, S = Enum.NormalId.Back, E = Enum.NormalId.Right, W = Enum.NormalId.Left }
local OPPOSITE = { ["+a"] = "-a", ["-a"] = "+a", ["+d"] = "-d", ["-d"] = "+d" }

local function frame(r: Rect, front: string)
	local x0, y0, x1, y1 = r[1], r[2], r[3], r[4]
	if front == "S" then
		return function(a, d)
			return x0 + a, y0 + d
		end
	elseif front == "N" then
		return function(a, d)
			return x1 - a, y1 - d
		end
	elseif front == "W" then
		return function(a, d)
			return x0 + d, y1 - a
		end
	end
	return function(a, d)
		return x1 - d, y0 + a
	end
end

local function compass(c: Placement, dir: string)
	return COMPASS[c.front][dir]
end
local function face(c: Placement, dir: string)
	return FACE[compass(c, dir)]
end
local function yaw(c: Placement, dir: string)
	return Fitout.FACING[compass(c, dir)]
end
-- the plan yaw (Props' heading: 0 along plan x) of a direction
local HEADING = { E = 0, N = 90, W = 180, S = -90 }
local function heading(c: Placement, dir: string)
	return HEADING[compass(c, dir)]
end

-- a box in the shop's frame from (a0, d0, z0) to (a1, d1, z1)
local function box(
	c: Placement,
	name: string,
	a0: number,
	d0: number,
	z0: number,
	a1: number,
	d1: number,
	z1: number,
	f: Finish,
	opts: Opts?
)
	local xa, ya = c.pt(a0, d0)
	local xb, yb = c.pt(a1, d1)
	return Kit.box(
		c.m,
		name,
		math.min(xa, xb),
		math.min(ya, yb),
		G + math.min(z0, z1),
		math.max(xa, xb),
		math.max(ya, yb),
		G + math.max(z0, z1),
		f,
		opts
	)
end

-- The four wall frames: u along the wall, v out from its inside face (a lining's face; the glass's inside for the
-- front) into the room. room: the direction into the room; along: the direction of +u.
local function walls(I: Inner)
	local aL, aR, dB = I.a0 + FT, I.a1 - FT, I.d1 - FT
	return {
		back = {
			u0 = aL,
			u1 = aR,
			room = "-d",
			along = "+a",
			pt = function(u, v)
				return u, dB - v
			end,
		},
		front = {
			u0 = aL,
			u1 = aR,
			room = "+d",
			along = "+a",
			pt = function(u, v)
				return u, I.d0 + v
			end,
		},
		left = {
			u0 = I.d0,
			u1 = dB,
			room = "+a",
			along = "+d",
			pt = function(u, v)
				return aL + v, u
			end,
		},
		right = {
			u0 = I.d0,
			u1 = dB,
			room = "-a",
			along = "+d",
			pt = function(u, v)
				return aR - v, u
			end,
		},
	}
end

local function wbox(
	c: Ctx,
	w: Wall,
	name: string,
	u0: number,
	v0: number,
	z0: number,
	u1: number,
	v1: number,
	z1: number,
	f: Finish,
	opts: Opts?
)
	local a0, d0 = w.pt(u0, v0)
	local a1, d1 = w.pt(u1, v1)
	return box(c, name, a0, d0, z0, a1, d1, z1, f, opts)
end
local function wxy(c: Ctx, w: Wall, u: number, v: number)
	return c.pt(w.pt(u, v))
end
local function wrect(c: Ctx, w: Wall, u0: number, v0: number, u1: number, v1: number)
	local xa, ya = wxy(c, w, u0, v0)
	local xb, yb = wxy(c, w, u1, v1)
	return { math.min(xa, xb), math.min(ya, yb), math.max(xa, xb), math.max(ya, yb) }
end
local function wcyl(
	c: Ctx,
	w: Wall,
	name: string,
	u: number,
	v: number,
	z0: number,
	z1: number,
	r: number,
	f: Finish,
	opts: Opts?
)
	local x, y = wxy(c, w, u, v)
	return Kit.cylinder(c.m, name, x, y, G + z0, G + z1, r, f, opts)
end

-- ---------------------------------------------------------------- lettering
-- SurfaceGui text on a part's face: lines = {{text, share of the face's height}, ...} from the top inside the margin
-- (the district's sign values), each scaled to fit; painted, so the world's light falls on it.
local function lettering(part: BasePart, f: Enum.NormalId, lines: { { any } }, colour: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = f
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = SIGN.pps
	gui.LightInfluence = 1
	local y = SIGN.pad
	for _, line in lines do
		local l = Instance.new("TextLabel")
		l.Position = UDim2.fromScale(SIGN.pad, y)
		l.Size = UDim2.fromScale(1 - 2 * SIGN.pad, line[2])
		l.BackgroundTransparency = P.Invisible.Transparency
		l.Text = line[1]
		l.Font = assert(Enum.Font:FromName(SIGN.font_painted), "Shops: no font " .. SIGN.font_painted)
		l.TextScaled = true
		l.TextColor3 = colour
		l.Parent = gui
		y += line[2]
	end
	gui.Parent = part
	return gui
end

-- The world-display spacing for a lettered sign (docs/ops/rules.md; Kit.Profile.Display.Sign, in Kit.Display's Unit,
-- as LiftBuild's directories): the boxes of its lines in px of its SurfaceGui, W x H. shares: each line's share of the
-- height the spacing leaves; sp: margin (inside the face's edge), pad (inside each line's box) and gap (between the
-- lines' boxes). Returns, per line from the top, { row = its box in the face, text = its text's box in the face } (a
-- box { x, y, w, h }), so no text meets an edge or another text.
function Shops.signLayout(W: number, H: number, shares: { number }, sp: Spec)
	local total = 0
	for _, s in shares do
		total += s
	end
	local inner = W - 2 * sp.margin
	local lines = H - 2 * sp.margin - (#shares - 1) * sp.gap
	assert(
		inner > 2 * sp.pad and lines > 2 * sp.pad * #shares,
		"Shops.signLayout: no room for the text inside the spacing"
	)
	local out = {}
	local y = sp.margin
	for _, s in shares do
		local h = lines * s / total
		table.insert(out, {
			row = { x = sp.margin, y = y, w = inner, h = h },
			text = { x = sp.margin + sp.pad, y = y + sp.pad, w = inner - 2 * sp.pad, h = h - 2 * sp.pad },
		})
		y += h + sp.gap
	end
	return out
end

-- the size in studs of an unturned part's face f (Kit.box's: Size X along plan x, Y up, Z along plan y)
local function faceSize(part: BasePart, f: Enum.NormalId)
	local s = part.Size
	if f == Enum.NormalId.Left or f == Enum.NormalId.Right then
		return s.Z, s.Y
	end
	return s.X, s.Y
end

-- A sign's lines (lines = { { text, share }, ... } from the top) on face f of an unturned part, laid out by
-- Shops.signLayout at pps pixels per stud with Kit.Profile.Display.Sign's spacing, each line a row Frame with its text
-- in the house's sign type (SIGN_FONT) scaled to its box. lit: the sign lights itself (a light box), so the world's
-- light does not dim it. Returns the SurfaceGui.
function Shops.signText(
	part: BasePart,
	f: Enum.NormalId,
	lines: { { any } },
	colour: Color3,
	pps: number,
	lit: boolean?
)
	local w, h = faceSize(part, f)
	local shares = {}
	for _, line in lines do
		table.insert(shares, line[2])
	end
	local boxes = Shops.signLayout(w * pps, h * pps, shares, Kit.Profile.Display.Sign)
	local gui = Instance.new("SurfaceGui")
	gui.Face = f
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pps
	gui.LightInfluence = lit and 0 or 1
	for i, line in lines do
		local b = boxes[i]
		local row = Instance.new("Frame")
		row.Name = "Line" .. i
		row.BackgroundTransparency = P.Invisible.Transparency
		row.Position = UDim2.fromOffset(b.row.x, b.row.y)
		row.Size = UDim2.fromOffset(b.row.w, b.row.h)
		row.Parent = gui
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = P.Invisible.Transparency
		l.Position = UDim2.fromOffset(b.text.x - b.row.x, b.text.y - b.row.y)
		l.Size = UDim2.fromOffset(b.text.w, b.text.h)
		l.Text = line[1]
		l.Font = D.SIGN_FONT
		l.TextScaled = true
		l.TextColor3 = colour
		l.Parent = row
	end
	gui.Parent = part
	return gui
end

-- ---------------------------------------------------------------- shared pieces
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

-- ---------------------------------------------------------------- the convenience store
-- A fridge wall across the back; a ramen station bar with stools along the left wall; the till counter with the staff's
-- strip and a goods wall along the right wall; gondolas between, an aisle apart; a window counter with stools left of
-- the door; aisle signs hung over the gondolas.
local function convenience(c: Ctx)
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

-- ---------------------------------------------------------------- the noodle bar
-- An open kitchen along the back wall (the range with its pots, steam over one, the hood with a glow strip, prep trays,
-- a ladle rail and a noodle rack), a long counter with a raised pass facing it and stools, place settings,
-- painted menu boards hung over the pass, walnut slats on the side walls and three lanterns over the counter.
local function noodle(c: Ctx)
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

-- ---------------------------------------------------------------- the tea shop
-- A timber counter on the left wall before a tea wall of shelved jars; low tables (soban) with floor cushions; a hanji
-- screen (Fitout.screen, kumiko) between the counter and the tables; a window garden behind the glass either side of
-- the door; oak slats on the right wall; a lantern over the counter and two downlights.
local function tea(c: Ctx)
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

-- ---------------------------------------------------------------- the flower shop
-- Tiered stands of buckets of blooms on both side walls, a chiller of bloom buckets on the back wall, a work table in
-- the middle, a counter with a till by the back wall, plants hung from the ceiling.
local function flower(c: Ctx)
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

-- ---------------------------------------------------------------- the bookshop
-- Tall walnut shelves of book spines on the back and left walls (Fitout.wallShelves) with a rolling ladder on the
-- back run; a reading nook with a wing armchair, a side table and a lantern in the front right corner; a counter
-- with its till on the right wall; a display table of books laid flat in the middle.
local function books(c: Ctx)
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

-- ---------------------------------------------------------------- the phone repair
-- A glass display counter across the shop (devices on two levels inside, a glow strip under its top), the staff's
-- strip behind it and a workbench on the back wall (a mat, tools, an opened phone, parts bins on a shelf, a bench
-- lamp, a stool); a wall of phone cases on the right wall; two waiting stools by the left wall.
local function phone(c: Ctx)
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

-- ---------------------------------------------------------------- the MOONLIGHT boutique
-- 6c-design decision 27, brief 25 answers 5 to 7, the director's look-checks of 6c1's captures: a black-glass and
-- brass interior laid out by district_plan.py's boutique_fit (DistrictPlan.BOUTIQUE, the fittings in this frame).
-- Black lacquer walls panelled by brass reveals; a lit wall vitrine per wearable slot, sized to the slot's sold items
-- (each fitting's `items`), walnut-backed, each item on a linen-topped riser; the long low display table, walnut edged
-- in brass, with the table flair's groups in a row on linen pads; two smoked try-on mirrors; the clerk's counter with
-- its till; the brass wordmark over the middle back vitrine under the shop's cove, the cove's ceiling lined in brass. Each place an item stands is an empty Attachment tagged Kit.Profile.Display.AnchorTag
-- (Display Boutique, Slot its slot; its UpVector up, its LookVector out of the case to the viewer), filled at runtime
-- by DalbitProfile's Displays; each vitrine and each flair group carries a prompt that opens SHOP at its slot
-- (PromptTag). The lights: a BoutiqueCase in each vitrine's head and a BoutiqueCaseDown over its front, two
-- BoutiqueDown over the table, the table's ShopCase under its rim, and the cove's (polish); the glow strips are lit
-- all day.
local DISPLAY = Kit.Profile.Display
local SPARE = DISPLAY.Spare
local FW = D.FRAME_W -- the cases' brass frame members: a picture frame's, fine round the glass

-- A slot's empty display anchors on the parts they stand on: places = { { part, x, y, z, room } } (plan x, y; z above
-- the street; room the clear space for its item, a Vector3 in the anchor's axes: width along its RightVector and
-- depth along its LookVector, both centred on it, and the height over it), each an Attachment looking toward plan
-- heading `toward` (Props' heading: the viewer's side), indexed 1 .. n
-- from the highest level down and, on a level, left to right as the viewer facing the case sees them (the order
-- Displays fills them in)
local function anchors(slot: string, places: { { any } }, toward: number)
	local rx, ry = math.cos(math.rad(toward + 90)), math.sin(math.rad(toward + 90)) -- the viewer's right, in plan
	table.sort(places, function(p, q)
		if math.abs(p[4] - q[4]) > D.COPLANAR_SET then
			return p[4] > q[4]
		end
		return p[2] * rx + p[3] * ry < q[2] * rx + q[3] * ry
	end)
	local look = Vector3.new(math.cos(math.rad(toward)), 0, -math.sin(math.rad(toward)))
	for i, pl in places do
		local a = Instance.new("Attachment")
		a.Name = "DisplayAnchor" .. i
		a.Parent = pl[1]
		local at = Kit.world(pl[2], pl[3], pl[4])
		a.WorldCFrame = CFrame.lookAt(at, at + look)
		a:SetAttribute(DISPLAY.DisplayAttribute, DISPLAY.Places.Boutique)
		a:SetAttribute(DISPLAY.SlotAttribute, slot)
		a:SetAttribute(DISPLAY.IndexAttribute, i)
		a:SetAttribute(DISPLAY.RoomAttribute, pl[5])
		CollectionService:AddTag(a, DISPLAY.AnchorTag)
	end
end

-- the prompt that opens SHOP at `slot`, on part
local function shopPrompt(part: BasePart, slot: string)
	local pr = Instance.new("ProximityPrompt")
	pr.Name = "ShopPrompt"
	pr.ActionText = DISPLAY.PromptText
	pr.ObjectText = slot
	pr.MaxActivationDistance = DISPLAY.PromptDistance
	pr.RequiresLineOfSight = false
	pr:SetAttribute(DISPLAY.SlotAttribute, slot)
	pr.Parent = part
	CollectionService:AddTag(pr, DISPLAY.PromptTag)
	return pr
end

-- n items split over levels as evenly as they go, the extra ones on the highest levels (eye level): the count on
-- each level from the top
local function perLevel(n: number, levels: number)
	local out = {}
	for k = 1, levels do
		out[k] = n // levels + (k <= n % levels and 1 or 0)
	end
	return out
end

-- A brass frame on a rect from z0 to z1: rails w square round its foot and its head from shared corner points (the
-- rails along a run the full length; those along d butt between them), and with `posts` a post at each corner between
-- the rings
local function frameBox(
	c: Ctx,
	name: string,
	a0: number,
	d0: number,
	a1: number,
	d1: number,
	z0: number,
	z1: number,
	f: Finish,
	posts: boolean?,
	w: number
)
	for _, z in { z0, z1 - w } do
		box(c, name .. "Rail", a0, d0, z, a1, d0 + w, z + w, f)
		box(c, name .. "Rail", a0, d1 - w, z, a1, d1, z + w, f)
		box(c, name .. "Rail", a0, d0 + w, z, a0 + w, d1 - w, z + w, f)
		box(c, name .. "Rail", a1 - w, d0 + w, z, a1, d1 - w, z + w, f)
	end
	if posts then
		for _, a in { a0, a1 - w } do
			for _, d in { d0, d1 - w } do
				box(c, name .. "Post", a, d, z0 + w, a + w, d + w, z1 - w, f)
			end
		end
	end
end

-- the plan rect of frame rect a0, d0, a1, d1
local function planRect(c: Ctx, a0: number, d0: number, a1: number, d1: number)
	local xa, ya = c.pt(a0, d0)
	local xb, yb = c.pt(a1, d1)
	return { math.min(xa, xb), math.min(ya, yb), math.max(xa, xb), math.max(ya, yb) }
end

-- n items in a grid on a pad w across (the viewer's left to right) and d deep: the columns and rows that give each cell
-- the most room (its smaller side the largest), filled a row at a time; returns cols, rows
local function flairGrid(n: number, w: number, d: number)
	local best, bc = -1, 1
	for cols = 1, n do
		local side = math.min(w / cols, d / math.ceil(n / cols))
		if side > best then
			best, bc = side, cols
		end
	end
	return bc, math.ceil(n / bc)
end

-- An item's riser on a level's top at z: a black-glass block under a top plate BRASS_LINE_D thick in riser.top (the
-- ground the item stands on), its share of the place's width and depth, centred on (a, d); returns the plate (the
-- anchor's part) and its top
local function riser(c: Ctx, a: number, d: number, ra: number, rd: number, z: number, f: Finish)
	local rs = c.S.riser
	local block = box(c, SPARE.Riser, a - ra / 2, d - rd / 2, z, a + ra / 2, d + rd / 2, z + rs.h - D.BRASS_LINE_D, f)
	local top = box(
		c,
		SPARE.Top,
		a - ra / 2,
		d - rd / 2,
		z + rs.h - D.BRASS_LINE_D,
		a + ra / 2,
		d + rd / 2,
		z + rs.h,
		fin(rs.top)
	)
	local link = Instance.new("ObjectValue")
	link.Name = SPARE.Link
	link.Value = block
	link.Parent = top
	return top, z + rs.h
end

-- A slot's case layout: its items a level (per) and its levels' height (level), case.slot_layout's for the slot or
-- the case's own; and the levels its `items` take
local function caseLayout(cs: Spec, slot: string, items: number)
	local own = cs.slot_layout and cs.slot_layout[slot]
	local per, level = own and own.per_shelf or cs.per_shelf, own and own.level or cs.level
	return per, level, math.max(1, math.ceil(items / per))
end

-- A wall vitrine on frame rect r (its back on the wall, open toward `open`) for `items` items of `slot`, its case's
-- middle at zMid: a black-glass plinth on a kick, a glass case in a fine brass frame over it with a back panel in
-- case.back, a glow strip in its head carrying the case's light (BoutiqueCase) and a downlight over its front
-- (BoutiqueCaseDown); levels apart by the slot's layout (caseLayout: the plinth's top and black-glass shelves, a glow
-- strip under each shelf's front edge), up to its per items a level, each on a riser with its anchor; and its prompt.
-- Returns its wall extent { u0, u1, top } along the wall it stands on.
local function vitrine(c: Ctx, r: Rect, open: string, slot: string, items: number, zMid: number)
	local S = c.S
	local cs = S.case
	local a0, d0, a1, d1 = r[1], r[2], r[3], r[4]
	local _, level, levels = caseLayout(cs, slot, items)
	local hCase = levels * level + FW + DT -- the levels, the glow strip and the frame's head rail
	local zp = zMid - hCase / 2
	local zt = zp + hCase
	local brass, body, glass = fin(S.trim), fin(S.counter), fin(cs.glass)
	-- the plinth: its body set back over a kick on the open side
	-- the kick's rect: the plinth's, its open side moved KICK_D in
	local kick = {
		["+a"] = { 0, 0, D.KICK_D, 0 },
		["-a"] = { -D.KICK_D, 0, 0, 0 },
		["+d"] = { 0, 0, 0, D.KICK_D },
		["-d"] = { 0, -D.KICK_D, 0, 0 },
	}
	local o = kick[open]
	box(c, "VitrineKick", a0 - o[1], d0 - o[2], c.zf, a1 - o[3], d1 - o[4], c.zf + D.KICK_H, P.Hood)
	box(c, "VitrinePlinth", a0, d0, c.zf + D.KICK_H, a1, d1, zp, body)
	-- the case: the brass frame, glass on its open face and both ends, the back panel
	frameBox(c, "Vitrine", a0, d0, a1, d1, zp, zt, brass, true, FW)
	-- between the rings and the posts: the glass front, the back panel and the glass ends, each a frame member thick in
	-- the frame's outer band, butting the posts
	local alongA = open == "+d" or open == "-d"
	local band = {
		["+a"] = { a1 - FW, d0 + FW, a1, d1 - FW },
		["-a"] = { a0, d0 + FW, a0 + FW, d1 - FW },
		["+d"] = { a0 + FW, d1 - FW, a1 - FW, d1 },
		["-d"] = { a0 + FW, d0, a1 - FW, d0 + FW },
	}
	local q = band[open]
	box(c, "VitrineGlass", q[1], q[2], zp + FW, q[3], q[4], zt - FW, glass)
	local bq = band[OPPOSITE[open]]
	box(c, "VitrineBack", bq[1], bq[2], zp + FW, bq[3], bq[4], zt - FW, fin(cs.back))
	for _, side in alongA and { "-a", "+a" } or { "-d", "+d" } do
		local eq = band[side]
		box(c, "VitrineEnd", eq[1], eq[2], zp + FW, eq[3], eq[4], zt - FW, glass)
	end
	-- the inside: within the glass front and ends and the back; (u along the case, v from its back to its front)
	local ia0, id0, ia1, id1 = a0 + FW, d0 + FW, a1 - FW, d1 - FW
	-- a box inside the case at u0..u1 along it, v0..v1 from its back toward its front
	local vb, vs =
		({ ["+a"] = ia0, ["-a"] = ia1, ["+d"] = id0, ["-d"] = id1 })[open], (open:sub(1, 1) == "+" and 1 or -1)
	local function cbox(name, u0, u1, v0, v1, z0, z1, f, opts)
		local w0, w1 = vb + vs * v0, vb + vs * v1
		if alongA then
			return box(c, name, u0, math.min(w0, w1), z0, u1, math.max(w0, w1), z1, f, opts)
		end
		return box(c, name, math.min(w0, w1), u0, z0, math.max(w0, w1), u1, z1, f, opts)
	end
	local ul0, ul1 = alongA and ia0 or id0, alongA and ia1 or id1
	local depth = (alongA and id1 - id0 or ia1 - ia0)
	-- the head: a black-glass lid inside the head ring, the glow strip under it carrying the case's light
	cbox("VitrineLid", ul0, ul1, 0, depth, zt - FW, zt, body)
	local zg = zt - FW - DT
	local head = cbox("VitrineGlow", ul0, ul1, 0, depth, zg, zt - FW, fin(cs.light), GLOW)
	Kit.light(head, "BoutiqueCase")
	Kit.dayNight(head, ALL_DAY)
	-- the levels from the top: the top level's head room ends at the glow strip, each lower one's at the shelf over it
	local counts = perLevel(items, levels)
	local places = {}
	for k = 1, levels do
		local zl = zg - k * level -- this level's top: the plinth's top for the lowest
		if k < levels then
			cbox("VitrineShelf", ul0, ul1, 0, depth, zl - ST, zl, body)
			-- a lit strip under the shelf's front edge, a frame member wide, washing the level below
			Kit.dayNight(
				cbox("ShelfGlow", ul0, ul1, depth - FW, depth, zl - ST - DT, zl - ST, fin(cs.light), GLOW),
				ALL_DAY
			)
		end
		local zHead = zl + level - (k == 1 and 0 or ST + DT)
		local n = counts[k]
		local width = (ul1 - ul0) / n
		for _, u in spread(ul0, ul1, n) do
			local um, vm = u, vb + vs * depth / 2
			local am, dm = alongA and um or vm, alongA and vm or um
			local ra = (alongA and width or depth) * S.riser.share
			local rd = (alongA and depth or width) * S.riser.share
			local top, zr = riser(c, am, dm, ra, rd, zl, body)
			local x, y = c.pt(am, dm)
			table.insert(places, { top, x, y, G + zr, Vector3.new(width, zHead - zr, depth) })
		end
	end
	anchors(slot, places, heading(c, open))
	shopPrompt(box(c, "VitrinePromptAt", q[1], q[2], zp, q[3], q[4], zp + FW, P.Invisible, DECOR), slot)
	-- the downlight over the case's front, a fixture's width out from its glass
	local out = D.DOWNLIGHT
	local fa = ({ ["+a"] = a1 + out, ["-a"] = a0 - out })[open] or (a0 + a1) / 2
	local fd = ({ ["+d"] = d1 + out, ["-d"] = d0 - out })[open] or (d0 + d1) / 2
	local fx, fy = c.pt(fa, fd)
	Kit.dayNight(Fitout.downlight(c.m, fx, fy, G + c.zc, DOWNLIGHT, "BoutiqueCaseDown"), ALL_DAY)
	return { u0 = ul0 - FW, u1 = ul1 + FW, top = zt }
end

-- The wall's brass reveals (S.panel): strips BRASS_LINE_D square proud of the lining at joints about panel.pitch apart
-- along wall w, from the skirting's top to the ceiling, each broken where a thing on the wall covers it (blocks: { u0,
-- u1, z0, z1 } in w's frame, z above the street), so a strip ends on a fitting's top or foot
local function reveals(c: Ctx, w: Wall, blocks: { Spec }, brass: Finish)
	local S, t = c.S, D.BRASS_LINE_D
	local n = math.max(1, math.round((w.u1 - w.u0) / S.panel.pitch))
	for k = 1, n - 1 do
		local u = w.u0 + k * (w.u1 - w.u0) / n
		-- the strip's free runs: the skirting's top to the ceiling, less every block it crosses
		local runs = { { c.zf + Q.skirting.h, c.zc } }
		for _, b in blocks do
			if b.u0 < u + t / 2 and u - t / 2 < b.u1 then
				local next = {}
				for _, r in runs do
					if b.z0 > r[1] then
						table.insert(next, { r[1], math.min(r[2], b.z0) })
					end
					if b.z1 < r[2] then
						table.insert(next, { math.max(r[1], b.z1), r[2] })
					end
				end
				runs = next
			end
		end
		for _, r in runs do
			if r[2] - r[1] > t then
				wbox(c, w, "Reveal", u - t / 2, 0, r[1], u + t / 2, t, r[2], brass, DECOR)
			end
		end
	end
end

local function boutique(c: Ctx)
	local S = c.S
	local brass, body = fin(S.trim), fin(S.counter)
	local fits = DP.BOUTIQUE.fittings
	local blocks: { [string]: { Spec } } = { left = {}, right = {}, back = {} }
	-- the wall vitrines, every case centred on the tallest's middle
	local cs = S.case
	local most = 0 -- the tallest case's levels' height
	for _, f in fits do
		if f.name == "vitrine" then
			local _, level, levels = caseLayout(cs, f.slot, f.items)
			most = math.max(most, levels * level)
		end
	end
	local zMid = c.zf + cs.plinth + (most + FW + DT) / 2
	for _, f in fits do
		if f.name == "vitrine" then
			local open = f.faces[1]:sub(2, 2) .. f.faces[1]:sub(1, 1) -- "a-" (district_plan's) as "-a"
			local e = vitrine(c, f.frame, open, f.slot, f.items, zMid)
			table.insert(blocks[open == "-a" and "right" or "back"], { u0 = e.u0, u1 = e.u1, z0 = c.zf, z1 = e.top })
		end
	end
	-- the long display table: a walnut top edged in brass on a black-lacquer frame, a glow strip under its rim carrying
	-- the shop's ShopCase light, tb.down BoutiqueDown downlights over it
	local tb = S.table
	local tr = DP.BOUTIQUE.table.frame
	local a0, d0, a1, d1 = tr[1], tr[2], tr[3], tr[4]
	local ztop = c.zf + tb.h
	local zu = ztop - D.TOP_T
	local edge = D.BRASS_LINE_D
	Kit.trimRect(c.m, "TableEdge", planRect(c, a0, d0, a1, d1), G + zu, G + ztop, edge, brass)
	box(c, "TableTop", a0 + edge, d0 + edge, zu, a1 - edge, d1 - edge, ztop, fin(tb.top))
	frameBox(c, "Table", a0, d0, a1, d1, c.zf, zu, fin(tb.frame), true, MW)
	local glow = box(c, "TableGlow", a0 + MW, d0 + MW, zu - DT, a1 - MW, d1 - MW, zu, fin(tb.light), GLOW)
	Kit.light(glow, "ShopCase", Enum.NormalId.Bottom)
	Kit.dayNight(glow, ALL_DAY)
	for _, a in spread(a0, a1, tb.down) do
		local x, y = c.pt(a, (d0 + d1) / 2)
		Kit.dayNight(Fitout.downlight(c.m, x, y, G + c.zc, DOWNLIGHT, "BoutiqueDown"), ALL_DAY)
	end
	-- the flair groups: a pad in a brass rim each, its items in a grid on it (Shops' flairGrid: the most room a cell), the
	-- rows behind the front one (from the door's side) on steps a riser high each, covered in the pad's finish, each item
	-- looking to the door's side
	local toward = heading(c, "-d")
	for _, f in fits do
		if f.name == "flair" then
			local r = f.frame
			local ga0, ga1, gd0, gd1 = r[1] + tb.inset, r[3] - tb.inset, d0 + tb.inset, d1 - tb.inset
			Kit.trimRect(
				c.m,
				SPARE.Rim,
				planRect(c, ga0, gd0, ga1, gd1),
				G + ztop,
				G + ztop + tb.tray + edge,
				edge,
				brass
			)
			local pad =
				box(c, SPARE.Pad, ga0 + edge, gd0 + edge, ztop, ga1 - edge, gd1 - edge, ztop + tb.tray, fin(tb.pad))
			local pa0, pa1, pd0, pd1 = ga0 + edge, ga1 - edge, gd0 + edge, gd1 - edge
			local cols, rows = flairGrid(f.items, pa1 - pa0, pd1 - pd0)
			local rowD = (pd1 - pd0) / rows
			local places = {}
			for k = 1, rows do
				-- row 1 the back (+d), the highest step
				local rd0 = pd1 - k * rowD
				local zr = ztop + tb.tray
				local on = pad
				if k < rows then
					zr += (rows - k) * S.riser.h
					on = box(c, SPARE.Step, pa0, rd0, ztop + tb.tray, pa1, rd0 + rowD, zr, fin(tb.pad))
				end
				local n = math.min(cols, f.items - (k - 1) * cols)
				local width = (pa1 - pa0) / n
				for _, a in spread(pa0, pa1, n) do
					local x, y = c.pt(a, rd0 + rowD / 2)
					table.insert(places, { on, x, y, G + zr, Vector3.new(width, c.zc - zr, rowD) })
				end
			end
			anchors(f.slot, places, toward)
			shopPrompt(pad, f.slot)
		end
	end
	-- the try-on mirrors: a mirror in a brass frame proud of the left wall's lining
	local L = c.walls.left
	local mr = S.mirror
	for _, f in fits do
		if f.name == "mirror" then
			local u0, u1 = f.frame[2], f.frame[4]
			local z0, z1 = c.zf + mr.z, c.zf + mr.z + mr.h
			local fr = mr.frame
			wbox(c, L, "MirrorFrame", u0, 0, z0, u0 + fr, mr.t, z1, brass)
			wbox(c, L, "MirrorFrame", u1 - fr, 0, z0, u1, mr.t, z1, brass)
			wbox(c, L, "MirrorFrame", u0 + fr, 0, z0, u1 - fr, mr.t, z0 + fr, brass)
			wbox(c, L, "MirrorFrame", u0 + fr, 0, z1 - fr, u1 - fr, mr.t, z1, brass)
			wbox(c, L, "Mirror", u0 + fr, 0, z0 + fr, u1 - fr, mr.t - D.RECESS, z1 - fr, fin(S.mirror_finish))
			table.insert(blocks.left, { u0 = u0, u1 = u1, z0 = z0, z1 = z1 })
		end
	end
	-- the clerk's counter (DistrictPlan.KEEPERS) with its till, a brass line along its front's top edge
	local k = c.counter
	counter(c, L, "BoutiqueCounter", k.u0, k.u1, k.v0, k.v1, Plan.COUNTER_Z, body)
	local zt = c.zf + Plan.COUNTER_Z
	wbox(c, L, "CounterLine", k.u0, k.v1, zt - D.TOP_T - MW, k.u1, k.v1 + D.RECESS, zt - D.TOP_T, brass, DECOR)
	local tl, km = S.till, (k.u0 + k.u1) / 2
	wbox(c, L, "Till", km - tl.w / 2, k.v0 + MW, zt, km + tl.w / 2, k.v0 + MW + tl.d, zt + tl.base, P.Hood)
	wbox(
		c,
		L,
		"TillScreen",
		km - tl.w / 2,
		k.v0 + MW,
		zt + tl.base,
		km + tl.w / 2,
		k.v0 + MW + MW,
		zt + tl.base + tl.screen,
		P.Hood
	)
	-- the wordmark on the back wall over the middle back vitrine: a brass plate lettered in dark stone
	local sg, sr = S.sign, DP.BOUTIQUE.sign
	local B = c.walls.back
	local zs0, zs1 = c.zf + sg.z - sg.h / 2, c.zf + sg.z + sg.h / 2
	local plate = wbox(c, B, "Wordmark", sr.frame[1], 0, zs0, sr.frame[3], sg.t, zs1, brass)
	Shops.signText(
		plate,
		face(c, B.room),
		{ { sr.text[1], SIGN.kr }, { sr.text[2], SIGN.en } },
		P.BlackStone[2],
		DISPLAY.Sign.WordmarkPps,
		false
	)
	table.insert(blocks.back, { u0 = sr.frame[1], u1 = sr.frame[3], z0 = zs0, z1 = zs1 })
	-- the cove along the back wall (polish): its ledge from COVE_DROP under the ceiling, COVE_D out from the wall; the
	-- ceiling inside it, from the wall to the lip, lined BRASS_LINE_D thick in cove_field, which the cove's light washes
	local cove = { u0 = -math.huge, u1 = math.huge, z0 = c.zc - D.COVE_DROP, z1 = c.zc }
	local coveWall = X.cove_walls.boutique
	table.insert(blocks[coveWall], cove)
	local CW = c.walls[coveWall]
	wbox(
		c,
		CW,
		"CoveField",
		CW.u0,
		0,
		c.zc - D.BRASS_LINE_D,
		CW.u1,
		D.COVE_D - D.COVE_T,
		c.zc,
		fin(S.cove_field),
		DECOR
	)
	-- the side walls' ends under the cove's ledge, at the back corner
	for _, side in { "left", "right" } do
		if coveWall == "back" then
			table.insert(
				blocks[side],
				{ u0 = c.walls[side].u1 - D.COVE_D, u1 = math.huge, z0 = c.zc - D.COVE_DROP, z1 = c.zc }
			)
		end
	end
	for name, list in blocks do
		reveals(c, c.walls[name], list, brass)
	end
end

-- A shop's lit fascia sign (its kind's `fascia` in DETAIL_SHOPS; Shophouse's marketFront builds it on the boutique's
-- unit): a bronze light box on the shopfront's plane (d = 0 in the shop's frame) from a0 to a1 along it and z0 to z1
-- above the street, standing SIGN.box_d out toward the street, its Glow face a MULLION in from the box's edges and
-- lettered Korean over English in the house's dark (Shops.signText at the fascia's pps, self-lit); unlocked, as it
-- lights. Returns the face.
function Shops.fascia(parent: Instance, s: Spec, a0: number, a1: number, z0: number, z1: number, name: { string })
	local c = { m = parent, pt = frame(s.rect, s.front), front = s.front }
	box(c, "SignBox", a0, -SIGN.box_d, z0, a1, 0, z1, P.Fin)
	local lit = box(c, "SignLight", a0 + MW, -SIGN.box_d - DT, z0 + MW, a1 - MW, -SIGN.box_d, z1 - MW, P.Glow, GLOW)
	Shops.signText(
		lit,
		face(c, "-d"),
		{ { name[1], SIGN.kr }, { name[2], SIGN.en } },
		P.Hood[2],
		Kit.Profile.Display.Sign.FasciaPps,
		true
	)
	Kit.dayNight(lit, ALL_DAY)
	return lit
end

-- 5g's finish on every shop (DETAIL_POLISH.shop): one lit cove (Fitout.cove, its Cove light) along the shopfront
-- under the ceiling, washing it; ceiling services (I6, HWA's kinds and finishes) on X.service_lines across the
-- depth, clear of the downlights' middle row; tiling or slats behind the keeper's counter where its wall is free
-- (X.backs); and a door mat inside the opening.
local SERVICE = { trim = F.HwaTrim, body = P.Hood, grille = P.Grate }
local function polish(c: Ctx, kind: string)
	local I, F_ = c.I, c.walls.front
	-- the cove: along the shop's cove wall (X.cove_walls, else the front), out into the shop; on the front, from the
	-- parked door leaves' room face (the tea shop's leaves reach the ceiling)
	local cw = X.cove_walls[kind] or "front"
	local W_ = c.walls[cw]
	local v0 = cw == "front" and D.LEAF_T or 0
	local xa, ya = wxy(c, W_, W_.u0, v0)
	local xb, yb = wxy(c, W_, W_.u1, v0)
	local xi, yi = wxy(c, W_, W_.u0, v0 + 1)
	local axis = ya == yb and "x" or "y"
	local at = axis == "x" and ya or xa
	local out = axis == "x" and (yi > ya and 1 or -1) or (xi > xa and 1 or -1)
	local lo, hi =
		axis == "x" and math.min(xa, xb) or math.min(ya, yb), axis == "x" and math.max(xa, xb) or math.max(ya, yb)
	-- the ledge and lip are fixed to the ceiling (locked); the strip and its light are not
	local cm = Instance.new("Model")
	cm.Name = "Cove"
	local _, glow = Fitout.cove(cm, axis, lo, hi, at, out, G + c.zc, fin(c.S.ceiling))
	Kit.dayNight(glow, ALL_DAY)
	for _, p in cm:GetChildren() do
		if p ~= glow then
			Kit.structural(p)
		end
	end
	cm.Parent = c.m
	-- the services
	local n = math.max(1, math.floor((I.a1 - I.a0) / X.service_pitch))
	local k = 0
	for _, q in X.service_lines do
		local d = I.d0 + (I.d1 - FT - I.d0) * q
		for _, a in spread(I.a0 + FT, I.a1 - FT, n) do
			k += 1
			local x, y = c.pt(a, d)
			Fitout.ceilingService(c.m, X.services[(k - 1) % #X.services + 1], x, y, G + c.zc, SERVICE)
		end
	end
	-- behind the counter
	local bk = X.backs[kind]
	if bk then
		local w = c.walls[bk.wall]
		local u0, u1 = bk.full and w.u0 or c.counter.u0, bk.full and w.u1 or c.counter.u1
		local z0 = c.zf + Plan.COUNTER_Z
		local z1 = bk.z1 and c.zf + c.S[bk.z1[1]][bk.z1[2]] or z0 + X.tile_h
		if bk.slats then
			local sl = bk.slats
			local nsl = math.max(1, math.floor((u1 - u0) / sl.pitch))
			for _, u in spread(u0, u1, nsl) do
				Kit.structural(wbox(c, w, "Slat", u - sl.w / 2, 0, z0, u + sl.w / 2, sl.t, z1, fin(sl.finish)))
			end
		else
			local nu = math.max(1, math.floor((u1 - u0) / X.tile))
			local nz = math.max(1, math.floor((z1 - z0) / X.tile))
			local tu, tz = (u1 - u0) / nu, (z1 - z0) / nz
			for i = 0, nu - 1 do
				for j = 0, nz - 1 do
					-- named as the floor tiles: a JOINT grout joint between pieces, not a run (the joints gate's Tile)
					Kit.structural(
						wbox(
							c,
							w,
							"Tile",
							u0 + i * tu + D.JOINT / 2,
							0,
							z0 + j * tz + D.JOINT / 2,
							u0 + (i + 1) * tu - D.JOINT / 2,
							DT,
							z0 + (j + 1) * tz - D.JOINT / 2,
							fin(bk.tiles)
						)
					)
				end
			end
		end
	end
	-- the door mat inside the opening
	wbox(c, F_, "Mat", I.door[1], 0, c.zf, I.door[2], X.mat[2], c.zf + D.MAT_T, F.Mat)
end

local BUILD = {
	["convenience store"] = convenience,
	["noodle bar"] = noodle,
	["tea shop"] = tea,
	["flower shop"] = flower,
	["bookshop"] = books,
	["phone repair"] = phone,
	boutique = boutique,
}

-- ---------------------------------------------------------------- entry
-- Builds shop s's interior (a DistrictPlan.SHOPS record) into parent in the volume inner, in the frame of s.rect and
-- s.front: inner = {a0, a1 (the side walls' inside faces), d0 (the shopfront mullions' inside face), d1 (the back
-- wall's inside face), z0 (the floor's structural top), z1 (the ceiling plane), door = {da0, da1} (the clear
-- opening along a), zd (the door head)}, as Shophouse.shop gives it. The door's opening and its parked leaves stay
-- clear an aisle deep.
function Shops.build(parent: Instance, s: Spec, inner: Inner)
	local S = Q.kinds[s.kind]
	assert(S, "Shops: no interior for " .. tostring(s.kind))
	local c = {
		m = parent,
		pt = frame(s.rect, s.front),
		front = s.front,
		I = inner,
		walls = walls(inner),
		S = S,
		zf = inner.z0 + FT,
		zc = inner.z1 - FT,
		rng = Random.new(Q.seed + s.building),
		stool = { seat = fin(S.stool[1]), post = fin(S.stool[2]) },
		-- the keeper's counter in its wall frame (district_plan.py places it with the keeper's spot behind it)
		counter = DP.KEEPERS[s.kind].counter,
	}
	shell(c)
	BUILD[s.kind](c)
	polish(c, s.kind)
	return parent
end

return Shops
