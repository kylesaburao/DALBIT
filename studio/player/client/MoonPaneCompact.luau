--!strict
-- The compact item view's sizes (README section 30; BC-MOON-4 and 5; the boards PhoneItem, PhoneEquip, PhoneViewPass,
-- PhoneConfirm, PhoneGift, PhoneGiftConfirm and Tablet): pure Luau on plain values, no Roblox API, so the offline test
-- (studio/player/tests/moon_pane_compact.luau) drives it. Sizes are device px: the compact panel stands at UIScale 1.
-- `V` is Kit.MoonPanel, `D` Kit.Display, each by name.
--   MoonPaneCompact.Room.<r>    Phone, Tablet: the compact view's two rooms
--   MoonPaneCompact.tallFrom(V, D) -> px   the body room from which the view is the Tablet board's: its preview, the
--       item's row and a main button's row, then the slot's heading and one row of tiles under them, RowGap apart
--   MoonPaneCompact.room(bodyH, V, D) -> Room   the room for a panel body bodyH tall (MoonHudState's bodyH)
--   MoonPaneCompact.previewHeight(kind, phase, room, V) -> px   the preview's height: 0 while GIFT TO is open (its mini
--       item row stands in for it); the Tablet TabletPreviewHeight, a STORE tile (a pass, a pack, a moment) its
--       StorePreviewHeight; a phone PhonePreviewHeight, in the confirms PhoneConfirmPreviewHeight and
--       PhoneGiftConfirmPreviewHeight
--   MoonPaneCompact.cell(n, gap) -> (scale, offset)   one of n equal cells across a row, gap apart: the shared button
--       row's buttons and GIFT TO's recipients
--   MoonPaneCompact.cellCount(n, V) -> number   the action row's cells for n parts: never fewer than CompactActionCells
--       (the Phone* boards' 1fr 1fr), so a lone action takes one cell, never the row
--   MoonPaneCompact.part(cellW, sizes, part, gap) -> PartFit   a part in its cell cellW wide: buttons alone fill it;
--       words (a label or status, sizes.words px) beside a button take what the button leaves, gap before it, the
--       button yielding from its width (sizes.want) toward its own words' room (sizes.least) to give them room; the
--       words wrap within the row (sizes.rowH, a line sizes.lineH tall) and fit while their lines do (PartFit: words,
--       button px, lines, fits; board-check R3-3)
--   MoonPaneCompact.stack(heights, gap) -> px   rows `heights` tall stacked gap apart
--   MoonPaneCompact.bodyHeight(v, V, D) -> px   the compact pane's rows under its preview for view `v` (MoonPaneView):
--       the item's row (or GIFT TO's mini row), a pass's BUY row, the rows (in the highlight box, RowGap inside its top
--       and bottom, when boxed) and GIFT TO's recipients GiftColumns across; each row its words' or its tallest
--       button's height (a cells row its tallest part's) (the role's Kit.Display Button<Role>Height). STORE's moment rows are not counted
--   MoonPaneCompact.fitPreview(h, below, bodyH, phase, gap) -> px   the preview's height in a body bodyH tall with
--       `below` px of rows under it, so the rows never fall below the panel's bottom: where h, the gap and the rows
--       don't fit, a spend confirm (A, G) drops the preview to 0 (brief 61 item 168.2) and every other phase shortens it
--       to the room left (board-check R3-3; 0 when none is)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonPaneCompact. Mirror of studio/player/client/MoonPaneCompact.luau in
-- the project folder.
local ButtonRoles = require("./ButtonRoles")
local MoonPaneRules = require("./MoonPaneRules")

export type Room = "Phone" | "Tablet"
-- a part's sizes (MoonPaneCompact.part), px: its button's width and its words' room, its words' own width, the row's
-- height and a line of its words
export type PartSizes = { want: number, least: number, words: number, rowH: number, lineH: number }
-- a part as fitted: its words' width, its button's, the lines its words take and whether they fit the row
export type PartFit = { words: number, button: number, lines: number, fits: boolean }

-- Kit.MoonPanel, as far as the sizes read it
export type Panel = {
	PhonePreviewHeight: number,
	PhoneConfirmPreviewHeight: number,
	PhoneGiftConfirmPreviewHeight: number,
	TabletPreviewHeight: number,
	StorePreviewHeight: number,
	CompactItemRowHeight: number,
	CompactCardHeight: number,
	GiftColumns: number,
	CompactActionCells: number,
}
-- Kit.Display, as far as the sizes read it (and its Button<Role>Height entries by name)
export type Display = {
	RowGap: number,
	LabelHeight: number,
	MainButtonHeight: number,
	TargetHeight: number,
	ChipTextSize: number,
	[string]: any,
}

local PHASE, KIND = MoonPaneRules.Phase, MoonPaneRules.Kind

local Room: { Phone: Room, Tablet: Room } = table.freeze({ Phone = "Phone" :: Room, Tablet = "Tablet" :: Room })

local MoonPaneCompact = {}
MoonPaneCompact.Room = Room

function MoonPaneCompact.stack(heights: { number }, gap: number): number
	local total = 0
	for i, h in heights do
		total += h + (if i > 1 then gap else 0)
	end
	return total
end

function MoonPaneCompact.tallFrom(V: Panel, D: Display): number
	return MoonPaneCompact.stack({
		V.TabletPreviewHeight,
		V.CompactItemRowHeight,
		D.MainButtonHeight,
		D.LabelHeight,
		V.CompactCardHeight,
	}, D.RowGap)
end

function MoonPaneCompact.room(bodyH: number, V: Panel, D: Display): Room
	return if bodyH >= MoonPaneCompact.tallFrom(V, D) then Room.Tablet else Room.Phone
end

function MoonPaneCompact.previewHeight(
	kind: MoonPaneRules.Kind,
	phase: MoonPaneRules.Phase,
	room: Room,
	V: Panel
): number
	if phase == PHASE.GiftList then
		return 0
	elseif room == Room.Tablet then
		return if kind == KIND.Item then V.TabletPreviewHeight else V.StorePreviewHeight
	elseif phase == PHASE.Confirm then
		return V.PhoneConfirmPreviewHeight
	elseif phase == PHASE.GiftConfirm then
		return V.PhoneGiftConfirmPreviewHeight
	end
	return V.PhonePreviewHeight
end

-- a row's height: its words' (a name over its @username, or one line) or its tallest button's; a cells row its
-- tallest part's
local function rowHeight(r: MoonPaneRules.Row, D: Display): number
	local parts = r.parts
	if parts ~= nil then
		local tallest = 0
		for _, part in parts do
			tallest = math.max(tallest, rowHeight(part, D))
		end
		return tallest
	end
	local h = if r.user ~= nil then D.ChipTextSize + D.LabelHeight else D.LabelHeight
	for _, b in r.buttons do
		h = math.max(h, D[ButtonRoles.attr(b.role, ButtonRoles.Token.Height)])
	end
	return h
end

function MoonPaneCompact.bodyHeight(v: MoonPaneRules.View, V: Panel, D: Display): number
	local gap = D.RowGap
	local parts: { number } = { if v.mini then D.TargetHeight else V.CompactItemRowHeight }
	local price = v.price
	if price ~= nil and price.button ~= nil then
		table.insert(parts, D[ButtonRoles.attr(price.button.role, ButtonRoles.Token.Height)])
	end
	local rows: { number } = {}
	for _, r in v.rows do
		table.insert(rows, rowHeight(r, D))
	end
	if v.boxed and #rows > 0 then
		table.insert(parts, MoonPaneCompact.stack(rows, gap) + 2 * gap)
	else
		for _, h in rows do
			table.insert(parts, h)
		end
	end
	local list = v.list
	if list ~= nil and #list.rows > 0 then
		local lines: { number } = {}
		for _ = 1, math.ceil(#list.rows / math.max(1, V.GiftColumns)) do
			table.insert(lines, D.TargetHeight)
		end
		table.insert(parts, MoonPaneCompact.stack(lines, gap))
	end
	return MoonPaneCompact.stack(parts, gap)
end

function MoonPaneCompact.fitPreview(
	h: number,
	below: number,
	bodyH: number,
	phase: MoonPaneRules.Phase,
	gap: number
): number
	if h <= 0 or h + gap + below <= bodyH then
		return h
	end
	if phase == PHASE.Confirm or phase == PHASE.GiftConfirm then
		return 0
	end
	return math.max(0, bodyH - below - gap)
end

function MoonPaneCompact.cellCount(n: number, V: Panel): number
	return math.max(V.CompactActionCells, n)
end

function MoonPaneCompact.part(cellW: number, sizes: PartSizes, part: MoonPaneRules.Row, gap: number): PartFit
	if part.label == nil and part.status == nil then
		return { words = 0, button = cellW, lines = 0, fits = true }
	end
	local most = math.max(1, math.floor(sizes.rowH / sizes.lineH))
	local b = 0
	if #part.buttons > 0 then
		local hi = math.min(sizes.want, cellW)
		b = math.clamp(cellW - gap - sizes.words, math.min(sizes.least, hi), hi)
	end
	local room = math.max(0, cellW - b - (if b > 0 then gap else 0))
	local lines = if room > 0 then math.ceil(sizes.words / room) else math.huge
	return { words = room, button = b, lines = lines, fits = lines <= most }
end

function MoonPaneCompact.cell(n: number, gap: number): (number, number)
	local count = math.max(1, n)
	return 1 / count, -gap * (count - 1) / count
end

return table.freeze(MoonPaneCompact)
