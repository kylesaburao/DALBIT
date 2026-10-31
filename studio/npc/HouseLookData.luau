-- The house's looks as data (phase 6a): the customers' pool and the staff's uniforms in NpcLooks' Look shape (skin,
-- the six body scales and Roblox-made catalogue items, each id beside its catalogue name), with a pair of layered
-- shoes, the uniforms' Part garments (Garments' kinds) and each look's intent: its intended appearance in one line,
-- what its captures are judged against. Pure data: no Roblox API but Color3 for the skins (a plain { R, G, B } stand-in off
-- Roblox), so the offline tests load it. HouseLooks wears it on characters.
--
--   HouseLookData.CUSTOMERS  -- { Look }: the 56 polished evening looks: catalog.md section 4's 40 (the user's round 2,
--                            -- Q8, with shoes), then 16 going-out looks (5q, "Upscale Nightlife")
--   HouseLookData.STAFF      -- { [uniform] = { Look } }: per uniform key (a Kit.Npc.Staff entry's look), its looks,
--                            -- worn again where the roster has more staff in it (HouseRules.staffLooks); each look's
--                            -- role is its uniform key. Within a uniform the looks share the uniform's pieces and
--                            -- differ in face, hair, skin and build.
--
-- Items: any Roblox-made catalogue item, priced, free or off sale (the user's round 4, Q13), never an upload or a
-- third party's; the uniforms' apron, chef coat front and waistcoat are Part garments (Q14); shoes are a shoe bundle's
-- two layered assets (Q15). No two looks here or in ClubLooks share face, hair and skin together.
-- Mirror of studio/npc/HouseLookData.luau in the project folder.
local HouseLookData = {}

-- a skin colour: Color3 in Roblox, its channels off it (the offline tests)
local rgb = if Color3
	then Color3.fromRGB
	else function(r: number, g: number, b: number)
		return table.freeze({ R = r / 255, G = g / 255, B = b / 255 })
	end

local function item(id: number, name: string, kind: string)
	return table.freeze({ id = id, name = name, kind = kind })
end

-- The catalogue items the looks use, all made by Roblox, by catalogue name (a name two items share carries the id).
local ITEMS = table.freeze({
	-- Classic heads: non-dynamic, so the classic face decal applies.
	MAN_HEAD = item(86498048, "Man Head", "ClassicHead"),
	NEOCLASSIC_MALE_V2_HEAD = item(4637163809, "NeoClassic Male v2 - Head", "ClassicHead"),
	WOMAN_HEAD = item(86498113, "Woman Head", "ClassicHead"),
	-- Roblox's Woman body (R15 parts), for the female looks.
	WOMAN_TORSO = item(86499666, "Woman Torso", "Torso"),
	WOMAN_RIGHT_ARM = item(86499698, "Woman Right Arm", "RightArm"),
	WOMAN_LEFT_ARM = item(86499716, "Woman Left Arm", "LeftArm"),
	WOMAN_LEFT_LEG = item(86499753, "Woman Left Leg", "LeftLeg"),
	WOMAN_RIGHT_LEG = item(86499793, "Woman Right Leg", "RightLeg"),
	-- Roblox's Man body (R15 parts), for the male looks: layered clothes wrap its arms and torso as they do the
	-- Woman body's (on the default blocky body they balloon into boxes; TestPlace captures, 2026-10-30).
	MAN_TORSO = item(86500008, "Man Torso", "Torso"),
	MAN_RIGHT_ARM = item(86500036, "Man Right Arm", "RightArm"),
	MAN_LEFT_ARM = item(86500054, "Man Left Arm", "LeftArm"),
	MAN_LEFT_LEG = item(86500064, "Man Left Leg", "LeftLeg"),
	MAN_RIGHT_LEG = item(86500078, "Man Right Leg", "RightLeg"),
	-- Classic faces.
	CHILL = item(7074764, "Chill", "ClassicFace"),
	GOOD_INTENTIONED = item(7317793, "Good Intentioned", "ClassicFace"),
	JOYFUL_SMILE = item(209995366, "Joyful Smile", "ClassicFace"),
	SMILING_GIRL = item(209994875, "Smiling Girl", "ClassicFace"),
	CLASSIC_FEMALE_FACE = item(4018627046, "Classic Female - Face", "ClassicFace"),
	DR_SMYTH_FACE_86487660 = item(86487660, "Dr. Smyth Face", "ClassicFace"),
	DR_SMYTH_FACE_76382978 = item(76382978, "Dr. Smyth Face", "ClassicFace"),
	HONEY_FACE = item(76385104, "Honey Face", "ClassicFace"),
	KATE_FACE_86487722 = item(86487722, "Kate Face", "ClassicFace"),
	KATE_FACE_76383635 = item(76383635, "Kate Face", "ClassicFace"),
	LUMBER_JESSIE_FACE = item(5832658029, "Lumber Jessie - Face", "ClassicFace"),
	LUMBER_JOE_FACE = item(5830113805, "Lumber Joe - Face", "ClassicFace"),
	MAN_FACE = item(86487700, "Man Face", "ClassicFace"),
	MAX_FACE = item(86485370, "Max Face", "ClassicFace"),
	MISSY_FACE = item(86485779, "Missy Face", "ClassicFace"),
	SMILE = item(144075659, "Smile", "ClassicFace"),
	WOMAN_FACE = item(86487766, "Woman Face", "ClassicFace"),
	-- Hair.
	BLACK_BUN = item(77800029, "Black Bun", "Hair"),
	BLACK_SYMMETRICAL_BOB = item(80922343, "Black Symmetrical Bob", "Hair"),
	BRAIDED_HAIR_BLACK = item(7193454569, "Braided Hair - Black", "Hair"),
	BRAIDED_HAIR_COOL_BROWN = item(9244150641, "Braided Hair - Cool Brown", "Hair"),
	BRUNETTE_BUN = item(74970636, "Brunette Bun", "Hair"),
	CURLY_AFRO_BLACK = item(7193450455, "Curly Afro - Black", "Hair"),
	CURLY_AFRO_COOL_BROWN = item(7193451306, "Curly Afro - Cool Brown", "Hair"),
	CURLY_FADE_BLACK = item(7193405096, "Curly Fade - Black", "Hair"),
	CURLY_FADE_BROWN = item(9244010432, "Curly Fade - Brown", "Hair"),
	HAIR_FEMALE_003_BLACK = item(7272457755, "Hair-Female-003-Black", "Hair"),
	HAIR_MALE_001_BRUNETTE = item(7272461228, "Hair-Male-001-Brunette", "Hair"),
	LONG_BRUNETTE_HAIR = item(12272146163, "Long Brunette Hair", "Hair"),
	MEDIUM_MIDDLE_PART_BLACK = item(9244089488, "Medium Middle Part - Black", "Hair"),
	MEDIUM_MIDDLE_PART_BLONDE = item(7193424874, "Medium Middle Part - Blonde", "Hair"),
	MEDIUM_MIDDLE_PART_BROWN = item(7193437847, "Medium Middle Part - Brown", "Hair"),
	PONY_TAIL_BLACK = item(7193442167, "Pony Tail - Black", "Hair"),
	PONY_TAIL_BLONDE = item(9244095135, "Pony Tail - Blonde", "Hair"),
	PONY_TAIL_BROWN = item(9244097555, "Pony Tail - Brown", "Hair"),
	SHORT_CURLS_BLACK = item(7193452166, "Short Curls - Black", "Hair"),
	SHORT_FRINGE_BLACK = item(7193401217, "Short Fringe - Black", "Hair"),
	SHORT_FRINGE_BLONDE = item(7193397693, "Short Fringe - Blonde", "Hair"),
	SHORT_AND_SLEEK_BLACK = item(9243992729, "Short and Sleek - Black", "Hair"),
	SHORT_AND_SLEEK_BLONDE = item(9243987340, "Short and Sleek - Blonde", "Hair"),
	SHORT_AND_SLEEK_RED = item(9243995099, "Short and Sleek - Red", "Hair"),
	SIDE_PART_BLACK = item(9244021842, "Side Part - Black", "Hair"),
	SIDE_PART_BLONDE = item(7193386173, "Side Part - Blonde", "Hair"),
	SIDE_PART_BROWN = item(7193419595, "Side Part - Brown", "Hair"),
	SIDESWEPT_DREADS_BLACK = item(9174355709, "Sideswept Dreads - Black", "Hair"),
	SIDESWEPT_DREADS_BROWN = item(9244070571, "Sideswept Dreads - Brown", "Hair"),
	STRAIGHT_BANGS_BLACK = item(6993754725, "Straight Bangs - Black", "Hair"),
	STRAIGHT_BANGS_BLONDE = item(7193448988, "Straight Bangs - Blonde", "Hair"),
	STRAIGHT_BANGS_BROWN = item(7193449810, "Straight Bangs - Brown", "Hair"),
	SURFER_BLACK = item(9174353649, "Surfer - Black", "Hair"),
	SURFER_BROWN = item(9244033194, "Surfer - Brown", "Hair"),
	TOP_KNOT_BLACK = item(9174354743, "Top Knot - Black", "Hair"),
	TOP_KNOT_BROWN = item(9244060144, "Top Knot - Brown", "Hair"),
	WAVY_MIDDLE_PART_BLACK = item(9244111257, "Wavy Middle Part - Black", "Hair"),
	-- Glasses (FaceAccessory).
	HAND_KNIT_FRAMES = item(3757806807, "Hand Knit Frames", "Face"),
	JACOBS_GLASSES = item(10726961669, "Jacob's Glasses", "Face"),
	OAKLEYS_GLASSES = item(301820724, "Oakley's Glasses", "Face"),
	-- Layered clothing: tees and tanks.
	BASIC_T_SHIRT_BLACK = item(9118511264, "Basic T-Shirt - Black", "TShirt"),
	BASIC_T_SHIRT_GRAY = item(9112474888, "Basic T-Shirt - Gray", "TShirt"),
	TANK_TOP_BLUE = item(11572102984, "Tank Top - Blue", "TShirt"), -- deep navy
	TANK_TOP_RED = item(11625089378, "Tank Top - Red", "TShirt"), -- deep burgundy
	TANK_TOP_GRAY_11625093004 = item(11625093004, "Tank Top - Gray", "TShirt"), -- renders black despite its name
	TANK_TOP_WHITE = item(11599979943, "Tank Top - White", "TShirt"),
	-- Layered clothing: shirts and blouses.
	FANCY_BUTTON_DOWN_GRAY = item(8044136238, "Fancy Button Down - Gray", "Shirt"), -- a mid charcoal despite its name
	FANCY_BUTTON_DOWN_PINK = item(8044152322, "Fancy Button Down - Pink", "Shirt"),
	FANCY_BUTTON_DOWN_STRIPED_BLUE = item(8044130718, "Fancy Button Down - Striped Blue", "Shirt"),
	PUFFY_V_NECK_BROWN = item(9620976296, "Puffy V-Neck - Brown", "Shirt"),
	PUFFY_V_NECK_TAN = item(9728263448, "Puffy V-Neck - Tan", "Shirt"),
	-- a ROBLOX patch on the left chest pocket, under the chef front and the waistcoat
	ROBLOX_BUTTON_DOWN_WHITE = item(9620971739, "Roblox Button Down - White", "Shirt"),
	RUFFLED_V_NECK_WHITE = item(9621010876, "Ruffled V-Neck - White", "Shirt"),
	-- a very pale slate blue
	SHIRT_DRESS_SHIRT_PASTEL_BLUE = item(8044144258, "Shirt - Dress Shirt - Pastel Blue", "Shirt"),
	TIE_FRONT_TOP_WHITE = item(9240752338, "Tie-Front Top - White", "Shirt"),
	-- Layered clothing: knitwear.
	KNIT_SWEATER_BEIGE = item(6984769289, "Knit Sweater - Beige", "Sweater"),
	KNIT_SWEATER_BLACK = item(9240757332, "Knit Sweater - Black", "Sweater"),
	KNIT_SWEATER_GRAY = item(9240758221, "Knit Sweater - Gray", "Sweater"),
	-- Layered clothing: jackets and coats.
	BUSINESS_COAT_GRAY = item(8516638468, "Business Coat - Gray", "Jacket"),
	BUSINESS_COAT_SALMON = item(8516655378, "Business Coat - Salmon", "Jacket"),
	BUSINESS_COAT_STRIPED_GRAY = item(8516648620, "Business Coat - Striped Gray", "Jacket"),
	COLLARED_LEATHER_JACKET_BROWN = item(7192547628, "Collared Leather Jacket - Brown", "Jacket"),
	COLLARED_LEATHER_JACKET_WHITE = item(7192546798, "Collared Leather Jacket - White", "Jacket"),
	LEATHER_JACKET_BLACK = item(7192549218, "Leather Jacket - Black", "Jacket"),
	LEATHER_JACKET_BROWN = item(6984767443, "Leather Jacket - Brown", "Jacket"),
	TRENCH_COAT_BEIGE = item(7192532009, "Trench Coat - Beige", "Jacket"),
	TRENCH_COAT_WHITE = item(8648380153, "Trench Coat - White", "Jacket"),
	TRENCH_COAT_RED = item(7192535654, "Trench Coat - Red", "Jacket"),
	-- Layered clothing: trousers.
	MOTORCYCLE_PANTS_BLACK = item(8721962419, "Motorcycle Pants - Black", "Pants"),
	PANTS_STRAIGHTLEG_BLACK = item(7272465495, "Pants-StraightLeg-Black", "Pants"),
	PANTS_STRAIGHTLEG_GREEN = item(7272483155, "Pants-StraightLeg-Green", "Pants"),
	PANTS_STRAIGHTLEG_WHITE = item(7272464582, "Pants-StraightLeg-White", "Pants"),
	PANTS_STRAIGHTLEG_RED = item(7192675256, "Pants-StraightLeg-Red", "Pants"), -- deep red
	PANTS_TARTAN_GREY = item(7192679765, "Pants-Tartan-Grey", "Pants"),
	WETSUIT_PANTS_BLACK = item(9120251003, "Wetsuit Pants -  Black", "Pants"), -- sleek black leggings
	-- Layered clothing: skirts and the dress.
	CHECKERED_SKIRT_BLACK = item(7192693221, "Checkered Skirt - Black", "DressSkirt"),
	CHIFFON_SKIRT_BLACK = item(9274510026, "Chiffon Skirt - Black", "DressSkirt"),
	CHIFFON_SKIRT_LIGHT_YELLOW = item(9274520393, "Chiffon Skirt - Light Yellow", "DressSkirt"),
	CHIFFON_SKIRT_WHITE = item(9274526172, "Chiffon Skirt - White", "DressSkirt"),
	DANCER_DRESS = item(13813885316, "Dancer Dress", "DressSkirt"),
	-- reads black, a blue drawstring
	LC_SKIRT_CHIFFON_BLUE_001_ACCESSORY = item(6984783250, "LC_Skirt_Chiffon-Blue_001_Accessory", "DressSkirt"),
	LONG_RUFFLE_SKIRT_WHITE = item(9240776381, "Long Ruffle Skirt - White", "DressSkirt"),
	SKIRT_JEAN_BLACK = item(9284483200, "Skirt-Jean-Black", "DressSkirt"),
	SKIRT_MEDIUMRUFFLED_BLACK = item(7192695838, "Skirt-MediumRuffled-Black", "DressSkirt"),
})

-- Layered shoe pairs, by bundle: its left and right assets.
local function shoes(left, right)
	return table.freeze({ left = left, right = right })
end

local SHOES = table.freeze({
	-- bundle 907, Dress Shoes - Black
	DRESS_BLACK = shoes(
		item(8044843668, "Dress Shoes - Black - Left", "LeftShoe"),
		item(8044852814, "Dress Shoes - Black - Right", "RightShoe")
	),
	-- bundle 925, Dress Shoes - Brown
	DRESS_BROWN = shoes(
		item(8044823721, "Dress Shoes - Brown - Left", "LeftShoe"),
		item(8044826993, "Dress Shoes - Brown - Right", "RightShoe")
	),
	-- bundle 902, Flats - Black
	FLATS_BLACK = shoes(
		item(7193104827, "Shoes-Flats-Left-Black", "LeftShoe"),
		item(7193106211, "Shoes-Flats-Right-Black", "RightShoe")
	),
	-- bundle 910, Flats - Beige
	FLATS_BEIGE = shoes(
		item(9538147267, "Flats - Beige - Left", "LeftShoe"),
		item(9538149777, "Flats - Beige - Right", "RightShoe")
	),
	-- bundle 896, Sneakers - White
	SNEAKERS_WHITE = shoes(
		item(9482987287, "Sneakers - White - Left", "LeftShoe"),
		item(9482991343, "Sneakers - White - Right", "RightShoe")
	),
	-- bundle 913, Dress Shoes - B&W: black and white spectators
	DRESS_BW = shoes(
		item(8044838872, "Dress Shoes - B&W - Left", "LeftShoe"),
		item(8044840214, "Dress Shoes - B&W - Right", "RightShoe")
	),
	-- bundle 930, Military Boots - Black: black lace-up combat boots
	MILITARY_BOOTS_BLACK = shoes(
		item(9614836327, "Military Boots - Black - Left", "LeftShoe"),
		item(9614841343, "Military Boots - Black - Right", "RightShoe")
	),
	-- bundle 916, Work Boots - Black
	WORK_BOOTS_BLACK = shoes(
		item(9542395442, "Work Boots - Black - Left", "LeftShoe"),
		item(9542450828, "Work Boots - Black - Right", "RightShoe")
	),
})

-- One plain colour for the head, arms and legs of a look: the club's six light tones, then six deeper ones.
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
	EBONY = rgb(78, 52, 40),
})

