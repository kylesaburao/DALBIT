--!strict
-- Offline tests for ECLIPSE's moving-head manifest (studio/club/client/EclipseManifest.luau) on the real Plan and Kit:
-- the 12 fixtures, unique ids and binding keys, orthonormal mounts, limits on every aimed head, ids stable under a
-- reorder of the Plan and Kit angle lists, the VIP heads and their ledge boxes, the pit box, the scan phases, the
-- positions against docs/detail-notes/show-control/eclipse.md part B, and the mount frame against ClubRig's aim maths
-- (golden cases A, E and H of part B, docs/detail-notes/show-control/tools/heads_golden.luau). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/eclipse_manifest.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs and gives back studio/build/Plan.luau. It prints one line per test and ends with the totals;
-- it exits with an error when a test fails. The expected numbers are part B's (the Build's geometry), so a change to
-- the halo's Plan or Kit values moves them on purpose.
local EclipseManifest = require("../../client/EclipseManifest")
local Names = require("../../client/EclipseShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type Vec3 = ShowTypes.Vec3
type Mat3 = ShowTypes.Mat3
type Fixture = ShowTypes.Fixture
type Manifest = ShowTypes.Manifest

local TOL = 1e-6 -- doubles against part B's printed digits (nine places)
local TOL_PRINTED = 1e-5 -- against part B's six-place numbers
local TURN = 2 * math.pi

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function near(a: number, b: number, tol: number, what: string)
	if math.abs(a - b) > tol then
		error(string.format("%s: expected %.9f, got %.9f", what, b, a), 2)
	end
end

local function nearV(a: Vec3, b: Vec3, tol: number, what: string)
	near(a.x, b.x, tol, what .. ".x")
	near(a.y, b.y, tol, what .. ".y")
	near(a.z, b.z, tol, what .. ".z")
end

local function v3(x: number, y: number, z: number): Vec3
	return { x = x, y = y, z = z }
end
local function sub(a: Vec3, b: Vec3): Vec3
	return v3(a.x - b.x, a.y - b.y, a.z - b.z)
end
local function add(a: Vec3, b: Vec3): Vec3
	return v3(a.x + b.x, a.y + b.y, a.z + b.z)
end
local function scale(a: Vec3, s: number): Vec3
	return v3(a.x * s, a.y * s, a.z * s)
end
local function mag(a: Vec3): number
	return math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z)
end
local function unit(a: Vec3): Vec3
	return scale(a, 1 / mag(a))
end
-- R v and R^T v for a row-major Mat3
local function mul(r: Mat3, v: Vec3): Vec3
	return v3(
		r.r00 * v.x + r.r01 * v.y + r.r02 * v.z,
		r.r10 * v.x + r.r11 * v.y + r.r12 * v.z,
		r.r20 * v.x + r.r21 * v.y + r.r22 * v.z
	)
end
local function mulT(r: Mat3, v: Vec3): Vec3
	return v3(
		r.r00 * v.x + r.r10 * v.y + r.r20 * v.z,
		r.r01 * v.x + r.r11 * v.y + r.r21 * v.z,
		r.r02 * v.x + r.r12 * v.y + r.r22 * v.z
	)
end
local function wrap(x: number): number
	return (x + TURN / 2) % TURN - TURN / 2
end

local manifest: Manifest = EclipseManifest.build(Plan, Kit)

local function byId(m: Manifest): { [string]: Fixture }
	local out: { [string]: Fixture } = {}
	for _, f in m.fixtures do
		out[f.id] = f
	end
	return out
end
local function byKey(m: Manifest): { [string]: Fixture }
	local out: { [string]: Fixture } = {}
	for _, f in m.fixtures do
		out[f.bindingKey] = f
	end
	return out
end
local function zone(m: Manifest, id: string): ShowTypes.Zone
	for _, z in m.zones do
		if z.id == id then
			return z
		end
	end
	error("no zone " .. id, 2)
end
local function hasTag(f: Fixture, tag: string): boolean
	return table.find(f.tags, tag) ~= nil
end
local function headKey(n: number): string
	return Names.HeadPrefix .. n
end

