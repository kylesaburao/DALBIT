--!strict
-- Offline tests for VenueBeams (brief 42 answer 140), a show venue's beam limits: ECLIPSE's entry (Beams with only the
-- stadium's ConeRefresh, brief 55 item 30) gives back today's values bit for bit, the very Kit, manifest and laser
-- reach, and its still lasers' recast seconds the stadium's; a synthetic venue's Beams sets the heads'
-- reach (the Kit view's Show.Throw), their tilt cap (every head's tiltMax in the show core's tilt, the manifest still
-- valid) and the lasers' reach, each field on its own; a bad value is left out and warned once. Brief 44's fields (the
-- heads' cones and floor patches, the lasers' width, brightness and emission): each absent, valid at its range's ends,
-- and out of range left out and warned; hasCones only with every cone and patch field; the real Kit's stadium entry
-- sets every one with no warning. Brief 46 item 63's ring-head cap fields likewise, and headCap only with all four. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/venue_beams.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs and gives back studio/build/Plan.luau. It prints one line per test and ends with the totals;
-- it exits with an error when a test fails.
local VenueBeams = require("../../client/VenueBeams")
local ClubWarn = require("../../client/ClubWarn")
local EclipseManifest = require("../../client/EclipseManifest")
local EclipseShow = require("../../client/EclipseShow")
local SeoulManifest = require("../../client/SeoulManifest")
local Manifest = require("../../client/Show/Manifest")
local ShowTypes = require("../../client/Show/ShowTypes")
local Aim = require("../../client/Show/Aim")
local BaselineScan = require("../../client/Show/BaselineScan")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local MOVE_MIN = 0.05 -- radians: a head that turns less than this over a scan period reads as still
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type Beams = VenueBeams.Beams
type ManifestT = ShowTypes.Manifest
type KitInput = EclipseShow.KitInput

local QUARTER = math.pi / 2 -- the core's tilt of a beam straight down is -QUARTER
local ID = "venue_beams" -- the synthetic venue's id
-- the synthetic venue's values: a reach, a tilt cap from straight down and a laser reach, none of them today's
local HEAD_RANGE = 3 * Kit.ClubLife.Show.Throw
local HEAD_TILT = 150
local LASER_RANGE = 4 * Kit.ClubLife.Show.Throw
-- a stand-in for the rig's built LaserMax (Kit's LASER_MAX_REACH is a Vector3's magnitude, which the stubs leave nil)
local BUILT_LASER = 2 * Kit.ClubLife.Show.Throw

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

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

-- a warner that keeps its lines, and the lines
local function warner(): (ClubWarn.Warner, { string })
	local lines: { string } = {}
	return ClubWarn.new("VenueBeams", function(line: string)
		table.insert(lines, line)
	end), lines
end

-- a synthetic venue entry with the given Beams value
local function venue(beams: unknown): VenueBeams.Entry
	return { Id = ID, Beams = beams }
end

-- the beams of a synthetic venue, with no warning
local function beamsOf(beams: unknown): Beams
	local warn, lines = warner()
	local b = VenueBeams.of(venue(beams), warn)
	eq(#lines, 0, "warnings")
	return b
end

local function eclipseManifest(): ManifestT
	return EclipseManifest.build(Plan, Kit)
end

test("ECLIPSE's Beams: the stadium's ConeRefresh, no warning, the very Kit, manifest and laser reach", function()
	local warn, lines = warner()
	local b = VenueBeams.of(Kit.ShowVenues.eclipse, warn)
	eq(b.coneRefresh, Kit.ShowVenues.hanmadang.Beams.ConeRefresh, "coneRefresh (the stadium's)")
	assert(not VenueBeams.hasCones(b), "ECLIPSE's beams draw cones")
	eq(#lines, 0, "warnings")
	eq(b.headRange, nil, "headRange")
	eq(b.headTiltMax, nil, "headTiltMax")
	eq(b.laserRange, nil, "laserRange")
	local kit: KitInput = Kit
	assert(rawequal(VenueBeams.kit(kit, b), kit), "ECLIPSE's Kit view is not Kit itself")
	local m = eclipseManifest()
	assert(rawequal(VenueBeams.manifest(m, b, warn), m), "ECLIPSE's manifest is not the builder's own")
	local built = BUILT_LASER
	eq(VenueBeams.laserMax(b, built), built, "ECLIPSE's laser reach")
	eq(#lines, 0, "warnings after applying")
end)

test("ECLIPSE's values through the appliers are today's bit for bit", function()
	local b = VenueBeams.of(Kit.ShowVenues.eclipse, (warner()))
	local today = eclipseManifest()
	local applied = VenueBeams.manifest(eclipseManifest(), b, (warner()))
	eq(#applied.fixtures, #today.fixtures, "fixture count")
	for i, f in applied.fixtures do
		local l = assert(f.limits, f.id)
		local t = assert(today.fixtures[i].limits, f.id)
		eq(l.tiltMax, t.tiltMax, f.id .. " tiltMax")
		eq(l.tiltMin, t.tiltMin, f.id .. " tiltMin")
	end
	eq(VenueBeams.kit(Kit, b).ClubLife.Show.Throw, Kit.ClubLife.Show.Throw, "Throw")
end)

test("every venue with no Beams gets NONE", function()
	for id, entry in Kit.ShowVenues do
		local raw = entry :: VenueBeams.Entry
		if raw.Beams == nil then
			assert(rawequal(VenueBeams.of(raw, (warner())), VenueBeams.NONE), id .. ": not NONE")
		end
	end
end)

test("a venue's Beams sets the heads' reach, tilt cap and the lasers' reach", function()
	local b = beamsOf({ HeadRange = HEAD_RANGE, HeadTiltMax = HEAD_TILT, LaserRange = LASER_RANGE })
	eq(b.headRange, HEAD_RANGE, "headRange")
	eq(b.headTiltMax, math.rad(HEAD_TILT) - QUARTER, "headTiltMax")
	eq(b.laserRange, LASER_RANGE, "laserRange")
	eq(VenueBeams.laserMax(b, BUILT_LASER), LASER_RANGE, "laser reach")
end)

test("the Kit view: Show.Throw is HeadRange, every other table Kit's own, Kit untouched", function()
	local today = Kit.ClubLife.Show.Throw
	local kit: KitInput = Kit
	local view = VenueBeams.kit(kit, beamsOf({ HeadRange = HEAD_RANGE }))
	assert(not rawequal(view, kit), "the view is Kit itself")
	eq(view.ClubLife.Show.Throw, HEAD_RANGE, "the view's Throw")
	eq(Kit.ClubLife.Show.Throw, today, "Kit's Throw")
	assert(rawequal(view.Detail, kit.Detail), "Detail")
	assert(rawequal(view.Sound, kit.Sound), "Sound")
	assert(rawequal(view.ClubLife.Tempo, kit.ClubLife.Tempo), "ClubLife.Tempo")
	assert(rawequal(view.ClubLife.Cues, kit.ClubLife.Cues), "ClubLife.Cues")
	assert(rawequal(view.ClubLife.Rave, kit.ClubLife.Rave), "ClubLife.Rave")
	local show: { [string]: unknown } = Kit.ClubLife.Show
	local viewShow = (view.ClubLife.Show :: unknown) :: { [string]: unknown }
	for key, value in show do
		if key ~= "Throw" then
			assert(rawequal(viewShow[key], value), "Show." .. key)
		end
	end
end)

test("the tilt cap: every head's tiltMax in the core's tilt, other limits as built, the manifest valid", function()
	local today = eclipseManifest()
	local m = eclipseManifest()
	local warn, lines = warner()
	local capped = VenueBeams.manifest(m, beamsOf({ HeadTiltMax = HEAD_TILT }), warn)
	eq(#lines, 0, "warnings")
	assert(not rawequal(capped, m), "the capped manifest is the builder's own")
	for i, f in capped.fixtures do
		local l = assert(f.limits, f.id)
		local t = assert(today.fixtures[i].limits, f.id)
		eq(l.tiltMax, math.rad(HEAD_TILT) - QUARTER, f.id .. " tiltMax")
		eq(l.tiltMin, t.tiltMin, f.id .. " tiltMin")
		eq(l.panMin, t.panMin, f.id .. " panMin")
		eq(l.tiltVelocity, t.tiltVelocity, f.id .. " tiltVelocity")
		eq(assert(m.fixtures[i].limits, f.id).tiltMax, t.tiltMax, f.id .. ": the builder's manifest changed")
	end
	assert(Manifest.validate(capped).ok, "the capped manifest doesn't validate")
end)

test("the tilt convention is ClubRig's: HEAD_TILT_MAX gives EclipseManifest's tiltMax, 120 the stadium's", function()
	local b = beamsOf({ HeadTiltMax = Kit.Detail.HEAD_TILT_MAX })
	for _, f in eclipseManifest().fixtures do
		eq(b.headTiltMax, assert(f.limits, f.id).tiltMax, f.id .. " tiltMax")
	end
	-- the stadium's heads cap 30 degrees above level (HeadLimits.TiltMax, rounded in the data): 120 from straight down
	local seoul = SeoulManifest.build(SeoulPlan, Kit)
	local stadium = beamsOf({ HeadTiltMax = 120 })
	local cap = assert(stadium.headTiltMax, "the stadium's headTiltMax")
	assert(math.abs(cap - SeoulPlan.Production.HeadLimits.TiltMax) < 1e-3, "120 is not the stadium's 30 above level")
	local steeper = VenueBeams.manifest(seoul, beamsOf({ HeadTiltMax = HEAD_TILT }), (warner()))
	assert(Manifest.validate(steeper).ok, "the stadium's capped manifest doesn't validate")
end)

test("a capped clone keeps a ring head's footprint", function()
	local seoul = SeoulManifest.build(SeoulPlan, Kit)
	local capped = VenueBeams.manifest(seoul, beamsOf({ HeadTiltMax = HEAD_TILT }), (warner()))
	local carried = 0
	for i, f in capped.fixtures do
		assert(rawequal(f.footprint, seoul.fixtures[i].footprint), f.id .. "'s footprint")
		carried += if f.footprint ~= nil then 1 else 0
	end
	assert(carried > 0, "no head carries a footprint")
end)

-- the stadium's heads as the show gets them, its Kit view and its BASELINE scan
local function stadium()
	local beams = beamsOf(Kit.ShowVenues.hanmadang.Beams)
	local manifest = VenueBeams.manifest(SeoulManifest.build(SeoulPlan, Kit), beams, (warner()))
	local scan = assert(EclipseShow.baselineScan(VenueBeams.kit(Kit, beams), manifest), "the stadium's scan")
	local zones: { [string]: ShowTypes.Zone } = {}
	for _, z in manifest.zones do
		zones[z.id] = z
	end
	return manifest, scan, zones
end

test("HeadRange takes in every ring head's whole floor area", function()
	local manifest, scan, zones = stadium()
	local floor = zones[scan.zoneId]
	local reach = assert(scan.reach, "the stadium's reach")
	local floorY = floor.center.y - floor.halfExtents.y
	local farthest = 0
	for _, f in manifest.fixtures do
		local footprint = f.footprint
		if footprint ~= nil then
			for _, s in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
				local x, z = Aim.footprintXZ(
					footprint,
					floor.center.x + floor.halfExtents.x * s[1],
					floor.center.z + floor.halfExtents.z * s[2]
				)
				local dx, dy, dz = x - f.position.x, floorY - f.position.y, z - f.position.z
				farthest = math.max(farthest, math.sqrt(dx * dx + dy * dy + dz * dz))
			end
		end
	end
	print(string.format("the farthest ring head's corner is %.1f studs, HeadRange %.1f", farthest, reach))
	assert(farthest <= reach, "a ring head's area lies past HeadRange")
end)

test("BASELINE's ring heads move, none held to the point under it", function()
	local manifest, scan, zones = stadium()
	local steps = 64
	for _, f in manifest.fixtures do
		if f.footprint ~= nil then
			local prepared = BaselineScan.prepare(f, assert(f.rest, f.id .. " rest"), scan, zones)
			local lowPan, highPan, lowTilt, highTilt = math.huge, -math.huge, math.huge, -math.huge
			for i = 0, steps do
				local pan, tilt = BaselineScan.aim(prepared, scan, i * scan.period / steps, 1, 1)
				assert(pan ~= nil and tilt ~= nil, f.id .. " aimed")
				local p, t = pan, tilt
				lowPan, highPan = math.min(lowPan, p), math.max(highPan, p)
				lowTilt, highTilt = math.min(lowTilt, t), math.max(highTilt, t)
			end
			assert(highTilt - lowTilt > MOVE_MIN, f.id .. "'s tilt stands still")
			assert(highPan - lowPan > MOVE_MIN, f.id .. "'s pan stands still")
		end
	end
end)

test("each field is optional on its own", function()
	local kit: KitInput = Kit
	local built = BUILT_LASER
	local range = beamsOf({ HeadRange = HEAD_RANGE })
	local m = eclipseManifest()
	eq(range.headTiltMax, nil, "HeadRange alone: headTiltMax")
	eq(range.laserRange, nil, "HeadRange alone: laserRange")
	assert(rawequal(VenueBeams.manifest(m, range, (warner())), m), "HeadRange alone: the manifest")
	eq(VenueBeams.laserMax(range, built), built, "HeadRange alone: the laser reach")
	local tilt = beamsOf({ HeadTiltMax = HEAD_TILT })
	eq(tilt.headRange, nil, "HeadTiltMax alone: headRange")
	eq(tilt.laserRange, nil, "HeadTiltMax alone: laserRange")
	assert(rawequal(VenueBeams.kit(kit, tilt), kit), "HeadTiltMax alone: the Kit view")
	eq(VenueBeams.laserMax(tilt, built), built, "HeadTiltMax alone: the laser reach")
	local laser = beamsOf({ LaserRange = LASER_RANGE })
	eq(laser.headRange, nil, "LaserRange alone: headRange")
	eq(laser.headTiltMax, nil, "LaserRange alone: headTiltMax")
	assert(rawequal(VenueBeams.kit(kit, laser), kit), "LaserRange alone: the Kit view")
	assert(rawequal(VenueBeams.manifest(m, laser, (warner())), m), "LaserRange alone: the manifest")
	local empty = beamsOf({})
	eq(empty.headRange, nil, "empty: headRange")
	eq(empty.headTiltMax, nil, "empty: headTiltMax")
	eq(empty.laserRange, nil, "empty: laserRange")
end)

test("a bad value is left out and warned once, naming the venue", function()
	local nan = 0 / 0
	local cases: { { beams: unknown, what: string } } = {
		{ beams = 5, what = "a Beams that is no table" },
		{ beams = { HeadRange = nan }, what = "HeadRange NaN" },
		{ beams = { HeadRange = math.huge }, what = "HeadRange infinite" },
		{ beams = { HeadRange = 0 }, what = "HeadRange 0" },
		{ beams = { HeadRange = -5 }, what = "HeadRange negative" },
		{ beams = { HeadRange = "60" }, what = "HeadRange a string" },
		{ beams = { HeadTiltMax = 0 }, what = "HeadTiltMax straight down" },
		{ beams = { HeadTiltMax = 181 }, what = "HeadTiltMax past straight up" },
		{ beams = { HeadTiltMax = nan }, what = "HeadTiltMax NaN" },
		{ beams = { LaserRange = -math.huge }, what = "LaserRange minus infinity" },
		{ beams = { LaserRange = true }, what = "LaserRange a boolean" },
	}
	for _, case in cases do
		local warn, lines = warner()
		local b = VenueBeams.of(venue(case.beams), warn)
		VenueBeams.of(venue(case.beams), warn)
		eq(b.headRange, nil, case.what .. ": headRange")
		eq(b.headTiltMax, nil, case.what .. ": headTiltMax")
		eq(b.laserRange, nil, case.what .. ": laserRange")
		eq(next((b :: unknown) :: { [string]: unknown }), nil, case.what .. ": a field set")
		eq(#lines, 1, case.what .. ": warnings")
		assert(string.find(lines[1], ID, 1, true) ~= nil, case.what .. ": the warning names no venue")
	end
	-- a bad field leaves the good ones
	local warn, lines = warner()
	local b = VenueBeams.of(venue({ HeadRange = HEAD_RANGE, HeadTiltMax = -1, LaserRange = LASER_RANGE }), warn)
	eq(b.headRange, HEAD_RANGE, "the good headRange")
	eq(b.headTiltMax, nil, "the bad headTiltMax")
	eq(b.laserRange, LASER_RANGE, "the good laserRange")
	eq(#lines, 1, "warnings")
end)

test("a head whose tilt floor lies above the cap keeps its own limits, warned with its id", function()
	local m = eclipseManifest()
	local first = m.fixtures[1]
	local own = assert(first.limits, first.id)
	local raised = table.clone(own)
	raised.tiltMin = math.rad(HEAD_TILT) -- above the cap's math.rad(HEAD_TILT) - QUARTER
	raised.tiltMax = raised.tiltMin + QUARTER
	local moved = table.clone(first)
	moved.limits = raised
	moved.rest = { pan = 0, tilt = raised.tiltMin }
	m.fixtures[1] = moved
	local warn, lines = warner()
	local capped = VenueBeams.manifest(m, beamsOf({ HeadTiltMax = HEAD_TILT }), warn)
	assert(rawequal(capped.fixtures[1], moved), "the head's own fixture isn't kept")
	eq(#lines, 1, "warnings")
	assert(string.find(lines[1], moved.id, 1, true) ~= nil, "the warning names no head")
	eq(
		assert(capped.fixtures[2].limits, capped.fixtures[2].id).tiltMax,
		math.rad(HEAD_TILT) - QUARTER,
		"the next head's tiltMax"
	)
end)

-- brief 44's fields: each Kit name, its reader, values at and inside its range's ends, values outside it, and whether
-- hasCones needs it
type FieldCase = { name: string, get: (Beams) -> number?, good: { number }, bad: { unknown }, cone: boolean }
local FIELDS: { FieldCase } = {
	{
		name = "HeadAngle",
		get = function(b: Beams): number?
			return b.headAngle
		end,
		good = { 1, 35, 180 },
		bad = { 0, -1, 181 },
		cone = true,
	},
	{
		name = "HeadLitShare",
		get = function(b: Beams): number?
			return b.headLitShare
		end,
		good = { 0.5, 1 },
		bad = { 0, -0.5, 1.5 },
		cone = false,
	},
	{
		name = "MomentRing",
		get = function(b: Beams): number?
			return b.momentRing
		end,
		good = { 0.5, 1 },
		bad = { 0, -0.5, 1.5 },
		cone = false,
	},
	{
		name = "MomentAir",
		get = function(b: Beams): number?
			return b.momentAir
		end,
		good = { 0, 0.5, 1 },
		bad = { -0.5, 1.5 },
		cone = false,
	},
	{
		name = "MomentChain",
		get = function(b: Beams): number?
			return b.momentChain
		end,
		good = { 0.5, 1 },
		bad = { 0, -0.5, 1.5 },
		cone = false,
	},
	{
		name = "MomentPools",
		get = function(b: Beams): number?
			return b.momentPools
		end,
		good = { 1, 8 },
		bad = { 0, -1, 2.5 },
		cone = false,
	},
	{
		name = "MomentPoolWidth",
		get = function(b: Beams): number?
			return b.momentPoolWidth
		end,
		good = { 0.5, 36 },
		bad = { 0, -1 },
		cone = false,
	},
	{
		name = "MomentPatchT",
		get = function(b: Beams): number?
			return b.momentPatchT
		end,
		good = { 0, 0.5, 1 },
		bad = { -0.5, 1.5 },
		cone = false,
	},
	{
		name = "MomentPoolSteps",
		get = function(b: Beams): number?
			return b.momentPoolSteps
		end,
		good = { 1, 50 },
		bad = { 0, -1, 2.5 },
		cone = false,
	},
	{
		name = "HeadRestStepBeats",
		get = function(b: Beams): number?
			return b.headRestStepBeats
		end,
		good = { 1, 4 },
		bad = { 0, 1.5, -4 },
		cone = false,
	},
	{
		name = "HeadRestGroups",
		get = function(b: Beams): number?
			return b.headRestGroups
		end,
		good = { 1, 4 },
		bad = { 0, 2.5, -1 },
		cone = false,
	},
	{
		name = "HeadRestFade",
		get = function(b: Beams): number?
			return b.headRestFade
		end,
		good = { 0.1, 2 },
		bad = { 0, -1 },
		cone = false,
	},
	{
		name = "ConeReach",
		get = function(b: Beams): number?
			return b.coneReach
		end,
		good = { 450, 0.01 },
		bad = { 0, -1 },
		cone = true,
	},
	{
		name = "ConeRefresh",
		get = function(b: Beams): number?
			return b.coneRefresh
		end,
		good = { 0.25 },
		bad = { 0, -0.25 },
		cone = true,
	},
	{
		name = "ConeStep",
		get = function(b: Beams): number?
			return b.coneStep
		end,
		good = { 0.1 },
		bad = { 0, -0.1 },
		cone = true,
	},
	{
		name = "ConeBrightness",
		get = function(b: Beams): number?
			return b.coneBrightness
		end,
		good = { 0, 1, 10000 },
		bad = { -1, 10001 },
		cone = true,
	},
	{
		name = "ConeCoreT",
		get = function(b: Beams): number?
			return b.coneCoreT
		end,
		good = { 0, 0.65, 1 },
		bad = { -0.01, 1.01 },
		cone = true,
	},
	{
		name = "ConeGlowT",
		get = function(b: Beams): number?
			return b.coneGlowT
		end,
		good = { 0, 0.65, 1 },
		bad = { -0.01, 1.01 },
		cone = true,
	},
	{
		name = "ConeGlowWidth",
		get = function(b: Beams): number?
			return b.coneGlowWidth
		end,
		good = { 1, 1.8 },
		bad = { 0.99, 0 },
		cone = true,
	},
	{
		name = "ConeRestT",
		get = function(b: Beams): number?
			return b.coneRestT
		end,
		good = { 0, 0.72, 1 },
		bad = { -0.01, 1.01 },
		cone = true,
	},
	{
		name = "ConePeakT",
		get = function(b: Beams): number?
			return b.conePeakT
		end,
		good = { 0, 0.35, 1 },
		bad = { -0.01, 1.01 },
		cone = true,
	},
	{
		name = "ConeRestLevel",
		get = function(b: Beams): number?
			return b.coneRestLevel
		end,
		good = { 0.12, 1 },
		bad = { 0, -0.1, 1.01 },
		cone = true,
	},
	{
		name = "ConeFadePower",
		get = function(b: Beams): number?
			return b.coneFadePower
		end,
		good = { 2, 0.5 },
		bad = { 0, -2 },
		cone = true,
	},
	{
		name = "ConeSegments",
		get = function(b: Beams): number?
			return b.coneSegments
		end,
		good = { 8, 1 },
		bad = { 0, -1, 1.5 },
		cone = true,
	},
	{
		name = "ConeWidthCapLength",
		get = function(b: Beams): number?
			return b.coneWidthCapLength
		end,
		good = { 60, 0.5 },
		bad = { 0, -60 },
		cone = true,
	},
	{
		name = "ConeCloseNear",
		get = function(b: Beams): number?
			return b.coneCloseNear
		end,
		good = { 20, 0.5 },
		bad = { 0, -20 },
		cone = true,
	},
	{
		name = "ConeCloseFar",
		get = function(b: Beams): number?
			return b.coneCloseFar
		end,
		good = { 60, 0.5 },
		bad = { 0, -60 },
		cone = true,
	},
	{
		name = "ConeCloseMin",
		get = function(b: Beams): number?
			return b.coneCloseMin
		end,
		good = { 0.15, 1 },
		bad = { 0, -0.15, 1.01 },
		cone = true,
	},
	{
		name = "ConeCloseSteps",
		get = function(b: Beams): number?
			return b.coneCloseSteps
		end,
		good = { 8, 1 },
		bad = { 0, -1, 1.5 },
		cone = true,
	},
	{
		name = "PatchBrightness",
		get = function(b: Beams): number?
			return b.patchBrightness
		end,
		good = { 0, 1, 10000 },
		bad = { -1, 10001 },
		cone = true,
	},
	{
		name = "PatchT",
		get = function(b: Beams): number?
			return b.patchT
		end,
		good = { 0, 0.55, 1 },
		bad = { -0.5, 2 },
		cone = true,
	},
	{
		name = "PatchHaloScale",
		get = function(b: Beams): number?
			return b.patchHaloScale
		end,
		good = { 1, 1.6 },
		bad = { 0.99, 0, -1 },
		cone = true,
	},
	{
		name = "PatchLift",
		get = function(b: Beams): number?
			return b.patchLift
		end,
		good = { 0.05 },
		bad = { 0, -0.05 },
		cone = true,
	},
	{
		name = "PatchThick",
		get = function(b: Beams): number?
			return b.patchThick
		end,
		good = { 0.05 },
		bad = { 0, -0.05 },
		cone = true,
	},
	{
		name = "PatchStretchMax",
		get = function(b: Beams): number?
			return b.patchStretchMax
		end,
		good = { 1, 3 },
		bad = { 0.5, 0 },
		cone = true,
	},
	{
		name = "LaserWidth",
		get = function(b: Beams): number?
			return b.laserWidth
		end,
		good = { 5, 0.5 },
		bad = { 0, -5 },
		cone = false,
	},
	{
		name = "LaserBrightness",
		get = function(b: Beams): number?
			return b.laserBrightness
		end,
		good = { 0, 5000, 10000 },
		bad = { -1, 10001 },
		cone = false,
	},
	{
		name = "LaserBrightnessColour",
		get = function(b: Beams): number?
			return b.laserBrightnessColour
		end,
		good = { 0, 4, 10000 },
		bad = { -1, 10001 },
		cone = false,
	},
	{
		name = "LaserEmission",
		get = function(b: Beams): number?
			return b.laserEmission
		end,
		good = { 0, 1 },
		bad = { -0.1, 1.1 },
		cone = false,
	},
	{
		name = "WashRange",
		get = function(b: Beams): number?
			return b.washRange
		end,
		good = { 1, 60 },
		bad = { 0, -1, 61 },
		cone = false,
	},
}
-- values no field takes: not finite numbers, or not numbers
local NOT_NUMBERS: { unknown } = { 0 / 0, math.huge, -math.huge, "1", true, {} }

-- the number of fields set in b
local function count(b: Beams): number
	local n = 0
	for _ in (b :: unknown) :: { [string]: unknown } do
		n += 1
	end
	return n
end

-- a stand-in for the glow's texture, a string field beside FIELDS' numbers
local GLOW_TEXTURE = "rbxassetid://stub-glow"

-- a raw Beams with every cone and patch field at its first good value, but the one named skip
local function coneRaw(skip: string?): { [string]: unknown }
	local raw: { [string]: unknown } = {}
	if skip ~= "ConeGlowTexture" then
		raw.ConeGlowTexture = GLOW_TEXTURE
	end
	for _, c in FIELDS do
		if c.cone and c.name ~= skip then
			raw[c.name] = c.good[1]
		end
	end
	return raw
end

test("brief 44's fields: each absent is nil, each valid one is read on its own, at its range's ends", function()
	local empty = beamsOf({})
	for _, c in FIELDS do
		eq(c.get(empty), nil, c.name .. " absent")
		for _, v in c.good do
			local b = beamsOf({ [c.name] = v })
			eq(c.get(b), v, c.name .. " " .. v)
			eq(count(b), 1, c.name .. " " .. v .. ": fields set")
		end
	end
end)

test("brief 44's fields: a value out of range is left out and warned once, naming the field and the venue", function()
	for _, c in FIELDS do
		local bad = table.clone(c.bad)
		for _, v in NOT_NUMBERS do
			table.insert(bad, v)
		end
		for _, v in bad do
			local what = c.name .. " " .. tostring(v)
			local warn, lines = warner()
			local b = VenueBeams.of(venue({ [c.name] = v }), warn)
			VenueBeams.of(venue({ [c.name] = v }), warn)
			eq(c.get(b), nil, what)
			eq(count(b), 0, what .. ": fields set")
			eq(#lines, 1, what .. ": warnings")
			assert(string.find(lines[1], ID, 1, true) ~= nil, what .. ": the warning names no venue")
			assert(string.find(lines[1], c.name, 1, true) ~= nil, what .. ": the warning names no field")
		end
	end
	-- a bad field leaves the good ones
	local raw = coneRaw()
	raw.LaserEmission = 2
	local warn, lines = warner()
	local b = VenueBeams.of(venue(raw), warn)
	eq(b.laserEmission, nil, "the bad laserEmission")
	eq(b.coneReach, coneRaw().ConeReach, "the good coneReach")
	assert(VenueBeams.hasCones(b), "the good cone fields draw no cones")
	eq(#lines, 1, "warnings")
end)

test("headCap: only with its four fields, ECLIPSE's none and the stadium's Kit values", function()
	assert(VenueBeams.headCap(VenueBeams.NONE) == nil, "NONE has a cap")
	local raw = { HeadLitShare = 0.5, HeadRestStepBeats = 4, HeadRestGroups = 2, HeadRestFade = 1 }
	local cap = assert(VenueBeams.headCap(beamsOf(raw)), "every cap field gives no cap")
	eq(cap.share, raw.HeadLitShare, "share")
	eq(cap.stepBeats, raw.HeadRestStepBeats, "stepBeats")
	eq(cap.groups, raw.HeadRestGroups, "groups")
	eq(cap.fade, raw.HeadRestFade, "fade")
	for name in raw do
		local partial = table.clone(raw)
		partial[name] = nil
		assert(VenueBeams.headCap(beamsOf(partial)) == nil, "a cap without " .. name)
	end
	assert(VenueBeams.headCap(beamsOf(Kit.ShowVenues.hanmadang.Beams)) ~= nil, "the stadium has no cap")
	assert(VenueBeams.headCap(beamsOf(Kit.ShowVenues.eclipse.Beams)) == nil, "ECLIPSE has a cap")
end)

test("hasCones: only when every cone and patch field is set", function()
	assert(not VenueBeams.hasCones(VenueBeams.NONE), "NONE draws cones")
	assert(VenueBeams.hasCones(beamsOf(coneRaw())), "every cone field draws no cones")
	for _, c in FIELDS do
		if c.cone then
			assert(not VenueBeams.hasCones(beamsOf(coneRaw(c.name))), "cones without " .. c.name)
			local raw = coneRaw()
			raw[c.name] = c.bad[1]
			assert(not VenueBeams.hasCones(VenueBeams.of(venue(raw), (warner()))), "cones with a bad " .. c.name)
		end
	end
	local lasers = beamsOf({ LaserWidth = 5, LaserBrightness = 10000, LaserEmission = 1 })
	assert(not VenueBeams.hasCones(lasers), "the laser fields alone draw cones")
end)

test(
	"PatchImage: a non-empty string kept, empty or absent none with no warning, anything else warned; never in hasCones",
	function()
		local STUB = "rbxassetid://stub"
		local function imaged(image: unknown): (Beams, { string })
			local raw = coneRaw()
			raw.PatchImage = image
			local warn, lines = warner()
			return VenueBeams.of(venue(raw), warn), lines
		end
		local kept, keptLines = imaged(STUB)
		eq(kept.patchImage, STUB, "a string image")
		eq(#keptLines, 0, "a string image's warnings")
		assert(VenueBeams.hasCones(kept), "cones with an image")
		local function noImage(image: unknown)
			local b, lines = imaged(image)
			eq(b.patchImage, nil, "no image")
			eq(#lines, 0, "no image's warnings")
			assert(VenueBeams.hasCones(b), "cones with no image")
		end
		noImage("")
		noImage(nil)
		local bad, badLines = imaged(12)
		eq(bad.patchImage, nil, "a number as an image")
		eq(#badLines, 1, "a number as an image's warnings")
		assert(VenueBeams.hasCones(bad), "cones with a bad image")
	end
)

test(
	"ConeGlowTexture: a non-empty string kept; absent unset; empty or anything else warned; hasCones needs it",
	function()
		local function textured(texture: unknown): (Beams, { string })
			local raw = coneRaw("ConeGlowTexture")
			raw.ConeGlowTexture = texture
			local warn, lines = warner()
			return VenueBeams.of(venue(raw), warn), lines
		end
		local kept, keptLines = textured(GLOW_TEXTURE)
		eq(kept.coneGlowTexture, GLOW_TEXTURE, "a string texture")
		eq(#keptLines, 0, "a string texture's warnings")
		assert(VenueBeams.hasCones(kept), "cones with a texture")
		local absent, absentLines = textured(nil)
		eq(absent.coneGlowTexture, nil, "no texture")
		eq(#absentLines, 0, "no texture's warnings")
		assert(not VenueBeams.hasCones(absent), "cones with no texture")
		local bad: { unknown } = { "", 12 }
		for _, v in bad do
			local b, lines = textured(v)
			eq(b.coneGlowTexture, nil, "a bad texture")
			eq(#lines, 1, "a bad texture's warnings")
			assert(string.find(lines[1], ID, 1, true) ~= nil, "the warning names no venue")
			assert(not VenueBeams.hasCones(b), "cones with a bad texture")
		end
	end
)

test("the stadium's cone values are ECLIPSE's, and the pool's brightness its own", function()
	local b = Kit.ShowVenues.hanmadang.Beams
	local D = Kit.Detail
	eq(b.ConeCoreT, D.BEAM_T, "ConeCoreT")
	eq(b.ConeGlowT, D.BEAM_GLOW_T, "ConeGlowT")
	eq(b.ConeGlowWidth, D.BEAM_GLOW_W, "ConeGlowWidth")
	eq(b.ConeBrightness, D.BEAM_BRIGHTNESS, "ConeBrightness")
	eq(b.ConeGlowTexture, D.HAZE_TEXTURE, "ConeGlowTexture")
	assert(b.ConePeakT < b.ConeRestT, "the peak isn't brighter than the rest")
	assert(b.ConeCloseNear < b.ConeCloseFar, "the close distances are out of order")
	-- the pool's look is pinned: this literal is the check, the brightness PatchT and its image were set at
	eq(b.PatchBrightness, 1, "PatchBrightness")
end)

test(
	"the real Kit's stadium entry sets every brief 44 field with no warning and draws cones; ECLIPSE draws none",
	function()
		local entry = Kit.ShowVenues.hanmadang
		local raw = (entry.Beams :: unknown) :: { [string]: unknown }
		local warn, lines = warner()
		local b = VenueBeams.of(entry, warn)
		eq(#lines, 0, "warnings")
		for _, c in FIELDS do
			local v = c.get(b)
			assert(v ~= nil, "the stadium's " .. c.name .. " is not set")
			eq(v, raw[c.name], "the stadium's " .. c.name)
		end
		eq(b.coneGlowTexture, raw.ConeGlowTexture, "the stadium's ConeGlowTexture")
		assert(b.headRange ~= nil and b.headTiltMax ~= nil, "the stadium's head limits")
		assert(VenueBeams.hasCones(b), "the stadium draws no cones")
		local eclipse = VenueBeams.of(Kit.ShowVenues.eclipse, warn)
		eq(eclipse.coneRefresh, raw.ConeRefresh, "ECLIPSE's ConeRefresh (the stadium's)")
		assert(not VenueBeams.hasCones(eclipse), "ECLIPSE draws cones")
		eq(#lines, 0, "warnings after ECLIPSE")
	end
)

test("the scan fields: checked, in radians, whole or none; the real stadium has them and ECLIPSE none", function()
	local raw: { [string]: unknown } = {
		LaserPanOut = 60,
		LaserPanIn = 45,
		LaserPitchOutHigh = 40,
		LaserPitchDownHigh = 30,
		LaserPitchInHigh = 35,
		LaserPitchCurve = 2,
	}
	local warn, lines = warner()
	local b = VenueBeams.of(venue(raw), warn)
	eq(#lines, 0, "warnings")
	local scan = VenueBeams.laserScan(b)
	assert(scan ~= nil, "every field set: a scan")
	eq(scan.out.pan, math.rad(60), "Out's pan")
	eq(scan.down.pan, math.rad(60), "Down's pan")
	eq(scan.inward.pan, math.rad(45), "the inward pan")
	eq(scan.out.curve, 2, "the curve")
	eq(scan.down.high, math.rad(30), "Down's high")
	eq(scan.inward.high, math.rad(35), "the inward high")
	for name in raw do
		local without = table.clone(raw)
		without[name] = nil
		assert(VenueBeams.laserScan(VenueBeams.of(venue(without), warn)) == nil, "a scan without " .. name)
	end
	eq(#lines, 0, "an absent field warns nothing")
	for _, bad in
		{
			{ "LaserPanOut", 0 },
			{ "LaserPanIn", 181 },
			{ "LaserPitchOutHigh", -91 },
			{ "LaserPitchInHigh", 91 },
			{ "LaserPitchDownHigh", true },
			{ "LaserPitchCurve", 0 },
		} :: { { any } }
	do
		local warnBad, badLines = warner()
		local changed = table.clone(raw)
		changed[bad[1]] = bad[2]
		VenueBeams.of(venue(changed), warnBad)
		eq(#badLines, 1, "a bad " .. bad[1] .. " warns once")
	end
	local warnReal, realLines = warner()
	assert(VenueBeams.laserScan(VenueBeams.of(Kit.ShowVenues.hanmadang, warnReal)) ~= nil, "the stadium's scan")
	eq(#realLines, 0, "the stadium's warnings")
	local eclipse = VenueBeams.of(Kit.ShowVenues.eclipse, warnReal)
	eq(VenueBeams.laserScan(eclipse), nil, "ECLIPSE's scan")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("venue_beams: " .. table.concat(failed, ", "))
end
