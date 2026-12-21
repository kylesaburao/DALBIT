--!strict
-- The toast's icon (brief 36 panel 16, docs/ui-spec/moonlight-hud/docs/panels/16-banner-and-toast.md): which words
-- the profile server's Toast RemoteEvent sends take which glyph in their pill. The client gets only the formatted
-- words, so the kind is read back from Kit.Profile's formats: a MOON grant (PointsToast, "+20 MOON MEAL") and a rule's
-- debit (DebitToast, a SPILL's) take no glyph (their MOON's coin is the only icon, amountWords), a gift (GiftToast,
-- "GIFT FROM MINJI") the gift glyph; any other
-- words (the food loop's notices, FoodNotice's Kit.Food.Menu.Notice) match no format and show without an icon.
-- Pure Luau: no Roblox API, values passed in (studio/player/tests/moon_toast.luau).
--   MoonToastRules.Kind.<k>        -- Points, Debit, Gift: the formats a toast's words are read against
--   MoonToastRules.Icon.<i>        -- Gift: the glyph a kind takes (MoonToast maps it to the drawn icon set)
--   MoonToastRules.patterns(F) -> Patterns
--                                  -- F's PointsToast, DebitToast and GiftToast (Kit.Profile's) as whole-words string
--                                  -- patterns: a %d is one or more digits, a %s any words, everything else as written
--   MoonToastRules.kind(words, patterns) -> Kind?   -- the format the words were made from; nil for none
--   MoonToastRules.icon(kind) -> Icon?              -- the kind's glyph; nil for no kind
--   MoonToastRules.iconFor(words, patterns) -> Icon? -- kind then icon, for one toast's words
--   MoonToastRules.amountWords(words, F) -> string  -- a grant's or a debit's words with their MOON as a MOON amount
--                                  -- (AmountRules.amount: the format's words before its %s, "+20 MOON", and its sign
--                                  -- before the %d), the rest after it as written; any other words as they are
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonToastRules. Mirror of studio/player/client/MoonToastRules.luau
-- in the project folder.
local AmountRules = require("./AmountRules")

local MoonToastRules = {}

MoonToastRules.Kind = table.freeze({
	Points = "Points",
	Debit = "Debit",
	Gift = "Gift",
})

MoonToastRules.Icon = table.freeze({
	Gift = "Gift",
})

export type Formats = { PointsToast: string, DebitToast: string, GiftToast: string }
export type Patterns = { { kind: string, pattern: string } }

local KIND = MoonToastRules.Kind
local ICON = MoonToastRules.Icon

-- the icon each kind takes: a gift the gift glyph (a MOON change none: its coin is the only icon)
local ICON_OF: { [string]: string } = table.freeze({
	[KIND.Gift] = ICON.Gift,
})

local ESCAPE = "%"
local FORMAT_MARK = "%"
local DIGITS = "%d+" -- a format's %d: the whole number string.format wrote
local WORDS = ".+" -- a format's %s: a ledger word or a player's name, as typed
local FROM_FORMAT: { [string]: string } = table.freeze({ d = DIGITS, s = WORDS, [FORMAT_MARK] = ESCAPE .. FORMAT_MARK })
-- the characters a string pattern reads as more than themselves
local MAGIC: { [string]: boolean } = table.freeze({
	["^"] = true,
	["$"] = true,
	["("] = true,
	[")"] = true,
	["%"] = true,
	["."] = true,
	["["] = true,
	["]"] = true,
	["*"] = true,
	["+"] = true,
	["-"] = true,
	["?"] = true,
})
local START, FINISH = "^", "$"

-- a string.format format as a pattern matching the whole of what it writes
local function toPattern(format: string): string
	local out = { START }
	local i = 1
	local n = #format
	while i <= n do
		local c = string.sub(format, i, i)
		local spec = if c == FORMAT_MARK then FROM_FORMAT[string.sub(format, i + 1, i + 1)] else nil
		if spec ~= nil then
			table.insert(out, spec)
			i += 2
		else
			table.insert(out, if MAGIC[c] then ESCAPE .. c else c)
			i += 1
		end
	end
	table.insert(out, FINISH)
	return table.concat(out)
end

function MoonToastRules.patterns(F: Formats): Patterns
	return table.freeze({
		table.freeze({ kind = KIND.Points, pattern = toPattern(F.PointsToast) }),
		table.freeze({ kind = KIND.Debit, pattern = toPattern(F.DebitToast) }),
		table.freeze({ kind = KIND.Gift, pattern = toPattern(F.GiftToast) }),
	})
end

function MoonToastRules.kind(words: string, patterns: Patterns): string?
	for _, p in patterns do
		if string.find(words, p.pattern) ~= nil then
			return p.kind
		end
	end
	return nil
end

function MoonToastRules.icon(kind: string?): string?
	if kind == nil then
		return nil
	end
	return ICON_OF[kind]
end

function MoonToastRules.iconFor(words: string, patterns: Patterns): string?
	return MoonToastRules.icon(MoonToastRules.kind(words, patterns))
end

local NUMBER, REST = "%d", "%s" -- a format's figure and its ledger word
local PUNCTUATION, FIGURE, TRIMMED = "%p", "(%d+)", "^(.-)%s*$" -- a sign's characters, a figure, words less end spaces
local ESCAPED = "%%%0" -- a punctuation character as itself in a pattern

-- words written by `format` (a figure, then words after its %s) with the figure's part as a MOON amount; nil when the
-- words aren't the format's
function MoonToastRules.split(words: string, format: string): (string?, string?, string?)
	local figureAt = string.find(format, NUMBER, 1, true)
	local restAt = string.find(format, REST, 1, true)
	if figureAt == nil or restAt == nil or restAt < figureAt then
		return nil, nil, nil
	end
	local head = string.sub(format, 1, restAt - 1)
	local sign = string.sub(format, 1, figureAt - 1)
	local figure = string.match(words, START .. (string.gsub(sign, PUNCTUATION, ESCAPED)) .. FIGURE)
	if figure == nil then
		return nil, nil, nil
	end
	local headWords = string.format(head, tonumber(figure) :: number)
	if string.sub(words, 1, #headWords) ~= headWords then
		return nil, nil, nil
	end
	local amountWords = string.match(headWords, TRIMMED) :: string
	return figure, amountWords, string.sub(words, #amountWords + 1)
end

function MoonToastRules.amountWords(words: string, F: Formats): string
	for _, format in { F.PointsToast, F.DebitToast } do
		local figure, head, tail = MoonToastRules.split(words, format)
		if figure ~= nil and head ~= nil and tail ~= nil then
			local sign = string.sub(format, 1, (string.find(format, NUMBER, 1, true) :: number) - 1)
			return AmountRules.amount(figure, head, if sign ~= "" then sign else nil) .. tail
		end
	end
	return words
end

return table.freeze(MoonToastRules)
