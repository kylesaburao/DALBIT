--!strict
-- GoalsRowText: the words of a GOALS row's right side and a section's heading value, from GoalsConfig.Words. Pure Luau, no
-- Roblox API: the config is passed in (ReplicatedStorage.DalbitGoals.GoalsConfig). ModuleScript at
-- ReplicatedStorage.DalbitPlayer.GoalsRowText.
--   GoalsRowText.count(words, row) -> string    "4 / 8": the count
--   GoalsRowText.points(words, row) -> string   the MOON the goal pays, a MOON amount (AmountRules.amount: +[coin] 20,
--     or Words.Moon's "+20 MOON")
--   GoalsRowText.bonus(words, section) -> string?   "ALL THREE" and the bonus as a MOON amount for a section with an
--     all-done bonus, nil otherwise
local AmountRules = require("./AmountRules")

local PLUS = AmountRules.Sign.Plus -- a reward's sign before its coin (Words.Moon writes it before the figure)

export type Words = {
	Count: string,
	Moon: string,
	Bonus: { [string]: string },
}

local GoalsRowText = {}

function GoalsRowText.count(words: Words, row: { have: number, need: number }): string
	return string.format(words.Count, row.have, row.need)
end

function GoalsRowText.points(words: Words, row: { points: number }): string
	return AmountRules.amount(tostring(row.points), string.format(words.Moon, row.points), PLUS)
end

function GoalsRowText.bonus(words: Words, section: { id: string, bonus: number? }): string?
	local name = words.Bonus[section.id]
	if section.bonus == nil or name == nil then
		return nil
	end
	local bonus = section.bonus :: number
	return name .. " " .. AmountRules.amount(tostring(bonus), string.format(words.Moon, bonus), PLUS)
end

return table.freeze(GoalsRowText)
