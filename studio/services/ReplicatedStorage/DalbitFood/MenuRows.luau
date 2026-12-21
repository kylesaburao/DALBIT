--!strict
-- The MENU panel's item list (README section 15 "House UI kit"; brief 36 panels 09 and 11, answers 11 and 17;
-- ReplicatedStorage.DalbitFood.MenuPanel wires it): what its scrolling list shows, made again whenever the panel renders.
-- Every shared component goes through deps.parts (MenuParts: the stepper, the row actions, the icons).
--   the items as ordering cards (brief 31 6b3-F; deps.cards, a MenuCard set scrolling in the list), Kit.Food.Menu.Card's
--     Columns a row in one grid: each the item's real model (deps.model: MenuCardFood's builder, the table's own recipe;
--     its glyph's icon for an item with none) with its tag on the picture's top right corner, its name on one row across
--     the card (at the Chip size, or shrunk to fit down to NameMinTextSize, at NameMinTextSize on a card with a tag:
--     MenuCardText.name), and its English line on
--     one row under it; then the
--     stepper, its count in the basket over its item limit, centred in the footer; a tap on the picture adds one; the card's
--     ring is Lit while the basket holds the item; while a gift's item is being picked a PICK row action stands in the
--     stepper's place and a tap on the picture picks it too;
--   a table's row in a gift's list (RowHeight tall): the table icon, its name over how many sit there (SeatedFormat), and
--     SEND as a row action at the right (MenuSend.targetRow);
--   the sent gift's row (MenuSend.sentRow): the item's glyph's icon, its name over TO <TABLE>, and SENT as plain status text
--     where a row's action stands.
-- A list with nothing to show says so in one Secondary line (Kit.Food.Menu's NoItems, GiftNoTables). Every connection
-- the list makes, and its cards', end when the list is made again (cards.clear, and its rows' instances destroyed).
--
--   MenuRows.new(deps) -> Rows       deps: chrome (MenuChrome), parts (MenuParts), HudText, V
--                                    (Kit.Food.Menu), L (MenuLayout's boxes), list (the panel's item ScrollingFrame),
--                                    actions, cards (MenuCard.new's over the list), model (MenuCardFood.new's), columns
--                                    (Kit.Food.Menu.Card.Columns), actionW (Kit.Display.RowActionWidth), iconSize (the
--                                    rows' icon size, Kit.Display's)
--   Actions: change(key, by)         the stepper, or a tap on the picture: one less or one more of the item
--            pickGift(key)           a PICK row action: the gift's item
--            sendGift(target)        a gift table's SEND
--   RowView: refresh(count, mode)    an item's card shown for its count in the basket and the list's mode (MenuState.Mode)
--   rows.showItems(items, top)       the list as these items' cards (MenuData.visible's); scrolled to its top when `top`
--                                    (MenuState.listTop), else where the player left it
--   rows.showTargets(targets, top)   the list as a gift's tables, at its top when `top`
--   rows.showSent(item, gift)        the list as the sent gift's row, at its top
--   rows.refresh(count, mode)        every item card shown again: count(key) per item
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuRows. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuRows.luau in the project folder.
local MenuCardLayout = require("./MenuCardLayout")
local MenuCardText = require("./MenuCardText")
local MenuChrome = require("./MenuChrome")
local MenuData = require("./MenuData")
local MenuLayout = require("./MenuLayout")
local MenuParts = require("./MenuParts")
local MenuSend = require("./MenuSend")
local MenuState = require("./MenuState")

local MenuRows = {}

local Ring, Role, Size = MenuChrome.Ring, MenuChrome.Role, MenuChrome.Size
local Kind = MenuParts.Kind
local TAG_Z = 2 -- a tag over the picture's model (its ViewportFrame)
-- the rows' instance names
local NAMES = table.freeze({
	Table = "Table",
	Sent = "Sent",
	Words = "Text",
	Name = "Name",
	Second = "Second",
	Status = "Status",
})

export type RowView = { refresh: (count: number, mode: string) -> () }

export type Actions = {
	change: (key: string, by: number) -> (),
	pickGift: (key: string) -> (),
	sendGift: (target: MenuState.Target) -> (),
}

