--!strict
-- A MENU card's words (brief 36 panel 09, answers 11 and 17; MenuCard draws them, MenuRows asks for them): pure Luau on
-- plain numbers, so the offline test (studio/services/ReplicatedStorage/DalbitFood/tests/menucard.luau) measures every
-- item. Under the card's picture the item's name at the Chip size, then its English line at the Label size, each wrapped
-- by words across the card's inner width (as a wrapped TextLabel does) and at most Kit.Food.Menu.Card.TextRows rows; the
-- item's tag follows the name's last word on its row, RowGap after it, or starts a row of its own when it does not fit
-- there. A card list's cards share one size (a grid's cells): the list's text block is its tallest item's.
-- `measure(text, size)` is a text's width at a HudText size name (HudText.width on the client).
--
--   MenuCardText.Size                the text sizes the card uses: Name (the Chip size), English (the Label size)
--   MenuCardText.lines(text, width, measure, size) -> (rows, lastW)   `text` wrapped by words across `width`: its rows
--                                    and its last row's width (a word wider than `width` takes a row of its own)
--   MenuCardText.place(entry, innerW, measure, tagW, gap) -> Place   one item's rows: its name's (with its tag), its
--                                    English line's, and where its tag stands
--   MenuCardText.block(entries, innerW, measure, tagW, gap) -> Rows   the rows a list of items' cards share
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuCardText. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuCardText.luau in the project folder.
local MenuCardText = {}

MenuCardText.Size = table.freeze({ Name = "Chip", English = "Label" })

local SPACE = " " -- the wrap's break between words
local WORD = "%S+" -- a word: what wraps as one piece

export type Measure = (text: string, size: string) -> number
-- the words of one item's card
export type Entry = { name: string, english: string, tag: string? }
-- one item's rows: its name's rows (with its tag's), its English line's, and its tag's row (1-based, 0 without a tag)
-- and x from the text's left
export type Place = { nameRows: number, englishRows: number, tagRow: number, tagX: number }
-- the rows every card of a list gives its name and its English line
export type Rows = { nameRows: number, englishRows: number }

function MenuCardText.lines(text: string, width: number, measure: Measure, size: string): (number, number)
	local rows, line = 0, ""
	for word in string.gmatch(text, WORD) do
		local candidate = if line == "" then word else line .. SPACE .. word
		if line ~= "" and measure(candidate, size) > width then
			rows += 1
			line = word
		else
			line = candidate
		end
	end
	if line == "" then
		return 0, 0
	end
	return rows + 1, measure(line, size)
end

function MenuCardText.place(
	entry: Entry,
	innerW: number,
	measure: Measure,
	tagW: (tag: string) -> number,
	gap: number
): Place
	local nameRows, lastW = MenuCardText.lines(entry.name, innerW, measure, MenuCardText.Size.Name)
	local englishRows = MenuCardText.lines(entry.english, innerW, measure, MenuCardText.Size.English)
	local tag = entry.tag
	if tag == nil then
		return { nameRows = nameRows, englishRows = englishRows, tagRow = 0, tagX = 0 }
	end
	if lastW + gap + tagW(tag) <= innerW then
		return { nameRows = nameRows, englishRows = englishRows, tagRow = nameRows, tagX = lastW + gap }
	end
	return { nameRows = nameRows + 1, englishRows = englishRows, tagRow = nameRows + 1, tagX = 0 }
end

function MenuCardText.block(
	entries: { Entry },
	innerW: number,
	measure: Measure,
	tagW: (tag: string) -> number,
	gap: number
): Rows
	local nameRows, englishRows = 1, 1
	for _, entry in entries do
		local p = MenuCardText.place(entry, innerW, measure, tagW, gap)
		nameRows = math.max(nameRows, p.nameRows)
		englishRows = math.max(englishRows, p.englishRows)
	end
	return { nameRows = nameRows, englishRows = englishRows }
end

return table.freeze(MenuCardText)
