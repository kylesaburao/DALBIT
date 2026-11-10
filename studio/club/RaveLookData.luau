--!strict
-- The dark techno event's looks as data (brief 58): the crowd of 한마당 and of ECLIPSE's pit (its event extras and a
-- third of its regular dancers, Kit.ClubLife.RaveShare), and the stadium's seven DJs, in ClubLookData's Look shape
-- (NpcLooks' Look: skin, the six body scales and Roblox-made
-- catalogue items, each id beside its catalogue name, and an intent, the look's intended appearance in one line, what a
-- judge checks its captures against). Pure data: no Roblox API but Color3 for the skins (a plain { R, G, B } stand-in
-- off Roblox), so the offline tests load it.
--
--   RaveLookData.DJ, .EVENT     -- the roles (ClubLookData's): a stadium DJ, a crowd dancer
--   RaveLookData.LIGHT_LINES    -- { [kind] = true }: the light line Part garments the looks wear (Garments' kinds
--                               -- LightLineCap, LightLineSeam, LightLineShoulder, LightLineCuff and, for a
--                               -- fitted garment, LightLineShoulderSlim and LightLineCuffSlim), one line each
--   RaveLookData.CROWD_LOOKS    -- { Look }: the 8 crowd looks, role EVENT (5 women, then 3 men), one per
--                               -- archetype of the crowd research but the long coat's (archetype 7), whose place a
--                               -- clean tonal layered look takes; three of them wear one light line each
--   RaveLookData.DJ_LOOKS       -- { Look }: the stadium's seven DJs, role DJ, the headliner first (5 women, then 2
--                               -- men), by the names Kit's hanmadang Djs.Cast gives, in black headphones and two
--                               -- or three light lines each
--
-- The direction (the user, 2026-11-09): darker rave wear for a large techno event in 2100, not the full upscale club;
-- clean, no stereotypes. Mostly black, with charcoal and graphite; the one accent is the user's cool white (brief 58
-- answers 8 and 9): a thin light line (a Part garment, Kit.Palette.LedWhite) on about one crowd look in three, two or
-- three on every DJ, more than anyone in the crowd, and the headliner Dain's white leather jacket over black, so she
-- reads from the floor. Hoodies, cargo and sneakers are
-- allowed here (brief 58 answers 1 and 5); short-sleeve tees are fine, but nothing sleeveless, no mesh, cut-outs,
-- fishnets or harnesses (answer 2). The DJs dress a step above the crowd, and they alone wear headphones (answer 7).
-- Real DJs are references only: no look imitates one or a personal trademark. Each pool keeps two women to each man
-- (the DJs' seven as five and two), and every look of a presentation wears one head (the classic Woman or Man Head),
-- which HouseRules.roster splits a pool by. Every look wears a layered shoe pair and no classic pants (a classic pants
-- texture paints its own shoes). No two looks share face, hair and skin together, here or in any other look data
-- module. Items: any Roblox-made catalogue item, priced, free or off sale, never an upload or a third party's; no logos.
-- What can't be built: the long open coat (crowd archetype 7, DJ archetype 1) and the long tunic over trousers (DJ
-- archetype 5). The catalogue has no Roblox-made long black coat, Business Coat - Gray renders a light hip-length
-- blazer, rigid Part panels below a jacket read as a flat slab behind the legs, and Chiffon Skirt - Black over trousers
-- reads as a long skirt. Dain and Saebom take other looks of their own.
-- Mirror of studio/club/RaveLookData.luau in the project folder.
local ClubLookData = require("./ClubLookData")

export type Look = ClubLookData.Look

local RaveLookData = {}

RaveLookData.DJ = ClubLookData.DJ
RaveLookData.EVENT = ClubLookData.EVENT

local KIND, ITEMS, SHOES, SKIN = ClubLookData.KIND, ClubLookData.ITEMS, ClubLookData.SHOES, ClubLookData.SKIN
local FEMALE, MALE = ClubLookData.BUILDS.FEMALE, ClubLookData.BUILDS.MALE
local item, shoes = ClubLookData.item, ClubLookData.shoes
local scales, look = ClubLookData.scales, ClubLookData.look

