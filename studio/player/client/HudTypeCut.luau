--!strict
-- HudTypeCut: one line of text in a width, as it shows (brief 61 item 186.3: a text steps down one tier before it cuts).
-- Its tier is HudTypeRules.fit's; where its words still don't fit there, they are cut at their end before Ellipsis, so
-- the cut words and the ellipsis fit by the measure given (HudFontMetrics.width on the words in the case they show in).
-- The words a label is given then fit it whole, so its TextFits holds, which the engine's own TextTruncate leaves false
-- (the HUD overlap gate's TextOverflow). Pure Luau, no Roblox API. Offline tests: studio/player/tests/hud_type_cut.luau.
--   HudTypeCut.Ellipsis   the mark a cut text ends in (three full stops, inside HudFontMetrics' measured characters)
--   HudTypeCut.atScale(widthOf, scale) -> widthOf   a text's width as shown at the HUD scale `scale`: its width at the
--       text size scaled and rounded up to a whole px, so a rounded size never overruns the width
--   HudTypeCut.cut(words, width, widthOf, px) -> string   `words` whole when they fit `width` at text size `px`, else the
--       longest start of them (whole characters, its trailing spaces dropped) with Ellipsis after it that fits; "" when
--       not even Ellipsis fits
--   HudTypeCut.fit(tier, words, width, widthOf, pxOf) -> (HudNames.Tier, string)   the tier HudTypeRules.fit gives
--       `words` in `width` and the words cut to fit at that tier's size (pxOf(tier))
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudTypeCut. Mirror of studio/player/client/HudTypeCut.luau in the
-- project folder.
local HudNames = require("./HudNames")
local HudTypeRules = require("./HudTypeRules")

export type WidthOf = (text: string, px: number) -> number

local ELLIPSIS = "..."
local TRAILING_SPACE = "%s+$"

local HudTypeCut = {}

HudTypeCut.Ellipsis = ELLIPSIS

function HudTypeCut.atScale(widthOf: WidthOf, scale: number): WidthOf
	return function(text: string, px: number): number
		return widthOf(text, px) * math.ceil(px * scale) / px
	end
end

-- the byte index each character of `words` ends at, in order (bytes when `words` is not valid UTF-8)
local function ends(words: string): { number }
	local out: { number } = {}
	if utf8.len(words) == nil then
		for i = 1, #words do
			table.insert(out, i)
		end
		return out
	end
	for at in utf8.codes(words) do
		if at > 1 then
			table.insert(out, at - 1)
		end
	end
	table.insert(out, #words)
	return out
end

-- the first `count` characters' start of `words` with Ellipsis after it, its trailing spaces dropped
local function cutAt(words: string, stops: { number }, count: number): string
	local start = if count > 0 then string.sub(words, 1, stops[count]) else ""
	return (string.gsub(start, TRAILING_SPACE, "")) .. ELLIPSIS
end

function HudTypeCut.cut(words: string, width: number, widthOf: WidthOf, px: number): string
	if widthOf(words, px) <= width then
		return words
	end
	if widthOf(ELLIPSIS, px) > width then
		return ""
	end
	-- the longest start that fits: widths grow with each character, so a binary search over the character count
	local stops = ends(words)
	local low, high = 0, #stops - 1
	while low < high do
		local mid = (low + high + 1) // 2
		if widthOf(cutAt(words, stops, mid), px) <= width then
			low = mid
		else
			high = mid - 1
		end
	end
	return cutAt(words, stops, low)
end

function HudTypeCut.fit(
	tier: HudNames.Tier,
	words: string,
	width: number,
	widthOf: WidthOf,
	pxOf: (tier: HudNames.Tier) -> number
): (HudNames.Tier, string)
	local shown = HudTypeRules.fit(tier, words, width, widthOf, pxOf)
	return shown, HudTypeCut.cut(words, width, widthOf, pxOf(shown))
end

return table.freeze(HudTypeCut)
