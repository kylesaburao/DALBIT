--!strict
-- Kit.Palette: the house's finishes, built-in materials only, one swatch per name. Each swatch is
-- { material, colour, Transparency?, Reflectance? }. The Palette is frozen (the user): values change only with the
-- user's yes. Kit re-exports this module as Kit.Palette; read it through Kit.
-- The one copy of the values. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that
-- copy's `require(script.Parent.KitPalette)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit)
-- reach it through the forwarder ServerStorage.DalbitBuild.KitPalette (studio/build/KitPalette.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitPalette. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitPalette.luau in the project folder.
local M = Enum.Material
local rgb = Color3.fromRGB

export type Swatch = { [number]: Enum.Material | Color3, Transparency: number?, Reflectance: number? }

local Palette: { [string]: Swatch } = {
	Stone = { M.Limestone, rgb(214, 204, 186) }, -- warm stone floor
	Paving = { M.Limestone, rgb(200, 192, 178) }, -- portal paving
	Oak = { M.Wood, rgb(212, 188, 152) }, -- pale oak
	Walnut = { M.Wood, rgb(104, 74, 52) },
	Concrete = { M.Concrete, rgb(158, 153, 145) }, -- raw board-formed concrete
	BlackStone = { M.Slate, rgb(52, 49, 46) },
	Brass = { M.Metal, rgb(181, 146, 88) },
	Stainless = { M.Metal, rgb(176, 178, 178) },
	Glass = { M.Glass, rgb(196, 210, 214), Transparency = 0.75 },
	Fin = { M.Metal, rgb(92, 84, 74) }, -- dark bronze
	Hood = { M.SmoothPlastic, rgb(26, 25, 24) }, -- matte black
	Lawn = { M.Grass, rgb(98, 124, 72) },
	Fabric = { M.Fabric, rgb(232, 224, 208), Transparency = 0.15 }, -- cabana cream
	Glow = { M.Neon, rgb(128, 106, 82) }, -- recessed diffusers only; low value so it never reads as neon
	Ember = { M.Neon, rgb(200, 72, 28) }, -- under a dark grate only: a deep orange glow
	Grate = { M.Metal, rgb(40, 38, 36) },
	Invisible = { M.SmoothPlastic, rgb(255, 255, 255), Transparency = 1 },
	Charcoal = { M.Concrete, rgb(86, 82, 78) }, -- lower floor (HWA, UMBRA) walls and ceiling
	Black = { M.SmoothPlastic, rgb(18, 18, 18) }, -- ECLIPSE walls, ceiling and floor: matte black
	Water = { M.Glass, rgb(20, 22, 24), Reflectance = 0.3 }, -- dark still water: opaque, reflective
	Bark = { M.Wood, rgb(70, 60, 52) }, -- tree trunks and branches
	Foliage = { M.LeafyGrass, rgb(92, 116, 64) }, -- tree canopies and planting
	Ceramic = { M.SmoothPlastic, rgb(236, 232, 224) }, -- tableware
	Beef = { M.Marble, rgb(160, 60, 62) }, -- food: colour comes from fire, food and plants
	Pork = { M.Marble, rgb(222, 176, 164) },
	Greens = { M.SmoothPlastic, rgb(110, 150, 70) },
	Kimchi = { M.SmoothPlastic, rgb(190, 70, 40) },
	SojuGlass = { M.Glass, rgb(90, 150, 100), Transparency = 0.3 }, -- green soju bottles
	BrownGlass = { M.Glass, rgb(110, 70, 40), Transparency = 0.3 }, -- brown beer bottles
	Oxblood = { M.Fabric, rgb(92, 32, 34) }, -- unused since UMBRA went teal and gold (U4)
	LedWhite = { M.Neon, rgb(222, 228, 236) }, -- ECLIPSE and the stadium only: cool-white LED strips (F14, F16; brief 42)
	PolishedBlack = { M.Marble, rgb(24, 24, 26), Reflectance = 0.25 }, -- ECLIPSE dance pit: polished black stone (F15)
	TealVelvet = { M.Fabric, rgb(24, 78, 82) }, -- UMBRA seating (U4, U6)
	RoyalVelvet = { M.Fabric, rgb(30, 44, 112) }, -- UMBRA's second velvet: half its lounge clusters (5c3-27)
	Lacquer = { M.SmoothPlastic, rgb(22, 24, 30), Reflectance = 0.12 }, -- UMBRA walls, furniture frames, ceiling
	Crystal = { M.Glass, rgb(240, 232, 214), Transparency = 0.35 }, -- UMBRA chandelier drops
	Gold = { M.Foil, rgb(205, 168, 92) }, -- UMBRA's gold detailing only; Brass everywhere else
	EclipseGlass = { M.Glass, rgb(12, 12, 14), Reflectance = 0.25, Transparency = 0.5 }, -- tinted lower facade
	SmokedBronze = { M.Glass, rgb(92, 66, 42), Reflectance = 0.15, Transparency = 0.5 }, -- the glass bar's walls and door
	-- (brief 21 item 11, the user): warm dark bronze, the lit back-bar and
	-- the people inside still showing through
	UvViolet = { M.Neon, rgb(118, 64, 232) }, -- ECLIPSE only: the violet/UV accent (the door leak, the wash's violet)
	LaserRed = { M.Neon, rgb(255, 26, 52) }, -- ECLIPSE's: the rave's red, its energy accent (lasers, washes,
	-- pars, the halo's accents; the user's yes, brief 18 item 35).
	-- One exception outside ECLIPSE: UNBROKEN's signal red
	-- (Kit.Celeb.SignalRed: the fans' lightsticks, the LIGHTSTICK
	-- SODA's stirrer, the members' accents; brief 23 answer 9)
	BlueLed = { M.Neon, rgb(28, 58, 224) }, -- ECLIPSE only: the colour wash's deep blue on the head lenses
	-- (item 17), as dark as UvViolet so it glows, not whitens
	ClubLeather = { M.Leather, rgb(26, 24, 24) }, -- ECLIPSE seating only: black leather
	-- phase 5c2 (the user, item 7 and item 19; starting values, set at the values test in the place)
	CharcoalWool = { M.Fabric, rgb(62, 60, 58) }, -- HWA lower upholstery: darker than the Charcoal walls, warmer than Hood
	CognacLeather = { M.Leather, rgb(92, 58, 38) }, -- the reading nook's armchairs: a warm cognac against the charcoal
	ExitGreen = { M.Neon, rgb(40, 160, 90) }, -- exit signs only, small and dim: the one exception to no painted accents
	-- phase 5c3 (the user, items 7 and 23; starting values, shown at the end review)
	OatmealLinen = { M.Fabric, rgb(196, 182, 156) }, -- main-floor upholstery (item 7): a warm oatmeal, darker than the
	-- cabana cream so the seats read against the pale Oak
	Celadon = { M.SmoothPlastic, rgb(150, 178, 158), Reflectance = 0.15 }, -- celadon vases and small ceramics only
	-- (item 23): tilted cool so it still reads green under the 2800 K light
	SealRed = { M.SmoothPlastic, rgb(178, 40, 30) }, -- the calligraphy scrolls' seals (낙관) only (the user, brief 21
	-- item 18): a vermilion that still reads red in HWA's low light
	-- phase 6b1 (the user's yes to the frozen Palette, brief 22 point 3): the meat's four cooking tones per class, which
	-- the grill's client blends (FoodModels.tone). Raw is the class's Beef or Pork; the props keep Beef and Pork.
	-- Beef browns toward Bark and chars toward Hood; pork goes golden, then chars toward Hood.
	BeefRaw = { M.Marble, rgb(160, 60, 62) }, -- raw beef: the Beef value
	BeefBrowning = { M.Marble, rgb(140, 74, 58) }, -- beef searing: the red greying toward Bark
	BeefDone = { M.Concrete, rgb(98, 62, 46) }, -- beef done: a seared brown, still above Bark's value; Concrete's grain
	-- reads as a crust where Marble's white veins would read as cracks
	BeefBurnt = { M.Concrete, rgb(44, 34, 30) }, -- beef burnt: toward Hood's black, a trace of brown left
	PorkRaw = { M.Marble, rgb(222, 176, 164) }, -- raw pork: the Pork value
	PorkBrowning = { M.Marble, rgb(208, 156, 118) }, -- pork turning from pink to blond
	PorkDone = { M.Concrete, rgb(168, 112, 70) }, -- pork done: golden brown, in Concrete as BeefDone
	PorkBurnt = { M.Concrete, rgb(54, 40, 33) }, -- pork burnt: toward Hood's black
	-- brief 36 answer 5 (the user's yes to the frozen Palette): the HUD spec's photo plate near-black, for photo
	-- mode's plates only, in screen UI (Kit.Display.PlateSolid); never a part's finish
	PlateBlack = { M.SmoothPlastic, rgb(10, 11, 12) },
	-- brief 61 item 126 (the user's pick, a palette addition for the HUD only): a muted Robux green, a Robux spend's
	-- button in screen UI only (Kit.Display's Robux button role); never a part's finish
	RobuxGreen = { M.SmoothPlastic, rgb(63, 166, 107) },
	-- brief 61 item 128 (the user's yes, a palette addition for the HUD only): the DANGER button role's red, its ring
	-- and focus ring in screen UI only (Kit.Display's Danger button role; its words stay Led, item 132); never a part's
	-- finish. SealRed measured under 3:1 on the panel glass; this one about 3.65 to 4.18:1
	DangerRed = { M.SmoothPlastic, rgb(210, 74, 58) },
	-- brief 68 item 60 (the user's yes, one new colour: "a pale blue-white light, used only inside the thruster
	-- nozzles and their exhaust"): the sky car's thruster glow, in those nozzles and their exhaust only; nowhere else
	ThrusterGlow = { M.Neon, rgb(214, 236, 255) },
	-- brief 72 (the user's yes, "Add a lager colour"): golden lager, the beer's liquid (Kit.Food.Models.Finish.Beer, and
	-- Somaek's base) in the table meshes; nowhere else
	Lager = { M.SmoothPlastic, rgb(236, 140, 12) },
}

return Palette
