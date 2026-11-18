--!strict
-- Offline tests for where a server stands behind a seat at a table (studio/npc/ServeSpot.luau, LifeStaff.serverWant's
-- stand: Kit.Npc.ServeGap past ServeSpot.backOf). Its pure rules are tested here; then the Building is built on
-- studio/gates/tests/build_mock_test.luau's mock of the Roblox API (on Kit.Building's frame) and servespot_harness.luau
-- runs ServeSpot.backOf on every real chair (its header lists the checks: lower west room 4's chair E1, whose stand
-- MOONLIGHT's Play found no path to, and every table chair's stand on both floors). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/npc/tests/servespot.luau studio/npc/tests/servespot.luau studio/npc/tests/servespot_harness.luau studio/gates/tests/build_mock_test.luau kit studio/build/Plan.luau studio/build/Snapshot.luau studio/build/BuildNames.luau studio/build/BuildingFrame.luau studio/build/Catalogue.luau studio/build/MoonPlan.luau studio/build/PlaceNames.luau studio/build/Build/init.luau studio/build/Build/Ambient.client.luau studio/build/Build/Architecture.luau studio/build/Build/ArchitectureSpec.luau studio/build/Build/Circulation.luau studio/build/Build/Club.luau studio/build/Build/ClubLaserLayout.luau studio/build/Build/ClubLasers.luau studio/build/Build/ClubRig.client.luau studio/build/Build/Common.luau studio/build/Build/Core.luau studio/build/Build/CosmeticMeshPlan.luau studio/build/Build/CosmeticMeshes.luau studio/build/Build/Dining.luau studio/build/Build/DoorSwing.server.luau studio/build/Build/Facade.luau studio/build/Build/Fitout.luau studio/build/Build/Furniture.luau studio/build/Build/GroundHall.luau studio/build/Build/Hall.luau studio/build/Build/HallGear.luau studio/build/Build/HallGearLayout.luau studio/build/Build/HallLights.luau studio/build/Build/HallLightsLayout.luau studio/build/Build/HwaDetail.luau studio/build/Build/Ink.luau studio/build/Build/Moon.luau studio/build/Build/MusicRooms.client.luau studio/build/Build/OnFrame.luau studio/build/Build/PlaceSeats.luau studio/build/Build/PropZonesLower.luau studio/build/Build/PropZonesMain.luau studio/build/Build/Props.luau studio/build/Build/Raft.luau studio/build/Build/Room.luau studio/build/Build/RoomSteps.luau studio/build/Build/SeatResponse.server.luau studio/build/Build/Service.luau studio/build/Build/SkyCar.luau studio/build/Build/Sound.luau studio/build/Build/Stair.luau studio/build/Build/Structure.luau studio/build/Build/Surfaces.luau studio/build/Build/Systems.luau studio/build/Build/UmbraParts.luau studio/build/Build/Walls.luau studio/build/Build/ZonesClub.luau studio/build/Build/ZonesHwaDecor.luau studio/build/Build/ZonesLowerBars.luau studio/build/Build/ZonesLowerHwa.luau studio/build/Build/ZonesMain.luau studio/build/Build/ZonesUmbra.luau studio/npc/Claims.luau studio/npc/HostRules.luau studio/npc/SeatBench.luau studio/npc/SeatGroups.luau studio/npc/SeatOrder.luau ls:studio/build/Build
-- The command is this test's one list of the mock's sources: it passes this file first, and the test reads the paths
-- after `kit` from the command above and keys each by its path under studio/build, as build_mock_test.py does (`kit`,
-- Kit's chunk with its siblings inlined, is Kit.luau). The last source, `ls:studio/build/Build`, lets the test fail by
-- name on a Build module the command doesn't pass yet. It prints one line per test and the harness's lines, and ends
-- "ALL PASS (<n> checks)"; it errors on a failure. Each test says the failure it catches.
local selfSrc: string, harnessSrc: string, mockSrc: string, kitSrc: string = ...
local rest = { select(5, ...) }
local ServeSpot = require("../ServeSpot")

local MODULE = "servespot"
local COMMAND = "luau_bundle.py studio/npc/tests/servespot.luau "
local KIT_TOKEN = "kit"
local LS_PREFIX = "ls:"
local BUILD_DIR = "studio/build/"
local STUDIO_DIR = "studio/"
local UP = "../"
local KIT_KEY = "Kit.luau"
local LUAU = "%.luau$"
local BUILD_KEY = "Build/"
local TOL = 1e-9 -- studs: float error on the sums below

-- ---------------------------------------------------------------- the pure rules
local passed = 0
local function check(ok: boolean, what: string)
	if not ok then
		error("FAIL " .. what, 2)
	end
	print("ok    " .. what)
	passed += 1
end

-- an unturned flat box centred on (x, z), sx across X and sz along Z
local function box(x: number, z: number, sx: number, sz: number): ServeSpot.Box
	return { x = x, z = z, axes = { { x = sx / 2, z = 0 }, { x = 0, z = 0 }, { x = 0, z = sz / 2 } } }
end
local BACK = { x = 0, z = 1 } -- behind a seat facing world -Z

-- catches: a stand measured from the Seat part's back face alone (the chair's back legs and crest behind it ignored)
local seat = box(0, 0, 2, 1.5)
check(
	math.abs(ServeSpot.reach(seat, BACK, { box(0, 0.8, 2, 0.4) }) - 1.0) < TOL,
	"reach: a back rail behind the seat sets the reach (its back face, 1.0, past the seat's 0.75)"
)
-- catches: a reach shorter than the seat's own (a chair whose parts all sit under the seat)
check(
	math.abs(ServeSpot.reach(seat, BACK, { box(0, 0, 1, 0.5) }) - 0.75) < TOL,
	"reach: never less than the seat's own back face"
)
-- catches: a part beside the seat (a neighbour's arm, another seat on one bench) taken as behind it
check(
	math.abs(ServeSpot.reach(seat, BACK, { box(3, 4, 2, 2) }) - 0.75) < TOL,
	"reach: a part clear of the seat's span across it does not count"
)
-- catches: the parts' extents taken along their own axes, not along the seat's back (a crest piece turned on the chair)
local s = math.sqrt(0.5)
local turned: ServeSpot.Box =
	{ x = 0, z = 1, axes = { { x = s, z = s }, { x = 0, z = 0 }, { x = -0.1 * s, z = 0.1 * s } } }
check(
	math.abs(ServeSpot.reach(seat, BACK, { turned }) - (1 + s + 0.1 * s)) < TOL,
	"reach: a turned part reaches its own extent along the seat's back"
)

-- ---------------------------------------------------------------- the real chairs, on the mock's build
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
local harnessPassed = mock(sources, { harness = harnessSrc, gate = ServeSpot })
print(string.format("ALL PASS (%d checks)", passed + harnessPassed))
