--!strict
-- The MOON panel's item previews, the pure part (brief 61 S3; note n1 "Live previews", "Inputs" and "Motion"; the
-- States board's C, D, J, K, L, M and O): what an item previews as, which previews move under the live budget, the
-- camera's framing and turn, and the lit-look substitute for Neon. Plain numbers and tables, no Roblox API, so the
-- offline test (studio/player/tests/moon_preview.luau) drives it; MoonPreview draws from it.
--   MoonPreviewRules.Kind.<k>      Wearable, TableItem, Dance, Emote, Title, Icon, PhotoFilters, Card
--   MoonPreviewRules.View.<v>      OnMe, OnShow, OnTable
--   MoonPreviewRules.Role.<r>      Pane (the item pane's preview), Card (a grid card's picture)
--   MoonPreviewRules.Layer.<l>     the preview frame's ZIndex layers, bottom to top: Glow (the picture and its glow),
--                                  View (the scene, an icon), Title, Overlay (the controls on the preview: its views'
--                                  track, a gift's tag), so the item never draws over a control (item 188.2)
--   MoonPreviewRules.Source.<s>    Item (a catalogue item), Pass, Pack, Moment (STORE's), Star (an ALBUM card)
--   MoonPreviewRules.spec(item, catalogue, kinds) -> Spec   an item's preview: its kind; the views it offers (a wearable
--       ON ME and ON SHOW, a table item ON TABLE and ON SHOW, a dance, an emote, a title and PHOTO EXTRAS the avatar
--       alone); whether it glows (a piece of its parts in one of kinds.glowFinishes); its animation id (a dance's in
--       kinds.dances, an emote's in kinds.emotes; nil when not uploaded, id 0); a title's words; an icon's id
--   MoonPreviewRules.view(spec, role) -> View?   the view a preview opens on: the pane's first view (ON ME, ON TABLE),
--       a card's ON SHOW where the item has one (the grid shows the items on show, not one avatar per card)
--   MoonPreviewRules.cap(mode, V) -> number      previews updated per frame: LivePreviewsWide in Wide, else
--       LivePreviewsCompact
--   MoonPreviewRules.arbiter(cap) -> Arbiter     the live budget: the handles that asked to move, the pane's first, then
--       the cards from the latest ask; the first `cap` of them move and every other holds its last frame
--       arbiter.want(id, role, on) -> { Change }   a handle asks to move (on) or to hold; the changes to apply
--       arbiter.visible(id, shown) -> { Change }  suspend hidden requests without changing their priority
--       arbiter.drop(id) -> { Change }             a handle gone; the changes (another may move in its place)
--       arbiter.setCap(cap) -> { Change }          the budget changed (the panel's mode)
--       arbiter.isLive(id) -> boolean, arbiter.count() -> number
--   MoonPreviewRules.motion(live, reduced) -> (turn, animate)   a held preview neither turns nor animates; a live one
--       does both, unless reduced motion is on: then it stands still until dragged (n1 "Motion")
--   MoonPreviewRules.advance(yaw, dt, V) -> yaw  one turn every PreviewTurnSeconds, kept within 0..360
--   MoonPreviewRules.dragDegrees(dx, width, V) -> degrees   a drag dx px across a view `width` px wide
--   MoonPreviewRules.stickDegrees(x, dt, V) -> degrees      the right stick's x for dt seconds; 0 within the deadzone
--   MoonPreviewRules.camera(view, card, V) -> Camera   the shop card's lens (card: Kit.Food.Menu.Card), ON TABLE at
--       PreviewTablePitch
--   MoonPreviewRules.union(a, b) -> Box          the box round two boxes (ON ME frames the item with its rig part)
--   MoonPreviewRules.frame(box, aspect, yaw, camera, layout) -> (ex, ey, ez, tx, ty, tz)   the camera's eye and its
--       target: the box's middle, from as far off as fills the view, `yaw` degrees round from the front, at the pitch:
--       the shop card's arithmetic (layout: ReplicatedStorage.DalbitFood.MenuCardLayout's distance and offset, passed in
--       because it lives in another folder). Plain numbers, so a turning preview makes no table a frame
--   MoonPreviewRules.project(point, eye, target, fov, aspect) -> (u, v, depth)   a point's place in the view as shares
--       of its width and height from the top left, and its distance ahead of the eye (not over 0: behind it)
--   MoonPreviewRules.screenBox(points, eye, target, fov, aspect) -> (found, u0, v0, u1, v1)   the view's rect round the
--       points ahead of the eye (found false when none is)
--   MoonPreviewRules.glowLayers(V) -> { Layer }  the glow's frames, largest first: each its size as a share of the glow's
--       spread and its transparency, stacked so the middle shows PreviewGlowAlpha
--   MoonPreviewRules.lift(r, g, b, V) -> (r, g, b)   a lit colour (0..1 channels) PreviewGlowColorBoost toward white
-- Values: V is Kit.MoonPanel's preview tokens (Tokens). Types: Kind, View, Role, Source, Item, Kinds, Spec, Change,
-- Arbiter, Camera, CardLayout, Vec, Box, Layer, Tokens; and Preview and Handle, MoonPreview's handles, typed here so
-- MoonLook's Draw can name them without a require cycle (MoonPreview requires MoonLook).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonPreviewRules. Mirror of studio/player/client/MoonPreviewRules.luau
-- in the project folder.
local MoonLayout = require("./MoonLayout")

local MoonPreviewRules = {}

export type Kind = "Wearable" | "TableItem" | "Dance" | "Emote" | "Title" | "Icon" | "PhotoFilters" | "Card"
export type View = "OnMe" | "OnShow" | "OnTable"
export type Role = "Pane" | "Card"
export type Source = "Item" | "Pass" | "Pack" | "Moment" | "Star"

MoonPreviewRules.Kind = table.freeze({
	Wearable = "Wearable" :: Kind,
	TableItem = "TableItem" :: Kind,
	Dance = "Dance" :: Kind,
	Emote = "Emote" :: Kind,
	Title = "Title" :: Kind,
	Icon = "Icon" :: Kind,
	PhotoFilters = "PhotoFilters" :: Kind,
	Card = "Card" :: Kind,
})
MoonPreviewRules.View = table.freeze({
	OnMe = "OnMe" :: View,
	OnShow = "OnShow" :: View,
	OnTable = "OnTable" :: View,
})
MoonPreviewRules.Role = table.freeze({
	Pane = "Pane" :: Role,
	Card = "Card" :: Role,
})
MoonPreviewRules.Layer = table.freeze({ Glow = 1, View = 2, Title = 3, Overlay = 4 })
MoonPreviewRules.Source = table.freeze({
	Item = "Item" :: Source,
	Pass = "Pass" :: Source,
	Pack = "Pack" :: Source,
	Moment = "Moment" :: Source,
	Star = "Star" :: Source,
})
local KIND, VIEW, ROLE, SOURCE =
	MoonPreviewRules.Kind, MoonPreviewRules.View, MoonPreviewRules.Role, MoonPreviewRules.Source

local FULL_TURN = 360 -- degrees
local FINISH_FIELD = "f" -- a Catalogue.Parts piece's finish (ProfileParts' header)

-- what is previewed: a catalogue id (Item), a Kit.Store key (Pass, Pack, Moment) or a star id (Star); icon, a STORE
-- entry's uploaded icon id (nil until the upload: the caller's placeholder)
export type Item = { key: string, source: Source, icon: number? }
-- the catalogue as far as the rules read it (Catalogue.Items, Parts, PartSlots, Anims, Title)
export type Catalogue = {
	Items: { [string]: { slot: string, name: string } },
	Parts: { [string]: { [string]: any } },
	PartSlots: { [string]: { [string]: any } },
	Anims: { [string]: string },
	Title: string,
}
-- the names the kinds are told by: the dances' and the emotes' uploaded ids by Catalogue.Anims name (Kit.ClubLife.Anim,
-- Kit.Profile.Emotes), the Kit.Profile.Finish names that are Neon, and PHOTO EXTRAS' pass key (Kit.PhotoMode.PassKey)
export type Kinds = {
	dances: { [string]: number },
	emotes: { [string]: number },
	glowFinishes: { [string]: boolean },
	photoPass: string,
}
export type Spec = {
	key: string,
	source: Source,
	kind: Kind,
	views: { View },
	glow: boolean,
	glowFinish: string?,
	anim: number?,
	words: string?,
	icon: number?,
}
export type Change = { id: string, live: boolean }
-- MoonPreview's handles (its header is their contract)
export type Handle = {
	setView: (view: View) -> (),
	live: (on: boolean) -> (),
	turnBy: (degrees: number) -> (),
	filter: (id: string?) -> (),
	keepClear: (px: number) -> (),
	destroy: () -> (),
}
export type Preview = {
	mount: (frame: GuiObject, spec: Spec, role: Role) -> Handle,
	setMode: (mode: MoonLayout.Mode) -> (),
	liveCount: () -> number,
	destroy: () -> (),
}
export type Arbiter = {
	want: (id: string, role: Role, on: boolean) -> { Change },
	visible: (id: string, shown: boolean) -> { Change },
	drop: (id: string) -> { Change },
	setCap: (cap: number) -> { Change },
	isLive: (id: string) -> boolean,
	count: () -> number,
}
export type Camera = { FieldOfView: number, Fill: number, Yaw: number, Pitch: number }
export type Vec = { x: number, y: number, z: number }
export type Box = { lo: Vec, hi: Vec }
export type Layer = { share: number, transparency: number }
export type Tokens = {
	LivePreviewsWide: number,
	LivePreviewsCompact: number,
	PreviewTurnSeconds: number,
	PreviewTablePitch: number,
	PreviewDragDegrees: number,
	PreviewStickDegrees: number,
	PreviewStickDeadzone: number,
	PreviewGlowColorBoost: number,
	PreviewGlowLayers: number,
	PreviewGlowSpread: number,
	PreviewGlowAlpha: number,
}
-- the shop card's camera (Kit.Food.Menu.Card), as far as the preview reads it
export type CardCamera = { FieldOfView: number, Fill: number, Yaw: number, Pitch: number }
-- MenuCardLayout's framing arithmetic (C: a Camera)
export type CardLayout = {
	distance: (sx: number, sy: number, sz: number, aspect: number, C: any) -> number,
	offset: (distance: number, yaw: number, C: any) -> (number, number, number),
}

