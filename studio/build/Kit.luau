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
	UvViolet = { M.Neon, rgb(118, 64, 232) },           -- ECLIPSE only: the violet/UV accent (the door leak, the wash's violet)
	BlueLed = { M.Neon, rgb(28, 58, 224) },             -- ECLIPSE only: the colour wash's deep blue on the head lenses
	                                                    -- (item 17), as dark as UvViolet so it glows, not whitens
	ClubLeather = { M.Leather, rgb(26, 24, 24) },       -- ECLIPSE seating only: black leather
	-- phase 5c2 (the user, item 7 and item 19; starting values, set at the values test in the place)
	CharcoalWool = { M.Fabric, rgb(62, 60, 58) },      -- HWA lower upholstery: darker than the Charcoal walls, warmer than Hood
	CognacLeather = { M.Leather, rgb(92, 58, 38) },    -- the reading nook's armchairs: a warm cognac against the charcoal
	ExitGreen = { M.Neon, rgb(40, 160, 90) },          -- exit signs only, small and dim: the one exception to no painted accents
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
	ClubDoor = Kit.Palette.Black,             -- the club's door: black inside its LED frame (5c1)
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
	-- ECLIPSE light rig, sound and DJ gear (phase 5c1)
	ClubRigging = Kit.Palette.Hood,           -- black rigging: ceiling and wall plates for the speakers and line arrays
	ClubFixture = Kit.Palette.Hood,           -- moving heads, strobes, speaker cabinets, lasers, haze machines, DJ gear
	ClubMetal = Kit.Palette.Grate,            -- speaker grilles, vents, cooling fins, rigging plates, chains
	ClubCable = Kit.Palette.Stainless,        -- steel: drop and safety cables, jog wheels, knobs, the laptop
	ClubCone = Kit.Palette.Black,             -- woofer cones and surrounds
	ClubLens = Kit.Palette.LedWhite,          -- head and strobe lenses, LED wall panels, fixture displays
	ClubLine = Kit.Palette.LedWhite,          -- thin LED lines: pit nosings, the door frame, the north mullions
	ClubUv = Kit.Palette.UvViolet,            -- the light under the flush door; the head and par lenses in the wash's violet
	ClubBlue = Kit.Palette.BlueLed,           -- the laser lenses (blue only, the user); the head and par lenses in the wash's blue
	ClubPlaque = Kit.Palette.Black,           -- the backlit ECLIPSE plaque by the flush door
	ClubHalo = Kit.Palette.Fin,               -- the halo's dark bronze bands, joint collars and ring clamps
	-- ECLIPSE furniture and dressing (phase 5c1): frames stay ClubFurniture (black)
	ClubSeat = Kit.Palette.ClubLeather,       -- upholstery: stools, banquettes, sofas, booths, the bar's bumper rail
	ClubPiping = Kit.Palette.Hood,            -- welts, piping and tufting buttons: matte black against the leather's sheen
	ClubTrim = Kit.Palette.Brass,             -- brass trim: sabots, footrings, inlay lines, foot rails, kick plate, pulls
	ClubTop = Kit.Palette.PolishedBlack,      -- table, ledge and bar tops: polished black stone, as the pit
	ClubSteel = Kit.Palette.Stainless,        -- the under-bar kit and the beer tower
	ClubIce = Kit.Palette.Crystal,            -- ice in the wells and buckets
	ClubAcoustic = Kit.Palette.Hood,          -- black fabric-wrapped acoustic panels: matte against the Black walls
	ClubMirror = Kit.Palette.Water,           -- the north glass's mirror panels: opaque dark reflective glass, a smoked mirror
	ClubLoungeFloor = Kit.Palette.PolishedBlack, -- the sunken sofa lounge's floor, as the pit's
	-- throw cushions on the lounge sofas (A14, one fabric per zone): the palette's cream fabric, opaque, so the
	-- club's white reads against the black leather
	ClubThrow = { Kit.Palette.Fabric[1], Kit.Palette.Fabric[2] },
	-- HWA lower and UMBRA furniture and dressing (phase 5c2)
	HwaSeat = Kit.Palette.CharcoalWool,       -- HWA upholstery: chairs, stools, lounge chairs, the bench, the bar's bumper
	HwaPiping = Kit.Palette.Hood,             -- welts, piping and tufting buttons on the charcoal wool
	HwaTrim = Kit.Palette.Brass,              -- sabots, collars, footrings, pulls, inlays, bezels
	HwaJoinery = Kit.Palette.Oak,             -- A3 through-tenon ends on walnut
	HwaTop = Kit.Palette.BlackStone,          -- table and bar tops
	HwaThrow = { Kit.Palette.Fabric[1], Kit.Palette.Fabric[2] }, -- A14 throws: the cream fabric, opaque
	HwaMirror = Kit.Palette.Water,            -- the glass bar's back-bar mirrors: opaque, as the bar is glass on three sides
	SaltBrick = Kit.Palette.Pork,             -- the aging cabinet's salt-brick wall: a food tone, no new colour
	UmbraPiping = Kit.Palette.Gold,           -- UMBRA's welts and tufting buttons, gold on the teal
	UmbraThrow = { Kit.Palette.Fabric[1], Kit.Palette.Fabric[2] }, -- A14 throws in UMBRA: the cream fabric, opaque
	UmbraMirror = Kit.Palette.Water,          -- the UMBRA back-bar's mirrors
	NookLeather = Kit.Palette.CognacLeather,  -- the reading nook's two armchairs
	ExitSign = Kit.Palette.ExitGreen,         -- exit signs (item 19)
	-- onggi glaze (item 21): Walnut's colour in the tableware's SmoothPlastic, a dark brown glaze, as ShaftCore composes
	Onggi = { Kit.Palette.Ceramic[1], Kit.Palette.Walnut[2] },
}
-- Book spines on the bookcase shelves, in turn.
Kit.Finish.Books = {
	Kit.Palette.Walnut, Kit.Palette.Bark, Kit.Finish.Upholstery, Kit.Palette.Oxblood, Kit.Palette.Charcoal,
	Kit.Palette.BlackStone,
}
-- ECLIPSE's bottles in mixed glass, in turn (the service back-bar, the speed rails), and the coats at the coat
-- check, in turn.
Kit.Finish.ClubBottles = { Kit.Palette.SojuGlass, Kit.Palette.BrownGlass, Kit.Palette.Crystal }
Kit.Finish.Coats = { Kit.Palette.Charcoal, Kit.Palette.Bark, Kit.Palette.Oxblood, Kit.Palette.BlackStone, Kit.Palette.Hood }
-- The full banchan spread's foods in turn (kimchi, spinach, bean sprouts, braised potato), the sauce trio's sauces
-- (gochujang, ssamjang, sesame oil and salt) and the dolsot's stew: colour from food (section 7).
Kit.Finish.Banchan = { Kit.Palette.Kimchi, Kit.Palette.Greens, Kit.Palette.Ceramic, Kit.Palette.Bark }
Kit.Finish.Sauces = { Kit.Palette.Kimchi, Kit.Palette.Bark, Kit.Palette.Oak }
Kit.Finish.Stew = Kit.Palette.Kimchi

-- One warm colour temperature for every light; the seated hood warms toward the second.
-- Fire is the one exception: grill ember lights.
Kit.LightColor = rgb(255, 196, 140)
Kit.LightColorSeated = rgb(255, 176, 112)
Kit.LightColorEmber = rgb(255, 156, 84)
-- ECLIPSE's white LEDs light in their own colour, the one zone exception (F14).
Kit.LightColorLed = Kit.Palette.LedWhite[2]
-- ECLIPSE's one accent (phase 5c1): violet/UV for the colour wash's violet (item 17) and the door leak; the LED
-- lines, the halo, the corona and the table lights stay white.
Kit.LightColorUv = rgb(140, 80, 255)
-- The colour wash's deep blue (item 17): the club's other wash colour, saturated toward blue as the violet is; the
-- lasers' one colour (the user: blue only).
Kit.LightColorBlue = rgb(24, 64, 255)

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
	RailStrip = { class = "SurfaceLight", Face = Enum.NormalId.Top, Color = Kit.LightColorLed, Brightness = 0.5, Range = 6, Shadows = false },
	Led = { class = "SurfaceLight", Color = Kit.LightColorLed, Brightness = 0.5, Range = 4, Shadows = false },
	BackBarLed = { class = "SurfaceLight", Face = Enum.NormalId.Bottom, Color = Kit.LightColorLed, Brightness = 1, Range = 6, Shadows = false },
	-- ECLIPSE light rig (phase 5c1). A moving head's lens is a cylinder whose axis (local X) points out of
	-- the lens, so its Right face shines along the beam. Brightness as a grill hood's pool, the brightest
	-- pools in the club; Range 60, the engine's cap, so a head on the halo (HALO_Z) reaches the pit floor at
	-- any tilt and the VIP ledge's middle from the halo's south half (the corona's 16 stops above the pit
	-- floor); a narrow Angle gives tight pools. Shadows on (the user), so the pools cut round people. These are a
	-- head's burst state: at rest Build.ClubRig opens it to WASH_ANGLE, WASH_RANGE and WASH_LEVEL (item 17).
	ClubHead = { class = "SpotLight", Face = Enum.NormalId.Right, Color = Kit.LightColorLed, Brightness = 3, Range = 60,
		Angle = 20 },
	-- strobes fire straight down: Range 20 reaches the pit floor (-2) from under the halo with margin;
	-- bright, as it is lit only for a flash; no shadows (the user)
	ClubStrobe = { class = "SurfaceLight", Face = Enum.NormalId.Bottom, Color = Kit.LightColorLed, Brightness = 4,
		Range = 20, Shadows = false },
	-- the LED wall behind the DJ washes the DJ and the pit's east end (the wall to the pit's east rim is
	-- about 22); as bright as a corona light at full; the face is the one toward the room; no shadows (the user)
	ClubLedWall = { class = "SurfaceLight", Color = Kit.LightColorLed, Brightness = 1, Range = 24, Shadows = false },
	-- violet light under the flush door: a small pool on the HWA floor in front of it (the face is the one
	-- toward HWA), dim like an accent; no shadows
	ClubDoorLeak = { class = "SurfaceLight", Color = Kit.LightColorUv, Brightness = 1, Range = 6, Angle = 120,
		Shadows = false },
	-- the vestibule's photo wall: its halo lights a guest at the floor mark (PHOTO_MARK_SET out) and the wall's
	-- face, as bright as a corona light at full; the face is the one toward the room; no shadows (a backlit sign)
	ClubPhoto = { class = "SurfaceLight", Color = Kit.LightColorLed, Brightness = 1, Range = 8, Shadows = false },
	-- the corona's 8 lights (Plan.CORONA_LIGHTS) on hidden carriers just under its oval, shining down, their Range
	-- stopping above the pit floor; at full here, Build.ClubRig scales them by CORONA_GLOW and the halo's glow;
	-- shadows on (the user)
	Corona = { class = "SurfaceLight", Face = Enum.NormalId.Bottom, Color = Kit.LightColorLed, Brightness = 1, Range = 16 },
	-- the colour wash's par cans (item 17; Plan.WASH_PARS) under the halo's outer ring, shining straight down
	-- (the lens's Right face, as a head's) into the pit in the wash's colour: a wide soft rim from above on the dancers;
	-- dim (half the Play test's "stronger" 2, the user's "in between"); Range 18 reaches the pit floor from the halo;
	-- built in LightColorUv, Build.ClubRig colours and breathes them; no shadows (the user's in-between pick)
	ClubPar = { class = "SpotLight", Face = Enum.NormalId.Right, Color = Kit.LightColorUv, Brightness = 1, Range = 18,
		Angle = 90, Shadows = false },
	-- HWA lower's hidden downlights (item 5; starting values, set at the values test in the place): a lit square
	-- recessed in a black ring. From Z_LOWER_CEIL a Range of 20 reaches the floor with margin, and the 60 degree cone
	-- pools about 9 in radius on the floor: one lounge group, or 12 of the counter. A third of a hood's brightness,
	-- so the hoods, the trench and the lamps stay the brightest points. Shadows on over the seating.
	HwaDown = { class = "SurfaceLight", Face = Enum.NormalId.Bottom, Brightness = 1, Range = 20, Angle = 60 },
	-- the walkways' downlights: half as bright, no shadows (no furniture under them)
	HwaWalkDown = { class = "SurfaceLight", Face = Enum.NormalId.Bottom, Brightness = 0.5, Range = 20, Angle = 60,
		Shadows = false },
	-- the picture light over the UMBRA bookcase door's HWA face (item 9): a small accent down the shelves, no shadows
	PictureLight = { class = "SpotLight", Face = Enum.NormalId.Bottom, Brightness = 1, Range = 4, Angle = 60,
		Shadows = false },
	-- UMBRA's fireplace (F3): an ember light's colour and brightness with the reach of a room; shadows on, so the
	-- firelight throws the furniture's shadows (the client motion script flickers it)
	Fireplace = { class = "PointLight", Color = Kit.LightColorEmber, Brightness = 1.2, Range = 10 },
}

