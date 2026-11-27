--!strict
-- The sound recipes of the PlayKit's play recipes (PlayKitRecipe; brief 86 item 3, README section 29): the Mixer's music
-- slider reaches every music player, whatever order its tag and the client's wiring arrive in. Registered by recipes(), under
-- the group PlayKitRecipeNames.Group.Sound ("sound"):
-- The place streams, so the hall's emitters are on the client only near the hall: the recipe first stands the player in front
-- of the DJ booth (PlayKitGo.to at Plan.DJ_FRONT on the main floor, Plan.Z_MAIN, carried through the Building frame by
-- BuildingFrame.toWorld; PlayKitGo waits for its stream request) and keeps the player there to the end; a teleport is not
-- undone, so PlayKit.close() leaves the player in the hall. The hall player's faders are then waited for on the client (the
-- Mixer wires the chain once its emitter is streamed in): none in that wait is NOT RUN ("the hall's emitter isn't streamed
-- in on the client"), never FAIL.
--   sound.mixer_music   in the Client data model, asked through PlayKitRecipeClient (Kind.Mixer, PlayKitRecipeMixerClient):
--                       hall_fader      the live hall player (the Building's zone folder Sound_ .. the hall zone, the player named
--                                       by that zone's playlist) feeds the Mixer's music group fader (it is music by the tag
--                                       or by the Playlists assets' Music asset group, Kit.Settings.Groups)
--                       untagged        a player the recipe makes on the client (untagged, wired to an emitter) gets a fader in
--                                       a group that is not music (NOT RUN when none appears in the wait)
--                       retagged        the music tag added to that player after the Mixer wired it moves its fader to music (the
--                                       probe has no asset, so this is the live proof of the late-tag path)
--                       slider_hall     the music slider set through the settings panel's test entry (the real path of a
--                       slider_test     player's change; the server never writes a client setting) reaches the hall player's
--                                       fader and the made player's, both at the volume the client reads back, a value no slider group read before; the setting is
--                                       put back after (NOT RUN when the panel's test entry or its values are not there)
--                       crossfade_tail  the hall zone's CROSSFADE set and its track seeked near its end through the music Script's
--                                       test hooks on SoundSync (Kit.Sound.Staff.FadeAttribute and SeekAttribute .. <zone>, never
--                                       a require of Playlists), so the zone changes track at its natural point; the crossfade's
--                                       tail (the local player MusicFade made, found by Kit.Sound.Sync.tailTag) feeds the music
--                                       group's fader, by its own tag or the asset group (FAIL for a tail outside the music group
--                                       or with no faders; NOT RUN when no crossfade starts in the wait, or a hook is not taken);
--                                       the zone's own crossfade is put back after (taken off when it had none)
-- Expected noise: the probe player carries the music tag, so MusicSync follows it and logs one client warning "...RecipeMixerProbe...
-- has no Zone; a hand-over to a player DJ won't stop it" (PlayKitNoise drops it as RecipeProbeNoZone).
-- The client's own player and part are destroyed at the end, error or not. Setup as PlayKitRecipe's header has it. Values:
-- MixConfig.Audio.HallZone, Plan.DJ_FRONT and Z_MAIN, Kit.Building, Kit.Sound (Playlists, Sync, Staff), Kit.Settings.Client (MusicGroup, Prefix), PlaceNames (Root, Building, SoundPrefix).
-- Test: none offline (a remote round trip); proved by a Play run. ModuleScript at ServerStorage.DalbitPlayKit.PlayKitRecipesSound.
-- Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesSound.luau.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local PlayKitGo = require("./PlayKitGo")
local PlayKitRecipeAsk = require("./PlayKitRecipeAsk")
local PlayKitRecipeCtx = require("./PlayKitRecipeCtx")
local PlayKitRecipeNames = require("./PlayKitRecipeNames")

local Kit = require(ReplicatedStorage.DalbitShared.Kit)
local MixConfig = require(ReplicatedStorage.DalbitMix.MixConfig)
local BuildingFrame = require(ServerStorage.DalbitBuild.BuildingFrame)
local PlaceNames = require(ServerStorage.DalbitBuild.PlaceNames)
local Plan = require(ServerStorage.DalbitBuild.Plan)
local SoundNames = require(ReplicatedStorage.DalbitSound.SoundNames)

local Names = PlayKitRecipeNames
local Mixer = Names.Mixer
local CLIENT = Kit.Settings.Client
-- the hall's music zone, the one the mix replaces (a Kit.Sound.Playlists key)
local ZONE = MixConfig.Audio.HallZone

type Ctx = PlayKitRecipeCtx.Ctx

local NAMES = table.freeze({
	Recipe = "mixer_music",
	Check = table.freeze({
		Hall = "hall_fader",
		Untagged = "untagged",
		Retagged = "retagged",
		SliderHall = "slider_hall",
		SliderTest = "slider_test",
		Crossfade = "crossfade_tail",
	}),
	-- the test volumes: the first, unless the setting already reads it, then the second
	Volumes = table.freeze({ 0.4, 0.7 }),
	-- how long a made player's wiring waits for the Mixer on the client
	WaitS = 6,
	-- how long the hall player's fader is waited for after the player is moved to the hall (the stream-in and the wiring)
	HallWaitS = 15,
	-- the crossfade case: the overlap the zone is set to, and the seconds before the track's end the seek leaves past the
	-- next track's load lead and the overlap (the next track is loaded and started on the zone's own schedule)
	CrossfadeS = 8,
	CrossMarginS = 4,
})
local CHECK = NAMES.Check

local PlayKitRecipesSound = {}

type Faders = { { group: string, volume: number } }

local function player(): Player
	return assert(Players:GetPlayers()[1], "PlayKitRecipesSound: no player in Play")
end

local function ask(request: { [string]: any }): ({ [string]: any }?, string?)
	return PlayKitRecipeAsk.ask(player(), request)
end

local function mixer(what: string, fields: { [string]: any }?): ({ [string]: any }?, string?)
	local request: { [string]: any } = { kind = Names.Kind.Mixer, what = what }
	if fields ~= nil then
		for k, v in fields do
			request[k] = v
		end
	end
	request.timeoutS = if request.timeoutS ~= nil then request.timeoutS else NAMES.WaitS
	return ask(request)
end

-- the groups of a reply's faders, for evidence
local function groupsOf(reply: { [string]: any }?): string
	local out = {}
	local faders: Faders = if reply ~= nil and reply.faders ~= nil then reply.faders else {}
	for _, f in faders do
		table.insert(out, string.format("%s %.2f", f.group, f.volume))
	end
	return if #out > 0 then table.concat(out, ", ") else "no fader"
end

-- the live hall player's path under the Workspace, from the server's own copy of the Building
local function hallPath(): { string }?
	local root = Workspace:FindFirstChild(PlaceNames.Root)
	local building = if root ~= nil then root:FindFirstChild(PlaceNames.Building) else nil
	local zone = if building ~= nil then building:FindFirstChild(PlaceNames.SoundPrefix .. ZONE, true) else nil
	local found = if zone ~= nil then zone:FindFirstChild(Kit.Sound.Playlists[ZONE][1], true) else nil
	if found == nil or not found:IsA("AudioPlayer") then
		return nil
	end
	local path = {}
	local at: Instance? = found
	while at ~= nil and at ~= Workspace do
		table.insert(path, 1, at.Name)
		at = at.Parent
	end
	return path
end

-- a player setting through the settings panel's test entry: its value read back on the client, or nil and why
local function setting(name: string, value: number?): (number?, string?)
	local reply, why = ask({ kind = Names.Kind.Coord, what = Names.Coord.Setting, name = name, value = value })
	if reply == nil then
		return nil, why
	elseif reply.found ~= true then
		return nil, tostring(reply.why)
	elseif value ~= nil and reply.taken ~= true then
		return nil, "the settings panel refused the change (its values not yet arrived)"
	end
	return reply.value, nil
end

local function slider(ctx: Ctx, path: { string }?, hasTest: boolean)
	local name = CLIENT.MusicGroup
	local original, why = setting(name, nil)
	if type(original) ~= "number" then
		ctx.notRun(CHECK.SliderHall, "the music setting is not readable on the client: " .. tostring(why))
		return
	end
	-- a test value no slider group reads now, so a change shows in the music faders alone
	local current: { number } = { original }
	for _, group in Kit.Settings.Sliders do
		local value = if group == name then nil else setting(group, nil)
		if value ~= nil then
			table.insert(current, value)
		end
	end
	local want = NAMES.Volumes[#NAMES.Volumes]
	for _, candidate in NAMES.Volumes do
		local free = true
		for _, value in current do
			free = free and math.abs(value - candidate) > Names.Tolerance.Volume
		end
		if free then
			want = candidate
			break
		end
	end
	local set, setWhy = setting(name, want)
	-- the change was sent: the setting is put back whether or not its reply came
	if set == nil then
		local _, putWhy = setting(name, original)
		local note = if putWhy == nil then "" else "; the setting was not put back: " .. putWhy
		ctx.notRun(CHECK.SliderHall, tostring(setWhy) .. note)
		return
	end
	local hall = if path ~= nil then mixer(Mixer.Hall, { path = path, volume = set }) else nil
	local noFader = hall ~= nil and hall.found == true and #(hall.faders :: Faders) == 0
	local test = if hasTest then mixer(Mixer.Read, { volume = set }) else nil
	local _, restoreWhy = setting(name, original)
	local restored = if restoreWhy == nil then "" else "; the setting was not put back: " .. restoreWhy
	if hall == nil or noFader then
		ctx.notRun(CHECK.SliderHall, "no hall player fader to read" .. restored)
	else
		ctx.check(
			CHECK.SliderHall,
			hall.settled == true,
			string.format("slider set to %.2f: the hall player's faders %s%s", set, groupsOf(hall), restored)
		)
	end
	if not hasTest then
		ctx.notRun(CHECK.SliderTest, "the made player had no fader to read")
	elseif test == nil then
		ctx.notRun(CHECK.SliderTest, "no reply for the made player" .. restored)
	else
		ctx.check(
			CHECK.SliderTest,
			test.settled == true,
			string.format("slider set to %.2f: the made player's faders %s", set, groupsOf(test))
		)
	end
end

-- sets a zone hook on SoundSync (Kit.Sound.Staff) and waits for the music Script to take it (it clears the attribute)
local function hook(prefix: string, value: number): boolean
	local sync = ReplicatedStorage:WaitForChild(SoundNames.Inst.SoundSync)
	local attr = prefix .. ZONE
	sync:SetAttribute(attr, value)
	local deadline = os.clock() + Names.Timeout.Model
	while sync:GetAttribute(attr) ~= nil and os.clock() < deadline do
		task.wait(Names.Timeout.Poll)
	end
	local taken = sync:GetAttribute(attr) == nil
	sync:SetAttribute(attr, nil) -- a hook nobody took is not left set
	return taken
end

-- The zone's crossfade, through the hooks of the music Script: CROSSFADE set, the playing track seeked to where its end is
-- the load lead, the overlap and a margin away, so the next track starts at the track's natural end less the overlap and
-- every client lays the old track's tail under it (MusicFade); the tail the client holds then feeds the music group's fader
local function crossfade(ctx: Ctx)
	local staff = Kit.Sound.Staff
	local leadS = Kit.Sound.Sync.lead + NAMES.CrossfadeS + NAMES.CrossMarginS
	-- the zone's own crossfade (SoundSync's Crossfade_<zone>, absent when none), put back after
	local sync = ReplicatedStorage:WaitForChild(SoundNames.Inst.SoundSync)
	local before = sync:GetAttribute(SoundNames.Prefix.Crossfade .. ZONE)
	if not hook(staff.FadeAttribute, NAMES.CrossfadeS) then
		ctx.notRun(CHECK.Crossfade, "the zone's crossfade hook was not taken (no music Script hook)")
		return
	end
	local ok, err = pcall(function()
		if not hook(staff.SeekAttribute, -leadS) then
			ctx.notRun(CHECK.Crossfade, "the zone's seek hook was not taken (no music Script hook)")
		else
			local waitS = leadS + Kit.Sound.Sync.loadTimeout
			local tail = mixer(Mixer.Tail, { timeoutS = waitS })
			if tail == nil or tail.found ~= true then
				ctx.notRun(CHECK.Crossfade, string.format("no crossfade tail on the client in %ds", waitS))
			else
				ctx.check(
					CHECK.Crossfade,
					tail.settled == true,
					"the crossfade tail's faders (music by its tag or the Music asset group): " .. groupsOf(tail)
				)
			end
		end
	end)
	hook(staff.FadeAttribute, if type(before) == "number" then before else 0)
	if not ok then
		error(err, 0)
	end
end

-- stands the player in front of the DJ booth (PlayKitGo's own teleport, which waits for the stream request), so the hall's
-- emitters are on the client
local function goToHall()
	local at = BuildingFrame.toWorld(Kit.Building, Plan.DJ_FRONT[1], Plan.DJ_FRONT[2], Plan.Z_MAIN)
	PlayKitGo.to(at.X, at.Y, at.Z, player())
end

local function run(ctx: Ctx)
	local path = hallPath()
	local music = CLIENT.MusicGroup
	local hasTest = false
	local ok, err = pcall(function()
		if path == nil then
			ctx.notRun(CHECK.Hall, "no live hall player under the Building's " .. PlaceNames.SoundPrefix .. ZONE)
		else
			goToHall()
			local hall = mixer(Mixer.Hall, { path = path, timeoutS = NAMES.HallWaitS })
			local all = hall ~= nil and hall.found == true and #(hall.faders :: Faders) > 0
			if hall == nil or hall.found ~= true then
				ctx.notRun(CHECK.Hall, "the hall player is not on the client: " .. tostring(hall and hall.why))
			elseif not all then
				ctx.notRun(CHECK.Hall, "the hall's emitter isn't streamed in on the client")
			else
				local only = all
				for _, f in hall.faders :: Faders do
					only = only and f.group == music
				end
				ctx.check(
					CHECK.Hall,
					only,
					"the hall player's faders (music by its tag or the Music asset group): " .. groupsOf(hall)
				)
			end
		end
		local made = mixer(Mixer.Make)
		if made == nil or made.found ~= true or #(made.faders :: Faders) == 0 then
			ctx.notRun(CHECK.Untagged, "no Mixer fader after the made player's wire: " .. groupsOf(made))
		else
			hasTest = true
			local inMusic = false
			for _, f in made.faders :: Faders do
				inMusic = inMusic or f.group == music
			end
			ctx.check(CHECK.Untagged, not inMusic, "wired before the tag: " .. groupsOf(made))
			local tagged = mixer(Mixer.Tag)
			ctx.check(
				CHECK.Retagged,
				tagged ~= nil and tagged.settled == true,
				"after the music tag: " .. groupsOf(tagged)
			)
		end
		slider(ctx, path, hasTest)
		crossfade(ctx)
	end)
	mixer(Mixer.Clear)
	if not ok then
		error(err, 0)
	end
end

function PlayKitRecipesSound.recipes(): { PlayKitRecipeCtx.Recipe }
	return { { name = Names.Group.Sound .. Names.GroupSep .. NAMES.Recipe, run = run } }
end

return table.freeze(PlayKitRecipesSound)
