-- Offline tests for the tower banks' pure parts (brief 42 answers 6, 10, 19, 26 and 49): LiftTowers (the data's
-- checks, a plate's stop list (brief 64 item 21), a bank's spec, doors, shafts, floors and look, its call panel's
-- place, the teleport points by group), the per-bank door geometry (LiftGeometry.wallDoors and shaftAt, Moonlight's
-- doors and shafts as they were), and the clients' per-bank reading (LiftGui.figures with figures,
-- LiftHudLayout.groupTexts, LiftRead.floorTables and counter): figures that never collide across banks. Two mock tower
-- banks: NEEDLE (two cars, a ground lobby showing L and a sky deck showing 88, a directory) and STAGE (one car below
-- the street, three stops, its call panel placed).
-- Run from the repo root:
--     luau studio/lifts/tests/towers.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below
-- are the tests' own (not Kit's).
local LiftGeometry = require("../LiftGeometry")
local LiftTowers = require("../LiftTowers")
local LiftGui = require("../client/LiftGui")
local LiftHudLayout = require("../client/LiftHudLayout")
local LiftRead = require("../client/LiftRead")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function list(t: { string }): string
	return table.concat(t, ",")
end

local PLAN = {
	LOBBY = { 58, 118, 78, 150 },
	LOBBY_WALL = 1,
	LIFT_SIZE = 10,
	LIFT_DOOR = 5,
	LIFT_PITCH = 10.5,
	LIFTS_PER_BANK = 3,
	CORE = { 44, 116, 92, 164 },
	CORE_WALL = 2,
	SVC_LIFT = { 46, 151, 62, 162 },
}
local CAR = { CarGap = 0.1, CarWall = 0.4, CarFront = 1 }
local CHECK = { CarGap = 0.1, CarWall = 0.4, CarFront = 1, CarH = 10, CallPanelW = 1, FrameW = 0.3 }

-- the mock tower banks, made afresh for each test
local function needle(): LiftTowers.Tower
	return {
		id = "NEEDLE",
		group = "Towers",
		cars = { names = { "Needle1", "Needle2" }, numbers = { "1", "2" } },
		home = "NEEDLE_L",
		floors = {
			NEEDLE_L = {
				z = 10,
				lobby = "Seoul.NeedleL",
				ko = "로비",
				en = "LOBBY",
				label = "L",
				n = 0,
				framed = false,
				teleport = { 505, 10 },
			},
			NEEDLE_SKY = {
				z = 900,
				lobby = "Seoul.NeedleSky",
				ko = "전망대",
				en = "SKY DECK",
				label = "88",
				n = 88,
				framed = true,
				teleport = { 505, 10 },
			},
		},
		doors = {
			axis = LiftGeometry.Axis.X,
			face = 500,
			inward = 1,
			wall = 1,
			a0 = 0,
			pitch = 10.5,
			size = 10,
			depth = 12,
			door = 5,
			height = 8.5,
		},
		directory = { ko = "바늘", en = "NEEDLE", a0 = 22, a1 = 30, clad = 0.2 },
		tickets = false,
	}
end
local function stage(): LiftTowers.Tower
	local function floor(z: number, label: string, n: number, en: string): LiftTowers.TowerFloor
		return { z = z, lobby = "Below." .. en, ko = "무대", en = en, label = label, n = n, framed = false }
	end
	return {
		id = "STAGE",
		group = "Below",
		cars = { names = { "Stage1" }, numbers = { "1" } },
		home = "STAGE_B1",
		floors = {
			STAGE_B3 = floor(-30, "B3", -3, "PLANT"),
			STAGE_B1 = floor(-10, "B1", -1, "STAGE"),
			STAGE_B2 = floor(-20, "B2", -2, "DOCK"),
		},
		doors = {
			axis = LiftGeometry.Axis.X,
			face = 300,
			inward = -1,
			wall = 1,
			a0 = 0,
			pitch = 14,
			size = 14,
			depth = 16,
			door = 8,
			height = 9,
			carH = 12,
			panel = 16,
		},
		directory = nil,
		tickets = false,
	}
