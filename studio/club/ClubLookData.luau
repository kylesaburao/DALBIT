--!strict
-- ECLIPSE's looks as data (phases 6e and 5q): the club's dancers and its DJ (ClubLooks wears them) and the club event's
-- looks (EventLooks wears them), in NpcLooks' Look shape (skin, the six body scales and Roblox-made catalogue items, each
-- id beside its catalogue name), with each look's intent: its intended appearance in one line, what its captures are
-- judged against. Pure data: no Roblox API but Color3 for the skins (a plain { R, G, B } stand-in off Roblox), so the
-- offline tests load it.
--
--   ClubLookData.DANCER, .DJ, .EVENT  -- the roles: a pit dancer, the DJ (Hina), an event or VIP floor dancer
--   ClubLookData.KIND                 -- the item kinds (NpcLooks' slot kinds), shared by every look data module
--   ClubLookData.GARMENT              -- the Part garments a look wears (Garments' kinds): { Harness }
--   ClubLookData.ITEMS                -- { [name] = Item }: the shared Roblox-made catalogue items (heads, bodies, faces,
--                                     -- hair, accessories, classic pants, layered clothes), by catalogue name
--   ClubLookData.SHOES                -- { [name] = Shoes }: the shared layered shoe pairs, by bundle
--   ClubLookData.SKIN                 -- { [name] = Rgb }: the shared skin tones
--   ClubLookData.BUILDS               -- { FEMALE: Build, MALE: Build }: each presentation's classic head and body
--   ClubLookData.rgb(r, g, b): Rgb    -- a skin colour from 0-255 channels (Color3 in Roblox, its channels off it)
--   ClubLookData.item(id: number, name: string, kind: string): Item  -- a catalogue item (frozen)
--   ClubLookData.shoes(left: Item, right: Item): Shoes                -- a layered shoe pair (frozen)
--   ClubLookData.scales(height: number, width: number, head: number, proportion: number, bodyType: number): Scales
--                                     -- the six body scales, depth following width (frozen)
--   ClubLookData.look(build: Build, spec: Spec): Look  -- a look: the spec with its build's head and body (frozen)
--   ClubLookData.LOOKS                -- { Look }: the 16 pit dancers (11 women, then 5 men), then Hina, the DJ
--   ClubLookData.B2B_LOOKS            -- { Look }: the two DJs who join Hina in the booth for the club event's B2B
--                                     -- (role DJ; Kit.ClubLife.B2B), in the rotation's order after her
--   ClubLookData.EVENT_LOOKS          -- { Look }: the 12 event looks (8 women, then 4 men), role EVENT, worn by the VIP
--                                     -- floor's dancers (ClubLife) and the club event's extras (Life)
--
-- The direction (the user, 2026-10-30, "Upscale Nightlife"): an upscale club set, never daytime: sleek black, tailored
-- cuts, statement jackets (white leather, a red trench, pinstripe), a few leather harnesses (the Harness Part garment);
-- no hoodies, bucket hats, cargo, sneakers, brands or logos. Hina keeps her approved look (6e); the DJs, and only they, wear headphones.
-- Each pool keeps two women to each man, and every look of a presentation wears one head (the classic Woman or Man
-- Head), which HouseRules.roster splits the pool by. The approved 6e looks keep classic pants (Black Slacks under a
-- skirt reads as dark tights); a look with layered shoes has none, since a classic pants texture paints its own shoes.
-- Items: any Roblox-made catalogue item, priced, free or off sale (6a's round 4, Q13), never an upload or a third
-- party's. No two looks here, in HouseLookData or in StreetLookData share face, hair and skin together.
-- Mirror of studio/club/ClubLookData.luau in the project folder.
local ClubLookData = {}

ClubLookData.DANCER = "Dancer"
ClubLookData.DJ = "Dj"
ClubLookData.EVENT = "Event"

-- A skin colour's channels (Color3's in Roblox, a plain stand-in off it).
export type Rgb = { R: number, G: number, B: number }
-- A Roblox-made catalogue item: its asset id, catalogue name and slot kind (KIND).
export type Item = { id: number, name: string, kind: string }
-- A layered shoe pair: its left and right assets.
export type Shoes = { left: Item, right: Item }
-- The six body scales (depth follows width).
export type Scales = {
	height: number,
	width: number,
	depth: number,
	head: number,
	proportion: number,
	bodyType: number,
}
export type Body = { Torso: Item, LeftArm: Item, RightArm: Item, LeftLeg: Item, RightLeg: Item }
-- A presentation's head and body.
export type Build = {
	head: Item,
	body: Body,
}
-- A look (NpcLooks' Look shape, with its role and intent).
export type Look = {
	name: string,
	role: string,
	skin: Rgb,
	scales: Scales,
	head: Item,
	body: Body,
	face: Item,
	pants: Item?,
	layered: { Item },
	hair: Item,
	accessories: { Item },
	shoes: Shoes?,
	garments: { string },
	intent: string,
}

-- A look as written below (look() adds its build's head and body).
export type Spec = {
	name: string,
	role: string,
	skin: Rgb,
	scales: Scales,
	face: Item,
	pants: Item?,
	layered: { Item },
	hair: Item,
	accessories: { Item }?,
	shoes: Shoes?,
	garments: { string }?,
	intent: string,
}

-- a skin colour: Color3 in Roblox, its channels off it (the offline tests). Which one depends on where it runs, so
-- the cast names the shape both share (Rgb's channels).
local rgb = (
	if Color3 ~= nil
		then Color3.fromRGB
		else function(r: number, g: number, b: number): Rgb
			return table.freeze({ R = r / 255, G = g / 255, B = b / 255 }) :: Rgb
		end
) :: (number, number, number) -> Rgb

-- The item kinds the looks use (NpcLooks' slot kinds: its classic head, face, pants and hair, the body parts' and
-- the layered and rigid accessories' kinds).
local KIND = table.freeze({
	CLASSIC_FACE = "ClassicFace",
	CLASSIC_HEAD = "ClassicHead",
	CLASSIC_PANTS = "ClassicPants",
	DRESS_SKIRT = "DressSkirt",
	FACE = "Face",
	HAIR = "Hair",
	HAT = "Hat",
	JACKET = "Jacket",
	LEFT_ARM = "LeftArm",
	LEFT_LEG = "LeftLeg",
	LEFT_SHOE = "LeftShoe",
	PANTS = "Pants",
	RIGHT_ARM = "RightArm",
	RIGHT_LEG = "RightLeg",
	RIGHT_SHOE = "RightShoe",
	SHIRT = "Shirt",
	SHORTS = "Shorts",
	SWEATER = "Sweater",
	T_SHIRT = "TShirt",
	TORSO = "Torso",
})

-- The constructors cast each frozen record back to its declared type: luau-analyze reads a frozen table's fields as
-- read-only, and the declared types stay plain so every analyzer reads them.
local function item(id: number, name: string, kind: string): Item
	return table.freeze({ id = id, name = name, kind = kind }) :: Item
end

-- The catalogue items the looks use, all made by Roblox, by catalogue name.
local ITEMS = table.freeze({
	-- Classic heads: non-dynamic, so the classic face decal applies.
	WOMAN_HEAD = item(86498113, "Woman Head", KIND.CLASSIC_HEAD),
	MAN_HEAD = item(86498048, "Man Head", KIND.CLASSIC_HEAD),
	-- Roblox's Woman body (R15 parts), for the female looks.
	WOMAN_TORSO = item(86499666, "Woman Torso", KIND.TORSO),
	WOMAN_RIGHT_ARM = item(86499698, "Woman Right Arm", KIND.RIGHT_ARM),
	WOMAN_LEFT_ARM = item(86499716, "Woman Left Arm", KIND.LEFT_ARM),
	WOMAN_LEFT_LEG = item(86499753, "Woman Left Leg", KIND.LEFT_LEG),
	WOMAN_RIGHT_LEG = item(86499793, "Woman Right Leg", KIND.RIGHT_LEG),
	-- Roblox's Man body (R15 parts), for the male looks: layered clothes wrap it as they do the Woman body (on the
	-- default blocky body they balloon into boxes; 6a's TestPlace captures, DECISIONS 6a-29).
	MAN_TORSO = item(86500008, "Man Torso", KIND.TORSO),
	MAN_RIGHT_ARM = item(86500036, "Man Right Arm", KIND.RIGHT_ARM),
	MAN_LEFT_ARM = item(86500054, "Man Left Arm", KIND.LEFT_ARM),
	MAN_LEFT_LEG = item(86500064, "Man Left Leg", KIND.LEFT_LEG),
	MAN_RIGHT_LEG = item(86500078, "Man Right Leg", KIND.RIGHT_LEG),
	-- Classic faces.
	WOMAN_FACE = item(86487766, "Woman Face", KIND.CLASSIC_FACE),
	CLASSIC_FEMALE_FACE = item(4018627046, "Classic Female - Face", KIND.CLASSIC_FACE),
	SMILING_GIRL = item(209994875, "Smiling Girl", KIND.CLASSIC_FACE),
	JOYFUL_SMILE = item(209995366, "Joyful Smile", KIND.CLASSIC_FACE),
	GOOD_INTENTIONED = item(7317793, "Good Intentioned", KIND.CLASSIC_FACE),
	MISSY_FACE = item(86485779, "Missy Face", KIND.CLASSIC_FACE),
	KATE_FACE_86487722 = item(86487722, "Kate Face", KIND.CLASSIC_FACE),
	MAN_FACE = item(86487700, "Man Face", KIND.CLASSIC_FACE),
	SMILE = item(144075659, "Smile", KIND.CLASSIC_FACE),
	CHILL = item(7074764, "Chill", KIND.CLASSIC_FACE),
	CHECK_IT = item(7074786, "Check It", KIND.CLASSIC_FACE),
	MAX_FACE = item(86485370, "Max Face", KIND.CLASSIC_FACE),
	-- Hair.
	BLACK_LONG_STRAIGHT = item(1772372988, "Black Long and Straight Hair", KIND.HAIR),
	BLACK_MESSY_BUN = item(80922251, "Black Messy Bun", KIND.HAIR),
	BLACK_SYMMETRICAL_BOB = item(80922343, "Black Symmetrical Bob", KIND.HAIR),
	BLACK_BUN = item(77800029, "Black Bun", KIND.HAIR),
	PONY_TAIL_BLACK = item(7193442167, "Pony Tail - Black", KIND.HAIR),
	PONY_TAIL_BROWN = item(9244097555, "Pony Tail - Brown", KIND.HAIR),
	WAVY_MIDDLE_PART_BLACK = item(9244111257, "Wavy Middle Part - Black", KIND.HAIR),
	WAVY_MIDDLE_PART_BROWN = item(7193448258, "Wavy Middle Part - Brown", KIND.HAIR),
	SHORT_SLEEK_BLACK = item(9243992729, "Short and Sleek - Black", KIND.HAIR),
	SHORT_SLEEK_BROWN = item(6993758617, "Short and Sleek - Brown", KIND.HAIR),
	SHORT_FRINGE_BLACK = item(7193401217, "Short Fringe - Black", KIND.HAIR),
	SHORT_FRINGE_BROWN = item(9243976603, "Short Fringe - Brown", KIND.HAIR),
	SIDE_PART_BLACK = item(9244021842, "Side Part - Black", KIND.HAIR),
	CURLY_FADE_BLACK = item(7193405096, "Curly Fade - Black", KIND.HAIR),
	-- Accessories: glasses (FaceAccessory) and headphones (HatAccessory).
	THICK_RIMMED_GLASSES = item(62690529, "Thick Rimmed Glasses 3.0", KIND.FACE),
	BLACK_HEADPHONES = item(10467314620, "Black Headphones", KIND.HAT),
	-- Classic pants: plain black. Black Slacks under a skirt reads as dark tights.
	BLACK_SLACKS = item(129459077, "Black Slacks", KIND.CLASSIC_PANTS),
	BLACK_CUFFED_PANTS = item(667684668, "Black Cuffed Pants", KIND.CLASSIC_PANTS),
	-- Layered clothing: tees and tanks.
	BLACK_TSHIRT = item(9118511264, "Basic T-Shirt - Black", KIND.T_SHIRT),
	BLACK_TANK = item(11625093004, "Tank Top - Gray", KIND.T_SHIRT), -- renders black despite its name
	TANK_TOP_RED = item(11625089378, "Tank Top - Red", KIND.T_SHIRT), -- deep burgundy
	TANK_TOP_WHITE = item(11599979943, "Tank Top - White", KIND.T_SHIRT),
	-- Layered clothing: shirts and blouses.
	FANCY_BUTTON_DOWN_GRAY = item(8044136238, "Fancy Button Down - Gray", KIND.SHIRT), -- a mid charcoal despite its name
	PUFFY_V_NECK_BROWN = item(9620976296, "Puffy V-Neck - Brown", KIND.SHIRT), -- deep burgundy
	TIE_FRONT_TOP_WHITE = item(9240752338, "Tie-Front Top - White", KIND.SHIRT),
	-- Layered clothing: knitwear.
	BLACK_KNIT_SWEATER = item(9240757332, "Knit Sweater - Black", KIND.SWEATER),
	GRAY_KNIT_SWEATER = item(9240758221, "Knit Sweater - Gray", KIND.SWEATER),
	-- Layered clothing: jackets and coats.
	BLACK_HOODED_JACKET = item(7272475646, "Outerwear-Jacket-Hoodie-Black", KIND.JACKET), -- Hina's only
	BLACK_LEATHER_JACKET = item(7192549218, "Leather Jacket - Black", KIND.JACKET),
	WHITE_COLLARED_LEATHER_JACKET = item(7192546798, "Collared Leather Jacket - White", KIND.JACKET),
	STRIPED_BUSINESS_COAT = item(8516648620, "Business Coat - Striped Gray", KIND.JACKET),
	BUSINESS_COAT_GRAY = item(8516638468, "Business Coat - Gray", KIND.JACKET), -- dark grey olive
	RED_TRENCH_COAT = item(7192535654, "Trench Coat - Red", KIND.JACKET),
	-- Layered clothing: trousers.
	BLACK_STRAIGHT_LEG = item(7272465495, "Pants-StraightLeg-Black", KIND.PANTS),
	RED_STRAIGHT_LEG = item(7192675256, "Pants-StraightLeg-Red", KIND.PANTS), -- deep red
	BLACK_SLIM_TROUSERS = item(8721962419, "Motorcycle Pants - Black", KIND.PANTS),
	BLACK_WETSUIT_PANTS = item(9120251003, "Wetsuit Pants -  Black", KIND.PANTS), -- sleek black leggings
	-- Layered clothing: skirts and the dress.
	LONG_BLACK_SKIRT = item(9274510026, "Chiffon Skirt - Black", KIND.DRESS_SKIRT),
	BLACK_RUFFLE_SKIRT = item(7192695838, "Skirt-MediumRuffled-Black", KIND.DRESS_SKIRT),
	BLACK_DENIM_MINI = item(9284483200, "Skirt-Jean-Black", KIND.DRESS_SKIRT),
	BLACK_CHECK_MINI = item(7192693221, "Checkered Skirt - Black", KIND.DRESS_SKIRT),
	DANCER_DRESS = item(13813885316, "Dancer Dress", KIND.DRESS_SKIRT), -- a long red wrap dress
})

-- Layered shoe pairs, by bundle: its left and right assets.
local function shoes(left: Item, right: Item): Shoes
	return table.freeze({ left = left, right = right }) :: Shoes
end

local SHOES = table.freeze({
	-- bundle 930, Military Boots - Black: black lace-up combat boots
	MILITARY_BOOTS_BLACK = shoes(
		item(9614836327, "Military Boots - Black - Left", KIND.LEFT_SHOE),
		item(9614841343, "Military Boots - Black - Right", KIND.RIGHT_SHOE)
	),
	-- bundle 902, Flats - Black
	FLATS_BLACK = shoes(
		item(7193104827, "Shoes-Flats-Left-Black", KIND.LEFT_SHOE),
		item(7193106211, "Shoes-Flats-Right-Black", KIND.RIGHT_SHOE)
	),
	-- bundle 907, Dress Shoes - Black
	DRESS_BLACK = shoes(
		item(8044843668, "Dress Shoes - Black - Left", KIND.LEFT_SHOE),
		item(8044852814, "Dress Shoes - Black - Right", KIND.RIGHT_SHOE)
	),
	-- bundle 913, Dress Shoes - B&W: black and white spectators
	DRESS_BW = shoes(
		item(8044838872, "Dress Shoes - B&W - Left", KIND.LEFT_SHOE),
		item(8044840214, "Dress Shoes - B&W - Right", KIND.RIGHT_SHOE)
	),
})

-- The Part garments a look wears (Garments' kinds), dressed by ClubLooks.build.
local HARNESS = "Harness"
local GARMENT = table.freeze({ Harness = HARNESS })

-- One plain colour for the head, arms and legs of a look: the club's six light tones, then six deeper ones (the same
-- twelve as HouseLookData's).
local SKIN = table.freeze({
	PORCELAIN = rgb(245, 228, 214),
	LIGHT_NEUTRAL = rgb(240, 219, 200),
	LIGHT_WARM = rgb(242, 214, 186),
	IVORY = rgb(236, 210, 182),
	LIGHT_BEIGE = rgb(233, 205, 178),
	WARM_BEIGE = rgb(230, 200, 168),
	HONEY = rgb(214, 172, 128),
	TAN = rgb(196, 150, 108),
	CARAMEL = rgb(176, 128, 90),
	BROWN = rgb(140, 96, 68),
	DEEP_BROWN = rgb(108, 72, 52),
})

-- Each presentation's head and body: the classic Woman or Man head (the face decal needs a classic head) and, for
-- the women, Roblox's Woman body; the men, Roblox's Man body. One head per presentation: HouseRules.roster splits a
-- pool by it.
local FEMALE_BUILD = table.freeze({
	head = ITEMS.WOMAN_HEAD,
	body = table.freeze({
		Torso = ITEMS.WOMAN_TORSO,
		LeftArm = ITEMS.WOMAN_LEFT_ARM,
		RightArm = ITEMS.WOMAN_RIGHT_ARM,
		LeftLeg = ITEMS.WOMAN_LEFT_LEG,
		RightLeg = ITEMS.WOMAN_RIGHT_LEG,
	}) :: Body,
}) :: Build
local MALE_BUILD = table.freeze({
	head = ITEMS.MAN_HEAD,
	body = table.freeze({
		Torso = ITEMS.MAN_TORSO,
		LeftArm = ITEMS.MAN_LEFT_ARM,
		RightArm = ITEMS.MAN_RIGHT_ARM,
		LeftLeg = ITEMS.MAN_LEFT_LEG,
		RightLeg = ITEMS.MAN_RIGHT_LEG,
	}) :: Body,
}) :: Build

local function scales(height: number, width: number, head: number, proportion: number, bodyType: number): Scales
	return table.freeze({
		height = height,
		width = width,
		depth = width, -- depth follows width, as the avatar editor scales it
		head = head,
		proportion = proportion,
		bodyType = bodyType,
	}) :: Scales
end

local function look(build: Build, spec: Spec): Look
	return table.freeze({
		name = spec.name,
		role = spec.role,
		skin = spec.skin,
		scales = spec.scales,
		head = build.head,
		body = build.body,
		face = spec.face,
		pants = spec.pants,
		layered = table.freeze(spec.layered) :: { Item },
		hair = spec.hair,
		accessories = table.freeze(spec.accessories or {}) :: { Item },
		shoes = spec.shoes,
		garments = table.freeze(spec.garments or {}) :: { string },
		intent = spec.intent,
	}) :: Look
end

local DANCER, DJ, EVENT = ClubLookData.DANCER, ClubLookData.DJ, ClubLookData.EVENT

-- The pit dancers (11 women, then 5 men), then the DJ. The first twelve are 6e's approved looks; Jiwoo, Aoi, Jiayi,
-- Minjun, Sota and Dohyun are re-dressed out of their hoodies, grey tees and white-shoe jeans (5q's upscale set),
-- keeping their faces, hair, skin and builds.
ClubLookData.LOOKS = table.freeze({
	look(FEMALE_BUILD, {
		name = "Seoyeon",
		role = DANCER,
		skin = SKIN.PORCELAIN,
		scales = scales(0.95, 0.74, 0.97, 0.8, 0.2),
		face = ITEMS.WOMAN_FACE,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.LONG_BLACK_SKIRT, ITEMS.BLACK_KNIT_SWEATER },
		hair = ITEMS.WAVY_MIDDLE_PART_BLACK,
		intent = "Black knit over a long black chiffon skirt and dark tights; wavy black hair; porcelain skin",
	}),
	look(FEMALE_BUILD, {
		name = "Yui",
		role = DANCER,
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.94, 0.72, 0.96, 0.85, 0.25),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.BLACK_TANK, ITEMS.STRIPED_BUSINESS_COAT },
		hair = ITEMS.PONY_TAIL_BLACK,
		accessories = { ITEMS.THICK_RIMMED_GLASSES },
		intent = "Charcoal pinstripe blazer over a black tank and black trousers, thick black frames; black ponytail; "
			.. "light neutral skin",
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
		intent = "Charcoal knit over black trousers; long straight black hair; ivory skin",
	}),
	look(FEMALE_BUILD, {
		name = "Jiwoo",
		role = DANCER,
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.93, 0.76, 0.96, 0.8, 0.2),
		face = ITEMS.JOYFUL_SMILE,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.LONG_BLACK_SKIRT, ITEMS.BLACK_TANK, ITEMS.BLACK_LEATHER_JACKET },
		hair = ITEMS.BLACK_MESSY_BUN,
		intent = "Black leather jacket over a black tank and a long black chiffon skirt with dark tights; black messy "
			.. "bun; light beige skin",
	}),
	look(FEMALE_BUILD, {
		name = "Aoi",
		role = DANCER,
		skin = SKIN.LIGHT_WARM,
		scales = scales(0.95, 0.75, 0.97, 0.7, 0.1),
		face = ITEMS.GOOD_INTENTIONED,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.BLACK_SLIM_TROUSERS, ITEMS.BLACK_TANK, ITEMS.WHITE_COLLARED_LEATHER_JACKET },
		hair = ITEMS.PONY_TAIL_BROWN,
		intent = "White collared leather biker jacket over a black tank and slim black trousers; brown ponytail; "
			.. "light warm skin",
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
		intent = "Charcoal knit over a black ruffled skirt and dark tights; wavy brown hair; light neutral skin",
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
		intent = "Charcoal pinstripe blazer over a black knit and black trousers, thick black frames; sleek black bob; "
			.. "ivory skin",
	}),
	look(FEMALE_BUILD, {
		name = "Jiayi",
		role = DANCER,
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.94, 0.75, 0.97, 0.75, 0.1),
		face = ITEMS.JOYFUL_SMILE,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.DANCER_DRESS },
		hair = ITEMS.WAVY_MIDDLE_PART_BLACK,
		intent = "Long red wrap dress over dark tights: the pit's one red dress; wavy black hair; light beige skin",
	}),
	look(FEMALE_BUILD, {
		name = "Yeonwoo",
		role = DANCER,
		skin = SKIN.WARM_BEIGE,
		scales = scales(0.95, 0.73, 0.97, 0.8, 0.2),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		layered = { ITEMS.BLACK_WETSUIT_PANTS, ITEMS.TANK_TOP_RED },
		hair = ITEMS.BLACK_MESSY_BUN,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		garments = { HARNESS },
		intent = "Matte black strap harness with a steel ring over a burgundy tank, sleek black leggings, black "
			.. "combat boots; black messy bun; warm beige skin",
	}),
	look(FEMALE_BUILD, {
		name = "Sayaka",
		role = DANCER,
		skin = SKIN.PORCELAIN,
		scales = scales(0.93, 0.72, 0.96, 0.85, 0.2),
		face = ITEMS.SMILING_GIRL,
		layered = { ITEMS.BLACK_DENIM_MINI, ITEMS.FANCY_BUTTON_DOWN_GRAY },
		hair = ITEMS.BLACK_SYMMETRICAL_BOB,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Charcoal button-up shirt over a black mini skirt, bare legs, black combat boots; sleek black bob; "
			.. "porcelain skin",
	}),
	look(FEMALE_BUILD, {
		name = "Lan",
		role = DANCER,
		skin = SKIN.HONEY,
		scales = scales(0.96, 0.74, 0.97, 0.75, 0.15),
		face = ITEMS.WOMAN_FACE,
		layered = { ITEMS.LONG_BLACK_SKIRT, ITEMS.TANK_TOP_RED },
		hair = ITEMS.BLACK_LONG_STRAIGHT,
		shoes = SHOES.FLATS_BLACK,
		intent = "Burgundy tank over a long black chiffon skirt, black flats; long straight black hair; honey skin",
	}),
	look(MALE_BUILD, {
		name = "Minjun",
		role = DANCER,
		skin = SKIN.LIGHT_WARM,
		scales = scales(1, 0.86, 1, 0.4, 0.1),
		face = ITEMS.MAN_FACE,
		pants = ITEMS.BLACK_CUFFED_PANTS,
		layered = { ITEMS.FANCY_BUTTON_DOWN_GRAY, ITEMS.STRIPED_BUSINESS_COAT },
		hair = ITEMS.SHORT_FRINGE_BLACK,
		intent = "Charcoal pinstripe blazer over a charcoal shirt and plain black trousers; black short fringe; light "
			.. "warm skin",
	}),
	look(MALE_BUILD, {
		name = "Sota",
		role = DANCER,
		skin = SKIN.PORCELAIN,
		scales = scales(1.02, 0.84, 0.98, 0.4, 0.15),
		face = ITEMS.CHECK_IT,
		pants = ITEMS.BLACK_CUFFED_PANTS,
		layered = { ITEMS.BLACK_TSHIRT, ITEMS.BLACK_LEATHER_JACKET },
		hair = ITEMS.SHORT_FRINGE_BROWN,
		accessories = { ITEMS.THICK_RIMMED_GLASSES },
		intent = "Black leather jacket over a black tee and plain black trousers, thick black frames; brown short "
			.. "fringe; porcelain skin",
	}),
	look(MALE_BUILD, {
		name = "Wei",
		role = DANCER,
		skin = SKIN.IVORY,
		scales = scales(0.99, 0.87, 1, 0.35, 0.1),
		face = ITEMS.SMILE,
		pants = ITEMS.BLACK_CUFFED_PANTS,
		layered = { ITEMS.BLACK_KNIT_SWEATER },
		hair = ITEMS.SHORT_SLEEK_BLACK,
		intent = "Black knit and plain black trousers; short sleek black hair; ivory skin",
	}),
	look(MALE_BUILD, {
		name = "Dohyun",
		role = DANCER,
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(1.01, 0.85, 1, 0.5, 0.2),
		face = ITEMS.CHILL,
		pants = ITEMS.BLACK_CUFFED_PANTS,
		layered = { ITEMS.BLACK_TSHIRT, ITEMS.BUSINESS_COAT_GRAY },
		hair = ITEMS.SHORT_SLEEK_BROWN,
		intent = "Dark grey blazer over a black tee and plain black trousers; short sleek brown hair; light beige skin",
	}),
	look(MALE_BUILD, {
		name = "Kaito",
		role = DANCER,
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(1.02, 0.86, 1, 0.4, 0.15),
		face = ITEMS.CHECK_IT,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.FANCY_BUTTON_DOWN_GRAY },
		hair = ITEMS.SIDE_PART_BLACK,
		shoes = SHOES.DRESS_BLACK,
		garments = { HARNESS },
		intent = "Matte black strap harness with a steel ring over a charcoal button-up, black trousers, black dress "
			.. "shoes; black side part; light neutral skin",
	}),
	-- The DJ, as approved: the only look with headphones.
	look(FEMALE_BUILD, {
		name = "Hina",
		role = DJ,
		skin = SKIN.LIGHT_WARM,
		scales = scales(0.96, 0.74, 0.97, 0.8, 0.25),
		face = ITEMS.SMILING_GIRL,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.BLACK_TSHIRT, ITEMS.BLACK_HOODED_JACKET },
		hair = ITEMS.BLACK_LONG_STRAIGHT,
		accessories = { ITEMS.BLACK_HEADPHONES },
		intent = "The DJ: black hooded jacket over a black tee and black trousers, black headphones; long straight "
			.. "black hair; light warm skin",
	}),
})

