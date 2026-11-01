--!strict
-- The experienced clubbers' looks as data (phase 5q, brief 18 item 25): a character class of their own, mostly in
-- ECLIPSE (about Kit.ClubLife.ClubberShare of its crowd, mixed with ClubLookData's upscale looks), a few in UMBRA and
-- on the street at night. Worn through ClubLooks.build (NpcLooks and the Part garments, the Chain among them). The
-- shape is ClubLookData's (NpcLooks' Look: skin, the six body scales and Roblox-made catalogue items, each id beside its
-- catalogue name, and an intent, the look's intended appearance in one line), plus each look's gender and its three
-- accent flags, set from what it wears so they can't disagree with it. Pure data: no Roblox API but Color3 for the
-- skins (an Rgb of its channels off Roblox: Skin), so the offline tests load it.
--
--   ClubberLookData.CLUBBER            -- the looks' role
--   ClubberLookData.FEMALE, .MALE      -- a look's gender, from its build (the Woman or the Man head and body)
--   ClubberLookData.LOOKS              -- { Look }: the 15 clubbers (10 women, then 5 men), each also with
--                                      --   gender  FEMALE or MALE
--                                      --   chain   true when it wears the Chain Part garment (a steel neck chain)
--                                      --   cap     true when it wears the black baseball cap
--                                      --   longHair true when its hair is one of the very long ones (LONG_HAIR)
--   ClubberLookData.LONG_HAIR          -- { [hair id] = true }: the very long hair, past the shoulders
--
-- The direction (the user, 2026-10-30: "Dark underground or clubbing nightlife outfits. Occasionally metal
-- chain/jewellery. Occasionally black baseball caps. Occasionally Very long hair for women"): all black, leather,
-- leggings, minis and combat boots, a few harnesses; no hoodies, cargo, sneakers, brands or logos, nothing daytime.
-- Every hair is black (no brown, auburn or blonde: lookrules' NOT_DARK_HAIR is kept out).
-- The accents are occasional and subtle: the chain on a third of the looks, the cap on a quarter, very long hair on a
-- third of the women. A chain or a harness is never worn under a jacket. Two women to each man, as ECLIPSE's pools;
-- every look of a presentation wears one head, which HouseRules.roster splits a pool by. No two looks here, in
-- ClubLookData, in HouseLookData or in StreetLookData share face, hair and skin together.
-- Items: Roblox-made catalogue items only (priced, free or off sale), never an upload or a third party's.
-- Mirror of studio/club/ClubberLookData.luau in the project folder.
local ClubberLookData = {}

ClubberLookData.CLUBBER = "Clubber"
ClubberLookData.FEMALE = "Female"
ClubberLookData.MALE = "Male"

-- A skin colour's channels, 0 to 1: what the offline luau CLI holds where Roblox holds a Color3.
export type Rgb = { R: number, G: number, B: number }
-- A look's skin colour: a Color3 in Roblox, an Rgb offline (both have R, G and B).
export type Skin = Color3 | Rgb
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
	gender: string,
	head: Item,
	body: Body,
}
-- A look (NpcLooks' Look shape, with its role and intent).
export type Look = {
	name: string,
	role: string,
	gender: string, -- FEMALE or MALE, from its build
	chain: boolean, -- wears the Chain Part garment
	cap: boolean, -- wears the black baseball cap
	longHair: boolean, -- its hair is one of LONG_HAIR
	skin: Skin,
	scales: Scales,
	head: Item,
	body: Body,
	face: Item,
	layered: { Item },
	hair: Item,
	accessories: { Item },
	shoes: Shoes?,
	garments: { string },
	intent: string,
}

-- A look as written below (look() adds its build's head and body, role, gender and accent flags).
export type Spec = {
	name: string,
	skin: Skin,
	scales: Scales,
	face: Item,
	layered: { Item },
	hair: Item,
	accessories: { Item }?,
	shoes: Shoes?,
	garments: { string }?,
	intent: string,
}

-- a skin colour: Color3.fromRGB in Roblox; in the offline luau CLI (no Color3) a frozen Rgb with Color3's R, G and B
-- channels, which the offline tests read
local rgb: (number, number, number) -> Skin = if Color3 ~= nil
	then Color3.fromRGB
	else function(r: number, g: number, b: number): Skin
		return table.freeze({ R = r / 255, G = g / 255, B = b / 255 }) :: Rgb
	end

-- The item kinds the looks use (NpcLooks' slot kinds: its classic head, face, pants and hair, the body parts' and
-- the layered and rigid accessories' kinds).
local KIND = table.freeze({
	CLASSIC_FACE = "ClassicFace",
	CLASSIC_HEAD = "ClassicHead",
	DRESS_SKIRT = "DressSkirt",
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
	MAN_FACE = item(86487700, "Man Face", KIND.CLASSIC_FACE),
	SMILE = item(144075659, "Smile", KIND.CLASSIC_FACE),
	CHILL = item(7074764, "Chill", KIND.CLASSIC_FACE),
	CHECK_IT = item(7074786, "Check It", KIND.CLASSIC_FACE),
	MAX_FACE = item(86485370, "Max Face", KIND.CLASSIC_FACE),
	-- Hair: the very long ones first (LONG_HAIR below).
	BLACK_LONG_STRAIGHT = item(1772372988, "Black Long and Straight Hair", KIND.HAIR), -- straight, well past the shoulders
	BLACK_ACTION_PONYTAIL = item(1708329071, "Black Action Ponytail", KIND.HAIR), -- a long ponytail down the back
	BLACK_MESSY_BUN = item(80922251, "Black Messy Bun", KIND.HAIR),
	BLACK_SYMMETRICAL_BOB = item(80922343, "Black Symmetrical Bob", KIND.HAIR),
	BLACK_BUN = item(77800029, "Black Bun", KIND.HAIR),
	PONY_TAIL_BLACK = item(7193442167, "Pony Tail - Black", KIND.HAIR),
	WAVY_MIDDLE_PART_BLACK = item(9244111257, "Wavy Middle Part - Black", KIND.HAIR),
	STRAIGHT_BANGS_BLACK = item(6993754725, "Straight Bangs - Black", KIND.HAIR),
	SHORT_SLEEK_BLACK = item(9243992729, "Short and Sleek - Black", KIND.HAIR),
	SHORT_CURLS_BLACK = item(7193452166, "Short Curls - Black", KIND.HAIR),
	SHORT_FRINGE_BLACK = item(7193401217, "Short Fringe - Black", KIND.HAIR),
	SIDE_PART_BLACK = item(9244021842, "Side Part - Black", KIND.HAIR),
	CURLY_FADE_BLACK = item(7193405096, "Curly Fade - Black", KIND.HAIR),
	-- The cap (HatAccessory): a plain black baseball cap, worn back to front.
	BLACK_CAP = item(3210191970, "Buddy's Black Cap", KIND.HAT),
	-- Layered clothing: tees and tanks.
	BLACK_TSHIRT = item(9118511264, "Basic T-Shirt - Black", KIND.T_SHIRT),
	BLACK_TANK = item(11625093004, "Tank Top - Gray", KIND.T_SHIRT), -- renders black despite its name
	-- Layered clothing: knitwear.
	BLACK_KNIT_SWEATER = item(9240757332, "Knit Sweater - Black", KIND.SWEATER),
	-- Layered clothing: the jacket.
	BLACK_LEATHER_JACKET = item(7192549218, "Leather Jacket - Black", KIND.JACKET),
	-- Layered clothing: trousers and leggings.
	BLACK_STRAIGHT_LEG = item(7272465495, "Pants-StraightLeg-Black", KIND.PANTS),
	BLACK_SLIM_TROUSERS = item(8721962419, "Motorcycle Pants - Black", KIND.PANTS),
	BLACK_WETSUIT_PANTS = item(9120251003, "Wetsuit Pants -  Black", KIND.PANTS), -- sleek black leggings
	-- Layered clothing: skirts.
	LONG_BLACK_SKIRT = item(9274510026, "Chiffon Skirt - Black", KIND.DRESS_SKIRT),
	BLACK_RUFFLE_SKIRT = item(7192695838, "Skirt-MediumRuffled-Black", KIND.DRESS_SKIRT),
	BLACK_DENIM_MINI = item(9284483200, "Skirt-Jean-Black", KIND.DRESS_SKIRT),
	BLACK_CHECK_MINI = item(7192693221, "Checkered Skirt - Black", KIND.DRESS_SKIRT),
})

-- The very long hair (the user: "Occasionally Very long hair for women").
ClubberLookData.LONG_HAIR = table.freeze({
	[ITEMS.BLACK_LONG_STRAIGHT.id] = true,
	[ITEMS.BLACK_ACTION_PONYTAIL.id] = true,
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
	-- bundle 907, Dress Shoes - Black
	DRESS_BLACK = shoes(
		item(8044843668, "Dress Shoes - Black - Left", KIND.LEFT_SHOE),
		item(8044852814, "Dress Shoes - Black - Right", KIND.RIGHT_SHOE)
	),
})

-- The Part garments a look wears (Garments' kinds), dressed by ClubLooks.build.
local HARNESS = "Harness"
local CHAIN = "Chain"

-- One plain colour for the head, arms and legs of a look (ClubLookData's tones).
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

-- Each presentation's head and body: the classic Woman or Man head (the face decal needs a classic head) and Roblox's
-- Woman or Man body, with its gender.
local FEMALE_BUILD = table.freeze({
	gender = ClubberLookData.FEMALE,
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
	gender = ClubberLookData.MALE,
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

local function wears<T>(list: { T }, x: T): boolean
	return table.find(list, x) ~= nil
end

local function look(build: Build, spec: Spec): Look
	local accessories = spec.accessories or {}
	local garments = spec.garments or {}
	return table.freeze({
		name = spec.name,
		role = ClubberLookData.CLUBBER,
		gender = build.gender,
		skin = spec.skin,
		scales = spec.scales,
		head = build.head,
		body = build.body,
		face = spec.face,
		layered = table.freeze(spec.layered) :: { Item },
		hair = spec.hair,
		accessories = table.freeze(accessories) :: { Item },
		shoes = spec.shoes,
		garments = table.freeze(garments) :: { string },
		chain = wears(garments, CHAIN),
		cap = wears(accessories, ITEMS.BLACK_CAP),
		longHair = ClubberLookData.LONG_HAIR[spec.hair.id] == true,
		intent = spec.intent,
	}) :: Look
end

-- The clubbers: 10 women, then 5 men. None wears classic pants: every look has layered shoes.
ClubberLookData.LOOKS = table.freeze({
	look(FEMALE_BUILD, {
		name = "Rin",
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.95, 0.73, 0.97, 0.8, 0.2),
		face = ITEMS.MISSY_FACE,
		layered = { ITEMS.BLACK_WETSUIT_PANTS, ITEMS.BLACK_TANK, ITEMS.BLACK_LEATHER_JACKET },
		hair = ITEMS.BLACK_LONG_STRAIGHT,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Black leather jacket over a black tank, sleek black leggings, black combat boots; very long straight "
			.. "black hair; light neutral skin",
	}),
	look(FEMALE_BUILD, {
		name = "Jiseul",
		skin = SKIN.PORCELAIN,
		scales = scales(0.93, 0.72, 0.96, 0.85, 0.2),
		face = ITEMS.KATE_FACE_86487722,
		layered = { ITEMS.BLACK_DENIM_MINI, ITEMS.BLACK_TANK },
		hair = ITEMS.BLACK_MESSY_BUN,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		garments = { CHAIN },
		intent = "Fine steel chain with a disc pendant over a black tank, black mini skirt, bare legs, black combat "
			.. "boots; black messy bun; porcelain skin",
	}),
	look(FEMALE_BUILD, {
		name = "Dahye",
		skin = SKIN.TAN,
		scales = scales(0.96, 0.74, 0.97, 0.75, 0.15),
		face = ITEMS.WOMAN_FACE,
		layered = { ITEMS.BLACK_SLIM_TROUSERS, ITEMS.BLACK_TSHIRT },
		hair = ITEMS.BLACK_ACTION_PONYTAIL,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		garments = { CHAIN },
		intent = "Fine steel chain with a disc pendant over a black tee, slim black moto trousers, black combat boots; "
			.. "a long black ponytail down the back; tan skin",
	}),
	look(FEMALE_BUILD, {
		name = "Mio",
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.94, 0.73, 0.96, 0.8, 0.25),
		face = ITEMS.GOOD_INTENTIONED,
		layered = { ITEMS.BLACK_CHECK_MINI, ITEMS.BLACK_KNIT_SWEATER },
		hair = ITEMS.BLACK_SYMMETRICAL_BOB,
		accessories = { ITEMS.BLACK_CAP },
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Black knit over a charcoal check mini, black combat boots, a plain black cap worn back to front; "
			.. "sleek black bob; light beige skin",
	}),
	look(FEMALE_BUILD, {
		name = "Ara",
		skin = SKIN.CARAMEL,
		scales = scales(0.95, 0.75, 0.97, 0.8, 0.2),
		face = ITEMS.SMILING_GIRL,
		layered = { ITEMS.BLACK_WETSUIT_PANTS, ITEMS.BLACK_TSHIRT },
		hair = ITEMS.STRAIGHT_BANGS_BLACK,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		garments = { HARNESS },
		intent = "Matte black strap harness with a steel ring over a black tee, sleek black leggings, black combat "
			.. "boots; black hair with straight bangs; caramel skin",
	}),
	look(FEMALE_BUILD, {
		name = "Chaewon",
		skin = SKIN.IVORY,
		scales = scales(0.96, 0.74, 0.97, 0.75, 0.15),
		face = ITEMS.JOYFUL_SMILE,
		layered = { ITEMS.LONG_BLACK_SKIRT, ITEMS.BLACK_TANK },
		hair = ITEMS.BLACK_LONG_STRAIGHT,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		garments = { CHAIN },
		intent = "Fine steel chain with a disc pendant over a black tank, long black chiffon skirt, black combat boots; "
			.. "very long straight black hair; ivory skin",
	}),
	look(FEMALE_BUILD, {
		name = "Hikari",
		skin = SKIN.WARM_BEIGE,
		scales = scales(0.94, 0.72, 0.96, 0.85, 0.2),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		layered = { ITEMS.BLACK_RUFFLE_SKIRT, ITEMS.BLACK_TSHIRT, ITEMS.BLACK_LEATHER_JACKET },
		hair = ITEMS.BLACK_BUN,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Black leather jacket over a black tee and a black ruffled mini, black combat boots; black bun; warm "
			.. "beige skin",
	}),
	look(FEMALE_BUILD, {
		name = "Suah",
		skin = SKIN.BROWN,
		scales = scales(0.97, 0.75, 0.97, 0.75, 0.2),
		face = ITEMS.MISSY_FACE,
		layered = { ITEMS.BLACK_WETSUIT_PANTS, ITEMS.BLACK_KNIT_SWEATER },
		hair = ITEMS.PONY_TAIL_BLACK,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Black knit over sleek black leggings, black combat boots; black ponytail; brown skin",
	}),
	look(FEMALE_BUILD, {
		name = "Nayeon",
		skin = SKIN.DEEP_BROWN,
		scales = scales(0.95, 0.74, 0.97, 0.8, 0.15),
		face = ITEMS.KATE_FACE_86487722,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.BLACK_TANK },
		hair = ITEMS.SHORT_SLEEK_BLACK,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		garments = { HARNESS },
		intent = "Matte black strap harness with a steel ring over a black tank, black trousers, black combat boots; "
			.. "short sleek black hair; deep brown skin",
	}),
	look(FEMALE_BUILD, {
		name = "Riko",
		skin = SKIN.HONEY,
		scales = scales(0.93, 0.73, 0.96, 0.8, 0.25),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		layered = { ITEMS.BLACK_CHECK_MINI, ITEMS.BLACK_TSHIRT },
		hair = ITEMS.BLACK_MESSY_BUN,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Black tee over a charcoal check mini, bare legs, black combat boots; black messy bun; honey skin",
	}),
	look(MALE_BUILD, {
		name = "Taemin",
		skin = SKIN.TAN,
		scales = scales(1.02, 0.86, 1, 0.4, 0.15),
		face = ITEMS.CHILL,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.BLACK_TSHIRT, ITEMS.BLACK_LEATHER_JACKET },
		hair = ITEMS.SHORT_FRINGE_BLACK,
		accessories = { ITEMS.BLACK_CAP },
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Black leather jacket over a black tee and black trousers, black combat boots, a plain black cap worn "
			.. "back to front; black short fringe; tan skin",
	}),
	look(MALE_BUILD, {
		name = "Hayato",
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(1, 0.85, 1, 0.45, 0.1),
		face = ITEMS.MAN_FACE,
		layered = { ITEMS.BLACK_SLIM_TROUSERS, ITEMS.BLACK_TANK },
		hair = ITEMS.CURLY_FADE_BLACK,
		accessories = { ITEMS.BLACK_CAP },
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		garments = { CHAIN },
		intent = "Fine steel chain with a disc pendant over a black tank, slim black moto trousers, black combat boots, "
			.. "a plain black cap worn back to front; black curly fade; light neutral skin",
	}),
	look(MALE_BUILD, {
		name = "Siwoo",
		skin = SKIN.CARAMEL,
		scales = scales(1.01, 0.87, 1, 0.4, 0.15),
		face = ITEMS.SMILE,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.BLACK_KNIT_SWEATER },
		hair = ITEMS.SIDE_PART_BLACK,
		shoes = SHOES.DRESS_BLACK,
		garments = { CHAIN },
		intent = "Fine steel chain with a disc pendant over a black knit, black trousers, black dress shoes; black side "
			.. "part; caramel skin",
	}),
	look(MALE_BUILD, {
		name = "Kenji",
		skin = SKIN.BROWN,
		scales = scales(1.03, 0.86, 1, 0.4, 0.2),
		face = ITEMS.MAX_FACE,
		layered = { ITEMS.BLACK_SLIM_TROUSERS, ITEMS.BLACK_TSHIRT },
		hair = ITEMS.SHORT_SLEEK_BLACK,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		garments = { HARNESS },
		intent = "Matte black strap harness with a steel ring over a black tee, slim black moto trousers, black combat "
			.. "boots; short sleek black hair; brown skin",
	}),
	look(MALE_BUILD, {
		name = "Gun",
		skin = SKIN.DEEP_BROWN,
		scales = scales(1.02, 0.88, 1, 0.4, 0.15),
		face = ITEMS.CHECK_IT,
		layered = { ITEMS.BLACK_SLIM_TROUSERS, ITEMS.BLACK_TSHIRT, ITEMS.BLACK_LEATHER_JACKET },
		hair = ITEMS.SHORT_CURLS_BLACK,
		accessories = { ITEMS.BLACK_CAP },
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Black leather jacket over a black tee and slim black moto trousers, black combat boots, a plain black "
			.. "cap worn back to front; short black curls; deep brown skin",
	}),
})

return table.freeze(ClubberLookData)
