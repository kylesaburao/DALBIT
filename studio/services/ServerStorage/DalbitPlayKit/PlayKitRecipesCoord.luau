--!strict
-- The coordinated-firing recipes of the PlayKit's play recipes (PlayKitRecipe; brief 85 item 13, the one 13-case Play,
-- docs/detail-notes/85-coordinated-firing/ and the Play checklist): one recipe per checklist row, both venues. Each takes the
-- player to the venue, plays the venue's committed track (PlayKitRecipeCoordData) from one bar before its case's section,
-- samples the venue's rig on the client for a few seconds (PlayKitRecipeCoordClient) and judges the samples
-- (PlayKitRecipeCoordRules) from what a player would see: the rig's coordination attributes and the fixtures' own lights and
-- beams. Registered by recipes(), under the group PlayKitRecipeNames.Group.Coord ("coord"); VENUE is a Kit.ShowVenues Id
-- ("eclipse", "hanmadang"):
--   coord.VENUE_runway       rows 1 and 6: RUNWAY at the intro (heads lay rows, then the lasers open)
--   coord.VENUE_carousel     rows 2 and 7: CAROUSEL on a main's first phrase, the variant the track's playlist place gives;
--                            the pointer walks as the heads lit brighter than the base change (every head stays lit;
--                            read from the heads' owners' rendered lights: ClubRigHeads' lens SpotLight Brightness in
--                            ECLIPSE, StadiumCones' cone beams at the stadium)
--   coord.VENUE_kick_wave    rows 3 and 8: KICK WAVE on its second phrase, the lasers' aims still while the firing travels
--                            (read from the engine lasers' drawn Beams, LaserFan's Attachment1; the handover from
--                            CAROUSEL's figure on the phrase line is not KICK WAVE's move)
--   coord.VENUE_riser_burst  rows 4 and 9: RISER then BURST: strobes lit, the build's last beat black, one white hit on the
--                            drop's downbeat from the lasers, heads and strobes in the one beat
--   coord.VENUE_canopy       rows 5 and 10: CANOPY on a calm section (the sheet lit, the strobes popping round the ring:
--                            the strobes' lens lights as their owners render them, ClubRigLook's in ECLIPSE and
--                            StadiumStrobes' on the LED bars at the stadium)
--   coord.VENUE_reduce_motion  row 11: REDUCE MOTION on as the player turns it on (the settings panel's own change, through its
--                            test entry, asked of the client: Coord.Setting), sampled only once the client reads it on, and
--                            put back after; the riser_burst case again: no strobe on-edge, no strobe lit, no white
--   coord.VENUE_landing      row 12: during the calm section's held pools, at most Kit.ShowCoord.Landing.Budget landing lights,
--                            no drawn pool under a real light (the stadium) and the lens light off where a light owns it (ECLIPSE),
--                            read on the client from the venue's own landing light Folder (LandingRig's, named by
--                            LandingLights.folderName) and the rig's live lights; the same arrive, play and sample steps as
--                            every case
--   coord.console            row 13: no error from Show.Coord, CoordVenue*, LandingRig, StadiumRig or ClubRig in the server's or
--                            the client's log since the run's mark
-- Setup, as the Play's checklist has it: PlayKit.open(), PlayKit.stageClient(), PlayKitRecipeClient.arm() in the Client data
-- model and PlayKitSky (rain off, the clock held) before any look reads. The branch carries Kit.ShowCoord.Pattern.Enabled and
-- Landing.Enabled true (a Play-only commit); a recipe reads them and never sets them, and a flag off is NOT RUN naming it.
-- Each step, its owner and the path it goes through (docs/BUILDER.md "Play recipes follow the architecture"):
--   arrive    the player's character (PlayKitGo, the PlayKit's move; not undone) to the floor under the venue's live rig
--             (the tagged rig under Workspace, never a stored copy) or the stadium's stop
--   music     the sound area's zone music: the music Script's test hooks on SoundSync (Kit.Sound.Staff.PickAttribute and
--             SeekAttribute .. <zone>), never a require of Playlists (a copy that never started); not undone
--   setting   the player area's settings panel: its test entry (SettingsNames.Inst.Hook, asked of the client through
--             Coord.Setting), the panel's own change, sent to the server as a player's is; sampled only once the client
--             reads it, then put back to the client's value before
--   sample    reads only: the venue's live rig on the client (PlayKitRecipeCoordClient's header) and its log
-- Not read by a Play: that CAROUSEL's pointer walks the 8 stations in eighths, KICK WAVE's rank order, the strobes' stage rates,
-- the stadium's block and ring structure and CANOPY's off-beat pops are the pattern data's and PatternChecks' (offline,
-- tests/show/coord_pattern_*.luau and coord_resolve.luau); a Play reads that each layer lights, moves and flashes as the row says.
-- Pass marks come from the rows and Kit; a family with no fixture found on the client, or a window that never lit one, is
-- NOT RUN, never a FAIL. Each recipe waits in its call for the track and the rig (bounded) and samples at most
-- NAMES.MaxWindowS seconds. Server only, Play only.
-- Values: Kit.ShowVenues (Id, Lists.Club), Kit.ShowCoord (Pattern.Enabled, Landing.Enabled, Landing.Budget), Kit.House
-- .ReduceMotion, Kit.ClubLife.BarBeats, Kit.Sound (Sync, Staff.PickAttribute, Staff.SeekAttribute), SoundNames, VenueNames, PlayKitGo's keys.
-- Test: the judgements are tests/playkit_recipe_coord_rules.luau's and the committed times
-- studio/club/tests/show/coord_play_recipe.luau's; the steps are proved by a Play run. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitRecipesCoord. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesCoord.luau.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PlayKitGo = require("./PlayKitGo")
local PlayKitLog = require("./PlayKitLog")
local PlayKitRecipeAsk = require("./PlayKitRecipeAsk")
local PlayKitRecipeCoordData = require("./PlayKitRecipeCoordData")
local PlayKitRecipeCoordRules = require("./PlayKitRecipeCoordRules")
local PlayKitRecipeCtx = require("./PlayKitRecipeCtx")
local PlayKitRecipeNames = require("./PlayKitRecipeNames")
local PlayKitRun = require("./PlayKitRun")

