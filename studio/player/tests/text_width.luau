--!strict
-- The offline tests' width of a HUD text on one row (HudText.width measures it on the client with TextService; offline
-- there is no TextService): the HUD face's measured advances (studio/player/client/HudFontMetrics.luau, the one owner
-- of them, read in Studio with TextService:GetTextBoundsAsync) summed over the text in capitals at the size asked
-- for, times 1 + SLACK. A required module of the tests, not a suite.
--   TextWidth.AT                 a text size (px) with a measured row: HudFontMetrics' Label size
--   TextWidth.SLACK              the allowance over the sum: the advances are per character to one decimal and hold no
--                                pair kerning, and no Studio read of whole runs has checked the sum against them yet
--   TextWidth.width(text, px)    `text`'s width in capitals at text size `px`; errors naming a character the measured
--                                rows don't hold (a test's words are printable ASCII)
local HudFontMetrics = require("../client/HudFontMetrics")

local TextWidth = {}

TextWidth.AT = HudFontMetrics.Key.Sizes.Label
TextWidth.SLACK = 0.02

function TextWidth.width(text: string, px: number): number
	local up = string.upper(text)
	for _, code in utf8.codes(up) do
		if code < HudFontMetrics.FIRST or code > HudFontMetrics.LAST then
			error("TextWidth: no advance for " .. utf8.char(code), 2)
		end
	end
	return HudFontMetrics.width(up, px) * (1 + TextWidth.SLACK)
end

return table.freeze(TextWidth)