-- The B2B DJs (brief 18 item 14): with Hina, three DJs sharing the booth through the club event, each a different
-- upscale-nightlife take, each in black headphones like hers.
ClubLookData.B2B_LOOKS = table.freeze({
	look(FEMALE_BUILD, {
		name = "Yena",
		role = DJ,
		skin = SKIN.HONEY,
		scales = scales(0.97, 0.75, 0.97, 0.8, 0.2),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		layered = { ITEMS.BLACK_WETSUIT_PANTS, ITEMS.BLACK_TANK, ITEMS.STRIPED_BUSINESS_COAT },
		hair = ITEMS.WAVY_MIDDLE_PART_BLACK,
		accessories = { ITEMS.BLACK_HEADPHONES },
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "A DJ: charcoal pinstripe blazer over a black tank and sleek black leggings, black combat boots, "
			.. "black headphones; wavy black middle-part hair; honey skin",
	}),
	look(MALE_BUILD, {
		name = "Riku",
		role = DJ,
		skin = SKIN.TAN,
		scales = scales(1.02, 0.86, 1, 0.4, 0.15),
		face = ITEMS.MAN_FACE,
		layered = { ITEMS.BLACK_SLIM_TROUSERS, ITEMS.BLACK_KNIT_SWEATER, ITEMS.BLACK_LEATHER_JACKET },
		hair = ITEMS.SHORT_SLEEK_BROWN,
		accessories = { ITEMS.BLACK_HEADPHONES, ITEMS.THICK_RIMMED_GLASSES },
		shoes = SHOES.DRESS_BLACK,
		intent = "A DJ: black leather jacket over a black knit and slim black trousers, black dress shoes, black "
			.. "headphones and thick-rimmed glasses; short sleek brown hair; tan skin",
	}),
})

