-- Offline tests for the frame a body's clearance box stands square to (NpcCast.turnWith, the rule under turnAt, bodyBox
-- and clear): the Building's frame on its floors, unturned elsewhere, and exactly unturned at the identity frame. A
-- room check against a wall turned by a frame gives the verdict the same check gives against the unturned wall at the
-- identity frame. NpcSense.probe's swept box is bodyBox's: turned by the frame on the Building's floors over its plate,
-- exactly unturned elsewhere (probe run over stand-ins for the Roblox API, set in each module's environment for the run).
-- With two landing frames (the Building's and the G hall's) each point takes its own frame's turn, and the street round
-- the hall stands unturned. Kit.Npc.StandFrames (the real Kit) lists each lift floor frame but the site's over its own
-- floors. A lift car's straight step (NpcCast.stepClear) casts one body's box a leg, square to the G hall. Kit comes in
-- as source text with the stubs' host (kitload.luau loads it). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/npc/tests/castturn.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below are
-- the tests' own (not Kit's), apart from the Kit.Npc.StandFrames test's, which reads Kit. The box is turned as bodyBox
-- turns it, CFrame.new(middle) * CFrame.Angles(0, turn, 0), whose X axis is world (cos turn, 0, -sin turn) and Z axis
-- (sin turn, 0, cos turn) (a turn about +Y); the wall stands on the frame through BuildingFrame's own conversions, so a
-- wrong sign or a missing turn shows.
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

-- StandFrames of one frame f: its floors' world heights, BAND round them, over the plate
local function standFrames(f: Frame): { NpcCast.StandFrame }
	return {
		{
			Frame = f,
			Low = f.y0 + FLOORS[1] - BAND,
			High = f.y0 + FLOORS[2] + BAND,
			Plate = { 0, 0, PLATE, PLATE },
		},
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
	return not reaches(p, side, NpcCast.turnWith(p, standFrames(f), BuildingFrame), f, wallX)
end

-- ---------------------------------------------------------------- turnWith: which frame a point stands on
test(
	"turnWith: the identity frame's turn is exactly 0 everywhere, so bodyBox is CFrame.new(middle) as before",
	function()
		local sf = standFrames(IDENTITY)
		for _, q in { { PLATE / 2, PLATE / 2, FLOORS[1] }, { 1, 1, FLOORS[2] }, { -50, 10, 0 }, { 10, 10, 500 } } do
			local turn = NpcCast.turnWith(at(IDENTITY, q[1], q[2], q[3]), sf, BuildingFrame)
			eq(turn == 0, true, "the turn at plate " .. q[1] .. ", " .. q[2] .. ", " .. q[3])
		end
	end
)

test("turnWith: no StandFrames (a cfg without them) is unturned", function()
	eq(NpcCast.turnWith(at(TURNED, PLATE / 2, PLATE / 2, 0), nil, BuildingFrame), 0, "the turn")
end)

test("turnWith: a point on the Building's floors and over its plate takes the frame's yaw", function()
	local sf = standFrames(TURNED)
	for _, q in { { PLATE / 2, PLATE / 2, FLOORS[1] }, { 1, PLATE - 1, FLOORS[2] }, { 1, 1, FLOORS[2] + BAND - 1 } } do
		local turn = NpcCast.turnWith(at(TURNED, q[1], q[2], q[3]), sf, BuildingFrame)
		near(turn, BuildingFrame.yawRadians(TURNED), "the turn at plate " .. q[1] .. ", " .. q[2] .. ", " .. q[3])
	end
end)

test("turnWith: a point off the plate, or above or below the floors' band, stands unturned (the site's)", function()
	local sf = standFrames(TURNED)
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
	local turn = NpcCast.turnWith(p, standFrames(TURNED), BuildingFrame)
	eq(reaches(p, SIDE, turn, TURNED, wallX), false, "the box turned by the frame")
	eq(reaches(p, SIDE, 0, TURNED, wallX), true, "the box unturned (world axes)")
	eq(reaches(p, SIDE, -turn, TURNED, wallX), true, "the box turned against the frame")
end)

-- ---------------------------------------------------------------- two landing frames
-- the G hall's frame (Kit.GroundHall's numbers): 30 degrees further round than TURNED's yaw, 2,000 under, its one floor
-- at plate z 0, and its box the hall's rect (Kit.GroundHallRect's numbers)
local HALL: Frame = { plateX = 60, plateY = 120, siteX = 1400, siteY = 230, yaw = -60.928, y0 = -1999.8 }
local HALL_RECT = { 44, 116, 92, 152 }
local function twoFrames(): { NpcCast.StandFrame }
	local list = standFrames(TURNED)
	table.insert(list, { Frame = HALL, Low = HALL.y0 - BAND, High = HALL.y0 + BAND, Plate = HALL_RECT })
	return list
