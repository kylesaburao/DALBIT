--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_lifts.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Walls.luau studio/build/Build/ResidenceCore.luau studio/lifts/LiftBanks.luau
-- The fitted house landing alone enables the residence stop. The static
-- tower banks remain independent of whether the residence is installed.
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, wallsSrc, coreSrc, banksSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local Geometry = require("../../lifts/LiftGeometry")
local Towers = require("../../lifts/LiftTowers")
local LiftFrame = require("../../lifts/LiftFrame")
local Landing = require("../FloorLanding")
local Targets = require("../../sky/client/TeleportTargets")
local Names = require("../../lifts/client/LiftNames")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local L, R = Kit.Lifts, Kit.Residence
local world = Mock.new("Folder")
local dalbit = Kit.folder(world, Kit.WorldRoots.Dalbit)
local building = Kit.folder(dalbit, Names.Inst.Building)

-- Only the selection and geometry dependencies execute during discovery.
local warnings: { string } = {}
local function banks()
	local modules: { [string]: any } = {
		Kit = Kit,
		LiftNames = Names,
		FloorLanding = Landing,
		LiftGeometry = Geometry,
		LiftRules = require("../../lifts/LiftRules"),
		LiftTowers = Towers,
		LiftFrame = LiftFrame,
		Dispatch = require("../../lifts/Dispatch"),
		LiftBodies = {},
		LiftBuild = {},
		LiftParts = {},
		LiftTypes = {},
		SeoulBanks = {
			read = function()
				return {}, {}, {}
			end,
		},
	}
	local function child(parent: any, key: string)
		return assert(parent[key], key)
	end
	local services = {
		ReplicatedStorage = { DalbitLifts = { LiftNames = Names.Module.Names } },
		ServerStorage = {
			WaitForChild = child,
			DalbitBuild = { WaitForChild = child, Kit = Names.Module.Kit, FloorLanding = Names.Module.FloorLanding },
		},
		CollectionService = {},
	}
	local run = assert(loadstring(banksSrc, "LiftBanks"), "load LiftBanks")
	setfenv(run, {
		workspace = world,
		game = {
			GetService = function(_: any, key: string)
				return child(services, key)
			end,
		},
		require = function(path: string)
			return child(modules, (assert(string.match(path, "[^/]+$"), path)))
		end,
		warn = function(message: string)
			table.insert(warnings, message)
		end,
		table = table,
		string = string,
	})
	return run()
end
local Banks = banks()
local function existing(root: Instance, path: string)
	local node = root
	for _, name in string.split(path, ".") do
		node = Kit.folder(node, name)
	end
end
for key, f in L.Floors do
	if key ~= L.Residence then
		existing(if L.BuildingFloors[key] then building else world, f.lobby)
	end
end
local known = 0
if L.Shuttle ~= nil then
	known += 1
	for _, f in L.Shuttle.floors do
		existing(world, f.lobby)
	end
end
local function offered(keys: { string }): boolean
	local panel = Kit.Atmosphere.Panel
	local targets = Targets.available({
		keys = string.split(panel.Teleports, Names.Separator),
		labels = string.split(panel.TeleportLabels, Names.Separator),
		groupOf = string.split(panel.TeleportGroupOf, Names.Separator),
	}, L.TeleportGroup.Moonlight, keys)
	return table.find(targets.keys, L.Residence) ~= nil
end
local root = Kit.folder(dalbit, R.Root)
local house = Kit.folder(root, R.Core)
local bare = N.model(house, R.Lobby)
local prior = Banks.moonFloors()
assert(table.find(prior, L.Residence) == nil and not offered(prior), "unfitted floor exposed")
assert(#Banks.towers() == known and #warnings == 0, "unexpected bank before fitting the landing")
bare:Destroy()
local walls = Mock.load(wallsSrc, "Walls", { Kit = Kit, BuildNames = require("../BuildNames") })
local core = Mock.load(coreSrc, "ResidenceCore", {
	ResidenceNative = N,
	Walls = walls,
	ResidenceDoorsPlan = require("../Build/ResidenceDoorsPlan"),
	["../ResidenceDoor"] = require("../ResidenceDoor"),
})
core.build(house)
local active, lobbies = Banks.moonFloors()
assert(#active == #prior + 1 and active[#active] == L.Residence and offered(active), "house stop unavailable")
for i, key in prior do
	assert(key == active[i], "existing floor changed " .. key)
end
local cars = 0
for _, bank in Geometry.banks(Kit.Plan, L, active) do
	if bank.service then
		assert(not table.find(bank.floors, L.Residence), "kitchen stop")
	else
		assert(table.find(bank.floors, L.Residence), "passenger bank excluded")
		cars += #bank.cars
	end
end
assert(cars == 6 and #lobbies[L.Residence]:GetChildren() == cars * 3, "house leaf group")
local arrival = Landing.of(Kit, L.Residence)
assert(
	math.abs(Landing.height(arrival) - (R.GroundY + R.Arrival / N.MetresPerStud)) <= Kit.Detail.JOINT_TOL,
	"arrival level"
)
assert(L.Floors[L.Residence].en == "Private Residence 1", "destination label")
local runs = Banks.towers()
assert(#runs == known and #warnings == 0, "house landing changed tower bank discovery")
if L.Shuttle ~= nil then
	assert(runs[1].tower == L.Shuttle, "NARAE shuttle missing")
end
print("PASS residence lift discovery, six house cars, independent tower banks and fitted lobby eligibility")
