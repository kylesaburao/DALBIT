--!strict
-- Run the python3 studio/gates/luau_bundle.py command in residence93.luau.
-- The combined construction-frame fixture catches clearances lost when the
-- separate furniture, portal, ceiling, structure and retained packages meet.
local Plan = require("../Build/Residence93Plan")
local Floor = require("../Build/ResidenceFloorsPlan")
local Upper = require("../Build/Residence93StructurePlan")
local Names = require("../Build/Residence93Names")
local Door = require("../ResidenceDoor")
local Vacuum = require("../../services/ReplicatedStorage/DalbitShared/ResidenceVacuum")
local Staff = require("../../services/ReplicatedStorage/DalbitShared/ResidenceStaff")
local Service = require("../../services/ReplicatedStorage/DalbitShared/ResidenceService")
local Attendant = require("./residence93_service")
type Native = typeof(require("../Build/ResidenceNative"))

-- Half extents w,d along (c,s) and its perpendicular. Keep the rotation
-- for diagonal chairs and island faces. Inclined hardware uses its enclosing
-- upright prism. Vertical cylinders use their actual radius.
type Volume = {
	u: number,
	v: number,
	c: number,
	s: number,
	w: number,
	d: number,
	lo: number,
	hi: number,
	round: boolean,
}
type Box = Volume & { p: BasePart, moving: boolean? }
type Row = { [number]: { Box } }
type Scene = {
	N: Native,
	floor: number,
	head: number,
	aisle: number,
	tol: number,
	grid: { [number]: Row },
	seats: { Box },
	doors: Instance,
	fit: Instance,
	columns: Instance,
	origin: CFrame,
	failures: { string },
}

-- A plumb wedge ends at its bevel. The fourth Y,Z corner of its rectangular
-- bounding box projects past that end, into the turn at each flight.
local function wedge(p: BasePart, a: Vector3, x: Vector3, y: Vector3, z: Vector3): Box
	local function extent(i: number, j: number, k: number): (number, number)
		local half = math.abs(i)
		local low = math.min(j + k, -j + k, -j - k) - half
		local high = math.max(j + k, -j + k, -j - k) + half
		return (low + high) / 2, (high - low) / 2
	end
	local u, w = extent(x.X, y.X, z.X)
	local v, d = extent(-x.Z, -y.Z, -z.Z)
	local h, r = extent(x.Y, y.Y, z.Y)
	return {
		p = p,
		u = a.X + u,
		v = -a.Z + v,
		c = 1,
		s = 0,
		w = w,
		d = d,
		lo = a.Y + h - r,
		hi = a.Y + h + r,
		round = false,
	}
end

local function measured(scene: Scene, p: BasePart): Box
	local scale = scene.N.MetresPerStud
	local cf = scene.origin:ToObjectSpace(p.CFrame)
	local a = cf.Position * scale
	local x, y, z = cf.RightVector, cf.UpVector, cf.LookVector
	local h = p.Size * (scale / 2)
	if p:IsA("WedgePart") then
		return wedge(p, a, x * h.X, y * h.Y, z * -h.Z)
	end
	local axis = if math.abs(x.Y) <= math.abs(z.Y) then x else z
	local base = math.sqrt(axis.X ^ 2 + axis.Z ^ 2)
	local c, s = axis.X / base, -axis.Z / base
	local function extent(i: number, j: number): number
		return math.abs(i * x.X - j * x.Z) * h.X + math.abs(i * y.X - j * y.Z) * h.Y + math.abs(i * z.X - j * z.Z) * h.Z
	end
	local height = math.abs(x.Y) * h.X + math.abs(y.Y) * h.Y + math.abs(z.Y) * h.Z
	local round = p:IsA("Part") and tostring(p.Shape) == "Enum.PartType.Cylinder" and math.abs(x.Y) == 1
	return {
		p = p,
		u = a.X,
		v = -a.Z,
		c = c,
		s = s,
		w = if round then h.Y else extent(c, s),
		d = if round then h.Y else extent(-s, c),
		lo = a.Y - height,
		hi = a.Y + height,
		round = round,
	}
end

local function span(b: Volume, c: number, s: number): number
	if b.round then
		return b.w
	end
	return math.abs(c * b.c + s * b.s) * b.w + math.abs(s * b.c - c * b.s) * b.d
end

local function point(b: Volume, u: number, v: number): number
	local x, y = u - b.u, v - b.v
	if b.round then
		return math.sqrt(x * x + y * y) - b.w
	end
	local dx = math.max(0, math.abs(x * b.c + y * b.s) - b.w)
	local dy = math.max(0, math.abs(y * b.c - x * b.s) - b.d)
	return math.sqrt(dx * dx + dy * dy)
end

local function crosses(a: Volume, b: Volume, tol: number): boolean
	if a.hi <= b.lo + tol or a.lo >= b.hi - tol then
		return false
	end
	if a.round then
		return point(b, a.u, a.v) < a.w - tol
	end
	if b.round then
		return point(a, b.u, b.v) < b.w - tol
	end
	local u, v = a.u - b.u, a.v - b.v
	local function overlaps(c: number, s: number): boolean
		return math.abs(u * c + v * s) < span(a, c, s) + span(b, c, s) - tol
	end
	return overlaps(a.c, a.s) and overlaps(-a.s, a.c) and overlaps(b.c, b.s) and overlaps(-b.s, b.c)
end

local function describe(b: Box): string
	local x, y = span(b, 1, 0), span(b, 0, 1)
	return string.format(
		"%s U%.3f..%.3f V%.3f..%.3f H%.3f..%.3f",
		b.p:GetFullName(),
		b.u - x,
		b.u + x,
		b.v - y,
		b.v + y,
		b.lo,
		b.hi
	)
end

-- One bin per ring width. A fitting that spans several bins is visited
-- just once per query and tested at its actual orientation.
local function cell(x: number): number
	return math.floor(x / Plan.ringWidth)
end

local function add(scene: Scene, b: Box)
	local dx, dy = span(b, 1, 0), span(b, 0, 1)
	for i = cell(b.u - dx), cell(b.u + dx) do
		local row: Row = scene.grid[i] or {}
		scene.grid[i] = row
		for j = cell(b.v - dy), cell(b.v + dy) do
			local list = row[j] or {}
			row[j] = list
			table.insert(list, b)
		end
	end
end

