--!strict
-- The street life's values (brief 34; docs/detail-notes/b5-features-design.md items 12, 14 to 16): the umbrellas and
-- the hurrying walkers in rain, the busker by the moon pool and the market vendor. Pure data, frozen: the Streets
-- script, its street-life modules and the offline tests (studio/streets/tests/streetlife.luau) read one table. Places
-- and sizes the plan owns (the stall, the counter, the moon ring, the levels) are DistrictPlan's and are read from it,
-- not copied here; colours are Kit.Palette's, picked in StreetProps.
--
--   StreetLifeConfig.Anim    -- the four uploads' animation ids (the user's uploads); a slot set to 0 is treated as not
--                            -- uploaded: the props still show and the body walks or stands on its own animations
--   StreetLifeConfig.Rain    -- who opens an umbrella, from what rain level, how much faster the rest walk; the umbrella
--   StreetLifeConfig.Busker  -- where the busker stands, who stops to watch and for how long; the guitar
--   StreetLifeConfig.Vendor  -- the vendor's stall and stand, how often it flips, the flip's timing, the food, the
--                            -- sizzle, the lines it calls out; the spatula
-- Sizes are world studs on a body at Kit.Npc.NpcScale (the props are made after the body is scaled).
-- ModuleScript at ServerScriptService.DalbitStreets.StreetLifeConfig. Mirror of studio/streets/StreetLifeConfig.luau in
-- the project folder.
local StreetLifeConfig = {}

-- the uploads (plain names, docs/ops/rules.md "Asset names"); b1 generates them under studio/anim/out/features34
StreetLifeConfig.Anim = table.freeze({
	UmbrellaWalk = 98268915629432, -- a walking loop (2 s): the right fist holds the pole upright in front, over the default walk
	HandOverHeadWalk = 131001265014413, -- a walking loop (0.8 s): the left hand over the head, over the default walk
	GuitarStrum = 85258093236611, -- a standing loop (2 s), the whole body: four strums
	GriddleFlip = 123058126239449, -- once (1.6 s), the upper body: the wind-up, the flick (FlipAt to FlipAt + FlipUp + FlipDown), a hold
})

StreetLifeConfig.Rain = table.freeze({
	Share = 2 / 3, -- the walkers that carry an umbrella, an even spread by index (the rest hurry)
	WetFrom = 0.25, -- the rain level (RainLevel, 0 to 1) from which the umbrellas open and the rest hurry
	Hurry = 1.3, -- the walking speed of a walker with no umbrella in rain, times the plan's pace
	-- the umbrella: a pole from the fist, three stepped canopy rings (widest at the rim) and a tip; the pole stands
	-- along the hand's -Y while UmbrellaWalk plays (b1: the fist turned so -Y points up), along +Y without it (the arm
	-- hanging, the pole up beside the shoulder)
	PoleLength = 3.6,
	PoleWidth = 0.08,
	Canopy = table.freeze({ 3.8, 2.8, 1.5 }), -- the rings' diameters, rim first
	CanopyRise = 0.22, -- each ring this much over the last
	CanopyThick = 0.12,
	Tip = 0.35, -- the tip's length over the top ring
	Grip = 0.4, -- the handle's length below the fist
})

StreetLifeConfig.Busker = table.freeze({
	-- plan x, y on the moon pool's north stone strip (DistrictPlan GROUND slabs { -31, -56, 40, -40, "Stone" }), midway
	-- between the plan's street trees at x 11 and 23 on y -48 (FURNITURE.tree, 4-stud grates), inside the moon ring's
	-- x span (PLACES.D.ring) seen from the south benches; it faces the ring's centre (south)
	At = table.freeze({ 17, -47 }),
	-- a passing walker within WatchReach of the playing busker, at the end of one of its walk's pieces, stops to watch
	-- one time in WatchShare, for a time between Watch[1] and Watch[2] seconds; the plan's nearest walks are the plaza
	-- axis (x 68), about 58 studs off
	WatchReach = 64,
	WatchShare = 0.35,
	Watch = table.freeze({ 3, 7 }),
	-- the guitar, on the UpperTorso: its body's centre at the right hip in front (Hip: right, down, forward of the
	-- torso's centre), its neck rising to the left at NeckTilt degrees from level
	Hip = table.freeze({ 0.45, -1.15, -0.75 }),
	NeckTilt = 28,
	Bout = table.freeze({ 1.5, 1.15 }), -- the lower and upper bouts' diameters
	BoutGap = 0.75, -- the upper bout's centre this far along the neck from the lower's
	BodyThick = 0.4,
	Hole = 0.42, -- the sound hole's diameter
	NeckLength = 2.1,
	NeckWidth = 0.2,
	HeadLength = 0.5,
	Strings = 6,
	StringWidth = 0.02,
})

StreetLifeConfig.Vendor = table.freeze({
	-- the stall: PLACES.market.stalls' index (stall_names' HOTTEOK, a griddle stall in the pit, facing north)
	Stall = 4,
	-- the stand behind the counter (b1's GriddleFlip): the right hand HandSide rig studs (times Kit.Npc.NpcScale) to the
	-- right of the root over the griddle's centre, the root StandBack studs behind the counter's back face (b1's
	-- COUNTER_STAND_GAP plus the torso's front)
	HandSide = 0.8,
	StandBack = 0.9,
	-- a flip about every Gap seconds (plus or minus Jitter) while a player is within Near studs
	Gap = 30,
	Jitter = 4,
	Near = 40,
	-- the food piece's flip: it leaves the griddle FlipAt seconds into GriddleFlip, rises FlipRise in FlipUp seconds
	-- turning half over, and lands turned over in FlipDown (b1: the flick at about 0.4 to 0.7 s)
	FlipAt = 0.4,
	FlipUp = 0.15,
	FlipDown = 0.15,
	FlipRise = 0.7,
	-- the food on the griddle: FoodCount discs FoodPitch apart along the counter, the middle one under the spatula
	FoodCount = 3,
	FoodPitch = 0.62,
	FoodWidth = 0.55,
	FoodThick = 0.12,
	-- the sizzle: a library sound's id, 0 while none is chosen (no sound, one warning)
	SizzleId = 9114542880, -- "Fry Or Sizzle 2": the per-flip hit, distinct from b3's stall loop ("Fry Or Sizzle 1")
	SizzleVolume = 0.5,
	SizzleReach = 30,
	-- the spatula, from the fist along the hand's -Y: a handle, then a flat blade
	HandleLength = 0.7,
	HandleWidth = 0.12,
	BladeLength = 0.5,
	BladeWidth = 0.45,
	BladeThick = 0.04,
	-- the lines it calls out, in turn (upper case, design note item 16)
	Lines = table.freeze({
		"HOTTEOK, FRESH OFF THE GRILL",
		"TTEOKBOKKI, NICE AND SPICY",
		"ODENG, WARM BROTH",
	}),
})

return table.freeze(StreetLifeConfig)
