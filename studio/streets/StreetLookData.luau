-- The street pedestrians' looks as data (phases 5o and 5q): 32 outdoor looks for the ground district at dusk, in NpcLooks' Look
-- shape (skin, the six body scales and Roblox-made catalogue items, each id beside its catalogue name), with a pair of
-- layered shoes and each look's intent: its intended appearance in one line, what its captures are judged against.
-- Pure data, shaped as HouseLookData is: no Roblox API but Color3 for the skins (a plain { R, G, B } stand-in off
-- Roblox), so the offline tests load it. The street's script wears it on characters through NpcLooks.
--
--   StreetLookData.PEDESTRIANS  -- { Look }: 12 women, then 12 men (5o's city mix), then 4 women and 4 men out for
--                               -- the night (5q)
--   StreetLookData.SHOPKEEPERS  -- { [kind] = Look }: the keeper of each enterable shop, by its DistrictPlan SHOPS kind;
--                               -- each look's role is its kind. Plain working clothes; the apron is a Part garment
--                               -- (the house's Garments kind), since no Roblox-made apron exists.
--
-- The mix: people heading home from work (trench coats, blazers), students and casual walkers (hoodies, parkas, denim
-- and flannel), people out for the evening (leather jackets; 5q's eight night-out looks) and two older people. The palette is black, charcoal,
-- navy, camel, olive, cream and denim, with a few accents. Items: any Roblox-made catalogue item that is free or off
-- sale, never an upload or a third party's; no logos, no costumes. Shoes are a shoe bundle's two layered assets. Bags are
-- Back accessories, hats are Hat accessories, glasses are Face accessories. No two looks here, in HouseLookData or in
-- ClubLooks share face, hair and skin together. The shopkeepers are held to the same rule.
-- Mirror of studio/streets/StreetLookData.luau in the project folder.
local StreetLookData = {}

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
	CLASSIC_FEMALE_FACE = item(4018627046, "Classic Female - Face", "ClassicFace"),
	DR_SMYTH_FACE_86487660 = item(86487660, "Dr. Smyth Face", "ClassicFace"),
	DR_SMYTH_FACE_76382978 = item(76382978, "Dr. Smyth Face", "ClassicFace"),
	HONEY_FACE = item(76385104, "Honey Face", "ClassicFace"),
	JOYFUL_SMILE = item(209995366, "Joyful Smile", "ClassicFace"),
	KATE_FACE_86487722 = item(86487722, "Kate Face", "ClassicFace"),
	KATE_FACE_76383635 = item(76383635, "Kate Face", "ClassicFace"),
	LUMBER_JESSIE_FACE = item(5832658029, "Lumber Jessie - Face", "ClassicFace"),
	MAN_FACE = item(86487700, "Man Face", "ClassicFace"),
	MAX_FACE = item(86485370, "Max Face", "ClassicFace"),
	MISSY_FACE = item(86485779, "Missy Face", "ClassicFace"),
	SMILE = item(144075659, "Smile", "ClassicFace"),
	SMILING_GIRL = item(209994875, "Smiling Girl", "ClassicFace"),
	WOMAN_FACE = item(86487766, "Woman Face", "ClassicFace"),
	-- Hair.
	BRAIDED_HAIR_COOL_BROWN = item(9244150641, "Braided Hair - Cool Brown", "Hair"),
	CITY_LIFE_WOMAN_SHORT_BOB = item(2492675286, "City Life Woman - Short Bob", "Hair"), -- reads platinum or silver
	CURLY_AFRO_BLACK = item(7193450455, "Curly Afro - Black", "Hair"),
	CURLY_AFRO_COOL_BROWN = item(7193451306, "Curly Afro - Cool Brown", "Hair"),
	CURLY_FADE_BROWN = item(9244010432, "Curly Fade - Brown", "Hair"),
	FASHION_INDUSTRY_EXECUTIVE_HAIR = item(1868513975, "Fashion Industry Executive Hair", "Hair"), -- a black bob
	HAIR_FEMALE_003_BLACK = item(7272457755, "Hair-Female-003-Black", "Hair"),
	HAIR_MALE_001_BRUNETTE = item(7272461228, "Hair-Male-001-Brunette", "Hair"),
	MEDIUM_MIDDLE_PART_BLACK = item(9244089488, "Medium Middle Part - Black", "Hair"),
	MEDIUM_MIDDLE_PART_BROWN = item(7193437847, "Medium Middle Part - Brown", "Hair"),
	PONY_TAIL_BLACK = item(7193442167, "Pony Tail - Black", "Hair"),
	PONY_TAIL_BROWN = item(9244097555, "Pony Tail - Brown", "Hair"),
	SHORT_BRUNETTE_HAIR = item(12272148196, "Short Brunette Hair", "Hair"), -- ash brown, reads salt and pepper
	SHORT_CURLS_BLACK = item(7193452166, "Short Curls - Black", "Hair"),
	SHORT_FRINGE_BROWN = item(9243976603, "Short Fringe - Brown", "Hair"),
	SHORT_AND_SLEEK_BLACK = item(9243992729, "Short and Sleek - Black", "Hair"),
	SIDE_PART_BROWN = item(7193419595, "Side Part - Brown", "Hair"),
	BLACK_BUN = item(77800029, "Black Bun", "Hair"),
	SHORT_FRINGE_BLACK = item(7193401217, "Short Fringe - Black", "Hair"),
	STRAIGHT_BANGS_BLACK = item(6993754725, "Straight Bangs - Black", "Hair"),
	STRAIGHT_BANGS_BROWN = item(7193449810, "Straight Bangs - Brown", "Hair"),
	SURFER_BROWN = item(9244033194, "Surfer - Brown", "Hair"),
	TOP_KNOT_BROWN = item(9244060144, "Top Knot - Brown", "Hair"),
	WAVY_MIDDLE_PART_BLACK = item(9244111257, "Wavy Middle Part - Black", "Hair"),
	WAVY_MIDDLE_PART_RED = item(9244114211, "Wavy Middle Part - Red", "Hair"), -- auburn
	-- Glasses (Face), hats (Hat) and bags (Back).
	DAVE_GLASSES = item(14533526450, "Dave - Glasses", "Face"), -- thin black rectangular frames
	BERET = item(10648578070, "Beret", "Hat"), -- burgundy
	OLIVE_TRILBY = item(100425085, "Olive Trilby", "Hat"), -- an olive and grey plaid bucket hat
	BACKPACK = item(6485156628, "Backpack", "Back"), -- plain dark brown
	NICK_THE_PHILOSOPHER_BACKPACK = item(6472409311, "Nick the Philosopher - Backpack", "Back"), -- slim, near black
	RAY_THE_HIKER_BACKPACK = item(6444979472, "Ray the Hiker - Backpack", "Back"), -- plain navy
	SAFARI_BACKPACK = item(18755913627, "Safari Backpack", "Back"), -- tan canvas with two straps
	-- Classic pants: the base under every layered outfit.
	BLACK_JEANS = item(382537569, "Black Jeans", "ClassicPants"),
	-- Layered clothing: tees and tanks.
	BASIC_T_SHIRT_BLACK = item(9118511264, "Basic T-Shirt - Black", "TShirt"),
	BASIC_T_SHIRT_GRAY = item(9112474888, "Basic T-Shirt - Gray", "TShirt"),
	RAGLAN_GRAY_BLUE = item(7178738792, "T-Shirt-LongSleeve_Raglan-GrayBlue", "TShirt"), -- steel-blue body, black sleeves
	TANK_TOP_BLUE = item(11572102984, "Tank Top - Blue", "TShirt"), -- deep navy
	TANK_TOP_RED = item(11625089378, "Tank Top - Red", "TShirt"), -- deep burgundy
	TANK_TOP_WHITE = item(11599979943, "Tank Top - White", "TShirt"),
	-- Layered clothing: shirts and blouses.
	FANCY_BUTTON_DOWN_GRAY = item(8044136238, "Fancy Button Down - Gray", "Shirt"), -- reads near black despite its name
	FANCY_BUTTON_DOWN_STRIPED_BLUE = item(8044130718, "Fancy Button Down - Striped Blue", "Shirt"),
	FLANNEL_GRAY = item(9284547327, "Flannel - Gray", "Shirt"), -- charcoal and black check
	FLANNEL_TAN = item(9284557034, "Flannel - Tan", "Shirt"), -- brown and tan check
	FLORAL_BLOUSE_BLUE = item(9728276637, "Floral Blouse - Blue", "Shirt"), -- navy with a pale rose and lily print
	PUFFY_V_NECK_TAN = item(9728263448, "Puffy V-Neck - Tan", "Shirt"),
	RUFFLED_V_NECK_WHITE = item(9621010876, "Ruffled V-Neck - White", "Shirt"), -- cream-white, ruffled sleeves
	SHIRT_DRESS_SHIRT_PASTEL_BLUE = item(8044144258, "Shirt - Dress Shirt - Pastel Blue", "Shirt"), -- a very pale slate blue
	TIE_FRONT_TOP_WHITE = item(9240752338, "Tie-Front Top - White", "Shirt"),
	-- Layered clothing: knitwear.
	KNIT_SWEATER_BEIGE = item(6984769289, "Knit Sweater - Beige", "Sweater"),
	KNIT_SWEATER_BLACK = item(9240757332, "Knit Sweater - Black", "Sweater"),
	KNIT_SWEATER_GRAY = item(9240758221, "Knit Sweater - Gray", "Sweater"),
	-- Layered clothing: jackets and coats.
	BUSINESS_COAT_GRAY = item(8516638468, "Business Coat - Gray", "Jacket"), -- dark grey olive
	COLLARED_LEATHER_JACKET_BROWN = item(7192547628, "Collared Leather Jacket - Brown", "Jacket"),
	COLLARED_LEATHER_JACKET_WHITE = item(7192546798, "Collared Leather Jacket - White", "Jacket"),
	DENIM_JACKET_LIGHT_WASH = item(8516609675, "Denim Jacket - Light Wash", "Jacket"),
	HOODED_JACKET_GRAY = item(8516620262, "Hooded Jacket - Gray", "Jacket"), -- a dark grey hooded field jacket
	LEATHER_JACKET_BLACK = item(7192549218, "Leather Jacket - Black", "Jacket"),
	LEATHER_JACKET_BROWN = item(6984767443, "Leather Jacket - Brown", "Jacket"),
	OUTERWEAR_JACKET_HOODIE_WHITE = item(7272474751, "Outerwear-Jacket-Hoodie-White", "Jacket"), -- cream zip hoodie
	PARKA_BLUE = item(7192536563, "Parka - Blue", "Jacket"), -- navy, with a small teal hood lining and chest tab
	PARKA_BROWN = item(8648397446, "Parka - Brown", "Jacket"), -- with a small orange hood lining
	TRENCH_COAT_BEIGE = item(7192532009, "Trench Coat - Beige", "Jacket"),
	TRENCH_COAT_WHITE = item(8648380153, "Trench Coat - White", "Jacket"),
	TRENCH_COAT_RED = item(7192535654, "Trench Coat - Red", "Jacket"),
	ZIP_HOODIE_BLACK = item(7192553841, "Zip Hoodie - Black", "Jacket"),
	-- Layered clothing: trousers.
	CARGO_PANTS_BROWN = item(6984740059, "Cargo Pants - Brown", "Pants"),
	MOTORCYCLE_PANTS_BLACK = item(8721962419, "Motorcycle Pants - Black", "Pants"),
	PANTS_STRAIGHTLEG_BLACK = item(7272465495, "Pants-StraightLeg-Black", "Pants"),
	PANTS_STRAIGHTLEG_GREEN = item(7272483155, "Pants-StraightLeg-Green", "Pants"), -- olive
	PANTS_STRAIGHTLEG_WHITE = item(7272464582, "Pants-StraightLeg-White", "Pants"), -- cream
	PANTS_TARTAN_GREY = item(7192679765, "Pants-Tartan-Grey", "Pants"),
	-- Layered clothing: skirts.
	CHIFFON_SKIRT_BLACK = item(9274510026, "Chiffon Skirt - Black", "DressSkirt"),
	CHIFFON_SKIRT_LIGHT_YELLOW = item(9274520393, "Chiffon Skirt - Light Yellow", "DressSkirt"), -- pale cream, a fine print
	SKIRT_JEAN_BLACK = item(9284483200, "Skirt-Jean-Black", "DressSkirt"),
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
	-- bundle 913, Dress Shoes - B&W: black and white spectators
	DRESS_BW = shoes(
		item(8044838872, "Dress Shoes - B&W - Left", "LeftShoe"),
		item(8044840214, "Dress Shoes - B&W - Right", "RightShoe")
	),

	-- bundle 896, Sneakers - White
	SNEAKERS_WHITE = shoes(
		item(9482987287, "Sneakers - White - Left", "LeftShoe"),
		item(9482991343, "Sneakers - White - Right", "RightShoe")
	),
	-- bundle 914, High Tops - White
	HIGH_TOPS_WHITE = shoes(
		item(9542380884, "High Tops - White - Left", "LeftShoe"),
		item(9542391112, "High Tops - White - Right", "RightShoe")
	),
	-- bundle 928, High Tops - Black (the right asset is named without "Right")
	HIGH_TOPS_BLACK = shoes(
		item(9614791602, "High Tops - Black - Left", "LeftShoe"),
		item(9614793581, "High Tops - Black", "RightShoe")
	),
	-- bundle 894, Canvas Shoes - White
	CANVAS_WHITE = shoes(
		item(9481782649, "Canvas Shoes - White - Left", "LeftShoe"),
		item(9481786623, "Canvas Shoes - White - Right", "RightShoe")
	),
	-- bundle 905, Canvas Shoes - Gray
	CANVAS_GRAY = shoes(
		item(9483690316, "Canvas Shoes - Gray - Left", "LeftShoe"),
		item(9483697460, "Canvas Shoes - Gray - Right", "RightShoe")
	),
	-- bundle 881, Canvas Shoes - Blue (a denim-blue slip-on)
	CANVAS_BLUE = shoes(
		item(7192843096, "Shoes-Skate-Left-Blue", "LeftShoe"),
		item(7192846003, "Shoes-Skate-Right-Blue", "RightShoe")
	),
	-- bundle 916, Work Boots - Black
	WORK_BOOTS_BLACK = shoes(
		item(9542395442, "Work Boots - Black - Left", "LeftShoe"),
		item(9542450828, "Work Boots - Black - Right", "RightShoe")
	),
	-- bundle 883, Work Boots - Brown
	WORK_BOOTS_BROWN = shoes(
		item(7193168012, "Shoes-Workboots-Left-Brown", "LeftShoe"),
		item(7193169059, "Shoes-Workboots-Right-Brown", "RightShoe")
	),
	-- bundle 882, Work Boots - Tan
	WORK_BOOTS_TAN = shoes(
		item(7193170137, "Shoes-Workboots-Left-Tan", "LeftShoe"),
		item(7193171232, "Shoes-Workboots-Right-Tan", "RightShoe")
	),
	-- bundle 930, Military Boots - Black
	MILITARY_BOOTS_BLACK = shoes(
		item(9614836327, "Military Boots - Black - Left", "LeftShoe"),
		item(9614841343, "Military Boots - Black - Right", "RightShoe")
	),
	-- bundle 912, Military Boots - Brown
	MILITARY_BOOTS_BROWN = shoes(
		item(9542367726, "Military Boots - Brown - Left", "LeftShoe"),
		item(9542376078, "Military Boots - Brown - Right", "RightShoe")
	),
})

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
	EBONY = rgb(78, 52, 40),
})

