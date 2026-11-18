--!strict
-- Offline test of the G elevator hall in GUST's ground hall (studio/build/Build/GroundHall.luau): builds the Building
-- on studio/gates/tests/build_mock_test.luau's mock of the Roblox API, then hands the mock to ground_hall_harness.luau,
-- which builds the hall on the G frame (Kit.GroundHall) and runs its checks (its header lists them). Run from the repo
-- root:
--     python3 studio/gates/luau_bundle.py studio/build/tests/ground_hall.luau studio/build/tests/ground_hall.luau studio/build/tests/ground_hall_harness.luau studio/gates/tests/build_mock_test.luau studio/context/ContextPlan.luau kit studio/build/Plan.luau studio/build/Snapshot.luau studio/build/BuildNames.luau studio/build/BuildingFrame.luau studio/build/Catalogue.luau studio/build/MoonPlan.luau studio/build/PlaceNames.luau studio/build/Build/init.luau studio/build/Build/Ambient.client.luau studio/build/Build/Architecture.luau studio/build/Build/ArchitectureSpec.luau studio/build/Build/Circulation.luau studio/build/Build/Club.luau studio/build/Build/ClubLaserLayout.luau studio/build/Build/ClubLasers.luau studio/build/Build/ClubRig.client.luau studio/build/Build/Common.luau studio/build/Build/Core.luau studio/build/Build/CosmeticMeshPlan.luau studio/build/Build/CosmeticMeshes.luau studio/build/Build/Dining.luau studio/build/Build/DoorSwing.server.luau studio/build/Build/Facade.luau studio/build/Build/Fitout.luau studio/build/Build/Furniture.luau studio/build/Build/GroundHall.luau studio/build/Build/Hall.luau studio/build/Build/HallGear.luau studio/build/Build/HallGearLayout.luau studio/build/Build/HallLights.luau studio/build/Build/HallLightsLayout.luau studio/build/Build/HwaDetail.luau studio/build/Build/Ink.luau studio/build/Build/Moon.luau studio/build/Build/MusicRooms.client.luau studio/build/Build/OnFrame.luau studio/build/Build/PlaceSeats.luau studio/build/Build/PropZonesLower.luau studio/build/Build/PropZonesMain.luau studio/build/Build/Props.luau studio/build/Build/Raft.luau studio/build/Build/Room.luau studio/build/Build/RoomSteps.luau studio/build/Build/SeatResponse.server.luau studio/build/Build/Service.luau studio/build/Build/SkyCar.luau studio/build/Build/Sound.luau studio/build/Build/Stair.luau studio/build/Build/Structure.luau studio/build/Build/Surfaces.luau studio/build/Build/Systems.luau studio/build/Build/UmbraParts.luau studio/build/Build/Walls.luau studio/build/Build/ZonesClub.luau studio/build/Build/ZonesHwaDecor.luau studio/build/Build/ZonesLowerBars.luau studio/build/Build/ZonesLowerHwa.luau studio/build/Build/ZonesMain.luau studio/build/Build/ZonesUmbra.luau studio/npc/Claims.luau studio/npc/HostRules.luau studio/npc/SeatBench.luau studio/npc/SeatGroups.luau studio/npc/SeatOrder.luau ls:studio/build/Build
-- The command is this test's one list of the mock's sources: it passes this file first, and the test reads the paths
-- after `kit` from the command above and keys each by its path under studio/build, as build_mock_test.py does (`kit`,
-- Kit's chunk with its siblings inlined, is Kit.luau); the context plan's source before `kit` goes to the harness, which
-- sets it beside the build as the place holds it. The last source, `ls:studio/build/Build`, lets the test fail by name
-- on a Build module the command doesn't pass yet. Prints the harness's lines and ends "ALL PASS (<n> checks)"; errors
-- on a failure.
local selfSrc: string, harnessSrc: string, mockSrc: string, contextSrc: string, kitSrc: string = ...
local rest = { select(6, ...) }

local MODULE = "ground_hall"
local COMMAND = "luau_bundle.py studio/build/tests/ground_hall.luau "
local KIT_TOKEN = "kit"
local LS_PREFIX = "ls:"
local BUILD_DIR = "studio/build/"
local STUDIO_DIR = "studio/"
local UP = "../"
local KIT_KEY = "Kit.luau"
local LUAU = "%.luau$"
local BUILD_KEY = "Build/"

-- the paths after `kit` on the command line in the header, in order
local line = assert(
	string.match(selfSrc, "\n%-%-%s+python3 studio/gates/" .. string.gsub(COMMAND, "%p", "%%%0") .. "([^\n]*)"),
	MODULE .. ": no run command in the header"
)
local tokens: { string } = {}
for token in string.gmatch(line, "%S+") do
	table.insert(tokens, token)
end
local paths: { string } = {}
local afterKit = false
for _, token in tokens do
	if afterKit and string.sub(token, 1, #LS_PREFIX) ~= LS_PREFIX then
		table.insert(paths, token)
	end
	afterKit = afterKit or token == KIT_TOKEN
end
assert(#paths + 1 == #rest, string.format("%s: %d paths in the header, %d sources passed", MODULE, #paths, #rest - 1))

local sources: { [string]: string } = { [KIT_KEY] = kitSrc }
for i, path in paths do
	local key = if string.sub(path, 1, #BUILD_DIR) == BUILD_DIR
		then string.sub(path, #BUILD_DIR + 1)
		else UP .. string.sub(path, #STUDIO_DIR + 1)
	sources[key] = rest[i]
end
local missing: { string } = {}
for name in string.gmatch(rest[#rest], "[^\n]+") do
	if string.match(name, LUAU) and sources[BUILD_KEY .. name] == nil then
		table.insert(missing, name)
	end
end
assert(#missing == 0, MODULE .. ": add to the header's command: " .. table.concat(missing, ", "))

local mock = assert(loadstring(mockSrc, "build_mock_test"))
local status = mock(sources, { harness = harnessSrc, gate = contextSrc })
assert(status == 0, MODULE .. ": the harness failed")
