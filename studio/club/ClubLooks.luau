-- The ECLIPSE crowd's 13 looks and the code that turns a look into a character (phase 6e). Server only. A look is
-- data: skin, torso base layer, the six body scales and Roblox-made catalogue items (each id kept beside its
-- catalogue name); describe(look) turns it into a HumanoidDescription and build(look) into a rig the caller parents
-- and places. The looks are the approved RoRapid NPC looks, with Jiwoo without her headphones, Dohyun in a black tee
-- without headphones, and Wei in a black knit sweater; only Hina, the DJ, wears headphones.
--
--   ClubLooks.LOOKS                  -- the 13 looks in order: the 12 dancers, then Hina (role "Dj")
--   ClubLooks.describe(look)         -- the look's HumanoidDescription
--   ClubLooks.build(look)            -- a fresh R15 character named look.name, unparented, at rest pose; yields while
--                                    -- the engine loads the catalogue assets. It has no Animate script: the caller
--                                    -- animates it.
--
-- describe and build are NpcLooks' (ServerScriptService.DalbitNpcs, shared with the house's looks) with the crowd's
-- torso colour: Players:CreateHumanoidModelFromDescription, R15, settled into its rest pose, no name shown over anyone.
-- Mirror of studio/club/ClubLooks.luau in the project folder.
local ServerScriptService = game:GetService("ServerScriptService")

local NpcLooks = require(ServerScriptService:WaitForChild("DalbitNpcs"):WaitForChild("NpcLooks"))

local ClubLooks = {}

export type Item = NpcLooks.Item
export type Scales = NpcLooks.Scales
export type Body = NpcLooks.Body
export type Look = NpcLooks.Look -- its role: ClubLooks.DANCER or ClubLooks.DJ

ClubLooks.DANCER = "Dancer"
ClubLooks.DJ = "Dj"

local function item(id: number, name: string, kind: string): Item
	return table.freeze({ id = id, name = name, kind = kind })
end

