-- Offline tests for the visible tray (brief 22 item 42; interfaces.md C6): TrayRules' split of a ticket's pieces over
-- one or two boards (a small order on one, a big order on two, the overflow past two, a piece wider than the board, an
-- empty plan, meat plates as rectangles lying along the board, a piece turned to fit and plates past two boards), the C1 spot kind of a piece, the set-down's target, a seat group's holder path, FoodTray.setDown
-- refusing a ticket whose table is gone or a tray it did not fill and emptying a tray at an NPC party's seat group (by
-- FoodBus.groupFor or the holder's path), a table job's load and record match (TrayRules.jobLoad, jobMatches), and
-- FoodTray.trayForJob with its set-down (plain stand-ins for the tray, the grate's builder and the tables; no Instance
-- is made), and FoodTray.pickup (the stamp each trayFor leaves for the order row's carry). Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/tray.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The expectations are
-- worked out by hand from the stand-ins, not computed by the code under test.
local TrayRules = require("../TrayRules")
local FoodTray = require("../FoodTray")
local FoodNames = require("../FoodNames")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end
local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end
local function indices(slots): string
	local out = {}
	for _, s in slots do
		table.insert(out, tostring(s.index))
	end
	return table.concat(out, ",")
end

-- stand-ins: the walnut tray's board inside its border (2.8 by 1.8 less a 0.1 border each side), pieces 0.04 apart;
-- a meat plate's radius 0.8 (1.6 across: the board's width), a soju bottle's 0.12, a shot glass's 0.09
local BOARD = { l = 2.6, w = 1.6 }
local GAP, TRAYS = 0.04, 2
local R = TrayRules.round
local MEAT, BOTTLE, GLASS = R(0.8), R(0.12), R(0.09)

