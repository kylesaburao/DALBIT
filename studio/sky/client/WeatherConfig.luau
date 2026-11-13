--!strict
-- The weather's own values (brief 34; docs/detail-notes/b5-features-design.md items 7-11 and 13): the thunderstorm,
-- the misty dawn and the rain at the street. Pure Luau, no Roblox API, so the server, the clients and the offline tests
-- (studio/sky/tests/storm.luau) read one table. Colours are { r, g, b } (0-255); the clients make the Color3s.
--   WeatherConfig.Attributes  -- SkySync's attributes the weather adds beside Kit.Atmosphere.Attributes, each with
--                             -- what it holds (the server's `put` accepts these too)
--   WeatherConfig.Storm       -- the storm: its cue, how often, the heavier rain, the flash plan and the bolts
--   WeatherConfig.Flash       -- the sky's flash: its envelope and what a full flash changes
--   WeatherConfig.Mist        -- the misty dawn: its window, by the sky's keys, and what full fog changes
--   WeatherConfig.Indoor      -- the haze's factors under a roof
--   WeatherConfig.Street      -- the rain at the street: where the street begins, its drops and splashes, the
--                             -- fade at the Seoul roof's dry zone, and the emitter plan's rings (RainPlan)
--   WeatherConfig.Mask        -- the sky mask (SkyMaskGrid, SkyMaskLive): its grid's cell, tile and height step, and
--                             -- how long a client looks for it
-- ModuleScript at ReplicatedStorage.DalbitSky.WeatherConfig. Mirror of studio/sky/client/WeatherConfig.luau in the
-- project folder.
local WeatherConfig = {}

WeatherConfig.Attributes = table.freeze({
	Storm = "true while the shower in force is a storm (heavier rain, lightning); held while a storm fades out",
	FlashStrength = "the latest lightning flash's strength, 0..1; written before FlashAt, in the same frame",
	FlashAt = "the server time of the latest lightning flash; clients flash the sky and show its bolt when it changes",
	MistNight = "the night count (NightCount) of the last night it rained in; that night's dawn rises misty",
})

WeatherConfig.Storm = table.freeze({
	cue = "Storm", -- the rain cue (beside Kit.Atmosphere.Rain.Cues) and the RAIN row's STORM chip: a storm from now
	chance = 1 / 3, -- the share of the automatic showers that are storms (the user: one rain night in three)
	rainScale = 1.8, -- the rain's particle rates while a storm falls
	cover = 0.95, -- Terrain.Clouds' Cover at full storm (the shower's is Kit.Atmosphere.Rain.Overcast.Cover)
	slot = 9, -- seconds: the flash plan's slots, each with at most one flash
	slotChance = 0.8, -- the chance a slot has a flash (about one flash every 11 s)
	strength = table.freeze({ min = 0.45, max = 1 }), -- a flash's strength before the rain's level scales it
	minLevel = 0.2, -- no flash while the rain's level is below this (the storm's first and last moments)
	lookahead = 2, -- seconds of flashes the server schedules ahead at each of its rain ticks
	Bolt = table.freeze({
		ring = table.freeze({ min = 300, max = 1300 }), -- studs from the plate's centre, in the cloud deck
		segments = 8, -- the main stroke's pieces, from the deck's top to its base
		jitter = 22, -- studs: each joint's sideways step at most
		branchFrom = 3, -- the joint the branch leaves from
		branchSegments = 3, -- the branch's pieces
		branchLength = 30, -- studs each
		width = 2.5, -- studs
		color = table.freeze({ 225, 232, 255 }), -- a cold white
		hold = 0.5, -- seconds a bolt shows
		flicker = 0.08, -- seconds dark between its two strokes (none with REDUCE MOTION on: it holds)
	}),
})

WeatherConfig.Flash = table.freeze({
	rise = 0.04, -- seconds to the flash's peak
	decay = 0.18, -- seconds for it to fall to about a third
	second = 0.14, -- seconds after the first: the restrike
	secondShare = 0.6, -- the restrike's strength, a share of the first's
	duration = 0.8, -- seconds after which a flash is over
	calmScale = 0.2, -- a flash's strength with REDUCE MOTION on (much softer; the bolts still show)
	exposure = 1.4, -- ExposureCompensation added at a full flash
	Shift = table.freeze({ Lighting = table.freeze({ Brightness = 2.5 }) }), -- added at a full flash
	Toward = table.freeze({ Lighting = table.freeze({ OutdoorAmbient = table.freeze({ 200, 210, 255 }) }) }),
})

