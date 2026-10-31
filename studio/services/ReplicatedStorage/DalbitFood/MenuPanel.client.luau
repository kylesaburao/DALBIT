-- The MENU panel (phase 6b1, decisions 3, 38, 41 and 67; README section 15 "House UI kit"): where a diner at a table picks
-- what to order, on each client, in the lift HUD's language.
-- It opens when the server sends OpenMenu with a table's key and place (the tablet's prompt at the table; ServerScriptService.
-- DalbitFood.Menu, with where the player sits for a tablet place) and closes when the player leaves the seat they opened
-- it on (a jump, standing, an unseat, another seat, death or a new character), when the server sends it nil (the meal
-- is over: the unsent basket, otherwise kept for that table until the panel opens there again, goes; MenuData.keepOpen,
-- keepEnd), when another edge panel opens (it is one of the edge panels of which one is open at a time: EdgeSlot.panel, by Kit.Display.
-- EdgeOpenAttribute, under its own name, Kit.Food.Menu's EdgeSelf), and when the server sends the key it is open at
-- again (the prompt pressed twice: no edge panel has a close button). It has no disc: it stands centred on the right,
-- clear of the column of discs (SettingsRules.panel, as if a disc stood in the column's place) within the screen's
-- margins and the topbar's inset (IgnoreGuiInset false).
-- One glass plate in the Panel plate role (HudText.plate), PanelPadding inside, its sections SectionGap apart:
--   the title MENU, and the SEND chip at its right while gift orders are on (the server's Gifts); right-aligned on the
--   same row, left of the SEND chip when it shows, in the Secondary role, where the player sits (brief 22 item 28, brief 23
--   answer 11: one ordering menu at every order point): at a grill table their Dine folder's table and seat (Kit.Food.Place,
--   TABLE 12 | SEAT 3, or SEAT 3 at a table with no number), else the place OpenMenu names (its `where`: GLASS BAR | SEAT
--   3, or the name alone); not while a gift is being picked or a note holds the title;
--   the category chips (Kit.Food.Menu's Categories, ChipColumns to a row, or on a screen too short for the grid and
--   MinListRows of the list one row that scrolls across; the chosen one lit): a chip is shown only while
--   its tab has something to list for this table's place and this player (MenuData.tabShown), so a gated tab (AFTER DARK,
--   MenuData.tabs) appears and goes with its player attribute (the local player's GetAttributeChangedSignal);
--   a scrolling list of the chosen category's items (MenuData.visible): a row has the item's glyph (MenuData.glyphs: a
--   vector shape drawn from rotated Frames with UICorner, never an icon), its name over its English line in the Secondary
--   text role, its tag (a small ringed wordmark, the K-pop items' UNBROKEN) after the name, and its count in the basket
--   over MaxPerItem (CountFormat, "2 / 10") between a - chip (while the count is above none) and a + chip;
--   the ORDER bar under its counters' line: YOU and TABLE, the player's and the table's open items with the basket over
--   their caps (OpenPlayerFormat and OpenTableFormat on MenuData.caps, from the open items the server sends with Orders),
--   each lit (the Primary role) at its cap; then ORDER with the basket's count (it sends the basket and empties it;
--   Disabled while empty), CHECK (lit for FlashSeconds after a press; Disabled once the check was asked for) and JOIN
--   (CHECK's size, brief 29: shown at a grill table, Kit.Food.Menu's JoinPlaces, while builder1's JoinModule is there; a
--   press calls its openJoin()), ORDER taking the width they leave. While
--   the open-items caps hold the order (MenuData.held: the basket does not fit, or nothing more fits) ORDER is Disabled
--   and says why (HeldWord<Reason>: WAIT FOR DELIVERY, TABLE FULL). A free refill is an item in the PLATES list;
--   YOUR ORDERS: a line per open order the server has sent (Orders): its first item and +N MORE for its other items'
--   kinds (MenuLayout.orderLine, one row), and its state SENT, CHEF'S PLATE or ON
--   ITS WAY, or in StepState its step's word (POURING, PREPARING or COOKING: the slowest item's, MenuData.step on the
--   server); a line whose state just changed is lit for FlashSeconds, so a ticket that jumps the rail reads at once; once
--   the check was asked for, THANK YOU and 0 WON lead the list.
-- SEND (a gift order, 6c-design 28): the chip turns the list into a pick of one item (each row a PICK chip in place of its
-- count), then of one of the tables the server lists (a TABLE row with its seated count and a SEND chip); the server's
-- GiftResult shows GIFT SENT or why not in the title for NoteSeconds. The chip, lit, cancels. The gift goes over Gift as the
-- table's key and the item's key; the server holds it to the same rules as an order.
-- The basket is held to Kit.Food.Menu's limits here as it is on the server (MaxPerItem, MaxLines, MaxPerOrder, and the
-- open-items caps MaxOpenPerPlayer and MaxOpenPerDiner through MenuData.full); the server checks again. Every text is made through HudText (LabelFont, capitals, a role and size); a chip's ring through
-- HudText.ring in the ring roles. Sizes are px at ReferenceHeight under a UIScale of the HUD scale, every box from
-- MenuLayout's arithmetic (the item list whole rows, the open orders' window whole lines: nothing cut at rest).
-- Values: ReplicatedStorage.DalbitFood.Menu (Kit.Food.Menu, items as JSON); the look: ReplicatedStorage.DalbitDisplay.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.MenuPanel. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuPanel.client.luau in the project folder.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local folder = script.Parent
local playerFolder = ReplicatedStorage:WaitForChild("DalbitPlayer")
local config = folder:WaitForChild("Menu")
local remotes = folder:WaitForChild("Remotes")
local display = ReplicatedStorage:WaitForChild("DalbitDisplay")
local MenuData = require(folder:WaitForChild("MenuData"))
local MenuLayout = require(folder:WaitForChild("MenuLayout"))
local EdgeSlot = require(playerFolder:WaitForChild("EdgeSlot"))
local HudText = require(playerFolder:WaitForChild("HudText"))
local PLACE = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit")).Food.Place
local SettingsRules = require(playerFolder:WaitForChild("SettingsRules"))

