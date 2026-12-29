--!strict
-- Rack shop drawings in metres. Origin on the floor under the cabinet, service side +V.
-- Each drawing group has one finish. Pack like groups into reusable native parts. The connecting pipework
-- seats inside its ferrules. Leave all fittings inside the row rectangle.
local R = {}
R.Pitch = 0.9
R.Depth = 1.25
R.Height = 2.5
R.Drawers = 10
R.Step = 0.192
R.Rail = 0.11
R.Shoulder = 0.30
R.Tray = 0.48
R.PlantTop = 3.8
-- Service centres in the solid transoms, at PlantTop above the machine floor.
R.PlantPorts = table.freeze({ A = 17.6, B = 18.4, Supply = -16.5, Return = -15.9 })
R.PortSize = 0.20
R.Family = table.freeze({ Compute = "Compute", Network = "Network", Storage = "Storage" })
R.Kinds = table.freeze({ R.Family.Compute, R.Family.Network, R.Family.Storage })
R.Sides = table.freeze({ -1, 1 })
R.Feed = table.freeze({ "A", "B" })
-- Cabinet shoulders in feed order. A runs beside the optical tray on +V.
R.FeedSides = table.freeze({ 1, -1 })
R.End = table.freeze({
	Border = 0.045,
	Slats = 16,
	Louver = 0.022,
	PlateHeight = 0.45,
	PlateDepth = 0.10,
	Tube = 0.04,
	Tongue = 0.03,
	Ring = 0.06,
	Socket = 0.012,
	Heel = 0.14,
	Jacket = 0.026,
	Elbow = 0.038,
	PullInset = 0.135,
	Legend = "나래  NARAE   /   바람  GUST",
})
R.StoragePeriod = 8
R.NetworkPeriod = 16
-- GUST A01/01, back measured from the aisle plane inward.
R.Rear = table.freeze({
	Back = -0.578,
	Skin = 0.024,
	Base = 0.227,
	Pitch = 0.214,
	Fascia = 2.37,
})
R.Ink = table.freeze({ UnitCount = 12, Padding = 2 })
R.Plant = table.freeze({
	Vents = 5,
	-- GUST reserved A/B banks and cooling room. All heights are from the floor.
	Cabinets = 5,
	Tanks = 6,
	Pitch = 2,
	Offset = 1.86,
	PanelWidth = 1.8,
	PanelDepth = 1.86,
	PanelTop = 3.58,
	CapWidth = 1.38,
	CapDepth = 1.54,
	CapTop = 3.655,
	Fins = 10,
	FinPitch = 0.138,
	FinWidth = 1.28,
	FinDepth = 0.032,
	FinTop = 3.684,
	Tank = 0.813,
	TankTop = 3.13,
	Head = 0.72,
	HeadTop = 3.38,
	Width = 1.5,
	Skin = 0.12,
	Panel = 0.5,
	BusHeight = 4.03,
	BusRadius = 0.158,
	Pumps = 4,
	Pipe = 0.13,
	ReturnPipe = 0.18,
	Flange = 0.23,
	Wheel = 0.3,
	Plates = 18,
	PlatePitch = 0.18,
	CartHeight = 0.85,
	CartWidth = 0.9,
	CartLength = 1.5,
	DialDivisions = 8,
	Spokes = 6,
	Stops = 2,
})
export type Piece = { u: number, v: number, h: number, du: number, dv: number, dh: number, r: number? }
export type Group = { name: string, finish: string, parts: { Piece } }
local function batch(groups: { Group }, name: string, finish: string): Group
	local group: Group = { name = name, finish = finish, parts = {} }
	table.insert(groups, group)
	return group
end
local function box(g: Group, u: number, v: number, h: number, du: number, dv: number, dh: number)
	table.insert(g.parts, { u = u, v = v, h = h, du = du, dv = dv, dh = dh })
end
local function pipe(g: Group, x: number, y: number, z: number, x1: number, y1: number, z1: number, r: number)
	table.insert(g.parts, { u = x, v = y, h = z, du = x1 - x, dv = y1 - y, dh = z1 - z, r = r })
end

