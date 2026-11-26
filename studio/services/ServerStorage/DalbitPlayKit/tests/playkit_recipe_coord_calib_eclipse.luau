--!strict
-- The coordinated-firing play recipes calibrated on ECLIPSE's offline flags-on harness (brief 85 round 2;
-- docs/reviews/85-review-verification.md "Calibrating recipes on known-good behaviour"): each case's recipe window of the
-- recipe track played by the harness (CoordHarnessEclipseCases.run over PlayKitRecipeCoordJudge.window, sampled by
-- CoordHarnessEclipseRead.samples, the recipe sampler's shape) and judged by PlayKitRecipeCoordJudge, the list the Play
-- recipes apply. Calibration (CoordHarnessStadiumSamples.tally), whatever the engine does today:
--   - agree, the same observable as a harness check on the same run: black_beat (blackBeat), landing_lights (landing),
--     aims_still (still), no_flash_no_white (shown and calm together, REDUCE MOTION on);
--   - one way, the rule coarser than the harness (a harness PASS needs a rule PASS): the pattern (shown), the count rules
--     but RISER's strobes (form against the spec every frame), firing_travels (perEighth), white_hit (hit: the drop's
--     first frame), no_drop_flash (flashes);
--   - planted faults on the harness's samples: one fixture fewer lit on every state (heads_lit, fence_lit, lasers_peak,
--     sheet_lit, strobes_lit), the lit set or the pointer frozen (pointer_walks, firing_travels, strobes_pop), one
--     landing light gone, the pattern renamed, the black beat made dark then one head lit in it (named with its second),
--     one head not white in the hit (named), one head white two frames past the hit's end (named with its second), one
--     lit KICK WAVE beam turned past Rules.AimToleranceDeg (named).
-- The no_pattern recipe is not calibrated here: the harness plays only the recipe track. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_eclipse.luau studio/build/Plan.luau kit studio/build/Build/ClubRig.client.luau studio/build/Build/ClubRig.client.luau studio/club/client/RaveRig.client.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigBeat.luau studio/club/client/RaveRigCones.luau studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/club/client/LaserAims.luau studio/club/client/RaveRigLoop.luau studio/club/client/RaveRigHaze.luau studio/club/client/DjLight.luau studio/club/client/RaveRigDj.luau studio/club/client/RigSight.luau studio/club/client/RigSession.luau studio/club/client/RigClub.luau studio/club/client/RaveRigVenue.luau studio/club/client/ClubAir.luau studio/club/client/PlayerOnAir.luau studio/club/client/ClubRigNames.luau studio/club/client/ClubRigBus.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigState.luau studio/club/client/ClubRigLevels.luau studio/club/client/ClubRigHook.luau studio/club/client/ClubRigDrops.luau studio/club/client/ClubRigLook.luau studio/club/client/ClubRigHeads.luau studio/club/client/ClubRigHaze.luau studio/club/client/ClubRigPars.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigLasers.luau studio/club/client/ClubRigHalo.luau studio/club/client/ClubRigInlay.luau studio/club/client/CoordVenue.luau studio/club/client/LandingRig.luau studio/club/client/LaserFan.luau studio/club/client/EclipseLaserStops.luau studio/club/client/EclipseLasers.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/ClubBeatPlace.luau studio/club/client/VenueHere.luau
-- The runner passes the harness's sources (coord_harness_eclipse_kick.luau's) in as `...`. It prints one line per check
-- with its evidence, then the totals; it exits with an error when a check fails.
local Cases = require("../../../../club/tests/show/CoordHarnessEclipseCases")
local Checks = require("../../../../club/tests/show/CoordHarnessEclipseChecks")
local Data = require("../PlayKitRecipeCoordData")
local Judge = require("../PlayKitRecipeCoordJudge")
local Read = require("../../../../club/tests/show/CoordHarnessEclipseRead")
local Rules = require("../PlayKitRecipeCoordRules")
local Samples = require("../../../../club/tests/show/CoordHarnessStadiumSamples")
local World = require("../../../../club/tests/show/CoordHarnessEclipseWorld")

type Sample = Rules.Sample
type Census = Rules.Census

