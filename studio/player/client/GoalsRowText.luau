--!strict
-- GoalsRowText: the words and Amounts of a GOALS row's right side and of a section's heading, from GoalsConfig.Words.
-- Pure Luau, no Roblox API: the config is passed in (ReplicatedStorage.DalbitGoals.GoalsConfig). ModuleScript at
-- ReplicatedStorage.DalbitPlayer.GoalsRowText.
--   GoalsRowText.count(words, row) -> string    "4 / 8": the count
--   GoalsRowText.reward(row) -> AmountSpec      the MOON the goal pays, a signed MOON Amount on the META tier, never
--     above the goal's words or count (HudAmount draws it: the coin and the figure)
--   GoalsRowText.bonusWords(words, section) -> string?   "ALL THREE": a section's all-done bonus words, nil for a section
--     with no bonus
--   GoalsRowText.bonus(section) -> AmountSpec?   that bonus as a signed MOON Amount on the META tier, nil with none
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")

export type Words = {
	Count: string,
	Moon: string,
	Bonus: { [string]: string },
}

local GoalsRowText = {}

function GoalsRowText.count(words: Words, row: { have: number, need: number }): string
	return string.format(words.Count, row.have, row.need)
end

function GoalsRowText.reward(row: { points: number }): HudTypes.AmountSpec
	return { currency = HudNames.Currency.Moon, value = row.points, tier = HudNames.Tier.Meta, sign = true }
end

function GoalsRowText.bonusWords(words: Words, section: { id: string, bonus: number? }): string?
	if section.bonus == nil then
		return nil
	end
	return words.Bonus[section.id]
end

function GoalsRowText.bonus(section: { bonus: number? }): HudTypes.AmountSpec?
	local bonus = section.bonus
	if bonus == nil then
		return nil
	end
	return {
		currency = HudNames.Currency.Moon,
		value = bonus,
		tier = HudNames.Tier.Meta,
		strength = HudNames.Strength.Rest,
		sign = true,
	}
end

return table.freeze(GoalsRowText)
