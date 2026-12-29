--!strict
-- Run from the repo root: luau studio/build/tests/data_centre_racks.luau
-- The full equipment envelope, including couplings, is inside the planned footprint.
local R = require("../Build/DataCentreKitRacks")
local Plan = require("../Build/DataCentreLayout")
local top = Plan.heights.rows[2]
local epsilon = 1e-6 -- metres, floating-point arithmetic at shared edges
-- Use the circumscribed radius for square-section optical jackets.
local function extent(center: number, delta: number, r: number?, length: number): (number, number)
	if r == nil then
		assert(delta > 0, "Nonpositive stock dimension")
		return center - delta / 2, center + delta / 2
	end
	local radius = if r == R.FibreRadius then r * math.sqrt(2) else r
	local reach = radius * math.sqrt(math.max(0, 1 - (delta / length) ^ 2))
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

-- Follow each power drop from the bottom of its tap to a keyed roof gland.
local function checkFeed(index: number, id: string, side: number, stripe: string)
	assert(R.Feed[index] == id and R.FeedSides[index] == side, "Feed on wrong shoulder")
	local parts: { [string]: { R.Piece } } = {}
	for _, g in R.common(top) do
		parts[g.name] = g.parts
	end
	local v = side * R.Shoulder
	local tap: R.Piece? = nil
	for _, p in parts.BusPlugs do
		if p.v == v and math.abs(p.h + p.dh / 2 - (top - R.Rail)) < epsilon then
			tap = p
			break
		end
	end
	assert(tap, "Tap misses rail")
	local tile = parts[stripe][1]
	assert(tile.v == v + side * (R.Rail + tile.dv) / 2, "Bus key on wrong rail")
	assert(math.abs(tile.h + tile.dh / 2 - (top - R.TracerHeight)) < epsilon, "Tracer misses key")
	assert(R.TracerHeight < R.Rail and R.TracerWidth > tile.dv, "Tracer obstructs taps or hides behind key")
	assert(math.abs(v) + R.Rail / 2 + R.TracerWidth < R.MaintenanceV - R.End.Tongue, "Tracer reaches maintenance rail")
	local bands = parts["Sleeves" .. id]
	assert(#bands == 4 and bands[1].v * side > 0, "Missing tap key or three collars")
	local count = 0
	local last: R.Piece? = nil
	for _, p in parts.DCFeeds do
		if p.r == nil or p.v ~= v then
			continue
		end
		assert(p.dv == 0, "Power lead leaves shoulder")
		if last == nil then
			assert(math.abs(p.u - tap.u) + p.r <= tap.du / 2, "Drop outside tap")
			assert(math.abs(p.h - (tap.h - tap.dh / 2)) < epsilon, "Open tap")
		else
			assert(
				math.abs(last.u + last.du - p.u) < epsilon and math.abs(last.h + last.dh - p.h) < epsilon,
				"Open drop"
			)
		end
		last = p
		if math.abs(p.h + p.dh - R.Height) < epsilon then
			count += 1
			local band = bands[count + 1]
			assert(band.v == v and band.u == p.u + p.du, "Sleeve misses roof entry")
			local seated = false
			for _, gland in parts.Ladder do
				if gland.u == band.u and gland.v == v and gland.h == R.Height and gland.h + gland.dh >= band.h then
					seated = true
				end
			end
			assert(seated, "Missing roof gland")
			last = nil
		end
	end
	assert(count == 3 and last == nil, "Incomplete tap")
end
checkFeed(1, "A", 1, "BusKey")
checkFeed(2, "B", -1, "TrunkWhite")

-- Packing may only change how like stock is shared. Every original piece
-- must occur exactly once with the same finish. The collider stays separate.
local function checkPack(groups: { R.Group }): number
	local pending: { [R.Piece]: string } = {}
	for _, g in groups do
		for _, p in g.parts do
			pending[p] = g.finish
		end
	end
	local packed = R.pack(groups)
	for _, g in packed do
		assert(g.name ~= R.Chassis or #g.parts == 1, "Decorative stock in cabinet collider")
		for _, p in g.parts do
			assert(pending[p] == g.finish, g.name .. " duplicated stock or changed its finish")
			pending[p] = nil
		end
	end
	assert(next(pending) == nil, "Missing equipment after packing")
	return #packed
end

local function checkDetail(groups: { R.Group }, left: number, right: number, depth: number, height: number)
	checkPack(groups)
	for _, g in groups do
		for _, p in g.parts do
			local length = math.sqrt(p.du ^ 2 + p.dv ^ 2 + p.dh ^ 2)
			local a, b = extent(p.u, p.du, p.r, length)
			local back, front = extent(p.v, p.dv, p.r, length)
			local bottom, high = extent(p.h, p.dh, p.r, length)
			assert(a >= left - epsilon and b <= right + epsilon, g.name .. " exceeds reservation")
			assert(back >= -depth / 2 and front <= depth / 2, g.name .. " exceeds bay")
			assert(bottom >= -epsilon and high <= height + epsilon, g.name .. " outside equipment height")
		end
	end
end
local k = R.Plant
local cheek = R.run(Plan.rows[1], Plan.counts[1]).cheek
local function checkEnds(side: number)
	local edge, start = side * R.End.PlateDepth, -side * (cheek - R.End.PlateDepth)
	local groups = R.endTrim(side, cheek)
	checkDetail(groups, math.min(edge, start), math.max(edge, start), R.Depth, top)
	for _, main in R.Mains do
		local u, h = start, main.height
		local gland = 0
		for _, g in groups do
			for _, p in g.parts do
				if p.v == main.y and p.r == R.End.Jacket then
					assert(math.abs(p.u - u) < epsilon and math.abs(p.h - h) < epsilon, "Open water main")
					u, h = p.u + p.du, p.h + p.dh
				elseif p.v == main.y and p.r == R.End.Ring / 2 then
					assert(math.abs(p.u - u) < epsilon and p.h == 0, "Floor gland misses main")
					gland = p.dh
				end
			end
		end
		assert(h > 0 and h < gland, "Water main does not seat inside gland")
	end
end
local wall = R.Utility.Wall
assert(k.BusHeight + k.BusRadius < Plan.plant_height[2], "Headers exceed enclosure")
assert(k.FinTop < k.BusHeight - k.BusRadius, "Top fins collide with bus")
checkDetail(R.cap(), -k.PanelWidth / 2, k.PanelWidth / 2, k.PanelDepth, k.BusHeight - k.BusRadius)
assert(#R.cap()[2].parts == k.Fins, "Incomplete heat sink")
for i, side in R.Sides do
	checkEnds(side)
	local reach = k.Offset + k.ReturnPipe
	checkDetail(R.pumpReturn(side), -reach, reach, k.Pitch, Plan.plant_height[2])
	local area = Plan.plant[R.Feed[i]]
	local run = R.bank(area, -side)
	local room = (area[3][1] - area[1][1]) / 2 - wall - k.Offset
	local space = -side * (room - k.PanelWidth / 2 - k.Skin)
	assert(
		run.first - k.PanelDepth / 2 > run.start
			and run.first + (k.Cabinets - 1) * k.Pitch + k.PanelDepth / 2 < run.stop,
		"Switchgear at end wall"
	)
	checkDetail(R.switchFace(-side), math.min(space, 0), math.max(space, 0), k.Width, R.PlantTop)
	local cooling = R.bank(Plan.plant.Cooling, side)
	assert(
		cooling.first - k.Tank > cooling.start
			and cooling.first + (k.Tanks - 1) * k.Pitch + k.Tank < cooling.bench - k.CartLength / 2,
		"Tank crosses maintenance position"
	)
	assert(cooling.bench + k.CartLength / 2 < cooling.stop - k.Wheel - k.Flange, "Cart crosses header gland")
	assert(
		cooling.axis - k.Tank > Plan.plant.Cooling[1][1] + wall
			and cooling.axis + k.Tank < Plan.plant.Cooling[3][1] - wall,
		"Tank crosses enclosure"
	)
end
checkDetail(R.pumpTrim(), k.Tank - k.Offset, k.Offset - k.Tank, k.Pitch, R.PlantTop)
checkDetail(R.cartTrim(), -k.CartWidth / 2, k.CartWidth / 2, k.CartLength, k.CartHeight + R.Step)
assert(k.Pumps * k.Panel / 2 <= k.Offset - k.CartWidth / 2, "Lead bins overlap trolley")

local parts = 0
local families: { [string]: number } = {}
for _, kind in R.Kinds do
	local groups = R.common(top)
	local face = R.front(kind)
	local packed = checkPack(groups) + checkPack(face)
	for _, g in face do
		table.insert(groups, g)
	end
	local batches: { [string]: number } = {}
	local finish: { [string]: string } = {}
	local primitives = 0
	for _, g in groups do
		assert(#g.parts > 0, g.name)
		batches[g.name] = #g.parts
		finish[g.name] = g.finish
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
	assert(
		batches.CarbonBands == R.Drawers and batches.RearPilots == R.Drawers and batches.RearTabs == 5 * R.Drawers,
		"Rear drawer hardware"
	)
	assert(finish.SleevesA ~= finish.SleevesB, "Tap feeds are indistinguishable")
	assert(finish.BusKey == "Celadon" and finish.TrunkWhite == "Ceramic", "Wrong bus stripe")
	assert(finish.TrunkAccent == finish.BreakoutAccent, "Branch tracer does not match trunk")
	assert(batches.Breakouts == 3 * batches.BreakoutAccent, "Wrong branch key")
	assert(finish.SleevesA == finish.Seals1 and finish.SleevesB == finish.Seals2, "Mismatched sleeve key")
	for i = 1, R.Drawers do
		assert(batches["Ivory" .. i] == 3 * batches["Accent" .. i], "Missing parallel strands")
	end
	assert(batches[R.Chassis] == 1 and packed < #groups, "Missing body or no same-finish sharing")
	assert(parts == 0 or packed == parts, "Inconsistent prototype cost")
	parts = packed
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
	assert(math.abs(run.cheek - cheek) < epsilon, "Shared end trim misses main")
	checkDetail(R.station(top), -run.cheek, run.cheek, R.Depth, top)
	assert(math.abs(run.start + count * R.Pitch - run.stop) < epsilon, "Pitch leaves a gap at row end")
	assert(math.abs(run.middle - R.Depth / 2 - rect[2]) < epsilon, "Rear depth mismatch")
	assert(math.abs(run.middle + R.Depth / 2 - rect[4]) < epsilon, "Front depth mismatch")
	total += count
end
assert(not pcall(R.run, Plan.rows[1], Plan.counts[1] + 1), "Overfilled row accepted")
assert(not pcall(R.run, Plan.rows[1], Plan.counts[1] - 1), "Underfilled row accepted")
assert(R.Tray + R.Rail / 2 < R.Depth / 2 and R.Tray - R.Shoulder > R.Rail, "Optical and power routes overlap")
assert(R.PlantTop < Plan.plant_height[2], "Plant exceeds reservation")
print("ALL PASS", #Plan.rows, "runs", total, "cabinets", total * parts, "packed parts before legends")
