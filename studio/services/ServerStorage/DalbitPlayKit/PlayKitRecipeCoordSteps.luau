--!strict
-- The coordinated-firing play recipes' shared steps (brief 85, PlayKitRecipesCoord's cases): each step's owner and path as
-- docs/BUILDER.md "Play recipes follow the architecture" has it. Server only, Play only.
--   Steps.qualified(name) -> string, Steps.recipeName(venue, case) -> string   the recipes' registered names
--   Steps.apply(ctx, check, verdict, samples?)   writes a Verdict as the ctx's check; with samples the evidence ends with
--       the client's REDUCE MOTION setting as the samples read it (each value seen, and the first second of each)
--   Steps.patternFlag(ctx), Steps.landingFlag(ctx) -> boolean   the Kit flag the recipe needs is on, else NOT RUN naming it
--   Steps.playerOf() -> Player
--   Steps.ask(player, request) -> (reply?, why?)   a Kind.Coord request through PlayKitRecipeAsk
--   Steps.sample(player, venue, durationS) -> (reply?, why?)   the client's Coord.Sample of the venue's rig
--   Steps.arrive(ctx, player, venue) -> boolean   the player's character (PlayKitGo, the PlayKit's move; not undone) to the
--       floor under the venue's live rig (the tagged rig under Workspace) or the stadium's stop, and the rig in the
--       client's world; false with NOT RUN written
--   Steps.play(ctx, venue, track, seekS) -> boolean   the zone's music, through the music Script's test hooks on SoundSync
--       (Kit.Sound.Staff.PickAttribute and SeekAttribute .. <zone>), never a require of Playlists: the track playing and
--       seeked to seekS; false with NOT RUN written
--   Steps.run(ctx, venue, track, seekS, untilS) -> Played?   arrive, play, then sample until the song reaches untilS
--       (untilS - seekS seconds); nil with NOT RUN written
--   Steps.settingOn(player, setting, value?) -> (value, why?) and Steps.settingTo(player, setting, value) -> why?   the
--       settings panel's own change through its test entry (Coord.Setting), read back on the client
--   Steps.reduceSetting() -> string?   REDUCE MOTION's setting name: Kit.House.ReduceMotion without the settings' prefix
-- Values: Kit.ShowVenues, Kit.ShowCoord (Pattern.Enabled, Landing.Enabled), Kit.Sound (Sync, Staff), Kit.Settings,
-- Kit.House.ReduceMotion. Test: the judgements are the PlayKitRecipeCoord* modules' tests; these steps are proved by a
-- Play run. ModuleScript at ServerStorage.DalbitPlayKit.PlayKitRecipeCoordSteps. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordSteps.luau.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PlayKitGo = require("./PlayKitGo")
local PlayKitRecipeAsk = require("./PlayKitRecipeAsk")
local PlayKitRecipeCoordRules = require("./PlayKitRecipeCoordRules")
local PlayKitRecipeCtx = require("./PlayKitRecipeCtx")
local PlayKitRecipeNames = require("./PlayKitRecipeNames")

local Kit = require(ReplicatedStorage.DalbitShared.Kit)
local MusicState = require(ReplicatedStorage.DalbitSound.MusicState)
local SoundNames = require(ReplicatedStorage.DalbitSound.SoundNames)
local VenueNames = require(ReplicatedStorage.DalbitClub.VenueNames)

type Ctx = PlayKitRecipeCtx.Ctx
type Sample = PlayKitRecipeCoordRules.Sample
type Verdict = PlayKitRecipeCoordRules.Verdict
-- a case played: the samples the client took, the census of fixtures it found, whether the venue's landing light Folder
-- was in the client's workspace at the end, and the window sampled
export type Played = {
	samples: { Sample },
	census: PlayKitRecipeCoordRules.Census,
	landingFolder: boolean,
	fromS: number,
	toS: number,
}

local Names = PlayKitRecipeNames
local Rules = PlayKitRecipeCoordRules

local NAMES = table.freeze({
	Join = "_",
	StadiumStop = "Hanmadang_FLOOR",
	StartWaitS = 3, -- seconds past the track's load the pick waits for the track to start
	Check = table.freeze({ Flags = "flags", Arrive = "arrive", Music = "music", Sample = "samples" }),
})
local CHECK = NAMES.Check

local Steps = {}
Steps.Check = CHECK

function Steps.qualified(name: string): string
	return Names.Group.Coord .. Names.GroupSep .. name
end

function Steps.recipeName(venue: string, case: string): string
	return Steps.qualified(venue .. NAMES.Join .. case)
end

