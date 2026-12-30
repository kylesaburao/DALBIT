--!strict
-- GUST study in the real Building frame. Machine-floor discs use the plan's
-- half-stud lattice and the full rack, stair, island and shaft reservations.
-- python3 studio/gates/luau_bundle.py studio/build/tests/data_centre.luau kit studio/npc/tests/kit.luau studio/build/Build/DataCentreNative.luau
local kitSource, stubs, nativeSource = ...
local Layout = require("../Build/DataCentreLayout")
local Plan = require("../Plan")
local Frame = require("../BuildingFrame")
local Kit = require("../../npc/tests/kitload").load(kitSource, stubs, Plan)
local D = Kit.DataCentre
local scale = D.MetresPerStud
local epsilon = 1e-8 -- metres, floating-point round-off on tangent contacts

-- Exercise the exact Edit conversion without constructing Instances.
local modules = { ["../Kit"] = Kit, ["../BuildingFrame"] = Frame, ["./DataCentreLayout"] = Layout, ["./Common"] = {} }
local chunk = assert(loadstring(nativeSource))
local env = table.clone(getfenv())
env.require = function(path: string)
	return assert(modules[path], path)
end
setfenv(chunk, env)
local native = chunk()
local c = Plan.CORE
for index, point in Layout.corePolygon do
	local corner = { { c[1], c[2] }, { c[3], c[2] }, { c[3], c[4] }, { c[1], c[4] } }
	local x, y, z = native.xyz(point[1], point[2], Layout.walkwayLevels.top)
	assert(
		math.abs(x - corner[index][1]) < epsilon and math.abs(y - corner[index][2]) < epsilon,
		"core corner " .. index
	)
	assert(math.abs(z + Kit.Building.y0 - D.WalkY) < epsilon, "upper lift datum")
end
local ox, oy, oz = native.xyz(0, 0, 0)
assert(ox == Kit.Building.plateX and oy == Kit.Building.plateY and oz + Kit.Building.y0 == D.MachineY, "floor origin")
print("PASS GUST axes, machine datum and rotated lift corners")

type Rect = { number }
local function distance(x: number, y: number, r: Rect): number
	local dx = math.max(r[1] - x, 0, x - r[3])
	local dy = math.max(r[2] - y, 0, y - r[4])
	return math.sqrt(dx * dx + dy * dy)
end
local Tables = require("../Build/DataCentreKitTables")
local Operations = require("../Build/DataCentreKitOperations")
local Suspension = require("../Build/DataCentreKitSuspension")
local Rounds = require("../../npc/DataCentreStaffRounds")
local Racks = require("../Build/DataCentreKitRacks")
local command = Tables.Command
local aisle = Plan.CLEAR_AISLE * scale
local desk = Operations.DispatchX + Operations.Dispatch.offset + Operations.Dispatch.depth / 2
assert(command.h == Layout.walkwayLevels.top and command.yaw == -90, "approach from dispatch")
assert(command.u - command.depth / 2 - desk >= aisle, "dispatch working aisle")
assert(command.u + command.depth / 2 < Suspension.GlassSide - Suspension.MullionWidth / 2, "window post")
assert(math.abs(command.v - Layout.gallery_origin[2]) + command.width / 2 < Suspension.GlassStraight, "portal returns")
local rounds = Rounds.make(Layout, Operations, Racks.Pitch, Kit.Npc.Anim)
local function staff(site: Tables.Site, du: number, dv: number)
	for _, round in rounds do
		local a, b = round.stops[1], round.stops[2]
		if a.h == site.h then
			local path = { math.min(a.u, b.u), math.min(a.v, b.v), math.max(a.u, b.u), math.max(a.v, b.v) }
			assert(distance(site.u, site.v, path) > math.sqrt(du * du + dv * dv) / 2 + aisle / 2, round.look.name)
		end
	end
	assert(site.width - site.fieldWidth >= 2 * Tables.Corner, "relief clips curved corners")
	assert(site.depth - site.fieldDepth > 2 * Tables.Legend, "legend crosses relief")
end
staff(command, command.depth, command.width)
local obstacles = table.clone(Layout.rows)
local service = { Tables.West, Tables.East }
assert(Tables.West.u < 0 and Tables.East.u > 0, "distinct west and east service bays")
for _, site in service do
	assert(site.h == 0 and site.yaw == 0, "approach from south")
	staff(site, site.width, site.depth)
	local x, y = site.width / 2, site.depth / 2
	local r = { site.u - x, site.v - y, site.u + x, site.v + y }
	local function gap(box: Rect): number
		return math.max(r[1] - box[3], box[1] - r[3], r[2] - box[4], box[2] - r[4])
	end
	for _, bay in Layout.engineering do
		assert(gap(bay) >= aisle, "engineering aisle")
	end
	for _, row in Layout.rows do
		assert(gap(row) >= aisle, "service aisle")
	end
	for _, lane in Layout.primary do
		assert(gap(lane) > 0, "primary route")
	end
	table.insert(obstacles, r)
