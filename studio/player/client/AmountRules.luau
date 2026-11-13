--!strict
-- A MOON amount's words and layout (brief 61 item 171; README section 30): every amount of the currency shows the coin
-- with a crescent before its number ([coin] 200, [coin] +20, the boards' order) once Kit.Display.MoonCoinImage holds the upload's id, and
-- its words with MOON written out until then ("MOON 200", "+20 MOON"), exactly as each screen words it. Pure Luau, no
-- Roblox API: Amount draws from it and the offline test (studio/player/tests/amount.luau) drives it.
-- An amount travels inside a screen's words as one marked run that carries both of its forms, so the rules that word a
-- screen (MoonRules, GoalsRowText, the toast) stay plain strings and only Amount reads the marks:
--   AmountRules.amount(number, words, sign?) -> string   the marked amount: `number` its figure as shown ("1,240"),
--       `words` the whole amount as the screen words it without the coin ("MOON 1,240", "+20 MOON", or the figure
--       alone where the screen writes no MOON), `sign` the figure's sign, shown after the coin and before the figure
--       (AmountRules.Sign: Plus "+", Minus "-"; none by default)
--   AmountRules.has(text) -> boolean      whether text holds a marked amount
--   AmountRules.plain(text) -> string     text with each amount as its words (the word form, and what a measure or
--       a width estimate reads)
--   AmountRules.pieces(text) -> { Piece } text in the coin's form: its words as Word pieces with no space at
--       either end, a Space piece for each run of spaces between words, and each amount as the coin (Icon), an IconGap
--       and its signed figure (one Word: the sign, then the figure)
--   AmountRules.metrics(px, D) -> Metrics  at text size px (Kit.Display's HudFontCapHeight, HudFontDescent,
--       HudFontSpace, TightGap and CoinMin, read by name): icon (the coin's side, the capital height in whole px and
--       never under CoinMin), top (its top under the top of a line px tall, so its foot stands on the baseline), space
--       (a space's px) and gap (TightGap: the coin to its figure)
--   AmountRules.layout(text, iconShown, measure, m) -> Layout   the one claim of an amount's screen space: each
--       item's left x and width, and the whole run's width and height (m's line). iconShown false (no id yet) or text
--       without an amount: one Word item of plain(text). measure(words) is a Word piece's px width at m's size; a Word's
--       box is that width in the house's whole-px rule (HudTypeRules.boxOf), so the engine's text always fits its box
--   AmountRules.Kind.<k>, AmountRules.Sign.<s>   a piece's kinds (Word, Space, Icon, IconGap) and an amount's signs
-- Each `words` and figure is in the screen's own case; HudText shows them in capitals.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.AmountRules. Mirror of studio/player/client/AmountRules.luau
-- in the project folder.
local HudTypeRules = require("./HudTypeRules")

local AmountRules = {}

-- the marks round an amount and between its parts (control characters no screen's words hold)
local OPEN, SPLIT, CLOSE = "\1", "\2", "\3"
local RUN = OPEN .. "([^\1\2\3]*)" .. SPLIT .. "([^\1\2\3]*)" .. SPLIT .. "([^\1\2\3]*)" .. CLOSE

AmountRules.Kind = table.freeze({
	Word = "Word",
	Space = "Space",
	Icon = "Icon",
	IconGap = "IconGap",
})
local KIND = AmountRules.Kind

-- an amount's signs, shown before its coin (a gain, a debit)
AmountRules.Sign = table.freeze({ Plus = "+", Minus = "-" })

export type Kind = "Word" | "Space" | "Icon" | "IconGap"
export type Piece = { kind: Kind, text: string?, count: number? }
export type Metrics = { px: number, icon: number, top: number, space: number, gap: number }
export type Item = { kind: Kind, text: string?, x: number, w: number }
export type Layout = { items: { Item }, width: number, height: number }
-- Kit.Display, as far as the metrics read it
export type Display = {
	HudFontCapHeight: number,
	HudFontDescent: number,
	HudFontSpace: number,
	TightGap: number,
	CoinMin: number,
}

function AmountRules.amount(number: string, words: string, sign: string?): string
	return OPEN .. words .. SPLIT .. (if sign ~= nil then sign else "") .. SPLIT .. number .. CLOSE
end

function AmountRules.has(text: string): boolean
	return string.find(text, RUN) ~= nil
end

function AmountRules.plain(text: string): string
	return (string.gsub(text, RUN, "%1"))
end

-- words as Word and Space pieces: each run of spaces one Space piece of its count
local function addWords(out: { Piece }, words: string)
	local at = 1
	while at <= #words do
		local s, e = string.find(words, " +", at)
		if s == nil or e == nil then
			table.insert(out, { kind = KIND.Word :: Kind, text = string.sub(words, at) })
			return
		end
		if s > at then
			table.insert(out, { kind = KIND.Word :: Kind, text = string.sub(words, at, s - 1) })
		end
		table.insert(out, { kind = KIND.Space :: Kind, count = e - s + 1 })
		at = e + 1
	end
end

function AmountRules.pieces(text: string): { Piece }
	local out: { Piece } = {}
	local at = 1
	while true do
		local s, e, _, sign, number = string.find(text, RUN, at)
		if s == nil or e == nil then
			addWords(out, string.sub(text, at))
			return out
		end
		addWords(out, string.sub(text, at, s - 1))
		table.insert(out, { kind = KIND.Icon :: Kind })
		table.insert(out, { kind = KIND.IconGap :: Kind })
		table.insert(out, { kind = KIND.Word :: Kind, text = sign .. number })
		at = e + 1
	end
end

function AmountRules.metrics(px: number, D: Display): Metrics
	local icon = math.max(D.CoinMin, math.round(D.HudFontCapHeight * px))
	return {
		px = px,
		icon = icon,
		top = math.round((1 - D.HudFontDescent) * px) - icon,
		space = D.HudFontSpace * px,
		gap = D.TightGap,
	}
end

local function widthOf(p: Piece, measure: (string) -> number, m: Metrics): number
	if p.kind == KIND.Word then
		return HudTypeRules.boxOf(measure(p.text :: string))
	elseif p.kind == KIND.Space then
		return m.space * (p.count :: number)
	elseif p.kind == KIND.Icon then
		return m.icon
	end
	return m.gap
end

function AmountRules.layout(text: string, iconShown: boolean, measure: (string) -> number, m: Metrics): Layout
	local pieces: { Piece } = if iconShown and AmountRules.has(text)
		then AmountRules.pieces(text)
		else { { kind = KIND.Word :: Kind, text = AmountRules.plain(text) } }
	local items: { Item } = {}
	local x = 0
	for _, p in pieces do
		local w = widthOf(p, measure, m)
		table.insert(items, { kind = p.kind, text = p.text, x = x, w = w })
		x += w
	end
	return { items = items, width = math.ceil(x), height = m.px }
end

return table.freeze(AmountRules)
