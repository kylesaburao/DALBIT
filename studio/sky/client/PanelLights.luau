--!strict
-- The STAFF panel's LIGHTS section (README section 15; b4 features design section 1; brief 36 answer 12: the spec
-- doesn't draw it, so it is drawn with the spec's components): ECLIPSE's LIGHTS cues, a card-footer action per kind of
-- ReplicatedStorage.DalbitClub's ClubLightsNames (KINDS, in its order, each showing its Label: BLACKOUT DROP, STROBE
-- BURST, LASER SWEEP, FOG BLAST, AUTO, CONFETTI), two to a row in an equal grid (ui.actions, as TELEPORT: the longer
-- labels don't fit a third of the row). An action asks for ("Lights", its kind); the server hands it to the club's
-- ClubLights.request with the venue the player stands in. It works on event nights too (no lock). The cue this client
-- shows, ECLIPSE's ClubLightsRig or the stadium's StadiumLightsCues (the local
-- player's ClubLightsNames.Player.Running, the rig's own end: BLACKOUT DROP at its drop, LASER SWEEP after its bars;
-- LightsRow.lit) is lit, else AUTO, and the heading names it on the right. FOG BLAST and
-- CONFETTI are momentary actions beside the cue, each on its own channel on every venue's Configuration (ClubLife and the
-- stadium's; VenueAt.channels): lit from its latest time stamp (FogAt, ConfettiAt)
-- for its length (ClubLightsConfig.FogSeconds, ClubBlastsConfig.Confetti.Seconds; LightsRow.window), then at rest. It
-- follows the state, never the tap. A press's outline pends (ui.pending, one for the row) until what it asks changes on
-- the Configuration of the venue the press acts on, found here as the server finds it (the local root part's position,
-- VenueAt.find over Kit.ShowVenues with VenuePlans.find, then LightsRow.target), so another venue's change leaves it: a
-- cue's and AUTO's until the server's raw At (LightsRow.pends: not AUTO while AUTO is lit, which asks for the state in
-- force), FOG BLAST's until FogAt, CONFETTI's until ConfettiAt. A press whose venue names no Configuration starts none,
-- with a warning once per venue; a venue plan that can't be read warns once and counts as not there, as on the server.
--   PanelLights.club(folder) -> Club   the club's names and values this row reads, required from
--     ReplicatedStorage.DalbitClub (ClubLightsNames, ClubClientNames, ClubLightsConfig and ClubBlastsConfig, found by
--     SkyNames.Other's names, and VenueAt and VenuePlans by ClubLightsNames.Module's, typed from their fixed places)
--   PanelLights.labels(club) -> { string }   the actions' labels, in KINDS' order
--   PanelLights.new(ui, parent, club, changed) -> PanelUi.Section
--     ui: PanelUi's kit; parent: the panel's list; club: PanelLights.club's; changed: the panel's refresh, called when
--     each Configuration arrives, when its At, FogAt or ConfettiAt or the player's Running changes, and when a momentary action's
--     window ends (its connections, its finder and its one wake in ui.scope).
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelLights. Mirror of studio/sky/client/PanelLights.luau in the project
-- folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local LightsRow = require("./LightsRow")
local PendingRules = require("./PendingRules")
local Kit = require("../DalbitShared/Kit")

type ClubLightsNamesApi = typeof(require(ReplicatedStorage.DalbitClub.ClubLightsNames))
type ClubClientNamesApi = typeof(require(ReplicatedStorage.DalbitClub.ClubClientNames))
type ClubLightsConfigApi = typeof(require(ReplicatedStorage.DalbitClub.ClubLightsConfig))
type ClubBlastsConfigApi = typeof(require(ReplicatedStorage.DalbitClub.ClubBlastsConfig))
type VenueAtApi = typeof(require(ReplicatedStorage.DalbitClub.VenueAt))
type VenuePlansApi = typeof(require(ReplicatedStorage.DalbitClub.VenuePlans))

-- the club's names, every venue's Configuration's name, and each momentary action's lit seconds by kind with its channel's
-- attribute; what finds a press's venue: VenueAt, VenuePlans, ClubLife's name (the Configuration with no venue) and the
-- root part's name and class
export type Moment = { attr: string, seconds: number }
export type Club = {
	names: ClubLightsNamesApi,
	lives: { string },
	moments: { [string]: Moment },
	venueAt: VenueAtApi,
	plans: VenuePlansApi,
	default: string,
	rootPart: string,
	basePart: string,
}

local PanelLights = {}

function PanelLights.club(folder: Instance): Club
	local O = N.Other
	local names = require(folder:WaitForChild(O.ClubLightsNames)) :: ClubLightsNamesApi
	local client = require(folder:WaitForChild(O.ClubClientNames)) :: ClubClientNamesApi
	local lights = require(folder:WaitForChild(O.ClubLightsConfig)) :: ClubLightsConfigApi
	local blasts = require(folder:WaitForChild(O.ClubBlastsConfig)) :: ClubBlastsConfigApi
	local moments: { [string]: Moment } = table.freeze({
		[names.Kind.Fog] = table.freeze({ attr = names.Attr.FogAt, seconds = lights.FogSeconds }),
		[names.Kind.Confetti] = table.freeze({ attr = names.Attr.ConfettiAt, seconds = blasts.Confetti.Seconds }),
	})
	local venueAt = require(folder:WaitForChild(names.Module.VenueAt)) :: VenueAtApi
	local plans = require(folder:WaitForChild(names.Module.VenuePlans)) :: VenuePlansApi
	local default = client.Inst.ClubLife
	return {
		names = names,
		lives = venueAt.channels(Kit.ShowVenues, default),
		moments = moments,
		venueAt = venueAt,
		plans = plans,
		default = default,
		rootPart = client.Character.RootPart,
		basePart = client.Class.BasePart,
	}
