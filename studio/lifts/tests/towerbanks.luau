-- Offline tests for the Seoul towers' lift banks' rows (LiftTowerRows): the rows' optional fields (depth, path, framed,
-- panelD, bayWidth), the terrace (brief 42 answer 104: an optional third stop), and brief 64 item 21's bank per lift
-- wall: SKY GATE's core and its two legs, each leg's park stop and terraces, a rider's route from the lobby to every leg
-- terrace, every bank's plate listing the tower's stops with their banks' names (Kit.Lifts.TowerBanks) and the
-- refusals a bank meets alone; a bank's frame (brief 64 item 30.3: its turn and pivot, a turned bank's teleports, the
-- frame's refusals); a tower with no rows (brief 66 step 4: GUST's bank retired) has no bank and no problem line. The
-- fixtures are LiftFixture.luau's (s4's rows and names, the lifts below).
-- Plan.luau and Kit.luau are passed in as source text and loaded in a shim environment (as studio/lifts/tests/hud.luau
-- does). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/lifts/tests/towerbanks.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local LiftTowers = require("../LiftTowers")
local LiftTowerRows = require("../LiftTowerRows")
local LiftFixture = require("./LiftFixture")

local planSrc, kitSrc = ...
assert(planSrc ~= nil and kitSrc ~= nil, "pass Plan.luau and Kit.luau source (see the header)")
local F = LiftFixture.new(planSrc, kitSrc)
type TowerFix = LiftFixture.TowerFix
local test = F.test
local eq = F.eq
local near = F.near
local finish = F.finish
local KIT = F.KIT
local L = F.L
local CHECK = F.CHECK
local moonTaken = F.moonTaken
local ROOT_Z = F.ROOT_Z
local IDS = F.IDS
local BELOW_CHIPS = F.BELOW_CHIPS
local PLAN = F.PLAN
local TOWERS = F.TOWERS
local ROWS_CFG = F.ROWS_CFG
local SEOUL_CFG = F.SEOUL_CFG
local PITCH = F.PITCH
local FIX = F.FIX
local row = F.row
local TERRACE_Z = F.TERRACE_Z
local TERRACE_STOREY = F.TERRACE_STOREY
local towersPlan = F.towersPlan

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

-- ---------------------------------------------------------------- LiftTowerRows: a bank per wall (brief 64 item 21)
-- SKY GATE's three banks: its own (Lobby, Terrace, SkyFloor) and a bank per leg (Kit.Lifts.TowerBanks' LegA and LegB),
-- each leg's park stop and three terraces on its own wall, the -x leg's facing +x and the +x leg's facing -x (the tests'
-- own numbers: the legs' walls LEG_X off the core's, each LegPark at the sky floor's level, LegTerrace k LEG_Z times k
-- over it, the odd ones on LegA), each row's storey Kit's
local LEG_Z, LEG_X = 100, 50
local LEGS = {
	{ wall = "LegA", inward = 1, park = "LegPark1", keys = { 1, 3, 5 } },
	{ wall = "LegB", inward = -1, park = "LegPark2", keys = { 2, 4, 6 } },
}
-- the plan's SKY GATE rows with its legs' (parks: false leaves out the legs' park stops)
local function legsPlan(parks: boolean?): (any, TowerFix)
	local plan = towersPlan(true, true)
	local gate = FIX[3]
	for _, leg in LEGS do
		local t = table.clone(gate)
		t.faceX, t.inward = gate.faceX - leg.inward * LEG_X, leg.inward
		t.tpX = t.faceX + leg.inward
		local stops = {}
		if parks ~= false then
			table.insert(stops, { key = leg.park, z = gate.skyZ })
		end
		for _, k in leg.keys do
			table.insert(stops, { key = "LegTerrace" .. k, z = gate.skyZ + k * LEG_Z })
		end
		for _, stop in stops do
			local r = row(t, stop.key, stop.z)
			r.wall, r.storey = leg.wall, KIT.Lifts.TowerFloors[stop.key].storey
			plan.Towers.Lifts.SkyGate[stop.key] = r
		end
	end
	return plan, gate
end
-- SKY GATE's stops' floor keys, lowest first (by key at one level)
local function gateOrder(): { string }
	local order = { "Lobby", "Terrace", "LegPark1", "LegPark2", "SkyFloor" }
	for k = 1, 6 do
		table.insert(order, "LegTerrace" .. k)
	end
	return order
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
			eq(towers[k].directory.stops, nil, t.key .. "'s plate lists its own floors")
		end
	end
end)

