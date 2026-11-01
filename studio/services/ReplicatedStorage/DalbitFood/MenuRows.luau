--!strict
-- The MENU panel's item list (README section 15 "House UI kit"; brief 36 panels 09 and 11, answers 11 and 17;
-- ReplicatedStorage.DalbitFood.MenuPanel wires it): what its scrolling list shows, made again whenever the panel renders.
-- Every shared component goes through deps.parts (MenuParts: the stepper, the row actions, the icons).
--   the items as ordering cards (brief 31 6b3-F; deps.cards, a MenuCard set scrolling in the list), Kit.Food.Menu.Card's
--     Columns a row in one grid: each the item's real model (deps.model: MenuCardFood's builder, the table's own recipe;
--     its glyph, MenuGlyphs, for an item with none), its name at the Chip size with its tag after it, and its English
--     line under it, both wrapped as MenuCardText places them (the list's cards share its tallest text block); then the
--     stepper, its count in the basket over MaxPerItem, centred in the footer; a tap on the picture adds one; the card's
--     ring is Lit while the basket holds the item; while a gift's item is being picked a PICK row action stands in the
--     stepper's place and a tap on the picture picks it too;
--   a table's row in a gift's list (RowHeight tall): the table icon, its name over how many sit there (SeatedFormat), and
--     SEND as a row action at the right (MenuSend.targetRow);
--   the sent gift's row (MenuSend.sentRow): the item's glyph, its name over TO <TABLE>, and SENT as plain status text
--     where a row's action stands.
-- A list with nothing to show says so in one Secondary line (Kit.Food.Menu's NoItems, GiftNoTables). Every connection
-- the list makes, and its cards', end when the list is made again (cards.clear, and its rows' instances destroyed).
--
--   MenuRows.new(deps) -> Rows       deps: chrome (MenuChrome), glyphs (MenuGlyphs), parts (MenuParts), HudText, V
--                                    (Kit.Food.Menu), L (MenuLayout's boxes), list (the panel's item ScrollingFrame),
--                                    actions, cards (MenuCard.new's over the list), model (MenuCardFood.new's), columns
--                                    (Kit.Food.Menu.Card.Columns), actionW (Kit.Display.RowActionWidth), iconSize (the
--                                    rows' icon size, Kit.Display's)
--   Actions: change(key, by)         the stepper, or a tap on the picture: one less or one more of the item
--            pickGift(key)           a PICK row action: the gift's item
--            sendGift(target)        a gift table's SEND
--   RowView: refresh(count, mode)    an item's card shown for its count in the basket and the list's mode (MenuState.Mode)
--   rows.showItems(items)            the list as these items' cards (MenuData.visible's), at its top
--   rows.showTargets(targets)        the list as a gift's tables, at its top
--   rows.showSent(item, gift)        the list as the sent gift's row
--   rows.refresh(count, mode)        every item card shown again: count(key) per item
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuRows. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuRows.luau in the project folder.
local MenuCardLayout = require("./MenuCardLayout")
local MenuCardText = require("./MenuCardText")
local MenuChrome = require("./MenuChrome")
local MenuData = require("./MenuData")
local MenuGlyphs = require("./MenuGlyphs")
local MenuLayout = require("./MenuLayout")
local MenuParts = require("./MenuParts")
local MenuSend = require("./MenuSend")
local MenuState = require("./MenuState")

local MenuRows = {}

local Ring, Role, Size = MenuChrome.Ring, MenuChrome.Role, MenuChrome.Size
local Kind = MenuParts.Kind
-- the rows' instance names
local NAMES = table.freeze({
	Table = "Table",
	Sent = "Sent",
	Words = "Text",
	Name = "Name",
	Second = "Second",
	Status = "Status",
	Glyph = "Glyph",
})

export type RowView = { refresh: (count: number, mode: string) -> () }

export type Actions = {
	change: (key: string, by: number) -> (),
	pickGift: (key: string) -> (),
	sendGift: (target: MenuState.Target) -> (),
}

export type Deps = {
	chrome: MenuChrome.Chrome,
	glyphs: MenuGlyphs.Glyphs,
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
	showItems: (items: { MenuData.Item }) -> (),
	showTargets: (targets: { MenuState.Target }) -> (),
	showSent: (item: MenuData.Item, gift: MenuState.Gift) -> (),
	refresh: (count: (key: string) -> number, mode: string) -> (),
}

