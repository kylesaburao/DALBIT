--!strict
-- A warning said once per reason and detail, for the club's client scripts' fallbacks (rules "No silent failures"):
-- pure, the output passed in, so the offline test drives it.
--   ClubWarn.new(module, emit) -- a function (reason, detail?) that calls emit("<module>: <reason>[ (<detail>)]") the
--                              -- first time it sees that reason with that detail, and does nothing after (a repeat
--                              -- allocates nothing, so a per-frame caller may call it); the scripts pass Roblox's warn
-- Tested by studio/club/tests/clubclient.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubWarn. Mirror of studio/club/client/ClubWarn.luau in the project
-- folder.
local ClubWarn = {}

export type Warner = (reason: string, detail: string?) -> ()

function ClubWarn.new(module: string, emit: (string) -> ()): Warner
	local said: { [string]: { [string]: boolean } } = {} -- reason -> the details said with it ("" for none)
	return function(reason: string, detail: string?)
		local key = if detail ~= nil then detail else ""
		local details = said[reason]
		if details == nil then
			details = {}
			said[reason] = details
		elseif details[key] ~= nil then
			return
		end
		details[key] = true
		local line = module .. ": " .. reason
		if detail ~= nil then
			line ..= " (" .. detail .. ")"
		end
		emit(line)
	end
end

return table.freeze(ClubWarn)