local function cfg(name: string): any
	return config:GetAttribute(name)
end
local function look(name: string): any
	return display:GetAttribute(name)
end
-- Kit.Food.Menu read by name: MenuData's vocabulary and the spacing EdgeSlot and SettingsRules read
local V = setmetatable({}, {
	__index = function(_, name)
		return cfg(name)
	end,
})
-- the local player's attributes by name: what an item's or a tab's `unlock` is read against
local function attribute(name: string): any
	return player:GetAttribute(name)
end

local items: { MenuData.Item } = HttpService:JSONDecode(cfg(cfg("ItemsAttribute")))
local categories = MenuData.categories(V)
local EDGE_OPEN: string, PRESENCE: string, SELF: string = look("EdgeOpenAttribute"), look("EdgePresence"), cfg("EdgeSelf")
local STEP_STATE: string = cfg("StepState")
local MAX_ITEM, MAX_LINES, MAX_ORDER = cfg("MaxPerItem"), cfg("MaxLines"), cfg("MaxPerOrder")
local OpenMenu = remotes:WaitForChild(cfg("RemoteOpen")) :: RemoteEvent
local Order = remotes:WaitForChild(cfg("RemoteOrder")) :: RemoteEvent
local Check = remotes:WaitForChild(cfg("RemoteCheck")) :: RemoteEvent
local Orders = remotes:WaitForChild(cfg("RemoteOrders")) :: RemoteEvent
local Gifts = remotes:WaitForChild(cfg("RemoteGifts")) :: RemoteEvent
local Gift = remotes:WaitForChild(cfg("RemoteGift")) :: RemoteEvent
local GiftResult = remotes:WaitForChild(cfg("RemoteGiftResult")) :: RemoteEvent

-- ---------------------------------------------------------------- the look (Kit.Display, Kit.Food.Menu)
local RING_WIDTH: number = look("RingWidth")
local ROUND = UDim.new(0.5, 0) -- a full round: chips
local panelPad: number, sectionGap: number, rowGap: number = cfg("PanelPadding"), cfg("SectionGap"), cfg("RowGap")
local labelH: number, chipH: number, chipPadX: number = cfg("LabelHeight"), cfg("ChipHeight"), cfg("ChipPaddingX")
local rowH: number, nameH: number, glyphSize: number = cfg("RowHeight"), cfg("NameHeight"), cfg("GlyphSize")
local ordersH: number = cfg("OrdersHeight")
local referenceH: number, screenMargin: number = cfg("ReferenceHeight"), cfg("ScreenMargin")
local panelW: number = cfg("PanelWidth")
local L = MenuLayout.new(V, HudText.width) -- the panel's boxes (MenuLayout)
local buttonColor, buttonAlpha = look("Button"), look("ButtonTransparency")
local glyphColor, glyphAlpha = look("Led"), look("LedDim") -- a glyph is drawn at rest, as a Secondary text
local glyphWeight: number = cfg("GlyphWeight")

local function corner(inst: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end
local function padding(inst: Instance, left: number, right: number, top: number, bottom: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft, p.PaddingRight, p.PaddingTop, p.PaddingBottom =
		UDim.new(0, left), UDim.new(0, right), UDim.new(0, top), UDim.new(0, bottom)
	p.Parent = inst
end
local function vertical(parent: Instance, gap: number): UIListLayout
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Vertical
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, gap)
	l.Parent = parent
	return l
end
-- a frame with no face
local function frame(parent: Instance, size: UDim2, name: string?): Frame
	local f = Instance.new("Frame")
	f.Name = name or "Frame"
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = size
	f.Parent = parent
	return f
end
-- a ScrollingFrame with no face, its scroll bar drawn only while the content overflows it
local function scroller(parent: Instance, name: string): (ScrollingFrame, UIListLayout)
	local s = Instance.new("ScrollingFrame")
	s.Name = name
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.CanvasSize = UDim2.new()
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.ScrollBarThickness = 0
	s.ScrollBarImageColor3 = look("RingRest")
	s.ScrollBarImageTransparency = look("RingRestTransparency")
	s.Parent = parent
	padding(s, 0, rowGap, 0, 0) -- the scroll bar stands in this margin, never over a chip
	local l = vertical(s, rowGap)
	local function updateBar()
		s.ScrollBarThickness = if l.AbsoluteContentSize.Y > s.AbsoluteSize.Y then RING_WIDTH else 0
	end
	l:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateBar)
	s:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateBar)
	return s, l
end
-- a text across `parent`, in a size and role, aligned to a side
local function label(parent: Instance, text: string, size: string, role: string, side: Enum.TextXAlignment?): TextLabel
	local t = HudText.new("TextLabel", parent, { text = text, size = size, role = role })
	t.Size = UDim2.fromScale(1, 1)
	t.TextXAlignment = side or Enum.TextXAlignment.Left
	t.TextTruncate = Enum.TextTruncate.AtEnd
	return t
end
-- every row, line and note in a scrolling list (not its layout or padding)
local function clearList(s: ScrollingFrame)
	for _, child in s:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

