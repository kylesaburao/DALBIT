--!strict
-- ECLIPSE's room settings as the room values every venue's Room builder shares (brief 41 items 19 to 21; brief 42
-- answers 143 and 144: the stadium's show runs on ECLIPSE's settings): the RoomShow values that come from
-- Kit.ClubLife.Show and Kit.ClubLife.Rave rather than from a venue's rig, so EclipseRoom and SeoulRoom build them in one
-- place. Pure Luau, no Roblox API and no state: the caller passes Kit in.
--   RoomSettings.room(kit, warn, rig) -> VenueTrack.RoomVenue
--     the venue's room values: rig's own records (rig.projectors, rig.domains, rig.emitters, rig.zones) with these,
--     each from kit.ClubLife, its Show the venue's own rig.show where set (nil: Kit.ClubLife.Show):
--     rows        each scene's room row by Show/ShowNames.SceneId, from Show.Rooms (keyed by SceneId field name), every
--                 string narrowed through Show/RoomNames; a row naming a value RoomNames lacks, or a key that is no
--                 SceneId field name or is BASELINE (brief 41 answer 19: today's room), is left out, warned
--     semantic    Show.Semantic's EnergyStep and MaxLate, and the accent policy of the rave's Event level (Rave.Levels
--                 .Event: its Accent the base, its DropAccent from each drop to the first phrase start at least
--                 Rave.DropMinBeats after it, the whole room in DropAccent through a peak drop's first
--                 Rave.PeakRedBeats beats), the accents by RoomSettings.Accents; the renderers paint the frame's own
--                 RaveFrame accent, so this policy shapes the generators' roles only
--     lasers      rig.projectors and Show.Lasers
--     arch        rig.domains and Show.Arch
--     events      rig.emitters and each event family's params from Show.Events, each burst as long as ECLIPSE's
--                 renderer's (ClubBlastsConfig's Co2 and Confetti Seconds; sparks take the jets'); a family whose
--                 values name no event-row family or sequence is left out, warned
--     flash, flashTolerance  Show.Flash: MaxRate, Window, ClusterWindow, Rank by RoomNames.RoomFamily field name, and
--                 Tolerance
--     beatsPerBar Rave.BarBeats
--     atmosphere(trackKey, clock)  rig.zones, RoomHaze.params of Show.Atmosphere keyed by the track, the bar starts
--                 (clock.downbeats) as the puff beats (Show.Atmosphere.Puffs: an eligible bar start puffs)
--   RoomSettings.Accents: the rave's accent names (ClubRave.VIOLET, RED) as the room's accents (A, B)
-- Test: studio/club/tests/show/eclipse_room.luau and studio/club/tests/show/seoul_room.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.RoomSettings. Mirror of studio/club/client/RoomSettings.luau.
local ClubBlastsConfig = require("./ClubBlastsConfig")
local ClubRave = require("./ClubRave")
local RoomHaze = require("./RoomHaze")
local RoomNames = require("./Show/RoomNames")
local RoomShow = require("./Show/RoomShow")
local RoomTypes = require("./Show/RoomTypes")
local ShowNames = require("./Show/ShowNames")
local ShowTypes = require("./Show/ShowTypes")
local VenueTrack = require("./VenueTrack")

type SceneId = ShowTypes.SceneId
type RoomRow = RoomTypes.RoomRow
type RoomAccent = RoomTypes.RoomAccent
type EventFamily = RoomTypes.EventFamily
type EventSequence = RoomTypes.EventSequence

-- one scene's rows as Kit writes them (Show/RoomNames' values as strings)
export type RowInput = {
	laser: {
		look: string,
		relationship: string,
		periodBeats: number,
		activeShare: number,
		rapid: RoomTypes.LaserRapid?,
		calm: boolean?,
	},
	arch: { field: string, intensity: number, periodBeats: number },
	atmosphere: { preset: string, multiplier: number, responseSeconds: number },
	events: { jets: string, confetti: string, sparks: string },
}
export type EventInput = {
	Cooldown: number,
	Cap: number,
	Sequences: { string },
	Stagger: number,
	MinIntensity: number,
	MaxLate: number,
	Flash: boolean,
	Priority: number,
}

-- the Kit.ClubLife.Show values the room reads
export type ShowInput = {
	Rooms: { [string]: RowInput },
	Lasers: RoomTypes.LaserParams,
	Arch: RoomTypes.ArchParams,
	Atmosphere: RoomHaze.AtmosphereInput,
	Semantic: { EnergyStep: number, MaxLate: number },
	Events: { [string]: EventInput },
	Flash: {
		MaxRate: number,
		Window: number,
		ClusterWindow: number,
		Tolerance: number,
		Rank: { [string]: number },
	},
}

