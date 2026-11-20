--!strict
-- The boutique's display cases (ShopsBoutique): a wall vitrine per wearable slot, its levels and risers, the empty
-- Attachments tagged Kit.Profile.Display.AnchorTag that DalbitProfile's Displays fills at runtime, and the prompt that
-- opens SHOP at a slot. The pieces ShopsBoutique's table and flair groups share (the brass frame, the plan rect, the
-- grid of a flair pad and the anchors) are here too.
--
-- Contract:
--   Vitrines.anchors(slot, places, toward)       the display anchors on the parts a slot's items stand on
--   Vitrines.shopPrompt(part, slot)              the prompt that opens SHOP at slot, on part
--   Vitrines.frameBox(c, name, a0, d0, a1, d1, z0, z1, f, posts, w)   a brass frame on a rect
--   Vitrines.planRect(c, a0, d0, a1, d1)         the plan rect of a frame rect
--   Vitrines.flairGrid(n, w, d) -> cols, rows    n items in a grid giving each cell the most room
--   Vitrines.caseLayout(cs, slot, items)         a slot's items a level, its levels' height and its levels
--   Vitrines.vitrine(c, r, open, slot, items, zMid) -> { u0, u1, top }   a wall vitrine; its wall extent
-- ModuleScript at ServerStorage.DalbitContext.ShopsVitrine. Mirror of studio/context/ShopsVitrine.luau in the project folder.

local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit) :: DalbitBuild.Kit
local Fitout = require(DalbitBuild.Build.Fitout) :: DalbitBuild.Fitout
local Values = require(script.Parent.ShopsValues)
local Frames = require(script.Parent.ShopsFrame)
local P, D = Kit.Palette, Kit.Detail
local CollectionService = game:GetService("CollectionService")

type Spec = Frames.Spec
type Finish = Frames.Finish
type Rect = Frames.Rect
type Ctx = Frames.Ctx

local G, DT, ST, DECOR, GLOW, ALL_DAY, DOWNLIGHT, fin, spread, DISPLAY, SPARE, FW =
	Values.G,
	Values.DT,
	Values.ST,
	Values.DECOR,
	Values.GLOW,
	Values.ALL_DAY,
	Values.DOWNLIGHT,
	Values.fin,
	Values.spread,
	Values.DISPLAY,
	Values.SPARE,
	Values.FW
local heading, box, OPPOSITE = Frames.heading, Frames.box, Frames.OPPOSITE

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

return table.freeze({
	anchors = anchors,
	shopPrompt = shopPrompt,
	frameBox = frameBox,
	planRect = planRect,
	flairGrid = flairGrid,
	caseLayout = caseLayout,
	vitrine = vitrine,
})
