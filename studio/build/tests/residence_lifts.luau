--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_lifts.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Walls.luau studio/build/Build/ResidenceCore.luau studio/build/Build/ResidenceLifts.luau studio/lifts/LiftBanks.luau
-- Exercise actual LiftBanks discovery first on the structural shell,
-- then with both installed lobbies, then with a missing domestic landing.
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, wallsSrc, coreSrc, liftsSrc, banksSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local Geometry = require("../../lifts/LiftGeometry")
local Towers = require("../../lifts/LiftTowers")
local LiftFrame = require("../../lifts/LiftFrame")
local Landing = require("../FloorLanding")
local Frame = require("../BuildingFrame")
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
assert(#Banks.towers() == known and #warnings == 1, "absent local lift accepted")
bare:Destroy()
local walls = Mock.load(wallsSrc, "Walls", { Kit = Kit, BuildNames = require("../BuildNames") })
local core = Mock.load(coreSrc, "ResidenceCore", { ResidenceNative = N, Walls = walls })
local lifts = Mock.load(liftsSrc, "ResidenceLifts", { ResidenceNative = N, ResidenceCore = core })
core.build(house)
local localLift = Kit.folder(root, R.Lifts)
lifts.build(localLift)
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
local tol = Kit.Detail.JOINT_TOL
local scale = N.MetresPerStud
local function near(a: number, b: number): boolean
	return math.abs(a - b) <= tol
end
assert(near(Landing.height(arrival), R.GroundY + R.Arrival / scale), "arrival level")
assert(L.Floors[L.Residence].en == "Private Residence 1", "destination label")
local runs = Banks.towers()
assert(#runs == known + 1 and #warnings == 1, "both domestic stops required")
local run = runs[#runs]
assert(run.tower == L.Domestic and #run.spec.cars == 1 and #run.spec.floors == 2, "domestic bank")
local shaft, door = run.shafts[1], run.doors[1]
local box = R.Domestic
local function at(p: BasePart)
	local wx, wy, wz = Frame.plateToWorld(Kit.Building, p.Position.X, -p.Position.Z, p.Position.Y - Kit.Y0)
	local xy = LiftFrame.toLocal(run.frame, { wx, -wz })
	return xy[1], xy[2], wy
end
assert(near((door.face - Kit.Building.siteX) * scale, box.u1), "wrong face")
assert(near((door.mid - Kit.Building.siteY) * scale, (box.v0 + box.v1) / 2), "wrong vestibule")
assert(near((shaft.back - L.CarGap - Kit.Detail.LEAF_T - Kit.Building.siteX) * scale, box.u0), "rear wall")
assert(run.served.carH + L.CarCeilingT + Kit.Detail.LEAF_T < (N.Plan.DomesticTop - R.Arrival) / scale, "roof collision")
for i, key in run.spec.floors do
	local level = run.served.floors[key].z + Kit.Y0
	assert(near(level, if i == 1 then R.GroundY else Landing.height(arrival)), "domestic level")
	local leaves, seams = 0, 0
	for _, p in run.lobbies[key]:GetDescendants() do
		if p.Name == L.DoorName or p.Name == L.Seam.name then
			local x, y, z = at(p)
			assert(near(x, door.x) and near(z - p.Size.Y / 2, level), "door plane")
			assert(not p.Locked and p.Anchored, "unmovable leaf")
			if p.Name == L.DoorName then
				assert(
					p.CanCollide and (near(y - p.Size.X / 2, door.a0) or near(y + p.Size.X / 2, door.a1)),
					"leaf edge"
				)
				leaves += 1
			else
				assert(not p.CanCollide and near(y + p.Size.X / 2, door.mid), "seam edge")
				seams += 1
			end
		elseif p:IsA("BasePart") then
			assert(p.Locked and p:GetAttribute(Kit.STRUCTURAL), p.Name .. " unlocked")
		end
	end
	assert(leaves == 2 and seams == 1, "incomplete local front")
end
run.lobbies[run.spec.home]:Destroy()
assert(#Banks.towers() == known and #warnings == 2, "partial bank activated")
local off, changed = string.gsub(kitSrc, "(Kit%.Residence = table%.freeze%({%s*Enabled = )true", "%1false", 1)
assert(changed == 1, "missing residence switch")
local disabled = Mock.kit(off)
assert(
	disabled.Lifts.Floors[L.Residence] == nil and disabled.Lifts.Domestic == nil and #disabled.Lifts.Towers == known,
	"disabled access"
)
print("PASS residence lift discovery, six house cars, two domestic stops, missing landing and disabled switch")
