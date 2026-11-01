--!strict
-- The pedestrians' looks (phase 5o, the ground pedestrians; brief 15 §1d: a street pool of its own, apart from the
-- house's customers, so no twins): StreetLookData's looks, in NpcLooks' Look shape, and the code that wears one on a
-- character. Server only. Built the same way as a house look (NpcLooks.build, then a look's Part garments, as
-- HouseLooks.build does: the shopkeepers' aprons).
--
--   StreetLooks.PEDESTRIANS -- { Look }: the street pool; the k-th walker wears the k-th look, round again past it
--   StreetLooks.SHOPKEEPERS -- { [kind] = Look }: one per enterable shop, by its DistrictPlan SHOPS kind
--   StreetLooks.build(look) -- a fresh character, unparented, at rest pose (NpcLooks.build over NpcLooks.BASE_LAYER),
--                           -- dressed in the look's garments (Garments.dress with Kit.Npc.Garments)
-- The garments go on before NpcBody.spawn scales the model, so they scale with the rig.
-- Mirror of studio/streets/StreetLooks.luau in the project folder.
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local N = require(script.Parent.StreetNames)
-- other systems' modules, found by name, so untyped here
local DalbitNpcs = ServerScriptService:WaitForChild(N.Module.Npcs)
local NpcLooks = require(DalbitNpcs:WaitForChild(N.Module.NpcLooks)) :: any
local Garments = require(DalbitNpcs:WaitForChild(N.Module.Garments)) :: any
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: any
local StreetLookData = require(script.Parent.StreetLookData)

local StreetLooks = {}

-- NpcLooks' Look shape (StreetLookData's; in the place its skin is a Color3)
export type Look = StreetLookData.Look

StreetLooks.PEDESTRIANS = StreetLookData.PEDESTRIANS :: { Look }

StreetLooks.SHOPKEEPERS = StreetLookData.SHOPKEEPERS :: { [string]: Look }

function StreetLooks.build(look: Look): Model
	local model = NpcLooks.build(look, NpcLooks.BASE_LAYER)
	Garments.dress(model, look.garments, Kit.Npc.Garments)
	return model
end

return StreetLooks
