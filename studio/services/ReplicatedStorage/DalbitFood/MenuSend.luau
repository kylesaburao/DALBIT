--!strict
-- The MENU panel's title row and send mode (brief 36 panel 11; MenuPanel draws it): pure Luau on plain values, so the
-- offline test (studio/services/ReplicatedStorage/DalbitFood/tests/menustate.luau) drives it. `V` is Kit.Food.Menu by
-- name. The title row, from the panel's state (MenuState):
--   ordering: MENU, where the player sits, and SEND as a row action at the right while gift orders are on;
--   picking a gift's item: SEND: PICK AN ITEM, and CANCEL in the grey cancel style (CANCEL replaces the lit SEND);
--   picking its table: SEND <ITEM> TO, and CANCEL;
--   GIFT SENT (a Sent note): the check glyph before the words, SEND at rest (send mode has ended), and the list shows the
--     gift's row: the item over TO <TABLE> (GiftSentToFormat), SENT (GiftSentStatus) as plain status where a row's action
--     stands;
--   a refusal (a Refused note: GiftWord<Reason>, WAIT A MOMENT or GIFT REFUSED) replaces the title as a one-row strip
--     with CANCEL, which clears it at once; it also goes after NoteSeconds.
-- A gift's table row: its name over its seated count (SeatedFormat), and SEND as a row action.
--
--   MenuSend.Action                  what the title's button does: Send (starts a gift), Cancel (leaves send mode, or
--                                    clears a refusal)
--   MenuSend.List                    what the item list shows: Items (the menu's cards), Targets (a gift's tables), Sent
--                                    (the sent gift's row)
--   MenuSend.title(S, itemName, V) -> Title   the title row for the state; itemName is the picked gift item's name
--   MenuSend.list(S) -> string       the list's content (one of MenuSend.List)
--   MenuSend.actionText(action, V) -> string   the button's words
--   MenuSend.targetRow(target, V) -> Row   a gift table's row
--   MenuSend.sentRow(itemName, gift, V) -> Row   the sent gift's row
--   MenuSend.titleBox(innerW, actionW, gap, actionGap, unit, title, whereW, checkW) -> TitleBox   the title row across
--                                    innerW: the button actionW wide at the right while it shows, the check glyph checkW
--                                    wide at the left with it, where the player sits (its measured width, whole `unit`s;
--                                    0 without) right-aligned actionGap (the panel's SectionGap, the spec's) left of the
--                                    button, and the title's words taking the rest, `gap` from the check and from where,
--                                    actionGap from the button
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuSend. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuSend.luau in the project folder.
local MenuState = require("./MenuState")

local MenuSend = {}

MenuSend.Action = table.freeze({
	Send = "Send",
	Cancel = "Cancel",
})

MenuSend.List = table.freeze({
	Items = "Items",
	Targets = "Targets",
	Sent = "Sent",
})

-- words: the title's text; check: the check glyph before it; strip: a refusal's one-row strip; action: the button (one
-- of MenuSend.Action); actionShown: whether the button shows; where: whether where the player sits shows
export type Title = {
	words: string,
	check: boolean,
	strip: boolean,
	action: string,
	actionShown: boolean,
	where: boolean,
}

-- a row of the gift lists: its name over its second line, and at its right either an action's words or a status
export type Row = { name: string, sub: string, action: string?, status: string? }

-- the title row's boxes, x from its left: the title's words, where the player sits (whereW 0 without)
export type TitleBox = { titleX: number, titleW: number, whereX: number, whereW: number }

local Mode, Note = MenuState.Mode, MenuState.Note

local function title(words: string, action: string, shown: boolean): Title
	return { words = words, check = false, strip = false, action = action, actionShown = shown, where = false }
end

function MenuSend.title(S: MenuState.State, itemName: string?, V: any): Title
	if S.note ~= nil and S.noteKind == Note.Sent then
		local t = title(S.note, MenuSend.Action.Send, S.giftsOn)
		t.check = true
		return t
	elseif S.note ~= nil then
		local t = title(S.note, MenuSend.Action.Cancel, true)
		t.strip = true
		return t
	elseif S.mode == Mode.GiftItem then
		return title(V.GiftTitleItem, MenuSend.Action.Cancel, true)
	elseif S.mode == Mode.GiftTable then
		return title(
			string.format(V.GiftTitleTable, if itemName ~= nil then itemName else ""),
			MenuSend.Action.Cancel,
			true
		)
	end
	local t = title(V.Title, MenuSend.Action.Send, S.giftsOn)
	t.where = true
	return t
end

function MenuSend.list(S: MenuState.State): string
	if S.note ~= nil and S.noteKind == Note.Sent and S.sent ~= nil then
		return MenuSend.List.Sent
	elseif S.mode == Mode.GiftTable then
		return MenuSend.List.Targets
	end
	return MenuSend.List.Items
end

function MenuSend.actionText(action: string, V: any): string
	return if action == MenuSend.Action.Cancel then V.CancelText else V.SendText
end

function MenuSend.targetRow(target: MenuState.Target, V: any): Row
	return { name = target.name, sub = string.format(V.SeatedFormat, target.seated), action = V.GiftToText }
end

function MenuSend.sentRow(itemName: string, gift: MenuState.Gift, V: any): Row
	return { name = itemName, sub = string.format(V.GiftSentToFormat, gift.target), status = V.GiftSentStatus }
end

function MenuSend.titleBox(
	innerW: number,
	actionW: number,
	gap: number,
	actionGap: number,
	unit: number,
	t: Title,
	whereW: number,
	checkW: number
): TitleBox
	local right = if t.actionShown then actionW + actionGap else 0
	local left = if t.check then checkW + gap else 0
	local where = if t.where and whereW > 0 then math.ceil(whereW / unit) * unit else 0
	local titleW = innerW - right - left - (if where > 0 then where + gap else 0)
	return { titleX = left, titleW = titleW, whereX = innerW - right - where, whereW = where }
end

return table.freeze(MenuSend)
