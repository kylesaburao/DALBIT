-- The pedestrians' looks (phase 5o, the ground pedestrians; brief 15 §1d: a street pool of its own, apart from the
-- house's customers, so no twins): StreetLookData's looks, in NpcLooks' Look shape, and the code that wears one on a
-- character. Server only. Built the same way as a house look (NpcLooks.build), with no Part garments.
--
--   StreetLooks.PEDESTRIANS -- { Look }: the street pool; the k-th walker wears the k-th look
--   StreetLooks.build(look) -- a fresh character, unparented, at rest pose (NpcLooks.build over NpcLooks.BASE_LAYER)
-- Mirror of studio/streets/StreetLooks.luau in the project folder.
local ServerScriptService = game:GetService("ServerScriptService")

local NpcLooks = require(ServerScriptService:WaitForChild("DalbitNpcs"):WaitForChild("NpcLooks"))
local StreetLookData = require(script.Parent:WaitForChild("StreetLookData"))

local StreetLooks = {}

export type Look = NpcLooks.Look

StreetLooks.PEDESTRIANS = StreetLookData.PEDESTRIANS :: { Look }

function StreetLooks.build(look: Look): Model
	return NpcLooks.build(look, NpcLooks.BASE_LAYER)
end

return StreetLooks
