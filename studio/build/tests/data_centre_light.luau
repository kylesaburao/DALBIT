--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/data_centre_light.luau kit studio/build/Build/DataCentreNative.luau studio/build/Build/DataCentreLight.luau
local kitSrc, nativeSrc, lightSrc = ...
local L = require("../Build/DataCentreLightLayout")
local A = require("../Build/DataCentreLayout")
local Rooms = require("../Build/DataCentreKitRooms")
local Ops = require("../Build/DataCentreKitOperations")
local Suspension = require("../Build/DataCentreKitSuspension")
local Mock = require("../../context/tests/seoul_mock")
local Kit = Mock.kit(kitSrc)
local native = Mock.load(nativeSrc, "Native", {
	["../Kit"] = Kit,
	["../BuildingFrame"] = require("../BuildingFrame"),
	Common = {},
	DataCentreLayout = A,
})
local builder = Mock.load(lightSrc, "Light", { DataCentreNative = native, DataCentreLightLayout = L })
local Rack = require("../Build/DataCentreKitRacks")
local Frame = require("../Build/DataCentreKitFrame")
local Deck = require("../Build/DataCentreDeckLayout")
local spots = L.build(Kit.DataCentre, Kit.Plan)
local counts: { [string]: number } = {}
local shadowed = 0
for _, f in spots do
	counts[f.name] = (counts[f.name] or 0) + 1
	if f.shadows then
		shadowed += 1
	end