test("a small order rides on one tray, largest first along the board", function()
	local split = TrayRules.split({ GLASS, MEAT, BOTTLE }, BOARD, GAP, TRAYS)
	eq(#split.trays, 1, "trays")
	eq(#split.overflow, 0, "overflow")
	eq(indices(split.trays[1]), "1,2,3", "slots by index")
	local byIndex = {}
	for _, s in split.trays[1] do
		byIndex[s.index] = s
	end
	-- the meat plate first at the row's start: centre 0.8 in from the left end, on the board's middle line
	near(byIndex[2].x, -1.3 + 0.8, "meat x")
	near(byIndex[2].y, -0.8 + 0.8, "meat y")
	-- the bottle next, after the plate and a gap: 1.64 along, its centre 0.12 further, 0.12 up from the near edge
	near(byIndex[3].x, -1.3 + 1.64 + 0.12, "bottle x")
	near(byIndex[3].y, -0.8 + 0.12, "bottle y")
	-- the glass after the bottle: 1.64 + 0.28 along
	near(byIndex[1].x, -1.3 + 1.92 + 0.09, "glass x")
end)

test("a big order splits over two trays", function()
	-- two meat plates, a bottle, four glasses: the second plate has no room beside the first; the bottle and three
	-- glasses fill the first tray's row (1.64, 1.92, 2.14, 2.36, 2.58 along), the fourth glass goes to the second
	local split = TrayRules.split({ MEAT, MEAT, BOTTLE, GLASS, GLASS, GLASS, GLASS }, BOARD, GAP, TRAYS)
	eq(#split.trays, 2, "trays")
	eq(#split.overflow, 0, "overflow")
	eq(indices(split.trays[1]), "1,3,4,5,6", "first tray")
	eq(indices(split.trays[2]), "2,7", "second tray")
end)

test("past two trays the rest overflows, laid with the last", function()
	local split = TrayRules.split({ MEAT, MEAT, MEAT }, BOARD, GAP, TRAYS)
	eq(#split.trays, 2, "trays")
	eq(#split.overflow, 1, "overflow count")
	eq(split.overflow[1], 3, "the third plate")
end)

test("a piece wider than the board overflows, and there is still one tray", function()
	local split = TrayRules.split({ R(1.0) }, BOARD, GAP, TRAYS)
	eq(#split.trays, 1, "trays")
	eq(#split.trays[1], 0, "an empty board")
	eq(split.overflow[1], 1, "overflow")
end)

test("an empty plan (a refill only) is one empty tray", function()
	local split = TrayRules.split({}, BOARD, GAP, TRAYS)
	eq(#split.trays, 1, "trays")
	eq(#split.trays[1], 0, "slots")
	eq(#split.overflow, 0, "overflow")
end)

test("a piece fitting the board exactly is held", function()
	local split = TrayRules.split({ R(0.8), R(0.8) }, { l = 1.6, w = 1.6 }, 0, 1)
	eq(#split.trays[1], 1, "one plate on the board")
	eq(split.overflow[1], 2, "the other overflows on one tray")
end)

-- stand-ins for the stone plates (FoodModels.plateSize): a thick cut's 1.74 along by 0.975 across, a thin cut's 1.59 by
-- 0.99; their diagonals (about 2.0 and 1.87) are wider than the board, their sides are not
local THICK, THIN = { l = 1.74, w = 0.975 }, { l = 1.59, w = 0.99 }

test("meat plates lie along the board as rectangles, with no overflow", function()
	-- by the extent across: the thin plate (0.99) first, then the thick (0.975), the bottle, the glass. The thin plate
	-- starts row one (0.99 high, 1.63 used); the thick has no room after it (1.63 + 1.74) nor in a second row
	-- (1.03 + 0.975 > 1.6), so it starts the second tray; the bottle (1.63 to 1.87) and the glass (1.91 to 2.09) join
	-- row one
	local split = TrayRules.split({ THICK, GLASS, THIN, BOTTLE }, BOARD, GAP, TRAYS)
	eq(#split.overflow, 0, "overflow")
	eq(#split.trays, 2, "trays")
	eq(indices(split.trays[1]), "2,3,4", "first tray")
	eq(indices(split.trays[2]), "1", "second tray")
	local byIndex = {}
	for _, s in split.trays[1] do
		byIndex[s.index] = s
	end
	near(byIndex[3].x, -1.3 + 0.795, "thin plate x")
	near(byIndex[3].y, -0.8 + 0.495, "thin plate y")
	eq(byIndex[3].turned, false, "the thin plate lies as built")
	near(byIndex[4].x, -1.3 + 1.63 + 0.12, "bottle x")
	near(byIndex[2].x, -1.3 + 1.91 + 0.09, "glass x")
	local thick = split.trays[2][1]
	near(thick.x, -1.3 + 0.87, "thick plate x")
	near(thick.y, -0.8 + 0.4875, "thick plate y")
	eq(thick.turned, false, "the thick plate lies as built")
end)

test("a piece longer across than along turns a quarter to lie along the board", function()
	local split = TrayRules.split({ { l = 0.975, w = 1.74 } }, BOARD, GAP, TRAYS)
	eq(#split.overflow, 0, "overflow")
	local s = split.trays[1][1]
	eq(s.turned, true, "turned")
	near(s.x, -1.3 + 0.87, "x along its length")
	near(s.y, -0.8 + 0.4875, "y across its width")
end)

test("a piece that fits only across the board lies across", function()
	-- 1.5 by 0.8 on a 1.0 by 1.6 board: too long to lie along it, so it lies across, turned a quarter
	local split = TrayRules.split({ { l = 1.5, w = 0.8 } }, { l = 1.0, w = 1.6 }, 0, 1)
	eq(#split.overflow, 0, "overflow")
	eq(split.trays[1][1].turned, true, "turned to fit")
	near(split.trays[1][1].y, -0.8 + 0.75, "y across its length")
end)

test("plates past two boards still overflow", function()
	-- one plate a board (two rows: 0.975 + 0.04 + 0.975 > 1.6), so the third and fourth have no room
	local split = TrayRules.split({ THICK, THICK, THIN, THICK }, BOARD, GAP, TRAYS)
	eq(#split.trays, 2, "trays")
	eq(#split.overflow, 2, "overflow count")
	eq(indices(split.trays[1]), "3", "the thin plate first")
	eq(indices(split.trays[2]), "1", "then the first thick")
	eq(split.overflow[1], 2, "the second thick")
	eq(split.overflow[2], 4, "the third thick")
end)

test("each piece's C1 spot kind", function()
	local kinds = { Drink = "D", Bottle = "B", Bowl = "W" }
	local F = TrayRules.FOOD_KIND
	eq(TrayRules.spotKind(F.Glass, kinds), "D", "glass")
	eq(TrayRules.spotKind(F.Bottle, kinds), "B", "bottle")
	eq(TrayRules.spotKind(F.Stew, kinds), "W", "stew")
	eq(TrayRules.spotKind("Meat", kinds), nil, "a dish takes a free spot")
	eq(TrayRules.spotKind(nil, kinds), nil, "no kind")
end)

test("a set-down's target", function()
	local T = TrayRules.TARGET
	eq(TrayRules.target(true, false), T.Lay, "a grill table")
	eq(TrayRules.target(false, true), T.Seat, "a tablet place")
	eq(TrayRules.target(false, false), T.Gone, "no table")
	eq(TrayRules.target(false, false, true), T.Table, "a seat group")
	eq(TrayRules.target(true, false, true), T.Lay, "a grill before a seat group")
	eq(TrayRules.target(false, true, true), T.Seat, "a tablet place before a seat group")
	eq(TrayRules.target(false, false, false), T.Gone, "no seat group")
end)

test("a seat group's holder path", function()
	local function path(key: string): string
		return table.concat(TrayRules.holderPath(key), "|")
	end
	eq(
		path("Workspace.Dalbit.Building.Lower.Bar.BarStools#4"),
		"Workspace|Dalbit|Building|Lower|Bar|BarStools",
		"a chunk"
	)
	eq(
		path("Workspace.Dalbit.Building.Lower.Communal.Rows#12"),
		"Workspace|Dalbit|Building|Lower|Communal|Rows",
		"two digits"
	)
	eq(path("Workspace.Dalbit.Building.Lower.Cluster_1"), "Workspace|Dalbit|Building|Lower|Cluster_1", "a whole holder")
	eq(path("Workspace.Dalbit.Bar#Top"), "Workspace|Dalbit|Bar#Top", "a # not before digits at the end")
	eq(path("Workspace.Dalbit.Bar#4.Seat"), "Workspace|Dalbit|Bar#4|Seat", "a # inside the path")
	eq(path("Booth#"), "Booth#", "a # with no digits")
	eq(#TrayRules.holderPath(""), 0, "an empty key")
	eq(#TrayRules.holderPath("#3"), 0, "a suffix alone")
end)

-- FoodTray with stand-ins: Tables knows one grill key "G1"; lay.place counts its calls
local placed = 0
local m = {
	Kit = {
		Food = {
			Detail = { Attr = {} },
			Tray = { Trays = TRAYS, Gap = GAP },
			Models = { Tray = { L = 2.8, W = 1.8, Border = 0.1 } },
		},
	},
	Tables = {
		grillOf = function(key: string)
			return if key == "G1" then {} else nil
		end,
		placeOf = function(_key: string)
			return nil
		end,
	},
	FoodModels = {},
	TableItems = {},
}
local lay = {
	place = function()
		placed += 1
		return {}
	end,
}
local tray = FoodTray.new(m, lay, { TableDetail = {}, Spots = {} })

test("setDown returns false for a missing table and lays nothing", function()
	eq(tray.setDown({ id = 7, key = "Gone1" }, {}), false, "a table that is gone")
	eq(placed, 0, "nothing laid")
end)

test("setDown returns false for a tray trayFor did not fill", function()
	eq(tray.setDown({ id = 8, key = "G1" }, {}), false, "an unknown tray")
	eq(placed, 0, "nothing laid")
end)

test("setDown returns false for a record that is not a ticket", function()
	eq(tray.setDown(nil, {}), false, "no ticket")
	eq(tray.setDown({ id = 9 }, {}), false, "no key")
end)

-- ---------------------------------------------------------------- table jobs (SwapGrate, ReplaceWater)
local JOBS = { SwapGrate = "SwapGrate", ReplaceWater = "ReplaceWater" }
local SPOTS = { Grill = "GrillSpot", Bottle = "BottleSpot" }

test("a table job's load and the spot kind it lands on", function()
	local L = TrayRules.LOAD
	local grate = TrayRules.jobLoad("SwapGrate", JOBS, SPOTS)
	eq(grate ~= nil and grate.load, L.Grate, "SwapGrate's load")
	eq(grate ~= nil and grate.spotKind, "GrillSpot", "the grate lands on the Grill spot")
	local water = TrayRules.jobLoad("ReplaceWater", JOBS, SPOTS)
	eq(water ~= nil and water.load, L.WaterBottle, "ReplaceWater's load")
	eq(water ~= nil and water.spotKind, "BottleSpot", "the bottle lands on the Bottle spot")
	eq(TrayRules.jobLoad("WipeSpill", JOBS, SPOTS), nil, "a job that carries nothing")
	eq(TrayRules.jobLoad(nil, JOBS, SPOTS), nil, "no kind")
end)

test("a set-down's job record matches the job its tray was filled for", function()
	eq(
		TrayRules.jobMatches({ kind = "SwapGrate", key = "G1", spot = "Grill", id = 3 }, "SwapGrate", "G1"),
		true,
		"Done"
	)
	eq(TrayRules.jobMatches({ kind = "SwapGrate", id = 3, party = "p" }, "SwapGrate", "G1"), true, "Service's job")
	eq(TrayRules.jobMatches({ kind = "ReplaceWater", key = "G1" }, "SwapGrate", "G1"), false, "another kind")
	eq(TrayRules.jobMatches({ kind = "SwapGrate", key = "G2" }, "SwapGrate", "G1"), false, "another table")
	eq(TrayRules.jobMatches(nil, "SwapGrate", "G1"), false, "no record")
end)

-- stand-ins for a tray: a model whose only part is its board (so no weld is made), and a grate builder that records
local destroyed = 0
local function fakeTray(): any
	local board = {
		IsA = function()
			return true
		end,
	}
	return {
		GetDescendants = function()
			return { board }
		end,
		FindFirstChild = function(_, name: string)
			return if name == FoodNames.TRAY.Base then board else nil
		end,
		Destroying = {
			Connect = function()
				return { Disconnect = function() end }
			end,
		},
		Destroy = function() end,
	}
end
local grateAttrs = {}
local fakeKit = {
	newModel = function()
		return {
			SetAttribute = function(_, k: string, v: any)
				grateAttrs[k] = v
			end,
			Destroy = function()
				destroyed += 1
			end,
		}
	end,
	block = function() end,
	seal = function() end,
}
local m2 = {
	Kit = {
		Food = {
			Detail = { Attr = { Fill = "Fill", Pivot = "Pivot" } },
			Tray = { Trays = TRAYS, Gap = GAP },
			Models = { Tray = { L = 2.8, W = 1.8, Border = 0.1 } },
			Pour = { WaterBottle = "WaterBottle" },
		},
		Npc = { JobProps = { SwapGrate = { Fresh = { { size = { 1, 0.1, 1 }, at = { 0, 0, 0 }, look = {} } } } } },
	},
	Tables = m.Tables,
	FoodModels = {
		tray = function()
			return { model = fakeTray(), z = 0.1 }
		end,
	},
	TableItems = {
		pivot = function()
			return 0
		end,
	},
}
local jobSpots = { KIND = { Grill = "GrillSpot", Bottle = "BottleSpot" }, ATTR = { Kind = "SpotKind" } }
-- no recipe offline: the water bottle rides unseen, warned
local noRecipes = {
	recipe = function()
		return nil
	end,
}
local jobTray =
	FoodTray.new(m2, lay, { TableDetail = noRecipes, Spots = jobSpots, FoodModelKit = fakeKit, JobKinds = JOBS })

test("trayForJob refuses a job that carries nothing, a bad key and no job kinds", function()
	eq(#jobTray.trayForJob("WipeSpill", "G1"), 0, "WipeSpill")
	eq(#jobTray.trayForJob("SwapGrate", (nil :: any) :: string), 0, "no key")
	eq(#tray.trayForJob("SwapGrate", "G1"), 0, "no job kinds")
end)

test("SwapGrate's tray carries the grate tagged for the Grill spot; its set-down leaves the table alone", function()
	local trays = jobTray.trayForJob("SwapGrate", "G1", "Grill")
	eq(#trays, 1, "one tray")
	eq(trays[1].PrimaryPart ~= nil, true, "PrimaryPart Board")
	eq(grateAttrs.SpotKind, "GrillSpot", "the grate's spot kind")
	local before = placed
	eq(jobTray.setDown({ kind = "SwapGrate", key = "G2", id = 1 }, trays[1]), false, "another table's job")
	eq(destroyed, 0, "the grate stays on the refused tray")
	eq(jobTray.setDown({ kind = "SwapGrate", key = "G1", spot = "Grill", id = 1 }, trays[1]), true, "set down")
	eq(destroyed, 1, "the grate left the tray")
	eq(placed, before, "nothing laid at the table")
	eq(jobTray.setDown({ kind = "SwapGrate", key = "G1", id = 1 }, trays[1]), false, "only once")
end)

test("ReplaceWater's set-down at a table that is gone keeps the tray", function()
	local trays = jobTray.trayForJob("ReplaceWater", "Gone1", "Bottle")
	eq(#trays, 1, "one tray")
	eq(jobTray.setDown({ kind = "ReplaceWater", key = "Gone1", id = 2 }, trays[1]), false, "the table is gone")
	eq(jobTray.setDown({ kind = "ReplaceWater", id = 2 }, trays[1]), false, "still gone")
end)

test("a tray is dressed with its meshes as Kit.Food.Mesh.TrayRecipe when FoodMeshModels is there", function()
	local dressed = {}
	local mk = table.clone(m2)
	mk.Kit = table.clone(m2.Kit)
	mk.Kit.Food = table.clone(m2.Kit.Food)
	mk.Kit.Food.Mesh = { TrayRecipe = "TestTray" }
	local meshes: any = {
		dress = function(model: any, recipe: string, attrs: any): boolean
			table.insert(dressed, { model = model, recipe = recipe, attrs = attrs })
			return true
		end,
	}
	local t = FoodTray.new(mk, lay, {
		TableDetail = noRecipes,
		Spots = jobSpots,
		FoodModelKit = fakeKit,
		FoodMeshModels = meshes,
		JobKinds = JOBS,
	})
	local trays = t.trayForJob("ReplaceWater", "G1", "Bottle")
	eq(#trays, 1, "one tray")
	eq(#dressed, 1, "dressed once")
	eq(dressed[1].recipe, "TestTray", "as the tray's pseudo-recipe")
	eq(dressed[1].model, trays[1], "the tray it returned")
	eq(trays[1].PrimaryPart ~= nil, true, "its Board still leads")
end)

-- ---------------------------------------------------------------- seat groups (an NPC party's table with no grill)
-- a stand-in instance tree: each node's children by name
local function node(children: { [string]: any }): any
	return {
		FindFirstChild = function(_, name: string)
			return children[name]
		end,
	}
end
local holderRoot = node({ Workspace = node({ Bar = node({ BarStools = node({}) }) }) })
local emptyPlan = {
	plan = function()
		return { pieces = {} }
	end,
	place = lay.place,
}
local function groupTray(bus: any): any
	local mg = table.clone(m2)
	mg.FoodBus = bus
	mg.root = holderRoot
	return FoodTray.new(mg, emptyPlan, { TableDetail = noRecipes, Spots = jobSpots })
end

test("an explicit bar tray defers the entire lay and cannot become a grill delivery", function()
	local mBar = table.clone(m2)
	mBar.Tables = table.clone(m2.Tables)
	local destination = {}
	local current = destination
	mBar.Tables.current = function(d)
		return d == current
	end
	local t = FoodTray.new(mBar, emptyPlan, { TableDetail = noRecipes, Spots = jobSpots })
	local ticket = { id = 100, key = "G1", bar = true, destination = destination }
	local before = placed
	local model = t.trayFor(ticket)[1]
	local laid, diner = t.setDown(ticket, model)
	eq(laid, true, "handoff deferred")
	eq(diner, nil, "no FEED receipt")
	eq(t.setDown(ticket, model), false, "duplicate handoff")
	model = t.trayFor(ticket)[1]
	current = {}
	eq(t.setDown(ticket, model), false, "replaced anchor")
	eq(placed, before, "no grill lay")
end)

test("only a real lay on a current tray for a seated player confirms a diner", function()
	local diner = {}
	local seated = "G1"
	local entries = { {} }
	local t = FoodTray.new(m2, {
		plan = function(ticket)
			return { pieces = {}, owner = ticket.owner }
		end,
		place = function()
			return entries
		end,
	}, { TableDetail = noRecipes, Spots = jobSpots }, function()
		return seated, nil
	end)
	local ticket = { id = 90, key = "G1", owner = diner }
	local function layOne()
		local trayModel = t.trayFor(ticket)[1]
		local laid, player = t.setDown(ticket, trayModel)
		eq(laid, true, "normal tray handoff")
		return player
	end
	local old = t.trayFor(ticket)[1]
	eq(layOne(), diner, "current tray")
	local _, stale = t.setDown(ticket, old)
	eq(stale, nil, "replaced tray")
	seated = "G2"
	eq(layOne(), nil, "moved away")
	seated = "G1"
	entries = {}
	eq(layOne(), nil, "empty lay")
end)

test("setDown at a seat group found by its holder path empties the tray and lays nothing", function()
	local t = groupTray({})
	local before = placed
	local trays = t.trayFor({ id = 20, key = "Workspace.Bar.BarStools#4" })
	eq(#trays, 1, "one tray")
	eq(t.setDown({ id = 20, key = "Workspace.Bar.BarStools#4" }, trays[1]), true, "a chunk of a standing holder")
	eq(placed, before, "nothing laid")
	local whole = t.trayFor({ id = 21, key = "Workspace.Bar.BarStools" })
	eq(t.setDown({ id = 21, key = "Workspace.Bar.BarStools" }, whole[1]), true, "a whole holder")
	local gone = t.trayFor({ id = 22, key = "Workspace.Bar.Booth#2" })
	eq(t.setDown({ id = 22, key = "Workspace.Bar.Booth#2" }, gone[1]), false, "a holder that is gone")
	eq(t.setDown({ id = 22, key = "Workspace.Bar.Booth#2" }, gone[1]), false, "the tray kept for its server")
end)

test("setDown at a seat group asks FoodBus.groupFor when Life filled it", function()
	local asked = {}
	local t = groupTray({
		groupFor = function(key: string)
			table.insert(asked, key)
			if key == "Workspace.Bar.Booth#2" then
				return { key = key, seats = { {} }, centre = 0 }
			elseif key == "Workspace.Bar.Empty#1" then
				return { key = key, seats = {}, centre = 0 }
			end
			return nil
		end,
	})
	local booth = t.trayFor({ id = 30, key = "Workspace.Bar.Booth#2" })
	eq(t.setDown({ id = 30, key = "Workspace.Bar.Booth#2" }, booth[1]), true, "a group groupFor gives")
	eq(asked[1], "Workspace.Bar.Booth#2", "asked by the whole key")
	local stools = t.trayFor({ id = 31, key = "Workspace.Bar.BarStools#4" })
	eq(t.setDown({ id = 31, key = "Workspace.Bar.BarStools#4" }, stools[1]), false, "groupFor's nil is final")
	local empty = t.trayFor({ id = 32, key = "Workspace.Bar.Empty#1" })
	eq(t.setDown({ id = 32, key = "Workspace.Bar.Empty#1" }, empty[1]), false, "a group with no seats")
end)

-- ---------------------------------------------------------------- pickups (brief 71: the order row's carry start)
local now = 0
local function pickupTray(): any
	local mg = table.clone(m2)
	mg.FoodBus = {}
	mg.root = holderRoot
	return FoodTray.new(mg, emptyPlan, {
		TableDetail = noRecipes,
		Spots = jobSpots,
		JobKinds = JOBS,
		Clock = function()
			return now
		end,
	})
end
local SEATS = "Workspace.Bar.BarStools#4"

test("pickup: a trayFor stamps the ticket's id with the clock and the trays it returned", function()
	local t = pickupTray()
	eq(t.pickup(40), nil, "nothing before")
	now = 12.5
	local trays = t.trayFor({ id = 40, key = SEATS })
	local pick = t.pickup(40)
	eq(pick ~= nil and pick.at, 12.5, "the stamp")
	eq(pick ~= nil and #pick.trays, 1, "one tray")
	eq(pick ~= nil and pick.trays[1], trays[1], "the tray trayFor returned")
	eq(t.pickup(41), nil, "another id has none")
end)

test("pickup: the latest trayFor of an id replaces the earlier", function()
	local t = pickupTray()
	now = 1
	local first = t.trayFor({ id = 42, key = SEATS })
	now = 7
	local second = t.trayFor({ id = 42, key = SEATS })
	local pick = t.pickup(42)
	eq(pick ~= nil and pick.at, 7, "the later stamp")
	eq(pick ~= nil and pick.trays[1], second[1], "the later tray")
	eq(t.setDown({ id = 42, key = SEATS }, first[1]), true, "the earlier tray set down")
	eq(t.pickup(42) ~= nil, true, "its set-down leaves the later pickup alone")
end)

test("pickup: a table job's tray stamps nothing, and a trayFor that gives no tray stamps nothing", function()
	local t = pickupTray()
	eq(#t.trayForJob("SwapGrate", "G1", "Grill"), 1, "the job's tray")
	eq(t.pickup(0), nil, "no id for a job")
	eq(#t.trayFor({ id = 43 }), 0, "no key, no tray")
	eq(t.pickup(43), nil, "no stamp")
end)

test("pickup: it ends with its last tray's set-down", function()
	local t = pickupTray()
	now = 3
	local trays = t.trayFor({ id = 44, key = SEATS })
	eq(t.setDown({ id = 44, key = SEATS }, trays[1]), true, "set down")
	eq(t.pickup(44), nil, "gone with its tray")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