end

test(
	"turnWith: each landing frame turns its own floors over its own box; the street round the hall is unturned",
	function()
		local sfs = twoFrames()
		near(
			NpcCast.turnWith(at(TURNED, PLATE / 2, PLATE / 2, FLOORS[2]), sfs, BuildingFrame),
			BuildingFrame.yawRadians(TURNED),
			"a Building floor point"
		)
		-- the G hall's lift lobby: an east lift's front row (74.5, 123) and the core door's middle (68, 117)
		for _, q in { { 74.5, 123 }, { 68, 117 } } do
			near(
				NpcCast.turnWith(at(HALL, q[1], q[2], 0), sfs, BuildingFrame),
				BuildingFrame.yawRadians(HALL),
				"the G hall at plate " .. q[1] .. ", " .. q[2]
			)
		end
		-- the street outside the hall's box, at the hall's height: the site's
		eq(NpcCast.turnWith(at(HALL, 68, 110, 0), sfs, BuildingFrame), 0, "south of the hall's box")
		eq(NpcCast.turnWith(at(HALL, 120, 134, 0), sfs, BuildingFrame), 0, "east of it")
		-- the hall's frame alone, as before the G hall's was listed: its lobby stood unturned, square to the world
		eq(
			NpcCast.turnWith(at(HALL, 74.5, 123, 0), standFrames(TURNED), BuildingFrame),
			0,
			"the Building's frame alone"
		)
	end
)

test("clear's verdict in the G hall against its turned wall equals the identity's against the unturned wall", function()
	local corner = math.abs(math.cos(BuildingFrame.yawRadians(HALL)))
		+ math.abs(math.sin(BuildingFrame.yawRadians(HALL)))
	local wallX = 80 -- an east lift wall's face in the hall's plan terms, inside its box
	for _, share in { 0.99, (1 + corner) / 2 } do
		local gap = share * SIDE / 2
		local p = at(HALL, wallX - gap, 123, 0)
		local turn = NpcCast.turnWith(p, twoFrames(), BuildingFrame)
		eq(not reaches(p, SIDE, turn, HALL, wallX), clearBy(IDENTITY, gap, SIDE), "the verdict at " .. share)
	end
end)

-- ---------------------------------------------------------------- Kit.Npc.StandFrames
test(
	"Kit.Npc.StandFrames: one per lift floor frame but the site's, over its own floors; the club's the same",
	function()
		local sfs = Kit.Npc.StandFrames
		eq(Kit.ClubLife.StandFrames, sfs, "Kit.ClubLife.StandFrames is Kit.Npc.StandFrames")
		local framed = {}
		for _, f in Kit.Lifts.Floors do
			if f.frame ~= Kit.FRAME.Site then
				framed[Kit.Frames[f.frame]] = true
			end
		end
		local listed = 0
		for _, sf in sfs do
			eq(framed[sf.Frame], true, "a listed frame is a lift floor's, not the site's")
			eq(sf.Plate[1] < sf.Plate[3] and sf.Plate[2] < sf.Plate[4], true, "its Plate is a box")
			listed += 1
		end
		local count = 0
		for _ in framed do
			count += 1
		end
		eq(listed, count, "every lift floor frame but the site's is listed once")
		for key, level in Kit.Npc.FloorLevels do
			local f = Kit.Lifts.Floors[key]
			local own = nil
			for _, sf in sfs do
				if sf.Frame == Kit.Frames[f.frame] then
					own = sf
				end
			end
			if f.frame == Kit.FRAME.Site then
				eq(own, nil, "floor " .. key .. " stands on the site: no StandFrame")
			else
				eq(level.z >= own.Low and level.z <= own.High, true, "floor " .. key .. " in its frame's band")
			end
		end
		for _, sf in sfs do
			if sf.Frame == Kit.Building then
				eq(sf.Plate[3] - sf.Plate[1], Kit.Plan.PLATE, "the Building's box is its plate")
			elseif sf.Frame == Kit.GroundHall then
				eq(sf.Plate, Kit.GroundHallRect, "the G hall's box is its rect")
			end
		end
	end
)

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
-- every box Blockcast was handed, in order, and the cast (its place in that order) that hits a wall, if any
local casts: { { cf: any, size: any, dir: any } } = {}
local hitAt: number? = nil
local WALL = {
	Instance = {
		FindFirstAncestorWhichIsA = function()
			return nil
		end,
	},
}
local WORKSPACE = {
	Blockcast = function(_, cf, size, dir)
		cast.cf, cast.size, cast.dir = cf, size, dir
		table.insert(casts, { cf = cf, size = size, dir = dir })
		return if #casts == hitAt then WALL else nil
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
-- fn run with the stand-ins set in each module's environment, then put back
local function stubbed(fn: () -> ()): (boolean, any)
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
	local ok, err = pcall(fn)
	for i, stub in STUBS do
		local env = getfenv(stub.f)
		for k in stub do
			if k ~= "f" then
				env[k] = saved[i][k]
			end
		end
	end
	return ok, err
end
-- probe's cast from floor point p on cfg, past the stand-ins: the box Blockcast was handed
local HEIGHT, STEP = 5, 1 -- the tests' body: AgentHeight and StandStep
local M = { ProbeWidth = 1.5, Probe = 6 }
local function probeBox(p: NpcCast.Point, sf: { NpcCast.StandFrame }?)
	local cfg: { [string]: any } = { AgentHeight = HEIGHT, StandStep = STEP, StandFrames = sf, FloorExclude = {} }
	table.clear(cast)
	local ok, err = stubbed(function()
		NpcSense.probe(v3(p.X, p.Y, p.Z), v3(1, 0, 0), cfg, M)
	end)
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
	local sf = standFrames(TURNED)
	for _, q in { { PLATE / 2, PLATE / 2, FLOORS[1] }, { 1, PLATE - 1, FLOORS[2] } } do
		local p = at(TURNED, q[1], q[2], q[3])
		local box = probeBox(p, sf)
		eq(box.isTurned, true, "the box turned at plate " .. q[1] .. ", " .. q[2])
		near(box.turn, BuildingFrame.yawRadians(TURNED), "the turn at plate " .. q[1] .. ", " .. q[2])
		middleOf(box, p)
	end
end)