local function nearby(scene: Scene, u0: number, v0: number, u1: number, v1: number, check: (Box) -> ())
	local seen: { [Box]: boolean } = {}
	for i = cell(u0), cell(u1) do
		local row = scene.grid[i]
		if row == nil then
			continue
		end
		for j = cell(v0), cell(v1) do
			local list = row[j]
			if list == nil then
				continue
			end
			for _, b in list do
				if not seen[b] then
					seen[b] = true
					check(b)
				end
			end
		end
	end
end

local function clear(scene: Scene, label: string, volume: Volume, solidOnly: boolean?, ignore: Instance?)
	local x, y = span(volume, 1, 0), span(volume, 0, 1)
	nearby(scene, volume.u - x, volume.v - y, volume.u + x, volume.v + y, function(b)
		if
			b.p:IsDescendantOf(scene.doors)
			or (ignore and (b.p == ignore or b.p:IsDescendantOf(ignore)))
			or (solidOnly and not b.p.CanCollide and not b.moving and not b.p:IsA("Seat"))
		then
			return
		end
		if crosses(volume, b, scene.tol) then
			table.insert(scene.failures, label .. " blocked by " .. describe(b))
		end
	end)
end

local function rect(scene: Scene, label: string, u0: number, v0: number, u1: number, v1: number, level: number?)
	local bottom = level or scene.floor
	assert(u1 > u0 and v1 > v0, label)
	clear(scene, label, {
		u = (u0 + u1) / 2,
		v = (v0 + v1) / 2,
		lo = bottom,
		hi = bottom + scene.head,
		c = 1,
		s = 0,
		w = (u1 - u0) / 2,
		d = (v1 - v0) / 2,
		round = false,
	})
end

-- A segment's distance to an oriented box is zero for an intersection.
-- Otherwise the closest pair includes an endpoint or a projected corner.
local function gap(b: Box, a: { number }, z: { number }): number
	local du, dv = z[1] - a[1], z[2] - a[2]
	local function distance(u: number, v: number): number
		local t = math.clamp(((u - a[1]) * du + (v - a[2]) * dv) / (du * du + dv * dv), 0, 1)
		return math.sqrt((u - a[1] - t * du) ^ 2 + (v - a[2] - t * dv) ^ 2)
	end
	if b.round then
		return distance(b.u, b.v) - b.w
	end
	local centreU, centreV = (a[1] + z[1]) / 2 - b.u, (a[2] + z[2]) / 2 - b.v
	local function inside(c: number, s: number): boolean
		return math.abs(centreU * c + centreV * s) <= span(b, c, s) + math.abs(du * c + dv * s) / 2
	end
	if inside(b.c, b.s) and inside(-b.s, b.c) and inside(-dv, du) then
		return 0
	end
	local best = math.min(point(b, a[1], a[2]), point(b, z[1], z[2]))
	for _, x in { -b.w, b.w } do
		for _, y in { -b.d, b.d } do
			best = math.min(best, distance(b.u + b.c * x - b.s * y, b.v + b.s * x + b.c * y))
		end
	end
	return best
end