-- The catalogue items the looks use, all made by Roblox, by catalogue name.
local ITEMS = table.freeze({
	-- Classic heads: non-dynamic, so the classic face decal applies.
	WOMAN_HEAD = item(86498113, "Woman Head", "ClassicHead"),
	MAN_HEAD = item(86498048, "Man Head", "ClassicHead"),
	-- Roblox's Woman body (R15 parts), for the female looks.
	WOMAN_TORSO = item(86499666, "Woman Torso", "Torso"),
	WOMAN_RIGHT_ARM = item(86499698, "Woman Right Arm", "RightArm"),
	WOMAN_LEFT_ARM = item(86499716, "Woman Left Arm", "LeftArm"),
	WOMAN_LEFT_LEG = item(86499753, "Woman Left Leg", "LeftLeg"),
	WOMAN_RIGHT_LEG = item(86499793, "Woman Right Leg", "RightLeg"),
	-- Roblox's Man body (R15 parts), for the male looks: layered clothes wrap it as they do the Woman body (on the
	-- default blocky body they balloon into boxes; 6a's TestPlace captures, DECISIONS 6a-29).
	MAN_TORSO = item(86500008, "Man Torso", "Torso"),
	MAN_RIGHT_ARM = item(86500036, "Man Right Arm", "RightArm"),
	MAN_LEFT_ARM = item(86500054, "Man Left Arm", "LeftArm"),
	MAN_LEFT_LEG = item(86500064, "Man Left Leg", "LeftLeg"),
	MAN_RIGHT_LEG = item(86500078, "Man Right Leg", "RightLeg"),
	-- Classic faces.
	WOMAN_FACE = item(86487766, "Woman Face", "ClassicFace"),
	CLASSIC_FEMALE_FACE = item(4018627046, "Classic Female - Face", "ClassicFace"),
	SMILING_GIRL = item(209994875, "Smiling Girl", "ClassicFace"),
	JOYFUL_SMILE = item(209995366, "Joyful Smile", "ClassicFace"),
	GOOD_INTENTIONED = item(7317793, "Good Intentioned", "ClassicFace"),
	MAN_FACE = item(86487700, "Man Face", "ClassicFace"),
	SMILE = item(144075659, "Smile", "ClassicFace"),
	CHILL = item(7074764, "Chill", "ClassicFace"),
	CHECK_IT = item(7074786, "Check It", "ClassicFace"),
	-- Hair.
	BLACK_LONG_STRAIGHT = item(1772372988, "Black Long and Straight Hair", "Hair"),
	BLACK_MESSY_BUN = item(80922251, "Black Messy Bun", "Hair"),
	BLACK_SYMMETRICAL_BOB = item(80922343, "Black Symmetrical Bob", "Hair"),
	PONY_TAIL_BLACK = item(7193442167, "Pony Tail - Black", "Hair"),
	PONY_TAIL_BROWN = item(9244097555, "Pony Tail - Brown", "Hair"),
	WAVY_MIDDLE_PART_BLACK = item(9244111257, "Wavy Middle Part - Black", "Hair"),
	WAVY_MIDDLE_PART_BROWN = item(7193448258, "Wavy Middle Part - Brown", "Hair"),
	SHORT_SLEEK_BLACK = item(9243992729, "Short and Sleek - Black", "Hair"),
	SHORT_SLEEK_BROWN = item(6993758617, "Short and Sleek - Brown", "Hair"),
	SHORT_FRINGE_BLACK = item(7193401217, "Short Fringe - Black", "Hair"),
	SHORT_FRINGE_BROWN = item(9243976603, "Short Fringe - Brown", "Hair"),
	-- Accessories: glasses (FaceAccessory) and headphones (HatAccessory).
	THICK_RIMMED_GLASSES = item(62690529, "Thick Rimmed Glasses 3.0", "Face"),
	BLACK_HEADPHONES = item(10467314620, "Black Headphones", "Hat"),
	-- Classic pants: dark, with their shoes. Black Slacks under a skirt reads as dark tights.
	BLACK_JEANS_WHITE_SHOES = item(398633812, "Black Jeans with White Shoes", "ClassicPants"),
	BLACK_SLACKS = item(129459077, "Black Slacks", "ClassicPants"),
	BLACK_CUFFED_PANTS = item(667684668, "Black Cuffed Pants", "ClassicPants"),
	-- Layered clothing, men's.
	GRAY_TSHIRT = item(9112474888, "Basic T-Shirt - Gray", "TShirt"),
	BLACK_ZIP_HOODIE = item(7192553841, "Zip Hoodie - Black", "Jacket"),
	BLACK_LEATHER_JACKET = item(7192549218, "Leather Jacket - Black", "Jacket"),
	-- Layered clothing, women's, and the black tee and sweater the men's changed looks wear.
	BLACK_TSHIRT = item(9118511264, "Basic T-Shirt - Black", "TShirt"),
	BLACK_TANK = item(11625093004, "Tank Top - Gray", "TShirt"), -- renders black despite its name
	BLACK_KNIT_SWEATER = item(9240757332, "Knit Sweater - Black", "Sweater"),
	GRAY_KNIT_SWEATER = item(9240758221, "Knit Sweater - Gray", "Sweater"),
	STRIPED_BUSINESS_COAT = item(8516648620, "Business Coat - Striped Gray", "Jacket"),
	GRAY_HOODED_JACKET = item(8516620262, "Hooded Jacket - Gray", "Jacket"),
	BLACK_HOODED_JACKET = item(7272475646, "Outerwear-Jacket-Hoodie-Black", "Jacket"),
	BLACK_FEMININE_JEANS = item(7192669177, "Pants-Jeans-BlackFeminine", "Pants"),
	BLACK_STRAIGHT_LEG = item(7272465495, "Pants-StraightLeg-Black", "Pants"),
	BLACK_SLIM_TROUSERS = item(8721962419, "Motorcycle Pants - Black", "Pants"),
	LONG_BLACK_SKIRT = item(9274510026, "Chiffon Skirt - Black", "DressSkirt"),
	BLACK_RUFFLE_SKIRT = item(7192695838, "Skirt-MediumRuffled-Black", "DressSkirt"),
})

-- One plain Color3 for the head, arms and legs of a look.
local SKIN = table.freeze({
	PORCELAIN = Color3.fromRGB(245, 228, 214),
	LIGHT_NEUTRAL = Color3.fromRGB(240, 219, 200),
	LIGHT_WARM = Color3.fromRGB(242, 214, 186),
	IVORY = Color3.fromRGB(236, 210, 182),
	LIGHT_BEIGE = Color3.fromRGB(233, 205, 178),
	WARM_BEIGE = Color3.fromRGB(230, 200, 168),
})

-- The torso's body colour: NpcLooks' dark charcoal base layer under the layered clothes.
local TORSO_COLOUR = NpcLooks.BASE_LAYER

