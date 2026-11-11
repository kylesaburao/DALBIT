--!strict
-- MixDecksEnv: the Roblox side of the hall mixer server, the one place MixDecks touches the engine (docs/ops/rules.md "Compose":
-- thin runtime glue apart from the logic MixDecks tests offline). Not required by any offline test.
--   MixDecksEnv.runtime(seams) -> Env<Player>   the Env MixDecks.new takes at runtime. seams: the house's playlists seam
--                                               (Playlists.hand and release, nil until it exists) and nextTrack (the next shuffle
--                                               track's key). It creates, under ReplicatedStorage, the state's Configuration
--                                               (MixNames.State.Name) and, under the MixNames.Remote.Parent folder, the request and
--                                               rated RemoteEvents; the clock is the server's, the ticker a task loop whose errors are
--                                               warned and never stop it, the hall tracks are HallTrackData read through MixBeat.track
--                                               (cached per key), the claim, JOB and HYPE are DeckHooks'. close() removes what it made
-- Types: Seams. MixDecks' types are MixDecksTypes'.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MixBeat = require("../../ReplicatedStorage/DalbitMix/MixBeat")
local MixNames = require("../../ReplicatedStorage/DalbitMix/MixNames")
local HallTrackData = require(ReplicatedStorage.DalbitClub.HallTrackData)
local DeckHooks = require("../DalbitWork/DeckHooks")
local Types = require("./MixDecksTypes")

export type Seams = { playlists: Types.Playlists?, nextTrack: () -> string? }

local MODULE = "DalbitMix.MixDecksEnv: "

local MixDecksEnv = {}

-- the instance named `name` under `parent`, a stale one of that name removed first (warned), the new one parented last
local function fresh(className: string, name: string, parent: Instance): Instance
	local stale = parent:FindFirstChild(name)
	if stale ~= nil then
		warn(MODULE .. name .. " already existed under " .. parent.Name .. "; replaced")
		stale:Destroy()
	end
	local created = Instance.new(className)
	created.Name = name
	created.Parent = parent
	return created
end

local function remoteFolder(): Instance
	local folder = ReplicatedStorage:FindFirstChild(MixNames.Remote.Parent)
	if folder == nil then
		warn(MODULE .. MixNames.Remote.Parent .. " is missing from ReplicatedStorage; created")
		local created = Instance.new("Folder")
		created.Name = MixNames.Remote.Parent
		created.Parent = ReplicatedStorage
		return created
	end
	return folder
end

local function trackReader(): (key: string) -> Types.TrackInfo?
	local cache: { [string]: Types.TrackInfo } = {}
	return function(key: string): Types.TrackInfo?
		local cached = cache[key]
		if cached ~= nil then
			return cached
		end
		local analysis = HallTrackData[key]
		if analysis == nil then
			return nil
		end
		local curves = analysis.curves
		local grid = { beats = analysis.beats, firstBeat = analysis.firstBeat, phrases = analysis.phrases }
		local track = MixBeat.track(grid, curves.rms, curves.bass, curves.mid, curves.high)
		local reason = MixBeat.check(track)
		if reason ~= nil then
			warn(MODULE .. "hall track " .. key .. " cannot be read: " .. reason)
			return nil
		end
		local info: Types.TrackInfo = { analysis = track, duration = analysis.duration }
		cache[key] = info
		return info
	end
end

local function ticker(seconds: number, fn: () -> ()): () -> ()
	local alive = true
	task.spawn(function()
		while alive do
			task.wait(seconds)
			if alive then
				local ok, err = pcall(function()
					fn()
				end)
				if not ok then
					warn(MODULE .. "a tick failed: " .. tostring(err))
				end
			end
		end
	end)
	return function()
		alive = false
	end
end

function MixDecksEnv.runtime(seams: Seams): Types.Env<Player>
	local state = fresh("Configuration", MixNames.State.Name, ReplicatedStorage)
	local folder = remoteFolder()
	local request = fresh("RemoteEvent", MixNames.Remote.Request, folder) :: RemoteEvent
	local ratedEvent = fresh("RemoteEvent", MixNames.Remote.Rated, folder) :: RemoteEvent
	return {
		now = function()
			return workspace:GetServerTimeNow()
		end,
		idOf = function(player: Player)
			return player.UserId
		end,
		every = ticker,
		publish = function(changed)
			for key, value in changed do
				state:SetAttribute(key, value)
			end
		end,
		connect = function(handler)
			local connection = request.OnServerEvent:Connect(handler)
			return function()
				connection:Disconnect()
			end
		end,
		tell = function(player: Player, deck: string, rating: string)
			if player.Parent == Players then
				ratedEvent:FireClient(player, deck, rating)
			end
		end,
		track = trackReader(),
		nextTrack = seams.nextTrack,
		playlists = seams.playlists,
		claimHall = DeckHooks.claimHall,
		job = DeckHooks.job,
		hype = DeckHooks.hype,
		warn = function(message: string)
			warn(message)
		end,
		close = function()
			state:Destroy()
			request:Destroy()
			ratedEvent:Destroy()
		end,
	}
end

return table.freeze(MixDecksEnv)
