--!strict
-- A show venue's client values on its Configuration (brief 46 item 42): the tracks' tempos and cue maps every venue
-- publishes (ClubLifeSetup calls tracks' writer for ECLIPSE), and the whole Configuration of a venue other than ECLIPSE,
-- whose readers are the clients (ClubBeatPlace, VenueHere). The values are pure (no Roblox API, the deps passed in), so
-- the offline test (studio/club/tests/venueconfig.luau) runs them on the real Kit and SeoulPlan; publishTracks and
-- publish are the thin glue. Owns no state. deps is ClubLifeDeps (Kit, ClubNames, CueMaps, TrackData, BeatMap).
--
--   VenueConfig.tracks(lists, deps) -> (attributes, warnings)
--       -- each track on lists (a venue's lists): CueMap_<key> (Kit.ClubLife.CueMapAttribute) from CueMaps.resolve: its
--       -- hand map (Kit.ClubLife.Cues), else its analysis's cues (TrackData), else ""; and Tempo_<key>
--       -- (Kit.ClubLife.TempoAttribute) where Kit.ClubLife.Tempo has none (Kit's are Client entries): BeatMap.meanBpm of
--       -- its TrackData, so a track with neither has no tempo attribute, which the B2B reads as none. warnings: CueMaps'
--       -- lines and one per track whose beat knots give no tempo
--   VenueConfig.anims(deps) -> attributes
--       -- one Anim_<Name> (ClubNames.AnimPrefix) per Kit.ClubLife.Anim id, the same for every venue
--   VenueConfig.publishTracks(config, lists, deps)
--       -- tracks' and anims' attributes set on config, each warning warned
--   VenueConfig.overrides(entry) -> attributes
--       -- the Kit.ClubLife.Client entries a venue sets itself, by the entry's values (each field is the Client key and
--       -- the attribute's name; ECLIPSE's entry gives ECLIPSE's Client values): ShowBeatShake, ShowBeatDjs,
--       -- ShowBeatDancers, ShowBeatNpcs, ShowBeatEnergyStep and ShowBeatMaxLate from entry.Beat; ShakeClub, ShakePit and
--       -- ShakeRim from entry.Crowd.Shake; CrowdFolder from entry.Names.Crowd
--   VenueConfig.geometry(geometry, vectors, names) -> attributes
--       -- the geometry attributes clients read, by ClubNames.Geometry's names, in the venue's plate terms (Vector3s of
--       -- plan x, y and z, as ECLIPSE's ClubLife publishes them): a venue here is on the site, so its plate is the site's
--       -- plan (Kit.Site, the frame VenueHere gives every venue but ECLIPSE). ClubMin and ClubMax, the box of
--       -- geometry.Zone (VenueRun.geometry's, its z already raised by the entry's Base) ordered min to max; VestibuleMin
--       -- and VestibuleMax, an inverted box (the club's corners swapped), so ClubZone.inside and DanceHudLayout.inBox are
--       -- false everywhere and the venue has no vestibule; PitCenter, geometry.Floor.Centre; PitRadii, both axes its
--       -- OuterR. vectors: { vector3 (Vector3.new), vector2 (Vector2.new) }
--   VenueConfig.attributes(venue, entry, geometry, vectors, deps) -> (attributes, warnings)
--       -- the whole Configuration's attributes: every Kit.ClubLife.Client entry, then overrides, tracks, anims and geometry
--       -- over them
--   VenueConfig.publish(venue, geometry, deps) -> (() -> (), Configuration?)
--       -- makes ReplicatedStorage.<venue.names.config> (an old one removed first) from venue's Kit.ShowVenues entry;
--       -- returns the stop that removes it and the Configuration. A venue with no entry there or with no Names.Config of
--       -- its own (ECLIPSE, which ClubLifeSetup publishes) publishes nothing, warned, and its stop does nothing
--   VenueConfig.Reason.<r>   -- the warnings' reasons: NoEntry, NoConfig, NoTempo
-- Mirror of studio/club/VenueConfig.luau in the project folder.
local N = require("./ClubLifeNames")
local Venue = require("./ClubLifeVenue")
local VenueRun = require("./VenueRun")

local MODULE = "VenueConfig: "
local SERVICE = "ReplicatedStorage"

export type Attributes = { [string]: unknown }
export type BeatEntry = {
	Shake: boolean,
	Djs: boolean,
	Dancers: boolean,
	Npcs: boolean,
	EnergyStep: number,
	MaxLate: number,
}
-- the parts of a Kit.ShowVenues entry this module reads
export type Entry = {
	Beat: BeatEntry,
	Crowd: { Shake: { Club: number, Pit: number, Rim: number } },
	Names: { Crowd: string, Config: string? },
}
-- the world's constructors: the place's in publish, plain tables offline
export type Vectors = {
	vector3: (x: number, y: number, z: number) -> Vector3,
	vector2: (x: number, y: number) -> Vector2,
}
export type GeometryNames = {
	ClubMin: string,
	ClubMax: string,
	VestibuleMin: string,
	VestibuleMax: string,
	PitCenter: string,
	PitRadii: string,
}
-- the other folders' modules: each one's type from its fixed location (a type only, never run)
type Kit = typeof(require(game:GetService("ServerStorage").DalbitBuild.Kit))
type CueMaps = typeof(require(game:GetService("ReplicatedStorage").DalbitClub.CueMaps))
type TrackData = typeof(require(game:GetService("ReplicatedStorage").DalbitClub.Show.TrackData))
type BeatMap = typeof(require(game:GetService("ReplicatedStorage").DalbitClub.Show.BeatMap))
type ClubNames = typeof(require(game:GetService("ReplicatedStorage").DalbitClub.ClubNames))
-- what tracks reads from ClubLifeDeps
export type TrackDeps = { Kit: Kit, TrackData: TrackData, CueMaps: CueMaps, BeatMap: BeatMap }
-- what the whole Configuration reads from ClubLifeDeps besides tracks' (Kit's Client, ShowVenues and world)
export type Deps = TrackDeps & { ClubNames: ClubNames }

local VenueConfig = {}

VenueConfig.Reason = table.freeze({
	NoEntry = "the venue has no Kit.ShowVenues entry: no Configuration, so its clients get no beat and no zone",
	NoConfig = "the venue has no Names.Config of its own: nothing published",
	NoTempo = "has no Kit tempo and its beat knots give none",
})
local REASON = VenueConfig.Reason

function VenueConfig.tracks(lists: { { string } }, deps: TrackDeps): (Attributes, { string })
	local C = deps.Kit.ClubLife
	local attributes: Attributes = {}
	local maps, warnings = deps.CueMaps.resolve(lists, C.Cues, deps.TrackData, deps.CueMaps.params(C.Show.Cues))
	local lines = table.clone(warnings)
	for key, map in maps do
		attributes[C.CueMapAttribute .. key] = map
	end
	for _, list in lists do
		for _, key in list do
			local analysis = deps.TrackData[key]
			if C.Tempo[key] == nil and analysis ~= nil then
				local bpm = deps.BeatMap.meanBpm(analysis)
				local line = MODULE .. key .. " " .. REASON.NoTempo
				if bpm ~= nil then
					attributes[C.TempoAttribute .. key] = bpm
				elseif table.find(lines, line) == nil then
					table.insert(lines, line)
				end
			end
		end
	end
	return attributes, lines
end

function VenueConfig.anims(deps: Deps): Attributes
	local attributes: Attributes = {}
	for name, id in deps.Kit.ClubLife.Anim do
		attributes[deps.ClubNames.AnimPrefix .. name] = id
	end
	return attributes
end

function VenueConfig.publishTracks(config: Configuration, lists: { { string } }, deps: Deps)
	local attributes, lines = VenueConfig.tracks(lists, deps)
	for _, line in lines do
		warn(line)
	end
	for name, value in attributes do
		config:SetAttribute(name, value)
	end
	for name, value in VenueConfig.anims(deps) do
		config:SetAttribute(name, value)
	end
end

function VenueConfig.overrides(entry: Entry): Attributes
	local beat, shake = entry.Beat, entry.Crowd.Shake
	return {
		ShowBeatShake = beat.Shake,
		ShowBeatDjs = beat.Djs,
		ShowBeatDancers = beat.Dancers,
		ShowBeatNpcs = beat.Npcs,
		ShowBeatEnergyStep = beat.EnergyStep,
		ShowBeatMaxLate = beat.MaxLate,
		ShakeClub = shake.Club,
		ShakePit = shake.Pit,
		ShakeRim = shake.Rim,
		CrowdFolder = entry.Names.Crowd,
	}
end

function VenueConfig.geometry(geometry: VenueRun.Geometry, vectors: Vectors, names: GeometryNames): Attributes
	local zone, floor = geometry.Zone, geometry.Floor
	local a, b = zone.min, zone.max
	local lo = vectors.vector3(math.min(a.x, b.x), math.min(a.y, b.y), math.min(a.z, b.z))
	local hi = vectors.vector3(math.max(a.x, b.x), math.max(a.y, b.y), math.max(a.z, b.z))
	return {
		[names.ClubMin] = lo,
		[names.ClubMax] = hi,
		[names.VestibuleMin] = hi,
		[names.VestibuleMax] = lo,
		[names.PitCenter] = vectors.vector3(floor.Centre.x, floor.Centre.y, floor.Centre.z),
		[names.PitRadii] = vectors.vector2(floor.OuterR, floor.OuterR),
	}
end

function VenueConfig.attributes(
	venue: Venue.Venue,
	entry: Entry,
	geometry: VenueRun.Geometry,
	vectors: Vectors,
	deps: Deps
): (Attributes, { string })
	local attributes: Attributes = table.clone(deps.Kit.ClubLife.Client)
	for name, value in VenueConfig.overrides(entry) do
		attributes[name] = value
	end
	local tracks, lines = VenueConfig.tracks(venue.lists, deps)
	for name, value in tracks do
		attributes[name] = value
	end
	for name, value in VenueConfig.anims(deps) do
		attributes[name] = value
	end
	for name, value in VenueConfig.geometry(geometry, vectors, deps.ClubNames.Geometry) do
		attributes[name] = value
	end
	return attributes, lines
end

local function nothing() end

function VenueConfig.publish(venue: Venue.Venue, geometry: VenueRun.Geometry, deps: Deps): (() -> (), Configuration?)
	local entry: Entry? = deps.Kit.ShowVenues[venue.id]
	if entry == nil then
		warn(MODULE .. venue.id .. " " .. REASON.NoEntry)
		return nothing, nil
	end
	if entry.Names.Config == nil then
		warn(MODULE .. venue.id .. " " .. REASON.NoConfig)
		return nothing, nil
	end
	local vectors: Vectors = { vector3 = Vector3.new, vector2 = Vector2.new }
	local attributes, lines = VenueConfig.attributes(venue, entry, geometry, vectors, deps)
	for _, line in lines do
		warn(line)
	end
	local parent = game:GetService(SERVICE)
	local old = parent:FindFirstChild(venue.names.config)
	if old ~= nil then
		old:Destroy()
	end
	local config = Instance.new(N.Class.Configuration) :: Configuration
	config.Name = venue.names.config
	for name, value in attributes do
		config:SetAttribute(name, value)
	end
	config.Parent = parent
	return function()
		config:Destroy()
	end, config
end

return table.freeze(VenueConfig)
