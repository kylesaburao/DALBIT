--!strict
-- The food loop's way to the profile (part of the food loop): finds ProfileApi under ServerScriptService by name and
-- pays the grants that carry no toast.
--
--   FoodProfile.find(sayOnce) -> ProfileApi?   ProfileApi under ServerScriptService.DalbitProfile, required once found;
--       nil while the module is not there yet (the caller looks again later), and nil with a warning once when it does not
--       load. sayOnce is SayOnce's say (reason, message)
--   FoodProfile.canReadSections(view) -> boolean   saved sections are known, or this session has no backing store
--   FoodProfile.grantQuiet(api, player, id, points, word) -> boolean   a play grant with no points toast (a PERFECT
--       piece: brief 74 answer 28), through ProfileApi.grantPlay's quiet argument: the points land and count, unshown
-- Types: ProfileApi, Read, Say. Values: FoodNames.MODULE (Profile, ProfileApi).
-- ModuleScript at ServerScriptService.DalbitFood.FoodProfile. Mirror of
-- studio/services/ServerScriptService/DalbitFood/FoodProfile.luau.
local FoodNames = require("./FoodNames")

export type ProfileApi = typeof(require(game.ServerScriptService.DalbitProfile.ProfileApi))
export type Read = { authoritative: boolean, sessionOnly: boolean }
export type Say = (reason: string, message: string) -> ()

local MODULE = FoodNames.MODULE

local FoodProfile = {}

function FoodProfile.find(sayOnce: Say): ProfileApi?
	local folder = game:GetService("ServerScriptService"):FindFirstChild(MODULE.Profile)
	local module = if folder ~= nil then folder:FindFirstChild(MODULE.ProfileApi) else nil
	if module == nil then
		return nil
	end
	local ok, loaded = pcall(require, module)
	if not ok then
		sayOnce("profile", "ProfileApi did not load: " .. tostring(loaded))
		return nil
	end
	return loaded :: ProfileApi
end

function FoodProfile.canReadSections(view: Read?): boolean
	return view ~= nil and (view.authoritative == true or view.sessionOnly == true)
end

function FoodProfile.grantQuiet(api: ProfileApi, player: Player, id: string, points: number, word: string): boolean
	return api.grantPlay(player, id, points, word, true)
end

return table.freeze(FoodProfile)