-- What the rave looks add to ClubLookData's shared items and shoe pairs: Roblox-made catalogue items by catalogue name,
-- and layered shoe pairs by bundle (left and right assets).
local RAVE = table.freeze({
	-- Hair the stadium's DJs keep.
	PONY_TAIL_BLONDE = item(9244095135, "Pony Tail - Blonde", KIND.HAIR),
	SHORT_SLEEK_RED = item(9243995099, "Short and Sleek - Red", KIND.HAIR), -- renders auburn, swept
	BLACK_ACTION_PONYTAIL = item(1708329071, "Black Action Ponytail", KIND.HAIR),
	CITY_SHORT_BOB = item(2492675286, "City Life Woman - Short Bob", KIND.HAIR),
	SIDESWEPT_DREADS_BLACK = item(9174355709, "Sideswept Dreads - Black", KIND.HAIR),
	SHORT_FRINGE_BLONDE = item(7193397693, "Short Fringe - Blonde", KIND.HAIR),
	-- Hats (HatAccessory): caps and beanies. Black headwear reads over a bun, a ponytail or a bob, not over long loose
	-- black hair, which swallows it.
	BLACK_CAP = item(3210191970, "Buddy's Black Cap", KIND.HAT), -- sits back-on, its brim behind
	OPERATOR_CAP = item(124753872, "Operator Cap", KIND.HAT), -- a flat brim, a dark band; the brim shows from the front
	FLIPPED_BILL_CAP = item(417456713, "Flipped Bill Skater Cap", KIND.HAT), -- worn backwards
	VISOR_BEANIE = item(61886689, "Black Sk8er Beanie with Visor", KIND.HAT), -- a plain black dome, a short brim
	-- Glasses (FaceAccessory): black frames, black lenses.
	MIDNIGHT_SHADES = item(30331986, "Midnight Shades", KIND.FACE), -- aviators
	-- Layered clothing: tees.
	BOXY_BLACK_TEE = item(78370767598792, "Shirt", KIND.T_SHIRT), -- a plain boxy black tee
	-- Layered clothing: jackets.
	ZIP_HOODIE_BLACK = item(7192553841, "Zip Hoodie - Black", KIND.JACKET),
	-- Layered clothing: trousers.
	WIDE_CHARCOAL_PANTS = item(7651514039, "Matt - Pants", KIND.PANTS), -- a loose straight leg, charcoal black
	-- Layered shoe pairs. Bundle 928, High Tops - Black (the right asset is named without "Right")
	HIGH_TOPS_BLACK = shoes(
		item(9614791602, "High Tops - Black - Left", KIND.LEFT_SHOE),
		item(9614793581, "High Tops - Black", KIND.RIGHT_SHOE)
	),
	-- bundle 916, Work Boots - Black: lace-up work boots
	WORK_BOOTS_BLACK = shoes(
		item(9542395442, "Work Boots - Black - Left", KIND.LEFT_SHOE),
		item(9542450828, "Work Boots - Black - Right", KIND.RIGHT_SHOE)
	),
	-- bundle 927, Military Boots - Gray: combat boots that render mid grey with a furry-looking texture
	MILITARY_BOOTS_GRAY = shoes(
		item(9614770900, "Military Boots - Gray - Left", KIND.LEFT_SHOE),
		item(9614772565, "Military Boots - Gray - Right", KIND.RIGHT_SHOE)
	),
})

local DJ, EVENT = RaveLookData.DJ, RaveLookData.EVENT