-- ---------------------------------------------------------------- kinds

-- the first piece of an item's own parts in a glowing finish, or nil
local function glowFinish(parts: { [string]: any }?, glowFinishes: { [string]: boolean }): string?
	local pieces = if parts ~= nil then parts.pieces else nil
	if type(pieces) ~= "table" then
		return nil
	end
	for _, piece in pieces do
		local f = if type(piece) == "table" then piece[FINISH_FIELD] else nil
		if type(f) == "string" and glowFinishes[f] == true then
			return f
		end
	end
	return nil
end

-- a catalogue item's spec: played (its Catalogue.Anims name), the title slot, then worn (`on`) or on the table (`house`)
local function itemSpec(item: Item, catalogue: Catalogue, kinds: Kinds): Spec
	local entry = catalogue.Items[item.key]
	local spec: Spec = { key = item.key, source = item.source, kind = KIND.Icon, views = {}, glow = false }
	if entry == nil then
		return spec
	end
	local anim = catalogue.Anims[item.key]
	if anim ~= nil and (kinds.dances[anim] ~= nil or kinds.emotes[anim] ~= nil) then
		local dance = kinds.dances[anim] ~= nil
		local id = if dance then kinds.dances[anim] else kinds.emotes[anim]
		spec.kind = if dance then KIND.Dance else KIND.Emote
		spec.views = { VIEW.OnMe }
		spec.anim = if id ~= nil and id ~= 0 then id else nil
		return spec
	end
	if entry.slot == catalogue.Title then
		spec.kind, spec.views, spec.words = KIND.Title, { VIEW.OnMe }, entry.name
		return spec
	end
	local own, slot = catalogue.Parts[item.key], catalogue.PartSlots[entry.slot]
	local on = if own ~= nil and own.on ~= nil then own.on elseif slot ~= nil then slot.on else nil
	local house = if own ~= nil and own.house ~= nil then own.house elseif slot ~= nil then slot.house else nil
	if own ~= nil and on ~= nil then
		spec.kind, spec.views = KIND.Wearable, { VIEW.OnMe, VIEW.OnShow }
	elseif own ~= nil and house ~= nil then
		spec.kind, spec.views = KIND.TableItem, { VIEW.OnTable, VIEW.OnShow }
	else
		return spec
	end
	spec.glowFinish = glowFinish(own, kinds.glowFinishes)
	spec.glow = spec.glowFinish ~= nil
	return spec