local Kit = require(ReplicatedStorage.DalbitShared.Kit)
local MusicState = require(ReplicatedStorage.DalbitSound.MusicState)
local SoundNames = require(ReplicatedStorage.DalbitSound.SoundNames)
local VenueNames = require(ReplicatedStorage.DalbitClub.VenueNames)

type Ctx = PlayKitRecipeCtx.Ctx
type Case = PlayKitRecipeCoordData.Case
type Sample = PlayKitRecipeCoordRules.Sample
type Verdict = PlayKitRecipeCoordRules.Verdict
-- a case played: the samples the client took, the census of fixtures it found, and whether the venue's landing light
-- Folder was in the client's workspace at the end
type Played = { samples: { Sample }, census: PlayKitRecipeCoordRules.Census, landingFolder: boolean }

local Names = PlayKitRecipeNames
local Rules = PlayKitRecipeCoordRules
local CASE = PlayKitRecipeCoordData.Case
local FAMILY = Rules.Family

-- the recipes' names beyond the case keys, the stadium's floor stop, the staff pick's wait and the bounds on a call
local NAMES = table.freeze({
	Recipe = table.freeze({ ReduceMotion = "reduce_motion", Landing = "landing", Console = "console" }),
	Join = "_",
	StadiumStop = "Hanmadang_FLOOR",
	MaxWindowS = 8, -- the longest a case samples: a recipe's call stays near ten seconds
	StartWaitS = 3, -- seconds past the track's load the pick waits for the track to start
	-- the places the console check looks for in an error's text: ReplicatedStorage.DalbitClub.Show.Coord.*, CoordVenue*
	Fragments = table.freeze({ "Show.Coord", "CoordVenue", "LandingRig", "StadiumRig", "ClubRig" }),
	Check = table.freeze({
		Flags = "flags",
		Arrive = "arrive",
		Music = "music",
		Sample = "samples",
		Pattern = "pattern",
		HeadsLayRows = "heads_lay_rows",
		LasersAfterRows = "lasers_after_rows",
		HeadsLead = "heads_lead",
		FenceLit = "fence_lit",
		PointerWalks = "pointer_walks",
		LasersLit = "lasers_lit",
		FiringTravels = "firing_travels",
		AimsStill = "aims_still",
		StrobesLit = "strobes_lit",
		BlackBeat = "black_beat",
		WhiteHit = "white_hit",
		SheetLit = "sheet_lit",
		StrobesPop = "strobes_pop",
		NoFlashNoWhite = "no_flash_no_white",
		Landing = "landing_lights",
		Server = "server_errors",
		Client = "client_errors",
	}),
})
local CHECK = NAMES.Check

