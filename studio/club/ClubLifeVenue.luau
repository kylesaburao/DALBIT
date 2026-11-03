--!strict
-- One show venue as the club's crowd sees it (brief 41 item 21, docs/detail-notes/show-control/venues.md section 5):
-- the names, music and Claims keys the ClubLife modules read for that venue, made from its Kit.ShowVenues entry. Pure
-- Luau: no Roblox API and no requires; the caller passes the entry and the values the entry can't hold, so the offline
-- test (studio/club/tests/clublifevenue.luau) builds two venues side by side. Owns no state: a Venue is frozen.
--
--   ClubLifeVenue.new(o) -> (Venue?, string?)
--       -- the venue of o.entry (a Kit.ShowVenues entry), or nil and the reason when the entry lacks what the crowd
--       -- needs (its Names; its Zone's playlist in o.sound; a Configuration name: Names.Config, else o.defaultConfig
--       -- for o.defaultVenue alone, so two venues never publish on one Configuration). o:
--       --   entry          -- the Kit.ShowVenues entry
--       --   sound          -- Kit.Sound (Playlists and Party: the entry's Zone and Lists keys)
--       --   defaultVenue   -- VenueNames.Default, the venue whose Configuration is defaultConfig
--       --   defaultConfig  -- ClubNames.Inst.ClubLife, the Configuration every client reads ECLIPSE's values from
--       --   seatZone       -- the path under Workspace.Dalbit.Building to the zone holding the venue's seats
--       --   claimKey, kinds -- ClubSpots.claimKey and ClubSpots.KIND: the Claims keys' one format
-- A Venue:
--   id                -- its Kit.ShowVenues key
--   zone, player      -- its music zone (Kit.Sound's) and the zone player's name there (the zone playlist's first key)
--   lists             -- its club set's track keys, then its hard set's when it has one (Lists.Club, Lists.Hard)
--   beat              -- its shared beat's semantic values: energyStep, maxLate (its Beat's EnergyStep, MaxLate)
--   names.crowd       -- the Workspace folder of its bodies (Names.Crowd)
--   names.config      -- the ReplicatedStorage Configuration of its client values
--   names.event       -- its event folder in ServerStorage: { folder, event, count } (Names.Event)
--   names.inVenue     -- the LocalPlayer attribute true inside it (Names.InVenue)
--   names.seatZone    -- the Building path to its seats' zone
--   keys.pit(i), keys.vip(i) -- its pit and VIP spots' Claims keys (claimKey with its id)
-- Mirror of studio/club/ClubLifeVenue.luau in the project folder.

export type EventNames = { folder: string, event: string, count: string }
export type Names = {
	crowd: string,
	config: string,
	event: EventNames,
	inVenue: string,
	seatZone: { string },
}
export type Keys = { pit: (number) -> string, vip: (number) -> string }
export type Venue = {
	id: string,
	zone: string,
	player: string,
	lists: { { string } },
	beat: { energyStep: number, maxLate: number },
	names: Names,
	keys: Keys,
}
-- the parts of a Kit.ShowVenues entry the crowd reads
export type Entry = {
	Id: string,
	Zone: string,
	Lists: { Club: string, Hard: string? },
	Beat: { EnergyStep: number, MaxLate: number },
	Names: { Crowd: string, Event: EventNames, InVenue: string, Config: string? }?,
}
export type Sound = { Playlists: { [string]: { string } }, Party: { [string]: { string } } }
export type Opts = {
	entry: Entry,
	sound: Sound,
	defaultVenue: string,
	defaultConfig: string,
	seatZone: { string },
	claimKey: (venue: string, kind: string, i: number) -> string,
	kinds: { Pit: string, Vip: string },
}

local MODULE = "ClubLifeVenue: "

local ClubLifeVenue = {}

-- the club set's tracks, then the hard set's when the entry names one; nil and the reason when a list is missing
local function listsOf(entry: Entry, sound: Sound): ({ { string } }?, string?)
	local club = sound.Playlists[entry.Lists.Club]
	if club == nil then
		return nil, MODULE .. entry.Id .. "'s Lists.Club names no Kit.Sound.Playlists list"
	end
	local lists = { club }
	local hardKey = entry.Lists.Hard
	if hardKey ~= nil then
		local hard = sound.Party[hardKey]
		if hard == nil then
			return nil, MODULE .. entry.Id .. "'s Lists.Hard names no Kit.Sound.Party list"
		end
		table.insert(lists, hard)
	end
	return table.freeze(lists), nil
end

function ClubLifeVenue.new(o: Opts): (Venue?, string?)
	local entry = o.entry
	local id = entry.Id
	local given = entry.Names
	if given == nil then
		return nil, MODULE .. id .. " has no Names (its crowd folder, event folder and in-venue attribute)"
	end
	local config = given.Config
	if config == nil and id == o.defaultVenue then
		config = o.defaultConfig
	end
	if config == nil then
		return nil, MODULE .. id .. " has no Names.Config (only the default venue publishes on the clients' own)"
	end
	local zoneList = o.sound.Playlists[entry.Zone]
	if zoneList == nil or zoneList[1] == nil then
		return nil, MODULE .. id .. "'s Zone has no Kit.Sound.Playlists list to name its player"
	end
	local lists, why = listsOf(entry, o.sound)
	if lists == nil then
		return nil, why
	end
	local claimKey, kinds = o.claimKey, o.kinds
	local venue: Venue = {
		id = id,
		zone = entry.Zone,
		player = zoneList[1],
		lists = lists,
		beat = table.freeze({ energyStep = entry.Beat.EnergyStep, maxLate = entry.Beat.MaxLate }),
		names = table.freeze({
			crowd = given.Crowd,
			config = config,
			event = given.Event,
			inVenue = given.InVenue,
			seatZone = table.freeze(table.clone(o.seatZone)),
		}),
		keys = table.freeze({
			pit = function(i: number): string
				return claimKey(id, kinds.Pit, i)
			end,
			vip = function(i: number): string
				return claimKey(id, kinds.Vip, i)
			end,
		}),
	}
	return table.freeze(venue), nil
end

return table.freeze(ClubLifeVenue)
