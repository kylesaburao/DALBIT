--!strict
-- The crowd level's rule (Crowd's validation): which values are crowd levels. Pure Luau, no Roblox API and no
-- requires: the caller passes in the levels (Kit.Npc.CrowdScale, keyed by level) and the default level
-- (Kit.Npc.Crowd.default), so the offline test drives it (studio/npc/tests/crowdrules.luau).
--
--   CrowdRules.level(value, scale)            -- value when it is one of scale's levels, else nil
--   CrowdRules.read(value, scale, default)    -- value when it is one of scale's levels, else default (a missing or
--                                             -- unknown level reads as the default's, as Population.crowdScale does)
-- Mirror of studio/npc/CrowdRules.luau in the project folder.

export type Scale = { [string]: number }

local CrowdRules = {}

function CrowdRules.level(value: unknown, scale: Scale): string?
	if type(value) ~= "string" then
		return nil
	end
	if scale[value] == nil then
		return nil
	end
	return value
end

function CrowdRules.read(value: unknown, scale: Scale, default: string): string
	local level = CrowdRules.level(value, scale)
	if level == nil then
		return default
	end
	return level
end

return table.freeze(CrowdRules)
