--!strict
-- The stadium's looks as data (brief 42, answers 41 and 42): 한마당 CONVERGENCE's seven festival DJs and its festival
-- crowd, in ClubLookData's Look shape (NpcLooks' Look: skin, the six body scales and Roblox-made catalogue items, each
-- id beside its catalogue name, and an intent, the look's intended appearance in one line). Pure data: no Roblox API
-- but Color3 for the skins (a plain { R, G, B } stand-in off Roblox), so the offline tests load it.
--
--   SeoulLookData.DJ, .EVENT     -- the roles (ClubLookData's): a stadium DJ, a crowd dancer
--   SeoulLookData.DJ_LOOKS       -- { Look }: the seven DJs, role DJ (5 women, then 2 men): the headliner first, then
--                                -- the six hype DJs (Kit.ShowVenues.hanmadang's Djs.Cast: Headliner and six Hype)
--   SeoulLookData.CROWD_LOOKS    -- { Look }: the 24 crowd looks, role EVENT (16 women, then 8 men)
--
-- The DJs (the user, answer 41): the house's upscale nightlife pushed toward a festival stage, statement jackets and
-- two harnesses (never under a jacket), every DJ in black headphones like ECLIPSE's; the headliner in white leather,
-- so the star reads from the floor. The
-- crowd (answer 42): casual festival wear in colour (tie-dye and floral tops, tanks, light denim, denim shorts, bright
-- hoodies, printed skirts, tartan, sneakers and canvas shoes), so the stadium reads differently from ECLIPSE's black.
-- Each pool keeps two women to each man (the DJs' seven as five and two, the nearest split), and every look of a
-- presentation wears one head (the classic Woman or Man Head), which HouseRules.roster splits a pool by. Every look
-- wears a layered shoe pair and no classic pants (a classic pants texture paints its own shoes). No two looks here, in
-- ClubLookData, ClubberLookData, HouseLookData, StreetLookData or CelebLookData share face, hair and skin together.
-- Items: any Roblox-made catalogue item, priced, free or off sale, never an upload or a third party's; no logos.
-- Mirror of studio/club/SeoulLookData.luau in the project folder.
local ClubLookData = require("./ClubLookData")

type Spec = ClubLookData.Spec
export type Look = ClubLookData.Look

local SeoulLookData = {}

SeoulLookData.DJ = ClubLookData.DJ
SeoulLookData.EVENT = ClubLookData.EVENT

local KIND, ITEMS, SHOES, SKIN = ClubLookData.KIND, ClubLookData.ITEMS, ClubLookData.SHOES, ClubLookData.SKIN
local GARMENT = ClubLookData.GARMENT
local FEMALE, MALE = ClubLookData.BUILDS.FEMALE, ClubLookData.BUILDS.MALE
local item, shoes, rgb = ClubLookData.item, ClubLookData.shoes, ClubLookData.rgb
local scales, look = ClubLookData.scales, ClubLookData.look

-- What the stadium's looks add to ClubLookData's shared items, shoe pairs and skin tones: Roblox-made catalogue items
-- by catalogue name, layered shoe pairs by bundle (left and right assets), and the twelfth tone the house and the
-- street use.
local SEOUL = table.freeze({
	-- Classic faces.
	LUMBER_JESSIE_FACE = item(5832658029, "Lumber Jessie - Face", KIND.CLASSIC_FACE),
	DR_SMYTH_FACE_86487660 = item(86487660, "Dr. Smyth Face", KIND.CLASSIC_FACE),
	LUMBER_JOE_FACE = item(5830113805, "Lumber Joe - Face", KIND.CLASSIC_FACE),
	-- Hair: the women's.
	STRAIGHT_BANGS_BLACK = item(6993754725, "Straight Bangs - Black", KIND.HAIR),
	STRAIGHT_BANGS_BROWN = item(7193449810, "Straight Bangs - Brown", KIND.HAIR),
	STRAIGHT_BANGS_BLONDE = item(7193448988, "Straight Bangs - Blonde", KIND.HAIR),
	PONY_TAIL_BLONDE = item(9244095135, "Pony Tail - Blonde", KIND.HAIR),
	BLACK_ACTION_PONYTAIL = item(1708329071, "Black Action Ponytail", KIND.HAIR),
	WAVY_MIDDLE_PART_RED = item(9244114211, "Wavy Middle Part - Red", KIND.HAIR),
	MEDIUM_MIDDLE_PART_BLONDE = item(7193424874, "Medium Middle Part - Blonde", KIND.HAIR),
	BRAIDED_BLACK = item(7193454569, "Braided Hair - Black", KIND.HAIR),
	BRAIDED_COOL_BROWN = item(9244150641, "Braided Hair - Cool Brown", KIND.HAIR),
	CURLY_AFRO_BLACK = item(7193450455, "Curly Afro - Black", KIND.HAIR),
	CURLY_AFRO_COOL_BROWN = item(7193451306, "Curly Afro - Cool Brown", KIND.HAIR),
	SHORT_SLEEK_RED = item(9243995099, "Short and Sleek - Red", KIND.HAIR),
	TOP_KNOT_BROWN = item(9244060144, "Top Knot - Brown", KIND.HAIR),
	BRUNETTE_BUN = item(74970636, "Brunette Bun", KIND.HAIR),
	LONG_BRUNETTE = item(12272146163, "Long Brunette Hair", KIND.HAIR),
	CITY_SHORT_BOB = item(2492675286, "City Life Woman - Short Bob", KIND.HAIR),
	FEMALE_003_BLACK = item(7272457755, "Hair-Female-003-Black", KIND.HAIR),
	-- Hair: the men's.
	SURFER_BLACK = item(9174353649, "Surfer - Black", KIND.HAIR),
	SIDESWEPT_DREADS_BLACK = item(9174355709, "Sideswept Dreads - Black", KIND.HAIR),
	SIDESWEPT_DREADS_BROWN = item(9244070571, "Sideswept Dreads - Brown", KIND.HAIR),
	SHORT_FRINGE_BLONDE = item(7193397693, "Short Fringe - Blonde", KIND.HAIR),
	SIDE_PART_BLONDE = item(7193386173, "Side Part - Blonde", KIND.HAIR),
	SHORT_SLEEK_BLONDE = item(9243987340, "Short and Sleek - Blonde", KIND.HAIR),
	MEDIUM_MIDDLE_PART_BLACK = item(9244089488, "Medium Middle Part - Black", KIND.HAIR),
	SHORT_CURLS_BLACK = item(7193452166, "Short Curls - Black", KIND.HAIR),
	CURLY_FADE_BROWN = item(9244010432, "Curly Fade - Brown", KIND.HAIR),
	TOP_KNOT_BLACK = item(9174354743, "Top Knot - Black", KIND.HAIR),
	-- Accessories: headphones and hats (HatAccessory), sunglasses (FaceAccessory).
	BLACK_CAP = item(3210191970, "Buddy's Black Cap", KIND.HAT),
	OLIVE_TRILBY = item(100425085, "Olive Trilby", KIND.HAT), -- a soft bucket hat
	CASEYS_SHADES = item(301820642, "Casey’s Shades", KIND.FACE), -- aviators, dark blue lenses
	RED_SUNGLASSES = item(15726993, "Red Sunglasses", KIND.FACE), -- red frames, black lenses
	-- Layered clothing: tees and tanks.
	GRAY_TSHIRT = item(9112474888, "Basic T-Shirt - Gray", KIND.T_SHIRT),
	TANK_TOP_BLUE = item(11572102984, "Tank Top - Blue", KIND.T_SHIRT), -- deep navy
	TIE_DYE_BLUE = item(7272490700, "T-Shirt_TyeDye_001-Blue", KIND.T_SHIRT),
	TIE_DYE_PINK = item(7178732890, "T-Shirt_TyeDye_001-Pink", KIND.T_SHIRT), -- pink and red
	TIE_DYE_RAINBOW = item(6984732580, "LC_TShirt_TyeDye_001_Accessory", KIND.T_SHIRT), -- a rainbow spiral
	BASEBALL_RED = item(7178740556, "Baseball Long Sleeve - Red", KIND.T_SHIRT), -- white body, red sleeves
	-- Layered clothing: shirts, blouses and tops.
	TIE_FRONT_TOP_BLUE = item(9174384558, "Tie-Front Top - Blue", KIND.SHIRT),
	FLORAL_BLOUSE_BLUE = item(9728276637, "Floral Blouse - Blue", KIND.SHIRT),
	FLORAL_BLOUSE_ORANGE = item(9620962851, "Floral Blouse - Orange", KIND.SHIRT),
	FLORAL_BUTTON_DOWN_BLUE = item(9620983014, "Floral Button Down - Blue", KIND.SHIRT), -- a camp-collar print
	BLOUSE_BLUE_DOTTED = item(9621029778, "Blouse - Blue Dotted", KIND.SHIRT),
	MEHNDI_TOP_PINK = item(14532205898, "Pink Mehndi Sleeveless Top", KIND.SHIRT), -- magenta, a gold print
	RUFFLED_V_NECK_WHITE = item(9621010876, "Ruffled V-Neck - White", KIND.SHIRT),
	FANCY_BUTTON_DOWN_PINK = item(8044152322, "Fancy Button Down - Pink", KIND.SHIRT), -- dusty mauve
	FLANNEL_GRAY = item(9284547327, "Flannel - Gray", KIND.SHIRT),
	-- Layered clothing: jackets and coats.
	BIKER_JACKET_PURPLE = item(7193190834, "Biker Jacket - Purple", KIND.JACKET), -- purple and black moto
	BIKER_JACKET_ORANGE = item(8648583485, "Biker Jacket - Orange", KIND.JACKET), -- orange and black moto
	BIKER_JACKET_RED = item(7193190140, "Biker Jacket - White", KIND.JACKET), -- renders red and black despite its name
	DENIM_JACKET_LIGHT = item(8516609675, "Denim Jacket - Light Wash", KIND.JACKET),
	DENIM_JACKET_WHITE = item(8516612751, "Denim Jacket - White", KIND.JACKET),
	ZIP_HOODIE_ORANGE = item(6984765766, "Zip Hoodie - Orange", KIND.JACKET),
	ZIP_HOODIE_TEAL = item(8648389231, "Zip Hoodie - Teal", KIND.JACKET),
	BROWN_LEATHER_JACKET = item(6984767443, "Leather Jacket - Brown", KIND.JACKET),
	-- Layered clothing: trousers and leggings.
	WHITE_STRAIGHT_LEG = item(7272464582, "Pants-StraightLeg-White", KIND.PANTS),
	GREEN_STRAIGHT_LEG = item(7272483155, "Pants-StraightLeg-Green", KIND.PANTS), -- olive
	BROWN_SLIM_TROUSERS = item(8721985925, "Motorcycle Pants - Brown", KIND.PANTS),
	TEAL_NEOPRENE_PANTS = item(7192677762, "Pants-Neoprene-Teal", KIND.PANTS), -- teal leggings
	RED_TARTAN_PANTS = item(7192678879, "Pants-Tartan-Red", KIND.PANTS),
	BW_TARTAN_PANTS = item(9118470838, "Tartan Pants - B&W", KIND.PANTS), -- a black and white check
	-- Layered clothing: shorts.
	BAGGY_JEAN_SHORTS = item(9793185584, "Baggy Jean Shorts - Medium Wash", KIND.SHORTS), -- knee length
	LIGHT_JEAN_SHORTS = item(7192687500, "Jean Shorts - Light Wash", KIND.SHORTS), -- frayed cutoffs
	DARK_JEAN_SHORTS = item(7192686536, "Shorts-Female-Jeans-DarkBlue", KIND.SHORTS), -- frayed cutoffs
	-- Layered clothing: skirts.
	FLORAL_SKIRT_BLUE = item(10012149231, "Floral Skirt - Blue", KIND.DRESS_SKIRT),
	FLORAL_SKIRT_WATERMELON = item(10012135826, "Floral Skirt - Watermelon", KIND.DRESS_SKIRT), -- red and pink
	FLORAL_SKIRT_YELLOW = item(9913439164, "Floral Skirt - Yellow", KIND.DRESS_SKIRT),
	LONG_RUFFLE_SKIRT_BLUE = item(9274449156, "Long Ruffle Skirt - Blue", KIND.DRESS_SKIRT),
	TENNIS_SKIRT_PINK = item(9913436024, "Tennis Skirt - Light Pink", KIND.DRESS_SKIRT),
	TENNIS_SKIRT_WHITE = item(6984784654, "LC_Skirt_Tennis-White_001_Accessory", KIND.DRESS_SKIRT),
	RED_CHECK_MINI = item(7192694774, "Checkered Skirt - Red", KIND.DRESS_SKIRT), -- a red tartan mini
	LIGHT_YELLOW_CHIFFON = item(9274520393, "Chiffon Skirt - Light Yellow", KIND.DRESS_SKIRT), -- a pale floral
	-- Layered shoe pairs. Bundle 912, Military Boots - Brown
	MILITARY_BOOTS_BROWN = shoes(
		item(9542367726, "Military Boots - Brown - Left", KIND.LEFT_SHOE),
		item(9542376078, "Military Boots - Brown - Right", KIND.RIGHT_SHOE)
	),
	-- bundle 910, Flats - Beige
	FLATS_BEIGE = shoes(
		item(9538147267, "Flats - Beige - Left", KIND.LEFT_SHOE),
		item(9538149777, "Flats - Beige - Right", KIND.RIGHT_SHOE)
	),
	-- bundle 896, Sneakers - White
	SNEAKERS_WHITE = shoes(
		item(9482987287, "Sneakers - White - Left", KIND.LEFT_SHOE),
		item(9482991343, "Sneakers - White - Right", KIND.RIGHT_SHOE)
	),
	-- bundle 914, High Tops - White
	HIGH_TOPS_WHITE = shoes(
		item(9542380884, "High Tops - White - Left", KIND.LEFT_SHOE),
		item(9542391112, "High Tops - White - Right", KIND.RIGHT_SHOE)
	),
	-- bundle 928, High Tops - Black (the right asset is named without "Right")
	HIGH_TOPS_BLACK = shoes(
		item(9614791602, "High Tops - Black - Left", KIND.LEFT_SHOE),
		item(9614793581, "High Tops - Black", KIND.RIGHT_SHOE)
	),
	-- bundle 894, Canvas Shoes - White
	CANVAS_WHITE = shoes(
		item(9481782649, "Canvas Shoes - White - Left", KIND.LEFT_SHOE),
		item(9481786623, "Canvas Shoes - White - Right", KIND.RIGHT_SHOE)
	),
	-- bundle 905, Canvas Shoes - Gray
	CANVAS_GRAY = shoes(
		item(9483690316, "Canvas Shoes - Gray - Left", KIND.LEFT_SHOE),
		item(9483697460, "Canvas Shoes - Gray - Right", KIND.RIGHT_SHOE)
	),
	-- bundle 881, Canvas Shoes - Blue (a denim-blue slip-on)
	CANVAS_BLUE = shoes(
		item(7192843096, "Shoes-Skate-Left-Blue", KIND.LEFT_SHOE),
		item(7192846003, "Shoes-Skate-Right-Blue", KIND.RIGHT_SHOE)
	),
	-- Skin: the deepest of the twelve tones.
	EBONY = rgb(78, 52, 40),
})

local DJ, EVENT = SeoulLookData.DJ, SeoulLookData.EVENT

-- The DJs: the headliner, then the six hype DJs, each in a statement jacket or a harness and black headphones.
SeoulLookData.DJ_LOOKS = table.freeze({
	look(FEMALE, {
		name = "Dain",
		role = DJ,
		skin = SKIN.LIGHT_WARM,
		scales = scales(0.97, 0.74, 0.97, 0.8, 0.2),
		face = ITEMS.MISSY_FACE,
		layered = { SEOUL.WHITE_STRAIGHT_LEG, ITEMS.TANK_TOP_WHITE, ITEMS.WHITE_COLLARED_LEATHER_JACKET },
		hair = SEOUL.STRAIGHT_BANGS_BLACK,
		accessories = { ITEMS.BLACK_HEADPHONES },
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "The headliner: white collared leather biker jacket over a white tank and white trousers, black combat "
			.. "boots, black headphones; long black hair with blunt bangs; light warm skin",
	}),
	look(FEMALE, {
		name = "Yeseo",
		role = DJ,
		skin = SKIN.TAN,
		scales = scales(0.95, 0.75, 0.97, 0.75, 0.2),
		face = ITEMS.SMILING_GIRL,
		layered = { ITEMS.BLACK_WETSUIT_PANTS, ITEMS.BLACK_TSHIRT, SEOUL.BIKER_JACKET_PURPLE },
		hair = SEOUL.PONY_TAIL_BLONDE,
		accessories = { ITEMS.BLACK_HEADPHONES },
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "A hype DJ: purple and black moto jacket over a black tee and sleek black leggings, black combat "
			.. "boots, black headphones; blonde ponytail; tan skin",
	}),
	look(FEMALE, {
		name = "Lumi",
		role = DJ,
		skin = SKIN.PORCELAIN,
		scales = scales(0.93, 0.72, 0.96, 0.85, 0.2),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		layered = { ITEMS.BLACK_DENIM_MINI, ITEMS.BLACK_TANK, SEOUL.BIKER_JACKET_ORANGE },
		hair = SEOUL.SHORT_SLEEK_RED,
		accessories = { ITEMS.BLACK_HEADPHONES },
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "A hype DJ: orange and black moto jacket over a black tank and a black mini skirt, black combat boots, "
			.. "black headphones; short sleek red hair; porcelain skin",
	}),
	look(FEMALE, {
		name = "Ahyoung",
		role = DJ,
		skin = SKIN.BROWN,
		scales = scales(0.96, 0.75, 0.97, 0.75, 0.15),
		face = ITEMS.JOYFUL_SMILE,
		layered = { ITEMS.BLACK_SLIM_TROUSERS, ITEMS.BLACK_TANK, ITEMS.RED_TRENCH_COAT },
		hair = SEOUL.BLACK_ACTION_PONYTAIL,
		accessories = { ITEMS.BLACK_HEADPHONES },
		shoes = SHOES.DRESS_BW,
		intent = "A hype DJ: long red trench open over a black tank and slim black trousers, black and white spectator "
			.. "shoes, black headphones; long black ponytail; brown skin",
	}),
	look(FEMALE, {
		name = "Saebom",
		role = DJ,
		skin = SKIN.IVORY,
		scales = scales(0.94, 0.73, 0.96, 0.8, 0.25),
		face = ITEMS.KATE_FACE_86487722,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.TIE_FRONT_TOP_WHITE },
		hair = SEOUL.CITY_SHORT_BOB,
		accessories = { ITEMS.BLACK_HEADPHONES, SEOUL.CASEYS_SHADES },
		shoes = SHOES.FLATS_BLACK,
		garments = { GARMENT.Harness },
		intent = "A hype DJ: matte black strap harness with a steel ring over a white tie-front top and black "
			.. "trousers, black flats, black headphones and blue-lensed aviators; short bob; ivory skin",
	}),
	look(MALE, {
		name = "Junho",
		role = DJ,
		skin = SKIN.CARAMEL,
		scales = scales(1.02, 0.86, 1, 0.4, 0.15),
		face = ITEMS.CHECK_IT,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.BLACK_TSHIRT, SEOUL.BIKER_JACKET_RED },
		hair = SEOUL.SIDESWEPT_DREADS_BLACK,
		accessories = { ITEMS.BLACK_HEADPHONES },
		shoes = SHOES.DRESS_BLACK,
		intent = "A hype DJ: red and black moto jacket over a black tee and black trousers, black dress shoes, black "
			.. "headphones; black sideswept dreads; caramel skin",
	}),
	look(MALE, {
		name = "Kai",
		role = DJ,
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(1.01, 0.85, 1, 0.45, 0.1),
		face = ITEMS.MAX_FACE,
		layered = { SEOUL.RED_TARTAN_PANTS, ITEMS.TANK_TOP_WHITE },
		hair = SEOUL.SHORT_FRINGE_BLONDE,
		accessories = { ITEMS.BLACK_HEADPHONES, SEOUL.CASEYS_SHADES },
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		garments = { GARMENT.Harness },
		intent = "A hype DJ: matte black strap harness with a steel ring over a white tank and red tartan trousers, "
			.. "black combat boots, black headphones and blue-lensed aviators; blonde short fringe; light neutral skin",
	}),
})

-- The crowd's women: tie-dye, florals, tanks and light denim over printed skirts, white trousers and leggings.
local CROWD_WOMEN = {
	look(FEMALE, {
		name = "Hyerin",
		role = EVENT,
		skin = SKIN.PORCELAIN,
		scales = scales(0.94, 0.73, 0.97, 0.8, 0.2),
		face = ITEMS.JOYFUL_SMILE,
		layered = { SEOUL.LIGHT_JEAN_SHORTS, SEOUL.TIE_DYE_RAINBOW },
		hair = SEOUL.WAVY_MIDDLE_PART_RED,
		accessories = { SEOUL.RED_SUNGLASSES },
		shoes = SEOUL.SNEAKERS_WHITE,
		intent = "Rainbow tie-dye tee and light denim cutoffs, white sneakers, red sunglasses; wavy red hair; porcelain "
			.. "skin",
	}),
	look(FEMALE, {
		name = "Minji",
		role = EVENT,
		skin = SKIN.TAN,
		scales = scales(0.95, 0.74, 0.97, 0.75, 0.15),
		face = ITEMS.SMILING_GIRL,
		layered = { SEOUL.FLORAL_SKIRT_YELLOW, SEOUL.TIE_FRONT_TOP_BLUE },
		hair = SEOUL.BRAIDED_BLACK,
		shoes = SEOUL.CANVAS_WHITE,
		intent = "Blue tie-front top over a yellow floral skirt, white canvas shoes; black braided bob; tan skin",
	}),
	look(FEMALE, {
		name = "Eunseo",
		role = EVENT,
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.93, 0.72, 0.96, 0.85, 0.25),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		layered = { SEOUL.TENNIS_SKIRT_PINK, SEOUL.TIE_DYE_PINK },
		hair = SEOUL.STRAIGHT_BANGS_BROWN,
		shoes = SEOUL.HIGH_TOPS_WHITE,
		intent = "Pink tie-dye tee over a light pink pleated mini, white high tops; long brown hair with blunt bangs; "
			.. "light beige skin",
	}),
	look(FEMALE, {
		name = "Yuri",
		role = EVENT,
		skin = SKIN.LIGHT_WARM,
		scales = scales(0.96, 0.75, 0.97, 0.75, 0.2),
		face = ITEMS.WOMAN_FACE,
		layered = { SEOUL.FLORAL_SKIRT_WATERMELON, ITEMS.TANK_TOP_WHITE, SEOUL.DENIM_JACKET_LIGHT },
		hair = SEOUL.MEDIUM_MIDDLE_PART_BLONDE,
		accessories = { SEOUL.CASEYS_SHADES },
		shoes = SEOUL.CANVAS_BLUE,
		intent = "Light denim jacket over a white tank and a red and pink floral skirt, blue slip-ons, blue-lensed "
			.. "aviators; blonde middle part; light warm skin",
	}),
	look(FEMALE, {
		name = "Dasom",
		role = EVENT,
		skin = SKIN.DEEP_BROWN,
		scales = scales(0.95, 0.75, 0.97, 0.8, 0.15),
		face = ITEMS.GOOD_INTENTIONED,
		layered = { SEOUL.LONG_RUFFLE_SKIRT_BLUE, SEOUL.FLORAL_BLOUSE_ORANGE },
		hair = SEOUL.CURLY_AFRO_BLACK,
		shoes = SEOUL.FLATS_BEIGE,
		intent = "Orange floral blouse over a long blue ruffle skirt, beige flats; black curly afro; deep brown skin",
	}),
	look(FEMALE, {
		name = "Haein",
		role = EVENT,
		skin = SKIN.HONEY,
		scales = scales(0.94, 0.73, 0.96, 0.8, 0.2),
		face = ITEMS.MISSY_FACE,
		layered = { SEOUL.DARK_JEAN_SHORTS, SEOUL.MEHNDI_TOP_PINK },
		hair = SEOUL.BLACK_ACTION_PONYTAIL,
		shoes = SEOUL.HIGH_TOPS_BLACK,
		intent = "Magenta sleeveless top with a gold print over dark denim cutoffs, black high tops; long black "
			.. "ponytail; honey skin",
	}),
	look(FEMALE, {
		name = "Jiwon",
		role = EVENT,
		skin = SKIN.IVORY,
		scales = scales(0.95, 0.74, 0.97, 0.75, 0.25),
		face = ITEMS.KATE_FACE_86487722,
		layered = { SEOUL.RED_CHECK_MINI, SEOUL.TANK_TOP_BLUE, SEOUL.ZIP_HOODIE_TEAL },
		hair = SEOUL.SHORT_SLEEK_RED,
		shoes = SEOUL.SNEAKERS_WHITE,
		intent = "Teal zip hoodie open over a navy tank and a red tartan mini, white sneakers; short sleek red hair; "
			.. "ivory skin",
	}),
	look(FEMALE, {
		name = "Saerom",
		role = EVENT,
		skin = SKIN.CARAMEL,
		scales = scales(0.97, 0.75, 0.97, 0.75, 0.1),
		face = SEOUL.LUMBER_JESSIE_FACE,
		layered = { SEOUL.TENNIS_SKIRT_WHITE, SEOUL.BLOUSE_BLUE_DOTTED },
		hair = SEOUL.TOP_KNOT_BROWN,
		shoes = SEOUL.CANVAS_GRAY,
		intent = "Blue dotted blouse over a white pleated mini, grey canvas shoes; brown top knot; caramel skin",
	}),
	look(FEMALE, {
		name = "Nabi",
		role = EVENT,
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.93, 0.72, 0.96, 0.85, 0.2),
		face = ITEMS.SMILE,
		layered = { SEOUL.TEAL_NEOPRENE_PANTS, SEOUL.TIE_DYE_BLUE },
		hair = SEOUL.STRAIGHT_BANGS_BLONDE,
		shoes = SEOUL.SNEAKERS_WHITE,
		intent = "Blue tie-dye tee over teal leggings, white sneakers; long blonde hair with blunt bangs; light "
			.. "neutral skin",
	}),
	look(FEMALE, {
		name = "Ayumi",
		role = EVENT,
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.96, 0.74, 0.97, 0.8, 0.15),
		face = ITEMS.JOYFUL_SMILE,
		layered = { SEOUL.FLORAL_SKIRT_BLUE, SEOUL.RUFFLED_V_NECK_WHITE },
		hair = SEOUL.BRUNETTE_BUN,
		accessories = { SEOUL.OLIVE_TRILBY },
		shoes = SEOUL.FLATS_BEIGE,
		intent = "White ruffled V-neck over a blue floral skirt, beige flats, an olive bucket hat; brunette bun; light "
			.. "neutral skin",
	}),
	look(FEMALE, {
		name = "Mika",
		role = EVENT,
		skin = SKIN.WARM_BEIGE,
		scales = scales(0.95, 0.73, 0.97, 0.75, 0.2),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		layered = { SEOUL.BW_TARTAN_PANTS, ITEMS.TANK_TOP_RED },
		hair = SEOUL.FEMALE_003_BLACK,
		shoes = SEOUL.MILITARY_BOOTS_BROWN,
		intent = "Burgundy tank over black and white check trousers, brown combat boots; long black centre-parted "
			.. "hair; warm beige skin",
	}),
	look(FEMALE, {
		name = "Leila",
		role = EVENT,
		skin = SKIN.BROWN,
		scales = scales(0.94, 0.75, 0.97, 0.8, 0.2),
		face = ITEMS.SMILING_GIRL,
		layered = { SEOUL.LIGHT_YELLOW_CHIFFON, SEOUL.FANCY_BUTTON_DOWN_PINK },
		hair = SEOUL.CURLY_AFRO_COOL_BROWN,
		shoes = SEOUL.CANVAS_WHITE,
		intent = "Mauve button-up over a long pale yellow floral skirt, white canvas shoes; brown curly afro; brown "
			.. "skin",
	}),
	look(FEMALE, {
		name = "Zara",
		role = EVENT,
		skin = SEOUL.EBONY,
		scales = scales(0.97, 0.76, 0.97, 0.75, 0.15),
		face = ITEMS.GOOD_INTENTIONED,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, SEOUL.TANK_TOP_BLUE, SEOUL.DENIM_JACKET_WHITE },
		hair = SEOUL.BRAIDED_COOL_BROWN,
		shoes = SEOUL.HIGH_TOPS_WHITE,
		intent = "White denim jacket over a navy tank and black trousers, white high tops; brown braided bob; ebony skin",
	}),
	look(FEMALE, {
		name = "Iris",
		role = EVENT,
		skin = SKIN.TAN,
		scales = scales(0.95, 0.74, 0.97, 0.8, 0.25),
		face = ITEMS.WOMAN_FACE,
		layered = { SEOUL.WHITE_STRAIGHT_LEG, SEOUL.FLORAL_BLOUSE_BLUE },
		hair = ITEMS.WAVY_MIDDLE_PART_BROWN,
		accessories = { SEOUL.RED_SUNGLASSES },
		shoes = SEOUL.SNEAKERS_WHITE,
		intent = "Blue floral blouse and white trousers, white sneakers, red sunglasses; wavy brown hair; tan skin",
	}),
	look(FEMALE, {
		name = "Nina",
		role = EVENT,
		skin = SKIN.WARM_BEIGE,
		scales = scales(0.93, 0.73, 0.96, 0.85, 0.2),
		face = ITEMS.MISSY_FACE,
		layered = { ITEMS.BLACK_DENIM_MINI, SEOUL.TIE_DYE_PINK, SEOUL.ZIP_HOODIE_ORANGE },
		hair = ITEMS.PONY_TAIL_BLACK,
		shoes = SEOUL.CANVAS_GRAY,
		intent = "Orange zip hoodie open over a pink tie-dye tee and a black mini skirt, grey canvas shoes; black "
			.. "ponytail; warm beige skin",
	}),
	look(FEMALE, {
		name = "Hanbyul",
		role = EVENT,
		skin = SKIN.HONEY,
		scales = scales(0.96, 0.75, 0.97, 0.75, 0.15),
		face = ITEMS.KATE_FACE_86487722,
		layered = { SEOUL.LONG_RUFFLE_SKIRT_BLUE, ITEMS.TIE_FRONT_TOP_WHITE, SEOUL.DENIM_JACKET_LIGHT },
		hair = SEOUL.LONG_BRUNETTE,
		accessories = { SEOUL.BLACK_CAP },
		shoes = SEOUL.SNEAKERS_WHITE,
		intent = "Light denim jacket over a white tie-front top and a long blue ruffle skirt, white sneakers, a black "
			.. "cap; long brunette hair; honey skin",
	}),
}

