-- Offline tests for the Seoul plan's lift banks: the lifts below the stadium's street (brief 42 answers 44, 59, 60 and
-- 61: LiftFields, the plan's LiftFields records as Tower records at absolute levels, and their staff teleport chips),
-- the three towers' banks (answers 6, 10, 19, 26, 49 and 104: LiftTowerRows, s4's lift rows as Tower records, the
-- terrace an optional third stop, and brief 64 item 21's bank per lift wall: SKY GATE's core and its two legs), both
-- together through LiftTowerRows.seoul, the runtime's merge with values passed in) and Kit, which reads no SeoulPlan
-- (Kit.Lifts.Towers stays empty and ExtraTeleports holds only Kit's own stops with one beside it). The below fixture is a synthetic SeoulPlan in
-- lift_fields' shape (studio/context/seoul_below_lifts.py): the goods lift (plant, dock and yard) and three podium
-- service lifts, every z above the street, a teleport on the dock and plant stops only. The towers' fixture is s4's rows (studio/context/seoul_towers_lift.py's lifts_row: the lobbies' figures as
-- SeoulPlan holds them, the sky floors' levels s4 gave, their storeys and the terraces' level and storey the tests'
-- own) and its names (Towers.Facade).
-- Plan.luau and Kit.luau are passed in as source text and loaded in a shim environment (as studio/lifts/tests/hud.luau
-- does). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/lifts/tests/liftfields.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The below fixture's
-- numbers are the tests' own (not Kit's or the Seoul plan's).
local LiftFields = require("../LiftFields")
local LiftGeometry = require("../LiftGeometry")
local LiftTowers = require("../LiftTowers")
local LiftTowerRows = require("../LiftTowerRows")
local ContextPlan = require("../../context/ContextPlan")

local planSrc, kitSrc = ...
assert(planSrc ~= nil and kitSrc ~= nil, "pass Plan.luau and Kit.luau source (see the header)")

-- ---------------------------------------------------------------- harness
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

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- ---------------------------------------------------------------- Kit, offline
-- the instance names Kit looks up (Kit's own CONTEXT table holds the first two) and the Seoul plan the shim offers it
local INST = table.freeze({
	Context = "DalbitContext",
	ContextPlan = "ContextPlan",
	Seoul = "SeoulPlan",
})

local function enumProxy(path: string): any
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local function vector(x: number?, y: number?, z: number?)
	return { X = x or 0, Y = y or 0, Z = z or 0 }
end
-- a shim instance: FindFirstChild answers children's names only
local function inst(children: { [string]: any }): any
	return {
		FindFirstChild = function(_, name: string)
			return children[name]
		end,
	}
end

-- the standard library Kit's chunk reads, beside the shim's Roblox stand-ins
local BASE = table.freeze({
	assert = assert,
	error = error,
	getmetatable = getmetatable,
	ipairs = ipairs,
	math = math,
	next = next,
	os = os,
	pairs = pairs,
	pcall = pcall,
	print = print,
	rawget = rawget,
	rawset = rawset,
	select = select,
	setmetatable = setmetatable,
	string = string,
	table = table,
	tonumber = tonumber,
	tostring = tostring,
	type = type,
	unpack = unpack,
})

local modules: { [string]: any } = { ContextPlan = ContextPlan }

-- Kit loaded afresh, with seoul as the DalbitContext's SeoulPlan (none when nil); returns Kit and the warnings it gave
local function loadKit(seoul: any): (any, { string })
	local warnings: { string } = {}
	modules[INST.Seoul] = seoul
	local contextChildren: { [string]: any } = { [INST.ContextPlan] = INST.ContextPlan }
	if seoul ~= nil then
		contextChildren[INST.Seoul] = INST.Seoul
	end
	local up = inst({ [INST.Context] = inst(contextChildren) })
	local function load(src: string, name: string): any
		local env = setmetatable({
			script = { Parent = { Plan = "Plan", Parent = up } },
			require = function(m)
				return assert(modules[m], "no module " .. tostring(m))
			end,
			game = {
				GetService = function(_, _service: string)
					return inst({})
				end,
			},
			warn = function(...)
				table.insert(warnings, table.concat({ ... }, " "))
			end,
			Color3 = {
				fromRGB = function(r, g, b)
					return { R = r / 255, G = g / 255, B = b / 255 }
				end,
				new = function(r, g, b)
					return { R = r, G = g, B = b }
				end,
			},
			Enum = enumProxy("Enum"),
			Vector3 = { new = vector },
		}, { __index = BASE })
		local f = assert(loadstring(src, name))
		setfenv(f, env)
		return f()
	end
	modules.Plan = load(planSrc, "Plan")
	return load(kitSrc, "Kit"), warnings
end

local KIT = loadKit(nil)
local BELOW = KIT.Lifts.TeleportGroup.Below
local L = KIT.Lifts
-- Kit's values a tower is checked against, as LiftBanks gives them
local CHECK: LiftTowers.CheckCfg = {
	CarGap = L.CarGap,
	CarFront = L.CarFront,
	CarWall = L.CarWall,
	CarH = L.CarH,
	CallPanelW = L.CallPanel.w,
	FrameW = KIT.Detail.LIFT_FRAME_W,
}
-- Moonlight's names, as LiftBanks' moonTaken seeds them
local function moonTaken(): LiftTowers.Taken
	local banks = table.clone(L.Banks)
	table.insert(banks, L.Service.Bank)
	local cars, floors = {}, { L.MAIN, L.LOWER, L.STREET, L.GARDEN }
	for name in L.Numbers do
		table.insert(cars, name)
	end
	for key in L.Floors do
		table.insert(floors, key)
	end
	return LiftTowers.taken(banks, cars, floors)
end

-- ---------------------------------------------------------------- the below fixture: lift_fields' shape
local ROOT_Z = ContextPlan.GROUND_Z -- the street's level, as SeoulPlan.Root.z
local B1, B2 = -20, -40 -- the upper and plant levels, above the street
local SHAFT, WALL, SIZE, DOOR, DOOR_H, CAR_H, PANEL = 14, 1, 11.8, 7, 9, 12, 5.5

type Stop = { key: string, ko: string, en: string, label: string, z: number, n: number, teleport: boolean? }

-- one lift's record, as lift_fields writes it: its stops keyed <id>_<key>, its door wall across plan x at the shaft's
-- face, the teleport a step out from the door on the stops that carry one
local function record(id: string, cx: number, cy: number, out: number, home: string, stops: { Stop }): any
	local floors = {}
	for _, s in stops do
		local key = id .. "_" .. s.key
		floors[key] = {
			z = s.z,
			lobby = "Seoul.Below." .. id .. "." .. key,
			ko = s.ko,
			en = s.en,
			label = s.label,
			n = s.n,
			framed = true,
			teleport = if s.teleport == true then { cx + out * (SHAFT / 2 + 1), cy } else nil,
		}
	end
	return {
		id = id,
		group = BELOW,
		cars = { names = { id }, numbers = { "1" } },
		home = id .. "_" .. home,
		tickets = false,
		floors = floors,
		doors = {
			axis = LiftGeometry.Axis.X,
			face = cx + out * SHAFT / 2,
			inward = out,
			wall = WALL,
			a0 = cy - SIZE / 2,
			pitch = SIZE,
			size = SIZE,
			depth = SHAFT - 2 * WALL,
			door = DOOR,
			height = DOOR_H,
			carH = CAR_H,
			panel = cy + PANEL,
		},
	}
end

local function service(id: string, cx: number, cy: number, out: number): any
	return record(id, cx, cy, out, "PODIUM", {
		{ key = "SERVICE", ko = "서비스층", en = "SERVICE", label = "B1", z = B1, n = -1 },
		{ key = "PODIUM", ko = "포디움", en = "PODIUM", label = "L", z = 0, n = 0 },
	})
end

local function belowFields(): { any }
	return {
		service("ServiceLiftA", 1500, -600, 1),
		service("ServiceLiftB", 1500, 200, 1),
		service("ServiceLiftC", 2200, -200, -1),
		record("GoodsLift", 1900, -400, 1, "PLAZA", {
			{ key = "PLANT", ko = "기계층", en = "PLANT", label = "B2", z = B2, n = -2, teleport = true },
			{ key = "DOCK", ko = "하역장", en = "DOCK", label = "B1", z = B1, n = -1, teleport = true },
			{ key = "PLAZA", ko = "광장", en = "PLAZA", label = "L", z = 0, n = 0 },
		}),
	}
end

local function seoulPlan(): any
	return {
		Root = { x = 1700, y = -200, z = ROOT_Z },
		Below = {
			LiftFields = belowFields(),
			StaffStops = { { key = "StagePit_PIT", label = "B1", en = "PIT", x = 1700, y = -180, z = B1 } },
		},
	}
end

local IDS = { "ServiceLiftA", "ServiceLiftB", "ServiceLiftC", "GoodsLift" }
local TELEPORTS = { "GoodsLift_PLANT", "GoodsLift_DOCK" } -- lowest first, tower by tower
local BELOW_CHIPS = { "StagePit_PIT", "GoodsLift_PLANT", "GoodsLift_DOCK" } -- the lift-free stop, then the lifts'

-- ---------------------------------------------------------------- the towers' fixture: s4's rows and names
local PLAN = modules.Plan
local TOWERS = KIT.Lifts.TeleportGroup.Towers
local ROWS_CFG = LiftTowerRows.config(KIT.Lifts, PLAN, KIT.Detail.LIFT_FRAME_W)
local SEOUL_CFG = ROWS_CFG
local PITCH, CALL_Z, DIR_Z = 10.5, 4, 5 -- the rows' pitch and their panel's and plate's heights over the floor

-- a tower: its key, names, the lift wall's face and inward, door 1's middle, the call panel's and directory's y, the
-- teleport's x, and the sky floor's level and storey (the tests' own)
type TowerFix = {
	key: string,
	ko: string,
	en: string,
	faceX: number,
	inward: number,
	door1Y: number,
	callY: number,
	dirY: number,
	tpX: number,
	skyZ: number,
	storey: number,
}
local FIX: { TowerFix } = {
	{
		key = "Needle",
		ko = "바늘",
		en = "NEEDLE",
		faceX = 2185.583,
		inward = 1,
		door1Y = -208.0,
		callY = -202.75,
		dirY = -191.0,
		tpX = 2190.333,
		skyZ = 2660,
		storey = 270,
	},
	{
		key = "Gust",
		ko = "바람",
		en = "GUST",
		faceX = 1456.083,
		inward = -1,
		door1Y = -626.579,
		callY = -621.329,
		dirY = -609.579,
		tpX = 1451.333,
		skyZ = 2840,
		storey = 255,
	},
	{
		key = "SkyGate",
		ko = "하늘문",
		en = "SKY GATE",
		faceX = 1456.083,
		inward = -1,
		door1Y = 210.579,
		callY = 215.829,
		dirY = 227.579,
		tpX = 1451.333,
		skyZ = 2500,
		storey = 225,
	},
}

-- one landing's row, as lifts_row writes it
local function row(t: TowerFix, floorKey: string, z: number): any
	return {
		z = z,
		path = "Workspace.DalbitSeoul.Towers." .. t.key .. "." .. floorKey .. ".LiftLobby",
		faceX = t.faceX,
		inward = t.inward,
		door1Y = t.door1Y,
		pitch = PITCH,
		doors = 2,
		callPanel = { x = t.faceX, y = t.callY, z = z + CALL_Z },
		directory = { x = t.faceX, y = t.dirY, z = z + DIR_Z },
		teleport = { x = t.tpX, y = t.dirY, z = z },
	}
end

-- the terraces' level above the street and storey (the tests' own)
local TERRACE_Z, TERRACE_STOREY = 43, 3

-- the Seoul plan with the towers' rows and names (sky: give each tower its SkyFloor row; terrace: its Terrace row too)
-- and the lifts below
local function towersPlan(sky: boolean, terrace: boolean?): any
	local plan = seoulPlan()
	local lifts, list = {}, {}
	for _, t in FIX do
		local skyRow = row(t, "SkyFloor", t.skyZ)
		skyRow.storey = t.storey
		local terraceRow = row(t, "Terrace", TERRACE_Z)
		terraceRow.storey = TERRACE_STOREY
		lifts[t.key] = {
			Lobby = row(t, "Lobby", 0),
			Terrace = if terrace == true then terraceRow else nil,
			SkyFloor = if sky then skyRow else nil,
		}
		table.insert(list, { key = t.key, letter = "A", nameKo = t.ko, nameEn = t.en })
	end
	plan.Towers = { Lifts = lifts, Facade = { towers = list } }
	return plan
end

-- ---------------------------------------------------------------- LiftFields (the lifts below)
test("towers: the five lifts, in order, each floor Root.z higher", function()
	local plan = seoulPlan()
	local towers, problems = LiftFields.towers(plan, BELOW)
	eq(#problems, 0, "problems")
	eq(#towers, #IDS, "towers")
	for k, id in IDS do
		eq(towers[k].id, id, "tower " .. k)
		eq(towers[k].group, BELOW, id .. "'s group")
		for key, f in towers[k].floors do
			near(f.z, plan.Below.LiftFields[k].floors[key].z + ROOT_Z, key .. "'s level")
		end
	end
	near(towers[4].floors.GoodsLift_PLANT.z, ROOT_Z + B2, "the plant level's absolute level")
end)

test("towers: the plan's own records are left unchanged", function()
	local plan = seoulPlan()
	LiftFields.towers(plan, BELOW)
	LiftFields.towers(plan, BELOW)
	eq(plan.Below.LiftFields[4].floors.GoodsLift_DOCK.z, B1, "the dock's level in the plan")
end)

test("check: LiftTowers.check takes them all against Moonlight's names and Kit's values", function()
	local towers = LiftFields.towers(seoulPlan(), BELOW)
	local valid, problems = LiftTowers.check(towers, moonTaken(), CHECK)
	eq(table.concat(problems, "; "), "", "problems")
	eq(#valid, #IDS, "valid towers")
end)

test("towers: figures, counters, home and doors survive", function()
	local plan = seoulPlan()
	local towers = LiftFields.towers(plan, BELOW)
	local a, goods = towers[1], towers[4]
	local figures = {
		GoodsLift_PLANT = { "B2", -2 },
		GoodsLift_DOCK = { "B1", -1 },
		GoodsLift_PLAZA = { "L", 0 },
	}
	for key, want in figures do
		local f = goods.floors[key]
		eq(f.label, want[1], key .. "'s figure")
		eq(f.n, want[2], key .. "'s counter")
	end
	eq(a.floors.ServiceLiftA_SERVICE.label, "B1", "a service lift's upper level")
	eq(a.floors.ServiceLiftA_PODIUM.label, "L", "a service lift's podium")
	eq(a.floors.ServiceLiftA_PODIUM.en, "PODIUM", "the podium's English name")
	eq(goods.floors.GoodsLift_PLAZA.ko, "광장", "the plaza's Korean name")
	eq(goods.home, "GoodsLift_PLAZA", "the goods lift's home")
	eq(goods.tickets, false, "no tickets")
	eq(goods.cars.names[1], "GoodsLift", "the goods car")
	local d, src = goods.doors, plan.Below.LiftFields[4].doors
	eq(d, src, "the goods lift's doors, the record's own")
	eq(d.face, 1900 + SHAFT / 2, "the goods lift's door face")
	eq(d.inward, 1, "the goods lift's doors face +x")
	eq(d.panel, -400 + PANEL, "the goods lift's call panel")
	eq(d.carH, CAR_H, "the goods lift's cab height")
	local keys = LiftTowers.keys(goods)
	eq(
		table.concat(keys, ","),
		"GoodsLift_PLANT,GoodsLift_DOCK,GoodsLift_PLAZA",
		"the goods lift's stops, lowest first"
	)
end)

test("chips: only the dock and the plant level carry a staff teleport", function()
	local towers = LiftFields.towers(seoulPlan(), BELOW)
	local chips = LiftFields.chips(towers, BELOW)
	eq(#chips, #TELEPORTS, "chips")
	for k, key in TELEPORTS do
		eq(chips[k].key, key, "chip " .. k)
		eq(chips[k].group, BELOW, key .. "'s group")
	end
	eq(chips[1].label, "B2 PLANT", "the plant level's chip")
	eq(chips[2].label, "B1 DOCK", "the dock's chip")
	near(chips[2].z, ROOT_Z + B1, "the dock's landing level")
	eq(chips[2].x, 1900 + (SHAFT / 2 + 1), "the dock's landing x")
	eq(#LiftTowers.teleports({ towers[1] }, BELOW), 0, "a service lift's floors have no teleport")
	eq(towers[4].floors.GoodsLift_PLAZA.teleport, nil, "the plaza has none")
end)

test("stops: the pit's teleport is no lift's, labelled and at its absolute level, first under BELOW", function()
	local plan = seoulPlan()
	local stops, problems = LiftFields.stops(plan, BELOW)
	eq(#problems, 0, "problems")
	eq(#stops, 1, "stops")
	eq(stops[1].key, "StagePit_PIT", "its key")
	eq(stops[1].label, "B1 PIT", "its chip")
	eq(stops[1].group, BELOW, "its group")
	eq(stops[1].x, 1700, "its x")
	eq(stops[1].y, -180, "its y")
	near(stops[1].z, ROOT_Z + B1, "its level")
	eq(plan.Below.StaffStops[1].z, B1, "the plan's record unchanged")
	local _, chips, found = LiftTowerRows.seoul(plan, SEOUL_CFG)
	eq(#found, 0, "the merge's problems")
	local below = {}
	for _, c in chips do
		if c.group == BELOW then
			table.insert(below, c.label)
		end
	end
	eq(table.concat(below, ","), "B1 PIT,B2 PLANT,B1 DOCK", "the chips under BELOW")
end)

test("stops: a bad record is refused with a problem, the rest kept; none without the key", function()
	local plan = seoulPlan()
	table.insert(plan.Below.StaffStops, { key = "NoPlace", label = "B1", en = "NOWHERE" })
	local stops, problems = LiftFields.stops(plan, BELOW)
	eq(#stops, 1, "the good record")
	eq(#problems, 1, "one problem")
	assert(string.find(problems[1], "StaffStops 2", 1, true) ~= nil, "names the record: " .. problems[1])
	plan.Below.StaffStops = nil
	stops, problems = LiftFields.stops(plan, BELOW)
	eq(#stops, 0, "no key: no stops")
	eq(#problems, 0, "no key: no problems")
end)

test("towers: no Below.LiftFields gives no towers and no problems", function()
	local plans: { any } = { false, {}, { Root = { z = ROOT_Z } }, { Root = { z = ROOT_Z }, Below = {} } }
	for k, plan in plans do
		local towers, problems = LiftFields.towers(if k == 1 then nil else plan, BELOW)
		eq(#towers, 0, "towers")
		eq(#problems, 0, "problems")
	end
end)

test("towers: a bad record is refused with a problem naming it, the rest kept", function()
	local plan = seoulPlan()
	local fields = plan.Below.LiftFields
	fields[1].group = "Stadium"
	fields[4].floors.GoodsLift_DOCK.z = nil
	fields[2] = 7
	local towers, problems = LiftFields.towers(plan, BELOW)
	eq(#towers, 1, "the one good record")
	eq(towers[1].id, "ServiceLiftC", "the one kept")
	eq(#problems, 3, "a problem each")
	assert(string.find(problems[1], "ServiceLiftA", 1, true) ~= nil, "names the service lift: " .. problems[1])
	assert(string.find(problems[2], "record 2", 1, true) ~= nil, "names the second record: " .. problems[2])
	assert(string.find(problems[3], "GoodsLift", 1, true) ~= nil, "names the goods lift: " .. problems[3])
	plan.Root.z = nil
	fields[2] = service("ServiceLiftA", 1500, -600, 1)
	towers, problems = LiftFields.towers(plan, BELOW)
	eq(#towers, 0, "no level for the street: none")
	eq(#problems, 1, "one problem")
end)

-- ---------------------------------------------------------------- LiftTowerRows (the towers' banks)
test("rows: a bank per tower, in the names' order, each L and its storey, at absolute levels", function()
	local towers, problems = LiftTowerRows.towers(towersPlan(true), ROWS_CFG)
	eq(table.concat(problems, "; "), "", "problems")
	eq(#towers, #FIX, "banks")
	local roles = KIT.Lifts.TowerFloors
	for k, t in FIX do
		local bank = towers[k]
		eq(bank.id, t.key, "bank " .. k)
		eq(bank.group, TOWERS, t.key .. "'s group")
		eq(bank.tickets, false, t.key .. " takes no tickets")
		local lobby, sky = bank.floors[t.key .. "_Lobby"], bank.floors[t.key .. "_SkyFloor"]
		eq(lobby.label, roles.Lobby.label, t.key .. "'s lobby figure")
		eq(lobby.ko, roles.Lobby.ko, t.key .. "'s lobby Korean name")
		eq(lobby.en, roles.Lobby.en, t.key .. "'s lobby English name")
		eq(lobby.n, KIT.Lifts.GroundN, t.key .. "'s lobby counter")
		eq(sky.label, tostring(t.storey), t.key .. "'s sky figure")
		eq(sky.n, t.storey, t.key .. "'s sky counter")
		eq(sky.ko, roles.SkyFloor.ko, t.key .. "'s sky Korean name")
		eq(sky.en, roles.SkyFloor.en, t.key .. "'s sky English name")
		near(lobby.z, ROOT_Z, t.key .. "'s lobby level")
		near(sky.z, ROOT_Z + t.skyZ, t.key .. "'s sky level")
		eq(lobby.lobby, "DalbitSeoul.Towers." .. t.key .. ".Lobby.LiftLobby", t.key .. "'s lobby, under Workspace")
		eq(sky.lobby, "DalbitSeoul.Towers." .. t.key .. ".SkyFloor.LiftLobby", t.key .. "'s sky lobby")
		eq(bank.home, t.key .. "_Lobby", t.key .. "'s home")
	end
end)

test("rows: two cars, numbered 1 and 2 (1호기, 2호기), and the directory titled with the tower's names", function()
	local towers = LiftTowerRows.towers(towersPlan(true), ROWS_CFG)
	local seen = {}
	for k, t in FIX do
		local bank = towers[k]
		eq(#bank.cars.names, 2, t.key .. "'s cars")
		eq(table.concat(bank.cars.numbers, ","), "1,2", t.key .. "'s numbers")
		for _, name in bank.cars.names do
			eq(seen[name], nil, name .. " is one car's")
			seen[name] = true
		end
		local dir = bank.directory
		assert(dir ~= nil, t.key .. " has a directory")
		eq(dir.ko, t.ko, t.key .. "'s Korean title")
		eq(dir.en, t.en, t.key .. "'s English title")
		near((dir.a0 + dir.a1) / 2, t.dirY, t.key .. "'s plate centred on the row's point")
		near(dir.clad, 0, t.key .. "'s plate on the wall face")
	end
	eq(KIT.Lifts.Display.CarUnit, "호기", "the number's unit")
end)

test("rows: the doors and the call panel stand where the rows put them; the shaft is the house's", function()
	local towers = LiftTowerRows.towers(towersPlan(true), ROWS_CFG)
	for k, t in FIX do
		local bank = towers[k]
		local doors = LiftTowers.doors(bank)
		eq(#doors, 2, t.key .. "'s doors")
		for i, door in doors do
			near(door.mid, t.door1Y + (i - 1) * PITCH, t.key .. " door " .. i .. "'s middle")
			eq(door.face, t.faceX, t.key .. " door " .. i .. "'s face")
			eq(door.inward, t.inward, t.key .. " door " .. i .. "'s inward")
			near(door.a1 - door.a0, PLAN.LIFT_DOOR, t.key .. " door " .. i .. "'s width")
		end
		near(LiftTowers.panelAt(bank, doors), t.callY, t.key .. "'s call panel")
		local d = bank.doors
		eq(d.axis, LiftGeometry.Axis.X, t.key .. "'s wall across plan x")
		eq(d.size, PLAN.LIFT_SIZE, t.key .. "'s shaft width")
		eq(d.height, PLAN.LIFT_DOOR_H, t.key .. "'s door height")
		eq(d.wall, PLAN.LOBBY_WALL, t.key .. "'s wall")
		eq(d.depth, (PLAN.LOBBY[1] - PLAN.LOBBY_WALL) - (PLAN.CORE[1] + PLAN.CORE_WALL), t.key .. "'s shaft depth")
		eq(d.carH, nil, t.key .. "'s cab: Kit.Lifts.CarH")
	end
end)

test("check: the three banks pass LiftTowers.check alongside the five below and Moonlight's names", function()
	local towers, chips, problems = LiftTowerRows.seoul(towersPlan(true), SEOUL_CFG)
	eq(table.concat(problems, "; "), "", "problems")
	eq(#towers, #FIX + #IDS, "the towers' banks, then the lifts below")
	local valid, found = LiftTowers.check(towers, moonTaken(), CHECK)
	eq(table.concat(found, "; "), "", "check's problems")
	eq(#valid, #FIX + #IDS, "valid banks")
	eq(#chips, 2 * #FIX + #BELOW_CHIPS, "chips: two a tower, then the three below")
end)

test(
	"chips: each tower's lobby and sky deck in the Towers group, the floor's English name under its tower, then the levels below",
	function()
		local _, chips = LiftTowerRows.seoul(towersPlan(true), SEOUL_CFG)
		for k, t in FIX do
			local lobby, sky = chips[2 * k - 1], chips[2 * k]
			eq(lobby.key, t.key .. "_Lobby", t.key .. "'s lobby chip")
			eq(lobby.group, TOWERS, t.key .. "'s lobby group")
			eq(lobby.label, "LOBBY", t.key .. "'s lobby text")
			local tower = lobby.tower
			assert(tower ~= nil, t.key .. "'s lobby chip names its tower")
			eq(tower.id, t.key, t.key .. "'s tower id")
			eq(tower.label, t.en, t.key .. "'s tower name, the heading")
			eq(sky.key, t.key .. "_SkyFloor", t.key .. "'s sky chip")
			eq(sky.group, TOWERS, t.key .. "'s sky group")
			eq(sky.label, "SKY DECK", t.key .. "'s sky text")
			eq(sky.x, t.tpX, t.key .. "'s sky landing x")
			eq(sky.y, t.dirY, t.key .. "'s sky landing y")
			near(sky.z, ROOT_Z + t.skyZ, t.key .. "'s sky landing z")
		end
		for k, key in BELOW_CHIPS do
			eq(chips[2 * #FIX + k].key, key, "below chip " .. k)
			eq(chips[2 * #FIX + k].group, BELOW, key .. "'s group")
			eq(chips[2 * #FIX + k].tower, nil, key .. " stands under no tower")
		end
	end
)

test("rows: a tower with no SkyFloor row yet gives no bank and one problem naming it", function()
	local plan = towersPlan(true)
	plan.Towers.Lifts.Gust.SkyFloor = nil
	local towers, problems = LiftTowerRows.towers(plan, ROWS_CFG)
	eq(#towers, 2, "the other two")
	eq(#problems, 1, "one problem")
	assert(string.find(problems[1], "Gust", 1, true) ~= nil, "names Gust: " .. problems[1])
	local none, all = LiftTowerRows.towers(towersPlan(false), ROWS_CFG)
	eq(#none, 0, "no sky rows: no banks")
	eq(#all, #FIX, "a problem a tower")
end)

test("rows: a wall not across plan x, a pitch not the house's or two walls apart refuse the bank", function()
	local plan = towersPlan(true)
	local lifts = plan.Towers.Lifts
	lifts.Needle.Lobby.callPanel.x += 1
	lifts.Gust.SkyFloor.pitch = PITCH + 1
	lifts.Gust.Lobby.pitch = PITCH + 1
	lifts.SkyGate.SkyFloor.door1Y += 1
	local towers, problems = LiftTowerRows.towers(plan, ROWS_CFG)
	eq(#towers, 0, "none")
	eq(#problems, 3, "a problem each")
	assert(string.find(problems[1], "plan x", 1, true) ~= nil, "Needle's: " .. problems[1])
	assert(string.find(problems[2], "pitch", 1, true) ~= nil, "Gust's: " .. problems[2])
	assert(string.find(problems[3], "walls differ", 1, true) ~= nil, "SkyGate's: " .. problems[3])
end)

test("rows: a sky row with no storey or no names", function()
	local plan = towersPlan(true)
	local lifts = plan.Towers.Lifts
	lifts.Needle.SkyFloor.storey = nil
	plan.Towers.Facade = nil
	local towers, problems = LiftTowerRows.towers(plan, ROWS_CFG)
	-- with no names the towers go by key: Gust, Needle, SkyGate
	eq(#towers, 2, "Gust and SkyGate")
	eq(towers[1].directory, nil, "no names: no plate")
	eq(#problems, 3, "a problem each")
	assert(string.find(problems[1], "Gust", 1, true) ~= nil, "Gust's names: " .. problems[1])
	assert(string.find(problems[2], "Needle", 1, true) ~= nil, "Needle's storey: " .. problems[2])
	assert(string.find(problems[2], "storey", 1, true) ~= nil, "the storey: " .. problems[2])
	assert(string.find(problems[3], "SkyGate", 1, true) ~= nil, "SkyGate's names: " .. problems[3])
	assert(string.find(problems[3], "directory", 1, true) ~= nil, "no plate: " .. problems[3])
end)

-- ---------------------------------------------------------------- LiftTowerRows: the rows' optional fields
-- the house's shaft depth, as config computes it from Plan
local HOUSE_DEPTH = (PLAN.LOBBY[1] - PLAN.LOBBY_WALL) - (PLAN.CORE[1] + PLAN.CORE_WALL)

-- the Seoul plan's rows with field set to value on every row
local function rowsWith(name: string, value: any): any
	local plan = towersPlan(true)
	for _, rows in plan.Towers.Lifts do
		for _, r in rows do
			r[name] = value
		end
	end
	return plan
end

-- the last door's opening's far edge along the wall, plan y, of fixture tower t
local function lastJamb(t: TowerFix): number
	return t.door1Y + PITCH + PLAN.LIFT_DOOR / 2
end

test("depth: a row's depth is the shaft's; one within the tolerance gives no problem", function()
	local depth = HOUSE_DEPTH + 1e-4
	local towers, problems = LiftTowerRows.towers(rowsWith("depth", depth), ROWS_CFG)
	eq(table.concat(problems, "; "), "", "problems")
	eq(#towers, #FIX, "banks")
	for k, t in FIX do
		eq(towers[k].doors.depth, depth, t.key .. "'s shaft depth, the row's")
	end
end)

test("depth: a row's depth apart from the house's is used, with one problem naming the tower", function()
	local depth = HOUSE_DEPTH + 1
	local towers, problems = LiftTowerRows.towers(rowsWith("depth", depth), ROWS_CFG)
	eq(#towers, #FIX, "banks")
	eq(#problems, #FIX, "one problem a tower")
	for k, t in FIX do
		eq(towers[k].doors.depth, depth, t.key .. "'s shaft depth, the row's")
		assert(string.find(problems[k], t.key, 1, true) ~= nil, "names " .. t.key .. ": " .. problems[k])
		assert(string.find(problems[k], "depth", 1, true) ~= nil, "the depth: " .. problems[k])
	end
	local valid, found = LiftTowers.check(towers, moonTaken(), CHECK)
	eq(table.concat(found, "; "), "", "check's problems")
	eq(#valid, #FIX, "valid banks")
end)

test("depth: absent, the house's; not a number or not positive refuses the bank", function()
	local towers, problems = LiftTowerRows.towers(towersPlan(true), ROWS_CFG)
	eq(#problems, 0, "absent: no problems")
	eq(towers[1].doors.depth, HOUSE_DEPTH, "absent: the house's depth")
	for _, bad in { "12", 0 } do
		local none, why = LiftTowerRows.towers(rowsWith("depth", bad), ROWS_CFG)
		eq(#none, 0, tostring(bad) .. ": no banks")
		eq(#why, #FIX, tostring(bad) .. ": a problem a tower")
		assert(string.find(why[1], "depth", 1, true) ~= nil, "the depth: " .. why[1])
	end
end)

test("path: with or without its Workspace segment, the lobby is the path under Workspace", function()
	local plan = towersPlan(true)
	for _, t in FIX do
		for _, r in plan.Towers.Lifts[t.key] do
			r.path = string.sub(r.path, #(LiftTowerRows.Key.Workspace .. ".") + 1)
		end
	end
	local towers, problems = LiftTowerRows.towers(plan, ROWS_CFG)
	eq(table.concat(problems, "; "), "", "problems")
	eq(#towers, #FIX, "banks")
	local full = LiftTowerRows.towers(towersPlan(true), ROWS_CFG)
	for k, t in FIX do
		for key, f in towers[k].floors do
			eq(f.lobby, full[k].floors[key].lobby, key .. "'s lobby, the same either way")
		end
		eq(towers[k].floors[t.key .. "_Lobby"].lobby, "DalbitSeoul.Towers." .. t.key .. ".Lobby.LiftLobby", t.key)
	end
	local empty = towersPlan(true)
	empty.Towers.Lifts.Gust.Lobby.path = "Workspace."
	local some, why = LiftTowerRows.towers(empty, ROWS_CFG)
	eq(#some, #FIX - 1, "an empty path refuses its bank")
	assert(string.find(why[1], "Gust", 1, true) ~= nil and string.find(why[1], "path", 1, true) ~= nil, why[1])
end)

test("framed: a row's framed is its floor's; absent, false; not a boolean refuses the bank", function()
	local plan = towersPlan(true)
	plan.Towers.Lifts.Needle.SkyFloor.framed = true
	plan.Towers.Lifts.Needle.Lobby.framed = false
	local towers, problems = LiftTowerRows.towers(plan, ROWS_CFG)
	eq(table.concat(problems, "; "), "", "problems")
	eq(towers[1].floors.Needle_SkyFloor.framed, true, "the sky floor's, true")
	eq(towers[1].floors.Needle_Lobby.framed, false, "the lobby's, false")
	eq(towers[2].floors.Gust_SkyFloor.framed, false, "absent: false")
	local none, why = LiftTowerRows.towers(rowsWith("framed", 1), ROWS_CFG)
	eq(#none, 0, "not a boolean: no banks")
	assert(string.find(why[1], "framed", 1, true) ~= nil, "the field: " .. why[1])
end)

test("panelD: absent, the plate spans the bay clear of the last door by the frame and the margin", function()
	local towers = LiftTowerRows.towers(towersPlan(true), ROWS_CFG)
	for k, t in FIX do
		local dir = towers[k].directory
		near(dir.a0, lastJamb(t) + KIT.Detail.LIFT_FRAME_W + L.Directory.Margin, t.key .. "'s near edge")
		near(dir.a1, 2 * t.dirY - lastJamb(t) - KIT.Detail.LIFT_FRAME_W - L.Directory.Margin, t.key .. "'s far edge")
	end
end)

test("panelD: the plate's far edge is clear of the return wall by panelD and the margin, centred", function()
	local panelD = KIT.Detail.LIFT_FRAME_W + 0.5
	local towers, problems = LiftTowerRows.towers(rowsWith("panelD", panelD), ROWS_CFG)
	eq(table.concat(problems, "; "), "", "problems")
	for k, t in FIX do
		local dir = towers[k].directory
		local wall = 2 * t.dirY - lastJamb(t) -- the return wall: the bay is centred on the row's directory point
		near(dir.a1, wall - panelD - L.Directory.Margin, t.key .. "'s far edge")
		near((dir.a0 + dir.a1) / 2, t.dirY, t.key .. "'s plate centred")
	end
	local valid, found = LiftTowers.check(towers, moonTaken(), CHECK)
	eq(table.concat(found, "; "), "", "check's problems")
	eq(#valid, #FIX, "valid banks")
	local thin = LiftTowerRows.towers(rowsWith("panelD", KIT.Detail.LIFT_FRAME_W / 2), ROWS_CFG)
	local plain = LiftTowerRows.towers(towersPlan(true), ROWS_CFG)
	eq(thin[1].directory.a1, plain[1].directory.a1, "a panel thinner than the frame: the plate as without")
end)

test("panelD: a panel the plate cannot clear places it as without, with a problem; not a number refuses", function()
	local t = FIX[1]
	local panelD = t.dirY - lastJamb(t)
	local towers, problems = LiftTowerRows.towers(rowsWith("panelD", panelD), ROWS_CFG)
	local plain = LiftTowerRows.towers(towersPlan(true), ROWS_CFG)
	eq(#towers, #FIX, "banks")
	eq(#problems, #FIX, "a problem a tower")
	assert(string.find(problems[1], t.key, 1, true) ~= nil, "names it: " .. problems[1])
	assert(string.find(problems[1], "panelD", 1, true) ~= nil, "the field: " .. problems[1])
	for k in FIX do
		eq(towers[k].directory.a0, plain[k].directory.a0, "near edge as without")
		eq(towers[k].directory.a1, plain[k].directory.a1, "far edge as without")
	end
	local none, why = LiftTowerRows.towers(rowsWith("panelD", "0.1"), ROWS_CFG)
	eq(#none, 0, "not a number: no banks")
	assert(string.find(why[1], "panelD", 1, true) ~= nil, "the field: " .. why[1])
end)

-- ---------------------------------------------------------------- LiftTowerRows: the terrace (answer 104)
test("terrace: the three-stop banks pass LiftTowers.check alongside the five below and Moonlight's names", function()
	local towers, chips, problems = LiftTowerRows.seoul(towersPlan(true, true), SEOUL_CFG)
	eq(table.concat(problems, "; "), "", "problems")
	eq(#towers, #FIX + #IDS, "the towers' banks, then the lifts below")
	local valid, found = LiftTowers.check(towers, moonTaken(), CHECK)
	eq(table.concat(found, "; "), "", "check's problems")
	eq(#valid, #FIX + #IDS, "valid banks")
	eq(#chips, 3 * #FIX + #BELOW_CHIPS, "chips: three a tower, then the three below")
end)

test("terrace: its figure and counter are its storey, its names Kit's, its key <tower>_Terrace", function()
	local towers = LiftTowerRows.towers(towersPlan(true, true), ROWS_CFG)
	local role = KIT.Lifts.TowerFloors.Terrace
	eq(role.ko, "테라스", "the terrace's Korean name")
	eq(role.en, "TERRACE", "the terrace's English name")
	eq(LiftTowerRows.Key.Terrace, "Terrace", "the row's key")
	for k, t in FIX do
		local f = towers[k].floors[t.key .. "_Terrace"]
		assert(f ~= nil, t.key .. " has a terrace floor")
		eq(f.label, tostring(TERRACE_STOREY), t.key .. "'s terrace figure")
		eq(f.n, TERRACE_STOREY, t.key .. "'s terrace counter")
		eq(f.ko, role.ko, t.key .. "'s terrace Korean name")
		eq(f.en, role.en, t.key .. "'s terrace English name")
		near(f.z, ROOT_Z + TERRACE_Z, t.key .. "'s terrace level")
		eq(f.lobby, "DalbitSeoul.Towers." .. t.key .. ".Terrace.LiftLobby", t.key .. "'s terrace lobby")
		eq(towers[k].home, t.key .. "_Lobby", t.key .. "'s home")
	end
end)

test("terrace: the floors go Lobby, Terrace, SkyFloor, and the directory lists the three", function()
	local towers = LiftTowerRows.towers(towersPlan(true, true), ROWS_CFG)
	for k, t in FIX do
		local keys = LiftTowers.keys(towers[k])
		eq(
			table.concat(keys, ","),
			t.key .. "_Lobby," .. t.key .. "_Terrace," .. t.key .. "_SkyFloor",
			t.key .. "'s order"
		)
		assert(towers[k].directory ~= nil, t.key .. " has a directory")
		local rows = 0
		for _ in LiftTowers.served(towers[k], { CarH = L.CarH }).floors do
			rows += 1
		end
		eq(rows, 3, t.key .. "'s directory rows (its served floors)")
	end
end)

test("terrace: the chips are LOBBY, TERRACE and SKY DECK, tower by tower", function()
	local _, chips = LiftTowerRows.seoul(towersPlan(true, true), SEOUL_CFG)
	for k, t in FIX do
		local lobby, terrace, sky = chips[3 * k - 2], chips[3 * k - 1], chips[3 * k]
		eq(lobby.label, "LOBBY", t.key .. "'s lobby chip")
		eq(terrace.key, t.key .. "_Terrace", t.key .. "'s terrace chip key")
		eq(terrace.group, TOWERS, t.key .. "'s terrace chip group")
		eq(terrace.label, "TERRACE", t.key .. "'s terrace chip")
		near(terrace.z, ROOT_Z + TERRACE_Z, t.key .. "'s terrace landing z")
		eq(sky.label, "SKY DECK", t.key .. "'s sky chip")
	end
end)

test("terrace: a terrace wall apart from the other rows' refuses the bank", function()
	local plan = towersPlan(true, true)
	local lifts = plan.Towers.Lifts
	lifts.Needle.Terrace.door1Y += 1
	lifts.Gust.Terrace.depth = HOUSE_DEPTH
	lifts.Gust.SkyFloor.depth = HOUSE_DEPTH + 1e-4
	local towers, problems = LiftTowerRows.towers(plan, ROWS_CFG)
	eq(#towers, 1, "SkyGate alone")
	eq(towers[1].id, "SkyGate", "the bank kept")
	eq(#problems, 2, "a problem each")
	for k, key in { "Needle", "Gust" } do
		assert(string.find(problems[k], key, 1, true) ~= nil, "names " .. key .. ": " .. problems[k])
		assert(string.find(problems[k], "Terrace", 1, true) ~= nil, "names the Terrace row: " .. problems[k])
		assert(string.find(problems[k], "walls differ", 1, true) ~= nil, "the walls: " .. problems[k])
	end
	local unnumbered = towersPlan(true, true)
	unnumbered.Towers.Lifts.Needle.Terrace.storey = nil
	local _, why = LiftTowerRows.towers(unnumbered, ROWS_CFG)
	assert(string.find(why[1], "Terrace", 1, true) ~= nil and string.find(why[1], "storey", 1, true) ~= nil, why[1])
end)

test("terrace: a tower with no Terrace row has today's two-stop bank and no problem line", function()
	local plan = towersPlan(true, true)
	plan.Towers.Lifts.Gust.Terrace = nil
	local towers, problems = LiftTowerRows.towers(plan, ROWS_CFG)
	local plain = LiftTowerRows.towers(towersPlan(true), ROWS_CFG)
	eq(table.concat(problems, "; "), "", "problems")
	eq(#towers, #FIX, "banks")
	eq(#LiftTowers.keys(towers[1]), 3, "Needle's three stops")
	local gust = LiftTowers.keys(towers[2])
	eq(table.concat(gust, ","), table.concat(LiftTowers.keys(plain[2]), ","), "Gust's two stops, as without terraces")
	eq(#gust, 2, "Gust's two stops")
	for key, f in towers[2].floors do
		for name, value in f do
			if type(value) ~= "table" then
				eq(value, plain[2].floors[key][name], key .. "'s " .. name)
			end
		end
	end
	eq(towers[2].directory.a1, plain[2].directory.a1, "Gust's plate")
end)

-- ---------------------------------------------------------------- LiftTowerRows: bayWidth
test("bayWidth: present, the cladding's face is the last door's far jamb plus it; absent, inferred", function()
	local panelD = KIT.Detail.LIFT_FRAME_W + 0.5
	local NEARER = 0.25 -- the given cladding face this much nearer than the inferred one (the tests' own)
	local plan = rowsWith("panelD", panelD)
	local widths = {}
	for _, t in FIX do
		local inferred = (2 * t.dirY - lastJamb(t) - panelD) - lastJamb(t)
		widths[t.key] = inferred - NEARER
		for _, r in plan.Towers.Lifts[t.key] do
			r.bayWidth = widths[t.key]
		end
	end
	local towers, problems = LiftTowerRows.towers(plan, ROWS_CFG)
	local without = LiftTowerRows.towers(rowsWith("panelD", panelD), ROWS_CFG)
	eq(table.concat(problems, "; "), "", "problems")
	for k, t in FIX do
		local dir = towers[k].directory
		near(dir.a1, lastJamb(t) + widths[t.key] - L.Directory.Margin, t.key .. "'s far edge, from bayWidth")
		near((dir.a0 + dir.a1) / 2, t.dirY, t.key .. "'s plate centred")
		near(without[k].directory.a1, 2 * t.dirY - lastJamb(t) - panelD - L.Directory.Margin, t.key .. ": inferred")
		near(without[k].directory.a1 - dir.a1, NEARER, t.key .. ": the given face is nearer")
	end
	local valid, found = LiftTowers.check(towers, moonTaken(), CHECK)
	eq(table.concat(found, "; "), "", "check's problems")
	eq(#valid, #FIX, "valid banks")
	for _, bad in { "3", 0 } do
		local none, why = LiftTowerRows.towers(rowsWith("bayWidth", bad), ROWS_CFG)
		eq(#none, 0, tostring(bad) .. ": no banks")
		assert(string.find(why[1], "bayWidth", 1, true) ~= nil, "the field: " .. why[1])
	end
	local apart = rowsWith("panelD", panelD)
	apart.Towers.Lifts.Needle.SkyFloor.bayWidth = 1
	apart.Towers.Lifts.Needle.Lobby.bayWidth = 2
	local _, why = LiftTowerRows.towers(apart, ROWS_CFG)
	assert(string.find(why[1], "walls differ", 1, true) ~= nil, "two bayWidths: " .. why[1])
end)

test("rows and seoul: absent data gives nothing", function()
	local plans: { any } = { false, {}, { Root = { z = ROOT_Z } }, { Root = { z = ROOT_Z }, Towers = {}, Below = {} } }
	for k, plan in plans do
		local p = if k == 1 then nil else plan
		local towers, problems = LiftTowerRows.towers(p, ROWS_CFG)
		eq(#towers, 0, "towers")
		eq(#problems, 0, "problems")
		local all, chips, found = LiftTowerRows.seoul(p, SEOUL_CFG)
		eq(#all + #chips + #found, 0, "seoul")
	end
end)

-- ---------------------------------------------------------------- LiftTowerRows: a bank per wall (brief 64 item 21)
-- SKY GATE's three banks: its own (Lobby, Terrace, SkyFloor) and a bank per leg, each leg's three terraces on its own
-- wall, the -x leg's facing +x and the +x leg's facing -x (the tests' own numbers: the legs' walls LEG_X off the core's,
-- LegTerrace k LEG_Z times k over the sky floor, the odd ones on leg A), each row's storey Kit's
local LEG_Z, LEG_X = 100, 50
local LEGS = { { wall = "LegA", inward = 1, keys = { 1, 3, 5 } }, { wall = "LegB", inward = -1, keys = { 2, 4, 6 } } }
local function legsPlan(): (any, TowerFix)
	local plan = towersPlan(true, true)
	local gate = FIX[3]
	for _, leg in LEGS do
		local t = table.clone(gate)
		t.faceX, t.inward = gate.faceX - leg.inward * LEG_X, leg.inward
		t.tpX = t.faceX + leg.inward
		for _, k in leg.keys do
			local key = "LegTerrace" .. k
			local r = row(t, key, gate.skyZ + k * LEG_Z)
			r.wall, r.storey = leg.wall, KIT.Lifts.TowerFloors[key].storey
			plan.Towers.Lifts.SkyGate[key] = r
		end
	end
	return plan, gate
end

test("banks: today's rows give one bank per tower, named, homed and with cars as the tower's", function()
	for _, terrace in { false, true } do
		local towers, problems = LiftTowerRows.towers(towersPlan(true, terrace), ROWS_CFG)
		eq(table.concat(problems, "; "), "", "problems")
		eq(#towers, #FIX, "a bank a tower")
		for k, t in FIX do
			eq(towers[k].id, t.key, t.key .. "'s bank")
			eq(towers[k].home, t.key .. "_Lobby", t.key .. "'s home")
			eq(table.concat(towers[k].cars.names, ","), t.key .. "Lift1," .. t.key .. "Lift2", t.key .. "'s cars")
			eq(#LiftTowers.keys(towers[k]), if terrace then 3 else 2, t.key .. "'s stops")
		end
	end
end)

test("banks: SKY GATE's core and two legs give three banks, nine stops, every chip under SKY GATE", function()
	local plan, gate = legsPlan()
	local towers, chips, problems = LiftTowerRows.seoul(plan, SEOUL_CFG)
	eq(table.concat(problems, "; "), "", "problems")
	eq(#towers, #FIX + 2 + #IDS, "the towers' banks, the legs', then the lifts below")
	local valid, found = LiftTowers.check(towers, moonTaken(), CHECK)
	eq(table.concat(found, "; "), "", "check's problems")
	eq(#valid, #towers, "valid banks")
	local roles = KIT.Lifts.TowerFloors
	eq(towers[3].id, "SkyGate", "the core bank keeps the tower's name")
	for i, leg in LEGS do
		local bank = towers[3 + i]
		eq(bank.id, "SkyGate_" .. leg.wall, "leg " .. i .. "'s bank")
		local want = {}
		for _, k in leg.keys do
			table.insert(want, "SkyGate_LegTerrace" .. k)
		end
		eq(table.concat(LiftTowers.keys(bank), ","), table.concat(want, ","), bank.id .. "'s stops")
		eq(bank.home, want[1], bank.id .. "'s home: its lowest")
		eq(bank.cars.names[1], bank.id .. "Lift1", bank.id .. "'s first car")
		eq(bank.doors.face, gate.faceX - leg.inward * LEG_X, bank.id .. "'s wall")
		eq(bank.doors.inward, leg.inward, bank.id .. "'s inward")
		eq(bank.directory.en, gate.en, bank.id .. "'s plate titled with the tower")
		for _, k in leg.keys do
			local key, f = "LegTerrace" .. k, bank.floors["SkyGate_LegTerrace" .. k]
			eq(f.label, tostring(roles[key].storey), key .. "'s figure")
			eq(f.n, roles[key].storey, key .. "'s counter")
			eq(f.ko .. " " .. f.en, roles[key].ko .. " " .. roles[key].en, key .. "'s names")
		end
	end
	local order = { "Lobby", "Terrace", "SkyFloor" }
	for k = 1, 6 do
		table.insert(order, "LegTerrace" .. k)
	end
	local gateChips = 0
	for _, chip in chips do
		if chip.tower ~= nil and chip.tower.id == "SkyGate" then
			gateChips += 1
			eq(chip.key, "SkyGate_" .. order[gateChips], "chip " .. gateChips .. ", lowest first")
			eq(chip.label, roles[order[gateChips]].en, chip.key .. "'s text")
			eq(chip.tower.label, gate.en, chip.key .. "'s heading")
			eq(chip.group, TOWERS, chip.key .. "'s group")
		end
	end
	eq(gateChips, #order, "SKY GATE's chips, every bank's stops")
	eq(#chips, 3 * #FIX + 6 + #BELOW_CHIPS, "chips: the towers', the legs', then the three below")
end)

test("banks: two walls in a bank, one stop alone, a bad wall or no role refuses that bank alone", function()
	-- the row changed, its field and value (a number is added), the bank refused, the banks kept, the problem's words
	local cases: { { any } } = {
		{ "LegTerrace4", "door1Y", 1, "LegB", 1, "walls differ" },
		{ "LegTerrace4", "wall", "LegC", "LegC", 2, "one stop alone" },
		{ "LegTerrace4", "wall", "Leg-B", "Leg-B", 2, "letters and digits" },
		{ "Foo", "wall", "LegA", "LegA", 1, "no role" },
	}
	for _, case in cases do
		local plan = legsPlan()
		local rows = plan.Towers.Lifts.SkyGate
		local r = if rows[case[1]] ~= nil then rows[case[1]] else table.clone(rows.LegTerrace1)
		rows[case[1]] = r
		r[case[2]] = if type(case[3]) == "number" then r[case[2]] + case[3] else case[3]
		local towers, problems = LiftTowerRows.towers(plan, ROWS_CFG)
		eq(#towers, #FIX + case[5], case[6] .. ": the core and the other banks kept")
		eq(#problems, 1, case[6] .. ": one problem")
		assert(string.find(problems[1], "SkyGate_" .. case[4], 1, true) ~= nil, "names the bank: " .. problems[1])
		assert(string.find(problems[1], case[6], 1, true) ~= nil, case[6] .. ": " .. problems[1])
	end
end)

-- ---------------------------------------------------------------- Kit
-- that Kit's extra teleports are only its own Hanmadang stops, and that those alone reach the panel beyond the floors
local function onlyKitStops(kit: any)
	local own = {}
	for _, t in kit.Lifts.ExtraTeleports do
		eq(t.group, kit.Lifts.TeleportGroup.Hanmadang, "the group of " .. t.key)
		own[t.key] = true
	end
	for _, key in string.split(kit.Atmosphere.Panel.Teleports, ",") do
		eq(kit.Lifts.Floors[key] ~= nil or own[key] == true, true, "no Seoul chip on the panel: " .. key)
	end
end

test("Kit: reads no SeoulPlan: no towers, only its own teleports and no warning with one beside it", function()
	for _, plan in { towersPlan(true), seoulPlan() } do
		local kit, warnings = loadKit(plan)
		eq(#kit.Lifts.Towers, 0, "Kit.Lifts.Towers")
		onlyKitStops(kit)
		eq(#warnings, 0, "warnings")
	end
end)

test("Kit: no SeoulPlan gives no towers, only its own teleports and no warning", function()
	local kit, warnings = loadKit(nil)
	eq(#kit.Lifts.Towers, 0, "Kit.Lifts.Towers")
	onlyKitStops(kit)
	eq(#warnings, 0, "warnings")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " failed: " .. table.concat(failed, "; "))
end
