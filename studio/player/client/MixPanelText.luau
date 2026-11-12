--!strict
-- MixPanelText: the DJ panel's text rows (MixPanelLayout's Text entries: the panel title, the deck rows' track titles,
-- readouts and words) on the house tiers, and their words fitted to their row. A row's tone (MixPanelNames.Tone) is its
-- tier: Value the Value tier, Label the Meta tier, none the Heading tier (Kit.Display's Tier<Name>Size and Tier<Name>Role
-- give each its text size and role). A row's words fit its rect's width at the panel's scale by HudTypeRules.fit (the
-- house fit, never a second cutter): one tier down where its tier has one (Value to Heading), then cut to whole words
-- before HudTypeRules.Ellipsis, so a long track or venue title never overflows its row and the engine never truncates
-- it. Pure Luau, no Roblox API: MixPanelMake makes each row at its tier and MixPanelView fits its words. Offline tests:
-- studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_text.luau (on the layout's rows and the venues' titles).
--   MixPanelText.new(tones) -> Text   tones: MixPanelNames.Tone (passed in: this folder's modules reach DalbitMix only
--       in the place)
--   text.tier(tone?) -> HudNames.Tier   a row's tier
--   text.fit(tone?, words, width, scale, pxOf) -> (HudNames.Tier, string)   the tier a row's words show at and the words
--       as shown: `words` in the case they show in, `width` the row's rect width in screen px, `scale` the panel's
--       (MixPanelLayout's result.scale), pxOf(tier) a tier's text size at scale 1; widths HudFontMetrics' at the scale
--       (HudTypeRules.atScale)
-- Types: Tones, PxOf, Text. ModuleScript at ReplicatedStorage.DalbitPlayer.MixPanelText. Mirror of
-- studio/player/client/MixPanelText.luau in the project folder.
local HudFontMetrics = require("./HudFontMetrics")
local HudNames = require("./HudNames")
local HudTypeRules = require("./HudTypeRules")

local Tier = HudNames.Tier

export type Tones = { Value: string, Label: string }
export type PxOf = (tier: HudNames.Tier) -> number
export type Text = {
	tier: (tone: string?) -> HudNames.Tier,
	fit: (tone: string?, words: string, width: number, scale: number, pxOf: PxOf) -> (HudNames.Tier, string),
}

local MixPanelText = {}

function MixPanelText.new(tones: Tones): Text
	local function tier(tone: string?): HudNames.Tier
		if tone == tones.Value then
			return Tier.Value
		elseif tone == tones.Label then
			return Tier.Meta
		end
		return Tier.Heading
	end
	local function fit(tone: string?, words: string, width: number, scale: number, pxOf: PxOf): (HudNames.Tier, string)
		return HudTypeRules.fit(tier(tone), words, width, HudTypeRules.atScale(HudFontMetrics.width, scale), pxOf)
	end
	return table.freeze({ tier = tier, fit = fit })
end

return table.freeze(MixPanelText)