end
-- Moonlight's names (LiftBanks' moonTaken, the tests' own copy)
local function taken(): LiftTowers.Taken
	return LiftTowers.taken(
		{ "West", "East", "Service" },
		{ "Lift1", "Lift2", "Lift3", "Lift4", "Lift5", "Lift6", "ServiceLift" },
		{ "G", "150", "151", "181" }
	)
end

-- ---------------------------------------------------------------- Moonlight's geometry unchanged
-- the doors and shaft as LiftGeometry built them before the per-bank walls (the reference: plain arithmetic on Plan)
local function oldDoors(plan)
	local lx0, ly0, lx1 = plan.LOBBY[1], plan.LOBBY[2], plan.LOBBY[3]
	local lw = plan.LOBBY_WALL
	local jamb = (plan.LIFT_SIZE - plan.LIFT_DOOR) / 2
	local out = {}
	for _, wall in { { x = lx0 - lw / 2, face = lx0, inward = 1 }, { x = lx1 + lw / 2, face = lx1, inward = -1 } } do
		for i = 0, plan.LIFTS_PER_BANK - 1 do
			local a0 = ly0 + i * plan.LIFT_PITCH + jamb
			table.insert(out, { x = wall.x, face = wall.face, inward = wall.inward, a0 = a0, a1 = a0 + plan.LIFT_DOOR })
		end
	end
	return out
end