local PlayKitRecipesCoord = {}

-- ---------------------------------------------------------------- shared steps

local function qualified(name: string): string
	return Names.Group.Coord .. Names.GroupSep .. name
end

local function recipeName(venue: string, case: string): string
	return qualified(venue .. NAMES.Join .. case)
end

local function apply(ctx: Ctx, check: string, verdict: Verdict)
	if verdict.status == Rules.Status.Pass then
		ctx.check(check, true, verdict.evidence)
	elseif verdict.status == Rules.Status.Fail then
		ctx.check(check, false, verdict.evidence)
	else
		ctx.notRun(check, verdict.evidence)
	end
end

local function playerOf(): Player
	return assert(Players:GetPlayers()[1], "PlayKitRecipesCoord: no player in Play")
end

-- whether the flag the recipe needs is on in Kit, else NOT RUN naming it
local function flagOn(ctx: Ctx, on: boolean, flag: string): boolean
	if not on then
		ctx.notRun(CHECK.Flags, flag .. " is false: the Play-only commit turns it on")
	end
	return on
end

local function patternFlag(ctx: Ctx): boolean
	return flagOn(ctx, Kit.ShowCoord.Pattern.Enabled, "Kit.ShowCoord.Pattern.Enabled")
end

local function landingFlag(ctx: Ctx): boolean
	return flagOn(ctx, Kit.ShowCoord.Landing.Enabled, "Kit.ShowCoord.Landing.Enabled")
end

-- the venue's rig on the server (the Atomic ECLIPSE rig is whole here): its tagged model in the Workspace (a stored copy is never chosen)
local function rigOf(venue: string): Model?
	for _, tagged in CollectionService:GetTagged(VenueNames.Tag.Rig) do
		local named = tagged:GetAttribute(VenueNames.Attr.Venue)
		if
			tagged:IsA("Model")
			and tagged:IsDescendantOf(Workspace)
			and (if named == nil then VenueNames.Default else named) == venue
		then
			return tagged
		end
	end
	return nil
end

-- the floor under a rig's middle: where the player stands to see it
local function floorUnder(rig: Model, player: Player): Vector3?
	local centre = rig:GetBoundingBox().Position
	local params = RaycastParams.new()
	local skipped: { Instance } = { rig }
	if player.Character ~= nil then
		table.insert(skipped, player.Character)
	end
	params.FilterDescendantsInstances = skipped
	local hit = Workspace:Raycast(centre, Vector3.new(0, Workspace.FallenPartsDestroyHeight - centre.Y, 0), params)
	return if hit ~= nil then hit.Position else nil
end

-- the sample request's answer from the client, or nil and why
local function ask(player: Player, request: { [string]: any }): ({ [string]: any }?, string?)
	request.kind = Names.Kind.Coord
	return PlayKitRecipeAsk.ask(player, request)
end

