--!strict
-- The ECLIPSE crowd's looks (phases 6e and 5q) and the code that turns a look into a character. Server only. The looks
-- are ClubLookData's (pure data, beside this module): the 16 pit dancers and Hina, the DJ, and the two B2B DJs
-- (the DJs alone wear headphones); the club event's looks are EventLooks', and the experienced clubbers'
-- ClubberLookData's (pure data, beside this module), both worn through build here.
--
--   ClubLooks.LOOKS                  -- the 16 pit dancers (role "Dancer"), then Hina (role "Dj")
--   ClubLooks.B2B                    -- the two B2B DJs (role "Dj") who join Hina for the club event
--   ClubLooks.describe(look)         -- the look's HumanoidDescription
--   ClubLooks.build(look)            -- a fresh R15 character named look.name, unparented, at rest pose, dressed in
--                                    -- the look's Part garments (Garments.dress with Kit.Npc.Garments: a harness, a
--                                    -- clubber's chain); yields while the engine loads the catalogue assets. It has
--                                    -- no Animate script: the caller animates it.
--
-- describe and build are NpcLooks' (ServerScriptService.DalbitNpcs, shared with the house's looks) with the crowd's
-- torso colour: Players:CreateHumanoidModelFromDescription, R15, settled into its rest pose, no name shown over anyone.
-- The garments go on before NpcBody.spawn scales the model (Model:ScaleTo), which scales them with the rig.
-- Mirror of studio/club/ClubLooks.luau in the project folder.
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

-- required by path, so the type checker resolves each module; on the server every one is in place before scripts run
local NpcLooks = require(ServerScriptService.DalbitNpcs.NpcLooks)
local Garments = require(ServerScriptService.DalbitNpcs.Garments)
local Kit = require(ServerStorage.DalbitBuild.Kit)
-- a string require never waits (a missing module errors at once): EventLooks requires this inside the Life script's
-- controller pass, which must never hang
local ClubLookData = require("./ClubLookData")

local ClubLooks = {}

export type Item = NpcLooks.Item
export type Scales = NpcLooks.Scales
export type Body = NpcLooks.Body
export type Shoes = NpcLooks.Shoes
-- A look's skin colour: a Color3 in Roblox, ClubLookData's Rgb channels offline (both have R, G and B).
export type Skin = Color3 | ClubLookData.Rgb
-- A look: NpcLooks' Look shape with the looks' data skin (a Color3 in Roblox). Its role: ClubLooks.DANCER or
-- ClubLooks.DJ (EventLooks' EVENT, ClubberLookData's CLUBBER).
export type Look = {
	name: string,
	role: string?,
	skin: Skin,
	scales: Scales,
	head: Item,
	body: Body?,
	face: Item,
	pants: Item?,
	layered: { Item },
	hair: Item,
	accessories: { Item },
	shoes: Shoes?,
	garments: { string }?,
	intent: string?,
}

ClubLooks.DANCER = ClubLookData.DANCER
ClubLooks.DJ = ClubLookData.DJ

-- annotated, not cast: ClubLookData's looks are this module's Look shape
local LOOKS: { Look } = ClubLookData.LOOKS
local B2B: { Look } = ClubLookData.B2B_LOOKS
ClubLooks.LOOKS = LOOKS
ClubLooks.B2B = B2B

-- The torso's body colour: NpcLooks' dark charcoal base layer under the layered clothes.
local TORSO_COLOUR = NpcLooks.BASE_LAYER

-- A skin as the Color3 it is in Roblox; an offline Rgb's channels as one.
local function color3Of(skin: Skin): Color3
	if typeof(skin) == "Color3" then
		return skin
	end
	return Color3.new(skin.R, skin.G, skin.B)
end

-- The look as NpcLooks' Look, its skin a Color3.
local function npcLook(look: Look): NpcLooks.Look
	return {
		name = look.name,
		role = look.role,
		skin = color3Of(look.skin),
		scales = look.scales,
		head = look.head,
		body = look.body,
		face = look.face,
		pants = look.pants,
		layered = look.layered,
		hair = look.hair,
		accessories = look.accessories,
		shoes = look.shoes,
		garments = look.garments,
		intent = look.intent,
	}
end

-- A look's HumanoidDescription (NpcLooks', with the crowd's torso colour).
function ClubLooks.describe(look: Look): HumanoidDescription
	return NpcLooks.describe(npcLook(look), TORSO_COLOUR)
end

-- A fresh character for `look`, unparented, whole at rest pose, named look.name (NpcLooks.build), in its garments.
function ClubLooks.build(look: Look): Model
	local model = NpcLooks.build(npcLook(look), TORSO_COLOUR)
	Garments.dress(model, look.garments, Kit.Npc.Garments)
	return model
end

return table.freeze(ClubLooks)
