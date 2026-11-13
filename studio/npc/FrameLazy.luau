--!strict
-- The building frame's conversions (ServerStorage.DalbitBuild.BuildingFrame, Kit's sibling) for the walking modules that
-- load offline (WalkFail, NpcSense): required at the first call, never at load, so their offline tests need no
-- DataModel. Owns one cache: the module once required.
--
--   FrameLazy.get() -> BuildingFrame   -- the module (required on the first call)
--   FrameLazy.Frame                    -- a frame's type: BuildingFrame.Frame's record, which a type can't name without
--                                      -- requiring the module at load (structural, so either passes for the other)
-- ModuleScript at ServerScriptService.DalbitNpcs.FrameLazy. Mirror of studio/npc/FrameLazy.luau in the project folder.

-- its type from its fixed place (never run)
export type BuildingFrameApi = typeof(require(game:GetService("ServerStorage").DalbitBuild.BuildingFrame))
export type Frame = { plateX: number, plateY: number, siteX: number, siteY: number, yaw: number, y0: number }

local FrameLazy = {}

local cached: BuildingFrameApi? = nil

function FrameLazy.get(): BuildingFrameApi
	local api = cached
	if api ~= nil then
		return api
	end
	local loaded = require(game:GetService("ServerStorage").DalbitBuild.BuildingFrame) :: BuildingFrameApi
	cached = loaded
	return loaded
end

return table.freeze(FrameLazy)
