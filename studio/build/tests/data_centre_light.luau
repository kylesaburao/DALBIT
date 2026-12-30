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
local Steel = require("../Build/DataCentreKitDecks")
local Partitions = require("../Build/DataCentrePartitionLayout")
local Crossings = require("../Build/DataCentrePartitionCrossings")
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
assert(counts.Crest == 1, "one central plaque")
assert(counts.Crossing == 24 and counts.Threshold == 11 and counts.Flight == 4, "route")
assert(counts.RackCable == 99 and counts.PartitionSill == 11, "local accents")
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
for _, runs in { Partitions.runs, Crossings.runs, { Crossings.stair } } do
	for _, run in runs do
		for _, gate in run.gates do
			local slim = run.alongU and gate.floor == 0
			local offset = if slim then Partitions.HalfDepth else 0
			local x, y = Partitions.uv(run, gate.station, offset)
			if run == Crossings.stair then
				assert(covers("Flight", x, y, gate.floor), gate.code)
				continue
			end
			local hits = 0
			for _, f in spots do
				if f.name == "PartitionSill" and f.targetU == x and f.targetV == y and f.targetH == gate.floor then
					assert(f.h < gate.head and not f.shadows, gate.code .. " clear of drive and leaf shadows")
					hits += 1
				end
			end
			assert(hits == 1, gate.code .. " sill centre")
			for _, side in Rack.Sides do
				local u, v = Partitions.uv(run, gate.station, offset + side * 2 * Partitions.HalfDepth)
				assert(covers("PartitionSill", u, v, gate.floor), gate.code .. " approach")
			end
		end
	end
end
-- Owner's B04 view, projected onto the cabinet face in upper metres.
assert(covers("RackCable", 6.75, -33.41, 1.26), "B04 drawers")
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
-- Physical shuttle lettering is above the operating display on the
-- door axis. Check both ends of its plate and the adjacent sill.
local shaft = Kit.DataCentre.LocalShaft
local display = Kit.Lifts.Display
local opening = Kit.Lifts.Shuttle.doors.door * scale
local doorV = (shaft[2] + shaft[4]) / 2
local base = display.z0 + display.h + display.gap + Kit.Detail.LIFT_FRAME_W
local header = (base + Kit.Plan.LOBBY_H) * scale / 2
for _, level in { 0, top } do
	for _, side in { -1, 1 } do
		local v = doorV + side * opening / 2
		assert(covers("Threshold", shaft[3] + 2 * Kit.Detail.SIGN_T * scale, v, level + header), "shuttle legend")
		assert(covers("Threshold", shaft[3] + 0.35, v, level), "shuttle sill")
	end
end
for i, bay in A.cafes do
	local m = Rooms.Lounges[i].machine
	local a = math.rad(bay.yaw)
	local y = m.y + Rooms.MachineDepth / 2
	local u = bay.anchor[1] + math.cos(a) * m.x - math.sin(a) * y
	local v = bay.anchor[2] + math.sin(a) * m.x + math.cos(a) * y
	assert(covers("Dispenser", u, v, top + Rooms.Station.Head), "dispenser")
	local function label(x: number, z: number)
		local face = Kit.Detail.SIGN_T * scale
		assert(
			covers(
				"Dispenser",
				u + math.cos(a) * x - math.sin(a) * face,
				v + math.sin(a) * x + math.cos(a) * face,
				top + z
			),
			"machine label " .. i
		)
	end
	local station = Rooms.Station
	for _, s in { -1, 1 } do
		label(s * station.LegendWidth / 2, station.FasciaBottom + station.HeaderHeight / 2)
	end
	label(station.CupX, station.Tray + station.LegendRise)
	label(station.LeverX, station.Tray + station.LegendRise)
	label(-0.615, 0.26)
	assert(covers("Threshold", bay.entry[1], bay.entry[2], top), "lounge entry")
	for _, side in { -1, 1 } do
		local dx, dy = side * bay.clear / 4, 1.65
		assert(
			covers(
				"Threshold",
				bay.entry[1] + math.cos(a) * dx - math.sin(a) * dy,
				bay.entry[2] + math.sin(a) * dx + math.cos(a) * dy,
				top
			),
			"first grate"
		)
	end
