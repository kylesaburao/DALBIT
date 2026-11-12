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
--   MoonPaneCompact.stack(heights, gap) -> px   rows `heights` tall stacked gap apart
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonPaneCompact. Mirror of studio/player/client/MoonPaneCompact.luau in
-- the project folder.
local MoonPaneRules = require("./MoonPaneRules")

export type Room = "Phone" | "Tablet"

-- Kit.MoonPanel, as far as the sizes read it
export type Panel = {
	PhonePreviewHeight: number,
	PhoneConfirmPreviewHeight: number,
	PhoneGiftConfirmPreviewHeight: number,
	TabletPreviewHeight: number,
	StorePreviewHeight: number,
	CompactItemRowHeight: number,
	CompactCardHeight: number,
}
-- Kit.Display, as far as the sizes read it
export type Display = { RowGap: number, LabelHeight: number, MainButtonHeight: number }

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

function MoonPaneCompact.cell(n: number, gap: number): (number, number)
	local count = math.max(1, n)
	return 1 / count, -gap * (count - 1) / count
end

return table.freeze(MoonPaneCompact)
