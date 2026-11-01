--!strict
-- A MENU card's words (brief 36 panel 09, answers 11, 17 and 23; MenuRows asks, MenuCard draws): pure Luau on plain
-- numbers, so the offline test (studio/services/ReplicatedStorage/DalbitFood/tests/menulayout.luau) measures every item.
-- Under the card's picture the item's name on one row, never wrapped: at the Chip size, or shrunk just enough to fit the
-- card's inner width, never below Kit.Food.Menu.NameMinTextSize (an item's tag stands on the picture, so the name has
-- the card's width: tagW 0; a tag on the name's row would follow it, RowGap after it). A card that shows a tag (UNBROKEN)
-- sets its name at NameMinTextSize (`tagged`), so the name sits a step under the tag's wordmark.
-- Under the name its English line, one row at the Label size. A name or English line that still overflows at its floor
-- is cut at its end (the test lists them).
--
--   MenuCardText.Size                the HudText size names the card uses: Name (Chip), English (Label)
--   MenuCardText.name(nameW, tagW, innerW, gap, px, minPx, tagged?) -> Name   the name's text size and width: nameW is
--                                    its width at the Chip size `px`, tagW its tag's on the name's row (0 without one),
--                                    tagged whether the card shows a tag (its name at minPx)
--   MenuCardText.block(V) -> Block   the card's text block for MenuCardLayout.box: the name's row (NameHeight) over the
--                                    English line's (LabelHeight)
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuCardText. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuCardText.luau in the project folder.
local MenuCardText = {}

MenuCardText.Size = table.freeze({ Name = "Chip", English = "Label" })

-- px: the name's text size; width: its width at that size, up to room; room: the width it may take (the card's less its
-- tag and a gap); tagX: the tag's x, a gap after the name; fits: whether the whole name fits at px
export type Name = { px: number, width: number, room: number, tagX: number, fits: boolean }
-- MenuCardLayout.Text's shape
export type Block = { nameRows: number, nameRowH: number, englishRows: number, englishRowH: number }

function MenuCardText.name(
	nameW: number,
	tagW: number,
	innerW: number,
	gap: number,
	px: number,
	minPx: number,
	tagged: boolean?
): Name
	local room = innerW - (if tagW > 0 then tagW + gap else 0)
	local size = px
	if tagged == true then
		size = minPx
	elseif nameW > room and nameW > 0 then
		size = math.max(minPx, math.floor(px * room / nameW))
	end
	local width = nameW * size / px
	local shown = math.min(width, room)
	return { px = size, width = shown, room = room, tagX = shown + gap, fits = width <= room }
end

function MenuCardText.block(V: any): Block
	return { nameRows = 1, nameRowH = V.NameHeight, englishRows = 1, englishRowH = V.LabelHeight }
end

return table.freeze(MenuCardText)
