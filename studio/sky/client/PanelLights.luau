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
-- follows the state, never the tap.
--   PanelLights.club(folder) -> Club   the club's names and values this row reads, required from
--     ReplicatedStorage.DalbitClub (ClubLightsNames, ClubClientNames, ClubLightsConfig and ClubBlastsConfig, found by
--     SkyNames.Other's names, and VenueAt by ClubLightsNames.Module's, typed from their fixed places)
--   PanelLights.labels(club) -> { string }   the actions' labels, in KINDS' order
--   PanelLights.new(ui, parent, club, changed) -> PanelUi.Section
--     ui: PanelUi's kit; parent: the panel's list; club: PanelLights.club's; changed: the panel's refresh, called when
--     each Configuration arrives, when its FogAt or ConfettiAt or the player's Running changes, and when a momentary action's
--     window ends (its connections, its finder and its one wake in ui.scope).
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelLights. Mirror of studio/sky/client/PanelLights.luau in the project
-- folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local LightsRow = require("./LightsRow")
local Kit = require("../DalbitShared/Kit")

type ClubLightsNamesApi = typeof(require(ReplicatedStorage.DalbitClub.ClubLightsNames))
type ClubClientNamesApi = typeof(require(ReplicatedStorage.DalbitClub.ClubClientNames))
type ClubLightsConfigApi = typeof(require(ReplicatedStorage.DalbitClub.ClubLightsConfig))
type ClubBlastsConfigApi = typeof(require(ReplicatedStorage.DalbitClub.ClubBlastsConfig))
type VenueAtApi = typeof(require(ReplicatedStorage.DalbitClub.VenueAt))

-- the club's names, every venue's Configuration's name, and each momentary action's lit seconds by kind with its channel's attribute
export type Moment = { attr: string, seconds: number }
export type Club = { names: ClubLightsNamesApi, lives: { string }, moments: { [string]: Moment } }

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
	return { names = names, lives = venueAt.channels(Kit.ShowVenues, client.Inst.ClubLife), moments = moments }
end

function PanelLights.labels(club: Club): { string }
	local labels: { string } = {}
	for _, kind in club.names.KINDS do
		table.insert(labels, club.names.Label[kind])
	end
	return labels
end

function PanelLights.new(ui: PanelUi.Ui, parent: Instance, club: Club, changed: () -> ()): PanelUi.Section
	local names, moments = club.names, club.moments
	local A, AUTO = names.Attr, names.Kind.Auto
	local box = ui.section(parent)
	local now = ui.row(box, PanelUi.WORDS.Lights)
	local chips = ui.actions(box, PanelLights.labels(club), function(index: number)
		ui.ask(N.Request.Lights, names.KINDS[index])
	end)

	local player = Players.LocalPlayer
	local RUNNING = names.Player.Running
	local lives: { Instance } = {} -- each Configuration, once it is here
	local wake: thread? = nil -- the refresh when a momentary action's window next ends
	local function stopWake()
		if wake ~= nil then
			task.cancel(wake)
			wake = nil
		end
	end
	local function read(): string
		return LightsRow.lit(player:GetAttribute(RUNNING), AUTO)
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
			for _, attr in { A.FogAt, A.ConfettiAt } do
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