-- The light lines (Garments' kinds, dressed by ClubLooks.build): one thin cool-white line each, at its placement in
-- Kit.Npc.Garments.LightLineFit: along the front edge of a forward cap's brim, down the left front of a jacket, along
-- the top of the right shoulder, round the left cuff; the slim shoulder and cuff for a fitted garment (a fitted
-- jacket, a knit, a hoodie), the others for a boxy jacket and a loose sleeve.
local LINE = table.freeze({
	CAP = "LightLineCap",
	SEAM = "LightLineSeam",
	SHOULDER = "LightLineShoulder",
	CUFF = "LightLineCuff",
	SHOULDER_SLIM = "LightLineShoulderSlim",
	CUFF_SLIM = "LightLineCuffSlim",
})
local lightLines = {}
for _, kind in LINE do
	lightLines[kind] = true
end
RaveLookData.LIGHT_LINES = table.freeze(lightLines)

-- The crowd's women: the uniform, the shell, the oversized long sleeve, the oversized tee and the charcoal knit.
local CROWD_WOMEN = {
	look(FEMALE, {
		name = "Yunji",
		role = EVENT,
		skin = SKIN.HONEY,
		scales = scales(0.95, 0.74, 0.97, 0.8, 0.2),
		face = ITEMS.SMILING_GIRL,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.BLACK_TSHIRT },
		hair = ITEMS.BLACK_SYMMETRICAL_BOB,
		accessories = { RAVE.BLACK_CAP },
		shoes = RAVE.HIGH_TOPS_BLACK,
		intent = "The uniform: a plain black tee and straight black trousers, black high tops, a black cap worn "
			.. "back-on; black bob; honey skin",
	}),
	look(FEMALE, {
		name = "Seolah",
		role = EVENT,
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.94, 0.73, 0.96, 0.85, 0.2),
		face = ITEMS.KATE_FACE_86487722,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, RAVE.BOXY_BLACK_TEE, ITEMS.BLACK_HOODED_JACKET },
		hair = ITEMS.BLACK_BUN,
		accessories = { RAVE.VISOR_BEANIE },
		shoes = RAVE.HIGH_TOPS_BLACK,
		garments = { LINE.SEAM },
		intent = "A black hooded zip jacket with pale drawstrings, hood down, a thin cool-white light line down its left "
			.. "front, over a boxy black tee and straight black trousers, black high tops, a black beanie with a short "
			.. "brim; black hair in a bun; light beige skin",
	}),
	look(FEMALE, {
		name = "Haewon",
		role = EVENT,
		skin = SKIN.PORCELAIN,
		scales = scales(0.96, 0.75, 0.97, 0.75, 0.15),
		face = ITEMS.JOYFUL_SMILE,
		layered = { RAVE.WIDE_CHARCOAL_PANTS, ITEMS.BLACK_KNIT_SWEATER },
		hair = ITEMS.PONY_TAIL_BLACK,
		accessories = { RAVE.OPERATOR_CAP },
		shoes = RAVE.HIGH_TOPS_BLACK,
		garments = { LINE.CAP },
		intent = "Oversized Seoul: a loose black cable-knit long sleeve over long wide charcoal trousers, black high "
			.. "tops, a black cap with its flat brim forward, a thin cool-white light line along the brim's front edge; "
			.. "black ponytail; porcelain skin",
	}),
	look(FEMALE, {
		name = "Dasol",
		role = EVENT,
		skin = SKIN.DEEP_BROWN,
		scales = scales(0.95, 0.75, 0.97, 0.8, 0.15),
		face = ITEMS.GOOD_INTENTIONED,
		layered = { RAVE.WIDE_CHARCOAL_PANTS, RAVE.BOXY_BLACK_TEE },
		hair = ITEMS.WAVY_MIDDLE_PART_BLACK,
		shoes = RAVE.HIGH_TOPS_BLACK,
		intent = "The oversized tee: a boxy black short-sleeve tee and no jacket over wide charcoal trousers, black high "
			.. "tops under the hem, no hat; wavy black middle part; deep brown skin",
	}),
	look(FEMALE, {
		name = "Areum",
		role = EVENT,
		skin = SKIN.TAN,
		scales = scales(0.93, 0.72, 0.96, 0.85, 0.25),
		face = ITEMS.MISSY_FACE,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.GRAY_KNIT_SWEATER },
		hair = ITEMS.BLACK_MESSY_BUN,
		accessories = { RAVE.FLIPPED_BILL_CAP },
		shoes = RAVE.HIGH_TOPS_BLACK,
		intent = "A charcoal ribbed crew knit over straight black trousers, black high tops, a black cap worn "
			.. "backwards; black messy bun; tan skin",
	}),
}

