--!strict
-- The shared HUD components the MOON panel's ALBUM draws with (brief 36 panel 08; b3's contract
-- docs/detail-notes/36/hud-components.md), behind one seam so the tab names no component module: HOLD's full-width
-- footer action (HudChips' Footer kind), the cards' drawn icons (HudIcons: the star mark and the crescent) and a
-- card's ring at a HudNames.State's strength (the ring roles HudChips gives its states).
--   MoonAlbumParts.new(look) -> Parts
--   parts.footer(parent, words, state, onActivated) -> TextButton
--       a footer action across its own ChipHeight row of parent, in a HudNames.State (Unavailable takes no taps)
--   parts.icon(parent, name, size) -> Frame
--       a drawn icon (a HudIcons.Name glyph, a HudNames.IconSize) in parent, for its caller to place
--   parts.ring(card, state) -> UIStroke
--       a card's ring in a HudNames.State: Rest, Lit (full) or Unavailable (faint)
-- Names (frozen): MoonAlbumParts.Icon (the HudIcons.Name glyphs the album draws: Star, Moon) and .IconSize (HudNames'
-- sizes: Small, Medium).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonAlbumParts. Mirror of studio/player/client/MoonAlbumParts.luau in
-- the project folder.
local HudChips = require("./HudChips")
local HudIcons = require("./HudIcons")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local MoonLook = require("./MoonLook")

type Look = MoonLook.Look

local MoonAlbumParts = {}

MoonAlbumParts.Icon = table.freeze({ Star = HudIcons.Name.star, Moon = HudIcons.Name.moon })
MoonAlbumParts.IconSize = table.freeze({ Small = HudNames.IconSize.S, Medium = HudNames.IconSize.M })

export type Parts = {
	footer: (parent: Instance, words: string, state: HudNames.State, onActivated: () -> ()) -> TextButton,
	icon: (parent: GuiObject, name: string, size: HudNames.IconSize) -> Frame,
	ring: (card: GuiObject, state: HudNames.State) -> UIStroke,
}

local STATE, RING = HudNames.State, HudText.RingRole
-- a state's ring role, as HudChips paints a chip's
local RING_ROLE: { [HudNames.State]: string } = table.freeze({
	[STATE.Rest] = RING.Rest,
	[STATE.Lit] = RING.Lit,
	[STATE.Unavailable] = RING.Disabled,
})

function MoonAlbumParts.new(look: Look): Parts
	local parts = {} :: Parts
	function parts.footer(parent: Instance, words: string, state: HudNames.State, onActivated: () -> ()): TextButton
		local chip = HudChips.chip(look.row(parent, look.chipH), {
			text = words,
			kind = HudNames.ChipKind.Footer,
			state = state,
			onActivated = onActivated,
		})
		return chip.root
	end
	function parts.icon(parent: GuiObject, name: string, size: HudNames.IconSize): Frame
		return HudIcons.new(parent, name, { size = size })
	end
	function parts.ring(card: GuiObject, state: HudNames.State): UIStroke
		return HudText.ring(card, RING_ROLE[state])
	end
	return parts
end

return table.freeze(MoonAlbumParts)
