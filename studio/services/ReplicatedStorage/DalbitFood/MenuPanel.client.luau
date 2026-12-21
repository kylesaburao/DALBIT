--!strict
-- One session per opening. Server messages update MenuState even while closed.
-- MenuNavigation owns the basket, service pages and request identity. DiningWindow
-- owns the edge claim and cleanup. A second prompt or leaving the seat dismisses it.
local Players = game:GetService("Players")
local Http = game:GetService("HttpService")
if not game:IsLoaded() then
	game.Loaded:Wait()
end
local Fusion = require("../Packages/Fusion")
local Icons = require("../DalbitPlayer/HudIcons").Name
local Kit = require("../DalbitShared/Kit")
local Tableside = require("../DalbitTableside/TablesideNames")
local Scope = require("./Scope")
local Menu = require("./MenuData")
local Layout = require("./MenuLayout")
local Basket = require("./MenuBasket")
local State = require("./MenuState")
local Nav = require("./MenuNavigation")
local View = require("./MenuView")
local Page = require("./DiningPage")
local Window = require("./DiningWindow")
local Remotes = require("./MenuRemotes")
local Receipt = require("./MenuReceipt")
local Summary = require("./MealSummaryRules")
local Meal = require("./MealPages")
local N = table.freeze({
	Gui = "DalbitMenu",
	PlayerGui = "PlayerGui",
	Humanoid = "Humanoid",
	Seat = "SeatPart",
	GiftWord = "GiftWord",
})
local player = Players.LocalPlayer
local folder = script.Parent
local config = folder:WaitForChild(Kit.Food.Menu.ConfigName)
local V: any = setmetatable({}, {
	__index = function(_, key: string)
		return config:GetAttribute(key)
	end,
})
local place = Kit.Food.Place
local joinPlaces = string.split(V.JoinPlaces, ",")
local grillPlaces = string.split(V.GrillPlaces, ",")
local items: { Menu.Item } = Http:JSONDecode(V[V.ItemsAttribute])
local categories = Menu.categories(V)
local menu = State.new(V.DefaultPlace, categories[1])
local basket = Basket.new(V)
local nav = Nav.new(menu, basket, items, categories, function(name)
	return player:GetAttribute(name)
end)
local scope = Fusion.scoped(Fusion)
local connections: { RBXScriptConnection } = {}
table.insert(scope, connections)
local characterScope = Scope.new()
local dineScope = Scope.new()
table.insert(scope, function()
	characterScope:clean()
	dineScope:clean()
end)
local remote = Remotes.new(folder:WaitForChild(V.RemotesName), V, connections)
local gui = scope:New("ScreenGui")({
	Name = N.Gui,
	ResetOnSpawn = false,
	ScreenInsets = Enum.ScreenInsets.None,
	DisplayOrder = V.DisplayOrder,
	Parent = player:WaitForChild(N.PlayerGui),
}) :: ScreenGui
local openSeat: BasePart? = nil
local grillAt: { [string]: string } = {}
local picking = false
local checking = false
local confirming = false
local lost = 0
local generation = 0
local reading, fullReceipt = false, false
local receipt: Summary.Summary? = nil
local receiptScope = Scope.new()
local function clearReceipt()
	reading, fullReceipt, receipt = false, false, nil
	receiptScope:clean()
end
table.insert(scope, clearReceipt)
local window = Window.new(scope, gui, player, V.EdgeSelf, function()
	clearReceipt()
	generation += 1
	openSeat = nil
	picking = false
	Nav.close(nav)
end)
local function whereNow(): string?
	local dine = player:FindFirstChild(place.DineFolder)
	local seat = if dine ~= nil then dine:GetAttribute(place.SeatAttribute) else nil
	if dine ~= nil and seat ~= nil and table.find(joinPlaces, menu.place) ~= nil then
		return Layout.where(place, dine:GetAttribute(place.TableAttribute), seat)
	end
	return menu.where
