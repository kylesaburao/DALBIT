--!strict
-- ProfileGrantMemory: the entry ids a stored profile remembers, split from ProfileRules' merge. Pure Luau with no Roblox
-- API. Two stored lists, oldest first, each keeping its newest Kit.Profile.GrantMemory ids:
--   `grants`    every entry a merge counted or refused, so an entry merged twice counts once;
--   `refusals`  the purchases a merge refused (a stored balance that couldn't cover them), recorded in the same merge, so
--               a merge that meets one again (a retried UpdateAsync whose committed reply failed, or the next save of an
--               entry still in the ledger) refuses it again instead of reading it as paid: a refused gift is never
--               delivered.
--
--   ProfileGrantMemory.decode(raw, p)       reads both lists of a stored value `raw` into the decoded profile `p`: the
--                                           text ids in order; a missing or wrongly typed list becomes empty
--   ProfileGrantMemory.trim(out, memory)    keeps each list's newest `memory` ids (R.grantMemory)
-- Owner: ProfileRules (the profile's merge). Offline test: tests/grant_memory.luau, and tests/profile.luau through the
-- merge.
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileGrantMemory. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileGrantMemory.luau.
local ProfileGrantMemory = {}

export type Lists = { grants: { string }, refusals: { string } }

local function idsOf(raw: any): { string }
	local out: { string } = {}
	if type(raw) == "table" then
		for _, id in raw do
			if type(id) == "string" then
				table.insert(out, id)
			end
		end
	end
	return out
end

local function newest(list: { string }, memory: number): { string }
	local extra = #list - memory
	if extra > 0 then
		return table.move(list, extra + 1, #list, 1, {})
	end
	return list
end

function ProfileGrantMemory.decode(raw: any, p: Lists)
	p.grants = idsOf(raw.grants)
	p.refusals = idsOf(raw.refusals)
end

function ProfileGrantMemory.trim(out: Lists, memory: number)
	out.grants = newest(out.grants, memory)
	out.refusals = newest(out.refusals, memory)
end

return table.freeze(ProfileGrantMemory)
