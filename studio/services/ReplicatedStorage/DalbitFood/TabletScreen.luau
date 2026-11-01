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
--                                     number, a whole number or its text; none at a table without one)
--   TabletScreen.lines(screen, number?, W) -> { string }   the screen's lines, each one row: TABLE n over MENU (MENU
--                                     alone with no number), ON ITS WAY, THANK YOU. W: the words (Kit.Food.Tablet:
--                                     TableFormat, Menu, OnItsWay, ThankYou). An unknown screen shows Menu's
--   TabletScreen.isScreen(value) -> boolean   whether a value is one of SCREEN
-- ModuleScript at ReplicatedStorage.DalbitFood.TabletScreen. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/TabletScreen.luau in the project folder.
local TabletScreen = {}

export type Screen = "Menu" | "OnItsWay" | "ThankYou"
export type Words = { TableFormat: string, Menu: string, OnItsWay: string, ThankYou: string }

TabletScreen.SCREEN = table.freeze({
	Menu = "Menu" :: Screen,
	OnItsWay = "OnItsWay" :: Screen,
	ThankYou = "ThankYou" :: Screen,
})
local SCREEN = TabletScreen.SCREEN

TabletScreen.ATTR = table.freeze({
	Screen = "Screen",
	TableNumber = "TableNumber",
})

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