local function sampleOf(player: Player, venue: string, durationS: number): ({ [string]: any }?, string?)
	return ask(player, {
		what = Names.Coord.Sample,
		venue = venue,
		zone = Kit.ShowVenues[venue].Lists.Club,
		durationS = durationS,
		timeoutS = durationS,
	})
end

-- the player at the venue with its rig in the client's world; false (NOT RUN written) when not
local function arrive(ctx: Ctx, player: Player, venue: string): boolean
	if venue == Kit.ShowVenues.hanmadang.Id then
		PlayKitGo.go(NAMES.StadiumStop, player)
	else
		local rig = rigOf(venue)
		local floor = if rig ~= nil then floorUnder(rig, player) else nil
		if floor == nil then
			ctx.notRun(CHECK.Arrive, "no show rig of venue " .. venue .. " on the server, or no floor under it")
			return false
		end
		PlayKitGo.to(floor.X, floor.Y, floor.Z, player)
	end
	local deadline = os.clock() + PlayKitGo.NAMES.StreamWaitS
	local reply, why = sampleOf(player, venue, 0)
	while (reply == nil or reply.found ~= true) and os.clock() < deadline do
		task.wait(Names.Timeout.Poll)
		reply, why = sampleOf(player, venue, 0)
	end
	if reply == nil or reply.found ~= true then
		ctx.notRun(CHECK.Arrive, tostring(if reply ~= nil then reply.why else why))
		return false
	end
	return true
end

local function config(): Instance
	return ReplicatedStorage:WaitForChild(SoundNames.Inst.SoundSync)
end

local function waitFor(cond: () -> boolean, seconds: number): boolean
	local deadline = os.clock() + seconds
	while not cond() do
		if os.clock() > deadline then
			return false
		end
		task.wait(Names.Timeout.Poll)
	end
	return true
end

-- the zone's track has begun to play: its start has passed on the server's clock
local function started(zone: string): boolean
	local music = MusicState.find(zone)
	local read = if music ~= nil then MusicState.read(music, Workspace:GetServerTimeNow(), nil) else nil
	return read ~= nil and read.seconds ~= nil and read.seconds >= 0
end

-- the venue's committed track playing in its zone and seeked to seekS; false (NOT RUN written) when it didn't
local function play(ctx: Ctx, venue: string, track: string, seekS: number): boolean
	local zone = Kit.ShowVenues[venue].Lists.Club
	local sync = config()
	local trackAttr = SoundNames.Prefix.Track .. zone
	if sync:GetAttribute(trackAttr) ~= track then
		local pickAttr = Kit.Sound.Staff.PickAttribute .. zone
		sync:SetAttribute(pickAttr, track)
		if not waitFor(function()
			return sync:GetAttribute(pickAttr) == nil
		end, Names.Timeout.Model) then
			ctx.notRun(CHECK.Music, string.format("the zone's pick of %s was not taken (no music Script hook)", track))
			return false
		end
		local loadS = Kit.Sound.Sync.loadTimeout + Kit.Sound.Sync.PressLead + NAMES.StartWaitS
		if not waitFor(function()
			return sync:GetAttribute(trackAttr) == track and started(zone)
		end, loadS) then
			ctx.notRun(CHECK.Music, string.format("%s did not start in zone %s in %ds", track, zone, loadS))
			return false
		end
	end
	local seekAttr = Kit.Sound.Staff.SeekAttribute .. zone
	sync:SetAttribute(seekAttr, seekS)
	if not waitFor(function()
		return sync:GetAttribute(seekAttr) == nil
	end, Names.Timeout.Model) then
		ctx.notRun(CHECK.Music, string.format("the zone's seek to %.3f s was not taken", seekS))
		return false
	end
	task.wait(Names.Timeout.Poll)
	return true
end

-- a reply's samples and census as the rules read them
local function samplesOf(reply: { [string]: any }): { Sample }
	return (reply.samples or {}) :: { Sample }
end

