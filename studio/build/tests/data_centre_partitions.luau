--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/data_centre_partitions.luau kit studio/build/Build/DataCentreNative.luau studio/build/Build/DataCentrePartitionWall.luau studio/build/Build/DataCentrePartitions.luau studio/build/Build/DataCentrePartitionDoors.luau studio/build/Build/DataCentrePartitionServices.luau studio/build/Build/Circulation.luau studio/build/Build/Fitout.luau studio/build/Build/DataCentre.luau studio/build/Build/DataCentrePartitionEnds.luau studio/build/Build/DataCentrePartitionInner.luau
-- Inspect the actual folded stock in the upper plate frame. Project each
-- wall into station/height to check all three through-cut families.
local kitSource, nativeSource, wallSource, partitionSrc, doorSrc, serviceSrc, circulationSrc, fitoutSrc, dataSrc, endsSrc, innerSrc =
	...
local Mock = require("../../context/tests/seoul_mock")
local L = require("../Build/DataCentrePartitionLayout")
local Crossings = require("../Build/DataCentrePartitionCrossings")
local W = require("../Build/DataCentrePartitionWallLayout")
local S = require("../Build/DataCentrePartitionServiceLayout")
local A = require("../Build/DataCentreLayout")
local F = require("../Build/DataCentreKitFrame")
local K = Mock.kit(kitSource)
local N = Mock.load(
	nativeSource,
	"Native",
	{ ["../Kit"] = K, ["../BuildingFrame"] = require("../BuildingFrame"), Common = {}, DataCentreLayout = A }
)
local operands: { [BasePart]: { BasePart } } = {}
local function stamp(parts: { BasePart }): BasePart
	local p = Mock.new("UnionOperation")
	local base = parts[1]
	p.Name, p.CFrame, p.Size = base.Name, base.CFrame, base.Size
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = base.Anchored, base.CanCollide, base.CanQuery, base.CanTouch
	p.CastShadow = base.CastShadow
	p.Clone = function()
		return stamp(parts)
	end
	operands[p] = parts
	return p
end
local wall = Mock.load(wallSource, "Wall", {
	DataCentreNative = N,
	DataCentreKitFrame = F,
	DataCentrePartitionLayout = L,
	DataCentrePartitionWallLayout = W,
	DataCentreUnion = { join = stamp },
})
local scale = N.MetresPerStud
local epsilon = K.Detail.JOINT_TOL * scale
-- Build the complete new package through its real registration. The existing
-- systems are separate suites and only record their call order here.
local fitout = Mock.load(fitoutSrc, "Fitout", { Kit = K, Surfaces = {} })
local modules = {
	DataCentreNative = N,
	DataCentrePartitionLayout = L,
	DataCentrePartitionCrossings = Crossings,
	DataCentreDeckLayout = require("../Build/DataCentreDeckLayout"),
	DataCentreKitDecks = require("../Build/DataCentreKitDecks"),
	DataCentrePartitionWallLayout = W,
	DataCentreKitFrame = F,
	DataCentrePartitionServiceLayout = S,
	DataCentrePartitionWall = wall,
	DataCentreKitRacks = require("../Build/DataCentreKitRacks"),
	DataCentreKitRooms = require("../Build/DataCentreKitRooms"),
	DataCentreLightLayout = require("../Build/DataCentreLightLayout"),
	DataCentreNetworkLayout = require("../Build/DataCentreNetworkLayout"),
	DataCentreUnion = { join = stamp },
	["../BuildNames"] = require("../BuildNames"),
	Circulation = Mock.load(circulationSrc, "Circulation", { Kit = K, Fitout = fitout, Walls = {}, Stair = {} }),
}
modules.DataCentrePartitionDoors = Mock.load(doorSrc, "Doors", modules)
modules.DataCentrePartitionEnds = Mock.load(endsSrc, "Ends", modules)
modules.DataCentrePartitionInner = Mock.load(innerSrc, "Inner", modules)
modules.DataCentrePartitionServices = Mock.load(serviceSrc, "Services", modules)
local packageBuilder = Mock.load(partitionSrc, "Partitions", modules)
local building = Mock.new("Folder")
local function existing()
	assert(building:FindFirstChild("Partitions") == nil, "Partitions must follow the existing packages")