-- Each presentation's head and body: the classic Woman or Man head (the face decal needs a classic head) and, for
-- the women, Roblox's Woman body; the men, Roblox's Man body.
local FEMALE_BUILD = table.freeze({
	head = ITEMS.WOMAN_HEAD,
	body = table.freeze({
		Torso = ITEMS.WOMAN_TORSO,
		LeftArm = ITEMS.WOMAN_LEFT_ARM,
		RightArm = ITEMS.WOMAN_RIGHT_ARM,
		LeftLeg = ITEMS.WOMAN_LEFT_LEG,
		RightLeg = ITEMS.WOMAN_RIGHT_LEG,
	}),
})
local MALE_BUILD = table.freeze({
	head = ITEMS.MAN_HEAD,
	body = table.freeze({
		Torso = ITEMS.MAN_TORSO,
		LeftArm = ITEMS.MAN_LEFT_ARM,
		RightArm = ITEMS.MAN_RIGHT_ARM,
		LeftLeg = ITEMS.MAN_LEFT_LEG,
		RightLeg = ITEMS.MAN_RIGHT_LEG,
	}),
})

local function scales(height: number, width: number, head: number, proportion: number, bodyType: number): Scales
	return table.freeze({
		height = height,
		width = width,
		depth = width, -- depth follows width, as the avatar editor scales it
		head = head,
		proportion = proportion,
		bodyType = bodyType,
	})
end

type LookSpec = {
	name: string,
	role: string,
	skin: Color3,
	scales: Scales,
	face: Item,
	pants: Item,
	layered: { Item },
	hair: Item,
	accessories: { Item }?,
}

local function look(build: { head: Item, body: Body? }, spec: LookSpec): Look
	return table.freeze({
		name = spec.name,
		role = spec.role,
		skin = spec.skin,
		scales = spec.scales,
		head = build.head,
		body = build.body,
		face = spec.face,
		pants = spec.pants,
		layered = table.freeze(spec.layered),
		hair = spec.hair,
		accessories = table.freeze(spec.accessories or {}),
	})
end

local DANCER, DJ = ClubLooks.DANCER, ClubLooks.DJ

