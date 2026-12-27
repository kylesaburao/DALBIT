-- Offline test of the car model (phase 5o: the pure module CarModel) against district_plan.py's own
-- car model, and of its signal schedule (CarModel.signals, CarModel.phase) against hand-worked cases. Run from the repo root:
--     luau studio/context/tests/carmodel.luau
-- It prints one line per sample and ends with the totals; it exits with an error when a sample fails.
-- SAMPLES is the output of `python3 studio/context/district_plan.py --car-samples` (paste it again after
-- the plan's cars change): x, y, h from car_state (discrete), sx, sy, sh from car_pose (smooth).
local CarModel = require("../CarModel")
local DistrictPlan = require("../DistrictPlan")

local indices = CarModel.slots(DistrictPlan.CARS)
local counts = {}
for i, car in DistrictPlan.CARS do
	counts[car.loop] = (counts[car.loop] or 0) + 1
	assert(CarModel.lookup(indices, car.loop, counts[car.loop]) == i, "audio slot must match export order")
end
assert(CarModel.lookup(indices, "unknown", 1) == nil, "unknown loop must have no hum")
local trace = {}
local function place(_, x)
	table.insert(trace, tostring(x))
end
local function show(_, visible)
	table.insert(trace, if visible then "show" else "hide")
end
local car: CarModel.Presentation = {}
for frame, visible in { false, false, true, true, false, true } do
	CarModel.present(car, visible, place, show, frame, 0, 0, 0)
end
assert(table.concat(trace, ",") == "hide,3,show,4,hide,6,show", "cars must move before reveal and hide on exit")

-- CITY-05 audit fixture: independent pairs across the 5o-19 schedule at a fixed street camera.
local SCHEDULE_SECONDS, SAMPLE_GAP = 1440, 1 / 60
local ROAD_Y = DistrictPlan.GROUND_Z + DistrictPlan.GROUND.road_z
local CAMERA_X, CAMERA_Y, CAMERA_Z = 68, ROAD_Y + 5, 200
local RANGE_SQUARED = DistrictPlan.TRAFFIC.car_range ^ 2
local model = CarModel.new(DistrictPlan)

local function sample(i: number, t: number)
	local x, y, h, s = model:pose(i, t, true)
	local distanceSquared = (x - CAMERA_X) ^ 2 + (ROAD_Y - CAMERA_Y) ^ 2 + (-y - CAMERA_Z) ^ 2
	return distanceSquared <= RANGE_SQUARED, x, y, h, s
end

-- Observe the retained output through callbacks, independently of the record's cached fields.
local function observer()
	local record: CarModel.Presentation = { visible = false }
	local shown = false
	local px, py, ph, ps
	local function step(visible: boolean, x: number, y: number, h: number, s: number)
		local places, shows = 0, 0
		local entering = visible and not shown
		local repeated = visible and shown and px == x and py == y and ph == h and ps == s
		local transition = shown ~= visible
		local function move(target, ax: number, ay: number, ah: number, arc: number)
			assert(target == record and visible and shows == 0, "unexpected placement or order")
			assert(ax == x and ay == y and ah == h and arc == s, "wrong placement arguments")
			px, py, ph, ps = ax, ay, ah, arc
			places += 1
		end
		local function reveal(target, value: boolean)
			assert(target == record and target.visible == shown and value == visible, "wrong visibility transition")
			assert(not value or places == 1, "reveal before placement")
			shown = value
			shows += 1
		end
		CarModel.present(record, visible, move, reveal, x, y, h, s)
		assert(shows == (if transition then 1 else 0) and shown == visible, "missing or duplicate transition")
		assert(not visible or (px == x and py == y and ph == h and ps == s), "stale visible pose")
		return places, visible, entering, repeated
	end
	return step
end

local function auditPlacements()
	local visibleCount, entries, repeats, calls, mismatches = 0, 0, 0, 0, 0
	for t = 0, SCHEDULE_SECONDS - 1 do
		for i in DistrictPlan.CARS do
			local step = observer()
			local warm, inRange = step(sample(i, t - SAMPLE_GAP))
			assert(warm == (if inRange then 1 else 0), "wrong initial placement count")
			local n, visible, entering, repeated = step(sample(i, t))
			visibleCount += if visible then 1 else 0
			entries += if entering then 1 else 0
			repeats += if repeated then 1 else 0
			calls += n
			if n ~= (if visible and not repeated then 1 else 0) then
				mismatches += 1
			end
		end
	end
	print(
		string.format(
			"CITY-05: %d visible, %d entries, %d repeats, %d placements",
			visibleCount,
			entries,
			repeats,
			calls
		)
	)
	assert(repeats > 0 and visibleCount > entries + repeats, "fixture needs stopped and moving samples")
	assert(mismatches == 0, "place only on entry or a change to the visible pose")
end
auditPlacements()

local first, second = observer(), observer()
assert(first(true, 1, 2, 3, 4) == 1, "initial reveal")
assert(first(true, 1, 2, 3, 4) == 0, "stopped car moved")
assert(second(true, 1, 2, 3, 4) == 1, "new car skipped")
assert(first(true, 1, 2, 3, 4) == 0, "interleaved repeat")
assert(first(true, 2, 2, 3, 4) == 1, "x change missed")
assert(first(true, 2, 3, 3, 4) == 1, "y change missed")
assert(first(true, 2, 3, 4, 4) == 1, "heading change missed")
assert(first(true, 2, 3, 4, 5) == 1, "spoke rotation missed")
assert(first(true, 2, 3, 4, 5) == 0, "stop after motion")
assert(second(true, 1, 2, 3, 4) == 0, "independent car moved")
assert(first(false, 2, 3, 4, 5) == 0, "placed on hide")
assert(first(false, 1, 2, 3, 4) == 0, "placed while hidden")
assert(first(true, 2, 3, 4, 5) == 1, "stale re-entry")
local replacement = observer()
assert(replacement(true, 2, 3, 4, 5) == 1, "replacement skipped")

local function failPlacement()
	error("placement failed")
end
local beforeRetry = #trace
assert(not pcall(CarModel.present, car, true, failPlacement, show, 7, 0, 0, 0), "expected placement failure")
CarModel.present(car, true, place, show, 7, 0, 0, 0)
assert(#trace == beforeRetry + 1 and trace[#trace] == "7", "failed placements must retry")

local TOL = 0.5 -- studs: the brief's agreement between the plan's model and the client's
local TOL_H = 0.05 -- radians of heading (a 20-stud car's ends within half a stud)

local SAMPLES = {
	{ car = 1, t = 0.0, x = 266.2614, y = 413.5000, h = 0.00000, sx = 266.3619, sy = 413.5000, sh = 0.00000 }, -- BUS bus
	{ car = 2, t = 37.3, x = -15.0113, y = -167.5000, h = -3.14159, sx = -15.1119, sy = -167.5000, sh = -3.14159 }, -- BUS bus
	{ car = 1, t = 61.25, x = 295.5000, y = -138.1485, h = -1.57080, sx = 295.5000, sy = -138.2491, sh = -1.57080 }, -- BUS bus
	{ car = 3, t = 123.45, x = 589.1153, y = 424.5000, h = 0.00000, sx = 589.3851, sy = 424.5000, sh = 0.00000 }, -- DAERO_W sedan
	{ car = 4, t = 480.2, x = -110.0326, y = 424.5000, h = 0.00000, sx = -109.6322, sy = 424.5000, sh = 0.00000 }, -- DAERO_W robotaxi
	{ car = 6, t = 1000.7, x = 182.8907, y = 424.5000, h = 0.00000, sx = 183.3717, sy = 424.5000, sh = 0.00000 }, -- DAERO_W two_seater
	{ car = 9, t = -50.3, x = 669.1826, y = -178.5000, h = -3.14159, sx = 668.9464, sy = -178.5000, sh = -3.14159 }, -- DAERO_W pod
	{ car = 12, t = 333.3, x = 209.8910, y = 424.5000, h = 0.00000, sx = 210.3717, sy = 424.5000, sh = 0.00000 }, -- DAERO_W two_seater
	{ car = 15, t = 777.7, x = 513.1969, y = -221.5000, h = 0.00000, sx = 513.3777, sy = -221.5000, sh = 0.00000 }, -- DAERO_E van
	{ car = 20, t = 12.5, x = 727.5521, y = -222.1948, h = -0.04676, sx = 727.7408, sy = -222.2724, sh = -0.05149 }, -- DAERO_E sedan
	{ car = 22, t = 1440.0, x = 358.1331, y = 797.5000, h = 3.14159, sx = 357.9533, sy = 797.5000, sh = 3.14159 }, -- RING van
	{ car = 26, t = 95.0, x = 930.2089, y = -232.5000, h = 0.00000, sx = 930.4687, sy = -232.5000, sh = 0.00000 }, -- RING sedan
	{ car = 29, t = 250.5, x = 970.5027, y = -136.7255, h = 1.56997, sx = 970.5026, sy = -136.4747, sh = 1.56999 }, -- RING sedan
	{ car = 30, t = 3.4, x = -382.9019, y = -206.3673, h = -2.02170, sx = -382.8021, sy = -206.5206, sh = -2.00866 }, -- SHUTTLE pod
	{ car = 31, t = 47.0, x = 62.7431, y = -210.5000, h = -0.00000, sx = 63.0419, sy = -210.5000, sh = -0.00000 }, -- SHUTTLE pod
	{ car = 32, t = 183.2, x = -383.6656, y = -204.1408, h = -2.14312, sx = -383.5188, sy = -204.4801, sh = -2.11582 }, -- SHUTTLE two_seater
	{ car = 33, t = 600.6, x = 63.7430, y = -210.5000, h = -0.00000, sx = 64.0419, sy = -210.5000, sh = -0.00000 }, -- SHUTTLE pod
	{ car = 36, t = 1234.5, x = 659.2789, y = 446.5000, h = -3.14159, sx = 658.9524, sy = 446.5000, sh = -3.14159 }, -- TWINS robotaxi
	{ car = 38, t = 89.9, x = 98.5691, y = 786.5000, h = 0.00000, sx = 98.6480, sy = 786.5000, sh = 0.00000 }, -- NMID pod
	{ car = 40, t = 3.3, x = 102.3830, y = -232.3898, h = 0.00509, sx = 102.5859, sy = -232.4025, sh = 0.00389 }, -- SMID two_seater
	{
		car = 5,
		t = 1761800000.25,
		x = 37.0555,
		y = -178.5000,
		h = -3.14159,
		sx = 36.8749,
		sy = -178.5000,
		sh = -3.14159,
	}, -- DAERO_W van
	{
		car = 27,
		t = 1761812345.678,
		x = 970.5000,
		y = 731.8217,
		h = 1.57080,
		sx = 970.5000,
		sy = 732.0006,
		sh = 1.57080,
	}, -- RING van
	{ car = 34, t = 1761899999.9, x = 565.1105, y = 413.5000, h = 0.00000, sx = 565.3706, sy = 413.5000, sh = 0.00000 }, -- JADE sedan
}

local passed, failed = 0, {}
local function dh(a, b)
	return math.abs((a - b + math.pi) % (2 * math.pi) - math.pi)
end
for _, q in SAMPLES do
	local x, y, h = model:pose(q.car, q.t, false)
	local sx, sy, sh = model:pose(q.car, q.t, true)
	local e = math.sqrt((x - q.x) ^ 2 + (y - q.y) ^ 2)
	local se = math.sqrt((sx - q.sx) ^ 2 + (sy - q.sy) ^ 2)
	local eh, seh = dh(h, q.h), dh(sh, q.sh)
	local ok = e <= TOL and se <= TOL and eh <= TOL_H and seh <= TOL_H
	local line = string.format(
		"car %2d t %16.3f  discrete %.4f studs %.5f rad  smooth %.4f studs %.5f rad",
		q.car,
		q.t,
		e,
		eh,
		se,
		seh
	)
	if ok then
		passed += 1
		print("PASS  " .. line)
	else
		table.insert(failed, line)
		print("FAIL  " .. line)
	end
end
-- The signal schedule. The cases are worked by hand from SIGNALS as it stands (checked first): a 60 s cycle of A,
-- B and P; A and B green 16, amber 3, all-red 1; P (the walkers) green 12, amber 6 (the flash), all-red 2. So A
-- runs 0 to 20, B 20 to 40, P 40 to 60.
local SG = DistrictPlan.SIGNALS
local shape = {}
for _, ph in SG.phases do
	table.insert(shape, string.format("%s %g %g %g", ph.name, ph.green, ph.amber, ph.allred))
end
assert(
	SG.cycle == 60 and table.concat(shape, ", ") == "A 16 3 1, B 16 3 1, P 12 6 2",
	"carmodel: SIGNALS changed; work the phase cases again"
)
local sig = CarModel.signals(DistrictPlan)
local PHASES = {
	-- phase, node offset, t, state, seconds into the phase
	{ "A", 0, 5, "green", 5 },
	{ "A", 0, 17, "amber", 17 },
	{ "A", 0, 19.5, "red", 19.5 }, -- A's all-red
	{ "A", 0, 25, "red", 25 }, -- B's turn
	{ "B", 0, 20, "green", 0 },
	{ "B", 0, 36, "amber", 16 },
	{ "P", 0, 45, "green", 5 },
	{ "P", 0, 53, "amber", 13 }, -- the walk flashes
	{ "P", 0, 59, "red", 19 }, -- P's all-red
	{ "P", 0, 10, "red", -30 }, -- before P in the cycle
	{ "P", 7, 47, "green", 0 }, -- a node 7 s on
	{ "P", 0, -5, "amber", 15 }, -- before the epoch: the cycle wraps
	{ "A", 30, 1761800075, "green", 5 }, -- a server time: 1761800000 is 20 into a cycle, so 1761800045 is 5 into A
}
for _, c in PHASES do
	local state, rel = CarModel.phase(sig, c[2], sig.phases[c[1]], c[3])
	local ok = state == c[4] and math.abs(rel - c[5]) < 1e-6
	local line =
		string.format("phase %s offset %g t %g: %s %.3f (want %s %g)", c[1], c[2], c[3], state, rel, c[4], c[5])
	if ok then
		passed += 1
		print("PASS  " .. line)
	else
		table.insert(failed, line)
		print("FAIL  " .. line)
	end
end
local nodes = 0
for id, off in sig.offsets do
	nodes += 1
	local found = false
	for _, nd in DistrictPlan.NODES do
		found = found or (nd.id == id and nd.offset == off)
	end
	assert(found, "carmodel: signals' offset for " .. id .. " is not the plan's")
end
assert(nodes == #DistrictPlan.NODES, "carmodel: signals lacks a node's offset")

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("carmodel: " .. #failed .. " failed")
end
