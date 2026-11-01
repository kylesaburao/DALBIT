--!strict
-- The pedestrians' looks (phase 5o, the ground pedestrians; brief 15 §1d: a street pool of its own, apart from the
-- house's customers, so no twins): StreetLookData's looks, in NpcLooks' Look shape, and the code that wears one on a
-- character. Server only. Built the same way as a house look (NpcLooks.build, then a look's Part garments, as
-- HouseLooks.build does: the shopkeepers' aprons).
--
--   StreetLooks.PEDESTRIANS -- { Look }: the street pool; the k-th walker wears the k-th look, round again past it
--   StreetLooks.SHOPKEEPERS -- { [kind] = Look }: one per enterable shop, by its DistrictPlan SHOPS kind
--   StreetLooks.PERFORMERS -- { busker, vendor }: the street life's two posted NPCs (brief 34)
--   StreetLooks.wear(look)  -- a data look (StreetLookData's or ClubberLookData's) as a Look: NpcLooks' shape, its
--                           -- skin a Color3
--   StreetLooks.build(look) -- a fresh character, unparented, at rest pose (NpcLooks.build over NpcLooks.BASE_LAYER),
--                           -- dressed in the look's garments (Garments.dress with Kit.Npc.Garments)
-- The garments go on before NpcBody.spawn scales the model, so they scale with the rig.
-- Mirror of studio/streets/StreetLooks.luau in the project folder.
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local N = require(script.Parent.StreetNames)
-- other systems' modules, found at run time by StreetNames' names and typed from their static paths
type NpcLooksApi = typeof(require(ServerScriptService.DalbitNpcs.NpcLooks))
type GarmentsApi = typeof(require(ServerScriptService.DalbitNpcs.Garments))
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
local DalbitNpcs = ServerScriptService:WaitForChild(N.Module.Npcs)
local NpcLooks = require(DalbitNpcs:WaitForChild(N.Module.NpcLooks)) :: NpcLooksApi
local Garments = require(DalbitNpcs:WaitForChild(N.Module.Garments)) :: GarmentsApi
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi
local StreetLookData = require(script.Parent.StreetLookData)

local StreetLooks = {}

type Item = StreetLookData.Item
-- a look as the data modules write it (StreetLookData's, and ClubberLookData's for the night's clubbers): NpcLooks'
-- fields, its skin as channels (a Color3 in the place)
export type DataLook = {
	name: string,
	role: string?,
	skin: StreetLookData.Rgb,
	scales: StreetLookData.Scales,
	head: Item,
	body: StreetLookData.Body,
	face: Item,
	layered: { Item },
	hair: Item,
	accessories: { Item },
	shoes: StreetLookData.Shoes?,
	garments: { string },
	intent: string,
}
-- a look NpcLooks.build wears: NpcLooks' Look, field for field (the build call below checks it against the module's)
export type Look = {
	name: string,
	role: string?,
	skin: Color3,
	scales: StreetLookData.Scales,
	head: Item,
	body: StreetLookData.Body?,
	face: Item,
	pants: Item?,
	layered: { Item },
	hair: Item,
	accessories: { Item },
	shoes: StreetLookData.Shoes?,
	garments: { string }?,
	intent: string?,
}

-- a data look in NpcLooks' shape: the same fields and items, its skin the same colour as a Color3
function StreetLooks.wear(look: DataLook): Look
	return table.freeze({
		name = look.name,
		role = look.role,
		skin = Color3.new(look.skin.R, look.skin.G, look.skin.B),
		scales = look.scales,
		head = look.head,
		body = look.body,
		face = look.face,
		layered = look.layered,
		hair = look.hair,
		accessories = look.accessories,
		shoes = look.shoes,
		garments = look.garments,
		intent = look.intent,
	}) :: Look
end

local pedestrians: { Look } = {}
for k, look in StreetLookData.PEDESTRIANS do
	pedestrians[k] = StreetLooks.wear(look)
end
StreetLooks.PEDESTRIANS = table.freeze(pedestrians)

local shopkeepers: { [string]: Look } = {}
for kind, look in StreetLookData.SHOPKEEPERS do
	shopkeepers[kind] = StreetLooks.wear(look)
end
StreetLooks.SHOPKEEPERS = table.freeze(shopkeepers)

StreetLooks.PERFORMERS = table.freeze({
	busker = StreetLooks.wear(StreetLookData.PERFORMERS.busker),
	vendor = StreetLooks.wear(StreetLookData.PERFORMERS.vendor),
})

function StreetLooks.build(look: Look): Model
	local model = NpcLooks.build(look, NpcLooks.BASE_LAYER)
	Garments.dress(model, look.garments, Kit.Npc.Garments)
	return model
end

return StreetLooks