-- The looks in order: the 12 dancers, then the DJ.
ClubLooks.LOOKS = table.freeze({
	look(FEMALE_BUILD, {
		name = "Seoyeon",
		role = DANCER,
		skin = SKIN.PORCELAIN,
		scales = scales(0.95, 0.74, 0.97, 0.8, 0.2),
		face = ITEMS.WOMAN_FACE,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.LONG_BLACK_SKIRT, ITEMS.BLACK_KNIT_SWEATER },
		hair = ITEMS.WAVY_MIDDLE_PART_BLACK,
	}),
	look(FEMALE_BUILD, {
		name = "Yui",
		role = DANCER,
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.94, 0.72, 0.96, 0.85, 0.25),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.BLACK_FEMININE_JEANS, ITEMS.BLACK_TANK, ITEMS.STRIPED_BUSINESS_COAT },
		hair = ITEMS.PONY_TAIL_BLACK,
		accessories = { ITEMS.THICK_RIMMED_GLASSES },
	}),
	look(FEMALE_BUILD, {
		name = "Mei",
		role = DANCER,
		skin = SKIN.IVORY,
		scales = scales(0.96, 0.75, 0.97, 0.75, 0.15),
		face = ITEMS.SMILING_GIRL,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.GRAY_KNIT_SWEATER },
		hair = ITEMS.BLACK_LONG_STRAIGHT,
	}),
	-- Without the approved look's Black Headphones.
	look(FEMALE_BUILD, {
		name = "Jiwoo",
		role = DANCER,
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.93, 0.76, 0.96, 0.8, 0.2),
		face = ITEMS.JOYFUL_SMILE,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.LONG_BLACK_SKIRT, ITEMS.BLACK_TSHIRT, ITEMS.BLACK_HOODED_JACKET },
		hair = ITEMS.BLACK_MESSY_BUN,
	}),
	look(FEMALE_BUILD, {
		name = "Aoi",
		role = DANCER,
		skin = SKIN.LIGHT_WARM,
		scales = scales(0.95, 0.75, 0.97, 0.7, 0.1),
		face = ITEMS.GOOD_INTENTIONED,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.BLACK_SLIM_TROUSERS, ITEMS.BLACK_TANK, ITEMS.GRAY_HOODED_JACKET },
		hair = ITEMS.PONY_TAIL_BROWN,
	}),
	look(FEMALE_BUILD, {
		name = "Xinyi",
		role = DANCER,
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.97, 0.76, 0.97, 0.75, 0.2),
		face = ITEMS.WOMAN_FACE,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.BLACK_RUFFLE_SKIRT, ITEMS.GRAY_KNIT_SWEATER },
		hair = ITEMS.WAVY_MIDDLE_PART_BROWN,
	}),
	look(FEMALE_BUILD, {
		name = "Haeun",
		role = DANCER,
		skin = SKIN.IVORY,
		scales = scales(0.92, 0.73, 0.96, 0.85, 0.15),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.BLACK_KNIT_SWEATER, ITEMS.STRIPED_BUSINESS_COAT },
		hair = ITEMS.BLACK_SYMMETRICAL_BOB,
		accessories = { ITEMS.THICK_RIMMED_GLASSES },
	}),
	look(FEMALE_BUILD, {
		name = "Jiayi",
		role = DANCER,
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.94, 0.75, 0.97, 0.75, 0.1),
		face = ITEMS.JOYFUL_SMILE,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.LONG_BLACK_SKIRT, ITEMS.GRAY_KNIT_SWEATER, ITEMS.GRAY_HOODED_JACKET },
		hair = ITEMS.WAVY_MIDDLE_PART_BLACK,
	}),
	look(MALE_BUILD, {
		name = "Minjun",
		role = DANCER,
		skin = SKIN.LIGHT_WARM,
		scales = scales(1, 0.86, 1, 0.4, 0.1),
		face = ITEMS.MAN_FACE,
		pants = ITEMS.BLACK_JEANS_WHITE_SHOES,
		layered = { ITEMS.GRAY_TSHIRT, ITEMS.BLACK_ZIP_HOODIE },
		hair = ITEMS.SHORT_FRINGE_BLACK,
	}),
	look(MALE_BUILD, {
		name = "Sota",
		role = DANCER,
		skin = SKIN.PORCELAIN,
		scales = scales(1.02, 0.84, 0.98, 0.4, 0.15),
		face = ITEMS.CHECK_IT,
		pants = ITEMS.BLACK_CUFFED_PANTS,
		layered = { ITEMS.GRAY_TSHIRT, ITEMS.BLACK_LEATHER_JACKET },
		hair = ITEMS.SHORT_FRINGE_BROWN,
		accessories = { ITEMS.THICK_RIMMED_GLASSES },
	}),
	-- Knit Sweater - Black in place of the approved look's grey tee and flannel.
	look(MALE_BUILD, {
		name = "Wei",
		role = DANCER,
		skin = SKIN.IVORY,
		scales = scales(0.99, 0.87, 1, 0.35, 0.1),
		face = ITEMS.SMILE,
		pants = ITEMS.BLACK_CUFFED_PANTS,
		layered = { ITEMS.BLACK_KNIT_SWEATER },
		hair = ITEMS.SHORT_SLEEK_BLACK,
	}),
	-- Basic T-Shirt - Black in place of the approved look's flannel, and without its headphones.
	look(MALE_BUILD, {
		name = "Dohyun",
		role = DANCER,
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(1.01, 0.85, 1, 0.5, 0.2),
		face = ITEMS.CHILL,
		pants = ITEMS.BLACK_JEANS_WHITE_SHOES,
		layered = { ITEMS.BLACK_TSHIRT },
		hair = ITEMS.SHORT_SLEEK_BROWN,
	}),
	-- The DJ, as approved: the only look with headphones.
	look(FEMALE_BUILD, {
		name = "Hina",
		role = DJ,
		skin = SKIN.LIGHT_WARM,
		scales = scales(0.96, 0.74, 0.97, 0.8, 0.25),
		face = ITEMS.SMILING_GIRL,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.BLACK_FEMININE_JEANS, ITEMS.BLACK_TSHIRT, ITEMS.BLACK_HOODED_JACKET },
		hair = ITEMS.BLACK_LONG_STRAIGHT,
		accessories = { ITEMS.BLACK_HEADPHONES },
	}),
}) :: { Look }

-- A look's HumanoidDescription (NpcLooks', with the crowd's torso colour).
function ClubLooks.describe(look: Look): HumanoidDescription
	return NpcLooks.describe(look, TORSO_COLOUR)
end

-- A fresh character for `look`, unparented, whole at rest pose, named look.name (NpcLooks.build).
function ClubLooks.build(look: Look): Model
	return NpcLooks.build(look, TORSO_COLOUR)
end

return table.freeze(ClubLooks)
