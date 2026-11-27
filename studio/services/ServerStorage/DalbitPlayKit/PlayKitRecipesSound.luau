--!strict
-- The sound recipes of the PlayKit's play recipes (PlayKitRecipe; brief 86 item 3, README section 29): the Mixer's music
-- slider reaches every music player, whatever order its tag and the client's wiring arrive in. Registered by recipes(), under
-- the group PlayKitRecipeNames.Group.Sound ("sound"):
--   sound.mixer_music   in the Client data model, asked through PlayKitRecipeClient (Kind.Mixer, PlayKitRecipeMixerClient):
--                       hall_fader      the live hall player (the Building's zone folder Sound_ .. the Dj zone, the player named
--                                       by that zone's playlist) feeds the Mixer's music group fader
--                       untagged        a player the recipe makes on the client (untagged, wired to an emitter) gets a fader in
--                                       a group that is not music (NOT RUN when none appears in the wait)
--                       retagged        the music tag added to that player after the Mixer wired it moves its fader to music
--                       slider_hall     the music slider set through the settings panel's test entry (the real path of a
--                       slider_test     player's change; the server never writes a client setting) reaches the hall player's
--                                       fader and the made player's, both at the volume the client reads back; the setting is
--                                       put back after (NOT RUN when the panel's test entry or its values are not there)
-- The client's own player and part are destroyed at the end, error or not. Setup as PlayKitRecipe's header has it. Values:
-- Kit.Sound (Playlists, Sync), Kit.Settings.Client (MusicGroup, Prefix), PlaceNames (Root, Building, SoundPrefix).
-- Test: none offline (a remote round trip); proved by a Play run. ModuleScript at ServerStorage.DalbitPlayKit.PlayKitRecipesSound.
-- Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesSound.luau.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local PlayKitRecipeAsk = require("./PlayKitRecipeAsk")
local PlayKitRecipeCtx = require("./PlayKitRecipeCtx")
local PlayKitRecipeNames = require("./PlayKitRecipeNames")

local Kit = require(ReplicatedStorage.DalbitShared.Kit)
local PlaceNames = require(ServerStorage.DalbitBuild.PlaceNames)

local Names = PlayKitRecipeNames
local Mixer = Names.Mixer
local CLIENT = Kit.Settings.Client
local ZONE = "Dj"

type Ctx = PlayKitRecipeCtx.Ctx

local NAMES = table.freeze({
	Recipe = "mixer_music",
	Check = table.freeze({
		Hall = "hall_fader",
		Untagged = "untagged",
		Retagged = "retagged",
		SliderHall = "slider_hall",
		SliderTest = "slider_test",
	}),
	-- the test volumes: the first, unless the setting already reads it, then the second
	Volumes = table.freeze({ 0.4, 0.7 }),
	-- how long a made player's wiring waits for the Mixer on the client
	WaitS = 6,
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
	local want = NAMES.Volumes[1]
	if math.abs(original - want) <= Names.Tolerance.Volume then
		want = NAMES.Volumes[2]
	end
	local set, setWhy = setting(name, want)
	if set == nil then
		ctx.notRun(CHECK.SliderHall, tostring(setWhy))
		return
	end
	local hall = if path ~= nil then mixer(Mixer.Hall, { path = path, volume = set }) else nil
	local test = if hasTest then mixer(Mixer.Read, { volume = set }) else nil
	local _, restoreWhy = setting(name, original)
	local restored = if restoreWhy == nil then "" else "; the setting was not put back: " .. restoreWhy
	if hall == nil then
		ctx.notRun(CHECK.SliderHall, "no hall player to read" .. restored)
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

local function run(ctx: Ctx)
	local path = hallPath()
	local music = CLIENT.MusicGroup
	local hasTest = false
	local ok, err = pcall(function()
		if path == nil then
			ctx.notRun(CHECK.Hall, "no live hall player under the Building's " .. PlaceNames.SoundPrefix .. ZONE)
		else
			local hall = mixer(Mixer.Hall, { path = path })
			local all = hall ~= nil and hall.found == true and #(hall.faders :: Faders) > 0
			if hall == nil or hall.found ~= true then
				ctx.notRun(CHECK.Hall, "the hall player is not on the client: " .. tostring(hall and hall.why))
			else
				local only = all
				for _, f in hall.faders :: Faders do
					only = only and f.group == music
				end
				ctx.check(CHECK.Hall, only, "the hall player's faders: " .. groupsOf(hall))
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