-- Service-aisle study mirrored into +V, recessed behind the finished aisle line.
R.Ports = 8
R.Face = R.Depth / 2 - 0.21
R.TagU = 0.249
R.FibreRadius = 0.00325
R.Chassis = "Chassis"
R.Mains = table.freeze({
	table.freeze({ x = -0.309, y = R.Face + 0.075, height = 0.045 }),
	table.freeze({ x = -0.385, y = R.Face + 0.146, height = 0.094 }),
})
-- The compute vent bank and the eight-lead loom bound the stock per union.
-- Keep cylindrical stock separate from simpler boxes and square fibre jackets.
local BOXES = 348
local TUBES = 120
R.First = 2.201
R.MarkPitch = 16
R.Finishes = table.freeze({ "Ceramic", "Brass" })
-- Small ceramic insulators and cold-line collars carry the cool feed mark.
R.Insulators = table.freeze({ "Celadon", "Brass" })
R.Branch = 0.364
R.Station = 2
R.MaintenanceV = 0.59
R.MaintenanceH = 3.14
R.Crown = 0.12
R.Grommet = 0.034
R.Plate = 0.008
R.TagSize = 0.02
R.CombName = "CombLabels"
R.StripName = "MaintenanceStrip"
R.LadderHeight = 2.768
R.Rim = 0.016
-- A continuous metal edge fills the narrow reveal above the ceramic bus keys.
R.TracerWidth = 2 * R.Rim
R.TracerHeight = R.Rim / 2
R.Grip = 0.047
R.Utility = table.freeze({
	Wall = 0.16,
	Rib = 0.076,
	RibDepth = 0.148,
	Count = 19,
	Sign = 2.85,
	Head = 3.1,
	Trim = 0.06,
})
local F = R.Face
local STEEL, CASE, INK, BLACK, BRASS = "Stainless", "Fin", "Grate", "Hood", "Brass"

