-- Dalbit build kit: plan -> world mapping, palette, finish details, slice extents and
-- part helpers. The Build module and build code run through execute_luau require this
-- module; plan coordinates come from the sibling Plan module (generated from
-- render_plan.py).
-- Mirror of studio/build/Kit.luau in the project folder.
local Plan = require(script.Parent.Plan)

local Kit = {}
Kit.Plan = Plan

-- World placement. Plan x -> world +X, plan y (north) -> world -Z, plan z -> world +Y.
-- The plate's south-west corner is at world (0, Y0, 0); Y0 is the world height of the
-- single height datum (lower finished floor, plan z = 0).
Kit.Y0 = 0

function Kit.world(x, y, z)
	return Vector3.new(x, Kit.Y0 + z, -y)
end

-- A yaw in plan terms (degrees, counter-clockwise from plan +x toward plan +y) is a
-- positive rotation about world +Y under this mapping.
function Kit.yaw(deg)
	return CFrame.Angles(0, math.rad(deg), 0)
end

-- Vertical-slice bay (plan coordinates). West edge: the east water channel's east
-- face. North edge of the interior strip: the cruciform column's south tip. The
-- portal strip runs on to the 4-stud grid line past the north parked panel of the
-- 14-wide sliding opening, so the opening is whole.
local door = Plan.PORTAL_DOOR
local grid = 4
Kit.SLICE = {
	x0 = Plan.CHANNELS[2][3],
	x1 = Plan.PORTAL_X1,
	y0 = 0,
	y1 = Plan.CROSS[2] - Plan.CROSS_SPAN / 2,
	portalY1 = math.ceil((door[2] + (door[2] - door[1]) / 2) / grid) * grid,
}

-- Finishes: built-in materials only. Values chosen for the vertical slice
-- (README section 7 records them).
local M = Enum.Material
local rgb = Color3.fromRGB
Kit.Palette = {
	Stone = { M.Limestone, rgb(214, 204, 186) },        -- warm stone floor
	Paving = { M.Limestone, rgb(200, 192, 178) },       -- portal paving
	Oak = { M.Wood, rgb(212, 188, 152) },              -- pale oak
	Walnut = { M.Wood, rgb(104, 74, 52) },
	Concrete = { M.Concrete, rgb(158, 153, 145) },      -- raw board-formed concrete
	BlackStone = { M.Slate, rgb(52, 49, 46) },
	Brass = { M.Metal, rgb(181, 146, 88) },
	Stainless = { M.Metal, rgb(176, 178, 178) },
	Glass = { M.Glass, rgb(196, 210, 214), Transparency = 0.75 },
	Fin = { M.Metal, rgb(92, 84, 74) },                 -- dark bronze
	Hood = { M.SmoothPlastic, rgb(26, 25, 24) },        -- matte black
	Lawn = { M.Grass, rgb(98, 124, 72) },
	Fabric = { M.Fabric, rgb(232, 224, 208), Transparency = 0.15 }, -- cabana cream
	Glow = { M.Neon, rgb(128, 106, 82) },               -- recessed diffusers only; low value so it never reads as neon
	Ember = { M.Neon, rgb(110, 52, 28) },               -- under a dark grate only
	Grate = { M.Metal, rgb(40, 38, 36) },
	Invisible = { M.SmoothPlastic, rgb(255, 255, 255), Transparency = 1 },
	Charcoal = { M.Concrete, rgb(86, 82, 78) },         -- lower floor (HWA, UMBRA) walls and ceiling
	Black = { M.SmoothPlastic, rgb(18, 18, 18) },       -- ECLIPSE walls, ceiling and floor: matte black
	Water = { M.Glass, rgb(20, 22, 24), Reflectance = 0.3 }, -- dark still water: opaque, reflective
	Bark = { M.Wood, rgb(70, 60, 52) },                 -- tree trunks and branches
	Foliage = { M.LeafyGrass, rgb(92, 116, 64) },       -- tree canopies and planting
	Ceramic = { M.SmoothPlastic, rgb(236, 232, 224) },  -- tableware
	Beef = { M.Marble, rgb(160, 60, 62) },              -- food: colour comes from fire, food and plants
	Pork = { M.Marble, rgb(222, 176, 164) },
	Greens = { M.SmoothPlastic, rgb(110, 150, 70) },
	Kimchi = { M.SmoothPlastic, rgb(190, 70, 40) },
	SojuGlass = { M.Glass, rgb(90, 150, 100), Transparency = 0.3 }, -- green soju bottles
	BrownGlass = { M.Glass, rgb(110, 70, 40), Transparency = 0.3 },  -- brown beer bottles
	Oxblood = { M.Fabric, rgb(92, 32, 34) },            -- unused since UMBRA went teal and gold (U4)
	LedWhite = { M.Neon, rgb(222, 228, 236) },          -- ECLIPSE only: cool-white LED strips (F14, F16)
	PolishedBlack = { M.Marble, rgb(24, 24, 26), Reflectance = 0.25 }, -- ECLIPSE dance pit: polished black stone (F15)
	TealVelvet = { M.Fabric, rgb(24, 78, 82) },         -- UMBRA seating (U4, U6)
	Lacquer = { M.SmoothPlastic, rgb(22, 24, 30), Reflectance = 0.12 }, -- UMBRA walls, furniture frames, ceiling
	Crystal = { M.Glass, rgb(240, 232, 214), Transparency = 0.35 }, -- UMBRA chandelier drops
	Gold = { M.Foil, rgb(205, 168, 92) },               -- UMBRA's gold detailing only; Brass everywhere else
	EclipseGlass = { M.Glass, rgb(12, 12, 14), Reflectance = 0.25, Transparency = 0.5 }, -- tinted lower facade
}
-- Which palette entry each piece uses, where the choice is a finish decision.
Kit.Finish = {
	GrillRim = Kit.Palette.Brass,
	LobbyFloor = Kit.Palette.BlackStone,      -- lift lobby: dark stone, brass lift doors
	LobbyWall = Kit.Palette.BlackStone,
	LiftDoor = Kit.Palette.Brass,
	CoreDoor = Kit.Palette.Brass,
	ServiceDoor = Kit.Palette.Stainless,
	FireDoor = Kit.Palette.Fin,
	KitchenWall = Kit.Palette.Stainless,
	StairConcrete = Kit.Palette.Concrete,
	-- light shaft: a cream lantern inside its glass skin; the palette's cream fabric without its
	-- transparency, because Roblox does not draw a transparent part behind Glass
	ShaftCore = { Kit.Palette.Fabric[1], Kit.Palette.Fabric[2] },
	ShaftSkin = Kit.Palette.Glass,
	-- lounge sofas: the palette's cream fabric, opaque
	Upholstery = { Kit.Palette.Fabric[1], Kit.Palette.Fabric[2] },
	HwaWall = Kit.Palette.Charcoal,           -- lower HWA: board-formed charcoal walls, charcoal ceiling
	HwaCeiling = Kit.Palette.Charcoal,
	HwaFloor = Kit.Palette.BlackStone,        -- lower HWA: dark slate tiles
	UmbraWall = Kit.Palette.Lacquer,          -- UMBRA: dark lacquered walls (U4)
	UmbraCeiling = Kit.Palette.Charcoal,
	UmbraFloor = Kit.Palette.Walnut,
	EclipseWall = Kit.Palette.Black,
	EclipseCeiling = Kit.Palette.Black,
	EclipseFloor = Kit.Palette.Black,
	RoomWall = Kit.Palette.Walnut,            -- private rooms
	ClubDoor = Kit.Palette.Charcoal,          -- ECLIPSE flush door (HWA side)
	ClubInnerDoor = Kit.Palette.Black,
	PitFloor = Kit.Palette.PolishedBlack,     -- dance pit floor and step
	ClubFurniture = Kit.Palette.Black,        -- ECLIPSE: DJ, service bar, VIP booths, coat check, podium
	HwaCove = Kit.Palette.Charcoal,           -- lower HWA ceiling coves
	LowerSeat = Kit.Palette.Walnut,           -- lower floor: chairs, stools, seat blocks, booth and armchair frames
	ScreenFrame = Kit.Palette.Walnut,         -- private-room screens: thin walnut frames (F20)
	Screen = Kit.Palette.Fabric,              -- translucent cream screen fabric (F20)
	Bookcase = Kit.Palette.Walnut,            -- both UMBRA bookcase doors (F17): the shelves' side
	BookcaseInside = Kit.Palette.Lacquer,     -- their plain UMBRA-side panel, matching UMBRA's walls (U8)
	UmbraSeat = Kit.Palette.TealVelvet,       -- UMBRA upholstery: chairs, banquettes, booths, stools
	UmbraFrame = Kit.Palette.Lacquer,         -- UMBRA furniture frames and bases, bulkhead, coffers, pilasters
	UmbraGold = Kit.Palette.Gold,             -- UMBRA gold detailing (U6)
	TintedGlass = Kit.Palette.EclipseGlass,   -- the lower facade's tinted runs (Plan.TINTED_GLASS)
	-- glass-bar bottles: the soju and beer glass without its transparency, because Roblox does not draw
	-- a transparent part behind Glass and the bar is glass on three sides
	BarSoju = { Kit.Palette.SojuGlass[1], Kit.Palette.SojuGlass[2] },
	BarBrown = { Kit.Palette.BrownGlass[1], Kit.Palette.BrownGlass[2] },
}
-- Book spines on the bookcase shelves, in turn.
Kit.Finish.Books = {
	Kit.Palette.Walnut, Kit.Palette.Bark, Kit.Finish.Upholstery, Kit.Palette.Oxblood, Kit.Palette.Charcoal,
	Kit.Palette.BlackStone,
}

