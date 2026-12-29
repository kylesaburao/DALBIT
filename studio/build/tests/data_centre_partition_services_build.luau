--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/data_centre_partition_services_build.luau kit studio/build/Build/DataCentreNative.luau studio/build/Build/DataCentreNetworkSupports.luau studio/build/Build/DataCentreNetworkTerminals.luau studio/build/Build/DataCentreNetwork.luau studio/build/Build/DataCentrePartitionServices.luau
-- Inspect detached operands: a union's bounding box spans its own opening.
local kitSrc, nativeSrc, supportSrc, terminalSrc, networkSrc, serviceSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local Layout = require("../Build/DataCentrePartitionLayout")
local Services = require("../Build/DataCentrePartitionServiceLayout")
local Network = require("../Build/DataCentreNetworkLayout")
local Crossings = require("../Build/DataCentrePartitionCrossings")
local S = Network.Service
local K = Mock.kit(kitSrc)
local N = Mock.load(nativeSrc, "Native", {
	["../Kit"] = K,
	["../BuildingFrame"] = require("../BuildingFrame"),
	Common = {},
	DataCentreLayout = require("../Build/DataCentreLayout"),
})
local M = N.MetresPerStud
local parts: { [BasePart]: { BasePart } } = {}
local dies = 0
local function join(stock: { BasePart }): BasePart
	dies += 1
	local first = stock[1]
	local function copy()
		local p = Mock.new("UnionOperation")
		p.Name, p.Size, p.CFrame = first.Name, first.Size, first.CFrame
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow =
			first.Anchored, first.CanCollide, first.CanTouch, first.CanQuery, first.CastShadow
		parts[p] = stock
		return p
	end
	local die = copy()
	die.Clone = copy
	return die
end
local modules = {
	DataCentreNative = N,
	DataCentreNetworkLayout = Network,
	DataCentreUnion = { join = join },
	DataCentreKitDecks = require("../Build/DataCentreKitDecks"),
	DataCentreDeckLayout = require("../Build/DataCentreDeckLayout"),
	DataCentreKitFrame = require("../Build/DataCentreKitFrame"),
	DataCentreKitSuspension = require("../Build/DataCentreKitSuspension"),
	DataCentreKitRacks = require("../Build/DataCentreKitRacks"),
	DataCentrePartitionLayout = Layout,
	DataCentrePartitionServiceLayout = Services,
}
local network = Mock.load(networkSrc, "Network", {
	DataCentreNetworkLayout = Network,
	DataCentreNative = N,
	DataCentreKitRacks = modules.DataCentreKitRacks,
	DataCentreUnion = modules.DataCentreUnion,
	DataCentreNetworkSupports = Mock.load(supportSrc, "Supports", modules),
	DataCentreNetworkTerminals = Mock.load(terminalSrc, "Terminals", modules),
})
local mains = Mock.new("Model")
network.build(mains)
local supports: { [string]: { BasePart } } = {}
for _, piece in mains:FindFirstChild("Supports"):GetChildren() do
	local list = supports[piece.Name] or {}
	table.insert(list, piece)
	supports[piece.Name] = list
end

-- The actual tracer envelope is larger than the pipe or power casing.
type Profile = { x: number, wet: boolean, halfWidth: number, halfHeight: number }
local function profile(group: Services.Cassette, line: Services.Lane): Profile
	local id = line.id
	local wet = id == S.Supply or id == S.Return
	local stock = Network.Main
	local w = if id == S.Fibre then stock.ladder / 2 elseif wet then stock.pipe else stock.bus / 2
	local h = if wet then stock.pipe else stock.depth / 2
	for _, p in mains:FindFirstChild(id):GetChildren() do
		if p.Name == "Band" then
			w = math.max(w, (if wet then p.Size.Y else p.Size.Z) * M / 2)
			h = math.max(h, p.Size.Y * M / 2)
		end
	end
	return { x = line.station - group.station, wet = wet, halfWidth = w, halfHeight = h }
end

type Rod = { x: number, d: number, h: number, k: number, r: number }
local function pickup(base: CFrame, width: number): Rod?
	for i, p in supports.Saddle do
		local s = base:PointToObjectSpace(p.Position) * M
		if math.abs(s.X) < width / 2 and math.abs(s.Z) < p.Size.X * M then
			local rod = supports.Rod[i]
			local t = base:PointToObjectSpace(rod.Position) * M
			local h = s.Y + p.Size.Y * M / 2
			return { x = s.X, d = -s.Z, h = h, k = (s.Z - t.Z) / (t.Y - h), r = rod.Size.Y * M / 2 }
		end
	end
	return nil
end

