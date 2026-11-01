--!strict
-- The offline tests' estimate of a HUD text's one-row width (HudText.width measures it on the client with TextService;
-- offline there is no TextService): the sum of per-character advances of the HUD face at Kit.Display's Label size, in
-- capitals, scaled to the size asked for, times 1 + SLACK. The advances are the ones
-- studio/services/ReplicatedStorage/DalbitFood/tests/menulayout.luau keeps at the Label size (Montserrat Medium's
-- proportions, scaled so its alphabet, digits and punctuation match runs measured in Studio with
-- TextService:GetTextBoundsAsync; that test holds the estimate within SLACK of every measured run). A required module
-- of the tests, not a suite.
--   TextWidth.AT                 the text size (px) the advances are for: Kit.Display.LabelTextSize when they were read
--   TextWidth.SLACK              the estimate's allowance over the sum
--   TextWidth.width(text, px)    the estimate of `text`'s width in capitals at text size `px`; errors naming a character
--                                it has no advance for
local TextWidth = {}

TextWidth.AT = 12
TextWidth.SLACK = 0.02

-- px at AT, by character
local ADVANCE: { [string]: number } = table.freeze({
	["A"] = 7.53,
	["B"] = 7.78,
	["C"] = 7.43,
	["D"] = 8.49,
	["E"] = 6.89,
	["F"] = 6.53,
	["G"] = 7.94,
	["H"] = 8.35,
	["I"] = 3.19,
	["J"] = 5.27,
	["K"] = 7.39,
	["L"] = 6.11,
	["M"] = 9.82,
	["N"] = 8.35,
	["O"] = 8.64,
	["P"] = 7.42,
	["Q"] = 8.64,
	["R"] = 7.47,
	["S"] = 6.38,
	["T"] = 6.03,
	["U"] = 8.13,
	["V"] = 7.32,
	["W"] = 11.58,
	["X"] = 6.92,
	["Y"] = 6.65,
	["Z"] = 6.75,
	["0"] = 6.95,
	["1"] = 3.86,
	["2"] = 5.98,
	["3"] = 5.96,
	["4"] = 6.97,
	["5"] = 5.98,
	["6"] = 6.43,
	["7"] = 6.23,
	["8"] = 6.71,
	["9"] = 6.43,
	["'"] = 2.29,
	["-"] = 4.17,
	[","] = 2.47,
	["/"] = 3.84,
	[":"] = 2.47,
	["|"] = 3.26,
	["."] = 2.47,
	["&"] = 7.47,
	["("] = 3.67,
	[")"] = 3.68,
	["+"] = 6.34,
	["!"] = 2.92,
	["?"] = 6.24,
	["%"] = 9.18,
	[" "] = 3.02,
})

function TextWidth.width(text: string, px: number): number
	local sum = 0
	for _, code in utf8.codes(string.upper(text)) do
		local c = utf8.char(code)
		local advance = ADVANCE[c]
		if advance == nil then
			error("TextWidth: no advance for " .. c, 2)
		end
		sum += advance
	end
	return sum * (1 + TextWidth.SLACK) * px / TextWidth.AT
end

return table.freeze(TextWidth)
