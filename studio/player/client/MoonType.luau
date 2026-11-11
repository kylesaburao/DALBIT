--!strict
-- The MOON panel's text tiers (brief 61 item 124; the boards' note n1 "Text tiers"): the only text looks the panel
-- uses, each a HudText size and role. Pure Luau, no Roblox API: MoonLook.text draws a tier through HudText, and the
-- offline tests drive the table (studio/player/tests/moon_parts.luau). Roblox text has no letter-spacing, so the tiers
-- differ by size, role and strength only (brief 61 item 136).
--   MoonType.Tier.<t>        Figure (the balance), Price (the pane's price), Item (item and pane names, card and tile
--                            names, question lines, button labels), Title (section titles), Tag (tags, counts and
--                            status words; the caller right-aligns them), Value (values; a card's or tile's price at
--                            Rest), Body (labels, descriptions, hints)
--   MoonType.Strength.<s>    Full (the tier's own role), Rest (a Primary tier at 55%: a row's label, a card's price),
--                            Dim (a dimmed name or price, the Disabled role)
--   MoonType.look(tier, strength?) -> Look   { size: HudNames.TextSizeName, role: HudNames.TextRole }: Figure Title size,
--                            Price Message, Item Chip, Title, Tag, Value and Body Label; Figure, Price, Item, Title and
--                            Value Primary, Tag and Body Secondary; Rest takes Primary to Secondary, Dim any tier to
--                            Disabled. An unknown tier or strength is the caller's error and raises
--   MoonType.figureScale(D, V) -> number   the figure's scale on a compact panel (UIScale 1, device px): Kit.MoonPanel's
--                            CompactFigureSize over Kit.Display's TitleTextSize, for HudText.scale
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonType. Mirror of studio/player/client/MoonType.luau in the project
-- folder.
local HudNames = require("./HudNames")

export type Tier = "Figure" | "Price" | "Item" | "Title" | "Tag" | "Value" | "Body"
export type Strength = "Full" | "Rest" | "Dim"
export type Look = { size: HudNames.TextSizeName, role: HudNames.TextRole }

-- Kit.Display and Kit.MoonPanel, as far as the figure's scale reads them
export type Display = { TitleTextSize: number }
export type Panel = { CompactFigureSize: number }

local Tier: {
	Figure: Tier,
	Price: Tier,
	Item: Tier,
	Title: Tier,
	Tag: Tier,
	Value: Tier,
	Body: Tier,
} =
	table.freeze({
		Figure = "Figure" :: Tier,
		Price = "Price" :: Tier,
		Item = "Item" :: Tier,
		Title = "Title" :: Tier,
		Tag = "Tag" :: Tier,
		Value = "Value" :: Tier,
		Body = "Body" :: Tier,
	})

local Strength: { Full: Strength, Rest: Strength, Dim: Strength } = table.freeze({
	Full = "Full" :: Strength,
	Rest = "Rest" :: Strength,
	Dim = "Dim" :: Strength,
})

local SIZE, ROLE = HudNames.TextSizeName, HudNames.TextRole

-- each tier at its Full strength
local TIERS: { [Tier]: Look } = table.freeze({
	[Tier.Figure] = table.freeze({ size = SIZE.Title, role = ROLE.Primary }),
	[Tier.Price] = table.freeze({ size = SIZE.Message, role = ROLE.Primary }),
	[Tier.Item] = table.freeze({ size = SIZE.Chip, role = ROLE.Primary }),
	[Tier.Title] = table.freeze({ size = SIZE.Label, role = ROLE.Primary }),
	[Tier.Tag] = table.freeze({ size = SIZE.Label, role = ROLE.Secondary }),
	[Tier.Value] = table.freeze({ size = SIZE.Label, role = ROLE.Primary }),
	[Tier.Body] = table.freeze({ size = SIZE.Label, role = ROLE.Secondary }),
})

local MoonType = {}

MoonType.Tier = Tier
MoonType.Strength = Strength

function MoonType.look(tier: Tier, strength: Strength?): Look
	local full = TIERS[tier]
	if full == nil then
		error("MoonType.look: no tier " .. tostring(tier), 2)
	end
	local s: Strength = if strength ~= nil then strength else Strength.Full
	if s == Strength.Full then
		return full
	elseif s == Strength.Rest then
		return { size = full.size, role = ROLE.Secondary }
	elseif s == Strength.Dim then
		return { size = full.size, role = ROLE.Disabled }
	end
	error("MoonType.look: no strength " .. tostring(strength), 2)
end

function MoonType.figureScale(D: Display, V: Panel): number
	return V.CompactFigureSize / D.TitleTextSize
end

return table.freeze(MoonType)
