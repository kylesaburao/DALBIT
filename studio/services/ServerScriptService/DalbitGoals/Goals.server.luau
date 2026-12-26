--!strict
-- The retention runtime's wiring (brief 61 item 45; docs/detail-notes/61/strategy.md "The first session" and "Return
-- loops"): FIRST NIGHT, TONIGHT, THIS WEEK, NIGHTS OUT and the photocard sets, and WITH FRIENDS. The logic is GoalsRun (and
-- GoalsSignals, GoalsContext, GoalsFriends, GoalsText, GoalsRequests); this script connects it to ProfileApi's signals,
-- finds the table's players (DalbitFood's Setting) and the friendship answers (DalbitNpcs' FriendCache around
-- Player.IsFriendsWithAsync), and publishes.
-- Publishes: ReplicatedStorage.DalbitGoals.View (RemoteEvent, each player's GoalsText.payload, to that player only), the
-- Player attributes GoalsWork (the open TONIGHT work goal's words and count, "" with none; the WORK client reads it) and
-- GoalsWorkId (that goal's id, the GoalsConfig key, nil with none; set and cleared with GoalsWork) and takes
-- ReplicatedStorage.DalbitGoals.Request (RemoteEvent, (action, slot?, day?): SWAP a TONIGHT slot, HIDE the FIRST NIGHT pill;
-- GoalsRequests admits it, one per GoalsConfig.Request.Gap a player and action). Names: GoalsNames.
-- Expects of ProfileApi (mb1's): the signals granted, fed, stat and purchased, and the functions GoalsTypes.Api names. A player's
-- goals load on the first authoritative read or save. Earlier signals wait in GoalsRun.
-- DANCE IN ECLIPSE: GoalsDanceWatch (the character's Dancing attribute, SoundSync's ECLIPSE track, and each Enter or Visit
-- grant's area) makes the Song events; ProfileApi grants nothing for it.
-- ProfileApi's Order grant (fired from DalbitFood's OrderPlaced) becomes an Order event through GoalsSignals.eventOfGrant,
-- and DalbitMix's SetRated (a set rated GOOD or better) a Set event.
-- Connections: every one is held in `scope`, cleaned when the script is destroyed; a leaving player's state, limiter record
-- and friend pairs are dropped on PlayerRemoving.
-- Script (RunContext Legacy) at ServerScriptService.DalbitGoals.Goals. Mirror of
-- studio/services/ServerScriptService/DalbitGoals/Goals.server.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local GoalsContext = require("./GoalsContext")
local GoalsDanceWatch = require("./GoalsDanceWatch")
local GoalsFriends = require("./GoalsFriends")
local GoalsRequests = require("./GoalsRequests")
local GoalsRun = require("./GoalsRun")
local GoalsTypes = require("./GoalsTypes")

-- the other systems' modules' types from their static paths (a type only, never run); the requires below find them by name
type NamesT = typeof(require(ReplicatedStorage.DalbitGoals.GoalsNames))
type GoalRulesT = typeof(require(ReplicatedStorage.DalbitGoals.GoalRules))
type FirstNightT = typeof(require(ReplicatedStorage.DalbitGoals.FirstNightRules))
type MilestoneT = typeof(require(ReplicatedStorage.DalbitGoals.MilestoneRules))
type FlightT = typeof(require(ReplicatedStorage.DalbitGoals.FlightRules))
type ConfigT = typeof(require(ReplicatedStorage.DalbitGoals.GoalsConfig))
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type LimiterT = typeof(require(ReplicatedStorage.DalbitShared.Limiter))
type SayOnceT = typeof(require(ReplicatedStorage.DalbitShared.SayOnce))
type ScopeT = typeof(require(ReplicatedStorage.DalbitShared.Scope))
type ProfileApiT = typeof(require(ServerScriptService.DalbitProfile.ProfileApi))
type SettingT = typeof(require(ServerScriptService.DalbitFood.Setting))
type FriendCacheT = typeof(require(ServerScriptService.DalbitNpcs.FriendCache))
type SoundNamesT = typeof(require(ReplicatedStorage.DalbitSound.SoundNames))
type EmoteNamesT = typeof(require(ReplicatedStorage.DalbitPlayer.EmoteNames))
type MixNamesT = typeof(require(ReplicatedStorage.DalbitMix.MixNames))
type MixLineNamesT = typeof(require(ReplicatedStorage.DalbitMix.MixLineNames))

-- the one place this script names where its own names live, before it can read them
local OWN = table.freeze({ Folder = "DalbitGoals", Names = "GoalsNames" })

local goalsFolder = ReplicatedStorage:WaitForChild(OWN.Folder)
local N = require(goalsFolder:WaitForChild(OWN.Names)) :: NamesT
local M = N.Module
local rules: GoalsTypes.Rules = {
	GoalRules = require(goalsFolder:WaitForChild(M.GoalRules)) :: GoalRulesT,
	FirstNightRules = require(goalsFolder:WaitForChild(M.FirstNightRules)) :: FirstNightT,
	MilestoneRules = require(goalsFolder:WaitForChild(M.MilestoneRules)) :: MilestoneT,
	FlightRules = require(goalsFolder:WaitForChild(M.FlightRules)) :: FlightT,
	Config = require(goalsFolder:WaitForChild(M.GoalsConfig)) :: ConfigT,
	Names = N,
}

local shared = ReplicatedStorage:WaitForChild(M.Shared)
local P = require(shared:WaitForChild(M.PlaceNames)) :: PlaceNamesT
local Kit = require(shared:WaitForChild(P.Kit)) :: KitT
local Limiter = require(shared:WaitForChild(M.Limiter)) :: LimiterT
local SayOnce = require(shared:WaitForChild(M.SayOnce)) :: SayOnceT
local Scope = require(shared:WaitForChild(M.Scope)) :: ScopeT
local ProfileApi = require(ServerScriptService:WaitForChild(M.Profile):WaitForChild(M.ProfileApi)) :: ProfileApiT
local Setting = require(ServerScriptService:WaitForChild(M.Food):WaitForChild(M.Setting)) :: SettingT
local FriendCache = require(ServerScriptService:WaitForChild(M.Npcs):WaitForChild(M.FriendCache)) :: FriendCacheT

local say = SayOnce.new(warn)
local scope = Scope.new()

-- ---------------------------------------------------------------- the remotes
local function fresh(name: string): RemoteEvent
	local old = goalsFolder:FindFirstChild(name)
	if old ~= nil then
		old:Destroy()
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = goalsFolder
	return remote
end
local viewRemote = fresh(N.Remote.View)
local requestRemote = fresh(N.Remote.Request)
scope:add(viewRemote)
scope:add(requestRemote)

-- ---------------------------------------------------------------- the run's seams
local friendsCache = FriendCache.new()

local isFriend = GoalsFriends.checker(friendsCache, FriendCache, {
	ask = function(a: Player, b: Player): boolean
		return a:IsFriendsWithAsync(b.UserId)
	end,
	idOf = function(player: Player): number
		return player.UserId
	end,
	now = os.clock,
	retry = Kit.Party.FriendRetry,
})

local function playersAt(tableKey: string): { Player }
	local here: { Player } = {}
	for _, player in Players:GetPlayers() do
		if (Setting.placeOf(player)) == tableKey then
			table.insert(here, player)
		end
	end
	return here
end

local run = GoalsRun.new(rules, {
	api = {
		Kind = ProfileApi.Kind,
		goal = ProfileApi.goal,
		grantFixed = ProfileApi.grantFixed,
		grantPlay = ProfileApi.grantPlay,
		section = ProfileApi.section,
		setSection = function(player, name, data)
			ProfileApi.setSection(player, name, data)
		end,
		read = ProfileApi.read,
	},
	now = function()
		return workspace:GetServerTimeNow()
	end,
	daySeconds = Kit.Profile.DaySeconds,
	sets = GoalsContext.sets(rules, Kit.Celeb),
	flightStats = Kit.Profile.SkyCounters,
	playersAt = playersAt,
	isFriend = isFriend,
	publish = function(player, payload)
		viewRemote:FireClient(player, payload)
	end,
	setWork = function(player, text, id)
		player:SetAttribute(N.Attr.Work, text)
		player:SetAttribute(N.Attr.WorkId, id)
	end,
	spawn = function(fn)
		task.spawn(fn)
	end,
	say = say,
})

-- ---------------------------------------------------------------- dancing in ECLIPSE
-- the other systems' names are found once their instances exist; a missing one is warned and its goals are not counted
local WAIT = 30 -- seconds to wait for another system's instance at start
local dance: GoalsDanceWatch.Watch? = nil

local function startDance()
	local soundFolder = ReplicatedStorage:WaitForChild(M.Sound, WAIT)
	local playerFolder = ReplicatedStorage:WaitForChild(M.Player, WAIT)
	local soundNamesModule = if soundFolder ~= nil then soundFolder:WaitForChild(M.SoundNames, WAIT) else nil
	local emoteNamesModule = if playerFolder ~= nil then playerFolder:WaitForChild(M.EmoteNames, WAIT) else nil
	if soundNamesModule == nil or emoteNamesModule == nil then
		warn("DalbitGoals: the sound or emote names are missing: DANCE IN ECLIPSE is not counted")
		return
	end
	local SoundNames = require(soundNamesModule :: ModuleScript) :: SoundNamesT
	local EmoteNames = require(emoteNamesModule :: ModuleScript) :: EmoteNamesT
	local sync = ReplicatedStorage:WaitForChild(SoundNames.Inst.SoundSync, WAIT)
	if sync == nil then
		warn("DalbitGoals: " .. SoundNames.Inst.SoundSync .. " is missing: DANCE IN ECLIPSE is not counted")
		return
	end
	if Kit.Sound.Playlists[N.Zone.Eclipse] == nil then
		warn("DalbitGoals: Kit.Sound.Playlists has no " .. N.Zone.Eclipse .. " zone: DANCE IN ECLIPSE is not counted")
		return
	end
	local watch = GoalsDanceWatch.new({
		sync = sync,
		trackAttribute = SoundNames.Prefix.Track .. N.Zone.Eclipse,
		dancingAttribute = EmoteNames.State.DancingAttribute,
		eclipse = N.Area.Eclipse,
		newScope = Scope.new,
		onSong = run.song,
		now = function()
			return workspace:GetServerTimeNow()
		end,
		session = function(player)
			local view = ProfileApi.read(player)
			return if view ~= nil then view.sessionId else nil
		end,
	})
	dance = watch
	scope:add(watch.destroy)
	scope:add(Players.PlayerAdded:Connect(watch.add))
	for _, player in Players:GetPlayers() do
		watch.add(player)
	end
end
task.spawn(startDance)

-- a set rated GOOD or better (DalbitMix's SetRated, fired with the player, the set word and the zone: GOOD SET or GREAT SET)
task.spawn(function()
	local mixFolder = ReplicatedStorage:WaitForChild(M.Mix, WAIT)
	local namesModule = if mixFolder ~= nil then mixFolder:WaitForChild(M.MixNames, WAIT) else nil
	local lineNamesModule = if mixFolder ~= nil then mixFolder:WaitForChild(M.MixLineNames, WAIT) else nil
	if namesModule == nil or lineNamesModule == nil then
		warn("DalbitGoals: DalbitMix's names are missing: PLAY A GOOD SET never advances")
		return
	end
	local MixNames = require(namesModule :: ModuleScript) :: MixNamesT
	local Bus = (require(lineNamesModule :: ModuleScript) :: MixLineNamesT).Bus
	local busFolder = ServerStorage:WaitForChild(Bus.Folder, WAIT)
	local event = if busFolder ~= nil then busFolder:WaitForChild(Bus.SetRated, WAIT) else nil
	if event == nil or not event:IsA("BindableEvent") then
		warn("DalbitGoals: " .. Bus.SetRated .. " is missing: PLAY A GOOD SET never advances")
		return
	end
	local SetWord = MixNames.SetWord
	scope:add(event.Event:Connect(function(player: unknown, word: unknown, _zone: unknown, token: unknown, at: unknown)
		local good = word == SetWord.GoodSet or word == SetWord.GreatSet
		if good and typeof(player) == "Instance" and player:IsA("Player") then
			run.setRated(
				player,
				if type(token) == "string" and type(at) == "number" then { token = token, at = at } else nil
			)
		end
	end))
end)

-- ---------------------------------------------------------------- the signals
scope:add(ProfileApi.fed:Connect(run.fed))
scope:add(ProfileApi.granted:Connect(function(player: Player, grant: GoalsTypes.Grant)
	local areaEntry = grant.kind == ProfileApi.Kind[N.Grant.Enter] or grant.kind == ProfileApi.Kind[N.Grant.Visit]
	if dance ~= nil and areaEntry and grant.area ~= nil then
		dance.area(player, grant.area)
	end
	run.granted(player, grant)
end))
scope:add(ProfileApi.stat:Connect(run.stat))
scope:add(ProfileApi.refreshed:Connect(run.refresh))
scope:add(
	ProfileApi.purchased:Connect(
		function(
			player: Player,
			_itemId: string,
			currency: string,
			gift: boolean,
			paymentId: string?,
			source: GoalsTypes.Source?
		)
			run.purchased(player, currency, gift, paymentId, source)
		end
	)
)
-- a loaded profile publishes its goals at once, so the GOALS tab and the FIRST NIGHT pill show before any other signal
scope:add(ProfileApi.loaded:Connect(function(player: Player)
	run.load(player)
end))

local limiter = Limiter.new(GoalsRequests.gaps(rules), say)
scope:add(requestRemote.OnServerEvent:Connect(function(player: Player, action: unknown, slot: unknown, day: unknown)
	local admitted, which, shownDay = GoalsRequests.admit(rules, action, slot, day, function(act: string): boolean
		return limiter.allow(player, act, os.clock())
	end, say)
	if admitted ~= nil then
		run.request(player, admitted, which, shownDay)
	end
end))

scope:add(ProfileApi.closed:Connect(run.leave))
scope:add(Players.PlayerRemoving:Connect(function(player: Player)
	if dance ~= nil then
		dance.remove(player)
	end
	limiter.forget(player)
	FriendCache.forget(friendsCache, player.UserId)
end))

scope:add(script.Destroying:Connect(function()
	scope:clean()
end))

local missing = require("./GoalsSignals").kindsMissing(rules, ProfileApi.Kind)
if #missing > 0 then
	warn("DalbitGoals: ProfileApi.Kind lacks " .. table.concat(missing, ", ") .. ": those goals are not counted")
end