-- One warm colour temperature for every light; the seated hood warms toward the second.
-- Fire is the one exception: grill ember lights.
Kit.LightColor = rgb(255, 196, 140)
Kit.LightColorSeated = rgb(255, 176, 112)
Kit.LightColorEmber = rgb(255, 156, 84)
-- ECLIPSE's white LED strips light in their own colour, the one zone exception (F14).
Kit.LightColorLed = Kit.Palette.LedWhite[2]

-- Light fixtures, one entry per type: the light's class and its properties (brightness,
-- range in studs, angle in degrees). Kit.light builds one, named by its type, in
-- Kit.LightColor with shadows unless the entry says otherwise. Small accent lights (a few
-- studs of range, or behind fabric) cast no shadows: none would show.
Kit.Light = {
	-- the hood cylinder's axis is its local X, so its Left face looks down
	HoodLight = { class = "SpotLight", Face = Enum.NormalId.Left, Brightness = 3, Range = 16, Angle = 60 },
	EmberLight = { class = "PointLight", Color = Kit.LightColorEmber, Brightness = 1.2, Range = 8 },
	-- the downlight's shadows keep it from lighting the floor below through the slab
	RaftDown = { class = "SurfaceLight", Face = Enum.NormalId.Bottom, Brightness = 0.3, Range = 25 },
	Soffit = { class = "SurfaceLight", Face = Enum.NormalId.Bottom, Brightness = 0.6, Range = 52 },
	-- main floor
	WordmarkWash = { class = "PointLight", Brightness = 1, Range = 3, Shadows = false },
	Trough = { class = "SurfaceLight", Face = Enum.NormalId.Bottom, Brightness = 1.5, Range = 12 },
	CaseGlow = { class = "SurfaceLight", Face = Enum.NormalId.Bottom, Brightness = 1, Range = 6, Shadows = false },
	Lamp = { class = "PointLight", Brightness = 1.2, Range = 8 },
	-- core and stair (the shaft's face is its side's)
	LobbyCeiling = { class = "SurfaceLight", Face = Enum.NormalId.Bottom, Brightness = 1.5, Range = 24 },
	Shaft = { class = "SurfaceLight", Brightness = 0.6, Range = 16 },
	-- lower floor
	-- a cove's strip sits just under the ceiling: the widest angle washes it across the ceiling
	Cove = { class = "SurfaceLight", Face = Enum.NormalId.Top, Brightness = 5, Range = 20, Angle = 180 },
	BackBar = { class = "SurfaceLight", Face = Enum.NormalId.Bottom, Brightness = 2, Range = 6, Shadows = false },
	TrenchEmber = { class = "SurfaceLight", Face = Enum.NormalId.Top, Color = Kit.LightColorEmber, Brightness = 2, Range = 10 },
	Chandelier = { class = "PointLight", Brightness = 1, Range = 16 },
	-- the sconce's and panel's face is the one standing out from their wall
	Sconce = { class = "SurfaceLight", Brightness = 0.6, Range = 8 },
	Panel = { class = "SurfaceLight", Brightness = 0.6, Range = 8, Shadows = false },
	-- ECLIPSE (the LED edge's face is the block side it is on)
	Strip = { class = "SurfaceLight", Face = Enum.NormalId.Bottom, Color = Kit.LightColorLed, Brightness = 1, Range = 16 },
	RailStrip = { class = "SurfaceLight", Face = Enum.NormalId.Top, Color = Kit.LightColorLed, Brightness = 0.5, Range = 6, Shadows = false },
	Led = { class = "SurfaceLight", Color = Kit.LightColorLed, Brightness = 0.5, Range = 4, Shadows = false },
	BackBarLed = { class = "SurfaceLight", Face = Enum.NormalId.Bottom, Color = Kit.LightColorLed, Brightness = 1, Range = 6, Shadows = false },
}

-- Sound (README section 14), from the Roblox audio library: licensed partner audio, no uploads.
-- Assets: each sound's asset id, its library name and source, why it is here, and its player
-- volume. The music was picked by length, library and title (a track can't be heard from a
-- script); the user's Play review is the audition.
Kit.Sound = {}
Kit.Sound.Assets = {
	LobbyHum = { id = 9125446564, name = "Command Room Tone Deep Air Conditioning Hum 2 (PSE)",
		why = "the lift lobby's muffled hum", volume = 0.4 },
	Water = { id = 9119647236, name = "Stream Small River 1 (PSE)", why = "the hall's water channels", volume = 0.5 },
	MusicDj = { id = 125586394550795, name = "Deep Hotel Lobby (DistroKid)",
		why = "the hall DJ: deep house for an arrival hall", volume = 0.5 },
	MusicDining = { id = 1842214884, name = "Mellowment (APM)",
		why = "quiet music in the dining zones: the longer, mellower of the two APM candidates", volume = 0.3 },
	Sizzle = { id = 9114542867, name = "Fry Or Sizzle 1 (PSE)", why = "the grills in the dining zones", volume = 0.3 },
	Wind = { id = 9114057128, name = "Desert Wind Whistley Light Gusts 2 (PSE)", why = "wind in the open portal",
		volume = 0.4 },
	Leaves = { id = 9116248034, name = "Leaf Movement 3 (PSE)", why = "the portal garden's trees; no birds at 600 m",
		volume = 0.3 },
	MusicLower = { id = 110831173378858, name = "Moonlight Lounge (DistroKid)",
		why = "deeper, slower music on the lower floor; Dalbit is moonlight", volume = 0.35 },
	BarWalla = { id = 9112746607, name = "Bar Walla Los Angeles 1 (PSE)",
		why = "bar sounds on the lower floor, low so the talk stays a murmur", volume = 0.15 },
	MusicEclipse = { id = 132406979286759, name = "Modern Techno Instrumental Mix (DistroKid)",
		why = "the club's set: the longest techno candidate, so the fewest repeats", volume = 0.8 },
	MusicUmbra = { id = 92315202227466, name = "Blue Hour Jazz (DistroKid)", why = "low, close jazz in the speakeasy at dusk",
		volume = 0.3 },
	UmbraTone = { id = 9125446543, name = "Deep AC Hum 1 (PSE)", why = "UMBRA's low room tone", volume = 0.15 },
}
-- Zones: the assets each zone's emitters play, and the emitters' roll-off: full volume within near
-- studs, silent beyond far, falling by `mode` (InverseTapered: quickly near the source, the usual
-- choice; Linear: evenly). Build places the emitters at the zone's plan points.
local TAPERED, LINEAR = Enum.DistanceAttenuationMode.InverseTapered, Enum.DistanceAttenuationMode.Linear
Kit.Sound.Zones = {
	Lobby = { sounds = { "LobbyHum" }, mode = TAPERED, near = 4, far = 30 },
	Water = { sounds = { "Water" }, mode = TAPERED, near = 4, far = 40 },
	-- the hall DJ carries through the main floor's interior (the user), fading evenly
	Dj = { sounds = { "MusicDj" }, mode = LINEAR, near = 20, far = 180 },
	Dining = { sounds = { "MusicDining", "Sizzle" }, mode = TAPERED, near = 10, far = 60 },
	Portal = { sounds = { "Wind", "Leaves" }, mode = TAPERED, near = 10, far = 80 },
	Hwa = { sounds = { "MusicLower", "BarWalla" }, mode = TAPERED, near = 10, far = 60 },
	-- speakers throughout the club, so it sounds about the same anywhere in it (the user; measured
	-- within about 4 dB); muffle: through a fader and low-pass filter that ClubMuffle sets on each
	-- client
	Eclipse = { sounds = { "MusicEclipse" }, mode = TAPERED, near = 35, far = 80, muffle = true },
	Umbra = { sounds = { "MusicUmbra", "UmbraTone" }, mode = TAPERED, near = 6, far = 40 },
}
-- ECLIPSE's set heard through its doors (ClubMuffle): low-pass cut-off (Hz) and volume, inside the
-- club (with the vestibule), outside with the flush door open, and outside with it closed.
Kit.Sound.Muffle = {
	filter = Enum.AudioFilterType.Lowpass24dB,
	Inside = { frequency = 20000, volume = 1 },
	Open = { frequency = 2500, volume = 0.8 },
	Closed = { frequency = 400, volume = 0.35 },
	interval = 0.2, -- seconds between checks of the listener's place and the door
}

-- Detailing that the plan does not dimension. One entry per value.
Kit.Detail = {
	-- concrete and recessed lines
	BAND = 2,               -- board-formed concrete: height of one board band
	TONE = 5,               -- board-formed concrete: +/- RGB step between alternate bands
	BRASS_LINE = 0.3,       -- recessed brass line (deck edge, fit-out block edges): height
	BRASS_LINE_D = 0.1,     -- brass line depth: centred on a deck band's back face, or proud of a block face
	RECESS = 0.15,          -- depth of recessed lines / protrusion of brass rings
	RING_H = 0.3,           -- column brass ring height
	-- glass, mullions, fins
	GLASS_T = 0.3,          -- glass thickness
	MULLION = 0.3,          -- mullion, frame, sill and head face width
	FIN_T = 0.6,            -- facade fin thickness
	SHOE_H = 0.5,           -- glass balustrade shoe height
	SHOE_D = 0.6,           -- glass balustrade shoe depth
	-- floors
	JOINT = 0.1,            -- stone tile / paving joint width
	FINISH_T = 0.2,         -- floor finish (tiles, paving) thickness on top of the slab
	TILE_TONE = 3,          -- tiles: +/- RGB range of the per-tile tone
	STONE_SEED = 1044,      -- interior stone floor tone seed
	PAVING_SEED = 144200,   -- portal paving tone seed
	KERB = 0.4,             -- lawn kerb width
	-- oak raft and soffit
	FASCIA_T = 0.6,         -- raft fascia thickness
	RAFT_SLAT_D = 0.7,      -- raft slat depth below the raft underside
	TOP_PANEL_T = 0.2,      -- raft top panel thickness
	DIFFUSER_T = 0.1,       -- glow diffuser and glow strip thickness
	HANGER = 0.2,           -- raft hanger section
	HANGER_INSET = 2,       -- raft hanger from the raft corner, each way
	CARRIER_T = 0.1,        -- hidden light carrier thickness
	GLOW_W = 0.3,           -- soffit glow strip and carrier width
	-- grill table, chairs, hood, vent
	PEDESTAL_D = 3,         -- table pedestal depth across the table
	SEAT_T = 0.4,           -- seat board thickness: chairs, banquettes and loungers, stone bench Seats
	BACK_T = 0.5,           -- chair back thickness
	BASE_INSET = 0.2,       -- chair base inset from the seat sides and front
	RIM_T = 0.2,            -- grill rim width
	EMBER_PIT = 0.5,        -- ember surface below the table top
	EMBER_T = 0.2,          -- ember bed thickness
	PAN_T = 0.1,            -- grill pan under the embers
	GRATE_BAR = 0.15,       -- grate bar section
	GRATE_PITCH = 0.4,      -- grate bar spacing
	GRATE_DROP = 0.1,       -- grate top below the table top
	HOOD_WALL = 0.3,        -- hood wall thickness
	HOOD_CAVITY = 0.8,      -- open cavity from the hood's bottom edge up to the diffuser top
	ROD = 0.3,              -- hood rod section
	CSG_OVERRUN = 0.1,      -- a subtracted shape runs this far past the faces it cuts
	-- sound
	SOUND_Z = 5,            -- sound emitters above their floor: ear height
	-- seating response (Build.SeatResponse)
	HOOD_DROP = 0.8,        -- studs the hood lowers while anyone sits
	VENT_RISE = 0.3,        -- studs the terrace vent rises while anyone sits: the smallest rise that
	                        -- reads; the risen top (VENT_Z + VENT_T + VENT_RISE) is meant to stay below
	                        -- a seated chin (SEAT_Z + 2.73, measured at kit lock)
	TWEEN_TIME = 2.5,       -- seconds
	-- cabana
	POST = 1,               -- cabana post section
	FABRIC_T = 0.1,         -- canopy and drape thickness
	DRAPE_HEM = 0.3,        -- drape bottom above the lawn
	PLEAT_W = 1,            -- drape pleat width
	PLEAT_STEP = 0.15,      -- alternate pleats step inward by this much
	-- full shell
	LEAF_T = 0.4,           -- door leaf thickness
	LOBBY_CEILING_T = 0.5,  -- lift lobby ceiling slab
	SHAFT_INSET = 1,        -- light shaft: glow core inset inside its glass skin
	PLANK = 4,              -- UMBRA walnut floor board width (boards run north-south)
	INTERIOR_SEED = 2044,   -- main-floor stone outside the slice bay
	WING_SEED = 2200,       -- east-wing stone
	PAVING_N_SEED = 2112,   -- portal paving north of the slice strip
	LOBBY_SEED = 2138,      -- lift lobby dark stone, main floor
	LOWER_LOBBY_SEED = 2118,
	HWA_SEED = 2005,        -- lower HWA slate
	-- fit-out: stone blocks (counters, desks, consoles) and the wordmark
	KICK_H = 0.4,           -- recessed kick under a stone block: height
	KICK_D = 0.3,           -- kick set-back from the block's face
	WORDMARK_W = 4.4,       -- dark-stone wordmark plate: width (fits the host desk front)
	WORDMARK_H = 0.8,       -- plate height
	WORDMARK_T = 0.1,       -- plate thickness, proud of the face it is fixed to
	WORDMARK_TEXT = 0.44,   -- "달빛 · DALBIT" text height on the plate
	WORDMARK_PPS = 50,      -- wordmark SurfaceGui pixels per stud: sharp text at close range
	WORDMARK_LIGHT = 1,     -- wordmark SurfaceGui LightInfluence: the text is lit like the plate
	WORDMARK_WASH_D = 0.6,  -- wordmark washer light (Kit.Light.WordmarkWash) out from the plate face
	WORDMARK_DESK_Z = 2.2,  -- plate centre above the floor on the host desk front
	WORDMARK_CORE_Z = 6.5,  -- plate centre above the floor on the core's south face: above head height
	-- hall water channels
	BASIN_D = 1,            -- hidden basin depth below the water surface; the slab is recessed to its bottom
	WATER_T = 0.2,          -- water surface part thickness, on top of the basin
	CUBE_LOW = 1.4,         -- channel stone cubes: top above the floor, alternating low and high
	CUBE_HIGH = 2.8,
	-- standing tables
	STAND_BASE = 2.4,       -- base plate side under the pedestal
	STAND_BASE_T = 0.3,     -- base plate thickness
	-- lounge
	CUSHION_T = 0.5,        -- sofa seat cushion thickness (its top is SEAT_Z)
	SOFA_BACK_T = 0.8,      -- sofa back depth
	SOFA_ARM_W = 0.8,       -- sofa arm length along the sofa
	SOFA_ARM_H = 1.8,       -- sofa arm top above the floor
	LOUNGE_TOP_T = 0.3,     -- lounge table top thickness
	TABLE_BASE_INSET = 0.6, -- lounge table base set back under its top
	LAMP_BASE = 0.5,        -- table lamp: brass base side
	LAMP_BASE_H = 0.7,      -- brass base height
	LAMP_SHADE = 0.9,       -- shade side
	LAMP_SHADE_H = 0.5,     -- shade height
	LAMP_INSET = 1,         -- lamp centre in from the table's edge (the lounge table's north end)
	-- lounge tree (Build.Fitout.tree)
	TREE_PLINTH_H = 1.2,    -- raw-stone plinth height
	TREE_SEED = 1366,
	TREE_H = 14,            -- height of the stems above the plinth
	TREE_TRUNK = 0.9,       -- stem section at the base
	TREE_STEMS = 3,
	TREE_LEVELS = 3,        -- straight segments per stem; a branch leaves each joint
	TREE_LEAN = 14,         -- degrees: stem lean from vertical
	TREE_KINK = 12,         -- degrees: +/- random turn of lean and heading at each segment
	TREE_BRANCH = 40,       -- degrees: branch lean beyond its stem's
	TREE_BRANCH_LEN = 0.55, -- branch length as a fraction of its stem segment
	TREE_TAPER = 0.7,       -- section ratio from one level to the next (and stem to branch)
	-- open kitchen: stainless counters, cooking line, sink, butcher case, trough hood, wall shelves
	TOP_T = 0.3,            -- stainless work top over a counter's body
	DOOR_T = 0.15,          -- undercounter door panel thickness
	HANDLE_D = 0.2,         -- bar handle depth in front of its door: its face is flush with the counter's footprint
	HANDLE_H = 0.15,        -- bar handle height
	HANDLE_INSET = 0.4,     -- bar handle ends in from its door's sides
	HANDLE_DROP = 0.25,     -- bar handle top below its door's top
	SEAM_W = 0.1,           -- gap between door panels; width of a front's recessed panel seams (RECESS deep)
	PANEL_W = 4,            -- target width of a front panel or an undercounter door
	LINE_UNIT = 4,          -- cooking line: one appliance's length along the counter
	EQUIP_INSET = 0.4,      -- appliance plate in from its unit's ends and from the counter's edges
	KNOB_RAIL_H = 0.5,      -- appliance knob rail on the front, under the work top
	SINK_W = 2.4,           -- island sink across the island (plan x)
	SINK_L = 4,             -- island sink along the island (plan y)
	SINK_D = 0.9,           -- sink cut below the work top; the basin floor (TOP_T) lies at its bottom
	SINK_TONE = 40,         -- basin floor: RGB step darker than the stainless, so the inset reads
	TAP = 0.4,              -- sink tap block side
	TAP_H = 1.4,            -- tap block height above the work top
	BUTCHER_BODY_H = 2.4,   -- butcher display: stainless body under the glass case
	CASE_SHELF_T = 0.15,    -- butcher case inner shelf thickness
	GLOW_LIP = 0.15,        -- stainless lip either side of the butcher case's glow strip, RECESS below the strip
	TROUGH_L = 12,          -- trough hood length along the cooking line
	TROUGH_D = 2.5,         -- trough hood depth across the line
	TROUGH_H = 1,           -- trough hood height
	TROUGH_CLEAR = 10,      -- trough hood underside above the work top
	TROUGH_SLOTS = 3,       -- Grate slot strips along the trough's underside
	TROUGH_SLOT_W = 0.3,    -- slot strip width
	TROUGH_SLOT_T = 0.1,    -- slot strip thickness: the trough body sits this far above its underside
	TROUGH_INSET = 1,       -- trough hanger in from the trough's ends
	WALL_SHELF_D = 1.2,     -- kitchen wall shelf depth off the wall
	WALL_SHELF_T = 0.2,     -- wall shelf thickness
	WALL_SHELF_CLEAR = 1,   -- lowest wall shelf's underside above AVATAR_H
	WALL_SHELF_STEP = 2,    -- between the wall shelves
	-- portal garden (F8, F10): planter troughs with their trees, loungers
	PLANTER_WALL = 0.5,     -- planter trough wall thickness round the grass
	PLANTER_GRASS_DROP = 0.4, -- planter grass surface below the trough rim
	PLANTER_TREE_SEED = 1910, -- planter trees: the tree in bay i grows from seed PLANTER_TREE_SEED + i
	PLANTER_TREE_H = 16,    -- height of the stems above the grass
	PLANTER_TREE_TRUNK = 0.7, -- stem section at the base
	PLANTER_TREE_STEMS = 3, -- with LEVELS and foliage on every tip: 15 parts per tree
	PLANTER_TREE_LEVELS = 2,
	PLANTER_TREE_LEAN = 6,  -- degrees; LEAN, KINK and BRANCH keep the canopy clear of the x 200 glass
	PLANTER_TREE_KINK = 6,  -- degrees
	PLANTER_TREE_BRANCH = 35, -- degrees
	PLANTER_TREE_BRANCH_LEN = 0.55, -- branch length as a fraction of its stem segment
	PLANTER_TREE_TAPER = 0.7, -- section ratio from one level to the next (and stem to branch)
	FOLIAGE = 3,            -- planter trees: foliage cube side on every stem and branch tip
	LOUNGER_Z = 1,          -- lounger oak frame top above the floor; its cushion (and Seat) sits on it
	LOUNGER_BACK_H = 2.4,   -- lounger back block top above the floor, at its inward end
	LOUNGER_BACK_D = 2,     -- lounger back block length along the lounger: a backrest the length of a seated torso
	-- props (F11, Build.Props): tableware, cookware, food, DJ gear; decor without shadows
	PLATE_R = 0.55,         -- plate radius at avatar scale (settings, shelf stacks; within WALL_SHELF_D)
	PLATE_T = 0.08,         -- plate thickness
	PLATE_EDGE = 0.25,      -- a setting's plate rim in from the table's long edge; the plate stays clear of the grill rim
	CHOPSTICK_L = 1.2,      -- chopstick pair length, lying across the table
	CHOPSTICK_W = 0.12,     -- the pair side by side as one block
	CHOPSTICK_T = 0.05,     -- chopstick pair thickness
	CHOPSTICK_GAP = 0.1,    -- chopsticks beside the plate's rim, on the diner's right
	BANCHAN_R = 0.4,        -- side dish radius
	BANCHAN_H = 0.15,       -- side dish with its food: stays under the terrace vent (VENT_Z above the floor)
	BANCHAN_CLEAR = 0.2,    -- the nearest side dish's rim beyond the grill rim, along the table's axis
	BANCHAN_GAP = 0.2,      -- between side dishes in a row
	FOOT_INSET = 0.2,       -- stacked plates and bowls: a foot ring this much smaller, so a stack shows its layers
	FOOT_H = 0.06,          -- foot ring height
	BOWL_R = 0.45,          -- bowl radius
	BOWL_H = 0.3,           -- bowl height above its foot
	BOWL_STACK = 3,         -- bowls per stack on the pass
	PLATE_STACK = 5,        -- plates per stack on the wall shelf
	PAN_R = 0.7,            -- frying pan radius: two fit side by side on the range plate
	PAN_H = 0.3,            -- pan height; its handle (flush with the rim) stays above the work top
	PAN_HANDLE_L = 0.8,     -- pan handle length out from the rim
	PAN_HANDLE_W = 0.12,    -- pan handle width
	PAN_HANDLE_T = 0.08,    -- pan handle thickness
	SLICE_L = 0.9,          -- thin meat slice on a griddle: length
	SLICE_W = 0.5,          -- slice width
	SLICE_T = 0.06,         -- slice thickness
	CUT_L = 1,              -- meat cut or chopped food block: length
	CUT_W = 0.7,            -- cut width
	CUT_H = 0.25,           -- cut height: fits under the butcher case's glass top on a shelf tray
	CUT_YAW = 12,           -- degrees: cuts and slices turned alternately either way, so a row looks laid by hand
	BOARD_L = 3,            -- oak cutting board length
	BOARD_W = 2,            -- board depth
	BOARD_T = 0.15,         -- board thickness
	KNIFE_L = 1.1,          -- knife blade length
	KNIFE_W = 0.18,         -- blade width
	KNIFE_T = 0.04,         -- blade thickness
	KNIFE_HANDLE_L = 0.5,   -- knife handle length behind the blade
	KNIFE_HANDLE_W = 0.12,  -- handle width
	KNIFE_HANDLE_T = 0.08,  -- handle thickness
	GN_L = 2,               -- gastronorm tray length
	GN_W = 1.2,             -- gastronorm tray width
	GN_H = 0.4,             -- gastronorm tray height
	GN_LIP = 0.1,           -- food in a tray: in from the tray's edges
	FOOD_H = 0.1,           -- food heaped on a tray
	CROCK_R = 0.35,         -- utensil crock radius
	CROCK_H = 0.7,          -- utensil crock height
	UTENSILS = 3,           -- utensil handles standing in the crock
	UTENSIL_W = 0.1,        -- utensil handle section
	UTENSIL_H = 0.6,        -- utensil handle height above the crock
	TIN_R = 0.25,           -- seasoning tin radius
	TIN_H = 0.4,            -- seasoning tin height
	TONGS_L = 1,            -- tongs length
	TONGS_W = 0.15,         -- tongs width
	TONGS_T = 0.08,         -- tongs thickness
	LINE_TOOL_CELLS = 4,    -- the cooking line's south bay: a crock and seasoning tins, one per cell
	PASS_SLOTS = 12,        -- equal slots along the pass, one tray or bowl stack each
	PASS_BOWL_SLOTS = 2,    -- slots at each end of the pass holding bowl stacks; the rest hold trays
	SHELF_STACKS = 2,       -- plate stacks at the lower wall shelf's south end
	SHELF_CELL = 2,         -- shelf length per plate stack
	LOWER_BOTTLES = 6,      -- bottles on the lower wall shelf after its plate stacks
	UPPER_BOTTLES = 12,     -- bottles along the upper wall shelf
	BOTTLE_R = 0.2,         -- bottle body radius
	BOTTLE_H = 0.65,        -- bottle body height
	NECK_R = 0.08,          -- bottle neck radius
	NECK_H = 0.3,           -- bottle neck height; the whole bottle clears the shelf above
	BUTCHER_TRAYS = 4,      -- stainless trays on each level of the butcher case
	BUTCHER_TRAY_L = 4,     -- butcher tray length along the case
	BUTCHER_TRAY_D = 1.4,   -- butcher tray depth: fits in front of the shelf and on it
	TRAY_T = 0.1,           -- butcher tray thickness
	CUTS_PER_TRAY = 3,      -- meat cuts on each butcher tray
	DECK_W = 3.2,           -- DJ deck: dark body width along the console
	DECK_D = 2.6,           -- deck and mixer depth across the console
	DECK_H = 0.3,           -- deck body height
	PLATTER_R = 1,          -- stainless platter radius on the deck
	PLATTER_T = 0.05,       -- platter thickness
	MIXER_W = 2,            -- mixer width between the decks
	MIXER_H = 0.4,          -- mixer body height
	DECK_GAP = 0.3,         -- between the mixer and each deck
	FADER_L = 1.2,          -- brass fader strip on the mixer, toward the DJ
	FADER_W = 0.15,         -- fader strip width
	FADER_T = 0.04,         -- fader strip thickness
	MENUS = 2,              -- menus in the stack on the host desk
	MENU_L = 1.7,           -- oak-bound menu length
	MENU_W = 1.2,           -- menu width
	MENU_T = 0.06,          -- menu thickness
	MENU_YAW = 8,           -- degrees: every other menu turned this much, so the stack reads as loose
	-- lower-floor fit-out (phase 4): booths, armchairs, coves, swing doors, ECLIPSE strips, bar props
	BOOTH_BACK_H = 4.5,     -- booth back top above the booth's floor: just above a seated R15's head (seat top
	                        -- + 1.2, head top about + 3.3); README section 12 asks for high backs downstairs
	CLUB_BACK_H = 3.6,      -- UMBRA club chair back top above the floor: below a seated R15's chin (SEAT_Z + 2.73)
	CLUB_SEAT_D = 2,        -- club chair Seat depth against its back (a plain cushion in front): the avatar sits deep
	COVE_DROP = 1,          -- HWA ceiling cove: its ledge's underside below the ceiling; the lip rises half of it
	COVE_D = 1.5,           -- cove depth out from the wall face: room for the glow strip hidden behind the lip
	SWING_TIME = 1,         -- seconds: one swing of a swing door (Build.DoorSwing), snappier than TWEEN_TIME
	AUTO_CLOSE = 4,         -- seconds a swing door stays open after the last character has left its reach
	STRIP_STEP = 0.08,      -- seconds: ECLIPSE strip chase, from one strip to the next (Build.StripMotion)
	STRIP_STROBE = 0.06,    -- seconds: strobe, all strips on for this long, then off for as long
	STRIP_PULSE = 1.6,      -- seconds: pulse, one breath of all strips from lit to dim and back
	STRIP_MODE = 8,         -- seconds each mode (chase, strobe, pulse) runs before the next
	STRIP_DIM = 0.85,       -- Transparency of a strip that is not lit: dim, not dark, so the pattern stays legible
	STRIP_PEAK_FALL = 0.5,  -- fraction per second the music's running peak falls: the beat scale adapts within seconds
	STRIP_QUIET = 0.0001,   -- music level (RmsLevel) under which the strips run at full brightness: no music playing
	BACK_BAR_BOTTLES = 10,  -- bottles along each back-bar level: its cabinet top and every shelf with a shelf above
	BAR_TOOL_SETS = 3,      -- shaker-and-tongs pairs along the glass bar's counter
	SHAKER_R = 0.25,        -- cocktail shaker: stainless body radius
	SHAKER_H = 0.6,         -- body height
	SHAKER_CAP_R = 0.17,    -- cap radius: narrower than the body, so the shaker reads
	SHAKER_CAP_H = 0.2,     -- cap height
	TUMBLER_R = 0.2,        -- glass tumbler radius
	TUMBLER_H = 0.35,       -- tumbler height
	TRENCH_SLICES = 8,      -- meat slices spread along the communal trench's grate, beef and pork in turn
	BOOKS = 7,              -- books in a run on each bookcase level, from alternate ends
	BOOK_W = 0.3,           -- book thickness along the shelf
	BOOK_D = 0.8,           -- book depth into the shelf: inside the shelf's depth in front of the back panel
	BOOK_H = 1.3,           -- tallest book's height: clears the shelf above
	BOOK_DROP = 0.15,       -- each next book in a cycle of BOOK_SIZES this much shorter
	BOOK_SIZES = 3,
	-- UMBRA (U1-U9): ceiling, chandeliers, walls, rugs, plants
	UMBRA_SOFFIT_DROP = 2,  -- UMBRA's lowered bulkhead round its walls: depth below the ceiling
	UMBRA_SOFFIT_W = 4,     -- bulkhead width out from the walls
	COFFER_D = 1,           -- coffer beam depth below the ceiling
	CHANDELIER_Z = 11,      -- chandelier bottom above the floor: clear of a jump from a table top
	CHANDELIER_DROPS = 8,   -- drops in the outer ring
	CHANDELIER_INNER_DROPS = 4, -- drops in the inner ring
	DROP_R = 0.12,          -- crystal drop radius
	DROP_L = 1.6,           -- inner drops' length; the outer ones are DROP_STEP or twice it shorter, in turn
	DROP_STEP = 0.4,
	CHANDELIER_FRAME_T = 0.15, -- gold frame plate the drops hang from: thickness
	CHANDELIER_CORE_R = 0.5, -- hidden glow core inside the inner ring: radius (its length half DROP_L)
	CANOPY_R = 0.5,         -- gold ceiling canopy radius
	CANOPY_T = 0.15,        -- canopy thickness
	PILASTER_STEP = 8,      -- UMBRA wall pilasters: about this far apart
	PILASTER_W = 1,         -- pilaster width along the wall
	PILASTER_D = 0.4,       -- pilaster depth off the wall
	SCONCE_Z = 7,           -- wall sconce centre above the floor, between the pilasters
	SCONCE_W = 0.6,         -- sconce gold backplate width
	SCONCE_H = 1,           -- backplate height
	SCONCE_T = 0.1,         -- backplate thickness
	SCONCE_SHADE = 0.5,     -- glow shade side
	SCONCE_SHADE_H = 0.6,   -- glow shade height
	BACKLIT_GAP = 0.5,      -- backlit panel: above the seat back, and in from the ends of its bay
	BACKLIT_H = 4,          -- backlit panel height
	RUG_MARGIN = 1,         -- rug beyond its cluster's farthest seat edge (dist + CLUB_CHAIR_HALF)
	RUG_T = 0.03,           -- one inlay layer's thickness
	RUG_BAND = 0.8,         -- cream band width
	RUG_LINE = 0.15,        -- gold inlay line width
	RUG_LOZENGE = 4,        -- centred lozenge's side
	RUG_TIP = 0.6,          -- gold square on each tip of the lozenge, and in each corner of the band
	UMBRA_POT_H = 2,        -- potted tree (Plan.UMBRA_PLANTS, UMBRA_POT square): pot height
	UMBRA_TREE_H = 8,       -- stems' height above the pot: the foliage stays under the bulkhead
	UMBRA_TREE_SEED = 2064, -- the trees grow from seeds UMBRA_TREE_SEED + 1, + 2
	-- a slim, upright tree, so its canopy stays within about a stud of its trunk, clear of the glass
	-- mullions, the bar-lounge wall and the booths beside the pots, and its foliage above head height
	UMBRA_TREE_LEAN = 2,    -- degrees
	UMBRA_TREE_KINK = 2,    -- degrees
	UMBRA_TREE_BRANCH = 12, -- degrees
	UMBRA_TREE_BRANCH_LEN = 0.35, -- branch length as a fraction of its stem segment
	UMBRA_FOLIAGE = 1.2,    -- foliage cube side on every tip
	-- temporary slice bounds
	BOUND_T = 0.5,          -- invisible bound wall thickness
	SPAWN = 6,              -- spawn pad side
}
-- Mullion, jamb, sill, head and panel frame depth: twice the glass.
Kit.Detail.MULLION_D = 2 * Kit.Detail.GLASS_T
-- Terrace vent's brass strip: a line as deep as the other brass lines, so the black vent dominates.
Kit.Detail.VENT_BRASS = Kit.Detail.BRASS_LINE_D
-- Counter front set-back behind the footprint on a door face: a door panel and its handle in front of it.
Kit.Detail.FRONT_SET = Kit.Detail.DOOR_T + Kit.Detail.HANDLE_D
-- Bar stools: a chunky post (README section 8), half a table pedestal.
Kit.Detail.STOOL_POST = Plan.PEDESTAL_W / 2
-- Stool base plate side: the seat less BASE_INSET each side, so the stool stands as wide as it sits.
Kit.Detail.STOOL_BASE = 2 * (Plan.STOOL_HALF - Kit.Detail.BASE_INSET)
-- Stool base plate thickness: as the standing tables' base plates.
Kit.Detail.STOOL_BASE_T = Kit.Detail.STAND_BASE_T
-- Bar foot rail section: a bar as thick as a hood rod.
Kit.Detail.FOOT_RAIL = Kit.Detail.ROD
-- Foot rail centre out from a bar counter's front: half way to the stools' front edges.
Kit.Detail.FOOT_RAIL_SET = (Plan.BAR_STOOL_SET - Plan.STOOL_HALF) / 2
-- Cove ledge and lip thickness: boards as thick as the wall shelves.
Kit.Detail.COVE_T = Kit.Detail.WALL_SHELF_T
-- Chandelier outer ring radius: its frame plate (the ring plus a drop) reaches UMBRA_CHANDELIER_CLEAR
-- less half a coffer beam (UMBRA_COFFER_W), the plan's clearance to the nearest beam's centre line.
Kit.Detail.CHANDELIER_R = Plan.UMBRA_CHANDELIER_CLEAR - Plan.UMBRA_COFFER_W / 2 - Kit.Detail.DROP_R
-- Inner ring radius: half the outer's.
Kit.Detail.CHANDELIER_INNER_R = Kit.Detail.CHANDELIER_R / 2