-- A chip: a flush pill button with a thin ring (the settings panel's), in one of three states: "Rest" (Secondary text,
-- Rest ring), "Lit" (Primary, Lit ring: the chosen option) or "Disabled" (Disabled text and ring: nothing to do now).
export type Chip = { button: TextButton, ring: UIStroke, set: (state: string) -> () }
local function chip(parent: Instance, text: string, size: UDim2): Chip
	local button = HudText.new("TextButton", nil, { text = text }) :: TextButton
	button.Size = size
	button.BackgroundColor3 = buttonColor
	button.BackgroundTransparency = buttonAlpha
	button.BorderSizePixel = 0
	corner(button, ROUND)
	padding(button, chipPadX, chipPadX, 0, 0)
	local ring = HudText.ring(button, "Rest")
	button.Parent = parent
	local function set(state: string)
		HudText.ringRole(ring, state)
		HudText.role(button, if state == "Lit" then "Primary" elseif state == "Disabled" then "Disabled" else "Secondary")
	end
	set("Rest")
	return { button = button, ring = ring, set = set }
end

-- ---------------------------------------------------------------- the glyphs
-- A vector shape per name of MenuData.glyphs, drawn in a GlyphSize box from Frames. Each part is { x, y (its centre), w, h
-- (its size), both shares of the box }, rot (degrees), round (UICorner's share of its shorter side; 0.5 a pill or a
-- circle) and ring (an outline GlyphWeight wide instead of a solid). `bar` is GlyphWeight's share of the box. The crescent
-- is two rings offset so they meet at one side (Frames cannot cut a moon out of a disc). A name without a shape gets the
-- plain square.
local bar = glyphWeight / glyphSize
local SQUARE = { { x = 0.5, y = 0.5, w = 0.6, h = 0.6, round = 0.2, ring = true } }
local GLYPHS: { [string]: { any } } = {
	grate = { -- three bars
		{ x = 0.5, y = 0.2, w = 1, h = bar, round = 0.5 },
		{ x = 0.5, y = 0.5, w = 1, h = bar, round = 0.5 },
		{ x = 0.5, y = 0.8, w = 1, h = bar, round = 0.5 },
	},
	board = { -- a serving board: a rounded slab with its hanging hole
		{ x = 0.5, y = 0.5, w = 0.95, h = 0.62, round = 0.25, ring = true },
		{ x = 0.2, y = 0.5, w = 0.14, h = 0.14, round = 0.5, ring = true },
	},
	plate = { -- a plate: a rim and a well
		{ x = 0.5, y = 0.5, w = 0.95, h = 0.95, round = 0.5, ring = true },
		{ x = 0.5, y = 0.5, w = 0.5, h = 0.5, round = 0.5, ring = true },
	},
	glass = { -- a glass and its straw
		{ x = 0.4, y = 0.58, w = 0.5, h = 0.8, round = 0.2, ring = true },
		{ x = 0.72, y = 0.3, w = bar, h = 0.55, round = 0.5, rot = 25 },
	},
	scoop = { -- a scoop: a diamond on a rest
		{ x = 0.5, y = 0.4, w = 0.55, h = 0.55, round = 0.15, rot = 45 },
		{ x = 0.5, y = 0.92, w = 0.5, h = bar, round = 0.5 },
	},
	crescent = { -- a moon: a ring and a smaller one inside it, shifted away from the horn side
		{ x = 0.5, y = 0.5, w = 0.9, h = 0.9, round = 0.5, ring = true },
		{ x = 0.64, y = 0.44, w = 0.7, h = 0.7, round = 0.5, ring = true },
	},
	bottle = { -- a soju bottle: a round-shouldered body, a neck and a cap
		{ x = 0.5, y = 0.68, w = 0.46, h = 0.58, round = 0.3, ring = true },
		{ x = 0.5, y = 0.28, w = 0.2, h = 0.34, round = 0.2, ring = true },
		{ x = 0.5, y = 0.06, w = 0.28, h = bar, round = 0.5 },
	},
	coupe = { -- a champagne coupe: a shallow bowl, a stem and a foot
		{ x = 0.5, y = 0.3, w = 0.9, h = 0.44, round = 0.5, ring = true },
		{ x = 0.5, y = 0.66, w = bar, h = 0.4, round = 0.5 },
		{ x = 0.5, y = 0.93, w = 0.5, h = bar, round = 0.5 },
	},
	lightstick = { -- a fan's lightstick: a lit head on a handle and its guard
		{ x = 0.5, y = 0.2, w = 0.5, h = 0.5, round = 0.5, ring = true },
		{ x = 0.5, y = 0.5, w = 0.5, h = bar, round = 0.5 },
		{ x = 0.5, y = 0.76, w = 0.16, h = 0.46, round = 0.5 },
	},
	pot = { -- a ttukbaegi: a wide bowl under its lid and knob
		{ x = 0.5, y = 0.62, w = 0.85, h = 0.5, round = 0.4, ring = true },
		{ x = 0.5, y = 0.34, w = 0.95, h = bar, round = 0.5 },
		{ x = 0.5, y = 0.22, w = 0.16, h = 0.16, round = 0.5 },
	},
}
local function glyph(parent: Instance, name: string)
	local box = frame(parent, UDim2.fromOffset(glyphSize, glyphSize), "Glyph")
	box.AnchorPoint = Vector2.new(0, 0.5)
	box.Position = UDim2.fromScale(0, 0.5)
	for _, part in GLYPHS[name] or SQUARE do
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(part.x, part.y)
		f.Size = UDim2.fromScale(part.w, part.h)
		f.Rotation = part.rot or 0
		f.BorderSizePixel = 0
		if part.ring then
			f.BackgroundTransparency = 1
			local line = Instance.new("UIStroke")
			line.Thickness = glyphWeight
			line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			line.Color = glyphColor
			line.Transparency = glyphAlpha
			line.Parent = f
		else
			f.BackgroundColor3 = glyphColor
			f.BackgroundTransparency = glyphAlpha
		end
		corner(f, UDim.new(part.round, 0))
		f.Parent = box
	end
