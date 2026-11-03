--!strict
-- The show venues' crowd levels, their pure rules (brief 42 answers 34, 36, 37, 49 and 50; README section 15): the
-- staff's setting per venue (AUTO, OFF, LOW, NIGHT, FULL), the level it resolves to, which event a venue follows, and
-- the names of the attributes on the venues' crowd Configuration (Kit.ShowCrowd: ReplicatedStorage.<folder>.<name>,
-- written only by ServerScriptService.DalbitSky.Sky through SkyVenueCrowd). Pure Luau on plain values, no Roblox API,
-- so the sky server, the STAFF panel, the show system's consumers (b4) and the offline test
-- (studio/sky/tests/venuecrowd.luau) read one set of rules. Every name and value comes in as Kit.ShowCrowd (Rules).
--   VenueCrowdRules.eventOn(venue, ownEvent, houseEvent) -> boolean
--     whether the venue's event is on: a venue with its own event (venue.ownEvent: the stadium) follows only that
--     (ownEvent == true, its Event_<id>), never the house's; any other venue follows the house's (SkySync's Event).
--   VenueCrowdRules.resolve(C, venue, setting, sky) -> string?
--     the level a setting resolves to (one of C.Level): Auto follows the clock, C.Clock.event while the venue's event
--     is on (eventOn), else C.Clock.night while the sky is dark (SkySync's NightDark), else C.Clock.day; any other
--     setting holds its own level (C.Holds). nil for a setting that is none of C.Setting's.
--   VenueCrowdRules.setting(C, value) -> string?   value if it is one of C.Setting's, else nil
--   VenueCrowdRules.settingAttribute(C, id), levelAttribute(C, id), eventAttribute(C, id) -> string
--     a venue's attributes on the Configuration: the staff's setting (Setting_<id>), the level in force (Level_<id>)
--     and, for a venue with its own event, whether it is on (Event_<id>, a boolean)
--   VenueCrowdRules.value(id, word) -> string   a VenueCrowd or VenueEvent request's value: "<id> <word>"
--   VenueCrowdRules.SEPARATOR   between a request value's id and its word
--   VenueCrowdRules.houseParty(party, venues) -> { [zone]: { string } }
--     the house event's party lists (Kit.Sound.Party) without the zones of the venues with their own event, so the
--     house's events and event nights never switch those venues' music
-- Types: Venue, Rules, Sky.
-- ModuleScript at ReplicatedStorage.DalbitSky.VenueCrowdRules. Mirror of studio/sky/client/VenueCrowdRules.luau in the
-- project folder.
local VenueCrowdRules = {}

-- a show venue (a Kit.ShowCrowd.Venues entry): its id in the attributes and requests, its music zone (a
-- Kit.Sound.Playlists key, which may not be placed yet), its label, and whether it has its own event
export type Venue = { id: string, zone: string, label: string, ownEvent: boolean }

-- Kit.ShowCrowd's names and values
export type Rules = {
	folder: string,
	name: string,
	order: { string },
	default: string,
	autoFormat: string,
	Venues: { Venue },
	settingPrefix: string,
	levelPrefix: string,
	eventPrefix: string,
	Setting: { Auto: string, Off: string, Low: string, Night: string, Full: string },
	Holds: { [string]: string },
	Clock: { day: string, night: string, event: string },
}

-- what Auto follows: whether the sky is dark, the house's event, and the venue's own event (nil where it has none)
export type Sky = { nightDark: boolean, houseEvent: boolean, ownEvent: boolean? }

VenueCrowdRules.SEPARATOR = " "

function VenueCrowdRules.eventOn(venue: Venue, ownEvent: boolean?, houseEvent: boolean): boolean
	if venue.ownEvent then
		return ownEvent == true
	end
	return houseEvent
end

function VenueCrowdRules.setting(C: Rules, value: unknown): string?
	if type(value) ~= "string" then
		return nil
	end
	for _, setting in C.Setting do
		if setting == value then
			return value
		end
	end
	return nil
end

function VenueCrowdRules.resolve(C: Rules, venue: Venue, setting: string, sky: Sky): string?
	if setting == C.Setting.Auto then
		if VenueCrowdRules.eventOn(venue, sky.ownEvent, sky.houseEvent) then
			return C.Clock.event
		elseif sky.nightDark then
			return C.Clock.night
		end
		return C.Clock.day
	end
	return C.Holds[setting]
end

function VenueCrowdRules.settingAttribute(C: Rules, id: string): string
	return C.settingPrefix .. id
end

function VenueCrowdRules.levelAttribute(C: Rules, id: string): string
	return C.levelPrefix .. id
end

function VenueCrowdRules.eventAttribute(C: Rules, id: string): string
	return C.eventPrefix .. id
end

function VenueCrowdRules.value(id: string, word: string): string
	return id .. VenueCrowdRules.SEPARATOR .. word
end

function VenueCrowdRules.houseParty(party: { [string]: { string } }, venues: { Venue }): { [string]: { string } }
	local own: { [string]: true } = {}
	for _, venue in venues do
		if venue.ownEvent then
			own[venue.zone] = true
		end
	end
	local out: { [string]: { string } } = {}
	for zone, keys in party do
		if own[zone] == nil then
			out[zone] = keys
		end
	end
	return out
end

return table.freeze(VenueCrowdRules)
