--!strict
-- The compact MOON panel's rooms (README section 30; the boards PhoneItem and Tablet): whether the compact panel's
-- body holds the open item's pane with its slot's heading and a row of its tiles under it (the Tablet board) or the
-- pane alone (a phone). Pure Luau on plain values, no Roblox API, so the offline test
-- (studio/player/tests/moon_pane_compact.luau) drives it. Sizes are device px: the compact panel stands at UIScale 1.
-- `V` is Kit.MoonPanel, `D` Kit.Display, each by name.
--   MoonPaneCompact.Room.<r>    Phone, Tablet: the compact panel's two rooms
--   MoonPaneCompact.paneHeight(V, D) -> px   the Compact item pane's one height (MoonItemPaneRules.height at the TITLE,
--       VALUE and META tiers' sizes): the PhoneItem board's 212
--   MoonPaneCompact.tallFrom(V, D) -> px   the body room from which the panel is the Tablet board's: the Compact item
--       pane, then the slot's heading and one row of tiles under it, RowGap apart
--   MoonPaneCompact.room(bodyH, V, D) -> Room   the room for a compact panel whose body has bodyH to fill
--       (MoonHudState's roomH: the room a Full tab's body takes, whichever tab is shown)
--   MoonPaneCompact.sizing(compact, roomH, open, V, D) -> Sizing?   how SHOP or OWNED sizes the panel now (MoonTabs'
--       opts.now): Content while an item is open alone, in a compact panel's Phone room (the pane with nothing under
--       it: PhoneItem's and PhoneShort's 86 + 212), so the panel is as tall as its pane; nil (the registered Full)
--       otherwise, the Tablet room's open item with its slot under it among them
--   MoonPaneCompact.fit(room, V, D) -> MoonTabFit.Fit   that open item's content: the body's width by paneHeight
--   MoonPaneCompact.redraws(before, after, V, D) -> boolean   whether a new layout calls for the shown tab drawn anew
--       (MoonHud's placeAll): the panel turned wide or compact, or its compact body moved to the other room (a phone
--       turning, a window resized), so an open item lays out in the room it now stands in; a switch of tab never
--       changes the room. Laid: { compact, roomH }
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonPaneCompact. Mirror of studio/player/client/MoonPaneCompact.luau in
-- the project folder.
local HudNames = require("./HudNames")
local MoonItemPaneRules = require("./MoonItemPaneRules")
local MoonLayout = require("./MoonLayout")
local MoonTabFit = require("./MoonTabFit")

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

function MoonPaneCompact.paneHeight(V: Panel, D: Display): number
	local T = HudNames.Tier
	local px: MoonItemPaneRules.TierPx =
		{ title = tierPx(D, T.Title), value = tierPx(D, T.Value), meta = tierPx(D, T.Meta) }
	return MoonItemPaneRules.height(HudNames.PaneLayout.Compact, px, D, V)
end

function MoonPaneCompact.tallFrom(V: Panel, D: Display): number
	return MoonPaneCompact.paneHeight(V, D) + D.RowGap + D.ListLineHeight + D.RowGap + V.CompactCardHeight
end

function MoonPaneCompact.room(bodyH: number, V: Panel, D: Display): Room
	return if bodyH >= MoonPaneCompact.tallFrom(V, D) then Room.Tablet else Room.Phone
end

function MoonPaneCompact.sizing(
	compact: boolean,
	roomH: number,
	open: boolean,
	V: Panel,
	D: Display
): MoonLayout.Sizing?
	if compact and open and MoonPaneCompact.room(roomH, V, D) == Room.Phone then
		return MoonLayout.Sizing.Content
	end
	return nil
end

function MoonPaneCompact.fit(room: MoonTabFit.Room, V: Panel, D: Display): MoonTabFit.Fit
	return { width = room.width, height = MoonPaneCompact.paneHeight(V, D), scrolls = false }
end

function MoonPaneCompact.redraws(before: Laid, after: Laid, V: Panel, D: Display): boolean
	if before.compact ~= after.compact then
		return true
	end
	return after.compact and MoonPaneCompact.room(before.roomH, V, D) ~= MoonPaneCompact.room(after.roomH, V, D)
end

return table.freeze(MoonPaneCompact)
