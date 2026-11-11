--!strict
-- The drone light show's values (brief 34, docs/detail-notes/b5-features-design.md section 1): pure Luau, no requires
-- but SkyNames, so the server (ServerScriptService.DalbitSky.SkyDrones), the client (ReplicatedStorage.DalbitSky.Drones),
-- the sky panel and the offline tests (studio/sky/tests/drones.luau) read one table. The pure rules that turn these
-- into points, a timeline and a schedule are ReplicatedStorage.DalbitSky.DroneShow; each drone's flight and drift are
-- ReplicatedStorage.DalbitSky.DroneFlight.
--   DroneConfig.Count          -- drones in each swarm
--   DroneConfig.Size           -- studs: each drone's neon sphere, across
--   DroneConfig.Glow           -- each drone's glow: a camera-facing BillboardGui on its sphere holding one image of
--                              -- texture (the engine's soft round puff), size times Size across, alpha its opacity
--                              -- when fully lit, brightness its emission (BillboardGui.Brightness)
--   DroneConfig.Hold           -- seconds each shape holds (the moon, the wordmark, the grill table, the heart)
--   DroneConfig.StarHold       -- seconds the scattered stars hold, after rising and before sinking
--   DroneConfig.Move           -- seconds between two shapes, and the rise and the sink: from the first drone's
--                              -- take-off to the last one's arrival
--   DroneConfig.Rise           -- studs below the show's box the drones rise from and sink back to
--   DroneConfig.Scale          -- the show's size: Width and Height are Scale times the shapes' base box
--   DroneConfig.Width          -- studs: the widest a shape stands, across the swarm's centre
--   DroneConfig.Height         -- studs: the show's box, top to bottom, about each swarm's centre z; the shapes'
--                              -- own sizes below are in half-heights (Height / 2)
--   DroneConfig.Depth          -- studs: the stars' scatter toward and away from the viewers, either side
--   DroneConfig.Flight         -- how each drone flies a move (ReplicatedStorage.DalbitSky.DroneFlight): seed (its
--                              -- draws' seed), spread (the share of a move the take-offs spread over), settle (the
--                              -- share of a drone's own flight its braking takes), overshoot (how far past its place
--                              -- it brakes, a share of its travel), bow (the most its curve bends aside, a share of
--                              -- its travel)
--   DroneConfig.Wind           -- the drift on top: wobble (studs, each drone's own bob and sway on each axis) over
--                              -- periods wobbleFast to wobbleSlow seconds; breeze (studs, the shared sway across)
--                              -- over breezeFast and breezeSlow seconds, lift its up-and-down share; a gust (studs
--                              -- at its peak, lift up) every `every` seconds, up to jitter later, crossing Width in
--                              -- cross seconds as a wave seconds long at each drone; twinkle (the glow's rise at a
--                              -- gust's peak) flickering at twinkleRate a second
--   DroneConfig.Seed           -- the stars' scatter's seed: every client draws the same stars
--   DroneConfig.LitSteps       -- the fade in and out moves in this many steps (each a write per drone)
--   DroneConfig.Sequence       -- the shapes in their order (SkyNames.Shape)
--   DroneConfig.Swarms.<name>  -- each swarm in plan coordinates: its centre x, y and z, and toward, the plan y
--                              -- direction (1 north, -1 south) its viewers stand in
--   DroneConfig.Moon           -- the full moon: a disc of radius r (in half-heights of the box), warm
--   DroneConfig.CurveSteps     -- segments a curve is drawn in before it is sampled
--   DroneConfig.Grill          -- the grill table: its top, legs and ember dome (warm), and three rising wisps
--   DroneConfig.Heart          -- the heart: its outline and an inner outline at inner of its size
--   DroneConfig.Wordmark       -- 달빛 MOONLIGHT on one line as stroked glyphs: each glyph's advance and strokes in
--                              -- a cell one unit tall (u right, v up) and its style, gap after each glyph (in its
--                              -- own cell's units); the line fit to Width and centred. A style's scale is its
--                              -- glyphs' height in Latin cap heights (the Hangul taller, centred on the Latin's
--                              -- middle) and its weight its drones per stud against the Latin's (the Hangul denser)
--   DroneConfig.On             -- the staff request's value (SkyNames.Request.Drones): start a show now
--   DroneConfig.Off            -- the staff request's other value: end the live show now
--   DroneConfig.Commands       -- the staff chat commands whose alias the sky keeps here, by SkyNames.Command key
--   DroneConfig.Attributes     -- what each attribute the show adds to SkySync (and its Drones Configuration) holds
-- ModuleScript at ReplicatedStorage.DalbitSky.DroneConfig. Mirror of studio/sky/client/DroneConfig.luau in the
-- project folder.
local N = require("./SkyNames")
local S = N.Shape

export type Stroke = { { number } } -- a polyline's points, each { u, v }
export type Style = { scale: number, weight: number }
export type Glyph = { advance: number, strokes: { Stroke }, style: Style }
export type Swarm = { x: number, y: number, z: number, toward: number }

local DroneConfig = {}

DroneConfig.Count = 600 -- 600 neon spheres a swarm (the user), about 1,200 in all
DroneConfig.Size = 8
-- the glow's texture is the engine's own soft puff (an rbxasset, not an upload): the show's own value, apart from the
-- haze's and the steam's, so their looks can change without changing the drones'
DroneConfig.Glow = table.freeze({
	texture = "rbxasset://textures/particles/smoke_main.dds",
	size = 3,
	alpha = 0.5,
	brightness = 1.5,
})
DroneConfig.Hold = 12 -- about 12 s per shape (the user)
DroneConfig.StarHold = 6
DroneConfig.Move = 6 -- 6 s between shapes, with a small overshoot and settle (the user)
-- the rise keeps its height at every Scale: the south swarm's sink stays above the south air-taxi route below it
DroneConfig.Rise = 100
DroneConfig.Scale = 4 -- every shape 4 times as wide and tall (the user)
DroneConfig.Width = 360 * DroneConfig.Scale
DroneConfig.Height = 200 * DroneConfig.Scale
-- the depth runs along the viewers' line of sight, so it adds no size they see and stays apart from Scale; it keeps the
-- swarms clear of the towers in front of them
DroneConfig.Depth = 20
DroneConfig.Seed = 2100
DroneConfig.LitSteps = 20

DroneConfig.Flight = table.freeze({
	seed = 2101,
	spread = 0.3,
	settle = 0.2,
	overshoot = 0.03,
	bow = 0.12,
})

-- the wobble a small share of the tightest shapes' gap between drones, so a shape stays crisp; the breeze and the gusts
-- move neighbours together
DroneConfig.Wind = table.freeze({
	wobble = 1.2,
	wobbleFast = 3,
	wobbleSlow = 7,
	breeze = 8,
	breezeFast = 17,
	breezeSlow = 29,
	lift = 0.3,
	gust = 6,
	every = 15,
	jitter = 5,
	cross = 4,
	seconds = 3,
	twinkle = 0.3,
	twinkleRate = 3,
})

DroneConfig.Sequence = table.freeze({ S.Stars, S.Moon, S.Wordmark, S.Grill, S.Heart, S.Stars })

-- the two mirrored swarms (the user's "two mirrored shows"), each its box's centre in plan studs: south seen from the
-- portal's south end and the Sky Garden, between the south-west towers, the far south tower and the Bamboo Prism (the
-- user, 2026-11-11: "Move swarm 50 west"); north seen from the portal's north end, high over the north air-taxi route
-- (the user, 2026-11-01; studio/sky/tests/drones.luau checks both stay clear of the towers and the routes)
DroneConfig.Swarms = table.freeze({
	South = table.freeze({ x = -70, y = -920, z = 400, toward = 1 }) :: Swarm,
	North = table.freeze({ x = 170, y = 900, z = 800, toward = -1 }) :: Swarm,
}) :: { [string]: Swarm }

DroneConfig.Moon = table.freeze({ r = 0.8 })

-- the curves' smoothness: segments in each full turn (the heart) and along each wisp
DroneConfig.CurveSteps = 120

-- the grill table side on, in half-heights of the box about its centre: a top from -half to half at topV, legs at
-- legU either side down to footV, the ember dome over the top's middle (rx across, ry high, and a second inside it
-- at inner of its size), and three wisps from
-- wispFrom up to wispTo at wispU, swaying sway either side over waves turns
DroneConfig.Grill = table.freeze({
	half = 1.2,
	topV = -0.3,
	legU = 0.95,
	footV = -1,
	rx = 0.5,
	ry = 0.15,
	inner = 0.55,
	wispU = table.freeze({ -0.3, 0, 0.3 }),
	wispFrom = -0.05,
	wispTo = 1,
	sway = 0.08,
	waves = 1.25,
})

-- the heart's outline (the classic curve, scaled into half-heights) and an inner copy
DroneConfig.Heart = table.freeze({ scale = 0.055, inner = 0.55, lift = 0.1 })

-- the Latin letters set the cap height; the Hangul stands taller and is drawn denser, so 달빛 reads as clearly as
-- MOONLIGHT (studio/sky/tests/drones.luau checks the height, the spacing along the Hangul's strokes and the open space
-- between them)
local LATIN: Style = table.freeze({ scale = 1, weight = 1 })
local HANGUL: Style = table.freeze({ scale = 1.3, weight = 1.2 })

local function glyph(advance: number, strokes: { Stroke }, style: Style): Glyph
	return table.freeze({ advance = advance, strokes = strokes, style = style })
end

-- O, a local because the word draws it twice
local letterO: Glyph = glyph(0.6, {
	{
		{ 0.2, 0 },
		{ 0.4, 0 },
		{ 0.6, 0.25 },
		{ 0.6, 0.75 },
		{ 0.4, 1 },
		{ 0.2, 1 },
		{ 0, 0.75 },
		{ 0, 0.25 },
		{ 0.2, 0 },
	},
}, LATIN)

DroneConfig.Wordmark = table.freeze({
	gap = 0.15,
	latin = LATIN,
	hangul = HANGUL,
	glyphs = table.freeze({
		-- 달: ㄷ top left, ㅏ right, ㄹ below, each jamo apart from the next by open sky
		glyph(0.76, {
			{ { 0.38, 1 }, { 0.02, 1 }, { 0.02, 0.66 }, { 0.38, 0.66 } },
			{ { 0.6, 1 }, { 0.6, 0.6 } },
			{ { 0.6, 0.8 }, { 0.76, 0.8 } },
			{ { 0.04, 0.42 }, { 0.7, 0.42 }, { 0.7, 0.21 }, { 0.04, 0.21 }, { 0.04, 0 }, { 0.72, 0 } },
		}, HANGUL),
		-- 빛: ㅂ top left, ㅣ right, ㅊ below (its tick, its bar and its two legs)
		glyph(0.72, {
			{ { 0.04, 1 }, { 0.04, 0.64 }, { 0.4, 0.64 }, { 0.4, 1 } },
			{ { 0.04, 0.82 }, { 0.4, 0.82 } },
			{ { 0.64, 1 }, { 0.64, 0.5 } },
			{ { 0.36, 0.5 }, { 0.36, 0.41 } },
			{ { 0.1, 0.31 }, { 0.62, 0.31 } },
			{ { 0.12, 0 }, { 0.36, 0.31 }, { 0.6, 0 } },
		}, HANGUL),
		-- the space between 달빛 and MOONLIGHT
		glyph(0.25, {}, LATIN),
		-- M
		glyph(0.65, { { { 0, 0 }, { 0, 1 }, { 0.325, 0.45 }, { 0.65, 1 }, { 0.65, 0 } } }, LATIN),
		letterO,
		letterO,
		-- N
		glyph(0.55, { { { 0, 0 }, { 0, 1 }, { 0.55, 0 }, { 0.55, 1 } } }, LATIN),
		-- L
		glyph(0.5, { { { 0, 1 }, { 0, 0 }, { 0.5, 0 } } }, LATIN),
		-- I
		glyph(0.3, { { { 0, 1 }, { 0.3, 1 } }, { { 0.15, 1 }, { 0.15, 0 } }, { { 0, 0 }, { 0.3, 0 } } }, LATIN),
		-- G: the O open at the right above its bar
		glyph(0.6, {
			{
				{ 0.6, 0.75 },
				{ 0.4, 1 },
				{ 0.2, 1 },
				{ 0, 0.75 },
				{ 0, 0.25 },
				{ 0.2, 0 },
				{ 0.4, 0 },
				{ 0.6, 0.25 },
				{ 0.6, 0.45 },
				{ 0.32, 0.45 },
			},
		}, LATIN),
		-- H
		glyph(0.55, { { { 0, 0 }, { 0, 1 } }, { { 0.55, 0 }, { 0.55, 1 } }, { { 0, 0.5 }, { 0.55, 0.5 } } }, LATIN),
		-- T
		glyph(0.6, { { { 0, 1 }, { 0.6, 1 } }, { { 0.3, 1 }, { 0.3, 0 } } }, LATIN),
	}),
})

DroneConfig.On = "On"
DroneConfig.Off = "Off"

DroneConfig.Commands = table.freeze({ drones = "/drones" }) -- "/drones" (or "/drones on") starts a show now,
-- "/drones off" ends the live one

DroneConfig.Attributes = table.freeze({
	[N.Attr.DronesStart] = "the server time the show in force started; written after DronesEnd, in the same frame",
	[N.Attr.DronesEnd] = "the server time it ends: a show is live while DronesStart <= now < DronesEnd",
	[N.Attr.Cool] = "SkySync.Drones: the drones' cool white, the lift displays' LED (Kit.Display.Led)",
	[N.Attr.Warm] = "SkySync.Drones: the moon's and the embers' warm gold (Kit.LightColorEmber)",
	[N.Attr.Origin] = "SkySync.Drones: the world point of plan (0, 0, 0) (Kit.world)",
	[N.Attr.PlanX] = "SkySync.Drones: the world step of one stud of plan x",
	[N.Attr.PlanY] = "SkySync.Drones: the world step of one stud of plan y",
	[N.Attr.PlanZ] = "SkySync.Drones: the world step of one stud of plan z",
})

return table.freeze(DroneConfig)
