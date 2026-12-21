--!strict
-- The MOON panel's EVENTS tab (phase 5q, brief 18 section 5 item 19; brief 25 Answers 1; README section 30; brief 36
-- panel 08; brief 61 items 189 and 192.1, the accepted Tabs board and PhoneEvents): the event (EVENT with its state ON or
-- OFF as a Tag; while on STARTED BY over ENDS, and while a venue's own event is on a row with the venue's label,
-- Kit.ShowCrowd.Venues' ownEvent, the stadium's), the SCHEDULE (EVERY 3 NIGHTS, one row per event night:
-- EventsRules.schedule, tonight's night at full) and the SERVER (PLAYERS, TIME, WEATHER, CROWD), as Kit.Events words
-- (MoonContentRules.events), drawn and placed as a fact tab (MoonFactTab): wide, the groups across the panel's floor;
-- compact, PhoneEvents' columns (MoonContentRules.Compact.Events: EVENT over SCHEDULE, then SERVER). It stands without the profile server.
--   MoonEventsTab.new(E, sync, rainLevel, venues) -> Events
--       E Kit.Events read by name (its words, formats and cadence), sync ReplicatedStorage.SkySync (the event's state
--       through ReplicatedStorage.DalbitSky.SkyEvent; the night count and its dark, SkyNames.Attr's NightCount and
--       NightDark), rainLevel DalbitSky's RainLevel (the weather from SkySync and the server's time), venues
--       MoonVenueEvents' (the venues' own events)
--   events.render(b, draw), events.fit(room)   MoonFactTab's, for MoonTabs.register
--   events.refresh()          every row from its source now (MoonFactTab's update: in place while the placement holds)
--   events.setShown(on)       whether the tab is on screen: while it is, it updates at once when its sources signal
--                             (SkySync's Event, EventLocked, night count and dark; a player joining or leaving; the
--                             crowd's attribute; a venue's own event) and every Refresh seconds for the time and the
--                             weather, which follow the clock (Lighting.ClockTime moves every frame, the rain level is
--                             worked from the server's time) and so have no change signal at that cadence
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
local MoonContentRules = require("./MoonContentRules")
local MoonFactTab = require("./MoonFactTab")
local MoonNames = require("./MoonNames")
local MoonTabs = require("./MoonTabs")
local MoonVenueEvents = require("./MoonVenueEvents")

local MoonEventsTab = {}

export type Events = {
	night: () -> string?,
	groups: () -> { MoonContentRules.Group },
	invalidate: (() -> ())?,
	render: MoonTabs.Render,
	fit: MoonTabs.Fit,
	refresh: () -> (),
	setShown: (on: boolean) -> (),
	connections: { RBXScriptConnection },
}

local SKY = SkyNames.Attr
local EG = MoonNames.EventGroup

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
	E: any,
	sync: Instance,
	rainLevel: (Instance, number) -> number,
	venues: MoonVenueEvents.Venues
): Events
	local src = sources(E, sync, rainLevel, venues)
	-- what stands now, as EVENTS' groups
	local function groups(): { MoonContentRules.Group }
		local on: { string } = {}
		for _, venue in venues.list do
			if venues.isOn(venue) then
				table.insert(on, venue.label)
			end
		end
		return MoonContentRules.events({
			status = src.status(),
			venues = on,
			schedule = src.schedule(),
			players = src.players(),
			clock = src.clock(),
			weather = src.weather(),
			crowd = src.crowd(),
		}, E, EG)
	end
	local tab =
		MoonFactTab.new({ name = MoonNames.Tab.Events, groups = groups, compact = MoonContentRules.Compact.Events })

	local events = { groups = groups, connections = {}, render = tab.render, fit = tab.fit } :: Events
	function events.night()
		local count = sync:GetAttribute(SKY.NightCount)
		if type(count) ~= "number" then
			return nil
		end
		return string.format(E.NightNumber, EventsRules.tonight(count, sync:GetAttribute(SKY.NightDark) == true))
	end
	local shown = false
	local ticker: thread? = nil

	function events.refresh()
		if events.invalidate ~= nil then
			events.invalidate()
			return
		end
		tab.update()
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
	for _, name in { SKY.EventLocked } do
		table.insert(connections, sync:GetAttributeChangedSignal(name):Connect(changed))
	end
	for _, name in { SKY.NightCount, SKY.NightDark } do
		table.insert(connections, sync:GetAttributeChangedSignal(name):Connect(events.refresh))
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
	return events
end

return table.freeze(MoonEventsTab)
