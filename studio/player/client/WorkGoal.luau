--!strict
-- WorkGoal: the goal line the ON SHIFT pill shows with the role (brief 61 item 35's last point): the player attribute
-- GoalsWork that the goals system sets for the player's current work goal, nothing when it is empty. The attribute's name
-- belongs to the goals system's names module (ReplicatedStorage.DalbitGoals), which is not in the game yet, so
-- WorkGoal.attribute is the one place to wire it and reads nothing until then. Pure parts (words) and thin glue (watch),
-- driven by tests/work.luau.
--
--   WorkGoal.attribute() -> string?     the attribute's name, nil until the goals' names module is wired here
--   WorkGoal.words(raw) -> string?      the attribute's value as the pill's words: text that is not empty, else nil
--   WorkGoal.watch(player, onChange, scope)   onChange(words or nil) now and on each change of the attribute; nothing is
--                                       connected while the name is nil; the connection is the scope's
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkGoal. Mirror of studio/player/client/WorkGoal.luau in the project folder.
local Scope = require("../DalbitShared/Scope")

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

function WorkGoal.watch(player: Instance, onChange: (words: string?) -> (), scope: Scope.Scope)
	local name = WorkGoal.attribute()
	if name == nil then
		onChange(nil)
		return
	end
	local function read()
		onChange(WorkGoal.words(player:GetAttribute(name)))
	end
	scope:add(player:GetAttributeChangedSignal(name):Connect(read))
	read()
end

return table.freeze(WorkGoal)