-- the case played and sampled for windowS seconds: its samples and census, or nil (NOT RUN written)
local function run(ctx: Ctx, venue: string, case: Case, track: string, windowS: number): Played?
	local player = playerOf()
	if not arrive(ctx, player, venue) or not play(ctx, venue, track, case.seekS) then
		return nil
	end
	local reply, why = sampleOf(player, venue, windowS)
	if reply == nil or reply.found ~= true then
		ctx.notRun(CHECK.Sample, tostring(if reply ~= nil then reply.why else why))
		return nil
	end
	local samples = samplesOf(reply)
	if #samples == 0 then
		ctx.notRun(
			CHECK.Sample,
			string.format(
				"no frame was sampled in %.1f s (%s frames had no music clock)",
				windowS,
				tostring(reply.unread)
			)
		)
		return nil
	end
	return {
		samples = samples,
		census = reply.census :: PlayKitRecipeCoordRules.Census,
		landingFolder = reply.landingFolder == true,
	}
end

-- the song seconds a case's pattern is read over: from its first beat to the sampling's end
local function windowOf(case: Case): (number, number, number)
	local to = math.min(case.endS, case.seekS + NAMES.MaxWindowS)
	return case.startS, to, to - case.seekS
end

-- the riser_burst case's windows: the seek to the end of the drop's first bar, and its sampling length
local function dropWindow(case: Case): (number, number)
	local to = (case.dropS :: number) + Kit.ClubLife.BarBeats * case.beatS
	return to, to - case.seekS
end

-- ---------------------------------------------------------------- the cases

local function runway(venue: string): (Ctx) -> ()
	return function(ctx)
		if not patternFlag(ctx) then
			return
		end
		local data = PlayKitRecipeCoordData.Venues[venue]
		local case = data.cases[CASE.Runway]
		local from, to, windowS = windowOf(case)
		local played = run(ctx, venue, case, data.track, windowS)
		if played == nil then
			return
		end
		local got, census = played.samples, played.census
		apply(ctx, CHECK.Pattern, Rules.pattern(got, { pattern = case.pattern, variant = case.variant }, from, to))
		apply(ctx, CHECK.HeadsLayRows, Rules.rises(got, census, FAMILY.Heads, from, to))
		apply(ctx, CHECK.LasersAfterRows, Rules.follows(got, census, FAMILY.Lasers, FAMILY.Heads, from, to))
	end
end

local function carousel(venue: string): (Ctx) -> ()
	return function(ctx)
		if not patternFlag(ctx) then
			return
		end
		local data = PlayKitRecipeCoordData.Venues[venue]
		local case = data.cases[CASE.Carousel]
		local from, to, windowS = windowOf(case)
		local played = run(ctx, venue, case, data.track, windowS)
		if played == nil then
			return
		end
		local got, census = played.samples, played.census
		apply(ctx, CHECK.Pattern, Rules.pattern(got, { pattern = case.pattern, variant = case.variant }, from, to))
		apply(ctx, CHECK.HeadsLead, Rules.litIn(got, census, FAMILY.Heads, from, to))
		apply(ctx, CHECK.FenceLit, Rules.litIn(got, census, FAMILY.Lasers, from, to))
		apply(ctx, CHECK.PointerWalks, Rules.moves(got, Rules.Signature.HeadPeaks, from, to))
	end
end

local function kickWave(venue: string): (Ctx) -> ()
	return function(ctx)
		if not patternFlag(ctx) then
			return
		end
		local data = PlayKitRecipeCoordData.Venues[venue]
		local case = data.cases[CASE.KickWave]
		local from, to, windowS = windowOf(case)
		local played = run(ctx, venue, case, data.track, windowS)
		if played == nil then
			return
		end
		local got, census = played.samples, played.census
		apply(ctx, CHECK.Pattern, Rules.pattern(got, { pattern = case.pattern, variant = case.variant }, from, to))
		apply(ctx, CHECK.LasersLit, Rules.litIn(got, census, FAMILY.Lasers, from, to))
		apply(ctx, CHECK.FiringTravels, Rules.moves(got, Rules.Signature.Lasers, from, to))
		apply(ctx, CHECK.AimsStill, Rules.aimsStill(got, from, to))
	end
