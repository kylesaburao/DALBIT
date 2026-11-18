--!strict
-- The MOON panel's EVENTS tab (phase 5q, brief 18 §5 item 19; brief 25 Answers 1; README section 30), for every
-- player: EVENT (on or off; if on, AUTOMATIC or STAFF and when it ends), SCHEDULE (the next ScheduleCount event nights
-- on this server's own night count, from TONIGHT) and SERVER (the players here, the in-game time, the weather, the
-- crowd level), drawn by ReplicatedStorage.DalbitPlayer.MoonHud (Kit.MoonPanel) through HudText. While an event is on
-- the MOON disc's ring breathes: its transparency eases from RingLitTransparency to PulseDepth and back over PulsePeriod (a
-- sine, so it never flickers).
-- It reads only what the server already publishes: SkySync's night count (EventNights' CountAttribute and
-- DarkAttribute), Event and EventLocked (true: the event night's own, automatic event; Event alone: a staff event), its
-- rain (RainLevel), Lighting.ClockTime (SkyCycle sets it) and the crowd level's attribute. ServerScriptService.DalbitPlayer.Events publishes this table on
-- ReplicatedStorage.DalbitPlayer.Events (a Configuration, one attribute per entry). The pure text and schedule rules
-- are ReplicatedStorage.DalbitPlayer.EventsRules (offline tests studio/player/tests/events.luau).
-- Kit sets Kit.Events to the table this module's function returns; read it through Kit. The function builds the table
-- anew on each call: Roblox runs a ModuleScript once, and Kit writes into and freezes its sections, so a table the
-- module held would be written and frozen by the first evaluation of Kit and written again by the next (the server's
-- copy of Kit and the clients' are two in one place).
-- The one copy of the values. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that
-- copy's `require(script.Parent.KitEvents)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach
-- it through the forwarder ServerStorage.DalbitBuild.KitEvents (studio/build/KitEvents.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitEvents. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitEvents.luau in the project folder.

return function()
	-- Kit.Events's table, under the head Kit's readers map it by
	local Kit = {}
	Kit.Events = {
		-- EVENT: its heading names the state on its right; while on, who started it and when it ends
		EventHeading = "EVENT",
		On = "ON",
		Off = "OFF",
		SourceLabel = "STARTED BY",
		Automatic = "AUTOMATIC", -- the event night's own (SkySync's EventLocked)
		Staff = "STAFF", -- a staff event (Event without the lock)
		EndsLabel = "ENDS", -- the row under STARTED BY: when the event ends, as its value
		EndsAutomatic = "AT DAWN", -- the event night's own ends at its dawn (Kit.Atmosphere.Night's `to`)
		EndsStaff = "UNTIL STAFF END IT", -- a staff event runs until staff end it, past dawn
		-- SCHEDULE: its heading names the cadence on its right; one row per event night, its number and when
		ScheduleHeading = "SCHEDULE",
		Every = "EVERY %d NIGHTS", -- string.format with Cadence
		NightNumber = "NIGHT %d", -- string.format with the night's number on this server's count
		Tonight = "TONIGHT", -- the night under way while dark, the next one by day
		Tomorrow = "TOMORROW", -- the night after it
		InNights = "IN %d NIGHTS", -- string.format with how many nights after tonight's
		ScheduleCount = 3, -- the event nights listed: nine nights ahead at every third (three hours)
		-- SERVER
		ServerHeading = "SERVER",
		PlayersLabel = "PLAYERS",
		TimeLabel = "TIME",
		WeatherLabel = "WEATHER",
		CrowdLabel = "CROWD",
		PlayersFormat = "%d", -- string.format with the players in this server
		ClockFormat = "%02d:%02d", -- string.format with the hour and the minute of Lighting.ClockTime
		Clear = "CLEAR",
		Rain = "RAIN",
		RainAbove = 0, -- RAIN while the rain level (RainLevel, 0..1) is over this: any shower falling,
		-- fading in or out
		Refresh = 0.5, -- seconds between the open tab's updates: the clock's minute turns about every
		-- 0.83 s (a day in 20 minutes), so it is never more than this late
		-- the MOON disc's breath while an event is on
		PulsePeriod = 3, -- seconds of one breath, lit to dim and back: slow, never a blink
		PulseDepth = 0.35, -- the ring's transparency at the dim end: still clearly lit beside a ring at rest
		-- (Kit.Display.RingRestTransparency)
	}
	return Kit.Events
end
