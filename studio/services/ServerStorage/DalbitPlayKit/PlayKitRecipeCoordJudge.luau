--!strict
-- What each coordinated-firing play recipe judges (brief 85 round 2, PlayKitRecipesCoord): per case, the window the
-- recipe samples and its checks, in order, each a PlayKitRecipeCoordRules Verdict over the samples of that window. The
-- recipe plays the window in Studio and applies the list; the flags-on harnesses' calibration suites
-- (tests/playkit_recipe_coord_calib_*.luau) judge their own samples of the same window with the same list. Pure: Kit
-- values are passed in.
--   Judge.Check.<c>   the check names a recipe reports (the Play brief cites them)
--   Judge.Values      { barBeats (Kit.ClubLife.BarBeats), landingBudget (Kit.ShowCoord.Landing.Budget), drawsPools (the
--                     venue draws pools: the stadium), momentHeads (the venue's Beams' MomentPools: the heads its peak
--                     drop's special moment keeps lit; nil, ECLIPSE: no moment heads are excused) }
--   Judge.window(key, case, values) -> (fromS, toS)   the window a case's recipe samples: from its seek to its toS
--     (riser_burst: to the drop's first bar's end)
--   Judge.case(key, case, samples, census, values) -> { Item }   a case's checks by PlayKitRecipeCoordData.Case key, its
--     samples from the seek on (a state sampled before it never holds in), its counts from the first sample showing
--     the case's pattern, not before its start, to the first sample after that showing another (else the window's end;
--     the landing light's too), so neither neighbouring pattern's state counts. The pattern check FAILs when the rig
--     lost the pattern before the window's end other than at the run's scheduled end, naming when; else its evidence
--     names the span counted:
--     runway: pattern, heads_lay_rows (heads rise to want.heads), lasers_open (at want.opensS); carousel: pattern,
--     heads_lit, fence_lit (want.lasers), pointer_walks (want.peakSets); kick_wave: pattern, lasers_peak, firing_travels
--     (want.laserSets), aims_still; riser_burst: pattern (then thenPattern), strobes_lit (from the first sample showing
--     RISER to the black beat),
--     black_beat, white_hit (case.white), no_drop_flash (no white head from hitEndS to the window's end; with
--     values.momentHeads, on the heads the slot owns: brief 85 item 24 gives the peak drop's special moment the heads from
--     the stage after the hit, so the heads lit on the first sample from hitEndS, which must number momentHeads, are
--     the moment's and excused (Beat.momentHeads), and the rest must stay non-white. BURST's README "white only for hits
--     and strobes" describes the pattern's own colours; once the moment takes the heads they show the moment's look,
--     which item 24 leaves unchanged: "outside the slot the moments are unchanged"); canopy: pattern,
--     sheet_lit (want.lasers), strobes_pop (want.strobeSets)
--   Judge.reduce(case, samples, census, values) -> { Item }   REDUCE MOTION over the riser_burst case: no_flash_no_white,
--     from the first sample showing RISER (the seek's first frames show the rig before it turns)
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

export type Values = { barBeats: number, landingBudget: number, drawsPools: boolean, momentHeads: number? }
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

-- the samples from the seek on: a state sampled before the seek (the track played elsewhere) never holds into the window
local function fromSeek(case: Case, got: { Sample }): { Sample }
	local out: { Sample } = {}
	for _, s in got do
		if s.t >= case.seekS then
			table.insert(out, s)
		end
	end
	return out
end

-- where a case's counts start: the first sample showing the case's pattern (searched from the seek, so a flip stamped a
-- frame early still counts), not before the run's start; the state the previous pattern left never counts. The run's
-- start when none shows it (its pattern check fails then). riser_burst's run starts before its seek: its first sample
-- showing RISER
local function shownFrom(case: Case, got: { Sample }): number
	for _, s in got do
		if s.pattern == case.pattern then
			return math.max(s.t, case.startS)
		end
	end
	return case.startS
end

-- where a case's counts end: the first sample after from showing another pattern (the next run's first frame), else toS
local function shownTo(case: Case, got: { Sample }, from: number, toS: number): number
	for _, s in got do
		if s.t > from and s.t < toS and s.pattern ~= case.pattern then
			return s.t
		end
	end
	return toS
end

-- the pattern check over [startS, toS), failing when the rig lost the pattern before the window's end (cut, shownTo's)
-- unless that is the run's scheduled end (endS, to Data's rounding); the evidence names the span counted
local function patternOf(case: Case, got: { Sample }, from: number, cut: number, toS: number): Item
	local want = { pattern = case.pattern, variant = case.variant, thenPattern = case.thenPattern }
	local v = Rules.pattern(got, want, case.startS, toS)
	if cut < toS and cut < case.endS - Data.Rounding then
		local s = Rules.stateAt(got, cut)
		return item(
			CHECK.Pattern,
			Rules.verdict(
				false,
				string.format(
					"%s; the rig left %s at %.3f s (showing %s), before the run's end %.3f s",
					v.evidence,
					case.pattern,
					cut,
					tostring(if s ~= nil then s.pattern else nil),
					case.endS
				)
			)
		)
	end
	return item(CHECK.Pattern, { status = v.status, evidence = v.evidence .. "; counted " .. Rules.window(from, cut) })
end

local function runway(case: Case, got: { Sample }, census: Census, from: number, toS: number, windowS: number): { Item }
	local want = wantOf(case)
	return {
		patternOf(case, got, from, toS, windowS),
		item(CHECK.HeadsLayRows, Rules.rises(got, census, FAM.Heads, want.heads, from, toS)),
		item(CHECK.LasersOpen, Rules.opens(got, census, FAM.Lasers, want.opensS, case.beatS, from, toS)),
	}