end
-- a small ringed wordmark (an item's tag), as wide as its text and RowGap either side
local function tagMark(parent: Instance, text: string): Frame
	local f = frame(parent, UDim2.fromOffset(L.tagW(text), labelH), "Tag")
	corner(f, ROUND)
	HudText.ring(f, "Rest")
	label(f, text, "Label", "Secondary", Enum.TextXAlignment.Center)
	return f
end

-- ---------------------------------------------------------------- the GUI
local gui = Instance.new("ScreenGui")
gui.Name = "DalbitMenu"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- the screen under the topbar, as the other edge panels' GUIs
gui.DisplayOrder = cfg("DisplayOrder")
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(1, 0)
panel.Size = UDim2.fromOffset(panelW, (MenuLayout.fit(L, V, cfg("ChipColumns"), math.huge)))
panel.Visible = false
HudText.plate(panel, "Panel")
corner(panel, UDim.new(0, cfg("CornerRadius")))
panel.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = panel

local body = frame(panel, UDim2.fromScale(1, 1), "Body")
padding(body, panelPad, panelPad, panelPad, panelPad)
vertical(body, sectionGap)

-- the title row (the title, where the player sits, and the SEND chip at its right) and the category chips: the chips'
-- rows follow how many are shown (refreshTabs)
local chipCols: number = cfg("ChipColumns")
local head = frame(body, UDim2.new(1, 0, 0, select(2, L.head(chipCols))), "Head")
head.LayoutOrder = 1
vertical(head, rowGap)
local titleRow = frame(head, UDim2.new(1, 0, 0, chipH), "Title")
titleRow.LayoutOrder = 1
local titleText = label(titleRow, cfg("Title"), "Label", "Primary")
local sendChip = chip(titleRow, cfg("SendText"), UDim2.fromOffset(L.sendW, chipH))
sendChip.button.AnchorPoint = Vector2.new(1, 0)
sendChip.button.Position = UDim2.fromScale(1, 0)
sendChip.button.Visible = false
-- where the player sits (brief 22 item 28, brief 23 answer 11), right-aligned
local dineText = label(titleRow, "", "Label", "Secondary", Enum.TextXAlignment.Right)
dineText.AnchorPoint = Vector2.new(1, 0)
-- the chips' grid, or on a short screen one row that scrolls across (MenuLayout.fit; place sets which). The box `grid`
-- is the chips' (MenuLayout's); the scroller in it reaches RING_WIDTH past it all round, padded by as much, so it never
-- clips the chips' rings
local grid = frame(head, UDim2.new(1, 0, 0, chipH), "Categories")
grid.LayoutOrder = 2
local chipScroll = Instance.new("ScrollingFrame")
chipScroll.Name = "Scroll"
chipScroll.BackgroundTransparency = 1
chipScroll.BorderSizePixel = 0
chipScroll.Position = UDim2.fromOffset(-RING_WIDTH, -RING_WIDTH)
chipScroll.Size = UDim2.new(1, 2 * RING_WIDTH, 1, 2 * RING_WIDTH)
chipScroll.CanvasSize = UDim2.new()
chipScroll.ScrollingDirection = Enum.ScrollingDirection.X
chipScroll.ScrollBarThickness = 0
chipScroll.Parent = grid
padding(chipScroll, RING_WIDTH, RING_WIDTH, RING_WIDTH, RING_WIDTH)
local cells = Instance.new("UIGridLayout")
cells.SortOrder = Enum.SortOrder.LayoutOrder
cells.FillDirectionMaxCells = chipCols
cells.CellPadding = UDim2.fromOffset(rowGap, rowGap)
cells.CellSize = UDim2.fromOffset(L.cellW, chipH)
cells.Parent = chipScroll

-- the item list
local list = scroller(body, "Items")
list.LayoutOrder = 2

-- the ORDER bar: the counters' line (YOU at its left, TABLE at its right), then ORDER taking the width CHECK and JOIN
-- leave
local barBox = frame(body, UDim2.new(1, 0, 0, L.barH), "Bar")
barBox.LayoutOrder = 3
vertical(barBox, rowGap)
local countersLine = frame(barBox, UDim2.new(1, 0, 0, labelH), "Counters")
countersLine.LayoutOrder = 1
local youText = label(countersLine, "", "Label", "Secondary")
local tableText = label(countersLine, "", "Label", "Secondary", Enum.TextXAlignment.Right)
youText.Size, tableText.Size = UDim2.new(0, L.counterW, 1, 0), UDim2.new(0, L.counterW, 1, 0)
tableText.AnchorPoint, tableText.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0)
local barFrame = frame(barBox, UDim2.new(1, 0, 0, chipH), "Buttons")
barFrame.LayoutOrder = 2
do
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, rowGap)
	l.Parent = barFrame
end
local orderChip = chip(barFrame, string.format(cfg("OrderFormat"), 0), UDim2.fromOffset(L.orderW(false), chipH))
local checkChip = chip(barFrame, cfg("CheckText"), UDim2.fromOffset(L.buttonW, chipH))
local joinChip = chip(barFrame, cfg("JoinText"), UDim2.fromOffset(L.buttonW, chipH))
orderChip.button.LayoutOrder, checkChip.button.LayoutOrder, joinChip.button.LayoutOrder = 1, 2, 3
joinChip.button.Visible = false
local JOIN_PLACES = string.split(cfg("JoinPlaces"), ",")

-- YOUR ORDERS
local ordersBox = frame(body, UDim2.new(1, 0, 0, L.ordersBoxH), "Orders")
ordersBox.LayoutOrder = 4
vertical(ordersBox, rowGap)
label(frame(ordersBox, UDim2.new(1, 0, 0, labelH), "Heading"), cfg("OrdersHeading"), "Label", "Primary").Parent.LayoutOrder = 1
local orderList = scroller(ordersBox, "Open")
orderList.Size = UDim2.new(1, 0, 0, ordersH)
orderList.LayoutOrder = 2
-- the state stands at the right of an order's line, as wide as the widest state or step word (MenuLayout)
local stateW = L.stateW

