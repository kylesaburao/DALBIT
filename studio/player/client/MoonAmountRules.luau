--!strict
-- A MOON amount's words and layout (brief 61 item 171; README section 30): every amount of the currency shows the coin
-- with a crescent before its number ([coin] 200, +[coin] 20) once Kit.Display.AmountIcon holds the upload's id, and
-- its words with MOON written out until then ("MOON 200", "+20 MOON"), exactly as each screen words it. Pure Luau, no
-- Roblox API: MoonAmount draws from it and the offline test (studio/player/tests/moon_amount.luau) drives it.
-- An amount travels inside a screen's words as one marked run that carries both of its forms, so the rules that word a
-- screen (MoonRules, MoonPaneView, GoalsRowText, the toast) stay plain strings and only MoonAmount reads the marks:
--   MoonAmountRules.amount(number, words, sign?) -> string   the marked amount: `number` its figure as shown ("1,240"),
--       `words` the whole amount as the screen words it without the coin ("MOON 1,240", "+20 MOON", or the figure
--       alone where the screen writes no MOON), `sign` the figure's sign shown before the coin ("+", "-"; none by default)
--   MoonAmountRules.has(text) -> boolean      whether text holds a marked amount
--   MoonAmountRules.plain(text) -> string     text with each amount as its words (the word form, and what a measure or
--       a width estimate reads)
--   MoonAmountRules.pieces(text) -> { Piece } text in the coin's form: its words as Text pieces with no space at
--       either end, a Space piece for each run of spaces between words, and each amount as its sign (Text), the coin
--       (Icon), an IconGap and its figure (Text)
--   MoonAmountRules.metrics(px, D) -> Metrics  at text size px (Kit.Display's HudFontCapHeight, HudFontDescent,
--       HudFontSpace and AmountIconGap, read by name): icon (the coin's side, the capital height, whole px), top (its
--       top under the top of a line px tall, so its foot stands on the baseline), space (a space's px) and gap (the
--       coin to its figure)
--   MoonAmountRules.layout(text, iconShown, measure, m) -> Layout   the one claim of an amount's screen space: each
--       item's left x and width, and the whole run's width and height (m's line). iconShown false (no id yet) or text
--       without an amount: one Text item of plain(text). measure(words) is a Text piece's px width at m's size.
-- Each `words` and figure is in the screen's own case; HudText shows them in capitals.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonAmountRules. Mirror of studio/player/client/MoonAmountRules.luau
-- in the project folder.
local MoonAmountRules = {}

-- the marks round an amount and between its parts (control characters no screen's words hold)
local OPEN, SPLIT, CLOSE = "\1", "\2", "\3"
local RUN = OPEN .. "([^\1\2\3]*)" .. SPLIT .. "([^\1\2\3]*)" .. SPLIT .. "([^\1\2\3]*)" .. CLOSE

MoonAmountRules.Kind = table.freeze({
	Text = "Text",
	Space = "Space",
	Icon = "Icon",
	IconGap = "IconGap",
})
local KIND = MoonAmountRules.Kind

export type Kind = "Text" | "Space" | "Icon" | "IconGap"
export type Piece = { kind: Kind, text: string?, count: number? }
export type Metrics = { px: number, icon: number, top: number, space: number, gap: number }
export type Item = { kind: Kind, text: string?, x: number, w: number }
export type Layout = { items: { Item }, width: number, height: number }
-- Kit.Display, as far as the metrics read it
export type Display = {
	HudFontCapHeight: number,
	HudFontDescent: number,
	HudFontSpace: number,
	AmountIconGap: number,
}

function MoonAmountRules.amount(number: string, words: string, sign: string?): string
	return OPEN .. words .. SPLIT .. (if sign ~= nil then sign else "") .. SPLIT .. number .. CLOSE
end

function MoonAmountRules.has(text: string): boolean
	return string.find(text, RUN) ~= nil
end

function MoonAmountRules.plain(text: string): string
	return (string.gsub(text, RUN, "%1"))
end

-- words as Text and Space pieces: each run of spaces one Space piece of its count
local function addWords(out: { Piece }, words: string)
	local at = 1
	while at <= #words do
		local s, e = string.find(words, " +", at)
		if s == nil or e == nil then
			table.insert(out, { kind = KIND.Text :: Kind, text = string.sub(words, at) })
			return
		end
		if s > at then
			table.insert(out, { kind = KIND.Text :: Kind, text = string.sub(words, at, s - 1) })
		end
		table.insert(out, { kind = KIND.Space :: Kind, count = e - s + 1 })
		at = e + 1
	end
end

function MoonAmountRules.pieces(text: string): { Piece }
	local out: { Piece } = {}
	local at = 1
	while true do
		local s, e, _, sign, number = string.find(text, RUN, at)
		if s == nil or e == nil then
			addWords(out, string.sub(text, at))
			return out
		end
		addWords(out, string.sub(text, at, s - 1))
		if sign ~= "" then
			table.insert(out, { kind = KIND.Text :: Kind, text = sign })
		end
		table.insert(out, { kind = KIND.Icon :: Kind })
		table.insert(out, { kind = KIND.IconGap :: Kind })
		table.insert(out, { kind = KIND.Text :: Kind, text = number })
		at = e + 1
	end
end

function MoonAmountRules.metrics(px: number, D: Display): Metrics
	local icon = math.max(1, math.round(D.HudFontCapHeight * px))
	return {
		px = px,
		icon = icon,
		top = math.round((1 - D.HudFontDescent) * px) - icon,
		space = D.HudFontSpace * px,
		gap = D.AmountIconGap * px,
	}
end

local function widthOf(p: Piece, measure: (string) -> number, m: Metrics): number
	if p.kind == KIND.Text then
		return measure(p.text :: string)
	elseif p.kind == KIND.Space then
		return m.space * (p.count :: number)
	elseif p.kind == KIND.Icon then
		return m.icon
	end
	return m.gap
end

function MoonAmountRules.layout(text: string, iconShown: boolean, measure: (string) -> number, m: Metrics): Layout
	local pieces: { Piece } = if iconShown and MoonAmountRules.has(text)
		then MoonAmountRules.pieces(text)
		else { { kind = KIND.Text :: Kind, text = MoonAmountRules.plain(text) } }
	local items: { Item } = {}
	local x = 0
	for _, p in pieces do
		local w = widthOf(p, measure, m)
		table.insert(items, { kind = p.kind, text = p.text, x = x, w = w })
		x += w
	end
	return { items = items, width = math.ceil(x), height = m.px }
end

return table.freeze(MoonAmountRules)