local MIST_STRENGTH = 1 / 3 -- the share of Full the fog takes (a light mist, the user)
local MIST_FULL: { [string]: number } = table.freeze({ Density = 0.3, Haze = 3, Offset = 0.25 }) -- what a full-strength fog adds
local mistShift: { [string]: number } = {}
for prop, full in MIST_FULL do
	mistShift[prop] = full * MIST_STRENGTH
end

WeatherConfig.Mist = table.freeze({
	riseFrom = "Dawn", -- the key the fog starts rising at (the night's showers are dry by then)
	fullAt = "Sunrise", -- the key it is full at; the segment from it is the morning
	hold = 0.15, -- the share of the morning it stays full
	clearBy = 0.5, -- the share of the morning by which it has cleared (mid-morning)
	strength = MIST_STRENGTH,
	Full = MIST_FULL,
	Shift = table.freeze({ Atmosphere = table.freeze(mistShift) }),
	Toward = table.freeze({
		Atmosphere = table.freeze({ Color = table.freeze({ 214, 216, 222 }), Decay = table.freeze({ 190, 194, 204 }) }),
	}),
})

WeatherConfig.Indoor = table.freeze({
	-- the atmosphere's factors with a roof overhead (the sky mask): no haze, the distance fade nearly gone, as a
	-- bowl interior's
	Scale = table.freeze({ Atmosphere = table.freeze({ Density = 0.1, Haze = 0 }) }),
})

local STREAK_RATE = 0.02 -- drops a second per square stud at full rain (the facade streaks' density)

WeatherConfig.Street = table.freeze({
	band = 60, -- studs below the cloud deck's base over which the street's rain look fades in
	width = 140, -- studs: the square of drops round the camera
	above = 70, -- studs above the camera the drops start
	rate = STREAK_RATE,
	speed = 90, -- studs/s
	splashWidth = 60, -- studs: the square of splashes round the camera
	splashRate = 0.04, -- splashes a second per square stud at full rain
	splashLife = table.freeze({ min = 0.2, max = 0.35 }), -- seconds
	splashSize = table.freeze({ min = 0.3, max = 0.7 }), -- studs, grown to by the end of its life
	splashSpeed = 2, -- studs/s up
	splashLift = 0.1, -- studs above the ground the splashes start
	dryFade = 8, -- studs past the edge of the Seoul roof's dry zone (DryZone) over which the rain fades back in
	sharedWait = 10, -- seconds StreetRain waits for ReplicatedStorage.DalbitShared before it rains everywhere
	-- the rain's emitter plan (RainPlan), which also reads above, speed, splashRate, splashLift and splashLife
	near = table.freeze({ -- the near ring: dense streaks and splashes
		cell = 4, -- studs: its cells' side
		radius = 48, -- studs from the camera's far cell it reaches at least
		rate = STREAK_RATE,
	}),
	far = table.freeze({ -- the far ring: sparse streaks only, so rain shows past a hall's glass
		cell = 24, -- studs: its cells' side, a whole multiple of near.cell
		radius = 160, -- studs from the camera's far cell it reaches at least
		rate = 0.004, -- streaks a second per square stud at full rain
	}),
	below = 60, -- studs below the camera the rain ends where no surface stops it sooner (no splash there)
	minDrop = 4, -- studs: the least fall a box is made for
	step = 2, -- studs of drift: the finest path step the plan checks; finer finds more rain near walls for more lookups
	topBand = 8, -- studs: a box's top is rounded down to a world multiple of this, so near-equal tops merge
	maxBoxes = 320, -- streaks and splashes together at most; past it the farthest go: far streaks, splashes, near streaks
	replan = 8, -- studs the camera moves in any axis before the plan is made again
})

WeatherConfig.Mask = table.freeze({
	Cell = 2, -- studs: a grid cell's side, the finest the mask resolves (the plan's recommendation, to be measured)
	Tile = 64, -- cells along a tile's side; a tile is the unit the build encodes, diffs and the clients decode
	Quantum = 0.25, -- studs per height code step: a stored height is at most this far above the real surface
	ReadyWait = 5, -- seconds SkyMaskLive's single look waits for ReplicatedStorage.DalbitSkyMask after the game loads
})

return table.freeze(WeatherConfig)
