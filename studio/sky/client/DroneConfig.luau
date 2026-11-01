--!strict
-- The drone light show's values (brief 34, docs/detail-notes/b5-features-design.md section 1): pure Luau, no requires
-- but SkyNames, so the server (ServerScriptService.DalbitSky.SkyDrones), the client (ReplicatedStorage.DalbitSky.Drones),
-- the sky panel and the offline tests (studio/sky/tests/drones.luau) read one table. The pure rules that turn these
-- into points, a timeline and a schedule are ReplicatedStorage.DalbitSky.DroneShow.
--   DroneConfig.Count          -- drones in each swarm
--   DroneConfig.Size           -- studs: each drone's neon sphere, across
--   DroneConfig.Hold           -- seconds each shape holds (the moon, the wordmark, the grill table, the heart)
--   DroneConfig.StarHold       -- seconds the scattered stars hold, after rising and before sinking
--   DroneConfig.Move           -- seconds between two shapes, and the rise and the sink
--   DroneConfig.Rise           -- studs below the show's box the drones rise from and sink back to
--   DroneConfig.Width          -- studs: the widest a shape stands, across the swarm's centre
--   DroneConfig.Height         -- studs: the show's box, top to bottom, about each swarm's centre z; the shapes'
--                              -- own sizes below are in half-heights (Height / 2)
--   DroneConfig.Depth          -- studs: the stars' scatter toward and away from the viewers, either side
--   DroneConfig.Seed           -- the stars' scatter's seed: every client draws the same stars
--   DroneConfig.LitSteps       -- the fade in and out moves in this many steps (each a write per drone)
--   DroneConfig.Sequence       -- the shapes in their order (SkyNames.Shape)
--   DroneConfig.Swarms.<name>  -- each swarm in plan coordinates: its centre x, y and z, and toward, the plan y
--                              -- direction (1 north, -1 south) its viewers stand in
--   DroneConfig.Moon           -- the full moon: a disc of radius r (in half-heights of the box), warm
--   DroneConfig.CurveSteps     -- segments a curve is drawn in before it is sampled
--   DroneConfig.Grill          -- the grill table: its top, legs and ember dome (warm), and three rising wisps
--   DroneConfig.Heart          -- the heart: its outline and an inner outline at inner of its size
--   DroneConfig.Wordmark       -- 달빛 MOONLIGHT as stroked glyphs: each glyph's advance and strokes in a cell
--                              -- one unit tall (u right, v up), gap between glyphs; fit to Width, centred
--   DroneConfig.On             -- the staff request's value (SkyNames.Request.Drones): start a show now
--   DroneConfig.Off            -- the staff request's other value: end the live show now
--   DroneConfig.Commands       -- the staff chat commands whose alias the sky keeps here, by SkyNames.Command key
--   DroneConfig.Attributes     -- what each attribute the show adds to SkySync (and its Drones Configuration) holds
-- ModuleScript at ReplicatedStorage.DalbitSky.DroneConfig. Mirror of studio/sky/client/DroneConfig.luau in the
-- project folder.
local N = require("./SkyNames")
local S = N.Shape

export type Stroke = { { number } } -- a polyline's points, each { u, v }
export type Glyph = { advance: number, strokes: { Stroke } }
export type Swarm = { x: number, y: number, z: number, toward: number }

local DroneConfig = {}

DroneConfig.Count = 300 -- about 300 neon spheres a swarm (the user's "as described"), about 600 parts in all
DroneConfig.Size = 4
DroneConfig.Hold = 12 -- about 12 s per shape (the user)
DroneConfig.StarHold = 6
DroneConfig.Move = 4 -- about 4 s between shapes (the user)
DroneConfig.Rise = 100
DroneConfig.Width = 360
DroneConfig.Height = 200
DroneConfig.Depth = 20
DroneConfig.Seed = 2100
DroneConfig.LitSteps = 20

DroneConfig.Sequence = table.freeze({ S.Stars, S.Moon, S.Wordmark, S.Grill, S.Heart, S.Stars })

-- the two mirrored swarms (the user's "two mirrored shows"): south about plan (-20, -720), z 300-500, seen from the
-- portal's south end and the Sky Garden; north about plan (170, 900), z 400 and up, seen from the portal's north end
DroneConfig.Swarms = table.freeze({
	South = table.freeze({ x = -20, y = -720, z = 400, toward = 1 }) :: Swarm,
	North = table.freeze({ x = 170, y = 900, z = 500, toward = -1 }) :: Swarm,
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

local function glyph(advance: number, strokes: { Stroke }): Glyph
	return table.freeze({ advance = advance, strokes = strokes })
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
})

DroneConfig.Wordmark = table.freeze({
	gap = 0.15,
	glyphs = table.freeze({
		-- 달: ㄷ top left, ㅏ right, ㄹ below
		glyph(1, {
			{ { 0.45, 0.95 }, { 0.05, 0.95 }, { 0.05, 0.6 }, { 0.45, 0.6 } },
			{ { 0.65, 1 }, { 0.65, 0.5 } },
			{ { 0.65, 0.77 }, { 0.85, 0.77 } },
			{ { 0.1, 0.4 }, { 0.8, 0.4 }, { 0.8, 0.22 }, { 0.1, 0.22 }, { 0.1, 0.02 }, { 0.85, 0.02 } },
		}),
		-- 빛: ㅂ top left, ㅣ right, ㅊ below
		glyph(1, {
			{ { 0.08, 0.98 }, { 0.08, 0.55 }, { 0.45, 0.55 }, { 0.45, 0.98 } },
			{ { 0.08, 0.77 }, { 0.45, 0.77 } },
			{ { 0.7, 1 }, { 0.7, 0.5 } },
			{ { 0.45, 0.44 }, { 0.45, 0.36 } },
			{ { 0.2, 0.33 }, { 0.7, 0.33 } },
			{ { 0.45, 0.33 }, { 0.15, 0.02 } },
			{ { 0.45, 0.22 }, { 0.75, 0.02 } },
		}),
		-- the space between 달빛 and MOONLIGHT
		glyph(0.25, {}),
		-- M
		glyph(0.65, { { { 0, 0 }, { 0, 1 }, { 0.325, 0.45 }, { 0.65, 1 }, { 0.65, 0 } } }),
		letterO,
		letterO,
		-- N
		glyph(0.55, { { { 0, 0 }, { 0, 1 }, { 0.55, 0 }, { 0.55, 1 } } }),
		-- L
		glyph(0.5, { { { 0, 1 }, { 0, 0 }, { 0.5, 0 } } }),
		-- I
		glyph(0.3, { { { 0, 1 }, { 0.3, 1 } }, { { 0.15, 1 }, { 0.15, 0 } }, { { 0, 0 }, { 0.3, 0 } } }),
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
		}),
		-- H
		glyph(0.55, { { { 0, 0 }, { 0, 1 } }, { { 0.55, 0 }, { 0.55, 1 } }, { { 0, 0.5 }, { 0.55, 0.5 } } }),
		-- T
		glyph(0.6, { { { 0, 1 }, { 0.6, 1 } }, { { 0.3, 1 }, { 0.3, 0 } } }),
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
