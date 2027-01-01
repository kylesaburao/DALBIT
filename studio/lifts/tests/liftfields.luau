-- Offline tests for the Seoul plan's lift banks: the lifts below the stadium's street (brief 42 answers 44, 59, 60 and
-- 61: LiftFields, the plan's LiftFields records as Tower records at absolute levels, and their staff teleport chips),
-- the three towers' banks (answers 6, 10, 19, 26, 49 and 104: LiftTowerRows, s4's lift rows as Tower records: a bank
-- per tower, its doors, cars, chips and refusals, and a turned tower's chips in the world), both together through
-- LiftTowerRows.seoul (the runtime's merge with values passed in), absent data, and Kit, which reads no SeoulPlan
-- (Kit.Lifts.Towers has only static banks and ExtraTeleports holds only Kit's own stops with one beside it). The rows' optional
-- fields, the terrace, the banks per lift wall and the bank's frame are towerbanks.luau's; the fixtures are
-- LiftFixture.luau's.
-- Plan.luau and Kit.luau are passed in as source text and loaded in a shim environment (as studio/lifts/tests/hud.luau
-- does). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/lifts/tests/liftfields.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local LiftFields = require("../LiftFields")
local LiftGeometry = require("../LiftGeometry")
local LiftTowers = require("../LiftTowers")
local LiftTowerRows = require("../LiftTowerRows")
local LiftRead = require("../client/LiftRead")
local Landing = require("../../build/FloorLanding")
local Layout = require("../../build/Build/DataCentreLayout")
local LiftFixture = require("./LiftFixture")

local planSrc, kitSrc = ...
assert(planSrc ~= nil and kitSrc ~= nil, "pass Plan.luau and Kit.luau source (see the header)")
local F = LiftFixture.new(planSrc, kitSrc)
local test = F.test
local eq = F.eq
local near = F.near
local finish = F.finish
local loadKit = F.loadKit
local KIT = F.KIT
local BELOW = F.BELOW
local CHECK = F.CHECK
local moonTaken = F.moonTaken
local ROOT_Z = F.ROOT_Z
local B1 = F.B1
local B2 = F.B2
local SHAFT = F.SHAFT
local PANEL = F.PANEL
local CAR_H = F.CAR_H
local service = F.service
local seoulPlan = F.seoulPlan
local IDS = F.IDS
local TELEPORTS = F.TELEPORTS
local BELOW_CHIPS = F.BELOW_CHIPS
local PLAN = F.PLAN
local TOWERS = F.TOWERS
local ROWS_CFG = F.ROWS_CFG
local SEOUL_CFG = F.SEOUL_CFG
local PITCH = F.PITCH
local FIX = F.FIX
local towersPlan = F.towersPlan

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

test("towers: figures, counters, home, doors and a frame survive", function()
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
	eq(goods.frame, nil, "a record with no frame stays unturned")
	local turned = seoulPlan()
	local frame = { turn = 29.072, pivot = { x = 1900, y = -400 } } -- the tests' own
	turned.Below.LiftFields[4].frame = frame
	eq(LiftFields.towers(turned, BELOW)[4].frame, frame, "a record's frame survives")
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

test("rows: a wall not across local plan x, a pitch not the house's or two walls apart refuse the bank", function()
	local plan = towersPlan(true)
	local lifts = plan.Towers.Lifts
	lifts.Needle.Lobby.callPanel.x += 1
	lifts.Gust.SkyFloor.pitch = PITCH + 1
	lifts.Gust.Lobby.pitch = PITCH + 1
	lifts.SkyGate.SkyFloor.door1Y += 1
	local towers, problems = LiftTowerRows.towers(plan, ROWS_CFG)
	eq(#towers, 0, "none")
	eq(#problems, 3, "a problem each")
	assert(string.find(problems[1], "local plan x", 1, true) ~= nil, "Needle's: " .. problems[1])
	assert(string.find(problems[2], "pitch", 1, true) ~= nil, "Gust's: " .. problems[2])
	assert(string.find(problems[3], "walls differ", 1, true) ~= nil, "SkyGate's: " .. problems[3])
end)

test(
	"seoul: a turned tower's chips stand at its rows' teleports turned about its pivot; the others' as their rows",
	function()
		-- GUST's tower turn (plan degrees, counter-clockwise) and a pivot (the tests' own)
		local turn, pivot = 29.072, { x = 1460.116, y = 231.491 }
		local plan = towersPlan(true)
		for _, r in plan.Towers.Lifts.Gust do
			r.turn, r.pivot = turn, table.clone(pivot)
		end
		local _, chips, problems = LiftTowerRows.seoul(plan, SEOUL_CFG)
		eq(table.concat(problems, "; "), "", "problems")
		local c, s = math.cos(turn * math.pi / 180), math.sin(turn * math.pi / 180)
		for k, t in FIX do
			local dx, dy = t.tpX - pivot.x, t.dirY - pivot.y
			local turned = t.key == "Gust"
			for _, chip in { chips[2 * k - 1], chips[2 * k] } do
				if turned then
					near(chip.x, pivot.x + c * dx - s * dy, chip.key .. "'s world x")
					near(chip.y, pivot.y + s * dx + c * dy, chip.key .. "'s world y")
				else
					eq(chip.x, t.tpX, chip.key .. "'s x, its row's")
					eq(chip.y, t.dirY, chip.key .. "'s y, its row's")
				end
			end
		end
	end
)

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

local function checkStatic(kit)
	local l = kit.Lifts
	local expected = if kit.DataCentre.Enabled then 1 else 0
	if kit.DataCentre.Enabled then
		eq(l.Towers[1], l.Shuttle, "NARAE local shuttle")
	end
	eq(#l.Towers, expected, "static banks")
end

test("GUST: house walls and all six landing seams match the turned floor study", function()
	local axis, scale = KIT.Building, KIT.DataCentre.MetresPerStud
	local turn = math.rad(axis.yaw - KIT.GroundHall.yaw)
	local c, s = math.cos(turn), math.sin(turn)
	local function matches(x, y, point, name)
		local dx, dy = (x - axis.plateX) * scale, (y - axis.plateY) * scale
		near(c * dx - s * dy, point[1], name .. " U")
		near(s * dx + c * dy, point[2], name .. " V")
	end
	local r = PLAN.CORE
	for i, corner in { { r[1], r[2] }, { r[3], r[2] }, { r[3], r[4] }, { r[1], r[4] } } do
		matches(corner[1], corner[2], Layout.corePolygon[i], "core corner " .. i)
	end
	local doors = LiftGeometry.doors(PLAN)
	eq(#doors, #Layout.liftSeams, "landing seams")
	-- The drawing pairs opposite cars. Core.floor numbers a whole bank first.
	for i, seam in Layout.liftSeams do
		local index = math.ceil(i / 2) + (i - 1) % 2 * PLAN.LIFTS_PER_BANK
		local door = doors[index]
		matches(door.x, door.mid - KIT.Lifts.Seam.w / 2, seam.axis, seam.id)
	end
end)

test("GUST: both house banks reach the walk, service stays on the kitchen route", function()
	local l, data = KIT.Lifts, KIT.DataCentre
	local stop = l.Floors[l.Narae]
	if not data.Enabled then
		eq(stop, nil, "no landing")
		return
	end
	eq(l.Narae, "152", "house figure")
	eq(stop.ko .. " " .. stop.en, "나래 NARAE", "world display")
	eq(stop.frame, KIT.FRAME.Building, "core bearing")
	near(stop.level + KIT.Building.y0, data.WalkY, "threshold")
	local banks = LiftGeometry.banks(PLAN, l, { l.STREET, l.LOWER, l.MAIN, l.Narae })
	local cars = 0
	for _, bank in banks do
		if bank.service then
			eq(table.concat(bank.floors, ","), l.LOWER .. "," .. l.MAIN, "service route")
		else
			cars += #bank.cars
			eq(bank.floors[#bank.floors], l.Narae, "walk served")
			eq(LiftGeometry.way(bank.floors, l.MAIN, l.Narae), 1, "up from restaurant")
			eq(LiftGeometry.way(bank.floors, l.Narae, l.STREET), -1, "down to street")
		end
	end
	eq(cars, 6, "passenger cars")
end)

test("GUST: residence uses the six house cars and adds no static bank", function()
	local l = KIT.Lifts
	checkStatic(KIT)
	if not KIT.Residence.Enabled then
		eq(l.Residence, nil, "no residence stop")
		return
	end
	local stop = l.Floors[l.Residence]
	local main = Landing.height(Landing.of(KIT, l.MAIN))
	local lower = Landing.height(Landing.of(KIT, l.LOWER))
	local arrival = Landing.height(Landing.of(KIT, l.Residence))
	near(arrival, KIT.Residence.GroundY + KIT.Residence.Arrival / KIT.DataCentre.MetresPerStud, "arrival height")
	eq(stop.frame, KIT.FRAME.Residence, "residence landing")
	local number = l.Floors[l.MAIN].n + math.round((arrival - main) / (main - lower))
	eq(l.Residence, tostring(number), "house figure by elevation")
	eq(stop.n, number, "residence counter")
	local duration = LiftGeometry.ride(l, l.MAIN, l.Residence)
	eq(duration, l.RideFar, "main to residence")
	eq(LiftRead.rideNumber(l.Floors[l.MAIN].n, stop.n, 0, duration, duration), number, "counter on arrival")
	if KIT.DataCentre.Enabled then
		eq(LiftGeometry.ride(l, l.Narae, l.Residence), l.RideFar, "NARAE to residence")
		eq(LiftGeometry.ride(l, l.MAIN, l.Narae), l.RideNear, "main to NARAE")
	end
	local cars = 0
	for _, bank in LiftGeometry.banks(PLAN, l, { l.LOWER, l.MAIN, l.Residence }) do
		eq(table.find(bank.floors, l.Residence) ~= nil, not bank.service, "passenger route only")
		if not bank.service then
			cars += #bank.cars
		end
	end
	eq(cars, 6, "residence passenger cars")
	local off, changed = string.gsub(kitSrc, "(Kit%.Residence = table%.freeze%({%s*Enabled = )true", "%1false", 1)
	eq(changed, 1, "residence switch")
	local disabled = LiftFixture.new(planSrc, off).KIT
	checkStatic(disabled)
	eq(disabled.Lifts.Residence, nil, "disabled stop")
	eq(disabled.Lifts.Floors[l.Residence], nil, "disabled landing")
end)

test("GUST: local lift covers exactly both levels, aligned with the stair apron", function()
	local l, data = KIT.Lifts, KIT.DataCentre
	checkStatic(KIT)
	if not data.Enabled then
		return
	end
	local shuttle = l.Shuttle
	local taken = moonTaken()
	taken.floors[l.Narae] = true
	local valid, problems = LiftTowers.check(l.Towers, taken, CHECK)
	eq(#problems, 0, table.concat(problems, ", "))
	eq(valid[1], shuttle, "shuttle accepted")
	local bank = LiftTowers.spec(shuttle)
	eq(#bank.cars, 1, "local car")
	eq(#bank.floors, 2, "stops")
	eq(bank.tickets, false, "no NPC tickets")
	eq(bank.service, false, "no trays")
	local door = LiftTowers.doors(shuttle)[1]
	local axis, r = KIT.Building, data.LocalShaft
	near(shuttle.frame.turn, KIT.GroundHall.yaw, "upper bearing")
	near((door.face - axis.siteX) * data.MetresPerStud, data.LocalApron[1], "flush to apron")
	near((door.mid - axis.siteY) * data.MetresPerStud, (r[2] + r[4]) / 2, "centred")
	eq(door.inward, 1, "opens east")
	local shaft = LiftTowers.shafts(shuttle, { door }, l)[1]
	near((shaft.back - l.CarGap - KIT.Detail.LEAF_T - axis.siteX) * data.MetresPerStud, r[1], "rear wall")
	for i, key in bank.floors do
		local f = shuttle.floors[key]
		eq(l.Floors[key], nil, "local stop isolated")
		near(f.z + KIT.Y0, if i == 1 then data.MachineY else data.WalkY, "level")
		eq(f.en, if i == 1 then "RACKS" else "WALK", "panel")
	end
end)

test("Kit: reads no SeoulPlan: static banks, only its own teleports and no warning with one beside it", function()
	for _, plan in { towersPlan(true), seoulPlan() } do
		local kit, warnings = loadKit(plan)
		checkStatic(kit)
		onlyKitStops(kit)
		eq(#warnings, 0, "warnings")
	end
end)

test("Kit: no SeoulPlan gives static banks, only its own teleports and no warning", function()
	local kit, warnings = loadKit(nil)
	checkStatic(kit)
	onlyKitStops(kit)
	eq(#warnings, 0, "warnings")
end)

finish()
