--!strict
-- The shared HUD components the MOON panel's ALBUM draws with (brief 36 panel 08; b3's contract
-- docs/detail-notes/36/hud-components.md), behind one seam so the tab never names a component module: HOLD's
-- full-width footer action (HudChips' Footer kind) and the cards' drawn icons (HudIcons: the star mark and the
-- crescent). The stand-in draws the footer as MoonLook's chip and no icons, until b3's modules are on main.
--   MoonAlbumParts.standIn(look) -> Parts
--   parts.footer(parent, words, w, state) -> TextButton
--       a footer action w wide on its own ChipHeight row of parent, in a MoonAlbumFace.Hold state (Unavailable is
--       dimmed; its caller ignores taps on it)
--   parts.icon(parent, name, size) -> GuiObject?
--       a drawn icon (an Icon name, an IconSize name) in parent for its caller to place; nil while none is drawn
-- Names (frozen): MoonAlbumParts.Icon (HudIcons.Name's glyphs the album draws: Star, Moon) and .IconSize
-- (HudNames.IconSize's: Small, Medium).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonAlbumParts. Mirror of studio/player/client/MoonAlbumParts.luau in
-- the project folder.
local HudText = require("./HudText")
local MoonAlbumFace = require("./MoonAlbumFace")
local MoonLook = require("./MoonLook")

type Look = MoonLook.Look

local MoonAlbumParts = {}

MoonAlbumParts.Icon = table.freeze({ Star = "star", Moon = "moon" })
MoonAlbumParts.IconSize = table.freeze({ Small = "S", Medium = "M" })

export type Parts = {
	footer: (parent: Instance, words: string, w: number, state: string) -> TextButton,
	icon: (parent: GuiObject, name: string, size: string) -> GuiObject?,
}

local HOLD, RING = MoonAlbumFace.Hold, HudText.RingRole

-- a Hold state as MoonLook's chip state (its ring role names)
local function chipState(state: string): string
	if state == HOLD.Lit then
		return RING.Lit
	elseif state == HOLD.Rest then
		return RING.Rest
	end
	return RING.Disabled
end

function MoonAlbumParts.standIn(look: Look): Parts
	local parts = {} :: Parts
	function parts.footer(parent: Instance, words: string, w: number, state: string): TextButton
		return look.rightChip(look.row(parent, look.chipH), words, w, chipState(state))
	end
	function parts.icon(_parent: GuiObject, _name: string, _size: string): GuiObject?
		return nil -- HudIcons isn't on main yet: the cards show their words alone
	end
	return parts
end

return table.freeze(MoonAlbumParts)
