--!strict
-- WorkGoal: the goal line the ON SHIFT pill shows with the role (brief 61 item 35's last point): the player attribute
-- the goals system sets for the player's current work goal (GoalsNames.Attr.Work), nothing when it is empty. Pure Luau
-- with no Roblox API: the caller passes in GoalsNames (ReplicatedStorage.DalbitGoals.GoalsNames, a sibling system that
-- the offline runner cannot reach by a relative path), and WorkHud watches the attribute named. Offline test: tests/work.luau.
--
--   WorkGoal.attribute(names) -> string  the attribute's name, names.Attr.Work
--   WorkGoal.words(raw) -> string?       the attribute's value as the pill's words: text that is not empty, else nil
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkGoal. Mirror of studio/player/client/WorkGoal.luau in the project folder.
--
export type GoalsAttrNames = { Attr: { Work: string } }

local WorkGoal = {}

function WorkGoal.attribute(names: GoalsAttrNames): string
	return names.Attr.Work
end

function WorkGoal.words(raw: unknown): string?
	if type(raw) == "string" and raw ~= "" then
		return raw
	end
	return nil
end

return table.freeze(WorkGoal)
