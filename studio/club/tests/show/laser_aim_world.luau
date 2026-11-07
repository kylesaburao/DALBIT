--!strict
-- Offline tests for the laser engine's world aim (studio/club/client/Show/Laser/LaserAimWorld.luau, brief 51 items 58
-- and 62), on the real stadium plan's lasers (RigRows), the fixture's new sets
-- (studio/club/tests/show/fixtures/laserrig.luau) and Kit's Rig and Beams. Each test names the failure it catches. Run
-- from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_aim_world.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc = ...
local Fixture = require("./fixtures/laserrig")
local LaserAimWorld = require("../../client/Show/Laser/LaserAimWorld")
local LaserScan = require("../../client/LaserScan")
local RigRows = require("../../client/RigRows")
local RigTypes = require("../../client/RigTypes")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local VenueBeams = require("../../client/VenueBeams")
local Kit = require("../KitShim")(kitSrc, stubsSrc)

type Emitter = RigTypes.Emitter
type Span = LaserAimWorld.Span

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

-- radians and studs: the solver's arithmetic round trip, far under any visible angle
local EPS = 1e-9
local NAMES: RigTypes.KitNames = Kit.LaserRigNames
local STADIUM: RigTypes.KitRig = Kit.ShowVenues.hanmadang.Rig
local P = SeoulPlan.Production

local said: { string } = {}
local function warn(reason: string, detail: string?)
	table.insert(said, if detail ~= nil then reason .. " " .. detail else reason)
end

local production: RigTypes.StadiumProduction = { Names = Fixture.Stadium.Names, Fixtures = {} }
for _, row in P.Fixtures do
	table.insert(production.Fixtures, row)
end
for _, row in Fixture.Stadium.Fixtures do
	table.insert(production.Fixtures, row :: RigTypes.PlanRow)
end
local emitters = RigRows.stadium(production, STADIUM, NAMES, warn)
local classes = VenueBeams.laserScan(VenueBeams.of(Kit.ShowVenues.hanmadang, warn)) :: LaserScan.Classes
local scan: LaserAimWorld.Scan = {
	classes = classes,
	names = P.Names.LaserAim,
	centre = { x = P.Spots.Floor.Centre.x, y = P.Spots.Floor.Centre.y },
	wallR = P.LaserWall.R,
	wallZ = P.LaserWall.Z,
}
local spans = LaserAimWorld.spans(emitters, STADIUM, scan, warn)

-- every emitter has a span: today's classes through the scan (their Rig.Aims windows carry no Low), the new sets
-- through Rig.Aims (catches a class neither source knows, which would leave a laser with no reach)
do
	local all, today, windows = #said == 0, true, true
	for i, e in emitters do
		local s = spans[i]
		all = all and s ~= nil
		if s ~= nil then
			local w = STADIUM.Aims[e.aim]
			if w ~= nil and w.Low ~= nil then
				windows = windows and math.abs(s.centre - e.yaw) < EPS and math.abs(s.pan - math.rad(w.Pan)) < EPS
			else
				local c = scan.centre
				local bearing = math.atan2(c.y - e.position.y, c.x - e.position.x)
				today = today and math.abs(s.centre - bearing) < EPS and s.low <= s.high
				-- a today's class with a Rig.Aims window (no Low): its pan and highest are the window's
				if w ~= nil then
					today = today
						and math.abs(s.pan - math.rad(w.Pan)) < EPS
						and math.abs(s.high - math.max(math.rad(w.High), s.low)) < EPS
				end
			end
		end
	end
	check(all, "every stadium emitter has a span, with no warning")
	check(
		today,
		"today's classes centre on the bearing to the bowl's centre, low at or under high, pan and high Rig.Aims'"
	)
	check(windows, "a new set's span is its Rig.Aims window about the emitter's yaw")
end

-- a target inside the span solves to its own direction, unclamped (catches a wrong frame or sign)
do
	local ok = true
	for i, e in emitters do
		local s = spans[i] :: Span
		local yaw, pitch = s.centre + s.pan / 2, (s.low + s.high) / 2
		local dx, dy, dz = LaserAimWorld.direction(yaw, pitch)
		local reach = 50
		local p = e.position
		local gotYaw, gotPitch, clamped =
			LaserAimWorld.solve(s, p, p.x + dx * reach, p.y + dy * reach, p.z + dz * reach)
		local dyaw = (gotYaw - yaw + math.pi) % (2 * math.pi) - math.pi
		ok = ok and not clamped and math.abs(dyaw) < EPS and math.abs(gotPitch - pitch) < EPS
	end
	check(ok, "a target inside an emitter's span solves to its own yaw and pitch, unclamped")
end

-- a target outside the span clamps to the span's edge (catches a clamp that lets a beam point anywhere)
do
	local ok = true
	for i, e in emitters do
		local s = spans[i] :: Span
		if s.pan < math.pi then
			local back = s.centre + math.pi
			local dx, dy = math.cos(back), math.sin(back)
			local p = e.position
			local yaw, pitch, clamped = LaserAimWorld.solve(s, p, p.x + dx * 10, p.y + dy * 10, p.z + 1e3)
			local offset = (yaw - s.centre + math.pi) % (2 * math.pi) - math.pi
			ok = ok and clamped and math.abs(math.abs(offset) - s.pan) < EPS and math.abs(pitch - s.high) < EPS
		end
	end
	check(ok, "a target behind and above an emitter clamps to its pan's edge and its highest elevation")
	local e = emitters[1]
	local _, _, atLens = LaserAimWorld.solve(spans[1] :: Span, e.position, e.position.x, e.position.y, e.position.z)
	check(atLens, "a target at the lens has no direction and counts as clamped")
end

-- the lens frame: the emitter's own yaw and tilt are its local zero, and local pan turns counter-clockwise
do
	local e: Emitter = table.clone(emitters[1])
	e.yaw, e.tilt = math.rad(30), math.rad(-20)
	local pan0, tilt0 = LaserAimWorld.toLocal(e, e.yaw, e.tilt)
	local pan1, tilt1 = LaserAimWorld.toLocal(e, e.yaw + 0.1, 0)
	local flat: Emitter = table.clone(e)
	flat.tilt = 0
	local pan2, tilt2 = LaserAimWorld.toLocal(flat, flat.yaw + 0.25, 0.3)
	check(math.abs(pan0) < EPS and math.abs(tilt0) < EPS, "an emitter's built yaw and tilt are its lens's zero")
	check(pan1 > 0 and tilt1 > 0, "turning counter-clockwise is positive pan; level from a down-tilted lens is up")
	check(
		math.abs(pan2 - 0.25) < EPS and math.abs(tilt2 - 0.3) < EPS,
		"with no tilt, local pan and tilt are the world yaw less the lens's and the pitch"
	)
end

-- an aim class with no window anywhere is warned and left without a span (catches a silent missing reach)
do
	local w: { string } = {}
	local e: Emitter = table.clone(emitters[1])
	e.aim = NAMES.Aim.Booth
	local out = LaserAimWorld.spans({ e }, STADIUM, nil, function(reason: string)
		table.insert(w, reason)
	end)
	check(out[1] == nil and #w == 1, "an emitter whose class neither the rig nor the scan knows is warned, no span")
end

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
