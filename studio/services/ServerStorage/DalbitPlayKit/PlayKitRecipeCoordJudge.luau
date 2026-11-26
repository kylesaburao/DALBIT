--!strict
-- What each coordinated-firing play recipe judges (brief 85 round 2, PlayKitRecipesCoord): per case, the window the
-- recipe samples and its checks, in order, each a PlayKitRecipeCoordRules Verdict over the samples of that window. The
-- recipe plays the window in Studio and applies the list; the flags-on harnesses' calibration suites
-- (tests/playkit_recipe_coord_calib_*.luau) judge their own samples of the same window with the same list. Pure: Kit
-- values are passed in.
--   Judge.Check.<c>   the check names a recipe reports (the Play brief cites them)
--   Judge.Values      { barBeats (Kit.ClubLife.BarBeats), landingBudget (Kit.ShowCoord.Landing.Budget), drawsPools (the
--                     venue draws pools: the stadium) }
--   Judge.window(key, case, values) -> (fromS, toS)   the window a case's recipe samples: from its seek to its toS
--     (riser_burst: to the drop's first bar's end)
--   Judge.case(key, case, samples, census, values) -> { Item }   a case's checks by PlayKitRecipeCoordData.Case key:
--     runway: pattern, heads_lay_rows (heads rise to want.heads), lasers_open (at want.opensS); carousel: pattern,
--     heads_lit, fence_lit (want.lasers), pointer_walks (want.peakSets); kick_wave: pattern, lasers_peak, firing_travels
--     (want.laserSets), aims_still; riser_burst: pattern (then thenPattern), strobes_lit (before the black beat),
--     black_beat, white_hit (case.white), no_drop_flash (no white head from hitEndS to the window's end); canopy: pattern,
--     sheet_lit (want.lasers), strobes_pop (want.strobeSets)
--   Judge.reduce(case, samples, census, values) -> { Item }   REDUCE MOTION over the riser_burst case: no_flash_no_white
--   Judge.landing(case, samples, census, values) -> { Item }   the canopy case: landing_lights (PlayKitRecipeCoordLanding,
--     with want.landing as the peak)
--   Judge.noPattern(quiet, samples, census) -> { Item }   a venue's no-pattern stretch (Data's noPattern: its track from
--     0 s to toS): no_pattern (the rig shows none, PlayKitRecipeCoordAims.slotOff) and heads_move (today's head motion,
--     PlayKitRecipeCoordAims.heads)
--   Item = { check, verdict }
-- Test: the judgements' own tests (tests/playkit_recipe_coord_*.luau) and the calibration suites. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitRecipeCoordJudge. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordJudge.luau.
local Aims = require("./PlayKitRecipeCoordAims")
local Beat = require("./PlayKitRecipeCoordBeat")
local Data = require("./PlayKitRecipeCoordData")
local Landing = require("./PlayKitRecipeCoordLanding")
local Rules = require("./PlayKitRecipeCoordRules")

type Case = Data.Case
type Sample = Rules.Sample
type Census = Rules.Census
type Verdict = Rules.Verdict

export type Values = { barBeats: number, landingBudget: number, drawsPools: boolean }
export type Item = { check: string, verdict: Verdict }

local CASE = Data.Case
local FAM = Rules.Fam

local CHECK = table.freeze({
	Pattern = "pattern",
	HeadsLayRows = "heads_lay_rows",
	LasersOpen = "lasers_open",
	HeadsLit = "heads_lit",
	FenceLit = "fence_lit",
	PointerWalks = "pointer_walks",
	LasersPeak = "lasers_peak",
	FiringTravels = "firing_travels",
	AimsStill = "aims_still",
	StrobesLit = "strobes_lit",
	BlackBeat = "black_beat",
	WhiteHit = "white_hit",
	NoDropFlash = "no_drop_flash",
	SheetLit = "sheet_lit",
	StrobesPop = "strobes_pop",
	NoFlashNoWhite = "no_flash_no_white",
	Landing = "landing_lights",
	NoPattern = "no_pattern",
	HeadsMove = "heads_move",
})

local Judge = {}
Judge.Check = CHECK

local function wantOf(case: Case): Data.Want
	return assert(case.want, "PlayKitRecipeCoordJudge: a case with no want")
end

-- every family the census found, sorted
local function familiesOf(census: Census): { string }
	local out: { string } = {}
	for fam in census.ids do
		table.insert(out, fam)
	end
	table.sort(out)
	return out
end

-- the riser_burst case's sampling end: the drop's first bar's end
local function dropEnd(case: Case, values: Values): number
	return (assert(case.dropS, "PlayKitRecipeCoordJudge: riser_burst with no dropS")) + values.barBeats * case.beatS
end

function Judge.window(key: string, case: Case, values: Values): (number, number)
	if key == CASE.RiserBurst then
		return case.seekS, dropEnd(case, values)
	end
	return case.seekS, assert(case.toS, "PlayKitRecipeCoordJudge: a case with no toS")
end

local function item(check: string, verdict: Verdict): Item
	return { check = check, verdict = verdict }