-- Board-formed bands between z0 and z1: a list of {za, zb, tone} with tone +1/-1.
function Kit.bands(z0, z1)
	local n = math.max(1, math.floor((z1 - z0) / Kit.Detail.BAND + 0.5))
	local h = (z1 - z0) / n
	local out = {}
	for i = 0, n - 1 do
		table.insert(out, { z0 + i * h, z0 + (i + 1) * h, (i % 2 == 0) and 1 or -1 })
	end
	return out
end

function Kit.tone(color, step)
	local function c(v)
		return math.clamp(v * 255 + step, 0, 255)
	end
	return rgb(c(color.R), c(color.G), c(color.B))
end

-- Apply a palette finish to a part (a palette entry may carry Transparency and
-- Reflectance). opts: Transparency, Reflectance, CastShadow,
-- CanCollide, decor (CanCollide/CanTouch off for purely decorative pieces), color
-- (override), material (override).
function Kit.finish(p, finish, opts)
	opts = opts or {}
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = opts.material or finish[1]
	p.Color = opts.color or finish[2]
	p.Transparency = opts.Transparency or finish.Transparency or 0
	p.Reflectance = opts.Reflectance or finish.Reflectance or 0
	if opts.CastShadow ~= nil then
		p.CastShadow = opts.CastShadow
	elseif p.Transparency > 0 then
		p.CastShadow = false
	end
	if opts.decor then
		p.CanCollide = false
		p.CanTouch = false
	elseif opts.CanCollide ~= nil then
		p.CanCollide = opts.CanCollide
	end
	return p
