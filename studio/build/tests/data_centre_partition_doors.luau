--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/data_centre_partition_doors.luau kit studio/build/Build/DataCentreNative.luau studio/build/Build/Fitout.luau studio/build/Build/Circulation.luau studio/build/Build/DataCentrePartitionDoors.luau
-- Measure the installed hardware in the portal's own axes. The full swept
-- box of each translating part must miss every fixed part and pulley.
local kitSrc, nativeSrc, fitoutSrc, circulationSrc, doorSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local K = Mock.kit(kitSrc)
local Names = require("../BuildNames")
local D = Names.OperationsDoor
local L = require("../Build/DataCentrePartitionLayout")
local Crossings = require("../Build/DataCentrePartitionCrossings")
local N = Mock.load(nativeSrc, "Native", {
	["../Kit"] = K,
	["../BuildingFrame"] = require("../BuildingFrame"),
	Common = {},
	DataCentreLayout = require("../Build/DataCentreLayout"),
})
local fitout = Mock.load(fitoutSrc, "Fitout", { Kit = K, Surfaces = {} })
local circulation = Mock.load(circulationSrc, "Circulation", { Kit = K, Fitout = fitout, Walls = {}, Stair = {} })
local doors = Mock.load(doorSrc, "PartitionDoors", {
	DataCentreNative = N,
	DataCentrePartitionLayout = L,
	DataCentrePartitionCrossings = Crossings,
	DataCentreDeckLayout = require("../Build/DataCentreDeckLayout"),
	["../BuildNames"] = Names,
	Circulation = circulation,
	DataCentreKitRooms = require("../Build/DataCentreKitRooms"),
	DataCentreLightLayout = require("../Build/DataCentreLightLayout"),
})
local root = Mock.new("Model")
doors.build(root)
doors.extensions(root)
local scale = N.MetresPerStud
local tol = K.Detail.JOINT_TOL * scale
local function near(a: number, b: number): boolean
	return math.abs(a - b) < tol
end

type Box = { name: string, l: number, r: number, b: number, t: number, front: number, back: number }
local function bounds(origin: CFrame, p: BasePart): Box
	local cf = origin:ToObjectSpace(p.CFrame)
	local x, y, z = cf.Position.X * scale, cf.Position.Y * scale, cf.Position.Z * scale
	local a, b, c = cf.RightVector, cf.UpVector, cf.LookVector
	local w, h, d = p.Size.X * scale / 2, p.Size.Y * scale / 2, p.Size.Z * scale / 2
	assert(math.min(w, h, d) > 0 and p.Anchored, p.Name)
	local rx = w * math.abs(a.X) + h * math.abs(b.X) + d * math.abs(c.X)
	local ry = w * math.abs(a.Y) + h * math.abs(b.Y) + d * math.abs(c.Y)
	local rz = w * math.abs(a.Z) + h * math.abs(b.Z) + d * math.abs(c.Z)
	return { name = p.Name, l = x - rx, r = x + rx, b = y - ry, t = y + ry, front = z - rz, back = z + rz }
end

local function swept(p: Box, dx: number, fixed: { Box })
	local l, r = math.min(p.l, p.l + dx), math.max(p.r, p.r + dx)
	for _, q in fixed do
		assert(
			l >= q.r - tol
				or r <= q.l + tol
				or p.b >= q.t - tol
				or p.t <= q.b + tol
				or p.front >= q.back - tol
				or p.back <= q.front + tol,
			`{p.name} crosses {q.name} in travel`
		)
	end
end

local function pivot(m: Model): CFrame
	local p = assert(m.PrimaryPart, "missing primary part")
	return p.CFrame * p.PivotOffset
end

local function rackReveal(gate: L.Gate, plane: number, origin: CFrame, portal: Model)
	local south, north = -math.huge, math.huge
	for _, row in N.Plan.rows do
		if row[1] < gate.station + L.HalfPortal and row[3] > gate.station - L.HalfPortal then
			if row[4] < plane then
				south = math.max(south, row[4])
			else
				north = math.min(north, row[2])
			end
		end
	end
	local low, high = math.huge, -math.huge
	for _, p in portal:GetDescendants() do
		if p:IsA("BasePart") then
			local b = bounds(origin, p)
			if b.b < N.Plan.heights.rows[2] then
				low, high = math.min(low, plane - b.back), math.max(high, plane - b.front)
			end
		end
	end
	assert(high < north and low - south >= K.Plan.CLEAR_AISLE * scale, "lower reveal or aisle blocked")
	print(gate.code, "aisle", low - south, "rack margin", north - high)
end

