--!strict
-- MixPanelText: the DJ panel's text rows (MixPanelLayout's Text entries: the panel title, the deck rows' track titles,
-- readouts and words) on the house tiers, and their words fitted to their row. A row's tone (MixPanelNames.Tone) is its
-- tier: Value the Value tier, Label the Meta tier, none the Heading tier (Kit.Display's Tier<Name>Size and Tier<Name>Role
-- give each its text size and role). A label (the Label tone: BPM, TEMPO, SONG) is never cut or stepped down: the layout
-- gives it the width its words need (MixPanelText.rowWidth as the layout's measure), so it shows whole. Any other row's
-- words fit its rect's width at the panel's scale by HudTypeRules.fit (the house fit, never a second cutter): one tier
-- down where its tier has one (Value to Heading), then cut to whole words before HudTypeRules.Ellipsis, so a long track or
-- venue title never overflows its row and the engine never truncates it. Pure Luau, no Roblox API: MixPanelMake makes
-- each row at its tier and MixPanelView fits its words. Offline tests:
-- studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_text.luau (on the layout's rows and the venues' titles).
--   MixPanelText.rowWidth(words, px) -> number   the row width at scale 1 in which `words` (as shown) at text size `px`
--       show whole at every panel scale of 1 or more: their box (HudTypeRules.box over HudFontMetrics) grown by the most
--       a text size rounded up to a whole px adds (one px of text size) and one px more; the layout's measure
--       (MixPanelLayout's input.measure)
--   MixPanelText.new(tones) -> Rows   tones: MixPanelNames.Tone (passed in: this folder's modules reach DalbitMix only
--       in the place)
--   text.tier(tone?) -> HudNames.Tier   a row's tier
--   text.fit(tone?, words, width, scale, pxOf) -> (HudNames.Tier, string)   the tier a row's words show at and the words
--       as shown: `words` in the case they show in, `width` the row's rect width in screen px, `scale` the panel's
--       (MixPanelLayout's result.scale), pxOf(tier) a tier's text size at scale 1; widths HudFontMetrics' at the scale
--       (HudTypeRules.atScale). A label's are its tier and `words` whole
--   text.width(tone?, words, pxOf) -> number   MixPanelText.rowWidth at the row's tier's text size, so a layout that
--       sizes a row to it never cuts its words
-- Types: Tones, PxOf, Rows. ModuleScript at ReplicatedStorage.DalbitPlayer.MixPanelText. Mirror of
-- studio/player/client/MixPanelText.luau in the project folder.
local HudFontMetrics = require("./HudFontMetrics")
local HudNames = require("./HudNames")
local HudTypeRules = require("./HudTypeRules")

local Tier = HudNames.Tier

export type Tones = { Value: string, Label: string }
export type PxOf = (tier: HudNames.Tier) -> number
export type Rows = {
	tier: (tone: string?) -> HudNames.Tier,
	fit: (tone: string?, words: string, width: number, scale: number, pxOf: PxOf) -> (HudNames.Tier, string),
	width: (tone: string?, words: string, pxOf: PxOf) -> number,
}

local MixPanelText = {}

-- at scale s >= 1 the words take ceil(w * ceil(px * s) / px) + 1 <= w * s + w / px + 2 px; this row, scaled by s, is at
-- least (w + 1) * (1 + 1 / px) * s + s, which is more
function MixPanelText.rowWidth(words: string, px: number): number
	return HudTypeRules.box(words, px, HudFontMetrics.width) * (px + 1) / px + 1
end

function MixPanelText.new(tones: Tones): Rows
	local function tier(tone: string?): HudNames.Tier
		if tone == tones.Value then
			return Tier.Value
		elseif tone == tones.Label then
			return Tier.Meta
		end
		return Tier.Heading
	end
	local function fit(tone: string?, words: string, width: number, scale: number, pxOf: PxOf): (HudNames.Tier, string)
		if tone == tones.Label then
			return tier(tone), words
		end
		return HudTypeRules.fit(tier(tone), words, width, HudTypeRules.atScale(HudFontMetrics.width, scale), pxOf)
	end
	local function width(tone: string?, words: string, pxOf: PxOf): number
		return MixPanelText.rowWidth(words, pxOf(tier(tone)))
	end
	return table.freeze({ tier = tier, fit = fit, width = width })
end

return table.freeze(MixPanelText)
