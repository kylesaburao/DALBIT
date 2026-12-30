--!strict
-- GUST local spot targets in upper U,V metres. Heights are above the
-- machine floor. Keep the open space between task and route pools dark.
local A = require("./DataCentreLayout")
local Rooms = require("./DataCentreKitRooms")
local Ops = require("./DataCentreKitOperations")
local Rack = require("./DataCentreKitRacks")
local Deck = require("./DataCentreDeckLayout")
local Partitions = require("./DataCentrePartitionLayout")
local Crossings = require("./DataCentrePartitionCrossings")
local TOP = A.walkwayLevels.top
local BOTH = { -1, 1 }
local Preset = table.freeze({ spot = "LiftDoorSpot", task = "Trough", dock = "CaseGlow", globe = "Lamp" })
local Fixture =
	table.freeze({ Hanji = "Hanji", Opal = "Opal", TaskLight = "TaskLight", TaskStrip = "TaskStrip", Cove = "Cove" })

-- Practical lights stay on the fixture owner's part.
export type Trim = { gain: number, reach: number }
local function trim(gain: number, reach: number): Trim
	return table.freeze({ gain = gain, reach = reach })
end
local lantern = trim(0.45, 1.8)
local Output: { [string]: Trim } = table.freeze({
	[Fixture.Hanji] = lantern,
	[Fixture.Opal] = lantern,
	[Fixture.TaskLight] = trim(0.50, 2.4),
	[Fixture.TaskStrip] = trim(0.60, 1.5),
	[Fixture.Cove] = trim(0.55, 3.6),
})

type Data = { LocalApron: Deck.Rect, LocalShaft: Deck.Rect, MetresPerStud: number }
type Plan = {
	TABLE_TOP_Z: number,
	COUNTER_Z: number,
	SEAT_Z: number,
	CLEAR_AISLE: number,
	STAIR_RISER: number,
	LIFT_DOOR_H: number,
	LOBBY_H: number,
}
export type Spot = {
	name: string,
	u: number,
	v: number,
	h: number,
	targetU: number,
	targetV: number,
	targetH: number,
	angle: number,
	reach: number,
	brightness: number,
	cool: boolean,
	shadows: boolean,
}
type Lens = { name: string, angle: number, brightness: number, cool: boolean, shadows: boolean }
local function lens(name: string, angle: number, brightness: number, cool: boolean, shadows: boolean): Lens
	return { name = name, angle = angle, brightness = brightness, cool = cool, shadows = shadows }
end

-- Tight beams on dense server fittings and console keys avoid the cost
-- of tracing each small part. Cast through the open grates only at the
-- crossings, stair flights and other changes in walking level.
local service = lens("RackFace", 46, 2, true, false)
local cable = lens("RackCable", 38, 1.85, true, false)
local sill = lens("PartitionSill", 36, 1.65, true, false)
local header = lens("BankSign", 39, 1.3, true, false)
local supply = lens("PlantDoor", 42, 1.4, true, false)
local station = lens("Mixer", 34, 1.85, false, false)
local console = lens("Keyboard", 46, 1.5, false, false)
local display = lens("Board", 46, 1.15, false, false)
local crest = lens("Crest", 40, 1.45, false, false)
local drink = lens("Dispenser", 58, 2.15, false, false)
local seat = lens("Table", 48, 1.45, false, false)
local route = lens("Crossing", 47, 1.45, true, true)
local entry = lens("Threshold", 49, 1.65, false, true)
local grate = lens(entry.name, 56, 2.2, false, true)
local rake = lens(entry.name, 62, 2.45, false, true)
local shuttle = lens(entry.name, 62, 1.95, false, true)
local step = lens("Flight", 62, 2, false, true)

-- Place the target near the middle of the falloff. The lamp's face is
-- forward, so its axis always points down to the named surface.
local function aim(
	spots: { Spot },
	spec: Lens,
	u: number,
	v: number,
	h: number,
	x: number,
	y: number,
	z: number,
	reach: number?
)
	local distance = math.sqrt((x - u) ^ 2 + (y - v) ^ 2 + (h - z) ^ 2)
	table.insert(spots, {
		name = spec.name,
		u = u,
		v = v,
		h = h,
		targetU = x,
		targetV = y,
		targetH = z,
		angle = spec.angle,
		reach = reach or distance * 1.7,
		brightness = spec.brightness,
		cool = spec.cool,
		shadows = spec.shadows,
	})
