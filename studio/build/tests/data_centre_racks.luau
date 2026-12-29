--!strict
-- Run from the repo root: luau studio/build/tests/data_centre_racks.luau
-- The full equipment envelope, including couplings, is inside the planned footprint.
local R = require("../Build/DataCentreKitRacks")
local Plan = require("../Build/DataCentreLayout")
local top = Plan.heights.rows[2]
local epsilon = 1e-6 -- metres, floating-point arithmetic at shared edges
local function extent(center: number, delta: number, r: number?): (number, number)
	if r == nil then
		assert(delta > 0, "Nonpositive stock dimension")
		return center - delta / 2, center + delta / 2
	end
	return math.min(center, center + delta) - r, math.max(center, center + delta) + r
end

local parts = 0
local families: { [string]: number } = {}
for _, kind in R.Kinds do
	local groups = R.cabinet(kind, top)
	local primitives = 0
	for _, g in groups do
		assert(#g.parts > 0, g.name)
		for _, p in g.parts do
			primitives += 1
			local left, right = extent(p.u, p.du, p.r)
			local back, front = extent(p.v, p.dv, p.r)
			local low, high = extent(p.h, p.dh, p.r)
			assert(left >= -R.Pitch / 2 and right <= R.Pitch / 2, g.name .. " crosses its neighbour")
			assert(back >= -R.Depth / 2 and front <= R.Depth / 2, g.name .. " crosses aisle line")
			assert(low >= -epsilon and high <= top + epsilon, g.name .. " leaves equipment height")
			if p.r ~= nil then
				assert(p.du ^ 2 + p.dv ^ 2 + p.dh ^ 2 > 0, g.name .. " zero-length lead")
			end
		end
	end
	assert(parts == 0 or #groups == parts, "Inconsistent prototype cost")
	parts = #groups
	families[kind] = primitives
end
assert(families[R.Family.Network] ~= families[R.Family.Compute], "Cabinet family faces should differ")
assert(families[R.Family.Storage] ~= families[R.Family.Compute], "Cabinet family faces should differ")
assert(families[R.Family.Storage] ~= families[R.Family.Network], "Cabinet family faces should differ")

local total = 0
assert(#Plan.rows == #Plan.counts, "Missing run count")
for i, rect in Plan.rows do
	local count = Plan.counts[i]
	local run = R.run(rect, count)
	assert(run.cheek > R.End.PlateDepth, "End plate projects beyond cheek")
	assert(math.abs(run.start + count * R.Pitch - run.stop) < epsilon, "Pitch leaves a gap at row end")
	assert(math.abs(run.middle - R.Depth / 2 - rect[2]) < epsilon, "Rear depth mismatch")
	assert(math.abs(run.middle + R.Depth / 2 - rect[4]) < epsilon, "Front depth mismatch")
	total += count
end
assert(not pcall(R.run, Plan.rows[1], Plan.counts[1] + 1), "Overfilled row accepted")
assert(not pcall(R.run, Plan.rows[1], Plan.counts[1] - 1), "Underfilled row accepted")
assert(R.Tray + R.Rail / 2 < R.Depth / 2 and R.Tray - R.Shoulder > R.Rail, "Optical and power routes overlap")
assert(R.PlantTop < Plan.plant_height[2], "Plant exceeds reservation")
print("ALL PASS", #Plan.rows, "runs", total, "cabinets", total * parts, "cabinet BaseParts")
