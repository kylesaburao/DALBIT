--!strict
-- The ordering cards' arithmetic (brief 31 6b3-F "ordering cards"; MenuCard draws from it): pure Luau on plain numbers, so
-- the offline test (studio/services/ReplicatedStorage/DalbitFood/tests/menucard.luau) measures it. Sizes are GUI units,
-- px at Kit.Display.ReferenceHeight under the panel's UIScale. `S` is the spacing system by name (Kit.Display's RowGap,
-- LabelHeight; a panel's Kit block copies them), `C` is Kit.Food.Menu.Card.
--
--   MenuCardLayout.box(width, footerH, C, S, text?) -> Box   a card `width` wide: RowGap inside on every side, the
--                                    picture PictureHeight tall across it, RowGap, the name's row (LabelHeight), RowGap,
--                                    the footer (footerH: the caller's controls or line), RowGap. With `text` (a MENU
--                                    card: MenuCardText's rows and each row's height) the name takes its rows and the
--                                    English line's rows stand right under it, before the RowGap over the footer
--   MenuCardLayout.width(contentW, columns, S) -> number   a card's width with `columns` across contentW, RowGap apart
--   MenuCardLayout.rows(count, columns) -> number          the rows `count` cards take, `columns` a row
--   MenuCardLayout.gridHeight(count, columns, cardH, S) -> number   the grid's height: its rows RowGap apart
--   MenuCardLayout.nameWidth(textW, tagW, innerW, S) -> (number, number)   the name's width (its text's, cut to what
--                                    a tag `tagW` wide and RowGap leave of innerW; tagW 0 without one) and the tag's x
--   MenuCardLayout.distance(sx, sy, sz, aspect, C) -> number   how far the camera stands from a model's centre so the
--                                    sphere round its box (sx, sy, sz) fills Fill of the narrower half-angle of a
--                                    FieldOfView-tall view `aspect` (width over height) wide
--   MenuCardLayout.offset(distance, yaw, C) -> (x, y, z)   the camera's place from the model's centre in the model's
--                                    frame: Pitch above level, `yaw` degrees round from the front (-Z, the wearer's
--                                    front and a dish's plan south)
--   MenuCardLayout.turn(elapsed, C) -> number              the yaw `elapsed` seconds into a hover: Yaw plus TurnSpeed
--                                    a second, kept within 0..360
--   MenuCardLayout.visible(top, bottom, windowTop, windowBottom) -> boolean   a card's span overlaps the scroller's
--                                    window (screen px): its picture is built then
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuCardLayout. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuCardLayout.luau in the project folder.

local MenuCardLayout = {}

local FULL_TURN = 360 -- degrees

-- a MENU card's text block: its name's and its English line's rows, and each one's row height
export type Text = { nameRows: number, nameRowH: number, englishRows: number, englishRowH: number }

export type Box = {
	width: number,
	height: number,
	pad: number, -- RowGap inside the card on every side
	innerW: number, -- the card's width inside its padding: the picture, the name and the footer
	pictureY: number,
	pictureH: number,
	nameY: number,
	nameH: number,
	nameRowH: number, -- one row of the name: LabelHeight, or the text block's
	englishY: number, -- the English line's top: the name's bottom
	englishRowH: number, -- one row of the English line
	englishH: number, -- its rows' height: 0 on a card without one
	footerY: number,
	footerH: number,
}

function MenuCardLayout.box(width: number, footerH: number, C: any, S: any, text: Text?): Box
	local gap: number, pictureH: number = S.RowGap, C.PictureHeight
	local nameH: number = if text ~= nil then text.nameRows * text.nameRowH else S.LabelHeight
	local englishH = if text ~= nil then text.englishRows * text.englishRowH else 0
	local nameRowH: number = if text ~= nil then text.nameRowH else S.LabelHeight
	local englishRowH: number = if text ~= nil then text.englishRowH else S.LabelHeight
	local pictureY = gap
	local nameY = pictureY + pictureH + gap
	local englishY = nameY + nameH
	local footerY = englishY + englishH + gap
	return {
		width = width,
		height = footerY + footerH + gap,
		pad = gap,
		innerW = width - 2 * gap,
		pictureY = pictureY,
		pictureH = pictureH,
		nameY = nameY,
		nameH = nameH,
		nameRowH = nameRowH,
		englishY = englishY,
		englishRowH = englishRowH,
		englishH = englishH,
		footerY = footerY,
		footerH = footerH,
	}
end

function MenuCardLayout.width(contentW: number, columns: number, S: any): number
	return (contentW - (columns - 1) * S.RowGap) / columns
end

function MenuCardLayout.rows(count: number, columns: number): number
	return math.ceil(count / columns)
end

function MenuCardLayout.gridHeight(count: number, columns: number, cardH: number, S: any): number
	local rows = MenuCardLayout.rows(count, columns)
	return rows * cardH + math.max(0, rows - 1) * S.RowGap
end

function MenuCardLayout.nameWidth(textW: number, tagW: number, innerW: number, S: any): (number, number)
	local tagRoom = if tagW > 0 then tagW + S.RowGap else 0
	local w = math.max(0, math.min(textW, innerW - tagRoom))
	return w, w + S.RowGap
end

function MenuCardLayout.distance(sx: number, sy: number, sz: number, aspect: number, C: any): number
	local radius = math.sqrt(sx * sx + sy * sy + sz * sz) / 2
	local half = math.rad(C.FieldOfView) / 2
	local across = math.atan(math.tan(half) * aspect)
	return radius / (math.sin(math.min(half, across)) * C.Fill)
end

function MenuCardLayout.offset(distance: number, yaw: number, C: any): (number, number, number)
	local pitch, turn = math.rad(C.Pitch), math.rad(yaw)
	local level = distance * math.cos(pitch)
	return level * math.sin(turn), distance * math.sin(pitch), -level * math.cos(turn)
end

function MenuCardLayout.turn(elapsed: number, C: any): number
	return (C.Yaw + C.TurnSpeed * elapsed) % FULL_TURN
end

function MenuCardLayout.visible(top: number, bottom: number, windowTop: number, windowBottom: number): boolean
	return bottom > windowTop and top < windowBottom
end

return table.freeze(MenuCardLayout)
