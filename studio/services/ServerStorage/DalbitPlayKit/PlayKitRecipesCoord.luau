--!strict
-- The coordinated-firing recipes of the PlayKit's play recipes (PlayKitRecipe; brief 85 items 13 and 26 to 28, the round 2
-- Play, docs/detail-notes/85-coordinated-firing/): one recipe per changed behaviour, both venues. Each takes the player to the
-- venue, plays the venue's committed track (PlayKitRecipeCoordData) from its case's seek, samples the venue's own rig on the
-- client until the case's window ends (PlayKitRecipeCoordClient, through PlayKitRecipeCoordSteps) and judges the samples
-- from what a player would see, with PlayKitRecipeCoordJudge (each case's window and checks, the ones the harnesses'
-- calibration suites judge offline). Every count a recipe asserts is the spec's, committed in Data's want and checked against the
-- pattern data, with each window, by studio/club/tests/show/coord_recipe_windows.luau. Every verdict's evidence names the
-- family, its count, the first and last lit second, the fixtures on a FAIL and the client's REDUCE MOTION setting as the
-- samples read it. Registered by recipes(), under the group PlayKitRecipeNames.Group.Coord ("coord"); VENUE is a
-- Kit.ShowVenues Id ("eclipse", "hanmadang"):
--   coord.limits             the precondition: the client's SeoulShowPlan HeadLimits page against what the server's Kit gives
--                            (PlayKitRecipeCoordLimits.stadium, to the page's rounding), and the client's Kit head inputs
--                            against the server's (ECLIPSE's caps are made from them)
--   coord.VENUE_no_pattern   today's head motion with no pattern playing: Data's noPattern track from 0 s to the first
--                            pattern (a live track's opening the slot holds none in): the rig shows no pattern, its heads
--                            turn and none holds one direction throughout (PlayKitRecipeCoordAims.heads), and the client
--                            logs no head move made dark (CoordVenueHeads' warning)
--   coord.VENUE_runway       RUNWAY: the heads lit rise to want.heads (every head, item 27); the lasers open at opensS
--   coord.VENUE_carousel     CAROUSEL: every head lit, want.lasers beams lit (the fence), the pointer on at least
--                            want.peakSets head sets (the heads lit brighter than the rest)
--   coord.VENUE_kick_wave    KICK WAVE: want.lasers beams at the peak, at least want.laserSets lit sets (the firing
--                            travels), and every lit beam's aim still in its carrier's frame (a ring laser's ring: item 28)
--   coord.VENUE_riser_burst  RISER then BURST: want.strobes strobes lit before the black beat, the black beat dark per family,
--                            the hit white per family on want's white counts, and no white head after the hit to the drop's
--                            first bar's end (no second show's drop flash while the Heads layer leads)
--   coord.VENUE_canopy       CANOPY: want.lasers beams (the sheet) and at least want.strobeSets strobe sets (the pops)
--   coord.VENUE_reduce_motion  REDUCE MOTION on as the player turns it on (the settings panel's own change), sampled only
--                            once the client reads it on, put back after; the riser_burst case: the pattern still shows,
--                            no strobe on-edge, no strobe lit and no white in any family
--   coord.VENUE_landing      the canopy window: landing lights equal the heads lit up to Kit.ShowCoord.Landing.Budget,
--                            no drawn pool under a light (the stadium) and the lens light off where a light owns it; at
--                            ECLIPSE a landing light (PlayKitRecipeCoordLanding's form) per head and par lit, reaching
--                            want.landing and never passing it
--   coord.console            no error from Show.Coord, CoordVenue*, LandingRig, StadiumRig or ClubRig in the server's or
--                            the client's log since the run's mark
-- Not built from Instances here: the stadium walls the Led layer doesn't hold taking the drop hits (which strip lines the
-- layer holds is CoordVenueLamps' writer's, not on the parts). Setup, as the Play brief has it: PlayKit.open(),
-- PlayKit.stageClient(), PlayKitRecipeClient.arm() in the Client data model and PlayKitSky before any look reads. The served
-- commit carries Kit.ShowCoord.Pattern.Enabled and Landing.Enabled true; a recipe reads them and never sets them, and a flag
-- off is NOT RUN naming it. A family whose census is short of the spec's count, or a window that never lit one, is NOT RUN.
-- Values: Kit.ShowVenues (each venue's Beams.MomentPools), Kit.ShowCoord (Landing.Budget), Kit.ClubLife.BarBeats,
-- Kit.ClubLife (head inputs).
-- Test: the judgements are tests/playkit_recipe_coord_*.luau's, the committed data studio/club/tests/show/coord_play_recipe
-- .luau's and coord_recipe_windows.luau's; the steps are proved by a Play run. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitRecipesCoord. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesCoord.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayKitLog = require("./PlayKitLog")
local PlayKitRecipeCoordData = require("./PlayKitRecipeCoordData")
local PlayKitRecipeCoordJudge = require("./PlayKitRecipeCoordJudge")
local PlayKitRecipeCoordLimits = require("./PlayKitRecipeCoordLimits")
local PlayKitRecipeCoordRules = require("./PlayKitRecipeCoordRules")
local PlayKitRecipeCoordSteps = require("./PlayKitRecipeCoordSteps")
local PlayKitRecipeCtx = require("./PlayKitRecipeCtx")
local PlayKitRecipeNames = require("./PlayKitRecipeNames")
local PlayKitRun = require("./PlayKitRun")

local Kit = require(ReplicatedStorage.DalbitShared.Kit)

type Ctx = PlayKitRecipeCtx.Ctx
type Case = PlayKitRecipeCoordData.Case
type Sample = PlayKitRecipeCoordRules.Sample
type Census = PlayKitRecipeCoordRules.Census
type Played = PlayKitRecipeCoordSteps.Played
type ErrorEntry = PlayKitRecipeCoordRules.ErrorEntry

local Rules = PlayKitRecipeCoordRules
local Steps = PlayKitRecipeCoordSteps
local Judge = PlayKitRecipeCoordJudge
local Limits = PlayKitRecipeCoordLimits
local CASE = PlayKitRecipeCoordData.Case

local NAMES = table.freeze({
	Recipe = table.freeze({
		ReduceMotion = "reduce_motion",
		Landing = "landing",
		NoPattern = "no_pattern",
		Limits = "limits",
		Console = "console",
	}),
	-- the places the console check looks for in an error's text: ReplicatedStorage.DalbitClub.Show.Coord.*, CoordVenue*
	Fragments = table.freeze({ "Show.Coord", "CoordVenue", "LandingRig", "StadiumRig", "ClubRig" }),
	-- CoordVenueHeads' warning when a lit head move doesn't fit its window
	MadeDark = table.freeze({ "made dark" }),
	-- the checks only the recipes make (the cases' are PlayKitRecipeCoordJudge.Check)
	Check = table.freeze({
		StadiumPage = "stadium_head_limits",
		HeadInputs = "head_inputs",
		NoMadeDark = "no_made_dark",
		Server = "server_errors",
		Client = "client_errors",
	}),
})
local CHECK = NAMES.Check
local JCHECK = Judge.Check

local PlayKitRecipesCoord = {}

-- the venue's Kit values the judgements take; momentHeads its Beams' MomentPools (nil for a venue with none)
local function valuesOf(venue: string): PlayKitRecipeCoordJudge.Values
	local momentHeads: number? = nil
	for _, entry in Kit.ShowVenues do
		if type(entry) == "table" and entry.Id == venue and type(entry.Beams) == "table" then
			momentHeads = entry.Beams.MomentPools
		end
	end
	return {
		barBeats = Kit.ClubLife.BarBeats,
		landingBudget = Kit.ShowCoord.Landing.Budget,
		drawsPools = venue == Kit.ShowVenues.hanmadang.Id,
		momentHeads = momentHeads,
	}
end

local function applyAll(ctx: Ctx, items: { PlayKitRecipeCoordJudge.Item }, samples: { Sample })
	for _, it in items do
		Steps.apply(ctx, it.check, it.verdict, samples)
	end
end

-- a case played over its window, or nil (NOT RUN written)
local function played(ctx: Ctx, venue: string, key: string): (Played?, Case)
	local data = PlayKitRecipeCoordData.Venues[venue]
	local case = data.cases[key]
	if not Steps.patternFlag(ctx) then
		return nil, case
	end
	local fromS, toS = Judge.window(key, case, valuesOf(venue))
	return Steps.run(ctx, venue, data.track, fromS, toS), case
end

-- one case's recipe: played, then judged by PlayKitRecipeCoordJudge
local function caseRecipe(key: string): (venue: string) -> (Ctx) -> ()
	return function(venue)
		return function(ctx)
			local p, case = played(ctx, venue, key)
			if p ~= nil then
				applyAll(ctx, Judge.case(key, case, p.samples, p.census, valuesOf(venue)), p.samples)
			end
		end
	end
end

-- the riser_burst case sampled with REDUCE MOTION on, the setting put back after; nil (NOT RUN written) when not
local function reducedRun(ctx: Ctx, venue: string, case: Case, toS: number): Played?
	local player = Steps.playerOf()
	local setting = Steps.reduceSetting()
	if setting == nil then
		ctx.notRun(JCHECK.NoFlashNoWhite, "Kit.House.ReduceMotion is not a setting's attribute (no settings prefix)")
		return nil
	end
	local before, readWhy = Steps.settingOn(player, setting, nil)
	if type(before) ~= "boolean" then
		ctx.notRun(JCHECK.NoFlashNoWhite, "the client's REDUCE MOTION could not be read: " .. tostring(readWhy))
		return nil
	end
	local onWhy = Steps.settingTo(player, setting, true)
	if onWhy ~= nil then
		Steps.settingTo(player, setting, before)
		ctx.notRun(JCHECK.NoFlashNoWhite, "REDUCE MOTION did not turn on in the client: " .. onWhy)
		return nil
	end
	local p: Played? = nil
	local ok, err = pcall(function()
		p = Steps.run(ctx, venue, PlayKitRecipeCoordData.Venues[venue].track, case.seekS, toS)
	end)
	local backWhy = Steps.settingTo(player, setting, before)
	if not ok then
		error(err, 0)
	end
	if backWhy ~= nil then
		warn(
			Steps.qualified(NAMES.Recipe.ReduceMotion) .. ": REDUCE MOTION was not put back in the client: " .. backWhy
		)
	end
	return p
end

local function reduceMotion(venue: string): (Ctx) -> ()
	return function(ctx)
		if not Steps.patternFlag(ctx) then
			return
		end
		local case = PlayKitRecipeCoordData.Venues[venue].cases[CASE.RiserBurst]
		local values = valuesOf(venue)
		local _, toS = Judge.window(CASE.RiserBurst, case, values)
		local p = reducedRun(ctx, venue, case, toS)
		if p ~= nil then
			applyAll(ctx, Judge.reduce(case, p.samples, p.census, values), p.samples)
		end
	end
end

local function landing(venue: string): (Ctx) -> ()
	return function(ctx)
		if not Steps.landingFlag(ctx) then
			return
		end
		local p, case = played(ctx, venue, CASE.Canopy)
		if p == nil then
			return
		end
		if not p.landingFolder then
			ctx.notRun(
				JCHECK.Landing,
				"no landing light Folder of venue " .. venue .. " in the client's workspace (its rig made no light)"
			)
			return
		end
		applyAll(ctx, Judge.landing(case, p.samples, p.census, valuesOf(venue)), p.samples)
	end
end

-- the client's log since the run's mark, or nil and why
local function clientLog(): ({ [string]: any }?, string?)
	return Steps.ask(Steps.playerOf(), { what = PlayKitRecipeNames.Coord.Log })
end

local function noPattern(venue: string): (Ctx) -> ()
	return function(ctx)
		if not Steps.patternFlag(ctx) then
			return
		end
		local quiet = PlayKitRecipeCoordData.Venues[venue].noPattern
		local p = Steps.run(ctx, venue, quiet.track, 0, quiet.toS)
		if p == nil then
			return
		end
		applyAll(ctx, Judge.noPattern(quiet, p.samples, p.census), p.samples)
		local reply, why = clientLog()
		if reply == nil then
			ctx.notRun(CHECK.NoMadeDark, tostring(why))
			return
		end
		local warnings = (reply.warnings or {}) :: { ErrorEntry }
		Steps.apply(ctx, CHECK.NoMadeDark, Rules.console(warnings, NAMES.MadeDark))
	end
end

local function limits(ctx: Ctx)
	local reply, why = Steps.sample(Steps.playerOf(), Kit.ShowVenues.hanmadang.Id, 0)
	local got = if reply ~= nil then reply.limits else nil
	if type(got) ~= "table" then
		ctx.notRun(CHECK.StadiumPage, "the client sent no head limits: " .. tostring(why))
		return
	end
	local inputs = Limits.inputs(Kit)
	local page = Limits.compare(
		"the client's SeoulShowPlan HeadLimits",
		got.stadium or {},
		Limits.stadium(inputs),
		Limits.PageRound
	)
	Steps.apply(ctx, CHECK.StadiumPage, page)
	local clientInputs = Limits.eclipse((got.inputs or {}) :: PlayKitRecipeCoordLimits.Inputs)
	Steps.apply(
		ctx,
		CHECK.HeadInputs,
		Limits.compare("the client's Kit head inputs", clientInputs, Limits.eclipse(inputs), 0)
	)
end

local function console(ctx: Ctx)
	local runFolder = PlayKitRun.get()
	local since = if runFolder ~= nil then PlayKitRun.openedAt(runFolder) else 0
	local server: { ErrorEntry } = {}
	for _, e in PlayKitLog.read(since).errors do
		table.insert(server, { message = e.message, count = e.count })
	end
	Steps.apply(ctx, CHECK.Server, Rules.console(server, NAMES.Fragments))
	local reply, why = clientLog()
	if reply == nil then
		ctx.notRun(CHECK.Client, tostring(why))
		return
	end
	Steps.apply(ctx, CHECK.Client, Rules.console((reply.errors or {}) :: { ErrorEntry }, NAMES.Fragments))
end

function PlayKitRecipesCoord.recipes(): { PlayKitRecipeCtx.Recipe }
	local out: { PlayKitRecipeCtx.Recipe } = { { name = Steps.qualified(NAMES.Recipe.Limits), run = limits } }
	local builders: { [string]: (venue: string) -> (Ctx) -> () } = {
		[NAMES.Recipe.NoPattern] = noPattern,
		[CASE.Runway] = caseRecipe(CASE.Runway),
		[CASE.Carousel] = caseRecipe(CASE.Carousel),
		[CASE.KickWave] = caseRecipe(CASE.KickWave),
		[CASE.RiserBurst] = caseRecipe(CASE.RiserBurst),
		[CASE.Canopy] = caseRecipe(CASE.Canopy),
		[NAMES.Recipe.ReduceMotion] = reduceMotion,
		[NAMES.Recipe.Landing] = landing,
	}
	local order = {
		NAMES.Recipe.NoPattern,
		CASE.Runway,
		CASE.Carousel,
		CASE.KickWave,
		CASE.RiserBurst,
		CASE.Canopy,
		NAMES.Recipe.ReduceMotion,
		NAMES.Recipe.Landing,
	}
	for _, venue in { Kit.ShowVenues.eclipse.Id, Kit.ShowVenues.hanmadang.Id } do
		for _, case in order do
			table.insert(out, { name = Steps.recipeName(venue, case), run = builders[case](venue) })
		end
	end
	table.insert(out, { name = Steps.qualified(NAMES.Recipe.Console), run = console })
	return out
end

return table.freeze(PlayKitRecipesCoord)
