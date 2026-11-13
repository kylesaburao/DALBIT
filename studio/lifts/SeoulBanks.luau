--!strict
-- The Seoul plan's lift banks at server start (brief 42 answers 6, 10, 19, 26, 44 and 49 to 61): the towers' banks
-- (NEEDLE's and SKY GATE's; GUST has no rows, so no bank) and the lifts below the stadium's street, read from ServerStorage.DalbitContext.SeoulPlan through
-- LiftTowerRows.seoul with Kit's values (LiftTowerRows.config). Kit reads no SeoulPlan; the lifts' runtime adds these
-- banks to Kit.Lifts.Towers' (LiftBanks.towers) and the sky's server adds their staff teleports to the panel's
-- (DalbitSky's SkyTeleports). Thin glue: the reading is LiftTowerRows', offline-tested.
--   SeoulBanks.read(Kit) -> ({ Tower }, { LiftFields.Chip }, { string })   the banks, their teleport chips and a
--       problem line for each bank or record left out; none of the three, and no problem, where no SeoulPlan is (a
--       place before the stadium is built); one problem when SeoulPlan does not load
-- ModuleScript at ServerScriptService.DalbitLifts.SeoulBanks. Mirror of studio/lifts/SeoulBanks.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local N = require(ReplicatedStorage.DalbitLifts.LiftNames)
local LiftFields = require("./LiftFields")
local LiftTowerRows = require("./LiftTowerRows")
local LiftTowers = require("./LiftTowers")

-- Kit's type from its static path (a type only; the caller passes Kit in)
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))

local SeoulBanks = {}

-- the Seoul plan's module script, or nil where the context holds none
local function seoulModule(): ModuleScript?
	local context = ServerStorage:FindFirstChild(N.Module.Context)
	local module = if context ~= nil then context:FindFirstChild(N.Module.SeoulPlan) else nil
	return if module ~= nil and module:IsA(N.Class.ModuleScript) then module :: ModuleScript else nil
end

function SeoulBanks.read(Kit: KitApi): ({ LiftTowers.Tower }, { LiftFields.Chip }, { string })
	local module = seoulModule()
	if module == nil then
		return {}, {}, {}
	end
	local ok, plan = pcall(require, module)
	if not ok then
		return {}, {}, { "SeoulBanks: SeoulPlan did not load (" .. tostring(plan) .. "): no Seoul banks" }
	end
	local cfg = LiftTowerRows.config(Kit.Lifts, Kit.Plan, Kit.Detail.LIFT_FRAME_W)
	return LiftTowerRows.seoul(plan, cfg)
end

return table.freeze(SeoulBanks)