-- The shared client motion script (Build.Ambient, item 19.4; README section 13): its CollectionService tags and its
-- values, which Build sets as attributes on the script's parent. Slow and small. Starting values, confirmed in Play.
Kit.Motion = {
	FlickerTag = "AmbientFlicker",  -- fire lights and embers that flicker
	FanTag = "AmbientFan",          -- ceiling fans' Blades models, turning about their Pivot attribute
	SwayTag = "AmbientSway",        -- tree canopies that sway
	SteamTag = "AmbientSteam",      -- stone-pot steam ParticleEmitters
	FlickerMin = 0.7,               -- a flickering light's brightness falls to this fraction of its rest value at most
	FlickerRate = 6,                -- noise steps a second: a slow fire's flicker, never a strobe
	FanSpeed = 45,                  -- degrees a second: a slow wicker fan, one turn in 8 s
	SwayAngle = 2,                  -- degrees a canopy leans either way
	SwayPeriod = 7,                 -- seconds: one sway and back
	SteamRate = 2,                  -- puffs a second from a stone pot
	SteamLife = 2.5,                -- seconds each puff lives
	SteamSpeed = 0.4,               -- studs a second it rises
	SteamSize = 0.6,                -- a puff's size
	SteamTransparency = 0.85,       -- faint
	Range = 120,                    -- studs from the camera within which the script moves anything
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
	Sizzle = { id = 9114542867, name = "Fry Or Sizzle 1 (PSE)", why = "the grill tables: the first sizzle loop",
		volume = 0.3 },
	Wind = { id = 9114057128, name = "Desert Wind Whistley Light Gusts 2 (PSE)", why = "wind in the open portal",
		volume = 0.4 },
	Leaves = { id = 9116248034, name = "Leaf Movement 3 (PSE)", why = "the portal garden's trees; no birds at 600 m",
		volume = 0.3 },
	MusicLower = { id = 110831173378858, name = "Moonlight Lounge (DistroKid)",
		why = "deeper, slower music on the lower floor; Dalbit is moonlight", volume = 0.35 },
	BarWalla = { id = 9112746607, name = "Bar Walla Los Angeles 1 (PSE)",
		why = "HWA's walla: a small crowd at a bar with glass and ice, low so the talk stays a murmur", volume = 0.15 },
	MusicEclipse = { id = 132406979286759, name = "Modern Techno Instrumental Mix (DistroKid)",
		why = "the club's set: the longest techno candidate, so the fewest repeats", volume = 0.8 },
	MusicUmbra = { id = 92315202227466, name = "Blue Hour Jazz (DistroKid)", why = "low, close jazz in the speakeasy at dusk",
		volume = 0.3 },
	UmbraTone = { id = 9125446543, name = "Deep AC Hum 1 (PSE)", why = "UMBRA's low room tone", volume = 0.15 },

	-- playlist tracks (DECISIONS 5d-10), each at its zone's in-use track's volume; the user's Play review is the
	-- audition
	DjSmoothHorizon = { id = 129946272187651, name = "Smooth Horizon (DistroKid, Aura Veraz)",
		why = "the hall DJ: the in-use track's deep-house lounge family, smooth", volume = 0.5 },
	DjAfterhours = { id = 136675939357510, name = "Afterhours Vibe (DistroKid, Aura Veraz)",
		why = "the hall DJ: the same album, an after-hours tone for the evening", volume = 0.5 },
	DjSerenityBay = { id = 102043756780351, name = "Serenity Bay (DistroKid, Chillout Lounge Music)",
		why = "the hall DJ: over four minutes of lounge house, so few changes", volume = 0.5 },
	DjHouseInTheSky = { id = 1835490471, name = "House In The Sky (APM, After In Paris)",
		why = "the hall DJ: an APM nu-jazz house cue (a Roblox-held catalogue) named for a tower in the sky",
		volume = 0.5 },
	DiningQuietJazz = { id = 122197983100024, name = "Quiet Jazz for Restaurant Nights (DistroKid, ARVO Ambient Field)",
		why = "the dining zones: quiet restaurant jazz, over four minutes", volume = 0.3 },
	DiningTableForTwo = { id = 134524664210033, name = "Table for Two (DistroKid, ARVO Ambient Field)",
		why = "the dining zones: the same restaurant-jazz album", volume = 0.3 },
	DiningNearTheWindow = { id = 138384476501129, name = "Background Jazz Near the Window (DistroKid, ARVO Ambient Field)",
		why = "the dining zones: the same album; tables by the glass", volume = 0.3 },
	DiningWaiting = { id = 1837629598, name = "Waiting (APM, Richard Brown)",
		why = "the dining zones: an APM minimal ambient cue, the quiet future among the jazz", volume = 0.3 },
	HwaMoonlightRomance = { id = 80000517899797, name = "Moonlight Lounge Romance (DistroKid, Lounge Music Serenity)",
		why = "the lower floor: slow late-night lounge; Dalbit is moonlight", volume = 0.35 },
	HwaMoonlightWhisper = { id = 80001685221451, name = "Moonlight Whisper Lounge (DistroKid, Diana Jonews)",
		why = "the lower floor: the longest slow lounge track (5.9 min)", volume = 0.35 },
	HwaPlaceWithoutTime = { id = 119722312754654, name = "A Place Without Time (DistroKid, Nym.o)",
		why = "the lower floor: downtempo electronica, deep and slow, more future than jazz", volume = 0.35 },
	EclipseDarkTechno = { id = 81363891323914, name = "Dark Techno (DistroKid, Oro Loco)",
		why = "the club's set: the in-use track's album, six minutes of dark techno", volume = 0.8 },
	EclipseDarkHouse = { id = 130686419149176, name = "Club Music 2026 Dark House (DistroKid, Oro Loco)",
		why = "the club's set: the same album, five minutes of dark house", volume = 0.8 },
	EclipseTechnoPulse = { id = 80225919436233, name = "Deep House Techno Pulse (DistroKid, Deep House Sanctuary)",
		why = "the club's set: five minutes of deep house techno", volume = 0.8 },
	EclipseMinimalTechno = { id = 95955214052101, name = "Deep Focus Futuristic Minimal Techno (DistroKid, Love Sleep Repeat)",
		why = "the club's set: futuristic, restrained minimal techno", volume = 0.8 },
	UmbraEmptyJazzBar = { id = 135265275902947, name = "Empty Jazz Bar (DistroKid, NOIR TOM JAZZ)",
		why = "the speakeasy: the in-use track's album, low sax", volume = 0.3 },
	UmbraPianoBarJazz = { id = 1841984324, name = "Piano Bar Jazz (b) (APM, KPM Main Series)",
		why = "the speakeasy: APM smooth piano-bar jazz, nearly four minutes", volume = 0.3 },
	UmbraSeatNearStage = { id = 123478785061928, name = "A Seat Near the Stage (DistroKid, NY Piano Lounge)",
		why = "the speakeasy: a late-night piano trio", volume = 0.3 },

	-- the grill tables' second and third sizzle loops (DECISIONS 5d-11), at the first's volume
	Sizzle2 = { id = 9114542880, name = "Fry Or Sizzle 2 (PSE)",
		why = "the grill tables: the second sizzle loop, the same session as the first, 32 s", volume = 0.3 },
	Sizzle3 = { id = 93132518920784, name = "Frying Halloumi Cheese (DistroKid, Human Sound Recorder)",
		why = "the grill tables: the third sizzle loop, 72 s; the only other long pan sizzle in the library "
			.. "(not auditioned: the user's Play review decides)", volume = 0.3 },
	-- the walla beds (DECISIONS 5d-11); HWA's is BarWalla above
	WallaDining = { id = 9112862817, name = "Restaurant Ambience 4 (PSE)",
		why = "the dining zones' murmur: distant silverware and glass, a 61 s loop", volume = 0.2 },
	WallaUmbra = { id = 9112832954, name = "Murmur Walla 1 (PSE)",
		why = "the speakeasy's murmur: a small group, subdued, a 56 s loop", volume = 0.12 },
	-- the city at the portal (DECISIONS 5d-12); lowpass: an AudioFilter's cut-off (Hz) after the player
	Traffic = { id = 9112798079, name = "Japanese Traffic 3 (PSE)",
		why = "far traffic at the portal's open ends: a hotel's 5th-floor recording, the highest in the library, "
			.. "low-passed to read as 600 m down", volume = 0.35, lowpass = 700 },
	Gusts = { id = 9113286969, name = "Barstow Wind Light Blustery Low Howl 2 (PSE)",
		why = "gusts at the portal's open ends, lower than the portal's whistling wind", volume = 0.3 },
	TaxiHum = { id = 9125548429, name = "Energy Pass Bys Slow Buzzing Synth Drone Hum (PSE, 27 s)",
		why = "an air taxi's hover hum: a soft synth drone, quiet future", volume = 0.5 },
	TaxiHumAlt = { id = 9125548393, name = "Energy Pass Bys Slow Buzzing Synth Drone Hum (PSE, 28 s)",
		why = "the same hum's other take, on every other craft so neighbouring craft don't play one loop", volume = 0.5 },
	-- the small sounds (DECISIONS 5d-17): one-shots
	FlushOpen = { id = 9119569390, name = "Stairwell Door 1 (PSE)",
		why = "the ECLIPSE flush door opening: a heavy metal door and its latch", volume = 0.5 },
	FlushClose = { id = 9114153594, name = "Door Slams 8 (PSE)",
		why = "the ECLIPSE flush door closing: the heavy thud and latch", volume = 0.5 },
	BookcaseOpen = { id = 9114135682, name = "Door Creak 1 (PSE)",
		why = "UMBRA's bookcase doors opening: a short wood creak (2.3 s)", volume = 0.4 },
	BookcaseClose = { id = 9120838740, name = "Wood Door Creak Squeak 1 (PSE)",
		why = "UMBRA's bookcase doors closing: a wood creak and squeak", volume = 0.4 },
	LiftDing = { id = 9114302479, name = "Elevator Bell Synth Chimes 11 (PSE)",
		why = "a lift arriving in the lift lobby: a pure synth chime, no door noise (the lifts are scenery)",
		volume = 0.4 },
	ChairScrape1 = { id = 9113776616, name = "Chair Scrape 1 (PSE)", why = "a chair pushed on a hard floor as someone sits",
		volume = 0.4 },
	ChairScrape3 = { id = 9113776775, name = "Chair Scrape 3 (PSE)", why = "the scrape's variant, so sitting doesn't repeat",
		volume = 0.4 },
	KitchenPanRattle = { id = 9125720578, name = "Pan Rattle Movement On Stove Placing On Off (PSE)",
		why = "kitchen bustle: a pan set on the range", volume = 0.35 },
	KitchenPanScrape = { id = 9114542854, name = "Fry Pan Scrape Stove 1 (PSE)", why = "kitchen bustle: a pan scraped",
		volume = 0.35 },
	KitchenPlate = { id = 9117654146, name = "Plate China Or Ceramic 1 (PSE)", why = "kitchen bustle: a plate set down",
		volume = 0.35 },
	KitchenPlates = { id = 9117656067, name = "Plates Moving Dishes 1 (PSE)",
		why = "kitchen bustle: plates and utensils moved (7 s)", volume = 0.3 },
	KitchenPots = { id = 9117857275, name = "Pots And Pans 2 (PSE)", why = "kitchen bustle: a muffled pots-and-pans clatter",
		volume = 0.25 },
	-- UMBRA's fire and gramophone (DECISIONS 5d-17): loops
	Fire = { id = 9112780193, name = "Fireplace Constant Burning Flame 1 (PSE)",
		why = "UMBRA's fireplace: a crackly constant flame, a 36 s loop", volume = 0.35 },
	Record = { id = 1847366261, name = "Shellac Record Noise (APM)",
		why = "UMBRA's gramophone under the jazz: 78 rpm surface noise, a gramophone's own records, 92 s "
			.. "(not auditioned)", volume = 0.15 },
	-- rain (DECISIONS 5d-15): loops; the lower floor's a quieter recording at a lower volume
	RainGlass = { id = 9112856881, name = "Rain On Window 1 (PSE)",
		why = "rain on the main floor's glass and into the portal: medium-heavy rain on a window", volume = 0.4 },
	RainLower = { id = 9112858540, name = "Rain Through Nearly Closed Window 1 (PSE)",
		why = "rain heard on the lower floor: distant and constant, quieter than the main floor's", volume = 0.2 },
}
-- The walla (DECISIONS 5d-11, agreed with 6a): per walla zone of Kit.Sound.Zones, the asset of its murmur bed, which
-- runs through its own fader. 6a sets the number attribute `attribute` (0..1, from the zone's seated count) on the
-- zone's Sound_<zone>; the server (ServerScriptService.DalbitSound) eases the fader over `ease` seconds to floor +
-- level * (full - floor). Unset is the floor: an empty room still murmurs a little.
Kit.Sound.Walla = {
	attribute = "WallaLevel",
	zones = { Dining = "WallaDining", Hwa = "BarWalla", Umbra = "WallaUmbra" },
	floor = 0.35,
	full = 1,
	ease = 3,     -- seconds: a room fills or empties gradually, never in a step
}
-- BarWalla was tuned (phase 5b) at its volume above as an always-on bed; as HWA's walla its empty-room floor keeps
-- that level, so a full HWA is louder than today and an empty one sounds as it did
Kit.Sound.Assets.BarWalla.volume /= Kit.Sound.Walla.floor
-- Zones: the assets each zone's emitters play, and the emitters' roll-off: full volume within near
-- studs, silent beyond far, falling by `mode` (InverseTapered: quickly near the source, the usual
-- choice; Linear: evenly). Build places the emitters at the zone's plan points. Options:
--   faded    sounds that run through their own AudioFader (named <key>Fader), each with its built volume; the server
--            sets them (the walla, the rain and the portal's wind in the rain)
--   oneShot  its players neither loop nor play on their own; the server plays one now and then: every {min, max}
--            seconds at random, or (voices) on a cue
--   voices   instead of plan points: this many carriers, each with its own players, which the server moves to where
--            the sound happens (the chair scrape, to the Seat)
--   muffle   ECLIPSE's set: see Kit.Sound.Muffle
-- An asset's `lowpass` puts an AudioFilter of type lowpassFilter at that cut-off (Hz) after its player.
local TAPERED, LINEAR = Enum.DistanceAttenuationMode.InverseTapered, Enum.DistanceAttenuationMode.Linear
Kit.Sound.lowpassFilter = Enum.AudioFilterType.Lowpass24dB -- a moderate slope: distance, not a wall
local WALLA = Kit.Sound.Walla
Kit.Sound.Zones = {
	Lobby = { sounds = { "LobbyHum" }, mode = TAPERED, near = 4, far = 30 },
	Water = { sounds = { "Water" }, mode = TAPERED, near = 4, far = 40 },
	-- the hall DJ carries through the main floor's interior (the user), fading evenly
	Dj = { sounds = { "MusicDj" }, mode = LINEAR, near = 20, far = 180 },
	-- the grill tables' sizzle is each table's own (Kit.Sound.Sizzle)
	Dining = { sounds = { "MusicDining", WALLA.zones.Dining }, faded = { [WALLA.zones.Dining] = WALLA.floor },
		mode = TAPERED, near = 10, far = 60 },
	-- the wind rises in the rain (Kit.Sound.Rain), so it runs through a fader at 1 when dry
	Portal = { sounds = { "Wind", "Leaves" }, faded = { Wind = 1 }, mode = TAPERED, near = 10, far = 80 },
	-- the city at the portal's open ends (DECISIONS 5d-12): far traffic and gusts
	City = { sounds = { "Traffic", "Gusts" }, mode = TAPERED, near = 10, far = 60 },
	-- BarWalla is HWA's walla, so the bar sounds rise with HWA's seated count
	Hwa = { sounds = { "MusicLower", WALLA.zones.Hwa }, faded = { [WALLA.zones.Hwa] = WALLA.floor },
		mode = TAPERED, near = 10, far = 60 },
	-- speakers throughout the club, so it sounds about the same anywhere in it (the user; measured
	-- within about 4 dB); muffle: through a fader and low-pass filter that ClubMuffle sets on each
	-- client
	Eclipse = { sounds = { "MusicEclipse" }, mode = TAPERED, near = 35, far = 80, muffle = true },
	Umbra = { sounds = { "MusicUmbra", "UmbraTone", WALLA.zones.Umbra }, faded = { [WALLA.zones.Umbra] = WALLA.floor },
		mode = TAPERED, near = 6, far = 40 },
	-- UMBRA's fireplace and gramophone, heard only close (DECISIONS 5d-17)
	Fire = { sounds = { "Fire" }, mode = TAPERED, near = 3, far = 25 },
	Record = { sounds = { "Record" }, mode = TAPERED, near = 2, far = 12 },
	-- rain (DECISIONS 5d-15): on the main floor's glass and in the portal, and quieter on the lower floor; dry (0)
	-- as built, raised by the server from the rain schedule (Kit.Sound.Rain)
	Rain = { sounds = { "RainGlass" }, faded = { RainGlass = 0 }, mode = TAPERED, near = 10, far = 60 },
	RainLower = { sounds = { "RainLower" }, faded = { RainLower = 0 }, mode = TAPERED, near = 10, far = 50 },
	-- a lift arriving now and then in the lift lobby, on both floors (one floor can't hear the other's)
	Lift = { sounds = { "LiftDing" }, oneShot = true, every = { 30, 90 }, mode = TAPERED, near = 4, far = 30 },
	-- kitchen bustle from single pot, pan and plate sounds (the library's "Restaurant Kitchen" beds are mislabelled
	-- surgery-lab ambience)
	Kitchen = {
		sounds = { "KitchenPanRattle", "KitchenPanScrape", "KitchenPlate", "KitchenPlates", "KitchenPots" },
		oneShot = true, every = { 1.5, 6 }, mode = TAPERED, near = 4, far = 35,
	},
	-- a chair scrape wherever anyone sits (any Seat): enough voices for a table sitting down together
	Scrape = { sounds = { "ChairScrape1", "ChairScrape3" }, oneShot = true, voices = 4, mode = TAPERED, near = 3,
		far = 25 },
}
-- Each grill table's sizzle (DECISIONS 5d-11): an emitter at the table's grill with its own fader, wired to one of
-- the floor's `loops` (one player per loop per floor), dealt so that the nearest tables play different loops (one
-- loop on many nearby emitters phases). The fader is `rest` while the table is empty and `seated` while anyone sits
-- there (SeatResponse eases it with the hood).
Kit.Sound.Sizzle = {
	loops = { "Sizzle", "Sizzle2", "Sizzle3" },
	mode = TAPERED,
	near = 3,
	far = 18,
	rest = 0.35,
	seated = 1,
}
-- The name of the sizzle carrier of the grill centred on plan (x, y) on the floor zFloor: Systems.Sound names it so,
-- and the table's seating response finds its fader by it (the table model's Sizzle attribute).
function Kit.Sound.sizzleName(x, y, zFloor)
	return "Sizzle_" .. x .. "_" .. y .. "_" .. zFloor
end
-- The rain (DECISIONS 5d-15): the server reads the rain level (0..1) from the sky's schedule
-- (ReplicatedStorage.DalbitSky.RainLevel on ReplicatedStorage.SkySync) every `interval` seconds and sets each rain
-- fader (zone -> sound) to it, and the portal's wind fader to 1 + level * windLift (the wind stronger in the rain).
Kit.Sound.Rain = {
	faders = { Rain = "RainGlass", RainLower = "RainLower" },
	wind = { Portal = "Wind" },
	windLift = 0.5,
	interval = 0.5,   -- seconds; a shower fades in over minutes, so each step is too small to hear
}
-- Door sounds (DECISIONS 5d-17), by kind of swing door (Walls.swing): the assets DoorSwing plays as it opens and as
-- it closes, from an emitter on the leaf.
Kit.Sound.Doors = {
	Flush = { open = "FlushOpen", close = "FlushClose" },
	Bookcase = { open = "BookcaseOpen", close = "BookcaseClose" },
	mode = TAPERED,
	near = 4,
	far = 30,
}
-- An air taxi's hum (DECISIONS 5d-12), added to each craft on the client by TaxiMotion (Context.taxis writes these as
-- attributes on the Taxis model): the craft take `sounds` in turn.
Kit.Sound.TaxiHum = {
	sounds = { "TaxiHum", "TaxiHumAlt" },
	mode = TAPERED,
	near = 40,    -- a craft is 24 long: full volume within a couple of lengths
	far = 500,    -- the routes keep 300 from the plate (context_plan.py TAXI_CLEAR): heard from the nearer legs
}
-- Footsteps (DECISIONS 5d-9): Roblox's own footstep (RbxCharacterSounds' Running), varied by the material under each
-- character (Humanoid.FloorMaterial) by a client script (ReplicatedStorage.DalbitSound.Footsteps). Groups: a volume
-- and a playback speed (pitch with it) as multiples of the engine's own, and the Enum.Material names in the group;
-- any other material keeps the engine's. Npc: a model tagged npcTag (6a's NPCs) has no RbxCharacterSounds, so it
-- gets its own running sound from the engine's footstep file, at RbxCharacterSounds' Running volume, speed and
-- roll-off, played while it moves faster than `moving` (RbxCharacterSounds' own threshold).
Kit.Sound.Footsteps = {
	interval = 0.1,   -- seconds between checks of each character's floor: a stride is about 0.3 s
	probe = 2.5,      -- studs a ray reaches below HipHeight and the root's half height for the floor when FloorMaterial
	                  -- reads Air: an R6's 2-stud legs (its HipHeight is 0) and a step
	npcTag = "DalbitNpc",
	Groups = {
		-- stone, slate and marble: crisp
		Crisp = { volume = 1, speed = 1.1, materials = { "Slate", "Marble", "Limestone", "Concrete", "Granite",
			"Basalt", "Pavement", "Cobblestone", "Brick", "Sandstone", "Rock", "CeramicTiles", "Glass" } },
		-- wood: lower and warmer
		Wood = { volume = 0.9, speed = 0.85, materials = { "Wood", "WoodPlanks" } },
		-- fabric: soft and quiet
		Soft = { volume = 0.35, speed = 0.8, materials = { "Fabric", "Carpet", "Leather", "Rubber" } },
		-- grass: dull
		Grass = { volume = 0.6, speed = 0.7, materials = { "Grass", "LeafyGrass", "Ground", "Mud", "Sand" } },
		-- metal: ringing
		Metal = { volume = 1.1, speed = 1.25, materials = { "Metal", "DiamondPlate", "CorrodedMetal", "Foil" } },
	},
	Npc = {
		asset = "rbxasset://sounds/action_footsteps_plastic.mp3", -- the engine's footstep file, not an upload
		volume = 0.65,   -- RbxCharacterSounds' Running (the engine's PlayerScripts), so an NPC steps like a player
		speed = 1.85,
		mode = TAPERED,  -- RbxCharacterSounds' emitter falls as 5 / distance from 5 to 150: an inverse roll-off
		near = 5,
		far = 150,
		moving = 0.5,    -- studs a second
	},
}
-- ECLIPSE's set heard through its doors (ClubMuffle): low-pass cut-off (Hz) and volume, inside the
-- club (with the vestibule), outside on the lower floor with the flush door open, and with it
-- closed. Above: the listener is over the lower ceiling (the main floor, the portal, the stair's
-- upper flight), where the slab stands between it and the club; the set is off there.
-- bass: the volume of the set's second path (DECISIONS 5d-12), its bass alone, low-passed hard (Bass) to emitters in
-- HWA and UMBRA, so the beat is felt there beyond the doors' reach: off in the club (its own speakers carry it) and
-- above it, a little lower with a door open (the main path carries more of it then).
Kit.Sound.Muffle = {
	filter = Enum.AudioFilterType.Lowpass24dB,
	Inside = { frequency = 20000, volume = 1, bass = 0 },
	Open = { frequency = 2500, volume = 0.8, bass = 0.35 },
	Closed = { frequency = 400, volume = 0.35, bass = 0.5 },
	interval = 0.2, -- seconds between checks of the listener's place and the door
	Bass = {
		filter = Enum.AudioFilterType.Lowpass24dB, -- the slope the place already runs; at 120 Hz the kick and bass only
		frequency = 120,
		mode = TAPERED,
		near = 10,
		far = 45,
	},
}
-- silent, so its cut-off doesn't matter: it keeps Closed's, so the filter doesn't sweep on the way up
Kit.Sound.Muffle.Above = { frequency = Kit.Sound.Muffle.Closed.frequency, volume = 0, bass = 0 }

