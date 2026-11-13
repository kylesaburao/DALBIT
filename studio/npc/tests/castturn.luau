-- Offline tests for the frame a body's clearance box stands square to (NpcCast.turnWith, the rule under turnAt, bodyBox
-- and clear): the Building's frame on its floors, unturned elsewhere, and exactly unturned at the identity frame. A
-- room check against a wall turned by a frame gives the verdict the same check gives against the unturned wall at the
-- identity frame. NpcSense.probe's swept box is bodyBox's: turned by the frame on the Building's floors over its plate,
-- exactly unturned elsewhere (probe run over stand-ins for the Roblox API, set in each module's environment for the run).
-- And Kit.Npc.StandFrame (the real Kit) covers the Building's floors alone. Kit comes in as source text
-- with the stubs' host (kitload.luau loads it). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/npc/tests/castturn.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below
-- are the tests' own (not Kit's), apart from the Kit.Npc.StandFrame test's, which reads Kit. The box is turned as bodyBox turns it, CFrame.new(middle) *
-- CFrame.Angles(0, turn, 0), whose X axis is world (cos turn, 0, -sin turn) and Z axis (sin turn, 0, cos turn) (a turn
-- about +Y); the wall stands on the frame through BuildingFrame's own conversions, so a wrong sign or a missing turn
-- shows.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("./kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../build/Plan"))
local BuildingFrame = require("../../build/BuildingFrame")
local NpcCast = require("../NpcCast")
local NpcSense = require("../NpcSense")
local CastFilter = require("../CastFilter")
local FrameLazy = require("../FrameLazy")

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- ---------------------------------------------------------------- the tests' frames and values
type Frame = BuildingFrame.Frame

local IDENTITY: Frame = { plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = 0 }
-- a turned, moved, raised frame
local TURNED: Frame = { plateX = 60, plateY = 120, siteX = 1400, siteY = 230, yaw = -30.928, y0 = 12 }
local PLATE = 240 -- the plate's side
local BAND = 20 -- how far a floor's places lie from its height
local FLOORS = { 0, 20 } -- the floors' plate z

-- a StandFrame on frame f: its floors' world heights, BAND round them, over the plate
local function standFrame(f: Frame): NpcCast.StandFrame
	return {
		Frame = f,
		Low = f.y0 + FLOORS[1] - BAND,
		High = f.y0 + FLOORS[2] + BAND,
		Plate = { 0, 0, PLATE, PLATE },
	}
end

-- a world point of plate point (x, y, z) on f, as a Point
local function at(f: Frame, x: number, y: number, z: number): NpcCast.Point
	local wx, wy, wz = BuildingFrame.plateToWorld(f, x, y, z)
	return { X = wx, Y = wy, Z = wz }
end

-- whether a square box side wide, its middle over world point p, turned by turn about +Y (bodyBox's box seen from
-- above), reaches a wall standing on frame f along plate y at plate x = wallX, filling plate x >= wallX: a corner of
-- the box at or past the wall's face (taken into the plate) reaches it
local function reaches(p: NpcCast.Point, side: number, turn: number, f: Frame, wallX: number): boolean
	local h = side / 2
	local c, s = math.cos(turn), math.sin(turn)
	for _, corner in { { h, h }, { h, -h }, { -h, h }, { -h, -h } } do
		local ax, az = corner[1], corner[2]
		-- the box's X axis is (c, 0, -s) and its Z axis (s, 0, c)
		local wx = p.X + ax * c + az * s
		local wz = p.Z - ax * s + az * c
		local x = BuildingFrame.worldToPlate(f, wx, p.Y, wz)
		if x >= wallX then
			return true
		end
	end
	return false
end

-- the room check's verdict for a box side wide over the floor point gap from the wall's face, on frame f, turned as
-- turnWith turns it there
local function clearBy(f: Frame, gap: number, side: number): boolean
	local wallX = PLATE / 2
	local p = at(f, wallX - gap, PLATE / 2, FLOORS[1])
	return not reaches(p, side, NpcCast.turnWith(p, standFrame(f), BuildingFrame), f, wallX)
end

-- ---------------------------------------------------------------- turnWith: which frame a point stands on
test(
	"turnWith: the identity frame's turn is exactly 0 everywhere, so bodyBox is CFrame.new(middle) as before",
	function()
		local sf = standFrame(IDENTITY)
		for _, q in { { PLATE / 2, PLATE / 2, FLOORS[1] }, { 1, 1, FLOORS[2] }, { -50, 10, 0 }, { 10, 10, 500 } } do
			local turn = NpcCast.turnWith(at(IDENTITY, q[1], q[2], q[3]), sf, BuildingFrame)
			eq(turn == 0, true, "the turn at plate " .. q[1] .. ", " .. q[2] .. ", " .. q[3])
		end
	end
)

test("turnWith: no StandFrame (a cfg without one) is unturned", function()
	eq(NpcCast.turnWith(at(TURNED, PLATE / 2, PLATE / 2, 0), nil, BuildingFrame), 0, "the turn")
end)

