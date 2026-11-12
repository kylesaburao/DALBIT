--!strict
-- MixDecksEnv: the Roblox side of a venue's mixer server, the one place MixDecks touches the engine (docs/ops/rules.md "Compose":
-- thin runtime glue apart from the logic MixDecks tests offline). Not required by any offline test.
--   MixDecksEnv.remotes(request, rated) -> Remotes   creates, under the MixNames.Remote.Parent folder, the request and rated
--                                               RemoteEvents of those names (once, shared by every venue: Mix.server routes them)
--   MixDecksEnv.runtime(seams) -> Env<Player>   the Env MixDecks.new takes at runtime for one venue. seams: the house's playlists
--                                               seam (Playlists.hand and release, nil until it exists), nextTrack (the next
--                                               shuffle track's key), state (the venue's state Configuration's name, its
--                                               MixVenues names.state), analysis (the venue's beat analysis: HallTrackData or
--                                               Show/TrackData, read through MixBeat.track, cached per key), claim (the venue's
--                                               claim: Mix.server's counted DeckHooks.claimHall for every venue), remotes
--                                               (MixDecksEnv.remotes': the rating word goes to the DJ on rated) and connect (the
--                                               venue's share of the request remote: Mix.server's router hands it the requests of
--                                               the players it routes to the venue), and hype (the venue's MixVenues hype: a
--                                               CLEAN HYPEs through DeckHooks.hype, the line chip's deck zone's; false: a CLEAN
--                                               shakes no camera, by design, unwarned). It creates the state's Configuration under
--                                               ReplicatedStorage; distinct venue names keep venues from replacing each other's.
--                                               The clock is the server's, the ticker a task loop whose errors are warned and
--                                               never stop it. close() removes the state it made
--   MixDecksEnv.noClaim() -> () -> ()           a claim that holds nothing, for a venue the house's DJ chips don't play
-- Types: Seams, Remotes, Analysis. MixDecks' types are MixDecksTypes'.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MixBeat = require("../../ReplicatedStorage/DalbitMix/MixBeat")
local MixNames = require("../../ReplicatedStorage/DalbitMix/MixNames")
local DeckHooks = require("../DalbitWork/DeckHooks")
local Types = require("./MixDecksTypes")

-- a venue's beat analysis: HallTrackData's shape, which Show/TrackData shares (ShowTypes.TrackAnalysis by key)
export type Analysis = typeof(require(ReplicatedStorage.DalbitClub.HallTrackData))
export type Remotes = { request: RemoteEvent, rated: RemoteEvent }
type Handler = (player: Player, raw: unknown) -> ()
export type Seams = {
	playlists: Types.Playlists?,
	nextTrack: () -> string?,
	state: string,
	analysis: Analysis,
	claim: () -> () -> (),
	remotes: Remotes,
	connect: (handler: Handler) -> () -> (),
	hype: boolean,
}

local MODULE = "DalbitMix.MixDecksEnv: "

local MixDecksEnv = {}

-- a venue with no HYPE (MixVenues' hype false): a CLEAN there shakes no camera
local function noHype(_player: Player): boolean
	return false
end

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

local function trackReader(analyses: Analysis): (key: string) -> Types.TrackInfo?
	local cache: { [string]: Types.TrackInfo } = {}
	return function(key: string): Types.TrackInfo?
		local cached = cache[key]
		if cached ~= nil then
			return cached
		end
		local analysis = analyses[key]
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

function MixDecksEnv.remotes(request: string, rated: string): Remotes
	local folder = remoteFolder()
	return {
		request = fresh("RemoteEvent", request, folder) :: RemoteEvent,
		rated = fresh("RemoteEvent", rated, folder) :: RemoteEvent,
	}
end

function MixDecksEnv.noClaim(): () -> ()
	return function() end
end

function MixDecksEnv.runtime(seams: Seams): Types.Env<Player>
	local state = fresh("Configuration", seams.state, ReplicatedStorage)
	local ratedEvent = seams.remotes.rated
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
		unpublish = function(keys)
			for _, key in keys do
				state:SetAttribute(key, nil)
			end
		end,
		connect = seams.connect,
		tell = function(player: Player, deck: string, rating: string)
			if player.Parent == Players then
				ratedEvent:FireClient(player, deck, rating)
			end
		end,
		track = trackReader(seams.analysis),
		nextTrack = seams.nextTrack,
		playlists = seams.playlists,
		claimHall = seams.claim,
		hype = if seams.hype then DeckHooks.hype else noHype,
		warn = function(message: string)
			warn(message)
		end,
		close = function()
			state:Destroy()
		end,
	}
end

return table.freeze(MixDecksEnv)
