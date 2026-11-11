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
--   Compact (phone and tablet): the tiles CardColumns across; a tap opens the item full width under BACK (TERTIARY),
--   as SHOP's compact view does.
--   Under MOMENTS' tiles: the VIP's daily confetti (its line, then FREE, or its status: ECLIPSE ONLY, FULL) and the
--   queue while any moment waits (NEXT and a line per waiting moment). The moment on show reads NOW at MOMENTS'
--   heading. Every Robux spend is the pane's (BUY R$ n, ROBUX roles; a pack's GIFT: GIFT TO, CONFIRM R$ n, then
--   Roblox's prompt).
--   MoonStoreTab.render(b, draw)          tab box b drawn from draw.state (b already cleared); B (draw.back) steps
--                                         back in the pane first, then from a compact open tile to the grid
--   MoonStoreTab.focusOn(draw, target)    GET MOON and VIEW PASS (target a MoonPaneRules.Store): STORE shown on its
--                                         tile (MoonStoreRules.targetKey: the first pack, the GIFT PASS), picked in
--                                         Wide and scrolled to; the panel's wiring passes it to pane.setStore
-- The requests are the profile server's actions (Kit.Profile.Actions) through draw.send: the pane's BuyRobux, and
-- FreeMoment from the free row. The tab redraws when the player enters or leaves ECLIPSE (a connection held for the tab
-- box, look.connect). The pane draws no STORE extras yet (PaneItem.extras: the VIP set, the queue): a moment whose
-- status stands in for its price reads NOT ON SALE YET in the pane, with a warning once.
-- The tab box's height: as SHOP's (MoonShopTab's header): the box's own when fixed, else PanelHeightFull less the
-- header and the panel's padding, with a warning once.
-- State: per panel (weak keys on its draw) the picked tile, the tile open in compact and a hand-off's scroll. Every
-- render draws the lanes anew; the scrollers end at the box's next clear, the pane taken out first.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonStoreTab. Mirror of studio/player/client/MoonStoreTab.luau in the
-- project folder.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local Catalogue = require("../DalbitShared/Catalogue")
local Kit = require("../DalbitShared/Kit")
local SayOnce = require("../DalbitShared/SayOnce")

local HudChips = require("./HudChips")
local HudIcons = require("./HudIcons")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local MoonCard = require("./MoonCard")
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
local REQUEST = Kit.Profile.Actions
local IN_ECLIPSE = Kit.ClubLife.Client.InClubAttribute
-- STORE's previews are icons (MoonPreviewRules.spec of a Pass, Pack or Moment), never a catalogue item's lit parts
local KINDS = MoonShopRules.kinds(Kit, function(): boolean
	return false
end)
local say = SayOnce.new(warn)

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
	set: { string },
	pane: MoonPane.Pane,
	tiles: { [string]: MoonCard.Card },
	picked: string?,
	paneLane: Frame?,
	grid: MoonScroller.Scroller?,
	compact: boolean,
}

-- the lanes' height: the box's own when the panel fixes it, else the full tab's reference height (header comment)
local function laneHeight(b: Frame, draw: Draw): UDim
	if b.AutomaticSize ~= Enum.AutomaticSize.Y and b.AutomaticSize ~= Enum.AutomaticSize.XY then
		return UDim.new(1, 0)
	end
	say("BoxHeight", MODULE .. "the tab box sizes to its content; the lanes take the full tab's height from Kit")
	local V = draw.V
	return UDim.new(0, V.PanelHeightFull - V.HeaderHeight - 2 * V.PanelPadding)
end

-- a tile's icon until the uploads return: its kind's house glyph
local function glyphOf(kind: MoonPaneRules.Kind): string
	return if kind == KIND.Pass then GLYPH.badge elseif kind == KIND.Pack then GLYPH.moon else GLYPH.sparkle
end

local function paneItemOf(l: Lanes, t: Tile): MoonPaneRules.PaneItem
	local V = l.draw.V
	local spec = MoonPreviewRules.spec({ key = t.key, source = MoonStoreRules.source(t.kind) }, Catalogue, KINDS)
	if t.kind == KIND.Moment and not t.sale and not t.dim then
		say(
			"MomentStatus",
			MODULE .. "the pane has no status word yet; a FULL or ECLIPSE ONLY moment reads NOT ON SALE YET"
		)
	end
	local extras = MoonStoreRules.extras(t, l.s, l.set, Kit.Store.VipPass)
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