end
print("PASS sand table aisles, staff rounds and window posts")
table.insert(obstacles, D.LocalShaft)
table.insert(obstacles, Layout.stairs)
for _, island in Layout.engineeringInstalled do
	table.insert(obstacles, island.bounds)
end
local plants: { Rect } = {}
for _, p in { Layout.plant.A, Layout.plant.B, Layout.plant.Cooling } do
	local rect = { p[1][1], p[1][2], p[3][1], p[3][2] }
	table.insert(obstacles, rect)
	table.insert(plants, rect)
end
local cabinets = 0
for _, n in Layout.counts do
	cabinets += n
end
assert(#Layout.counts == #Layout.rows and #Layout.circles == #Layout.grid.U * #Layout.grid.V, "grid cardinality")
assert(#Layout.windows == #Layout.cafes, "cafe views")
for _, pier in Layout.circles do
	local u, v, r = pier[1] :: number, pier[2] :: number, pier[3] :: number
	for _, box in obstacles do
		assert(distance(u, v, box) - r + epsilon >= Plan.CLEAR_COLUMN * scale, "pier clearance " .. tostring(pier[4]))
	end
	assert(distance(u, v, Layout.room) - r + epsilon >= Plan.CLEAR_COLUMN * scale, "room pier clearance")
end
print("PASS column clearance", #Layout.circles, #Layout.rows, cabinets)

local step = Plan.WALK_STEP * scale
local edge = Layout.perimeter[3]
local halfU, halfV = edge[1], Layout.perimeter[5][2]
local span = math.ceil(halfU / step)
local stride = 2 * span + 1
local function key(x: number, y: number): number
	return math.round(x / step) + stride * math.round(y / step)
end

local function walk(width: number)
	local radius = width * scale / 2
	local state: { [number]: boolean } = {}
	-- Rasterize just each expanded box. Round off the four corners.
	for _, r in obstacles do
		for i = math.ceil((r[1] - radius) / step), math.floor((r[3] + radius) / step) do
			for j = math.ceil((r[2] - radius) / step), math.floor((r[4] + radius) / step) do
				if distance(i * step, j * step, r) + epsilon < radius then
					state[i + stride * j] = false
				end
			end
		end
	end
	local function free(x: number, y: number): boolean
		if
			math.abs(x) > halfU - radius
			or math.abs(y) > halfV - radius
			or math.abs(x) + math.abs(y) > halfU + math.abs(edge[2]) - radius * math.sqrt(2)
		then
			return false
		end
		for _, pier in Layout.circles do
			local dx, dy = x - (pier[1] :: number), y - (pier[2] :: number)
			if dx * dx + dy * dy < ((pier[3] :: number) + radius) ^ 2 then
				return false
			end
		end
		local a, b = native.xyz(x, y, 0)
		return distance(a, b, c) * scale + epsilon >= radius
	end
	local origin = Layout.targets.stair_west
	local queue = { key(origin[1], origin[2]) }
	local offsets = { 1, -1, stride, -stride }
	local head = 1
	while head <= #queue do
		local k = queue[head]
		head += 1
		if state[k] ~= nil then
			continue
		end
		local j = math.round(k / stride)
		local i = k - stride * j
		state[k] = free(i * step, j * step)
		if state[k] then
			for _, offset in offsets do
				if state[k + offset] == nil then
					table.insert(queue, k + offset)
				end
			end
		end
	end
	local function reached(x: number, y: number): boolean
		for i = math.floor(x / step), math.ceil(x / step) do
			for j = math.floor(y / step), math.ceil(y / step) do
				if state[i + stride * j] == true then
					return true
				end
			end
		end
		return false
	end
	for name, p in Layout.targets :: { [string]: { number } } do
		assert(reached(p[1], p[2]), name)
	end
	local apron = D.LocalApron
	assert(reached((apron[1] + apron[3]) / 2, (apron[2] + apron[4]) / 2), "local lift")
	for _, plant in plants do
		local x = if plant[1] > 0 then plant[1] - radius else plant[3] + radius
		assert(reached(x, (plant[2] + plant[4]) / 2), "plant")
	end
	if width == Plan.CLEAR_AISLE then
		for _, site in service do
			assert(reached(site.u, site.v - site.depth / 2 - radius), "sand table approach")
		end
		for _, island in Layout.engineeringAccess do
			for _, p in island.seat_targets do
				assert(reached(p[1], p[2]), "engineering")
			end
		end
		for index, r in Layout.rows do
			for _, y in { r[2] - radius, r[4] + radius } do
				local hit = false
				for x = r[1], r[3], step do
					if reached(x, y) then
						hit = true
						break
					end
				end
				assert(hit, "rack face " .. index)
			end
		end
	end
	print("PASS machine reachability", width)
end
walk(Plan.CLEAR_AISLE)
walk(Plan.CLEAR_PRIMARY)