local function route(
	scene: Scene,
	label: string,
	stations: { { number } },
	width: number,
	closed: boolean,
	level: number?,
	ignore: Instance?,
	height: number?
)
	local half, minimum = width / 2, math.huge
	local floor = level or scene.floor
	local count = if closed then #stations else #stations - 1
	for i = 1, count do
		local a, z = stations[i], stations[i % #stations + 1]
		local function check(b: Box)
			if (not closed and b.p:IsDescendantOf(scene.doors)) or (ignore and b.p:IsDescendantOf(ignore)) then
				return
			end
			if b.hi <= floor + scene.tol or b.lo >= floor + (height or scene.head) then
				return
			end
			local separation = gap(b, a, z)
			minimum = math.min(minimum, separation)
			if separation < half - scene.tol then
				table.insert(scene.failures, `{label} leg {i} radius {separation} at {describe(b)}`)
			end
		end
		nearby(
			scene,
			math.min(a[1], z[1]) - half,
			math.min(a[2], z[2]) - half,
			math.max(a[1], z[1]) + half,
			math.max(a[2], z[2]) + half,
			check
		)
	end
	print(label, count, "segments including rounded corners, nearest face", minimum, "m")
end

-- From the open bedroom threshold to the front of the narrower dressing
-- doorway. The passage bends around the bath, foot bench and TV spine.
local function dressing(scene: Scene)
	local function sensor(name: string): Box
		local door = scene.doors:FindFirstChild(name)
		assert(door and door:IsA("Model") and door.PrimaryPart, name)
		return measured(scene, door.PrimaryPart)
	end
	local entry, wardrobe = sensor("Bedroom04"), sensor("Wardrobe04")
	route(scene, "04 dressing approach", {
		{ entry.u, entry.v },
		{ entry.u, 35.45 },
		{ -24.225, 37.25 },
		{ -24.225, 39.6 },
		{ -24.09, 40.05 },
		{ -23.4, 40.75 },
		{ -23.26, 42.05 },
		{ -22.866, 43.42 },
		{ wardrobe.u, 43.42 },
	}, scene.aisle, false)
end

-- Include every cabinet stroke and the occupied bench in both approaches.
-- A 90-degree opening, hinged at either edge, fits inside a rectangle one
-- bezel diameter deep with the full door thickness added on each side.
local function laundry(scene: Scene)
	local room = Plan.rooms.DressingEast
	local suites = assert(scene.fit:FindFirstChild("Suites"))
	local fitted = assert(suites:FindFirstChild(suites.Name))
	local primary = assert(fitted:FindFirstChild(Names.Room.Primary))
	local group = assert(primary:FindFirstChild("Dressing"))
	local west, east, north = math.huge, -math.huge, -math.huge
	local wardrobe, towels, front = -math.huge, math.huge, -math.huge
	for _, model in group:GetChildren() do
		local top = model:FindFirstChild("Counter")
		local high = top and top:IsA("BasePart") and measured(scene, top).hi > scene.head
		for _, p in model:GetDescendants() do
			if not p:IsA("BasePart") then
				continue
			end
			local b = measured(scene, p)
			if b.u < room.u0 then
				continue
			end
			local x, y = span(b, 1, 0), span(b, 0, 1)
			if model.Name == "Bench" then
				west, east = math.min(west, b.u - x), math.max(east, b.u + x)
				north = math.max(north, b.v + y)
			elseif model.Name == "Coats" then
				wardrobe = math.max(wardrobe, b.u + x)
			elseif model.Name == "Towels" then
				assert(top and top:IsA("BasePart"), "missing towel cabinet top")
				if high then
					towels = math.min(towels, b.u - x)
				else
					front = math.max(front, b.v + y)
				end
			end
		end
	end
	local rig = scene.N.Kit.Profile.Display.Rig
	local shoulders = (rig.UpperTorso.X + 2 * rig.LeftHand.X) * scene.N.MetresPerStud
	local entry = room.v1 - Plan.typical / 2
	assert(west - wardrobe >= shoulders and towels - east >= shoulders, "primary dressing side clearances")
	assert(entry - north >= scene.aisle and front > room.v0, "primary dressing turning space")
	rect(scene, "coat access", wardrobe, front, west, entry)
	rect(scene, "dressing entry", wardrobe, north, towels, entry)
	for _, name in { "Washer", "Dryer" } do
		local model = assert(group:FindFirstChild(name))
		local function box(key: string): Box
			local p = model:FindFirstChild(key)
			assert(p and p:IsA("BasePart"), key)
			return measured(scene, p)
		end
		local body, rim, drum = box("Housing"), box("Bezel"), box("Drum")
		local radius = span(rim, 1, 0)
		local start = body.v + span(body, 0, 1)
		local face = drum.v + span(drum, 0, 1)
		local edge = radius + face - start
		local finish = face + 2 * radius
		assert(radius > span(drum, 1, 0) and rim.v > start and face > rim.v, name .. " faces aisle")
		assert(entry - finish >= scene.aisle and finish > front, name .. " loading depth")
		clear(scene, name .. " opening", {
			u = rim.u,
			v = (start + finish) / 2,
			c = 1,
			s = 0,
			w = edge,
			d = (finish - start) / 2,
			lo = rim.lo,
			hi = rim.hi,
			round = false,
		}, false, model)
		rect(scene, name .. " loading and linen access", east, face, towels, entry)
		print(
			name,
			"sweep width/depth, standing width/depth, coat access",
			2 * edge,
			finish - start,
			towels - east,
			entry - finish,
			west - wardrobe
		)
	end
end

local function piers(scene: Scene)
	local minimum = math.huge
	local reserve = scene.N.Kit.Plan.CLEAR_COLUMN * scene.N.MetresPerStud
	for _, pier in scene.N.Plan.Piers do
		local model = assert(scene.columns:FindFirstChild(pier.name))
		local plinth = assert(model:FindFirstChild("Plinth"))
		assert(plinth:IsA("BasePart"))
		local p = measured(scene, plinth)
		assert(p.round and math.abs(p.w - pier.r) < scene.tol, pier.name)
		local radius = p.w + reserve
		nearby(scene, p.u - radius, p.v - radius, p.u + radius, p.v + radius, function(b)
			if
				not b.p:IsDescendantOf(scene.fit)
				or b.hi <= scene.floor + scene.tol
				or b.lo >= scene.floor + scene.head
			then
				return
			end
			local separation = point(b, p.u, p.v) - p.w
			minimum = math.min(minimum, separation)
			if separation < reserve - scene.tol then
				table.insert(scene.failures, `{pier.name} clearance {separation} at {describe(b)}`)
			end
		end)
	end
	print(#scene.N.Plan.Piers, "piers, nearest added fitting", minimum, "m")
end

local function entrances(scene: Scene)
	local count = 0
	for _, w in Plan.walls do
		for _, d in w.doors do
			local at = if w.alongV then w.at else d.centre
			local station = if w.alongV then d.centre else w.at
			local width, depth = d.width / 2, Door.Depth * scene.N.MetresPerStud / 2
			if d.leaves > 0 then
				local portal = assert(scene.doors:FindFirstChild(d.name))
				assert(portal:IsA("Model") and portal.PrimaryPart, d.name)
				local sensor = measured(scene, portal.PrimaryPart)
				at, station = sensor.u, sensor.v
			end
			local x, y = if w.alongV then depth else width, if w.alongV then width else depth
			rect(
				scene,
				"approach " .. d.name,
				at - x,
				station - y,
				at + x,
				station + y,
				if w.base > 0 then w.base else nil
			)
			count += 1
		end
	end
	print(count, "doorways, both approaches")
	local v = Plan.rooms.Garden.v1
	local depth = Door.Depth * scene.N.MetresPerStud / 2
	rect(scene, "breakfast to garden", 52, v - depth, 57, v + depth)
	local south = Plan.rooms.Garden.v0
	route(scene, "garden around salon end", {
		{ 54.5, south + 1.5 },
		{ 48, south + 1.5 },
		{ 48, south - 1.5 },
		{ 54.5, south - 1.5 },
	}, scene.aisle, false)
	local finishes = assert(scene.fit:FindFirstChild("Finishes"))
	local floors = assert(finishes:FindFirstChild("Floors"))
	for _, group in { "Daily", "Garden" } do
		local field = assert(floors:FindFirstChild(group))
		local found = false
		local u, station = 54.5, v + (if group == "Daily" then 1 else -1) * Plan.typical / 4
		for _, p in field:GetDescendants() do
			if p:IsA("BasePart") then
				local b = measured(scene, p)
				if point(b, u, station) <= Floor.joint and math.abs(b.hi - Floor.top) <= scene.tol then
					found = true
					break
				end
			end
		end
		assert(found, group .. " missing floor in open crossing")
	end
	local sills = assert(floors:FindFirstChild("Thresholds"))
	for _, p in sills:GetDescendants() do
		if p:IsA("BasePart") then
			assert(gap(measured(scene, p), { 52, v }, { 57, v }) >= Plan.typical / 2, "orphaned breakfast sill")
			assert(gap(measured(scene, p), { 52, south }, { 57, south }) >= Plan.typical / 2, "orphaned salon sill")
		end
	end
end

local function stairs(scene: Scene)
	local w = scene.aisle / 2
	for name, f in Upper.flights do
		local a = if f.low > 0 then 0 else -scene.aisle
		local rise = (f.high - f.low) / f.rises
		local function strip(start: number, finish: number, h: number)
			local u, v = f.u + f.du * start, f.v + f.dv * start
			local x, y = f.u + f.du * finish, f.v + f.dv * finish
			local du, dv = math.abs(f.dv) * w, math.abs(f.du) * w
			rect(scene, name, math.min(u, x) - du, math.min(v, y) - dv, math.max(u, x) + du, math.max(v, y) + dv, h)
		end
		if a < 0 then
			strip(a, 0, scene.floor)
		end
		for i = 1, f.rises - 1 do
			strip((i - 1) * Upper.going, i * Upper.going, f.low + i * rise)
		end
	end
	local deck, turn, g = Upper.decks, Upper.landing, Upper.guard
	local bridge = deck.garden
	rect(scene, "garden turns", bridge[1] + g, bridge[2] + g, bridge[3] - g, bridge[4] - g, Upper.level)
	local library = deck.library
	rect(
		scene,
		"library arrival",
		-Upper.reading.half,
		library[2] + g,
		library[3] - g,
		Upper.reading.v - Upper.reading.depth / 2,
		Upper.level
	)
	rect(scene, "retreat turn", turn[1] + g, turn[2], turn[3] - g, turn[4], Upper.flights.outward.high)
	local private = deck.retreat
	rect(scene, "sitting to stairs", private[1] + g, private[2] + g, Upper.void[3], Upper.void[2])
	rect(
		scene,
		"retreat arrival",
		private[1] + g,
		private[2] + g,
		Upper.void[3] + scene.aisle,
		Upper.void[2] - g,
		Upper.level
	)
end

local function galleries(scene: Scene)
	local hall, half = scene.N.Plan.Hall, scene.N.Plan.AxisWidth / 2
	local west, south = -math.huge, -math.huge
	for _, m in scene.fit:GetDescendants() do
		local rill = m.Name == "WaterGarden"
		if not rill and m.Name ~= "EveningOverHan" then
			continue
		end
		for _, p in m:GetDescendants() do
			if not p:IsA("BasePart") then
				continue
			end
			local b = measured(scene, p)
			if b.lo >= scene.floor + scene.head then
				continue
			end
			if rill then
				west = math.max(west, b.u + span(b, 1, 0))
			else
				south = math.max(south, b.v + span(b, 0, 1))
			end
		end
	end
	assert(west > -math.huge and south > -math.huge, "missing rill or gallery artwork")
	rect(scene, "west gallery", west, -half, hall[8][1], half)
	rect(scene, "south gallery", -half, south, half, hall[1][2])
	rect(scene, "east gallery", hall[3][1], -half, Plan.faceU, half)
	rect(scene, "north gallery", -half, hall[5][2], half, Upper.decks.library[2])
	print("gallery width", half * 2, "m to west rill, south artwork, east glass and north library")
end

local function sitting(scene: Scene)
	local support = Upper.void[3]
	local side = Upper.void[4]
	local edge = -math.huge
	local structure = assert(scene.fit:FindFirstChild("Structure"))
	nearby(scene, support, side, support + Upper.guard, side + Upper.guard, function(b)
		if
			b.p:IsDescendantOf(structure)
			and b.lo < scene.head
			and b.hi > scene.floor
			and math.abs(b.u - support) <= span(b, 1, 0) + scene.tol
			and math.abs(b.v - side) <= span(b, 0, 1) + scene.tol
		then
			edge = math.max(edge, b.u + span(b, 1, 0))
		end
	end)
	assert(edge > support, "missing return support")
	rect(scene, "primary sofa aisle", edge, Upper.void[2], edge + scene.aisle, Upper.decks.retreat[4])
end

local function occupants(scene: Scene)
	local kit, scale = scene.N.Kit, scene.N.MetresPerStud
	local rig = kit.Profile.Display.Rig
	local torso, head = rig.UpperTorso * scale, rig.Head * scale
	local thigh = rig.LeftUpperLeg * scale
	local high = (kit.Plan.AVATAR_H - kit.ClubLife.StrideHipHeight) * scale
	for _, seat in scene.seats do
		local label = describe(seat)
		local function body(lo: number, hi: number, size: Vector3): Box
			local volume = table.clone(seat)
			volume.lo, volume.hi = seat.hi + lo, seat.hi + hi
			volume.w, volume.d = size.X / 2, size.Z / 2
			clear(scene, label, volume, true)
			return volume
		end
		local trunk = body(0, high - head.Y, torso)
		local skull = body(high - head.Y, high, head)
		-- Flat seats project both upper legs forward. Lounging and sleeping
		-- pads use the bent or extended poses in Residence93Pose.
		local pose = seat.p:GetAttribute(Names.Attr.Kind)
		if pose == Names.Pose.Sit or pose == Names.Pose.WC or pose == nil then
			local legs = table.clone(seat)
			legs.w, legs.d = thigh.X, thigh.Y / 2
			legs.lo, legs.hi = seat.hi, seat.hi + thigh.Z
			legs.u -= seat.s * legs.d
			legs.v += seat.c * legs.d
			clear(scene, label, legs, true)
			add(scene, legs)
		end
		add(scene, trunk)
		add(scene, skull)
	end
	print(#scene.seats, "occupied seats with simultaneous torsos, heads and seated thigh clearance")
end

-- Read the dry face of the fitted screen and the room-side ends of each
-- open aperture. A lining only counts as a screen if it is solid and the
-- opaque courses below it cover the same width down to the floor.
type Point = { number }
local function child(parent: Instance, name: string): Instance
	return assert(parent:FindFirstChild(name), parent:GetFullName() .. " missing " .. name)
end

local function fireplace(scene: Scene, room: Instance, stone: Box)
	local front = stone.v + span(stone, 0, 1)
	local centre = child(child(room, "LacquerTable"), "Centre")
	assert(centre:IsA("BasePart"), "tea table top")
	local top = measured(scene, centre)
	local tea = top.v - span(top, 0, 1) - front
	local fire = child(room, "LinearHearth")
	local edge, pier, seat = math.huge, math.huge, math.huge
	for _, p in scene.N.Plan.Piers do
		pier = math.min(pier, point(stone, p.u, p.v) - p.r)
	end
	local sofa = child(room, "Sofa")
	for _, p in room:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		if p.Name == "BoundEdge" then
			local band = measured(scene, p)
			if band.v > stone.v and math.abs(band.u - stone.u) < stone.w then
				edge = math.min(edge, band.v - span(band, 0, 1) - front)
			end
		elseif p.Parent == fire then
			clear(scene, p.Name, measured(scene, p), false, fire)
		elseif p:IsA("Seat") and p.Parent == sofa then
			local cushion = measured(scene, p)
			if math.abs(cushion.u - stone.u) < scene.tol then
				seat = cushion.v - front
			end
		end
	end
	assert(seat > tea and seat < math.huge and tea > 0, "plinth and centre seat share an axis")
	assert(edge > scene.tol and edge < 0.1, "hearth close to rug binding")
	print("Hearth rug / table / sofa seat / pier clearances, m", edge, tea, seat, pier)
end

-- Leave each wing chair on the outer side. Ignore only that occupied
-- seat on the transfer to the adjacent standing position. The walk from
-- there must clear every seat, the tea service and the complete hearth.
local function lounge(scene: Scene)
	local suites = child(child(scene.fit, "Suites"), "Suites")
	local room = child(child(suites, Names.Room.Primary), "Bedchamber")
	local plinth = child(child(room, "LinearHearth"), "Stone")
	assert(plinth:IsA("BasePart"), "hearth plinth")
	local stone = measured(scene, plinth)
	fireplace(scene, room, stone)
	local rig, scale = scene.N.Kit.Profile.Display.Rig, scene.N.MetresPerStud
	local width = math.max(rig.Head.X, rig.UpperTorso.X) * scale
	local count = 0
	local left, right = { 45.45, 38 }, { 49, 38 }
	print("Fireside seated transfer and exit sweep diameter, m", width)
	for _, b in scene.seats do
		local chair = b.p.Parent
		if not chair or chair.Parent ~= room or chair.Name ~= "Chair" then
			continue
		end
		count += 1
		local west = b.u < stone.u
		local label = if west then "West fireside" else "East fireside"
		local aisle = if west
			then { { 44.45, 41.5 }, { 43.6, 41.3 }, { 43.6, 39.8 }, { 44.98, 38.45 }, left }
			else { { 49.7, 40.58 }, { 50.1, 40.1 }, { 50.1, 38.45 }, right }
		route(scene, label .. " transfer", { { b.u, b.v }, aisle[1] }, width, false, nil, chair)
		route(scene, label .. " exit", aisle, width, false)
	end
	assert(count == 2, "wing chairs")
	route(scene, "Hearth rear passage", { left, right }, scene.aisle, false)
end

local function partition(scene: Scene, name: string): Box
	local model = child(child(scene.fit, "Architecture"), name)
	local p = child(model, "Lining")
	assert(p:IsA("BasePart") and p.CanCollide and p.Transparency == 0, name)
	local wall = measured(scene, p)
	local layers: { Box } = {}
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part.Transparency == 0 then
			table.insert(layers, measured(scene, part))
		end
	end
	table.sort(layers, function(a, b)
		return a.lo < b.lo
	end)
	local top = scene.floor
	for _, b in layers do
		assert(
			b.lo <= top + scene.tol
				and math.abs(b.u - wall.u) + span(wall, 1, 0) <= span(b, 1, 0) + scene.tol
				and math.abs(b.v - wall.v) + span(wall, 0, 1) <= span(b, 0, 1) + scene.tol,
			name .. " gap in screen"
		)
		top = math.max(top, b.hi)
	end
	assert(top >= scene.head, name .. " short screen")
	wall.hi = top
	return wall
end

local function jambs(scene: Scene, name: string, target: Box): { Point }
	for _, w in Plan.walls do
		for _, d in w.doors do
			if d.name ~= name then
				continue
			end
			local u, v = if w.alongV then w.at else d.centre, if w.alongV then d.centre else w.at
			local half = d.width / 2
			if d.leaves > 0 then
				local model = child(scene.doors, name)
				assert(model:IsA("Model") and model.PrimaryPart, name)
				local sensor = measured(scene, model.PrimaryPart)
				u, v = sensor.u, sensor.v
				half = if w.alongV then span(sensor, 0, 1) else span(sensor, 1, 0)
			end
			if w.alongV then
				u += math.sign(target.u - u) * w.depth / 2
				return { { u, v - half }, { u, v + half } }
			end
			v += math.sign(target.v - v) * w.depth / 2
			return { { u - half, v }, { u + half, v } }
		end
	end
	error("unbuilt threshold " .. name)
end

local function shielded(screen: Box, a: Point, b: Point): boolean
	local x, y = span(screen, 1, 0), span(screen, 0, 1)
	local i, j = if x < y then 1 else 2, if x < y then 2 else 1
	local centre, axis = if x < y then screen.u else screen.v, if x < y then screen.v else screen.u
	local face = centre + math.sign(a[i] - centre) * math.min(x, y)
	local t = (face - a[i]) / (b[i] - a[i])
	return t > 0 and t < 1 and math.abs(a[j] + t * (b[j] - a[j]) - axis) <= math.max(x, y)
end

local function corners(b: Box): { Point }
	local x, y = span(b, 1, 0), span(b, 0, 1)
	return { { b.u - x, b.v - y }, { b.u - x, b.v + y }, { b.u + x, b.v - y }, { b.u + x, b.v + y } }
end

local function reading(scene: Scene)
	local f, ring, spec = Upper.flights.library, Plan.ring[1][2], Plan.screens
	local v = f.v - scene.aisle / 2
	route(scene, "library to stair", { { 0, ring }, { 0, v }, { f.u, v } }, scene.aisle, false)
	for _, side in { -spec.side, spec.side } do
		route(scene, "outer reading seats", { { side, ring }, { side, f.v - scene.aisle } }, scene.aisle, false)
	end
	local panels = child(child(scene.fit, "Architecture"), "LibraryScreens")
	for _, p in panels:GetChildren() do
		assert(p:IsA("BasePart") and p.Anchored and not p.Locked and p.Transparency == 0, p.Name)
		local b = measured(scene, p)
		assert(b.lo >= Floor.top - scene.tol and b.hi <= spec.height + scene.tol, p.Name)
		assert(b.v - span(b, 0, 1) >= ring + Plan.ringWidth / 2 - scene.tol, "partition in ring")
		local x, y = span(b, 1, 0), span(b, 0, 1)
		nearby(scene, b.u - x, b.v - y, b.u + x, b.v + y, function(other)
			if not other.p:IsDescendantOf(panels) and crosses(b, other, scene.tol) then
				table.insert(scene.failures, "library screen clips " .. describe(other))
			end
		end)
	end
end

local function fern(scene: Scene)
	local portal = child(scene.doors, "FernStudy")
	assert(portal:IsA("Model") and portal.PrimaryPart, "Fern pocket")
	local entry = measured(scene, portal.PrimaryPart)
	local approach = { entry.u, entry.v + 1.15 }
	route(scene, "Fern study to bookcase and sofa", {
		{ entry.u, entry.v },
		approach,
		{ -61.58, approach[2] },
		{ -61.58, 33.18 },
	}, scene.aisle, false)
	route(scene, "Fern writing chair", { approach, { -57.59, 30.6 } }, scene.aisle, false)
	route(scene, "Fern alcove to archive", {
		{ -61.58, 33.18 },
		{ -60.2, 33 },
		{ -58.2, 35 },
		{ -57.92, 37.99 },
		{ -56.11, 39.54 },
	}, scene.aisle, false)
end

-- Clip an eye ray against the wall, door and deck members in their fitted axes.
local function crossesStock(b: Box, a: Point, goal: Point): boolean
	local enter, leave = 0, 1
	local function slab(start: number, delta: number, half: number): boolean
		if delta == 0 then
			return math.abs(start) <= half
		end
		local lo, hi = (-half - start) / delta, (half - start) / delta
		enter = math.max(enter, math.min(lo, hi))
		leave = math.min(leave, math.max(lo, hi))
		return enter < leave
	end
	local x, y = a[1] - b.u, a[2] - b.v
	local dx, dy = goal[1] - a[1], goal[2] - a[2]
	return slab(x * b.c + y * b.s, dx * b.c + dy * b.s, b.w)
		and slab(y * b.c - x * b.s, dy * b.c - dx * b.s, b.d)
		and slab(a[3] - (b.hi + b.lo) / 2, goal[3] - a[3], (b.hi - b.lo) / 2)
end

-- Trace the view of each reader, seated and standing, from the ground
-- floor axis and both ends of the stair with the moving panels closed.
local function libraryView(scene: Scene)
	local library = child(child(child(scene.fit, "East"), "NorthRooms"), Names.Room.Library)
	local upper, study = child(library, "UpperReadingRoom"), child(library, "SharedStudy")
	local structure = child(child(child(scene.fit, "Structure"), "LibraryGallery"), "StudyFloor")
	local wall = child(child(scene.fit, "Architecture"), "ReadingRoom")
	local door = child(scene.doors, "UpperReading")
	local kit, scale = scene.N.Kit, scene.N.MetresPerStud
	local eye = scene.head - kit.Profile.Display.Rig.Head.Y * scale / 2
	local deck, opening = Upper.decks.library, Upper.reading
	local face: { Box } = {}
	nearby(scene, deck[1], Upper.study[2], deck[3], deck[4], function(b)
		local p = b.p
		if
			(
				p:IsDescendantOf(structure)
				or p.Parent == structure.Parent
				or p:IsDescendantOf(wall)
				or p:IsDescendantOf(door)
			)
			and p.Transparency == 0
			and b.hi > Upper.level - (scene.N.Plan.Arrival - scene.N.Plan.Ring.bottom)
			and b.lo < Upper.roof
		then
			table.insert(face, b)
		end
	end)
	local stair = Upper.flights.library
	local origins = {
		{ stair.u, deck[2] + Upper.guard, Upper.level + eye },
		{ stair.u, stair.v - scene.aisle / 2, scene.floor + eye },
		{ 0, Plan.rooms.Library.v0, scene.floor + eye },
	}
	local shown = 0
	local lowEye, highRim = math.huge, -math.huge
	for _, seat in scene.seats do
		if seat.p:IsDescendantOf(upper) or seat.p:IsDescendantOf(study) then
			assert(Upper.inReading(seat.u, seat.v), "reader outside the private zone")
			local seated = seat.hi + eye - kit.ClubLife.StrideHipHeight * scale
			if seat.p:IsDescendantOf(study) then
				lowEye = math.min(lowEye, seated)
			end
			for _, height in { seated, Upper.level + eye } do
				local goal = { seat.u, seat.v, height }
				for _, start in origins do
					local blocked = false
					for _, b in face do
						if crossesStock(b, start, goal) then
							blocked = true
							break
						end
					end
					assert(blocked, "visible reader from " .. tostring(start[2]) .. " " .. describe(seat))
					shown += 1
				end
			end
		end
	end
	assert(shown == 18 * #origins, "missing upper reading seats")
	print("library entrance and stair to seated and standing readers", shown, "blocked sightlines")
	for index = 1, 5 do
		local lamp = child(child(study, "Place" .. index), "Lantern")
		for _, part in lamp:GetDescendants() do
			if part:IsA("BasePart") then
				highRim = math.max(highRim, measured(scene, part).hi)
			end
		end
	end
	assert(lowEye - highRim >= 0.07 and highRim > Upper.level, "shared desk lamp crosses reader sightline")
	print("shared desk minimum seated eye, highest lamp and clear margin", lowEye, highRim, lowEye - highRim)
	local turn = (deck[2] + opening.v) / 2
	local pass = opening.v + opening.depth / 2 + scene.aisle / 2
	route(scene, "stair through door and behind occupied study places", {
		{ Upper.flights.library.u, turn },
		{ 0, turn },
		{ 0, pass },
		{ -3.4, pass },
		{ -3.4, 30.22 },
		{ 3.4, 30.22 },
		{ 3.4, 36.12 },
		{ -3.4, 36.12 },
	}, scene.aisle, false, Upper.level)
end

-- Check the actual combined geometry against retained stair, chairs,
-- furniture and both layers of overhead finishes.
local function studyFit(scene: Scene)
	local structure = child(child(child(scene.fit, "Structure"), "LibraryGallery"), "StudyFloor")
	local lights = child(child(scene.fit, "Finishes"), "Lights")
	local trays, gapBelow = 0, math.huge
	for _, p in structure:GetChildren() do
		assert(p:IsA("BasePart"))
		local b = measured(scene, p)
		local x, y = span(b, 1, 0), span(b, 0, 1)
		nearby(scene, b.u - x, b.v - y, b.u + x, b.v + y, function(other)
			if not other.p:IsDescendantOf(structure) and crosses(b, other, scene.tol) then
				table.insert(scene.failures, "study " .. p.Name .. " clips " .. describe(other))
			end
		end)
	end
	for _, p in lights:GetChildren() do
		if p:IsA("BasePart") and p.Name == "Tray" then
			local tray = measured(scene, p)
			if
				math.abs(tray.u) < scene.tol
				and math.abs(math.abs(tray.v - Upper.desk.v) - Upper.desk.row) < scene.tol
			then
				assert(
					math.abs(tray.hi - Upper.roof + scene.N.Kit.Detail.BRASS_LINE_D * scene.N.MetresPerStud) < scene.tol,
					"tray off ceiling"
				)
				gapBelow = math.min(gapBelow, Upper.study[3] - Upper.guard - span(tray, 1, 0))
				trays += 1
			end
		end
	end
	assert(trays == 2 and gapBelow > scene.aisle, "study lighting")
	print("coves above study rows", trays, "nearest side wall", gapBelow)
end

-- Unfold the fixture across each vanity's east-facing glass. Extremes
-- along the mirror occur at corners of the fixture and jamb endpoints.
-- If the full cone reaches the glass, the return must also screen the
-- fixture from the entire mirror. No rendered reflection is assumed.
local function reflection(entries: { Point }, screen: Box, mirror: Box, target: Box): boolean
	local glass = mirror.u + span(mirror, 1, 0)
	local left, right = mirror.v - span(mirror, 0, 1), mirror.v + span(mirror, 0, 1)
	local lo, hi = math.huge, -math.huge
	local covered = true
	for _, p in corners(target) do
		if p[1] <= glass then
			continue
		end
		covered = covered and shielded(screen, { glass, left }, p) and shielded(screen, { glass, right }, p)
		for _, q in entries do
			assert(q[1] > glass, "door behind vanity")
			local bounce = q[2] + (p[2] - q[2]) * (glass - q[1]) / (2 * glass - q[1] - p[1])
			lo, hi = math.min(lo, bounce), math.max(hi, bounce)
		end
	end
	return covered or hi < left or lo > right
end

local function verifyView(scene: Scene, openings: { Point }, screen: Box, group: Instance, mirrors: { Box })
	local count = 0
	for _, p in group:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		count += 1
		local b = measured(scene, p)
		assert(screen.hi >= b.hi - scene.tol, describe(b) .. " rises above privacy screen")
		for _, q in openings do
			for _, t in corners(b) do
				if not shielded(screen, q, t) then
					table.insert(scene.failures, `{describe(b)} visible from {q[1]}, {q[2]} toward {t[1]}, {t[2]}`)
				end
			end
		end
		for _, glass in mirrors do
			if not reflection(openings, screen, glass, b) then
				table.insert(scene.failures, describe(b) .. " reflected via " .. describe(glass))
			end
		end
	end
	assert(count > 0, "missing privacy target " .. group.Name)
end

local function privacy(scene: Scene)
	local room = Names.Room
	local hall = child(child(scene.fit, "East"), "HallCorners")
	local south = child(scene.fit, "South")
	local function wc(parent: Instance, name: string, screenName: string)
		local screen = partition(scene, screenName)
		local entries = jambs(scene, name, screen)
		local mirrors: { Box } = {}
		for _, piece in child(parent, "LitVanity"):GetDescendants() do
			if piece:IsA("BasePart") and piece:HasTag(Names.Tag.Mirror) then
				local face = scene.origin:ToObjectSpace(piece.CFrame).LookVector
				assert(
					face.X > 0 and math.abs(face.Z) * piece.Size.X * scene.N.MetresPerStud < scene.tol,
					name .. " vanity facing"
				)
				table.insert(mirrors, measured(scene, piece))
			end
		end
		assert(#mirrors > 0, name .. " missing mirror")
		verifyView(scene, entries, screen, child(parent, "ElectronicBidet"), mirrors)
		if name == room.WC4 then
			verifyView(scene, entries, screen, child(parent, "RainEnclosure"), mirrors)
			verifyView(scene, entries, screen, child(parent, "Bath"), mirrors)
		end
	end
	wc(child(hall, room.WC1), room.WC1, "ArrivalReturn")
	wc(child(hall, room.WC2), room.WC2, "DailyReturn")
	wc(child(south, room.WC3), room.WC3, "PowderReturn")
	wc(child(child(child(scene.fit, "Wellness"), room.WC4), "SpaWashroom"), room.WC4, "SpaReturn")
	local screen = partition(scene, "LobbyScreen")
	local entries = jambs(scene, "Piano", screen)
	local archV = (entries[1][2] + entries[2][2]) / 2
	-- Follow the open arch, turn between the sofa and screen, then
	-- reach the record lounge door at the west end of the bar.
	local records = jambs(scene, "Records", screen)
	local recordsV = (records[1][2] + records[2][2]) / 2
	route(scene, "piano to records", {
		{ entries[1][1] + scene.aisle, archV },
		{ 1.3, archV },
		{ 0.95, -25.73 },
		{ -0.27, -26.79 },
		{ -0.6, -27.58 },
		{ -0.6, recordsV },
		{ records[1][1], recordsV },
	}, scene.aisle, false)
	local bar = child(south, room.Bar)
	verifyView(scene, entries, screen, child(bar, "StoneCounter"), {})
	verifyView(scene, entries, screen, child(bar, "Spirits"), {})
	local stools = 0
	for _, m in bar:GetChildren() do
		if m.Name == "CounterChair" then
			verifyView(scene, entries, screen, m, {})
			stools += 1
		end
	end
	assert(stools > 0, "missing bar seats")
	print("privacy: four shared washrooms, mirrors and the piano arch")
end

-- Convert the rigid strokes back from button space, as the server does.
-- Include the closed face. Retain each stroke in the index for the next
-- moving drawer and for the route, seat and pier checks.
local function travel(scene: Scene, button: BasePart)
	local ref = child(button, Names.Ref.Target)
	assert(ref:IsA("ObjectValue") and ref.Value, button:GetFullName())
	local target = ref.Value
	local delta = button:GetAttribute(Names.Attr.Travel) :: Vector3
	local move = scene.origin:VectorToObjectSpace(button.CFrame:VectorToWorldSpace(delta)) * scene.N.MetresPerStud
	local du, dv = move.X, -move.Z
	local distance = math.sqrt(du ^ 2 + dv ^ 2)
	assert(distance > 0 and math.abs(move.Y) < scene.tol, button:GetFullName())
	local c, s = du / distance, dv / distance
	local pieces = target:GetDescendants()
	if target:IsA("BasePart") then
		table.insert(pieces, target)
	end
	for _, p in pieces do
		if not p:IsA("BasePart") then
			continue
		end
		local b = measured(scene, p)
		local sweep: Box = {
			p = p,
			u = b.u + du / 2,
			v = b.v + dv / 2,
			c = c,
			s = s,
			w = span(b, c, s) + distance / 2,
			d = span(b, -s, c),
			lo = b.lo,
			hi = b.hi,
			round = false,
			moving = true,
		}
		local x, y = span(sweep, 1, 0), span(sweep, 0, 1)
		nearby(scene, sweep.u - x, sweep.v - y, sweep.u + x, sweep.v + y, function(other)
			if other.p == target or other.p:IsDescendantOf(target) then
				return
			end
			if crosses(sweep, other, scene.tol) then
				table.insert(scene.failures, "sweep " .. describe(sweep) .. " enters " .. describe(other))
			end
		end)
		add(scene, sweep)
	end
end

local function cabinets(scene: Scene)
	local count = 0
	local slide = Names.Slide
	for _, p in scene.fit:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		local kind = p:GetAttribute(Names.Attr.Kind)
		if kind == slide.Drawer or kind == slide.Cabinet or kind == slide.Wardrobe or kind == slide.ShowerDoor then
			travel(scene, p)
			count += 1
		end
	end
	assert(count > 0, "no cabinet controls")
	print(count, "cabinet, wardrobe, drawer and shower door strokes")
end

-- Test the entire pass and turn envelope, including closed doors and
-- low trim that clears a walker. The slab stays continuous outside the
-- measured openings for the three bathing wells.
local function vacuums(scene: Scene, low: { Box })
	for _, piece in low do
		add(scene, piece)
	end
	for _, path in Vacuum.Routes do
		local sweep: Volume = {
			u = path.u,
			v = path.v,
			c = math.cos(path.yaw),
			s = math.sin(path.yaw),
			w = path.limit + Vacuum.Pitch / 2 + Vacuum.Reach,
			d = Vacuum.HalfWidth,
			lo = Floor.top,
			hi = Vacuum.Height,
			round = false,
		}
		local x, y = span(sweep, 1, 0), span(sweep, 0, 1)
		nearby(scene, path.u - x, path.v - y, path.u + x, path.v + y, function(b)
			if crosses(sweep, b, scene.tol) then
				table.insert(scene.failures, path.name .. " vacuum hits " .. describe(b))
			end
		end)
		for _, basin in Upper.basins do
			local rim = Upper.rim(basin)
			assert(
				path.u + x < rim[1] or path.v + y < rim[2] or path.u - x > rim[3] or path.v - y > rim[4],
				path.name .. " vacuum crosses a basin"
			)
		end
		print("Dry vacuum sweep", path.name, sweep.w * 2, "by", sweep.d * 2, "m")
	end
end

-- Sweep a full turning circle around the attendant on every leg. Check the
-- cupboard shell itself independently, including non-colliding joinery.
local function staff(scene: Scene, root: Folder)
	local folder = assert(root:FindFirstChild(Service.Root), "service cupboards")
	for _, round in Staff.rounds do
		local case = assert(folder:FindFirstChild(round.name), round.name)
		for _, p in case:GetChildren() do
			assert(p:IsA("BasePart"), p.Name)
			clear(scene, round.name .. " " .. p.Name, measured(scene, p), false, case)
		end
		-- No turn inside the dock. The straight exit starts at the two
		-- contacts, with the round end of the sweep tangent to that plane.
		local home = round.home
		local c, s = math.cos(home.yaw), math.sin(home.yaw)
		local width = Attendant.width
		local offset = width / 2 - Staff.Contact
		local start = { home.u - s * offset, home.v + c * offset }
		clear(scene, round.name .. " at berth", {
			u = start[1],
			v = start[2],
			c = c,
			s = s,
			w = width / 2,
			d = width / 2,
			lo = Floor.top,
			hi = Floor.top + Attendant.height,
			round = false,
		}, false, case)
		local points = { start }
		for _, leg in round.route do
			if leg.a.u ~= leg.b.u or leg.a.v ~= leg.b.v then
				table.insert(points, { leg.b.u, leg.b.v })
			end
		end
		points[#points] = start
		route(scene, round.name, points, width, false, Floor.top, case, Attendant.height)
		-- Rounded corners and qualified native offsets share one margin.
		-- Inside the cupboards the approach stays on the contact axis.
		table.remove(points)
		table.remove(points, 1)
		route(
			scene,
			round.name .. " walking",
			points,
			width + 2 * Staff.Margin,
			false,
			Floor.top,
			case,
			Attendant.height
		)
	end
end

local RETIRED =
	table.freeze({ Glass = true, Mix = true, Sleeve = true, Mic = true, Wagashi = true } :: { [string]: boolean })

local function run(root: Folder, N: Native, rugTop: number)
	local fit = assert(root:FindFirstChild("Fitout"))
	local frame = assert(root:FindFirstChild("Frame"))
	local scene: Scene = {
		N = N,
		floor = rugTop,
		head = N.Kit.Plan.AVATAR_H * N.MetresPerStud,
		aisle = N.Kit.Plan.CLEAR_AISLE * N.MetresPerStud,
		tol = N.Kit.Detail.JOINT_TOL * N.MetresPerStud,
		grid = {},
		seats = {},
		fit = fit,
		doors = assert(fit:FindFirstChild("Doors")),
		columns = assert(frame:FindFirstChild("Columns")),
		origin = N.cf(0, 0, 0),
		failures = {},
	}
	local low: { Box } = {}
	for _, p in root:GetDescendants() do
		local kind = p:GetAttribute(Names.Attr.Kind)
		assert(type(kind) ~= "string" or not RETIRED[kind], "pickup action on " .. p.Name)
		assert(p.Name ~= "ResidencePropPart", "portable decoration link")
		if p:IsA("BasePart") and (p.CanCollide or p.Transparency < 1) then
			local b = measured(scene, p)
			if b.hi > scene.floor + scene.tol or p.CanCollide then
				add(scene, b)
			elseif b.hi > Floor.top + scene.tol then
				table.insert(low, b)
			end
			if p:IsA("Seat") then
				table.insert(scene.seats, b)
			end
		end
	end
	assert(#scene.seats > 0, "no physical seats")
	cabinets(scene)
	require("./residence93_sheers").contacts(fit, N, function(item, sweep)
		if item:IsA("BasePart") then
			sweep = measured(scene, item)
		end
		clear(scene, item:GetFullName(), assert(sweep, "missing curtain envelope"), false, item)
	end)
	occupants(scene)
	dressing(scene)
	lounge(scene)
	staff(scene, root)
	laundry(scene)
	route(scene, "ring", Plan.ring, Plan.ringWidth, true)
	piers(scene)
	galleries(scene)
	reading(scene)
	fern(scene)
	libraryView(scene)
	studyFit(scene)
	sitting(scene)
	entrances(scene)
	privacy(scene)
	stairs(scene)
	vacuums(scene, low)
	for _, line in scene.failures do
		print("FIT", line)
	end
	assert(#scene.failures == 0, "residence fit failures " .. #scene.failures)
	print("PASS residence93 fit")
end
return table.freeze({ run = run })
