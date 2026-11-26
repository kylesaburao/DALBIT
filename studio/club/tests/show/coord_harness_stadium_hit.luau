--!strict
-- The stadium's strobes through BURST's hit with both pattern-slot flags on (brief 85 round 2; the spec's
-- docs/detail-notes/85-coordinated-firing/burst/README.md "The hit": for the first eighth note everything is white at
-- full, the LED bars' strobes included). The stadium's real client runtime on the harness's fakes
-- (CoordHarnessStadiumWorld) over StadiumPeakTimeTechno, each strobe (each LED bar's lens light,
-- CoordHarnessStadiumRead) read every frame. The hit's ticks are the spec's (CoordOracle): the run's first ticks on
-- which the spec lights every strobe. The window runs from BURST's start to WINDOW_SHARE of its first spec cycle, which
-- holds the hit and the held look's first bar-line flashes.
--   hit      every frame of the hit's ticks lights every strobe white (the spec's every strobe at full), each strobe
--            with one on-edge in the hit (one limiter start per fire), dark again within a frame of the hit's end
--   control  after the hit, each strobe flashes once on each of the spec's bar-line fires, each flash lit no longer
--            than the longer of Kit.ClubLife.Show.Flash.OnSeconds and the spec's fire (its frames' span) and a frame,
--            its on-edges at least 1 / the venue's Show.Flash.MaxRate apart (the flash cap)
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_harness_stadium_hit.luau kit studio/npc/tests/kit.luau studio/club/client/BeamCast.luau studio/club/client/ClubBeatPlace.luau studio/club/client/ClubBlasts.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigState.luau studio/club/client/CoordVenue.luau studio/club/client/DjLight.luau studio/club/client/LandingRig.luau studio/club/client/LaserAims.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigVenue.luau studio/club/client/RigCache.luau studio/club/client/RigSession.luau studio/club/client/RigStadium.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumBlasts.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumHaze.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumLaserStops.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/StadiumRig.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/VenueEvent.luau studio/club/client/VenueHere.luau studio/club/client/VenuePlans.luau studio/club/client/VenueStickWash.luau
local CoordNames = require("../../client/Show/Coord/CoordNames")
local Checks = require("./CoordHarnessStadiumChecks")
local CoordHarnessStadiumRead = require("./CoordHarnessStadiumRead")
local CoordOracle = require("./CoordOracle")
local CoordOracleRig = require("./CoordOracleRig")

type Frame = CoordHarnessStadiumRead.Frame
type State = CoordOracle.State

local TRACK = "StadiumPeakTimeTechno"
-- the window's share of BURST's first spec cycle: past its second bar line (the held look flashes on each bar line)
local WINDOW_SHARE = 5 / 8
-- a time comparison's slack (frame times are sums of FRAME_DT)
local EPS = 1e-6
local FAM = CoordHarnessStadiumRead.Family
local BARS = CoordNames.Layer.LedBars
local RIG = CoordOracleRig.hanmadang
local FRAME_DT = Checks.FRAME_DT

local function size(t: { [string]: any }): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

-- whether the spec lights every strobe at full
local function allFull(want: State): boolean
	local bars: { [string]: CoordOracle.Light } = want[BARS] or {}
	if size(bars) ~= #RIG.strobes then
		return false
	end
	for _, light in bars do
		if light.level < 1 then
			return false
		end
	end
	return true
end

-- the hit's ticks: the run's first ticks on which the spec lights every strobe at full
local function hitTicks(): number
	local n = 0
	while allFull(CoordOracle.state(RIG, CoordOracle.Pattern.Burst, n, false)) do
		n += 1
	end
	return n
end

local h = Checks.new({ track = TRACK }, 0, ...)
local run = Checks.run(h, CoordOracle.Pattern.Burst)
local toT = run.startT + (Checks.cycleEnd(h, run) - run.startT) * WINDOW_SHARE
local hit = hitTicks()
local strobes = #h.census.strobes
local flashOn = h.kit.ClubLife.Show.Flash.OnSeconds
local gap = 1 / h.kit.ShowVenues[h.world.venueId].Show.Flash.MaxRate

-- the walk's record
local hitFrames, hitShort, hitFewest, hitWhiteFewest = 0, 0, strobes, strobes
local hitEdges: { number } = {}
local fires, wasFire, fireFrom, fireSpan = 0, false, 0, 0
local hitEndT = Checks.timeAt(h, run, hit)
local overHeld, latestHitEnd = 0, -math.huge
local afterEdges: { number } = {}
local lastEdge: { number } = {}
local edgeAt: { number } = {}
local inHit: { boolean } = {}
local longest, closest = 0, math.huge
local prev: { boolean } = {}

