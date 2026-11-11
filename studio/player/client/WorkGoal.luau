--!strict
-- WorkGoal: the goal line the ON SHIFT pill shows with the role (brief 61 item 35's last point): the player attribute
-- the goals system sets for the player's current work goal (GoalsNames.Attr.Work), nothing when it is empty or when the
-- goal is for other roles than the shift's. The attribute carries the words and count only, so the goal's def is found by
-- its words in the tonight table (GoalsConfig.Tonight); a chip's id is the role id (GoalsNames.Role). Pure Luau
-- with no Roblox API: the caller passes in GoalsNames (ReplicatedStorage.DalbitGoals.GoalsNames, a sibling system that
-- the offline runner cannot reach by a relative path), and WorkHud watches the attribute named. Offline test: tests/work.luau.
--
--   WorkGoal.attribute(names) -> string  the attribute's name, names.Attr.Work
--   WorkGoal.words(raw) -> string?       the attribute's value as the pill's words: text that is not empty, else nil
--   WorkGoal.def(text, tonight) -> Def?  the tonight def whose words begin the text (the longest), nil for none
--   WorkGoal.forRole(def, chipId) -> boolean   the def has no roles (any role), or lists the shift's chip id
--   WorkGoal.shown(raw, tonight, chipId) -> string?   the words when a def is found and fits the shift's role, else nil
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkGoal. Mirror of studio/player/client/WorkGoal.luau in the project folder.
--
export type GoalsAttrNames = { Attr: { Work: string } }
export type Def = { words: string, roles: { string }? }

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

function WorkGoal.def(text: string, tonight: { [string]: Def }): Def?
	local found: Def? = nil
	for _, d in tonight do
		if string.sub(text, 1, #d.words) == d.words and (found == nil or #d.words > #found.words) then
			found = d
		end
	end
	return found
end

function WorkGoal.forRole(def: Def, chipId: string?): boolean
	if def.roles == nil or #def.roles == 0 then
		return true
	end
	return chipId ~= nil and table.find(def.roles, chipId) ~= nil
end

function WorkGoal.shown(raw: unknown, tonight: { [string]: Def }, chipId: string?): string?
	local text = WorkGoal.words(raw)
	if text == nil then
		return nil
	end
	local d = WorkGoal.def(text, tonight)
	if d ~= nil and WorkGoal.forRole(d, chipId) then
		return text
	end
	return nil
end

return table.freeze(WorkGoal)
