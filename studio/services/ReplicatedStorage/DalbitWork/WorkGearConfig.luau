--!strict
-- WorkGearConfig: the work tools' values (brief 61 item 88, mech-design.md sections 2, 3, 4 and 8; the design's
-- "WorkConfig.Gear", kept in its own module beside WorkConfig). Pure data, frozen; requires WorkNames and
-- WorkGearNames only. ModuleScript at ReplicatedStorage.DalbitWork.WorkGearConfig. WorkGearRules reads it, and with it
-- WorkGear (the server's Tools), WorkTools (the client's aim and press), WorkProps and JobPress.
--
--   Steps   each cook step's tool, by WorkConfig.Cook.Methods' method then step (PLATE is CHOPSTICKS for Meat but
--           SPATULA for Fry, so a step name alone does not name its tool)
--   Uses    a press verb's tool (a WorkNames.Offer or WorkNames.Request name, as the press carries it), or
--           WorkGearNames.Any where any tool works. Slice 1's only; a verb not here names no tool yet. Offer.Step is
--           not here: its tool is Steps'
--   VerbKit the tools a chip's verb puts in its kit (a WorkNames.Verb), in WorkGearNames.ToolOrder. Verb.Cook is not
--           here: its tools are the distinct tools of Steps. A verb with an empty list (the DJ's Decks) adds none
--   Live    the chip verbs whose jobs are worked with the tools in this slice (a set of WorkNames.Verb): WorkGear issues
--           only their tools (WorkGearRules.liveKit). Slice 1: Cook, Plate, Run and Carry; slices 2 and 3 add the rest
--   Beside  the verbs a live chip may also hold while their jobs keep today's prompts this slice (a set of
--           WorkNames.Verb; slice 1: Grill, tableside). A chip is live when every verb it holds is in Live or Beside
--           (WorkGearRules.liveChips, read from WorkConfig.Chips): slice 1's are COOK, PASS, SERVER, LOWER SERVER and
--           RUNNER, and a chip that also holds a verb still to convert (the bars' Mix) gets no tools yet
--   Tools   each tool's word (screen text, upper case), parts (or kitModel, a Kit-owned model WorkGear reads), gesture
--           and grip. A part's size and at are { x, y, z } in studs in the tool's own frame: y up the handle, the
--           fist at the origin, -z ahead. finish is a Kit.Palette key, read by WorkGear at run time. round: a cylinder
--           along the part's y. gesture is a Kit.Npc.Anim key, or a WorkGearNames.Anim slot (WorkShake, WorkPoint).
--           grip.pitch: degrees the tool tips forward from upright in the fist
--   Pass    SlotPitch: studs between the pass's plates
--   Bar     ShakeSeconds and StirSeconds (the finishing gestures' lengths), Rail (Tiers: bottles per tier, front tier
--           first; Pitch: the most studs between bottles, the pitch being min(Pitch, run / Tiers[1])), TapGap and
--           DumpGap (WorkArgs' Limiter gaps for Tap and Dump, seconds)
--   Aim     Tolerance (studs a gamepad's screen-centre ray may miss a target's centre by), PickBox (the smallest
--           pick box's side, studs) and StickStep (the share of the right stick's travel past which a flick from rest
--           steps the aim one target along a row, WorkTools)
--   Anim    the WorkGearNames.Anim slots' asset ids, nil until uploaded (WorkGear skips a nil one, warned once)
--   Sounds  the WorkGearNames.Sound slots' asset ids, nil until picked (skipped, warned once)
-- Types: Vec, Part, Grip, ToolSpec, Gear.
local WorkGearNames = require("./WorkGearNames")
local WorkNames = require("./WorkNames")

local T, Any = WorkGearNames.Tool, WorkGearNames.Any
local Offer, Request, Verb = WorkNames.Offer, WorkNames.Request, WorkNames.Verb

export type Vec = { number }
export type Part = { size: Vec, at: Vec, finish: string, round: boolean? }
export type Grip = { pitch: number }
export type ToolSpec = {
	word: string,
	parts: { Part },
	kitModel: string?,
	gesture: string,
	grip: Grip,
}
export type Gear = {
	Steps: { [string]: { [string]: string } },
	Uses: { [string]: string },
	VerbKit: { [string]: { string } },
	Live: { [string]: boolean },
	Beside: { [string]: boolean },
	Tools: { [string]: ToolSpec },
	Pass: { SlotPitch: number },
	Bar: {
		ShakeSeconds: number,
		StirSeconds: number,
		Rail: { Tiers: { number }, Pitch: number },
		TapGap: number,
		DumpGap: number,
	},
	Aim: { Tolerance: number, PickBox: number, StickStep: number },
	Anim: { WorkShake: number?, WorkPoint: number? },
	Sounds: {
		BoardKnock: number?,
		LidRattle: number?,
		Glug: number?,
		Shaker: number?,
		ScannerBeep: number?,
		PerfectChime: number?,
	},
}

local function freezeAll(t: { [any]: any })
	for _, v in t do
		if type(v) == "table" and not table.isfrozen(v) then
			freezeAll(v)
		end
	end
	table.freeze(t)
end

-- the tools' models: a few parts each, sized against an avatar's hand (about 0.3 studs across) so each reads in the
-- fist from across a room without hiding the arm
local function tools(): { [string]: ToolSpec }
	return {
		[T.Knife] = {
			word = "KNIFE",
			parts = {
				{ size = { 0.08, 0.35, 0.12 }, at = { 0, 0, 0 }, finish = "Walnut" }, -- a handle the fist covers
				{ size = { 0.03, 0.55, 0.16 }, at = { 0, 0.45, 0 }, finish = "Stainless" }, -- a chef's knife's blade
			},
			gesture = "Cook",
			grip = { pitch = 90 },
		},
		[T.Spatula] = {
			word = "SPATULA",
			parts = {
				{ size = { 0.07, 0.45, 0.07 }, at = { 0, 0, 0 }, finish = "Walnut" },
				{ size = { 0.3, 0.3, 0.02 }, at = { 0, 0.37, 0 }, finish = "Stainless" }, -- a griddle turner's flat head
			},
			gesture = "Cook",
			grip = { pitch = 60 },
		},
		[T.Ladle] = {
			word = "LADLE",
			parts = {
				{ size = { 0.05, 0.8, 0.05 }, at = { 0, 0.3, 0 }, finish = "Stainless" }, -- reaches a stock pot's floor
				{ size = { 0.3, 0.15, 0.3 }, at = { 0, 0.75, 0 }, finish = "Stainless", round = true }, -- one bowl's serving
			},
			gesture = "Cook",
			grip = { pitch = 30 },
		},
		[T.Chopsticks] = {
			word = "CHOPSTICKS",
			parts = {
				-- long cooking chopsticks: about twice a diner's pair, so they read as the line cook's
				{ size = { 0.04, 1.3, 0.04 }, at = { -0.03, 0.45, 0 }, finish = "Oak" },
				{ size = { 0.04, 1.3, 0.04 }, at = { 0.03, 0.45, 0 }, finish = "Oak" },
			},
			gesture = "Cook",
			grip = { pitch = 75 },
		},
		[T.Tongs] = {
			word = "TONGS",
			parts = {},
			kitModel = WorkGearNames.KitModel.Tongs,
			gesture = "TongsFlip",
			grip = { pitch = 75 },
		},
		[T.Cloth] = {
			word = "CLOTH",
			-- a folded side towel, the fist's width on each side
			parts = { { size = { 0.4, 0.05, 0.3 }, at = { 0, 0, 0 }, finish = "OatmealLinen" } },
			gesture = "Cook",
			grip = { pitch = 0 },
		},
		[T.Tray] = {
			word = "TRAY",
			parts = {},
			kitModel = WorkGearNames.KitModel.Tray,
			gesture = "TraySetDown",
			grip = { pitch = 90 },
		},
		[T.Jigger] = {
			word = "JIGGER",
			parts = {
				-- a double jigger's two cups, mouths out
				{ size = { 0.15, 0.15, 0.15 }, at = { 0, 0.08, 0 }, finish = "Stainless", round = true },
				{ size = { 0.15, 0.15, 0.15 }, at = { 0, -0.08, 0 }, finish = "Stainless", round = true },
			},
			gesture = "Pour",
			grip = { pitch = 0 },
		},
		[T.Shaker] = {
			word = "SHAKER",
			parts = {
				-- a tin a fist wraps, tall enough to read past the hand
				{ size = { 0.25, 0.6, 0.25 }, at = { 0, 0.2, 0 }, finish = "Stainless", round = true },
				{ size = { 0.2, 0.12, 0.2 }, at = { 0, 0.56, 0 }, finish = "Stainless", round = true },
			},
			gesture = WorkGearNames.Anim.WorkShake,
			grip = { pitch = 0 },
		},
		[T.BarSpoon] = {
			word = "BAR SPOON",
			parts = {
				-- the long twisted shaft that reaches a mixing glass's floor, and its small bowl
				{ size = { 0.03, 1.0, 0.03 }, at = { 0, 0.4, 0 }, finish = "Stainless", round = true },
				{ size = { 0.08, 0.03, 0.12 }, at = { 0, 0.91, 0 }, finish = "Stainless" },
			},
			gesture = "Cook",
			grip = { pitch = 20 },
		},
		[T.Menus] = {
			word = "MENUS",
			-- a stack of leather menus held flat against the forearm
			parts = { { size = { 0.6, 0.9, 0.12 }, at = { 0, 0.3, 0 }, finish = "CognacLeather" } },
			gesture = "Bow",
			grip = { pitch = 0 },
		},
		[T.GuestList] = {
			word = "GUEST LIST",
			parts = {
				{ size = { 0.6, 0.85, 0.05 }, at = { 0, 0.3, 0 }, finish = "ClubLeather" }, -- a black leather clipboard
				{ size = { 0.2, 0.06, 0.06 }, at = { 0, 0.72, 0 }, finish = "Brass" }, -- its clip
			},
			gesture = "Bow",
			grip = { pitch = 30 },
		},
		[T.Bottle] = {
			word = "BOTTLE",
			parts = {
				-- a champagne bottle: body, neck and foil, held by the body as for a pour
				{ size = { 0.3, 0.9, 0.3 }, at = { 0, 0.2, 0 }, finish = "BrownGlass", round = true },
				{ size = { 0.12, 0.35, 0.12 }, at = { 0, 0.82, 0 }, finish = "BrownGlass", round = true },
				{ size = { 0.13, 0.12, 0.13 }, at = { 0, 1.0, 0 }, finish = "Gold", round = true },
			},
			gesture = "PourTwoHanded",
			grip = { pitch = 0 },
		},
		[T.Scanner] = {
			word = "SCANNER",
			parts = {
				{ size = { 0.2, 0.5, 0.12 }, at = { 0, 0.15, 0 }, finish = "PolishedBlack" }, -- a handheld reader
				{ size = { 0.16, 0.08, 0.02 }, at = { 0, 0.32, -0.07 }, finish = "BlueLed" }, -- its window, ahead
			},
			gesture = WorkGearNames.Anim.WorkPoint,
			grip = { pitch = 60 },
		},
		[T.Torch] = {
			word = "TORCH",
			parts = {
				{ size = { 0.12, 0.6, 0.12 }, at = { 0, 0.2, 0 }, finish = "Black", round = true }, -- a security torch
				{ size = { 0.14, 0.04, 0.14 }, at = { 0, 0.52, 0 }, finish = "LedWhite", round = true }, -- its lens
			},
			gesture = WorkGearNames.Anim.WorkPoint,
			grip = { pitch = 90 },
		},
		[T.Hanger] = {
			word = "HANGER",
			parts = {
				{ size = { 0.8, 0.06, 0.04 }, at = { 0, 0, 0 }, finish = "Walnut" }, -- a coat's shoulders' width
				{ size = { 0.03, 0.25, 0.03 }, at = { 0, 0.15, 0 }, finish = "Brass", round = true }, -- its hook
			},
			gesture = "LiftLoad",
			grip = { pitch = 0 },
		},
	}
end

local Gear: Gear = {
	-- the design's table (section 3, COOK and THE LINE), by WorkConfig.Cook.Methods' keys and their steps
	Steps = {
		Meat = { Slice = T.Knife, Plate = T.Chopsticks },
		Stew = { Add = T.Chopsticks, Simmer = T.Ladle, Ladle = T.Ladle },
		Fry = { Fry = T.Spatula, Flip = T.Spatula, Plate = T.Spatula },
		Cold = { Assemble = T.Chopsticks },
		Rice = { Scoop = T.Ladle },
		Egg = { Whisk = T.Chopsticks, Steam = T.Ladle },
		Tea = { Brew = T.Ladle },
	},
	-- slice 1: COOK is any kitchen tool on a slip, CALL any tool on the bell; RUN, TAKE TRAY and DELIVER the TRAY;
	-- MATCH the CLOTH
	Uses = {
		[Offer.Cook] = Any,
		[Offer.Run] = T.Tray,
		[Offer.Carry] = T.Tray,
		[Offer.Deliver] = T.Tray,
		[Request.Match] = T.Cloth,
		[Request.Call] = Any,
	},
	VerbKit = {
		[Verb.Plate] = { T.Cloth }, -- PASS's MATCH
		[Verb.Run] = { T.Tray },
		[Verb.Carry] = { T.Tray },
		[Verb.Grill] = { T.Tongs },
		[Verb.Mix] = { T.Jigger, T.Shaker, T.BarSpoon },
		[Verb.Greet] = { T.Menus },
		[Verb.Seat] = { T.Menus },
		[Verb.Welcome] = { T.GuestList },
		[Verb.SeatVip] = { T.GuestList },
		[Verb.PourTower] = { T.Bottle },
		[Verb.WaveIn] = { T.Scanner },
		[Verb.HoldBack] = { T.Torch },
		[Verb.TakeCoat] = { T.Hanger },
		[Verb.ReturnCoat] = { T.Hanger },
		[Verb.Decks] = {}, -- the DJs work the decks, not tools (item 88 leaves the DJ out)
	},
	-- slice 1: the kitchen (COOK's LINE, PASS's MATCH and CALL) and the trays (RUN, every Carry and its DELIVER)
	Live = {
		[Verb.Cook] = true,
		[Verb.Plate] = true,
		[Verb.Run] = true,
		[Verb.Carry] = true,
	},
	-- slice 1: tableside grilling stays on its prompts beside the kitchen's and the trays' tools
	Beside = {
		[Verb.Grill] = true,
	},
	Tools = tools(),
	-- Plan.KITCHEN_PASS's length holds twice ORDER RUSH's On (LineRush) in plates at this pitch
	Pass = { SlotPitch = 2.5 },
	Bar = {
		ShakeSeconds = 1.2, -- two hard throws, long enough for the room to see
		StirSeconds = 1.6,
		-- WorkConfig.Bar.BackBar's bottles in two tiers; Pitch gives a label readable from the bar's front, and a short
		-- strip (the CART's) falls below it
		Rail = { Tiers = { 10, 9 }, Pitch = 1.2 },
		TapGap = 0.3, -- under the Pour gesture's length, so a fast bartender's 4 to 6 pours are never refused
		DumpGap = 1, -- one dump at a time
	},
	-- Tolerance and PickBox: one bottle's width, so a neighbour never steals a gamepad's pick; a coat or a bottle stays
	-- easy to hit. StickStep: past half the stick's travel, so a drift or a slow camera turn never steps the aim, while a
	-- deliberate flick does
	Aim = { Tolerance = 1, PickBox = 1, StickStep = 0.5 },
	Anim = {},
	Sounds = {},
}
freezeAll(Gear)

return Gear