-- a strobe's flash ending at t: its lit length when it started after the hit, else its end against the hit's
local function flashEnds(i: number, t: number)
	if not inHit[i] then
		longest = math.max(longest, t - edgeAt[i])
	else
		latestHitEnd = math.max(latestHitEnd, t)
		overHeld += if t > hitEndT + FRAME_DT + EPS then 1 else 0
	end
end

Checks.walk(h, run, run.startT, toT, false, function(f: Frame, want: State, tick: number)
	local lit, white = f.lit[FAM.Strobes], f.white[FAM.Strobes]
	local hitting = tick >= 0 and tick < hit
	if hitting then
		hitFrames += 1
		local n, w = CoordHarnessStadiumRead.count(lit), CoordHarnessStadiumRead.count(white)
		hitFewest, hitWhiteFewest = math.min(hitFewest, n), math.min(hitWhiteFewest, w)
		hitShort += if n < strobes or w < strobes then 1 else 0
	else
		local firing = size(want[BARS] or {}) > 0
		if firing and not wasFire then
			fires += 1
			fireFrom = f.t
		elseif wasFire and not firing then
			fireSpan = math.max(fireSpan, f.t - fireFrom)
		end
		wasFire = firing
	end
	for i = 1, strobes do
		local on = lit[i] == true
		if on and prev[i] ~= true then
			if lastEdge[i] ~= nil then
				closest = math.min(closest, f.t - lastEdge[i])
			end
			lastEdge[i], edgeAt[i], inHit[i] = f.t, f.t, hitting
			if hitting then
				hitEdges[i] = (hitEdges[i] or 0) + 1
			else
				afterEdges[i] = (afterEdges[i] or 0) + 1
			end
		elseif not on and prev[i] == true then
			flashEnds(i, f.t)
		end
		prev[i] = on
	end
end)
-- a hit-started flash still lit at the window's end is held past the hit
for i = 1, strobes do
	overHeld += if prev[i] == true and inHit[i] then 1 else 0
end

-- each strobe's on-edge counts against want: the fewest and the most
local function spread(edges: { number }, want: number): (number, number, number)
	local fewest, most, off = math.huge, 0, 0
	for i = 1, strobes do
		local n = edges[i] or 0
		fewest, most = math.min(fewest, n), math.max(most, n)
		off += if n ~= want then 1 else 0
	end
	return fewest, most, off
end

local results: { boolean } = {}
local window = string.format("%s %.2f-%.2f s", run.pattern, run.startT, toT)

local hitFew, hitMost, hitOff = spread(hitEdges, 1)
table.insert(
	results,
	Checks.report({
		name = "BURST's hit lights every strobe white at full for the whole eighth, one start each",
		ok = strobes == #RIG.strobes and hit > 0 and hitFrames > 0 and hitShort == 0 and hitOff == 0 and overHeld == 0,
		detail = string.format(
			"%s: %d strobes (spec %d), hit %d ticks, %d frames; %d frames short of every strobe white, fewest lit %d, fewest white %d; on-edges per strobe in the hit %d to %d (%d strobes not 1); hit ends %.3f s, last hit flash dark at %.3f s, %d held past it",
			window,
			strobes,
			#RIG.strobes,
			hit,
			hitFrames,
			hitShort,
			hitFewest,
			hitWhiteFewest,
			hitFew,
			hitMost,
			hitOff,
			hitEndT,
			latestHitEnd,
			overHeld
		),
	})
)

local afterFew, afterMost, afterOff = spread(afterEdges, fires)
table.insert(
	results,
	Checks.report({
		name = "control: after the hit, one single flash per bar-line fire, within the flash cap",
		ok = fires > 0
			and afterOff == 0
			and longest <= math.max(flashOn, fireSpan) + FRAME_DT + EPS
			and closest >= gap - EPS,
		detail = string.format(
			"%s: spec bar-line fires %d, longest %.3f s; on-edges per strobe %d to %d (%d strobes off it); longest flash %.3f s (OnSeconds %.3f, the fire or OnSeconds + a frame); closest on-edges %.3f s (cap gap %.3f s)",
			window,
			fires,
			fireSpan,
			afterFew,
			afterMost,
			afterOff,
			longest,
			flashOn,
			closest,
			gap
		),
	})
)

Checks.finish("coord_harness_stadium_hit", results)
