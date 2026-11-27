--!strict
-- The Mixer play recipe's client half (brief 86 item 3, PlayKitRecipesSound). The Mixer's group faders are local
-- AudioFaders, made on each client (README section 29), so a recipe the server runs asks the client for them through
-- PlayKitRecipeClient's remote. Staged with the rest of the client (PlayKit.stageClient) and handed each Kind.Mixer request
-- by PlayKitRecipeClient; a request's `what` is PlayKitRecipeNames.Mixer's:
--   { what = Mixer.Hall, path, timeoutS?, volume? }   the AudioPlayer at `path` (names under Workspace, the server's own
--       player) and the Mixer's group faders its sound reaches: { found, why?, faders = { { group, volume } }, settled }.
--       A player seen and then gone (the tail, when it ends) is still found, with its last faders.
--       It waits up to timeoutS for the player to be here and a fader after it; with `volume` it waits for every fader to
--       show that volume (settled)
--   { what = Mixer.Make, timeoutS? }   makes the recipe's own untagged AudioPlayer, wired to an AudioEmitter under a part
--       (a local folder in Workspace), waits for the Mixer's fader after it: the reply as Hall's
--   { what = Mixer.Tag, timeoutS? }    adds the music tag (Kit.Sound.Sync.tag) to that player, as Playlists does after a
--       zone's player is built, and waits for the Mixer's fader in the music group (Kit.Settings.Client.MusicGroup): the reply
--       as Hall's, settled true when every fader is in it
--   { what = Mixer.Read, timeoutS?, volume? }   the recipe's own player's faders, as Hall's
--   { what = Mixer.Tail, timeoutS }    the crossfade's tail (MusicFade): the live local AudioPlayer in the Workspace carrying
--       Kit.Sound.Sync.tailTag, the mark MusicFade puts on it before it wires it (a tail that has ended is destroyed, so
--       none stale); waits up to timeoutS for one and for its faders all in the music group: the reply as Tag's
--   { what = Mixer.Clear }             destroys everything Make made: { found = true }
-- Nothing is replicated: the folder, the part and the audio are local to this client. Values: Kit.Sound.Sync.tag and tailTag,
-- Kit.Settings.Client.MusicGroup, SettingsNames.FaderPrefix. Test: none offline (Instances); proved by a Play run.
-- ModuleScript at ServerStorage.DalbitPlayKit.PlayKitRecipeMixerClient (staged to PlayerGui.DalbitPlayKitClient). Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeMixerClient.luau.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PlayKitRecipeNames = require("./PlayKitRecipeNames")

local Kit = require(ReplicatedStorage.DalbitShared.Kit)
local SettingsNames = require(ReplicatedStorage.DalbitPlayer.SettingsNames)

local Names = PlayKitRecipeNames
local Mixer = Names.Mixer
local CLASS = { Wire = "Wire", Fader = "AudioFader", Output = "AudioEmitter", Player = "AudioPlayer" }

type Reply = { [string]: any }

local NONE: { Instance } = table.freeze({})

local PlayKitRecipeMixerClient = {}

-- the recipe's own parts: the folder holding them and the player in it (nil until Make)
local made: { folder: Folder?, player: AudioPlayer? } = { folder = nil, player = nil }

