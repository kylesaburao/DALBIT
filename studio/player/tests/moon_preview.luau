--!strict
-- Offline tests for the MOON panel's item previews, the pure part (brief 61 S3): studio/player/client/MoonPreviewRules
-- on Kit's values and the real catalogue (studio/build/Catalogue.luau): every catalogue item's preview kind, the
-- States board's preview cases (C and D the halo's glow, J a title, K a dance, L and O icons, M PHOTO EXTRAS, the
-- ALBUM's living card), the live budget under hover churn, reduced motion, the turn, and the framing and glow
-- arithmetic. The expected kinds are written by hand from the boards. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon_preview.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local Catalogue = require("../../build/Catalogue")
local KitArg = require("./kit_arg")
local MenuCardLayout = require("../../services/ReplicatedStorage/DalbitFood/MenuCardLayout")
local MoonLayout = require("../client/MoonLayout")
local MoonPreviewRules = require("../client/MoonPreviewRules")

local Kit = KitArg.load(...)
local V = Kit.MoonPanel
local KIND, VIEW, ROLE, SOURCE =
	MoonPreviewRules.Kind, MoonPreviewRules.View, MoonPreviewRules.Role, MoonPreviewRules.Source

local TOL = 1e-6

-- the Kit.Profile.Finish entries that are Neon: the palette's lit colours (studio/services/ReplicatedStorage/DalbitShared/
-- KitPalette.luau writes LedWhite, LaserRed, UvViolet and Glow in M.Neon; offline Enum is a stub, so they are named)
local P = Kit.Palette
local NEON = { P.LedWhite, P.LaserRed, P.UvViolet, P.Glow }
local glowFinishes: { [string]: boolean } = {}
for name, entry in Kit.Profile.Finish do
	if table.find(NEON, entry) ~= nil then
		glowFinishes[name] = true
	end
end

local KINDS: MoonPreviewRules.Kinds = {
	dances = Kit.ClubLife.Anim,
	emotes = Kit.Profile.Emotes,
	glowFinishes = glowFinishes,
	photoPass = Kit.PhotoMode.PassKey,
}

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(got: any, want: any, what: string)
	assert(got == want, string.format("%s: got %s, want %s", what, tostring(got), tostring(want)))
end

local function near(got: number, want: number, tol: number, what: string)
	assert(math.abs(got - want) <= tol, string.format("%s: got %.6f, want %.6f", what, got, want))
end

-- a catalogue item's id by its name on screen
local function idOf(name: string): string
	for _, item in Catalogue.List do
		if item.name == name then
			return item.id
		end
	end
	error("no catalogue item named " .. name)
end

local function itemSpec(name: string): MoonPreviewRules.Spec
	return MoonPreviewRules.spec({ key = idOf(name), source = SOURCE.Item }, Catalogue, KINDS)
end

test("the palette's Neon finishes are found", function()
	for _, name in { "LitTip", "SignalGlow", "VisorEdge" } do
		assert(glowFinishes[name] == true, name .. " is not a glow finish")
	end
	assert(glowFinishes.Brass == nil, "Brass is a glow finish")
end)