------------------------------------------------------------------ test-local stand-ins (b2's Aim module replaces them)
-- ClubRig's inverse (ClubRig.client.luau 597-610, as heads_golden.luau copies it): the HeadRange floor approach (off
-- for a VIP aim), then the target in the pan pivot's rest frame (the mount's rotation), phi and theta, the TiltMax
-- clamp and the mirror against the current pose. Returns phi, theta and the target after the approach.
local function clubRigInverse(f: Fixture, target: Vec3, vip: boolean, curPhi: number, curTheta: number)
	local range = Kit.Light.ClubHead.Range
	local reach = sub(target, f.position)
	local flat = v3(reach.x, 0, reach.z)
	local reachFlat = math.sqrt(math.max(range * range - reach.y * reach.y, 0))
	if not vip and mag(flat) > reachFlat then
		target = add(add(f.position, v3(0, reach.y, 0)), scale(unit(flat), reachFlat))
	end
	local d = mulT(f.rotation, sub(target, f.position))
	local phi = math.atan2(-d.x, -d.z)
	local theta = math.min(math.atan2(math.sqrt(d.x * d.x + d.z * d.z), -d.y), math.rad(Kit.Detail.HEAD_TILT_MAX))
	local phi2 = wrap(phi + TURN / 2)
	local mirrorCost = math.abs(wrap(phi2 - curPhi)) + math.abs(-theta - curTheta)
	if mirrorCost < math.abs(wrap(phi - curPhi)) + math.abs(theta - curTheta) then
		phi, theta = phi2, -theta
	end
	return phi, theta, target
end

-- ClubRig's forward (ClubRig 626-627): the beam Ry(phi) Rx(theta) (0, -1, 0) in the pan rest frame, to world
local function clubRigForward(f: Fixture, phi: number, theta: number): Vec3
	local local_ = v3(-math.sin(theta) * math.sin(phi), -math.cos(theta), -math.sin(theta) * math.cos(phi))
	return mul(f.rotation, local_)
end

-- the core's forward aim, written to b2's convention (ShowTypes): d(pan, tilt) = (sin pan cos tilt, sin tilt,
-- -cos pan cos tilt) in mount space, v_world = R d. TEST-LOCAL STAND-IN for b2's Aim module.
local function coreForward(f: Fixture, pan: number, tilt: number): Vec3
	local d = v3(math.sin(pan) * math.cos(tilt), math.sin(tilt), -math.cos(pan) * math.cos(tilt))
	return mul(f.rotation, d)
end

-- ClubRig's pose as the core's: (-phi, theta - pi/2) on theta >= 0, the mirror branch (-phi - pi, -theta - pi/2) on
-- theta < 0, so the core's tilt stays in its limits
local function toCore(phi: number, theta: number): (number, number)
	if theta >= 0 then
		return -phi, theta - TURN / 4
	end
	return wrap(-phi - TURN / 2), -theta - TURN / 4
end