end

local function rackAim(
	spots: { Spot },
	spec: Lens,
	i: number,
	fraction: number,
	setback: number,
	height: number,
	reach: number?
)
	local row, count = A.rows[i], A.counts[i]
	local run = Rack.run(row, count)
	local u = run.start + (math.floor(count * fraction) + 0.5) * Rack.Pitch
	aim(
		spots,
		spec,
		u + Rack.TagU,
		row[4] + setback,
		A.heights.rows[2] + 0.34,
		u,
		run.middle + Rack.Face,
		height,
		reach
	)
end

-- Each bank shares a service aisle on +V. Pick a real cabinet from
-- its longest run. Stagger the selected drawers along successive banks
-- so the beams never land in the breaks at piers and cross aisles.
local function racks(spots: { Spot }): { [number]: number }
	local banks: { number } = {}
	local selected: { [number]: number } = {}
	local mount = (A.heights.rows[2] + A.walkwayLevels.lowest) / 2
	for i, r in A.rows do
		local last = banks[#banks]
		if
			last ~= nil
			and A.rows[last][4] == r[4]
			and math.sign(A.rows[last][1] + A.rows[last][3]) == math.sign(r[1] + r[3])
		then
			if A.counts[i] > A.counts[last] then
				banks[#banks] = i
			end
		else
			table.insert(banks, i)
		end
	end
	for j, i in banks do
		local fraction = 0.25 + ((j - 1) % 3) * 0.25
		selected[i] = fraction
		-- Rake the hose couplings and combs between the feed and aisle.
		rackAim(spots, service, i, fraction, 1.48, Rack.Height * 0.58, 4.1)
	end
	-- At the quarter points of each long cross aisle, pick out the
	-- bilingual end plate nearest its centreline from the open side.
	for _, side in BOTH do
		for _, v in A.grid.V do
			local best, gap = 0, math.huge
			local edge = if side < 0 then 1 else 3
			local axis = side * (A.grid.U[3] + A.grid.U[4]) / 2
			for i, r in A.rows do
				local dx = (axis - r[edge]) * side
				if dx > Rack.Pitch and dx < 4 then
					local d = math.abs((r[2] + r[4]) / 2 - v)
					if d < gap then
						best, gap = i, d
					end
				end
			end
			local r = A.rows[best]
			local y = (r[2] + r[4]) / 2
			local x = r[edge] - side * (Rack.End.PlateDepth - Rack.End.Tongue)
			aim(spots, header, x + side * 1.65, y, mount, x, y, Rack.Height - Rack.End.PlateHeight / 2)
		end
	end
	for _, area in { A.plant.A, A.plant.B, A.plant.Cooling } do
		local r = Deck.bounds(area)
		local x = if r[1] < 0 then r[3] else r[1]
		local y = (r[2] + r[4]) / 2
		aim(spots, supply, x - math.sign(x) * 1.35, y, mount, x, y, Rack.Utility.Head * 0.72)
	end
	return selected
end

-- A single rake across the upper fibre comb and cabinet edges. Only
-- long banks have room for a separate pool opposite a service beam.
local LONG_RUN = 18 -- metres of cabinet frontage
local function cables(spots: { Spot }, selected: { [number]: number })
	for i, count in A.counts do
		local serviceAt = selected[i]
		if serviceAt ~= nil and count * Rack.Pitch < LONG_RUN then
			continue
		end
		local fraction = if serviceAt == nil then (2 + i % 3) / 6 elseif serviceAt < 0.5 then 0.75 else 0.25
		rackAim(spots, cable, i, fraction, 1.4, Rack.drawer(3))
	end
end

-- The stair rest sits in the flight pool. Elsewhere throw across the
-- closed seam without leaf shadows, from just outside the drive face.
local function sills(spots: { Spot })
	for _, runs in { Partitions.runs, Crossings.runs } do
		for _, run in runs do
			for _, gate in run.gates do
				local offset = if run.alongU and gate.floor == 0 then Partitions.HalfDepth else 0
				local x, y = Partitions.uv(run, gate.station, offset)
				local u, v = Partitions.uv(run, gate.station, offset + 0.4)
				local drop = math.min(gate.head - gate.floor - 0.12, 2.3)
				aim(spots, sill, u, v, gate.floor + drop, x, y, gate.floor, drop * 1.5)
			end
		end
	end
end

local function operations(spots: { Spot }, work: number)
	local mount = Ops.CapLift - Ops.CapHeight / 2 - 0.04
	local mid = A.gallery_origin[2]
	-- The short task throw from the upper bezel ends above the floor.
	local bezel = Ops.DispatchX + Ops.MonitorOffset - Ops.MonitorDepth / 2 - Ops.ScreenDepth
	local high = TOP + work + Ops.MonitorLift + Ops.MonitorHeight / 2
	local keys = Ops.DispatchX - Ops.KeyboardSetback
	for i = 1, Rooms.DeskCount do
		local y = mid + (i - (Rooms.DeskCount + 1) / 2) * Rooms.DispatchPitch
		for _, s in BOTH do
			local v = y + s * Rooms.DispatchSeat
			aim(spots, console, bezel - 0.03, v, high, keys, v, TOP + work + Ops.Keybed + Ops.KeyHeight, 1.38)
		end
	end
	local lining = Ops.WallX + Ops.WallDepth / 2 + Ops.WallRelief
	local plaque = lining + Ops.PlaqueDepth
	aim(spots, crest, plaque + 1.28, mid, mount, plaque, mid, TOP + Ops.CaseLift, 2.9)
	local wall = lining + Ops.CaseDepth + Ops.DisplayDepth
	for _, s in BOTH do
		local v = mid + s * Ops.CaseOffset
		aim(spots, display, wall + 1.55, v, mount, wall, v, TOP + Ops.CaseLift)
	end
	for _, access in A.engineeringAccess do
		local v = access.seat_back_y + Rooms.ChairDepth / 2 + Ops.BackDepth + Rooms.ConsoleOffset + Ops.MixerY
		for _, p in access.seat_targets do
			aim(spots, station, p[1], v - 1.1, 3.65, p[1], v, Ops.Mat + work + Ops.WellRise)
		end
	end
end

local function lounges(spots: { Spot }, work: number, counter: number, low: number)
	for i, cafe in A.cafes do
		local bay = Rooms.Lounges[i]
		local a = math.rad(cafe.yaw)
		local c, s = math.cos(a), math.sin(a)
		local function localSpot(spec: Lens, x: number, y: number, z: number, offset: number)
			local u = cafe.anchor[1] + c * x - s * y
			local v = cafe.anchor[2] + s * x + c * y
			aim(spots, spec, u - s * offset, v + c * offset, TOP + Rooms.Canopy - 0.1, u, v, TOP + z)
		end
		local m = bay.machine
		localSpot(drink, m.x, m.y + Rooms.MachineDepth / 2, Rooms.Station.Head, 1.8)
		for _, side in BOTH do
			if #bay.stools > 0 then
				localSpot(seat, side * Rooms.BarX, Rooms.BarY, counter, 0.52)
			elseif #bay.crescents > 0 then
				local p = bay.crescents[if side < 0 then 1 else 2]
				localSpot(seat, p.x, p.y, low, 0.88)
			elseif #bay.tables > 0 then
				local p = bay.tables[if side < 0 then 1 else #bay.tables]
				localSpot(seat, p.x, p.y, low, 0.88)
			else
				localSpot(seat, side * Rooms.LibraryX, Rooms.LibraryY + 0.35, work, 0.55)
			end
		end
	end
end

local function routes(spots: { Spot }, data: Data, plan: Plan)
	-- The four longitudinal runs meet the two outer walks and both
	-- cross links. Use the deck centre lines, clear of the hanger rods.
	local decks = A.walkwayDecks
	local function centre(r: Deck.Rect, axis: number): number
		return (r[axis] + r[axis + 2]) / 2
	end
	local function pool(u: number, v: number, z: number)
		aim(spots, route, u, v + 0.45, z + 4.2, u, v, z)
	end
	for _, column in { 10, 13, 16, 19 } do
		for _, row in { 1, 4, 11, 15 } do
			pool(centre(decks[column], 1), centre(decks[row], 2), TOP)
		end
	end
	for _, row in { 1, 2, 4 } do
		pool(centre(decks[row], 1), centre(decks[row], 2), TOP)
	end
	for _, cafe in A.cafes do
		local x, y = cafe.entry[1], cafe.entry[2]
		-- From W2's seating the deep +U faces hide the ties. Rake them
		-- from just inside the right guard, keeping the sill in the cone.
		if cafe.wall == 2 then
			local inset = 0.28
			local u = x + cafe.clear / 2 - inset
			aim(spots, rake, u, y + 0.18, TOP + 2.58, x - 0.18, y + 1.22, TOP, 5.95)
			continue
		end
		local yaw = math.rad(cafe.yaw)
		local du, dv = -math.sin(yaw), math.cos(yaw)
		aim(spots, grate, x + du * 0.25, y + dv * 0.25, TOP + Rooms.Canopy, x + du * 1.1, y + dv * 1.1, TOP)
	end
	for _, s in BOTH do
		local y = A.gallery_origin[2] + s * A.gallery.passage * 2
		local portal = if s < 0 then A.room[2] else A.room[4]
		aim(spots, entry, 0, y, TOP + Rooms.Lintel - 0.12, 0, portal, TOP)
	end
	-- Aim in from the rotated passenger apron and the stair shuttle.
	for _, p in A.doorThresholds do
		aim(spots, entry, p[1] + 0.85, p[2] - 1.47, TOP + Rooms.Canopy, p[1], p[2], TOP + 0.72)
	end
	-- Both stop signs and sills share a beam. Centre it on the shaft,
	-- since the landing widens on the call panel side of the doors.
	local apron, shaft = data.LocalApron, data.LocalShaft
	local door = centre(shaft, 2)
	local head = (plan.LIFT_DOOR_H + (plan.LOBBY_H - plan.LIFT_DOOR_H) / 4) * data.MetresPerStud
	for _, z in { 0, TOP } do
		aim(spots, shuttle, centre(apron, 1) - 0.3, door, z + 4.78, shaft[3], door, z + head, 6.9)
	end
	for _, p in { A.targets.fire, A.targets.service } do
		pool(p[1], p[2], 0)
	end
	-- Both slopes get their own beam. Throw down the rake from the
	-- higher side to include the rest and first tread in each pool.
	local v = centre(A.stairs, 2)
	local scale = data.MetresPerStud
	local flights = Deck.flights(A.landing, A.stairs, TOP, plan.STAIR_RISER * scale, plan.CLEAR_AISLE * scale)
	for _, f in flights do
		local u = (f.start + f.finish) / 2
		local z = (f.top + f.bottom) / 2
		aim(
			spots,
			step,
			u - math.sign(f.finish - f.start) * 0.72,
			v,
			z + 5.1,
			u - math.sign(f.finish - f.start) * 0.43,
			v,
			z
		)
	end
	for _, foot in { A.targets.stair_east, A.targets.stair_west } do
		pool(foot[1], foot[2], 0)
	end
	pool(centre(A.landing, 1), v, TOP)
end

local function build(data: Data, plan: Plan): { Spot }
	local spots: { Spot } = {}
	local work = plan.TABLE_TOP_Z * data.MetresPerStud
	local selected = racks(spots)
	operations(spots, work)
	lounges(spots, work, plan.COUNTER_Z * data.MetresPerStud, plan.SEAT_Z * data.MetresPerStud + 0.1)
	routes(spots, data, plan)
	cables(spots, selected)
	sills(spots)
	return spots
end

return table.freeze({ build = build, Preset = Preset, Fixture = Fixture, Output = Output })
