--!strict
-- The table tablet's screen (brief 22 item 44; docs/detail-notes/6b/interfaces.md "6b3" C8): what the screen of an
-- ordering device shows, driven by its Model's attributes, which the food server writes from the table's orders.
-- Pure Luau with no Roblox API and no requires, shared by the server (the writer) and the client that draws it
-- (TabletScreenClient), and driven by the offline test (tests/tabletscreen.luau).
--
--   TabletScreen.SCREEN               the Screen attribute's values: Menu (TABLE n over MENU), OnItsWay (an order is
--                                     coming), ThankYou (after CHECK). C8 names it Tables.SCREEN; Tables is a server
--                                     module, so the one definition is here (Tables may re-export it)
--   TabletScreen.ATTR                 the tablet Model's attributes: Screen (one of SCREEN), TableNumber (the table's
--                                     number, a whole number or its text; none at a table without one), OrderLine (the
--                                     coming order's one row, MenuLayout.orderLine's "2 X SAMGYEOPSAL"; none or "" with
--                                     nothing to name)
--   TabletScreen.GLYPH                the screen's glyphs, by name: Meat (the menu prompt), Cloche (an order coming);
--                                     the drawing seam (TabletDraw) maps them onto the shared icon set
--   TabletScreen.content(screen, number?, orderLine?, W) -> Content   what the screen shows (brief 36 panel 12): the
--                                     header row (W.Wordmark at its left, TABLE n at its right with a number), then by
--                                     screen: Menu, the Meat glyph over the lit W.Menu button over W.TapToOrder; OnItsWay,
--                                     the Cloche glyph over W.OnItsWay over the order line (left out when there is none);
--                                     ThankYou, W.ThankYou over the figure W.Total. An unknown screen shows Menu's
--   TabletScreen.lines(screen, number?, W) -> { string }   the screen's words as plain lines, each one row: TABLE n
--                                     over MENU (MENU alone with no number), the on-its-way word, THANK YOU
--   TabletScreen.isScreen(value) -> boolean   whether a value is one of SCREEN
-- W: the words (Kit.Food.Tablet: TableFormat, Menu, OnItsWay, ThankYou, Wordmark, TapToOrder, Total); lines reads only
-- the first four.
-- ModuleScript at ReplicatedStorage.DalbitFood.TabletScreen. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/TabletScreen.luau in the project folder.
local TabletScreen = {}

export type Screen = "Menu" | "OnItsWay" | "ThankYou"
export type Words = { TableFormat: string, Menu: string, OnItsWay: string, ThankYou: string }
export type ContentWords = Words & { Wordmark: string, TapToOrder: string, Total: string }
export type Glyph = "Meat" | "Cloche"
-- what the screen shows: every field a nil is a part the screen leaves out
export type Content = {
	screen: Screen, -- the screen drawn (Menu's for an unknown one)
	wordmark: string, -- the header row's left
	tableName: string?, -- the header row's right: TABLE n
	glyph: Glyph?, -- the glyph over the screen's words
	button: string?, -- the lit button (Menu)
	hint: string?, -- the quiet line under the button (Menu)
	message: string?, -- the screen's message (OnItsWay, ThankYou)
	sub: string?, -- the quiet line under the message (the order line)
	figure: string?, -- the big figure under the message (ThankYou)
}

TabletScreen.SCREEN = table.freeze({
	Menu = "Menu" :: Screen,
	OnItsWay = "OnItsWay" :: Screen,
	ThankYou = "ThankYou" :: Screen,
})
local SCREEN = TabletScreen.SCREEN

TabletScreen.ATTR = table.freeze({
	Screen = "Screen",
	TableNumber = "TableNumber",
	OrderLine = "OrderLine",
})

TabletScreen.GLYPH = table.freeze({
	Meat = "Meat" :: Glyph,
	Cloche = "Cloche" :: Glyph,
})
local GLYPH = TabletScreen.GLYPH

function TabletScreen.isScreen(value: any): boolean
	return value == SCREEN.Menu or value == SCREEN.OnItsWay or value == SCREEN.ThankYou
end

-- a table number worth showing, as text: a whole number of one or more, or a non-empty name (as the gift list's numbers)
local function shownNumber(number: any): string?
	if type(number) == "number" and number >= 1 and number == math.floor(number) then
		return tostring(number)
	elseif type(number) == "string" and number ~= "" then
		return number
	end
	return nil
end

-- a line worth showing: a non-empty string
local function shownLine(value: any): string?
	return if type(value) == "string" and value ~= "" then value else nil
end

function TabletScreen.content(screen: any, number: any, orderLine: any, W: ContentWords): Content
	local n = shownNumber(number)
	local c: Content = {
		screen = SCREEN.Menu,
		wordmark = W.Wordmark,
		tableName = if n ~= nil then string.format(W.TableFormat, n) else nil,
	}
	if screen == SCREEN.OnItsWay then
		c.screen, c.glyph, c.message, c.sub = SCREEN.OnItsWay, GLYPH.Cloche, W.OnItsWay, shownLine(orderLine)
	elseif screen == SCREEN.ThankYou then
		c.screen, c.message, c.figure = SCREEN.ThankYou, W.ThankYou, W.Total
	else
		c.glyph, c.button, c.hint = GLYPH.Meat, W.Menu, W.TapToOrder
	end
	return c
end

function TabletScreen.lines(screen: any, number: any, W: Words): { string }
	if screen == SCREEN.OnItsWay then
		return { W.OnItsWay }
	elseif screen == SCREEN.ThankYou then
		return { W.ThankYou }
	end
	local n = shownNumber(number)
	if n ~= nil then
		return { string.format(W.TableFormat, n), W.Menu }
	end
	return { W.Menu }
end

return TabletScreen