test("Moonlight's six doors are exactly as before (wallDoors on Plan)", function()
	local doors, old = LiftGeometry.doors(PLAN), oldDoors(PLAN)
	eq(#doors, 6, "doors")
	for i, d in doors do
		local o = old[i]
		eq(d.index, i, "index")
		eq(d.axis, LiftGeometry.Axis.X, "axis")
		for _, k in { "x", "face", "inward", "a0", "a1" } do
			eq((d :: any)[k], o[k], "door " .. i .. " " .. k)
		end
		eq(d.mid, o.a0 + PLAN.LIFT_DOOR / 2, "door " .. i .. " mid")
	end
end)

test("Moonlight's shafts are exactly as before (shaftAt from the core wall)", function()
	for _, d in LiftGeometry.doors(PLAN) do
		local s = LiftGeometry.shaft(PLAN, d, CAR)
		local out = -d.inward
		local front = d.face + out * (PLAN.LOBBY_WALL + CAR.CarGap)
		local core = if out < 0 then PLAN.CORE[1] + PLAN.CORE_WALL else PLAN.CORE[3] - PLAN.CORE_WALL
		eq(s.front, front, "front")
		eq(s.back, core - out * CAR.CarGap, "back")
		eq(s.y0, d.mid - PLAN.LIFT_SIZE / 2, "y0")
		eq(s.frontIn, front + out * CAR.CarFront, "frontIn")
	end
end)

-- ---------------------------------------------------------------- the data's checks
test("check: both mock towers are valid against Moonlight's names", function()
	local valid, problems = LiftTowers.check({ needle(), stage() }, taken(), CHECK)
	eq(#problems, 0, "problems: " .. list(problems))
	eq(#valid, 2, "valid towers")
end)

test("check: a bad tower is left out with its problems; the others stay", function()
	local cases: { [string]: (LiftTowers.Tower) -> () } = {
		["a Moonlight floor key"] = function(t)
			t.floors["151"] = t.floors.NEEDLE_SKY
			t.floors.NEEDLE_SKY = nil
		end,
		["a Moonlight car name"] = function(t)
			t.cars.names[1] = "Lift1"
		end,
		["a Moonlight bank name"] = function(t)
			t.id = "West"
		end,
		["one floor"] = function(t)
			t.floors.NEEDLE_SKY = nil
		end,
		["two floors one label"] = function(t)
			t.floors.NEEDLE_SKY.label = "L"
		end,
		["a home not its own"] = function(t)
			t.home = "151"
		end,
		["NPC tickets"] = function(t)
			t.tickets = true
		end,
		["a plan-y wall"] = function(t)
			t.doors.axis = LiftGeometry.Axis.Y
		end,
		["a number short"] = function(t)
			t.cars.numbers[2] = nil
		end,
		["a directory on a door"] = function(t)
			local dir = t.directory :: LiftTowers.TowerDirectory
			dir.a0, dir.a1 = 4, 9
		end,
		["a call panel on a door"] = function(t)
			t.doors.panel = 5
		end,
		["doors over the ceiling"] = function(t)
			t.doors.height = 10
		end,
		["a missing field"] = function(t)
			(t.floors.NEEDLE_L :: any).ko = nil
		end,
	}
	for what, spoil in cases do
		local bad = needle()
		spoil(bad)
		local valid, problems = LiftTowers.check({ bad, stage() }, taken(), CHECK)
		eq(#valid, 1, what .. ": valid")
		eq(valid[1].id, "STAGE", what .. ": the good tower stays")
		assert(#problems > 0, what .. ": no problem named")
	end
end)

test("check: a one-car bank needs its panel; names are unique across towers", function()
	local one = stage()
	one.doors.panel = nil
	local _, problems = LiftTowers.check({ one }, taken(), CHECK)
	assert(#problems > 0, "a one-car bank with no panel passes")
	local twin = needle()
	twin.id = "NEEDLE2"
	local valid = LiftTowers.check({ needle(), twin }, taken(), CHECK)
	eq(#valid, 1, "a second tower reusing the first's car names and floor keys")
end)

-- Catches a plate's stop list (TowerDirectory.stops, a tower of several banks) passing check when it is not a list,
-- holds a stop with a field missing or wrongly typed, or leaves out one of the bank's own floors, and check erroring
-- on such data instead of naming it; and a valid list that names another bank's stop being refused.
test("check: a plate's stops list the bank's own floors and others', each stop whole", function()
	local function stop(key: string, label: string): LiftTowers.DirectoryStop
		return { key = key, label = label, ko = "층", en = key, bankKo = "승강기", bankEn = "LIFTS" }
	end
	local function listing(): { LiftTowers.DirectoryStop }
		return { stop("NEEDLE_L", "L"), stop("OTHER_PARK", "40"), stop("NEEDLE_SKY", "88") }
	end
	local good = needle();
	(good.directory :: LiftTowers.TowerDirectory).stops = listing()
	local valid, problems = LiftTowers.check({ good }, taken(), CHECK)
	eq(list(problems), "", "a list with another bank's stop: problems")
	eq(#valid, 1, "a list with another bank's stop: valid")
	local cases: { [string]: (LiftTowers.TowerDirectory) -> () } = {
		["stops not a list"] = function(dir)
			(dir :: any).stops = 4
		end,
		["a stop not a table"] = function(dir)
			local stops = listing();
			(stops :: { any })[2] = 4
			dir.stops = stops
		end,
		["a stop without its bank's names"] = function(dir)
			local stops = listing();
			(stops[2] :: any).bankEn = nil
			dir.stops = stops
		end,
		["a stop's figure not a string"] = function(dir)
			local stops = listing();
			(stops[1] :: any).label = 0
			dir.stops = stops
		end,
		["its own sky deck left out"] = function(dir)
			local stops = listing()
			table.remove(stops, 3)
			dir.stops = stops
		end,
	}
	for what, spoil in cases do
		local bad = needle()
		spoil(bad.directory :: LiftTowers.TowerDirectory)
		local ok, kept, found = pcall(LiftTowers.check, { bad, stage() }, taken(), CHECK)
		assert(ok, what .. ": check errs: " .. tostring(kept))
		eq(#kept, 1, what .. ": valid")
		eq(kept[1].id, "STAGE", what .. ": the good tower stays")
		assert(#found > 0, what .. ": no problem named")
	end
	local bare = needle();
	(bare.directory :: LiftTowers.TowerDirectory).stops = listing()
	bare.floors = 4 :: any
	local ok, err = pcall(function()
		LiftTowers.check({ bare }, taken(), CHECK)
	end)
	assert(ok, "floors not a table with a stop list: check errs: " .. tostring(err))
end)

-- ---------------------------------------------------------------- a bank's own floors, doors and look
test("spec: each tower bank serves only its own floors, lowest first, with no tickets, from its home", function()
	local n, s = LiftTowers.spec(needle()), LiftTowers.spec(stage())
	eq(list(n.floors), "NEEDLE_L,NEEDLE_SKY", "NEEDLE's floors")
	eq(list(s.floors), "STAGE_B3,STAGE_B2,STAGE_B1", "STAGE's floors")
	eq(n.tickets, false, "NEEDLE tickets")
	eq(s.tickets, false, "STAGE tickets")
	eq(n.home, "NEEDLE_L", "NEEDLE home")
	eq(s.home, "STAGE_B1", "STAGE home")
	eq(n.service, false, "not the service bank")
	eq(list(n.cars), "Needle1,Needle2", "cars")
	eq(#n.doors, 2, "a door per car")
	eq(#s.doors, 1, "one car")
end)

test("doors and shafts: a door per car in the tower's wall, its shaft depth deep behind it", function()
	local t = needle()
	local doors = LiftTowers.doors(t)
	eq(#doors, 2, "doors")
	near(doors[1].a0, 2.5, "door 1 a0")
	near(doors[2].a0, 13, "door 2 a0")
	near(doors[1].x :: number, 499.5, "the wall's middle")
	local shafts = LiftTowers.shafts(t, doors, CAR)
	local s = shafts[1]
	near(s.front, 500 - 1 - CAR.CarGap, "front: past the wall")
	near(s.back, 500 - 1 - 12 + CAR.CarGap, "back: depth behind the wall's back face")
	near(s.y0, 0, "y0")
	near(s.y1, 10, "y1")
	local e = LiftTowers.shafts(stage(), LiftTowers.doors(stage()), CAR)[1]
	assert(e.front > 300 and e.back > e.front, "an east-facing wall's shaft runs +x")
end)

test("served: its own floors, numbers, door and cab heights and home", function()
	local n = LiftTowers.served(needle(), CHECK)
	eq(n.numbers.Needle1, "1", "Needle1")
	eq(n.numbers.Needle2, "2", "Needle2")
	eq(n.floors.NEEDLE_L.label, "L", "label")
	eq(n.floors.NEEDLE_SKY.n, 88, "n")
	eq(n.doorH, 8.5, "doorH")
	eq(n.carH, CHECK.CarH, "the default cab height")
	eq(n.home, "NEEDLE_L", "home")
	eq(LiftTowers.served(stage(), CHECK).carH, 12, "a larger cab")
	local count = 0
	for _ in n.floors do
		count += 1
	end
	eq(count, 2, "no other bank's floor")
end)

test("panelAt: between the first two doors, or the data's place", function()
	local t = needle()
	near(LiftTowers.panelAt(t, LiftTowers.doors(t)), (7.5 + 13) / 2, "NEEDLE")
	local s = stage()
	eq(LiftTowers.panelAt(s, LiftTowers.doors(s)), 16, "STAGE")
end)

test("teleports by group, each tower's floors lowest first", function()
	local towers = { needle(), stage() }
	eq(list(LiftTowers.groups(towers)), "Towers,Below", "groups")
	local tp = LiftTowers.teleports(towers, "Towers")
	eq(#tp, 2, "NEEDLE's two")
	eq(tp[1].key, "NEEDLE_L", "lowest first")
	eq(tp[1].label, "L", "label")
	eq(tp[1].group, "Towers", "group")
	eq(tp[2].z, 900, "z")
	eq(tp[1].x, 505, "x")
	eq(#LiftTowers.teleports(towers, "Below"), 0, "STAGE's floors have no teleport")
end)

-- ---------------------------------------------------------------- figures per bank
local MOON = { "150", "151" }
local NUMBER: { [string]: number } = { ["150"] = 150, ["151"] = 151, NEEDLE_L = 0, NEEDLE_SKY = 88, GUST_SKY = 151 }
local FIGURE: { [string]: string } = { NEEDLE_L = "L", NEEDLE_SKY = "88", GUST_L = "L", GUST_SKY = "151" }
local function numberOf(key: string): number
	return NUMBER[key]
end
local function figureOf(key: string): string
	return LiftGui.figureOf(key, FIGURE[key])
end
local function enOf(key: string): string
	return key
end

test("figures: a tower bank's own labels and numbers; Moonlight's keys as before", function()
	local f = LiftGui.figures({ "NEEDLE_L", "NEEDLE_SKY" }, numberOf, figureOf)
	eq(#f, 89, "0 to 88")
	eq(f[1], "L", "the ground shows L")
	eq(f[89], "88", "the sky deck shows its storey")
	eq(f[2], "1", "a ride's numbers between")
	eq(list(LiftGui.figures(MOON, numberOf, figureOf)), list(LiftGui.figures(MOON, numberOf)), "Moonlight's")
end)

test("groupTexts: each bank's numbers run within its group; Moonlight's alone as texts", function()
	local chips, figures = LiftHudLayout.groupTexts({ MOON, { "NEEDLE_L", "NEEDLE_SKY" } }, numberOf, enOf, figureOf)
	local seen: { [string]: boolean } = {}
	for _, f in figures do
		seen[f] = true
	end
	assert(seen.L and seen["88"] and seen["150"] and seen["151"], "every bank's figures")
	assert(not seen["100"], "no number between the banks' ranges")
	assert(table.find(chips, "L NEEDLE_L") ~= nil, "a tower chip shows its figure")
	local mc, mf = LiftHudLayout.texts(MOON, numberOf, enOf)
	local gc, gf = LiftHudLayout.groupTexts({ MOON }, numberOf, enOf, nil)
	eq(list(gc), list(mc), "Moonlight's chips")
	eq(list(gf), list(mf), "Moonlight's figures")
end)

-- a Config of Moonlight's floors and two tower banks (GUST's sky floor numbered as Moonlight's 151)
local CONFIG: { [string]: any } = {
	Floors = "150,151",
	Towers = "NEEDLE,GUST",
	Tower_NEEDLE = "NEEDLE_L,NEEDLE_SKY",
	Tower_GUST = "GUST_L,GUST_SKY",
	N_150 = 150,
	N_151 = 151,
	N_NEEDLE_L = 0,
	N_NEEDLE_SKY = 88,
	N_GUST_L = 0,
	N_GUST_SKY = 151,
}
local NAMES: LiftRead.FloorNames =
	{ Floors = "Floors", Towers = "Towers", Ground = "Ground", Number = "N_", Tower = "Tower_", Separator = "," }
local function cfg(name: string): any
	return CONFIG[name]
end

test("floorTables: every live key, Moonlight's group then each tower's", function()
	local t = LiftRead.floorTables(cfg, NAMES)
	eq(list(t.floors), "150,151,NEEDLE_L,NEEDLE_SKY,GUST_L,GUST_SKY", "floors")
	eq(#t.groups, 3, "groups")
	eq(list(t.groups[2]), "NEEDLE_L,NEEDLE_SKY", "NEEDLE's group")
	eq(t.number.NEEDLE_SKY, 88, "number")
	local moon = LiftRead.floorTables(function(name: string): any
		return if name == "Floors" then "150,151" elseif name == "N_150" then 150 elseif name == "N_151" then 151 else nil
	end, NAMES)
	eq(#moon.groups, 1, "no towers: Moonlight's group alone")
	eq(list(moon.floors), "150,151", "Moonlight's floors")
end)

test("counter: a ride's figures never collide across banks", function()
	local t = LiftRead.floorTables(cfg, NAMES)
	local n, key = LiftRead.counter(t, "GUST_L", "GUST_SKY", 0, 10, 10)
	eq(n, 151, "GUST's sky number")
	eq(key, "GUST_SKY", "GUST's own floor, not Moonlight's 151")
	n, key = LiftRead.counter(t, "150", "151", 0, 4, 4)
	eq(key, "151", "Moonlight's 151")
	n, key = LiftRead.counter(t, "NEEDLE_SKY", "NEEDLE_L", 0, 9, 0)
	eq(n, 88, "starts at 88")
	eq(key, "NEEDLE_SKY", "NEEDLE's sky deck")
	n, key = LiftRead.counter(t, "NEEDLE_SKY", "NEEDLE_L", 0, 9, 4.5)
	eq(n, 44, "midway")
	eq(key, nil, "no floor of NEEDLE's has 44")
	eq((LiftRead.counter(t, "150", "151", 0, 0, 1)), nil, "no duration")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " failed: " .. table.concat(failed, "; "))
end
