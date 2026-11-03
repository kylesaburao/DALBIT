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
-- The DJs (the user, answer 41): the house's upscale nightlife pushed toward a festival stage, all statement jackets,
-- every DJ in black headphones like ECLIPSE's; the headliner in white leather, so the star reads from the floor. The
-- crowd (answer 42): casual festival wear in colour (tie-dye and floral tops, tanks, light denim, bright hoodies,
-- printed skirts, tartan, sneakers and canvas shoes), so the stadium reads differently from ECLIPSE's black.
-- Each pool keeps two women to each man (the DJs' seven as five and two, the nearest split), and every look of a
-- presentation wears one head (the classic Woman or Man Head), which HouseRules.roster splits a pool by. Every look
-- wears a layered shoe pair and no classic pants (a classic pants texture paints its own shoes). No two looks here, in
-- ClubLookData, ClubberLookData, HouseLookData, StreetLookData or CelebLookData share face, hair and skin together.
-- Items: any Roblox-made catalogue item, priced, free or off sale, never an upload or a third party's; no logos.
-- Mirror of studio/club/SeoulLookData.luau in the project folder.
local ClubLookData = require("./ClubLookData")

type Spec = ClubLookData.Spec
type Item = ClubLookData.Item
type Shoes = ClubLookData.Shoes
type Scales = ClubLookData.Scales
type Body = ClubLookData.Body
type Build = ClubLookData.Build
type Rgb = ClubLookData.Rgb
export type Look = ClubLookData.Look

local SeoulLookData = {}

SeoulLookData.DJ = ClubLookData.DJ
SeoulLookData.EVENT = ClubLookData.EVENT

local KIND = ClubLookData.KIND

-- a skin colour: Color3 in Roblox, its channels off it (the offline tests). Which one depends on where it runs, so
-- the cast names the shape both share (Rgb's channels).
local rgb = (
	if Color3 ~= nil
		then Color3.fromRGB
		else function(r: number, g: number, b: number): Rgb
			return table.freeze({ R = r / 255, G = g / 255, B = b / 255 }) :: Rgb
		end
) :: (number, number, number) -> Rgb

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
	-- Roblox's Man body (R15 parts), for the male looks.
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
	LUMBER_JESSIE_FACE = item(5832658029, "Lumber Jessie - Face", KIND.CLASSIC_FACE),
	MAN_FACE = item(86487700, "Man Face", KIND.CLASSIC_FACE),
	SMILE = item(144075659, "Smile", KIND.CLASSIC_FACE),
	CHILL = item(7074764, "Chill", KIND.CLASSIC_FACE),
	CHECK_IT = item(7074786, "Check It", KIND.CLASSIC_FACE),
	MAX_FACE = item(86485370, "Max Face", KIND.CLASSIC_FACE),
	DR_SMYTH_FACE_86487660 = item(86487660, "Dr. Smyth Face", KIND.CLASSIC_FACE),
	LUMBER_JOE_FACE = item(5830113805, "Lumber Joe - Face", KIND.CLASSIC_FACE),
	-- Hair: the women's.
	STRAIGHT_BANGS_BLACK = item(6993754725, "Straight Bangs - Black", KIND.HAIR),
	STRAIGHT_BANGS_BROWN = item(7193449810, "Straight Bangs - Brown", KIND.HAIR),
	STRAIGHT_BANGS_BLONDE = item(7193448988, "Straight Bangs - Blonde", KIND.HAIR),
	PONY_TAIL_BLACK = item(7193442167, "Pony Tail - Black", KIND.HAIR),
	PONY_TAIL_BLONDE = item(9244095135, "Pony Tail - Blonde", KIND.HAIR),
	BLACK_ACTION_PONYTAIL = item(1708329071, "Black Action Ponytail", KIND.HAIR),
	WAVY_MIDDLE_PART_RED = item(9244114211, "Wavy Middle Part - Red", KIND.HAIR),
	WAVY_MIDDLE_PART_BROWN = item(7193448258, "Wavy Middle Part - Brown", KIND.HAIR),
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
	BLACK_HEADPHONES = item(10467314620, "Black Headphones", KIND.HAT),
	BLACK_CAP = item(3210191970, "Buddy's Black Cap", KIND.HAT),
	OLIVE_TRILBY = item(100425085, "Olive Trilby", KIND.HAT), -- a soft bucket hat
	CASEYS_SHADES = item(301820642, "Casey’s Shades", KIND.FACE), -- aviators, dark blue lenses
	RED_SUNGLASSES = item(15726993, "Red Sunglasses", KIND.FACE), -- red frames, black lenses
	-- Layered clothing: tees and tanks.
	BLACK_TSHIRT = item(9118511264, "Basic T-Shirt - Black", KIND.T_SHIRT),
	GRAY_TSHIRT = item(9112474888, "Basic T-Shirt - Gray", KIND.T_SHIRT),
	BLACK_TANK = item(11625093004, "Tank Top - Gray", KIND.T_SHIRT), -- renders black despite its name
	TANK_TOP_WHITE = item(11599979943, "Tank Top - White", KIND.T_SHIRT),
	TANK_TOP_BLUE = item(11572102984, "Tank Top - Blue", KIND.T_SHIRT), -- deep navy
	TANK_TOP_RED = item(11625089378, "Tank Top - Red", KIND.T_SHIRT), -- deep burgundy
	TIE_DYE_BLUE = item(7272490700, "T-Shirt_TyeDye_001-Blue", KIND.T_SHIRT),
	TIE_DYE_PINK = item(7178732890, "T-Shirt_TyeDye_001-Pink", KIND.T_SHIRT), -- pink and red
	TIE_DYE_RAINBOW = item(6984732580, "LC_TShirt_TyeDye_001_Accessory", KIND.T_SHIRT), -- a rainbow spiral
	BASEBALL_RED = item(7178740556, "Baseball Long Sleeve - Red", KIND.T_SHIRT), -- white body, red sleeves
	-- Layered clothing: shirts, blouses and tops.
	TIE_FRONT_TOP_WHITE = item(9240752338, "Tie-Front Top - White", KIND.SHIRT),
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
	WHITE_COLLARED_LEATHER_JACKET = item(7192546798, "Collared Leather Jacket - White", KIND.JACKET),
	BIKER_JACKET_PURPLE = item(7193190834, "Biker Jacket - Purple", KIND.JACKET), -- purple and black moto
	BIKER_JACKET_ORANGE = item(8648583485, "Biker Jacket - Orange", KIND.JACKET), -- orange and black moto
	BIKER_JACKET_RED = item(7193190140, "Biker Jacket - White", KIND.JACKET), -- renders red and black despite its name
	RED_TRENCH_COAT = item(7192535654, "Trench Coat - Red", KIND.JACKET),
	BUSINESS_COAT_SALMON = item(8516655378, "Business Coat - Salmon", KIND.JACKET), -- coral
	STRIPED_BUSINESS_COAT = item(8516648620, "Business Coat - Striped Gray", KIND.JACKET),
	DENIM_JACKET_LIGHT = item(8516609675, "Denim Jacket - Light Wash", KIND.JACKET),
	DENIM_JACKET_WHITE = item(8516612751, "Denim Jacket - White", KIND.JACKET),
	ZIP_HOODIE_ORANGE = item(6984765766, "Zip Hoodie - Orange", KIND.JACKET),
	ZIP_HOODIE_TEAL = item(8648389231, "Zip Hoodie - Teal", KIND.JACKET),
	BROWN_LEATHER_JACKET = item(6984767443, "Leather Jacket - Brown", KIND.JACKET),
	-- Layered clothing: trousers and leggings.
	BLACK_STRAIGHT_LEG = item(7272465495, "Pants-StraightLeg-Black", KIND.PANTS),
	WHITE_STRAIGHT_LEG = item(7272464582, "Pants-StraightLeg-White", KIND.PANTS),
	GREEN_STRAIGHT_LEG = item(7272483155, "Pants-StraightLeg-Green", KIND.PANTS), -- olive
	BLACK_SLIM_TROUSERS = item(8721962419, "Motorcycle Pants - Black", KIND.PANTS),
	BROWN_SLIM_TROUSERS = item(8721985925, "Motorcycle Pants - Brown", KIND.PANTS),
	BLACK_WETSUIT_PANTS = item(9120251003, "Wetsuit Pants -  Black", KIND.PANTS), -- sleek black leggings
	TEAL_NEOPRENE_PANTS = item(7192677762, "Pants-Neoprene-Teal", KIND.PANTS), -- teal leggings
	RED_TARTAN_PANTS = item(7192678879, "Pants-Tartan-Red", KIND.PANTS),
	BW_TARTAN_PANTS = item(9118470838, "Tartan Pants - B&W", KIND.PANTS), -- a black and white check
	-- Layered clothing: skirts.
	BLACK_DENIM_MINI = item(9284483200, "Skirt-Jean-Black", KIND.DRESS_SKIRT),
	FLORAL_SKIRT_BLUE = item(10012149231, "Floral Skirt - Blue", KIND.DRESS_SKIRT),
	FLORAL_SKIRT_WATERMELON = item(10012135826, "Floral Skirt - Watermelon", KIND.DRESS_SKIRT), -- red and pink
	FLORAL_SKIRT_YELLOW = item(9913439164, "Floral Skirt - Yellow", KIND.DRESS_SKIRT),
	LONG_RUFFLE_SKIRT_BLUE = item(9274449156, "Long Ruffle Skirt - Blue", KIND.DRESS_SKIRT),
	TENNIS_SKIRT_PINK = item(9913436024, "Tennis Skirt - Light Pink", KIND.DRESS_SKIRT),
	TENNIS_SKIRT_WHITE = item(6984784654, "LC_Skirt_Tennis-White_001_Accessory", KIND.DRESS_SKIRT),
	RED_CHECK_MINI = item(7192694774, "Checkered Skirt - Red", KIND.DRESS_SKIRT), -- a red tartan mini
	LIGHT_YELLOW_CHIFFON = item(9274520393, "Chiffon Skirt - Light Yellow", KIND.DRESS_SKIRT), -- a pale floral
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
	-- bundle 912, Military Boots - Brown
	MILITARY_BOOTS_BROWN = shoes(
		item(9542367726, "Military Boots - Brown - Left", KIND.LEFT_SHOE),
		item(9542376078, "Military Boots - Brown - Right", KIND.RIGHT_SHOE)
	),
	-- bundle 902, Flats - Black
	FLATS_BLACK = shoes(
		item(7193104827, "Shoes-Flats-Left-Black", KIND.LEFT_SHOE),
		item(7193106211, "Shoes-Flats-Right-Black", KIND.RIGHT_SHOE)
	),
	-- bundle 910, Flats - Beige
	FLATS_BEIGE = shoes(
		item(9538147267, "Flats - Beige - Left", KIND.LEFT_SHOE),
		item(9538149777, "Flats - Beige - Right", KIND.RIGHT_SHOE)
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
})

-- One plain colour for the head, arms and legs of a look: the twelve tones the club, the house and the street use.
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

-- Each presentation's head and body: the classic Woman or Man head (the face decal needs a classic head) and Roblox's
-- Woman or Man body. One head per presentation: HouseRules.roster splits a pool by it.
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

local DJ, EVENT = SeoulLookData.DJ, SeoulLookData.EVENT

-- The DJs: the headliner, then the six hype DJs, each in a statement jacket and black headphones.
SeoulLookData.DJ_LOOKS = table.freeze({
	look(FEMALE_BUILD, {
		name = "Dain",
		role = DJ,
		skin = SKIN.LIGHT_WARM,
		scales = scales(0.97, 0.74, 0.97, 0.8, 0.2),
		face = ITEMS.MISSY_FACE,
		layered = { ITEMS.WHITE_STRAIGHT_LEG, ITEMS.TANK_TOP_WHITE, ITEMS.WHITE_COLLARED_LEATHER_JACKET },
		hair = ITEMS.STRAIGHT_BANGS_BLACK,
		accessories = { ITEMS.BLACK_HEADPHONES },
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "The headliner: white collared leather biker jacket over a white tank and white trousers, black combat "
			.. "boots, black headphones; long black hair with blunt bangs; light warm skin",
	}),
	look(FEMALE_BUILD, {
		name = "Yeseo",
		role = DJ,
		skin = SKIN.TAN,
		scales = scales(0.95, 0.75, 0.97, 0.75, 0.2),
		face = ITEMS.SMILING_GIRL,
		layered = { ITEMS.BLACK_WETSUIT_PANTS, ITEMS.BLACK_TSHIRT, ITEMS.BIKER_JACKET_PURPLE },
		hair = ITEMS.PONY_TAIL_BLONDE,
		accessories = { ITEMS.BLACK_HEADPHONES },
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "A hype DJ: purple and black moto jacket over a black tee and sleek black leggings, black combat "
			.. "boots, black headphones; blonde ponytail; tan skin",
	}),
	look(FEMALE_BUILD, {
		name = "Lumi",
		role = DJ,
		skin = SKIN.PORCELAIN,
		scales = scales(0.93, 0.72, 0.96, 0.85, 0.2),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		layered = { ITEMS.BLACK_DENIM_MINI, ITEMS.BLACK_TANK, ITEMS.BIKER_JACKET_ORANGE },
		hair = ITEMS.SHORT_SLEEK_RED,
		accessories = { ITEMS.BLACK_HEADPHONES },
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "A hype DJ: orange and black moto jacket over a black tank and a black mini skirt, black combat boots, "
			.. "black headphones; short sleek red hair; porcelain skin",
	}),
	look(FEMALE_BUILD, {
		name = "Ahyoung",
		role = DJ,
		skin = SKIN.BROWN,
		scales = scales(0.96, 0.75, 0.97, 0.75, 0.15),
		face = ITEMS.JOYFUL_SMILE,
		layered = { ITEMS.BLACK_SLIM_TROUSERS, ITEMS.BLACK_TANK, ITEMS.RED_TRENCH_COAT },
		hair = ITEMS.BLACK_ACTION_PONYTAIL,
		accessories = { ITEMS.BLACK_HEADPHONES },
		shoes = SHOES.DRESS_BW,
		intent = "A hype DJ: long red trench open over a black tank and slim black trousers, black and white spectator "
			.. "shoes, black headphones; long black ponytail; brown skin",
	}),
	look(FEMALE_BUILD, {
		name = "Saebom",
		role = DJ,
		skin = SKIN.IVORY,
		scales = scales(0.94, 0.73, 0.96, 0.8, 0.25),
		face = ITEMS.KATE_FACE_86487722,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.TIE_FRONT_TOP_WHITE, ITEMS.BUSINESS_COAT_SALMON },
		hair = ITEMS.CITY_SHORT_BOB,
		accessories = { ITEMS.BLACK_HEADPHONES, ITEMS.CASEYS_SHADES },
		shoes = SHOES.FLATS_BLACK,
		intent = "A hype DJ: coral blazer over a white tie-front top and black trousers, black flats, black headphones "
			.. "and blue-lensed aviators; short bob; ivory skin",
	}),
	look(MALE_BUILD, {
		name = "Junho",
		role = DJ,
		skin = SKIN.CARAMEL,
		scales = scales(1.02, 0.86, 1, 0.4, 0.15),
		face = ITEMS.CHECK_IT,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.BLACK_TSHIRT, ITEMS.BIKER_JACKET_RED },
		hair = ITEMS.SIDESWEPT_DREADS_BLACK,
		accessories = { ITEMS.BLACK_HEADPHONES },
		shoes = SHOES.DRESS_BLACK,
		intent = "A hype DJ: red and black moto jacket over a black tee and black trousers, black dress shoes, black "
			.. "headphones; black sideswept dreads; caramel skin",
	}),
	look(MALE_BUILD, {
		name = "Kai",
		role = DJ,
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(1.01, 0.85, 1, 0.45, 0.1),
		face = ITEMS.MAX_FACE,
		layered = { ITEMS.RED_TARTAN_PANTS, ITEMS.TANK_TOP_WHITE, ITEMS.STRIPED_BUSINESS_COAT },
		hair = ITEMS.SHORT_FRINGE_BLONDE,
		accessories = { ITEMS.BLACK_HEADPHONES, ITEMS.CASEYS_SHADES },
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "A hype DJ: charcoal pinstripe blazer over a white tank and red tartan trousers, black combat boots, "
			.. "black headphones and blue-lensed aviators; blonde short fringe; light neutral skin",
	}),
})

