--!strict
-- The MOON panel's STORE tab (README section 30; brief 61 items 15, 110 and 126, S5; the boards Store, StoreToday,
-- PhoneStore and States C, E, L, M and O): what MOONLIGHT sells for Robux, as icon tiles in three groups (PASSES, MOON
-- PACKS, MOMENTS; MoonStoreRules, pure), the picked one in the panel's MoonPane.
--   Wide: two lanes ColumnGap apart (MoonLayout.columns at the panel's width): the tile lane (the slot index's and the
--   grid's width together; a MoonScroller: each group's heading on the TITLE tier with its TAG at the right, then its
--   tiles TileColumns across, MoonCard.tile with its kind's glyph until the icon uploads return) and the pane. A tap on
--   a tile picks it (its ring lit) and shows it in the pane, the gamepad's selection moving to the pane's focus target
--   (BUY: the Focus board's STORE TILE row). While no product has an id the lane opens on StoreOffSale's line, every
--   tile dimmed, and the pane says NOT ON SALE YET.
--   Compact (phone and tablet): the tiles CardColumns across; a tap opens the item full width, BACK (TERTIARY) inside
--   its preview, as SHOP's compact view does.
--   The pane's STORE extras (MoonStoreRules.extras on PaneItem.extras, drawn by MoonPaneExtras): the VIP set's pieces
--   under the VIP pass's preview (a pick wears it there: MoonShopTab.specOf), PHOTO EXTRAS' filters, and in a moment's
--   pane every moment's row (BUY on one picks its tile and presses BUY there), the VIP's daily confetti and NOW and the
--   queue. The moment on show reads NOW at MOMENTS' heading too. Every Robux spend is the pane's (BUY R$ n, ROBUX
--   roles; a pack's GIFT: GIFT TO, CONFIRM R$ n, then Roblox's prompt).
--   MoonStoreTab.render(b, draw)          tab box b drawn from draw.state (b already cleared); B (draw.back) steps
--                                         back in the pane first, then from a compact open tile to the grid
--   MoonStoreTab.focusOn(draw, target)    GET MOON and VIEW PASS (target a MoonPaneRules.Store): STORE shown on its
--                                         tile (MoonStoreRules.targetKey: the first pack, the GIFT PASS), picked in
--                                         Wide and scrolled to; the panel's wiring passes it to pane.setStore
-- The requests are the profile server's actions (Kit.Profile.Actions) through draw.send: the pane's BuyRobux, and
-- FreeMoment from the free row. The tab redraws when the player enters or leaves ECLIPSE (a connection held for the tab
-- box, look.connect).
-- The tab box's height: as SHOP's (MoonShopTab's header): the panel gives a full-height tab a box of the body's fixed
-- height (MoonTabs' "Full" sizing) and the lanes fill it, so the body has no scroll room past them.
-- State: per panel (weak keys on its draw) the picked tile, the tile open in compact and a hand-off's scroll. Every
-- render draws the lanes anew; the scrollers end at the box's next clear, the pane taken out first.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonStoreTab. Mirror of studio/player/client/MoonStoreTab.luau in the
-- project folder.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local Catalogue = require("../DalbitShared/Catalogue")
local Kit = require("../DalbitShared/Kit")
local SayOnce = require("../DalbitShared/SayOnce")

local HudIcons = require("./HudIcons")
local PhotoExtrasRules = require("./PhotoExtrasRules")
local HudText = require("./HudText")
local MoonCard = require("./MoonCard")
local MoonHeadings = require("./MoonHeadings")
local MoonHudState = require("./MoonHudState")
local MoonLayout = require("./MoonLayout")
local MoonLook = require("./MoonLook")
local MoonNames = require("./MoonNames")
local MoonPane = require("./MoonPane")
local MoonPaneRules = require("./MoonPaneRules")
local MoonParts = require("./MoonParts")
local MoonPreviewRules = require("./MoonPreviewRules")
local MoonScroll = require("./MoonScroll")
local MoonScroller = require("./MoonScroller")
local MoonShopRules = require("./MoonShopRules")
local MoonShopTab = require("./MoonShopTab")
local MoonStoreRules = require("./MoonStoreRules")
local MoonType = require("./MoonType")

type Draw = MoonLook.Draw
type Tile = MoonStoreRules.Tile

local MoonStoreTab = {}

local MODULE = "MoonStoreTab: "
local TIER = MoonType.Tier
local ROW = MoonStoreRules.RowKind
local KIND = MoonPaneRules.Kind
local GLYPH = HudIcons.Name
local CARD = MoonCard.State
local CLEAR = 1
local RIGHT = Enum.TextXAlignment.Right
local IN_ECLIPSE = Kit.ClubLife.Client.InClubAttribute
-- STORE's previews are icons (MoonPreviewRules.spec of a Pass, Pack or Moment), never a catalogue item's lit parts
local KINDS = MoonShopRules.kinds(Kit, function(): boolean
	return false
end)
local say = SayOnce.new(warn)
-- PHOTO EXTRAS' filters in their order (Kit.PhotoMode.Filters), the pick-one track under its sample shot
local FILTERS: { MoonStoreRules.Filter } = {}
do
	local orders: { [string]: number } = {}
	for id, f in Kit.PhotoMode.Filters do
		orders[id] = f.Order
	end
	for _, id in PhotoExtrasRules.ordered(orders) do
		table.insert(FILTERS, { id = id, word = Kit.PhotoMode.Filters[id].Chip })
	end
end

-- what the tab keeps per panel (State in the header)
type Memo = { picked: string?, open: string?, scroll: string? }
local memos: { [Draw]: Memo } = {}
setmetatable(memos, { __mode = "k" })

local function memoOf(draw: Draw): Memo
	local memo = memos[draw]
	if memo == nil then
		local made: Memo = { picked = nil, open = nil, scroll = nil }
		memos[draw] = made
		return made
	end
	return memo
end

local function clearFrame(): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = CLEAR
	f.BorderSizePixel = 0
	return f
end

-- what one draw of the lanes holds: the store's sections and groups, the lane's rows, the tiles built, the pick
type Lanes = {
	draw: Draw,
	memo: Memo,
	s: MoonStoreRules.Sections,
	groups: { MoonStoreRules.Group },
	rows: { MoonStoreRules.LaneRow },
	heights: { number },
	extras: MoonStoreRules.ExtrasContext,
	pane: MoonPane.Pane,
	tiles: { [string]: MoonCard.Card },
	picked: string?,
	paneLane: Frame?,
	grid: MoonScroller.Scroller?,
	compact: boolean,
}

-- a tile's icon until the uploads return: its kind's house glyph
local function glyphOf(kind: MoonPaneRules.Kind): string
	return if kind == KIND.Pass then GLYPH.badge elseif kind == KIND.Pack then GLYPH.moon else GLYPH.sparkle
end

local buyMoment: (l: Lanes, key: string) -> ()

local function paneItemOf(l: Lanes, t: Tile): MoonPaneRules.PaneItem
	local V = l.draw.V
	local spec = MoonPreviewRules.spec({ key = t.key, source = MoonStoreRules.source(t.kind) }, Catalogue, KINDS)
	local extras = MoonStoreRules.extras(t, l.s, l.extras, V)
	extras.specOf = MoonShopTab.specOf
	extras.buy = function(key: string)
		buyMoment(l, key)
	end
	return MoonStoreRules.paneItem(t, V, spec, extras)
end

local function restState(t: Tile, picked: boolean): MoonParts.CardState
	return if picked then CARD.Selected elseif t.dim then CARD.Dim else CARD.Rest
end

-- a tile picked: its ring lit, the last one's back at rest, the item in the pane
local function pick(l: Lanes, t: Tile)
	local was = l.picked
	l.picked, l.memo.picked = t.key, t.key
	local old = if was ~= nil then l.tiles[was] else nil
	local oldTile = MoonStoreRules.find(l.s, was)
	if old ~= nil and oldTile ~= nil then
		old.state(restState(oldTile, false))
	end
	local made = l.tiles[t.key]
	if made ~= nil then
		made.state(CARD.Selected)
	end
	if l.paneLane ~= nil then
		l.pane.show(paneItemOf(l, t), l.paneLane :: Frame)
	end
end

-- a tap on a tile: compact opens it full width; wide picks it, the gamepad's selection moving on to the pane
local function tapped(l: Lanes, t: Tile, root: GuiObject)
	if l.compact then
		l.memo.open = t.key
		l.draw.render()
		return
	end
	pick(l, t)
	local target = l.pane.focus()
	if target ~= nil and GuiService.SelectedObject == root then
		GuiService.SelectedObject = target
	end
end

-- a row of tiles, `columns` across CardGap apart
local function tileRow(l: Lanes, into: Frame, r: MoonStoreRules.LaneRow)
	local draw = l.draw
	local V = draw.V
	local columns = if l.compact then V.CardColumns else V.TileColumns
	local gap = V.CardGap
	draw.look.list(into, gap, true)
	for i, t in r.tiles do
		local card: MoonCard.Card? = nil
		card = MoonCard.tile(into, {
			name = t.name,
			price = t.price,
			mark = t.mark,
			V = V,
			glyph = glyphOf(t.kind),
			onActivated = function()
				if card ~= nil then
					tapped(l, t, card.root)
				end
			end,
		})
		local made = card :: MoonCard.Card
		made.root.Size = UDim2.new(1 / columns, -gap * (columns - 1) / columns, 1, 0)
		made.root.LayoutOrder = i
		made.state(restState(t, t.key == l.picked))
		l.tiles[t.key] = made
		local focus = draw.focus
		if focus ~= nil and (focus.first == nil or t.key == l.picked) then
			focus.first = made.root
		end
	end
end

local function atLeft(label: TextLabel)
	label.AnchorPoint, label.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
end

-- a group's heading: its word on the TITLE tier; at the right its TAG, or NOW and the moment on show; in the row's
-- words frame (MoonHeadings: hidden while the row is partly past a scroll edge)
local function heading(l: Lanes, row: Frame, g: MoonStoreRules.Group)
	local look, D = l.draw.look, l.draw.D
	local into = MoonHeadings.words(row)
	atLeft(look.text(into, TIER.Title, g.heading))
	if g.tag == nil then
		return
	end
	local holder = clearFrame()
	holder.AutomaticSize = Enum.AutomaticSize.X
	holder.AnchorPoint, holder.Position, holder.Size = Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.fromScale(0, 1)
	local list = look.list(holder, D.RowGap, true)
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	look.place(look.text(nil, TIER.Tag, g.tag :: string), holder)
	if g.now ~= nil then
		look.place(look.text(nil, TIER.Value, g.now :: string, { align = RIGHT }), holder)
	end
	holder.Parent = into
end

local function buildRow(l: Lanes, into: Frame, r: MoonStoreRules.LaneRow)
	local look, V = l.draw.look, l.draw.V
	if r.kind == ROW.Tiles then
		tileRow(l, into, r)
	elseif r.kind == ROW.Heading and r.group ~= nil then
		heading(l, into, l.groups[r.group :: number])
	elseif r.kind == ROW.Notice then
		atLeft(look.text(into, TIER.Body, V.StoreOffSale))
	end
end

-- the tile lane: the rows of MoonStoreRules.lane in a MoonScroller
local function tileLane(l: Lanes, laneFrame: Frame): MoonScroller.Scroller
	local V, D = l.draw.V, l.draw.D
	local columns = if l.compact then V.CardColumns else V.TileColumns
	l.rows = MoonStoreRules.lane(
		l.s,
		l.groups,
		columns,
		{ line = D.LabelHeight, head = D.ListLineHeight, tile = V.TileHeight }
	)
	local rows: { MoonScroller.Row } = {}
	l.heights = {}
	for _, r in l.rows do
		table.insert(l.heights, r.height)
		table.insert(rows, {
			height = r.height,
			build = function(into: Frame)
				buildRow(l, into, r)
			end,
		})
	end
	local fade = MoonLayout.scrollFade(l.draw.state.phone, V) -- a phone's bottom fade
	local scroller = MoonScroller.new(laneFrame, { rows = rows, gap = V.CardGap, V = V, fade = fade })
	l.grid = scroller
	return scroller
end

-- a hand-off's scroll (focusOn): the lane brought to its tile's row, once
local function firstScroll(l: Lanes)
	local key = l.memo.scroll
	if key == nil then
		return
	end
	l.memo.scroll = nil
	local row = MoonStoreRules.tileRow(l.rows, key)
	if row == nil then
		say("NoTarget", MODULE .. "a STORE hand-off's tile isn't in the lane; STORE opens at its top")
		return
	end
	if l.grid ~= nil then
		MoonScroll.toRow(l.grid :: MoonScroller.Scroller, l.heights, l.draw.V.CardGap, row)
	end
end

-- the scrollers end at the box's next clear, with the pane taken out first
local function onClear(b: Frame, draw: Draw, pane: MoonPane.Pane, scrollers: { MoonScroller.Scroller })
	local stop: (() -> ())? = nil
	stop = draw.look.beforeClear(b, function()
		pane.detach()
		for _, s in scrollers do
			s.destroy()
		end
		if stop ~= nil then
			stop()
		end
	end)
end

local function lane(parent: Frame, width: number): Frame
	local f = clearFrame()
	f.Size = UDim2.new(0, width, 1, 0)
	f.Parent = parent
	return f
end

local function wide(l: Lanes, b: Frame, root: Frame)
	local V = l.draw.V
	local cols = MoonLayout.columns(l.draw.state.panelW, V)
	local list = l.draw.look.list(root, V.ColumnGap, true)
	list.VerticalAlignment = Enum.VerticalAlignment.Top
	local tilesLane, paneLane = lane(root, cols.index + V.ColumnGap + cols.grid), lane(root, cols.pane)
	tilesLane.LayoutOrder, paneLane.LayoutOrder = 1, 2
	l.paneLane = paneLane
	onClear(b, l.draw, l.pane, { tileLane(l, tilesLane) })
	firstScroll(l)
	local t = MoonStoreRules.find(l.s, l.picked)
	if t == nil then
		t = l.s.passes[1]
	end
	if t ~= nil then
		pick(l, t)
	end
end

local function compactView(l: Lanes, b: Frame, root: Frame)
	local draw = l.draw
	local look = draw.look
	look.list(root, draw.D.RowGap)
	local open = MoonStoreRules.find(l.s, l.memo.open)
	if open == nil then
		local laneFrame = clearFrame()
		laneFrame.Size = UDim2.fromScale(1, 1)
		look.place(laneFrame, root)
		onClear(b, draw, l.pane, { tileLane(l, laneFrame) })
		firstScroll(l)
		return
	end
	local function toGrid()
		l.memo.open = nil
		draw.render()
	end
	draw.back = function(): boolean
		l.pane.stepBack()
		return true
	end
	local holder = clearFrame()
	holder.Size = UDim2.fromScale(1, 1)
	look.place(holder, root)
	l.pane.show(paneItemOf(l, open), holder, { back = toGrid })
	onClear(b, draw, l.pane, {})
	local focus = draw.focus
	if focus ~= nil then
		focus.first = l.pane.backButton()
	end
end

-- BUY on a moment's row in a moment's pane: its tile picked (compact: opened), then BUY pressed there
buyMoment = function(l: Lanes, key: string)
	local t = MoonStoreRules.find(l.s, key)
	if t == nil then
		say("NoMoment", MODULE .. "a moment's row names no tile; nothing bought")
		return
	end
	if l.compact then
		l.memo.open = key
		l.draw.render()
	else
		pick(l, t)
	end
	l.pane.act(MoonPaneRules.Act.Buy)
end

-- the tab redraws when the player enters or leaves ECLIPSE, while it is the tab shown
local function watchEclipse(b: Frame, draw: Draw)
	draw.look.connect(
		b,
		Players.LocalPlayer:GetAttributeChangedSignal(IN_ECLIPSE):Connect(function()
			if draw.state.shown == MoonNames.Tab.Store then -- the box's rows stay until it is drawn anew
				draw.render()
			end
		end)
	)
end

function MoonStoreTab.render(b: Frame, draw: Draw)
	local look, state, V = draw.look, draw.state, draw.V
	local view = state.view
	if view == nil then
		look.note(b, HudText.Role.Disabled, V.Unavailable)
		return
	end
	watchEclipse(b, draw)
	local inEclipse = Players.LocalPlayer:GetAttribute(IN_ECLIPSE) == true
	local s = MoonStoreRules.sections(view, Kit.Store, V, MoonStoreRules.orderOf(Kit.Store), inEclipse)
	local memo = memoOf(draw)
	local catalogue = state.catalogue
	local l: Lanes = {
		draw = draw,
		memo = memo,
		s = s,
		groups = MoonStoreRules.groups(s, V),
		rows = {},
		heights = {},
		extras = {
			set = if catalogue ~= nil then MoonStoreRules.vipItems(catalogue, Catalogue.Sale.Vip) else {},
			vipPass = Kit.Store.VipPass,
			photoPass = Kit.PhotoMode.PassKey,
			filters = FILTERS,
		},
		pane = MoonPane.of(draw),
		tiles = {},
		picked = memo.picked,
		paneLane = nil,
		grid = nil,
		compact = draw.mode ~= nil and draw.mode ~= MoonLayout.Mode.Wide,
	}
	draw.back = l.pane.back
	local root = clearFrame()
	root.Size = UDim2.fromScale(1, 1) -- the box's fixed height (header comment)
	look.place(root, b)
	if l.compact then
		compactView(l, b, root)
	else
		wide(l, b, root)
	end
end

function MoonStoreTab.focusOn(draw: Draw, target: MoonPaneRules.Store)
	local memo = memoOf(draw)
	local key = MoonStoreRules.targetKey(target, Kit.Store)
	memo.picked, memo.scroll, memo.open = key, key, nil
	MoonHudState.chooseTab(draw.state, MoonNames.Tab.Store, draw.V.EventsTab)
	draw.render()
end

MoonStoreTab.InEclipse = IN_ECLIPSE
function MoonStoreTab.item(draw: Draw, s: MoonStoreRules.Sections, t: Tile): MoonPaneRules.PaneItem
	local cat = draw.state.catalogue
	local extra = MoonStoreRules.extras(t, s, {
		set = if cat ~= nil then MoonStoreRules.vipItems(cat, Catalogue.Sale.Vip) else {},
		vipPass = Kit.Store.VipPass,
		photoPass = Kit.PhotoMode.PassKey,
		filters = FILTERS,
	}, draw.V)
	local spec = MoonPreviewRules.spec({ key = t.key, source = MoonStoreRules.source(t.kind) }, Catalogue, KINDS)
	return MoonStoreRules.paneItem(t, draw.V, spec, extra)
end
return table.freeze(MoonStoreTab)
