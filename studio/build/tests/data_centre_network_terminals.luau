--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/data_centre_network_terminals.luau kit studio/build/Build/DataCentreNative.luau studio/build/Build/DataCentreNetworkTerminals.luau studio/build/Build/DataCentreRackPlant.luau
-- Exercise the actual transoms, terminal stock and all five handoffs per row.
local kitSrc, nativeSrc, terminalSrc, plantSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local Frame = require("../BuildingFrame")
local A = require("../Build/DataCentreLayout")
local R = require("../Build/DataCentreKitRacks")
local Layout = require("../Build/DataCentreNetworkLayout")
local S, L, U = Layout.Service, R.End, R.Utility
local kit = Mock.kit(kitSrc)
local native = Mock.load(
	nativeSrc,
	"Native",
	{ ["../Kit"] = kit, ["../BuildingFrame"] = Frame, Common = {}, DataCentreLayout = A }
)
local scale = native.MetresPerStud
local origin = native.cf(0, 0, 0)
local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

-- Repeated dies use the first tube's pivot. Keep the boot and clamp
-- operands so their transformed contact points can be checked independently.
local pieces: { [BasePart]: { BasePart } } = {}
local dies = 0
local function join(parts: { BasePart }): BasePart
	dies += 1
	local tube = parts[1]
	local function copy()
		local proxy = Mock.new("UnionOperation")
		proxy.Name, proxy.CFrame, proxy.Size = tube.Name, tube.CFrame, tube.Size
		proxy.Anchored, proxy.CanTouch, proxy.CanCollide = tube.Anchored, tube.CanTouch, tube.CanCollide
		proxy.CastShadow, proxy.CanQuery = tube.CastShadow, tube.CanQuery
		pieces[proxy] = parts
		return proxy
	end
	local stock = copy()
	stock.Clone = copy
	return stock
end
local builder = Mock.load(terminalSrc, "NetworkTerminals", {
	DataCentreNative = native,
	DataCentreKitRacks = R,
	DataCentreNetworkLayout = Layout,
	DataCentreUnion = { join = join },
})
local graph = Layout.build()
local area = Mock.new("Folder")
-- Profiles supplied by the network assembly.
local main = { bus = 0.13, depth = 0.074, pipe = 0.04, vertical = 0.10, socket = 0.152 }
local branch = { pipe = 0.018, socket = 0.088 }
builder.build(area, graph, main, branch, 0.044)
local group = area:FindFirstChild("Terminals")
local count = 0
for _, part in group:GetDescendants() do
	if part:IsA("BasePart") then
		assert(part.Anchored and not part.CanCollide and not part.CanTouch and not part.CastShadow, part.Name)
		count += 1
	end
end

local function locate(name: string, u: number, v: number): BasePart
	for _, part in group:GetChildren() do
		if part.Name == name then
			local p = origin:PointToObjectSpace(part.Position) * scale
			if near(p.X, u) and near(-p.Z, v) then
				return part
			end
		end
	end
	error("Missing " .. name)