-- The crowd's women: tie-dye, florals, tanks and light denim over printed skirts, white trousers and leggings.
local CROWD_WOMEN = {
	look(FEMALE_BUILD, {
		name = "Hyerin",
		role = EVENT,
		skin = SKIN.PORCELAIN,
		scales = scales(0.94, 0.73, 0.97, 0.8, 0.2),
		face = ITEMS.JOYFUL_SMILE,
		layered = { ITEMS.WHITE_STRAIGHT_LEG, ITEMS.TIE_DYE_RAINBOW },
		hair = ITEMS.WAVY_MIDDLE_PART_RED,
		accessories = { ITEMS.RED_SUNGLASSES },
		shoes = SHOES.SNEAKERS_WHITE,
		intent = "Rainbow tie-dye tee and white trousers, white sneakers, red sunglasses; wavy red hair; porcelain skin",
	}),
	look(FEMALE_BUILD, {
		name = "Minji",
		role = EVENT,
		skin = SKIN.TAN,
		scales = scales(0.95, 0.74, 0.97, 0.75, 0.15),
		face = ITEMS.SMILING_GIRL,
		layered = { ITEMS.FLORAL_SKIRT_YELLOW, ITEMS.TIE_FRONT_TOP_BLUE },
		hair = ITEMS.BRAIDED_BLACK,
		shoes = SHOES.CANVAS_WHITE,
		intent = "Blue tie-front top over a yellow floral skirt, white canvas shoes; black braided bob; tan skin",
	}),
	look(FEMALE_BUILD, {
		name = "Eunseo",
		role = EVENT,
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.93, 0.72, 0.96, 0.85, 0.25),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		layered = { ITEMS.TENNIS_SKIRT_PINK, ITEMS.TIE_DYE_PINK },
		hair = ITEMS.STRAIGHT_BANGS_BROWN,
		shoes = SHOES.HIGH_TOPS_WHITE,
		intent = "Pink tie-dye tee over a light pink pleated mini, white high tops; long brown hair with blunt bangs; "
			.. "light beige skin",
	}),
	look(FEMALE_BUILD, {
		name = "Yuri",
		role = EVENT,
		skin = SKIN.LIGHT_WARM,
		scales = scales(0.96, 0.75, 0.97, 0.75, 0.2),
		face = ITEMS.WOMAN_FACE,
		layered = { ITEMS.FLORAL_SKIRT_WATERMELON, ITEMS.TANK_TOP_WHITE, ITEMS.DENIM_JACKET_LIGHT },
		hair = ITEMS.MEDIUM_MIDDLE_PART_BLONDE,
		accessories = { ITEMS.CASEYS_SHADES },
		shoes = SHOES.CANVAS_BLUE,
		intent = "Light denim jacket over a white tank and a red and pink floral skirt, blue slip-ons, blue-lensed "
			.. "aviators; blonde middle part; light warm skin",
	}),
	look(FEMALE_BUILD, {
		name = "Dasom",
		role = EVENT,
		skin = SKIN.DEEP_BROWN,
		scales = scales(0.95, 0.75, 0.97, 0.8, 0.15),
		face = ITEMS.GOOD_INTENTIONED,
		layered = { ITEMS.LONG_RUFFLE_SKIRT_BLUE, ITEMS.FLORAL_BLOUSE_ORANGE },
		hair = ITEMS.CURLY_AFRO_BLACK,
		shoes = SHOES.FLATS_BEIGE,
		intent = "Orange floral blouse over a long blue ruffle skirt, beige flats; black curly afro; deep brown skin",
	}),
	look(FEMALE_BUILD, {
		name = "Haein",
		role = EVENT,
		skin = SKIN.HONEY,
		scales = scales(0.94, 0.73, 0.96, 0.8, 0.2),
		face = ITEMS.MISSY_FACE,
		layered = { ITEMS.BLACK_DENIM_MINI, ITEMS.MEHNDI_TOP_PINK },
		hair = ITEMS.BLACK_ACTION_PONYTAIL,
		shoes = SHOES.HIGH_TOPS_BLACK,
		intent = "Magenta sleeveless top with a gold print over a black mini skirt, black high tops; long black "
			.. "ponytail; honey skin",
	}),
	look(FEMALE_BUILD, {
		name = "Jiwon",
		role = EVENT,
		skin = SKIN.IVORY,
		scales = scales(0.95, 0.74, 0.97, 0.75, 0.25),
		face = ITEMS.KATE_FACE_86487722,
		layered = { ITEMS.RED_CHECK_MINI, ITEMS.TANK_TOP_BLUE, ITEMS.ZIP_HOODIE_TEAL },
		hair = ITEMS.SHORT_SLEEK_RED,
		shoes = SHOES.SNEAKERS_WHITE,
		intent = "Teal zip hoodie open over a navy tank and a red tartan mini, white sneakers; short sleek red hair; "
			.. "ivory skin",
	}),
	look(FEMALE_BUILD, {
		name = "Saerom",
		role = EVENT,
		skin = SKIN.CARAMEL,
		scales = scales(0.97, 0.75, 0.97, 0.75, 0.1),
		face = ITEMS.LUMBER_JESSIE_FACE,
		layered = { ITEMS.TENNIS_SKIRT_WHITE, ITEMS.BLOUSE_BLUE_DOTTED },
		hair = ITEMS.TOP_KNOT_BROWN,
		shoes = SHOES.CANVAS_GRAY,
		intent = "Blue dotted blouse over a white pleated mini, grey canvas shoes; brown top knot; caramel skin",
	}),
	look(FEMALE_BUILD, {
		name = "Nabi",
		role = EVENT,
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.93, 0.72, 0.96, 0.85, 0.2),
		face = ITEMS.SMILE,
		layered = { ITEMS.TEAL_NEOPRENE_PANTS, ITEMS.TIE_DYE_BLUE },
		hair = ITEMS.STRAIGHT_BANGS_BLONDE,
		shoes = SHOES.SNEAKERS_WHITE,
		intent = "Blue tie-dye tee over teal leggings, white sneakers; long blonde hair with blunt bangs; light "
			.. "neutral skin",
	}),
	look(FEMALE_BUILD, {
		name = "Ayumi",
		role = EVENT,
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.96, 0.74, 0.97, 0.8, 0.15),
		face = ITEMS.JOYFUL_SMILE,
		layered = { ITEMS.FLORAL_SKIRT_BLUE, ITEMS.RUFFLED_V_NECK_WHITE },
		hair = ITEMS.BRUNETTE_BUN,
		accessories = { ITEMS.OLIVE_TRILBY },
		shoes = SHOES.FLATS_BEIGE,
		intent = "White ruffled V-neck over a blue floral skirt, beige flats, an olive bucket hat; brunette bun; light "
			.. "neutral skin",
	}),
	look(FEMALE_BUILD, {
		name = "Mika",
		role = EVENT,
		skin = SKIN.WARM_BEIGE,
		scales = scales(0.95, 0.73, 0.97, 0.75, 0.2),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		layered = { ITEMS.BW_TARTAN_PANTS, ITEMS.TANK_TOP_RED },
		hair = ITEMS.FEMALE_003_BLACK,
		shoes = SHOES.MILITARY_BOOTS_BROWN,
		intent = "Burgundy tank over black and white check trousers, brown combat boots; long black centre-parted "
			.. "hair; warm beige skin",
	}),
	look(FEMALE_BUILD, {
		name = "Leila",
		role = EVENT,
		skin = SKIN.BROWN,
		scales = scales(0.94, 0.75, 0.97, 0.8, 0.2),
		face = ITEMS.SMILING_GIRL,
		layered = { ITEMS.LIGHT_YELLOW_CHIFFON, ITEMS.FANCY_BUTTON_DOWN_PINK },
		hair = ITEMS.CURLY_AFRO_COOL_BROWN,
		shoes = SHOES.CANVAS_WHITE,
		intent = "Mauve button-up over a long pale yellow floral skirt, white canvas shoes; brown curly afro; brown "
			.. "skin",
	}),
	look(FEMALE_BUILD, {
		name = "Zara",
		role = EVENT,
		skin = SKIN.EBONY,
		scales = scales(0.97, 0.76, 0.97, 0.75, 0.15),
		face = ITEMS.GOOD_INTENTIONED,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.TANK_TOP_BLUE, ITEMS.DENIM_JACKET_WHITE },
		hair = ITEMS.BRAIDED_COOL_BROWN,
		shoes = SHOES.HIGH_TOPS_WHITE,
		intent = "White denim jacket over a navy tank and black trousers, white high tops; brown braided bob; ebony skin",
	}),
	look(FEMALE_BUILD, {
		name = "Iris",
		role = EVENT,
		skin = SKIN.TAN,
		scales = scales(0.95, 0.74, 0.97, 0.8, 0.25),
		face = ITEMS.WOMAN_FACE,
		layered = { ITEMS.WHITE_STRAIGHT_LEG, ITEMS.FLORAL_BLOUSE_BLUE },
		hair = ITEMS.WAVY_MIDDLE_PART_BROWN,
		accessories = { ITEMS.RED_SUNGLASSES },
		shoes = SHOES.SNEAKERS_WHITE,
		intent = "Blue floral blouse and white trousers, white sneakers, red sunglasses; wavy brown hair; tan skin",
	}),
	look(FEMALE_BUILD, {
		name = "Nina",
		role = EVENT,
		skin = SKIN.WARM_BEIGE,
		scales = scales(0.93, 0.73, 0.96, 0.85, 0.2),
		face = ITEMS.MISSY_FACE,
		layered = { ITEMS.BLACK_DENIM_MINI, ITEMS.TIE_DYE_PINK, ITEMS.ZIP_HOODIE_ORANGE },
		hair = ITEMS.PONY_TAIL_BLACK,
		shoes = SHOES.CANVAS_GRAY,
		intent = "Orange zip hoodie open over a pink tie-dye tee and a black mini skirt, grey canvas shoes; black "
			.. "ponytail; warm beige skin",
	}),
	look(FEMALE_BUILD, {
		name = "Hanbyul",
		role = EVENT,
		skin = SKIN.HONEY,
		scales = scales(0.96, 0.75, 0.97, 0.75, 0.15),
		face = ITEMS.KATE_FACE_86487722,
		layered = { ITEMS.LONG_RUFFLE_SKIRT_BLUE, ITEMS.TIE_FRONT_TOP_WHITE, ITEMS.DENIM_JACKET_LIGHT },
		hair = ITEMS.LONG_BRUNETTE,
		accessories = { ITEMS.BLACK_CAP },
		shoes = SHOES.SNEAKERS_WHITE,
		intent = "Light denim jacket over a white tie-front top and a long blue ruffle skirt, white sneakers, a black "
			.. "cap; long brunette hair; honey skin",
	}),
}

