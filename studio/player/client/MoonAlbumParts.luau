--!strict
-- The shared HUD components the MOON panel's ALBUM draws with (brief 36 panel 08; brief 61 S6; b3's contract
-- docs/detail-notes/36/hud-components.md), behind one seam so the tab names no component module: a full-width button
-- and the pane's FLIP and HOLD pair (HudChips' Footer kind in a role), the cards' drawn icons (HudIcons: the star mark
-- and the crescent) and a card's ring at a HudNames.State's strength (the ring roles HudChips gives its states).
--   MoonAlbumParts.new(look) -> Parts
--   parts.button(parent, action) -> TextButton
--       a button across its own row of parent, `action.height` tall, in `action.role` and `action.state`
--       (Unavailable takes no taps)
--   parts.pair(parent, first, second) -> (TextButton, TextButton)
--       two buttons in equal halves RowGap apart in one row as tall as the taller, each centred down it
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

-- a button: its words, HudNames.ButtonRole and State, its height (px) and what a tap does
export type Action = {
	words: string,
	role: HudNames.ButtonRole,
	state: HudNames.State,
	height: number,
	onActivated: () -> (),
}

export type Parts = {
	button: (parent: Instance, action: Action) -> TextButton,
	pair: (parent: Instance, first: Action, second: Action) -> (TextButton, TextButton),
	icon: (parent: GuiObject, name: string, size: HudNames.IconSize) -> Frame,
	ring: (card: GuiObject, state: HudNames.State) -> UIStroke,
}

local MIDDLE = 0.5
local STATE, RING = HudNames.State, HudText.RingRole
-- a state's ring role, as HudChips paints a chip's
local RING_ROLE: { [HudNames.State]: string } = table.freeze({
	[STATE.Rest] = RING.Rest,
	[STATE.Lit] = RING.Lit,
	[STATE.Unavailable] = RING.Disabled,
})

function MoonAlbumParts.new(look: Look): Parts
	local parts = {} :: Parts
	local function options(action: Action): HudChips.ChipOptions
		return {
			text = action.words,
			kind = HudNames.ChipKind.Footer,
			role = action.role,
			state = action.state,
			height = action.height,
			onActivated = action.onActivated,
		}
	end
	function parts.button(parent: Instance, action: Action): TextButton
		return HudChips.chip(look.row(parent, action.height), options(action)).root
	end
	function parts.pair(parent: Instance, first: Action, second: Action): (TextButton, TextButton)
		local a, b, row = HudChips.pair(nil, options(first), options(second))
		row.Size = UDim2.new(1, 0, 0, math.max(first.height, second.height))
		for i, chip in { a, b } do
			local at, size = chip.root.Position, chip.root.Size
			chip.root.AnchorPoint = Vector2.new(0, MIDDLE)
			chip.root.Position = UDim2.new(at.X.Scale, at.X.Offset, MIDDLE, 0)
			chip.root.Size = UDim2.new(size.X.Scale, size.X.Offset, 0, if i == 1 then first.height else second.height)
		end
		look.place(row, parent)
		return a.root, b.root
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