test("turnWith: a point on the Building's floors and over its plate takes the frame's yaw", function()
	local sf = standFrame(TURNED)
	for _, q in { { PLATE / 2, PLATE / 2, FLOORS[1] }, { 1, PLATE - 1, FLOORS[2] }, { 1, 1, FLOORS[2] + BAND - 1 } } do
		local turn = NpcCast.turnWith(at(TURNED, q[1], q[2], q[3]), sf, BuildingFrame)
		near(turn, BuildingFrame.yawRadians(TURNED), "the turn at plate " .. q[1] .. ", " .. q[2] .. ", " .. q[3])
	end
end)

test("turnWith: a point off the plate, or above or below the floors' band, stands unturned (the site's)", function()
	local sf = standFrame(TURNED)
	local off = {
		{ -1, PLATE / 2, FLOORS[1] }, -- west of the plate, on a floor's height
		{ PLATE / 2, PLATE + 1, FLOORS[2] }, -- north of it
		{ PLATE / 2, PLATE / 2, FLOORS[2] + BAND + 1 }, -- over it, above the band (a deck above)
		{ PLATE / 2, PLATE / 2, FLOORS[1] - BAND - 1 }, -- under it, below the band (the street)
	}
	for _, q in off do
		eq(
			NpcCast.turnWith(at(TURNED, q[1], q[2], q[3]), sf, BuildingFrame),
			0,
			"the turn at plate " .. q[1] .. ", " .. q[2]
		)
	end
end)

-- ---------------------------------------------------------------- the room check against a turned wall
-- the gaps, as shares of half the side: well inside and just inside the half-side (blocked), and past it but inside
-- the reach of an unturned box's corner on the turned wall, (|cos| + |sin|) / 2 of the side (clear only when turned)
local SIDE = 2
local function reachShare(f: Frame): number
	local r = BuildingFrame.yawRadians(f)
	return math.abs(math.cos(r)) + math.abs(math.sin(r))
end

test("clear's verdict against a wall turned by the frame equals the identity's against the unturned wall", function()
	local corner = reachShare(TURNED)
	eq(corner > 1, true, "the turned frame's unturned box reaches further than its half-side")
	for _, share in { 0.5, 0.99, (1 + corner) / 2, corner + 0.01 } do
		local gap = share * SIDE / 2
		eq(clearBy(TURNED, gap, SIDE), clearBy(IDENTITY, gap, SIDE), "the verdict at " .. share .. " of the half-side")
	end
	eq(clearBy(IDENTITY, 0.99 * SIDE / 2, SIDE), false, "a gap inside the half-side is blocked")
	eq(clearBy(IDENTITY, 1.01 * SIDE / 2, SIDE), true, "a gap past the half-side is clear")
end)

test("the gap past the half-side the turned box clears is blocked unturned, or turned the wrong way", function()
	local gap = (1 + reachShare(TURNED)) / 2 * SIDE / 2
	local wallX = PLATE / 2
	local p = at(TURNED, wallX - gap, PLATE / 2, FLOORS[1])
	local turn = NpcCast.turnWith(p, standFrame(TURNED), BuildingFrame)
	eq(reaches(p, SIDE, turn, TURNED, wallX), false, "the box turned by the frame")
	eq(reaches(p, SIDE, 0, TURNED, wallX), true, "the box unturned (world axes)")
	eq(reaches(p, SIDE, -turn, TURNED, wallX), true, "the box turned against the frame")
end)

-- ---------------------------------------------------------------- Kit.Npc.StandFrame
test("Kit.Npc.StandFrame: the building frame over the Building's floors alone, the club's the same", function()
	local sf = Kit.Npc.StandFrame
	eq(sf.Frame, Kit.Building, "StandFrame.Frame is Kit.Building")
	eq(Kit.ClubLife.StandFrame, sf, "Kit.ClubLife.StandFrame is Kit.Npc.StandFrame")
	for key, level in Kit.Npc.FloorLevels do
		local inBand = level.z >= sf.Low and level.z <= sf.High
		eq(inBand, Kit.Lifts.BuildingFloors[key] == true, "floor " .. key .. " in StandFrame's band")
	end
	eq(sf.Plate[1] < sf.Plate[3] and sf.Plate[2] < sf.Plate[4], true, "StandFrame.Plate is a box")
end)

-- ---------------------------------------------------------------- NpcSense.probe's box
-- the probe's swept column is bodyBox's box: probe runs as it is over stand-ins for Roblox's Vector3, CFrame (a box's
-- middle and its turn about +Y, Angles only about +Y), the Workspace's Blockcast (which keeps the box it is handed and
-- hits nothing), the cast filter's services and FrameLazy's require (the offline BuildingFrame), each set in its
-- module's environment for the run and put back after
local V = {}
V.__index = V
local function v3(x: number, y: number, z: number)
	return setmetatable({ X = x, Y = y, Z = z }, V)
end
V.__add = function(a, b)
	return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V.__mul = function(a, k)
	return v3(a.X * k, a.Y * k, a.Z * k)
