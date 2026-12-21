--!strict
-- The MOON panel's SHOP tab (README section 30; brief 61 items 108, 109, 110 and 123; the boards Shop, Inputs, Worst,
-- Wide1440, Tablet, PhoneShop, PhoneItem and PhoneWorst), and the lanes OWNED shares. Its rows are MoonShopRules'
-- (pure); the picked item shows in the panel's MoonPane.
--   Wide: three lanes ColumnGap apart (MoonLayout.columns at the panel's width): the slot index (a vertical selection
--   track, MoonLook.track, NEW on a slot with a new item), the grid (MoonScroller: each slot's heading, its word on the
--   TITLE tier with its count TAG at the right, then its cards two across, MoonCard with the item's preview in its
--   picture, moving while hovered) and the pane (MoonPane). A tap on a card picks it (its ring lit) and shows it in the
--   pane; a slot in the index scrolls the grid to its heading. The index lane fades into the glass at its bottom while
--   more slots lie under it, and the compact slot strip at its ends (MoonFade).
--   Compact (phone and tablet): the slot words in a horizontal track over the grid, the track's fill, line and round
--   caps on a fixed strip with the words scrolling across inside it, the fades inside its caps (PhoneShop) and the
--   chosen slot scrolled into view. On a phone (EdgeSlot.phone, state.phone; PhoneShop, PhoneOwned) the track picks the
--   slot and the grid holds that slot's Cards alone, two across with no heading (MoonCard.new at PhoneCardHeight, its
--   picture PhoneCardPicture over its name and price); off a phone (the Tablet board) the grid holds every slot, each
--   under its heading, in tiles (MoonCard.tile at CompactCardHeight), and the track scrolls the grid to a slot's heading.
--   A tap opens the item full width, the pane's header with BACK (TERTIARY) over its preview; BACK returns to the grid.
--   In the Tablet's room (MoonPaneCompact.room) the open item's slot stays under it: its heading and its tiles; in a
--   Phone room the pane stands alone and the panel sizes to it (MoonShopTab.sizingNow: PhoneItem's 86 + 212).
--   B (draw.back) steps back in the pane first (MoonPane.back: a confirm cancelled, GIFT TO closed), then from a compact
--   open item to the grid; with neither, B closes the panel.
--   The tab opens on the picked item's slot, else the slot last shown (remembered between opens, metric 12), else the
--   first (on a phone, a slot chosen on the track drops a pick in another slot: MoonShopRules.keepPick); a shop request (state.scrollItem: a dimmed dance or emote, a ShopPrompt) opens on its item, scrolled to its
--   row, and ends there. The gamepad's first body control (draw.focus.first) is the shown slot's first card.
--   MoonShopTab.render(b, draw)          tab box b drawn from draw.state (b already cleared)
--   MoonShopTab.lanes(b, draw, list, place)   the lanes for MoonShopRules sections `list` (OWNED's too), place a
--                                        MoonShopRules.Place (the pane's price and gift rows show in SHOP only)
--   MoonShopTab.specOf(key) -> MoonPreviewRules.Spec   a catalogue item's preview spec (STORE's VIP pieces read it)
--   MoonShopTab.sizingNow(draw, place) -> MoonLayout.Sizing?   how the tab sizes the panel now (MoonTabs' opts.now):
--                                        Content while an item is open alone in a compact Phone room
--                                        (MoonPaneCompact.sizing), else nil (the registered Full)
--   MoonShopTab.fit(draw, place, room) -> MoonTabFit.Fit?   that open item's content size (MoonPaneCompact.fit; MoonTabs'
--                                        opts.fit), nil while the tab sizes Full
-- The tab box's height: the panel gives a full-height tab a box of the body's fixed height (MoonTabs' "Full" sizing)
-- and the lanes fill it, so the body has no scroll room past them; an item open alone sizes the lanes to its pane.
-- State: per panel (weak keys on its draw) the slot shown last and the item open in compact, per tab; the cards built
-- this draw. Nothing else is kept: every render draws the lanes anew, and the scrollers end at the box's next clear.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonShopTab. Mirror of studio/player/client/MoonShopTab.luau in the
-- project folder.
local Catalogue = require("../DalbitShared/Catalogue")
local DisplayRules = require("../DalbitProfile/DisplayRules")
local Kit = require("../DalbitShared/Kit")
local SayOnce = require("../DalbitShared/SayOnce")

local HudFontMetrics = require("./HudFontMetrics")
local HudText = require("./HudText")
local HudTracks = require("./HudTracks")
local HudTypeRules = require("./HudTypeRules")
local MoonCard = require("./MoonCard")
local MoonFade = require("./MoonFade")
local MoonHeadings = require("./MoonHeadings")
local MoonHudState = require("./MoonHudState")
local MoonLayout = require("./MoonLayout")
local MoonLook = require("./MoonLook")
local MoonPane = require("./MoonPane")
local MoonPaneCompact = require("./MoonPaneCompact")
local MoonPaneRules = require("./MoonPaneRules")
local MoonParts = require("./MoonParts")
local MoonPreview = require("./MoonPreview")
local MoonPreviewRules = require("./MoonPreviewRules")
local MoonScroll = require("./MoonScroll")
local MoonScrollRules = require("./MoonScrollRules")
local MoonScroller = require("./MoonScroller")
local MoonShopRules = require("./MoonShopRules")
local MoonStoreRules = require("./MoonStoreRules")
local MoonTabFit = require("./MoonTabFit")
local MoonType = require("./MoonType")

type Draw = MoonLook.Draw
type Card = MoonShopRules.Card
type Section = MoonShopRules.Section

local MoonShopTab = {}

local MODULE = "MoonShopTab: "
local TIER = MoonType.Tier
local TEXT_SIZE = "TextSize" -- a text size name's px in Kit.Display: <Size>TextSize
local PLACE = MoonShopRules.Place
local CARD = MoonCard.State
local CLEAR = 1
-- the phone strip's readings whose settling scrolls its chosen slot into view again
local STRIP_READINGS: { string } = table.freeze({ "AbsoluteCanvasSize", "AbsoluteWindowSize" })
local STORE = MoonStoreRules.shopStore(Kit.Store, Catalogue.Sale)
-- the preview's kinds: a Kit.Profile.Finish entry is lit when its material is Neon (a ViewportFrame draws it flat)
local KINDS = MoonShopRules.kinds(Kit, function(finish: any): boolean
	return type(finish) == "table" and finish[1] == Enum.Material.Neon
end)
local say = SayOnce.new(warn)

-- what the tab keeps per panel (State in the header)
type Memo = { slot: { [string]: string }, open: { [string]: string }, picked: { [string]: string } }
local memos: { [Draw]: Memo } = {}
setmetatable(memos, { __mode = "k" })

local function memoOf(draw: Draw): Memo
	local memo = memos[draw]
	if memo == nil then
		local made: Memo = { slot = {}, open = {}, picked = {} }
		memos[draw] = made
		return made
	end
	return memo
end

-- this month's key (UTC, the vitrine's rules), what an item's `new` is compared with
local function isNewNow(): (id: string) -> boolean
	local month = DisplayRules.monthKey(math.floor(workspace:GetServerTimeNow() / Kit.Profile.DaySeconds))
	return function(id: string): boolean
		return Catalogue.isNew(Catalogue.Items[id], month)
	end
end

local function clearFrame(): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = CLEAR
	f.BorderSizePixel = 0
	return f
end

-- an item's preview spec (MoonPreviewRules), from the catalogue
local function specOf(key: string): MoonPreviewRules.Spec
	return MoonPreviewRules.spec({ key = key, source = MoonPreviewRules.Source.Item }, Catalogue, KINDS)
end
MoonShopTab.specOf = specOf

local function paneItemOf(c: Card, draw: Draw, place: MoonShopRules.Place): MoonPaneRules.PaneItem
	local entry = Catalogue.Items[c.key]
	local look = if entry ~= nil then entry.look else nil
	return MoonShopRules.paneItem(c, look, specOf(c.key), draw.V, place)
end

-- what one draw of the lanes holds: its sections, the cards built, the pick, its pane and preview
type Lanes = {
	draw: Draw,
	place: MoonShopRules.Place,
	list: { Section },
	memo: Memo,
	pane: MoonPane.Pane,
	preview: MoonPreview.Preview?,
	cards: { [string]: MoonCard.Card },
	picked: string?,
	paneLane: Frame?,
	grid: MoonScroller.Scroller?,
	gridHeights: { number },
	lane: { MoonShopRules.LaneRow },
	perSlot: boolean, -- a phone's compact grid: the track picks the slot, the grid holds its Cards alone
}

local function cardOf(l: Lanes, key: string?): Card?
	for _, s in l.list do
		for _, c in s.cards do
			if c.key == key then
				return c
			end
		end
	end
	return nil
end

local function restState(c: Card, picked: boolean): MoonParts.CardState
	return if picked then CARD.Selected elseif c.dim then CARD.Dim else CARD.Rest
end

-- a card picked: its ring lit, the last one's back at rest, the item in the pane
local function pick(l: Lanes, c: Card)
	local was = l.picked
	l.picked = c.key
	l.memo.picked[l.place] = c.key
	l.memo.slot[l.place] = c.slot
	if l.place == PLACE.Shop and l.draw.state.pickedItem ~= c.key then
		MoonHudState.pickItem(l.draw.state, c.key)
	end
	local old = if was ~= nil then l.cards[was] else nil
	local oldCard = cardOf(l, was)
	if old ~= nil and oldCard ~= nil then
		old.state(restState(oldCard, false))
	end
	local made = l.cards[c.key]
	if made ~= nil then
		made.state(CARD.Selected)
	end
	if l.paneLane ~= nil then
		l.pane.show(paneItemOf(c, l.draw, l.place), l.paneLane :: Frame)
	end
end

-- a slot's heading, a ListLineHeight row (a section title's, components.md "Section titles"): its word on the TITLE tier
-- filling the row (cut at its end, never past its box), its count TAG at
-- the right in its own box (HudTypeRules.box: never the engine's exact fit), RowGap apart; in the row's words frame
-- (MoonHeadings: hidden while the row is partly past a scroll edge)
local function heading(row: Frame, s: Section, look: MoonLook.Look, D: any)
	local into = MoonHeadings.words(row)
	look.list(into, D.RowGap, true).VerticalAlignment = Enum.VerticalAlignment.Center
	local word = look.text(into, TIER.Title, s.slot)
	word.AutomaticSize = Enum.AutomaticSize.None
	word.Size = UDim2.fromScale(0, 1)
	word.TextTruncate = Enum.TextTruncate.AtEnd
	word.LayoutOrder = 1
	local fill = Instance.new("UIFlexItem")
	fill.FlexMode = Enum.UIFlexMode.Fill
	fill.Parent = word
	local count = look.text(into, TIER.Tag, s.count)
	local px: number = D[MoonType.look(TIER.Tag).size .. TEXT_SIZE]
	count.AutomaticSize = Enum.AutomaticSize.None
	count.Size = UDim2.new(0, HudTypeRules.box(string.upper(s.count), px, HudFontMetrics.width), 1, 0)
	count.LayoutOrder = 2
end

-- a row of cards (wide; a phone's compact grid, at its Card size) or tiles (compact off a phone), CardColumns across
-- CardGap apart, each with its item's still preview
local function cardRow(l: Lanes, into: Frame, row: MoonShopRules.LaneRow, compact: boolean)
	local draw = l.draw
	local V, look = draw.V, draw.look
	local columns, gap = V.CardColumns, V.CardGap
	look.list(into, gap, true)
	for i, c in row.cards do
		local handle: MoonPreview.Handle? = nil
		local opts: MoonCard.Options = {
			name = c.name,
			price = c.priceText,
			mark = c.mark,
			isNew = c.isNew,
			V = V,
			onActivated = function()
				if compact then
					l.memo.open[l.place] = c.key
					draw.render()
				else
					pick(l, c)
				end
			end,
			onHover = function(on: boolean)
				if handle ~= nil then
					handle.live(on)
				end
			end,
		}
		local tile = compact and not l.perSlot
		if tile then
			opts.height = V.CompactCardHeight
		elseif compact then
			opts.height, opts.picture = V.PhoneCardHeight, V.PhoneCardPicture
		end
		local card = if tile then MoonCard.tile(into, opts) else MoonCard.new(into, opts)
		card.root.Size = UDim2.new(1 / columns, -gap * (columns - 1) / columns, 1, 0)
		card.root.LayoutOrder = i
		card.state(restState(c, c.key == l.picked))
		l.cards[c.key] = card
		if l.preview ~= nil then
			handle = (l.preview :: MoonPreview.Preview).mount(card.picture, specOf(c.key), MoonPreviewRules.Role.Card)
		end
		local focus = draw.focus
		if focus ~= nil and focus.first == nil then
			focus.first = card.root
		end
	end
end

-- the grid lane: the sections' headings and card rows in a MoonScroller; `only`, those sections' card rows alone, with
-- no heading (a phone's chosen slot; the Tablet's open item stands its slot's heading over the lane, on the panel's
-- right edge). The lane's rows (l.lane) are the rows drawn, so a jump to a row reaches the row it names
local function grid(l: Lanes, laneFrame: Frame, compact: boolean, only: { Section }?): MoonScroller.Scroller
	local V, D, look = l.draw.V, l.draw.D, l.draw.look
	local cardH = if not compact then V.CardHeight elseif l.perSlot then V.PhoneCardHeight else V.CompactCardHeight
	local list = if only ~= nil then only else l.list
	local rows: { MoonScroller.Row } = {}
	l.lane, l.gridHeights = {}, {}
	for _, r in MoonShopRules.lane(list, V.CardColumns, cardH, D.ListLineHeight, V.CardGap) do
		if only ~= nil and r.heading then
			continue
		end
		table.insert(l.lane, r)
		table.insert(l.gridHeights, r.height)
		table.insert(rows, {
			height = r.height,
			build = function(into: Frame)
				if r.heading then
					heading(into, list[r.section], look, l.draw.D)
				else
					cardRow(l, into, r, compact)
				end
			end,
		})
	end
	local fade = MoonLayout.scrollFade(l.draw.state.phone, V) -- a phone's bottom fade
	local scroller = MoonScroller.new(laneFrame, { rows = rows, gap = V.CardGap, V = V, fade = fade })
	l.grid = scroller
	return scroller
end

-- the pick dropped: SHOP's (MoonHudState.pickItem on the picked item unpicks it) or OWNED's remembered one
local function unpick(l: Lanes)
	local was = l.picked
	l.picked = nil
	l.memo.picked[l.place] = nil
	if l.place == PLACE.Shop and was ~= nil and l.draw.state.pickedItem == was then
		MoonHudState.pickItem(l.draw.state, was)
	end
end

-- slot `index` shown and remembered: on a phone the grid drawn anew with its Cards alone (a pick in another slot
-- dropped), else the grid scrolled to its heading
local function showSlot(l: Lanes, index: number)
	local s = l.list[index]
	if s ~= nil and l.perSlot then
		l.memo.slot[l.place] = s.slot
		-- a pick in another slot drops, so the slot chosen opens (MoonShopRules.keepPick)
		if MoonShopRules.keepPick(l.list, index, l.picked) == nil and l.picked ~= nil then
			unpick(l)
		end
		l.draw.render()
		return
	end
	local row = MoonShopRules.headingRow(l.lane, index)
	if s == nil or row == nil or l.grid == nil then
		return
	end
	l.memo.slot[l.place] = s.slot
	MoonScroll.toRow(l.grid :: MoonScroller.Scroller, l.gridHeights, l.draw.V.CardGap, row)
end

-- the strip scrolled the least that shows the chosen slot whole, clear of the fades (MoonScrollRules.tabScroll, on the
-- drawn option: a slot's NEW pill widens it), again whenever the strip's canvas or window settles
local function keepInView(strip: ScrollingFrame, chosen: GuiObject, fade: number): { RBXScriptConnection }
	local function show()
		local view, canvas = strip.AbsoluteWindowSize.X, strip.AbsoluteCanvasSize.X
		if view <= 0 or canvas <= 0 then
			return
		end
		local now = strip.CanvasPosition.X
		local left = chosen.AbsolutePosition.X - strip.AbsolutePosition.X + now
		local x = MoonScrollRules.tabScroll(now, left, left + chosen.AbsoluteSize.X, view, canvas, fade)
		if x ~= now then
			strip.CanvasPosition = Vector2.new(x, 0)
		end
	end
	local list: { RBXScriptConnection } = {}
	for _, prop in STRIP_READINGS do
		table.insert(list, strip:GetPropertyChangedSignal(prop):Connect(show))
	end
	show()
	return list
end

-- the slot words as a selection track: vertical in the index lane with the glass fade at its bottom, across over the
-- compact grid on a fixed strip (the track's fill, line and round caps: HudTracks.frame) with the words scrolling across
-- inside its line, the fades at its ends inside the caps and the chosen slot in view (MoonFade, BC-MOON-18; PhoneShop;
-- their connections held for tab box b)
local function slotTrack(
	l: Lanes,
	b: Frame,
	parent: Frame,
	selected: number?,
	vertical: boolean
): MoonScroller.Scroller?
	local labels, pills = MoonShopRules.index(l.list)
	local draw = l.draw
	local V, D = draw.V, draw.D
	local function hold(connections: { RBXScriptConnection })
		for _, c in connections do
			draw.look.connect(b, c)
		end
	end
	-- across, each Pill its words' measured width and padding, the board's gap (MoonShopRules.stripPills)
	local padX: number?, gap: number?, widths: { number }? = nil, nil, nil
	if not vertical then
		padX, gap = MoonShopRules.stripPills(D)
		local measured: { number } = {}
		for i, label in labels do
			-- the house's whole-px box (HudTypeRules.box), so the engine's text fits each Pill's word box
			measured[i] = HudTypeRules.box(HudText.upper(label), D.LabelTextSize, HudFontMetrics.width)
		end
		widths = measured
	end
	local function build(into: Instance): HudTracks.Track
		return draw.look.track(into, labels, {
			vertical = vertical,
			bare = not vertical,
			padX = padX,
			gap = gap,
			widths = widths,
			pills = pills,
			selected = selected,
			onSelect = function(index: number)
				showSlot(l, index)
			end,
		})
	end
	if not vertical then
		local line = D.RingWidth
		local holder = clearFrame()
		holder.Size = UDim2.new(1, 0, 0, (MoonShopRules.strip(D)))
		HudTracks.frame(holder, line)
		local window = clearFrame() -- inside the line: the words scroll and the fades stand here
		window.Position = UDim2.fromOffset(line, line)
		window.Size = UDim2.new(1, -2 * line, 1, -2 * line)
		window.Parent = holder
		local strip = Instance.new("ScrollingFrame")
		strip.BackgroundTransparency = CLEAR
		strip.BorderSizePixel = 0
		strip.ScrollBarThickness = 0
		strip.ScrollingDirection = Enum.ScrollingDirection.X
		strip.AutomaticCanvasSize = Enum.AutomaticSize.X
		strip.CanvasSize = UDim2.new()
		strip.Size = UDim2.fromScale(1, 1)
		strip.Parent = window
		draw.look.place(holder, parent)
		local track = build(strip)
		hold(MoonFade.ends(window, strip, V.StripFade, 0, D))
		local chosen = if selected ~= nil then track.buttons[selected] else nil
		if chosen ~= nil then
			hold(keepInView(strip, chosen, V.StripFade))
		end
		return nil
	end
	local height = #labels * D.TargetHeight
	local rows: { MoonScroller.Row } = { {
		height = height,
		build = function(into: Frame)
			build(into)
		end,
	} }
	local scroller = MoonScroller.new(parent, { rows = rows, V = V, flush = true })
	hold(MoonFade.bottom(parent, scroller.frame, V.IndexFade, V.ScrollLane, D))
	return scroller
end

-- the first scroll: a shop request's row (the request then ends), else the shown slot's heading
local function firstScroll(l: Lanes, slot: number?)
	local state = l.draw.state
	local asked = if l.place == PLACE.Shop then state.scrollItem else nil
	local row = if asked ~= nil then MoonShopRules.cardRow(l.lane, asked) else nil
	if asked ~= nil then
		state.scrollItem = nil
		if row == nil then
			say("NoAsked", MODULE .. "a shop request's item isn't in SHOP; the grid opens on its slot")
		end
	end
	if row == nil and slot ~= nil then
		row = MoonShopRules.headingRow(l.lane, slot)
	end
	if row ~= nil and l.grid ~= nil then
		MoonScroll.toRow(l.grid :: MoonScroller.Scroller, l.gridHeights, l.draw.V.CardGap, row)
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

local function lane(parent: Frame, width: number?): Frame
	local f = clearFrame()
	f.Size = if width ~= nil then UDim2.new(0, width, 1, 0) else UDim2.fromScale(1, 1)
	f.Parent = parent
	return f
end

local function wide(l: Lanes, b: Frame, root: Frame, slot: number?)
	local V = l.draw.V
	local cols = MoonLayout.columns(l.draw.state.panelW, V)
	local list = l.draw.look.list(root, V.ColumnGap, true)
	list.VerticalAlignment = Enum.VerticalAlignment.Top
	local indexLane, gridLane, paneLane = lane(root, cols.index), lane(root, cols.grid), lane(root, cols.pane)
	indexLane.LayoutOrder, gridLane.LayoutOrder, paneLane.LayoutOrder = 1, 2, 3
	l.paneLane = paneLane
	local index = slotTrack(l, b, indexLane, slot, true)
	local g = grid(l, gridLane, false)
	onClear(b, l.draw, l.pane, if index ~= nil then { index, g } else { g })
	-- the request's row before the pick, which ends the request (MoonHudState.pickItem)
	firstScroll(l, slot)
	local c = cardOf(l, l.picked)
	if c == nil and slot ~= nil then
		c = l.list[slot].cards[1]
	end
	if c ~= nil then
		pick(l, c)
	end
end

-- the Tablet's open item: its slot's heading across the panel's content (its count on the shared right edge, outside
-- the scroller's bar lane), then its tiles under it, filling what the pane leaves (the Tablet board)
local function slotUnder(l: Lanes, root: Frame, open: Card): MoonScroller.Scroller
	local laneFrame = clearFrame()
	laneFrame.Size = UDim2.fromScale(1, 0)
	local grow = Instance.new("UIFlexItem")
	grow.FlexMode = Enum.UIFlexMode.Fill
	grow.Parent = laneFrame
	local only: { Section } = {}
	for _, s in l.list do
		if s.slot == open.slot then
			only = { s }
			local head = clearFrame()
			head.Size = UDim2.new(1, 0, 0, l.draw.D.ListLineHeight)
			heading(head, s, l.draw.look, l.draw.D)
			l.draw.look.place(head, root)
			break
		end
	end
	l.draw.look.place(laneFrame, root)
	return grid(l, laneFrame, true, only)
end

local function compactView(l: Lanes, b: Frame, root: Frame, slot: number?)
	local draw = l.draw
	local look = draw.look
	look.list(root, draw.D.RowGap)
	local open = cardOf(l, l.memo.open[l.place]) -- lanes cleared an open item no longer in the list
	if open ~= nil then
		local function toGrid()
			l.memo.open[l.place] = nil
			draw.render()
		end
		draw.back = function(): boolean
			l.pane.stepBack()
			return true
		end
		local tablet = MoonPaneCompact.room(draw.state.roomH, draw.V, draw.D) == MoonPaneCompact.Room.Tablet
		local holder = clearFrame() -- the pane's one height
		holder.Size = UDim2.fromScale(1, 0)
		holder.AutomaticSize = Enum.AutomaticSize.Y
		look.place(holder, root)
		l.pane.show(paneItemOf(open, draw, l.place), holder, { back = toGrid, fit = tablet })
		onClear(b, draw, l.pane, if tablet then { slotUnder(l, root, open) } else {})
		local focus = draw.focus
		if focus ~= nil then
			focus.first = l.pane.backButton()
		end
		return
	end
	slotTrack(l, b, root, slot, false)
	local gridLane = clearFrame()
	local _, taken = MoonShopRules.strip(draw.D)
	gridLane.Size = UDim2.new(1, 0, 1, -taken) -- under the strip, so the last row scrolls into view
	look.place(gridLane, root)
	local shown = if l.perSlot and slot ~= nil then { l.list[slot] } else nil
	local g = grid(l, gridLane, true, shown)
	onClear(b, draw, l.pane, { g })
	firstScroll(l, slot)
end

function MoonShopTab.sizingNow(draw: Draw, place: MoonShopRules.Place): MoonLayout.Sizing?
	local memo = memos[draw]
	local state = draw.state
	local open = memo ~= nil and memo.open[place] ~= nil
	return MoonPaneCompact.sizing(state.mode == MoonLayout.Mode.Compact, state.roomH, open, draw.V, draw.D)
end

function MoonShopTab.fit(draw: Draw, place: MoonShopRules.Place, room: MoonTabFit.Room): MoonTabFit.Fit?
	if MoonShopTab.sizingNow(draw, place) == nil then
		return nil
	end
	return MoonPaneCompact.fit(room, draw.V, draw.D)
end

function MoonShopTab.lanes(b: Frame, draw: Draw, list: { Section }, place: MoonShopRules.Place)
	local memo = memoOf(draw)
	local pane = MoonPane.of(draw)
	local asked = if place == PLACE.Shop then draw.state.pickedItem else memo.picked[place]
	local compact = draw.mode ~= nil and draw.mode ~= MoonLayout.Mode.Wide
	local l: Lanes = {
		draw = draw,
		place = place,
		list = list,
		memo = memo,
		pane = pane,
		preview = pane.preview(b),
		cards = {},
		picked = asked,
		paneLane = nil,
		grid = nil,
		gridHeights = {},
		lane = {},
		perSlot = compact and draw.state.phone,
	}
	draw.back = pane.back
	if compact and cardOf(l, memo.open[place]) == nil then
		memo.open[place] = nil -- an open item no longer in the list: the grid
	end
	-- the lanes fill the tab box (Full: the body's fixed height), or an item open alone stands at its pane's height
	local root = clearFrame()
	if MoonShopTab.sizingNow(draw, place) ~= nil then
		root.Size = UDim2.fromScale(1, 0)
		root.AutomaticSize = Enum.AutomaticSize.Y
	else
		root.Size = UDim2.fromScale(1, 1)
	end
	draw.look.place(root, b)
	local slot = MoonShopRules.slotFor(list, asked, memo.slot[place])
	if compact then
		compactView(l, b, root, slot)
	else
		wide(l, b, root, slot)
	end
end

function MoonShopTab.render(b: Frame, draw: Draw)
	local look, state, V = draw.look, draw.state, draw.V
	local catalogue, view = state.catalogue, state.view
	if catalogue == nil or view == nil then
		look.note(b, HudText.Role.Disabled, V.Unavailable)
		return
	end
	local list = MoonShopRules.shop(catalogue, view, V, STORE, isNewNow())
	MoonShopTab.lanes(b, draw, list, PLACE.Shop)
end

MoonShopTab.paneItem = paneItemOf
function MoonShopTab.sections(draw: Draw, place: MoonShopRules.Place): { Section }
	local state = draw.state
	local cat, view = state.catalogue, state.view
	if cat == nil or view == nil then
		return {}
	end
	if place == PLACE.Owned then
		return MoonShopRules.owned(cat, view, draw.V, STORE)
	end
	return MoonShopRules.shop(cat, view, draw.V, if view.canBuy then STORE else nil, isNewNow())
end
return table.freeze(MoonShopTab)
