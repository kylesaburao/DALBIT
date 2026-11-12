--!strict
-- The house Amount's words (brief 61 items 171 and 179; docs/ui-spec/moonlight-hud/components.md section 2 "Amount"):
-- an AmountSpec (HudTypes) as the words Amount draws. Pure Luau, no Roblox API: HudAmount draws from it and the
-- offline test (studio/player/tests/hud_amount.luau) drives it on Kit.MoonPanel's words.
--   HudAmountRules.figure(value, W) -> string   the number as shown: its size (no sign) with W.Thousands between groups
--       of three digits, from W.FigureCompactFrom in millions by W.FigureCompactFormat (MoonLayout.figure)
--   HudAmountRules.sign(value, sign?) -> string?   the sign before it (AmountRules.Sign): Minus below 0 always, Plus at
--       0 and above when `sign` is true; nil otherwise
--   HudAmountRules.words(spec, W) -> string     the amount's words: Moon a marked amount (AmountRules.amount: the sign,
--       the coin and the figure once Kit.Display.MoonCoinImage is set; until then the sign before W.PriceFormat's
--       words, "MOON 1,240", the word standing where the coin goes); Robux the sign before W.RobuxFormat's words
--       ("R$ 199"), which never take the coin
--   HudAmountRules.action(text, price?, W) -> string   a Button's words: text, then a price (W an ActionWords): Robux
--       as its words by W.RobuxActionFormat ("BUY R$ 199"), MOON as its marked amount by W.SpendActionFormat (Amount
--       draws the coin, then the figure: "UNLOCK", the coin, "2,500"); either alone when the other is missing
--   HudAmountRules.width(spec, W, px, iconShown, measure, D) -> px   the amount's drawn width at text size px, as Amount
--       lays its run out (AmountRules.layout: the coin and the figure while `iconShown`, Kit.Display.MoonCoinImage set;
--       else its words); measure(text, px) a word's width (HudFontMetrics), D Kit.Display's AmountRules.Display
-- `W` is Kit.MoonPanel, as far as these read it (Words). Each word is in its own case; HudText shows it in capitals.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudAmountRules. Mirror of studio/player/client/HudAmountRules.luau in
-- the project folder.
local AmountRules = require("./AmountRules")
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")
local MoonLayout = require("./MoonLayout")

-- Kit.MoonPanel's words an amount reads
export type Words = {
	Thousands: string,
	FigureCompactFrom: number,
	FigureCompactUnit: number,
	FigureCompactFormat: string,
	PriceFormat: string,
	RobuxFormat: string,
}

-- Kit.MoonPanel's words a Button's price reads too
export type ActionWords = Words & { RobuxActionFormat: string, SpendActionFormat: string }

local HudAmountRules = {}

function HudAmountRules.figure(value: number, W: Words): string
	return MoonLayout.figure(math.abs(value), W)
end

function HudAmountRules.sign(value: number, sign: boolean?): string?
	if value < 0 then
		return AmountRules.Sign.Minus
	end
	return if sign == true then AmountRules.Sign.Plus else nil
end

function HudAmountRules.words(spec: HudTypes.AmountSpec, W: Words): string
	local figure = HudAmountRules.figure(spec.value, W)
	local sign = HudAmountRules.sign(spec.value, spec.sign)
	local lead = if sign ~= nil then sign else ""
	if spec.currency == HudNames.Currency.Robux then
		return lead .. string.format(W.RobuxFormat, figure)
	end
	return AmountRules.amount(figure, lead .. string.format(W.PriceFormat, figure), sign)
end

function HudAmountRules.action(text: string, price: HudTypes.AmountSpec?, W: ActionWords): string
	if price == nil then
		return text
	end
	local marked = HudAmountRules.words(price, W)
	local isMoon = price.currency == HudNames.Currency.Moon
	local priced = if isMoon then marked else AmountRules.plain(marked)
	if text == "" then
		return priced
	end
	return string.format(if isMoon then W.SpendActionFormat else W.RobuxActionFormat, text, priced)
end

function HudAmountRules.width(
	spec: HudTypes.AmountSpec,
	W: Words,
	px: number,
	iconShown: boolean,
	measure: (text: string, px: number) -> number,
	D: AmountRules.Display
): number
	local function at(text: string): number
		return measure(text, px)
	end
	return AmountRules.layout(HudAmountRules.words(spec, W), iconShown, at, AmountRules.metrics(px, D)).width
end

return table.freeze(HudAmountRules)
