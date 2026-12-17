--!strict
-- MomentsRuntime: the profile server's glue for the bought moments (Moments): finds the sky's and ECLIPSE's moment
-- modules by their paths (Kit.Store.MomentModules, through ProfileWatch: either may appear after the profile server
-- or be replaced), reads and writes the buyer's profile, and sends each player's State again when the queue changes.
-- All the rules are in Moments, MomentRules and MomentQueue.
--   MomentsRuntime.start(d) -> Moments.Moments   d: Deps below; connects the store's momentBought to the queue, hangs
--                                the connection and the authoritative profile and sky listeners on d.scope
-- While a module isn't there its moment waits and is tried again (Moments' retry), and a confetti can't be bought (the
-- buyer's place can't be read). Types: Deps. Owner: the profile server. Offline test: none (Roblox services); the
-- rules' test is tests/moments.luau.
-- ModuleScript at ServerScriptService.DalbitProfile.MomentsRuntime. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/MomentsRuntime.luau in the project folder.
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local ProfileApi = require("./ProfileApi")
local Moments = require("./Moments")
local MomentRules = require("./MomentRules")
local Scope = require("../../ReplicatedStorage/DalbitShared/Scope")

type SkyMoments = typeof(require(ServerScriptService.DalbitSky.SkyMoments))
type ClubMoments = typeof(require(ServerScriptService.DalbitClub.ClubMoments))

local MomentsRuntime = {}

export type Deps = {
	cfg: Moments.Config & { MomentModules: { Sky: string, Club: string } },
	watch: (path: string, onFound: (Instance) -> ()) -> (),
	scope: Scope.Scope,
	store: {
		momentBought: { connect: (fn: (userId: number, kind: string, purchaseId: string) -> ()) -> () -> () },
		momentDone: (userId: number, purchaseId: string) -> boolean,
		canUse: (userId: number, key: string) -> boolean,
	},
	ProfileRules: any, -- ProfileRules: record, day, view
	R: any,
	liveState: (userId: number) -> (Player?, any), -- the Player and state whose profile is live here
	changed: (player: Player, s: any) -> (), -- the state's save due and State sent
	publishAll: () -> (), -- every ready player's State sent again
	now: () -> number,
	say: (reason: string, message: string) -> (),
}

local function tryRequire(instance: Instance): any
	local ok, found = pcall(require, instance)
	return if ok then found else nil
end

function MomentsRuntime.start(d: Deps): Moments.Moments
	local sky: SkyMoments? = nil
	local club: ClubMoments? = nil
	local removeEnded: (() -> ())? = nil
	local moments: Moments.Moments? = nil

	local function found(name: string, instance: Instance): any
		local module = tryRequire(instance)
		if module == nil then
			d.say(
				"module:" .. name,
				"Moments: " .. instance:GetFullName() .. " could not be required: its moments wait"
			)
		end
		return module
	end

	d.watch(d.cfg.MomentModules.Sky, function(instance: Instance)
		sky = found("sky", instance) :: SkyMoments?
		if removeEnded ~= nil then
			removeEnded()
			removeEnded = nil
		end
		local skyNow = sky
		if skyNow ~= nil then
			removeEnded = d.scope:add(skyNow.onDronesEnded(function()
				if moments ~= nil then
					moments.dronesEnded()
				end
			end))
		end
	end)
	d.watch(d.cfg.MomentModules.Club, function(instance: Instance)
		club = found("club", instance) :: ClubMoments?
	end)

	local Start = MomentRules.Start
	local ports: Moments.Ports = {
		cfg = d.cfg,
		startDrones = function(): string
			local skyNow = sky
			if skyNow == nil then
				return Start.Unavailable
			end
			local ok, reason = skyNow.startDrones()
			if ok then
				return Start.Started
			end
			return if reason == skyNow.Refusal.Live then Start.Live else Start.Unavailable
		end,
		confetti = function(): boolean
			local clubNow = club
			return clubNow ~= nil and clubNow.confetti()
		end,
		confettiSeconds = function(): number
			local clubNow = club
			return if clubNow ~= nil then clubNow.confettiSeconds else 0
		end,
		inEclipse = function(userId: number): boolean
			local clubNow, player = club, Players:GetPlayerByUserId(userId)
			return clubNow ~= nil and player ~= nil and clubNow.inEclipse(player)
		end,
		banner = function(text: string): boolean
			local skyNow = sky
			return skyNow ~= nil and (skyNow.banner(text))
		end,
		momentDone = d.store.momentDone,
		canUse = d.store.canUse,
		nameOf = function(userId: number): string?
			local player = Players:GetPlayerByUserId(userId)
			return if player ~= nil then player.DisplayName else nil
		end,
		owed = function(userId: number): { Moments.Owed }?
			local _, s = d.liveState(userId)
			return if s ~= nil then d.ProfileRules.view(s.session, d.R).owedMoments else nil
		end,
		lastFree = function(userId: number): number?
			local _, s = d.liveState(userId)
			return if s ~= nil then d.ProfileRules.view(s.session, d.R).lastFreeMoment else nil
		end,
		recordFree = function(userId: number, day: number): boolean
			local player, s = d.liveState(userId)
			if player == nil then
				return false
			end
			local ledger = MomentRules.Ledger
			local ok = d.ProfileRules.record(s.session, ledger.Kind, { freeMomentDay = day }, ledger.IdPrefix .. day)
			if ok then
				d.changed(player, s)
			end
			return ok
		end,
		today = function(): number
			return d.ProfileRules.day(d.now(), d.R)
		end,
		delay = function(seconds: number, fn: () -> ())
			task.delay(seconds, fn)
		end,
		spawn = function(fn: () -> ())
			task.spawn(fn)
		end,
		changed = d.publishAll,
		warn = d.say,
	}
	local built = Moments.new(ports)
	moments = built
	d.scope:add(d.store.momentBought.connect(built.bought))
	d.scope:add(ProfileApi.loaded:Connect(function(player: Player)
		if d.liveState(player.UserId) == player then
			built.playerReady(player.UserId)
		end
	end))
	return built
end

return table.freeze(MomentsRuntime)
