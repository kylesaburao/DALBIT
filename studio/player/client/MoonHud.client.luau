-- The MOON disc, its panel and the points toast (phase 6c1; docs/detail-notes/6c-design.md decisions 17, 20, 21, 22,
-- 26, 28 and 29; brief 25 Answers 1; README section 30), on each client, for every player.
-- The disc. MOON on the right edge, black glass with a ring, its word through HudText in the Secondary role at
-- LabelTextSize times the HUD scale (HudText.scale) as the other discs' (Primary while the panel is open). Its place is
-- ReplicatedStorage.DalbitPlayer.EdgeSlot's: EdgeSlot.place puts Kit.MoonPanel.EdgeSelf (Kit.Display.EdgeButtons' Moon,
-- between EMOTE and PHOTO) among the discs present by Kit.Display.EdgePresence (EdgeSlot.shown), at AnchorPoint
-- (1, 0.5), Position (1, -inset, 0.5, -rise) and the slot's size; re-placed on every rescale and, through
-- EdgeSlot.watch, whenever a disc comes or goes. MOON itself is always present. Its ring (MoonRules.ring), in
-- Kit.Display's ring roles: Lit while the panel is open; while an event is on (SkySync's Event) or the welcome runs
-- (State's welcome, once a session: PulseBreaths breaths), Lit and breathing, its transparency easing from
-- RingLitTransparency to PulseDepth and back over PulsePeriod on a sine (a looping tween, so it never flickers), or Lit
-- and still with the player's reduce motion on (Kit.Settings' ReduceMotion attribute); Rest otherwise.
-- The panel. The disc toggles it (an edge disc's panel has no close key), and it is one of the edge panels of which one
-- is open at a time (EdgeSlot.panel, by Kit.Display.EdgeOpenAttribute). One glass plate in the Panel plate role
-- (HudText.plate; CornerRadius), PanelWidth wide or as wide as its tab chips need (MoonRules.panelWidth), its right
-- edge ButtonGap left of the disc and centred on it within the screen's margins (SettingsRules.panel), PanelPadding
-- inside: the panel's own at its top and bottom, the header's, the edge line's and the body's at their sides (so the
-- body's scroll bar rides in that lane, clear of the rows). Its header stays: the total at TitleTextSize ("MOON 1,240";
-- PROFILE UNAVAILABLE in its place, Disabled, in a row as tall, until the first State), SAVING OFF while State says the
-- profile isn't saving, and the tab chips (Kit.MoonPanel.Tabs: lit on the tab shown, Disabled while unavailable). Under
-- an edge line the tab's body scrolls when the screen cuts it short, its scroll bar drawn only then:
--   SHOP: the priced items by slot (MoonRules.shop) as ordering cards (DalbitFood.MenuCard, Card.ShopColumns a row): the
--     item's model as shown in the boutique (ProfileParts.display; a move, emote or title has none: the card's mark), its
--     name, its price and OWNED or WORN when true; ring Lit while tapped, Disabled when it can be neither bought nor
--     gifted. A tapped card shows, under its slot's grid, BUY and GIFT (each Disabled when it can't be done), and for STAFF
--     (State's staff: every sold item usable without buying) EQUIP; GIFT opens a picker of the other players in this
--     server (each its DisplayName in its own case, HudText.Keep.Typed), a tap on one sending the gift. A tap on a
--     dimmed dance or emote (ProfileState.openShop, from the DANCE panel or the emote wheel) opens the panel on SHOP
--     (Kit.MoonPanel.ShopTab) with that item tapped, its row scrolled to the body's top once the layout has settled
--     (MoonRules.settled: the row's place on the canvas, the canvas's height and the window's alike two frames running,
--     or after ScrollSettleFrames), from its place on the canvas and clamped to the canvas (MoonRules.scrollTo); a tap
--     on another item, a tab or the disc drops the request; without a State the panel opens on EVENTS as ever, SHOP
--     chosen for when one arrives. A display's prompt in the world (the boutique's vitrines and table, the 151 lift
--     hall's vitrine: a ProximityPrompt tagged Kit.Profile.Display.PromptTag) opens SHOP the same way, at the item the
--     prompt's Item attribute names.
--   OWNED: the items the player may use by slot (MoonRules.owned: owned, or every sold item for STAFF), EQUIP lit on
--     what's worn (a tap takes it off; on another item, wears it), none in a played slot (MOVE, EMOTE), a gift's
--     ribbon line under it (the sender's DisplayName in its own case); NOTHING YET when empty.
--   ALBUM: the star roster's cards in a grid AlbumColumns across, centred (MoonRules.album, MoonRules.grid), a group's
--     members as a set under its name and SetFormat; a collected card flips on a tap (its name and group, or COLLECTED
--     and its day), a missing one an empty silhouette; under the grid the tapped card's name and HOLD, lit while the
--     character holds that card (its HeldKind and HeldItem attributes, Kit.Profile.Held: MoonRules.heldCard), a tap on
--     it putting the card away.
--   STATS: State's statRows (MoonRules.stats), plain rows under their groups' headings.
--   EVENTS: the event (EVENT, ON or OFF; while on STARTED BY over when it ends), the SCHEDULE (EVERY 3 NIGHTS, one row
--     per event night: EventsRules.schedule) and the SERVER (PLAYERS, TIME, WEATHER, CROWD), as Kit.Events words; while
--     shown it updates every Refresh seconds and at once when SkySync's Event, EventLocked or night count changes.
-- Headings Primary, a row's label Secondary, every value Primary. Every text through HudText (LabelFont, capitals, a
-- role and a size).
-- The toast. Each Toast (the server's words, "+20 MOON MEAL", in their own case: Kit's capitals, a player's name as
-- typed) shows as a small black-glass pill (the Panel plate role, fully round), its words ToastPaddingX (the staff
-- banner's PaddingX) from its ends (MoonRules.toastWidth), ScreenMargin under the top bar, centred on the screen or,
-- while this panel is open, in the strip left of it (MoonRules.toastX), fading in and out over ToastFade and shown
-- ToastSeconds; one at a time in order, and none while the staff's banner holds the top of the screen (MoonRules.push).
-- The profile. ReplicatedStorage.<Folder> (Kit.Profile.Client) is the profile server's: its Config (the catalogue and
-- the star roster, each JSON, by Kit.Profile.Client's CatalogueAttribute and StarsAttribute), State (the player's view
-- as JSON), Toast (finished words) and Request. State's one listener is ReplicatedStorage.DalbitPlayer.ProfileState,
-- which decodes it (MoonRules.state) for this panel, the DANCE panel and the emote wheel alike; this script reads the
-- view through it and wires Config, Toast and Request itself. None of it is waited on: until State arrives the profile
-- tabs are Disabled and EVENTS is shown, so the disc and its EVENTS tab stand in a place without the server. Requests
-- go out in order, at most one each RequestGap.
-- Sizes are px at ReferenceHeight under a UIScale of the HUD scale (the viewport's height over ReferenceHeight, clamped
-- to MinScale..MaxScale).
-- Values: ReplicatedStorage.DalbitPlayer.Moon (Kit.MoonPanel) and .Events (Kit.Events); the look:
-- ReplicatedStorage.DalbitDisplay. Names: MoonNames (those Configurations), MoonRules.Ring (the disc's ring states).
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.MoonHud. Mirror of
-- studio/player/client/MoonHud.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local folder = script.Parent
local MoonNames = require(folder:WaitForChild("MoonNames"))
local config = folder:WaitForChild(MoonNames.Config.Moon)
local events = folder:WaitForChild(MoonNames.Config.Events)
local display = ReplicatedStorage:WaitForChild("DalbitDisplay")
local skyFolder = ReplicatedStorage:WaitForChild("DalbitSky")
local sync = ReplicatedStorage:WaitForChild("SkySync")
-- the modules by their own names, written out so the type checker resolves each require
local MoonRules = require(folder:WaitForChild("MoonRules"))
local EventsRules = require(folder:WaitForChild("EventsRules"))
local EdgeSlot = require(folder:WaitForChild("EdgeSlot"))
local HudText = require(folder:WaitForChild("HudText"))
local SettingsRules = require(folder:WaitForChild("SettingsRules"))
local ProfileState = require(folder:WaitForChild("ProfileState"))
local rainLevel = require(skyFolder:WaitForChild("RainLevel"))
local RING = MoonRules.Ring

-- a Configuration's attributes read by name, as a table (V.Buy is the Buy attribute)
local function attributes(inst): any
	return setmetatable({}, {
		__index = function(_, name)
			return inst:GetAttribute(name)
		end,
	})
end
-- Kit.MoonPanel (MoonRules' words and sizes, the spacing EdgeSlot and SettingsRules read), Kit.Events (the EVENTS tab's
-- words and formats, EventsRules') and Kit.Display (the look), each read by name
local V = attributes(config)
local E = attributes(events)
local D = attributes(display)

local EVENT, LOCK = E.EventAttribute, E.LockAttribute
local COUNT_ATTR, DARK = E.CountAttribute, E.DarkAttribute
local SCHEDULE_COUNT: number = E.ScheduleCount
local REDUCE: string = V.ReduceMotion
local BANNER: string = V.BannerAttribute
local EDGE: string, PRESENCE: string, SELF: string = D.EdgeButtons, D.EdgePresence, V.EdgeSelf
local EDGE_OPEN: string = D.EdgeOpenAttribute
local TABS: { string } = string.split(V.Tabs, ",")
local ALWAYS: string = V.EventsTab
local GAP: number = V.RequestGap
local SETTLE_FRAMES: number = V.ScrollSettleFrames
-- screen px per CanvasPosition unit: CanvasPosition counts the ScrollingFrame's own screen px, as its
-- AbsoluteCanvasSize and AbsoluteWindowSize do, the HUD's UIScale already in them
local CANVAS_PX = 1

-- ---------------------------------------------------------------- the look (Kit.Display)
local RING_WIDTH: number = D.RingWidth
local ROUND = UDim.new(0.5, 0) -- a full round: the disc, chips and the toast's pill
local CARD_CORNER = UDim.new(0, V.CornerRadius)
local panelPad: number, sectionGap: number, rowGap: number = V.PanelPadding, V.SectionGap, V.RowGap
local labelH: number, chipH: number = V.LabelHeight, V.ChipHeight
local LEFT, RIGHT, CENTRE = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right, Enum.TextXAlignment.Center

local function corner(inst: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end
local function padAll(inst: GuiObject, px: number)
	local pad = Instance.new("UIPadding")
	local p = UDim.new(0, px)
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = p, p, p, p
	pad.Parent = inst
end
-- `px` inside inst's top and bottom (across: its left and right)
local function padTwo(inst: GuiObject, px: number, across: boolean?)
	local pad = Instance.new("UIPadding")
	local p = UDim.new(0, px)
	if across then
		pad.PaddingLeft, pad.PaddingRight = p, p
	else
		pad.PaddingTop, pad.PaddingBottom = p, p
	end
	pad.Parent = inst
end
local function list(inst: GuiObject, gap: number, across: boolean?): UIListLayout
	local l = Instance.new("UIListLayout")
	l.FillDirection = if across then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, gap)
	l.Parent = inst
	return l
end

-- ---------------------------------------------------------------- the GUI
local gui = Instance.new("ScreenGui")
gui.Name = "DalbitMoon"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- the screen under the topbar, as the other edge discs' GUIs
gui.DisplayOrder = V.DisplayOrder
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- the MOON disc
local disc = HudText.new("TextButton") :: TextButton
disc.Name = "Disc"
disc.AnchorPoint = Vector2.new(1, 0.5)
disc.BackgroundColor3 = D.Glass
disc.BackgroundTransparency = D.GlassTransparency
disc.BorderSizePixel = 0
corner(disc, ROUND)
local discWord = HudText.new("TextLabel", disc, { text = V.ButtonText, role = "Secondary", size = "Label" })
discWord.Size = UDim2.fromScale(1, 1)
local discRing = HudText.ring(disc, "Rest")
disc.Parent = gui

-- the panel beside it, at the HUD scale: the header, an edge line, the tab's body
local panelW: number = V.PanelWidth
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(1, 0)
panel.Size = UDim2.fromOffset(panelW, 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.Visible = false
HudText.plate(panel, "Panel")
corner(panel, CARD_CORNER)
padTwo(panel, panelPad) -- its sides' PanelPadding is the header's, the edge line's and the body's own, so the
-- body's scroll bar rides in that lane, clear of the rows
list(panel, 0)
panel.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = panel

-- the counter that orders a parent's rows (LayoutOrder)
local orders: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local function place(inst: GuiObject, parent: Instance)
	orders[parent] = (orders[parent] or 0) + 1
	inst.LayoutOrder = orders[parent]
	inst.Parent = parent
end

-- A frame across `parent`, as tall as its content (its rows `gap` apart).
local function box(parent: Instance, gap: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	list(f, gap)
	place(f, parent)
	return f
end
-- A row of `parent`, `h` tall.
local function row(parent: Instance, h: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, h)
	place(f, parent)
	return f
end
-- The SectionGap between two sections of `parent`, with an edge line across its middle (the STAFF panel's rule).
local function rule(parent: Instance): Frame
	local g = row(parent, sectionGap)
	local r = Instance.new("Frame")
	r.AnchorPoint = Vector2.new(0, 0.5)
	r.Position = UDim2.fromScale(0, 0.5)
	r.Size = UDim2.new(1, 0, 0, RING_WIDTH)
	r.BackgroundColor3 = D.GlassEdge
	r.BackgroundTransparency = D.GlassEdgeTransparency
	r.BorderSizePixel = 0
	r.Parent = g
	return g
end
-- A label across row `f` (less `room` px at its right), aligned to `side`, at LabelTextSize in `role`, with `words`
-- (in their own case with a HudText.Keep reason `keep`).
local function label(
	f: GuiObject,
	side: Enum.TextXAlignment,
	role: string,
	words: string,
	room: number?,
	keep: string?
): TextLabel
	local t = HudText.new("TextLabel", f, { text = words, size = "Label", role = role, keep = keep })
	t.Size = UDim2.new(1, -(room or 0), 1, 0)
	t.TextXAlignment = side
	return t
end
-- a heading or a fact: its words at the left in `role`, its value (Primary) at the right
local function line(parent: Instance, words: string, role: string, value: string): (Frame, TextLabel)
	local f = row(parent, labelH)
	label(f, LEFT, role, words)
	return f, label(f, RIGHT, "Primary", value)
end
-- a whole row of words alone
local function note(parent: Instance, role: string, words: string, keep: string?): TextLabel
	return label(row(parent, labelH), LEFT, role, words, nil, keep)
end

-- A chip `w` wide with `words` at ChipTextSize (in their own case with a HudText.Keep reason `keep`): the house's
-- flush key (Button glass, fully round, a ring).
local function chip(parent: Instance?, words: string, w: number, keep: string?): (TextButton, UIStroke)
	local c = HudText.new("TextButton", nil, { text = words, role = "Secondary", keep = keep }) :: TextButton
	c.Size = UDim2.fromOffset(w, chipH)
	c.BackgroundColor3 = D.Button
	c.BackgroundTransparency = D.ButtonTransparency
	c.BorderSizePixel = 0
	corner(c, ROUND)
	local ring = HudText.ring(c, "Rest")
	if parent then
		c.Parent = parent
	end
	return c, ring
end
-- a chip's state: "Lit" (Primary, lit ring), "Rest" (Secondary, resting ring) or "Disabled" (both Disabled)
local function chipState(c: TextButton, ring: UIStroke, state: string)
	HudText.role(c, if state == "Lit" then "Primary" elseif state == "Rest" then "Secondary" else "Disabled")
	HudText.ringRole(ring, state)
end
-- a chip at the right end of row `f`
local function rightChip(f: Frame, words: string, w: number, state: string, x: number?): TextButton
	local c, ring = chip(nil, words, w)
	c.AnchorPoint = Vector2.new(1, 0.5)
	c.Position = UDim2.new(1, -(x or 0), 0.5, 0)
	chipState(c, ring, state)
	c.Parent = f
	return c
end

-- the header: the total (or PROFILE UNAVAILABLE), SAVING OFF and the tab chips
local header = box(panel, rowGap)
local totalRow = row(header, chipH)
local totalWord = HudText.new("TextLabel", totalRow, { text = "", size = "Title", role = "Primary" })
totalWord.Size = UDim2.fromScale(1, 1)
totalWord.TextXAlignment = LEFT
totalRow.Visible = false
-- PROFILE UNAVAILABLE stands in the total's row, as tall, so the header keeps its height when State arrives
local unavailable = label(row(header, chipH), LEFT, "Disabled", V.Unavailable)
local savingOff = note(header, "Secondary", V.SavingOff)
savingOff.Parent.Visible = false
local tabRow = row(header, chipH)
list(tabRow, rowGap, true)
local tabChips: { [string]: { chip: TextButton, ring: UIStroke } } = {}
for _, name in TABS do
	local c, ring = chip(nil, V["Tab_" .. name], 0)
	place(c, tabRow)
	tabChips[name] = { chip = c, ring = ring }
end
padTwo(header, panelPad, true)
padTwo(rule(panel), panelPad, true)

-- the body: one box per tab, the shown one visible
local body = Instance.new("ScrollingFrame")
body.Name = "Body"
body.BackgroundTransparency = 1
body.BorderSizePixel = 0
body.Size = UDim2.fromScale(1, 0)
body.CanvasSize = UDim2.new()
body.AutomaticCanvasSize = Enum.AutomaticSize.Y
body.ScrollingDirection = Enum.ScrollingDirection.Y
body.ScrollBarThickness = 0 -- RingWidth only while the screen cuts the panel short (placePanel)
body.ScrollBarImageColor3 = D.RingRest
body.ScrollBarImageTransparency = D.RingRestTransparency
place(body, panel)
padTwo(body, panelPad, true)
local bodyLayout = list(body, 0)
local tabBoxes: { [string]: Frame } = {}
for _, name in TABS do
	local b = box(body, 0)
	b.Name = name
	b.Visible = false
	tabBoxes[name] = b
end

-- ---------------------------------------------------------------- the profile's data
local view: MoonRules.View? = nil
local catalogue: MoonRules.Catalogue? = nil
local catalogueJson: any = nil -- the catalogue's JSON as last read: decoded once a change
local stars: { [string]: MoonRules.Star } = {}
local request: RemoteEvent? = nil

-- the panel's own state
local open = false
local chosen: string? = nil -- the tab the player picked
local shown: string? = nil -- the tab shown (MoonRules.tab)
local pickedItem: string? = nil -- SHOP's tapped item
local scrollItem: string? = nil -- the item a shop request asked for: SHOP scrolls to its row once its place settles
local scrollRow: Frame? = nil -- that row, as SHOP last drew it
local settling: RBXScriptConnection? = nil -- the frame watch that scrolls to it
local giftFor: string? = nil -- the item the gift picker is open for
local pickedCard: string? = nil -- ALBUM's tapped card
local flipped: { [string]: boolean } = {}
-- the measured widths (HudText.width yields, so they arrive a moment after the GUI): every tab chip's, every action
-- chip's (BUY, GIFT, EQUIP, HOLD)
local actionW: number? = nil

local function decode(json: any): any
	if type(json) ~= "string" then
		return nil
	end
	local ok, raw = pcall(HttpService.JSONDecode, HttpService, json)
	return if ok then raw else nil
end

-- ---------------------------------------------------------------- requests
-- in order, at most one each RequestGap (the server applies no more), so a quick BUY then GIFT both go
local outbox, lastSent, sending = {}, -math.huge, false
local function send(...)
	if request == nil then
		return
	end
	table.insert(outbox, table.pack(...))
	if sending then
		return
	end
	sending = true
	task.spawn(function()
		while #outbox > 0 do
			local wait = SettingsRules.wait(lastSent, os.clock(), GAP)
			if wait > 0 then
				task.wait(wait)
			end
			local a = table.remove(outbox, 1)
			if request ~= nil then
				request:FireServer(table.unpack(a, 1, a.n))
			end
			lastSent = os.clock()
		end
		sending = false
	end)
end

-- ---------------------------------------------------------------- the profile tabs
local render: () -> () -- the header and the shown tab drawn anew (below)
local settle: () -> () -- a shop request's scroll once the layout settles (below)

local function clear(b: Frame)
	for _, c in b:GetChildren() do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
	orders[b] = 0
end

-- a tab's sections: the first one, then an edge line before each next one; each its rows RowGap apart
local function sections(b: Frame): () -> Frame
	local first = true
	return function(): Frame
		if not first then
			rule(b)
		end
		first = false
		return box(b, rowGap)
	end
end

-- SHOP's cards (MenuCard, scrolling in the body) and each item's model on show (ProfileParts.display)
local shop = {}
do
	local SHARED, KIT, CATALOGUE, PARTS, CARD = "DalbitShared", "Kit", "Catalogue", "ProfileParts", "MenuCard"
	local shared = ReplicatedStorage:WaitForChild(SHARED)
	local Kit, Catalogue = require(shared:WaitForChild(KIT)), require(shared:WaitForChild(CATALOGUE))
	local ProfileParts = require(ReplicatedStorage:WaitForChild(V.Folder):WaitForChild(PARTS))
	local MenuCard = require(ReplicatedStorage:WaitForChild(Kit.Food.Menu.Folder):WaitForChild(CARD))
	local function look(name: string): any
		return D[name]
	end
	shop.cards = MenuCard.new({ HudText = HudText, look = look, Kit = Kit, scroller = body, player = player })
	shop.columns = Kit.Food.Menu.Card.ShopColumns
	shop.build = function(id: string): () -> Model?
		return function()
			return ProfileParts.display(id, Kit, Catalogue)
		end
	end
end

local function renderShop(b: Frame)
	shop.cards.clear()
	if catalogue == nil or actionW == nil then
		note(b, "Disabled", V.Unavailable)
		return
	end
	local cardBox = shop.cards.box(panelW - 2 * panelPad, shop.columns, labelH)
	local nextSection = sections(b)
	local sec, grid, pickedSec, r = nil, nil, nil, nil
	for i, entry in MoonRules.shop(catalogue, view :: MoonRules.View, V) do
		if entry.heading then
			sec = nextSection()
			note(sec, "Primary", entry.heading)
			grid = shop.cards.grid(cardBox, shop.columns)
			place(grid, sec)
			continue
		end
		local picked = pickedItem == entry.item
		local card = shop.cards.card(grid, cardBox, {
			key = entry.item,
			name = entry.name,
			order = i,
			wholeCard = true,
			build = shop.build(entry.item),
			tap = function()
				pickedItem = if picked then nil else entry.item
				giftFor, scrollItem = nil, nil
				render()
			end,
		})
		card.ring(if picked then "Lit" elseif entry.buy or entry.gift then "Rest" else "Disabled")
		HudText.role(card.name, if picked then "Primary" elseif entry.gift then "Secondary" else "Disabled")
		label(card.footer, LEFT, "Secondary", MoonRules.price(entry.price, V))
		if entry.worn or entry.owned then
			label(card.footer, RIGHT, "Primary", if entry.worn then V.Worn else V.Owned)
		end
		if picked then
			pickedSec, r = sec, entry
			if scrollItem == entry.item then
				scrollRow = card.frame
			end
		end
	end
	if r == nil then
		return
	end
	-- the tapped item's BUY and GIFT (and EQUIP for STAFF, lit while worn) under its slot's grid; the gift picker
	sec = pickedSec
	local act = row(sec, chipH)
	if r.equip then
		rightChip(act, V.Equip, actionW, if r.worn then "Lit" else "Rest", 2 * (actionW + rowGap)).Activated:Connect(
			function()
				send("Equip", r.slot, if r.worn then nil else r.item)
			end
		)
	end
	rightChip(act, V.Buy, actionW, if r.buy then "Rest" else "Disabled", actionW + rowGap).Activated:Connect(function()
		if r.buy then
			send("Buy", r.item)
		end
	end)
	rightChip(act, V.Gift, actionW, if not r.gift then "Disabled" elseif giftFor == r.item then "Lit" else "Rest").Activated:Connect(
		function()
			if r.gift then
				giftFor = if giftFor == r.item then nil else r.item
				render()
			end
		end
	)
	if giftFor == r.item then
		note(sec, "Secondary", V.GiftHeading)
		local people = {}
		for _, p in Players:GetPlayers() do
			table.insert(people, { id = p.UserId, name = p.DisplayName })
		end
		local targets = MoonRules.giftTargets(people, player.UserId)
		if #targets == 0 then
			note(sec, "Disabled", V.NoPlayers)
		end
		for _, p in targets do
			local c, ring = chip(nil, p.name, 0, HudText.Keep.Typed) -- a DisplayName, as its player typed it
			c.Size = UDim2.new(1, 0, 0, chipH)
			chipState(c, ring, "Rest")
			place(c, sec)
			c.Activated:Connect(function()
				send("Gift", r.item, p.id)
				giftFor = nil
				render()
			end)
		end
	end
end

local function renderOwned(b: Frame)
	if catalogue == nil or actionW == nil then
		note(b, "Disabled", V.Unavailable)
		return
	end
	local rows = MoonRules.owned(catalogue, view :: MoonRules.View, V)
	if #rows == 0 then
		note(b, "Secondary", V.NothingOwned)
		return
	end
	local nextSection = sections(b)
	local sec = nil
	for _, r in rows do
		if r.heading then
			sec = nextSection()
			note(sec, "Primary", r.heading)
			continue
		end
		local f = row(sec, chipH)
		label(f, LEFT, if r.worn then "Primary" else "Secondary", r.name, if r.equip then actionW + rowGap else 0)
		if r.equip then
			rightChip(f, V.Equip, actionW, if r.worn then "Lit" else "Rest").Activated:Connect(function()
				send("Equip", r.slot, if r.worn then nil else r.item)
			end)
		end
		if r.from then
			note(sec, "Secondary", r.from, HudText.Keep.Typed) -- the sender's DisplayName in its own case
		end
	end
end

-- a card's words: a line or more, centred, at LabelTextSize
local function cardWords(card: TextButton, role: string, words: string)
	local t = HudText.new("TextLabel", nil, { text = words, size = "Label", role = role, lines = true })
	t.Size = UDim2.fromScale(1, 0)
	t.TextWrapped = true
	t.TextXAlignment = CENTRE
	place(t, card)
end

local function renderAlbum(b: Frame)
	local character = player.Character
	local held = if character ~= nil
		then MoonRules.heldCard(
			character:GetAttribute(V.HeldKindAttribute),
			character:GetAttribute(V.HeldItemAttribute),
			V
		)
		else nil
	local album = MoonRules.album(stars, view :: MoonRules.View, held, V)
	if #album == 0 then
		note(b, "Secondary", V.NothingOwned)
		return
	end
	local cardW, cardH = MoonRules.grid(panelW - 2 * panelPad, V) -- centred, any slack split either side
	local nextSection = sections(b)
	local picked = nil
	for _, s in album do
		local sec = nextSection()
		if s.group then
			line(sec, s.group, "Primary", s.set)
		end
		local grid = Instance.new("Frame")
		grid.BackgroundTransparency = 1
		grid.Size = UDim2.fromScale(1, 0)
		grid.AutomaticSize = Enum.AutomaticSize.Y
		local g = Instance.new("UIGridLayout")
		g.CellSize = UDim2.fromOffset(cardW, cardH)
		g.CellPadding = UDim2.fromOffset(rowGap, rowGap)
		g.FillDirectionMaxCells = V.AlbumColumns
		g.HorizontalAlignment = Enum.HorizontalAlignment.Center
		g.SortOrder = Enum.SortOrder.LayoutOrder
		g.Parent = grid
		place(grid, sec)
		for _, c in s.cards do
			if c.id == pickedCard and c.collected then
				picked = c
			end
			local card = HudText.new("TextButton", nil, { text = "" }) :: TextButton
			card.BackgroundColor3 = D.Button
			card.BackgroundTransparency = D.ButtonTransparency
			card.BorderSizePixel = 0
			corner(card, CARD_CORNER)
			HudText.ring(card, if not c.collected then "Disabled" elseif c.id == pickedCard then "Lit" else "Rest")
			padAll(card, rowGap)
			local face = list(card, rowGap)
			face.VerticalAlignment = Enum.VerticalAlignment.Center
			face.HorizontalAlignment = Enum.HorizontalAlignment.Center
			place(card, grid)
			if not c.collected then
				cardWords(card, "Disabled", V.Missing)
			else
				cardWords(card, "Primary", if flipped[c.id] then V.Collected else c.name)
				local under = if flipped[c.id] then c.date else c.group
				if under then
					cardWords(card, "Secondary", under)
				end
			end
			card.Activated:Connect(function()
				if c.collected then
					flipped[c.id] = not flipped[c.id]
					pickedCard = c.id
					render()
				end
			end)
		end
	end
	-- the tapped card's HOLD: lit while it is in hand; a tap puts it away
	if picked ~= nil and actionW ~= nil then
		local f = row(nextSection(), chipH)
		label(f, LEFT, "Primary", picked.name, actionW + rowGap)
		rightChip(f, V.Hold, actionW, if picked.held then "Lit" else "Rest").Activated:Connect(function()
			send("Hold", if picked.held then nil else picked.id)
		end)
	end
end

local function renderStats(b: Frame)
	local nextSection = sections(b)
	local sec = nil
	for _, l in MoonRules.stats((view :: MoonRules.View).statRows, V) do
		if l.heading then
			sec = nextSection()
			note(sec, "Primary", l.heading)
		else
			line(sec, l.label, "Secondary", l.value)
		end
	end
end

local renderers = { Shop = renderShop, Owned = renderOwned, Album = renderAlbum, Stats = renderStats }

-- ---------------------------------------------------------------- the EVENTS tab (Kit.Events, EventsRules)
local eventsBox = tabBoxes[ALWAYS]
local function status()
	return EventsRules.status(sync:GetAttribute(EVENT) == true, sync:GetAttribute(LOCK) == true, E)
end
local function scheduled(): { { night: string, when: string } }?
	local nightCount = sync:GetAttribute(COUNT_ATTR)
	if type(nightCount) ~= "number" then
		return nil
	end
	return EventsRules.schedule(nightCount, sync:GetAttribute(DARK) == true, E.Cadence, SCHEDULE_COUNT, E)
end
local function crowdLevel(): any -- Kit.Npc.Crowd's attribute (written by the server), nil while absent
	local f = ReplicatedStorage:FindFirstChild(E.CrowdFolder)
	local c = if f ~= nil then f:FindFirstChild(E.CrowdName) else nil
	return if c ~= nil then c:GetAttribute(E.CrowdAttribute) else nil
end
local function playerCount(): string
	return string.format(E.PlayersFormat, #Players:GetPlayers())
end
local function clock(): string
	return EventsRules.clock(Lighting.ClockTime, E)
end
local function weather(): string
	return EventsRules.weather(rainLevel(sync, workspace:GetServerTimeNow()), E)
end
local function crowd(): string
	return EventsRules.crowd(crowdLevel(), E.CrowdLevels, E.CrowdDefault)
end

-- EVENT: the state on the heading; STARTED BY over when it ends (a value alone on its row), both only while on
local eventSection = box(eventsBox, rowGap)
local firstStatus = status()
local whileOn = EventsRules.status(true, true, E) -- the rows' words while off, hidden until an event is on
local _, eventState = line(eventSection, E.EventHeading, "Primary", firstStatus.state)
local sourceRow, sourceValue = line(eventSection, E.SourceLabel, "Secondary", firstStatus.source or whileOn.source)
local endsRow = row(eventSection, labelH)
local endsValue = label(endsRow, RIGHT, "Primary", firstStatus.ends or whileOn.ends)
-- SCHEDULE: the cadence on the heading; one row per event night, made with its words once the night count arrives
rule(eventsBox)
local scheduleSection = box(eventsBox, rowGap)
line(scheduleSection, E.ScheduleHeading, "Primary", string.format(E.Every, E.Cadence))
local nights, whens = {}, {}
-- SERVER: the players, the time, the weather and the crowd as they stand now
rule(eventsBox)
local serverSection = box(eventsBox, rowGap)
note(serverSection, "Primary", E.ServerHeading)
local _, playersValue = line(serverSection, E.PlayersLabel, "Secondary", playerCount())
local _, timeValue = line(serverSection, E.TimeLabel, "Secondary", clock())
local _, weatherValue = line(serverSection, E.WeatherLabel, "Secondary", weather())
local _, crowdValue = line(serverSection, E.CrowdLabel, "Secondary", crowd())

local function refreshEvents()
	local now = status()
	HudText.text(eventState, now.state)
	sourceRow.Visible, endsRow.Visible = now.source ~= nil, now.ends ~= nil
	if now.source then
		HudText.text(sourceValue, now.source)
	end
	if now.ends then
		HudText.text(endsValue, now.ends)
	end
	local rows = scheduled()
	if rows ~= nil then
		for i, r in rows do
			if nights[i] then
				HudText.text(nights[i], r.night)
				HudText.text(whens[i], r.when)
			else
				local f = row(scheduleSection, labelH)
				nights[i] = label(f, LEFT, "Secondary", r.night)
				whens[i] = label(f, RIGHT, "Primary", r.when)
			end
		end
	end
	HudText.text(playersValue, playerCount())
	HudText.text(timeValue, clock())
	HudText.text(weatherValue, weather())
	HudText.text(crowdValue, crowd())
end
refreshEvents()

gui.Parent = player:WaitForChild(MoonNames.Roblox.PlayerGui)

-- ---------------------------------------------------------------- the header and the shown tab
local function drawHeader()
	local ready = view ~= nil
	totalRow.Visible = ready
	unavailable.Parent.Visible = not ready
	savingOff.Parent.Visible = ready and not (view :: MoonRules.View).saving
	if view ~= nil then
		HudText.text(totalWord, MoonRules.total(view.balance, V))
	end
	shown = MoonRules.tab(chosen, TABS, ready, ALWAYS)
	for _, t in MoonRules.tabs(TABS, ready, ALWAYS) do
		local c = tabChips[t.name]
		chipState(c.chip, c.ring, if t.name == shown then "Lit" elseif t.enabled then "Rest" else "Disabled")
		tabBoxes[t.name].Visible = t.name == shown
	end
end

-- the shown tab drawn anew from the data (the EVENTS tab updates in place)
function render()
	drawHeader()
	if not open or not shown then
		return
	end
	if shown == ALWAYS then
		refreshEvents()
		return
	end
	local b = tabBoxes[shown]
	clear(b)
	scrollRow = nil
	if view ~= nil and renderers[shown] ~= nil then
		renderers[shown](b)
	end
	if scrollRow then
		settle()
	end
end

-- A shop request's row to the body's top once the layout has settled, then the request is done. Each frame while the
-- request stands and the panel is open on SHOP with the row drawn: the row's place on the canvas (from the shown tab's
-- box, the canvas's top), the canvas's height and the window's; once two frames read alike (MoonRules.settled), or
-- after SETTLE_FRAMES with the row drawn, the body scrolls (MoonRules.scrollTo). A redraw draws the row anew and the
-- watch reads it there.
local function stopSettling()
	if settling ~= nil then
		settling:Disconnect()
		settling = nil
	end
end
function settle()
	if settling ~= nil then
		return
	end
	local was: MoonRules.Reading? = nil
	local frames = 0
	settling = RunService.Heartbeat:Connect(function()
		local target = scrollRow
		local tabBox = if shown ~= nil then tabBoxes[shown] else nil
		if not open or scrollItem == nil then
			stopSettling()
			return
		end
		if target == nil or target.Parent == nil or tabBox == nil then
			was = nil
			return
		end
		local now = {
			at = target.AbsolutePosition.Y - tabBox.AbsolutePosition.Y,
			canvas = body.AbsoluteCanvasSize.Y,
			window = body.AbsoluteWindowSize.Y,
		}
		frames += 1
		if not MoonRules.settled(was, now) and frames < SETTLE_FRAMES then
			was = now
			return
		end
		body.CanvasPosition = Vector2.new(
			0,
			MoonRules.scrollTo(target.AbsolutePosition.Y, tabBox.AbsolutePosition.Y, now.canvas, now.window, CANVAS_PX)
		)
		scrollItem = nil
		stopSettling()
	end)
end

for _, name in TABS do
	tabChips[name].chip.Activated:Connect(function()
		local enabled = view ~= nil or name == ALWAYS
		if enabled and name ~= shown then
			chosen = name
			scrollItem = nil
			body.CanvasPosition = Vector2.zero
			render()
		end
	end)
end

-- ---------------------------------------------------------------- the ring
local pulse: Tween? = nil
local ringShown: string? = nil
local welcomeEnds = -math.huge -- os.clock when the welcome pulse ends
local welcomed = false -- the welcome pulses once a session
local BREATH = TweenInfo.new(V.PulsePeriod / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)

-- the ring's state (MoonRules.ring): Rest and Lit are Kit.Display's ring roles; Pulse is Lit, breathing to PulseDepth
-- (Kit.Events' own depth, between the Lit and Rest roles' transparencies)
local function ring()
	local state = MoonRules.ring(
		open,
		sync:GetAttribute(EVENT) == true,
		os.clock() < welcomeEnds,
		player:GetAttribute(REDUCE) == true
	)
	if state == ringShown then
		return
	end
	ringShown = state
	if pulse ~= nil then
		pulse:Cancel()
		pulse = nil
	end
	HudText.ringRole(discRing, if state == RING.Rest then "Rest" else "Lit")
	if state == RING.Pulse then
		local breath = TweenService:Create(discRing, BREATH, { Transparency = V.PulseDepth })
		breath:Play()
		pulse = breath
	end
end
ring()

-- ---------------------------------------------------------------- the layout
local hudScale = 1
local shownToast: CanvasGroup? = nil -- the toast on screen
-- the toast's place: ScreenMargin under the top bar, centred on the screen, or in the strip left of the open panel
-- (MoonRules.toastX)
local function placeToast()
	local pill = shownToast
	if pill == nil then
		return
	end
	local w = pill.Size.X.Offset * hudScale
	-- the panel's left edge: its right edge (AnchorPoint 1) less its width at the HUD scale, as placeAll set them
	local left = if open then panel.Position.X.Offset - panelW * hudScale else nil
	pill.Position =
		UDim2.fromOffset(MoonRules.toastX(gui.AbsoluteSize.X, w, left, hudScale, V), V.ScreenMargin * hudScale)
end
local function placeAll()
	local camera = workspace.CurrentCamera
	local screen = gui.AbsoluteSize
	local s = SettingsRules.scale(if camera then camera.ViewportSize.Y else V.ReferenceHeight, V)
	hudScale = s
	local slot = EdgeSlot.place(EDGE, SELF, EdgeSlot.shown(player, PRESENCE), screen.Y, s, V)
	disc.Visible = slot ~= nil
	if slot == nil then
		return
	end
	disc.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
	disc.Size = UDim2.fromOffset(slot.size, slot.size)
	HudText.scale(discWord, s)
	-- the body as tall as its content, at most what the screen less its margins leaves under the header; the scroll
	-- bar only when that cuts it short
	local right, centre = screen.X - slot.inset, screen.Y / 2 - slot.rise
	local above = header.AbsoluteSize.Y + (sectionGap + 2 * panelPad) * s
	local content = above + bodyLayout.AbsoluteContentSize.Y
	local pRight, top, h, cut = SettingsRules.panel(right, centre, slot.size, content, screen.Y, s, V)
	panel.Position = UDim2.fromOffset(pRight, top)
	scale.Scale = s
	body.Size = UDim2.new(1, 0, 0, math.max(0, (h - above) / s))
	body.ScrollBarThickness = if cut then RING_WIDTH else 0
	placeToast()
end
EdgeSlot.watch(player, PRESENCE, placeAll)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeAll)
header:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeAll)
bodyLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(placeAll)
local function watchCamera()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(placeAll)
	end
	placeAll()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
watchCamera()

-- the measured widths: the tab chips (the panel as wide as they need), then the action chips
task.spawn(function()
	local t = 0
	for _, name in TABS do
		t = math.max(t, MoonRules.chipWidth(HudText.width(V["Tab_" .. name], "Chip"), V))
	end
	local a = 0
	for _, words in { V.Buy, V.Gift, V.Equip, V.Hold } do
		a = math.max(a, MoonRules.chipWidth(HudText.width(words, "Chip"), V))
	end
	actionW = a
	for _, c in tabChips do
		c.chip.Size = UDim2.fromOffset(t, chipH)
	end
	panelW = MoonRules.panelWidth(t, #TABS, V)
	panel.Size = UDim2.fromOffset(panelW, 0)
	render()
	placeAll()
end)

-- ---------------------------------------------------------------- open and close
-- shows or hides the panel and lights the disc (EdgeSlot.panel calls it on each change of its state)
local function showPanel(on: boolean)
	open = on
	if not on then
		scrollItem = nil
	end
	panel.Visible = on
	render()
	HudText.role(discWord, if on then "Primary" else "Secondary")
	ring()
	placeToast()
end
-- the one edge panel open at a time (EdgeSlot.panel): the disc toggles it, another disc's panel closes it
local edge = EdgeSlot.panel(player, EDGE_OPEN, PRESENCE, SELF, showPanel)
disc.Activated:Connect(edge.toggle)
-- a tap on a dimmed dance or emote (ProfileState.openShop): SHOP with that item tapped and scrolled to, opened through
-- this disc's EdgeSlot.panel (an open DANCE panel or wheel closes)
ProfileState.shopAsked:Connect(function(item: string?)
	chosen = V.ShopTab
	pickedItem, scrollItem, giftFor = item, item, nil
	body.CanvasPosition = Vector2.zero
	if open then
		render()
	else
		edge.open()
	end
end)
-- a display's prompt in the world (the boutique's and the 151 lift hall's vitrine, tagged ShopPromptTag): SHOP at the
-- item its attribute ShopPromptItemAttribute names (the server sets it), or at the top without one
ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
	if CollectionService:HasTag(prompt, V.ShopPromptTag) then
		local item = prompt:GetAttribute(V.ShopPromptItemAttribute)
		ProfileState.openShop(if type(item) == "string" then item else nil)
	end
end)

-- the event's state and the night count at once; the ring with the event and with reduce motion
for _, name in { EVENT, LOCK, COUNT_ATTR, DARK } do
	sync:GetAttributeChangedSignal(name):Connect(function()
		ring()
		if open and shown == ALWAYS then
			refreshEvents()
		end
	end)
end
player:GetAttributeChangedSignal(REDUCE):Connect(ring)
-- HOLD with the card in hand: the character's held-item attributes, on each character
local function heldChanged()
	if open and shown ~= ALWAYS then
		render()
	end
end
local function watchCharacter(character: Model)
	for _, name in { V.HeldKindAttribute, V.HeldItemAttribute } do
		character:GetAttributeChangedSignal(name):Connect(heldChanged)
	end
	heldChanged()
end
player.CharacterAdded:Connect(watchCharacter)
if player.Character then
	watchCharacter(player.Character)
end
-- the gift picker's players
local function playersChanged()
	if open and giftFor ~= nil then
		render()
	end
end
Players.PlayerAdded:Connect(playersChanged)
Players.PlayerRemoving:Connect(function()
	task.defer(playersChanged)
end)

-- the EVENTS tab's clock, players, weather and crowd while it is shown
task.spawn(function()
	while gui.Parent do
		task.wait(E.Refresh)
		if open and shown == ALWAYS then
			refreshEvents()
		end
	end
end)

-- ---------------------------------------------------------------- the toast
local queue = MoonRules.queue()
local fade = TweenInfo.new(V.ToastFade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local function toast(words: any)
	if type(words) ~= "string" then
		return
	end
	local now = workspace:GetServerTimeNow()
	local t = MoonRules.push(queue, words, now, MoonRules.bannerUntil(sync:GetAttribute(BANNER), V), V)
	task.spawn(function()
		task.wait(math.max(0, t.start - now))
		-- the server's words, a player's name among them in its own case
		local w = MoonRules.toastWidth(HudText.width(t.words, "Chip", HudText.Keep.Typed), V)
		-- a CanvasGroup, so the pill fades whole, holding the glass inset by the edge line's width (it clips)
		local pill = Instance.new("CanvasGroup")
		pill.Name = "Toast"
		pill.AnchorPoint = Vector2.new(0.5, 0)
		pill.Size = UDim2.fromOffset(w + 2 * RING_WIDTH, chipH + 2 * RING_WIDTH)
		pill.BackgroundTransparency = 1
		pill.GroupTransparency = 1
		padAll(pill, RING_WIDTH)
		local pillScale = Instance.new("UIScale")
		pillScale.Scale = hudScale
		pillScale.Parent = pill
		local sheet = Instance.new("Frame")
		sheet.Size = UDim2.fromScale(1, 1)
		HudText.plate(sheet, "Panel")
		corner(sheet, ROUND)
		sheet.Parent = pill
		local word = HudText.new("TextLabel", sheet, { text = t.words, role = "Primary", keep = HudText.Keep.Typed })
		word.Size = UDim2.fromScale(1, 1)
		pill.Parent = gui
		shownToast = pill
		placeToast()
		TweenService:Create(pill, fade, { GroupTransparency = 0 }):Play()
		task.wait(math.max(0, t.hide - workspace:GetServerTimeNow()))
		TweenService:Create(pill, fade, { GroupTransparency = 1 }):Play()
		task.wait(math.max(0, t.gone - workspace:GetServerTimeNow()))
		if shownToast == pill then
			shownToast = nil
		end
		pill:Destroy()
	end)
end

-- ---------------------------------------------------------------- the profile server (never waited on)
-- the view, after each State (ProfileState's, the one listener); and once now, for a State that came before this script
local function onState()
	local v = ProfileState.view()
	if v == nil then
		return
	end
	view = v
	if v.welcome and not welcomed then
		welcomed = true
		local now = os.clock()
		welcomeEnds = MoonRules.welcomeUntil(now, V)
		task.delay(welcomeEnds - now, ring)
		ring()
	end
	render()
end

local function readConfig(c: Instance)
	local json = c:GetAttribute(V.CatalogueAttribute)
	if json ~= catalogueJson then
		catalogueJson = json
		catalogue = MoonRules.catalogue(decode(json))
	end
	stars = MoonRules.stars(decode(c:GetAttribute(V.StarsAttribute)))
	render()
end

local function attachChild(c: Instance)
	if c.Name == V.Config then
		readConfig(c)
		c.AttributeChanged:Connect(function()
			readConfig(c)
		end)
	elseif c.Name == V.Toast and c:IsA("RemoteEvent") then
		c.OnClientEvent:Connect(toast)
	elseif c.Name == V.Request and c:IsA("RemoteEvent") then
		request = c
	end
end

local attached = false
local function attach(f: Instance)
	if attached then
		return
	end
	attached = true
	f.ChildAdded:Connect(attachChild)
	for _, c in f:GetChildren() do
		attachChild(c)
	end
end
local profileFolder = ReplicatedStorage:FindFirstChild(V.Folder)
if profileFolder ~= nil then
	attach(profileFolder)
end
ReplicatedStorage.ChildAdded:Connect(function(c)
	if c.Name == V.Folder then
		attach(c)
	end
end)
ProfileState.changed:Connect(onState)
onState()
render()