end
local function checkWater(landing: Layout.Landing, run: typeof(R.run({}, 0)), edge: number)
	local side, point = landing.side, landing.at
	local index = if landing.id == S.Supply then 1 else 2
	local circuit = R.Mains[index]
	local drop = locate(landing.id .. "Riser", point.u, point.v)
	local parts = pieces[drop]
	assert(#parts == 4 and near(point.v - run.middle, circuit.y), "wrong water main")
	local offset = origin:ToObjectSpace(drop.CFrame) * parts[1].CFrame:Inverse()
	local function center(piece: BasePart): Vector3
		return (offset * piece.CFrame).Position * scale
	end
	local body, boot = parts[1], parts[2]
	assert(near(center(body).Y + body.Size.X * scale / 2, point.h), "open water socket")
	local skin = run.cheek - L.PlateDepth
	local foot = center(boot)
	local bend = L.Elbow / math.sqrt(2)
	assert(near((2 * foot.X - point.u - edge) * side, skin + L.Tongue + bend), "boot misses swept elbow")
	assert(near(2 * foot.Y, circuit.height - L.Elbow + bend + L.Heel + L.Ring + branch.pipe), "boot above floor leg")
	assert(near(-foot.Z, point.v), "boot out of plane")
	local reach = (point.u - edge) * side
	assert(
		reach + branch.pipe <= run.cheek and reach - branch.pipe > skin + 2 * L.Tongue,
		"riser touches aisle or brow"
	)
	local cap = locate(landing.id .. "Union", point.u - side * (L.Jacket - branch.pipe), point.v)
	assert(near(origin:PointToObjectSpace(cap.Position).Y * scale, point.h), "collar height")
	for i = 3, 4 do
		local clamp = parts[i]
		local pos = center(clamp)
		local face = (pos.X - edge) * side - clamp.Size.X * scale / 2
		assert(near(face, skin + L.Tongue), "clamp does not seat on slats")
		local seated = false
		for _, g in R.endTrim(side, run.cheek) do
			for _, p in g.parts do
				if
					g.name == "Louver"
					and math.abs(pos.Y - p.h) < p.dh / 2
					and math.abs(circuit.y - p.v) < (p.dv + clamp.Size.Z * scale) / 2
				then
					seated = true
				elseif g.name == "Reveal" and p.du == R.Grip then
					assert(p.v + p.dv / 2 < circuit.y - branch.pipe, "water riser blocks oak pull")
				end
			end
		end
		assert(seated, "unbacked clamp")
	end
end

local rows = 0
for _, landing in graph.landings do
	local i, p = landing.row, landing.at
	if i == 0 then
		continue
	end
	local run = R.run(A.rows[i], A.counts[i])
	local edge = if landing.side == 1 then run.stop else run.start
	if landing.id == S.A or landing.id == S.B then
		local cap = locate("Tap" .. landing.id, p.u, p.v)
		local base = origin:PointToObjectSpace(cap.Position).Y * scale - cap.Size.Y * scale / 2
		local shoulder = R.Shoulder * (if landing.id == S.A then 1 else -1)
		assert(near(base, A.heights.rows[2]) and near(p.v - run.middle, shoulder), "power socket misses bus")
		assert(
			cap.Size.Z * scale <= R.Rail and math.abs(p.u - edge) >= cap.Size.X * scale / 2,
			"tap over ID or bus end"
		)
	elseif landing.id == S.Fibre then
		local cap = locate("OpticalBoot", p.u, p.v)
		local tail = locate("OpticalTail", p.u, p.v)
		local base = origin:PointToObjectSpace(cap.Position).Y * scale - cap.Size.Y * scale / 2
		assert(near(base, R.LadderHeight + L.Ring + R.Rail / 2), "OPT cap")
		assert(math.abs(p.v - run.middle - R.Tray) + cap.Size.Z * scale / 2 < R.Crown, "OPT boot misses tray")
		assert(math.abs(p.u - edge) - cap.Size.X * scale / 2 < 2 * L.Tongue, "OPT socket outside cap")
		assert(math.abs(p.u - edge) - tail.Size.X * scale / 2 > L.Ring / 2, "optical tail intersects hanger")
	else
		checkWater(landing, run, edge)
	end
	rows += 1
end
assert(rows == #A.rows * 5 and dies <= 4, "incomplete terminals or duplicate dies")
print("PASS", rows, "row connections", count, "terminal parts", dies, "riser dies")

-- Plant trim templates and cart pivots are irrelevant to the actual
-- panel cuts. Supply empty accessory clones in the lightweight mock.
local function trim()
	local model = Mock.new("Model")
	model.Clone = trim
	model.PivotTo = function() end
	return model
end
local plantNative = table.clone(native)
plantNative.model = function(parent: Instance, name: string)
	local model = trim()
	model.Name, model.Parent = name, parent
	return model
end
local plant = Mock.load(plantSrc, "RackPlant", { DataCentreNative = plantNative, DataCentreKitRacks = R })
local equipment = Mock.new("Folder")
plant.build(equipment, function() end, trim)
local ports = 0
for _, landing in graph.landings do
	if landing.row ~= 0 then
		continue
	end
	local at = landing.at
	local feed = group:FindFirstChild(landing.id)
	local cassette = feed:FindFirstChild("Transit")
	local pos = origin:PointToObjectSpace(cassette.Position) * scale
	assert(near(-pos.Z, at.v) and near(pos.Y, at.h), "misaligned socket")
	local edges, contacts = 0, 0
	for _, part in equipment:GetDescendants() do
		if part.Name ~= "Transom" and part.Name ~= "Mullion" and part.Name ~= "Header" and part.Name ~= "Exchanger" then
			continue
		end
		local pt = origin:PointToObjectSpace(part.Position) * scale
		local d = part.Size * (scale / 2)
		if part.Name == "Header" or part.Name == "Exchanger" then
			for _, joint in feed:GetChildren() do
				local hit = origin:PointToObjectSpace(joint.Position) * scale
				local onBus = joint.Name == "Takeoff"
					and part.Name == "Header"
					and near(hit.X, pt.X)
					and near(hit.Y, pt.Y)
					and math.abs(hit.Z - pt.Z) < d.X
				local onHX = joint.Name == "HXPort"
					and part.Name == "Exchanger"
					and near(hit.Y - joint.Size.X * scale / 2, pt.Y + d.Y)
					and math.abs(hit.X - pt.X) < d.X
					and math.abs(hit.Z - pt.Z) < d.Z
				if onBus or onHX then
					contacts += 1
				end
			end
		elseif math.abs(pt.X - pos.X) <= U.Wall then
			local gap = math.max(math.abs(pt.Z - pos.Z) - d.Z, math.abs(pt.Y - pos.Y) - d.Y)
			assert(gap >= R.PortSize / 2 - 1e-6, "uncut transom")
			if near(gap, R.PortSize / 2) then
				edges += 1
			end
			if part.Name == "Mullion" then
				assert(gap > R.PortSize / 2 + R.Rim, "gasket hits mullion")
			end
		end
	end
	assert(edges == 4 and near(cassette.Size.Z * scale, R.PortSize), "incomplete wall sleeve")
	assert(contacts == (if landing.id == S.A or landing.id == S.B then 2 else 1), "unseated plant pickup")
	ports += 1
end
assert(ports == 4, "missing plant circuits")
print("PASS power banks, HX and four sealed wall transits")