-- The club event's looks (8 women, then 4 men): the same upscale direction, louder: combat boots, white leather, the
-- red trench, harnesses.
ClubLookData.EVENT_LOOKS = table.freeze({
	look(FEMALE_BUILD, {
		name = "Nara",
		role = EVENT,
		skin = SKIN.TAN,
		scales = scales(0.94, 0.73, 0.97, 0.8, 0.2),
		face = ITEMS.JOYFUL_SMILE,
		layered = { ITEMS.BLACK_DENIM_MINI, ITEMS.TANK_TOP_WHITE },
		hair = ITEMS.WAVY_MIDDLE_PART_BROWN,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		garments = { HARNESS },
		intent = "Matte black strap harness with a steel ring over a white tank, black mini skirt, black combat "
			.. "boots; wavy brown hair; tan skin",
	}),
	look(FEMALE_BUILD, {
		name = "Haerin",
		role = EVENT,
		skin = SKIN.PORCELAIN,
		scales = scales(0.96, 0.74, 0.97, 0.75, 0.15),
		face = ITEMS.GOOD_INTENTIONED,
		layered = { ITEMS.BLACK_WETSUIT_PANTS, ITEMS.BLACK_TSHIRT, ITEMS.WHITE_COLLARED_LEATHER_JACKET },
		hair = ITEMS.BLACK_LONG_STRAIGHT,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "White collared leather biker jacket over a black tee and sleek black leggings, black combat boots; "
			.. "long straight black hair; porcelain skin",
	}),
	look(FEMALE_BUILD, {
		name = "Sena",
		role = EVENT,
		skin = SKIN.LIGHT_WARM,
		scales = scales(0.95, 0.75, 0.97, 0.75, 0.2),
		face = ITEMS.MISSY_FACE,
		layered = { ITEMS.BLACK_WETSUIT_PANTS, ITEMS.BLACK_TANK, ITEMS.RED_TRENCH_COAT },
		hair = ITEMS.BLACK_MESSY_BUN,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Long red trench open over a black tank and sleek black leggings, black combat boots; black messy "
			.. "bun; light warm skin",
	}),
	look(FEMALE_BUILD, {
		name = "Yuki",
		role = EVENT,
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.93, 0.72, 0.96, 0.85, 0.25),
		face = ITEMS.SMILING_GIRL,
		layered = { ITEMS.BLACK_RUFFLE_SKIRT, ITEMS.TANK_TOP_RED },
		hair = ITEMS.PONY_TAIL_BLACK,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		garments = { HARNESS },
		intent = "Matte black strap harness with a steel ring over a burgundy tank, black ruffled mini, black combat "
			.. "boots; black ponytail; light beige skin",
	}),
	look(FEMALE_BUILD, {
		name = "Hyewon",
		role = EVENT,
		skin = SKIN.CARAMEL,
		scales = scales(0.97, 0.75, 0.97, 0.75, 0.15),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		layered = { ITEMS.RED_STRAIGHT_LEG, ITEMS.FANCY_BUTTON_DOWN_GRAY, ITEMS.BLACK_LEATHER_JACKET },
		hair = ITEMS.BLACK_BUN,
		shoes = SHOES.FLATS_BLACK,
		intent = "Black leather jacket over a charcoal shirt and deep red trousers, black flats; black bun; caramel "
			.. "skin",
	}),
	look(FEMALE_BUILD, {
		name = "Soomin",
		role = EVENT,
		skin = SKIN.BROWN,
		scales = scales(0.95, 0.74, 0.97, 0.8, 0.2),
		face = ITEMS.KATE_FACE_86487722,
		layered = { ITEMS.LONG_BLACK_SKIRT, ITEMS.TIE_FRONT_TOP_WHITE, ITEMS.BLACK_LEATHER_JACKET },
		hair = ITEMS.BLACK_SYMMETRICAL_BOB,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Black leather jacket over a white tie-front top and a long black chiffon skirt, black combat boots; "
			.. "sleek black bob; brown skin",
	}),
	look(FEMALE_BUILD, {
		name = "Ayaka",
		role = EVENT,
		skin = SKIN.IVORY,
		scales = scales(0.94, 0.73, 0.96, 0.8, 0.2),
		face = ITEMS.WOMAN_FACE,
		layered = { ITEMS.BLACK_CHECK_MINI, ITEMS.PUFFY_V_NECK_BROWN },
		hair = ITEMS.PONY_TAIL_BROWN,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Deep burgundy V-neck blouse over a charcoal check mini, black combat boots; brown ponytail; ivory "
			.. "skin",
	}),
	look(FEMALE_BUILD, {
		name = "Lina",
		role = EVENT,
		skin = SKIN.DEEP_BROWN,
		scales = scales(0.96, 0.75, 0.97, 0.75, 0.15),
		face = ITEMS.JOYFUL_SMILE,
		layered = { ITEMS.LONG_BLACK_SKIRT, ITEMS.FANCY_BUTTON_DOWN_GRAY },
		hair = ITEMS.BLACK_SYMMETRICAL_BOB,
		shoes = SHOES.FLATS_BLACK,
		garments = { HARNESS },
		intent = "Matte black strap harness with a steel ring over a charcoal shirt, long black chiffon skirt, black "
			.. "flats; sleek black bob; deep brown skin",
	}),
	look(MALE_BUILD, {
		name = "Ren",
		role = EVENT,
		skin = SKIN.IVORY,
		scales = scales(1.01, 0.85, 1, 0.4, 0.15),
		face = ITEMS.CHILL,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.TANK_TOP_WHITE },
		hair = ITEMS.SHORT_FRINGE_BLACK,
		shoes = SHOES.DRESS_BLACK,
		garments = { HARNESS },
		intent = "Matte black strap harness with a steel ring over a white tank, black trousers, black dress shoes; "
			.. "black short fringe; ivory skin",
	}),
	look(MALE_BUILD, {
		name = "Jihoon",
		role = EVENT,
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(1, 0.87, 1, 0.4, 0.1),
		face = ITEMS.SMILE,
		layered = { ITEMS.BLACK_SLIM_TROUSERS, ITEMS.BLACK_KNIT_SWEATER, ITEMS.WHITE_COLLARED_LEATHER_JACKET },
		hair = ITEMS.SIDE_PART_BLACK,
		shoes = SHOES.DRESS_BW,
		intent = "White collared leather biker jacket over a black knit and slim black trousers, black and white "
			.. "spectator shoes; black side part; light beige skin",
	}),
	look(MALE_BUILD, {
		name = "Haruto",
		role = EVENT,
		skin = SKIN.PORCELAIN,
		scales = scales(1.03, 0.85, 1, 0.45, 0.15),
		face = ITEMS.MAX_FACE,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.FANCY_BUTTON_DOWN_GRAY, ITEMS.RED_TRENCH_COAT },
		hair = ITEMS.SHORT_SLEEK_BLACK,
		shoes = SHOES.DRESS_BLACK,
		intent = "Long red trench over a charcoal shirt and black trousers, black dress shoes; short sleek black hair; "
			.. "porcelain skin",
	}),
	look(MALE_BUILD, {
		name = "Jun",
		role = EVENT,
		skin = SKIN.CARAMEL,
		scales = scales(1.02, 0.88, 1, 0.4, 0.15),
		face = ITEMS.CHECK_IT,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.BLACK_TSHIRT, ITEMS.STRIPED_BUSINESS_COAT },
		hair = ITEMS.CURLY_FADE_BLACK,
		shoes = SHOES.DRESS_BW,
		intent = "Charcoal pinstripe blazer over a black tee and black trousers, black and white spectator shoes; "
			.. "black curly fade; caramel skin",
	}),
})

ClubLookData.KIND = KIND
ClubLookData.GARMENT = GARMENT
ClubLookData.ITEMS = ITEMS
ClubLookData.SHOES = SHOES
ClubLookData.SKIN = SKIN
ClubLookData.BUILDS = table.freeze({ FEMALE = FEMALE_BUILD, MALE = MALE_BUILD })
ClubLookData.rgb = rgb
ClubLookData.item = item
ClubLookData.shoes = shoes
ClubLookData.scales = scales
ClubLookData.look = look

return table.freeze(ClubLookData)