local function inspect(box: CFrame, size: Vector3, list: { Profile }, rod: Rod?, name: string)
	local v = box.Position * M
	local half = size * (M / 2)
	local right, up, forward = box.RightVector, box.UpVector, box.LookVector
	local dx = math.abs(right.X) * half.X + math.abs(up.X) * half.Y + math.abs(forward.X) * half.Z
	local dy = math.abs(right.Y) * half.X + math.abs(up.Y) * half.Y + math.abs(forward.Y) * half.Z
	local dz = math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(forward.Z) * half.Z
	for _, p in list do
		local x, y = v.X - p.x, v.Y
		if math.abs(x) < dx + p.halfWidth and math.abs(y) < dy + p.halfHeight then
			-- The cylinder stock runs along the opening. Compare a round
			-- profile to the closest point of each tangent in its own axes.
			assert(p.wet, "Obstructed dry channel: " .. name)
			local u = math.max(0, math.abs(x * right.X + y * right.Y) - half.X)
			local w = math.max(0, math.abs(x * up.X + y * up.Y) - half.Y)
			assert(u ^ 2 + w ^ 2 > p.halfWidth ^ 2, "Capped cooling main: " .. name)
		end
	end
	if rod and math.abs(v.X - rod.x) < dx + rod.r and v.Y + dy >= rod.h then
		local gap = math.abs(-v.Z - rod.d - rod.k * (v.Y - rod.h))
		assert(gap > dz + math.abs(rod.k) * dy + rod.r * math.sqrt(1 + rod.k ^ 2), "Pickup through " .. name)
	end
end

local root = Mock.new("Model")
dies = 0
local service = Mock.load(serviceSrc, "PartitionServices", modules)
service.build(root)
local frames = root:GetChildren()[1]:GetChildren()
local count, bolts, total = 0, 0, 0
local runs = table.clone(Layout.runs)
table.move(Crossings.runs, 1, #Crossings.runs, #runs + 1, runs)
local existing = Mock.new("Model")
local added: { Model } = {}
for index, run in runs do
	for _, group in Services.cassettes(run) do
		local m = assert(table.remove(frames, 1))
		if index <= #Layout.runs then
			m.Parent = existing
		else
			table.insert(added, m)
		end
		local u, v = Layout.uv(run, group.station, 0)
		local base = N.cf(u, v, group.height, if run.alongU then 0 else 90)
		local rod = pickup(base, group.cut.hi - group.cut.lo)
		assert(rod, "Missing pickup at " .. m.Name)
		local profiles: { Profile } = {}
		for _, line in group.lanes do
			local entry = profile(group, line)
			table.insert(profiles, entry)
			local lane = assert(m:FindFirstChild(line.id))
			local collar = if entry.wet then "CompressionFlange" else "LockingBand"
			local sides: { [number]: boolean } = {}
			for _, p in lane:GetChildren() do
				if p.Name == collar then
					local point = base:PointToObjectSpace(p.Position)
					assert(math.abs(point.Z) * M > Layout.HalfDepth, "Buried flange")
					sides[math.sign(point.Z)] = true
				end
			end
			assert(sides[-1] and sides[1] and lane:FindFirstChild("Sleeve"), line.id)
			count += 1
		end
		for _, p in m:GetDescendants() do
			if not p:IsA("BasePart") then
				continue
			end
			assert(p.Anchored and not p.CanTouch and not p.CanCollide and not p.CanQuery and not p.CastShadow, p.Name)
			if p.Name == "CircuitKey" or p.Name == "Visor" then
				assert(p.Size.Z > K.Detail.COPLANAR_TOL, "Flush overlay: " .. p.Name)
			end
			local stock: { BasePart } = parts[p] or { p }
			local pose = base:ToObjectSpace(p.CFrame) * stock[1].CFrame:Inverse()
			for _, bar in stock do
				inspect(pose * bar.CFrame, bar.Size, profiles, rod, bar.Name)
			end
			if p.Name == "SocketCap" then
				bolts += #stock
			end
			total += 1
		end
	end
end
assert(#frames == 0, "Unexpected cassette")
print("PASS", count, "open bores", bolts, "bolts", total, "parts", dies, "union dies")

-- Install into the original service root and compare every new piece
-- with its counterpart in a complete construction pass.
local old = existing:GetChildren()
service.extensions(existing)
local installed = existing:GetChildren()
assert(#installed == #old + #added and #added > 0, "Wrong incremental cassette count")
for i, part in old do
	assert(installed[i] == part, "Existing sleeve replaced")
end
for i, frame in added do
	local incremental = installed[#old + i]
	assert(incremental.Name == frame.Name, "Wrong incremental cassette")
	local actual = incremental:GetDescendants()
	local expected = frame:GetDescendants()
	assert(#actual == #expected, frame.Name)
	for j, part in expected do
		assert(actual[j].Name == part.Name, part.Name)
		if part:IsA("BasePart") then
			assert(actual[j].CFrame == part.CFrame and actual[j].Size == part.Size, part.Name)
		end
	end
end
print("PASS", #old, "intact", #added, "matching incremental cassettes")