end
local systems = Mock.load(dataSrc, "DataCentre", {
	["../Kit"] = K,
	DataCentrePartitions = packageBuilder,
	DataCentreFrame = { build = existing },
	DataCentreDecks = { build = existing },
	DataCentreRooms = { build = existing },
	DataCentreRacks = { build = existing },
	DataCentreNetwork = { build = existing },
	DataCentreLifts = { build = existing },
	DataCentreLight = { build = existing },
})
systems.systems[K.DataCentre.Root](building)
local partitions = assert(building:FindFirstChild("Partitions"))
local parent = assert(partitions:FindFirstChild("Walls"))
local ends = assert(partitions:FindFirstChild("Ends"))
assert(partitions:FindFirstChild("Inner"))
local doors = assert(partitions:FindFirstChild("Doors"))
local sleeves = assert(partitions:FindFirstChild("Services"))
local count, floorDoors, walkDoors, stairDoors = 0, 0, 0, 0
for _, runs in { L.runs, Crossings.runs, { Crossings.stair } } do
	for _, run in runs do
		for _, gate in run.gates do
			assert(doors:FindFirstChild(gate.code), gate.code)
			if gate.floor == 0 then
				floorDoors += 1
			elseif gate.floor == A.walkwayLevels.top then
				walkDoors += 1
			else
				stairDoors += 1
			end
			count += 1
		end
	end