test(
	"probe: off the plate, outside the floors' band, with no StandFrames or at the identity the box stands unturned",
	function()
		local sf = standFrames(TURNED)
		local cases = {
			{ at(TURNED, -1, PLATE / 2, FLOORS[1]), sf, "west of the plate" },
			{ at(TURNED, PLATE / 2, PLATE / 2, FLOORS[1] - BAND - 1), sf, "below the band (the street)" },
			{ at(TURNED, PLATE / 2, PLATE / 2, FLOORS[1]), nil, "no StandFrames" },
			{ at(IDENTITY, PLATE / 2, PLATE / 2, FLOORS[1]), standFrames(IDENTITY), "the identity frame" },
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
-- ---------------------------------------------------------------- NpcCast.stepClear: a lift car's straight step
-- a step out of an east lift car in the G hall (the hall's plan terms: from a cab spot through the doorway's middle on
-- the cab's door line and the front row's middle to a front point, as Lifts.through and Lifts.front give them)
local STEP_OUT = { { 84.1, 123 }, { 80.1, 123 }, { 74.5, 123 }, { 74.5, 126 } }
local ROOM = 2 -- the tests' StandRoom: a body's box

test("stepClear: one body's box a leg, from each leg's start along its flat way, square to the G hall", function()
	local cfg: { [string]: any } =
		{ AgentHeight = HEIGHT, StandStep = STEP, StandRoom = ROOM, StandFrames = twoFrames(), FloorExclude = {} }
	local pts = {}
	for k, q in STEP_OUT do
		pts[k] = at(HALL, q[1], q[2], 0)
	end
	local points = {}
	for k = 2, #pts do
		points[k - 1] = v3(pts[k].X, pts[k].Y, pts[k].Z)
	end
	table.clear(casts)
	hitAt = nil
	local clear
	local ok, err = stubbed(function()
		clear = NpcCast.stepClear(v3(pts[1].X, pts[1].Y, pts[1].Z), points, cfg)
	end)
	assert(ok, tostring(err))
	eq(clear, true, "no wall: clear")
	eq(#casts, #points, "a cast a leg")
	for k, c in casts do
		middleOf(c.cf, pts[k])
		near(c.cf.turn, BuildingFrame.yawRadians(HALL), "leg " .. k .. ": square to the hall")
		near(c.size.X, ROOM, "leg " .. k .. ": a body's width")
		near(c.size.Y, HEIGHT - STEP, "leg " .. k .. ": StandStep over the floor to AgentHeight")
		near(c.dir.X, pts[k + 1].X - pts[k].X, "leg " .. k .. ": along it (x)")
		near(c.dir.Y, 0, "leg " .. k .. ": flat")
		near(c.dir.Z, pts[k + 1].Z - pts[k].Z, "leg " .. k .. ": along it (z)")
	end
	-- a wall on the second leg: not clear, and no leg past it is cast
	table.clear(casts)
	hitAt = 2
	ok, err = stubbed(function()
		clear = NpcCast.stepClear(v3(pts[1].X, pts[1].Y, pts[1].Z), points, cfg)
	end)
	hitAt = nil
	assert(ok, tostring(err))
	eq(clear, false, "a wall on leg 2")
	eq(#casts, 2, "the cast stops at the wall")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