-- Zone playlists (phase 5d; the user: a server shuffle, synced): per zone of Kit.Sound.Zones, the
-- Assets its music player plays in turn, the first being the sound Build names the player by. The
-- server (ServerScriptService.DalbitSound) shuffles each list, plays all of it before any repeats and
-- never one track twice running, times each track by its length on the server clock and publishes
-- the track and its start on the player; each client seeks to that shared moment (MusicSync), late
-- joiners included. Sync: the CollectionService tag on every playlist player; how far (seconds) a
-- client may stray from the shared moment before it seeks; how long (seconds) the server waits for a
-- track to load before skipping it.
Kit.Sound.Playlists = {
	Dj = { "MusicDj", "DjSmoothHorizon", "DjAfterhours", "DjSerenityBay", "DjHouseInTheSky" },
	Dining = { "MusicDining", "DiningQuietJazz", "DiningTableForTwo", "DiningNearTheWindow", "DiningWaiting" },
	Hwa = { "MusicLower", "HwaMoonlightRomance", "HwaMoonlightWhisper", "HwaPlaceWithoutTime" },
	Eclipse = { "MusicEclipse", "EclipseDarkTechno", "EclipseDarkHouse", "EclipseTechnoPulse", "EclipseMinimalTechno" },
	Umbra = { "MusicUmbra", "UmbraEmptyJazzBar", "UmbraPianoBarJazz", "UmbraSeatNearStage" },
}
Kit.Sound.Sync = {
	tag = "DalbitMusic",
	tolerance = 0.5,   -- a seek is heard as a skip, so only past half a second
	loadTimeout = 10,
}

-- ECLIPSE with its vestibule as a world box (min, max): inside the faces of its west wall (INT_X) and
-- the partition, from the dance pit's floor to the lower ceiling. ClubMuffle's Inside box, and
-- ClubLife's ClubMin..ClubMax for the club's client scripts.
function Kit.clubBox()
	local a = Kit.world(Plan.INT_X + Plan.INT_WALL, Plan.PARTITION_Y + Plan.PARTITION_T, Plan.Z_LOWER - Plan.PIT_DEPTH)
	local b = Kit.world(Plan.PLATE, Plan.PLATE, Plan.Z_LOWER_CEIL)
	return a:Min(b), a:Max(b)
end