-- The crowd's men: camp-collar prints, tie-dye, tanks and hoodies over coloured and tartan trousers.
local CROWD_MEN = {
	look(MALE, {
		name = "Doyun",
		role = EVENT,
		skin = SKIN.LIGHT_WARM,
		scales = scales(1.01, 0.86, 1, 0.4, 0.15),
		face = ITEMS.CHILL,
		layered = { SEOUL.WHITE_STRAIGHT_LEG, SEOUL.FLORAL_BUTTON_DOWN_BLUE },
		hair = SEOUL.SURFER_BLACK,
		accessories = { SEOUL.CASEYS_SHADES },
		shoes = SEOUL.CANVAS_WHITE,
		intent = "Blue floral camp-collar shirt and white trousers, white canvas shoes, blue-lensed aviators; black "
			.. "surfer hair; light warm skin",
	}),
	look(MALE, {
		name = "Siwan",
		role = EVENT,
		skin = SKIN.IVORY,
		scales = scales(1.02, 0.85, 0.98, 0.4, 0.15),
		face = ITEMS.CHECK_IT,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, SEOUL.TIE_DYE_BLUE, SEOUL.ZIP_HOODIE_ORANGE },
		hair = SEOUL.MEDIUM_MIDDLE_PART_BLACK,
		shoes = SEOUL.HIGH_TOPS_BLACK,
		intent = "Orange zip hoodie open over a blue tie-dye tee and black trousers, black high tops; black middle "
			.. "part; ivory skin",
	}),
	look(MALE, {
		name = "Jaeho",
		role = EVENT,
		skin = SKIN.BROWN,
		scales = scales(1, 0.87, 1, 0.4, 0.1),
		face = ITEMS.MAN_FACE,
		layered = { SEOUL.BAGGY_JEAN_SHORTS, SEOUL.BASEBALL_RED },
		hair = SEOUL.SHORT_CURLS_BLACK,
		accessories = { SEOUL.BLACK_CAP },
		shoes = SEOUL.SNEAKERS_WHITE,
		intent = "White and red baseball tee over knee-length denim shorts, white sneakers, a black cap; short black "
			.. "curls; brown skin",
	}),
	look(MALE, {
		name = "Hyunsu",
		role = EVENT,
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(1.03, 0.85, 1, 0.45, 0.15),
		face = ITEMS.SMILE,
		layered = { SEOUL.BROWN_SLIM_TROUSERS, ITEMS.TANK_TOP_WHITE, SEOUL.DENIM_JACKET_WHITE },
		hair = SEOUL.SIDE_PART_BLONDE,
		shoes = SEOUL.MILITARY_BOOTS_BROWN,
		intent = "White denim jacket over a white tank and slim brown trousers, brown combat boots; blonde side part; "
			.. "light beige skin",
	}),
	look(MALE, {
		name = "Leo",
		role = EVENT,
		skin = SKIN.DEEP_BROWN,
		scales = scales(1.02, 0.88, 1, 0.4, 0.15),
		face = ITEMS.MAX_FACE,
		layered = { SEOUL.GREEN_STRAIGHT_LEG, ITEMS.BLACK_TSHIRT, SEOUL.FLANNEL_GRAY },
		hair = SEOUL.SIDESWEPT_DREADS_BROWN,
		shoes = SEOUL.HIGH_TOPS_WHITE,
		intent = "Charcoal check flannel over a black tee and olive trousers, white high tops; brown sideswept dreads; "
			.. "deep brown skin",
	}),
	look(MALE, {
		name = "Tomas",
		role = EVENT,
		skin = SKIN.PORCELAIN,
		scales = scales(1.01, 0.84, 0.98, 0.4, 0.1),
		face = SEOUL.LUMBER_JOE_FACE,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, SEOUL.TIE_DYE_RAINBOW, SEOUL.DENIM_JACKET_LIGHT },
		hair = SEOUL.SHORT_SLEEK_BLONDE,
		shoes = SEOUL.CANVAS_BLUE,
		intent = "Light denim jacket over a rainbow tie-dye tee and black trousers, blue slip-ons; short sleek blonde "
			.. "hair; porcelain skin",
	}),
	look(MALE, {
		name = "Kenta",
		role = EVENT,
		skin = SKIN.HONEY,
		scales = scales(1, 0.86, 1, 0.5, 0.2),
		face = ITEMS.CHECK_IT,
		layered = { SEOUL.RED_TARTAN_PANTS, SEOUL.TANK_TOP_BLUE, SEOUL.ZIP_HOODIE_TEAL },
		hair = SEOUL.TOP_KNOT_BLACK,
		shoes = SEOUL.SNEAKERS_WHITE,
		intent = "Teal zip hoodie open over a navy tank and red tartan trousers, white sneakers; black top knot; honey "
			.. "skin",
	}),
	look(MALE, {
		name = "Yusuf",
		role = EVENT,
		skin = SKIN.BROWN,
		scales = scales(1.02, 0.87, 1, 0.4, 0.15),
		face = SEOUL.DR_SMYTH_FACE_86487660,
		layered = { SEOUL.WHITE_STRAIGHT_LEG, SEOUL.GRAY_TSHIRT, SEOUL.BROWN_LEATHER_JACKET },
		hair = SEOUL.CURLY_FADE_BROWN,
		accessories = { SEOUL.RED_SUNGLASSES },
		shoes = SEOUL.CANVAS_GRAY,
		intent = "Brown leather jacket over a grey tee and white trousers, grey canvas shoes, red sunglasses; brown "
			.. "curly fade; brown skin",
	}),
}

-- The crowd: the women, then the men.
local crowd: { Look } = table.clone(CROWD_WOMEN)
table.move(CROWD_MEN, 1, #CROWD_MEN, #crowd + 1, crowd)
SeoulLookData.CROWD_LOOKS = table.freeze(crowd)

return table.freeze(SeoulLookData)
