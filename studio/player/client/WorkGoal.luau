--!strict
-- WorkGoal: the goal line the ON SHIFT pill shows with the role (brief 61 item 35's last point): the player attribute
-- GoalsWork that the goals system sets for the player's current work goal, nothing when it is empty. The attribute's name
-- belongs to the goals system's names module (ReplicatedStorage.DalbitGoals), which is not in the game yet, so
-- WorkGoal.attribute is the one place to wire it and reads nothing until then. Pure Luau with no Roblox API: WorkHud
-- watches the attribute it names. Offline test: tests/work.luau.
--
--   WorkGoal.attribute() -> string?     the attribute's name, nil until the goals' names module is wired here
--   WorkGoal.words(raw) -> string?      the attribute's value as the pill's words: text that is not empty, else nil
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkGoal. Mirror of studio/player/client/WorkGoal.luau in the project folder.
local WorkGoal = {}

function WorkGoal.attribute(): string?
	return nil
end

function WorkGoal.words(raw: unknown): string?
	if type(raw) == "string" and raw ~= "" then
		return raw
	end
	return nil
end

return table.freeze(WorkGoal)
