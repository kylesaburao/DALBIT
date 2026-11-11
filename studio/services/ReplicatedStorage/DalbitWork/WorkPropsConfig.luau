--!strict
-- WorkPropsConfig: the shared work props' names and values (brief 61 item 88, mech-design.md sections 2 and 3: the
-- slips, the clips, the dishes, the pass, the bell, the trays, the racks and the tables WorkProps builds), each with
-- its reason. Pure data, frozen; requires nothing. ModuleScript at ReplicatedStorage.DalbitWork.WorkPropsConfig.
-- WorkPropsRules (pure) and WorkProps (the server's runtime) read it. Sizes are studs; times seconds.
--
--   Kind      the props' kinds (a Prop's kind, and its Model's name prefix): Slip (a ticket on the rail), Clip (a taken
--             ticket over its station), Dish (the food at its station), Plate (a Ready ticket's plate on the pass),
--             PassTicket (that ticket on the rail), Bell, Tray (a carry-ready tray at the pass's hot end), Rack (the
--             service car's rack), Table (a delivery table's pick box)
--   Stage     a dish's look at its station: Slab (a raw slab on the block), Raw (the piece beside the griddle), Vessel
--             (the empty vessel), Griddle (the piece browning on the griddle), Hold (the pot over the flame, its cues
--             running), Dish (the dish's MENU model)
--   StepStage the stage a cook step's dish shows while that step is current, by WorkConfig.Cook.Methods' step names
--   Line      a clip line's state: Done (struck through), Lit (the current step) and Ahead
--   Cue       THE LINE's held cues: Rattle (the lid at greenFrom), Steam (thick past greenTo), Hiss (past amberTo)
--   Names     the Instance names WorkProps makes (a pick box, a slip's paper, a lid, the emitters and sounds)
--   Sep       the separator of a prop's key and its signature's fields
--   RackId    the two racks' ids in their keys
--   Refresh   seconds between two diffs of the wanted props
--   WaitSeconds  the longest wait for DalbitNpcs' modules
--   Loops     the house sizzle loops the cues reuse
--   Slip, Clip, Dish, Plate, Bell, Tray, Rack, Table, Hold, Flip, Gui: the props' sizes and the cues' values
local Kind = table.freeze({
	Slip = "Slip",
	Clip = "Clip",
	Dish = "Dish",
	Plate = "Plate",
	PassTicket = "PassTicket",
	Bell = "Bell",
	Tray = "Tray",
	Rack = "Rack",
	Table = "Table",
})

local Stage = table.freeze({
	Slab = "Slab",
	Raw = "Raw",
	Vessel = "Vessel",
	Griddle = "Griddle",
	Hold = "Hold",
	Dish = "Dish",
})

local WorkPropsConfig = table.freeze({
	Kind = Kind,
	Stage = Stage,
	-- the design's "Each step changes it" (section 3): SLICE turns the slab into strips, FRY lays the piece on the
	-- griddle, the held steps run over the flame, a vessel is filled by its first press, and the rest show the dish
	StepStage = table.freeze({
		Slice = Stage.Slab,
		Fry = Stage.Raw,
		Flip = Stage.Griddle,
		Add = Stage.Vessel,
		Whisk = Stage.Vessel,
		Assemble = Stage.Vessel,
		Scoop = Stage.Vessel,
		Simmer = Stage.Hold,
		Steam = Stage.Hold,
		Brew = Stage.Hold,
		Plate = Stage.Dish,
		Ladle = Stage.Dish,
	}),
	Line = table.freeze({ Done = "Done", Lit = "Lit", Ahead = "Ahead" }),
	Cue = table.freeze({ Rattle = "Rattle", Steam = "Steam", Hiss = "Hiss" }),
	Names = table.freeze({
		PickBox = "PickBox",
		Paper = "Paper",
		Board = "Board",
		Lid = "Lid",
		Piece = "Piece",
		Vessel = "Vessel",
		Bubbles = "Bubbles",
		Steam = "Steam",
		Simmer = "Simmer",
		Sizzle = "Sizzle",
		Glow = "Glow",
		Gui = "Words",
	}),
	Sep = ":",
	RackId = table.freeze({ Load = "Load", Pickup = "Pickup" }), -- the two racks' ids: 151's load point, 150's pickup
	-- a slip appears within a quarter second of its press, and FLIP's piece browns in steps too small to see
	Refresh = 0.25,
	WaitSeconds = 30, -- DalbitNpcs' modules: Work.server has them before it starts the props, so this is a long margin
	Slip = table.freeze({
		Width = 1.0, -- a dish's name in the label type stays legible from the cook's side of the pass
		Height = 1.3, -- two rows: the dish and the table
		Thick = 0.02, -- paper
		Pitch = 1.2, -- the most studs between slips; a crowded rail closes up to its length over the count
		Drop = 0.05, -- the gap between the rail's underside and a slip's top: clipped, not touching
	}),
	Clip = table.freeze({
		Width = 2.4, -- the longest step line (ASSEMBLE CHOPSTICKS) in the label type
		RowHeight = 0.4, -- one step line
		Lift = 3, -- over the station's top: over a cook's head height at the counter, under the hood
		Board = 0.06, -- the clipboard behind the paper
	}),
	Dish = table.freeze({
		Gap = 2.5, -- two cooks' dishes on one station stand this far apart
		Vessel = table.freeze({ 0.9, 0.5, 0.9 }), -- an empty ttukbaegi or bowl: a serving's footprint
		Lid = table.freeze({ 0.95, 0.08, 0.95 }), -- the pot's lid over the vessel's mouth
		Box = 1.2, -- the Food pick box's side: a dish on a crowded station stays easy to hit
	}),
	Plate = table.freeze({ Box = 1.2 }), -- a plate's pick box: under the pass's slot pitch, over the aim's smallest box
	Bell = table.freeze({ Radius = 0.2, Height = 0.25, Box = 1 }), -- a counter bell
	Tray = table.freeze({
		Gap = 0.4, -- between two carry-ready trays at the hot end
		Box = 1.5, -- the PassTray pick box
		Glow = 3, -- a called tray's lamp: this many times the heat lamp's brightness, plain from the floor
	}),
	Rack = table.freeze({ Lift = 3, Box = 2 }), -- the rack's tray at a car's waist height, its box a tray and more
	Table = table.freeze({ Lift = 0.5, Box = 3 }), -- a table top's box: a seat's table is found from any side
	Hold = table.freeze({
		Bubbles = 24, -- bubbles a second at full boil
		SteamThin = 3, -- steam puffs a second before greenTo
		SteamThick = 14, -- past greenTo: a cloud, plain from the line
		PitchFrom = 0.8, -- the simmer loop's speed at the hold's begin
		PitchTo = 1.3, -- at greenFrom: the pot sings
		Rattle = 2, -- the lid's tilt at greenFrom (degrees, the design's)
		RattleSeconds = 0.15, -- the tilt's length: one knock
		Volume = 0.5, -- the simmer loop under the room
		BubbleSize = 0.08, -- a bubble breaking the surface of one serving
		BubbleLife = 0.4, -- it pops at once
		BubbleSpeed = 0.6, -- it rises a hand's width
		SteamSize = 0.5, -- a puff the width of the pot
		SteamLife = 1.6, -- it clears the hood's lip before it fades
		SteamSpeed = 1.2, -- a slow rise
	}),
	-- the house sizzle loops (Kit.Sound.Sizzle.loops, by place) each cue reuses: FLIP's griddle the first, the hiss the
	-- second, the softest the simmer under the lid
	Loops = table.freeze({ Griddle = 1, Hiss = 2, Simmer = 3 }),
	Flip = table.freeze({ SizzleFrom = 0.9, SizzleTo = 1.4 }), -- the piece's sizzle speed raw, then burnt: it sharpens
	Gui = table.freeze({ PixelsPerStud = 64 }), -- a slip's words: Kit.Display's spacing reads at this density
})

export type Config = typeof(WorkPropsConfig)

return WorkPropsConfig
