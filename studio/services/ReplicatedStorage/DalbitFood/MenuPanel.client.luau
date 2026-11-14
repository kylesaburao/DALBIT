--!strict
-- The MENU panel (phase 6b1, decisions 3, 38, 41 and 67; README section 15 "House UI kit"): where a diner at a table picks
-- what to order, on each client, in the lift HUD's language. This script wires the panel's parts together and holds its
-- lifetime; each part's header is its contract:
--   MenuShell    the GUI: the glass plate, the head (title row, the tab track's box), the item list's box, the ORDER bar
--                and YOUR ORDERS' box, and the panel's size and place on the screen;
--   MenuRows     the item list's ordering cards (MenuCard: each item's model, name, English line and stepper), a gift's
--                table rows and the sent gift's row;
--   MenuTabs     the category tab track with its ghost tabs (pure); MenuSend   the title row and send mode (pure);
--   MenuParts    the drawing seam for the shared HUD components (b3's HudTracks, HudInputs, HudChips, HudIcons);
--   MenuOrders   YOUR ORDERS' lines;
--   MenuBasket   the unsent basket and its limits (pure);
--   MenuState    which table the panel is open at, its mode and what the server last sent (pure);
--   MenuRemotes  the nine remotes, with the server's messages checked for their shape;
--   MenuChrome   the building blocks (frames, labels, chips);
--   MenuCard, MenuCardFood   the ordering card (the shared card, with the MOON panel's SHOP) and an item's model for it;
--   MenuLayout   every box's arithmetic (pure); MenuData   the menu's data and rules (pure).
-- It opens when the server sends OpenMenu with a table's key and place (the tablet's prompt at the table; ServerScriptService.
-- DalbitFood.Menu, with where the player sits for a tablet place) and closes when the player leaves the seat they opened
-- it on (a jump, standing, an unseat, another seat, death or a new character), when the server sends it nil (the meal
-- is over: the unsent basket, otherwise kept for that table until the panel opens there again, goes; MenuData.keepOpen,
-- keepEnd), when another edge panel opens (it is one of the edge panels of which one is open at a time: EdgeSlot.panel, by
-- Kit.Display.EdgeOpenAttribute, under its own name, Kit.Food.Menu's EdgeSelf), and when the server sends the key it is
-- open at again (the prompt pressed twice: no edge panel has a close button). It has no disc. While it shows it publishes
-- its plate's box (ReplicatedStorage.DalbitPlayer.EdgeBox), so the tools' hotbar keeps clear of it, and holds the free
-- mouse (ReplicatedStorage.DalbitPlayer.HudModal.shared, under its EdgeSelf), so first person can click it.
-- What it shows:
--   the title row (MenuSend.title): MENU, and SEND as a row action at its right while gift orders are on (the server's
--   Gifts); right-aligned on the same row, left of SEND when it shows, in the Secondary role, where the player sits (brief
--   22 item 28, brief 23 answer 11: one ordering menu at every order point): at a grill table their Dine folder's table and
--   seat (Kit.Food.Place, TABLE 12 | SEAT 3, or SEAT 3 at a table with no number), else the place OpenMenu names (its
--   `where`: GLASS BAR | SEAT 3, or the name alone); not while a gift is being picked or a note holds the title;
--   the category tab track (MenuTabs.track, Kit.Food.Menu's Categories, the chosen one selected): the tabs with something
--   to list for this table's place and this player (MenuData.tabShown); a gated tab (AFTER DARK, MenuData.tabs) is off
--   the track until its player attribute holds (the local player's GetAttributeChangedSignal draws it again);
--   the chosen category's items (MenuData.visible), each a MenuRows ordering card;
--   the ORDER bar (OrderBar, shell.bar): YOU and TABLE over their rails, ORDER across (it sends the basket and empties
--   it, MenuBasket.send; the server's answer on Order puts a refused order back into the basket, MenuBasket.answered;
--   Disabled while empty or while the open-items caps hold the order, MenuData.held, saying why), then CHECK (lit for
--   FlashSeconds after a press; Disabled once the check was asked for) and JOIN (brief 29: shown at a grill table,
--   Kit.Food.Menu's JoinPlaces, while builder1's JoinModule is there; a press calls its openJoin());
--   A free refill is an item in the PLATES list;
--   YOUR ORDERS (MenuOrders).
-- SEND (a gift order, 6c-design 28; brief 36 panel 11): SEND turns the list into a pick of one item (each card a PICK row
-- action in place of its stepper), then of one of the tables the server lists (a TABLE row with its seated count and a
-- SEND row action); while picking, the title's action is the grey CANCEL. The server's GiftResult holds the title for
-- NoteSeconds: GIFT SENT with the check glyph and the sent gift's row (SENT), or a refusal's strip with CANCEL, which
-- clears it at once (MenuSend). The gift goes over Gift as the table's key and the item's key; the server holds it to the
-- same rules as an order.
-- The list goes to its top when the panel opens, on a tab change and when what it lists changes (MenuState.listTop); a
-- Gifts update draws again only what it changed (MenuState.gifts' Redraw: the title, or the gift's table list while it
-- shows), so the item cards, their hover and a stepper press under way are left alone.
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
	EdgeBox = "EdgeBox",
	HudModal = "HudModal",
	HudText = "HudText",
	HudViewport = "HudViewport",
	SettingsRules = "SettingsRules",
	MenuData = "MenuData",
	MenuLayout = "MenuLayout",
	MenuBasket = "MenuBasket",
	MenuState = "MenuState",
	MenuChrome = "MenuChrome",
	MenuRows = "MenuRows",
	MenuCard = "MenuCard",
	MenuCardFood = "MenuCardFood",
	MenuOrders = "MenuOrders",
	MenuRemotes = "MenuRemotes",
	MenuShell = "MenuShell",
	MenuCardLayout = "MenuCardLayout",
	MenuCardText = "MenuCardText",
	MenuParts = "MenuParts",
	MenuSend = "MenuSend",
	MenuTabs = "MenuTabs",
	Tableside = "DalbitTableside",
	TablesideNames = "TablesideNames",
})
local GIFT_WORD_PREFIX = "GiftWord" -- Kit.Food.Menu's GiftWord<Reason>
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
local MenuRows = module(NAMES.MenuRows)
local MenuCard = module(NAMES.MenuCard)
local MenuCardFood = module(NAMES.MenuCardFood)
local MenuOrders = module(NAMES.MenuOrders)
local MenuRemotes = module(NAMES.MenuRemotes)
local MenuShell = module(NAMES.MenuShell)
local MenuSend = module(NAMES.MenuSend)
local MenuCardLayout = module(NAMES.MenuCardLayout)
local MenuCardText = module(NAMES.MenuCardText)
local MenuTabs = module(NAMES.MenuTabs)
type TablesideNamesT = typeof(require(game.ReplicatedStorage.DalbitTableside.TablesideNames))
local TablesideNames =
	require(ReplicatedStorage:WaitForChild(NAMES.Tableside):WaitForChild(NAMES.TablesideNames)) :: TablesideNamesT
type EdgeSlotT = typeof(require(game.ReplicatedStorage.DalbitPlayer.EdgeSlot))
type EdgeBoxT = typeof(require(game.ReplicatedStorage.DalbitPlayer.EdgeBox))
type HudModalT = typeof(require(game.ReplicatedStorage.DalbitPlayer.HudModal))
type HudTextT = typeof(require(game.ReplicatedStorage.DalbitPlayer.HudText))
type HudViewportT = typeof(require(game.ReplicatedStorage.DalbitPlayer.HudViewport))
type SettingsRulesT = typeof(require(game.ReplicatedStorage.DalbitPlayer.SettingsRules))
type KitT = typeof(require(game.ReplicatedStorage.DalbitShared.Kit))
type MenuPartsT = typeof(require(game.ReplicatedStorage.DalbitFood.MenuParts))
-- the JOIN module's one call this panel makes (Kit.Food.Menu.JoinModule, placed beside it at run time)
type JoinModuleT = { openJoin: () -> () }
local EdgeSlot = require(playerFolder:WaitForChild(NAMES.EdgeSlot)) :: EdgeSlotT
local EdgeBox = require(playerFolder:WaitForChild(NAMES.EdgeBox)) :: EdgeBoxT
local HudModal = require(playerFolder:WaitForChild(NAMES.HudModal)) :: HudModalT
local HudText = require(playerFolder:WaitForChild(NAMES.HudText)) :: HudTextT
local HudViewport = require(playerFolder:WaitForChild(NAMES.HudViewport)) :: HudViewportT
local SettingsRules = require(playerFolder:WaitForChild(NAMES.SettingsRules)) :: SettingsRulesT
local Kit = require(ReplicatedStorage:WaitForChild(NAMES.Shared):WaitForChild(NAMES.Kit)) :: KitT
local MenuParts = require(folder:WaitForChild(NAMES.MenuParts)) :: MenuPartsT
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

local Ring = MenuChrome.Ring
local Size = MenuChrome.Size
local items: { any } = HttpService:JSONDecode(V[V.ItemsAttribute])
local categories: { string } = MenuData.categories(V)
local EDGE_OPEN: string, PRESENCE: string, SELF: string = look("EdgeOpenAttribute"), look("EdgePresence"), V.EdgeSelf
local JOIN_PLACES = string.split(V.JoinPlaces, LIST_SEPARATOR)
local GRILL_PLACES = string.split(V.GrillPlaces, LIST_SEPARATOR)
local chipCols: number = V.ChipColumns
-- the Kit.Display sizes the panel reads (b5's names)
local LOOK = table.freeze({ RowActionWidth = "RowActionWidth", IconRegular = "IconRegular" })
local ACTION_W: number, ICON_W: number = look(LOOK.RowActionWidth), look(LOOK.IconRegular)

-- ---------------------------------------------------------------- the parts
local remotes = MenuRemotes.new(folder:WaitForChild(NAMES.Remotes), V, connections)
local chrome = MenuChrome.new({ HudText = HudText, V = V, look = look, connections = connections })
local parts = MenuParts.new() -- the shared HUD components
-- a MENU card's height (one card row of the list: its height does not depend on its width)
local cardH: number = MenuCardLayout.box(0, V.ChipHeight, Kit.Food.Menu.Card, V, MenuCardText.block(V)).height
local L = MenuLayout.new(V, HudText.width, parts.tabsHeight, cardH) -- the panel's boxes (MenuLayout)
local shell = MenuShell.new({
	chrome = chrome,
	parts = parts,
	checkW = ICON_W,
	HudText = HudText,
	V = V,
	L = L,
	look = look,
	SettingsRules = SettingsRules,
})
local orders =
	MenuOrders.new({ chrome = chrome, HudText = HudText, V = V, L = L, items = items, list = shell.orderList })
local S = MenuState.new(V.DefaultPlace, categories[1])
local basket = MenuBasket.new(V) -- the unsent basket, kept for the sitting at its table
local panel = shell.panel

local grillAt: { [string]: string } = {} -- table key -> its REQUEST GRILL chip's state (the server's GrillState)
local function grillHere(): boolean
	return table.find(GRILL_PLACES, S.place) ~= nil
end
local shownTabs = chipCols -- the tabs on the track now (refreshTabs)
local render: () -> () -- the whole panel made again for the state (below)

-- the counters (the open items with the basket over their caps, each lit at its cap), and ORDER: the basket's count, or
-- why the caps hold it
local function refreshBar()
	local n = basket.total()
	local open = MenuState.openHere(S)
	local held = basket.held(open)
	shell.orderChip.set(if n > 0 and held == nil then Ring.Lit else Ring.Disabled)
	shell.checkChip.set(if S.tableKey ~= nil and S.checkedAt[S.tableKey] then Ring.Disabled else Ring.Rest)
	-- JOIN at a grill table while builder1's module is there
	local join = table.find(JOIN_PLACES, S.place) ~= nil and folder:FindFirstChild(V.JoinModule) ~= nil
	shell.joinChip.button.Visible = join
	-- REQUEST GRILL at a table of GrillPlaces: its words and ring follow the server's state for the table
	local chip = if S.tableKey ~= nil then grillAt[S.tableKey] else nil
	if chip == TablesideNames.Chip.Asked then
		shell.grillChip.text(V.GrillAskedText)
		shell.grillChip.set(Ring.Lit)
	elseif chip == TablesideNames.Chip.OrderFirst then
		shell.grillChip.text(V.GrillOrderFirstText)
		shell.grillChip.set(Ring.Disabled)
	else
		shell.grillChip.text(V.GrillText)
		shell.grillChip.set(Ring.Rest)
	end
	shell.bar.refresh(open, n, held) -- the counters' words and rails and ORDER's words (OrderBar)
end

-- the item list's rows (MenuRows): a - or + changes the basket, PICK and a table's SEND carry a gift on
local rows: any -- made below, once the actions it calls are
local function refreshRows()
	rows.refresh(basket.count, S.mode)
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
	parts = parts,
	HudText = HudText,
	V = V,
	L = L,
	list = shell.list,
	actionW = ACTION_W,
	iconSize = ICON_W,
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
			local item = MenuState.sendGift(S, target)
			if item ~= nil then
				remotes.gift(target.key, item)
			end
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

-- the title row (MenuSend.title): its words, the check glyph on GIFT SENT, SEND or CANCEL, and where the player sits
local function refreshTitle()
	local picked = if S.giftItem ~= nil then MenuData.find(items, S.giftItem) else nil
	local t = MenuSend.title(S, if picked ~= nil then picked.name else nil, V)
	HudText.text(shell.titleText, t.words)
	shell.check.Visible = t.check
	shell.sendAction.root.Visible = t.actionShown and t.action == MenuSend.Action.Send
	shell.cancelAction.root.Visible = t.actionShown and t.action == MenuSend.Action.Cancel
	local where = if t.where then whereNow() else nil
	local b = MenuSend.titleBox(
		L.innerW,
		ACTION_W,
		V.RowGap,
		V.SectionGap,
		V.Unit,
		t,
		if where ~= nil then HudText.width(where, Size.Label) else 0,
		ICON_W
	)
	shell.dineText.Visible = where ~= nil
	if where ~= nil then
		HudText.text(shell.dineText, where)
		shell.dineText.Size = UDim2.new(0, b.whereW, 1, 0)
		shell.dineText.AnchorPoint = Vector2.zero
		shell.dineText.Position = UDim2.fromOffset(b.whereX, 0)
	end
	shell.titleText.Position = UDim2.fromOffset(b.titleX, 0)
	shell.titleText.Size = UDim2.new(0, b.titleW, 1, 0)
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

-- a gift's result holds the title for NoteSeconds (a refusal's CANCEL clears it sooner); the panel is made again when
-- it goes, since GIFT SENT shows the sent gift's row
local function holdResult(sent: boolean, words: string)
	local token = MenuState.giftResult(S, sent, words)
	render()
	task.delay(V.NoteSeconds, function()
		if MenuState.clearNote(S, token) and panel.Visible then
			render()
		end
	end)
end

-- the list (MenuSend.list): the chosen category's cards, a gift's tables, or the sent gift's row
local function showList()
	local content = MenuSend.list(S)
	local sent = S.sent
	local sentItem = if sent ~= nil then MenuData.find(items, sent.item) else nil
	if content == MenuSend.List.Sent and sent ~= nil and sentItem ~= nil then
		MenuState.listTop(S, content, nil)
		rows.showSent(sentItem, sent)
	elseif content == MenuSend.List.Targets then
		rows.showTargets(S.targets, MenuState.listTop(S, content, nil))
	else
		local top = MenuState.listTop(S, MenuSend.List.Items, S.category)
		rows.showItems(MenuData.visible(items, S.category, S.place, attribute), top)
	end
	refreshRows()
end

-- the panel's size and the list's (MenuShell.place) for the tabs on the track now
local ordersOpen = false -- YOUR ORDERS opened by a tap on its heading while the fit folds it (answer 24)
local EDGE_COVER: string, PHONE_SHORT: number = look("EdgeCoverAttribute"), look("PhoneShortSide")
local function place()
	shell.place(shownTabs, ordersOpen, grillHere())
	-- on a phone the open panel takes the rail's room: its cover leaves its own disc alone in the edge column
	-- (EdgeSlot.cover; the house rule of every open edge panel)
	local screen = HudViewport.area(shell.gui)
	EdgeSlot.cover(player, EDGE_COVER, SELF, panel.Visible and EdgeSlot.phone(screen.X, screen.Y, PHONE_SHORT))
end

-- The tab track (MenuTabs.track): the tabs with something to list here for this player, a gated one only once its
-- attribute holds (MenuShell.showTabs draws it).
local function refreshTabs()
	local track = MenuTabs.track(items, categories, S.place, attribute, S.category)
	S.category = track.chosen
	shownTabs = #track.labels
	place()
	shell.showTabs(track, function(chosen: string)
		MenuState.chooseCategory(S, chosen)
		render()
	end)
end

function render()
	refreshTabs()
	refreshTitle()
	showList()
	refreshBar()
end

-- YOUR ORDERS for the table the panel is open at (MenuOrders)
local function showOrders()
	local key = S.tableKey
	orders.show(if key ~= nil then S.ordersAt[key] else nil, key ~= nil and S.checkedAt[key] == true, S.lastState)
end

shell.gui.Parent = player:WaitForChild(NAMES.PlayerGui)

-- ---------------------------------------------------------------- the layout
-- a new screen size: the panel placed again, and the track drawn again if it changes between its grid and one row
local function relayout()
	if panel.Visible then
		refreshTabs()
	else
		place()
	end
end
own(shell.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout))
local function watchCamera()
	local camera = workspace.CurrentCamera
	if camera ~= nil then
		own(camera:GetPropertyChangedSignal("ViewportSize"):Connect(relayout))
	end
	place()
