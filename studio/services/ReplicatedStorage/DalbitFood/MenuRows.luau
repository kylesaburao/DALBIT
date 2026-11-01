--!strict
-- The MENU panel's item list (README section 15 "House UI kit"; ReplicatedStorage.DalbitFood.MenuPanel wires it): the
-- rows in its scrolling list, made again whenever the panel renders. Two kinds of row, each RowHeight tall:
--   an item's row (itemRow): the item's glyph (MenuGlyphs), its name over its English line in the Secondary role, its tag
--     after the name, and at the right its count in the basket over MaxPerItem (CountFormat, "2 / 10") between a - chip
--     (while the count is above none) and a + chip (Disabled while one more does not fit); while a gift's item is being
--     picked a PICK chip stands in their place;
--   a table's row in a gift's list (targetRow): its name over how many sit there (SeatedFormat), and a SEND chip.
-- A list with nothing to show says so in one Secondary line (Kit.Food.Menu's NoItems, GiftNoTables).
-- The item's row is the seam an ordering card takes over: a card is made by a function of itemRow's shape and returns a
-- RowView, so showItems and refresh are unchanged by it.
--
--   MenuRows.new(deps) -> Rows       deps: chrome (MenuChrome), glyphs (MenuGlyphs), HudText, V (Kit.Food.Menu), L
--                                    (MenuLayout's boxes), list (the panel's item ScrollingFrame), actions
--   Actions: change(key, by)         a - or + chip: one less or one more of the item in the basket
--            pickGift(key)           a PICK chip: the gift's item
--            sendGift(target)        a gift table's SEND chip
--   RowView: refresh(count, canAdd, mode)   an item's row shown for its count in the basket, whether one more fits,
--                                    and the list's mode (MenuState.Mode)
--   rows.itemRow(item, order) -> RowView   one item's row at LayoutOrder `order`
--   rows.showItems(items)            the list as these items' rows (MenuData.visible's), at its top
--   rows.showTargets(targets)        the list as a gift's tables, at its top
--   rows.refresh(count, canAdd, mode)   every item row shown again: count(key) and canAdd(key) per item
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuRows. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuRows.luau in the project folder.
local MenuChrome = require("./MenuChrome")
local MenuData = require("./MenuData")
local MenuGlyphs = require("./MenuGlyphs")
local MenuLayout = require("./MenuLayout")
local MenuState = require("./MenuState")

local MenuRows = {}

local Ring, Role, Size = MenuChrome.Ring, MenuChrome.Role, MenuChrome.Size
local LABEL = "TextLabel" -- HudText's class
-- the rows' instance names
local NAMES = table.freeze({
	Row = "Row",
	Table = "Table",
	Count = "Count",
	Words = "Text",
	Name = "Name",
	English = "English",
	Seated = "Seated",
})

export type RowView = { refresh: (count: number, canAdd: boolean, mode: string) -> () }

export type Actions = {
	change: (key: string, by: number) -> (),
	pickGift: (key: string) -> (),
	sendGift: (target: MenuState.Target) -> (),
}

export type Deps = {
	chrome: MenuChrome.Chrome,
	glyphs: MenuGlyphs.Glyphs,
	HudText: MenuChrome.HudText,
	V: any,
	L: MenuLayout.Layout,
	list: ScrollingFrame,
	actions: Actions,
}

export type Rows = {
	itemRow: (item: MenuData.Item, order: number) -> RowView,
	showItems: (items: { MenuData.Item }) -> (),
	showTargets: (targets: { MenuState.Target }) -> (),
	refresh: (count: (key: string) -> number, canAdd: (key: string) -> boolean, mode: string) -> (),
}

