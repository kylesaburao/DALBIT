--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitShared/tests/data_centre_rack_detail.luau kit studio/npc/tests/kit.luau
-- Synthetic camera samples and operation counts only. No renderer or live streaming.
local Detail = require("../DataCentreRackDetail")
local Layout = require("../DataCentreLayout")
local Frame = require("../BuildingFrame")
local Racks = require("../../../../build/Build/DataCentreKitRacks")
local Stations = require("../../../../npc/DataCentreRobotStations")
local KitLoad = require("../../../../npc/tests/kitload")
local source, stubs = ...
local Kit = KitLoad.load(source, stubs, require("../../../../build/Plan"))
local data = Kit.DataCentre
local scale = data.MetresPerStud
local near, far = Detail.Near / scale, Detail.Far / scale

type Point = { x: number, y: number, z: number }
type Fitting = Point & { visible: boolean }
local writes, hidden = 0, 0
local state = Detail.new(scale, function(part: Fitting, visible: boolean)
	assert(part.visible ~= visible, "unchanged visibility written")
	part.visible = visible
	writes += 1
	hidden += if visible then -1 else 1
end)
local function add(part: Fitting)
	Detail.add(state, part, part.x, part.y, part.z)
end

local function tick(camera: Point): (number, number)
	writes = 0
	local checks, cells = Detail.step(state, camera.x, camera.y, camera.z)
	assert(checks <= Detail.Checks and writes <= Detail.Budget, "update exceeded its work limits")
	return checks, cells
end

local origin = { x = 0, y = 0, z = 0 }
local function single()
	local part = { x = 0, y = 0, z = 0, visible = true }
	local middle = (near + far) / 2
	add(part)
	add(part)
	assert(tick({ x = middle, y = 0, z = 0 }) == 1 and writes == 0, "duplicate or premature hide")
	tick({ x = far, y = 0, z = 0 })
	assert(part.visible, "far edge belongs to the band")
	tick({ x = middle, y = middle, z = 0 })
	assert(not part.visible, "vertical separation counts")
	tick({ x = middle, y = 0, z = 0 })
	assert(not part.visible, "hidden inside the band")
	tick({ x = near, y = 0, z = 0 })
	assert(part.visible, "wake at the near edge")
	assert(tick({ x = middle, y = 0, z = 0 }) == 0, "shorter travel than the next threshold")
	tick({ x = 0, y = 0, z = -2 * far })
	Detail.remove(state, part)
	Detail.remove(state, part)
	assert(part.visible and hidden == 0, "restore once on removal")
	part.x = -2 * far
	add(part)
	tick(origin)
	assert(not part.visible, "re-add with a new position")
	Detail.clear(state)
	assert(part.visible and hidden == 0 and tick(origin) == 0, "teardown and reuse")
end
single()

