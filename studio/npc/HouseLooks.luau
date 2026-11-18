--!strict
-- The house's looks (phase 6a): the customers' pool and the staff's uniforms (HouseLookData's, in NpcLooks' Look
-- shape) and the code that wears one on a character. Server only. The Life script builds them through build(look);
-- describe and build are NpcLooks', so a house look and a club look are made the same way, and a uniform's Part
-- garments (Garments) go on after.
--
--   HouseLooks.CUSTOMERS  -- { Look }: the curated pool of polished evening looks (round 2, Q8; 5q's going-out); the
--                         -- Life script gives each guest the least-worn, away from its twin (HouseRules.takeLook)
--   HouseLooks.STAFF      -- { [uniform] = { Look } }: per uniform key (a Kit.Npc.Staff entry's look: HwaHost,
--                         -- HwaFront, Kitchen, UmbraBar, EclipseStaff, EclipseSecurity, HallDj), the looks in that
--                         -- uniform; worn in roster order, and again past the last by the staff furthest from its
--                         -- wearers (HouseRules.staffLooks)
--   HouseLooks.TORSO      -- the torso colour under the clothes (NpcLooks' base layer)
--   HouseLooks.build(look) -- a fresh character, unparented, at rest pose (NpcLooks.build with TORSO), dressed in the
--                          -- look's garments (Garments.dress with Kit.Npc.Garments)
-- A customer or staff member with no look here is built plain (NpcLooks.plain) by the Life script.
-- The garments go on here, before NpcBody.spawn scales the model (Model:ScaleTo), which scales them with the rig.
-- Mirror of studio/npc/HouseLooks.luau in the project folder.
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local DalbitNpcs = ServerScriptService:WaitForChild("DalbitNpcs")
local NpcLooks = require(DalbitNpcs:WaitForChild("NpcLooks"))
local Garments = require(DalbitNpcs:WaitForChild("Garments"))
local HouseLookData = require(DalbitNpcs:WaitForChild("HouseLookData"))
local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))

local HouseLooks = {}

export type Look = NpcLooks.Look

HouseLooks.TORSO = NpcLooks.BASE_LAYER

HouseLooks.CUSTOMERS = HouseLookData.CUSTOMERS :: { Look }

HouseLooks.STAFF = HouseLookData.STAFF :: { [string]: { Look } }

function HouseLooks.build(look: Look): Model
	local model = NpcLooks.build(look, HouseLooks.TORSO)
	Garments.dress(model, look.garments, Kit.Npc.Garments)
	return model
end

return table.freeze(HouseLooks)
