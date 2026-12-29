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
local names = L.Name
local counts: { [string]: number } = {}
local apron = Kit.DataCentre.LocalApron
local lights = L.build(apron)
for _, f in lights do
	assert(f.width > 0 and f.depth > 0 and f.h > 0 and f.h < A.heights.trusses[1], f.name)
	counts[f.name] = (counts[f.name] or 0) + 1
	if f.name == names.day then
		assert(f.cool and f.preset == L.Preset.hall and f.h == 13.35, "GUST daylight")
	elseif f.name == names.aisle then
		assert(f.cool and f.h > A.heights.rows[2] and f.h < A.walkwayLevels.lowest, "inspection clearance")
	elseif f.name == names.canopy then
		assert(not f.cool and f.h > A.walkwayLevels.top, "warm lounge")
	elseif f.name == names.room then
		local board = Ops.WallX + Ops.WallDepth / 2 + Ops.WallRelief + Ops.CaseDepth + Ops.DisplayDepth
		local endV = math.abs(f.v - A.gallery_origin[2]) + f.depth / 2
		assert(not f.cool and f.h > A.walkwayLevels.top + Rooms.Lintel, "warm cove above doors")
		assert(f.u - f.width / 2 > board and f.u + f.width / 2 < Suspension.GlassSide, "board and glazing")
		assert(endV < Suspension.GlassEnd - Suspension.PortalDepth / 2, "both portal heads")
		assert(endV < Ops.ReturnOffset - Ops.ReturnLength / 2, "both acoustic returns")
		assert(f.width / 2 > Ops.DispatchX + Ops.MonitorOffset and f.depth / 2 > Rooms.DispatchPitch, "desks")
	end
end
assert(counts[names.day] == 30 and counts[names.machine] == 4, "hall pools")
assert(counts[names.bench] == #A.engineering and counts[names.canopy] == #A.cafes, "task areas")
assert(counts[names.aisle] < #A.rows and counts[names.under] > 0, "shared service runs and suspended paths")
assert(counts[names.stair] == 2 and counts[names.lift] == 3 and counts[names.room] == 1, "public route")

-- Sample both ends at the first and last cabinet centre. A broken bank
-- must not leave a split run dark, or stack multiple sources over it.
for i, row in A.rows do
	local half = (row[3] - row[1]) / (2 * A.counts[i])
	local v = row[4] + (row[4] - row[2]) / 2
	for _, u in { row[1] + half, row[3] - half } do
		local covering = 0
		for _, f in lights do
			if f.name == names.aisle and math.abs(u - f.u) <= f.width / 2 and math.abs(v - f.v) <= f.depth / 2 then
				covering += 1
			end
		end
		assert(covering == 1, "inspection coverage at row " .. i)
	end
end
print("PASS GUST area lights", #lights, "inspection banks", counts[names.aisle], "walk edges", counts[names.under])

-- Exercise all real Kit presets on a sample of each fixture type.
local room, lift, area = Mock.new("Folder"), Mock.new("Folder"), Mock.new("Folder")
local specs = {}
for preset, spec in Kit.Light do
	specs[preset] = table.clone(spec)
end
local fixtureCount = 0
for _, name in L.Fixture do
	local p = Mock.new("Part")
	p.Name = name
	p.Parent = if name == L.Fixture.Cove then lift else room
	fixtureCount += 1
end
builder.build(area, room, lift)
-- Broad pools stay below one third of the shared preset, while route
-- and task lights retain the brighter accents at labels and desks.
local function checkOutput(name: string, gain: number, areaLight: boolean)
	if areaLight and name ~= names.stair and name ~= names.lift then
		assert(gain <= 1 / 3, name .. " broad wash")
	else
		assert(gain >= 0.4, name .. " accent")
	end
end
local total = 0
for _, group in { area, room, lift } do
	for _, p in group:GetChildren() do
		local light = p:GetChildren()[1]
		assert(light ~= nil and light:IsA("Light"), p.Name)
		local spec = specs[light.Name]
		assert(light.Brightness > 0 and light.Brightness < spec.Brightness, p.Name .. " dimmer")
		checkOutput(p.Name, light.Brightness / spec.Brightness, group == area)
		local reach = math.min(spec.Range, L.Output[p.Name].reach / native.MetresPerStud)
		assert(light.Range > 0 and light.Range == reach, p.Name .. " reach")
		assert(
			Kit.Light[light.Name].Brightness == spec.Brightness and Kit.Light[light.Name].Range == spec.Range,
			"shared preset"
		)
		if group == area then
			assert(not p.CanQuery and not p.CanCollide and p.Transparency == 1, p.Name .. " emitter")
			assert(light.Shadows, p.Name .. " keeps shadows")
			local f = lights[total + 1]
			if p.Name == names.room then
				local ceiling = A.heights.room[2] - Rooms.Roof - Suspension.LiningDrop
				local top = p.Position.Y + p.Size.Y / 2
				for _, batch in Ops.acoustic(ceiling) do
					for _, block in batch.blocks do
						local underside = native.cf(0, 0, block.z - block.h / 2).Position.Y
						assert(top < underside, "warm cove below " .. batch.name)
					end
				end
			end
			local target = if f.h > A.walkwayLevels.top and not f.cool then A.walkwayLevels.top else 0
			assert(light.Range * native.MetresPerStud > f.h - target, p.Name .. " floor reach")
		end
		total += 1
	end
end
assert(total == #lights + fixtureCount, "local light count")
print("PASS GUST local fixture dimmers and reach with intact Kit presets")