end

local function patternOf(case: Case, got: { Sample }, toS: number): Item
	local want = { pattern = case.pattern, variant = case.variant, thenPattern = case.thenPattern }
	return item(CHECK.Pattern, Rules.pattern(got, want, case.startS, toS))
end

local function runway(case: Case, got: { Sample }, census: Census, toS: number): { Item }
	local want = wantOf(case)
	return {
		patternOf(case, got, toS),
		item(CHECK.HeadsLayRows, Rules.rises(got, census, FAM.Heads, want.heads, case.startS, toS)),
		item(CHECK.LasersOpen, Rules.opens(got, census, FAM.Lasers, want.opensS, case.beatS, case.startS, toS)),
	}
end

local function carousel(case: Case, got: { Sample }, census: Census, toS: number): { Item }
	local want = wantOf(case)
	return {
		patternOf(case, got, toS),
		item(CHECK.HeadsLit, Rules.most(got, census, FAM.Heads, want.heads, case.startS, toS)),
		item(CHECK.FenceLit, Rules.most(got, census, FAM.Lasers, want.lasers, case.startS, toS)),
		item(CHECK.PointerWalks, Rules.moves(got, Rules.pointer, want.peakSets, case.startS, toS)),
	}
end

local function kickWave(case: Case, got: { Sample }, census: Census, toS: number): { Item }
	local want = wantOf(case)
	return {
		patternOf(case, got, toS),
		item(CHECK.LasersPeak, Rules.most(got, census, FAM.Lasers, want.lasers, case.startS, toS)),
		item(CHECK.FiringTravels, Rules.moves(got, Rules.family(FAM.Lasers), want.laserSets, case.startS, toS)),
		item(CHECK.AimsStill, Aims.still(got, census, case.startS, toS)),
	}
end

local function riserBurst(case: Case, got: { Sample }, census: Census, toS: number): { Item }
	local want = wantOf(case)
	local dropS, beatS = case.dropS :: number, case.beatS
	local pattern = { pattern = case.pattern, thenPattern = case.thenPattern }
	local white: { [string]: number } = assert(case.white, "PlayKitRecipeCoordJudge: riser_burst with no white counts")
	local hitEnd: number = assert(case.hitEndS, "PlayKitRecipeCoordJudge: riser_burst with no hitEndS")
	return {
		item(CHECK.Pattern, Rules.pattern(got, pattern, case.seekS, toS)),
		item(CHECK.StrobesLit, Rules.most(got, census, FAM.Strobes, want.strobes, case.seekS, dropS - beatS)),
		item(CHECK.BlackBeat, Beat.blackBeat(got, census, familiesOf(census), dropS - beatS, dropS)),
		item(CHECK.WhiteHit, Beat.whiteHit(got, census, white, dropS, dropS + beatS)),
		item(CHECK.NoDropFlash, Beat.noWhite(got, census, FAM.Heads, hitEnd, toS)),
	}
end

local function canopy(case: Case, got: { Sample }, census: Census, toS: number): { Item }
	local want = wantOf(case)
	return {
		patternOf(case, got, toS),
		item(CHECK.SheetLit, Rules.most(got, census, FAM.Lasers, want.lasers, case.startS, toS)),
		item(CHECK.StrobesPop, Rules.moves(got, Rules.family(FAM.Strobes), want.strobeSets, case.startS, toS)),
	}
end

local CASES: { [string]: (Case, { Sample }, Census, number) -> { Item } } = table.freeze({
	[CASE.Runway] = runway,
	[CASE.Carousel] = carousel,
	[CASE.KickWave] = kickWave,
	[CASE.RiserBurst] = riserBurst,
	[CASE.Canopy] = canopy,
})

function Judge.case(key: string, case: Case, samples: { Sample }, census: Census, values: Values): { Item }
	local judge = assert(CASES[key], "PlayKitRecipeCoordJudge: no case " .. key)
	local _, toS = Judge.window(key, case, values)
	return judge(case, samples, census, toS)
end

function Judge.reduce(case: Case, samples: { Sample }, census: Census, values: Values): { Item }
	local fromS, toS = Judge.window(CASE.RiserBurst, case, values)
	return { item(CHECK.NoFlashNoWhite, Beat.calm(samples, census, familiesOf(census), fromS, toS)) }
end

function Judge.landing(case: Case, samples: { Sample }, census: Census, values: Values): { Item }
	local _, toS = Judge.window(CASE.Canopy, case, values)
	local want: Data.Want = case.want or {}
	local spec: Landing.Spec = { budget = values.landingBudget, drawsPools = values.drawsPools, peak = want.landing }
	return { item(CHECK.Landing, Landing.judge(samples, census, spec, case.startS, toS)) }
end

function Judge.noPattern(quiet: Data.NoPattern, samples: { Sample }, census: Census): { Item }
	return {
		item(CHECK.NoPattern, Aims.slotOff(samples, 0, quiet.toS)),
		item(CHECK.HeadsMove, Aims.heads(samples, census, 0, quiet.toS)),
	}
end

return table.freeze(Judge)