end

function PanelLights.labels(club: Club): { string }
	local labels: { string } = {}
	for _, kind in club.names.KINDS do
		table.insert(labels, club.names.Label[kind])
	end
	return labels
end

local WARN_PREFIX = "PanelLights: "

-- the show venue the local player stands in, as ClubLights.venueOf finds it on the server (nil outside every plan, or
-- with no character); a plan that can't be read warns once (`warned`, the section's own) and counts as not there
local function venueHere(club: Club, player: Player, warned: { [string]: boolean }): string?
	local character = player.Character
	local root = if character ~= nil then character:FindFirstChild(club.rootPart) else nil
	if root == nil or not root:IsA(club.basePart) then
		return nil
	end
	local at = (root :: BasePart).Position
	return club.venueAt.find({ X = at.X, Y = at.Y, Z = at.Z }, Kit.ShowVenues, club.plans.find, function(id, why)
		if warned[id] == nil then
			warned[id] = true
			warn(
				WARN_PREFIX .. id .. "'s plan isn't readable (" .. tostring(why) .. "); a press there waits on ECLIPSE"
			)
		end
	end)
end

function PanelLights.new(ui: PanelUi.Ui, parent: Instance, club: Club, changed: () -> ()): PanelUi.Section
	local names, moments = club.names, club.moments
	local A, AUTO = names.Attr, names.Kind.Auto
	local box = ui.section(parent)
	local now = ui.row(box, PanelUi.WORDS.Lights)
	local player = Players.LocalPlayer
	local RUNNING = names.Player.Running
	local lives: { Instance } = {} -- each Configuration, once it is here
	local livesByName: { [string]: Instance } = {} -- the same, by name
	local planWarned: { [string]: boolean } = {} -- the venues whose plan couldn't be read, warned once each
	local configWarned: { [string]: boolean } = {} -- the venues found with no Configuration, warned once each
	local function read(): string
		return LightsRow.lit(player:GetAttribute(RUNNING), AUTO)
	end
	-- an attribute of a Configuration by name, nil while it isn't here
	local function attrOf(config: string, attr: string): unknown
		local life: Instance? = livesByName[config]
		return if life ~= nil then life:GetAttribute(attr) else nil
	end
	-- a press's wait: the attribute on the Configuration of the venue the press acts on, nil where it names none
	local function readOf(attr: string): (() -> string)?
		local venueId = venueHere(club, player, planWarned)
		local target = LightsRow.target(venueId, club.default, function(id: string): string?
			return club.venueAt.configFor(Kit.ShowVenues, id, club.default)
		end)
		if target == nil then
			local id = tostring(venueId)
			if configWarned[id] == nil then
				configWarned[id] = true
				warn(WARN_PREFIX .. "no show venue " .. id .. "; a LIGHTS press there starts no pending outline")
			end
			return nil
		end
		return LightsRow.read(target, attr, attrOf, PendingRules.token)
	end
	local chips: { PanelUi.Chip }
	chips = ui.actions(box, PanelLights.labels(club), function(index: number)
		local kind = names.KINDS[index]
		if LightsRow.pends(kind, read(), AUTO) then
			local m = moments[kind]
			local wait = readOf(if m ~= nil then m.attr else A.At)
			if wait ~= nil then
				ui.pending.chip(box, chips[index], wait)
			end
		end
		ui.ask(N.Request.Lights, kind)
	end)

	local wake: thread? = nil -- the refresh when a momentary action's window next ends
	local function stopWake()
		if wake ~= nil then
			task.cancel(wake)
			wake = nil
		end
	end
	-- a momentary action's seconds left lit, the longest of any venue's, or nil
	local function momentLeft(m: Moment): number?
		local most: number? = nil
		for _, life in lives do
			local l = LightsRow.window(life:GetAttribute(m.attr), m.seconds, workspace:GetServerTimeNow())
			if l ~= nil and (most == nil or l > most) then
				most = l
			end
		end
		return most
	end
	local function stateChanged()
		stopWake()
		local left: number? = nil
		for _, m in moments do
			local l = momentLeft(m)
			if l ~= nil and (left == nil or l < left) then
				left = l
			end
		end
		if left ~= nil then
			wake = task.delay(left, function()
				wake = nil
				stateChanged()
			end)
		end
		changed()
	end
	ui.scope:add(stopWake)
	ui.scope:add(player:GetAttributeChangedSignal(RUNNING):Connect(stateChanged))
	for _, name in club.lives do
		ui.spawn(function()
			local found = ReplicatedStorage:WaitForChild(name)
			table.insert(lives, found)
			livesByName[name] = found
			for _, attr in { A.At, A.FogAt, A.ConfettiAt } do
				ui.scope:add(found:GetAttributeChangedSignal(attr):Connect(stateChanged))
			end
			stateChanged()
		end)
	end

	local function refresh()
		local lit = read()
		local State = ui.names.State
		for i, kind in names.KINDS do
			local m = moments[kind]
			local on = kind == lit or (m ~= nil and momentLeft(m) ~= nil)
			ui.hudChips.state(chips[i], if on then State.Lit else State.Rest, ui.fade)
		end
		local label: string? = names.Label[lit]
		ui.state(now, if label ~= nil then label else "", false)
	end
	return { refresh = refresh }
end

return table.freeze(PanelLights)