end
assert(count == 12 and #doors:GetChildren() == count, "unexpected door")
assert(floorDoors == 4 and walkDoors == 7 and stairDoors == 1, "crossing elevations")
assert(#sleeves:GetChildren() == 6, "service plates")
-- Seven posts start above the floor. Each must land on the steel
-- beneath its centre, including the N02 cap across the package join.
local function supported(base: BasePart): boolean
	local foot = base.Position - base.CFrame.UpVector * (base.Size.Y / 2)
	for _, group in { parent, ends, assert(doors:FindFirstChild("N02")) } do
		for _, plate in group:GetDescendants() do
			if plate.Name == "StepRail" or plate.Name == "Saddle" or plate.Name == "Cap" then
				local p = plate.CFrame:PointToObjectSpace(foot)
				local half = plate.Size / 2
				if math.abs(p.Y - half.Y) * scale < epsilon and math.abs(p.X) < half.X and math.abs(p.Z) < half.Z then
					return true
				end
			end
		end
	end
	return false
end
local total, lights = 0, 0
for _, piece in partitions:GetDescendants() do
	if piece:IsA("BasePart") then
		total += 1
	elseif piece:IsA("Light") then
		lights += 1
	end
end
print("PASS", total, "partition parts", lights, "lights", #sleeves:GetChildren(), "service plates")
local parts, unions, bodies, landed, slots = 0, 0, 0, 0, 0
local bearings, rods, seats = 0, 0, 0
local colliding = 0
local zones: { [string]: { string } } =
	{ East = { "02", "04" }, West = { "01", "03" }, North = { "01", "02" }, South = { "03", "04" } }
local function overlap(a: L.Cut, b: L.Cut): boolean
	return math.min(a.hi, b.hi) - math.max(a.lo, b.lo) > epsilon
		and math.min(a.top, b.top) - math.max(a.bottom, b.bottom) > epsilon
end
local function testRun(run: L.Run)
	local services = S.cuts(run)
	local cuts = W.openings(run, services)
	for _, service in services do
		local rod = W.stay(run, service)
		if rod ~= nil then
			table.insert(cuts, rod)
			slots += 1
		end
		if run.alongU then
			table.insert(cuts, W.channel(service))
		end
	end
	assert(L.destination(run, -1) == zones[run.name][1] and L.destination(run, 1) == zones[run.name][2], run.name)
	for _, gate in run.gates do
		local u, v = L.uv(run, gate.station, 0)
		local x, y = L.uv(run, gate.station, 1)
		assert(if run.alongU then y - v == 1 and x == u else u - x == 1 and y == v, gate.code)
		assert(L.HalfClear * 2 >= K.Plan.CLEAR_PRIMARY * scale, gate.code)
		if gate.floor > 0 then
			assert(gate.floor == A.walkwayLevels.top and math.abs(gate.head + L.Drive - L.Top) < epsilon, gate.code)
			local found = false
			for _, deck in A.walkwayDecks do
				if u >= deck[1] and u <= deck[3] and v >= deck[2] and v <= deck[4] then
					local lo, hi = if run.alongU then deck[1] else deck[2], if run.alongU then deck[3] else deck[4]
					found = math.abs(lo - gate.station + L.HalfOpening) < epsilon
						and math.abs(hi - gate.station - L.HalfOpening) < epsilon
				end
			end
			assert(found, gate.code .. " off walk centre")
		else
			assert(gate.head > L.Soffit, gate.code)
		end
		assert(gate.station - L.header(run, -1) >= run.lo and gate.station + L.header(run, 1) <= run.hi, gate.code)
		if L.single(run) then
			assert(gate.station + L.pocket(run, 1) == run.hi and run.hi < A.stairs[2], "stair")
			assert(L.pocket(run, -1) - L.HalfClear >= 2 * L.HalfClear, "single pocket")
		end
	end
	-- A blind union bounds test cannot prove that paired metalwork has
	-- contact on both sides. Check each actual sheet's inner plane and
	-- the full contact patch against the supporting wall or pilaster.
	local faces: { [string]: { L.Cut } } =
		{ Core = {}, Pilaster = {}, Panel = {}, Belt = {}, Bead = {}, Spine = {}, Lining = {}, Screw = {} }
	local floor = {}
	local origin = N.cf(0, 0, 0)
	local function inspect(p: BasePart, cf: CFrame, turned: boolean)
		local size = p.Size * scale
		assert(math.min(size.X, size.Y, size.Z) + epsilon >= W.Minimum, p.Name)
		local c = origin:PointToObjectSpace(cf.Position) * scale
		local x = if run.alongU then c.X else -c.Z
		local width = if run.alongU or turned then size.X else size.Z
		local r = W.rect(x - width / 2, x + width / 2, c.Y - size.Y / 2, c.Y + size.Y / 2)
		local group = faces[p.Name]
		if group ~= nil then
			table.insert(group, r)
		end
		for _, cut in cuts do
			if p.Name == "StaySeat" and math.abs(cut.bottom - r.bottom) < epsilon then
				assert(-c.Z + size.Z / 2 <= epsilon, "rod entry obstructed")
				continue
			end
			assert(not overlap(r, cut), `{run.name} {p.Name} crosses {cut.lo}..{cut.hi} at {cut.bottom}`)
		end
		if r.bottom < L.Soffit - epsilon then
			if run.alongU and p.Name ~= "StepRail" and not operands[p] then
				assert(-c.Z - size.Z / 2 >= 0.105 - epsilon and -c.Z + size.Z / 2 <= 0.195 + epsilon, "rack clearance")
			end
			if p.CanCollide then
				assert(p.ClassName == "Part" and p.CastShadow, "opaque lower core")
				table.insert(floor, r)
			end
		end
		if p.Name == "Plinth" and r.bottom > epsilon then
			assert(supported(p), `{run.name} unsupported post {x}`)
			landed += 1
		elseif p.Name == "Core" then
			assert(p.ClassName == "Part" and p.CanCollide and p.CastShadow, "opaque core")
			bodies += 1
		elseif p.Name == "ChordBearing" then
			assert(
				math.abs(r.top - F.LowerChord + F.Chord / 2 - K.Detail.COPLANAR_SET * scale) < epsilon
					and math.abs(r.bottom - W.Top) < epsilon,
				"chord"
			)
			bearings += 1
		elseif p.Name == "CollectorSeat" then
			assert(
				math.abs(r.top - A.heights.trusses[1]) < epsilon and math.abs(r.bottom - W.Top) < epsilon,
				"collector"
			)
			bearings += 1
		elseif p.Name == "TieRod" then
			assert(
				math.abs(r.bottom - L.Top - W.Collar) < epsilon and math.abs(r.top - W.Bottom + 2 * W.Collar) < epsilon,
				"drop"
			)
			rods += 1
		elseif p.Name == "TrussSeat" then
			assert(math.abs(r.bottom - L.Top) < epsilon, "south bearing")
			seats += 1
		end
	end
	local model = assert(parent:FindFirstChild(run.name))
	for _, p in model:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		assert(p.Anchored and p.Locked and p.Transparency == 0, p.Name)
		if p.CanCollide then
			colliding += 1
		end
		parts += 1
		if operands[p] then
			unions += 1
			local source = operands[p]
			if #source == 2 then
				-- The mirrored flat sheets fill the die's X and Y envelope.
				local inner = if p.Name == "Bead" then W.Cap elseif p.Name == "Lining" then W.LowBack else W.Back
				for i, sheet in source do
					local gauge = sheet.Size.Z * scale
					assert(gauge + epsilon >= W.Minimum, "thin stock " .. p.Name)
					local pose = p.CFrame * source[1].CFrame:ToObjectSpace(sheet.CFrame)
					local installed = origin:PointToObjectSpace(pose.Position) * scale
					local d = if run.alongU then -installed.Z - run.line else run.line - installed.X
					if p.Name == "Lining" then
						d -= L.HalfDepth
						assert(math.abs(d) + gauge / 2 <= W.LowSkirt + epsilon, "lining exceeds skirt")
					end
					local centre = d * (if i == 1 then -1 else 1)
					assert(math.abs(centre - gauge / 2 - inner) < epsilon, "unseated " .. p.Name)
					assert(math.abs(centre + gauge / 2 - p.Size.Z * scale / 2) < epsilon, "distorted " .. p.Name)
				end
				inspect(p, p.CFrame, true)
			else
				for _, bar in source do
					inspect(bar, p.CFrame * source[1].CFrame:ToObjectSpace(bar.CFrame), true)
				end
			end
		elseif p.Name ~= "Truss" then
			inspect(p, p.CFrame, false)
		end
	end
	local extent = W.rect(run.lo, run.hi, 0, L.Soffit)
	for _, remaining in W.outside(extent, cuts) do
		for _, hole in W.outside(remaining, floor) do
			assert(not overlap(hole, extent), run.name .. " open below wall")
		end
	end
	assert(#faces.Screw == 4 * #faces.Lining, run.name .. " missing fasteners")
	local carriers: { [string]: string } =
		{ Pilaster = "Core", Panel = "Core", Belt = "Core", Bead = "Pilaster", Lining = "Spine", Screw = "Lining" }
	for name, support in carriers do
		local carrier = faces[support]
		for _, surface in faces[name] do
			for _, unseated in W.outside(surface, carrier) do
				assert(not overlap(unseated, surface), run.name .. " unsupported " .. name)
			end
		end
	end
end
for _, run in L.runs do
	testRun(run)
end
assert(landed == 7 and slots == 3 and seats == 3, "post seats and service rods")
assert(bearings == #A.grid.U + 4 and rods == 4 * (#W.Hangers + 2), "suspension")
print(
	"PASS",
	parts,
	"wall parts",
	colliding,
	"colliding",
	bodies,
	"cores",
	unions,
	"cloned details",
	bearings,
	"bearings",
	rods,
	"rods",
	walkDoors,
	"walk",
	floorDoors,
	"floor",
	stairDoors,
	"stair"
)
