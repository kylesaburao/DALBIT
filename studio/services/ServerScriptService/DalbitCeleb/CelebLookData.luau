-- The celebrity visits' looks as data (phase 6b2, docs/detail-notes/6b-design.md decisions 47, 48, 49, 56, 63, 64):
-- each star's look and each entourage role's, in NpcLooks' Look shape (skin, the six body scales and Roblox-made
-- catalogue items, each id beside its catalogue name), with a pair of layered shoes, the Part garments (Garments'
-- kinds, and the new kinds Kit.Celeb.NewGarments names) and each look's intent: its intended appearance in one line,
-- what its captures are judged against in the outfit look-check. Pure data, shaped as HouseLookData is: no Roblox API
-- but Color3 for the skins (a plain { R, G, B } stand-in off Roblox), so the offline tests load it.
--
--   CelebLookData.STARS      -- { [look key] = Look }: per Kit.Celeb.Stars entry's look; each look's role is "Star"
--   CelebLookData.ENTOURAGE  -- { [role] = { Look } }: per role (Kit.Celeb.Entourage's, Fan, Photographer, Vip), its
--                            -- looks, worn again where a visit has more of the role; each look's role is its role key
--
-- Every person is invented: no real name or likeness (47). Items: only the Roblox-made catalogue items HouseLookData's
-- pools already wear (the offline test holds every id here to them); a piece the catalogue lacks (HEXA's mask, the
-- racer's team jacket, the gamer's hood and headphones, the bodyguards' earpieces, the props) is a Part garment welded
-- on (63, 6a-14's rule). Shoes are a shoe bundle's two layered assets. No two looks here, in HouseLookData, ClubLooks
-- or StreetLookData share face, hair and skin together.
local CelebLookData = {}

-- a skin colour: Color3 in Roblox, its channels off it (the offline tests)
local rgb = if Color3
	then Color3.fromRGB
	else function(r: number, g: number, b: number)
		return table.freeze({ R = r / 255, G = g / 255, B = b / 255 })
	end

local function item(id: number, name: string, kind: string)
	return table.freeze({ id = id, name = name, kind = kind })
end

-- The catalogue items the looks use, all made by Roblox and all worn in HouseLookData's pools, by catalogue name (a
-- name two items share carries the id).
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
	-- Roblox's Man body (R15 parts), for the male looks.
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
	CURLY_AFRO_BLACK = item(7193450455, "Curly Afro - Black", "Hair"),
	CURLY_FADE_BLACK = item(7193405096, "Curly Fade - Black", "Hair"),
	HAIR_MALE_001_BRUNETTE = item(7272461228, "Hair-Male-001-Brunette", "Hair"),
	LONG_BRUNETTE_HAIR = item(12272146163, "Long Brunette Hair", "Hair"),
	MEDIUM_MIDDLE_PART_BLACK = item(9244089488, "Medium Middle Part - Black", "Hair"),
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
	STRAIGHT_BANGS_BROWN = item(7193449810, "Straight Bangs - Brown", "Hair"),
	SURFER_BLACK = item(9174353649, "Surfer - Black", "Hair"),
	TOP_KNOT_BLACK = item(9174354743, "Top Knot - Black", "Hair"),
	WAVY_MIDDLE_PART_BLACK = item(9244111257, "Wavy Middle Part - Black", "Hair"),
	-- Glasses (FaceAccessory).
	HAND_KNIT_FRAMES = item(3757806807, "Hand Knit Frames", "Face"),
	JACOBS_GLASSES = item(10726961669, "Jacob's Glasses", "Face"),
	-- Layered clothing: tees and tanks.
	BASIC_T_SHIRT_BLACK = item(9118511264, "Basic T-Shirt - Black", "TShirt"),
	BASIC_T_SHIRT_GRAY = item(9112474888, "Basic T-Shirt - Gray", "TShirt"),
	TANK_TOP_RED = item(11625089378, "Tank Top - Red", "TShirt"), -- deep burgundy
	TANK_TOP_GRAY_11625093004 = item(11625093004, "Tank Top - Gray", "TShirt"), -- renders black despite its name
	TANK_TOP_WHITE = item(11599979943, "Tank Top - White", "TShirt"),
	-- Layered clothing: shirts and blouses.
	FANCY_BUTTON_DOWN_GRAY = item(8044136238, "Fancy Button Down - Gray", "Shirt"), -- a mid charcoal despite its name
	FANCY_BUTTON_DOWN_PINK = item(8044152322, "Fancy Button Down - Pink", "Shirt"),
	FANCY_BUTTON_DOWN_STRIPED_BLUE = item(8044130718, "Fancy Button Down - Striped Blue", "Shirt"),
	-- a ROBLOX patch on the left chest pocket, under the chef front
	ROBLOX_BUTTON_DOWN_WHITE = item(9620971739, "Roblox Button Down - White", "Shirt"),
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
	LEATHER_JACKET_BLACK = item(7192549218, "Leather Jacket - Black", "Jacket"),
	LEATHER_JACKET_BROWN = item(6984767443, "Leather Jacket - Brown", "Jacket"),
	TRENCH_COAT_BEIGE = item(7192532009, "Trench Coat - Beige", "Jacket"),
	TRENCH_COAT_RED = item(7192535654, "Trench Coat - Red", "Jacket"),
	-- Layered clothing: trousers.
	MOTORCYCLE_PANTS_BLACK = item(8721962419, "Motorcycle Pants - Black", "Pants"),
	PANTS_STRAIGHTLEG_BLACK = item(7272465495, "Pants-StraightLeg-Black", "Pants"),
	PANTS_STRAIGHTLEG_WHITE = item(7272464582, "Pants-StraightLeg-White", "Pants"),
	PANTS_STRAIGHTLEG_RED = item(7192675256, "Pants-StraightLeg-Red", "Pants"), -- deep red
	PANTS_TARTAN_GREY = item(7192679765, "Pants-Tartan-Grey", "Pants"),
	WETSUIT_PANTS_BLACK = item(9120251003, "Wetsuit Pants -  Black", "Pants"), -- sleek black leggings
	-- Layered clothing: skirts.
	CHECKERED_SKIRT_BLACK = item(7192693221, "Checkered Skirt - Black", "DressSkirt"),
	CHIFFON_SKIRT_BLACK = item(9274510026, "Chiffon Skirt - Black", "DressSkirt"),
	CHIFFON_SKIRT_WHITE = item(9274526172, "Chiffon Skirt - White", "DressSkirt"),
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

-- One plain colour for the head, arms and legs of a look: HouseLookData's tones.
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

-- Each presentation's head and body, as HouseLookData's: the classic Woman head and Roblox's Woman body; the classic
-- Man head (or the rounder NeoClassic) on Roblox's Man body.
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

-- The scales a presentation shares (HouseLookData's): head, proportion and body type; each look gives height and width.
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

local STAR = "Star"

-- The stars (56, 64): HAN SEOAH, CHEF ODA RYU, GLITCH MOON, LENA KWON, HEXA, MARA JUNG, then UNBROKEN in graphite
-- and signal red, stage-casual.
CelebLookData.STARS = table.freeze({
	HanSeoah = look(FEMALE_BUILD, {
		name = "HanSeoah",
		role = STAR,
		skin = SKIN.PORCELAIN,
		scales = scales(0.97, 0.72, FEMALE_SHAPE),
		face = ITEMS.SMILING_GIRL,
		layered = { ITEMS.CHIFFON_SKIRT_WHITE, ITEMS.KNIT_SWEATER_BLACK, ITEMS.TRENCH_COAT_BEIGE },
		hair = ITEMS.WAVY_MIDDLE_PART_BLACK,
		shoes = SHOES.FLATS_BLACK,
		intent = "Film actress off duty: camel trench over a black knit and a long white chiffon skirt; long wavy black "
			.. "hair with a middle part; black flats; porcelain skin; tall and slight",
	}),
	OdaRyu = look(MALE_BUILD, {
		name = "OdaRyu",
		role = STAR,
		skin = SKIN.LIGHT_WARM,
		scales = scales(1.02, 0.86, MALE_SHAPE),
		face = ITEMS.CHILL,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.ROBLOX_BUTTON_DOWN_WHITE },
		hair = ITEMS.TOP_KNOT_BLACK,
		garments = { "ChefFront" },
		shoes = SHOES.DRESS_BLACK,
		intent = "Star chef in his whites: white double-breasted chef coat front with two rows of black buttons over a "
			.. "white long-sleeve shirt, black trousers, polished black dress shoes; black top knot, calm half-smile; "
			.. "light warm skin",
	}),
	GlitchMoon = look(ROUND_MALE_BUILD, {
		name = "GlitchMoon",
		role = STAR,
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.98, 0.83, MALE_SHAPE),
		face = ITEMS.JOYFUL_SMILE,
		layered = { ITEMS.MOTORCYCLE_PANTS_BLACK, ITEMS.KNIT_SWEATER_BLACK },
		hair = ITEMS.SHORT_FRINGE_BLONDE,
		garments = { "Hood", "Headphones" },
		shoes = SHOES.SNEAKERS_WHITE,
		intent = "Esports champion: a black hoodie (a welded hood and pocket over a black knit), over-ear black "
			.. "headphones round the neck, slim black trousers, white sneakers; bleached blond fringe, a big grin; "
			.. "light beige skin",
	}),
	LenaKwon = look(FEMALE_BUILD, {
		name = "LenaKwon",
		role = STAR,
		skin = SKIN.LIGHT_WARM,
		scales = scales(0.96, 0.76, FEMALE_SHAPE),
		face = ITEMS.HONEY_FACE,
		layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.TANK_TOP_WHITE },
		hair = ITEMS.PONY_TAIL_BLACK,
		garments = { "TeamJacket" },
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Hover-racing driver: a welded team jacket (front panels, shoulder stripes) over a white tank, black "
			.. "trousers, black boots; high black ponytail; light warm skin; athletic",
	}),
	Hexa = look(MALE_BUILD, {
		name = "Hexa",
		role = STAR,
		skin = SKIN.TAN,
		scales = scales(1.04, 0.88, MALE_SHAPE),
		face = ITEMS.MAN_FACE,
		layered = { ITEMS.MOTORCYCLE_PANTS_BLACK, ITEMS.BASIC_T_SHIRT_BLACK, ITEMS.LEATHER_JACKET_BLACK },
		hair = ITEMS.SHORT_AND_SLEEK_BLACK,
		garments = { "HexMask" },
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Masked hardstyle DJ: a welded six-sided faceted mask, matte black with a red edge, over the face; "
			.. "black leather jacket over a black tee, slim black trousers, black combat boots; sleek black hair; tan "
			.. "skin; tall",
	}),
	MaraJung = look(FEMALE_BUILD, {
		name = "MaraJung",
		role = STAR,
		skin = SKIN.IVORY,
		scales = scales(1.05, 0.71, FEMALE_SHAPE),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		layered = { ITEMS.WETSUIT_PANTS_BLACK, ITEMS.KNIT_SWEATER_BLACK },
		hair = ITEMS.SHORT_AND_SLEEK_BLONDE,
		accessories = { ITEMS.JACOBS_GLASSES },
		-- the steel chain over the knit, no jacket: a chain is never worn under one (ClubberLookData's rule)
		garments = { "Chain" },
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Avant-garde streetwear model: all black, a fitted black knit with a steel neck chain and pendant "
			.. "over it, black leggings, black combat boots, chunky black glasses; sleek platinum crop; ivory skin; "
			.. "the tallest star, very slim",
	}),
	UnbrokenKaede = look(FEMALE_BUILD, {
		name = "UnbrokenKaede",
		role = STAR,
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.96, 0.74, FEMALE_SHAPE),
		face = ITEMS.KATE_FACE_76383635,
		layered = { ITEMS.PANTS_STRAIGHTLEG_RED, ITEMS.TANK_TOP_GRAY_11625093004, ITEMS.BUSINESS_COAT_GRAY },
		hair = ITEMS.SIDE_PART_BLACK,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "UNBROKEN's leader, stage-casual in graphite and red: dark grey blazer over a black tank, deep red "
			.. "trousers, black combat boots; black side part; light neutral skin",
	}),
	UnbrokenHaneul = look(FEMALE_BUILD, {
		name = "UnbrokenHaneul",
		role = STAR,
		skin = SKIN.PORCELAIN,
		scales = scales(0.95, 0.73, FEMALE_SHAPE),
		face = ITEMS.WOMAN_FACE,
		layered = { ITEMS.SKIRT_JEAN_BLACK, ITEMS.KNIT_SWEATER_GRAY, ITEMS.TRENCH_COAT_RED },
		hair = ITEMS.MEDIUM_MIDDLE_PART_BLACK,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "UNBROKEN's main vocal in graphite and red: red trench over a charcoal knit and a black denim mini, "
			.. "black combat boots; black medium hair with a middle part; porcelain skin",
	}),
	UnbrokenGaeul = look(FEMALE_BUILD, {
		name = "UnbrokenGaeul",
		role = STAR,
		skin = SKIN.WARM_BEIGE,
		scales = scales(0.94, 0.75, FEMALE_SHAPE),
		face = ITEMS.MISSY_FACE,
		layered = { ITEMS.MOTORCYCLE_PANTS_BLACK, ITEMS.TANK_TOP_RED, ITEMS.LEATHER_JACKET_BLACK },
		hair = ITEMS.SHORT_AND_SLEEK_RED,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "UNBROKEN's rapper in graphite and red: black leather jacket over a deep red tank, slim black trousers, "
			.. "black combat boots; short sleek red hair; warm beige skin",
	}),
	UnbrokenIra = look(FEMALE_BUILD, {
		name = "UnbrokenIra",
		role = STAR,
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.95, 0.73, FEMALE_SHAPE),
		face = ITEMS.SMILING_GIRL,
		layered = { ITEMS.PANTS_STRAIGHTLEG_RED, ITEMS.FANCY_BUTTON_DOWN_GRAY },
		hair = ITEMS.BLACK_SYMMETRICAL_BOB,
		shoes = SHOES.FLATS_BLACK,
		intent = "UNBROKEN's lead vocal in graphite and red: a charcoal button-up over deep red trousers, black flats; "
			.. "sleek black bob; light beige skin",
	}),
	UnbrokenSuzu = look(FEMALE_BUILD, {
		name = "UnbrokenSuzu",
		role = STAR,
		skin = SKIN.LIGHT_WARM,
		scales = scales(0.93, 0.72, FEMALE_SHAPE),
		face = ITEMS.JOYFUL_SMILE,
		layered = { ITEMS.CHECKERED_SKIRT_BLACK, ITEMS.KNIT_SWEATER_GRAY },
		hair = ITEMS.PONY_TAIL_BLACK,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "UNBROKEN's maknae in graphite: a charcoal knit over a black checked skirt, black combat boots; high "
			.. "black ponytail, a big grin; light warm skin; the smallest",
	}),
})