-- No classic pants, as the house's looks: a classic pants texture paints its own shoes and cloth on the legs, which
-- show under the layered shoes and skirts (TestPlace captures, 2026-10-30). The legs are the look's skin under its
-- layered clothes.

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

-- The scales a presentation shares (as the house's): head, proportion and body type; each look gives height and width.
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
		role = spec.role, -- a shopkeeper's role is its shop's kind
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

-- The pedestrians: 12 women, then 12 men, then the night-out looks (4 women, then 4 men; the user, 2026-10-30: the
-- street stays a city mix with some night-out looks). Layers are innermost first. Shoes: flats or dress shoes with the
-- smart looks, sneakers, canvas shoes, high tops or boots with the casual ones, combat boots with the night-out
-- minis. The k-th walker wears the k-th look, so the night-out looks walk the later routes.
StreetLookData.PEDESTRIANS = table.freeze({
	look(FEMALE_BUILD, {
		name = "Sua",
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.95, 0.74, FEMALE_SHAPE),
		face = ITEMS.WOMAN_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.KNIT_SWEATER_GRAY, ITEMS.TRENCH_COAT_BEIGE },
		hair = ITEMS.FASHION_INDUSTRY_EXECUTIVE_HAIR,
		shoes = SHOES.FLATS_BLACK,
		intent = "Commuter: camel trench over a charcoal knit and black trousers; sleek black bob; black flats; light "
			.. "neutral skin",
	}),
	look(FEMALE_BUILD, {
		name = "Hayeon",
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.97, 0.75, FEMALE_SHAPE),
		face = ITEMS.KATE_FACE_76383635,
		layered = { ITEMS.MOTORCYCLE_PANTS_BLACK, ITEMS.TANK_TOP_BLUE, ITEMS.TRENCH_COAT_WHITE },
		hair = ITEMS.PONY_TAIL_BROWN,
		shoes = SHOES.FLATS_BEIGE,
		intent = "Commuter: cream trench over a deep navy tank and slim black trousers; brown ponytail; beige flats; "
			.. "light beige skin",
	}),
	look(FEMALE_BUILD, {
		name = "Dami",
		skin = SKIN.WARM_BEIGE,
		scales = scales(0.94, 0.73, FEMALE_SHAPE),
		face = ITEMS.MISSY_FACE,
		layered = { ITEMS.PANTS_TARTAN_GREY, ITEMS.FANCY_BUTTON_DOWN_STRIPED_BLUE, ITEMS.BUSINESS_COAT_GRAY },
		hair = ITEMS.HAIR_FEMALE_003_BLACK,
		shoes = SHOES.DRESS_BLACK,
		intent = "Office worker: dark grey-olive blazer over a blue pinstripe shirt and charcoal tartan trousers; long "
			.. "sleek black hair; black dress shoes; warm beige skin",
	}),
	look(FEMALE_BUILD, {
		name = "Yeji",
		skin = SKIN.PORCELAIN,
		scales = scales(0.96, 0.74, FEMALE_SHAPE),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		layered = { ITEMS.CHIFFON_SKIRT_BLACK, ITEMS.TIE_FRONT_TOP_WHITE, ITEMS.LEATHER_JACKET_BLACK },
		hair = ITEMS.WAVY_MIDDLE_PART_RED,
		shoes = SHOES.FLATS_BLACK,
		intent = "Out for the evening: black leather jacket over a white tie-front top and a long black skirt; wavy "
			.. "auburn hair, her one warm accent; black flats; porcelain skin",
	}),
	look(FEMALE_BUILD, {
		name = "Minseo",
		skin = SKIN.IVORY,
		scales = scales(0.93, 0.73, FEMALE_SHAPE),
		face = ITEMS.JOYFUL_SMILE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.TANK_TOP_WHITE, ITEMS.ZIP_HOODIE_BLACK },
		hair = ITEMS.PONY_TAIL_BLACK,
		accessories = { ITEMS.BACKPACK },
		shoes = SHOES.HIGH_TOPS_WHITE,
		intent = "Student: black zip hoodie over a white tank and black trousers; high black ponytail; a plain dark brown "
			.. "backpack; white high tops; ivory skin",
	}),
	look(FEMALE_BUILD, {
		name = "Jia",
		skin = SKIN.LIGHT_WARM,
		scales = scales(0.92, 0.72, FEMALE_SHAPE),
		face = ITEMS.SMILING_GIRL,
		layered = { ITEMS.CARGO_PANTS_BROWN, ITEMS.RAGLAN_GRAY_BLUE, ITEMS.HOODED_JACKET_GRAY },
		hair = ITEMS.BRAIDED_HAIR_COOL_BROWN,
		accessories = { ITEMS.BACKPACK },
		shoes = SHOES.CANVAS_GRAY,
		intent = "Student: dark grey hooded jacket over a steel-blue and black raglan tee and brown cargo trousers; brown "
			.. "braided bob; a plain dark brown backpack; grey slip-on canvas shoes; light warm skin",
	}),
	look(FEMALE_BUILD, {
		name = "Eunha",
		skin = SKIN.HONEY,
		scales = scales(0.95, 0.76, FEMALE_SHAPE),
		face = ITEMS.HONEY_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_GREEN, ITEMS.TANK_TOP_WHITE, ITEMS.DENIM_JACKET_LIGHT_WASH },
		hair = ITEMS.MEDIUM_MIDDLE_PART_BROWN,
		shoes = SHOES.CANVAS_BLUE,
		intent = "Casual walker: light-wash denim jacket over a white tank and olive trousers; brown shoulder-length "
			.. "hair; denim-blue slip-on canvas shoes; honey skin",
	}),
	look(FEMALE_BUILD, {
		name = "Rae",
		skin = SKIN.TAN,
		scales = scales(0.94, 0.77, FEMALE_SHAPE),
		face = ITEMS.LUMBER_JESSIE_FACE,
		layered = { ITEMS.MOTORCYCLE_PANTS_BLACK, ITEMS.KNIT_SWEATER_BEIGE, ITEMS.PARKA_BLUE },
		hair = ITEMS.STRAIGHT_BANGS_BROWN,
		shoes = SHOES.MILITARY_BOOTS_BROWN,
		intent = "Casual walker: navy parka (a small teal hood lining) over a cream knit and slim black trousers; long "
			.. "brown hair with bangs; brown lace-up boots; tan skin",
	}),
	look(FEMALE_BUILD, {
		name = "Gayoung",
		skin = SKIN.BROWN,
		scales = scales(0.96, 0.74, FEMALE_SHAPE),
		face = ITEMS.KATE_FACE_86487722,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.KNIT_SWEATER_BLACK, ITEMS.PARKA_BROWN },
		hair = ITEMS.CURLY_AFRO_COOL_BROWN,
		shoes = SHOES.WORK_BOOTS_BLACK,
		intent = "Casual walker: brown parka (a small orange hood lining) over a black knit and black trousers; "
			.. "full brown afro; black work boots; brown skin",
	}),
	look(FEMALE_BUILD, {
		name = "Ruth",
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.9, 0.74, FEMALE_SHAPE),
		face = ITEMS.KATE_FACE_86487722,
		layered = { ITEMS.PANTS_TARTAN_GREY, ITEMS.PUFFY_V_NECK_TAN, ITEMS.BUSINESS_COAT_GRAY },
		hair = ITEMS.CITY_LIFE_WOMAN_SHORT_BOB,
		accessories = { ITEMS.BERET },
		shoes = SHOES.FLATS_BLACK,
		intent = "Older woman: dark grey-olive coat over a dusty pink blouse and charcoal tartan trousers; silver-white "
			.. "short bob under a burgundy beret; the shortest of the street; black flats; light neutral skin",
	}),
	look(FEMALE_BUILD, {
		name = "Dalia",
		skin = SKIN.CARAMEL,
		scales = scales(0.95, 0.75, FEMALE_SHAPE),
		face = ITEMS.KATE_FACE_76383635,
		layered = { ITEMS.SKIRT_JEAN_BLACK, ITEMS.TANK_TOP_RED, ITEMS.LEATHER_JACKET_BROWN },
		hair = ITEMS.WAVY_MIDDLE_PART_BLACK,
		shoes = SHOES.DRESS_BROWN,
		intent = "Out for the evening: brown leather jacket over a deep burgundy tank and a black denim mini; wavy "
			.. "black hair; brown dress shoes; caramel skin",
	}),
	look(FEMALE_BUILD, {
		name = "Anika",
		skin = SKIN.DEEP_BROWN,
		scales = scales(0.96, 0.74, FEMALE_SHAPE),
		face = ITEMS.WOMAN_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.KNIT_SWEATER_GRAY, ITEMS.COLLARED_LEATHER_JACKET_BROWN },
		hair = ITEMS.SHORT_CURLS_BLACK,
		shoes = SHOES.WORK_BOOTS_BROWN,
		intent = "Commuter: brown collared leather jacket over a charcoal knit and black trousers; cropped black curls; "
			.. "brown work boots; deep brown skin",
	}),
	look(MALE_BUILD, {
		name = "Jiho",
		skin = SKIN.LIGHT_WARM,
		scales = scales(1.02, 0.86, MALE_SHAPE),
		face = ITEMS.MAX_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_GREEN, ITEMS.SHIRT_DRESS_SHIRT_PASTEL_BLUE, ITEMS.TRENCH_COAT_BEIGE },
		hair = ITEMS.MEDIUM_MIDDLE_PART_BROWN,
		shoes = SHOES.DRESS_BROWN,
		intent = "Commuter: camel trench over a pale slate-blue shirt and olive trousers; brown medium hair; brown "
			.. "dress shoes; light warm skin",
	}),
	look(MALE_BUILD, {
		name = "Taesung",
		skin = SKIN.IVORY,
		scales = scales(1.03, 0.88, MALE_SHAPE),
		face = ITEMS.MAN_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.KNIT_SWEATER_BEIGE, ITEMS.BUSINESS_COAT_GRAY },
		hair = ITEMS.SHORT_AND_SLEEK_BLACK,
		accessories = { ITEMS.DAVE_GLASSES },
		shoes = SHOES.DRESS_BLACK,
		intent = "Office worker: dark grey-olive blazer over a cream knit and black trousers, thin black glasses; "
			.. "short sleek black hair; broad build; black dress shoes; ivory skin",
	}),
	look(MALE_BUILD, {
		name = "Woojin",
		skin = SKIN.PORCELAIN,
		scales = scales(1.0, 0.84, MALE_SHAPE),
		face = ITEMS.SMILE,
		layered = { ITEMS.CARGO_PANTS_BROWN, ITEMS.BASIC_T_SHIRT_GRAY, ITEMS.ZIP_HOODIE_BLACK },
		hair = ITEMS.SHORT_FRINGE_BROWN,
		accessories = { ITEMS.RAY_THE_HIKER_BACKPACK },
		shoes = SHOES.HIGH_TOPS_BLACK,
		intent = "Student: black zip hoodie over a grey tee and brown cargo trousers; short brown fringe; a plain navy "
			.. "backpack; black high tops; porcelain skin",
	}),
	look(MALE_BUILD, {
		name = "Haneul",
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(1.01, 0.85, MALE_SHAPE),
		face = ITEMS.MAX_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.BASIC_T_SHIRT_BLACK, ITEMS.HOODED_JACKET_GRAY },
		hair = ITEMS.MEDIUM_MIDDLE_PART_BLACK,
		accessories = { ITEMS.NICK_THE_PHILOSOPHER_BACKPACK },
		shoes = SHOES.CANVAS_WHITE,
		intent = "Student: dark grey hooded jacket over a black tee and black trousers; black medium hair; a slim "
			.. "near-black backpack; white slip-on canvas shoes; light beige skin",
	}),
	look(MALE_BUILD, {
		name = "Seonghwan",
		skin = SKIN.WARM_BEIGE,
		scales = scales(1.02, 0.85, MALE_SHAPE),
		face = ITEMS.MAN_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.BASIC_T_SHIRT_BLACK, ITEMS.DENIM_JACKET_LIGHT_WASH },
		hair = ITEMS.CURLY_FADE_BROWN,
		shoes = SHOES.SNEAKERS_WHITE,
		intent = "Casual walker: light-wash denim jacket over a black tee and black trousers; brown curly fade; white "
			.. "sneakers; warm beige skin",
	}),
	look(MALE_BUILD, {
		name = "Dongmin",
		skin = SKIN.HONEY,
		scales = scales(1.0, 0.86, MALE_SHAPE),
		face = ITEMS.DR_SMYTH_FACE_76382978,
		layered = { ITEMS.CARGO_PANTS_BROWN, ITEMS.FLANNEL_GRAY },
		hair = ITEMS.SIDE_PART_BROWN,
		shoes = SHOES.WORK_BOOTS_BROWN,
		intent = "Casual walker: charcoal and black check flannel over brown cargo trousers, stubble; brown side part; "
			.. "brown work boots; honey skin",
	}),
	look(MALE_BUILD, {
		name = "Junsu",
		skin = SKIN.TAN,
		scales = scales(1.02, 0.86, MALE_SHAPE),
		face = ITEMS.CHILL,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.BASIC_T_SHIRT_GRAY, ITEMS.FLANNEL_TAN },
		hair = ITEMS.TOP_KNOT_BROWN,
		shoes = SHOES.WORK_BOOTS_TAN,
		intent = "Casual walker: brown and tan check flannel over a grey tee and black trousers; brown top knot, "
			.. "half-lidded stare; tan work boots; tan skin",
	}),
	look(MALE_BUILD, {
		name = "Teo",
		skin = SKIN.DEEP_BROWN,
		scales = scales(1.04, 0.9, MALE_SHAPE),
		face = ITEMS.MAX_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_GREEN, ITEMS.KNIT_SWEATER_BEIGE, ITEMS.PARKA_BROWN },
		hair = ITEMS.SHORT_CURLS_BLACK,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Casual walker: brown parka (a small orange hood lining) over a cream knit and olive trousers; "
			.. "cropped black curls; tall and broad; black lace-up boots; deep brown skin",
	}),
	look(MALE_BUILD, {
		name = "Gwangsu",
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.97, 0.88, MALE_SHAPE),
		face = ITEMS.CHILL,
		layered = { ITEMS.PANTS_TARTAN_GREY, ITEMS.KNIT_SWEATER_GRAY, ITEMS.BUSINESS_COAT_GRAY },
		hair = ITEMS.SHORT_BRUNETTE_HAIR,
		accessories = { ITEMS.OLIVE_TRILBY, ITEMS.DAVE_GLASSES },
		shoes = SHOES.DRESS_BLACK,
		intent = "Older man: dark grey-olive coat over a charcoal knit and tartan trousers, all grey, thin black "
			.. "glasses; light brown hair showing under an olive plaid bucket hat; stocky and a little shorter; black "
			.. "dress shoes; light neutral skin",
	}),
	look(MALE_BUILD, {
		name = "Yeongjae",
		skin = SKIN.CARAMEL,
		scales = scales(1.01, 0.86, MALE_SHAPE),
		face = ITEMS.MAX_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.SHIRT_DRESS_SHIRT_PASTEL_BLUE, ITEMS.LEATHER_JACKET_BLACK },
		hair = ITEMS.HAIR_MALE_001_BRUNETTE,
		shoes = SHOES.DRESS_BLACK,
		intent = "Out for the evening: black leather jacket over a pale slate-blue shirt and black trousers; swept-back "
			.. "brown hair; black dress shoes; caramel skin",
	}),
	look(ROUND_MALE_BUILD, {
		name = "Hakim",
		skin = SKIN.BROWN,
		scales = scales(1.03, 0.89, MALE_SHAPE),
		face = ITEMS.DR_SMYTH_FACE_86487660,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.BASIC_T_SHIRT_BLACK, ITEMS.OUTERWEAR_JACKET_HOODIE_WHITE },
		hair = ITEMS.SURFER_BROWN,
		shoes = SHOES.HIGH_TOPS_WHITE,
		intent = "Out for the evening: open cream zip hoodie over a black tee and black trousers, stubble; relaxed wavy "
			.. "brown hair; rounder head; white high tops; brown skin",
	}),
	look(MALE_BUILD, {
		name = "Ivan",
		skin = SKIN.EBONY,
		scales = scales(1.0, 0.86, MALE_SHAPE),
		face = ITEMS.SMILE,
		layered = { ITEMS.CARGO_PANTS_BROWN, ITEMS.KNIT_SWEATER_BLACK, ITEMS.TRENCH_COAT_WHITE },
		hair = ITEMS.CURLY_AFRO_BLACK,
		accessories = { ITEMS.SAFARI_BACKPACK },
		shoes = SHOES.WORK_BOOTS_BLACK,
		intent = "Commuter: cream trench over a black knit and brown cargo trousers; full black afro; a tan canvas "
			.. "backpack with two straps; black work boots; ebony skin",
	}),
	look(FEMALE_BUILD, {
		name = "Seorin",
		skin = SKIN.WARM_BEIGE,
		scales = scales(0.94, 0.73, FEMALE_SHAPE),
		face = ITEMS.JOYFUL_SMILE,
		layered = { ITEMS.SKIRT_JEAN_BLACK, ITEMS.TANK_TOP_RED, ITEMS.LEATHER_JACKET_BLACK },
		hair = ITEMS.MEDIUM_MIDDLE_PART_BROWN,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Night out: black leather jacket over a burgundy tank and a black denim mini; brown medium hair; "
			.. "black combat boots; warm beige skin",
	}),
	look(FEMALE_BUILD, {
		name = "Dayeon",
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.96, 0.75, FEMALE_SHAPE),
		face = ITEMS.SMILING_GIRL,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.KNIT_SWEATER_BLACK, ITEMS.TRENCH_COAT_RED },
		hair = ITEMS.STRAIGHT_BANGS_BLACK,
		shoes = SHOES.FLATS_BLACK,
		intent = "Night out: long red trench over a black knit and black trousers; long black hair with bangs; "
			.. "black flats; light beige skin",
	}),
	look(FEMALE_BUILD, {
		name = "Hyosun",
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.93, 0.72, FEMALE_SHAPE),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.BASIC_T_SHIRT_BLACK, ITEMS.COLLARED_LEATHER_JACKET_WHITE },
		hair = ITEMS.HAIR_FEMALE_003_BLACK,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Night out: white collared leather biker jacket over a black tee and black trousers; long sleek black "
			.. "hair; black combat boots; light neutral skin",
	}),
	look(FEMALE_BUILD, {
		name = "Bella",
		skin = SKIN.TAN,
		scales = scales(0.95, 0.75, FEMALE_SHAPE),
		face = ITEMS.KATE_FACE_86487722,
		layered = { ITEMS.CHIFFON_SKIRT_BLACK, ITEMS.TIE_FRONT_TOP_WHITE, ITEMS.BUSINESS_COAT_GRAY },
		hair = ITEMS.WAVY_MIDDLE_PART_RED,
		shoes = SHOES.FLATS_BLACK,
		intent = "Night out: dark grey blazer over a white tie-front top and a long black chiffon skirt; wavy auburn "
			.. "hair; black flats; tan skin",
	}),
	look(MALE_BUILD, {
		name = "Kangmin",
		skin = SKIN.LIGHT_WARM,
		scales = scales(1.01, 0.86, MALE_SHAPE),
		face = ITEMS.MAN_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.FANCY_BUTTON_DOWN_GRAY, ITEMS.LEATHER_JACKET_BLACK },
		hair = ITEMS.SHORT_AND_SLEEK_BLACK,
		shoes = SHOES.DRESS_BLACK,
		intent = "Night out: black leather jacket over a near-black shirt and black trousers; short sleek black hair; "
			.. "black dress shoes; light warm skin",
	}),
	look(MALE_BUILD, {
		name = "Felix",
		skin = SKIN.PORCELAIN,
		scales = scales(1.02, 0.85, MALE_SHAPE),
		face = ITEMS.MAX_FACE,
		layered = { ITEMS.PANTS_TARTAN_GREY, ITEMS.KNIT_SWEATER_BLACK, ITEMS.LEATHER_JACKET_BROWN },
		hair = ITEMS.SURFER_BROWN,
		shoes = SHOES.DRESS_BROWN,
		intent = "Night out: brown leather jacket over a black knit and charcoal tartan trousers; wavy brown hair; "
			.. "brown dress shoes; porcelain skin",
	}),
	look(MALE_BUILD, {
		name = "Yongjun",
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(1.0, 0.87, MALE_SHAPE),
		face = ITEMS.CHILL,
		layered = { ITEMS.MOTORCYCLE_PANTS_BLACK, ITEMS.BASIC_T_SHIRT_BLACK, ITEMS.COLLARED_LEATHER_JACKET_BROWN },
		hair = ITEMS.SHORT_FRINGE_BROWN,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Night out: brown collared leather biker jacket over a black tee and slim black trousers; brown short "
			.. "fringe; black military boots; light neutral skin",
	}),
	look(MALE_BUILD, {
		name = "Andre",
		skin = SKIN.BROWN,
		scales = scales(1.03, 0.88, MALE_SHAPE),
		face = ITEMS.SMILE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.FANCY_BUTTON_DOWN_STRIPED_BLUE, ITEMS.BUSINESS_COAT_GRAY },
		hair = ITEMS.CURLY_FADE_BROWN,
		shoes = SHOES.DRESS_BW,
		intent = "Night out: dark grey blazer over a blue pinstripe shirt and black trousers; brown curly fade; black "
			.. "and white spectator shoes; brown skin",
	}),
})

