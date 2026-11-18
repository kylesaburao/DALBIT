--!strict
-- The food loop's way to the profile (part of the food loop): finds ProfileApi under ServerScriptService by name and
-- pays the grants that carry no toast.
--
--   FoodProfile.find(sayOnce) -> ProfileApi?   ProfileApi under ServerScriptService.DalbitProfile, required once found;
--       nil while the module is not there yet (the caller looks again later), and nil with a warning once when it does not
--       load. sayOnce is SayOnce's say (reason, message)
--   FoodProfile.grantQuiet(api, player, id, points, sayOnce) -> boolean   a play grant with no points toast (a PERFECT
--       piece: brief 74 answer 28). ProfileApi.grantPlay has no quiet option yet, so this pays nothing and warns once;
--       the quiet arg of the requested ProfileApi change (docs/detail-notes/74/eating-depth-design.md section 2, Q10) is this
--       function's one line
-- Types: ProfileApi, Say. Values: FoodNames.MODULE (Profile, ProfileApi).
-- ModuleScript at ServerScriptService.DalbitFood.FoodProfile. Mirror of
-- studio/services/ServerScriptService/DalbitFood/FoodProfile.luau.
local FoodNames = require("./FoodNames")

export type ProfileApi = typeof(require(game.ServerScriptService.DalbitProfile.ProfileApi))
export type Say = (reason: string, message: string) -> ()

local MODULE = FoodNames.MODULE
local NO_QUIET = "ProfileApi has no quiet grant yet: PERFECT is not paid"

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

function FoodProfile.grantQuiet(_api: ProfileApi, _player: Player, _id: string, _points: number, sayOnce: Say): boolean
	sayOnce("quiet", NO_QUIET)
	return false
end

return table.freeze(FoodProfile)