test("every catalogue item previews as its slot's kind", function()
	for _, item in Catalogue.List do
		local spec = MoonPreviewRules.spec({ key = item.id, source = SOURCE.Item }, Catalogue, KINDS)
		local slot = Catalogue.PartSlots[item.slot]
		local want = if Catalogue.Played[item.slot] == true
			then (if Kit.ClubLife.Anim[Catalogue.Anims[item.id]] ~= nil then KIND.Dance else KIND.Emote)
			elseif item.slot == Catalogue.Title then KIND.Title
			elseif slot ~= nil and slot.on ~= nil then KIND.Wearable
			else KIND.TableItem
		eq(spec.kind, want, item.id .. "'s kind")
		assert(#spec.views >= 1, item.id .. " offers no view")
	end
end)

test("a wearable opens ON ME in the pane and ON SHOW on its card (Shop, States A)", function()
	local spec = itemSpec("GAT 2100")
	eq(spec.kind, KIND.Wearable, "GAT 2100")
	eq(spec.views[1], VIEW.OnMe, "its first view")
	eq(spec.views[2], VIEW.OnShow, "its second view")
	eq(MoonPreviewRules.view(spec, ROLE.Pane), VIEW.OnMe, "the pane's view")
	eq(MoonPreviewRules.view(spec, ROLE.Card), VIEW.OnShow, "a card's view")
	eq(spec.glow, false, "GAT 2100 glows")
end)

test("a table item opens ON TABLE in the pane (Owned, Worst)", function()
	local id = Catalogue.List[1].id
	local spec = MoonPreviewRules.spec({ key = id, source = SOURCE.Item }, Catalogue, KINDS)
	eq(spec.kind, KIND.TableItem, id)
	eq(MoonPreviewRules.view(spec, ROLE.Pane), VIEW.OnTable, "the pane's view")
	eq(MoonPreviewRules.view(spec, ROLE.Card), VIEW.OnShow, "a card's view")
end)

test("the lit items glow (States C and D)", function()
	for _, name in { "MOON HALO", "HOLO LIGHTSTICK", "LANTERN UMBRELLA" } do
		local spec = itemSpec(name)
		eq(spec.glow, true, name .. " glows")
		assert(spec.glowFinish ~= nil and glowFinishes[spec.glowFinish] == true, name .. "'s glow finish")
	end
	eq(itemSpec("MOON HALO").glowFinish, "LitTip", "the halo's lit finish")
end)

test("a dance loops on the avatar with its uploaded id (States K)", function()
	local spec = itemSpec("SHUFFLE KICK")
	eq(spec.kind, KIND.Dance, "SHUFFLE KICK")
	eq(spec.anim, Kit.ClubLife.Anim.ShuffleKick, "its animation")
	eq(MoonPreviewRules.view(spec, ROLE.Pane), VIEW.OnMe, "the pane's view")
	eq(MoonPreviewRules.view(spec, ROLE.Card), VIEW.OnMe, "a card's view")
	local emote = itemSpec("FINGER HEART")
	eq(emote.kind, KIND.Emote, "FINGER HEART")
	eq(emote.anim, Kit.Profile.Emotes.FingerHeart, "its animation")
end)

test("an animation not uploaded (id 0) previews still", function()
	local dances = table.clone(Kit.ClubLife.Anim)
	dances.ShuffleKick = 0
	local kinds = table.clone(KINDS)
	kinds.dances = dances
	local spec = MoonPreviewRules.spec({ key = idOf("SHUFFLE KICK"), source = SOURCE.Item }, Catalogue, kinds)
	eq(spec.kind, KIND.Dance, "still a dance")
	eq(spec.anim, nil, "its animation")
end)

test("a title is its words over the avatar (States J)", function()
	local spec = MoonPreviewRules.spec({ key = Kit.Store.VipTitle, source = SOURCE.Item }, Catalogue, KINDS)
	eq(spec.kind, KIND.Title, "the VIP title")
	eq(spec.words, Catalogue.Items[Kit.Store.VipTitle].name, "its words")
	eq(spec.views[1], VIEW.OnMe, "its view")
end)

test("STORE previews: PHOTO EXTRAS on the sample shot, the rest as icons (States L, M, O)", function()
	local photo = MoonPreviewRules.spec({ key = Kit.PhotoMode.PassKey, source = SOURCE.Pass }, Catalogue, KINDS)
	eq(photo.kind, KIND.PhotoFilters, "PHOTO EXTRAS")
	eq(photo.views[1], VIEW.OnMe, "its view")
	local icon = 123
	for _, case in
		{
			{ key = Kit.Store.PackOrder[2], source = SOURCE.Pack },
			{ key = Kit.Store.MomentOrder[1], source = SOURCE.Moment },
			{ key = Kit.Store.VipPass, source = SOURCE.Pass },
		}
	do
		local spec = MoonPreviewRules.spec({ key = case.key, source = case.source, icon = icon }, Catalogue, KINDS)
		eq(spec.kind, KIND.Icon, case.key)
		eq(spec.icon, icon, case.key .. "'s icon")
		eq(MoonPreviewRules.view(spec, ROLE.Pane), nil, case.key .. "'s view")
	end
	local none = MoonPreviewRules.spec({ key = Kit.Store.PackOrder[1], source = SOURCE.Pack }, Catalogue, KINDS)
	eq(none.icon, nil, "an icon not uploaded")
end)

test("an ALBUM star is its living card", function()
	local spec = MoonPreviewRules.spec({ key = "any_star", source = SOURCE.Star }, Catalogue, KINDS)
	eq(spec.kind, KIND.Card, "a star")
	eq(#spec.views, 0, "its views")
end)

test("the budget is 2 wide and 1 compact", function()
	eq(MoonPreviewRules.cap(MoonLayout.Mode.Wide, V), V.LivePreviewsWide, "wide")
	eq(MoonPreviewRules.cap(MoonLayout.Mode.Compact, V), V.LivePreviewsCompact, "compact")
	eq(V.LivePreviewsWide, 2, "n1's desktop budget")
	eq(V.LivePreviewsCompact, 1, "n1's phone budget")
end)

-- the live set after applying changes to `live`
local function apply(live: { [string]: boolean }, changes: { MoonPreviewRules.Change })
	for _, c in changes do
		if c.live then
			live[c.id] = true
		else
			live[c.id] = nil
		end
	end
end

local function count(live: { [string]: boolean }): number
	local n = 0
	for _ in live do
		n += 1
	end
	return n
end

test("a closed panel or hidden tab suspends requests and restores the current visible selection only", function()
	local a = MoonPreviewRules.arbiter(MoonPreviewRules.cap(MoonLayout.Mode.Compact, V))
	local live: { [string]: boolean } = {}
	apply(live, a.want("pane", ROLE.Pane, true))
	apply(live, a.visible("pane", false))
	assert(count(live) == 0, "hidden preview still live")
	apply(live, a.want("pane", ROLE.Pane, true))
	assert(a.count() == 0, "hidden refresh restarted motion")
	apply(live, a.visible("pane", true))
	assert(live.pane and #a.visible("pane", true) == 0, "duplicate resume")
	apply(live, a.visible("pane", false))
	apply(live, a.want("other", ROLE.Pane, true))
	apply(live, a.visible("pane", true))
	assert(live.other and not live.pane, "showing a tab changed request order")
	apply(live, a.visible("pane", false))
	apply(live, a.drop("pane"))
	apply(live, a.drop("other"))
	assert(a.count() == 0 and count(live) == 0, "cleanup leaked a request")
end)

test("hover churn never moves more than the cap, and the pane keeps its place", function()
	local caps: { [string]: number } = {
		Wide = MoonPreviewRules.cap(MoonLayout.Mode.Wide, V),
		Compact = MoonPreviewRules.cap(MoonLayout.Mode.Compact, V),
	}
	for mode, cap in caps do
		local a = MoonPreviewRules.arbiter(cap)
		local live: { [string]: boolean } = {}
		apply(live, a.want("pane", ROLE.Pane, true))
		for step = 1, 200 do
			local card = "card" .. (step * 7) % 13
			apply(live, a.want(card, ROLE.Card, step % 3 ~= 0))
			assert(count(live) <= cap, mode .. ": " .. count(live) .. " live at step " .. step)
			eq(count(live), a.count(), mode .. ": the changes and the arbiter agree at step " .. step)
			eq(live.pane, true, mode .. ": the pane at step " .. step)
		end
	end
end)

test("compact moves the pane alone; wide the pane and the latest hovered card", function()
	local a = MoonPreviewRules.arbiter(MoonPreviewRules.cap(MoonLayout.Mode.Compact, V))
	a.want("pane", ROLE.Pane, true)
	a.want("cardA", ROLE.Card, true)
	eq(a.isLive("pane"), true, "compact: the pane")
	eq(a.isLive("cardA"), false, "compact: a hovered card")
	a.setCap(MoonPreviewRules.cap(MoonLayout.Mode.Wide, V))
	eq(a.isLive("cardA"), true, "wide: the hovered card")
	a.want("cardB", ROLE.Card, true)
	eq(a.isLive("cardB"), true, "wide: the latest hovered card")
	eq(a.isLive("cardA"), false, "wide: the earlier card holds")
	a.drop("cardB")
	eq(a.isLive("cardA"), true, "a dropped card gives its place back")
	a.want("cardA", ROLE.Card, false)
	eq(a.count(), 1, "the pane alone")
end)

test("a held preview stands still; reduced motion stands still until dragged", function()
	local turn, animate = MoonPreviewRules.motion(false, false)
	eq(turn, false, "held: turns")
	eq(animate, false, "held: animates")
	turn, animate = MoonPreviewRules.motion(true, false)
	eq(turn, true, "live: turns")
	eq(animate, true, "live: animates")
	turn, animate = MoonPreviewRules.motion(true, true)
	eq(turn, false, "reduced: turns")
	eq(animate, false, "reduced: animates")
	assert(MoonPreviewRules.dragDegrees(10, 100, V) ~= 0, "reduced: a drag still turns it")
end)

test("one turn every PreviewTurnSeconds; a drag across the view is PreviewDragDegrees", function()
	near(MoonPreviewRules.advance(0, V.PreviewTurnSeconds / 4, V), 90, TOL, "a quarter of the time")
	near(MoonPreviewRules.advance(30, V.PreviewTurnSeconds, V), 30, TOL, "a whole turn")
	near(MoonPreviewRules.dragDegrees(240, 240, V), V.PreviewDragDegrees, TOL, "across the view")
	eq(MoonPreviewRules.dragDegrees(10, 0, V), 0, "a view not laid out yet")
	eq(MoonPreviewRules.stickDegrees(V.PreviewStickDeadzone / 2, 1, V), 0, "inside the deadzone")
	near(MoonPreviewRules.stickDegrees(1, 0.5, V), V.PreviewStickDegrees / 2, TOL, "full tilt for half a second")
end)

test("ON TABLE looks down at PreviewTablePitch; the rest at the shop card's pitch", function()
	local card = Kit.Food.Menu.Card
	eq(MoonPreviewRules.camera(VIEW.OnTable, card, V).Pitch, V.PreviewTablePitch, "ON TABLE")
	eq(MoonPreviewRules.camera(VIEW.OnMe, card, V).Pitch, card.Pitch, "ON ME")
	eq(MoonPreviewRules.camera(VIEW.OnShow, card, V).FieldOfView, card.FieldOfView, "the lens")
end)

test("framing centres the box and fits it in the view", function()
	local card = Kit.Food.Menu.Card
	local box: MoonPreviewRules.Box = { lo = { x = -1, y = 0, z = -1 }, hi = { x = 1, y = 2, z = 1 } }
	local camera = MoonPreviewRules.camera(VIEW.OnShow, card, V)
	local aspect = V.PaneWidth / V.PreviewHeight
	local ex, ey, ez, tx, ty, tz = MoonPreviewRules.frame(box, aspect, camera.Yaw, camera, MenuCardLayout)
	local eye: MoonPreviewRules.Vec, target: MoonPreviewRules.Vec =
		{ x = ex, y = ey, z = ez }, { x = tx, y = ty, z = tz }
	near(target.y, 1, TOL, "the box's middle")
	local u, v, depth = MoonPreviewRules.project(target, eye, target, camera.FieldOfView, aspect)
	near(u, 0.5, TOL, "the middle across")
	near(v, 0.5, TOL, "the middle down")
	assert(depth > 0, "the middle is ahead")
	local corners: { MoonPreviewRules.Vec } = {}
	for _, x in { -1, 1 } do
		for _, y in { 0, 2 } do
			for _, z in { -1, 1 } do
				table.insert(corners, { x = x, y = y, z = z })
			end
		end
	end
	local found, u0, v0, u1, v1 = MoonPreviewRules.screenBox(corners, eye, target, camera.FieldOfView, aspect)
	assert(found, "the box is in view")
	assert(u0 >= 0 and u1 <= 1 and v0 >= 0 and v1 <= 1, "the box fits the view")
	local _, vTop = MoonPreviewRules.project({ x = 0, y = 2, z = 0 }, eye, target, camera.FieldOfView, aspect)
	assert(vTop < 0.5, "up is up in the view")
	local ahead = MoonPreviewRules.screenBox({ { x = 0, y = 1, z = 0 } }, target, eye, camera.FieldOfView, aspect)
	eq(ahead, false, "a point behind the eye")
end)

test("ON ME frames the item with its rig part", function()
	local item: MoonPreviewRules.Box = { lo = { x = -0.5, y = 2, z = -0.5 }, hi = { x = 0.5, y = 2.2, z = 0.5 } }
	local head: MoonPreviewRules.Box = { lo = { x = -0.6, y = 1, z = -0.6 }, hi = { x = 0.6, y = 2.1, z = 0.6 } }
	local both = MoonPreviewRules.union(item, head)
	eq(both.lo.y, 1, "the head's foot")
	eq(both.hi.y, 2.2, "the item's top")
	eq(both.lo.x, -0.6, "the wider side")
end)

test("the glow's stack shows PreviewGlowAlpha at its middle, largest first", function()
	local layers = MoonPreviewRules.glowLayers(V)
	eq(#layers, V.PreviewGlowLayers, "the layers")
	eq(layers[1].share, 1, "the largest is the whole spread")
	local clear = 1
	for i, layer in layers do
		clear *= layer.transparency
		if i > 1 then
			assert(layer.share < layers[i - 1].share, "the layers shrink")
		end
	end
	near(1 - clear, V.PreviewGlowAlpha, TOL, "the middle's alpha")
end)

test("a lit colour lifts toward white by PreviewGlowColorBoost", function()
	local r, g, b = MoonPreviewRules.lift(1, 0, 0.5, V)
	near(r, 1, TOL, "a full channel stays")
	near(g, V.PreviewGlowColorBoost, TOL, "an empty channel")
	near(b, 0.5 + 0.5 * V.PreviewGlowColorBoost, TOL, "a half channel")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("moon_preview: " .. table.concat(failed, "; "))
end
