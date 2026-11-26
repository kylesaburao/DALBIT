--!strict
-- The coordinated-firing play recipes calibrated on ECLIPSE's offline flags-on harness (brief 85 round 2;
-- docs/reviews/85-review-verification.md "Calibrating recipes on known-good behaviour"): each case's recipe window of the
-- recipe track played by the harness (CoordHarnessEclipseCases.run over PlayKitRecipeCoordJudge.window, sampled by
-- CoordHarnessEclipseRead.samples, the recipe sampler's shape) and judged by PlayKitRecipeCoordJudge, the list the Play
-- recipes apply. Each check is pinned to the status and evidence the harness gives:
--   - PASS where the engine is right (GREEN): RUNWAY, CAROUSEL, KICK WAVE, CANOPY's checks, RISER's pattern, strobes and
--     the hit's whites;
--   - FAIL where the engine is wrong (RED, a control that flips when plan step 3 fixes it): black_beat (heads, pars and LED
--     lit a frame or two into RISER's black beat), no_drop_flash (white heads after the hit), landing_lights (12 landing
--     lights for 12 heads and 4 pars lit, the spec's 16) and no_flash_no_white (no pattern under REDUCE MOTION);
--   - planted faults on harness samples: the black beat made dark passes, then one head lit in it fails naming the head
--     and its second; one lit KICK WAVE beam turned past Rules.AimToleranceDeg fails aims_still naming the beam.
-- It catches a rule that passes a fault the harness shows, fails a behaviour the harness shows right, or fails for
-- another reason than the one pinned. The no_pattern recipe is not calibrated here: the harness plays only the recipe track.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_eclipse.luau studio/build/Plan.luau kit studio/build/Build/ClubRig.client.luau studio/build/Build/ClubRig.client.luau studio/club/client/RaveRig.client.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigBeat.luau studio/club/client/RaveRigCones.luau studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/club/client/LaserAims.luau studio/club/client/RaveRigLoop.luau studio/club/client/RaveRigHaze.luau studio/club/client/DjLight.luau studio/club/client/RaveRigDj.luau studio/club/client/RigSight.luau studio/club/client/RigSession.luau studio/club/client/RigClub.luau studio/club/client/RaveRigVenue.luau studio/club/client/ClubAir.luau studio/club/client/PlayerOnAir.luau studio/club/client/ClubRigNames.luau studio/club/client/ClubRigBus.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigState.luau studio/club/client/ClubRigLevels.luau studio/club/client/ClubRigHook.luau studio/club/client/ClubRigDrops.luau studio/club/client/ClubRigLook.luau studio/club/client/ClubRigHeads.luau studio/club/client/ClubRigHaze.luau studio/club/client/ClubRigPars.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigLasers.luau studio/club/client/ClubRigHalo.luau studio/club/client/ClubRigInlay.luau studio/club/client/CoordVenue.luau studio/club/client/LandingRig.luau studio/club/client/LaserFan.luau studio/club/client/EclipseLaserStops.luau studio/club/client/EclipseLasers.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/ClubBeatPlace.luau studio/club/client/VenueHere.luau
-- The runner passes the harness's sources (coord_harness_eclipse_kick.luau's) in as `...`. It prints one line per check
-- with its evidence, then the totals; it exits with an error when a check fails.
local Cases = require("../../../../club/tests/show/CoordHarnessEclipseCases")
local Data = require("../PlayKitRecipeCoordData")
local Judge = require("../PlayKitRecipeCoordJudge")
local Read = require("../../../../club/tests/show/CoordHarnessEclipseRead")
local Rules = require("../PlayKitRecipeCoordRules")
local World = require("../../../../club/tests/show/CoordHarnessEclipseWorld")

type Sample = Rules.Sample
type Census = Rules.Census

local h = World.new(...)
local Kit = h.Kit
local VENUE = Kit.ShowVenues.eclipse.Id
local CASES = Data.Venues[VENUE].cases
local CASE = Data.Case
local CHECK = Judge.Check
local STATUS = Rules.Status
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

local passed, failed = 0, 0
local function report(ok: boolean, label: string, evidence: string)
	if ok then
		passed += 1
	else
		failed += 1
	end
	print(string.format("%s %s: %s", if ok then "PASS" else "FAIL", label, evidence))
end

local function samplesOf(key: string, reduce: boolean): ({ Sample }, Census)
	local fromS, toS = Judge.window(key, CASES[key], VALUES)
	local run = Cases.run(h, fromS, toS, { calm = reduce })
	local samples, census = Read.samples(run.census, run.shots, reduce)
	return samples :: { Sample }, census
end

-- a check pinned to its status and the fragments its evidence must hold
type Pin = { status: string, has: { string } }
local function pinned(label: string, items: { Judge.Item }, pins: { [string]: Pin })
	for _, it in items do
		local pin = pins[it.check]
		local ok = pin ~= nil and it.verdict.status == pin.status
		local texts: { string } = if pin ~= nil then pin.has else {}
		for _, text in texts do
			ok = ok and string.find(it.verdict.evidence, text, 1, true) ~= nil
		end
		local want = if pin ~= nil then pin.status .. " " .. table.concat(pin.has, " | ") else "no pin"
		report(
			ok,
			string.format("%s %s (pinned %s)", label, it.check, want),
			it.verdict.status .. ": " .. it.verdict.evidence
		)
	end
end

local function green(...: string): Pin
	return { status = STATUS.Pass, has = { ... } }
end
local function red(...: string): Pin
	return { status = STATUS.Fail, has = { ... } }
end
local function of(n: number): string
	return string.format("(the pattern's %d", n)
end

local function want(key: string): Data.Want
	return CASES[key].want :: Data.Want
end

-- GREEN cases
local runway = want(CASE.Runway)
local runwaySamples, census = samplesOf(CASE.Runway, false)
pinned("runway", Judge.case(CASE.Runway, CASES[CASE.Runway], runwaySamples, census, VALUES), {
	[CHECK.Pattern] = green(CASES[CASE.Runway].pattern),
	[CHECK.HeadsLayRows] = green(string.format("most %d", runway.heads)),
	[CHECK.LasersOpen] = green(string.format("opens them at %.3f s", runway.opensS)),
})

local carousel = want(CASE.Carousel)
local carouselSamples = samplesOf(CASE.Carousel, false)
pinned("carousel", Judge.case(CASE.Carousel, CASES[CASE.Carousel], carouselSamples, census, VALUES), {
	[CHECK.Pattern] = green(CASES[CASE.Carousel].pattern),
	[CHECK.HeadsLit] = green(of(carousel.heads)),
	[CHECK.FenceLit] = green(of(carousel.lasers)),
	[CHECK.PointerWalks] = green(of(carousel.peakSets)),
})

local kick = want(CASE.KickWave)
local kickSamples = samplesOf(CASE.KickWave, false)
pinned("kick_wave", Judge.case(CASE.KickWave, CASES[CASE.KickWave], kickSamples, census, VALUES), {
	[CHECK.Pattern] = green(CASES[CASE.KickWave].pattern),
	[CHECK.LasersPeak] = green(of(kick.lasers)),
	[CHECK.FiringTravels] = green(of(kick.laserSets)),
	[CHECK.AimsStill] = green("0 turned past"),
})

local canopy = want(CASE.Canopy)
local canopySamples = samplesOf(CASE.Canopy, false)
pinned("canopy", Judge.case(CASE.Canopy, CASES[CASE.Canopy], canopySamples, census, VALUES), {
	[CHECK.Pattern] = green(CASES[CASE.Canopy].pattern),
	[CHECK.SheetLit] = green(of(canopy.lasers)),
	[CHECK.StrobesPop] = green(of(canopy.strobeSets)),
})

-- RED controls
pinned("canopy", Judge.landing(CASES[CASE.Canopy], canopySamples, census, VALUES), {
	[CHECK.Landing] = red(
		string.format("%d landing lights for %d heads and", canopy.heads, canopy.heads),
		string.format("(want %d)", canopy.landing)
	),
})

local riserCase = CASES[CASE.RiserBurst]
local riserSamples = samplesOf(CASE.RiserBurst, false)
local riserWant = riserCase.want :: Data.Want
pinned("riser_burst", Judge.case(CASE.RiserBurst, riserCase, riserSamples, census, VALUES), {
	[CHECK.Pattern] = green(riserCase.pattern, riserCase.thenPattern :: string),
	[CHECK.StrobesLit] = green(of(riserWant.strobes)),
	[CHECK.BlackBeat] = red("heads 12 lit of 12"),
	[CHECK.WhiteHit] = green(string.format("heads %d white", (riserCase.white :: { [string]: number }).heads)),
	[CHECK.NoDropFlash] = red("heads white in"),
})

local calmSamples = samplesOf(CASE.RiserBurst, true)
pinned("reduce_motion", Judge.reduce(riserCase, calmSamples, census, VALUES), {
	[CHECK.NoFlashNoWhite] = red("no pattern showed"),
})

-- planted faults on the harness's own samples
local dropS, beatS = riserCase.dropS :: number, riserCase.beatS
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
local function blackBeatOf(samples: { Sample }): Judge.Item
	for _, it in Judge.case(CASE.RiserBurst, riserCase, samples, census, VALUES) do
		if it.check == CHECK.BlackBeat then
			return it
		end
	end
	error("no black_beat check")
end
-- the harness's riser with its black beat dark: a dark state from the beat's start, the samples in it dark
local clean: { Sample } = {}
local before = assert(Rules.stateAt(riserSamples, blackFrom), "a riser state before the black beat")
for _, s in riserSamples do
	if s.t < blackFrom or s.t >= dropS then
		table.insert(clean, s)
	elseif #clean == 0 or clean[#clean].t < blackFrom then
		table.insert(clean, dark(before, blackFrom))
	end
end
table.sort(clean, function(a, b)
	return a.t < b.t
end)
local cleanBeat = blackBeatOf(clean)
report(
	cleanBeat.verdict.status == STATUS.Pass,
	"planted: the harness's black beat made dark passes",
	cleanBeat.verdict.evidence
)
-- one head lit at the beat's middle for one sample
local plantT = blackFrom + beatS / 2
local lit = dark(before, plantT)
local heads = lit.fixtures[FAM.Heads]
lit.fixtures[FAM.Heads] = string.sub(heads, 1, PLANT_HEAD - 1) .. CHAR.Lit .. string.sub(heads, PLANT_HEAD + 1)
local planted = table.clone(clean)
table.insert(planted, lit)
table.insert(planted, dark(before, plantT + beatS / 4))
table.sort(planted, function(a, b)
	return a.t < b.t
end)
local headId = census.ids[FAM.Heads][PLANT_HEAD]
local plantBeat = blackBeatOf(planted)
report(
	plantBeat.verdict.status == STATUS.Fail
		and string.find(plantBeat.verdict.evidence, "heads 1 lit", 1, true) ~= nil
		and string.find(plantBeat.verdict.evidence, headId, 1, true) ~= nil
		and string.find(plantBeat.verdict.evidence, string.format("%.3f s", plantT), 1, true) ~= nil,
	string.format("planted: %s lit at %.3f s in the black beat fails naming it", headId, plantT),
	plantBeat.verdict.evidence
)

-- one lit KICK WAVE beam turned mid-window
local kickCase = CASES[CASE.KickWave]
local turned: { Sample } = table.clone(kickSamples)
local midT = (kickCase.startS + (kickCase.toS :: number)) / 2
local mid = table.clone(assert(Rules.stateAt(kickSamples, midT), "a KICK WAVE state mid-window"))
local beam: string? = nil
local laserSig = mid.fixtures[FAM.Lasers]
for k = 1, #laserSig do
	if string.sub(laserSig, k, k) ~= CHAR.Dark then
		beam = tostring(k)
		break
	end
end
local key = assert(beam, "a lit KICK WAVE beam mid-window")
local r = math.rad(Rules.AimToleranceDeg * PLANT_TURNS)
local aim: Rules.Dir? = nil
for _, s in kickSamples do
	if s.t <= midT and s.aims[key] ~= nil then
		aim = s.aims[key]
	end
end
local a = assert(aim, "the beam's aim before mid-window")
-- a unit direction across the aim (the aim crossed with the axis it leans on least), so the turn is r whatever the aim
local axis = if math.abs(a[1]) < 0.5 then { 1, 0, 0 } else { 0, 1, 0 }
local px, py, pz = a[2] * axis[3] - a[3] * axis[2], a[3] * axis[1] - a[1] * axis[3], a[1] * axis[2] - a[2] * axis[1]
local len = math.sqrt(px * px + py * py + pz * pz)
local c, sn = math.cos(r), math.sin(r)
mid.t, mid.at = midT, midT
mid.aims = { [key] = { a[1] * c + px / len * sn, a[2] * c + py / len * sn, a[3] * c + pz / len * sn } }
table.insert(turned, mid)
table.sort(turned, function(x, y)
	return x.t < y.t
end)
local still: Judge.Item? = nil
for _, it in Judge.case(CASE.KickWave, kickCase, turned, census, VALUES) do
	if it.check == CHECK.AimsStill then
		still = it
	end
end
local v = (assert(still, "an aims_still check")).verdict
report(
	v.status == STATUS.Fail and string.find(v.evidence, "1 turned past", 1, true) ~= nil,
	string.format("planted: KICK WAVE beam %s turned %g deg at %.3f s fails aims_still", key, math.deg(r), midT),
	v.evidence
)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("playkit_recipe_coord_calib_eclipse: " .. failed .. " checks failed")
end
