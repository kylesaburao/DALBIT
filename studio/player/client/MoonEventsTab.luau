--!strict
-- The MOON panel's EVENTS tab (phase 5q, brief 18 section 5 item 19; brief 25 Answers 1; README section 30; brief 36
-- panel 08): the event (EVENT, ON or OFF; while on STARTED BY over ENDS, and while a venue's own event is on a row with
-- the venue's label, Kit.ShowCrowd.Venues' ownEvent, the stadium's), the SCHEDULE (EVERY 3 NIGHTS, one row per
-- event night: EventsRules.schedule, tonight's night Primary) and the SERVER (PLAYERS, TIME, WEATHER, CROWD), as
-- Kit.Events words (EventsRules): heading rows with their state Secondary, fact rows FactHeight tall
-- (MoonStatsRows). Built once into its tab box and updated in place.
--   MoonEventsTab.new(b, look, E, sync, rainLevel, venues) -> Events
--       b the tab's box, look MoonLook's, E Kit.Events read by name (its words, formats and cadence), sync
--       ReplicatedStorage.SkySync (the event's state through ReplicatedStorage.DalbitSky.SkyEvent; the night count and
--       its dark, SkyNames.Attr's NightCount and NightDark), rainLevel DalbitSky's RainLevel (the weather from SkySync
--       and the server's time), venues MoonVenueEvents' (the venues' own events)
--   events.refresh()          every row from its source now
--   events.setShown(on)       whether the tab is on screen: while it is, it updates at once when its sources signal
--                             (SkySync's Event, EventLocked, night count and dark; a player joining or leaving; the
--                             crowd's attribute; a venue's own event) and every Refresh seconds for the time and the weather, which follow
--                             the clock (Lighting.ClockTime moves every frame, the rain level is worked from the
--                             server's time) and so have no change signal at that cadence
--   events.connections        its signal connections, for the script's lifetime (the HUD's GUI never resets)
-- The crowd is Kit.Npc.Crowd's attribute (ReplicatedStorage.<CrowdFolder>.<CrowdName>, written by the server), watched
-- once it is there; the default words while it is absent. A venue's own event is watched the same way.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonEventsTab. Mirror of studio/player/client/MoonEventsTab.luau in
-- the project folder.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SkyEvent = require("../DalbitSky/SkyEvent")
local SkyNames = require("../DalbitSky/SkyNames")
local EventsRules = require("./EventsRules")
local HudText = require("./HudText")
local MoonLook = require("./MoonLook")
local MoonStatsRows = require("./MoonStatsRows")
local MoonVenueEvents = require("./MoonVenueEvents")

type Look = MoonLook.Look

local MoonEventsTab = {}

export type Events = {
	refresh: () -> (),
	setShown: (on: boolean) -> (),
	connections: { RBXScriptConnection },
}

local SKY = SkyNames.Attr
local ROLE = HudText.Role

-- the rows' sources, read now
local function sources(E: any, sync: Instance, rainLevel: (Instance, number) -> number, venues: MoonVenueEvents.Venues)
	local s = {}
	function s.status(): EventsRules.Status
		return EventsRules.status(SkyEvent.on(sync), SkyEvent.locked(sync), E, venues.anyOn())
	end
	function s.schedule(): { EventsRules.Row }?
		local nightCount = sync:GetAttribute(SKY.NightCount)
		if type(nightCount) ~= "number" then
			return nil
		end
		return EventsRules.schedule(nightCount, sync:GetAttribute(SKY.NightDark) == true, E.Cadence, E.ScheduleCount, E)
	end
	function s.crowdSource(): Instance?
		local f = ReplicatedStorage:FindFirstChild(E.CrowdFolder)
		return if f ~= nil then f:FindFirstChild(E.CrowdName) else nil
	end
	function s.players(): string
		return string.format(E.PlayersFormat, #Players:GetPlayers())
	end
	function s.clock(): string
		return EventsRules.clock(Lighting.ClockTime, E)
	end
	function s.weather(): string
		return EventsRules.weather(rainLevel(sync, workspace:GetServerTimeNow()), E)
	end
	function s.crowd(): string
		local c = s.crowdSource()
		return EventsRules.crowd(
			if c ~= nil then c:GetAttribute(E.CrowdAttribute) else nil,
			E.CrowdLevels,
			E.CrowdDefault
		)
	end
	return s
end

function MoonEventsTab.new(
	b: Frame,
	look: Look,
	E: any,
	sync: Instance,
	rainLevel: (Instance, number) -> number,
	venues: MoonVenueEvents.Venues
): Events
	local src = sources(E, sync, rainLevel, venues)
	local factH = E.FactHeight
	local function fact(parent: Instance, label: string, value: string): (Frame, TextLabel, TextLabel)
		return MoonStatsRows.fact(look, parent, factH, label, value)
	end
	-- EVENT: the state on the heading; STARTED BY over ENDS, both only while on; a venue's row only while its event is on
	local eventSection = look.box(b, look.rowGap)
	local first = src.status()
	local whileOn = EventsRules.status(true, true, E) -- the rows' words while off, hidden until an event is on
	local _, eventState = MoonStatsRows.heading(look, eventSection, E.EventHeading, first.state)
	local sourceRow, _, sourceValue = fact(eventSection, E.SourceLabel, (first.source or whileOn.source) :: string)
	local endsRow, _, endsValue = fact(eventSection, E.EndsLabel, (first.ends or whileOn.ends) :: string)
	local venueRows: { Frame } = {}
	for i, venue in venues.list do
		venueRows[i] = (fact(eventSection, venue.label, E.On))
	end
	-- SCHEDULE: the cadence on the heading; one row per event night, made with its words once the night count arrives
	look.rule(b)
	local scheduleSection = look.box(b, look.rowGap)
	MoonStatsRows.heading(look, scheduleSection, E.ScheduleHeading, string.format(E.Every, E.Cadence))
	local nights: { TextLabel }, whens: { TextLabel } = {}, {}
	-- SERVER: the players, the time, the weather and the crowd as they stand now
	look.rule(b)
	local serverSection = look.box(b, look.rowGap)
	MoonStatsRows.heading(look, serverSection, E.ServerHeading)
	local _, _, playersValue = fact(serverSection, E.PlayersLabel, src.players())
	local _, _, timeValue = fact(serverSection, E.TimeLabel, src.clock())
	local _, _, weatherValue = fact(serverSection, E.WeatherLabel, src.weather())
	local _, _, crowdValue = fact(serverSection, E.CrowdLabel, src.crowd())

	local events = { connections = {} } :: Events
	local shown = false
	local ticker: thread? = nil

	function events.refresh()
		local now = src.status()
		HudText.text(eventState :: TextLabel, now.state)
		sourceRow.Visible, endsRow.Visible = now.source ~= nil, now.ends ~= nil
		if now.source ~= nil then
			HudText.text(sourceValue, now.source)
		end
		if now.ends ~= nil then
			HudText.text(endsValue, now.ends)
		end
		for i, venue in venues.list do
			venueRows[i].Visible = venues.isOn(venue)
		end
		local rows = src.schedule()
		if rows ~= nil then
			for i, r in rows do
				local night: TextLabel? = nights[i]
				if night ~= nil then
					HudText.text(night, r.night)
					HudText.text(whens[i], r.when)
				else
					local _, made, when = fact(scheduleSection, r.night, r.when)
					nights[i], whens[i] = made, when
					night = made
				end
				HudText.role(night :: TextLabel, if r.ahead == 0 then ROLE.Primary else ROLE.Secondary)
			end
		end
		HudText.text(playersValue, src.players())
		HudText.text(timeValue, src.clock())
		HudText.text(weatherValue, src.weather())
		HudText.text(crowdValue, src.crowd())
	end

	local function changed()
		if shown then
			events.refresh()
		end
	end
	-- the time and the weather every Refresh seconds while shown
	local function tick()
		ticker = task.delay(E.Refresh, tick)
		events.refresh()
	end
	function events.setShown(on: boolean)
		shown = on
		if on and ticker == nil then
			ticker = task.delay(E.Refresh, tick)
		elseif not on and ticker ~= nil then
			task.cancel(ticker)
			ticker = nil
		end
	end

	local connections = events.connections
	table.insert(connections, SkyEvent.changed(sync, changed))
	for _, name in { SKY.EventLocked, SKY.NightCount, SKY.NightDark } do
		table.insert(connections, sync:GetAttributeChangedSignal(name):Connect(changed))
	end
	table.insert(connections, Players.PlayerAdded:Connect(changed))
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function()
			task.defer(changed) -- the leaving player is still counted until the event has run
		end)
	)
	MoonVenueEvents.watchAttributes(E.CrowdFolder, E.CrowdName, { E.CrowdAttribute }, connections, changed)
	venues.watch(connections, changed)
	events.refresh()
	return events
end

return table.freeze(MoonEventsTab)