-- words at a row's right end, centred down it
local function atRight(label: TextLabel)
	label.AnchorPoint, label.Position = Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5)
end

local function atLeft(label: TextLabel)
	label.AnchorPoint, label.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
end

-- a group's heading: its word on the TITLE tier; at the right its TAG, or NOW and the moment on show
local function heading(l: Lanes, into: Frame, g: MoonStoreRules.Group)
	local look, D = l.draw.look, l.draw.D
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

-- the VIP's daily confetti: its name over FREE ONCE A DAY, then FREE, or the status in its place
local function freeRow(l: Lanes, into: Frame, free: MoonStoreRules.Free)
	local draw = l.draw
	local look, V = draw.look, draw.V
	local stack = clearFrame()
	stack.AutomaticSize = Enum.AutomaticSize.XY
	stack.AnchorPoint, stack.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
	look.list(stack, 0)
	look.place(look.text(nil, TIER.Item, V.StoreFreeLine), stack)
	look.place(look.text(nil, TIER.Value, V.StoreFreeOnce), stack)
	stack.Parent = into
	if not free.ready then
		atRight(look.text(into, TIER.Tag, if free.status ~= nil then free.status else V.StoreFull))
		return
	end
	local chip = HudChips.chip(into, {
		text = V.StoreFree,
		kind = HudNames.ChipKind.RowAction,
		role = HudNames.ButtonRole.Secondary,
		width = V.MainButtonWidth,
		onActivated = function()
			draw.send(REQUEST.FreeMoment)
		end,
	})
	chip.root.AnchorPoint, chip.root.Position = Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5)
end

local function buildRow(l: Lanes, into: Frame, r: MoonStoreRules.LaneRow)
	local look, V = l.draw.look, l.draw.V
	if r.kind == ROW.Tiles then
		tileRow(l, into, r)
	elseif r.kind == ROW.Heading and r.group ~= nil then
		heading(l, into, l.groups[r.group :: number])
	elseif r.kind == ROW.Notice then
		atLeft(look.text(into, TIER.Body, V.StoreOffSale))
	elseif r.kind == ROW.Free and l.s.free ~= nil then
		freeRow(l, into, l.s.free :: MoonStoreRules.Free)
	elseif r.kind == ROW.Next then
		atLeft(look.text(into, TIER.Title, V.StoreNext))
	elseif r.kind == ROW.Queued and r.words ~= nil then
		atLeft(look.text(into, TIER.Body, r.words :: string))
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
		{ line = D.LabelHeight, tile = V.TileHeight, free = D.TargetHeight }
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
	local scroller = MoonScroller.new(laneFrame, { rows = rows, gap = V.CardGap, V = V })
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
		if not l.pane.back() then
			toGrid()
		end
		return true
	end
	local back = HudChips.chip(nil, {
		text = draw.V.Back,
		role = HudNames.ButtonRole.Tertiary,
		onActivated = toGrid,
	})
	look.place(back.root, root)
	local holder = clearFrame()
	holder.Size = UDim2.new(1, 0, 1, -(back.root.Size.Y.Offset + draw.D.RowGap))
	look.place(holder, root)
	l.pane.show(paneItemOf(l, open), holder)
	onClear(b, draw, l.pane, {})
	local focus = draw.focus
	if focus ~= nil then
		focus.first = back.root
	end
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
		set = if catalogue ~= nil then MoonStoreRules.vipSet(catalogue, Catalogue.Sale.Vip) else {},
		pane = MoonPane.of(draw),
		tiles = {},
		picked = memo.picked,
		paneLane = nil,
		grid = nil,
		compact = draw.mode ~= nil and draw.mode ~= MoonLayout.Mode.Wide,
	}
	draw.back = l.pane.back
	local root = clearFrame()
	root.Size = UDim2.new(UDim.new(1, 0), laneHeight(b, draw))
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

return table.freeze(MoonStoreTab)