-- No classic pants: a classic pants texture paints its own shoes and cloth on the legs, which show under the layered
-- shoes and skirts (Black Jeans painted tan boots and grey denim there; TestPlace captures, 2026-10-30). The legs are
-- the look's skin under its layered clothes.

-- Each presentation's head and body: the classic Woman or Man head (the face decal needs a classic head) and, for the
-- women, Roblox's Woman body; for the men, Roblox's Man body, one with the rounder NeoClassic head.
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
local MALE_BODY = table.freeze({
	Torso = ITEMS.MAN_TORSO,
	LeftArm = ITEMS.MAN_LEFT_ARM,
	RightArm = ITEMS.MAN_RIGHT_ARM,
	LeftLeg = ITEMS.MAN_LEFT_LEG,
	RightLeg = ITEMS.MAN_RIGHT_LEG,
})
local MALE_BUILD = table.freeze({ head = ITEMS.MAN_HEAD, body = MALE_BODY })
local ROUND_MALE_BUILD = table.freeze({ head = ITEMS.NEOCLASSIC_MALE_V2_HEAD, body = MALE_BODY })

-- The scales a presentation shares (as the club's): head, proportion and body type; each look gives height and width.
local FEMALE_SHAPE = table.freeze({ head = 0.97, proportion = 0.75, bodyType = 0.15 })
local MALE_SHAPE = table.freeze({ head = 1, proportion = 0.4, bodyType = 0.15 })

local function scales(height: number, width: number, shape)
	return table.freeze({
		height = height,
		width = width,
		depth = width, -- depth follows width, as the avatar editor scales it
		head = shape.head,
		proportion = shape.proportion,
		bodyType = shape.bodyType,
	})
end

local function look(build, spec)
	return table.freeze({
		name = spec.name,
		role = spec.role,
		skin = spec.skin,
		scales = spec.scales,
		head = build.head,
		body = build.body,
		face = spec.face,
		layered = table.freeze(spec.layered),
		hair = spec.hair,
		accessories = table.freeze(spec.accessories or {}),
		shoes = spec.shoes,
		garments = table.freeze(spec.garments or {}),
		intent = spec.intent,
	})
end

-- The customers: catalog.md section 4's 40 in order (21 women, then 19 men), then 5q's 16 going-out looks (9 women,
-- then 7 men). Polished evening wear (the user, 2026-10-30: the house shifts to going-out wear): flats, dress shoes or
-- combat boots, never sneakers, canvas shoes or work boots; the house's parties also go on to ECLIPSE.
HouseLookData.CUSTOMERS = table.freeze({
	look(FEMALE_BUILD, {
		name = "Eunji",
		skin = SKIN.IVORY,
		scales = scales(0.95, 0.74, FEMALE_SHAPE),
		face = ITEMS.KATE_FACE_86487722,
		layered = { ITEMS.CHIFFON_SKIRT_WHITE, ITEMS.PUFFY_V_NECK_TAN },
		hair = ITEMS.MEDIUM_MIDDLE_PART_BROWN,
		shoes = SHOES.FLATS_BEIGE,
		intent = "White chiffon skirt and a dusty pink V-neck blouse; brown shoulder-length hair; beige flats; ivory skin",
	}),
	look(FEMALE_BUILD, {
		name = "Soyeon",
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.94, 0.72, FEMALE_SHAPE),
		face = ITEMS.MISSY_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.KNIT_SWEATER_BEIGE, ITEMS.TRENCH_COAT_BEIGE },
		hair = ITEMS.STRAIGHT_BANGS_BLACK,
		shoes = SHOES.FLATS_BLACK,
		intent = "Camel trench over a cream knit and black trousers; long black hair with bangs; black flats; light "
			.. "neutral skin",
	}),
	look(FEMALE_BUILD, {
		name = "Nayoung",
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.96, 0.75, FEMALE_SHAPE),
		face = ITEMS.HONEY_FACE,
		layered = { ITEMS.SKIRT_JEAN_BLACK, ITEMS.RUFFLED_V_NECK_WHITE },
		hair = ITEMS.PONY_TAIL_BLACK,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Black denim mini with a white ruffled blouse; high black ponytail; black combat boots; light beige skin",
	}),
	look(FEMALE_BUILD, {
		name = "Chaeyoung",
		skin = SKIN.PORCELAIN,
		scales = scales(0.93, 0.73, FEMALE_SHAPE),
		face = ITEMS.KATE_FACE_76383635,
		layered = { ITEMS.DANCER_DRESS },
		hair = ITEMS.BRAIDED_HAIR_BLACK,
		shoes = SHOES.FLATS_BLACK,
		intent = "The evening dress: long red wrap dress, black braided bob; the one saturated look; black flats; "
			.. "porcelain skin",
	}),
	look(FEMALE_BUILD, {
		name = "Hyejin",
		skin = SKIN.LIGHT_WARM,
		scales = scales(0.95, 0.76, FEMALE_SHAPE),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.TIE_FRONT_TOP_WHITE, ITEMS.BUSINESS_COAT_GRAY },
		hair = ITEMS.MEDIUM_MIDDLE_PART_BLACK,
		shoes = SHOES.FLATS_BLACK,
		intent = "Grey blazer over a white tie-front top and black trousers; black medium hair with a middle part; "
			.. "black flats; light warm skin",
	}),
	look(FEMALE_BUILD, {
		name = "Mina",
		skin = SKIN.WARM_BEIGE,
		scales = scales(0.97, 0.76, FEMALE_SHAPE),
		face = ITEMS.LUMBER_JESSIE_FACE,
		layered = { ITEMS.CHIFFON_SKIRT_BLACK, ITEMS.KNIT_SWEATER_GRAY },
		hair = ITEMS.HAIR_FEMALE_003_BLACK,
		shoes = SHOES.FLATS_BLACK,
		intent = "Charcoal knit over a long black chiffon skirt; long sleek black hair; black flats; warm beige skin",
	}),
	look(FEMALE_BUILD, {
		name = "Suhyun",
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.94, 0.72, FEMALE_SHAPE),
		face = ITEMS.WOMAN_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_WHITE, ITEMS.PUFFY_V_NECK_BROWN },
		hair = ITEMS.BLACK_SYMMETRICAL_BOB,
		shoes = SHOES.FLATS_BEIGE,
		intent = "White trousers with a burgundy V-neck blouse; sleek black bob; beige flats; light neutral skin",
	}),
	look(FEMALE_BUILD, {
		name = "Yerin",
		skin = SKIN.IVORY,
		scales = scales(0.92, 0.73, FEMALE_SHAPE),
		face = ITEMS.MISSY_FACE,
		layered = { ITEMS.SKIRT_MEDIUMRUFFLED_BLACK, ITEMS.KNIT_SWEATER_BLACK },
		hair = ITEMS.STRAIGHT_BANGS_BROWN,
		shoes = SHOES.FLATS_BLACK,
		intent = "Black knit over a black ruffled skirt; brown hair with bangs; black flats; ivory skin",
	}),
	look(FEMALE_BUILD, {
		name = "Dahee",
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.95, 0.75, FEMALE_SHAPE),
		face = ITEMS.KATE_FACE_86487722,
		layered = { ITEMS.PANTS_TARTAN_GREY, ITEMS.FANCY_BUTTON_DOWN_GRAY },
		hair = ITEMS.SHORT_CURLS_BLACK,
		shoes = SHOES.DRESS_BLACK,
		intent = "Black button-up with charcoal tartan trousers; cropped black curls; black dress shoes; light beige "
			.. "skin",
	}),
	look(FEMALE_BUILD, {
		name = "Sunmi",
		skin = SKIN.LIGHT_WARM,
		scales = scales(0.96, 0.74, FEMALE_SHAPE),
		face = ITEMS.HONEY_FACE,
		layered = { ITEMS.CHIFFON_SKIRT_BLACK, ITEMS.TANK_TOP_WHITE, ITEMS.TRENCH_COAT_WHITE },
		hair = ITEMS.PONY_TAIL_BROWN,
		shoes = SHOES.FLATS_BEIGE,
		intent = "Cream-white trench over a white tank and long black skirt; brown ponytail; beige flats; light warm "
			.. "skin",
	}),
	look(FEMALE_BUILD, {
		name = "Bora",
		skin = SKIN.WARM_BEIGE,
		scales = scales(0.94, 0.77, FEMALE_SHAPE),
		face = ITEMS.KATE_FACE_76383635,
		layered = { ITEMS.MOTORCYCLE_PANTS_BLACK, ITEMS.TANK_TOP_BLUE, ITEMS.LEATHER_JACKET_BLACK },
		hair = ITEMS.BRUNETTE_BUN,
		shoes = SHOES.FLATS_BLACK,
		intent = "Black leather jacket over a deep navy tank and slim black trousers; glossy brunette bun; black "
			.. "flats; warm beige skin",
	}),
	look(FEMALE_BUILD, {
		name = "Jisoo",
		skin = SKIN.PORCELAIN,
		scales = scales(0.97, 0.73, FEMALE_SHAPE),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		layered = { ITEMS.LC_SKIRT_CHIFFON_BLUE_001_ACCESSORY, ITEMS.SHIRT_DRESS_SHIRT_PASTEL_BLUE },
		hair = ITEMS.LONG_BRUNETTE_HAIR,
		shoes = SHOES.FLATS_BLACK,
		intent = "Slate-blue shirt over a long dark chiffon skirt; long loose brunette hair; black flats; porcelain "
			.. "skin",
	}),
	look(FEMALE_BUILD, {
		name = "Amara",
		skin = SKIN.DEEP_BROWN,
		scales = scales(0.95, 0.75, FEMALE_SHAPE),
		face = ITEMS.KATE_FACE_86487722,
		layered = { ITEMS.CHIFFON_SKIRT_WHITE, ITEMS.TANK_TOP_GRAY_11625093004, ITEMS.BUSINESS_COAT_SALMON },
		hair = ITEMS.CURLY_AFRO_BLACK,
		shoes = SHOES.FLATS_BEIGE,
		intent = "Coral blazer over a black tank and white chiffon skirt; full black afro; beige flats; deep brown "
			.. "skin",
	}),
	look(FEMALE_BUILD, {
		name = "Priya",
		skin = SKIN.CARAMEL,
		scales = scales(0.96, 0.74, FEMALE_SHAPE),
		face = ITEMS.HONEY_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.RUFFLED_V_NECK_WHITE, ITEMS.BUSINESS_COAT_STRIPED_GRAY },
		hair = ITEMS.WAVY_MIDDLE_PART_BLACK,
		shoes = SHOES.DRESS_BLACK,
		intent = "Charcoal pinstripe blazer, white blouse, black trousers: a business dinner; wavy black hair; black "
			.. "dress shoes; caramel skin",
	}),
	look(FEMALE_BUILD, {
		name = "Camille",
		skin = SKIN.TAN,
		scales = scales(0.94, 0.76, FEMALE_SHAPE),
		face = ITEMS.MISSY_FACE,
		layered = { ITEMS.SKIRT_JEAN_BLACK, ITEMS.PUFFY_V_NECK_BROWN },
		hair = ITEMS.BRAIDED_HAIR_COOL_BROWN,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Deep burgundy V-neck blouse with a black denim mini; brown braided bob; black lace-up combat "
			.. "boots; tan skin",
	}),
	look(FEMALE_BUILD, {
		name = "Elena",
		skin = SKIN.HONEY,
		scales = scales(0.95, 0.75, FEMALE_SHAPE),
		face = ITEMS.WOMAN_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_WHITE, ITEMS.KNIT_SWEATER_BLACK },
		hair = ITEMS.PONY_TAIL_BLONDE,
		shoes = SHOES.FLATS_BLACK,
		intent = "Black knit over white trousers; blonde ponytail; black flats; honey skin",
	}),
	look(FEMALE_BUILD, {
		name = "Noor",
		skin = SKIN.BROWN,
		scales = scales(0.93, 0.73, FEMALE_SHAPE),
		face = ITEMS.LUMBER_JESSIE_FACE,
		layered = { ITEMS.CHIFFON_SKIRT_BLACK, ITEMS.PUFFY_V_NECK_TAN, ITEMS.COLLARED_LEATHER_JACKET_BROWN },
		hair = ITEMS.TOP_KNOT_BROWN,
		shoes = SHOES.FLATS_BEIGE,
		intent = "Dusty pink blouse and brown leather jacket over a long black skirt; brown top knot; beige flats; "
			.. "brown skin",
	}),
	look(FEMALE_BUILD, {
		name = "Ingrid",
		skin = SKIN.PORCELAIN,
		scales = scales(0.96, 0.74, FEMALE_SHAPE),
		face = ITEMS.KATE_FACE_76383635,
		layered = { ITEMS.CHECKERED_SKIRT_BLACK, ITEMS.KNIT_SWEATER_GRAY, ITEMS.BUSINESS_COAT_GRAY },
		hair = ITEMS.STRAIGHT_BANGS_BLONDE,
		shoes = SHOES.FLATS_BLACK,
		intent = "Grey on grey: check mini, knit and blazer; long blonde hair with bangs; black flats; "
			.. "porcelain skin",
	}),
	look(FEMALE_BUILD, {
		name = "Rina",
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.95, 0.73, FEMALE_SHAPE),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.FANCY_BUTTON_DOWN_STRIPED_BLUE },
		hair = ITEMS.WAVY_MIDDLE_PART_BLACK,
		shoes = SHOES.FLATS_BLACK,
		intent = "Blue pinstripe shirt and black trousers; wavy black shoulder-length hair; black flats; light beige "
			.. "skin",
	}),
	look(FEMALE_BUILD, {
		name = "Yuna",
		skin = SKIN.IVORY,
		scales = scales(0.93, 0.75, FEMALE_SHAPE),
		face = ITEMS.HONEY_FACE,
		layered = { ITEMS.LC_SKIRT_CHIFFON_BLUE_001_ACCESSORY, ITEMS.TANK_TOP_RED },
		hair = ITEMS.BLACK_BUN,
		shoes = SHOES.FLATS_BLACK,
		intent = "Burgundy tank with a long dark chiffon skirt; black bun; black flats; ivory skin",
	}),
	look(FEMALE_BUILD, {
		name = "Hana",
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.97, 0.74, FEMALE_SHAPE),
		face = ITEMS.KATE_FACE_86487722,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.FANCY_BUTTON_DOWN_PINK, ITEMS.BUSINESS_COAT_GRAY },
		hair = ITEMS.MEDIUM_MIDDLE_PART_BLONDE,
		shoes = SHOES.DRESS_BROWN,
		intent = "Black trousers, dusty mauve shirt and grey blazer; blonde medium hair; brown dress shoes; light "
			.. "neutral skin",
	}),
	look(MALE_BUILD, {
		name = "Taehyun",
		skin = SKIN.LIGHT_WARM,
		scales = scales(1.02, 0.86, MALE_SHAPE),
		face = ITEMS.MAN_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.FANCY_BUTTON_DOWN_GRAY, ITEMS.BUSINESS_COAT_STRIPED_GRAY },
		hair = ITEMS.SIDE_PART_BLACK,
		shoes = SHOES.DRESS_BLACK,
		intent = "Charcoal pinstripe blazer over a black shirt: the sharpest dresser; black side part; black dress "
			.. "shoes; light warm skin",
	}),
	look(MALE_BUILD, {
		name = "Joonho",
		skin = SKIN.IVORY,
		scales = scales(1.0, 0.85, MALE_SHAPE),
		face = ITEMS.MAX_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.KNIT_SWEATER_GRAY },
		hair = ITEMS.MEDIUM_MIDDLE_PART_BLACK,
		shoes = SHOES.DRESS_BLACK,
		intent = "Charcoal knit and black trousers; black medium hair; black dress shoes; ivory skin",
	}),
	look(MALE_BUILD, {
		name = "Seungmin",
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(1.03, 0.88, MALE_SHAPE),
		face = ITEMS.SMILE,
		layered = { ITEMS.PANTS_TARTAN_GREY, ITEMS.KNIT_SWEATER_BLACK },
		hair = ITEMS.SURFER_BLACK,
		shoes = SHOES.DRESS_BLACK,
		intent = "Black knit with charcoal tartan trousers; relaxed wavy black hair; black dress shoes; light beige skin",
	}),
	look(MALE_BUILD, {
		name = "Hyunwoo",
		skin = SKIN.WARM_BEIGE,
		scales = scales(1.01, 0.85, MALE_SHAPE),
		face = ITEMS.MAN_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.SHIRT_DRESS_SHIRT_PASTEL_BLUE, ITEMS.BUSINESS_COAT_GRAY },
		hair = ITEMS.SIDE_PART_BROWN,
		shoes = SHOES.DRESS_BROWN,
		intent = "Grey blazer over a slate-blue shirt; brown side part; brown dress shoes; warm beige skin",
	}),
	look(MALE_BUILD, {
		name = "Jaemin",
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(1.02, 0.84, MALE_SHAPE),
		face = ITEMS.MAN_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.BASIC_T_SHIRT_BLACK, ITEMS.LEATHER_JACKET_BROWN },
		hair = ITEMS.SHORT_CURLS_BLACK,
		accessories = { ITEMS.HAND_KNIT_FRAMES },
		shoes = SHOES.DRESS_BROWN,
		intent = "Brown leather jacket over a black tee, dark frames; cropped curls; brown dress shoes; light "
			.. "neutral skin",
	}),
	look(MALE_BUILD, {
		name = "Donghyun",
		skin = SKIN.PORCELAIN,
		scales = scales(0.99, 0.84, MALE_SHAPE),
		face = ITEMS.CHILL,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.FANCY_BUTTON_DOWN_GRAY, ITEMS.LEATHER_JACKET_BROWN },
		hair = ITEMS.MEDIUM_MIDDLE_PART_BROWN,
		shoes = SHOES.DRESS_BLACK,
		intent = "Brown leather jacket over a charcoal shirt and black trousers; brown medium hair; black dress "
			.. "shoes; porcelain skin",
	}),
	look(MALE_BUILD, {
		name = "Kiwoo",
		skin = SKIN.IVORY,
		scales = scales(1.01, 0.86, MALE_SHAPE),
		face = ITEMS.MAX_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.FANCY_BUTTON_DOWN_PINK },
		hair = ITEMS.TOP_KNOT_BLACK,
		shoes = SHOES.DRESS_BLACK,
		intent = "Dusty mauve shirt with black trousers; black top knot; black dress shoes; ivory skin",
	}),
	look(MALE_BUILD, {
		name = "Sangjin",
		skin = SKIN.LIGHT_WARM,
		scales = scales(1.04, 0.9, MALE_SHAPE),
		face = ITEMS.DR_SMYTH_FACE_86487660,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.FANCY_BUTTON_DOWN_GRAY, ITEMS.TRENCH_COAT_BEIGE },
		hair = ITEMS.HAIR_MALE_001_BRUNETTE,
		shoes = SHOES.DRESS_BROWN,
		intent = "Camel trench over an all-black outfit; stubble, swept-back brown hair; broad build; brown dress "
			.. "shoes; light warm skin",
	}),
	look(MALE_BUILD, {
		name = "Yoonho",
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(1.0, 0.85, MALE_SHAPE),
		face = ITEMS.MAN_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_WHITE, ITEMS.KNIT_SWEATER_BLACK },
		hair = ITEMS.SHORT_FRINGE_BLONDE,
		shoes = SHOES.DRESS_BW,
		intent = "Black knit over white trousers; blonde short fringe; black and white spectator shoes; light beige skin",
	}),
	look(ROUND_MALE_BUILD, {
		name = "Seojun",
		skin = SKIN.WARM_BEIGE,
		scales = scales(1.02, 0.86, MALE_SHAPE),
		face = ITEMS.MAN_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.FANCY_BUTTON_DOWN_STRIPED_BLUE },
		hair = ITEMS.CURLY_FADE_BLACK,
		accessories = { ITEMS.JACOBS_GLASSES },
		shoes = SHOES.DRESS_BROWN,
		intent = "Blue pinstripe shirt, black trousers, chunky black glasses; black curly fade; rounder head; brown "
			.. "dress shoes; warm beige skin",
	}),
	look(MALE_BUILD, {
		name = "Daniel",
		skin = SKIN.DEEP_BROWN,
		scales = scales(1.04, 0.9, MALE_SHAPE),
		face = ITEMS.MAN_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.BASIC_T_SHIRT_BLACK, ITEMS.BUSINESS_COAT_GRAY },
		hair = ITEMS.CURLY_FADE_BLACK,
		shoes = SHOES.DRESS_BLACK,
		intent = "Grey blazer over a black tee; black curly fade; tall and broad; black dress shoes; deep brown skin",
	}),
	look(MALE_BUILD, {
		name = "Marcus",
		skin = SKIN.EBONY,
		scales = scales(1.03, 0.89, MALE_SHAPE),
		face = ITEMS.MAX_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.KNIT_SWEATER_BEIGE, ITEMS.LEATHER_JACKET_BLACK },
		hair = ITEMS.SHORT_CURLS_BLACK,
		shoes = SHOES.DRESS_BLACK,
		intent = "Black leather jacket over a cream knit; cropped curls; black dress shoes; ebony skin",
	}),
	look(MALE_BUILD, {
		name = "Mateo",
		skin = SKIN.TAN,
		scales = scales(1.0, 0.86, MALE_SHAPE),
		face = ITEMS.DR_SMYTH_FACE_76382978,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.BASIC_T_SHIRT_BLACK, ITEMS.BUSINESS_COAT_STRIPED_GRAY },
		hair = ITEMS.SURFER_BROWN,
		shoes = SHOES.DRESS_BW,
		intent = "Pinstripe blazer over a black tee, stubble, wavy brown hair; black and white spectator shoes; tan skin",
	}),
	look(MALE_BUILD, {
		name = "Kofi",
		skin = SKIN.BROWN,
		scales = scales(1.02, 0.88, MALE_SHAPE),
		face = ITEMS.MAN_FACE,
		layered = { ITEMS.PANTS_TARTAN_GREY, ITEMS.KNIT_SWEATER_BEIGE },
		hair = ITEMS.CURLY_AFRO_BLACK,
		shoes = SHOES.DRESS_BROWN,
		intent = "Cream knit with charcoal tartan trousers; black afro; brown dress shoes; brown skin",
	}),
	look(MALE_BUILD, {
		name = "Arjun",
		skin = SKIN.CARAMEL,
		scales = scales(1.01, 0.86, MALE_SHAPE),
		face = ITEMS.MAX_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.SHIRT_DRESS_SHIRT_PASTEL_BLUE },
		hair = ITEMS.SIDE_PART_BLACK,
		accessories = { ITEMS.OAKLEYS_GLASSES },
		shoes = SHOES.DRESS_BLACK,
		intent = "Slate shirt with brown frames and black trousers; black side part; black dress shoes; caramel skin",
	}),
	look(MALE_BUILD, {
		name = "Oliver",
		skin = SKIN.PORCELAIN,
		scales = scales(1.0, 0.85, MALE_SHAPE),
		face = ITEMS.MAN_FACE,
		layered = { ITEMS.MOTORCYCLE_PANTS_BLACK, ITEMS.KNIT_SWEATER_GRAY, ITEMS.LEATHER_JACKET_BLACK },
		hair = ITEMS.SIDE_PART_BLONDE,
		shoes = SHOES.DRESS_BLACK,
		intent = "Black leather jacket over a charcoal knit and slim black trousers; blonde side part; black dress "
			.. "shoes; porcelain skin",
	}),
	look(MALE_BUILD, {
		name = "Lucas",
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(1.02, 0.86, MALE_SHAPE),
		face = ITEMS.LUMBER_JOE_FACE,
		layered = { ITEMS.PANTS_TARTAN_GREY, ITEMS.FANCY_BUTTON_DOWN_GRAY, ITEMS.BUSINESS_COAT_GRAY },
		hair = ITEMS.SHORT_AND_SLEEK_BLONDE,
		shoes = SHOES.DRESS_BLACK,
		intent = "Grey blazer, black shirt, tartan trousers: all grey and black; short sleek blonde hair; black dress "
			.. "shoes; light neutral skin",
	}),
	look(MALE_BUILD, {
		name = "Hamza",
		skin = SKIN.HONEY,
		scales = scales(1.03, 0.88, MALE_SHAPE),
		face = ITEMS.DR_SMYTH_FACE_86487660,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.BASIC_T_SHIRT_GRAY, ITEMS.BUSINESS_COAT_STRIPED_GRAY },
		hair = ITEMS.MEDIUM_MIDDLE_PART_BLACK,
		shoes = SHOES.DRESS_BLACK,
		intent = "Pinstripe blazer over a grey tee, stubble; black medium hair; black dress shoes; honey skin",
	}),
	look(MALE_BUILD, {
		name = "Idris",
		skin = SKIN.CARAMEL,
		scales = scales(1.04, 0.9, MALE_SHAPE),
		face = ITEMS.MAN_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.BASIC_T_SHIRT_BLACK, ITEMS.COLLARED_LEATHER_JACKET_BROWN },
		hair = ITEMS.SIDESWEPT_DREADS_BLACK,
		shoes = SHOES.DRESS_BROWN,
		intent = "Brown collared leather jacket over a black tee; black sideswept dreads; brown dress shoes; caramel "
			.. "skin",
	}),
	look(FEMALE_BUILD, {
		name = "Seoa",
		skin = SKIN.IVORY,
		scales = scales(0.95, 0.74, FEMALE_SHAPE),
		face = ITEMS.SMILING_GIRL,
		layered = { ITEMS.CHIFFON_SKIRT_BLACK, ITEMS.TANK_TOP_RED, ITEMS.LEATHER_JACKET_BLACK },
		hair = ITEMS.MEDIUM_MIDDLE_PART_BLACK,
		shoes = SHOES.FLATS_BLACK,
		intent = "Black leather jacket over a burgundy tank and a long black chiffon skirt; black medium hair "
			.. "with a middle part; black flats; ivory skin",
	}),
	look(FEMALE_BUILD, {
		name = "Jihye",
		skin = SKIN.LIGHT_WARM,
		scales = scales(0.94, 0.73, FEMALE_SHAPE),
		face = ITEMS.JOYFUL_SMILE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_RED, ITEMS.FANCY_BUTTON_DOWN_GRAY },
		hair = ITEMS.STRAIGHT_BANGS_BLACK,
		shoes = SHOES.FLATS_BLACK,
		intent = "Charcoal button-up with deep red trousers; long black hair with bangs; black flats; light "
			.. "warm skin",
	}),
	look(FEMALE_BUILD, {
		name = "Yewon",
		skin = SKIN.WARM_BEIGE,
		scales = scales(0.96, 0.75, FEMALE_SHAPE),
		face = ITEMS.GOOD_INTENTIONED,
		layered = { ITEMS.SKIRT_JEAN_BLACK, ITEMS.TANK_TOP_GRAY_11625093004, ITEMS.TRENCH_COAT_RED },
		hair = ITEMS.WAVY_MIDDLE_PART_BLACK,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Long red trench over a black tank and a black denim mini, black combat boots; wavy black "
			.. "hair; warm beige skin",
	}),
	look(FEMALE_BUILD, {
		name = "Sohee",
		skin = SKIN.IVORY,
		scales = scales(0.93, 0.72, FEMALE_SHAPE),
		face = ITEMS.MISSY_FACE,
		layered = { ITEMS.WETSUIT_PANTS_BLACK, ITEMS.PUFFY_V_NECK_BROWN },
		hair = ITEMS.LONG_BRUNETTE_HAIR,
		shoes = SHOES.FLATS_BLACK,
		intent = "Deep burgundy V-neck blouse with sleek black leggings; long loose brunette hair; black "
			.. "flats; ivory skin",
	}),
	look(FEMALE_BUILD, {
		name = "Gaeun",
		skin = SKIN.CARAMEL,
		scales = scales(0.95, 0.76, FEMALE_SHAPE),
		face = ITEMS.KATE_FACE_86487722,
		layered = { ITEMS.CHIFFON_SKIRT_BLACK, ITEMS.TANK_TOP_BLUE, ITEMS.BUSINESS_COAT_GRAY },
		hair = ITEMS.BRAIDED_HAIR_BLACK,
		shoes = SHOES.FLATS_BLACK,
		intent = "Dark grey blazer over a deep navy tank and a long black chiffon skirt; black braided bob; "
			.. "black flats; caramel skin",
	}),
	look(FEMALE_BUILD, {
		name = "Lea",
		skin = SKIN.PORCELAIN,
		scales = scales(0.96, 0.74, FEMALE_SHAPE),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.TANK_TOP_WHITE, ITEMS.COLLARED_LEATHER_JACKET_WHITE },
		hair = ITEMS.MEDIUM_MIDDLE_PART_BLONDE,
		shoes = SHOES.FLATS_BLACK,
		intent = "White collared leather biker jacket over a white tank and black trousers; blonde medium "
			.. "hair; black flats; porcelain skin",
	}),
	look(FEMALE_BUILD, {
		name = "Hyein",
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.94, 0.74, FEMALE_SHAPE),
		face = ITEMS.WOMAN_FACE,
		layered = { ITEMS.CHECKERED_SKIRT_BLACK, ITEMS.FANCY_BUTTON_DOWN_GRAY, ITEMS.LEATHER_JACKET_BLACK },
		hair = ITEMS.STRAIGHT_BANGS_BROWN,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Black leather jacket over a charcoal shirt and a charcoal check mini, black combat boots; "
			.. "brown hair with bangs; light beige skin",
	}),
	look(FEMALE_BUILD, {
		name = "Sofia",
		skin = SKIN.DEEP_BROWN,
		scales = scales(0.97, 0.75, FEMALE_SHAPE),
		face = ITEMS.HONEY_FACE,
		layered = { ITEMS.CHIFFON_SKIRT_BLACK, ITEMS.RUFFLED_V_NECK_WHITE, ITEMS.BUSINESS_COAT_STRIPED_GRAY },
		hair = ITEMS.CURLY_AFRO_COOL_BROWN,
		shoes = SHOES.FLATS_BLACK,
		intent = "Charcoal pinstripe blazer over a white ruffled blouse and a long black chiffon skirt; brown "
			.. "afro; black flats; deep brown skin",
	}),
	look(FEMALE_BUILD, {
		name = "Yoojin",
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.93, 0.73, FEMALE_SHAPE),
		face = ITEMS.LUMBER_JESSIE_FACE,
		layered = { ITEMS.SKIRT_MEDIUMRUFFLED_BLACK, ITEMS.TIE_FRONT_TOP_WHITE, ITEMS.LEATHER_JACKET_BROWN },
		hair = ITEMS.PONY_TAIL_BLACK,
		shoes = SHOES.FLATS_BEIGE,
		intent = "Brown leather jacket over a white tie-front top and a black ruffled skirt; black ponytail; "
			.. "beige flats; light neutral skin",
	}),
	look(MALE_BUILD, {
		name = "Jaewon",
		skin = SKIN.WARM_BEIGE,
		scales = scales(1.01, 0.86, MALE_SHAPE),
		face = ITEMS.CHILL,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.FANCY_BUTTON_DOWN_GRAY, ITEMS.LEATHER_JACKET_BLACK },
		hair = ITEMS.SIDE_PART_BLACK,
		shoes = SHOES.DRESS_BLACK,
		intent = "Black leather jacket over a charcoal shirt and black trousers; black side part; black dress "
			.. "shoes; warm beige skin",
	}),
	look(MALE_BUILD, {
		name = "Minseok",
		skin = SKIN.LIGHT_WARM,
		scales = scales(1, 0.85, MALE_SHAPE),
		face = ITEMS.SMILE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.BASIC_T_SHIRT_BLACK, ITEMS.COLLARED_LEATHER_JACKET_WHITE },
		hair = ITEMS.SHORT_AND_SLEEK_BLACK,
		shoes = SHOES.DRESS_BW,
		intent = "White collared leather biker jacket over a black tee and black trousers; short sleek black "
			.. "hair; black and white spectator shoes; light warm skin",
	}),
	look(MALE_BUILD, {
		name = "Hyunjin",
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(1.02, 0.84, MALE_SHAPE),
		face = ITEMS.MAX_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_RED, ITEMS.KNIT_SWEATER_BLACK },
		hair = ITEMS.SHORT_FRINGE_BLACK,
		shoes = SHOES.DRESS_BLACK,
		intent = "Black knit over deep red trousers; black short fringe; black dress shoes; light neutral "
			.. "skin",
	}),
	look(MALE_BUILD, {
		name = "Chanwoo",
		skin = SKIN.PORCELAIN,
		scales = scales(1, 0.87, MALE_SHAPE),
		face = ITEMS.MAN_FACE,
		layered = { ITEMS.MOTORCYCLE_PANTS_BLACK, ITEMS.KNIT_SWEATER_BLACK, ITEMS.BUSINESS_COAT_GRAY },
		hair = ITEMS.SURFER_BLACK,
		shoes = SHOES.DRESS_BLACK,
		intent = "Dark grey blazer over a black knit and slim black trousers; relaxed wavy black hair; black "
			.. "dress shoes; porcelain skin",
	}),
	look(MALE_BUILD, {
		name = "Theo",
		skin = SKIN.IVORY,
		scales = scales(1.03, 0.86, MALE_SHAPE),
		face = ITEMS.LUMBER_JOE_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.FANCY_BUTTON_DOWN_STRIPED_BLUE, ITEMS.BUSINESS_COAT_STRIPED_GRAY },
		hair = ITEMS.SIDE_PART_BROWN,
		shoes = SHOES.DRESS_BROWN,
		intent = "Charcoal pinstripe blazer over a blue pinstripe shirt and black trousers; brown side part; "
			.. "brown dress shoes; ivory skin",
	}),
	look(MALE_BUILD, {
		name = "Rafael",
		skin = SKIN.TAN,
		scales = scales(1.01, 0.88, MALE_SHAPE),
		face = ITEMS.DR_SMYTH_FACE_86487660,
		layered = { ITEMS.PANTS_TARTAN_GREY, ITEMS.BASIC_T_SHIRT_BLACK, ITEMS.LEATHER_JACKET_BLACK },
		hair = ITEMS.CURLY_FADE_BROWN,
		shoes = SHOES.DRESS_BLACK,
		intent = "Black leather jacket over a black tee and charcoal tartan trousers; brown curly fade; black "
			.. "dress shoes; tan skin",
	}),
	look(MALE_BUILD, {
		name = "Sungho",
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.99, 0.85, MALE_SHAPE),
		face = ITEMS.CHILL,
		layered = { ITEMS.PANTS_STRAIGHTLEG_WHITE, ITEMS.FANCY_BUTTON_DOWN_GRAY, ITEMS.BUSINESS_COAT_GRAY },
		hair = ITEMS.TOP_KNOT_BLACK,
		shoes = SHOES.DRESS_BW,
		intent = "Dark grey blazer over a charcoal shirt and white trousers; black top knot; black and white "
			.. "spectator shoes; light neutral skin",
	}),
})