local h = World.new(...)
local Kit = h.Kit
local VENUE = Kit.ShowVenues.eclipse.Id
local CASES = Data.Venues[VENUE].cases
local CASE = Data.Case
local CHECK = Judge.Check
local FAM = Rules.Fam
local CHAR = Rules.Char
local VALUES: Judge.Values = {
	barBeats = Kit.ClubLife.BarBeats,
	landingBudget = Kit.ShowCoord.Landing.Budget,
	drawsPools = false,
}
-- the planted head: its census index; the planted beam turns this many times the still tolerance
local PLANT_HEAD = 5
local PLANT_TURNS = 4
-- a pattern name no case shows; the planted flash's frames past the hit's end, at the harness's frame
local RENAMED = "planted"
local PLANT_FRAMES = 2
local FRAME = h.mock.DT

local T = Samples.tally("playkit_recipe_coord_calib_eclipse")

-- a harness check as the tally reads it: its families' failing frames as the detail
local function harness(c: Cases.Check): Samples.HarnessCheck
	local parts: { string } = {}
	for _, e in c.evidence do
		if e.frames > 0 then
			table.insert(parts, string.format("%s %d frames", e.family, e.frames))
		end
	end
	if c.detail ~= nil then
		table.insert(parts, c.detail)
	end
	return { name = c.name, ok = c.ok, detail = table.concat(parts, "; ") }
end
local function all(name: string, ...: Cases.Check): Samples.HarnessCheck
	local ok, parts = true, {}
	for _, c in { ... } do
		local one = harness(c)
		ok = ok and one.ok
		table.insert(parts, one.name .. (if one.ok then " ok" else " fails ") .. (one.detail or ""))
	end
	return { name = name, ok = ok, detail = table.concat(parts, " | ") }
end

local function of(items: { Judge.Item }, name: string): Judge.Item
	for _, it in items do
		if it.check == name then
			return it
		end
	end
	error("no check " .. name)
end

type Played = { case: Data.Case, run: Cases.Run, samples: { Sample }, census: Census, items: { Judge.Item } }
local function played(key: string, reduce: boolean): Played
	local case = CASES[key]
	local fromS, toS = Judge.window(key, case, VALUES)
	local run = Cases.run(h, fromS, toS, { calm = reduce })
	local got, census = Read.samples(run.census, run.shots, reduce)
	local samples = got :: { Sample }
	local items = if reduce
		then Judge.reduce(case, samples, census, VALUES)
		else Judge.case(key, case, samples, census, VALUES)
	return { case = case, run = run, samples = samples, census = census, items = items }
end
local function judged(key: string, p: Played, samples: { Sample }, name: string): Judge.Item
	return of(Judge.case(key, p.case, samples, p.census, VALUES), name)
end

local ids: { [string]: { string? } }? = nil
local function formOf(p: Played, name: string): Samples.HarnessCheck
	ids = ids or Cases.oracleIds(p.run.census, h.Plan)
	local case = p.case
	local phase: Checks.Phase = {
		pattern = case.pattern,
		startS = case.startS,
		fromS = case.startS,
		toS = case.toS or case.endS,
		variant = case.variant,
	}
	return harness(Checks.form(p.run, ids :: any, { phase }, Kit, false, name))
end
local function shownOf(p: Played): Samples.HarnessCheck
	local case = p.case
	return harness(Checks.shown(p.run, case.startS, case.toS or case.endS, case.pattern .. " shown"))
end

-- RUNWAY
local runway = played(CASE.Runway, false)
T.oneWay(of(runway.items, CHECK.Pattern), shownOf(runway))
local runwayForm = formOf(runway, "RUNWAY form")
T.oneWay(of(runway.items, CHECK.HeadsLayRows), runwayForm)
T.oneWay(of(runway.items, CHECK.LasersOpen), runwayForm)

-- CAROUSEL
local carousel = played(CASE.Carousel, false)
T.oneWay(of(carousel.items, CHECK.Pattern), shownOf(carousel))
local carouselForm = formOf(carousel, "CAROUSEL form")
T.oneWay(of(carousel.items, CHECK.HeadsLit), carouselForm)
T.oneWay(of(carousel.items, CHECK.FenceLit), carouselForm)
T.oneWay(of(carousel.items, CHECK.PointerWalks), carouselForm)
T.planted(
	"one head fewer",
	judged(CASE.Carousel, carousel, Samples.dropOne(carousel.samples, FAM.Heads), CHECK.HeadsLit),
	"(the pattern's"
)
T.planted(
	"one beam fewer",
	judged(CASE.Carousel, carousel, Samples.dropOne(carousel.samples, FAM.Lasers), CHECK.FenceLit),
	"(the pattern's"
)
T.planted(
	"pointer frozen",
	judged(CASE.Carousel, carousel, Samples.freezePeaks(carousel.samples), CHECK.PointerWalks),
	"distinct sets"
)