-- The crowd's men: camp-collar prints, tie-dye, tanks and hoodies over coloured and tartan trousers.
local CROWD_MEN = {
	look(MALE_BUILD, {
		name = "Doyun",
		role = EVENT,
		skin = SKIN.LIGHT_WARM,
		scales = scales(1.01, 0.86, 1, 0.4, 0.15),
		face = ITEMS.CHILL,
		layered = { ITEMS.WHITE_STRAIGHT_LEG, ITEMS.FLORAL_BUTTON_DOWN_BLUE },
		hair = ITEMS.SURFER_BLACK,
		accessories = { ITEMS.CASEYS_SHADES },
		shoes = SHOES.CANVAS_WHITE,
		intent = "Blue floral camp-collar shirt and white trousers, white canvas shoes, blue-lensed aviators; black "
			.. "surfer hair; light warm skin",
	}),
	look(MALE_BUILD, {
		name = "Siwan",
		role = EVENT,
		skin = SKIN.IVORY,
		scales = scales(1.02, 0.85, 0.98, 0.4, 0.15),
		face = ITEMS.CHECK_IT,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.TIE_DYE_BLUE, ITEMS.ZIP_HOODIE_ORANGE },
		hair = ITEMS.MEDIUM_MIDDLE_PART_BLACK,
		shoes = SHOES.HIGH_TOPS_BLACK,
		intent = "Orange zip hoodie open over a blue tie-dye tee and black trousers, black high tops; black middle "
			.. "part; ivory skin",
	}),
	look(MALE_BUILD, {
		name = "Jaeho",
		role = EVENT,
		skin = SKIN.BROWN,
		scales = scales(1, 0.87, 1, 0.4, 0.1),
		face = ITEMS.MAN_FACE,
		layered = { ITEMS.BW_TARTAN_PANTS, ITEMS.BASEBALL_RED },
		hair = ITEMS.SHORT_CURLS_BLACK,
		accessories = { ITEMS.BLACK_CAP },
		shoes = SHOES.SNEAKERS_WHITE,
		intent = "White and red baseball tee over black and white check trousers, white sneakers, a black cap; short "
			.. "black curls; brown skin",
	}),
	look(MALE_BUILD, {
		name = "Hyunsu",
		role = EVENT,
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(1.03, 0.85, 1, 0.45, 0.15),
		face = ITEMS.SMILE,
		layered = { ITEMS.BROWN_SLIM_TROUSERS, ITEMS.TANK_TOP_WHITE, ITEMS.DENIM_JACKET_WHITE },
		hair = ITEMS.SIDE_PART_BLONDE,
		shoes = SHOES.MILITARY_BOOTS_BROWN,
		intent = "White denim jacket over a white tank and slim brown trousers, brown combat boots; blonde side part; "
			.. "light beige skin",
	}),
	look(MALE_BUILD, {
		name = "Leo",
		role = EVENT,
		skin = SKIN.DEEP_BROWN,
		scales = scales(1.02, 0.88, 1, 0.4, 0.15),
		face = ITEMS.MAX_FACE,
		layered = { ITEMS.GREEN_STRAIGHT_LEG, ITEMS.BLACK_TSHIRT, ITEMS.FLANNEL_GRAY },
		hair = ITEMS.SIDESWEPT_DREADS_BROWN,
		shoes = SHOES.HIGH_TOPS_WHITE,
		intent = "Charcoal check flannel over a black tee and olive trousers, white high tops; brown sideswept dreads; "
			.. "deep brown skin",
	}),
	look(MALE_BUILD, {
		name = "Tomas",
		role = EVENT,
		skin = SKIN.PORCELAIN,
		scales = scales(1.01, 0.84, 0.98, 0.4, 0.1),
		face = ITEMS.LUMBER_JOE_FACE,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.TIE_DYE_RAINBOW, ITEMS.DENIM_JACKET_LIGHT },
		hair = ITEMS.SHORT_SLEEK_BLONDE,
		shoes = SHOES.CANVAS_BLUE,
		intent = "Light denim jacket over a rainbow tie-dye tee and black trousers, blue slip-ons; short sleek blonde "
			.. "hair; porcelain skin",
	}),
	look(MALE_BUILD, {
		name = "Kenta",
		role = EVENT,
		skin = SKIN.HONEY,
		scales = scales(1, 0.86, 1, 0.5, 0.2),
		face = ITEMS.CHECK_IT,
		layered = { ITEMS.RED_TARTAN_PANTS, ITEMS.TANK_TOP_BLUE, ITEMS.ZIP_HOODIE_TEAL },
		hair = ITEMS.TOP_KNOT_BLACK,
		shoes = SHOES.SNEAKERS_WHITE,
		intent = "Teal zip hoodie open over a navy tank and red tartan trousers, white sneakers; black top knot; honey "
			.. "skin",
	}),
	look(MALE_BUILD, {
		name = "Yusuf",
		role = EVENT,
		skin = SKIN.BROWN,
		scales = scales(1.02, 0.87, 1, 0.4, 0.15),
		face = ITEMS.DR_SMYTH_FACE_86487660,
		layered = { ITEMS.WHITE_STRAIGHT_LEG, ITEMS.GRAY_TSHIRT, ITEMS.BROWN_LEATHER_JACKET },
		hair = ITEMS.CURLY_FADE_BROWN,
		accessories = { ITEMS.RED_SUNGLASSES },
		shoes = SHOES.CANVAS_GRAY,
		intent = "Brown leather jacket over a grey tee and white trousers, grey canvas shoes, red sunglasses; brown "
			.. "curly fade; brown skin",
	}),
}

-- The crowd: the women, then the men.
local crowd: { Look } = table.clone(CROWD_WOMEN)
table.move(CROWD_MEN, 1, #CROWD_MEN, #crowd + 1, crowd)
SeoulLookData.CROWD_LOOKS = table.freeze(crowd)

return table.freeze(SeoulLookData)
