--!strict
-- The compact MOON panel's rooms (README section 30; the boards PhoneItem and Tablet): whether the compact panel's
-- body holds the open item's pane with its slot's heading and a row of its tiles under it (the Tablet board) or the
-- pane alone (a phone). Pure Luau on plain values, no Roblox API, so the offline test
-- (studio/player/tests/moon_pane_compact.luau) drives it. Sizes are device px: the compact panel stands at UIScale 1.
-- `V` is Kit.MoonPanel, `D` Kit.Display, each by name.
--   MoonPaneCompact.Room.<r>    Phone, Tablet: the compact panel's two rooms
--   MoonPaneCompact.tallFrom(V, D) -> px   the body room from which the panel is the Tablet board's: the Compact item
--       pane (MoonItemPaneRules.height), then the slot's heading and one row of tiles under it, RowGap apart
--   MoonPaneCompact.room(bodyH, V, D) -> Room   the room for a compact panel whose body has bodyH to fill
--       (MoonHudState's roomH: the room a Full tab's body takes, whichever tab is shown)
--   MoonPaneCompact.redraws(before, after, V, D) -> boolean   whether a new layout calls for the shown tab drawn anew
--       (MoonHud's placeAll): the panel turned wide or compact, or its compact body moved to the other room (a phone
--       turning, a window resized), so an open item lays out in the room it now stands in; a switch of tab never
--       changes the room. Laid: { compact, roomH }
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonPaneCompact. Mirror of studio/player/client/MoonPaneCompact.luau in
-- the project folder.
local HudNames = require("./HudNames")
local MoonItemPaneRules = require("./MoonItemPaneRules")

export type Room = "Phone" | "Tablet"
-- a layout as the rooms read it: whether the panel is compact, and its body's whole room (MoonHudState's roomH)
export type Laid = { compact: boolean, roomH: number }

-- Kit.MoonPanel, as far as the rooms read it
export type Panel = { CompactCardHeight: number, ItemPreviewHeight: number, ItemStackSlots: number }
-- Kit.Display, as far as the rooms read it (and its tiers' sizes by name)
export type Display = MoonItemPaneRules.Sizes & { ListLineHeight: number, [string]: any }

local Room: { Phone: Room, Tablet: Room } = table.freeze({ Phone = "Phone" :: Room, Tablet = "Tablet" :: Room })
-- a tier's text size: Kit.Display's Tier<Name>Size names its <Size>TextSize
local SIZE = table.freeze({ Prefix = "Tier", Suffix = "Size", Px = "TextSize" })

local MoonPaneCompact = {}
MoonPaneCompact.Room = Room

local function tierPx(D: Display, tier: HudNames.Tier): number
	return D[D[SIZE.Prefix .. tier .. SIZE.Suffix] .. SIZE.Px]
end

function MoonPaneCompact.tallFrom(V: Panel, D: Display): number
	local T = HudNames.Tier
	local px: MoonItemPaneRules.TierPx =
		{ title = tierPx(D, T.Title), value = tierPx(D, T.Value), meta = tierPx(D, T.Meta) }
	local pane = MoonItemPaneRules.height(HudNames.PaneLayout.Compact, px, D, V)
	return pane + D.RowGap + D.ListLineHeight + D.RowGap + V.CompactCardHeight
end

function MoonPaneCompact.room(bodyH: number, V: Panel, D: Display): Room
	return if bodyH >= MoonPaneCompact.tallFrom(V, D) then Room.Tablet else Room.Phone
end

function MoonPaneCompact.redraws(before: Laid, after: Laid, V: Panel, D: Display): boolean
	if before.compact ~= after.compact then
		return true
	end
	return after.compact and MoonPaneCompact.room(before.roomH, V, D) ~= MoonPaneCompact.room(after.roomH, V, D)
end

return table.freeze(MoonPaneCompact)