end

function MoonPreviewRules.spec(item: Item, catalogue: Catalogue, kinds: Kinds): Spec
	if item.source == SOURCE.Item then
		return itemSpec(item, catalogue, kinds)
	elseif item.source == SOURCE.Star then
		return { key = item.key, source = item.source, kind = KIND.Card, views = {}, glow = false }
	elseif item.source == SOURCE.Pass and item.key == kinds.photoPass then
		return { key = item.key, source = item.source, kind = KIND.PhotoFilters, views = { VIEW.OnMe }, glow = false }
	end
	return { key = item.key, source = item.source, kind = KIND.Icon, views = {}, glow = false, icon = item.icon }
end

function MoonPreviewRules.view(spec: Spec, role: Role): View?
	if role == ROLE.Card and table.find(spec.views, VIEW.OnShow) ~= nil then
		return VIEW.OnShow
	end
	return spec.views[1]
end

-- ---------------------------------------------------------------- the live budget

function MoonPreviewRules.cap(mode: MoonLayout.Mode, V: Tokens): number
	return if mode == MoonLayout.Mode.Wide then V.LivePreviewsWide else V.LivePreviewsCompact
end

type Ask = { id: string, role: Role, at: number }

-- the asks in the order they get the budget: the pane's before the cards', each the latest ask first
local function ranked(asks: { [string]: Ask }, hidden: { [string]: boolean }): { Ask }
	local list: { Ask } = {}
	for _, ask in asks do
		if hidden[ask.id] ~= true then
			table.insert(list, ask)
		end
	end
	table.sort(list, function(a: Ask, b: Ask): boolean
		if a.role ~= b.role then
			return a.role == ROLE.Pane
		end
		return a.at > b.at
	end)
	return list