-- KICK WAVE
local kick = played(CASE.KickWave, false)
local kc = kick.case
T.oneWay(of(kick.items, CHECK.Pattern), shownOf(kick))
T.oneWay(of(kick.items, CHECK.LasersPeak), formOf(kick, "KICK WAVE form"))
ids = ids or Cases.oracleIds(kick.run.census, h.Plan)
local kickPhase: Checks.Phase =
	{ pattern = kc.pattern, startS = kc.startS, fromS = kc.startS, toS = kc.toS :: number, variant = kc.variant }
T.oneWay(
	of(kick.items, CHECK.FiringTravels),
	harness(Checks.perEighth(kick.run, ids :: any, kickPhase, "KICK WAVE eighths"))
)
T.agree(
	of(kick.items, CHECK.AimsStill),
	harness(Checks.still(kick.run, kc.startS, kc.toS :: number, "KICK WAVE still"))
)
T.planted(
	"one beam fewer",
	judged(CASE.KickWave, kick, Samples.dropOne(kick.samples, FAM.Lasers), CHECK.LasersPeak),
	"(the pattern's"
)
T.planted(
	"lasers frozen",
	judged(CASE.KickWave, kick, Samples.freeze(kick.samples, FAM.Lasers), CHECK.FiringTravels),
	"distinct sets"
)
-- one lit beam turned mid-window, across its aim
local midT = (kc.startS + (kc.toS :: number)) / 2
local mid = table.clone(assert(Rules.stateAt(kick.samples, midT), "a KICK WAVE state mid-window"))
local laserSig = mid.fixtures[FAM.Lasers]
local beam = assert(string.find(laserSig, "[^" .. CHAR.Dark .. "]"), "a lit KICK WAVE beam mid-window")
local key = tostring(beam)
local aim: Rules.Dir? = nil
for _, s in kick.samples do
	if s.t <= midT and s.aims[key] ~= nil then
		aim = s.aims[key]
	end
end
local a = assert(aim, "the beam's aim before mid-window")
local axis = if math.abs(a[1]) < 0.5 then { 1, 0, 0 } else { 0, 1, 0 }
local px, py, pz = a[2] * axis[3] - a[3] * axis[2], a[3] * axis[1] - a[1] * axis[3], a[1] * axis[2] - a[2] * axis[1]
local len = math.sqrt(px * px + py * py + pz * pz)
local r = math.rad(Rules.AimToleranceDeg * PLANT_TURNS)
mid.t, mid.at = midT, midT
mid.aims = {
	[key] = {
		a[1] * math.cos(r) + px / len * math.sin(r),
		a[2] * math.cos(r) + py / len * math.sin(r),
		a[3] * math.cos(r) + pz / len * math.sin(r),
	},
}
local turned: { Sample } = table.clone(kick.samples)
table.insert(turned, mid)
table.sort(turned, function(x, y)
	return x.t < y.t
end)
T.planted(
	string.format("beam %s turned at %.3f s", key, midT),
	judged(CASE.KickWave, kick, turned, CHECK.AimsStill),
	kick.census.ids[FAM.Lasers][beam]
)

-- CANOPY and its landing light
local canopy = played(CASE.Canopy, false)
local cc = canopy.case
T.oneWay(of(canopy.items, CHECK.Pattern), shownOf(canopy))
local canopyForm = formOf(canopy, "CANOPY form")
T.oneWay(of(canopy.items, CHECK.SheetLit), canopyForm)
T.oneWay(of(canopy.items, CHECK.StrobesPop), canopyForm)
local landing = of(Judge.landing(cc, canopy.samples, canopy.census, VALUES), CHECK.Landing)
T.agree(landing, harness(Checks.landing(canopy.run, cc.startS, cc.toS :: number, Kit, "CANOPY landing")))
T.planted(
	"one beam fewer",
	judged(CASE.Canopy, canopy, Samples.dropOne(canopy.samples, FAM.Lasers), CHECK.SheetLit),
	"(the pattern's"
)
T.planted(
	"strobes frozen",
	judged(CASE.Canopy, canopy, Samples.freeze(canopy.samples, FAM.Strobes), CHECK.StrobesPop),
	"distinct sets"
)
T.planted(
	"one landing light gone",
	of(Judge.landing(cc, Samples.fewerLights(canopy.samples), canopy.census, VALUES), CHECK.Landing),
	"lights for"
)

