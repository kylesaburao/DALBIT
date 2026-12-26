--!strict
-- WorkGoal: the goal line the ON SHIFT pill shows with the role (brief 61 item 35's last point): the player attributes
-- the goals system sets for the player's current work goal (GoalsNames.Attr.Work its words and count, GoalsNames.Attr.WorkId
-- its id, the GoalsConfig.Tonight key). The goal is found by its id, never by its words: the caller passes rolesOf, which
-- gives the hint chips or roster roles of a known goal. An empty list fits any shift. Pure Luau with no Roblox API: the caller passes in
-- GoalsNames (ReplicatedStorage.DalbitGoals.GoalsNames, a sibling system that the offline runner cannot reach by a relative
-- path), and WorkHud watches the attributes named. Offline test: tests/work.luau.
--
--   WorkGoal.attribute(names) -> string      the words attribute's name, names.Attr.Work
--   WorkGoal.idAttribute(names) -> string    the id attribute's name, names.Attr.WorkId
--   WorkGoal.words(raw) -> string?           an attribute's value as a string that is not empty, else nil
--   WorkGoal.chips(def) -> { string }       station hints with a fallback for roles whose id matches the chip
--   WorkGoal.forRole(roles, chipId) -> boolean   no roles (any role), or the roles list the shift's chip id
--   WorkGoal.shown(rawText, rawId, rolesOf, chipId) -> string?
--                                            the words when the id's def is known and fits the shift's role, else nil
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkGoal. Mirror of studio/player/client/WorkGoal.luau in the project folder.
--
export type GoalsAttrNames = { Attr: { Work: string, WorkId: string } }

local WorkGoal = {}

function WorkGoal.attribute(names: GoalsAttrNames): string
	return names.Attr.Work
end

function WorkGoal.idAttribute(names: GoalsAttrNames): string
	return names.Attr.WorkId
end

function WorkGoal.words(raw: unknown): string?
	if type(raw) == "string" and raw ~= "" then
		return raw
	end
	return nil
end

function WorkGoal.chips(def: { hintChips: { string }?, roles: { string }? }): { string }
	return def.hintChips or def.roles or {}
end

function WorkGoal.forRole(roles: { string }?, chipId: string?): boolean
	if roles == nil or #roles == 0 then
		return true
	end
	return chipId ~= nil and table.find(roles, chipId) ~= nil
end

function WorkGoal.shown(
	rawText: unknown,
	rawId: unknown,
	rolesOf: (id: string) -> { string }?,
	chipId: string?
): string?
	local text, id = WorkGoal.words(rawText), WorkGoal.words(rawId)
	if text == nil or id == nil then
		return nil
	end
	local roles = rolesOf(id)
	--   WorkGoal.chips(def) -> { string }       station hints with a fallback for roles whose id matches the chip
	if roles ~= nil and WorkGoal.forRole(roles, chipId) then
		return text
	end
	return nil
end

return table.freeze(WorkGoal)