end
local render: () -> ()
local function showReceipt(live: () -> boolean)
	local words = Kit.Food.Eat.Summary.Words
	local function back()
		if live() then
			clearReceipt()
			render()
		end
	end
	local function details()
		if live() then
			fullReceipt = true
			render()
		end
	end
	local summary = receipt
	if fullReceipt and summary ~= nil then
		window.show(Meal.receipt(words.Title, summary, words, back))
	else
		window.show(
			Meal.thanks(V.CheckThanks, V.CheckTotal, words.Title, back, if summary ~= nil then details else nil)
		)
	end
end
local function dispatch(session: number, event: Nav.Event)
	local effect = Nav.step(nav, session, event)
	if event.kind == Nav.Kind.Scroll then
		return
	end
	if effect ~= nil then
		if effect.kind == Nav.Kind.Order then
			remote.order(effect.tableKey, effect.items, effect.seq)
		elseif effect.kind == Nav.Kind.Gift then
			remote.gift(effect.tableKey, effect.item)
		else
			window.close()
			return
		end
	end
	render()
end
local function grill(key: string, live: () -> boolean): Page.Action?
	if table.find(grillPlaces, menu.place) == nil then
		return nil
	end
	local asked = grillAt[key] == Tableside.Chip.Asked
	local blocked = grillAt[key] == Tableside.Chip.OrderFirst
	return {
		text = if asked then V.GrillAskedText elseif blocked then V.GrillOrderFirstText else V.GrillText,
		lit = asked,
		disabled = blocked,
		run = function()
			if live() and not blocked then
				remote.grill(key)
			end
		end,
	}
end
local function checkPage(key: string, live: () -> boolean): Page.Page
	local function back()
		if live() then
			confirming = false
			render()
		end
	end
	local function request()
		if not live() or checking or menu.checkedAt[key] then
			return
		end
		checking = true
		local session = nav.session
		remote.check(key)
		render()
		-- There is no refusal acknowledgement for CHECK. Release its local flash
		-- after the configured hold. Only Orders can mark it as received.
		task.delay(V.FlashSeconds, function()
			if nav.session == session and checking and menu.tableKey == key then
				checking = false
				render()
			end
		end)
	end
	return View.check(V, whereNow() or V.Title, back, request, checking)
end
function render()
	local key = menu.tableKey
	if key == nil or picking then
		return
	end
	generation += 1
	local mine = generation
	local function live(): boolean
		return mine == generation and menu.tableKey == key
	end
	if reading then
		showReceipt(live)
		return
	end
	if confirming then
		window.show(checkPage(key, live))
		return
	end
	local join = folder:FindFirstChild(V.JoinModule)
	local function invite()
		if not live() or join == nil or not join:IsA("ModuleScript") then
			return
		end
		type Party = typeof(require("./PartyClient"))
		local party = require(join) :: Party
		if not live() then
			return
		end
		picking = true
		local function active(): boolean
			return live() and picking
		end
		local function back()
			if active() then
				picking = false
				render()
			end
		end
		party.openJoin({
			location = whereNow() or V.Title,
			live = active,
			back = back,
			show = function(picker)
				if active() then
					picker.back = picker.back or back
					window.show(picker)
				end
			end,
		})
	end
	local page = View.page(nav, V, {
		dispatch = function(session, event)
			if live() then
				dispatch(session, event)
			end
		end,
		check = function()
			if live() and not menu.checkedAt[key] then
				confirming = true
				render()
			end
		end,
		checking = checking,
		where = whereNow(),
		sendIcon = Icons.gift,
		joinIcon = Icons.user,
		lost = lost,
		grill = grill(key, live),
		join = if table.find(joinPlaces, menu.place) ~= nil and join ~= nil then invite else nil,
	})
	if page ~= nil then
		window.show(page)
	end
end
local function seatNow(): BasePart?
	local character = player.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass(N.Humanoid) else nil
	return if humanoid ~= nil then humanoid.SeatPart else nil
end
local function open(key: string, tablePlace: any, where: any)
	clearReceipt()
	basket.keepOpen(key)
	State.openAt(
		menu,
		key,
		if type(tablePlace) == "string" then tablePlace else V.DefaultPlace,
		if type(where) == "table" then Layout.where(place, where.name, where.seat) else nil
	)
	openSeat = seatNow()
	picking, checking, confirming, lost = false, false, false, 0
	Nav.open(nav)
	render()