test("banks: SKY GATE's core and two legs give three banks, eleven stops, every chip under SKY GATE", function()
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
		local want = { "SkyGate_" .. leg.park }
		for _, k in leg.keys do
			table.insert(want, "SkyGate_LegTerrace" .. k)
		end
		eq(table.concat(LiftTowers.keys(bank), ","), table.concat(want, ","), bank.id .. "'s stops")
		eq(bank.home, want[1], bank.id .. "'s home: its park stop, its lowest")
		eq(bank.cars.names[1], bank.id .. "Lift1", bank.id .. "'s first car")
		eq(bank.doors.face, gate.faceX - leg.inward * LEG_X, bank.id .. "'s wall")
		eq(bank.doors.inward, leg.inward, bank.id .. "'s inward")
		eq(bank.directory.en, gate.en, bank.id .. "'s plate titled with the tower")
		for _, key in want do
			local role, f = roles[string.sub(key, #"SkyGate_" + 1)], bank.floors[key]
			eq(f.label, tostring(role.storey), key .. "'s figure")
			eq(f.n, role.storey, key .. "'s counter")
			eq(f.ko .. " " .. f.en, role.ko .. " " .. role.en, key .. "'s names")
		end
	end
	local order = gateOrder()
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
	eq(#chips, 3 * #FIX + 8 + #BELOW_CHIPS, "chips: the towers', the legs', then the three below")
end)

-- the floor keys a rider reaches from start over banks: riding a bank between any two of its stops, and walking between
-- two stops at one level (the tests' own rule: the rows carry no walk, and SKY GATE's park joins its core's sky floor
-- and its legs' park stops at one level)
local function reached(banks: { LiftTowers.Tower }, start: string): { [string]: boolean }
	local seen, queue = { [start] = true }, { start }
	while #queue > 0 do
		local at = table.remove(queue)
		for _, bank in banks do
			for key, f in bank.floors do
				local here = bank.floors[at]
				local walk = false
				for _, other in banks do
					local o = other.floors[at]
					walk = walk or (o ~= nil and o.z == f.z)
				end
				if not seen[key] and (here ~= nil or walk) then
					seen[key] = true
					table.insert(queue, key)
				end
			end
		end
	end
	return seen
end

-- Catches a leg terrace no rider can reach from the lobby: a leg bank built without its park stop, or with it at a
-- level the core's bank does not stop at; and, through the negative case, a route test that would pass whatever the
-- rows (legs without park stops must leave every leg terrace out of reach).
test(
	"banks: a rider reaches every leg terrace from the lobby, changing at the park; not without the park stops",
	function()
		for _, parks in { true, false } do
			local towers, problems = LiftTowerRows.towers(legsPlan(parks), ROWS_CFG)
			eq(table.concat(problems, "; "), "", "parks " .. tostring(parks) .. ": problems")
			eq(#towers, #FIX + 2, "parks " .. tostring(parks) .. ": the towers' banks and the legs'")
			local gate = { towers[3], towers[4], towers[5] }
			local seen = reached(gate, "SkyGate_Lobby")
			for k = 1, 6 do
				eq(
					seen["SkyGate_LegTerrace" .. k] == true,
					parks,
					"LegTerrace" .. k .. " reached with parks " .. tostring(parks)
				)
			end
		end
	end
)

-- Catches a plate on a tower of several banks that lists only its own bank's stops, lists them out of level order,
-- gives a stop another bank's names or figure, or takes a bank's names from anywhere but Kit.Lifts.TowerBanks; a
-- one-bank tower's plate given a stop list; and a wall with no names there refusing its bank instead of noting it.
test("banks: every bank's plate lists the tower's every stop, lowest first, each over its bank's Kit names", function()
	local towers = LiftTowerRows.towers(legsPlan(), ROWS_CFG)
	local names = KIT.Lifts.TowerBanks
	local bankOf = { Lobby = "Core", Terrace = "Core", SkyFloor = "Core", LegPark1 = "LegA", LegPark2 = "LegB" }
	for _, leg in LEGS do
		for _, k in leg.keys do
			bankOf["LegTerrace" .. k] = leg.wall
		end
	end
	local order = gateOrder()
	for i = 3, 5 do
		local stops = towers[i].directory.stops
		assert(stops ~= nil, towers[i].id .. "'s plate lists the tower's stops")
		eq(#stops, #order, towers[i].id .. "'s stops")
		for k, key in order do
			local stop, bank = stops[k], names[bankOf[key]]
			eq(stop.key, "SkyGate_" .. key, towers[i].id .. "'s stop " .. k)
			local served = towers[3].floors[stop.key]
			for j = 4, 5 do
				if towers[j].floors[stop.key] ~= nil then
					served = towers[j].floors[stop.key]
				end
			end
			eq(stop.label .. " " .. stop.en, served.label .. " " .. served.en, stop.key .. "'s figure and names")
			eq(stop.bankKo .. " " .. stop.bankEn, bank.ko .. " " .. bank.en, stop.key .. "'s bank names")
		end
	end
	eq(towers[1].directory.stops, nil, "a one-bank tower's plate lists its own floors")
	local unnamed = legsPlan()
	for _, r in unnamed.Towers.Lifts.SkyGate do
		if r.wall == "LegB" then
			r.wall = "Leg9"
		end
	end
	local built, problems = LiftTowerRows.towers(unnamed, ROWS_CFG)
	eq(#built, #FIX + 2, "a wall with no names keeps its bank")
	eq(#problems, 1, "one problem")
	assert(string.find(problems[1], "Leg9", 1, true) ~= nil, "names the wall: " .. problems[1])
	for i = 3, 5 do
		eq(built[i].directory.stops, nil, built[i].id .. "'s plate lists its own floors")
	end
end)

-- SKY GATE's park role (brief 67 answer 2): the key its SkyFloor row's role field names, Kit.Lifts.TowerFloors' entry
-- and the crate's SKY_GARDEN (tools/rs/seoul-facades src/game/ground/stops.rs)
local GARDEN_ROLE = "SkyGarden"

-- Catches SKY GATE's core park stop reading its floor key's names (전망대 SKY DECK) when its row names the park role,
-- a park stop not reading Kit.SkyGarden.Name, the role field renaming the stop's floor key, and another tower's sky
-- stop taking the park role's names.
test(
	"roles: SKY GATE's SkyFloor row's role gives its three park stops the Sky Garden's names; NEEDLE keeps SkyFloor's",
	function()
		local plan = legsPlan()
		plan.Towers.Lifts.SkyGate.SkyFloor.role = GARDEN_ROLE
		local towers, problems = LiftTowerRows.towers(plan, ROWS_CFG)
		eq(table.concat(problems, "; "), "", "problems")
		local name, roles = KIT.SkyGarden.Name, KIT.Lifts.TowerFloors
		local park = { [3] = "SkyGate_SkyFloor", [4] = "SkyGate_LegPark1", [5] = "SkyGate_LegPark2" }
		for i, key in park do
			local f = towers[i].floors[key]
			assert(f ~= nil, towers[i].id .. " serves " .. key)
			eq(f.ko .. " " .. f.en, name.ko .. " " .. name.en, key .. "'s names, Kit.SkyGarden.Name")
		end
		local needle = towers[1].floors.Needle_SkyFloor
		eq(
			needle.ko .. " " .. needle.en,
			roles.SkyFloor.ko .. " " .. roles.SkyFloor.en,
			"NEEDLE's sky stop, SkyFloor's"
		)
		eq(
			towers[3].floors.SkyGate_SkyFloor.label,
			tostring(plan.Towers.Lifts.SkyGate.SkyFloor.storey),
			"the row's storey"
		)
	end
)

test("banks: two walls in a bank, one stop alone, a bad wall or no role refuses that bank alone", function()
	-- the row changed, its field and value (a number is added), the bank refused, the banks kept, the problem's words
	local cases: { { any } } = {
		{ "LegTerrace4", "door1Y", 1, "LegB", 1, "walls differ" },
		{ "LegTerrace4", "wall", "LegC", "LegC", 2, "one stop alone" },
		{ "LegTerrace4", "wall", "Leg-B", "Leg-B", 2, "letters and digits" },
		{ "Foo", "wall", "LegA", "LegA", 1, "no role" },
		{ "LegTerrace4", "role", "Foo", "LegB", 1, "no role" },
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

-- ---------------------------------------------------------------- the bank's frame (brief 64 item 30.3)
-- GUST's tower turn (plan degrees, counter-clockwise) and a pivot off its wall (the tests' own)
local GUST_TURN, GUST_PIVOT = 29.072, { x = 1460.116, y = 231.491 }

-- the Seoul plan with GUST's rows (only those named; nil: every one) given turn and pivot (each row its own copy)
local function turnedPlan(only: { string }?, turn: any, pivot: any): any
	local plan = towersPlan(true)
	for floorKey, r in plan.Towers.Lifts.Gust do
		if only == nil or table.find(only, floorKey) ~= nil then
			r.turn = turn
			r.pivot = if type(pivot) == "table" then table.clone(pivot) else pivot
		end
	end
	return plan
end

-- the bank named id among towers
local function bankOf(towers: { any }, id: string): any
	for _, t in towers do
		if t.id == id then
			return t
		end
	end
	error("no bank " .. id)
end

test(
	"frame: GUST's rows turned give its bank their frame, laid out as the unturned bank; rows without are unturned",
	function()
		local turned, problems = LiftTowerRows.towers(turnedPlan(nil, GUST_TURN, GUST_PIVOT), ROWS_CFG)
		eq(table.concat(problems, "; "), "", "problems")
		local plain = LiftTowerRows.towers(towersPlan(true), ROWS_CFG)
		local g, p = bankOf(turned, "Gust"), bankOf(plain, "Gust")
		eq(g.frame.turn, GUST_TURN, "the frame's turn")
		eq(g.frame.pivot.x, GUST_PIVOT.x, "the pivot's x")
		eq(g.frame.pivot.y, GUST_PIVOT.y, "the pivot's y")
		eq(p.frame, nil, "rows with neither field: no frame")
		for _, t in plain do
			eq(t.frame, nil, t.id .. ": unturned")
		end
		for _, field in { "axis", "face", "inward", "wall", "a0", "pitch", "size", "depth", "door", "height", "panel" } do
			eq(g.doors[field], p.doors[field], "doors." .. field .. " in the local layout")
		end
		for _, field in { "a0", "a1", "clad" } do
			eq(g.directory[field], p.directory[field], "directory." .. field .. " in the local layout")
		end
		for key, f in p.floors do
			eq(g.floors[key].teleport[1], f.teleport[1], key .. "'s local teleport x")
			eq(g.floors[key].teleport[2], f.teleport[2], key .. "'s local teleport y")
		end
		local valid, found = LiftTowers.check({ g }, moonTaken(), CHECK)
		eq(#valid, 1, "LiftTowers.check takes the turned bank: " .. table.concat(found, "; "))
	end
)

test("frame: a turned bank's staff teleports are its local points turned about the pivot", function()
	local turned = LiftTowerRows.towers(turnedPlan(nil, GUST_TURN, GUST_PIVOT), ROWS_CFG)
	local gust = FIX[2]
	eq(gust.key, "Gust", "the fixture's GUST")
	local c, s = math.cos(GUST_TURN * math.pi / 180), math.sin(GUST_TURN * math.pi / 180)
	local dx, dy = gust.tpX - GUST_PIVOT.x, gust.dirY - GUST_PIVOT.y
	local points = LiftTowers.teleports({ bankOf(turned, "Gust") }, TOWERS)
	eq(#points, 2, "a teleport a stop")
	for _, tp in points do
		near(tp.x, GUST_PIVOT.x + c * dx - s * dy, tp.key .. "'s world x")
		near(tp.y, GUST_PIVOT.y + s * dx + c * dy, tp.key .. "'s world y")
	end
	local plain = LiftTowers.teleports({ bankOf(LiftTowerRows.towers(towersPlan(true), ROWS_CFG), "Gust") }, TOWERS)
	for _, tp in plain do
		eq(tp.x, gust.tpX, tp.key .. ": an unturned bank's teleport x is its row's")
		eq(tp.y, gust.dirY, tp.key .. ": an unturned bank's teleport y is its row's")
	end
end)

test("frame: one row turned, a turn or a pivot alone, or two pivots refuse that bank alone", function()
	local apart = turnedPlan(nil, GUST_TURN, GUST_PIVOT)
	apart.Towers.Lifts.Gust.SkyFloor.pivot.x += 1
	-- the plan, the problem's words
	local cases: { { any } } = {
		{ turnedPlan({ "Lobby" }, GUST_TURN, GUST_PIVOT), "walls differ" },
		{ turnedPlan(nil, GUST_TURN, nil), "pivot is not a plan point" },
		{ turnedPlan(nil, nil, GUST_PIVOT), "turn is not a number" },
		{ turnedPlan(nil, tostring(GUST_TURN), GUST_PIVOT), "turn is given but is not a number" },
		{ turnedPlan(nil, GUST_TURN, { x = GUST_PIVOT.x }), "pivot is not a plan point" },
		{ apart, "walls differ" },
	}
	for _, case in cases do
		local towers, problems = LiftTowerRows.towers(case[1], ROWS_CFG)
		eq(#towers, #FIX - 1, case[2] .. ": the other towers kept")
		eq(#problems, 1, case[2] .. ": one problem")
		assert(string.find(problems[1], "Gust", 1, true) ~= nil, "names the bank: " .. problems[1])
		assert(string.find(problems[1], case[2], 1, true) ~= nil, case[2] .. ": " .. problems[1])
	end
end)

test("frame: LiftTowers.check refuses a tower whose frame is not a turn and a pivot", function()
	local g = bankOf(LiftTowerRows.towers(turnedPlan(nil, GUST_TURN, GUST_PIVOT), ROWS_CFG), "Gust")
	g.frame = { turn = GUST_TURN }
	local valid, problems = LiftTowers.check({ g }, moonTaken(), CHECK)
	eq(#valid, 0, "refused")
	assert(
		string.find(table.concat(problems, "; "), "Gust frame: pivot is not a plan point", 1, true) ~= nil,
		"names the frame: " .. table.concat(problems, "; ")
	)
end)

-- ---------------------------------------------------------------- a tower with no bank (brief 66 step 4)
-- GUST's tower bank retired: the house's lifts are its way up, so the Seoul plan gives it no Lifts rows
local NO_BANK = "Gust"

test(
	"no rows: a tower with no Lifts rows (absent or empty) has no bank, chip or problem; the others' are kept",
	function()
		local all = LiftTowerRows.towers(towersPlan(true), ROWS_CFG)
		for _, rows in { false, true } do
			local plan = towersPlan(true)
			plan.Towers.Lifts[NO_BANK] = if rows then {} else nil
			local what = if rows then "empty" else "absent"
			local towers, chips, problems = LiftTowerRows.seoul(plan, SEOUL_CFG)
			eq(table.concat(problems, "; "), "", what .. ": problems")
			eq(#towers, #FIX - 1 + #IDS, what .. ": the other towers' banks, then the lifts below")
			for _, t in towers do
				assert(t.id ~= NO_BANK, what .. ": a bank for " .. NO_BANK)
			end
			for _, t in all do
				if t.id ~= NO_BANK then
					local kept = bankOf(towers, t.id)
					eq(
						table.concat(LiftTowers.keys(kept), ","),
						table.concat(LiftTowers.keys(t), ","),
						what .. ": " .. t.id
					)
				end
			end
			local valid, found = LiftTowers.check(towers, moonTaken(), CHECK)
			eq(table.concat(found, "; "), "", what .. ": check's problems")
			eq(#valid, #FIX - 1 + #IDS, what .. ": valid banks")
			for _, chip in chips do
				assert(chip.tower == nil or chip.tower.id ~= NO_BANK, what .. ": a chip under " .. NO_BANK)
			end
			eq(#chips, 2 * (#FIX - 1) + #BELOW_CHIPS, what .. ": two chips a tower, then the three below")
		end
	end
)

finish()
