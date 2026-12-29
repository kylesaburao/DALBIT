--!strict
-- Run from the repo root: luau studio/build/tests/data_centre_racks.luau
-- The full equipment envelope, including couplings, is inside the planned footprint.
local R = require("../Build/DataCentreKitRacks")
local Plan = require("../Build/DataCentreLayout")
local top = Plan.heights.rows[2]
local epsilon = 1e-6 -- metres, floating-point arithmetic at shared edges
local function extent(center: number, delta: number, r: number?, length: number): (number, number)
	if r == nil then
		assert(delta > 0, "Nonpositive stock dimension")
		return center - delta / 2, center + delta / 2
	end
	local reach = r * math.sqrt(math.max(0, 1 - (delta / length) ^ 2))
	return math.min(center, center + delta) - reach, math.max(center, center + delta) + reach
end

-- The near pull and its two shoulders reserve their whole box. Even the bend
-- of the lowest fibre and the far return hose must clear it.
local function checkPulls(groups: { R.Group })
	local pulls: { R.Piece } = {}
	for _, g in groups do
		if g.name == "Handles" then
			pulls = g.parts
		end
	end
	assert(#pulls > 0, "Missing drawer pulls")
	for _, g in groups do
		if
			string.match(g.name, "^ThermalLoop")
			or string.match(g.name, "^Ivory")
			or string.match(g.name, "^Accent")
			or g.name == "Seals1"
			or g.name == "Seals2"
		then
			for _, p in g.parts do
				local length = math.sqrt(p.du ^ 2 + p.dv ^ 2 + p.dh ^ 2)
				local left, right = extent(p.u, p.du, p.r, length)
				local back, front = extent(p.v, p.dv, p.r, length)
				local low, high = extent(p.h, p.dh, p.r, length)
				for _, pull in pulls do
					assert(
						left > pull.u + pull.du / 2
							or right < pull.u - pull.du / 2
							or back > pull.v + pull.dv / 2
							or front < pull.v - pull.dv / 2
							or low > pull.h + pull.dh / 2
							or high < pull.h - pull.dh / 2,
						g.name .. " hits pull"
					)
				end
			end
		end
	end
end
checkPulls(R.common(top))

local parts = 0
local families: { [string]: number } = {}
for _, kind in R.Kinds do
	local groups = R.common(top)
	for _, g in R.front(kind) do
		table.insert(groups, g)
	end
	local batches: { [string]: number } = {}
	local primitives = 0
	for _, g in groups do
		assert(#g.parts > 0, g.name)
		batches[g.name] = #g.parts
		for _, p in g.parts do
			primitives += 1
			local length = math.sqrt(p.du ^ 2 + p.dv ^ 2 + p.dh ^ 2)
			local left, right = extent(p.u, p.du, p.r, length)
			local back, front = extent(p.v, p.dv, p.r, length)
			local low, high = extent(p.h, p.dh, p.r, length)
			assert(left >= -R.Pitch / 2 and right <= R.Pitch / 2, g.name .. " crosses its neighbour")
			assert(back >= -R.Depth / 2 and front <= R.Depth / 2, g.name .. " crosses aisle line")
			assert(low >= -epsilon and high <= top + epsilon, g.name .. " leaves equipment height")
			if p.r ~= nil then
				assert(p.du ^ 2 + p.dv ^ 2 + p.dh ^ 2 > 0, g.name .. " zero-length lead")
			end
		end
	end
	for _, key in { "Cages", "Connectors", "Inserts", "StrainRelief", "FibreIDs" } do
		assert(batches[key] == R.Drawers * R.Ports, key)
	end
	assert(batches.Separators == R.Drawers * (R.Ports + 1), "Comb gaps")
	assert(batches.NumberPlates == R.Drawers, "Comb tag count")
	for i = 1, R.Drawers do
		assert(batches["Ivory" .. i] == 3 * batches["Accent" .. i], "Missing parallel strands")
	end
	assert(parts == 0 or #groups == parts, "Inconsistent prototype cost")
	parts = #groups
	families[kind] = primitives
end
assert(families[R.Family.Network] ~= families[R.Family.Compute], "Cabinet family faces should differ")
assert(families[R.Family.Storage] ~= families[R.Family.Compute], "Cabinet family faces should differ")
assert(families[R.Family.Storage] ~= families[R.Family.Network], "Cabinet family faces should differ")

assert(R.id(1) == "A01" and R.id(#Plan.rows) == "H11", "Floor study row numbering")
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
