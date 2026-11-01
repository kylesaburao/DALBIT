--!strict
-- The MENU panel (phase 6b1, decisions 3, 38, 41 and 67; README section 15 "House UI kit"): where a diner at a table picks
-- what to order, on each client, in the lift HUD's language. This script wires the panel's parts together and holds its
-- lifetime; each part's header is its contract:
--   MenuShell    the GUI: the glass plate, the head (title row, category chips), the item list's box, the ORDER bar and
--                YOUR ORDERS' box, and the panel's size and place on the screen;
--   MenuRows     the item list's ordering cards (MenuCard: each item's model, name and count), and a gift's table rows;
--   MenuOrders   YOUR ORDERS' lines;
--   MenuBasket   the unsent basket and its limits (pure);
--   MenuState    which table the panel is open at, its mode and what the server last sent (pure);
--   MenuRemotes  the seven remotes, with the server's messages checked for their shape;
--   MenuChrome, MenuGlyphs   the building blocks (frames, labels, chips) and the item glyphs and tags;
--   MenuCard, MenuCardFood   the ordering card (the shared card, with the MOON panel's SHOP) and an item's model for it;
--   MenuLayout   every box's arithmetic (pure); MenuData   the menu's data and rules (pure).
-- It opens when the server sends OpenMenu with a table's key and place (the tablet's prompt at the table; ServerScriptService.
-- DalbitFood.Menu, with where the player sits for a tablet place) and closes when the player leaves the seat they opened
-- it on (a jump, standing, an unseat, another seat, death or a new character), when the server sends it nil (the meal
-- is over: the unsent basket, otherwise kept for that table until the panel opens there again, goes; MenuData.keepOpen,
-- keepEnd), when another edge panel opens (it is one of the edge panels of which one is open at a time: EdgeSlot.panel, by
-- Kit.Display.EdgeOpenAttribute, under its own name, Kit.Food.Menu's EdgeSelf), and when the server sends the key it is
-- open at again (the prompt pressed twice: no edge panel has a close button). It has no disc.
-- What it shows:
--   the title MENU, and the SEND chip at its right while gift orders are on (the server's Gifts); right-aligned on the
--   same row, left of the SEND chip when it shows, in the Secondary role, where the player sits (brief 22 item 28, brief 23
--   answer 11: one ordering menu at every order point): at a grill table their Dine folder's table and seat (Kit.Food.Place,
--   TABLE 12 | SEAT 3, or SEAT 3 at a table with no number), else the place OpenMenu names (its `where`: GLASS BAR | SEAT
--   3, or the name alone); not while a gift is being picked or a note holds the title;
--   the category chips (Kit.Food.Menu's Categories, the chosen one lit): a chip is shown only while its tab has something
--   to list for this table's place and this player (MenuData.tabShown), so a gated tab (AFTER DARK, MenuData.tabs) appears
--   and goes with its player attribute (the local player's GetAttributeChangedSignal);
--   the chosen category's items (MenuData.visible), each a MenuRows ordering card;
--   the ORDER bar: YOU and TABLE, the player's and the table's open items with the basket over their caps
--   (OpenPlayerFormat and OpenTableFormat on MenuData.caps, from the open items the server sends with Orders), each lit
--   (the Primary role) at its cap; then ORDER with the basket's count (it sends the basket and empties it; Disabled while
--   empty), CHECK (lit for FlashSeconds after a press; Disabled once the check was asked for) and JOIN (CHECK's size, brief
--   29: shown at a grill table, Kit.Food.Menu's JoinPlaces, while builder1's JoinModule is there; a press calls its
--   openJoin()), ORDER taking the width they leave. While the open-items caps hold the order (MenuData.held: the basket
--   does not fit, or nothing more fits) ORDER is Disabled and says why (HeldWord<Reason>: WAIT FOR DELIVERY, TABLE FULL).
--   A free refill is an item in the PLATES list;
--   YOUR ORDERS (MenuOrders).
-- SEND (a gift order, 6c-design 28): the chip turns the list into a pick of one item (each row a PICK chip in place of its
-- count), then of one of the tables the server lists (a TABLE row with its seated count and a SEND chip); the server's
-- GiftResult shows GIFT SENT or why not in the title for NoteSeconds. The chip, lit, cancels. The gift goes over Gift as the
-- table's key and the item's key; the server holds it to the same rules as an order.
-- Every connection the panel and its parts make goes in `connections`, which lives as long as this script.
-- Values: ReplicatedStorage.DalbitFood.Menu (Kit.Food.Menu, items as JSON); the look: ReplicatedStorage.DalbitDisplay.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.MenuPanel. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuPanel.client.luau in the project folder.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- the instances this script reaches by name
local NAMES = table.freeze({
	Player = "DalbitPlayer",
	Shared = "DalbitShared",
	Display = "DalbitDisplay",
	Kit = "Kit",
	Menu = "Menu",
	Remotes = "Remotes",
	PlayerGui = "PlayerGui",
	Humanoid = "Humanoid",
	EdgeSlot = "EdgeSlot",
	HudText = "HudText",
	SettingsRules = "SettingsRules",
	MenuData = "MenuData",
	MenuLayout = "MenuLayout",
	MenuBasket = "MenuBasket",
	MenuState = "MenuState",
	MenuChrome = "MenuChrome",
	MenuGlyphs = "MenuGlyphs",
	MenuRows = "MenuRows",
	MenuCard = "MenuCard",
	MenuCardFood = "MenuCardFood",
	MenuOrders = "MenuOrders",
	MenuRemotes = "MenuRemotes",
	MenuShell = "MenuShell",
})
local HELD_PREFIX, GIFT_WORD_PREFIX = "HeldWord", "GiftWord" -- Kit.Food.Menu's HeldWord<Reason> and GiftWord<Reason>
local LIST_SEPARATOR = "," -- Kit.Food.Menu's JoinPlaces list

local player = Players.LocalPlayer
local folder = script.Parent
local playerFolder = ReplicatedStorage:WaitForChild(NAMES.Player)
local config = folder:WaitForChild(NAMES.Menu)
local display = ReplicatedStorage:WaitForChild(NAMES.Display)
local function module(name: string): any
	return require(folder:WaitForChild(name))
end
local MenuData = module(NAMES.MenuData)
local MenuLayout = module(NAMES.MenuLayout)
local MenuBasket = module(NAMES.MenuBasket)
local MenuState = module(NAMES.MenuState)
local MenuChrome = module(NAMES.MenuChrome)
local MenuGlyphs = module(NAMES.MenuGlyphs)
local MenuRows = module(NAMES.MenuRows)
local MenuCard = module(NAMES.MenuCard)
local MenuCardFood = module(NAMES.MenuCardFood)
local MenuOrders = module(NAMES.MenuOrders)
local MenuRemotes = module(NAMES.MenuRemotes)
local MenuShell = module(NAMES.MenuShell)
type EdgeSlotT = typeof(require(game.ReplicatedStorage.DalbitPlayer.EdgeSlot))
type HudTextT = typeof(require(game.ReplicatedStorage.DalbitPlayer.HudText))
type SettingsRulesT = typeof(require(game.ReplicatedStorage.DalbitPlayer.SettingsRules))
type KitT = typeof(require(game.ReplicatedStorage.DalbitShared.Kit))
-- the JOIN module's one call this panel makes (Kit.Food.Menu.JoinModule, placed beside it at run time)
type JoinModuleT = { openJoin: () -> () }
local EdgeSlot = require(playerFolder:WaitForChild(NAMES.EdgeSlot)) :: EdgeSlotT
local HudText = require(playerFolder:WaitForChild(NAMES.HudText)) :: HudTextT
local SettingsRules = require(playerFolder:WaitForChild(NAMES.SettingsRules)) :: SettingsRulesT
local Kit = require(ReplicatedStorage:WaitForChild(NAMES.Shared):WaitForChild(NAMES.Kit)) :: KitT
local PLACE = Kit.Food.Place

local function look(name: string): any
	return display:GetAttribute(name)
end
-- Kit.Food.Menu read by name: MenuData's vocabulary and the spacing EdgeSlot and SettingsRules read
local V: any = setmetatable({}, {
	__index = function(_, name)
		return config:GetAttribute(name)
	end,
})
-- the local player's attributes by name: what an item's or a tab's `unlock` is read against
local function attribute(name: string): any
	return player:GetAttribute(name)
end

local connections: { RBXScriptConnection } = {} -- every connection the panel and its parts make
local function own(connection: RBXScriptConnection)
	connections[#connections + 1] = connection
end

local Mode = MenuState.Mode
local Ring = MenuChrome.Ring
local Role = MenuChrome.Role
local items: { any } = HttpService:JSONDecode(V[V.ItemsAttribute])
local categories: { string } = MenuData.categories(V)
local EDGE_OPEN: string, PRESENCE: string, SELF: string = look("EdgeOpenAttribute"), look("EdgePresence"), V.EdgeSelf
local JOIN_PLACES = string.split(V.JoinPlaces, LIST_SEPARATOR)
local chipH: number, chipCols: number = V.ChipHeight, V.ChipColumns

-- ---------------------------------------------------------------- the parts
local remotes = MenuRemotes.new(folder:WaitForChild(NAMES.Remotes), V, connections)
local L = MenuLayout.new(V, HudText.width) -- the panel's boxes (MenuLayout)
local chrome = MenuChrome.new({ HudText = HudText, V = V, look = look, connections = connections })
local glyphs = MenuGlyphs.new({ chrome = chrome, HudText = HudText, V = V, look = look, L = L })
local shell =
	MenuShell.new({ chrome = chrome, HudText = HudText, V = V, L = L, look = look, SettingsRules = SettingsRules })
local orders =
	MenuOrders.new({ chrome = chrome, HudText = HudText, V = V, L = L, items = items, list = shell.orderList })
local S = MenuState.new(V.DefaultPlace, categories[1])
local basket = MenuBasket.new(V) -- the unsent basket, kept for the sitting at its table
local panel = shell.panel

local categoryChips: { [string]: any } = {}
local shownChips = chipCols -- the category chips shown now (refreshTabs)
local render: () -> () -- the whole panel made again for the state (below)

-- Whether one more of the item `key` fits the basket's limits and the open-items caps.
local function canAdd(key: string): boolean
	return basket.canAdd(key, MenuState.openHere(S))
end

-- the counters (the open items with the basket over their caps, each lit at its cap), and ORDER: the basket's count, or
-- why the caps hold it
local function refreshBar()
	local n = basket.total()
	local open = MenuState.openHere(S)
	local held = basket.held(open)
	-- the counters' line keeps its place, empty until the server has sent the open items
	if open ~= nil then
		local mine, all = MenuData.caps(open.seated, V)
		HudText.text(shell.youText, string.format(V.OpenPlayerFormat, open.player + n, mine))
		HudText.text(shell.tableText, string.format(V.OpenTableFormat, open.table + n, all))
		HudText.role(shell.youText, if open.player + n >= mine then Role.Primary else Role.Secondary)
		HudText.role(shell.tableText, if open.table + n >= all then Role.Primary else Role.Secondary)
	else
		HudText.text(shell.youText, "")
		HudText.text(shell.tableText, "")
	end
	HudText.text(
		shell.orderChip.button,
		if held ~= nil then V[HELD_PREFIX .. held] else string.format(V.OrderFormat, n)
	)
	shell.orderChip.set(if n > 0 and held == nil then Ring.Lit else Ring.Disabled)
	shell.checkChip.set(if S.tableKey ~= nil and S.checkedAt[S.tableKey] then Ring.Disabled else Ring.Rest)
	-- JOIN at a grill table while builder1's module is there; ORDER takes what CHECK and JOIN leave
	local join = table.find(JOIN_PLACES, S.place) ~= nil and folder:FindFirstChild(V.JoinModule) ~= nil
	shell.joinChip.button.Visible = join
	shell.orderChip.button.Size = UDim2.fromOffset(L.orderW(join), chipH)
	shell.bar.refresh(open, n, held) -- the counters' words and rails and ORDER's words (OrderBar)
end

-- the item list's rows (MenuRows): a - or + changes the basket, PICK and a table's SEND carry a gift on
local rows: any -- made below, once the actions it calls are
local function refreshRows()
	rows.refresh(basket.count, canAdd, S.mode)
end

local function change(key: string, by: number)
	if not basket.change(key, by, MenuState.openHere(S)) then
		return
	end
	refreshRows()
	refreshBar()
end

rows = MenuRows.new({
	chrome = chrome,
	glyphs = glyphs,
	HudText = HudText,
	V = V,
	L = L,
	list = shell.list,
	cards = MenuCard.new({ HudText = HudText, look = look, Kit = Kit, scroller = shell.list, player = player }),
	model = MenuCardFood.new(Kit),
	columns = Kit.Food.Menu.Card.Columns,
	actions = {
		change = change,
		pickGift = function(key: string)
			MenuState.pickGift(S, key)
			render()
		end,
		sendGift = function(target)
			if S.giftItem ~= nil then
				remotes.gift(target.key, S.giftItem)
			end
			MenuState.endGift(S)
			render()
		end,
	},
})

-- where the player sits, for the title row: at a grill table their Dine folder's table and seat, else OpenMenu's place
local function whereNow(): string?
	local dine = player:FindFirstChild(PLACE.DineFolder)
	local seat = if dine ~= nil then dine:GetAttribute(PLACE.SeatAttribute) else nil
	if dine ~= nil and seat ~= nil and table.find(JOIN_PLACES, S.place) ~= nil then
		return MenuLayout.where(PLACE, dine:GetAttribute(PLACE.TableAttribute), seat)
	end
	return S.where
end

-- the title: a held note, else the mode's words; where the player sits while ordering with no note; the SEND chip while
-- gift orders are on, lit while a gift is being picked
local function refreshTitle()
	local words: string? = S.note
	if words == nil then
		if S.mode == Mode.GiftItem then
			words = V.GiftTitleItem
		elseif S.mode == Mode.GiftTable then
			local item = if S.giftItem ~= nil then MenuData.find(items, S.giftItem) else nil
			words = string.format(V.GiftTitleTable, if item ~= nil then item.name else "")
		else
			words = V.Title
		end
	end
	HudText.text(shell.titleText, words :: string)
	shell.sendChip.button.Visible = S.giftsOn
	shell.sendChip.set(if S.mode == Mode.Order then Ring.Rest else Ring.Lit)
	local where = if S.mode == Mode.Order and S.note == nil then whereNow() else nil
	local titleW, whereW, right = L.title(S.giftsOn, where)
	shell.dineText.Visible = where ~= nil
	if where ~= nil then
		HudText.text(shell.dineText, where)
		shell.dineText.Size = UDim2.new(0, whereW, 1, 0)
		shell.dineText.Position = UDim2.new(1, -right, 0, 0)
	end
	shell.titleText.Size = UDim2.new(0, titleW, 1, 0)
end
-- the title follows the Dine folder (its seat after a SWITCH, gone when the place ends)
local function watchDine(d: Instance)
	if d.Name == PLACE.DineFolder then
		own(d.AttributeChanged:Connect(function()
			refreshTitle()
		end))
		refreshTitle()
	end
end
own(player.ChildAdded:Connect(watchDine))
own(player.ChildRemoved:Connect(function(d)
	if d.Name == PLACE.DineFolder then
		refreshTitle()
	end
end))
local existingDine = player:FindFirstChild(PLACE.DineFolder)
if existingDine ~= nil then
	task.defer(watchDine, existingDine)
end

-- a note in the title for NoteSeconds
local function holdNote(words: string)
	local token = MenuState.note(S, words)
	refreshTitle()
	task.delay(V.NoteSeconds, function()
		if MenuState.clearNote(S, token) then
			refreshTitle()
		end
	end)
end

-- the chosen category's rows, or the tables of a gift
local function showList()
	if S.mode == Mode.GiftTable then
		rows.showTargets(S.targets)
	else
		rows.showItems(MenuData.visible(items, S.category, S.place, attribute))
	end
	refreshRows()
end

-- the panel's size and the list's (MenuShell.place) for the category chips shown now
local function place()
	shell.place(shownChips)
end

-- Shows the category chips of the tabs that have something to list here for this player (MenuData.tabShown), in rows of
-- ChipColumns (a short last row stands to the left) or one scrolling row (MenuShell.place); the chosen category moves to
-- the first shown when its tab goes.
local function refreshTabs()
	local shownCount, first = 0, nil
	for _, name in categories do
		local shown = MenuData.tabShown(items, name, S.place, attribute)
		categoryChips[name].button.Visible = shown
		if shown then
			shownCount += 1
			if first == nil then
				first = name
			end
		end
	end
	if first ~= nil and not MenuData.tabShown(items, S.category, S.place, attribute) then
		S.category = first
	end
	for name, c in categoryChips do
		c.set(if name == S.category then Ring.Lit else Ring.Rest)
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
	local c = chrome.chip(shell.chipScroll, name, UDim2.new())
	c.button.LayoutOrder = i
	own(c.button.Activated:Connect(function()
		MenuState.chooseCategory(S, name)
		render()
	end))
	categoryChips[name] = c
end

-- YOUR ORDERS for the table the panel is open at (MenuOrders)
local function showOrders()
	local key = S.tableKey
	orders.show(if key ~= nil then S.ordersAt[key] else nil, key ~= nil and S.checkedAt[key] == true, S.lastState)
end

shell.gui.Parent = player:WaitForChild(NAMES.PlayerGui)

-- ---------------------------------------------------------------- the layout
own(shell.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place))
local function watchCamera()
	local camera = workspace.CurrentCamera
	if camera ~= nil then
		own(camera:GetPropertyChangedSignal("ViewportSize"):Connect(place))
	end
	place()
end
own(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera))
watchCamera()

-- ---------------------------------------------------------------- unlocks
-- a tab or an item shows only while its player attribute is true: the chips and the list are made again when one changes
do
	local watched: { [string]: boolean } = {}
	local function watch(name: string?)
		if name ~= nil and not watched[name] then
			watched[name] = true
			own(player:GetAttributeChangedSignal(name):Connect(function()
				if panel.Visible then
					render()
				end
			end))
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
		MenuState.close(S)
	end
end
-- the one edge panel open at a time (EdgeSlot.panel): another panel opening closes it
local edge = EdgeSlot.panel(player, EDGE_OPEN, PRESENCE, SELF, showPanel)

-- the seat the player sat on when the panel opened: leaving it closes the panel (brief 22 item 35)
local openSeat: BasePart? = nil
local function seatNow(): BasePart?
	local character = player.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass(NAMES.Humanoid) :: Humanoid? else nil
	return if humanoid ~= nil then humanoid.SeatPart else nil
end

local function open(key: string, tablePlace: any, where: any)
	basket.keepOpen(key)
	MenuState.openAt(
		S,
		key,
		if type(tablePlace) == "string" then tablePlace else V.DefaultPlace,
		if type(where) == "table" then MenuLayout.where(PLACE, where.name, where.seat) else nil
	)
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
remotes.onOpen(function(key: string?, tablePlace: any, where: any, from: string?)
	if key ~= nil and from ~= nil then
		basket.keepMove(from, key)
		if edge.isOpen() and S.tableKey == from then
			open(key, tablePlace, where)
		end
	elseif key == nil then
		basket.keepEnd()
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
	local humanoid = character:WaitForChild(NAMES.Humanoid) :: Humanoid
	own(humanoid:GetPropertyChangedSignal("SeatPart"):Connect(leftSeat))
	own(humanoid.Seated:Connect(leftSeat))
	own(humanoid.Died:Connect(function()
		if edge.isOpen() then
			edge.close()
		end
	end))
end
own(player.CharacterAdded:Connect(watchCharacter))
if player.Character ~= nil then
	task.spawn(watchCharacter, player.Character)
end

remotes.onOrders(function(key: string, entries: { any }, checked: boolean, openItems: any)
	MenuState.received(S, key, entries, checked, openItems)
	if key == S.tableKey then
		showOrders()
		refreshRows()
		refreshBar()
	end
end)

-- whether gift orders are on and the tables to send to; a gift being picked ends when they go off
remotes.onGifts(function(on: boolean, targets: { any })
	MenuState.gifts(S, on, targets)
	if panel.Visible then
		render()
	end
end)

-- a gift's result: GIFT SENT, or the reason's words (GiftWord<Reason>), else GIFT REFUSED
remotes.onGiftResult(function(sent: boolean, reason: string?)
	local words = if sent then V.GiftSent elseif reason ~= nil then V[GIFT_WORD_PREFIX .. reason] else nil
	holdNote(if words ~= nil then words else V.GiftRefused)
end)

-- ---------------------------------------------------------------- the bar and SEND
own(shell.orderChip.button.Activated:Connect(function()
	local key = S.tableKey
	if key ~= nil and not basket.isEmpty() and basket.held(MenuState.openHere(S)) == nil then
		remotes.order(key, basket.take())
		refreshRows()
		refreshBar()
	end
end))

-- CHECK: sent to the server, lit for FlashSeconds, then Disabled once the server says it was asked for
own(shell.checkChip.button.Activated:Connect(function()
	local key = S.tableKey
	if key == nil or S.checkedAt[key] then
		return
	end
	remotes.check(key)
	shell.checkChip.set(Ring.Lit)
	task.delay(V.FlashSeconds, refreshBar)
end))

-- JOIN: builder1's JOIN MY TABLE (brief 29), through its module's openJoin
own(shell.joinChip.button.Activated:Connect(function()
	local m = folder:FindFirstChild(V.JoinModule)
	if m ~= nil and m:IsA("ModuleScript") then
		(require(m) :: JoinModuleT).openJoin()
	end
end))

-- SEND: starts picking a gift's item; lit, it cancels
own(shell.sendChip.button.Activated:Connect(function()
	MenuState.toggleSend(S)
	render()
end))
