--!strict
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render_moment.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau studio/context/SeoulProduction.luau studio/context/SeoulProductionSound.luau studio/club/client/StadiumHeads.luau studio/club/client/LaserFan.luau studio/club/client/StadiumRig.luau studio/context/seoul_production_fixtures.py studio/club/client/StadiumCones.luau studio/club/client/StadiumHaze.luau studio/club/client/VenuePlans.luau studio/club/client/BeamLimit.luau studio/club/client/StadiumLaserStops.luau studio/context/seoul_production_compounds.py studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/context/seoul_production_rig.py studio/club/client/StadiumStrips.luau studio/club/client/ClubRigLed.luau studio/club/client/RigWatch.luau studio/club/client/StadiumFixtures.luau studio/club/client/DjLight.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumStrobes.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigStadium.luau studio/club/client/RigSession.luau studio/club/client/StadiumRings.luau
-- Prints PASS or FAIL per check, then "DONE ALL PASS" or errors on a failure.
-- Offline test of a special moment's pools on the real stadium rig (brief 46 item 80: separate pools, so the crowd sees a ring
-- spinning around them). StadiumRenderKit builds the world. It checks:
--   the geometry, from the real values at the real heads' places and the floor's height, over a lap of the circle, the fan and
--   the eight: the lit count, each pool's landed long axis, which is under every ordinary pool's, and the edge gap between every
--   two pools, taking each pool as a circle of its long axis, so the true gap between the ellipses is at least this. It prints one MEASURE line per
--   shape, its limits stated here: a gap over 0 on every shape, and on the circle at least a pool's own width;
--   the session's cones through RigStadium (a State forced on VenueHeadLevels.state): the lit heads' pools at the moment's
--   long axis and strength, every other head's hidden, the ease blending both back and the dark heads' levels with them, a staff cue winning, and
--   after the moment every pool shown exactly as before it.
local StadiumRenderKit = require("./StadiumRenderKit")
local StadiumRenderSession = require("./StadiumRenderSession")
local Aim = require("../client/Show/Aim")
local StadiumMoments = require("../client/StadiumMoments")

local K = StadiumRenderKit.new(...)
local check = K.check
StadiumRenderSession.add(K)

-- the limits, stated here apart from Kit: a pool's edge clear of its neighbour's on every shape, and on the circle dark floor
-- at least as wide as a pool
local LEAST_GAP = 0
local CIRCLE_GAP_IN_WIDTHS = 1
-- the lit count, stated here: every second column of the ring's 16
local LIT_COUNT = 8
-- a lap's samples: fine enough to pass the eight's crossing
local LAP_STEPS = 720
local LAP_BEATS = 8
local noWarn = function() end

local beams = K.realBeams
local manifest = K.VenueBeams.manifest(K.manifest, beams, noWarn)
local params = assert(K.ClubRave.params(K.Kit.ClubLife.Client), "the rave's params")
local moments = assert(StadiumMoments.new(manifest, params.cones, beams, noWarn), "moments")
local cone = K.ConeShape
local spot = K.SeoulShowPlan.Production.Spots.Floor
local floorY = K.SeoulShowPlan.Root.z + spot.Z
local floorArea = math.pi * (spot.OuterR ^ 2 - spot.InnerR ^ 2)