end

-- Axis-aligned box from plan extents.
function Kit.box(parent, name, x0, y0, z0, x1, y1, z1, finish, opts)
	local p = Instance.new((opts and opts.className) or "Part")
	p.Name = name
	p.Size = Vector3.new(math.abs(x1 - x0), math.abs(z1 - z0), math.abs(y1 - y0))
	p.CFrame = CFrame.new(Kit.world((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
	Kit.finish(p, finish, opts)
	p.Parent = parent
	return p
end

-- Box by plan centre and size (sx along plan x, sy along plan y, sz vertical),
-- turned by a plan yaw in degrees.
function Kit.boxAt(parent, name, cx, cy, cz, sx, sy, sz, yawDeg, finish, opts)
	local p = Instance.new((opts and opts.className) or "Part")
	p.Name = name
	p.Size = Vector3.new(sx, sz, sy)
	p.CFrame = CFrame.new(Kit.world(cx, cy, cz)) * Kit.yaw(yawDeg or 0)
	Kit.finish(p, finish, opts)
	p.Parent = parent
	return p
end

-- Vertical cylinder centred on plan (cx, cy) from z0 to z1.
function Kit.cylinder(parent, name, cx, cy, z0, z1, r, finish, opts)
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(z1 - z0, 2 * r, 2 * r)
	p.CFrame = CFrame.new(Kit.world(cx, cy, (z0 + z1) / 2)) * CFrame.Angles(0, 0, math.pi / 2)
	Kit.finish(p, finish, opts)
	p.Parent = parent
	return p
end

-- Square-section box `w` thick from plan point (x0, y0, z0) to (x1, y1, z1), its ends square
-- to the segment.
function Kit.segment(parent, name, x0, y0, z0, x1, y1, z1, w, finish, opts)
	local a, b = Kit.world(x0, y0, z0), Kit.world(x1, y1, z1)
	local d = b - a
	-- lookAt needs an up vector off the segment's axis
	local up = (d.X == 0 and d.Z == 0) and Vector3.xAxis or Vector3.yAxis
	local p = Instance.new((opts and opts.className) or "Part")
	p.Name = name
	p.Size = Vector3.new(w, w, d.Magnitude)
	p.CFrame = CFrame.lookAt((a + b) / 2, b, up)
	Kit.finish(p, finish, opts)
	p.Parent = parent
	return p
end

-- base minus each cutter, as a union named `name` in parent, finished like a part
-- (the union keeps base's CFrame). base and the cutters are unparented parts; CSG needs
-- one of them in the DataModel, so base waits in ServerStorage while it is cut.
function Kit.subtract(parent, name, base, cutters, finish, opts)
	base.Parent = game:GetService("ServerStorage")
	local u = base:SubtractAsync(cutters)
	base:Destroy()
	for _, c in cutters do
		c:Destroy()
	end
	u.Name = name
	u.UsePartColor = true
	Kit.finish(u, finish, opts)
	u.Parent = parent
	return u
end

-- The light of fixture type `kind` (Kit.Light) on part, named by its type; face, when given,
-- is the face it shines from.
function Kit.light(part, kind, face)
	local spec = Kit.Light[kind]
	local l = Instance.new(spec.class)
	l.Name = kind
	l.Color = Kit.LightColor
	l.Shadows = true
	for k, v in spec do
		if k ~= "class" then
			l[k] = v
		end
	end
	if face then
		l.Face = face
	end
	l.Parent = part
	return l
end

-- parent.<name> folder, created on demand; a child of that name that is not a Folder is an
-- error (a name clash between a folder and a built piece).
function Kit.folder(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	assert(f:IsA("Folder"), "Kit.folder: " .. f:GetFullName() .. " is a " .. f.ClassName .. ", not a Folder")
	return f
end

-- Chunked building: build into a Model outside the DataModel, then flush(folder)
-- parents it and yields, per the MCP chunking guidance.
function Kit.chunk(name)
	local m = Instance.new("Model")
	m.Name = name
	return m, function(folder)
		m.Parent = folder
		task.wait()
		return m
	end
end

return Kit
