-- The lifts' Seoul banks' shared offline fixture (not a suite: liftfields.luau and towerbanks.luau require it and name
-- their own run commands): the harness (test, eq, near, finish), Kit and Plan loaded from source in a shim environment
-- (loadKit, KIT, PLAN, as studio/lifts/tests/hud.luau does), Kit's values a tower is checked against (CHECK) and
-- Moonlight's names (moonTaken); the below fixture, a synthetic SeoulPlan in lift_fields' shape
-- (studio/context/seoul_below_lifts.py: the goods lift (plant, dock and yard) and three podium service lifts, every z
-- above the street, a teleport on the dock and plant stops only; seoulPlan, IDS, TELEPORTS, BELOW_CHIPS); and the
-- towers' fixture, s4's rows (studio/context/seoul_towers_lift.py's lifts_row: the lobbies' figures as SeoulPlan holds
-- them, the sky floors' levels s4 gave, their storeys and the terraces' level and storey the tests' own) and its names
-- (Towers.Facade; FIX, row, towersPlan, ROWS_CFG). The below fixture's numbers are the tests' own (not Kit's or the
-- Seoul plan's).
--   LiftFixture.new(planSrc, kitSrc) -> the fixture: every name above, Plan.luau's and Kit.luau's source passed in
-- Types: TowerFix.
local LiftGeometry = require("../LiftGeometry")
local LiftTowers = require("../LiftTowers")
local LiftTowerRows = require("../LiftTowerRows")
local ContextPlan = require("../../context/ContextPlan")

local LiftFixture = {}

-- a lift's stop in the below fixture: its key, names, figure, level above the street, counter and staff teleport
type Stop = { key: string, ko: string, en: string, label: string, z: number, n: number, teleport: boolean? }
-- a tower: its key, names, the lift wall's face and inward, door 1's middle, the call panel's and directory's y, the
-- teleport's x, and the sky floor's level and storey (the tests' own)
export type TowerFix = {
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

function LiftFixture.new(planSrc: string, kitSrc: string)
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

	-- the three towers (TowerFix)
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

	-- the run's totals: prints them and errors when a test failed (each suite's last call)
	local function finish()
		print(string.format("%d passed, %d failed", passed, #failed))
		if #failed > 0 then
			error(#failed .. " failed: " .. table.concat(failed, "; "))
		end
	end

	return {
		test = test,
		eq = eq,
		near = near,
		finish = finish,
		INST = INST,
		loadKit = loadKit,
		modules = modules,
		KIT = KIT,
		BELOW = BELOW,
		L = L,
		CHECK = CHECK,
		moonTaken = moonTaken,
		ROOT_Z = ROOT_Z,
		B1 = B1,
		B2 = B2,
		SHAFT = SHAFT,
		PANEL = PANEL,
		CAR_H = CAR_H,
		record = record,
		service = service,
		belowFields = belowFields,
		seoulPlan = seoulPlan,
		IDS = IDS,
		TELEPORTS = TELEPORTS,
		BELOW_CHIPS = BELOW_CHIPS,
		PLAN = PLAN,
		TOWERS = TOWERS,
		ROWS_CFG = ROWS_CFG,
		SEOUL_CFG = SEOUL_CFG,
		PITCH = PITCH,
		CALL_Z = CALL_Z,
		DIR_Z = DIR_Z,
		FIX = FIX,
		row = row,
		TERRACE_Z = TERRACE_Z,
		TERRACE_STOREY = TERRACE_STOREY,
		towersPlan = towersPlan,
	}
end

return LiftFixture
