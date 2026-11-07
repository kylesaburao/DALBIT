--!strict
-- The STAFF panel's LIGHTS category (README section 15; b4 features design section 1; brief 54 items 2, 7 and 10): its
-- pane holds the VENUE chips (the show venues, Kit.ShowCrowd.Venues' labels for Kit.ShowVenues' ids; PanelVenues owns
-- the choice), opening on the venue the staff member stands in, else the first, then an action pill per kind of
-- ReplicatedStorage.DalbitClub's ClubLightsNames (KINDS, in its order, each showing its Label: BLACKOUT DROP, STROBE
-- BURST, LASER SWEEP, FOG BLAST, AUTO, CONFETTI) in a flow (PanelControls). An action asks for ("Lights", "<venue id>
-- <kind>", VenueCrowdRules.value) on the chosen venue; the server hands it to the club's ClubLights.request with that
-- venue. It works on event nights too (no lock). The cue this client shows, ECLIPSE's ClubLightsRig or the stadium's
-- StadiumLightsCues (the local player's ClubLightsNames.Player.Running, the rig's own end: BLACKOUT DROP at its drop,
-- LASER SWEEP after its bars; LightsRow.lit) is lit, else AUTO, and the rail names it. FOG BLAST and CONFETTI are
-- momentary actions beside the cue, each on its own channel on every venue's Configuration (ClubLife and the stadium's;
-- VenueAt.channels): lit from its latest time stamp (FogAt, ConfettiAt) for its length (ClubLightsConfig.FogSeconds,
-- ClubBlastsConfig.Confetti.Seconds; LightsRow.window), then at rest. It follows the state, never the tap. A press's
-- outline pends (ui.pending, one for the pane) until what it asks changes on the chosen venue's Configuration
-- (PanelVenues' waitOn), so another venue's change leaves it: a cue's and AUTO's until the server's raw At
-- (LightsRow.pends: not AUTO while AUTO is lit, which asks for the state in force), FOG BLAST's until FogAt, CONFETTI's
-- until ConfettiAt.
--   PanelLights.club(folder) -> Club   the club's names and values the category reads, required from
--     ReplicatedStorage.DalbitClub (ClubLightsNames, ClubClientNames, ClubLightsConfig and ClubBlastsConfig, found by
--     SkyNames.Other's names, and VenueAt and VenuePlans by ClubLightsNames.Module's, typed from their fixed places), and
--     the show venues' chips (ids and labels); PanelLasers reads the same, and both hand it to PanelVenues as its Finder
--   PanelLights.labels(club) -> { string }   the actions' labels, in KINDS' order
--   PanelLights.venues(ui, page, club, row, changed) -> (PanelVenues.Venues, () -> ())   the VENUE chips over a
--     PanelVenues (a choice calls changed) and what the pane does as it opens (the chip of the venue stood in, else the
--     first, chosen again)
--   PanelLights.new(ui, page, club, changed) -> PanelUi.Section
--     ui: PanelUi's kit; page: the category's page in the pane; club: PanelLights.club's; changed: the panel's refresh,
--     called when each Configuration arrives, when its At, FogAt or ConfettiAt or the player's Running changes, and when
--     a momentary action's window ends (its connections, PanelVenues' waits and its one wake in ui.scope).
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelLights. Mirror of studio/sky/client/PanelLights.luau in the project
-- folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelVenues = require("./PanelVenues")
local PanelLayout = require("./PanelLayout")
local PanelControls = require("./PanelControls")
local VenueCrowdRules = require("./VenueCrowdRules")
local LightsRow = require("./LightsRow")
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
-- a show venue's chip: its Kit.ShowVenues id and its label
export type VenueChip = { id: string, label: string }
export type Club = {
	names: ClubLightsNamesApi,
	lives: { string },
	moments: { [string]: Moment },
	venueAt: VenueAtApi,
	plans: VenuePlansApi,
	default: string,
	rootPart: string,
	basePart: string,
	venues: { VenueChip },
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
	local chips: { VenueChip } = {}
	for _, venue in Kit.ShowCrowd.Venues do
		if Kit.ShowVenues[venue.id] ~= nil then
			table.insert(chips, { id = venue.id, label = venue.label })
		end
	end
	if #chips == 0 then
		warn("PanelLights: no show venue in Kit.ShowCrowd.Venues is in Kit.ShowVenues; LIGHTS and LASERS have no venue")
	end
	return {
		names = names,
		lives = venueAt.channels(Kit.ShowVenues, default),
		moments = moments,
		venueAt = venueAt,
		plans = plans,
		default = default,
		rootPart = client.Character.RootPart,
		basePart = client.Class.BasePart,
		venues = chips,
	}
end

function PanelLights.labels(club: Club): { string }
	local labels: { string } = {}
	for _, kind in club.names.KINDS do
		table.insert(labels, club.names.Label[kind])
	end
	return labels
end

function PanelLights.venues(
	ui: PanelUi.Ui,
	page: Frame,
	club: Club,
	row: string,
	changed: () -> ()
): (PanelVenues.Venues, () -> ())
	local ids, labels = {}, {}
	for i, chip in club.venues do
		ids[i], labels[i] = chip.id, chip.label
	end
	local venues = PanelVenues.new(ui, club, row, if #ids > 0 then ids[1] else club.default)
	local choice = PanelControls.choice(ui, page, labels, function(index: number)
		venues.choose(ids[index])
		changed()
	end)
	return venues, function()
		if #ids > 0 then
			choice.choose(PanelLayout.venueStart(ids, venues.here()))
		end
	end
end

function PanelLights.new(ui: PanelUi.Ui, page: Frame, club: Club, changed: () -> ()): PanelUi.Section
	local names, moments = club.names, club.moments
	local A, AUTO = names.Attr, names.Kind.Auto
	local player = Players.LocalPlayer
	local RUNNING = names.Player.Running
	local function read(): string
		return LightsRow.lit(player:GetAttribute(RUNNING), AUTO)
	end
	local venues, opened = PanelLights.venues(ui, page, club, PanelUi.WORDS.Lights, changed)
	local lives = venues.lives
	local box = PanelControls.group(ui, page)
	local chips: { PanelUi.Chip }
	chips = PanelControls.chips(ui, box, PanelLights.labels(club), PanelControls.Kind.Action, function(index: number)
		local kind = names.KINDS[index]
		if LightsRow.pends(kind, read(), AUTO) then
			local m = moments[kind]
			local wait = venues.waitOn(if m ~= nil then m.attr else A.At)
			if wait ~= nil then
				ui.pending.chip(box, chips[index], wait)
			end
		end
		ui.ask(N.Request.Lights, VenueCrowdRules.value(venues.chosen(), kind))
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
	venues.watch({ A.At, A.FogAt, A.ConfettiAt }, stateChanged)

	return {
		refresh = function()
			local lit = read()
			for i, kind in names.KINDS do
				local m = moments[kind]
				PanelControls.action(ui, chips[i], kind == lit or (m ~= nil and momentLeft(m) ~= nil))
			end
		end,
		rail = function(): string
			local label: string? = names.Label[read()]
			return if label ~= nil then label else ""
		end,
		opened = opened,
	}
end

return table.freeze(PanelLights)