-- ---------------------------------------------------------------- the state
-- mode: "Order" (the list is the menu), "GiftItem" (pick the gift's item) or "GiftTable" (pick its table)
local S = {
	tableKey = nil :: string?, -- the table the panel is open at
	place = cfg("DefaultPlace") :: string, -- the place that table serves: its items are the ones listed
	category = categories[1] :: string, -- the chosen category
	mode = "Order",
	giftItem = nil :: string?, -- the item picked for a gift
	giftsOn = false, -- whether the server has gift orders on
	targets = {} :: { { key: string, name: string, seated: number } }, -- the tables a gift may go to
	note = nil :: string?, -- a message holding the title (a gift's result)
	where = nil :: string?, -- where the player sits as OpenMenu named it (MenuLayout.where), for a place with no Dine folder
	noteToken = 0, -- counts notes: an older note's timer does not clear a newer one
}
local kept = MenuData.kept() -- the unsent basket, kept for the sitting at its table (MenuData.keepOpen, keepEnd)
local basket: MenuData.Basket = kept.basket
local ordersAt: { [string]: { any } } = {} -- table key -> its open orders as last sent
local checkedAt: { [string]: boolean } = {} -- table key -> whether its check was asked for
local openAt: { [string]: MenuData.Open } = {} -- table key -> its open items as last sent (MenuData's Open)
local lastState: { [number]: string } = {} -- order id -> the state last shown, to light a change

local rowViews: { [string]: { count: TextLabel, minus: Chip, plus: Chip, group: Frame, pick: Chip } } = {}
local categoryChips: { [string]: Chip } = {}
local shownChips = chipCols -- the category chips shown now (refreshTabs)
local render: () -> () -- the whole panel made again for the state (below)
local place: () -> () -- the panel's size and the list's (below)

-- the open items at the table the panel is open at, nil until the server has sent them
local function openHere(): MenuData.Open?
	return if S.tableKey then openAt[S.tableKey] else nil
end

-- Whether one more of the item `key` fits the basket's limits and the open-items caps.
local function canAdd(key: string): boolean
	local open = openHere()
	return (basket[key] or 0) < MAX_ITEM and MenuData.total(basket) < MAX_ORDER
		and (basket[key] ~= nil or MenuData.lines(basket) < MAX_LINES)
		and (open == nil or MenuData.full(MenuData.total(basket) + 1, open, V) == nil)
end

local function refreshRows()
	for key, view in rowViews do
		local n = basket[key] or 0
		HudText.text(view.count, string.format(cfg("CountFormat"), n, MAX_ITEM))
		HudText.role(view.count, if n > 0 then "Primary" else "Secondary")
		view.minus.button.Visible = n > 0
		view.minus.set("Rest")
		view.plus.set(if canAdd(key) then "Rest" else "Disabled")
		view.group.Visible = S.mode == "Order"
		view.pick.button.Visible = S.mode == "GiftItem"
	end
end

-- the counters (the open items with the basket over their caps, each lit at its cap), and ORDER: the basket's count, or
-- why the caps hold it
local function refreshBar()
	local n = MenuData.total(basket)
	local open = openHere()
	local held = if open then MenuData.held(basket, open, V) else nil
	-- the counters' line keeps its place, empty until the server has sent the open items
	if open then
		local mine, all = MenuData.caps(open.seated, V)
		HudText.text(youText, string.format(cfg("OpenPlayerFormat"), open.player + n, mine))
		HudText.text(tableText, string.format(cfg("OpenTableFormat"), open.table + n, all))
		HudText.role(youText, if open.player + n >= mine then "Primary" else "Secondary")
		HudText.role(tableText, if open.table + n >= all then "Primary" else "Secondary")
	else
		HudText.text(youText, "")
		HudText.text(tableText, "")
	end
	HudText.text(orderChip.button, if held then cfg("HeldWord" .. held) else string.format(cfg("OrderFormat"), n))
	orderChip.set(if n > 0 and not held then "Lit" else "Disabled")
	checkChip.set(if S.tableKey and checkedAt[S.tableKey] then "Disabled" else "Rest")
	-- JOIN at a grill table while builder1's module is there; ORDER takes what CHECK and JOIN leave
	local join = table.find(JOIN_PLACES, S.place) ~= nil and folder:FindFirstChild(cfg("JoinModule")) ~= nil
	joinChip.button.Visible = join
	orderChip.button.Size = UDim2.fromOffset(L.orderW(join), chipH)
end

-- where the player sits, for the title row: at a grill table their Dine folder's table and seat, else OpenMenu's place
local function whereNow(): string?
	local dine = player:FindFirstChild(PLACE.DineFolder)
	local seat = dine and dine:GetAttribute(PLACE.SeatAttribute)
	if seat and table.find(JOIN_PLACES, S.place) then
		return MenuLayout.where(PLACE, dine:GetAttribute(PLACE.TableAttribute), seat)
	end
	return S.where
end

-- the title: a held note, else the mode's words; where the player sits while ordering with no note; the SEND chip while
-- gift orders are on, lit while a gift is being picked
local function refreshTitle()
	local words = S.note
	if not words then
		if S.mode == "GiftItem" then
			words = cfg("GiftTitleItem")
		elseif S.mode == "GiftTable" then
			local item = if S.giftItem then MenuData.find(items, S.giftItem) else nil
			words = string.format(cfg("GiftTitleTable"), if item then item.name else "")
		else
			words = cfg("Title")
		end
	end
	HudText.text(titleText, words :: string)
	sendChip.button.Visible = S.giftsOn
	sendChip.set(if S.mode == "Order" then "Rest" else "Lit")
	local where = if S.mode == "Order" and not S.note then whereNow() else nil
	local titleW, whereW, right = L.title(S.giftsOn, where)
	dineText.Visible = where ~= nil
	if where then
		HudText.text(dineText, where)
		dineText.Size = UDim2.new(0, whereW, 1, 0)
		dineText.Position = UDim2.new(1, -right, 0, 0)
	end
	titleText.Size = UDim2.new(0, titleW, 1, 0)
end
-- the title follows the Dine folder (its seat after a SWITCH, gone when the place ends)
local function watchDine(d: Instance)
	if d.Name == PLACE.DineFolder then
		d.AttributeChanged:Connect(function()
			refreshTitle()
		end)
		refreshTitle()
	end
end
player.ChildAdded:Connect(watchDine)
player.ChildRemoved:Connect(function(d)
	if d.Name == PLACE.DineFolder then
		refreshTitle()
	end
end)
local existingDine = player:FindFirstChild(PLACE.DineFolder)
if existingDine then
	task.defer(watchDine, existingDine)
end

-- a note in the title for NoteSeconds
local function holdNote(words: string)
	S.noteToken += 1
	local token = S.noteToken
	S.note = words
	refreshTitle()
	task.delay(cfg("NoteSeconds"), function()
		if S.noteToken == token then
			S.note = nil
			refreshTitle()
		end
	end)
end

local function change(key: string, by: number)
	if by > 0 and not canAdd(key) then
		return
	end
	local n = (basket[key] or 0) + by
	basket[key] = if n > 0 then n else nil
	refreshRows()
	refreshBar()
end

-- one item's row
local function row(item: MenuData.Item, order: number)
	local f = frame(list, UDim2.new(1, 0, 0, rowH), "Row")
	f.LayoutOrder = order
	glyph(f, item.glyph)
	-- the - and + chips and the count, at the right; while a gift's item is picked a PICK chip stands in their place
	local groupW, countW = L.groupW, L.countW
	local group = frame(f, UDim2.fromOffset(groupW, chipH), "Count")
	group.AnchorPoint = Vector2.new(1, 0.5)
	group.Position = UDim2.fromScale(1, 0.5)
	local minus = chip(group, cfg("MinusText"), UDim2.fromOffset(chipH, chipH))
	local count = HudText.new("TextLabel", group, { text = "0", role = "Secondary" })
	count.Size = UDim2.fromOffset(countW, chipH)
	count.Position = UDim2.fromOffset(chipH + rowGap, 0)
	count.TextXAlignment = Enum.TextXAlignment.Center
	local plus = chip(group, cfg("PlusText"), UDim2.fromOffset(chipH, chipH))
	plus.button.AnchorPoint = Vector2.new(1, 0)
	plus.button.Position = UDim2.fromScale(1, 0)
	minus.button.Activated:Connect(function()
		change(item.key, -1)
	end)
	plus.button.Activated:Connect(function()
		change(item.key, 1)
	end)
	local pick = chip(f, cfg("GiftPickText"), UDim2.fromOffset(groupW, chipH))
	pick.button.AnchorPoint = Vector2.new(1, 0.5)
	pick.button.Position = UDim2.fromScale(1, 0.5)
	pick.button.Activated:Connect(function()
		S.giftItem, S.mode = item.key, "GiftTable"
		render()
	end)
	-- its name over its English line, between the glyph and the chips; the tag follows the name
	local text = frame(f, UDim2.new(0, L.textW, 0, nameH + labelH), "Text")
	text.AnchorPoint = Vector2.new(0, 0.5)
	text.Position = UDim2.new(0, L.textX, 0.5, 0)
	vertical(text, 0)
	local nameLine = frame(text, UDim2.new(1, 0, 0, nameH), "Name")
	nameLine.LayoutOrder = 1
	local tag = if item.tag then tagMark(nameLine, item.tag) else nil
	local nameW, tagX = L.name(item.name, item.tag)
	local name = label(nameLine, item.name, "Chip", "Primary")
	name.Size = UDim2.fromOffset(nameW, nameH)
	if tag then
		tag.AnchorPoint = Vector2.new(0, 0.5)
		tag.Position = UDim2.new(0, tagX, 0.5, 0)
	end
	label(frame(text, UDim2.new(1, 0, 0, labelH), "English"), item.english, "Label", "Secondary").Parent.LayoutOrder = 2
	rowViews[item.key] = { count = count, minus = minus, plus = plus, group = group, pick = pick }
end

-- one table's row in a gift's list: its name over how many sit there, and a SEND chip
local function targetRow(target: { key: string, name: string, seated: number }, order: number)
	local f = frame(list, UDim2.new(1, 0, 0, rowH), "Table")
	f.LayoutOrder = order
	local to = chip(f, cfg("GiftToText"), UDim2.fromOffset(L.toW, chipH))
	to.button.AnchorPoint = Vector2.new(1, 0.5)
	to.button.Position = UDim2.fromScale(1, 0.5)
	to.button.Activated:Connect(function()
		if S.giftItem then
			Gift:FireServer(target.key, S.giftItem)
		end
		S.mode, S.giftItem = "Order", nil
		render()
	end)
	local text = frame(f, UDim2.new(0, L.targetW, 0, nameH + labelH), "Text")
	text.AnchorPoint = Vector2.new(0, 0.5)
	text.Position = UDim2.fromScale(0, 0.5)
	vertical(text, 0)
	label(frame(text, UDim2.new(1, 0, 0, nameH), "Name"), target.name, "Chip", "Primary").Parent.LayoutOrder = 1
	label(frame(text, UDim2.new(1, 0, 0, labelH), "Seated"), string.format(cfg("SeatedFormat"), target.seated), "Label",
		"Secondary").Parent.LayoutOrder = 2
end

-- the chosen category's rows, or the tables of a gift
local function showList()
	clearList(list)
	table.clear(rowViews)
	local function none(words: string)
		local t = HudText.new("TextLabel", list, { text = words, size = "Label", role = "Secondary" })
		t.Size = UDim2.new(1, 0, 0, labelH)
		t.TextXAlignment = Enum.TextXAlignment.Left
	end
	if S.mode == "GiftTable" then
		for i, target in S.targets do
			targetRow(target, i)
		end
		if #S.targets == 0 then
			none(cfg("GiftNoTables"))
		end
	else
		local shown = MenuData.visible(items, S.category, S.place, attribute)
		for i, item in shown do
			row(item, i)
		end
		if #shown == 0 then
			none(cfg("NoItems"))
		end
	end
	list.CanvasPosition = Vector2.zero
	refreshRows()
end

-- Shows the category chips of the tabs that have something to list here for this player (MenuData.tabShown), in rows of
-- ChipColumns (a short last row stands to the left) or one scrolling row (place); the chosen category moves to the first
-- shown when its tab goes.
local function refreshTabs()
	local shownCount, first = 0, nil
	for _, name in categories do
		local shown = MenuData.tabShown(items, name, S.place, attribute)
		categoryChips[name].button.Visible = shown
		if shown then
			shownCount += 1
			first = first or name
		end
	end
	if first and not MenuData.tabShown(items, S.category, S.place, attribute) then
		S.category = first
	end
	for name, c in categoryChips do
		c.set(if name == S.category then "Lit" else "Rest")
	end
	shownChips = shownCount
	place()
end

function render()
	refreshTabs()
	refreshTitle()
	showList()
	refreshBar()
end

for i, name in categories do
	local c = chip(chipScroll, name, UDim2.new())
	c.button.LayoutOrder = i
	c.button.Activated:Connect(function()
		S.category = name
		if S.mode == "GiftTable" then
			S.mode = "GiftItem"
		end
		render()
	end)
	categoryChips[name] = c
end

-- The open orders of the table the panel is open at: the check's words if it was asked for, then a line each, its items
-- then its state; a line whose state just changed is lit for FlashSeconds.
local function showOrders()
	clearList(orderList)
	local key = S.tableKey
	local open = if key then ordersAt[key] else nil
	local lines = 0
	-- a line of words with a state word at its right; returns the words' label
	local function say(text: string, state: string): TextLabel
		lines += 1
		local line = frame(orderList, UDim2.new(1, 0, 0, labelH), "Order")
		line.LayoutOrder = lines
		local words = label(line, text, "Label", "Secondary")
		words.Size = UDim2.new(1, -(stateW + rowGap), 1, 0)
		local st = label(line, state, "Label", "Primary", Enum.TextXAlignment.Right)
		st.Size = UDim2.new(0, stateW, 1, 0)
		st.AnchorPoint = Vector2.new(1, 0)
		st.Position = UDim2.fromScale(1, 0)
		return words
	end
	if key and checkedAt[key] then
		HudText.role(say(cfg("CheckThanks"), cfg("CheckTotal")), "Primary")
	end
	for _, entry in open or {} do
		-- the items in the menu's order, as one row: "2 X NAME, +2 MORE" (MenuLayout.orderLine)
		local parts = {}
		for _, item in items do
			local n = entry.items[item.key]
			if n then
				table.insert(parts, { count = n, name = item.name })
			end
		end
		-- in the step state the order's step's word (its slowest item's), else the state's
		local word = if entry.state == STEP_STATE and entry.step then cfg("Step" .. entry.step) else cfg("State" .. entry.state)
		local words = say(MenuLayout.orderLine(V, parts), word or "")
		if lastState[entry.id] ~= nil and lastState[entry.id] ~= entry.state then
			HudText.role(words, "Primary")
			task.delay(cfg("FlashSeconds"), function()
				if words.Parent then
					HudText.role(words, "Secondary")
				end
			end)
		end
		lastState[entry.id] = entry.state
	end
	if lines == 0 then
		local none = HudText.new("TextLabel", orderList, { text = cfg("NoOrders"), size = "Label", role = "Secondary" })
		none.Size = UDim2.new(1, 0, 0, labelH)
		none.TextXAlignment = Enum.TextXAlignment.Left
	end
end

gui.Parent = player:WaitForChild("PlayerGui")

-- ---------------------------------------------------------------- the layout
function place()
	local camera = workspace.CurrentCamera
	local screen = gui.AbsoluteSize
	local s = SettingsRules.scale(if camera then camera.ViewportSize.Y else referenceH, V)
	-- the panel's height: the list as many whole rows as fit inside the screen's margins, the chips in their grid or
	-- one scrolling row (MenuLayout.fit)
	local contentH, listH, _, scroll, headH = MenuLayout.fit(L, V, shownChips, screen.Y / s - 2 * screenMargin)
	cells.FillDirectionMaxCells = if scroll then math.max(1, shownChips) else chipCols
	grid.Size = UDim2.new(1, 0, 0, headH - chipH - rowGap) -- under the title row and a RowGap
	chipScroll.CanvasSize = if scroll then UDim2.fromOffset(L.chipsW(shownChips) + 2 * RING_WIDTH, chipH + 2 * RING_WIDTH)
		else UDim2.new()
	head.Size = UDim2.new(1, 0, 0, headH)
	-- SettingsRules.panel stands a panel ButtonGap left of a disc, centred on it within the screen's margins: here the
	-- disc is the column of edge discs (ScreenMargin in from the right, ButtonSize wide) at the screen's middle
	local right, top, h = SettingsRules.panel(screen.X - screenMargin * s, screen.Y / 2, cfg("ButtonSize") * s,
		contentH * s, screen.Y, s, V)
	panel.Position = UDim2.fromOffset(right, top)
	panel.Size = UDim2.fromOffset(panelW, h / s)
	scale.Scale = s
	list.Size = UDim2.new(1, 0, 0, listH)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
local function watchCamera()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end
	place()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
watchCamera()

-- ---------------------------------------------------------------- unlocks
-- a tab or an item shows only while its player attribute is true: the chips and the list are made again when one changes
do
	local watched: { [string]: boolean } = {}
	local function watch(name: string?)
		if name and not watched[name] then
			watched[name] = true
			player:GetAttributeChangedSignal(name):Connect(function()
				if panel.Visible then
					render()
				end
			end)
		end
	end
	for _, item in items do
		watch(item.unlock)
	end
	for _, tab in MenuData.tabs do
		watch(tab.unlock)
	end
end

-- ---------------------------------------------------------------- open and close
local function showPanel(on: boolean)
	panel.Visible = on
	if on then
		render()
		showOrders()
	else
		S.tableKey, S.mode, S.giftItem, S.note = nil, "Order", nil, nil
	end
end
-- the one edge panel open at a time (EdgeSlot.panel): another panel opening closes it
local edge = EdgeSlot.panel(player, EDGE_OPEN, PRESENCE, SELF, showPanel)

-- the seat the player sat on when the panel opened: leaving it closes the panel (brief 22 item 35)
local openSeat: BasePart? = nil
local function seatNow(): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid.SeatPart
end

local function open(key: string, tablePlace: any, where: any)
	MenuData.keepOpen(kept, key)
	S.tableKey, S.mode, S.giftItem, S.note = key, "Order", nil, nil
	S.place = if type(tablePlace) == "string" then tablePlace else cfg("DefaultPlace")
	S.where = if type(where) == "table" then MenuLayout.where(PLACE, where.name, where.seat) else nil
	openSeat = seatNow()
	if edge.isOpen() then
		render()
		showOrders()
	else
		edge.open()
	end
end

-- a key opens the panel at that table (the same key again closes it, keeping the basket); nil (the server: the meal is
-- over) or anything else closes it and drops the kept basket. With a fourth value, the table the player's place moved
-- from (MenuServer.follow), the kept basket moves to key and a panel open there goes on at key; a closed one stays shut
OpenMenu.OnClientEvent:Connect(function(key: any, tablePlace: any, where: any, from: any)
	if type(key) == "string" and type(from) == "string" then
		MenuData.keepMove(kept, from, key)
		if edge.isOpen() and S.tableKey == from then
			open(key, tablePlace, where)
		end
	elseif type(key) ~= "string" then
		MenuData.keepEnd(kept)
		edge.close()
	elseif edge.isOpen() and key == S.tableKey then
		edge.close()
	else
		open(key, tablePlace, where)
	end
end)

-- Leaving the seat closes the panel at every order point (a jump, standing, an unseat, another seat, death or respawn);
-- the prompt opens it again, with the basket kept.
local function leftSeat()
	if edge.isOpen() and openSeat ~= nil and seatNow() ~= openSeat then
		edge.close()
	end
end
local function watchCharacter(character: Model)
	if edge.isOpen() then
		edge.close() -- a new character: the old one's seat is gone
	end
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid:GetPropertyChangedSignal("SeatPart"):Connect(leftSeat)
	humanoid.Seated:Connect(leftSeat)
	humanoid.Died:Connect(function()
		if edge.isOpen() then
			edge.close()
		end
	end)
end
player.CharacterAdded:Connect(watchCharacter)
if player.Character then
	task.spawn(watchCharacter, player.Character)
end

Orders.OnClientEvent:Connect(function(key: any, orders: any, checked: any, open: any)
	if type(key) == "string" and type(orders) == "table" then
		ordersAt[key] = orders
		checkedAt[key] = checked == true
		openAt[key] = MenuData.open(open)
		if key == S.tableKey then
			showOrders()
			refreshRows()
			refreshBar()
		end
	end
end)

-- whether gift orders are on and the tables to send to; a gift being picked ends when they go off
Gifts.OnClientEvent:Connect(function(on: any, targets: any)
	S.giftsOn = on == true
	S.targets = if type(targets) == "table" then targets else {}
	if not S.giftsOn and S.mode ~= "Order" then
		S.mode, S.giftItem = "Order", nil
	end
	if panel.Visible then
		render()
	end
end)

-- a gift's result: GIFT SENT, or the reason's words (GiftWord<Reason>), else GIFT REFUSED
GiftResult.OnClientEvent:Connect(function(sent: any, reason: any)
	local words = if sent == true then cfg("GiftSent") else (if type(reason) == "string" then cfg("GiftWord" .. reason) else nil)
	holdNote(words or cfg("GiftRefused"))
end)

-- ---------------------------------------------------------------- the bar and SEND
orderChip.button.Activated:Connect(function()
	local open = openHere()
	if S.tableKey and next(basket) ~= nil and not (open and MenuData.held(basket, open, V)) then
		Order:FireServer(S.tableKey, table.clone(basket))
		table.clear(basket)
		refreshRows()
		refreshBar()
	end
end)

-- CHECK: sent to the server, lit for FlashSeconds, then Disabled once the server says it was asked for
checkChip.button.Activated:Connect(function()
	if not S.tableKey or checkedAt[S.tableKey] then
		return
	end
	Check:FireServer(S.tableKey)
	checkChip.set("Lit")
	task.delay(cfg("FlashSeconds"), refreshBar)
end)

-- JOIN: builder1's JOIN MY TABLE (brief 29), through its module's openJoin
joinChip.button.Activated:Connect(function()
	local m = folder:FindFirstChild(cfg("JoinModule"))
	if m and m:IsA("ModuleScript") then
		(require(m) :: any).openJoin()
	end
end)

-- SEND: starts picking a gift's item; lit, it cancels
sendChip.button.Activated:Connect(function()
	S.mode, S.giftItem, S.note = if S.mode == "Order" then "GiftItem" else "Order", nil, nil
	render()
end)
