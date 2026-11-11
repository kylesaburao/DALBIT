--!strict
-- GoalsRowText: the words of a GOALS row's right side and a section's heading value, from GoalsConfig.Words. Pure Luau, no
-- Roblox API: the config is passed in (ReplicatedStorage.DalbitGoals.GoalsConfig). ModuleScript at
-- ReplicatedStorage.DalbitPlayer.GoalsRowText.
--   GoalsRowText.value(words, row) -> string    "4 / 8  +20 MOON": the count, then the MOON the goal pays
--   GoalsRowText.bonus(words, section) -> string?   "ALL THREE +20 MOON" for a section with an all-done bonus, nil otherwise
export type Words = {
	Count: string,
	Moon: string,
	ValueJoin: string,
	Bonus: { [string]: string },
}

local GoalsRowText = {}

function GoalsRowText.value(words: Words, row: { have: number, need: number, points: number }): string
	return string.format(words.Count, row.have, row.need) .. words.ValueJoin .. string.format(words.Moon, row.points)
end

function GoalsRowText.bonus(words: Words, section: { id: string, bonus: number? }): string?
	local name = words.Bonus[section.id]
	if section.bonus == nil or name == nil then
		return nil
	end
	return name .. " " .. string.format(words.Moon, section.bonus)
end

return table.freeze(GoalsRowText)