------------------------------------------------------------------ tests
test("12 fixtures, moving heads in build order with Head_N keys", function()
	assert(#manifest.fixtures == 12, "fixtures: " .. #manifest.fixtures)
	for n, f in manifest.fixtures do
		assert(f.family == ShowNames.Family.MovingHead, f.id .. ": family")
		assert(f.bindingKey == headKey(n), f.id .. ": bindingKey " .. f.bindingKey)
		assert(table.find(f.capabilities, ShowNames.Capability.Aim) ~= nil, f.id .. ": no aim")
	end
	assert(
		manifest.units.name == Names.Unit and manifest.units.metersPerUnit == Kit.ClubLife.Show.MetersPerStud,
		"units"
	)
	assert(manifest.venueId == Names.Venue, "venue")
end)

test("no duplicate ids or binding keys", function()
	local ids, keys = {}, {}
	for _, f in manifest.fixtures do
		assert(ids[f.id] == nil, "duplicate id " .. f.id)
		assert(keys[f.bindingKey] == nil, "duplicate key " .. f.bindingKey)
		ids[f.id], keys[f.bindingKey] = true, true
	end
end)

test("every rotation orthonormal with det +1", function()
	for _, f in manifest.fixtures do
		local r = f.rotation
		local cols = { v3(r.r00, r.r10, r.r20), v3(r.r01, r.r11, r.r21), v3(r.r02, r.r12, r.r22) }
		for i = 1, 3 do
			for j = 1, 3 do
				local dot = cols[i].x * cols[j].x + cols[i].y * cols[j].y + cols[i].z * cols[j].z
				near(dot, if i == j then 1 else 0, TOL, f.id .. " R^T R")
			end
		end
		local det = r.r00 * (r.r11 * r.r22 - r.r12 * r.r21)
			- r.r01 * (r.r10 * r.r22 - r.r12 * r.r20)
			+ r.r02 * (r.r10 * r.r21 - r.r11 * r.r20)
		near(det, 1, TOL, f.id .. " det")
	end
end)

test("every aimed fixture has limits, the rest pose inside them", function()
	for _, f in manifest.fixtures do
		local lim, rest = f.limits, f.rest
		assert(lim ~= nil and rest ~= nil, f.id .. ": no limits or rest")
		assert(lim.panMin < lim.panMax and lim.tiltMin < lim.tiltMax, f.id .. ": empty range")
		near(lim.tiltMin, -TURN / 4, TOL, f.id .. " tiltMin (straight down)")
		near(lim.tiltMax, math.rad(Kit.Detail.HEAD_TILT_MAX) - TURN / 4, TOL, f.id .. " tiltMax")
		near(lim.panMax, Kit.ClubLife.Show.PanHalfTurns * math.pi, TOL, f.id .. " panMax")
		local cones = Kit.ClubLife.Rave.Cones
		near(lim.panVelocity, math.rad(cones.MomentPanSpeed), TOL, f.id .. " panVelocity")
		near(lim.tiltVelocity, math.rad(cones.MomentTiltSpeed), TOL, f.id .. " tiltVelocity")
		near(lim.panAcceleration, math.rad(cones.MomentAccel), TOL, f.id .. " panAcceleration")
		assert(rest.tilt >= lim.tiltMin and rest.tilt <= lim.tiltMax and rest.pan >= lim.panMin, f.id .. ": rest")
	end
end)

test("ids stable under a reorder of the Plan and Kit angle lists", function()
	local function reversed(t: { number }): { number }
		local out = {}
		for i = #t, 1, -1 do
			table.insert(out, t[i])
		end
		return out
	end
	local plan2 = table.clone(Plan)
	plan2.HALO_OUTER_HEADS = reversed(Plan.HALO_OUTER_HEADS)
	plan2.HALO_INNER_HEADS = reversed(Plan.HALO_INNER_HEADS)
	local kit2 = table.clone(Kit)
	kit2.Detail = table.clone(Kit.Detail)
	kit2.Detail.HALO_FLOODS = reversed(Kit.Detail.HALO_FLOODS)
	local m2 = EclipseManifest.build(plan2, kit2)
	local a, b = byId(manifest), byId(m2)
	local moved = 0
	for id, f in a do
		local g = b[id]
		assert(g ~= nil, "id lost on reorder: " .. id)
		nearV(g.position, f.position, TOL, id .. " position")
		near(g.rotation.r02, f.rotation.r02, TOL, id .. " rotation")
		assert(hasTag(g, Names.Tag.Vip) == hasTag(f, Names.Tag.Vip), id .. ": VIP tag moved")
		if g.bindingKey ~= f.bindingKey then
			moved += 1
		end
	end
	assert(moved > 0, "the reorder moved no binding key (the test reordered nothing)")
end)

test("the VIP heads are Head_4 (outer 270) and Head_7 (inner 225)", function()
	local vip = {}
	for _, f in manifest.fixtures do
		if hasTag(f, Names.Tag.Vip) then
			table.insert(vip, f.bindingKey)
		end
	end
	assert(#vip == Kit.Detail.HEAD_VIP_HEADS, "VIP heads: " .. #vip)
	local keys = byKey(manifest)
	assert(hasTag(keys[headKey(4)], Names.Tag.Vip) and hasTag(keys[headKey(7)], Names.Tag.Vip), table.concat(vip, ","))
	assert(keys[headKey(4)].id == Names.Fixture.Outer .. Names.Sep .. "270", "Head_4 id " .. keys[headKey(4)].id)
	assert(keys[headKey(7)].id == Names.Fixture.Inner .. Names.Sep .. "225", "Head_7 id " .. keys[headKey(7)].id)
end)

test("the pit box and the VIP ledge boxes are the Build's (part B)", function()
	local pit = zone(manifest, Names.Zone.Pit)
	nearV(sub(pit.center, pit.halfExtents), v3(179, -2, -203), TOL, "pitMin")
	nearV(add(pit.center, pit.halfExtents), v3(211, -2, -137), TOL, "pitMax")
	local keys = byKey(manifest)
	for _, case in { { 4, -95.766081 }, { 7, -116.880138 } } do
		local z = zone(manifest, EclipseManifest.vipZoneId(keys[headKey(case[1])].id))
		nearV(sub(z.center, z.halfExtents), v3(166, 1, -126), TOL_PRINTED, "Head_" .. case[1] .. " VipLo")
		nearV(add(z.center, z.halfExtents), v3(206, 1, case[2]), TOL_PRINTED, "Head_" .. case[1] .. " VipHi")
	end
end)

test("the scan phases are ClubRig's places by number", function()
	for n, f in manifest.fixtures do
		near(f.phase, (n - 1) / #manifest.fixtures, TOL, f.id .. " phase")
		local ring = f.coordinate.ringPhase
		assert(ring ~= nil and ring >= 0 and ring < 1, f.id .. ": ringPhase")
	end
end)

test("positions and heights against part B", function()
	local h = EclipseManifest.heights(Kit)
	near(h.panPivot, 12.779359, TOL_PRINTED, "pan pivot Y")
	near(h.tiltAxis, 11.879359, TOL_PRINTED, "tilt axis Y")
	local keys = byKey(manifest)
	local want: { [number]: { number } } = {
		[1] = { 210, -170 },
		[2] = { 195, -200 },
		[3] = { 180, -170 },
		[4] = { 195, -140 },
		[5] = { 200.656854, -175.656854 },
		[7] = { 189.343146, -164.343146 },
		[9] = { 208.858193, -181.480503 },
		[12] = { 208.858193, -158.519497 },
	}
	for n, xz in want do
		nearV(keys[headKey(n)].position, v3(xz[1], 11.879359, xz[2]), TOL_PRINTED, headKey(n))
	end
	for _, f in manifest.fixtures do
		near(f.position.y, h.tiltAxis, TOL, f.id .. " y")
	end
end)

test("the mount frame reproduces ClubRig's golden inverse A, E and H", function()
	local keys = byKey(manifest)
	local h1, h5 = keys[headKey(1)], keys[headKey(5)]
	type Case = { name: string, f: Fixture, target: Vec3, phi: number, theta: number, beam: Vec3 }
	local cases: { Case } = {
		{
			name = "A",
			f = h1,
			target = v3(195, -2, -170),
			phi = 0,
			theta = 0.824182935,
			beam = v3(-0.733993, -0.679157, 0),
		},
		{
			name = "E",
			f = h1,
			target = v3(280, -2, -170),
			phi = 0,
			theta = -1.337359344,
			beam = v3(0.972877, -0.231323, 0),
		},
		{
			name = "H",
			f = h5,
			target = v3(179, -2, -203),
			phi = 1.455266321,
			theta = -1.192094007,
			beam = v3(-0.576890, -0.369715, -0.728360),
		},
	}
	for _, c in cases do
		local name, f = c.name, c.f
		local phi, theta, aimed = clubRigInverse(f, c.target, false, 0, 0)
		near(wrap(phi - c.phi), 0, TOL, name .. " phi")
		near(theta, c.theta, TOL, name .. " theta")
		local beam = clubRigForward(f, phi, theta)
		nearV(beam, c.beam, TOL_PRINTED, name .. " ClubRig beam")
		local pan, tilt = toCore(phi, theta)
		local lim = f.limits
		assert(lim ~= nil and tilt >= lim.tiltMin and tilt <= lim.tiltMax, name .. ": core tilt outside limits")
		nearV(coreForward(f, pan, tilt), beam, TOL, name .. " core beam")
		nearV(coreForward(f, pan, tilt), unit(sub(aimed, f.position)), TOL, name .. " core beam to target")
	end
end)

test("forward and inverse agree on every head over the pit", function()
	local pit = zone(manifest, Names.Zone.Pit)
	local c, e = pit.center, pit.halfExtents
	local targets = { c }
	for _, s in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
		table.insert(targets, v3(c.x + s[1] * e.x, c.y, c.z + s[2] * e.z))
	end
	for _, f in manifest.fixtures do
		for k, target in targets do
			for _, cur in { { 0, 0 }, { math.pi, 0 } } do
				local phi, theta, aimed = clubRigInverse(f, target, false, cur[1], cur[2])
				local pan, tilt = toCore(phi, theta)
				local beam = coreForward(f, pan, tilt)
				nearV(beam, clubRigForward(f, phi, theta), TOL, f.id .. " target " .. k .. " vs ClubRig")
				nearV(beam, unit(sub(aimed, f.position)), TOL, f.id .. " target " .. k .. " vs target")
			end
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("eclipse_manifest: " .. table.concat(failed, ", "))
end