end

function MoonPreviewRules.arbiter(cap: number): Arbiter
	local asks: { [string]: Ask } = {}
	local hidden: { [string]: boolean } = {}
	local live: { [string]: boolean } = {}
	local budget, clock = cap, 0

	-- the live set again; the changes against the last
	local function settle(): { Change }
		local now: { [string]: boolean } = {}
		for i, ask in ranked(asks, hidden) do
			if i > budget then
				break
			end
			now[ask.id] = true
		end
		local changes: { Change } = {}
		for id in live do
			if now[id] == nil then
				table.insert(changes, { id = id, live = false })
			end
		end
		for id in now do
			if live[id] == nil then
				table.insert(changes, { id = id, live = true })
			end
		end
		live = now
		return changes
	end

	local arbiter: Arbiter = {
		want = function(id: string, role: Role, on: boolean): { Change }
			if on then
				clock += 1
				asks[id] = { id = id, role = role, at = clock }
			else
				asks[id] = nil
			end
			return settle()
		end,
		visible = function(id: string, shown: boolean): { Change }
			hidden[id] = not shown
			return settle()
		end,
		drop = function(id: string): { Change }
			hidden[id] = nil
			asks[id] = nil
			return settle()
		end,
		setCap = function(n: number): { Change }
			budget = n
			return settle()
		end,
		isLive = function(id: string): boolean
			return live[id] == true
		end,
		count = function(): number
			local n = 0
			for _ in live do
				n += 1
			end
			return n
		end,
	}
	return arbiter
end

-- ---------------------------------------------------------------- motion

function MoonPreviewRules.motion(live: boolean, reduced: boolean): (boolean, boolean)
	local moving = live and not reduced
	return moving, moving
end

function MoonPreviewRules.advance(yaw: number, dt: number, V: Tokens): number
	return (yaw + FULL_TURN * dt / V.PreviewTurnSeconds) % FULL_TURN
end

function MoonPreviewRules.dragDegrees(dx: number, width: number, V: Tokens): number
	if width <= 0 then
		return 0
	end
	return dx / width * V.PreviewDragDegrees
end

