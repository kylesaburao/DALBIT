-- Dalbit build kit: plan -> world mapping, palette, finish details, slice extents and
-- part helpers. The Build module and build code run through execute_luau require this
-- module; plan coordinates come from the sibling Plan module (generated from
-- render_plan.py). Some sections live in sibling modules Kit requires where the section stands:
-- - KitPalette, re-exported as Kit.Palette (read-only: Kit never writes into or freezes it, so the one table every
--   evaluation of Kit shares is safe);
-- - the plain sections (KitStore, KitHallGear and the rest), each a function `make<X>()` that returns a fresh table
--   for Kit.X;
-- - the section runs (KitFood, KitNpc and the rest), each a function `apply<X>(Kit[, Plan][, outer])` that sets Kit.X
--   in Kit's order, reading the sections before it and, in `outer`, the top-level values of Kit's it names.
-- Kit writes into and freezes its sections, and Roblox runs each ModuleScript once, so every section but the Palette
-- comes from a function that builds it on each call, and each evaluation of Kit (the server's copy and the clients'
-- copy are two in one place) gets its own.
-- Each sibling's source lives once in ReplicatedStorage.DalbitShared, the clients' copy's siblings; the server's and
-- Edit's copy (ServerStorage.DalbitBuild.Kit) finds the forwarder of the same name in DalbitBuild, which returns it
-- (KitForward; the names are PlaceNames'). Read every value through Kit.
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

-- The building frame (a BuildingFrame.Frame, studio/build/BuildingFrame.luau, whose header is its contract): the plate
-- point that stands on a site point, the yaw and the world height of plate z = 0. The Build constructs in Kit.world's
-- space and its last step sets the Building on this frame (Build.onFrame). Its place: the move's frame in GUST's
-- junction storey, the plate point on GUST's axis standing on its site point, turned and raised by the values below.
-- Its y0 is the frame's own value, apart from Kit.Y0 (the construction datum, read by the numerics).
Kit.Building = table.freeze({
	plateX = 68,
	plateY = 134,
	siteX = 1460.116,
	siteY = 231.491,
	yaw = -30.928,
	y0 = 12,
})
-- GUST upper plate. Heights are world studs. LocalShaft is the machine lift keep-out
-- in upper U,V metres, opening east onto the stair apron.
Kit.DataCentre = table.freeze({
	Enabled = true,
	Root = "DataCentre",
	Lifts = "Lifts",
	MachineY = 104,
	WalkY = 122,
	MetresPerStud = 0.3, -- project scale, available even without the context plan
	LocalShaft = table.freeze({ 8, -26.6, 11, -23.65 }),
	LocalApron = table.freeze({ 11, -26.6, 15, -22.6 }),
})
-- The site's own mapping as a frame (Kit.world's: unturned on the site's origin, its y0 the datum Kit.Y0), for a
-- reader that takes a frame and serves a place on the site (the Seoul stadium's walk-failure line, Kit.Npc.WalkFailSite)
Kit.Site = table.freeze({
	plateX = 0,
	plateY = 0,
	siteX = 0,
	siteY = 0,
	yaw = 0,
	y0 = Kit.Y0,
})
-- The G elevator hall's frame in GUST's ground hall (brief 66; docs/builders/gust-sky.md "The G elevator hall in
-- GUST's ground hall"): the lobby's middle (Plan.LOBBY's, plate 68, 134) on GUST's axis, turned square to the tower so
-- the core door faces the ground hall's lobby mouth, and plate z = 0 on the house's finished floor, a floor finish over
-- the street (ContextPlan.GROUND_Z plus Kit.Detail.FINISH_T; plain numbers, as Kit reads ContextPlan only where a
-- DataModel holds it). Build/GroundHall builds the hall in construction space and sets it on this frame.
Kit.GroundHall = table.freeze({
	plateX = 68,
	plateY = 134,
	siteX = 1460.116,
	siteY = 231.491,
	yaw = -60.928,
	y0 = -1999.8,
})
-- Where the street floor's lift hall (G) stands, the one switch: Site, the G lobby hall in the old megatall's district
-- block (Shophouse.hall), on Kit.Site; Gust, the G elevator hall in GUST's ground hall (Build/GroundHall), on
-- Kit.GroundHall. The test-place look and the move's turn set Gust, with Kit.Building on the move's frame. It does
-- not place the player spawn: that stands in the 151 lobby under either (Build's Systems.Spawn).
Kit.ARRIVAL = table.freeze({ Site = "Site", Gust = "Gust" })
Kit.Arrival = Kit.ARRIVAL.Gust
-- The G elevator hall's model names: Build/GroundHall's root Model under Workspace.Dalbit and the core in it
-- (Core.floor's, holding the LiftLobby), as Kit.Lifts.Floors.G's lobby path names them under Gust
Kit.GroundHallNames = table.freeze({ Root = "GroundHall", Core = "CoreG" })
-- The roots the place's two Workspace folders are named: Dalbit (the Building and the G elevator hall under Gust) and
-- the ground district (DalbitDistrict, the root Build5o.swap("district", ...) replaces). Neither depends on Kit.Arrival.
Kit.WorldRoots = table.freeze({ Dalbit = "Dalbit", District = "DalbitDistrict" })
-- The G elevator hall's plan rect {x0, y0, x1, y1} on Kit.GroundHall, walls included: the core's width (Plan.CORE) and
-- the lobby's depth with the north core wall behind it (Build/GroundHall's RECT; Kit.Npc.StandFrames' G box)
Kit.GroundHallRect = table.freeze({ Plan.CORE[1], Plan.CORE[2], Plan.CORE[3], Plan.LOBBY[4] + Plan.CORE_WALL })
-- Studs from the house's south wall to the outer face of b6's core shell round the G hall (its shell 0.02 off the house's
-- walls and 2 thick, b6's numbers): the reveal the hall's lobby floor runs out through, to GUST.Lobby's local x -20.02,
-- where a brass line meets gust-lobby's landing tiles (Build/GroundHall, Core.floor's runOut)
Kit.GroundHallReveal = 2.02
-- Upper GUST metres except GroundY in world studs. The house landing
-- takes +y along U and +x along -V, centred on the middle pair of doors.
Kit.Residence = table.freeze({
	Enabled = true,
	GroundY = 336,
	-- Shared facade opening bounds for the tower shell and residence frame.
	ShellBottom = -0.3,
	ShellTop = 5.7,
	EastSill = 0.35,
	EastHead = 4.05,
	ViewSill = 0.2,
	ViewHead = 3.3,
	NorthSill = 0.6,
	DiagonalWidth = 7.4,
	LoggiaWidth = 9,
	StudioInner = 4,
	StudioOuter = 8.1,
	Root = "Residence",
	Core = "Core",
	Lobby = "LiftLobby",
	Doors = "LandingDoors",
	Lifts = "Lifts",
	Arrival = 4,
	Domestic = table.freeze({ u0 = -12.7, v0 = -5.8, u1 = -10.1, v1 = -2.6 }),
	OriginX = (Plan.LOBBY[1] + Plan.LOBBY[3]) / 2,
	OriginY = Plan.LOBBY[2] + Plan.LIFT_SIZE / 2 + (Plan.LIFTS_PER_BANK - 1) * Plan.LIFT_PITCH / 2,
})
-- The frames a lift floor stands on, by name (Kit.Lifts.Floors' frame; studio/build/FloorLanding.luau reads them)
Kit.FRAME =
	table.freeze({ Building = "Building", GroundHall = "GroundHall", Site = "Site", Residence = Kit.Residence.Root })
Kit.Frames = table.freeze({
	[Kit.FRAME.Building] = Kit.Building,
	[Kit.FRAME.GroundHall] = Kit.GroundHall,
	[Kit.FRAME.Site] = Kit.Site,
	[Kit.FRAME.Residence] = table.freeze({
		plateX = Kit.Residence.OriginX,
		plateY = Kit.Residence.OriginY,
		siteX = Kit.GroundHall.siteX,
		siteY = Kit.GroundHall.siteY,
		yaw = Kit.GroundHall.yaw - 90,
		y0 = Kit.Residence.GroundY,
	}),
})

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
Kit.Palette = require(script.Parent.KitPalette)
-- Which palette entry each piece uses, where the choice is a finish decision.
Kit.Finish = {
	GrillRim = Kit.Palette.Brass,
	LobbyFloor = Kit.Palette.BlackStone, -- the lift cars' floors (LiftBuild): dark stone
	-- the lift halls' floor (Core.floor, brief 13 item 24): a polished pale stone, the house's warm Stone colour in
	-- the Marble of its one polished stone (PolishedBlack), so the spots' pools show on it against the dark stone
	-- wainscot, the walnut slats and the graphite doors (the Slate floor took too little of them to read). No
	-- Reflectance: a windowless hall would mirror the sky's cubemap evenly over the floor, the flat look this floor
	-- is to end; Marble's own sheen carries the polish
	LiftHallFloor = { Kit.Palette.PolishedBlack[1], Kit.Palette.Stone[2] },
	LobbyWall = Kit.Palette.BlackStone,
	LiftDoor = Kit.Palette.Brass, -- the lifts' brass: car sills, handrails, diffuser rings, bezels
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
	HwaWall = Kit.Palette.Charcoal, -- lower HWA: board-formed charcoal walls, charcoal ceiling
	HwaCeiling = Kit.Palette.Charcoal,
	HwaFloor = Kit.Palette.BlackStone, -- lower HWA: dark slate tiles
	UmbraWall = Kit.Palette.Lacquer, -- UMBRA: dark lacquered walls (U4)
	UmbraCeiling = Kit.Palette.Lacquer, -- UMBRA's ceiling between the coffers: lacquered, as its walls (item 19)
	UmbraFloor = Kit.Palette.Walnut,
	EclipseWall = Kit.Palette.Black,
	EclipseCeiling = Kit.Palette.Black,
	EclipseFloor = Kit.Palette.Black,
	RoomWall = Kit.Palette.Walnut, -- private rooms
	ClubDoor = Kit.Palette.Black, -- the club's door: black inside its LED frame (5c1)
	ClubInnerDoor = Kit.Palette.Black,
	PitFloor = Kit.Palette.PolishedBlack, -- dance pit floor and step
	ClubFurniture = Kit.Palette.Black, -- ECLIPSE: DJ, service bar, VIP booths, coat check, podium
	HwaCove = Kit.Palette.Charcoal, -- lower HWA ceiling coves
	LowerSeat = Kit.Palette.Walnut, -- lower floor: chairs, stools, seat blocks, booth and armchair frames
	ScreenFrame = Kit.Palette.Walnut, -- private-room screens: thin walnut frames (F20)
	Screen = Kit.Palette.Fabric, -- translucent cream screen fabric (F20)
	Bookcase = Kit.Palette.Walnut, -- both UMBRA bookcase doors (F17): the shelves' side
	BookcaseInside = Kit.Palette.Lacquer, -- their plain UMBRA-side panel, matching UMBRA's walls (U8)
	UmbraSeat = Kit.Palette.TealVelvet, -- UMBRA upholstery: chairs, banquettes, booths, stools
	UmbraSeatRoyal = Kit.Palette.RoyalVelvet, -- UMBRA's royal-blue lounge clusters: their seats and rug fields (5c3-27)
	UmbraFrame = Kit.Palette.Lacquer, -- UMBRA furniture frames and bases, bulkhead, coffers, pilasters
	UmbraGold = Kit.Palette.Gold, -- UMBRA gold detailing (U6)
	TintedGlass = Kit.Palette.EclipseGlass, -- the lower facade's tinted runs (Plan.TINTED_GLASS)
	-- glass-bar bottles: the soju and beer glass without its transparency, because Roblox does not draw
	-- a transparent part behind Glass and the bar is glass on three sides
	BarSoju = { Kit.Palette.SojuGlass[1], Kit.Palette.SojuGlass[2] },
	BarBrown = { Kit.Palette.BrownGlass[1], Kit.Palette.BrownGlass[2] },
	BarIce = { Kit.Palette.Crystal[1], Kit.Palette.Crystal[2] }, -- the glass bar's ice: the crystal, opaque
	-- ECLIPSE light rig, sound and DJ gear (phase 5c1)
	ClubRigging = Kit.Palette.Hood, -- black rigging: ceiling and wall plates for the speakers and line arrays
	ClubFixture = Kit.Palette.Hood, -- moving heads, strobes, speaker cabinets, lasers, haze machines, DJ gear
	ClubMetal = Kit.Palette.Grate, -- speaker grilles, vents, cooling fins, rigging plates, chains
	ClubCable = Kit.Palette.Stainless, -- steel: drop and safety cables, jog wheels, knobs, the laptop
	ClubCone = Kit.Palette.Black, -- woofer cones and surrounds
	ClubLens = Kit.Palette.LedWhite, -- head and strobe lenses, LED wall panels, fixture displays
	ClubLine = Kit.Palette.LedWhite, -- thin LED lines: pit nosings, the door frame, the north mullions
	ClubUv = Kit.Palette.UvViolet, -- the light under the flush door; the head and par lenses in the wash's violet
	ClubBlue = Kit.Palette.BlueLed, -- the laser lenses as built (lit with their beams); the head and par lenses in the wash's blue
	ClubPlaque = Kit.Palette.Black, -- the backlit ECLIPSE plaque by the flush door
	ClubHalo = Kit.Palette.Fin, -- the halo's dark bronze bands, joint collars and ring clamps
	-- ECLIPSE furniture and dressing (phase 5c1): frames stay ClubFurniture (black)
	ClubSeat = Kit.Palette.ClubLeather, -- upholstery: stools, banquettes, sofas, booths, the bar's bumper rail
	ClubPiping = Kit.Palette.Hood, -- welts, piping and tufting buttons: matte black against the leather's sheen
	ClubTrim = Kit.Palette.Brass, -- brass trim: sabots, footrings, inlay lines, foot rails, kick plate, pulls
	ClubTop = Kit.Palette.PolishedBlack, -- table, ledge and bar tops: polished black stone, as the pit
	ClubSteel = Kit.Palette.Stainless, -- the under-bar kit and the beer tower
	ClubIce = Kit.Palette.Crystal, -- ice in the wells and buckets
	ClubAcoustic = Kit.Palette.Hood, -- black fabric-wrapped acoustic panels: matte against the Black walls
	ClubMirror = Kit.Palette.Water, -- the north glass's mirror panels: opaque dark reflective glass, a smoked mirror
	ClubLoungeFloor = Kit.Palette.PolishedBlack, -- the sunken sofa lounge's floor, as the pit's
	-- throw cushions on the lounge sofas (A14, one fabric per zone): the palette's cream fabric, opaque, so the
	-- club's white reads against the black leather
	ClubThrow = { Kit.Palette.Fabric[1], Kit.Palette.Fabric[2] },
	-- HWA lower and UMBRA furniture and dressing (phase 5c2)
	HwaSeat = Kit.Palette.CharcoalWool, -- HWA upholstery: chairs, stools, lounge chairs, the bench, the bar's bumper
	HwaPiping = Kit.Palette.Hood, -- welts, piping and tufting buttons on the charcoal wool
	HwaTrim = Kit.Palette.Brass, -- sabots, collars, footrings, pulls, inlays, bezels
	HwaJoinery = Kit.Palette.Oak, -- A3 through-tenon ends on walnut
	HwaTop = Kit.Palette.BlackStone, -- table and bar tops
	HwaThrow = { Kit.Palette.Fabric[1], Kit.Palette.Fabric[2] }, -- A14 throws: the cream fabric, opaque
	HwaMirror = Kit.Palette.Water, -- the glass bar's back-bar mirrors: opaque, as the bar is glass on three sides
	SaltBrick = Kit.Palette.Pork, -- the aging cabinet's salt-brick wall: a food tone, no new colour
	UmbraPiping = Kit.Palette.Gold, -- UMBRA's welts and tufting buttons, gold on the teal
	UmbraThrow = { Kit.Palette.Fabric[1], Kit.Palette.Fabric[2] }, -- A14 throws in UMBRA: the cream fabric, opaque
	UmbraMirror = Kit.Palette.Water, -- the UMBRA back-bar's mirrors
	NookLeather = Kit.Palette.CognacLeather, -- the reading nook's two armchairs
	ExitSign = Kit.Palette.ExitGreen, -- exit signs (item 19)
	UmbraWicker = { Kit.Palette.Fabric[1], Kit.Palette.Oak[2] }, -- UMBRA's fan blades: pale oak in a woven material
	-- onggi glaze (item 21): Walnut's colour in the tableware's SmoothPlastic, a dark brown glaze, as ShaftCore composes
	Onggi = { Kit.Palette.Ceramic[1], Kit.Palette.Walnut[2] },
	-- the main floor and everything else (phase 5c3)
	MainSeat = Kit.Palette.OatmealLinen, -- main-floor upholstery: chairs, stools, booths, banquettes, cushions
	Vase = Kit.Palette.Celadon, -- the hall's celadon vases and the 2-tops' bud vases
	Moon = { Kit.Palette.Fabric[1], Kit.Palette.Fabric[2] }, -- the hall's moon: the light shaft's cream core, backlit
}
-- Book spines on the bookcase shelves, in turn.
Kit.Finish.Books = {
	Kit.Palette.Walnut,
	Kit.Palette.Bark,
	Kit.Finish.Upholstery,
	Kit.Palette.Oxblood,
	Kit.Palette.Charcoal,
	Kit.Palette.BlackStone,
}
-- ECLIPSE's bottles in mixed glass, in turn (the service back-bar, the speed rails), and the coats at the coat
-- check, in turn.
Kit.Finish.ClubBottles = { Kit.Palette.SojuGlass, Kit.Palette.BrownGlass, Kit.Palette.Crystal }
Kit.Finish.Coats =
	{ Kit.Palette.Charcoal, Kit.Palette.Bark, Kit.Palette.Oxblood, Kit.Palette.BlackStone, Kit.Palette.Hood }
-- The banchan's foods in turn (kimchi, spinach, bean sprouts, braised potato), the sauce trio's sauces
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
-- The rave's red (brief 18 item 35): the energy accent of the rave's levels (README "ECLIPSE rave"), lit in its own colour
-- as the white LEDs are.
Kit.LightColorRed = Kit.Palette.LaserRed[2]

-- The house UI kit (docs/ops/rules.md "Screen UI"): every screen UI and every digital display draws its look from
-- these values (the HUD spec, docs/ui-spec/moonlight-hud/): black glass, cool-white LED type, items and actions as
-- ringed chips with the active one lit, tabs that own content ringless in one filled track with the selected tab a
-- Led tint (SelectedFillTransparency; a solid Led face is the PRIMARY button role's alone), cancel and dismiss a solid
-- grey fill (never an outline). Colours are palette entries' own; a dim or
-- resting state is the same colour at a transparency. Every screen UI's spacing, text sizes and scale are the spacing
-- system below (one Unit and the sizes derived from it); a UI's own Kit block keeps only what is its alone (its
-- columns, its shares of the screen, its timings). Every screen text takes one of the text roles below, through
-- ReplicatedStorage.DalbitPlayer.HudText (studio/player/client/HudText.luau), which sets every word in the HUD face
-- (HudFont) and in capitals; in-world displays (lift displays, tablets, seat labels, boards) set theirs in LabelFont.
-- ServerScriptService.DalbitDisplay.Display publishes every entry as an attribute of
-- ReplicatedStorage.DalbitDisplay (a Configuration), so every value here is a Color3, a number or a string; a client
-- rebuilds a font as Font.new(family, Enum.FontWeight[weight]).
Kit.Display = {
	Led = Kit.Palette.LedWhite[2], -- the LED colour of text, digits, arrows and lit rings: the user's cool white
	LedDim = 0.5, -- transparency over Led of an in-world display's unlit text: reads as off
	-- beside a lit one and stays legible on the glass
	LabelFont = "rbxasset://fonts/families/GothamSSm.json", -- the in-world displays' face (lift displays, tablets,
	-- seat labels, boards), words and digits: the family of the house's sign type
	-- (Kit.Detail.SIGN_FONT, Enum.Font.GothamMedium); named as a family because an
	-- Enum.Font can't be rebuilt from an attribute
	LabelFontWeight = "Medium", -- SIGN_FONT's weight
	Glass = Kit.Palette.Water[2], -- a panel's black glass: the house's dark smoked glass
	GlassTransparency = 0.15, -- nearly opaque: a hint of the scene behind, LED text still crisp on it
	GlassEdge = Kit.Palette.LedWhite[2], -- a panel's edge line: Led, RingWidth wide
	GlassEdgeTransparency = 0.7, -- a faint line that frames the glass without reading as a ring
	Button = Kit.Palette.Water[2], -- a button's face: the panel's own glass, so it sits flush
	Ring = Kit.Palette.LedWhite[2], -- a button's ring at rest: Led
	RingTransparency = 0.6, -- between the edge line and lit: present, never mistaken for lit
	RingLit = Kit.Palette.LedWhite[2], -- the lit ring of the selected, queued or active option: full Led
	RingWidth = 2, -- px of a GUI ring and of a panel's edge: a thin line that still reads lit
	-- on a phone
	-- px of a hairline: 1 px inner rules, tags and the brass label's frame, finer than a ring
	Hairline = 1,
	-- The 3D car panels' door symbols drawn in dots: rows top to bottom, comma-separated, "#" a lit dot (Led) and "."
	-- none, each dot square: open, two triangles pointing out from a centre bar; close, two pointing in to it
	DoorOpen = "...#.#.#...,..##.#.##..,.###.#.###.,####.#.####,.###.#.###.,..##.#.##..,...#.#.#...",
	DoorClose = "#....#....#,##...#...##,###..#..###,####.#.####,###..#..###,##...#...##,#....#....#",
	ArrowPeriod = 1, -- seconds of one cycle of every lift arrow's glide while its car rides
	-- The screen's right-edge discs in order (comma-separated), first the lowest: the settings gear (the user: at the
	-- bottom of the column), STAFF (staff only, right on top of the gear), DANCE, the emote wheel, the MOON panel
	-- (Kit.MoonPanel; EVENTS is its tab), the photo mode. They stack upward in ButtonSize + ButtonGap steps (the spacing system's), the column
	-- centred on the right edge's vertical middle; a disc the player lacks or that is hidden takes no place (EdgePresence,
	-- set below with the discs' own Kit blocks), so the rest close up and the column centres again. The edge column's
	-- right edge stands flush to the device's safe inset at the right where that is wider than ScreenMargin at the HUD
	-- scale, else ScreenMargin in from the screen's edge (EdgeSlot.margin; the phone boards' discs, flush to the notch's
	-- inset). On a screen too
	-- short for them inside ScreenMargin the gap tightens to RowGap where that keeps TargetSpacing at the HUD scale, and
	-- otherwise, or on one shorter still, the rest continue in a second column further in, from its top down, centred
	-- too; on a touch screen the column stands ScreenMargin over the jump button (EdgeJumpAttribute).
	-- ReplicatedStorage.DalbitPlayer.EdgeSlot places each.
	EdgeButtons = "Settings,Staff,Dance,Emote,Moon,Photo",
	-- One edge disc's panel is open at a time (photo mode counts as one): this LocalPlayer attribute, set locally by
	-- EdgeSlot.panel, names the disc whose panel is open (nil when none); opening one closes the other, and the disc
	-- toggles its own (no close buttons).
	EdgeOpenAttribute = "EdgeOpen",
	-- An open edge panel's box on the screen, for the HUD that keeps clear of it (the tools' hotbar): the LocalPlayer
	-- attribute this prefix and the panel's EdgeSlot.panel name make (EdgeBoxMenu), a Rect, set locally by the panel's
	-- client while it shows (ReplicatedStorage.DalbitPlayer.EdgeBox, whose header is the contract)
	EdgeBoxAttribute = "EdgeBox",
	-- The touch jump button's box on the screen, for the right-edge discs that stand over it (EdgeSlot): this
	-- LocalPlayer attribute, a Rect in absolute GUI px, set locally by ReplicatedStorage.DalbitPlayer.Sprint while the
	-- touch controls show (measured from PlayerGui.TouchGui's JumpButton, else Roblox's small-screen place by
	-- Kit.Player's SprintJump values), nil off touch
	EdgeJumpAttribute = "EdgeJump",
	-- Studio only, for phone captures in Play: this LocalPlayer attribute, a Vector3 (width px, height px, touch 1 or
	-- 0), makes the HUD lay out for that screen and confines each HUD GUI's content to it at the top left
	-- (ReplicatedStorage.DalbitPlayer.HudViewport, whose header is the contract); outside Studio it is never read
	ViewportOverrideAttribute = "ViewportOverride",
	-- A panel covering the rail on a phone (brief 61 item 158): this LocalPlayer attribute, set locally by the covering
	-- panel's client (the DJ panel, the DJ LINE panel or the MOON panel), names the one disc that keeps showing (that
	-- panel's own disc); every other disc hides until it clears (EdgeSlot.shows). nil while nothing covers the rail
	EdgeCoverAttribute = "EdgeCover",
}
-- The inverted look, a display calling for attention (a lift standing open for its passengers): a solid Led field
-- with black ink, faded between the two looks
Kit.Display.InvertField = Kit.Display.Led -- the field: solid cool white
Kit.Display.InvertInk = Kit.Palette.Black[2] -- digits, dots and words on it: the house's matte black
Kit.Display.InvertFade = 0.25 -- seconds of the fade: quick enough to read as a switch, slow enough not to flicker
-- The screen HUD's face, every screen text's (brief 36 answer 3), beside LabelFont: the HUD spec's Montserrat,
-- Roblox's built-in family, at the spec's weight
Kit.Display.HudFont = "rbxasset://fonts/families/Montserrat.json"
Kit.Display.HudFontWeight = "Medium"
-- HudFont's line foot under its baseline, a share of TextSize (Montserrat hhea: descent 251 of 1219, ascent + descent;
-- about 0.206): a text bottom-aligned in a box has its baseline this share of its size over the box's foot
Kit.Display.HudFontDescent = 251 / 1219
-- HudFont's capital height over its em (Montserrat OS/2 sCapHeight 700 of unitsPerEm 1000; docs/ui-spec/moonlight-hud/
-- components.md section 8): a MOON amount's coin is this share of its text size tall, standing on the baseline
Kit.Display.HudFontCapHeight = 700 / 1000
-- HudFont's space advance, a share of TextSize (Montserrat hmtx: 269 of 1219): the gap a word break leaves beside a
-- MOON amount's coin
Kit.Display.HudFontSpace = 269 / 1219
-- A MOON amount (brief 61 item 171; Amount; components.md section 2 "Amount"): the coin with a crescent before its
-- number, in the amount's own colour. MoonCoinImage is the user's upload MoonCoin ("rbxassetid://<id>"); empty, every
-- amount shows its words with MOON written out. AmountName is the coin's accessible name (its
-- Name). The coin's smallest height (CoinMin) and its gap to the number (TightGap) are in the spacing system below.
Kit.Display.MoonCoinImage = "rbxassetid://121785920441531"
Kit.Display.AmountName = "MOON"
-- Measuring a screen text's width (HudText.width: TextService:GetTextBoundsAsync, which yields and can fail): tried
-- this many times, then estimated: in HudFont from its measured advances (ReplicatedStorage.DalbitPlayer's
-- HudFontMetrics), elsewhere as its characters times its text size times TextAdvanceEstimate, a share above HudFont's
-- mean capital advance (about 0.6 of the size, HudFontMetrics' rows), so an estimated text is sized a little wide
-- rather than cut
Kit.Display.MeasureTries = 2
Kit.Display.TextAdvanceEstimate = 0.7
-- A button's face over a panel (brief 36 answer 13): the HUD spec's 85% glass, the panel's own, so a chip reads as
-- glass by its ring, not by a darker fill
Kit.Display.ButtonTransparency = Kit.Display.GlassTransparency
-- The HUD spec's strengths, each a transparency over Led (brief 36): a fill or line at that share of the LED white
do
	local D = Kit.Display
	-- a 1 px inner rule (a divider inside a panel) at 18% (brief 36 answer 13): plain, quieter than a ring
	D.RuleTransparency = 0.82
	-- a tab track's and a list box's fill at 6%: a faint well the tabs or rows sit in
	D.TrackFillTransparency = 0.94
	-- their border at 10%: just enough to edge the well
	D.TrackBorderTransparency = 0.9
	-- cancel and dismiss: a solid grey fill and its border at 16%, plainly a button, never mistaken for lit
	D.CancelFillTransparency = 0.84
	-- a highlighted row in a list at 8%: marks the row without outshining its text
	D.HighlightTransparency = 0.92
	-- an edge disc's ring under the pointer at 75%: brighter than at rest, short of lit
	D.HoverRingTransparency = 0.25
	-- a key cap's ring at 50%: a key hint reads as a key, quieter than a chip's lit ring
	D.KeyRingTransparency = 0.5
	-- a text field's ring at 30%: marks where to type without reading as a button
	D.FieldRingTransparency = 0.7
	-- a slider's rail: its fill at 8% and its border at 22%, a quiet track under the lit fill and knob
	D.RailFillTransparency = 0.92
	D.RailBorderTransparency = 0.78
	-- a chip's accent fill at 20% (the DANCE panel's playing dance): marks the chip as active under its lit ring
	D.AccentFillTransparency = 0.8
	-- a selected tab's or list option's tint at 14% (brief 61 item 121), its words lit (Primary): it marks the choice
	-- in its track; a solid Led face means the PRIMARY button role
	D.SelectedFillTransparency = 0.86
	-- the panel glass by daylight (brief 61 item 125): the glass darkens (grows more opaque) while the world behind it
	-- is bright, so text and rings keep their contrast without raising their own alpha. GlassDaylight.transparency
	-- picks GlassTransparencyDay while the player is in one of GlassDayAreas (the outdoor places, comma-separated
	-- Kit.Profile.VisitAreas names; brief 61 item 136) or sits in a seat tagged as outdoors (a sky car's, MoonGlass's
	-- outdoorSeatTags; brief 68), and the sun is up at the sky's ClockTime (Kit.Atmosphere.Sun),
	-- more than GlassDayMarginHours past sunrise and before sunset; else GlassTransparencyNight (indoors, and by night)
	D.GlassTransparencyDay = 0.05 -- 95%: the Bright board's glass, the 55% text 4.77:1 over a white world (note n1)
	D.GlassTransparencyNight = D.GlassTransparency -- the house glass
	D.GlassDayMarginHours = 0 -- from sunrise to sunset (note n1)
	D.GlassDayAreas = "Terrace,SkyGarden,Street"
	-- an LED strip's glow line at 10% (brief 36 answer 14): fainter than RuleTransparency, a glow, never a divider
	D.StripGlowTransparency = 0.9
	-- a list box's scrollbar thumb: its smallest share of the track (the spec's calculations, section 3), so a long
	-- list's thumb stays a grabbable size
	D.ScrollThumbMin = 0.12
	-- the brass in-world label: black Glass at 90% and a Hairline frame in the house's brass
	D.LabelGlassTransparency = 0.1
	D.LabelFrame = Kit.Palette.Brass[2]
	-- seconds of one breath of a disc glowing at rest (MOON's), and of its quicker pulse when something is new
	D.BreathePeriod = 3.2
	D.PulsePeriod = 1.6
	-- a pressed button's edge while it waits on the server (HudPulse): seconds of one fade out and back, about twice a
	-- second, and the outline's faint end (its strong end is RingLitTransparency)
	D.PendingPulsePeriod = 0.5
	D.PendingRingLowTransparency = 0.85
end
-- The lift arrow (brief 26 item 6, the user: "replace the blocky arrow with a more smooth arrow design"): every lift
-- arrow (the HUD's, the landing and car displays', the call LEDs' and the call buttons') is one solid triangle with
-- softly rounded corners, drawn by ReplicatedStorage.DalbitLifts.LiftGui (LiftGui.triangle, LiftGui.draw) as GUI
-- frames, no image. Its shape is a sharp triangle ArrowAspect as wide as it is tall, grown by ArrowRound of the arrow's
-- height all round (so its corners are arcs of that radius), the whole ArrowAspect-sided shape filling its box.
Kit.Display.ArrowAspect = 2 / math.sqrt(3) -- the sharp triangle's width over its height: equilateral, the classic
-- lift lantern's arrow
Kit.Display.ArrowRound = 0.12 -- the corners' radius, a share of the arrow's height: soft, still a triangle
-- ArrowGlide: an arrow's slide each ArrowPeriod while its car rides, a share of its own height. It glides from
-- ArrowGlide / 2 behind its resting place to ArrowGlide / 2 ahead in its direction, fading in over the first half of
-- the cycle and out over the second (LiftGui.glide); the cycle runs on the server clock (workspace:GetServerTimeNow()),
-- so every arrow glides together. Still, or for a player with reduce motion on, it rests in place, full. An arrow's
-- box is (1 + ArrowGlide) of its height tall, so the glide stays inside it.
Kit.Display.ArrowGlide = 0.5
-- CarPulse: seconds of one pulse of a landing display's car number while that car is coming to a hall call there
-- (brief 26 item 3): full Led, dimmed CarPulseDim of the way toward the screen's field, and back. Steady at full for a
-- player with reduce motion on
Kit.Display.CarPulse = 1.2 -- an unhurried throb: calls attention across the hall, never an alarm
Kit.Display.CarPulseDim = 0.7 -- the dim end: plainly fading, never gone

-- The spacing system: every screen UI's spacing and box sizes are whole multiples of Unit, px at ReferenceHeight (the
-- viewport height they are drawn for); each UI scales them together by its UIScale, the viewport's height over
-- ReferenceHeight within MinScale..MaxScale, so every gap keeps its ratio to every other on every screen. Text sizes,
-- hairlines (RingWidth, Hairline), small radii, icons and the HUD spec's few off-grid px are not on the grid; a
-- measured width (a chip's longest label) rounds up to Unit.
do
	local D = Kit.Display
	D.ReferenceHeight = 720 -- px of viewport height the sizes are drawn for
	D.MinScale = 0.7 -- the UIScale's clamp: compact on a phone, never cramped
	D.MaxScale = 1.4 -- and not huge on a 4K screen
	D.Unit = 4 -- the base step
	local U = D.Unit
	D.MainButtonHeight = 13 * U -- a view's main action (brief 61 items 112 and 134)
	D.TargetHeight = 11 * U -- every other target: a chip, a tab, a ring button
	D.ScreenMargin = 4 * U -- from the screen's edges (and the topbar's inset) to any HUD: a panel, a disc
	D.ButtonSize = 16 * U -- an edge disc's diameter: a comfortable thumb target
	D.ButtonGap = 4 * U -- between edge discs, and between a disc and the panel it opens: ScreenMargin's
	D.PanelPadding = 5 * U -- inside a panel on every side: a step more than ScreenMargin, so nothing crowds its
	-- edge line
	D.SectionGap = 4 * U -- between a panel's sections (its heading, its groups of buttons)
	D.RowGap = 2 * U -- between buttons in a row and between the rows of a section
	D.ChipPaddingX = 3 * U -- a button's text inset from its sides; chips are sized from their longest label
	D.LabelHeight = 4 * U -- a heading row: one line of LabelTextSize
	D.ListLineHeight = 6 * U -- a list's TITLE row (its section title, MessageTextSize words: GOALS, STATS, EVENTS)
	D.SliderHitHeight = 8 * U -- a slider's touch area; its rail sits across it
	D.KnobSize = 5 * U -- a slider knob's diameter
	D.CornerRadius = 3 * U -- a panel's corners; buttons, chips and discs are fully round
	D.GlyphWeight = U -- a drawn glyph's bar, as thick as one step: the lift HUD's door symbols (round ended)
	-- and the settings gear's ring
	-- the HUD spec's components (brief 36; docs/detail-notes/36/hud-components.md), on the grid
	D.ChipHeight = D.TargetHeight -- every button and chip: the house's 44 px touch target
	D.TabHeight = D.TargetHeight -- a tab in its track: the house's 44 px touch target, as tall as a chip
	D.TrackPadding = U -- inside a tab track or list box, and between its tabs: one step
	D.OptionHeight = 8 * U -- a list box's option row: a usable touch target, tighter than a chip
	D.RowActionWidth = 30 * U -- a row's action button and a stepper: room for the longest action word
	D.PillSmallHeight = 7 * U -- a small pill (a tag-sized action): a tab's height
	D.KeyCapSize = 7 * U -- a key cap's side: a tab's height, so a key hint sits in a row of tabs
	D.TagHeight = 5 * U -- a tag (a short state word on a row): one LabelTextSize line and its inset
	D.SwitchWidth = 11 * U -- a switch's track
	D.SwitchHeight = 6 * U
	D.StripHeight = 7 * U -- an LED strip (a one-line readout): a tab's height
	D.RailHeight = 3 * U -- a progress or slider rail: a bar that reads at a glance
	D.TrackRadius = 5 * U -- a tab track's corners: fully round at TabHeight plus its padding
	D.TagPaddingX = 2 * U -- a tag's text inset from its round ends: tighter than a chip's, as a tag is shorter
	D.KeyPaddingX = 2 * U -- a key cap's text inset from its sides, for a key wider than KeyCapSize
	D.PillLargePaddingX = 4 * U -- a large pill's (a toast's) text inset from its round ends: a step past a chip's
	D.PillToastHeight = 9 * U -- a toast's pill (the MOON toast, BC-MOON-17): shorter than a target, as it is never pressed
	D.StripPaddingX = 6 * U -- an LED strip's side padding: its readout well in from the strip's ends
	-- the HUD spec's components, off the grid: a count, the spec's own px and its radii and icons
	D.OptionRows = 3 -- the rows a list box shows before it scrolls
	D.ScrollBarWidth = 2 -- px of a list box's scrollbar: the spec's hairline, thin beside the rows
	D.StepperButtonWidth = 30 -- px of a stepper's minus and plus: the spec's, a touch target inside RowActionWidth
	D.KeyCapRadius = 6 -- px of a key cap's corners: a key, not a pill
	D.SwitchThumb = 14 -- px of a switch's thumb: the spec's, inset inside SwitchHeight
	D.ListRadius = 18 -- px of a list box's corners: the spec's, a step softer than a panel's
	-- device px between adjacent touch targets at any HUD scale (docs/ops/ui-loop.md metric 6), after the scale, so off
	-- the grid: an edge-disc gap that scales below it is not used (EdgeSlot's RowGap tightening)
	D.TargetSpacing = 8
	-- Roblox's touch thumbstick area (the dynamic thumbstick's), shares of the screen: its left ThumbstickWidthShare and
	-- its lower ThumbstickHeightShare, as the boards draw it; the HUD keeps clear of it on touch (brief 61 item 183.4)
	D.ThumbstickWidthShare = 0.4
	D.ThumbstickHeightShare = 2 / 3
	-- a notch phone's safe insets in landscape, device px: each side's and the bottom's, as the Phone boards draw them
	-- and the screen-size matrix tests them (item 183.4)
	D.NotchSide = 47
	D.NotchBottom = 21
	-- the topbar's band on a phone, device px from the screen's top, as the phone boards draw it (item 183.3); other
	-- devices' is Kit.MoonPanel.TopbarReference
	D.TopbarPhone = 44
	-- a phone: a screen whose short side is this many px or less (the boards' breakpoint, brief 61 item 186.1;
	-- EdgeSlot.phone): on a phone an open edge panel keeps only its own disc on the rail
	D.PhoneShortSide = 500
	-- the phone screen a Play-test's phone view lays the HUD out for (PlayKitView.viewport; the Phone boards' landscape
	-- phone): width and height in px, touch 1, the parts of the ViewportOverrideAttribute's Vector3
	D.PhoneViewportWidth = 844
	D.PhoneViewportHeight = 390
	D.PhoneViewportTouch = 1
	-- an icon's box, px (brief 36 answer 13: line icons drawn from GUI shapes on HudIconShapes.Grid, answer 4), small
	-- to large, and its line
	D.IconSmall = 18
	D.IconMedium = 22
	D.IconRegular = 26
	D.IconLarge = 34
	D.IconStroke = 1.6 -- px of an icon's line on its HudIconShapes.Grid (brief 36 answer 13)
	-- the text sizes, px at ReferenceHeight
	D.ChipTextSize = 14 -- a button's or chip's label: "HANDS-UP WAVE" fits one dance chip
	D.LabelTextSize = 12 -- headings, readouts and the edge discs' labels
	D.TitleTextSize = 56 -- a panel's one large figure (the lift HUD's current floor): the HUD spec's big figure (brief 36
	-- answer 13)
	D.MessageTextSize = 18 -- a message read at a glance (the staff's announcement banner): between a chip's and a
	-- title's
	D.ControlTextSize = 24 -- a control that must read over a busy scene with the HUDs hidden (photo mode's overlay):
	-- the size the user approved there, still under a title's
	D.TightGap = U -- the ladder's first step: a MOON amount's coin to its number (components.md section 8)
	D.CoinMin = 10 -- a MOON amount's coin is never shorter (px; components.md section 8)
	-- a list's value row (STATS, EVENTS: a label and its VALUE number), RowGap apart
	D.ValueRowHeight = D.LabelHeight + D.TightGap
end
-- The spacing system's names (a list, so not in Kit.Display, which stays flat): the Kit blocks a client reads
-- instead of ReplicatedStorage.DalbitDisplay (the dance HUD's, the sky panel's, the settings', the emote wheel's) copy
-- them (Kit.displaySpacing). DisplayGrid: those on the grid, each a whole multiple of Unit.
Kit.DisplaySpacing = {
	"ReferenceHeight",
	"MinScale",
	"MaxScale",
	"Unit",
	"ScreenMargin",
	"ButtonSize",
	"ButtonGap",
	"PanelPadding",
	"SectionGap",
	"RowGap",
	"ChipHeight",
	"ChipPaddingX",
	"LabelHeight",
	"SliderHitHeight",
	"KnobSize",
	"CornerRadius",
	"GlyphWeight",
	"ChipTextSize",
	"LabelTextSize",
	"TitleTextSize",
	"MessageTextSize",
	"ControlTextSize",
	"TabHeight",
	"TrackPadding",
	"OptionHeight",
	"ScrollBarWidth",
	"RowActionWidth",
	"PillSmallHeight",
	"KeyCapSize",
	"TagHeight",
	"SwitchWidth",
	"SwitchHeight",
	"StripHeight",
	"RailHeight",
	"TrackRadius",
	"OptionRows",
	"StepperButtonWidth",
	"KeyCapRadius",
	"SwitchThumb",
	"ListRadius",
	"IconSmall",
	"IconMedium",
	"IconRegular",
	"IconLarge",
	"IconStroke",
	"TagPaddingX",
	"KeyPaddingX",
	"PillLargePaddingX",
	"StripPaddingX",
	"TargetSpacing",
	"PillToastHeight",
}
Kit.DisplayGrid = {
	"ScreenMargin",
	"ButtonSize",
	"ButtonGap",
	"PanelPadding",
	"SectionGap",
	"RowGap",
	"ChipHeight",
	"ChipPaddingX",
	"LabelHeight",
	"SliderHitHeight",
	"KnobSize",
	"CornerRadius",
	"GlyphWeight",
	"TabHeight",
	"TrackPadding",
	"OptionHeight",
	"RowActionWidth",
	"PillSmallHeight",
	"KeyCapSize",
	"TagHeight",
	"SwitchWidth",
	"SwitchHeight",
	"StripHeight",
	"RailHeight",
	"TrackRadius",
	"TagPaddingX",
	"KeyPaddingX",
	"PillLargePaddingX",
	"StripPaddingX",
	"PillToastHeight",
	"ButtonHeight",
	"StackWidth",
	"PaneWidth",
	"SlotBarHeight",
	"TightGap",
	"BlockGap",
	"ListLineHeight",
	"ValueRowHeight",
}
-- copies the spacing system into a client's Kit block `t`; returns t
function Kit.displaySpacing(t)
	for _, name in Kit.DisplaySpacing do
		t[name] = Kit.Display[name]
	end
	return t
end
-- The text roles: every screen text takes one, as a colour and a TextTransparency (HudText reads Text<Role> and
-- Text<Role>Transparency), and a change of state switches its role. Primary: lit or active (a selected chip, a value,
-- a title); Secondary: at rest (a button not selected, a quieter heading); Disabled: not available yet; Inverted: ink
-- on a lit field (InvertField).
do
	local D = Kit.Display
	D.TextPrimary, D.TextPrimaryTransparency = D.Led, 0
	D.TextSecondary = D.Led
	D.TextSecondaryTransparency = 0.45 -- resting text at 55% (brief 36 answer 8, the spec's own advice): passes AA on
	-- the glass, plainly quieter than lit
	D.TextDisabled = D.Led
	D.TextDisabledTransparency = 0.8 -- past RingTransparency: dimmer than a ring at rest, still legible as a word
	D.TextInverted, D.TextInvertedTransparency = D.InvertInk, 0
	-- Brass and Robux: a ring spend's words in its ring's colour (the MOON panel's SPEND RING and ROBUX RING, BC-MOON-9a)
	D.TextBrass, D.TextBrassTransparency = Kit.Palette.Brass[2], 0
	D.TextRobux, D.TextRobuxTransparency = Kit.Palette.RobuxGreen[2], 0
	D.TextRoles = "Primary,Secondary,Disabled,Inverted,Brass,Robux"
	D.LineHeight = 1.2 -- a label of several lines (HudText's `lines`): a fifth of a line between them, so they read
	-- apart at every text size
end
-- The ring roles: every ring round a disc, a key or a chip takes one, a RingWidth line round its border as a colour and
-- a transparency (HudText.ring and HudText.ringRole read Ring<Role> and Ring<Role>Transparency), and a change of state
-- switches its role. Rest: at rest; Lit: the selected, queued or active option; Strong: at rest over a busy scene with
-- the HUDs hidden (photo mode's keys); Disabled: not available now, as dim as Disabled text.
-- The plate roles: every glass plate takes one, Glass at Plate<Role>Transparency with its GlassEdge line (RingWidth)
-- at Plate<Role>EdgeTransparency (HudText.plate), in Plate<Role>'s colour. Panel: a panel's glass, a hint of the
-- scene behind; Solid: near opaque, behind text read over a busy scene (photo mode's overlay), in the spec's photo
-- plate near-black; Opaque: the Solid plate with nothing behind showing, for a surface opened over a panel's own
-- controls (the DJ panel's LOAD list and its leave confirm), whose lit lanes read through even Solid's hint.
do
	local D = Kit.Display
	D.RingRest, D.RingRestTransparency = D.Ring, D.RingTransparency
	D.RingLitTransparency = 0
	D.RingStrong = D.Ring
	D.RingStrongTransparency = 0.2 -- past RingTransparency: the user found the resting ring hard to read over a busy
	-- scene
	D.RingDisabled, D.RingDisabledTransparency = D.Ring, D.TextDisabledTransparency
	D.RingRoles = "Rest,Lit,Strong,Disabled"
	D.PlatePanelTransparency, D.PlatePanelEdgeTransparency = D.GlassTransparency, D.GlassEdgeTransparency
	D.PlateSolidTransparency = 0.05 -- near opaque, so no bright or busy scene shows through the text (GlassTransparency's
	-- hint of the scene is too much behind small type)
	D.PlateSolidEdgeTransparency = 0.3 -- its GlassEdge line plain on every side, not the faint frame of a panel
	D.PlatePanel = D.Glass
	D.PlateSolid = Kit.Palette.PlateBlack[2]
	D.PlateOpaque, D.PlateOpaqueTransparency = D.PlateSolid, 0
	D.PlateOpaqueEdgeTransparency = D.PlateSolidEdgeTransparency
	D.PlateRoles = "Panel,Solid,Opaque"
end
-- The house component hierarchy's tokens (brief 61 item 179; docs/ui-spec/moonlight-hud/components.md sections 1 and
-- 8; HudLook names them, ButtonRoles and the Hud* components read them).
-- Heights and widths, px at ReferenceHeight: ButtonHeight is every Button's of every role (item 177.1) and every Pill's,
-- ListRow's, Notice's and SlotPill's; ButtonCompactHeight is a compact Button's face, inside a SlotPill only (item
-- 179.1), its hit box still ButtonHeight; StackWidth is every ActionStack's (item 175), a pair's Half the stack less
-- RowGap, halved; PaneWidth a stack-holding Pane's, its content the stack's width; SlotBarHeight the hall strip Bar's.
-- The spacing ladder, each step double the one before: TightGap (coin and number, a name and its meta line), RowGap,
-- SectionGap, BlockGap (a container's blocks, item 177.4).
-- PanelMinScale: a panel and everything in it lays out at no less than this UIScale on any input, so its text and
-- targets never drop under their reference size.
-- Motion, seconds: PendingDelay, the wait before a pending state shows; ConfirmGuard, how long a CONFIRM ignores input
-- after it appears.
-- The text tiers (components.md 1.2), in rank order: TextTiers names them; Tier<Name>Size is each one's text size
-- name (HudText's, Kit.Display's <Size>TextSize) and Tier<Name>Role its text role at full strength. Action's role is
-- the default button role's rest words; a Button sets its own role's.
do
	local D = Kit.Display
	local U = D.Unit
	D.ButtonHeight = D.TargetHeight
	D.ButtonCompactHeight = D.PillSmallHeight
	D.StackWidth = 70 * U
	D.PaneWidth = D.StackWidth + 2 * D.PanelPadding
	D.SlotBarHeight = D.ButtonHeight + 2 * D.TrackPadding
	D.BlockGap = 8 * U
	D.PanelMinScale = 1
	D.PendingDelay = 0.3
	D.ConfirmGuard = 0.4
	D.TextTiers = "Figure,Title,Value,Action,Heading,Meta,Control"
	D.TierFigureSize, D.TierFigureRole = "Title", "Primary"
	D.TierTitleSize, D.TierTitleRole = "Message", "Primary"
	D.TierValueSize, D.TierValueRole = "Chip", "Primary"
	D.TierActionSize, D.TierActionRole = "Label", "Secondary"
	D.TierHeadingSize, D.TierHeadingRole = "Label", "Primary"
	D.TierMetaSize, D.TierMetaRole = "Label", "Secondary"
	D.TierControlSize, D.TierControlRole = "Control", "Primary"
end
-- Screen-only hierarchy and flush prompt ends (docs/ui-spec/88). Both densities are in device px.
-- Use the daylight backing even indoors for these surfaces; the shared world materials stay independent.
do
	local D = Kit.Display
	local U = D.Unit
	D.ScreenTitle, D.ScreenCompactTitle = 30, 22
	D.ScreenFeature, D.ScreenCompactFeature = 22, 18
	D.ScreenName, D.ScreenCompactName = 18, 16
	D.ScreenFigure, D.ScreenCompactFigure = 20, 16
	D.ScreenAction, D.ScreenCompactAction = 16, 14
	D.ScreenSupport, D.ScreenCompactSupport = 14, 13
	D.ScreenMeta, D.ScreenCompactMeta = 13, 12
	D.ScreenSymbol, D.ScreenCompactSymbol = 6 * U, 5 * U
	D.ScreenPad, D.ScreenCompactPad = 6 * U, 4 * U
	D.ScreenInner, D.ScreenCompactInner = 98 * U, 88 * U
	D.ScreenDisc, D.ScreenCompactDisc = 13 * U, D.TargetHeight
	D.ScreenSectionGap, D.ScreenCompactSectionGap = 4 * U, D.TargetSpacing
	D.ScreenRadius, D.ScreenCompactRadius = 5 * U, 4 * U
	D.ScreenPrompt, D.ScreenCompactPrompt = D.ScreenDisc, D.ScreenCompactDisc
	D.ScreenPromptPad, D.ScreenCompactPromptPad = 5 * U, 4 * U
	D.ScreenPromptText, D.ScreenCompactPromptText = 15, 14
	D.ScreenGap = D.TargetSpacing
	D.ScreenTarget = D.TargetHeight
	D.ScreenControlRadius = 3 * U
	D.ScreenMeterLabel = 27 * U
	D.ScreenMeterValue = 16 * U
	D.ScreenMeterThickness = U
	D.ScreenPromptGap = 3 * U
	D.ScreenPromptKey = 18
	D.ScreenGlass = rgb(17, 19, 22)
	D.ScreenGlassTransparency = D.GlassTransparencyDay
	D.ScreenEdgeTransparency = 0.7
	D.ScreenRingTransparency = 0.52
	D.ScreenCancel = rgb(67, 70, 73)
	D.ScreenFocusWidth = 2
	D.ScreenTintSeconds = 0.1
	D.ScreenEnterSeconds = 0.16
	D.ScreenExitSeconds = 0.12
	D.ScreenWaitSeconds = 0.2
	D.ScreenNoticeSeconds = 3
	D.ScreenEndRest = rgb(40, 44, 49)
	D.ScreenEndHover = rgb(65, 72, 80)
	D.ScreenEndPress = rgb(174, 187, 201)
	D.ScreenEndShift = 2
	D.ScreenEndScale = 0.84
	D.ScreenEndHoverSeconds = 0.14
	D.ScreenEndPressSeconds = 0.06
	D.ScreenEndScaleSeconds = 0.075
	D.ScreenEndHoldSeconds = 0.11
	D.ScreenEndRingTransparency = 0.58
	D.ScreenEndArcTransparency = 0.64
end
-- The button roles (brief 61 item 112, the user: "Buttons of different semantic meaning should have different colors,
-- sizing, focus, etc"): every HUD button takes one (HudNames.ButtonRole; HudChips.chip's `role`), as Button<Role><Token>
-- (studio/player/client/ButtonRoles.luau names them): Fill and FillTransparency (the face), TextRest and TextLit (the
-- text roles of its words at rest and lit), Ring, RingTransparency and RingLitTransparency (its ring, at rest and lit),
-- Focus (the gamepad focus ring's colour) and Height (px: ButtonHeight for every role, item 177.1). An unavailable
-- button of any role is the glass with the Disabled ring and text. Primary: the view's one main action, a solid Led
-- face with dark ink; Secondary: the Led ring, the house's button and the default; Tertiary: minor or navigation, words
-- only, still a full touch target; Spend: anything that spends MOON, a ring in the house's brass; Robux: anything that
-- spends Robux (passes, products, MOON packs, moments; brief 61 item 126), Spend's look in the Robux green, its R$
-- price on the button; Danger: risky or irreversible, its ring in the HUD's danger red (brief 61 item 128), its words
-- Led as Secondary's (item 132).
do
	local D = Kit.Display
	local brass, red, robux = Kit.Palette.Brass[2], Kit.Palette.DangerRed[2], Kit.Palette.RobuxGreen[2]
	D.ButtonPrimaryFill, D.ButtonPrimaryFillTransparency = D.Led, 0
	D.ButtonPrimaryTextRest, D.ButtonPrimaryTextLit = "Inverted", "Inverted"
	D.ButtonPrimaryRing, D.ButtonPrimaryRingTransparency = D.Led, 0
	D.ButtonPrimaryRingLitTransparency = D.RingLitTransparency
	D.ButtonPrimaryFocus = D.Led
	D.ButtonPrimaryHeight = D.ButtonHeight
	D.ButtonSecondaryFill, D.ButtonSecondaryFillTransparency = D.Button, D.ButtonTransparency
	D.ButtonSecondaryTextRest, D.ButtonSecondaryTextLit = "Secondary", "Primary"
	D.ButtonSecondaryRing, D.ButtonSecondaryRingTransparency = D.RingRest, D.RingRestTransparency
	D.ButtonSecondaryRingLitTransparency = D.RingLitTransparency
	D.ButtonSecondaryFocus = D.Led
	D.ButtonSecondaryHeight = D.ButtonHeight
	D.ButtonTertiaryFill, D.ButtonTertiaryFillTransparency = D.Button, 1 -- no face: words only
	-- full Led words at rest (brief 61 item 160): with no face or ring, the words alone carry the button
	D.ButtonTertiaryTextRest, D.ButtonTertiaryTextLit = "Primary", "Primary"
	D.ButtonTertiaryRing, D.ButtonTertiaryRingTransparency = D.Ring, 1 -- no ring in any state
	D.ButtonTertiaryRingLitTransparency = 1
	D.ButtonTertiaryFocus = D.Led
	D.ButtonTertiaryHeight = D.ButtonHeight
	D.ButtonSpendFill, D.ButtonSpendFillTransparency = D.Button, D.ButtonTransparency
	D.ButtonSpendTextRest, D.ButtonSpendTextLit = "Secondary", "Primary"
	D.ButtonSpendRing = brass
	D.ButtonSpendRingTransparency = 0.3 -- brass at 70%: plainly brass on the glass, short of lit
	D.ButtonSpendRingLitTransparency = D.RingLitTransparency
	D.ButtonSpendFocus = brass
	D.ButtonSpendHeight = D.ButtonHeight
	D.ButtonRobuxFill, D.ButtonRobuxFillTransparency = D.Button, D.ButtonTransparency
	D.ButtonRobuxTextRest, D.ButtonRobuxTextLit = "Secondary", "Primary"
	D.ButtonRobuxRing = robux
	D.ButtonRobuxRingTransparency = D.ButtonSpendRingTransparency -- as Spend's brass: plainly green, short of lit
	D.ButtonRobuxRingLitTransparency = D.RingLitTransparency
	D.ButtonRobuxFocus = robux
	D.ButtonRobuxHeight = D.ButtonHeight
	D.ButtonDangerFill, D.ButtonDangerFillTransparency = D.Button, D.ButtonTransparency
	D.ButtonDangerTextRest, D.ButtonDangerTextLit = D.ButtonSecondaryTextRest, D.ButtonSecondaryTextLit
	D.ButtonDangerRing = red
	D.ButtonDangerRingTransparency = 0 -- full: the measured contrast (item 128) holds only at full strength
	D.ButtonDangerRingLitTransparency = D.RingLitTransparency
	D.ButtonDangerFocus = red
	D.ButtonDangerHeight = D.ButtonHeight
	-- SpendMain and RobuxMain: Spend and Robux as the view's main action (note n1), filled in their colour with dark
	-- ink; Spend and Robux are their ring looks, when the action steps back beside another
	D.ButtonSpendMainFill, D.ButtonSpendMainFillTransparency = brass, 0
	D.ButtonSpendMainTextRest, D.ButtonSpendMainTextLit = D.ButtonPrimaryTextRest, D.ButtonPrimaryTextLit
	D.ButtonSpendMainRing, D.ButtonSpendMainRingTransparency = brass, 0
	D.ButtonSpendMainRingLitTransparency = D.RingLitTransparency
	D.ButtonSpendMainFocus = brass
	D.ButtonSpendMainHeight = D.ButtonHeight
	D.ButtonRobuxMainFill, D.ButtonRobuxMainFillTransparency = robux, 0
	D.ButtonRobuxMainTextRest, D.ButtonRobuxMainTextLit = D.ButtonPrimaryTextRest, D.ButtonPrimaryTextLit
	D.ButtonRobuxMainRing, D.ButtonRobuxMainRingTransparency = robux, 0
	D.ButtonRobuxMainRingLitTransparency = D.RingLitTransparency
	D.ButtonRobuxMainFocus = robux
	D.ButtonRobuxMainHeight = D.ButtonHeight
	-- SpendRing and RobuxRing: the MOON panel's ring spends (the States board's roles row, BC-MOON-9a): Spend and Robux
	-- with the ring at full and the words in its colour (the Brass and Robux text roles)
	D.ButtonSpendRingFill, D.ButtonSpendRingFillTransparency = D.Button, D.ButtonTransparency
	D.ButtonSpendRingTextRest, D.ButtonSpendRingTextLit = "Brass", "Brass"
	D.ButtonSpendRingRing, D.ButtonSpendRingRingTransparency = brass, 0
	D.ButtonSpendRingRingLitTransparency = D.RingLitTransparency
	D.ButtonSpendRingFocus = brass
	D.ButtonSpendRingHeight = D.ButtonHeight
	D.ButtonRobuxRingFill, D.ButtonRobuxRingFillTransparency = D.Button, D.ButtonTransparency
	D.ButtonRobuxRingTextRest, D.ButtonRobuxRingTextLit = "Robux", "Robux"
	D.ButtonRobuxRingRing, D.ButtonRobuxRingRingTransparency = robux, 0
	D.ButtonRobuxRingRingLitTransparency = D.RingLitTransparency
	D.ButtonRobuxRingFocus = robux
	D.ButtonRobuxRingHeight = D.ButtonHeight
	D.ButtonRoles = "Primary,Secondary,Tertiary,Spend,Robux,Danger,SpendMain,RobuxMain,SpendRing,RobuxRing"
	-- the gamepad focus ring (a button's SelectionImageObject): RingWidth wide in its role's Focus colour, this many
	-- px outside the button's edge, so a RingWidth of clear shows between it and the button's own ring
	D.ButtonFocusGap = 2 * D.RingWidth
end
-- The hall DJ panel's jog (brief 61 item 156; the Main and States boards in docs/detail-notes/61/dj-ui/, drawn by
-- ReplicatedStorage.DalbitPlayer.MixPanelJog over DalbitMix.MixJogRules, whose header says what each mark is). The band
-- and the centre are px at JogSize and scale with the jog; the notches, the gaps and the label angle are px (or degrees)
-- at ReferenceHeight and scale with the panel. Its ring is a ring role's (Lit on air, Rest, Disabled on a partner's deck).
do
	local D = Kit.Display
	D.JogSize = 142 -- px of the Main board's jog: the full panel's at scale 1
	D.JogTickDegrees = 6 -- a tick round the band every this many degrees (the board's 60 ticks)
	D.JogTurnSeconds = 1.8 -- the position notch's turn: once round per this much play time (a CDJ's 33 1/3 rpm platter)
	D.JogTickTransparency = 0.8 -- a tick at 20%: a texture on the band, under the ring
	D.JogTickDisabledTransparency = 0.9 -- an unavailable jog's ticks at 10%
	D.JogFillTransparency = D.TrackFillTransparency -- the band's fill at rest: a well, as a track's
	D.JogHeldFillTransparency = 0.84 -- the fill while a nudge is held, at 16%: plainly pressed
	D.JogLineTransparency = D.RuleTransparency -- the centre lines top and bottom: an inner rule
	D.JogCentre = D.PlateSolid -- the centre display's near-black, under the deck letter and the time
	D.JogCentreEdgeTransparency = D.FieldRingTransparency -- the centre's hairline rim at 30%
	D.JogCentreSize = 72 -- px of the centre display at JogSize
	D.JogBandInset = 6 -- px from the jog's edge to the ticked band's outside, at JogSize
	D.JogBandWidth = 4 -- px of the band, at JogSize
	D.JogLabelAngle = 45 -- degrees below level of the - and + labels, midway between the centre and the band
	D.JogCentreGap = 2 -- px between the deck letter and the time
	-- px (scale 1): a smaller jog shows the time alone (MixPanelConfig.Tabs' Tablet and Compact jogs, as their boards)
	D.JogLetterMinSize = 120
	D.JogCueNotchWidth = 2 -- px of the cue notch, standing JogCueNotchOut px out of the centre's rim
	D.JogCueNotchLength = 7
	D.JogCueNotchOut = 1
	D.JogPositionNotchWidth = 6 -- px of the position notch, from the centre's rim inward
	D.JogPositionNotchLength = 4
	D.JogPositionNotchRadius = 1 -- px of its corners
	D.JogFocusGap = 6 -- px from the jog's edge to a pad's half focus ring (the States board's PAD FOCUS)
end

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
	-- core and stair (the shaft's face is its side's); LobbyCeiling is a district shophouse's lit lobby ceiling
	-- (Shophouse), the lift halls have their own fill (Kit.LiftHall)
	LobbyCeiling = { class = "SurfaceLight", Face = Enum.NormalId.Bottom, Brightness = 1.5, Range = 24 },
	Shaft = { class = "SurfaceLight", Brightness = 0.6, Range = 16 },
	-- lower floor
	-- a cove's strip sits just under the ceiling: the widest angle washes it across the ceiling
	Cove = { class = "SurfaceLight", Face = Enum.NormalId.Top, Brightness = 5, Range = 20, Angle = 180 },
	BackBar = { class = "SurfaceLight", Face = Enum.NormalId.Bottom, Brightness = 2, Range = 6, Shadows = false },
	TrenchEmber = {
		class = "SurfaceLight",
		Face = Enum.NormalId.Top,
		Color = Kit.LightColorEmber,
		Brightness = 2,
		Range = 10,
	},
	Chandelier = { class = "PointLight", Brightness = 1, Range = 16 },
	-- the sconce's and panel's face is the one standing out from their wall
	Sconce = { class = "SurfaceLight", Brightness = 0.6, Range = 8 },
	Panel = { class = "SurfaceLight", Brightness = 0.6, Range = 8, Shadows = false },
	-- ECLIPSE (the LED edge's face is the block side it is on)
	RailStrip = {
		class = "SurfaceLight",
		Face = Enum.NormalId.Top,
		Color = Kit.LightColorLed,
		Brightness = 0.5,
		Range = 6,
		Shadows = false,
	},
	Led = { class = "SurfaceLight", Color = Kit.LightColorLed, Brightness = 0.5, Range = 4, Shadows = false },
	BackBarLed = {
		class = "SurfaceLight",
		Face = Enum.NormalId.Bottom,
		Color = Kit.LightColorLed,
		Brightness = 1,
		Range = 6,
		Shadows = false,
	},
	-- ECLIPSE light rig (phase 5c1). A moving head's lens is a cylinder whose axis (local X) points out of
	-- the lens, so its Right face shines along the beam. Brightness as a grill hood's pool, the brightest
	-- pools in the club; Range 60, the engine's cap, so a head on the halo (HALO_Z) reaches the pit floor at
	-- any tilt and the VIP ledge's middle from the halo's south half (the corona's 16 stops above the pit
	-- floor); a narrow Angle gives tight pools. Shadows on (the user), so the pools cut round people. These are a
	-- head's burst state: at rest Build.ClubRig opens it to WASH_ANGLE, WASH_RANGE and WASH_LEVEL (item 17).
	ClubHead = {
		class = "SpotLight",
		Face = Enum.NormalId.Right,
		Color = Kit.LightColorLed,
		Brightness = 3,
		Range = 60,
		Angle = 20,
	},
	-- strobes fire straight down: Range 20 reaches the pit floor (-2) from under the halo with margin;
	-- bright, as it is lit only for a flash; no shadows (the user)
	ClubStrobe = {
		class = "SurfaceLight",
		Face = Enum.NormalId.Bottom,
		Color = Kit.LightColorLed,
		Brightness = 4,
		Range = 20,
		Shadows = false,
	},
	-- the LED wall behind the DJ washes the DJ and the pit's east end (the wall to the pit's east rim is
	-- about 22); as bright as a corona light at full; the face is the one toward the room; no shadows (the user)
	ClubLedWall = { class = "SurfaceLight", Color = Kit.LightColorLed, Brightness = 1, Range = 24, Shadows = false },
	-- the DJ front light (brief 18 item 38, the user's option A): the console's DJ-side face lights the DJs' faces
	-- against the LED wall behind them, softly (their spot is about a console's depth off it, so Range 8 holds them
	-- and fades before the wall); in the LED wall's white; RaveRig keeps it on the music's fill, never under its DjFloor;
	-- no shadows (the user, as the LED wall's)
	DjFront = {
		class = "SurfaceLight",
		Color = Kit.LightColorLed,
		Brightness = 1,
		Range = 8,
		Angle = 120,
		Shadows = false,
	},
	-- violet light under the flush door: a small pool on the HWA floor in front of it (the face is the one
	-- toward HWA), dim like an accent; no shadows
	ClubDoorLeak = {
		class = "SurfaceLight",
		Color = Kit.LightColorUv,
		Brightness = 1,
		Range = 6,
		Angle = 120,
		Shadows = false,
	},
	-- the vestibule's photo wall: its halo lights a guest at the floor mark (PHOTO_MARK_SET out) and the wall's
	-- face, as bright as a corona light at full; the face is the one toward the room; no shadows (a backlit sign)
	ClubPhoto = { class = "SurfaceLight", Color = Kit.LightColorLed, Brightness = 1, Range = 8, Shadows = false },
	-- the corona's 8 lights (Plan.CORONA_LIGHTS) on hidden carriers just under its oval, shining down, their Range
	-- stopping above the pit floor; at full here, Build.ClubRig scales them by CORONA_GLOW and the halo's glow;
	-- shadows on (the user)
	Corona = {
		class = "SurfaceLight",
		Face = Enum.NormalId.Bottom,
		Color = Kit.LightColorLed,
		Brightness = 1,
		Range = 16,
	},
	-- the colour wash's par cans (item 17; Plan.WASH_PARS) under the halo's outer ring, shining straight down
	-- (the lens's Right face, as a head's) into the pit in the wash's colour: a wide soft rim from above on the dancers;
	-- dim (half the Play test's "stronger" 2, the user's "in between"); Range 18 reaches the pit floor from the halo;
	-- built in LightColorUv, Build.ClubRig colours and breathes them; no shadows (the user's in-between pick)
	ClubPar = {
		class = "SpotLight",
		Face = Enum.NormalId.Right,
		Color = Kit.LightColorUv,
		Brightness = 1,
		Range = 18,
		Angle = 90,
		Shadows = false,
	},
	-- HWA lower's hidden downlights (item 5; starting values, set at the values test in the place): a lit square
	-- recessed in a black ring. From Z_LOWER_CEIL a Range of 20 reaches the floor with margin, and the 60 degree cone
	-- pools about 9 in radius on the floor: one lounge group, or 12 of the counter. A third of a hood's brightness,
	-- so the hoods, the trench and the lamps stay the brightest points. Shadows on over the seating.
	HwaDown = { class = "SurfaceLight", Face = Enum.NormalId.Bottom, Brightness = 1, Range = 20, Angle = 60 },
	-- the walkways' downlights: half as bright, no shadows (no furniture under them)
	HwaWalkDown = {
		class = "SurfaceLight",
		Face = Enum.NormalId.Bottom,
		Brightness = 0.5,
		Range = 20,
		Angle = 60,
		Shadows = false,
	},
	-- the picture light over the UMBRA bookcase door's HWA face (item 9): a small accent down the shelves, no shadows
	PictureLight = {
		class = "SpotLight",
		Face = Enum.NormalId.Bottom,
		Brightness = 1,
		Range = 4,
		Angle = 60,
		Shadows = false,
	},
	-- UMBRA's fireplace (F3): an ember light's colour and brightness with the reach of a room; shadows on, so the
	-- firelight throws the furniture's shadows (the client motion script flickers it)
	Fireplace = { class = "PointLight", Color = Kit.LightColorEmber, Brightness = 1.2, Range = 10 },
}
-- the park's ceiling lights on their beams' long sides: a soft warm glow on the wood, no stripes (brief 79 item 15)
Kit.Light.ParkSoffit = { class = "SurfaceLight", Brightness = 0.05, Range = Kit.Light.Soffit.Range, Shadows = false }

-- phase 5o step A: the ground district's street lamps (District.luau), a pool on the walk under each head: from a 14
-- high head (DETAIL_GROUND lamp.h) Range 20 reaches the paving with margin and the wide cone spreads about the
-- 40-stud lamp spacing; a lobby ceiling's brightness. No shadows: the sun and the towers cast the street's.
Kit.Light.StreetLamp =
	{ class = "SpotLight", Face = Enum.NormalId.Bottom, Brightness = 1.5, Range = 20, Angle = 120, Shadows = false }

-- The shared client motion script (Build.Ambient, item 19.4; README section 13): its CollectionService tags and its
-- values, which Build.motion sets as attributes on the script. Slow and small. Starting values, confirmed in Play.
Kit.Motion = {
	FlickerTag = "AmbientFlicker", -- fire lights and embers that flicker
	FanTag = "AmbientFan", -- ceiling fans' Blades models, turning about their Pivot attribute
	SwayTag = "AmbientSway", -- tree-canopy parts, leaning about their tree's Pivot attribute
	SteamTag = "AmbientSteam", -- stone-pot steam ParticleEmitters
	FlickerMin = 0.7, -- a flickering light's brightness falls to this fraction of its rest value at most
	FlickerRate = 6, -- noise steps a second: a slow fire's flicker, never a strobe
	FanSpeed = 45, -- degrees a second: a slow wicker fan, one turn in 8 s
	SwayAngle = 2, -- degrees a canopy leans either way
	SwayPeriod = 7, -- seconds: one sway and back
	SteamRate = 1.5, -- puffs a second from a stone pot: a thin wisp, not a cloud
	SteamLife = 3, -- seconds each puff lives
	SteamSpeed = 0.3, -- studs a second it rises: slow
	SteamSize = 0.4, -- a puff's size, growing to twice it: about a stone pot's width (the smoke
	-- texture, SteamTexture, fills its square, so a puff reads its full size)
	SteamTransparency = 0.85, -- faint
	Range = 120, -- studs from the camera within which the script moves anything
}

-- Kit.ClientGate: the clients' per-frame runtime gates (the module KitClientGate).
local makeClientGate = require(script.Parent.KitClientGate)
Kit.ClientGate = makeClientGate()

-- Kit.Player: the player's movement (the module KitPlayer).
local makePlayer = require(script.Parent.KitPlayer)
Kit.Player = makePlayer()

-- Sound (README section 14), from the Roblox audio library: licensed partner audio, no uploads.
-- Assets: each sound's asset id, its library name and source, why it is here, and its player
-- volume. The music was picked by length, library and title (a track can't be heard from a
-- script); the user's Play review is the audition.
Kit.Sound = {}
-- HWA's music level: its emitters cover the whole of HWA and overlap (Kit.Sound.Zones.Hwa), so each track plays this low
-- to put the floor at about the main floor's dining level (DECISIONS 5d-34; the field's model,
-- docs/detail-notes/5d/tools/hwa_field.py)
local HWA_MUSIC = 0.08
Kit.Sound.Assets = {
	LobbyHum = {
		id = 9125446564,
		name = "Command Room Tone Deep Air Conditioning Hum 2 (PSE)",
		why = "the lift lobby's muffled hum",
		volume = 0.4,
	},
	Water = { id = 9119647236, name = "Stream Small River 1 (PSE)", why = "the hall's water channels", volume = 0.5 },
	MusicDj = {
		id = 105297737079379,
		name = "Terrace After Dark (Soulful Mix) (DistroKid, Deep Vocallo)",
		why = "the hall DJ: soulful deep house for an arrival hall",
		volume = 0.5,
	},
	MusicDining = {
		id = 1842214884,
		name = "Mellowment (APM)",
		why = "quiet music in the dining zones: the longer, mellower of the two APM candidates",
		volume = 0.3,
	},
	Sizzle = {
		id = 9114542867,
		name = "Fry Or Sizzle 1 (PSE)",
		why = "the grill tables: the first sizzle loop",
		volume = 0.3,
	},
	Wind = {
		id = 9114057128,
		name = "Desert Wind Whistley Light Gusts 2 (PSE)",
		why = "wind in the open portal",
		volume = 0.4,
	},
	Leaves = {
		id = 9116248034,
		name = "Leaf Movement 3 (PSE)",
		why = "the portal garden's trees; no birds at 600 m",
		volume = 0.3,
	},
	MusicLower = {
		id = 110831173378858,
		name = "Moonlight Lounge (DistroKid)",
		why = "deeper, slower music on the lower floor; Dalbit is moonlight",
		volume = HWA_MUSIC,
	},
	-- 3/7 of the music's level (7.4 dB under it), the balance tuned in phase 5b
	BarWalla = {
		id = 9112746607,
		name = "Bar Walla Los Angeles 1 (PSE)",
		why = "HWA's walla: a small crowd at a bar with glass and ice, low so the talk stays a murmur",
		volume = HWA_MUSIC * 3 / 7,
	},
	-- the crowd's cheer on a player DJ's HYPE (WorkConfig.Decks.HypeCheer), an Effects sound: 3.8 s
	HypeCheer = {
		id = 9120974708,
		name = "Wrestling Crowd 8 (SFX)",
		why = "the crowd cheers when a player DJ hits HYPE, at both decks",
		volume = 0.6,
	},
	MusicEclipse = {
		id = 132406979286759,
		name = "Modern Techno Instrumental Mix (DistroKid)",
		why = "the club's set: the longest techno candidate, so the fewest repeats",
		volume = 0.8,
	},
	MusicUmbra = {
		id = 92315202227466,
		name = "Blue Hour Jazz (DistroKid)",
		why = "low, close jazz in the speakeasy at dusk",
		volume = 0.3,
	},
	UmbraTone = { id = 9125446543, name = "Deep AC Hum 1 (PSE)", why = "UMBRA's low room tone", volume = 0.15 },

	-- playlist tracks (DECISIONS 5d-10), each at its zone's in-use track's volume; the user's Play review is the
	-- audition
	DjSmoothHorizon = {
		id = 129946272187651,
		name = "Smooth Horizon (DistroKid, Aura Veraz)",
		why = "the hall DJ: the in-use track's deep-house lounge family, smooth",
		volume = 0.5,
	},
	DjAfterhours = {
		id = 136675939357510,
		name = "Afterhours Vibe (DistroKid, Aura Veraz)",
		why = "the hall DJ: the same album, an after-hours tone for the evening",
		volume = 0.5,
	},
	DjSerenityBay = {
		id = 102043756780351,
		name = "Serenity Bay (DistroKid, Chillout Lounge Music)",
		why = "the hall DJ: over four minutes of lounge house, so few changes",
		volume = 0.5,
	},
	DiningQuietJazz = {
		id = 122197983100024,
		name = "Quiet Jazz for Restaurant Nights (DistroKid, ARVO Ambient Field)",
		why = "the dining zones: quiet restaurant jazz, over four minutes",
		volume = 0.3,
	},
	DiningTableForTwo = {
		id = 134524664210033,
		name = "Table for Two (DistroKid, ARVO Ambient Field)",
		why = "the dining zones: the same restaurant-jazz album",
		volume = 0.3,
	},
	DiningNearTheWindow = {
		id = 138384476501129,
		name = "Background Jazz Near the Window (DistroKid, ARVO Ambient Field)",
		why = "the dining zones: the same album; tables by the glass",
		volume = 0.3,
	},
	HwaMoonlightRomance = {
		id = 80000517899797,
		name = "Moonlight Lounge Romance (DistroKid, Lounge Music Serenity)",
		why = "the lower floor: slow late-night lounge; Dalbit is moonlight",
		volume = HWA_MUSIC,
	},
	HwaMoonlightWhisper = {
		id = 80001685221451,
		name = "Moonlight Whisper Lounge (DistroKid, Diana Jonews)",
		why = "the lower floor: the longest slow lounge track (5.9 min)",
		volume = HWA_MUSIC,
	},
	HwaPlaceWithoutTime = {
		id = 119722312754654,
		name = "A Place Without Time (DistroKid, Nym.o)",
		why = "the lower floor: downtempo electronica, deep and slow, more future than jazz",
		volume = HWA_MUSIC,
	},
	EclipseDarkTechno = {
		id = 81363891323914,
		name = "Dark Techno (DistroKid, Oro Loco)",
		why = "the club's set: the in-use track's album, six minutes of dark techno",
		volume = 0.8,
	},
	EclipseDarkHouse = {
		id = 130686419149176,
		name = "Club Music 2026 Dark House (DistroKid, Oro Loco)",
		why = "the club's set: the same album, five minutes of dark house",
		volume = 0.8,
	},
	EclipseTechnoPulse = {
		id = 80225919436233,
		name = "Deep House Techno Pulse (DistroKid, Deep House Sanctuary)",
		why = "the club's set: five minutes of deep house techno",
		volume = 0.8,
	},
	EclipseMinimalTechno = {
		id = 95955214052101,
		name = "Deep Focus Futuristic Minimal Techno (DistroKid, Love Sleep Repeat)",
		why = "the club's set: futuristic, restrained minimal techno",
		volume = 0.8,
	},
	-- ECLIPSE's hard techno (Kit.Sound.Party.Eclipse; the user's picks, brief 18 §5 item 9), at the club set's volume
	EclipseIndustrialHeartbeat = {
		id = 140420168611046,
		name = "Industrial Heartbeat (Dark Techno) (DistroKid, Herri Hauser)",
		why = "the club's hard set: five minutes of dark industrial techno for a sustained peak",
		volume = 0.8,
	},
	EclipseGravityPulse = {
		id = 80998757630565,
		name = "Gravity Pulse Through Endless Darkness (DistroKid, Ultimate Music Drive)",
		why = "the club's hard set: hard, driving industrial techno",
		volume = 0.8,
	},
	EclipseDarkMatter = {
		id = 135249159607746,
		name = "DARK MATTER Hard Techno (DistroKid, ZAVRO)",
		why = "the club's hard set: dark hard techno",
		volume = 0.8,
	},
	EclipseAcidWasteland = {
		id = 96098552379356,
		name = "Industrial Techno : Acid Wasteland (DistroKid, George Kraniotakis)",
		why = "the club's hard set: raw industrial techno with an acid line",
		volume = 0.8,
	},
	EclipseHardstyle = {
		id = 1839246774,
		name = "Hardstyle (APM, Kosinus)",
		why = "the club's hard set: the library's own hardstyle-leaning techno",
		volume = 0.8,
	},
	DjPartyMesmerize = {
		id = 86296207348812,
		name = "Mesmerize (APM, Joshua Thomas Weller)",
		why = "the hall's event set (the user's pick): hypnotic analog melodic techno, dark to warm",
		volume = 0.5,
	},
	DjPartyMoon = {
		id = 138773736757090,
		name = "Moon (APM, Joshua Thomas Weller)",
		why = "the hall's event set (the user's pick): the same album's night cut",
		volume = 0.5,
	},
	UmbraEmptyJazzBar = {
		id = 135265275902947,
		name = "Empty Jazz Bar (DistroKid, NOIR TOM JAZZ)",
		why = "the speakeasy: the in-use track's album, low sax",
		volume = 0.3,
	},
	UmbraPianoBarJazz = {
		id = 1841984324,
		name = "Piano Bar Jazz (b) (APM, KPM Main Series)",
		why = "the speakeasy: APM smooth piano-bar jazz, nearly four minutes",
		volume = 0.3,
	},
	UmbraSeatNearStage = {
		id = 123478785061928,
		name = "A Seat Near the Stage (DistroKid, NY Piano Lounge)",
		why = "the speakeasy: a late-night piano trio",
		volume = 0.3,
	},

	-- the grill tables' second and third sizzle loops (DECISIONS 5d-11), at the first's volume
	Sizzle2 = {
		id = 9114542880,
		name = "Fry Or Sizzle 2 (PSE)",
		why = "the grill tables: the second sizzle loop, the same session as the first, 32 s",
		volume = 0.3,
	},
	Sizzle3 = {
		id = 93132518920784,
		name = "Frying Halloumi Cheese (DistroKid, Human Sound Recorder)",
		why = "the grill tables: the third sizzle loop, 72 s; the only other long pan sizzle in the library "
			.. "(not auditioned: the user's Play review decides)",
		volume = 0.3,
	},
	-- the walla beds (DECISIONS 5d-11); HWA's is BarWalla above
	WallaDining = {
		id = 9112862817,
		name = "Restaurant Ambience 4 (PSE)",
		why = "the dining zones' murmur: distant silverware and glass, a 61 s loop",
		volume = 0.2,
	},
	WallaUmbra = {
		id = 9112832954,
		name = "Murmur Walla 1 (PSE)",
		why = "the speakeasy's murmur: a small group, subdued, a 56 s loop",
		volume = 0.12,
	},
	-- the city at the portal (DECISIONS 5d-12); lowpass: an AudioFilter's cut-off (Hz) after the player
	Traffic = {
		id = 9112798079,
		name = "Japanese Traffic 3 (PSE)",
		why = "far traffic at the portal's open ends: a hotel's 5th-floor recording, the highest in the library, "
			.. "low-passed to read as 600 m down",
		volume = 0.35,
		lowpass = 700,
	},
	Gusts = {
		id = 9113286969,
		name = "Barstow Wind Light Blustery Low Howl 2 (PSE)",
		why = "gusts at the portal's open ends, lower than the portal's whistling wind",
		volume = 0.3,
	},
	TaxiHum = {
		id = 9125548429,
		name = "Energy Pass Bys Slow Buzzing Synth Drone Hum (PSE, 27 s)",
		why = "an air taxi's hover hum: a soft synth drone, quiet future",
		volume = 0.5,
	},
	TaxiHumAlt = {
		id = 9125548393,
		name = "Energy Pass Bys Slow Buzzing Synth Drone Hum (PSE, 28 s)",
		why = "the same hum's other take, on every other craft so neighbouring craft don't play one loop",
		volume = 0.5,
	},
	-- the small sounds (DECISIONS 5d-17): one-shots
	FlushOpen = {
		id = 9119569390,
		name = "Stairwell Door 1 (PSE)",
		why = "the ECLIPSE flush door opening: a heavy metal door and its latch",
		volume = 0.5,
	},
	FlushClose = {
		id = 9114153594,
		name = "Door Slams 8 (PSE)",
		why = "the ECLIPSE flush door closing: the heavy thud and latch",
		volume = 0.5,
	},
	BookcaseOpen = {
		id = 9114135682,
		name = "Door Creak 1 (PSE)",
		why = "UMBRA's bookcase doors opening: a short wood creak (2.3 s)",
		volume = 0.4,
	},
	BookcaseClose = {
		id = 9120838740,
		name = "Wood Door Creak Squeak 1 (PSE)",
		why = "UMBRA's bookcase doors closing: a wood creak and squeak",
		volume = 0.4,
	},
	LiftDing = {
		id = 9114302479,
		name = "Elevator Bell Synth Chimes 11 (PSE)",
		why = "a lift arriving in the lift lobby: a pure synth chime, no door noise (the lifts are scenery)",
		volume = 0.4,
	},
	KitchenPanRattle = {
		id = 9125720578,
		name = "Pan Rattle Movement On Stove Placing On Off (PSE)",
		why = "kitchen bustle: a pan set on the range",
		volume = 0.35,
	},
	KitchenPanScrape = {
		id = 9114542854,
		name = "Fry Pan Scrape Stove 1 (PSE)",
		why = "kitchen bustle: a pan scraped",
		volume = 0.35,
	},
	KitchenPlate = {
		id = 9117654146,
		name = "Plate China Or Ceramic 1 (PSE)",
		why = "kitchen bustle: a plate set down",
		volume = 0.35,
	},
	KitchenPlates = {
		id = 9117656067,
		name = "Plates Moving Dishes 1 (PSE)",
		why = "kitchen bustle: plates and utensils moved (7 s)",
		volume = 0.3,
	},
	KitchenPots = {
		id = 9117857275,
		name = "Pots And Pans 2 (PSE)",
		why = "kitchen bustle: a muffled pots-and-pans clatter",
		volume = 0.25,
	},
	-- UMBRA's fire and gramophone (DECISIONS 5d-17): loops
	Fire = {
		id = 9112780193,
		name = "Fireplace Constant Burning Flame 1 (PSE)",
		why = "UMBRA's fireplace: a crackly constant flame, a 36 s loop",
		volume = 0.35,
	},
	Record = {
		id = 1847366261,
		name = "Shellac Record Noise (APM)",
		why = "UMBRA's gramophone under the jazz: 78 rpm surface noise, a gramophone's own records, 92 s "
			.. "(not auditioned)",
		volume = 0.15,
	},
	-- rain (DECISIONS 5d-15): loops; the lower floor's a quieter recording at a lower volume
	RainGlass = {
		id = 9112856881,
		name = "Rain On Window 1 (PSE)",
		why = "rain on the main floor's glass and into the portal: medium-heavy rain on a window",
		volume = 0.4,
	},
	RainLower = {
		id = 9112858540,
		name = "Rain Through Nearly Closed Window 1 (PSE)",
		why = "rain heard on the lower floor: distant and constant, quieter than the main floor's",
		volume = 0.2,
	},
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
	ease = 3, -- seconds: a room fills or empties gradually, never in a step
}
-- BarWalla's volume above is its level in an empty HWA, its walla floor, so a full HWA is louder
Kit.Sound.Assets.BarWalla.volume /= Kit.Sound.Walla.floor
-- Zones: the assets each zone's emitters play, and the emitters' roll-off: full volume within near
-- studs, silent beyond far, falling by `mode` (InverseTapered: quickly near the source, the usual
-- choice; Linear: evenly). Build places the emitters at the zone's plan points. Options:
--   faded    sounds that run through their own AudioFader (named <key>Fader), each with its built volume; the server
--            sets them (the walla, the rain and the portal's wind in the rain), and MusicRooms sets the music zones'
--            on each client (Kit.Sound.Rooms; built at 1)
--   pitch    the zone's points are a regular spread over its floor about this many studs apart (Build: HWA's)
--   oneShot  its players neither loop nor play on their own; the server plays one now and then: every {min, max}
--            seconds at random
--   muffle   ECLIPSE's set: see Kit.Sound.Muffle
-- An asset's `lowpass` puts an AudioFilter of type lowpassFilter at that cut-off (Hz) after its player.
local TAPERED, LINEAR = Enum.DistanceAttenuationMode.InverseTapered, Enum.DistanceAttenuationMode.Linear
Kit.Sound.lowpassFilter = Enum.AudioFilterType.Lowpass24dB -- a moderate slope: distance, not a wall
local WALLA = Kit.Sound.Walla
Kit.Sound.Zones = {
	Lobby = { sounds = { "LobbyHum" }, mode = TAPERED, near = 4, far = 30 },
	Water = { sounds = { "Water" }, mode = TAPERED, near = 4, far = 40 },
	-- the hall DJ carries through the hall side (the user), fading evenly: far reaches the hall's far corners, where it
	-- meets north dining (NORTH_RAFTS' south edge) at the west wall and at INT_X, about 180 from DJ_SPOT; MusicRooms
	-- keeps it out of the dining rooms, the wind portal and the lower floor. Its one emitter hangs `z` studs above the
	-- main floor, at the top of the speaker slabs (Plan.SPEAKER_H: where the booth's sound is flown), in free air over
	-- the DJ's head and the console's gear, which the acoustic simulation would otherwise muffle it through; its plan
	-- point stays DJ_SPOT. A zone without `z` hangs its emitters Kit.Detail.SOUND_Z up.
	Dj = {
		sounds = { "MusicDj" },
		faded = { MusicDj = 1 },
		mode = LINEAR,
		near = 20,
		far = 180,
		z = Plan.SPEAKER_H,
	},
	-- the grill tables' sizzle is each table's own (Kit.Sound.Sizzle)
	Dining = {
		sounds = { "MusicDining", WALLA.zones.Dining },
		faded = { MusicDining = 1, [WALLA.zones.Dining] = WALLA.floor },
		mode = TAPERED,
		near = 10,
		far = 60,
	},
	-- the wind rises in the rain (Kit.Sound.Rain), so it runs through a fader at 1 when dry
	Portal = { sounds = { "Wind", "Leaves" }, faded = { Wind = 1 }, mode = TAPERED, near = 10, far = 80 },
	-- the city at the portal's open ends (DECISIONS 5d-12): far traffic and gusts
	City = { sounds = { "Traffic", "Gusts" }, mode = TAPERED, near = 10, far = 60 },
	-- BarWalla is HWA's walla, so the bar sounds rise with HWA's seated count. Its points cover the whole of HWA
	-- (DECISIONS 5d-34): a regular spread over the open floor `pitch` apart and one at each private room's table, rolling
	-- off evenly, so every spot hears a few of them; pitch, near and far keep the modelled field within about 6 dB
	-- over the open floor and the rooms (docs/detail-notes/5d/tools/hwa_field.py)
	Hwa = {
		sounds = { "MusicLower", WALLA.zones.Hwa },
		faded = { MusicLower = 1, [WALLA.zones.Hwa] = WALLA.floor },
		mode = LINEAR,
		near = 16,
		far = 40,
		pitch = 32,
	},
	-- speakers throughout the club, so it sounds about the same anywhere in it (the user; measured
	-- within about 4 dB); muffle: through a fader and low-pass filter that MusicRooms sets on each
	-- client
	Eclipse = { sounds = { "MusicEclipse" }, mode = TAPERED, near = 35, far = 80, muffle = true },
	Umbra = {
		sounds = { "MusicUmbra", "UmbraTone", WALLA.zones.Umbra },
		faded = { MusicUmbra = 1, [WALLA.zones.Umbra] = WALLA.floor },
		mode = TAPERED,
		near = 6,
		far = 40,
	},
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
		oneShot = true,
		every = { 1.5, 6 },
		mode = TAPERED,
		near = 4,
		far = 35,
	},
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
-- The rain (DECISIONS 5d-15): the server reads the rain level (0..1) from the sky's schedule
-- (ReplicatedStorage.DalbitSky.RainLevel on ReplicatedStorage.SkySync) every `interval` seconds and sets each rain
-- fader (zone -> sound) to it, and the portal's wind fader to 1 + level * windLift (the wind stronger in the rain).
Kit.Sound.Rain = {
	faders = { Rain = "RainGlass", RainLower = "RainLower" },
	wind = { Portal = "Wind" },
	windLift = 0.5,
	interval = 0.5, -- seconds; a shower fades in over minutes, so each step is too small to hear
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
	near = 40, -- a craft is 24 long: full volume within a couple of lengths
	far = 500, -- the routes keep 300 from the plate (context_plan.py TAXI_CLEAR): heard from the nearer legs
}
-- Footsteps (DECISIONS 5d-9): Roblox's own footstep (RbxCharacterSounds' Running), varied by the material under each
-- character (Humanoid.FloorMaterial) by a client script (ReplicatedStorage.DalbitSound.Footsteps). Groups: a volume
-- and a playback speed (pitch with it) as multiples of the engine's own, and the Enum.Material names in the group;
-- any other material keeps the engine's. Npc: a model tagged npcTag (6a's NPCs) has no RbxCharacterSounds, so it
-- gets its own running sound from the engine's footstep file, at RbxCharacterSounds' Running volume, speed and
-- roll-off, played while it moves faster than `moving` (RbxCharacterSounds' own threshold).
Kit.Sound.Footsteps = {
	interval = 0.1, -- seconds between checks of each character's floor: a stride is about 0.3 s
	probe = 2.5, -- studs a ray reaches below HipHeight and the root's half height for the floor when FloorMaterial
	-- reads Air: an R6's 2-stud legs (its HipHeight is 0) and a step
	npcTag = "DalbitNpc",
	Groups = {
		-- stone, slate and marble: crisp
		Crisp = {
			volume = 1,
			speed = 1.1,
			materials = {
				"Slate",
				"Marble",
				"Limestone",
				"Concrete",
				"Granite",
				"Basalt",
				"Pavement",
				"Cobblestone",
				"Brick",
				"Sandstone",
				"Rock",
				"CeramicTiles",
				"Glass",
			},
		},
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
		volume = 0.65, -- RbxCharacterSounds' Running (the engine's PlayerScripts), so an NPC steps like a player
		speed = 1.85,
		mode = TAPERED, -- RbxCharacterSounds' emitter falls as 5 / distance from 5 to 150: an inverse roll-off
		near = 5,
		far = 150,
		moving = 0.5, -- studs a second
	},
}
-- ECLIPSE's set heard through its doors (MusicRooms; DECISIONS 5d-33): its low-pass cut-off (Hz) and volume inside the
-- club (with the vestibule), and through an open door: Open's at the door's opening, falling evenly to nothing `reach`
-- studs from it, and only in the room that door opens onto (the flush door HWA, UMBRA's bookcase UMBRA). With the doors
-- shut nothing of the club is heard outside it, and on the main floor nothing at all (Kit.Sound.Rooms).
-- Both volumes carry the club's one gain, `level`: the set's nine emitters play in step, so at the dance floor's
-- loudest spot (plate (195, 170)) they sum 17.2 dB over the player, and the loudest track, at its asset volume
-- (Kit.Sound.Assets.MusicEclipse.volume), would peak at the ear about 15 dB over full scale. The level, 16.3 dB down,
-- brings that peak to about -1 dBFS. Inside the club the set plays at the level; through an open door, at a share of it.
do
	local level = 10 ^ (-16.3 / 20)
	Kit.Sound.Muffle = {
		filter = Enum.AudioFilterType.Lowpass24dB,
		Inside = { frequency = 20000, volume = level },
		-- reach: a short spill by the door, none deep in the room: HWA's nearest seats to the flush door (its open grill
		-- table at Plan.HWA_OPEN_TABLES' (137, 150), about 21 off) hear it faintly, the bar lounge not at all
		Open = { frequency = 2500, volume = 0.8 * level, reach = 24 },
	}
end

-- The music each client hears (MusicRooms; DECISIONS 5d-35): one music zone at each spot. Each floor lists its music
-- zones; a zone plays in its rooms (Systems.Sound derives them from Plan: on the main floor the hall DJ's are the hall,
-- the lift lobby, the kitchen and core-side dining; on the lower floor ECLIPSE's is Kit.clubBox and UMBRA's its room),
-- and the floor's first zone everywhere else on that floor (the main floor's Dining: its dining rooms, the wind portal
-- and the rest of the floor outside the hall side; HWA). Each zone's music runs through its
-- fader (<key>Fader, the zone's Kit.Sound.Playlists first key), which MusicRooms sets on each client to the floor's
-- weight times the room's: the room's moves between 0 and 1 over `fade` seconds as the listener crosses into or out
-- of it, and the floor's runs with the listener's height from 0 below the lower ceiling (the lower floor, and the
-- stair from its landing down) to 1 at the main floor's level, so the stair's upper flight crosses from one floor's music to
-- the other's. ECLIPSE's own level outside its room is its door spill (Kit.Sound.Muffle).
Kit.Sound.Rooms = {
	Main = { "Dining", "Dj" },
	Lower = { "Hwa", "Eclipse", "Umbra" },
	fade = 1, -- seconds: a walker (the default WalkSpeed) covers 16 studs in it, a threshold rather than a room
	interval = 0.2, -- seconds between checks of the listener's place and the doors
}

-- Zone playlists (phase 5d; the user: a server shuffle, synced): per zone of Kit.Sound.Zones, the
-- Assets its music player plays in turn, the first being the sound Build names the player by. The
-- server (ServerScriptService.DalbitSound) shuffles each zone's list (its Kit.Sound.Rotation list: this one, with a
-- party list mixed in where Kit.Sound.PartyShare has one), plays all of it before any repeats and
-- never one track twice running, times each track by its length on the server clock and publishes
-- the track and its start on the player; each client seeks to that shared moment (MusicSync), late
-- joiners included. Sync: the CollectionService tag on every playlist player; how far (seconds) a
-- client may stray from the shared moment before it seeks; how long (seconds) the server waits for a
-- track to load before skipping it; how long (seconds) before a track's end the server starts loading the next, so
-- the next starts on time (DECISIONS 5d-36).
Kit.Sound.Playlists = {
	Dj = { "MusicDj", "DjSmoothHorizon", "DjAfterhours", "DjSerenityBay" },
	Dining = { "MusicDining", "DiningQuietJazz", "DiningTableForTwo", "DiningNearTheWindow" },
	Hwa = { "MusicLower", "HwaMoonlightRomance", "HwaMoonlightWhisper", "HwaPlaceWithoutTime" },
	Eclipse = { "MusicEclipse", "EclipseDarkTechno", "EclipseDarkHouse", "EclipseTechnoPulse", "EclipseMinimalTechno" },
	Umbra = { "MusicUmbra", "UmbraEmptyJazzBar", "UmbraPianoBarJazz", "UmbraSeatNearStage" },
}
-- Placed zones (brief 42 answers 25, 30, 35, 40): playlist zones whose music player a context constructor builds outside
-- the Building, so they are not Kit.Sound.Zones (Build's Systems.Sound never builds them). Per zone, in the shape of a
-- Zones entry: `sounds`, the player's key (its Kit.Sound.Playlists list's first, which names the player and whose
-- Assets entry it is built at), and `players`, how many playlist players the constructor builds for it (one). The
-- constructor sets the zone's name as the player's PlacedZoneAttribute (the same attribute name as the Building's
-- players' Zone, which DalbitSound's SoundNames owns) and then adds the tag PlacedTag; the server
-- (ServerScriptService.DalbitSound.PlacedZones) finds it by them, each zone on its own, so a place without it never
-- holds up the house zones, and warns once when none has appeared PlacedWait seconds after the music starts (it keeps
-- looking). Hanmadang: the Seoul 2100 stadium (venue hanmadang), its festival list and then ECLIPSE's club set; its
-- party list, the hard set and then ECLIPSE's, mixed in at its PartyShare. Its tracks are the user's picks (brief 42
-- answer 40), each at ECLIPSE's club set's volume.
Kit.Sound.PlacedTag = "DalbitPlacedMusic"
Kit.Sound.PlacedZoneAttribute = "Zone"
Kit.Sound.PlacedWait = 60
local stadiumHard -- the stadium's hard set's keys, for Kit.Sound.Party.Hanmadang below
do
	local volume = Kit.Sound.Assets.MusicEclipse.volume
	-- each track: its Assets key, id, store title (library in brackets) and style line, in list order
	local festival = {
		{ "StadiumBigRoomHouseD", 9040443897, "Big Room House D (APM)", "big room for the stadium's festival list" },
		{
			"StadiumEuphoriaRide",
			86517564657735,
			"Euphoria Ride (EDM / Big Room House) (DistroKid)",
			"big room EDM for the stadium's festival list",
		},
		{
			"StadiumVoltageEuphoria",
			101377042421871,
			"Voltage Euphoria (DistroKid)",
			"euphoric festival EDM for the stadium's festival list",
		},
		{
			"StadiumReactorSurge",
			85754762336568,
			"Reactor Surge (DistroKid)",
			"a surging festival build for the stadium's festival list",
		},
		{
			"StadiumMelodicProgressive",
			115767212629752,
			"Melodic Progressive House (DistroKid)",
			"melodic progressive house for the stadium's festival list",
		},
		{
			"StadiumUndergroundMelodic",
			92552089717511,
			"Underground Melodic Deep Progressive House (DistroKid)",
			"deep progressive house for the stadium's festival list",
		},
		{
			"StadiumDreamySynthHouse",
			93804954284783,
			"Melodic Deep House with Dreamy Synthwave Textures (DistroKid)",
			"dreamy synthwave deep house for the stadium's festival list",
		},
		{
			"StadiumFrostLine",
			132785568312489,
			"Frost Line (DistroKid)",
			"cool melodic house for the stadium's festival list",
		},
		{
			"StadiumGlassHorizon",
			137985285316419,
			"Glass Horizon (DistroKid)",
			"bright melodic house for the stadium's festival list",
		},
		{
			"StadiumEarthriseTrance",
			76359440123699,
			"Uplifting Trance Over Earthrise (DistroKid)",
			"uplifting trance for the stadium's festival list",
		},
		{
			"StadiumCelestialDance",
			73090101592233,
			"Uplifting Trance : Celestial Dance (DistroKid)",
			"uplifting trance for the stadium's festival list",
		},
		{
			"StadiumIgniteTheHorizon",
			109889476784286,
			"Uplifting Trance : Ignite the Horizon (DistroKid)",
			"uplifting trance for the stadium's festival list",
		},
		{
			"StadiumRisingBeyondTheStars",
			90927947072890,
			"Uplifting Trance : Rising Beyond the Stars (DistroKid)",
			"uplifting trance for the stadium's festival list",
		},
	}
	local hard = {
		{
			"StadiumHardstyle",
			131532099124744,
			"DJ Music edm-hardstyle (DistroKid)",
			"hardstyle for the stadium's hard set",
		},
		{
			"StadiumLegendaryHardstyle",
			124123236103398,
			"Legendary (Hardstyle) (DistroKid)",
			"anthem hardstyle for the stadium's hard set",
		},
		{
			"StadiumEtherealHardstyle",
			112213134510310,
			"Turn It On (Ethereal Hardstyle) (DistroKid)",
			"ethereal hardstyle for the stadium's hard set",
		},
		{
			"StadiumPlainHardstyle",
			128186476216166,
			"Hardstyle (DistroKid)",
			"straight hardstyle for the stadium's hard set",
		},
		{ "StadiumRave", 1846368080, "Stadium Rave (A) (APM)", "a stadium rave for the stadium's hard set" },
		{
			"StadiumUndergroundRave",
			137205555016181,
			"Underground Rave (DistroKid)",
			"an underground rave for the stadium's hard set",
		},
		{
			"StadiumOverdriveRave",
			130914696507013,
			"Overdrive (Acid Techno Rave) (DistroKid)",
			"acid techno rave for the stadium's hard set",
		},
		{ "StadiumTechnoRave", 125418384596720, "Techno Rave (DistroKid)", "techno rave for the stadium's hard set" },
		{
			"StadiumPeakTimeTechno",
			112611630145553,
			"Peak Time Techno (DistroKid)",
			"peak-time techno for the stadium's hard set",
		},
		{
			"StadiumTribalTechno",
			131897447813172,
			"Peak-Time Tribal Techno (DistroKid)",
			"tribal peak-time techno for the stadium's hard set",
		},
	}
	-- the keys of `tracks` in order, each added to Kit.Sound.Assets, then `tail`'s
	local function keys(tracks, tail)
		local out = {}
		for _, t in tracks do
			assert(Kit.Sound.Assets[t[1]] == nil, "Kit.Sound: the stadium's " .. t[1] .. " is an asset already")
			Kit.Sound.Assets[t[1]] = { id = t[2], name = t[3], why = t[4], volume = volume }
			table.insert(out, t[1])
		end
		table.move(tail, 1, #tail, #out + 1, out)
		return out
	end
	Kit.Sound.Playlists.Hanmadang = keys(festival, Kit.Sound.Playlists.Eclipse)
	stadiumHard = keys(hard, {})
	Kit.Sound.Placed = {
		-- the stadium's roll-off for its 18 emitters round the ring (the drum about 250 studs in radius, the floor to
		-- about 223): linear like the Hall's Dj zone, the other room-filling music; near and far are set so the
		-- floor's centre, about 230 from every emitter, hears each at about 0.4 and so the whole ring together, while
		-- outside the drum only the nearest few still reach, fading out across the plaza (gone about 340 past the ring)
		Hanmadang = {
			sounds = { Kit.Sound.Playlists.Hanmadang[1] },
			players = 1,
			mode = LINEAR,
			near = 60,
			far = 340,
		},
	}
end
for zone, placed in Kit.Sound.Placed do
	local list = Kit.Sound.Playlists[zone]
	assert(
		list and placed.sounds[1] == list[1],
		"Kit.Sound.Placed." .. zone .. ": its sound isn't its playlist's first"
	)
	assert(Kit.Sound.Zones[zone] == nil, "Kit.Sound.Placed." .. zone .. ": a Building zone too")
	assert(Kit.Sound.Assets[placed.sounds[1]], "Kit.Sound.Placed." .. zone .. ": no asset " .. placed.sounds[1])
end
-- A placed zone's level (brief 61 item 182), read at run time by DalbitSound's PlacedLevel (no constructor reads it):
-- its emitters' summed roll-off is heard overDb above the hall zone `over` heard at overAt from its emitter at
-- overFrom (both plan points, on one floor), and every peak there stays at or below ceilingDb (dBFS). reach is the
-- summed roll-off at the floor's centre at ear height, which only the stadium's plan knows (Kit can't read it):
-- PlacedLevel.reach over SeoulPlan.Production.SoundPoints, Spots.Floor.Centre raised Kit.Detail.SOUND_Z, and this
-- zone's Placed roll-off, rounded to 0.01 (the PA hangs about 115 off and the pylons about 196 sum to about 12, the
-- floor's most). studio/sound/tests/placedlevel.luau recomputes it from the plan and fails when they part.
Kit.Sound.PlacedLevel = {
	Hanmadang = {
		reach = 12.16,
		over = "Dj",
		overFrom = Plan.DJ_SPOT,
		overAt = Plan.DJ_FRONT,
		overDb = 8, -- the user's "Clearly louder (+8 dB)"
		ceilingDb = -1,
	},
}
Kit.Sound.Sync = {
	tag = "DalbitMusic",
	-- a crossfade's tail (MusicFade) carries this local tag instead: the Mixer files it as music, and MusicSync and
	-- MusicState, which follow `tag`, leave it alone
	tailTag = "DalbitMusicTail",
	tolerance = 0.5, -- a seek is heard as a skip, so only past half a second
	loadTimeout = 10,
	-- a track that didn't load sits out of the draw this long (seconds), doubling per failure in a row up to retryMax
	retryBase = 60,
	retryMax = 900,
}
-- room for one track to fail to load and the next drawn to load in its place, both before the end
Kit.Sound.Sync.lead = 2 * Kit.Sound.Sync.loadTimeout
-- a staff skip or pick starts the new track one reach after it has loaded (brief 18 item 53), so the deck DJ's PLAY
-- press, started that long before, lands on its first frame: an arm's reach to the button (the contract's 0.5 to 0.8)
Kit.Sound.Sync.PressLead = 0.6

-- The staff's music controls (phase 5q, brief 18 §1 item 3; §5 item 5, the director's call: the hall, HWA and ECLIPSE,
-- not the dining rooms or UMBRA; brief 42: the stadium, a placed zone): the Kit.Sound.Playlists zones the staff may skip,
-- pause and resume and pick a track on, in the panel's order, each with its label in the STAFF panel and in /music ("/music hall skip"); and the verbs, by
-- the Playlists function each calls, as a request names them (README section 14)
Kit.Sound.Staff = {
	zones = { "Dj", "Hwa", "Eclipse", "Hanmadang" },
	labels = { Dj = "Hall", Hwa = "HWA", Eclipse = "ECLIPSE", Hanmadang = "HANMADANG" },
	verbs = { skip = "Skip", pause = "Pause", resume = "Resume", pick = "Pick" },
	-- a Studio and staff test hook (the music Script's watch, server only): a number set on ReplicatedStorage.SoundSync
	-- as this prefix and the zone ("Seek_Eclipse") seeks that zone's track there (Playlists.seek), then is cleared
	SeekAttribute = "Seek_",
	-- the same hook for picking: a string track key set on ReplicatedStorage.SoundSync as this prefix and the zone
	-- ("Pick_Eclipse") plays that track in the zone (Playlists.pick), then is cleared
	PickAttribute = "Pick_",
	-- the same hook for the crossfade: a number of seconds set on ReplicatedStorage.SoundSync as this prefix and the zone
	-- ("Fade_Dj") sets the zone's CROSSFADE to it (Playlists.fade), a number of zero or less takes it off; then cleared
	FadeAttribute = "Fade_",
}
-- The event mode's party playlists (brief 18 §5 items 1 and 9): per zone, the tracks it plays while the event is on,
-- in place of its normal-night list (Kit.Sound.Rotation); the user's picks from the audition
-- (docs/ops/audio-audition.md). ECLIPSE: the hard techno set. The hall: two melodic techno tracks
Kit.Sound.Party = {
	Eclipse = {
		"EclipseIndustrialHeartbeat",
		"EclipseGravityPulse",
		"EclipseDarkMatter",
		"EclipseAcidWasteland",
		"EclipseHardstyle",
	},
	Dj = { "DjPartyMesmerize", "DjPartyMoon" },
}
-- the stadium (brief 42 answer 40): its hard set, then ECLIPSE's; the list its own event mode plays (the sky server's,
-- apart from the house's event)
Kit.Sound.Party.Hanmadang = table.clone(stadiumHard)
table.move(Kit.Sound.Party.Eclipse, 1, #Kit.Sound.Party.Eclipse, #stadiumHard + 1, Kit.Sound.Party.Hanmadang)
for zone, list in Kit.Sound.Party do
	assert(Kit.Sound.Playlists[zone], "Kit.Sound.Party." .. zone .. ": not a playlist zone")
	for _, key in list do
		assert(Kit.Sound.Assets[key], "Kit.Sound.Party." .. zone .. ": no asset " .. key)
	end
end
-- The party list mixed into a zone's normal nights (brief 18 §5 item 9): per zone, the share of plays its
-- Kit.Sound.Party list takes while the event is off, never one of its tracks right after another (DalbitSound.Shuffle).
-- The share is of plays, not of time: it is what the server's draw sets directly, and it holds whatever the tracks'
-- lengths. At most half, since no two run back to back. ECLIPSE: about 70% the club set, 30% the hard set; the
-- stadium: 60% its festival list and ECLIPSE's club set, 40% the hard sets (brief 42 answer 49)
Kit.Sound.PartyShare = {
	Eclipse = 0.3,
	Hanmadang = 0.4,
}
for zone, share in Kit.Sound.PartyShare do
	assert(Kit.Sound.Party[zone], "Kit.Sound.PartyShare." .. zone .. ": no party list")
	assert(share > 0 and share <= 1 / 2, "Kit.Sound.PartyShare." .. zone .. ": not above 0 and at most half")
end
-- Each zone's normal-night list, the one its music starts on and the event mode puts back: its Kit.Sound.Playlists
-- list, followed by its party list where it has a Kit.Sound.PartyShare
Kit.Sound.Rotation = {}
for zone, list in Kit.Sound.Playlists do
	local rotation = table.clone(list)
	if Kit.Sound.PartyShare[zone] then
		for _, key in Kit.Sound.Party[zone] do
			assert(
				not table.find(list, key),
				"Kit.Sound.Party." .. zone .. ": " .. key .. " is on its own playlist too"
			)
			table.insert(rotation, key)
		end
	end
	Kit.Sound.Rotation[zone] = rotation
end
for _, zone in Kit.Sound.Staff.zones do
	assert(
		Kit.Sound.Playlists[zone] and Kit.Sound.Staff.labels[zone],
		"Kit.Sound.Staff: no playlist or label for " .. zone
	)
end
-- The titles players see in place of a track's library title, by Kit.Sound.Assets key (brief 54 item 14): the venue's
-- name where the library's title names it otherwise. The asset's name, its library credit, is unchanged
Kit.Sound.DisplayTitles = table.freeze({
	StadiumRave = "Hanmadang Rave",
})
for key in Kit.Sound.DisplayTitles do
	assert(Kit.Sound.Assets[key], "Kit.Sound.DisplayTitles: no asset " .. key)
end
-- a track's short title, its Kit.Sound.DisplayTitles entry, else its Kit.Sound.Assets name up to the credit in brackets
-- (the library's English title): its pick chip in the STAFF panel
function Kit.trackTitle(key)
	local shown = Kit.Sound.DisplayTitles[key]
	if shown ~= nil then
		return shown
	end
	local name = Kit.Sound.Assets[key].name
	return string.match(name, "^(.-)%s*%(") or name
end

-- ECLIPSE with its vestibule as a world box (min, max): inside the faces of its west wall (INT_X) and
-- the partition, from the dance pit's floor to the lower ceiling. ECLIPSE's room for MusicRooms (its plan
-- footprint), and ClubLife's ClubMin..ClubMax for the club's client scripts.
function Kit.clubBox()
	local a = Kit.world(Plan.INT_X + Plan.INT_WALL, Plan.PARTITION_Y + Plan.PARTITION_T, Plan.Z_LOWER - Plan.PIT_DEPTH)
	local b = Kit.world(Plan.PLATE, Plan.PLATE, Plan.Z_LOWER_CEIL)
	return a:Min(b), a:Max(b)
end

-- UMBRA as a world box (min, max): east of the faces of its west wall (INT_X, the HWA bar lounge's bookcase door in
-- it) to the plate's east edge, from the plate's south edge (plan y 0) to the partition's north face (its doorway from
-- ECLIPSE included), from the lower floor to the lower ceiling. UMBRA's room for MusicRooms (its plan footprint) and
-- the profile's UMBRA area (ReplicatedStorage.DalbitProfile.ProfileAreas).
function Kit.umbraBox()
	local a = Kit.world(Plan.INT_X + Plan.INT_WALL, 0, Plan.Z_LOWER)
	local b = Kit.world(Plan.PLATE, Plan.PARTITION_Y + Plan.PARTITION_T, Plan.Z_LOWER_CEIL)
	return a:Min(b), a:Max(b)
end

-- ECLIPSE with its vestibule (Kit.clubBox's room) and UMBRA (Kit.umbraBox's) as plate boxes: each its min and max
-- corner { X = plan x, Y = plan y, Z = plan z } in the plate's own terms (X east, Y north, Z up), plain numbers. A
-- runtime reader tests a world point against one by taking the point into the plate first (BuildingFrame.toPlate with
-- Kit.Building), so the box turns and moves with the Building.
function Kit.clubPlate()
	local lo =
		{ X = Plan.INT_X + Plan.INT_WALL, Y = Plan.PARTITION_Y + Plan.PARTITION_T, Z = Plan.Z_LOWER - Plan.PIT_DEPTH }
	local hi = { X = Plan.PLATE, Y = Plan.PLATE, Z = Plan.Z_LOWER_CEIL }
	return lo, hi
end
function Kit.umbraPlate()
	local lo = { X = Plan.INT_X + Plan.INT_WALL, Y = 0, Z = Plan.Z_LOWER }
	local hi = { X = Plan.PLATE, Y = Plan.PARTITION_Y + Plan.PARTITION_T, Z = Plan.Z_LOWER_CEIL }
	return lo, hi
end

-- The plan rectangle x0..x1, y0..y1 as a world Rect over X (its X) and Z (its Y): a room MusicRooms places the
-- listener in by its footprint (Kit.Sound.Rooms).
function Kit.worldRect(x0, y0, x1, y1)
	local a, b = Kit.world(x0, y0, 0), Kit.world(x1, y1, 0)
	return Rect.new(math.min(a.X, b.X), math.min(a.Z, b.Z), math.max(a.X, b.X), math.max(a.Z, b.Z))
end

-- The day (phase 5d; docs/detail-notes/5d/time-of-day.md, DECISIONS 5d-26 to 5d-29): a full 24 h of ClockTime
-- looping in 20 real minutes, continuously. The server (ServerScriptService.DalbitSky) keeps one clock and publishes
-- these tables on ReplicatedStorage.SkySync, each table a Configuration of the same name and each value an attribute
-- of the same name, except: Staff stays on the server; Wind reaches the clients only in the carriers' frames the
-- server derives from it; Jumps reaches them as Panel.Keys; CityGlow as City.Glow; Moonrise as the Moonrise and
-- Moonset brackets in ClockTime. Every client (SkyCycle) moves Lighting and its children locally from them, so
-- nothing replicates and the saved place stays at Golden.
-- The cycle runs the Segments in order and loops, each key's values interpolated into the next's (numbers
-- linearly, colours by Color3:Lerp, ClockTime forward through midnight).
-- Keys: per keyframe, its ClockTime and every value that moves, grouped by the instance that carries it (the
-- Lighting service itself, or Lighting's child of that class) under its property names; every key has the same
-- groups and properties. Golden is today's frozen look (README section 9) exactly. Held at every hour, so not here:
-- Ambient (the interiors' and the lower floor's tuning, LS2 and LS14; inside an interior zone SkyCycle scales it
-- with OutdoorAmbient, Interiors below), Bloom, ColorCorrection's Contrast, Saturation and Tint, ShadowSoftness, EnvironmentSpecularScale (an interior entry's Scale may scale it, Interiors below), the moon's angular size, LightingStyle and
-- GeographicLatitude.
-- The light itself (the Lighting test at latitude 37.5, DECISIONS 5d-21 to 5d-24): the sun sets at ClockTime 18.00,
-- bearing 256 degrees, and its direct light is gone by 17.95; there is no directional light from about 18.0 to
-- 19.2; the moon's comes on at once near 19.21 (Moonrise, below). So Brightness sets the sun's strength up to
-- Sunset and the moon's from the moonrise; between, it lights nothing directly and only carries the ramp from one
-- to the other. The dawn is the dusk mirrored about noon (Sun, below): every dawn ClockTime and value is an
-- estimate, to confirm in the test window.
Kit.Atmosphere = {}

-- The sun's day: `set` measured (the Lighting test: 18.000), `rise` the same distance before noon, as the sun's
-- path is symmetric at this latitude (to confirm in the test window). mirror(t) = rise + set - t is the dawn hour
-- matching the dusk hour t; day is Lighting.ClockTime's loop, the engine's 24 hours.
Kit.Atmosphere.Sun = { rise = 6.0, set = 18.0, day = 24 }
local function mirror(t)
	return Kit.Atmosphere.Sun.rise + Kit.Atmosphere.Sun.set - t
end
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
		Atmosphere = {
			Density = 0.35,
			Offset = 0.2,
			Color = rgb(200, 210, 222),
			Decay = rgb(232, 200, 168),
			Glare = 0.6,
			Haze = 1.0,
		}, -- clear air, a light warm tint near the sun only (the user: no smog)
		SunRaysEffect = { Intensity = 0.05 },
		Sky = { StarCount = 0, SunAngularSize = 21 }, -- the frozen sun disc (README section 9, lighting-sound-notes)
	},
	-- the sun about 0.7 degrees up in the corridor gap, seen from the west glass, its glare and rays showing; it
	-- sets at 18.00 (DECISIONS 5d-21)
	Sunset = {
		ClockTime = 17.95,
		Lighting = {
			Brightness = 2.0, -- the sun's direct light is gone by here: this only shapes
			-- the fade from Golden's
			OutdoorAmbient = rgb(112, 94, 90), -- the sky's fill dims toward dusk
			ExposureCompensation = -0.25, -- the main floor's eye starts to open
			ColorShift_Top = rgb(255, 176, 120), -- the light deepens toward orange
			ColorShift_Bottom = rgb(20, 12, 8), -- the city's warm glow from below begins
			EnvironmentDiffuseScale = 0.95, -- the sky's own light starts to fade
		},
		Atmosphere = {
			Density = 0.36, -- the haze thickens a little as the air cools
			Offset = 0.2, -- the horizon line holds
			Color = rgb(204, 208, 218), -- clear pale blue-grey air (the user: no smog)
			Decay = rgb(236, 184, 144), -- a light warm tint round the setting sun
			Glare = 0.9, -- widens that glow; Decay only shows with Glare above 0
			Haze = 1.0, -- thin near haze; Density keeps the far towers' fade
		},
		SunRaysEffect = { Intensity = 0.10 }, -- the rays reach through the gap
		Sky = { StarCount = 0 }, -- still too light for stars; its SunAngularSize is Golden's (below)
	},
	-- the sun is down and the sky dominates; no directional light (none until the moonrise)
	Blue = {
		ClockTime = 18.45,
		Lighting = {
			Brightness = 0.8, -- lights nothing directly: the ramp toward the moon's
			OutdoorAmbient = rgb(70, 80, 108), -- the sky's fill turns blue and darker
			ExposureCompensation = -0.1, -- eyes adapt; the hood pools read stronger on the main floor
			ColorShift_Top = rgb(150, 170, 215), -- cool light from the blue sky
			ColorShift_Bottom = rgb(36, 24, 14), -- the city glow grows as its lights come on
			EnvironmentDiffuseScale = 0.85, -- the sky's light fades on
		},
		Atmosphere = {
			Density = 0.38, -- the evening haze thickens on
			Offset = 0.15, -- the haze line drops as the horizon darkens
			Color = rgb(112, 124, 164), -- the haze turns blue
			Decay = rgb(190, 110, 80), -- a warm residue on the west horizon
			Glare = 0.3, -- still lets that residue show
			Haze = 0.8, -- clear, so the coming city lights carry further
		},
		SunRaysEffect = { Intensity = 0 }, -- no sun
		-- the stars ramp in after Blue (the user); the sun's disc, drawn below the horizon, has shrunk to nothing
		-- since Sunset, so it shows as no pale disc in the west glass (DECISIONS 5d-23)
		Sky = { StarCount = 0, SunAngularSize = 0 },
	},
	-- the moon at about 14 degrees over a dark navy sky
	Night = {
		ClockTime = 19.25,
		Lighting = {
			Brightness = 0.5, -- the moonlight's strength (the user), from the moonrise
			OutdoorAmbient = rgb(34, 40, 58), -- the dark navy sky
			ExposureCompensation = 0, -- the main floor's adapted eye
			ColorShift_Top = rgb(170, 184, 220), -- cool moonlight
			ColorShift_Bottom = rgb(48, 32, 20), -- the sodium-amber city glow from below
			EnvironmentDiffuseScale = 0.7, -- keeps the skybox's night colour from greying the exterior
		},
		Atmosphere = {
			Density = 0.40, -- keeps the ring's fade order
			Offset = 0.1, -- the night horizon sits low
			Color = rgb(56, 62, 88), -- the haze at night
			Decay = rgb(110, 76, 58), -- the city's warmth in the haze
			Glare = 0, -- nothing left to glare
			Haze = 0.7, -- clear night air: lit floors read out to the ghost tier
		},
		SunRaysEffect = { Intensity = 0 }, -- no sun
		Sky = { StarCount = 2000, SunAngularSize = 0 }, -- a field of stars above the haze (DECISIONS 5d-24)
	},
}
-- the disc keeps its frozen size until Sunset, then shrinks to nothing by Blue (the sun below the horizon)
Kit.Atmosphere.Keys.Sunset.Sky.SunAngularSize = Kit.Atmosphere.Keys.Golden.Sky.SunAngularSize

-- The dawn keys, each its dusk key mirrored about noon (Sun), all to confirm in the test window.
do
	local K = Kit.Atmosphere.Keys
	-- the night's end: Night's look held through midnight, at Night's mirror hour, just before the moonset
	K.NightEnd = table.clone(K.Night)
	K.NightEnd.ClockTime = mirror(K.Night.ClockTime)
	-- before dawn: Blue's mirror, a little cooler, with a pink residue on the east horizon; no directional light
	-- (the mirror of 18.0 to 19.2)
	K.Dawn = {
		ClockTime = mirror(K.Blue.ClockTime),
		Lighting = {
			Brightness = 0.8, -- lights nothing directly: the ramp from the moon's to the sun's
			OutdoorAmbient = rgb(66, 78, 110), -- Blue's fill, a shade cooler: the night's chill
			ExposureCompensation = -0.1, -- as Blue: the eye still adapted
			ColorShift_Top = rgb(150, 170, 215), -- Blue's cool light from the sky
			ColorShift_Bottom = rgb(28, 22, 18), -- the city's glow from below, fading as it goes dark
			EnvironmentDiffuseScale = 0.85, -- as Blue
		},
		Atmosphere = {
			Density = 0.38, -- as Blue
			Offset = 0.15, -- as Blue
			Color = rgb(116, 126, 168), -- Blue's haze, a little cooler
			Decay = rgb(200, 130, 140), -- a pink residue on the east horizon, where the sun will rise
			Glare = 0.3, -- lets that residue show, as Blue's
			Haze = 0.8, -- as Blue
		},
		SunRaysEffect = { Intensity = 0 }, -- no sun
		Sky = { StarCount = 0, SunAngularSize = 0 }, -- the stars gone; the sun's disc still hidden below the horizon
	}
	-- the sun about 0.7 degrees up in the east: Sunset mirrored, cooler, pink and gold at the eastern horizon; the
	-- sun's direct light back by here (the mirror of its going by 17.95). Each colour keeps about Sunset's
	-- saturation with its hue turned cooler (pink for orange, gold for red): through this Density and Haze a pastel
	-- haze reads as flat grey (docs/detail-notes/5d/playtest-3.md, the sunrise capture), while Sunset's saturated
	-- colours read warm.
	K.Sunrise = {
		ClockTime = mirror(K.Sunset.ClockTime),
		Lighting = {
			Brightness = 2.0, -- Sunset's: the low sun's light returning
			OutdoorAmbient = rgb(112, 90, 100), -- a rose sky fill: Sunset's strength and saturation, pink for
			-- its warm grey
			ExposureCompensation = -0.25, -- as Sunset
			ColorShift_Top = rgb(255, 204, 128), -- the low sun's gold: about Sunset's saturation, yellower than
			-- its orange
			ColorShift_Bottom = rgb(12, 10, 10), -- the last of the city's glow
			EnvironmentDiffuseScale = 0.95, -- as Sunset
		},
		Atmosphere = {
			Density = 0.36, -- as Sunset
			Offset = 0.2, -- as Sunset
			Color = rgb(210, 206, 220), -- clear air with a faint rose cast (the user: no smog)
			Decay = rgb(240, 212, 172), -- a light gold tint round the rising sun
			Glare = 0.9, -- as Sunset: widens that glow
			Haze = 1.0, -- as Sunset
		},
		SunRaysEffect = { Intensity = 0.10 }, -- as Sunset: rays at the horizon
		Sky = { StarCount = 0, SunAngularSize = K.Golden.Sky.SunAngularSize }, -- the disc back at its frozen size
	}
	-- a clear high noon (DECISIONS 5d-27), halfway between sunrise and sunset
	K.Noon = {
		ClockTime = (Kit.Atmosphere.Sun.rise + Kit.Atmosphere.Sun.set) / 2,
		Lighting = {
			Brightness = 3, -- the high sun at full strength (the user)
			OutdoorAmbient = rgb(150, 148, 145), -- a bright, near-neutral sky fill (the user)
			ExposureCompensation = -0.5, -- the main floor's eye closed down for the bright day (the user)
			ColorShift_Top = rgb(255, 250, 240), -- neutral daylight, a touch warm (the user)
			ColorShift_Bottom = K.Golden.Lighting.ColorShift_Bottom, -- no city glow from below by day: Golden's
			EnvironmentDiffuseScale = K.Golden.Lighting.EnvironmentDiffuseScale, -- the sky's full light: Golden's
		},
		Atmosphere = {
			Density = 0.30, -- a thinner haze (the user)
			Offset = K.Golden.Atmosphere.Offset, -- the horizon line holds: Golden's
			Color = rgb(200, 212, 226), -- clear pale blue-grey air (the user: no smog)
			Decay = rgb(210, 218, 228), -- pale too, so nothing colours the haze round the sun
			Glare = 0, -- no glow round the high sun (the user)
			Haze = 0.5, -- clear midday air (the user)
		},
		SunRaysEffect = { Intensity = 0 }, -- off at noon (the user)
		Sky = { StarCount = 0, SunAngularSize = K.Golden.Sky.SunAngularSize }, -- the frozen disc
	}
end

-- The day, in order from Golden (the saved look, where the server starts it) round to Golden again: each segment
-- takes its `from` key's look into its `to` key's over `seconds`. The real time (DECISIONS 5d-29): sunset 2.5
-- minutes (Golden to Blue, lingering on golden hour), night 7 (Blue to Dawn), sunrise 1.5 (Dawn to Sunrise), day 9
-- (Sunrise to Golden). The moonrise and the moonset each fall inside one segment (the server asserts it).
local MINUTE = 60 -- seconds
Kit.Atmosphere.Segments = {
	{ from = "Golden", to = "Sunset", seconds = 1.5 * MINUTE }, -- golden hour lingers: the frozen look, the corridor
	{ from = "Sunset", to = "Blue", seconds = 1 * MINUTE }, -- the sun sets into the gap; the sky goes blue
	{ from = "Blue", to = "Night", seconds = 2.5 * MINUTE }, -- blue hour into night, the city lights coming on
	-- and the moonrise
	{ from = "Night", to = "NightEnd", seconds = 2 * MINUTE }, -- the night through midnight
	{ from = "NightEnd", to = "Dawn", seconds = 2.5 * MINUTE }, -- the moonset; the stars fade
	{ from = "Dawn", to = "Sunrise", seconds = 1.5 * MINUTE }, -- sunrise; the city goes dark floor by floor
	{ from = "Sunrise", to = "Noon", seconds = 4 * MINUTE }, -- the morning
	{ from = "Noon", to = "Golden", seconds = 5 * MINUTE }, -- the afternoon, into golden hour
}

-- The keys a staff cue may jump to (go there and hold that time), in the day's order: the sky panel's chips and
-- /sky's words.
Kit.Atmosphere.Jumps = { "Sunrise", "Noon", "Golden", "Sunset", "Blue", "Night" }

-- The night, by its keys: from the `from` key's start (dusk: Blue, when the street lamps light; Kit.Atmosphere.DayNight)
-- to the `to` key's (dawn: Dawn, its mirror about noon), within one cycle (the server asserts it). The showers fall in it (Rain.night) and an event night's own event runs through it (EventNights).
Kit.Atmosphere.Night = { from = "Blue", to = "Dawn" }

-- The moonrise (DECISIONS 5d-22). The Lighting test measured the moon's directional light switching on at once,
-- at full strength with hard shadows, somewhere between ClockTime 19.20 and 19.23 (call it 19.21). So SkyCycle
-- takes Lighting.Brightness (the light's only strength) to 0 across that whole bracket, whichever moment it switches
-- at, and fades it down to there and back up from there over fadeS seconds of the cycle's own pace (the server turns
-- them into ClockTime by the segment the bracket falls in, and asserts the fades stay inside it, so no key's
-- ClockTime is in one). The moonset is its mirror (Sun): the moon's light leaving between 4.77 and 4.80, held at 0
-- the same way (to confirm in the test window). Being by ClockTime, both hold under every cue and ease.
Kit.Atmosphere.Moonrise = {
	early = 19.20, -- ClockTime: the moon's light measured still off
	late = 19.23, -- ClockTime: measured on
	fadeS = 3, -- seconds of the cycle the light takes down to the bracket and back up from it: at the Blue to
	-- Night pace, the fade-up ends before Night's ClockTime
}

-- The lit windows' warm night glow (DECISIONS 5d-24): CityLights blends each lit panel's colour from its own
-- (Kit.Palette.Glow) toward Context.Finish.NightGlow's from the `from` key's ClockTime to the `to` key's, and back
-- over the mirror hours before sunrise, on each client only. The server publishes it in SkySync's City (as Glow,
-- with the two ClockTimes and the colour).
Kit.Atmosphere.CityGlow = {
	from = "Blue",
	to = "Night",
	steps = 64, -- the blend moves in this many steps, so the panels are recoloured a step at a time, not every update
}

-- SkySync's own attributes, same names and values. LowerExposure: the lower floor keeps Golden's exposure at every
-- hour (its rooms have no daylight to lose; LS14); the main floor and outside take each key's.
Kit.Atmosphere.Client = {
	UpdateInterval = 0.1, -- seconds between updates while nothing eases: the sun moves under 0.04 degrees in one by
	-- day (the moon about 0.12 at midnight's pace)
	Ease = 20, -- seconds a staff cue takes to ease from the old look to the new
	LowerExposure = Kit.Atmosphere.Keys.Golden.Lighting.ExposureCompensation,
	ContextRoot = "DalbitContext", -- Workspace's context folder (README section 20)
	SeoulRoot = "DalbitSeoul", -- Workspace's Seoul district root (brief 42): CityLights lights its towers
	SeoulTowers = "Towers", -- the Seoul root's towers model, one Model per tower, lit like the context's
}

-- The staff cue besides the Jumps: Cycle runs the automatic day on the shared clock (the default); from a staff jump
-- it carries on from the time shown (the server re-bases CycleStart), and from a staff event's hold it rejoins the
-- clock.
Kit.Atmosphere.Cues = { cycle = "Cycle" }

-- The attributes the server writes on SkySync besides the tables above, and what each holds. SkyCycle reads them
-- by these names (it can't require Kit, so it names them too, as ClubShake names Kit.ClubLife.Client's).
Kit.Atmosphere.Attributes = {
	CycleStart = "the server time (GetServerTimeNow) at which the cycle was at Golden; re-based when Cycle resumes a jump",
	Cue = "the staff cue in force, a jump's key or Cycle; the server turns it into the clock attributes below",
	HoldAt = "seconds into the cycle of the key a jump holds; unset while it cycles",
	CueAt = "the server time of the last cue; clients ease Ease seconds from it",
	CueFrom = "seconds into the cycle shown just before that cue: where a client joining mid-ease starts",
	LowerTop = "world height of Plan.Z_LOWER_CEIL: a camera below it is on the lower floor",
	MainEye = "world height of a standing head on the main floor, Plan.Z_MAIN + Plan.AVATAR_H",
	RainStart = "the server time the shower in force starts fading in; unset when none is planned",
	RainEnd = "the server time it starts fading out (dry outS later); unset while a staff shower has no end",
	RainCue = "the staff rain cue in force (Rain.Cues): the server turns it into RainStart and RainEnd",
	BannerText = "the staff's last announcement, filtered for broadcast (TextService); every client's Banner shows it",
	BannerAt = "the server time BannerText was sent: a client shows it while less than Banner.Hold has passed",
	Event = "true while the staff's event mode is on (Kit.Atmosphere.Event), for the panel's EVENT button",
}

-- The wind the cloud deck drifts on and the rain leans on: the compass bearing it blows toward, degrees clockwise
-- from plan north (plan +y), as context_plan.py measures bearings. Seoul's prevailing westerlies.
Kit.Atmosphere.Wind = { toward = 100 }

-- The wind's level unit direction in the world, the way it blows: Kit.Atmosphere.Wind.toward through Kit.world. Read
-- the bearing through it (the sky mask's wet glass, the cloud carriers, the clients' rain), never converted again
function Kit.windToward()
	local toward = math.rad(Kit.Atmosphere.Wind.toward)
	return (Kit.world(math.sin(toward), math.cos(toward), 0) - Kit.world(0, 0, 0)).Unit
end

-- Night showers (DECISIONS 5d-15, 5d-29; time-of-day.md section 6). The server plans each cycle's shower (shared by
-- everyone) and publishes it as RainStart and RainEnd; ReplicatedStorage.DalbitSky.RainLevel turns them into the
-- level, 0..1 (linear: up over inS from RainStart, down over outS from RainEnd), which the clients' rain, SkyCycle's
-- rain look and the rain sounds all read. Published on SkySync as the Rain Configuration; where it falls is each
-- client's own: ReplicatedStorage.DalbitSky.StreetRain, the one rain, over the sky mask. The drops' texture is
-- Kit.Detail.HAZE_TEXTURE, set by the server.
Kit.Atmosphere.Rain = {
	chance = 0.35, -- a shower in about one night in three (the user)
	length = { min = 4 * MINUTE, max = 6 * MINUTE }, -- seconds from RainStart to RainEnd: about five of the night's
	-- seven minutes
	night = Kit.Atmosphere.Night, -- the night: a shower fades in from `from` at the earliest and
	-- is dry by `to` (the server asserts the longest fits)
	inS = 45, -- seconds to fade in
	outS = 45, -- seconds to fade out
	tick = 1, -- seconds between the server's checks of the schedule
	-- staff cues: Auto plans by chance, On rains from now until another cue, Off stops it (and this cycle's plan)
	Cues = { auto = "Auto", on = "On", off = "Off" },
	-- the look while it rains, taken by the level times the floor's weight (the main floor and outside): Shift
	-- added, Scale multiplied at full rain
	Shift = { Atmosphere = { Density = 0.06, Haze = 1.5 } }, -- wetter, greyer air
	Scale = { Lighting = { Brightness = 0.6 }, Atmosphere = { Glare = 0 } }, -- dimmer under the shower, no glare
	-- a client-made Terrain.Clouds overhead (unless the place has its own): Cover by the level
	Overcast = { Cover = 0.85, Density = 0.7 },
	range = Kit.Motion.Range, -- studs: glass drops show within this of the camera, the motion
	-- script's reach
	-- drops on the outside of the facade glass (the main floor's, and UMBRA's and ECLIPSE's tinted runs): each
	-- sits, then slides and stretches into a streak
	Drop = {
		size = { min = 0.15, max = 0.35 }, -- a soft round drop
		life = { min = 3, max = 6 }, -- seconds
		fall = 3, -- studs/s^2 down the glass
		Drag = 1.5, -- seconds to lose half its speed, so a drop slides slowly
		squash = -0.6, -- stretched this much down the glass by the end of its life:
		-- negative, as Streak.squash
		Transparency = 0.35,
		LightInfluence = 1,
		Color = Kit.Palette.Glass[2], -- the glass's own colour
		rate = 0.01, -- drops a second per square stud of glass at full rain
		off = 0.1, -- studs outside the glass face
		depth = 0.1, -- the carrier's thickness
		reach = 100, -- studs out from a windward pane's top where open sky still wets
		-- it (WetGlass, brief 66 answer 21.31): past the deepest overhang
		-- over glass, GUST's 70 to 90 over J's facade, and within one mask
		-- tile (WeatherConfig.Mask's Cell * Tile) less the read's 1 stud
		-- out, so the build's glass region holds every cell it reads
	},
	-- rain falling past the facade, from strips round the plate's edge at the deck top (never over the plate:
	-- particles pass through parts)
	Streak = {
		Texture = "rbxasset://textures/particles/SquareParticle.png", -- the engine's plain square
		size = { min = 0.4, max = 0.6 },
		speed = { min = 70, max = 90 }, -- studs/s
		life = 2.5, -- seconds: about 200 studs of fall, past both floors
		squash = -3, -- a long thin streak along its fall, the engine's longest
		-- (Squash runs -3 to 3); negative because under
		-- VelocityParallel a positive Squash stretches a particle
		-- across its travel (horizontal dashes in Play), a negative
		-- one along it
		Transparency = 0.75,
		LightInfluence = 0.5, -- half lit, so the streaks still catch the city's glow at night
		Color = rgb(200, 206, 212), -- pale grey rain
		lean = 10, -- degrees from the vertical toward the wind
	},
	-- rain blowing into the portal's open ends, in the Streak's look: from a strip just outside each end under the
	-- soffit, slanting in so it lands reach - depth to reach studs inside the end, over the terrace ends and loungers
	Portal = {
		reach = 10, -- studs in at the floor from the strip's inner edge
		depth = 4, -- studs: the strip's width outside the end
		speed = 80, -- studs/s down; the life is the fall from the soffit to the floor
		rate = 0.05, -- streaks a second per square stud of strip at full rain
	},
}

-- Who may cue the sky and the rain (brief 13 section 5 item 6): the place's owner (the creating user, or the
-- creating group's owner) and every member of the staff community, through the sky panel (SkyPanel) or by chat
-- command through TextChatService. Not 6c's roleplay shift staff. The same people teleport to the lift lobbies from
-- the panel's TELEPORT chips or /tp (Kit.Lifts.Floors' teleport spots). Stays on the server; SkyPanel names
-- `attribute` and `remote` too (it can't require Kit).
Kit.Atmosphere.Staff = {
	group = 802018614, -- the Roblox community (group) whose members are staff
	commands = {
		sky = "/sky",
		rain = "/rain",
		tp = "/tp",
		music = "/music",
		crowd = "/crowd",
		banner = "/banner",
		event = "/event",
		visit = "/visit",
	}, -- "/sky golden", "/rain on", "/tp 181", "/music eclipse skip",
	-- "/crowd busy", "/banner Doors at nine", "/event", "/visit seoah"
	-- and so on
	attribute = "SkyStaff", -- true on a staff Player (set by the server), so their client
	-- shows the sky panel; unset on anyone else
	remote = "Request", -- the RemoteEvent under SkySync the panel fires; the server
	-- fires it back at a teleporting player for the fade
	gap = 0.5, -- seconds: each control's own limit (a request's attribute, and
	-- for MUSIC its zone): a repeat closer than this to the last
	-- applied waits and is applied when the gap ends, a newer repeat
	-- replacing the waiting one, so a spammed chip can't thrash the
	-- cycle; different controls never wait on each other
	retry = 30, -- seconds between one player's group checks while the group
	-- service fails: at join, and for their requests (SkyStaff
	-- keeps a failed check's time and asks again only after this)
	-- requestGap (set with Kit.Lifts below) and valueMax (set with Banner below): SkySync.Request's limits
}

-- The sky panel (SkyPanel, staff only), published on SkySync as the Panel Configuration. Its look is the house UI
-- kit's (Kit.Display) through the shared HUD components; its spacing is the dance HUD's (set from Kit.ClubLife.Client
-- below it); its chips are the cues themselves, in these orders (each comma-joined): TIME's the jumps then the other
-- sky cues (Cycle), RAIN's the rain cues. The teleports (Teleports and TeleportLabels) are set with Kit.Lifts below. A
-- rail of categories, and one detail pane beside it (brief 54).
Kit.Atmosphere.Panel = {
	Title = "Staff", -- the disc's hover label and the rail's title, in capitals
	EdgeName = "Staff", -- the disc's name in Kit.Display.EdgeButtons, which places it among the right-edge discs
	TeleportFadeOut = 0.5, -- seconds a staff teleport takes to fade the teleporter's screen to black before the move
	TeleportFadeIn = 0.5, -- seconds it takes to fade back in once they stand on the new floor
	TeleportFadeColor = rgb(0, 0, 0), -- the full-screen sheet the teleport fades through: black
	-- the longest a press's outline runs without an answer (PanelPending), then the panel shows the state in force
	PendingSeconds = 5,
	-- an automatic event night's lock (brief 18 item 15): while SkySync's LockAttribute is true the server refuses crowd
	-- and event changes, and the CROWD row shows EVENT lit, the levels disabled, and LockReason under its heading.
	-- LockAttribute and LockReason are Kit.Atmosphere.EventNights' own, set below it
	-- the control dashboard (brief 54 items 6 to 9, StaffLayout), px at ReferenceHeight on Kit.Display's grid: the
	-- category rail, and the one detail pane that opens beside it on the side away from the edge discs
	RailWidth = 70 * Kit.Display.Unit, -- the rail: a category's name and its state on one row
	PaneWidth = 112 * Kit.Display.Unit, -- the detail pane: a venue's four chips on one row, a track's title and its tag
	CategoryHeight = 11 * Kit.Display.Unit, -- a category row and a pane's list row: a step past a chip, a touch target
	ColumnPadding = 6 * Kit.Display.Unit, -- inside the rail and the pane on every side: a step past PanelPadding
	-- a rail group's heading (EVERYWHERE, VENUES, PEOPLE): its line and the air above it that parts the groups
	GroupHeadHeight = 7 * Kit.Display.Unit,
	FadeHeight = 7 * Kit.Display.Unit, -- the bottom fade over a scrolling column: the cue that more lies below
	-- px between the rail's rows, off the grid: a hairline of air, so a lit row's ring never meets the next
	RailGap = 2,
	-- the two titles' text sizes (px at ReferenceHeight; v5): the rail's STAFF a step past a chip's label
	-- (Kit.Display.ChipTextSize), the pane's title a step past STAFF; every other text is at Kit.Display's sizes
	RailTitleTextSize = 16,
	PaneTitleTextSize = 18,
}
do
	local C, RC = Kit.Atmosphere.Cues, Kit.Atmosphere.Rain.Cues
	Kit.Atmosphere.Panel.Keys = table.concat(Kit.Atmosphere.Jumps, ",") -- the day's order
	Kit.Atmosphere.Panel.Cues = table.concat({ C.cycle }, ",")
	Kit.Atmosphere.Panel.RainCues = table.concat({ RC.on, RC.off, RC.auto }, ",")
end

-- Interior ambient zones (brief 13 item 24): the frozen Ambient and OutdoorAmbient light every surface evenly, even
-- in a windowless room, so a room lit by its own spots reads flat. Inside a zone each client darkens them on top of
-- the day's look: SkyCycle multiplies both by its entry's AmbientScale and adds its Exposure to
-- ExposureCompensation, so the cycle still shapes the result at every hour, and rain and cues still work. A zone is
-- a hidden part tagged Tag (Kit.interior) naming its entry in its Attribute; the test point is the camera, inside
-- the part's oriented box. An entry whose Shape names one of Shapes is held instead wherever that shape holds the
-- camera. An entry may also carry Scale: per group (Lighting or its child of that class, as the Keys group them),
-- per property, the factor on the look's value at full weight (a property it leaves out keeps a factor of 1); the
-- factors ease with the ambient. Where zones overlap, the darkest entry (the lowest AmbientScale) holds. Going in or
-- out, or from one entry to another, eases over EaseS. Published on SkySync as the Interiors Configuration.
Kit.Atmosphere.Interiors = {
	Tag = "DalbitInterior", -- the CollectionService tag on every zone part
	Attribute = "Interior", -- a zone part's attribute: the name of its entry in Entries
	EaseS = 1, -- seconds a change of zone takes: an eye adjusting through a doorway, not a cut
	-- the zones that are no tagged part (SkyCycle tests each through ReplicatedStorage.DalbitSky.DryZoneLive):
	-- Bowl, the Hanmadang stadium's bowl, under the Seoul roof (SeoulShowPlan.Roof.DryZone's polygons, from its ZMin
	-- to its ZTop) and inside the drum's glazing (SeoulShowPlan.Production.Anchors.Stands.OuterR about FloorCentre)
	Shapes = { Bowl = "Bowl" },
	Entries = {
		-- the lift halls (Core.floor) and the lift cabs (LiftBuild): their spots' pools and shadows carry the light. A
		-- quarter of the ambient (the walnut walls and ceiling take more of it than dark stone) leaves the floor
		-- between the pools dark but walkable under the glowing slots' faint fill and the end wall's hanji; the
		-- floor's exposure is kept (raising it would lift the pools with the dark between them). The cab uses the
		-- halls' entry: it opens onto them, so a rider sees the hall as a guest in it does, and its own LiftCar light
		-- (Kit.Display.Led, 1.5) keeps it bright inside
		LiftHall = { AmbientScale = 0.25, Exposure = 0 },
		-- Hanmadang (brief 65, the user: "an enclosed dark stadium fit for a rave"; answer 2, "Yes, a stadium
		-- zone"): dark and clear of haze inside by day and night, so the rig's light carries the room, with the
		-- seats, aisles and floor still readable at night (brief 65 items 7-8: "A bit lighter", then "Raise the
		-- lighting in the stadium again"; brief 77, the user: "Also increase the brightness in Hanmadang stadium by
		-- a bit", answer "A bit: 0.55 and 0.65"). AmbientScale and Exposure work as LiftHall's (the street's
		-- exposure is the lower floor's, Client.LowerExposure), with no exposure drop. Scale: the Atmosphere's
		-- Density (the haze drawn by distance through walls, the pale veil across the bowl) and Haze (its
		-- milkiness); Lighting's EnvironmentDiffuseScale and EnvironmentSpecularScale (the sky's light and its
		-- reflection on the bowl's metal, which no roof stops). Its Shape is set below, from Shapes
		Stadium = {
			AmbientScale = 0.55,
			Exposure = 0,
			Scale = {
				Atmosphere = { Density = 0.1, Haze = 0 },
				Lighting = { EnvironmentDiffuseScale = 0.65, EnvironmentSpecularScale = 0.25 },
			},
		},
	},
}
Kit.Atmosphere.Interiors.Entries.Stadium.Shape = Kit.Atmosphere.Interiors.Shapes.Bowl
-- each entry's own key as its `name`, so callers pass the entry table and never type the string
for name, entry in Kit.Atmosphere.Interiors.Entries do
	entry.name = name
end

-- Tag part as an interior zone (Kit.Atmosphere.Interiors) of `entry`, one of Interiors.Entries. Returns part.
function Kit.interior(part, entry)
	local I = Kit.Atmosphere.Interiors
	assert(I.Entries[entry.name] == entry, "Kit.interior: the entry isn't one of Kit.Atmosphere.Interiors.Entries")
	part:SetAttribute(I.Attribute, entry.name)
	game:GetService("CollectionService"):AddTag(part, I.Tag)
	return part
end
-- The staff's announcement banner (phase 5q, brief 18 §1 item 3): text sent from the STAFF panel or /banner, filtered
-- by the server through TextService for broadcast, shown to every player as an LED strip at the top centre (the
-- Banner client, ReplicatedStorage.DalbitSky.Banner), published on SkySync as the Banner Configuration. Its look is
-- the HUD spec's LED strip (HudLines.strip, Kit.Display's); its sizes are px at the dance HUD's ReferenceHeight, scaled
-- as the panel is
Kit.Atmosphere.Banner = {
	Max = 100, -- characters at most: a sentence on the strip's one line
	Hold = 8, -- seconds shown at full: time to read the longest at an unhurried pace
	Fade = 1, -- seconds it takes to fade in, and again to fade out after Hold
	Top = Kit.Display.ScreenMargin, -- from the top of the screen under the core UI's top bar
	PaddingX = 6 * Kit.Display.Unit, -- a MOON toast's words from its ends (Kit.MoonPanel's ToastPaddingX): a pill's
	-- round end and ChipPaddingX more
	MaxWidth = 0.8, -- the strip's width at most, a share of the screen's: one line, never wrapped
}
-- the longest value a staff request (SkySync.Request) may carry, in bytes, checked before the server reads it: the
-- longest legal banner at UTF-8's longest encoding of a character (4 bytes, the encoding's limit, not a choice), so
-- every value the panel or a chat command can send fits; the longer is refused unread
Kit.Atmosphere.Staff.valueMax = 4 * Kit.Atmosphere.Banner.Max
-- The staff's event mode (phase 5q, brief 18 §1 item 3, §5 items 1 and 3): one button or /event. On, the server keeps
-- what is in force (the sky cue, the Party zones' playlists, the crowd level, the club's Event attribute) and sets
-- the sky to `sky`, those zones to Kit.Sound.Party, the crowd to `crowd` and the club's Event true (b4's dancers);
-- off, it puts back what it kept. `on` and `off` are the request's values ("/event" alone flips it)
Kit.Atmosphere.Event = { sky = "Night", crowd = "Busy", on = "On", off = "Off" }

-- Event nights (phase 5q, brief 18 §5 items 12, 15 and 22): every Cadence-th night of the server's count (nights 3,
-- 6, 9 ...) is an event night. Nights follow the sky (ReplicatedStorage.DalbitSky.NightCount): one is counted each
-- time the sky goes from day to night (Kit.Atmosphere.Night's `from`), by the cycle or a staff jump; a hold stops the
-- count. At an event night's dusk the server turns the event mode on itself, through StaffRules.event as a staff
-- event, but leaving the sky cue as it is, and every player's Banner shows `Banner`; when the sky leaves that night
-- (its dawn, or a jump into the day) the event ends and puts back what it kept. While it runs it is locked: the server
-- refuses the requests named in Locks (the event toggle and the crowd level) from staff, and sets SkySync's
-- LockAttribute true for the STAFF panel's CROWD row, which shows LockReason (both published on the Panel under the
-- same names). A staff event whose sky runs is taken over at an event night's dusk and ends with that night; one
-- holding its own sky counts the clock's nights beneath it (an event night inside it folded in) and, released inside an
-- event night, is taken over then; one started on another night runs until staff end it. SkySync's CountAttribute and
-- DarkAttribute carry the count and whether its place is dark (the sky's, or the clock's during a staff event's own
-- hold, NightCount.onClock), for the clients (the MOON panel's EVENTS tab) and the club's DJs. The server checks the
-- sky every `tick` seconds.
Kit.Atmosphere.EventNights = {
	Cadence = 3, -- every third night (the user)
	Banner = "EVENT NIGHT at MOONLIGHT: the hall and ECLIPSE party until dawn", -- at the event night's dusk
	CountAttribute = "NightCount", -- SkySync's: the nights the sky has passed into
	DarkAttribute = "NightDark", -- SkySync's: true while the count's place is in the night
	LockAttribute = "EventLocked", -- SkySync's: true while an event night's own event runs
	LockReason = "EVENT NIGHT: LOCKED UNTIL DAWN", -- why the CROWD row is refused while locked: one line at the
	-- panel's width (it is measured into it)
	Locks = { "Crowd", "Event" }, -- the staff requests refused while locked
	tick = 1, -- seconds between the server's checks of the clock
}
Kit.Atmosphere.Attributes[Kit.Atmosphere.EventNights.CountAttribute] =
	"the nights since the server's start: one counted each time the sky goes from day to night (NightCount)"
Kit.Atmosphere.Attributes[Kit.Atmosphere.EventNights.DarkAttribute] =
	"true while the sky is in the night (Kit.Atmosphere.Night's from key up to its to key); else false"
Kit.Atmosphere.Attributes[Kit.Atmosphere.EventNights.LockAttribute] =
	"true while an event night's own event runs (Kit.Atmosphere.EventNights): the CROWD row is locked; else false"
Kit.Atmosphere.Panel.LockAttribute = Kit.Atmosphere.EventNights.LockAttribute
Kit.Atmosphere.Panel.LockReason = Kit.Atmosphere.EventNights.LockReason

-- Detailing that the plan does not dimension. One entry per value.
Kit.Detail = {
	-- concrete and recessed lines
	BAND = 2, -- board-formed concrete: height of one board band
	TONE = 5, -- board-formed concrete: +/- RGB step between alternate bands
	BRASS_LINE = 0.3, -- recessed brass line (deck edge, fit-out block edges): height
	BRASS_LINE_D = 0.1, -- brass line depth: centred on a deck band's back face, or proud of a block face
	RECESS = 0.15, -- depth of recessed lines / protrusion of brass rings
	RING_H = 0.3, -- column brass ring height
	-- glass, mullions, fins
	GLASS_T = 0.3, -- glass thickness
	MULLION = 0.3, -- mullion, frame, sill and head face width
	FIN_T = 0.6, -- facade fin thickness
	SHOE_H = 0.5, -- glass balustrade shoe height
	SHOE_D = 0.6, -- glass balustrade shoe depth
	-- floors
	JOINT = 0.1, -- stone tile / paving joint width
	FINISH_T = 0.2, -- floor finish (tiles, paving) thickness on top of the slab
	TILE_TONE = 3, -- tiles: +/- RGB range of the per-tile tone
	STONE_SEED = 1044, -- interior stone floor tone seed
	PAVING_SEED = 144200, -- portal paving tone seed
	KERB = 0.4, -- lawn kerb width
	-- oak raft and soffit
	FASCIA_T = 0.6, -- raft fascia thickness
	RAFT_SLAT_D = 0.7, -- raft slat depth below the raft underside
	TOP_PANEL_T = 0.2, -- raft top panel thickness
	DIFFUSER_T = 0.1, -- glow diffuser and glow strip thickness
	HANGER = 0.2, -- raft hanger section
	HANGER_INSET = 2, -- raft hanger from the raft corner, each way
	CARRIER_T = 0.1, -- hidden light carrier thickness
	GLOW_W = 0.3, -- soffit glow strip and carrier width
	-- grill table, chairs, hood, vent
	PEDESTAL_D = 3, -- table pedestal depth across the table
	SEAT_T = 0.4, -- seat board thickness: chairs, banquettes and loungers, stone bench Seats
	BACK_T = 0.5, -- chair back thickness
	BASE_INSET = 0.2, -- chair base inset from the seat sides and front
	RIM_T = 0.2, -- grill rim width
	EMBER_PIT = 0.5, -- ember surface below the table top
	EMBER_T = 0.2, -- ember bed thickness
	PAN_T = 0.1, -- grill pan under the embers
	GRATE_BAR = 0.15, -- grate bar section
	GRATE_PITCH = 0.4, -- grate bar spacing
	GRATE_DROP = 0.1, -- grate top below the table top
	HOOD_WALL = 0.3, -- hood wall thickness
	HOOD_CAVITY = 0.8, -- open cavity from the hood's bottom edge up to the diffuser top
	ROD = 0.3, -- hood rod section
	CSG_OVERRUN = 0.1, -- a subtracted shape runs this far past the faces it cuts
	-- sound
	SOUND_Z = 5, -- sound emitters above their floor: ear height
	-- seating response (Build.SeatResponse)
	HOOD_DROP = 0.8, -- studs the hood lowers while anyone sits
	VENT_RISE = 0.3, -- studs the terrace vent rises while anyone sits: the smallest rise that
	-- reads; the risen top (VENT_Z + VENT_T + VENT_RISE) is meant to stay below
	-- a seated chin (SEAT_Z + 2.73, measured at kit lock)
	TWEEN_TIME = 2.5, -- seconds
	-- cabana
	POST = 1, -- cabana post section
	FABRIC_T = 0.1, -- canopy and drape thickness
	DRAPE_HEM = 0.3, -- drape bottom above the lawn
	PLEAT_W = 1, -- drape pleat width
	PLEAT_STEP = 0.15, -- alternate pleats step inward by this much
	-- full shell
	LEAF_T = 0.4, -- door leaf thickness
	LOBBY_CEILING_T = 0.5, -- lift lobby ceiling slab
	SHAFT_INSET = 1, -- light shaft: glow core inset inside its glass skin
	PLANK = 4, -- UMBRA walnut floor board width (boards run north-south)
	INTERIOR_SEED = 2044, -- main-floor stone outside the slice bay
	WING_SEED = 2200, -- east-wing stone
	PAVING_N_SEED = 2112, -- portal paving north of the slice strip
	LOBBY_SEED = 2138, -- lift lobby dark stone, main floor
	LOWER_LOBBY_SEED = 2118,
	HWA_SEED = 2005, -- lower HWA slate
	-- fit-out: stone blocks (counters, desks, consoles) and the wordmark
	KICK_H = 0.4, -- recessed kick under a stone block: height
	KICK_D = 0.3, -- kick set-back from the block's face
	WORDMARK_W = 4.4, -- dark-stone wordmark plate: width (fits the host desk front)
	WORDMARK_H = 0.8, -- plate height
	WORDMARK_T = 0.1, -- plate thickness, proud of the face it is fixed to
	WORDMARK_TEXT = 0.44, -- "달빛 MOONLIGHT" text height on the plate
	WORDMARK_PPS = 50, -- wordmark SurfaceGui pixels per stud: sharp text at close range
	WORDMARK_LIGHT = 1, -- wordmark SurfaceGui LightInfluence: the text is lit like the plate
	SIGN_FONT = Enum.Font.GothamMedium, -- the house's sign and UI type: the wordmark, ECLIPSE's plaque and photo wall, the dance HUD
	WORDMARK_WASH_D = 0.6, -- wordmark washer light (Kit.Light.WordmarkWash) out from the plate face
	WORDMARK_DESK_Z = 2.2, -- plate centre above the floor on the host desk front
	WORDMARK_CORE_Z = 6.5, -- plate centre above the floor on the core's south face: above head height
	-- hall water channels
	BASIN_D = 1, -- hidden basin depth below the water surface; the slab is recessed to its bottom
	WATER_T = 0.2, -- water surface part thickness, on top of the basin
	CUBE_LOW = 1.4, -- channel stone cubes: top above the floor, alternating low and high
	CUBE_HIGH = 2.8,
	-- standing tables
	STAND_BASE = 2.4, -- base plate side under the pedestal
	STAND_BASE_T = 0.3, -- base plate thickness
	-- lounge
	CUSHION_T = 0.5, -- sofa seat cushion thickness (its top is SEAT_Z)
	SOFA_BACK_T = 0.8, -- sofa back depth
	SOFA_ARM_W = 0.8, -- sofa arm length along the sofa
	SOFA_ARM_H = 1.8, -- sofa arm top above the floor
	LOUNGE_TOP_T = 0.3, -- lounge table top thickness
	TABLE_BASE_INSET = 0.6, -- lounge table base set back under its top
	LAMP_BASE = 0.5, -- table lamp: brass base side
	LAMP_BASE_H = 0.7, -- brass base height
	LAMP_SHADE = 0.9, -- shade side
	LAMP_SHADE_H = 0.5, -- shade height
	LAMP_INSET = 1, -- lamp centre in from the table's edge (the lounge table's north end)
	-- lounge tree (Build.Fitout.tree)
	TREE_PLINTH_H = 1.2, -- raw-stone plinth height
	TREE_SEED = 1366,
	TREE_H = 14, -- height of the stems above the plinth
	TREE_TRUNK = 0.9, -- stem section at the base
	TREE_STEMS = 3,
	TREE_LEVELS = 3, -- straight segments per stem; a branch leaves each joint
	TREE_LEAN = 14, -- degrees: stem lean from vertical
	TREE_KINK = 12, -- degrees: +/- random turn of lean and heading at each segment
	TREE_BRANCH = 40, -- degrees: branch lean beyond its stem's
	TREE_BRANCH_LEN = 0.55, -- branch length as a fraction of its stem segment
	TREE_TAPER = 0.7, -- section ratio from one level to the next (and stem to branch)
	-- open kitchen: stainless counters, cooking line, sink, butcher case, trough hood, wall shelves
	TOP_T = 0.3, -- stainless work top over a counter's body
	DOOR_T = 0.15, -- undercounter door panel thickness
	HANDLE_D = 0.2, -- bar handle depth in front of its door: its face is flush with the counter's footprint
	HANDLE_H = 0.15, -- bar handle height
	HANDLE_INSET = 0.4, -- bar handle ends in from its door's sides
	HANDLE_DROP = 0.25, -- bar handle top below its door's top
	SEAM_W = 0.1, -- gap between door panels; width of a front's recessed panel seams (RECESS deep)
	PANEL_W = 4, -- target width of a front panel or an undercounter door
	LINE_UNIT = 4, -- cooking line: one appliance's length along the counter
	EQUIP_INSET = 0.4, -- appliance plate in from its unit's ends and from the counter's edges
	KNOB_RAIL_H = 0.5, -- appliance knob rail on the front, under the work top
	SINK_W = 2.4, -- island sink across the island (plan x)
	SINK_L = 4, -- island sink along the island (plan y)
	SINK_D = 0.9, -- sink cut below the work top; the basin floor (TOP_T) lies at its bottom
	SINK_TONE = 40, -- basin floor: RGB step darker than the stainless, so the inset reads
	TAP = 0.4, -- sink tap block side
	TAP_H = 1.4, -- tap block height above the work top
	BUTCHER_BODY_H = 2.4, -- butcher display: stainless body under the glass case
	CASE_SHELF_T = 0.15, -- butcher case inner shelf thickness
	GLOW_LIP = 0.15, -- stainless lip either side of the butcher case's glow strip, RECESS below the strip
	TROUGH_D = 2.5, -- trough hood depth across the line
	TROUGH_H = 1, -- trough hood height
	TROUGH_CLEAR = 10, -- trough hood underside above the work top
	TROUGH_SLOTS = 3, -- Grate slot strips along the trough's underside
	TROUGH_SLOT_W = 0.3, -- slot strip width
	TROUGH_SLOT_T = 0.1, -- slot strip thickness: the trough body sits this far above its underside
	TROUGH_INSET = 1, -- trough hanger in from the trough's ends
	WALL_SHELF_D = 1.2, -- kitchen wall shelf depth off the wall
	WALL_SHELF_T = 0.2, -- wall shelf thickness
	WALL_SHELF_CLEAR = 1, -- lowest wall shelf's underside above AVATAR_H
	WALL_SHELF_STEP = 2, -- between the wall shelves
	-- portal garden (F8, F10): planter troughs with their trees, loungers
	PLANTER_WALL = 0.5, -- planter trough wall thickness round the grass
	PLANTER_GRASS_DROP = 0.4, -- planter grass surface below the trough rim
	PLANTER_TREE_SEED = 1910, -- planter trees: the tree in bay i grows from seed PLANTER_TREE_SEED + i
	PLANTER_TREE_H = 16, -- height of the stems above the grass
	PLANTER_TREE_TRUNK = 0.7, -- stem section at the base
	PLANTER_TREE_STEMS = 3, -- with LEVELS and foliage on every tip: 15 parts per tree
	PLANTER_TREE_LEVELS = 2,
	PLANTER_TREE_LEAN = 6, -- degrees; LEAN, KINK and BRANCH keep the canopy clear of the x 200 glass
	PLANTER_TREE_KINK = 6, -- degrees
	PLANTER_TREE_BRANCH = 35, -- degrees
	PLANTER_TREE_BRANCH_LEN = 0.55, -- branch length as a fraction of its stem segment
	PLANTER_TREE_TAPER = 0.7, -- section ratio from one level to the next (and stem to branch)
	FOLIAGE = 3, -- planter trees: foliage cube side on every stem and branch tip
	LOUNGER_Z = 1, -- lounger oak frame top above the floor; its cushion (and Seat) sits on it
	LOUNGER_BACK_H = 2.4, -- lounger back block top above the floor, at its inward end
	LOUNGER_BACK_D = 2, -- lounger back block length along the lounger: a backrest the length of a seated torso
	-- props (F11, Build.Props): tableware, cookware, food, DJ gear; decor without shadows
	PLATE_R = 0.55, -- plate radius at avatar scale (settings, shelf stacks; within WALL_SHELF_D)
	PLATE_T = 0.08, -- plate thickness
	PLATE_EDGE = 0.25, -- a setting's plate rim in from the table's long edge; the plate stays clear of the grill rim
	CHOPSTICK_L = 1.2, -- chopstick pair length, lying across the table
	CHOPSTICK_W = 0.12, -- the pair side by side as one block
	CHOPSTICK_T = 0.05, -- chopstick pair thickness
	CHOPSTICK_GAP = 0.1, -- chopsticks beside the plate's rim, on the diner's right
	BANCHAN_R = 0.4, -- side dish radius
	BANCHAN_H = 0.15, -- side dish with its food: stays under the terrace vent (VENT_Z above the floor)
	BANCHAN_CLEAR = 0.2, -- the nearest side dish's rim beyond the grill rim, along the table's axis
	BANCHAN_GAP = 0.2, -- between side dishes in a row
	FOOT_INSET = 0.2, -- stacked plates and bowls: a foot ring this much smaller, so a stack shows its layers
	FOOT_H = 0.06, -- foot ring height
	BOWL_R = 0.45, -- bowl radius
	BOWL_H = 0.3, -- bowl height above its foot
	BOWL_STACK = 3, -- bowls per stack on the pass
	PLATE_STACK = 5, -- plates per stack on the wall shelf
	PAN_R = 0.7, -- frying pan radius: two fit side by side on the range plate
	PAN_H = 0.3, -- pan height; its handle (flush with the rim) stays above the work top
	PAN_HANDLE_L = 0.8, -- pan handle length out from the rim
	PAN_HANDLE_W = 0.12, -- pan handle width
	PAN_HANDLE_T = 0.08, -- pan handle thickness
	SLICE_L = 0.9, -- thin meat slice on a griddle: length
	SLICE_W = 0.5, -- slice width
	SLICE_T = 0.06, -- slice thickness
	CUT_L = 1, -- meat cut or chopped food block: length
	CUT_W = 0.7, -- cut width
	CUT_H = 0.25, -- cut height: fits under the butcher case's glass top on a shelf tray
	CUT_YAW = 12, -- degrees: cuts and slices turned alternately either way, so a row looks laid by hand
	BOARD_L = 3, -- oak cutting board length
	BOARD_W = 2, -- board depth
	BOARD_T = 0.15, -- board thickness
	KNIFE_L = 1.1, -- knife blade length
	KNIFE_W = 0.18, -- blade width
	KNIFE_T = 0.04, -- blade thickness
	KNIFE_HANDLE_L = 0.5, -- knife handle length behind the blade
	KNIFE_HANDLE_W = 0.12, -- handle width
	KNIFE_HANDLE_T = 0.08, -- handle thickness
	GN_L = 2, -- gastronorm tray length
	GN_W = 1.2, -- gastronorm tray width
	GN_H = 0.4, -- gastronorm tray height
	GN_LIP = 0.1, -- food in a tray: in from the tray's edges
	FOOD_H = 0.1, -- food heaped on a tray
	CROCK_R = 0.35, -- utensil crock radius
	CROCK_H = 0.7, -- utensil crock height
	UTENSILS = 3, -- utensil handles standing in the crock
	UTENSIL_W = 0.1, -- utensil handle section
	UTENSIL_H = 0.6, -- utensil handle height above the crock
	TIN_R = 0.25, -- seasoning tin radius
	TIN_H = 0.4, -- seasoning tin height
	TONGS_L = 1, -- tongs length
	TONGS_W = 0.15, -- tongs width
	TONGS_T = 0.08, -- tongs thickness
	LINE_TOOL_CELLS = 4, -- the cooking line's south bay: a crock and seasoning tins, one per cell
	PASS_SLOTS = 12, -- equal slots along the pass, one tray or bowl stack each
	PASS_BOWL_SLOTS = 2, -- slots at each end of the pass holding bowl stacks; the rest hold trays
	BOTTLE_R = 0.2, -- bottle body radius
	BOTTLE_H = 0.65, -- bottle body height
	NECK_R = 0.08, -- bottle neck radius
	NECK_H = 0.3, -- bottle neck height; the whole bottle clears the shelf above
	BUTCHER_TRAYS = 4, -- stainless trays on each level of the butcher case
	BUTCHER_TRAY_L = 4, -- butcher tray length along the case
	BUTCHER_TRAY_D = 1.4, -- butcher tray depth: fits in front of the shelf and on it
	TRAY_T = 0.1, -- butcher tray thickness
	CUTS_PER_TRAY = 3, -- meat cuts on each butcher tray
	DECK_D = 2.6, -- deck and mixer depth across the console
	PLATTER_T = 0.05, -- platter thickness
	MIXER_W = 2, -- mixer width between the decks
	MIXER_H = 0.4, -- mixer body height
	DECK_GAP = 0.3, -- between the mixer and each deck
	FADER_L = 1.2, -- brass fader strip on the mixer, toward the DJ
	FADER_W = 0.15, -- fader strip width
	FADER_T = 0.04, -- fader strip thickness
	MENUS = 2, -- menus in the stack on the host desk
	MENU_L = 1.7, -- oak-bound menu length
	MENU_W = 1.2, -- menu width
	MENU_T = 0.06, -- menu thickness
	MENU_YAW = 8, -- degrees: every other menu turned this much, so the stack reads as loose
	-- lower-floor fit-out (phase 4): booths, armchairs, coves, swing doors, bar props
	BOOTH_BACK_H = 4.5, -- booth back top above the booth's floor: just above a seated R15's head (seat top
	-- + 1.2, head top about + 3.3); README section 12 asks for high backs downstairs
	CLUB_BACK_H = 3.6, -- UMBRA club chair back top above the floor: below a seated R15's chin (SEAT_Z + 2.73)
	CLUB_SEAT_D = 2, -- club chair Seat depth against its back (a plain cushion in front): the avatar sits deep
	COVE_DROP = 1, -- HWA ceiling cove: its ledge's underside below the ceiling; the lip rises half of it
	COVE_D = 1.5, -- cove depth out from the wall face: room for the glow strip hidden behind the lip
	SWING_TIME = 1, -- seconds: one swing of a swing door (Build.DoorSwing), snappier than TWEEN_TIME
	AUTO_CLOSE = 4, -- seconds a swing door stays open after the last character has left its reach
	BACK_BAR_BOTTLES = 10, -- bottles along each back-bar level: its cabinet top and every shelf with a shelf above
	BAR_TOOL_SETS = 3, -- shaker-and-tongs pairs along the glass bar's counter
	SHAKER_R = 0.25, -- cocktail shaker: stainless body radius
	SHAKER_H = 0.6, -- body height
	SHAKER_CAP_R = 0.17, -- cap radius: narrower than the body, so the shaker reads
	SHAKER_CAP_H = 0.2, -- cap height
	TUMBLER_R = 0.2, -- glass tumbler radius
	TUMBLER_H = 0.35, -- tumbler height
	BOOKS = 7, -- books in a run on each bookcase level, from alternate ends
	BOOK_W = 0.3, -- book thickness along the shelf
	BOOK_D = 0.8, -- book depth into the shelf: inside the shelf's depth in front of the back panel
	BOOK_H = 1.3, -- tallest book's height: clears the shelf above
	BOOK_DROP = 0.15, -- each next book in a cycle of BOOK_SIZES this much shorter
	BOOK_SIZES = 3,
	-- UMBRA (U1-U9): ceiling, chandeliers, walls, rugs, plants
	UMBRA_SOFFIT_DROP = 2, -- UMBRA's lowered bulkhead round its walls: depth below the ceiling
	UMBRA_SOFFIT_W = 4, -- bulkhead width out from the walls
	COFFER_D = 1, -- coffer beam depth below the ceiling
	CHANDELIER_Z = 11, -- chandelier bottom above the floor: clear of a jump from a table top
	CHANDELIER_DROPS = 8, -- drops in the outer ring
	CHANDELIER_INNER_DROPS = 4, -- drops in the inner ring
	DROP_R = 0.12, -- crystal drop radius
	DROP_L = 1.6, -- inner drops' length; the outer ones are DROP_STEP or twice it shorter, in turn
	DROP_STEP = 0.4,
	CHANDELIER_FRAME_T = 0.15, -- gold frame plate the drops hang from: thickness
	CHANDELIER_CORE_R = 0.5, -- hidden glow core inside the inner ring: radius (its length half DROP_L)
	CANOPY_R = 0.5, -- gold ceiling canopy radius
	CANOPY_T = 0.15, -- canopy thickness
	PILASTER_STEP = 8, -- UMBRA wall pilasters: about this far apart
	PILASTER_W = 1, -- pilaster width along the wall
	PILASTER_D = 0.4, -- pilaster depth off the wall
	SCONCE_Z = 7, -- wall sconce centre above the floor, between the pilasters
	SCONCE_W = 0.6, -- sconce gold backplate width
	SCONCE_H = 1, -- backplate height
	SCONCE_T = 0.1, -- backplate thickness
	SCONCE_SHADE = 0.5, -- glow shade side
	SCONCE_SHADE_H = 0.6, -- glow shade height
	BACKLIT_GAP = 0.5, -- backlit panel: above the seat back, and in from the ends of its bay
	BACKLIT_H = 4, -- backlit panel height
	RUG_MARGIN = 1, -- rug beyond its cluster's farthest seat edge (dist + CLUB_CHAIR_HALF)
	RUG_T = 0.03, -- one inlay layer's thickness
	RUG_BAND = 0.8, -- cream band width
	RUG_LINE = 0.15, -- gold inlay line width
	RUG_LOZENGE = 4, -- centred lozenge's side
	RUG_TIP = 0.6, -- gold square on each tip of the lozenge, and in each corner of the band
	UMBRA_POT_H = 2, -- potted tree (Plan.UMBRA_PLANTS, UMBRA_POT square): pot height
	UMBRA_TREE_H = 8, -- stems' height above the pot: the foliage stays under the bulkhead
	UMBRA_TREE_SEED = 2064, -- the trees grow from seeds UMBRA_TREE_SEED + 1, + 2
	-- a slim, upright tree, so its canopy stays within about a stud of its trunk, clear of the glass
	-- mullions, the bar-lounge wall and the booths beside the pots, and its foliage above head height
	UMBRA_TREE_LEAN = 2, -- degrees
	UMBRA_TREE_KINK = 2, -- degrees
	UMBRA_TREE_BRANCH = 12, -- degrees
	UMBRA_TREE_BRANCH_LEN = 0.35, -- branch length as a fraction of its stem segment
	UMBRA_FOLIAGE = 1.2, -- foliage cube side on every tip
	-- ECLIPSE light rig (phase 5c1, Build.Club): fixings
	RIG_CABLE_R = 0.03, -- fine steel cable radius: the halo's and the line arrays' cables, the heads' safety cables
	CLAMP_W = 0.3, -- ring clamp width along the halo's band
	CLAMP_T = 0.08, -- clamp band thickness round a chord, and of a hang bracket's flat bar
	CEILING_PLATE = 0.6, -- ceiling anchor plate side (drop cables, speaker rods, chains)
	CEILING_PLATE_T = 0.1, -- ceiling anchor plate thickness
	HANG_BOLT_R = 0.06, -- the bracket's bolt down to the fixture: radius
	HANG_BOLT_L = 0.15, -- bolt length between the bar and the fixture's top
	-- moving heads (Plan.HALO_*_HEADS): base, pan bearing, yoke, tilting head; hung from the halo (HALO_Z), so
	-- the whole head (clamp to lens, at any tilt) stays above CLUB_RIG_MIN_Z
	HEAD_BASE_L = 1.4, -- base length along the run
	HEAD_BASE_W = 1, -- base width across the run
	HEAD_BASE_H = 0.4, -- base height
	HEAD_BEARING_R = 0.4, -- pan bearing disc under the base: radius
	HEAD_BEARING_H = 0.1, -- bearing height
	HEAD_YOKE_T = 0.15, -- yoke plate thickness (crossbar and arms)
	HEAD_ARM_W = 0.5, -- yoke arm width; the tilt axis sits half of it above the arm's foot
	HEAD_ARM_H = 1, -- arm length below the crossbar: the axis clears the crossbar by more than the head's swing
	HEAD_BODY_L = 0.9, -- head body along the tilt axis (between the arms)
	HEAD_BODY_D = 0.8, -- head body across the tilt axis
	HEAD_BODY_H = 0.9, -- head body along the beam
	HEAD_GAP = 0.08, -- between the head body and each yoke arm
	HEAD_SNOUT_R = 0.38, -- lens snout radius
	HEAD_SNOUT_H = 0.2, -- snout length below the body
	HEAD_BEZEL = 0.05, -- bezel lip beyond the snout's radius
	HEAD_LENS_R = 0.3, -- lens radius: inside the snout, so a black ring shows round it
	HEAD_LENS_T = 0.05, -- lens and bezel thickness
	HEAD_FINS = 4, -- cooling fins across the head's back
	HEAD_FIN_T = 0.05, -- fin thickness
	HEAD_FIN_H = 0.1, -- fin height off the back
	HEAD_HUB_R = 0.22, -- tilt hub disc on each arm's outer face: radius; the axle through the head is half of it
	HEAD_HUB_T = 0.06, -- hub thickness
	HEAD_DISPLAY_W = 0.35, -- base's display panel width
	HEAD_DISPLAY_H = 0.15, -- display height
	-- head motion (Build.ClubRig, on each client)
	HEAD_PAN_SPEED = 180, -- degrees per second, pan, at the set's loudest; pan turns either way without a stop
	HEAD_TILT_SPEED = 135, -- degrees per second, tilt, at the set's loudest
	HEAD_SPEED_MIN = 0.3, -- fraction of the scan speeds at the set's quietest (its level far under its running peak)
	HEAD_TILT_MAX = 85, -- degrees from straight down: a head on the halo's south half reaches the VIP ledge's middle
	HEAD_SCAN_PERIOD = 7, -- seconds: one sweep of a head's scan across the pit (its other axis sweeps 1.5 times slower)
	HEAD_SCAN_RATIO = 1.5, -- the scan's slow axis period over its fast one: an open figure, not a line
	HEAD_SPREAD_MIN = 0.4, -- fraction of the pit's half-size the scan (and the laser fan) spans at the set's quietest
	HEAD_VIP_PERIOD = 16, -- seconds: the VIP heads sweep the VIP ledge for half of this, the pit for the rest
	-- the floods (brief 18 item 38, the user: "If required to accomplish flood fill, add in new floodlights at the corner
	-- of the centre loop"): moving heads like the rest on the halo's outer ring, at its four free cable points, each
	-- carrying that cable on its clamp as the pars do (parametric degrees), in the cones' looks; dark and still while
	-- Kit.ClubLife.Rave.Cones.Enabled is off
	HALO_FLOODS = { 22.5, 157.5, 202.5, 337.5 },
	HEAD_VIP_HEADS = 2, -- the heads that sweep the VIP ledge: the two nearest it in plan (Build marks them Vip),
	-- so the sweep reaches its target (item 13)
	HEAD_VIP_REACH = 0.9, -- the fraction of a head's Range a VIP target may lie at, so its pool still reads (a
	-- SpotLight fades to nothing at its Range)
	HEAD_MIN = 0.5, -- head and laser brightness fraction at the set's quietest (smoothed, never a flash)
	HEAD_FLASH = 2, -- head brightness scale while it flashes on a drop
	-- flashes: the user's caps for every flashing fixture in both venues, each laser emitter and each lamp on its own
	-- (brief 55 items 6 and 7): no count is shared between fixtures
	FLASH_CAP_RATE = 20, -- flashes per second at most for one emitter or lamp in normal play, a gap of 0.05 s (the user,
	-- brief 76 items 5, 8 and 18: "20 a second per laser", "Lasers and lights", "Yes, everything
	-- to 20": every laser and lamp, the hall included)
	FLASH_CALM_RATE = 3, -- flashes per second at most under reduce motion, and the floor every fade, ramp and counted
	-- beat keeps (their gap, 1 / this, is what "a flash gap" means to a fade)
	FLASH_ON = 0.05, -- seconds a flash stays lit as the Build stamps it (ClubRig's FlashOn attribute); runtime lamps
	-- hold Kit.ClubLife.Show.Flash.OnSeconds, which is under the 1 / FLASH_CAP_RATE gap
	CLUB_PEAK_FALL = 0.5, -- fraction per second the music's running peak falls: the beat scale adapts within seconds
	CLUB_QUIET = 0.0001, -- music level (RmsLevel) under which the rig reads no music: its beat scale runs full
	LEVEL_SMOOTH = 0.15, -- seconds: time constant of the smoothed music level that the lights' brightness follows
	MOTION_SMOOTH = 1.5, -- seconds: time constant of the slower level that sets the heads' and lasers' speed and
	-- spread, so the motion follows the set's energy, not each beat
	LED_SMOOTH = 0.4, -- seconds: time constant of the level the LED wall's patterns follow
	HEAD_EASE = 0.25, -- seconds: a head eases toward its scan target over about this long, under its speed cap
	CLOCK_RESYNC = 10, -- seconds: the motion clock runs on frame time and drifts toward the server's clock this slowly
	DROP_FAST = 0.6, -- seconds: the drop detector's fast level average, longer than a beat, so a kick drum
	-- alone never reads as a drop (at 0.1 every loud beat snapped the heads)
	DROP_SLOW = 4, -- seconds: its slow level average, the set's running energy
	DROP_RATIO = 1.2, -- a drop: the fast average jumps over the slow one by this factor. The club's track peaked
	-- at 1.344, 1.222 and 1.166 in 92 s of Play: this fires on the two strong build-ups,
	-- about once or twice a minute, and not on the weak one or the beat
	DROP_TIME = 2, -- seconds a drop's flashing lasts
	DROP_COOLDOWN = 6, -- seconds after a drop before the next can start
	-- bursts (Build.ClubRig's club-wide burst: a drop, or a peak in the set's louder half; the lasers fire on it)
	CLUB_BURST_RATIO = 1.05, -- the fast level average over the slow one by this marks a peak; with the swell gate it
	-- gives about 5 bursts a minute on the set, drops included (the user's choice)
	CLUB_BURST_SWELL = 0.72, -- the swell's lift (0..1 over HALO_LEVEL_LO..HI) over which a peak counts: the swell's
	-- median on the set, so only its louder half fires
	CLUB_BURST_HOLD = 2.5, -- seconds a peak's burst lasts
	CLUB_BURST_COOL = 4, -- seconds after a peak's burst ends before the next peak can start
	-- strobes (Plan.HALO_*_STROBES): a long housing on a ring clamp like a head's, the lens bar underneath
	STROBE_L = 2, -- housing length along the run
	STROBE_W = 0.5, -- housing width
	STROBE_H = 0.4, -- housing height
	STROBE_CAP = 0.1, -- end cap thickness, and the lens bar's inset from the housing's ends and sides
	-- flown line arrays (Plan.CLUB_ARRAYS), each on a pair of cables, aimed at the pit centre
	ARRAY_CABS = 4, -- cabinets in an array
	ARRAY_CAB_W = 2.2, -- cabinet width across its front
	ARRAY_CAB_D = 1.2, -- cabinet depth, front to back
	ARRAY_BUMPER_T = 0.15, -- bumper frame thickness
	ARRAY_TILT = 4, -- degrees: the top cabinet's down-tilt
	ARRAY_SPLAY = 5, -- degrees: each next cabinet turns down this much more (the J curve)
	ARRAY_PLATE_T = 0.05, -- rigging side plate thickness
	-- the halo (item 13; Club.halo): two nested bronze rings over the pit (Plan.HALO_OUTER, HALO_INNER) on fine
	-- cables, carrying the moving heads and strobes on ring clamps, a LedWhite glow along each inner edge that
	-- Build.ClubRig breathes with the music's swell on each client
	HALO_W = 1.2, -- band width across the ring: a slim band at the 30-stud oval's scale
	HALO_D = 0.8, -- band depth
	HALO_LIFT = 0.1, -- the halo's underside sits this much over the heads' lowest swing point at CLUB_RIG_MIN_Z:
	-- a named margin, so the heads' lowest corner gates at or above it without a float slip
	HALO_SEG = 3, -- the band's segments, marked by joint collars, about this long round each ring
	HALO_SAG = 0.01, -- the most a straight band piece strays from the true curve (its sagitta): under a pixel
	-- at 10 studs (a 70-degree view over 1080 lines is about 0.013 studs a pixel there),
	-- so no facet reads up close; each segment is cut into as many pieces as its tightest
	-- curvature needs
	HALO_ARC_STEPS = 16, -- arc-length samples per shortest piece, to place the cuts along an oval
	HALO_COLLAR = 0.15, -- joint collar width along the band at every segment joint, CLAMP_T / 2 proud of the band
	HALO_GLOW_MIN = 0.4, -- the glow's fraction of full at idle swell; the swell lifts it to full
	HALO_LEVEL_LO = 0.090, -- the swell's own p5 and p95 on the club's set, measured in Play over one full 227.9 s
	HALO_LEVEL_HI = 0.215, -- loop: the swell lifts the glow from HALO_GLOW_MIN to full over them, quiet at the
	-- bottom, full in the loud passages
	HALO_SWELL_TAU = 1.5, -- seconds: the swell's smoothing (the level smoothed twice, each over half of this), so the
	-- glow follows the set, not the beat
	HALO_CEIL_CLEAR = 0.3, -- the halo's top (bands and clamps) stays this far under the corona's plane (a
	-- diffuser's thickness under the ceiling), so the halo hangs clear of the corona
	CORONA_GLOW = 0.4, -- the corona's glow (Plan.CORONA, flush under the ceiling round the halo) as a fraction of
	-- the halo's glow, so the corona's bloom stays under the halo's (the user: dimmed);
	-- Build.ClubRig breathes it with the halo's glow
	HALO_CUP_R = 0.15, -- ceiling cup at each halo cable's top: radius
	HALO_CUP_H = 0.2, -- ceiling cup height
	-- speaker cabinets (VIP ceiling pair, service-bar wall speaker, booth monitors, DJ stacks)
	SPK_W = 1.4, -- ceiling and wall speaker: cabinet width
	SPK_H = 2.2, -- cabinet height
	SPK_D = 1.2, -- cabinet depth
	SPK_DROP = 0.6, -- ceiling speaker: rod from its ceiling plate to the yoke
	SPK_ARM = 0.6, -- wall speaker: bracket arm out from the wall
	GRILLE_T = 0.05, -- grille and baffle panel proud of a cabinet's front
	CONE_T = 0.06, -- cone surround depth proud of the baffle; the dust cap stands as much again
	HORN_W = 0.8, -- horn mouth width on a cabinet's upper front
	HORN_H = 0.35, -- horn mouth height
	MONITOR_W = 1.4, -- booth monitor wedge: width
	MONITOR_H = 0.8, -- height
	MONITOR_D = 1, -- depth
	MONITOR_TILT = 35, -- degrees its front leans back, up at the DJ's ears
	STACK_SUBS = 2, -- DJ speaker stacks: sub cabinets at the bottom
	STACK_TOPS = 2, -- full-range cabinets above them
	STACK_CONES = 2, -- woofer cones side by side on each sub
	-- DJ gear on the club console (Build.Club.djGear)
	CDJ_W = 2.2, -- player width along the console
	CDJ_H = 0.4, -- player body height
	JOG_R = 0.5, -- jog wheel radius: clear of the screen beyond it
	JOG_T = 0.06, -- jog wheel thickness
	CDJ_SCREEN_W = 1.2, -- player screen width
	CDJ_SCREEN_D = 0.6, -- screen depth
	BUTTON_R = 0.14, -- play and cue button radius
	MIXER_CHANNELS = 4, -- club mixer channels
	MIXER_KNOBS = 3, -- knobs per channel
	KNOB_R = 0.07, -- knob radius
	KNOB_H = 0.08, -- knob height
	CHANNEL_FADER = 0.5, -- channel fader slot length
	LAPTOP_W = 2, -- laptop width
	LAPTOP_D = 1.4, -- laptop depth
	LAPTOP_T = 0.06, -- laptop base and lid thickness
	LAPTOP_OPEN = 105, -- degrees the lid stands open from closed
	LAPTOP_STAND_H = 0.6, -- laptop stand height over the console
	LAPTOP_GAP = 0.5, -- between the players and the laptop stand or the headphones
	PHONES_R = 0.45, -- headphones: band radius, lying on the console
	PHONES_CUP_R = 0.22, -- ear cup radius
	PHONES_CUP_T = 0.15, -- ear cup thickness
	CABLE_R = 0.03, -- audio cable radius
	-- LED wall (Plan.CLUB_LED_WALL) and the console's LED face, panels animated by ClubRig
	LED_PANEL = 2, -- LED wall panel pitch (target; the panels fill the wall evenly)
	LED_FACE_PANEL = 1, -- the console's LED face panel pitch
	LED_GAP = 0.1, -- gap between panels
	LED_BACK_T = 0.3, -- black backing behind the panels
	LED_MODE = 8, -- seconds each LED wall pattern runs before the next
	LED_WAVE = 2, -- seconds a wave takes to cross the wall
	LED_BASE = 0.15, -- fraction of full the LED wall and face light to at the set's usual level: low, so they
	-- never read as a flat white grid, the brightest thing in the club
	LED_PEAK = 0.5, -- the fraction they rise to on the set's peaks, never full: the heads stay the brightest
	LED_KNEE = 0.6, -- the smoothed level over its running peak past which the walls rise toward LED_PEAK: peaks only
	LED_DIM = 0.85, -- Transparency of an unlit LED panel or line: dim, not dark, so a pattern stays legible
	-- blue lasers (Plan.CLUB_LASERS) on the DJ stacks: the one place Beams are allowed (D7)
	LASER_L = 1.2, -- emitter length (along its aim)
	LASER_W = 0.6, -- emitter width
	LASER_H = 0.4, -- emitter height
	LASER_LENS = 0.2, -- lens aperture side on the emitter's front
	LASER_BEAMS = 7, -- beams in the fan
	LASER_FAN = 50, -- degrees: the fan's spread at the set's loudest
	-- the fan never points down (the user: real club lasers never shoot into the crowd): it sweeps sideways and
	-- tilts from level up to LASER_TILT, and each beam ends where it hits (ClubRig raycasts it every frame)
	LASER_TILT = 6, -- degrees: the fan's highest tilt above level; at the club's far walls the beams reach the ceiling
	LASER_TILT_PERIOD = 9, -- seconds: one tilt up and back to level, out of step with the sweep
	LASER_HEAD_CLEAR = 1, -- every beam point stays this far above a standing head on the surface below it
	SPIDER_ARMS = 4, -- arms of a round top's spider under it, out to the edge band
	LASER_WIDTH = 0.05, -- beam width: thin lines
	LASER_T = 0.2, -- beam transparency
	LASER_SWEEP = 20, -- degrees the fan sweeps either way of its aim
	LASER_PERIOD = 5, -- seconds: one sweep and back
	LASER_STAND = 0.3, -- stand post section, should an emitter's lens need raising to LASER_MIN_Z
	-- the laser engine's units' mounts (brief 55 items 10, 11 and 14; Build/ClubLasers): the booth's slim black bar
	-- between the speaker stacks' tops, its four lasers hung under it on hang bolts; the north glass's pendants and the
	-- west wall's and south partition's stand-off brackets take the halo's hanger and clamp values
	LASER_BAR_W = 0.3, -- the booth bar's section: across
	LASER_BAR_H = 0.3, -- and deep, its top level with the stacks' tops
	-- the bar unit (brief 51 item 48: "slim bar units with a row of lenses, in today's lasers' housing colour and
	-- finish"; brief 59 item 2: the stadium's Centre and Edge sets and ECLIPSE's Booth and Walls sets; the older sets
	-- keep the yoke unit above). The user's size (brief 59 item 2: "3.0 long x 0.6 tall"), the same in both venues: a
	-- level housing across its aim, LASER_UNIT_LENSES lenses LASER_UNIT_PITCH apart along its front face at its
	-- mid-height, each LASER_LENS across; the centre lens is the engine's (BuildNames.Rig.Lens, holding the beams' Origin
	-- and targets), its row-mates the same glass, unlit. Under the housing's centre a stem of LASER_STAND's section, on a
	-- plate HEAD_YOKE_T thick, the stem's section plus a plate's thickness either side (the yoke base's rule): the unit's
	-- mount face (a post's top flange, a bracket's or a hanger's seat). The stem's length is the mount's: on a stadium
	-- post the lens stands where today's projector's lens stands (the user: "Keep lenses at today's height"); on
	-- ECLIPSE's mounts it is HANG_BOLT_L. The finishes are today's housing's. Builders: Build/ClubLaserLayout (ECLIPSE)
	-- and studio/context/seoul_production_fixlaser.py (the stadium, reading these entries by name)
	LASER_UNIT_L = 3.0, -- the housing's length, across its aim
	LASER_UNIT_H = 0.6, -- its height
	LASER_UNIT_D = 0.9, -- its depth, along its aim
	LASER_UNIT_LENSES = 5, -- lenses along its front face
	LASER_UNIT_PITCH = 0.6, -- lens centre to lens centre
	-- haze machines (Plan.CLUB_HAZE_FLOOR, Plan.CLUB_HAZE): visible units with at most a very faint haze (default texture)
	HAZE_L = 1.4, -- body length (along its aim)
	HAZE_W = 0.8, -- body width
	HAZE_H = 0.7, -- body height
	HAZE_FOOT = 0.1, -- foot height and side
	HAZE_NOZZLE_R = 0.12, -- nozzle radius
	HAZE_NOZZLE_L = 0.3, -- nozzle length out of the front
	HAZE_RATE = 0.5, -- particles per second
	HAZE_LIFE = 12, -- seconds each lives
	HAZE_SPEED = 0.6, -- studs per second out of the nozzle
	HAZE_SIZE = 8, -- particle size: broad and soft
	HAZE_T = 0.96, -- particle transparency: a very faint haze
	-- the haze's texture: the engine's built-in smoke (an rbxasset, not an upload); the default sparkle reads as glitter
	HAZE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds",
	-- the colour wash (item 17; Club.hazeWash, Club.movingHead's beams, Build.ClubRig): one colour fills the club
	-- at a time, LightColorUv or LightColorBlue. At rest a haze over the pit glows in it and the heads open wide and
	-- dim, their light dying out above the pit floor; on bursts (ClubRig's burst signal, the lasers' too) the heads
	-- close to their ClubHead pool and open visible beams. The colour changes on phrases and drops.
	WASH_ANGLE = 100, -- degrees: a head's cone at rest, wide so its light is a soft wash, never a pool
	WASH_LEVEL = 0.5, -- a head's brightness at rest as a fraction of ClubHead's, at the set's full swell
	PAR_R = 0.35, -- a par can's radius
	PAR_L = 0.6, -- its length below the hang bolt
	WASH_LENS = 0.3, -- a lens's glow at rest away from the hot cores, as a fraction of full
	WASH_CORE_TURN = 16, -- seconds: the hot cores (two lenses across the halo at full glow) go once round it
	WASH_CORE_SHARP = 4, -- power of the hot cores' cosine falloff to their neighbours: about two lit at a time
	WASH_BPM = 120, -- the club set's nominal tempo (it is not read from the music): b2's measured drops (0.6,
	-- 16.7, 32.4, 65.2, 96.4, 160.3, 192.7 s into its 227.9 s loop) fall on multiples of
	-- about 16 s, 8 bars at 120 BPM
	WASH_BEATS = 4, -- beats a bar
	WASH_PHRASE_MIN = 16, -- bars: a burst's start changes the colour once it has held this long (the user: every 16
	-- bars at most)
	WASH_PHRASE_MAX = 16, -- bars: the colour changes after this long with no burst or drop to change it
	WASH_FADE_BARS = 2, -- bars a phrase's crossfade takes; a drop cuts at once
	BEAM_T = 0.65, -- a head beam's core transparency at its lens at a full burst: a soft shaft, not a laser,
	-- that reads as the burst's climax (Play test: 0.8 read thin)
	BEAM_GLOW_T = 0.88, -- the transparency of its glow, a second, wider beam round the core: a soft edge
	BEAM_GLOW_W = 1.8, -- the glow's width over the core's: a soft edge round the core (wider glows read as flat
	-- panels from below in the Play test); it carries HAZE_TEXTURE so its edges fade
	BEAM_CORE_W = 1.5, -- the core's width at the lens over the lens's diameter: the shaft leaves the whole bezel
	BEAM_BRIGHTNESS = 4, -- the beams' emission scale (Beam.Brightness): over the bloom threshold where they cross
	HEAD_BEAM_SOFT = 0.5, -- the head beams' level through the set's louder passages (the user: "on with the music"),
	-- a fraction of a burst's: the shafts read, a burst is plainly stronger
	HEAD_BEAM_SWELL = 0.4, -- the swell's lift (0..1 over HALO_LEVEL_LO..HI) over which the soft beams show: on the
	-- set's swell log (one 227.9 s loop) that is 72.7% of the time (the user's target about 70%)
	HAZE_WASH_DENSITY = 0.0125, -- puffs a second per square stud of plan over the pit's column: 1.5 times the Play
	-- test's baseline (16/s over its 30 x 64), the user's "in between"; each box's rate is
	-- this times its plan area (and the ring fall)
	HAZE_WASH_T = 0.9, -- a puff's transparency at full over the pit: a medium haze; additive, so the far side
	-- stays visible
	HAZE_WASH_BRIGHTNESS = 2, -- the haze's emission scale (ParticleEmitter.Brightness) at the set's full swell: brighter
	-- than the test's 1.5 but under the "stronger" 2.5, which bloomed the LED wall to white
	HAZE_RINGS = 2, -- rings of thinner haze round the pit's column, so it thins past the rim with no edge (the
	-- user: "diffuse more naturally past the dance floor"), each HAZE_SIZE wide
	HAZE_RING_FALL = 0.5, -- each ring's density and opacity as a fraction of the one inside it
	HAZE_MIST_DENSITY = 0.0015, -- the white mist's puffs a second per square stud over the rest of the club (the user:
	-- "a subtle constant moving white haze"): about 150 alive over its ~11,000 square studs
	HAZE_MIST_T = 0.96, -- a mist puff's transparency: subtle, so tables, the bar, the doors and the pucks read
	HAZE_MIST_BRIGHTNESS = 0.5, -- the mist's emission scale: a faint self-lit white, steady (it never follows the music)
	HAZE_WASH_BURST = 0.5, -- a full burst lifts the haze's Brightness and puff rate by this fraction, so the burst is
	-- the climax (Play test: without it the burst read fainter than the rest; at 1 the DJ's
	-- LED wall washed to white; the user chose 0.5)
	BEAM_CAP = 2, -- a head shaft widens with its cone only up to this many straight-down shafts' lengths
	-- (BEAM_REF_LEN), then stops widening and thins with its length (Play test: long VIP-sweep
	-- shafts read as flat panels from below)
	BEAM_FADE_STEPS = 50, -- a shaft's level is kept in this many steps, so its transparency sequences are rebuilt only
	-- when it moves a step, not every frame
	HAZE_WASH_DRIFT = 0.3, -- studs per second a puff drifts
	HAZE_WASH_SPIN = 6, -- degrees per second a puff turns at most, either way, so the texture never reads as a tile
	HAZE_WASH_FADE = 0.25, -- fraction of a puff's life it fades in over, and out over at its end
	-- thin LED lines (pit nosings, the door frame, the north glass) and the door face
	LEAK_H = 0.05, -- the violet strip under the flush door: as high as the gap under a door
	PLAQUE_H = 0.6, -- the ECLIPSE plaque's height (its width is the plan's CLUB_DOOR_PLAQUE)
	PLAQUE_Z = 5, -- plaque centre above the floor: at eye height
	PLAQUE_T = 0.1, -- plaque thickness
	PLAQUE_STANDOFF = 0.15, -- plaque off the wall: its halo glows on the wall behind it
	PLAQUE_HALO = 0.1, -- halo strip beyond the plaque's edges
	PLAQUE_TEXT = 0.32, -- "ECLIPSE" text height on the plaque
	GLASS_LINE_CHASE = 1.5, -- seconds a chase takes to run along the north glass's lines
	-- furniture families (phase 5c1, first in ECLIPSE; Furniture.stool, booster, highTop; Fitout.ledge,
	-- ledgeRing, loungeBanquette, tableTop, counterTable, barCounter, underBar; the booth's A11 options)
	-- cushions (A5): a body under a separate top panel, a welt band round the seam, tufting buttons
	PANEL_T = 0.1, -- a cushion's top panel thickness, over its body
	WELT_D = 0.04, -- welt band proud of the cushion's sides
	WELT_H = 0.08, -- welt band height, centred on the seam under the top panel
	TUFT_R = 0.07, -- tufting button radius
	TUFT_D = 0.05, -- button proud of its cushion's face
	TUFT_PITCH = 1.2, -- tufting grid spacing (target; the buttons fill the face evenly)
	BACK_PAD_T = 0.3, -- tufted pad on a booth back's inner face, from the seat to the cap rail
	CAP_RAIL_T = 0.15, -- a booth back's cap rail thickness
	CAP_OVER = 0.08, -- cap rail beyond the back's faces
	THROW = 0.9, -- throw cushion side
	THROW_T = 0.25, -- throw cushion thickness; it leans back on the back cushion by atan(THROW_T / THROW)
	-- stools (A15): kind "bar" (round, a turned post on a disc base) and kind "counter" (square, four legs)
	STOOL_CUSHION_H = 0.35, -- seat cushion height, top panel included
	STOOL_PAN_T = 0.12, -- seat pan under the cushion
	STOOL_PAN_INSET = 0.1, -- pan in from the cushion's edge
	SWIVEL_R = 0.45, -- swivel plate radius under the pan
	SWIVEL_T = 0.1, -- swivel plate thickness; its bearing ring under it is as thick and half as wide
	STOOL_POST_R = 0.2, -- turned post radius at its top; it widens to STOOL_POST_FOOT_R at the base
	STOOL_POST_FOOT_R = 0.3,
	STOOL_POST_SEGS = 3, -- straight turned sections from the foot to the top, each narrower
	COLLAR_H = 0.12, -- brass collar height (posts, pedestals)
	COLLAR_D = 0.05, -- collar proud of its post
	FOOTRING_IN = 0.25, -- footring centre line in from the seat's (or top's) edge: the toes reach it
	FOOTRING_R = 0.06, -- footring tube radius
	FOOTRING_SEGS = 16, -- straight tubes round a footring
	FOOTRING_SPOKES = 4, -- spokes from the post to the ring
	SABOT_H = 0.06, -- brass sabot (foot cap) height under a leg or a base disc (A4)
	SABOT_R = 0.12, -- a disc base's sabot radius
	SABOTS = 4, -- sabots under a disc base, evenly round it
	SABOT_SET = 0.15, -- sabot centre in from the disc's edge
	STOOL_BACK_H = 1.4, -- optional backrest's top above the seat
	STOOL_BACK_T = 0.25, -- backrest pad thickness
	STOOL_BACK_POST = 0.12, -- backrest post section
	STOOL_LEG = 0.22, -- counter stool leg section at the top; at the foot it is STOOL_LEG_FOOT
	STOOL_LEG_FOOT = 0.16,
	STOOL_LEG_INSET = 0.15, -- leg top in from the seat's corner, each way
	STOOL_SPLAY = 0.2, -- leg foot out beyond its top, each way
	STOOL_APRON_H = 0.25, -- apron rail height under a square seat
	STRETCHER = 0.12, -- stretcher (footrest) section between the legs
	TENON = 0.06, -- through-tenon end proud of a leg's face (A3, where there is wood)
	WEDGE_W = 0.03, -- the wedge across a tenon end
	BOOSTER_H = 0.6, -- child booster seat: its seat above the chair seat it stands on
	BOOSTER_W = 1.6, -- booster width and depth
	BOOSTER_BACK_H = 1.1, -- booster back top above its seat
	BOOSTER_ARM_H = 0.5, -- booster side rails above its seat
	BOOSTER_T = 0.12, -- booster frame board thickness
	-- table tops (A7): an edge band under a darker border, a brass inlay line, the field; pedestals and bases
	TOP_EDGE_IN = 0.1, -- edge band (the profile's lower half) in from the top's edge
	TOP_BORDER = 0.25, -- darker border width round the field
	INLAY_W = 0.05, -- brass inlay line width
	TABLE_LEG = 0.3, -- counter table leg section
	TABLE_LEG_STEP = 4, -- counter table legs about this far apart along it
	APRON_H = 0.3, -- counter table apron height under the top
	SPIDER_T = 0.12, -- the plate under a round top, on its pedestal
	-- leaning ledges and the column rings
	LEDGE_T = 0.25, -- ledge top board thickness
	LEDGE_EDGE = 0.12, -- edge band along a ledge's front, the board's lower half set back by it
	LEDGE_STEP = 4, -- ledge supports about this far apart (at least one at each end)
	LEDGE_POST = 0.25, -- a free-standing ledge's post section (on the pit rail)
	BRACKET_T = 0.1, -- wall bracket plate and arm thickness
	CAP_L = 0.1, -- a foot rail's end cap length
	RING_SEG = 2, -- a column ring's segments about this long round its outer edge
	RING_BRACKETS = 8, -- brackets from the column under each ring
	-- lounge banquettes and sofas
	BANQUETTE_BACK_FRAME = 0.5, -- the back frame's depth behind the back cushions
	CUSHION_TOP_GAP = 0.2, -- back cushion top below the back frame's top
	SHELF_OVER = 0.15, -- the banquette's top shelf beyond the back frame's front and ends
	-- bar front (C2) and under-bar (C3)
	BAR_OVERHANG = 0.4, -- bar top beyond the front face
	BUMPER_R = 0.18, -- padded leather bumper rail along the top's front edge
	FLUTE_R = 0.1, -- fluted front: reed radius, half proud of the face
	FLUTE_PITCH = 0.4, -- reed spacing (target; the reeds fill the front evenly)
	KICK_PLATE_H = 0.6, -- brass kick plate height at the front's foot
	UNDERBAR_CLEAR = 1, -- the under-bar work deck below the bar top's underside
	SPEED_RAIL_H = 0.7, -- speed rail's bottom below the work deck
	SPEED_RAIL_T = 0.06, -- speed rail sheet thickness
	SPEED_BOTTLES = 4, -- bottles in each station's speed rail
	WELL_D = 0.6, -- ice well depth into the work deck's station
	MAT_T = 0.05, -- bar mat thickness
	MAT_RIBS = 3, -- ribs along a bar mat
	JIGGER_R = 0.08, -- jigger cup radius; two cups end to end
	JIGGER_H = 0.12,
	GARNISH_CELLS = 4, -- compartments in a garnish tray
	WASHER_H = 1.4, -- glass washer height under the work deck
	TOWER_R = 0.15, -- beer tower column radius
	TOWER_H = 1.2, -- column height over its drip tray
	TAPS = 3, -- taps on the tower's head
	TAP_PITCH = 0.4, -- between taps
	TAP_HANDLE_H = 0.5, -- tap handle height (generic, unbranded)
	TAP_HANDLE_W = 0.1,
	DRIP_T = 0.06, -- drip tray thickness
	RACK_T = 0.08, -- glass rack (a black grid tray) thickness
	RACK_GLASSES = 6, -- tumblers upside down on each rack
	-- bottles, glasses and bottle service (Props)
	FLUTE_GLASS_R = 0.09, -- champagne flute bowl radius
	FLUTE_GLASS_H = 0.4, -- bowl height
	FLUTE_STEM_H = 0.3, -- stem height over its foot
	FLUTE_STEM_R = 0.025,
	FLUTE_FOOT_R = 0.11,
	FLUTE_FOOT_T = 0.03,
	FLUTES = 4, -- flutes in a booth's glass set
	CHAMP_R = 0.2, -- champagne bottle body radius
	CHAMP_H = 0.8, -- body height
	CHAMP_SHOULDER_H = 0.15, -- shoulder (a narrower step) height
	CHAMP_FOIL_H = 0.15, -- foil capsule over the neck's top
	SPARKLER_L = 0.35, -- sparkler stick above the bottle's neck
	SPARKLER_R = 0.02,
	SPARK_R = 0.06, -- the sparkler's bright tip
	BUCKET_R = 0.45, -- ice bucket radius
	BUCKET_H = 0.8, -- bucket height
	BUCKET_BOTTLES = 2, -- bottles in the ice
	TRAY_RIM = 0.05, -- presenter tray's brass rim, proud of the tray's edge and top
	TRAY_L = 2.6, -- presenter tray size
	TRAY_W = 1.6,
	TEALIGHT_R = 0.15, -- tea-light holder radius
	TEALIGHT_H = 0.2, -- holder height
	FLAME_R = 0.03, -- the LED flame
	FLAME_H = 0.08,
	CORDLESS_R = 0.18, -- cordless table lamp: base and shade radius
	CORDLESS_H = 0.9, -- lamp height
	CORDLESS_SHADE_H = 0.25,
	CORDLESS_STEM_R = 0.04,
	SPIRIT_W = 0.32, -- square spirit bottle body side
	SPIRIT_H = 0.75, -- its body height
	CAP_H = 0.1, -- a bottle's cap
	-- VIP and the vestibule
	CHAMPAGNE_CELL = 1.6, -- champagne wall cell width (target; the cells fill the wall evenly)
	CHAMPAGNE_ROWS = 4, -- shelves of cells, WALL_SHELF_STEP apart
	LECTERN_RISE = 0.3, -- a lectern's top rises this much from the host's edge to the far edge
	LECTERN_LIP = 0.08, -- the lip along the top's low edge
	LAMP_ARM = 0.6, -- banker's lamp arm length over the top
	TABLET_W = 0.8, -- tablet on a lectern
	TABLET_D = 0.55,
	TABLET_T = 0.04,
	DOOR_PULL_R = 0.05, -- door pull bar radius
	DOOR_PULL_L = 2.4, -- pull bar length
	DOOR_PULL_SET = 0.25, -- pull bar out from the leaf on its standoffs
	DOOR_PULL_IN = 0.8, -- pull bar in from the leaf's edge
	KICK_PLATE_DOOR = 0.8, -- a door's brass kick plate height
	COAT_RAIL_Z = 7, -- coat rail above the floor: long coats clear the counter's back
	COAT_RAIL_R = 0.06,
	HANGERS = 9, -- hangers along the coat rail
	COAT_EVERY = 2, -- every second hanger carries a coat
	COAT_W = 1.2, -- coat across its shoulders
	COAT_T = 0.35, -- coat thickness
	COAT_L = 3, -- coat length below the hanger
	HANGER_W = 1, -- hanger bar width
	HANGER_HOOK = 0.25, -- hook height above the bar
	TICKETS = 5, -- ticket stubs in the stack
	TICKET_W = 0.3,
	TICKET_L = 0.5,
	TICKET_T = 0.02,
	JAR_R = 0.2, -- tip jar
	JAR_H = 0.45,
	READER_W = 0.35, -- card reader
	READER_D = 0.6,
	READER_H = 0.12,
	PHOTO_TEXT = 1.6, -- the photo wall's ECLIPSE text height
	PHOTO_MARK_SET = 4, -- the floor mark out from the photo wall
	PHOTO_MARK = 1.2, -- floor mark side
	MARK_T = 0.03, -- floor mark thickness (as a rug layer)
	ACOUSTIC_PANEL = 2, -- acoustic panel side (target; the panels fill each run evenly)
	ACOUSTIC_GAP = 0.15, -- between panels
	ACOUSTIC_D = 0.25, -- a panel's depth off the wall; every other one stands twice as deep
	ACOUSTIC_TOP = 13, -- top of the panels above the floor: below the rig and the ceiling
	MIRROR_T = 0.1, -- mirror panel thickness inside the glass
	MIRROR_EVERY = 2, -- a mirror in every second lounge bay from the first: each sofa group keeps a clear bay to the city
	-- temporary slice bounds
	BOUND_T = 0.5, -- invisible bound wall thickness
	SPAWN = 6, -- spawn pad side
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
Kit.Light.TablePuck = {
	class = "PointLight",
	Color = Kit.LightColorLed,
	Brightness = 2.5,
	Range = Kit.Detail.PUCK_REACH * (Plan.COUNTER_Z + Kit.Detail.PUCK_H / 2),
	Shadows = false,
}
-- Low tables (the banquettes' cocktail tables, the sunken lounge's coffee tables), the top: a PointLight, its Range
-- PUCK_REACH of its height over the floor: most of the top round the puck, the floor not at all. Brightness as
-- TablePuck's.
Kit.Light.TablePuckLow = {
	class = "PointLight",
	Color = Kit.LightColorLed,
	Brightness = Kit.Light.TablePuck.Brightness,
	Range = Kit.Detail.PUCK_REACH * (Plan.LOUNGE_TABLE_H + Kit.Detail.PUCK_H / 2),
	Shadows = false,
}
-- Low tables, everything above the top: a SpotLight shining up (a Kit.cylinder's axis is its local X, so its Right
-- face looks up). Angle 150: its edge rises 15 degrees over the horizontal, so it reaches hands and glasses just
-- over the top and every face round the table, and never turns down to the top or the floor. Range an avatar's
-- height: the seated guests' faces get its faint end; the ceiling is far out of it. Below the top light's
-- Brightness: faces faintly.
Kit.Light.TablePuckUp = {
	class = "SpotLight",
	Face = Enum.NormalId.Right,
	Color = Kit.LightColorLed,
	Brightness = 1.5,
	Range = Plan.AVATAR_H,
	Angle = 150,
	Shadows = false,
}
-- A moving head's swing: the farthest any part of its tilting head reaches from the tilt axis, across the axis
-- (the bezel's rim under the snout, the lens's rim under the bezel, the body's back corner over its fins).
do
	local d = Kit.Detail
	local belowAxis = d.HEAD_BODY_H / 2 + d.HEAD_SNOUT_H
	d.HEAD_SWING = math.max(
		math.sqrt((d.HEAD_SNOUT_R + d.HEAD_BEZEL) ^ 2 + belowAxis ^ 2),
		math.sqrt(d.HEAD_LENS_R ^ 2 + (belowAxis + d.HEAD_LENS_T) ^ 2),
		math.sqrt((d.HEAD_BODY_D / 2) ^ 2 + (d.HEAD_BODY_H / 2 + d.HEAD_FIN_H) ^ 2)
	)
	-- A moving head's hang: from the underside it hangs from to its lowest point at any tilt, stacked as
	-- Club.movingHead builds it (the clamp's bottom plate, the bolt, the base, the pan bearing, the yoke's
	-- crossbar, its arm down to the tilt axis, the swing).
	d.HEAD_HANG = d.CLAMP_T
		+ d.HANG_BOLT_L
		+ d.HEAD_BASE_H
		+ d.HEAD_BEARING_H
		+ d.HEAD_YOKE_T
		+ d.HEAD_ARM_H
		- d.HEAD_ARM_W / 2
		+ d.HEAD_SWING
	-- The halo's underside: the heads hung from it swing down to CLUB_RIG_MIN_Z plus HALO_LIFT, no lower.
	d.HALO_Z = Plan.CLUB_RIG_MIN_Z + d.HEAD_HANG + d.HALO_LIFT
	-- The halo's top (its clamps' top plates over the band): it stays HALO_CEIL_CLEAR under the corona's plane
	-- (a diffuser under the ceiling).
	d.HALO_TOP = d.HALO_Z + d.HALO_D + d.CLAMP_T
	assert(
		Plan.Z_LOWER_CEIL - d.DIFFUSER_T - d.HALO_TOP >= d.HALO_CEIL_CLEAR,
		"Kit: the halo's top is within HALO_CEIL_CLEAR of the corona's plane"
	)
	-- A line-array cabinet's height: an array's bumper tops out level with the halo's underside (HALO_Z), so
	-- the rig reads as one plane, and the array (bumper, cabinets, and the last cabinet's front edge dropping
	-- as it turns down) fills the band from there to the rig's lowest point over a walkable floor.
	local lastTurn = math.rad(d.ARRAY_TILT + (d.ARRAY_CABS - 1) * d.ARRAY_SPLAY)
	d.ARRAY_CAB_H = (d.HALO_Z - Plan.CLUB_RIG_MIN_Z - d.ARRAY_BUMPER_T - d.ARRAY_CAB_D * math.sin(lastTurn))
		/ d.ARRAY_CABS
end
-- The plaque's text is as sharp as the wordmark's.
Kit.Detail.PLAQUE_PPS = Kit.Detail.WORDMARK_PPS
-- The seconds the lasers' fan (and the heads' burst opening) fades out over after a burst ends: half the motion's
-- smoothing (the user: 0.75 s, so the lasers show about 32% of the set at the same burst rate); never under the floor's
-- gap (1 / FLASH_CALM_RATE), so it never reads as a flash.
Kit.Detail.LASER_FADE = Kit.Detail.MOTION_SMOOTH / 2
assert(
	Kit.Detail.LASER_FADE >= 1 / Kit.Detail.FLASH_CALM_RATE,
	"Kit: LASER_FADE is shorter than the floor's gap (1 / FLASH_CALM_RATE)"
)
-- The lasers' design floor: a standing head on a counter-height top on the VIP ledge (players climb; the
-- highest standable surface in the club, level with the DJ console on its plinth), plus the head clearance.
-- Every emitter's lens stands at or above it; the per-beam gate samples the real surfaces.
Kit.Detail.LASER_MIN_Z = Plan.VIP_RISE + Plan.COUNTER_Z + Plan.AVATAR_H + Kit.Detail.LASER_HEAD_CLEAR
-- The fan's lowest tilt (degrees above level): from the DJ stacks' tops (the lasers stand on them), a beam
-- reaches the ceiling before it passes the vestibule's east wall, so it never runs over the club's 10-high
-- climbable tops near the west wall (the vestibule's parked inner door, the service back-bar), where a head
-- would rise to a lower beam (the per-beam gate found them).
Kit.Detail.LASER_RISE = math.deg(
	math.atan2(Plan.Z_LOWER_CEIL - Plan.DJ_PLINTH - Plan.SPEAKER_H, Plan.CLUB_LASERS[1][1] - Plan.VESTIBULE[3])
)
-- A beam's longest reach: the diagonal of the club's box (west wall to the east glass, partition to the north
-- glass, floor to ceiling), so a ray that hits nothing still ends inside the club.
Kit.Detail.LASER_MAX_REACH = Vector3.new(
	Plan.PLATE - Plan.GLASS_IN - Plan.INT_X - Plan.INT_WALL,
	Plan.PLATE - Plan.GLASS_IN - Plan.PARTITION_Y - Plan.PARTITION_T,
	Plan.Z_LOWER_CEIL - Plan.Z_LOWER
).Magnitude
-- A wall laser's bar unit stands Plan.CLUB_LASER_STANDOFF off its wall from its lens's centre (Build/ClubLasers puts
-- the lens there): its depth behind the lens (half the lens and the housing) leaves its back clear of the deeper
-- acoustic panels (twice ACOUSTIC_D) on the west wall, so a bracket holds it just off them.
assert(
	Plan.CLUB_LASER_STANDOFF - Kit.Detail.LASER_UNIT_D - Kit.Detail.CLUB_LINE / 2 > 2 * Kit.Detail.ACOUSTIC_D,
	"Kit: a wall laser's back reaches the acoustic panels (Plan.CLUB_LASER_STANDOFF)"
)
-- The colour wash (item 17). A head's reach at rest: its light dies out at the pit floor (straight down from the
-- rig's lowest point), so it rims heads and shoulders from above and leaves the floor dark.
Kit.Detail.WASH_RANGE = Plan.CLUB_RIG_MIN_Z - (Plan.Z_LOWER - Plan.PIT_DEPTH)
-- A beam's visible end: it fades out this far over the floor it aims at (ClubRig takes the pit's or the VIP
-- ledge's), a standing head plus the laser rule's clearance, so no shaft reaches eye level.
Kit.Detail.BEAM_HEAD_CLEAR = Plan.AVATAR_H + Kit.Detail.LASER_HEAD_CLEAR
-- The bar unit's lenses: an odd row, so one stands at the centre; a web between each lens and the next; the row and
-- each lens inside the housing's front face.
do
	local d = Kit.Detail
	assert(d.LASER_UNIT_LENSES % 2 == 1, "Kit: LASER_UNIT_LENSES is even, with no centre lens")
	assert(d.LASER_UNIT_PITCH > d.LASER_LENS, "Kit: LASER_UNIT_PITCH leaves no web between the lenses")
	assert(
		(d.LASER_UNIT_LENSES - 1) * d.LASER_UNIT_PITCH + d.LASER_LENS < d.LASER_UNIT_L,
		"Kit: the bar unit's lenses run past its housing's ends"
	)
	assert(d.LASER_LENS < d.LASER_UNIT_H, "Kit: a bar unit's lens is taller than its housing")
end
-- The haze column over the pit (the user: "it should encompass the entire dance floor"): its puffs' centres from
-- half a puff over the pit floor up to the halo's underside, and (Build) half a puff in from the pit's rim, so the
-- puffs fill the pit rim to rim and floor to halo and the dancers stand in it, not under it.
Kit.Detail.HAZE_WASH_LO = Plan.Z_LOWER - Plan.PIT_DEPTH + Kit.Detail.HAZE_SIZE / 2
-- A par can (item 17) hangs well within a head's hang, so it stays above CLUB_RIG_MIN_Z.
assert(
	Kit.Detail.CLAMP_T + Kit.Detail.HANG_BOLT_L + Kit.Detail.PAR_L + 2 * Kit.Detail.HEAD_LENS_T <= Kit.Detail.HEAD_HANG,
	"Kit: a par can hangs lower than a moving head"
)
-- A straight-down shaft's length: from the rig's lowest point to its end plane over the pit floor (BEAM_HEAD_CLEAR).
Kit.Detail.BEAM_REF_LEN = Plan.CLUB_RIG_MIN_Z - (Plan.Z_LOWER - Plan.PIT_DEPTH + Kit.Detail.BEAM_HEAD_CLEAR)
-- The length past which a shaft stops widening and thins (BEAM_CAP straight-down shafts).
Kit.Detail.BEAM_CAP_LEN = Kit.Detail.BEAM_CAP * Kit.Detail.BEAM_REF_LEN
-- The soft head beams ease in and out over the motion's smoothing (MOTION_SMOOTH), never under a flash gap.
Kit.Detail.HEAD_BEAM_EASE = Kit.Detail.MOTION_SMOOTH
assert(
	Kit.Detail.HEAD_BEAM_EASE >= 1 / Kit.Detail.FLASH_CALM_RATE,
	"Kit: HEAD_BEAM_EASE is shorter than the floor's gap (1 / FLASH_CALM_RATE)"
)
Kit.Detail.HAZE_WASH_HI = Kit.Detail.HALO_Z
assert(Kit.Detail.HAZE_WASH_HI > Kit.Detail.HAZE_WASH_LO, "Kit: the wash's haze band is empty")
-- A bar's seconds at the nominal tempo (60 seconds a minute); the phrase bounds and the crossfade are bars of it.
Kit.Detail.WASH_BAR = Kit.Detail.WASH_BEATS * 60 / Kit.Detail.WASH_BPM
-- The crossfade never reads as a flash: it is longer than a flash gap.
assert(
	Kit.Detail.WASH_FADE_BARS * Kit.Detail.WASH_BAR >= 1 / Kit.Detail.FLASH_CALM_RATE,
	"Kit: the wash's crossfade is shorter than the floor's gap (1 / FLASH_CALM_RATE)"
)
-- The lounge's back top: as UMBRA's club chairs, below a seated chin.
Kit.Detail.LOUNGE_BACK_H = Kit.Detail.CLUB_BACK_H
-- A ledge's foot rail: as round as the bar foot rail is square.
Kit.Detail.LEDGE_RAIL_R = Kit.Detail.FOOT_RAIL / 2
-- The speed rail: as deep as a bottle is wide, with a seam either side.
Kit.Detail.SPEED_RAIL_D = 2 * Kit.Detail.BOTTLE_R + 2 * Kit.Detail.SEAM_W
-- Joints (phase 5j: Kit.Joint, Kit.run and studio/gates/joints.luau). The largest end gap, step past a
-- face or offset between centre lines that a joint may leave, in studs: a tenth of the thinnest built
-- lines (SEAM_W, CLUB_LINE), so no gap the eye can find at arm's length passes, while the float error of
-- plan arithmetic (about a millionth of a stud) never fails. The planner's "right angle" and "straight on"
-- snaps derive from it and the member's own width (the turn at which the misfit across the width reaches
-- it), so no angle threshold is kept.
Kit.Detail.JOINT_TOL = Kit.Detail.SEAM_W / 10
-- A part is a linear member when it is at least this many times as long as its section's larger side (a
-- bar: rails, strips, nosings, mullions, trims), or stands upright at least this many times as tall as it
-- is thick (a panel: glass, dividers, walls). Four: the members the rule is for are ten or more (a 0.3
-- glass or rail on runs of several studs, a 0.1 strip); the stocky pieces it must leave alone (cubes,
-- plinths, cushions, blocks, posts' feet) are under three.
Kit.Detail.JOINT_ASPECT = 4
-- Two linear members of one finish are one family when each side of their sections agrees within this
-- fraction of the larger: a quarter, so a trim built slightly off its size still has to meet its run,
-- while a rail and a cap of the same metal (a third or less of each other) are told apart.
Kit.Detail.JOINT_SECTION = 1 / 4
-- The search radius round each member's end, in studs: the largest miss the gate looks for, one wall's
-- thickness (INT_WALL, the thickest linear member): an end set on the wrong face of its partner, or
-- short by a frame or a reveal. Ends farther apart are designed openings (the narrowest door, LIFT_DOOR,
-- is wider than twice it).
Kit.Detail.JOINT_REACH = Plan.INT_WALL
assert(2 * Kit.Detail.JOINT_REACH < Plan.LIFT_DOOR, "Kit: JOINT_REACH would pair the ends either side of a door")
-- Coplanar overlap (z-fighting; the user's brief 08 item 26): two parts' faces facing the same way, in one plane
-- within this many studs and overlapping in area, flicker. The joint tolerance: a face set off another by less than
-- the joints gate's largest step is one plane to the eye and to the depth buffer at room distances.
Kit.Detail.COPLANAR_TOL = Kit.Detail.JOINT_TOL
-- The one offset that keeps two faces out of one plane: a decorative piece (inlay, welt, wear panel, ring of a top)
-- stands this far proud of, or sits this far back from, the face it lies on, and one member of a joint that would
-- share a face with another stops this far short of it. Twice COPLANAR_TOL, so past the check with room to spare;
-- still flush to the eye.
Kit.Detail.COPLANAR_SET = 2 * Kit.Detail.COPLANAR_TOL
-- each ring of a top this much below the next ring in, an inlay or wear panel this much proud: flush to the eye,
-- never coplanar
Kit.Detail.INLAY_STEP = Kit.Detail.COPLANAR_SET

-- ======== phase 5c3, Build/Dining: its Kit.Detail, Kit.Light and Kit.Motion entries (Kit.X.NAME = value) ========
-- (section start)
-- Main-floor dining (Build.Dining): its finish roles, each an existing Palette entry (one, DiningWear, an entry's
-- material in another's colour, as ShaftCore and Onggi compose), and its sizes, each with its reason, derived where
-- it relates to an existing value.
-- Korean modern chairs', boosters' and counter stools' frames (item 7: slim walnut frames)
Kit.Finish.DiningFrame = Kit.Palette.Walnut
-- welts and piping on the oatmeal: a leather welt in the walnut frames' warm tone
Kit.Finish.DiningPiping = Kit.Palette.CognacLeather
Kit.Finish.DiningTrim = Kit.Palette.Brass -- sabots, footrings, inlays, pulls, foot rails, bezels, nosings
Kit.Finish.DiningJoinery = Kit.Palette.Oak -- A3 through-tenon ends on the walnut frames
-- A6 sit-zones: the linen a shade darker and greyer where it is sat on (the board-formed concrete's colour in the
-- seat's Fabric)
Kit.Finish.DiningWear = { Kit.Palette.OatmealLinen[1], Kit.Palette.Concrete[2] }
Kit.Finish.DiningTop = Kit.Palette.BlackStone -- grill table tops (README section 11: a dark stone top)
Kit.Finish.DiningSteel = Kit.Palette.Stainless -- water pitchers
-- every grill's well plate: a dark charcoal steel a shade over the cabinet's Hood black, so the well still reads as
-- metal (the user, brief 22 item 24; Kit.Finish.LiftDoorDark is the dark Metal precedent)
Kit.Finish.GrillWell = { M.Metal, rgb(48, 48, 50) }
Kit.Finish.DiningShadow = Kit.Palette.Hood -- gas cabinets, the platform's recessed kick, the POS screen's body
-- built-in booth and banquette benches and shelves, the platform's deck and risers (README section 12: built-in oak)
Kit.Finish.DiningBench = Kit.Palette.Oak
-- service stations (item 8: walnut), window ledges, sobans, byeongpung frames
Kit.Finish.DiningWood = Kit.Palette.Walnut
Kit.Finish.DiningPanel = Kit.Finish.Upholstery -- the byeongpung's painted panels: the cream fabric, opaque
Kit.Finish.DiningScreen = Kit.Palette.Glow -- the POS display: the low-value glow, recessed in its bezel
Kit.Finish.DiningStem = Kit.Palette.Greens -- the bud vases' stems: colour from plants (section 7)
Kit.Finish.DiningBloom = Kit.Palette.Ceramic -- their single white blooms
do
	local d = Kit.Detail
	-- benches (Fitout.loungeBanquette): booths and the glass banquettes
	d.DINING_BENCH_BACK_D = Plan.BANQUETTE_DEPTH - (Plan.CLUB_BANQUETTE_D - Plan.CLUB_BANQUETTE_BACK) -- a bench's back,
	-- frame and cushion, so its seat is as deep as ECLIPSE's banquette seats
	d.DINING_BANQUETTE_BACK_H = Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T -- a glass banquette's back and its shelf: level with
	-- the table tops, so the view over it stays open (a booth's back is BOOTH_BACK_H)
	-- the floor-seating platform (G4, A16)
	d.DINING_PLATFORM_RISE = Plan.STAIR_RISER -- its top over the floor: one stair riser, as 5c2's west platform
	-- (WEST_PLATFORM_RISE)
	-- the walnut service stations (item 8)
	d.STATION_H = Plan.COUNTER_Z -- a station's top: a server's standing work top (SIDEBOARD_H is a private room's,
	-- at table height)
	d.STATION_DOORS = Plan.STATION_L / Plan.SEAT_PITCH -- its doors: one per place setting's length of it
	d.STATION_DRAWERS = 2 * d.STATION_DOORS -- its drawers over them, two a door: cutlery, spoons and chopsticks,
	-- napkins, menus
	d.GALLERY_H = 0.3 -- the gallery rail round its top's back and ends: keeps plates and pitchers on
	d.GALLERY_T = d.STRETCHER -- its section: a stretcher's
	d.GALLERY_RETURN = Plan.STATION_D / 2 -- its end returns: half the top's depth, so the front stays open
	d.STATION_ITEMS = 7 -- pieces along its top: the POS, two plate stacks, a bowl stack, two pitchers, a
	-- utensil box
	d.STATION_CUPS = 2 -- water cups in front of each pitcher
	d.PITCHER_R = 0.22 -- a water pitcher's radius
	d.PITCHER_H = 0.5 -- its height
	d.PITCHER_HANDLE = 0.06 -- its handle's section
	d.PITCHER_SPOUT = 0.12 -- its spout's reach past the rim
	d.POS_BASE_R = 0.2 -- the POS screen's stand: its base's radius
	d.POS_STEM_H = 0.25 -- its stem's height
	d.POS_W = 0.6 -- the screen's width
	d.POS_H = 0.4 -- its height
	d.POS_T = 0.05 -- its thickness
	d.POS_TILT = 20 -- degrees it leans back from upright, toward the server
	d.POS_BEZEL = 0.03 -- the screen's bezel round its display
	-- the 2-tops' bud vases (B10)
	d.VASE_R = 0.1 -- a bud vase's radius
	d.VASE_H = 0.25 -- its body's height
	d.VASE_NECK_R = 0.05 -- its neck's radius
	d.VASE_NECK_H = 0.08 -- its neck's height
	d.STEM_W = 0.02 -- the stem's section
	d.STEM_H = 0.4 -- its height over the neck
	d.BLOOM_R = 0.06 -- the bloom's radius
	d.BLOOM_H = 0.05 -- its height
	-- the table numbers' digits (L2), on the number plate's faces
	d.TABLE_NUMBER_TEXT = 0.15 -- the digits' height: under the number plate's (NUMBER_PLATE_H), a margin round them
end
-- grill smoke (item 8; Furniture.grill's motion, run by the client motion script): faint puffs off the embers that rise
-- into the hood and die at its rim
Kit.Motion.SmokeTag = "AmbientSmoke" -- grill smoke ParticleEmitters
Kit.Motion.SmokeRate = 3 -- puffs a second off a grill
Kit.Motion.SmokeSpeed = 1.5 -- studs a second they rise: a slow drift into the hood's draught
Kit.Motion.SmokeLife = (Plan.HOOD_Z[1] - Plan.TABLE_TOP_Z - Plan.TABLE_TOP_T) / Kit.Motion.SmokeSpeed -- seconds each
-- puff lives: it rises from the top to the hood's rim
Kit.Motion.SmokeSize = 0.8 -- a puff's size
Kit.Motion.SmokeTransparency = 0.9 -- fainter than the stone pots' steam
-- grill embers (brief 22 item 20; the client motion script's Ember effect: every FlickerTag part named EmberName, the
-- grill tables' and the communal trench's). Lit while anyone sits at the grill's table, and always near the player
-- where the ember has no table (the trench); a calm steady glow at EmberColor otherwise and with reduce motion on.
Kit.Motion.EmberName = "Ember" -- the name that marks a grill's ember bed among the FlickerTag parts
Kit.Motion.SeatedAttribute = "SizzleAt" -- the attribute Furniture.seatResponse sets on a grill table's model: its
-- Seats are the ones whose occupancy lights the grill
Kit.Motion.EmberColor = Kit.Palette.Ember[2] -- an ember bed's rest colour: the script sets it, so an ember built
-- with an older Palette glows the same
Kit.Motion.EmberDriftColor = Color3.fromRGB(228, 96, 34) -- the hotter orange a lit ember drifts toward
Kit.Motion.EmberDriftRate = 0.4 -- noise steps a second of the colour's drift: slow, under FlickerRate
Kit.Motion.EmberLightRate = 3 -- noise steps a second of the EmberLight's flicker: half FlickerRate
Kit.Motion.EmberLightDip = 0.12 -- a lit ember's light falls by this share of its rest brightness at most:
-- fainter than FlickerMin's dip
Kit.Motion.EmberEase = 1.5 -- seconds an ember takes to go from calm to lit and back
Kit.Motion.EmberSparkRate = 2 -- sparks a second off one grill: sparse
Kit.Motion.EmberSparkSpeed = 0.4 -- studs a second they rise
Kit.Motion.EmberSparkLife = (Kit.Detail.EMBER_PIT - Kit.Detail.GRATE_DROP) / Kit.Motion.EmberSparkSpeed -- seconds each
-- lives: it rises no further than the grate's top (from the bed's
-- surface), fading out over the second half
Kit.Motion.EmberSparkSize = 0.09 -- a spark's size: a fleck
Kit.Motion.EmberSparkColor = Color3.fromRGB(255, 222, 130) -- a spark's glow: pale, to read against the ember bed
Kit.Motion.EmberSparkSpread = 25 -- degrees a spark's course strays from straight up
-- (section end: Build/Dining)
-- ======================================================================================================

-- ======== phase 5c3, Build/Hall: its Kit.Detail, Kit.Light and Kit.Motion entries (Kit.X.NAME = value) ========
-- (section start)
-- The hall, host side and lounge (Build/Hall; docs/detail-notes/5c3/extras.md). Heights are above the main floor
-- unless named otherwise. Entries of 5c2's block below (MIRROR_FRAME_W, FRAME_D, VITRINE_*) are read at build time.
-- the main floor's wall datum: one board band over the door heads; the hall's hanji field and wine wall, the core's
-- panelling and the columns' upper cladding band all stop at it
Kit.Detail.WALL_DATUM = Plan.DOOR_H + Kit.Detail.BAND
-- the moon (item 23: round, backlit; the third README section 8 curve exception): a disc on the core's south face
Kit.Detail.MOON_D = 16 -- across (item 23)
Kit.Detail.MOON_X = (Plan.CORE_DOOR[1] + Plan.CORE_DOOR[2]) / 2 -- on the entry axis: centred over the core door
Kit.Detail.MOON_Z0 = Plan.Z_RAFT - Plan.Z_MAIN -- its bottom on the line the hall's rafts float on
Kit.Detail.MOON_T = 0.4 -- the disc's depth (Build/Moon: its base discs and its tiles)
Kit.Detail.MOON_GAP = 0.3 -- the disc's back off the hanji grid's face: its mount hides behind it
Kit.Detail.MOON_MOUNT_R = Kit.Detail.MOON_D / 8 -- the dark mount behind the disc: well inside its rim
-- The moon as a moon jar (dalhangari; brief 15 item 33; Build/Moon builds it from MoonPlan, which
-- studio/build/moon_plan.py paints): a Joseon white porcelain jar seen face on, glowing, its milky glaze drifting
-- between ivory and milk-white, cool where it pools, a fine crackle, a faint kiln blush and stain, a join round the
-- belly, a hand-thrown outline of two halves, and the maria as faint soft shadows in the porcelain. The glaze colours
-- are sampled from museum photographs (the generator's header names them), at the moon's lightness. Positions and
-- sizes are in the disc's radius (u across from the viewer's left, v up, from its centre). moon_plan.py reads this
-- table's numbers, lists and colours from this file, one entry to a line; the Luau-only entries follow it.
Kit.Moon = {
	Cells = { 32, 48, 64, 96 }, -- the plans MoonPlan holds: cells across the disc, so a tile is 2R / Cells and a
	-- moon's part count is its plan's, whatever its radius
	Tones = 8, -- the palette (k-means over the largest plan's cells), shared by every plan
	Seed = 2100, -- the noise's seed: the plan paints the same jar on every run
	Smooth = 0.5, -- the Gaussian blur before quantizing, its sigma in cells: one tone runs on
	-- the two halves (thrown separately, joined at the waist, sagged in the kiln): {u, v, radius} discs, each inside
	-- the unit circle; their union is the outline, lopsided by a percent or two of the radius
	Upper = { 0.014, 0.012, 0.972 },
	Lower = { -0.016, -0.013, 0.968 },
	-- the glaze: milk-white (the Met's jar, photo DP231901), drifting to ivory (the jars of National Treasures 309
	-- and 262) over low-frequency noise, cool where it pools (the British Museum's, 1999,0302.1), more in the lower
	-- half
	Milk = rgb(231, 231, 225),
	Ivory = rgb(234, 230, 214),
	Pool = rgb(216, 222, 224),
	Drift = 2.2, -- the drift noise's frequency: cycles across the diameter, slow
	DriftSpread = 0.2, -- the noise band round its middle (0.5) that runs milk to ivory
	PoolAt = 0.64, -- the pool noise's level at which the glaze turns cool (0 to 1)
	PoolSoft = 0.12, -- the band round PoolAt the turn spans
	PoolFall = 0.35, -- the pools' strength at the waist and above, against the whole at the foot
	-- the kiln blush (the Met's jar's apricot flush) and a warm stain (Leeum's jar's), each {u, v, radius, strength}
	Blush = rgb(240, 218, 191),
	BlushAt = {
		{ -0.52, 0.18, 0.22, 0.55 },
		{ 0.38, -0.46, 0.14, 0.35 },
	},
	Stain = rgb(232, 222, 188),
	PatchDetail = 6, -- the noise breaking the patches' edges: cycles across the diameter
	StainAt = {
		{ 0.44, 0.40, 0.18, 0.4 },
	},
	-- the maria: LROC's near side (SOURCE in moon_plan.py), blurred to soft shadows and at most MariaDrop darker
	MariaBlur = 0.05, -- the blur's sigma, a share of the radius: no craters, no rays
	MariaLo = 2, -- the blurred luminance percentiles over the disc that map to the full drop (the
	MariaHi = 90, -- darkest maria) and to none (the highlands)
	MariaDrop = 0.12, -- the darkest mare's luminance drop, a share of the glaze's: about two tones
	-- the crackle (bingnyeol): a craze of wavy Voronoi edges, one tone darker than the glaze round it
	CrackCells = 13, -- craze cells across the diameter
	CrackW = 0.02, -- a crack's half width, a share of the radius
	CrackWarp = 0.03, -- the cracks' waviness: a noise warp, a share of the radius
	CrackDrop = 0.022, -- its luminance drop: one tone
	CrackMin = 96, -- the fewest cells a plan paints the crackle at: at 64 it reads as cobbles
	-- the join round the belly between the halves: a faint wavy line at the waist
	JoinV = -0.02, -- its height
	JoinWave = 0.012, -- its rise and fall, over one turn across the jar
	JoinW = 0.014, -- its half width
	JoinDrop = 0.04, -- its luminance drop: one tone
	Limb = 0.07, -- the glow's fall toward the outline: the colour times 1 - Limb * (1 - mu)
	TileT = 0.05, -- a tile's thickness on the base discs
}
-- every tile's and base disc's material: Neon, a steady soft glow (the user, brief 15 item 32), each colour times
-- its use's Scale (Neon at the full colour blows out to white, as the Sky Garden ceiling's); SmoothPlastic instead
-- shows the plan's colours as they are, lit by the caller's light
Kit.Moon.Material = Enum.Material.Neon
-- per use: the plan (Cells, a Kit.Moon.Cells entry) and the Neon colour scale (Scale; a Play look calibrates it)
Kit.Moon.Hall = { Cells = 96, Scale = 0.5 } -- the main hall's moon and G's (Hall.moonField), in its 16 bay
Kit.Moon.LiftHall = { Cells = 64, Scale = 0.45 } -- the lift halls' (Core.floor's moonDisc): their ambient zone is
-- dimmer (ambient times 0.25), so a touch under the hall's
-- the hanji field (item 8 art): an oak grid over backlit hanji on the core's south face, the moon set in it
Kit.Detail.HANJI_Z1 = Plan.Z_SOFFIT - Plan.Z_MAIN - 2 * Kit.Detail.BAND -- two board bands under the soffit, clear
-- of architecture's crown ring there
Kit.Detail.HANJI_COLS = 6 -- grid columns across the core's 48: 8 each, so the moon fills two exactly
Kit.Detail.HANJI_ROWS = 3 -- grid rows: the moon spans the upper two
Kit.Detail.HANJI_W = Kit.Detail.MULLION -- the grid's oak members, as a backlit panel's frame
Kit.Detail.HANJI_D = Kit.Detail.MULLION_D -- their depth off the wall; the hanji sits at mid-depth
do
	local pitch = (Plan.CORE[3] - Plan.CORE[1]) / Kit.Detail.HANJI_COLS
	local edge = (Kit.Detail.MOON_X - Kit.Detail.MOON_D / 2 - Plan.CORE[1]) / pitch
	assert(
		edge == math.floor(edge) and Kit.Detail.MOON_D / pitch == math.floor(Kit.Detail.MOON_D / pitch),
		"Kit: the moon must fill whole hanji columns"
	)
	assert(
		Kit.Detail.MOON_Z0 > Kit.Detail.WALL_DATUM and Kit.Detail.MOON_Z0 + Kit.Detail.MOON_D < Kit.Detail.HANJI_Z1,
		"Kit: the moon must sit inside the hanji field"
	)
end
-- L5, the hanji lantern wordmark over the waiting lounge's front, facing the top of the west flight
Kit.Detail.LANTERN_W = 4 -- square in plan (extras Q6a)
Kit.Detail.LANTERN_H = 10 -- tall: "달빛" stacked over "MOONLIGHT"
Kit.Detail.LANTERN_X = (Plan.WAIT_LOUNGE[1] + Plan.WAIT_LOUNGE[3]) / 2 -- centred on the waiting lounge
Kit.Detail.LANTERN_Y = Plan.WAIT_LOUNGE[2] - Kit.Detail.LANTERN_W / 2 -- its north face on the lounge's front line
Kit.Detail.LANTERN_Z0 = Kit.Detail.WALL_DATUM -- its bottom one band over the door heads (item 23: DOOR_H + 2)
Kit.Detail.LANTERN_POST = 0.3 -- its oak posts' and rails' section
Kit.Detail.LANTERN_SPLIT = 2.5 -- the "MOONLIGHT" panel's height at the foot, under the middle rail
Kit.Detail.LANTERN_CAP_T = 0.2 -- the oak lid and foot plate
Kit.Detail.LANTERN_CABLE_R = 0.03 -- its two fine hanging cables to the soffit
Kit.Detail.LANTERN_PPS = Kit.Detail.WORDMARK_PPS -- its SurfaceGui pixels per stud: as sharp as the wordmark's
-- ("MOON" over "LIGHT" about a stud tall each, crisp across the hall)
-- the waiting lounge (WAIT_LOUNGE): sofa, armchairs and table as Plan splits it; heights as the hall lounge's
Kit.Detail.WAIT_ARMCHAIR_SEATS = 1 -- seats in each armchair (Fitout.loungeChair's opts.n)
Kit.Detail.WAIT_ARM_W = 0.5 -- an armchair's arms on its 3-square footprint: a seat 2 wide between them
Kit.Detail.LOUNGE_TABLE_SPOTS = 3 -- the waiting lounge table's spots along it: the menus, (open), the bud vase
-- G3, the meat display fridge beside the host desk
Kit.Detail.MEAT_FRIDGE_H = Plan.AVATAR_H -- as tall as a standing guest: the cuts at eye level
Kit.Detail.MEAT_SHELVES = 2 -- shelves over its base: three levels of trays
Kit.Detail.MEAT_TRAYS = 4 -- trays on each level: twelve (extras)
Kit.Detail.MEAT_TRAY_CUTS = 2 -- cuts on each tray, across the fridge's depth
-- G8, the host desk's top: equal cells along the desk, west to east
Kit.Detail.DESK_CELLS = 5 -- tablet, pen pot, mints, bell, menu holder
Kit.Detail.HOST_TABLET_W = 0.9 -- the reservation tablet's long side
Kit.Detail.HOST_TABLET_D = 0.6
Kit.Detail.HOST_TABLET_T = 0.05
Kit.Detail.HOST_TABLET_TILT = 20 -- degrees it leans back from upright on its stand
Kit.Detail.HOST_TABLET_STAND = 0.25 -- its brass stand's foot, square
Kit.Detail.HOST_TABLET_STAND_H = 0.3 -- the stand's height to the tablet's middle
Kit.Detail.PENPOT_R = 0.12
Kit.Detail.PENPOT_H = 0.3
Kit.Detail.PENS = 3
Kit.Detail.PEN_R = 0.02
Kit.Detail.PEN_L = 0.45 -- a pen's length: it stands out of the pot
Kit.Detail.MINT_BOWL_R = 0.3 -- the stone bowl of mints
Kit.Detail.MINT_BOWL_H = 0.12
Kit.Detail.MINTS = 4
Kit.Detail.MINT_R = 0.05
Kit.Detail.MINT_H = 0.04
Kit.Detail.BELL_R = 0.18 -- the brass call bell: base, dome and knob
Kit.Detail.BELL_H = 0.16
Kit.Detail.BELL_KNOB = 0.04
Kit.Detail.MENU_HOLDER_W = 0.5 -- the oak menu holder along the desk; the menus stand in it on edge
Kit.Detail.MENU_HOLDER_H = 0.3
Kit.Detail.MENU_STAND = 4 -- menus in the holder
-- C9, the coffee and tea bar (COFFEE_BAR) with C2-C5: equal cells along it, south to north
Kit.Detail.COFFEE_CELLS = 4 -- tea, espresso, the tap tower, the ice well and glass washer
Kit.Detail.COFFEE_PANEL_T = 0.1 -- the oak back panel on the core's face behind it, up to DOOR_H
Kit.Detail.COFFEE_RAIL_Z = 0.2 -- the wall speed rail's tray over the bar top, behind the taps and well
Kit.Detail.COFFEE_RAIL_BOTTLES = 8 -- soju and brown bottles standing in it
Kit.Detail.COFFEE_MIRROR_INSET = 0.6 -- the mirror's frame in from the panel's ends and top
Kit.Detail.MIRROR_BEVEL_W = 0.08 -- C5: the bevel round the glass inside the brass frame
Kit.Detail.MIRROR_BEVEL_D = 0.03 -- the bevel stands this much proud of the glass
Kit.Detail.ESPRESSO_W = 1.8 -- the espresso machine along the bar
Kit.Detail.ESPRESSO_D = 1.2
Kit.Detail.ESPRESSO_H = 1.3
Kit.Detail.ESPRESSO_GROUPS = 2 -- its brass group heads, each with a portafilter
Kit.Detail.GROUP_R = 0.14
Kit.Detail.PORTAFILTER_L = 0.5 -- the handle out from the group
Kit.Detail.ESPRESSO_TRAY = 0.3 -- its drip tray out from the front
Kit.Detail.GRINDER_W = 0.5 -- the grinder beside it, square
Kit.Detail.GRINDER_H = 0.9
Kit.Detail.HOPPER_R = 0.22
Kit.Detail.HOPPER_H = 0.4
Kit.Detail.KETTLE_R = 0.28 -- the kettle: body, lid, spout, handle
Kit.Detail.KETTLE_H = 0.5
Kit.Detail.KETTLE_SPOUT = 0.35
Kit.Detail.TINS = 3 -- tea tins
Kit.Detail.TEA_TIN_R = 0.14
Kit.Detail.TEA_TIN_H = 0.35
Kit.Detail.CUP_STACKS = 2 -- cup-and-saucer stacks
Kit.Detail.CUPS_PER_STACK = 3
Kit.Detail.BAR_CUP_R = 0.13
Kit.Detail.BAR_CUP_H = 0.16
Kit.Detail.SAUCER_R = 0.22
Kit.Detail.SAUCER_T = 0.03
Kit.Detail.TAP_BRAND_W = 0.3 -- C4: a branded tap handle's face: wide enough for its name
Kit.Detail.TAP_BRAND_H = 0.8
Kit.Detail.TAP_BRAND_T = 0.12
Kit.Detail.TAP_BRAND_PITCH = 0.6 -- between the two taps
Kit.Detail.TAP_BRAND_PPS = 4 * Kit.Detail.WORDMARK_PPS -- the handle is small: four times the wordmark's density
Kit.Detail.ICE_WELL_W = 1.2 -- the drop-in ice well along the bar (WELL_D high over the top)
Kit.Detail.GLASS_WASHER = 1.4 -- the countertop glass washer, a cube
Kit.Detail.TEA_SPOTS = 3 -- the tea cell's spots along the bar: the kettle, the tins, the cups
-- the mirror's foot over the bar top: clear over the espresso machine with its cups warming on it (the tallest piece
-- against the panel)
Kit.Detail.COFFEE_MIRROR_SILL = Kit.Detail.ESPRESSO_H
	+ Kit.Detail.BRASS_LINE
	+ Kit.Detail.SAUCER_T
	+ Kit.Detail.BAR_CUP_H
	+ Kit.Detail.SEAM_W
assert(
	Kit.Detail.COFFEE_MIRROR_SILL > Kit.Detail.COFFEE_RAIL_Z + Kit.Detail.BOTTLE_H + Kit.Detail.NECK_H
		and Kit.Detail.COFFEE_MIRROR_SILL > Kit.Detail.GRINDER_H + Kit.Detail.HOPPER_H,
	"Kit: the coffee bar's mirror sill"
)
-- G6, the living wall on the core's west face over the coffee bar, from DOOR_H up to the raft line
Kit.Detail.LIVING_TROUGH_D = 1 -- its trough at the foot (extras)
Kit.Detail.LIVING_TROUGH_H = 0.8
Kit.Detail.LIVING_FRAME_W = Kit.Detail.MULLION -- its dark bronze frame's members
Kit.Detail.LIVING_FRAME_D = 0.8 -- their depth off the wall: the clumps sit inside it
Kit.Detail.LIVING_CELL = 1.6 -- the planting grid's pitch
Kit.Detail.LIVING_CLUMP = { 1.2, 1.8 } -- a clump's side, between these
Kit.Detail.LIVING_CLUMP_D = { 0.5, 0.8 } -- its depth off the wall, between these
assert(
	Kit.Detail.LIVING_CLUMP[2] < Kit.Detail.JOINT_ASPECT * Kit.Detail.LIVING_CLUMP_D[1],
	"Kit: a living-wall clump must not read as a panel to the joints gate"
)
Kit.Detail.LIVING_SEED = 2100
Kit.Detail.LIVING_SWAY_EVERY = 3 -- every third clump sways (K3)
-- G7, the lit wine wall on the core's east face, up to the hall's datum
Kit.Detail.WINE_PLINTH_H = 0.8 -- its dark-stone plinth
Kit.Detail.WINE_CAP_H = 0.6 -- its bronze cap
Kit.Detail.WINE_END_T = 0.4 -- its bronze end panels
Kit.Detail.WINE_FRAME_W = Kit.Detail.MULLION -- the front frame and mullions, as the facade's
Kit.Detail.WINE_FRAME_D = Kit.Detail.MULLION
Kit.Detail.WINE_BAYS = 6 -- bays along its 26
Kit.Detail.WINE_ROWS = 6 -- shelves of lying bottles in each bay
Kit.Detail.WINE_PER_ROW = 7 -- bottles on each shelf: 252 in all (budget 370 for the wall)
Kit.Detail.WINE_UPRIGHT_T = 0.2 -- the oak uprights behind the mullions
Kit.Detail.WINE_BOTTLE_R = 0.18 -- a lying wine bottle's radius; its length fills the cellar's depth
Kit.Detail.WINE_GLOWS = 3 -- the back glow's pieces, each with its CaseGlow light toward the room
-- the head planters (HALL_PLANTERS): board-formed concrete with a brass line, planting, a small tree and two ferns
Kit.Detail.HEAD_PLANTER_H = Kit.Detail.CUBE_HIGH -- as the high stepping stones: the last stone grows a tree
Kit.Detail.HEAD_RIM = 0.25 -- the rim round the planting, PLANTER_GRASS_DROP over the soil
Kit.Detail.HEAD_GRASS_T = 0.1 -- the low planting's layer on the soil
-- the head planters' small trees (Fitout.tree's spec)
Kit.Detail.HEAD_TREE_H = 7 -- height of the stems over the planting: a small tree, under the rafts' line
Kit.Detail.HEAD_TREE_TRUNK = 0.3 -- stem section at the base
Kit.Detail.HEAD_TREE_STEMS = 2
Kit.Detail.HEAD_TREE_LEVELS = 3
Kit.Detail.HEAD_TREE_LEAN = 10 -- degrees: lean, kink and branch keep the canopy over its planter's lane side
Kit.Detail.HEAD_TREE_KINK = 10 -- degrees
Kit.Detail.HEAD_TREE_BRANCH = 30 -- degrees
Kit.Detail.HEAD_TREE_BRANCH_LEN = 0.6 -- branch length as a fraction of its stem segment
Kit.Detail.HEAD_TREE_TAPER = 0.7 -- section ratio from one level to the next (and stem to branch)
Kit.Detail.HEAD_TREE_SEED = 2111 -- the tree in planter i grows from seed HEAD_TREE_SEED + i
Kit.Detail.HEAD_TREE_FOLIAGE = 0.9 -- a foliage cube's side on every tip
Kit.Detail.FERN_FRONDS = 5 -- fronds round a fern's root
Kit.Detail.FROND_L = 0.9
Kit.Detail.FROND_W = 0.25
Kit.Detail.FROND_T = 0.05
Kit.Detail.FROND_PITCH = 35 -- degrees a frond arches out from upright
Kit.Detail.FERN_INSET = 0.7 -- a fern's root in from its planter's end
-- the celadon vase plinths (VASE_PLINTHS), west to east
Kit.Detail.VASE_PLINTH_H = { 2.4, 3, 2.7 } -- staggered tops, so the three read as a group
Kit.Detail.VASE_SCALE = { 1, 1.25, 0.9 } -- each vase's size against VASE_PROFILE
-- a maebyeong's profile from its foot up, each {radius, height}: a broad shoulder, a short neck and a lip
Kit.Detail.VASE_PROFILE = { { 0.22, 0.1 }, { 0.32, 0.35 }, { 0.42, 0.5 }, { 0.36, 0.3 }, { 0.16, 0.2 }, { 0.2, 0.06 } }
Kit.Detail.BUD_VASE_SCALE = 0.4 -- the bud vase on the waiting lounge's table: the same profile, small
-- G5, the seokdeung (CHANNEL_LANTERNS) standing in the channels, heights over the floor
Kit.Detail.SEOK_BASE_TOP = 0.4 -- its base, the plan's square, up out of the water
Kit.Detail.SEOK_SHAFT = 0.6 -- its shaft, square
Kit.Detail.SEOK_SHAFT_TOP = 1.8
Kit.Detail.SEOK_DECK = 1.4 -- the platform under the firebox, square
Kit.Detail.SEOK_DECK_T = 0.3
Kit.Detail.SEOK_POST = 0.25 -- the firebox's corner posts
Kit.Detail.SEOK_BOX_H = 0.9 -- the firebox's height
Kit.Detail.SEOK_CORE = 0.6 -- its glowing core, square
Kit.Detail.SEOK_EAVE = 1.8 -- the roof's eave, square
Kit.Detail.SEOK_EAVE_T = 0.3
Kit.Detail.SEOK_ROOF = 1 -- the roof's upper step, square
Kit.Detail.SEOK_ROOF_T = 0.35
Kit.Detail.SEOK_FINIAL = 0.3
Kit.Detail.SEOK_FINIAL_H = 0.35
-- G5 lotus: pads floating in the gaps between cubes (gap i lies between cubes i and i + 1), per channel west to east
Kit.Detail.LOTUS_GAPS = { { 3, 6, 8 }, { 2, 5, 7 } } -- off the lanterns' end gaps, staggered between the channels
Kit.Detail.LOTUS_PAD_R = { 0.6, 0.45 } -- two pads a gap, one in each half of the channel
Kit.Detail.LOTUS_PAD_T = 0.05
Kit.Detail.LOTUS_FLOWER_R = 0.22 -- a flower on the larger pad of every other gap
Kit.Detail.LOTUS_FLOWER_H = 0.15
Kit.Detail.LOTUS_HEART_R = 0.08
Kit.Detail.LOTUS_SEED = 2100
-- G2, raft detail (Build/Raft)
Kit.Detail.SLAT_CAP = 0.2 -- a brass cap's length at each slat end
Kit.Detail.TURNBUCKLE_R = 0.12 -- the turnbuckle on each hanger rod
Kit.Detail.TURNBUCKLE_L = 0.8
Kit.Detail.TURNBUCKLE_RISE = 4 -- its middle over the raft's top: seen from the floor beside the raft
Kit.Detail.TURNBUCKLE_NUT = 0.3 -- the lock nuts at its ends, square
Kit.Detail.TURNBUCKLE_NUT_H = 0.12
-- lights: all hidden (README section 9) and unshadowed (small accents, or inside a lit part)
-- the living wall's washer in its trough's lip, shining up the planting to the raft line
Kit.Light.LivingWash = {
	class = "SurfaceLight",
	Face = Enum.NormalId.Top,
	Brightness = 1,
	Range = Plan.Z_RAFT - Plan.Z_MAIN - Plan.DOOR_H,
	Angle = 45,
	Shadows = false,
}
-- the moon's base disc lights the hall from its face like the light shaft (item 23), with the shaft's brightness
-- and reach; nothing stands in front of it to shadow
Kit.Light.Moon =
	{ class = "SurfaceLight", Brightness = Kit.Light.Shaft.Brightness, Range = Kit.Light.Shaft.Range, Shadows = false }
-- a seokdeung's fire: half an ember light, a small pool on the water
Kit.Light.Seokdeung = {
	class = "PointLight",
	Color = Kit.LightColorEmber,
	Brightness = Kit.Light.EmberLight.Brightness / 2,
	Range = Kit.Light.EmberLight.Range,
	Shadows = false,
}
-- the hanji lantern's light inside its paper (a part with a light inside casts no shadow): a table lamp's
-- brightness, reaching from its middle down to the floor
Kit.Light.Lantern = {
	class = "PointLight",
	Brightness = Kit.Light.Lamp.Brightness,
	Range = Kit.Detail.LANTERN_Z0 + Kit.Detail.LANTERN_H / 2,
	Shadows = false,
}
-- finishes
Kit.Finish.HallMirror = Kit.Palette.Water -- C5: the coffee bar's mirror, a smoked mirror as HWA's
Kit.Finish.CoffeeBumper = Kit.Palette.CognacLeather -- C2: the bar's padded bumper, warm leather on pale oak
Kit.Finish.RugLine = Kit.Palette.CharcoalWool -- the main-floor rugs' inlay lines
Kit.Finish.Hanji = Kit.Finish.Screen -- the hanji field: the translucent cream screen fabric
Kit.Finish.LanternPaper = Kit.Finish.Upholstery -- L5's paper: the cream fabric, opaque, round its light
Kit.Finish.Seokdeung = Kit.Palette.Concrete -- G5's stone lanterns
-- the wine wall's bottles in turn: dark glass and brown glass, opaque (Roblox draws nothing transparent behind Glass)
Kit.Finish.WineBottles = { Kit.Palette.Water, Kit.Finish.BarBrown }
-- the living wall's clumps, picked in turn by its seed: colour from plants (section 7)
Kit.Finish.LivingWall = { Kit.Palette.Foliage, Kit.Palette.Greens, Kit.Palette.Lawn }
-- (section end: Build/Hall)
-- ======================================================================================================

-- ======== phase 5c3, Build/Service: its Kit.Detail, Kit.Light and Kit.Motion entries (Kit.X.NAME = value) ========
-- (section start)
-- the ripple sheets' motion (K2), slow and small
Kit.Motion.RippleTag = "AmbientRipple" -- the channels' ripple sheets
Kit.Motion.RippleAmplitude = 0.03 -- studs a sheet bobs either way
Kit.Motion.RipplePeriod = 6 -- seconds: one bob and back
Kit.Motion.RippleTilt = 0.3 -- degrees a sheet tilts either way about its long axis: the sheen moves
do
	local d = Kit.Detail
	-- the kitchen (H1-H6)
	d.LINE_UNITS = 4 -- the cooking line's appliances (the user's answer): griddle, range, stockpot range, griddle
	d.TROUGH_L = d.LINE_UNITS * d.LINE_UNIT -- the trough hood covers the whole line
	d.RANGE_BURNERS = 6 -- a range's burners, in two columns on its plate (a six-burner range)
	d.GRIDDLE_KNOBS = 3 -- a griddle's knobs: one per heat zone across it
	d.RANGE_BURNER_R = 0.45 -- a burner ring's radius: three fit along a LINE_UNIT plate with a margin
	d.RANGE_BURNER_H = 0.15 -- its height over the plate (the pans on a range stand on it)
	d.GREASE_W = 0.3 -- a griddle's grease lip along its plate's front edge: width
	d.GREASE_H = 0.1 -- its height over the plate
	d.LINE_KNOB = 0.2 -- a knob's side on the knob rail (KNOB_RAIL_H high)
	d.LINE_KNOB_D = 0.15 -- how far it stands off the rail
	d.FRIDGE_DISPLAY_W = 0.8 -- a fridge's (and the dishwasher's) temperature display: width
	d.FRIDGE_DISPLAY_H = 0.4 -- its height
	d.FRIDGE_DISPLAY_T = 0.05 -- its thickness off the door
	d.BUTCHER_BLOCK_IN = 0.5 -- the butcher block (H5) in from the island's edges and its middle line
	d.BUTCHER_BLOCK_H = 0.6 -- its height over the work top: a thick end-grain block
	d.BUTCHER_BLOCK_TILE = 2 -- its end-grain squares' side, about
	d.BUTCHER_BLOCK_TONE = 8 -- RGB step of alternate squares either way: the end grain reads, the oak stays oak
	d.KNIFE_BLOCK_W = 0.6 -- the knife block on the butcher block: along plan x
	d.KNIFE_BLOCK_D = 1.2 -- along plan y
	d.KNIFE_BLOCK_H = 0.8 -- its height
	d.KNIFE_BLOCK_IN = 0.4 -- in from the butcher block's east edge
	d.CLEAVERS = 3 -- cleaver handles standing in it
	d.CLEAVER_HANDLE = 0.5 -- a handle's length out of the block
	d.CLEAVER_HANDLE_W = 0.12 -- its section
	d.STEEL_R = 0.05 -- the sharpening steel's radius
	d.STEEL_L = 1 -- its length out of the block
	d.DISH_D = 2.4 -- the dish pit's (H4) dishwasher across the island (plan y)
	d.DISH_IN = 0.3 -- it and its rack stacks in from the island's north and end edges
	d.DISH_GAP = 0.2 -- between the dishwasher and a rack stack
	d.DISH_H = 2.2 -- the dishwasher's body over the work top
	d.DISH_HOOD_H = 0.4 -- its hood over the body
	d.DISH_HOOD_OVER = 0.1 -- the hood's overhang round the body
	d.DISH_CURTAIN_T = 0.05 -- the dark strip curtain at each end, off the body
	d.DISH_CURTAIN_IN = 0.3 -- its edges in from the body's edges and top
	d.DISH_RACK_S = 1.8 -- a dish rack's side (the island's rack stacks)
	d.DISH_RACK_H = 0.35 -- a rack's height
	d.DISH_RACK_STACK = 4 -- racks a stack
	d.DISH_RACK_TONE = 10 -- RGB step of alternate racks either way, so the stack reads as racks
	d.MEAT_RAIL_OFF = 1.5 -- the meat rail (H5) off the butcher case's kitchen face, over the aisle
	d.MEAT_RAIL_IN = 1 -- its rods in from the case's ends
	d.MEAT_RAIL_W = 0.2 -- its section
	d.RACK_HOOK_L = 0.4 -- a meat or pot hook's drop
	d.RACK_HOOK_W = 0.06 -- its section
	d.MEAT_CUTS = 8 -- hanging cuts along the rail
	d.MEAT_CUT_W = 0.7 -- a hanging cut's width along the rail
	d.MEAT_CUT_D = 0.4 -- its depth
	d.MEAT_CUT_L = 1.4 -- its length; its bottom stays above head height (the wall shelves' clearance)
	d.POT_RACK_IN = 2 -- the pot rack (H3) in from the island's edges
	d.POT_RACK_W = 0.15 -- its frame's section
	d.POT_RACK_ROD = 0.1 -- its rods' section: two thirds of the frame's and over the hooks', so neither pairs
	-- with them at the joints gate
	d.POTS_PER_SIDE = 3 -- pots along each of its sides along plan x
	d.HANGING_POT_R = 0.5 -- a stock pot's radius, and a saucepan's (in turn)
	d.HANGING_POT_R_SMALL = 0.35
	d.HANGING_POT_H = 0.6 -- a hanging pot's height; its bottom stays above head height
	d.HANGING_POT_HANDLE = 0.6 -- its handle's length out from the rim
	d.HANGING_POT_HANDLE_T = 0.08 -- its handle's thickness
	d.GANTRY_IN = 0.6 -- the pass's heat-lamp gantry (H2): its posts in from the pass's ends
	d.GANTRY_W = 0.2 -- its section
	d.GANTRY_H = 2.6 -- its bar's top over the pass top: the lamps clear the plates and the hands under them
	d.HEAT_LAMPS = 6 -- heat lamps along it
	d.HEAT_LAMP_DROP = 0.4 -- a lamp's cord under the bar
	d.HEAT_LAMP_H = 0.5 -- its shade's height
	d.HEAT_LAMP_R = 0.35 -- its shade's radius
	d.HEAT_LAMP_WALL = 0.05 -- its lens in from the shade's rim
	d.HEAT_LAMP_CORD = 0.04 -- a cord's section
	d.TICKET_RAIL_D = 0.08 -- the ticket rail on the bar's kitchen face: depth
	d.TICKET_RAIL_H = 0.15 -- its height
	d.ORDER_TICKETS = 8 -- order tickets on it; far enough apart that no two read as one strip with a gap
	d.ORDER_TICKET_W = 0.35 -- an order ticket's width
	d.ORDER_TICKET_H = 0.5 -- its length hanging under the rail
	d.ORDER_TICKET_T = 0.02 -- its thickness
	d.PRINTER_W = 0.6 -- the ticket printer on the pass: along the pass
	d.PRINTER_D = 0.6 -- across it
	d.PRINTER_H = 0.4 -- its height
	d.PRINTER_GAP = 0.3 -- in from the gantry's east post
	d.PRINTER_PAPER = 0.25 -- its ticket's width: narrower than a hung ticket, so the two never read as one run
	d.PRINTER_PAPER_L = 0.3 -- its length out of the printer
	d.WALKIN_GAP = 1 -- the walk-in door's frame north of the counter-wall piece on the east wall
	d.WALKIN_W = 4 -- its frame's outer width
	d.WALKIN_HEAD_CLEAR = 0.2 -- its head under the lower wall shelf
	d.WALKIN_H = Plan.AVATAR_H + d.WALL_SHELF_CLEAR - d.WALKIN_HEAD_CLEAR -- its head over the floor
	d.WALKIN_FRAME_W = 0.3 -- its frame's members' width
	d.WALKIN_FRAME_D = 0.25 -- their depth off the wall
	d.WALKIN_DARK_T = 0.05 -- the dark panel in the opening, off the wall
	d.CURTAIN_STRIP_W = 0.7 -- a strip curtain strip's width
	d.CURTAIN_STRIP_PITCH = 0.6 -- strips about this far apart, so neighbours overlap
	d.CURTAIN_STRIP_T = 0.04 -- a strip's thickness
	d.CURTAIN_STRIP_STEP = 0.07 -- alternate strips this much further off the panel: past a strip's thickness and
	-- JOINT_TOL, so overlapping strips never touch
	d.CURTAIN_STRIP_HEM = 0.3 -- the strips' hem over the floor
	d.WALKIN_LEAF_T = 0.3 -- the parked leaf's thickness
	d.WALKIN_LEAF_GAP = 0.05 -- its gap over the floor
	d.WALKIN_KICK_T = 0.03 -- its kick plate's thickness (KICK_PLATE_H high)
	d.WALKIN_HINGES = 3 -- hinges on its jamb edge
	d.WALKIN_HINGE_D = 0.08 -- a hinge's depth off the leaf
	d.WALKIN_HINGE_H = 0.4 -- its height
	d.WALKIN_HINGE_W = 0.15 -- its width
	d.WALKIN_HANDLE_Z = 3.4 -- the lever handle's middle over the floor: a standing avatar's hand
	d.WALKIN_HANDLE_IN = 0.4 -- in from the leaf's free edge
	d.WALKIN_HANDLE_L = 1.2 -- its length
	d.HAND_SINK_W = 2 -- the wall-hung hand sink along the wall
	d.HAND_SINK_D = 0.8 -- its depth off the wall (the east aisle keeps 6.4)
	d.HAND_SINK_H = 1.2 -- its body under the rim (its rim at COUNTER_Z)
	d.HAND_SINK_RIM = 0.15 -- its rim round the basin
	d.HAND_BASIN_D = 0.5 -- the basin's depth under the rim
	d.HAND_DISPENSER_Z = 1.2 -- the soap and towel dispensers' bottoms over the sink's rim
	d.HAND_DISPENSER_D = 0.3 -- their depth off the wall
	d.HAND_DISPENSER_W = 0.4 -- the soap dispenser's width
	d.HAND_DISPENSER_H = 0.6 -- its height
	d.HAND_TOWEL_W = 0.8 -- the towel dispenser's width
	d.HAND_TOWEL_H = 0.9 -- its height
	d.STOCKPOT_R = 0.65 -- a stockpot's radius (H6): two fit along a range's plate
	d.STOCKPOT_H = 1.2 -- its height
	d.PANTRY_JARS = 8 -- onggi jars of gochujang and doenjang along the lower pantry shelf (H3)
	d.PANTRY_JAR_R = 0.45 -- a jar's radius: inside the shelf's depth
	d.PANTRY_JAR_H = 0.9 -- its height
	d.RICE_SACKS = 4 -- rice sacks on the south half of the upper shelf
	d.PANTRY_TINS = 6 -- seasoning tins on its north half
	d.RICE_SACK_W = 1 -- a sack along the shelf
	d.RICE_SACK_D = 0.8 -- across it: inside the shelf's depth
	d.RICE_SACK_H = 1 -- its height
	d.SACK_NECK = 0.3 -- its tied neck's side
	d.SACK_NECK_H = 0.25 -- the neck's height
	d.DISH_PLATE_STACKS = 2 -- plate stacks on each rack stack (the plates moved from the wall shelf)
	-- the terrace and portal (J1, J4, J6)
	d.HEATER_BASE_T = 0.2 -- a patio heater's base plate (and a telescope's)
	d.HEATER_POST = 0.3 -- its post's section
	d.HEATER_HEAD_Z = Plan.AVATAR_H + 1 -- its burner head's bottom: a stud over a standing head
	d.HEATER_HEAD_H = 1.2 -- the burner head's height
	d.HEATER_CORE = 0.5 -- its ember core's side
	d.HEATER_BAR = 0.06 -- a grille bar's section
	d.HEATER_BARS = 3 -- grille bars each side
	d.HEATER_CAP = 2.4 -- the reflector cap's side
	d.HEATER_CAP_T = 0.15 -- its thickness
	d.HEATER_FINIAL = 0.2 -- the finial's height
	d.STRING_CLEAR = 2 -- the light strings' lowest point over a door's height and a cabana's top (the user's
	-- DOOR_H + 2)
	d.STRING_SAG = 1.5 -- a string's sag at mid-span
	d.STRING_SEGS = 6 -- straight wire pieces along a string
	d.STRING_WIRE = 0.06 -- the wire's section
	d.STRING_BULB_PITCH = 3 -- bulbs about this far apart
	d.STRING_BULB = 0.25 -- a bulb's side
	d.STRING_BULB_DROP = 0.2 -- a bulb's centre under the wire
	d.STRING_PLATE = 0.4 -- a string's eye plate on the glass line: side
	d.STRING_PLATE_T = 0.05 -- its thickness
	d.BLANKET_W = 1.8 -- a folded throw over a chair's back: width (the chair is CHAIR_W)
	d.BLANKET_T = 0.08 -- its thickness
	d.BLANKET_FALL = 1 -- its fall down the back's front
	d.BLANKET_FALL_BACK = 1.6 -- its fall behind the chair
	-- the Korean chair's back cushion front face, from the chair's centre along its facing (Furniture's koreanChair:
	-- the back legs' centre, half a leg, the back pad)
	d.CHAIR_BACK_FRONT = -(Plan.CHAIR_DEPTH / 2 - d.STOOL_LEG_INSET - d.STOOL_LEG / 2) + d.STOOL_LEG / 2 + d.BACK_PAD_T
	d.LOUNGER_RAIL = 0.25 -- a lounger's frame rails: width
	d.LOUNGER_RAIL_H = 0.3 -- their depth
	d.LOUNGER_LEG = 0.35 -- its legs' section: a third thicker than the rails
	d.LOUNGER_SLATS = 6 -- slats across inside the frame
	d.LOUNGER_SLAT_T = 0.1 -- their thickness, on the frame
	d.LOUNGER_SLAT_GAP = 0.15 -- between slats
	d.LOUNGER_TOWEL_R = 0.2 -- the rolled towel's radius
	d.UMBRELLA_GAPS = { 1, 4 } -- each lounger row's umbrellas stand in the gaps after these loungers (LOUNGER_X)
	d.UMBRELLA_BASE = 1.4 -- an umbrella's stone base: side (inside the gap between loungers)
	d.UMBRELLA_BASE_T = 0.3 -- its thickness
	d.UMBRELLA_POLE = 0.2 -- the pole's section
	d.UMBRELLA_HEAD_CLEAR = 1.5 -- the canopy's underside over a standing head
	d.UMBRELLA_Z = Plan.AVATAR_H + d.UMBRELLA_HEAD_CLEAR -- the canopy's underside over the floor
	d.UMBRELLA_COLLAR = 0.3 -- the brass collar's height
	d.UMBRELLA_HUB = 0.4 -- the hub's side and height under the canopy
	d.UMBRELLA_S = 6 -- the canopy's side: over the two loungers either side
	d.UMBRELLA_CROWN = 1.2 -- the crown's side over the canopy
	d.UMBRELLA_CROWN_H = 0.6 -- its height
	d.UMBRELLA_FINIAL = 0.25 -- the finial's height
	d.VALANCE_T = d.FABRIC_T -- the valance: the fabric's thickness
	d.VALANCE_H = 0.5 -- its drop
	d.PINE_H = 14 -- a pine's height over the grass (the angular trees' PLANTER_TREE_H, less)
	d.PINE_TRUNK = 0.6 -- its trunk's section at the base
	d.PINE_TRUNK_SEGS = 3 -- trunk sections
	d.PINE_TAPER = 0.8 -- each section's side over the one below's
	d.PINE_CROWN_Z = 0.35 -- the needles start this far up its height
	d.PINE_TIERS = 6 -- tiers of needles
	d.PINE_SPREAD = 5 -- the lowest tier's side; turned, it stays inside the trough and off the glass
	d.PINE_TIER_H = 1 -- a tier's thickness
	d.PINE_TWIST = 15 -- degrees each tier turns from the one below (and each herb clump from the last)
	d.PINE_JITTER = 5 -- degrees of seeded jitter on a tier's turn
	d.PINE_TONE = 25 -- RGB step darker than Foliage: pine needles
	d.HERB_EDGE_T = 0.15 -- the herb box's oak edge board: thickness
	d.HERB_EDGE_H = 0.3 -- its height over the grass
	d.HERB_ROWS = 2 -- herb rows along the bay, either side of its tree
	d.HERB_CLUMPS = 5 -- clumps a row
	d.HERB_S = 0.9 -- a clump's side
	d.HERB_H = 0.7 -- its height
	d.TELESCOPE_EYE_DROP = 0.5 -- a standing avatar's eyes under the top of its head
	d.TELESCOPE_EYE = Plan.AVATAR_H - d.TELESCOPE_EYE_DROP -- a telescope's pivot (and about its eyepiece) over the floor
	d.TELESCOPE_COLUMN = 0.3 -- its column's section
	d.TELESCOPE_YOKE = 0.4 -- its yoke's side
	d.TELESCOPE_TILT = 10 -- degrees its barrel tilts up toward the view
	d.TELESCOPE_L = 2.4 -- its barrel's length
	d.TELESCOPE_R = 0.25 -- its barrel's radius
	d.EYEPIECE_L = 0.4 -- its eyepiece's length
	d.EYEPIECE_R = 0.1 -- its eyepiece's radius
	d.LEAN_LEDGE_T = d.LEDGE_T -- the lean rail's ledge: as thick as ECLIPSE's ledges
	d.LEAN_POST = 0.2 -- its posts' section
	d.LEAN_POST_PITCH = Plan.PAVING -- posts about one paving tile apart
	d.LEAN_FOOT_Z = 0.8 -- the lean rail's foot rail over the floor: a foot's rest
	d.BADUK_S = 2.8 -- the baduk board's side on the game table's soban
	d.BADUK_H = 0.4 -- its thickness
	d.BADUK_BORDER_IN = 0.2 -- its border line in from its edges
	d.BADUK_LINE = 0.04 -- the line's width
	d.BADUK_STAR = 0.05 -- a star point's radius
	d.BADUK_STAR_IN = 0.5 -- the outer star points in from the border line
	d.BADUK_BOWL_R = 0.3 -- a stone bowl's radius, beside the board
	d.BADUK_BOWL_H = 0.3 -- its height
	d.BADUK_STONE = 0.09 -- a stone's radius
	d.BADUK_STONE_H = 0.04 -- its height
	d.BADUK_STONES = 3 -- stones of each colour on the board
	d.DRAPE_TIE_Z = 4 -- a cabana drape's tie band over the lawn: a standing avatar's waist and a little more
	d.DRAPE_TIE = 0.3 -- the tie band's height
	d.DRAPE_BUNCH = 0.8 -- a tied-back drape's gathered width
	d.DRAPE_BUNCH_T = 0.3 -- its thickness
	d.DRAPE_FLARE = 0.6 -- its skirt flares this much wider under the tie, toward the cabana's middle
	d.CABANA_TABLE_S = 3 -- the cabana's low table's side
	d.CABANA_TEAPOT_R = 0.25 -- the teapot's radius
	d.CABANA_TEAPOT_H = 0.35 -- its height
	d.CABANA_TEAPOT_LID_H = 0.05 -- its lid's height
	d.CABANA_CUP_R = 0.12 -- a tea cup's radius
	d.CABANA_CUP_H = 0.15 -- its height
	d.CABANA_LANTERN = 0.5 -- the cabana lantern's side
	d.CABANA_LANTERN_BASE = 0.08 -- its base's and cap's height
	d.CABANA_LANTERN_GLASS = 0.06 -- its glow core in from its glass
	d.CABANA_LANTERN_H = 0.7 -- its glass's height
	-- the channels' ripple sheets (K2)
	d.RIPPLE_T = 0.03 -- a ripple sheet's thickness
	d.RIPPLE_TRANSPARENCY = 0.85 -- nearly clear: a moving sheen over the dark water, never a second surface
	local half = 0
	for _, c in Plan.CHANNELS do
		half = math.max(half, (c[3] - c[1]) / 2 - d.KERB)
	end
	-- how far over the water's top the sheet reaches at most: its thickness, its bob both ways and its tilt's rise at
	-- the edge of the widest channel (the lotus pads float on this)
	d.RIPPLE_REACH = d.RIPPLE_T + 2 * (Kit.Motion.RippleAmplitude + half * math.sin(math.rad(Kit.Motion.RippleTilt)))
	-- a lounger side table (Plan.LOUNGER_TABLE_X, Fitout.loungeTable on legs): its legs' sabots stand clear of an
	-- umbrella's stone base round the pole through its middle, and the table inside its gap between two loungers
	assert(
		Plan.LOUNGER_TABLE_HALF - d.TABLE_BASE_INSET - (d.STOOL_LEG_FOOT / 2 + d.COLLAR_D) > d.UMBRELLA_BASE / 2,
		"Plan.LOUNGER_TABLE_HALF: the side table's legs stand on an umbrella's base"
	)
	assert(
		Plan.LOUNGER_TABLE_HALF < (Plan.LOUNGER_X[2] - Plan.LOUNGER_X[1]) / 2 - Plan.LOUNGER_HALF,
		"Plan.LOUNGER_TABLE_HALF: the side table is wider than the gap between loungers"
	)
end
-- the terrace's and the kitchen's lights: none casts shadows (small, many, or behind fabric and grilles)
-- a heat lamp over the pass: a small warm pool on the plates (on its cylinder lens, whose local -X faces down)
Kit.Light.HeatLamp =
	{ class = "SpotLight", Face = Enum.NormalId.Left, Brightness = 0.6, Range = 4, Angle = 70, Shadows = false }
-- a patio heater: an ember light's colour and brightness, a table's reach; it flickers (the client motion script)
Kit.Light.PatioHeater =
	{ class = "PointLight", Color = Kit.LightColorEmber, Brightness = 1.2, Range = 8, Shadows = false }
-- a light string's one real light (the user's answer: glow plus about six lights along the strings; a README section
-- 9 terrace exception): soft and wide, a fixture's warm white
Kit.Light.StringLight = { class = "PointLight", Brightness = 0.5, Range = 12, Shadows = false }
-- a cabana lantern: a candle's fire colour, a small reach; it flickers
Kit.Light.CabanaLantern =
	{ class = "PointLight", Color = Kit.LightColorEmber, Brightness = 0.6, Range = 6, Shadows = false }
-- finishes
Kit.Finish.LawnTop = Kit.Palette.Oak -- the lawn's low tables (the game table, the cabanas'): the portal's oak
Kit.Finish.LawnTrim = Kit.Palette.Brass -- their inlay; the floor cushions' tassels
Kit.Finish.LawnSeat = Kit.Finish.Upholstery -- the lawn's floor cushions and the loungers' cushions: the portal's cream
Kit.Finish.LawnPiping = Kit.Finish.MainSeat -- their welts: the main floor's oatmeal, a quiet line on the cream
Kit.Finish.CabanaFanFrame = Kit.Palette.Oak -- the cabana fans: oak, as the cabanas
Kit.Finish.CabanaFanBlade = Kit.Finish.Upholstery -- their blade panels: the cabana's cream, opaque
-- the terrace blankets: charcoal wool, not the cream, because a cream throw would vanish against the oatmeal seats,
-- the cream cabanas and the pale paving; the charcoal reads as a warm wool throw at dusk
Kit.Finish.TerraceThrow = Kit.Palette.CharcoalWool
Kit.Finish.Sacking = Kit.Finish.MainSeat -- the rice sacks: a woven oatmeal
Kit.Finish.Ripple = Kit.Palette.Water -- the ripple sheets: the water's own glass (made nearly clear)
Kit.Finish.Herbs = { Kit.Palette.Greens, Kit.Palette.Foliage, Kit.Palette.Lawn } -- the herb box's clumps, in turn
-- the terrace drinks cart (phase 6b2, brief 23 item 2; docs/detail-notes/6b-design.md decisions 25, 29, 59): a 2100
-- pojangmacha stall in brass and black under a warm canopy on Plan's CART_* footprint (Service.cart): a black counter
-- with a black-stone top in a brass edge over two glass-front fridges (soju, makgeolli) at its ends, tea urns and a
-- broth pot on its back half, the order tablet's place at its north end, a gabled black frame on brass shoes under an
-- oatmeal canopy with a hidden warm light, and counter stools on the guest side
do
	local d = Kit.Detail
	d.CART_FRAME_IN = 0.1 -- the canopy frame's outer faces in from the plan's footprint: off the planter's face
	d.CART_POST = 0.25 -- the gables' square section (posts and rafters)
	d.CART_RAIL = 0.16 -- the rails' square section between the gables (eaves, ridge pole): lighter than the
	-- gables, each ending on a gable's inner face at its turn
	d.CART_HEADROOM = 2 -- the eaves' underside over a standing head (Plan.AVATAR_H)
	d.CART_RISE = 1.8 -- the ridge over the eaves: a low gable, as a street stall's tent
	d.CART_CANOPY_OVER = 0.6 -- the canopy past the frame along its slope at the eaves, and past the gables
	d.CART_VALANCE_H = 0.6 -- the valance hanging under each eave's edge
	d.CART_COLLAR_Z = 1.2 -- each post's brass collar over the floor: about a stool's footrest
	d.CART_COLLAR_H = 0.15 -- its height
	d.CART_OVERHANG = 1 -- the counter top past the body on the guest (west) side: knee room at the stools
	d.CART_TOP_T = 0.2 -- the counter top's thickness, its brass edge's height
	d.CART_EDGE = 0.12 -- the brass edge's width round the top
	d.CART_TOP_OVER = 0.1 -- the top's lip past the body and the fridges at the ends and the back
	d.CART_FRIDGE_D = 1.8 -- each end fridge's depth along the counter
	d.CART_FRIDGE_BASE = 0.6 -- its solid base over its kick (a vitrine's, lower): two tiers of bottles fit under the top
	d.CART_FRIDGE_SHELVES = 1 -- its shelves: bottles on the base and on the shelf
	d.CART_FRIDGE_ROWS = 2 -- rows of bottles on each tier, front and back
	d.CART_WARE = 3 -- pieces in a row on the counter's back half: a tea urn, the broth pot, a tea urn
	d.CART_URN_R = 0.4 -- a tea urn's body radius
	d.CART_URN_H = 1.1 -- its body's height
	d.CART_URN_FOOT = 0.12 -- its brass foot ring's height (a little wider than the body)
	d.CART_URN_LID_H = 0.12 -- its black lid's height
	d.CART_URN_KNOB = 0.12 -- the lid's brass knob: side and height
	d.CART_TAP_L = 0.3 -- the tap's spout out from the body, toward the guests
	d.CART_TAP_W = 0.08 -- its section
	d.CART_TAP_Z = 0.3 -- its height over the urn's foot
	d.CART_DRIP_W = 0.4 -- the drip tray under the tap: across
	d.CART_DRIP_T = 0.05 -- its thickness
	d.CART_POT_R = 0.55 -- the broth pot's radius
	d.CART_POT_H = 0.6 -- its height
	d.CART_POT_BAND = 0.05 -- its brass band's height, the band its own height under the rim
	d.CART_BROTH_T = 0.03 -- the broth's surface: a thin disc on the pot, a collar's width inside its rim
	d.CART_LADLE_R = 0.03 -- the ladle's handle radius
	d.CART_LADLE_L = 0.5 -- the ladle handle's run toward the back, from the pot's middle (it leans out over the rim)
	d.CART_LADLE_RISE = 0.6 -- its top over the broth
	d.CART_TABLET_PAD = 0.04 -- the brass pad under the tablet's stand, inlaid on the top (its slot)
	d.CART_LIGHT_DROP = 0.3 -- the canopy light's hidden carrier under the ridge pole
	d.CART_GLASSES = 4 -- upturned glasses on the tray at the south end of the guest side
	d.CART_GLASS_TRAY = 1.2 -- that tray's side
end
-- the cart's hidden warm light under the canopy's ridge: a lantern's glow on the fabric and the counter, the reach of
-- the stall; no shadows (behind fabric, as the terrace's others)
Kit.Light.CartCanopy = { class = "PointLight", Brightness = 0.8, Range = 12, Shadows = false }
Kit.Finish.CartBody = Kit.Palette.Hood -- the stall's body, fridge cases and frame: matte black
Kit.Finish.CartTrim = Kit.Palette.Brass -- its brass: the counter's edge, foot rail, shoes, collars, urns
Kit.Finish.CartTop = Kit.Palette.BlackStone -- the counter top: the dark stone
Kit.Finish.CartCanopy = Kit.Palette.OatmealLinen -- the canopy and valance: the warm oatmeal, opaque, lit from below
Kit.Finish.CartSeat = Kit.Palette.CharcoalWool -- the stools' cushions: the terrace throws' charcoal wool
Kit.Finish.CartBroth = { Kit.Palette.Ceramic[1], Kit.Palette.Oak[2] } -- the broth: a pale gold, as Onggi composes
-- the cart's names: its chunk (SeatGroups leaves its stools to players: Kit.Npc.Unseated), and its tablet place's
-- menu place, key and title (Kit.Food.Table's TabletPlace names, docs/detail-notes/6b2/interfaces.md item 16)
Kit.Cart = {
	Model = "DrinksCart",
	Place = "Cart",
	Key = "Cart_1",
	Name = "DRINKS CART", -- the MENU's title row (README's "the terrace drinks cart")
}
-- the seats that order at the cart (decisions 29, 68; brief 23 answer 11: one menu, each group its own TABLE), each a
-- Building zone ("<System>.<Zone>") and, where only some of its seats count, a pattern the Seat's outermost Model under
-- the zone matches. Home: the cart's own stools in the terrace zone that builds the cart, Key's tablet place (on the
-- cart). Serves: the groups its bartender walks drinks to, each its own tablet place with no tablet (key, title): the
-- wind portal's loungers (not the benches) and the hall lounge. Build.placeSeats names their seats;
-- Kit.Npc.Errands.CartDrinks walks to Serves
Kit.Cart.Home = { zone = "Portal.Terrace", holder = "^" .. Kit.Cart.Model .. "$" }
Kit.Cart.Serves = {
	{ key = "Cart_Garden", name = "WIND PORTAL", zone = "Portal.Garden", holder = "^Lounger_" }, -- README's "Wind portal"
	{ key = "Cart_Lounge", name = "HALL LOUNGE", zone = "Main.Lounge" }, -- decision 25's "hall lounge"
}
-- (section end: Build/Service)
-- ======================================================================================================

-- ======== phase 5c3, Build/Circulation: its Kit.Detail, Kit.Light and Kit.Motion entries (Kit.X.NAME = value) ========
-- (section start)
-- Restrooms, lift lobbies, the stair's detail and the signs (Build/Circulation; restrooms.md §4–§6, brief 08 item
-- 23.1a). This section runs before phase 5c2's entries below, so it derives only from the main table and Plan.
do
	local d = Kit.Detail
	-- the restroom pairs (Plan RR_*): shell, linings, ceilings
	d.RR_LINING_T = 0.1 -- the stone veneer lining each restroom's walls; it stands inside the plan's room rect
	d.RR_CAP_T = d.LOBBY_CEILING_T -- the main block's top cap over its ceilings: a ceiling slab's thickness
	d.RR_CASING_W = d.MULLION -- the brass casing round a restroom door's outside: a mullion's face, as architecture's
	d.RR_CASING_D = d.RECESS -- the casing's stand off the wall face
	d.RR_THRESHOLD_T = d.BRASS_LINE_D -- the brass threshold strip's rise over the floor at each restroom door
	-- stalls (Plan RR_STALL_D deep, at least RR_STALL_W wide)
	d.RR_STALL_T = 0.15 -- stall partition, front and door panel thickness: a compact laminate panel
	d.RR_STALL_GAP = 0.6 -- the gap under the partitions, fronts and doors
	d.RR_STALL_TOP = Plan.AVATAR_H + 1 -- their top: a stud over a standing avatar's head, so the head stays hidden
	d.RR_STALL_DOOR = 3 -- a stall door's width: the door render_plan's RR_STALL_W ("a stall door of 3 plus its
	-- jambs") is sized round
	assert(d.RR_STALL_DOOR < Plan.RR_STALL_W, "Kit: a stall door is wider than the narrowest stall")
	d.RR_STALL_AJAR = 45 -- degrees a stall door stands open into its stall: parked half open, static
	d.RR_HEADRAIL = 0.15 -- the brass headrail over the stall fronts: square section
	d.RR_HOOK = 0.15 -- a stall's coat hook: a brass block on the partition, square
	d.RR_HOOK_Z = Plan.AVATAR_H -- its height: a standing avatar's reach
	d.RR_ROLL = 0.4 -- a toilet-roll holder: a brass box this square on the stall's side
	d.RR_ROLL_Z = Plan.SEAT_Z + 1 -- its centre: a stud over the seat, at a seated hand
	-- the WC (one per stall, against its back wall, facing the door)
	d.WC_W = 1.2 -- the pan's width
	d.WC_D = 2 -- the pan's reach off the back wall, cistern included
	d.WC_CISTERN_D = 0.6 -- the cistern's depth off the back wall
	d.WC_CISTERN_H = Plan.TABLE_TOP_Z + 0.5 -- the cistern's top: a little over a table top, under a seated back
	d.WC_SEAT_T = 0.1 -- the seat ring on the pan, its top at Plan.SEAT_Z (a seated R15's seat)
	-- the vanity (Plan RR_VANITY_D deep), its basins (one per RR_BASIN_PITCH) and the backlit mirror
	d.RR_VANITY_Z = (Plan.TABLE_TOP_Z + Plan.COUNTER_Z) / 2 -- the counter's top: between a table and a bar counter,
	-- where a standing avatar's hands reach a basin
	d.BASIN_W = 1.4 -- a stone vessel basin, square on the counter
	d.BASIN_H = 0.4 -- its height over the counter
	d.BASIN_BOWL = 0.2 -- the bowl's rim width: the dark bowl inset this far from the basin's sides
	d.SPOUT_H = 0.8 -- the brass wall tap's spout over the counter, out of the lining to the basin's middle
	d.SPOUT_T = 0.1 -- the spout's square section
	d.RR_MIRROR_GAP = 0.4 -- the mirror's foot over the spout
	d.RR_MIRROR_HALO = d.PLAQUE_HALO -- the mirror's lit halo beyond its frame, glowing on the wall (backlit)
	-- accessories
	d.TOWEL_W = 1 -- the paper-towel cabinet on the wall beyond the vanity: width
	d.TOWEL_H = 1.4 -- its height
	d.TOWEL_D = 0.4 -- its depth off the wall
	d.BIN_W = 1 -- the waste bin under the towel cabinet, square
	d.BIN_H = 2 -- its height
	d.SOAP_W = 0.25 -- a soap dispenser beside each tap, square
	d.SOAP_H = 0.6 -- its height over the counter
	d.POWDER_BENCH_L = 2 * Plan.SEAT_PITCH -- the lower pair's powder bench: two seats long, on the outer wall
	d.POWDER_BENCH_D = 2 * d.SEAT_T + 1 -- its depth: a seat and its frame
	-- the lift lobbies (Plan LOBBY_*, J2)
	d.LIFT_FRAME_W = d.MULLION -- the brass architrave round each lift door: a mullion's face
	d.LIFT_FRAME_D = 2 * d.RECESS -- its stand off the lobby wall (restrooms.md §4: about 0.3 proud)
	d.CONSOLE_Z = Plan.COUNTER_Z -- the lobby console's top: a host desk's height
	-- the stair (J3)
	d.CAP_RAIL_W = 2 * d.GLASS_T -- the brass cap rail on every stair guard: twice the glass, so it reads as a rail and
	-- overhangs each face by half a glass (a hand's grip)
	d.CAP_RAIL_H = d.MULLION -- its height: a mullion's face
	d.PENDANT_GLOBE = 1.6 -- an opal globe's diameter
	d.PENDANT_GLOBES = 5 -- globes in the landing pendant's cluster
	d.PENDANT_SPREAD = 1.6 -- globes stand round a circle this far from the pendant's axis (one on it)
	d.PENDANT_STEP = 1.2 -- each globe hangs this much lower than the one before
	d.PENDANT_ROD = 0.06 -- the brass rods' square section, from one canopy plate at the soffit
	d.PENDANT_CANOPY = 2 * d.PENDANT_SPREAD + d.PENDANT_GLOBE -- the canopy plate: wide enough for every rod
	-- signs (restrooms.md §5): brass plates with BlackStone text in SIGN_FONT, as sharp as the wordmark's
	d.SIGN_T = d.WORDMARK_T -- a plate's thickness: as the wordmark plate
	d.SIGN_LINE = 0.24 -- a text line's height: quieter than the ECLIPSE plaque's PLAQUE_TEXT
	d.SIGN_LEADING = 1.4 -- a line's pitch as a multiple of its height
	d.SIGN_MARGIN = 0.15 -- the plate's margin round its text
	d.SIGN_W = 2.4 -- a door, fire-stair, floor or staff plate
	d.SIGN_WIDE_W = 3.6 -- the stair plates: fits "150층  화 HWA  ECLIPSE" at SIGN_LINE; and the most the lobby's
	-- directory takes (it fills the lobby's 4 of wall west of the core door less a margin)
	-- the lobby's directory (brief 19 items 4 and 10, the user: "Two columns"): the title over two columns, each floor's
	-- number beside its venues, one venue to a row, the text sized from the plate's width
	d.DIRECTORY_FILL = 0.106 -- its line's height per stud of the plate's width: a line of about 0.33 on the
	-- lobbies' 3.1-wide plate (the user's "about 0.33 stud"), where the widest row, the
	-- title "달빛 MOONLIGHT" (about 7.3 em in SIGN_FONT), fits the plate less its margins
	d.DIRECTORY_KEY = 0.36 -- the floor numbers' column, a share of the text's width: "151층" (about 2 em) and
	-- a line's gap; the venues' column the rest, where "ECLIPSE" (about 3.7 em) fits
	d.SIGN_SMALL_W = 1.2 -- the HWA plate on the host desk's end
	d.FLOOR_SIGN_LINE = 0.5 -- the lobby's floor number: its larger lines
	d.SIGN_OVER_HEAD = 1 -- a sign over a door head: its foot this far over DOOR_H (clear of a casing, under
	-- the hall's hanji field at DOOR_H + BAND)
	d.FLOOR_NUMBER_LOWER = 150 -- the lower floor's tower floor (the user, item 23.6): about 600 m at about 4 m a floor
	d.FLOOR_NUMBER_MAIN = d.FLOOR_NUMBER_LOWER + 1
end
-- The restrooms' hidden downlight, one per room over its aisle: from LOBBY_H a Range of 16 reaches the floor with
-- margin; a lobby ceiling's brightness spread over a smaller room; no shadows, as every light 5c3 adds.
Kit.Light.RestroomDown =
	{ class = "SurfaceLight", Face = Enum.NormalId.Bottom, Brightness = 1, Range = 16, Angle = 90, Shadows = false }
-- The stair's landing pendant: a warm light in two of its opal globes, reaching the landing (DOOR_H below the
-- pendant, plus the flights' fall); no shadows, as every light 5c3 adds (the globes hold the light and cast none).
Kit.Light.StairGlobe = { class = "PointLight", Brightness = 1, Range = 24, Shadows = false }
-- Finishes (aliases of palette entries)
Kit.Finish.RestroomBlock = Kit.Palette.BlackStone -- the main block's walls, cap and the lower pair's partition core
Kit.Finish.RestroomLining = Kit.Palette.Stone -- the rooms' wall linings and ceilings: the hall's warm stone, pale
Kit.Finish.RestroomFront = Kit.Finish.RoomWall -- the lower pair's new front: walnut, as the private rooms' shell
Kit.Finish.RestroomDoor = Kit.Palette.Walnut -- restroom door leaves and the stall doors
Kit.Finish.Stall = Kit.Palette.BlackStone -- the stall partitions and fronts: dark stone, as the vanity
Kit.Finish.RestroomTrim = Kit.Palette.Brass -- casings, thresholds, pulls, the headrail, hooks, holders, taps
Kit.Finish.Vanity = Kit.Palette.BlackStone -- the dark stone vanity counter
Kit.Finish.Basin = Kit.Palette.Stone -- the pale stone vessel basins
Kit.Finish.BasinBowl = Kit.Palette.Water -- the bowl's dark wet inside
Kit.Finish.Wc = Kit.Palette.Ceramic -- the WCs
Kit.Finish.RestroomMirror = Kit.Palette.Water -- the vanity mirror: opaque dark reflective glass
Kit.Finish.MirrorGlow = Kit.Palette.Glow -- its halo and the hidden sheet carrying its light
Kit.Finish.RestroomAccessory = Kit.Palette.Stainless -- towel cabinet, bin, soap dispensers
Kit.Finish.LobbyBench = Kit.Palette.Walnut -- the lower restrooms' powder bench
Kit.Finish.PlanterBox = Kit.Palette.Walnut -- the house's walnut planters' box, lip and soil
Kit.Finish.PlanterLip = Kit.Palette.Brass
Kit.Finish.PlanterSoil = Kit.Palette.Bark
-- the lift door leaves, landing and car: dark graphite stainless, brushed (the user's, 2026-10-30)
Kit.Finish.LiftDoorDark = { M.Metal, rgb(62, 64, 67) }
Kit.Finish.LiftDoorSeam = Kit.Palette.Hood -- the reveal between a lift door's leaves (Kit.Lifts.Seam): matte
-- black, darker than the leaves, so it reads as a shadow line
Kit.Finish.LiftFrame = Kit.Finish.LiftDoorDark -- the lift doors' architraves: the leaves' graphite, one dark portal
-- The moons' bezel (brief 15 item 35; Build/Moon builds it round every moon): a slim mounting ring in the lift doors'
-- dark brushed stainless, following the jar's lopsided outline (a disc round each half, BezelW past it), its face
-- BezelD behind the jar's base discs' faces
Kit.Finish.MoonBezel = Kit.Finish.LiftFrame
Kit.Moon.BezelW = Kit.Detail.LIFT_FRAME_W / 2 -- half the lift doors' architrave: slim on the lift halls' small moons
Kit.Moon.BezelD = 2 * Kit.Detail.COPLANAR_SET -- past the lower base disc's face (COPLANAR_SET behind the upper's)
-- A moon's outer reach from its centre at radius R (the farthest point of its halves' discs, and the bezel round
-- them), and the radius R whose reach is `extent`: the size a caller fits a moon and its bezel into a frame or bay by.
local MOON_REACH = 0
for _, h in { Kit.Moon.Upper, Kit.Moon.Lower } do
	MOON_REACH = math.max(MOON_REACH, math.sqrt(h[1] * h[1] + h[2] * h[2]) + h[3])
end
function Kit.Moon.reach(R)
	return R * MOON_REACH + Kit.Moon.BezelW
end
function Kit.Moon.radius(extent)
	return (extent - Kit.Moon.BezelW) / MOON_REACH
end
-- the hall's moon (and G's, Hall.moonField): its bezel MOON_CLEAR inside the oak members round its bay (the grid lines
-- at the moon's square, MOON_D)
Kit.Detail.MOON_CLEAR = Kit.Detail.HANJI_W -- a grid member's width clear, as the lift halls' MOON_GAP
Kit.Detail.MOON_R = Kit.Moon.radius(Kit.Detail.MOON_D / 2 - Kit.Detail.HANJI_W / 2 - Kit.Detail.MOON_CLEAR)
Kit.Finish.LiftHeadInfill = Kit.Finish.LobbyWall -- the lobby wall over each landing door's head (Core.floor)
-- the lift doors' held strips (Kit.Lifts.HeldStrip): Neon, dark at rest (black Neon gives no glow), pulsed to amber,
-- the one warm warning light on the doors (the user's, 2026-10-30)
Kit.Finish.LiftHeldOff = { M.Neon, Kit.Palette.Black[2] }
Kit.Finish.LiftHeldLit = { M.Neon, rgb(255, 150, 30) }
Kit.Finish.LiftCarWall = Kit.Palette.Stainless -- the lift cars' walls (sides, back, front wall and head): brushed stainless
Kit.Finish.LiftCarCeiling = Kit.Palette.Stainless -- the lift cars' ceilings
Kit.Finish.LiftCarDiffuser = Kit.Palette.LedWhite -- the cab's ceiling diffuser, the same cool white as its light (Kit.Light.LiftCar)
Kit.Finish.LiftCarDoor = Kit.Finish.LiftDoorDark -- the lift cars' door leaves: one part each, so dark on both faces
Kit.Finish.LiftJamb = Kit.Finish.LiftCarWall -- the car's front wall beside its door (CarJamb)
-- the lifts' own button plates (LiftBuild: the landings' call panels and the cars' panels; Kit.Lifts.Button)
Kit.Finish.LiftButtonPlate = Kit.Palette.Water -- the faceplates: black glass, the house's smoked mirror
Kit.Finish.LiftButtonBezel = Kit.Finish.LiftDoor -- the bezel round each faceplate: the lifts' brass
-- the displays' screens and the button caps: Kit.Display.Glass in a plain material (Hood's), as their LED marks are
-- SurfaceGuis drawn on them
Kit.Finish.LiftScreen = { Kit.Palette.Hood[1], Kit.Display.Glass }
Kit.Finish.LiftButton = Kit.Finish.LiftScreen -- the round button caps
-- a button's ring at rest and lit: Kit.Display's Ring at its RingTransparency, and RingLit, in the LED's own lit
-- material (Palette.LedWhite's)
Kit.Finish.LiftButtonRing = { Kit.Palette.LedWhite[1], Kit.Display.Ring, Transparency = Kit.Display.RingTransparency }
Kit.Finish.LiftButtonLit = { Kit.Palette.LedWhite[1], Kit.Display.RingLit }
Kit.Finish.SignPlate = Kit.Palette.Brass -- every sign plate but the exit signs
Kit.Finish.SignText = Kit.Palette.BlackStone -- its lettering
Kit.Finish.ExitText = Kit.Palette.Ceramic -- the exit signs' white lettering on ExitSign
Kit.Finish.CapRail = Kit.Palette.Brass -- the stair guards' cap rail
Kit.Finish.Nosing = Kit.Palette.Glow -- the treads' lit nosings: warm Glow, no lights
Kit.Finish.PendantGlobe = Kit.Finish.ShaftCore -- the opal globes: the light shaft's cream lantern core
Kit.Finish.PendantRod = Kit.Palette.Brass
-- item 25 (5c2 follow-ups)
-- The HWA lower private rooms' hidden downlight, one per room and one per bay where a column splits a room
-- (Plan.ROOM_DOWNLIGHTS), a dim warm fill for rooms the hoods alone leave dark: in Kit.LightColor, the one warm
-- temperature; half the seating downlights' brightness, as the
-- walkways', so the hoods stay the brightest pools in a room; their Range, which reaches the floor from
-- Z_LOWER_CEIL; a 90 degree cone, which pools about Z_LOWER_CEIL in radius on the floor, so one light reaches a
-- room's walls; no shadows, as every light 5c3 adds. HoodLight stays as it is.
Kit.Light.RoomDown = {
	class = "SurfaceLight",
	Face = Enum.NormalId.Bottom,
	Brightness = Kit.Light.HwaDown.Brightness / 2,
	Range = Kit.Light.HwaDown.Range,
	Angle = 90,
	Shadows = false,
}
-- The stone pots' and stockpots' steam texture (Props.steam): the engine's own Smoke texture, a soft grey puff that
-- ships with Roblox (no upload), in place of a ParticleEmitter's default sparkle
Kit.Motion.SteamTexture = "rbxasset://textures/particles/smoke_main.dds"
-- A private room's wall faces as roomLoop (Build) walks them, counter-clockwise from the south-west corner: their
-- indices name a room's front (its screen) and back wall to roomTrim. A north room's front is its south face and its
-- back its north; a west room's front its east face and its back its west.
Kit.Detail.ROOM_FACE_S = 1
Kit.Detail.ROOM_FACE_E = 2
Kit.Detail.ROOM_FACE_N = 3
Kit.Detail.ROOM_FACE_W = 4
-- (section end: Build/Circulation)
-- ======================================================================================================

-- ======== phase 5c3, Build/Architecture: its Kit.Detail, Kit.Light and Kit.Motion entries (Kit.X.NAME = value) ========
-- (section start)
-- The main floor's architecture detail (I2-I6, I9, I10, entrance inlays and mats). It also reads the sizes 5c2 set
-- for these items (PANELLING_*, SKIRTING_*, CROWN_*, CLAD_*, SERVICE_*, THRESHOLD_T). That block runs after this
-- section, so the sizes derived from them are worked out in Build/Architecture.
do
	local d = Kit.Detail
	-- I2 walnut panelling: slats on a dark backing, a brass line in each gap, a brass cap on top
	d.PANELLING_PITCH = 1.5 -- slats about this far apart (the brief's pitch)
	d.PANELLING_CAP_H = d.BRASS_LINE_D -- the brass cap's height on the panelling's top, flush with the slats' face
	-- I4 door hardware
	d.CASING_W = d.MULLION -- a door casing's members: as the facade's mullions
	d.CASING_PROUD = d.RECESS -- a casing past whatever it frames (the wall, or the skirting where panelled)
	d.HARDWARE_T = d.DOOR_PULL_R -- a kick or push plate's thickness on its leaf, and a push bar's half section
	d.PUSH_PLATE_W = 0.4 -- a swing leaf's push plate: width
	d.PUSH_PLATE_H = 1.6 -- and height, centred at counter height
	d.PANIC_BRACKET = 2 * d.DOOR_PULL_SET -- a fire door's push bar end bracket: square, as deep as the bar stands off
	-- I5 column cladding: the stone base and two brass bands, the upper on the wall datum
	d.CLAD_BAND_UPPER = d.WALL_DATUM -- the upper band's top over the floor
	-- I6 ceiling services (Fitout.ceilingService) on a grid under the rafts and the soffit (no plan constant on the
	-- main floor: the grid derives from the paving's)
	d.SERVICE_PITCH = 2 * Plan.PAVING -- the grid's pitch: every second paving joint, as the soffit's light lines
	d.SERVICE_ORIGIN = Plan.PAVING -- its first line from the plate's south-west corner: half a pitch, so no point
	-- lands on a ring column's centre line
	d.SERVICE_CLEAR = Plan.HOOD_R -- a point's least distance from a hood's rod: never over a hood's canopy
	-- I10 mullion detail per bay: a stone sill at the glass's foot, a shade pocket at its head, the blind rolled up
	-- under the pocket
	d.SILL_H = d.MULLION -- the inner sill's height: level with the facade's own sill bar
	d.SILL_D = d.MULLION -- its depth in from the mullions' inner face
	d.BLIND_ROLL = 0.35 -- the rolled blind's square section
	d.POCKET_H = 2 * d.BLIND_ROLL -- the shade pocket's height under the soffit: twice the roll, which it houses
	d.POCKET_D = d.BLIND_ROLL + d.MULLION -- its depth in from the mullions: the roll and a lip
	-- entrance inlays (both sides of both sliding openings) and the mat in front of the core door
	d.INLAY_D = 5 -- an inlay's depth each side of its threshold: a stride and a half
	d.INLAY_LINE = 0.15 -- its outer brass line's width
	d.INLAY_INNER = d.INLAY_LINE / 2 -- its inner brass line's: half, so the joints gate reads the two rings apart
	d.INLAY_BORDER = 1 -- the inner rings' distance in from the outer ring and the threshold: the two
	-- inner rings stand over JOINT_REACH apart, and each side's is over it wide
	d.ENTRANCE_MAT_D = 4 -- the core door's mat: one stride deep
end
Kit.Finish.PanelSlat = Kit.Palette.Walnut -- I2 slats: walnut against the pale stone and oak
Kit.Finish.PanelBack = Kit.Palette.Hood -- the backing behind them: matte black, so the slats read
Kit.Finish.ArchTrim = Kit.Palette.Brass -- brass lines, caps, bands, casings, thresholds, inlay lines, hardware
Kit.Finish.Skirting = Kit.Palette.BlackStone -- I3 skirting: black stone, as the floor's other accents
Kit.Finish.Crown = Kit.Palette.Oak -- I3 crown at the soffit: oak, as the rafts under it
Kit.Finish.ServiceCasing = Kit.Palette.Stainless -- the service lift's casing: as its stainless leaves
Kit.Finish.ColumnBase = Kit.Palette.BlackStone -- I5 column bases
Kit.Finish.ServiceTrim = Kit.Palette.Stainless -- I6 sprinklers
Kit.Finish.ServiceBody = Kit.Palette.Ceramic -- I6 detectors and the speakers' and diffusers' plates: pale glazed white
Kit.Finish.ServiceGrille = Kit.Palette.Grate -- I6 speaker grilles and diffuser faces
Kit.Finish.Sill = Kit.Palette.BlackStone -- I10 sills
Kit.Finish.ShadePocket = Kit.Palette.Fin -- I10 shade pockets: dark bronze, as the mullions
Kit.Finish.Blind = Kit.Palette.OatmealLinen -- I10 rolled blinds: the main floor's linen
Kit.Finish.InlayField = Kit.Palette.BlackStone -- the inlays' outer field
Kit.Finish.InlayCentre = Kit.Palette.Stone -- their centre: the warm floor stone, framed
Kit.Finish.Mat = Kit.Palette.CharcoalWool -- entrance mats: dark wool
-- (section end: Build/Architecture)
-- ======================================================================================================

-- HWA lower and UMBRA furniture, fittings and dressing (phase 5c2; furniture-design.md). One entry per value, each with
-- its reason; derived where it relates to an existing value.
do
	local d = Kit.Detail
	-- the Korean modern chair (A1, A2): legs, aprons and stretchers as the counter stool's
	d.CREST_H = 0.3 -- crest rail's height at the back's top
	d.CREST_T = d.STRETCHER -- its thickness: a stretcher's, so the back reads as one frame
	d.CREST_ARC = 0.125 -- the fraction of a turn the crest curves through: an eighth, bowed back inside the chair
	d.CREST_SEGS = 4 -- mitred pieces round the crest's curve
	d.BACK_RAIL_H = 0.2 -- the mid rail under the back cushion, over the seat
	d.WEAR_INSET = 0.3 -- an A6 sit-zone panel in from its cushion's edges
	d.ARM_W = 0.25 -- a chair arm's width
	d.ARM_T = d.STRETCHER -- its thickness under the cap: a stretcher's
	d.ARM_CAP_T = 0.06 -- the padded cap on an arm
	d.CHAIR_ARM_RISE = (Plan.TABLE_TOP_Z - Plan.SEAT_Z) / 2 -- an arm's top over the seat: half way to a table top's
	-- underside, so the arms slide under the top
	-- the detailed grill table (A7-A10) and hood (item 7)
	d.GRILL_WELL_MARGIN = 0.25 -- the stainless well plate's square beyond the grill's hole, each way
	d.GRILL_KNOB_R = 0.1 -- a burner knob's radius on the gas cabinet's end
	d.GRILL_KNOB_L = 0.12 -- its length out of the cabinet
	d.GRILL_KNOB_SET = 0.5 -- the knobs' centres under the top's underside
	d.GRILL_DRAWER_D = 1.2 -- an end drawer's depth along the table (A9)
	d.GRILL_DRAWER_H = 0.35 -- its height under the top
	d.GRILL_DRAWER_INSET = 0.6 -- its front in from each long edge
	d.BAG_HOOK_W = 0.2 -- a bag hook's plate under the top (A10)
	d.BAG_HOOK_DROP = 0.35 -- the hook's prong down from the top's underside
	d.HOOD_BAFFLE_H = 0.2 -- the detailed hood's inner baffle ring under the diffuser: height
	d.HOOD_BAFFLE_W = 0.2 -- and width in from the hood's wall
	d.HOOD_FILTER_PITCH = 0.45 -- filter grille bars under the baffle, this far apart
	d.HOOD_DUCT_R = 0.5 -- the lowest telescoping duct section's radius over the hood
	d.HOOD_DUCT_STEP = 0.08 -- each section up this much narrower
	d.HOOD_DUCT_SECTIONS = 3 -- duct sections over half the rod's length
	-- the full banchan spread (B1, B4, B6, B7, B8) and the props
	d.SPOON_L = 0.9 -- spoon length, lying across the table
	d.SPOON_BOWL_R = 0.1 -- its bowl's radius
	d.SPOON_W = 0.05 -- its handle's width
	d.SPOON_T = 0.03 -- its thickness
	d.REST_L = 0.3 -- chopstick rest length, along the table
	d.REST_W = 0.12 -- its width
	d.REST_H = 0.06 -- its height: the chopsticks lie on it
	d.RICE_BOWL_R = 0.3 -- a stainless rice bowl's radius
	d.RICE_BOWL_H = 0.25 -- its height over the foot
	d.CUP_R = 0.18 -- a stainless water cup's radius
	d.CUP_H = 0.35 -- its height
	d.BASKET_R = 0.35 -- the ssam basket's radius
	d.BASKET_H = 0.15 -- its height
	d.LETTUCE_LEAVES = 3 -- lettuce leaves laid in it
	d.LETTUCE_L = 0.55 -- a lettuce leaf's length
	d.LETTUCE_W = 0.35 -- its width
	d.LETTUCE_T = 0.03 -- its thickness
	d.LETTUCE_FAN = 30 -- degrees each leaf turns past the one under it
	d.SAUCE_R = 0.14 -- a sauce dish's radius
	d.SAUCE_H = 0.08 -- its height
	d.SAUCE_PITCH = 2 * d.SAUCE_R + d.SEAM_W -- the sauce trio's dishes this far apart: a seam between them
	d.PLATTER_L = 0.9 -- the meat platter's length along the table: it fits between two places' cups
	d.PLATTER_W = d.SLICE_L -- its width: as a slice is long, the slices laid across it
	d.PLATTER_SLICES = 4 -- slices fanned on it
	d.SCISSORS_L = 0.7 -- kitchen scissors' length
	d.SCISSORS_W = 0.08 -- a blade's width
	d.SCISSORS_T = 0.03 -- a blade's thickness
	d.SCISSORS_OPEN = 20 -- degrees the blades stand open
	d.CALL_R = 0.15 -- the call button's base radius (B5)
	d.CALL_H = 0.06 -- its height
	d.NAPKIN_L = 0.6 -- the napkin box's length (B7)
	d.NAPKIN_W = 0.4 -- its width
	d.NAPKIN_H = 0.3 -- its height
	d.NAPKIN_TUFT = 0.15 -- the tissue standing out of it
	d.UTENSIL_BOX_L = 0.7 -- the utensil box's length (B8): it fits the end of the table
	d.UTENSIL_BOX_W = 0.35 -- its width
	d.UTENSIL_BOX_H = 0.35 -- its height
	d.MENU_CARD_W = 0.5 -- the standing menu card's width (B6)
	d.MENU_CARD_H = 0.7 -- its height
	d.MENU_CARD_T = 0.03 -- its thickness
	d.MENU_CARD_BASE = 0.15 -- its slotted base's depth (half as high)
	d.NUMBER_BASE_R = 0.12 -- the table number's stand (L2): base radius
	d.NUMBER_BASE_T = 0.03 -- base thickness
	d.NUMBER_STEM_R = 0.02 -- stem radius
	d.NUMBER_STEM_H = 0.35 -- stem height
	d.NUMBER_PLATE_W = 0.3 -- the number plate's width
	d.NUMBER_PLATE_T = 0.03 -- its thickness
	d.NUMBER_PLATE_H = 0.2 -- its height
	d.SHOT_R = 0.08 -- a soju shot glass's radius (B4)
	d.SHOT_H = 0.15 -- its height
	d.SETTING_GAP = 0.1 -- between the pieces in a row across a table's end
	d.TRIVET = 0.8 -- the dolsot's walnut trivet, square: it fits between two places' cups
	d.TRIVET_T = 0.05 -- its thickness
	d.DOLSOT_R = 0.32 -- the stone pot's radius
	d.DOLSOT_H = 0.3 -- its height
	d.ONGGI_SHOULDER = 0.75 -- an onggi jar's shoulder as a fraction of its radius
	d.ONGGI_LID = 0.6 -- its lid as a fraction of its radius
	d.ONGGI_LID_H = 0.08 -- its lid's height
	d.DECANTER_W = 0.35 -- a square decanter's side
	d.DECANTER_H = 0.5 -- its body's height
	d.STOPPER_R = 0.08 -- its stopper's radius
	d.STOPPER_H = 0.12 -- its stopper's height
	d.CIGAR_L = 0.8 -- a cigar box's length
	d.CIGAR_W = 0.5 -- its width
	d.CIGAR_H = 0.25 -- its height
	d.CARD_L = 0.35 -- a playing card's length
	d.CARD_W = 0.25 -- its width
	d.CARD_T = 0.01 -- one card's thickness
	d.CARD_DECK_H = 0.1 -- the deck's height
	d.CHIP_R = 0.1 -- a poker chip's radius
	d.CHIP_H = 0.2 -- the tallest stack
	d.CHIP_STEP = 0.05 -- each next stack this much shorter
	d.GRAMO_W = 0.9 -- the gramophone's body, square (F2)
	d.GRAMO_H = 0.35 -- its height
	d.GRAMO_PLATTER_R = 0.35 -- its turntable's radius
	d.GRAMO_CRANK = 0.25 -- the winding crank out of its side
	d.GRAMO_HORN = 3 -- tubes widening up the horn
	d.GRAMO_HORN_L = 0.9 -- the horn's rise and reach
	d.GRAMO_BELL_R = 0.35 -- the bell's radius at its mouth
	d.FRAME_W = 0.15 -- a picture frame's member width (F5)
	d.FRAME_D = 0.1 -- its depth off the wall
	-- seating and casework
	d.WING_D = 0.8 -- a wing chair's wings, deep in front of its back
	d.SIDEBOARD_LEG_H = 0.8 -- a sideboard's legs' height under its body
	d.SIDEBOARD_DRAWER_H = 0.6 -- its drawer row's height under the top
	d.LIFT_PULL_W = 0.6 -- a pull's length: a drawer's, a door's, a lift seat's (A10)
	d.VITRINE_BASE_H = 1 -- a lit glass cabinet's solid base
	d.VITRINE_CAP_H = 0.4 -- its cap over the glass, hiding the glow
	d.VITRINE_RAIL_DROP = 0.5 -- its hanging rails under the cap (the aging cabinet's cuts)
	d.SHELF_BAY = d.PANEL_W -- wall shelving's uprights about this far apart: a front panel's width
	d.LADDER_RAIL_SET = 0.4 -- the library ladder's rail out from the shelves' front
	d.LADDER_W = 1.6 -- the ladder's width
	d.LADDER_STILE = 0.15 -- its stiles' section
	d.LADDER_RUNG = 1 -- its rungs about this far apart
	d.LADDER_WHEEL_R = 0.12 -- its wheels' radius
	d.SLAT_PITCH = 0.8 -- a slatted screen's slats about this far apart
	d.SLAT_W = 0.3 -- a slat's width
	d.SLAT_T = 0.4 -- its depth: half the screen's
	d.HWA_PLANTER_H = d.UMBRA_POT_H -- an HWA planter box's height: as UMBRA's pots
	d.FLOOR_LAMP_BASE = Plan.UMBRA_LAMP_S -- a floor lamp's base plate, square: its plan footprint
	d.FLOOR_LAMP_STEM = 0.12 -- its stem's section
	d.FLOOR_LAMP_H = 5 -- its shade's top over the floor: over a seated reader's head
	d.FLOOR_LAMP_ARM = 1.2 -- a reading lamp's arm out from the stem
	d.LAMP_STEM = 0.1 -- a detailed table lamp's stem section
	d.LAMP_FOOT_T = 0.1 -- its foot's thickness
	d.LAMP_CAP_T = 0.05 -- the cap on a square shade
	d.LAMP_FINIAL = 0.15 -- the finial over the cap
	d.LAMP_FRINGES = 10 -- fringe strips round a fringe lamp's shade (F6)
	d.FRINGE_L = 0.25 -- a strip's length below the shade's rim
	d.FRINGE_W = 0.12 -- its width
	d.FRINGE_T = 0.02 -- its thickness
	d.PICTURE_PLATE = 0.3 -- the picture light's wall plate, square (item 9)
	d.PICTURE_ARM = 0.8 -- its arm out from the wall
	d.PICTURE_BAR = 0.15 -- its bar's section
	d.PICTURE_BAR_L = 2.4 -- the bar's length along the wall
	d.KUMIKO_W = 0.06 -- a kumiko muntin's width on a screen panel (E3)
	d.KUMIKO_D = 0.15 -- its depth: inside the screen's frame
	d.KUMIKO_PITCH = 2 -- its rows about this far apart
	d.MIRROR_BAY = 8 -- a back-bar mirror panel about this wide (C5)
	d.MIRROR_FRAME_W = 0.12 -- its brass frame's members
	d.MIRROR_GAP = 0.1 -- between a mirror's frame and the shelf or glow above and below it
	-- the communal trench (E2), the duct (E5), louvres (E7), downlights (item 5)
	d.LINER_T = 0.05 -- the trench's stainless liner
	d.TRENCH_LEDGE_L = 1.2 -- the raised plate ledge beyond each end of the trench: inside TRENCH_INSET
	d.TRENCH_LEDGE_H = 0.3 -- its height over the counter
	d.HOOK_POST = 0.1 -- the tongs rail's posts and rail section
	d.HOOK_RAIL_H = 1.2 -- the rail's top over the ledge: the tongs hang clear of it
	d.HOOK_TONGS = 2 -- tongs hanging on each rail
	d.LOUVRE_FRAME = 0.1 -- a louvre panel's frame members
	d.LOUVRE_H = 0.25 -- its depth (and its blades')
	d.LOUVRE_T = 0.04 -- a blade's thickness
	d.LOUVRE_PITCH = 0.2 -- the blades about this far apart
	d.LOUVRE_TILT = 30 -- degrees each blade is turned
	d.DOWNLIGHT = 1 -- a hidden downlight's trim ring, square
	d.DOWNLIGHT_RING = 0.12 -- the ring's width
	d.DOWNLIGHT_H = 0.15 -- its depth, the lit square recessed this far up in it
	d.DUCT_SKIN = 0.05 -- the duct's sheet
	d.DUCT_H = math.max(d.LOUVRE_H, d.DOWNLIGHT_H) + d.DUCT_SKIN -- the duct's depth: the least that houses a louvre
	-- panel or a downlight's ring in its underside (item 21: as shallow as possible)
	d.DUCT_HANG = 0.5 -- the duct's top under the ceiling, on its hangers
	d.DUCT_SEG = 8 -- its segments about this long
	d.DUCT_COLLAR_W = 0.2 -- a joint collar's width along the duct
	d.DUCT_HANGER_IN = 1 -- the end hangers in from the duct's ends
	-- UMBRA: fireplace (F3), piano, fans (F7)
	d.FIRE_SURROUND_D = Plan.UMBRA_LIBRARY_D -- the fireplace surround's depth off its wall: set into the library
	d.FIRE_HEARTH_D = Plan.UMBRA_HEARTH_D -- the raised hearth in front of it
	d.FIRE_HEARTH_H = 0.5 -- the hearth's height
	d.FIRE_JAMB = 1 -- a jamb's width beside the opening
	d.FIRE_OPEN_H = 3 -- the opening's height over the hearth
	d.FIRE_SURROUND_H = 5 -- the surround's top over the hearth: the mantel at shoulder height
	d.FIRE_BED_IN = 0.3 -- the ember bed in from the jambs and the firebox's back
	d.FIRE_LOGS = 3 -- logs on the embers
	d.FIRE_LOG_R = 0.15 -- a log's radius
	d.PIANO_W = Plan.UMBRA_PIANO_W -- the baby grand's case across the keyboard: its plan footprint
	d.PIANO_L = Plan.UMBRA_PIANO_L -- its case from the keyboard's edge to the tail
	d.PIANO_KEYS_Z = Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T -- the keys' top over the floor: a table top's, for a seated R15
	d.PIANO_KEYBED_H = 0.4 -- the keybed under the keys
	d.PIANO_CASE_RISE = 0.6 -- the case's rim over the keys
	d.PIANO_KEYS_D = 0.9 -- the keyboard's depth into the case
	d.PIANO_KEY_T = 0.1 -- the white keys' thickness
	d.PIANO_SHARP_H = 0.08 -- the sharps over them
	d.PIANO_SHARPS = 12 -- sharps along the keyboard
	d.PIANO_CHEEK = 0.2 -- a cheek block at each end of the keys
	d.PIANO_FALL_T = 0.1 -- the fallboard behind the keys
	d.PIANO_DESK_H = 0.8 -- the music desk's height
	d.PIANO_DESK_SET = 0.3 -- the desk behind the fallboard
	d.PIANO_DESK_TILT = 15 -- degrees the desk leans back
	d.PIANO_STEPS = 6 -- slices stepping the case's curved side
	d.PIANO_TAIL = 0.35 -- the case's width at the tail, a fraction of its width
	d.PIANO_LID_T = 0.08 -- the lid's thickness
	d.PIANO_LID_OPEN = 35 -- degrees the lid stands open on its stick
	d.PIANO_LEG = 0.35 -- a leg's section at the top
	d.PIANO_LEG_FOOT = 0.22 -- at the foot
	d.PIANO_LEG_IN = 0.4 -- the legs in from the case's edges
	d.PIANO_CASTER_R = 0.1 -- a brass caster's radius
	d.PIANO_LYRE_W = 0.5 -- the lyre's width
	d.PIANO_PEDAL_Z = 0.4 -- the pedal box's top over the floor
	d.PIANO_PEDAL_L = 0.3 -- a pedal's length out of the box
	d.FAN_DROP = 1.5 -- a ceiling fan's motor under the ceiling (F7)
	d.FAN_MOTOR_R = 0.35 -- its motor's radius
	d.FAN_MOTOR_H = 0.4 -- its height
	d.FAN_BLADES = 5 -- blades round it
	d.FAN_ARM_IN = 0.6 -- a blade's arm from the motor out to here
	d.FAN_R = Plan.UMBRA_FAN_R -- the blades' tips' radius: the plan's
	d.FAN_BLADE_W = 0.5 -- a blade's width
	d.FAN_BLADE_T = 0.06 -- its frame's depth (the wicker half of it)
	d.FAN_FRAME_W = 0.05 -- its frame's width
	-- the private rooms (E3, A16, A17)
	d.BYEONG_PANELS = 6 -- a byeongpung's panels
	d.BYEONG_H = d.BOOTH_BACK_H -- its height: a booth back's, over a seated head
	d.BYEONG_FRAME = 0.12 -- its frames' members
	d.COAT_RACK_BASE = 1.2 -- a coat rack's base plate, square
	d.COAT_RACK_POST = 0.2 -- its post's section
	d.COAT_RACK_H = Plan.AVATAR_H -- its post's top: a standing avatar's height
	d.COAT_HOOKS = 4 -- hooks round the post
	d.COAT_HOOK_L = 0.3 -- a hook's reach
	d.COAT_HOOK_DROP = 0.3 -- the hooks under the post's top
	d.COAT_RACK_COATS = 2 -- coats on a rack
	d.NOSING_W = 0.3 -- the platform's nosing width on its open edges
	d.NOSING_H = 0.3 -- its depth, its top flush with the deck
	d.NOSING_OVER = 0.1 -- its overhang over the riser
	d.PLATFORM_BOARD = d.PLANK / 2 -- the platform's deck boards: half UMBRA's walnut planks
	d.SOBAN_LEG = 0.3 -- the soban's short legs at the top
	d.SOBAN_LEG_FOOT = 0.2 -- at the foot, on carved feet
	d.TASSEL = 0.25 -- a floor cushion's corner tassel's length
	d.TASSEL_W = 0.06 -- its section
	d.SIDEBOARD_H = Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T -- a room sideboard's top: level with the grill tables' tops
	d.ROOM_ART_W = Plan.SEAT_PITCH -- a private room's wall art piece along its side wall: one place at the table
	d.ROOM_ART_H = 3 -- its height
	d.ROOM_ART_Z = d.BYEONG_H -- its foot over the floor: over a seated head, as the byeongpung's top
	-- the all-zone items (I2, I3, I5, I6, I7, I9, E6) built at the later steps
	d.PANELLING_SLAT = 0.4 -- I2 walnut panelling slats' width; it stops where registered pieces stand (no plan depth)
	d.PANELLING_D = 0.1 -- the panelling off its wall
	d.PANELLING_REVEAL = 0.05 -- the brass reveal between slats
	d.SKIRTING_H = 0.5 -- I3 skirting height
	d.SKIRTING_D = d.PANELLING_D + d.RECESS -- its depth off the wall: proud of the panelling by a recessed line's depth,
	-- so the skirting owns the floor line under the panelled walls
	d.CROWN_H = 0.4 -- I3 crown moulding's height under the ceiling
	d.CROWN_D = 0.15 -- its depth off the wall
	d.CLAD_BAND_H = d.RING_H -- I5 column cladding's brass bands: as the columns' rings
	d.CLAD_BASE_H = 1 -- its stone base's height
	d.CLAD_PROUD = d.RECESS -- no further out than the column's rings (DECISIONS: decor, no registration)
	d.SERVICE_R = 0.25 -- I6 a sprinkler's or detector's plate radius
	d.SERVICE_T = 0.06 -- its depth under the ceiling
	d.SERVICE_GRILLE = 1 -- a speaker grille's or diffuser's square side
	d.EXIT_SIGN_W = 1.2 -- I7 exit sign's width
	d.EXIT_SIGN_H = 0.4 -- its height
	d.EXIT_SIGN_T = 0.1 -- its thickness
	d.EXIT_SIGN_DROP = 0.6 -- it hangs this far under the ceiling on its rods
	d.EXIT_SIGN_TEXT = 0.25 -- its text's height
	d.INLAY_TILE = 1 -- E6 floor inlay's tiles' side
	d.INLAY_PLATE = 2 -- its brass logo plate's side
	-- 5c2 steps 5-6: the communal duct and the glass bar
	d.HWA_DUCT_UNDER = Plan.Z_LOWER_CEIL - d.DUCT_HANG - d.DUCT_H -- the communal duct's underside (Fitout.duct under
	-- the lower ceiling): the trench downlights' rings sit in it, flush with it
	d.MIRROR_LEVELS = 1 -- back-bar mirrors (C5) in this many levels up from the cabinet top: the bottles' level at
	-- a seated guest's eye; the shelves above stay open
	d.FLIGHT_CUPS = 4 -- a tasting flight's ceramic cups (E4) in a row on its board
	d.FLIGHT_CUP_R = d.SHOT_R -- a cup's radius: a shot glass's
	d.FLIGHT_T = d.TRIVET_T -- the board's thickness: a trivet's
	d.FLIGHT_AT = 2 -- a flight stands before this stool from each end of the glass bar
end

-- 5c2 step 13: HWA lower's ceiling services (I6)
do
	local d = Kit.Detail
	d.SERVICE_RIM = d.DOWNLIGHT_RING -- a speaker grille's or diffuser's frame round its face: a downlight's ring
end

-- Brief 20: the bar lounge's horseshoe booths (Fitout.horseshoe; the plan's LOUNGE_BOOTH_* give the footprint).
do
	local d = Kit.Detail
	d.HORSESHOE_FACET = Plan.SEAT_PITCH / 2 -- a horseshoe banquette's longest facet round its back's outer face: half a
	-- seat pitch, so every seat's stretch of the curve turns in several facets and the
	-- back reads as a curve, not a polygon, from the aisles round it
	d.HORSESHOE_PIPING_R = d.BRASS_LINE_D -- the brass cord along a horseshoe's seat front, centred on the plinth's top
	-- front edge: as proud of the front as a brass line. Round, as piping is, so its facets
	-- meet as a foot rail's tubes do
	d.HORSESHOE_END_T = d.BANQUETTE_BACK_FRAME -- the upholstered end pieces closing each end of the horseshoe: as
	-- thick as the back frame they turn, so the back reads as wrapping round the end
end

-- 5c2 steps 7-9: the bar lounge, the UMBRA-door nook and the HWA extras (furniture-design.md §3.4-3.6).
do
	local d = Kit.Detail
	d.NOOK_WING_H = d.BOOTH_BACK_H -- a reading wing chair's back and wings: a booth back's, over a seated head
	d.NOOK_SIDE_HALF = Plan.CLUB_TABLE_HALF - d.FLOOR_LAMP_BASE / 2 -- the nook's square side table: a club table's less
	-- half a floor lamp's base, so the lamp stands between it and the wall inside the chairs' rect
	d.VITRINE_H = 7 -- a lit glass case's or fridge's top: over a standing head (AVATAR_H), under DOOR_H
	d.FRIDGE_SHELVES = 3 -- shelves in the soju and kimchi fridges and the nook's case
	d.SALT_BRICK_L = 1 -- a salt brick's length along the aging cabinet's back wall
	d.SALT_BRICK_H = d.SALT_BRICK_L / 2 -- its course height: half its length, a brick's proportion
	d.SALT_BRICK_D = d.RECESS -- its face proud of the cabinet's back panel, as a recessed line is deep
	d.AGING_RAILS = 2 -- hanging rails along the aging cabinet
	d.AGING_CUTS = 3 -- cuts hanging on each rail
	d.AGING_CUT_W = 0.5 -- a hanging cut's width along its rail
	d.AGING_CUT_D = 0.3 -- its depth across the rail
	d.AGING_CUT_H = 1.2 -- its length down from its hook: clear of the base under the rails
	d.AGING_HOOK = 0.2 -- the hook between the rail and the cut
	d.ONGGI_R = Plan.HWA_SHELF_D / 2 - d.SEAM_W -- a big onggi jar's radius: HWA shelving is an onggi's depth, less a seam
	d.ONGGI_H = 2 * d.ONGGI_R -- its height: as tall as it is wide, a round belly
	d.ONGGI_SMALL = 1 / 2 -- a small jar (in the cases, on the upper shelves) at this fraction of a big one
	d.SIDE_TABLE_BOOKS = 2 -- books lying on the nook's side table, one on the other
	d.PROP_PITCH = 1.2 -- props in a row in a case or on a shelf about this far apart: a small jar and a gap
	d.CASE_BOTTLE_PITCH = d.SPEED_RAIL_D -- bottles in a row in a fridge this far apart, as on a speed rail
	d.HWA_TREE_H = Plan.Z_LANDING - Plan.LANDING_SLAB - d.HWA_PLANTER_H - d.UMBRA_FOLIAGE -- an HWA planter tree's stems
	-- over its soil: with its foliage it stays under the landing's soffit over the shaft planters
	d.HWA_TREE_SEED = 2120 -- the HWA planter trees grow from seeds HWA_TREE_SEED + i
	d.INLAY_RING = d.INLAY_TILE / 2 -- the E6 inlay's brass rings' width: half a tile, so whole tiles fill between the
	-- outer ring and the logo plate's ring (HWA_INLAY_S and INLAY_PLATE are whole tiles)
	d.INLAY_T = d.RUG_T -- the inlay's thickness on the floor: a rug layer's, flush to the eye, never coplanar
	d.INLAY_TEXT = 0.6 -- the "화 HWA" text's height on the logo plate
end

-- 5c2 step 10: HWA lower's all-zone detail (Lower/HwaDetail)
do
	local d = Kit.Detail
	d.PANEL_RAIL = d.MULLION -- I2 panelling: each field's frame rails, as wide as the screens' frames
	d.THRESHOLD_T = d.INLAY_STEP + d.COPLANAR_SET -- I9 threshold strip's thickness on the tiles: its top COPLANAR_SET
	-- over the inlay field's (INLAY_STEP), which it crosses at the portal
	d.EXIT_SIGN_ROD_R = d.DOOR_PULL_R -- I7 exit sign's hanging rods' radius: a door pull bar's
	d.STAFF_SIGN_W = 2 * d.EXIT_SIGN_W -- L4 staff-only sign's width: two exit signs', for its two lines of text
	d.STAFF_SIGN_H = 2 * d.EXIT_SIGN_H -- its height: two lines
	d.STAFF_SIGN_TEXT = d.EXIT_SIGN_TEXT -- its text's height: the exit signs'
end

-- 5c2 step 11: UMBRA's furniture, salon art, glazing detail (I10). One entry per value, each with its reason.
do
	local d = Kit.Detail
	d.CLUB_CHAIR_PROUD = math.max(d.DOOR_T, d.WELT_D) -- a lounge chair's arm fronts and welts stand this far out of
	-- its rect: UMBRA's club chairs are built this far inside their CLUB_CHAIR_HALF box, so
	-- the plan's gaps between neighbouring seats hold on the built parts
	d.HUMIDOR_SHELVES = 3 -- the humidor's shelves between its base and cap
	d.ART_PITCH = 3 -- a salon hang's columns about this wide along its wall line (F5)
	d.ART_GAP = 0.3 -- between its frames, and in from its band's edges
	d.ART_SPLIT = 0.4 -- a column's lower frame takes this share of the band, the next column's the rest
	d.UMBRA_SILL_D = d.MULLION_D / 2 -- I10: the inside sill board in front of the facade's sill: half a mullion deep
	d.UMBRA_SILL_H = d.MULLION -- its height: flush with the facade sill's top
	d.BLIND_POCKET_D = 0.6 -- I10: the shade pocket under the bulkhead, from the mullions' inner face to its fascia
	d.BLIND_POCKET_H = 0.5 -- its fascia's height under the bulkhead
	d.BLIND_R = 0.15 -- a rolled blind's roll radius, inside the pocket
	d.BLIND_DROP = 0.8 -- each blind lowered this far under the pocket
	d.BLIND_T = 0.03 -- its fabric's thickness
	d.BLIND_BAR = 0.08 -- its bottom bar's section
end
-- 5c3, brief 08 item 28: UMBRA's bookcase accent light.
-- The library's spots (BookSpot), one per shelf bay on a hidden carrier under the bulkhead just out from the shelves'
-- front, shining down the shelves: half the picture light's brightness, as subtle as the user asked; their Range,
-- which reaches the floor from Z_LOWER_CEIL, so each one grazes the whole height the library rises to the bulkhead;
-- a 90 degree cone, which spreads about a bay's width along the shelves within a couple of studs of the top, so
-- neighbouring spots meet; warm (Kit.LightColor); no shadows, as every light 5c3 adds.
Kit.Light.BookcaseSpot = {
	class = "SpotLight",
	Face = Enum.NormalId.Bottom,
	Brightness = Kit.Light.PictureLight.Brightness / 2,
	Range = Kit.Light.HwaDown.Range,
	Angle = 90,
	Shadows = false,
}
-- 5c3, brief 08 item 30: each UMBRA bookcase door's shut face lit as a panel among the dark shelves. A soft warm spot
-- on a hidden carrier under the bulkhead, DOOR_H out into UMBRA from the door's face, aimed at the face's middle
-- (Front, the carrier turned to look at it): the picture light's brightness, twice the library's grazing spots, so
-- the door is the brightest panel along the wall without a hot spot; the library spots' Range, which reaches the face
-- from there; a 45 degree cone, which takes in the door's height at that distance with a soft edge past the casing.
Kit.Light.DoorFaceSpot = {
	class = "SpotLight",
	Face = Enum.NormalId.Front,
	Brightness = Kit.Light.PictureLight.Brightness,
	Range = Kit.Light.BookcaseSpot.Range,
	Angle = 45,
	Shadows = false,
}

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
	return Kit.trimRun(
		parent,
		name,
		{ { r[1] + h, r[2] + h, z }, { r[3] - h, r[2] + h, z }, { r[3] - h, r[4] - h, z }, { r[1] + h, r[4] - h, z } },
		{ 0, 0, 1 },
		w,
		z1 - z0,
		finish,
		o
	)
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
	return Kit.trimRun(
		parent,
		name,
		{ pt(a0 + h, z0 + h), pt(a1 - h, z0 + h), pt(a1 - h, z1 - h), pt(a0 + h, z1 - h) },
		axis == "x" and { 0, 1, 0 } or { 1, 0, 0 },
		w,
		d,
		finish,
		o
	)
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

-- Joints (phase 5j; the user: "glass side rails and glass divider walls are not actually meeting at
-- corners or angles"). Linear members that meet build through Kit.run and pass
-- studio/gates/joints.luau. Kit.Joint holds the pure geometry both use, on plain {x, y, z} arrays and
-- plain records (no Roblox types), so it runs offline (studio/gates/tests/joints_test.luau):
--   Kit.Joint.plan    corner points in, plain piece specs out (the planner behind Kit.run)
--   Kit.Joint.views   how the gate reads a part as a linear member
--   Kit.Joint.audit   the gate's families, pairing and offsets
--   Kit.Joint.coplanar  the gate's coplanar overlaps
--   Kit.Joint.rounding  the records' float32 rounding slack every bound of views, audit and coplanar reads with
-- Tolerances: Kit.Detail.JOINT_TOL, JOINT_ASPECT, JOINT_SECTION and JOINT_REACH.
local Joint = {}
Kit.Joint = Joint
-- Plan up (plan z). Kit.Joint.audit takes the up of its records' frame (the gate passes world up).
Joint.UP = { 0, 0, 1 }

local function vadd(a, b)
	return { a[1] + b[1], a[2] + b[2], a[3] + b[3] }
end
local function vsub(a, b)
	return { a[1] - b[1], a[2] - b[2], a[3] - b[3] }
end
local function vmul(a, s)
	return { a[1] * s, a[2] * s, a[3] * s }
end
local function vdot(a, b)
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end
local function vcross(a, b)
	return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end
local function vlen(a)
	return math.sqrt(vdot(a, a))
end
local function vunit(a)
	return vmul(a, 1 / vlen(a))
end
-- The unit direction of a across u (a less its component along the unit u).
local function across(a, u)
	return vunit(vsub(a, vmul(u, vdot(a, u))))
end
local function perVertex(v, i, default)
	if type(v) == "table" then
		return v[i] or default
	end
	return v or default
end

-- An open run's end offset along its outward direction u from its point pt (positive runs past the
-- point); an angled T also adds its wedge through addWedge(centre, x, y, size).
local function endOffset(spec, pt, u, hw, normal, depth, where, addWedge)
	local tol = Kit.Detail.JOINT_TOL
	if spec == nil or spec == "free" then
		return 0
	elseif spec.extend then
		return spec.extend
	elseif spec.abut then
		-- Stop on the near face of a through member spec.abut wide, centred on the point and running
		-- along spec.across. Square, the end face lies on that face. At an angle, the end face's
		-- nearer corner touches it and a wedge fills the triangle between the end face, the far side
		-- and the face, so nothing doubles (glass reads darker where two pieces overlap).
		local acr = vunit(spec.across)
		assert(
			math.abs(vdot(acr, normal)) * spec.abut <= tol,
			"Kit.Joint.plan: the member abutted at the " .. where .. " is not in the run's plane"
		)
		local cosA, sinA = math.abs(vdot(u, acr)), vlen(vcross(u, acr))
		assert(sinA * hw > tol, "Kit.Joint.plan: the " .. where .. " end runs along the member it abuts")
		local offset = -(spec.abut / 2 + hw * cosA) / sinA
		local nu = across(vmul(u, -1), acr) -- from the through member toward this one
		if spec.seat and spec.seat < 2 * hw / sinA - tol then
			-- Seated on a face spec.seat wide along spec.across, centred where the centre line crosses the face,
			-- that the plain cut (2 hw / sinA long) overhangs. In the face's frame (a along the face toward the
			-- lean, n out of it, from that crossing) the member's sides cross the face at -+hw / sinA. The member
			-- stops square at height e and two wedges fill the root: one on the face from under the end face's
			-- trailing corner T to the seat's leading end P, its upright leg up to T, and one on the end face (its
			-- hypotenuse) with its right angle on P. Thales fixes e: P lies on the circle on the end face, so the
			-- root narrows from the end face to the seat with no free length, and the member beyond stays whole.
			local h = spec.seat / 2
			local c, s = sinA, cosA -- the cos and sin of the member's lean off the face's normal
			local lean = vmul(acr, vdot(vmul(u, -1), acr) < 0 and -1 or 1)
			local e = c * (h * s + math.sqrt(hw * hw - h * h * c * c))
			local o = vsub(pt, vmul(u, spec.abut / 2 / sinA))
			local function at(a, n)
				return vadd(o, vadd(vmul(lean, a), vmul(nu, n)))
			end
			local ta = e * s / c - hw * c
			assert(
				ta >= -h - tol,
				"Kit.Joint.plan: the seat at the " .. where .. " is too narrow for the member's lean"
			)
			local tr, ld = at(ta, e + hw * s), at(e * s / c + hw * c, e - hw * s)
			local q, p = at(ta, 0), at(h, 0)
			assert(
				math.abs(vdot(vsub(tr, p), vsub(ld, p))) <= tol,
				"Kit.Joint.plan: the seated root's wedge is not square"
			)
			-- a wedge with its right angle at r and legs to a and b
			local function rightWedge(r, a, b)
				local ya, zb = vsub(a, r), vsub(r, b)
				local y, z = vunit(ya), vunit(zb)
				addWedge(vmul(vadd(a, b), 1 / 2), vcross(y, z), y, { depth, vlen(ya), vlen(zb) })
			end
			rightWedge(q, p, tr)
			rightWedge(p, ld, tr)
			return -(spec.abut / 2 + e) / sinA
		end
		local m = vcross(normal, u)
		local side = vdot(m, nu)
		if math.abs(side) * 2 * hw > tol then
			local mFar = vmul(m, side > 0 and 1 or -1) -- toward the end face's corner farther from the face
			local l = 2 * hw * cosA / sinA -- the far side's run from the end face to the face
			local e = vadd(pt, vmul(u, offset))
			local y = vmul(mFar, -1)
			local z = vmul(u, -1)
			addWedge(vadd(e, vmul(u, l / 2)), vcross(y, z), y, { depth, 2 * hw, l })
		end
		return offset
	end
	error("Kit.Joint.plan: unknown end at the " .. where)
end

-- The planner. A run of linear members of one section through `points`, each member sized from point
-- to point and every corner resolved by one rule; returns a list of pieces
--   { shape = "Block" | "Wedge", role = "member" | "corner", index (segment or point), centre,
--     x, y, z (the part's axes, unit), size = { X, Y, Z } }
-- all in plan coordinates (Kit.run turns them into parts).
-- section, a plan run: { across = thickness in plan, z0, z1 = the height band }; points are {x, y}.
-- section, a run in any plane: { across = width in the plane, depth = size along the normal,
--   normal = the plane's normal (optional when the run turns) }; points are {x, y, z} on the centre line.
--   A run drawn on a wall (an LED strip going along and up it) has the wall's normal: depth is how
--   proud it stands, across its face width, so the strips meet at one depth.
-- A member's axes: x along the run, y the normal, z across (plan runs: y is up, as Kit.boxAt).
-- opts:
--   closed   true: the last point joins the first (a loop); every point is a corner
--   start, finish  an open run's ends: nil or "free" (stop on the point), { extend = d } (run past
--            it by d, negative stops short), { abut = width, across = direction } (stop on the near
--            face of a through member that wide, centred on the point and running along that
--            direction: a T; at an angle a wedge fills the far side; with seat = w, a face only w wide that
--            the angled cut would overhang, the root narrows onto it in two wedges). { abut = 0, across = Kit.Joint.UP }
--            is a plumb cut: a pitched member (a sloped guard, drawn in its own plane) stops on the
--            vertical line through its point
--   corner   the right-angle rule, one for all or a table by point index: "butt" (default: the
--            through member runs past the corner point by half the other's width, to its outer face;
--            the other stops on the through member's inner face; no extra part), "block" (both stop
--            half a width short and a block fills the corner) or "mitre" (as any other angle)
--   through  for "butt", which member runs through, one for all or by point index: "in" (default,
--            the member arriving at the point) or "out"
-- Every other turn is mitred in blocks: both members stop square at the inner corner and two wedges
-- fill the rest (meeting on the mitre line). Snaps: a turn whose misfit across the width is within
-- JOINT_TOL is straight on (both ends square on the point), one within JOINT_TOL of a right angle is
-- a right angle.
function Joint.plan(points, section, opts)
	opts = opts or {}
	local tol = Kit.Detail.JOINT_TOL
	local pts, depth, normal = {}, section.depth, section.normal
	if section.z0 then
		local zc = (section.z0 + section.z1) / 2
		for i, p in points do
			pts[i] = { p[1], p[2], zc }
		end
		depth, normal = section.z1 - section.z0, Joint.UP
	else
		for i, p in points do
			pts[i] = { p[1], p[2], p[3] }
		end
	end
	local w = section.across
	assert(w and w > 0 and depth and depth > 0, "Kit.Joint.plan: the section needs across and depth (or z0 < z1)")
	local hw = w / 2
	local closed = opts.closed == true
	local n = #pts
	assert(n >= (closed and 3 or 2), "Kit.Joint.plan: too few points")
	local segs = {}
	for i = 1, closed and n or n - 1 do
		local a, b = pts[i], pts[i % n + 1]
		local d = vsub(b, a)
		local l = vlen(d)
		assert(l > tol, "Kit.Joint.plan: points " .. i .. " and " .. (i % n + 1) .. " coincide")
		segs[i] = { from = a, to = b, dir = vmul(d, 1 / l), len = l, s0 = 0, s1 = 0 }
	end
	local ns = #segs
	if normal then
		normal = vunit(normal)
	else
		-- the turn with the largest sine gives the plane
		local best = 0
		for i = 1, closed and ns or ns - 1 do
			local c = vcross(segs[i].dir, segs[i % ns + 1].dir)
			if vlen(c) > best then
				best, normal = vlen(c), c
			end
		end
		if normal and best * hw > tol then
			normal = vunit(normal)
			-- one sign whichever way the run is drawn: up, else toward +x, else toward +y
			local key: { number } = { vdot(normal, Joint.UP), normal[1], normal[2] }
			for _, c in key do
				if math.abs(c) > tol then
					if c < 0 then
						normal = vmul(normal, -1)
					end
					break
				end
			end
		else
			assert(
				math.abs(vdot(segs[1].dir, Joint.UP)) * segs[1].len <= tol,
				"Kit.Joint.plan: a straight run off the level needs section.normal"
			)
			normal = Joint.UP
		end
	end
	for i, g in segs do
		assert(
			math.abs(vdot(g.dir, normal)) * g.len <= tol,
			"Kit.Joint.plan: segment " .. i .. " leaves the run's plane"
		)
	end

	local corners = {}
	local function corner(shape, index, centre, x, y, size)
		table.insert(
			corners,
			{
				shape = shape,
				role = "corner",
				index = index,
				centre = centre,
				x = x,
				y = y,
				z = vcross(x, y),
				size = size,
			}
		)
	end
	-- Both members stop square at the inner corner, e from the point; two wedges fill the kite between
	-- them, each a right triangle from its member's end face out to the outer corner, extruded through
	-- the depth (a wedge's right angle is at its local bottom back: -Y/2, +Z/2).
	local function mitre(v, p, sin, sout, e)
		local a, b = sin.dir, sout.dir
		sin.s1, sout.s0 = -e, -e
		local iIn, iOut = across(b, a), across(vmul(a, -1), b)
		local zA, zB = vmul(a, -1), b
		corner("Wedge", v, p, vcross(iIn, zA), iIn, { depth, w, 2 * e })
		corner("Wedge", v, p, vcross(iOut, zB), iOut, { depth, w, 2 * e })
	end
	for v = closed and 1 or 2, closed and n or n - 1 do
		local sin, sout = segs[(v - 2) % ns + 1], segs[v]
		local a, b, p = sin.dir, sout.dir, pts[v]
		local c, s = vdot(a, b), vlen(vcross(a, b))
		if hw * s <= tol * (1 + c) then
			-- straight on: both ends square on the point
		elseif math.abs(c) * w <= tol * s then
			local rule = perVertex(opts.corner, v, "butt")
			if rule == "butt" then
				if perVertex(opts.through, v, "in") == "in" then
					sin.s1, sout.s0 = hw, -hw
				else
					sin.s1, sout.s0 = -hw, hw
				end
			elseif rule == "block" then
				sin.s1, sout.s0 = -hw, -hw
				corner("Block", v, p, a, normal, { w, depth, w })
			elseif rule == "mitre" then
				mitre(v, p, sin, sout, hw)
			else
				error("Kit.Joint.plan: unknown corner rule " .. tostring(rule))
			end
		else
			assert(1 + c > tol, "Kit.Joint.plan: the run turns back on itself at point " .. v)
			-- the mitre's reach past the inner corner: half the width times tan(turn / 2)
			mitre(v, p, sin, sout, hw * s / (1 + c))
		end
	end
	if closed then
		assert(opts.start == nil and opts.finish == nil, "Kit.Joint.plan: a closed run has no ends")
	else
		segs[1].s0 = endOffset(
			opts.start,
			pts[1],
			vmul(segs[1].dir, -1),
			hw,
			normal,
			depth,
			"start",
			function(centre, x, y, size)
				corner("Wedge", 1, centre, x, y, size)
			end
		)
		segs[ns].s1 = endOffset(
			opts.finish,
			pts[n],
			segs[ns].dir,
			hw,
			normal,
			depth,
			"finish",
			function(centre, x, y, size)
				corner("Wedge", n, centre, x, y, size)
			end
		)
	end

	local pieces = {}
	for i, g in segs do
		local l = g.len + g.s0 + g.s1
		assert(l > tol, "Kit.Joint.plan: member " .. i .. " is shorter than its corner trims")
		local centre = vadd(vmul(vadd(g.from, g.to), 1 / 2), vmul(g.dir, (g.s1 - g.s0) / 2))
		table.insert(
			pieces,
			{
				shape = "Block",
				role = "member",
				index = i,
				centre = centre,
				x = g.dir,
				y = normal,
				z = vcross(g.dir, normal),
				size = { l, depth, w },
			}
		)
	end
	for _, k in corners do
		table.insert(pieces, k)
	end
	return pieces
end

-- A record is a plain part for the gate: { path, shape = "Block" | "Wedge" | "Cylinder", pos,
-- axes = { X, Y, Z } (unit), size = { X, Y, Z }, key (its finish: Material and Color) }, and for the
-- gate's scope (Joint.member) optionally structural (true when locked as structure) and material (the
-- Material's name), and door (the working swing door it belongs to: records on either side of a door's boundary
-- are never paired, nor their faces compared).
local function halfAlong(r, d)
	local h = 0
	for i = 1, 3 do
		h += math.abs(vdot(d, r.axes[i])) * r.size[i] / 2
	end
	return h
end

-- Distance from point p to record r's solid (0 inside). A wedge is its box under the slope from its
-- top back to its bottom front; outside it the larger of the box and slope distances is used (a lower
-- bound, exact on the faces and at the corners the planner's wedges are checked at). A cylinder counts
-- as its box.
local function distTo(r, p)
	local q = vsub(p, r.pos)
	local acc, l = 0, {}
	for i = 1, 3 do
		l[i] = vdot(q, r.axes[i])
		local d = math.abs(l[i]) - r.size[i] / 2
		if d > 0 then
			acc += d * d
		end
	end
	local dist = math.sqrt(acc)
	if r.shape == "Wedge" then
		local y, z = r.size[2], r.size[3]
		dist = math.max(dist, (l[2] * z - l[3] * y) / math.sqrt(y * y + z * z))
	end
	return dist
end
Joint.distTo = distTo

-- The rounding slack of the gate's records (Joint.rounding). Studio keeps each part's CFrame and Size in float32, so a
-- stored value lies within FLOAT32_ROUND times its size of the value the constructor set, and a test sets ROUNDINGS such
-- values against each other (a probe against a part's face, one face's plane against another's, an end against its
-- partner). A designed value that sits exactly on a bound (a probe on another part's side face, two faces COPLANAR_TOL
-- apart, an end JOINT_REACH off a member) then reads either side of it once the Building turns (Kit.Building), where an
-- unturned build reads it exactly. Within the slack of a bound, a comparison resolves the way exact equality does for
-- its operator: x > b reads x > b + slack, x <= b reads x <= b + slack, x >= -b reads x >= -b - slack, x == 0 reads
-- x <= slack. The slack is the least that covers the rounding: a wider one would read a value set just past a bound
-- as on it, and only on the frame with the larger coordinates.
Joint.FLOAT32_ROUND = 2 ^ -24 -- float32 keeps 24 significant bits: a stored value is within this fraction of its size
-- The stored values one comparison sets against each other. Bounded above by the closest designed value past a bound:
-- the ECLIPSE corona's chords lap 5.7e-4 past JOINT_TOL, so the slack on the turned frame (about 2e-4 here) stays
-- under that, where twice as many roundings would not.
Joint.ROUNDINGS = 2
-- How far the coplanar check's buried-face probe stands out of the shared faces, in COPLANAR_TOLs: past either face
-- (each within one of the plane) and short of a part set COPLANAR_SET back, whose face it would otherwise land on.
Joint.PROBE_OUT = 1.5
assert(
	Joint.PROBE_OUT > 1 and Joint.PROBE_OUT * Kit.Detail.COPLANAR_TOL < Kit.Detail.COPLANAR_SET,
	"Kit.Joint.PROBE_OUT: the probe must stand past either face and short of a part set COPLANAR_SET back"
)
-- The slack of a set of records: FLOAT32_ROUND times their largest coordinate (any box corner's, on any axis) times
-- ROUNDINGS. It must stay under the probe's margin to a part set COPLANAR_SET back, or the probe would read that part
-- as burying the faces: a build that far from the origin is past what float32 resolves at COPLANAR_TOL.
function Joint.rounding(records)
	local most = 0
	for _, r in records do
		for a = 1, 3 do
			local e = 0
			for i = 1, 3 do
				e += math.abs(r.axes[i][a]) * r.size[i] / 2
			end
			most = math.max(most, math.abs(r.pos[a]) + e)
		end
	end
	local slack = Joint.FLOAT32_ROUND * most * Joint.ROUNDINGS
	local margin = Kit.Detail.COPLANAR_SET - Joint.PROBE_OUT * Kit.Detail.COPLANAR_TOL
	assert(
		slack < margin,
		string.format(
			"Kit.Joint.rounding: slack %.6f at coordinate %.1f is not under the probe's margin %.6f",
			slack,
			most,
			margin
		)
	)
	return slack
end

-- How far a and b's shadows on the unit axis n overlap (d = a.pos - b.pos).
local function overlapAlong(a, b, d, n)
	return halfAlong(a, n) + halfAlong(b, n) - math.abs(vdot(d, n))
end
-- How deep two blocks' solids run into each other: the least overlap of their shadows over the separating axes (each
-- box's three axes and the nine crosses of one's axes with the other's; a cross of two parallel axes is none). Below
-- 0 they stand that far clear; 0 they touch. For two boxes one of these fifteen axes gives the true depth.
local function interpenetration(a, b)
	local d = vsub(a.pos, b.pos)
	local least = math.huge
	for i = 1, 3 do
		least = math.min(least, overlapAlong(a, b, d, a.axes[i]), overlapAlong(a, b, d, b.axes[i]))
		for j = 1, 3 do
			local n = vcross(a.axes[i], b.axes[j])
			local l = vlen(n)
			if l > 0 then
				least = math.min(least, overlapAlong(a, b, d, vmul(n, 1 / l)))
			end
		end
	end
	return least
end

-- How the gate reads a record as linear members: a list of views
--   { rec, kind = "run" | "stack", axis (unit), hl (half length), thin, other (the section's axes),
--     sec = { larger side, smaller side } }
-- Only blocks are members (wedges and cylinders still close joints as solids).
--   A bar: its longest side at least JOINT_ASPECT times the next; one "run" view along it.
--   An upright panel: not a bar, its thinnest axis level (it leans less than JOINT_TOL over its
--   height) and the next side at least JOINT_ASPECT times the thinnest: a "run" view along its level
--   axis (its section the height and thickness: the corners in plan) and a "stack" view up it (its
--   section the length and thickness: panels stacked on it). Level plates (floors, tops, soffits,
--   tiles) are not members.
-- slack (optional, Joint.rounding's; 0 when left out): a side within it of a bound reads as on it.
function Joint.views(r, up, slack)
	local D = Kit.Detail
	local sl = slack or 0
	if r.shape ~= "Block" then
		return {}
	end
	local s = r.size
	local o = { 1, 2, 3 }
	table.sort(o, function(i, j)
		return s[i] > s[j]
	end)
	local L, M, T = o[1], o[2], o[3]
	if s[L] >= D.JOINT_ASPECT * s[M] - sl then
		return {
			{
				rec = r,
				kind = "run",
				axis = r.axes[L],
				hl = s[L] / 2,
				thin = r.axes[T],
				other = r.axes[M],
				sec = { s[M], s[T] },
			},
		}
	end
	if
		s[M] >= D.JOINT_ASPECT * s[T] - sl
		and math.abs(vdot(r.axes[T], up)) * 2 * halfAlong(r, up) <= D.JOINT_TOL + sl
	then
		local run, vert = L, M
		if math.abs(vdot(r.axes[L], up)) > math.abs(vdot(r.axes[M], up)) then
			run, vert = M, L
		end
		return {
			{
				rec = r,
				kind = "run",
				axis = r.axes[run],
				hl = s[run] / 2,
				thin = r.axes[T],
				other = r.axes[vert],
				sec = { s[vert], s[T] },
			},
			{
				rec = r,
				kind = "stack",
				axis = r.axes[vert],
				hl = s[vert] / 2,
				thin = r.axes[T],
				other = r.axes[run],
				sec = { s[run], s[T] },
			},
		}
	end
	return {}
end

-- slack: Joint.rounding's, as Joint.views'
local function sectionMatch(a, b, slack)
	local f = Kit.Detail.JOINT_SECTION
	return math.abs(a[1] - b[1]) <= f * math.max(a[1], b[1]) + slack
		and math.abs(a[2] - b[2]) <= f * math.max(a[2], b[2]) + slack
end

-- Boxes on a ladder of grids: cubic cells `base` studs a side, each next level's twice the last. A box is filed in
-- the first level where it meets at most `most` cells, in each cell it meets there. query(lo, hi, out, stamp, gen)
-- appends to out the ids filed in the cells the box lo..hi meets on every level, each once (stamp[id] = gen): every
-- box that meets lo..hi shares one of its level's cells with it, so none is missed (more may come back).
local function levelGrid(base, most)
	local levels, top = {}, 0
	local grid = {}
	function grid.add(id, lo, hi)
		local size, l = base, 1
		local c0, c1 = {}, {}
		while true do
			for a = 1, 3 do
				c0[a], c1[a] = math.floor(lo[a] / size), math.floor(hi[a] / size)
			end
			if (c1[1] - c0[1] + 1) * (c1[2] - c0[2] + 1) * (c1[3] - c0[3] + 1) <= most then
				break
			end
			size *= 2
			l += 1
		end
		local lv = levels[l]
		if not lv then
			lv = { size = size, cells = {}, filled = {} }
			levels[l] = lv
			top = math.max(top, l)
		end
		for i = c0[1], c1[1] do
			local ci = lv.cells[i]
			if not ci then
				ci = {}
				lv.cells[i] = ci
			end
			for j = c0[2], c1[2] do
				local cj = ci[j]
				if not cj then
					cj = {}
					ci[j] = cj
				end
				for k = c0[3], c1[3] do
					local list = cj[k]
					if not list then
						list = {}
						cj[k] = list
						table.insert(lv.filled, { i, j, k, list })
					end
					table.insert(list, id)
				end
			end
		end
	end
	local function take(list, out, stamp, gen)
		for _, id in list do
			if stamp[id] ~= gen then
				stamp[id] = gen
				table.insert(out, id)
			end
		end
	end
	function grid.query(lo, hi, out, stamp, gen)
		for l = 1, top do
			local lv = levels[l]
			if lv then
				local s = lv.size
				local i0, i1 = math.floor(lo[1] / s), math.floor(hi[1] / s)
				local j0, j1 = math.floor(lo[2] / s), math.floor(hi[2] / s)
				local k0, k1 = math.floor(lo[3] / s), math.floor(hi[3] / s)
				if (i1 - i0 + 1) * (j1 - j0 + 1) * (k1 - k0 + 1) > #lv.filled then
					-- a box over more cells than the level has filled reads the filled ones
					for _, c in lv.filled do
						if c[1] >= i0 and c[1] <= i1 and c[2] >= j0 and c[2] <= j1 and c[3] >= k0 and c[3] <= k1 then
							take(c[4], out, stamp, gen)
						end
					end
				else
					for i = i0, i1 do
						local ci = lv.cells[i]
						if ci then
							for j = j0, j1 do
								local cj = ci[j]
								if cj then
									for k = k0, k1 do
										local list = cj[k]
										if list then
											take(list, out, stamp, gen)
										end
									end
								end
							end
						end
					end
				end
			end
		end
	end
	return grid
end

-- A uniform grid over the records' bounding boxes, cell `cell`; returns near(p, radius) (radius at
-- most cell): the indices of the records whose boxes come within radius of p's cell neighbourhood.
-- A record over more cells than one query visits (three a side) is big (slabs, floors, long walls): it
-- goes on a levelGrid instead, so no record fills thousands of cells, and near returns the big records
-- whose boxes come within radius (and a cell, for rounding) of p, in record order, before the grid's.
-- Every caller keeps only records within radius of p by distTo, and distTo is at least the distance to
-- the record's box, so the big records left out are ones no caller keeps. The cell's slack is far over
-- the rounding of float32 axes at these coordinates.
local function cellIndex(records, cell)
	local visit = 3 * 3 * 3
	local cells, big = {}, levelGrid(cell, visit)
	local boxLo, boxHi = {}, {}
	for idx, r in records do
		local lo, hi, wlo, whi = {}, {}, {}, {}
		for a = 1, 3 do
			local e = 0
			for i = 1, 3 do
				e += math.abs(r.axes[i][a]) * r.size[i] / 2
			end
			wlo[a], whi[a] = r.pos[a] - e, r.pos[a] + e
			lo[a], hi[a] = math.floor((r.pos[a] - e) / cell), math.floor((r.pos[a] + e) / cell)
		end
		if (hi[1] - lo[1] + 1) * (hi[2] - lo[2] + 1) * (hi[3] - lo[3] + 1) > visit then
			boxLo[idx], boxHi[idx] = wlo, whi
			big.add(idx, wlo, whi)
		else
			for i = lo[1], hi[1] do
				for j = lo[2], hi[2] do
					for k = lo[3], hi[3] do
						local key = i .. "," .. j .. "," .. k
						local list = cells[key]
						if not list then
							list = {}
							cells[key] = list
						end
						table.insert(list, idx)
					end
				end
			end
		end
	end
	local stamp, gen = {}, 0
	local qlo, qhi = {}, {}
	return function(p, radius)
		gen += 1
		local out = {}
		for a = 1, 3 do
			qlo[a], qhi[a] = p[a] - radius - cell, p[a] + radius + cell
		end
		big.query(qlo, qhi, out, stamp, gen)
		local n = 0
		for _, idx in out do
			local lo, hi = boxLo[idx], boxHi[idx]
			if
				lo[1] <= qhi[1]
				and hi[1] >= qlo[1]
				and lo[2] <= qhi[2]
				and hi[2] >= qlo[2]
				and lo[3] <= qhi[3]
				and hi[3] >= qlo[3]
			then
				n += 1
				out[n] = idx
			end
		end
		for i = #out, n + 1, -1 do
			out[i] = nil
		end
		table.sort(out)
		for i = math.floor((p[1] - radius) / cell), math.floor((p[1] + radius) / cell) do
			for j = math.floor((p[2] - radius) / cell), math.floor((p[2] + radius) / cell) do
				for k = math.floor((p[3] - radius) / cell), math.floor((p[3] + radius) / cell) do
					for _, idx in cells[i .. "," .. j .. "," .. k] or {} do
						if stamp[idx] ~= gen then
							stamp[idx] = gen
							table.insert(out, idx)
						end
					end
				end
			end
		end
		return out
	end
end

-- The gate's scope: which records it pairs (the rest still close joints as solids). A record may carry
-- structural (the part has the Kit.STRUCTURAL attribute) and material (its Material's name). Members:
--   the fixed architecture (structural: walls, glass, facades, guards, stairs, raft fascias)
--   every Glass part and every Neon part (the glass rails and dividers, the LED and glow strips the
--   user named, wherever they are built)
--   the trim families named in Joint.TRIMS, by part name (brass lines, cap rails, nosings, foot rails,
--   skirtings built as fit-out)
-- except anything in a Props folder (Build.PROPS: tableware, food, bottles, menus, art; decor, never
-- joined). Furniture has no marker of its own (its models are named per piece), so its glass and
-- Neon stay in scope.
Joint.TRIMS = { "BrassLine", "CapRail", "Nosing", "FootRail", "Skirting" }
function Joint.member(r)
	local path = r.path or ""
	if string.find(path, ".Props.", 1, true) then
		return false
	end
	if r.structural or r.material == "Glass" or r.material == "Neon" then
		return true
	end
	local name = string.match(path, "([^%.]+)$") or path
	for _, t in Joint.TRIMS do
		if string.find(name, t, 1, true) then
			return true
		end
	end
	return false
end

-- The gate's geometry. records: a list of records (above); opts.up: the up of their frame (default
-- plan up); opts.skip(rec): true leaves a record out of the pairing (out of scope, Joint.member, or an
-- accepted exception; it still closes joints as a solid). Linear members (Joint.views) fall into
-- families: one finish (key), one kind, sections matching within JOINT_SECTION. For each end of each
-- member, every member of its family whose solid lies within JOINT_REACH of the end is a partner, and
-- the pair is one joint:
--   "end"     parallel (within the planner's straight-on snap) and end to end: gap = the open length
--             between the ends; plane / height = the offset between their centre lines at the end,
--             across the member's thin side / its other side
--   "lap"     parallel, one running back past the other's end, their solids overlapping by more than
--             JOINT_TOL (the least overlap of the two boxes over their separating axes): gap = the overlap
--             along the member
--   "corner"  meeting at an angle, both ends at the crossing of their centre lines (a free end running
--             on past the other's outer face is a stub, flagged by the poke): gap = the larger
--             of how far either end stops short of the inner corner's line across it and how far
--             the outer and inner corners (where the outer faces meet, and the inner faces) lie from
--             both members; plane = how far either end face pokes past the other's outer face
--   "tee"     one end at the side of a member that runs on past the crossing, beyond reach or past
--             the end's outer face to another part (a sill on past a mullion to the glass it ends
--             on): gap = how far the end face stops short of the side face, along the member;
--             plane = how far it passes the far face
-- Members apart (their sections clear of each other, or only touching, across the pair) do not meet:
-- parallel ones are two runs side by side (stacked rails, bands either side of a line, a duct's two
-- sides) and are not paired; angled ones are not paired when the end already meets a family member in
-- line with it (the next course of a stack passing the corner), and are judged otherwise (a strip set
-- a depth off its partner is still flagged).
-- For an angled pair the offset between their centre lines along the pair's normal goes to height
-- when the normal is nearer vertical than level (plan runs: tops out of line), else to plane (a run
-- on a wall: one strip prouder than the other). A gap filled by another part (a post, a mullion, a
-- corner piece) is met, not open. A joint whose gap, plane or height exceeds JOINT_TOL is an
-- offender. Returns { records, members, families, joints = { corner, tee, end, lap } (counts),
-- met (gaps found filled by another part), offenders = list of
-- { kind, a, b (paths), at (the joint point), gap, plane, height } }.
function Joint.audit(records, opts)
	opts = opts or {}
	local D = Kit.Detail
	local up, skip = opts.up or Joint.UP, opts.skip
	local tol, reach = D.JOINT_TOL, D.JOINT_REACH
	-- each bound with the records' rounding slack (Joint.rounding): x > tol reads x > tolR, x <= tol reads x <= tolR
	local slack = Joint.rounding(records)
	local tolR, reachR = tol + slack, reach + slack
	local near = cellIndex(records, reach)
	local views, byRec, families, nFamilies = {}, {}, {}, 0
	for idx, r in records do
		if not (skip and skip(r)) then
			for _, v in Joint.views(r, up, slack) do
				local fkey = r.key .. "|" .. v.kind
				local list = families[fkey]
				if not list then
					list = {}
					families[fkey] = list
				end
				for _, f in list do
					if sectionMatch(f.sec, v.sec, slack) then
						v.family = f
						break
					end
				end
				if not v.family then
					v.family = { sec = v.sec }
					table.insert(list, v.family)
					nFamilies += 1
				end
				table.insert(views, v)
				v.id = #views
				byRec[idx] = byRec[idx] or {}
				table.insert(byRec[idx], v)
			end
		end
	end

	local joints = { corner = 0, tee = 0, ["end"] = 0, lap = 0 }
	local offenders, seen, met = {}, {}, 0
	local function report(kind, M, N, at, gap, plane, height)
		local key = kind .. ":" .. math.min(M.id, N.id) .. ":" .. math.max(M.id, N.id)
		if seen[key] then
			return
		end
		seen[key] = true
		joints[kind] += 1
		if gap > tolR or plane > tolR or height > tolR then
			table.insert(
				offenders,
				{ kind = kind, a = M.rec.path, b = N.rec.path, at = at, gap = gap, plane = plane, height = height }
			)
		end
	end
	-- p lies in a part other than a and b (a post, a mullion, a corner piece)
	local function filled(p, a, b)
		for _, j in near(p, tolR) do
			local r = records[j]
			if r ~= a and r ~= b and distTo(r, p) <= tolR then
				return true
			end
		end
		return false
	end

	-- The pair M, N as lines: parallel (within the planner's straight-on snap), else their unit normal n,
	-- |a x b| and |a . b|.
	local function lines(M, N)
		local a, b = M.axis, N.axis
		local c, sn = math.abs(vdot(a, b)), vlen(vcross(a, b))
		if sn == 0 then
			return true, nil, sn, c
		end
		local n = vmul(vcross(a, b), 1 / sn)
		local hwIn = math.max(halfAlong(M.rec, vcross(n, a)), halfAlong(N.rec, vcross(n, b)))
		return hwIn * sn <= tol * (1 + c) + slack, n, sn, c
	end
	-- The offset of M's end E from N's centre line, across M's thin side and along its other side
	-- (parallel members).
	local function offsets(M, E, N)
		local q = vsub(E, N.rec.pos)
		q = vsub(q, vmul(N.axis, vdot(q, N.axis)))
		return math.abs(vdot(q, M.thin)), math.abs(vdot(q, M.other))
	end
	-- The closest points of the two centre lines (M's at a + t, N's at b + r) and the offset between
	-- them along n (angled members).
	local function closest(M, N)
		local a, b = M.axis, N.axis
		local w0 = vsub(M.rec.pos, N.rec.pos)
		local B, Dm, En = vdot(a, b), vdot(a, w0), vdot(b, w0)
		local den = 1 - B * B
		local t, r = (B * En - Dm) / den, (En - B * Dm) / den
		local PM, PN = vadd(M.rec.pos, vmul(a, t)), vadd(N.rec.pos, vmul(b, r))
		return t, r, PM, PN, vlen(vsub(PN, PM))
	end
	-- Apart: the two sections are clear of each other (or only touch, within tol) across the pair, so
	-- the members pass side by side, one above the other or one in front of the other, and do not meet.
	-- Parallel: across M's thin side or along its other side (two runs side by side: stacked rails or
	-- bands, a duct's two sides). Angled: along n (a course of a stack passing the corner of the next).
	local function apart(M, E, N)
		local par, n = lines(M, N)
		if par then
			local plane, height = offsets(M, E, N)
			return halfAlong(M.rec, M.thin) + halfAlong(N.rec, M.thin) - plane <= tolR
				or halfAlong(M.rec, M.other) + halfAlong(N.rec, M.other) - height <= tolR
		end
		local skew = select(5, closest(M, N))
		return halfAlong(M.rec, n) + halfAlong(N.rec, n) - skew <= tolR
	end

	-- joined: M's end E already meets another member of its family that is not apart from it
	local function check(M, s, u, E, N, joined)
		local a, b = M.axis, N.axis
		local parallel, n, sn = lines(M, N)
		if parallel then
			local gap = vdot(vsub(N.rec.pos, E), u) - halfAlong(N.rec, u)
			local plane, height = offsets(M, E, N)
			if
				halfAlong(M.rec, M.thin) + halfAlong(N.rec, M.thin) - plane <= tolR
				or halfAlong(M.rec, M.other) + halfAlong(N.rec, M.other) - height <= tolR
			then
				-- side by side, not in line: two runs (apart), not one run's joint
				return
			end
			if gap >= -tolR then
				if gap > tolR and filled(vadd(E, vmul(u, gap / 2)), M.rec, N.rec) then
					met += 1
					return
				end
				report("end", M, N, E, math.max(gap, 0), plane, height)
			elseif gap + 2 * halfAlong(N.rec, u) + 2 * M.hl > tolR and interpenetration(M.rec, N.rec) > tolR then
				-- N runs back over M (one lying past M's other end meets that end instead: a member shorter
				-- than JOINT_REACH has its neighbours beyond both ends in reach), their solids overlapping. Their
				-- whole boxes read against each other's sides above can overlap while the solids stand clear: a
				-- slight turn between them widens each box across the other by its length times the turn.
				report("lap", M, N, E, -gap, plane, height)
			end
			return
		end
		-- one family by their sorted sections, but not across the meeting: along n (the depth both show at
		-- the joint) one is deeper than the other by more than JOINT_SECTION, so the shallower member dies
		-- into the deeper one's face (raft slats into their fascia, flush beneath), not one run turning
		local depthM, depthN = 2 * halfAlong(M.rec, n), 2 * halfAlong(N.rec, n)
		if math.abs(depthM - depthN) > D.JOINT_SECTION * math.max(depthM, depthN) + slack then
			return
		end
		-- the closest points of the two centre lines, and their crossing P half way between
		local t, r, PM, PN, skew = closest(M, N)
		if s * t <= slack then
			-- the crossing is nearer M's other end, which makes this joint (a member shorter than
			-- JOINT_REACH has both ends in reach of it)
			return
		end
		if joined and halfAlong(M.rec, n) + halfAlong(N.rec, n) - skew <= tolR then
			-- apart along n, and M's end already meets a member in line with it: N is the next course
			-- of a stack passing the corner (a deck's bands either side of its brass line), not a
			-- second joint. An end with no other partner is still judged (a strip set a depth off).
			return
		end
		local P = vmul(vadd(PM, PN), 1 / 2)
		local dM = M.hl - s * t -- how far M's end runs past P
		if math.abs(dM) > reachR then
			return
		end
		local dN = N.hl - math.abs(r) -- how far N's nearer end runs past P
		local nUp = math.abs(vdot(n, up))
		local plane, height = 0, 0
		if nUp >= math.sqrt(1 - nUp * nUp) then
			height = skew
		else
			plane = skew
		end
		-- A member whose end runs on past the other's outer face (more than tol) to another part (a sill
		-- on past a mullion to the glass it ends on) is the through member of a T, not one side of a
		-- corner: N through only, M's end meets N's side (a tee); M through only, N's end is the joint
		-- (read from that end). A run-on whose end is free is a stub: still a corner, flagged by its poke.
		local uN = vmul(b, r >= -slack and 1 or -1)
		local EN = vadd(N.rec.pos, vmul(uN, N.hl))
		-- (probed just past the end, so a neighbour that only ends level with it does not count)
		local mPast = dM * sn > halfAlong(N.rec, across(u, b)) + tolR
			and filled(vadd(E, vmul(u, 2 * tol)), M.rec, N.rec)
		local nPast = dN > reachR
			or (dN * sn > halfAlong(M.rec, across(uN, a)) + tolR and filled(vadd(EN, vmul(uN, 2 * tol)), M.rec, N.rec))
		if mPast and not nPast then
			return
		end
		if math.abs(dN) <= reachR and not (nPast and not mPast) then
			local iM, iN = across(vmul(uN, -1), u), across(vmul(u, -1), uN)
			local hwM, hwN = halfAlong(M.rec, iM), halfAlong(N.rec, iN)
			local k, m = vdot(u, iN), vdot(iM, iN)
			local O = vadd(P, vadd(vmul(u, (m * hwM - hwN) / k), vmul(iM, -hwM)))
			local I = vadd(P, vadd(vmul(u, (hwN - m * hwM) / k), vmul(iM, hwM)))
			-- each end reaches at least the inner corner's line across it (else it stops short, past
			-- the corner square, where O and I are still covered)
			local gap = 0
			for _, e in { { E, u, dM }, { EN, uN, dN } } do
				local short = vdot(vsub(I, P), e[2]) - e[3]
				if short > tolR then
					if filled(vadd(e[1], vmul(e[2], short / 2)), M.rec, N.rec) then
						met += 1
					else
						gap = math.max(gap, short)
					end
				end
			end
			for _, X in { O, I } do
				local d = math.min(distTo(M.rec, X), distTo(N.rec, X))
				if d > tolR then
					if filled(X, M.rec, N.rec) then
						met += 1
					else
						gap = math.max(gap, d)
					end
				end
			end
			local poke = 0
			for _, sg in { -1, 1 } do
				poke = math.max(
					poke,
					-vdot(vsub(vadd(E, vmul(iM, sg * hwM)), P), iN) - hwN,
					-vdot(vsub(vadd(EN, vmul(iN, sg * hwN)), P), iM) - hwM
				)
			end
			report("corner", M, N, P, gap, math.max(plane, poke), height)
		elseif nPast then
			local nu = across(vmul(u, -1), b) -- from N's centre line toward M
			local mM = vcross(n, a)
			local hwM, hwN = halfAlong(M.rec, mM), halfAlong(N.rec, nu)
			local k = vdot(u, nu)
			local gap, poke = 0, 0
			for _, sg in { -1, 1 } do
				local X = vadd(E, vmul(mM, sg * hwM))
				local sx = vdot(vsub(X, P), nu)
				local short = (hwN - sx) / k -- along M, from its end corner to N's near face
				if short > tolR then
					if filled(vadd(X, vmul(u, short / 2)), M.rec, N.rec) then
						met += 1
					else
						gap = math.max(gap, short)
					end
				end
				poke = math.max(poke, -hwN - sx)
			end
			report("tee", M, N, E, gap, math.max(plane, poke), height)
		end
	end

	for _, M in views do
		for _, s in { -1, 1 } do
			local u = vmul(M.axis, s)
			local E = vadd(M.rec.pos, vmul(u, M.hl))
			local partners, joined = {}, false
			for _, j in near(E, reachR) do
				for _, N in byRec[j] or {} do
					if
						N.rec ~= M.rec
						and N.family == M.family
						and N.rec.door == M.rec.door
						and distTo(N.rec, E) <= reachR
					then
						table.insert(partners, N)
						joined = joined or not apart(M, E, N)
					end
				end
			end
			for _, N in partners do
				check(M, s, u, E, N, joined)
			end
		end
	end
	return {
		records = #records,
		members = #views,
		families = nFamilies,
		joints = joints,
		met = met,
		offenders = offenders,
	}
end

-- Coplanar overlaps (Kit.Detail.COPLANAR_TOL; studio/gates/joints.luau reports them as their own count): every
-- face of every block record (wedges and cylinders are left out) against every other record's faces with the same
-- outward normal (within COPLANAR_TOL across the face) and in one plane (the other face's centre within COPLANAR_TOL
-- of the face's plane, measured along the face's own normal, so the test reads the same anywhere in the world): when
-- the two rectangles overlap by more than COPLANAR_TOL both ways in that plane, the pair z-fights (a sign or trim
-- flush with the wall it is set into, two caps over one strip). Either face's plane may pass the pair. Faces that only meet at an edge, or face each other (one part
-- on another), are not overlaps, nor is a shared face buried in a solid (just outside it, at the overlap's centre,
-- another part). opts.skip(rec) as Joint.audit's. Returns { faces, overlaps = list of
-- { a, b (paths), at (the overlap's centre), normal, area, same (one finish: the flicker shows least) } } (each
-- pair once, at the first overlap found).
function Joint.coplanar(records, opts)
	opts = opts or {}
	local tol, skip = Kit.Detail.COPLANAR_TOL, opts.skip
	-- the bound with the records' rounding slack (Joint.rounding): x > tol reads x > tolR, x <= tol reads x <= tolR; two
	-- faces within tolR of one plane lie at most SLABS tol-wide slabs apart
	local slack = Joint.rounding(records)
	local tolR = tol + slack
	local SLABS = math.ceil(tolR / tol)
	-- faces bucketed by normal (rounded to tol) and plane offset (in tol-wide slabs; a face is looked up in its slab
	-- and the SLABS either side), and within a bucket on a grid of CELL-stud cubes over each face's box (a face over more
	-- cells than MAX_CELLS is big: it goes on its bucket's list, which faces read through a levelGrid: floors, long
	-- walls)
	local CELL, MAX_CELLS = 2 * Kit.Detail.JOINT_REACH, 8
	local buckets, nFaces = {}, 0
	-- per normal key, per axis: the least and greatest of its faces' normals (lo, hi) and of their sizes (absLo, absHi)
	local spread = {}
	-- the string keys' numbers (the normal's, the slab's) have "+ 0": a negated axis carries -0 components, and a
	-- face's offset can come out -0, which round and floor keep and tostring writes "-0", a bucket apart from its
	-- 0 twin (and one no lookup reaches, as slab + ds comes out 0). The cell keys floor c +- e with e at least tol,
	-- never -0, and the levelGrids' number keys hold -0 and 0 as one
	local function nkey(n)
		local x, y, z = math.round(n[1] / tol) + 0, math.round(n[2] / tol) + 0, math.round(n[3] / tol) + 0
		return x .. "," .. y .. "," .. z
	end
	local faces = {}
	for idx, r in records do
		if r.shape == "Block" and not (skip and skip(r)) then
			for i = 1, 3 do
				for _, sg in { -1, 1 } do
					local n = vmul(r.axes[i], sg)
					local c = vadd(r.pos, vmul(n, r.size[i] / 2))
					local j, k = i % 3 + 1, (i + 1) % 3 + 1
					local f = {
						rec = idx,
						n = n,
						c = c,
						u = r.axes[j],
						v = r.axes[k],
						hu = r.size[j] / 2,
						hv = r.size[k] / 2,
						d = vdot(n, c),
					}
					f.key = nkey(n)
					f.slab = math.floor(f.d / tol) + 0
					nFaces += 1
					f.id = nFaces
					table.insert(faces, f)
					local sp = spread[f.key]
					if not sp then
						sp = { lo = { n[1], n[2], n[3] }, hi = { n[1], n[2], n[3] }, absLo = {}, absHi = {} }
						for a = 1, 3 do
							sp.absLo[a], sp.absHi[a] = math.abs(n[a]), math.abs(n[a])
						end
						spread[f.key] = sp
					end
					for a = 1, 3 do
						sp.lo[a], sp.hi[a] = math.min(sp.lo[a], n[a]), math.max(sp.hi[a], n[a])
						local m = math.abs(n[a])
						sp.absLo[a], sp.absHi[a] = math.min(sp.absLo[a], m), math.max(sp.absHi[a], m)
					end
					local bkey = f.key .. "|" .. f.slab
					local b = buckets[bkey]
					if not b then
						b = { cells = {}, big = {} }
						buckets[bkey] = b
					end
					local lo, hi = {}, {}
					for a = 1, 3 do
						local e = math.abs(f.u[a]) * f.hu + math.abs(f.v[a]) * f.hv + tol
						lo[a], hi[a] = math.floor((c[a] - e) / CELL), math.floor((c[a] + e) / CELL)
					end
					f.lo, f.hi = lo, hi
					if (hi[1] - lo[1] + 1) * (hi[2] - lo[2] + 1) * (hi[3] - lo[3] + 1) > MAX_CELLS then
						table.insert(b.big, f)
					else
						for x = lo[1], hi[1] do
							for y = lo[2], hi[2] do
								for z = lo[3], hi[3] do
									local ck = x .. "," .. y .. "," .. z
									local list = b.cells[ck]
									if not list then
										list = {}
										b.cells[ck] = list
									end
									table.insert(list, f)
								end
							end
						end
					end
				end
			end
		end
	end
	-- the overlap of face g's rectangle with face f's: separating axes of two rectangles in one plane (f's u and v,
	-- and g's); when they overlap, its extent along f's axes
	local function overlap(f, g)
		local q = vsub(g.c, f.c)
		local lo, hi = {}, {}
		for t, ax in { f.u, f.v, g.u, g.v } do
			local cq = vdot(q, ax)
			local hf = math.abs(vdot(f.u, ax)) * f.hu + math.abs(vdot(f.v, ax)) * f.hv
			local hg = math.abs(vdot(g.u, ax)) * g.hu + math.abs(vdot(g.v, ax)) * g.hv
			local a0, a1 = math.max(-hf, cq - hg), math.min(hf, cq + hg)
			if a1 - a0 <= tolR then
				return nil
			end
			if t <= 2 then
				lo[t], hi[t] = a0, a1
			end
		end
		return lo, hi
	end
	local overlaps, seen = {}, {}
	local near = cellIndex(records, Kit.Detail.JOINT_REACH)
	local function try(f, g)
		if
			g.rec == f.rec
			or math.abs(vdot(f.n, vsub(g.c, f.c))) > tolR
			or records[g.rec].door ~= records[f.rec].door
		then
			return
		end
		local a, b = math.min(f.rec, g.rec), math.max(f.rec, g.rec)
		local key = a .. ":" .. b
		if seen[key] then
			return
		end
		local lo, hi = overlap(f, g)
		if lo then
			seen[key] = true
			local mu, mv = (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2
			local at = vadd(f.c, vadd(vmul(f.u, mu), vmul(f.v, mv)))
			-- hidden: just outside the faces at the overlap's centre lies inside a part, so the shared face is buried
			-- in a solid (a leaf in its pocket, a tenon in its leg). The probe stands Joint.PROBE_OUT tol out, and a
			-- part within the rounding slack of it holds it (a probe on a part's side face reads inside it)
			local out = vadd(at, vmul(f.n, Joint.PROBE_OUT * tol))
			for _, j in near(out, slack) do
				if distTo(records[j], out) <= slack then
					return
				end
			end
			table.insert(
				overlaps,
				{
					a = records[a].path,
					b = records[b].path,
					normal = f.n,
					same = records[a].key ~= nil and records[a].key == records[b].key,
					ka = records[a].key,
					kb = records[b].key,
					at = at,
					area = (hi[1] - lo[1]) * (hi[2] - lo[2]),
				}
			)
		end
	end
	-- Which faces of a bucket can overlap f. overlap(f, g) passes only when, along g.u and along g.v, f's rectangle
	-- reaches g's; so some point y of g's rectangle lies, in g's plane, within f's projection on it, and on every world
	-- axis a, g.c - f.c = (g.c - y) + (y - f.c) is at most g's box (its extent e[a]) plus f's projection's extent
	-- (at most (f.hu + f.hv) sqrt(1 - g.n[a]^2)) plus how far f.c lies off g's plane times |g.n[a]|. That offset is
	-- g.d - f.d (under SLABS + 1 tol: g lies within SLABS slabs of f's) less f.c . (g.n - f.n) (at most f.c's size per axis
	-- times the spread of the normals in the key). A face reads its buckets' levelGrids (each face filed by its box) over the box those
	-- terms give it, the key's normals taken at their least and greatest per axis, and a CELL more, far over the
	-- rounding of float32 axes. The faces it skips are ones whose try would do nothing, and the rest run in the order
	-- the bucket's big list and its cells give them, so each pair's first overlap and the list's order are those of
	-- trying every face.
	local function fileOn(grid, id, g)
		local lo, hi = {}, {}
		g.e = {}
		for a = 1, 3 do
			g.e[a] = math.abs(g.u[a]) * g.hu + math.abs(g.v[a]) * g.hv
			lo[a], hi[a] = g.c[a] - g.e[a], g.c[a] + g.e[a]
		end
		grid.add(id, lo, hi)
	end
	-- the bucket's big faces on a levelGrid by face id; its small faces on another by rank, the order reading its
	-- cells meets each first (the cells table is complete and unchanged, so the order is the same on every read)
	local function bigGrid(b)
		if not b.bigGrid then
			b.bigGrid = levelGrid(CELL, MAX_CELLS)
			for _, g in b.big do
				fileOn(b.bigGrid, g.id, g)
			end
		end
		return b.bigGrid
	end
	local function smallGrid(b)
		if not b.smallGrid then
			b.smallGrid, b.byRank = levelGrid(CELL, MAX_CELLS), {}
			for _, list in b.cells do
				for _, g in list do
					if not g.rank then
						table.insert(b.byRank, g)
						g.rank = #b.byRank
						fileOn(b.smallGrid, g.rank, g)
					end
				end
			end
		end
		return b.smallGrid
	end
	local stamp, gen = {}, 0
	local qlo, qhi, half = {}, {}, {}
	-- the ids grid returns for f's box (half its extents) whose faces (byId) have boxes meeting it, ascending
	local function read(grid, byId, f)
		gen += 1
		local ids = {}
		grid.query(qlo, qhi, ids, stamp, gen)
		local n = 0
		for _, id in ids do
			local g = byId[id]
			if
				math.abs(g.c[1] - f.c[1]) <= half[1] + g.e[1]
				and math.abs(g.c[2] - f.c[2]) <= half[2] + g.e[2]
				and math.abs(g.c[3] - f.c[3]) <= half[3] + g.e[3]
			then
				n += 1
				ids[n] = id
			end
		end
		for i = #ids, n + 1, -1 do
			ids[i] = nil
		end
		table.sort(ids)
		return ids
	end
	for _, f in faces do
		local sp, off = spread[f.key], (SLABS + 1) * tol
		for a = 1, 3 do
			off += (sp.hi[a] - sp.lo[a]) * math.abs(f.c[a])
		end
		for a = 1, 3 do
			half[a] = (f.hu + f.hv) * math.sqrt(math.max(0, 1 - sp.absLo[a] ^ 2)) + off * sp.absHi[a] + CELL
			qlo[a], qhi[a] = f.c[a] - half[a], f.c[a] + half[a]
		end
		local small = (f.hi[1] - f.lo[1] + 1) * (f.hi[2] - f.lo[2] + 1) * (f.hi[3] - f.lo[3] + 1) <= MAX_CELLS
		for ds = -SLABS, SLABS do
			local b = buckets[f.key .. "|" .. (f.slab + ds)]
			if b then
				if #b.big > 0 then
					for _, id in read(bigGrid(b), faces, f) do
						try(f, faces[id])
					end
				end
				-- a small face reads the cells of its own box; a big one the bucket's small faces near it
				if small then
					for x = f.lo[1], f.hi[1] do
						for y = f.lo[2], f.hi[2] do
							for z = f.lo[3], f.hi[3] do
								for _, g in b.cells[x .. "," .. y .. "," .. z] or {} do
									try(f, g)
								end
							end
						end
					end
				elseif next(b.cells) then
					for _, rank in read(smallGrid(b), b.byRank, f) do
						try(f, b.byRank[rank])
					end
				end
			end
		end
	end
	return { faces = nFaces, overlaps = overlaps }
end

-- Plan direction -> world direction (Kit.world without the origin).
local function worldDir(v)
	return Vector3.new(v[1], v[3], -v[2])
end

-- Builds the run Kit.Joint.plan(points, section, opts) describes into parent: the members named
-- `name`, the corner pieces `name .. "Corner"` (Part blocks and WedgeParts), finished as Kit.finish
-- with finish and opts (opts.cornerFinish, when given, finishes the corner pieces instead: a frame
-- finish at glass corners). Returns the parts in plan order (members, then corner pieces).
function Kit.run(parent, name, points, section, finish, opts)
	opts = opts or {}
	local parts = {}
	for _, s in Joint.plan(points, section, opts) do
		local isCorner = s.role == "corner"
		local p = Instance.new(s.shape == "Wedge" and "WedgePart" or "Part")
		p.Name = isCorner and name .. "Corner" or name
		p.Size = Vector3.new(s.size[1], s.size[2], s.size[3])
		p.CFrame = CFrame.fromMatrix(Kit.world(s.centre[1], s.centre[2], s.centre[3]), worldDir(s.x), worldDir(s.y))
		Kit.finish(p, isCorner and opts.cornerFinish or finish, opts)
		p.Parent = parent
		table.insert(parts, p)
	end
	return parts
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

-- Names Seat `seat` in a tablet place's seat Folder (Kit.tabletPlace) as an ObjectValue called `name`.
function Kit.tabletSeat(list, seat, name)
	local ref = Instance.new("ObjectValue")
	ref.Name = name
	ref.Value = seat
	ref.Parent = list
	return ref
end

-- A sign's line of lettering that fits its plate: `label` (a TextLabel on a PixelsPerStud SurfaceGui) fills row `row`
-- of `rows` (default 1 of 1) less a margin all round equal to the design's own margin above and below the text,
-- (rowPx - textPx) / 2, so the sides keep it too. The text stays `textPx` high where the string fits and shrinks
-- (TextScaled, capped at textPx) only where it is wider than the plate allows. Pixels are the SurfaceGui's.
-- TextWrapped is left as TextScaled sets it (true): setting it false turns TextScaled off, leaving the default size.
function Kit.fitLine(label, textPx, rowPx, row, rows)
	row, rows = row or 1, rows or 1
	local margin = math.max(0, (rowPx - textPx) / 2)
	label.Size = UDim2.new(1, -2 * margin, 1 / rows, -2 * margin)
	label.Position = UDim2.new(0, margin, (row - 1) / rows, margin)
	label.TextScaled = true
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = textPx
	cap.Parent = label
	return label
end

-- Audio build helpers (README section 14): every server-built sound (Systems.Sound, Build.sizzle, Walls.swing's
-- doors, LiftBuild's cars and DistrictSound) makes its players, emitters, carriers and wires here.
Kit.Audio = {}

-- A Wire from one audio instance to another, in `parent`.
function Kit.Audio.wire(parent, from, to)
	local w = Instance.new("Wire")
	w.SourceInstance = from
	w.TargetInstance = to
	w.Parent = parent
	return w
end

-- An AudioEmitter in `parent` rolling off by roll's mode between its near and far.
function Kit.Audio.emitter(parent, roll)
	local e = Instance.new("AudioEmitter")
	e.DistanceAttenuationMode = roll.mode
	e.DistanceAttenuationBounds = NumberRange.new(roll.near, roll.far)
	e.Parent = parent
	return e
end

-- A hidden carrier named `name` at plan (p[1], p[2]) and world height of plan z, with an emitter (above); returns
-- the carrier and the emitter.
function Kit.Audio.carrier(m, name, p, z, roll)
	local t = Kit.Detail.CARRIER_T / 2
	local c =
		Kit.box(m, name, p[1] - t, p[2] - t, z - t, p[1] + t, p[2] + t, z + t, Kit.Palette.Invisible, { decor = true })
	c.AudioCanCollide = false
	return c, Kit.Audio.emitter(c, roll)
end

-- The AudioPlayer of Kit.Sound.Assets[key] in `parent`, named `name` (the key by default), at the asset's volume.
function Kit.Audio.player(parent, key, looping, autoPlay, name)
	local a = Kit.Sound.Assets[key]
	local player = Instance.new("AudioPlayer")
	player.Name = name or key
	player.Asset = "rbxassetid://" .. a.id
	player.Volume = a.volume
	player.Looping = looping
	player.AutoPlay = autoPlay
	player.Parent = parent
	return player
end

-- Plan points {x, y, z} spread over rect {x0, y0, x1, y1} at height z for an outdoor zone's emitters: the rect cut
-- into the fewest equal cells no longer than `spacing` on either side, a point at each cell's centre (a long thin
-- rect gets a line of points down its middle, a small one its centre).
function Kit.Audio.spread(r, spacing, z)
	local nx = math.max(1, math.ceil((r[3] - r[1]) / spacing))
	local ny = math.max(1, math.ceil((r[4] - r[2]) / spacing))
	local out = {}
	for i = 1, nx do
		for j = 1, ny do
			table.insert(out, { r[1] + (i - 0.5) * (r[3] - r[1]) / nx, r[2] + (j - 0.5) * (r[4] - r[2]) / ny, z })
		end
	end
	return out
end

-- key's player in `parent` for a zone of Kit.Sound.Zones (or Kit.Sound.Outdoor): looping and playing on its own, or
-- neither in a oneShot zone; then an AudioFilter (<key>Filter) where its asset has a lowpass, and an AudioFader
-- (<key>Fader, at its built volume) for one of the zone's faded sounds, each wired from the one before. Returns the
-- player and the chain's last instance, which the caller wires to its emitters.
function Kit.Audio.chain(parent, key, zone)
	local player = Kit.Audio.player(parent, key, not zone.oneShot, not zone.oneShot)
	local out = player
	local cut = Kit.Sound.Assets[key].lowpass
	if cut then
		local filter = Instance.new("AudioFilter")
		filter.Name = key .. "Filter"
		filter.FilterType = Kit.Sound.lowpassFilter
		filter.Frequency = cut
		filter.Parent = parent
		Kit.Audio.wire(parent, out, filter)
		out = filter
	end
	local level = zone.faded and zone.faded[key]
	if level then
		local fader = Instance.new("AudioFader")
		fader.Name = key .. "Fader"
		fader.Volume = level
		fader.Parent = parent
		Kit.Audio.wire(parent, out, fader)
		out = fader
	end
	return player, out
end

-- The house-wide values several sections share (the clubbers, the NPCs, the HUDs, the motion settings). ReduceMotion
-- is set with Kit.Settings, whose attribute prefix names it.
Kit.House = {
	NpcScale = 1.2, -- every NPC scaled up whole (the user: "Make them 20% taller from baseline")
	HudDisplayOrder = 5, -- the house HUDs' DisplayOrder: above the default GUIs, under the core UI
	AgentRadius = 2, -- the path agent (at most 5, G1): fits the VIP ledge's 6-wide gap on Kit.ClubLife.VoxelSize voxels
}

-- ECLIPSE life (phase 6e, README section 14 "ECLIPSE LIFE"): the club's NPCs, camera shake and
-- player dancing. ServerScriptService.DalbitClub.ClubLife reads this table at run time and
-- publishes Client (and Anim as Anim_<Name>) as attributes of ReplicatedStorage.ClubLife.
Kit.ClubLife = {
	-- Roblox's default R15 animations, for the NPCs' walk, run, idle and sit: Walk and Run are the standard walk and
	-- run a default avatar's HumanoidDescription carries (their KeyframeSequences are named 913402848_walk and
	-- 913376220_run); Idle and Sit the player Animate script's own, load-tested in DALBIT's Play on 2026-10-29
	-- (Length > 0)
	Default = {
		Walk = 913402848,
		Run = 913376220,
		Idle = 507766666,
		Sit = 2506281703,
	},
	-- the uploaded animations (built by studio/anim/build_anims.py from its pose data, uploaded by the
	-- user); an id of 0 is skipped
	Anim = {
		Bounce = 82640534607084, -- easy groove
		TwoStep = 113557548708337, -- easy groove
		ArmSway = 125056486195435, -- easy groove
		FistPump = 73927205451932, -- energetic
		Shuffle = 88956306828852, -- energetic
		Jump = 125083698323687, -- energetic
		Spin = 97088282320473, -- showy
		HandsUpWave = 139697627411429, -- showy
		-- brief 18 item 16's moves (Moves below)
		Hakken = 123817949570109, -- hard: the gabber's fast heel-and-toe stomp
		Jumpstyle = 97977539204677, -- hard: the jumpstyle kick-and-jump
		JumpstyleMirror = 104097688531754, -- hard: Jumpstyle with left and right swapped, the face-to-face partner (PairPartner)
		RunningMan = 106476147303650, -- hard
		TStep = 87543550737761, -- hard
		Stomp = 118836396335665, -- hard: the fist-pump stomp
		Jacking = 121869130346268, -- club: the house jack, the body rolling on the beat
		CuttingShapes = 129449485374372, -- club
		BerlinSway = 76937383854159, -- club: the techno sway
		Liquid = 125082874675856, -- arms: the hands orbiting each other, the liquid arm wave (uploaded as Glowsticks)
		-- the shop's dances (6c, brief 25 item 3; studio/anim/out/Shop, uploaded by the user): sold in the MOON panel,
		-- played by the buyer
		Tutting = 71231238959226, -- club: the arms in sharp right angles round the head
		Waacking = 139178943368208, -- club: the arms whipping over the shoulders
		HeelTurn = 81597278917072, -- club: a heel pivot into a turn
		SteelStomp = 75372414344303, -- club: UNBROKEN's point choreography, sharp and athletic
		ShuffleKick = 115470848718728, -- hard: the shuffle with a kick out
		HardstyleKick = 102176882371922, -- hard: the hardstyle kick on the beat
		DjDecks = 138149035280019, -- Hina: hands on the decks, head nod (loop)
		DjHeadphone = 85225637022367, -- Hina: a headphone cup pressed to one ear (loop)
		DjHandsUp = 125751467177610, -- Hina: hands up, then back to the decks (loop; also once on each drop until
		-- DjgHandsUp is uploaded)
		DjPoint = 134957542423636, -- Hina: points at the crowd (once)
		DjWave = 109823182998253, -- Hina: waves to the crowd (once)
		-- brief 18 item 52's gear animations (studio/anim/out/DJ; studio/club/client/DjGearTimes.luau has their
		-- lengths and contact times)
		DjgLoad = 125892976070429,
		DjgMixCueA = 134395347416645,
		DjgMixCueB = 127461393205961,
		DjgPhonesUp = 107812872108741,
		DjgJogFindA = 94363524517875,
		DjgJogFindB = 77926638860809,
		DjgCueA = 120567192586660,
		DjgCueB = 108361803375778,
		DjgPlayA = 118226448564246,
		DjgPlayB = 101319515981013,
		DjgNudgeA = 80215698273561,
		DjgNudgeB = 118991918045393,
		DjgFaderA = 133786225073793,
		DjgFaderB = 73007425564258,
		DjgEqSwapA = 128843952837784,
		DjgEqSwapB = 113644378979033,
		DjgFilter = 100330324684635,
		DjgRide = 133752820162080,
		DjgDropBass = 101459292154947,
		DjgDropSlamA = 103997331124311,
		DjgDropSlamB = 115576052009866,
		DjgDropFilter = 138097075872871,
		DjgPrepJogA = 126975050137681,
		DjgPrepJogB = 95691673999367,
		DjgPrepLaptop = 88523581746599,
		DjgPrepPhonesS = 119579109991996,
		DjgPrepPhonesN = 119274865420682,
		-- off the gear at the deck spot: the hype moves (DjgHandsUp ClubShake's after each drop action) and the deck
		-- dances
		DjgPoint = 131874061070811,
		DjgWave = 78173801009633,
		DjgHandsUp = 103310930821027,
		DjgGroove = 98239639361627,
		DjgSway = 94613464905595,
	},
	-- the crowd (ClubLife, on the server)
	Dancers = 16, -- the club's dancers: the user's dancer looks, the clubbers' and the rave dancers' (each
	-- pool twice as many women as men), each worn once before any twice, each presentation
	-- keeping its pool's share (HouseRules.roster)
	ClubberShare = 1 / 3, -- the experienced clubbers' share of the ECLIPSE crowd (brief 18 item 25: about a third,
	-- mixed with the upscale looks), in ClubberLookData.LOOKS' looks: for the clubbers'
	-- behaviour in ClubLife
	RaveShare = 1 / 3, -- the rave dancers' share of the pit's Dancers (brief 58 answer 10: a third of the
	-- regulars, every night), in RaveLookData.CROWD_LOOKS' looks, out of the upscale looks'
	-- share; the clubbers keep theirs (ClubLifeCast.dancers)
	NpcScale = Kit.House.NpcScale, -- every NPC's scale (Kit.House)
	DanceTime = { 120, 240 }, -- seconds per dance stint (the user: 2 to 4 minutes)
	SitTime = { 60, 120 }, -- seconds per sit (the user: 1 to 2 minutes)
	StartDancing = 2 / 3, -- the share dancing at start (the user: about two thirds)
	StartMin = 10, -- seconds left at least at start, so nobody leaves at once
	SpotSpacing = 4, -- the grid between pit spots: a body width (about 2) plus elbow room
	SpotReach = 1.5, -- arrived at a spot within this
	AgentRadius = Kit.House.AgentRadius, -- the path agent's radius (Kit.House)
	VoxelSize = 4, -- studs per navmesh voxel: the grid PathfindingService builds its walkable area on
	AgentHeight = Plan.AVATAR_H, -- the path agent's height, and NpcWalk's clearance and sight heights: a standing body
	WalkSpeed = 8, -- a stroll, slower than a player
	MovingSpeed = 0.5, -- above this speed the walk plays
	-- the stride speeds (studs a second) the walk and run match at their authored rate, on a rig of StrideHipHeight;
	-- a rig's height scale is its HipHeight over StrideHipHeight. From Roblox's R15 Animate script
	-- (humanoidAnimateR15), whose blend was "established empirically using" this walk: it plays the walk at rate 1
	-- where speed / 16 * 1.25 / heightScale is its normalizedWalkSpeed 0.5, and the run where it is normalizedRunSpeed 1
	WalkStride = 16 * 0.5 / 1.25,
	RunStride = 16 * 1 / 1.25,
	StrideHipHeight = 2, -- the Animate script's HumanoidHipHeight: the HipHeight of a rig at height scale 1
	Tick = 0.2, -- seconds between crowd updates
	WaypointReach = 2, -- a step off a seat has reached its floor point within this (NpcWalk.stepOff)
	WaypointSpacing = 4, -- studs between a path's waypoints (PathfindingService's own default, set here so the
	-- lookahead below is measured against it)
	WaypointLookahead = 4, -- a walker heads for the next waypoint once within this of the current one, so it never
	-- reaches one and stops: past WaypointReach plus a Tick's walk, so a late tick still turns
	-- it in time; at most WaypointSpacing, so it cuts a corner by under a waypoint's gap
	ProgressMin = 1, -- studs gained that count as progress
	BlockedTime = 2.5, -- seconds without progress before a re-plan
	StuckTime = 8, -- seconds without progress (one clock across re-plans) before a walker is stuck and gives
	-- up (the user: teleport only when truly stuck): several re-plans round a blocker, long
	-- enough for a player standing in the way to move on
	TargetTries = 3, -- seats or spots tried before the reset, each walk given up stuck or with no path
	SeatChoice = 6, -- a random pick among this many nearest free seats
	ApproachGap = 1.5, -- stand this far past a seat's edge to sit
	SitReach = 2.5, -- sit within this of the approach point
	FloorProbe = 6, -- the floor raycast's depth under an approach point
	StandTime = 1.5, -- seconds to step back off a seat; one still on the furniture then is set onto the floor
	StandRoom = 2, -- studs across a standing body's clearance box (NpcWalk.clear): a 1.2x body's width
	StandStep = 0.5, -- studs over the floor the clearance box starts: lower parts (rugs, thresholds) are
	-- walked over; a body this near the floor's height has stepped off
	StandRings = 4, -- rings round a seat searched for a clear place to stand by it when its front, sides and
	-- back have none (NpcWalk.approaches): out to a bench's open end
	StandDirs = 16, -- points on each ring: 8 missed the gap in front of a U-booth's middle back seat
	SlideTime = 1, -- seconds a sitter takes to slide one seat along a bench (NpcSlide: a slide past n seats
	-- takes n of these)
	SlidingAttribute = "Sliding", -- on a character while it slides along a bench (NpcWalk.slide): not yet in its seat
	-- (SeatGroups.bench, NpcWalk.slide), like shuffling into a booth
	AvoidRadius = 4, -- a player closer than this ahead is walked round
	AvoidCone = 0.3, -- the dot product over which a player counts as ahead
	AvoidStep = 3, -- the sidestep round a player
	NpcHeft = 3, -- NPC part density over its material's own: a player's push moves one a little, never flings it
	DriftGap = { 6, 14 }, -- seconds between a dancer's drifts across the floor (the user: "walk a bit")
	-- DriftReach (set below from SpotSpacing): studs to the spot a drift picks, the next spot or the one past it
	DriftSpeed = 3, -- a slow drift, under half the WalkSpeed stroll, so the dance reads over it
	DriftTimeout = 6, -- seconds a drift or shuffle back may take before the dancer walks back instead: about
	-- twice the longest drift at DriftSpeed
	SettleTime = 1.5, -- seconds a dancer pushed SpotReach off its spot waits before shuffling back
	FaceResponsiveness = 10, -- the dancer's AlignOrientation: turns to face the DJ in about half a second
	FaceJitter = 20, -- degrees a dancer may face off the DJ: still reads as facing the decks
	Fade = 0.3, -- seconds a track fades in or out
	-- the crowd's moves (brief 18 item 16) in three sets: Hard for hard techno, Club for club techno and house, Arms
	-- the arm moves of either. Every name is a key of Anim, in one set only. Dances (set below) is all of them
	Moves = {
		Hard = { "Hakken", "Jumpstyle", "RunningMan", "TStep", "Stomp", "FistPump", "Shuffle", "Jump" },
		Club = { "Jacking", "CuttingShapes", "BerlinSway", "Bounce", "TwoStep", "ArmSway", "Spin" },
		Arms = { "HandsUpWave", "Liquid" },
	},
	MoveOrder = { "Hard", "Club", "Arms" }, -- the sets in Dances' order, so in the dance HUD's
	-- the moves only ClubLife's crowd plays (ClubDance), left out of the house's club guests' Kit.Npc.Dances (Life):
	-- Jumpstyle is a pair move, and the new hard steps fit only the hard set's mix at the track's tempo, where the
	-- guests dance at a free tempo. Liquid, an arm move like HandsUpWave, reads at any tempo, so the guests dance it too
	ClubOnly = { "Jumpstyle", "Hakken", "RunningMan", "TStep", "Stomp" },
	-- the mix: per kind of track, each move set's share of the moves drawn (ClubDance). A hard track is a key on
	-- ECLIPSE's Kit.Sound.Party list, a club track any other (the user: 70% hard, 20% arms, 10% club on a hard track,
	-- the other way round on a club track). Hype (the B2B's hype DJs, set below) is the hard row without club moves
	Mix = {
		Hard = { Hard = 0.7, Arms = 0.2, Club = 0.1 },
		Club = { Club = 0.7, Arms = 0.2, Hard = 0.1 },
	},
	PhraseBeats = 32, -- a phrase: 8 bars of 4/4, the unit club tracks are built in
	DropBoost = 1, -- phrases after each drop in which the hard share rises (the user: one phrase), on a
	-- hard track or in the event only (DanceTempo.hyped, the modes table): a club track's
	-- drop on a normal night lifts nothing
	DropLift = 0.2, -- the hard share's rise then, the other sets scaled down to make room: a hard track's
	-- 70% becomes 90%, a club track's 10% becomes 30%
	ClubberHard = 2, -- an experienced clubber (brief 18 item 25, about a third of the crowd) weighs the
	-- hard set this many times as much on every track, the rest scaled to make room
	-- crowd moments: on a peak (a drop the cue map flags "peak") a share of the dancing crowd plays its kind of track's
	-- Moment move together, on the beat, then goes back to its move (the user: jump on hard tracks, hands up on club)
	Moment = { Hard = "Jump", Club = "HandsUpWave" },
	MomentPeaks = { 1, 2 }, -- peaks b3 marks on a track (the user's one or two)
	MomentEvery = { 1, 2 }, -- tracks between moments outside the event (about one every one or two); MomentChance
	-- (set below) is from these. In the event every peak has one
	MomentShare = { 0.5, 1 }, -- the share of the dancing crowd in a moment, drawn per moment: at least half joins
	MomentBeats = 8, -- the track's beats a moment lasts: two bars of 4/4
	-- each dancer's lag behind the beat in a moment, and a hype DJ's on a drop's Jump (ClubDance.lag; the user: "not
	-- everyone is literally perfect timing ... but they generally are accurate to the song"): never early, lognormal
	-- seconds after the beat, its median `median`, log-sigma `spread`, clamped at `cap`. 5% to 95% falls at about 28
	-- to 89 ms, with a thin tail to 180 ms
	MomentLag = { median = 0.05, spread = 0.35, cap = 0.18 },
	-- Jumpstyle pairs: two dancers on neighbouring spots turn to face each other where they stand and dance PairMove and
	-- PairPartner from the same start for PairBeats, then turn back. PairGap and PairRange are set below
	PairMove = "Jumpstyle",
	PairPartner = "JumpstyleMirror", -- never drawn alone, only the partner half of a pair
	PairRate = { event = 2, normal = 0.25 }, -- pairs a minute across the floor: about two a minute in the event, one
	-- every four minutes or so on a normal night (the user: mostly in event mode)
	PairBeats = 16, -- the track's beats a pair lasts: four bars of 4/4
	PairTurn = 0.5, -- seconds a pair's turn to face each other takes at FaceResponsiveness: the pair's move
	-- starts on its first loop after it
	-- the glowsticks, gear held over any dance (brief 18 item 27): a Neon stick in each hand (ClubDance.sticks), for
	-- the crowd's dancers drawn at a stint's start and for a player who toggles them on (Kit.Emotes.RemoteSticks)
	StickName = "Glowstick", -- each stick part's name in the character
	StickLength = 1.2, -- studs: a glowstick's length against a 1.2x hand
	StickWidth = 0.15, -- studs across: a thin tube
	StickFinish = Kit.Palette.UvViolet, -- ECLIPSE's one accent (Neon), so the sticks read as the club's own light
	StickLightColor = Kit.LightColorUv, -- the accent's light colour, as the door leak and the pars
	StickLightRange = 4, -- studs: a small glow round the hands, not a floor light
	StickLightBrightness = 0.5, -- dim: one per dancer (in the right-hand stick), never shadowed
	-- inside ECLIPSE (clubBox, vestibule included) every stick takes ClubRig's wash colour (StickColor, below, and
	-- StickLightColor are the colours it fades back to outside)
	StickFade = 0.6, -- seconds a stick takes to fade between its own colour and the wash across the boundary
	StickScan = 1, -- seconds between the client's looks for sticks (StickColor, each client)
	StickWashAttribute = "WashColor", -- the client-local attribute ClubRig writes on ReplicatedStorage.ClubLife: its wash
	-- the chance a crowd dancer who is no clubber picks the sticks up as a dancing stint starts, keeping them for the
	-- stint: a few lit hands across a normal night's floor (about one dancer in seven), about one in three in the
	-- event, its peak night (ClubDance.stickChance). A stint already running when the event starts keeps its draw;
	-- the event's own dancers start theirs in it. Each holder adds one small light, so the shares stay well under all
	StickShare = { normal = 0.15, event = 0.35 },
	StickClubber = 2, -- an experienced clubber (npc.clubber) is this many times as likely to carry them, as it
	-- weighs the hard set ClubberHard times: the regulars who bring their own
	-- the fold of every dance's tempo on a normal night (DanceTempo.speed): an octave centred on the authored rate, so a
	-- move plays at most a factor of root 2 off it, at half or double time where the track's tempo is further
	TempoFold = { 1 / math.sqrt(2), math.sqrt(2) },
	BarBeats = 4, -- a bar of 4/4: a dance cycle this long or longer is whole bars, so it starts on a bar's
	-- downbeat (DanceTempo.position, counted from the cue map's first cue)
	FavouriteCount = 2, -- favourites per dancer in each move set, picked from its loaded moves (ClubDance), so
	-- dancers differ
	FavouriteShare = 0.75, -- the chance the next move of a set is one of the dancer's favourites
	MoveChange = { 8, 20 }, -- seconds between move changes
	DanceSpeed = { 0.9, 1.1 }, -- the house's club guests' tempo (Life), varying a little (free tempo); ClubLife's
	-- crowd dances at the track's (DanceTempo)
	DjLoops = { "DjDecks", "DjHeadphone", "DjHandsUp" },
	DjReacts = { "DjPoint", "DjWave" },
	DjLoopTime = { 10, 25 }, -- seconds per DJ loop
	DjReactGap = { 4, 10 }, -- seconds between Hina's chances to react
	DjReactChance = 0.3, -- the chance she reacts at each one
	-- the club event (phase 5q, brief 18 §5 item 3): ServerStorage.<folder> carries the boolean attribute `event`, set
	-- by the staff's event mode, and the number attribute `count`, the Life script's event-only dancers alive (it
	-- brings them in by lift as house parties do); agreed with b3. Dancers is the fixed cast, the Low crowd level's;
	-- EventDancers (set below) doubles it at Full, and while Kit.ShowVenues.eclipse.Crowd.Runner is on the level's
	-- event dancers are ClubLife's crowd runner's, not the Life script's
	Event = { folder = "DalbitClub", event = "Event", count = "EventDancers" },
	EventGap = { 3, 6 }, -- seconds between their parties' arrivals: a surge, under the house's ArrivalGap
	EventItinerary = "Eclipse", -- their parties' itinerary (a Kit.Npc.Itineraries form): the club alone
	-- the VIP floor (phase 5q, the user): a small dancing platform, the VIP ledge's lit dance inlay (VipFloor, set below)
	VipDancers = 5, -- dancing there all the time (the user's 4 to 6), never sitting
	VipMax = 6, -- the most on the inlay outside events (the user's 4 to 6): VIP dancers plus lounging
	-- early DJs; the club event's dancers are over it
	VipEventDancers = 3, -- more there while the club event is on: event-only dancers, by lift as the rest
	CrowdFolder = "DalbitCrowd", -- the Workspace folder of ClubLife's bodies
	-- the attribute on each VIP dancer's model (in CrowdFolder): its index in EventLooks.LOOKS, which Life's event
	-- dancers count as worn (HouseRules.addWorn) so none wears a look already on the VIP floor
	VipLookAttribute = "EventLookIndex",
	-- published to every client
	Client = {
		-- camera shake (ClubShake): subtle, tuned live in Play; brief 78, the user: "Make the default club/stadium camera
		-- shake increase by 1.3x"
		ShakeClub = 0.25, -- strength at the club's tables and bar: barely felt
		ShakePit = 1, -- strength in the dance pit: full
		ShakeRim = 0.15, -- the falloff from pit to club strength past the pit's oval, a fraction of its radii
		ShakeAngle = 0.6539, -- camera roll and pitch at full strength, degrees
		ShakeMove = 0.07475, -- camera offset at full strength, studs
		ShakeFreq = 9, -- Hz of the jitter's direction: a buzz, not a sway
		ShakeSwellMin = 0.4, -- the beat pulse's scale in quiet passages (1 at full swell), so they still pulse
		ShakeDrop = 2, -- a drop's jolt against one beat's pulse, a multiple of ShakeAngle and ShakeMove
		ShakeDropDecay = 0.6, -- seconds a drop's jolt takes to fade
		-- the bass beat (ClubRig's Beat attribute, from the club set's spectrum)
		BeatHz = 150, -- the top of the kick and bass band summed for onsets
		BeatFast = 0.03, -- seconds, the fast average: follows a kick's attack
		BeatSlow = 0.4, -- seconds, the slow average: about one beat of baseline
		BeatRatio = 1.4, -- an onset when the fast average is this many times the slow one
		BeatGap = 0.25, -- seconds between onsets at least: faster than any club tempo, so no real kick is dropped
		BeatDecay = 0.12, -- seconds the Beat pulse takes to fade: a crisp pulse
		SpectrumTopHz = 24000, -- the top of AudioAnalyzer:GetSpectrum()'s evenly spaced bins (half its 48 kHz sample rate)
		-- the dance HUD (DanceHud), in ECLIPSE's own look (docs/detail-notes/6e-hud-design.md)
		SliderMin = 0.5, -- the speed slider's range (the user's 0.5x to 2x): smooth outside ECLIPSE; in ECLIPSE it
		SliderMax = 2, -- steps through Kit.ClubLife.SliderSteps for a move with a beat
		SliderDefault = 1,
		ShakeSliderMin = 0, -- the shake slider's floor (the user's 0x to 2x): 0 turns the shake off
		ShakeSliderMax = 2, -- its top: twice the tuned shake, for players who want more
		ShakeSliderStep = 0.1, -- fine enough to tune by feel, coarse enough to land on round values
		ShakeSliderDefault = 1, -- the shake as tuned above; also ClubShake's value while ClubShakeScale is unset
		CheckInterval = 0.25, -- seconds between the in-ECLIPSE checks: a dance's tempo follows within a quarter second
		DisplayOrder = Kit.House.HudDisplayOrder, -- the house HUDs' order (Kit.House)
		MoveColumns = 2, -- a tab's grid's columns, equal widths across the panel's content
		PanelWidth = 100 * Kit.Display.Unit, -- the panel's fixed outer width, its edge line included
		-- the fewest dance rows the scrolling list shows under the tabs: where the head's controls and sliders would
		-- leave it less, they move under the grids in the list's scroll instead (DanceHudLayout.fit)
		MinListRows = 3,
		-- added to PanelPadding on the panel's right: the dance grid's scrollbar stands in it, SectionGap right of the grid
		ScrollGutter = 2 * Kit.Display.Unit,
		-- the panel's edge line, and the shared chips' outward ring each dance's grid cell leaves room for
		BorderThickness = Kit.Display.RingWidth,
		PanelTransparency = 0, -- the panel's matte black ink: solid
		PanelEdgeTransparency = 0.78, -- the ink panel's white edge line: faint
		-- the dance grid's scrollbar thumb (Kit.Display.ScrollBarWidth wide): quieter than a resting ring
		ScrollBarTransparency = 0.55,
		-- the speed slider's readout and rail labels to the hundredth at most, trailing zeros dropped ("1X", "1.5X"); the
		-- shake slider reads as a whole percent of the tuned shake ("40%"), with no rail labels (the HUD spec's 05)
		ReadoutDecimals = 2,
		FadeTime = 0.15, -- seconds; ECLIPSE's UI motion stays under 0.2 s
		PanelColor = Kit.Palette.Black[2], -- ECLIPSE's matte black
		LedColor = Kit.Palette.LedWhite[2], -- the club's LED lines (hairlines); its text takes Kit.Display's roles
		AccentColor = Kit.Palette.UvViolet[2], -- the one accent: the active state only
	},
}
-- the dance HUD's spacing, text sizes and scale: the house spacing system's (Kit.Display)
Kit.displaySpacing(Kit.ClubLife.Client)
-- pit spots keep this far in from the pit floor's edge: the path agent's radius plus a voxel, so an edge spot stays on
-- the walkable area the navmesh rounds to its voxels (ClubSpots.grid)
Kit.ClubLife.SpotInset = Kit.ClubLife.AgentRadius + Kit.ClubLife.VoxelSize
-- the event-only dancers while Event is true: as many again as the club's own, a full floor
Kit.ClubLife.EventDancers = Kit.ClubLife.Dancers
-- the share of the event dancers in the club at the Night crowd level (the user's answer 50: half)
Kit.ClubLife.NightShare = 0.5
-- the row of points along the lower service lift's door line where the club's dancers appear and wait to leave
-- (ClubLifeFrontRow, ClubLifeExit): Points of them centred on the lift front, Step apart (a pit spot's spacing), each
-- taken only while no body stands within the path agent's radius of it
Kit.ClubLife.LiftFront = { Points = 3, Step = Kit.ClubLife.SpotSpacing }
-- the moves: Dances is every set's in MoveOrder; Mix.Hype is the hard row without its club share
do
	local CL = Kit.ClubLife
	CL.Dances = {}
	for _, set in CL.MoveOrder do
		local list = CL.Moves[set]
		assert(list, "Kit.ClubLife.MoveOrder: no Moves." .. set)
		for _, name in list do
			assert(CL.Anim[name], "Kit.ClubLife.Moves." .. set .. ": no Anim key " .. name)
			assert(not table.find(CL.Dances, name), "Kit.ClubLife.Moves: " .. name .. " is in two sets")
			table.insert(CL.Dances, name)
		end
	end
	for set in CL.Moves do
		assert(table.find(CL.MoveOrder, set), "Kit.ClubLife.Moves." .. set .. ": not in MoveOrder")
	end
	CL.Mix.Hype = { Hard = CL.Mix.Hard.Hard / (1 - CL.Mix.Hard.Club), Arms = CL.Mix.Hard.Arms / (1 - CL.Mix.Hard.Club) }
	local ROUNDING = 1e-9 -- a sum of shares off 1 by float rounding only
	for kind, row in CL.Mix do
		local sum = 0
		for set, share in row do
			assert(CL.Moves[set], "Kit.ClubLife.Mix." .. kind .. ": no Moves." .. set)
			sum += share
		end
		assert(math.abs(sum - 1) < ROUNDING, "Kit.ClubLife.Mix." .. kind .. ": the shares sum to " .. sum)
		assert(row.Hard + CL.DropLift <= 1, "Kit.ClubLife.Mix." .. kind .. ": DropLift takes the hard share over 1")
	end
	for kind, name in CL.Moment do
		assert(CL.Mix[kind], "Kit.ClubLife.Moment." .. kind .. ": not a kind of track")
		assert(table.find(CL.Dances, name), "Kit.ClubLife.Moment." .. kind .. ": " .. name .. " is not a move")
	end
	for _, name in CL.ClubOnly do
		assert(table.find(CL.Dances, name), "Kit.ClubLife.ClubOnly: " .. name .. " is not a move")
	end
	assert(table.find(CL.Dances, CL.PairMove), "Kit.ClubLife.PairMove: not a move")
	assert(
		CL.Anim[CL.PairPartner] and not table.find(CL.Dances, CL.PairPartner),
		"Kit.ClubLife.PairPartner: needs an Anim key and is never drawn alone"
	)
	assert(
		CL.StickShare.normal >= 0 and CL.StickShare.event > CL.StickShare.normal,
		"Kit.ClubLife.StickShare: the event's share is not over a normal night's"
	)
	assert(
		CL.StickClubber >= 1 and CL.StickShare.event * CL.StickClubber <= 1,
		"Kit.ClubLife.StickClubber: a clubber's chance in the event is over 1"
	)
	assert(
		CL.TempoFold[2] >= 2 * CL.TempoFold[1],
		"Kit.ClubLife.TempoFold: narrower than an octave, so a tempo may not fold into it"
	)
	assert(CL.PhraseBeats % CL.BarBeats == 0, "Kit.ClubLife.PhraseBeats: not whole bars")
end
-- the chance a peak has a crowd moment outside the event: one moment every MomentEvery tracks, over MomentPeaks peaks
-- a track, each range taken at its middle: the moments a track over its peaks
Kit.ClubLife.MomentChance = 1
	/ (
		(Kit.ClubLife.MomentEvery[1] + Kit.ClubLife.MomentEvery[2])
		/ 2
		* (Kit.ClubLife.MomentPeaks[1] + Kit.ClubLife.MomentPeaks[2])
		/ 2
	)
-- a pair stands on neighbouring spots (one SpotSpacing apart): face to face a body width apart with room for the
-- kicks; either may stand up to SpotReach off its spot
Kit.ClubLife.PairGap = Kit.ClubLife.SpotSpacing
Kit.ClubLife.PairRange =
	{ Kit.ClubLife.PairGap - Kit.ClubLife.SpotReach, Kit.ClubLife.PairGap + Kit.ClubLife.SpotReach }
-- the tempo fold and the bar for the clients' DanceTempo (attributes hold no tables)
Kit.ClubLife.Client.TempoFoldMin = Kit.ClubLife.TempoFold[1]
Kit.ClubLife.Client.TempoFoldMax = Kit.ClubLife.TempoFold[2]
Kit.ClubLife.Client.BarBeats = Kit.ClubLife.BarBeats
-- The experienced clubbers (brief 18 item 25; ClubberLookData's looks): dark underground looks, mostly in ECLIPSE,
-- a few in UMBRA and on the street at night. ClubLife and Life set npc.clubber on each; b1's ClubDance weights their
-- moves by it. Clubbers.luau (ServerScriptService.DalbitNpcs) holds their rules.
-- ClubberShare (in Kit.ClubLife above) is their share of ECLIPSE's crowd: of ClubLife's Dancers slots, and of the
-- house's parties bound for the club (Population), each by Clubbers.isClubber's even spread
-- a clubber takes a free pit spot among this share of the pit's spots nearest the DJ booth (ClubSpots.nearBooth)
-- whenever one is free there, for its first spot and each drift: about the front rows of the pit
Kit.ClubLife.ClubberBooth = 0.4
-- the clubber looks ClubLife's clubber dancers wear (Clubbers.partition: this many, each gender keeping its share), one
-- for each of their slots (Clubbers.count of Dancers at ClubberShare, its rule here); Life's clubber guests and UMBRA's
-- few wear only the rest, so no look is worn by a dancer and a guest in the club at once
Kit.ClubLife.ClubberDancerLooks = math.round(Kit.ClubLife.Dancers * Kit.ClubLife.ClubberShare)
-- UMBRA's few: each guest of a house party whose itinerary starts at `venue` wears a clubber look at `chance`
-- (clubbers skip dinner: a party that dines at HWA first never wears one). `design` is the chance designed for every
-- guest of a party whose itinerary takes in `venue` anywhere; `chance` is derived from it and Kit.Npc.Itineraries'
-- weights where Kit.Npc is set (below), so UMBRA's clubber guests number as designed
Kit.ClubLife.ClubberUmbra = { venue = "Umbra", design = 0.1 }
-- the street's few: this share of the walkers (by walker index, Clubbers.isClubber) wear clubber looks and take
-- bodies only at night (the sky's night, NightCount over Kit.Atmosphere.Night)
Kit.ClubLife.ClubberStreetShare = 1 / 8
-- the VIP floor's extent: b3's lit dance inlay (Plan.CLUB_VIP_DANCE), its spots the inlay's tile centres
-- (Plan.CLUB_VIP_DANCE_SPOTS, ClubSpots.vipSpots)
Kit.ClubLife.VipFloor = Plan.CLUB_VIP_DANCE
-- the inlay's spots the always-on VipDancers take first (indices into Plan.CLUB_VIP_DANCE_SPOTS, b3's pick): the south
-- row's three western tiles and the north row's three eastern ones; the other two (the south row's eastmost and the north
-- row's westmost) leave room to drift, and the event's VipEventDancers take whatever tiles are free
Kit.ClubLife.VipPreferred = { 1, 2, 3, 6, 7, 8 }
-- the HUD's random DANCE mode changes move as often as the club's dancers do (MoveChange, seconds)
Kit.ClubLife.Client.RandomMin = Kit.ClubLife.MoveChange[1]
Kit.ClubLife.Client.RandomMax = Kit.ClubLife.MoveChange[2]
-- a drift goes to the next pit spot or the one past it
Kit.ClubLife.DriftReach = { Kit.ClubLife.SpotSpacing, 2 * Kit.ClubLife.SpotSpacing }
-- studs off its spot past which a dancer walks back on the navmesh rather than shuffling: further than any drift
-- starts from (its longest reach, from up to SpotReach off the old spot), so only a dancer pushed off the floor's reach
Kit.ClubLife.WalkBackReach = Kit.ClubLife.DriftReach[2] + Kit.ClubLife.SpotReach
-- the speed (studs a second, on a rig of StrideHipHeight; times a rig's height scale) above which the run plays
-- rather than the walk: midway between their strides, so neither plays at over half again or under three quarters of
-- its authored rate. Every NPC's walking pace is under it.
Kit.ClubLife.RunSpeed = (Kit.ClubLife.WalkStride + Kit.ClubLife.RunStride) / 2
-- an NPC body's drive writes (NpcDrive): a walk or run's rate, a WalkSpeed and a MoveTo target are written only when
-- they change by more than these, so a walker does not send a near-equal write to every client every Tick. Rate: a
-- track's playback rate; Speed: studs a second of WalkSpeed; Move: studs a MoveTo target moves. Refresh: seconds after
-- which an unchanged MoveTo is issued again, well inside the Humanoid's own MoveTo timeout, so a long straight leg
-- never stops short
Kit.ClubLife.Drive = table.freeze({ Rate = 0.05, Speed = 0.1, Move = 0.25, Refresh = 2 })
-- the dance disc's place on the right edge (Kit.Display.EdgeButtons, placed by EdgeSlot): EdgeName is its name there.
-- The disc shows everywhere (brief 18 item 34). The HUD's look beyond ECLIPSE's own colours is the house UI kit's
-- (Kit.Display: its LabelFont for every word, RingWidth for the disc's rim).
Kit.ClubLife.Client.EdgeName = "Dance"
-- the LocalPlayer attribute DanceHud keeps true while the character is in ECLIPSE (the club box less its vestibule),
-- false elsewhere: there a dance follows the music's tempo (DancePlay's inClub), the disc's rim breathes with the club
-- and the panel shows its camera-shake slider
Kit.ClubLife.Client.InClubAttribute = "InEclipse"
-- The right-edge discs that come and go ("<disc>=<attribute>", comma-separated): each counts in the column only while
-- that LocalPlayer attribute is true; every other disc in EdgeButtons is always present. STAFF for staff (the server
-- sets Kit.Atmosphere.Staff.attribute). Published with Kit.Display; EdgeSlot reads it.
Kit.Display.EdgePresence = table.concat({
	Kit.Atmosphere.Panel.EdgeName .. "=" .. Kit.Atmosphere.Staff.attribute,
}, ",")
-- (The MOON disc's name, Kit.MoonPanel.EdgeSelf, is checked in the MOON panel's block.)
do
	local order = string.split(Kit.Display.EdgeButtons, ",")
	for _, name in { Kit.Atmosphere.Panel.EdgeName, Kit.ClubLife.Client.EdgeName } do
		assert(table.find(order, name), "Kit.Display.EdgeButtons: no edge disc " .. name)
	end
end
-- the sky panel's spacing and scale (published on SkySync's Panel): the house spacing system's (Kit.Display); its
-- fade and draw order the dance HUD's, as its disc stands in the same edge column and its panel opens the same way
Kit.displaySpacing(Kit.Atmosphere.Panel)
Kit.Atmosphere.Panel.FadeTime = Kit.ClubLife.Client.FadeTime
Kit.Atmosphere.Panel.DisplayOrder = Kit.House.HudDisplayOrder
-- ECLIPSE's cue maps (docs/detail-notes/eclipse-cues/README.md): per track ECLIPSE plays (its Kit.Sound.Playlists list
-- and its Kit.Sound.Party list), by its Kit.Sound.Assets key, the times ClubRig fires its looks at, read by ReplicatedStorage.DalbitClub.ClubCues:
-- "t kind, t kind", t in seconds of the track's TimePosition (two decimals), kind drop, break, build or burst; a drop
-- may carry the flag peak ("t drop peak"): the track's biggest drops, 1 to CuePeaks of them in every map (the drops
-- with the highest post-drop level in the track's loudness log, a second only within a small margin of the first;
-- cues.md's "Kinds and confidence"). Each is published as the client attribute <CueMapAttribute><key>, so retiming needs no
-- rebuild; an empty map leaves the track to the rig's loudness detector. Each string is its track's measured "High
-- confidence only (no builds)" list, verbatim from docs/detail-notes/eclipse-cues/cues.md
-- (studio/club/tests/cues.luau checks them against it); its low-confidence rows and builds wait for the user's check
-- in Play.
Kit.ClubLife.Cues = {
	MusicEclipse = "11.65 break, 16.05 drop, 27.65 break, 32.05 drop, 60.00 break, 64.05 drop, 91.65 break, 96.05 drop peak, 119.65 break, 160.05 drop, 187.65 break, 192.05 drop, 219.65 break, 224.05 break",
	EclipseDarkTechno = "42.90 break, 47.25 drop, 74.35 break, 78.70 drop, 106.10 break, 110.20 drop, 133.35 break, 141.65 drop, 164.85 break, 236.10 drop, 263.20 break, 267.55 drop, 290.75 break, 299.05 drop, 322.25 break, 330.50 drop peak, 362.60 break",
	EclipseDarkHouse = "31.60 drop, 54.85 break, 63.10 drop peak, 90.20 break, 94.55 drop, 117.75 break, 126.05 drop, 149.20 break, 186.30 break, 189.00 drop, 212.20 break, 220.45 drop, 243.65 break, 251.95 drop, 275.15 break, 283.40 drop, 299.30 break",
	EclipseTechnoPulse = "11.10 break, 15.25 drop, 28.25 break, 30.50 drop, 41.55 break, 45.70 drop peak, 56.75 break, 60.95 drop, 76.10 burst, 83.80 burst, 91.35 drop, 117.60 break, 121.75 drop, 137.70 break, 144.50 burst, 152.05 drop peak, 163.10 break, 167.25 drop, 178.30 break, 182.40 drop, 193.40 break, 197.50 drop, 208.55 break, 212.65 drop, 223.60 break, 227.70 burst, 229.55 break, 235.25 drop, 246.25 break, 250.35 drop, 296.75 break",
	EclipseMinimalTechno = "27.45 break, 30.25 drop peak, 58.10 break, 60.45 drop, 86.85 break, 90.60 drop peak, 105.65 drop, 137.65 break, 143.25 burst, 147.00 burst, 150.75 drop, 206.95 break, 210.75 drop, 217.90 break",
	EclipseIndustrialHeartbeat = "14.55 drop, 72.00 break, 102.95 drop, 117.50 break, 124.60 drop, 151.60 break, 155.30 drop peak, 241.90 drop peak, 299.65 break",
	EclipseGravityPulse = "18.70 break, 26.35 drop, 37.15 break, 52.75 drop, 76.05 break, 79.40 drop peak",
	EclipseDarkMatter = "25.85 drop, 38.40 break, 51.45 drop, 73.65 break, 77.05 drop, 96.05 break, 115.45 drop, 137.65 break, 141.10 drop, 153.65 break, 228.75 break, 230.65 drop peak, 248.25 break",
	EclipseAcidWasteland = "13.80 drop, 27.75 burst, 41.70 burst, 55.70 burst, 69.65 burst, 83.60 burst, 97.55 burst, 104.65 break, 114.70 drop, 129.80 break, 131.80 drop peak, 145.60 burst, 159.45 burst, 173.25 burst, 187.10 burst, 191.20 break",
	EclipseHardstyle = "8.30 break, 9.90 drop, 22.50 break, 29.00 drop, 41.45 break, 54.45 drop, 78.35 break, 92.60 drop peak, 118.10 break",
}
-- the most drops a cue map flags as peaks: the main drop, and a second only when it is all but as big (every map
-- has 1 to CuePeaks, each on a drop: studio/club/tests/cues.luau, which reads the maps with ClubCues)
Kit.ClubLife.CuePeaks = 2
for key in Kit.ClubLife.Cues do
	assert(
		table.find(Kit.Sound.Playlists.Eclipse, key) or table.find(Kit.Sound.Party.Eclipse, key),
		"Kit.ClubLife.Cues." .. key .. ": not on ECLIPSE's playlist or party list"
	)
end
-- a track's cue map: the string attribute <CueMapAttribute><key> on ReplicatedStorage.ClubLife, one per ECLIPSE track
Kit.ClubLife.CueMapAttribute = "CueMap_"
for _, list in { Kit.Sound.Playlists.Eclipse, Kit.Sound.Party.Eclipse } do
	for _, key in list do
		Kit.ClubLife.Client[Kit.ClubLife.CueMapAttribute .. key] = Kit.ClubLife.Cues[key] or ""
	end
end
-- how far the lasers' fan (and the heads' burst opening) has opened when a cue's moment comes: a quarter, where it
-- reads as on (docs/detail-notes/eclipse-cues/lag-report.txt)
Kit.ClubLife.CueOpen = 0.25
-- seconds ahead of its time a cue's burst starts to rise: the fan rises linearly over the floor's gap (1 / FLASH_CALM_RATE)
-- shown through a cosine ease, so it reaches CueOpen this long after the burst starts. A drop's instant parts (its
-- flashes, the wash cut) wait for the time itself
Kit.ClubLife.Client.CueLead = math.acos(1 - 2 * Kit.ClubLife.CueOpen) / math.pi / Kit.Detail.FLASH_CALM_RATE
-- seconds the player's TimePosition may stray from a frame's advance before the cue reader takes it for a jump (a seek
-- or a loop) and skips the cues it passed: half the smallest seek MusicSync makes (Kit.Sound.Sync.tolerance), far over
-- a frame's drift
Kit.ClubLife.Client.SeekJump = Kit.Sound.Sync.tolerance / 2
-- seconds either side of a burst cue's time in which the rig's detector starts no peak of its own: a peak's burst and
-- the cooldown after it (CLUB_BURST_HOLD + CLUB_BURST_COOL), the detector's own least spacing between two peaks, so a
-- cued burst never doubles with a detected one and elsewhere the detector's peaks run
Kit.ClubLife.Client.CuePeakWindow = Kit.Detail.CLUB_BURST_HOLD + Kit.Detail.CLUB_BURST_COOL
-- the club's server-side cue signal (agreed with b1): a BindableEvent of this name in ServerStorage.<Event.folder>,
-- fired by ClubLife alone, once per cue entry of the playing ECLIPSE track's map (Cues above) as its time passes, with
-- { track = its Kit.Sound.Assets key, kind = "drop" | "break" | "build" | "burst", time = its seconds, peak = a drop's
-- peak flag ("t drop peak"), false otherwise }; timed on the server from the ECLIPSE player's Track, TrackStart and
-- PausedAt (ClubLife's CueClock). A track with an empty map fires nothing. The B2B hype DJs' drop move listens to it
Kit.ClubLife.DropSignal = "Drop"
-- a track's tempo: the BPM attribute <TempoAttribute><key> beside CueMap_<key> on ReplicatedStorage.ClubLife, one per
-- ECLIPSE track (Tempo, below); the B2B phrases the track at it, ahead of its cue map's drop spacing
Kit.ClubLife.TempoAttribute = "Tempo_"
-- the Kit.Sound playlist zone that plays the club's set: its player (named by the list's first key) is the one whose
-- Track, TrackStart and PausedAt the drop signal and the B2B schedule follow
Kit.ClubLife.SoundZone = "Eclipse"
assert(Kit.Sound.Playlists[Kit.ClubLife.SoundZone], "Kit.ClubLife.SoundZone: not a Kit.Sound.Playlists zone")
-- the hype (brief 18 item 33, the user: "club tracks stay at the track's tempo. On hard tracks and in events: each
-- move's cycle is defined in beats ..."). While DanceTempo.hyped (the event on, or the playing track in the club's hard
-- set, Kit.Sound.Party's list for SoundZone) every club animation, the crowd's, the DJs' and the players' in ECLIPSE,
-- runs one loop in HardCycle[name] of the track's beats (DanceTempo.rate): its own beats (DanceBeats; whole-beat, one
-- authored beat a track beat) or half of them (double time) for the footwork and pumps that read well fast. The slow,
-- arm, showy and airborne moves and the DJs' own animations keep their own beats, so they never go frantic, and a
-- player's slider offers them no double time (SliderSteps, DoubleStep). A cycle is
-- whole beats (no half-beat cycle) and, from BarBeats up, whole bars; studio/club/tests/dance.luau checks every entry
-- against DanceBeats (beats or beats / 2), which Kit cannot read
Kit.ClubLife.HardCycle = {
	Hakken = 1,
	RunningMan = 1,
	Shuffle = 1,
	Stomp = 1,
	FistPump = 1, -- double time: 2-beat moves in one beat
	Bounce = 2,
	Jump = 2,
	DjDecks = 2,
	TwoStep = 4,
	ArmSway = 4,
	Spin = 4,
	HandsUpWave = 4,
	Jumpstyle = 4,
	JumpstyleMirror = 4,
	TStep = 4,
	Jacking = 4,
	CuttingShapes = 4,
	BerlinSway = 4,
	Liquid = 4,
	DjHeadphone = 4,
	DjHandsUp = 4,
	DjWave = 4,
	DjPoint = 3,
	-- the shop's dances (6c): the two kicks double time, the rest a bar
	ShuffleKick = 1,
	HardstyleKick = 1,
	Tutting = 4,
	Waacking = 4,
	HeelTurn = 4,
	SteelStomp = 4,
	-- the DJs' gear loops (brief 18 item 52), on their own beats
	DjgPhonesUp = 4,
	DjgFilter = 4,
	DjgRide = 4,
	DjgPrepJogA = 4,
	DjgPrepJogB = 4,
	DjgPrepLaptop = 4,
	DjgPrepPhonesS = 4,
	DjgPrepPhonesN = 4,
	DjgPoint = 4,
	DjgWave = 4,
	DjgGroove = 4,
	DjgSway = 4,
}
-- the fastest any animation plays (DanceTempo.rate): a cycle that would run faster at the track's tempo takes the next
-- longer one (twice the beats). Double time of the fold's top: a move goes double only at a tempo a normal night would
-- play it unfolded, so every track up to sqrt 2 times the authored 120 BPM (about 170) keeps its double time; the
-- club's hard tracks top out at 151 BPM, 2.52x
Kit.ClubLife.MaxRate = 2 * Kit.ClubLife.TempoFold[2]
-- a player's speed slider in ECLIPSE (DanceTempo.scales, the user's pick): it steps through these on-beat multiples of
-- the move's own beats at the track's tempo (DanceTempo.speed), on club tracks and hyped alike, each kept within
-- MaxRate and where its loop's start lands back on the track's beat grid within the slowest step's loop (half time:
-- two of the move's cycles), after whole beats and, from BarBeats up, whole bars. 0.5 is half time and 1 the move's
-- own beats; at 1.5 three loops take two cycles, so the loop's start realigns with the beat every 2 cycles: within a
-- bar for cycles up to BarBeats / 2 beats, in two bars for a 4-beat move; 2 is DoubleStep's. Ascending, within the slider's SliderMin..SliderMax (each step is a notch at its value)
Kit.ClubLife.SliderSteps = { 0.5, 1, 1.5, 2 }
-- the speed rail's labels (DanceHud): one at each SliderStep, SliderMin to SliderMax, evenly spaced
Kit.ClubLife.Client.SpeedTickStep = Kit.ClubLife.SliderSteps[2] - Kit.ClubLife.SliderSteps[1]
-- the step only a double-time move (HardCycle under its own beats) is offered: its HardCycle (half its beats, so twice
-- its own beats' rate; studio/club/tests/dance.luau checks), and so its default notch while hyped, where the crowd
-- dances it. A move on its own beats never goes frantic for a player either
Kit.ClubLife.DoubleStep = 2
-- the phase lock (DanceTempo.correct): every LockTick a hyped dancer's speed is its rate times 1 + LockGain * the
-- loop's error over its length (wrapped to half a loop), the nudge held within LockClamp, so drift is pulled back
-- without a TimePosition jump. LockGain 1 halves an error in about 0.7 loop lengths of authored time; LockClamp keeps
-- the nudge a tenth of the speed, too small to see in a dance. ClubDance corrects at its crowd's own rate (Tick)
Kit.ClubLife.LockGain = 1
Kit.ClubLife.LockClamp = 0.1
Kit.ClubLife.LockTick = Kit.ClubLife.Tick
-- the error a locked dancer settles under, in seconds of the track (studio/club/tests/dance.luau): under the ~45 ms at
-- which a viewer notices sound leading sight. An error inside half of it is left alone (no nudge)
Kit.ClubLife.LockTolerance = 0.03
-- the bounce (DanceBounce, each client): while hyped, every dancing ECLIPSE body that is not airborne dips its root
-- BounceDepth studs on every beat of the track's grid, a quick ease in over the last BounceAttack of the beat before
-- and an exponential ease out over the beat after, BounceDecay e-folds a beat; none with reduce motion on. Who dances
-- is looked up every BounceScan seconds
Kit.ClubLife.BounceDepth = 0.08
Kit.ClubLife.BounceAttack = 0.15
Kit.ClubLife.BounceDecay = 4
Kit.ClubLife.BounceScan = 0.5
-- the sticks' own colour outside ECLIPSE, the Neon stick's (StickFinish is { material, colour }); the clients read it
Kit.ClubLife.StickColor = Kit.ClubLife.StickFinish[2]
-- no bounce for the DJs' deck loops: their hands work the decks or rest on the console's top, and the root's dip would
-- sink them into it; each gear loop dips on the beat itself (studio/anim/build_anims.py checks every gear loop is here)
Kit.ClubLife.BounceSkip = {
	"DjDecks",
	"DjHeadphone",
	"DjgPhonesUp",
	"DjgFilter",
	"DjgRide",
	"DjgPrepJogA",
	"DjgPrepJogB",
	"DjgPrepLaptop",
	"DjgPrepPhonesS",
	"DjgPrepPhonesN",
	"DjgPoint",
	"DjgWave",
	"DjgGroove",
	"DjgSway",
}
-- the DJs' gear one-shots (brief 18 item 52), each timed to its event (DjGearTimes' hit; DjgHandsUp, touching no gear,
-- has none: ClubShake starts it as the drop action ends), not to the tempo: no HardCycle and no DanceBeats entry;
-- studio/anim/build_anims.py checks this list against the one-shots it builds
Kit.ClubLife.GearOnce = {
	"DjgLoad",
	"DjgMixCueA",
	"DjgMixCueB",
	"DjgJogFindA",
	"DjgJogFindB",
	"DjgCueA",
	"DjgCueB",
	"DjgPlayA",
	"DjgPlayB",
	"DjgNudgeA",
	"DjgNudgeB",
	"DjgFaderA",
	"DjgFaderB",
	"DjgEqSwapA",
	"DjgEqSwapB",
	"DjgDropBass",
	"DjgDropSlamA",
	"DjgDropSlamB",
	"DjgDropFilter",
	"DjgHandsUp",
}
do
	local CL = Kit.ClubLife
	for _, name in CL.GearOnce do
		assert(
			CL.Anim[name] and not CL.HardCycle[name],
			"Kit.ClubLife.GearOnce." .. name .. ": no Anim key, or a HardCycle"
		)
	end
	for name in CL.Anim do
		assert(CL.HardCycle[name] or table.find(CL.GearOnce, name), "Kit.ClubLife.HardCycle: no entry for " .. name)
	end
	local joined = {}
	for name, beats in CL.HardCycle do
		assert(CL.Anim[name], "Kit.ClubLife.HardCycle." .. name .. ": not a Kit.ClubLife.Anim key")
		assert(beats >= 1 and beats % 1 == 0, "Kit.ClubLife.HardCycle." .. name .. ": not a whole number of beats")
		assert(
			beats < CL.BarBeats or beats % CL.BarBeats == 0,
			"Kit.ClubLife.HardCycle." .. name .. ": a bar or longer but not whole bars"
		)
		table.insert(joined, name .. "=" .. beats)
	end
	table.sort(joined)
	assert(CL.MaxRate > 1, "Kit.ClubLife.MaxRate: under the authored rate")
	for i, step in CL.SliderSteps do
		assert(step >= CL.Client.SliderMin and step <= CL.Client.SliderMax, "Kit.ClubLife.SliderSteps: off the slider")
		assert(i == 1 or step > CL.SliderSteps[i - 1], "Kit.ClubLife.SliderSteps: not ascending")
	end
	assert(table.find(CL.SliderSteps, 1), "Kit.ClubLife.SliderSteps: no 1 (the move's own beats, the default notch)")
	assert(table.find(CL.SliderSteps, CL.DoubleStep), "Kit.ClubLife.DoubleStep: not a SliderSteps step")
	CL.Client.SliderSteps = table.concat(CL.SliderSteps, ",")
	assert(
		CL.LockGain > 0 and CL.LockClamp > 0 and CL.LockClamp < 1,
		"Kit.ClubLife.LockGain or LockClamp: out of range"
	)
	assert(CL.BounceAttack > 0 and CL.BounceAttack < 1, "Kit.ClubLife.BounceAttack: not a share of a beat")
	for _, name in CL.BounceSkip do
		assert(CL.Anim[name], "Kit.ClubLife.BounceSkip." .. name .. ": not a Kit.ClubLife.Anim key")
	end
	assert(CL.StickFade > 0 and CL.StickScan > 0, "Kit.ClubLife.StickFade, StickScan: not positive seconds")
	CL.Client.BounceSkip = table.concat(CL.BounceSkip, ",")
	-- for the clients' DanceTempo and DanceBounce (attributes hold no tables: HardCycle as name=beats, BounceSkip
	-- comma-joined)
	CL.Client.HardCycle = table.concat(joined, ",")
	for _, key in
		{
			"MaxRate",
			"DoubleStep",
			"LockGain",
			"LockClamp",
			"LockTick",
			"LockTolerance",
			"BounceDepth",
			"BounceAttack",
			"BounceDecay",
			"BounceScan",
			"CrowdFolder",
			"StickName",
			"StickFade",
			"StickScan",
			"StickWashAttribute",
			"StickColor",
			"StickLightColor",
		}
	do
		CL.Client[key] = CL[key]
	end
end
assert(Kit.Sound.Party[Kit.ClubLife.SoundZone], "Kit.ClubLife.SoundZone: no Kit.Sound.Party list (the DJs' hard set)")
-- for the clients' DanceTempo: the hard set's keys comma-joined, and the ReplicatedStorage.SkySync attribute that is
-- true while the event is on (Kit.Atmosphere.Attributes)
Kit.ClubLife.Client.HardTracks = table.concat(Kit.Sound.Party[Kit.ClubLife.SoundZone], ",")
Kit.ClubLife.Client.EventAttribute = "Event"
assert(
	Kit.Atmosphere.Attributes[Kit.ClubLife.Client.EventAttribute],
	"Kit.ClubLife.Client.EventAttribute: not on SkySync"
)

-- ECLIPSE's B2B (brief 18 item 14, the user: "during events in eclipse, there are 3 DJs (they are doing DJ B2B)"):
-- while the club event is on, Hina and the two B2B DJs (ClubLookData.B2B_LOOKS) share the booth, standing next to
-- each other (the user: "like they are ready to take over, not spread out evenly"): one at a time is the primary at
-- the deck's centre and the other two wait shoulder to shoulder either side of it, hyping the crowd; the next in the
-- rotation preps on the free gear before its turn (Kit.ClubLife.Gear, below). The schedule is ServerScriptService.DalbitClub.B2B's (pure);
-- ClubLife runs it.
Kit.ClubLife.B2B = {
	Djs = 3, -- the booth's DJs while the event is on (the user's 3): Hina and Djs - 1 B2B looks
	PhraseBeats = Kit.ClubLife.PhraseBeats, -- a phrase, the unit club tracks are built and mixed in
	HandoverPhrases = 2, -- the primary hands over every second phrase (the user's answer), or after a track
	-- change's mix (B2B.swapAt, Gear.MixPhrases)
	TempoRange = { 100, 200 }, -- BPM: one octave (so a cue map's drop spacing folds to one tempo) holding every club
	-- tempo the club plays; every Kit.ClubLife.Tempo is in it (asserted there)
	NominalBpm = 140, -- the tempo a track with no published tempo and under two drops in its map is phrased
	-- at, from its start: no beat grid reaches the server (ClubRig's Beat is each client's
	-- own). The event's party list is hard techno, 133 to 151 BPM (Kit.ClubLife.Tempo)
	DropMove = "Jump", -- the hype DJs' move on each drop (one of Dances)
	-- a standing DJ's footprint at NpcScale, the widest it can be: R15's shoulder span at width scale 1 is 4 (the
	-- UpperTorso's 2 and an arm's 1 each side) and its depth 1 (the UpperTorso's); every DJ look's width is under 1
	BodySpan = 4 * Kit.House.NpcScale,
	BodyDepth = 1 * Kit.House.NpcScale,
	-- the booth end both B2B DJs step in at, sidestepping through the gap between the console's end and that end's
	-- speaker stack (1 south, 2 north): the south, the side they come from (the service lift is south of the club's
	-- axis; the club's door is on it)
	EntrySide = 1,
	-- early arrivals (brief 18 item 24, the user: "Occasionally, a DJ should already have entered earlier and is just
	-- lounging in the club waiting for the event to start"): before an auto event night, each B2B DJ comes in early
	-- with EarlyChance (the director's about 0.4), EarlyHours in-game hours before its dusk (EarlyWindow, below), and
	-- lounges on the VIP floor, now and then playing one of LoungeMoves (Kit.Npc.Anim's) every LoungeGap seconds
	EarlyChance = 0.4,
	EarlyHours = { 1, 3 }, -- a few in-game hours before the dusk (the director's window)
	LoungeMoves = { "Drink", "Toast" },
	LoungeGap = { 8, 20 }, -- seconds between gestures: as often as a seated guest's (Kit.Npc's activity gaps)
}
-- The booth gear the DJs work (brief 18 item 52): Build.Club's djGear builds it on the club console and
-- Club.djGearPoints names the points their hands touch; studio/anim/build_anims.py authors the gear animations on them
-- (through studio/anim/gear_points.luau) for a DJ standing WorkGap out from the console's edge, facing it
Kit.ClubLife.Gear = {
	-- studs between the torso's front and the console's edge: the stand at a work top (CounterGap's, and
	-- build_anims' COUNTER_STAND_GAP)
	WorkClear = 0.3,
	TouchTol = 0.05, -- studs: a fingertip lands within this of its control's top at a contact frame
	KnobRows = { "Filter", "Low", "High" }, -- the mixer's knob rows from the DJ outward (Club.djGearPoints' Knob<ch>_<Row>)
	-- the players: A at the gear row's start (the south one on the club's console), B at its end (north)
	Players = { A = "south", B = "north" },
	Channel = { A = 2, B = 3 }, -- the mixer channel each player feeds (1 to 4 from the row's start): the middle two
	-- studs DjgLoad's side step carries the deck DJ toward the laptop (north) and back: the smallest that reaches its
	-- trackpad (studio/anim/build_anims.py authors the step from it and checks the reach); studio/club/tests/djplan.luau
	-- checks the north waiting DJ's step-aside (DjPlan.aside) against it
	LoadShift = 2.2,
}
-- WorkGap: plan studs from the console's DJ edge (Plan.DJ_CLUB[3]) to a working DJ's root: half the body's depth
-- (the torso's front is half a depth ahead of the root) and WorkClear
Kit.ClubLife.Gear.WorkGap = Kit.ClubLife.B2B.BodyDepth / 2 + Kit.ClubLife.Gear.WorkClear
do
	local B, D = Kit.ClubLife.B2B, Kit.Detail
	local console, speakers = Plan.DJ_CLUB, Plan.DJ_CLUB_SPEAKERS
	-- the deck's centre, Hina's spot (brief 18 item 54): at the console's edge, WorkGap behind its back (Gear), so the
	-- hands reach the jog wheels, the mixer and the laptop; on the console's middle; plan (x, y), on the DJ_PLINTH
	local x, y = console[3] + Kit.ClubLife.Gear.WorkGap, (console[2] + console[4]) / 2
	local span, depth = B.BodySpan, B.BodyDepth
	B.Deck = { x, y }
	-- the waiting spots (side 1 south, 2 north), shoulder to shoulder with the primary on the same line, at player A
	-- (south) and player B and the laptop (north)
	B.Wait = { { x, y - span }, { x, y + span } }
	-- the way the booth faces: toward the pit, along x; every DJ at a spot faces exactly this way
	local pitX = (Plan.DANCE[1] + Plan.DANCE[3]) / 2
	B.Facing = { math.sign(pitX - x), 0 }
	-- the back line, half a span behind the DJs' line: a DJ facing the crowd sidesteps along it past the others (a
	-- handover's outgoing primary, an upcoming DJ trading sides)
	B.Back = x + span / 2
	-- the lane: midway between the console's back and the DJ platform's east edge, behind the booth monitors at the
	-- console's ends, where a DJ walking in or out goes along the booth (facing the way it goes, its span across x)
	-- past the DJs on their line, then steps forward to its spot facing the crowd; a DJ trading sides with the one on
	-- the back line sidesteps along it facing the crowd
	B.Lane = (console[3] + Plan.DJ_PLATFORM[3]) / 2
	-- the way in: the gap between the console's end and the entry side's speaker stack, crossed sidestepping (facing
	-- along the booth, Inward: the body's depth across the gap) from its west mouth past the console's centre to its
	-- east mouth, each mouth half a depth beyond the console's face, and on along the gap to the lane
	local e = B.EntrySide
	local stackFace = if e == 1 then speakers[1][4] else speakers[2][2]
	local consoleEnd = if e == 1 then console[2] else console[4]
	local inward = math.sign(consoleEnd - stackFace)
	B.Inward = { 0, inward }
	B.GapY = (stackFace + consoleEnd) / 2
	B.Gap = { console[1] - depth / 2, (console[1] + console[3]) / 2, console[3] + depth / 2, B.Lane }
	-- a body turning in place sweeps a circle of its half diagonal (at the lane's end, to step forward to its spot)
	local turn = math.sqrt(span ^ 2 + depth ^ 2) / 2
	-- the fit (the booth is not changed for it): every body clear of the speaker stacks closing the platform's ends,
	-- the console, its monitors and the LED wall (its glass side MULLION_D / 2 in from the glass line,
	-- CLUB_LED_WALL_T deep). A booth monitor (Build's, at each end of the console on the DJ's side, MONITOR_D / 2
	-- behind its back and MONITOR_W / 2 in from its end) is a wedge turned toward the deck: in plan within
	-- MonitorReach of its centre, half the diagonal of its tilted footprint (its depth and height leant back
	-- MONITOR_TILT, its horn's throat two GRILLE_T proud, across its width). A body standing, sidestepping or on the
	-- back line faces the crowd (its depth across x); one walking the lane faces along it (its span across x); one in
	-- the gap faces along the booth. The haze machine on the platform (Plan.CLUB_HAZE, b3's, in the north gap) is
	-- within HAZE_L / 2 plus its nozzle of its centre.
	local tilt = math.rad(D.MONITOR_TILT)
	local monitorLong = D.MONITOR_D * math.cos(tilt) + D.MONITOR_H * math.sin(tilt) + 2 * D.GRILLE_T
	B.MonitorReach = math.sqrt(monitorLong ^ 2 + D.MONITOR_W ^ 2) / 2
	B.Monitors = {
		{ console[3] + D.MONITOR_D / 2, console[2] + D.MONITOR_W / 2 },
		{ console[3] + D.MONITOR_D / 2, console[4] - D.MONITOR_W / 2 },
	}
	B.Monitor = B.Monitors[e] -- the entry end's, plan centre
	local reach, my = B.MonitorReach, B.Monitor[2]
	local ledFace = Plan.CLUB_LED_WALL[3] - D.MULLION_D / 2 - Plan.CLUB_LED_WALL_T
	local hazeReach = D.HAZE_L / 2 + D.HAZE_NOZZLE_L
	-- the gap from a point to a box (x0, y0, x1, y1), 0 inside it
	local function toBox(px, py, x0, y0, x1, y1)
		local dx, dy = math.max(x0 - px, 0, px - x1), math.max(y0 - py, 0, py - y1)
		return math.sqrt(dx * dx + dy * dy)
	end
	-- each spot's body, facing the crowd: { x0, y0, x1, y1 }
	local spots = { Deck = B.Deck, Wait1 = B.Wait[1], Wait2 = B.Wait[2] }
	B.Clearance = {
		gap = (math.abs(consoleEnd - stackFace) - depth) / 2,
		stacks = math.min((y - span - span / 2) - speakers[1][4], speakers[2][2] - (y + span + span / 2)),
		laneMonitors = (B.Lane - span / 2) - (console[3] + D.MONITOR_D / 2 + reach),
		gapMonitor = inward * ((my - inward * reach) - (B.GapY + inward * depth / 2)),
		led = ledFace - (B.Lane + span / 2),
		back = ledFace - (B.Back + depth / 2),
		-- the turn at the lane's end, at each waiting spot's y, and the deck's (a handover's outgoing DJ steps back)
		laneTurn = ledFace - (B.Lane + turn),
		-- the back line's body clear of the lane's (a trade: one on each at once)
		backLane = (B.Lane - depth / 2) - (B.Back + depth / 2),
	}
	for name, s in spots do
		local x0, y0, x1, y1 = s[1] - depth / 2, s[2] - span / 2, s[1] + depth / 2, s[2] + span / 2
		-- on the plinth and DJ_PLATFORM, behind the console box (its front WorkClear off it), between the stacks
		B.Clearance[name .. "Platform"] = math.min(
			x0 - Plan.DJ_PLATFORM[1],
			y0 - Plan.DJ_PLATFORM[2],
			Plan.DJ_PLATFORM[3] - x1,
			Plan.DJ_PLATFORM[4] - y1
		)
		B.Clearance[name .. "Console"] = x0 - console[3]
		B.Clearance[name .. "Stacks"] = math.min(y0 - speakers[1][4], speakers[2][2] - y1)
		for i, m in B.Monitors do
			B.Clearance[name .. "Monitor" .. i] = toBox(m[1], m[2], x0, y0, x1, y1) - reach
		end
		local haze = Plan.CLUB_HAZE
		if haze ~= nil then
			for i, q in haze do
				B.Clearance[name .. "Haze" .. i] = toBox(q[1], q[2], x0, y0, x1, y1) - hazeReach
			end
		end
		-- the step forward from the lane, facing the crowd, sweeps x from the spot to the lane at the spot's y
		for i, m in B.Monitors do
			B.Clearance[name .. "StepMonitor" .. i] = toBox(m[1], m[2], x0, y0, B.Lane + depth / 2, y1) - reach
		end
	end
	-- the haze machines on the club floor in front of the speaker stacks (Plan.CLUB_HAZE_FLOOR, within the body's
	-- reach of their centre: half its length and its nozzle): the walk's last navmesh point, in front of the gap's west
	-- mouth on the DJ's front's line, keeps the path agent's radius off each
	local front
	for _, target in Plan.TARGETS do
		if target.name == "club DJ (front)" then
			front = target.points[1]
		end
	end
	assert(front, "Kit.ClubLife.B2B: no Plan target club DJ (front)")
	local hazeFloor = Plan.CLUB_HAZE_FLOOR
	if hazeFloor ~= nil then
		for i, q in hazeFloor do
			B.Clearance["haze" .. i] = math.sqrt((front[1] - q[1]) ^ 2 + (B.GapY - q[2]) ^ 2)
				- hazeReach
				- Kit.House.AgentRadius
		end
	end
	for side, gap in B.Clearance do
		assert(gap >= 0, "Kit.ClubLife.B2B: a DJ's body overlaps the booth's " .. side .. " by " .. -gap)
	end
	-- EarlyWindow: EarlyHours as seconds of running sky, a cycle of Kit.Atmosphere.Segments being a day
	local cycle = 0
	for _, seg in Kit.Atmosphere.Segments do
		cycle += seg.seconds
	end
	local HOURS_A_DAY = 24 -- a cycle is one in-game day
	B.EarlyWindow = { B.EarlyHours[1] * cycle / HOURS_A_DAY, B.EarlyHours[2] * cycle / HOURS_A_DAY }
	assert(table.find(Kit.ClubLife.Dances, B.DropMove), "Kit.ClubLife.B2B.DropMove: not one of Dances")
end
-- A visiting DJ's guest set (6b2, docs/detail-notes/6b-design.md decisions 56 and 72; brief 23 answer 8): HEXA, in on a
-- celebrity visit, plays Kit.Celeb.Stars.hexa.guestSet.tracks tracks at the deck (ServerScriptService.DalbitClub's
-- GuestSet, ClubLife runs it); with the rail group (guestSet.rail, UNBROKEN) visiting too, its members watch from the
-- VIP rail. The set's length and the rail group are the star's (Kit.Celeb); the club's own values are here.
Kit.ClubLife.GuestSet = {
	Ended = "GuestSetEnded", -- the BindableEvent on ServerStorage.<Event.folder>, fired (starKey, played) as a set ends
	RailMoves = { "FanCheer", "StarWave" }, -- Kit.Npc.Anim's (Kit.Celeb.Anim): a cheer and a wave to the booth
	RailGap = Kit.ClubLife.B2B.LoungeGap, -- seconds between them: as often as an early DJ's lounge gestures
}
do
	-- the hand-over point (Front, plan x, y on the lower floor): the B2B DJs' route's last navmesh point (B2B.route's,
	-- the DJ front's x at the gap's y), where the house's walk brings the guest's own body and the club's scripted legs
	-- take it on into the booth, and where the club gives it back
	local B = Kit.ClubLife.B2B
	local front
	for _, target in Plan.TARGETS do
		if target.name == "club DJ (front)" then
			front = target.points[1]
		end
	end
	assert(front, "Kit.ClubLife.GuestSet: no Plan target club DJ (front)")
	Kit.ClubLife.GuestSet.Front = { front[1], B.GapY }
end
do
	local G, C = Kit.ClubLife.GuestSet, Kit.ClubLife
	-- the rail spots (plan x, y, on the VIP ledge): the rail group's members stand behind the VIP rail tables' stools
	-- (Plan.VIP_RAIL_TABLE, against the rail's north run), one between each pair of a table's stools, a body's room
	-- (Room, half a SpotSpacing) behind the stools' approaches (ApproachGap past their edge), so the stools stay free
	-- to sit on; they look over the stools and the rail to the booth
	G.Room = C.SpotSpacing / 2
	local y = Plan.VIP_RAIL_STOOL_Y - Plan.STOOL_HALF - C.ApproachGap - G.Room
	G.Rail = {}
	for i, t in Plan.VIP_RAIL_TABLE do
		local xs = Plan.VIP_RAIL_STOOLS[i]
		for j = 2, #xs do
			local x = (xs[j - 1] + xs[j]) / 2
			assert(x > t[1] and x < t[3], "Kit.ClubLife.GuestSet.Rail: a spot off its table's run")
			table.insert(G.Rail, { x, y })
		end
	end
	-- each spot on the ledge, clear of the dance inlay's dancers (a tile's centre plus a body's room) and of the host
	-- stand by a body's room
	local ledge, inlay, stand = Plan.VIP_LEDGE, Plan.CLUB_VIP_DANCE, Plan.VIP_HOST_STAND
	for i, p in G.Rail do
		assert(
			p[1] - G.Room >= ledge[1] and p[1] + G.Room <= ledge[3] and p[2] - G.Room >= ledge[2],
			"Kit.ClubLife.GuestSet.Rail: spot " .. i .. " off the VIP ledge"
		)
		assert(p[2] - G.Room >= inlay[4], "Kit.ClubLife.GuestSet.Rail: spot " .. i .. " on the dance inlay")
		local dx = math.max(stand[1] - p[1], 0, p[1] - stand[3])
		local dy = math.max(stand[2] - p[2], 0, p[2] - stand[4])
		assert(math.sqrt(dx * dx + dy * dy) >= G.Room, "Kit.ClubLife.GuestSet.Rail: spot " .. i .. " at the host stand")
	end
end
-- The DJs at the gear (brief 18 items 52 to 57): the deck DJ's mix, build, drop and idle sequence and the upcoming
-- B2B DJ's prep, played on each client (DjGear, its schedule DjPlan's) off the shared clock; the swap after the mix
-- (ClubLife, B2B.swapAt). Times in seconds unless named in beats or phrases.
do
	local G = Kit.ClubLife.Gear
	-- the mix after a track's start (contract item 5): this many phrases (B2B.PhraseBeats at the track's tempo) of
	-- fader and EQ work, the new track coming fully in; the B2B swap then waits for the next phrase mark
	G.MixPhrases = 1
	-- a peak drop's action (the cue map's "peak" drops): the raised hand slamming PLAY, the most dramatic of the three
	G.PeakDrop = "DjgDropSlam"
	-- the other drops draw one of these by weight (DjPlan.dropAction, seeded by the track and the drop's time, so every
	-- client draws the same): the bass kill and the filter release mostly, the slam now and then so a peak's stands out
	G.DropWeights = { DjgDropBass = 2, DjgDropFilter = 2, DjgDropSlam = 1 }
	-- seconds between one step of the mix sequence and the next: a breath between moves, not a pause
	G.StepGap = 0.15
	-- seconds the headphones stay up (DjgPhonesUp) between the mixer cue button and the jog: the DJ listens in
	G.PhonesHold = 2
	-- the deck DJ's idle between the mix, builds and drops (DjPlan.idle): a chain of these entries, each drawn by its
	-- weight (club on a club track, hyped on a hard track or in the event: DanceTempo.hyped), never the one before,
	-- for a length drawn from its beats range in whole bars (BarBeats), each change on a bar line. On the gear (the
	-- stem tuning, Tuning, together under GearShare): the knob ride (a minority, under RideShare), a filter sweep, a
	-- headphone check, and the free deck's prep (DjgJogFind: JogFind and CUE in turn on the player not on air, as a DJ
	-- cues the next track; never PLAY). Off the gear, the rest: the dances (the deck's DjgGroove and DjgSway, and
	-- HandsUpWave, whose hands stay over the console all through) and the hype moves (DjgPoint, DjgWave), all authored
	-- for the deck spot, each leaning further to hyped tracks than the gear. DjGear leaves out an entry whose Anim id
	-- is 0, so the draw is over what is uploaded
	G.Idle = {
		DjgRide = { club = 1, hyped = 1, beats = { 8, 16 } },
		DjgFilter = { club = 2, hyped = 1, beats = { 8, 16 } },
		DjgPhonesUp = { club = 1, hyped = 1, beats = { 8, 16 } },
		DjgJogFind = { club = 2, hyped = 1, beats = { 8, 16 } },
		HandsUpWave = { club = 1, hyped = 4, beats = { 16, 32 } },
		DjgGroove = { club = 4, hyped = 2, beats = { 8, 16 } },
		DjgSway = { club = 4, hyped = 2, beats = { 8, 16 } },
		DjgPoint = { club = 1, hyped = 3, beats = { 8, 16 } },
		DjgWave = { club = 1, hyped = 3, beats = { 8, 16 } },
	}
	-- the stem tuning: the Idle entries on the gear, and their most share of the idle's time over a track, club and
	-- hyped (the user: "Idle DJ still samples from the stem tuning alot"); studio/club/tests/djplan.luau checks the
	-- drawn chain against it with every entry uploaded
	G.Tuning = { "DjgRide", "DjgFilter", "DjgPhonesUp", "DjgJogFind" }
	G.GearShare = 0.4
	-- the gear set's animations off the gear (no control touched), each skipped while its Anim id is 0: DjGear leaves
	-- the idle entries out, ClubShake plays DjHandsUp for DjgHandsUp; the rest of the set is needed uploaded
	G.OffGear = { "DjgPoint", "DjgWave", "DjgHandsUp", "DjgGroove", "DjgSway" }
	-- the knob ride's most share of the idle's time over a track (the user: the DJ spent most of it tuning the stems);
	-- studio/club/tests/djplan.luau checks the drawn chain against it
	G.RideShare = 0.25
	-- what the deck DJ plays with no idle chain (paused music, no next start yet)
	G.IdleRest = "DjgRide"
	-- the crate dig (DjgLoad mid-track, DjPlan.dig) keeps this many of the track's beats off every drop (half a
	-- phrase), so the DJ is back at the mixer well before it
	G.DropClear = 16
	-- the upcoming DJ leaves its prep to hype each drop (the server's drop move): from PrepYield before the drop to
	-- HypeBeats of the track's beats after it (two bars)
	G.PrepYield = 0.3
	G.HypeBeats = 8
	-- a one-shot with no contact time is skipped once a client is more than this share of its length late
	G.LateShare = 0.5
	-- the deck DJ's gear set counts as uploaded while this animation's id (Kit.ClubLife.Anim) is non-zero: then the
	-- server plays no DjLoop for the DJ at the deck (their hands, authored for the old spot, dip into the console's top
	-- at the console's edge), and each client's gear layer covers the deck DJ's time (B2B.deckLoops)
	G.Uploaded = "DjgRide"
	-- seconds a gear animation fades in or out over the server's loops: short, so a contact's frame is reached at full
	-- weight (a reach's hit is well past it)
	G.Fade = 0.1
	-- seconds between DjGear's scans of the crowd folder for the DJ models and their roles
	G.Scan = 0.5
	local CL = Kit.ClubLife
	assert(G.MixPhrases >= 1, "Kit.ClubLife.Gear.MixPhrases: under a phrase")
	assert(G.DropWeights[G.PeakDrop], "Kit.ClubLife.Gear.PeakDrop: not one of DropWeights")
	for name, e in G.Idle do
		-- a loop, or the free deck's prep (DjgJogFind: its player variants are one-shots)
		local looped = CL.Anim[name] and CL.HardCycle[name]
		local perPlayer = true
		for p in G.Players do
			perPlayer = perPlayer and table.find(CL.GearOnce, name .. p) ~= nil
		end
		assert(
			looped or perPlayer,
			"Kit.ClubLife.Gear.Idle." .. name .. ": not a looped Anim key nor a player's one-shot"
		)
		assert(e.club >= 0 and e.hyped >= 0, "Kit.ClubLife.Gear.Idle." .. name .. ": a negative weight")
		local lo, hi = e.beats[1], e.beats[2]
		assert(
			lo > 0 and lo <= hi and lo % CL.BarBeats == 0 and hi % CL.BarBeats == 0,
			"Kit.ClubLife.Gear.Idle." .. name .. ": beats not whole bars, low to high"
		)
	end
	assert(G.Idle[G.IdleRest], "Kit.ClubLife.Gear.IdleRest: not an Idle entry")
	assert(G.RideShare > 0 and G.RideShare < 1, "Kit.ClubLife.Gear.RideShare: not a share")
	assert(G.GearShare > 0 and G.GearShare < 1, "Kit.ClubLife.Gear.GearShare: not a share")
	for _, name in G.Tuning do
		assert(G.Idle[name], "Kit.ClubLife.Gear.Tuning." .. name .. ": not an Idle entry")
	end
	for _, name in G.OffGear do
		assert(CL.Anim[name], "Kit.ClubLife.Gear.OffGear." .. name .. ": not a Kit.ClubLife.Anim key")
	end
	-- for the clients' DjGear (attributes hold no tables: DropWeights as name=weight, Idle as
	-- name=club/hyped/low/high, both comma-joined)
	local weights = {}
	for name, w in G.DropWeights do
		assert(w > 0, "Kit.ClubLife.Gear.DropWeights." .. name .. ": not positive")
		table.insert(weights, name .. "=" .. w)
	end
	table.sort(weights)
	CL.Client.GearDropWeights = table.concat(weights, ",")
	local idle = {}
	for name, e in G.Idle do
		table.insert(idle, string.format("%s=%s/%s/%s/%s", name, e.club, e.hyped, e.beats[1], e.beats[2]))
	end
	table.sort(idle)
	CL.Client.GearIdle = table.concat(idle, ",")
	for _, key in
		{
			"MixPhrases",
			"PeakDrop",
			"StepGap",
			"PhonesHold",
			"PrepYield",
			"HypeBeats",
			"LateShare",
			"Fade",
			"Scan",
			"IdleRest",
			"DropClear",
		}
	do
		CL.Client["Gear" .. key] = G[key]
	end
	CL.Client.PhraseBeats = CL.PhraseBeats
end
-- ECLIPSE's tempos: per track ECLIPSE plays (both lists, as Cues), the BPM of its main section (its top peak drop's),
-- measured from its loudness log's kick period, two decimals (docs/detail-notes/eclipse-cues/cues.md, each section's
-- Tempo line, from tools/tempo.py; studio/club/tests/cues.luau checks them against it). Each is published as the client
-- attribute <TempoAttribute><key> beside CueMap_<key>; the B2B phrases the track at it. A tempo is optional: a track
-- with none runs on its analysis's own tempo (Show/TrackData, docs/ops/adding-music.md), and every tempo given is in
-- B2B.TempoRange
Kit.ClubLife.Tempo = {
	MusicEclipse = 120.00,
	EclipseDarkTechno = 122.00,
	EclipseDarkHouse = 122.00,
	EclipseTechnoPulse = 126.17,
	EclipseMinimalTechno = 127.21,
	EclipseIndustrialHeartbeat = 133.02,
	EclipseGravityPulse = 144.18,
	EclipseDarkMatter = 150.00,
	EclipseAcidWasteland = 138.90,
	EclipseHardstyle = 151.00,
}
for key in Kit.ClubLife.Tempo do
	assert(
		table.find(Kit.Sound.Playlists.Eclipse, key) or table.find(Kit.Sound.Party.Eclipse, key),
		"Kit.ClubLife.Tempo." .. key .. ": not on ECLIPSE's playlist or party list"
	)
end
for _, list in { Kit.Sound.Playlists.Eclipse, Kit.Sound.Party.Eclipse } do
	for _, key in list do
		local bpm = Kit.ClubLife.Tempo[key]
		if bpm ~= nil then
			assert(
				bpm >= Kit.ClubLife.B2B.TempoRange[1] and bpm < Kit.ClubLife.B2B.TempoRange[2],
				"Kit.ClubLife.Tempo." .. key .. ": not in Kit.ClubLife.B2B.TempoRange"
			)
			Kit.ClubLife.Client[Kit.ClubLife.TempoAttribute .. key] = bpm
		end
	end
end
-- the DJs' roles, for the clients (ClubShake: the primary's drop hands-up): each DJ model's attribute DjRole is
-- DjPrimary, DjHype or DjLeaving (a B2B DJ on its way out once the event ends); outside the event Hina's is
-- DjPrimary and nobody else's is
Kit.ClubLife.Client.DjRole = "DjRole"
Kit.ClubLife.Client.DjPrimary = "Primary"
Kit.ClubLife.Client.DjHype = "Hype"
Kit.ClubLife.Client.DjLeaving = "Leaving"
-- each DJ model's attribute DjSlot: where it stands in the booth, "deck" or the waiting spot's side (1 south, 2 north),
-- or "walking" while it moves; DjNext is true on the upcoming B2B DJ (the next in the rotation), who preps on the free
-- gear (DjGear). On ReplicatedStorage.ClubLife: DjOnAir, the player playing the track, "A" (south) or "B" (north),
-- alternating per track change; DjMixEnd, the server time the mix after the last track change completes; and
-- DjHandoverAt, the server time of the next B2B swap (nil with none coming)
Kit.ClubLife.Client.DjSlot = "DjSlot"
Kit.ClubLife.Client.DjDeck = "deck"
Kit.ClubLife.Client.DjWalking = "walking"
Kit.ClubLife.Client.DjNext = "DjNext"
Kit.ClubLife.Client.DjOnAir = "DjOnAir"
Kit.ClubLife.Client.DjMixEnd = "DjMixEnd"
Kit.ClubLife.Client.DjHandoverAt = "DjHandoverAt"
-- the two players by DjOnAir's names, south (player A, by the south waiting spot, side 1) first, comma-joined
Kit.ClubLife.Client.DjPlayers = "A,B"
-- the attribute DjGear sets locally on the deck DJ's model: the server time its drop action ends, which ClubShake's
-- drop hands-up waits for, so the action's contact shows first
Kit.ClubLife.Client.DjGearUntil = "DjGearUntil"

-- Kit.Venues: the house's venues by floor, every directory's source (the module KitVenues); its functions below.
local makeVenues = require(script.Parent.KitVenues)
Kit.Venues = makeVenues()
-- a venue's name: Korean then English, or English alone
function Kit.Venues.name(v: { ko: string?, en: string }): string
	return if v.ko then v.ko .. " " .. v.en else v.en
end
-- a floor's venues on one line, or nil where the floor has none
function Kit.Venues.line(key: string): string?
	local list = Kit.Venues.Floors[key]
	if not list then
		return nil
	end
	local names = table.create(#list)
	for _, v in list do
		table.insert(names, Kit.Venues.name(v))
	end
	return table.concat(names, Kit.Venues.Gap)
end

-- Kit.Emotes: the emote wheel and the dances (the module KitEmotes, run here).
local applyEmotes = require(script.Parent.KitEmotes)
applyEmotes(Kit)
-- the emote button's spacing and the viewport scaling: the house spacing system's (Kit.Display)
Kit.displaySpacing(Kit.Emotes)

-- ECLIPSE's VIP dance inlay (Plan.CLUB_VIP_DANCE; Build.Club.vipDanceFloor builds it, the VIP dance block at the end of
-- Build.ClubRig pulses it): lit tiles flush in the VIP ledge's top, a dancer's spot on each
assert(
	Plan.VIP_DANCE_TILE >= Kit.ClubLife.SpotSpacing,
	"Plan.VIP_DANCE_TILE: under Kit.ClubLife.SpotSpacing, so dancers on neighbouring tiles would crowd"
)
assert(
	Kit.ClubLife.VipDancers <= Kit.ClubLife.VipMax,
	"Kit.ClubLife.VipDancers: over VipMax, the most on the VIP inlay outside events"
)
Kit.Detail.VIP_DANCE_T = Kit.Detail.CLUB_LINE -- a tile's thickness: an LED line's diffuser, so the well under the
-- tiles is that shallow
Kit.Detail.VIP_DANCE_JOINT = Kit.Detail.LED_GAP -- the dark joint between tiles (half of it round the inlay's edge):
-- the LED wall's panel gap
-- its pulse, run time (ClubRig reads them from ReplicatedStorage.ClubLife, so tuning needs no rebuild): each glow is a
-- share of a tile's full light, shown as the rig's other LED parts are (Transparency LED_DIM * (1 - glow))
Kit.ClubLife.Client.VipDanceBase = Kit.Detail.LED_BASE -- the glow at the set's quiet: the LED walls' rest, subtle
Kit.ClubLife.Client.VipDanceSwell = 0.1 -- the swell (ClubRig's Swell, 0..1) lifts it by this: a slow breath with the
-- set, as the halo's glow breathes
Kit.ClubLife.Client.VipDanceBeat = 0.1 -- each bass beat (ClubRig's Beat pulse, 0..1) adds up to this: a gentle kick
Kit.ClubLife.Client.VipDanceFlash = 0.7 -- a drop's or a burst's flash: over the LED walls' peak, so the moment reads on
-- the floor, under full, so the moving heads stay the brightest
Kit.ClubLife.Client.VipDanceDecay = 60 / Kit.Detail.WASH_BPM -- seconds: the flash's fall time constant, one beat at
-- the set's nominal tempo
Kit.ClubLife.Client.VipDanceStill = Kit.ClubLife.Client.VipDanceBase -- reduce motion (the player
-- attribute Kit.House.ReduceMotion names): a steady glow at the inlay's rest, no pulse
assert(
	Kit.ClubLife.Client.VipDanceFlash
		> Kit.ClubLife.Client.VipDanceBase + Kit.ClubLife.Client.VipDanceSwell + Kit.ClubLife.Client.VipDanceBeat,
	"Kit.ClubLife.Client.VipDanceFlash: no brighter than the inlay's breath"
)
assert(
	Kit.ClubLife.Client.VipDanceFlash > Kit.Detail.LED_PEAK and Kit.ClubLife.Client.VipDanceFlash < 1,
	"Kit.ClubLife.Client.VipDanceFlash: not between the LED walls' peak and full"
)

-- ECLIPSE's rave (brief 18 items 21 and 29, README "ECLIPSE rave"): four levels of the rig's show. Normal (reduce
-- motion on, or a staff cue other than Music) is ClubRig's show as it is; Club (a club track on a normal night) hands
-- the overhead loop (the halo's glow lines and the corona) to ReplicatedStorage.DalbitClub.RaveRig, which runs
-- HaloShow's calm patterns on it, the rest staying ClubRig's; Rave (a hard track, one of Kit.Sound.Party.Eclipse, on a
-- normal night) and Event (the staff's event mode, SkySync's Event) hand it the lasers too, which it fires beam by beam
-- on the beat, and flash the heads and strobes on the beat through ClubRig (at most FLASH_CAP_RATE a second, the
-- user's cap, at every level). Every colour is the rig's own (the Palette is frozen): the loop's violet is the ClubUv
-- lens's. Published on ReplicatedStorage.ClubLife as Rave_<Name> and Rave_<Level>_<Name> (HaloShow's own values,
-- Halo, as RaveHalo_<Name> and RaveHalo_<Level>_<Name>), so tuning needs no rebuild.
Kit.ClubLife.Rave = {
	Hard = Kit.Sound.Party.Eclipse, -- the hard tracks: Rave on a normal night
	-- the rig attributes RaveRig and ClubRig talk through, on each client only: RaveRig asks for a scope (Own: OwnLoop,
	-- the loop alone, at Club; OwnAll, the loop and the lasers with the beat flashes, at Rave and Event), ClubRig answers
	-- the scope it leaves (Yield), and RaveRig's beat flashes for the heads and strobes (Flash, its level's FlashBoost)
	Own = "RaveOwn",
	Yield = "RaveYield",
	Flash = "RaveFlash",
	OwnLoop = "Loop",
	OwnAll = "All",
	ColorSteps = 16, -- steps of the loop's violet (HaloShow's), each a colour made once: finer than the eye splits
	PhraseBeats = 32, -- a phrase: 8 bars of 4/4, the unit club tracks are built and mixed in
	RampBeats = 16, -- the build into a mapped drop with no build cue before it: 4 bars, the usual riser
	HookWait = 1, -- seconds RaveRig asks before it takes ClubRig for one without the hook and writes after it
	-- the fallback clock (a track with no published tempo) on ClubRig's Beat onsets: the beat's length until two onsets
	-- have come, a beat at the club set's nominal tempo; an onset gap over two of those is a pause, not a beat
	NominalBeat = 60 / Kit.Detail.WASH_BPM,
	OnsetSlowest = 2 * 60 / Kit.Detail.WASH_BPM,
	-- the lasers' beams (the user, brief 18 items 31 and 32: each beam on its own control, but in order): each unit's
	-- beams move in groups of GroupMin to GroupMax, each group one rigid fan GroupSpacing (of the yaw's span) between
	-- its beams; the second unit mirrors the first; LooksAtOnce looks run at once (one: the cones run the room's other,
	-- brief 18 item 41)
	BarBeats = Kit.Detail.WASH_BEATS,
	GroupMin = 2,
	GroupMax = 4,
	GroupSpacing = 0.06,
	LooksAtOnce = 1,
	PeakAllBeats = 1, -- beats every beam is lit for, on a peak drop only
	-- the room's colours (the user, brief 18 item 35): white is structure (beams, the halo's body, flashes), and one
	-- accent at a time, violet (atmosphere) or red (energy), never both; the accent changes only on a phrase or a drop.
	-- Its colours: violet is ClubRig's own (WashA, LensA: LightColorUv, UvViolet), red these. RaveRig hands ClubRig's
	-- wash its accent through the rig attributes AccentAttr (the light's colour) and AccentLensAttr (the lenses')
	RedLight = Kit.LightColorRed,
	RedLens = Kit.Palette.LaserRed[2],
	AccentAttr = "RaveAccent",
	AccentLensAttr = "RaveAccentLens",
	ClubAccents = "Violet,Red", -- Club's wash accent, a phrase each in turn: a little red, in the washes only
	ClubFixtures = "Wash", -- what takes the accent at Club besides the lasers (the halo stays white)
	-- Club's lasers (ClubRig's motion and timing, unchanged): their colour, Accent (the phrase's accent, as the washes),
	-- White or Blue (the built blue); the accent toned, ClubLaserTone of the way from white to it, under Rave's full
	ClubLaserColor = "Accent",
	ClubLaserTone = 0.6,
	PeakRedBeats = 2, -- beats the whole room is red, from a peak drop (Rave and Event): briefly
	DropMinBeats = 16, -- a drop's DropAccent holds to the first phrase change at least this far after it (half
	-- a phrase): the beat grid anchors on a track's first drop, and its later drops can land
	-- a beat or less before a phrase change (EclipseGravityPulse's 52.75 and 79.40), whose
	-- red would end at once (brief 19 item 17)
	-- the room's light at Rave and Event: about this share white, the accent and dark (of the lit, two thirds white
	-- and a third the accent; the dark follows from the lasers' caps), within Tolerance (rave.sh, halo.luau)
	Mix = { White = 0.6, Accent = 0.3, Dark = 0.1, Tolerance = 0.1 },
	-- the cones (brief 18 items 39 to 42, the user: "I wanted the cone lights to individually flash the light cone itself
	-- on their own independent control"; README "ECLIPSE rave", ClubRave.cones): the moving heads (the halo's and its
	-- floods) and the pars at Club, Rave and Event, each with its own level, aim and colour, in groups of GroupMin..
	-- GroupMax cones (alone or in pairs, a new split each look period; item 45), one look a look period, never the
	-- lasers' look. Mirror: each cone paired with its image across the pit's middle line, the pair one place (the other
	-- half copies it, mirrored); off, every cone its own place. A flash's peak follows the track's energy, a share of the
	-- level's Peak: BreakPeak through a break, rising with the build to full on the drop, full through a drop, and with
	-- no map the swell's from SwellPeak to full. Enabled: whether RaveRig drives them;
	-- off, the heads and pars run ClubRig's own show with the accent and the floods stay dark and still. Between
	-- flashes each cone holds the Glow (a share of full: a dim light and a faint beam, never dark); its visible beam at
	-- Shaft of its level; its cone opened Open of the way from the wash to the burst cone (its angle and its reach). A
	-- group's aims go down onto the pit floor for a look with chance Down, else up at Air of the way from the floor to
	-- the head, across the crowd through the haze (ClubRig keeps its tilt limit). Each mapped drop: dark for GapBeats
	-- before it, then every cone flashes together for HitBeats (whole beats, at least a step). Seed: offsets the cones'
	-- draws from the lasers', so their groups never fire in step. CapMode (brief 18 item 42): the flash cap on the whole
	-- rig ("Rig": a level's Step doubles until a step lasts 1 / FLASH_CAP_RATE) or on each cone ("Cone": the Step kept,
	-- each group flashing only on its turn of the steps). VipJoin (item 42): the VIP heads in the looks; off, they keep
	-- ClubRig's ledge sweep through its half of each VIP period. With reduce motion (Normal) the heads run ClubRig's
	-- show at most CalmSpeed of their speeds. The DJ front light: the music's fill with a kick each beat, a chase through
	-- a drop, a build ramp, dark on the gap and full on the drop (ChaseSteps, SlamBeats, RampCurve; per level Fill, Kick,
	-- ChaseKick, PulseBeats), never under DjFloor; its accent only DjAccentBeats from a drop, else white
	Cones = {
		Enabled = true,
		Mirror = false, -- the cones flash alone or in pairs with no mirroring (the user, item 45)
		GroupMin = 1,
		GroupMax = 2,
		BreakPeak = 0.8, -- a break's flashes dimmed to this share of the level's Peak; the glow and beams stay
		SwellPeak = 0.9, -- with no map the flashes from this share at no swell to full at the swell's crest
		Aim = false, -- the cones flash on their own; their aim and motion are ClubRig's own scan (the user: "I was mainly
		-- interested in the flashing"); true aims each group by its look
		Shaft = 2.5, -- over 1: a cone's long beam still reads after ClubRig thins it by length
		Glow = 0.3,
		Open = 1,
		Air = 0.5,
		Down = 0.25, -- sometimes down onto the floor; mostly up into the air (the user, item 40)
		HitBeats = 1,
		GapBeats = 1,
		Seed = 1009,
		CapMode = "Rig",
		VipJoin = true,
		CalmSpeed = 0.25,
		ChaseSteps = 4,
		SlamBeats = 1,
		RampCurve = 2,
		DjAccentBeats = 2,
		-- the special moments (brief 18 item 51, the user: "under special circumstances, the cones do coordinate like
		-- very fast sweeping drawing a circle"; ClubRave.moments): the only time the cones aim together. One starts on
		-- each peak drop of a track's cue map and, at Event, on any other drop with chance MomentEventChance (drawn
		-- from the drop's time, so every client agrees); none under reduce motion. Each runs one of MomentShapes,
		-- never the last moment's: circle (every head tilts out to its own bearing on a true circle MomentRing of the
		-- pit's short half out, the set spinning), fan (each head sweeps the pit's length and back, one after another
		-- across it) or eight (a figure eight through the pit's middle, the heads strung MomentChain of a lap along
		-- it), a lap each ClubRave.momentLap beats. The heads move in black into the shape before the drop (the
		-- drop's dark GapBeats, else MomentBlackBeats) and light on it already in the shape (the user: "a 0.1 snap
		-- would not be possible"). It lasts MomentPhrases phrases, every cone on at MomentBase (a share of full) and
		-- pulsing to the flash peak (ClubRave.conePeak) every MomentPulse beats (doubled until a pulse lasts
		-- 1 / FLASH_CAP_RATE); then each head eases back into ClubRig's own scan over MomentEaseBeats, its aim blended
		-- from the shape's to ClubRig's. Through a moment the heads move as a real fast beam fixture: at most
		-- MomentPanSpeed and MomentTiltSpeed (degrees a second), speeding up and slowing down at most MomentAccel
		-- (degrees a second a second; ClubRave.slew in ClubRig's hook), the lap the fewest whole beats in which the circle
		-- turns no head's beam faster than MomentPanSpeed (ClubRave.momentFactor), over each level's MomentPace (Club half speed). MomentForce: a player attribute that,
		-- set to a shape's name on a client, starts that moment there (a look in the test place)
		MomentPhrases = 1,
		MomentEaseBeats = 2 * Kit.Detail.WASH_BEATS, -- two bars
		MomentEventChance = 0.25, -- about one extra moment a track at Event (four or so plain drops a track)
		MomentShapes = "circle,fan,eight",
		MomentRing = 1.25, -- past the halo's outer heads, so each turns all the way round
		MomentChain = 0.25,
		MomentBase = 0.6,
		MomentPulse = 1,
		MomentPanSpeed = 540, -- a real fast moving head's pan (the user)
		MomentTiltSpeed = 405, -- a little less on tilt: the heads' own pan-to-tilt ratio, so one speed share
		-- (MomentSpeed, below) caps both
		MomentAccel = 2700, -- to full pan speed in a fifth of a second: the speed-ups and slow-downs read
		-- degrees: stadium heads tilt through straight down so a pool crossing under its head is a short move (brief 85 items 16, 18)
		HeadTiltPastDown = 47.7,
		MomentBlackBeats = 0.5, -- a drop with no dark gap: the heads move in black over its last half beat
		MomentForce = "RaveMoment",
		-- each level: Looks in turn, one each LookBars bars (whole phrases, so the lasers' look periods are whole cone
		-- periods); flashes on a grid of Step beats, each snapping on to Peak (by the track's energy) and fading to the
		-- Glow over Decay beats (within the beat); Density of the groups a stab fires; at most Cap of the cones
		-- flashing in a step; a sweep SweepBeats there and back; snaps every SnapBeats; the heads at Speed of ClubRig's
		-- pan and tilt speeds; a special moment's shapes at MomentPace of the cap's lap (ClubRave.momentLap)
		Levels = {
			-- calm: half time, fewer and softer stabs, slow sweeps (the user, item 40)
			Club = {
				Looks = "fan,scan,stabs,chase,cross",
				LookBars = 8,
				Step = 2,
				Decay = 0.4,
				Peak = 1,
				Density = 0.35,
				Cap = 0.35,
				SweepBeats = 16,
				SnapBeats = 4,
				Speed = 0.5,
				Fill = 0.7,
				Kick = 0.25,
				ChaseKick = 0.4,
				PulseBeats = 0.5,
				DjFloor = 0.6,
				MomentPace = 0.5,
			},
			-- sharp, on the beat
			Rave = {
				Looks = "stabs,cross,alternate,scan,chase,fan",
				LookBars = 8,
				Step = 1,
				Decay = 0.25,
				Peak = 1,
				Density = 0.5,
				Cap = 0.5,
				SweepBeats = 8,
				SnapBeats = 2,
				Speed = 0.8,
				Fill = 0.45,
				Kick = 0.5,
				ChaseKick = 0.8,
				PulseBeats = 0.4,
				DjFloor = 0.5,
				MomentPace = 1,
			},
			-- double time (the flashes within the cap: on the beat at club tempos, item 42), the most cones
			Event = {
				Looks = "stabs,chase,cross,alternate,fan,scan",
				LookBars = 8,
				Step = 0.5,
				Decay = 0.2,
				Peak = 1,
				Density = 0.75,
				Cap = 0.75,
				SweepBeats = 4,
				SnapBeats = 1,
				Speed = 1,
				Fill = 0.25,
				Kick = 0.6,
				ChaseKick = 1,
				PulseBeats = 0.35,
				DjFloor = 0.4,
				MomentPace = 1,
			},
		},
	},
	-- the lasers' runtime look at Rave and Event (brief 76 item 9, the user: "Brighter, snappier, a touch thicker"): beams
	-- more solid, brighter and a touch thicker than before, still above the club show's (Show.RoomClub) and Event above
	-- Rave; starting values for the Play look check. Kit.Detail.LASER_T and LASER_WIDTH stay as built
	Levels = {
		Rave = {
			LaserWidth = 1.7, -- a lit beam's width, times LASER_WIDTH: bolder lines
			LaserT = Kit.Detail.LASER_T / 4, -- a lit beam's transparency: a quarter of the built one, solid
			LaserBrightness = 2.25, -- a beam's Brightness (the club show's is Show.RoomClub's)
			SweepScale = 1.5, -- the sweep either way of the aim, times LASER_SWEEP: wider
			SweepBeats = 8, -- beats for a sweep there and back: two bars, faster than LASER_PERIOD
			TiltBeats = 16, -- beats for a tilt up and back (between LASER_RISE and LASER_TILT, never down)
			PulseBeats = 0.5, -- beats a stab takes to fall to half (an exponential's time constant)
			LowFireBeats = 0, -- between drops: a sparse stab every this many beats; 0 keeps the fan dark there
			LowShare = 0, -- the groups each such stab fires
			DropFanBeats = 4, -- beats after a drop every group stabs on each beat (under Cap), before the looks
			-- the looks, LooksAtOnce at a time in this order, each held LookBars bars (README "ECLIPSE rave")
			Looks = "cross,alternate,scan,fan,stabs,alternate,chase,scan",
			LookBars = 16,
			Density = 0.5, -- the share of the groups a stab fires
			SpeedSteps = 1, -- a group's sweep takes SweepBeats halved or doubled up to this many times
			Cap = 0.5, -- the beams lit at once at most, a share of a unit's: about half
			LitFloor = 0.3, -- the beams lit at once on average through a drop, at least (rave.sh)
			FlashEvery = 2, -- the heads and strobes flash every this many beats from a drop...
			FlashBeats = 16, -- ...through this many beats of it: 4 bars
			RampDoublings = 2, -- times the build's chase doubles its speed on the way into the drop
			FlashBoost = 1.15, -- the heads' and strobes' beat flashes (RaveRig's, not a drop's own) at this many times
			-- their flash brightness: slightly brighter for hard music (the user)
			Accent = "Red", -- the accent: red the main one at Rave...
			DropAccent = "Red", -- ...and on its drops
			DropPhrases = 1, -- phrases from a drop through which DropAccent holds (to the next phrase change after)
			AccentFixtures = "Wash,Lasers,Halo",
		},
		Event = {
			LaserWidth = 2.3,
			LaserT = Kit.Detail.LASER_T / 8,
			LaserBrightness = 3,
			SweepScale = 2,
			SweepBeats = 4, -- one bar
			TiltBeats = 8,
			PulseBeats = 0.35,
			LowFireBeats = 4, -- a sparse multi-beam stab each bar between drops
			LowShare = 0.35,
			DropFanBeats = 8,
			Looks = "cross,stabs,alternate,cross,scan,stabs,fan,cross,chase,stabs",
			LookBars = 8, -- a phrase: the looks change twice as often as Rave's
			Density = 0.75,
			SpeedSteps = 1,
			Cap = 0.75, -- up to about three quarters
			LitFloor = 0.45,
			FlashEvery = 1, -- every beat (FLASH_CAP_RATE still caps it)
			FlashBeats = 32, -- a whole phrase
			RampDoublings = 2,
			FlashBoost = 1.3, -- over Rave's
			Accent = "Violet", -- violet-led...
			DropAccent = "Red", -- ...red taking over on drops and peaks
			DropPhrases = 1,
			AccentFixtures = "Wash,Lasers,Halo",
		},
	},
	-- HaloShow's values (the overhead loop's show): its shared ones, and each level's own show, Club (a club track on a
	-- normal night), Rave and Event, each from its own patterns (the user's split, brief 18 item 30)
	Halo = {
		ChaseRate = 0.5, -- lobe spacings the chase steps a beat at Tempo 1: a lobe crosses a spacing every two beats
		RingLag = 0.5, -- lobe spacings each ring's chase runs behind the one outside it: the rings interleave
		SpiralTwist = 0.25, -- lobe spacings each ring trails the one inside it in the spiral: a corkscrew outward
		BarBeats = Kit.Detail.WASH_BEATS, -- a bar: the comet's lap and the bar fill's steps
		CometTail = 0.15, -- the share of a turn the comet's tail falls by e over: about a sixth of the ring lit
		RippleLag = 0.15, -- beats each ring's ripple starts after the one inside it: the three land within a beat
		RippleLen = 0.5, -- beats a ring's ripple pulse lasts: half a beat, the rest of the beat calm
		ScanBeats = 2, -- beats between the scanner's meetings: half a bar, on the beat
		ScanWidth = 0.15, -- the share of a turn each scanner patch spans
		SparkleShare = 0.3, -- the share of the segments sparkle lights each beat: scattered, the chase still reads
		StrobeOn = 0.25, -- the share of a beat a strobe stays on: a sharp hit, then dark
		PumpCurve = 2, -- the power a beat's pump (and a ripple) falls by: a punch, then most of the beat calm
		BuildCurve = 2, -- the power the build's troughs and crests climb to full by: slow, then rushing in
		PeakHold = 2, -- a peak drop's flash lasts this many times a drop's
		EmberBeats = Kit.Detail.WASH_BEATS, -- beats the break's ember takes to fade in: a bar
		-- the glow over which a segment counts as lit, for the room's mix of white and accent among the lit
		-- (Kit.ClubLife.Rave.Mix): the LED walls' rest
		LitGlow = Kit.Detail.LED_BASE,
		Levels = {
			-- smooth, half time, soft and never dark, white only
			Club = {
				Patterns = "chase,comet,ripple,counter",
				Tempo = 0.5, -- half time: Rave's chase at half its rate (asserted)
				Lobes = 1, -- one broad lobe
				Sharp = 1, -- a plain raised cosine: soft-edged
				Lift = 0.3, -- crests a little over the swell
				Floor = 0.6, -- troughs near the swell: a gentle wave, not a chase
				Min = 0.2, -- the loop never falls under this, breaks included
				MaskFloor = 0.8, -- no masked pattern of its own; the least contrast if one is listed
				Pump = 0, -- no beat pump
				Flash = 0.3, -- a soft drop flash
				PeakFlash = 0.45, -- a soft peak flash
				FlashDecay = 1, -- beats, the flash's time constant
				GapBeats = 0, -- no gap black, no blinder, no strobes
				BlinderBeats = 0,
				BlinderBlack = 0,
				StrobeBeats = 0,
				Doublings = 1, -- the build's chase doubles once
				BlackBeats = 0, -- no blackout in a break: straight to the ember
				Ember = 0.5, -- a soft break glow, a share of the swell
				AccentBand = 0, -- white only: no accent anywhere
				EmberAccent = 0,
			},
			-- sharp patterns on the beat, high contrast, white with accent crests; a plain drop flash and pump
			Rave = {
				Patterns = "scanner,barfill,halves,alternate,quarters,sparkle",
				Tempo = 1, -- on the beat
				Lobes = 2, -- two lobes, opposite
				Sharp = 3, -- tight lobes
				Lift = 0.7, -- crests most of the way to full
				Floor = 0.15, -- deep troughs: high contrast
				Min = 0,
				MaskFloor = 0.3, -- an unlit segment of a pattern glows at this share of its chase
				Pump = 0.2, -- a firm beat pump in a drop
				Flash = 0.8, -- a drop's flash, of the way to full
				PeakFlash = 1, -- a peak's flash: full
				FlashDecay = 1, -- beats: gone in about a bar
				GapBeats = 0, -- no gap black, no blinder, no strobes: Event's
				BlinderBeats = 0,
				BlinderBlack = 0,
				StrobeBeats = 0,
				Doublings = 2, -- the build's chase reaches four times its rate on the drop, as the lasers' RampDoublings
				BlackBeats = Kit.Detail.WASH_BEATS, -- a break's blackout before its ember: a bar
				Ember = 0.15, -- a break's ember at its crest, a share of the swell: barely there
				AccentBand = 0.3, -- the accent on this share of each lobe spacing round its crest: about
				-- Kit.ClubLife.Rave.Mix's accent among the lit (halo.luau's long run)
				EmberAccent = 1, -- the break's ember all in the accent
			},
			-- double time, the deepest blacks and strongest flashes, white flashes, every drop moment
			Event = {
				Patterns = "spiral,strobe,rings",
				Tempo = 2, -- double time: Rave's chase at twice its rate (asserted)
				Lobes = 3,
				Sharp = 4, -- the tightest lobes
				Lift = 1, -- crests at full
				Floor = 0, -- troughs black
				Min = 0,
				MaskFloor = 0.1,
				Pump = 0.3,
				Flash = 0.95, -- under PeakFlash, so a peak still reads over a drop
				PeakFlash = 1,
				FlashDecay = 1.5,
				GapBeats = 1, -- dark for the beat before a mapped drop, full on its first
				BlinderBeats = 1, -- a peak: full for a beat...
				BlinderBlack = 1, -- ...dark for a beat...
				StrobeBeats = Kit.Detail.WASH_BEATS, -- ...then a bar of strobes, one a beat
				Doublings = 5, -- the build's chase reaches 32 times its rate: a solid ring on the drop
				BlackBeats = 2 * Kit.Detail.WASH_BEATS, -- two bars of blackout in a break
				Ember = 0.1, -- the darkest ember
				AccentBand = 0.3,
				EmberAccent = 1,
			},
		},
	},
	-- the silhouette haze (brief 18 item 50, the user: "Not a hard smoke but more akin to really drawing out
	-- silhouettes", then of a first pass: "It looks like an amorphous blob - it should naturally diffuse into the club";
	-- README "ECLIPSE rave"): published as RaveHaze_<Name> (with AccentShare and Fade, derived below), read each frame by
	-- ClubRig's rave hook and RaveRig, so each tunes live from ClubLife's attributes. The pit's own emitters run at Base
	-- of their build rate and a field over the whole club carries the rest, densest over the pit and thinning into the
	-- room; the puffs glow softly in the colour (low Glow and Emission: overlapping additive puffs washed to white)
	Haze = {
		Density = 1.25, -- all the haze, the pit's emitters and the field, as a multiple of the pit's build rate
		-- (HAZE_WASH_DENSITY and its rings), at every level
		Base = 0.5, -- the pit's own emitters at this share of their build rate (the field carries the rest)
		Cell = 2 * Kit.Detail.HAZE_SIZE, -- the field's columns, about this many studs across, floor to ceiling: fine
		-- enough that the falloff's steps never read
		Spread = 3 * Kit.Detail.HAZE_SIZE, -- studs from the pit's edge over which the field thins to 1/e: it reaches
		-- the booth, the rails and the tables, fading with no edge
		ParticleSize = 1.5 * Kit.Detail.HAZE_SIZE, -- the field's puffs: larger and fainter than the pit's own
		Opacity = 0.06, -- a field puff's opacity at full (the pit's own puffs: 1 - HAZE_WASH_T)
		Glow = 0.5, -- every haze puff's brightness, a share of the wash haze's (HAZE_WASH_BRIGHTNESS)
		Emission = 0.3, -- every haze puff's LightEmission: low, so the haze reads as colour, not white
		Tone = 0.9, -- the haze's accent toned this far from white: near-full, so it reads red or violet
		MistShare = 1, -- the white mist (17o) at this share of its build rate (HAZE_MIST_DENSITY); it takes Glow,
		-- Emission and, with an accent, the haze's colour
		Patches = 3, -- the accent's drifting patches over the pit's column, at the full accent
		PatchSize = 3 * Kit.Detail.HAZE_SIZE, -- a patch's width (studs); it is as tall as the pit's column
		PatchDrift = 1, -- studs a second a patch drifts at Billow 1: a slow wander across the pit
		Billow = 1, -- the patches' drift speed, a multiple of PatchDrift
		-- the haze machines' puff on each drop (RaveRig, at Club, Rave and Event): Burst puffs out of each machine's
		-- nozzle, PeakBurst times as many on a peak drop, at PuffSpeed studs a second slowed by PuffDrag, growing from
		-- the haze's puff size to PuffGrow times it over the haze's life, in the haze's colour and glow
		Burst = 24,
		PeakBurst = 2,
		PuffSpeed = 12,
		PuffDrag = 1,
		PuffSpread = 20, -- degrees either side of the nozzle's aim
		PuffGrow = 2,
	},
}
do
	local R, D, C = Kit.ClubLife.Rave, Kit.Detail, Kit.ClubLife.Client
	for level, L in R.Levels do
		-- the fan's half and the sweep stay inside a quarter turn of the aim, so no beam turns back toward the DJ
		assert(
			D.LASER_FAN / 2 + D.LASER_SWEEP * L.SweepScale < 90,
			"Kit.ClubLife.Rave.Levels." .. level .. ".SweepScale: the sweep turns a beam past a quarter turn"
		)
		assert(L.LaserT >= 0 and L.LaserT < D.LASER_T, "Kit.ClubLife.Rave.Levels." .. level .. ".LaserT: not stronger")
		assert(L.FlashBoost >= 1, "Kit.ClubLife.Rave.Levels." .. level .. ".FlashBoost: dimmer than a flash")
	end
	assert(
		R.Levels.Event.FlashBoost >= R.Levels.Rave.FlashBoost,
		"Kit.ClubLife.Rave.Levels: Event's FlashBoost under Rave's"
	)
	local Ra, Ev = R.Levels.Rave, R.Levels.Event
	assert(
		Ev.Cap >= Ra.Cap and Ev.LitFloor > Ra.LitFloor and Ev.Density >= Ra.Density and Ev.SweepBeats <= Ra.SweepBeats,
		"Kit.ClubLife.Rave.Levels: Event's lasers under Rave's"
	)
	assert(
		R.GroupMin >= 2 and R.GroupMax <= 4 and R.GroupMin <= R.GroupMax and R.LooksAtOnce + 1 <= 2,
		"Kit.ClubLife.Rave: the beam groups (2 to 4) or the looks at once (two in the room, the cones' one with them)"
	)
	for level, L in R.Levels do
		local where = "Kit.ClubLife.Rave.Levels." .. level
		assert(L.LitFloor < L.Cap and L.Cap <= 1, where .. ": LitFloor over Cap")
		assert(L.LookBars * R.BarBeats % R.PhraseBeats == 0, where .. ".LookBars: not whole phrases")
		-- every sweep period a whole number of beats, so each turn falls on a beat or half-beat
		assert(
			L.SweepBeats % 2 ^ L.SpeedSteps == 0 and L.SweepBeats / 2 ^ L.SpeedSteps >= 1 and L.TiltBeats % 1 == 0,
			where .. ": a sweep period off the beat grid"
		)
	end
	-- the published attributes: plain values as they are, the hard tracks comma-joined
	local function publish(prefix, t)
		for name, value in t do
			if type(value) ~= "table" then
				C[prefix .. name] = value
			end
		end
		for level, L in t.Levels do
			for name, value in L do
				C[prefix .. level .. "_" .. name] = value
			end
		end
	end
	publish("Rave_", R)
	publish("RaveHalo_", R.Halo)
	publish("RaveCone_", R.Cones)
	local CN, CL = R.Cones, R.Cones.Levels
	assert(
		CL.Club.Fill > CL.Rave.Fill and CL.Rave.Fill > CL.Event.Fill and CL.Event.Fill > 0,
		"Kit.ClubLife.Rave.Cones: the DJ's fill not Club over Rave over Event over dark"
	)
	assert(
		CL.Club.Speed < CL.Rave.Speed
			and CL.Rave.Speed < CL.Event.Speed
			and CL.Event.Speed <= 1
			and CN.CalmSpeed < CL.Club.Speed,
		"Kit.ClubLife.Rave.Cones: the speeds not calm under Club under Rave under Event, within the caps"
	)
	assert(
		type(CN.Enabled) == "boolean"
			and type(CN.Aim) == "boolean"
			and type(CN.VipJoin) == "boolean"
			and (CN.CapMode == "Rig" or CN.CapMode == "Cone"),
		"Kit.ClubLife.Rave.Cones: Enabled, Aim, VipJoin or CapMode"
	)
	assert(
		type(CN.Mirror) == "boolean"
			and CN.GroupMin % 1 == 0
			and CN.GroupMax % 1 == 0
			and 1 <= CN.GroupMin
			and CN.GroupMin <= CN.GroupMax,
		"Kit.ClubLife.Rave.Cones: Mirror, or GroupMin..GroupMax not whole cones from 1"
	)
	-- a break's flash under the main sections' least, both over the glow at every level
	assert(
		CN.BreakPeak < CN.SwellPeak and CN.SwellPeak <= 1,
		"Kit.ClubLife.Rave.Cones: BreakPeak not under SwellPeak, or SwellPeak over full"
	)
	assert(
		CN.HitBeats >= 1 and CN.HitBeats % 1 == 0 and CN.GapBeats >= 1 and CN.Glow > 0 and CN.Down < 1 / 2,
		"Kit.ClubLife.Rave.Cones: the hit or gap off whole beats, no glow, or aims mostly down"
	)
	assert(
		CL.Club.Step >= CL.Rave.Step
			and CL.Rave.Step >= CL.Event.Step
			and CL.Club.Cap < CL.Rave.Cap
			and CL.Rave.Cap <= CL.Event.Cap
			and CL.Club.Peak <= CL.Rave.Peak
			and CL.Club.SweepBeats >= CL.Rave.SweepBeats
			and CL.Rave.SweepBeats >= CL.Event.SweepBeats,
		"Kit.ClubLife.Rave.Cones.Levels: Club not the calmest, Event not the busiest"
	)
	for level, L in CL do
		local where = "Kit.ClubLife.Rave.Cones.Levels." .. level
		assert(
			L.Kick <= 1 and L.ChaseKick <= 1 and L.DjFloor > 0 and L.DjFloor <= 1,
			where .. ": a kick over full or no DJ floor"
		)
		assert(L.LookBars * R.BarBeats % R.PhraseBeats == 0, where .. ".LookBars: not whole phrases")
		local laser = R.Levels[level]
		assert(
			not laser or laser.LookBars % L.LookBars == 0,
			where .. ".LookBars: a laser look period not whole cone ones"
		)
		-- every flash, snap and turn on the half-beat grid
		assert(
			L.Step * 2 % 1 == 0 and L.SnapBeats * 2 % 1 == 0 and L.SweepBeats % 1 == 0 and L.SweepBeats >= 1,
			where .. ": a step, snap or sweep off the half-beat grid"
		)
		assert(
			L.Peak <= 1 and CN.Glow < L.Peak * CN.BreakPeak and L.Cap <= 1,
			where .. ": Peak over full, a break's flash under the Glow, or Cap over all"
		)
		-- a flash fades into the glow within its beat
		assert((L.Peak - CN.Glow) * math.exp(-1 / L.Decay) < CN.Glow, where .. ".Decay: a flash outlasts its beat")
		-- one look besides the lasers' always left
		local names = {}
		for name in string.gmatch(L.Looks, "[^,]+") do
			names[name] = true
		end
		local distinct = 0
		for _ in names do
			distinct += 1
		end
		assert(distinct > R.LooksAtOnce, where .. ".Looks: none left besides the lasers'")
	end
	-- the moments' speed share of the heads' own caps (ClubRig's PanSpeed and TiltSpeed): the real fixture's over them,
	-- one share for both
	CN.MomentSpeed = CN.MomentPanSpeed / D.HEAD_PAN_SPEED
	C.RaveCone_MomentSpeed = CN.MomentSpeed
	assert(
		CN.MomentSpeed > 1 and math.abs(CN.MomentTiltSpeed / D.HEAD_TILT_SPEED - CN.MomentSpeed) < 1e-9,
		"Kit.ClubLife.Rave.Cones.MomentPanSpeed/MomentTiltSpeed: not over the heads' caps, or not their pan-to-tilt ratio"
	)
	assert(
		CN.MomentAccel > 0 and CN.MomentBlackBeats > 0 and CN.MomentBlackBeats <= 1,
		"Kit.ClubLife.Rave.Cones: no acceleration, or a black move off a beat"
	)
	-- a moment's circle under the heads (Air of the way up), so no beam turns without bound where it passes under one
	assert(CN.Air < 1, "Kit.ClubLife.Rave.Cones.Air: a moment's circle at the heads' height")
	assert(
		CL.Club.MomentPace == CL.Rave.MomentPace / 2 and CL.Rave.MomentPace == 1 and CL.Event.MomentPace == 1,
		"Kit.ClubLife.Rave.Cones.Levels: Club's moments not half Rave's and Event's full speed"
	)
	assert(
		CN.MomentPhrases >= 1 and CN.MomentPhrases % 1 == 0 and CN.MomentEaseBeats > 0,
		"Kit.ClubLife.Rave.Cones: a moment not whole phrases, or no ease"
	)
	assert(
		CN.MomentEventChance >= 0 and CN.MomentEventChance < 1 / 2,
		"Kit.ClubLife.Rave.Cones.MomentEventChance: not rare"
	)
	assert(
		CN.MomentRing > 1 and CN.MomentChain >= 0 and CN.MomentChain <= 1 and CN.MomentPulse >= 1,
		"Kit.ClubLife.Rave.Cones: the ring not past the pit's edge, or a chain or pulse off"
	)
	assert(
		CN.MomentBase > CN.Glow and CN.MomentBase < CN.BreakPeak * math.min(CL.Club.Peak, CL.Rave.Peak, CL.Event.Peak),
		"Kit.ClubLife.Rave.Cones.MomentBase: not between the glow and a break's flash"
	)
	-- the DJ front light's brightness, the Kit.Light entry's
	C.RaveCone_DjBrightness = Kit.Light.DjFront.Brightness
	-- the floods: the last this many heads by number (Club.halo numbers them after every ring's heads)
	C.RaveCone_Floods = #Kit.Detail.HALO_FLOODS
	C.Rave_Hard = table.concat(R.Hard, ",")
	-- the red's colours, by name (a Color3 is a value, never a table, but say so where the loop's test could skip it)
	C.Rave_RedLight, C.Rave_RedLens = R.RedLight, R.RedLens
	-- the accent's share of the lit beams: the Mix's accent of its lit
	C.Rave_AccentLit = R.Mix.Accent / (R.Mix.White + R.Mix.Accent)
	-- the silhouette haze's: its plain values; the accent's patches the Mix's accent share of the field; its puffs'
	-- fade in and out the wash haze's (HAZE_WASH_FADE)
	for name, value in R.Haze do
		C["RaveHaze_" .. name] = value
	end
	C.RaveHaze_AccentShare = C.Rave_AccentLit
	C.RaveHaze_Fade = D.HAZE_WASH_FADE
	assert(
		R.Haze.Base <= R.Haze.Density and R.Haze.Opacity > 0 and R.Haze.Opacity < 1,
		"Kit.ClubLife.Rave.Haze: Base over Density or Opacity out of range"
	)
	assert(math.abs(R.Mix.White + R.Mix.Accent + R.Mix.Dark - 1) < 1e-9, "Kit.ClubLife.Rave.Mix: not whole")
	assert(R.PeakRedBeats >= R.PeakAllBeats, "Kit.ClubLife.Rave.PeakRedBeats: under PeakAllBeats")
end
do
	-- the loop's levels: Event at least as strong as Rave, and Rave as Club, in every way; the flashes, shares and
	-- tempos in range
	local H = Kit.ClubLife.Rave.Halo
	local order = { H.Levels.Club, H.Levels.Rave, H.Levels.Event }
	local names = { "Club", "Rave", "Event" }
	for k = 2, #order do
		local lo, hi = order[k - 1], order[k]
		local what = "Kit.ClubLife.Rave.Halo.Levels." .. names[k] .. "."
		for _, name in
			{
				"Tempo",
				"Lobes",
				"Sharp",
				"Lift",
				"Pump",
				"Flash",
				"PeakFlash",
				"FlashDecay",
				"GapBeats",
				"BlinderBeats",
				"BlinderBlack",
				"StrobeBeats",
				"Doublings",
				"BlackBeats",
				"AccentBand",
				"EmberAccent",
			}
		do
			assert(hi[name] >= lo[name], what .. name .. ": under " .. names[k - 1] .. "'s")
		end
		for _, name in { "Floor", "Min", "MaskFloor", "Ember" } do
			assert(hi[name] <= lo[name], what .. name .. ": over " .. names[k - 1] .. "'s")
		end
	end
	local rave = H.Levels.Rave
	assert(H.Levels.Club.Tempo == rave.Tempo / 2, "Kit.ClubLife.Rave.Halo.Levels.Club.Tempo: not half Rave's")
	assert(H.Levels.Event.Tempo == rave.Tempo * 2, "Kit.ClubLife.Rave.Halo.Levels.Event.Tempo: not double Rave's")
	for level, L in H.Levels do
		local what = "Kit.ClubLife.Rave.Halo.Levels." .. level .. "."
		for _, name in
			{
				"Lift",
				"Floor",
				"Min",
				"MaskFloor",
				"Pump",
				"Flash",
				"PeakFlash",
				"Ember",
				"AccentBand",
				"EmberAccent",
			}
		do
			assert(L[name] >= 0 and L[name] <= 1, what .. name .. ": not 0..1")
		end
		assert(L.PeakFlash >= L.Flash, what .. "PeakFlash: under its Flash")
	end
	assert(H.PeakHold >= 1, "Kit.ClubLife.Rave.Halo.PeakHold: a peak's flash shorter than a drop's")
	assert(H.StrobeOn > 0 and H.StrobeOn < 1, "Kit.ClubLife.Rave.Halo.StrobeOn: not a share of a beat")
end
-- ORBIT's own parameters (the archive's docs/12 "ORBIT"): one circle every PeriodBeats, RadiusShare of the pit's half
-- size, the light breathing between Floor and Peak once every BreathBeats. Kit.ClubLife.Show.Orbit, and Specs.Orbit
-- reads its period, levels and radius from it
local SHOW_ORBIT = table.freeze({ PeriodBeats = 32, RadiusShare = 0.6, Floor = 0.3, Peak = 0.5, BreathBeats = 16 })
-- HAMMER's own parameters (docs/12 "HAMMER"): mirror pairs across the pit's middle line along its length hold a fan
-- SpreadShare of the pit's half size for HoldBeats; paired pulses Every beats, Width beats wide, between Floor and
-- Peak; the mirror plane's tolerances in metres (the archive's topology.py defaults), turned into studs by
-- MetersPerStud. Kit.ClubLife.Show.Hammer; Specs.Hammer and Specs.Machine read from it, and its pulse is every other
-- row's unless the row's own envelope needs another (docs/12's paired-pulse example)
local SHOW_HAMMER = table.freeze({
	HoldBeats = 8,
	SpreadShare = 0.8,
	CenterToleranceMeters = 1e-5,
	MaximumMismatchMeters = 2,
	Floor = 0.12,
	Peak = 0.95,
	Every = 1,
	Width = 0.22,
})
-- the family extras two spec rows share, by Show/ShowNames.Extra field name, each at its family's default (the
-- family's header): Tide the Tidal family's wave shape (Show/Tide: wave cycles across the slots, the swell's floor
-- and its period in geometry periods, the reversal window's share), Crown the BreathingCrown family's closed radius
-- as a share of the open one
local SHOW_SHAPES = table.freeze({
	Tide = table.freeze({ TideCycles = 1, TideSwellFloor = 0.5, TideSwellPeriods = 2, TideReversalShare = 1 / 8 }),
	Crown = table.freeze({ BreathingInnerShare = 0.5 }),
})
-- The club's shared beat (brief 41 item 20; studio/club/client/ClubBeat.luau): each switch true hands its consumer's
-- musical timing to the show's canonical beat and semantic events, false keeps today's timing at once. Shake: the
-- camera shake (ClubShake). Djs: DjGear and DjPlan on the clients and the DJs' deck dances on the server. Dancers: the
-- NPC crowd's dance grid (ClubDance, DanceCrowd), DanceBounce and players' own dances (DancePlay). Npcs: the server's
-- drop signal (the hype DJ's jumps, the moments, the glowstick throws) and the B2B's phrase grid. No Build constructor
-- reads these.
Kit.ClubLife.ShowBeat = table.freeze({
	Shake = true,
	Djs = true,
	Dancers = true,
	Npcs = true,
	-- the energy change (0..1) that makes a semantic energy event: about a fifth of the scale, so a track's sections
	-- (a break, the groove, a drop) each land in their own step and a bar's wobble stays inside one
	EnergyStep = 0.2,
	-- seconds a semantic event may fire late and still fire: two of the crowd's ticks, so one late server tick still
	-- fires its drop
	MaxLate = 2 * Kit.ClubLife.Tick,
})
assert(
	Kit.ClubLife.ShowBeat.EnergyStep > 0 and Kit.ClubLife.ShowBeat.EnergyStep <= 1,
	"Kit.ClubLife.ShowBeat.EnergyStep: not in (0, 1]"
)
assert(
	Kit.ClubLife.ShowBeat.MaxLate >= Kit.ClubLife.Tick,
	"Kit.ClubLife.ShowBeat.MaxLate: under one tick, so a tick may skip an event"
)
-- The show core's values for ECLIPSE's moving heads: their manifest (brief 41 item 11; studio/club/client/
-- EclipseManifest.luau builds it from Plan and Kit.Detail), the interim track analysis (item 14,
-- studio/club/client/EclipseAnalysis.luau) and the scan's alternate blend; the show adapter reads these. No Build
-- constructor reads them.
Kit.ClubLife.Show = table.freeze({
	-- this venue's manifest revision, one more on each edit of the rig a manifest describes (the schema version is
	-- the core's own, Show/ShowNames.SchemaVersion)
	Revision = 1,
	-- metres in one stud: the project's scale (studio/context/context_plan.py M_PER_STUD, from an R15 avatar's height)
	MetersPerStud = 0.3,
	-- the pan range each way, in half turns: ClubRig's pan wraps with no stop, and a range wider than one turn each
	-- way keeps the core's inverse aim on a continuous branch as a target circles a head
	PanHalfTurns = 3,
	-- studs along the beam at which the adapter places a world aim point: the heads' Range, so ClubRig's HeadRange
	-- floor approach never moves it
	Throw = Kit.Light.ClubHead.Range,
	-- the interim track analysis from today's cue maps and tempos (studio/club/client/EclipseAnalysis.luau): each
	-- section's energy (0..1) by RaveSection's section, by which BASELINE's scan spreads and speeds as ClubRig's own
	-- scan does by its smoothed level `move` (spread = HEAD_SPREAD_MIN + (1 - HEAD_SPREAD_MIN) * energy); a track with
	-- no cue map has no section energy, so its scan stays calm
	Energy = table.freeze({
		Peak = 1, -- a drop the map flags peak: the set's loudest, where `move` reaches 1 (full spread)
		Drop = 0.85, -- any other drop: near the running peak, a little under the set's biggest
		Build = 0.6, -- the ramp into a drop: the riser climbing back toward the drop's level
		Main = 0.5, -- the track's start before its first drop or break: the groove, mid
		Break = 0.25, -- a break: the kick out, the level well under its running peak, the scan at its narrowest
	}),
	-- the confidence of a section read from a cue map: the maps hold only cues.md's high-confidence rows
	CueConfidence = 1,
	-- the interim analysis's revision (invariant I09), one more on each change to how it reads the cue maps
	AnalysisRevision = 1,
	-- seconds the VIP heads' switch between the ledge and the pit blends over: ClubRig's switch is a hard cut its heads
	-- ease across with time constant HEAD_EASE
	AlternateBlend = Kit.Detail.HEAD_EASE,
	-- the share of each HEAD_VIP_PERIOD the VIP heads sweep the VIP ledge (the rest the pit), as ClubRig's VIP heads do
	AlternateDuty = 0.5,
	-- the show adapter (studio/club/client/EclipseShow.luau): the scenes the core may pick per phrase, by their
	-- Show/ShowNames.SceneId field names (brief 41 items 14 to 16): every scene, so the core's scene rule (Show/SceneRules,
	-- answer 12) chooses among them by section and set. The adapter passes on the ones the core can play (EclipseShow's
	-- header) and warns once naming the rest
	Scenes = table.freeze({
		"Baseline",
		"Rest",
		"Nocturne",
		"Orbit",
		"Tidal",
		"Hypnosis",
		"Machine",
		"Hammer",
		"Fracture",
		"Convergence",
		"Void",
		"Bloom",
		"Ignition",
		"Supernova",
		"Afterglow",
		"Counterpoint",
		"Finale",
	}),
	-- each scene's fit for the scene rule's choice inside a phrase's set, by ShowNames.SceneId field name (Show/ScenePlan:
	-- a phrase scores -(2 (Energy - E)^2 + (Fluidity - F)^2), E the phrase's energy, F unmeasured and read as the
	-- planner's default): every scene's Energy and Fluidity (0..1) are the archive's presets.json feature centres and
	-- Rare its rarity, as studio/club/tests/show/scenerules.luau's FITS table has them, Baseline mid on both; each
	-- SceneSpec's rare reads its Rare. Drop phrases are rescaled per track onto the drop set's Energy range
	-- (Show/SceneRules, brief 41 answer 24), so a track's hardest drops take HAMMER (hard set) or BLOOM (club set)
	-- whatever its own level. Breaks and the other phrases read the phrase's absolute energy (answer 25): ECLIPSE's
	-- break phrases sit well above REST's centre, so REST is rare by design
	-- (docs/detail-notes/show-control/tools/scene_plan.py prints each track's plan)
	Fits = table.freeze({
		Baseline = table.freeze({ Energy = 0.5, Fluidity = 0.5, Rare = false }),
		Rest = table.freeze({ Energy = 0.08, Fluidity = 0.9, Rare = false }),
		Nocturne = table.freeze({ Energy = 0.18, Fluidity = 0.95, Rare = false }),
		Orbit = table.freeze({ Energy = 0.4, Fluidity = 0.95, Rare = false }),
		Tidal = table.freeze({ Energy = 0.5, Fluidity = 0.9, Rare = false }),
		Hypnosis = table.freeze({ Energy = 0.55, Fluidity = 0.65, Rare = false }),
		Machine = table.freeze({ Energy = 0.78, Fluidity = 0.25, Rare = false }),
		Hammer = table.freeze({ Energy = 0.9, Fluidity = 0.12, Rare = false }),
		Fracture = table.freeze({ Energy = 0.8, Fluidity = 0.3, Rare = false }),
		Convergence = table.freeze({ Energy = 0.65, Fluidity = 0.45, Rare = false }),
		Void = table.freeze({ Energy = 0.08, Fluidity = 0.7, Rare = false }),
		Bloom = table.freeze({ Energy = 0.92, Fluidity = 0.85, Rare = false }),
		Ignition = table.freeze({ Energy = 0.98, Fluidity = 0.35, Rare = false }),
		Supernova = table.freeze({ Energy = 1, Fluidity = 0.5, Rare = true }),
		Afterglow = table.freeze({ Energy = 0.35, Fluidity = 0.95, Rare = false }),
		Counterpoint = table.freeze({ Energy = 0.65, Fluidity = 0.7, Rare = false }),
		Finale = table.freeze({ Energy = 0.55, Fluidity = 0.8, Rare = false }),
	}),
	-- each scene's heads row, by ShowNames.SceneId field name: the catalogue's row (archive docs/12 and
	-- examples/presets.json "heads", with the preset's entry, exit and duration), each name a field name of its
	-- ShowNames table (Pattern, Grouping, Envelope, Transition); Floor is the catalogue's base and Envelope its
	-- intensity mode. ActiveShare is the catalogue's for Rest, Nocturne and Void, 1 elsewhere (answer 17).
	-- ECLIPSE's knobs, each row's reason above it: SpreadShare the share of the pit's half size the pattern spans;
	-- Groups the groups NeighborGroups, SpatialBanks and RadialSectors cut (the other groupings ignore it, 1 there);
	-- PulseEvery and PulseWidth the pulsing envelopes' subdivision and width in beats, HAMMER's unless the row sets its
	-- own (a whole beat is the densest pulse FLASH_CALM_RATE lets play as written at ECLIPSE's 120 to 151 bpm; the other
	-- envelopes ignore them). Extras: the family's shape (Show/SceneExtras), by Show/ShowNames.Extra field name, only
	-- the keys the row's own family declares, each at that family's default; a family with none has no Extras. The
	-- adapter makes each a Show/ShowTypes SceneSpec over the pit, its rare the scene's Fits Rare and, for a MirrorPairs
	-- grouping, HAMMER's mirror plane. studio/club/tests/show/eclipse_show.luau checks the rows against the catalogue's
	-- (studio/club/tests/show/fixtures/scenespecs.luau)
	Specs = table.freeze({
		-- three held beams resting in the pit's middle half: quiet, short of the rail
		Rest = table.freeze({
			Pattern = "Hold",
			Grouping = "All",
			PeriodBeats = 64,
			Envelope = "Steady",
			Floor = 0.12,
			Peak = 0.2,
			ActiveShare = 0.25,
			Entry = "Crossfade",
			Exit = "Crossfade",
			DurationBeats = 32,
			SpreadShare = 0.5,
			Groups = 1,
			PulseEvery = SHOW_HAMMER.Every,
			PulseWidth = SHOW_HAMMER.Width,
		}),
		-- five sparse arcs, wide enough to read as drift across the floor
		Nocturne = table.freeze({
			Pattern = "DriftingArcs",
			Grouping = "Distributed",
			PeriodBeats = 64,
			Envelope = "Steady",
			Floor = 0.1,
			Peak = 0.25,
			ActiveShare = 0.4,
			Entry = "Crossfade",
			Exit = "Morph",
			DurationBeats = 32,
			SpreadShare = 0.7,
			Groups = 1,
			PulseEvery = SHOW_HAMMER.Every,
			PulseWidth = SHOW_HAMMER.Width,
		}),
		-- ORBIT's own circle, period, radius and levels
		Orbit = table.freeze({
			Pattern = "Orbit",
			Grouping = "Distributed",
			PeriodBeats = SHOW_ORBIT.PeriodBeats,
			Envelope = "Breathing",
			Floor = SHOW_ORBIT.Floor,
			Peak = SHOW_ORBIT.Peak,
			ActiveShare = 1,
			Entry = "Morph",
			Exit = "Morph",
			DurationBeats = 32,
			SpreadShare = SHOW_ORBIT.RadiusShare,
			Groups = 1,
			PulseEvery = SHOW_HAMMER.Every,
			PulseWidth = SHOW_HAMMER.Width,
		}),
		-- a broad wave over almost the whole pit, its two banks the pit's halves along its length (6 and 6)
		Tidal = table.freeze({
			Pattern = "Tidal",
			Grouping = "SpatialBanks",
			PeriodBeats = 32,
			Envelope = "Breathing",
			Floor = 0.35,
			Peak = 0.6,
			ActiveShare = 1,
			Entry = "Morph",
			Exit = "Collapse",
			DurationBeats = 32,
			SpreadShare = 0.85,
			Groups = 2,
			PulseEvery = SHOW_HAMMER.Every,
			PulseWidth = SHOW_HAMMER.Width,
			Extras = SHOW_SHAPES.Tide,
		}),
		-- four banks of 3 along the pit's length, neighbours swinging against each other; a soft half-beat pulse
		Hypnosis = table.freeze({
			Pattern = "Pendulum",
			Grouping = "SpatialBanks",
			PeriodBeats = 16,
			Envelope = "SoftPulse",
			Floor = 0.3,
			Peak = 0.55,
			ActiveShare = 1,
			Entry = "Morph",
			Exit = "Crossfade",
			DurationBeats = 32,
			SpreadShare = 0.6,
			Groups = 4,
			PulseWidth = 0.5,
			PulseEvery = SHOW_HAMMER.Every,
			Extras = table.freeze({ PendulumSlotLag = 1 / 4 }),
		}),
		-- HAMMER's reach, so the two mirror scenes match; a half-beat stab between the moves
		Machine = table.freeze({
			Pattern = "MechanicalMarch",
			Grouping = "MirrorPairs",
			PeriodBeats = 8,
			Envelope = "Alternating",
			Floor = 0.12,
			Peak = 0.75,
			ActiveShare = 1,
			Entry = "DarkTravel",
			Exit = "Freeze",
			DurationBeats = 32,
			SpreadShare = SHOW_HAMMER.SpreadShare,
			Groups = 1,
			PulseWidth = 0.5,
			PulseEvery = SHOW_HAMMER.Every,
			Extras = table.freeze({ MarchShiftShare = 0.35 }),
		}),
		-- HAMMER's own hold, fan, levels and pulse
		Hammer = table.freeze({
			Pattern = "HoldFan",
			Grouping = "MirrorPairs",
			PeriodBeats = SHOW_HAMMER.HoldBeats,
			Envelope = "PairedPulse",
			Floor = SHOW_HAMMER.Floor,
			Peak = SHOW_HAMMER.Peak,
			ActiveShare = 1,
			Entry = "DarkTravel",
			Exit = "Morph",
			DurationBeats = 32,
			SpreadShare = SHOW_HAMMER.SpreadShare,
			Groups = 1,
			PulseEvery = SHOW_HAMMER.Every,
			PulseWidth = SHOW_HAMMER.Width,
		}),
		-- four shards of 3 round the pit (pairs would read as HAMMER), a wide broken fan
		Fracture = table.freeze({
			Pattern = "HoldFan",
			Grouping = "NeighborGroups",
			PeriodBeats = 8,
			Envelope = "EventPulse",
			Floor = 0.1,
			Peak = 0.8,
			ActiveShare = 1,
			Entry = "Crossfade",
			Exit = "Crossfade",
			DurationBeats = 32,
			SpreadShare = 0.9,
			Groups = 4,
			PulseEvery = SHOW_HAMMER.Every,
			PulseWidth = SHOW_HAMMER.Width,
		}),
		-- the widest start whose spiral the heads follow at 151 bpm unlowered (0.4 is lowered)
		Convergence = table.freeze({
			Pattern = "ConvergingSpiral",
			Grouping = "Distributed",
			PeriodBeats = 16,
			Envelope = "Rising",
			Floor = 0.2,
			Peak = 0.75,
			ActiveShare = 1,
			Entry = "Collapse",
			Exit = "DarkTravel",
			DurationBeats = 32,
			SpreadShare = 0.35,
			Groups = 1,
			PulseEvery = SHOW_HAMMER.Every,
			PulseWidth = SHOW_HAMMER.Width,
			Extras = table.freeze({ SpiralFloorShare = 0.3, SpiralRadialBudget = 0.5, SpiralRotation = 1 }),
		}),
		-- two near-dark beams held close to the pit's centre
		Void = table.freeze({
			Pattern = "Hold",
			Grouping = "All",
			PeriodBeats = 16,
			Envelope = "Steady",
			Floor = 0,
			Peak = 0.06,
			ActiveShare = 0.1,
			Entry = "LayerRemoval",
			Exit = "BlackoutReveal",
			DurationBeats = 8,
			SpreadShare = 0.3,
			Groups = 1,
			PulseEvery = SHOW_HAMMER.Every,
			PulseWidth = SHOW_HAMMER.Width,
		}),
		-- four sectors of 3, the crown opening almost to the rim; a soft half-beat pulse
		Bloom = table.freeze({
			Pattern = "BreathingCrown",
			Grouping = "RadialSectors",
			PeriodBeats = 16,
			Envelope = "SoftPulse",
			Floor = 0.65,
			Peak = 0.95,
			ActiveShare = 1,
			Entry = "Expansion",
			Exit = "Morph",
			DurationBeats = 32,
			SpreadShare = 0.95,
			Groups = 4,
			PulseWidth = 0.5,
			PulseEvery = SHOW_HAMMER.Every,
			Extras = SHOW_SHAPES.Crown,
		}),
		-- the widest fan every rim head's beam still lands on the pit floor within Throw (0.95 meets no floor), every
		-- head thrown out on the drop; a quarter-beat decay, sharp on each beat
		Ignition = table.freeze({
			Pattern = "HoldFan",
			Grouping = "All",
			PeriodBeats = 4,
			Envelope = "Impact",
			Floor = 0.3,
			Peak = 1,
			ActiveShare = 1,
			Entry = "BlackoutReveal",
			Exit = "Crossfade",
			DurationBeats = 4,
			SpreadShare = 0.9,
			Groups = 1,
			PulseWidth = 0.25,
			PulseEvery = SHOW_HAMMER.Every,
		}),
		-- the widest crown every rim head's beam still lands on the pit floor within Throw as it turns (0.9 meets no
		-- floor), over four sectors of 3; a longer decay than IGNITION's, bright between hits
		Supernova = table.freeze({
			Pattern = "RadialCrown",
			Grouping = "RadialSectors",
			PeriodBeats = 4,
			Envelope = "Impact",
			Floor = 0.65,
			Peak = 1,
			ActiveShare = 1,
			Entry = "BlackoutReveal",
			Exit = "LayerRemoval",
			DurationBeats = 8,
			SpreadShare = 0.85,
			Groups = 4,
			PulseWidth = 0.35,
			PulseEvery = SHOW_HAMMER.Every,
			Extras = table.freeze({ RadialRotation = 1 / 32 }),
		}),
		-- TIDAL's wave, narrower, settling after the peak
		Afterglow = table.freeze({
			Pattern = "Tidal",
			Grouping = "Distributed",
			PeriodBeats = 32,
			Envelope = "Steady",
			Floor = 0.25,
			Peak = 0.45,
			ActiveShare = 1,
			Entry = "Morph",
			Exit = "Crossfade",
			DurationBeats = 32,
			SpreadShare = 0.7,
			Groups = 1,
			PulseEvery = SHOW_HAMMER.Every,
			PulseWidth = SHOW_HAMMER.Width,
			Extras = SHOW_SHAPES.Tide,
		}),
		-- wider than ORBIT's circle so the two orbit scenes read apart (0.85 is lowered on half the heads)
		Counterpoint = table.freeze({
			Pattern = "Orbit",
			Grouping = "Distributed",
			PeriodBeats = 32,
			Envelope = "Steady",
			Floor = 0.25,
			Peak = 0.6,
			ActiveShare = 1,
			Entry = "Crossfade",
			Exit = "Crossfade",
			DurationBeats = 32,
			SpreadShare = 0.8,
			Groups = 1,
			PulseEvery = SHOW_HAMMER.Every,
			PulseWidth = SHOW_HAMMER.Width,
		}),
		-- BLOOM's four sectors, a little narrower, under the falling light
		Finale = table.freeze({
			Pattern = "BreathingCrown",
			Grouping = "RadialSectors",
			PeriodBeats = 32,
			Envelope = "Falling",
			Floor = 0.2,
			Peak = 0.8,
			ActiveShare = 1,
			Entry = "Expansion",
			Exit = "LayerRemoval",
			DurationBeats = 32,
			SpreadShare = 0.9,
			Groups = 4,
			PulseEvery = SHOW_HAMMER.Every,
			PulseWidth = SHOW_HAMMER.Width,
			Extras = SHOW_SHAPES.Crown,
		}),
	}),
	-- each cue boundary's transition window in beats (Show/Transitions; the core clips it to half the shorter
	-- neighbouring cue, so IGNITION's 4 beats keep 2 either side): half the rave's bar, so each change stays on the
	-- bar's grid and a dark_travel move has time to cross in the dark, where a longer window would blur the club's
	-- tight changes
	TransitionBeats = Kit.ClubLife.Rave.BarBeats / 2,
	-- ORBIT's and HAMMER's own parameters (SHOW_ORBIT and SHOW_HAMMER above), the core's for either scene without a
	-- spec; with Specs.Orbit and Specs.Hammer (as now) each plays its spec row, and every MirrorPairs spec takes its
	-- plane's tolerances from Hammer
	Orbit = SHOW_ORBIT,
	Hammer = SHOW_HAMMER,
	-- the per-phrase planner's policy (the archive's planner.py reference values): at most RareBudget rare scenes per
	-- track, no scene more than MaxRepeat phrases running, RepetitionPenalty off a phrase's score for repeating the
	-- scene before it; PresetRevision identifies the scene values above in a score, one more on each change to them
	Planner = table.freeze({ RareBudget = 1, MaxRepeat = 2, RepetitionPenalty = 0.15, PresetRevision = 3 }),
	-- the share of the heads' rate caps the core moves at under the player's reduce motion
	CalmShare = 0.25,
	-- every intensity the core asks for is at most this
	HardMax = 1,
	-- the shadow run (studio/club/client/EclipseShadow.client.luau, brief 41 item 12): on, the core runs on each
	-- client beside today's rig, writes nothing and prints a summary line every ShadowLogGap seconds; the shadow
	-- stands down while Heads is on, the heads then running on the core itself
	Shadow = true,
	ShadowLogGap = 10,
	-- the heads through the show core (brief 41 item 13; RaveRig wires studio/club/client/RaveShow.luau): true hands
	-- the heads' aim and levels to the show core through RaveRig; false is today's code at once
	Heads = true,
	-- the heads' cue list from a logged track's analysis under Heads (brief 41 answer 9; studio/club/client/
	-- RaveShow.luau's trackCues maps these onto Show/TrackCues' CueParams): the heads' drops, breaks, builds and
	-- bursts, while every other fixture keeps the Kit cue map
	Cues = table.freeze({
		-- energy share a drop may sit under the track's highest drop and still be a peak (the cue maps' peak margin)
		PeakMargin = 0.02,
		-- the most peak drops a track has: the cue maps' own peak count
		PeakMax = Kit.ClubLife.CuePeaks,
		-- energy share a burst's rise inside a drop reaches at least (the cue-map picker's step on the energy scale)
		BurstRise = 0.095,
		-- seconds each side of a sample a burst's rise compares (the cue-map picker's step windows)
		BurstWindow = 2.6,
		-- seconds a burst keeps from its drop's start and from the previous burst: the cue reader's peak window
		BurstGap = Kit.ClubLife.Client.CuePeakWindow,
	}),
	-- the player attribute that forces the heads' scene (brief 41 item 16, for the look round): set on the LocalPlayer
	-- to a Show/ShowNames.SceneId value, the heads run that scene alone on every track, within the heads' limits and the
	-- comfort filter; unset, the per-phrase plan. RaveRigCones reads it (studio/club/client/RaveRigCones.luau) and passes
	-- it to RaveShow as deps.forced
	ForceScene = "ShowScene",
	-- BASELINE's rate check (Show/BaselineScan's limitSpread): false keeps today's spread exactly, and ClubRig's caps
	-- carry the path; the user is deciding
	LimitSpread = false,
	-- each room family's switch (brief 41 item 20, answer 27): true runs the family on the show's scenes, from its
	-- scene's room row below in every scene but BASELINE (answer 19: today's room); false hands it back to today's code
	-- at once. Under the player's reduce motion every family keeps today's code. Lasers: both laser units' beams
	-- (studio/club/client/RoomLights.luau); Loop: the halo's two glow lines and the corona (glow parts and lights); the
	-- heads' scene plan picks the scene, so both need Heads on. Haze: the haze and mist; the venue session feeds RoomHaze
	-- (studio/club/client/RoomHaze.luau) its RoomShow each frame (RigClub builds it and fills it through
	-- VenueStep.haze), and ClubRig shows bus.haze (ClubRigHaze). Blasts: the CO2 jets and confetti (RoomBlasts, wired by
	-- ClubBlastsWire), from the session's blastsSource() (its compiled rooms' events, its heads' scenes and the room
	-- flash guard). Strobes (bus.strobe, ClubRigLook), Wash (bus.wash, ClubRigLook), LedWalls (bus.led's LED wall and
	-- console LED face, ClubRigLed.walls), Glass (the north glass lines, ClubRigLed.glass), Leak (the door leak,
	-- ClubRigLed.leak) and Vip (the VIP dance inlay, ClubRigInlay): the venue session writes them each frame from the
	-- scene's room row (RoomStrobe, RoomWash, RoomLed and RoomVip in studio/club/client)
	Families = table.freeze({
		Lasers = true,
		Loop = true,
		Haze = true,
		Blasts = true,
		Strobes = true,
		Wash = true,
		LedWalls = true,
		Glass = true,
		Leak = true,
		Vip = true,
	}),
	-- each scene's room rows by Show/ShowNames.SceneId field name, from the archive's catalogue (docs/12; b3's
	-- studio/club/tests/show/fixtures/roomspecs.luau, as docs/detail-notes/show-control/tools/room_specs.py reads it),
	-- the archive's strings (Show/RoomNames' values): laser and arch the lasers' and the loop's rows; atmosphere a
	-- Show/RoomTypes.AtmosphereRow, its preset a Show/RoomNames.AtmospherePreset value, its multiplier the density on
	-- the venue's calibration (Atmosphere below), responseSeconds its response target; events when each event family
	-- may fire (brief 41 items 19 and 20), as Show/RoomNames EventPermission values (never, a selected peak only, or
	-- every event peak). BASELINE has none: its phrases keep today's room, haze and blasts (brief 41 answer 19)
	Rooms = table.freeze({
		Rest = table.freeze({
			laser = table.freeze({
				look = "negative_space",
				relationship = "identical",
				periodBeats = 64,
				activeShare = 0,
			}),
			arch = table.freeze({ field = "breathing_halo", intensity = 0.15, periodBeats = 64 }),
			atmosphere = table.freeze({ preset = "clear", multiplier = 0.5, responseSeconds = 8 }),
			events = table.freeze({ jets = "off", confetti = "off", sparks = "off" }),
		}),
		Nocturne = table.freeze({
			laser = table.freeze({
				look = "negative_space",
				relationship = "independent",
				periodBeats = 64,
				activeShare = 0.08,
			}),
			arch = table.freeze({ field = "lunar_drift", intensity = 0.22, periodBeats = 64 }),
			atmosphere = table.freeze({ preset = "velvet", multiplier = 0.8, responseSeconds = 12 }),
			events = table.freeze({ jets = "off", confetti = "off", sparks = "off" }),
		}),
		Orbit = table.freeze({
			laser = table.freeze({
				look = "curtain",
				relationship = "counterphase",
				periodBeats = 32,
				activeShare = 0.25,
			}),
			arch = table.freeze({ field = "counter_rotation", intensity = 0.4, periodBeats = 32 }),
			atmosphere = table.freeze({ preset = "veil", multiplier = 0.95, responseSeconds = 8 }),
			events = table.freeze({ jets = "off", confetti = "off", sparks = "off" }),
		}),
		Tidal = table.freeze({
			laser = table.freeze({
				look = "pendulum",
				relationship = "counterphase",
				periodBeats = 32,
				activeShare = 0.3,
			}),
			arch = table.freeze({ field = "aurora", intensity = 0.45, periodBeats = 32 }),
			atmosphere = table.freeze({ preset = "velvet", multiplier = 1, responseSeconds = 10 }),
			events = table.freeze({ jets = "off", confetti = "off", sparks = "off" }),
		}),
		Hypnosis = table.freeze({
			laser = table.freeze({
				look = "counter_sweep",
				relationship = "counterphase",
				periodBeats = 16,
				activeShare = 0.35,
			}),
			arch = table.freeze({ field = "counter_rotation", intensity = 0.4, periodBeats = 16 }),
			atmosphere = table.freeze({ preset = "veil", multiplier = 0.95, responseSeconds = 8 }),
			events = table.freeze({ jets = "off", confetti = "off", sparks = "off" }),
		}),
		Machine = table.freeze({
			laser = table.freeze({ look = "lattice", relationship = "inverted", periodBeats = 8, activeShare = 0.45 }),
			arch = table.freeze({ field = "clockwork", intensity = 0.55, periodBeats = 8 }),
			atmosphere = table.freeze({ preset = "veil", multiplier = 1, responseSeconds = 6 }),
			events = table.freeze({ jets = "off", confetti = "off", sparks = "off" }),
		}),
		Hammer = table.freeze({
			laser = table.freeze({
				look = "scissors",
				relationship = "counterphase",
				periodBeats = 8,
				activeShare = 0.4,
			}),
			arch = table.freeze({ field = "alternate", intensity = 0.6, periodBeats = 8 }),
			atmosphere = table.freeze({ preset = "veil", multiplier = 1, responseSeconds = 6 }),
			events = table.freeze({ jets = "off", confetti = "off", sparks = "off" }),
		}),
		Fracture = table.freeze({
			laser = table.freeze({
				look = "fragmented_chase",
				relationship = "independent",
				periodBeats = 8,
				activeShare = 0.35,
			}),
			arch = table.freeze({ field = "broken_orbit", intensity = 0.5, periodBeats = 8 }),
			atmosphere = table.freeze({ preset = "pulse_clouds", multiplier = 0.95, responseSeconds = 7 }),
			events = table.freeze({ jets = "off", confetti = "off", sparks = "off" }),
		}),
		Convergence = table.freeze({
			laser = table.freeze({
				look = "progressive_stack",
				relationship = "mirrored",
				periodBeats = 16,
				activeShare = 0.5,
			}),
			arch = table.freeze({ field = "barfill", intensity = 0.65, periodBeats = 16 }),
			atmosphere = table.freeze({ preset = "pressure", multiplier = 1.15, responseSeconds = 10 }),
			events = table.freeze({ jets = "off", confetti = "off", sparks = "off" }),
		}),
		Void = table.freeze({
			laser = table.freeze({
				look = "negative_space",
				relationship = "identical",
				periodBeats = 16,
				activeShare = 0.05,
			}),
			arch = table.freeze({ field = "eclipse", intensity = 0.08, periodBeats = 16 }),
			atmosphere = table.freeze({ preset = "residual", multiplier = 1, responseSeconds = 12 }),
			events = table.freeze({ jets = "off", confetti = "off", sparks = "off" }),
		}),
		Bloom = table.freeze({
			laser = table.freeze({
				look = "collapse_bloom",
				relationship = "mirrored",
				periodBeats = 16,
				activeShare = 0.6,
			}),
			arch = table.freeze({ field = "radial_ripple", intensity = 0.8, periodBeats = 16 }),
			atmosphere = table.freeze({ preset = "veil", multiplier = 1.1, responseSeconds = 8 }),
			events = table.freeze({ jets = "off", confetti = "off", sparks = "off" }),
		}),
		Ignition = table.freeze({
			laser = table.freeze({ look = "fan", relationship = "mirrored", periodBeats = 4, activeShare = 0.65 }),
			arch = table.freeze({ field = "concentric_impact", intensity = 0.9, periodBeats = 4 }),
			atmosphere = table.freeze({ preset = "impact_plume", multiplier = 1.1, responseSeconds = 6 }),
			events = table.freeze({ jets = "selected_peak", confetti = "off", sparks = "off" }),
		}),
		Supernova = table.freeze({
			laser = table.freeze({ look = "tunnel", relationship = "mirrored", periodBeats = 8, activeShare = 0.75 }),
			arch = table.freeze({ field = "concentric_impact", intensity = 1, periodBeats = 4 }),
			atmosphere = table.freeze({ preset = "impact_plume", multiplier = 1.15, responseSeconds = 8 }),
			events = table.freeze({ jets = "selected_peak", confetti = "event_peak", sparks = "selected_peak" }),
		}),
		Afterglow = table.freeze({
			laser = table.freeze({
				look = "curtain",
				relationship = "independent",
				periodBeats = 32,
				activeShare = 0.15,
			}),
			arch = table.freeze({ field = "falling_embers", intensity = 0.35, periodBeats = 32 }),
			atmosphere = table.freeze({ preset = "residual", multiplier = 0.9, responseSeconds = 12 }),
			events = table.freeze({ jets = "off", confetti = "off", sparks = "off" }),
		}),
		Counterpoint = table.freeze({
			laser = table.freeze({
				look = "rhythmic_gate",
				relationship = "independent",
				periodBeats = 8,
				activeShare = 0.3,
			}),
			arch = table.freeze({ field = "phase_lock", intensity = 0.4, periodBeats = 32 }),
			atmosphere = table.freeze({ preset = "veil", multiplier = 0.95, responseSeconds = 8 }),
			events = table.freeze({ jets = "off", confetti = "off", sparks = "off" }),
		}),
		Finale = table.freeze({
			laser = table.freeze({
				look = "progressive_stack",
				relationship = "mirrored",
				periodBeats = 32,
				activeShare = 0.35,
			}),
			arch = table.freeze({ field = "hold_release", intensity = 0.5, periodBeats = 32 }),
			atmosphere = table.freeze({ preset = "fade_out", multiplier = 0.7, responseSeconds = 14 }),
			events = table.freeze({ jets = "off", confetti = "off", sparks = "off" }),
		}),
	}),
	-- the lasers' tuning for Show/Lasers (Show/RoomTypes.LaserParams gives each field and its range): ECLIPSE's first
	-- values for the look round, the generator's reference ones; calmShare the heads' CalmShare; each look's beam width
	-- scale 1 (the level's own width)
	Lasers = table.freeze({
		fadeBeats = 2,
		floor = 0.2,
		peak = 0.9,
		spreadShare = 0.5,
		curtainSpread = 0.1,
		scanAmplitude = 0.3,
		driftAmplitude = 0.1,
		baseTilt = 0.2,
		tiltAmplitude = 0.3,
		fanClosing = 0.5,
		latticeCrossing = 0.3,
		tunnelRadius = 0.3,
		tunnelCenterY = 0.5,
		gateStepBeats = 1,
		gateWidthBeats = 0.5,
		stabAttackBeats = 0.25,
		stabDecayBeats = 1,
		heartbeatSpacingBeats = 0.5,
		chaseGroupSize = 2,
		stackEdge = 0.25,
		bloomStartShare = 0.1,
		bloomEndShare = 0.6,
		calmShare = 0.25,
		onsetPriority = 1,
		widths = table.freeze({
			negative_space = 1,
			curtain = 1,
			pendulum = 1,
			counter_sweep = 1,
			lattice = 1,
			scissors = 1,
			fragmented_chase = 1,
			progressive_stack = 1,
			collapse_bloom = 1,
			fan = 1,
			tunnel = 1,
			rhythmic_gate = 1,
		}),
	}),
	-- the loop's tuning for Show/ArchFields (Show/RoomTypes.ArchParams gives each field and its range): ECLIPSE's first
	-- values for the look round, the generator's reference ones; floor the halo's idle glow (HALO_GLOW_MIN) and
	-- calmShare the heads' CalmShare
	Arch = table.freeze({
		floor = Kit.Detail.HALO_GLOW_MIN,
		accentShare = 0.7,
		fadeBeats = 2,
		calmShare = 0.25,
		strobe = true,
		strobeBeats = 0.25,
		lobeWidth = 0.08,
		cometTrail = 0.1,
		driftWidth = 0.2,
		driftContrast = 0.4,
		auroraLobes = 3,
		auroraWidth = 0.15,
		auroraSpread = 0.5,
		clockworkSteps = 8,
		clockworkGlide = 0.25,
		clockworkStrobe = true,
		alternateEvery = 1,
		alternateWidth = 0.5,
		alternateFlashes = true,
		gapShare = 0.3,
		gapEvery = 8,
		barfillEdge = 0.1,
		eclipseWidth = 0.05,
		eclipseDrift = 0.1,
		rippleSpeed = 1,
		rippleWidth = 0.1,
		impactPeriods = 1,
		impactDelay = 0.5,
		impactDecay = 0.5,
		sparkleDensity = 0.3,
		emberEvery = 4,
		emberStagger = 0.5,
		emberAttack = 0.1,
		emberDecay = 1,
		holdAnchor = 8,
		holdBeats = 4,
		washAccentEnergy = 0.7,
	}),
	-- the flash limit (Show/FlashGuard, brief 55 items 6 and 7; RoomSettings reads it): each laser emitter and each
	-- lamp flashes at most MaxRate times a second on its own, with no room-wide count, and each family's gate accepts a
	-- frame within Tolerance seconds of an accepted onset: a quarter of one emitter's gap (1 / MaxRate, under half of
	-- it), so a gate never reaches into a neighbouring flash
	Flash = table.freeze({
		MaxRate = Kit.Detail.FLASH_CAP_RATE,
		CalmRate = Kit.Detail.FLASH_CALM_RATE, -- comfort's rate under reduce motion, and the fades' and beats' floor
		Tolerance = 1 / (4 * Kit.Detail.FLASH_CAP_RATE),
		-- seconds a venue lamp's single flash stays lit at runtime (brief 76 items 8 and 18). A fire the coordinated
		-- layer holds (BURST's hit, a strobe's bar-line fire) stays lit for as long as the layer holds it (ClubRigLook and
		-- StadiumStrobes heldFire, brief 85), which may outlast one emitter's gap; flash starts stay capped at MaxRate
		OnSeconds = 0.025,
	}),
	-- the room's semantic stream (Show/Semantic, studio/club/client/EclipseRoom.luau): the energy change that makes an
	-- energy event, and the seconds a semantic event may fire late, read from Kit.ClubLife.ShowBeat (the one source b4's
	-- beat consumers take too), so the room and the shake, DJs and dancers bucket a track alike
	Semantic = table.freeze({
		EnergyStep = Kit.ClubLife.ShowBeat.EnergyStep,
		MaxLate = Kit.ClubLife.ShowBeat.MaxLate,
	}),
	-- the room's special-effect events (Show/RoomEvents, studio/club/client/EclipseRoom.luau), per event family by
	-- Show/RoomNames.EventFamily field name: Cooldown seconds between two of its bursts, at most Cap a track, the
	-- Sequences (Show/RoomNames.EventSequence values) a burst may step its emitters in, Stagger seconds between steps,
	-- MinIntensity the burst's intensity on a peak of no energy, MaxLate the seconds a burst may still fire late, Flash
	-- whether its bursts are flashes the room guard ranks (the jets: answer 20's last tier), Priority its onsets'
	-- priority. Each burst lasts its renderer's own length (ClubBlastsConfig's Seconds). b3's room tests' family values
	-- (studio/club/tests/show/roomshow.luau familyParams), for the look round. Sparks have no emitter in ECLIPSE: their
	-- values only complete the families RoomEvents needs
	Events = table.freeze({
		Jets = table.freeze({
			Cooldown = 4,
			Cap = 8,
			Sequences = table.freeze({ "left_right", "mirrored", "all_at_once" }),
			Stagger = 0.1,
			MinIntensity = 0.5,
			MaxLate = 0.25,
			Flash = true,
			Priority = 1,
		}),
		Confetti = table.freeze({
			Cooldown = 4,
			Cap = 8,
			Sequences = table.freeze({ "all_at_once" }),
			Stagger = 0.1,
			MinIntensity = 0.5,
			MaxLate = 0.25,
			Flash = false,
			Priority = 0,
		}),
		Sparks = table.freeze({
			Cooldown = 4,
			Cap = 8,
			Sequences = table.freeze({ "all_at_once" }),
			Stagger = 0.1,
			MinIntensity = 0.5,
			MaxLate = 0.25,
			Flash = false,
			Priority = 0,
		}),
	}),
	-- the lasers at Club on the room generators (LaserAims: Rave and Event take their level's values): the club
	-- show's own beam transparency, brightness and width times the built one, and its sweep either way of the aim. Brief
	-- 76 item 9 (the user: "Brighter, snappier, a touch thicker"): more solid and brighter than the built beam and a touch
	-- thicker, under Rave.Levels'; starting values for the Play look check. The stadium reads these too (its beams also
	-- take its Beams' LaserBrightness, already the Beam's documented top)
	RoomClub = table.freeze({
		LaserT = Kit.Detail.LASER_T / 2,
		LaserBrightness = 1.5,
		LaserWidth = 1.2,
		SweepScale = 1,
	}),
	-- the atmosphere's calibration for ECLIPSE (Show/Atmosphere's AtmosphereParams, studio/club/client/RoomHaze.luau):
	-- a density of 1 is today's haze (Rave.Haze's Density of the pit's build rate, Base of it in the pit and the rest
	-- in the field), so a preset's Target 1 at multiplier 1 is today's look.
	Atmosphere = table.freeze({
		-- per preset (a RoomNames.AtmospherePreset value): Target the density it settles on, Drift its patch phase in
		-- cycles a second, Lift the burst's lift it holds (0..1, ClubRig's burst opening), MistShare the white mist's
		-- share of Rave.Haze.MistShare; SourceScale (absent: 1) the share of the steady source it feeds
		Presets = table.freeze({
			clear = table.freeze({ Target = 0.4, Drift = 0.01, Lift = 0, MistShare = 0.6 }),
			velvet = table.freeze({ Target = 1, Drift = 0.005, Lift = 0, MistShare = 1 }),
			veil = table.freeze({ Target = 1, Drift = 0.02, Lift = 0.1, MistShare = 1 }),
			pressure = table.freeze({ Target = 1.2, Drift = 0.02, Lift = 0.2, MistShare = 1 }),
			pulse_clouds = table.freeze({ Target = 1, Drift = 0.04, Lift = 0.2, MistShare = 1 }),
			residual = table.freeze({ Target = 0.8, Drift = 0.005, Lift = 0, MistShare = 0.8 }),
			impact_plume = table.freeze({ Target = 1.2, Drift = 0.04, Lift = 0.4, MistShare = 1 }),
			fade_out = table.freeze({ Target = 0.6, Drift = 0.005, Lift = 0, MistShare = 0.6 }),
		}),
		SourceCap = 2, -- the most source any preset feeds, density a second
		InitialDensity = 1, -- the density at song time 0: today's haze fills the room as a set starts
		BaselineResponseSeconds = 12, -- the decay outside every scene (BASELINE, a gap)
		FadeSteps = 8, -- fade_out's constant-source steps
		TransitionSeconds = 2, -- the seconds lift and mist cross over between two scenes
		NoiseInterval = 4, -- the patch noise's knot spacing, seconds
		NoiseDepth = 0.2, -- the patch noise's depth, cycles
		-- the puffs: Share the chance an eligible pulse_clouds bar start puffs, at most MaxPerSong a track, Cooldown
		-- seconds apart, each fired at most MaxLate seconds late and lifting the haze over Duration seconds; Pulse and
		-- Impact the intensities of a pulse cloud's and an impact plume's puff. A puff at least PeakPuff intense blows
		-- the machines' peak puff (Rave.Haze.PeakBurst times Burst), a weaker one the plain Burst. Emitter the one id
		-- every haze machine puffs as (they puff together, as today)
		Puffs = table.freeze({
			Enabled = true,
			Share = 0.5,
			MaxPerSong = 8,
			Cooldown = 8,
			MaxLate = 0.25,
			Duration = 2,
			Pulse = 0.5,
			Impact = 1,
			PeakPuff = 0.75,
			Emitter = "HazeMachines",
		}),
	}),
})
for scene, rows in Kit.ClubLife.Show.Rooms do
	local row, what = rows.atmosphere, "Kit.ClubLife.Show.Rooms." .. scene
	assert(Kit.ClubLife.Show.Atmosphere.Presets[row.preset] ~= nil, what .. ": no preset")
	assert(row.multiplier > 0 and row.responseSeconds > 0, what .. ": not positive")
end
for name, energy in Kit.ClubLife.Show.Energy do
	assert(energy >= 0 and energy <= 1, "Kit.ClubLife.Show.Energy." .. name .. ": not 0..1")
end
assert(Kit.ClubLife.Show.Energy.Peak > Kit.ClubLife.Show.Energy.Drop, "Kit.ClubLife.Show.Energy.Peak: not over Drop")
-- the switches for the clients (ClubLife publishes Client's entries as ReplicatedStorage.ClubLife attributes)
Kit.ClubLife.Client.ShowBeatShake = Kit.ClubLife.ShowBeat.Shake
Kit.ClubLife.Client.ShowBeatDjs = Kit.ClubLife.ShowBeat.Djs
Kit.ClubLife.Client.ShowBeatDancers = Kit.ClubLife.ShowBeat.Dancers
Kit.ClubLife.Client.ShowBeatNpcs = Kit.ClubLife.ShowBeat.Npcs
-- the semantic params for the clients' sources (ClubBeatPlace)
Kit.ClubLife.Client.ShowBeatEnergyStep = Kit.ClubLife.ShowBeat.EnergyStep
Kit.ClubLife.Client.ShowBeatMaxLate = Kit.ClubLife.ShowBeat.MaxLate
-- The show venues (brief 41 item 21, docs/detail-notes/show-control/venues.md section 1): every venue the show rig runs
-- in, by venue id (lower case, stable for the venue's life). Each entry's fields, whose meanings venues.md section 1
-- gives: Id, Zone, Lists, Manifest (optional while the venue is dormant), Plan (optional), Room (optional), Show, Rave
-- (optional), Beat, Crowd (optional), Djs (optional) and Rig (the laser rig's data, brief 51; its fields above
-- STADIUM_RIG). Crowd's and Djs' own fields are the ones listed below; a
-- venue without Crowd runs no crowd, and one without Djs runs no DJs. ECLIPSE's Show, Rave and Beat are the tables
-- Kit.ClubLife.Show, Kit.ClubLife.Rave and Kit.ClubLife.ShowBeat (one table, two names), so every reader of those
-- keeps working. Each venue's id is written here once, its single definition in Kit: Kit can't require
-- studio/club/client/VenueNames.luau, and the venues test (studio/club/tests/show/venues.luau) checks that
-- VenueNames.Default is ECLIPSE's key. No Build constructor reads this table.
-- The server crowd's fields (brief 41 item 21, brief 42 answer 39 item 8, b4's venue crowd fields):
--   Names    -- every crowd venue's own instance and attribute names: Crowd (the Workspace folder of its bodies), Event
--            -- (its event folder in ServerStorage with its event and count attributes), InVenue (the LocalPlayer
--            -- attribute true inside it). Its client values' Configuration in ReplicatedStorage is
--            -- ClubNames.Inst.ClubLife for ECLIPSE (the name every client reads; Kit can't require ClubNames), Config
--            -- for any other venue
--   Crowd    -- Runner (true: the venue's crowd follows its level, Kit.ShowCrowd's Level_<id>, through a VenueCrowd
--            -- runner; false: ECLIPSE's fixed cast at every level), Counts { Low, Night, Full } (the dancers at each
--            -- level; Off is none), ArriveRate and LeaveRate (dancers a second through its entrances and exits), Looks
--            -- (its look data module's name, a ClubLifeNames.Looks entry: the dancers wear its CROWD_LOOKS),
--            -- StartDancing (the share dancing at start), Shake { Club, Pit, Rim } (the camera shake's strengths and
--            -- falloff)
--   Djs      -- Count (the booth's DJs in the event), Rotation { Kind (ShowVenueRotation), Every (phrases, or
--            -- ShowVenueRotation.Track) }, DropMove (the hype DJs' move on each drop, one of Kit.ClubLife.Dances),
--            -- Runner (true: a VenueDjs runner for the set kind; false: ECLIPSE's B2B), and for the set kind
--            -- Cast { Headliner, Hype } (look names in its Crowd.Looks module's DJ_LOOKS), Run { least, most } (the
--            -- tracks the group plays at one set before it walks to the next, drawn each time; the side its walk passes
--            -- is the plan's, Geometry's Walk.Via) and DjRotation's walk: Lane and Step (the lane's offset from the
--            -- stands' radius, negative toward the centre, and the longest step, studs), or LaneShare and StepShare, the
--            -- rule that derives the two from the venue's geometry (VenueGeometry.walk): Lane = the walk band's R0 +
--            -- LaneShare times its width, less the stands' radius (both about the floor's centre), Step = StepShare
--            -- times the mean gap between a set's neighbouring stands. ECLIPSE's cast is ClubLooks' (its Dj look and
--            -- ClubLooks.B2B), so its entry has no Cast; IdleFront (optional, the set kind's) the share of its DJ front
--            -- lights' built Brightness they hold, steady, at the set the stage isn't at (StadiumDjLights)
--   Geometry -- for a venue other than ECLIPSE: its plan's module in ServerStorage.DalbitContext (Plan) and the
--            -- path to its crowd geometry in it (Path: Sets, Walk, Floor, Entrances, Exits, Zone), Base
--            -- (optional: the path to the plan's own height, added to every z; absent when its z are Kit.world's),
--            -- and Gates (optional: the path to the plan's gate records, { key, x, y } each; with it, the geometry is
--            -- in the plan's own shape, its Entrances and Exits gate keys, and VenueGeometry.fromPlan reads it);
--            -- ECLIPSE's comes from Plan and Kit.ClubLife (ClubLifeGeo)
--   Vip      -- the VIP floor (optional): Dancers, Max, EventDancers, Preferred
--   GuestSet -- the visiting DJ's set (optional): Kit.ClubLife.GuestSet
-- ECLIPSE's levels (the user's answer 50): Off empties the club's dancers, Low is the fixed cast (Dancers), Night the
-- cast and NightShare of the event dancers (rounded down), Full the cast and every event dancer (EventDancers). While
-- its Crowd.Runner is on, its event dancers are the runner's (by the lift front, in RaveLookData's looks) and the house
-- life brings none to the pit (Kit.Npc.ClubExtrasRunner).
Kit.ShowVenueRotation = table.freeze({ Handover = "handover", Set = "set", Track = "track" })
-- The attributes a show venue's server runners publish on its Configuration, the single definition of each:
--   DjSet, DjStand -- the set kind's stage (VenueStage over VenueDjs' stage): the plan Set number the DJs play at and
--                  -- the stand playing there, numbers, the stand written first; the clients' DJ front lights read
--                  -- them (StadiumDjLights)
Kit.ShowVenueAttr = table.freeze({ DjSet = "DjSet", DjStand = "DjStand" })
-- The laser rig's names (brief 51 items 58 and 62), the single definition of each, for each venue's Rig (below) and the
-- rig-data contract (studio/club/client/RigTypes.luau):
--   Set     -- a venue's emitter sets: the stadium's Towers (today's tower and ring lasers), Centre (the DJ platform's
--           -- ring) and Edge (the floor rim's posts); ECLIPSE's Stacks (today's two on the DJ's speakers), Booth (behind
--           -- the DJ booth) and Walls (along the walls under the overhead rig)
--   Aim     -- the new sets' aim classes, each with its own window in its venue's Rig.Aims. Today's stadium classes are
--           -- the plan's own (SeoulShowPlan's Production.Names.LaserAim: Out, Wall, Speaker, Down); Stack is ECLIPSE's
--           -- stacks' scan. ECLIPSE's wall set aims as Sheet, since the stadium plan's Wall already names a tower class
--   Cluster -- how a set's emitters fall into neighbour groups (items 10 and 89: the neighbouring lasers on one mount
--           -- or one side): Zone, by the side of the bowl each stands on (today's rows by their plan Zone, a tower or a
--           -- ring sector; a new set's by its ring sector, keyed within its set); Half, by the side of the DJ sets'
--           -- axis each stands on (item 84's mirrored halves of the deck); Set, the whole set, on one mount; Wall, by
--           -- the wall each is on (item 12)
--   Mirror  -- a venue's mirror rule: Round, partners half a turn apart about the floor's centre, in the same set and
--           -- class; Across, partners reflected across the line through the stage point and the floor's centre
--   On      -- where a new set mounts: Deck (the DJ platform's top), Rim (posts at the floor's rim), Booth (behind the DJ
--           -- booth), Walls (the club's walls)
--   LowRule -- a window's Low by rule, worked out per lens at span build time (LaserAimWorld): Clearance, item 69's
--           -- clearance, the steepest dip a lens may take: its ray reaches the clearance plane at the nearest point of
--           -- the wall face (the stands band's inner radius) within the window's Pan of the lens's facing
--   Anchor  -- the world anchors a venue's plan carries for the shapes (item 58): Stage (the point over the stage the
--           -- star meets at), FloorCentre, Halo (the ring round the bowl or floor), Ceiling (the clearance plane),
--           -- RingGaps (the ring rig's clear windows, the stadium's), Stands (the concourse roof band inside the bowl,
--           -- r washR to the glazing's outer face, z the concourse roof's top to the drum's top, the stadium's)
Kit.LaserRigNames = table.freeze({
	Set = table.freeze({
		Towers = "Towers",
		Centre = "Centre",
		Edge = "Edge",
		Stacks = "Stacks",
		Booth = "Booth",
		Walls = "Walls",
	}),
	Aim = table.freeze({
		Out = "Out",
		Wall = "Wall",
		Speaker = "Speaker",
		Down = "Down",
		Deck = "Deck",
		Rim = "Rim",
		Stack = "Stack",
		Booth = "Booth",
		Sheet = "Sheet",
	}),
	Cluster = table.freeze({ Zone = "Zone", Half = "Half", Set = "Set", Wall = "Wall" }),
	Mirror = table.freeze({ Round = "Round", Across = "Across" }),
	On = table.freeze({ Deck = "Deck", Rim = "Rim", Booth = "Booth", Walls = "Walls" }),
	LowRule = table.freeze({ Clearance = "Clearance" }),
	Anchor = table.freeze({
		Stage = "Stage",
		FloorCentre = "FloorCentre",
		Halo = "Halo",
		Ceiling = "Ceiling",
		RingGaps = "RingGaps",
		Stands = "Stands",
	}),
})
do
	local CL = Kit.ClubLife
	-- ECLIPSE's crowd flow, dancers a second through its entrances and exits: slow, so its arrivals never bunch at its
	-- one service lift's door; the stadium leaves at ECLIPSE's rate (brief 42 answer 143) and arrives at its own
	local ARRIVE_RATE, LEAVE_RATE = 0.25, 0.5
	-- the stadium's DJs: the headliner and the six hype DJs, by their look names in RaveLookData's DJ_LOOKS
	local STADIUM_CAST = table.freeze({
		Headliner = "Dain",
		Hype = table.freeze({ "Yeseo", "Lumi", "Ahyoung", "Saebom", "Junho", "Kai" }),
	})
	-- the stadium's own off switches (brief 46 item 54): hanmadang.Show.Families, set here so a switch moves only this
	-- venue. The same families as CL.Show.Families (the venues test holds them to it)
	local STADIUM_FAMILIES = table.freeze({
		Lasers = true,
		Loop = true,
		Haze = true,
		Blasts = true,
		Strobes = true,
		Wash = true,
		LedWalls = true,
		Glass = true,
		Leak = true,
		Vip = true,
	})
	-- CL.Show with the stadium's own Families: every other field is CL.Show's own table. The stadium's lasers are the
	-- laser engine's (brief 51), so its room's laser rows draw nothing and its flash plan takes the engine's onsets
	local function stadiumShow()
		local show = table.clone(CL.Show)
		show.Families = STADIUM_FAMILIES
		return table.freeze(show)
	end
	-- Each venue's laser rig as data (brief 51 items 43 to 45, 58, 62, 69 and 70; the contract's types and the plan rows
	-- are studio/club/client/RigTypes.luau's). Kit holds the names, counts, rules and windows; the plan generators emit
	-- every position (the stadium's SeoulShowPlan rows and Anchors, ECLIPSE's Plan tuples). The laser engine reads it
	-- (LaserVenueInput).
	--   Sets      -- by Kit.LaserRigNames.Set: Count (nil for today's sets, whose plan rows are their count), Aim (the
	--             -- set's aim class; nil where each row carries its own), Cluster (a LaserRigNames.Cluster rule), Beams
	--             -- (rays in each fan), Live (the generator emits the set's rows only while true: at the set's
	--             -- rebuild), Stage (a stage set: low on the deck and aiming only upward,
	--             -- the plan's laser lens-height rule's named exception; the clearance check still holds its beams over
	--             -- the crowd at Clearance), On (where it mounts, LaserRigNames.On), LensMin (studs over the floor every
	--             -- lens stands at or above; nil for a stage set), Lens (studs over the floor every lens stands at, for a
	--             -- set whose lenses all stand at one height and whose positions aren't in the plan's tuples; nil
	--             -- elsewhere), and the mounting rule's own shares beside it
	--   Aims      -- every aim class's window in degrees: Pan either side of the emitter's facing (LaserField.facingOf:
	--             -- the bearing to the floor's centre for Out and Down, the built yaw for every other class), Low and
	--             -- High the elevations a beam runs between; LowRule (a LaserRigNames.LowRule) in place of Low where
	--             -- each lens's Low comes from a rule
	--   Mirror    -- Rule (a LaserRigNames.Mirror rule) and Default (looks mirror unless they say otherwise: item 6)
	--   Clearance -- OverFloor, studs over the crowd's floor every beam over the crowd stays at or above (item 69), and
	--             -- Under, studs over the floor every such beam stays at or under (the overhead rig's underside)
	--   Anchors   -- the LaserRigNames.Anchor names the venue's plan carries
	local RIG = Kit.LaserRigNames
	-- rays in a laser's fan (brief 51 item 7: "5"), every new set in both venues
	local FAN_BEAMS = 5
	-- the stadium's clearance (item 69, the user: "11 studs over a standing player's head"): two standing heights over
	-- a head, the house's own overhead clearance (render_plan.py's CLUB_RIG_MIN_Z, 2 x AVATAR_H)
	local STADIUM_OVER_FLOOR = Plan.AVATAR_H + Plan.CLUB_RIG_MIN_Z
	local STADIUM_CENTRE_COUNT = 8 -- item 84: 8 lasers on the DJ platform, on the slots the two DJ sets leave free
	-- item 84: the deck's slot grid, degrees between slot centres, the grid through the main DJ set's bearing
	local STADIUM_CENTRE_SLOT = 36
	-- item 84: a deck laser pans this many degrees either side of its outward yaw
	local STADIUM_CENTRE_PAN = 36
	local STADIUM_EDGE_COUNT = 12 -- item 44: "about 12 lasers round the floor's rim"
	-- today's stadium lasers' scan (brief 46 item 39), read by hanmadang.Beams (VenueBeams.laserScan). PanOut and PanIn: degrees either side of the bowl's centre, for the classes built
	-- facing out (Out, Down) and in (Wall, Speaker). OutHigh, DownHigh and InHigh: degrees of elevation a ray's y climbs
	-- to, from the lowest its lens and yaw may aim: the top of the first inner wall (the plan's LaserWall). A roof
	-- sweep's top is steep enough for a pylon lens to clear the outermost ring. Down hangs under that ring, so it stops
	-- at level: any rise would end on its own band
	local STADIUM_SCAN = table.freeze({ PanOut = 60, PanIn = 45, OutHigh = 65, DownHigh = 0, InHigh = 80 })
	-- today's Towers classes' windows (brief 51 items 69, 89, 93 and 94), each derived and asserted by
	-- studio/club/tests/show/laser_aim_windows.luau (its derivation: tests/show/fixtures/laseraims.luau).
	-- Pan: the front half a laser draws (item 93, LaserField.ahead), a quarter turn either side of its facing.
	-- Low: each lens's own, by item 69's clearance rule (LowRule Clearance, LaserAimWorld.clearanceLow; brief 55 item
	-- 25): the steepest dip, -atan((lens z - the clearance plane) / run), run the shortest plan run from the lens to the
	-- stands' inner radius within Pan of its facing (sqrt(innerR^2 - r^2) for a lens facing the centre).
	-- High: the highest elevation any shape on the menu asks of the class's lenses (item 94), on the whole live rig as
	-- the runtime lays it out, written to six decimals and rounded up so the highest aim stays inside the window: Out
	-- the cage (Laser016), Down the tunnel (Laser067), Wall the X (cross_x, Laser037), Speaker the cage (Laser051), and
	-- the Edge's Rim (below) the roll (Laser090)
	local TOWERS_PAN = 90
	local TOWERS_OUT_HIGH = 74.114596
	local TOWERS_DOWN_HIGH = 6.997671
	local TOWERS_WALL_HIGH = 78.780701
	local TOWERS_SPEAKER_HIGH = 88.264865
	local EDGE_RIM_HIGH = 47.802443
	local STADIUM_RIG = table.freeze({
		Sets = table.freeze({
			[RIG.Set.Towers] = table.freeze({
				Cluster = RIG.Cluster.Zone,
				Beams = FAN_BEAMS,
				Live = true,
				Stage = false,
			}),
			-- the DJ platform's lasers (item 84): one on each Slot of the grid the DJ sets' spans leave free, in the
			-- two walk sectors between the sets, the generator placing them (seoul_production_laserrows' Centre
			-- rule); a neighbour group per walk side, either side of the DJ sets' axis
			[RIG.Set.Centre] = table.freeze({
				Count = STADIUM_CENTRE_COUNT,
				Aim = RIG.Aim.Deck,
				Cluster = RIG.Cluster.Half,
				Beams = FAN_BEAMS,
				Live = true,
				Stage = true,
				On = RIG.On.Deck,
				Slot = STADIUM_CENTRE_SLOT,
			}),
			-- the floor rim's posts (item 49), evenly round, each on its own post: a neighbour group is the posts on
			-- one side of the bowl (its ring sector, between the radial trusses). MastShare: the posts' offset from the monitor masts' grid as a share of the masts' step (the
			-- plan's Monitors, a turn over their count), half a step so every post stands midway between two masts
			[RIG.Set.Edge] = table.freeze({
				Count = STADIUM_EDGE_COUNT,
				Aim = RIG.Aim.Rim,
				Cluster = RIG.Cluster.Zone,
				Beams = FAN_BEAMS,
				Live = true,
				Stage = false,
				On = RIG.On.Rim,
				LensMin = STADIUM_OVER_FLOOR,
				MastShare = 1 / 2,
			}),
		}),
		Aims = table.freeze({
			-- today's Towers classes (TOWERS_* above)
			[RIG.Aim.Out] = table.freeze({
				Pan = TOWERS_PAN,
				LowRule = RIG.LowRule.Clearance,
				High = TOWERS_OUT_HIGH,
			}),
			[RIG.Aim.Down] = table.freeze({
				Pan = TOWERS_PAN,
				LowRule = RIG.LowRule.Clearance,
				High = TOWERS_DOWN_HIGH,
			}),
			[RIG.Aim.Wall] = table.freeze({
				Pan = TOWERS_PAN,
				LowRule = RIG.LowRule.Clearance,
				High = TOWERS_WALL_HIGH,
			}),
			[RIG.Aim.Speaker] = table.freeze({
				Pan = TOWERS_PAN,
				LowRule = RIG.LowRule.Clearance,
				High = TOWERS_SPEAKER_HIGH,
			}),
			-- a deck lens aims outward and up only. Pan: item 84's sweep either side of its yaw.
			-- Low: the clearance rule's lowest tilt (items 69, 78 and 89), the generator's derived value on the plan's
			-- precision grid, rounded up (seoul_production_laserrows.lowest_on_grid; its rig check holds Kit to it): the
			-- radial line from a lens (midway between the DJs' walk and the parapet, the bar unit standing on its post at
			-- the parapet's top, brief 55 item 24) to the clearance plane (Clearance.OverFloor) at the floor's inner edge, the
			-- podium's; an outward beam never crosses the DJs' walk, inside the lenses. High: steep, for the star and the
			-- roof's sunburst and vortex through the ring rig's gaps
			[RIG.Aim.Deck] = table.freeze({ Pan = STADIUM_CENTRE_PAN, Low = 28.548, High = 80 }),
			-- a rim lens throws sheets across the bowl and upright walls, in the Towers classes' form (TOWERS_* above):
			-- Pan the front half; Low each lens's own by item 69's clearance rule (LowRule Clearance), the generator
			-- building each unit at it (seoul_production_laserrows); High the menu's highest aim (EDGE_RIM_HIGH)
			[RIG.Aim.Rim] = table.freeze({
				Pan = TOWERS_PAN,
				LowRule = RIG.LowRule.Clearance,
				High = EDGE_RIM_HIGH,
			}),
		}),
		Mirror = table.freeze({ Rule = RIG.Mirror.Round, Default = true }),
		-- Under: none, the ring rig's gaps (Anchors.RingGaps) bound the roof shapes
		Clearance = table.freeze({ OverFloor = STADIUM_OVER_FLOOR }),
		Anchors = table.freeze({
			RIG.Anchor.Stage,
			RIG.Anchor.FloorCentre,
			RIG.Anchor.Halo,
			RIG.Anchor.Ceiling,
			RIG.Anchor.RingGaps,
			RIG.Anchor.Stands,
		}),
	})
	-- ECLIPSE's clearance (item 69, the user: "just under its overhead rig, at least about 11 studs over the floor";
	-- item 78): the rig's clearance over the club's highest floor (the VIP ledge and the DJ plinth) up to the halo's
	-- underside, each over the club's floor
	local ECLIPSE_OVER_FLOOR = Plan.CLUB_RIG_MIN_Z + math.max(Plan.VIP_RISE, Plan.DJ_PLINTH) - Plan.Z_LOWER
	local ECLIPSE_UNDER = Kit.Detail.HALO_Z - Plan.Z_LOWER
	-- today's stacks' lens over the club's floor, as Build places it (Club.laser on a speaker stack's top over the DJ
	-- plinth: the base's yoke plate, then half the emitter); the lens stands over LASER_MIN_Z, so no stand lifts it
	local STACK_LENS = Plan.DJ_PLINTH + Plan.SPEAKER_H + Kit.Detail.HEAD_YOKE_T + Kit.Detail.LASER_H / 2
	assert(STACK_LENS >= Kit.Detail.LASER_MIN_Z, "Kit: the stacks' lens stands under LASER_MIN_Z (Club.laser lifts it)")
	assert(
		STACK_LENS >= ECLIPSE_OVER_FLOOR and STACK_LENS < ECLIPSE_UNDER,
		"Kit: the stacks' lens is outside ECLIPSE's clearance band"
	)
	-- ECLIPSE's windows (brief 51 items 69, 89, 93 and 94; brief 55 items 5 and 12), each derived and asserted by
	-- studio/club/tests/show/laser_aim_windows.luau (its derivation: tests/show/fixtures/laseraims.luau) with every set
	-- live. Pan: the front half a laser draws (item 93), a quarter turn either side of its built yaw. High: the highest
	-- elevation any shape on the menu asks of the class's lenses (item 94), written to six decimals and rounded up so the
	-- highest aim stays inside the window: Booth the tunnel (Booth3), Stack the tunnel (Stacks2), Sheet the roll (Walls4)
	-- with the overhead rig's Under cap left off (Under's cap binds the capped derivation, so no exact capped High exists;
	-- the uncapped maximum is the widest any target asks, which is safe). The stacks' Low: item 69's clearance for their
	-- one lens height (Lens), the dip whose ray reaches the plane at the halo's farthest point in front of the lens
	-- (Stacks2's, the stacks mirrored), written the same way
	local ECLIPSE_PAN = 90
	local BOOTH_HIGH = 57.970603
	local SHEET_HIGH = 21.410038
	local STACK_LOW = -1.17741
	local STACK_HIGH = 25.110535
	local ECLIPSE_RIG = table.freeze({
		Sets = table.freeze({
			-- today's two lasers on the DJ's speaker stacks (Plan.CLUB_LASERS), as built
			[RIG.Set.Stacks] = table.freeze({
				Count = #Plan.CLUB_LASERS,
				Aim = RIG.Aim.Stack,
				Cluster = RIG.Cluster.Set,
				Beams = Kit.Detail.LASER_BEAMS,
				Live = true,
				Stage = false,
				-- both stacks' lens, studs over the club's floor (STACK_LENS): Plan.CLUB_LASERS carries x and y only
				Lens = STACK_LENS,
			}),
			-- behind the DJ booth (item 45), for the star and the sunburst: two mirrored pairs across the DJ's axis, and
			-- four fans of FAN_BEAMS stay inside the club's beam limit (item 51), so the booth throws a whole star alone
			[RIG.Set.Booth] = table.freeze({
				Count = 4,
				Aim = RIG.Aim.Booth,
				Cluster = RIG.Cluster.Set,
				Beams = FAN_BEAMS,
				Live = true,
				Stage = false,
				On = RIG.On.Booth,
				LensMin = ECLIPSE_OVER_FLOOR,
			}),
			-- along the walls under the overhead rig (item 45), for sheets: a pair on each of the west wall, the north
			-- glass and the south partition, so each wall is a neighbour group (item 12), the side walls face each
			-- other for crossfire and cage, and the booth's set closes the fourth side
			[RIG.Set.Walls] = table.freeze({
				Count = 6,
				Aim = RIG.Aim.Sheet,
				Cluster = RIG.Cluster.Wall,
				Beams = FAN_BEAMS,
				Live = true,
				Stage = false,
				On = RIG.On.Walls,
				LensMin = ECLIPSE_OVER_FLOOR,
			}),
		}),
		Aims = table.freeze({
			-- the stacks' lenses, once they join the engine (brief 55 item 12): ECLIPSE's windows above
			[RIG.Aim.Stack] = table.freeze({ Pan = ECLIPSE_PAN, Low = STACK_LOW, High = STACK_HIGH }),
			-- the booth's lenses face the floor. Pan and High: ECLIPSE's windows above; Low: item 69's clearance rule
			-- (laser_aim_windows): the lowest lens stands at the clearance plane (LensMin), so level is the lowest tilt
			-- whose ray stays at or over it
			[RIG.Aim.Booth] = table.freeze({ Pan = ECLIPSE_PAN, Low = 0, High = BOOTH_HIGH }),
			-- a wall's lenses throw sheets across the floor. Pan and High: ECLIPSE's windows above; Low: item 69's
			-- clearance rule (laser_aim_windows), level from a lens at the plane (LensMin)
			[RIG.Aim.Sheet] = table.freeze({ Pan = ECLIPSE_PAN, Low = 0, High = SHEET_HIGH }),
		}),
		Mirror = table.freeze({ Rule = RIG.Mirror.Across, Default = true }),
		Clearance = table.freeze({ OverFloor = ECLIPSE_OVER_FLOOR, Under = ECLIPSE_UNDER }),
		Anchors = table.freeze({ RIG.Anchor.Stage, RIG.Anchor.FloorCentre, RIG.Anchor.Halo, RIG.Anchor.Ceiling }),
	})
	-- seconds between a still beam's raycasts (a moving one casts every frame it moves): the stadium's cones and every
	-- venue's engine lasers (EclipseLasers reads ECLIPSE's Beams.ConeRefresh; brief 55 item 30)
	local CONE_REFRESH = 0.25
	Kit.ShowVenues = table.freeze({
		eclipse = table.freeze({
			Id = "eclipse",
			Zone = CL.SoundZone,
			Lists = table.freeze({ Club = CL.SoundZone, Hard = CL.SoundZone }),
			Manifest = "EclipseManifest",
			Room = "EclipseRoom",
			Show = CL.Show,
			Rave = CL.Rave,
			Beat = CL.ShowBeat,
			Names = table.freeze({ Crowd = CL.CrowdFolder, Event = CL.Event, InVenue = CL.Client.InClubAttribute }),
			Crowd = table.freeze({
				Runner = true,
				Counts = table.freeze({
					Low = CL.Dancers,
					Night = CL.Dancers + math.floor(CL.EventDancers * CL.NightShare),
					Full = CL.Dancers + CL.EventDancers,
				}),
				ArriveRate = ARRIVE_RATE,
				LeaveRate = LEAVE_RATE,
				Looks = "RaveLookData",
				StartDancing = CL.StartDancing,
				Shake = table.freeze({ Club = CL.Client.ShakeClub, Pit = CL.Client.ShakePit, Rim = CL.Client.ShakeRim }),
			}),
			Djs = table.freeze({
				Count = CL.B2B.Djs,
				Rotation = table.freeze({ Kind = Kit.ShowVenueRotation.Handover, Every = CL.B2B.HandoverPhrases }),
				DropMove = CL.B2B.DropMove,
				Runner = false,
			}),
			Vip = table.freeze({
				Dancers = CL.VipDancers,
				Max = CL.VipMax,
				EventDancers = CL.VipEventDancers,
				Preferred = CL.VipPreferred,
			}),
			GuestSet = CL.GuestSet,
			Rig = ECLIPSE_RIG,
			-- Beams (VenueBeams): only the still lasers' recast seconds, the stadium's; every other field absent keeps
			-- ECLIPSE's own heads, cones and lasers
			Beams = table.freeze({ ConeRefresh = CONE_REFRESH }),
		}),
		-- the Seoul 2100 stadium 한마당 CONVERGENCE (brief 42), live on ECLIPSE's settings (answers 143 and 144): its Show
		-- is Kit.ClubLife.Show but for its laser rows and tuning and its own Families (stadiumShow), and its Rave is
		-- Kit.ClubLife.Rave itself, so its rig's show (the heads and
		-- the room's lasers, through RigStadium on each client) runs ECLIPSE's, and its server crowd and DJs run
		-- through their Runner switches (VenueStage). Manifest: its manifest builder module in ReplicatedStorage.DalbitClub;
		-- Room: its room builder module there (SeoulRoom: the laser rows' projectors, no emitters or haze zones); Plan: its
		-- generated plan data module in ReplicatedStorage.DalbitShared (venues.md v1.2). Beams (VenueBeams checks and
		-- reads them): the heads' reach and tilt cap and the lasers' reach (brief 42), the heads' cones and floor patches
		-- and the lasers' width, brightness and glow (brief 44), each field's unit and reason beside it. Beat: every
		-- value ShowBeat's, published on its Configuration (VenueConfig). Crowd: Counts, the dancers at each crowd level (the user's answers 32 and 36); ArriveRate,
		-- its own (brief 59 item 1); LeaveRate, StartDancing and Shake (the camera shake's Club and Pit strengths and Rim
		-- falloff) ECLIPSE's; Spread, its floor spots from the stage out (FloorSpots.spread); Looks,
		-- the stadium's look data (studio/club/RaveLookData.luau, a ClubLifeNames.Looks entry). Djs: Cast, the headliner
		-- and the six hype DJs by their look names in RaveLookData's DJ_LOOKS; Rotation, the set kind (brief 53: the DJs on
		-- stage play back to back at one of the two DJ sets, the one playing passing at every track,
		-- Kit.ShowVenueRotation.Track); DropMove, the hype DJs' move on each drop, ECLIPSE's; Count, the cast's size;
		-- OnStage, the DJs on stage (the user: the cast stays all seven, four on stage): the first of the cast, the
		-- headliner then the hype DJs in Cast's order, the rest spawned off stage for the swaps (VenueDjs); the walk's
		-- rule (answer 144: from the stage's geometry), LaneShare a half (the middle of the walk band, the stand ring:
		-- brief 53 item 13) and StepShare one (a step for each stand the group passes). Names: the stadium's own, its event's attribute
		-- names ECLIPSE's. Geometry: SeoulPlan's Production.Spots (b4's spots, studio/context/seoul_production.py), its z
		-- raised by the plan's Root.z, its gate keys the Stadium section's entrance records.
		-- Haze (brief 44 answers 6 and 8): the bowl's client haze over the floor annulus, thin always and thicker with the
		-- set's energy (StadiumHaze over StadiumHazePlan; each value's unit and reason beside it).
		hanmadang = table.freeze({
			Id = "hanmadang",
			Zone = "Hanmadang",
			Lists = table.freeze({ Club = "Hanmadang", Hard = "Hanmadang" }),
			Manifest = "SeoulManifest",
			Room = "SeoulRoom",
			Plan = "SeoulShowPlan",
			Rig = STADIUM_RIG,
			Beams = table.freeze({
				-- studs: how far the show core may aim a head (its Throw and BASELINE's reach bound), not its light (the
				-- heads' SpotLights stay off while the cones draw). It takes in every ring head's whole floor area, so no
				-- target slides in: the highest ring lens is about 101 over the floor, and the farthest corner of any ring
				-- head's area (SeoulManifest's footprint) is about 205 from its lens, rounded up here (venue_beams checks
				-- it against the plan's data)
				HeadRange = 220,
				-- degrees from straight down (90 level): the heads may tilt 30 above level
				HeadTiltMax = 120,
				-- studs: a laser beam's longest reach, ECLIPSE's (the rig's LaserMax)
				LaserRange = Kit.Detail.LASER_MAX_REACH,
				-- degrees: the drawn cone's full opening and the heads' SpotLight Angle: narrow, so the 72 heads'
				-- cones don't fill the bowl and each reads as a shaft (brief 46 item 63)
				HeadAngle = 12,
				-- the share of the overhead ring heads lit at any instant outside patterns (a pattern's heads are lit as
				-- drawn, StadiumRig.slotHeads); the pylon heads aren't counted (item 63)
				HeadLitShare = 2 / 3,
				-- beats between the cap's selection steps: a bar, so which heads stand down moves with the music, far
				-- under the flash cap
				HeadRestStepBeats = Kit.ClubLife.BarBeats,
				-- groups of azimuths that take a step in turn: a few heads change at a time, so no step reads as a flash
				HeadRestGroups = 4,
				-- seconds a head standing down fades out, and its replacement in, so neither pops
				HeadRestFade = 0.6,
				-- share of the floor's half: the size of a special moment's shapes on the floor (StadiumMoments, in place of
				-- the rave's MomentRing). The floor is round and the fan's ends reach root 2 of this, its farthest, so this is
				-- the largest round share that keeps the circle, the fan and the eight inside the floor's edge
				MomentRing = 0.7,
				-- share of the way from the floor up to the head's height at which a special moment aims (StadiumMoments, in
				-- place of the rave's Air): the floor itself, so the shape's pools move across the crowd
				MomentAir = 0,
				-- share of a lap of the eight a special moment's lit heads are strung along (in place of the rave's
				-- MomentChain, which bunches this few on a short stretch): not a whole lap, as heads half a lap apart meet at
				-- the eight's crossing, and this far round keeps every pair apart at it
				MomentChain = 0.9,
				-- the heads a special moment keeps lit, and so the pools it lands (the rest go dark for it): that many of
				-- the innermost ring's columns, evenly round, so the crowd sees a ring of pools with dark floor between
				-- them. A whole share of the columns, so the spacing is even all the way round
				MomentPools = 8,
				-- studs: the long axis of a special moment's pools on the floor, whatever the throw, so a pool doesn't swell
				-- as it spins to the head's far side. Under the fan's spacing, the closest of the shapes
				MomentPoolWidth = 36,
				-- a special moment's pool's transparency at a full level (in place of PatchT): dimmer than the ordinary
				-- pool, so its ring reads as light on the floor and the floor still shows through
				MomentPatchT = 0.6,
				-- the steps a pool's size and strength blend back in over the moment's ease: the level's own, so each
				-- strength's transparencies are made once
				MomentPoolSteps = Kit.Detail.BEAM_FADE_STEPS,
				-- studs: a cone's length when its axis hits nothing (aimed above level, or the floor not streamed in):
				-- past the bowl's far side (SeoulPlan's floor OuterR from the centre)
				ConeReach = 450,
				-- seconds between a still head's raycasts (CONE_REFRESH, shared with ECLIPSE's lasers)
				ConeRefresh = CONE_REFRESH,
				-- studs: a cone's length is written only when it changes by at least this, so a still cone writes
				-- nothing
				ConeStep = 0.1,
				-- the cone's two camera-facing beams are ECLIPSE's (ClubRigHeads, Build/Club's headBeams): a core and a wider
				-- glow, each fading to nothing at its far end, so no far edge shows and the pool marks where it lands (item 66).
				-- Each one's Beam.Brightness:
				ConeBrightness = Kit.Detail.BEAM_BRIGHTNESS,
				-- ECLIPSE's core and glow transparencies: their opacities' ratio sets the glow's opacity against the core's
				ConeCoreT = Kit.Detail.BEAM_T,
				ConeGlowT = Kit.Detail.BEAM_GLOW_T,
				-- the glow's widths over the core's
				ConeGlowWidth = Kit.Detail.BEAM_GLOW_W,
				-- the core's transparency at the lens between bursts (at ConeRestLevel) and at a full level: the rests read
				-- against the dark, the peaks stop short so violet keeps its colour (brief 46 item 66)
				ConeRestT = 0.72,
				ConePeakT = 0.35,
				-- the head's level between the show's bursts, read in Play
				ConeRestLevel = 0.12,
				-- the power of (1 - t) the beams' opacity falls by along their length: over 1 dies off faster than linear
				ConeFadePower = 2,
				-- each beam's Beam.Segments: enough to show the fade's keypoints, which a Beam applies by segment
				ConeSegments = 8,
				-- studs along a beam past which its width stops growing, so a long one doesn't read as a flat panel
				ConeWidthCapLength = 60,
				-- studs: a viewer's distance from a beam's axis at or over which it stands undimmed, and at or under which
				-- it dims to ConeCloseMin, so walking into a beam doesn't fill the screen
				ConeCloseFar = 60,
				ConeCloseNear = 20,
				-- the share of a beam's opacity left at ConeCloseNear
				ConeCloseMin = 0.15,
				-- the steps that dimming moves in, so a walking viewer rewrites a beam's fade only now and then
				ConeCloseSteps = 8,
				-- the glow's texture, stretched once along it, so its edges fade
				ConeGlowTexture = Kit.Detail.HAZE_TEXTURE,
				-- the floor pool's transparency at a full level, uniform over its image: a glow where the cone lands,
				-- soft, so the floor still shows through, since outside patterns HeadLitShare keeps too many from firing
				-- at once (items 34 and 69)
				PatchT = 0.45,
				-- the pool's Beam.Brightness, its own since the cone's beams run at ConeBrightness: PatchT and its image set
				-- its look at this
				PatchBrightness = 1,
				-- the pool's image, as a content id: white, opaque at its centre, fading to see-through at its rim (the
				-- user's upload SoftRadialGlow, brief 46 item 56). Empty until its id arrives: the cones then draw no
				-- pools, warned once (StadiumCones)
				PatchImage = "rbxassetid://138008987916418",
				-- the pool's rim radius (the image's edge) over the cone's own radius
				PatchHaloScale = 2.2,
				-- studs the pool floats over the surface it lands on and the cone's far ring stops over the plan's floor, so
				-- neither z-fights it
				PatchLift = 0.05,
				-- studs: the size of the see-through part that holds the pool's image
				PatchThick = 0.05,
				-- the pool ellipse's longest stretch along the beam's lean (1 / cos of the incidence, held here so a
				-- grazing beam's pool stays a pool)
				PatchStretchMax = 3,
				-- the stadium lasers' width over the room's (brief 76 item 9, "a touch thicker": a small rise; a starting
				-- value for the Play look check)
				LaserWidth = 5,
				-- the lasers' Beam.Brightness: its documented top (the Beam reference: 0 to 10000) (answer 1)
				LaserBrightness = 10000,
				-- the Beam.Brightness of a laser showing a colour; white keeps LaserBrightness. A Beam washes to white at
				-- high Brightness (Studio test, 2026-11-06: every colour white at LaserBrightness, LightEmission 0 no
				-- better); this is where violet, the weakest colour, reads clearly (the user's pick). Brief 76 item 9's
				-- punch for coloured beams comes from RoomClub's lower LaserT, not from a higher value here, which would
				-- whiten them; a starting value for the Play look check
				LaserBrightnessColour = 4,
				-- the lasers' Beam.LightEmission: its top (the Beam reference: 0 to 1), the brightest a beam reads
				-- (answer 1)
				LaserEmission = 1,
				LaserPanOut = STADIUM_SCAN.PanOut,
				LaserPanIn = STADIUM_SCAN.PanIn,
				LaserPitchOutHigh = STADIUM_SCAN.OutHigh,
				LaserPitchDownHigh = STADIUM_SCAN.DownHigh,
				LaserPitchInHigh = STADIUM_SCAN.InHigh,
				-- the power y climbs by: a look's rest and lift stay near level, and only a roof sweep is steep
				LaserPitchCurve = 2,
				-- studs: a lit drum wash's SpotLight Range (StadiumFixtures). The built ClubPar's stops short of the floor:
				-- the highest wash reaches the floor about 37 along its aim, so this is comfortably past that
				WashRange = 45,
			}),
			Show = stadiumShow(),
			Rave = CL.Rave,
			Beat = table.freeze({
				Shake = CL.ShowBeat.Shake,
				Djs = CL.ShowBeat.Djs,
				Dancers = CL.ShowBeat.Dancers,
				Npcs = CL.ShowBeat.Npcs,
				EnergyStep = CL.ShowBeat.EnergyStep,
				MaxLate = CL.ShowBeat.MaxLate,
			}),
			Crowd = table.freeze({
				Runner = true,
				Counts = table.freeze({ Low = 60, Night = 90, Full = 120 }),
				-- dancers a second through its four gates: Full in about 2 minutes (brief 59 item 1, the user: "About 2
				-- minutes")
				ArriveRate = 1,
				LeaveRate = LEAVE_RATE,
				Looks = "RaveLookData",
				StartDancing = CL.StartDancing,
				-- floor spots a drift may range over per dancer: at the Low count, every spot Spread makes (a dancer's own and
				-- its Pod, for each of the Full count), so every level's dancers have their pods to drift over
				DriftRoom = 10,
				-- the crowd's spots over the floor (FloorSpots.spread; brief 59 item 1, the user: "Fill from the stage out"):
				-- arrivals take the spots nearest the stage first, packed there and looser further out, so a part-full
				-- crowd packs round the stage and Full reaches Outer; walkers pass between the dancers (brief 46 item 70)
				Spread = table.freeze({
					-- studs from the floor's centre every spot keeps inside, the rim's rails cleared by CL.SpotInset;
					-- the spots start at the floor's InnerR (the podium's edge) plus CL.SpotInset
					Outer = 196,
					-- the local spacing's falloff from the spots' inner edge (Near) to Outer (Far): the draw scores each
					-- gap over it, so only Far over Near shapes the crowd and the count sets the scale. Near is low, so
					-- the crowd packs tight at the stage (the user) and loosens toward the back, while walkers still
					-- get through between any two dancers (brief 46 item 70; floorspots checks it)
					Near = 4,
					Far = 40,
					-- draws a dancer's spot is the best of: enough for an even spread with no grid in it
					Candidates = 40,
					-- spots round each dancer's own, a drift's next spots: so a dancer drifts where it arrived and the
					-- crowd's shape holds over a night
					Pod = 4,
					-- studs a pod's spot stands from its dancer's: inside the drift's reach, and any two a quarter turn
					-- apart in reach of each other
					PodR = table.freeze({ 4.5, 5.5 }),
					-- draws a pod's spots or a partner's spot may take before it goes without
					PodTries = 40,
					Reach = CL.DriftReach,
					-- every this-many-th dancer stands a pair's gap from the one before, so pairs still form on a floor
					-- where no others stand that near
					PairEvery = 10,
					PairGap = CL.PairGap,
				}),
				Shake = table.freeze({
					Club = CL.Client.ShakeClub,
					Pit = CL.Client.ShakePit,
					Rim = CL.Client.ShakeRim,
				}),
			}),
			Djs = table.freeze({
				Count = 1 + #STADIUM_CAST.Hype,
				OnStage = 4,
				Cast = STADIUM_CAST,
				Rotation = table.freeze({ Kind = Kit.ShowVenueRotation.Set, Every = Kit.ShowVenueRotation.Track }),
				-- the tracks the group plays at a set before it walks to the other, drawn from least to most each time
				-- (brief 53 answer 4, the user: "randomly between [1,4]")
				Run = table.freeze({ 1, 4 }),
				DropMove = CL.B2B.DropMove,
				HypeAction = "StadiumDjHype", -- the StaffLines action of a hype DJ's line (ClubLifeSpeech.hype)
				LaneShare = 0.5,
				StepShare = 1,
				Runner = true,
				-- brief 53 item 3: "the other set stands ready, lit low, until they swap"
				IdleFront = 0.25,
			}),
			Names = table.freeze({
				Crowd = "HanmadangCrowd",
				Event = table.freeze({ folder = "HanmadangShow", event = CL.Event.event, count = CL.Event.count }),
				InVenue = "InHanmadang",
				Config = "HanmadangLife",
			}),
			Geometry = table.freeze({
				Plan = "SeoulPlan",
				Path = table.freeze({ "Production", "Spots" }),
				Base = table.freeze({ "Root", "z" }),
				Gates = table.freeze({ "Stadium", "entrances" }),
			}),
			-- the haze's budget: the floor annulus is about 149,000 square studs, so a puff a second per 10,000 square
			-- studs (ThinDensity) at a mean life of 12 s (LifeMin..LifeMax) keeps about 180 puffs alive, and
			-- ThickDensity about 535: ECLIPSE's order (its mist keeps about 150 alive over 11,000 square studs, its
			-- pit haze more), with puffs Size across (ECLIPSE's are Kit.Detail.HAZE_SIZE) so fewer cover the bowl
			Haze = table.freeze({
				-- studs of haze above the floor: over the dancers' heads, far under the head rings
				Height = 30,
				-- emitter boxes round the annulus in each band, each a wedge's share of the floor
				Cells = 12,
				-- rings of boxes across the annulus, so each box stays near its wedge's shape
				Bands = 3,
				-- puffs a second per square stud of floor with no energy: a thin haze always hangs
				ThinDensity = 0.0001,
				-- puffs a second per square stud of floor at full energy: drops and loud passages
				ThickDensity = 0.0003,
				-- a puff's transparency with no energy: ECLIPSE's subtle white mist
				ThinT = Kit.Detail.HAZE_MIST_T,
				-- a puff's transparency at full energy: ECLIPSE's pit haze at full
				ThickT = Kit.Detail.HAZE_WASH_T,
				-- studs across a puff: broad, so a few hundred puffs fill the bowl
				Size = 30,
				-- seconds a puff lives, at least and at most, so they never all fade together
				LifeMin = 8,
				LifeMax = 16,
				-- studs a second a puff drifts at most, any way: ECLIPSE's haze's
				Drift = Kit.Detail.HAZE_WASH_DRIFT,
				-- degrees a second a puff turns at most, either way: ECLIPSE's haze's, so the texture never tiles
				Spin = Kit.Detail.HAZE_WASH_SPIN,
				-- fraction of a puff's life it fades in over, and out over at its end: ECLIPSE's haze's
				PuffFade = Kit.Detail.HAZE_WASH_FADE,
				-- the puffs' emission scale (ParticleEmitter.Brightness): ECLIPSE's mist's faint self-lit white
				Brightness = Kit.Detail.HAZE_MIST_BRIGHTNESS,
				-- the puffs' LightEmission and LightInfluence: additive and self-lit, as ECLIPSE's haze boxes
				Emission = 1,
				Influence = 0,
				-- the puffs' colour: ECLIPSE's mist's white
				Color = Kit.LightColorLed,
				Texture = Kit.Detail.HAZE_TEXTURE,
				-- seconds the haze's level takes to ease most of the way (a time constant) toward the energy, so it
				-- never steps
				Fade = 4,
				-- the level is kept in this many steps, so the emitters are written only when it moves a step
				Steps = Kit.Detail.BEAM_FADE_STEPS,
			}),
			-- the five top rings' sine ripple, inner to outer (RingRipple, StadiumRings; brief 46 item 77). Client only: no Build or
			-- context constructor and no show compile reads it
			Ripple = table.freeze({
				-- studs a ring falls from its built height at the wave's trough; the built height is the top of its travel
				Travel = 6,
				-- cycles each ring runs behind the next ring in: half a wave across the five
				LagCycles = 1 / 8,
				-- bars per cycle at or under EnergyCalm and at or over EnergyHigh; between them the rate in cycles per bar
				-- runs linearly
				CalmBarsPerCycle = 16,
				HighBarsPerCycle = 4,
				-- the show's saved energy at a downbeat (Show/Energy, in Beat.EnergyStep buckets): the stadium's tracks read
				-- 0 to 0.6 but for two bars at 0.8 in one ECLIPSE track
				EnergyCalm = 0,
				EnergyHigh = 0.6,
				-- bars the rings take to ease down from the top at a song's first downbeat, and back up before its last beat
				EaseBars = 4,
				-- studs a ring's shown drop must move before anything is written again
				DropStep = 0.02,
				-- studs a second a ring may move toward its place after a seek, a skip or a reduce motion change: over the
				-- fastest the wave itself moves (pi * Travel per cycle, at HighBarsPerCycle and any track's tempo)
				SlewMax = 8,
			}),
			-- the stadium's CO2 jets, fog and confetti (StadiumBlastsPlan, StadiumBlasts; brief 46 item 37): only what
			-- differs from ECLIPSE's, whose jet Rate the stadium keeps (ClubBlastsConfig, Kit.ClubLife.Rave.Haze, ClubLightsConfig). The
			-- stage's jets stand on the plan's parapet (Production.Spots.Stage). No Build or context constructor reads it
			Blasts = table.freeze({
				Co2 = table.freeze({
					-- studs a second straight up: under ClubBlastsConfig's Drag and Life, a column about 30 studs high
					Speed = table.freeze({ 66, 86 }),
					-- studs across at the nozzle and at the end of its life: slim white columns that stand as separate
					-- jets round the stage and read from both views
					Size = table.freeze({ 2, 8 }),
					-- full colour, so a jet reads white
					Brightness = 1,
					-- the share of the room's light a puff takes, lower than ECLIPSE's so the dim night light doesn't
					-- grey the jets
					LightInfluence = 0.2,
				}),
				Confetti = table.freeze({
					-- studs across a ring's band, centred on its heads' radius: the three outer rings' bands, which
					-- SeoulShowPlan doesn't carry (Rig.Rings in studio/context/SeoulPlanProduction.luau)
					BandWidth = 17.5,
					-- emit boxes round each ring, each a wedge's share of its band
					Wedges = 16,
					-- studs from the heads' height down to the emit plane
					BelowRing = 1,
					-- seconds a piece takes from the rings to the floor at the middle speed; each lives that long
					Land = 8,
					-- each piece's speed, this share either side of the middle speed
					SpeedSpread = 0.1,
					-- studs across a piece
					Size = 0.8,
					-- the share of its life over which a piece fades out: it is just over the floor by then
					Fade = 0.05,
					-- pieces a second per square stud of band, in each colour
					Density = 0.012,
				}),
				Fog = table.freeze({
					-- studs across a puff: about three times ECLIPSE's
					Size = 3 * Kit.Detail.HAZE_SIZE,
					-- puffs a second from each point through a FOG BLAST: fewer than ECLIPSE's machines, each being wider
					Rate = 10,
					-- the share of Rave.Haze's Burst and PeakBurst a fog point blows at a show's puff: with every point's
					-- wide puffs together, the fog stays clear of a blow-out under Bloom
					PuffShare = 0.5,
				}),
			}),
		}),
	})
end
-- the show venue ECLIPSE is (Kit.ShowVenues' key), for the house's NPC scripts, which can't reach VenueNames: the
-- venue part of the Claims keys of ECLIPSE's dancing spots (ClubSpots.claimKey: "<venue>:<kind>:<index>")
Kit.ClubLife.Venue = Kit.ShowVenues.eclipse.Id
-- The laser engine's per-track data and tuning (brief 51 items 22 to 25, 27, 37, 50, 54, 59 and 60), one table for both
-- show venues: the engine is venue-agnostic and a track keeps its signature wherever it plays, so no venue's Show holds
-- a copy. Read by the club clients' laser engine (Show/Laser: SectionMap, LaserScore, and LaserField with the three
-- shape levels for LaserEngine.Shapes) alone; no Build or context constructor reads either table.
-- LaserTracks: a track's genre is techno when its Kit.Sound.Assets key holds TechnoMarker, else EDM (EDM and house).
-- Overrides, by track key, may set any of: genre (a Show/Laser/LaserNames Genre value), hero (its signature drop hero, a
-- LaserNames Shape value from its genre's drop heroes) and colourPair (an index into LaserNames.ColourPairs); the rest
-- comes from the score's keyed pick on the key (laser_score.luau checks every override).
Kit.LaserTracks = table.freeze({
	TechnoMarker = "Techno",
	Overrides = table.freeze({}),
})
-- LaserEngine: the section map's, the score's and the shape fields' tuning. In Sections and Score, shares are of a
-- track's bars, energies of its loudest bar's.
Kit.LaserEngine = table.freeze({
	Sections = table.freeze({
		BarBeats = Kit.ClubLife.BarBeats,
		BuildStepBars = 2, -- a build's speed and density step up every this many bars (item 23)
		LeadInBars = 8, -- a drop with no marked build takes this many bars before it as its build (item 73)
		-- brief 55 item 26 (the user: "Short ramp into the drop"): a lead-in that would reach the track's opening takes
		-- only this many bars before the drop, one build step (BuildStepBars) with its dark beat; the bars before it
		-- keep their own section
		OpeningLeadInBars = 2,
		RestAfterBars = 16, -- high bars in a row before a rest (item 25)
		RestBars = 4, -- a rest's calm bars (item 25)
		HighEnergy = 0.85, -- a bar at least this loud counts as high energy, as a drop bar does
		QuietEnergy = 0.6, -- a main bar at most this loud plays the calm set (brief 55 item 4)
	}),
	Score = table.freeze({
		-- a shape's length in bars (items 54 and 60): Fast in EDM drops, Default elsewhere, Slow in calm stretches and on
		-- techno tracks; a shape changes only on these bar lines
		ShapeBars = table.freeze({ Fast = 2, Default = 4, Slow = 8 }),
		HoldBeats = 2, -- the longest a lit beam stays still, in beats, in both venues (brief 55 item 19)
		-- a chase's step as a share of a bar (item 27): Fast at FastBpm and over, Slow under it
		ChaseStep = table.freeze({ Fast = 1 / 16, Slow = 1 / 8, FastBpm = 135 }),
		-- bars either side of a drop's downbeat within which a peak beat makes it a peak drop (item 41's burst)
		PeakBars = 1,
	}),
	-- the shape fields' tuning (Show/Laser: LaserField, LaserFanMoves, LaserGroupShapes, LaserVenueShapes): angles in
	-- degrees, lengths in studs, shares of the named whole
	Shapes = table.freeze({
		-- beams a fan lights (item 7): every new set's fan
		FanBeams = Kit.ShowVenues.hanmadang.Rig.Sets[Kit.LaserRigNames.Set.Centre].Beams,
		-- bars a shape takes for one turn (item 34): Soft in calm sections, intros and rests (brief 55 item 9: a slow
		-- sheet or halo sweeps once in this many bars), Calm between tracks and under REDUCE MOTION, Main in main
		-- sections, Drop in drops; a build steps from Calm to Drop over its steps
		TurnBars = table.freeze({ Soft = 8, Calm = 4, Main = 2, Drop = 1 }),
		-- the step a still shape takes at the end of each genre hold (brief 55 item 15), a share of the gap between two
		-- beams of a fan: every beam's place across its shape alternates this far each hold (item 22)
		HoldStep = 1 / 2,
		-- the moving meeting point (item 35): Spots places round the bowl, RadiusShare of the halo's radii out from the
		-- floor's centre, at the stage point's height
		Meet = table.freeze({ Spots = 8, RadiusShare = 1 / 2 }),
		HitBeats = 1 / 4, -- a hit's length, as a share of a beat
		EnergyFloor = 1 / 2, -- a motion's share of its swing at no energy; full energy swings it all
		Fan = table.freeze({
			Spread = 40, -- a fan's full width
			Narrow = 1 / 4, -- open and close: the closed fan's share of Spread
			Sweep = 30, -- sweep: the fan's swing either way
			Scissor = 15, -- scissor: how far the two halves part up and down as they swing through each other
			Cone = 10, -- cone: the circle's angular radius at its widest
			ConeClose = 0.9, -- cone: the share of its radius a cone closes by over its shape
			Wave = 8, -- height wave: each beam's rise and fall either way
			Drift = 10, -- the single slow fan's drift either way
		}),
		Group = table.freeze({
			Converge = 12, -- converge: the targets' ring radius round the meeting point as the shape opens; it closes to 0
			SheetShare = 0.6, -- sheet and cage: a sheet's line across the floor, a share of the halo's radius either way
			SheetSwing = 1 / 4, -- sheet: the line's drift across the floor, a share of the halo's radius either way
			Joined = 60, -- joined fan: the group's whole fan width
			Cross = 20, -- crossfire: the meeting line's half length
			Cage = 30, -- cage: each group's sheet turned this either way of square to its bearing
			Tunnel = 8, -- tunnel: the tube's radius at the meeting point
		}),
		Venue = table.freeze({
			CeilingBob = 4, -- the laser ceiling's rise and dip over the clearance plane
			HaloSpread = 6, -- halo: the angle round the ring between an emitter's beams
			HaloWave = 1 / 8, -- halo: the running wave's length, a share of the ring
			ColumnRise = 1 / 3, -- tower columns: the fan's height up the target tower, a share of its top over the halo
			Walls = 30, -- light walls: a curtain's height as an angle, from the clearance plane up
			RoofLift = 6, -- sunburst and vortex: a roof beam's end over the ring rig's built height
			Sweep = 45, -- the venue sweep: every beam's swing either way
		}),
		-- brief 76 items 1 and 14: the sync modes' tuning (Show/Laser/LaserSync), here so every shape reads it from
		-- its layout's tuning
		Sync = table.freeze({
			WaveLagBeats = 1 / 8, -- a wave: each laser this far behind the one before it round the room; starting value
		}),
		-- brief 76 items 3 and 14: the room-level shapes' tuning, one block per draw module (LaserChaseShapes,
		-- LaserSnapShapes), each typed by its own module
		Room = table.freeze({
			-- the chase shapes (Show/Laser/LaserChaseShapes; brief 76 items 3 and 14): steps in beats, angles in degrees
			Chase = table.freeze({
				-- room chase (item 3: "one beam fires laser by laser round the whole venue in beat time ... then
				-- doubling and reversing"): laps the single beam runs forward before the doubled pair runs back as
				-- many; starting value
				RoomChaseLaps = 1,
				-- call and response (item 3: "the left half fires, the right half answers, then everything hits
				-- together, in bar phrases"): each part's bars; starting values
				CallBars = 1,
				AnswerBars = 1,
				TogetherBars = 2,
				-- lightning zig-zag (item 14: "on sixteenth notes"): a jump's length
				ZigzagStepBeats = 1 / 4,
				-- waterfall (item 14: "each laser's beams cascade from high to low in turn, round the room"): the
				-- cascade's height either way of the meeting point, a share of Fan.Wave (the height wave's rise and
				-- fall), and the chase steps between one laser's cascade starting and the next one's; starting values
				WaterfallFallShare = 1,
				WaterfallLagSteps = 1,
				-- starfield (item 14: "single beams flick on and off in a fixed sparkling order across the whole room,
				-- calm but alive"): beats between one star's start and the next, and the steps one star glows, rising
				-- and fading (BeamOut.level, a soft flicker); starting values
				StarfieldStepBeats = 1 / 2,
				StarfieldTwinkleSteps = 3,
			}),
			-- the snap, sheet and radial shapes (Show/Laser/LaserSnapShapes): beats are a beat's share, lengths in
			-- studs, shares of the halo's radii
			Snap = table.freeze({
				-- the strobe lattice (item 3: "crossing sheets of beams over the crowd that flash together"): every
				-- laser's lattice beam flashes on for OnBeats at the start of every EveryBeats; starting values. A flash lasts
				-- at least a hold and the gap holds it (item 24: Engine.Fire's HoldFrames, raised at fast tempos)
				Lattice = table.freeze({ EveryBeats = 1 / 4, OnBeats = 1 / 8 }),
				-- the shockwave (item 14: "a ring of beams bursts outward from the room's centre, opening like a
				-- wave"): the ring opens from From to To of the halo's radii over OpenBeats from each bar's downbeat,
				-- dark for the rest of the bar; starting values
				Shockwave = table.freeze({ OpenBeats = 1, From = 0, To = 1 }),
				-- the pinwheel (item 14: "beams from every laser meet at the stage and rotate round it like a wheel,
				-- stepping on each beat"): the wheel's rim Radius round the stage point, turning a Steps-th of a turn
				-- each beat; starting values
				Pinwheel = table.freeze({ Radius = 8, Steps = 16 }),
				-- the wipe (item 14: "a sheet of beams wipes across the venue from one side to the other on each bar,
				-- then back"): the sheet runs along the stage's axis Along of the halo's smaller radius either way and
				-- crosses Across of it either way of the floor's centre; starting values
				Wipe = table.freeze({ Across = 0.6, Along = 0.6 }),
			}),
			-- brief 85's pattern figures (Show/Laser/LaserCoordFigures; the accepted spec,
			-- docs/detail-notes/85-coordinated-firing/spec/patterns.py): angles in plan degrees (180 straight down
			-- ECLIPSE's room from the DJ, west), lengths and heights in studs in each venue's plan frame
			Coord = (function()
				local SET = Kit.LaserRigNames.Set
				-- n angles evenly from a0 to a1, cut into runs of per in place order (the spec's spread)
				local function runs(a0: number, a1: number, n: number, per: number): { { number } }
					local out: { { number } } = {}
					for k = 0, n - 1 do
						local run = k // per + 1
						out[run] = out[run] or {}
						table.insert(out[run], a0 + (a1 - a0) * k / (n - 1))
					end
					return out
				end
				-- a figure's beams by set and place, each one of: an end point (End), a plan angle (Angle), a turn (Turn)
				-- off the line to the laser's crossing point (Cross studs down the centre line from the meeting point),
				-- or the laser's facing; Z its far-end height where it meets the room's walls (the figure's Z when nil)
				local function angles(list: { number }, z: number?): { { [string]: number } }
					local out = {}
					for _, a in list do
						table.insert(out, table.freeze({ Angle = a, Z = z }))
					end
					return table.freeze(out)
				end
				local function each(lists: { { number } }): { { { [string]: number } } }
					local out = {}
					for _, list in lists do
						table.insert(out, angles(list))
					end
					return table.freeze(out)
				end
				local function turns(cross: number, list: { number }): { { [string]: number } }
					local out = {}
					for _, t in list do
						table.insert(out, table.freeze({ Cross = cross, Turn = t }))
					end
					return table.freeze(out)
				end
				local function facing(list: { number }): { { [string]: number } }
					local out = {}
					for _, z in list do
						table.insert(out, table.freeze({ Z = z }))
					end
					return table.freeze(out)
				end
				-- KICK WAVE's crossings: each side laser's point on the centre line, studs from the meeting point down
				-- the room (rows 1, 2 and 3 cross at plan x 185, 165 and 160), by Walls place
				local CROSS = { 52, 52, 47, 27, 47, 27 }
				local function crossings(list: { number }): { { { [string]: number } } }
					local out = {}
					for place, cross in CROSS do
						out[place] = turns(cross, list)
					end
					return table.freeze(out)
				end
				-- KICK WAVE's DJ fan: Booth1 to Booth4 three beams each; its REDUCE MOTION thinning the first two
				local KICK_BOOTH = runs(220, 140, 12, 3)
				local KICK_THIN: { { number } } = {}
				for place, run in KICK_BOOTH do
					KICK_THIN[place] = { run[1], run[2] }
				end
				-- ECLIPSE's room walls, from the plan: the interior glass line, the partition's north face and the
				-- façade glass
				local ROOM = table.freeze({
					X0 = Plan.INT_X,
					X1 = Plan.PLATE - Plan.GLASS_IN,
					Y0 = Plan.PARTITION_Y + Plan.PARTITION_T,
					Y1 = Plan.PLATE - Plan.GLASS_IN,
				})
				-- a CAROUSEL fence beam's end: a point on a wall at a height
				local function fenceEnd(x: number, y: number, z: number): { [string]: { number } }
					return table.freeze({ End = table.freeze({ x, y, z }) })
				end
				return table.freeze({
					Room = ROOM,
					-- ECLIPSE's meeting point (RISER's iris, KICK WAVE's crossings), the dance floor's edge in front of
					-- the DJ: the plan's dance floor and its step (LaserCoordEclipse.meetPoint)
					Dance = Plan.DANCE,
					DanceStep = Plan.DANCE_STEP,
					-- RUNWAY: the DJ's sheet, each laser's pair beam (bars 5 to 7) then its bar 8 beam
					RunwaySheet = table.freeze({
						Z = 14,
						Lasers = table.freeze({
							[SET.Booth] = each({ { 198, 205 }, { 184, 189 }, { 176, 171 }, { 162, 155 } }),
							[SET.Stacks] = each({ { 124, 114 }, { 236, 246 } }),
						}),
					}),
					-- CAROUSEL: the fence round the floor, its sides FRONT (the stacks), NE, NW, SW and SE
					CarouselFence = table.freeze({
						Lasers = table.freeze({
							[SET.Stacks] = table.freeze({
								table.freeze({ fenceEnd(230, ROOM.Y1, 13.4) }),
								table.freeze({ fenceEnd(230, ROOM.Y0, 13.4) }),
							}),
							[SET.Walls] = table.freeze({
								table.freeze({ fenceEnd(185, ROOM.Y0, 13) }),
								table.freeze({ fenceEnd(185, ROOM.Y1, 13) }),
								table.freeze({ fenceEnd(ROOM.X0, 195, 13) }),
								table.freeze({ fenceEnd(ROOM.X1, 200, 12.6), fenceEnd(ROOM.X1, 200, 15.4) }),
								table.freeze({ fenceEnd(ROOM.X0, 145, 13) }),
								table.freeze({ fenceEnd(ROOM.X1, 140, 12.6), fenceEnd(ROOM.X1, 140, 15.4) }),
							}),
						}),
					}),
					-- KICK WAVE: the DJ's fan (row 0), its REDUCE MOTION thinning, and the side lasers' crossings
					KickFan = table.freeze({
						Z = 14,
						Lasers = table.freeze({
							[SET.Booth] = each(KICK_BOOTH),
							[SET.Stacks] = each({ { 124, 110 }, { 236, 250 } }),
						}),
					}),
					KickFanThin = table.freeze({
						Z = 14,
						Lasers = table.freeze({
							[SET.Booth] = each(KICK_THIN),
							[SET.Stacks] = each({ { 124 }, { 236 } }),
						}),
					}),
					KickCross = table.freeze({
						Z = 14,
						Lasers = table.freeze({ [SET.Walls] = crossings({ -4, 0, 4 }) }),
					}),
					KickCrossThin = table.freeze({
						Z = 14,
						Lasers = table.freeze({ [SET.Walls] = crossings({ -3, 3 }) }),
					}),
					-- BURST: the DJ's 24-beam fan, and the side lasers' rungs (rows 1 and 2 straight across, row 3
					-- crossing by the back wall)
					BurstFan = table.freeze({
						Z = 14,
						Lasers = table.freeze({
							[SET.Booth] = each(runs(226, 134, 16, 4)),
							[SET.Stacks] = each({ { 128, 120, 112, 104 }, { 232, 240, 248, 256 } }),
						}),
					}),
					BurstRungs = table.freeze({
						Z = 14,
						Lasers = table.freeze({
							[SET.Walls] = table.freeze({
								turns(CROSS[1], { -3, 3 }),
								turns(CROSS[2], { -3, 3 }),
								facing({ 12.6, 15.4 }),
								facing({ 12.6, 15.4 }),
								facing({ 12.6, 15.4 }),
								facing({ 12.6, 15.4 }),
							}),
						}),
					}),
					-- CANOPY: the DJ's sheet, five beams a Booth laser, its far ends from FarLow (the figure's value 0)
					-- to FarHigh (1), FarHigh lowered to the room's headroom under the overhead rig where that binds
					-- (LaserCoordEclipse.canopyTop); REDUCE MOTION holds them at FarHeld
					CanopySheet = table.freeze({
						FarLow = 12.5,
						FarHigh = 15.5,
						FarHeld = 13,
						Lasers = table.freeze({
							[SET.Booth] = each(runs(235, 125, 20, 5)),
						}),
					}),
					-- RISER: every laser passes the meeting point Radius to one side at the figure's value 1 (0: on it),
					-- at most Reach of its own distance from the point, ending on the walls at Z
					EclipseIris = table.freeze({ Radius = 16, Reach = 0.85, Z = 13.5 }),
					-- the stadium: the deck's fans up and out (each beam Offsets off the laser's bearing, Rise up, its
					-- target Run out), RISER's iris over the stage (Radius at value 1, passing the stage at height Z) and
					-- CANOPY's tent (the outer ring's beams Pans to one side of the line to the stage, Dip below level,
					-- the target Run out)
					DeckFan = table.freeze({ Offsets = table.freeze({ -10, 10 }), Rise = 40, Run = 110 }),
					DeckFanWide = table.freeze({ Offsets = table.freeze({ -14, 0, 14 }), Rise = 40, Run = 110 }),
					StadiumIris = table.freeze({ Radius = 110, Z = 70 }),
					CanopyTent = table.freeze({ Pans = table.freeze({ 25, 45 }), Dip = 12, Run = 50 }),
				})
			end)(),
		}),
	}),
	-- the engine's rules (Show/Laser: LaserPlan, LaserFrame; brief 51 items 1, 22, 29, 51, 52, 56, 57, 61, 66, 79 and
	-- 92): beats are a beat's share, angles degrees
	Engine = table.freeze({
		-- beams lit at once outside a peak drop's burst, by Kit.ShowVenues id (item 1: about 40; item 51: about 24)
		BeamCap = table.freeze({ [Kit.ShowVenues.hanmadang.Id] = 40, [Kit.ShowVenues.eclipse.Id] = 24 }),
		AccentShare = 1 / 4, -- a drop's accent layer: at most this share of the lit lasers (item 29)
		-- beams lit at once by section class (brief 55 items 9 and 18); builds and drops take BeamCap
		CalmBeams = 12, -- calm sections, intros and rests: slow shapes
		GrooveBeams = 16, -- main sections (the steady groove): one neighbour group's lasers
		IntroLevel = 1 / 2, -- an intro's faint ceiling, a share of full level (item 57)
		BetweenLevel = 1 / 2, -- the slow halo between tracks (item 56)
		ReduceFadeBeats = 4, -- REDUCE MOTION's ceiling fades to its new colour over this many beats (item 52)
		-- brief 76 item 16 (the user: "Every laser, 1 beam each"): main sections' venue-wide fan moves use every laser at one
		-- beam each, within the main sections' beam budget; false keeps the one-group rule (Engine.GrooveBeams)
		MainAllLasers = true,
		-- brief 76 item 17 (the user: "Downbeat hit is exempt"): a drop's full-room downbeat hit may light the whole rig at
		-- once, under the peak burst's whole-rig exemption; false holds it to Engine.BeamCap. The strobe lattice and every
		-- other shape stay within the caps either way (item 12)
		DownbeatHitWholeRig = true,
		-- brief 76 item 2 (the user: "By section energy"): how fired beams burst on and off by phase (Show/Laser/LaserFire),
		-- in beats unless named. Intro and calm stay steady and take none of these
		Fire = table.freeze({
			-- brief 76 item 24 (the user: "Hold, with drop peaks"): a flash holds at least about 4 frames and a burst fills
			-- about two-thirds of its gap, so beams read solid; a drop's first bar goes as fast as a flash can still be seen,
			-- about 3 frames on. Every length in seconds is its frames over FramesPerSecond (LaserFire)
			FramesPerSecond = 60, -- the frame rate a hold is counted at, the display's
			HoldFrames = 4, -- the least a burst, or any laser's flash, lasts, in frames
			PeakHoldFrames = 3, -- the least a burst lasts in a drop's first bar, in frames
			OnShare = 2 / 3, -- a burst's share of its gap; an off follows each on
			-- brief 76 item 25 (director d2's reading of item 24): besides the beat's halvings (1, 1/2, 1/4, ...), a drop's
			-- first bar may step by these divisors of a beat (thirds and sixths), still on the beat
			PeakDivisors = table.freeze({ 3, 6 }),
			-- main: one burst every this many beats (item 2: "beams fire on every beat or half-beat"); starting value
			EveryBeats = table.freeze({ Main = 1 / 2 }),
			-- a build's gap between bursts at its first bar and at its last (item 2: "the firing speeds up bar by bar through
			-- the build"; item 20: per bar); starting values
			BuildEveryBeats = table.freeze({ From = 1, To = 1 / 4 }),
			-- a drop's bursts a second per laser (item 2: "rapid bursts up to the flash limit"): the flash limit itself
			DropBurstRate = Kit.Detail.FLASH_CAP_RATE,
		}),
		-- brief 76 item 9 (the user: "Brighter, snappier, a touch thicker"): a downbeat hit's flare "briefly brighter and
		-- about 1.5 times thicker before settling" (BeamOut.flare)
		Flare = table.freeze({
			Bright = 1.5, -- the beam's brightness at the flare's height, a multiple of its own; starting value
			WidthScale = 1.5, -- the beam's width at the flare's height, a multiple of its own (item 9: "about 1.5 times thicker")
			Beats = 1 / 4, -- the flare's length from the downbeat until it settles; starting value
		}),
	}),
})
-- The show coordination layer's values (brief 85, studio/club/client/Show/Coord): one sub-table per package. Read by
-- the club clients' Coord modules alone; no Build or context constructor and no show compile reads it (it is not a
-- numerics Kit read). The bar and the phrase are Kit.ClubLife's BarBeats and PhraseBeats, the beam caps
-- Kit.LaserEngine's, the flash cap Kit.Detail.FLASH_CAP_RATE: none is copied here.
--   Grid     SongGrid: StepBeats, the finest step any rate takes (a sixteenth note); ReduceFadeBeats, the shortest
--            level fade REDUCE MOTION allows
--   Orders   FixtureOrders, by venue id: Rows (ECLIPSE's rows by distance from the DJ), Quarters (its four arcs round the
--            room), Stations (CAROUSEL's stops: each Quarters' arc takes Stations / Quarters stations) with StationsLeave
--            (site ids in none) and Fence (its
--            laser ids by station), Blocks (the stadium's slices, one per pylon), RingEdges (the stadium's rings'
--            upper radii; ECLIPSE's Rings count cuts a layer's rings at its radius gaps instead) and
--            RingSort (a ring's order: CoordNames.SortKey values, the first key deciding), and Tie
--            (the share of plan extent under which two sites count as the same distance)
--   Phase    PhaseRule's values
--   Heads    HeadLooks' and MovePlan's values
--   Landing  LandingLights (item 6; Enabled switches it, on since brief 85 item 26): a real SpotLight at
--            Angle degrees (60 or more: narrower ones light the floor in grid steps as they move), shadowed when Shadows,
--            on the beam's line r / tan(Angle / 2) back from its hit; at most Budget a player, the spots nearest the
--            player's character; Brightness its default, BrightnessMax the most any pattern sets; Range reaches the
--            pool's rim (distance / cos(Angle / 2)) plus RangeMargin studs; a spot beyond the budget keeps the drawn
--            pool at DrawnPoolTone of its strength; ECLIPSE's heads land a pool of EclipseRadius studs whatever their
--            own cone (the design's held pool, which the real light lights in place of the lens light's wash); a light
--            never stands behind its fixture: it keeps LensClear studs in front of the lens, opening wider than Angle
--            to cover its pool from there
--   Pattern  PatternSlot: Enabled lets the slot play a pattern (on, brief 85 item 26; off, every show path plays
--            without patterns)
Kit.ShowCoord = table.freeze({
	Grid = table.freeze({
		StepBeats = 1 / 4,
		ReduceFadeBeats = 4,
	}),
	Orders = table.freeze({
		[Kit.ShowVenues.eclipse.Id] = table.freeze({
			Rows = 4,
			Quarters = 4,
			Stations = 8,
			Rings = 2, -- the strobes' inner and outer rings, each by azimuth
			RingSort = table.freeze({ "azimuth", "id" }),
			-- CAROUSEL's laser stations by beam side, one list of laser ids a station (spec e_fence): FRONT with the
			-- first quarter, then NE, the second quarter's, NW, the third's, SW, the fourth's, SE
			Fence = table.freeze({
				table.freeze({ "Stacks1", "Stacks2" }),
				table.freeze({ "Walls4" }),
				table.freeze({}),
				table.freeze({ "Walls3", "Walls2" }),
				table.freeze({}),
				table.freeze({ "Walls1", "Walls5" }),
				table.freeze({}),
				table.freeze({ "Walls6" }),
			}),
			-- site ids in no station: the DJ light and the LED wall only hold in CAROUSEL (the inner ring and the corona
			-- stand on the centre and are in none)
			StationsLeave = table.freeze({ "dj", "wall" }),
			Tie = 1e-6, -- plan rounding, as LaserFieldLayout's tie share
		}),
		[Kit.ShowVenues.hanmadang.Id] = table.freeze({
			Blocks = true,
			-- upper radius bounds from the stage, between the spec's rings: deck r 32 | inner laser ring r 53 | LED bars
			-- r 67 | head ring r 89 with LED r 98 | head ring r 115 with LED r 122 | head ring r 139 with the outer
			-- laser ring r 145 | pylons r 165 to 183 | rim and washes r 220
			RingEdges = table.freeze({ 42, 60, 77, 105, 130, 155, 200 }),
			RingSort = table.freeze({ "radius", "azimuth", "id" }),
			Tie = 1e-6,
		}),
	}),
	Phase = table.freeze({}),
	-- the named head looks by venue (HeadLooks; brief 85 item 6): ECLIPSE's Room (the share of the way its crown and
	-- spread move pools in and out from the floor centre); the stadium's Bowl, figures round the stage, radii in studs and
	-- turns in degrees, by ring from the stage out
	Heads = table.freeze({
		[Kit.ShowVenues.eclipse.Id] = table.freeze({ Room = table.freeze({ Share = 0.3 }) }),
		[Kit.ShowVenues.hanmadang.Id] = table.freeze({
			Bowl = table.freeze({
				Rings = table.freeze({ 70, 105, 140 }),
				Pylon = 190,
				PylonTurn = 6,
				One = 120,
				OneTurns = table.freeze({ -7.5, 0, 7.5 }),
				Tight = 100,
				SpiralTurns = table.freeze({ 0, 4, 8 }),
				Meet = 30,
			}),
		}),
	}),
	Landing = table.freeze({
		Enabled = true,
		Angle = 60,
		Shadows = true,
		Budget = 64, -- the user: "bump limit to 64 shadowed lights"
		Brightness = 6,
		BrightnessMax = 10, -- faces never blow out
		RangeMargin = 2,
		DrawnPoolTone = 0.5, -- starting value
		EclipseRadius = 8, -- the design's ECLIPSE pool (docs/detail-notes/85-coordinated-firing/INDEX.md "Landing light")
		LensClear = 1, -- studs: clear of the lens's own front, so the fixture's body never shadows its landing light
	}),
	Pattern = table.freeze({
		Enabled = true,
	}),
})
-- The haze's swell into each drop in both venues (brief 51 items 28 and 71, studio/club/client/HazeSwell.luau, on
-- Kit.LaserEngine.Sections' section map): it rises over a build's last bar to the venue's own top and eases back after
-- the drop. Client only: no Build or context constructor and no show compile reads it.
Kit.HazeSwell = table.freeze({
	EaseBars = 3, -- bars after the drop's downbeat the swell takes to ease back to the haze's own level (item 28: 2 to 4)
})
-- The stadium's ring LED patterns (brief 57, studio/club/client/StadiumLedPatterns.luau): the 30 ring runs' own patterns
-- on a frame with no room row or a flat one (FlatSpread), stepped with the music on Kit.LaserEngine.Sections' section map. A level is a panel's glow
-- (ClubRigLed's: Transparency LED_DIM * (1 - level)). Client only: no Build or context constructor and no show compile
-- reads it.
Kit.StadiumLedPatterns = table.freeze({
	PatternBars = 2, -- bars each pattern runs before the next in its energy step's list, so changes fall on bar lines
	-- beats a pattern step takes (one odd and even swap, one sector, one ring) in each energy step: calm slow, the groove on
	-- the beat, a build from the beat up (BuildFold), a drop twice a beat
	StepBeats = table.freeze({ Calm = 2, Groove = 1, Build = 1, Drop = 1 / 2 }),
	ChaseSteps = 4, -- pattern steps a chase takes to lap its ring: a bar on the groove's beat
	ChaseArc = 1 / 6, -- the share of a turn the chase's lit arc spans: one sector
	BuildFold = 2, -- a build's rate multiplies by this at each build step, held so no run steps past the flash cap
	Low = 0, -- an unlit sample's level: the panel at LED_DIM, dim, not dark
	CalmPeak = Kit.Detail.LED_BASE, -- the calm chases' lit level: dim
	Peak = Kit.Detail.LED_PEAK, -- every other step's lit level and a drop hit's, the walls' peak: never full
	Hold = Kit.Detail.LED_BASE, -- the drop's unison hold, under Peak so each drop hit's flash reads
	-- a flash, which the per-run flash limit counts: a sample rising within one frame from at most FlashFrom to at least
	-- FlashRise (halfway from the rest to the peak)
	FlashFrom = Kit.Detail.LED_BASE,
	FlashRise = (Kit.Detail.LED_BASE + Kit.Detail.LED_PEAK) / 2,
	-- a room row whose ring runs' means (each run's samples averaged) lie within this spread is flat, alike round the bowl
	-- (as a path field paints every run): the ring runs play their patterns instead, and the room's levels stay on the
	-- walls, bars and reveals
	FlatSpread = 0.02,
})
-- The stadium wall's lines between shows (brief 56 items 57 and 69, StadiumStrips.breathe, driven by RigStadium): from dusk
-- while the venue's event is off they glow dim and rise and fall slowly in their built Tower white. A level is a share of a
-- line's built light (Transparency built + (1 - built) * (1 - level)). Client only: no Build or context constructor and no
-- show compile reads it.
Kit.StadiumBreath = table.freeze({
	Low = 0.25, -- the breath's floor and the steady level under reduce motion: a dim glow, about a show's unlit panel (LED_DIM)
	High = 0.6, -- its crest: about a show's peak (LED_PEAK through LED_DIM), so between shows never outshines a show
	Period = 7, -- seconds of one breath, floor to floor: a slow resting breath (item 57's "slow breathing")
	Steps = 20, -- levels across the swing: a step too fine to see, and a line written only when its step changes
})
-- The players' DJ lines (brief 61 items 70 to 72, 153.1 and 159; DalbitMix): MusicAreaAttribute is the Player attribute the
-- server (DalbitMix's Mix) keeps true, every MixLineConfig.Tick, while the player's character is in a music area with a DJ
-- line (the hall's music zone, MixConfig.Audio.HallZone; ECLIPSE and HANMADANG join with their lines) and the player is not
-- on its decks (MixLineDisc.shown: the DJ, a B2B guest and the outgoing DJ use the DJ panel), and nil otherwise; the DJ
-- LINE disc, EdgeName in Kit.Display.EdgeButtons, shows by it (EdgePresence). Read by DalbitMix and its clients, no Build.
Kit.DjLine = { MusicAreaAttribute = "InMusicArea", EdgeName = "DjLine" }
-- The line's cards (MixLineHud) draw over the open edge panels: the call-up stays on top for its call (item 165.2)
Kit.DjLine.CardDisplayOrder = Kit.House.HudDisplayOrder + 1
-- The DJ LINE disc and its panel on the screen (brief 61 items 159 and 165; docs/detail-notes/61/dj-ui/
-- DjLine.dc.html and PhoneDjLine.dc.html, whose Build notes are the rules): sizes are px at ReferenceHeight on Kit.Display's
-- grid, drawn by ReplicatedStorage.DalbitPlayer.DjLine and laid out by ReplicatedStorage.DalbitMix.MixLinePanelLayout; the rest of the look is
-- Kit.Display's. Read by those clients alone, no Build.
do
	local U = Kit.Display.Unit
	Kit.DjLine.Look = table.freeze({
		-- the panel at scale 1 with its edge line; on desktop and tablet it grows in whole Units to its widest row
		PanelWidth = 80 * U,
		TitleHeight = 6 * U, -- a TITLE row: MessageTextSize words with a clock at its right (SKIP DJ?, YOU'RE UP, a result)
		ItemHeight = 5 * U, -- a label and its value, or one line at ChipTextSize (NEXT JOON, LEAVE DJ LINE?, LOADING)
		StackedGap = U, -- on a phone, a value too wide for its row stands this far under its label, right-aligned
		PhoneShortSide = Kit.Display.PhoneShortSide, -- a phone's short side, px (Kit.Display's, the boards' breakpoint)
	})
end
-- Kit.DjScreens: the DJ screens' meter and waveform (the module KitDjScreens, run here).
local applyDjScreens = require(script.Parent.KitDjScreens)
applyDjScreens(Kit)
-- a rail spot's key in Claims: this with the spot's index, ClubSpots.railKey's prefix for ECLIPSE (the guest test,
-- studio/club/tests/guest.luau, checks the two agree)
Kit.ClubLife.GuestSet.RailKey = Kit.ClubLife.Venue .. ":Rail:"

-- The Sky Garden: its Korean and English names (the user's round 2: place names; the English is the jeongja tablet
-- place's MENU title, held to WhereNameMax below), and its pavilion's (the jeongja's) tablet place, as Kit.Cart's: Place,
-- its menu place (Kit.Food.Menu.Places), and Key, the place's table key
Kit.SkyGarden = table.freeze({
	Name = table.freeze({ ko = "하늘정원", en = "SKY GARDEN" }),
	Place = "Jeongja",
	Key = "Jeongja_1",
})

-- the sky car bay bar's tablet place, the bay it stands in and its MENU title (Kit.SkyCar.Bar, set with the sky car's
-- values below; Kit.Food.Menu.PlaceNames takes its Name, the bays' build reads it there statically): held
-- here because Kit.Food.Menu and the roster zones after it read it before Kit.SkyCar exists
local SKY_CAR_BAR = table.freeze({ Place = "SkyBar", Key = "SkyBar_1", Bay = "Moonlight", Name = "SKY CAR BAR" })
-- the sky car bays' staff post key (Kit.Npc.SkyCar.Post, set with the sky car's values below): held here because the
-- roster's bay entries name it before Kit.Npc.SkyCar exists
local SKY_CAR_POST = "SkyCarBay"

-- The passenger lifts (phase 5o, docs/detail-notes/5o/lifts.md): six cars in two banks of three behind the lift
-- lobbies' doors, one dispatch per bank (studio/lifts/Dispatch.luau), run by ServerScriptService.DalbitLifts (Lifts,
-- started by LiftServer; LiftBuild builds the cars, call panels and landing displays into Workspace.DalbitLifts at
-- server start) and drawn on each client by ReplicatedStorage.DalbitLifts.LiftClient (the doors' slide, the displays,
-- the HUD). Phase 6a's NPC parties ride them through Lifts.arrive and Lifts.depart; the keys 6a reads (Floors' z and
-- lobby, MAIN, LOWER, DoorName, SlideTime, OpenHold, Step, SpotGap, SpotRow) keep 6a's values.
-- Floors by key (the key is what the displays and the HUD show): each with its level z, its lift lobby (a dotted path
-- under Workspace.Dalbit.Building; a floor whose lobby is not built yet is left out of the lifts until it is), and its
-- Korean and English names (the user's round 2: place names), and short, a one-word English name where en is
-- longer (the sky panel's teleport chips). n, the number a floor counter runs by, short where it is unset (en) and
-- the staff teleport's spot are set below.
Kit.Lifts = {
	Floors = {
		["150"] = {
			z = Plan.Z_LOWER,
			lobby = "Core.CoreLower.LiftLobby",
			ko = "아래층",
			en = "LOWER",
			framed = true,
		},
		-- the lower floor
		["151"] = { z = Plan.Z_MAIN, lobby = "Core.CoreMain.LiftLobby", ko = "달빛", en = "MOONLIGHT", framed = true },
		-- the main floor, where players spawn
	},
	-- framed: the floor's lift doors have architraves (Circulation.lobby's LiftFrame, LIFT_FRAME_W wide and
	-- LIFT_FRAME_D proud of the lobby wall), so the held strip (HeldStrip) sits on them; elsewhere on the wall
	MAIN = "151", -- the main floor's key: every car's home floor at server start
	LOWER = "150", -- the lower floor's key
	STREET = "G", -- the street floor's key: where the house's parties come in from and leave to by lift
	DoorName = "LiftDoor", -- the door leaves' name in each lobby (Build/Core.luau); each slides the half of the
	-- door it shuts and COPLANAR_SET (LiftBuild.slide)
	-- the seam between a lift door's two leaves, landing (Walls.door's seam option) and car (LiftBuild): the leaves
	-- stand w apart and a strip of finish fills the gap on the first leaf's meeting edge, d back from both of the
	-- leaf's faces, so the shut pair reads as two leaves (a dark reveal d deep) and leaves no sightline through; it
	-- slides with its leaf. name is the strip's (not ending in Door: Lifts finds the landing leaves by DoorName)
	Seam = { name = "LiftSeam", w = Kit.Detail.SEAM_W, d = Kit.Detail.RECESS, finish = Kit.Finish.LiftDoorSeam },
	SlideTime = 1, -- seconds a door's leaves take to slide open or shut (the dispatch's door time)
	OpenHold = 90, -- seconds past its call's timeout an arriving party's car stays reserved at most for it
	-- to come out: past a walk from it (Kit.Npc.WalkPatience) and a regroup
	BoardHold = 12, -- seconds the doors wait at most on a leaving party's step in (Lifts.depart's hold; it
	-- ends once everyone is aboard, or at once on a rider's floor or close request): a party
	-- of six strolls in from its lobby spots well within it. Past it the doors close with
	-- whoever is aboard and the rest take the next car, so no NPC holds a car for long
	ExitHold = 12, -- seconds a landed party's doors stay held at most for its step out (Lifts.depart's
	-- landed hold; it ends once no NPC is in the cab, or at once on a rider's floor or close
	-- request): a party of six strolls out as it strolls in (BoardHold). Past it the doors
	-- close and any guest still in the car is set out in front of them (Life), so a player
	-- riding with the party is never kept there
	StrandTimeout = 20, -- seconds a car that has arrived with a player still aboard (no car call left) keeps its
	-- doors open for them at most, from their opening (the user's choice, brief 18 item 43:
	-- streaming lag can freeze a rider for a while); then the server sets every player
	-- still aboard out in front of the doors (Lifts.front) and the car is free again
	ArrivalLoadMax = 10, -- seconds a car that has landed loading keeps its doors shut at most, from the ride's
	-- end: while a player aboard has not reported the destination streamed in (LiftClient's
	-- Loaded, LoadQuiet) and its carried NPCs and trays settle (SettleHold): the user's
	-- choice (brief 18 item 44a; brief 26 item 12: a slow device never waits longer); the
	-- HUD shows Hud.LoadingText meanwhile
	LoadQuiet = 0.5, -- seconds a rider's client watches Workspace for the stream-in to end (brief 26 item 12):
	-- once its car's landing at the destination has streamed in, the destination counts as
	-- loaded when fewer than LoadQuietMost instances arrived in the last LoadQuiet. Many
	-- replication batches long (one a network frame), so a gap between two batches of a
	-- stream-in never reads as its end; well inside the shortest ride (RideNear), so a
	-- destination already streamed in reports loaded long before the ride's end
	LoadQuietMost = 300, -- instances in LoadQuiet that still count as quiet: the house's ongoing traffic, an NPC
	-- body or two (a rigged Humanoid with its clothes and accessories, some 100 to 200
	-- instances) or a few dishes. An arrival's stream-in (builder3's measurement, G to 150:
	-- 36,397 instances in the 2 s after the ride's end) brings about 30 times that in a
	-- LoadQuiet, still three times it on a device ten times slower
	SettleHold = 1, -- seconds a car's doors stay shut past the NPC riders' placing before they open (brief
	-- 26 item 11, the user: every rider stands in the car before its doors open): the
	-- carried riders and trays from the ride's move (the car lands loading, the HUD showing
	-- Hud.LoadingText), an arrival's party from ticket.open (Life calls it once every guest
	-- stands idling in the shut car). It covers the bodies' replication to every client and
	-- their idle track's first blend, a few network round trips and an animation's fade in:
	-- a second, short enough not to read as a stalled car. Below ArrivalLoadMax (asserted at
	-- Lifts.start), which still caps a landing
	Step = 2, -- studs from the door line where the first row of spots stands: clear of the sliding
	-- leaves
	SpotGap = 3, -- studs between spots: a 1.2x body is about 2.4 wide, plus a little room
	SpotRow = 3, -- spots a row: a party of six stands in two rows
	-- names (the protocol between LiftBuild, Lifts and LiftClient)
	Folder = "DalbitLifts", -- Workspace's folder of cars and landings, named as the scripts' folders
	CarName = "Lift", -- car i is CarName .. i, i in Build/Core.luau's door order (the west bank from the
	-- south, then the east bank from the south)
	Banks = { "West", "East" }, -- the banks in that order, LIFTS_PER_BANK cars each, each with its own dispatch
	LeafTag = "LiftLeaf", -- CollectionService tag on every landing and car door leaf and seam strip the clients
	-- slide
	DisplayTag = "LiftDisplay", -- CollectionService tag on every LED floor display, a landing's and a car's
	CallTag = "LiftCall", -- CollectionService tag on every landing call panel: each client turns its prompt off
	-- while the player is in a car
	PlayerAttribute = "LiftCar", -- a player's attribute: the car their character is in, or nil
	PromptText = "CALL LIFT", -- the call panels' ProximityPrompts' action; each prompt's ObjectText names its way
	-- (Ways)
	-- each way's call prompt's keys (Enum.KeyCode names; Ways' 1 up, -1 down): a key of its own, so both of a panel's
	-- prompts show at once (a ProximityPrompt's default Exclusivity shows one prompt a key) and a press calls one way: E
	-- (Roblox's prompt key) up and Q down, photo mode's fly up and down (Kit.PhotoMode); a gamepad's X (the prompt
	-- default) up and Y down
	CallKeys = { [1] = { key = "E", pad = "ButtonX" }, [-1] = { key = "Q", pad = "ButtonY" } },
	HeldAttribute = "DoorHeld", -- a car's state attribute (ReplicatedStorage.DalbitLifts.Cars.<car>, bool) the held
	-- strips watch: true while its doors are held open (an NPC party's hold, a reserved
	-- car, a reopen, open past the dwell), false once they start to close; LiftClient
	-- pulses the strips while it is set
	HeldTag = "LiftHeldStrip", -- CollectionService tag on every held strip's member (LiftBuild), with LiftCar and,
	-- at a landing, LiftFloor
	HeldPulse = 1.2, -- seconds a held strip's pulse takes, dark to amber and back: an unhurried throb that
	-- reads as a warning, not an alarm
	HeldStrip = { w = 0.08, t = 0.04 }, -- the amber LED strip round each lift door (landing and car), w wide and t
	-- proud: on a framed floor along the middle of the architrave's face, elsewhere tight
	-- round the opening on the wall's face (the car's front wall inside); jambs from the
	-- floor and the head, a Kit.trimRun. Dark (Finish.LiftHeldOff) until LiftClient pulses
	-- it to LiftHeldLit while its car's HeldAttribute is set
	InvertStates = "Opening,Open", -- the door states (comma-separated) in which a car's displays take Kit.Display's
	-- inverted look: the landing's while the car stands there, and the car's own; the
	-- doors opening or open, waiting for passengers, until they start to close
	CallDistance = 10, -- studs from the player to a call panel's prompt (its MaxActivationDistance, the
	-- ProximityPrompt default); Kit.Seats.CallClear keeps sit prompts out of its reach
	GroundN = 0, -- the street's number for the floor counters: G counts as floor 0 (the user)
	-- the ride and the doors (the user's round 1: short and seamless)
	RideNear = 4, -- seconds between adjacent floors (150 and 151): one storey, a short hum
	RideFar = 9, -- seconds for every longer ride: the user's 8 to 10 s while the counter runs
	NearFloors = 1, -- floor numbers apart that still count as a near ride
	Dwell = 5, -- seconds the doors stand open: a party of six steps in at a stroll
	DoorHoldMax = 30, -- seconds a body standing in a doorway keeps the doors open at most, from stepping into
	-- it (the user's choice, brief 18 item 44c): it counts as holding till Dwell short of
	-- this, so the dwell it last restarted ends here and the doors close; it holds again
	-- only after leaving the doorway and coming back. Nobody is pushed; the NPC tickets'
	-- holds (BoardHold, ExitHold) are their own
	ReopenLimit = 3, -- reopens per closing for someone in the door line: a party trickling in still boards,
	-- a doorway crossed back and forth cannot hold a car for ever
	Scan = 0.1, -- seconds between occupancy and door-line scans and NPC ticket polls: a running player
	-- (16 studs/s) moves 1.6 studs, less than the doorway is deep (LOBBY_WALL + CarGap +
	-- CarFront)
	-- the car (built at its shaft behind its lobby door: Lifts.shaft)
	CarGap = 0.1, -- running clearance between a car and its shaft's walls: a sill gap of about 3 cm
	CarWall = Kit.Detail.LEAF_T, -- the cab's side and back walls: stainless panels as thin as a door leaf, so the cab is as
	-- roomy as the shaft allows
	CarFront = Plan.LOBBY_WALL, -- the cab's front wall, as thick as the lobby's: its leaves slide into it as the
	-- landing leaves slide into theirs
	CarFloorT = Kit.Detail.LOBBY_CEILING_T, -- the cab's stone floor: as thick as the lobby's ceiling slab
	CarH = (Plan.LOBBY_H + Plan.DOOR_H) / 2, -- the cab's height, its floor to its ceiling's underside: midway between
	-- the house's door head and the lobby's ceiling, so the cab reads lower than the lobby
	-- it opens onto; its front wall fills the height over its door (Plan.LIFT_DOOR_H)
	CarCeilingT = Kit.Detail.LOBBY_CEILING_T, -- the cab's ceiling slab, as the lobby's
	DiffuserInset = 1.5, -- the ceiling diffuser stops this far from the cab's walls: a lit panel in a stainless border
	DiffuserRing = 0.2, -- the brass frame round the diffuser, this wide
	RailZ = 3, -- the brass handrail's top above the cab floor: about 0.9 m
	RailW = 0.2, -- its square section
	RailSet = 0.3, -- its back off the wall face: room for a hand
	CarPanel = { t = 0.1, z = 4.5, pad = 0.35, columns = 2 }, -- the cab's operating panel on the front wall beside the
	-- doors: a mirror of the HUD, which works the lift. A button per live floor in a grid of
	-- columns, the highest floor first, filled row by row from the rider's left (a part
	-- row is the bottom one, from the left), over a row of door open (first column) and
	-- door close (last column): t proud, its centre z above the cab floor at hand height,
	-- pad from its outline to the outermost buttons' centres; its width and height follow
	-- from the buttons (a Button.pitch a column and a row)
	-- the landings (on every floor whose lobby is built, against the lobby's lift walls)
	-- a bank's call panel on its wall between its first two doors (the service lift's beside its door): w along the
	-- wall, t proud. Its buttons are centred z above the floor at hand height: an up button over a down one a
	-- Button.pitch apart (the up one left off the top floor, the down one off the bottom), each way's lit while its hall
	-- call waits. The faceplate's foot is h / 2 under z. Over the buttons, led.gap clear of the upper ring's top as a
	-- two-way panel's stands (so every panel has one outline), the LED window (brief 26 item 3, the user: "The small LED
	-- panel is ABOVE the call lift button"): led.h tall, led.inset in from the bezel at its sides, the faceplate's top
	-- led.inset over it; a screen inset in the faceplate as a display's (Finish.LiftScreen, COPLANAR_SET proud of the
	-- glass) with a self-lit SurfaceGui, a line per way the panel offers (the up line over the down, a one-way panel's
	-- line centred), each one row (brief 26 item 9, the world-display rule in docs/ops/rules.md): the way's arrow and
	-- the assigned car's number (Kit.Lifts.Numbers) after it, LiftGui.ledRows' layout. Its spacing is in Kit.Display's
	-- Unit at the displays' resolution (Display.pps; LiftBuild scales it to led.pps, so a unit is one length in studs on
	-- every lift display): margin inside the window's edge, rowGap between the two lines, space between the arrow and
	-- the number. The arrow is as tall as the digits (Display.cap of their size) and every line as tall as a two-way
	-- window's, so every LED's arrow and digit are one size; the digits as large as that fits. The number in LabelFont
	-- at led.numberWeight (brief 26 item 8, the user: "Bold LED digits", so a 1 reads as a figure, not a bracket; the
	-- displays keep LabelFontWeight)
	CallPanel = {
		w = 1,
		h = 2,
		t = 0.1,
		z = 4,
		led = {
			h = 0.6,
			gap = 0.12,
			inset = 0.12,
			numberWeight = "Bold",
			margin = Kit.Display.Unit, -- a unit: the window is small and its glass border (inset) frames it already
			rowGap = Kit.Display.Unit, -- the two lines a unit apart: two rows of digits as large as the window holds
			space = Kit.Display.Unit, -- the arrow a unit clear of its number: one reading, "▲ 3"
		},
	},
	CallPrompt = 1, -- each call prompt's attachment, this far past the call panel's edge: the up prompt's over
	-- its top edge, the down prompt's under its foot, so each stands on its own button's side,
	-- clear of the buttons' rings and the LED, whose lit and dim state reads
	-- the button plates' parts (both panels): a black glass faceplate (Finish.LiftButtonPlate) in a brass bezel, and
	-- flush round buttons, each a cap (Finish.LiftButton) with its LED mark (a SurfaceGui on the cap, Kit.Display's
	-- Led, dimmed by LedDim until lit) in a thin ring (Finish.LiftButtonRing at rest, LiftButtonLit lit). The ring
	-- stands COPLANAR_SET proud of the glass and the cap COPLANAR_SET proud of the ring: flush to the eye, never
	-- coplanar
	Bezel = 0.03, -- the bezel's width round the faceplate's outline; it stands COPLANAR_SET prouder than
	-- the glass inside it
	Button = {
		r = 0.15, -- a cap's radius: 0.3 across, about a fingertip's press
		ring = 0.03, -- the lit ring's width round the cap
		pitch = 0.5, -- between buttons' centres, across and up: a ring's width clear of the next ring
		-- several times over
		mark = 0.7, -- the mark's box (a floor key, a door symbol drawn in dots), a share of the cap's width:
		-- inside the cap's circle (its inscribed square is 0.707 of it)
		arrow = 0.4, -- a call button's arrow (LiftGui's triangle): its height, a share of the cap's width, so
		-- it reads as a lift lantern's arrow with the black cap round it
		pps = 4 * Kit.Detail.WORDMARK_PPS, -- the marks' SurfaceGui pixels per stud: a cap is a few tenths of a stud
		-- across, so the signs' resolution would draw a mark in about ten pixels; four times
		-- it keeps it sharp at arm's length
	},
	-- the LED floor displays (LiftBuild: over every landing door and over each car's doors inside): a black glass
	-- faceplate in a brass bezel, as wide as the door, with a black screen inset in it carrying the digits (a
	-- SurfaceGui; brief 26 items 2 and 9): one row, read left to right (the user: "Text should be on 1 row, not
	-- stacked ... There should be margin and padding between sections and within sections"; the world-display rule in
	-- docs/ops/rules.md): the car's section, its number (Kit.Lifts.Numbers) with a small CarUnit after it; a thin rule;
	-- the floor's section, the direction arrow (its column kept while it is hidden, so the row never moves), the floor's
	-- figure with a small FloorUnit after a numeral (none after G: LiftGui.floor) and the floor's Korean and English
	-- names, every text on one baseline. LiftGui.displayRow lays it out from the texts' measured widths
	-- (LiftBuild.measure) over every live floor, every car number and every figure a ride passes, so it is the same for
	-- every floor and never reflows. Its spacing is in Kit.Display's Unit, px of the screen's SurfaceGui (at pps):
	-- margin inside the screen's edge, pad inside each section, ruleGap either side of the rule (equal), space between a
	-- section's pieces, unitGap from a number to its unit. The type is one scale (type, shares of the car number's size)
	-- as large as fits the row on the widest names and the screen's height, the car's number the largest. The landing
	-- display's foot (z0) is set below the table
	Display = {
		gap = 0.15, -- its foot clear over the car's door head or the landing door's architrave
		h = 1.7, -- the faceplate's height: the row read across the lobby, clear under the car's ceiling
		-- (CarH)
		t = 0.1, -- the faceplate's glass, proud of the wall
		inset = 0.1, -- the screen's edge in from the bezel's, all round: a black glass border
		pps = 2 * Kit.Detail.WORDMARK_PPS, -- the screen's SurfaceGui pixels per stud: twice the signs' resolution
		-- keeps the names crisp across the lobby
		margin = 3 * Kit.Display.Unit, -- inside the screen's edge, all round: the frame's breathing room
		pad = 2 * Kit.Display.Unit, -- inside each section, all round
		ruleGap = 2 * Kit.Display.Unit, -- either side of the rule: with pad, the car's side and the floor's equally clear
		space = 3 * Kit.Display.Unit, -- between a section's pieces (the arrow, the floor, the names): more than a word
		-- space, so each reads as its own
		unitGap = Kit.Display.Unit, -- from a number to its unit: one reading, "151층", the glyphs still apart
		ruleW = 0.03, -- the rule's width, studs: a thin line, a few of the screen's pixels at pps
		-- the type, shares of the car number's size: the floor's figure a step under it, the units and the names one
		-- small size
		type = { car = 1, figure = 0.75, unit = 0.4, names = 0.4 },
		-- LabelFont's metrics, shares of a TextSize, for the one baseline: cap, the height of a figure or capital over
		-- the baseline (an arrow is as tall as its figures); descent, the line's foot under the baseline (a label
		-- bottom-aligned in a box its TextSize tall has its baseline descent of the size over the box's foot). Measured
		-- in the place (TestPlace3 captures of the 151 LED and a riding door display, 2026-10-31): a figure's ink is 0.59
		-- of its TextSize at Medium and at Bold alike (the engine's TextSize is the line, about 1.2 of Gotham's em, and
		-- Gotham's cap height 0.7 of the em), and the figures' feet sit on the arrows' at descent 0.2
		cap = 0.59,
		descent = 0.2,
		textMax = 100, -- px: Roblox's largest TextSize (an engine limit, not a choice): the type's ceiling,
		-- and the size LiftBuild.measure measures at, the largest, so its rounding is least
		-- the width model, em shares of a TextSize, where TextService cannot measure (the offline build mock; a server
		-- whose TextService fails warns and uses it): wider than Gotham Medium's own advances (a Hangul syllable 1 em,
		-- capitals and figures about 0.6 to 0.7, M and W about 0.85 to 0.95, a space about 0.3), so a row laid out from
		-- it is never short of room
		estimate = { hangul = 1.05, wide = 1, wideLetters = "MW", cap = 0.8, digit = 0.7, space = 0.35, other = 1 },
		FloorUnit = "층", -- after a floor's numeral (the user: "so it's clear what the numbers mean"); G has none
		CarUnit = "호기", -- after the car's number: the Korean term for a lift car's number (the user's)
	},
	-- the directory boards (LiftBuild: one in every lift hall, on the bank Bank's wall between its door Between and
	-- the next): the displays' look (a black glass faceplate in a brass bezel, a screen inset in it with a self-lit
	-- SurfaceGui, Kit.Display's Led and fonts) listing every live floor top to bottom, each a row: its key (the LED
	-- digit face), its Korean and English names and its venues (Kit.Venues); the hall's own floor lit. The board's
	-- width is the wall between the two doors less each door's architrave (Detail.LIFT_FRAME_W) and Margin; its
	-- height is its title and rows with the spacing round them, so it is as tall as the floors that are live. Its
	-- spacing follows the world-display rule (docs/ops/rules.md): in Kit.Display's Unit, px of the screen's SurfaceGui
	-- (at pps), as a display's: margin inside the screen's edge, pad inside the title's row and each floor's row,
	-- titleGap between the title and the floors, space between the key and the names, rowGap between a row's names
	-- and its venues (LiftBuild.directoryLayout)
	Directory = {
		Bank = 1, -- the bank (an index into Banks) whose wall carries it: the west bank
		Between = 2, -- its door (counted from the south) whose wall to the next door the board takes: the
		-- bank's middle and north doors, a wall bare of the call panel; the lobby's bench
		-- stands under the board (Circulation.lobbyPieces), the board's foot clear over it
		Margin = 0.15, -- clear of each architrave, along the wall
		z = 5, -- the board's centre above the floor: eye height, as Detail.PLAQUE_Z
		t = 0.1, -- the faceplate's glass, proud of the wall
		inset = 0.1, -- the screen's edge in from the bezel's, all round
		title = 0.7, -- studs: the title's row
		row = 0.8, -- studs: a floor's row
		margin = 3 * Kit.Display.Unit, -- inside the screen's edge, all round: the frame's breathing room
		pad = 2 * Kit.Display.Unit, -- inside the title's row and each floor's row, all round
		titleGap = 2 * Kit.Display.Unit, -- between the title's row and the first floor's: the two sections apart
		space = 3 * Kit.Display.Unit, -- between the key and the names: each reads as its own
		rowGap = Kit.Display.Unit, -- between a row's names and its venues: two lines, the glyphs apart
		key = 0.22, -- the key's column, a share of a row's width inside its pad; the names take the rest
		nameShare = 0.5, -- the share of a row's two lines the floor's name takes over its venues' line (a floor
		-- with no venues has its name alone, centred)
		Rest = 0.35, -- transparency over Led of a floor that is not the hall's own: it reads dimmer than the
		-- lit one
		HereTint = 0.85, -- transparency of the lit row's backing (Display.RingLit): the hall's own floor
		HereBar = Kit.Display.Unit, -- px: the lit bar's width at the lit row's left edge, inside the row's pad, so the
		-- key stands clear of it
	},
	-- sound (5d owns sound: b3 picks the ride's hum and the arrival chime)
	Hum = "LiftHum", -- the ride's hum: a Kit.Sound.Assets key (b3's pick, the 5o atmosphere block below)
	HumZone = "Lobby", -- the Kit.Sound.Zones entry whose roll-off the car's emitter uses: the lobby's
	Chime = "LiftDing", -- the arrival chime: a Kit.Sound.Assets key, the lobbies' lift chime (b3's pick)
	-- the HUD (LiftClient, its layout in studio/lifts/client/LiftHudLayout.luau, measured by studio/lifts/tests/hud.luau):
	-- shown while the player's character is in a car. Its look, spacing and text are the house UI kit's (Kit.Display: the
	-- spacing system's px at ReferenceHeight under the viewport's UIScale, the text roles, the shared HUD components);
	-- these are its own. The panel holds, its edge line's RingWidth and PanelPadding in from its edge: the title row
	-- TitleTextSize tall (the current floor and the arrow), SectionGap, a rule, SectionGap, the floor chips (ChipHeight,
	-- RowGap apart, filling the content's width), SectionGap, a rule, SectionGap, and the two door discs (ButtonSize,
	-- SectionGap apart, centred). Measured offline at 844 x 390 and 1920 x 1080 (studio/lifts/tests/hud.luau).
	Hud = {
		FloorColumns = 1, -- the floor buttons' columns, filled row by row with the highest floor first
		-- the small layout, for a usable height under SmallBelow: the floors in SmallColumns columns, so the panel is
		-- shorter, standing on a bottom reserve instead of centred
		SmallBelow = 420, -- px of usable height (under the topbar's inset): a landscape phone's is at most
		-- about 430 px less its inset; a tablet's or a desktop window's is taller
		SmallColumns = 2,
		SmallBottom = 0.35, -- the small panel's bottom edge stands this share of the usable height up from the
		-- screen's bottom: clear of the default thumbstick's ring, which reaches 93 px up on a
		-- phone (0.35 x 332 = 116 px at 844 x 390 under a 58-px inset); the panel's top stays
		-- at least ScreenMargin under the inset
		Side = "Left", -- the screen edge it sits on, "Left" or "Right", ScreenMargin in: left, clear of the
		-- right edge's discs. The desktop panel is centred in the usable height
		DisplayOrder = 5, -- above the default GUIs, as the dance HUD
		LoadingText = "Loading", -- shown in the title's floor place (at ControlTextSize, in capitals) while the car
		-- waits, doors shut, for the riders' destination to stream in (ArrivalLoadMax)
		-- the HUD spec's panel 14 (docs/ui-spec/moonlight-hud/docs/panels/14-lift.md), px at ReferenceHeight
		Width = 232, -- the panel's width, its edge line included; the small layout widens it only when its columns need it
		ArrowSize = 36, -- the title arrow's box, beside the floor
		-- the triangle's height, a share of ArrowSize: the spec glyph's ink in its box (its 24-grid path and round stroke)
		ArrowInk = 0.72,
		TrailNear = 14, -- px the trail's near copy stands behind the arrow while it glides ...
		TrailFar = 26, -- ... and the far copy
		TrailNearStrength = 0.3, -- each copy's share of the way from the glass's colour to the Primary ink
		TrailFarStrength = 0.12,
		MeasureTries = 3, -- tries per floor chip or figure text the HUD measures (TextService) before it gives up
		MeasureGap = 1, -- seconds between those tries, off the frame
	},
	-- the ride's camera rumble (LiftClient, studio/lifts/client/Rumble.luau): the local player's view only, while their root
	-- is in a riding car; a few hundredths of a stud and a fraction of a degree, felt more than seen. The rumble's
	-- strength is the ride's length over RideFar's, so the 150 and 151 hop rumbles at RideNear / RideFar of a far ride
	Rumble = {
		JoltTime = 0.6, -- seconds the departure jolt lasts: a shove as the brake lets go, over before the hum
		-- has risen
		JoltCycles = 1.5, -- its swings: a dip, a rebound and a last small dip, dying out
		JoltMove = 0.05, -- studs the view drops at the jolt's deepest: the largest of the three parts
		JoltRoll = 0.15, -- degrees of roll at the jolt's deepest: the car rocking on its guides
		RampIn = 1.5, -- seconds the rumble takes to rise from the start: the motor spinning up under the hum
		RampOut = 1.5, -- seconds it takes to fade to the end: the car slowing to the landing
		RumbleFreq = 6, -- noise cells a second: a quick, uneven shiver, not a sway
		RumbleMove = 0.02, -- studs of the continuous rumble at full, on each axis: barely there, as in a good lift
		RumbleRoll = 0.08, -- degrees of its roll at full: the part of the rumble that reads
		SettleTime = 0.8, -- seconds of the settle bump, ending as the doors start to open: the car's last sag
		-- onto the landing
		SettleMove = 0.03, -- studs the view dips in the settle: softer than the jolt
		SettleRoll = 0.05, -- degrees of roll in the settle
	},
}
-- The landing display's foot over the floor: a gap over the brass architrave's head (LIFT_DOOR_H + LIFT_FRAME_W); the
-- car's stands a gap over its door head (LiftBuild).
do
	local dp = Kit.Lifts.Display
	dp.z0 = Plan.LIFT_DOOR_H + Kit.Detail.LIFT_FRAME_W + dp.gap
	assert(Plan.LIFT_DOOR_H + dp.gap + dp.h < Kit.Lifts.CarH, "Kit: the car's display would reach its ceiling")
	-- the call LED's resolution, the buttons': its arrows and digits are as small as a cap's mark
	Kit.Lifts.CallPanel.led.pps = Kit.Lifts.Button.pps
	Kit.Lifts.Directory.pps = dp.pps -- the directory's screen resolution, the displays'
end
-- The floors the house lifts do not serve, by Kit.Lifts.Floors key: none today. A closed floor is no live floor (LiftBanks.moonFloors,
-- LiftGeometry.open): no bank, dispatch, hall call, car panel button, HUD chip or ride reaches it, and the service lift
-- does not stop there; the staff TELEPORT chips leave it out; and the house takes no order whose food rides the service
-- lift to it (LifeFood: the player is told the house does not serve that table). Kit.Lifts.isClosed(key) is the one
-- check every reader calls.
Kit.Lifts.Closed = {}
function Kit.Lifts.isClosed(key)
	return table.find(Kit.Lifts.Closed, key) ~= nil
end
-- Studs over the cab's floor a player's root may stand and still count aboard by its place alone (Lifts.aboard: the
-- body above the Cab mid-jump, or the server's view of a lagging client's root), and the void net's (Lifts.void): the
-- cab's height, as a root under its ceiling is in the car whatever the pose, and a jump (a standing root 3.8 over the
-- floor, plus Roblox's default JumpHeight 7.2) stays under it
Kit.Lifts.AboardReach = Kit.Lifts.CarH
assert(Kit.Lifts.DoorHoldMax > Kit.Lifts.Dwell, "Kit: a doorway's hold cap must outlast the dwell it restarts")
-- Studs under a live floor's level the void net (Lifts.void) still counts a shaft's footprint as that landing's void:
-- the junction's storey (150 to 151), so the void under 151's landing runs down to 150's and a body stood or fallen
-- just under a landing is caught; the column far between floors (a roof in the junction gap) is not the void
Kit.Lifts.VoidDepth = Plan.Z_MAIN - Plan.Z_LOWER
-- Studs from the lobby wall's face to the first row of spots in front of a door (Lifts.front): half a spot gap past
-- the path agent's radius, so an NPC's path can start there (at the radius itself it cannot)
Kit.Lifts.FrontStep = Kit.House.AgentRadius + Kit.Lifts.SpotGap / 2
-- Studs between the points of a cab's floor grid a boarding spot moves to when its own is taken (Lifts.board): half a
-- spot gap, so a spot steps aside past a body by less than a whole gap
Kit.Lifts.BoardPitch = Kit.Lifts.SpotGap / 2
-- Seconds a character placed by LiftBodies.place is given to come free of what holds it (a seat, a lift ride, a paired
-- dance) before it is placed anyway (LiftHolds.look): a seat's let-go replicates from the player's own client within a
-- few frames, so a second is never felt at a move and ends a hold that will not let go
Kit.Lifts.FreeSeconds = 1
-- The service lift (brief 22 B1; docs/detail-notes/6b-design.md decisions 26, 28, 60, 61): one stainless freight car in
-- the core's SVC_LIFT footprint, a bank of its own on the passenger lifts' machinery (Lifts.banks: its own dispatch,
-- floors and call panels, no party tickets, only Lifts.depart's rider tickets), the passenger lifts' stationary ride and
-- teleport (README section 22); anyone may ride. Runners load trays onto its rack on one floor and servers unload
-- them on another (ServiceLift). Its landing leaves (Core.floor's DoorName pair, DoorH high) and the car's gates rise
-- into the wall over the door by DoorH plus COPLANAR_SET: the car's door faces leave a stud or two beside each door
-- (SVC_LIFT against the doors' spans), too little to park a sliding leaf in.
Kit.Lifts.Service = {
	Bank = "Service", -- its bank's name (the car state's Bank attribute; Lifts.depart's bank for a rider)
	CarName = "ServiceLift", -- its car's model and state name
	Floors = { Kit.Lifts.LOWER, Kit.Lifts.MAIN }, -- the floors it stops at, lowest first: the lower floor's communal
	-- counter side and the main floor's kitchen. Core.floor opens the service door on these
	-- floors only; on the others it stays fixed cladding
	DoorName = "ServiceLiftDoor", -- each floor's landing leaves (Core.floor), found by Lifts in the core's Doors model
	Doors = { north = Plan.SVC_DOOR_LOWER, west = Plan.SVC_DOOR_MAIN }, -- each core face's service door span
	DoorH = Plan.DOOR_H, -- the door's height: Walls.door's leaves (Core.floor) and the car's openings
	-- each stop's landing: face, the core's outer face its door is in; side, the side of the door its call panel
	-- stands (-1 toward the span's low end, +1 the high end), away from the core's corner; clad, the depth of what
	-- covers that wall face, which the panel stands on; trim, the width of the door's casing beside the opening, which
	-- the panel stands CallGap clear of; casing, the depth the door's casing (Core.floor: stainless jambs and head,
	-- as architecture's door casings) stands off the wall: CASING_PROUD past whatever covers the wall's foot
	Landings = {
		[Kit.Lifts.LOWER] = {
			face = "north",
			side = 1,
			clad = 0,
			trim = Kit.Detail.CASING_W,
			casing = Kit.Detail.CASING_PROUD,
		}, -- the bare core wall, the panel east of the door
		[Kit.Lifts.MAIN] = {
			face = "west",
			side = -1,
			clad = Kit.Detail.PANELLING_D,
			trim = Kit.Detail.CASING_W,
			casing = Kit.Detail.SKIRTING_D + Kit.Detail.CASING_PROUD,
		},
		-- on architecture's panelling past its skirting, the panel south of the door
		-- (its staff plate is north)
	},
	CallGap = 0.3, -- the call panel's edge from the door's trim along the wall: a hand's width
	RackSlots = 4, -- tray places on the car's trolley rack: two shelves of two (Rack)
	-- the car (LiftBuild.service): SVC_LIFT less Kit.Lifts.CarGap all round; a door face's wall Kit.Lifts.CarFront
	-- thick (its gate rises inside it), the others CarWall; floor and ceiling as the passenger cars' (CarFloorT,
	-- CarH, CarCeilingT)
	Rib = { w = 0.15, h = 0.05, pitch = 0.6 }, -- the ribbed floor: stainless ribs w wide and h high, pitch apart,
	-- running west to east on a dark plate; their tops are the floor level
	Bumper = { z = 1.5, w = 0.4, d = 0.15 }, -- a stainless bumper rail round the plain walls, its centre z over the
	-- floor at a trolley's height, w tall, d off the wall; its free ends on the door walls
	GateRib = { n = 3, h = 0.3 }, -- each gate's stiffeners: n stainless bars h tall across its cab face, RECESS proud,
	-- evenly up its height; they ride inside the door wall with it
	Panel = { face = "north", side = 1 }, -- the car's panel (Kit.Lifts.CarPanel's grid and buttons) on that door wall's
	-- inner face, centred on its jamb on that side of the door (+1: the span's high end):
	-- the car's widest jamb, the north wall east of the 150 door
	-- the trolley rack against the east wall, clear of the bumper rail: two slots a shelf, each slot w along the wall
	-- and d deep (a tray's footprint with room round it); shelves at z (their tops over the floor), t thick with a lip
	-- lip high and lipW wide round each (Kit.trimRect); four tube posts post round from the casters' tops to lip over the
	-- top shelf; a caster r round under each post, its axle along the wall
	Rack = { w = 2.4, d = 1.8, z = { 1.6, 3.2 }, t = 0.08, lip = 0.12, lipW = 0.05, post = 0.06, caster = 0.2 },
	-- the moving blankets on hooks along the south wall: n quilted pads w wide, t thick, h long, each from a stainless
	-- hook (a peg hookL out of the wall, hookR round) at z over the floor, gap apart from the west end of the bumper's
	-- run; each folds over its hook (fold down its front) and shows ridges quilting lines RECESS proud across its face
	Blanket = {
		n = 3,
		w = 2.2,
		t = 0.12,
		h = 4.5,
		z = 7,
		gap = 0.6,
		hookL = 0.4,
		hookR = 0.06,
		fold = 0.7,
		ridges = 4,
	},
	-- the caged light: a lit lamp w square and h deep under the ceiling's middle (Kit.Light.LiftCar), in a cage of bars
	-- bar square: a ring gap round the lamp's foot, a post at each corner up to the ceiling and two bars across under it
	Lamp = { w = 1.4, h = 0.3, gap = 0.12, bar = 0.06 },
	-- the finishes (existing Kit.Finish entries): brushed stainless walls, ceiling, ribs, rails, rack and hooks; the
	-- landing leaves' stainless for the gates; the casings' stainless (ServiceCasing) for the landings' sills and door
	-- casings (Core.floor); dark grate metal for the floor plate, the casters and the
	-- cage; the terrace throws' charcoal wool for the blankets; the cars' diffuser for the lamp; the panel a stainless
	-- plate in a stainless bezel with the lifts' buttons
	Finish = {
		Wall = Kit.Finish.LiftCarWall,
		Ceiling = Kit.Finish.LiftCarCeiling,
		Gate = Kit.Finish.ServiceDoor,
		Sill = Kit.Finish.ServiceCasing,
		Casing = Kit.Finish.ServiceCasing,
		Floor = Kit.Finish.ServiceGrille,
		Rib = Kit.Finish.LiftCarWall,
		Rail = Kit.Finish.LiftCarWall,
		Rack = Kit.Finish.LiftCarWall,
		Caster = Kit.Finish.ServiceGrille,
		Hook = Kit.Finish.LiftCarWall,
		Blanket = Kit.Finish.TerraceThrow,
		Lamp = Kit.Finish.LiftCarDiffuser,
		Cage = Kit.Finish.ServiceGrille,
		Panel = Kit.Finish.LiftCarWall,
		Bezel = Kit.Finish.ServiceCasing,
	},
}
for _, key in Kit.Lifts.Service.Floors do
	local landing = Kit.Lifts.Service.Landings[key]
	assert(landing and Kit.Lifts.Service.Doors[landing.face], "Kit: service floor " .. key .. " has no landing door")
end
assert(Kit.Lifts.Service.DoorH < Kit.Lifts.CarH, "Kit: the service car's door would reach its ceiling")
-- Car numbers (brief 26, the user: "Each elevator gets a Car Number"): the passenger cars 1 to 6 by their build index
-- (CarName .. i: the west bank 1 to 3 from the south, then the east bank 4 to 6), the service car "S". The one source
-- for every display, call panel LED and NPC wait (Lifts.assignedCar): car name -> its number, as text.
Kit.Lifts.Service.Number = "S"
Kit.Lifts.Numbers = { [Kit.Lifts.Service.CarName] = Kit.Lifts.Service.Number }
for i = 1, #Kit.Lifts.Banks * Plan.LIFTS_PER_BANK do
	Kit.Lifts.Numbers[Kit.Lifts.CarName .. i] = tostring(i)
end
-- Hall calls by direction (brief 26): a call panel's way 1 (up) or -1 (down), named in attributes by Ways. Lifts
-- publishes every bank's lit hall calls as attributes of ReplicatedStorage.DalbitLifts' HallsName Configuration, one
-- per bank, floor and way, named <bank>_<floor>_<Ways[way]> (West_150_Up): the assigned car's name (its state's
-- name under Cars) from its assignment until that car's doors begin to close there after serving it (a call taken at
-- once by a car standing open names it too: brief 26 item 10), or "" while the call is lit with no car assigned yet;
-- absent otherwise. An assignment, once made, never changes until that car opens there (Dispatch's locked hall
-- calls). Each call panel part carries LiftBank
-- and LiftFloor; its LED window part (tagged CallLedTag) the same, for the clients.
Kit.Lifts.Ways = { [1] = "Up", [-1] = "Down" }
-- each way's word on its call prompt (the prompt's ObjectText), in capitals as every prompt's words (the user, brief 22
-- item 39); Ways stays the key in names and attributes
Kit.Lifts.WayWords = { [1] = "UP", [-1] = "DOWN" }
Kit.Lifts.HallsName = "Halls"
Kit.Lifts.CallLedTag = "LiftCallLed"
-- the Halls attribute's name for bank's hall call at floor in way dir: the one maker of the format above. LiftBuild
-- stamps each call LED row (Hall) and landing display (Hall<Ways[dir]>) with the names it shows
function Kit.Lifts.hallName(bank: string, floor: string, dir: number): string
	return bank .. "_" .. floor .. "_" .. Kit.Lifts.Ways[dir]
end
-- LiftRequest's per-player rate limit (ServerScriptService.DalbitLifts.Lifts, through DalbitShared.Limiter): the
-- seconds between one player's HUD presses of one action (a floor, OPEN, CLOSE); a press closer than this is dropped.
-- It sits under the shortest gap between a person's deliberate taps, so only scripted spam meets it
Kit.Lifts.RequestGap = 0.1
-- The tower banks (brief 42 answers 6, 10, 19, 26 and 49): lift banks in other towers and below the street, each on
-- floors, doors and cars of its own, run by the lifts' runtime as Moonlight's banks are (Lifts.start: each starts on
-- its own lobbies alone, no NPC tickets ride it). A list of ServerScriptService.DalbitLifts.LiftTowers' Tower records
-- (that module's header and types have the shape, and LiftTowers.check the rules); their floors never enter Floors.
-- These are the static banks; the Seoul plan's banks (the three towers' and the five lifts below the stadium's street)
-- are added at server start by the lifts' runtime from SeoulPlan (ServerScriptService.DalbitLifts.SeoulBanks), so Kit
-- reads no SeoulPlan and requires no runtime module
Kit.Lifts.Towers = {}
-- The Seoul towers' banks' floors (brief 42 answers 6, 10 and 19; brief 60; brief 64 items 21 and 22): the stops a
-- tower's lift rows may carry, by the floor keys of the Seoul plan's lift rows (SeoulPlan.Towers.Lifts[tower];
-- LiftTowerRows): each floor's names on the displays and the directory, and the lobby's figure, the street level's as
-- the levels below label theirs (every other stop's figure is its storey, from its row). The stops: the lobby and the
-- sky deck on every tower; the terrace (an optional stop on the collar's top, on the Python pages' towers), its storey
-- the user's 5층 테라스 TERRACE on all three towers (brief 60), the figure the context plan's terrace rows carry
-- (studio/context/seoul_towers_lift.py reads it here); and SKY GATE's legs' stops (brief 64 item 21: a bank per leg,
-- each on a lift wall inside its leg): its door onto the park (LegPark1 on the study's -x leg, LegPark2 on its +x leg),
-- where a rider changes from the core's bank at the sky floor, and the six leg terraces, numbered lowest first, the odd
-- ones on the -x leg and the even ones on the +x leg. Each leg stop's storey is the 4 m rule's from its level (the Rust
-- towers' rows carry it). A row's role is its floor key unless the row names another (its role field; LiftTowerRows):
-- SKY GATE's core stop at the park, its SkyFloor row, names SkyGarden, so SKY GATE's three park stops (it and the legs'
-- LegPark1 and LegPark2) read the Sky Garden's names (brief 67 answer 2) and every other tower's sky deck SkyFloor's
Kit.Lifts.TowerFloors = {
	Lobby = { ko = "로비", en = "LOBBY", label = "L" },
	Terrace = { ko = "테라스", en = "TERRACE", storey = 5 },
	LegPark1 = { ko = Kit.SkyGarden.Name.ko, en = Kit.SkyGarden.Name.en, storey = 128 },
	LegPark2 = { ko = Kit.SkyGarden.Name.ko, en = Kit.SkyGarden.Name.en, storey = 128 },
	SkyGarden = { ko = Kit.SkyGarden.Name.ko, en = Kit.SkyGarden.Name.en },
	LegTerrace1 = { ko = "테라스 1", en = "TERRACE 1", storey = 139 },
	LegTerrace2 = { ko = "테라스 2", en = "TERRACE 2", storey = 147 },
	LegTerrace3 = { ko = "테라스 3", en = "TERRACE 3", storey = 155 },
	LegTerrace4 = { ko = "테라스 4", en = "TERRACE 4", storey = 163 },
	LegTerrace5 = { ko = "테라스 5", en = "TERRACE 5", storey = 171 },
	LegTerrace6 = { ko = "테라스 6", en = "TERRACE 6", storey = 179 },
	SkyFloor = { ko = "전망대", en = "SKY DECK" },
}
-- The Seoul towers' lift banks' names, by the lift wall a bank's rows give (LiftTowerRows: a row's wall; Core, the
-- tower's own bank, for rows that give none): on a tower of several banks, every bank's directory plate lists all of
-- the tower's stops, each marked with the names of the bank that serves it. SKY GATE's: its core's and a bank per leg
-- (LegA on the study's -x leg, LegB on its +x leg; brief 64 item 21)
Kit.Lifts.TowerBanks = {
	Core = { ko = "중앙 승강기", en = "CENTRAL LIFTS" },
	LegA = { ko = "1번 기둥 승강기", en = "PILLAR 1 LIFTS" },
	LegB = { ko = "2번 기둥 승강기", en = "PILLAR 2 LIFTS" },
}
-- the context plan's names: the DalbitContext folder, its ContextPlan module and ServerStorage, which holds it
local CONTEXT = table.freeze({ Folder = "DalbitContext", Plan = "ContextPlan", Storage = "ServerStorage" })
-- the DalbitContext beside this DalbitBuild (ServerStorage's, or the fresh clone a build tree holds: BuildRoot), else
-- ServerStorage's; nil when neither holds one
local function contextFolder()
	local up = script.Parent.Parent
	local context = if up ~= nil then up:FindFirstChild(CONTEXT.Folder) else nil
	if context == nil then
		context = game:GetService(CONTEXT.Storage):FindFirstChild(CONTEXT.Folder)
	end
	return context
end
-- The street floor's (G) level comes from the context plan (the ContextPlan of contextFolder's DalbitContext; generated
-- by studio/context/context_plan.py; plain data that requires nothing). The offline tests that load this module alone
-- have no DataModel; there the street floor and the street's level are left out.
local okContext, ContextPlan = pcall(function()
	return require(contextFolder():FindFirstChild(CONTEXT.Plan))
end)
if okContext then
	-- the street's slab, no floor finish on it: the top the stadium's floor and its entry plaza stand at (SeoulPlan's
	-- Root.z), for ExtraTeleports' Hanmadang stops
	Kit.Lifts.StreetLevel = ContextPlan.GROUND_Z
	-- the street lobby at the ground, its tiles' top a floor finish above the street's slab, as the other floors' z are
	-- their finished floors: by Kit.Arrival, the G lift lobby in Dalbit's G hall (Site: Shophouse.hall builds it with
	-- Core.floor into the district's Block_DALBIT) or in the G elevator hall in GUST's ground hall (Gust:
	-- Build/GroundHall's, under Workspace.Dalbit); either path resolves under Workspace
	local gust = Kit.Arrival == Kit.ARRIVAL.Gust
	local GH = Kit.GroundHallNames
	Kit.Lifts.Floors.G = {
		z = ContextPlan.GROUND_Z + Kit.Detail.FINISH_T,
		lobby = if gust
			then Kit.WorldRoots.Dalbit .. "." .. GH.Root .. "." .. GH.Core .. ".LiftLobby"
			else Kit.WorldRoots.District .. ".Block_DALBIT.CoreG.LiftLobby",
		ko = "거리",
		en = "STREET",
	}
end
-- Both house banks open onto the suspended walk only. The kitchen bank
-- filters live stops against Service.Floors independently.
Kit.Lifts.Narae = "152"
Kit.Lifts.NaraeCore = "NaraeCore"
do
	local L, data = Kit.Lifts, Kit.DataCentre
	local building = { [L.LOWER] = true, [L.MAIN] = true }
	if data.Enabled then
		building[L.Narae] = true
		L.Floors[L.Narae] = {
			z = data.WalkY - Kit.Building.y0,
			lobby = data.Root .. "." .. data.Lifts .. "." .. L.NaraeCore .. ".LiftLobby",
			ko = "나래",
			en = "NARAE",
			framed = true,
		}
	end
	L.BuildingFloors = table.freeze(building)
end
-- LiftBanks and SkyTeleports only offer the stop when the fitted landing's
-- door model is present under the installed residence.
if Kit.Residence.Enabled then
	local L, r = Kit.Lifts, Kit.Residence
	L.Residence = "153"
	L.Floors[L.Residence] = {
		z = r.GroundY + r.Arrival / Kit.DataCentre.MetresPerStud,
		lobby = table.concat({ Kit.WorldRoots.Dalbit, r.Root, r.Core, r.Lobby, r.Doors }, "."),
		ko = "개인 주거동 1",
		en = "Private Residence 1",
		framed = true,
	}
end
-- each floor's counter number: its key as a number, the street's GroundN; and its landing
-- (studio/build/FloorLanding.luau): frame, the Kit.FRAME name of the frame it stands on, and level, its finished floor's
-- plate z on that frame. The Building's floors (BuildingFloors) stand on Kit.Building at their plan z; G on
-- Kit.GroundHall under Kit.ARRIVAL.Gust, its finished floor that frame's plate z = 0 (its y0), else on the site at its
-- z. The residence level is relative to its own ground, other floors use the site at z.
for key, f in Kit.Lifts.Floors do
	f.n = tonumber(key) or Kit.Lifts.GroundN
	if key == Kit.Lifts.Residence then
		f.frame, f.level = Kit.FRAME.Residence, f.z - Kit.Residence.GroundY
	elseif Kit.Lifts.BuildingFloors[key] == true then
		f.frame, f.level = Kit.FRAME.Building, f.z
	elseif key == Kit.Lifts.STREET and Kit.Arrival == Kit.ARRIVAL.Gust then
		f.frame, f.level = Kit.FRAME.GroundHall, 0
	else
		f.frame, f.level = Kit.FRAME.Site, f.z
	end
end
-- how a bank's car rides (its car state's Kind): Teleport, the house's stationary ride (the car and its riders moved at
-- the ride's end), or Moving, the car gliding its shaft with its riders aboard (an exposed lift: Park.Kind)
Kit.Lifts.Kind = { Teleport = "Teleport", Moving = "Moving" }
-- The park lift (brief 66 items 21.2, 21.3 and 21.33; docs/detail-notes/66/hall-park-lift.md): a two-stop glass lift in
-- the hall's tower, from the corridor's north end on 151 down to the park on J's court, a bank of its own on the lifts'
-- runtime (ServerScriptService.DalbitLifts.ParkLift: its own dispatch, call panels and displays, no NPC tickets) with
-- a moving ride (Kind Moving: the car glides between the stops). gust-hall's hall build makes its shaft and a fixed cab at each stop, each
-- piece the runtime reads a plain Part named from Names (read by that build and by the runtime), every name unique in
-- the place: the landing leaves of both stops (Names.Door) and their seam strips (Names.Seam), each stop's cab floor
-- (Stops[key].cabFloor), whose top face is the rider's floor (the cab is that floor's footprint up CabH; both cab
-- floors share one footprint, the 151 cab straight over the park cab), and the fittings' markers: each stop's call
-- panel's (Stops[key].call, on the landing side beside the door) and floor display's (Stops[key].display, on the
-- landing side over the door), and the cab's operating panel's (Names.Panel, inside the 151 cab). A marker is a small
-- part, its collision off, centred on the wall face its fitting mounts on, its front face (CFrame.LookVector) toward
-- the person using it; the runtime hides it at server start (Transparency 1, CanQuery and CanTouch off) and reads its
-- place along its wall and its facing; the fittings' heights are Kit's over the stop's cab floor top (CallPanel.z,
-- Display.z0, CarPanel.z). The ride is a straight rise, so the car carries one operating panel, at Names.Panel in the
-- cabs' corner between the 151 door (east) and the park door (north), by the door at both stops. Each leaf belongs to
-- the stop whose cab floor is nearer. The runtime finds every piece by name at server start under the Building's root
-- (Workspace.Dalbit.Building), and when it is missing or lacks a piece, once more under Workspace; with none in the
-- place the bank stays off silently, and with some found and one missing or found twice it warns and stays off.
-- Its stops never enter Floors (no passenger bank, NPC or teleport chip serves them): each has a key of its own, its
-- landing on Frame at its cab floor's level, and the figure (label), names and counter number its displays and HUD
-- show; MAIN shows 151 with Moonlight's names, COURT the user's "PARK / 공원" (21.33; the HUD shows English alone). The
-- court's counter number is one step under 151's. The car is the house's seventh
-- lift (hall-park.md), numbered after the passenger cars; its number stays out of Numbers, so the house's displays and
-- LEDs keep their sizes.
do
	local main = Kit.Lifts.Floors[Kit.Lifts.MAIN]
	local names = {
		Door = "ParkLiftDoor",
		Seam = "ParkLiftSeam",
		CabFloor151 = "ParkCabFloor151",
		CabFloorPark = "ParkCabFloorPark",
		Call151 = "ParkCall151",
		CallPark = "ParkCallPark",
		Panel = "ParkPanel",
		Display151 = "ParkDisplay151",
		DisplayPark = "ParkDisplayPark",
	}
	local park = {
		Bank = "Park", -- its bank's name (the car state's Bank, the hall lamps' prefix)
		CarName = "ParkCar", -- its car's model and state name
		Number = tostring(#Kit.Lifts.Banks * Plan.LIFTS_PER_BANK + 1), -- its car number
		MAIN = "ParkMain", -- the 151 stop's key: the car's home
		COURT = "ParkCourt", -- the park stop's key
		Frame = Kit.FRAME.Building, -- the frame both stops stand on
		CabH = 9.5, -- studs from a cab's floor to its ceiling (the accepted table's K.CAB_H): the riding volume
		-- the moving cab the runtime builds in the car (ParkCab): each part's thickness (the hall table's cab floor and
		-- ceiling panel, its shaft glass and landing leaves) and, per kind, its name in the car and its
		-- Kit.SeoulTowers.Finish entry
		Cab = {
			FloorT = 0.2,
			CeilT = 0.2,
			WallT = 0.2,
			LeafT = 0.2,
			Parts = {
				Floor = { name = "ParkCarFloor", finish = "TowerSteel" },
				Ceiling = { name = "ParkCarCeiling", finish = "TowerHanji" },
				Wall = { name = "ParkCarWall", finish = "TowerClearGlass" },
				Jamb = { name = "ParkCarJamb", finish = "TowerClearGlass" },
				Head = { name = "ParkCarHead", finish = "TowerClearGlass" },
				Leaf = { name = "ParkCarDoor", finish = "TowerClearGlass" },
			},
		},
		Names = names,
		Stops = {},
	}
	park.Stops[park.MAIN] = {
		label = Kit.Lifts.MAIN,
		ko = main.ko,
		en = main.en,
		n = main.n,
		cabFloor = names.CabFloor151,
		call = names.Call151,
		display = names.Display151,
	}
	park.Stops[park.COURT] = {
		label = "PARK",
		ko = "공원",
		en = "",
		n = main.n - Kit.Lifts.NearFloors,
		cabFloor = names.CabFloorPark,
		call = names.CallPark,
		display = names.DisplayPark,
	}
	-- the ride: the car glides its shaft with its riders aboard (the user, "Smooth glide"), Ride seconds for the full
	-- travel (the user's "About 8 seconds"), easing in and out over Soft seconds at each end (a raised-cosine ramp:
	-- long enough to read as soft, short enough that most of the travel cruises)
	park.Kind = Kit.Lifts.Kind.Moving
	park.Ride = 8
	park.Soft = 2
	Kit.Lifts.Park = park
end
-- The staff teleport's landing (the sky panel's TELEPORT chips and /tp; ServerScriptService.DalbitSky.Sky): one plan
-- point for every floor, as the lobbies stack over one another (Lifts.start serves every floor through the same
-- doors). The west bank's door line is the lobby's west face (Lifts.doors); the spot stands FrontStep into the lobby
-- from it, where the NPC parties' first row stands (Lifts.front), at the lobby's middle along its length, in front of
-- the bank's middle door, and faces into the lobby, away from the doors. Each floor's landing is that point on its
-- level through its frame, facing toward turned by it (FloorLanding.teleport); the server stands the character's root
-- on it by its Humanoid's HipHeight and half the root.
Kit.Lifts.Teleport = {
	x = Plan.LOBBY[1] + Kit.Lifts.FrontStep,
	y = (Plan.LOBBY[2] + Plan.LOBBY[4]) / 2,
	toward = 1, -- along plan x: into the lobby from its west face
}
-- The TELEPORT section's groups (brief 42 answers 49 and 61), in the panel's order, each its id (what a target names)
-- and its sub-heading, in capitals as the panel's labels: Moonlight's floors (Kit.Lifts.Floors), then the Seoul towers'
-- lobby and sky-deck floors, then the stadium at street level (Hanmadang), then the stadium's levels below it (its stage
-- pit, dock and plant level). A group with no target draws nothing; while only one group has targets the panel draws no
-- sub-heading at all.
Kit.Lifts.TeleportGroup = { Moonlight = "Moonlight", Towers = "Towers", Hanmadang = "Hanmadang", Below = "Below" }
-- Upper GUST's two independent local shuttles. The existing tower bank
-- runtime reads unturned site studs and turns the car about the GUST axis.
-- Each installation supplies two landing models and a separate cab well.
do
	local L, data, axis = Kit.Lifts, Kit.DataCentre, Kit.Building
	local skin, scale = Kit.Detail.LEAF_T, data.MetresPerStud
	local function doors(u0: number, v0: number, u1: number, v1: number)
		local clear = (v1 - v0) / scale - 2 * skin
		local opening = math.min(Plan.LIFT_DOOR, clear / 2 - Kit.Detail.COPLANAR_SET)
		local middle = axis.siteY + (v0 + v1) / (2 * scale)
		return {
			axis = "x",
			face = axis.siteX + u1 / scale,
			inward = 1,
			wall = Plan.LOBBY_WALL,
			a0 = middle - clear / 2,
			size = clear,
			pitch = clear,
			depth = (u1 - u0) / scale - skin - Plan.LOBBY_WALL,
			door = opening,
			height = Plan.LIFT_DOOR_H,
			panel = middle + (clear + opening) / 4,
		}
	end
	local function stop(
		path: string,
		key: string,
		height: number,
		n: number,
		label: string,
		ko: string,
		en: string,
		framed: boolean
	)
		return { z = height - Kit.Y0, lobby = path .. key, n = n, label = label, ko = ko, en = en, framed = framed }
	end
	local function bankFrame()
		return { turn = Kit.GroundHall.yaw, pivot = { x = axis.siteX, y = axis.siteY } }
	end
	if data.Enabled then
		local r = data.LocalShaft
		local walk, racks = "NaraeWalk", "NaraeRacks"
		local path = Kit.WorldRoots.Dalbit .. ".Building." .. data.Root .. "." .. data.Lifts .. "."
		L.Shuttle = {
			id = "NaraeShuttle",
			group = L.TeleportGroup.Moonlight,
			cars = { names = { "NaraeCar" }, numbers = { "N" } },
			tickets = false,
			home = walk,
			frame = bankFrame(),
			floors = {
				[racks] = stop(path, racks, data.MachineY, 1, "R", "서버실", "RACKS", false),
				[walk] = stop(path, walk, data.WalkY, 2, "W", "보행로", "WALK", false),
			},
			doors = doors(r[1], r[2], r[3], r[4]),
		}
		table.insert(L.Towers, L.Shuttle)
	end
	if Kit.Residence.Enabled then
		local residence = Kit.Residence
		local r = residence.Domestic
		local ground, arrival = "ResidenceHall", "ResidenceArrival"
		local path = Kit.WorldRoots.Dalbit .. "." .. residence.Root .. "." .. residence.Lifts .. "."
		L.Domestic = {
			id = "ResidenceShuttle",
			group = L.TeleportGroup.Moonlight,
			cars = { names = { "ResidenceCar" }, numbers = { "R" } },
			tickets = false,
			home = arrival,
			frame = bankFrame(),
			floors = {
				[ground] = stop(path, ground, residence.GroundY, 1, "G", "대홀", "GRAND HALL", true),
				[arrival] = stop(path, arrival, L.Floors[L.Residence].z, 2, "1", "발코니", "BALCONY", true),
			},
			doors = doors(r.u0, r.v0, r.u1, r.v1),
		}
		table.insert(L.Towers, L.Domestic)
	end
end
Kit.Lifts.TeleportGroups = {
	{ id = Kit.Lifts.TeleportGroup.Moonlight, label = "MOONLIGHT" },
	{ id = Kit.Lifts.TeleportGroup.Towers, label = "SEOUL TOWERS" },
	{ id = Kit.Lifts.TeleportGroup.Hanmadang, label = "HANMADANG" },
	{ id = Kit.Lifts.TeleportGroup.Below, label = "BELOW" },
}
-- The static teleport targets beyond Moonlight's floors, in each group's chip order (the Seoul plan's, the towers'
-- lobbies and sky decks and the levels below, are added at server start by DalbitSky's SkyTeleports from the lifts'
-- SeoulBanks, after these and under the same rules): { key, label, group, x, y, z }. key: one word, unique across every
-- target and Moonlight's floor keys (what /tp and the request name); label: the chip's text in capitals; group: an id
-- of TeleportGroup; x, y, z: the landing in plan studs (z the finished floor), whose world point (teleport) the
-- publish sets. Every landing faces Teleport.toward. No key or label holds the list separator (a comma). An entry
-- that breaks these warns and is left out of the panel and the server's targets.
Kit.Lifts.ExtraTeleports = {}
-- The stadium's two stops, where the context plan gives the street's level. Kit reads no SeoulPlan, so x and y are this
-- table's own, chosen on its plan: the floor's on the arrival axis, in the audience floor's ring west of the stage, whose
-- landing faces the stage; the entry's on the same axis on the entry plaza, between its wordmark inlay and the drum, whose
-- landing faces the entrance. studio/sky/tests/teleport.luau holds both to the real SeoulPlan.
if Kit.Lifts.StreetLevel ~= nil then
	local HANMADANG_AXIS_Y = -200
	for _, stop in
		{
			{ key = "Hanmadang_FLOOR", label = "FLOOR", x = 1600 },
			{ key = "Hanmadang_ENTRY", label = "MAIN ENTRY", x = 1438 },
		}
	do
		table.insert(Kit.Lifts.ExtraTeleports, {
			key = stop.key,
			label = stop.label,
			group = Kit.Lifts.TeleportGroup.Hanmadang,
			x = stop.x,
			y = HANMADANG_AXIS_Y,
			z = Kit.Lifts.StreetLevel,
		})
	end
end
-- the sky panel's teleport chips (published on SkySync's Panel), group by group in TeleportGroups' order: Moonlight's
-- floors lowest first, as the lifts' Floors, each labelled by the floor's key and its English name as the lift HUD
-- shows them (Lifts publishes both), then each group's ExtraTeleports in table order. Teleports, TeleportLabels and
-- TeleportGroupOf are one entry per chip (its key, its label, its group's id); TeleportGroupIds and
-- TeleportGroupLabels one per group. The server takes a teleport only to a key of Teleports.
do
	local keys, labels, groupOf = {}, {}, {}
	local taken = {}
	local function add(key, label, group)
		table.insert(keys, key)
		table.insert(labels, label)
		table.insert(groupOf, group)
		taken[key] = true
	end
	local floorKeys = {}
	for key in Kit.Lifts.Floors do
		table.insert(floorKeys, key)
	end
	table.sort(floorKeys, function(a, b)
		return Kit.Lifts.Floors[a].z < Kit.Lifts.Floors[b].z
	end)
	local ids, groupLabels = {}, {}
	for _, g in Kit.Lifts.TeleportGroups do
		table.insert(ids, g.id)
		table.insert(groupLabels, g.label)
		if g.id == Kit.Lifts.TeleportGroup.Moonlight then
			for _, key in floorKeys do
				if not Kit.Lifts.isClosed(key) then
					add(key, key .. " " .. Kit.Lifts.Floors[key].en, g.id)
				end
			end
		end
		for _, t in Kit.Lifts.ExtraTeleports do
			if t.group ~= g.id then
				continue
			end
			local key, label = t.key, t.label
			local placed = type(t.x) == "number" and type(t.y) == "number" and type(t.z) == "number"
			local named = type(key) == "string"
				and key ~= ""
				and string.find(key, "[,%s]") == nil
				and type(label) == "string"
				and string.find(label, ",", 1, true) == nil
			if not placed or not named or taken[key] ~= nil then
				warn(
					"Kit: the ExtraTeleports entry "
						.. tostring(key)
						.. " has a missing, taken or unreadable key, label or landing; it is left out"
				)
			else
				t.teleport = Kit.world(t.x, t.y, t.z)
				add(key, label, g.id)
			end
		end
	end
	for _, t in Kit.Lifts.ExtraTeleports do
		if table.find(ids, t.group) == nil then
			warn("Kit: the ExtraTeleports entry " .. tostring(t.key) .. " names no TeleportGroup; it is left out")
		end
	end
	Kit.Atmosphere.Panel.Teleports = table.concat(keys, ",")
	Kit.Atmosphere.Panel.TeleportLabels = table.concat(labels, ",")
	Kit.Atmosphere.Panel.TeleportGroupOf = table.concat(groupOf, ",")
	Kit.Atmosphere.Panel.TeleportGroupIds = table.concat(ids, ",")
	Kit.Atmosphere.Panel.TeleportGroupLabels = table.concat(groupLabels, ",")
end
-- the staff signal and the request remote, for the panel's client (Kit.Atmosphere.Staff)
Kit.Atmosphere.Panel.StaffAttribute = Kit.Atmosphere.Staff.attribute
Kit.Atmosphere.Panel.Remote = Kit.Atmosphere.Staff.remote
-- the seconds between one player's staff requests of one kind (SkySync.Request's attribute) at least, through
-- DalbitShared.Limiter before the staff check: the lifts' tap floor, under the shortest gap between a person's
-- deliberate taps, so only scripted spam meets it (a nearer one is dropped); Staff.gap is the press's own pace above it
Kit.Atmosphere.Staff.requestGap = Kit.Lifts.RequestGap
-- the cab's ceiling light, on its Glow diffuser: Brightness 1.5, so the cab reads as a lit box against the dim lift
-- hall it opens onto (Kit.LiftHall); Range 24, twice the cab's height (CarH), puts the cab floor well
-- inside the light's falloff; shadows on (Kit.light's default). Its colour is the displays' cool white
-- (Kit.Display.Led), not the house's warm Kit.LightColor, so the stainless cab reads silver.
Kit.Light.LiftCar =
	{ class = "SurfaceLight", Face = Enum.NormalId.Bottom, Brightness = 1.5, Range = 24, Color = Kit.Display.Led }

-- Kit.PhotoMode: photo mode's free camera (the module KitPhotoMode, run here).
local applyPhotoMode = require(script.Parent.KitPhotoMode)
applyPhotoMode(Kit)
-- the spacing system (Kit.Display's grid, text sizes and HUD scale), one source
Kit.displaySpacing(Kit.PhotoMode)
-- shared with the dance HUD (Kit.ClubLife.Client): its DisplayOrder
Kit.PhotoMode.DisplayOrder = Kit.House.HudDisplayOrder
Kit.PhotoMode.LiftAttribute = Kit.Lifts.PlayerAttribute -- set while the character is in a car: no photo mode there
Kit.PhotoMode.StaffAttribute = Kit.Atmosphere.Staff.attribute -- staff hold the PHOTO EXTRAS pass without buying it
-- the hints, from the keys above (W, A, S and D are Roblox's own walk keys), written in the hint marks
do
	local photo = Kit.PhotoMode
	local function caps(...)
		local out = {}
		for _, k in { ... } do
			table.insert(out, photo.KeyOpen .. k .. photo.KeyClose)
		end
		return table.concat(out)
	end
	local function line(units)
		return table.concat(units, photo.HintUnit)
	end
	photo.KeysHint = line({
		caps("WASD") .. " FLY",
		caps(photo.Up, photo.Down) .. " UP DOWN",
		"DRAG TO LOOK",
		"WHEEL FOV",
	}) .. photo.HintLine .. line({
		caps(photo.Slower, photo.Faster) .. " SPEED",
		"CLICK TO HIDE",
		caps(photo.Key) .. " EXIT",
	})
	photo.TouchHint = line({ "TOUCH", "DRAG TO LOOK", "STICK TO FLY", "TAP TO HIDE" })
end

-- The lift halls (G, 150 and 151; brief 13 items 23 and 24, brief 15 item 27): dramatic and dim, Korean modern. A
-- faint fill from a few glowing slots in the walnut slat ceiling keeps the floor walkable (Core.floor), the hall
-- darkens the ambient as an interior zone (Kit.Atmosphere.Interiors LiftHall) and its floor is a polished pale stone
-- (Kit.Finish.LiftHallFloor) that shows the pools. Tight warm spots, shadows on, pick out each lift door and the floor
-- in front of it (Core.floor, so every hall), and the floor number plate, the console's moon jar and the planters
-- (Circulation.lobby). The main lobby's vitrine, the end wall's hanji panel and moon glow on their own lights; the exit
-- sign and the call buttons glow on their own (Neon) and take no light. Each spot hangs from a hidden carrier under the
-- ceiling slats inside a visible downlight disc (Kit.LiftHall.spot); its set-out, Angle and Range follow from the
-- hall's geometry (LOBBY_H, LIFT_DOOR_H, LIFT_DOOR, AVATAR_H and the pieces' sizes).
Kit.LiftHall = {}
local LH = Kit.LiftHall
-- the darkest floor value: a faint ceiling fill (a SurfaceLight's Brightness), so the floor between the spots' pools
-- reads dark but walkable and the pools and shadows carry the hall's light
LH.DARKEST_FLOOR = 0.12
-- a spot's target lies this fraction of its Range away: a SpotLight's light falls off toward nothing at its Range,
-- so at half of it the target sits in the beam's bright core, not in the tail
LH.REACH = 0.5
-- ---- the hall's walls, ceiling and moon (brief 15 item 27, Korean modern; Core.floor): a dark stone wainscot to knee
-- height and walnut slats on a dark backing above it to the ceiling, the lift doors, their displays and call panels
-- set into the slats in reveals; a walnut slat ceiling with a few glowing slots carrying the hall's fill; on the end
-- wall (the back wall, facing the core door) a framed backlit hanji panel over the console, with the moon (Build/Moon's
-- moon jar, Kit.Moon.LiftHall) in a walnut ring on the MoonFloors
LH.WAINSCOT_H = Kit.Detail.HWA_PLANTER_H -- the wainscot's top over the floor: about a guest's knee, and the planters'
-- height, so the planters stand against stone
LH.SLAT_W = Kit.Detail.SLAT_W -- a wall or ceiling slat's width: HWA's slatted screens'
LH.SLAT_D = Kit.Detail.SLAT_T -- its depth off the backing (or the ceiling): the screens' slat depth
LH.SLAT_PITCH = Kit.Detail.SLAT_PITCH -- slats about this far apart: the screens' pitch
LH.BACK_T = Kit.Detail.PANELLING_D / 2 -- the wall slats' stand off the wall face: the house panelling's backing,
-- built where the wall is pale (the core's concrete south face)
LH.CLAD_D = LH.BACK_T + LH.SLAT_D -- the wall cladding's depth off the wall face; the wainscot stands as deep,
-- its face flush with the slats'
LH.REVEAL = Kit.Detail.RECESS -- the dark reveal between the slats and what is set into them
LH.CEIL_D = 2 * LH.SLAT_W -- the ceiling slats' depth under the slab (the hall's ceiling line): deep
-- battens, twice their width, their own section apart from the wall slats'
-- (the walls' slats die into them, not one run turning)
LH.GLOW_SLOTS = 4 -- ceiling slots that glow, evenly across the hall: a few soft lines
LH.FRAME_W = 2 * Kit.Detail.HANJI_W -- the hanji panel's walnut frame members: twice the main floor's hanji grid
-- members, a border that stands apart from the slats beside it
LH.MOON_GAP = Kit.Detail.HANJI_W -- the moon's bezel clear of the frame and of the floor number under it
-- the end wall's hanji panel over the floor, from the console's top to the ceiling slats' underside
LH.PANEL_Z0 = Kit.Detail.CONSOLE_Z
LH.PANEL_Z1 = Plan.LOBBY_H - LH.CEIL_D
-- the top of the floor number plate on the panel over the console's middle (Circulation.lobby: centred at
-- WORDMARK_CORE_Z, two FLOOR_SIGN_LINE lines at SIGN_LEADING inside a SIGN_MARGIN), which the moon keeps clear of
LH.PLATE_TOP = Kit.Detail.WORDMARK_CORE_Z
	+ Kit.Detail.FLOOR_SIGN_LINE * Kit.Detail.SIGN_LEADING
	+ Kit.Detail.SIGN_MARGIN
-- The end wall's moon disc on a panel spanning plan a0..a1 along the back wall: its centre along the wall and its
-- height over the floor, and its radius (Moon.build's, without its bezel): as large as fits inside the panel's frame
-- (FRAME_W) and over the floor number plate (PLATE_TOP), MOON_GAP clear of both, its bezel included
-- (Kit.Moon.radius). The one source for the disc's size and place (Core.floor, and any moon constructor that draws
-- it).
function LH.moon(a0, a1)
	local w, g = LH.FRAME_W, LH.MOON_GAP
	local lo, hi = math.max(LH.PANEL_Z0 + w, LH.PLATE_TOP) + g, LH.PANEL_Z1 - w - g
	local r = Kit.Moon.radius(math.min((a1 - a0) / 2 - w - g, (hi - lo) / 2))
	assert(r > 0, "Kit.LiftHall.moon: no room for the moon on the end wall")
	return (a0 + a1) / 2, (lo + hi) / 2, r
end
-- the Circulation.lobbyPieces layout each floor's lobby is fitted with (its Circulation.lobby level), by Kit.Lifts
-- key: the hanji panel spans that layout's console. A floor with no entry has no fittings: its panel takes the
-- CONSOLE_LOWER layout's console width, centred in the back wall's longest stretch clear of the fire door (Core.floor)
LH.CONSOLE_LOWER = "lower"
LH.Console = { [Kit.Lifts.STREET] = LH.CONSOLE_LOWER, [Kit.Lifts.LOWER] = LH.CONSOLE_LOWER, [Kit.Lifts.MAIN] = "main" }
LH.Console[Kit.Lifts.Narae] = LH.CONSOLE_LOWER
-- the floors (Kit.Lifts.Floors keys) whose end wall shows the moon; the others keep the plain backlit hanji panel
-- (the user, brief 15 item 28: G's concourse already has its moon)
LH.MoonFloors = { Kit.Lifts.LOWER, Kit.Lifts.MAIN }
-- the hall's shared finishes (Kit.Finish.LiftHall*): walnut for every slat and frame; dark stone for the
-- wainscot; the floor's pale stone (LiftHallFloor) for stone accents
Kit.Finish.LiftHallWalnut = Kit.Palette.Walnut -- wall and ceiling slats, the panel's frame
Kit.Finish.LiftHallStone = Kit.Palette.BlackStone -- the wainscot: the walls' own dark stone
Kit.Finish.LiftHallBacking = Kit.Finish.PanelBack -- behind the wall slats: matte black, so the slats read
Kit.Finish.LiftHallGlow = Kit.Palette.Glow -- the glowing ceiling slots and the hanji panel's backlight
-- ---- hall furniture (hall-furniture branch)
-- The lobby's furniture (Circulation.lobby): walnut and stone in the walls' vocabulary. Each piece stands on its plan
-- rect (Circulation.lobbyPieces, render_plan's) with its wall sides at the cladding's face (CLAD_D in from the wall)
-- and its front where the rect puts it, so no face comes nearer the lift riders' spots (Lifts.front) than the plan's.
-- the benches: an odd number of walnut slats on two walnut battens, each on a dark stone plinth kicked all round, so
-- the seat floats on its shadow; the middle slat is the Seat, on the bench's centre line
LH.BENCH_SLAT_GAP = Kit.Detail.SEAM_W -- the dark gap between the slats: the house's panel seam
LH.BENCH_PLINTH_W = Plan.LOBBY_BENCH_D / 2 -- a plinth's length along the bench: half its depth, so it reads as a
-- block under the seat, not a leg
LH.BENCH_SET = Kit.Detail.KICK_D -- the plinths' set-back from the seat's front and ends: the kick's
LH.BENCH_BATTEN_H = Kit.Detail.LEDGE_T -- a batten's height under the slats: a ledge board's thickness
-- the console: the walls' walnut slats on a dark body between walnut end panels, on a dark stone kick, under a top in
-- the floor's pale polished stone; its full plan rect, from its front on the plan's line (the riders' clearance) back
-- to the wall's face, where the cladding stops for it (Core.floor); the hanji panel's frame (CLAD_D deep) stands on the
-- top's back, so the top shows LOBBY_CONSOLE_D - CLAD_D in front of it
-- the moon jar (dalhangari) on the console's middle, under the floor number and the end wall's moon: a pale glazed
-- ball on a small foot ring, a short wide neck and a rolled lip; built of a ball and discs, as the stair's opal
-- globes and the hall's celadon vases
LH.JAR_D = Plan.LOBBY_CONSOLE_D - LH.CLAD_D - 2 * Kit.Detail.SEAM_W -- the body across: the top in front of the hanji
-- panel's frame less a seam each side, the largest
-- ball it holds
LH.JAR_FOOT = 0.35 -- the foot ring across, as a fraction of the body: a moon jar's small foot
LH.JAR_FOOT_H = Kit.Detail.LEDGE_T / 2 -- the foot ring's height: half a ledge board, a low ring under the ball
LH.JAR_MOUTH = 0.4 -- the neck across, as a fraction of the body: a moon jar's wide mouth
LH.JAR_NECK_H = Kit.Detail.LEDGE_T / 2 -- the neck's rise from where it meets the body: as low as the foot
LH.JAR_LIP = Kit.Detail.COLLAR_D -- the lip's roll proud of the neck: a collar's
LH.JAR_LIP_H = 2 * LH.JAR_LIP -- the lip's height: twice its roll, a round-looking bead
Kit.Finish.LiftHallJar = Kit.Palette.Ceramic -- the moon jar: the house's white ceramic, a pale glaze
Kit.Finish.LiftHallJarMouth = Kit.Palette.Hood -- the jar's mouth: the matte black of its dark inside
-- the planters: the house's planter box (Fitout.planter) in walnut with a lip of the floor's pale stone, and in it a
-- clump of bamboo: straight upright culms round a ring in the soil, each with leaf tufts down its upper part; all
-- decor, so the planter's faces are the piece's only collision (none nearer a rider's spot)
LH.BAMBOO = {
	height = Plan.LIFT_DOOR_H - Kit.Detail.HWA_PLANTER_H + Kit.Detail.PLANTER_GRASS_DROP, -- from the soil to the door
	-- heads' line, the tallest
	vary = 0.3, -- a culm is up to this fraction shorter than the tallest: a clump, not a row
	culms = 5, -- culms in the clump: a few, spread round
	ring = 0.9, -- the culms' feet round a ring this fraction of the soil's half width out: the
	-- soil's edge, so the culms stand clear of one another
	trunk = Kit.Detail.SLAT_W / 3, -- a culm's section: a third of a wall slat, so the culms read finer than the slats
	-- behind them
	leaf = 0.7, -- a leaf tuft's cube
	tufts = 3, -- tufts on a culm: one at its tip, the others down its length to alternate sides
	tuftStep = 0.15, -- the tufts this fraction of the culm's length apart
	seed = 27, -- the clumps' random seed (a planter adds its piece index): brief 15 item 27
}
-- a culm: the wall slats' wood in the planting's green
Kit.Finish.LiftHallBamboo = { Kit.Palette.Walnut[1], Kit.Palette.Foliage[2] }
-- the vitrine (the main lobby's north-east corner, Circulation.lobbyPieces; 6c-design decision 27, brief 25 item 6):
-- the console's vocabulary under glass. A dark stone plinth on a kick under a pale stone top (the case's floor), and on
-- it a glass case in a fine brass frame on its two open sides (the lobby's west and the south), lined in the slats'
-- walnut against the cladding (a ground a black item reads on), under a walnut cap that hides a lit diffuser
-- (Kit.Light.LiftVitrineGlow). The
-- night's featured items (Kit.Profile.Display.Featured) stand VITRINE_PER_LEVEL to a level on the top and on pale stone
-- shelves (opaque: Roblox draws nothing transparent behind Glass), the levels evenly up to the diffuser
LH.VITRINE_Z0 = Kit.Detail.CONSOLE_Z -- the case's floor over the hall's floor: the console's top, one line along
-- the back wall either side of the fire door
LH.VITRINE_Z1 = Plan.LIFT_DOOR_H -- the cap's top: the lift door heads' line it stands beside
LH.VITRINE_FRAME = Kit.Detail.FRAME_W -- the brass frame's members, square: a picture frame's, fine round the glass
LH.VITRINE_GLASS = LH.VITRINE_FRAME / 3 -- the glass, in the frame's middle plane: a third of it, a brass lip each side
LH.VITRINE_LINING = Kit.Detail.PANELLING_D -- the black lining against the cladding: the house panelling's depth
LH.VITRINE_PER_LEVEL = 2 -- items side by side on a level, along the case's length: two fit its 2.5
-- studs, three would stand closer than an item is wide

-- a spot's centre over the hall's floor: its carrier's top against the ceiling slats' underside
LH.MOUNT_Z = Plan.LOBBY_H - LH.CEIL_D - Kit.Detail.CARRIER_T / 2
-- the downlight disc round each spot's carrier, flush under the ceiling slats: the house's hidden downlight's size
-- (DOWNLIGHT across) and its lit diffuser's depth (DIFFUSER_T), so a guest sees where each pool comes from
LH.DISC_D = Kit.Detail.DOWNLIGHT
LH.DISC_H = Kit.Detail.DIFFUSER_T
LH.DISC = Kit.Palette.Glow -- the house's diffuser glow (README section 9: Neon only at low value)
-- a door spot's set-out from the lift leaves' hall face: as far out as the ceiling stands over the door head, so the
-- beam comes down the leaves steeply, under the floor indicator over the head
LH.DOOR_SET = Plan.LOBBY_H - Plan.LIFT_DOOR_H
-- the door spot's cone, in the vertical plane through the door's middle (angles from straight down, toward the
-- leaves positive): its edge toward the door meets the leaves at a standing guest's height (AVATAR_H), so the graphite
-- leaves catch the light where a guest stands, and its far edge meets the floor a door's width (LIFT_DOOR) out from the leaves; its
-- axis halves the two
local doorUp = math.atan(LH.DOOR_SET / (LH.MOUNT_Z - Plan.AVATAR_H))
local doorFar = math.atan((LH.DOOR_SET - Plan.LIFT_DOOR) / LH.MOUNT_Z)
local doorAxis = (doorUp + doorFar) / 2
-- the door spot's aim: the floor point under its axis, this far out from the leaves' hall face
LH.DOOR_AIM = LH.DOOR_SET - LH.MOUNT_Z * math.tan(doorAxis)
-- the sign spot's set-out from the floor number plate's face: the mount's height over the plate's middle, so it
-- shines at the plate 45 degrees down, its reflection thrown to the floor and not at a guest reading it
LH.SIGN_SET = LH.MOUNT_Z - Kit.Detail.WORDMARK_CORE_Z
-- the directory spot's set-out from the directory plate's face (brief 19 item 15): the same 45 degrees down, to the
-- plate's middle at eye height (PLAQUE_Z)
LH.DIRECTORY_SET = LH.MOUNT_Z - Kit.Detail.PLAQUE_Z
-- the full angle in degrees of a cone that spans `width` at `dist` along its axis
local function cone(width, dist)
	return math.deg(2 * math.atan(width / 2 / dist))
end
local doorReach = LH.MOUNT_Z / math.cos(doorAxis) -- a door spot to its aim on the floor
local signReach = math.sqrt(2) * LH.SIGN_SET -- the sign spot to the plate's middle, 45 degrees down
local directoryReach = math.sqrt(2) * LH.DIRECTORY_SET -- the directory spot to its plate's middle, 45 degrees down
local vaseReach = LH.MOUNT_Z - Kit.Detail.CONSOLE_Z -- the vase spot down to the console's top, where the jar stands
-- the fill (one in each glowing ceiling slot, Core.floor): the darkest floor value shared over the GLOW_SLOTS, as
-- their pools overlap on the floor, so it never evens the floor out; Range 24, the tested reach for this ceiling,
-- puts the floor (LOBBY_H down) well inside the falloff, where a Range of LOBBY_H leaves it black; shadows on, so
-- the benches and planters ground themselves
Kit.Light.LiftHallFill =
	{ class = "SurfaceLight", Face = Enum.NormalId.Bottom, Brightness = LH.DARKEST_FLOOR / LH.GLOW_SLOTS, Range = 24 }
-- the door spot (one per lift door), aimed at DOOR_AIM on the floor in front of the door (Front, its carrier turned
-- to look there): a grill hood's Brightness (HoodLight), the house's brightest pools, as the doors are what a guest
-- looks for; Angle is the cone between the leaves at AVATAR_H and the floor LIFT_DOOR out, so each door throws a pool
-- a door wide on the floor in front of it and lights its leaves up to a guest's height, with dark between the doors' pools;
-- Range puts the aim at REACH of it
Kit.Light.LiftDoorSpot = {
	class = "SpotLight",
	Face = Enum.NormalId.Front,
	Brightness = Kit.Light.HoodLight.Brightness,
	Range = doorReach / LH.REACH,
	Angle = math.deg(doorUp - doorFar),
}
-- the sign spot on the floor number plate (Front, aimed at its middle): the door spots' Brightness, so the plaque
-- stands out of the dim hall; Angle spans the plate's width (SIGN_W) at its middle; Range puts the middle at REACH
Kit.Light.LiftSignSpot = {
	class = "SpotLight",
	Face = Enum.NormalId.Front,
	Brightness = Kit.Light.LiftDoorSpot.Brightness,
	Range = signReach / LH.REACH,
	Angle = cone(Kit.Detail.SIGN_W, signReach),
}
-- the directory spot on the lobby's directory plate (brief 19 item 15, the user: "Add a small spot"; Front, aimed at its
-- middle): the sign spot's kind and Brightness, so its rows read out of the dim hall; Angle spans the widest directory
-- (SIGN_WIDE_W) at its middle; Range puts the middle at REACH
Kit.Light.LiftDirectorySpot = {
	class = "SpotLight",
	Face = Enum.NormalId.Front,
	Brightness = Kit.Light.LiftSignSpot.Brightness,
	Range = directoryReach / LH.REACH,
	Angle = cone(Kit.Detail.SIGN_WIDE_W, directoryReach),
}
-- the vase spot, straight down over the console's moon jar: the door spots' Brightness, an accent out of the dark; Angle
-- spans the console's plan depth (LOBBY_CONSOLE_D) at its top, so the jar and a disc of the stone top are lit and
-- the wall behind only grazed; Range puts the top at REACH of it
Kit.Light.LiftVaseSpot = {
	class = "SpotLight",
	Face = Enum.NormalId.Bottom,
	Brightness = Kit.Light.LiftDoorSpot.Brightness,
	Range = vaseReach / LH.REACH,
	Angle = cone(Plan.LOBBY_CONSOLE_D, vaseReach),
}
-- the planter spot, straight down over a planter: the door spots' Brightness, so the dark foliage reads; Angle
-- spans the planter (LOBBY_PLANTER) at its foot, so the bamboo and the lip are lit and the floor round it stays dark;
-- Range puts the foot at REACH of it
Kit.Light.LiftPlanterSpot = {
	class = "SpotLight",
	Face = Enum.NormalId.Bottom,
	Brightness = Kit.Light.LiftDoorSpot.Brightness,
	Range = LH.MOUNT_Z / LH.REACH,
	Angle = cone(Plan.LOBBY_PLANTER, LH.MOUNT_Z),
}
-- the vitrine's glow (the main lobby's case, Circulation.lobby; the user, brief 25 answer 5: "The case's own light
-- replaces the LiftPlanterSpot"): on the diffuser under its cap, shining down through the case: the planter spot's
-- Brightness (the door spots', an accent out of the dark), unshadowed, so it lights every level through the shelves;
-- its Range puts the hall's floor, the diffuser's height under it, at REACH of it (as the hall's spots reach their
-- aims; a Range of the drop alone leaves the floor at the falloff's end, unlit), so the night's items read out of the
-- dim hall and the case stands in a pool on the floor round its plinth
Kit.Light.LiftVitrineGlow = {
	class = "SurfaceLight",
	Face = Enum.NormalId.Bottom,
	Brightness = Kit.Light.LiftPlanterSpot.Brightness,
	Range = (LH.VITRINE_Z1 - Kit.Detail.VITRINE_CAP_H - Kit.Detail.DIFFUSER_T) / LH.REACH,
	Shadows = false,
}

-- A lift hall spot of fixture type `kind` (Kit.Light) into m, on a hidden carrier (CARRIER_T square, not queryable)
-- centred on world point `from`: turned to look at world point `to` (the spot's Face is Front), or, without `to`,
-- square to the world (its Face is Bottom: straight down, a line CFrame.lookAt cannot turn to). Round it, flush under
-- the ceiling (the carrier's top), a LiftDownlight disc (DISC_D across, DISC_H deep, in DISC) shows the fixture: a
-- fitting, no collision, touch or query, and no shadow, as the carrier's light shines from inside it. Returns the
-- carrier.
function LH.spot(m, kind, from, to)
	local t = Kit.Detail.CARRIER_T
	local c = Kit.boxAt(m, kind, 0, 0, 0, t, t, t, 0, Kit.Palette.Invisible, { decor = true, CastShadow = false })
	c.CFrame = to and CFrame.lookAt(from, to) or CFrame.new(from)
	c.CanQuery = false
	Kit.light(c, kind)
	-- the plan point and height of `from` (Kit.world's mapping undone), the disc's top on the ceiling
	local zTop = from.Y - Kit.Y0 + t / 2
	local disc = Kit.cylinder(
		m,
		"LiftDownlight",
		from.X,
		-from.Z,
		zTop - LH.DISC_H,
		zTop,
		LH.DISC_D / 2,
		LH.DISC,
		{ decor = true, CastShadow = false }
	)
	disc.CanQuery = false
	return c
end

-- The Sky Garden's lights (phase 5o): dusk light, warm, dim and short. About 30 fixtures in all.
-- a bollard's lens beside a walk: a pool on the paving about a walk wide; too small to throw a shadow worth its cost
Kit.Light.GardenBollard = { class = "PointLight", Brightness = 0.6, Range = 10, Shadows = false }
-- the lit slot in a flight's first riser, shining down the flight (the face is the riser's): the treads and the foot
Kit.Light.GardenStep = { class = "SurfaceLight", Brightness = 0.5, Range = 6, Angle = 120, Shadows = false }
-- a paper lantern in the jeongja: the maru and the posts, with their shadows on the plinth
Kit.Light.GardenLantern = { class = "PointLight", Brightness = 0.8, Range = 14 }
-- a feature pine's uplight at its foot, up into the canopy (Range reaches the tallest pine's top), with shadows
Kit.Light.GardenUplight = { class = "SpotLight", Face = Enum.NormalId.Top, Brightness = 1, Range = 36, Angle = 40 }
-- the ring of warm lights over GUST's park pond (Kit.Hall.Pond), so the water reads at night (brief 79 item 15)
Kit.Light.GardenPond = { class = "PointLight", Brightness = 3, Range = 14, Shadows = false }

-- The district's enterable shops (phase 5o, Shops.luau): warm and short, three lights a shop; the boutique's own
-- lights follow ShopTask.
-- a shop's ceiling downlight (Fitout.downlight): Range 16 reaches the floor from the 14-stud shop ceiling (the tea
-- shop's 11.5) with margin; half a HwaDown, as a small lit room needs no more; shadows on (fittings stand under it)
Kit.Light.ShopDown = { class = "SurfaceLight", Face = Enum.NormalId.Bottom, Brightness = 0.5, Range = 16, Angle = 90 }
-- the Glow back of a fridge or a flower chiller (its face the one toward the room): the goods and the aisle in front;
-- a backlit panel, so no shadows
Kit.Light.ShopCase = { class = "SurfaceLight", Brightness = 0.6, Range = 6, Shadows = false }
-- a fabric lantern (the noodle bar's three, the tea counter's, the reading nook's): a lamp's reach (Kit.Light.Lamp),
-- dimmer, with shadows off the bar, the cushions and the chair
Kit.Light.ShopLantern = { class = "PointLight", Brightness = 0.8, Range = 8 }
-- the phone repair's bench lamp: a narrow pool on the work mat under it, no shadows
Kit.Light.ShopTask =
	{ class = "SpotLight", Face = Enum.NormalId.Bottom, Brightness = 1, Range = 6, Angle = 60, Shadows = false }
-- The MOONLIGHT boutique (Shops' boutique, 6c-design decision 27): a black-glass and brass room lit as a jeweller's,
-- the cases and the table its brightest places.
-- a ceiling downlight over the long table: HWA's hidden downlight (its Brightness and its 60 degree pool, about the
-- table's width from the ceiling) with ShopDown's Range for a shop's ceiling; shadows on, so the flair throws its
-- shadows on the pads
Kit.Light.BoutiqueDown = {
	class = "SurfaceLight",
	Face = Enum.NormalId.Bottom,
	Brightness = Kit.Light.HwaDown.Brightness,
	Range = Kit.Light.ShopDown.Range,
	Angle = Kit.Light.HwaDown.Angle,
}
-- a ceiling downlight over a wall vitrine's front: BoutiqueDown's, unshadowed, so it reaches the case's levels through
-- its lid and shelves as well as lighting its glass front and plinth
Kit.Light.BoutiqueCaseDown = table.clone(Kit.Light.BoutiqueDown)
Kit.Light.BoutiqueCaseDown.Shadows = false
-- a wall vitrine's case light, on the glow strip in its head shining down: the house's lit back-bar shelves'
-- Brightness (BackBar); a lamp's Range, so it reaches the tallest case's lowest level from its head; unshadowed, so it
-- lights every level through the shelves
Kit.Light.BoutiqueCase = {
	class = "SurfaceLight",
	Face = Enum.NormalId.Bottom,
	Brightness = Kit.Light.BackBar.Brightness,
	Range = Kit.Light.Lamp.Range,
	Shadows = false,
}

-- ======== phase 5o atmosphere (b3; docs/detail-notes/5o-atmos/design.md): the street's and the Sky Garden's sound,
-- the lifts' hum, and the outdoor lights on the 20-minute day ========

-- Assets from the library survey (docs/detail-notes/5o-atmos/audio-candidates.md; none auditioned: the user's Play
-- review decides)
Kit.Sound.Assets.LiftHum = {
	id = 9119131979,
	name = "Shuttle Craft Mid Size Interior 1 (PSE)",
	why = "a lift ride (Kit.Lifts.Hum): a steady cabin hum with no events, a 36 s loop; the library has no clean lift "
		.. "motor, and a craft's cabin suits a quiet future lift",
	volume = 0.3,
}
Kit.Sound.Assets.StreetTraffic = {
	id = 9112822203,
	name = "Las Vegas Traffic 2 (PSE)",
	why = "the street's traffic bed at ground level: sparse vehicles and distant pass-bys, no horns, a 39 s loop; no "
		.. "electric-vehicle bed exists, so the near cars carry their own hum (Kit.Sound.CarHum)",
	volume = 0.3,
}
Kit.Sound.Assets.StreetWalla = {
	id = 9112787153,
	name = "Gas Town Canada 2 (PSE)",
	why = "the sidewalks' and the plaza's crowd: tourists and light walla outdoors, a 62 s loop, no clear words",
	volume = 0.3,
}
Kit.Sound.Assets.Crossing = {
	id = 9118777437,
	name = "Scanner Beeps 10 (PSE)",
	why = "the crossings' walk signal: a short clean tone (0.8 s) the street script repeats; a stand-in, as the "
		.. "library has no walk signal, Korean or other",
	volume = 0.4,
}
Kit.Sound.Assets.GardenWater = {
	id = 9120557315,
	name = "Water Fountain 2 (PSE)",
	why = "the Sky Garden's pool and stepping stones: an outdoor fountain, splashing and plopping, no birds, 66 s; low, "
		.. "as the pool is still and only its spill is heard",
	volume = 0.2,
}
Kit.Sound.Assets.Birds = {
	id = 9112832297,
	name = "Mountain Birds 2 (PSE)",
	why = "the Sky Garden by day: light, distant birds in heavy air, a 40 s loop; sparse, for a garden this high",
	volume = 0.3,
}
Kit.Sound.Assets.Insects = {
	id = 9112835862,
	name = "Night Ambience 1 (PSE)",
	why = "the Sky Garden at night: a solitary cricket and owls, a 50 s loop; the gentlest night bed",
	volume = 0.3,
}

-- Outdoor zones (DistrictSound's, and the Sky Garden's, which no module builds), the shape of Kit.Sound.Zones but placed
-- from DistrictPlan and SkyGardenPlan (Systems.Sound builds every Zones entry from the building's own points, so these
-- stay apart). Each places its points `far` apart along its runs, so neighbouring emitters' reaches overlap by half
-- and a bed has no gap. Garden: a faded pair the client (DayNight) swaps on the day: `day` while the sun is up,
-- `night` from sunset to sunrise (Kit.Atmosphere.Sun), each eased over `fade` seconds; both built at full (1), each
-- client setting the one off.
Kit.Sound.Outdoor = {
	-- along every street's centre line, at ear height over the road: the city's traffic between the cars' own hums
	Traffic = { sounds = { "StreetTraffic" }, mode = TAPERED, near = 20, far = 120 },
	-- along every sidewalk and across the plaza, the market and the transit stop: the crowd
	Walla = { sounds = { "StreetWalla" }, mode = TAPERED, near = 8, far = 40 },
	-- along the west observation deck, open to the sunset corridor (the portal's wind, Kit.Sound.Assets.Wind)
	Wind = { sounds = { "Wind" }, mode = TAPERED, near = 10, far = 60 },
	-- along the reflecting pool and at the stepping stones' crossing
	Water = { sounds = { "GardenWater" }, mode = TAPERED, near = 6, far = 40 },
	-- over the gardens: birds by day, insects at night
	-- (fade: seconds, a slow change, never a cut; at the sunset pace a few game minutes)
	Garden = {
		sounds = { "Birds", "Insects" },
		faded = { Birds = 1, Insects = 1 },
		day = "Birds",
		night = "Insects",
		fade = 8,
		mode = TAPERED,
		near = 15,
		far = 60,
	},
	-- the district's sound cells: a carrier's cell (cell x cell studs of plan) is an Atomic model holding one player
	-- per sound wired to the cell's emitters, so a player streams in with the emitters it feeds and a client holds
	-- only the nearby cells' players; about a quarter of the district's width
	cell = 400,
}
-- The crossings' walk signal (DistrictSound builds it, the street script plays it): per signalled node a player of
-- `sound`, wired to an emitter at each end of each of its crosswalks (the curbs, ear height); the street script plays
-- it while the node's walk phase (P) is green, every `steady` seconds, and while it flashes once per lamp change
-- (twice per TRAFFIC.flash_hz cycle), faster, as Seoul's signals speed up before the red. Each node's carriers are
-- tagged `tag` so the script finds them as they stream.
Kit.Sound.Crossing = {
	sound = "Crossing",
	tag = "DalbitCrossing",
	steady = 1, -- seconds: a calm tick, slower than the flash's beat (DistrictSound asserts it)
	mode = TAPERED,
	near = 3, -- a pole's speaker: full at the curb
	far = 25, -- heard at the crosswalk's end and on the walk behind it, faint across the road
}
-- The ground cars' hum (the street script, on each client): an emitter on every car's body fed by `sounds` in turn
-- (the air taxis' two takes, Kit.Sound.TaxiHum), one shared player per sound; the emitter's roll-off is the pass-by.
-- far stays well inside TRAFFIC.car_range (asserted), so every car heard is one CarMotion moves.
Kit.Sound.CarHum = {
	sounds = Kit.Sound.TaxiHum.sounds,
	mode = TAPERED,
	near = 6, -- about a car's length: full alongside
	far = 60, -- a street's width and a little: a car is heard crossing the next junction
}

-- Kit.Settings: each player's settings (the module KitSettings, run here).
local applySettings = require(script.Parent.KitSettings)
applySettings(Kit)
-- reduce motion's player attribute, for the scripts that read their values elsewhere: ClubShake and ClubRig (from
-- ReplicatedStorage.ClubLife), LiftClient (from ReplicatedStorage.DalbitLifts.Config, with the rumble's values) and the
-- Building's Ambient script (from its attributes, Kit.Motion)
Kit.House.ReduceMotion = Kit.Settings.Client.Prefix .. "ReduceMotion"
Kit.Display.ScreenReduceMotion = Kit.House.ReduceMotion
Kit.ClubLife.Client.ReduceMotion = Kit.House.ReduceMotion
Kit.Motion.ReduceMotion = Kit.House.ReduceMotion
Kit.Lifts.Rumble.ReduceMotion = Kit.House.ReduceMotion
-- the strobes' steady glow under the "Strobe" cue for a player with reduce motion on, a share of StrobeBrightness
-- (and of a lit strobe lens): dim enough to read as a cue, not a light show, and never a flash (ClubRig)
Kit.ClubLife.Client.CalmFlash = 0.15

-- Kit.Profile: the player profile (the module KitProfile, run here).
local applyProfile = require(script.Parent.KitProfile)
applyProfile(Kit)

-- Kit.Store: the Robux store's passes, packs and moments (the module KitStore); its derived lines below.
local makeStore = require(script.Parent.KitStore)
Kit.Store = makeStore()
-- the VIP pass's perks: one BODY line each under YOURS FOR GOOD in STORE's pane (BC-MOON-10; the Store board), its
-- MOON multiplier read from Multiplier
Kit.Store.Passes.Vip.Perks = table.freeze({
	"GOLD VIP TITLE",
	"THE VIP SET OF FOUR",
	string.format("%gX MOON FROM PLAY", Kit.Store.Multiplier.Vip),
	"A FREE CONFETTI EVERY DAY",
	"FIRST CALL ON THE VIP BOOTHS",
})
for _, group in { Kit.Store.Passes, Kit.Store.Packs, Kit.Store.Moments, Kit.Store.Items } do
	for _, entry in group do
		table.freeze(entry)
	end
	table.freeze(group)
end
table.freeze(Kit.Store.Kinds)
table.freeze(Kit.Store.PassOrder)
for _, key in Kit.Store.PackOrder do
	assert(Kit.Store.Packs[key], "Kit.Store.PackOrder: no pack " .. key)
end
for _, key in Kit.Store.MomentOrder do
	assert(Kit.Store.Moments[key], "Kit.Store.MomentOrder: no moment " .. key)
end
for _, key in Kit.Store.EclipseMoments do
	assert(table.find(Kit.Store.MomentOrder, key), "Kit.Store.EclipseMoments: " .. key .. " is not a moment listed")
end
table.freeze(Kit.Store.PackOrder)
table.freeze(Kit.Store.MomentOrder)
table.freeze(Kit.Store.EclipseMoments)
assert(Kit.Store.Passes[Kit.PhotoMode.PassKey], "Kit.PhotoMode.PassKey: no such pass in Kit.Store.Passes")
table.freeze(Kit.Store.Retry)
table.freeze(Kit.Store.PolicyKeys)
table.freeze(Kit.Store.Multiplier)
table.freeze(Kit.Store.MomentWords)
table.freeze(Kit.Store.MomentRetry)
table.freeze(Kit.Store.MomentModules)
-- The parts' finishes by name (Catalogue.Parts' f): a Palette entry where one fits, else a composition of two
-- ({ Base, Toward, Mix, Material, Transparency, Reflectance }, as Kit.Food.Models writes them) or the item's own
-- colour, each with its reason. Built-in materials only.
do
	local P = Kit.Palette
	-- silk: the colour in SmoothPlastic with a faint sheen, so it reads as silk, not the velvets' or wools' Fabric
	local function silk(colour)
		return { P.Ceramic[1], colour, Reflectance = 0.06 }
	end
	Kit.Profile.Finish = {
		Brass = P.Brass,
		BrassShade = { Base = P.Brass, Toward = P.Fin, Mix = 0.45 }, -- brass in shadow: a moon's craters, hammer marks
		Gold = P.Gold, -- gilt and gold rims: UMBRA's gold leaf, the house's one gilded finish
		Stainless = P.Stainless,
		Walnut = P.Walnut,
		Hood = P.Hood, -- matte black hard parts: a visor, a headset, a handle
		BlackCloth = { M.Fabric, P.Black[2] }, -- the black cap's and the umbrella's cloth
		Lacquer = P.Lacquer, -- black lacquer
		RedLacquer = { P.Lacquer[1], rgb(132, 26, 30), Reflectance = P.Lacquer.Reflectance }, -- the red of red lacquer
		-- ware (none in the Palette), with black lacquer's gloss
		Pearl = { P.Ceramic[1], P.Ceramic[2], Reflectance = 0.3 }, -- the tableware's white with a pearl's lustre
		Nacre = { Base = P.Ceramic, Toward = P.Celadon, Mix = 0.3, Reflectance = 0.35 }, -- mother-of-pearl: white
		-- shot with a cool green, glossier than pearl
		Enamel = { P.Ceramic[1], P.Ceramic[2], Reflectance = 0.15 }, -- ivory enamel: the white with a glaze's gloss
		Graphite = P.BlackStone, -- UNBROKEN's graphite (Kit.Celeb's group colour)
		SignalRed = { P.Ceramic[1], P.LaserRed[2] }, -- UNBROKEN's signal red as enamel, unlit
		SignalGlow = P.LaserRed, -- the lightstick's lit head (brief 23 answer 9: the fans' lightsticks): the signal
		-- red lit outside ECLIPSE, as the sky car's tail lamps are (Kit.SkyCar.Lamps)
		HexBlack = P.Hood, -- HEXA's mask black (builder4's HexMask)
		HexEdge = P.Kimchi, -- HEXA's mask edge (builder4's HexEdge: the Palette's red outside ECLIPSE)
		SilkOxblood = silk(P.Oxblood[2]),
		SilkTeal = silk(P.TealVelvet[2]),
		SilkIvory = silk(P.Ceramic[2]),
		SilkRoyal = silk(P.RoyalVelvet[2]),
		SilkSignal = silk(P.LaserRed[2]),
		ChainBlack = P.Grate, -- blackened steel
		ToqueCloth = P.Ceramic, -- the chef's starched white: the tableware's white in SmoothPlastic, crisp, where
		-- Fabric's weave reads as a knit cap
		Wool = P.CharcoalWool, -- the beret, the headset's cushions
		VisorEdge = P.UvViolet, -- the club visor's violet edge: ECLIPSE's violet, lit
		TintLens = P.SmokedBronze, -- warm tinted lenses
		ShieldLens = P.Water, -- the shield shades: dark, opaque, mirror-bright
		Onggi = { P.Ceramic[1], P.Walnut[2], Reflectance = 0.08 }, -- onggi's brown glaze: the walnut's brown, fired
		OnggiClay = { M.Slate, P.Bark[2] }, -- onggi's unglazed foot: the darker raw clay
		SmokedGlass = { Base = P.EclipseGlass, Toward = P.Glass, Mix = 0.45 }, -- smoked glass: the lower facade's
		-- near-black tint lifted toward the house glass to a cool smoke grey, so a small
		-- cup reads grey, not black; it keeps the tint's transparency and sheen
		Celadon = P.Celadon,
		Ceramic = P.Ceramic, -- the celadon's white inlay (sanggam)
		Crystal = {
			Base = P.Glass,
			Toward = P.LedWhite,
			Mix = 0.5,
			Material = M.SmoothPlastic,
			Transparency = 0.45,
			Reflectance = 0.25,
		}, -- cut crystal: the house glass's cool clear brightened toward the cool-white LED (the
		-- Palette's Crystal is the chandelier's warm cream), less transparent than the house
		-- glass so a small cut piece keeps its facets, with a crystal's sparkle. In
		-- SmoothPlastic: Roblox draws no Glass part behind Glass, and the tumbler's facet
		-- blocks lap one another and its band of cuts, so in Glass they show black
		-- patches; transparent SmoothPlastic draws every facet, the laps reading as the
		-- cuts' lines
		Glass = { Base = P.Glass, Transparency = 0.5, Reflectance = 0.2 }, -- the house glass, less transparent, so the
		-- thin walls of a piece this small still show
		-- the liquid a cup is poured: the house glass's soju (Kit.Food.Models.Finish.SojuLiquid), opaque, since a
		-- transparent part vanishes behind Glass
		Liquid = { Base = P.SojuGlass, Toward = P.Ceramic, Mix = 0.6, Material = P.Ceramic[1] },
		Copper = { M.Metal, rgb(176, 104, 62) }, -- copper's own colour, redder than Brass
		Moonstone = { Base = P.Ceramic, Toward = P.Glass, Mix = 0.25, Material = M.Marble, Reflectance = 0.15 }, -- a
		-- milky white stone with a cool sheen
		Titanium = { M.Metal, rgb(112, 116, 120) }, -- titanium's grey, darker and cooler than Stainless
		TitaniumBlack = { M.Metal, P.Hood[2] }, -- matte black titanium
		LitTip = P.LedWhite, -- the TITANIUM 2100's lit tips: the house's cool-white LED (the HUD's Led)
		Stoneware = P.BlackStone, -- black stoneware's matte glaze
		StonewareClay = { M.Concrete, P.Charcoal[2] }, -- its unglazed rim and foot
	}
end
-- The catalogue on show (6c-design decision 27; brief 25 item 6): the boutique at G (Shops' boutique, DistrictPlan.BOUTIQUE)
-- and the vitrine in the 151 lift hall (Circulation.lobby's vitrine). Each place an item stands is an empty Attachment
-- tagged AnchorTag (the builds make them): in the boutique Display = Boutique and Slot = its catalogue slot (a wall
-- vitrine's wearable slot, or a flair group's on the long table); in the lift hall Display = Lift and Index = 1 ..
-- Featured. The server (DalbitProfile's Displays) builds each slot's items at the boutique's anchors and the night's
-- featured items at the vitrine's, anchored and unlit. The vitrine's ProximityPrompt (tagged PromptTag, PromptText as its
-- ActionText) opens the MOON panel's SHOP (ProfileState.openShop) on the client; the boutique's vitrines carry the
-- same prompt with the anchor's slot as its Slot attribute.
Kit.Profile.Display = {
	AnchorTag = "DalbitDisplayAnchor", -- CollectionService tag of every display anchor (an Attachment)
	PromptTag = "DalbitShopPrompt", -- CollectionService tag of every prompt that opens SHOP
	DisplayAttribute = "Display", -- an anchor's place: one of Places
	Places = { Boutique = "Boutique", Lift = "Lift" },
	-- the boutique's display risers and pads, by the names Shops builds them under and DisplaySpare reads: Riser the
	-- black block, Top the plate over it (an anchor's part), Link the ObjectValue under Top that points at Riser; Pad
	-- and Step the flair group's pad and row steps (an anchor's part), Rim the pad's brass edge. DisplaySpare hides an
	-- empty anchor's parts (HiddenTransparency, not queryable) and keeps each part's built Transparency and CanQuery in
	-- the SavedTransparency and SavedCanQuery attributes until it is shown again
	Spare = {
		Riser = "Riser",
		Top = "RiserTop",
		Link = "RiserBlock",
		Pad = "FlairPad",
		Step = "FlairStep",
		Rim = "PadRim",
		SavedTransparency = "SpareTransparency",
		SavedCanQuery = "SpareCanQuery",
		HiddenTransparency = 1,
	},
	SlotAttribute = "Slot", -- a boutique anchor's (and its prompt's) catalogue slot
	IndexAttribute = "Index", -- a lift anchor's place in the night's featured list, 1 .. Featured; a boutique
	-- anchor's place among its slot's anchors, which take the slot's items in order
	ItemAttribute = "Item", -- the item id an anchor shows (the server sets it, the prompt reads it)
	RoomAttribute = "Room", -- an anchor's room (a Vector3 in its own axes: X width along its RightVector,
	-- Y height up from it, Z depth along its LookVector, centred on it in X and Z):
	-- an item larger shows scaled down to fit (DisplayRules.fit); without one, life
	-- size
	Featured = 6, -- the vitrine's items each night (decision 27: six featured items)
	PromptText = "SHOP", -- the prompts' ActionText: the MOON panel's tab it opens
	PromptDistance = 8, -- studs from a player to a display prompt (its MaxActivationDistance): an arm's
	-- reach in front of a case, under the lift call's CallDistance
	Model = "Display_%s", -- an item's Model under its anchor's part, by the anchor's name
	DayCheck = 60, -- seconds between the server's looks for a new UTC day (the featured items
	-- change at 00:00 UTC, with DAILY): a minute late at most, one clock read a minute
	FeaturedText = "FEATURED", -- the vitrine's prompt's ObjectText: what the case shows (the day's featured
	-- items), as a boutique prompt's is its slot
	-- an item's display scale (DisplayRules.fit): it fills Fill of its anchor's Room, scaled up to MaxScale times life
	-- size or down as far as it must. MaxScale 3: a 0.22-stud soju cup or a pin shows about 0.66 studs (20 cm), which
	-- reads from the aisle (PromptDistance off); more would turn jewellery into props. Fill keeps a gap between
	-- neighbours and to the glass
	MaxScale = 3,
	Fill = 0.85,
	-- the boutique's finishes that the Palette composes (Shops' fin reads them by name): CaseGlass, the cases' glass
	-- (the vitrines' and the 151 lift hall's), SmoothPlastic in the house glass's tint, as clear as low-iron display
	-- glass: Roblox draws no Glass-material part behind Glass, and the items' smoked glass and crystal must show through
	-- it; Mirror, the try-on mirrors, a smoked boutique mirror: the Palette's dark still water (opaque dark glass) with
	-- a mirror's Reflectance. A Roblox mirror reflects only the sky's cubemap, never the room, so in a pale tint it
	-- reads as a frosted sheet; over a near-black tint the sky's reflection reads as the sheen on smoked glass, dark
	-- between the brass frames, as the house's other mirrors (ClubMirror, HwaMirror: Water)
	Finish = {
		CaseGlass = { Enum.Material.SmoothPlastic, Kit.Palette.Glass[2], Transparency = 0.9, Reflectance = 0.1 },
		Mirror = { Kit.Palette.Water[1], Kit.Palette.Water[2], Reflectance = 0.6 },
	},
	-- the boutique's lettered signs (the fascia's lit box and the brass wordmark; Shops.signText): the world-display
	-- spacing (docs/ops/rules.md) in Kit.Display's Unit, px of the sign's SurfaceGui, as the lift directories': margin
	-- inside the face's edge, pad inside each line's box, gap between the lines' boxes. pps per sign so each line's
	-- text stays under Roblox's 100 px text cap: the fascia's at the wordmark's density, the smaller brass wordmark's at
	-- twice it (its spacing half as many studs)
	Sign = {
		margin = 3 * Kit.Display.Unit,
		pad = 2 * Kit.Display.Unit,
		gap = 2 * Kit.Display.Unit,
		FasciaPps = Kit.Detail.WORDMARK_PPS,
		WordmarkPps = 2 * Kit.Detail.WORDMARK_PPS,
	},
	-- the rig part sizes a wearable on show is built at (ProfileParts.display: every length in its unit, a rig part's
	-- size along an axis): Roblox's blocky R15 at body scale 1, as tests/parts.luau's stand-in rig, so an item shows
	-- life size, as worn by a body of AVATAR_H. It holds just the rig parts that Catalogue.PartSlots and the item specs
	-- take a unit from (tests/display.luau checks each is here)
	Rig = {
		UpperTorso = Vector3.new(2, 1.6, 1),
		Head = Vector3.new(1.2, 1.2, 1.2),
		LeftHand = Vector3.new(1, 0.3, 1),
		LeftUpperLeg = Vector3.new(1, 1.2, 1),
	},
}
-- (section end: Kit.Profile)
-- ======================================================================================================

-- The outdoor lights on the day (the district's street lamps, the transit shelter and the market stalls; the Sky
-- Garden's lanterns, step lights, bollards and uplights): a part tagged `tag` (Kit.dayNight) is lit from a ClockTime
-- to its dawn mirror (Kit.Atmosphere.Sun) by ReplicatedStorage.DalbitSky.DayNight on each client: its attribute
-- `attribute` when set, else the hour of its light's kind (its Kit.Light child, by name) in `kinds`. Lit: its lights
-- on and a Neon part its own finish; off: its lights off and a Neon part `off`'s, the dark lens the signal lenses
-- show unlit (District's Lens). A tagged AudioFader (the garden's birds and insects) plays by day or by night instead.
-- The six shops' interiors, the lit interiors behind the other shopfronts, the signs' light boxes, the lobbies and
-- Dalbit's canopy stay lit all day: tagged with `allDay` as their OnAt. The signal lamps are CarMotion's, untagged.
-- Published on SkySync as the DayNight Configuration.
do
	local A = Kit.Atmosphere
	-- the garden at the sky junction lights as the sun goes down the corridor; the street last, at Blue, when every
	-- lit skyline floor is on (ContextPlan.CITY.full_by; DalbitSky asserts the street is not earlier), so the
	-- city wakes from the towers down to the street
	local garden, street = A.Sun.set, A.Keys.Blue.ClockTime
	A.DayNight = {
		tag = "DayNight",
		attribute = "OnAt",
		kinds = {
			GardenLantern = garden,
			GardenStep = garden,
			GardenBollard = garden,
			GardenUplight = garden,
			GardenPond = garden,
			StreetLamp = street,
			Lamp = street,
		},
		street = "StreetLamp", -- the kind DalbitSky checks against the city's full_by
		-- the OnAt of a part lit all day: ClockTime's first hour, so every ClockTime (0 up to Sun.day) is at or after
		-- it and SkyLit has it lit at every hour
		allDay = 0,
		off = Kit.Palette.Water,
		-- a tagged AudioFader's attributes (the garden's sound): `sound` "day" or "night", when it plays; `fade` the
		-- seconds it eases over
		sound = "Sound",
		fade = "FadeS",
	}
end

-- Tag part for the day's lights (Kit.Atmosphere.DayNight): lit from ClockTime onAt (to its dawn mirror), or, without
-- it, from its light's kind's hour. Returns part.
function Kit.dayNight(part, onAt)
	local DN = Kit.Atmosphere.DayNight
	if onAt then
		part:SetAttribute(DN.attribute, onAt)
	else
		local kind = nil
		for k in DN.kinds do
			kind = kind or (part:FindFirstChild(k) and k)
		end
		assert(kind, "Kit.dayNight: " .. part.Name .. " has no onAt and no light of a kind in Kit.Atmosphere.DayNight")
	end
	game:GetService("CollectionService"):AddTag(part, DN.tag)
	return part
end

-- SKY GATE's park as a staff site (Kit.Npc.ParkSite): the key the house's NPCs know the park by in place of a floor's
local PARK_SITE = "SkyGatePark"
-- Kit.Npc: the house's NPCs, parties and staff (the module KitNpc, run here).
local applyNpc = require(script.Parent.KitNpc)
applyNpc(Kit, Plan, { ParkSite = PARK_SITE, SkyCarBar = SKY_CAR_BAR, SkyCarPost = SKY_CAR_POST })
-- the stand frames (KitNpc) are the club's too
Kit.ClubLife.StandFrames = Kit.Npc.StandFrames

-- Kit.Streets: the ground pedestrians' values (the module KitStreets).
local makeStreets = require(script.Parent.KitStreets)
Kit.Streets = makeStreets()
-- studs between the lanes across a crossing (StreetRoute.lanes): a standing body's width, so bodies waiting at one curb
-- stand side by side
Kit.Streets.LaneStep = Kit.Npc.StandRoom
-- a street body stepping aside from a sky car that comes low over its way (brief 69 item 15; StreetDodge holds the rule
-- and its Config type). Their first values, for tuning in Play. The cars are Workspace[Kit.SkyCar.Names.CarFolder]'s; a car's footprint radius is read from its
-- built model, so no car size is copied here. Sky-car maintains these until the streets have an owner.
Kit.Streets.SkyCarDodge = {
	-- studs: a car's Root (its soles) this far over a body's feet, at most, is low over it (about two storeys)
	LowOver = 24,
	-- studs: a car's Root this far under a body's feet, at most: a car settling on the road beside a raised footway still
	-- counts, one on a level well below (a road under a deck) does not
	LowUnder = 4,
	-- studs a body steps clear of a car's footprint: its own standing room and the path agent's radius
	AsideRoom = Kit.Npc.StandRoom + Kit.Npc.AgentRadius,
	-- seconds ahead a moving car's footprint is projected: four of the street's ticks (Kit.Streets.Tick, the scan's
	-- period), so a car is seen coming several scans before it arrives, at any speed
	AheadTime = 4 * Kit.Streets.Tick,
	-- studs a second: a car slower than this is still (parked, landed or hovering in place) and orders no one aside;
	-- a walking body is routed round it instead
	StillUnder = 1,
	-- studs: a still car's Root this far over a body's feet, at most, is in its way: under a standing body's head (the
	-- path agent's height); a body walks under one hovering higher
	StillOver = Kit.Npc.AgentHeight,
	-- studs a routed body passes clear of a still car's footprint radius: the path agent's radius
	PassRoom = Kit.Npc.AgentRadius,
	-- seconds a body stands on where it stepped once its order ends (it is off the car's projected footprint), before
	-- it walks on; a body that walks back into the footprint is ordered aside again
	AsideHold = 1.5,
}
-- where the house's leaving guests are released when the street floor's lift hall stands off the site (Kit.ARRIVAL.Gust:
-- the G elevator hall on Kit.GroundHall): walked out of its core door to this plate point on the hall's frame, at its
-- finished floor's level, and removed there, counted out (StreetRoute.hallRelease, Streets). The middle of
-- gust-lobby's landing in front of the core door (its numbers: GUST.Lobby local x LandingX, z 0; local x is plate y
-- less Kit.GroundHall.plateY, local z plate x less its plateX). The exit through GUST's street portal and on along a
-- street route follows gust-lobby's fit-out and the street route's Rust rewrite (docs/detail-notes/66/move-plan.md
-- section 8, the Streets row)
do
	local LandingX = { -30, -18 } -- gust-lobby's landing's local x range
	Kit.Streets.HallRelease = {
		x = Kit.GroundHall.plateX,
		y = Kit.GroundHall.plateY + (LandingX[1] + LandingX[2]) / 2,
	}
end

-- ======== phase 5g: the Sky Garden's lit ceiling art (brief 16; docs/detail-notes/5g/ink-research.md) ========
-- The painting's palette: a Korean ink landscape in Jeong Seon's manner, a mosaic of single-colour tiles on the
-- soffit over the Sky Garden. Brief 16 section 1 makes it the user's one exception to README section 1's no-neon and
-- one-warm-colour rules, for this ceiling only, its Neon at night only (DayMaterial, NightMaterial and NightNeon,
-- below). studio/context/skyceiling_plan.py paints the tile grid from these
-- values. Each ink step is K laid over the current paper at its coverage (paper:Lerp(K, coverage)): by day over
-- Paper, at night over the drifting paper, so the pale steps follow the paper and the dark ones hold (research R4).
-- The ink steps are six, on an even coverage ladder from R4's darkest, so that every step, the palest ink to the
-- paper included, is at least Step apart in Rec.601 luma ratio (b2's ruling); the palest lands on the palest wash
-- R4 measured on Inwang jesaekdo. The other colours hold through the night unless their comment says otherwise.
Kit.SkyArt = {
	-- by day: an unlit ink painting on a pale panel (the user: "a digital art installation")
	Paper = rgb(222, 225, 228), -- the ground: the unlit panel's cool pale white; the mist, the empty space (여백) and
	-- the granite's lit faces
	K = rgb(30, 32, 42), -- the ink: a cool pine-soot black, never pure black, so the darkest tile reads as
	-- shadow, not a hole in the ceiling (R4)
	Ink1 = 0.92, -- 焦墨, charred (R4's darkest): the layered near-black of the forests and the summit,
	-- the pines, the pavilion's roof, the darkest Mi dots
	Ink2 = 0.77, -- 濃墨, dense: the granite's deep clefts and shadow edges, the hills' hollows, the
	-- forests' needle streaks, Mi dots
	Ink3 = 0.62, -- 重墨, heavy: the granite's vertical stroke lines and contours, the hills' lower
	-- slopes, the summit's wet streaks
	Ink4 = 0.47, -- 淡墨, light: the hills' bodies under their dots, the granite's lit-side strokes
	Ink5 = 0.32, -- 淸墨, clear: the hills' lit crests, the granite's shaded faces, the mist's inner fringe
	Ink6 = 0.17, -- the palest wash: the granite's faces, the hills' ridge lines (Inwang: ridges pale),
	-- the mist's outer fringe, the haze behind the far peaks
	Indigo = rgb(152, 176, 200), -- 쪽, pale indigo (담채): the far peaks behind the granite (R4); at night it keeps its
	-- ratio to Paper, so on the cool night panel it stays a distinct blue tint
	Ochre = rgb(208, 171, 114), -- 황토, a pale ochre wash (담채) on the lit slopes of a few earthen hills (R4)
	Moon = rgb(238, 206, 128), -- 달빛, the house's name: the moon in its own empty sky over the north peak's
	-- shoulder, in sight of the deck, a pale gold disk
	Halo = 0.55, -- the moon's halo ring: this share of the moon's gold over the paper, by day
	-- over Paper with Moon, at night over the drifting paper with MoonNight
	Seal = rgb(165, 75, 60), -- 낙관, the red seal: aged cinnabar, a dull brick red (R4)
	Pavilion = rgb(149, 103, 72), -- 자석, umber (R4): the pavilion's posts, the one warm touch in the foreground
	-- at night (the user: "more white/bluish ... a digital art installation"): the paper glows as a backlit panel, a
	-- cool white a touch bluer than Kit.Display.Led, drifting slightly with the sky clock; the ink reads as shadow over
	-- it. Each key's brightest channel stays at or under 255 / NightGain, so NightGain never clips the tint
	Dusk = rgb(188, 196, 204), -- the panel after dusk: cool white with the blue hour's tint
	Deep = rgb(180, 192, 204), -- deep night: the bluest white
	Predawn = rgb(192, 194, 204), -- before sunrise: a near-neutral white, a touch of lavender
	MoonNight = rgb(255, 250, 232), -- the moon at night: a white with the faintest warmth, the brightest tile at every
	-- drift key after NightGain
	SealNight = rgb(216, 60, 44), -- the seal at night: a warm emissive red, like a small lantern (R4)
	-- the tiles
	Seam = 0.09, -- the panel seams: the current paper darkened by this share, day and night, so the
	-- joints read faintly, close to the paper (the user), Kit.Detail.SEAM_W wide
	Panel = 10, -- studs: the seam grid (the lit-silk panels' thin seams); no tile crosses a
	-- seam; it divides the plate and both preview tile sizes, and puts a seam crossing
	-- on every column's centre
	Step = 0.12, -- the least luma ratio between neighbouring tones that still reads apart from the
	-- garden floor under bloom (R3, R4)
	-- the night glow on each client (SkyCeilingGlow, phase 5g)
	NightGain = 1.25, -- the night paper's brightness: each drift key times this, each channel clamped at
	-- 255 (the keys stay under it), so the glow brightens in the same cool white (the
	-- user: about 25 % brighter); the inks, the indigo, the halo and the seams follow the paper
	RampS = 120, -- seconds the ceiling takes to wake at dusk (from WakeAt) and to sleep at dawn: a
	-- couple of minutes, eased, never a cut
	Batch = 300, -- the most tiles recoloured in one frame: a role's sweep and the tiles streaming in
	-- wait their turn, so a frame never recolours the whole ceiling
	Recolour = 2, -- the least change on any channel (of 255) that recolours a role: the slow drift
	-- recolours a role only every few seconds
	RainDim = 0.35, -- night rain (RainLevel 1): the night colours and the spill this much dimmer
	RainSoft = 0.3, -- night rain: each night colour this share of the way to the paper, so the ink reads
	-- softer through the rain
	NightScale = 0.5, -- every night colour times this, the Neon emissive calibration (b2's Play run in
	-- TestPlace2): Neon at the full colour blows the ceiling out to white; at 0.35 it is
	-- too dim, at 0.7 too hot, and at 0.5 it reads as a luminous panel with clear
	-- strokes. The ink kept matte (NightNeon) takes it too
	MoonScale = 0.7, -- the moon's night colour times this instead, so the moon stays the brightest thing
	-- on the ceiling with a body under the bloom (at 0.8 the disc blooms flat white)
	HaloScale = 0.6, -- the halo's night colour times this, between NightScale and MoonScale, so the ring
	-- glows as a band brighter than the paper and the disc stands out of it (the user:
	-- "slightly stronger halo"; at NightScale the ring sits at the paper's brightness)
	GardenDim = 0.8, -- the garden's own lights (GardenLights) at this share of their built Brightness
	-- while the ceiling is awake, ramping with it (the user: "dimmed a touch at night"
	-- so the ceiling leads, still bright enough to walk by)
}
-- The tiles' materials: by day every tile and seam is DayMaterial, an unlit ink painting in its day colours; at night
-- (SkyCeilingGlow) the roles in NightNeon glow in NightMaterial and the rest, the three darkest inks, stay
-- DayMaterial, near-black ink, for crisper contrast.
Kit.SkyArt.DayMaterial = Enum.Material.SmoothPlastic
Kit.SkyArt.NightMaterial = Enum.Material.Neon
Kit.SkyArt.NightNeon =
	{ "Paper", "Ink4", "Ink5", "Ink6", "Seam", "Indigo", "Halo", "Moon", "Seal", "Ochre", "Pavilion" }
-- The garden's own lights SkyCeilingGlow dims by GardenDim: the Sky Garden's light kinds in Kit.Atmosphere.DayNight
-- (its lanterns, step lights, bollards and uplights; DayNight switches them on and off, the glow only scales their
-- Brightness, so the two never write the same property).
Kit.SkyArt.GardenLights = { "GardenLantern", "GardenStep", "GardenBollard", "GardenUplight" }
for _, kind in Kit.SkyArt.GardenLights do
	assert(Kit.Atmosphere.DayNight.kinds[kind], "Kit.SkyArt.GardenLights: " .. kind .. " is not a DayNight kind")
end
-- The CollectionService tag on every tile and seam strip (the ceiling's build), so the client finds them as they stream.
Kit.SkyArt.Tag = "SkyCeiling"
-- What joins a list's entries (NightNeon, GardenLights) in its attribute on the model (the ceiling's build writes them,
-- SkyCeilingGlow splits them).
Kit.SkyArt.ListSeparator = ","
-- The glow's recolour queue module (studio/context/SkyCeilingQueue.luau), by name: the ceiling's build clones it into
-- the model, and SkyCeilingGlow finds it there.
Kit.SkyArt.QueueModule = "SkyCeilingQueue"
-- The hour the ceiling wakes (and its dawn mirror, when it sleeps): the Sky Garden's own lights' (DayNight), so the
-- painting glows with the garden's lanterns as the city lights come on.
Kit.SkyArt.WakeAt = Kit.Atmosphere.DayNight.kinds.GardenLantern
-- The tiles' thickness: thin plates flush under the soffit, their top face on the Deck slab's underside at
-- SkyGardenPlan.CEIL.
Kit.Detail.SKY_TILE_T = 0.1
-- The spill lights' carriers hang this share of Kit.Light.SkySpill's Range over the garden floor: a light's Range
-- stops at the engine's 60 studs, short of the soffit's height over the floor (SkyGardenPlan.CEIL - Z), so the hidden
-- carriers hang below the soffit, low enough that the floor, the deck and the guards lie well inside the Range.
Kit.Detail.SKY_SPILL_REACH = 0.75
-- The ceiling's soft colour spill (phase 5g; the user: "soft colour spill on the deck, pool and guards"): a few wide
-- spots straight down, dim, no shadows; the client tints each with the night paper and runs it at
-- Brightness times the wake (0 by day). Range: the engine's most.
Kit.Light.SkySpill =
	{ class = "SpotLight", Face = Enum.NormalId.Bottom, Brightness = 0.8, Range = 60, Angle = 120, Shadows = false }

-- Kit.CityScreen: the city screens on the skyline towers (the module KitCityScreen, run here).
local applyCityScreen = require(script.Parent.KitCityScreen)
applyCityScreen(Kit)

-- SeoulBuild.swap's mover (brief 47). overCap is how far past SeoulPlan's Root.chunk one write, and one stretch between
-- yields, may go: a container just over a chunk moves whole, because splitting it costs far more writes than the extra
-- parts cost. Gust's RoofSeat, 80 parts over Root.chunk, is the case it fits, with 20 parts of room so a small edit to
-- it doesn't split it again. Read only by the swap, never by a constructor.
Kit.SeoulSwap = {
	overCap = 100,
}

-- ======== brief 42: the Seoul 2100 towers (studio/context's Seoul constructors, Workspace.DalbitSeoul) ========
-- The towers' own finishes, outside the frozen Kit.Palette. TowerWhite lights the towers' megaframe edges and the
-- stadium rig's strips (its megacolumn corners and ring underside, s3's): a Neon cool white, brighter and bluer than
-- Kit.Palette.LedWhite, approved by the user in brief 42 answer 54; the tower lines are show fixtures, built steadily
-- lit and driven by the stadium's show (answer 63). LiftDoor names Kit.Finish's lift leaf
-- finish for the Seoul rows' "K:" finish keys. Each entry is shaped as a Kit.Palette swatch ({ material, colour }), so a
-- finish resolver applies it as any swatch.
-- The stadium floor's bands (brief 46 item 75, the user: "Brass, but not metal"): Palette Brass's colour, matte.
Kit.SeoulStadium = {
	Finish = {
		FloorBand = { M.SmoothPlastic, Kit.Palette.Brass[2] },
	},
}

-- Brief 64 item 19's lit rooms (Kit.SeoulTowers.Finish's TowerRoom entries, the study's litTexture tones): Neon, each
-- tone at TOWER_ROOM_VALUE of its channels, so a room reads as a lit interior behind the glass and never as a light
-- source, the house's low-value Neon as Kit.Palette.Glow holds it (Kit.SkyArt.NightScale's Play run: Neon at the full
-- colour blows out to white). The tones keep their relative brightness, so the study's dim rooms stay dim.
local TOWER_ROOM_VALUE = 0.5
local function towerRoom(r: number, g: number, b: number): Color3
	return rgb(math.round(r * TOWER_ROOM_VALUE), math.round(g * TOWER_ROOM_VALUE), math.round(b * TOWER_ROOM_VALUE))
end
-- Brief 64 item 19's ceiling painting (the TowerCeiling entries, the study's ceilingArt palette): Kit.SkyArt's colour
-- `over` laid over its Paper at `share`, each channel rounded to a whole step of Color3.fromRGB's 0 to 255 range (the
-- 255 below is that range, not a tunable) as the study's canvas fills it.
local function towerOver(over: Color3, share: number): Color3
	local paper = Kit.SkyArt.Paper
	return rgb(
		math.round((paper.R + (over.R - paper.R) * share) * 255),
		math.round((paper.G + (over.G - paper.G) * share) * 255),
		math.round((paper.B + (over.B - paper.B) * share) * 255)
	)
end

-- The context's own tower (Context.ownTower): MidSeed seeds the trees of JunctionMid, MOONLIGHT's old slot (brief 81),
-- apart from ContextPlan.OWN.seed (floor 181's), so the three junction storeys do not read as copies.
Kit.OwnTower = {
	MidSeed = 2,
}

Kit.SeoulTowers = {
	Finish = {
		TowerWhite = { M.Neon, rgb(236, 244, 255) },
		LiftDoor = Kit.Finish.LiftDoorDark, -- the tower lift lobbies' door leaves: Moonlight's own leaf finish, by name
		-- the brief 60 tower kit's finishes (studio/context/seoul_towerkit_values.py): the layered material palette in
		-- brief 60's "Future Korean first: pale stone, dark giwa eaves" values, built-in materials only
		TowerPlinth = { M.Marble, rgb(196, 190, 178), Reflectance = 0.05 }, -- the base and collar, 0 to 67: pale marble
		TowerStone = { M.Granite, rgb(214, 208, 196) }, -- the main piers: pale granite
		TowerFin = { M.Limestone, rgb(226, 220, 208) }, -- NEEDLE's fins, GUST's pilasters, SKY GATE's legs and lintel faces
		TowerBand = { M.Metal, rgb(46, 48, 54) }, -- the dark giwa layer: bands, eaves, roof stones and the crown tiers' roofs
		TowerBronze = { M.Metal, rgb(78, 56, 36) }, -- the brackets and the lattice frames: dark bronze
		-- brief 64 item 19: the study's glass, 01 171C23, at the house glass's transparency
		TowerGlass = { M.Glass, rgb(23, 28, 35), Transparency = Kit.Palette.Glass.Transparency },
		-- undersides, soffits and service faces only (brief 64 item 19: the study's soffit, ORIGINAL 86888A)
		TowerSoffit = { M.Concrete, rgb(134, 136, 138) },
		TowerJoint = { M.SmoothPlastic, rgb(150, 145, 135) }, -- the pier faces' recessed panel joints
		-- one accent metal per tower, on each eave's lifted lip, the seal's frame and the finial ring
		TowerAccentMetalGust = { M.Metal, rgb(150, 156, 164) }, -- titanium
		TowerAccentMetalNeedle = { M.Metal, rgb(156, 110, 62) }, -- aged bronze (brief 64 item 19: 01 9C6E3E)
		TowerAccentMetalSkyGate = { M.Metal, rgb(176, 140, 72) }, -- brass
		TowerGlow = Kit.Palette.Glow, -- the hanji glow of the lit lattice screens (the user's swatch)
		TowerSeal = { M.Neon, rgb(201, 47, 35) }, -- the seals' red (brief 64 item 19: the study's seal, 01 C92F23)
		-- the seal's white strokes (brief 64 item 19: the study's white, ORIGINAL FFF4E0)
		TowerSealStroke = { M.Neon, rgb(255, 244, 224) },
		TowerAccent = { M.Neon, rgb(80, 230, 255) }, -- the cold cyan show line on eaves and chamfers (the user's swatch)
		-- brief 64 item 19 (palette 01, Moonlit Seoul; docs/detail-notes/64/rust-facades.md section 12): the Rust
		-- towers' entries, each named for the study's material key with its 01 colour, or its ORIGINAL colour where 01
		-- names none; the Roblox material is the builder's (the study fixes none)
		TowerConcrete = { M.Concrete, rgb(166, 169, 170) }, -- brief 64 item 19: stone, 01 A6A9AA
		-- brief 66 answer 21.29: the hall's columns, board-formed as megaColumn's, their bands alternately light and dark
		TowerBoardConcreteLight = { Kit.Palette.Concrete[1], Kit.tone(Kit.Palette.Concrete[2], Kit.Detail.TONE) },
		TowerBoardConcreteDark = { Kit.Palette.Concrete[1], Kit.tone(Kit.Palette.Concrete[2], -Kit.Detail.TONE) },
		TowerOak = { M.Wood, rgb(150, 104, 58) }, -- brief 64 item 19: oak, 01 96683A
		TowerSteel = { M.Metal, rgb(52, 58, 65) }, -- brief 64 item 19: bronze and dark, 01 steel 343A41
		TowerGiwa = { M.Slate, rgb(41, 47, 54) }, -- brief 64 item 19: giwa, 01 292F36
		TowerLine = { M.Neon, rgb(242, 248, 255) }, -- brief 64 item 19: line, 01 F2F8FF
		TowerHanji = { M.Neon, rgb(234, 187, 134) }, -- brief 64 item 19: hanji, 01 F3C28B as drawn (EABB86)
		TowerWarm = { M.Neon, rgb(243, 194, 139) }, -- brief 64 item 19: warm (GUST's junction storey), 01 F3C28B
		TowerRail = { M.Metal, rgb(180, 190, 198) }, -- brief 64 item 19: rail, ORIGINAL B4BEC6
		TowerPave = { M.Pavement, rgb(178, 174, 163) }, -- brief 64 item 19: pave, ORIGINAL B2AEA3
		TowerLeaf = { M.LeafyGrass, rgb(74, 115, 64) }, -- brief 64 item 19: green, ORIGINAL 4A7340
		TowerLawn = { M.Grass, rgb(82, 112, 62) }, -- brief 64 item 19: lawn, ORIGINAL 52703E
		TowerPine = { M.LeafyGrass, rgb(46, 81, 54) }, -- brief 64 item 19: pine, ORIGINAL 2E5136
		TowerMaple = { M.LeafyGrass, rgb(162, 60, 40) }, -- brief 64 item 19: maple, ORIGINAL A23C28
		TowerBamboo = { M.LeafyGrass, rgb(125, 160, 78) }, -- brief 64 item 19: bamboo, ORIGINAL 7DA04E
		TowerAzalea = { M.LeafyGrass, rgb(192, 102, 138) }, -- brief 64 item 19: azalea, ORIGINAL C0668A
		TowerTrunk = { M.Wood, rgb(74, 58, 44) }, -- brief 64 item 19: trunk, ORIGINAL 4A3A2C
		TowerRock = { M.Rock, rgb(123, 125, 126) }, -- brief 64 item 19: rock, ORIGINAL 7B7D7E
		-- brief 64 item 19: water, ORIGINAL 223E42, opaque, roughness 0.05 and metalness 0.7. Reflectance stands for
		-- both: the surface is smooth, but Roblox's reflection is untinted and takes its share of the face from the
		-- sky, while the study's metal reflection is tinted by the dark base; at this share the pool reads
		-- mirror-still and the teal stays its colour
		TowerWater = { M.Glass, rgb(34, 62, 66), Reflectance = 0.3 },
		-- brief 64 item 19: bglass, ORIGINAL A9C4CC at the study's 0.32 opacity
		TowerGuardGlass = { M.Glass, rgb(169, 196, 204), Transparency = 0.68 },
		-- brief 66 answer 20: GUST's junction glazing, b7's candidate B (docs/detail-notes/66/facade-detail.md
		-- section 10): the guard glass's colour, clearer, in SmoothPlastic, since Roblox draws no transparent part
		-- behind Glass (the move plan's F8)
		TowerClearGlass = { M.SmoothPlastic, rgb(169, 196, 204), Transparency = 0.85, Reflectance = 0.1 },
		TowerCanopy = { M.Fabric, rgb(230, 218, 192) }, -- brief 64 item 19: canopy, ORIGINAL E6DAC0
		-- brief 64 item 19: the lit rooms, litTexture's tones as drawn in the study's order, each once, at the low
		-- value towerRoom gives them (above)
		TowerRoom1 = { M.Neon, towerRoom(255, 194, 122) }, -- brief 64 item 19: room tone FFC27A
		TowerRoom2 = { M.Neon, towerRoom(255, 212, 156) }, -- brief 64 item 19: room tone FFD49C
		TowerRoom3 = { M.Neon, towerRoom(240, 168, 94) }, -- brief 64 item 19: room tone F0A85E
		TowerRoom4 = { M.Neon, towerRoom(154, 110, 64) }, -- brief 64 item 19: room tone 9A6E40
		TowerRoom5 = { M.Neon, towerRoom(230, 200, 160) }, -- brief 64 item 19: room tone E6C8A0
		TowerRoom6 = { M.Neon, towerRoom(255, 200, 132) }, -- brief 64 item 19: room tone FFC884
		TowerRoom7 = { M.Neon, towerRoom(255, 220, 174) }, -- brief 64 item 19: room tone FFDCAE
		TowerRoom8 = { M.Neon, towerRoom(242, 178, 106) }, -- brief 64 item 19: room tone F2B26A
		TowerRoom9 = { M.Neon, towerRoom(207, 214, 226) }, -- brief 64 item 19: room tone CFD6E2
		TowerRoom10 = { M.Neon, towerRoom(255, 217, 168) }, -- brief 64 item 19: room tone FFD9A8
		TowerRoom11 = { M.Neon, towerRoom(255, 240, 216) }, -- brief 64 item 19: room tone FFF0D8
		TowerRoom12 = { M.Neon, towerRoom(138, 116, 88) }, -- brief 64 item 19: room tone 8A7458
		TowerRoom13 = { M.Neon, towerRoom(226, 232, 242) }, -- brief 64 item 19: room tone E2E8F2
		-- brief 64 item 19: the ceiling painting's 13 colours (the study's ceilingArt palette, a to m), Kit.SkyArt's
		-- roles as the Sky Garden's ceiling paints them: Paper, the six inks palest first (Ink6 to Ink1), Indigo,
		-- Ochre, Moon, Halo, Seal and Pavilion. Each holds its day swatch only (Kit.SkyArt.DayMaterial); the
		-- painting's night values are Kit.SkyArt's (NightMaterial, NightNeon, NightScale)
		TowerCeiling1 = { Kit.SkyArt.DayMaterial, Kit.SkyArt.Paper }, -- brief 64 item 19: ceiling a, Paper
		TowerCeiling2 = { Kit.SkyArt.DayMaterial, towerOver(Kit.SkyArt.K, Kit.SkyArt.Ink6) }, -- brief 64 item 19: b
		TowerCeiling3 = { Kit.SkyArt.DayMaterial, towerOver(Kit.SkyArt.K, Kit.SkyArt.Ink5) }, -- brief 64 item 19: c
		TowerCeiling4 = { Kit.SkyArt.DayMaterial, towerOver(Kit.SkyArt.K, Kit.SkyArt.Ink4) }, -- brief 64 item 19: d
		TowerCeiling5 = { Kit.SkyArt.DayMaterial, towerOver(Kit.SkyArt.K, Kit.SkyArt.Ink3) }, -- brief 64 item 19: e
		TowerCeiling6 = { Kit.SkyArt.DayMaterial, towerOver(Kit.SkyArt.K, Kit.SkyArt.Ink2) }, -- brief 64 item 19: f
		TowerCeiling7 = { Kit.SkyArt.DayMaterial, towerOver(Kit.SkyArt.K, Kit.SkyArt.Ink1) }, -- brief 64 item 19: g
		TowerCeiling8 = { Kit.SkyArt.DayMaterial, Kit.SkyArt.Indigo }, -- brief 64 item 19: ceiling h, Indigo
		TowerCeiling9 = { Kit.SkyArt.DayMaterial, Kit.SkyArt.Ochre }, -- brief 64 item 19: ceiling i, Ochre
		TowerCeiling10 = { Kit.SkyArt.DayMaterial, Kit.SkyArt.Moon }, -- brief 64 item 19: ceiling j, Moon
		TowerCeiling11 = { Kit.SkyArt.DayMaterial, towerOver(Kit.SkyArt.Moon, Kit.SkyArt.Halo) }, -- brief 64 item 19: k
		TowerCeiling12 = { Kit.SkyArt.DayMaterial, Kit.SkyArt.Seal }, -- brief 64 item 19: ceiling l, Seal
		TowerCeiling13 = { Kit.SkyArt.DayMaterial, Kit.SkyArt.Pavilion }, -- brief 64 item 19: ceiling m, Pavilion
		-- brief 64 item 19: the ceiling painting's seam overlay strips (rust-facades.md section 6 item 9), black at
		-- Kit.SkyArt.Seam's opacity, so a seam darkens the colour under it by Seam as the Sky Garden's seams darken
		-- the paper (mixed toward black). The black stays a literal: it is the darkening's target, not a
		-- tunable colour, and Kit names no pure black
		TowerCeilingSeam = { Kit.SkyArt.DayMaterial, rgb(0, 0, 0), Transparency = 1 - Kit.SkyArt.Seam },
	},
	-- the glazing (brief 66 answer 21.15): the finishes the sky mask's wet glass takes as glass whatever their
	-- Material, as it takes Material Glass, by their names in Finish (glazingFinishes reads them)
	Glazing = { "TowerClearGlass", "TowerGuardGlass" },
}

-- Kit.SeoulTowers.Glazing's finishes as the sky mask's walk matches a part on: each its Material, Color and
-- Transparency (0 when the finish names none, as Kit.finish applies it). Raises on a name Finish doesn't hold
function Kit.SeoulTowers.glazingFinishes(): { { material: Enum.Material, color: Color3, transparency: number } }
	local out = {}
	for _, name in Kit.SeoulTowers.Glazing do
		local f = Kit.SeoulTowers.Finish[name]
		assert(f ~= nil, `Kit.SeoulTowers.Glazing: no finish {name} in Kit.SeoulTowers.Finish`)
		table.insert(out, { material = f[1], color = f[2], transparency = f.Transparency or 0 })
	end
	return out
end

-- Brief 60's shared tower kit (studio/context/seoul_towerkit_*.py; docs/detail-notes/60-towers/kit.md): its sizes in
-- plan studs (counts and shares as noted), flat but for the per-tower CREST_SEAM switches, the sizes read by the
-- generators through seoul_stadium_checks.kit_number or the kit crate. No Luau constructor reads this table. Each
-- piece's owner appends to its own block.
Kit.SeoulTowerKit = {
	-- form and rhythm
	GLASS_SET = 8, -- brief 60 item 11: the glass this far behind the pier face
	PIER_SLOTS = 2, -- brief 60 item 11 (a count): a pier is this many slots wide
	SLOT_W = 14, -- kit.md (b2's proposal, the density question): a slot's width
	-- band and eave
	BAND_H = 30, -- the accepted massing (docs/ops/massing.md): the band's height
	BAND_PROUD = 7, -- the accepted massing: the band's face this far proud of the stone
	BAND_LIFT = 25, -- the accepted massing (K): a band corner lifts this much
	BAND_LIFT_RUN = 120, -- the accepted massing (K): over this run before the corner
	BAND_TIP = 15, -- kit.md: the band's extra projection at a corner's vertex
	EAVE_SEGS = 5, -- kit.md (a count): straight segments per side of a corner
	EDGE_BRONZE_H = 2, -- kit.md: the bronze edge on the lifted top, its height
	EDGE_BRONZE_D = 1, -- kit.md: the bronze edge's depth
	BAND_LINE_H = 1, -- b2 (the user's palette answers): the band's recessed brass line, its height
	BAND_LINE_SET = 0.5, -- b2: the brass line's recess depth into the band face
	-- cap
	CAP_T = 4, -- b2 (proposed): a cap stone's thickness where a block steps in or an opening shows its underside
	-- bracket
	BRACKET_TIERS = 3, -- kit.md (a count): stepped arms per bracket set
	BRACKET_STEP = 2, -- each arm reaches this much further than the one below; (TIERS - 1) * STEP + the plate stays under BAND_PROUD
	BRACKET_TIER_H = 6, -- kit.md: each arm's height
	-- slot and lattice
	LATTICE_CELL = 12, -- kit.md (b2's proposal, the density question): the pattern's repeat
	SCREEN_SET = 3, -- kit.md (the director's call): the screen this far behind the glass
	FRAME_W = 1.5, -- kit.md: the screen's bronze frame width
	NIGHT_PANEL_H = 40, -- kit.md: a glow panel's height, three 4 m storeys, so screens light by the city's floor lines
	NIGHT_DARK_SHARE = 0.15, -- kit.md (a share of slots): brief 60 item 11's "a few dark"
	-- seal
	SEAL_SIZE = 80, -- brief 60 item 10: the seal block's side
	SEAL_DEPTH = 4, -- kit.md: the seal block proud of the stone
	SEAL_RELIEF = 0.5, -- the seal's strokes and frame this far proud of its red face: a clear step, not an inlay
	SEAL_FRAME_W = 2, -- the seal's bronze frame round the block's edge, its width in the face's plane
	-- fin and pilaster (PILASTER_COVER is at least Kit.Detail.COPLANAR_SET, so the housed rig check passes)
	PILASTER_COVER = 2, -- b2: a stone pilaster's cover round the rig column it houses
	-- roof stone and crown
	ROOF_STONE_T = 30, -- brief 60 item 7: the pagoda roof stone's thickness
	ROOF_STONE_PROJ = 60, -- brief 60 item 7: its projection past the shaft
	ROOF_WRAP_PROJ = 20, -- the massing (Massing59_K x10): a wrap's reach past a fin's line at the stone's underside, and beside it
	ROOF_LIFT = 40, -- brief 60 item 7: its corners' lift
	ROOF_LIFT_RUN = 150, -- brief 60 item 7: the run over which a corner lifts
	ROOF_TIP = 25, -- brief 60 item 7: the further projection at the vertex
	CROWN_ROOF_PROJ = 40, -- brief 60 item 7: a crown tier's roof stone projection
	FINIAL_RING_H = 10, -- b3: the bronze finial's ring height
	-- collar
	COLLAR_PROUD = 25, -- brief 60 item 13: the collar this far proud of the shaft
	-- planter
	SHRUBS = 3, -- brief 42 answer 71's planted ledge (a count): shrubs in each row, evenly along it
	SHRUB_W = 2, -- brief 42 answer 71's planted ledge: a shrub's side
	SHRUB_H = 3, -- brief 42 answer 71's planted ledge: a shrub's height, low against the guard-tall planter
	-- show lines (brief 60 item 14): where the cool line runs, one switch per placement, so a later restyle is a value
	SHOW_EAVE_ON = 1, -- 1: a line along every band's and roof stone's lifted top edge; 0: none
	SHOW_CHAMFER_ON = 1, -- 1: a line up every chamfer face; 0: none
	-- the layered palette's tunables (brief 60, "The layered material palette")
	JOINT_PITCH = 40, -- a recessed panel joint across each pier face this often
	JOINT_PITCH_WIDE = 80, -- the pitch when JOINT_PITCH would pass JOINT_CAP joints on a tower
	JOINT_CAP = 3000, -- (a count) about the most joint parts a tower carries
	JOINT_H = 0.4, -- a panel joint's height
	JOINT_D = 0.3, -- a panel joint's depth into the pier face
	GRADE_Z_GUST = 1988, -- height grading: GUST's top segment (block 4, flush from MOONLIGHT's storey up) from here
	GRADE_Z_NEEDLE = 2250, -- NEEDLE's top segment (above its 2,250 roof stone, the crown tiers)
	GRADE_Z_SKYGATE = 1700, -- SKY GATE's top segment (its legs and lintel)
	-- crest seams (brief 62 Q13 B): per tower, whether a joint strip in its TowerAccentMetal covers each crest seam of
	-- the stadium roof's skin (read by the Rust Roof through the kit crate)
	CREST_SEAM = { Needle = true, Gust = true, SkyGate = true },
}

-- J's interior hall and park (brief 66 answer 21.29; gust-hall's design, tools/rs/seoul-facades/data/hall_pieces.json):
-- the hall's values that its design table does not draw, the fine detail its build adds among them. The Rust
-- seoul-facades hall package reads them through the kit crate; gust-room's walls read PaveT. House-wide detail sizes
-- the hall reuses stay in Kit.Detail (JOINT for a paving joint's width, SHOE_H for a glass guard's shoe).
do
	local paveT = 0.1 -- the hall paving's thickness over block 2's slab top: the design table's K.FLOOR_T
	Kit.Hall = table.freeze({
		PaveT = paveT,
		JointSink = paveT / 2, -- how far a joint reaches into the paving, a course or the kerb border under it
		PaveFlags = 4, -- (a count) paving flags a lattice bay takes each way: the facade's four panes a bay
		RodPlate = 1.2, -- a hanger rod's foot and head plate: its side, three rods across, under a rafter's width
		RodPlateT = Kit.Detail.RING_H, -- its thickness: a stair rod's end under its landing ends flush with it
		-- the ring of Kit.Light.GardenPond lights over the pond (brief 79 item 15): Count lights, Radius from the water
		-- piece's centre (between the island and the rim), Lift over the water's top
		Pond = { Count = 12, Radius = 20, Lift = 0.4 },
	})
end

-- Kit.Grills: the food loop's grill names (the module KitGrills).
local makeGrills = require(script.Parent.KitGrills)
Kit.Grills = makeGrills()

-- Sit on any seat (phase 5q, b4's; ServerScriptService.DalbitNpcs.SeatPrompts): a ProximityPrompt on every Seat in
-- the roots below, shown while the seat is free (no Occupant, not Disabled, not reserved in Claims). The prompt keeps
-- the default ProximityPrompt look and its default Exclusivity (one prompt per key at a time, the nearest), so a table
-- of six shows one "Sit", on the seat the player is nearest.
Kit.Seats = {
	-- the Workspace paths whose Seats get a prompt: the Building and the ground district (the paths the lift floors'
	-- lobbies resolve under, Kit.Lifts.Floors), and the Seoul development (brief 42: its sky bars' stools and lounge
	-- seats), which only some places build: SeatPrompts looks each root up every Tick, so a root a place lacks gets
	-- prompts once it appears; DalbitContext (the towers, the air taxis, whose "Seat" parts are plain Parts) has no Seat
	Roots = { Kit.WorldRoots.Dalbit .. ".Building", Kit.WorldRoots.District, "DalbitSeoul" },
	Name = "SitPrompt", -- the prompt's name in its seat, and its CollectionService tag (the clients find the
	-- prompts by it: SeatClient)
	-- unread: SeatPrompts and SeatClient take this attribute's name from NpcNames.Attr.SitPromptName
	ClientAttribute = "SitPromptName",
	ActionText = "SIT",
	HoldDuration = 0, -- seconds: a press, as the doors' and the lift call's prompts
	-- studs from the player to a seat's prompt: across a table (its depth) and half a seat on, so a booth's far seats
	-- are reached from the aisle, while the next table's stay out of reach
	Distance = Plan.TABLE_DEPTH + Plan.SEAT_PITCH / 2,
	-- the prompt needs a clear line from the camera to it, so one through a wall (the next room's seat, a few studs
	-- off) is not shown. It sits on an Attachment in the seat (PointName) PromptHeight above the seat's top, so the
	-- seat's own chair back, table top or booth arm does not block the line; the server checks the line again on a
	-- press (SeatPrompt.ignore: the bodies and the seat's own furniture are left out)
	LineOfSight = true,
	PointName = "SitPromptPoint", -- the Attachment's name in its seat
	PromptHeight = Plan.AVATAR_H / 4, -- studs above the seat's top: about a seated chest
	-- studs the server allows past Distance when a prompt is triggered: the client checks Distance against where it
	-- sees its character, which the server sees a moment late, about a running stride
	Reach = 4,
	-- seconds between SeatPrompts' looks at the roots for a swap, and the least between one player's presses (a press
	-- sooner is ignored)
	Tick = 0.5,
	-- the Workspace folders of every NPC body: SeatPrompts' BODY_FOLDERS mirrors it (the house's from
	-- NpcNames.Inst.DalbitHouse); the walkers' casts read it as Kit.Npc.BodyFolders and Kit.ClubLife.BodyFolders
	BodyFolders = { "DalbitHouse", Kit.ClubLife.CrowdFolder, Kit.Streets.Folder },
}
-- every NPC body's folder, which the walkers' raycasts see past up front (NpcCast.castFixed, CastFilter)
Kit.Npc.BodyFolders = Kit.Seats.BodyFolders
Kit.ClubLife.BodyFolders = Kit.Seats.BodyFolders
-- studs from a lift call panel's prompt (the panels tagged Kit.Lifts.CallTag) within which a seat's prompt point gets no
-- sit prompt (SeatPrompt.nearCall): the call prompt's own reach, so a seat a player can stand at while in reach of the
-- call is never offered and the lift call wins its key (E); a seat further off keeps its prompt, the nearer prompt
-- taking E where the two reaches overlap
Kit.Seats.CallClear = Kit.Lifts.CallDistance

-- Kit.VipBooths: the ECLIPSE VIP booths' hold (the module KitVipBooths).
local makeVipBooths = require(script.Parent.KitVipBooths)
Kit.VipBooths = makeVipBooths()
-- Kit.SwingDoors: the swing doors' prompt (the module KitSwingDoors).
local makeSwingDoors = require(script.Parent.KitSwingDoors)
Kit.SwingDoors = makeSwingDoors()
-- Kit.StadiumDoors: the stadium's dark-glass sliding doors (the module KitStadiumDoors).
local makeStadiumDoors = require(script.Parent.KitStadiumDoors)
Kit.StadiumDoors = makeStadiumDoors()

-- The show venues' crowd levels (brief 42 answers 34, 36, 37, 49 and 50): each venue's staff setting and the level it
-- resolves to, on one Configuration, ReplicatedStorage.<folder>.<name>, written only by the sky server
-- (ServerScriptService.DalbitSky.Sky through SkyVenueCrowd); the show system's crowds read it. Per venue (`id`) three
-- attributes: settingPrefix .. id, the staff's choice (one of Setting, `default` until set); levelPrefix .. id, the
-- level in force (one of Level); and, for a venue with its own event (ownEvent), eventPrefix .. id, true while that
-- event is on. Auto follows the clock (Clock: the day's, the night's and the event's level; the stadium follows its
-- own event, ECLIPSE the house's); Off, Low, Night and Full hold their level (Holds) until set back to Auto
-- (ReplicatedStorage.DalbitSky.VenueCrowdRules). `order` is the STAFF panel's tabs; each venue's row stands after its
-- music zone's MUSIC section (`zone`, a Kit.Sound.Playlists key), headed CROWD and its `label`; `autoFormat` is Auto's
-- state with the level it resolves to, e.g. AUTO (NIGHT). A venue with its own event starts it with its party list
-- (Kit.Sound.Party[zone]) and ends it with the list it kept; the house's events and event nights leave its zone alone.
do
	local Setting = table.freeze({ Auto = "Auto", Off = "Off", Low = "Low", Night = "Night", Full = "Full" })
	local Level = table.freeze({ Off = "Off", Low = "Low", Night = "Night", Full = "Full" })
	Kit.ShowCrowd = {
		folder = "DalbitShow",
		name = "VenueCrowd",
		settingPrefix = "Setting_",
		levelPrefix = "Level_",
		eventPrefix = "Event_",
		Setting = Setting,
		Level = Level,
		default = Setting.Auto,
		order = table.freeze({ Setting.Auto, Setting.Off, Setting.Low, Setting.Night, Setting.Full }),
		Holds = table.freeze({
			[Setting.Off] = Level.Off,
			[Setting.Low] = Level.Low,
			[Setting.Night] = Level.Night,
			[Setting.Full] = Level.Full,
		}),
		Clock = table.freeze({ day = Level.Low, night = Level.Night, event = Level.Full }),
		Venues = table.freeze({
			table.freeze({ id = "eclipse", zone = "Eclipse", label = "ECLIPSE", ownEvent = false }),
			table.freeze({ id = "hanmadang", zone = "Hanmadang", label = "HANMADANG", ownEvent = true }),
		}),
		autoFormat = "%s (%s)",
	}
end

-- The STAFF panel's MUSIC, CROWD, EVENT and BANNER sections (phase 5q, brief 18 §1 item 3), published on SkySync's
-- Panel with the rest: the music zones in order with their labels and the verbs (Kit.Sound.Staff), each track's
-- short title for its pick chip (TrackTitles, by key, every track a staff zone may play), the crowd levels in order
-- with where the level is kept (Kit.Npc.Crowd), the event's values and the banner's limit
do
	local P, M = Kit.Atmosphere.Panel, Kit.Sound.Staff
	P.MusicZones = table.concat(M.zones, ",")
	local labels, titles = {}, {}
	for i, zone in M.zones do
		labels[i] = M.labels[zone]
		for _, list in { Kit.Sound.Playlists[zone], Kit.Sound.Party[zone] or {} } do
			for _, key in list do
				titles[key] = Kit.trackTitle(key)
			end
		end
	end
	P.MusicLabels = table.concat(labels, ",")
	P.TrackTitles = titles
	P.MusicSkip, P.MusicPause, P.MusicResume, P.MusicPick = M.verbs.skip, M.verbs.pause, M.verbs.resume, M.verbs.pick
	-- the crowd's levels, quietest first; every Kit.Npc.CrowdScale key, once
	local levels = { "Low", "Normal", "Busy" }
	local count = 0
	for level in Kit.Npc.CrowdScale do
		count += 1
		assert(
			table.find(levels, level),
			"Kit.Atmosphere.Panel: crowd level " .. level .. " is not in the panel's order"
		)
	end
	assert(count == #levels, "Kit.Atmosphere.Panel: a crowd level in the panel's order is not in Kit.Npc.CrowdScale")
	P.CrowdLevels = table.concat(levels, ",")
	P.CrowdFolder, P.CrowdName, P.CrowdAttribute = Kit.Npc.Crowd.folder, Kit.Npc.Crowd.name, Kit.Npc.Crowd.attribute
	local E = Kit.Atmosphere.Event
	assert(Kit.Npc.CrowdScale[E.crowd], "Kit.Atmosphere.Event.crowd: not a crowd level")
	assert(table.find(Kit.Atmosphere.Jumps, E.sky), "Kit.Atmosphere.Event.sky: not a jump")
	P.EventOn, P.EventOff = E.on, E.off
	P.BannerMax = Kit.Atmosphere.Banner.Max
	-- BANNER's SHOWING: a banner is up for Fade, Hold and Fade from its send
	P.BannerHold, P.BannerFade = Kit.Atmosphere.Banner.Hold, Kit.Atmosphere.Banner.Fade
	-- the banner's scale by the viewport's height and its text size: the spacing system's; its draw order the panel's
	Kit.displaySpacing(Kit.Atmosphere.Banner)
	Kit.Atmosphere.Banner.DisplayOrder = Kit.House.HudDisplayOrder
end
-- Kit.Loading: the loading screen (the module KitLoading).
local makeLoading = require(script.Parent.KitLoading)
Kit.Loading = makeLoading()
-- Above every house GUI: the HUDs (the dance HUD's and the lift HUD's DisplayOrder) and the teleport's fade sheet one
-- above them (SkyPanel), so nothing the house draws shows over the loading screen.
Kit.Loading.DisplayOrder = math.max(Kit.House.HudDisplayOrder, Kit.Lifts.Hud.DisplayOrder) + 2

-- Kit.Events: the MOON panel's EVENTS tab (the module KitEvents).
local makeEvents = require(script.Parent.KitEvents)
Kit.Events = makeEvents()
do
	local V, A, EN = Kit.Events, Kit.Atmosphere, Kit.Atmosphere.EventNights
	assert(
		V.PulseDepth > Kit.Display.RingLitTransparency and V.PulseDepth < Kit.Display.RingRestTransparency,
		"Kit.Events.PulseDepth: not between the Lit and Rest ring roles"
	)
	-- the event nights' cadence, and SkySync's night count as the server publishes it (Kit.Atmosphere.EventNights):
	-- the nights the count has entered and whether its place is dark
	V.Cadence = EN.Cadence
	V.CountAttribute, V.DarkAttribute = EN.CountAttribute, EN.DarkAttribute
	-- the event's state on SkySync (Kit.Atmosphere.Attributes): on, and locked (the event night's own)
	V.EventAttribute, V.LockAttribute = "Event", EN.LockAttribute
	for _, name in { V.EventAttribute, V.LockAttribute } do
		assert(A.Attributes[name], "Kit.Events: SkySync has no attribute " .. name)
	end
	-- the crowd level (Kit.Npc.Crowd): its Configuration and attribute, its levels, and what missing reads as
	local C = Kit.Npc.Crowd
	V.CrowdFolder, V.CrowdName, V.CrowdAttribute, V.CrowdDefault = C.folder, C.name, C.attribute, C.default
	V.CrowdLevels = A.Panel.CrowdLevels
end

-- Kit.MoonPanel: the MOON disc and panel (the module KitMoonPanel, run here).
local applyMoonPanel = require(script.Parent.KitMoonPanel)
applyMoonPanel(Kit)
-- the staff's banner hides while the MOON panel is open over the top of the screen (brief 61 item 135, Q12): the
-- Banner reads the LocalPlayer's open edge panel (EdgeSlot's attribute) against this disc's name
Kit.Atmosphere.Banner.CoverAttribute = Kit.Display.EdgeOpenAttribute
Kit.Atmosphere.Banner.CoveredBy = Kit.MoonPanel.EdgeSelf

-- Kit.Food: the food loop's values (the module KitFood, run here); the food functions and later Food lines below.
local applyFood = require(script.Parent.KitFood)
applyFood(Kit, Plan, { SkyCarBar = SKY_CAR_BAR })
-- One physical destination in a TABLE group. The device, when present, stands at foot in part space.
-- Seat-only anchors stand on the top itself. A seat without a top is a routing marker only.
export type TabletAnchor = {
	part: BasePart,
	place: string,
	key: string,
	name: string,
}
export type TabletSurface = TabletAnchor & {
	foot: CFrame?,
	class: string,
	surface: string,
}
-- Supported frame relative to the parent, and usable extent.
function Kit.tabletTop(part: BasePart, key: string): (CFrame, Vector3)
	local top, size = CFrame.new(0, part.Size.Y / 2, 0), Vector3.new(part.Size.X, 0, part.Size.Z)
	if part:IsA("Seat") then
		top, size = CFrame.new(), Vector3.zero
	elseif key == Kit.Cart.Key then
		-- Service.cartLayout keeps the urns, taps and broth on the staff half. Diners face east.
		top *= CFrame.new(-size.X / 4, 0, 0)
		size = Vector3.new(size.X / 2, 0, size.Z)
	elseif part:IsA("Part") and part.Shape == Enum.PartType.Cylinder then
		-- Kit.cylinder has local X up. Use the square inscribed in its top, so every corner is supported.
		top = CFrame.new(part.Size.X / 2, 0, 0) * CFrame.Angles(0, 0, -math.pi / 2)
		size = Vector3.new(part.Size.Y, 0, part.Size.Z) / math.sqrt(2)
	end
	return top, size
end

-- Stamp geometry without moving the device or changing seat references. Also used for a retained
-- tablet on the Sky Garden tea table in Edit, where only the anchor attributes change.
function Kit.tabletSurface(a: Attachment, part: BasePart, class: string, surface: string)
	local TP = Kit.Food.Table
	local key = a:GetAttribute(TP.TabletPlaceKeyAttribute)
	assert(type(key) == "string", "Kit.tabletSurface: missing group")
	local top, size = Kit.tabletTop(part, key)
	a:SetAttribute(TP.ClassAttribute, class)
	a:SetAttribute(TP.SurfaceAttribute, surface)
	a:SetAttribute(TP.SurfaceSizeAttribute, size)
	a:SetAttribute(TP.SurfaceFrameAttribute, a.CFrame:ToObjectSpace(top))
end

-- A seat-only service marker such as the sky car bay keeps its authored offset and has no
-- physical destination. Supplying a surface registers the geometry alongside the service group.
local function tabletAnchor(spec: TabletAnchor, at: CFrame, surface: TabletSurface?): (Attachment, Folder)
	local TP = Kit.Food.Table
	local part = spec.part
	local a = Instance.new("Attachment")
	a.Name = TP.TabletPlaceName
	a.CFrame = at
	a:SetAttribute(TP.TabletPlaceAttribute, spec.place)
	a:SetAttribute(TP.TabletPlaceKeyAttribute, spec.key)
	a:SetAttribute(TP.TabletPlaceTitleAttribute, spec.name)
	if surface ~= nil then
		Kit.tabletSurface(a, part, surface.class, surface.surface)
	end
	if surface == nil or surface.foot == nil then
		a:SetAttribute(TP.TabletPlaceTabletAttribute, false)
	end
	a:AddTag(TP.TabletPlaceTag)
	local list = Instance.new("Folder")
	list.Name = Kit.Grills.SeatList
	list.Parent = a
	local ref = Instance.new("ObjectValue")
	ref.Name = TP.TabletPlaceSeats
	ref.Value = list
	ref.Parent = a
	a.Parent = part
	return a, list
end

function Kit.tabletPlace(spec: TabletSurface): (Attachment, Folder)
	assert(spec.foot == nil or not spec.part:IsA("Seat"), "Kit.tabletPlace: a seat cannot hold a tablet")
	local at = if spec.foot ~= nil then spec.foot else Kit.tabletTop(spec.part, spec.key)
	return tabletAnchor(spec, at, spec)
end

function Kit.tabletMarker(spec: TabletAnchor, at: CFrame): (Attachment, Folder)
	return tabletAnchor(spec, at, nil)
end
-- Set-down anchors (Kit.Food.Table's SetDown names, docs/detail-notes/6b/interfaces.md C8) on `top`, the Part of a bare
-- ledge's or rail's top (a box whose Y is up: Kit.box, Kit.boxAt, a Kit.run member with a z0/z1 section): its longer
-- flat side cut into ceil(length / SetDownSpan) equal runs, one Attachment at each run's centre on the top face, with
-- the key SetDownKeyPrefix .. `name` (a run of a cut top, then `_` and its number) and Size (the run's length by the
-- top's width, in the Attachment's axes). Attachments are not parts. Returns them in order along the top.
function Kit.setDowns(top, name)
	local TP = Kit.Food.Table
	local size = top.Size
	local alongX = size.X >= size.Z
	local length, width = if alongX then size.X else size.Z, if alongX then size.Z else size.X
	local n = math.ceil(length / TP.SetDownSpan)
	local run = length / n
	local out = {}
	for i = 1, n do
		local along = -length / 2 + (i - 1 / 2) * run
		local a = Instance.new("Attachment")
		a.Name = TP.SetDownName
		a.CFrame = CFrame.new(if alongX then along else 0, size.Y / 2, if alongX then 0 else along)
		a:SetAttribute(TP.SetDownKeyAttribute, TP.SetDownKeyPrefix .. name .. (if n > 1 then "_" .. i else ""))
		a:SetAttribute(
			TP.SetDownSizeAttribute,
			if alongX then Vector3.new(run, 0, width) else Vector3.new(width, 0, run)
		)
		a:AddTag(TP.SetDownTag)
		a.Parent = top
		table.insert(out, a)
	end
	return out
end
-- the studs of a set-down anchor's run of top: the hand's reach, so a diner standing anywhere along the run is within
-- reach of its centre (HandStand.listed and HandServer's on-foot Place judge a spot by its Pivot)
Kit.Food.Table.SetDownSpan = Kit.Food.Eat.Reach
-- The hand (phase 6b3-A, brief 22 item 43's hand round; docs/detail-notes/6b/interfaces.md "6b3" C2): the client's IK
-- arm following the mouse over the table (ReplicatedStorage.DalbitFood.HandClient and its pure helpers HandAim,
-- HandTarget, HandGlow, HandInterp, HandTap, HandIntent), and the server's checks of its acts and aims. Distances in
-- studs, times in seconds. Gameplay values only.
Kit.Food.Hand = {
	-- replication (C2): the smoothed target goes out at most SendRate a second, only once it has moved MinMove; the
	-- server drops a target past ArmReach from the root (the whole table, as a pick reaches) and shows it to clients
	-- within ShowRadius, who play it Delay behind (set below: one and a half send periods) from a Buffer of samples
	SendRate = 10,
	MinMove = 0.05,
	ArmReach = Kit.Food.Eat.Reach,
	ShowRadius = 60,
	Buffer = 8,
	-- the reach (A1): the hand closes on the cursor in about EaseTime, EaseLeft of the gap left by then (a slight ease,
	-- frame-rate free)
	EaseTime = 0.1,
	EaseLeft = 0.05,
	-- the hover: HoverLift over whatever is under the hand (its top found by a probe from ProbeHeight over the table, at
	-- most MaxLift over the top: bowls and bottles, never a lamp), dipping DipDepth over DipTime to pick or place
	HoverLift = 0.25,
	MaxLift = 3,
	ProbeHeight = 4,
	DipDepth = 0.2,
	DipTime = 0.18,
	-- the table's area: the union of its spots, EdgeMargin wider; off it the hand waits at its edge
	EdgeMargin = 0.25,
	-- HandAim's lean share: none until the hand is LeanStart from the shoulder (flat), all of it at LeanFull (the seated
	-- arm's own lean is Seated.LeanMax's, as far as its reach needs)
	LeanStart = 2.5,
	LeanFull = 5,
	-- targeting (A2): the nearest pickable within SnapRadius of the hand, topmost first; a spot is under the hand within
	-- SpotRadius of its landing; the mouth within MouthRadius of your head, or within MouthBand of the near edge
	SnapRadius = 0.6,
	SpotRadius = 1,
	MouthRadius = 1.2,
	MouthBand = 0.5,
	-- what glows, and how: a thin outline (GlowLine thick) in the house brass, no fill, on a proxy GlowProxy thick for a
	-- spot; its opacity fades to GlowDim (every valid spot) or GlowBright (the pick target, the spot under the hand, the
	-- mouth) over GlowFade, then holds; the ghost of the held item at its landing, GhostTransparency see-through
	GlowColor = Kit.Palette.Brass[2],
	GlowLine = 0.03,
	GlowProxy = 0.05,
	GlowDim = 0.35,
	GlowBright = 1,
	GlowFade = 0.15,
	GhostTransparency = 0.7,
	-- the candidates (pickables, spots, the probe) are found again ScanRate a second, and on a click; the per-frame step
	-- only eases
	ScanRate = 15,
	-- a right click returns the held item: released within ReturnClickTime and ReturnClickMove px of its press (a right
	-- drag turns the camera)
	ReturnClickTime = 0.3,
	ReturnClickMove = 6,
	-- after a pause (Hand.ATTR.HandPause: ToastRaise or Swig keys the arm) the IK eases back in over PauseEase
	PauseEase = 0.2,
	-- on foot (HandStand): a click's reach goes out to what was clicked and back over StandReachTime; a held item rides
	-- at chest height, Carry studs from the upper torso's centre (Side to the hand's side, Up, Ahead of the chest)
	StandReachTime = 0.4,
	-- seconds the hand waits for your seat when HandKey names a table whose frame is the seat's before warning
	SeatWait = 2,
	Carry = { Side = 0.6, Up = 0.2, Ahead = 1.1 },
	-- the phone (A3): a tap within TapHead of your head or TapBody of your upper torso is a tap on yourself
	TapHead = 1,
	TapBody = 1.3,
	-- seconds between one diner's acts of a kind (Interact.limiter, server and client), by Hand.ACT
	Gaps = {
		Pick = 0.25,
		Place = 0.25,
		Return = 0.25,
		Eat = Kit.Food.Eat.Gaps.bite,
		Feed = Kit.Food.Eat.Gaps.bite,
		PourBegin = 0.5,
		-- PourEnd: one fill tick (Kit.Food.Pour.Tick), set below Kit.Food.Pour
		Cut = 0.3,
		Dip = 0.4,
		Swig = Kit.Food.Eat.Gaps.sip,
		Toast = Kit.Food.Eat.Gaps.toast,
		Wrap = 0.5,
		Tablet = 0.5, -- Remotes.Tablet's requests (C8)
	},
	-- the R15 parts (C2's keyed parts): the IK chain from the upper arm to the hand on each side, and the waist the lean
	-- turns
	Arm = {
		Right = { Upper = "RightUpperArm", Lower = "RightLowerArm", Hand = Kit.Food.Eat.GripPart },
		Left = { Upper = "LeftUpperArm", Lower = "LeftLowerArm", Hand = Kit.Food.Eat.GripPartLeft },
	},
	UpperTorso = "UpperTorso",
	Waist = "Waist",
	Head = "Head",
	Root = "HumanoidRootPart",
	-- the client's own instances: the IKControl and its target Attachment, and the folder of glow proxies and the ghost
	IkName = "HandIK",
	TargetName = "HandTarget",
	LocalFolder = "DalbitHand",
	-- the spot folder under Workspace.DalbitFood (C1: Spots/<key>/<spotId>)
	SpotsFolder = "Spots",
	-- the player attribute of the LEFT-HANDED setting (Kit.Settings)
	LeftHandedAttr = Kit.Settings.Client.Prefix .. "LeftHanded",
	-- the result sounds, Kit.Sound.Assets keys: Missed, the chopsticks snapping shut on air;
	-- Spot, the soft tick of a wrong spot
	Sounds = { Missed = "HandMissed", Spot = "HandTick" },
}
Kit.Food.Hand.Delay = 1.5 / Kit.Food.Hand.SendRate
-- The seated arm (brief 74 item 40; HandArmRules, HandSeatArm, HandRig). Studs, seconds, degrees. Runtime only: no Build
-- or context constructor reads it, so it merges with its scripts.
Kit.Food.Hand.Seated = {
	-- at rest (the cursor on nothing usable) the hand waits low over your plate: RestAhead ahead of the shoulder (flat),
	-- RestIn toward your middle, RestLift over the table top, so the elbow hangs low and in
	RestAhead = 1.2,
	RestIn = 0.4,
	RestLift = 0.6,
	-- the blend from rest to a usable target closes over ReachEase, back to rest over RestEase (a slower settle), each
	-- EaseLeft of the gap left by then, as the reach's own ease
	ReachEase = 0.25,
	RestEase = 0.4,
	EaseLeft = Kit.Food.Hand.EaseLeft,
	-- the shoulder's cone: ConeAngle degrees round the seat's forward dipped ConeDip down (the table lies below the
	-- shoulder), so the hand never reaches behind, above the head or across the back
	ConeAngle = 65,
	ConeDip = 35,
	-- the hand reaches ArmLength of the arm's own length (upper arm, lower arm, half the hand) from the shoulder, so the
	-- elbow never locks straight
	ArmLength = 0.95,
	-- the body leans forward at the waist up to LeanMax degrees, only as far as the arm needs: a natural lean at a
	-- table, never a bow (the director, brief 74 item 40); a target beyond what the arm reaches at this lean is out of
	-- reach, so the arm rests and the click still acts (the server judges reach)
	LeanMax = 20,
	-- the elbow's pole, an Attachment under the upper torso PoleOut to the arm's side and PoleDown below its centre: the
	-- elbow bends down and out
	PoleOut = 2,
	PoleDown = 1.5,
	PoleName = "HandPole",
	-- a phone has no hover: after a tap the arm holds its reach TapHold seconds (the dip and the act's answer), then rests
	TapHold = 0.8,
}
-- The order row over each ordering tablet (brief 71; ReplicatedStorage.DalbitFood.OrderRowRules and its server and client
-- users): a row of item icons, each in a progress ring, floating above the tablet. Studs, seconds, counts. Runtime
-- only: no Build or context constructor reads it, so it merges with its scripts.
Kit.Food.OrderRow = {
	MaxIcons = 6, -- brief 71 item 4: a longer row folds its rest into a +N chip
	ShowDistance = 24, -- brief 71 item 9: about two tables; also bounds how many 3D views are drawn
	TurnSeconds = 8, -- brief 71 item 10: one slow turn of an icon's model
	IconStuds = 1, -- brief 71 item 11: an icon's size in the world
	LandedFlash = 2, -- brief 71 item 8: how long a landed icon stays full and lit before it fades
	FadeSeconds = 0.5, -- the fade after the flash: long enough to read as leaving, short enough not to linger
	Hold = 0.95, -- a ring that outruns its estimate waits here, just short of full, until the real event
	Detour = 1.6, -- a walk's path over its straight line: a real carry's path runs about this much longer than the straight line, so the ring's estimate matches the walk
	CarryFallback = 10, -- seconds of carry when the tray's position is unknown (a warned fallback)
	Lift = 0.7, -- studs from the tablet model's top to the row's bottom: clear of the screen and the table's props
	RingFraction = 0.035, -- a ring's width as a share of the icon's side, so it scales with the world size
	ModelFill = 1.55, -- the card camera's Fill for an icon: the model takes about 70 to 75% of the ring's inner diameter
	BadgeFraction = 0.35, -- the count badge's and the +N chip's height as a share of the icon's side
	GapStuds = 0.15, -- studs between neighbouring icons
	IconChips = 4, -- an icon's design side, in Display.ChipHeight units: the badge and the +N chip read as small beside it
	CheckSeconds = 0.25, -- how often a client re-checks which tablets are near: a walk covers little in that time
	-- the menu item (MenuData key) that stands for each kitchen class on an NPC party's ticket, which carries only
	-- classes. Each is the item whose model best matches what that class lays (FoodRules.layPieces):
	ClassItem = {
		Drink = "Soju", -- the Drink lay's default is the soju bottle and shot glasses (Kit.Food.Table.DrinkLay)
		Banchan = "RefillBanchan", -- the only Banchan-class item: a table of banchan dishes
		Plate = "SteamedRice", -- the cube look of the plain Default plate an NPC's plate gets (Japchae is noodles)
		Stew = "KimchiJjigae", -- a stew pot
		MeatSet = "PorkSet", -- the MeatPlate recipe, as the lay; the lay picks Thin or Thick at random, a Set shows Thick
	},
	-- the ring and icon look, by reference to the house display values (brief 71 item 13)
	Look = {
		Track = Kit.Display.RuleTransparency, -- the ring's track, always drawn
		Rest = 0.3, -- the cooking pass: clearly present, not lit (a lower transparency than Display.RingTransparency)
		Lit = 0, -- the carry pass and the landed flash: full strength
		Cooking = 0.25, -- a cooking icon's model: a step under the landed flash's full strength
		WaitRing = 0.85, -- a waiting icon's ring: much dimmer than an active one
		WaitDim = 0.8, -- a waiting icon's model
		Backing = Kit.Display.PlateSolid, -- the dark disc behind each model: the house panel's colour
		BackingTransparency = Kit.Display.PlatePanelTransparency, -- and its usual transparency
		Colour = Kit.Display.Ring, -- the cooking pass and the track
		LitColour = Kit.Display.RingLit, -- the carry pass and the landed flash
	},
}
-- the tipsy tracker's drink source (C5): the BindableEvents Eat makes in ServerStorage.<Kit.Food.Eat.ServerFolder>.
-- Set into Kit.Food.Tipsy (b1's table, its rules and names) without replacing it, whichever is defined first
if Kit.Food.Tipsy == nil then
	Kit.Food.Tipsy = {}
end
Kit.Food.Tipsy.DrinkEvent = "Drink"
Kit.Food.Tipsy.ChaserEvent = "Chaser"
-- Pouring and spills, the swig and the steel water bottle (brief 22 item 43; ServerScriptService.DalbitFood.EatDrinks and
-- its pure rules PourRules). Times in seconds; a draw is in a bottle's own pours (a full bottle pours BottleShots of
-- them). Gameplay values only.
Kit.Food.Pour = {
	-- a held pour fills an empty glass in FillTime, by the glass's recipe: "a shot glass in about 1 s, a beer glass in
	-- about 2 s"; Default for any other glass
	FillTime = { SojuGlass = 1, BeerGlass = 2, Default = 1.5 },
	SpillAfter = 0.5, -- seconds of pouring past full that spill: "holding about 0.5 s past full spills"
	Tick = 0.1, -- seconds between the server's fill updates while a pour runs, so everyone sees the glass rise
	-- what a full glass draws from a bottle, in that bottle's pours, by the glass's recipe: a shot glass is one shot,
	-- a beer glass a long pour
	GlassShots = { SojuGlass = 1, BeerGlass = 5, Default = 1 },
	-- pours a full bottle gives, by its recipe: the soju bottle's shots, the steel bottle's cups
	BottleShots = { SojuBottle = Kit.Food.Eat.PourShots, WaterBottle = 8, Default = Kit.Food.Eat.PourShots },
	SwigShots = 1, -- a swig from the bottle uses one shot (item 43)
	-- the steel water bottle (its recipe) and what it pours (the item a glass of it holds; no menu item, never
	-- alcoholic); a splash on a flare-up or into the stew draws DouseShots and StewShots of its cups
	WaterBottle = "WaterBottle",
	WaterItem = "Water",
	DouseShots = 1,
	StewShots = 1,
	-- somaek: a pour from a bottle of one of SomaekFrom into a glass holding SomaekInto makes it SomaekItem (MenuData's
	-- item ids)
	SomaekFrom = { Soju = true },
	SomaekInto = "Beer",
	SomaekItem = "Somaek",
	-- a spill: a TableItems entry of SpillRecipe and FoodKind SpillKind laid where the glass stands (a carried glass's
	-- at its holder's feet, a dropped drink's where it lands), until the WipeSpill job's taker wipes it (one at no table
	-- clears after Kit.Food.Tools.DropSeconds)
	SpillRecipe = "Spill",
	SpillKind = "Spill",
	WarnGap = 30, -- seconds between repeats of one warning
}
-- the hand's PourEnd gap: one fill tick. Two real PourEnds have a release, a press (its PourBegin held PourBegin's gap
-- after the last) and a release between them, so only a pour held past PourBegin's gap less a tick, then a second
-- press and release inside one tick, meets it; a PourEnd refused there leaves that pour running to its own end
-- (PourRules.endsAt: full plus SpillAfter, or the bottle dry)
Kit.Food.Hand.Gaps.PourEnd = Kit.Food.Pour.Tick
-- the water bottle's splash acts (Douse on the grill, StewWater in the pot) are paced as a pour's start
Kit.Food.Hand.Gaps.Douse = Kit.Food.Hand.Gaps.PourBegin
Kit.Food.Hand.Gaps.StewWater = Kit.Food.Hand.Gaps.PourBegin
-- the drinks acts' rate gaps (Interact.limiter on Kit.Food.Eat.Gaps; EatDrinks' PourRules.ACT names): the hand's
Kit.Food.Eat.Gaps.pourBegin = Kit.Food.Hand.Gaps.PourBegin
Kit.Food.Eat.Gaps.pourEnd = Kit.Food.Hand.Gaps.PourEnd
Kit.Food.Eat.Gaps.swig = Kit.Food.Hand.Gaps.Swig
Kit.Food.Eat.Gaps.douse = Kit.Food.Hand.Gaps.Douse
Kit.Food.Eat.Gaps.stewWater = Kit.Food.Hand.Gaps.StewWater
-- soju by volume (brief 31 6b3-D, the user: "By volume"; PourRules.measure): a straight glass of one of ByVolume's
-- items (nothing else poured on top; PourRules.isStraight) counts toward Tipsy as its volume in shots, the glass's
-- GlassShots over the ShotGlass recipe's (both Kit.Food.Pour's), so a beer glass of straight soju is that many shots.
-- Every other drink, and a mixed glass, counts a full glass as one serving of its Kit.Food.Tipsy.Shots. Keys are
-- MenuData's item ids
Kit.Food.Pour.Volume = {
	ShotGlass = "SojuGlass", -- the glass recipe one shot fills
	ByVolume = { Soju = true, GrapefruitSoju = true, YujaSoju = true },
}
-- the chaser (C5): a water sip within ChaserWindow seconds of an alcoholic sip or swig ("within about 5 s of a soju
-- shot") plays the relief
Kit.Food.Eat.ChaserWindow = 5
-- 6b3's table sounds (brief 31 6b3-F; docs/detail-notes/6b/6b3-sounds.md): library picks, none uploaded, none
-- auditioned (the user's Play review is the audition). Beside the usual fields, `speed` is the player's PlaybackSpeed
-- and `window` the seconds played from the start (a long take cut short); a sound without them plays whole at speed 1
local S6 = Kit.Sound.Assets
S6.GrillPlace = {
	id = S6.Sizzle2.id,
	name = S6.Sizzle2.name,
	why = "a piece laid on the grill: a burst from the grill tables' second sizzle loop",
	volume = 0.5,
	window = 1.5,
}
S6.GlassDown = {
	id = 9114595903,
	name = "Glass Clinks 9 (PSE)",
	why = "a glass set down: a slide on wood",
	volume = 0.4,
}
S6.PlateDown = {
	id = 9117192213,
	name = "Pancake Plate 1 (PSE)",
	why = "a bowl or plate set down (the library's Pancake Plate 13 is the alternative)",
	volume = 0.4,
}
S6.UtensilRest = {
	id = 9116672113,
	name = "Metal Impact Dropping Clanky Piece 4 (PSE)",
	why = "a utensil laid on its rest (approximate)",
	volume = 0.3,
}
S6.ToastClink = {
	id = 9114619224,
	name = "Glass Tinks 5 (PSE)",
	why = "the toast's clink in the middle of the table; a long tail, so windowed",
	volume = 0.5,
	window = 1.2,
}
S6.PourLoop = {
	id = 9117864897,
	name = "Pour Liquid From Pitcher Pour Into Glass 2 (PSE)",
	why = "a held pour, looped while the glass fills (the loop seam is untested)",
	volume = 0.4,
}
S6.SpillSplash = {
	id = 9117944333,
	name = "Puddle Impact Small Footsteps 15 (PSE)",
	why = "a pour run past full spilling on the table (a weak pick)",
	volume = 0.4,
}
S6.WrapCrunch = { id = 9113734831, name = "Celery Breaks 2 (PSE)", why = "a bite of a lettuce wrap", volume = 0.4 }
S6.Sip = { id = 9114171855, name = "Drinking Cu Gulping 2 (PSE)", why = "a sip from a glass or a swig", volume = 0.4 }
S6.Bite = {
	id = 9113138415,
	name = "Apple Chew 2 (PSE)",
	why = "a bite of food; a long take, so windowed",
	volume = 0.35,
	window = 1,
}
S6.Hiccup = {
	id = 9114395811,
	name = "Female Hiccup Closed Open Mouth 1 (PSE)",
	why = "a tipsy diner's hiccup (the library has no male hiccup)",
	volume = 0.5,
}
S6.Exhale = {
	id = 9113586144,
	name = "Breath Exhale 17 (PSE)",
	why = "the chaser's relief after a water sip",
	volume = 0.4,
	speed = 0.9,
	window = 1.2,
}
S6.HandTick = {
	id = 9113885617,
	name = "Computer Track Ball 52 (PSE)",
	why = "the hand's soft tick on a click that is no valid spot",
	volume = 0.35,
	speed = 0.8,
}
S6.HandMissed = {
	id = 9114191773,
	name = "Drumsticks 1 (PSE)",
	why = "the hand's missed grab: the chopsticks snapping shut on air",
	volume = 0.5,
	speed = 1.7,
}
S6.ScissorsSnip = {
	id = 9118830451,
	name = "Scissors Various Cuts Squeaky Snips 12 (PSE)",
	why = "a strip cut on the grill",
	volume = 0.4,
}
S6.FlareWhoosh = {
	id = 9114447022,
	name = "Fire Whoosh 19 (PSE)",
	why = "a flare-up on the grill; a strong take, so played quiet",
	volume = 0.25,
}
S6.WaterHiss = {
	id = 9116495977,
	name = "Medium Pressure Air Release 4 (PSE)",
	why = "water put on a flare-up, over a quiet GrillPlace",
	volume = 0.4,
	speed = 1.3,
	window = 0.9,
}
S6.StewBubble = {
	id = 1075001850,
	name = "Boiling (a user upload in the library, not PSE)",
	why = "the stew pot bubbling, looped (quality unknown)",
	volume = 0.3,
}
-- the table sounds' Kit.Sound.Assets keys by use, for their players (the hand's own two are Kit.Food.Hand.Sounds)
Kit.Food.Sounds = {
	Place = "GrillPlace",
	GlassDown = "GlassDown",
	PlateDown = "PlateDown",
	UtensilRest = "UtensilRest",
	Toast = "ToastClink",
	Pour = "PourLoop",
	Spill = "SpillSplash",
	Wrap = "WrapCrunch",
	Sip = "Sip",
	Bite = "Bite",
	Hiccup = "Hiccup",
	Chaser = "Exhale",
	Cut = "ScissorsSnip",
	Flare = "FlareWhoosh",
	Douse = "WaterHiss",
	Stew = "StewBubble",
}
for use, key in Kit.Food.Sounds do
	assert(S6[key] ~= nil, "Kit.Food.Sounds." .. use .. ": no Kit.Sound.Assets." .. key)
end
for use, key in Kit.Food.Hand.Sounds do
	assert(S6[key] ~= nil, "Kit.Food.Hand.Sounds." .. use .. ": no Kit.Sound.Assets." .. key)
end
-- the hand's server side (6b3-B2): seconds between the server's passes over the players for HandOn (on foot: an item
-- they may pick within Kit.Food.Eat.Reach, or something held); the raw pieces on the meat platter one lifted strip
-- takes (a row of the stone plate); the Kit.Finish.Banchan index that is kimchi (a grill side, item 43)
Kit.Food.Hand.PresenceTick = 0.25
-- studs past Kit.Food.Eat.Reach an on-foot hand stays on once on (HandRules.standingReach): no flicker at the edge
Kit.Food.Hand.StandOffMargin = 1
Kit.Food.Hand.StripPieces = Kit.Food.Models.StonePlate.Cols
Kit.Food.Hand.KimchiBanchan = 1
-- the staff's steel TONGS work tool (DalbitWork.WorkGear, WorkGearPlan.steelTongs): a pair of sticks L long and W
-- thick, Gap apart (a diner's food rides the chopsticks alone, brief 74 item 35)
Kit.Food.Hand.Tools = {
	Tongs = { L = 1, W = 0.04, Gap = 0.08, Finish = Kit.Palette.Stainless },
}
-- the spots (C1; ReplicatedStorage.DalbitFood.Spots): how many held things each kind of spot takes (the grill's is its
-- record's slots, C4; Dip and Rest take none by placing). Item 43: a plate 6, a glass a spot, the scrap dish 12
Kit.Food.Spot = {
	Capacity = {
		Plate = 6,
		Drink = 1,
		Bowl = 1,
		Bottle = 3,
		Lettuce = 6,
		Scrap = 12,
		Stand = 8,
		Ledge = 4,
		Dip = 0,
		Rest = 0,
		Grill = 0,
	},
	-- studs along each of an Open surface's axes a seat's Stand spot reaches (SpotPlans.stand): as far as the diner's hand
	StandReach = Kit.Food.Eat.Reach,
}
-- the grill class a side lifted off its dish cooks as (Kit.Food.Grill.Classes; item 43's sides), by the dish's recipe
Kit.Food.Table.SideGrillClass = { GarlicDish = "Garlic", MushroomPlate = "Mushroom", Banchan = "Kimchi" }
-- a side on the grill (or lifted off it) wears the thin cut's slab and model until 6b3-F's side looks land
for _, cls in Kit.Food.Table.SideGrillClass do
	Kit.Food.Table.CutKind[cls] = Kit.Food.Table.CutKind.Thin
end
-- the cart's bartender covers the cart's bar lane (Kit.Food.Kitchen.Bar: Prefix .. the cart's menu place); the park's
-- tea attendant the jeongja's bar lane and the jeongja itself (its cushions are seats in no seat group, so their area
-- is their place: a CHECK and the tidying there)
for _, e in Kit.Npc.Staff do
	if e.post == "Cart" and e.role == Kit.Food.Kitchen.Bar.Role then
		e.zones = { Kit.Food.Kitchen.Bar.Prefix .. Kit.Cart.Place }
	elseif e.post == Kit.Npc.ParkSite and e.role == Kit.Food.Kitchen.Bar.Role then
		e.zones = { Kit.Food.Kitchen.Bar.Prefix .. Kit.SkyGarden.Place, Kit.SkyGarden.Place }
	elseif e.bay == SKY_CAR_BAR.Bay and e.role == Kit.Food.Kitchen.Bar.Role then
		-- the bay bar's bartender (brief 68 (b): a roster entry with bay = Kit.SkyCar.Bar.Bay): the stools are seats in no
		-- group, so their area is their place
		e.zones = { Kit.Food.Kitchen.Bar.Prefix .. SKY_CAR_BAR.Place, SKY_CAR_BAR.Place }
	end
end
assert(Kit.Lifts.Floors[Kit.Npc.ParkSite] == nil, "Kit.Npc.ParkSite: the park's site key is a Kit.Lifts floor's")
-- raw pieces on a delivered meat plate: two of the stone plate's rows
Kit.Food.Table.PlatePieces = 2 * Kit.Food.Models.StonePlate.Cols
-- The visible tray (brief 22 item 42; interfaces.md C6): a server carries a ticket's actual pieces on the walnut tray
-- (Kit.Food.Models.Tray, its board inside the border), on at most Trays boards, the pieces Gap studs apart (the stone
-- plate's own gap between pieces). Gameplay values only (FoodTray, TrayRules).
Kit.Food.Tray = {
	Trays = 2,
	Gap = Kit.Food.Models.StonePlate.Gap,
}
-- The table items' meshes at run time (brief 72; docs/detail-notes/72/runtime-switch.md section 1): the names
-- ReplicatedStorage.DalbitFood.FoodMeshModels writes on a dressed model and its mesh parts, and the pseudo-recipes the
-- generated FoodMeshes selects the grill slab's meat, the tray and the tablet by (no TableDetail recipe has them).
-- Gameplay values on the server and every client; no Build or context constructor reads them.
--   ItemAttribute    a dressed model's FoodMeshes item id (a parts model has none)
--   StageAttribute   that model's shown stage
--   StagesAttribute  a mesh part's stages, joined (FoodMeshRules.joinStages)
--   T0Attribute      a mesh part's own transparency, shown at its stages
--   TintAttribute    a tinted mesh part's last tint transparency (FoodMeshModels.paint), shown at its stages
--   RelCFAttribute   a liquid's or rider's RelCF at table scale, handed to RelCF while its stage shows
--   ParkedName       a liquid's name while its stage is hidden, so setFill finds only the shown stage's Liquid
--   VesselAttribute  true on a flair slot's vessel mesh (the plate or cup a worn flair replaces)
Kit.Food.Mesh = table.freeze({
	ItemAttribute = "MeshItem",
	StageAttribute = "MeshStage",
	StagesAttribute = "MeshStages",
	T0Attribute = "MeshT0",
	TintAttribute = "MeshTint",
	RelCFAttribute = "MeshRelCF",
	ParkedName = "ParkedLiquid",
	VesselAttribute = "MeshVessel",
	SlabRecipe = "Slab",
	TrayRecipe = "Tray",
	TabletRecipe = "Tablet",
})
-- The hall DJ panel's DECKS disc (ReplicatedStorage.DalbitPlayer.MixPanel) stands among the right-edge discs (EdgeSlot),
-- over PHOTO, present only while its LocalPlayer attribute EdgeDecksAttribute is true: the panel's client holds it true
-- while the player owns a hall deck and the panel's layout draws no DECKS disc of its own. While the panel shows, its
-- client publishes the panel's box under EdgeDecks (EdgeBox.name with EdgeBoxAttribute), and the tools' hotbar hides
-- while that box is there (ReplicatedStorage.DalbitFood.Hotbar)
Kit.Display.EdgeDecks = "Decks"
Kit.Display.EdgeDecksAttribute = "DecksShown"
Kit.Display.EdgeButtons = Kit.Display.EdgeButtons .. "," .. Kit.Display.EdgeDecks
Kit.Display.EdgePresence = Kit.Display.EdgePresence
	.. ","
	.. Kit.Display.EdgeDecks
	.. "="
	.. Kit.Display.EdgeDecksAttribute
-- the away timer's screen copy stands among the right-edge discs (EdgeSlot), the last one up the column, present only
-- while its LocalPlayer attribute is true (Kit.Food.Place.EdgeShownAttribute)
Kit.Display.EdgeButtons = Kit.Display.EdgeButtons .. "," .. Kit.Food.Place.EdgeName
Kit.Display.EdgePresence = Kit.Display.EdgePresence
	.. ","
	.. Kit.Food.Place.EdgeName
	.. "="
	.. Kit.Food.Place.EdgeShownAttribute
assert(
	Kit.Food.Place.AwayScreenSize <= Kit.Display.ButtonSize,
	"Kit.Food.Place.AwayScreenSize: wider than an edge disc"
)
-- the DJ LINE disc (brief 61 items 159 and 165.5, Kit.DjLine.EdgeName) stands among the right-edge discs (EdgeSlot) just
-- above the gear and STAFF, present only while Kit.DjLine.MusicAreaAttribute is true: in a music area with a DJ line and off
-- its decks
do
	local order = string.split(Kit.Display.EdgeButtons, ",")
	local staff = table.find(order, Kit.Atmosphere.Panel.EdgeName)
	assert(staff, "Kit.Display.EdgeButtons: no STAFF disc to stand the DJ LINE disc over")
	table.insert(order, staff + 1, Kit.DjLine.EdgeName)
	Kit.Display.EdgeButtons = table.concat(order, ",")
end
Kit.Display.EdgePresence = Kit.Display.EdgePresence
	.. ","
	.. Kit.DjLine.EdgeName
	.. "="
	.. Kit.DjLine.MusicAreaAttribute
-- Table detail near the player (brief 22 items 22 and 25; docs/detail-notes/6b/interfaces.md, "Item 22: TableDetail"):
-- the server keeps each table's setting and food as TableItems entries (Configurations, no parts) and one slab Part per
-- grill piece; each client builds an entry in full while its table (or, at a table judged per entry, the entry) is
-- near (same floor, within Radius) and simple otherwise (ReplicatedStorage.DalbitFood: TableItems, TableDetail,
-- FoodRecipes and the TableDetailClient script).
do
	local E, T, M, P = Kit.Food.Eat, Kit.Food.Table, Kit.Food.Models, Kit.Palette
	local D = {}
	D.Radius = 50 -- studs from the player to a table's centre (or a per-entry table's entry) within which it is built
	-- in full (the user's DetailRadius)
	D.Hysteresis = 10 -- a near table goes simple only past Radius + Hysteresis: a step or two back and forth at the edge
	-- swaps nothing
	D.ScanSeconds = T.Tick -- seconds between the client's near and far scans (not per frame): the runtime's own beat
	D.ClientFolder = "DalbitDetail" -- Workspace.<ClientFolder>: the models a client builds, its own, never replicated
	-- an entry's attributes (TableItems), the table folders' and the client models'. Level, Fill, FoodKind, FoodItem,
	-- MeatClass, Pieces, GiftFrom and GiftName are the runtime's names; Cut and Class are as Grill.ATTR names them (the
	-- pure Grill takes no Kit; tests/food.luau checks they agree)
	D.Attr = {
		Recipe = "Recipe", -- the TableDetail recipe that builds the entry
		Pivot = "Pivot", -- a CFrame: the piece's foot, turned as Kit.yaw turns a plan yaw
		Seed = "Seed", -- the random seed of its build, so every client builds the same piece
		Held = "Held", -- true while a server copy of it is in a diner's hand (the clients hide it)
		Food = "Food", -- a banchan's food: an index into Kit.Finish.Banchan
		FlairId = "FlairId", -- the flair the piece wears (TableDetail.flairFor)
		Cut = "Cut",
		Class = "Class",
		Level = E.LevelAttribute,
		Fill = E.FillAttribute,
		FoodKind = E.KindAttribute,
		FoodItem = E.ItemAttribute,
		MeatClass = E.MeatClassAttribute,
		Pieces = T.PiecesAttribute,
		DishLeft = E.Portions.LeftAttribute,
		GiftFrom = T.GiftFromAttribute,
		GiftName = T.GiftNameAttribute,
		Centre = "Centre", -- a table folder's centre (Vector3, world), its distance's point; a table whose folders
		-- carry none (a tablet place's) is judged per entry, each by its own Pivot and floor
		Floor = "Floor", -- a table folder's floor (a Kit.Lifts.Floors key)
		TableKey = "TableKey", -- on every model a client builds (and a held copy): its table's key
		ItemId = "ItemId", -- and its entry's name (a grill piece's slab name)
		Owner = "Owner", -- the UserId of the player whose order laid it (a player's tray's entries only)
	}
	D.SeatRef = "Seat" -- an entry's ObjectValue naming its diner's Seat
	-- the flair slots the food's recipes wear (6c's set keys, Setting.equip's): the place glass a Cup, the plate a Plate
	D.CupSlot, D.PlateSlot = "Cup", "Plate"
	-- a grill piece's slab (the server's one Part per piece, the far recipe): the cut's L by W by the cut's own
	-- thickness (its crusts and bands), so the near meat built on it fills it and its flip turns about the meat's middle
	D.SlabT = {}
	for name, cut in M.Cuts do
		local t = 2 * cut.SideT
		for _, band in cut.Bands do
			t += band[2]
		end
		D.SlabT[name] = t
	end
	-- the simple recipes far off: one plain part each, sized from the full model's values, in its main finish (a
	-- Kit.Food.Models finish: a Palette entry or a composition FoodModels resolves)
	D.Simple = {
		Plate = { R = M.Plate.R + M.Plate.BeadT, H = M.Plate.T, Finish = M.Finish.Ceramic },
		Banchan = { R = M.Banchan.R + M.Banchan.Lip.T - M.Banchan.WallT, H = M.Banchan.H, Finish = M.Finish.Ceramic },
		SojuGlass = { R = M.Shot.R, H = M.Shot.H, Finish = M.Finish.Glass },
		BeerGlass = { R = M.BeerGlass.R, H = M.BeerGlass.H, Finish = M.Finish.Glass },
		SojuBottle = { R = M.Soju.R, H = M.Soju.H, Finish = P.SojuGlass },
		StewPot = { R = M.Pot.R, H = M.Pot.H, Finish = M.Finish.Pot },
		-- the stone slab and its inset, one part; a slab per raw piece on it
		MeatPlate = { T = M.StonePlate.T + M.StonePlate.TopT, Finish = M.Finish.Stone },
	}
	Kit.Food.Detail = D
end
do
	-- the bars' lanes (Kit.Food.Kitchen.Bar): the menu's bar places as a set, and its bar classes as the kitchen's
	local Bar, V, T = Kit.Food.Kitchen.Bar, Kit.Food.Menu, Kit.Food.Table
	local places, barClasses = string.split(V.Places, ","), string.split(V.BarClasses, ",")
	Bar.Places, Bar.Classes = {}, {}
	for _, place in string.split(V.BarPlaces, ",") do
		assert(table.find(places, place), "Kit.Food.Menu: bar place " .. place .. " is not a place")
		Bar.Places[place] = true
	end
	-- the bar places that make every class on their menu (V.BarAllPlaces): a cooked class is made at the bar too, its
	-- make the class's cook and plate times (Kitchen.order)
	Bar.All = {}
	for _, place in string.split(V.BarAllPlaces, ",") do
		assert(Bar.Places[place], "Kit.Food.Menu: BarAllPlaces' " .. place .. " is not a bar place")
		Bar.All[place] = true
	end
	for _, place in places do
		local name = V.PlaceNames[place]
		assert(type(name) == "string", "Kit.Food.Menu.PlaceNames: no words for " .. place)
		assert(#name <= V.WhereNameMax, "Kit.Food.Menu.PlaceNames: " .. place .. "'s words pass WhereNameMax")
	end
	-- the jeongja tablet place's title is the Sky Garden's English name
	assert(#Kit.SkyGarden.Name.en <= V.WhereNameMax, "Kit.SkyGarden.Name: the jeongja's title passes WhereNameMax")
	for _, class in barClasses do
		local kitchen = T.KitchenClass[class]
		assert(kitchen, "Kit.Food.Menu: bar class " .. class .. " has no kitchen class")
		assert(not Kit.Food.Kitchen.Classes[kitchen].cook, "Kit.Food.Kitchen.Bar: a bar has no cook for " .. kitchen)
		Bar.Classes[kitchen] = true
	end
	-- the kitchen routes by its classes, so a kitchen class is the bar's for every menu class mapped to it, or for none
	for class, kitchen in T.KitchenClass do
		assert(
			not Bar.Classes[kitchen] or table.find(barClasses, class),
			"Kit.Food.Menu: " .. class .. " shares the bar's kitchen class " .. kitchen
		)
	end
	local roles = Kit.Npc.JobRoles
	assert(roles.Plate[Bar.Role] and roles.Carry[Bar.Role], "Kit.Npc.JobRoles: " .. Bar.Role .. " makes and carries")
	-- a tablet place's seat with no top in front of it (FoodRules.seatSpots, SeatServe): the nearest top within the
	-- diner's reach (Kit.Food.Eat.Reach of the seat) found by casts straight down, Step apart (finer than the smallest
	-- side table a glass stands on), from Over above the floor under the seat: Clear over the highest top a diner eats
	-- at (Plan's table heights: a bar counter, a high-top or a standing top at COUNTER_Z), Clear a top's thickness, over
	-- any rim or puck on a top, so a shelf, a panel or a canopy over a diner's head is above the casts; a tablet's
	-- casts start Clear over its foot. A top stands at least Min over the floor under the seat (half way from a foot
	-- rail's top, FOOTREST_Z, to the hall lounge's low table, the lowest a tray is laid on, so the floor, a rug, a base
	-- or a foot rail is none), and a piece's footprint lies on it where every cast is within Tol of the top's height
	-- (one flat face; an edge is off it). A piece's spot on the found face is a point of a finer lattice, Fine apart
	-- (a quarter of Step, so a plate finds room on a lounger's side table round the umbrella's pole in its middle,
	-- beside the drinks). A spot is in sight of the seat by NpcWalk's sight rule (NpcWalk.sees), the
	-- module Sight names: ServerScriptService.<Folder>.<Module>
	local reach = Kit.Food.Eat.Reach
	local highest = math.max(Plan.COUNTER_Z, Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T, Plan.LOUNGE_TABLE_H, Plan.SOBAN_Z)
	local clear = Plan.TABLE_TOP_T
	local step = 1
	T.SeatTop = {
		Reach = reach,
		Over = highest + clear,
		Clear = clear,
		Step = step,
		Fine = step / 4,
		Min = (Plan.FOOTREST_Z + Plan.LOUNGE_TABLE_H) / 2,
		Tol = 0.05,
		Sight = { Folder = "DalbitNpcs", Module = "NpcWalk" },
	}
end
do
	local K = Kit.Food.Kitchen
	local riders = false
	for _, e in Kit.Npc.Staff do
		riders = riders or (Kit.Npc.JobRoles.Lift[e.role] == true and table.find(e.zones or {}, K.RideZone) ~= nil)
	end
	assert(riders, "Kit.Food.Kitchen.RideZone: no roster entry that may take a Lift covers it")
end
do
	local V, D = Kit.Food.Menu, Kit.Display
	-- the spacing system (Kit.Display's grid, text sizes and HUD scale), one source
	Kit.displaySpacing(V)
	V.DisplayOrder = Kit.House.HudDisplayOrder
	-- the panel's name in the one-open rule (EdgeSlot.panel): it opens from a tablet, so it has no disc of its own
	V.EdgeSelf = "Menu"
	assert(
		not table.find(string.split(D.EdgeButtons, ","), V.EdgeSelf),
		"Kit.Food.Menu: " .. V.EdgeSelf .. " is a disc"
	)
	assert(table.find(string.split(V.Places, ","), V.DefaultPlace), "Kit.Food.Menu: DefaultPlace is not a place")
	assert(V.MaxPerItem <= V.MaxPerOrder and V.MaxLines <= V.MaxPerOrder, "Kit.Food.Menu: the order limits disagree")
	-- the category chips fill whole rows of whole-Unit cells
	local cells = V.PanelWidth - 2 * V.PanelPadding - (V.ChipColumns - 1) * V.RowGap
	assert(cells % (V.ChipColumns * D.Unit) == 0, "Kit.Food.Menu: the chips don't fill the panel in whole Units")
	-- the order bar and YOUR ORDERS (OrderBarRules): a counter's progress rail one Unit tall under its words; an open
	-- order's line a name's line with RowGap over and under (the highlight row's padding); the check's message one line
	-- of MessageTextSize with room above and below, as NameHeight is for ChipTextSize
	V.OrderRailHeight = D.Unit
	V.OrderRowHeight = V.NameHeight + 2 * D.RowGap
	V.OrderMessageHeight = 6 * D.Unit
	-- the open orders' window: OrdersLines order rows, RowGap apart, so it never cuts a row at rest
	V.OrdersHeight = V.OrdersLines * V.OrderRowHeight + (V.OrdersLines - 1) * D.RowGap
	assert(V.MinListRows >= 1 and V.MinListRows <= V.ListRows, "Kit.Food.Menu: MinListRows is not within 1..ListRows")
	-- REQUEST GRILL presses are rate-limited as CHECK's are; a finished visit has taken the pieces one visit takes
	V.GrillGap = V.CheckGap
	Kit.Food.GrillFor.Pieces = Kit.Food.Grill.VisitPieces
	-- brief 74 item 41, "NPCs leave 2 spaces free": at a grill shared with a player NPC diners add meat only while that
	-- many slots stay free, the largest side class's Slots, so a player can always lay one (Grill.npcMayAdd)
	local playerRoom = 1
	for _, class in Kit.Food.Grill.Classes do
		playerRoom = math.max(playerRoom, class.Slots or 1)
	end
	Kit.Food.Grill.PlayerRoom = playerRoom
	for _, place in string.split(V.GrillPlaces, ",") do
		assert(table.find(string.split(V.Places, ","), place), "Kit.Food.Menu: GrillPlaces names no place " .. place)
	end
	-- JOIN's places are places, the default one (a grill table's) among them
	for _, place in string.split(V.JoinPlaces, ",") do
		assert(table.find(string.split(V.Places, ","), place), "Kit.Food.Menu: JoinPlaces names no place " .. place)
	end
	assert(
		table.find(string.split(V.JoinPlaces, ","), V.DefaultPlace),
		"Kit.Food.Menu: DefaultPlace is not a JoinPlace"
	)
	-- a full order fits an empty slate, and a lone diner's table cap is no smaller than their own
	assert(
		V.MaxPerOrder <= V.MaxOpenPerPlayer and V.MaxOpenPerPlayer <= V.MaxOpenPerDiner,
		"Kit.Food.Menu: a full order does not fit the open-items caps"
	)
	-- every state has its word, but the step state, which shows the order's step's (Step<step>)
	assert(table.find(string.split(V.States, ","), V.StepState), "Kit.Food.Menu: StepState is not a state")
	for _, state in string.split(V.States, ",") do
		assert(
			state == V.StepState or type(V["State" .. state]) == "string",
			"Kit.Food.Menu: no word for state " .. state
		)
	end
	for _, step in string.split(V.Steps, ",") do
		assert(type(V["Step" .. step]) == "string", "Kit.Food.Menu: no word for step " .. step)
	end
	-- Pace (server only: a table, not published): each menu class's place in the order the kitchen finishes its items
	-- (MenuData.step), from its kitchen class (Kit.Food.Table.KitchenClass, Kit.Food.Kitchen.Classes): the cooked lane after
	-- the fast lane (a class with a cook step goes through a cook before the pass), then the longer cook, then the longer
	-- plating. Classes the kitchen works alike share a rank
	local classes, kitchenOf = Kit.Food.Kitchen.Classes, Kit.Food.Table.KitchenClass
	local function slower(a, b) -- whether kitchen class a finishes after b
		local ca, cb = classes[a], classes[b]
		local la, lb = if ca.cook then 1 else 0, if cb.cook then 1 else 0
		if la ~= lb then
			return la > lb
		end
		if (ca.cook or 0) ~= (cb.cook or 0) then
			return (ca.cook or 0) > (cb.cook or 0)
		end
		return ca.plate > cb.plate
	end
	V.Pace = {}
	for _, class in string.split(V.Classes, ",") do
		local kitchen = kitchenOf[class]
		assert(kitchen and classes[kitchen], "Kit.Food.Menu: class " .. class .. " has no kitchen class")
		local rank = 0
		for other in classes do
			if slower(kitchen, other) then
				rank += 1
			end
		end
		V.Pace[class] = rank
	end
end

-- Tipsy (6b3-D; brief 22 item 43, brief 31 6b3-D; contract C5, docs/detail-notes/6b/6b3-c5-tipsy.md): the level
-- machine's rules, read by the pure module ReplicatedStorage.DalbitPlayer.Tipsy on the server tracker, every client and
-- the NPC code. Under Kit.Food because its events are the food loop's drink acts and its weights sit beside
-- Kit.Food.Eat.Sips. Seconds are of server time; a shot is one soju shot.
Kit.Food.Tipsy = {
	-- shots each level takes on top of the one before (the user's words: "level 1 takes 3 shots, level 2 two more,
	-- level 3 two more, level 4 one more"); never beyond the last
	Steps = { 3, 2, 2, 1 },
	Names = { "TIPSY", "MERRY", "WOBBLY", "SPINNING" }, -- each level's name, in order (no label shows them in game)
	-- shots one drink counts, by its menu item (MenuData's item ids, their one definition; as Eat.Sips keys model
	-- names): a soju shot 1, a beer or somaek 2 (the user); makgeolli a glass like a beer; every cocktail, highball and
	-- champagne coupe one shot (the builder's). An item not listed (water, barley tea and the soft drinks) is not
	-- alcoholic and counts nothing. The senders weigh with it (Eat splits a drink over its sips; Tipsy.shotsFor);
	-- Tipsy trusts an event's shots
	Shots = {
		Soju = 1,
		GrapefruitSoju = 1,
		YujaSoju = 1,
		Beer = 2,
		Somaek = 2,
		Makgeolli = 2,
		Eclipse = 1,
		FullMoon = 1,
		UmbraOldFashioned = 1,
		ChampagneTower = 1,
		OxbloodNegroni = 1,
		WalnutSmoke = 1,
		Gramophone = 1,
		BlueHour = 1,
	},
	-- seconds: a drink starting this soon after the last one's last sip counts QuickFactor times (the user)
	QuickWindow = 30,
	QuickFactor = 1.5,
	-- seconds without a counted drink that lower one level (the user: "one level wears off in 30 s"), so SPINNING is
	-- sober #Steps periods after the last drink, in 2 minutes
	DecayPeriod = 30,
	-- seconds without a counted drink after which shots that never reached TIPSY (level 0) clear, longer than a
	-- DecayPeriod so ordinary paced drinking still builds to TIPSY (the user: "drinks below TIPSY fade after about
	-- 90 s"); asserted over DecayPeriod below
	SettlePeriod = 90,
	-- a drop to level L >= 1 leaves the shots this far under level L + 1's threshold ("near the top of that level",
	-- the user), so one more drink is straight back up; under the smallest drink's Shots (asserted below). The drop to
	-- sober clears the shots
	DropMargin = 0.5,
	-- the level on the character Model (a player's character or an NPC's model) that every client reads: 0 sober to
	-- #Steps; the server tracker is its one writer
	LevelAttribute = "TipsyLevel",
	-- the server time (workspace:GetServerTimeNow()) of the model's next drop, beside the level (at level 0, when
	-- shots below TIPSY settle to none); absent with no drop to come. The server tracker is its one writer; the client's indicator ring drains toward it (TipsyClient)
	DropAtAttribute = "TipsyDropAt",
	-- the model's current shots (a number above 0; absent with none), beside the level: the drinker's indicator ring
	-- fills from it (Tipsy.amount, TipsyClient) and shows while it is set. The server tracker is its one writer
	ShotsAttribute = "TipsyShots",
	-- the lowest level each effect shows at (the user's, brief 22 item 43)
	Effects = { Cheeks = 1, Hiccups = 2, Sway = 2, Blur = 3, Walk = 3, Swirl = 4 },
	-- the effects REDUCE MOTION turns off (the screen's: the camera sway, the edge blur, the swirl); the cheeks, the
	-- hiccups and the walk stay
	MotionEffects = { Sway = true, Blur = true, Swirl = true },
	ReduceMotion = Kit.House.ReduceMotion, -- the viewer's reduce motion attribute (Kit.House, set with Kit.Settings)
	-- the drinker's own screen (ReplicatedStorage.DalbitPlayer.TipsyFx, its maths TipsyFxRules): the camera sway, the
	-- dark screen edge and the swirl. Angles in degrees at an effect's gate level; each level above the gate adds Grow
	-- of that amount. A change of level eases in and out over Ease seconds
	Fx = {
		-- the sway: a slow roll side to side, the gaze drifting with it and dipping twice a cycle (a lazy figure eight)
		SwayRoll = 1.6,
		SwayYaw = 0.8,
		SwayPitch = 0.4,
		SwayPeriod = 6, -- seconds of one sway and back
		-- the swirl (level 4): the gaze circling SwirlCircle degrees off centre each SwirlPeriod, over a slower roll
		SwirlCircle = 1.4,
		SwirlPeriod = 8,
		SwirlRoll = 3,
		SwirlRollPeriod = 13,
		Grow = 0.35,
		Ease = 1.5,
		-- the edge (the HUD spec's panel 17): four bands in the panels' dark glass fading from the screen's edges to
		-- clear toward its centre, which stays clear and sharp. From level EdgeFrom (its own gate, apart from the
		-- camera's Effects.Blur; off under REDUCE MOTION, as MotionEffects.Blur says), per level: EdgeDepth, a band's
		-- depth in px at Kit.Display.ReferenceHeight under the HUD scale, and EdgePeak, its opacity at the screen's
		-- edge; both step with the level, so each level reads apart from the one before
		EdgeFrom = 1,
		EdgeDepth = { 24, 48, 72, 96 },
		EdgePeak = { 0.6, 0.75, 0.85, 0.95 },
		EdgeColor = Kit.Display.Glass,
		DisplayOrder = -1, -- under every house GUI (the default GUIs are at 0)
		GuiName = "TipsyEdge",
		-- the camera offset's two render steps: taken off this far before Enum.RenderPriority.Camera and laid on this
		-- far after it, outside the lift rumble's and ECLIPSE's shake (one each side), so the offsets nest and undo
		-- exactly; photo mode's camera (Kit.PhotoMode.RenderAfter) shares the after slot, and the offset is off while
		-- the camera is Scriptable
		RenderUndo = 2,
		RenderApply = 2,
		UndoStep = "TipsyCameraUndo",
		ApplyStep = "TipsyCamera",
	},
	-- the rosy cheeks everyone sees (ReplicatedStorage.DalbitPlayer.TipsyLook, applied by the server tracker): a
	-- SurfaceGui on the Head's front face holding two soft ovals, each Layers nested ovals Shrink of the one round it,
	-- so the colour deepens toward the middle. Sizes are shares of the face: an oval Width by Height, its centre
	-- Across off the face's middle either side and Down from its top. Each layer at Transparency at the Cheeks gate,
	-- Step less each level above
	Look = {
		Head = "Head", -- the character's head part (an R15 rig's, a player's and an NPC's alike)
		GuiName = "TipsyCheeks",
		Color = Color3.fromRGB(226, 104, 112),
		Width = 0.2,
		Height = 0.12,
		Across = 0.24,
		Down = 0.62,
		Layers = 3,
		Shrink = 0.62,
		Transparency = 0.82,
		Step = 0.04,
	},
	-- the drink source (C5, docs/detail-notes/6b/6b3-c5-tipsy.md): BindableEvents in ServerStorage.<Folder> that the
	-- food runtime makes and fires and the server tracker (ServerScriptService.DalbitPlayer.TipsyTracker) listens to:
	-- DrinkEvent (model, Tipsy.Drink) on every alcoholic sip or swig, ChaserEvent (model) on a water chaser
	Folder = Kit.Food.Eat.ServerFolder,
	DrinkEvent = "Drink",
	ChaserEvent = "Chaser",
	-- seconds between two warnings of one kind from the tracker and the walk (a bad event, a missing animation)
	WarnGap = 30,
	-- the wobbly walk (levels from Effects.Walk; ReplicatedStorage.DalbitPlayer.TipsyWalk on the drinker's client): the
	-- uploaded loop WobblyWalk at Action priority over the walk while moving faster than Moving, blended over Fade.
	-- Cycle is set here and studio/anim/build_anims.py's WOBBLY_CYCLE reads it: one stride (a step of each foot) lasts
	-- Cycle seconds at rate 1 in wobbly_walk(), the planted foot sliding back at WALK_STRIDE, Kit.ClubLife.WalkStride
	-- on that file's rig (STAND_HIP, equal to StrideHipHeight), so a stride covers WalkStride x Cycle studs (Stride, set
	-- below). Tipsy.walkSpeed is Stride / Cycle times the rig's height scale (its HipHeight over Hip): the WalkSpeed
	-- (Sprint.client sets it) at which rate 1 keeps the feet planted, a clear stagger
	Walk = {
		Anim = Kit.Npc.Anim.WobblyWalk,
		Cycle = 0.6,
		Hip = Kit.ClubLife.StrideHipHeight,
		Moving = Kit.ClubLife.MovingSpeed,
		Fade = Kit.Emotes.FadeTime,
	},
	-- the hiccups (levels from Effects.Hiccups; played by the server tracker on any tipsy model, a player's or an NPC's):
	-- the uploaded once-off HiccupHop at Action priority and the hiccup sound from the head (Sound: the library pick
	-- Kit.Sound.Assets.Hiccup, at its volume), one every MinGap to MaxGap seconds at random
	Hiccup = {
		Anim = Kit.Npc.Anim.HiccupHop,
		Sound = Kit.Sound.Assets.Hiccup.id,
		Volume = Kit.Sound.Assets.Hiccup.volume,
		SoundName = "TipsyHiccup",
		MinGap = 8,
		MaxGap = 20,
	},
	-- the chaser relief: the uploaded once-off ChaserRelief at Action priority, played by the tracker on ChaserEvent
	Chaser = {
		Anim = Kit.Npc.Anim.ChaserRelief,
	},
	-- the muffle on everything the drinker hears (answers 105 to 115; its maths ReplicatedStorage.DalbitPlayer.
	-- TipsyMuffleRules): a low-pass cutoff per level (CutoffHz, set below) and a soft echo from EchoFrom, off under
	-- REDUCE MOTION and in photo mode. Changes ease over Ease seconds (an exponential time constant, the cutoff in
	-- octaves: settled in about three Ease, "a few seconds"); the cutoff breathes with the screen sway's phase
	Muffle = {
		ClearHz = 20000, -- the top of hearing: a low-pass this high changes nothing (no muffle)
		EchoFrom = 4, -- the level the echo joins at: SPINNING only (answer 107)
		EchoWet = 0.25, -- the echo's share of the mix at EchoFrom, 0 to 1: soft, the voice stays in front
		-- the echo's shape for "a soft echo" (answer 107): a short slap, not a canyon: seconds between repeats, and the
		-- share of each repeat fed back (low, so it dies in two or three repeats)
		EchoDelay = 0.12,
		EchoFeedback = 0.2,
		-- the share of the muffle's depth (its octaves under ClearHz) the sway swells and eases it either way:
		-- "slightly" (answer 115)
		Breathe = 0.06,
		Ease = 1.2,
	},
	-- the tipsy indicator (brief 37 answers 116, 117, 120 to 123 and 127 to 129; ReplicatedStorage.DalbitPlayer.
	-- TipsyIndicator, its geometry TipsyIndicatorRules): the HUD icon set's glass at Kit.Display.IconSmall in the screen's
	-- bottom-left corner, ScreenMargin in, inside a thin ring that is the tipsy meter (empty sober, full at SPINNING), and a
	-- row of one dot per level under it. Sizes are px at Kit.Display.ReferenceHeight under the HUD scale. No Build or
	-- context constructor reads it
	Indicator = {
		RingGap = Kit.Display.Unit, -- from the glyph's box to the ring's line: the glass never touches its ring
		Segments = 48, -- the ring is drawn as this many short round-ended bars, so its fill reads as one smooth line
		Dot = 4, -- a level dot's diameter (the user's 4 px)
		DotGap = Kit.Display.Unit, -- between two dots
		DotsGap = Kit.Display.Unit, -- from the ring's outer edge down to the dots
		Fade = 0.6, -- seconds the indicator takes to appear at the first counted drink and to fade out when sober
		Brighten = 1, -- seconds the glass and ring hold at full when a dot lights or goes out (the user's "a second")
		BrightenEase = 0.2, -- seconds of the brighten's rise and of its fall back to rest
		-- screen px from the bottom to the top of Roblox's touch thumbstick, used on a touch screen only until its
		-- controls exist to measure (PlayerGui.TouchGui is made after the player's scripts start): about where the small-
		-- screen dynamic thumbstick's resting ring tops out in Roblox's own layout, so the indicator never starts under it
		TouchClear = 128,
	},
}
-- each level's low-pass cutoff in Hz, TIPSY to SPINNING (answer 105): TIPSY none; MERRY a slight dulling (the
-- top air gone); WOBBLY clearly muffled (speech's upper band gone); SPINNING heavily muffled, through a wall, but
-- speech's core band still there so it stays recognisable (and voice chat understandable, answer 113)
Kit.Food.Tipsy.Muffle.CutoffHz = { Kit.Food.Tipsy.Muffle.ClearHz, 6000, 2000, 800 }
Kit.Food.Tipsy.Walk.Stride = Kit.ClubLife.WalkStride * Kit.Food.Tipsy.Walk.Cycle
for item, shots in Kit.Food.Tipsy.Shots do
	assert(Kit.Food.Tipsy.DropMargin < shots, "Kit.Food.Tipsy.DropMargin: not under " .. item .. "'s shots")
end
do
	local T = Kit.Food.Tipsy
	local over = #T.Steps
	assert(T.SettlePeriod > T.DecayPeriod, "Kit.Food.Tipsy.SettlePeriod: not over DecayPeriod")
	assert(#T.Fx.EdgeDepth == over and #T.Fx.EdgePeak == over, "Kit.Food.Tipsy.Fx: an edge depth and peak per level")
	assert(T.Fx.EdgeFrom >= 1 and T.Fx.EdgeFrom <= over, "Kit.Food.Tipsy.Fx.EdgeFrom: not a level")
	for i = 1, over do
		assert(T.Fx.EdgeDepth[i] > 0, "Kit.Food.Tipsy.Fx.EdgeDepth: not positive at level " .. i)
		local peak = T.Fx.EdgePeak[i]
		assert(peak > 0 and peak <= 1, "Kit.Food.Tipsy.Fx.EdgePeak: not in (0, 1] at level " .. i)
	end
	assert(T.Look.Transparency - T.Look.Step * (over - T.Effects.Cheeks) >= 0, "Kit.Food.Tipsy.Look: past opaque")
	local muffle = T.Muffle
	assert(#muffle.CutoffHz == over, "Kit.Food.Tipsy.Muffle.CutoffHz: a cutoff per level")
	for i = 1, over do
		local hz = muffle.CutoffHz[i]
		assert(hz > 0 and hz <= muffle.ClearHz, "Kit.Food.Tipsy.Muffle.CutoffHz: not in (0, ClearHz] at level " .. i)
		assert(i == 1 or hz <= muffle.CutoffHz[i - 1], "Kit.Food.Tipsy.Muffle.CutoffHz: rises at level " .. i)
	end
	assert(muffle.EchoFrom >= 1 and muffle.EchoFrom <= over, "Kit.Food.Tipsy.Muffle.EchoFrom: not a level")
	assert(muffle.EchoWet >= 0 and muffle.EchoWet <= 1, "Kit.Food.Tipsy.Muffle.EchoWet: not in [0, 1]")
	assert(muffle.EchoDelay > 0, "Kit.Food.Tipsy.Muffle.EchoDelay: not positive")
	assert(muffle.EchoFeedback >= 0 and muffle.EchoFeedback < 1, "Kit.Food.Tipsy.Muffle.EchoFeedback: not in [0, 1)")
	assert(muffle.Breathe >= 0 and muffle.Breathe < 1, "Kit.Food.Tipsy.Muffle.Breathe: not in [0, 1)")
	assert(muffle.Ease > 0, "Kit.Food.Tipsy.Muffle.Ease: not positive")
end

-- Tools (brief 37): the names shared by DalbitFood, the NPC servers and the dance and emote code for empty vessels and
-- stowed food tools, and the tools' hotbar. Runtime only; no Build or context constructor reads them.
Kit.Food.Tools = table.freeze({
	-- CollectionService tag on every empty glass or cup laid at a serving spot; NPC servers collect them (answers 29, 81)
	EmptyTag = "DalbitEmptyVessel",
	-- string attribute on a laid vessel naming the table or place key it sits at
	SpotKeyAttribute = "FoodKey",
	-- boolean character attribute a dance or emote sets true while it plays; DalbitFood stows an equipped food tool to
	-- the hotbar (drinks stay out) and restores it when the attribute clears (answers 22, 87)
	StowFoodAttribute = "StowFood",
	Max = 10, -- food and drink tools one player carries at most; gear doesn't count (answers 4, 16)
	DropMax = 10, -- dropped items one player has lying around at most; one more removes their oldest (answer 67)
	DropSeconds = 120, -- seconds a dropped item lies untouched before it's tidied away (answers 12, 47)
	CarriedFolder = "DalbitCarried", -- ServerStorage folder holding a player's carried tools through a respawn (answer 10)
	-- attributes on a food or drink Tool: its item id, Hand.ITEM kind, bites or sips left and in all, a drink's fill
	-- (0..1), whether it's an empty vessel, and the table or place key whose MOON meal its bites count toward (answer 79)
	ToolAttr = table.freeze({
		Id = "ToolItem",
		Kind = "ToolKind",
		BitesLeft = "ToolBitesLeft",
		BitesTotal = "ToolBitesTotal",
		Fill = "ToolFill",
		Empty = "ToolEmpty",
		MealKey = "ToolMealKey",
		-- brief 74: the grade of a piece (EatDepthNames.GRADE, BiteRules.grade)
		Grade = "ToolGrade",
	}),
	-- string attribute on a gear Tool (glowsticks and the like): gear never counts toward Max and has no bites (answer 16)
	GearAttribute = "Gear",
	GearDance = "Dance", -- GearAttribute's value for gear whose hotbar ring is the DANCE violet (answer 44)
	HandsFullWord = "HANDS FULL", -- the toast when a pick or TAKE would pass Max (answers 4, 49, 60)
	TakeWord = "TAKE", -- a dropped item's prompt action, before its name: TAKE SOMAEK (answer 48)
	-- the dropped items (answers 11, 12, 47, 66, 67; ServerScriptService.DalbitFood.ToolDrop): each one's entry in
	-- ServerStorage.<DroppedFolder>, its loose model in Workspace.<DropsFolder>; the model leaves the hand at DropToss
	-- studs/s ahead of the player, turning DropSpin rad/s, so it tumbles; its TAKE prompt works within TakeReach
	DroppedFolder = "DalbitDropped",
	DropsFolder = "DalbitDrops",
	DropToss = 6,
	DropSpin = 4,
	TakeReach = Kit.Food.Eat.Reach,
	-- a spill's table (answers 50, 133): the one whose top's flat extent lies within Kit.Food.Eat.Reach of the spill and
	-- whose top lies within TableBand above or below it (the floor under it, never a storey away); a spill at no table
	-- lies in Workspace.DalbitFood/Tables/<LooseSpillKey> and clears after DropSeconds
	TableBand = Plan.TABLE_TOP_Z * 2,
	LooseSpillKey = "LooseSpills",
	-- boolean attribute on a food Tool's utensil parts (its chopsticks): the hotbar's model leaves them out
	UtensilAttribute = "ToolUtensil",
	-- attributes on a food or drink Tool's visible copy, set once when it is built at HeldScale (EatHeldModel) and kept
	-- on the copy itself so they last as long as it does: GripAttribute (CFrame), its grip box's centre in its pivot's
	-- axes (the box round its parts; a utensil copy's round the food at the tips); GripSizeAttribute (Vector3), that
	-- box's size; GripKindAttribute (string), the Hand.ITEM kind whose Grip row seats it; ScaleAttribute (number), the
	-- copy's scale from its table size (HeldScale in a Tool, 1 once dropped)
	GripAttribute = "ToolGrip",
	GripSizeAttribute = "ToolGripSize",
	GripKindAttribute = "ToolGripKind",
	ScaleAttribute = "ToolScale",
	-- a food or drink Tool's copy is this many times its table size (brief 40 answer 2): the glass, bottle or dish, or
	-- the food on a utensil (the chopsticks keep their size); items on the table, the hotbar picture and
	-- dropped items keep their own sizes
	HeldScale = 1.5,
	-- how a Tool's copy sits in the hand by its Hand.ITEM kind (brief 40 answer 1; ServerScriptService.DalbitFood
	-- .ToolGrip): turned yaw degrees about the vertical after pitch degrees about the character's x (positive tips its
	-- front up), in the character's frame. A copy with no utensil stands upright with the hand's fist (its grip
	-- attachment, Kit.Food.Eat.GripAttachment) hold of its height up from its foot, its back gap studs straight ahead of
	-- the fist (a finger pad's thickness); one on a utensil has its foot at the fist, pointing ahead, the food level at
	-- the tips and at least gap from the fist. A hand with no grip attachment holds from its centre instead, the copy
	-- pushed out only as far as it must go to stand gap studs clear of the hand and the forearm. A bottle's yaw turns its label's name strip (on its pivot's +x, FoodDrinks) to face ahead, away from
	-- the player; a glass and a cup are round. A whole food (a rice bowl) stands as a vessel does
	Grip = table.freeze({
		Glass = table.freeze({ yaw = 0, pitch = 0, hold = 0.4, gap = 0.05 }),
		Cup = table.freeze({ yaw = 0, pitch = 0, hold = 0.4, gap = 0.05 }),
		Bottle = table.freeze({ yaw = 90, pitch = 0, hold = 0.3, gap = 0.05 }),
		Piece = table.freeze({ yaw = 0, pitch = 0, hold = 0.5, gap = 0.05 }),
		Wrap = table.freeze({ yaw = 0, pitch = 0, hold = 0.5, gap = 0.05 }),
		Side = table.freeze({ yaw = 0, pitch = 0, hold = 0.5, gap = 0.05 }),
		Morsel = table.freeze({ yaw = 0, pitch = 0, hold = 0.5, gap = 0.05 }),
		Rice = table.freeze({ yaw = 0, pitch = 0, hold = 0.5, gap = 0.05 }),
		Spoonful = table.freeze({ yaw = 0, pitch = 0, hold = 0.5, gap = 0.05 }),
		-- the seated tools (brief 74 item 35), keyed by their GearAttribute values (ToolNames.GEAR): all utensil, so
		-- their grip box is empty and gap alone sets the seat: 0 puts the foot (the handle end) at the fist
		Chopsticks = table.freeze({ yaw = 0, pitch = 0, hold = 0.5, gap = 0 }),
		Scissors = table.freeze({ yaw = 0, pitch = 0, hold = 0.5, gap = 0 }),
	}),
	-- Vector3 and CFrame attributes on each part of a held copy (a Tool's or one in the hand) as first trimmed: its full
	-- size and its place on the copy's PrimaryPart, so every bite scales from the full copy (EatHeldModel.trimHeld)
	FullSizeAttribute = "HeldFullSize",
	FullAtAttribute = "HeldFullAt",
	-- the Kit.Food.Eat.Sips key a cup holding water sips by (answer 74): the place's cup is a SojuGlass model, so its
	-- sips follow what it holds, not its model
	WaterSips = "WaterCup",
	-- the hold pose while a food or drink tool is out (answers 94, 130, 82): Kit.Npc.Anim keys, the left one for
	-- LEFT-HANDED; an id not there yet is skipped (warned once). Played at HoldPriority, above the walk and the emotes
	Anims = table.freeze({ Hold = "HoldFoodChest", HoldLeft = "HoldFoodChestLeft" }),
	-- the hold pose's rest key (Anims.Hold, HoldFoodChest: studio/anim/anims/sets/tools.py HOLD_HAND and HOLD_WRIST,
	-- turned through anims.rig.fk; the breath moves the hand under 2 degrees): hand, the R15 right hand's turn in the
	-- character's frame, degrees in CFrame.Angles order; wrist, its pitch at the wrist from the forearm, degrees.
	-- HoldLeft is its mirror (ToolGrip.mirror). The held copy's grip (ToolGrip) and the photocard's (Kit.Celeb.Card.hold)
	-- turn by it
	HoldPose = table.freeze({ hand = table.freeze({ 104.39, 12.93, -40.14 }), wrist = -10 }),
	HoldPriority = "Action2",
	-- a use's gesture on the player's own screen at once (answers 5, 28, 82, 84; ReplicatedStorage.DalbitFood.ToolAnim):
	-- Kit.Npc.Anim keys, upper body only, so a seated player plays it as one on foot does (answers 59, 101): the bite
	-- and the sip the diners' own (Kit.Food.Eat.Anims), a burnt piece the burnt-piece reaction; played at UsePriority,
	-- above the hold pose. The bottle's swig and the toast's raise have LEFT-HANDED ones; the swig is the bottle tool's
	-- use animation (brief 37 answers 147 to 153), and the raise plays at a house toast's cue on each player's own client
	-- (FoodClient, ToolAnim.raisesOwn)
	UseAnims = table.freeze({
		Bite = Kit.Food.Eat.Anims.bite,
		Sip = Kit.Food.Eat.Anims.sip,
		Grimace = Kit.Npc.GrillAnim.burn[1],
		Swig = "Swig",
		SwigLeft = "SwigL",
		Toast = "ToastRaise",
		ToastLeft = "ToastRaiseL",
	}),
	UsePriority = "Action3",
	DropKey = "Backspace", -- the key (an Enum.KeyCode name) that drops the tool out, as Roblox's own drop (answer 11)
	-- boolean attribute on a piece's Tool, true while the piece is burnt: its bite plays UseAnims.Grimace (answer 28)
	BurntAttribute = "ToolBurnt",
	-- the tools' sounds (answers 33, 54), Kit.Sound.Assets keys of the table's: a glass or cup's clink and food's tap on
	-- pick-up and put-back, the bite's and the sip's own; nothing on a switch
	Sounds = table.freeze({
		Clink = Kit.Food.Sounds.GlassDown,
		Tap = Kit.Food.Sounds.PlateDown,
		Bite = Kit.Food.Sounds.Bite,
		Sip = Kit.Food.Sounds.Sip,
	}),
	ReissueWait = 10, -- seconds a respawned player's Backpack is waited for before the carried items' Tools go in (warned)
	-- the least seconds between two of a player's acts on Remotes.Tools, by ToolNames.ACT: a flood guard only, the pace
	-- of bites and sips is Kit.Food.Eat.Gaps' (answer 25). Equip is also the least seconds between two of one Tool's
	-- equip flips the server applies (ToolWorld.watch, ToolFlip)
	Gaps = table.freeze({
		Use = Kit.Food.Hand.Gaps.Pick,
		PutBack = Kit.Food.Hand.Gaps.Place,
		Drop = Kit.Food.Hand.Gaps.Place,
		Mix = Kit.Food.Hand.Gaps.PourBegin,
		Fold = Kit.Food.Hand.Gaps.Wrap,
		Equip = Kit.Food.Hand.Gaps.Pick,
		Grill = Kit.Food.Hand.Gaps.Place,
		Scrap = Kit.Food.Hand.Gaps.Place,
		Dip = Kit.Food.Hand.Gaps.Place, -- a dip is a placing onto the dish's well
	}),
	-- The tools' hotbar (answers 9, 26, 34 to 45, 56 to 58, 90, 92): a row of glass slots at the bottom centre, drawn
	-- from ReplicatedStorage.DalbitFood.HotbarRules (slots, keys, layout) and HotbarRing (each slot's ring). Sizes are
	-- px at Kit.Display.ReferenceHeight, scaled by the HUD's UIScale; strengths are transparencies, as Kit.Display's.
	Hotbar = table.freeze({
		Slot = 14 * Kit.Display.Unit, -- a slot's side: a rounded square of the house glass (answer 34)
		Corner = Kit.Display.CornerRadius, -- a slot's corners: a panel's (answer 34)
		Gap = Kit.Display.RowGap, -- between slots, and between the bar and what it sits above: control to control
		ObstacleGap = Kit.Display.ButtonGap, -- between the bar and an open panel, the edge discs or the jump button, as a disc's from a panel
		Margin = Kit.Display.ScreenMargin, -- from the screen's bottom and sides to the bar
		RingWidth = Kit.Display.RingWidth, -- the slot's ring, split into one segment per bite or sip (answer 35)
		SegmentGap = Kit.Display.Unit, -- px along the ring between two bite segments: plainly apart, still a ring
		LitTransparency = Kit.Display.RingLitTransparency, -- the equipped slot's remaining segments: full white (38)
		RestTransparency = Kit.Display.RingRestTransparency, -- every other slot's remaining segments: 40% (answer 38)
		EatenTransparency = Kit.Display.RingDisabledTransparency, -- an eaten segment, and an empty vessel's: 20% (35, 39)
		EmptyScale = 0.5, -- an empty glass or cup's model strength, a share of full (answer 39): half, plainly empty
		EmptyText = "EMPTY", -- the small word under an empty glass or cup's model (answer 39)
		DanceRing = Kit.ClubLife.Client.AccentColor, -- glowsticks' ring: the DANCE violet, gear's only (answer 44)
		KeyTextSize = Kit.Display.LabelTextSize, -- a slot's key number at its top edge, keyboard only (answer 36)
		NameHeight = Kit.Display.PillSmallHeight, -- the hover name's glass pill above the slot (answer 37)
		NameSeconds = 2, -- the name's time above the equipped slot after a switch (answer 37)
		-- the number keys (Enum.KeyCode names), slot 1 first: 1 to 9 then 0 for slot 10; slots past them take no key
		Keys = table.freeze({ "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Zero" }),
		-- the gamepad's keys (Enum.KeyCode names, answer 58): D-pad left and right step through the bar, the right
		-- trigger takes a bite or sip, B puts the tool away; the mouse wheel is no key here, so it keeps zooming (57)
		Gamepad = table.freeze({ Prev = "DPadLeft", Next = "DPadRight", Use = "ButtonR2", PutAway = "ButtonB" }),
	}),
})

-- The seated tools (brief 74 items 35 and 38; docs/detail-notes/74/two-tools-contract.md): CHOPSTICKS and SCISSORS on
-- the hotbar while seated at a table (SCISSORS only at a table with a grill). Runtime only: no Build or context
-- constructor reads these. Words: each Tool's ToolTip and hotbar pill, by its GearAttribute value (ToolNames.GEAR). Mesh:
-- the recipe key the table items' mesh switch dresses each held model by (HeldTools); until a mesh is there the part
-- stand-in shows. The held chopsticks are Kit.Food.Eat.Chopsticks' length; the scissors keep the table pair's size
-- (Kit.Food.Setting.Pieces.Scissors); their grips are Kit.Food.Tools.Grip's rows
Kit.Food.SeatTools = table.freeze({
	Words = table.freeze({ Chopsticks = "CHOPSTICKS", Scissors = "SCISSORS" }),
	Mesh = table.freeze({ Chopsticks = "HeldChopsticks", Scissors = "HeldScissors" }),
})

-- Eating with depth (brief 74; docs/detail-notes/74/eating-depth-design.md). Runtime only: no Build or context constructor
-- reads these. The PERFECT word (BiteRules, ToolReact, EatMoments), the wrap book (WrapRules, FoodWraps), the
-- table bond (BondRules, FoodBond), the meal summary (MealSummaryRules, FoodSummary) and fullness
-- (MealMoon.fullness, FullLook). The clips named in React are uploaded later (ids 0 until then: a missing one is
-- skipped with one warning); the sounds are stand-ins from Kit.Food.Sounds until library picks land.
do
	local E, FS = Kit.Food.Eat, Kit.Food.Sounds
	-- the PERFECT word (item 2) over the eater, seen on every client within Distance studs of it for Seconds; Volume the
	-- share of the pick's own volume its sound plays at. Its billboard stands Lift studs over the eater's head, Width by
	-- Height px (Kit.Display.Unit steps), and fades in and out over Fade seconds of the Seconds it shows
	E.Word = {
		Seconds = 1.5,
		Distance = 40,
		Text = "PERFECT",
		Volume = 0.5,
		Lift = 2.5,
		Width = 24 * Kit.Display.Unit,
		Height = 6 * Kit.Display.Unit,
		Fade = 0.2,
	}
	-- reactions (item 4; ToolReact): ByKind the reaction a Hand.ITEM kind gives; Order the grades that override it, the
	-- first that applies winning (Burnt, then Perfect); Clips
	-- each reaction's Kit.Npc.Anim key and its LEFT-HANDED one (the same key where the clip is not an arm's); Sounds
	-- each reaction's Kit.Sound.Assets key (the eater's own client plays it, others hear it through BiteMoment)
	E.React = {
		ByKind = {
			Wrap = "Crunch",
			Leaf = "Crunch",
			Morsel = "Crunch",
			Spoonful = "Slurp",
			Piece = "Chew",
			Side = "Chew",
			Glass = "Sip",
			Cup = "Sip",
		},
		Order = { "Grimace", "Nod" },
		Clips = {
			Crunch = { Key = "CrispBite", Left = "CrispBite" },
			Chew = { Key = "ChewNod", Left = "ChewNod" },
			Slurp = { Key = "SpoonSlurp", Left = "SpoonSlurp" },
			Sip = { Key = "SipExhale", Left = "SipExhale" },
			Grimace = { Key = "WinceShake", Left = "WinceShake" },
			Nod = { Key = "FirstBiteNod", Left = "FirstBiteNod" }, -- an existing clip
			Sigh = { Key = "SlowSigh", Left = "SlowSigh" },
			Pat = { Key = "SlowPat", Left = "SlowPatL" },
			PourAssist = { Key = "PourAssist", Left = "PourAssistL" },
			Aside = { Key = "TurnAsideSip", Left = "TurnAsideSip" },
			NpcTilt = { Key = "SkepticTilt", Left = "SkepticTilt" },
			NpcLaugh = { Key = "Laugh", Left = "Laugh" }, -- an existing clip
		},
		Sounds = {
			Crunch = FS.Wrap,
			Chew = FS.Bite,
			Sip = FS.Sip,
			Slurp = FS.Sip,
			Grimace = FS.Chaser,
			Nod = FS.Toast,
			NewWrap = FS.GlassDown,
		},
	}
	-- fullness (item 15; MealMoon.fullness, FullLook): a meal past Bites bites now and then plays a sigh or a pat while
	-- seated or idle, GapMin to GapMax seconds apart, its chance fading to 0 over FadeSeconds. Look only: nothing is
	-- ever limited
	E.Full = { Bites = 20, FadeSeconds = 300, GapMin = 40, GapMax = 90 }
	-- the hotbar ring's moment on a bite (HotbarMoment): a PERFECT bite or a NEW WRAP flashes for Flash.Seconds, any other
	-- bite pulses softly for Pulse.Seconds, dipping a remaining segment Pulse.Depth of the way to the resting strength
	E.Flash = { Seconds = 0.6 }
	E.Pulse = { Seconds = 0.3, Depth = 0.5 }
	-- drinking etiquette (item 9; BondRules): a refill within RefillSeconds of a glass emptying is polite, later is a breach;
	-- ReactAnim names the Kit.Npc.Anim clip an NPC diner plays for each EatDepthNames.NPC_REACT (a clip not in Kit.Npc.Anim
	-- yet plays nothing)
	E.Etiquette = { RefillSeconds = 10, ReactAnim = { Laugh = "Laugh", Tilt = "SkepticTilt" } }
	-- the meal summary (item 13; MealSummaryRules, MealCard, TabletLayout): the card is an object over the grill, CardWidth
	-- studs across (its height keeps the design's proportions), its underside CardLift studs over the grill, and it never
	-- rises past CardClearance (the seated hood's underside over the grill: the hood's HOOD_Z bottom less HOOD_DROP, over
	-- the table top; the card is scaled down to fit). It lives CardSeconds (item 37: read time plus margin), the last
	-- CardFade of them fading out, seen within CardDistance studs (the PERFECT word's range). Its content is laid out in
	-- CardDesignWidth design px (the rows are as tall as Kit.Display's rows) and scaled to the card. The tablet pages its rows every
	-- PageSeconds, PageRows rows to a page (no taller than THANK YOU's figure row, so a tablet's text size does not change:
	-- asserted with Kit.Food.Tablet). The card shows the table's totals; a player's own MOON shows on their tablet only
	-- (decision 23)
	E.Summary = {
		CardSeconds = 12,
		CardFade = 1,
		CardLift = 1,
		CardClearance = Plan.HOOD_Z[1] - Kit.Detail.HOOD_DROP - Plan.TABLE_TOP_Z - Plan.TABLE_TOP_T,
		CardDistance = E.Word.Distance,
		CardWidth = 3,
		CardDesignWidth = 60 * Kit.Display.Unit,
		PageSeconds = 4,
		PageRows = 2,
		Words = {
			Dishes = "DISHES",
			Perfect = "PERFECT",
			Wraps = "WRAPS",
			NewMark = "NEW",
			Toasts = "TOASTS",
			Bond = "TABLE BOND",
			Spills = "SPILLS",
			Moon = "MOON EARNED",
			Title = "MEAL SUMMARY",
		},
	}
	-- how long after a CHECK a grant of that meal still counts toward the player's own MOON on their tablet (FoodSummary): the
	-- meal's MEAL and CHEF grants land when it ends, within the place's Hold of the player leaving the table (a meal kept
	-- for a carried tool ends later, and its grants are then not shown)
	E.Summary.LateSeconds = Kit.Food.Place.Hold + E.Summary.CardSeconds
end

-- The wrap book (brief 74 items 5 to 8, 18; WrapRules, FoodWraps, WrapsTab). Runtime only.
-- Ingredients: the token (EatDepthNames.INGREDIENT) a wrapped item gives, by MenuData key for a grilled meat, by grill
-- side class (Kit.Food.Grill.Classes) for a grilled side, by Kit.Finish.Banchan index for a banchan morsel (1 kimchi, 2
-- spinach, 3 bean sprouts, 4 braised potato; Kit.Food.Hand.KimchiBanchan is the kimchi). Classics: the user's 20 wraps,
-- { id, name, meats, sauce (a sauce token or "None"), extras }; a wrap matches when its set of ingredient tokens
-- equals meats and extras together and its sauce is the row's (Kimchi in extras takes either kimchi token,
-- GrilledKimchi only the grilled one). Words: the free wrap's name (the meats' menu lines joined by And, else the first
-- extra's Titles entry before Suffix) and its line (Separator between the contents and the sauce's name)
Kit.Food.Wraps = {
	BadgeId = 0, -- the Roblox badge SSAM MASTER, awarded with the 20th classic; 0 until the user creates it
	BadgeTries = 3, -- the award is tried this many times, BadgeGap seconds apart, before it is warned of (EatMomentsWorld)
	BadgeGap = 2,
	Ingredients = {
		Items = {
			Samgyeopsal = "PorkBelly",
			Moksal = "PorkNeck",
			Hangjeongsal = "PorkJowl",
			Chadolbaegi = "Brisket",
			HanwooRibeye = "HanwooRibeye",
			HanwooGalbi = "HanwooGalbi",
			YangnyeomGalbi = "YangnyeomGalbi",
			Bulgogi = "Bulgogi",
			MoonriseCut = "MoonriseCut",
		},
		Sides = { Garlic = "Garlic", Mushroom = "Mushroom", Kimchi = "GrilledKimchi" },
		Banchan = { "Kimchi", "Spinach", "BeanSprouts", "BraisedPotato" },
	},
	Classics = {
		{
			id = "SamgyeopsalSsam",
			name = "SAMGYEOPSAL SSAM",
			meats = { "PorkBelly" },
			sauce = "Ssamjang",
			extras = { "Garlic" },
		},
		{
			id = "KimchiSamgyeopsal",
			name = "KIMCHI SAMGYEOPSAL",
			meats = { "PorkBelly" },
			sauce = "Ssamjang",
			extras = { "GrilledKimchi" },
		},
		{
			id = "SamgyeopsalGireumjang",
			name = "SAMGYEOPSAL GIREUMJANG",
			meats = { "PorkBelly" },
			sauce = "Gireum",
			extras = { "BeanSprouts" },
		},
		{
			id = "ClassicTrio",
			name = "THE CLASSIC TRIO",
			meats = { "PorkBelly" },
			sauce = "Ssamjang",
			extras = { "Garlic", "Kimchi" },
		},
		{
			id = "MoksalSsam",
			name = "MOKSAL SSAM",
			meats = { "PorkNeck" },
			sauce = "Ssamjang",
			extras = { "Garlic", "Kimchi" },
		},
		{
			id = "MoksalGireumjang",
			name = "MOKSAL GIREUMJANG",
			meats = { "PorkNeck" },
			sauce = "Gireum",
			extras = { "Mushroom" },
		},
		{
			id = "HangjeongsalSsam",
			name = "HANGJEONGSAL SSAM",
			meats = { "PorkJowl" },
			sauce = "Gireum",
			extras = { "Mushroom" },
		},
		{
			id = "ChadolSsam",
			name = "CHADOL SSAM",
			meats = { "Brisket" },
			sauce = "Gireum",
			extras = { "BeanSprouts" },
		},
		{
			id = "ChadolKimchi",
			name = "CHADOL KIMCHI",
			meats = { "Brisket" },
			sauce = "Ssamjang",
			extras = { "Kimchi" },
		},
		{
			id = "HanwooRibeyeSsam",
			name = "HANWOO RIBEYE SSAM",
			meats = { "HanwooRibeye" },
			sauce = "Gireum",
			extras = { "Garlic" },
		},
		{
			id = "RibeyeAndMushroom",
			name = "RIBEYE AND MUSHROOM",
			meats = { "HanwooRibeye" },
			sauce = "Gireum",
			extras = { "Mushroom" },
		},
		{
			id = "SaengGalbiSsam",
			name = "SAENG GALBI SSAM",
			meats = { "HanwooGalbi" },
			sauce = "Ssamjang",
			extras = { "Garlic" },
		},
		{
			id = "YangnyeomGalbiSsam",
			name = "YANGNYEOM GALBI SSAM",
			meats = { "YangnyeomGalbi" },
			sauce = "None",
			extras = { "Kimchi" },
		},
		{ id = "BulgogiSsam", name = "BULGOGI SSAM", meats = { "Bulgogi" }, sauce = "None", extras = { "Spinach" } },
		{
			id = "BulgogiAndSprouts",
			name = "BULGOGI AND SPROUTS",
			meats = { "Bulgogi" },
			sauce = "None",
			extras = { "BeanSprouts" },
		},
		{
			id = "HangjeongsalManeul",
			name = "HANGJEONGSAL MANEUL",
			meats = { "PorkJowl" },
			sauce = "Ssamjang",
			extras = { "Garlic" },
		},
		{
			id = "MoonriseSsam",
			name = "MOONRISE SSAM",
			meats = { "MoonriseCut" },
			sauce = "None",
			extras = { "Garlic", "Mushroom" },
		},
		{
			id = "MoonlightSsam",
			name = "MOONLIGHT SSAM",
			meats = { "PorkBelly", "Brisket" },
			sauce = "Ssamjang",
			extras = {},
		},
		{
			id = "NamulSsam",
			name = "NAMUL SSAM",
			meats = {},
			sauce = "Ssamjang",
			extras = { "Spinach", "BeanSprouts", "BraisedPotato" },
		},
		{
			id = "MushroomSsam",
			name = "MUSHROOM SSAM",
			meats = {},
			sauce = "Ssamjang",
			extras = { "Mushroom", "Garlic" },
		},
	},
	-- the MOON panel's WRAPS tab (WrapsTab): its cards across on a wide and a compact panel and a wide card's height
	-- (four rows of the 20 fit the wide panel's body; a compact card is Kit.MoonPanel's CompactCardHeight), its words
	-- (Count is string.format's with the found and all; a locked card shows Locked in place of its name)
	Tab = {
		ColumnsWide = 5,
		ColumnsCompact = 3,
		CardHeight = 26 * Kit.Display.Unit,
		Words = { Title = "WRAP BOOK", Count = "%d OF %d", Locked = "LOCKED" },
	},
	Words = {
		And = " AND ",
		Suffix = " WRAP",
		Separator = ", ",
		Titles = {
			Garlic = "GRILLED GARLIC",
			Mushroom = "GRILLED MUSHROOM",
			GrilledKimchi = "GRILLED KIMCHI",
			Kimchi = "KIMCHI",
			BeanSprouts = "BEAN SPROUTS",
			Spinach = "SPINACH",
			BraisedPotato = "BRAISED POTATO",
		},
		Sauces = { Gireum = "SESAME OIL AND SALT", Ssamjang = "SSAMJANG" },
	},
}

-- The live table setting (phase 6b1, decisions 7 and 43; brief 22 A5, builder1; ServerScriptService.DalbitFood:
-- Setting, SettingLayout, SettingModels). While a party sits, each diner's place is laid (a plate, chopsticks on a
-- rest, the place glass, a two-well dipping dish of sesame oil and salt and of ssamjang) and the table's
-- centre (the scissors on their rest, the banchan, the lettuce basket); delivered food takes the free spots
-- left (Setting.spot). Pieces are FoodModels' where it has them (plate, banchan, the glass) and SettingModels' for the
-- rest. Sizes are studs at avatar scale (a plate's radius Kit.Detail.PLATE_R).
Kit.Food.Setting = {
	-- the table's layout (SettingLayout): every piece and delivered item a circle on the top, Gap clear of the others
	-- and of the grill's pan by its rim (Kit.Detail.RIM_T); free spots come from a square grid Pitch apart, nearest the
	-- grill first; a spot is on the top when rays from Lift above the top, reaching Drop below it, meet an up-facing
	-- face at its centre and at Rays points round its rim, each at most TopTolerance above the top and TopStep plus
	-- TopTolerance below it (a table number, the grill, an edge or a gap fails it); a piece stands on the highest face
	-- under it
	Gap = 0.06,
	RimT = Kit.Detail.RIM_T,
	Pitch = 0.2,
	Lift = 0.3,
	Drop = 0.3,
	TopTolerance = 0.03,
	-- the table's border band sits this far under the field (Furniture.wellTop: TopBorder tops out 2 INLAY_STEP under
	-- TopField); a 2-top's field is too narrow past the grill for the centre without it
	TopStep = 2 * Kit.Detail.INLAY_STEP,
	Level = 0.9, -- a face counts as the top when its normal's up part is at least this (about 25 degrees off level)
	Rays = 8,
	-- the centre: Banchan dishes at a table; at the communal trench TrenchBanchan dishes for every TrenchStools stools
	-- (decision 43: "banchan every few stools"; the user, brief 22 item 15: 3 for 2)
	Banchan = 6,
	-- a table of at most SmallSeats seats takes SmallBanchan (the user, brief 22 item 21: a 2-top's top fits 3 standard
	-- dishes beside the tool tray and the basket)
	SmallSeats = 2,
	SmallBanchan = 3,
	TrenchBanchan = 3,
	TrenchStools = 2,
	BanchanItem = Kit.Food.Table.KitchenClass.Banchan, -- the FoodItem of the setting's dishes (an NPC refill's item)
	-- a place round its plate, seen by the diner: the utensils on the right lying toward the grill, the glass on the
	-- left toward the grill, the dipping dish on the left toward the diner (Fore: how far toward the grill or the diner,
	-- a share of the plate's radius); a piece that will not fit there tries the other side
	Fore = 0.5,
	Pieces = {
		-- Korean flat stainless chopsticks: a grip and a tapered tip each, a fine band near the top
		Chopsticks = {
			L = 0.95,
			GripW = 0.045,
			TipW = 0.025,
			T = 0.018,
			GripShare = 0.42,
			Gap = 0.025,
			BandAt = 0.06,
			BandL = 0.03,
		},
		-- the ceramic utensil rest under the eating ends (Under: its place from their tips, a share of their length): a
		-- bar with a raised end each side
		Rest = { L = 0.3, W = 0.07, H = 0.03, EndL = 0.05, EndH = 0.02, Under = 0.2 },
		-- the dipping dish: two round wells joined, sesame oil with salt in one, a mound of ssamjang in the other
		Dish = {
			R = 0.13,
			H = 0.05,
			FloorT = 0.015,
			Bridge = 0.12,
			OilR = 0.1,
			OilT = 0.008,
			SaltR = 0.012,
			Salt = 4,
			MoundR = { 0.085, 0.055 },
			MoundT = 0.022,
			Seeds = 3,
			SeedL = 0.022,
			SeedW = 0.012,
		},
		-- the scissors' rest: a walnut tray with a raised stainless lip, the scissors on it (decor: the seated SCISSORS
		-- are each diner's own Tool, brief 74 item 35)
		ToolRest = { L = 1.15, W = 0.5, T = 0.03, Lip = 0.02, LipW = 0.025 },
		Scissors = {
			L = 0.7,
			BladeW = 0.05,
			TipW = 0.02,
			T = 0.015,
			BladeShare = 0.55,
			Open = 10,
			PivotR = 0.02,
			LoopR = 0.07,
			LoopT = 0.018,
			LoopN = 6,
		},
		-- the lettuce basket (ssam): a rattan bowl of slats and a rim, lettuce and perilla leaves standing in it, sliced
		-- garlic and green chilli on top
		Basket = {
			R = Kit.Detail.BASKET_R,
			H = 0.18,
			BaseT = 0.025,
			SlatN = 12,
			SlatT = 0.025,
			RimH = 0.03,
			RimT = 0.035,
			Lettuce = 6,
			Perilla = 3,
			LeafL = 0.32,
			LeafW = 0.3,
			LeafT = 0.012,
			LeafTilt = 36,
			Garlic = 3,
			GarlicR = 0.03,
			GarlicT = 0.01,
			Chilli = 2,
			ChilliL = 0.14,
			ChilliR = 0.015,
		},
	},
	Finish = {
		Stainless = Kit.Palette.Stainless,
		Ceramic = Kit.Palette.Ceramic,
		Band = { Base = Kit.Palette.Stainless, Toward = Kit.Palette.Hood, Mix = 0.35 }, -- the chopsticks' fine band
		Handle = Kit.Palette.Hood, -- the scissors' loops
		Tray = Kit.Palette.Walnut, -- the tool rest's board: dark under the stainless tools
		Oil = {
			Base = Kit.Palette.Brass,
			Toward = Kit.Palette.Oak,
			Mix = 0.4,
			Material = Kit.Palette.Ceramic[1],
			Transparency = 0.15,
			Reflectance = 0.2,
		}, -- sesame oil: Brass's gold toward Oak, a glossy film
		Salt = Kit.Palette.Ceramic,
		Ssamjang = { Base = Kit.Palette.Kimchi, Toward = Kit.Palette.Hood, Mix = 0.55 }, -- a deep red-brown paste
		Seed = { Base = Kit.Palette.Ceramic, Toward = Kit.Palette.Oak, Mix = 0.5 }, -- toasted sesame
		Rattan = { Base = Kit.Palette.Oak, Toward = Kit.Palette.Brass, Mix = 0.25 },
		Lettuce = { Base = Kit.Palette.Greens, Toward = Kit.Palette.Ceramic, Mix = 0.3 },
		Perilla = { Base = Kit.Palette.Greens, Toward = Kit.Palette.Hood, Mix = 0.35 },
		Garlic = { Base = Kit.Palette.Ceramic, Toward = Kit.Palette.Oak, Mix = 0.2 },
		Chilli = { Base = Kit.Palette.Greens, Toward = Kit.Palette.Hood, Mix = 0.15 },
	},
	-- flair (6c): the slots a player's set may fill at their place, in the order a place lays them
	Slots = { "Chopsticks", "Cup", "Plate" },
	-- the simple recipes far off (brief 22 item 22; SettingRecipes): one part a piece in these finishes (the utensils
	-- none)
	Simple = {
		Dish = Kit.Palette.Ceramic,
		ToolRest = Kit.Palette.Walnut,
		Basket = Kit.Palette.Greens,
	},
}
-- ---- 6b3-F content and devices (brief 31; brief 22 items 43, 44 and 48): the new food models' sizes and finishes
-- (FoodDishes, FoodSides, FoodDrinks, FoodDevices), the plated dishes, their far looks, the grill sides' laying and the
-- tablet's screen words. Additive only: new keys in Kit.Food.Models, Kit.Food.Detail.Simple and Kit.Food.Table, and the
-- new Kit.Food.Tablet, none read by a Build constructor.
do
	local Mo, P, Dt, Det = Kit.Food.Models, Kit.Palette, Kit.Detail, Kit.Food.Detail
	local SF = Kit.Food.Setting.Finish
	-- finishes (Kit.Food.Models.Finish's form: a Palette entry or a composition)
	-- the water bottle and the scrap dish: the setting's stainless
	Mo.Finish.Steel = P.Stainless
	-- the bottle's cap and bands: a darker steel
	Mo.Finish.SteelCap = { Base = P.Stainless, Toward = P.Hood, Mix = 0.45 }
	-- the water inside the steel, unseen: it carries the bottle's Fill (setFill, ReplaceWater)
	Mo.Finish.Water = { Base = P.Glass, Toward = P.Ceramic, Mix = 0.3, Material = P.Ceramic[1] }
	-- somaek (item 43): a pale straw, Lager lifted toward Crystal, paler than Beer
	Mo.Finish.Somaek = { Base = P.Lager, Toward = P.Crystal, Mix = 0.6, Material = P.Ceramic[1] }
	Mo.Finish.Garlic = SF.Garlic -- sliced garlic: the lettuce basket's
	Mo.Finish.Lettuce = SF.Lettuce -- a lettuce leaf: the basket's
	Mo.Finish.LettuceRib = { Base = P.Greens, Toward = P.Ceramic, Mix = 0.65 } -- its pale rib and stem
	Mo.Finish.Mushroom = { Base = P.Ceramic, Toward = P.Oak, Mix = 0.3 } -- a king oyster slice's cream flesh
	Mo.Finish.MushroomCap = { Base = P.Bark, Toward = P.Oak, Mix = 0.4 } -- its brown cap end
	Mo.Finish.MushroomScore = { Base = P.Ceramic, Toward = P.Bark, Mix = 0.35 } -- the cross-hatch scored into its face
	Mo.Finish.WrapFill = { Base = P.BeefDone, Toward = P.Hood, Mix = 0.2 } -- a wrap's open end: grilled meat

	-- the steel water bottle (item 43: one on every table, poured like any bottle): a slim brushed-steel bottle a little
	-- shorter than the soju bottle, a short shoulder and neck, a darker cap and two thin bands
	local waterR = Dt.BOTTLE_R * 0.85 -- a body a little wider than the soju bottle's
	Mo.WaterBottle = {
		R = waterR,
		H = (Dt.BOTTLE_H + Dt.NECK_H) * 0.9, -- a tenth lower than the soju bottle
		BodyShare = 0.74, -- the body, base to the shoulder, as a fraction of H
		ShoulderShare = 0.1, -- the shoulder, as a fraction of H
		ShoulderSteps = 5, -- the shoulder's stacked discs
		NeckR = 0.5, -- the neck's radius, a fraction of R: a wide pouring mouth
		CapH = 0.06, -- the cap's height
		CapR = 0.12, -- how far wider than the neck the cap is (a fraction)
		BaseT = 0.02, -- the floor under the water
		Wall = 0.012, -- the water is this much smaller in radius than the body
		Fill = 0.92, -- full: the water's height as a fraction of the body above the base
		Bands = { 0.12, 0.62 }, -- two thin darker bands: their heights, fractions of H
		BandH = 0.014, -- a band's height
		BandProud = 0.004, -- how far a band stands proud of the body
	}
	-- the scrap dish (item 43: burnt pieces and lettuce stems): a small low stainless bowl, a banchan dish's shape
	Mo.ScrapDish = {
		R = Dt.BANCHAN_R * 0.8, -- smaller than a banchan dish
		H = Dt.BANCHAN_H * 0.7, -- and lower
		FootR = 0.55, -- the foot ring, a fraction of R
		FootH = 0.02,
		FloorT = 0.02,
		WallN = 14, -- chord blocks round the wall
		WallT = 0.025,
		Lip = { T = 0.04, H = 0.015 }, -- the rolled lip: its thickness and height
	}
	-- sliced garlic (a GRILL item, a banchan dish of it): thin pale rounds. R a slice's radius, T its thickness, H how
	-- high one stands, Tilt the degrees it tips, Size its scale range; Core its paler core's radius (a fraction) and
	-- CoreStep the core's tone step
	Mo.Pieces.garlic = { R = 0.03, T = 0.01, H = 0.014, Tilt = 20, Size = { 0.75, 1.2 }, Core = 0.45, CoreStep = -18 }
	Mo.Pile.Counts.garlic = { Mound = 14, Layer = 10, Little = 4 }
	-- a plated dish's round pieces (pancake, hotteok, a dome): as garlic's, larger
	Mo.Pieces.round = { R = 0.06, T = 0.025, H = 0.03, Tilt = 14, Size = { 0.8, 1.2 }, Core = 0.6, CoreStep = 10 }
	Mo.Pile.Counts.round = { Mound = 5, Layer = 4, Little = 2 }
	-- a plated dish's noodles: a bean sprout's strand (its sizes as sprout's), thinner, longer and more bent, in the
	-- dish's own food (OwnFood) and with no head
	Mo.Pieces.noodle = {
		L = 0.3,
		R = 0.008,
		H = 0.03,
		Lift = 10,
		Size = { 0.8, 1.2 },
		Split = 0.5,
		Bend = { 25, 50 },
		OwnFood = true,
	}
	Mo.Pile.Counts.noodle = { Mound = 10, Layer = 8, Little = 4 }
	-- the king oyster mushroom plate (a GRILL item, 6 slices): slices cut lengthwise, a brown cap at one end, on the grey
	-- stone plate in StonePlate's margins and gaps
	Mo.Mushroom = {
		L = 0.3, -- a slice's length
		W = 0.11, -- its width
		T = 0.03, -- its thickness
		CapL = 0.07, -- the cap end's length
		CapW = 1.2, -- the cap's width, a fraction of the slice's
		CapT = 1.1, -- the cap's thickness, a fraction of the slice's
		Scores = 3, -- the scored crosses on its face
		ScoreW = 0.006, -- a score's width
		ScoreT = 0.003, -- its depth
		ScoreYaw = 40, -- the degrees each score of a cross turns off the slice's line
		ScoreSpan = 0.8, -- the share of the slice's width a score spans
		Count = 6, -- slices on a plate
		Cols = 3, -- in rows of this many
	}
	-- a lettuce leaf (item 43: from the basket onto a plate, then folded into a wrap): a ruffled blade of overlapping
	-- lobes with a pale rib; folded, a roll with the meat showing at one end
	Mo.Leaf = {
		L = 0.34, -- the blade's length
		W = 0.28, -- its width
		T = 0.01, -- its thickness
		Lobes = 3, -- side lobes each side
		LobeTurn = 28, -- the degrees they fan out
		LobeShare = 0.7, -- their share of the blade
		Ruffle = 8, -- the degrees each tips at most
		LobeSpan = 0.8, -- the lobes spread over this share of L
		LobeLength = 1.6, -- each this many times its share long, so neighbours overlap
		RibW = 0.025, -- the rib's width
		RibT = 0.006, -- its thickness
		StemL = 0.06, -- the stem past the blade
		Jitter = 10, -- each lobe's or roll blade's tone varies by up to this many steps
		Wrap = { L = 0.2, R = 0.055, Sides = 6, Fill = 0.75 }, -- folded: the roll's length, radius, sides, fill radius
	}
	-- the tablet's brass stand (item 44: where there's no grill table): a round foot, a short post and a top plate the
	-- tablet's own foot stands on
	local tf = Mo.Tablet.Foot
	Mo.TabletStand = {
		BaseR = 0.2, -- the round foot's radius
		BaseT = 0.02, -- its thickness
		PostR = 0.03, -- the post's radius
		PostH = 0.16, -- its height
		TopW = tf.W + 0.06, -- the top plate: a rim round the tablet's foot
		TopD = tf.D + 0.06,
		TopT = 0.02,
	}
	-- a plated dish (item 48: a Plate or Dessert item laid as a Plate entry): the house plate with the item's food piled
	-- on its well (FoodDishes.pile), by the menu item's key (Kit.Food.Detail.Attr.FoodItem); a morsel or spoonful of any
	-- item (FoodSides.morsel: on a utensil or laid on a plate) is one piece of the same look; an item not listed takes
	-- Default. Food: its finish; Kind: its pieces (Kit.Food.Models.Pieces). Each look is for the user to judge
	Mo.Plated = {
		Default = { Food = { Base = P.Ceramic, Toward = P.Oak, Mix = 0.5 }, Kind = "cube" },
		MidnightNaengmyeon = { Food = { Base = P.Hood, Toward = P.Bark, Mix = 0.5 }, Kind = "noodle" }, -- buckwheat
		Japchae = { Food = { Base = P.Bark, Toward = P.Brass, Mix = 0.35 }, Kind = "noodle" }, -- glass noodles in soy
		KimchiFriedRice = { Food = { Base = P.Kimchi, Toward = P.Brass, Mix = 0.3 }, Kind = "cube" },
		HaemulPajeon = { Food = { Base = P.Brass, Toward = P.Greens, Mix = 0.25 }, Kind = "round" }, -- pancake pieces
		SteamedRice = { Food = P.Ceramic, Kind = "cube" },
		StageCornDogs = { Food = { Base = P.Brass, Toward = P.Bark, Mix = 0.3 }, Kind = "cube" },
		BlackSesameMoon = { Food = { Base = P.Hood, Toward = P.Ceramic, Mix = 0.2 }, Kind = "round" },
		CloudlineBingsu = { Food = { Base = P.Ceramic, Toward = P.Oak, Mix = 0.15 }, Kind = "cube" }, -- shaved milk ice
		Hotteok = { Food = { Base = P.Brass, Toward = P.Bark, Mix = 0.45 }, Kind = "round" },
		BlackoutChocolate = { Food = { Base = P.Bark, Toward = P.Hood, Mix = 0.5 }, Kind = "round" },
		PineCloudTeaSet = { Food = { Base = P.Oak, Toward = P.Bark, Mix = 0.4 }, Kind = "round" }, -- yakgwa
		-- the stews (a spoonful carried or laid, brief 37 answer 145): the pot's own stew, chunks of tofu and potato in it
		DoenjangJjigae = { Food = Kit.Finish.Stew, Kind = "cube" },
		KimchiJjigae = { Food = Kit.Finish.Stew, Kind = "cube" },
		GyeranJjim = { Food = { Base = P.Ceramic, Toward = P.Brass, Mix = 0.5 }, Kind = "round" }, -- soft steamed egg
	}
	-- the far looks (TableDetail's simple recipes)
	local scrap = Mo.ScrapDish
	Det.Simple.WaterBottle = { R = waterR, H = Mo.WaterBottle.H, Finish = Mo.Finish.Steel }
	Det.Simple.ScrapDish = { R = scrap.R + scrap.Lip.T - scrap.WallT, H = scrap.H, Finish = Mo.Finish.Steel }
	Det.Simple.GarlicDish = Det.Simple.Banchan
	Det.Simple.MushroomPlate = Det.Simple.MeatPlate
	-- the grill sides (6b3-C's Grill v2 classes, by MenuData's `grill` field): what a delivered side lays, as the
	-- recipe (FoodRecipes) of its dish
	Kit.Food.Table.SideRecipe = { Garlic = "GarlicDish", Mushroom = "MushroomPlate" }
	-- the tablet's screen (item 44, brief 36 panel 12; ReplicatedStorage.DalbitFood.TabletScreen, TabletLayout,
	-- TabletDraw): inside a brass frame, the header row (the house wordmark, TABLE n), then the glyph beside the menu
	-- prompt (the meat glyph, the lit MENU button, TAP TO ORDER), an order on its way (the cloche, ORDER ON ITS WAY, the
	-- order's line) or the thank-you (THANK YOU over the figure 0 WON). In-world type: Kit.Display.LabelFont, the
	-- spacing system's px on the screen
	local Dp = Kit.Display
	Kit.Food.Tablet = {
		TableFormat = Kit.Food.Menu.TableFormat, -- string.format with the table's number: TABLE 12
		Menu = Kit.Food.Menu.Title, -- MENU, the lit button
		OnItsWay = Kit.Food.Menu.TabletOnItsWay, -- the menu's word for the tablet's on-its-way screen (its one owner)
		ThankYou = Kit.Food.Menu.CheckThanks, -- THANK YOU
		Total = Kit.Food.Menu.CheckTotal, -- the figure under THANK YOU
		Wordmark = Kit.Venues.Title, -- the header row's left: the house's wordmark
		TapToOrder = "TAP TO ORDER", -- the quiet line under MENU
		GuiName = "TabletScreen", -- the client's SurfaceGui on the tablet's Screen part
		-- design px on the screen (TabletLayout's sizes; brief 36 answer 18: laid out across the landscape screen): the
		-- brass frame (FrameColor, RingWidth thick, FrameRadius round) FrameInset in from the screen's edge, the content
		-- FramePadding inside it, the gap between the screen's parts
		FrameColor = Kit.Food.Place.FrameColor,
		FrameInset = Dp.RowGap,
		FrameRadius = 22, -- the spec's tablet bezel radius
		FramePadding = 3 * Dp.Unit,
		Gap = 3 * Dp.Unit,
		-- the figure under THANK YOU, px: under the HUD's big figure, so 0 WON clears the screen's edge (the spec)
		FigureSize = 48,
		FigureHeight = 12 * Dp.Unit, -- its row
		MessageHeight = 6 * Dp.Unit, -- a MessageTextSize row: ORDER ON ITS WAY, THANK YOU
	}
	assert(Mo.TabletNote.Lines >= 2, "Kit.Food.Tablet: TABLE n over MENU needs two of the note's lines")
	local pageRows = Kit.Food.Eat.Summary.PageRows
	assert(
		pageRows * Dp.LabelHeight + (pageRows - 1) * Dp.RowGap <= Kit.Food.Tablet.FigureHeight,
		"Kit.Food.Eat.Summary: a summary page is taller than the figure's row on the tablet"
	)
end
-- 6b3-F's brown bottle and spill (brief 22 item 43; FoodDrinks.brownBottle and FoodSides.spill, FoodRecipes' BrownBottle
-- and Spill), and what a drink order lays by its menu item. Additive: new keys in Kit.Food.Models, Kit.Food.Detail.Simple
-- and Kit.Food.Table, none read by a Build constructor.
do
	local Mo, P, Dt, Det = Kit.Food.Models, Kit.Palette, Kit.Detail, Kit.Food.Detail
	-- the brown bottle's crown cap: brass gone toward steel, a pressed metal cap
	Mo.Finish.CrownCap = { Base = P.Brass, Toward = P.Stainless, Mix = 0.35 }
	-- the brown bottle (item 43: "a beer order brings beer glasses with the bottle"): a brown glass bottle a little taller
	-- and wider than the soju bottle, a short round shoulder into a long neck, a crimped crown cap, a cream body label
	-- banded in brass, a brass foil band round the neck, and the soju bottle's condensation (Kit.Food.Models.Bead)
	local brownR = Dt.BOTTLE_R * 0.8 -- a little wider than the soju bottle's body
	Mo.BrownBottle = {
		R = brownR,
		H = (Dt.BOTTLE_H + Dt.NECK_H) * 1.08, -- a little taller than the soju bottle
		NeckR = 0.36, -- the neck's radius, a fraction of R: a long thin neck
		BodyShare = 0.55, -- the body, base to the shoulder, as a fraction of H
		ShoulderShare = 0.14, -- the shoulder, as a fraction of H: shorter and rounder than the soju bottle's
		ShoulderSteps = 10, -- the shoulder's stacked discs on an S curve
		NeckSteps = 3, -- the neck narrows from its foot in this many discs
		NeckFlare = 0.2, -- the neck's foot is this much wider than its top (a fraction)
		BaseT = 0.025, -- the thick glass base
		BaseTransparency = 0.1, -- the base is denser than the wall
		LipR = 0.012, -- the bead under the cap: radius beyond the neck
		LipH = 0.016, -- and its height
		CapH = 0.024, -- the crown cap's height
		CapR = 0.22, -- how far wider than the neck the cap is (a fraction)
		Crimps = 21, -- the crown cap's crimped skirt: a real crown has 21 flutes
		CrimpT = 0.006, -- a flute's thickness out from the cap
		CrimpH = 0.7, -- a flute's height, a fraction of the cap's, from its foot
		Wall = 0.015, -- the beer is this much smaller in radius than the body
		Fill = 0.92, -- full: the beer's height as a fraction of the body above the base
		LabelFrom = 0.14, -- the body label's span, fractions of H (it ends under the body's top, BodyShare)
		LabelTo = 0.44,
		LabelProud = 0.004, -- the label stands this much proud of the glass
		BandH = 0.016, -- the brass band at the label's top and bottom
		TextW = 0.06, -- the name strip on the label's front and back: width, height, thickness
		TextH = 0.1,
		TextT = 0.003,
		NeckFrom = 0.8, -- the neck's foil band: its span, fractions of H
		NeckTo = 0.86,
		NeckProud = 0.003, -- the foil stands this much proud of the neck
	}
	-- a spill (item 43: a pour held past full; the WipeSpill job's taker wipes it): a thin irregular puddle of a few
	-- overlapping blobs round the glass's foot, wet and see-through
	Mo.Finish.Spill = {
		Base = P.Glass,
		Toward = P.Ceramic,
		Mix = 0.2,
		Material = P.Ceramic[1],
		Transparency = 0.45,
		Reflectance = 0.25, -- the wet sheen
	}
	Mo.Spill = {
		R = 0.2, -- the puddle's reach from its centre
		T = 0.004, -- a blob's thickness
		Blobs = 6, -- the overlapping blobs that make its outline irregular
		BlobR = { 0.3, 0.55 }, -- a blob's radius range, fractions of R
		Spread = 0.5, -- a blob's centre lies within this fraction of R of the puddle's centre
		Drops = 4, -- loose drops beyond the puddle
		DropR = { 0.012, 0.025 }, -- a drop's radius range
		DropOut = { 1.05, 1.35 }, -- a drop's distance out, fractions of R
	}
	-- the far looks (TableDetail's simple recipes); a spill has none
	Det.Simple.BrownBottle = { R = brownR, H = Mo.BrownBottle.H, Finish = P.BrownGlass }
	-- what a drink order lays (FoodRules.layPieces), by its menu item: the bottle's and the glasses' recipes. An item not
	-- named here lays the soju bottle and shot glasses (Default)
	Kit.Food.Table.DrinkLay = {
		Default = { Bottle = "SojuBottle", Glass = "SojuGlass" },
		Beer = { Bottle = "BrownBottle", Glass = "BeerGlass" },
		-- Bottles lays several bottles (each by GlassesPerBottle, as Bottle): somaek is a beer and a soju bottle with beer glasses.
		-- BottleItems names the menu item a bottle of that recipe pours where it is not the ordered item (MenuData's ids): the
		-- brown bottle pours beer and the soju bottle soju, and the glasses are served as the order (somaek); PourRules.mix
		-- makes somaek of the two in a beer glass
		Somaek = {
			Bottles = { "BrownBottle", "SojuBottle" },
			BottleItems = { BrownBottle = "Beer", SojuBottle = "Soju" },
			Glass = "BeerGlass",
		},
	}
end
-- brief 72 item 18, a vessel per drink (FoodDrinks' constructors, FoodRecipes' recipes, FoodRules.layPieces by DrinkLay).
-- Additive: new keys in Kit.Food.Models, Kit.Food.Detail.Simple, Kit.Food.Table, Kit.Food.Eat.Sips and Kit.Food.Pour, none
-- read by a Build constructor. Every colour is a composition of existing Palette swatches (no new swatch). Sizes are in
-- the soju bottle's and beer glass's scale; no vessel is taller than the brown bottle (the tray's clearance).
do
	local Mo, P, Det, T = Kit.Food.Models, Kit.Palette, Kit.Food.Detail, Kit.Food.Table
	-- the recipe (and model) names of the new vessels, the one definition
	local Vessel = {
		BrassKettle = "BrassKettle",
		BrassBowl = "BrassBowl",
		Teapot = "Teapot",
		TeaCup = "TeaCup",
		HighballGlass = "HighballGlass",
		Coupe = "Coupe",
		StemGlass = "StemGlass",
		TallGlass = "TallGlass",
		RocksGlass = "RocksGlass",
	}
	T.Vessel = table.freeze(Vessel)
	local plain = P.Ceramic[1] -- the liquids and the opaque ware are smooth, as Beer and SojuLiquid are
	-- a liquid's finish by the menu item it holds (MenuData's item ids); a vessel's own Liquid.Finish names the one it holds
	-- when no item is given. Opaque: a transparent part vanishes behind Glass
	Mo.Finish.Makgeolli = { Base = P.Ceramic, Toward = P.Oak, Mix = 0.2, Material = plain } -- milky rice wine
	Mo.Finish.BarleyTea = { Base = P.BrownGlass, Toward = P.Bark, Mix = 0.45, Material = plain, Transparency = 0 }
	Mo.Finish.FullMoon = { Base = P.Brass, Toward = P.Ceramic, Mix = 0.4, Material = plain } -- yuja and honey: pale gold
	Mo.Finish.Eclipse = { Base = P.UvViolet, Toward = P.Hood, Mix = 0.7, Material = plain } -- black soju, violet citrus
	Mo.Finish.Halo = { Base = P.Pork, Toward = P.Ceramic, Mix = 0.35, Material = plain } -- omija and pear: pale rose
	Mo.Finish.Moonwater = { Base = P.BlueLed, Toward = P.UvViolet, Mix = 0.6, Material = plain } -- blue to violet
	Mo.Finish.UmbraOldFashioned = { Base = P.Ember, Toward = P.Greens, Mix = 0.35, Material = plain } -- bourbon: deep amber, darker and richer than Beer
	Mo.Finish.OxbloodNegroni = { Base = P.Oxblood, Toward = P.Kimchi, Mix = 0.1, Material = plain } -- negroni: deep red, Oxblood with a trace of Kimchi
	Mo.Finish.WalnutSmoke = { Base = P.Walnut, Toward = P.Brass, Mix = 0, Material = plain } -- smoked walnut: Walnut's brown
	Mo.Finish.Gramophone = { Base = P.Oak, Toward = P.Walnut, Mix = 0.45, Material = plain } -- rum, sesame, cream
	Mo.Finish.BlueHour = { Base = P.BlueLed, Toward = P.Ceramic, Mix = 0.45, Material = plain } -- butterfly pea
	Mo.Finish.LightstickSoda = { Base = P.Beef, Toward = P.Pork, Mix = 0.55, Material = plain } -- grapefruit
	Mo.Finish.Ice = { Base = P.Glass, Toward = P.Ceramic, Mix = 0.6, Transparency = 0.35 } -- cloudy ice, see-through
	Mo.Finish.TeaCeramic = P.Celadon -- the teapot and its cups (small ceramics)
	Mo.Finish.GlowStick = P.LaserRed -- the LIGHTSTICK SODA's stirrer (the Palette's one exception outside ECLIPSE)

	-- ---- the straight glasses (a thick base, a hollow wall in tiers, the drink and its ice standing in it): the rim ring
	-- as the beer glass's. Fill is the drink's height over the room above the base; Gap keeps the drink off the wall.
	-- Ice cubes { x, y, z over the base, edge, yaw }: the top one stands out of the drink; Crescent is one standing arc of
	-- ice (R its radius, Half its half angle in degrees, Steps, T radial thickness, W width across, Z its lowest point over
	-- the base); Stick is the glow stick standing in the glass of the item Item (R its radius, Lean its x offset at the
	-- rim, Z its foot over the base, Over how far it stands above the rim)
	Mo.Highball = {
		R = 0.125,
		H = 0.5,
		BaseT = 0.05,
		BaseTransparency = 0.45,
		Wall = 0.014,
		Gap = 0.004,
		Taper = { 0.93, 1 },
		LipN = 12,
		LipR = 0.006,
		LipT = 0.014,
		LipH = 0.014,
		Fill = 0.72,
		Liquid = { Finish = "FullMoon" },
		Ice = { { 0.02, 0.01, 0.02, 0.1, 15 }, { -0.03, -0.01, 0.13, 0.1, 40 }, { 0.0, 0.03, 0.26, 0.1, 5 } },
	}
	Mo.Tall = {
		R = 0.105,
		H = 0.62,
		BaseT = 0.05,
		BaseTransparency = 0.45,
		Wall = 0.012,
		Gap = 0.004,
		Taper = { 0.94, 1 },
		LipN = 12,
		LipR = 0.005,
		LipT = 0.012,
		LipH = 0.014,
		Fill = 0.8,
		Liquid = { Finish = "Moonwater" },
		Crescent = { R = 0.078, Half = 100, Steps = 7, T = 0.03, W = 0.035, Z = 0.4 },
		Stick = { Item = "LightstickSoda", R = 0.009, Lean = 0.05, Z = 0.02, Over = 0.1 },
	}
	Mo.Rocks = {
		R = 0.17,
		H = 0.27,
		BaseT = 0.08,
		BaseTransparency = 0.45,
		Wall = 0.02,
		Gap = 0.004,
		Taper = { 0.92, 1 },
		LipN = 14,
		LipR = 0.008,
		LipT = 0.02,
		LipH = 0.016,
		Fill = 0.7,
		Liquid = { Finish = "UmbraOldFashioned" },
		Ice = { { 0.0, 0.0, 0.03, 0.15, 20 } },
	}
	-- ---- the stemmed glasses: a foot, a stem and a bowl of Steps stacked slices following a curve (radius share
	-- Base + (1 - Base) * (1 - (1 - t) ^ Curve) ^ (1 / Curve) of R, t the slice's height share), the top Open slices a hollow
	-- wall and the lower ones solid glass. The drink is one cylinder of Liquid.R (of R), standing on the first slice wide
	-- enough to hold it (the lens of glass under it is solid), up to Liquid.Top (of the bowl's height). Floor is a solid
	-- disc under an opaque bowl
	Mo.Coupe = {
		R = 0.19,
		Foot = { R = 0.11, T = 0.02 },
		Stem = { R = 0.018, H = 0.2 },
		Wall = 0.012,
		Gap = 0.004,
		Bowl = { H = 0.19, Steps = 8, Open = 2, Curve = 2, Base = 0, Floor = 0 },
		LipN = 14,
		LipR = 0.006,
		LipT = 0.012,
		LipH = 0.012,
		FootTransparency = 0.45,
		Liquid = { Finish = "Eclipse", R = 0.78, Top = 0.86 },
	}
	Mo.Stem = {
		R = 0.13,
		Foot = { R = 0.1, T = 0.02 },
		Stem = { R = 0.015, H = 0.22 },
		Wall = 0.012,
		Gap = 0.004,
		Bowl = { H = 0.26, Steps = 8, Open = 2, Curve = 2.6, Base = 0, Floor = 0 },
		LipN = 12,
		LipR = 0.005,
		LipT = 0.01,
		LipH = 0.012,
		FootTransparency = 0.45,
		Liquid = { Finish = "Halo", R = 0.75, Top = 0.82 },
	}
	-- ---- the makgeolli bowl and the tea cup: opaque, a foot, a solid floor and a hollow wall flaring from Base of R
	Mo.Bowl = {
		R = 0.22,
		Foot = { R = 0.1, T = 0.02 },
		Stem = { R = 0, H = 0 },
		Wall = 0.016,
		Gap = 0.004,
		Bowl = { H = 0.12, Steps = 4, Open = 4, Curve = 2, Base = 0.55, Floor = 0.025 },
		LipN = 14,
		LipR = 0.008,
		LipT = 0.016,
		LipH = 0.014,
		FootTransparency = 0,
		Liquid = { Finish = "Makgeolli", R = 0.62, Top = 0.85 },
	}
	Mo.Cup = {
		R = 0.13,
		Foot = { R = 0.075, T = 0.015 },
		Stem = { R = 0, H = 0 },
		Wall = 0.014,
		Gap = 0.004,
		Bowl = { H = 0.2, Steps = 4, Open = 4, Curve = 1.5, Base = 0.7, Floor = 0.02 },
		LipN = 12,
		LipR = 0.005,
		LipT = 0.014,
		LipH = 0.012,
		FootTransparency = 0,
		Liquid = { Finish = "BarleyTea", R = 0.66, Top = 0.85 },
	}
	-- ---- the pourers (a solid body of stacked slices, so the drink inside is unseen): Profile the slices' radius shares of
	-- R from the foot up over BodyH; the lid, its knob, the spout (a strut from inside the belly to its tip: x out, z up),
	-- and the handle: the kettle's a bail arc over the top (Rise how far above its lugs, which stand Lug proud of the belly
	-- at height Z), the teapot's a loop
	-- on the far side (Out its reach, Z0 and Z1 where it joins the belly). Fill is the drink's height over BodyH
	Mo.Kettle = {
		R = 0.28,
		BodyH = 0.4,
		Wall = 0.02,
		Fill = 0.8,
		FootT = 0.02,
		FootR = 0.6,
		Profile = { 0.62, 0.84, 0.96, 1, 0.97, 0.88, 0.74, 0.6, 0.5, 0.46 },
		Lid = { R = 0.15, T = 0.025, Dome = { R = 0.09, T = 0.03 }, Knob = 0.028 },
		Spout = { In = 0.2, Z0 = 0.1, Out = 0.46, Z1 = 0.34, R = 0.03 },
		Handle = { Rise = 0.22, Z = 0.3, Steps = 8, Rod = 0.013, Lug = 0.02 },
		Liquid = { Finish = "Makgeolli" },
	}
	Mo.Teapot = {
		R = 0.24,
		BodyH = 0.3,
		Wall = 0.018,
		Fill = 0.8,
		FootT = 0.02,
		FootR = 0.55,
		Profile = { 0.58, 0.8, 0.94, 1, 0.97, 0.88, 0.74, 0.6 },
		Lid = { R = 0.13, T = 0.02, Dome = { R = 0.08, T = 0.025 }, Knob = 0.025 },
		Spout = { In = 0.17, Z0 = 0.07, Out = 0.4, Z1 = 0.25, R = 0.026 },
		Handle = { In = 0.19, Out = 0.36, Z0 = 0.09, Z1 = 0.27, Steps = 7, Rod = 0.016 },
		Liquid = { Finish = "BarleyTea" },
	}

	-- the far looks
	Det.Simple[Vessel.HighballGlass] = { R = Mo.Highball.R, H = Mo.Highball.H, Finish = Mo.Finish.Glass }
	Det.Simple[Vessel.TallGlass] = { R = Mo.Tall.R, H = Mo.Tall.H, Finish = Mo.Finish.Glass }
	Det.Simple[Vessel.RocksGlass] = { R = Mo.Rocks.R, H = Mo.Rocks.H, Finish = Mo.Finish.Glass }
	-- a stemmed vessel's whole height: foot, stem, floor and bowl
	local coupeH = Mo.Coupe.Foot.T + Mo.Coupe.Stem.H + Mo.Coupe.Bowl.Floor + Mo.Coupe.Bowl.H
	local stemH = Mo.Stem.Foot.T + Mo.Stem.Stem.H + Mo.Stem.Bowl.Floor + Mo.Stem.Bowl.H
	local bowlH = Mo.Bowl.Foot.T + Mo.Bowl.Stem.H + Mo.Bowl.Bowl.Floor + Mo.Bowl.Bowl.H
	local cupH = Mo.Cup.Foot.T + Mo.Cup.Stem.H + Mo.Cup.Bowl.Floor + Mo.Cup.Bowl.H
	Det.Simple[Vessel.Coupe] = { R = Mo.Coupe.R, H = coupeH, Finish = Mo.Finish.Glass }
	Det.Simple[Vessel.StemGlass] = { R = Mo.Stem.R, H = stemH, Finish = Mo.Finish.Glass }
	Det.Simple[Vessel.BrassBowl] = { R = Mo.Bowl.R, H = bowlH, Finish = Mo.Finish.Brass }
	Det.Simple[Vessel.TeaCup] = { R = Mo.Cup.R, H = cupH, Finish = Mo.Finish.TeaCeramic }
	Det.Simple[Vessel.BrassKettle] =
		{ R = Mo.Kettle.R, H = Mo.Kettle.FootT + Mo.Kettle.BodyH + Mo.Kettle.Lid.T, Finish = Mo.Finish.Brass }
	Det.Simple[Vessel.Teapot] =
		{ R = Mo.Teapot.R, H = Mo.Teapot.FootT + Mo.Teapot.BodyH, Finish = Mo.Finish.TeaCeramic }

	-- what each of these drinks lays: the kettle and the teapot pour into bowls and cups (a bottle for every
	-- GlassesPerBottle, as the soju bottle); the rest come poured, one glass each, with no bottle
	local lay = T.DrinkLay
	lay.Makgeolli = { Bottle = Vessel.BrassKettle, Glass = Vessel.BrassBowl }
	lay.BarleyTea = { Bottle = Vessel.Teapot, Glass = Vessel.TeaCup }
	lay.FullMoon = { Glass = Vessel.HighballGlass }
	lay.BlueHour = { Glass = Vessel.HighballGlass }
	lay.Eclipse = { Glass = Vessel.Coupe }
	lay.Gramophone = { Glass = Vessel.Coupe }
	lay.Halo = { Glass = Vessel.StemGlass }
	lay.Moonwater = { Glass = Vessel.TallGlass }
	lay.LightstickSoda = { Glass = Vessel.TallGlass }
	lay.UmbraOldFashioned = { Glass = Vessel.RocksGlass }
	lay.OxbloodNegroni = { Glass = Vessel.RocksGlass }
	lay.WalnutSmoke = { Glass = Vessel.RocksGlass }

	-- sips a full glass gives, and the pour: a bowl draws two shots from a kettle of eight, a cup one from a pot of six
	local sips, pour = Kit.Food.Eat.Sips, Kit.Food.Pour
	sips[Vessel.BrassBowl], sips[Vessel.TeaCup] = 2, 2
	sips[Vessel.HighballGlass], sips[Vessel.TallGlass] = 4, 4
	sips[Vessel.Coupe], sips[Vessel.StemGlass], sips[Vessel.RocksGlass] = 3, 3, 3
	pour.GlassShots[Vessel.BrassBowl] = 2
	pour.BottleShots[Vessel.BrassKettle], pour.BottleShots[Vessel.Teapot] = 8, 6
end
-- The ordering cards (brief 31 6b3-F "ordering cards"; ReplicatedStorage.DalbitFood.MenuCard, MenuCardLayout and
-- MenuCardModel): every ordering screen (the MENU panel) and the MOON panel's SHOP show each item as a card, its real
-- model in a ViewportFrame over its name and the panel's controls. Read by the clients from ReplicatedStorage.
-- DalbitShared.Kit (a table, so the MENU panel's Configuration does not carry it); no Build or context constructor reads
-- it.
Kit.Food.Menu.Card = {
	Columns = 2, -- the MENU panel's cards a row: the stepper (Kit.Display.RowActionWidth) fits a card's footer
	ShopColumns = 2, -- the MOON panel's SHOP cards a row: a name and its price fit a card
	-- the picture's height: two cards a column, RowGap apart, fill the item list's ListRows on a tall screen
	-- (studio/services/ReplicatedStorage/DalbitFood/tests/menucard.luau)
	PictureHeight = 19 * Kit.Display.Unit,
	-- the view: still at a three-quarter view from slightly above; while the cursor or a finger is over the card it
	-- turns, and it is back at the still view when it leaves (still for a player with reduce motion on)
	Yaw = 35, -- degrees round from the model's front
	Pitch = 25, -- degrees above level
	TurnSpeed = 90, -- degrees a second while hovered: one turn in four seconds
	FieldOfView = 30, -- the card camera's vertical field of view, degrees: a long lens, little distortion
	Fill = 0.9, -- the share of the view's narrower half-angle the sphere round the model takes
	-- the recipe (FoodRecipes) a card builds for an item (MenuCardModel), by its kitchen class (Kit.Food.Table.KitchenClass)
	Recipes = { MeatSet = "MeatPlate", Stew = "StewPot", Plate = "Plate", Drink = "BeerGlass", Banchan = "Banchan" },
	GlyphRecipes = { bottle = "SojuBottle" }, -- an item of this glyph (MenuData) shows this recipe instead
	-- glyphs whose items show the glyph, not a model: the champagne tower's coupes and the lightstick are server parts
	GlyphOnly = { coupe = true, lightstick = true },
}
-- ---- 6b3-B the table classes and the Open tables (brief 31 B4; brief 22 items 44 and 46; docs/detail-notes/6b/
-- interfaces.md "6b3" C8).
-- A table's class (ServerScriptService.DalbitFood.Tables.CLASS re-exports it): Assigned (the grill tables and the bar
-- lounge's horseshoe booths: only a member orders) or Open (open seating, side and standing tables: anyone within
-- Kit.Food.Open.Reach orders and the food is shared). ClassAttribute carries it on a tablet place's Attachment (one of
-- Class; a tablet place without it is Assigned) and on the tablet Model.
Kit.Food.Table.Class = { Assigned = "Assigned", Open = "Open" }
Kit.Food.Table.ClassAttribute = "Class"
Kit.Food.Table.SurfaceAttribute = "Surface" -- physical destination within a TABLE group, also on its loose items
Kit.Food.Table.SurfaceSizeAttribute = "SurfaceSize" -- flat full extent in the surface frame
Kit.Food.Table.SurfaceFrameAttribute = "SurfaceFrame" -- top centre relative to the anchor, follows the building frame
Kit.Food.Open = {
	Reach = 4, -- studs from the surface's edge (its footprint, flattened) within which a player orders and shares
	StillSpeed = 1, -- studs a second: a root slower than this stands still (the hand's reach at an Open table)
	ClearAfter = 180, -- seconds an Open table holds food with nobody within Reach before a server is sent to clear it
	-- the diners an Open table's TABLE cap counts as (MenuData.caps: Kit.Food.Menu.MaxOpenPerDiner each): one, so TABLE
	-- is one diner's cap (item 44) however many stand or sit there
	CapDiners = 1,
}
do
	-- each flair slot's house piece, its size (X along its length, Y up, Z across) for 6c's builders to match
	local S, M = Kit.Food.Setting, Kit.Food.Models
	local c = S.Pieces.Chopsticks
	local shot = M.Shot
	local cupR = math.max(shot.R * (1 + shot.FootR), shot.R + shot.LipR)
	local plateR = M.Plate.R + M.Plate.BeadT
	S.Chopsticks = Vector3.new(c.L, c.T, 2 * c.GripW + c.Gap)
	S.Cup = Vector3.new(2 * cupR, shot.H, 2 * cupR)
	S.Plate = Vector3.new(2 * plateR, M.Plate.T, 2 * plateR)
end
-- ===== section end: phase 6b1 =====

-- ======== brief 21: HWA lower decor (Build/init.luau Zones.Lower.HwaDetail; docs/prompts/21-hwa-lower-decor.md) ========
-- the glass bar (items 11 and 12): smoked-bronze glass in its three lines and its door; a brass portal frame round its
-- double door on the walkway side, a warm lit line in the frame's inner reveal, a backlit BAR plaque over it
Kit.Finish.BarGlass = Kit.Palette.SmokedBronze
Kit.Finish.BarPortal = Kit.Palette.Brass -- the portal frame's casings
Kit.Finish.BarPortalLed = Kit.Palette.Glow -- the reveal's lit line and the plaque's halo: warm Glow, recessed
Kit.Finish.BarPlaque = Kit.Palette.Hood -- the plaque's dark face, its letters lit
Kit.Detail.BAR_PORTAL_W = 0.5 -- a casing's face width, jambs and head
Kit.Detail.BAR_PORTAL_D = 0.4 -- its depth proud of the glass line's mullion face
Kit.Detail.BAR_PORTAL_LED_W = 0.12 -- the reveal's lit line, across the casing's depth (centred in it)
Kit.Detail.BAR_PORTAL_LED_T = 0.04 -- its thickness proud of the reveal
Kit.Detail.BAR_PLAQUE_W = 4 -- the BAR plaque's face, read from across the walkway
Kit.Detail.BAR_PLAQUE_H = 1.3
Kit.Detail.BAR_PLAQUE_SET = 0.4 -- the plaque's foot over the head casing's top
Kit.Detail.BAR_PLAQUE_HALO = 0.12 -- the halo panel's margin round the plaque (behind it, on the transom glass)
Kit.Detail.BAR_PLAQUE_TEXT = 0.9 -- its letters' height
Kit.Light.BarPortal =
	{ class = "SurfaceLight", Face = Enum.NormalId.Bottom, Brightness = 0.6, Range = 6, Angle = 60, Shadows = false } -- the head's lit line, down into the doorway: the house's warm white
Kit.Light.BarPlaque = { class = "SurfaceLight", Brightness = 0.4, Range = 3, Angle = 90, Shadows = false } -- the
-- halo's glow out onto the walkway side

-- the column wraps (COL_BENCH_ARCS, COL_CROSS_BENCHES): a walnut bench on a charcoal kick, a charcoal wool cushion, a
-- brass line along its front under the cushion, a charcoal back pad on the column; their back plane on the cladding's
-- face (CLAD_PROUD off the column)
Kit.Detail.WRAP_CUSHION_T = 0.4 -- the cushion, its top the seat (SEAT_Z)
Kit.Detail.WRAP_BACK_H = 2 -- the back pad's height over the seat
Kit.Detail.WRAP_TABLE_RISE = 0.6 -- B2's corner tables: their tops this far over the seat
-- the hanging scrolls (COL_ART_PANELS, WEST_NOOK_PANEL): a charcoal mount with cream paper inset, walnut rods with
-- brass caps, hung on two cords from brass ceiling plates CLAD_PROUD + SCROLL_GAP off the column's face; a picture
-- light on an arm from the column over each
Kit.Detail.SCROLL_W = 2.6
Kit.Detail.SCROLL_H = 6.4
Kit.Detail.SCROLL_Z0 = 5.2 -- its foot over the floor: over a seated head
Kit.Detail.SCROLL_GAP = 0.15 -- its back off the cladding's face
Kit.Detail.SCROLL_T = 0.06 -- the mount's thickness
Kit.Detail.SCROLL_SIDE = 0.2 -- the mount's border beside the paper
Kit.Detail.SCROLL_TOP = 0.7 -- above it (천)
Kit.Detail.SCROLL_FOOT = 0.9 -- below it (지)
Kit.Detail.SCROLL_ROD_R = 0.08 -- the top rod; the foot rod (축) twice it
Kit.Detail.SCROLL_CORD_R = 0.02
Kit.Detail.SCROLL_LIGHT_RISE = 0.5 -- the picture light's arm over the scroll's top
Kit.Finish.ScrollMount = Kit.Palette.CharcoalWool
Kit.Finish.InkPaper = { Kit.Palette.Fabric[1], Kit.Palette.Fabric[2] } -- the scrolls' and the art screen's paper:
-- the cream fabric, opaque
-- the ink (Build/Ink, Kit.SkyArt's ink steps over the paper)
Kit.Detail.INK_T = 0.02 -- a stroke's thickness; each layer of a painting lies this much further out
Kit.Detail.INK_MIN = 0.05 -- a stroke shorter than this is left out
Kit.Detail.INK_W = 0.1 -- a stroke's width
Kit.Detail.INK_STEP = 0.16 -- the texture strokes' pitch along a ridge
Kit.Detail.INK_MARGIN = 0.15 -- the paper kept bare round a painting
Kit.Detail.INK_MOON_R = 0.35 -- the moon's radius
Kit.Detail.INK_PINE_H = 1 -- a pine's height
Kit.Detail.INK_PINE_TIERS = 4 -- its tiers of needles
Kit.Detail.INK_PINE_SPAN = 0.7 -- a pine's lowest tier of needles, across
Kit.Detail.INK_PINE_S = { 0.1, 0.9 } -- where a pine may stand across the painting (shares of its width)
Kit.Detail.INK_PINE_VARY = { 0.8, 1.2 } -- a pine's height as a share of INK_PINE_H, drawn per pine
Kit.Detail.INK_PINE_ROOT = 0.25 -- its trunk starts this share of INK_PINE_H below the ridge line
-- a landscape's ranges, far to near: the ink step k, the ridge's base height and swing (shares of the painting's
-- height; tall for a hanging scroll's one high peak and low hills, wide for the screen) and how far its texture strokes
-- fall from the ridge (a share of the height)
Kit.Detail.INK_RANGES = {
	{ k = 6, tall = { 0.72, 0.22 }, wide = { 0.66, 0.12 }, fall = 0.28 },
	{ k = 4, tall = { 0.42, 0.12 }, wide = { 0.44, 0.1 }, fall = 0.2 },
	{ k = 2, tall = { 0.2, 0.08 }, wide = { 0.24, 0.08 }, fall = 0.14 },
}
Kit.Detail.INK_PEAKS = 3 -- the sine terms a ridge sums: a few soft peaks
Kit.Detail.INK_PEAK_AMP = { 0.6, 1 } -- each term's weight, drawn per term
Kit.Detail.INK_PEAK_FREQ = { 1.5, 4.5 } -- its half-waves across the painting, drawn per term
Kit.Detail.INK_RIDGE_CLAMP = { 0.05, 0.95 } -- a ridge stays within these shares of the height
Kit.Detail.INK_FALL_VARY = 0.4 -- a texture stroke's fall swings by this share, stroke to stroke
Kit.Detail.INK_FALL_FREQ = 37 -- how fast it swings across the painting
Kit.Detail.INK_SEAL = 0.25 -- the seal's width
Kit.Detail.INK_SEAL_H = 0.6 -- its height, a share of its width
-- the calligraphy: one column of Hangul syllables, each built from its jamo's strokes (Build/Ink's JAMO) in a square
-- cell of up to INK_CELL_W of the paper's width, cells INK_CELL_PITCH cells apart, strokes INK_HANGUL_W wide
Kit.Detail.INK_CELL_W = 0.7
Kit.Detail.INK_CELL_PITCH = 1.1
Kit.Detail.INK_HANGUL_W = 0.09
Kit.Detail.INK_RING_CHORDS = 12 -- ㅇ's ring: this many straight strokes
Kit.Detail.SCROLL_MOON = { s = 0.7, b = 0.86 } -- a landscape scroll's moon: its share across and up the painting
Kit.Detail.SCROLL_PINES = 1 -- the pines a landscape scroll draws
Kit.Detail.ART_SCREEN_MOON = { s = 0.74, b = 0.8 } -- the art screen's moon, across its whole width
Kit.Detail.ART_SCREEN_PINES = 3
-- the calligraphy scrolls' lines in turn (the user, brief 21 item 17), read top to bottom
Kit.Detail.SCROLL_LINES = { "달빛아래", "밝은달밤", "달이뜬다", "보름달빛" }
Kit.Detail.TEA_LAMP_SET = 1 -- the tea soban's lamp: its centre in from the soban's north end
Kit.Detail.TEA_TRAY = 2 -- the tea tray, square
Kit.Detail.TEAPOT_R = 0.35 -- the celadon teapot (an onggi's shape, small)
Kit.Detail.TEAPOT_H = 0.6
Kit.Detail.TEA_CUP_IN = 0.6 -- a cup in from the soban's edge before its cushion

-- The lower private rooms (Plan's NORTH_ROOMS and WEST_ROOMS), for Seating's room pairs (a whole celebrity group's two
-- tables, brief 23 b3): the zone their tables are in, and each room's key and plan rect, a north room from its front
-- (NORTH_ROOM_Y) to the plate's north edge, a west room from the plate's west edge to its front (WEST_ROOM_X). Life
-- gives each table in the zone the room whose rect holds its centre (HouseRules.roomAt)
do
	local rooms = {}
	for i, r in Plan.NORTH_ROOMS do
		table.insert(rooms, { key = "N" .. i, rect = { r[1], Plan.NORTH_ROOM_Y, r[2], Plan.PLATE } })
	end
	for i, r in Plan.WEST_ROOMS do
		table.insert(rooms, { key = "W" .. i, rect = { 0, r[1], Plan.WEST_ROOM_X, r[2] } })
	end
	Kit.Npc.PrivateRooms = { zone = "Lower.Rooms", rooms = rooms }
	assert(Kit.Npc.Zones[Kit.Npc.PrivateRooms.zone], "Kit.Npc.PrivateRooms.zone: not a seat zone")
end

-- Kit.Celeb: celebrity visits (the module KitCeleb, run here).
local applyCeleb = require(script.Parent.KitCeleb)
applyCeleb(Kit, Plan)
-- The STAFF panel's VISIT row (70; SkyPanel, published on SkySync's Panel with the rest): RANDOM then a chip per
-- named act in StaffChips' order, each with its key (Kit.Celeb.Random, a group's key or a star's id) and label, and
-- where the acts in are kept (Kit.Celeb.State), so the visiting acts' chips light
do
	local P, keys, labels = Kit.Atmosphere.Panel, {}, {}
	for _, chip in Kit.Celeb.StaffChips do
		table.insert(keys, chip.star or chip.group or Kit.Celeb.Random)
		table.insert(labels, chip.label)
	end
	P.VisitKeys, P.VisitLabels = table.concat(keys, ","), table.concat(labels, ",")
	P.VisitRandom = Kit.Celeb.Random -- RANDOM's key: the full-width action above the acts' list
	local S = Kit.Celeb.State
	P.VisitFolder, P.VisitName, P.VisitAttribute, P.WaitingAttribute = S.folder, S.name, S.visiting, S.waiting
end
Kit.Npc.Garments.Lightstick = Kit.Celeb.SignalRed -- the lightstick's glowing head
-- the celebrity animations beside the 6a set, one source of their ids
for name, id in Kit.Celeb.Anim do
	if Kit.Npc.Anim[name] == nil then
		Kit.Npc.Anim[name] = id
	end
end
for name in Kit.Celeb.Once do
	Kit.Npc.Once[name] = true
end
-- the meeting's toast's animation as builder2's Toast.start takes it (opts.anim: an id): ToastAnim's in Kit.Npc.Anim
Kit.Celeb.ToastId = Kit.Npc.Anim[Kit.Celeb.ToastAnim]
assert(type(Kit.Celeb.ToastId) == "number", "Kit.Celeb.ToastAnim: no id in Kit.Npc.Anim")
-- The living photocards (docs/DIRECTOR-HANDOFF.md "Next session's scope", the user's answers 1-15): the card's front is
-- a glass screen showing the star's 3D look, head and shoulders, moving gently in a signature pose. The server
-- publishes each star's rig as a template (DalbitCeleb.CelebPortraits); the clients' LivingCard shows it in the card's
-- screen (CelebCardFaces.screen), in the held card and in the MOON album. Read by DalbitCeleb's server and clients; no
-- Build or context constructor reads it.
Kit.Celeb.Living = {
	-- the screen on the card's front (6: the card's design is the screen's frame): the style's own stock behind the
	-- person at alpha (transparency: a glass pane, a little of the card's motif through it) and a ring in its ink,
	-- `ring` a share of the face's width
	screen = { alpha = 0.15, ring = 0.006 },
	silhouette = 0.4, -- the drawn head and shoulders' transparency in the screen while a star's template is missing
	-- the head-and-shoulders crop (2) by MenuCardLayout's framing (the MENU cards' math): the box from the head's top to
	-- `foot` of the UpperTorso's height under its top (the shoulders and the chest's top), the UpperTorso's width
	-- across; the sphere round it fills Fill of the view's narrower half-angle, the camera Pitch degrees above level
	-- with a FieldOfView-degree lens (the MENU cards')
	foot = 0.6,
	FieldOfView = Kit.Food.Menu.Card.FieldOfView,
	Fill = 1,
	Pitch = 5, -- a little above level: an idol photocard's straight-on look
	-- the tilt (5, 14): degrees the view swings round the person each way as the card turns to the viewer or the
	-- cursor moves across an album card, the shimmer following it
	tilt = 25,
	-- degrees round from a star's front its still view stands, where its pose reads better turned (0 where absent):
	-- HAN SEOAH's look back over the shoulder (12) is held to a small turn in the rig, so the view deepens it
	yaw = { han_seoah = -15 },
	-- the glass shimmer (5): a pale band across the screen at `rotation` degrees, `width` a share of the screen, its
	-- alpha (transparency) at the band's middle; it crosses `travel` of the screen from one end of the tilt to the other
	shimmer = { color = Kit.Palette.LedWhite[2], alpha = 0.75, width = 0.3, rotation = 35, travel = 1.2 },
	-- the screen's light: soft ambient and a key light from the viewer's upper left, so the face reads under any card
	light = { ambient = rgb(150, 150, 160), color = rgb(255, 250, 240), direction = Vector3.new(-1, -1, -1) },
	-- held cards (8, 15): those within `radius` studs of the camera move, at most `cap` at once (the nearest), the rest
	-- hold their pose; `gap` seconds between the choices
	radius = 40,
	cap = 4,
	gap = 0.5,
	-- the blink (9, 13): a closed-eye face for `shut` seconds every `every` seconds ({ min, max }, drawn each time), only
	-- for a look with a closed-eye face (its template's CelebNames.Attr.ClosedFace)
	blink = { every = { 3, 6 }, shut = 0.15 },
	-- each star's pose (12), an animation name of studio/anim/anims/sets/portraits.py (uploaded from
	-- studio/anim/out/portraits): looped, a breath and a small shift within the pose
	Portraits = {
		unbroken_ira = "PortraitFingerHeart",
		unbroken_gaeul = "PortraitCheekV",
		unbroken_haneul = "PortraitChinRest",
		unbroken_kaede = "PortraitHeartOverhead",
		unbroken_suzu = "PortraitHeldWave",
		han_seoah = "PortraitLookBack",
		glitch_moon = "PortraitHeadsetFist",
		lena_kwon = "PortraitHelmetCarry",
		mara_jung = "PortraitHandOnHip",
		oda_ryu = "PortraitArmsCrossed",
		hexa = "PortraitHeadphoneHand",
	},
	-- each pose's uploaded id (the user's uploads, USER_REQUIRED_ACTIONS.md); a 0 id leaves the person at rest pose,
	-- still, and the client warns once
	Anim = {
		PortraitFingerHeart = 87968332893596,
		PortraitCheekV = 113807122993736,
		PortraitChinRest = 118336009420592,
		PortraitHeartOverhead = 122251989721768,
		PortraitHeldWave = 90015877192352,
		PortraitLookBack = 90449761131320,
		PortraitHeadsetFist = 121668557408038,
		PortraitHelmetCarry = 107482390827504,
		PortraitHandOnHip = 98966701139667,
		PortraitArmsCrossed = 112364690208796,
		PortraitHeadphoneHand = 117356499470768,
	},
	-- the server's portrait templates: the house's looks module (ServerScriptService.<folder>.<module>, its build);
	-- `tries` builds of a star before it is skipped with a warning, `retry` seconds apart
	looks = { folder = Kit.Celeb.Kitchen.modules.folder, module = "HouseLooks" },
	tries = 3,
	retry = 2,
}
for id in Kit.Celeb.Stars do
	local name = Kit.Celeb.Living.Portraits[id]
	assert(name ~= nil, "Kit.Celeb.Living.Portraits: no pose for " .. id)
	assert(Kit.Celeb.Living.Anim[name] ~= nil, "Kit.Celeb.Living.Anim: no id entry for " .. name)
end

-- ======== phase 6b2, the lower bars' tablets and the champagne tower (brief 23 items 3 and 5) ========
-- The runtime is ServerScriptService.DalbitBars (Bars, BarRules, BarModels; its client TowerClient), its offline tests
-- studio/services/ServerScriptService/DalbitBars/tests.
do
	local P, D = Kit.Palette, Kit.Detail
	Kit.Bars = {
		-- the three lower bars (decision 24): each its menu place (a Kit.Food.Menu.Places entry), its bartenders' post
		-- (Kit.Npc.Staff's post: Life's POSTS along the counter, and its PICKUPS at `pickup`, where a made drink leaves
		-- the bar, facing the counter), and its groups (brief 23 answer 11: one menu, each group its own TABLE), each a
		-- tablet place: its key (unique among the grills and places), its MENU title (name) and the lower floor's
		-- Building zones whose seats are its. The first group's tablet stands on the counter (Build's lowerBar, in its
		-- first zone); a group with tablet = false has none (Build.placeSeats). The glass bar's stools and its bar
		-- lounge, UMBRA, ECLIPSE (the club and its VIP booths). The titles are the README's and the directory's names
		Folder = "DalbitBars", -- Workspace.<Folder> holds the towers
		System = "Lower", -- the Building's system (folder) whose zones the bars' zones are
		Places = {
			{
				place = "GlassBar",
				post = "GlassBar",
				pickup = Plan.GLASS_BAR_PICKUP,
				groups = {
					{ key = "GlassBar_1", name = "GLASS BAR", zones = { "Bar" } },
					{
						key = "GlassBar_Lounge",
						name = "BAR LOUNGE",
						zones = { "BarLounge" },
						tablet = false,
						clearAssigned = true,
					},
				},
			},
			{
				place = "Umbra",
				post = "UmbraBar",
				pickup = Plan.UMBRA_BAR_PICKUP,
				groups = {
					{ key = "Umbra_1", name = "UMBRA", zones = { "Umbra" } },
				},
			},
			{
				place = "Eclipse",
				post = "ServiceBar",
				pickup = Plan.SERVICE_BAR_PICKUP,
				groups = {
					{ key = "Eclipse_1", name = "ECLIPSE", zones = { "Eclipse" } },
				},
			},
		},
		-- a delivered tray at a tablet place's seat (decision 19; Food lays nothing for a place's key): what it lays is
		-- builder2's FoodRules.layPieces (the grill tables' rule), as TableItems entries under
		-- Workspace.DalbitFood/Tables/<key>, so Eat's pick, sip, pour and toast reach them
		Lay = {
			-- where at the seat: the top in front of it (a counter, a table, a low table), found by looking down along a
			-- way from the seat from Over above its top, every Step studs out to Reach, past solid parts only (a prop is
			-- no top): the highest surface of the first thing there above the seat's own top. The way is the seat's
			-- facing where the widest item stands wholly on that top; else, of the ways turned up to Fan either side,
			-- FanStep apart, the one whose place for it is nearest, then the middle of the ways onto that top
			-- (BarRules.spots: a booth's corner seat, a banquette's seat between two tables). The item stands past the
			-- top's near edge by its own width (FoodModels.footprint), at most at the top's middle; several stand side by
			-- side across the way, a width apart, wholly on the top and clear of what is there, in rows further along
			-- while one is full. The items with no place there (a seat with no such top: a lounger, a sofa) go to
			-- builder2's SeatServe.lay (Kit.Food.Table.SeatTop)
			Over = Plan.COUNTER_Z - Plan.SEAT_Z, -- a bar counter over the lowest seat, so a counter's top is under the cast
			Reach = Plan.BOOTH / 2, -- half a U booth: its corner seats reach the booth's table
			Step = 0.25, -- a quarter stud: finer than any top's edge
			Fan = 60, -- degrees: a banquette's seat between two tables, or a booth's corner
			-- seat, has its table within this of its facing
			FanStep = 5, -- degrees between the ways tried: a round table's middle within half
			-- of it
			Slots = 6, -- side-by-side places tried along the top (either way of the middle)
		},
		-- the CHAMPAGNE TOWER (decisions 34, 73): delivered to a VIP booth, it stands on the booth's table (the
		-- Attachment PlaceName on its top toward the open end, built with the booth; the table's bottle service keeps
		-- off its Footprint) as a pyramid of coupes on a tray; the guest
		-- who ordered it gets the POUR prompt (shown to them alone: TowerClient); pouring hands a coupe to everyone
		-- seated in the booth and the orderer, and starts the group toast with them (builder2's Toast.start, kind Kind,
		-- key the seat's table key), whose ToastDone 6c pays on. Nowhere with a PlaceName, it stands at the seat's place
		-- (Lay) and pours for everyone seated within Kit.Food.Eat.Reach of it. It goes once its seats have stood empty
		-- for Clear seconds, or a new one comes to the same booth
		Tower = {
			Item = "ChampagneTower", -- the menu item (MenuData's key)
			Kind = "Tower", -- ToastDone's kind for its pour (6b2 interfaces 5)
			PlaceName = "TowerAt", -- the Attachment on a VIP booth table's top
			Tiers = 4, -- a square pyramid four coupes a side at its foot: 16, 9, 4, 1, thirty coupes
			Gap = 0.01, -- between two coupes' rims in a tier, so their faces never meet
			Clear = Kit.Food.Table.SittingGrace, -- a table's sitting ends this long after its last diner stands
			Tick = Kit.Food.Table.Tick,
			-- the tray under it: a black club tray (ClubFurniture) with a brass rim (ClubTrim), Margin past the foot
			-- tier's corners
			Tray = { T = D.COPLANAR_SET * 4, Rim = D.COPLANAR_SET * 2, Margin = 0.1 },
			Prompt = {
				Name = "PourPrompt",
				ActionText = "POUR",
				ObjectText = "CHAMPAGNE TOWER",
				HoldDuration = Kit.Food.Table.HoldDuration,
				Distance = Kit.Food.Table.Distance,
				-- its keys (Enum.KeyCode names): off the booth tablet's MENU and the seats' E, which Roblox would show
				-- in its place (one prompt per key at a time), and off the held item's and the stars' keys
				key = "C",
				pad = "ButtonL1",
				Tag = "DalbitPourPrompt", -- TowerClient hides a tagged prompt from everyone but its OwnerAttribute
				OwnerAttribute = "PourFor", -- the orderer's UserId
				-- it stands on an Attachment (PointName, in the tray) Height over the top coupe's rim, as a seat's over
				-- its seat, so its frame sits over the tower and every tier stays in sight
				PointName = "PourPromptPoint",
				Height = Kit.Seats.PromptHeight,
			},
		},
		-- a coupe (decision 40: glasses by drink), in the tower and in the hand: a wide shallow bowl of house glass on a
		-- slim stem over a round foot, the champagne an opaque pale gold in it (a transparent part vanishes behind
		-- Glass): the brass's gold most of the way to the tableware's cream
		Coupe = {
			BowlR = D.TUMBLER_R * 1.1, -- a little wider than the tumbler: a coupe's broad saucer
			BowlH = 0.07, -- shallow
			Wall = 0.012, -- the champagne is this much smaller in radius than the bowl (the shot glass's)
			Fill = 0.8, -- the champagne's depth as a fraction of the bowl's
			StemR = 0.015,
			StemH = 0.2,
			FootR = D.TUMBLER_R * 0.7,
			FootH = 0.012,
			Finish = {
				Glass = Kit.Food.Models.Finish.Glass,
				Champagne = { Base = P.Brass, Toward = P.Ceramic, Mix = 0.6, Material = P.Ceramic[1] },
				Tray = Kit.Finish.ClubFurniture,
				Rim = Kit.Finish.ClubTrim,
			},
		},
		HeldKind = "Glass", -- HeldKind on a hand holding the tower's coupe (Kit.Food.Eat's glass kind); its HeldItem is Tower.Item
		-- a drink in hand while dancing in ECLIPSE (decision 22; ReplicatedStorage.DalbitClub.GlassHold): over a dance,
		-- while HeldKind is HeldKind, the uploaded GlassHold arm override, looped above the dance's Action priority,
		-- faded in and out as the emotes are; the players' (DanceHud) and the club's NPC dancers' (ClubLife)
		GlassHold = { Anim = Kit.Celeb.Anim.GlassHold, Priority = "Action2", Fade = Kit.Emotes.FadeTime },
	}
	local B = Kit.Bars
	-- the bars' bartenders cover their bar's lane (Kit.Food.Kitchen.Bar: Prefix .. the bar's menu place)
	for _, bar in B.Places do
		for _, e in Kit.Npc.Staff do
			if e.post == bar.post and e.role == Kit.Food.Kitchen.Bar.Role then
				e.zones = { Kit.Food.Kitchen.Bar.Prefix .. bar.place }
			end
		end
	end
	local places = {}
	for name in string.gmatch(Kit.Food.Menu.Places, "[^,]+") do
		places[name] = true
	end
	local bars = {}
	for name in string.gmatch(Kit.Food.Menu.BarPlaces, "[^,]+") do
		bars[name] = true
	end
	for _, bar in B.Places do
		assert(places[bar.place] and bars[bar.place], "Kit.Bars: " .. bar.place .. " is no bar's menu place")
	end
	-- every tablet place's key once, and its title within Kit.Food.Menu.WhereNameMax: the bars' groups and the cart's
	local keys = {}
	local function title(key, name)
		assert(not keys[key], "Kit: the tablet place key " .. key .. " twice")
		assert(
			type(name) == "string" and #name <= Kit.Food.Menu.WhereNameMax and not string.find(name, "\u{00B7}"),
			"Kit: "
				.. key
				.. "'s title is not a name of at most Kit.Food.Menu.WhereNameMax characters without a middle dot"
		)
		keys[key] = true
	end
	for _, bar in B.Places do
		assert(bar.groups[1].tablet ~= false, "Kit.Bars: " .. bar.place .. "'s first group has no tablet")
		for _, g in bar.groups do
			title(g.key, g.name)
		end
	end
	title(Kit.Cart.Key, Kit.Cart.Name)
	for _, g in Kit.Cart.Serves do
		title(g.key, g.name)
	end
	assert(B.Coupe.Wall < B.Coupe.BowlR and B.Coupe.StemR < B.Coupe.FootR, "Kit.Bars.Coupe: its parts nest")
	for name, f in B.Coupe.Finish do
		assert(type(f) == "table", "Kit.Bars.Coupe.Finish." .. name .. ": no finish")
	end
	-- 6b2's prompt keys stay apart from one another and from the keys already in a player's hand: "E" is Roblox's
	-- default ProximityPrompt key, which the seats, doors, lifts and tablets keep (no Kit value carries it)
	local taken = {
		E = "the default prompt",
		[Kit.Food.Eat.DropKey] = "Eat's DropKey",
		[Kit.Food.Eat.ToastKey] = "Eat's ToastKey",
	}
	local function claim(key, who)
		assert(taken[key] == nil, who .. ": key " .. key .. " is also " .. tostring(taken[key]))
		taken[key] = who
	end
	for _, action in Kit.Celeb.Prompts.order do
		claim(Kit.Celeb.Prompts[action].key, "Kit.Celeb.Prompts." .. action)
	end
	claim(B.Tower.Prompt.key, "Kit.Bars.Tower.Prompt")
	-- the tower's footprint on a top: its tray's brass rim's radius (BarModels.tower: BarRules.tower's trayR, out to the
	-- foot tier's corner coupes' rims, then the tray's Margin and Rim), which a VIP booth table's props keep off
	-- (Props.offFootprint); a value here as the Build has no BarRules (DalbitBars/tests/rules.luau asserts the two agree)
	local TW, C = B.Tower, B.Coupe
	TW.Footprint = (TW.Tiers - 1) * (2 * C.BowlR + TW.Gap) / 2 * math.sqrt(2) + C.BowlR + TW.Tray.Margin + TW.Tray.Rim
	assert(TW.Footprint <= Plan.BOOTH_TABLE_HALF, "Kit.Bars.Tower: the tower is wider than a VIP booth's table")
end

-- Distances from the VIP booth table centre toward the tower and, opposite, the bottle service.
-- Divide the spare depth evenly at both edges and between their two footprints.
function Kit.vipTableOffsets(): (number, number)
	local h, rt, rs = Plan.BOOTH_TABLE_HALF, Kit.Bars.Tower.Footprint, Kit.Detail.TRAY_W / 2 + Kit.Detail.TRAY_RIM
	local gap = (2 * h - 2 * rt - 2 * rs) / 3
	assert(gap > 0, "vipTableOffsets: a VIP booth's table holds the tower and the bottle service")
	return h - gap - rt, h - gap - rs
end

-- ======================================================================================================
-- Party seating and private-room booking (brief 29; 6c-design decisions 32-33, the user's): the host desk's TABLE FOR N
-- for a party or friends arriving together, the host's lead to a held table, JOIN MY TABLE, and the DESK panel booking
-- a lower private room. ServerScriptService.DalbitNpcs.HostDesk (the API builder5's player host builds on) and its pure
-- rules HostRules; the clients ReplicatedStorage.DalbitNpcs.PartyHud and DeskPanel, ReplicatedStorage.DalbitFood.
-- PartyClient (the MENU panel's JOIN chip). A table held for players (a party on its way, an invitee, a booking) is held
-- in Claims by an owner HostRules marks as a player hold: NPC parties skip it (SeatGroups.view counts the seat taken)
-- while every player's Sit prompt still shows on it (SeatPrompt.shown), so anyone may still sit there.
-- a door plate's readable minimum line for a long name (one line, shrunk to this, then cut): three quarters of the
-- plates' SIGN_LINE, still read from the corridor (the user accepted the share, DECISIONS b29-plates-4); the one source
-- HostDesk reads (the plates' build writes no lettering)
Kit.Detail.DOOR_PLATE_MIN_LINE = 0.75 * Kit.Detail.SIGN_LINE
-- Kit.Party: the host desk's parties and reservations (the module KitParty, run here).
local applyParty = require(script.Parent.KitParty)
applyParty(Kit, Plan)

-- The updraft (brief 30, README section 32; DECISIONS b30): the wind that carries a player back from every fall edge,
-- the one jump-prevention measure in the building. ServerScriptService.DalbitPlayer.Updraft derives the edges from
-- Plan and SKY GATE's park page (UpdraftRules.edges) and publishes them as ReplicatedStorage.DalbitPlayer.UpdraftConfig
-- (a Configuration, one child per edge); the client script Updraft reads these values from its copy of Kit
-- (ReplicatedStorage.DalbitShared.Kit) and carries its own player, and the server nets anyone the client doesn't. Distances are in an edge's
-- terms (UpdraftRules): along it, out past its guard's centre line, up from its floor. Starting values, to confirm in
-- Play.
Kit.Updraft = {
	Config = "UpdraftConfig", -- the published Configuration's name under ReplicatedStorage.DalbitPlayer, beside the
	-- client script Updraft
	-- the zones (UpdraftRules.zoneOf)
	BodyHalf = 1, -- the root this far past the guard's outer face before the updraft takes it: half an
	-- avatar's width, so a player standing on the rail top (players climb) is left alone
	BandSide = 4, -- the band runs this far past each end of an opening along the edge: a diagonal jump
	BandOut = 24, -- the band's reach out past the guard: past any running jump from a perch by the edge
	-- (a body flung further falls into the net)
	NetDepth = 10, -- the net's top under the edge's floor (the user: "drops more than about 10 studs below
	-- an edge's floor"); the band reaches down to it, so the two meet
	NetOut = 200, -- the net's reach out from the edge and along it past its ends: a fling's; further out
	-- is the district's open air, where a fall lands on the street
	GustReach = 60, -- a body in the net further than this from its set-down point is set down directly (the
	-- user: "far enough out that a gust cannot reach it smoothly")
	-- GUST's ring (brief 66 21.37, the user: "Keep it so a player cannot jump off gust tower"; the move plan's answer
	-- 7: "the band's guard is the fall edge"): the rail on block 2's band round the ring outside J, each face and
	-- chamfer of block 2's outline an entry, one fall edge per straight run of its rail (UpdraftRing.edges, in plate
	-- terms, owner the Building); a root inside the rail's line is never caught. Their home is the Rust study,
	-- build_gust's band (tools/rs/seoul-facades/src/study/gust/block.rs, src/study/pieces/profiles.rs rail_prof and
	-- eave_prof, src/study/ring.rs Tower::ring); Luau has none, so the values are copied here, and
	-- tools/rs/seoul-facades/tests/gust_ring_kit.rs fails when they drift (its failure prints the list to paste)
	Ring = {
		RailT = 0.700, -- the rail's thickness
		Slab = 5.350, -- the eave's outer edge, this far past the rail's centre line
		-- each entry: Name (its compass side), Spared (plate boxes { x0, y0, z0, x1, y1, z1 }, a root inside which is
		-- never caught: an opening through the rail) and Rail, its rows in turn round the ring, counter-clockwise:
		-- { x, y, top, floor }, the rail's centre line in plate x and y, its top and the eave's top at its inner foot
		-- (the highest the eave stands inside it: a set-down's floor) in plan z; a corner's row ends one entry and
		-- starts the next
		Edges = {
			{
				Name = "East",
				Spared = {},
				Rail = {
					{ 357.150, -18.002, 15.500, 11.812 },
					{ 349.511, 19.250, 8.625, 4.416 },
					{ 343.261, 39.250, 3.000, -1.576 },
					{ 338.400, 59.250, -1.375, -6.182 },
					{ 334.928, 79.250, -4.500, -9.432 },
					{ 332.844, 99.250, -6.375, -11.361 },
					{ 332.150, 119.250, -7.000, -12.000 },
					{ 332.150, 148.750, -7.000, -12.000 },
					{ 332.844, 168.750, -6.375, -11.361 },
					{ 334.928, 188.750, -4.500, -9.432 },
					{ 338.400, 208.750, -1.375, -6.182 },
					{ 343.261, 228.750, 3.000, -1.576 },
					{ 349.511, 248.750, 8.625, 4.416 },
					{ 357.150, 286.002, 15.500, 11.812 },
				},
			},
			{
				Name = "NorthEast",
				Spared = {},
				Rail = {
					{ 357.150, 286.002, 15.500, 11.812 },
					{ 322.263, 333.263, 23.375, 20.351 },
					{ 275.002, 368.150, 15.500, 11.812 },
				},
			},
			{
				Name = "North",
				Spared = {},
				Rail = {
					{ 275.002, 368.150, 15.500, 11.812 },
					{ 237.750, 360.511, 8.625, 4.416 },
					{ 217.750, 354.261, 3.000, -1.576 },
					{ 197.750, 349.400, -1.375, -6.182 },
					{ 177.750, 345.928, -4.500, -9.432 },
					{ 157.750, 343.844, -6.375, -11.361 },
					{ 137.750, 343.150, -7.000, -12.000 },
					{ -1.750, 343.150, -7.000, -12.000 },
					{ -21.750, 343.844, -6.375, -11.361 },
					{ -41.750, 345.928, -4.500, -9.432 },
					{ -61.750, 349.400, -1.375, -6.182 },
					{ -81.750, 354.261, 3.000, -1.576 },
					{ -101.750, 360.511, 8.625, 4.416 },
					{ -139.002, 368.150, 15.500, 11.812 },
				},
			},
			{
				Name = "NorthWest",
				Spared = {},
				Rail = {
					{ -139.002, 368.150, 15.500, 11.812 },
					{ -186.263, 333.263, 23.375, 20.351 },
					{ -221.150, 286.002, 15.500, 11.812 },
				},
			},
			{
				Name = "West",
				Spared = {},
				Rail = {
					{ -221.150, 286.002, 15.500, 11.812 },
					{ -213.511, 248.750, 8.625, 4.416 },
					{ -207.261, 228.750, 3.000, -1.576 },
					{ -202.400, 208.750, -1.375, -6.182 },
					{ -198.928, 188.750, -4.500, -9.432 },
					{ -196.844, 168.750, -6.375, -11.361 },
					{ -196.150, 148.750, -7.000, -12.000 },
					{ -196.150, 119.250, -7.000, -12.000 },
					{ -196.844, 99.250, -6.375, -11.361 },
					{ -198.928, 79.250, -4.500, -9.432 },
					{ -202.400, 59.250, -1.375, -6.182 },
					{ -207.261, 39.250, 3.000, -1.576 },
					{ -213.511, 19.250, 8.625, 4.416 },
					{ -221.150, -18.002, 15.500, 11.812 },
				},
			},
			{
				Name = "SouthWest",
				Spared = {},
				Rail = {
					{ -221.150, -18.002, 15.500, 11.812 },
					{ -186.263, -65.263, 23.375, 20.351 },
					{ -139.002, -100.150, 15.500, 11.812 },
				},
			},
			{
				Name = "South",
				Spared = {},
				Rail = {
					{ -139.002, -100.150, 15.500, 11.812 },
					{ -101.750, -92.511, 8.625, 4.416 },
					{ -81.750, -86.261, 3.000, -1.576 },
					{ -61.750, -81.400, -1.375, -6.182 },
					{ -41.750, -77.928, -4.500, -9.432 },
					{ -21.750, -75.844, -6.375, -11.361 },
					{ -1.750, -75.150, -7.000, -12.000 },
					{ 137.750, -75.150, -7.000, -12.000 },
					{ 157.750, -75.844, -6.375, -11.361 },
					{ 177.750, -77.928, -4.500, -9.432 },
					{ 197.750, -81.400, -1.375, -6.182 },
					{ 217.750, -86.261, 3.000, -1.576 },
					{ 237.750, -92.511, 8.625, 4.416 },
					{ 275.002, -100.150, 15.500, 11.812 },
				},
			},
			{
				Name = "SouthEast",
				Spared = {},
				Rail = {
					{ 275.002, -100.150, 15.500, 11.812 },
					{ 322.263, -65.263, 23.375, 20.351 },
					{ 357.150, -18.002, 15.500, 11.812 },
				},
			},
		},
	},
	-- the carry (UpdraftRules.carry): out, hang, back, about 2 s in all (the user)
	OutTime = 0.5, -- s: the outward run braked to rest while the updraft lifts (a constant brake: a run at
	-- v goes v * OutTime / 2 further, a walk's 16 about 4 and a sprint's about 5.6)
	OutMax = 6, -- the furthest out past the guard's line the carry takes anyone not already further (the
	-- user: "about 4-6 studs past the balustrade")
	Lift = 3, -- studs the updraft lifts over the entry height (the user: "lifts them a few studs")
	Clear = 2, -- the feet's clearance over the guard's top while carried over it, and a body's clearance
	-- off the slab's edge while it rises past the floor
	HangTime = 0.5, -- s: the stall (the user: "stalls them for about half a second")
	BackTime = 1, -- s: the sweep back inward and the set-down
	ReturnInset = 4, -- the set-down this far inside the guard's line (the user: "about 4 studs inside the rail")
	SetSide = 4, -- and at least this far in from an opening's ends along the edge: clear of a glass line or
	-- a corner's other guard
	SetDrop = 0.5, -- the carry lets go with the feet this far over the floor: the last of the set-down is a
	-- short drop
	EntrySpeedMax = 120, -- studs/s: the most of a body's entry velocity the curve's start follows (a fling's or a
	-- long fall's speed would bend it wildly)
	-- the force (the client): a LinearVelocity on the root toward the curve's point
	Gain = 8, -- 1/s: velocity toward the curve's point per stud the body is off it
	Strength = 6, -- the force's cap, in the body's weights: well over a walking avatar's air control, so
	-- holding forward can't beat it, and finite: a force, not a wall (the user)
	CarryBreak = 12, -- studs: a body this far off the curve's point has been moved by something else (the
	-- server's set-down, a lift, a respawn), so the carry lets it go
	-- the net's stronger gust (the user: "carried back up by a stronger gust")
	NetSpeed = 60, -- studs/s: the gust's rise from the net to its hover point, which sets its rise time
	NetHang = 0.3, -- s: its stall, shorter: the body has fallen already
	NetOutShare = 0.5, -- the share of its rise in which it stands the body off the slab's edge: done while the
	-- body is still well under the floor, so it rises clear of the slab
	NetStrength = 12, -- body weights: a falling body's speed taken out quickly
	-- the server
	Scan = 0.1, -- s between the server's looks at every player (the gusts' sound and streaks, the net)
	NetLatency = 0.5, -- s: a round trip's allowance before the server sets down a body still in the net, and
	-- past the end of its gust's carry: the server never sets down a body its client still
	-- carries
	RowSlack = 4, -- studs: how far from a set-down row (ReturnInset in, on the floor) the server's scan
	-- still sees a body set down there: a running step between the set-down and that scan
	-- the gust's sound (the user: "a rising wind gust ... 3D on the player ... once per carry"): a library sound
	-- already in the place, the portal's gusts (Kit.Sound.Assets.Gusts), as a one-shot rising in over the lift and
	-- fading over the set-down. An AudioPlayer in a character is the Mixer's Effects group (section 29).
	SoundVolume = 0.8, -- louder than the portal's own gusts (Kit.Sound.Assets.Gusts.volume): one close gust
	SoundPitchFrom = 0.9, -- its PlaybackSpeed from this at the start to SoundPitchTo at the hang: the gust rises
	SoundPitchTo = 1.1,
	SoundMode = "InverseTapered", -- Enum.DistanceAttenuationMode: as the portal's zones
	SoundNear = 6, -- studs: full volume within about a body's height and a step
	SoundFar = 60, -- studs: heard by the players nearby, as the portal's city gusts
	-- the streaks (the user: "faint translucent white air streaks rise around the carried player"), local parts each
	-- client makes round each carried character, none with the viewer's own REDUCE MOTION on
	StreakRate = 24, -- streaks a second round one body
	StreakLife = 0.6, -- s each lives
	StreakSpeed = 14, -- studs a second they rise: faster than the body, so they read as air going up past it
	StreakLength = 3, -- a streak's length (vertical) and width: thin lines
	StreakWidth = 0.08,
	StreakRadiusMin = 1.6, -- studs from the root's axis: round the body, clear of it
	StreakRadiusMax = 2.6,
	StreakBelow = 3, -- each starts this far under the root, about the feet
	StreakTransparency = 0.75, -- at its most visible, mid-life (faint); it fades in and out from 1
	StreakColor = Kit.Display.Led, -- the house UI's cool white
	StreakMaterial = "SmoothPlastic", -- Enum.Material: matte, so a streak never glows
	StreakFolder = "UpdraftStreaks", -- the local Folder in Workspace holding a client's streaks
	-- the character attributes the server sets when a carry starts (every client plays the gust from them)
	GustAttribute = "UpdraftGust", -- the server's time at the gust's start
	KindAttribute = "UpdraftKind", -- Band, Net or Direct (UpdraftRules.zoneOf's kinds)
	LiveAttribute = "Live", -- an edge's Configuration's: true while its owner is built
	GustRequest = "GustRequest", -- the RemoteEvent under the published Configuration by which a client that sets
	-- itself down (Direct) asks the server to announce that gust
	-- each edge's owner: the model under Workspace, by path, whose presence makes its zones live (a place without SKY
	-- GATE's park has no park edges). The park's is its game garden element under the Seoul root's towers model: SKY
	-- GATE's container (its tower key) and the Model tools/rs/seoul-facades names for element towers.SkyGate.garden.0.0.0
	-- (game::elements::models::model_name)
	OwnerBuilding = "Dalbit.Building",
	OwnerPark = table.concat(
		{ Kit.Atmosphere.Client.SeoulRoot, Kit.Atmosphere.Client.SeoulTowers, "SkyGate", "garden-0-0-0" },
		"."
	),
	ReduceMotion = Kit.House.ReduceMotion, -- the viewer's reduce motion attribute (Kit.House, set with Kit.Settings)
	-- the stand boxes (brief 68 (c); UpdraftStand): a Part tagged StandTag is a box of extra standing ground past a
	-- guard (a sky car bay's deck: its walkable top inside its own guard), read once at server start; its faces are fall
	-- edges on its top, their guard StandGuard high (the house balustrade's: the decks' glass guard, answer 41), their
	-- band open up to StandHead over it (a storey's head: J's roof over MOONLIGHT's main floor)
	StandTag = "DalbitUpdraftStand",
	StandGuard = Plan.BALUSTRADE_H,
	StandHead = Plan.Z_DECK_TOP - Plan.Z_MAIN,
}
do
	local U = Kit.Updraft
	U.SoundAsset = "rbxassetid://" .. Kit.Sound.Assets.Gusts.id
	assert(U.SoundVolume > Kit.Sound.Assets.Gusts.volume, "Kit.Updraft.SoundVolume: under the portal's own gusts")
	-- the net gust's longest rise: from GustReach away at NetSpeed
	U.NetRiseMax = U.GustReach / U.NetSpeed
	-- the server sets down a body still in the net once the client's gust would have lifted it out, plus a round trip
	U.NetGrace = U.NetRiseMax + U.NetLatency
	-- a client's GustRequest: at most one a Direct gust's length (UpdraftRules.gust) per player (DalbitShared.Limiter),
	-- and heard only when a scan saw the body out past a guard within a scan and a round trip before it
	U.GustRequestGap = U.OutTime + U.BackTime
	U.SetDownWindow = U.Scan + U.NetLatency
	-- the ring's edges reach up to J's roof (blocks.rs JT, the storey's head: the building fills the storey, so its
	-- deck top; gust_ring_kit.rs holds the two together)
	U.Ring.Ceil = Plan.Z_DECK_TOP
	-- the ring's hub, { x, y }: GUST's axis, where Kit.Building's plate point stands; the rail is seen whole from it
	-- (studio/player/tests/updraft_ring.luau), so each run catches only in its own sector (UpdraftEdge.inSector)
	U.Ring.Hub = { Kit.Building.plateX, Kit.Building.plateY }
end

-- Kit.HallGear: the entrance hall booth's gear (the module KitHallGear); the units' derived studs below.
local makeHallGear = require(script.Parent.KitHallGear)
Kit.HallGear = makeHallGear()
do
	local G = Kit.HallGear
	local perMetre = Plan.AVATAR_H / G.AvatarMetres
	local function studs(mm, scale)
		return mm / 1000 * perMetre * scale
	end
	G.StudsPerMetre = perMetre
	G.NearInset = Kit.Detail.EQUIP_INSET -- the row's near edge in from the console's DJ edge, as ECLIPSE's gear
	G.PlayerW, G.PlayerD, G.PlayerH =
		studs(G.Mm.PlayerW, G.PlanScale), studs(G.Mm.PlayerD, G.PlanScale), studs(G.Mm.PlayerH, G.HeightScale)
	G.JogD = studs(G.Mm.JogD, G.PlanScale)
	G.MixerW, G.MixerD, G.MixerH =
		studs(G.Mm.MixerW, G.PlanScale), studs(G.Mm.MixerD, G.PlanScale), studs(G.Mm.MixerH, G.HeightScale)
end

-- Kit.HallLights: the hall's light fixtures that follow the player mix (the module KitHallLights).
local makeHallLights = require(script.Parent.KitHallLights)
Kit.HallLights = makeHallLights()
Kit.HallLights.CarrierT = Kit.Detail.CARRIER_T -- the wash's hidden carriers' side
Kit.Light.HallCan =
	{ class = "SpotLight", Face = Enum.NormalId.Left, Brightness = 2, Range = 60, Angle = 40, Shadows = false } -- Left is a Kit.cylinder's down
Kit.Light.HallBoothWash =
	{ class = "SurfaceLight", Face = Enum.NormalId.Front, Brightness = 1.5, Range = 16, Angle = 120, Shadows = false }

-- ======== brief 66 answer 21.23: MOONLIGHT's walls as a room of GUST (gust-room; the accepted spec is
-- docs/detail-notes/66/gust-room.html's DATA, written out in docs/detail-notes/66/gust-room-design.md) ========
-- The cladding (Build/Room: base, band, caps, upper) and the sitting steps (Build/RoomSteps) read these, and the
-- corridor ends (Facade.portalEnd, Service.leanRail, Zones.Portal.Garden) read the opening. Plate terms: x east,
-- y north, 0 to Plan.PLATE; d is depth in from the plate's edge, negative outside it; z on the datum. A level the spec
-- ties to a Plan level is derived from it; each literal is the design's own, with its reason. Finish names roles,
-- each an existing Kit.SeoulTowers.Finish entry (no swatch of its own). Names: each element is a Model of its own
-- (Names.Model, prefixed Room so it is unique in the Building, as Snapshot.elements needs), its parts named from
-- Names.Part.
Kit.Room = {
	Built = true, -- the room of GUST's one switch: the cladding, the steps and every change they make to the Building
	CladIn = 0.4, -- the cladding's depth: its outer face on the plate edge, the deck bodies and slab edge set back to it
	FieldIn = 0.2, -- the field (the stone courses and the oak frieze) stands this far in from the plate edge
	JointSet = 0.05, -- a recessed joint's face behind the field's
	JointW = 0.2, -- a joint strip's width (vjoint, sjoint) and height (hjoint)
	CoveT = 0.1, -- the warm line's depth across, against the deck body
	-- the base: a kerb from the deck's underside, two stone courses, a cap under the datum
	KerbH = 2.5, -- up to J's kerb level
	CapH = 1, -- under Plan.Z_LOWER
	-- the upper band: a steel lintel over the glass head's line, the oak frieze and battens, a steel lip, the warm line
	LintelH = 2,
	LipH = 0.4, -- J's cove lip
	CoveH = 1.6, -- J's cove, from the lip up to the roof slab's underside (Plan.Z_DECK_TOP)
	BattenW = 0.6, -- an oak batten on each joint line, across
	CapT = 0.2, -- a frame cap's thickness proud of its mullion or corner post
	-- the sitting steps on the west face and the north-west corner (answer 21.18; "5 tiers, 2 high", answer 21.23)
	Steps = {
		Tiers = 5,
		Rise = 2,
		Tread = 4,
		-- the walking aisles' centre lines: Axis + Pitch * (k + Shift) for k = K0 to K1, about GUST's axis
		-- (Kit.Building's plate point); the west's on gust-hall's floor courses, the north's on J's lattice lines
		West = { Axis = Kit.Building.plateY, Pitch = 30.58, Shift = 0, K0 = -4, K1 = 3 },
		North = { Axis = Kit.Building.plateX, Pitch = 32.24, Shift = 0.5, K0 = -2, K1 = 1 },
		PadTier = 2, -- the first tier with seat pads; every tier above it has them
		PadW = 4, -- a pad along the tier
		PadD = 2, -- a pad across the tread
		PadSet = 0.5, -- a pad's front back from the riser's edge
		PadGap = 1.5, -- between neighbouring pads
		PadMargin = 2, -- clear at each end of a segment, at least
	},
	-- corridor ends: the opening at each end of the corridor (answer 21.19) and its pieces (design sections 13 and 14),
	-- in gust-hall's bridge's own sections, so its frame, boards and guards run on through the butt. GateClear, the
	-- opening's clear width between the two gate posts' inner faces: the house's primary-route width; GateRail, the
	-- bridge guard rail's width, which is also the west gate post's
	GateClear = Plan.CLEAR_PRIMARY,
	GateRail = 0.4,
	-- the deck piece at each end, under the opening, out to gust-hall's bridge: its oak boards on its steel frame
	Deck = {
		Out = 2, -- out from the plate edge, to gust-hall's bridge
		BoardT = 0.4, -- the bridge's boards, under the main floor's level
		FrameH = 0.8, -- the bridge's frame, under the boards
	},
	-- the guard each side of the opening, from its post out over the deck piece: gust-hall's bridge guard's section, a
	-- clear pane under a steel rail
	Guard = {
		PaneT = 0.2,
		RailH = 0.3,
		Pane = Kit.SeoulTowers.Finish.TowerClearGlass, -- gust-hall's guard pane (no Kit.Room.Finish role names it)
	},
	-- the corridor ends' part names (Facade.portalEnd with a gate)
	EndParts = {
		Post = "GatePost",
		Pane = "GuardPane",
		Rail = "GuardRail",
		Frame = "DeckFrame",
		Boards = "DeckBoards",
	},
	Finish = {
		Stone = Kit.SeoulTowers.Finish.TowerConcrete,
		Joint = Kit.SeoulTowers.Finish.TowerJoint,
		Steel = Kit.SeoulTowers.Finish.TowerSteel,
		Oak = Kit.SeoulTowers.Finish.TowerOak,
		Glow = Kit.SeoulTowers.Finish.TowerGlow,
	},
	Names = {
		-- the elements: the design's room.base.S, .E, .N; room.cap.S, .N, .W, .E; room.band; room.upper and
		-- room.upper.S, .N, .W, .E; room.steps.W, .N
		Model = {
			BaseS = "RoomBaseS",
			BaseE = "RoomBaseE",
			BaseN = "RoomBaseN",
			CapS = "RoomCapS",
			CapN = "RoomCapN",
			CapW = "RoomCapW",
			CapE = "RoomCapE",
			Band = "RoomBand",
			Upper = "RoomUpper",
			UpperS = "RoomUpperS",
			UpperN = "RoomUpperN",
			UpperW = "RoomUpperW",
			UpperE = "RoomUpperE",
			StepsW = "RoomStepsW",
			StepsN = "RoomStepsN",
		},
		-- the frame caps' elements (room.caps.<line>): this prefix and the Facade line's name (RoomCapsWest)
		CapsPrefix = "RoomCaps",
		Part = {
			Kerb = "Kerb",
			Course = "Course",
			VJoint = "VJoint",
			HJoint = "HJoint",
			Cap = "Cap",
			Band = "Band",
			MullionCap = "MullionCap",
			PostCap = "PostCap",
			Quoin = "Quoin",
			Lintel = "Lintel",
			Frieze = "Frieze",
			Batten = "Batten",
			Lip = "Lip",
			Cove = "Cove",
			Tier = "Tier",
			AisleStep = "AisleStep",
			StepJoint = "StepJoint",
			Pad = "SeatPad",
		},
	},
}
do
	local R, ST, D = Kit.Room, Kit.Room.Steps, Kit.Detail
	local slabTop = Plan.Z_MAIN - D.FINISH_T
	-- the joint lines a = Origin + Pitch * k: the facade's mullion lines; the steps' joints on every second one
	R.Joint = { Origin = Plan.GLASS_IN, Pitch = Plan.FIN_STEP }
	ST.JointPitch = 2 * R.Joint.Pitch
	-- the base's levels: kerb, the two courses about the horizontal joint at their middle, the cap
	local kerbTop, capZ0 = Plan.Z_DECK_BOT + R.KerbH, Plan.Z_LOWER - R.CapH
	local mid = (kerbTop + capZ0) / 2
	R.Base = {
		Kerb = { Plan.Z_DECK_BOT, kerbTop },
		Courses = { { kerbTop, mid - R.JointW / 2 }, { mid + R.JointW / 2, capZ0 } },
		HJoint = { mid - R.JointW / 2, mid + R.JointW / 2 },
		Cap = { capZ0, Plan.Z_LOWER },
	}
	-- the main slab's steel band, under the ledge strips and paving
	R.Band = { Plan.Z_LOWER_CEIL, slabTop }
	-- the upper band's levels
	local lintelTop, lipZ0 = Plan.Z_SOFFIT + R.LintelH, Plan.Z_DECK_TOP - R.CoveH - R.LipH
	R.Upper = {
		Lintel = { Plan.Z_SOFFIT, lintelTop },
		Frieze = { lintelTop, lipZ0 },
		Lip = { lipZ0, lipZ0 + R.LipH },
		Cove = { lipZ0 + R.LipH, Plan.Z_DECK_TOP },
	}
	-- the frame caps: on each mullion's and corner post's outer face, the mullion's whole height and on to a border at
	-- each end: main, the ledge strip's top to the upper deck's underside; lower, the lower deck body's top (the floor
	-- finish's underside) to the main slab's underside (Systems.Structure's levels)
	local mullionFace = Plan.GLASS_IN - D.MULLION_D / 2
	R.Caps = {
		D = { mullionFace - R.CapT, mullionFace },
		Main = { Plan.Z_MAIN, Plan.Z_SOFFIT },
		Lower = { Plan.Z_LOWER - D.FINISH_T, Plan.Z_LOWER_CEIL + D.FINISH_T },
	}
	-- the steps: tier i's top at Base + Rise * i and its front Front0 - Tread * i outside the plate edge; the top
	-- tier under the cap, so tier 1 stands on J's slab; the aisles' steps at the house riser, as many as reach the top
	ST.Run = ST.Tiers * ST.Tread
	ST.Front0 = (ST.Tiers + 1) * ST.Tread
	ST.Base = capZ0 - ST.Tiers * ST.Rise
	ST.AisleW = Plan.CLEAR_AISLE
	ST.AisleRise = Plan.STAIR_RISER
	ST.AisleSteps = ST.Tiers * ST.Rise / ST.AisleRise
	ST.AisleTread = ST.Run / ST.AisleSteps
	-- aisle step j's top at Base + AisleRise * j and its front AisleFront0 - AisleTread * j
	ST.AisleFront0 = ST.Run + ST.AisleTread
	-- the stepped stone cheek at each open end of the steps, the facade's corner-post section across
	ST.CheekW = D.MULLION_D
	-- the runs the tiers fill, along each face, outside the plate: the west from the south cheek's inner face to the
	-- plate's north face line, the north from the west face line to the east cheek (Plan.INT_X); the corner square
	-- between the two face lines produced is a piece of its own
	ST.WestRun = { ST.CheekW, Plan.PLATE }
	ST.NorthRun = { 0, Plan.INT_X }
	local function aisles(rule)
		local out = {}
		for k = rule.K0, rule.K1 do
			table.insert(out, rule.Axis + rule.Pitch * (k + rule.Shift))
		end
		return table.freeze(out)
	end
	ST.WestAisles = aisles(ST.West)
	ST.NorthAisles = aisles(ST.North)
	-- pads: a segment of length L holds floor((L - PadSpan) / PadPitch) + 1 at PadPitch centres, the row centred
	ST.PadPitch = ST.PadW + ST.PadGap
	ST.PadSpan = ST.PadW + 2 * ST.PadMargin
	ST.PadT = D.SEAT_T
	-- corridor ends: the opening, GateClear wide, its east edge the east gate post's west face: the post stands against
	-- the wing glass line's end mullion (its west face Kit.Detail.MULLION_D / 2 west of Plan.PORTAL_X1) and is MULLION_D
	-- across
	local gateEast = Plan.PORTAL_X1 - D.MULLION_D / 2 - D.MULLION_D
	R.Gate = { gateEast - R.GateClear, gateEast }
	-- the deck piece under the opening and the posts, the gate widened by GateRail each side
	local K, GU = R.Deck, R.Guard
	K.X = { R.Gate[1] - R.GateRail, R.Gate[2] + R.GateRail }
	K.Boards = { Plan.Z_MAIN - K.BoardT, Plan.Z_MAIN }
	K.Frame = { K.Boards[1] - K.FrameH, K.Boards[1] }
	-- the guards: each rail GateRail wide, its inner face on the opening's edge; the pane on the floor and the rail on
	-- it, its top at the house balustrade's
	local guardTop = Plan.Z_MAIN + Plan.BALUSTRADE_H
	GU.RailW = R.GateRail
	GU.Lines = { R.Gate[1] - GU.RailW / 2, R.Gate[2] + GU.RailW / 2 }
	GU.PaneZ = { Plan.Z_MAIN, guardTop - GU.RailH }
	GU.RailZ = { guardTop - GU.RailH, guardTop }
	-- the gate posts, from the slab to the guard's top, outside the opening; In is the depth in from the plate edge. The
	-- west post is GateRail across, from the balustrade shoe's outer face to the lean rails' back, so the shoe, the
	-- glass, the ledge and the foot rail each end wholly on its west face. The east post is the facade's corner-post
	-- section (Kit.Detail.MULLION_D) across, its east face on the end mullion, and that mullion's own length
	-- (Kit.Detail.MULLION) in from the plate edge
	local railIn = 0
	for _, r in Plan.LEAN_RAILS do
		railIn = math.max(railIn, if (r[2] + r[4]) / 2 < Plan.PLATE / 2 then r[4] else Plan.PLATE - r[2])
	end
	R.Post = {
		Z = { slabTop, guardTop },
		West = { K.X[1], R.Gate[1] },
		WestIn = { Plan.BALUSTRADE_INSET - D.SHOE_D / 2, railIn },
		East = { R.Gate[2], R.Gate[2] + D.MULLION_D },
		EastIn = { 0, D.MULLION },
	}
	-- the lean rails' rect east end (Zones.Portal.Garden's cut): Service.leanRail's ledge stops GLASS_T / 2 inside its
	-- rect's end, so the ledge and the foot rail end on the west post's west face
	R.LeanRailEnd = R.Post.West[1] + D.GLASS_T / 2
	-- the keep-outs (design section 3), reserved first, each a plate box { x0, y0, z0, x1, y1, z1 }; Build/Room adds
	-- the view glass from the facade lines
	local P, run, inset = Plan.PLATE, ST.Run, Plan.BALUSTRADE_INSET
	local walkX1 = Plan.PORTAL_X1 - D.MULLION_D / 2
	local shoeX1 = R.Post.West[2]
	-- the steps' top: a seated player's height over the top tread (design section 3); Kit and Plan name no seated
	-- height, so a standing avatar's (Plan.AVATAR_H), which covers it
	local seatedTop = ST.Base + ST.Tiers * ST.Rise + Plan.AVATAR_H
	R.KeepOut = {
		-- the plate, for gust-hall and b6: all cladding is inside it
		Plate = { 0, 0, Plan.Z_DECK_BOT, P, P, Plan.Z_DECK_TOP },
		-- the steps, for gust-hall (its floor butts the first riser and the north's east cheek) and b6's junction
		StepsW = { -run, 0, ST.Base, 0, P + run, seatedTop },
		StepsN = { 0, P, ST.Base, ST.NorthRun[2] + ST.CheekW, P + run, seatedTop },
		-- the deck pieces and the walk over them to the soffit, for gust-hall's bridges and tower
		DeckS = { K.X[1], -K.Out, K.Frame[1], K.X[2], 0, Plan.Z_SOFFIT },
		DeckN = { K.X[1], P, K.Frame[1], K.X[2], P + K.Out, Plan.Z_SOFFIT },
		-- the corridor's east walk at each end, between the plate edge and the glass line, for the lean rails and
		-- telescopes
		WalkS = { R.Post.West[1], 0, Plan.Z_MAIN, walkX1, Plan.GLASS_IN, Plan.Z_SOFFIT },
		WalkN = { R.Post.West[1], P - Plan.GLASS_IN, Plan.Z_MAIN, walkX1, P, Plan.Z_SOFFIT },
		-- the balustrade's shoe at each end, which the slab's set-back stays under
		ShoeS = { Plan.INT_X, inset - D.SHOE_D / 2, slabTop, shoeX1, inset + D.SHOE_D / 2, slabTop + D.SHOE_H },
		ShoeN = { Plan.INT_X, P - inset - D.SHOE_D / 2, slabTop, shoeX1, P - inset + D.SHOE_D / 2, slabTop + D.SHOE_H },
	}
	assert(R.CladIn < inset - D.SHOE_D / 2, "Kit.Room.CladIn: the slab's set-back reaches the balustrade's shoe")
end
-- steps
-- The joins audit's pieces (design section 13): the cheeks, the NW corner blocks and the stone backing.
do
	local R, ST = Kit.Room, Kit.Room.Steps
	-- the corner blocks' element (the design's room.steps.NW) and the three pieces' part names
	R.Names.Model.StepsNW = "RoomStepsNW"
	R.Names.Part.Cheek = "Cheek"
	R.Names.Part.Corner = "Corner"
	R.Names.Part.Back = "Backing"
	-- a cheek block stands this much above its tier's top (the design's own: a kerb the tiers' ends stop on)
	ST.CheekUp = 0.5
	-- the backing: the stone behind the steps inside the plate, where the deck body is set back (d 0 to CladIn), from
	-- the deck's underside up under the cap; along the west from the south kerb's back to the north edge, along the
	-- north from the west backing to the north kerb's west end (Plan.INT_X)
	ST.BackD = { 0, R.CladIn }
	ST.BackZ = { R.Base.Kerb[1], R.Base.Cap[1] }
	ST.BackW = { R.CladIn, Plan.PLATE }
	ST.BackN = { R.CladIn, Plan.INT_X }
end
-- near-view detail
-- The build's additions for a close look (design section 15, brief 66 21.30; the user: "the plan/design is the high
-- level, the actual roblox build should have high detail"): joints, lines and fixings on the cladding, the steps and
-- the corridor ends. Build/Room (kjoint, capjoint, bandplate), Build/RoomSteps (anose, tnose, tjoint, cheekjoint,
-- padcleat, padline) and Facade.portalEnd's gate (postcap, guardclamp, threshold) read these.
do
	local R, D = Kit.Room, Kit.Detail
	-- the depth every joint strip, line and fixing stands proud of its host; gust-hall stops its floor courses' ends
	-- this short of the kerb's face
	R.Proud = D.COPLANAR_SET
	-- the fixings' finish: GUST's titanium, J's roof posts' shoes and caps (the user, 21.30)
	R.Finish.Fixing = Kit.SeoulTowers.Finish.TowerAccentMetalGust
	R.Detail = {
		HallPave = Kit.Hall.PaveT, -- gust-hall's paving top over J's slab (Steps.Base): a kjoint's foot
		NoseBack = 0.2, -- a nosing line's front back from its edge; the line is JointW wide
		PlateIn = 0.8, -- a band plate's centre in from the band's top and bottom edges; the plate is CladIn square
		CleatT = 0.1, -- a pad cleat along the tier, against the pad's end
		CleatH = 0.3, -- its height over the tread, under the pad's top
		CleatIn = 0.2, -- its ends in from the pad's front and back
		Boards = 3, -- the boards a pad reads as: a line SEAM_W wide between each two
		ClampL = 0.3, -- a guard clamp along the guard from its post's face
		ClampH = 0.3, -- its height, on the pane's foot and under the rail
		PostCapH = 0.1, -- a gate post's cap plate
		ThresholdW = 0.2, -- the threshold strip out from the plate edge, on the deck piece's boards
	}
	local model, part = R.Names.Model, R.Names.Part
	-- the elements: the design's room.detail.base.S, .E, .N; room.detail.cap.S, .N, .W, .E; room.detail.band.S, .N,
	-- .W, .E; room.steps.detail.W, .N, .NW
	model.DetailBaseS = "RoomDetailBaseS"
	model.DetailBaseE = "RoomDetailBaseE"
	model.DetailBaseN = "RoomDetailBaseN"
	model.DetailCapS = "RoomDetailCapS"
	model.DetailCapN = "RoomDetailCapN"
	model.DetailCapW = "RoomDetailCapW"
	model.DetailCapE = "RoomDetailCapE"
	model.DetailBandS = "RoomDetailBandS"
	model.DetailBandN = "RoomDetailBandN"
	model.DetailBandW = "RoomDetailBandW"
	model.DetailBandE = "RoomDetailBandE"
	model.StepsDetailW = "RoomStepsDetailW"
	model.StepsDetailN = "RoomStepsDetailN"
	model.StepsDetailNW = "RoomStepsDetailNW"
	part.KerbJoint = "KerbJoint"
	part.CapJoint = "CapJoint"
	part.BandPlate = "BandPlate"
	part.AisleNose = "AisleNosing"
	part.TierNose = "TierNosing"
	part.TreadJoint = "TreadJoint"
	part.CheekJoint = "CheekJoint"
	part.PadCleat = "PadCleat"
	part.PadLine = "PadLine"
	local E = R.EndParts
	E.PostCap = "GatePostCap"
	E.Clamp = "GuardClamp"
	E.Threshold = "DeckThreshold"
end

-- The sky car (brief 68; docs/detail-notes/68/runtime.md, the runtime these values serve): the cars that fly between
-- the bays' pads, the rider's words, the sounds and the remote's gaps. The car's template constructor (Build/SkyCar)
-- reads Names.Template, RootSize, Kit.Finish.ThrusterGlow, the trim's lights (Lamps.Head, Lamps.Tail, Landing.Light)
-- and Plate, so a change to those waits for the MOONLIGHT turn that rebuilds the template. The pure modules in ReplicatedStorage.DalbitSkyCar take it as their Config
-- (SkyCarTypes.Config). Distances are studs, times seconds, angles degrees and glow levels 0 to 1; an answer is
-- docs/prompts/68-sky-car.md's.
-- The cars' thruster glows (the recipes' palette name ThrusterGlow, Kit.Palette's swatch of that name, brief 68 item
-- 60): the colour the accepted Lens artifact's preview gives the glow in flight (brief 68 item 76; its recipes are
-- docs/detail-notes/68/sky-car-lens-recipes.json), its brightest, so the built look the runtime fades by level
-- (SkyCarMotion)
Kit.Finish.ThrusterGlow = { M.Neon, Kit.Palette.ThrusterGlow[2] }
do
	-- the lift from HoverLow to the climb top, and the descent from the far climb top with its half turn
	local liftTime, descentTime = 3, 4
	Kit.SkyCar = table.freeze({
		-- the names other areas share (docs/detail-notes/68/proposals.md); sky-car's own are in SkyCarNames
		Names = table.freeze({
			PadTag = "DalbitSkyCarPad", -- a pad's Attachment (runtime.md "Pads")
			SeatTag = "DalbitSkyCarSeat", -- every Seat in a sky car (built at server start, outside the Building)
			CarFolder = "DalbitSkyCars", -- Workspace's folder of the cars, outside every Kit.Seats root
			PostTag = "DalbitSkyCarPost", -- a bay staff post's Attachment (proposals.md (b))
			BayAttribute = "Bay", -- a pad's or post's bay key (proposals.md)
			RoleAttribute = "Role", -- a pad's or post's role (proposals.md (b))
			-- the car's template in ServerStorage: Build/SkyCar builds it at edit time, SkyCarBuild clones it per Home pad
			Template = "DalbitSkyCarTemplate",
		}),
		-- the cars' collision groups and the walk out of a seat, set at server start by the runtime
		-- (ServerScriptService.DalbitSkyCar.SkyCarBodies, their one owner; brief 69 item 73, brief 75)
		Bodies = table.freeze({
			-- the underside (the shell, nozzles, leg struts and pads) never meets a character: people never hold a car
			-- off; the interior (every other collidable part but the cabin floor) never meets a leaving character
			Groups = table.freeze({
				Underside = "SkyCarUnderside",
				Interior = "SkyCarInterior",
				Characters = "Characters", -- every player's and NPC's character
				Leaving = "SkyCarLeaving", -- a character just out of a sky car seat
			}),
			-- seconds a character out of a seat passes through the interior (brief 75: "about 2 s"), and how often it is
			-- checked again while it still overlaps the interior after that (sky-car's choice)
			LeaveWindow = 2,
			LeaveRecheck = 0.25,
		}),
		-- the invisible Root helper's box (studs): it neither shows, collides nor is queried, so any size serves
		RootSize = Vector3.new(1, 1, 1),
		Seats = 6, -- the seats in a car (answer 3)
		SeatsPerBench = 3, -- two benches of three (answer 21)
		Legs = 4, -- the landing legs (answer 29)
		Nozzles = 4, -- the vectoring nozzles (items 55-56 in docs/prompts/68-sky-car.md)
		Thrusters = 2, -- the cruise thrusters, one at each end; the trailing one pushes (items 55-56, 70-72)
		SinkTime = 1.5, -- the sink from HoverHigh to HoverLow and the rise back (answer 15; sky-car's choice)
		Countdown = 5, -- from the first RIDE to take-off (answer 23)
		-- a docked car's Root (its ground under its centre, the leg pads' soles) over its pad with nobody near (answer
		-- 15; sky-car's choice, runtime.md)
		HoverHigh = 3,
		HoverLow = 0.5, -- its Root over the pad when settled for boarding (answer 15; sky-car's choice, runtime.md)
		BoardReach = 16, -- a player this near a docked car settles it to HoverLow (answer 15; sky-car's choice)
		Climb = 30, -- a pad's climb without its own Climb (item 58; site-and-route.md section 3c)
		-- the glide's handles, a share of the climb tops' distance (item 58; site-and-route.md section 3c)
		TangentShare = 0.6,
		-- the whole flight, lift-off to settled with its eased ends, whatever its pads: the glide takes what the lift
		-- and the descent leave (answers 10 and 58: "about 25 s")
		FlightTime = 25,
		-- the glide's height eases in and out over this share of its plan length at each end, linear between: a steady
		-- descent (item 58; site-and-route.md section 3c)
		EaseShare = 0.15,
		LiftTime = liftTime, -- the vertical lift's time (answer 10's ride; sky-car's choice, runtime.md)
		DescentTime = descentTime, -- the vertical descent's time (answer 10's ride; sky-car's choice, runtime.md)
		BankGain = 2, -- bank per stud/s/s of lateral acceleration (answer 10; sky-car's choice, runtime.md)
		BankMax = 12, -- the most bank: gentle (answer 10; sky-car's choice, runtime.md)
		Dwell = 10, -- an empty car's wait on an Arrival pad before it flies home (answer 7; sky-car's choice)
		StrandTimeout = 60, -- riders still seated on an Arrival pad are set out after this (sky-car's choice)
		BeltTime = 0.5, -- a lap belt's buckle (answer 30; sky-car's choice, runtime.md)
		DoorTime = 0.8, -- a door's close or open: closed for flight (item 59; sky-car's choice, runtime.md)
		LegTime = 1.2, -- the legs' fold (answer 29; sky-car's choice, runtime.md)
		LegsBelow = 6, -- the legs are down within this height of the pad (answer 29; sky-car's choice, runtime.md)
		GlowIdle = 0.15, -- the nozzles' exhaust glow while docked (items 55-56; sky-car's choice)
		GlowCruise = 0.4, -- their glow in the glide (items 55-56; sky-car's choice)
		GlowSwell = 1, -- their glow at take-off and landing, the brightest (items 55-56; sky-car's choice)
		ThrustIdle = 0, -- the cruise thrusters' glow while docked: off (items 55-56; sky-car's choice)
		ThrustCruise = 0.8, -- the trailing one's glow in the glide; the leading one idles (items 55-56, 70-72)
		ThrustSwell = 0.3, -- their glow at take-off and landing, the nozzles' turn (items 55-56; sky-car's choice)
		GlowTime = 0.6, -- the glows' and thrusts' swing across their full range (items 55-56; sky-car's choice)
		SwivelGain = 4, -- a nozzle's degrees per stud/s/s of glide acceleration (items 55-56; sky-car's choice)
		SwivelTime = 0.5, -- a nozzle's swing from straight down to its pod's RigRangeDeg (items 55-56; sky-car's choice)
		-- the thruster loop (Thrust, below) follows the nozzles' glow from GlowIdle to GlowSwell, so it swells at
		-- take-off and landing (answer 37; items 55-56; sky-car's choice, runtime.md)
		VolumeLow = 0.2, -- its volume at GlowIdle
		VolumeHigh = 0.8, -- its volume at GlowSwell
		PitchLow = 0.9, -- its playback speed at GlowIdle
		PitchHigh = 1.2, -- its playback speed at GlowSwell
		-- the pad's edge lights' swing across their full range: they rise as a car descends onto the pad and fall
		-- after touchdown (answer 34; sky-car's choice, runtime.md "Sound ... and lights")
		PadGlowTime = 2,
		-- the deck spots a rider is set out on (SKIP, the strand timeout): their row's distance behind the pad's centre
		-- toward the lobby and their spacing. Placeholders until the car and bay geometry are accepted (answer 1;
		-- sky-car's choice, runtime.md "The rider")
		ExitBack = 14,
		ExitGap = 3,
		-- the trim's lamps and plate (brief 69 items 36, 37, 64 and 72; docs/detail-notes/68/item64-design.md;
		-- SkyCarNames.Part.Lamps, .Landing and .Plates). A light's spec is its look at level 1: Build/SkyCar builds it
		-- disabled at that Brightness, and the runtime enables it above level 0 at the level times it
		Lamps = table.freeze({
			-- each Head's SpotLight on its outward face: a car's beams, as far as the engine reaches (SpotLight's
			-- largest Range)
			Head = table.freeze({ Color = Kit.LightColorLed, Brightness = 4, Range = 60, Angle = 45, Shadows = true }),
			-- each Tail's PointLight: a dim red glow round the lamp
			Tail = table.freeze({ Color = Kit.LightColorRed, Brightness = 0.6, Range = 6, Shadows = false }),
			-- runtime only (no Build or context constructor reads them): the levels the pilot's ends take, the faced
			-- end's heads and the far end's tails (item 37), the swap cross-fading over GlowTime
			HeadLevel = 1,
			TailLevel = 0.4,
		}),
		-- the warm landing light under the belly's centre (item 36): its Lens's SpotLight, shining down
		Landing = table.freeze({
			Light = table.freeze({ Color = Kit.LightColor, Brightness = 2, Range = 16, Angle = 75, Shadows = true }),
		}),
		-- the tail plate's screen (item 72: VIP or STAFF in brass above the pilot's name in LED white): its SurfaceGui's
		-- pixels per stud, the lift buttons' (the plate is a few studs wide and read up close), and its spacing in
		-- Kit.Display's Unit, the lift displays' (Kit.Lifts.Display): Margin inside the face's edge, Pad inside each of
		-- its two one-line sections, Gap between them, and each section's line (WordLine the word's, PilotLine the
		-- name's). The face's height at Pps holds exactly the margins, the two lines with their pads and the gap
		Plate = table.freeze({
			Pps = Kit.Lifts.Button.pps,
			Margin = Kit.Lifts.Display.margin,
			Pad = Kit.Lifts.Display.pad,
			Gap = 2 * Kit.Display.Unit,
			WordLine = 15 * Kit.Display.Unit,
			PilotLine = 24 * Kit.Display.Unit,
		}),
		-- the prompt's and the HUD's words, upper case (Kit.Display's text)
		Words = table.freeze({
			RideTo = "RIDE TO %s", -- the prompt with one destination: the bay's name (answer 13)
			Ride = "RIDE", -- the prompt with several destinations: it opens the pick card (item 45)
			Leaving = "LEAVING IN %d", -- the countdown's seconds left (answer 23)
			RideNow = "RIDE NOW", -- a seated rider's go at once (answer 23)
			Skip = "SKIP", -- a rider's arrive at once (answer 1)
			-- Holding: the destination's Arrival pad is taken (item 46; the director's HUD calls in the brief)
			Waiting = "WAITING FOR PAD",
		}),
		-- the seated rider's panel (SkyCarHud; item 73's boards, docs/ui-spec/sky-car-hud/): its words beside Words',
		-- its clock and a press's longest pending look; its place and look are the lift slot's (Kit.Lifts.Hud,
		-- Kit.Display)
		Hud = table.freeze({
			Words = table.freeze({
				Leaving = "LEAVING IN", -- the countdown's label; its seconds stand in the clock's slot
				Arriving = "ARRIVING IN", -- the flight's label; the time to touchdown stands in the clock's slot
				Landed = "LANDED",
				-- a seated rider in a resting car who hasn't flown, until the countdown starts (item 84)
				Boarding = "BOARDING",
				-- results in the label's place (the house result words, as BUY FAILED)
				SkipFailed = "SKIP FAILED",
				RideFailed = "RIDE FAILED",
				Pick = "SKY CAR", -- the pick view's title: the vehicle's one word (answer 13)
			}),
			Clock = "%d:%02d", -- the clock: minutes and seconds
			-- seconds a press shows pending at most while the panel shows no change: the server's longest answer, a
			-- SKIP's wait for the destination to stream in
			PendingMax = Kit.Lifts.ArrivalLoadMax,
			-- seconds a result (SKIP FAILED, RIDE FAILED, a pick row's Notice) holds before the panel is back (the
			-- boards' Main R12 and Metrics section 8)
			SkipFailHold = 3,
		}),
		-- the sounds, existing Kit.Sound.Assets takes (answer 37: no new uploads)
		Thrust = Kit.Sound.TaxiHum.sounds, -- the taxis' hum, swelling at take-off and landing (answer 37; items 55-56)
		Chime = "LiftDing", -- the chime at RIDE and at docking: the lifts' soft synth chime (answer 37)
		Wind = "Gusts", -- the riders' wind in flight: the portal's low blustery gusts (answer 37)
		-- the remote's verbs' gaps per player, keyed as SkyCarNames.Verb (sky-car's choice, runtime.md "The remote")
		Limits = table.freeze({
			Pick = 0.5, -- a destination picked on the card
			Go = 0.5, -- RIDE NOW
			Skip = 1, -- SKIP
		}),
		-- the player-flown car's flight (brief 69; SkyCarFlight, the pilot's client): every number its pure step reads.
		-- The cruise speed is CruiseShare times the fleet's speed (answer 12, item 70), the fleet's derived at server start
		-- from the fleet's routes (SkyCarFlight.cruise) and published with the limits (SkyCarLimits); the rest are
		-- sky-car-69-flight's choices
		Flight = table.freeze({
			CruiseShare = 1.5, -- the player's cruise as a share of the fleet's glide speed (item 70); the fleet's cars keep theirs
			Boost = 2, -- the run key's (BOOST's) share of the cruise speed: "roughly doubles it" (answer 12)
			Accel = 12, -- studs/s/s the car speeds up toward the stick's speed
			Brake = 18, -- studs/s/s it slows toward a lower speed, hands off included (answer 30: it slows to a stop)
			Climb = 16, -- studs/s up or down while UP or DOWN is held (BOOST scales it too)
			ClimbAccel = 24, -- studs/s/s the climb rate swings toward its target
			TurnRate = 60, -- degrees/s of yaw at a full turn input
			TurnEase = 0.25, -- seconds: the yaw rate's time constant toward the input's
			LeanGain = 1.5, -- degrees of lean per stud/s/s of turning (lateral) acceleration (answer 3)
			LeanMax = 15, -- the most lean, degrees
			PitchGain = 0.5, -- degrees the nose dips per stud/s/s of forward acceleration (rises braking)
			PitchMax = 6, -- the most pitch, degrees
			BobHeight = 0.4, -- studs: the hover's gentle bob either side of its held height (answer 30)
			BobPeriod = 4, -- seconds: one bob
			HoldGain = 2, -- per second: how fast a hands-off car closes on its held height (and on a limit it crossed)
			CeilingAbove = 100, -- studs above the tallest tower's top: the ceiling (answer 28: "just above")
			EdgeBeyond = 200, -- studs past the built city's outermost footprint: the edge (answer 28)
			LimitEase = 120, -- studs inside a limit over which the outward speed eases to a stop (answer 28)
			-- gusts (answer 39): from GustFrom studs above the surface below, full by GustFull, scaled by the weather
			-- (0 dry, 1 a full shower; a storm counts as full)
			GustFrom = 150,
			GustFull = 400,
			GustSpeed = 3, -- studs/s of sideways push at full gust
			GustRock = 3, -- degrees of rock at full gust
			GustPeriod = 7, -- seconds: the gust's slow wave (a second wave runs at GustPeriod times the golden ratio)
			-- bump and slow (answer 8): a sudden drop in speed of BumpKick studs/s against the commanded way is a hit
			BumpKick = 8,
			Bounce = 0.4, -- the share of the hit speed sent back out along the hit's normal
			BumpSlow = 0.35, -- the speed share left just after a hit; it recovers over BumpRecover
			BumpRecover = 1.5, -- seconds
			BumpGap = 0.5, -- seconds after a hit before another counts (one jolt, one sound)
			ExitDrop = 6, -- studs: the surface below within this is low enough to step out (answers 18, 46)
			LandHeight = 1, -- studs: a still car this near the surface below has landed
			-- studs above the surface below over which a descent eases, down to SettleSpeed studs/s, so the car settles
			-- onto the ground rather than striking it (answer 14)
			SettleEase = 10,
			SettleSpeed = 0.5,
			StillSpeed = 1, -- studs/s: slower than this the car is stopped (answer 13: boarding while stopped)
			-- the descent onto a deck's edge (items 68, 69 and 73), read by casts under each leg pad's footprint and each
			-- hull cell's: surfaces within LegLevel studs of one another are one deck (a sill or a curb, never a guard's
			-- rail). While a pad or a cell is off the deck (a rail, a lower surface or nothing), the leg soles hold
			-- HoldAbove studs over the highest surface under any of them (the house balustrade plus a stud, so the belly
			-- clears a guard it straddles) and the car eases toward the pads and cells over deck at EaseSpeed studs/s
			LegLevel = 1,
			HoldAbove = Plan.BALUSTRADE_H + 1,
			EaseSpeed = 4,
			-- the people (players' and NPCs' characters) one footing or height cast looks past (item 73); each stays
			-- excluded, so more are passed over the next frames
			ProbePeople = 4,
			RoofAbove = 60, -- studs a landing surface stands over the street to count as a rooftop (answer 38's goal)
			HeightProbe = 800, -- studs the height ray looks down; farther reads as this
			-- studs above Root the height ray starts, so a car resting on a surface (Root at its soles) still finds it
			ProbeLift = 2,
			TrafficBelow = 40, -- studs: below this height the glue looks for the street's cars (answer 15)
			ForceAccel = 60, -- studs/s/s of drive force beyond gravity: the drive's MaxForce per unit of mass
			AlignResponse = 25, -- the orientation drive's AlignOrientation.Responsiveness
			-- the pilot's keys and gamepad buttons, Enum.KeyCode names (answers 33, 34, 44, 45): E and RT climb, Q and LT
			-- descend, Shift and the left stick's click boost, L locks, Space and B exit; W and S or the up and down arrows
			-- move forward and back, A and D or the left and right arrows turn, and the left stick (Stick) does both,
			-- resting under StickDeadzone (the house's pad rest, photo mode's). Runtime only: no Build or context
			-- constructor reads them (SkyCarPilotInput)
			Keys = table.freeze({
				Up = table.freeze({ "E", "ButtonR2" }),
				Down = table.freeze({ "Q", "ButtonL2" }),
				Boost = table.freeze({ "LeftShift", "RightShift", "ButtonL3" }),
				Lock = table.freeze({ "L" }),
				Exit = table.freeze({ "Space", "ButtonB" }),
				Forward = table.freeze({ "W", "Up" }),
				Back = table.freeze({ "S", "Down" }),
				Left = table.freeze({ "A", "Left" }),
				Right = table.freeze({ "D", "Right" }),
				Stick = table.freeze({ "Thumbstick1" }),
				StickDeadzone = Kit.PhotoMode.PadDeadzone,
			}),
		}),
		-- a piloted car's moving parts on every client (brief 69 item 14; SkyCarFlown and SkyCarPose, read from its Root
		-- with Flight's thresholds). Runtime only: no Build or context constructor reads it (sky-car-69-motion's choice)
		Flown = table.freeze({
			-- studs/s at which an airborne piloted car's exhaust glow reaches GlowSwell from GlowCruise at a hover, so
			-- the glow and the hum that follows it rise with speed (items 22 and 36)
			GlowSpeed = 60,
		}),
		-- a fleet car steering round a player's car (brief 69 item 17, "Fleet steers around"; SkyCarSteer, the server's
		-- SkyCarSteering). Runtime only: no Build or context constructor reads it (sky-car-69-motion's choice)
		SteerRound = table.freeze({
			LookEvery = 0.5, -- seconds between one fleet car's looks ahead for a player's car
			LookAhead = 6, -- seconds of its planned flight it looks ahead
			LookStep = 0.5, -- seconds between the planned poses it checks within LookAhead
			PassReach = 40, -- studs apart flat within which a player's car is in its way
			PassClear = 25, -- studs of height it passes a player's car by
			PassMost = 40, -- the most studs it eases up or down off its route
			PassFloor = 20, -- studs: it never eases down below this height over the nearer pad
			PassEase = 3, -- seconds one ease up, down or back onto its route takes
			EaseLead = 0.3, -- seconds after the server's decision an ease begins, so every client has it before it starts
			EaseSettle = 4, -- studs a new decision must differ from the ease under way to replace it
		}),
		-- server glue (sky-car-server)
		-- a car Model's name before its number, the n-th Home pad in SkyCarPads.homes' order (runtime.md "The cars")
		CarName = "SkyCar",
		-- studs from a player to the RIDE prompt on the car's RideAt (its MaxActivationDistance): the lift call
		-- panels' reach, so a player at the car's sill reaches it (sky-car-server's choice)
		PromptDistance = Kit.Lifts.CallDistance,
		-- studs past each seat's centre's distance to its nearer RideAt that a car's RIDE prompt reaches, so a seated
		-- rider reaches it too (SkyCarSpots.reach over the built car's seats and RideAts; the prompt reaches at least
		-- PromptDistance): it covers a seated character's root, which stands over its seat's centre, with slack
		-- (sky-car-states' choice)
		PromptMargin = 2,
		-- seconds a SKIP waits at most for the destination to stream in around the rider before it moves them: the
		-- lifts' bound on an arrival's load (runtime.md "The rider"; sky-car-server's choice)
		StreamWait = Kit.Lifts.ArrivalLoadMax,
		-- studs from a held seat's centre out past the car's side to an NPC guest's board point (proposals.md (b)).
		-- A placeholder until the car's design is accepted (sky-car-server's choice)
		BoardOut = 5,
		-- client glue (sky-car-client)
		-- the pads' edge lights, tagged by the bay build (runtime.md "Sound ... and lights"; answer 34): each a Light
		-- carrying its pad's Bay, Role and Pad index
		PadLightTag = "DalbitSkyCarPadLight",
		-- an edge light's brightness at full padGlow, as a multiple of its built brightness, which is its rest (answer
		-- 34: they brighten as a car lands; sky-car-client's choice)
		PadLightPeak = 3,
		-- the camera in the car's frame (item 54): its undo step this far before Enum.RenderPriority.Camera and its apply
		-- step this far after, outside Kit.Food.Tipsy.Fx's (RenderUndo, RenderApply) and so outside the lift rumble's and
		-- ECLIPSE's shake, so the car's rotation is the outermost frame and every offset nests and undoes exactly
		CameraUndo = Kit.Food.Tipsy.Fx.RenderUndo + 1,
		CameraApply = Kit.Food.Tipsy.Fx.RenderApply + 1,
		-- the pilot's chase view (brief 69 items 19 and 68; SkyCarCameraMath.chase, SkyCarCamera). Runtime only: no Build
		-- or context constructor reads it (sky-car-69-fix5's choice)
		ChaseView = table.freeze({
			BehindHull = 4, -- studs behind the hull's rear bound, beyond its half-length, the camera stays at least
			OverHull = 3, -- studs over the hull's top (as its most lean lifts it) the camera stays at least
			LookDownMin = 8, -- degrees down the chase looks at least, from the player's own pitch
			LookDownMax = 60, -- degrees down it looks at most
			-- studs from the camera to its focus under which the zoom is the seat view: the house camera's first-person
			-- threshold (the PlayerModule's BaseCamera FIRST_PERSON_DISTANCE_THRESHOLD)
			SeatZoom = 1,
			HeadingEase = 0.35, -- seconds: the chase heading's time constant toward the pilot's facing
		}),
		-- the emitters' roll-off: the thruster loop as the taxis' hum (answer 37: the city's flying craft sound alike),
		-- the chime as the lifts' chime, whose take it is
		ThrustRoll = Kit.Sound.TaxiHum,
		ChimeRoll = Kit.Sound.Zones[Kit.Lifts.HumZone],
		-- the bay bar (sky-car-bar; brief 68 item 47, proposals (d)): the bay's tablet place, its key and the one bay whose
		-- bartender works its lane (Kit.Npc.Staff's zones)
		Bar = SKY_CAR_BAR,
		-- the car's mass (brief 69 item 92's note; SkyCarBuild.assemble): the collision hull carries it all at one
		-- density, every other part and a seated rider massless, so a pilot's flight sees the same assembly mass
		-- whoever rides. Roblox mass units (sky-car-69-assembly's choice; Play confirms the hull's density stays inside
		-- the engine's range)
		Piloted = table.freeze({
			Mass = 600,
		}),
		-- the player-flown cars' screens (brief 69; the boards docs/ui-spec/player-sky-car/ at sky-car-69-boards 78423e104):
		-- the pilot HUD, the MOON menu's VIP tab, the staff panel's SKY CARS section and the indoor marker. Words are upper
		-- case (Kit.Display's text); runtime only, no Build or context constructor reads it
		Screen = table.freeze({
			-- metres in one stud, the house's scale (an avatar is Kit.HallGear.AvatarMetres tall): the readouts' M and M/S
			MetersPerStud = 1 / Kit.HallGear.StudsPerMetre,
			-- the clearance line shows only on a probe hit within this many studs below Root, a landing aid (HEIGHT reads
			-- the altitude over the street with no ray)
			ClearanceReach = 300,
			Words = table.freeze({
				Title = "SKY CAR",
				-- the pilot HUD's state word, one at a time; BOOST is also the touch button's
				Hover = "HOVER",
				Climb = "CLIMB",
				Descend = "DESCEND",
				Cruise = "CRUISE",
				Boost = "BOOST",
				Up = "UP",
				Down = "DOWN",
				Speed = "SPEED",
				Height = "HEIGHT",
				SpeedFormat = "%d M/S",
				HeightFormat = "%d M",
				ClearanceFormat = "%d M BELOW", -- the clearance to the surface below Root (the probe's hit)
				Lock = "LOCK",
				Locked = "LOCKED",
				Exit = "EXIT",
				TooHigh = "TOO HIGH", -- EXIT pressed up high (item 53)
				TurnBack = "TURN BACK", -- at a limit (item 28)
				-- the VIP tab (its tab word is Kit.MoonPanel's Tab_Vip)
				Summon = "SUMMON SKY CAR",
				SendAway = "SEND AWAY",
				GetVip = "GET VIP",
				VipOnly = "VIP ONLY",
				CarSentAway = "CAR SENT AWAY",
				-- the staff panel's SKY CARS section
				SkyCars = "SKY CARS",
				OutFormat = "%d OUT",
				RidersFormat = "%d / %d", -- riders aboard of the car's seats
				SendAwayAsk = "SEND AWAY?",
				No = "NO",
				Yes = "YES",
				Sent = "SENT",
				NoCarsOut = "NO CARS OUT",
				-- the indoor marker's label: the car's distance in metres
				MarkerFormat = "SKY CAR %d M",
			}),
			-- a refused verb's result words, keyed as SkyCarPilotNames.Reason (the glue's Failed reply)
			Failed = table.freeze({
				NoAccess = "VIP ONLY",
				Cooldown = "WAIT",
				NoSpot = "NO OPEN SPOT",
				Busy = "CAR BUSY",
				NotYours = "NOT YOURS",
				NoCar = "NO CAR",
				TooHigh = "TOO HIGH",
				Moving = "CAR MOVING",
				Full = "CAR FULL",
				Locked = "SEATS LOCKED",
			}),
			TooHighHold = 2, -- seconds the TOO HIGH toast shows (Parts section 6)
			ResultHold = 3, -- seconds a result Notice (CAR SENT AWAY, a refusal) and a staff row's SENT hold
			-- the touch layout's control sizes, px at Kit.Display.ReferenceHeight (Parts section 1)
			ColumnWidth = 29 * Kit.Display.Unit, -- UP, DOWN and BOOST
			PairWidth = 22 * Kit.Display.Unit, -- LOCK and EXIT, top right
			-- the longest text the readouts and the pilot's name can hold, for the panel's width to fit: Roblox's display
			-- name limit, and the digits of a speed and of a height (the boards' worst case: 128 M/S, 742 M)
			NameLength = 20,
			Digits = table.freeze({ Speed = 3, Height = 4 }),
			-- Roblox's touch thumbstick zone, as shares of the screen's width and height from its left and bottom (the
			-- boards' dashed box): the touch layout keeps its toast and column clear of it
			ThumbShare = table.freeze({ W = 0.4, H = 2 / 3 }),
			-- the pilot panel's width, wide enough for a Half button's words and key cap (the boards' Pilot 1: 288)
			PanelWidth = 288,
			-- the readout pill's divider rule (the boards' 22 percent Led) and the phone buttons' glass over the world
			-- (the boards' 95 percent): Roblox transparency
			-- the staff rows' columns and name line, px at ReferenceHeight (Staff 1 to 5): the plate's and the riders' columns
			-- and the line of the pilot's name; a row's action is Kit.Display.RowActionWidth wide
			Staff = table.freeze({
				PlateWidth = 16 * Kit.Display.Unit,
				RidersWidth = 11 * Kit.Display.Unit,
				LineHeight = 5 * Kit.Display.Unit,
			}),
			DividerTransparency = 0.78,
			FloatTransparency = 0.05,
		}),
		-- the player-flown cars' rules (brief 69; SkyCarPilotRules and SkyCarPilots take this table as their Config).
		-- Runtime only: no Build or context constructor reads it
		Pilot = table.freeze({
			-- seconds a player's car waits, hovering and reserved for its pilot, with nobody aboard before it flies
			-- off (answer 11: "after two minutes empty")
			ReserveTime = 120,
			SummonCooldown = 30, -- seconds from one SUMMON SKY CAR to the next, per player (answer 26: "about 30")
			-- the tail plate's word (answers 16 and 24), keyed as SkyCarPilotRules.Plate; the staff panel's rows show it
			-- too (answer 48)
			Plates = table.freeze({ Vip = "VIP", Staff = "STAFF" }),
			-- the server glue (SkyCarPilotServer and its parts; sky-car-69-glue's choices)
			CarName = "PilotCar", -- a player car Model's name before its registry number
			-- the pilot remote's verbs' gaps per player, keyed as SkyCarPilotNames.Verb (SkyCarPilotRemotes)
			Limits = table.freeze({
				Summon = 1,
				SendAway = 1,
				Lock = 0.3,
				Unlock = 0.3,
				Exit = 0.5,
				Flew = 1,
				Touchdown = 1,
				Section = 0.5,
				Rows = 1,
			}),
			-- the FLY prompt (answer 35: "a short hold"): its hold in seconds, and its key and gamepad button, apart
			-- from RIDE's (the engine's default key and button), so a player in reach sees both. Enum.KeyCode names
			FlyHold = 0.5,
			FlyKey = "F",
			FlyPad = "ButtonY",
			Words = table.freeze({ Fly = "FLY" }), -- the FLY prompt's text; RIDE's is Kit.SkyCar.Words.Ride
			-- the sky point a car drops in from (answer 23: "drops from high above") and flies off to (answers 11 and
			-- 31): SkyHeight studs over the spot and SkyOut studs out across, a SkyCarPath flight either way
			SkyHeight = 300,
			SkyOut = 400,
			-- the scripted moves' whole times in seconds (SkyCarPilotPlace.moveConfig keeps the car's LiftTime and
			-- DescentTime, so each is those two plus its glide; the fleet's FlightTime is untouched). Brisk, since the
			-- player waits on them (items 23, 27, 31). A summoned car's drop-in: the lift's turn, a short dive across
			-- SkyOut and down from SkyHeight, then the descent's slow settle beside the player
			DropTime = liftTime + descentTime + 4,
			-- a set-down or a sink: the lift's still turn, a short drop straight down to the surface, the settle
			SetDownTime = liftTime + descentTime + 3,
			-- a fly-off: the lift up from the spot, a longer climb out across SkyOut and up to SkyHeight, the ease
			FlyOffTime = liftTime + descentTime + 5,
			-- studs straight up from the player's head that a collidable part makes them indoors (answer 9)
			IndoorsProbe = 60,
			-- studs between the car's side and the player it settles beside (answer 9: "settles next to the player")
			BesideMargin = 3,
			-- studs of air kept round a player car by a fleet replacement's approach (item 68: it never pushes one),
			-- past the two hulls' own room (their footprint's diagonal, their height): the doors swung open and a stride
			ApproachMargin = 4,
			-- the open-spot search round a point (answer 9: "the nearest open spot outside"): rings SpotStep studs
			-- apart out to SpotReach
			SpotStep = 12,
			SpotReach = 120,
			-- the sky-point bearings tried round a spot, the way out from the player first (item 69): a drop-in whose
			-- corridor a canopy or a tower blocks tries the next, so the car glides in under an overhang where the air
			-- is open. Eight: an eighth of a turn apart
			SkyBearings = 8,
			-- the least up-component of a surface's normal a car settles on (answer 14: flat open ground): about 25
			-- degrees of slope, so a deck, a plaza or a sidewalk's camber, never a wall or a pitched roof
			FlatNormal = 0.9,
			-- studs a set out rider stands past the boarding point, out from the car (answers 27 and 31)
			ExitOut = 3,
			-- seconds a seat request waits for the pilot's character to sit before the car counts as left (answer 11)
			SitWait = 1,
		}),
	})
	assert(
		Kit.SkyCar.FlightTime > Kit.SkyCar.LiftTime + Kit.SkyCar.DescentTime,
		"Kit.SkyCar: FlightTime leaves no time for the glide"
	)
	assert(
		Kit.SkyCar.Flight.HoldAbove > Kit.SkyCar.Flight.LandHeight + 2 * Kit.SkyCar.Flight.BobHeight,
		"Kit.SkyCar.Flight: a car held off a deck's edge would read as landed"
	)
	for _, key in { Kit.SkyCar.Chime, Kit.SkyCar.Wind } do
		assert(Kit.Sound.Assets[key] ~= nil, "Kit.SkyCar: no asset " .. key)
	end
end

-- the seats whose riders the updraft never catches, carries, nets or sets down (Kit.Updraft, brief 68 (c);
-- UpdraftRules.exempt): a sky car's, which fly out past every guard. Set here, after Kit.SkyCar
Kit.Updraft.ExemptSeatTags = { Kit.SkyCar.Names.SeatTag }

-- NPC parties by sky car (brief 68 (b), answer 39: "now and then"; LifeSkyCar, SkyCarPartyRules): the share of arriving
-- and of leaving parties that take a car between the Sky Garden's bay and MOONLIGHT's, while both bays are built and a
-- car is free; the bays' keys (their pads' and posts' Bay); the bay host's role (the stand's post's Role, as
-- LifeSkyCar matches it: LifeNames.Role.Host, which studio/npc/tests/kit.luau holds it to, held here so the bays' build
-- reads it statically); the bay staff's post key (Kit.Npc.Staff's bay entries);
-- a trip's limits, each an existing wait (the walk's patience to the board points, a lift call's wait from go to
-- Landed: past either the party takes the lift); an arrival's own deadline in Arrive (LifeArrive.arriveStep), the
-- trip's two limits ahead of the house's whole arrival, so a car party that falls back to the lift still has the
-- lift's; and the tea attendant's route's keep-out, half an aisle (studs) either side of its legs, which also pulls the
-- park's door point in from its guard. Runtime only: no Build or context constructor reads it.
do
	local N = Kit.Npc
	N.SkyCar = table.freeze({
		ArriveShare = 0.2,
		LeaveShare = 0.2,
		HouseBay = SKY_CAR_BAR.Bay,
		ParkBay = "SkyGarden",
		HostRole = "Host",
		Post = SKY_CAR_POST,
		BoardLimit = N.WalkPatience,
		RideLimit = N.LiftWait,
		ArriveLimit = N.WalkPatience + N.LiftWait + N.ArriveLimit,
		KeepOut = N.AisleGap,
	})
	assert(
		N.SkyCar.RideLimit >= Kit.SkyCar.SinkTime + Kit.SkyCar.FlightTime,
		"Kit.Npc.SkyCar: RideLimit is shorter than the car's settle and flight"
	)
end

return Kit