-- The Mixer's group faders `player`'s sound reaches, each as { group, volume }: every Wire in the Workspace followed from
-- the player to what it feeds, the faders named FaderPrefix .. group among them.
local function fadersOf(player: Instance): { { group: string, volume: number } }
	local from: { [Instance]: { Instance } } = {}
	for _, d in Workspace:GetDescendants() do
		if d:IsA(CLASS.Wire) then
			local wire = d :: Wire
			local s, t = wire.SourceInstance :: Instance?, wire.TargetInstance :: Instance?
			if s ~= nil and t ~= nil then
				local list = from[s]
				if list == nil then
					list = {}
					from[s] = list
				end
				table.insert(list, t)
			end
		end
	end
	local out = {}
	local seen: { [Instance]: boolean } = { [player] = true }
	local queue: { Instance } = { player }
	local prefix = SettingsNames.FaderPrefix
	while #queue > 0 do
		local node = table.remove(queue) :: Instance
		local targets = from[node] or NONE
		for _, t in targets :: { Instance } do
			if not seen[t] then
				seen[t] = true
				if t:IsA(CLASS.Fader) and string.sub(t.Name, 1, #prefix) == prefix then
					table.insert(out, { group = string.sub(t.Name, #prefix + 1), volume = (t :: AudioFader).Volume })
				end
				table.insert(queue, t)
			end
		end
	end
	return out
end

-- waits up to timeoutS for `done` of the player's faders, then replies with what is there; a player seen and then gone
-- (a crossfade's tail destroyed when it ends) is still found, with the faders of the last look
local function watch(find: () -> Instance?, req: Reply, done: ({ { group: string, volume: number } }) -> boolean): Reply
	local timeoutS = if type(req.timeoutS) == "number" then req.timeoutS else Names.Timeout.Model
	local deadline = os.clock() + timeoutS
	local seen = false
	local faders: { { group: string, volume: number } } = {}
	local settled = false
	repeat
		local player = find()
		if player ~= nil then
			seen = true
			faders = fadersOf(player)
			settled = #faders > 0 and done(faders)
			if settled then
				break
			end
		elseif seen then
			break
		end
		task.wait(Names.Timeout.Settle)
	until os.clock() > deadline
	if not seen then
		return { found = false, why = "the player is not on this client", faders = {}, settled = false }
	end
	return { found = true, faders = faders, settled = settled }
end

-- the settle test for a request: with `volume`, every fader shows it; else any fader
local function volumeIs(req: Reply): ({ { group: string, volume: number } }) -> boolean
	return function(faders)
		if type(req.volume) ~= "number" then
			return true
		end
		for _, f in faders do
			if math.abs(f.volume - req.volume) > Names.Tolerance.Volume then
				return false
			end
		end
		return true
	end
end

local function hall(req: Reply): Reply
	local path = req.path
	if type(path) ~= "table" then
		return { found = false, why = "a hall request with no path", faders = {}, settled = false }
	end
	return watch(function(): Instance?
		local at: Instance? = Workspace
		for _, name in path do
			at = if at ~= nil then at:FindFirstChild(name) else nil
		end
		return if at ~= nil and at:IsA(CLASS.Player) then at else nil
	end, req, volumeIs(req))
end

local function make(req: Reply): Reply
	if made.folder ~= nil then
		made.folder:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = Mixer.Folder
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Parent = folder
	local emitter = Instance.new(CLASS.Output) :: AudioEmitter
	emitter.Parent = part
	local player = Instance.new(CLASS.Player) :: AudioPlayer
	player.Parent = folder
	local wire = Instance.new(CLASS.Wire) :: Wire
	wire.SourceInstance = player
	wire.TargetInstance = emitter
	wire.Parent = folder
	made.folder, made.player = folder, player
	folder.Parent = Workspace
	return watch(function(): Instance?
		return made.player
	end, req, volumeIs(req))
end

local function tag(req: Reply): Reply
	local player = made.player
	if player == nil then
		return { found = false, why = "no player made: ask Make first", faders = {}, settled = false }
	end
	CollectionService:AddTag(player, Kit.Sound.Sync.tag)
	local music = Kit.Settings.Client.MusicGroup
	return watch(
		function(): Instance?
			return made.player
		end,
		req,
		function(faders)
			for _, f in faders do
				if f.group ~= music then
					return false
				end
			end
			return true
		end
	)
end

local function read(req: Reply): Reply
	return watch(function(): Instance?
		return made.player
	end, req, volumeIs(req))
end

local function tail(req: Reply): Reply
	local music = Kit.Settings.Client.MusicGroup
	return watch(
		function(): Instance?
			for _, p in CollectionService:GetTagged(Kit.Sound.Sync.tailTag) do
				if p:IsA(CLASS.Player) and p:IsDescendantOf(Workspace) then
					return p
				end
			end
			return nil
		end,
		req,
		function(faders)
			for _, f in faders do
				if f.group ~= music then
					return false
				end
			end
			return true
		end
	)
end

local function clear(): Reply
	if made.folder ~= nil then
		made.folder:Destroy()
	end
	made.folder, made.player = nil, nil
	return { found = true }
end

-- the answer to a Kind.Mixer request (PlayKitRecipeClient's); what the request is for is its `what`
function PlayKitRecipeMixerClient.answer(req: Reply): Reply
	if req.what == Mixer.Hall then
		return hall(req)
	elseif req.what == Mixer.Make then
		return make(req)
	elseif req.what == Mixer.Tag then
		return tag(req)
	elseif req.what == Mixer.Read then
		return read(req)
	elseif req.what == Mixer.Tail then
		return tail(req)
	elseif req.what == Mixer.Clear then
		return clear()
	end
	return { found = false, why = "unknown mixer request " .. tostring(req.what) }
end

return table.freeze(PlayKitRecipeMixerClient)