-- RISER then BURST
local riser = played(CASE.RiserBurst, false)
local rc = riser.case
local dropS, beatS = rc.dropS :: number, rc.beatS
local _, riserTo = Judge.window(CASE.RiserBurst, rc, VALUES)
T.oneWay(of(riser.items, CHECK.Pattern), harness(Checks.shown(riser.run, rc.seekS, dropS, "riser shown")))
T.agree(
	of(riser.items, CHECK.BlackBeat),
	harness(Checks.blackBeat(riser.run, dropS - beatS, dropS, "RISER black beat"))
)
T.oneWay(of(riser.items, CHECK.WhiteHit), harness(Checks.hit(riser.run, dropS, ids :: any, "BURST hit")))
T.oneWay(
	of(riser.items, CHECK.NoDropFlash),
	harness(Checks.flashes(riser.run, dropS, riserTo, ids :: any, "BURST flashes"))
)
local plantHead = riser.census.ids[FAM.Heads][PLANT_HEAD]
local hitEnd = rc.hitEndS :: number
T.planted(
	"a pattern renamed",
	judged(CASE.RiserBurst, riser, Samples.renamed(riser.samples, RENAMED), CHECK.Pattern),
	RENAMED
)
T.planted(
	"one strobe fewer",
	judged(CASE.RiserBurst, riser, Samples.dropOne(riser.samples, FAM.Strobes), CHECK.StrobesLit),
	"(the pattern's"
)
local notWhite = Samples.recolour(riser.samples, FAM.Heads, PLANT_HEAD, CHAR.Lit, dropS, dropS + beatS)
T.planted(
	string.format("%s not white in the hit", plantHead),
	judged(CASE.RiserBurst, riser, notWhite, CHECK.WhiteHit),
	plantHead
)
-- a white head stamped two frames past the hit's end
local flashT = hitEnd + PLANT_FRAMES * FRAME
local flash = Samples.plant(riser.samples, flashT, FAM.Heads, PLANT_HEAD, CHAR.White, beatS / 4)
T.planted(
	string.format("%s white at %.3f s", plantHead, flashT),
	judged(CASE.RiserBurst, riser, flash, CHECK.NoDropFlash),
	string.format("%.3f s", flashT)
)
-- the black beat made dark, then one head lit in its middle
local blackFrom = dropS - beatS
local function dark(s: Sample, t: number): Sample
	local out = table.clone(s)
	out.t, out.at = t, t
	out.fixtures = {}
	for fam, sig in s.fixtures do
		out.fixtures[fam] = string.rep(CHAR.Dark, #sig)
	end
	return out
end
local before = assert(Rules.stateAt(riser.samples, blackFrom), "a riser state before the black beat")
local clean: { Sample } = { dark(before, blackFrom) }
for _, s in riser.samples do
	if s.t < blackFrom or s.t >= dropS then
		table.insert(clean, s)
	end
end
table.sort(clean, function(x, y)
	return x.t < y.t
end)
local cleanBeat = judged(CASE.RiserBurst, riser, clean, CHECK.BlackBeat)
T.known(cleanBeat)
local plantT = blackFrom + beatS / 2
local lit = dark(before, plantT)
local heads = lit.fixtures[FAM.Heads]
lit.fixtures[FAM.Heads] = string.sub(heads, 1, PLANT_HEAD - 1) .. CHAR.Lit .. string.sub(heads, PLANT_HEAD + 1)
local planted: { Sample } = table.clone(clean)
table.insert(planted, lit)
table.insert(planted, dark(before, plantT + beatS / 4))
table.sort(planted, function(x, y)
	return x.t < y.t
end)
local headId = riser.census.ids[FAM.Heads][PLANT_HEAD]
T.planted(
	string.format("%s lit at %.3f s", headId, plantT),
	judged(CASE.RiserBurst, riser, planted, CHECK.BlackBeat),
	headId
)

-- REDUCE MOTION over the riser_burst window
local calm = played(CASE.RiserBurst, true)
T.agree(
	of(calm.items, CHECK.NoFlashNoWhite),
	all("REDUCE MOTION", Checks.shown(calm.run, rc.seekS, riserTo, "pattern shown"), Checks.calm(calm.run, "calm"))
)

T.finish()
