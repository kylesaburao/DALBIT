-- The house's looks (phase 6a): the customers' pool and the staff's uniforms, as data in NpcLooks' Look shape (skin,
-- the six body scales and Roblox-made catalogue items, each id beside its catalogue name). Server only. The Life script
-- builds them through build(look); describe and build are NpcLooks', so a house look and a club look are made the
-- same way.
--
--   HouseLooks.CUSTOMERS  -- { Look }: the curated pool of smart-casual evening looks (the user's round 2, Q8); the
--                         -- Life script wears each on at most one NPC at a time
--   HouseLooks.STAFF      -- { [uniform] = { Look } }: per uniform key (a Kit.Npc.Staff entry's look: HwaHost,
--                         -- HwaFront, Kitchen, UmbraBar, EclipseStaff, EclipseSecurity, HallDj), the looks in that
--                         -- uniform; the k-th staff member in a uniform wears its k-th look (round again when there
--                         -- are fewer looks than staff)
--   HouseLooks.TORSO      -- the torso colour under the clothes (NpcLooks' base layer)
--   HouseLooks.build(look) -- a fresh character, unparented, at rest pose (NpcLooks.build with TORSO)
-- A customer or staff member with no look here is built plain (NpcLooks.plain) by the Life script, so it runs before
-- the looks are filled in.
-- Mirror of studio/npc/HouseLooks.luau in the project folder.
local ServerScriptService = game:GetService("ServerScriptService")

local NpcLooks = require(ServerScriptService:WaitForChild("DalbitNpcs"):WaitForChild("NpcLooks"))

local HouseLooks = {}

export type Look = NpcLooks.Look

HouseLooks.TORSO = NpcLooks.BASE_LAYER

HouseLooks.CUSTOMERS = table.freeze({}) :: { Look }

HouseLooks.STAFF = table.freeze({}) :: { [string]: { Look } }

function HouseLooks.build(look: Look): Model
	return NpcLooks.build(look, HouseLooks.TORSO)
end

return table.freeze(HouseLooks)