-- the REDUCE MOTION values the samples read, each with its first second
local function reduceText(samples: { Sample }): string
	local seen: { string } = {}
	local last: boolean? = nil
	for i, s in samples do
		if i == 1 or s.reduce ~= last then
			table.insert(seen, string.format("%s from %.3f s", tostring(s.reduce), s.t))
			last = s.reduce
		end
	end
	return "client REDUCE MOTION " .. (if #seen > 0 then table.concat(seen, ", ") else "unread")
end

function Steps.apply(ctx: Ctx, check: string, verdict: Verdict, samples: { Sample }?)
	local evidence = verdict.evidence
	if samples ~= nil then
		evidence ..= "; " .. reduceText(samples)
	end
	if verdict.status == Rules.Status.Pass then
		ctx.check(check, true, evidence)
	elseif verdict.status == Rules.Status.Fail then
		ctx.check(check, false, evidence)
	else
		ctx.notRun(check, evidence)
	end
end

local function flagOn(ctx: Ctx, on: boolean, flag: string): boolean
	if not on then
		ctx.notRun(CHECK.Flags, flag .. " is false: the Play's served commit turns it on")
	end
	return on
end

function Steps.patternFlag(ctx: Ctx): boolean
	return flagOn(ctx, Kit.ShowCoord.Pattern.Enabled, "Kit.ShowCoord.Pattern.Enabled")
end

function Steps.landingFlag(ctx: Ctx): boolean
	return flagOn(ctx, Kit.ShowCoord.Landing.Enabled, "Kit.ShowCoord.Landing.Enabled")
end

function Steps.playerOf(): Player
	return assert(Players:GetPlayers()[1], "PlayKitRecipeCoordSteps: no player in Play")
end

-- the venue's rig on the server: its tagged model in the Workspace (a stored copy is never chosen)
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

function Steps.ask(player: Player, request: { [string]: any }): ({ [string]: any }?, string?)
	request.kind = Names.Kind.Coord
	return PlayKitRecipeAsk.ask(player, request)
end

function Steps.sample(player: Player, venue: string, durationS: number): ({ [string]: any }?, string?)
	return Steps.ask(player, {
		what = Names.Coord.Sample,
		venue = venue,
		zone = Kit.ShowVenues[venue].Lists.Club,
		durationS = durationS,
		timeoutS = durationS,
	})
end

function Steps.arrive(ctx: Ctx, player: Player, venue: string): boolean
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
	local reply, why = Steps.sample(player, venue, 0)
	while (reply == nil or reply.found ~= true) and os.clock() < deadline do
		task.wait(Names.Timeout.Poll)
		reply, why = Steps.sample(player, venue, 0)
	end
	if reply == nil or reply.found ~= true then
		ctx.notRun(CHECK.Arrive, tostring(if reply ~= nil then reply.why else why))
		return false
	end
	return true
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

function Steps.play(ctx: Ctx, venue: string, track: string, seekS: number): boolean
	local zone = Kit.ShowVenues[venue].Lists.Club
	local sync = ReplicatedStorage:WaitForChild(SoundNames.Inst.SoundSync)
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

function Steps.run(ctx: Ctx, venue: string, track: string, seekS: number, untilS: number): Played?
	local player = Steps.playerOf()
	if not Steps.arrive(ctx, player, venue) or not Steps.play(ctx, venue, track, seekS) then
		return nil
	end
	local windowS = untilS - seekS
	local reply, why = Steps.sample(player, venue, windowS)
	if reply == nil or reply.found ~= true then
		ctx.notRun(CHECK.Sample, tostring(if reply ~= nil then reply.why else why))
		return nil
	end
	local samples = (reply.samples or {}) :: { Sample }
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
		fromS = seekS,
		toS = untilS,
	}
end

function Steps.reduceSetting(): string?
	local prefix, attr = Kit.Settings.Client.Prefix, Kit.House.ReduceMotion
	return if string.sub(attr, 1, #prefix) == prefix then string.sub(attr, #prefix + 1) else nil
end

function Steps.settingOn(player: Player, setting: string, value: boolean?): (any, string?)
	local reply, why = Steps.ask(player, { what = Names.Coord.Setting, name = setting, value = value })
	if reply == nil then
		return nil, why
	elseif reply.found ~= true then
		return nil, tostring(reply.why)
	elseif value ~= nil and reply.taken ~= true then
		return nil, "the settings panel refused the change (its values not yet arrived)"
	end
	return reply.value, nil
end

function Steps.settingTo(player: Player, setting: string, value: boolean): string?
	local _, why = Steps.settingOn(player, setting, value)
	if why ~= nil then
		return why
	end
	local read: any = nil
	if
		waitFor(function()
			read, why = Steps.settingOn(player, setting, nil)
			return read == value
		end, Names.Timeout.Model)
	then
		return nil
	end
	return string.format("the client read %s, not %s (%s)", tostring(read), tostring(value), tostring(why))
end

return table.freeze(Steps)