end
own(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera))
for _, connection in HudViewport.watch(relayout) do
	own(connection)
end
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
	HudModal.shared().hold(SELF, on)
	if on then
		render()
		showOrders()
	else
		MenuState.close(S)
		ordersOpen = false
		place() -- clears the panel's cover
	end
end
-- the one edge panel open at a time (EdgeSlot.panel): another panel opening closes it
local edge = EdgeSlot.panel(player, EDGE_OPEN, PRESENCE, SELF, showPanel)
-- its box while it shows, for the HUD that keeps clear of it (EdgeBox: the tools' hotbar)
for _, connection in EdgeBox.publish(player, panel, EdgeBox.name(Kit.Display.EdgeBoxAttribute, SELF)) do
	own(connection)
end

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

-- whether gift orders are on and the tables to send to; a gift being picked ends when they go off. Only what changed is
-- drawn again (MenuState.Redraw): the item cards stay as they are
local Redraw = MenuState.Redraw
remotes.onGifts(function(on: boolean, targets: { any })
	local redraw = MenuState.gifts(S, on, targets)
	if not panel.Visible or redraw == Redraw.None then
		return
	elseif redraw == Redraw.Title then
		refreshTitle()
	elseif redraw == Redraw.Targets then
		rows.showTargets(S.targets, false)
	elseif redraw == Redraw.Rows then
		refreshTitle()
		refreshRows()
	else
		render()
	end
end)

-- the server's answer to an order: a refused one comes back into the basket while it is kept at that table
remotes.onOrderResult(function(seq: number, taken: boolean)
	local back, lost = basket.answered(seq, taken, MenuState.openHere(S))
	if lost > 0 then
		warn(
			"MenuPanel: "
				.. lost
				.. " items of a refused order are lost: they did not fit back in the basket, or it is kept at another table"
		)
	end
	if back then
		refreshRows()
		refreshBar()
	end
end)

-- a gift's result: GIFT SENT, or the reason's words (GiftWord<Reason>), else GIFT REFUSED
remotes.onGiftResult(function(sent: boolean, reason: string?)
	local words = if sent then V.GiftSent elseif reason ~= nil then V[GIFT_WORD_PREFIX .. reason] else nil
	holdResult(sent, if words ~= nil then words else V.GiftRefused)
end)

remotes.onGrillState(function(key: string, chip: string)
	grillAt[key] = chip
	if key == S.tableKey then
		refreshBar()
	end
end)

-- ---------------------------------------------------------------- the bar and SEND
own(shell.orderChip.button.Activated:Connect(function()
	local key = S.tableKey
	if key ~= nil and not basket.isEmpty() and basket.held(MenuState.openHere(S)) == nil then
		local seq, sent = basket.send(key)
		remotes.order(key, sent, seq)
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

-- REQUEST GRILL: sent to the server, which answers with the chip's state (a second press cancels)
own(shell.grillChip.button.Activated:Connect(function()
	local key = S.tableKey
	if key ~= nil and grillHere() then
		remotes.grill(key)
	end
end))

-- YOUR ORDERS' heading: a tap opens it while the fit has folded it to its heading, and folds it again
own(shell.ordersTap.Activated:Connect(function()
	ordersOpen = not ordersOpen
	place()
end))

-- JOIN: builder1's JOIN MY TABLE (brief 29), through its module's openJoin
own(shell.joinChip.button.Activated:Connect(function()
	local m = folder:FindFirstChild(V.JoinModule)
	if m ~= nil and m:IsA("ModuleScript") then
		(require(m) :: JoinModuleT).openJoin()
	end
end))

-- SEND: starts picking a gift's item (and ends a GIFT SENT note)
own(shell.sendAction.root.Activated:Connect(function()
	MenuState.toggleSend(S)
	render()
end))
-- CANCEL: clears a refusal's strip at once, or leaves send mode
own(shell.cancelAction.root.Activated:Connect(function()
	if S.note ~= nil then
		MenuState.clearNote(S, S.noteToken)
	else
		MenuState.toggleSend(S)
	end
	render()
end))
