--!strict
-- The MOON disc's look (README section 30; MoonRules.disc), on its EdgeDisc: lit while the panel is open; at rest it
-- breathes (BreathePeriod), and pulses (PulsePeriod) while something is new: an event is on
-- (ReplicatedStorage.DalbitSky.SkyEvent on SkySync, or a venue's own event, MoonVenueEvents) or the welcome runs (State's welcome, once a session:
-- PulseBreaths breaths of Kit.MoonPanel's PulsePeriod). EdgeDisc holds it still while the player's reduce motion is on.
--   MoonRing.new(disc, state, V, sync, venues) -> Ring
--       disc the panel's EdgeDisc, state MoonHudState's (its open), V Kit.MoonPanel by name, sync
--       ReplicatedStorage.SkySync (SkyEvent reads whether an event is on from it), venues MoonVenueEvents'
--   ring.update()       the disc's look now (on the panel's opening and closing)
--   ring.welcome()      the welcome's pulse, once a session
--   ring.connections    its signal connections (SkyEvent.changed, venues.watch), for the script's lifetime
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonRing. Mirror of studio/player/client/MoonRing.luau in the project
-- folder.
local SkyEvent = require("../DalbitSky/SkyEvent")
local EdgeDisc = require("./EdgeDisc")
local HudNames = require("./HudNames")
local MoonHudState = require("./MoonHudState")
local MoonRules = require("./MoonRules")
local MoonVenueEvents = require("./MoonVenueEvents")

local MoonRing = {}

export type Ring = {
	update: () -> (),
	welcome: () -> (),
	connections: { RBXScriptConnection },
}

local MOTION = MoonRules.Motion
-- MoonRules.disc's motion as EdgeDisc's
local DISC_MOTION: { [string]: HudNames.Motion } = {
	[MOTION.Still] = HudNames.Motion.Still,
	[MOTION.Breathe] = HudNames.Motion.Breathe,
	[MOTION.Pulse] = HudNames.Motion.Pulse,
}
local STILL = false -- reduce motion: EdgeDisc follows the player's attribute itself

function MoonRing.new(
	disc: EdgeDisc.Disc,
	state: MoonHudState.State,
	V: any,
	sync: Instance,
	venues: MoonVenueEvents.Venues
): Ring
	local welcomeEnds = -math.huge -- os.clock when the welcome pulse ends
	local welcomed = false

	local r = {} :: Ring
	function r.update()
		local eventOn = SkyEvent.on(sync) or venues.anyOn()
		local lit, motion = MoonRules.disc(state.open, eventOn, os.clock() < welcomeEnds, STILL)
		EdgeDisc.lit(disc, lit)
		EdgeDisc.motion(disc, DISC_MOTION[motion])
	end
	function r.welcome()
		if welcomed then
			return
		end
		welcomed = true
		local now = os.clock()
		welcomeEnds = MoonRules.welcomeUntil(now, V)
		task.delay(welcomeEnds - now, r.update)
		r.update()
	end
	r.connections = { SkyEvent.changed(sync, r.update) }
	venues.watch(r.connections, r.update)
	r.update()
	return r
end

return table.freeze(MoonRing)