end
remote.onOpen(function(key, tablePlace, where, from)
	if key ~= nil and from ~= nil then
		basket.keepMove(from, key)
		if window.isOpen() and menu.tableKey == from then
			open(key, tablePlace, where)
		end
	elseif key == nil then
		basket.keepEnd()
		window.close()
	elseif window.isOpen() and menu.tableKey == key then
		window.close()
	else
		open(key, tablePlace, where)
	end
end)
remote.onOrders(function(key, entries, checked, counts)
	State.received(menu, key, entries, checked, counts)
	if key ~= menu.tableKey then
		return
	end
	if not checked then
		clearReceipt()
	elseif confirming or checking then
		confirming, checking, reading = false, false, true
		local session = nav.session
		receiptScope:add(Receipt.watch(key, function(summary)
			if reading and nav.session == session and menu.tableKey == key then
				receipt = summary
				render()
			end
		end))
	end
	render()
end)
remote.onGifts(function(on, targets)
	if State.gifts(menu, on, targets) ~= State.Redraw.None then
		render()
	end
end)
remote.onOrderResult(function(seq, taken)
	local here = nav.order ~= nil and nav.order.seq == seq
	local missing = Nav.orderResult(nav, seq, taken)
	if missing > 0 then
		warn("MenuPanel: " .. missing .. " refused items no longer fit at the current table")
	end
	if here then
		lost = missing
	end
	if here or not taken then
		render()
	end
end)
remote.onGiftResult(function(sent, reason)
	local words = if sent then V.GiftSent elseif reason ~= nil then V[N.GiftWord .. reason] else nil
	local token = Nav.giftResult(nav, sent, words or V.GiftRefused)
	render()
	if token ~= nil then
		task.delay(V.NoteSeconds, function()
			if State.clearNote(menu, token) then
				render()
			end
		end)
	end
end)
remote.onGrillState(function(key, chip)
	grillAt[key] = chip
	if menu.tableKey == key and nav.page == Nav.Page.Orders then
		render()
	end
end)
local watched: { [string]: boolean } = {}
local function watch(name: string?)
	if name ~= nil and not watched[name] then
		watched[name] = true
		table.insert(scope, player:GetAttributeChangedSignal(name):Connect(render))
	end
end
for _, item in items do
	watch(item.unlock)
end
for _, tab in Menu.tabs do
	watch(tab.unlock)
end
local function dineChanged(dine: Instance)
	if dine.Name ~= place.DineFolder then
		return
	end
	dineScope:clean()
	if dine.Parent == player then
		for _, attr in { place.TableAttribute, place.SeatAttribute } do
			dineScope:add(dine:GetAttributeChangedSignal(attr):Connect(render))
		end
	end
	render()
end
table.insert(scope, player.ChildAdded:Connect(dineChanged))
table.insert(scope, player.ChildRemoved:Connect(dineChanged))
local dine = player:FindFirstChild(place.DineFolder)
if dine ~= nil then
	dineChanged(dine)
end
local function leave()
	characterScope:clean()
	window.close()
end
local function watchCharacter(character: Model)
	leave()
	local humanoid = character:WaitForChild(N.Humanoid) :: Humanoid
	if player.Character ~= character then
		return
	end
	local function moved()
		if openSeat ~= nil and humanoid.SeatPart ~= openSeat then
			window.close()
		end
	end
	characterScope:add(humanoid:GetPropertyChangedSignal(N.Seat):Connect(moved))
	characterScope:add(humanoid.Seated:Connect(moved))
	characterScope:add(humanoid.Died:Connect(window.close))
end
table.insert(scope, player.CharacterRemoving:Connect(leave))
table.insert(scope, player.CharacterAdded:Connect(watchCharacter))
table.insert(
	scope,
	script.Destroying:Connect(function()
		Fusion.doCleanup(scope)
	end)
)
if player.Character ~= nil then
	watchCharacter(player.Character)
end