local count, moving, lights = 0, 0, 0
local function verify(run: L.Run, gate: L.Gate)
	local portal = assert(root:FindFirstChild(gate.code))
	local stair = run == Crossings.stair
	local single = stair or L.single(run)
	assert(single == (portal:GetAttribute(D.Attr.Single) == true), "wrong leaf mode")
	assert(single == (portal:FindFirstChild(D.Name.Right) == nil), "unused right leaf")
	assert(portal:HasTag(D.Tag) and portal:GetAttribute(D.Attr.Enclosed) == true, gate.code)
	local rackSlot = run.alongU and gate.floor == 0
	local turn = portal:GetAttribute(D.Attr.TurnDepth)
	if gate.floor == 0 and not run.alongU then
		local longitudinal = N.Plan.primary[if gate.station > 0 then 2 else 1]
		assert(gate.station >= longitudinal[2] and gate.station <= longitudinal[4], "turn outside main aisle")
		assert(near(run.line - turn * scale, longitudinal[1]), "turn misses west edge of aisle")
	else
		assert(turn == nil, "unexpected turn allowance")
	end
	local u, v = L.uv(run, gate.station, if rackSlot then L.HalfDepth else 0)
	local origin = N.cf(u, v, gate.floor, if stair then -90 elseif run.alongU then 0 else 90)
	local approach = portal:GetAttribute(D.Attr.Stair)
	local rise = portal:GetAttribute(D.Attr.Rise)
	if stair then
		local rest = K.Plan.CLEAR_AISLE * scale
		local flight = (N.Plan.stairs[3] - N.Plan.landing[3] - rest) / 2
		local uphill = run.line - N.Plan.landing[3] - flight
		assert(near(approach.X * scale, uphill) and near(approach.Y * scale, rest - uphill), "rest lengths")
		assert(near(approach.Z * scale, flight) and near(rise * scale, gate.floor), "flight profile")
	else
		assert(approach == nil and rise == nil, "slope on level crossing")
	end
	if rackSlot then
		rackReveal(gate, v, origin, portal)
	end
	local actual = origin:ToObjectSpace(pivot(portal))
	assert(actual.Position.Magnitude < K.Detail.JOINT_TOL and near(actual.RightVector.X, 1), "sensor frame")
	local travel = portal:GetAttribute(D.Attr.Travel) * scale
	local clear = portal:GetAttribute(D.Attr.Clear) * scale
	assert(near(clear, L.HalfClear * 2), "approach width")
	local fixed: { Box } = {}
	local ways, skins, shoes, washes = 0, 0, 0, 0
	local guides: { Box } = {}
	local track, belts = 0, {}
	for _, m in portal:GetChildren() do
		local isLeaf = m.Name == D.Name.Left or m.Name == D.Name.Right
		local pose = m:GetAttribute(D.Attr.Open)
		if pose ~= nil then
			local errorFrame = (origin * pose):ToObjectSpace(pivot(m))
			assert(
				errorFrame.Position.Magnitude < K.Detail.JOINT_TOL and near(errorFrame.RightVector.X, 1),
				"rest pivot"
			)
		end
		if isLeaf then
			assert(pose ~= nil, "missing leaf pose")
			continue
		end
		if m.Name == D.Name.LeftPulley or m.Name == D.Name.RightPulley then
			assert(pose.LookVector.Z > 0, "upper strand must pay out to the right on opening")
		end
		for _, p in m:GetDescendants() do
			if p:IsA("Light") then
				local lamp = p.Parent
				assert(
					lamp.Name == "Wash" and not lamp.Locked and lamp:GetAttribute(K.STRUCTURAL) == nil,
					"locked wash"
				)
				washes += 1
				lights += 1
			elseif p:IsA("BasePart") then
				count += 1
				local b = bounds(origin, p)
				table.insert(fixed, b)
				assert(b.t <= gate.head - gate.floor + L.Drive + tol and b.b >= -tol, "outside cut height")
				local inHeader = b.b >= gate.head - gate.floor - tol
				local limit: (L.Run, number) -> number = if inHeader then L.header else L.pocket
				if stair then
					local park = run.hi - gate.station - (if inHeader then 0 else L.HalfHeader - L.HalfPortal)
					assert(b.l >= -park - tol and b.r <= gate.station - run.lo + tol, "outside stair cut")
					assert(b.front >= -0.25 and b.back <= 0.25, "stair face exceeds sill allowance")
					if p.Name == "LightCurtain" then
						assert(math.max(math.abs(b.l), math.abs(b.r)) < 1.88, "curtain hits handrail")
					end
				else
					assert(b.l >= -limit(run, -1) - tol and b.r <= limit(run, 1) + tol, "outside portal cut")
				end
				if p.Name == "Liner" and gate.floor > 0 then
					assert(
						p.CanCollide and near(math.max(math.abs(b.front), math.abs(b.back)), L.HalfDepth),
						"rail joint"
					)
					assert(math.min(math.abs(b.l), math.abs(b.r)) <= N.Plan.walkwayLevels.net / 2, "skin misses guard")
					assert(math.max(math.abs(b.l), math.abs(b.r)) >= L.HalfOpening - tol, "short return")
					skins += 1
				end
				if p.CanCollide and b.b < gate.head - gate.floor - tol then
					assert(b.l >= L.HalfClear - tol or b.r <= -L.HalfClear + tol, "opening reduced")
				end
				if p.Name == "ThresholdShoe" then
					assert(near(b.b, 0) and near(math.min(math.abs(b.l), math.abs(b.r)), L.HalfClear), "raised shoe")
					shoes += 1
				elseif p.Name == "Guide" then
					table.insert(guides, b)
				end
				if p.Name == "Destination" or p.Name == "Ahead" or p.Name == "Origin" then
					local face = -math.sign(b.front)
					local world = if stair then -face else face
					local expected = if world > 0 then run.negative else run.positive
					local here = if world > 0 then run.positive else run.negative
					local label = p:GetChildren()[1]:GetChildren()[1]
					if rackSlot and face > 0 then
						assert(inHeader, "hidden behind rack")
					end
					if p.Name == "Ahead" then
						assert(string.find(label.Text, "방면") and string.find(label.Text, "TO HALL"), "direction")
					end
					assert(
						string.find(label.Text, if p.Name == "Origin" then here else expected, 1, true),
						"wrong hall"
					)
					assert(near(origin:ToObjectSpace(p.CFrame).LookVector.Z, -face), "reversed legend")
					ways += 1
				elseif p.Name == "Runner" then
					track = b.t
				elseif p.Name == "Belt" then
					table.insert(belts, (b.b + b.t) / 2)
				end
			end
		end
	end
	assert(ways == (if rackSlot then 5 else 6) and #belts == 2, "two approaches and two belt runs")
	assert(washes == 2, "missing lintel lamp")
	assert(gate.floor == 0 or skins == 4, "missing rail termination")
	assert(shoes == 4 and #guides == (if single then 2 else 4), "incomplete threshold")
	table.sort(belts)
	assert(near(belts[2] - belts[1], 2 * portal:GetAttribute(D.Attr.Radius) * scale), "pulley pitch")
	for _, s in { -1, 1 } do
		if s > 0 and single then
			continue
		end
		local leaf = assert(portal:FindFirstChild(if s < 0 then D.Name.Left else D.Name.Right))
		local rollers, clamps, strips = 0, 0, 0
		for _, p in leaf:GetDescendants() do
			if not p:IsA("BasePart") then
				continue
			end
			assert(not p.CanCollide and not p.CanQuery and not p.CanTouch and p.Transparency == 0, p.Name)
			local b = bounds(origin, p)
			swept(b, -s * travel, fixed)
			if single then
				assert(b.r + travel <= L.HalfClear + tol, "leaf enters stair")
			end
			if p.Name == "Core" then
				for _, guide in guides do
					if math.sign(guide.l) == s then
						assert(guide.t > b.b and guide.r > b.l and guide.l < b.r, "open leaf leaves guide")
						assert(guide.r > b.l - s * travel and guide.l < b.r - s * travel, "closed leaf leaves guide")
					end
				end
			elseif p.Name == "Roller" then
				assert(near(b.b, track), "unseated roller")
				rollers += 1
			elseif p.Name == "Clamp" then
				assert(near((b.b + b.t) / 2, if s < 0 then belts[1] else belts[2]), "wrong clamp")
				clamps += 1
			elseif p.Name == "ContactStrip" then
				local edge = if s < 0 then -b.r else b.l
				assert(
					edge > clear / 2 and near(edge - travel, if single then -clear / 2 else 0),
					"seal misses meeting point"
				)
				strips += 1
			end
			moving += 1
		end
		assert(rollers == 4 and clamps == 1 and strips == 1, "incomplete carriage")
	end
end
for _, run in L.runs do
	for _, gate in run.gates do
		verify(run, gate)
	end
end
for _, run in Crossings.runs do
	assert(not L.single(run), "inner arms have room for paired leaves")
	for _, gate in run.gates do
		assert(gate.station - L.HalfHeader >= run.lo and gate.station + L.HalfHeader <= run.hi, "header beyond cut")
		if gate.floor == 0 then
			local lane = N.Plan.primary[if gate.station > 0 then 4 else 3]
			assert(gate.station - L.HalfClear >= lane[2] and gate.station + L.HalfClear <= lane[4], "outside aisle")
			assert(gate.head + L.Drive <= L.Soffit, "header above rack transition")
		else
			local deck = N.Plan.walkwayDecks[4]
			assert(
				near(gate.station - L.HalfOpening, deck[2]) and near(gate.station + L.HalfOpening, deck[4]),
				"jamb misses guard"
			)
		end
		verify(run, gate)
	end
end
verify(Crossings.stair, Crossings.stair.gates[1])
print("PASS", #root:GetChildren(), "portals", count + moving, "parts", moving, "leaf parts", lights, "local washes")
