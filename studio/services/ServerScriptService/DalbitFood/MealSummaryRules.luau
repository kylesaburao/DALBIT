--!strict
-- STUB (brief 74 S4): a meal's summary, pure Luau with no Roblox API. Errors "not yet" until S4 builds it.
--
--   MealSummaryRules.rows(summary, words, view) -> { Row }   the summary as label and value rows in order (dishes, PERFECT
--       pieces, wraps with new classics marked, toasts, the bond, spills); the Tablet view ends with the player's own MOON
--       earned, the Card view shows the table's totals only (MOON stays private: decision 23)
--   MealSummaryRules.encode(summary, codec) -> string, MealSummaryRules.decode(text, codec) -> Summary?   the attribute's
--       JSON (codec the runtime's JSON encoder and decoder); nil for text that is not a summary
-- Types: Summary, WrapLine, Row, Words, View, Codec. Values: words is Kit.Food.Eat.Summary.Words.
-- ModuleScript at ServerScriptService.DalbitFood.MealSummaryRules. Mirror of
-- studio/services/ServerScriptService/DalbitFood/MealSummaryRules.luau.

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

function MealSummaryRules.rows(_summary: Summary, _words: Words, _view: View): { Row }
	error("MealSummaryRules.rows: not yet")
end

function MealSummaryRules.encode(_summary: Summary, _codec: Codec): string
	error("MealSummaryRules.encode: not yet")
end

function MealSummaryRules.decode(_text: string, _codec: Codec): Summary?
	error("MealSummaryRules.decode: not yet")
end

return MealSummaryRules
