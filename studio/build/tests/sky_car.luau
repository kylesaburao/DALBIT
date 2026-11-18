--!strict
-- Offline test of the sky car's template (studio/build/Build/SkyCar.luau; brief 68 item 76, the accepted Lens car):
--   - SkyCarRecipes' string is docs/detail-notes/68/sky-car-lens-recipes.json byte for byte (the artifact's source is
--     the one home of the recipes; the module carries it verbatim);
--   - on studio/gates/tests/build_mock_test.luau's mock of the Roblox API, once it has built the Building,
--     sky_car_harness.luau builds the template and checks every recipe element, the counts (36 unions of 199
--     primitives, 73 parts) and SkyCarAdditions' entries (the plates, end lamps and landing light: each as its entry,
--     dressed with its lights and screens, facing out and clear of the car's own trim), every runtime name of
--     SkyCarNames.Part, the rigs' attributes through SkyCarModel's map and its sign rule, and Root's frame, then a car SkyCarBuild assembles from it (only Root anchored, every part on
--     its joint, the rigs and gas struts on their Motor6Ds), its mass and modes (the hull carrying
--     Kit.SkyCar.Piloted.Mass, the Piloted mode, setMode keeping the pose, setPilot and riderMass) and SkyCarMotion
--     posing it by Root and the joints (sky_car_assembly.luau's header lists those checks); it prints the template's
--     instance count.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/build/tests/sky_car.luau studio/build/tests/sky_car.luau studio/build/tests/sky_car_harness.luau studio/gates/tests/build_mock_test.luau docs/detail-notes/68/sky-car-lens-recipes.json kit studio/build/tests/sky_car_elements.luau studio/build/tests/sky_car_names.luau studio/build/tests/sky_car_model.luau studio/build/tests/sky_car_trim.luau studio/build/tests/sky_car_assembly.luau studio/build/Plan.luau studio/build/Snapshot.luau studio/build/BuildNames.luau studio/build/BuildingFrame.luau studio/build/Catalogue.luau studio/build/MoonPlan.luau studio/build/PlaceNames.luau studio/build/SkyCarRecipes.luau studio/build/SkyCarAdditions.luau studio/build/Build/init.luau studio/build/Build/Ambient.client.luau studio/build/Build/Architecture.luau studio/build/Build/ArchitectureSpec.luau studio/build/Build/Circulation.luau studio/build/Build/Club.luau studio/build/Build/ClubLaserLayout.luau studio/build/Build/ClubLasers.luau studio/build/Build/ClubRig.client.luau studio/build/Build/Common.luau studio/build/Build/Core.luau studio/build/Build/CosmeticMeshPlan.luau studio/build/Build/CosmeticMeshes.luau studio/build/Build/Dining.luau studio/build/Build/DoorSwing.server.luau studio/build/Build/Facade.luau studio/build/Build/Fitout.luau studio/build/Build/Furniture.luau studio/build/Build/GroundHall.luau studio/build/Build/Hall.luau studio/build/Build/HallGear.luau studio/build/Build/HallGearLayout.luau studio/build/Build/HallLights.luau studio/build/Build/HallLightsLayout.luau studio/build/Build/HwaDetail.luau studio/build/Build/Ink.luau studio/build/Build/Moon.luau studio/build/Build/MusicRooms.client.luau studio/build/Build/OnFrame.luau studio/build/Build/PlaceSeats.luau studio/build/Build/PropZonesLower.luau studio/build/Build/PropZonesMain.luau studio/build/Build/Props.luau studio/build/Build/Raft.luau studio/build/Build/Room.luau studio/build/Build/RoomSteps.luau studio/build/Build/SeatResponse.server.luau studio/build/Build/Service.luau studio/build/Build/SkyCar.luau studio/build/Build/Sound.luau studio/build/Build/Stair.luau studio/build/Build/Structure.luau studio/build/Build/Surfaces.luau studio/build/Build/Systems.luau studio/build/Build/UmbraParts.luau studio/build/Build/Walls.luau studio/build/Build/ZonesClub.luau studio/build/Build/ZonesHwaDecor.luau studio/build/Build/ZonesLowerBars.luau studio/build/Build/ZonesLowerHwa.luau studio/build/Build/ZonesMain.luau studio/build/Build/ZonesUmbra.luau studio/npc/Claims.luau studio/npc/HostRules.luau studio/npc/SeatBench.luau studio/npc/SeatGroups.luau studio/npc/SeatOrder.luau studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarNames.luau studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarRig.luau studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarTypes.luau studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarVec.luau studio/services/ServerScriptService/DalbitSkyCar/SkyCarModel.luau studio/services/ServerScriptService/DalbitSkyCar/SkyCarBuild.luau studio/services/ServerScriptService/DalbitSkyCar/SkyCarMass.luau studio/services/ServerScriptService/DalbitSkyCar/SkyCarBodies.luau studio/services/ServerScriptService/DalbitSkyCar/SkyCarBodyGroups.luau studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarMotion.luau studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPadLights.luau studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPath.luau studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPose.luau studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarFlight.luau studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarFlown.luau studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarProbe.luau studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotNames.luau studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarSteer.luau studio/services/ReplicatedStorage/DalbitShared/Scope.luau ls:studio/build/Build
-- The command is this test's one list of the mock's sources (studio/build/tests/mock_sources.luau reads it: it passes
-- this file first, keys the paths after `kit` as build_mock_test.py does, and fails by name on a Build module the
-- command doesn't pass yet, from the last source, `ls:studio/build/Build`); the recipes' JSON before `kit` is the
-- byte check's. Prints the harness's lines and ends "ALL PASS (<n> checks)"; errors on a failure.
local selfSrc: string, harnessSrc: string, mockSrc: string, docsSrc: string, kitSrc: string = ...
local MockSources = require("./mock_sources")
local SkyCarRecipes = require("../SkyCarRecipes")

local MODULE = "sky_car: "
local TEST = "studio/build/tests/sky_car.luau"
-- the first source after `kit`: the five before it are this file, the harness, the mock, the recipes' JSON and Kit
local FIRST_AFTER_KIT = 6

assert(SkyCarRecipes == docsSrc, MODULE .. "SkyCarRecipes is not docs/detail-notes/68/sky-car-lens-recipes.json")
print("ok    SkyCarRecipes is the recipes' JSON byte for byte (" .. #docsSrc .. " bytes)")

local sources = MockSources.read(selfSrc, TEST, kitSrc, { select(FIRST_AFTER_KIT, ...) })
local mock = assert(loadstring(mockSrc, "build_mock_test"))
local status = mock(sources, { harness = harnessSrc, gate = sources })
assert(status == 0, MODULE .. "the harness failed")