-- The staff by uniform (the user's round 2): the k-th staff member in a uniform (Kit.Npc.Staff's order) wears its k-th
-- look. HwaFront: the six servers, then the glass bar's bartender. Kitchen: the two line cooks, then the pass.
-- EclipseStaff: the service bar's bartender, the coat check, the VIP host. CartBar: the terrace cart's bartender. The
-- white shirt's chest patch sits under the chef front and the waistcoat; no Roblox-made white long-sleeve shirt is free
-- of a logo.
HouseLookData.STAFF = table.freeze({
	HwaHost = table.freeze({
		look(FEMALE_BUILD, {
			name = "Jiyeon",
			role = "HwaHost",
			skin = SKIN.LIGHT_NEUTRAL,
			scales = scales(0.96, 0.74, FEMALE_SHAPE),
			face = ITEMS.MISSY_FACE,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.FANCY_BUTTON_DOWN_GRAY, ITEMS.BUSINESS_COAT_STRIPED_GRAY },
			hair = ITEMS.BLACK_BUN,
			shoes = SHOES.DRESS_BLACK,
			intent = "The host's black suit: charcoal pinstripe jacket over a near-black shirt, black trousers, black "
				.. "dress shoes; sleek black bun; light neutral skin",
		}),
	}),
	HwaFront = table.freeze({
		look(MALE_BUILD, {
			name = "Minho",
			role = "HwaFront",
			skin = SKIN.LIGHT_WARM,
			scales = scales(1.01, 0.85, MALE_SHAPE),
			face = ITEMS.MAX_FACE,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.KNIT_SWEATER_BLACK },
			hair = ITEMS.SIDE_PART_BROWN,
			garments = { "Apron" },
			shoes = SHOES.DRESS_BLACK,
			intent = "HWA server: black knit and black trousers under a long charcoal apron tied at "
				.. "the back, black dress shoes; brown side part; light warm skin",
		}),
		look(FEMALE_BUILD, {
			name = "Sora",
			role = "HwaFront",
			skin = SKIN.PORCELAIN,
			scales = scales(0.94, 0.73, FEMALE_SHAPE),
			face = ITEMS.KATE_FACE_86487722,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.KNIT_SWEATER_BLACK },
			hair = ITEMS.PONY_TAIL_BLACK,
			garments = { "Apron" },
			shoes = SHOES.DRESS_BLACK,
			intent = "HWA server: black knit and black trousers under a long charcoal apron tied at "
				.. "the back, black dress shoes; high black ponytail; porcelain skin",
		}),
		look(MALE_BUILD, {
			name = "Jungwoo",
			role = "HwaFront",
			skin = SKIN.LIGHT_BEIGE,
			scales = scales(1.02, 0.86, MALE_SHAPE),
			face = ITEMS.MAN_FACE,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.KNIT_SWEATER_BLACK },
			hair = ITEMS.SHORT_AND_SLEEK_BLACK,
			garments = { "Apron" },
			shoes = SHOES.DRESS_BLACK,
			intent = "HWA server: black knit and black trousers under a long charcoal apron tied at "
				.. "the back, black dress shoes; short sleek black hair; light beige skin",
		}),
		look(FEMALE_BUILD, {
			name = "Yejin",
			role = "HwaFront",
			skin = SKIN.WARM_BEIGE,
			scales = scales(0.95, 0.75, FEMALE_SHAPE),
			face = ITEMS.WOMAN_FACE,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.KNIT_SWEATER_BLACK },
			hair = ITEMS.BRAIDED_HAIR_COOL_BROWN,
			garments = { "Apron" },
			shoes = SHOES.DRESS_BLACK,
			intent = "HWA server: black knit and black trousers under a long charcoal apron tied at "
				.. "the back, black dress shoes; brown braided bob; warm beige skin",
		}),
		look(MALE_BUILD, {
			name = "Dongwook",
			role = "HwaFront",
			skin = SKIN.CARAMEL,
			scales = scales(1.03, 0.88, MALE_SHAPE),
			face = ITEMS.DR_SMYTH_FACE_86487660,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.KNIT_SWEATER_BLACK },
			hair = ITEMS.CURLY_FADE_BROWN,
			garments = { "Apron" },
			shoes = SHOES.DRESS_BLACK,
			intent = "HWA server: black knit and black trousers under a long charcoal apron tied at "
				.. "the back, black dress shoes; brown curly fade, stubble; caramel skin",
		}),
		look(FEMALE_BUILD, {
			name = "Seulgi",
			role = "HwaFront",
			skin = SKIN.TAN,
			scales = scales(0.95, 0.74, FEMALE_SHAPE),
			face = ITEMS.LUMBER_JESSIE_FACE,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.KNIT_SWEATER_BLACK },
			hair = ITEMS.STRAIGHT_BANGS_BLACK,
			garments = { "Apron" },
			shoes = SHOES.DRESS_BLACK,
			intent = "HWA server: black knit and black trousers under a long charcoal apron tied at "
				.. "the back, black dress shoes; long black hair with bangs; tan skin",
		}),
		look(MALE_BUILD, {
			name = "Hyuk",
			role = "HwaFront",
			skin = SKIN.HONEY,
			scales = scales(1.0, 0.85, MALE_SHAPE),
			face = ITEMS.SMILE,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.KNIT_SWEATER_BLACK },
			hair = ITEMS.MEDIUM_MIDDLE_PART_BROWN,
			garments = { "Apron" },
			shoes = SHOES.DRESS_BLACK,
			intent = "HWA glass bartender: black knit and black trousers under a long charcoal apron tied at "
				.. "the back, black dress shoes; brown medium hair, a gentle smile; honey skin",
		}),
	}),
	Kitchen = table.freeze({
		look(MALE_BUILD, {
			name = "Taeyang",
			role = "Kitchen",
			skin = SKIN.WARM_BEIGE,
			scales = scales(1.01, 0.86, MALE_SHAPE),
			face = ITEMS.DR_SMYTH_FACE_76382978,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.ROBLOX_BUTTON_DOWN_WHITE },
			hair = ITEMS.SHORT_FRINGE_BLACK,
			garments = { "ChefFront" },
			shoes = SHOES.WORK_BOOTS_BLACK,
			intent = "Cook: white double-breasted chef coat front with two rows of black buttons over a white "
				.. "long-sleeve shirt, a white apron, black trousers, black work boots; short black fringe, stubble; "
				.. "warm beige skin",
		}),
		look(FEMALE_BUILD, {
			name = "Eunbi",
			role = "Kitchen",
			skin = SKIN.CARAMEL,
			scales = scales(0.95, 0.75, FEMALE_SHAPE),
			face = ITEMS.MISSY_FACE,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.ROBLOX_BUTTON_DOWN_WHITE },
			hair = ITEMS.PONY_TAIL_BROWN,
			garments = { "ChefFront" },
			shoes = SHOES.WORK_BOOTS_BLACK,
			intent = "Cook: white double-breasted chef coat front with two rows of black buttons over a white "
				.. "long-sleeve shirt, a white apron, black trousers, black work boots; brown ponytail; caramel skin",
		}),
		look(MALE_BUILD, {
			name = "Kyungsoo",
			role = "Kitchen",
			skin = SKIN.IVORY,
			scales = scales(1.02, 0.87, MALE_SHAPE),
			face = ITEMS.MAN_FACE,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.ROBLOX_BUTTON_DOWN_WHITE },
			hair = ITEMS.TOP_KNOT_BROWN,
			garments = { "ChefFront" },
			shoes = SHOES.WORK_BOOTS_BLACK,
			intent = "Pass cook: white double-breasted chef coat front with two rows of black buttons over a white "
				.. "long-sleeve shirt, a white apron, black trousers, black work boots; brown top knot; ivory skin",
		}),
	}),
	-- the terrace drinks cart's bartender (phase 6b2, decision 68): HWA front of house's black with a short charcoal
	-- apron, a white towel over the left shoulder and a white headband, the hair tied back under it
	CartBar = table.freeze({
		look(FEMALE_BUILD, {
			name = "Somin",
			role = "CartBar",
			skin = SKIN.LIGHT_BEIGE,
			scales = scales(0.95, 0.74, FEMALE_SHAPE),
			face = ITEMS.MISSY_FACE,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.KNIT_SWEATER_BLACK },
			hair = ITEMS.PONY_TAIL_BLACK,
			garments = { "ShortApron", "Towel", "Headband" },
			shoes = SHOES.DRESS_BLACK,
			intent = "Terrace cart bartender: black knit and black trousers under a short charcoal apron to "
				.. "mid-thigh tied at the back, a white towel folded over the left shoulder, a white headband across "
				.. "the forehead, black dress shoes; high black ponytail; light beige skin",
		}),
	}),
	UmbraBar = table.freeze({
		look(MALE_BUILD, {
			name = "Wonho",
			role = "UmbraBar",
			skin = SKIN.LIGHT_NEUTRAL,
			scales = scales(1.02, 0.85, MALE_SHAPE),
			face = ITEMS.MAN_FACE,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.ROBLOX_BUTTON_DOWN_WHITE },
			hair = ITEMS.HAIR_MALE_001_BRUNETTE,
			garments = { "Waistcoat" },
			shoes = SHOES.DRESS_BLACK,
			intent = "UMBRA bartender: black waistcoat with a V neck and gold buttons over a white long-sleeve shirt, "
				.. "black trousers, black dress shoes; swept-back brown hair; light neutral skin",
		}),
	}),
	EclipseStaff = table.freeze({
		look(MALE_BUILD, {
			name = "Jaehyun",
			role = "EclipseStaff",
			skin = SKIN.BROWN,
			scales = scales(1.02, 0.87, MALE_SHAPE),
			face = ITEMS.MAN_FACE,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.BASIC_T_SHIRT_BLACK },
			hair = ITEMS.SIDESWEPT_DREADS_BROWN,
			shoes = SHOES.WORK_BOOTS_BLACK,
			intent = "ECLIPSE bartender, all black: black tee, black trousers, black work boots; brown sideswept "
				.. "dreads; brown skin",
		}),
		look(FEMALE_BUILD, {
			name = "Nari",
			role = "EclipseStaff",
			skin = SKIN.HONEY,
			scales = scales(0.94, 0.74, FEMALE_SHAPE),
			face = ITEMS.WOMAN_FACE,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.KNIT_SWEATER_BLACK },
			hair = ITEMS.SHORT_AND_SLEEK_RED,
			shoes = SHOES.FLATS_BLACK,
			intent = "ECLIPSE coat check, all black: black knit sweater, black trousers, black flats; short sleek red "
				.. "hair; honey skin",
		}),
		look(FEMALE_BUILD, {
			name = "Sujin",
			role = "EclipseStaff",
			skin = SKIN.EBONY,
			scales = scales(0.96, 0.75, FEMALE_SHAPE),
			face = ITEMS.LUMBER_JESSIE_FACE,
			layered = { ITEMS.CHIFFON_SKIRT_BLACK, ITEMS.FANCY_BUTTON_DOWN_GRAY },
			hair = ITEMS.BRUNETTE_BUN,
			shoes = SHOES.FLATS_BLACK,
			intent = "ECLIPSE VIP host, all black: near-black shirt over a long black chiffon skirt, black flats; "
				.. "glossy brunette bun; ebony skin",
		}),
	}),
	EclipseSecurity = table.freeze({
		look(MALE_BUILD, {
			name = "Sangwoo",
			role = "EclipseSecurity",
			skin = SKIN.DEEP_BROWN,
			scales = scales(1.04, 0.9, MALE_SHAPE),
			face = ITEMS.CHILL,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.FANCY_BUTTON_DOWN_GRAY, ITEMS.BUSINESS_COAT_STRIPED_GRAY },
			hair = ITEMS.CURLY_FADE_BLACK,
			shoes = SHOES.DRESS_BLACK,
			intent = "ECLIPSE security's black suit: charcoal pinstripe jacket over a near-black shirt, black "
				.. "trousers, black dress shoes; black curly fade, half-lidded stare; broad; deep brown skin",
		}),
	}),
	HallDj = table.freeze({
		look(MALE_BUILD, {
			name = "Junseo",
			role = "HallDj",
			skin = SKIN.LIGHT_WARM,
			scales = scales(1.01, 0.85, MALE_SHAPE),
			face = ITEMS.SMILE,
			layered = { ITEMS.MOTORCYCLE_PANTS_BLACK, ITEMS.FANCY_BUTTON_DOWN_GRAY, ITEMS.LEATHER_JACKET_BROWN },
			hair = ITEMS.SURFER_BROWN,
			accessories = { ITEMS.JACOBS_GLASSES },
			shoes = SHOES.SNEAKERS_WHITE,
			intent = "Hall DJ, smart casual: brown leather jacket over a near-black shirt, slim black trousers with a "
				.. "thin belt, white sneakers, chunky black glasses; wavy brown hair, smiling; light warm skin",
		}),
	}),
})

return table.freeze(HouseLookData)