-- the Kit.ClubLife.Rave values the room reads
export type RaveInput = {
	BarBeats: number,
	DropMinBeats: number,
	PeakRedBeats: number,
	Levels: { Event: { Accent: string, DropAccent: string, DropPhrases: number } },
}

-- the Kit values the room reads
export type KitInput = { ClubLife: { Show: ShowInput, Rave: RaveInput } }

-- a venue's own room records: its laser projectors, architecture domains, event emitters and atmosphere zones, and its
-- own Show values where it has them
export type Rig = {
	projectors: { RoomTypes.Projector },
	domains: { RoomTypes.ArchDomain },
	emitters: RoomTypes.EventEmitters,
	zones: { RoomTypes.AtmosphereZone },
	show: ShowInput?,
}

export type Warn = (message: string) -> ()

local MODULE = "RoomSettings"

local RoomSettings = {}

local ACCENTS: { [string]: RoomAccent } = {
	[ClubRave.VIOLET] = RoomNames.Accent.AccentA,
	[ClubRave.RED] = RoomNames.Accent.AccentB,
}
RoomSettings.Accents = table.freeze(ACCENTS)

-- each Show/RoomNames table's values as a map from each value to itself, to narrow Kit's strings (each cloned under its
-- union first: a frozen record's values iterate untyped)
local LOOKS: { [string]: RoomTypes.LaserLook } = {}
for _, v: RoomTypes.LaserLook in table.clone(RoomNames.LaserLook) :: { [string]: RoomTypes.LaserLook } do
	LOOKS[v] = v
end
local RELATIONSHIPS: { [string]: RoomTypes.Relationship } = {}
for _, v: RoomTypes.Relationship in table.clone(RoomNames.Relationship) :: { [string]: RoomTypes.Relationship } do
	RELATIONSHIPS[v] = v
end
local FIELDS: { [string]: RoomTypes.ArchField } = {}
for _, v: RoomTypes.ArchField in table.clone(RoomNames.ArchField) :: { [string]: RoomTypes.ArchField } do
	FIELDS[v] = v
end
local PRESETS: { [string]: RoomTypes.AtmospherePreset } = {}
for _, v: RoomTypes.AtmospherePreset in
	table.clone(RoomNames.AtmospherePreset) :: { [string]: RoomTypes.AtmospherePreset }
do
	PRESETS[v] = v
end
local PERMISSIONS: { [string]: RoomTypes.EventPermission } = {}
for _, v: RoomTypes.EventPermission in table.clone(RoomNames.EventPermission) :: { [string]: RoomTypes.EventPermission } do
	PERMISSIONS[v] = v
end
local SEQUENCES: { [string]: EventSequence } = {}
for _, v: EventSequence in table.clone(RoomNames.EventSequence) :: { [string]: EventSequence } do
	SEQUENCES[v] = v
end
local SCENES: { [string]: SceneId } = table.clone(ShowNames.SceneId)
local FAMILIES: { [string]: RoomTypes.RoomFamily } = table.clone(RoomNames.RoomFamily)
local EVENT_FAMILIES: { [string]: EventFamily } = table.clone(RoomNames.EventFamily)

-- one Kit row as a RoomRow, nil when it names a value RoomNames lacks
local function rowOf(r: RowInput): RoomRow?
	local l, a, at, e = r.laser, r.arch, r.atmosphere, r.events
	local look: RoomTypes.LaserLook? = LOOKS[l.look]
	local rel: RoomTypes.Relationship? = RELATIONSHIPS[l.relationship]
	local field: RoomTypes.ArchField? = FIELDS[a.field]
	local preset: RoomTypes.AtmospherePreset? = PRESETS[at.preset]
	local jets: RoomTypes.EventPermission? = PERMISSIONS[e.jets]
	local confetti: RoomTypes.EventPermission? = PERMISSIONS[e.confetti]
	local sparks: RoomTypes.EventPermission? = PERMISSIONS[e.sparks]
	if
		look == nil
		or rel == nil
		or field == nil
		or preset == nil
		or jets == nil
		or confetti == nil
		or sparks == nil
	then
		return nil
	end
	return {
		laser = {
			look = look,
			relationship = rel,
			periodBeats = l.periodBeats,
			activeShare = l.activeShare,
			rapid = l.rapid,
			calm = l.calm,
		},
		arch = { field = field, intensity = a.intensity, periodBeats = a.periodBeats },
		atmosphere = { preset = preset, multiplier = at.multiplier, responseSeconds = at.responseSeconds },
		events = { jets = jets, confetti = confetti, sparks = sparks },
	}
end

local function rowsOf(rooms: { [string]: RowInput }, warn: Warn): { [SceneId]: RoomRow }
	local out: { [SceneId]: RoomRow } = {}
	for name, r in rooms do
		local scene: SceneId? = SCENES[name]
		local row = if scene ~= nil and scene ~= ShowNames.SceneId.Baseline then rowOf(r) else nil
		if scene ~= nil and row ~= nil then
			out[scene] = row
		else
			warn(
				MODULE
					.. ": a room row is no scene's, BASELINE's, or names a value Show/RoomNames lacks; left out: "
					.. name
			)
		end
	end
	return out
end

local function semanticOf(kit: KitInput, show: ShowInput, warn: Warn): RoomTypes.SemanticParams
	local rave, s = kit.ClubLife.Rave, show.Semantic
	local level = rave.Levels.Event
	local base: RoomAccent? = ACCENTS[level.Accent]
	local drop: RoomAccent? = ACCENTS[level.DropAccent]
	if level.DropPhrases ~= 1 then
		warn(MODULE .. ": the Event level's DropPhrases isn't 1; the room's drop accent holds one phrase")
	end
	if base == nil or drop == nil then
		warn(MODULE .. ": the Event level's accents aren't the rave's; the room's semantic stream has no accent")
		return { energyStep = s.EnergyStep, maxLate = s.MaxLate }
	end
	return {
		energyStep = s.EnergyStep,
		maxLate = s.MaxLate,
		accent = {
			base = base,
			drop = drop,
			dropMinBeats = rave.DropMinBeats,
			peakAllBeats = rave.PeakRedBeats,
			peakAll = drop,
		},
	}
end

-- one family's params, nil when a sequence names a value RoomNames lacks
local function familyOf(e: EventInput, duration: number): RoomTypes.EventFamilyParams?
	local sequences: { EventSequence } = {}
	for _, name in e.Sequences do
		local s: EventSequence? = SEQUENCES[name]
		if s == nil then
			return nil
		end
		table.insert(sequences, s)
	end
	return {
		cooldown = e.Cooldown,
		cap = e.Cap,
		sequences = sequences,
		stagger = e.Stagger,
		duration = duration,
		minIntensity = e.MinIntensity,
		maxLate = e.MaxLate,
		flash = e.Flash,
		priority = e.Priority,
	}
end

local function eventParamsOf(show: ShowInput, warn: Warn): RoomTypes.EventParams
	local F = RoomNames.EventFamily
	local co2, confetti = ClubBlastsConfig.Co2, ClubBlastsConfig.Confetti
	local seconds: { [EventFamily]: number } =
		{ [F.Jets] = co2.Seconds, [F.Confetti] = confetti.Seconds, [F.Sparks] = co2.Seconds }
	local params: RoomTypes.EventParams = {}
	for name, e in show.Events do
		local family: EventFamily? = EVENT_FAMILIES[name]
		local duration = if family ~= nil then seconds[family] else nil
		local p = if duration ~= nil then familyOf(e, duration) else nil
		if family ~= nil and p ~= nil then
			params[family] = p
		else
			warn(MODULE .. ": an event family's values name no event-row family or sequence; left out: " .. name)
		end
	end
	return params
end

local function flashOf(show: ShowInput): RoomTypes.FlashParams
	local f = show.Flash
	local rank: RoomTypes.FlashRank = {}
	for name: string, family: RoomTypes.RoomFamily in FAMILIES do
		local r = f.Rank[name]
		if r ~= nil then
			rank[family] = r
		end
	end
	return { maxRate = f.MaxRate, window = f.Window, clusterWindow = f.ClusterWindow, rank = rank }
end

function RoomSettings.room(kit: KitInput, warn: Warn, rig: Rig): VenueTrack.RoomVenue
	local show: ShowInput = if rig.show ~= nil then rig.show else kit.ClubLife.Show
	local zones, atmosphere = rig.zones, show.Atmosphere
	return {
		rows = rowsOf(show.Rooms, warn),
		semantic = semanticOf(kit, show, warn),
		lasers = { projectors = rig.projectors, params = show.Lasers },
		arch = { domains = rig.domains, params = show.Arch },
		events = { emitters = rig.emitters, params = eventParamsOf(show, warn) },
		flash = flashOf(show),
		flashTolerance = show.Flash.Tolerance,
		beatsPerBar = kit.ClubLife.Rave.BarBeats,
		atmosphere = function(trackKey: string, clock: RoomTypes.BeatClock): RoomShow.AtmosphereConfig
			return { zones = zones, params = RoomHaze.params(atmosphere, trackKey), puffBeats = clock.downbeats }
		end,
	}
end

return table.freeze(RoomSettings)