end
local BOX = {}
BOX.__mul = function(a, b)
	return setmetatable({ at = a.at, turn = a.turn + b.turn, isTurned = true }, BOX)
end
local CFRAME = {
	new = function(p)
		return setmetatable({ at = p, turn = 0, isTurned = false }, BOX)
	end,
	Angles = function(rx: number, ry: number, rz: number)
		assert(rx == 0 and rz == 0, "a turn about +Y alone")
		return setmetatable({ at = v3(0, 0, 0), turn = ry, isTurned = true }, BOX)
	end,
}
local FRAME_MODULE = {} -- the building frame module's place, as FrameLazy names it
local SERVICES = {
	Players = {
		GetPlayers = function()
			return {}
		end,
	},
	ServerStorage = { DalbitBuild = { BuildingFrame = FRAME_MODULE } },
}
local GAME = {
	GetService = function(_, name: string)
		return assert(SERVICES[name], name)
	end,
}
local cast = {}
local WORKSPACE = {
	Blockcast = function(_, cf, size, dir)
		cast.cf, cast.size, cast.dir = cf, size, dir
		return nil
	end,
	FindFirstChild = function()
		return nil
	end,
}
local STUBS = {
	{
		f = NpcSense.probe,
		Vector3 = { new = v3 },
		CFrame = CFRAME,
	},
	{ f = NpcCast.bodyBox, Vector3 = { new = v3 }, CFrame = CFRAME, workspace = WORKSPACE },
	{
		f = CastFilter.rayParams,
		game = GAME,
		workspace = WORKSPACE,
		RaycastParams = {
			new = function()
				return {}
			end,
		},
		Enum = { RaycastFilterType = { Exclude = "Exclude" } },
	},
	{
		f = FrameLazy.get,
		game = GAME,
		require = function(m)
			assert(m == FRAME_MODULE, "FrameLazy requires the building frame's module")
			return BuildingFrame
		end,
	},
}
-- probe's cast from floor point p on cfg, past the stand-ins: the box Blockcast was handed
local HEIGHT, STEP = 5, 1 -- the tests' body: AgentHeight and StandStep
local M = { ProbeWidth = 1.5, Probe = 6 }
local function probeBox(p: NpcCast.Point, sf: NpcCast.StandFrame?)
	local cfg: { [string]: any } = { AgentHeight = HEIGHT, StandStep = STEP, StandFrame = sf, FloorExclude = {} }
	local saved = {}
	for i, stub in STUBS do
		local env = getfenv(stub.f)
		saved[i] = {}
		for k, v in stub do
			if k ~= "f" then
				saved[i][k] = rawget(env, k)
				env[k] = v
			end
		end
	end
	table.clear(cast)
	local ok, err = pcall(NpcSense.probe, v3(p.X, p.Y, p.Z), v3(1, 0, 0), cfg, M)
	for i, stub in STUBS do
		local env = getfenv(stub.f)
		for k in stub do
			if k ~= "f" then
				env[k] = saved[i][k]
			end
		end
	end
	assert(ok, tostring(err))
	assert(cast.cf ~= nil, "probe cast no box")
	return cast.cf
end
-- the box's middle over floor point p: StandStep over the floor to AgentHeight
local function middleOf(box, p: NpcCast.Point)
	near(box.at.X, p.X, "the box's middle x")
	near(box.at.Y, p.Y + STEP + (HEIGHT - STEP) / 2, "the box's middle height")
	near(box.at.Z, p.Z, "the box's middle z")
end

test("probe: on the Building's floors over its plate the swept box turns by the frame's yaw (bodyBox's)", function()
	local sf = standFrame(TURNED)
	for _, q in { { PLATE / 2, PLATE / 2, FLOORS[1] }, { 1, PLATE - 1, FLOORS[2] } } do
		local p = at(TURNED, q[1], q[2], q[3])
		local box = probeBox(p, sf)
		eq(box.isTurned, true, "the box turned at plate " .. q[1] .. ", " .. q[2])
		near(box.turn, BuildingFrame.yawRadians(TURNED), "the turn at plate " .. q[1] .. ", " .. q[2])
		middleOf(box, p)
	end
end)

test(
	"probe: off the plate, outside the floors' band, with no StandFrame or at the identity the box stands unturned",
	function()
		local sf = standFrame(TURNED)
		local cases = {
			{ at(TURNED, -1, PLATE / 2, FLOORS[1]), sf, "west of the plate" },
			{ at(TURNED, PLATE / 2, PLATE / 2, FLOORS[1] - BAND - 1), sf, "below the band (the street)" },
			{ at(TURNED, PLATE / 2, PLATE / 2, FLOORS[1]), nil, "no StandFrame" },
			{ at(IDENTITY, PLATE / 2, PLATE / 2, FLOORS[1]), standFrame(IDENTITY), "the identity frame" },
		}
		for _, c in cases do
			local box = probeBox(c[1], c[2])
			eq(box.isTurned, false, c[3] .. ": CFrame.new(middle), no Angles")
			eq(box.turn, 0, c[3] .. ": the turn")
			middleOf(box, c[1])
		end
	end
)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