end

local function carousel(
	case: Case,
	got: { Sample },
	census: Census,
	from: number,
	toS: number,
	windowS: number
): { Item }
	local want = wantOf(case)
	return {
		patternOf(case, got, from, toS, windowS),
		item(CHECK.HeadsLit, Rules.most(got, census, FAM.Heads, want.heads, from, toS)),
		item(CHECK.FenceLit, Rules.most(got, census, FAM.Lasers, want.lasers, from, toS)),
		item(CHECK.PointerWalks, Rules.moves(got, Rules.pointer, want.peakSets, from, toS)),
	}
end

local function kickWave(
	case: Case,
	got: { Sample },
	census: Census,
	from: number,
	toS: number,
	windowS: number
): { Item }
	local want = wantOf(case)
	return {
		patternOf(case, got, from, toS, windowS),
		item(CHECK.LasersPeak, Rules.most(got, census, FAM.Lasers, want.lasers, from, toS)),
		item(CHECK.FiringTravels, Rules.moves(got, Rules.family(FAM.Lasers), want.laserSets, from, toS)),
		item(CHECK.AimsStill, Aims.still(got, census, from, toS)),
	}
end

-- no white head from the hit's end, the moment's heads excused where the venue has them (the header's no_drop_flash)
local function noDropFlash(got: { Sample }, census: Census, hitEnd: number, toS: number, values: Values): Verdict
	local want = values.momentHeads
	if want == nil then
		return Beat.noWhite(got, census, FAM.Heads, hitEnd, toS)
	end
	local excused, failed = Beat.momentHeads(got, census, FAM.Heads, hitEnd, want)
	if failed ~= nil then
		return failed
	end
	return Beat.noWhite(got, census, FAM.Heads, hitEnd, toS, excused)
end

local function riserBurst(
	case: Case,
	got: { Sample },
	census: Census,
	from: number,
	toS: number,
	values: Values
): { Item }
	local want = wantOf(case)
	local dropS, beatS = case.dropS :: number, case.beatS
	local pattern = { pattern = case.pattern, thenPattern = case.thenPattern }
	local white: { [string]: number } = assert(case.white, "PlayKitRecipeCoordJudge: riser_burst with no white counts")
	local hitEnd: number = assert(case.hitEndS, "PlayKitRecipeCoordJudge: riser_burst with no hitEndS")
	return {
		item(CHECK.Pattern, Rules.pattern(got, pattern, case.seekS, toS)),
		item(CHECK.StrobesLit, Rules.most(got, census, FAM.Strobes, want.strobes, from, dropS - beatS)),
		item(CHECK.BlackBeat, Beat.blackBeat(got, census, familiesOf(census), dropS - beatS, dropS)),
		item(CHECK.WhiteHit, Beat.whiteHit(got, census, white, dropS, dropS + beatS)),
		item(CHECK.NoDropFlash, noDropFlash(got, census, hitEnd, toS, values)),
	}
end

local function canopy(case: Case, got: { Sample }, census: Census, from: number, toS: number, windowS: number): { Item }
	local want = wantOf(case)
	return {
		patternOf(case, got, from, toS, windowS),
		item(CHECK.SheetLit, Rules.most(got, census, FAM.Lasers, want.lasers, from, toS)),
		item(CHECK.StrobesPop, Rules.moves(got, Rules.family(FAM.Strobes), want.strobeSets, from, toS)),
	}
end

local CASES: { [string]: (Case, { Sample }, Census, number, number, number) -> { Item } } = table.freeze({
	[CASE.Runway] = runway,
	[CASE.Carousel] = carousel,
	[CASE.KickWave] = kickWave,
	[CASE.Canopy] = canopy,
})

function Judge.case(key: string, case: Case, samples: { Sample }, census: Census, values: Values): { Item }
	local judge = CASES[key]
	assert(judge ~= nil or key == CASE.RiserBurst, "PlayKitRecipeCoordJudge: no case " .. key)
	local _, toS = Judge.window(key, case, values)
	local got = fromSeek(case, samples)
	if judge == nil then
		return riserBurst(case, got, census, shownFrom(case, got), toS, values)
	end
	local from = shownFrom(case, got)
	return judge(case, got, census, from, shownTo(case, got, from, toS), toS)
end

function Judge.reduce(case: Case, samples: { Sample }, census: Census, values: Values): { Item }
	local fromS, toS = Judge.window(CASE.RiserBurst, case, values)
	local got = fromSeek(case, samples)
	local shown = false
	for _, s in got do
		shown = shown or s.pattern == case.pattern
	end
	-- from the first sample showing the pattern (the seek's first frames show the rig before it turns)
	local from = if shown then math.max(shownFrom(case, got), fromS) else fromS
	return { item(CHECK.NoFlashNoWhite, Beat.calm(got, census, familiesOf(census), from, toS)) }
end

function Judge.landing(case: Case, samples: { Sample }, census: Census, values: Values): { Item }
	local _, toS = Judge.window(CASE.Canopy, case, values)
	local want: Data.Want = case.want or {}
	local spec: Landing.Spec = { budget = values.landingBudget, drawsPools = values.drawsPools, peak = want.landing }
	local got = fromSeek(case, samples)
	local from = shownFrom(case, got)
	return { item(CHECK.Landing, Landing.judge(got, census, spec, from, shownTo(case, got, from, toS))) }
end

function Judge.noPattern(quiet: Data.NoPattern, samples: { Sample }, census: Census): { Item }
	return {
		item(CHECK.NoPattern, Aims.slotOff(samples, 0, quiet.toS)),
		item(CHECK.HeadsMove, Aims.heads(samples, census, 0, quiet.toS)),
	}
end

return table.freeze(Judge)
