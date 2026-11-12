--!strict
-- One venue's pieces for DjGear (brief 46 item 53), thin glue over VenueHere, VenueMusic, ClubBeatPlace and VenueSets.
--   DjGearVenue.new(id, deps) -> Gear
--       -- id a venue with a published Configuration (an error while it hasn't arrived); deps: eventOn (ECLIPSE's event,
--       -- DancePlay.eventOf's), scope (holds the music reader's connections), warn (a ClubWarn). May yield (the music and
--       -- the source), so a caller runs it in its own thread (VenueSets). DalbitSky must have arrived before the first
--       -- require: DancePlay.eventOf's own require waits for it. No shared beat source is warned, and the DJs keep the cue
--       -- map's tempo
--   Gear.id, .config                  -- the venue and its Configuration
--   Gear.times                        -- the gear animations' times its deck DJ plans with: ECLIPSE's DjGearTimes; any
--                                     -- other venue's DjPlan.atStand of them (the gear in front of the DJ's stand)
--   Gear.song                         -- its song (VenueMusic.song's reader, over deps.scope and deps.warn): the house
--                                     -- AudioPlayer's, or the deck on air while a player DJ holds the venue's music
--   Gear.source                       -- its shared beat source (ClubBeatPlace.source), nil when it could not be made
--   Gear.hyped(key) -> boolean        -- the bounce's rule: ECLIPSE DanceTempo.hyped on its event; any other a key of its own
--                                     -- hard set (VenueSets.hardOf) or its own event (VenueSets.eventOf)
--   Gear.cues, .beatless              -- DjGear's per-venue caches: each track's parsed cues, the keys warned of no Track
-- State: each Gear's own.
-- ModuleScript at ReplicatedStorage.DalbitClub.DjGearVenue. Mirror of studio/club/client/DjGearVenue.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClubBeat = require("./ClubBeat")
local ClubBeatPlace = require("./ClubBeatPlace")
local ClubCues = require("./ClubCues")
local ClubMusic = require("./ClubMusic")
local ClubWarn = require("./ClubWarn")
local DanceTempo = require("./DanceTempo")
local DjPlan = require("./DjPlan")
local VenueHere = require("./VenueHere")
local VenueMusic = require("./VenueMusic")
local VenueNames = require("./VenueNames")
local VenueSets = require("./VenueSets")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local VenueCrowdRules = require("../DalbitSky/VenueCrowdRules")

local TIMES: DjPlan.Times = require("./DjGearTimes")

export type Deps = { eventOn: () -> boolean, scope: Scope.Scope, warn: ClubWarn.Warner }
export type Gear = {
	id: string,
	config: Configuration,
	times: DjPlan.Times,
	song: ClubMusic.Song,
	source: ClubBeat.Source?,
	hyped: (key: string?) -> boolean,
	cues: { [string]: { ClubCues.Cue } },
	beatless: { [string]: boolean },
}

local DjGearVenue = {}

-- whether a key is in the venue's hyped set, by the header's rule
local function hypedOf(id: string, deps: Deps): (key: string?) -> boolean
	if id == VenueNames.Default then
		return function(key: string?): boolean
			return DanceTempo.hyped(deps.eventOn(), key)
		end
	end
	local hard = VenueSets.hardOf(Kit.ShowVenues[id], Kit.Sound.Party)
	local attribute = VenueCrowdRules.eventAttribute(Kit.ShowCrowd, id)
	return function(key: string?): boolean
		return DanceTempo.hyped(VenueSets.eventOf(ReplicatedStorage, Kit.ShowCrowd, attribute, deps.warn), key, hard)
	end
end

function DjGearVenue.new(id: string, deps: Deps): Gear
	local config = VenueHere.config(id)
	if config == nil then
		error("its Configuration has not arrived")
	end
	local ok, source = pcall(ClubBeatPlace.source, id)
	if not ok then
		deps.warn("no shared beat source: the DJs keep the cue map's tempo", id .. ": " .. tostring(source))
	end
	return {
		id = id,
		config = config,
		times = if id == VenueNames.Default then TIMES else DjPlan.atStand(TIMES),
		song = VenueMusic.song(id, deps.scope, deps.warn),
		source = if ok then source else nil,
		hyped = hypedOf(id, deps),
		cues = {},
		beatless = {},
	}
end

return table.freeze(DjGearVenue)