end

-- the riser_burst case's judgements over its samples
local function riserBurst(ctx: Ctx, got: { Sample }, census: PlayKitRecipeCoordRules.Census, case: Case)
	local dropS = case.dropS :: number
	local to = dropWindow(case)
	apply(
		ctx,
		CHECK.Pattern,
		Rules.pattern(got, { pattern = case.pattern, thenPattern = case.thenPattern }, case.seekS, to)
	)
	apply(ctx, CHECK.StrobesLit, Rules.litIn(got, census, FAMILY.Strobes, case.seekS, dropS - case.beatS))
	apply(ctx, CHECK.BlackBeat, Rules.blackBeat(got, dropS - case.beatS, dropS))
	apply(ctx, CHECK.WhiteHit, Rules.whiteHit(got, census, dropS, dropS + case.beatS))
end

local function riserBurstCase(venue: string): (Ctx) -> ()
	return function(ctx)
		if not patternFlag(ctx) then
			return
		end
		local data = PlayKitRecipeCoordData.Venues[venue]
		local case = data.cases[CASE.RiserBurst]
		local _, windowS = dropWindow(case)
		local played = run(ctx, venue, case, data.track, windowS)
		if played ~= nil then
			riserBurst(ctx, played.samples, played.census, case)
		end
	end
end

local function canopy(venue: string): (Ctx) -> ()
	return function(ctx)
		if not patternFlag(ctx) then
			return
		end
		local data = PlayKitRecipeCoordData.Venues[venue]
		local case = data.cases[CASE.Canopy]
		local from, to, windowS = windowOf(case)
		local played = run(ctx, venue, case, data.track, windowS)
		if played == nil then
			return
		end
		local got, census = played.samples, played.census
		apply(ctx, CHECK.Pattern, Rules.pattern(got, { pattern = case.pattern, variant = case.variant }, from, to))
		apply(ctx, CHECK.SheetLit, Rules.litIn(got, census, FAMILY.Lasers, from, to))
		apply(ctx, CHECK.StrobesPop, Rules.moves(got, Rules.Signature.Strobes, from, to))
	end
end