-- Remove both a checked and an unchecked fitting while one cell spans multiple
-- updates. A warp into that cell must preempt the new distant arrivals.
local function burst()
	local group: { Fitting } = {}
	for _ = 1, 2 * Detail.Budget do
		local part = { x = far * 3, y = 0, z = 0, visible = true }
		add(part)
		table.insert(group, part)
	end
	assert(hidden == 0, "all pending fittings visible")
	tick(origin)
	assert(hidden == Detail.Budget, "first batch")
	Detail.remove(state, group[1])
	Detail.remove(state, group[#group - 1])
	tick(origin)
	assert(hidden == #group - 2, "pending tail survives removal")
	for _ = 1, Detail.Budget do
		add({ x = 0, y = 0, z = 0, visible = true })
	end
	tick(group[1])
	assert(hidden == #group - 2 - Detail.Budget, "near restoration before distant hides")
	tick(origin)
	Detail.clear(state)
	assert(hidden == 0 and tick(origin) == 0, "no work outlives a cleared burst")
end
burst()

-- Use centres of the packed pipe stock as proxies for the unions' positions.
local function templates(): { Point }
	local offsets: { Point } = {}
	for _, group in Racks.pack(Racks.common(Layout.heights.rows[2])) do
		-- A sleeve and a boot per optical port, packed separately.
		local radius = group.parts[1].r
		if #group.parts == Racks.Ports * Racks.Drawers and radius ~= nil and radius ~= Racks.FibreRadius then
			local x, y, z = 0, 0, 0
			for _, p in group.parts do
				x += p.u + p.du / 2
				y += p.h + p.dh / 2
				z += p.v + p.dv / 2
			end
			local n = #group.parts
			table.insert(offsets, { x = x / n, y = y / n, z = z / n })
		end
	end
	assert(#offsets == 2, "both fibre groups packed separately")
	return offsets
end

local function world(u: number, v: number, h: number): Point
	local x, y, z = Frame.plateVectorToWorld(Kit.GroundHall, u / scale, v / scale, h / scale)
	return { x = Kit.Building.siteX + x, y = data.MachineY + y, z = -Kit.Building.siteY + z }
end
local offsets = templates()
local parts: { Fitting } = {}
for index, rect in Layout.rows do
	local count = Layout.counts[index]
	local row = Racks.run(rect, count)
	for i = 1, count do
		local u = row.start + (i - 0.5) * Racks.Pitch
		for _, offset in offsets do
			local pos = world(u + offset.x, row.middle + offset.z, offset.y)
			local part = { x = pos.x, y = pos.y, z = pos.z, visible = true }
			table.insert(parts, part)
			add(part)
		end
	end
end

local function missed(camera: Point): (number, number)
	local late, extra = 0, 0
	for _, part in parts do
		local dx, dy, dz = part.x - camera.x, part.y - camera.y, part.z - camera.z
		local squared = dx * dx + dy * dy + dz * dz
		if squared <= near * near and not part.visible then
			late += 1
		elseif squared > far * far and part.visible then
			extra += 1
		end
	end
	return late, extra
end

local function settle(camera: Point): (number, number)
	local first, steps = 0, 0
	local checks, cells = tick(camera)
	while checks > 0 do
		steps += 1
		local late = missed(camera)
		if late == 0 and first == 0 then
			first = steps
		end
		assert(steps <= math.ceil(#parts / Detail.Budget) + math.ceil(#parts / Detail.Checks), "static backlog")
		checks, cells = tick(camera)
	end
	local late, extra = missed(camera)
	assert(late == 0 and extra == 0, `unsettled camera with {late} near hidden, {extra} far visible`)
	assert(cells == 0 and writes == 0, "stationary camera revisited cells or changed visibility")
	return steps, first
end

local above = world(0, 0, Detail.Far * 2)
local startup = settle(above)
assert(hidden == #parts and startup == math.ceil(#parts / Detail.Budget), "bulk far classification")
local stops = Stations.make(Layout, Racks)
local maxNear, maxSteps, fewest, most = 0, 0, #parts, 0
for _, stop in stops do
	local camera = world(stop.u, stop.v, Racks.Height / 2)
	local steps, restored = settle(camera)
	maxNear, maxSteps = math.max(maxNear, restored), math.max(maxSteps, steps)
	fewest, most = math.min(fewest, hidden), math.max(most, hidden)
end
print(
	`{#parts} fittings, startup far {startup} ticks, {#stops} inspection warps, {fewest}..{most} hidden, near in {maxNear} ticks, settled in {maxSteps}`
)

-- Move across the floor during a full burst, then follow the reverse path
-- with the whole floor already resident. Compare every step to the two radii.
local function sweep(a: Stations.Station, b: Stations.Station, streaming: boolean)
	local checks, cells, changes, peakChecks, peakChanges = 0, 0, 0, 0, 0
	local samples = 300 -- synthetic camera steps along the line joining two halls
	local camera = world(a.u, a.v, Racks.Height / 2)
	local offset = 1
	for i = 1, samples do
		if streaming then
			for _ = 1, Detail.Budget do
				if offset > #parts then
					break
				end
				add(parts[offset])
				offset += 1
			end
		end
		local t = i / samples
		camera = world(a.u + (b.u - a.u) * t, a.v + (b.v - a.v) * t, Racks.Height / 2)
		local visits, groups = tick(camera)
		checks += visits
		cells += groups
		changes += writes
		peakChecks = math.max(peakChecks, visits)
		peakChanges = math.max(peakChanges, writes)
		local late = missed(camera)
		assert(late == 0, `moving sample {i}, {late} hidden inside the near radius`)
	end
	assert(not streaming or offset > #parts, "incomplete sweep fixture")
	local rest = settle(camera)
	print(
		`{samples} moving ticks, streaming {streaming}, {cells} cells, {checks} fits (peak {peakChecks}), {changes} writes (peak {peakChanges}), {rest} settle ticks`
	)
end
Detail.clear(state)
sweep(stops[1], stops[#stops], true)
sweep(stops[#stops], stops[1], false)
Detail.clear(state)
assert(hidden == 0, "all fittings restored")
print("PASS data centre rack detail, hysteresis, idle, streaming, camera jumps and movement")
