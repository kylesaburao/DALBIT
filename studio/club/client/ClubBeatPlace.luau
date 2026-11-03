--!strict
-- ClubBeatPlace: the clients' shared-beat sources (brief 41 item 20), thin glue over the pure ClubBeat: one
-- ClubBeat.Source per venue, built on first use from the place's values, so the camera shake, the bounce, DjGear and
-- players' dances share one per venue instead of each building its own.
--   ClubBeatPlace.source(venue: string) -> ClubBeat.Source
--       the venue's source (a VenueNames id: VenueNames.Default, ECLIPSE, only), built once: tracks Show/TrackData; tempo each
--       track's published Tempo_<key> (the prefixes are Kit.Emotes', on ReplicatedStorage.DalbitPlayer.Emotes) (absent: ClubBeat takes BeatMap.meanBpm); beatsPerBar BarBeats; params
--       ShowBeatEnergyStep and ShowBeatMaxLate with no accent policy (ECLIPSE's Beat values, Kit.ShowVenues.eclipse.Beat, as its
--       Configuration publishes them, so a client needs no Kit); cues ClubBeat.parseCues of CueMap_<key> (each
--       unreadable entry warned once), all from the venue's published Configuration (ECLIPSE: ReplicatedStorage.ClubLife,
--       ClubLife's), which the first call waits for. An unknown venue is an error: the venues with a published
--       Configuration are this module's table.
-- State: the built sources by venue, owned here; only source reads or writes it.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubBeatPlace. Mirror of studio/club/client/ClubBeatPlace.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClubBeat = require("./ClubBeat")
local ClubClientNames = require("./ClubClientNames")
local ClubWarn = require("./ClubWarn")
local TrackData = require("./Show/TrackData")
local VenueNames = require("./VenueNames")

local N = ClubClientNames
local C = N.Config

-- each venue's published Configuration under ReplicatedStorage
local CONFIG_OF: { [string]: string } = table.freeze({
	[VenueNames.Default] = N.Inst.ClubLife,
})

local warnOnce = ClubWarn.new("ClubBeatPlace", warn)

-- the sources built so far, by venue (see the header)
local built: { [string]: ClubBeat.Source } = {}

-- a number attribute of config, or nil when it is not a number
local function numberOf(config: Instance, name: string): number?
	local value = config:GetAttribute(name)
	return if type(value) == "number" then value else nil
end

-- the per-track attributes' prefixes: Kit.Emotes' TempoPrefix and CueMapPrefix, published on
-- ReplicatedStorage.DalbitPlayer.Emotes
type Prefixes = { tempo: string, cueMap: string }

-- the venue's source over its Configuration and the prefixes (no yield)
local function build(venue: string, config: Instance, prefixes: Prefixes): ClubBeat.Source
	local tempo: { [string]: number } = {}
	for key in TrackData do
		local bpm = numberOf(config, prefixes.tempo .. key)
		if bpm ~= nil and bpm > 0 then
			tempo[key] = bpm
		end
	end
	local barBeats = numberOf(config, C.BarBeats)
	local energyStep = numberOf(config, C.ShowBeatEnergyStep)
	local maxLate = numberOf(config, C.ShowBeatMaxLate)
	if barBeats == nil or energyStep == nil or maxLate == nil then
		error("ClubBeatPlace: " .. venue .. "'s Configuration has no BarBeats, ShowBeatEnergyStep or ShowBeatMaxLate")
	end
	return ClubBeat.new({
		venue = venue,
		tracks = TrackData,
		tempo = tempo,
		beatsPerBar = barBeats,
		params = { energyStep = energyStep, maxLate = maxLate, accent = nil },
		cuesOf = function(key: string): { ClubBeat.Cue }?
			local map = config:GetAttribute(prefixes.cueMap .. key)
			local cues, bad = ClubBeat.parseCues(if type(map) == "string" then map else nil)
			for _, entry in bad do
				warnOnce("a cue entry the shared beat skips", venue .. " " .. key .. " '" .. entry .. "'")
			end
			return cues
		end,
	})
end

local ClubBeatPlace = {}

function ClubBeatPlace.source(venue: string): ClubBeat.Source
	local source = built[venue]
	if source ~= nil then
		return source
	end
	local configName = CONFIG_OF[venue]
	if configName == nil then
		error("ClubBeatPlace: no venue " .. venue)
	end
	local config = ReplicatedStorage:WaitForChild(configName)
	local emotes = ReplicatedStorage:WaitForChild(N.Inst.DalbitPlayer):WaitForChild(N.Inst.Emotes)
	local tempo, cueMap = emotes:GetAttribute(N.Emotes.TempoPrefix), emotes:GetAttribute(N.Emotes.CueMapPrefix)
	if type(tempo) ~= "string" or type(cueMap) ~= "string" then
		error("ClubBeatPlace: DalbitPlayer.Emotes has no TempoPrefix or CueMapPrefix")
	end
	-- another caller may have built it while this one waited
	local done = built[venue]
	if done ~= nil then
		return done
	end
	local made = build(venue, config, { tempo = tempo, cueMap = cueMap })
	built[venue] = made
	return made
end

return table.freeze(ClubBeatPlace)