function MenuRows.new(deps: Deps): Rows
	local chrome, glyphs, parts, HudText, V, L, list, actions =
		deps.chrome, deps.glyphs, deps.parts, deps.HudText, deps.V, deps.L, deps.list, deps.actions
	local rowH: number, nameH: number, labelH: number, chipH: number =
		V.RowHeight, V.NameHeight, V.LabelHeight, V.ChipHeight
	local rowGap: number, maxItem: number, glyphSize: number = V.RowGap, V.MaxPerItem, V.GlyphSize
	local actionW, iconSize = deps.actionW, deps.iconSize
	local views: { [string]: RowView } = {} -- item key -> its card, as the list last drew it
	local cards, model, columns = deps.cards, deps.model, deps.columns
	local grid = nil -- the list's grid of cards, while it shows items

	-- a measure for MenuCardText: a text's width at a HudText size
	local function measure(text: string, size: string): number
		return HudText.width(text, size)
	end

	-- the cards' box for a list of items: their tallest text block
	local function boxFor(items: { MenuData.Item }): MenuCardLayout.Box
		local probe: MenuCardLayout.Box = cards.box(L.rowW, columns, chipH)
		local entries: { MenuCardText.Entry } = {}
		for i, item in items do
			entries[i] = { name = item.name, english = item.english, tag = item.tag }
		end
		local rows = MenuCardText.block(entries, probe.innerW, measure, L.tagW, rowGap)
		return cards.box(L.rowW, columns, chipH, {
			nameRows = rows.nameRows,
			nameRowH = nameH,
			englishRows = rows.englishRows,
			englishRowH = labelH,
		})
	end

	-- the list's grid of cards, made at the list's top the first time a card needs it
	local function gridNow(box: MenuCardLayout.Box)
		if grid == nil then
			local g = cards.grid(box, columns)
			g.Parent = list
			grid = g
			return g
		end
		return grid
	end

	-- a gift list's row: an icon, its name over its second line, and at its right a status (the caller adds an action)
	local function giftRow(order: number, icon: string, row: MenuSend.Row): Frame
		local f = chrome.frame(list, UDim2.new(1, 0, 0, rowH), if row.status ~= nil then NAMES.Sent else NAMES.Table)
		f.LayoutOrder = order
		local mark = parts.icon(f, icon, iconSize)
		mark.AnchorPoint, mark.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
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

	-- the item's tag on its name's rows, where MenuCardText places it
	local function tagOn(nameRow: Frame, box: MenuCardLayout.Box, item: MenuData.Item, tagText: string)
		local p = MenuCardText.place(item, box.innerW, measure, L.tagW, rowGap)
		local tag = glyphs.tag(nameRow, tagText)
		tag.AnchorPoint = Vector2.new(0, 0.5)
		tag.Position = UDim2.fromOffset(p.tagX, (p.tagRow - 0.5) * box.nameRowH)
	end

	-- A card's footer: the stepper, or the PICK row action while a gift's item is picked, both centred; returns them and
	-- a setter of the count the stepper shows (the basket's).
	local function footer(holder: Frame, key: string): (MenuParts.Stepper, MenuParts.Chip, (n: number) -> ())
		local shown = 0
		local stepper: MenuParts.Stepper
		stepper = parts.stepper(holder, {
			value = 0,
			max = maxItem,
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

	local function itemRow(item: MenuData.Item, order: number, box: MenuCardLayout.Box): RowView
		local shownMode: string = MenuState.Mode.Order -- the list's mode, for a tap on the picture
		local card = cards.card(gridNow(box), box, {
			key = item.key,
			name = item.name,
			english = item.english,
			nameSize = Size.Chip,
			order = order,
			build = function()
				return model(item)
			end,
			fallback = function(picture)
				local holder = chrome.frame(picture, UDim2.fromOffset(glyphSize, glyphSize), NAMES.Glyph)
				holder.AnchorPoint, holder.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
				glyphs.glyph(holder, item.glyph)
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
			tagOn(card.nameRow, box, item, item.tag)
		end
		local stepper, pick, setShown = footer(card.footer, item.key)
		return {
			refresh = function(n: number, mode: string)
				shownMode = mode
				setShown(n)
				card.ring(if n > 0 then Ring.Lit else Ring.Rest)
				parts.setValue(stepper, n)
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

	local function showItems(items: { MenuData.Item })
		clear()
		local box = boxFor(items)
		for i, item in items do
			views[item.key] = itemRow(item, i, box)
		end
		if #items == 0 then
			chrome.note(list, V.NoItems)
		end
		list.CanvasPosition = Vector2.zero
	end

	local function showTargets(targets: { MenuState.Target })
		clear()
		for i, target in targets do
			local f = giftRow(i, MenuParts.Icon.Table, MenuSend.targetRow(target, V))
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
		list.CanvasPosition = Vector2.zero
	end

	local function showSent(item: MenuData.Item, gift: MenuState.Gift)
		clear()
		giftRow(1, item.glyph, MenuSend.sentRow(item.name, gift, V))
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