-- The crowd's men: the utility layers, the leather jacket and the tonal layers.
local CROWD_MEN = {
	look(MALE, {
		name = "Taewoo",
		role = EVENT,
		skin = SKIN.TAN,
		scales = scales(1.02, 0.86, 1, 0.4, 0.15),
		face = ITEMS.MAN_FACE,
		layered = { ITEMS.BLACK_SLIM_TROUSERS, ITEMS.BLACK_KNIT_SWEATER, RAVE.BOXY_BLACK_TEE },
		hair = ITEMS.SHORT_FRINGE_BLACK,
		accessories = { RAVE.OPERATOR_CAP },
		shoes = RAVE.WORK_BOOTS_BLACK,
		intent = "Utility: a boxy black tee over a black long-sleeve knit, slim black panelled moto trousers, black "
			.. "lace-up work boots, a black cap with its flat brim forward; short black fringe; tan skin",
	}),
	look(MALE, {
		name = "Minkyu",
		role = EVENT,
		skin = SKIN.HONEY,
		scales = scales(1.01, 0.85, 1, 0.45, 0.1),
		face = ITEMS.CHILL,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.BLACK_TSHIRT, ITEMS.BLACK_LEATHER_JACKET },
		hair = ITEMS.SIDE_PART_BLACK,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		garments = { LINE.CUFF },
		intent = "A black leather moto jacket with a diagonal zip, a thin cool-white light ring round its left cuff, over "
			.. "a black tee and straight black trousers, black combat boots; black side part; honey skin",
	}),
	look(MALE, {
		name = "Jinwoo",
		role = EVENT,
		skin = SKIN.BROWN,
		scales = scales(1.03, 0.87, 1, 0.4, 0.15),
		face = ITEMS.SMILE,
		layered = { RAVE.WIDE_CHARCOAL_PANTS, ITEMS.GRAY_KNIT_SWEATER, RAVE.BOXY_BLACK_TEE },
		hair = ITEMS.CURLY_FADE_BLACK,
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		intent = "Tonal layers: a boxy black tee over a charcoal long-sleeve knit, its charcoal cuffs showing, long wide "
			.. "charcoal trousers, black combat boots, no hat; black curly fade; brown skin",
	}),
}