-- A lower-floor room as a world box (min, max) over the plan rectangle x0..x1, y0..y1, from the floor to
-- the lower ceiling: the room a door into ECLIPSE opens onto, which ClubMuffle opens the set to while that
-- door is open (the flush door HWA's, UMBRA's bookcase UMBRA's).
function Kit.lowerRoom(x0, y0, x1, y1)
	local a, b = Kit.world(x0, y0, Plan.Z_LOWER), Kit.world(x1, y1, Plan.Z_LOWER_CEIL)
	return a:Min(b), a:Max(b)
end

-- The dusk-to-night cycle (phase 5d; docs/detail-notes/5d/time-of-day.md, the user's answers). The server
-- (ServerScriptService.DalbitSky) keeps one clock and publishes these tables on ReplicatedStorage.SkySync, each
-- table a Configuration of the same name and each value an attribute of the same name (except Staff, which stays on
-- the server, and Wind, which reaches the clients only in the carriers' frames the server derives from it); every
-- client (SkyCycle) moves Lighting and its children locally from them, so nothing replicates and the saved place
-- stays at Golden.
-- The cycle runs the Segments in order, each key's values interpolated into the next's (numbers linearly, colours
-- by Color3:Lerp), then the Skip: a cloud bank through the junction, behind which every value switches from
-- NightEnd back to Golden.
-- Keys: per keyframe, its ClockTime and every value that moves, grouped by the instance that carries it (the
-- Lighting service itself, or Lighting's child of that class) under its property names; every key has the same
-- groups and properties. Golden is today's frozen look (README section 9) exactly. Held at every hour, so not here:
-- Ambient (the interiors' and the lower floor's tuning, LS2 and LS14), Bloom, ColorCorrection's Contrast,
-- Saturation and Tint, ShadowSoftness, EnvironmentSpecularScale, the sky's angular sizes, LightingStyle and
-- GeographicLatitude.
Kit.Atmosphere = {}
Kit.Atmosphere.Keys = {
	-- today's frozen values, every one (README section 9; the frame S7 and LS1 to LS4 were judged at)
	Golden = {
		ClockTime = 17.65,
		Lighting = {
			Brightness = 2.2,
			OutdoorAmbient = rgb(120, 106, 98),
			ExposureCompensation = -0.3,
			ColorShift_Top = rgb(255, 206, 160),
			ColorShift_Bottom = rgb(0, 0, 0),
			EnvironmentDiffuseScale = 1,
		},
		Atmosphere = { Density = 0.35, Offset = 0.2, Color = rgb(250, 180, 120), Decay = rgb(230, 140, 80),
			Glare = 0.6, Haze = 2.6 },
		SunRaysEffect = { Intensity = 0.05 },
		Sky = { StarCount = 0 },
	},
	-- the sun on the horizon in the corridor gap, seen from the west glass
	Sunset = {
		ClockTime = 18.05,
		Lighting = {
			Brightness = 2.0,                        -- a low sun is weaker
			OutdoorAmbient = rgb(112, 94, 90),       -- the sky's fill dims toward dusk
			ExposureCompensation = -0.25,            -- the main floor's eye starts to open
			ColorShift_Top = rgb(255, 176, 120),     -- the light deepens toward orange
			ColorShift_Bottom = rgb(20, 12, 8),      -- the city's warm glow from below begins
			EnvironmentDiffuseScale = 0.95,          -- the sky's own light starts to fade
		},
		Atmosphere = {
			Density = 0.36,                          -- the haze thickens a little as the air cools
			Offset = 0.2,                            -- the horizon line holds
			Color = rgb(250, 168, 112),              -- the warm haze (LS4) reddens: the last of the sun
			Decay = rgb(230, 116, 64),               -- the glow round the sun goes redder
			Glare = 0.9,                             -- widens that glow; Decay only shows with Glare above 0
			Haze = 2.6,                              -- the ring's fade tiers hold
		},
		SunRaysEffect = { Intensity = 0.10 },        -- the rays reach through the gap
		Sky = { StarCount = 0 },                     -- still too light for stars
	},
	-- the sun is down and the sky dominates; the moon, low in the ESE, is the directional light
	Blue = {
		ClockTime = 18.45,
		Lighting = {
			Brightness = 0.8,                        -- the moon's light: soft, weak shadows (the user)
			OutdoorAmbient = rgb(70, 80, 108),       -- the sky's fill turns blue and darker
			ExposureCompensation = -0.1,             -- eyes adapt; the hood pools read stronger on the main floor
			ColorShift_Top = rgb(150, 170, 215),     -- cool light from the blue sky
			ColorShift_Bottom = rgb(36, 24, 14),     -- the city glow grows as its lights come on
			EnvironmentDiffuseScale = 0.85,          -- the sky's light fades on
		},
		Atmosphere = {
			Density = 0.38,                          -- the evening haze thickens on
			Offset = 0.15,                           -- the haze line drops as the horizon darkens
			Color = rgb(112, 124, 164),              -- the haze turns blue
			Decay = rgb(190, 110, 80),               -- a warm residue on the west horizon
			Glare = 0.3,                             -- still lets that residue show
			Haze = 2.0,                              -- clearer, so the coming city lights carry further
		},
		SunRaysEffect = { Intensity = 0 },           -- no sun
		Sky = { StarCount = 0 },                     -- the stars ramp in after Blue (the user)
	},
	-- the moon at about 14 degrees over a dark navy sky
	Night = {
		ClockTime = 19.25,
		Lighting = {
			Brightness = 0.5,                        -- soft moon shadows (the user)
			OutdoorAmbient = rgb(34, 40, 58),        -- the dark navy sky
			ExposureCompensation = 0,                -- the main floor's adapted eye
			ColorShift_Top = rgb(170, 184, 220),     -- cool moonlight
			ColorShift_Bottom = rgb(48, 32, 20),     -- the sodium-amber city glow from below
			EnvironmentDiffuseScale = 0.7,           -- keeps the skybox's night colour from greying the exterior
		},
		Atmosphere = {
			Density = 0.40,                          -- keeps the ring's fade order
			Offset = 0.1,                            -- the night horizon sits low
			Color = rgb(56, 62, 88),                 -- the haze at night
			Decay = rgb(110, 76, 58),                -- the city's warmth in the haze
			Glare = 0,                               -- nothing left to glare
			Haze = 1.6,                              -- clearer night air: lit floors read out to the ghost tier
		},
		SunRaysEffect = { Intensity = 0 },           -- no sun
		Sky = { StarCount = 400 },                   -- a few stars above the haze (the user)
	},
}
-- the night hold's end: Night's look with the clock creeping on, so the moon keeps rising
Kit.Atmosphere.Keys.NightEnd = table.clone(Kit.Atmosphere.Keys.Night)
Kit.Atmosphere.Keys.NightEnd.ClockTime = 19.5

-- The cycle, in order: each segment takes its `from` key's look into its `to` key's over `seconds`. Each `from`
-- is also a staff cue (go to that key and hold).
local MINUTE = 60 -- seconds
Kit.Atmosphere.Segments = {
	{ from = "Golden", to = "Sunset", seconds = 12 * MINUTE },  -- golden hour: the frozen look and the corridor
	{ from = "Sunset", to = "Blue", seconds = 10 * MINUTE },    -- the sun sets into the gap; the sky goes blue
	{ from = "Blue", to = "Night", seconds = 8 * MINUTE },      -- blue hour into night as the city lights come on
	{ from = "Night", to = "NightEnd", seconds = 8 * MINUTE },  -- the night hold, the moon still rising
}

-- The skip from NightEnd back to Golden: a cloud bank fills the junction, every value switches at the middle of
-- its hold, and it clears onto golden hour. On the main floor and outside (open through the portal), the Cloud
-- targets; on the lower floor, where no daylight reaches and a fog in the club would read wrong, the Dip instead,
-- down before the switch and back after it. SkyCycle blends the two by the camera's height.
Kit.Atmosphere.Skip = {
	inS = 8,     -- seconds the cloud takes to fill: the skyline fades, then the sky and the moon
	holdS = 4,   -- seconds fully clouded, the switch at its middle
	outS = 8,    -- seconds the cloud takes to clear onto golden hour
	dipS = 2,    -- seconds the lower floor's dip takes down, and back
	Cloud = {
		Atmosphere = {
			Density = 0.85,                          -- thick enough to hide the sky and the moon
			Offset = 0,                              -- the cloud reaches down to the horizon
			Color = rgb(150, 150, 156),              -- grey-white cloud
			Glare = 0,                               -- no glow through it
			Haze = 8,                                -- the skyline fades out first
		},
		SunRaysEffect = { Intensity = 0 },           -- no rays through cloud
	},
	-- ColorCorrection.Brightness is no tuning value (the place's own value is the rest), so it is free for a fade
	Dip = { ColorCorrectionEffect = { Brightness = -0.3 } },
}

-- SkySync's own attributes, same names and values. LowerExposure: the lower floor keeps Golden's exposure at every
-- hour (its rooms have no daylight to lose; LS14); the main floor and outside take each key's.
Kit.Atmosphere.Client = {
	UpdateInterval = 0.5,   -- seconds between updates while nothing fades: the sun moves about 0.007 degrees in one
	Ease = 20,              -- seconds a staff cue takes to ease from the old look to the new
	LowerExposure = Kit.Atmosphere.Keys.Golden.Lighting.ExposureCompensation,
	ContextRoot = "DalbitContext",   -- Workspace's context folder (README section 20)
}

-- The staff cues besides the keys (the Segments' `from`): Cycle runs on the shared clock (the default), Hold
-- freezes where it is, Resume carries on from where it is held.
Kit.Atmosphere.Cues = { cycle = "Cycle", hold = "Hold", resume = "Resume" }

-- The attributes the server writes on SkySync besides the tables above, and what each holds. SkyCycle reads them
-- by these names (it can't require Kit, so it names them too, as ClubShake names Kit.ClubLife.Client's).
Kit.Atmosphere.Attributes = {
	CycleStart = "the server time (GetServerTimeNow) at which the cycle was at Golden",
	Cue = "the staff cue in force; the server turns it into the clock attributes below",
	HoldAt = "seconds into the cycle it is held at; unset while it runs",
	CueAt = "the server time of the last cue; clients ease Ease seconds from it",
	CueFrom = "seconds into the cycle shown just before that cue: where a client joining mid-ease starts",
	LowerTop = "world height of Plan.Z_LOWER_CEIL: a camera below it is on the lower floor",
	MainEye = "world height of a standing head on the main floor, Plan.Z_MAIN + Plan.AVATAR_H",
	RainStart = "the server time the shower in force starts fading in; unset when none is planned",
	RainEnd = "the server time it starts fading out (dry outS later); unset while a staff shower has no end",
	RainCue = "the staff rain cue in force (Rain.Cues): the server turns it into RainStart and RainEnd",
}

-- The wind the cloud deck drifts on and the rain leans on: the compass bearing it blows toward, degrees clockwise
-- from plan north (plan +y), as context_plan.py measures bearings. Seoul's prevailing westerlies.
Kit.Atmosphere.Wind = { toward = 100 }

-- Evening showers (DECISIONS 5d-15; time-of-day.md section 6). The server plans each cycle's shower (shared by
-- everyone) and publishes it as RainStart and RainEnd; ReplicatedStorage.DalbitSky.RainLevel turns them into the
-- level, 0..1 (linear: up over inS from RainStart, down over outS from RainEnd), which the clients' rain, SkyCycle's
-- rain look and the rain sounds all read. Published on SkySync as the Rain Configuration, with the carriers the
-- server derives from Plan (Carriers). The drops' texture is Kit.Detail.HAZE_TEXTURE, set by the server.
Kit.Atmosphere.Rain = {
	chance = 0.35,                                   -- a shower in about one cycle in three (the user)
	length = { min = 4 * MINUTE, max = 6 * MINUTE }, -- seconds from RainStart to RainEnd: about five minutes
	after = { key = "Sunset", seconds = 2 * MINUTE },-- the earliest start: the sun down; dry again before the skip
	inS = 45,                                        -- seconds to fade in
	outS = 45,                                       -- seconds to fade out
	tick = 1,                                        -- seconds between the server's checks of the schedule
	-- staff cues: Auto plans by chance, On rains from now until another cue, Off stops it (and this cycle's plan)
	Cues = { auto = "Auto", on = "On", off = "Off" },
	-- the look while it rains, taken by the level times the floor's weight (the main floor and outside, as the
	-- skip's cloud): Shift added, Scale multiplied at full rain
	Shift = { Atmosphere = { Density = 0.06, Haze = 1.5 } },     -- wetter, greyer air
	Scale = { Lighting = { Brightness = 0.6 }, Atmosphere = { Glare = 0 } }, -- dimmer under the shower, no glare
	-- a client-made Terrain.Clouds overhead (unless the place has its own): Cover by the level
	Overcast = { Cover = 0.85, Density = 0.7 },
	range = Kit.Motion.Range,                        -- studs: glass drops show within this of the camera, the motion
	                                                 -- script's reach
	-- drops on the outside of the facade glass (the main floor's, and UMBRA's and ECLIPSE's tinted runs): each
	-- sits, then slides and stretches into a streak
	Drop = {
		size = { min = 0.15, max = 0.35 },           -- a soft round drop
		life = { min = 3, max = 6 },                 -- seconds
		fall = 3,                                    -- studs/s^2 down the glass
		Drag = 1.5,                                  -- seconds to lose half its speed, so a drop slides slowly
		squash = 0.6,                                -- stretched this much by the end of its life
		Transparency = 0.35,
		LightInfluence = 1,
		Color = Kit.Palette.Glass[2],                -- the glass's own colour
		rate = 0.01,                                 -- drops a second per square stud of glass at full rain
		off = 0.1,                                   -- studs outside the glass face
		depth = 0.1,                                 -- the carrier's thickness
		run = 24,                                    -- studs of glass per carrier, so only those near the camera emit
	},
	-- rain falling past the facade, from strips round the plate's edge at the deck top (never over the plate:
	-- particles pass through parts)
	Streak = {
		Texture = "rbxasset://textures/particles/SquareParticle.png", -- the engine's plain square
		size = { min = 0.4, max = 0.6 },
		speed = { min = 70, max = 90 },              -- studs/s
		life = 2.5,                                  -- seconds: about 200 studs of fall, past both floors
		squash = 3,                                  -- the engine's most: a long thin streak
		Transparency = 0.75,
		LightInfluence = 0.5,                        -- half lit, so the streaks still catch the city's glow at night
		Color = rgb(200, 206, 212),                  -- pale grey rain
		lean = 10,                                   -- degrees from the vertical toward the wind
		out = 40,                                    -- studs: the strips run in from this far outside the plate's
		                                             -- edge, to an inset DalbitSky derives on the sides the wind
		                                             -- blows toward the plate (no streak over it above the deck)
		depth = 2,                                   -- the strips' thickness
		rate = 0.02,                                 -- streaks a second per square stud of strip at full rain
		run = 80,                                    -- studs of strip per carrier
	},
	-- rain blowing into the portal's open ends, in the Streak's look: from a strip just outside each end under the
	-- soffit, slanting in so it lands reach - depth to reach studs inside the end, over the terrace ends and loungers
	Portal = {
		reach = 10,                                  -- studs in at the floor from the strip's inner edge
		depth = 4,                                   -- studs: the strip's width outside the end
		speed = 80,                                  -- studs/s down; the life is the fall from the soffit to the floor
		rate = 0.05,                                 -- streaks a second per square stud of strip at full rain
	},
}

-- Who may cue the sky and the rain (DECISIONS 5d-16): the place's owner (the creating user, or the creating
-- group's owner) and these user ids, by chat command through TextChatService. Not 6c's roleplay shift staff.
Kit.Atmosphere.Staff = {
	userIds = {},
	commands = { sky = "/sky", rain = "/rain" },     -- "/sky golden", "/rain on" and so on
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
	WORDMARK_TEXT = 0.44,   -- "달빛 DALBIT" text height on the plate
	WORDMARK_PPS = 50,      -- wordmark SurfaceGui pixels per stud: sharp text at close range
	WORDMARK_LIGHT = 1,     -- wordmark SurfaceGui LightInfluence: the text is lit like the plate
	SIGN_FONT = Enum.Font.GothamMedium, -- the house's sign and UI type: the wordmark, ECLIPSE's plaque and photo wall, the dance HUD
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
	-- lower-floor fit-out (phase 4): booths, armchairs, coves, swing doors, bar props
	BOOTH_BACK_H = 4.5,     -- booth back top above the booth's floor: just above a seated R15's head (seat top
	                        -- + 1.2, head top about + 3.3); README section 12 asks for high backs downstairs
	CLUB_BACK_H = 3.6,      -- UMBRA club chair back top above the floor: below a seated R15's chin (SEAT_Z + 2.73)
	CLUB_SEAT_D = 2,        -- club chair Seat depth against its back (a plain cushion in front): the avatar sits deep
	COVE_DROP = 1,          -- HWA ceiling cove: its ledge's underside below the ceiling; the lip rises half of it
	COVE_D = 1.5,           -- cove depth out from the wall face: room for the glow strip hidden behind the lip
	SWING_TIME = 1,         -- seconds: one swing of a swing door (Build.DoorSwing), snappier than TWEEN_TIME
	AUTO_CLOSE = 4,         -- seconds a swing door stays open after the last character has left its reach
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
	-- ECLIPSE light rig (phase 5c1, Build.Club): fixings
	RIG_CABLE_R = 0.03,     -- fine steel cable radius: the halo's and the line arrays' cables, the heads' safety cables
	CLAMP_W = 0.3,          -- ring clamp width along the halo's band
	CLAMP_T = 0.08,         -- clamp band thickness round a chord, and of a hang bracket's flat bar
	CEILING_PLATE = 0.6,    -- ceiling anchor plate side (drop cables, speaker rods, chains)
	CEILING_PLATE_T = 0.1,  -- ceiling anchor plate thickness
	HANG_BOLT_R = 0.06,     -- the bracket's bolt down to the fixture: radius
	HANG_BOLT_L = 0.15,     -- bolt length between the bar and the fixture's top
	-- moving heads (Plan.HALO_*_HEADS): base, pan bearing, yoke, tilting head; hung from the halo (HALO_Z), so
	-- the whole head (clamp to lens, at any tilt) stays above CLUB_RIG_MIN_Z
	HEAD_BASE_L = 1.4,      -- base length along the run
	HEAD_BASE_W = 1,        -- base width across the run
	HEAD_BASE_H = 0.4,      -- base height
	HEAD_BEARING_R = 0.4,   -- pan bearing disc under the base: radius
	HEAD_BEARING_H = 0.1,   -- bearing height
	HEAD_YOKE_T = 0.15,     -- yoke plate thickness (crossbar and arms)
	HEAD_ARM_W = 0.5,       -- yoke arm width; the tilt axis sits half of it above the arm's foot
	HEAD_ARM_H = 1,         -- arm length below the crossbar: the axis clears the crossbar by more than the head's swing
	HEAD_BODY_L = 0.9,      -- head body along the tilt axis (between the arms)
	HEAD_BODY_D = 0.8,      -- head body across the tilt axis
	HEAD_BODY_H = 0.9,      -- head body along the beam
	HEAD_GAP = 0.08,        -- between the head body and each yoke arm
	HEAD_SNOUT_R = 0.38,    -- lens snout radius
	HEAD_SNOUT_H = 0.2,     -- snout length below the body
	HEAD_BEZEL = 0.05,      -- bezel lip beyond the snout's radius
	HEAD_LENS_R = 0.3,      -- lens radius: inside the snout, so a black ring shows round it
	HEAD_LENS_T = 0.05,     -- lens and bezel thickness
	HEAD_FINS = 4,          -- cooling fins across the head's back
	HEAD_FIN_T = 0.05,      -- fin thickness
	HEAD_FIN_H = 0.1,       -- fin height off the back
	HEAD_HUB_R = 0.22,      -- tilt hub disc on each arm's outer face: radius; the axle through the head is half of it
	HEAD_HUB_T = 0.06,      -- hub thickness
	HEAD_DISPLAY_W = 0.35,  -- base's display panel width
	HEAD_DISPLAY_H = 0.15,  -- display height
	-- head motion (Build.ClubRig, on each client)
	HEAD_PAN_SPEED = 120,   -- degrees per second, pan, at the set's loudest; pan turns either way without a stop
	HEAD_TILT_SPEED = 90,   -- degrees per second, tilt, at the set's loudest
	HEAD_SPEED_MIN = 0.3,   -- fraction of the scan speeds at the set's quietest (its level far under its running peak)
	HEAD_TILT_MAX = 85,     -- degrees from straight down: a head on the halo's south half reaches the VIP ledge's middle
	HEAD_SCAN_PERIOD = 7,   -- seconds: one sweep of a head's scan across the pit (its other axis sweeps 1.5 times slower)
	HEAD_SCAN_RATIO = 1.5,  -- the scan's slow axis period over its fast one: an open figure, not a line
	HEAD_SPREAD_MIN = 0.4,  -- fraction of the pit's half-size the scan (and the laser fan) spans at the set's quietest
	HEAD_VIP_PERIOD = 16,   -- seconds: the VIP heads sweep the VIP ledge for half of this, the pit for the rest
	HEAD_VIP_HEADS = 2,     -- the heads that sweep the VIP ledge: the two nearest it in plan (Build marks them Vip),
	                        -- so the sweep reaches its target (item 13)
	HEAD_VIP_REACH = 0.9,   -- the fraction of a head's Range a VIP target may lie at, so its pool still reads (a
	                        -- SpotLight fades to nothing at its Range)
	HEAD_MIN = 0.5,         -- head and laser brightness fraction at the set's quietest (smoothed, never a flash)
	HEAD_FLASH = 2,         -- head brightness scale while it flashes on a drop
	-- flashes: the user's cap for every flashing fixture in the rig, the strobes and the moving heads' drop flashes
	FLASH_MAX_RATE = 3,     -- flashes per second at most, strobes and head flashes together
	FLASH_ON = 0.05,        -- seconds a flash stays lit
	CLUB_PEAK_FALL = 0.5,   -- fraction per second the music's running peak falls: the beat scale adapts within seconds
	CLUB_QUIET = 0.0001,    -- music level (RmsLevel) under which the rig reads no music: its beat scale runs full
	LEVEL_SMOOTH = 0.15,    -- seconds: time constant of the smoothed music level that the lights' brightness follows
	MOTION_SMOOTH = 1.5,    -- seconds: time constant of the slower level that sets the heads' and lasers' speed and
	                        -- spread, so the motion follows the set's energy, not each beat
	LED_SMOOTH = 0.4,       -- seconds: time constant of the level the LED wall's patterns follow
	HEAD_EASE = 0.25,       -- seconds: a head eases toward its scan target over about this long, under its speed cap
	CLOCK_RESYNC = 10,      -- seconds: the motion clock runs on frame time and drifts toward the server's clock this slowly
	DROP_FAST = 0.6,        -- seconds: the drop detector's fast level average, longer than a beat, so a kick drum
	                        -- alone never reads as a drop (at 0.1 every loud beat snapped the heads)
	DROP_SLOW = 4,          -- seconds: its slow level average, the set's running energy
	DROP_RATIO = 1.2,       -- a drop: the fast average jumps over the slow one by this factor. The club's track peaked
	                        -- at 1.344, 1.222 and 1.166 in 92 s of Play: this fires on the two strong build-ups,
	                        -- about once or twice a minute, and not on the weak one or the beat
	DROP_TIME = 2,          -- seconds a drop's flashing lasts
	DROP_COOLDOWN = 6,      -- seconds after a drop before the next can start
	-- bursts (Build.ClubRig's club-wide burst: a drop, or a peak in the set's louder half; the lasers fire on it)
	CLUB_BURST_RATIO = 1.05, -- the fast level average over the slow one by this marks a peak; with the swell gate it
	                        -- gives about 5 bursts a minute on the set, drops included (the user's choice)
	CLUB_BURST_SWELL = 0.72, -- the swell's lift (0..1 over HALO_LEVEL_LO..HI) over which a peak counts: the swell's
	                        -- median on the set, so only its louder half fires
	CLUB_BURST_HOLD = 2.5,  -- seconds a peak's burst lasts
	CLUB_BURST_COOL = 4,    -- seconds after a peak's burst ends before the next peak can start
	-- strobes (Plan.HALO_*_STROBES): a long housing on a ring clamp like a head's, the lens bar underneath
	STROBE_L = 2,           -- housing length along the run
	STROBE_W = 0.5,         -- housing width
	STROBE_H = 0.4,         -- housing height
	STROBE_CAP = 0.1,       -- end cap thickness, and the lens bar's inset from the housing's ends and sides
	-- flown line arrays (Plan.CLUB_ARRAYS), each on a pair of cables, aimed at the pit centre
	ARRAY_CABS = 4,         -- cabinets in an array
	ARRAY_CAB_W = 2.2,      -- cabinet width across its front
	ARRAY_CAB_D = 1.2,      -- cabinet depth, front to back
	ARRAY_BUMPER_T = 0.15,  -- bumper frame thickness
	ARRAY_TILT = 4,         -- degrees: the top cabinet's down-tilt
	ARRAY_SPLAY = 5,        -- degrees: each next cabinet turns down this much more (the J curve)
	ARRAY_PLATE_T = 0.05,   -- rigging side plate thickness
	-- the halo (item 13; Club.halo): two nested bronze rings over the pit (Plan.HALO_OUTER, HALO_INNER) on fine
	-- cables, carrying the moving heads and strobes on ring clamps, a LedWhite glow along each inner edge that
	-- Build.ClubRig breathes with the music's swell on each client
	HALO_W = 1.2,           -- band width across the ring: a slim band at the 30-stud oval's scale
	HALO_D = 0.8,           -- band depth
	HALO_LIFT = 0.1,        -- the halo's underside sits this much over the heads' lowest swing point at CLUB_RIG_MIN_Z:
	                        -- a named margin, so the heads' lowest corner gates at or above it without a float slip
	HALO_SEG = 3,           -- the band's segments, marked by joint collars, about this long round each ring
	HALO_SAG = 0.01,        -- the most a straight band piece strays from the true curve (its sagitta): under a pixel
	                        -- at 10 studs (a 70-degree view over 1080 lines is about 0.013 studs a pixel there),
	                        -- so no facet reads up close; each segment is cut into as many pieces as its tightest
	                        -- curvature needs
	HALO_ARC_STEPS = 16,    -- arc-length samples per shortest piece, to place the cuts along an oval
	HALO_COLLAR = 0.15,     -- joint collar width along the band at every segment joint, CLAMP_T / 2 proud of the band
	HALO_GLOW_MIN = 0.4,    -- the glow's fraction of full at idle swell; the swell lifts it to full
	HALO_LEVEL_LO = 0.090,  -- the swell's own p5 and p95 on the club's set, measured in Play over one full 227.9 s
	HALO_LEVEL_HI = 0.215,  -- loop: the swell lifts the glow from HALO_GLOW_MIN to full over them, quiet at the
	                        -- bottom, full in the loud passages
	HALO_SWELL_TAU = 1.5,   -- seconds: the swell's smoothing (the level smoothed twice, each over half of this), so the
	                        -- glow follows the set, not the beat
	HALO_CEIL_CLEAR = 0.3,  -- the halo's top (bands and clamps) stays this far under the corona's plane (a
	                        -- diffuser's thickness under the ceiling), so the halo hangs clear of the corona
	CORONA_GLOW = 0.4,      -- the corona's glow (Plan.CORONA, flush under the ceiling round the halo) as a fraction of
	                        -- the halo's glow, so the corona's bloom stays under the halo's (the user: dimmed);
	                        -- Build.ClubRig breathes it with the halo's glow
	HALO_CUP_R = 0.15,      -- ceiling cup at each halo cable's top: radius
	HALO_CUP_H = 0.2,       -- ceiling cup height
	-- speaker cabinets (VIP ceiling pair, service-bar wall speaker, booth monitors, DJ stacks)
	SPK_W = 1.4,            -- ceiling and wall speaker: cabinet width
	SPK_H = 2.2,            -- cabinet height
	SPK_D = 1.2,            -- cabinet depth
	SPK_DROP = 0.6,         -- ceiling speaker: rod from its ceiling plate to the yoke
	SPK_ARM = 0.6,          -- wall speaker: bracket arm out from the wall
	GRILLE_T = 0.05,        -- grille and baffle panel proud of a cabinet's front
	CONE_T = 0.06,          -- cone surround depth proud of the baffle; the dust cap stands as much again
	HORN_W = 0.8,           -- horn mouth width on a cabinet's upper front
	HORN_H = 0.35,          -- horn mouth height
	MONITOR_W = 1.4,        -- booth monitor wedge: width
	MONITOR_H = 0.8,        -- height
	MONITOR_D = 1,          -- depth
	MONITOR_TILT = 35,      -- degrees its front leans back, up at the DJ's ears
	STACK_SUBS = 2,         -- DJ speaker stacks: sub cabinets at the bottom
	STACK_TOPS = 2,         -- full-range cabinets above them
	STACK_CONES = 2,        -- woofer cones side by side on each sub
	-- DJ gear on the club console (Build.Club.djGear)
	CDJ_W = 2.2,            -- player width along the console
	CDJ_H = 0.4,            -- player body height
	JOG_R = 0.5,            -- jog wheel radius: clear of the screen beyond it
	JOG_T = 0.06,           -- jog wheel thickness
	CDJ_SCREEN_W = 1.2,     -- player screen width
	CDJ_SCREEN_D = 0.6,     -- screen depth
	BUTTON_R = 0.14,        -- play and cue button radius
	MIXER_CHANNELS = 4,     -- club mixer channels
	MIXER_KNOBS = 3,        -- knobs per channel
	KNOB_R = 0.07,          -- knob radius
	KNOB_H = 0.08,          -- knob height
	CHANNEL_FADER = 0.5,    -- channel fader slot length
	LAPTOP_W = 2,           -- laptop width
	LAPTOP_D = 1.4,         -- laptop depth
	LAPTOP_T = 0.06,        -- laptop base and lid thickness
	LAPTOP_OPEN = 105,      -- degrees the lid stands open from closed
	LAPTOP_STAND_H = 0.6,   -- laptop stand height over the console
	LAPTOP_GAP = 0.5,       -- between the players and the laptop stand or the headphones
	PHONES_R = 0.45,        -- headphones: band radius, lying on the console
	PHONES_CUP_R = 0.22,    -- ear cup radius
	PHONES_CUP_T = 0.15,    -- ear cup thickness
	CABLE_R = 0.03,         -- audio cable radius
	-- LED wall (Plan.CLUB_LED_WALL) and the console's LED face, panels animated by ClubRig
	LED_PANEL = 2,          -- LED wall panel pitch (target; the panels fill the wall evenly)
	LED_FACE_PANEL = 1,     -- the console's LED face panel pitch
	LED_GAP = 0.1,          -- gap between panels
	LED_BACK_T = 0.3,       -- black backing behind the panels
	LED_MODE = 8,           -- seconds each LED wall pattern runs before the next
	LED_WAVE = 2,           -- seconds a wave takes to cross the wall
	LED_BASE = 0.15,        -- fraction of full the LED wall and face light to at the set's usual level: low, so they
	                        -- never read as a flat white grid, the brightest thing in the club
	LED_PEAK = 0.5,         -- the fraction they rise to on the set's peaks, never full: the heads stay the brightest
	LED_KNEE = 0.6,         -- the smoothed level over its running peak past which the walls rise toward LED_PEAK: peaks only
	LED_DIM = 0.85,         -- Transparency of an unlit LED panel or line: dim, not dark, so a pattern stays legible
	-- blue lasers (Plan.CLUB_LASERS) on the DJ stacks: the one place Beams are allowed (D7)
	LASER_L = 1.2,          -- emitter length (along its aim)
	LASER_W = 0.6,          -- emitter width
	LASER_H = 0.4,          -- emitter height
	LASER_LENS = 0.2,       -- lens aperture side on the emitter's front
	LASER_BEAMS = 7,        -- beams in the fan
	LASER_FAN = 50,         -- degrees: the fan's spread at the set's loudest
	-- the fan never points down (the user: real club lasers never shoot into the crowd): it sweeps sideways and
	-- tilts from level up to LASER_TILT, and each beam ends where it hits (ClubRig raycasts it every frame)
	LASER_TILT = 6,         -- degrees: the fan's highest tilt above level; at the club's far walls the beams reach the ceiling
	LASER_TILT_PERIOD = 9,  -- seconds: one tilt up and back to level, out of step with the sweep
	LASER_HEAD_CLEAR = 1,   -- every beam point stays this far above a standing head on the surface below it
	SPIDER_ARMS = 4,        -- arms of a round top's spider under it, out to the edge band
	LASER_WIDTH = 0.05,     -- beam width: thin lines
	LASER_T = 0.2,          -- beam transparency
	LASER_SWEEP = 20,       -- degrees the fan sweeps either way of its aim
	LASER_PERIOD = 5,       -- seconds: one sweep and back
	LASER_STAND = 0.3,      -- stand post section, should an emitter's lens need raising to LASER_MIN_Z
	-- haze machines (Plan.CLUB_HAZE): visible units with at most a very faint haze (default texture)
	HAZE_L = 1.4,           -- body length (along its aim)
	HAZE_W = 0.8,           -- body width
	HAZE_H = 0.7,           -- body height
	HAZE_FOOT = 0.1,        -- foot height and side
	HAZE_NOZZLE_R = 0.12,   -- nozzle radius
	HAZE_NOZZLE_L = 0.3,    -- nozzle length out of the front
	HAZE_RATE = 0.5,        -- particles per second
	HAZE_LIFE = 12,         -- seconds each lives
	HAZE_SPEED = 0.6,       -- studs per second out of the nozzle
	HAZE_SIZE = 8,          -- particle size: broad and soft
	HAZE_T = 0.96,          -- particle transparency: a very faint haze
	-- the haze's texture: the engine's built-in smoke (an rbxasset, not an upload); the default sparkle reads as glitter
	HAZE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds",
	-- the colour wash (item 17; Club.hazeWash, Club.movingHead's beams, Build.ClubRig): one colour fills the club
	-- at a time, LightColorUv or LightColorBlue. At rest a haze over the pit glows in it and the heads open wide and
	-- dim, their light dying out above the pit floor; on bursts (ClubRig's burst signal, the lasers' too) the heads
	-- close to their ClubHead pool and open visible beams. The colour changes on phrases and drops.
	WASH_ANGLE = 100,       -- degrees: a head's cone at rest, wide so its light is a soft wash, never a pool
	WASH_LEVEL = 0.5,       -- a head's brightness at rest as a fraction of ClubHead's, at the set's full swell
	PAR_R = 0.35,           -- a par can's radius
	PAR_L = 0.6,            -- its length below the hang bolt
	WASH_LENS = 0.3,        -- a lens's glow at rest away from the hot cores, as a fraction of full
	WASH_CORE_TURN = 16,    -- seconds: the hot cores (two lenses across the halo at full glow) go once round it
	WASH_CORE_SHARP = 4,    -- power of the hot cores' cosine falloff to their neighbours: about two lit at a time
	WASH_BPM = 120,         -- the club set's nominal tempo (it is not read from the music): b2's measured drops (0.6,
	                        -- 16.7, 32.4, 65.2, 96.4, 160.3, 192.7 s into its 227.9 s loop) fall on multiples of
	                        -- about 16 s, 8 bars at 120 BPM
	WASH_BEATS = 4,         -- beats a bar
	WASH_PHRASE_MIN = 16,   -- bars: a burst's start changes the colour once it has held this long (the user: every 16
	                        -- bars at most)
	WASH_PHRASE_MAX = 16,   -- bars: the colour changes after this long with no burst or drop to change it
	WASH_FADE_BARS = 2,     -- bars a phrase's crossfade takes; a drop cuts at once
	BEAM_T = 0.65,          -- a head beam's core transparency at its lens at a full burst: a soft shaft, not a laser,
	                        -- that reads as the burst's climax (Play test: 0.8 read thin)
	BEAM_GLOW_T = 0.88,     -- the transparency of its glow, a second, wider beam round the core: a soft edge
	BEAM_GLOW_W = 1.8,      -- the glow's width over the core's: a soft edge round the core (wider glows read as flat
	                        -- panels from below in the Play test); it carries HAZE_TEXTURE so its edges fade
	BEAM_CORE_W = 1.5,      -- the core's width at the lens over the lens's diameter: the shaft leaves the whole bezel
	BEAM_BRIGHTNESS = 4,    -- the beams' emission scale (Beam.Brightness): over the bloom threshold where they cross
	HEAD_BEAM_SOFT = 0.5,   -- the head beams' level through the set's louder passages (the user: "on with the music"),
	                        -- a fraction of a burst's: the shafts read, a burst is plainly stronger
	HEAD_BEAM_SWELL = 0.4,  -- the swell's lift (0..1 over HALO_LEVEL_LO..HI) over which the soft beams show: on the
	                        -- set's swell log (one 227.9 s loop) that is 72.7% of the time (the user's target about 70%)
	HAZE_WASH_DENSITY = 0.0125, -- puffs a second per square stud of plan over the pit's column: 1.5 times the Play
	                        -- test's baseline (16/s over its 30 x 64), the user's "in between"; each box's rate is
	                        -- this times its plan area (and the ring fall)
	HAZE_WASH_T = 0.9,      -- a puff's transparency at full over the pit: a medium haze; additive, so the far side
	                        -- stays visible
	HAZE_WASH_BRIGHTNESS = 2, -- the haze's emission scale (ParticleEmitter.Brightness) at the set's full swell: brighter
	                        -- than the test's 1.5 but under the "stronger" 2.5, which bloomed the LED wall to white
	HAZE_RINGS = 2,         -- rings of thinner haze round the pit's column, so it thins past the rim with no edge (the
	                        -- user: "diffuse more naturally past the dance floor"), each HAZE_SIZE wide
	HAZE_RING_FALL = 0.5,   -- each ring's density and opacity as a fraction of the one inside it
	HAZE_MIST_DENSITY = 0.0015, -- the white mist's puffs a second per square stud over the rest of the club (the user:
	                        -- "a subtle constant moving white haze"): about 150 alive over its ~11,000 square studs
	HAZE_MIST_T = 0.96,     -- a mist puff's transparency: subtle, so tables, the bar, the doors and the pucks read
	HAZE_MIST_BRIGHTNESS = 0.5, -- the mist's emission scale: a faint self-lit white, steady (it never follows the music)
	HAZE_WASH_BURST = 0.5,  -- a full burst lifts the haze's Brightness and puff rate by this fraction, so the burst is
	                        -- the climax (Play test: without it the burst read fainter than the rest; at 1 the DJ's
	                        -- LED wall washed to white; the user chose 0.5)
	BEAM_CAP = 2,           -- a head shaft widens with its cone only up to this many straight-down shafts' lengths
	                        -- (BEAM_REF_LEN), then stops widening and thins with its length (Play test: long VIP-sweep
	                        -- shafts read as flat panels from below)
	BEAM_FADE_STEPS = 50,   -- a shaft's level is kept in this many steps, so its transparency sequences are rebuilt only
	                        -- when it moves a step, not every frame
	HAZE_WASH_DRIFT = 0.3,  -- studs per second a puff drifts
	HAZE_WASH_SPIN = 6,     -- degrees per second a puff turns at most, either way, so the texture never reads as a tile
	HAZE_WASH_FADE = 0.25,  -- fraction of a puff's life it fades in over, and out over at its end
	-- thin LED lines (pit nosings, the door frame, the north glass) and the door face
	LEAK_H = 0.05,          -- the violet strip under the flush door: as high as the gap under a door
	PLAQUE_H = 0.6,         -- the ECLIPSE plaque's height (its width is the plan's CLUB_DOOR_PLAQUE)
	PLAQUE_Z = 5,           -- plaque centre above the floor: at eye height
	PLAQUE_T = 0.1,         -- plaque thickness
	PLAQUE_STANDOFF = 0.15, -- plaque off the wall: its halo glows on the wall behind it
	PLAQUE_HALO = 0.1,      -- halo strip beyond the plaque's edges
	PLAQUE_TEXT = 0.32,     -- "ECLIPSE" text height on the plaque
	GLASS_LINE_CHASE = 1.5, -- seconds a chase takes to run along the north glass's lines
	-- furniture families (phase 5c1, first in ECLIPSE; Furniture.stool, booster, highTop; Fitout.ledge,
	-- ledgeRing, loungeBanquette, tableTop, counterTable, barCounter, underBar; the booth's A11 options)
	-- cushions (A5): a body under a separate top panel, a welt band round the seam, tufting buttons
	PANEL_T = 0.1,          -- a cushion's top panel thickness, over its body
	WELT_D = 0.04,          -- welt band proud of the cushion's sides
	WELT_H = 0.08,          -- welt band height, centred on the seam under the top panel
	TUFT_R = 0.07,          -- tufting button radius
	TUFT_D = 0.05,          -- button proud of its cushion's face
	TUFT_PITCH = 1.2,       -- tufting grid spacing (target; the buttons fill the face evenly)
	BACK_PAD_T = 0.3,       -- tufted pad on a booth back's inner face, from the seat to the cap rail
	CAP_RAIL_T = 0.15,      -- a booth back's cap rail thickness
	CAP_OVER = 0.08,        -- cap rail beyond the back's faces
	THROW = 0.9,            -- throw cushion side
	THROW_T = 0.25,         -- throw cushion thickness; it leans back on the back cushion by atan(THROW_T / THROW)
	-- stools (A15): kind "bar" (round, a turned post on a disc base) and kind "counter" (square, four legs)
	STOOL_CUSHION_H = 0.35, -- seat cushion height, top panel included
	STOOL_PAN_T = 0.12,     -- seat pan under the cushion
	STOOL_PAN_INSET = 0.1,  -- pan in from the cushion's edge
	SWIVEL_R = 0.45,        -- swivel plate radius under the pan
	SWIVEL_T = 0.1,         -- swivel plate thickness; its bearing ring under it is as thick and half as wide
	STOOL_POST_R = 0.2,     -- turned post radius at its top; it widens to STOOL_POST_FOOT_R at the base
	STOOL_POST_FOOT_R = 0.3,
	STOOL_POST_SEGS = 3,    -- straight turned sections from the foot to the top, each narrower
	COLLAR_H = 0.12,        -- brass collar height (posts, pedestals)
	COLLAR_D = 0.05,        -- collar proud of its post
	FOOTRING_IN = 0.25,     -- footring centre line in from the seat's (or top's) edge: the toes reach it
	FOOTRING_R = 0.06,      -- footring tube radius
	FOOTRING_SEGS = 16,     -- straight tubes round a footring
	FOOTRING_SPOKES = 4,    -- spokes from the post to the ring
	SABOT_H = 0.06,         -- brass sabot (foot cap) height under a leg or a base disc (A4)
	SABOT_R = 0.12,         -- a disc base's sabot radius
	SABOTS = 4,             -- sabots under a disc base, evenly round it
	SABOT_SET = 0.15,       -- sabot centre in from the disc's edge
	STOOL_BACK_H = 1.4,     -- optional backrest's top above the seat
	STOOL_BACK_T = 0.25,    -- backrest pad thickness
	STOOL_BACK_POST = 0.12, -- backrest post section
	STOOL_LEG = 0.22,       -- counter stool leg section at the top; at the foot it is STOOL_LEG_FOOT
	STOOL_LEG_FOOT = 0.16,
	STOOL_LEG_INSET = 0.15, -- leg top in from the seat's corner, each way
	STOOL_SPLAY = 0.2,      -- leg foot out beyond its top, each way
	STOOL_APRON_H = 0.25,   -- apron rail height under a square seat
	STRETCHER = 0.12,       -- stretcher (footrest) section between the legs
	TENON = 0.06,           -- through-tenon end proud of a leg's face (A3, where there is wood)
	WEDGE_W = 0.03,         -- the wedge across a tenon end
	BOOSTER_H = 0.6,        -- child booster seat: its seat above the chair seat it stands on
	BOOSTER_W = 1.6,        -- booster width and depth
	BOOSTER_BACK_H = 1.1,   -- booster back top above its seat
	BOOSTER_ARM_H = 0.5,    -- booster side rails above its seat
	BOOSTER_T = 0.12,       -- booster frame board thickness
	-- table tops (A7): an edge band under a darker border, a brass inlay line, the field; pedestals and bases
	TOP_EDGE_IN = 0.1,      -- edge band (the profile's lower half) in from the top's edge
	TOP_BORDER = 0.25,      -- darker border width round the field
	INLAY_W = 0.05,         -- brass inlay line width
	INLAY_STEP = 0.01,      -- each ring of a top this much below the next ring in: flush to the eye, never coplanar
	TABLE_LEG = 0.3,        -- counter table leg section
	TABLE_LEG_STEP = 4,     -- counter table legs about this far apart along it
	APRON_H = 0.3,          -- counter table apron height under the top
	SPIDER_T = 0.12,        -- the plate under a round top, on its pedestal
	-- leaning ledges and the column rings
	LEDGE_T = 0.25,         -- ledge top board thickness
	LEDGE_EDGE = 0.12,      -- edge band along a ledge's front, the board's lower half set back by it
	LEDGE_STEP = 4,         -- ledge supports about this far apart (at least one at each end)
	LEDGE_POST = 0.25,      -- a free-standing ledge's post section (on the pit rail)
	BRACKET_T = 0.1,        -- wall bracket plate and arm thickness
	CAP_L = 0.1,            -- a foot rail's end cap length
	RING_SEG = 2,           -- a column ring's segments about this long round its outer edge
	RING_BRACKETS = 8,      -- brackets from the column under each ring
	-- lounge banquettes and sofas
	BANQUETTE_BACK_FRAME = 0.5, -- the back frame's depth behind the back cushions
	CUSHION_TOP_GAP = 0.2,  -- back cushion top below the back frame's top
	SHELF_OVER = 0.15,      -- the banquette's top shelf beyond the back frame's front and ends
	-- bar front (C2) and under-bar (C3)
	BAR_OVERHANG = 0.4,     -- bar top beyond the front face
	BUMPER_R = 0.18,        -- padded leather bumper rail along the top's front edge
	FLUTE_R = 0.1,          -- fluted front: reed radius, half proud of the face
	FLUTE_PITCH = 0.4,      -- reed spacing (target; the reeds fill the front evenly)
	KICK_PLATE_H = 0.6,     -- brass kick plate height at the front's foot
	UNDERBAR_CLEAR = 1,     -- the under-bar work deck below the bar top's underside
	SPEED_RAIL_H = 0.7,     -- speed rail's bottom below the work deck
	SPEED_RAIL_T = 0.06,    -- speed rail sheet thickness
	SPEED_BOTTLES = 4,      -- bottles in each station's speed rail
	WELL_D = 0.6,           -- ice well depth into the work deck's station
	MAT_T = 0.05,           -- bar mat thickness
	MAT_RIBS = 3,           -- ribs along a bar mat
	JIGGER_R = 0.08,        -- jigger cup radius; two cups end to end
	JIGGER_H = 0.12,
	GARNISH_CELLS = 4,      -- compartments in a garnish tray
	WASHER_H = 1.4,         -- glass washer height under the work deck
	TOWER_R = 0.15,         -- beer tower column radius
	TOWER_H = 1.2,          -- column height over its drip tray
	TAPS = 3,               -- taps on the tower's head
	TAP_PITCH = 0.4,        -- between taps
	TAP_HANDLE_H = 0.5,     -- tap handle height (generic, unbranded)
	TAP_HANDLE_W = 0.1,
	DRIP_T = 0.06,          -- drip tray thickness
	RACK_T = 0.08,          -- glass rack (a black grid tray) thickness
	RACK_GLASSES = 6,       -- tumblers upside down on each rack
	-- bottles, glasses and bottle service (Props)
	FLUTE_GLASS_R = 0.09,   -- champagne flute bowl radius
	FLUTE_GLASS_H = 0.4,    -- bowl height
	FLUTE_STEM_H = 0.3,     -- stem height over its foot
	FLUTE_STEM_R = 0.025,
	FLUTE_FOOT_R = 0.11,
	FLUTE_FOOT_T = 0.03,
	FLUTES = 4,             -- flutes in a booth's glass set
	CHAMP_R = 0.2,          -- champagne bottle body radius
	CHAMP_H = 0.8,          -- body height
	CHAMP_SHOULDER_H = 0.15, -- shoulder (a narrower step) height
	CHAMP_FOIL_H = 0.15,    -- foil capsule over the neck's top
	SPARKLER_L = 0.35,      -- sparkler stick above the bottle's neck
	SPARKLER_R = 0.02,
	SPARK_R = 0.06,         -- the sparkler's bright tip
	BUCKET_R = 0.45,        -- ice bucket radius
	BUCKET_H = 0.8,         -- bucket height
	BUCKET_BOTTLES = 2,     -- bottles in the ice
	TRAY_RIM = 0.05,        -- presenter tray's brass rim, proud of the tray's edge and top
	TRAY_L = 2.6,           -- presenter tray size
	TRAY_W = 1.6,
	TEALIGHT_R = 0.15,      -- tea-light holder radius
	TEALIGHT_H = 0.2,       -- holder height
	FLAME_R = 0.03,         -- the LED flame
	FLAME_H = 0.08,
	CORDLESS_R = 0.18,      -- cordless table lamp: base and shade radius
	CORDLESS_H = 0.9,       -- lamp height
	CORDLESS_SHADE_H = 0.25,
	CORDLESS_STEM_R = 0.04,
	SPIRIT_W = 0.32,        -- square spirit bottle body side
	SPIRIT_H = 0.75,        -- its body height
	CAP_H = 0.1,            -- a bottle's cap
	-- VIP and the vestibule
	CHAMPAGNE_CELL = 1.6,   -- champagne wall cell width (target; the cells fill the wall evenly)
	CHAMPAGNE_ROWS = 4,     -- shelves of cells, WALL_SHELF_STEP apart
	LECTERN_RISE = 0.3,     -- a lectern's top rises this much from the host's edge to the far edge
	LECTERN_LIP = 0.08,     -- the lip along the top's low edge
	LAMP_ARM = 0.6,         -- banker's lamp arm length over the top
	TABLET_W = 0.8,         -- tablet on a lectern
	TABLET_D = 0.55,
	TABLET_T = 0.04,
	DOOR_PULL_R = 0.05,     -- door pull bar radius
	DOOR_PULL_L = 2.4,      -- pull bar length
	DOOR_PULL_SET = 0.25,   -- pull bar out from the leaf on its standoffs
	DOOR_PULL_IN = 0.8,     -- pull bar in from the leaf's edge
	KICK_PLATE_DOOR = 0.8,  -- a door's brass kick plate height
	COAT_RAIL_Z = 7,        -- coat rail above the floor: long coats clear the counter's back
	COAT_RAIL_R = 0.06,
	HANGERS = 9,            -- hangers along the coat rail
	COAT_EVERY = 2,         -- every second hanger carries a coat
	COAT_W = 1.2,           -- coat across its shoulders
	COAT_T = 0.35,          -- coat thickness
	COAT_L = 3,             -- coat length below the hanger
	HANGER_W = 1,           -- hanger bar width
	HANGER_HOOK = 0.25,     -- hook height above the bar
	TICKETS = 5,            -- ticket stubs in the stack
	TICKET_W = 0.3,
	TICKET_L = 0.5,
	TICKET_T = 0.02,
	JAR_R = 0.2,            -- tip jar
	JAR_H = 0.45,
	READER_W = 0.35,        -- card reader
	READER_D = 0.6,
	READER_H = 0.12,
	PHOTO_TEXT = 1.6,       -- the photo wall's ECLIPSE text height
	PHOTO_MARK_SET = 4,     -- the floor mark out from the photo wall
	PHOTO_MARK = 1.2,       -- floor mark side
	MARK_T = 0.03,          -- floor mark thickness (as a rug layer)
	ACOUSTIC_PANEL = 2,     -- acoustic panel side (target; the panels fill each run evenly)
	ACOUSTIC_GAP = 0.15,    -- between panels
	ACOUSTIC_D = 0.25,      -- a panel's depth off the wall; every other one stands twice as deep
	ACOUSTIC_TOP = 13,      -- top of the panels above the floor: below the rig and the ceiling
	MIRROR_T = 0.1,         -- mirror panel thickness inside the glass
	MIRROR_EVERY = 2,       -- a mirror in every second lounge bay from the first: each sofa group keeps a clear bay to the city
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
-- ECLIPSE's thin LED lines (pit nosings, the door frame, the north glass's mullions and sill): as thin and
-- as proud as a diffuser.
Kit.Detail.CLUB_LINE = Kit.Detail.DIFFUSER_T
-- ECLIPSE's table pucks (item 15; Club.tablePuck; the user chose option B, no shadows, then a brighter, wider pool:
-- the whole top, the glasses and hands, the guests' faces faintly, the floor dark). The puck: palm-sized, twice a
-- tea light's holder across, as tall as its radius, a third of a cordless lamp's height, so it reads as a fitting,
-- not a lamp.
Kit.Detail.PUCK_R = 2 * Kit.Detail.TEALIGHT_R
Kit.Detail.PUCK_H = Kit.Detail.PUCK_R
-- Where a tea light stands on the top, the puck stands beside it on the side away from the guests (the way the
-- seats face), a tea light's radius clear of its holder: its centre PUCK_SET from the tea light's. On a VIP rail
-- table that leaves the puck's edge just inside the rail edge.
Kit.Detail.PUCK_GAP = Kit.Detail.TEALIGHT_R
Kit.Detail.PUCK_SET = Kit.Detail.TEALIGHT_R + Kit.Detail.PUCK_GAP + Kit.Detail.PUCK_R
-- A puck light's reach: this fraction of its height over the floor (seven eighths). The lights cast no shadows, so
-- they pass through the top; ending the range short of the floor straight under the light (its nearest point)
-- keeps the whole floor out of it, where the falloff has reached zero anyway.
Kit.Detail.PUCK_REACH = 7 / 8
-- The pucks' lights sit in the puck's diffuser (PUCK_H / 2 over the top), in the club's LED white, with no shadows
-- (the user); Kit.light's defaults are the warm LightColor and shadows on, so each entry names both. A brighter
-- light does not brighten the puck itself (its glow is the LedWhite Neon's), so the puck gets no more glare.
-- Bar-height tops (high-tops, standing tops, VIP rail tables): one PointLight, its Range PUCK_REACH of its height
-- over the floor: the whole top, glasses and hands, a standing guest's face faintly, the stool seats' front edges
-- dimly, the floor not at all. Brightness five times the dim first test's (the user: brighter, the table still
-- nearly black from the pit edge).
Kit.Light.TablePuck = { class = "PointLight", Color = Kit.LightColorLed, Brightness = 2.5,
	Range = Kit.Detail.PUCK_REACH * (Plan.COUNTER_Z + Kit.Detail.PUCK_H / 2), Shadows = false }
-- Low tables (the banquettes' cocktail tables, the sunken lounge's coffee tables), the top: a PointLight, its Range
-- PUCK_REACH of its height over the floor: most of the top round the puck, the floor not at all. Brightness as
-- TablePuck's.
Kit.Light.TablePuckLow = { class = "PointLight", Color = Kit.LightColorLed, Brightness = Kit.Light.TablePuck.Brightness,
	Range = Kit.Detail.PUCK_REACH * (Plan.LOUNGE_TABLE_H + Kit.Detail.PUCK_H / 2), Shadows = false }
-- Low tables, everything above the top: a SpotLight shining up (a Kit.cylinder's axis is its local X, so its Right
-- face looks up). Angle 150: its edge rises 15 degrees over the horizontal, so it reaches hands and glasses just
-- over the top and every face round the table, and never turns down to the top or the floor. Range an avatar's
-- height: the seated guests' faces get its faint end; the ceiling is far out of it. Below the top light's
-- Brightness: faces faintly.
Kit.Light.TablePuckUp = { class = "SpotLight", Face = Enum.NormalId.Right, Color = Kit.LightColorLed, Brightness = 1.5,
	Range = Plan.AVATAR_H, Angle = 150, Shadows = false }
-- A moving head's swing: the farthest any part of its tilting head reaches from the tilt axis, across the axis
-- (the bezel's rim under the snout, the lens's rim under the bezel, the body's back corner over its fins).
do
	local d = Kit.Detail
	local belowAxis = d.HEAD_BODY_H / 2 + d.HEAD_SNOUT_H
	d.HEAD_SWING = math.max(math.sqrt((d.HEAD_SNOUT_R + d.HEAD_BEZEL) ^ 2 + belowAxis ^ 2),
		math.sqrt(d.HEAD_LENS_R ^ 2 + (belowAxis + d.HEAD_LENS_T) ^ 2),
		math.sqrt((d.HEAD_BODY_D / 2) ^ 2 + (d.HEAD_BODY_H / 2 + d.HEAD_FIN_H) ^ 2))
	-- A moving head's hang: from the underside it hangs from to its lowest point at any tilt, stacked as
	-- Club.movingHead builds it (the clamp's bottom plate, the bolt, the base, the pan bearing, the yoke's
	-- crossbar, its arm down to the tilt axis, the swing).
	d.HEAD_HANG = d.CLAMP_T + d.HANG_BOLT_L + d.HEAD_BASE_H + d.HEAD_BEARING_H + d.HEAD_YOKE_T + d.HEAD_ARM_H
		- d.HEAD_ARM_W / 2 + d.HEAD_SWING
	-- The halo's underside: the heads hung from it swing down to CLUB_RIG_MIN_Z plus HALO_LIFT, no lower.
	d.HALO_Z = Plan.CLUB_RIG_MIN_Z + d.HEAD_HANG + d.HALO_LIFT
	-- The halo's top (its clamps' top plates over the band): it stays HALO_CEIL_CLEAR under the corona's plane
	-- (a diffuser under the ceiling).
	d.HALO_TOP = d.HALO_Z + d.HALO_D + d.CLAMP_T
	assert(Plan.Z_LOWER_CEIL - d.DIFFUSER_T - d.HALO_TOP >= d.HALO_CEIL_CLEAR,
		"Kit: the halo's top is within HALO_CEIL_CLEAR of the corona's plane")
	-- A line-array cabinet's height: an array's bumper tops out level with the halo's underside (HALO_Z), so
	-- the rig reads as one plane, and the array (bumper, cabinets, and the last cabinet's front edge dropping
	-- as it turns down) fills the band from there to the rig's lowest point over a walkable floor.
	local lastTurn = math.rad(d.ARRAY_TILT + (d.ARRAY_CABS - 1) * d.ARRAY_SPLAY)
	d.ARRAY_CAB_H = (d.HALO_Z - Plan.CLUB_RIG_MIN_Z - d.ARRAY_BUMPER_T - d.ARRAY_CAB_D * math.sin(lastTurn)) / d.ARRAY_CABS
end
-- The plaque's text is as sharp as the wordmark's.
Kit.Detail.PLAQUE_PPS = Kit.Detail.WORDMARK_PPS
-- The seconds the lasers' fan (and the heads' burst opening) fades out over after a burst ends: half the motion's
-- smoothing (the user: 0.75 s, so the lasers show about 32% of the set at the same burst rate); never under a flash
-- gap (1 / FLASH_MAX_RATE), so it never reads as a flash.
Kit.Detail.LASER_FADE = Kit.Detail.MOTION_SMOOTH / 2
assert(Kit.Detail.LASER_FADE >= 1 / Kit.Detail.FLASH_MAX_RATE,
	"Kit: LASER_FADE is shorter than a flash gap (1 / FLASH_MAX_RATE)")
-- The lasers' design floor: a standing head on a counter-height top on the VIP ledge (players climb; the
-- highest standable surface in the club, level with the DJ console on its plinth), plus the head clearance.
-- Every emitter's lens stands at or above it; the per-beam gate samples the real surfaces.
Kit.Detail.LASER_MIN_Z = Plan.VIP_RISE + Plan.COUNTER_Z + Plan.AVATAR_H + Kit.Detail.LASER_HEAD_CLEAR
-- The fan's lowest tilt (degrees above level): from the DJ stacks' tops (the lasers stand on them), a beam
-- reaches the ceiling before it passes the vestibule's east wall, so it never runs over the club's 10-high
-- climbable tops near the west wall (the vestibule's parked inner door, the service back-bar), where a head
-- would rise to a lower beam (the per-beam gate found them).
Kit.Detail.LASER_RISE = math.deg(math.atan2(Plan.Z_LOWER_CEIL - Plan.DJ_PLINTH - Plan.SPEAKER_H,
	Plan.CLUB_LASERS[1][1] - Plan.VESTIBULE[3]))
-- A beam's longest reach: the diagonal of the club's box (west wall to the east glass, partition to the north
-- glass, floor to ceiling), so a ray that hits nothing still ends inside the club.
Kit.Detail.LASER_MAX_REACH = Vector3.new(Plan.PLATE - Plan.GLASS_IN - Plan.INT_X - Plan.INT_WALL,
	Plan.PLATE - Plan.GLASS_IN - Plan.PARTITION_Y - Plan.PARTITION_T, Plan.Z_LOWER_CEIL - Plan.Z_LOWER).Magnitude
-- The colour wash (item 17). A head's reach at rest: its light dies out at the pit floor (straight down from the
-- rig's lowest point), so it rims heads and shoulders from above and leaves the floor dark.
Kit.Detail.WASH_RANGE = Plan.CLUB_RIG_MIN_Z - (Plan.Z_LOWER - Plan.PIT_DEPTH)
-- A beam's visible end: it fades out this far over the floor it aims at (ClubRig takes the pit's or the VIP
-- ledge's), a standing head plus the laser rule's clearance, so no shaft reaches eye level.
Kit.Detail.BEAM_HEAD_CLEAR = Plan.AVATAR_H + Kit.Detail.LASER_HEAD_CLEAR
-- The haze column over the pit (the user: "it should encompass the entire dance floor"): its puffs' centres from
-- half a puff over the pit floor up to the halo's underside, and (Build) half a puff in from the pit's rim, so the
-- puffs fill the pit rim to rim and floor to halo and the dancers stand in it, not under it.
Kit.Detail.HAZE_WASH_LO = Plan.Z_LOWER - Plan.PIT_DEPTH + Kit.Detail.HAZE_SIZE / 2
-- A par can (item 17) hangs well within a head's hang, so it stays above CLUB_RIG_MIN_Z.
assert(Kit.Detail.CLAMP_T + Kit.Detail.HANG_BOLT_L + Kit.Detail.PAR_L + 2 * Kit.Detail.HEAD_LENS_T
	<= Kit.Detail.HEAD_HANG,
	"Kit: a par can hangs lower than a moving head")
-- A straight-down shaft's length: from the rig's lowest point to its end plane over the pit floor (BEAM_HEAD_CLEAR).
Kit.Detail.BEAM_REF_LEN = Plan.CLUB_RIG_MIN_Z - (Plan.Z_LOWER - Plan.PIT_DEPTH + Kit.Detail.BEAM_HEAD_CLEAR)
-- The length past which a shaft stops widening and thins (BEAM_CAP straight-down shafts).
Kit.Detail.BEAM_CAP_LEN = Kit.Detail.BEAM_CAP * Kit.Detail.BEAM_REF_LEN
-- The soft head beams ease in and out over the motion's smoothing (MOTION_SMOOTH), never under a flash gap.
Kit.Detail.HEAD_BEAM_EASE = Kit.Detail.MOTION_SMOOTH
assert(Kit.Detail.HEAD_BEAM_EASE >= 1 / Kit.Detail.FLASH_MAX_RATE,
	"Kit: HEAD_BEAM_EASE is shorter than a flash gap (1 / FLASH_MAX_RATE)")
Kit.Detail.HAZE_WASH_HI = Kit.Detail.HALO_Z
assert(Kit.Detail.HAZE_WASH_HI > Kit.Detail.HAZE_WASH_LO, "Kit: the wash's haze band is empty")
-- A bar's seconds at the nominal tempo (60 seconds a minute); the phrase bounds and the crossfade are bars of it.
Kit.Detail.WASH_BAR = Kit.Detail.WASH_BEATS * 60 / Kit.Detail.WASH_BPM
-- The crossfade never reads as a flash: it is longer than a flash gap.
assert(Kit.Detail.WASH_FADE_BARS * Kit.Detail.WASH_BAR >= 1 / Kit.Detail.FLASH_MAX_RATE,
	"Kit: the wash's crossfade is shorter than a flash gap (1 / FLASH_MAX_RATE)")
-- The lounge's back top: as UMBRA's club chairs, below a seated chin.
Kit.Detail.LOUNGE_BACK_H = Kit.Detail.CLUB_BACK_H
-- A ledge's foot rail: as round as the bar foot rail is square.
Kit.Detail.LEDGE_RAIL_R = Kit.Detail.FOOT_RAIL / 2
-- The speed rail: as deep as a bottle is wide, with a seam either side.
Kit.Detail.SPEED_RAIL_D = 2 * Kit.Detail.BOTTLE_R + 2 * Kit.Detail.SEAM_W

-- HWA lower and UMBRA furniture, fittings and dressing (phase 5c2; furniture-design.md). One entry per value, each with
-- its reason; derived where it relates to an existing value.
do
	local d = Kit.Detail
	-- the Korean modern chair (A1, A2): legs, aprons and stretchers as the counter stool's
	d.CREST_H = 0.3            -- crest rail's height at the back's top
	d.CREST_T = d.STRETCHER    -- its thickness: a stretcher's, so the back reads as one frame
	d.CREST_ARC = 0.125        -- the fraction of a turn the crest curves through: an eighth, bowed back inside the chair
	d.CREST_SEGS = 4           -- mitred pieces round the crest's curve
	d.BACK_RAIL_H = 0.2        -- the mid rail under the back cushion, over the seat
	d.WEAR_INSET = 0.3         -- an A6 sit-zone panel in from its cushion's edges
	d.ARM_W = 0.25             -- a chair arm's width
	d.ARM_T = d.STRETCHER      -- its thickness under the cap: a stretcher's
	d.ARM_CAP_T = 0.06         -- the padded cap on an arm
	d.CHAIR_ARM_RISE = (Plan.TABLE_TOP_Z - Plan.SEAT_Z) / 2 -- an arm's top over the seat: half way to a table top's
	                           -- underside, so the arms slide under the top
	-- the detailed grill table (A7-A10) and hood (item 7)
	d.GRILL_WELL_MARGIN = 0.25 -- the stainless well plate's square beyond the grill's hole, each way
	d.GRILL_KNOB_R = 0.1       -- a burner knob's radius on the gas cabinet's end
	d.GRILL_KNOB_L = 0.12      -- its length out of the cabinet
	d.GRILL_KNOB_SET = 0.5     -- the knobs' centres under the top's underside
	d.GRILL_DRAWER_D = 1.2     -- an end drawer's depth along the table (A9)
	d.GRILL_DRAWER_H = 0.35    -- its height under the top
	d.GRILL_DRAWER_INSET = 0.6 -- its front in from each long edge
	d.BAG_HOOK_W = 0.2         -- a bag hook's plate under the top (A10)
	d.BAG_HOOK_DROP = 0.35     -- the hook's prong down from the top's underside
	d.HOOD_BAFFLE_H = 0.2      -- the detailed hood's inner baffle ring under the diffuser: height
	d.HOOD_BAFFLE_W = 0.2      -- and width in from the hood's wall
	d.HOOD_FILTER_PITCH = 0.45 -- filter grille bars under the baffle, this far apart
	d.HOOD_DUCT_R = 0.5        -- the lowest telescoping duct section's radius over the hood
	d.HOOD_DUCT_STEP = 0.08    -- each section up this much narrower
	d.HOOD_DUCT_SECTIONS = 3   -- duct sections over half the rod's length
	-- the full banchan spread (B1, B4, B6, B7, B8) and the props
	d.SPOON_L = 0.9            -- spoon length, lying across the table
	d.SPOON_BOWL_R = 0.1       -- its bowl's radius
	d.SPOON_W = 0.05           -- its handle's width
	d.SPOON_T = 0.03           -- its thickness
	d.REST_L = 0.3             -- chopstick rest length, along the table
	d.REST_W = 0.12            -- its width
	d.REST_H = 0.06            -- its height: the chopsticks lie on it
	d.RICE_BOWL_R = 0.3        -- a stainless rice bowl's radius
	d.RICE_BOWL_H = 0.25       -- its height over the foot
	d.CUP_R = 0.18             -- a stainless water cup's radius
	d.CUP_H = 0.35             -- its height
	d.BASKET_R = 0.35          -- the ssam basket's radius
	d.BASKET_H = 0.15          -- its height
	d.LETTUCE_LEAVES = 3       -- lettuce leaves laid in it
	d.LETTUCE_L = 0.55         -- a lettuce leaf's length
	d.LETTUCE_W = 0.35         -- its width
	d.LETTUCE_T = 0.03         -- its thickness
	d.LETTUCE_FAN = 30         -- degrees each leaf turns past the one under it
	d.SAUCE_R = 0.14           -- a sauce dish's radius
	d.SAUCE_H = 0.08           -- its height
	d.SAUCE_PITCH = 2 * d.SAUCE_R + d.SEAM_W -- the sauce trio's dishes this far apart: a seam between them
	d.PLATTER_L = 0.9          -- the meat platter's length along the table: it fits between two places' cups
	d.PLATTER_W = d.SLICE_L    -- its width: as a slice is long, the slices laid across it
	d.PLATTER_SLICES = 4       -- slices fanned on it
	d.SCISSORS_L = 0.7         -- kitchen scissors' length
	d.SCISSORS_W = 0.08        -- a blade's width
	d.SCISSORS_T = 0.03        -- a blade's thickness
	d.SCISSORS_OPEN = 20       -- degrees the blades stand open
	d.CALL_R = 0.15            -- the call button's base radius (B5)
	d.CALL_H = 0.06            -- its height
	d.NAPKIN_L = 0.6           -- the napkin box's length (B7)
	d.NAPKIN_W = 0.4           -- its width
	d.NAPKIN_H = 0.3           -- its height
	d.NAPKIN_TUFT = 0.15       -- the tissue standing out of it
	d.UTENSIL_BOX_L = 0.7      -- the utensil box's length (B8): it fits the end of the table
	d.UTENSIL_BOX_W = 0.35     -- its width
	d.UTENSIL_BOX_H = 0.35     -- its height
	d.MENU_CARD_W = 0.5        -- the standing menu card's width (B6)
	d.MENU_CARD_H = 0.7        -- its height
	d.MENU_CARD_T = 0.03       -- its thickness
	d.MENU_CARD_BASE = 0.15    -- its slotted base's depth (half as high)
	d.NUMBER_BASE_R = 0.12     -- the table number's stand (L2): base radius
	d.NUMBER_BASE_T = 0.03     -- base thickness
	d.NUMBER_STEM_R = 0.02     -- stem radius
	d.NUMBER_STEM_H = 0.35     -- stem height
	d.NUMBER_PLATE_W = 0.3     -- the number plate's width
	d.NUMBER_PLATE_T = 0.03    -- its thickness
	d.NUMBER_PLATE_H = 0.2     -- its height
	d.SHOT_R = 0.08            -- a soju shot glass's radius (B4)
	d.SHOT_H = 0.15            -- its height
	d.SETTING_GAP = 0.1        -- between the pieces in a row across a table's end
	d.TRIVET = 0.8             -- the dolsot's walnut trivet, square: it fits between two places' cups
	d.TRIVET_T = 0.05          -- its thickness
	d.DOLSOT_R = 0.32          -- the stone pot's radius
	d.DOLSOT_H = 0.3           -- its height
	d.ONGGI_SHOULDER = 0.75    -- an onggi jar's shoulder as a fraction of its radius
	d.ONGGI_LID = 0.6          -- its lid as a fraction of its radius
	d.ONGGI_LID_H = 0.08       -- its lid's height
	d.DECANTER_W = 0.35        -- a square decanter's side
	d.DECANTER_H = 0.5         -- its body's height
	d.STOPPER_R = 0.08         -- its stopper's radius
	d.STOPPER_H = 0.12         -- its stopper's height
	d.CIGAR_L = 0.8            -- a cigar box's length
	d.CIGAR_W = 0.5            -- its width
	d.CIGAR_H = 0.25           -- its height
	d.CARD_L = 0.35            -- a playing card's length
	d.CARD_W = 0.25            -- its width
	d.CARD_T = 0.01            -- one card's thickness
	d.CARD_DECK_H = 0.1        -- the deck's height
	d.CHIP_R = 0.1             -- a poker chip's radius
	d.CHIP_H = 0.2             -- the tallest stack
	d.CHIP_STEP = 0.05         -- each next stack this much shorter
	d.GRAMO_W = 0.9            -- the gramophone's body, square (F2)
	d.GRAMO_H = 0.35           -- its height
	d.GRAMO_PLATTER_R = 0.35   -- its turntable's radius
	d.GRAMO_CRANK = 0.25       -- the winding crank out of its side
	d.GRAMO_HORN = 3           -- tubes widening up the horn
	d.GRAMO_HORN_L = 0.9       -- the horn's rise and reach
	d.GRAMO_BELL_R = 0.35      -- the bell's radius at its mouth
	d.FRAME_W = 0.15           -- a picture frame's member width (F5)
	d.FRAME_D = 0.1            -- its depth off the wall
	-- seating and casework
	d.WING_D = 0.8             -- a wing chair's wings, deep in front of its back
	d.SIDEBOARD_LEG_H = 0.8    -- a sideboard's legs' height under its body
	d.SIDEBOARD_DRAWER_H = 0.6 -- its drawer row's height under the top
	d.LIFT_PULL_W = 0.6        -- a pull's length: a drawer's, a door's, a lift seat's (A10)
	d.VITRINE_BASE_H = 1       -- a lit glass cabinet's solid base
	d.VITRINE_CAP_H = 0.4      -- its cap over the glass, hiding the glow
	d.VITRINE_RAIL_DROP = 0.5  -- its hanging rails under the cap (the aging cabinet's cuts)
	d.SHELF_BAY = d.PANEL_W    -- wall shelving's uprights about this far apart: a front panel's width
	d.LADDER_RAIL_SET = 0.4    -- the library ladder's rail out from the shelves' front
	d.LADDER_W = 1.6           -- the ladder's width
	d.LADDER_STILE = 0.15      -- its stiles' section
	d.LADDER_RUNG = 1          -- its rungs about this far apart
	d.LADDER_WHEEL_R = 0.12    -- its wheels' radius
	d.SLAT_PITCH = 0.8         -- a slatted screen's slats about this far apart
	d.SLAT_W = 0.3             -- a slat's width
	d.SLAT_T = 0.4             -- its depth: half the screen's
	d.HWA_PLANTER_H = d.UMBRA_POT_H -- an HWA planter box's height: as UMBRA's pots
	d.FLOOR_LAMP_BASE = Plan.UMBRA_LAMP_S -- a floor lamp's base plate, square: its plan footprint
	d.FLOOR_LAMP_STEM = 0.12   -- its stem's section
	d.FLOOR_LAMP_H = 5         -- its shade's top over the floor: over a seated reader's head
	d.FLOOR_LAMP_ARM = 1.2     -- a reading lamp's arm out from the stem
	d.LAMP_STEM = 0.1          -- a detailed table lamp's stem section
	d.LAMP_FOOT_T = 0.1        -- its foot's thickness
	d.LAMP_CAP_T = 0.05        -- the cap on a square shade
	d.LAMP_FINIAL = 0.15       -- the finial over the cap
	d.LAMP_FRINGES = 10        -- fringe strips round a fringe lamp's shade (F6)
	d.FRINGE_L = 0.25          -- a strip's length below the shade's rim
	d.FRINGE_W = 0.12          -- its width
	d.FRINGE_T = 0.02          -- its thickness
	d.PICTURE_PLATE = 0.3      -- the picture light's wall plate, square (item 9)
	d.PICTURE_ARM = 0.8        -- its arm out from the wall
	d.PICTURE_BAR = 0.15       -- its bar's section
	d.PICTURE_BAR_L = 2.4      -- the bar's length along the wall
	d.KUMIKO_W = 0.06          -- a kumiko muntin's width on a screen panel (E3)
	d.KUMIKO_D = 0.15          -- its depth: inside the screen's frame
	d.KUMIKO_PITCH = 2         -- its rows about this far apart
	d.MIRROR_BAY = 8           -- a back-bar mirror panel about this wide (C5)
	d.MIRROR_FRAME_W = 0.12    -- its brass frame's members
	d.MIRROR_GAP = 0.1         -- between a mirror's frame and the shelf or glow above and below it
	-- the communal trench (E2), the duct (E5), louvres (E7), downlights (item 5)
	d.LINER_T = 0.05           -- the trench's stainless liner
	d.TRENCH_LEDGE_L = 1.2     -- the raised plate ledge beyond each end of the trench: inside TRENCH_INSET
	d.TRENCH_LEDGE_H = 0.3     -- its height over the counter
	d.HOOK_POST = 0.1          -- the tongs rail's posts and rail section
	d.HOOK_RAIL_H = 1.2        -- the rail's top over the ledge: the tongs hang clear of it
	d.HOOK_TONGS = 2           -- tongs hanging on each rail
	d.LOUVRE_FRAME = 0.1       -- a louvre panel's frame members
	d.LOUVRE_H = 0.25          -- its depth (and its blades')
	d.LOUVRE_T = 0.04          -- a blade's thickness
	d.LOUVRE_PITCH = 0.2       -- the blades about this far apart
	d.LOUVRE_TILT = 30         -- degrees each blade is turned
	d.DOWNLIGHT = 1            -- a hidden downlight's trim ring, square
	d.DOWNLIGHT_RING = 0.12    -- the ring's width
	d.DOWNLIGHT_H = 0.15       -- its depth, the lit square recessed this far up in it
	d.DUCT_SKIN = 0.05         -- the duct's sheet
	d.DUCT_H = math.max(d.LOUVRE_H, d.DOWNLIGHT_H) + d.DUCT_SKIN -- the duct's depth: the least that houses a louvre
	                           -- panel or a downlight's ring in its underside (item 21: as shallow as possible)
	d.DUCT_HANG = 0.5          -- the duct's top under the ceiling, on its hangers
	d.DUCT_SEG = 8             -- its segments about this long
	d.DUCT_COLLAR_W = 0.2      -- a joint collar's width along the duct
	d.DUCT_HANGER_IN = 1       -- the end hangers in from the duct's ends
	-- UMBRA: fireplace (F3), piano, fans (F7)
	d.FIRE_SURROUND_D = Plan.UMBRA_LIBRARY_D -- the fireplace surround's depth off its wall: set into the library
	d.FIRE_HEARTH_D = Plan.UMBRA_HEARTH_D -- the raised hearth in front of it
	d.FIRE_HEARTH_H = 0.5      -- the hearth's height
	d.FIRE_JAMB = 1            -- a jamb's width beside the opening
	d.FIRE_OPEN_H = 3          -- the opening's height over the hearth
	d.FIRE_SURROUND_H = 5      -- the surround's top over the hearth: the mantel at shoulder height
	d.FIRE_BED_IN = 0.3        -- the ember bed in from the jambs and the firebox's back
	d.FIRE_LOGS = 3            -- logs on the embers
	d.FIRE_LOG_R = 0.15        -- a log's radius
	d.PIANO_W = Plan.UMBRA_PIANO_W -- the baby grand's case across the keyboard: its plan footprint
	d.PIANO_L = Plan.UMBRA_PIANO_L -- its case from the keyboard's edge to the tail
	d.PIANO_KEYS_Z = Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T -- the keys' top over the floor: a table top's, for a seated R15
	d.PIANO_KEYBED_H = 0.4     -- the keybed under the keys
	d.PIANO_CASE_RISE = 0.6    -- the case's rim over the keys
	d.PIANO_KEYS_D = 0.9       -- the keyboard's depth into the case
	d.PIANO_KEY_T = 0.1        -- the white keys' thickness
	d.PIANO_SHARP_H = 0.08     -- the sharps over them
	d.PIANO_SHARPS = 12        -- sharps along the keyboard
	d.PIANO_CHEEK = 0.2        -- a cheek block at each end of the keys
	d.PIANO_FALL_T = 0.1       -- the fallboard behind the keys
	d.PIANO_DESK_H = 0.8       -- the music desk's height
	d.PIANO_DESK_SET = 0.3     -- the desk behind the fallboard
	d.PIANO_DESK_TILT = 15     -- degrees the desk leans back
	d.PIANO_STEPS = 6          -- slices stepping the case's curved side
	d.PIANO_TAIL = 0.35        -- the case's width at the tail, a fraction of its width
	d.PIANO_LID_T = 0.08       -- the lid's thickness
	d.PIANO_LID_OPEN = 35      -- degrees the lid stands open on its stick
	d.PIANO_LEG = 0.35         -- a leg's section at the top
	d.PIANO_LEG_FOOT = 0.22    -- at the foot
	d.PIANO_LEG_IN = 0.4       -- the legs in from the case's edges
	d.PIANO_CASTER_R = 0.1     -- a brass caster's radius
	d.PIANO_LYRE_W = 0.5       -- the lyre's width
	d.PIANO_PEDAL_Z = 0.4      -- the pedal box's top over the floor
	d.PIANO_PEDAL_L = 0.3      -- a pedal's length out of the box
	d.FAN_DROP = 1.5           -- a ceiling fan's motor under the ceiling (F7)
	d.FAN_MOTOR_R = 0.35       -- its motor's radius
	d.FAN_MOTOR_H = 0.4        -- its height
	d.FAN_BLADES = 5           -- blades round it
	d.FAN_ARM_IN = 0.6         -- a blade's arm from the motor out to here
	d.FAN_R = Plan.UMBRA_FAN_R -- the blades' tips' radius: the plan's
	d.FAN_BLADE_W = 0.5        -- a blade's width
	d.FAN_BLADE_T = 0.06       -- its frame's depth (the wicker half of it)
	d.FAN_FRAME_W = 0.05       -- its frame's width
	-- the private rooms (E3, A16, A17)
	d.BYEONG_PANELS = 6        -- a byeongpung's panels
	d.BYEONG_H = d.BOOTH_BACK_H -- its height: a booth back's, over a seated head
	d.BYEONG_FRAME = 0.12      -- its frames' members
	d.COAT_RACK_BASE = 1.2     -- a coat rack's base plate, square
	d.COAT_RACK_POST = 0.2     -- its post's section
	d.COAT_RACK_H = Plan.AVATAR_H -- its post's top: a standing avatar's height
	d.COAT_HOOKS = 4           -- hooks round the post
	d.COAT_HOOK_L = 0.3        -- a hook's reach
	d.COAT_HOOK_DROP = 0.3     -- the hooks under the post's top
	d.COAT_RACK_COATS = 2      -- coats on a rack
	d.NOSING_W = 0.3           -- the platform's nosing width on its open edges
	d.NOSING_H = 0.3           -- its depth, its top flush with the deck
	d.NOSING_OVER = 0.1        -- its overhang over the riser
	d.PLATFORM_BOARD = d.PLANK / 2 -- the platform's deck boards: half UMBRA's walnut planks
	d.SOBAN_LEG = 0.3          -- the soban's short legs at the top
	d.SOBAN_LEG_FOOT = 0.2     -- at the foot, on carved feet
	d.TASSEL = 0.25            -- a floor cushion's corner tassel's length
	d.TASSEL_W = 0.06          -- its section
	d.SIDEBOARD_H = Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T -- a room sideboard's top: level with the grill tables' tops
	d.ROOM_ART_W = Plan.SEAT_PITCH -- a private room's wall art piece along its side wall: one place at the table
	d.ROOM_ART_H = 3           -- its height
	d.ROOM_ART_Z = d.BYEONG_H  -- its foot over the floor: over a seated head, as the byeongpung's top
	-- the all-zone items (I2, I3, I5, I6, I7, I9, E6) built at the later steps
	d.PANELLING_SLAT = 0.4     -- I2 walnut panelling slats' width; it stops where registered pieces stand (no plan depth)
	d.PANELLING_D = 0.1        -- the panelling off its wall
	d.PANELLING_REVEAL = 0.05  -- the brass reveal between slats
	d.SKIRTING_H = 0.5         -- I3 skirting height
	d.SKIRTING_D = 0.08        -- its depth off the wall
	d.CROWN_H = 0.4            -- I3 crown moulding's height under the ceiling
	d.CROWN_D = 0.15           -- its depth off the wall
	d.CLAD_BAND_H = d.RING_H   -- I5 column cladding's brass bands: as the columns' rings
	d.CLAD_BASE_H = 1          -- its stone base's height
	d.CLAD_PROUD = d.RECESS    -- no further out than the column's rings (DECISIONS: decor, no registration)
	d.SERVICE_R = 0.25         -- I6 a sprinkler's or detector's plate radius
	d.SERVICE_T = 0.06         -- its depth under the ceiling
	d.SERVICE_GRILLE = 1       -- a speaker grille's or diffuser's square side
	d.EXIT_SIGN_W = 1.2        -- I7 exit sign's width
	d.EXIT_SIGN_H = 0.4        -- its height
	d.EXIT_SIGN_T = 0.1        -- its thickness
	d.EXIT_SIGN_DROP = 0.6     -- it hangs this far under the ceiling on its rods
	d.EXIT_SIGN_TEXT = 0.25    -- its text's height
	d.THRESHOLD_W = 0.4        -- I9 threshold strip's width
	d.INLAY_TILE = 1           -- E6 floor inlay's tiles' side
	d.INLAY_PLATE = 2          -- its brass logo plate's side
end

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

-- Cylinder of radius r from plan point (x0, y0, z0) to (x1, y1, z1), its ends square to its axis.
function Kit.tube(parent, name, x0, y0, z0, x1, y1, z1, r, finish, opts)
	local a, b = Kit.world(x0, y0, z0), Kit.world(x1, y1, z1)
	local d = b - a
	-- lookAt needs an up vector off the axis
	local up = math.abs(d.X) + math.abs(d.Z) < math.abs(d.Y) and Vector3.xAxis or Vector3.yAxis
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(d.Magnitude, 2 * r, 2 * r)
	-- a cylinder's axis is its local X: a quarter turn about Y puts it on lookAt's forward
	p.CFrame = CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.pi / 2, 0)
	Kit.finish(p, finish, opts)
	p.Parent = parent
	return p
end

-- The joint rule (the user, 2026-10-30; binding, and checked by phase 5j's joints gate): linear members that meet
-- (trims, nosings, reveals, rims, frames, rails, strips, collars) are sized from shared corner points so their ends
-- meet flush on one plane at one height: no gap, no overlap that z-fights. Kit.trimRun builds such a run.
-- Kit.trimRun(parent, name, pts, normal, w, d, finish, opts): members w wide (in the run's plane, across each
-- member) and d deep (along `normal`, the plane's normal as a plan vector {x, y, z}), centred on the plan points pts
-- ({x, y, z} each) in order; opts.closed joins the last point to the first. At every corner the odd members (first,
-- third, ...) run on past the point by w / 2 and the even ones stop w / 2 short, butting against them, so the outer
-- faces meet flush; a free end stops on its point. Corners are right angles (a closed run has an even number of
-- members). opts also passes Kit.finish's options (decor, className, ...). Returns the members in order.
function Kit.trimRun(parent, name, pts, normal, w, d, finish, opts)
	opts = opts or {}
	local n = #pts
	local count = opts.closed and n or n - 1
	assert(not opts.closed or count % 2 == 0, "Kit.trimRun: a closed run needs an even number of members")
	local up = Vector3.new(normal[1], normal[3], -normal[2])
	local out = {}
	for i = 1, count do
		local p, q = pts[i], pts[i % n + 1]
		local a, b = Kit.world(p[1], p[2], p[3]), Kit.world(q[1], q[2], q[3])
		local u = (b - a).Unit
		local e = i % 2 == 1 and w / 2 or -w / 2
		local e0 = (opts.closed or i > 1) and e or 0
		local e1 = (opts.closed or i < count) and e or 0
		a, b = a - u * e0, b + u * e1
		local m = Instance.new(opts.className or "Part")
		m.Name = name
		m.Size = Vector3.new(w, d, (b - a).Magnitude)
		m.CFrame = CFrame.lookAt((a + b) / 2, b, up)
		Kit.finish(m, finish, opts)
		m.Parent = parent
		table.insert(out, m)
	end
	return out
end

-- A closed ring of trim w wide round the inside of plan rect r, from z0 to z1 (Kit.trimRun): its outer faces on r.
function Kit.trimRect(parent, name, r, z0, z1, w, finish, opts)
	local h, z = w / 2, (z0 + z1) / 2
	local o = table.clone(opts or {})
	o.closed = true
	return Kit.trimRun(parent, name, { { r[1] + h, r[2] + h, z }, { r[3] - h, r[2] + h, z }, { r[3] - h, r[4] - h, z },
		{ r[1] + h, r[4] - h, z } }, { 0, 0, 1 }, w, z1 - z0, finish, o)
end

-- A closed frame of members w wide and d deep in the upright plane centred on c across plan `axis` ("x": the plane
-- runs along plan x at y = c; "y": along plan y at x = c), its outer edges a0..a1 along it and z0..z1 (Kit.trimRun).
function Kit.trimFrame(parent, name, axis, a0, a1, c, z0, z1, w, d, finish, opts)
	local h = w / 2
	local function pt(a, z)
		return axis == "x" and { a, c, z } or { c, a, z }
	end
	local o = table.clone(opts or {})
	o.closed = true
	return Kit.trimRun(parent, name, { pt(a0 + h, z0 + h), pt(a1 - h, z0 + h), pt(a1 - h, z1 - h), pt(a0 + h, z1 - h) },
		axis == "x" and { 0, 1, 0 } or { 1, 0, 0 }, w, d, finish, o)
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

-- Structural lock: the fixed architecture people walk on, lean on or look through (floors,
-- slabs, columns, walls, facades, glass, stairs, guards, the core, the context towers).
-- Kit.structural(target) marks target, when it is a BasePart, and every BasePart under it with
-- the attribute named Kit.STRUCTURAL and sets Locked, so the Studio editor can't select or
-- drag it; scripts are unaffected. It asserts each one is Anchored, and returns target.
-- Nothing is locked by default: the constructors that build structure call it, and anything
-- that opens or moves, gives light or sound, or is furniture, fittings or props stays
-- editable. The locks gate (studio/gates/locks.luau) decides structural by the attribute.
Kit.STRUCTURAL = "Structural"

function Kit.structural(target)
	local list = target:GetDescendants()
	table.insert(list, target)
	for _, p in list do
		if p:IsA("BasePart") then
			if not p.Anchored then
				error("Kit.structural: " .. p:GetFullName() .. " is not anchored")
			end
			p:SetAttribute(Kit.STRUCTURAL, true)
			p.Locked = true
		end
	end
	return target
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

-- ECLIPSE life (phase 6e, README section 14 "ECLIPSE LIFE"): the club's NPCs, camera shake and
-- player dancing. ServerScriptService.DalbitClub.ClubLife reads this table at run time and
-- publishes Client (and Anim as Anim_<Name>) as attributes of ReplicatedStorage.ClubLife.
Kit.ClubLife = {
	-- Roblox's default R15 animations (the player Animate script's own), load-tested in DALBIT's
	-- Play on 2026-10-29 (Length > 0), for the NPCs' walk, idle and sit
	Default = {
		Walk = 507777826,
		Idle = 507766666,
		Sit = 2506281703,
	},
	-- the uploaded animations (built by studio/anim/build_anims.py from its pose data, uploaded by the
	-- user); an id of 0 is skipped
	Anim = {
		Bounce = 82640534607084,      -- easy groove
		TwoStep = 113557548708337,     -- easy groove
		ArmSway = 134356442482570,     -- easy groove
		FistPump = 73927205451932,    -- energetic
		Shuffle = 88956306828852,     -- energetic
		Jump = 125083698323687,        -- energetic
		Spin = 97088282320473,        -- showy
		HandsUpWave = 139697627411429, -- showy
		DjDecks = 138149035280019,     -- Hina: hands on the decks, head nod (loop)
		DjHeadphone = 85225637022367, -- Hina: a headphone cup pressed to one ear (loop)
		DjHandsUp = 125751467177610,   -- Hina: hands up, then back to the decks (loop; also once on each drop)
		DjPoint = 134957542423636,     -- Hina: points at the crowd (once)
		DjWave = 109823182998253,      -- Hina: waves to the crowd (once)
	},
	-- the crowd (ClubLife, on the server)
	Dancers = 12,               -- the club's dancers (the user's looks: 8 women, 4 men)
	NpcScale = 1.2,             -- every NPC scaled up whole (the user: "Make them 20% taller from baseline")
	DanceTime = { 120, 240 },   -- seconds per dance stint (the user: 2 to 4 minutes)
	SitTime = { 60, 120 },      -- seconds per sit (the user: 1 to 2 minutes)
	StartDancing = 2 / 3,       -- the share dancing at start (the user: about two thirds)
	StartMin = 10,              -- seconds left at least at start, so nobody leaves at once
	SpotSpacing = 4,            -- the grid between pit spots: a body width (about 2) plus elbow room
	SpotInset = 2,              -- pit spots keep this far in from the pit floor's edge
	SpotReach = 1.5,            -- arrived at a spot within this
	AgentRadius = 2,            -- the path agent (at most 5, G1): fits the VIP ledge's 6-wide gap on 4-stud voxels
	WalkSpeed = 8,              -- a stroll, slower than a player
	WalkAnimRef = 8,            -- the speed the default walk's stride matches
	MovingSpeed = 0.5,          -- above this speed the walk plays
	Tick = 0.2,                 -- seconds between crowd updates
	WaypointReach = 2,          -- the next waypoint within this
	ProgressMin = 1,            -- studs gained that count as progress
	BlockedTime = 2.5,          -- seconds without progress before a re-plan
	Replans = 1,                -- re-plans before trying another seat or spot: a blocked walker switches within a few seconds
	TargetTries = 3,            -- seats or spots tried before the reset
	WalkTimeout = 45,           -- seconds a walk may take before the reset onto its goal
	SeatChoice = 6,             -- a random pick among this many nearest free seats
	ApproachGap = 1.5,          -- stand this far past a seat's edge to sit
	SitReach = 2.5,             -- sit within this of the approach point
	FloorProbe = 6,             -- the floor raycast's depth under an approach point
	StandTime = 1.5,            -- seconds to step back off a seat
	AvoidRadius = 4,            -- a player closer than this ahead is walked round
	AvoidCone = 0.3,            -- the dot product over which a player counts as ahead
	AvoidStep = 3,              -- the sidestep round a player
	NpcHeft = 3,                -- NPC part density over its material's own: a player's push moves one a little, never flings it
	DriftGap = { 6, 14 },       -- seconds between a dancer's drifts across the floor (the user: "walk a bit")
	-- DriftReach (set below from SpotSpacing): studs to the spot a drift picks, the next spot or the one past it
	DriftSpeed = 3,             -- a slow drift, under half the WalkSpeed stroll, so the dance reads over it
	DriftTimeout = 6,           -- seconds a drift or ease-back may take: about twice the longest drift at DriftSpeed
	SettleTime = 1.5,           -- seconds a dancer pushed SpotReach off its spot waits before easing back
	FaceResponsiveness = 10,    -- the dancer's AlignOrientation: turns to face the DJ in about half a second
	FaceJitter = 20,            -- degrees a dancer may face off the DJ: still reads as facing the decks
	Fade = 0.3,                 -- seconds a track fades in or out
	Dances = { "Bounce", "TwoStep", "ArmSway", "FistPump", "Shuffle", "Jump", "Spin", "HandsUpWave" },
	Favourites = { "Bounce", "TwoStep", "ArmSway" }, -- the easy grooves the dancers favour
	FavouriteCount = 2,         -- favourites per dancer, so dancers differ
	FavouriteShare = 0.75,      -- the chance the next move is a favourite
	MoveChange = { 8, 20 },     -- seconds between move changes
	DanceSpeed = { 0.9, 1.1 },  -- each dancer's tempo varies a little (free tempo)
	DjLoops = { "DjDecks", "DjHeadphone", "DjHandsUp" },
	DjReacts = { "DjPoint", "DjWave" },
	DjLoopTime = { 10, 25 },    -- seconds per DJ loop
	DjReactGap = { 4, 10 },     -- seconds between Hina's chances to react
	DjReactChance = 0.3,        -- the chance she reacts at each one
	-- published to every client
	Client = {
		-- camera shake (ClubShake): starts subtle; the user tunes it live in Play
		ShakeClub = 0.25,     -- strength at the club's tables and bar: barely felt
		ShakePit = 1,         -- strength in the dance pit: full
		ShakeRim = 0.15,      -- the falloff from pit to club strength past the pit's oval, a fraction of its radii
		ShakeAngle = 0.503,   -- camera roll and pitch at full strength, degrees
		ShakeMove = 0.0575,   -- camera offset at full strength, studs
		ShakeFreq = 9,        -- Hz of the jitter's direction: a buzz, not a sway
		ShakeSwellMin = 0.4,  -- the beat pulse's scale in quiet passages (1 at full swell), so they still pulse
		ShakeDrop = 2,        -- a drop's jolt against one beat's pulse, a multiple of ShakeAngle and ShakeMove
		ShakeDropDecay = 0.6, -- seconds a drop's jolt takes to fade
		-- the bass beat (ClubRig's Beat attribute, from the club set's spectrum)
		BeatHz = 150,         -- the top of the kick and bass band summed for onsets
		BeatFast = 0.03,      -- seconds, the fast average: follows a kick's attack
		BeatSlow = 0.4,       -- seconds, the slow average: about one beat of baseline
		BeatRatio = 1.4,      -- an onset when the fast average is this many times the slow one
		BeatGap = 0.25,       -- seconds between onsets at least: faster than any club tempo, so no real kick is dropped
		BeatDecay = 0.12,     -- seconds the Beat pulse takes to fade: a crisp pulse
		SpectrumTopHz = 24000, -- the top of AudioAnalyzer:GetSpectrum()'s evenly spaced bins (half its 48 kHz sample rate)
		-- the dance HUD (DanceHud), in ECLIPSE's own look (docs/detail-notes/6e-hud-design.md)
		SliderMin = 0.5,      -- the speed slider's range and step (the user's 0.5x to 2x)
		SliderMax = 2,
		SliderStep = 0.1,
		SliderDefault = 1,
		ShakeSliderMin = 0,   -- the shake slider's floor (the user's 0x to 2x): 0 turns the shake off
		ShakeSliderMax = 2,   -- its top: twice the tuned shake, for players who want more
		ShakeSliderStep = 0.1, -- fine enough to tune by feel, coarse enough to land on round values
		ShakeSliderDefault = 1, -- the shake as tuned above; also ClubShake's value while ClubShakeScale is unset
		CheckInterval = 0.25, -- seconds between the in-club checks: the HUD follows within a quarter second
		DisplayOrder = 5,     -- above the default GUIs, under the core UI
		ReferenceHeight = 720, -- the viewport height the pixel sizes below are drawn for
		MinScale = 0.7,       -- the UIScale's clamp: compact on phones, not huge on 4K
		MaxScale = 1.4,
		-- the HUD's spacing: an 8-px grid with 4-px fine steps, all px at ReferenceHeight
		Grid = 4,             -- the fine step: every spacing and box size below (not text or hairlines) is a multiple of it; measured chip widths round up to it
		ScreenMargin = 16,    -- from the screen's right edge to the dance disc
		ButtonSize = 64,      -- the dance disc's diameter: a comfortable thumb target
		ButtonGap = 16,       -- between the disc and the panel that opens beside it
		PanelPadding = 20,    -- inside the panel on every side, so nothing crowds its hairline
		SectionGap = 16,      -- between the panel's sections (header, moves, DANCE/STOP, SPEED, SHAKE); an LED rule at the middle of some
		RowGap = 8,           -- between chips in the move grid and between rows inside a section
		MoveColumns = 2,      -- the move grid's columns: two chips fit the panel's width
		ChipHeight = 36,      -- every chip, DANCE and STOP: a usable touch target
		ChipPaddingX = 12,    -- at least this each side of a chip's text; the chips are sized from the longest move name
		ChipTextSize = 14,    -- the chips' uppercase names: "HANDS-UP WAVE" fits one line
		LabelTextSize = 12,   -- the letter-spaced headings, slider values, the disc's DANCE and the not-uploaded hint
		LabelHeight = 16,     -- a heading row: one line of LabelTextSize
		ToggleTextSize = 18,  -- the disc's 춤, above its DANCE
		KnobSize = 20,        -- the slider knob's diameter; the rail is inset by its radius so it never overhangs
		SliderHitHeight = 32, -- the slider's touch area; the rail drawn across it stays a hairline
		StrokeThickness = 1,  -- the LED hairlines
		CornerRadius = 12,    -- the panel's corners (round forms are ECLIPSE's own)
		PanelTransparency = 0.25,     -- the panel's near-black glass
		HairlineTransparency = 0.55,  -- a resting LED hairline
		DisabledTransparency = 0.8,   -- a move not uploaded yet: dimmer than a resting hairline
		ActiveFillTransparency = 0.8, -- the faint violet fill of the playing move
		FadeTime = 0.15,      -- seconds; ECLIPSE's UI motion stays under 0.2 s
		Tracking = " ",       -- put between a heading's letters (Roblox text has no letter spacing)
		PanelColor = Kit.Palette.Black[2],    -- ECLIPSE's matte black
		LedColor = Kit.Palette.LedWhite[2],   -- the club's LED lines: hairlines and text
		AccentColor = Kit.Palette.UvViolet[2], -- the one accent: the active state only
	},
}
-- the HUD's random DANCE mode changes move as often as the club's dancers do (MoveChange, seconds)
Kit.ClubLife.Client.RandomMin = Kit.ClubLife.MoveChange[1]
Kit.ClubLife.Client.RandomMax = Kit.ClubLife.MoveChange[2]
-- a drift goes to the next pit spot or the one past it
Kit.ClubLife.DriftReach = { Kit.ClubLife.SpotSpacing, 2 * Kit.ClubLife.SpotSpacing }
-- the HUD's type is the house's sign type
Kit.ClubLife.Client.Font = Kit.Detail.SIGN_FONT
-- the dances the HUD offers, in order: the same list the dancers draw from (one comma-separated attribute)
Kit.ClubLife.Client.Dances = table.concat(Kit.ClubLife.Dances, ",")

return Kit