local function sessionFrame(): StadiumMoments.Heads
	local heads = {}
	for i, f in manifest.fixtures do
		heads[i] = { fixtureId = f.id, pan = 0, tilt = -1, intensity = 0.5, valid = true }
	end
	return { heads = heads, headCount = #heads }
end

local function held(shape: string, age: number, blend: number): any
	local coneG = {}
	for n = 1, #manifest.fixtures do
		coneG[n] = 1
	end
	return { momentBlend = blend, momentShape = shape, momentAge = age, momentLap = LAP_BEATS, coneG = coneG }
end

type Landed = { x: number, z: number, long: number, short: number, ordinary: number }

-- where head f's intent lands on the floor, with its pool's axes (a rim's diameters) at the moment's look and as ordinary
local function landed(f: any, to: any): Landed
	local q = Aim.worldPoint(f, to.pan, to.tilt, 1)
	local p = f.position
	local along = (floorY - p.y) / (q.y - p.y)
	local dx, dy, dz = (q.x - p.x) * along, floorY - p.y, (q.z - p.z) * along
	local throw = math.sqrt(dx * dx + dy * dy + dz * dz)
	local stretch = cone.stretch(dx / throw, dy / throw, dz / throw, 0, 1, 0, beams.patchStretchMax)
	local r0 = K.coreOf(f.bindingKey).Width0 / 2
	local short = 2 * cone.farRadius(r0, beams.headAngle, throw) * beams.patchHaloScale
	local long = short * stretch
	local scale = cone.poolScale(long, beams.momentPoolWidth, 1)
	return { x = p.x + dx, z = p.z + dz, long = long * scale, short = short * scale, ordinary = long }
end

local function measure(shape: string): (number, number, number, number, number, number)
	local session = sessionFrame()
	local least, most, spacing, gap, share, ordinary = math.huge, 0, math.huge, math.huge, 0, math.huge
	for step = 0, LAP_STEPS - 1 do
		local list =
			assert(StadiumMoments.write(moments, held(shape, LAP_BEATS * step / LAP_STEPS, 1), session), "a moment")
		local pools: { Landed } = {}
		for i, f in manifest.fixtures do
			if moments.places[i].lit then
				table.insert(pools, landed(f, list[i]))
			end
		end
		local area = 0
		for a, pool in pools do
			least, most = math.min(least, pool.long), math.max(most, pool.long)
			ordinary = math.min(ordinary, pool.ordinary)
			area += math.pi * pool.long * pool.short / 4
			for b = a + 1, #pools do
				local other = pools[b]
				local d = math.sqrt((pool.x - other.x) ^ 2 + (pool.z - other.z) ^ 2)
				spacing = math.min(spacing, d)
				gap = math.min(gap, d - (pool.long + other.long) / 2)
			end
		end
		share = math.max(share, area / floorArea)
	end
	return least, most, spacing, gap, share, ordinary
end

local litCount = 0
for _, place in moments.places do
	litCount += if place.lit then 1 else 0
end
check(litCount == LIT_COUNT, `a moment keeps {LIT_COUNT} heads lit ({litCount})`)
for _, shape in { K.ClubRave.CIRCLE, K.ClubRave.FAN, K.ClubRave.EIGHT } do
	local least, most, spacing, gap, share, ordinary = measure(shape)
	print(
		string.format(
			"MEASURE %s lit %d width %.1f..%.1f (ordinary from %.1f) centre spacing %.1f edge gap %.1f floor share %.3f",
			shape,
			litCount,
			least,
			most,
			ordinary,
			spacing,
			gap,
			share
		)
	)
	check(gap > LEAST_GAP, `the {shape}'s pools stay apart (edge gap {gap})`)
	check(most < ordinary, `the {shape}'s pools are smaller than an ordinary pool ({most} of {ordinary})`)
	if shape == K.ClubRave.CIRCLE then
		check(gap >= CIRCLE_GAP_IN_WIDTHS * most, `the circle's dark floor is as wide as a pool ({gap} of {most})`)
	end
end

-- ---------------------------------------------------------------- the session's cones through RigStadium
K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, true)
local forced: any = nil
local realState = K.levelsSeen.state
K.levelsSeen.state = function(h: any): any
	return if forced ~= nil then forced else realState(h)
end
local session = K.startSession(K.venue, K.handle)
K.conesFolder = K.Mock.workspace:FindFirstChild(K.StadiumRigNames.ConesFolder)
local LEVEL = 1
K.frame = K.aimAll(K.REST.pan, K.REST.tilt, LEVEL)
local function settle()
	for _ = 1, 4 do
		K.render:Fire(1)
	end
end
settle()

-- what each pool shows: nil while hidden
local function shownPools(): { [string]: { number } }
	local out = {}
	for _, f in K.manifest.fixtures do
		local carrier = K.carrierOf(f.bindingKey)
		if K.poolShown(carrier) then
			local quad = K.quadOf(carrier)
			out[f.bindingKey] = {
				quad.Width0,
				quad.Width1,
				quad.Attachment0.Position.X,
				quad.Attachment1.Position.X,
				quad.Transparency.Keypoints[1].Value,
			}
		end
	end
	return out
end
local function sameAs(a: { [string]: { number } }, b: { [string]: { number } }): boolean
	for key, row in a do
		local other = b[key]
		if other == nil then
			return false
		end
		for i, v in row do
			if v ~= other[i] then
				return false
			end
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end
local before = shownPools()
check(next(before) ~= nil, "the ordinary pools show before the moment")

local function litKeys(): ({ string }, { string })
	local lit, dark = {}, {}
	for i, f in K.manifest.fixtures do
		table.insert(if moments.places[i].lit then lit else dark, f.bindingKey)
	end
	return lit, dark
end
local lit, dark = litKeys()

-- the moment itself: a still age, so each lit head comes to rest on its point
forced = held(K.ClubRave.CIRCLE, 1, 1)
settle()
local litOk, hiddenOk = true, true
local momentWidth, momentT = K.B.MomentPoolWidth, K.B.MomentPatchT
for _, key in lit do
	local carrier = K.carrierOf(key)
	local quad = K.quadOf(carrier)
	litOk = litOk
		and K.poolShown(carrier)
		and math.abs(quad.Attachment1.Position.X * 2 - momentWidth) <= K.B.ConeStep * K.B.PatchHaloScale
		and math.abs(quad.Transparency.Keypoints[1].Value - cone.transparency(momentT, LEVEL)) < K.EPS
end
for _, key in dark do
	hiddenOk = hiddenOk and K.poolHidden(K.carrierOf(key))
end
check(litOk, "a lit head's pool lands at MomentPoolWidth and MomentPatchT")
check(hiddenOk, "every other head's pool is hidden through the moment")

-- a staff cue wins: the ordinary look on what the frame shows
K.cueCalls.over = { dark = false, hold = false, lit = nil }
settle()
check(sameAs(shownPools(), before), "under a staff cue no moment: the ordinary pools, exactly")
K.cueCalls.over = nil

-- the ease: half way, the dark heads' levels and every pool between the two looks
forced = held(K.ClubRave.CIRCLE, 1, 0.5)
settle()
local half = shownPools()
local easeT = cone.transparency(K.B.PatchT * 0.5 + momentT * 0.5, LEVEL)
local darkShown, litHalf = 0, true
for _, key in dark do
	darkShown += if half[key] ~= nil then 1 else 0
end
for _, key in lit do
	local row = half[key]
	litHalf = litHalf and row ~= nil and math.abs(row[5] - easeT) < K.EPS and row[4] * 2 > momentWidth
end
check(darkShown > 0, `half way through the ease the dark heads are coming back ({darkShown} shown)`)
check(litHalf, "half way through the ease a lit head's pool is half way in strength, and over the moment's size")

-- after the moment
forced = nil
settle()
check(sameAs(shownPools(), before), "after a moment every pool shows exactly as before it")

session.scope:clean()
session.release()
K.finish()
