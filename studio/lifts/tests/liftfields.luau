-- Offline tests for the lifts below the Seoul stadium's street (brief 42 answers 44, 59, 60 and 61): LiftFields (the
-- Seoul plan's LiftFields records as Kit.Lifts.Towers' Tower records at absolute levels, the staff teleport chips) and
-- Kit's reading of them (Kit.Lifts.Towers, Kit.Lifts.ExtraTeleports and the panel's Teleports, from a SeoulPlan
-- beside it, and none without one). The fixture is a synthetic SeoulPlan in lift_fields' shape
-- (studio/context/seoul_below_lifts.py): the stage lift (pit and deck), the goods lift (plant, dock and yard) and three
-- podium service lifts, every z above the street, a teleport on the pit, dock and plant stops only. Plan.luau and
-- Kit.luau are passed in as source text and loaded in a shim environment (as studio/lifts/tests/hud.luau does).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/lifts/tests/liftfields.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The fixture's
-- numbers are the tests' own (not Kit's or the Seoul plan's).
local LiftFields = require("../LiftFields")
local LiftGeometry = require("../LiftGeometry")
local LiftTowers = require("../LiftTowers")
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
-- the instance names Kit looks up (Kit's own CONTEXT table holds the same; the shim answers only these)
local INST = table.freeze({
	Context = "DalbitContext",
	ContextPlan = "ContextPlan",
	Seoul = "SeoulPlan",
	Scripts = "ServerScriptService",
	Lifts = "DalbitLifts",
	Fields = "LiftFields",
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

local modules: { [string]: any } = { ContextPlan = ContextPlan, [INST.Fields] = LiftFields }

-- Kit loaded afresh, with seoul as the DalbitContext's SeoulPlan (none when nil); returns Kit and the warnings it gave
local function loadKit(seoul: any): (any, { string })
	local warnings: { string } = {}
	modules[INST.Seoul] = seoul
	local contextChildren: { [string]: any } = { [INST.ContextPlan] = INST.ContextPlan }
	if seoul ~= nil then
		contextChildren[INST.Seoul] = INST.Seoul
	end
	local up = inst({ [INST.Context] = inst(contextChildren) })
	local services = { [INST.Scripts] = inst({ [INST.Lifts] = inst({ [INST.Fields] = INST.Fields }) }) }
	local function load(src: string, name: string): any
		local env = setmetatable({
			script = { Parent = { Plan = "Plan", Parent = up } },
			require = function(m)
				return assert(modules[m], "no module " .. tostring(m))
			end,
			game = {
				GetService = function(_, service: string)
					return services[service] or inst({})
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

-- ---------------------------------------------------------------- the fixture: a SeoulPlan in lift_fields' shape
local ROOT_Z = ContextPlan.GROUND_Z -- the street's level, as SeoulPlan.Root.z
local B1, B2, DECK = -20, -40, 8.3 -- the upper and plant levels and the stage deck, above the street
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
		{ key = "L1", ko = "서비스층", en = "SERVICE", label = "B1", z = B1, n = -1 },
		{ key = "PODIUM", ko = "포디움", en = "PODIUM", label = "L", z = 0, n = 0 },
	})
end

local function seoulPlan(): any
	return {
		Root = { x = 1700, y = -200, z = ROOT_Z },
		Below = {
			LiftFields = {
				record("StageLift", 1700, -200, -1, "DECK", {
					{
						key = "PIT",
						ko = "무대 아래",
						en = "STAGE PIT",
						label = "B1",
						z = B1,
						n = -1,
						teleport = true,
					},
					{ key = "DECK", ko = "무대", en = "STAGE", label = "S", z = DECK, n = 1 },
				}),
				record("GoodsLift", 1900, -400, 1, "YARD", {
					{ key = "PLANT", ko = "기계층", en = "PLANT", label = "B2", z = B2, n = -2, teleport = true },
					{ key = "DOCK", ko = "하역장", en = "DOCK", label = "B1", z = B1, n = -1, teleport = true },
					{ key = "YARD", ko = "하역 마당", en = "YARD", label = "L", z = 0, n = 0 },
				}),
				service("ServiceLiftA", 1500, -600, 1),
				service("ServiceLiftB", 1500, 200, 1),
				service("ServiceLiftC", 2200, -200, -1),
			},
		},
	}
end

local IDS = { "StageLift", "GoodsLift", "ServiceLiftA", "ServiceLiftB", "ServiceLiftC" }
local TELEPORTS = { "StageLift_PIT", "GoodsLift_PLANT", "GoodsLift_DOCK" } -- lowest first, tower by tower

-- ---------------------------------------------------------------- LiftFields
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
	near(towers[1].floors.StageLift_DECK.z, ROOT_Z + DECK, "the deck's absolute level")
	near(towers[2].floors.GoodsLift_PLANT.z, ROOT_Z + B2, "the plant level's absolute level")
end)

test("towers: the plan's own records are left unchanged", function()
	local plan = seoulPlan()
	LiftFields.towers(plan, BELOW)
	LiftFields.towers(plan, BELOW)
	eq(plan.Below.LiftFields[1].floors.StageLift_PIT.z, B1, "the pit's level in the plan")
end)

test("check: LiftTowers.check takes all five against Moonlight's names and Kit's values", function()
	local towers = LiftFields.towers(seoulPlan(), BELOW)
	local valid, problems = LiftTowers.check(towers, moonTaken(), CHECK)
	eq(table.concat(problems, "; "), "", "problems")
	eq(#valid, #IDS, "valid towers")
end)

test("towers: figures, counters, home and doors survive", function()
	local plan = seoulPlan()
	local towers = LiftFields.towers(plan, BELOW)
	local stage, goods, a = towers[1], towers[2], towers[3]
	local figures = {
		StageLift_PIT = { "B1", -1 },
		StageLift_DECK = { "S", 1 },
		GoodsLift_PLANT = { "B2", -2 },
		GoodsLift_DOCK = { "B1", -1 },
		GoodsLift_YARD = { "L", 0 },
	}
	for key, want in figures do
		local f = if stage.floors[key] ~= nil then stage.floors[key] else goods.floors[key]
		eq(f.label, want[1], key .. "'s figure")
		eq(f.n, want[2], key .. "'s counter")
	end
	eq(a.floors.ServiceLiftA_L1.label, "B1", "a service lift's upper level")
	eq(a.floors.ServiceLiftA_PODIUM.label, "L", "a service lift's podium")
	eq(a.floors.ServiceLiftA_PODIUM.en, "PODIUM", "the podium's English name")
	eq(stage.floors.StageLift_PIT.ko, "무대 아래", "the pit's Korean name")
	eq(stage.home, "StageLift_DECK", "the stage lift's home")
	eq(goods.home, "GoodsLift_YARD", "the goods lift's home")
	eq(stage.tickets, false, "no tickets")
	eq(stage.cars.names[1], "StageLift", "the stage car")
	local d, src = goods.doors, plan.Below.LiftFields[2].doors
	eq(d, src, "the goods lift's doors, the record's own")
	eq(d.face, 1900 + SHAFT / 2, "the goods lift's door face")
	eq(d.inward, 1, "the goods lift's doors face +x")
	eq(d.panel, -400 + PANEL, "the goods lift's call panel")
	eq(d.carH, CAR_H, "the goods lift's cab height")
	local keys = LiftTowers.keys(goods)
	eq(table.concat(keys, ","), "GoodsLift_PLANT,GoodsLift_DOCK,GoodsLift_YARD", "the goods lift's stops, lowest first")
end)

test("chips: only the pit, the dock and the plant level carry a staff teleport", function()
	local towers = LiftFields.towers(seoulPlan(), BELOW)
	local chips = LiftFields.chips(towers, BELOW)
	eq(#chips, #TELEPORTS, "chips")
	for k, key in TELEPORTS do
		eq(chips[k].key, key, "chip " .. k)
		eq(chips[k].group, BELOW, key .. "'s group")
	end
	eq(chips[1].label, "B1 STAGE PIT", "the pit's chip")
	eq(chips[2].label, "B2 PLANT", "the plant level's chip")
	eq(chips[3].label, "B1 DOCK", "the dock's chip")
	near(chips[1].z, ROOT_Z + B1, "the pit's landing level")
	eq(chips[1].x, 1700 - (SHAFT / 2 + 1), "the pit's landing x")
	eq(#LiftTowers.teleports({ towers[3] }, BELOW), 0, "a service lift's floors have no teleport")
	eq(towers[1].floors.StageLift_DECK.teleport, nil, "the deck has none")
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
	fields[2].floors.GoodsLift_DOCK.z = nil
	fields[3] = 7
	local towers, problems = LiftFields.towers(plan, BELOW)
	eq(#towers, 2, "the two good records")
	eq(towers[1].id, "ServiceLiftB", "the first kept")
	eq(#problems, 3, "a problem each")
	assert(string.find(problems[1], "StageLift", 1, true) ~= nil, "names the stage lift: " .. problems[1])
	assert(string.find(problems[2], "GoodsLift", 1, true) ~= nil, "names the goods lift: " .. problems[2])
	assert(string.find(problems[3], "record 3", 1, true) ~= nil, "names the third record: " .. problems[3])
	plan.Root.z = nil
	fields[3] = service("ServiceLiftA", 1500, -600, 1)
	towers, problems = LiftFields.towers(plan, BELOW)
	eq(#towers, 0, "no level for the street: none")
	eq(#problems, 1, "one problem")
end)

-- ---------------------------------------------------------------- Kit
test("Kit: the five lifts below from a SeoulPlan beside it, at absolute levels, and their three teleports", function()
	local kit, warnings = loadKit(seoulPlan())
	eq(#warnings, 0, "warnings")
	eq(#kit.Lifts.Towers, #IDS, "Kit.Lifts.Towers")
	near(kit.Lifts.Towers[1].floors.StageLift_PIT.z, ROOT_Z + B1, "the pit's level")
	local extra = kit.Lifts.ExtraTeleports
	eq(#extra, #TELEPORTS, "ExtraTeleports")
	for k, key in TELEPORTS do
		eq(extra[k].key, key, "teleport " .. k)
		assert(extra[k].teleport ~= nil, key .. " has its world point")
	end
	local chips = string.split(kit.Atmosphere.Panel.Teleports, ",")
	eq(table.concat(chips, ",", #chips - #TELEPORTS + 1), table.concat(TELEPORTS, ","), "the panel's last chips")
end)

test("Kit: no SeoulPlan gives no towers, no teleports and no warning", function()
	local kit, warnings = loadKit(nil)
	eq(#kit.Lifts.Towers, 0, "Kit.Lifts.Towers")
	eq(#kit.Lifts.ExtraTeleports, 0, "ExtraTeleports")
	eq(#warnings, 0, "warnings")
end)

test("Kit: a SeoulPlan with no lift records gives none, silently", function()
	local kit, warnings = loadKit({ Root = { z = ROOT_Z }, Below = {} })
	eq(#kit.Lifts.Towers, 0, "Kit.Lifts.Towers")
	eq(#warnings, 0, "warnings")
end)

test("Kit: a bad record warns, naming it, and is left out", function()
	local plan = seoulPlan()
	plan.Below.LiftFields[4].group = "Stadium"
	local kit, warnings = loadKit(plan)
	eq(#kit.Lifts.Towers, #IDS - 1, "Kit.Lifts.Towers")
	eq(#warnings, 1, "warnings")
	assert(string.find(warnings[1], "ServiceLiftB", 1, true) ~= nil, "names it: " .. warnings[1])
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " failed: " .. table.concat(failed, "; "))
end