end
assert(counts.RackFace == 50 and counts.BankSign == 2 * #A.grid.V and counts.PlantDoor == 3, "equipment")
assert(counts.Mixer == 2 * #A.engineeringAccess and counts.Keyboard == 2 * Rooms.DeskCount, "controls")
assert(counts.Table == 2 * #A.cafes and counts.Dispenser == #A.cafes and counts.Board == 2, "warm accents")
assert(counts.Crossing == 24 and counts.Threshold == 11 and counts.Flight == 4, "route")
assert(shadowed == counts.Crossing + counts.Threshold + counts.Flight, "only routes cast spot shadows")
print("PASS GUST spotlight counts", #spots, "shadowed", shadowed)

local function covers(name: string, u: number, v: number, h: number): boolean
	for _, f in spots do
		if f.name ~= name then
			continue
		end
		local x, y, z = u - f.u, v - f.v, h - f.h
		local a, b, c = f.targetU - f.u, f.targetV - f.v, f.targetH - f.h
		local d = math.sqrt(x * x + y * y + z * z)
		local cos = (x * a + y * b + z * c) / (d * math.sqrt(a * a + b * b + c * c))
		if d < f.reach * 0.92 and cos > math.cos(math.rad(f.angle / 2)) then
			return true
		end
	end
	return false
end

local scale = native.MetresPerStud
local top = A.walkwayLevels.top
local flights = Deck.flights(A.landing, A.stairs, top, Kit.Plan.STAIR_RISER * scale, Kit.Plan.CLEAR_AISLE * scale)
local centre = (A.stairs[2] + A.stairs[4]) / 2
for i, flight in flights do
	for tread = 0, flight.steps do
		local a = tread / flight.steps
		local u = flight.start + (flight.finish - flight.start) * a
		local z = flight.top + (flight.bottom - flight.top) * a
		assert(covers("Flight", u, centre, z), `flight {i} tread {tread}`)
	end
end
for _, side in { 1, 3 } do
	local rest = (flights[side].finish + flights[side + 1].start) / 2
	assert(covers("Flight", rest, centre, top / 2), "intermediate rest")
end
assert(covers("Crossing", 0, centre, top), "stair landing")
for _, p in A.doorThresholds do
	assert(covers("Threshold", p[1], p[2], top), "passenger landing")
end
for i, bay in A.cafes do
	local m = Rooms.Lounges[i].machine
	local a = math.rad(bay.yaw)
	local y = m.y + Rooms.MachineDepth / 2
	local u = bay.anchor[1] + math.cos(a) * m.x - math.sin(a) * y
	local v = bay.anchor[2] + math.sin(a) * m.x + math.cos(a) * y
	assert(covers("Dispenser", u, v, top + Rooms.Station.Head), "dispenser")
	assert(covers("Threshold", bay.entry[1], bay.entry[2], top), "lounge entry")
end
local ceiling = A.heights.room[2] - Rooms.Roof - Suspension.LiningDrop
for _, f in spots do
	if f.name == "RackFace" then
		assert(f.h > A.heights.rows[2] and f.h < A.walkwayLevels.lowest and f.v > f.targetV, "service side")
		local hits = 0
		for i, r in A.rows do
			if r[4] == f.targetV and r[1] < f.targetU and f.targetU < r[3] then
				local first = Rack.run(r, A.counts[i]).start + Rack.Pitch / 2
				local slot = (f.targetU - first) / Rack.Pitch
				assert(math.abs(slot - math.round(slot)) < 1e-6, "cabinet centre")
				hits += 1
			end
		end
		assert(hits == 1, "rack face, clear of gaps")
	elseif f.name == "Keyboard" or f.name == "Board" then
		for _, batch in Ops.acoustic(ceiling) do
			for _, block in batch.blocks do
				assert(f.h + 0.02 < block.z - block.h / 2, "spot below " .. batch.name)
			end
		end
		assert(math.abs(f.v - A.gallery_origin[2]) < Ops.ReturnOffset - Ops.ReturnLength / 2, "clear returns")
	end
end
for i = 1, Rooms.DeskCount do
	local mid = A.gallery_origin[2] + (i - (Rooms.DeskCount + 1) / 2) * Rooms.DispatchPitch
	for _, side in { -1, 1 } do
		local v = mid + side * Rooms.DispatchSeat
		local z = top + Kit.Plan.TABLE_TOP_Z * scale + Ops.Keybed
		for _, edge in { -1, 1 } do
			assert(covers("Keyboard", Ops.DispatchX - 0.31, v + edge * Ops.KeyboardWidth / 2, z), "dispatch keys")
		end
	end
end
print("PASS tread, threshold, cabinet, keyboard and serving coverage")

local room, lift, area = Mock.new("Folder"), Mock.new("Folder"), Mock.new("Folder")
local specs = {}
for preset, spec in Kit.Light do
	specs[preset] = table.clone(spec)
end
for _, name in L.Fixture do
	local p = Mock.new("Part")
	p.Name = name
	p.Parent = if name == L.Fixture.Cove then lift else room
end
builder.build(area, room, lift)
assert(#area:GetChildren() == #spots, "one carrier per spot")
for i, p in area:GetChildren() do
	local f = spots[i]
	assert(
		p.Name == f.name
			and p.Anchored
			and not p.CanCollide
			and not p.CanQuery
			and not p.CanTouch
			and p.Transparency == 1,
		p.Name
	)
	local light = p:GetChildren()[1]
	assert(light:IsA("SpotLight") and light.Face == specs[L.Preset.spot].Face, "front spot")
	local target = native.cf(f.targetU, f.targetV, f.targetH).Position
	local axis = target - p.Position
	assert((axis.Unit - p.CFrame.LookVector).Magnitude < 1e-5, p.Name .. " aim")
	assert(light.Angle == f.angle and light.Angle <= 65 and light.Angle > 0, p.Name .. " angle")
	assert(
		axis.Magnitude < light.Range * 0.7 and light.Range < 40 and light.Range == f.reach / scale,
		p.Name .. " falloff"
	)
	assert(light.Brightness == f.brightness and light.Brightness > 0 and light.Shadows == f.shadows, "output")
	assert(light.Color == (if f.cool then Kit.LightColorLed else Kit.LightColor), "colour")
	local slope = math.asin(-p.CFrame.LookVector.Y)
	assert(slope > math.rad(light.Angle / 2), p.Name .. " cone spills up")
	if not light.Shadows then
		local slab = (Frame.UpperSlab - Kit.DataCentre.MachineY) * scale
		assert(f.h - light.Range * scale > slab, p.Name .. " spills through the junction slab")
	end
end
for _, group in { room, lift } do
	for _, p in group:GetChildren() do
		local light = p:GetChildren()[1]
		local spec = Kit.Light[light.Name]
		assert(light:IsA(spec.class) and light.Brightness == spec.Brightness * L.Output[p.Name].gain, "practical")
		assert(light.Range == math.min(spec.Range, L.Output[p.Name].reach / scale), "practical reach")
	end
end
for name, spec in specs do
	for key, value in spec do
		assert(value == Kit.Light[name][key], "shared preset " .. name)
	end
end
print("PASS installed aim, falloff, warm accents and intact Kit presets")