end
-- The oblique W2 approach sees the +U sides instead of the ties.
-- Snap the projected crop corners and centre to real longitudinal bars.
local span = A.walkwayDecks[6]
local rakes = 0
for _, f in spots do
	if
		f.name ~= "Threshold"
		or f.targetU < span[1]
		or f.targetU > span[3]
		or f.targetV < span[2]
		or f.targetV > span[4]
	then
		continue
	end
	rakes += 1
	assert(f.shadows and not f.cool and f.h > f.reach, "warm W2 beam stops above machine floor")
	-- across.jpg at 1862x1080, (875,607)..(994,644), projected onto the deck in metres.
	for _, p in { { 25.64, -32.81 }, { 26.60, -32.04 }, { 26.72, -33.96 }, { 27.48, -33.35 }, { 26.68, -33.12 } } do
		local u = (math.floor(p[1] / Steel.Pitch) + 0.5) * Steel.Pitch
		local side = u + Steel.Bar / 2
		local du, dv, dh = f.u - side, f.v - p[2], f.h - top
		-- A grazing beam leaves the vertical face dark. The next bar
		-- must also clear a ray to the bottom edge of this one.
		assert(du > 0.35 * math.sqrt(du ^ 2 + dv ^ 2 + dh ^ 2), "W2 side incidence")
		assert(du * Steel.BarDepth < dh * (Steel.Pitch - Steel.Bar), "W2 self shadow")
		assert(covers(f.name, side, p[2], top - Steel.BarDepth), "W2 bar side")
		assert(covers(f.name, u, p[2], top), "W2 bar crown")
	end
	local middle = (span[1] + span[3]) / 2
	for _, side in { -1, 1 } do
		assert(covers(f.name, middle + side * (span[3] - span[1]) / 4, span[2], top), "W2 sill")
	end
	assert(covers(f.name, middle, (span[2] + span[4]) / 2, top), "straight W2 approach")
end
assert(rakes == 1, "one W2 entry beam")
local ceiling = A.heights.room[2] - Rooms.Roof - Suspension.LiningDrop
local lit: { [number]: boolean } = {}
for _, f in spots do
	if f.name == "RackFace" or f.name == "RackCable" then
		assert(f.h > A.heights.rows[2] and f.h < A.walkwayLevels.lowest and f.v > f.targetV, "service side")
		local hits = 0
		for i, r in A.rows do
			if (r[2] + r[4]) / 2 + Rack.Face == f.targetV and r[1] < f.targetU and f.targetU < r[3] then
				local first = Rack.run(r, A.counts[i]).start + Rack.Pitch / 2
				local slot = (f.targetU - first) / Rack.Pitch
				assert(math.abs(slot - math.round(slot)) < 1e-6, "cabinet centre")
				lit[i] = true
				if f.name == "RackCable" then
					local v = (r[2] + r[4]) / 2 + Rack.plane(1)
					assert(covers(f.name, f.targetU + Rack.TagU, v, Rack.First), "upper fibre comb")
					for _, side in Rack.Sides do
						assert(covers(f.name, f.targetU + side * Rack.Pitch / 2, f.targetV, Rack.First), "cabinet edge")
					end
				end
				hits += 1
			end
		end
		assert(hits == 1, "rack face, clear of gaps")
		for _, pipe in Rack.Mains do
			assert(covers(f.name, f.targetU + pipe.x, f.targetV + pipe.y - Rack.Face, Rack.First), "water main")
		end
	elseif f.name == "Threshold" and f.v == doorV then
		assert(f.h < A.walkwayLevels.lowest or f.h > top, "shuttle lamp clear of apron")
	elseif f.name == "Keyboard" or f.name == "Board" or f.name == "Crest" then
		if f.name == "Keyboard" or f.name == "Crest" then
			assert(f.h - f.reach - 0.02 > top + 0.09, "no light through desk or below plaque")
		end
		for _, batch in Ops.acoustic(ceiling) do
			for _, block in batch.blocks do
				assert(f.h + 0.02 < block.z - block.h / 2, "spot below " .. batch.name)
			end
		end
		assert(math.abs(f.v - A.gallery_origin[2]) < Ops.ReturnOffset - Ops.ReturnLength / 2, "clear returns")
	end
end
for i in A.rows do
	assert(lit[i], Rack.id(i) .. " has no cabinet highlight")
end
for _, s in { -1, 1 } do
	local x = Ops.WallX + Ops.WallDepth / 2 + Ops.WallRelief + Ops.PlaqueDepth + Kit.Detail.SIGN_T * scale
	for _, endV in { -1, 1 } do
		assert(
			covers(
				"Crest",
				x,
				A.gallery_origin[2] + endV * Ops.PlaqueWidth / 2,
				top + Ops.CaseLift + s * Ops.PlaqueHeight / 8
			),
			"crest lettering"
		)
	end
end
for i = 1, Rooms.DeskCount do
	local mid = A.gallery_origin[2] + (i - (Rooms.DeskCount + 1) / 2) * Rooms.DispatchPitch
	for _, side in { -1, 1 } do
		local v = mid + side * Rooms.DispatchSeat
		local work = top + Kit.Plan.TABLE_TOP_Z * scale
		local screen = Ops.DispatchX + Ops.MonitorOffset - Ops.MonitorDepth / 2 - Ops.ScreenDepth
		assert(not covers("Keyboard", screen, v, work + Ops.MonitorLift - Ops.ScreenHeight / 2), "screen stays dark")
		for _, batch in Ops.keyboard() do
			for _, key in batch.blocks do
				local u = Ops.DispatchX - Ops.KeyboardSetback + key.y
				assert(covers("Keyboard", u, v - key.x, work + Ops.Keybed + key.h), "dispatch keys")
			end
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