function MoonPreviewRules.stickDegrees(x: number, dt: number, V: Tokens): number
	if math.abs(x) < V.PreviewStickDeadzone then
		return 0
	end
	return x * V.PreviewStickDegrees * dt
end

-- ---------------------------------------------------------------- framing

function MoonPreviewRules.camera(view: View?, card: CardCamera, V: Tokens): Camera
	return {
		FieldOfView = card.FieldOfView,
		Fill = card.Fill,
		Yaw = card.Yaw,
		Pitch = if view == VIEW.OnTable then V.PreviewTablePitch else card.Pitch,
	}
end

function MoonPreviewRules.union(a: Box, b: Box): Box
	return {
		lo = { x = math.min(a.lo.x, b.lo.x), y = math.min(a.lo.y, b.lo.y), z = math.min(a.lo.z, b.lo.z) },
		hi = { x = math.max(a.hi.x, b.hi.x), y = math.max(a.hi.y, b.hi.y), z = math.max(a.hi.z, b.hi.z) },
	}
end

function MoonPreviewRules.frame(
	box: Box,
	aspect: number,
	yaw: number,
	camera: Camera,
	layout: CardLayout
): (number, number, number, number, number, number)
	local lo, hi = box.lo, box.hi
	local tx, ty, tz = (lo.x + hi.x) / 2, (lo.y + hi.y) / 2, (lo.z + hi.z) / 2
	local distance = layout.distance(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z, aspect, camera)
	local x, y, z = layout.offset(distance, yaw, camera)
	return tx + x, ty + y, tz + z, tx, ty, tz
end

local function sub(a: Vec, b: Vec): (number, number, number)
	return a.x - b.x, a.y - b.y, a.z - b.z
end

local function unit(x: number, y: number, z: number): (number, number, number)
	local n = math.sqrt(x * x + y * y + z * z)
	if n == 0 then
		return 0, 0, 0
	end
	return x / n, y / n, z / n
end

function MoonPreviewRules.project(
	point: Vec,
	eye: Vec,
	target: Vec,
	fov: number,
	aspect: number
): (number, number, number)
	local fx, fy, fz = unit(sub(target, eye))
	-- right = forward x world up (0, 1, 0); up = right x forward
	local rx, ry, rz = unit(-fz, 0, fx)
	local ux, uy, uz = ry * fz - rz * fy, rz * fx - rx * fz, rx * fy - ry * fx
	local dx, dy, dz = sub(point, eye)
	local depth = dx * fx + dy * fy + dz * fz
	if depth <= 0 then
		return 0, 0, depth
	end
	local half = math.tan(math.rad(fov) / 2)
	local cx = (dx * rx + dy * ry + dz * rz) / (depth * half * aspect)
	local cy = (dx * ux + dy * uy + dz * uz) / (depth * half)
	return (1 + cx) / 2, (1 - cy) / 2, depth
end

function MoonPreviewRules.screenBox(
	points: { Vec },
	eye: Vec,
	target: Vec,
	fov: number,
	aspect: number
): (boolean, number, number, number, number)
	local u0, v0, u1, v1 = math.huge, math.huge, -math.huge, -math.huge
	for _, p in points do
		local u, v, depth = MoonPreviewRules.project(p, eye, target, fov, aspect)
		if depth > 0 then
			u0, v0, u1, v1 = math.min(u0, u), math.min(v0, v), math.max(u1, u), math.max(v1, v)
		end
	end
	return u0 <= u1, u0, v0, u1, v1
end

-- ---------------------------------------------------------------- the glow

function MoonPreviewRules.glowLayers(V: Tokens): { Layer }
	local n = V.PreviewGlowLayers
	-- n frames of one transparency t stack to 1 - t ^ n at the middle, where all of them overlap
	local t = (1 - V.PreviewGlowAlpha) ^ (1 / n)
	local layers: { Layer } = {}
	for k = 1, n do
		table.insert(layers, { share = (n - k + 1) / n, transparency = t })
	end
	return layers
end

function MoonPreviewRules.lift(r: number, g: number, b: number, V: Tokens): (number, number, number)
	local s = V.PreviewGlowColorBoost
	return r + (1 - r) * s, g + (1 - g) * s, b + (1 - b) * s
end

return table.freeze(MoonPreviewRules)