-- The shopkeepers by shop kind (DistrictPlan SHOPS): a working outfit that reads as that shop's keeper, plain and without
-- logos. Four women and three men, in their twenties to sixties. Roblox has no apron, vest, cardigan or hanbok: the
-- florist and the noodle cook wear the house's Apron garment (Garments), the clerk a sleeveless navy top over a shirt in
-- the vest's place, the bookseller a knit in the cardigan's, and the tea keeper a pale linen-toned blouse and skirt.
-- Garments has no turtleneck: the boutique clerk's black knit sweater stands in for one.
StreetLookData.SHOPKEEPERS = table.freeze({
	["flower shop"] = look(FEMALE_BUILD, {
		name = "Mirae",
		role = "flower shop",
		skin = SKIN.LIGHT_WARM,
		scales = scales(0.95, 0.75, FEMALE_SHAPE),
		face = ITEMS.HONEY_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_GREEN, ITEMS.FLORAL_BLOUSE_BLUE },
		hair = ITEMS.TOP_KNOT_BROWN,
		garments = { "Apron" },
		shoes = SHOES.CANVAS_GRAY,
		intent = "Florist in her forties: a long charcoal apron tied at the back over a navy floral blouse and olive "
			.. "trousers; brown top knot; grey slip-on canvas shoes; light warm skin",
	}),
	["phone repair"] = look(MALE_BUILD, {
		name = "Dohwan",
		role = "phone repair",
		skin = SKIN.WARM_BEIGE,
		scales = scales(1.01, 0.84, MALE_SHAPE),
		face = ITEMS.SMILE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_GREEN, ITEMS.BASIC_T_SHIRT_GRAY, ITEMS.HOODED_JACKET_GRAY },
		hair = ITEMS.SHORT_FRINGE_BLACK,
		accessories = { ITEMS.DAVE_GLASSES },
		shoes = SHOES.HIGH_TOPS_BLACK,
		intent = "Repair technician in his thirties: dark grey hooded field jacket over a grey tee and olive trousers, "
			.. "thin black glasses; short black fringe; black high tops; warm beige skin",
	}),
	["convenience store"] = look(FEMALE_BUILD, {
		name = "Chaeri",
		role = "convenience store",
		skin = SKIN.IVORY,
		scales = scales(0.94, 0.72, FEMALE_SHAPE),
		face = ITEMS.CHILL,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.SHIRT_DRESS_SHIRT_PASTEL_BLUE, ITEMS.TANK_TOP_BLUE },
		hair = ITEMS.STRAIGHT_BANGS_BLACK,
		shoes = SHOES.SNEAKERS_WHITE,
		intent = "Clerk in her twenties on the night shift: a sleeveless deep navy top worn over a pale slate-blue work "
			.. "shirt, black trousers; long black hair with bangs, a tired half-lidded look; white sneakers; ivory skin",
	}),
	["noodle bar"] = look(MALE_BUILD, {
		name = "Bongsoo",
		role = "noodle bar",
		skin = SKIN.TAN,
		scales = scales(0.98, 0.9, MALE_SHAPE),
		face = ITEMS.DR_SMYTH_FACE_86487660,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.TANK_TOP_WHITE },
		hair = ITEMS.SHORT_BRUNETTE_HAIR,
		garments = { "Apron" },
		shoes = SHOES.WORK_BOOTS_BLACK,
		intent = "Noodle cook in his fifties, stocky: a white sleeveless top under a long charcoal apron tied at the "
			.. "back, black trousers, stubble; ash brown hair; black work boots; tan skin",
	}),
	["bookshop"] = look(MALE_BUILD, {
		name = "Seokjin",
		role = "bookshop",
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(1.0, 0.85, MALE_SHAPE),
		face = ITEMS.MAX_FACE,
		layered = {
			ITEMS.PANTS_TARTAN_GREY,
			ITEMS.FANCY_BUTTON_DOWN_STRIPED_BLUE,
			ITEMS.KNIT_SWEATER_BEIGE,
		},
		hair = ITEMS.MEDIUM_MIDDLE_PART_BROWN,
		accessories = { ITEMS.DAVE_GLASSES },
		shoes = SHOES.DRESS_BROWN,
		intent = "Bookseller in his forties: a cream knit in a cardigan's place over a blue pinstripe shirt and "
			.. "charcoal tartan trousers, thin black glasses; brown medium hair; brown dress shoes; light neutral skin",
	}),
	["tea shop"] = look(FEMALE_BUILD, {
		name = "Sunja",
		role = "tea shop",
		skin = SKIN.PORCELAIN,
		scales = scales(0.92, 0.73, FEMALE_SHAPE),
		face = ITEMS.WOMAN_FACE,
		layered = { ITEMS.CHIFFON_SKIRT_LIGHT_YELLOW, ITEMS.RUFFLED_V_NECK_WHITE },
		hair = ITEMS.BLACK_BUN,
		shoes = SHOES.FLATS_BEIGE,
		intent = "Tea keeper in her sixties, calm: a cream-white blouse with ruffled cap sleeves and a long "
			.. "pale sage-yellow skirt with a small purple sprig print, the soft linen tones of a tea house; black bun; "
			.. "beige flats; porcelain skin",
	}),
	["boutique"] = look(FEMALE_BUILD, {
		name = "Narae",
		role = "boutique",
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.97, 0.7, FEMALE_SHAPE),
		face = ITEMS.MISSY_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.KNIT_SWEATER_BLACK },
		hair = ITEMS.FASHION_INDUSTRY_EXECUTIVE_HAIR,
		shoes = SHOES.DRESS_BLACK,
		intent = "Boutique clerk in her thirties, composed: boutique black, a fitted black knit in a turtleneck's place "
			.. "over black tailored trousers; sleek black bob; polished black dress shoes; light beige skin",
	}),
})

return table.freeze(StreetLookData)