-- The crowd: the women, then the men.
local crowd: { Look } = table.clone(CROWD_WOMEN)
table.move(CROWD_MEN, 1, #CROWD_MEN, #crowd + 1, crowd)
RaveLookData.CROWD_LOOKS = table.freeze(crowd)

-- The DJs: the headliner, then the six hype DJs, in the order Kit's hanmadang Djs.Cast names them, every one in black
-- headphones.
RaveLookData.DJ_LOOKS = table.freeze({
	look(FEMALE, {
		name = "Dain",
		role = DJ,
		skin = SKIN.LIGHT_WARM,
		scales = scales(0.97, 0.74, 0.97, 0.8, 0.2),
		face = ITEMS.MISSY_FACE,
		layered = { ITEMS.BLACK_WETSUIT_PANTS, ITEMS.BLACK_KNIT_SWEATER, ITEMS.WHITE_COLLARED_LEATHER_JACKET },
		hair = ITEMS.SHORT_SLEEK_BLACK,
		accessories = { ITEMS.BLACK_HEADPHONES, RAVE.MIDNIGHT_SHADES },
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		garments = { LINE.SHOULDER_SLIM, LINE.CUFF_SLIM },
		intent = "The headliner: a white collared leather jacket, the one white piece on the stage, over a black knit, "
			.. "straight black trousers, black combat boots, black aviator shades, black headphones; thin cool-white "
			.. "light lines along the right shoulder and round the left cuff; sleek short black hair; light warm skin",
	}),
	look(FEMALE, {
		name = "Yeseo",
		role = DJ,
		skin = SKIN.TAN,
		scales = scales(0.95, 0.75, 0.97, 0.75, 0.2),
		face = ITEMS.SMILING_GIRL,
		layered = { RAVE.WIDE_CHARCOAL_PANTS, ITEMS.BLACK_TSHIRT, ITEMS.BLACK_LEATHER_JACKET },
		hair = RAVE.PONY_TAIL_BLONDE,
		accessories = { ITEMS.BLACK_HEADPHONES, RAVE.OPERATOR_CAP },
		shoes = RAVE.HIGH_TOPS_BLACK,
		garments = { LINE.CAP, LINE.SEAM, LINE.CUFF },
		intent = "A hype DJ: a black leather moto jacket with a diagonal zip over a black tee and wide charcoal "
			.. "trousers, black high tops under the hem, a black cap (its flat brim shows from the side) under black "
			.. "headphones; thin cool-white light lines along the brim's front edge, down the jacket's left front and "
			.. "round the left cuff; blonde ponytail; tan skin",
	}),
	look(FEMALE, {
		name = "Lumi",
		role = DJ,
		skin = SKIN.PORCELAIN,
		scales = scales(0.93, 0.72, 0.96, 0.85, 0.2),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		layered = { RAVE.WIDE_CHARCOAL_PANTS, RAVE.BOXY_BLACK_TEE, RAVE.ZIP_HOODIE_BLACK },
		hair = RAVE.SHORT_SLEEK_RED,
		accessories = { ITEMS.BLACK_HEADPHONES, RAVE.BLACK_CAP, RAVE.MIDNIGHT_SHADES },
		shoes = RAVE.HIGH_TOPS_BLACK,
		garments = { LINE.SEAM, LINE.SHOULDER_SLIM, LINE.CUFF_SLIM },
		intent = "A hype DJ: a black zip hoodie with pale drawstrings, hood down, over a boxy black tee and wide "
			.. "charcoal trousers, black high tops under the hem, a black cap worn back-on, black aviator shades, black "
			.. "headphones; thin cool-white light lines down the hoodie's left front, along the right shoulder and "
			.. "round the left cuff; short swept auburn hair; porcelain skin",
	}),
	look(FEMALE, {
		name = "Ahyoung",
		role = DJ,
		skin = SKIN.BROWN,
		scales = scales(0.96, 0.75, 0.97, 0.75, 0.15),
		face = ITEMS.JOYFUL_SMILE,
		layered = { ITEMS.BLACK_WETSUIT_PANTS, ITEMS.FANCY_BUTTON_DOWN_GRAY, ITEMS.BLACK_HOODED_JACKET },
		hair = RAVE.BLACK_ACTION_PONYTAIL,
		accessories = { ITEMS.BLACK_HEADPHONES },
		shoes = RAVE.MILITARY_BOOTS_GRAY,
		garments = { LINE.SEAM, LINE.SHOULDER_SLIM, LINE.CUFF },
		intent = "A hype DJ: an open black hooded jacket with pale drawstrings over a charcoal collared shirt, "
			.. "straight black trousers, dark combat boots, black headphones over her hair; thin cool-white light "
			.. "lines down the jacket's left front, along the right shoulder and round the left cuff; long black "
			.. "ponytail; brown skin",
	}),
	look(FEMALE, {
		name = "Saebom",
		role = DJ,
		skin = SKIN.IVORY,
		scales = scales(0.94, 0.73, 0.96, 0.8, 0.25),
		face = ITEMS.KATE_FACE_86487722,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.BLACK_KNIT_SWEATER },
		hair = RAVE.CITY_SHORT_BOB,
		accessories = { ITEMS.BLACK_HEADPHONES },
		shoes = SHOES.DRESS_BLACK,
		garments = { LINE.SHOULDER_SLIM, LINE.CUFF_SLIM },
		intent = "A hype DJ: a clean all-black look, a black cable-knit long sleeve over straight black trousers, black "
			.. "dress shoes, black headphones; thin cool-white light lines along the right shoulder and round the left "
			.. "cuff; short cream-blonde bob; ivory skin",
	}),
	look(MALE, {
		name = "Junho",
		role = DJ,
		skin = SKIN.CARAMEL,
		scales = scales(1.02, 0.86, 1, 0.4, 0.15),
		face = ITEMS.CHECK_IT,
		layered = { ITEMS.BLACK_SLIM_TROUSERS, ITEMS.FANCY_BUTTON_DOWN_GRAY, RAVE.ZIP_HOODIE_BLACK },
		hair = RAVE.SIDESWEPT_DREADS_BLACK,
		accessories = { ITEMS.BLACK_HEADPHONES },
		shoes = SHOES.MILITARY_BOOTS_BLACK,
		garments = { LINE.SHOULDER, LINE.CUFF },
		intent = "A hype DJ: a black zip hoodie with pale drawstrings, hood down, over a charcoal collared shirt and "
			.. "slim black trousers, black combat boots, black headphones; thin cool-white light lines along the right "
			.. "shoulder and round the left cuff; black sideswept dreads; caramel skin",
	}),
	look(MALE, {
		name = "Kai",
		role = DJ,
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(1.01, 0.85, 1, 0.45, 0.1),
		face = ITEMS.MAX_FACE,
		layered = { ITEMS.BLACK_SLIM_TROUSERS, ITEMS.BLACK_KNIT_SWEATER, ITEMS.BLACK_LEATHER_JACKET },
		hair = RAVE.SHORT_FRINGE_BLONDE,
		accessories = { ITEMS.BLACK_HEADPHONES },
		shoes = SHOES.DRESS_BLACK,
		garments = { LINE.SEAM, LINE.SHOULDER },
		intent = "A hype DJ: a full black leather jacket, its cut reading padded, over a black knit and slim black "
			.. "trousers, black dress shoes, black headphones; thin cool-white light lines down the jacket's left front "
			.. "and along the right shoulder; blonde short fringe; light neutral skin",
	}),
})

return table.freeze(RaveLookData)
