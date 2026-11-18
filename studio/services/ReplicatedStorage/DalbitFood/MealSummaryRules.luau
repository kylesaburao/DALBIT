--!strict
-- A meal's summary (brief 74 item 13), pure Luau with no Roblox API.
--
--   MealSummaryRules.rows(summary, words, view) -> { Row }   the summary as label and value rows in order (dishes, PERFECT
--       pieces, wraps with new classics marked, toasts, the bond, spills); the Tablet view ends with the player's own MOON
--       earned, the Card view shows the table's totals only (MOON stays private: decision 23). A wrap is one row, its
--       title upper case and marked when it is a new classic; no wraps is one WRAPS row of 0
--   MealSummaryRules.encode(summary, codec) -> string, MealSummaryRules.decode(text, codec) -> Summary?   the shared
--       attribute's JSON (codec the runtime's JSON encoder and decoder). encode never writes moon, since every client
--       reads the attribute; decode gives moon 0 and nil for text that is not a summary
-- Types: Summary, WrapLine, Row, Words, View, Codec. Values: words is Kit.Food.Eat.Summary.Words.
-- ModuleScript at ReplicatedStorage.DalbitFood.MealSummaryRules (the tablet client and the card read it). Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MealSummaryRules.luau.

-- a wrap made at the meal: its title, whether it is a classic and whether it was new to the player
export type WrapLine = { title: string, classic: boolean, new: boolean }
-- the table's totals plus moon, the player's own MOON earned at the meal (tablet only)
export type Summary = {
	dishes: number,
	perfect: number,
	wraps: { WrapLine },
	toasts: number,
	bond: number,
	spills: number,
	moon: number,
}
export type Row = { label: string, value: string }
export type Words = { [string]: string }
export type View = "Tablet" | "Card"
export type Codec = { encode: (value: any) -> string, decode: (text: string) -> any }

local MealSummaryRules = {}

local function row(label: string, value: number | string): Row
	return { label = label, value = tostring(value) }
end

function MealSummaryRules.rows(summary: Summary, words: Words, view: View): { Row }
	local rows: { Row } = {
		row(words.Dishes, summary.dishes),
		row(words.Perfect, summary.perfect),
	}
	if #summary.wraps == 0 then
		table.insert(rows, row(words.Wraps, 0))
	end
	for _, wrap in summary.wraps do
		local title = string.upper(wrap.title)
		if wrap.classic and wrap.new then
			title ..= " " .. words.NewMark
		end
		table.insert(rows, row(words.Wraps, title))
	end
	table.insert(rows, row(words.Toasts, summary.toasts))
	table.insert(rows, row(words.Bond, summary.bond))
	table.insert(rows, row(words.Spills, summary.spills))
	if view == "Tablet" then
		table.insert(rows, row(words.Moon, summary.moon))
	end
	return rows
end

function MealSummaryRules.encode(summary: Summary, codec: Codec): string
	local wraps = {}
	for _, wrap in summary.wraps do
		table.insert(wraps, { title = wrap.title, classic = wrap.classic, new = wrap.new })
	end
	return codec.encode({
		dishes = summary.dishes,
		perfect = summary.perfect,
		wraps = wraps,
		toasts = summary.toasts,
		bond = summary.bond,
		spills = summary.spills,
	})
end

local function count(value: any): number?
	if type(value) == "number" and value == value and value >= 0 then
		return value
	end
	return nil
end

function MealSummaryRules.decode(text: string, codec: Codec): Summary?
	local ok, raw = pcall(codec.decode, text)
	if not ok or type(raw) ~= "table" or type(raw.wraps) ~= "table" then
		return nil
	end
	local dishes, perfect, toasts = count(raw.dishes), count(raw.perfect), count(raw.toasts)
	local spills = count(raw.spills)
	local bond = type(raw.bond) == "number" and raw.bond == raw.bond and raw.bond or nil
	if dishes == nil or perfect == nil or toasts == nil or spills == nil or bond == nil then
		return nil
	end
	local wraps: { WrapLine } = {}
	for _, wrap in raw.wraps do
		if
			type(wrap) ~= "table"
			or type(wrap.title) ~= "string"
			or type(wrap.classic) ~= "boolean"
			or type(wrap.new) ~= "boolean"
		then
			return nil
		end
		table.insert(wraps, { title = wrap.title, classic = wrap.classic, new = wrap.new })
	end
	return {
		dishes = dishes,
		perfect = perfect,
		wraps = wraps,
		toasts = toasts,
		bond = bond,
		spills = spills,
		moon = 0,
	}
end

return MealSummaryRules