export type Deps = {
	chrome: MenuChrome.Chrome,
	parts: MenuParts.Parts,
	HudText: MenuChrome.HudText,
	V: any,
	L: MenuLayout.Layout,
	list: ScrollingFrame,
	actions: Actions,
	cards: any, -- MenuCard.Cards (typed any: MenuCard's Roblox types stay out of this module's offline check)
	model: (item: MenuData.Item) -> any, -- the item's Model, or nil
	columns: number,
	actionW: number,
	iconSize: number,
}

export type Rows = {
	showItems: (items: { MenuData.Item }, top: boolean) -> (),
	showTargets: (targets: { MenuState.Target }, top: boolean) -> (),
	showSent: (item: MenuData.Item, gift: MenuState.Gift) -> (),
	refresh: (count: (key: string) -> number, mode: string) -> (),
}

function MenuRows.new(deps: Deps): Rows
	local chrome, parts, HudText, V, L, list, actions =
		deps.chrome, deps.parts, deps.HudText, deps.V, deps.L, deps.list, deps.actions
	local rowH: number, nameH: number, labelH: number, chipH: number =
		V.RowHeight, V.NameHeight, V.LabelHeight, V.ChipHeight
	local rowGap: number, maxItem: number, glyphSize: number = V.RowGap, V.MaxPerItem, V.GlyphSize
	local actionW, iconSize = deps.actionW, deps.iconSize
	local views: { [string]: RowView } = {} -- item key -> its card, as the list last drew it
	local cards, model, columns = deps.cards, deps.model, deps.columns
	local grid = nil -- the list's grid of cards, while it shows items

	-- the cards' box: the name's row (NameHeight) over the English line's (LabelHeight), the stepper's footer
	local box: MenuCardLayout.Box = cards.box(L.rowW, columns, chipH, MenuCardText.block(V))

	-- the list's grid of cards, made at the list's top the first time a card needs it
	local function gridNow()
		if grid == nil then
			local g = cards.grid(box, columns)
			g.Parent = list
			grid = g
			return g
		end
		return grid
	end

	-- a gift list's row: an icon, its name over its second line, and at its right a status (the caller adds an action)
	local function giftRow(order: number, mark: (f: Frame) -> Frame?, row: MenuSend.Row): Frame
		local f = chrome.frame(list, UDim2.new(1, 0, 0, rowH), if row.status ~= nil then NAMES.Sent else NAMES.Table)
		f.LayoutOrder = order
		local icon = mark(f)
		if icon ~= nil then
			icon.AnchorPoint, icon.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
		end
		local textX = iconSize + rowGap
		local text = chrome.frame(f, UDim2.new(1, -(textX + actionW + rowGap), 0, nameH + labelH), NAMES.Words)
		text.AnchorPoint, text.Position = Vector2.new(0, 0.5), UDim2.new(0, textX, 0.5, 0)
		chrome.vertical(text, 0)
		local nameLine = chrome.frame(text, UDim2.new(1, 0, 0, nameH), NAMES.Name)
		nameLine.LayoutOrder = 1
		chrome.label(nameLine, row.name, Size.Chip, Role.Primary)
		local lower = chrome.frame(text, UDim2.new(1, 0, 0, labelH), NAMES.Second)
		lower.LayoutOrder = 2
		chrome.label(lower, row.sub, Size.Label, Role.Secondary)
		if row.status ~= nil then
			local holder = chrome.frame(f, UDim2.fromOffset(actionW, chipH), NAMES.Status)
			holder.AnchorPoint, holder.Position = Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5)
			chrome.label(holder, row.status, Size.Label, Role.Secondary, Enum.TextXAlignment.Center)
		end
		return f
	end

	-- the item's name on one row in its card (MenuCardText.name): its text size, its width and where its tag stands
	local function nameOf(item: MenuData.Item): MenuCardText.Name
		local nameW = HudText.width(item.name, MenuCardText.Size.Name)
		return MenuCardText.name(nameW, 0, box.innerW, rowGap, V.ChipTextSize, V.NameMinTextSize, item.tag ~= nil)
	end

	-- A card's footer: the stepper, or the PICK row action while a gift's item is picked, both centred; returns them and
	-- a setter of the count the stepper shows (the basket's).
	local function footer(holder: Frame, key: string): (MenuParts.Stepper, MenuParts.Chip, (n: number) -> ())
		local shown = 0
		local stepper: MenuParts.Stepper
		stepper = parts.stepper(holder, {
			value = 0,
			max = MenuData.itemLimit(key, maxItem),
			onChange = function(value: number)
				actions.change(key, value - shown)
				parts.setValue(stepper, shown) -- the basket's count, whether or not it took the change
			end,
		})
		stepper.root.AnchorPoint, stepper.root.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		local pick = parts.chip(holder, {
			text = V.GiftPickText,
			kind = Kind.RowAction,
			onActivated = function()
				actions.pickGift(key)
			end,
		})
		pick.root.AnchorPoint, pick.root.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		return stepper, pick, function(n: number)
			shown = n
		end
	end

	local function itemRow(item: MenuData.Item, order: number): RowView
		local shownMode: string = MenuState.Mode.Order -- the list's mode, for a tap on the picture
		local n = nameOf(item)
		local card = cards.card(gridNow(), box, {
			key = item.key,
			name = item.name,
			english = item.english,
			nameSize = MenuCardText.Size.Name,
			namePx = n.px,
			nameWidth = n.width,
			order = order,
			build = function()
				return model(item)
			end,
			fallback = function(picture)
				local icon = parts.glyph(picture, item.glyph, glyphSize)
				if icon ~= nil then
					icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
				end
			end,
			tap = function()
				if shownMode == MenuState.Mode.GiftItem then
					actions.pickGift(item.key)
				elseif shownMode == MenuState.Mode.Order then
					actions.change(item.key, 1)
				end
			end,
		})
		if item.tag ~= nil then
			-- the tag on the picture's top right corner, RowGap in, over the model (brief 36 answer 25)
			local tag = parts.tag(card.picture, item.tag)
			tag.AnchorPoint, tag.Position = Vector2.new(1, 0), UDim2.new(1, -rowGap, 0, rowGap)
			tag.ZIndex = TAG_Z
		end
		local stepper, pick, setShown = footer(card.footer, item.key)
		return {
			refresh = function(count: number, mode: string)
				shownMode = mode
				setShown(count)
				card.ring(if count > 0 then Ring.Lit else Ring.Rest)
				parts.setValue(stepper, count)
				stepper.root.Visible = mode == MenuState.Mode.Order
				pick.root.Visible = mode == MenuState.Mode.GiftItem
			end,
		}
	end

	-- the list emptied: its rows and cards (their connections end with them) and the views
	local function clear()
		cards.clear()
		chrome.clearList(list)
		table.clear(views)
		grid = nil
	end

	local function showItems(items: { MenuData.Item }, top: boolean)
		clear()
		for i, item in items do
			views[item.key] = itemRow(item, i)
		end
		if #items == 0 then
			chrome.note(list, V.NoItems)
		end
		if top then
			list.CanvasPosition = Vector2.zero
		end
	end

	local function showTargets(targets: { MenuState.Target }, top: boolean)
		clear()
		for i, target in targets do
			local f = giftRow(i, function(row: Frame): Frame?
				return parts.icon(row, MenuParts.Icon.table, iconSize)
			end, MenuSend.targetRow(target, V))
			local send = parts.chip(f, {
				text = V.GiftToText,
				kind = Kind.RowAction,
				onActivated = function()
					actions.sendGift(target)
				end,
			})
			send.root.AnchorPoint, send.root.Position = Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5)
		end
		if #targets == 0 then
			chrome.note(list, V.GiftNoTables)
		end
		if top then
			list.CanvasPosition = Vector2.zero
		end
	end

	local function showSent(item: MenuData.Item, gift: MenuState.Gift)
		clear()
		giftRow(1, function(row: Frame): Frame?
			return parts.glyph(row, item.glyph, iconSize)
		end, MenuSend.sentRow(item.name, gift, V))
		list.CanvasPosition = Vector2.zero
	end

	local function refresh(count: (key: string) -> number, mode: string)
		for key, view in views do
			view.refresh(count(key), mode)
		end
	end

	return { showItems = showItems, showTargets = showTargets, showSent = showSent, refresh = refresh }
end

return table.freeze(MenuRows)