function MenuRows.new(deps: Deps): Rows
	local chrome, glyphs, HudText, V, L, list, actions =
		deps.chrome, deps.glyphs, deps.HudText, deps.V, deps.L, deps.list, deps.actions
	local rowH: number, nameH: number, labelH: number, chipH: number =
		V.RowHeight, V.NameHeight, V.LabelHeight, V.ChipHeight
	local rowGap: number, maxItem: number = V.RowGap, V.MaxPerItem
	local views: { [string]: RowView } = {} -- item key -> its row, as the list last drew it
	local connections: { RBXScriptConnection } = {} -- the rows' chips', ended when the list is made again

	local function on(button: TextButton, fn: () -> ())
		connections[#connections + 1] = button.Activated:Connect(fn)
	end

	-- a name over a second line, `width` wide, centred on the row's height at x: returns the name's line
	local function twoLines(f: Frame, x: UDim, width: UDim, second: string, secondText: string): Frame
		local text = chrome.frame(f, UDim2.new(width, UDim.new(0, nameH + labelH)), NAMES.Words)
		text.AnchorPoint = Vector2.new(0, 0.5)
		text.Position = UDim2.new(x, UDim.new(0.5, 0))
		chrome.vertical(text, 0)
		local nameLine = chrome.frame(text, UDim2.new(1, 0, 0, nameH), NAMES.Name)
		nameLine.LayoutOrder = 1
		local lower = chrome.frame(text, UDim2.new(1, 0, 0, labelH), second)
		lower.LayoutOrder = 2
		chrome.label(lower, secondText, Size.Label, Role.Secondary)
		return nameLine
	end

	-- the - and + chips round the count, at the right of an item's row; while a gift's item is picked a PICK chip stands
	-- in their place
	local function countGroup(
		f: Frame,
		key: string
	): (Frame, TextLabel, MenuChrome.Chip, MenuChrome.Chip, MenuChrome.Chip)
		local group = chrome.frame(f, UDim2.fromOffset(L.groupW, chipH), NAMES.Count)
		group.AnchorPoint = Vector2.new(1, 0.5)
		group.Position = UDim2.fromScale(1, 0.5)
		local minus = chrome.chip(group, V.MinusText, UDim2.fromOffset(chipH, chipH))
		local count = HudText.new(LABEL, group, { text = "0", role = Role.Secondary })
		count.Size = UDim2.fromOffset(L.countW, chipH)
		count.Position = UDim2.fromOffset(chipH + rowGap, 0)
		count.TextXAlignment = Enum.TextXAlignment.Center
		local plus = chrome.chip(group, V.PlusText, UDim2.fromOffset(chipH, chipH))
		plus.button.AnchorPoint = Vector2.new(1, 0)
		plus.button.Position = UDim2.fromScale(1, 0)
		on(minus.button, function()
			actions.change(key, -1)
		end)
		on(plus.button, function()
			actions.change(key, 1)
		end)
		local pick = chrome.chip(f, V.GiftPickText, UDim2.fromOffset(L.groupW, chipH))
		pick.button.AnchorPoint = Vector2.new(1, 0.5)
		pick.button.Position = UDim2.fromScale(1, 0.5)
		on(pick.button, function()
			actions.pickGift(key)
		end)
		return group, count, minus, plus, pick
	end

	local function itemRow(item: MenuData.Item, order: number): RowView
		local f = chrome.frame(list, UDim2.new(1, 0, 0, rowH), NAMES.Row)
		f.LayoutOrder = order
		glyphs.glyph(f, item.glyph)
		local group, count, minus, plus, pick = countGroup(f, item.key)
		-- its name over its English line, between the glyph and the chips; the tag follows the name
		local nameLine = twoLines(f, UDim.new(0, L.textX), UDim.new(0, L.textW), NAMES.English, item.english)
		local tag = if item.tag ~= nil then glyphs.tag(nameLine, item.tag) else nil
		local nameW, tagX = L.name(item.name, item.tag)
		local name = chrome.label(nameLine, item.name, Size.Chip, Role.Primary)
		name.Size = UDim2.fromOffset(nameW, nameH)
		if tag ~= nil then
			tag.AnchorPoint = Vector2.new(0, 0.5)
			tag.Position = UDim2.new(0, tagX, 0.5, 0)
		end
		return {
			refresh = function(n: number, canAdd: boolean, mode: string)
				HudText.text(count, string.format(V.CountFormat, n, maxItem))
				HudText.role(count, if n > 0 then Role.Primary else Role.Secondary)
				minus.button.Visible = n > 0
				minus.set(Ring.Rest)
				plus.set(if canAdd then Ring.Rest else Ring.Disabled)
				group.Visible = mode == MenuState.Mode.Order
				pick.button.Visible = mode == MenuState.Mode.GiftItem
			end,
		}
	end

	local function targetRow(target: MenuState.Target, order: number)
		local f = chrome.frame(list, UDim2.new(1, 0, 0, rowH), NAMES.Table)
		f.LayoutOrder = order
		local to = chrome.chip(f, V.GiftToText, UDim2.fromOffset(L.toW, chipH))
		to.button.AnchorPoint = Vector2.new(1, 0.5)
		to.button.Position = UDim2.fromScale(1, 0.5)
		on(to.button, function()
			actions.sendGift(target)
		end)
		local seated = string.format(V.SeatedFormat, target.seated)
		local nameLine = twoLines(f, UDim.new(0, 0), UDim.new(0, L.targetW), NAMES.Seated, seated)
		chrome.label(nameLine, target.name, Size.Chip, Role.Primary)
	end

	-- the list emptied: its rows, their chips' connections and the views
	local function clear()
		for _, c in connections do
			c:Disconnect()
		end
		table.clear(connections)
		chrome.clearList(list)
		table.clear(views)
	end

	local function showItems(items: { MenuData.Item })
		clear()
		for i, item in items do
			views[item.key] = itemRow(item, i)
		end
		if #items == 0 then
			chrome.note(list, V.NoItems)
		end
		list.CanvasPosition = Vector2.zero
	end

	local function showTargets(targets: { MenuState.Target })
		clear()
		for i, target in targets do
			targetRow(target, i)
		end
		if #targets == 0 then
			chrome.note(list, V.GiftNoTables)
		end
		list.CanvasPosition = Vector2.zero
	end

	local function refresh(count: (key: string) -> number, canAdd: (key: string) -> boolean, mode: string)
		for key, view in views do
			view.refresh(count(key), canAdd(key), mode)
		end
	end

	return { itemRow = itemRow, showItems = showItems, showTargets = showTargets, refresh = refresh }
end

return table.freeze(MenuRows)
