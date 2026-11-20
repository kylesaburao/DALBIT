--!strict
-- ===== phase 6b1: the food loop (docs/detail-notes/6b-design.md; brief 22) =====
-- Every food-loop value, each with its reason. One sub-table per owner: Grill (the pure grill model,
-- ReplicatedStorage.DalbitFood.Grill), Kitchen (tickets, jobs, the soft cap: ServerScriptService.DalbitNpcs.Kitchen,
-- beside the job queue it posts into),
-- Models (the food models' sizes and finishes), Menu (the menu data and the MENU panel), Table (the live setting
-- and the tablet), Eat (eating, pouring and the toast).
-- Kit.Food's statements, as the function Kit calls where they stand in Kit's order (studio/build/Kit.luau), with
-- Kit itself and the top-level values of Kit that they read (Outer): they set Kit.Food and read the sections
-- before them as they did inline. Read the values through Kit.
-- The one copy. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that copy's
-- `require(script.Parent.KitFood)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach it
-- through the forwarder ServerStorage.DalbitBuild.KitFood (studio/build/KitFood.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitFood. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitFood.luau in the project folder.

-- Kit, which is nonstrict and built field by field: every section is read as it stands when this runs
type Kit = { [string]: any }
-- the layout data (studio/build/Plan.luau, generated and nonstrict)
type Plan = { [string]: any }
-- a cut's interior band: its kind and its thickness
type Band = { string | number }
-- Kit's top-level values these statements read, by name
export type Outer = {
	-- the sky car bar's place, key, bay and name
	SkyCarBar: { Place: string, Key: string, Bay: string, Name: string },
}

return function(Kit: Kit, Plan: Plan, outer: Outer)
	local SKY_CAR_BAR = outer.SkyCarBar
	-- item 43's seconds to cook one face of a grill class: "about 20 s to brown each side" for the meat, "kimchi and garlic
	-- in about 15 s" for the grill sides. A piece cooks through as one, done in both faces' time (brief 74 item 34)
	local GRILL_SIDE_SECONDS = table.freeze({ Meat = 20, Side = 15 })
	Kit.Food = {
		-- The pure grill model (ReplicatedStorage.DalbitFood.Grill and its GrillPiece, GrillCuts, GrillFlare, GrillGrate and
		-- GrillChef; decisions 2, 5, 6, 17, 42; brief 22 item 43; contract C4). A piece cooks through as one (brief 74 item
		-- 34: no flipping); its seconds against its class: raw until BrowningAt, browning until DoneAt, done, then charring,
		-- burnt at DoneAt + DoneWindow + CharDelay. A class's Kind is "meat" or "side" (Grill.KIND: sides earn no CHEF);
		-- Fatty classes feed flare-ups.
		Grill = {
			Classes = {
				-- chadolbaegi, the wagyu flight: item 43's "about 20 s to brown each side"
				Thin = {
					Kind = "meat",
					Fatty = false, -- lean beef: no flare-ups (item 43 names pork belly, jowl and galbi)
					BrowningAt = 7, -- the first colour shows a third of the way to the first face's done
					DoneAt = GRILL_SIDE_SECONDS.Meat + GRILL_SIDE_SECONDS.Meat, -- both faces' seconds
					DoneWindow = 10, -- with CharDelay, item 43's "about 20 s more after both sides turns it burnt"
				},
				-- samgyeopsal, galbi (and the sets, Kit.Food.Table.GrillClass): the same 20 s a side, and fatty
				Thick = {
					Kind = "meat",
					Fatty = true, -- item 43: "only fatty meats (pork belly, jowl, galbi)" flare up
					BrowningAt = 7, -- as Thin
					DoneAt = GRILL_SIDE_SECONDS.Meat + GRILL_SIDE_SECONDS.Meat, -- both faces' seconds
					DoneWindow = 10, -- as Thin: 20 s from done to burnt with CharDelay
				},
				-- grill sides (item 43): kimchi and garlic cook in one face's time, mushrooms in both faces' as the meat. All
				-- burn if left, the same 20 s past done as the meat. Garlic and mushrooms take Slots grate slots, twice a bite (brief 73:
				-- "Sides take 2 places"); a class without Slots (the meats, kimchi) takes one
				Kimchi = {
					Kind = "side",
					Fatty = false,
					BrowningAt = 5,
					DoneAt = GRILL_SIDE_SECONDS.Side,
					DoneWindow = 10,
				},
				Garlic = {
					Kind = "side",
					Slots = 2,
					Fatty = false,
					BrowningAt = 5,
					DoneAt = GRILL_SIDE_SECONDS.Side,
					DoneWindow = 10,
				},
				-- king oyster mushroom slices: both faces' seconds, as the meat
				Mushroom = {
					Kind = "side",
					Slots = 2,
					Fatty = false,
					BrowningAt = 5,
					DoneAt = GRILL_SIDE_SECONDS.Side + GRILL_SIDE_SECONDS.Side,
					DoneWindow = 10,
				},
			},
			CharDelay = 10, -- seconds from the end of the done window to burnt: DoneWindow + CharDelay is item 43's 20 s
			BurntDeepen = 20, -- seconds a burnt piece keeps darkening to full char (it is burnt from the start of this)
			-- grate slots a grill holds, by the size class of the table it sits on (the runtime maps tables to classes). A
			-- bite takes one, a strip Strip.Pieces, garlic and mushrooms their class's Slots. The counts are generous so a
			-- table's grill rarely runs out of room mid-meal
			Capacity = {
				Small = 8, -- a 2-top's or a lower 4-top's grill: 2 strips, or 8 bites
				Trench = 8, -- a communal trench section of four stools: as much grate a diner as a lower 4-top's
				Large = 16, -- a 6-top's grill: 4 strips, or 16 bites (two orders' strips cut into 4 each)
			},
			-- strips and cuts (item 43: "one grill order is 2 long strips, each cut into 4 bite pieces"; "3 clicks make 4")
			Strip = {
				Pieces = 4, -- bites a strip is cut into, and the grate slots it takes
				-- a strip's piece longer than this share of the strip is one an NPC diner cuts before taking it (a player
				-- may eat any piece, cut or not: brief 74 item 33): a quarter and an uneven cut's longer part pass
				BiteMax = 0.4,
				MinPiece = 0.1, -- the shortest share a cut may leave: a click at a strip's very end cuts nothing
				NpcCutAt = 0.5, -- where an NPC diner's scissors cut a piece: halves, so 3 cuts make 4 even pieces
			},
			-- flare-ups (item 43: "about once every 2 min of grilling. Flames show over that spot and pieces there burn
			-- twice as fast. Water puts it out, or it dies down after about 10 s")
			Flare = {
				Every = { 90, 150 }, -- seconds of fatty grilling between flare-ups, drawn evenly: about 2 min
				Lasts = 10, -- seconds a flare burns unless doused
				Radius = 0.6, -- studs around the spot it covers: about a strip's length (Models' PieceScale x CUT_L)
				Rate = 2, -- how much faster pieces under it cook: "twice as fast"
			},
			-- grate dirt (item 43: "after a few burnt pieces the grate darkens, and a server comes to swap in a clean one")
			Dirt = {
				PerBurnt = 1, -- dirt one burnt piece adds
				SwapAt = 3, -- dirt at which SwapGrate is posted: "a few burnt pieces"
				RetryAfter = 60, -- seconds before a grate still dirty posts SwapGrate again (a job Life dropped)
			},
			SmokeDone = 0.3, -- smoke level at done: a thin wisp, so smoke reads as "nearly ready" before it reads as "burning"
			SizzleRaw = 0.4, -- sizzle level the moment a piece lands: raw meat on a hot grate is already loud
			SizzleDone = 0.6, -- sizzle once the piece is done: item 43's "the sizzle softens when a side is done"
			SizzleBurnt = 0.4, -- sizzle once it has burnt: dried out, quieter still
			-- NPC diners (decision 17)
			NpcReact = { 1, 4 }, -- seconds after a piece is done before a diner cuts or takes it: attentive, not instant
			NpcDistractChance = 0.08, -- chance per piece that it is missed: "mostly well, sometimes a burn"
			NpcLateReact = { 1, 3 }, -- seconds after a missed piece has burnt before the diner reacts
			-- staff help (decision 5)
			HelpAfter = 8, -- seconds a piece may sit done before a passing server takes it to a plate (Grill.helpStep): above NpcReact's top, so staff don't pre-empt an attentive diner
			PlayerRoom = 0, -- slots NPC diners leave free at a grill a player sits at; set from the classes' Slots with Kit.Food.Menu's derived values
			VisitPieces = 3, -- pieces one tableside visit takes to the plates at most (Grill.visitStep; Kit.Food.GrillFor.Pieces): the same as Profile.Chef.MinPieces, its own value
		},
		-- TABLESIDE GRILL (brief 61 item 57, docs/detail-notes/61/phase3-design.md; ReplicatedStorage.DalbitTableside): a
		-- diner's REQUEST GRILL is answered by a server's or a cook's visit at the table. Proposed values, awaiting the user
		GrillFor = { -- Pieces (Kit.Food.Grill.VisitPieces) is set with Kit.Food.Menu's derived values
			IdleSeconds = 60, -- seconds a request waits with nothing to turn or take before it closes unpaid
			TableGap = 300, -- seconds between two paid visits that nobody asked for at one table (about one dusk)
		},
		-- The table's stew pot on its burner (ReplicatedStorage.DalbitFood.Stew; brief 22 item 43; contract C4)
		Stew = {
			Spoonfuls = 8, -- a full pot: "stew pot 8 spoonfuls for the table"
			LossEvery = 60, -- seconds per spoonful it boils away on its burner: "losing a spoonful a minute"
			WaterAdds = 2, -- spoonfuls a splash of water brings back, never past full: "adds 2 spoonfuls"
		},
		-- The kitchen (studio/npc/Kitchen.luau; Kit.Npc.JobRoles says who takes each step). Seconds are of server time.
		Kitchen = {
			Zone = "Kitchen", -- the service zone of the cooks' and the pass's jobs: the cooks and the pass cover it
			Priority = Kit.Npc.Priority, -- a ticket's jobs: Player for a player's ticket, else Party
			OpenOrders = 3, -- orders a table may have released at once (decision 13, "a few"): a first round, a
			-- top-up and a dessert; more queue on the rail
			-- the item classes the menu maps its items to: cook (seconds a cook takes; none for a fast class, which goes
			-- straight to the pass) and plate (seconds the pass takes to plate the class under the lamps). A ticket
			-- takes its slowest class's times: the pans and the plates are worked together
			Classes = {
				Drink = { plate = 3 }, -- poured and set on a tray: quick
				Banchan = { plate = 5 }, -- small dishes made ahead, several to a tray
				Plate = { cook = 45, plate = 6 }, -- a cooked plate from the line
				Stew = { cook = 70, plate = 7 }, -- a pot has to come up to a simmer: the slowest class
				MeatSet = { cook = 35, plate = 8 }, -- the cut and portioned raw meat for the table grill, with its
				-- side dishes: with the carry it lands in decision 13's 1 to 2 minutes
			},
			-- the floors whose trays ride the service lift from the kitchen (Kitchen.ride reads an entry): seconds a tray
			-- rides once loaded, by the floor it goes to: the doors close (Lifts.Dwell) and the car makes the hop between
			-- adjacent floors (Lifts.RideNear). An entry { Seconds = n, RideAlong = true } is a floor a server rides up to
			-- with the tray and carries it on from; Kit sets none, so no floor's trays ride along
			LiftRide = { [Kit.Lifts.LOWER] = Kit.Lifts.Dwell + Kit.Lifts.RideNear },
			-- the service area a ride-along tray's Lift job is posted in (Kitchen), so a main-floor server takes it, never
			-- the pass: the south dining room's, an area three main-floor servers cover (ServerSouth, ServerFloater,
			-- ServerDining in Kit.Npc.Staff)
			RideZone = Kit.Npc.Areas["Main.Dining"].south,
			-- seconds past LiftRide before the ride timer delivers a tray the car has not reported: the car may be on a
			-- passenger's far ride when the tray is loaded, so it gets one far ride more before the timer steps in, and
			-- no tray hangs where there is no car
			LiftMargin = Kit.Lifts.RideFar,
			-- trays a server carries in one trip (the user's call): a second ready tray for the same area, taken at the
			-- same pickup, is served in the same walk. Two is what one hand-held tray each side of the body allows
			CarryTrays = 2,
			-- jobs a worker does at its post at once, by role (Staff.new's slots; the pass and any role left out do one):
			-- the line has two ranges and two griddles, so a cook works four pans together; the pass plates at two stations
			-- under the lamps, and while both are busy the runners load the service lift (Npc.JobRoles)
			Slots = { Cook = 4, Pass = 2 },
			-- what an NPC party orders (Kitchen.partyOrder), by class: the chance it orders the class, and how many per
			-- guest (rounded up): a drink each, banchan and meat for the table to share, now and then a plate or a stew
			PartyOrder = {
				Drink = { chance = 1, perGuest = 1 },
				Banchan = { chance = 1, perGuest = 0.5 },
				MeatSet = { chance = 1, perGuest = 0.5 },
				Plate = { chance = 0.5, perGuest = 0.25 },
				Stew = { chance = 0.4, perGuest = 0.25 },
			},
			-- the bars' lanes (decisions 19, 24, 29; Kitchen.lane): at a place with a bar (Kit.Food.Menu.BarPlaces) what its
			-- bar makes (Kit.Food.Menu.BarClasses) is a ticket in the lane Prefix .. place, made at the bar (a Plate job, no
			-- cook or lift stage) and carried to the seat (a Carry), both jobs in that lane's zone, taken by Role (a
			-- Kit.Npc.JobRoles role covering the lane in its roster zones). Places and Classes are set below from the menu
			Bar = {
				Prefix = "Bar:",
				Role = "Bartender",
			},
		},
		-- The food models' sizes and finishes (ReplicatedStorage.DalbitFood.FoodModels). Sizes are studs; most hang off
		-- the Detail value of the prop the model replaces, so a model drops into the same footprint.
		Models = (function()
			local P, D = Kit.Palette, Kit.Detail
			local V: { [string]: any } = {} -- the models' table, built field by field as Kit is

			-- ---- the cooking ramp (the meat's tones are Palette entries, the user's yes from brief 22 point 3)
			V.Stages = { "raw", "browning", "done", "burnt" } -- the ramp's order; a side's stage is one of them (Grill.STAGES)
			V.Levels = { "full", "half", "little", "empty" } -- how full a dish, plate or glass shows (decision 8), in order
			V.Tones = { -- each class's four Palette tones in V.Stages order
				Beef = { P.BeefRaw, P.BeefBrowning, P.BeefDone, P.BeefBurnt },
				Pork = { P.PorkRaw, P.PorkBrowning, P.PorkDone, P.PorkBurnt },
			}
			-- A composition of Palette entries ({ Base, Toward, Mix, Material, ... }) is blended by FoodModels at runtime:
			-- Base's colour Mix of the way to Toward's, in Material (default Base's); Transparency and Reflectance pass on.
			V.Fat = { Base = P.Ceramic, Toward = P.Pork, Mix = 0.4, Material = P.Ceramic[1] } -- raw fat is Ceramic's cream a little toward Pork's pink, in SmoothPlastic so the cut face does not mirror the sky
			V.Lean =
				{ -- the interior lean bands (the cut face), per class: matte like the fat; pork's pink is pulled toward beef's red
					Beef = { Base = P.BeefRaw, Material = P.Ceramic[1] },
					Pork = { Base = P.PorkRaw, Toward = P.BeefRaw, Mix = 0.4, Material = P.Ceramic[1] },
				}
			V.MarbleMix = 0.5 -- raw marbling and fat edges sit this far toward the side's lean, so they melt into it instead of standing out
			V.FatPull = 0.92 -- how far a fully burnt side drags its fat toward the side's tone (fat chars, a little paler than lean)
			-- Grill-bar sear marks (a part role the client recolours with its side): the side's tone pulled Mix toward Hood's
			-- black in matte Concrete (no sheen), so a mark stays close to the browned meat; shown from the ramp position From
			-- (0 raw .. 3 burnt: the start of browning) fully by To (done), then deepening toward Hood's black as it chars
			-- (FoodTone.sear), so a burnt piece reads darker than a done one
			V.Sear = {
				Base = P.Hood,
				Material = P.Concrete[1],
				Mix = 0.3,
				From = 1,
				To = 2,
				T = 0.004,
				W = 0.03,
				Reach = { 0.25, 0.5 },
				Slack = 0.7,
				Spread = 0.5,
				Proud = 0.5,
				Wobble = 0.03,
				Yaw = 8,
			} -- T the mark's thickness, W its width along the piece, Reach the range of the fraction of the segment's width it spans (a short dash, drawn per mark); Slack the share of the free width a mark may stray across, so none reaches an edge; Spread the share of a segment's length that several marks spread over; Proud the fraction of T its centre stands above the face (the rest sinks in); Wobble how far it strays along; Yaw its turn scatter in degrees
			-- A marinade's gloss on a cut (opts.glaze, e.g. galbi): the side's tone pulled Mix toward BeefDone's seared soy brown, in a
			-- shiny SmoothPlastic
			V.Glaze =
				{ Base = P.BeefDone, Mix = 0.4, Material = P.Ceramic[1], Reflectance = 0.03, T = 0.006, Inset = 0.012 } -- T the layer's thickness, Inset how far it stops short of the piece's edge
			-- the attributes every meat part carries for the client (docs/detail-notes/6b/interfaces.md)
			V.SideAttribute = "FoodSide" -- 1 the face down on the grill (the bottom), 2 the face up
			V.RoleAttribute = "FoodRole" -- "tone", "fat", "sear" or "glaze": which FoodTone call colours the part
			V.SideDown, V.SideUp = 1, 2
			V.BandStep = 0.008 -- each interior band stands this much further in from the cut's edge than the one below it, so
			-- no two bands share an end face (z-fighting) and the cut face reads as stripes

			-- ---- the cuts. Class is the default meat class (a caller may name Beef or Pork); L along the piece, W across,
			-- SideT the seared crust of each side; Bands the interior from bottom to top {kind, thickness}. A piece is
			-- Segments pieces side by side along its length, each a stack of the layers with its own width, offset, turn,
			-- roll and pitch, so the outline is ragged, the cut waves and its ends curl. Overlap is each segment's length as a
			-- multiple of its share of L (neighbours overlap so the jitter and pitch leave no gap).
			-- Flecks: the fat flecks on the faces, counts per side, R the radius range of a round fleck, BlockShare the
			-- share that are short blocks instead (BlockL their length range, BlockAspect their width over length), T the thickness
			-- (mostly sunk), Proud how far it stands off the crust.
			-- the pieces' size against the prop slice and cut (brief 22 item 23, the user's "Mix"): small enough that a Small
			-- pan lays 4 whole pieces flat side by side, a Large pan 8 and a trench section more (GrillLay's cells,
			-- FoodRules.grillSpots); Kit.Food.Grill.Capacity counts the slots those cells give, a bite being a share of one
			V.PieceScale = 0.75
			V.Cuts = {
				thin = { -- chadolbaegi: a very thin sheet of brisket, wavy, its ends curled
					Class = "Beef",
					L = D.SLICE_L * V.PieceScale,
					W = D.SLICE_W * V.PieceScale, -- Props.slice's footprint at PieceScale
					Segments = 4,
					Overlap = 1.3,
					SideT = 0.014,
					Bands = { { "lean", 0.008 } :: Band }, -- 0.036 in all: about half the prop slice's SLICE_T, so it reads as shaved
					Wave = { Amp = 0.006, Cycles = 1 }, -- the sheet rises and falls Amp (up to twice it, crest to trough) over Cycles waves along L
					Curl = 6, -- degrees each end segment tips up
					Roll = 0.4,
					WidthJitter = 0.1,
					AcrossJitter = 0.008,
					YawJitter = 0.6,
					OutlineWaves = 1.7,
					OutlineSwell = 0.85, -- degrees of roll and turn; fractions of the width and of W; the outline's width swells in this many waves along L, this share of the jitter smooth and the rest random
					Flecks = {
						Top = 12,
						Bottom = 2,
						R = { 0.007, 0.015 },
						BlockShare = 0.2,
						BlockL = { 0.02, 0.04 },
						BlockAspect = 0.6,
						T = 0.006,
						Proud = 0.003,
						Along = 0.4,
						Across = 0.42,
					}, -- Along and Across: how far from a segment's middle a fleck may sit, as fractions of its length and width
					Sear = { 1, 1, 0, 1 }, -- grill-bar marks per segment on each side: a few short ones, so the sheet reads as one slice
				},
				thick = { -- samgyeopsal: a strip of pork belly, lean and fat in layers, a fat cap along one side, fat seams across
					Class = "Pork",
					L = D.CUT_L * V.PieceScale,
					W = D.CUT_W * 0.7 * V.PieceScale, -- a strip narrower than Props.cut's block, at PieceScale
					Segments = 4,
					Overlap = 1.15,
					SideT = 0.03, -- a crust
					Bands = { -- the belly's layers from the underside up
						{ "lean", 0.035 } :: Band,
						{ "fat", 0.03 } :: Band,
						{ "lean", 0.035 } :: Band,
						{ "fat", 0.02 } :: Band,
					},
					FatCap = 0.08, -- the fat edge's width along one long side
					CapJitter = 0.25, -- each segment's cap is up to this fraction wider or narrower
					Wave = { Amp = 0.006, Cycles = 1 },
					Curl = 4,
					Roll = 2,
					WidthJitter = 0.16,
					AcrossJitter = 0.05,
					YawJitter = 4,
					OutlineWaves = 1.3,
					OutlineSwell = 0.7,
					Seams = {
						Count = 2,
						W = { 0.03, 0.055 },
						Yaw = 6,
						Spread = 0.6,
						Run = 0.9,
						Wobble = 0.03,
						Drift = 0.02,
					}, -- pale fat seams through the top, a run of one piece per segment; W the width range, Yaw the scatter in degrees, Spread the share of the lean's width the seams are spread over, Run each piece's share of its segment's length, Wobble and Drift how far a piece strays along and across the line
					Flecks = {
						Top = 9,
						Bottom = 2,
						R = { 0.012, 0.026 },
						BlockShare = 0.25,
						BlockL = { 0.04, 0.07 },
						BlockAspect = 0.6,
						T = 0.008,
						Proud = 0.004,
						Along = 0.4,
						Across = 0.42,
					},
					Sear = { 1, 0, 1, 1 },
				},
			}

			-- ---- the stew pot (a black ttukbaegi), on the dolsot's footprint
			V.Pot = {
				R = D.DOLSOT_R,
				H = D.DOLSOT_H, -- the dolsot's radius and height: it takes the dolsot's place on the trivet
				FootR = 0.55,
				FootH = 0.03, -- the foot ring: a fraction of R; its height
				LowerR = 0.85,
				LowerH = 0.07, -- the rounded lower belly, a fraction of R
				BellyH = 0.08, -- the widest tier (R itself)
				WallR = 0.96,
				WallT = 0.035, -- the neck wall's outer radius (a fraction of R) and thickness: it narrows from the belly
				WallN = 14, -- the wall and lip are rings of this many chord blocks (a round form from parts)
				LipT = 0.055,
				LipH = 0.03, -- the rim lip: a little thicker than the wall
				EarW = 0.1,
				EarT = 0.05,
				EarH = 0.035, -- the two ear handles: length out from the wall, width, height
				EarZ = 0.78, -- their height as a fraction of H
				StewDrop = D.FOOT_H * 2, -- the stew surface this far under the rim (the dolsot's stew is a FOOT_H under)
				OilStep = -22, -- the stew's rim ring is the stew colour this many tone steps darker: a chili-oil edge
				SurfaceR = 0.8, -- the lighter bubbling surface inside the oil ring, a fraction of the stew's radius
				Tofu = 4,
				TofuSize = 0.07, -- cubes of tofu afloat, their edge (a stew pot's width over nine); each a cube with a turned cube through it, so the corners are cut
				Zucchini = 4,
				ZucchiniR = 0.05,
				ZucchiniT = 0.014,
				ZucchiniRind = 0.82,
				ZucchiniLean = 55, -- half-moons: coins standing half under the stew, their radius, thickness, the flesh's share of the rind's radius, and the degrees their face leans up
				Scallion = 6,
				ScallionR = 0.028,
				ScallionT = 0.01,
				ScallionHole = 0.55, -- scallion rings lying on the stew: radius, thickness, the pale core's share of the radius
				Meat = 3,
				MeatL = 0.11,
				MeatW = 0.07,
				MeatT = 0.025, -- pork slices (Pork) afloat
				Kimchi = 3,
				KimchiSize = 0.1,
				KimchiCurl = 28, -- kimchi pieces (Kimchi, a tone lighter) afloat, each with a curled edge tipped up this many degrees
				PieceStep = 18, -- kimchi pieces are the stew colour this many tone steps lighter
				Sink = 0.4, -- afloat pieces sit this fraction of their height under the surface
				Scatter = 0.62, -- pieces lie within this fraction of the surface's radius
				Spots = 9,
				SpotR = { 0.015, 0.04 }, -- chili-oil spots on the surface: count, radius range
				SheenR = 0.96, -- the oil film's radius as a fraction of the surface's: it stops short of the oil ring
				TofuTurn = 45, -- the second cube through each tofu is turned this many degrees
				ZucchiniSink = 0.15, -- a half-moon's centre sits this fraction of its radius under the surface
				KimchiH = 0.4,
				KimchiW = 0.7,
				KimchiTurn = 0.35,
				KimchiCurlW = 0.6, -- a kimchi piece: its height and width as fractions of KimchiSize; the curled end's length as a fraction of it, and its width as a fraction of it
			}
			V.Finish = {
				Pot = { Base = P.Hood, Toward = P.Bark, Mix = 0.3 }, -- black earthenware: Hood's matte black warmed toward Bark's brown
				Stone = { Base = P.BlackStone, Toward = P.Concrete, Mix = 0.75 }, -- the meat plates' grey stone: Slate lifted most of the way from black to Concrete's grey, so it parts from a black table
				SojuLiquid = { Base = P.SojuGlass, Toward = P.Ceramic, Mix = 0.6, Material = P.Ceramic[1] }, -- soju: opaque (a transparent part vanishes behind Glass), a pale green-white
				Beer = { Base = P.Ember, Toward = P.Gold, Mix = 0.45, Material = P.Ceramic[1] }, -- beer: opaque golden lager, Ember's orange lifted toward Gold
				Cap = { Base = P.SojuGlass, Toward = P.Hood, Mix = 0.35, Material = P.Ceramic[1] }, -- the soju bottle's screw cap: the glass green, darker
				LabelBand = { Base = P.SojuGlass, Material = P.Ceramic[1] }, -- the label's green bands: the soju glass colour, opaque
				Walnut = P.Walnut,
				Brass = P.Brass,
				Ceramic = P.Ceramic,
				Foam = P.Ceramic, -- the tray, its edge, the dishes and plates, the beer's head
				Glass = P.Glass, -- the shot glass and beer glass
				Bubble = { Base = P.Kimchi, Toward = P.Oak, Mix = 0.6, Transparency = 0.4 }, -- a bubble: the stew toward Oak's tan and see-through, so it reads as foam, not an egg
				Tofu = { Base = P.Ceramic, Toward = P.Oak, Mix = 0.3 }, -- tofu: Ceramic's white warmed toward Oak so it does not glare against the red
				Zucchini = { Base = P.Greens, Toward = P.Hood, Mix = 0.25 }, -- the half-moons' rind: Greens a little darker
				ZucchiniFlesh = { Base = P.Greens, Toward = P.Ceramic, Mix = 0.7 }, -- their pale flesh: Greens most of the way to Ceramic
				Scallion = { Base = P.Greens, Toward = P.Hood, Mix = 0.1 }, -- scallion rings: Greens, a touch darker
				ScallionCore = { Base = P.Greens, Toward = P.Ceramic, Mix = 0.55 }, -- a ring's pale core
				Oil = {
					Base = P.Kimchi,
					Toward = P.Brass,
					Mix = 0.35,
					Material = P.Ceramic[1],
					Transparency = 0.6,
					Reflectance = 0.12,
				}, -- the chili oil's sheen over the stew: Kimchi's red toward Brass, a glossy see-through film
				OilSpot = {
					Base = P.Kimchi,
					Toward = P.Brass,
					Mix = 0.6,
					Material = P.Ceramic[1],
					Transparency = 0.2,
					Reflectance = 0.15,
				}, -- an oil spot: lighter and clearer than the film
				Sprout = { Base = P.Ceramic, Toward = P.Oak, Mix = 0.25 }, -- bean sprouts' stems: pale, Ceramic a little toward Oak
				SproutHead = { Base = P.Brass, Material = P.Ceramic[1] }, -- their heads: a yellow bean, Brass's gold in SmoothPlastic (lightened by Pieces.sprout.HeadStep)
				SproutLiner = { Base = P.Ceramic, Toward = P.Brass, Mix = 0.65 }, -- the sprout dish's lining and smear: a warm tan, far enough from the stems that they read against it
				Sesame = { Base = P.Ceramic, Toward = P.Oak, Mix = 0.5 }, -- a sesame seed on the spinach
				Spinach = { Base = P.Greens, Toward = P.Hood, Mix = 0.62, Reflectance = 0.04 }, -- wilted spinach: Greens most of the way toward Hood's black, glossy with sesame oil
				SpinachLiner = { Base = P.Greens, Toward = P.Hood, Mix = 0.75 }, -- the spinach dish's lining and smear: a dark green, so the leaves read against it
				LeafStem = { Base = P.Kimchi, Toward = P.Ceramic, Mix = 0.7 }, -- a kimchi leaf's pale rib: Kimchi most of the way to Ceramic
				Glow = { Base = P.LedWhite, Transparency = 0.95 }, -- the tablet's faint glow: the house UI kit's LED white (the lift displays' and every screen's), thinned so it stays faint
				TabletGlass = { Base = P.Water, Material = P.BlackStone[1] }, -- the tablet's black glass: the house UI kit's Water colour (the host desk's tablet) in Slate's rough sheen, with no Reflectance: a smooth or glass material mirrors the sky's blue at the slab's tilt
			}
			V.Bubble = {
				Tag = "FoodStewBubble", -- the client animates the parts carrying this tag
				Count = 14,
				Min = 0.01,
				Max = 0.03, -- bubbles on the surface, their radius range: many and small, a simmer
				Reach = 0.78, -- they sit within this fraction of the surface's radius
				Rise = 0.03, -- an attribute for the client: how far a bubble swells upward before it bursts
				Period = { 0.7, 1.5 }, -- attribute: seconds a bubble lives, drawn per bubble
			}

			-- ---- the soju bottle: a slim cylinder of green glass, a long smooth shoulder into a long neck, a screw cap, a label band
			local sojuR = D.BOTTLE_R * 0.75 -- a slimmer body than the prop bottle's
			V.Soju = {
				R = sojuR,
				H = D.BOTTLE_H + D.NECK_H, -- the prop bottle's whole height: a body 0.3 across, as a real soju bottle is three times as tall as wide
				NeckR = sojuR * 0.42, -- the neck is 0.42 of the body's radius, as on a real bottle
				BodyShare = 0.56,
				ShoulderShare = 0.17, -- the body (base to the shoulder's start) and the shoulder as fractions of H; the neck and cap take the rest
				ShoulderSteps = 10, -- the shoulder is this many stacked discs following a smooth S curve: no visible steps at table distance
				NeckSteps = 2, -- the neck widens a little toward its foot in this many discs
				NeckFlare = 0.12, -- the neck's foot is this much wider than its top (a fraction)
				BaseT = 0.025, -- the thick glass base
				BaseTransparency = 0.1, -- the base is denser than the wall
				LipR = 0.012,
				LipH = 0.014, -- the lip ring round the neck's top (radius beyond the neck, height)
				CapH = 0.05,
				CapR = 0.1, -- the screw cap: its height, and how far wider than the neck it is (a fraction)
				CapRibs = 12,
				CapRibT = 0.006, -- the cap's grip: this many thin ribs round it, each this thick
				CapRibLow = 0.1,
				CapRibH = 0.8, -- each rib starts this fraction of the cap's height up and is this fraction of it high
				Wall = 0.015, -- the wall: the liquid is this much smaller in radius
				Fill = 0.9, -- liquid height as a fraction of the body above the base: soju to the shoulder's start
				LabelFrom = 0.16,
				LabelTo = 0.5, -- the label's span on the body, fractions of H (it ends under the body's top, BodyShare)
				LabelProud = 0.004, -- the label stands this much proud of the glass
				BandH = 0.018, -- the green band at the label's top and bottom
				TextW = 0.05,
				TextH = 0.13,
				TextT = 0.003, -- the name strip on the label's front and back
			}
			V.Bead = { -- condensation: a few tiny irregular near-transparent beads, two with drip trails, on the glass
				Count = 9,
				R = { 0.005, 0.011 }, -- radius range
				Sit = 0.2, -- the centre stands this fraction of its radius off the glass
				Transparency = 0.45, -- near-transparent
				Finish = { Base = P.Glass, Material = P.Ceramic[1] }, -- the house's glass colour in SmoothPlastic: a Glass bead on the Glass body vanishes into it
				Drips = 2,
				DripLen = 0.05,
				DripR = 0.004, -- drip trails: count, length and radius
				Margin = 0.02, -- beads keep this far from the label and the body's ends
				DripBand = 0.1, -- a drip starts this far down from the zone's top, at most
				DripBeadR = 1.4, -- the bead a drip ends in is this many times the trail's radius
			}

			-- ---- glasses
			V.Shot = {
				R = D.SHOT_R,
				H = D.SHOT_H, -- the prop shot glass
				BaseT = 0.035, -- the thick glass base
				BaseTransparency = 0.45, -- the base is denser than the wall
				Wall = 0.012, -- the liquid is this much smaller in radius
				Fill = 0.85, -- full: the liquid's height as a fraction of the room above the base
				LipN = 10,
				LipR = 0.006,
				LipT = 0.014,
				LipH = 0.014, -- the rolled rim: a ring of this many chord blocks, standing this far out of the wall, thick, and high
				FootR = 0.1,
				FootH = 0.01, -- the base flares into a foot disc this much wider than the glass (a fraction), this high
			}
			V.BeerGlass = {
				R = D.TUMBLER_R * 0.85,
				H = D.TUMBLER_H * 1.45, -- a tall straight beer glass, taller and slimmer than the tumbler
				BaseT = 0.06,
				BaseTransparency = 0.45,
				Wall = 0.018,
				Fill = 0.8, -- poured with the head: the room above the base
				HeadH = 0.07, -- the foam head's height
				Taper = { 0.9, 0.95, 1 }, -- the wall's three tiers from the base up, each this fraction of R: the glass widens toward the lip
				LipN = 12,
				LipR = 0.008,
				LipT = 0.016,
				LipH = 0.016, -- the rolled rim, as the shot glass's
				Crown = 0.8,
				CrownH = 0.02, -- the head's domed crown: a disc this fraction of the head's radius, this high
			}

			-- ---- plates
			local plateFoot, plateWell, plateBead = 0.02, 0.03, 0.012 -- the foot ring's, the well disc's and the rolled bead's heights
			V.Plate = {
				R = D.PLATE_R,
				T = D.PLATE_T, -- the setting's plate
				FootR = 0.6,
				FootH = plateFoot, -- the foot ring (fraction of R) and height
				WellT = plateWell, -- the well disc above the foot
				WellR = 0.78,
				StepH = 0.006, -- a stepped inner well: a disc this fraction of R, this high, on the well
				RimN = 14,
				RimT = 0.05, -- the raised rim: chord blocks, thickness
				Rim = D.PLATE_T - plateFoot - plateWell - plateBead, -- its height: the plate's T less the foot, the well and the rolled bead
				BeadT = 0.022,
				BeadH = plateBead, -- the rolled bead on the rim's outer edge: chord blocks this thick and high
			}
			V.StonePlate = {
				Margin = 0.1, -- the gap round the pieces
				T = 0.07,
				TopT = 0.03, -- the slab and the raised inset on it
				Inset = 0.05, -- the inset stands this far in from the slab's edge
				Lip = 0.02,
				LipW = 0.035, -- a low lip round the inset: its height and width
				Cols = 2, -- pieces in a row along the plate
				Yaw = 5, -- each piece is turned up to this many degrees off square
				Gap = 0.04, -- between pieces
			}
			V.Tray = { -- the walnut server tray with its brass edge and corners (decision 40)
				L = 2.8,
				W = 1.8, -- room for a plate (2 * PLATE_R) and two banchan dishes (2 * BANCHAN_R) with margins
				T = 0.07, -- the board
				Border = 0.1,
				BorderH = 0.05, -- the raised border
				Brass = 0.018, -- the brass cap on the border
				Planks = 3,
				PlankStep = 7, -- inlay strips in the board, each this many tone steps off the board's walnut
				HandleL = 0.5,
				HandleW = 0.05, -- brass hand-bars on the short ends: length and width
				Grain = { Count = 14, L = { 0.4, 1.6 }, W = 0.012, Step = -9 }, -- grain lines on the board: how many, their length range, width, and the tone steps darker than the board
				Corner = { Leg = 0.28, W = 0.06, Rivet = 0.016 }, -- the brass corner pieces: each arm's length and width, the rivet's radius
			}

			-- ---- banchan dishes (decision 40: small cream ceramic) and their contents (decision 8: they empty in stages)
			V.Banchan = {
				R = D.BANCHAN_R,
				H = D.BANCHAN_H, -- the prop dish
				FootR = 0.5,
				FootH = 0.03, -- the foot ring
				FloorT = 0.03, -- the floor of the dish above the foot
				WallN = 14,
				WallT = 0.035, -- the wall: chord blocks round the rim (enough that the dish reads round), thickness
				Lip = { T = 0.055, H = 0.022 }, -- the rolled lip: a ring of the same blocks, this thick (it flares out of the wall) and high
				Kind = { -- the piece shape of each food, by Kit.Finish.Banchan entry
					[P.Kimchi] = "leaf",
					[P.Greens] = "heap",
					[P.Ceramic] = "sprout",
					[P.Bark] = "cube",
				},
			}
			-- each kind's piece (every size in studs); Size the random scale range of a piece or lump; leaf: Roll the degrees it
			-- tips either way, RibAt and RibLen the rib's offset and length as fractions of L, CurlW the curled end's width
			-- as a fraction of W, CurlStep its tone step; heap: Sit how far a lump sinks (a fraction of its radius up)
			V.Pieces = {
				leaf = {
					L = 0.2,
					W = 0.12,
					T = 0.014,
					H = 0.035,
					Rib = 0.022,
					RibT = 0.006,
					Curl = 24,
					Turn = 0.55,
					Roll = 8,
					RibAt = -0.05,
					RibLen = 0.8,
					CurlW = 0.85,
					CurlStep = -8,
				}, -- kimchi: a leaf piece, how high one stands, its pale rib's width and thickness, the degrees its far end curls up, the share of its length the curled end covers
				sprout = {
					L = 0.26,
					R = 0.011,
					H = 0.035,
					Head = 0.022,
					HeadStep = 30,
					Lift = 14,
					Size = { 0.8, 1.2 },
					Split = 0.5,
					Bend = { 18, 34 },
					Liner = "SproutLiner",
				}, -- bean sprouts: a thin stem of two tubes, how high two stand, its head's radius, its head's tone steps lighter, the degrees it lies up off the dish, the share of its length before the bend, the degrees it bends (to either side), the lining finish (V.Finish) the dish takes under it
				heap = {
					R = 0.055,
					H = 0.03,
					Spread = 1.2,
					Squash = 0.5,
					Fit = 0.75,
					Blade = { 0.16, 0.24 },
					BladeW = { 0.1, 0.15 },
					T = 0.008,
					Tilt = 22,
					Tip = 0.4,
					TipW = 0.7,
					Curl = { 10, 30 },
					Turn = 25,
					Stem = { L = 0.14, W = 0.008, T = 0.006, Step = 22 },
					Seed = { L = 0.012, W = 0.007, T = 0.004 },
					Liner = "SpinachLiner",
				}, -- spinach: a loose low heap of wilted leaves and stems, a cluster of two leaves, a stem and a sesame seed: R and Spread how wide a cluster spreads, Squash how far the heap is pressed down (a fraction of its height), Fit the share of a piece's length that stays inside the dish's lining; Blade and BladeW a leaf's length and width ranges, T its thickness, Tilt the degrees it tips either way, Tip the share of the first leaf's length a wilted tip takes, TipW its width as a fraction of the blade's, Curl the degrees it curls up, Turn the degrees it turns off the blade; Stem a thin stem's size and tone steps lighter; Seed a sesame seed; Liner the lining finish (V.Finish) the dish takes under it
				cube = { S = 0.07, H = 0.07, Tilt = 18, Size = { 0.8, 1.2 } }, -- radish or potato: a cube, its edge and height, tilted up to this many degrees
			}
			V.Pile = {
				BaseH = 0.03, -- the juice that lines the dish under a half-full pile
				JuiceStep = -40, -- the juice is the food colour this many tone steps darker, so the pieces part from it
				Counts = { -- pieces in the heaped top, the half layer and the last bits, by kind
					leaf = { Mound = 6, Layer = 6, Little = 2 },
					sprout = { Mound = 6, Layer = 4, Little = 4 },
					heap = { Mound = 3, Layer = 3, Little = 2 },
					cube = { Mound = 10, Layer = 8, Little = 3 },
				},
				Jitter = 14, -- each piece's tone varies by up to this many steps
				Rise = 0.05, -- the heap's centre stands this much above its edge
				Stack = 1.2, -- a heaped piece also stands up to this many of its heights higher: they lie on one another
				Rest = 0.8, -- the heap's lowest piece stands this fraction of a piece's height above the dish's juice
				SmearAt = 0.5,
				LittleSpread = 0.6, -- the last smear sits this fraction of the inner radius off the middle; its bits scatter over this fraction of it
				MoundReach = 0.55,
				LayerReach = 0.85, -- pieces lie within these fractions of the dish's inner radius
				SmearR = 0.3, -- the last smear of sauce: a fraction of the inner radius
			}

			-- ---- the table tablet (decision 39): slim black glass on a small brass stand, a faint glow
			V.Tablet = {
				W = 0.62,
				D = 0.42,
				T = 0.022, -- the glass slab: smaller and thinner than the host desk's reservation tablet
				Tilt = 62, -- degrees the slab's face is tipped up from lying flat: it leans back toward a seated diner
				Foot = { W = 0.36, D = 0.34, T = 0.02 }, -- the stand's brass foot plate: deep enough to carry the strut behind the slab
				Lip = { H = 0.03, T = 0.014, Share = 0.8 }, -- the brass lip under the slab's lower edge: its height, thickness and share of the slab's width
				Strut = 0.02, -- the brass back strut's width and depth
				StrutAt = 0.65, -- where the strut meets the slab's back, as a fraction of the slab's length up from its lower edge
				Bezel = 0.04, -- the black glass border round the lit screen
				GlowT = D.COPLANAR_SET, -- the lit screen's thickness, standing just proud of the glass
				Rows = 3,
				RowH = 0.016,
				RowGap = 0.05,
				RowW = { 0.7, 0.5, 0.6 }, -- faint menu rows on the screen: how many, their height, the gap, their widths as fractions of the screen's
				RowTransparency = 0.7, -- the rows glow a little more than the screen
			}
			-- ---- the tablet's note (decisions 39, 41): a short line or two of Kit.Food.Menu's words on the screen's face, in the
			-- house sign type and the UI kit's lit type (Kit.Display.Led), over the faint rows while a tray is coming and after the
			-- check (FoodModels.note). The world-display rule's spacing is the screen UI's, drawn at the note's text size: Px studs
			-- for each px of Kit.Display's spacing at LabelTextSize (a label's), so each line is its own label of LabelHeight,
			-- RowGap apart, PanelPadding in from the screen's edges (set below)
			V.TabletNote = {
				Name = "Note", -- the SurfaceGui's name on the screen part
				Pps = 4 * D.WORDMARK_PPS, -- its pixels per stud: the screen is a few tenths of a stud, so four times the signs'
				Line = 0.04, -- a line's text height, studs: ORDER ON ITS WAY in one row inside the screen's margins
				Lines = 2, -- the most lines a note has (THANK YOU over 0 WON)
				Color = Kit.Display.Led, -- the lit type's colour
			}
			do
				local n, Dp = V.TabletNote, Kit.Display
				n.Px = n.Line / Dp.LabelTextSize
				n.Margin, n.Row, n.Gap = Dp.PanelPadding * n.Px, Dp.LabelHeight * n.Px, Dp.RowGap * n.Px
				local depth = V.Tablet.D - 2 * V.Tablet.Bezel -- the screen's height on its face
				assert(
					n.Lines * n.Row + (n.Lines - 1) * n.Gap + 2 * n.Margin <= depth,
					"Kit.Food.Models.TabletNote: its lines and margins don't fit the screen"
				)
			end
			-- ---- the gift card (decision 28 of 6c-design; Food lays it beside a gift's first item): a folded paper tent
			-- card standing on its two feet, FROM over the sender's name on both faces (brief 22 item 39), a brass strip along
			-- each foot
			V.GiftCard = {
				W = 0.34, -- the card's width, studs (along its fold)
				Base = 0.1, -- the tent's footprint across the fold: its two feet this far apart
				H = 0.17, -- the fold's height
				T = 0.008, -- the paper's thickness
				Trim = { H = 0.012, T = 0.012 }, -- the brass strip on each foot: its height, and its thickness across the panel
				Paper = P.Ceramic,
				Ink = P.Hood,
				Brass = P.Brass, -- the cream paper, the dark lettering, the strips
				Pps = 8 * D.WORDMARK_PPS, -- the lettering's pixels per stud: a card is a few tenths of a stud wide
				Text = 0.021, -- the lettering's height, studs: FROM and the name each one row of LabelHeight, RowGap
				-- apart, PanelPadding round them on a panel's face (as the tablet's note: Px, set below);
				-- a 20-character name fits the face's width at this size (tests/menulayout.luau), a wider
				-- one is set smaller, still one row (FoodModels.giftCard)
				From = "FROM", -- the first row; the sender's name, in capitals, is the second
				KitchenFrom = "FROM THE KITCHEN", -- a player cook's card for a player diner (TEAM): smaller if too wide
				KitchenKey = "kitchenFrom", -- the tray payload field that carries the cook's name
				GuiName = "GiftFrom", -- the SurfaceGui's name on each face
			}
			do
				local g, Dp = V.GiftCard, Kit.Display
				g.Px = g.Text / Dp.LabelTextSize
				g.Margin, g.Row, g.Gap = Dp.PanelPadding * g.Px, Dp.LabelHeight * g.Px, Dp.RowGap * g.Px
				local face = math.sqrt(g.H * g.H + (g.Base / 2) ^ 2) -- a panel's slope length: its face's height
				assert(
					2 * g.Row + g.Gap + 2 * g.Margin <= face,
					"Kit.Food.Models.GiftCard: its rows and margins don't fit a face"
				)
				assert(g.Margin >= g.Trim.H, "Kit.Food.Models.GiftCard: its lettering would reach the brass strip")
			end
			for name, cut in V.Cuts do -- a mark count per segment
				assert(
					#cut.Sear == cut.Segments,
					"Kit.Food.Models: the " .. name .. " cut's Sear list is not one per segment"
				)
			end
			return V
		end)(),
		-- The menu data's vocabulary and the MENU panel (decisions 3, 38; ReplicatedStorage.DalbitFood.MenuData and
		-- MenuPanel, ServerScriptService.DalbitFood.MenuRules and Menu). Published on ReplicatedStorage.DalbitFood.Menu, one
		-- attribute per entry, so every list is comma-separated; the items themselves go as JSON in ItemsAttribute.
		Menu = {
			-- what an item may be (MenuData.check)
			Categories = "GRILL,SETS,PLATES,DRINKS,DESSERTS,SIGNATURE,AFTER DARK", -- the panel's chips, in order (decision 38; AFTER DARK, 6c-design 31, is a tab MenuData.tabs gates and shows on UMBRA's tablet only)
			Classes = "Drink,Banchan,Plate,Stew,Dessert,MeatThin,MeatThick,Set", -- the kitchen classes a ticket's jobs follow
			Places = "Grill,Trench,GlassBar,Umbra,Eclipse,Cart,Jeongja," .. SKY_CAR_BAR.Place, -- where an item may be ordered: the tablets' Place values (decision 30)
			-- the places with a bar of their own (decisions 24, 29): the glass bar, UMBRA's, ECLIPSE's service bar, the
			-- terrace cart, the jeongja (the park's tea attendant's, brief 67) and the sky car bay's bar (proposals (d))
			BarPlaces = "GlassBar,Umbra,Eclipse,Cart," .. Kit.SkyGarden.Place .. "," .. SKY_CAR_BAR.Place,
			BarClasses = "Drink", -- what a bar makes at its place (MenuData.barMakes): the drinks; food comes from the kitchen
			-- (decision 19)
			-- the bar places whose bar makes every class on its menu instead of BarClasses (answer 19: the cart's drinks,
			-- plates, stews, desserts and corn dogs are the cart bartender's; the jeongja's tea, drinks and desserts the tea
			-- attendant's)
			BarAllPlaces = "Cart," .. Kit.SkyGarden.Place,
			-- each place's words for the MENU panel's title row at a tablet place (OpenMenu's where.name, unless its
			-- Attachment names itself: Kit.Food.Table.TabletPlaceTitleAttribute)
			PlaceNames = {
				Grill = "GRILL",
				Trench = "TRENCH",
				GlassBar = "GLASS BAR",
				Umbra = "UMBRA",
				Eclipse = "ECLIPSE",
				Cart = "THE CART",
				Jeongja = "JEONGJA",
				[SKY_CAR_BAR.Place] = SKY_CAR_BAR.Name,
			},
			-- the drinks the bay bar lists at its place (MenuData.addBayBar; drinks only, brief 68 item 47)
			BayBarItems = "Soju,Makgeolli,BarleyTea",
			DefaultPlace = "Grill", -- the place a table's menu lists until the table says its own
			PlaceAttribute = "Place", -- the attribute on a table's tablet naming its place (one of Places); DefaultPlace without it
			ItemsAttribute = "Items", -- the attribute holding the item list as JSON
			-- the remotes: the folder, the Configuration and its RemoteEvents (ReplicatedStorage.DalbitFood)
			Folder = "DalbitFood",
			ConfigName = "Menu",
			RemotesName = "Remotes",
			RemoteOpen = "OpenMenu", -- server to client: the table's key, its place and where, or nil to close; a fourth
			-- value, the table a moved place left, re-points an open panel (MenuServer.follow)
			RemoteOrder = "Order", -- client to server: the table's key, the basket and the client's number for it (seq);
			-- server to client, its answer: that seq and whether the order was taken
			RemoteCheck = "Check", -- client to server: the table's key
			RemoteOrders = "Orders", -- server to client: the table's key, its open orders, whether the check was asked for
			-- and its open items ({ player, table, seated }: MenuData.held's counts)
			RemoteGifts = "Gifts", -- server to client: whether gift orders are on, and the tables a gift may go to
			RemoteGift = "Gift", -- client to server: the table to send to and the item
			RemoteGiftResult = "GiftResult", -- server to client: whether the gift went, and why not when it did not
			RemoteGrill = "Grill", -- client to server: the table's key (REQUEST GRILL; a second press cancels)
			RemoteGrillState = "GrillState", -- server to client: the table's key and its chip's state (TablesideNames.Chip)
			States = "Sent,Cooking,ChefPlate,OnItsWay", -- an open order's states, in the order it passes through them
			-- (ChefPlate in place of Cooking and OnItsWay once 6b2's chef plates it)
			-- the kitchen step an item's `step` names (MenuData), in the order the panel prefers when two items finish
			-- together: an order in StepState shows its slowest item's Step<step> word (MenuData.step; brief 22 item 31)
			Steps = "Pouring,Preparing,Cooking",
			StepState = "Cooking",
			-- limits the server holds a client to (MenuRules); the panel stops at the same numbers
			MaxPerItem = 10, -- one item at most this many in an order: a big table's round, never a flood
			MaxLines = 8, -- different items in one order
			MaxPerOrder = 24, -- all items in one order: a full round for a six-top with a few extra
			-- open items (brief 22 items 30 and 46): what the table holds, an item from its order until it is finished or
			-- cleared (in progress, then on the table: TableHolds); an order fits only while the player's and the table's open
			-- items stay within these caps
			MaxOpenPerPlayer = 24, -- one player's open items at their table
			MaxOpenPerDiner = 24, -- a table's open items per diner seated there now (its occupied seats): 144 at a full 6-top
			MaxKeyLength = 64, -- characters of a table's key; the keys are short names
			OrderGap = 2, -- seconds between one player's orders: a double press never sends twice
			CheckGap = 10, -- seconds between one player's checks
			GiftGap = 5, -- seconds between one player's gifts: a gift order is a whole ticket for another table
			GiftMaxOpen = 4, -- unfinished gifts a table holds at most (on their way, or laid and not finished); the next
			-- is refused (GiftWordTooManyGifts). Gifts hold no slot of the table's open items
			GiftMaxTargets = 60, -- tables the server lists for a gift: the nearest numbers first
			-- the panel's words (all through HudText, in capitals)
			Title = "MENU",
			OrderFormat = "ORDER %d", -- string.format with the items in the basket
			-- ORDER's words in the order bar (OrderBarRules.orderWord): an empty basket, one item, more (string.format with
			-- the items in the basket)
			OrderEmptyText = "ORDER",
			OrderOneFormat = "ORDER %d ITEM",
			OrderItemsFormat = "ORDER %d ITEMS",
			CheckText = "CHECK",
			-- JOIN (brief 29, builder1's JOIN MY TABLE): a chip beside CHECK, CHECK's size, shown while the panel is open at a
			-- table of JoinPlaces (a grill table's, not a tablet place's) and the module JoinModule (ReplicatedStorage.DalbitFood.
			-- PartyClient, builder1's) is there; a press calls its openJoin()
			JoinText = "JOIN",
			JoinPlaces = "Grill,Trench",
			JoinModule = "PartyClient",
			-- REQUEST GRILL (brief 61 item 57): a chip in the bar's CHECK and JOIN row at the tables of GrillPlaces, three
			-- states: ask, asked (a second press cancels), and nothing to grill yet
			GrillText = "REQUEST GRILL",
			GrillAskedText = "GRILL REQUESTED",
			GrillOrderFirstText = "ORDER MEAT FIRST",
			GrillPlaces = "Grill,Trench",
			-- the title row's place name (OpenMenu's `where`, a tablet place's name): at most this many characters, so it fits
			-- beside the title and SEND with its seat (studio/services/ReplicatedStorage/DalbitFood/tests/menulayout.luau)
			WhereNameMax = 24,
			OrdersHeading = "YOUR ORDERS",
			NoOrders = "NO OPEN ORDERS",
			NoItems = "NOTHING HERE YET", -- a category with no item for this table
			PlusText = "+",
			MinusText = "-",
			OrderLineFormat = "%d X %s", -- string.format with an item's count and name, in an open order's line
			OrderLineSeparator = ", ",
			MoreFormat = "+%d MORE", -- an open order's line is its first item and this, with the count of its other items'
			-- kinds (MenuLayout.orderLine): one row however long the order
			SendText = "SEND", -- the chip that starts a gift order (shown only while gift orders are on)
			GiftTitleItem = "SEND: PICK AN ITEM", -- the title while a gift's item is being picked
			GiftTitleTable = "SEND %s TO", -- string.format with the picked item's name, while its table is being picked
			GiftPickText = "PICK", -- an item row's chip while picking a gift's item
			GiftToText = "SEND", -- a table row's chip while picking its table
			GiftNoTables = "NO TABLE SEATED TO SEND TO",
			GiftSent = "GIFT SENT",
			GiftRefused = "GIFT REFUSED", -- the title after a refusal with no word of its own (GiftWord<Reason>)
			CancelText = "CANCEL", -- the title's cancel while a gift is picked, and on a refusal's strip
			GiftSentToFormat = "TO %s", -- string.format with the table's name, under the gift's item once it is sent
			GiftSentStatus = "SENT", -- the sent gift's row: its status where a row's action stands
			GiftWordNobodySeated = "NOBODY SEATED THERE",
			GiftWordWrongPlace = "NOT SERVED THERE",
			GiftWordLocked = "NOT UNLOCKED",
			GiftWordOwnTable = "THAT IS YOUR TABLE",
			GiftWordTooSoon = "WAIT A MOMENT", -- a gift inside GiftGap of the last (MenuRules.Reason.TooSoon)
			GiftWordTooManyGifts = "TOO MANY GIFTS THERE", -- the table holds GiftMaxOpen unfinished gifts
			TableFormat = "TABLE %s", -- string.format with a table's number, in a gift's table list
			SeatedFormat = "%d SEATED", -- string.format with the seated count, under a table's name
			CheckThanks = "THANK YOU", -- the check (decision 41): the words on the panel and the tablet once it is asked for
			CheckTotal = "0 WON",
			TabletOnItsWay = "ORDER ON ITS WAY", -- the tablet's note while a player's tray is coming
			TabletNoteState = "OnItsWay", -- the state (one of States) of a ticket whose tray the tablet announces
			StateSent = "SENT",
			StepPouring = "POURING", -- a drink
			StepPreparing = "PREPARING", -- raw cuts and sets for the grill, desserts and the banchan refill
			StepCooking = "COOKING", -- hot plates and stews
			-- the counts on the item rows and the order row; a counter at its cap is lit
			CountFormat = "%d / %d", -- string.format with an item's count in the basket and MaxPerItem
			OpenPlayerFormat = "YOU %d / %d", -- string.format with the player's open items and basket, and MaxOpenPerPlayer
			OpenTableFormat = "TABLE %d / %d", -- string.format with the table's open items and basket, and its cap
			-- why ORDER is held (MenuData.held's reason): the words ORDER shows instead
			HeldWordPlayerFull = "YOUR SHARE IS FULL",
			HeldWordTableFull = "TABLE FULL",
			StateOnItsWay = "ON ITS WAY",
			StateChefPlate = "CHEF'S PLATE",
			-- the panel's sizes, px at ReferenceHeight under the HUD scale (the spacing system's grid)
			PanelWidth = 110 * Kit.Display.Unit, -- three category chips a row, each a whole 32 Units, between PanelPadding and
			-- RowGap; an item row's text column holds the longest English line and a name with its tag
			-- (studio/services/ReplicatedStorage/DalbitFood/tests/menulayout.luau)
			ListRows = 6, -- the item list's whole rows on a tall screen; a shorter one shows fewer whole rows, one at
			-- least (MenuLayout.fit), and the panel's height follows
			MinListRows = 2, -- the fewest whole rows the list shows while the screen has room: on a screen where the chips'
			-- grid would leave fewer, the chips stand in one row that scrolls across (MenuLayout.fit)
			ChipColumns = 3, -- category chips a row: six chips in two rows of three, each wide enough for SIGNATURE
			RowHeight = Kit.Display.TargetHeight, -- an item row, TargetHeight tall: its name (NameHeight) over its English line (LabelHeight), centred
			NameHeight = 5 * Kit.Display.Unit, -- the name's line: one line of ChipTextSize
			-- a MENU card's name stays one row (brief 36 answer 23): it shrinks from ChipTextSize just enough to fit beside its
			-- tag, never below the Label size (MenuCardText.name)
			NameMinTextSize = Kit.Display.LabelTextSize,
			GlyphSize = 10 * Kit.Display.Unit, -- an item's glyph box, a little under the row's height
			OrdersLines = 3, -- the open orders' window: this many whole lines (OrdersHeight, set below); more scroll
			FlashSeconds = 0.6, -- how long CHECK stays lit after a press, and a changed order's line stays lit: long enough to read as received
			NoteSeconds = 3, -- how long GIFT SENT or a gift's refusal holds the panel's title: long enough to read
			-- the player's toast (the MOON toast, Kit.Profile.Client.Toast) when an order or a check is refused, an order
			-- can't be delivered, or a move takes their orders along (FoodNotice): the words by reason (MenuRules.Reason,
			-- MenuData.Reason, FoodNotice.REASON), one for every reason an order or a check can be refused for; a reason with
			-- none here shows Refused (the gift's, which the panel shows, and the menu's own checks never reach the toast).
			-- TooSoon, Locked, PlayerFull and TableFull are the panel's own words, set below the Kit.Food table
			Notice = {
				Refused = "NOT SENT",
				NotHere = "ONLY AT YOUR OWN TABLE",
				WrongPlace = "NOT SERVED HERE",
				UnknownItem = "NOT ON THE MENU",
				BadKey = "NOT A TABLE",
				NotATable = "ORDER NOT READ",
				BadCount = "NOT A WHOLE COUNT",
				Empty = "NOTHING IN THE ORDER",
				TooManyLines = "TOO MANY DIFFERENT ITEMS",
				TooMany = "TOO MANY IN ONE ORDER",
				NoKitchen = "KITCHEN CLOSED",
				NotServed = "NOBODY SERVES HERE NOW",
				Followed = "YOUR DRINKS FOLLOW YOU",
				FoodStays = "YOUR FOOD STAYS WHERE YOU ORDERED",
				NotFollowed = "AN ORDER STAYED WHERE YOU ORDERED",
				-- a held glass or bottle with nothing left (FoodNotice.forHand): it stays in hand, and the hand puts it back
				-- by a right click or a tap on its spot (HandIntent.back, HandIntent's Place); EmptyBottle's are the same,
				-- set below the Kit.Food table
				EmptyGlass = "EMPTY  RIGHT-CLICK OR TAP ITS SPOT TO PUT IT BACK",
			},
			-- seconds one reason stays quiet for one player after it shows: a held tap shows it once, for as long as a
			-- toast holds the screen
			NoticeGap = Kit.Profile.Client.ToastSeconds,
		},
		-- The grill tables at runtime (ServerScriptService.DalbitFood: Tables, Setting, Food; FoodRules holds the pure rules)
		Table = {
			-- the registry: the grill table models (their names' patterns, under the Building) whose grill the runtime tags
			Kinds = { "^GrillTable_", "^TerraceGrill_", "^Soban_", "^Soban$" },
			GrillPan = "GrillPan", -- the grill's pan (Furniture.grill): its diameter is the grate's, the cooking area
			LargeSeats = 6, -- a table seating at least this many has the Large grill (the 6-tops, the 6-seat
			-- sobans and the terrace's), fewer the Small (2-tops, lower 4-tops, the lower soban)
			-- the empty setting (Setting): the chunk TableSetting_<x>_<y> sharing the table model's <x>_<y>; a table named
			-- without them (the lower west Soban) takes the nearest unmatched chunk within SettingReach of its grill (the
			-- trench's settings arrive marked Kit.Grills.SettingOf). The grill Part the runtime adds in a grill table's model
			-- is named Kit.Grills.Tag
			SettingPrefix = "TableSetting_",
			SettingReach = Plan.TABLE_DEPTH, -- a table's depth: a chunk further off belongs to another table
			-- the empty setting's parts that always stay shown, never a place's: the table number (Props.tableNumber's)
			KeepVisible = { NumberBase = true, NumberStem = true, NumberPlate = true },
			-- whose place an empty-setting part is (Setting, SettingPieces.owners; brief 22 item 40): a seat's plate is the
			-- empty setting's plate (SettingPlate) nearest the seat, and a part belongs to the seat whose plate is nearest its
			-- centre when that centre lies within PlaceReach of the plate's centre and at most PlaceToward past it toward the
			-- grill (along the seat-to-plate line); any other part is table-wide. Measured on the builds' settings
			-- (Props.places, Props.spreadSetting, Dining's pairSetting): a place's own parts lie at most 1.35 from their plate
			-- (the water cup) and 0.48 toward the grill (the chopstick rest); the nearest table-wide parts are a 4-top's utensil
			-- box chopsticks 1.57 off (0.71 toward the grill), a 2-top's bud vase 1.625 off on the plate's line, a 4-top's
			-- end-row shot glass 1.66 off and a 6-top's end rows 0.92 toward the grill. Each value lies between, at least 0.1
			-- clear of both sides
			PlaceReach = 1.45,
			PlaceToward = 0.6,
			-- the menu's classes as the kitchen's (Kit.Food.Kitchen.Classes): raw meat and sets go as a MeatSet (cut and
			-- portioned on the line); a dessert is plated from the line like a plate
			KitchenClass = {
				Drink = "Drink",
				Banchan = "Banchan",
				Plate = "Plate",
				Stew = "Stew",
				Dessert = "Plate",
				MeatThin = "MeatSet",
				MeatThick = "MeatSet",
				Set = "MeatSet",
			},
			-- the kitchen classes that are personal (brief 22 item 38): a player's own drinks follow them to another table;
			-- every other class is the table's (shared), and stays while anyone is seated there
			PersonalClasses = { Drink = true },
			-- the menu's meat classes as the grill's (Kit.Food.Grill.Classes): a set's cuts grill as the thick ones
			GrillClass = { MeatThin = "Thin", MeatThick = "Thick", Set = "Thick" },
			CutKind = { Thin = "thin", Thick = "thick" }, -- a grill class's cut model (Kit.Food.Models.Cuts)
			NpcCuts = { Thin = 1, Thick = 1 }, -- an NPC party's meat set, by grill class weight: as often brisket as belly
			-- a ticket's state (Kitchen.STATES) as the MENU panel's (Kit.Food.Menu.States): printed and waiting is Sent,
			-- on the line or the pass is Cooking, plated and on its way to the table is OnItsWay
			TicketState = {
				Held = "Sent",
				Rail = "Sent",
				Cooking = "Cooking",
				Ready = "Cooking",
				Plating = "Cooking",
				Plated = "OnItsWay",
				Loading = "OnItsWay",
				InLift = "OnItsWay",
				Arrived = "OnItsWay",
				Carried = "OnItsWay",
			},
			ChefPlateState = "ChefPlate", -- the panel's state for a ticket the chef plated (Kitchen.claimPlate), from then on
			-- what a delivered tray lays on the table, per item of its class (PlatePieces is set below, from the stone plate)
			BanchanPer = 2, -- banchan dishes per Banchan item: a pair a round
			GlassesPerBottle = 2, -- soju glasses poured from one bottle: a bottle for every two drinks
			GrillGap = 0.05, -- studs between pieces laid on the grill: a sliver of grate shows between them
			RoundAttribute = "GrillRound", -- on a grill table's runtime grill Part: its cooking area is the pan's circle
			-- the tablet (decision 39): placed by its grill Part's Kit.Grills.TabletAt (a world CFrame: the foot's centre,
			-- turned as the diners face); a grill table without one gets its unseated end, the tablet's centre this far in
			-- from the top's edge (its slab's width: the foot and the slab stay on the top), turned as a diner facing that
			-- end. Tuned in Play
			TabletInset = Kit.Detail.HOST_TABLET_W,
			-- a tablet place (decisions 24-30; a place with no grill: the glass bar, UMBRA, ECLIPSE, the cart, the jeongja): an
			-- Attachment named TabletPlaceName and tagged TabletPlaceTag, anywhere in the Workspace; its WorldCFrame is the
			-- tablet's foot centre turned as its diners face (a grill's TabletAt), its TabletPlaceAttribute a
			-- Kit.Food.Menu.Places entry (the menu it lists), its TabletPlaceKeyAttribute its key (unique among the grills
			-- and places: its orders' table key), and its ObjectValue TabletPlaceSeats names its seats (a Folder of
			-- ObjectValues to the Seats, a grill's Kit.Grills.SeatList shape, or a Folder or Model holding the Seats)
			TabletPlaceTag = "DalbitTabletPlace",
			TabletPlaceName = "TabletPlace",
			TabletPlaceAttribute = "Place",
			TabletPlaceKeyAttribute = "Key",
			TabletPlaceSeats = "Seats",
			-- optional on a tablet place's Attachment: its own words for the MENU panel's title row (in capitals; else
			-- Kit.Food.Menu.PlaceNames' for its place), and false to build no tablet there (its seats' MENU prompts are
			-- the way in; a tray with no top at its seat is laid at the tablet of another key of the same place)
			TabletPlaceTitleAttribute = "Name",
			TabletPlaceTabletAttribute = "Tablet",
			-- a set-down anchor (C8: a bare ledge or rail, no seats and no device): an Attachment named SetDownName on the
			-- ledge's top Part, tagged SetDownTag, at the top face's centre (its Y up), with SetDownKeyAttribute its key
			-- (SetDownKeyPrefix and the ledge's name: unique among the grills and places, its Spots folder's name) and
			-- SetDownSizeAttribute (Vector3, flat: X and Z, in the Attachment's own axes) the top's area its Ledge spot
			-- takes. A top longer than SetDownSpan carries one anchor per SetDownSpan of its length (Kit.setDowns)
			SetDownTag = "DalbitSetDown",
			SetDownName = "SetDown",
			SetDownKeyAttribute = "Key",
			SetDownSizeAttribute = "Size",
			SetDownKeyPrefix = "Ledge_",
			-- every seat of a tablet place carries a MENU prompt of its own (PromptName, the tablet prompt's words and
			-- look), tagged SeatPromptTag; the client shows it to that seat's occupant only (SeatMenuClient)
			SeatPromptTag = "DalbitSeatMenu",
			-- the tablet's prompt: a press (as the seats'), reached from a 6-top's far seat (one place past a seat prompt's
			-- reach), with the seats' slack for a position the server sees late
			PromptName = "MenuPrompt",
			ActionText = "MENU",
			ObjectText = "TABLET",
			HoldDuration = Kit.Seats.HoldDuration,
			Distance = Kit.Seats.Distance + Plan.SEAT_PITCH,
			Reach = Kit.Seats.Reach,
			-- the runtime's events live in ServerStorage.<Eat.ServerFolder>; its folders and remotes are Eat's names (the
			-- contract's)
			-- the runtime's own names: Workspace.<Eat.WorkspaceFolder>.<TabletsFolder> holds the tablets and .<SettingsFolder>
			-- the diners' plates; a delivered meat plate counts its raw pieces left in PiecesAttribute; SettingPlate is the
			-- empty setting's plate part (Props.plate), whose place a diner's live plate takes
			TabletsFolder = "Tablets",
			SettingsFolder = "Settings",
			PiecesAttribute = "Pieces",
			SettingPlate = "Plate",
			NumberPlate = "NumberPlate", -- the table number plate's part in its empty setting (Props.tableNumber): seat 1 is
			-- the seat nearest it (Kit.Food.Place)
			MealEvent = "MealComplete",
			SpillEvent = "Spill", -- each spill in a meal: the event in ServerStorage.<Eat.ServerFolder> (FoodMeals)
			-- a gift (6c's): the event in ServerStorage.<Eat.ServerFolder> fired as it is delivered, and the attributes on
			-- the delivered models naming its giver
			GiftEvent = "GiftDelivered",
			GiftFromAttribute = "GiftFrom",
			GiftNameAttribute = "GiftName",
			Tick = 0.5, -- seconds between the runtime's passes (sittings, open orders): a sit or a state
			-- change shows within a moment
			SittingGrace = 5, -- seconds a table (or a player's meal) stays sat after its last diner stands: a
			-- reseat or a slide along a bench does not end the sitting
			HelpChance = 0.5, -- the chance a server acting at a grill table takes a neglected piece there (decision 5):
			-- about every other table visit, "sometimes"
			-- NPC diners place a strip at a time (decision 17), as long as the grill has room for one (its slots,
			-- Kit.Food.Grill.Capacity), one placed every NpcPlaceGap seconds, while a raw meat plate has any
			NpcPlaceGap = { 3, 6 },
		},
		-- A diner's place, and telling a player their table and seat (brief 22 items 27-29, the user; ServerScriptService.
		-- DalbitFood.Setting, the pure PlaceRules, the client ReplicatedStorage.DalbitFood.PlaceClient). A player's place
		-- holds until they pay the CHECK, leave the server, or have been off the table's seats for Hold; an NPC's for
		-- Kit.Food.Table.SittingGrace. Setting publishes a dining player's state under the Player as the Folder DineFolder
		-- (attributes Table: the table's name, FoodRules.tableName, or "" when its plate has no number; Seat: their place's seat number; Away; the ObjectValue
		-- Place: their place's Seat; the Folder Seats: an ObjectValue per seat of the table named by its number, with Mat
		-- and MatSize, the place's mat round its pieces, and Held, another diner's place there). Seats are numbered
		-- clockwise seen from above from the seat nearest the table's number plate (Kit.Food.Table.NumberPlate), or from
		-- the seat furthest plan north at a table without one.
		Place = {
			Hold = 180, -- seconds a player's place holds while they are away (the user: 3 minutes)
			DineFolder = "Dine",
			SeatsFolder = "Seats",
			PlaceRef = "Place",
			TableAttribute = "Table",
			KeyAttribute = "Key", -- the table's GrillKey: its tablet's prompt shows to this player alone (item 32)
			SeatAttribute = "Seat",
			AwayAttribute = "Away",
			MatAttribute = "Mat", -- a CFrame: the mat's centre on the top, X along the diner's right, -Z toward the grill
			MatSizeAttribute = "MatSize", -- a Vector3: X across the place, Z along it
			HeldAttribute = "Held",
			-- the offer (item 38): sitting at another table while their place holds, Dine carries the ObjectValue OfferRef
			-- (that seat) and OfferTable (its table's name, "" with no number), OfferJoin (others sit there), OfferHeld
			-- (another diner's place is on that seat), OfferMat and OfferMatSize (that seat's mat), then OfferSeat (its number)
			OfferRef = "Offer",
			OfferTableAttribute = "OfferTable",
			OfferSeatAttribute = "OfferSeat",
			OfferJoinAttribute = "OfferJoin",
			OfferHeldAttribute = "OfferHeld",
			OfferMatAttribute = "OfferMat",
			OfferMatSizeAttribute = "OfferMatSize",
			-- a player with no place at the table settled on another diner's place (held while that diner is away): the
			-- Player carries TakenMatSize and then TakenMat (that place's mat) while they sit there, and their client shows
			-- TakenText over it
			TakenMatAttribute = "PlaceTakenMat",
			TakenMatSizeAttribute = "PlaceTakenMatSize",
			Remote = "Place", -- Remotes.<Remote>: the client's (SwitchAction, seat)
			SwitchAction = "switch", -- the remote's one action: move the place to that seat
			MatMargin = 0.1, -- studs the mat reaches past its pieces' footprints
			-- the in-world label (the user: in-world, not a screen banner): a black-glass label in a brass hairline frame,
			-- cool-white type, one row, over the near edge of the place, facing the camera
			LabelFormat = "%s | SEAT %d", -- the table's name and the seat's number, on first sitting
			SeatOnlyFormat = "SEAT %d", -- the same at a table whose plate carries no number (Table "")
			SwitchFormat = "YOUR PLACE IS SEAT %d", -- over a chair that is not their place, on KEEP (a table with no number)
			NoteTableFormat = "YOUR PLACE IS %s, SEAT %d", -- the same with the place's table name (item 38)
			TakenText = "SOMEONE'S PLACE", -- over another diner's place a player with none sits at (TakenMatAttribute)
			LabelWidth = 3, -- studs: the user's "about 3 studs wide", the least; a longer text widens it
			LabelHeight = 0.45, -- studs: the text's row (a chip's height of the spacing system, as its design px);
			-- the label adds the card's PanelPadding round it at the same scale
			LabelLift = 1.5, -- studs over the top: the user's "about 1.5"
			LabelFadeIn = 0.3, -- seconds
			LabelHold = 3, -- seconds shown at full: the user's "holds 3 s"
			LabelFadeOut = 0.6, -- seconds
			FrameColor = Kit.Palette.Brass[2], -- the lift displays' brass, as the label's and the disc's hairline frame
			-- the lit place: a thin cool-white line round the player's own mat, shown only with the labels (their fades and
			-- hold) and on a return to the place (item 34)
			HairlineWidth = 0.01, -- studs: an outline at a diner's distance, not a selection box
			HairlineLift = 0.01, -- studs over the top, clear of it
			HairlineTransparency = 0.6, -- at rest: present, quiet
			-- the way-back disc over the player's chair while they are away
			DiscSize = 0.5, -- studs across: marks the chair, small beside the grill
			DiscLift = 0.4, -- studs over the top of the chair's back, over its far side from the grill
			-- the away timer: a thin ring round the disc (FrameColor, the brass) that starts a full circle and sweeps shut
			-- clockwise from twelve o'clock to nothing over Hold, counted from the server's away start
			-- on Dine while away: the server time (workspace:GetServerTimeNow()) their place's hold counts from; Setting
			-- writes it with Away, the client reads it
			AwaySinceAttribute = "AwaySince",
			-- design px (at a disc's ButtonSize) of the ring, outside the disc's rim: a thin line
			AwayRingWidth = 3,
			-- px (at the HUD scale) across the screen copy, ring included; inside the edge disc's ButtonSize cell it stands in
			AwayScreenSize = 12 * Kit.Display.Unit,
			-- the copy's name in Kit.Display.EdgeButtons (the top disc, after PHOTO)
			EdgeName = "Away",
			-- LocalPlayer attribute true while the copy shows (Kit.Display.EdgePresence)
			EdgeShownAttribute = "AwayRingShown",
			-- the switch card (item 29): bottom centre, above the jump button's zone
			CardTimeout = 10, -- seconds before the card closes as KEEP (the user's 10 s)
			-- px at ReferenceHeight from the screen's bottom edge to the card: the screen margin over one edge disc's
			-- height, just above a phone's jump button
			CardBottom = Kit.Display.ScreenMargin + Kit.Display.ButtonSize,
			AskFormat = "SWITCH TO SEAT %d?", -- another seat at their own table
			AskTableFormat = "SWITCH TO %s, SEAT %d?", -- a seat at an empty table (item 38)
			JoinFormat = "JOIN %s, SEAT %d?", -- a seat at a table where others sit
			JoinSeatFormat = "JOIN SEAT %d?", -- the same at a table with no number
			SwitchText = "SWITCH",
			JoinText = "JOIN", -- the card's yes at a table where others sit (JoinFormat)
			KeepFormat = "KEEP SEAT %d", -- KEEP names their current place
			KeepTableFormat = "KEEP %s, SEAT %d", -- with its table's name, when the move is to another table
			-- the card's look (brief 36 panel 12): the question in MessageTextSize on a row AskHeight px tall, the two
			-- choices in equal halves, the card at least CardMinWidth px wide (the spec's switch card)
			AskHeight = 6 * Kit.Display.Unit,
			CardMinWidth = 130 * Kit.Display.Unit,
			-- the caption under the way-back disc, and the brass hairline that joins the place label to its mat (FrameColor,
			-- HairlineWidth thick) at this transparency: a quiet tie, under the label's frame
			WayBackText = "WAY BACK",
			LinkTransparency = 0.4,
			DisplayOrder = Kit.House.HudDisplayOrder, -- the HUDs' order
		},
		-- Eating, pouring and the toast (decisions 8, 9, 22, e; ServerScriptService.DalbitFood.Eat and Toast, the pure rules
		-- ReplicatedStorage.DalbitFood.Interact, the client ReplicatedStorage.DalbitFood.FoodClient). Eat publishes these on
		-- the Configuration ReplicatedStorage.DalbitFood.<ConfigName>: each number or string an attribute, each table as JSON
		-- under its name, the anim ids resolved from Kit.Npc.Anim (Anim_<act>) and Kit.Food.Grill as GrillJson.
		Eat = {
			ConfigName = "Eat",
			-- the contract's names (docs/detail-notes/6b/interfaces.md), one source for the server and the client
			WorkspaceFolder = "DalbitFood", -- Workspace.DalbitFood
			GrillsFolder = "Grills", -- Workspace.DalbitFood/Grills/<GrillKey>/Piece_<id>
			TablesFolder = "Tables", -- Workspace.DalbitFood/Tables/<GrillKey>/<item>
			RemotesName = "Remotes", -- ReplicatedStorage.DalbitFood.Remotes
			RemoteAct = "Act",
			RemoteGrill = "Grill",
			RemoteToastCue = "ToastCue",
			GrillTag = "DalbitGrill", -- the grill Part's tag; GrillKeyAttribute names its grill
			GrillKeyAttribute = "GrillKey",
			ServerFolder = "DalbitFood", -- ServerStorage.DalbitFood, which holds CallName
			ToastEvent = "ToastDone", -- a BindableEvent there: (key, players, count, kind, meals) once per toast, at
			-- its cue; meals[i] players[i]'s served meal id or false (Toast.bind)
			CallName = "EatCall", -- a BindableFunction: Invoke(name, ...) runs Eat.<name> (Eat.CALLS) in the live
			-- server, for a command-bar run (its require is not the game's)
			HeldName = "Held", -- the held model under the character
			HeldItemAttribute = "HeldItem",
			HeldKindAttribute = "HeldKind",
			SipAtAttribute = "SipAt",
			ItemAttribute = "FoodItem",
			KindAttribute = "FoodKind",
			LevelAttribute = "Level",
			FillAttribute = "Fill",
			SideAttribute = "FoodSide",
			RoleAttribute = "FoodRole",
			-- the meat class (a FoodTone class, "Beef" or "Pork") on a piece Model, which FoodModels.meat sets: the piece's
			-- Grill Class (Thin, Thick) does not give it
			MeatClassAttribute = "MeatClass",
			Piece = "Piece", -- the kind Interact gives a taken piece (a Grill-encoded Model off the grill): eaten like a dish
			-- reach: studs from a diner's root to the item they pick or the glass they pour into: two table depths, across a
			-- table and along a six-top from a corner seat
			Reach = Plan.TABLE_DEPTH * 2,
			ClickRange = 100, -- studs a click's ray reaches from the camera: a camera zoomed out over a table still hits it;
			-- the server holds the Reach
			-- seconds between one diner's acts of a kind (Interact.limiter): a double click never sends twice, and a bite or
			-- sip waits about the length of its gesture; toast is set below (a toast's lead and settle)
			Gaps = { pick = 0.4, bite = 1.2, sip = 1.2, pour = 2, drop = 0.4, grill = 0.3 },
			-- bites a held food gives before the hand is empty, by its Hand.ITEM kind (FoodActRules.FOOD; brief 31, the
			-- user: "I want all food to support multi bite"): Default for every kind not named. A wrap is a mouthful more than
			-- a piece; a rice bowl keeps brief 22 item 43's count. Each bite is one Act bite: one SipAt, one MEAL bite
			Bites = { Default = 2, Wrap = 3, Rice = 5 },
			-- sips a full glass gives, by its model's name (FoodModels: SojuGlass, BeerGlass); Default for any other glass:
			-- a shot in one sip, a beer glass (beer or somaek) and the tower's champagne coupe (its HeldItem, Kit.Bars.Tower
			-- .Item) in three, a water cup (WaterCup, the cup's vessel name) in two (brief 37 answer 74)
			Sips = { SojuGlass = 1, BeerGlass = 3, WaterCup = 2, ChampagneTower = 3, Default = 3 },
			PourShots = 7, -- glasses a full soju bottle pours: 360 ml into about 50 ml shots
			ToastLead = 1.5, -- seconds from the toast's start to its cue: the cue reaches every client, and an NPC picks
			-- up its glass, before anyone raises one
			ToastSettle = 3, -- seconds after the cue a member stays in the toast (about the Toast gesture's length): no
			-- second toast for them before it ends
			-- keys (Enum.KeyCode names): put the held item back; start the toast; the modifier that makes a click a toast
			DropKey = "R",
			ToastKey = "T",
			ToastModifier = "LeftAlt",
			-- the gestures by act, Kit.Npc.Anim keys, each played once (a player's on their own Animator, seated or not; the
			-- toast's is an NPC's and the cue's default: a player raises with Kit.Food.Tools.UseAnims' Toast at a house toast)
			Anims = {
				place = "ChopsticksPick",
				take = "ChopsticksPick",
				bite = "Eat",
				sip = "Drink",
				pour = "PourTwoHanded",
				toast = "Toast",
			},
			AnimFade = Kit.Emotes.FadeTime, -- the emote wheel's blend
			AnimPriority = "Action", -- above the sit pose and the walk, as the emotes
			-- the toast's clink: one sound at the members' centre on the cue (decision e), heard round the table as its
			-- sizzle is. The user auditions it
			Clink = {
				id = 9114618736,
				name = "Glass Tinks 1 (PSE)",
				why = "the group toast's clink: a tonal glass tink, close up (3.6 s), the ringing toast of the 5d audio list "
					.. "(docs/detail-notes/5d/audio-candidates.md 4b); Glass Clinks 19 (9114596533) is the drier alternative",
				volume = 0.6,
				life = 4,
			}, -- seconds the client keeps the clink's carrier: past the 3.6 s take
			ClinkMode = Kit.Sound.Sizzle.mode.Name,
			ClinkNear = Kit.Sound.Sizzle.near,
			ClinkFar = Kit.Sound.Sizzle.far,
			ClinkCarrier = Kit.Detail.CARRIER_T, -- the clink's hidden carrier part: the house's sound carriers' size
			-- the held item in the hand: the hand part (R15, and R6's arm), the item's pivot this fraction of its height
			-- under the hand's fist (its grip attachment, below; the hand's centre without one: a glass held round its
			-- middle) and this many studs ahead of it along the hand's look; tuned in Play. GripPartLeft and GripPartLeftR6:
			-- the LEFT-HANDED hand a food or drink is held in (Kit.Food.Hand.LeftHandedAttr; EatHeldModel's gripModel, hold
			-- and holdFood)
			GripPart = "RightHand",
			GripPartR6 = "Right Arm",
			GripPartLeft = "LeftHand",
			GripPartLeftR6 = "Left Arm",
			GripDown = 0.5,
			GripOut = 0.15,
			-- the grip attachment in each hand part (Roblox's names, R15's hand and R6's arm alike): where the avatar's own
			-- body puts its fist, the point a held item is gripped at (ServerScriptService.DalbitFood.ToolGrip); a hand with
			-- none grips at its centre
			GripAttachment = "RightGripAttachment",
			GripAttachmentLeft = "LeftGripAttachment",
			-- the chopsticks and the morsel they hold (a held Food): stainless Korean chopsticks, a pair Gap apart; the morsel
			-- takes its colour from the dish
			Chopsticks = { L = 0.75, W = 0.03, Gap = 0.05, Finish = Kit.Palette.Stainless },
			Morsel = { L = 0.16, W = 0.1, H = 0.06 },
			-- where the chopsticks pinch an item that keeps its own size (a grill piece, a leaf, a wrap): this share of its
			-- longest side in from one end, the rest reaching out from the tips (brief 74 item 35)
			TipGripShare = 0.1,
			-- the client's grill: pieces and grills within ColourRange of the camera are coloured and smoke (Ambient's
			-- range); the table's Smoke emitter runs at SmokeRate times (1 + SmokeLift x the grill's smoke level) and its
			-- sizzle fader at SizzleSeated times (1 + SizzleLift x the sizzle level) while pieces cook: a thick column as a
			-- piece burns, the sizzle loud as pieces cook; with none on the grill both are back at Ambient's and
			-- SeatResponse's levels
			ColourRange = Kit.Motion.Range,
			SmokeRate = Kit.Motion.SmokeRate,
			SmokeTag = Kit.Motion.SmokeTag,
			SmokeLift = 4,
			SizzleLift = 1,
			SizzleRest = Kit.Sound.Sizzle.rest,
			SizzleSeated = Kit.Sound.Sizzle.seated,
			SizzleRef = "Sizzle", -- the table model's ObjectValue naming its sizzle fader (Build.sizzle)
		},
	}
	-- the toast's words that are the panel's own (Kit.Food.Menu.Notice's header)
	do
		local menu = Kit.Food.Menu
		menu.Notice.TooSoon = menu.GiftWordTooSoon
		menu.Notice.Locked = menu.GiftWordLocked
		menu.Notice.PlayerFull = menu.HeldWordPlayerFull
		menu.Notice.TableFull = menu.HeldWordTableFull
		menu.Notice.EmptyBottle = menu.Notice.EmptyGlass
	end
	Kit.Food.Eat.Gaps.toast = Kit.Food.Eat.ToastLead + Kit.Food.Eat.ToastSettle
	-- seconds between one player's SWITCH requests the server acts on (Setting.connect's limiter): one per runtime pass
	Kit.Food.Place.SwitchGap = Kit.Food.Table.Tick
	-- studs from a toaster's root to the diners who join a toast beside its table's seats (brief 37 answer 96): a pick's reach
	Kit.Food.Eat.ToastRange = Kit.Food.Eat.Reach
	-- the shared dishes' portions (brief 22 item 43: "stew pot 8 spoonfuls for the table, a banchan dish 6 pieces"; "A
	-- plate is 6 bites"; brief 37 answer 142: "A pick takes one portion and the plate visibly shrinks a step every pick (6
	-- picks empty it); the stew pot gets a portion count"; FoodActRules, EatFood): Dish, the morsels a shared dish gives by
	-- its FoodKind before it is empty (a garlic dish, FoodKind Side, as a banchan dish), the stew pot's its full pot's
	-- spoonfuls (its live count is the Stew model's, Kit.Food.Stew: boiling and water move it). LeftAttribute: the share
	-- (0..1) of a dish's portions left, beside its Level, which the client's look steps by within the Level
	-- (FoodActRules.stepAt). The bites each held morsel gives are Kit.Food.Eat.Bites
	Kit.Food.Eat.Portions = {
		Dish = { Banchan = 6, Plate = 6, Side = 6, Stew = Kit.Food.Stew.Spoonfuls },
		LeftAttribute = "DishLeft",
	}
end