-- Each cabinet keeps a simple independent collider. Preserve whole subassemblies
-- (in particular each fan of cables), including the finish breaks at connectors.
function R.pack(groups: { Group }): { Group }
	local packed: { Group } = {}
	local boxes: { [string]: Group } = {}
	local pipes: { [string]: Group } = {}
	for _, g in groups do
		if g.name == R.Chassis then
			table.insert(packed, g)
			continue
		end
		local round = false
		for _, p in g.parts do
			if p.r ~= nil and p.r ~= R.FibreRadius then
				round = true
				break
			end
		end
		local bins, capacity = if round then pipes else boxes, if round then TUBES else BOXES
		local bucket = bins[g.finish]
		if bucket == nil or #bucket.parts + #g.parts > capacity then
			bucket = batch(packed, g.name, g.finish)
			bins[g.finish] = bucket
		end
		table.move(g.parts, 1, #g.parts, #bucket.parts + 1, bucket.parts)
	end
	return packed
end
local function path(g: Group, r: number, x: number, y: number, z: number)
	return function(a: number, b: number, c: number)
		pipe(g, x, y, z, a, b, c, r)
		x, y, z = a, b, c
	end
end
local function arc(add: (number, number, number) -> (), curve: (number) -> (number, number, number), n: number)
	for i = 0, n do
		add(curve(i * math.pi / (2 * n)))
	end
end
function R.drawer(i: number): number
	return R.First - (i - 1) * R.Step
end
function R.plane(i: number): number
	return F + 0.186 - (i - 1) * 0.009
end
-- Route each lead from the receiver over the crown, down its own plane,
-- through the comb and into the strain relief. Two separate sheath colours.
local function optical(groups: { Group })
	local cage = batch(groups, "Cages", STEEL)
	local insert = batch(groups, "Inserts", BLACK)
	local plugs = batch(groups, "Connectors", CASE)
	local tags = batch(groups, "FibreIDs", INK)
	local comb = batch(groups, "Separators", CASE)
	local hardware = batch(groups, "CombFrames", STEEL)
	local clips = batch(groups, "Straps", INK)
	local boots = batch(groups, "StrainRelief", STEEL)
	local marks = batch(groups, "NumberPlates", INK)
	for i = 1, R.Drawers do
		local h, y = R.drawer(i), R.plane(i)
		local white = batch(groups, "Ivory" .. i, R.Finishes[1])
		local accent = batch(groups, "Accent" .. i, R.Finishes[2])
		for j = 0, R.Ports - 1 do
			local x = 0.399 - j * 0.010
			local port = 0.176 - j * 0.013
			local offset = (j - 3.5) * 0.009
			local bend = 0.137 - offset
			local a0 = 0.135 - (i - 1) * 0.009
			local loom = if j < 6 then white else accent
			local add = path(loom, R.FibreRadius, x, F - 0.36, R.Height + 0.068 + a0)
			arc(add, function(a)
				return x, y - a0 * (1 - math.sin(a)), R.Height + 0.068 + a0 * math.cos(a)
			end, 4)
			arc(add, function(a)
				return x - bend * (1 - math.cos(a)), y, h + offset + bend * (1 - math.sin(a))
			end, 5)
			arc(add, function(a)
				return 0.210 + (port - 0.210) * math.sin(a),
					y + (F + 0.068 - y) * (1 - math.cos(a)),
					h + offset * math.cos(a) ^ 2
			end, 7)
			add(port, F + 0.063, h)
			pipe(tags, 0.215, y, h + offset, 0.227, y, h + offset, 0.0039)
			box(cage, port, F + 0.023, h, 0.012, 0.021, 0.027)
			box(insert, port, F + 0.034, h, 0.011, 0.006, 0.023)
			box(plugs, port, F + 0.044, h, 0.010, 0.021, 0.018)
			box(clips, port, F + 0.044, h + 0.011, 0.006, 0.015, 0.003)
			pipe(boots, port, F + 0.052, h, port, F + 0.066, h, 0.0047)
		end
		for j = 0, R.Ports do
			box(comb, R.TagU, y, h + (j - 4) * 0.009, 0.015, 0.013, 0.0017)
		end
		for _, s in R.Sides do
			box(hardware, R.TagU, y, h + s * 0.041, 0.015, 0.015, 0.011)
			box(clips, R.TagU, y + s * 0.006, h, 0.014, 0.004, 0.084)
		end
		box(marks, R.TagU, y + 0.009, h, 0.026, 0.003, 0.032)
		box(hardware, R.TagU, (F + y) / 2, h + 0.044, 0.012, y - F, 0.005)
	end
	for _, z in { 0.725, 1.302, 1.879, 2.328, 2.521 } do
		local front = R.plane(1 + math.max(0, math.ceil((R.First + 0.131 - z) / R.Step))) + 0.009
		local back = R.plane(R.Drawers) - 0.009
		for _, s in R.Sides do
			box(clips, R.Branch + s * 0.044, (front + back) / 2, z, 0.008, front - back, 0.024)
		end
		for _, v in { front, back } do
			box(clips, R.Branch, v, z, 0.096, 0.009, 0.024)
		end
		box(hardware, R.Branch, front + 0.006, z, 0.026, 0.005, 0.016)
	end
end

local function thermal(groups: { Group })
	local steel = batch(groups, "Riser", STEEL)
	local nut = batch(groups, "DryBreak", CASE)
	local keepers = batch(groups, "Keepers", INK)
	for i, main in R.Mains do
		local band = batch(groups, "Seals" .. i, R.Insulators[i])
		local x, y, z0 = main.x, main.y, main.height
		local v = F + 0.027
		pipe(steel, -R.Pitch / 2, y, z0, R.Pitch / 2, y, z0, R.End.Jacket)
		pipe(steel, x, v, z0, x, y, z0, 0.017)
		pipe(steel, x, v, z0, x, v, 2.395, 0.024)
		for _, z in { 0.166, 0.337, 1.024, 1.79, 2.281 } do
			pipe(steel, x, v, z - 0.016, x, v, z + 0.016, 0.029)
			pipe(band, x, v, z - 0.004, x, v, z + 0.004, 0.030)
		end
		pipe(nut, x, v, 0.252, x, F + 0.12, 0.252, 0.017)
		box(band, x, F + 0.12, 0.252, 0.021, 0.024, 0.116)
		local hose = batch(groups, "ThermalLoop" .. i, BLACK)
		for drawer = 1, R.Drawers do
			local h = R.drawer(drawer) + (if i == 1 then 0.043 else -0.043)
			local port = -0.157
			local d = F + 0.144 + (i - 1) * 0.017
			local radius = 0.044
			for _, u in { port, x } do
				local base = if u == port then F + 0.016 else F + 0.043
				pipe(nut, u, base, h, u, base + 0.05, h, 0.016)
				pipe(band, u, base + 0.026, h, u, base + 0.038, h, 0.018)
				pipe(steel, u, base + 0.042, h, u, base + 0.048, h, 0.017)
			end
			local add = path(hose, 0.0104, port, F + 0.063, h)
			arc(add, function(a)
				return port - radius * (1 - math.cos(a)), d - radius * (1 - math.sin(a)), h
			end, 4)
			arc(add, function(a)
				return x + radius * (1 - math.sin(a)), d - radius * (1 - math.cos(a)), h
			end, 4)
			add(x, F + 0.090, h)
			box(keepers, -0.254, d, h, 0.014, 0.027, 0.028)
			pipe(band, -0.232, d, h, -0.222, d, h, 0.011)
		end
	end
end
local function overhead(groups: { Group }, top: number)
	local body = batch(groups, "BusPlugs", CASE)
	local ladder = batch(groups, "Ladder", STEEL)
	local power = batch(groups, "DCFeeds", BLACK)
	local opticalBranch = batch(groups, "Breakouts", "Ceramic")
	local ceramic = batch(groups, "TrunkWhite", "Ceramic")
	local contrast = batch(groups, "TrunkAccent", BRASS)
	local key = batch(groups, "BusKey", "Celadon")
	local base = top - R.Rail
	for i, side in R.FeedSides do
		local bands = batch(groups, "Sleeves" .. R.Feed[i], R.Insulators[i])
		local v = side * R.Shoulder
		-- Ceramic identification tiles on the outer flanks of the two graphite carriers.
		local stripe = if R.Feed[i] == "A" then key else ceramic
		box(stripe, 0, v + side * (R.Rail + R.Plate) / 2, top - R.Rim, 2 * R.Rail, R.Plate, R.Rim)
		box(body, 0.05, v, base - 0.071, 0.32, 0.192, 0.142)
		box(power, 0.05, v + 0.099, base - 0.071, 0.25, 0.017, 0.106)
		box(bands, 0.07, v + 0.11, base - 0.071, 0.104, 0.005, 0.024)
		-- Keyed breaker handle and two captive screws on the disconnect face.
		box(ladder, -0.03, v + 0.115, base - 0.071, 0.04, 0.015, 0.071)
		box(body, -0.03, v + 0.13, base - 0.052, 0.03, 0.015, 0.021)
		for _, s in R.Sides do
			box(ladder, 0.151, v + 0.112, base - 0.071 + s * 0.034, 0.012, 0.009, 0.012)
		end
		for _, x in { -0.078, -0.009, 0.054 } do
			local add = path(power, 0.023, -x, v, base - 0.142)
			arc(add, function(a)
				return -x - 0.094 * (1 - math.cos(a)), v, 2.767 - 0.094 * math.sin(a)
			end, 4)
			arc(add, function(a)
				return -x - 0.27 - 0.094 * math.sin(a), v, 2.579 + 0.094 * math.cos(a)
			end, 4)
			add(-x - 0.364, v, R.Height)
			pipe(ladder, -x - 0.364, v, R.Height, -x - 0.364, v, R.Height + 0.045, 0.031)
			pipe(bands, -x - 0.364, v, R.Height + 0.04, -x - 0.364, v, R.Height + 0.058, 0.026)
		end
	end
	local z = R.LadderHeight
	for _, x in { -0.39, -0.19, 0.01, 0.21 } do
		box(ladder, x, R.Tray, z, 0.036, 0.27, 0.02)
	end
	for _, s in R.Sides do
		box(body, 0, R.Tray + s * 0.129, z + 0.036, R.Pitch, 0.012, 0.082)
	end
	for j = 0, 11 do
		local v = R.Tray + (j - 5.5) * 0.02
		for _, h in { z + 0.019, z + 0.038 } do
			pipe(if j % 4 == 0 then contrast else ceramic, -R.Pitch / 2, v, h, R.Pitch / 2, v, h, 0.009)
		end
	end
	local receive = F - 0.46
	box(body, R.Branch, receive, 2.597, 0.127, 0.19, 0.198)
	box(ladder, R.Branch, F - 0.363, 2.66, 0.091, 0.03, 0.13)
	box(body, R.Branch, R.Tray, z + 0.067, 0.151, 0.238, 0.04)
	local tracer = batch(groups, "BreakoutAccent", contrast.finish)
	for j = 0, 3 do
		local u = 0.397 - j * 0.022
		pipe(ladder, u, R.Tray, z + 0.087, u, R.Tray, 2.89, 0.01)
		pipe(ladder, u, receive, 2.696, u, receive, 2.74, 0.01)
		if j == 0 then
			pipe(key, u, receive, 2.74, u, receive, 2.74 + R.Rim, 0.01)
		end
		local add = path(if j == 0 then tracer else opticalBranch, 0.0076, u, R.Tray, 2.88)
		arc(add, function(a)
			return u, R.Tray - 0.084 * (1 - math.cos(a)), 2.886 + 0.084 * math.sin(a)
		end, 5)
		arc(add, function(a)
			return u, receive + 0.098 * (1 - math.sin(a)), 2.872 + 0.098 * math.cos(a)
		end, 5)
		add(u, receive, 2.733)
	end
end

-- Service-door leaves carry a lock strip opposite three visible hinge barrels.
local function rear(groups: { Group })
	local k = R.Rear
	local back = batch(groups, "RearDoor", CASE)
	local handle = batch(groups, "LockStrip", BLACK)
	local edge = batch(groups, "Hinges", STEEL)
	local drawers = batch(groups, "CarbonBands", BLACK)
	local tabs = batch(groups, "RearTabs", INK)
	local pilot = batch(groups, "RearPilots", "Ceramic")
	-- The carbon panels recess into the continuous load-bearing chassis.
	-- Stand their outer edges proud enough to expose the individual seams.
	for i = 0, R.Drawers - 1 do
		local h = k.Base + i * k.Pitch
		box(drawers, 0, k.Back + 0.016, h, 0.755, 0.040, 0.205)
		box(tabs, 0, -0.58245, h - 0.065, 0.74, 0.022, 0.058)
		box(pilot, -0.208, -0.59695, h - 0.065, 0.041, 0.007, 0.015)
		for j = 0, 3 do
			box(tabs, -0.19 + j * 0.126, -0.58415, h + 0.026, 0.116, 0.014, 0.103)
		end
		for _, s in R.Sides do
			box(back, s * 0.325, -0.59455, h + 0.016, 0.084, 0.039, 0.104)
			box(edge, s * 0.325, -0.6189, h + 0.012, 0.023, 0.010, 0.079)
			box(back, 0, -0.585, h + (if s > 0 then 0.09 else -0.031), 0.52, 0.006, 0.008)
		end
	end
	box(back, 0, k.Back - k.Skin / 2, k.Fascia, 0.82, k.Skin, 0.16)
	for _, s in R.Sides do
		box(handle, s * 0.41, k.Back - k.Skin / 2, R.Height / 2, 0.056, k.Skin, 2.04)
	end
	for j = -1, 1 do
		box(edge, 0.411, -0.612, R.Height / 2 + j * 0.914, 0.039, 0.020, 0.126)
	end
	box(handle, -0.409, -0.607, R.Height / 2, 0.052, 0.010, 0.36)
	box(edge, -0.409, -0.618, R.Height / 2, 0.019, 0.012, 0.28)
end

function R.common(top: number): { Group }
	local groups: { Group } = {}
	local chassis = batch(groups, R.Chassis, INK)
	box(chassis, 0, (F + R.Rear.Back) / 2, R.Height / 2, R.Pitch - 0.012, F - R.Rear.Back, R.Height)
	rear(groups)
	local frames = batch(groups, "OuterFrame", CASE)
	local guards = batch(groups, "RailTappets", BLACK)
	local glow = batch(groups, "Diffusers", "Ceramic")
	for _, s in R.Sides do
		box(frames, s * 0.428, F + 0.072, R.Height / 2, 0.03, 0.151, R.Height - 0.051)
		box(frames, s * 0.27, F + 0.006, 1.345, 0.013, 0.017, 2.02)
		for j = 0, 31 do
			box(guards, s * 0.27, F + 0.016, 0.399 + j * 0.061, 0.007, 0.003, 0.022)
		end
	end
	box(frames, 0, F + 0.087, 2.407, 0.57, 0.174, 0.067)
	box(glow, 0, F + 0.173, 2.355, 0.57, 0.012, 0.024)
	box(frames, 0, F + 0.092, 0.144, 0.82, 0.16, 0.019)
	box(glow, 0, F + 0.176, 0.144, 0.78, 0.008, 0.006)
	local supplies = batch(groups, "PowerSleds", CASE)
	for k = -2, 2 do
		local x = k * 0.104
		box(supplies, x, F + 0.027, 0.248, 0.099, 0.071, 0.162)
		for j = 0, 7 do
			box(guards, x, F + 0.064, 0.308 - j * 0.009, 0.078, 0.003, 0.006)
		end
		box(guards, x, F + 0.069, 0.2, 0.08, 0.016, 0.04)
		box(glow, x + 0.03, F + 0.067, 0.226, 0.012, 0.006, 0.003)
	end
	local pulls = batch(groups, "Handles", STEEL)
	local latches = batch(groups, "FlushLatches", BLACK)
	for i = 1, R.Drawers do
		local h = R.drawer(i)
		box(frames, 0, F + 0.007, h, 0.523, 0.016, 0.173)
		for _, u in { 0.226, -0.194 } do
			for _, side in R.Sides do
				box(pulls, u, F + 0.036, h + side * 0.051, 0.014, 0.044, 0.012)
			end
			box(pulls, u, F + 0.056, h, 0.014, 0.015, 0.109)
		end
		box(latches, -0.233, F + 0.019, h, 0.021, 0.008, 0.081)
		box(glow, -0.233, F + 0.025, h - 0.017, 0.013, 0.004, 0.004)
		box(latches, -0.017, F + 0.017, h - 0.054, 0.152, 0.007, 0.034)
		-- Paired release buttons on the black access recess.
		for _, side in R.Sides do
			box(pulls, -0.017 + side * 0.063, F + 0.022, h - 0.054, 0.011, 0.003, 0.011)
		end
		for j = 0, 4 do
			box(glow, 0.137 - j * 0.013, F + 0.017, h + 0.067, 0.007, 0.004, 0.005)
		end
	end
	optical(groups)
	thermal(groups)
	overhead(groups, top)
	return groups
end

function R.front(family: string): { Group }
	local groups: { Group } = {}
	local windows = batch(groups, "Status", BRASS)
	local vents = batch(groups, "Grilles", BLACK)
	local carriers = batch(groups, "Carriers", STEEL)
	for j = 0, 7 do
		local x = (j - 3.5) * 0.087
		if family == R.Family.Network then
			box(carriers, x, -0.612, R.Rear.Fascia, 0.069, 0.02, 0.095)
			box(vents, x, -0.623, R.Rear.Fascia, 0.05, 0.004, 0.05)
		elseif family == R.Family.Storage then
			box(windows, x, -0.607, R.Rear.Fascia, 0.056, 0.01, 0.04)
		else
			box(vents, x, -0.607, R.Rear.Fascia, 0.014, 0.01, 0.13)
		end
	end
	for i = 1, R.Drawers do
		local h = R.drawer(i)
		if family == R.Family.Storage then
			for j = 0, 3 do
				local u = 0.035 - j * 0.046
				box(vents, u, F + 0.023, h + 0.023, 0.042, 0.016, 0.105)
				box(carriers, u, F + 0.036, h + 0.01, 0.025, 0.01, 0.05)
				box(windows, u, F + 0.033, h + 0.058, 0.018, 0.004, 0.007)
			end
		elseif family == R.Family.Network then
			for j = 0, 5 do
				local u = 0.035 - j * 0.029
				for _, s in R.Sides do
					box(carriers, u, F + 0.02, h + 0.024 + s * 0.027, 0.026, 0.012, 0.042)
					box(vents, u, F + 0.029, h + 0.024 + s * 0.027, 0.020, 0.006, 0.030)
				end
				box(windows, u, F + 0.034, h - 0.003, 0.015, 0.005, 0.016)
			end
		else
			for k = 0, 7 do
				box(vents, 0.109, F + 0.017, h + 0.019 - k * 0.01, 0.067, 0.003, 0.005)
			end
			box(carriers, -0.043, F + 0.016, h + 0.026, 0.194, 0.007, 0.106)
			for j = 0, 25 do
				-- Shallow relief keeps the steel between fins visible looking down the aisle.
				box(vents, 0.043 - j * 0.0069, F + 0.02, h + 0.03, 0.0037, 0.003, 0.083)
			end
			box(windows, 0.085, F + 0.018, h - 0.05, 0.04, 0.006, 0.013)
		end
	end
	return groups
end

-- Origin on the outside face of the cheek. Bring the paired water mains
-- through the low kick plate and down through individual floor glands.
function R.endTrim(side: number, cheek: number): { Group }
	local groups: { Group } = {}
	local k = R.End
	local base, half = R.Height - k.PlateHeight, R.Depth / 2
	local cap = batch(groups, "KickPlate", CASE)
	local oak = batch(groups, "Reveal", "Oak")
	local steel = batch(groups, "GuardSocket", STEEL)
	local slats = batch(groups, "Louver", "Black")
	local light = batch(groups, "Brow", "Ceramic")
	local inlay = batch(groups, "EdgeInlay", BRASS)
	local grip = k.PlateDepth - R.Grip
	-- Keep the oak pull in front of the dark slats, clear of the matching
	-- oak reveal so both the handle and the full-height edge read end-on.
	-- Keep both pulls on the dry edge, clear of the two rising water lines.
	local y = k.PullInset - half
	local x = side * k.Tongue / 2
	box(cap, x, 0, k.Heel / 2, k.Tongue, R.Depth - 2 * k.Border, k.Heel)
	box(oak, side * (grip + R.Grip / 2), y, base / 2, R.Grip, R.Grip, 2 * R.Shoulder + k.Ring)
	for _, s in R.Sides do
		local v = s * (half - k.Border / 2)
		box(oak, x, v, base / 2, k.Tongue, k.Border, base)
		box(steel, side * (k.Tongue + grip) / 2, y, base / 2 + s * R.Shoulder, grip - k.Tongue, k.Border, k.Tongue)
		box(
			steel,
			side * (k.PlateDepth - R.Grip / 2),
			y,
			base / 2 + s * (R.Shoulder + k.Ring / 2 + R.Plate / 2),
			R.Grip,
			R.Grip,
			R.Plate
		)
		box(
			inlay,
			side * (k.Tongue + R.Plate / 2),
			v,
			base + k.PlateHeight / 2,
			R.Plate,
			R.Rim,
			k.PlateHeight - 2 * k.Border
		)
		for _, h in { k.Heel, base - k.Border } do
			box(steel, side * (k.Tongue + R.Plate / 2), v, h, R.Plate, k.Socket, k.Socket)
		end
	end
	local width = R.Depth - 2 * k.Border
	box(light, side * k.Tongue * 1.5, 0, R.Height - k.Border, k.Tongue, width, R.Rim)
	box(inlay, side * (k.Tongue + R.Plate / 2), 0, base + R.Rim, R.Plate, width, R.Plate)
	for i = 1, k.Slats do
		box(
			slats,
			x,
			(i - (k.Slats + 1) / 2) * width / k.Slats,
			(base + k.Heel) / 2,
			k.Tongue,
			k.Louver,
			base - k.Heel - 2 * k.Border
		)
	end
	for i, main in R.Mains do
		local u = k.Tongue + k.Elbow
		local collar = if R.Insulators[i] == inlay.finish
			then inlay
			else batch(groups, "FloorGland" .. R.Feed[i], R.Insulators[i])
		local add = path(steel, k.Jacket, -side * (cheek - k.PlateDepth), main.y, main.height)
		arc(add, function(a)
			return side * (k.Tongue + k.Elbow * math.sin(a)), main.y, main.height - k.Elbow * (1 - math.cos(a))
		end, 4)
		local gland = math.min(main.height - k.Elbow, k.Socket)
		add(side * u, main.y, gland / 2)
		pipe(collar, side * u, main.y, 0, side * u, main.y, gland, k.Ring / 2)
	end
	return groups
end

-- Repeated two-bay hanger station. Collars at the foot and head of the stand
-- bear on the cabinet roof and the underside of the crossbar.
function R.station(top: number): { Group }
	local groups: { Group } = {}
	local k = R.End
	local bottom = top - R.Rail
	local seat = R.MaintenanceV - k.Tongue
	local bars = batch(groups, "Crossbar", INK)
	local frame = batch(groups, "Stand", CASE)
	local straps = batch(groups, "TrayDrop", STEEL)
	box(bars, 0, 0, bottom - k.Tongue / 2, k.Ring, R.Depth - k.Border, k.Tongue)
	box(frame, 0, seat - k.Tongue / 2, (bottom + top - R.Rim) / 2, k.Tongue, k.Tongue, R.Rail - R.Rim)
	pipe(frame, 0, 0, R.Height, 0, 0, bottom - k.Tongue, k.Tube)
	for _, s in R.Sides do
		local y = R.Tray + s * R.Crown
		pipe(straps, 0, y, R.LadderHeight, 0, y, bottom - k.Tongue, R.Plate)
		local z = if s > 0 then bottom - k.Tongue - R.Rim else R.Height
		pipe(straps, 0, 0, z, 0, 0, z + R.Rim, k.Ring)
		box(bars, 0, y, R.LadderHeight + k.Ring, k.Border, k.Tongue, k.Socket)
	end
	return groups
end

-- One switch cabinet's front, relative to its isolator. Printed identification
-- stays on the separate panel below the analogue meter.
function R.switchFace(sign: number): { Group }
	local k = R.Plant
	local groups: { Group } = {}
	local sheet = batch(groups, "Exhaust", INK)
	local dial = batch(groups, "Meter", "Black")
	local scale = batch(groups, "Scale", STEEL)
	local key = batch(groups, "Disconnect", if sign > 0 then STEEL else BRASS)
	local pointer = batch(groups, "Pointer", BRASS)
	local x, d, w = sign * k.Skin, sign * R.Plate, k.Width - k.Panel
	box(dial, x / 2, 0, R.Height, k.Skin, w, k.Panel)
	for tick = -k.Stops, k.Stops do
		box(scale, x + d / 2, tick * k.Skin, R.Height, R.Plate, R.Rim, k.Skin)
		if tick < k.Stops then
			box(scale, x + d / 2, (tick + 0.5) * k.Skin, R.Height + k.Skin / 4, R.Plate, R.Plate, k.Skin / 2)
		end
	end
	local axle = R.Height - k.Skin
	pipe(pointer, x, 0, axle, x + 3 * d, 0, axle, R.Grommet)
	pipe(pointer, x + 2 * d, 0, axle, x + 2 * d, sign * k.Skin, R.Height + k.Skin / 2, R.Plate)
	for _, s in R.Sides do
		box(sheet, x + d, s * (w - k.Skin) / 2, R.Height, R.Rim, R.Rim, k.Panel - R.Rim)
		box(dial, x / 2, s * (k.Panel + k.Skin) / 2, R.Height / 2, k.Skin, k.Skin, k.Wheel)
		box(scale, x + d, s * (k.Panel + k.Skin) / 2, R.Height / 2, R.Rim, k.Skin / 2, k.Skin / 2)
		box(key, x, s * k.Wheel, k.PanelTop - k.Skin - k.Wheel, k.Skin, k.Skin / 2, k.Wheel * 2)
	end
	box(key, x / 2, 0, R.Height / 2, k.Skin, k.Panel, k.Skin)
	for j = 1, k.Vents do
		box(sheet, x / 2, 0, j * k.Skin + k.Skin, k.Skin, w, k.Skin / 2)
	end
	return groups
end

-- One swept return per pump. Sleeve both tangent points and the branch at the header.
function R.pumpReturn(side: number): { Group }
	local k = R.Plant
	local groups: { Group } = {}
	local line = batch(groups, "Return", if side > 0 then STEEL else BRASS)
	local bend, h, x = 2 * k.ReturnPipe, k.BusHeight, side * k.Offset
	local add = path(line, k.Pipe, 0, 0, R.Height / 2)
	arc(add, function(a)
		return side * bend * (1 - math.cos(a)), 0, h - bend * (1 - math.sin(a))
	end, 8)
	add(x, 0, h)
	pipe(line, 0, 0, h - bend - k.Skin, 0, 0, h - bend, k.ReturnPipe)
	pipe(line, side * bend, 0, h, side * (bend + k.Skin), 0, h, k.ReturnPipe)
	pipe(line, x, -k.Flange, h, x, k.Flange, h, k.ReturnPipe)
	return groups
end

-- Raise a lip over the recessed tray. The drawer reveals and pull sit
-- below the push bar, within the overhang at the handle end.
function R.cartTrim(): { Group }
	local k = R.Plant
	local groups: { Group } = {}
	local trim = batch(groups, "TrayRim", STEEL)
	local edge = batch(groups, "DrawerEdges", BLACK)
	local w, h, y = k.CartWidth - 2 * k.Skin, k.CartHeight, -k.CartLength / 2
	local lip = h + R.Step - R.Rim
	for _, s in R.Sides do
		box(trim, s * (w - R.Rim) / 2, 0, lip, R.Rim, R.Depth, 2 * R.Rim)
		box(trim, 0, s * (R.Depth - R.Rim) / 2, lip, w - 2 * R.Rim, R.Rim, 2 * R.Rim)
		box(edge, 0, y + k.Skin / 2 - R.Plate / 2, h - R.Step + s * k.Skin, w, R.Plate, R.Rim)
		box(trim, s * k.Skin, y + k.Skin / 4, h - R.Step, R.Rim, k.Skin / 2, R.Rim)
	end
	box(trim, 0, y + R.Rim / 2, h - R.Step, 2 * k.Skin, R.Rim, R.Rim)
	return groups
end

-- Handwheel on a distinct backplate, a pressure dial above and bolted
-- motor flanges below. Origin at the axis of the pump on the floor.
function R.pumpTrim(): { Group }
	local k = R.Plant
	local groups: { Group } = {}
	local metal = batch(groups, "PumpRings", STEEL)
	local ink = batch(groups, "GaugeFace", BLACK)
	local marks = batch(groups, "Divisions", "Ceramic")
	local pointer = batch(groups, "Needle", BRASS)
	local z = R.Height / 2
	local tap = z + 2 * k.Panel
	local dial = tap + k.Panel
	local x = k.Panel + k.Skin
	pipe(ink, k.Panel, 0, dial, k.Panel + R.Plate, 0, dial, k.Skin)
	for i = 0, k.DialDivisions do
		local angle = (i / k.DialDivisions - 0.5) * 1.5 * math.pi
		local y, h = math.sin(angle) * k.Skin, math.cos(angle) * k.Skin
		pipe(marks, k.Panel + R.Plate, y, dial + h, k.Panel + R.Plate, y * 0.8, dial + h * 0.8, R.Plate / 2)
	end
	pipe(pointer, k.Panel + R.Rim, 0, dial - R.Grommet, k.Panel + R.Rim, k.Skin / 2, dial + k.Skin / 2, R.Plate)
	pipe(pointer, k.Panel + R.Plate, 0, dial - R.Grommet, k.Panel + R.Rim * 2, 0, dial - R.Grommet, R.Rim)
	pipe(ink, x, 0, tap, x + R.Rim, 0, tap, k.Flange)
	pipe(metal, x + R.Rim, 0, tap, x + k.Skin / 2, 0, tap, k.Skin / 2)
	for _, height in { k.Skin, z - R.Grommet } do
		pipe(metal, 0, 0, height, 0, 0, height + R.Grommet, k.Wheel + R.Rim)
	end
	for i = 1, k.Spokes do
		local angle = i * math.pi * 2 / k.Spokes
		local v, h = math.sin(angle), math.cos(angle)
		pipe(metal, x + R.Rim, 0, tap, x + R.Rim, v * k.Flange, tap + h * k.Flange, R.Rim)
		pipe(ink, v * k.Pipe * 2, h * k.Pipe * 2, z, v * k.Pipe * 2, h * k.Pipe * 2, z + R.Rim, R.Rim)
	end
	return groups
end

-- Offsets measured from the first end of each plant enclosure. The small
-- extra length at the north of the cooling bay holds the maintenance cart.
function R.bank(area: { { number } }, side: number)
	local k = R.Plant
	local u, v = (area[1][1] + area[3][1]) / 2, area[1][2]
	local last = area[3][2]
	return {
		axis = u + side * k.Offset,
		centre = u,
		start = v + R.Utility.Wall,
		stop = last - R.Utility.Wall,
		first = v + k.Pitch,
		bench = last - k.CartLength,
	}
end

function R.cap(): { Group }
	local k = R.Plant
	local groups: { Group } = {}
	local cap = batch(groups, "Cap", "Black")
	local fins = batch(groups, "HeatSink", STEEL)
	box(cap, 0, 0, (k.PanelTop + k.CapTop) / 2, k.CapWidth, k.CapDepth, k.CapTop - k.PanelTop)
	for i = 1, k.Fins do
		box(
			fins,
			0,
			(i - (k.Fins + 1) / 2) * k.FinPitch,
			(k.CapTop + k.FinTop) / 2,
			k.FinWidth,
			k.FinDepth,
			k.FinTop - k.CapTop
		)
	end
	return groups
end

function R.id(index: number): string
	return string.char(string.byte("A") + math.floor((index - 1) / R.MarkPitch))
		.. string.format("%02d", 1 + (index - 1) % R.MarkPitch)
end
function R.run(rect: { number }, count: number)
	local length = rect[3] - rect[1]
	local cheek = (length - count * R.Pitch) / 2
	assert(cheek > 0 and cheek < R.Pitch / 2, "Rack count disagrees with run length")
	assert(math.abs(rect[4] - rect[2] - R.Depth) < 1e-6, "Rack depth disagrees with run")
	return { start = rect[1] + cheek, stop = rect[3] - cheek, middle = (rect[2] + rect[4]) / 2, cheek = cheek }
end

return table.freeze(R)
