--!strict
-- The MOONLIGHT boutique (Shops.build's interior for DETAIL_SHOPS' "boutique"). The wall vitrines are ShopsVitrine's.
-- 6c-design decision 27, brief 25 answers 5 to 7, the director's look-checks of 6c1's captures: a black-glass and
-- brass interior laid out by district_plan.py's boutique_fit (DistrictPlan.BOUTIQUE, the fittings in this frame).
-- Black lacquer walls panelled by brass reveals; a lit wall vitrine per wearable slot, sized to the slot's sold items
-- (each fitting's `items`), walnut-backed, each item on a linen-topped riser; the long low display table, walnut edged
-- in brass, with the table flair's groups in a row on linen pads; two smoked try-on mirrors; the clerk's counter with
-- its till; the brass wordmark over the middle back vitrine under the shop's cove, the cove's ceiling lined in brass.
-- Each place an item stands is an empty Attachment tagged Kit.Profile.Display.AnchorTag (Display Boutique, Slot its
-- slot; its UpVector up, its LookVector out of the case to the viewer), filled at runtime by DalbitProfile's Displays;
-- each vitrine and each flair group carries a prompt that opens SHOP at its slot (PromptTag). The lights: a
-- BoutiqueCase in each vitrine's head and a BoutiqueCaseDown over its front, two BoutiqueDown over the table, the
-- table's ShopCase under its rim, and the cove's (polish); the glow strips are lit all day.
--
-- Contract:
--   Boutique.build(c)   builds the shop's interior into c.m; c is the shop's context (ShopsFrame.Ctx, made by Shops.build)
-- ModuleScript at ServerStorage.DalbitContext.ShopsBoutique. Mirror of studio/context/ShopsBoutique.luau in the project folder.

local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit) :: DalbitBuild.Kit
local Fitout = require(DalbitBuild.Build.Fitout) :: DalbitBuild.Fitout
local DP = require(script.Parent.DistrictPlan)
local Values = require(script.Parent.ShopsValues)
local Frames = require(script.Parent.ShopsFrame)
local Signs = require(script.Parent.ShopsSign)
local Fixtures = require(script.Parent.ShopsFixtures)
local Vitrines = require(script.Parent.ShopsVitrine)
local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail

type Spec = Frames.Spec
type Finish = Frames.Finish
type Wall = Frames.Wall
type Ctx = Frames.Ctx

local Q, X, SIGN, G, DT, MW, DECOR, GLOW, ALL_DAY, DOWNLIGHT, fin, spread, DISPLAY, SPARE, FW =
	Values.Q,
	Values.X,
	Values.SIGN,
	Values.G,
	Values.DT,
	Values.MW,
	Values.DECOR,
	Values.GLOW,
	Values.ALL_DAY,
	Values.DOWNLIGHT,
	Values.fin,
	Values.spread,
	Values.DISPLAY,
	Values.SPARE,
	Values.FW
local face, heading, box, wbox = Frames.face, Frames.heading, Frames.box, Frames.wbox
local signText = Signs.signText
local counter = Fixtures.counter
local anchors, shopPrompt, frameBox, planRect, flairGrid, caseLayout, vitrine =
	Vitrines.anchors,
	Vitrines.shopPrompt,
	Vitrines.frameBox,
	Vitrines.planRect,
	Vitrines.flairGrid,
	Vitrines.caseLayout,
	Vitrines.vitrine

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

local function build(c: Ctx)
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
	-- the flair groups: a pad in a brass rim each, its items in a grid on it (ShopsVitrine's flairGrid: the most room a cell), the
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
	signText(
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

return table.freeze({
	build = build,
})
