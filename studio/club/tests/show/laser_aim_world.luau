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
local LaserField = require("../../client/Show/Laser/LaserField")
local RigRows = require("../../client/RigRows")
local RigTypes = require("../../client/RigTypes")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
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
local anchors = RigRows.stadiumAnchors(P.Anchors)
local centre = anchors.floorCentre
local spans = LaserAimWorld.spans(emitters, STADIUM, NAMES, anchors, warn)

-- the plan run from p to the circle of radius r about c along a world yaw (p inside the circle)
local function runTo(p: RigTypes.Point, c: RigTypes.Point2, r: number, yaw: number): number
	local px, py = p.x - c.x, p.y - c.y
	local along = px * math.cos(yaw) + py * math.sin(yaw)
	return -along + math.sqrt(along * along + r * r - px * px - py * py)
end

-- the shortest run from p to the wall face over the yaws within pan of facing: a ray's run is least along the lens's
-- outward radial and grows as the ray turns from it, so the least is at that radial when it lies in the window, else at
-- one of the window's two edges
local function shortestRun(p: RigTypes.Point, c: RigTypes.Point2, r: number, facing: number, pan: number): number
	local best = math.min(runTo(p, c, r, facing - pan), runTo(p, c, r, facing + pan))
	local outward = math.atan2(p.y - c.y, p.x - c.x)
	local off = (outward - facing + math.pi) % (2 * math.pi) - math.pi
	if math.abs(off) <= pan then
		best = math.min(best, runTo(p, c, r, outward))
	end
	return best
end

-- every emitter has a span: its class's Rig.Aims window, its Low the window's or, under LowRule Clearance, the lens's
-- steepest allowed dip: to the clearance plane at the nearest wall-face point within its pan of its facing (brief 55
-- item 25; catches a class with no window, which would leave a laser with no reach, and a rule's Low worked out from
-- the wrong lens, radius or wall point)
do
	local all, windows, ruled = #said == 0, true, 0
	local stands = anchors.stands :: RigTypes.Stands
	for i, e in emitters do
		local s = spans[i]
		local w = STADIUM.Aims[e.aim]
		all = all and s ~= nil and w ~= nil
		if s ~= nil and w ~= nil then
			local low = w.Low
			local want = if low ~= nil then math.rad(low) else nil
			if w.LowRule == NAMES.LowRule.Clearance then
				local p, c = e.position, anchors.halo.centre
				local facing = LaserField.facingOf(e, NAMES, centre)
				local run = shortestRun(p, c, stands.innerR, facing, math.rad(w.Pan))
				want = math.atan((anchors.ceiling - p.z) / run)
				ruled += 1
			end
			windows = windows
				and want ~= nil
				and math.abs(s.pan - math.rad(w.Pan)) < EPS
				and math.abs(s.low - want) < EPS
				and math.abs(s.high - math.rad(w.High)) < EPS
		end
	end
	check(all, "every stadium emitter has a span from its class's Rig.Aims window, with no warning")
	check(windows and ruled > 0, "each span's pan and high are its window's, its low the window's or its lens's rule's")
end

-- a LowRule in a venue without the stands it reads is warned and leaves no span (catches a rule worked out from a
-- missing wall face)
do
	local w: { string } = {}
	local bare: RigTypes.Anchors = table.clone(anchors)
	bare.stands = nil
	local i = 1
	while STADIUM.Aims[emitters[i].aim].LowRule == nil do
		i += 1
	end
	local out = LaserAimWorld.spans({ emitters[i] }, STADIUM, NAMES, bare, function(reason: string)
		table.insert(w, reason)
	end)
	check(out[1] == nil and #w == 1, "a LowRule window in a venue without stands is warned, no span")
end

-- every span centres on its laser's facing (brief 51 item 94, "Centre on facing"): the bearing to the floor's centre
-- for Out and Down, the built yaw for every other class (catches a window centred on the built yaw of a laser built
-- facing out, or on the bowl's centre for a wall or speaker laser)
do
	local ok, inward, built = true, 0, 0
	for i, e in emitters do
		local s = spans[i]
		if s ~= nil then
			local p = e.position
			local bearing = math.atan2(centre.y - p.y, centre.x - p.x)
			local want = if e.aim == NAMES.Aim.Out or e.aim == NAMES.Aim.Down then bearing else e.yaw
			ok = ok
				and math.abs(s.centre - want) < EPS
				and math.abs(s.centre - LaserField.facingOf(e, NAMES, centre)) < EPS
			inward += if want == bearing then 1 else 0
			built += if want == e.yaw then 1 else 0
		end
	end
	check(
		ok and inward > 0 and built > 0,
		"Out and Down spans centre on the bearing to the floor's centre, the rest on their yaw"
	)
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
	local out = LaserAimWorld.spans({ e }, STADIUM, NAMES, anchors, function(reason: string)
		table.insert(w, reason)
	end)
	check(out[1] == nil and #w == 1, "an emitter whose class the rig has no window for is warned, no span")
end

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
