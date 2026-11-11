--!strict
-- Mix.server: MIX's server wiring (docs/detail-notes/61/phase2-design.md, MIX): the DJ's timing game on the decks. Thin: the
-- rules are MixRules, a DJ's state is MixSession, the ECLIPSE beat is MixClub over MixBeat. This script
--   * makes the two RemoteEvents (MixNames.Remote) under ReplicatedStorage.<MixNames.Bus.Folder>, each once, and the
--     BindableEvent MixNames.Bus.SetRated under ServerStorage.<same folder>: (player, rating, zone), fired on every set
--     rated GOOD or better, for the goals;
--   * takes the client's report (Remote.Report, one table { trackStart, offsetsMs, dropMs? }): the type check and the
--     per-player gap here, the plausibility in MixSession; a refusal is warned once per reason;
--   * binds the deck's events (played, padFired, stopped) through DeckHooks (found when it appears; nothing happens
--     without it, the unbind is in the scope) and sends the
--     profile's stat through ProfileApi.bump (found the same way);
--   * announces a rated set: GOOD to the DJ, GREAT and LEGENDARY to every player, each as Remote.Rated { zone, words,
--     own } (the DJ's own is true); a client shows it when own is true or it is in the deck's sound zone, which only
--     the client knows.
-- Only ECLIPSE has beat data; another zone's tracks score 0. Script (RunContext Legacy) at ServerScriptService.DalbitMix.Mix.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local MixConfig = require(ReplicatedStorage.DalbitMix.MixConfig)
local MixNames = require(ReplicatedStorage.DalbitMix.MixNames)
local MixRules = require(ReplicatedStorage.DalbitMix.MixRules)
local Limiter = require(ReplicatedStorage.DalbitShared.Limiter)
local PlaceNames = require(ReplicatedStorage.DalbitShared.PlaceNames)
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local MixBeat = require(script.Parent.MixBeat)
local MixClub = require(script.Parent.MixClub)
local MixSession = require(script.Parent.MixSession)
local WorkWatch = require(ServerScriptService.DalbitWork.WorkWatch)

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlanT = typeof(require(ServerStorage.DalbitBuild.Plan))

-- what the found modules give: DeckHooks.bind(listener) with the listener's events (each optional) returning its unbind,
-- DeckHooks.hype(player), and ProfileApi.bump(player, stat, delta)
type Listener = {
	played: (player: Player, zone: string, key: string, start: number, mixed: boolean) -> (),
	padFired: (player: Player, zone: string, pad: string, at: number) -> (),
	stopped: (player: Player) -> (),
}
type DeckHooksT = { bind: (listener: Listener) -> () -> (), hype: (player: Player) -> boolean }
type ProfileApiT = { bump: (player: Player, stat: string, delta: number) -> boolean }

local REPORT_ACT = "report" -- the report remote's limiter act

local say = SayOnce.new(warn)
local scope = Scope.new()

local build = ServerStorage:WaitForChild(PlaceNames.Build)
local Kit = require(build:WaitForChild(PlaceNames.Kit)) :: KitT
local Plan = require(build:WaitForChild(PlaceNames.Plan)) :: PlanT
local W = WorkConfig.build(Kit :: WorkConfig.KitView, Plan)
local eclipse = Kit.ShowVenues.eclipse

-- the instance of class under parent by name: the one there, else a new one (idempotent)
local function ensure(parent: Instance, class: string, name: string): Instance
	local found = parent:FindFirstChild(name)
	if found ~= nil then
		return found
	end
	local made = Instance.new(class)
	made.Name = name
	made.Parent = parent
	return made
end

local function folderIn(parent: Instance): Instance
	return ensure(parent, "Folder", MixNames.Bus.Folder)
end

local reportRemote = ensure(folderIn(ReplicatedStorage), "RemoteEvent", MixNames.Remote.Report) :: RemoteEvent
local ratedRemote = ensure(folderIn(ReplicatedStorage), "RemoteEvent", MixNames.Remote.Rated) :: RemoteEvent
local setRated = ensure(folderIn(ServerStorage), "BindableEvent", MixNames.Bus.SetRated) :: BindableEvent

local deckHooks: DeckHooksT? = nil
local profileApi: ProfileApiT? = nil

local club = MixClub.watch(scope, say, eclipse.Id)
local eclipseBeat = MixBeat.new(club)

local function announce(player: Player, zone: string, rating: string)
	local words = MixRules.words(player.DisplayName, rating)
	local function message(own: boolean): { [string]: unknown }
		return { [MixNames.Field.Zone] = zone, [MixNames.Field.Words] = words, [MixNames.Field.Own] = own }
	end
	if not MixRules.reachesZone(rating) then
		ratedRemote:FireClient(player, message(true))
		return
	end
	for _, other in Players:GetPlayers() do
		ratedRemote:FireClient(other, message(other == player))
	end
end

local session = MixSession.new({
	trackOf = function(zone: string, key: string): MixRules.MixTrack?
		return if zone == eclipse.Zone then eclipseBeat.trackOf(key) else nil
	end,
	timing = { nextLead = W.Decks.NextLead, padSeconds = W.Decks.PadSeconds, barBeats = Kit.ClubLife.BarBeats },
	riserPad = MixNames.Pad.Riser,
	now = function(): number
		return workspace:GetServerTimeNow()
	end,
	later = function(seconds: number, fn: () -> ())
		task.delay(seconds, fn)
	end,
	hype = function(player: Player): boolean
		if deckHooks == nil then
			say("hype", "DalbitMix: no DeckHooks yet: a CLEAN drop makes no HYPE")
			return false
		end
		return deckHooks.hype(player)
	end,
	bump = function(player: Player, stat: string, delta: number): boolean
		if profileApi == nil then
			say("bump", "DalbitMix: no ProfileApi.bump yet: a great set is not counted")
			return false
		end
		return profileApi.bump(player, stat, delta)
	end,
	rated = function(player: Player, zone: string, rating: string)
		announce(player, zone, rating)
		setRated:Fire(player, rating, zone)
	end,
	say = say,
})

local limiter = Limiter.new({ [REPORT_ACT] = MixConfig.Report.GapSeconds }, say) :: Limiter.Limiter<Player>

scope:add(reportRemote.OnServerEvent:Connect(function(player: Player, payload: unknown)
	if not limiter.allow(player, REPORT_ACT, os.clock()) then
		return
	end
	local ok, why = session.report(player, payload)
	if not ok then
		say("report:" .. tostring(why), "DalbitMix: a tap report was refused: " .. tostring(why))
	end
end))

scope:add(Players.PlayerRemoving:Connect(function(player: Player)
	session.clear(player)
	limiter.forget(player)
end))

if table.find(W.Decks.Pads, MixNames.Pad.Riser) == nil then
	warn("DalbitMix: WorkConfig.Decks.Pads has no " .. MixNames.Pad.Riser .. ": no drop will be graded")
end

WorkWatch.at(scope, MixNames.Path.DeckHooks, function(m)
	local hooks: DeckHooksT? = WorkWatch.module(m, { "bind", "hype" }, say)
	if hooks == nil then
		return
	end
	deckHooks = hooks
	scope:add(hooks.bind({ played = session.played, padFired = session.padFired, stopped = session.clear }))
end)

WorkWatch.at(scope, MixNames.Path.ProfileApi, function(m)
	profileApi = WorkWatch.module(m, { "bump" }, say)
end)