-- The entourage (48, 49) and the anonymous VIPs (47), by role.
CelebLookData.ENTOURAGE = table.freeze({
	-- black-suited bodyguards with earpieces (48); the whole of UNBROKEN brings four (71)
	Bodyguard = table.freeze({
		look(MALE_BUILD, {
			name = "Taeho",
			role = "Bodyguard",
			skin = SKIN.LIGHT_WARM,
			scales = scales(1.05, 0.93, MALE_SHAPE),
			face = ITEMS.MAX_FACE,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.FANCY_BUTTON_DOWN_GRAY, ITEMS.BUSINESS_COAT_STRIPED_GRAY },
			hair = ITEMS.CURLY_FADE_BLACK,
			garments = { "Earpiece" },
			shoes = SHOES.DRESS_BLACK,
			intent = "Bodyguard in a dark suit: charcoal pinstripe jacket over a near-black shirt, black trousers, "
				.. "black dress shoes, a coiled earpiece; black curly fade; light warm skin; broad",
		}),
		look(MALE_BUILD, {
			name = "Ryota",
			role = "Bodyguard",
			skin = SKIN.IVORY,
			scales = scales(1.04, 0.92, MALE_SHAPE),
			face = ITEMS.GOOD_INTENTIONED,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.FANCY_BUTTON_DOWN_GRAY, ITEMS.BUSINESS_COAT_STRIPED_GRAY },
			hair = ITEMS.SHORT_AND_SLEEK_BLACK,
			garments = { "Earpiece" },
			shoes = SHOES.DRESS_BLACK,
			intent = "Bodyguard in a dark suit: charcoal pinstripe jacket over a near-black shirt, black trousers, "
				.. "black dress shoes, a coiled earpiece; short sleek black hair; ivory skin; broad",
		}),
		look(MALE_BUILD, {
			name = "Kwame",
			role = "Bodyguard",
			skin = SKIN.EBONY,
			scales = scales(1.06, 0.94, MALE_SHAPE),
			face = ITEMS.DR_SMYTH_FACE_76382978,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.FANCY_BUTTON_DOWN_GRAY, ITEMS.BUSINESS_COAT_STRIPED_GRAY },
			hair = ITEMS.CURLY_FADE_BLACK,
			garments = { "Earpiece" },
			shoes = SHOES.DRESS_BLACK,
			intent = "Bodyguard in a dark suit: charcoal pinstripe jacket over a near-black shirt, black trousers, "
				.. "black dress shoes, a coiled earpiece; black curly fade, stubble; ebony skin; the broadest",
		}),
		look(FEMALE_BUILD, {
			name = "Bomi",
			role = "Bodyguard",
			skin = SKIN.TAN,
			scales = scales(0.99, 0.8, FEMALE_SHAPE),
			face = ITEMS.LUMBER_JESSIE_FACE,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.FANCY_BUTTON_DOWN_GRAY, ITEMS.BUSINESS_COAT_STRIPED_GRAY },
			hair = ITEMS.BLACK_BUN,
			garments = { "Earpiece" },
			shoes = SHOES.DRESS_BLACK,
			intent = "Bodyguard in a dark suit: charcoal pinstripe jacket over a near-black shirt, black trousers, "
				.. "black dress shoes, a coiled earpiece; tight black bun; tan skin; tall and square",
		}),
	}),
	-- a manager with a tablet (48); the whole of UNBROKEN brings two (71)
	Manager = table.freeze({
		look(FEMALE_BUILD, {
			name = "Seojin",
			role = "Manager",
			skin = SKIN.LIGHT_NEUTRAL,
			scales = scales(0.95, 0.74, FEMALE_SHAPE),
			face = ITEMS.CLASSIC_FEMALE_FACE,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.SHIRT_DRESS_SHIRT_PASTEL_BLUE,
				ITEMS.BUSINESS_COAT_STRIPED_GRAY },
			hair = ITEMS.BLACK_SYMMETRICAL_BOB,
			accessories = { ITEMS.HAND_KNIT_FRAMES },
			garments = { "Tablet" },
			shoes = SHOES.FLATS_BLACK,
			intent = "Manager: charcoal pinstripe blazer over a pale slate shirt, black trousers, black flats, round "
				.. "frames, a tablet in hand; sleek black bob; light neutral skin",
		}),
		look(MALE_BUILD, {
			name = "Sejin",
			role = "Manager",
			skin = SKIN.HONEY,
			scales = scales(1.0, 0.85, MALE_SHAPE),
			face = ITEMS.GOOD_INTENTIONED,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.FANCY_BUTTON_DOWN_STRIPED_BLUE,
				ITEMS.BUSINESS_COAT_STRIPED_GRAY },
			hair = ITEMS.SIDE_PART_BLACK,
			garments = { "Tablet" },
			shoes = SHOES.DRESS_BROWN,
			intent = "Manager: charcoal pinstripe blazer over a blue pinstripe shirt, black trousers, brown dress shoes, "
				.. "a tablet in hand; black side part; honey skin",
		}),
	}),
	-- a stylist with a garment bag (48)
	Stylist = table.freeze({
		look(FEMALE_BUILD, {
			name = "Yeseul",
			role = "Stylist",
			skin = SKIN.LIGHT_BEIGE,
			scales = scales(0.96, 0.73, FEMALE_SHAPE),
			face = ITEMS.HONEY_FACE,
			layered = { ITEMS.CHIFFON_SKIRT_BLACK, ITEMS.TIE_FRONT_TOP_WHITE, ITEMS.LEATHER_JACKET_BLACK },
			hair = ITEMS.MEDIUM_MIDDLE_PART_BLACK,
			garments = { "GarmentBag" },
			shoes = SHOES.FLATS_BLACK,
			intent = "Stylist: black leather jacket over a white tie-front top and a long black chiffon skirt, black "
				.. "flats, a black garment bag over the shoulder; black middle-parted hair to the shoulders; light "
				.. "beige skin",
		}),
		look(MALE_BUILD, {
			name = "Gunwoo",
			role = "Stylist",
			skin = SKIN.PORCELAIN,
			scales = scales(1.0, 0.83, MALE_SHAPE),
			face = ITEMS.SMILE,
			layered = { ITEMS.MOTORCYCLE_PANTS_BLACK, ITEMS.KNIT_SWEATER_BEIGE, ITEMS.TRENCH_COAT_BEIGE },
			hair = ITEMS.SURFER_BLACK,
			garments = { "GarmentBag" },
			shoes = SHOES.DRESS_BW,
			intent = "Stylist: camel trench over a cream knit and slim black trousers, black and white spectators, a "
				.. "black garment bag over the shoulder; relaxed wavy black hair; porcelain skin",
		}),
	}),
	-- fans (49): out for the night, waiting at the lobby; UNBROKEN's wave lightsticks (Kit.Celeb.Groups' fanProp)
	Fan = table.freeze({
		look(FEMALE_BUILD, {
			name = "Jimin",
			role = "Fan",
			skin = SKIN.LIGHT_NEUTRAL,
			scales = scales(0.92, 0.73, FEMALE_SHAPE),
			face = ITEMS.SMILING_GIRL,
			layered = { ITEMS.SKIRT_JEAN_BLACK, ITEMS.BASIC_T_SHIRT_BLACK },
			hair = ITEMS.PONY_TAIL_BROWN,
			shoes = SHOES.SNEAKERS_WHITE,
			intent = "Fan: black tee and a black denim mini, white sneakers; brown ponytail; light neutral skin",
		}),
		look(FEMALE_BUILD, {
			name = "Hayoon",
			role = "Fan",
			skin = SKIN.WARM_BEIGE,
			scales = scales(0.93, 0.74, FEMALE_SHAPE),
			face = ITEMS.JOYFUL_SMILE,
			layered = { ITEMS.PANTS_STRAIGHTLEG_WHITE, ITEMS.KNIT_SWEATER_BEIGE },
			hair = ITEMS.STRAIGHT_BANGS_BROWN,
			shoes = SHOES.SNEAKERS_WHITE,
			intent = "Fan: cream knit and white trousers, white sneakers; brown hair with bangs, a big grin; warm "
				.. "beige skin",
		}),
		look(MALE_BUILD, {
			name = "Jaebeom",
			role = "Fan",
			skin = SKIN.LIGHT_BEIGE,
			scales = scales(0.99, 0.83, MALE_SHAPE),
			face = ITEMS.JOYFUL_SMILE,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.BASIC_T_SHIRT_GRAY },
			hair = ITEMS.SHORT_FRINGE_BLACK,
			shoes = SHOES.SNEAKERS_WHITE,
			intent = "Fan: grey tee and black trousers, white sneakers; short black fringe, a big grin; light beige skin",
		}),
		look(FEMALE_BUILD, {
			name = "Aiko",
			role = "Fan",
			skin = SKIN.PORCELAIN,
			scales = scales(0.91, 0.72, FEMALE_SHAPE),
			face = ITEMS.KATE_FACE_86487722,
			layered = { ITEMS.CHIFFON_SKIRT_WHITE, ITEMS.TANK_TOP_WHITE },
			hair = ITEMS.PONY_TAIL_BLONDE,
			shoes = SHOES.FLATS_BEIGE,
			intent = "Fan: white tank and a white chiffon skirt, beige flats; blonde ponytail; porcelain skin",
		}),
	}),
	-- a photographer with a camera (49)
	Photographer = table.freeze({
		look(MALE_BUILD, {
			name = "Gary",
			role = "Photographer",
			skin = SKIN.CARAMEL,
			scales = scales(1.01, 0.88, MALE_SHAPE),
			face = ITEMS.LUMBER_JOE_FACE,
			layered = { ITEMS.PANTS_TARTAN_GREY, ITEMS.BASIC_T_SHIRT_BLACK, ITEMS.LEATHER_JACKET_BROWN },
			hair = ITEMS.CURLY_AFRO_BLACK,
			garments = { "Camera" },
			shoes = SHOES.WORK_BOOTS_BLACK,
			intent = "Photographer: brown leather jacket over a black tee, charcoal tartan trousers, black work boots, a "
				.. "camera with a flash at the chest; black afro, stubble; caramel skin",
		}),
		look(FEMALE_BUILD, {
			name = "Sunhee",
			role = "Photographer",
			skin = SKIN.HONEY,
			scales = scales(0.95, 0.76, FEMALE_SHAPE),
			face = ITEMS.LUMBER_JESSIE_FACE,
			layered = { ITEMS.MOTORCYCLE_PANTS_BLACK, ITEMS.BASIC_T_SHIRT_BLACK, ITEMS.COLLARED_LEATHER_JACKET_BROWN },
			hair = ITEMS.SHORT_CURLS_BLACK,
			garments = { "Camera" },
			shoes = SHOES.MILITARY_BOOTS_BLACK,
			intent = "Photographer: brown collared leather jacket over a black tee, slim black trousers, black combat "
				.. "boots, a camera with a flash at the chest; cropped black curls; honey skin",
		}),
	}),
	-- anonymous VIPs (47): polished, unnamed, no identity
	Vip = table.freeze({
		look(FEMALE_BUILD, {
			name = "VipCoat",
			role = "Vip",
			skin = SKIN.LIGHT_WARM,
			scales = scales(0.97, 0.73, FEMALE_SHAPE),
			face = ITEMS.KATE_FACE_76383635,
			layered = { ITEMS.CHIFFON_SKIRT_WHITE, ITEMS.KNIT_SWEATER_BLACK, ITEMS.TRENCH_COAT_BEIGE },
			hair = ITEMS.LONG_BRUNETTE_HAIR,
			shoes = SHOES.FLATS_BLACK,
			intent = "Anonymous VIP: camel trench over a black knit and a white chiffon skirt, black flats; long loose "
				.. "brunette hair; light warm skin",
		}),
		look(MALE_BUILD, {
			name = "VipSuit",
			role = "Vip",
			skin = SKIN.BROWN,
			scales = scales(1.02, 0.86, MALE_SHAPE),
			face = ITEMS.MAN_FACE,
			layered = { ITEMS.PANTS_STRAIGHTLEG_BLACK, ITEMS.KNIT_SWEATER_BLACK, ITEMS.BUSINESS_COAT_STRIPED_GRAY },
			hair = ITEMS.SIDE_PART_BLACK,
			shoes = SHOES.DRESS_BLACK,
			intent = "Anonymous VIP: charcoal pinstripe blazer over a black knit, black trousers, black dress shoes; "
				.. "black side part; brown skin",
		}),
		look(ROUND_MALE_BUILD, {
			name = "VipSalmon",
			role = "Vip",
			skin = SKIN.IVORY,
			scales = scales(1.0, 0.87, MALE_SHAPE),
			face = ITEMS.GOOD_INTENTIONED,
			layered = { ITEMS.PANTS_STRAIGHTLEG_WHITE, ITEMS.FANCY_BUTTON_DOWN_PINK, ITEMS.BUSINESS_COAT_SALMON },
			hair = ITEMS.HAIR_MALE_001_BRUNETTE,
			shoes = SHOES.DRESS_BROWN,
			intent = "Anonymous VIP: salmon blazer over a pink shirt, white trousers, brown dress shoes; swept-back "
				.. "brown hair; ivory skin",
		}),
	}),
})

return table.freeze(CelebLookData)