-- REDUCE MOTION's setting name: Kit.House.ReduceMotion's player attribute without the settings' prefix
local function reduceSetting(): string?
	local prefix, attr = Kit.Settings.Client.Prefix, Kit.House.ReduceMotion
	return if string.sub(attr, 1, #prefix) == prefix then string.sub(attr, #prefix + 1) else nil
end

-- the client's value of a setting after asking the panel to make it value (nil: only read); nil and why when not asked
local function settingOn(player: Player, setting: string, value: boolean?): (any, string?)
	local reply, why = ask(player, { what = Names.Coord.Setting, name = setting, value = value })
	if reply == nil then
		return nil, why
	elseif reply.found ~= true then
		return nil, tostring(reply.why)
	elseif value ~= nil and reply.taken ~= true then
		return nil, "the settings panel refused the change (its values not yet arrived)"
	end
	return reply.value, nil
end

-- the setting made value through the panel and read back on the client within Names.Timeout.Model; nil, or why not
local function settingTo(player: Player, setting: string, value: boolean): string?
	local _, why = settingOn(player, setting, value)
	if why ~= nil then
		return why
	end
	local read: any = nil
	if
		waitFor(function()
			read, why = settingOn(player, setting, nil)
			return read == value
		end, Names.Timeout.Model)
	then
		return nil
	end
	return string.format("the client read %s, not %s (%s)", tostring(read), tostring(value), tostring(why))
end

local function reduceMotion(venue: string): (Ctx) -> ()
	return function(ctx)
		if not patternFlag(ctx) then
			return
		end
		local data = PlayKitRecipeCoordData.Venues[venue]
		local case = data.cases[CASE.RiserBurst]
		local player = playerOf()
		local setting = reduceSetting()
		if setting == nil then
			ctx.notRun(CHECK.NoFlashNoWhite, "Kit.House.ReduceMotion is not a setting's attribute (no settings prefix)")
			return
		end
		local before, readWhy = settingOn(player, setting, nil)
		if type(before) ~= "boolean" then
			ctx.notRun(CHECK.NoFlashNoWhite, "the client's REDUCE MOTION could not be read: " .. tostring(readWhy))
			return
		end
		local onWhy = settingTo(player, setting, true)
		if onWhy ~= nil then
			settingTo(player, setting, before)
			ctx.notRun(CHECK.NoFlashNoWhite, "REDUCE MOTION did not turn on in the client: " .. onWhy)
			return
		end
		local to, windowS = dropWindow(case)
		local played: Played? = nil
		local ok, err = pcall(function()
			played = run(ctx, venue, case, data.track, windowS)
		end)
		local backWhy = settingTo(player, setting, before)
		if not ok then
			error(err, 0)
		end
		if backWhy ~= nil then
			warn(qualified(NAMES.Recipe.ReduceMotion) .. ": REDUCE MOTION was not put back in the client: " .. backWhy)
		end
		if played ~= nil then
			apply(ctx, CHECK.NoFlashNoWhite, Rules.calm(played.samples, case.seekS, to))
		end
	end
end

local function landing(venue: string): (Ctx) -> ()
	return function(ctx)
		if not patternFlag(ctx) or not landingFlag(ctx) then
			return
		end
		local data = PlayKitRecipeCoordData.Venues[venue]
		local case = data.cases[CASE.Canopy]
		local from, to, windowS = windowOf(case)
		local played = run(ctx, venue, case, data.track, windowS)
		if played == nil then
			return
		end
		if not played.landingFolder then
			ctx.notRun(
				CHECK.Landing,
				"no landing light Folder of venue " .. venue .. " in the client's workspace (its rig made no light)"
			)
			return
		end
		apply(ctx, CHECK.Landing, Rules.landing(played.samples, played.census, Kit.ShowCoord.Landing.Budget, from, to))
	end
end

local function console(ctx: Ctx)
	local runFolder = PlayKitRun.get()
	local since = if runFolder ~= nil then PlayKitRun.openedAt(runFolder) else 0
	local server: { PlayKitRecipeCoordRules.ErrorEntry } = {}
	for _, e in PlayKitLog.read(since).errors do
		table.insert(server, { message = e.message, count = e.count })
	end
	apply(ctx, CHECK.Server, Rules.console(server, NAMES.Fragments))
	local reply, why = ask(playerOf(), { what = Names.Coord.Log })
	if reply == nil then
		ctx.notRun(CHECK.Client, tostring(why))
		return
	end
	apply(
		ctx,
		CHECK.Client,
		Rules.console((reply.errors or {}) :: { PlayKitRecipeCoordRules.ErrorEntry }, NAMES.Fragments)
	)
end

function PlayKitRecipesCoord.recipes(): { PlayKitRecipeCtx.Recipe }
	local out: { PlayKitRecipeCtx.Recipe } = {}
	local builders: { [string]: (venue: string) -> (Ctx) -> () } = {
		[CASE.Runway] = runway,
		[CASE.Carousel] = carousel,
		[CASE.KickWave] = kickWave,
		[CASE.RiserBurst] = riserBurstCase,
		[CASE.Canopy] = canopy,
		[NAMES.Recipe.ReduceMotion] = reduceMotion,
		[NAMES.Recipe.Landing] = landing,
	}
	local order = {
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
			table.insert(out, { name = recipeName(venue, case), run = builders[case](venue) })
		end
	end
	table.insert(out, { name = qualified(NAMES.Recipe.Console), run = console })
	return out
end

return table.freeze(PlayKitRecipesCoord)
