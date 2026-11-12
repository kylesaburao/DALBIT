--!strict
-- The modules the club life uses (ClubLife, the club's crowd), required once here in the order ClubLife has always
-- required them, so the ClubLife modules share one copy, and the types of theirs the ClubLife modules name. Owns
-- nothing else: no state, no instances. The club's own modules (siblings in ServerScriptService.DalbitClub) are
-- required by string; the rest (Kit and Plan from ServerStorage.DalbitBuild, ReplicatedStorage.DalbitClub's shared
-- ones, the sound's Transport, ServerScriptService.DalbitNpcs' shared NPC modules) are each waited for by name
-- (ClubLifeNames.Module) and typed from their fixed location (a type only, never run). The first require of this
-- module yields until each is there. Owns no state: what a lookup or a source keeps is the venue's (ClubLifeState's).
--
--   ClubLifeDeps.Kit, .Plan                          -- the build's data
--   ClubLifeDeps.ClubLooks, .EventLooks, .B2B, .CueClock, .EarlyDjs, .GuestSet, .ClubDance, .ClubberLookData,
--   .RaveLookData                                    -- ServerScriptService.DalbitClub's
--   ClubLifeDeps.ClubNames, .ClubCues, .CueMaps, .DanceTempo, .GlassHold, .DjPlan, .DjGearTimes
--                                                    -- ReplicatedStorage.DalbitClub's (ClubNames: the club's shared
--                                                    -- names; CueMaps: each track's published cue map)
--   ClubLifeDeps.TrackData                           -- ReplicatedStorage.DalbitClub.Show.TrackData, the tracks'
--                                                    -- analyses (CueMaps' source for a track without a hand map)
--   ClubLifeDeps.ClubBeat, .BeatMap                  -- ReplicatedStorage.DalbitClub.ClubBeat (the club's shared beat)
--                                                    -- and Show.BeatMap (BeatMap.meanBpm: a track's own tempo)
--   ClubLifeDeps.sourceFor(venue: BeatVenue) -> BeatSource
--       -- one venue's ClubBeat source over its values (BeatVenue, below; no accent policy), its cuesOf
--       -- ClubBeat.parseCues of the track's published <cueMapAttribute><key> on ReplicatedStorage.<config>, read when
--       -- the source first builds that track: with that Configuration absent it warns (through venue.warn when given,
--       -- so a ClubWarn warner says it once for the venue, else per track) and the track has no peaks; a map's
--       -- unreadable entries are warned. A venue that publishes no cue maps gives no config: its tracks have no peaks,
--       -- with no warning
--   ClubLifeDeps.VenueNames                          -- ReplicatedStorage.DalbitClub.VenueNames (the show venues' names)
--   ClubLifeDeps.KeyedRandom, .ClubWarn              -- ReplicatedStorage.DalbitClub.Show.KeyedRandom (the keyed
--                                                    -- variation) and ClubWarn (a warning said once)
--   ClubLifeDeps.VenueCrowdRules                     -- ReplicatedStorage.DalbitSky.VenueCrowdRules (the venues'
--                                                    -- crowd level attributes)
--   ClubLifeDeps.Transport                           -- ReplicatedStorage.DalbitSound.Transport
--   ClubLifeDeps.BuildNames                          -- ServerStorage.DalbitBuild.BuildNames (a swing door's attributes)
--   ClubLifeDeps.BuildingFrame                       -- ServerStorage.DalbitBuild.BuildingFrame (the Building's frame's
--                                                    -- conversions, over Kit.Building)
--   ClubLifeDeps.NpcBody, .NpcWalk, .Claims, .HouseRules, .ClubSpots, .SeatGroups, .Clubbers
--                                                    -- ServerScriptService.DalbitNpcs'
--   ClubLifeDeps.LifeState                           -- ServerScriptService.DalbitNpcs.LifeState, read only: the doors
--                                                    -- the house holds open (held), for ClubLifeDoors
--   ClubLifeDeps.staffSpeech(lookup) -> StaffSpeech? -- ServerScriptService.DalbitNpcs.StaffSpeech (the staff's chat
--       -- bubbles), found on first use, not waited for, by the name the house life's LifeNames.Module gives it, and
--       -- kept in lookup (a venue's S.speech: { found, failed }) once found. nil while it is absent (looked for again
--       -- at the next call; ClubLifeSpeech warns once) and for good once its require fails (warned once here, with the
--       -- error, and not retried). Its first require waits on the folders the house life's LifeDeps waits on
-- A source keeps its own built tracks inside itself (ClubBeat.new's); each venue keeps its own (S.beatSource).
-- Types:
--   ClubLifeDeps.ClubCfg     -- Kit.ClubLife's
--   ClubLifeDeps.Clock       -- CueClock.Clock, a cue clock
--   ClubLifeDeps.EarlyState, .EarlyRng -- EarlyDjs.State and EarlyDjs.Rng
--   ClubLifeDeps.Request     -- GuestSet.Request, a guest set's request
--   ClubLifeDeps.Cues        -- a track's parsed cues (ClubCues.parse's)
--   ClubLifeDeps.Leg, .Point -- B2B.Leg (a leg under way) and B2B.Point (a route's point)
--   ClubLifeDeps.DjPlanCfg   -- DjPlan.Cfg's shape
--   ClubLifeDeps.BeatSource, .BeatTrack -- ClubBeat.Source and ClubBeat.Track (by typeof: the cast require hides them;
--                            -- a type only, never run)
--   ClubLifeDeps.SpeechLookup, .StaffSpeech -- staffSpeech's lookup (ClubLifeState's) and what it finds
--   ClubLifeDeps.BeatVenue   -- a venue's values for sourceFor
-- Mirror of studio/club/ClubLifeDeps.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Names = require("./ClubLifeNames")
local M = Names.Module

-- the other folders' modules: each one's type from its fixed location (never run)
type Kit = typeof(require(ServerStorage.DalbitBuild.Kit))
type Plan = typeof(require(ServerStorage.DalbitBuild.Plan))
type BuildNames = typeof(require(ServerStorage.DalbitBuild.BuildNames))
type BuildingFrame = typeof(require(ServerStorage.DalbitBuild.BuildingFrame))
type ClubNames = typeof(require(ReplicatedStorage.DalbitClub.ClubNames))
type ClubCues = typeof(require(ReplicatedStorage.DalbitClub.ClubCues))
type CueMaps = typeof(require(ReplicatedStorage.DalbitClub.CueMaps))
type TrackData = typeof(require(ReplicatedStorage.DalbitClub.Show.TrackData))
type ClubBeat = typeof(require(ReplicatedStorage.DalbitClub.ClubBeat))
type VenueNames = typeof(require(ReplicatedStorage.DalbitClub.VenueNames))
type KeyedRandom = typeof(require(ReplicatedStorage.DalbitClub.Show.KeyedRandom))
type ClubWarn = typeof(require(ReplicatedStorage.DalbitClub.ClubWarn))
type VenueCrowdRules = typeof(require(ReplicatedStorage.DalbitSky.VenueCrowdRules))
type BeatMap = typeof(require(ReplicatedStorage.DalbitClub.Show.BeatMap))
type Transport = typeof(require(ReplicatedStorage.DalbitSound.Transport))
type DanceTempo = typeof(require(ReplicatedStorage.DalbitClub.DanceTempo))
type GlassHold = typeof(require(ReplicatedStorage.DalbitClub.GlassHold))
type DjPlan = typeof(require(ReplicatedStorage.DalbitClub.DjPlan))
type DjGearTimes = typeof(require(ReplicatedStorage.DalbitClub.DjGearTimes))
type NpcBody = typeof(require(ServerScriptService.DalbitNpcs.NpcBody))
type NpcWalk = typeof(require(ServerScriptService.DalbitNpcs.NpcWalk))
type Claims = typeof(require(ServerScriptService.DalbitNpcs.Claims))
type HouseRules = typeof(require(ServerScriptService.DalbitNpcs.HouseRules))
type ClubSpots = typeof(require(ServerScriptService.DalbitNpcs.ClubSpots))
type SeatGroups = typeof(require(ServerScriptService.DalbitNpcs.SeatGroups))
type Clubbers = typeof(require(ServerScriptService.DalbitNpcs.Clubbers))
type LifeNames = typeof(require(ServerScriptService.DalbitNpcs.LifeNames))
type LifeState = typeof(require(ServerScriptService.DalbitNpcs.LifeState))
export type StaffSpeech = typeof(require(ServerScriptService.DalbitNpcs.StaffSpeech))

local DalbitBuild = ServerStorage:WaitForChild(M.DalbitBuild)
local Kit = require(DalbitBuild:WaitForChild(M.Kit)) :: Kit
local Plan = require(DalbitBuild:WaitForChild(M.Plan)) :: Plan
local BuildNames = require(DalbitBuild:WaitForChild(M.BuildNames)) :: BuildNames
local BuildingFrame = require(DalbitBuild:WaitForChild(M.BuildingFrame)) :: BuildingFrame
local ClubLooks = require("./ClubLooks")
local EventLooks = require("./EventLooks")
local B2B = require("./B2B")
local CueClock = require("./CueClock")
local EarlyDjs = require("./EarlyDjs")
local GuestSet = require("./GuestSet")
local Shared = ReplicatedStorage:WaitForChild(M.DalbitClub)
local ClubNames = require(Shared:WaitForChild(M.ClubNames)) :: ClubNames
local ClubCues = require(Shared:WaitForChild(M.ClubCues)) :: ClubCues
local CueMaps = require(Shared:WaitForChild(M.CueMaps)) :: CueMaps
local ShowFolder = Shared:WaitForChild(M.Show)
local TrackData = require(ShowFolder:WaitForChild(M.TrackData)) :: TrackData
local BeatMap = require(ShowFolder:WaitForChild(M.BeatMap)) :: BeatMap
local ClubBeat = require(Shared:WaitForChild(M.ClubBeat)) :: ClubBeat
local VenueNames = require(Shared:WaitForChild(M.VenueNames)) :: VenueNames
local KeyedRandom = require(ShowFolder:WaitForChild(M.KeyedRandom)) :: KeyedRandom
local ClubWarn = require(Shared:WaitForChild(M.ClubWarn)) :: ClubWarn
local VenueCrowdRules =
	require(ReplicatedStorage:WaitForChild(Names.Inst.DalbitSky):WaitForChild(M.VenueCrowdRules)) :: VenueCrowdRules
local Transport = require(ReplicatedStorage:WaitForChild(M.DalbitSound):WaitForChild(M.Transport)) :: Transport
local ClubDance = require("./ClubDance")
local DanceTempo = require(Shared:WaitForChild(M.DanceTempo)) :: DanceTempo
local GlassHold = require(Shared:WaitForChild(M.GlassHold)) :: GlassHold
local DjPlan = require(Shared:WaitForChild(M.DjPlan)) :: DjPlan
local DjGearTimes = require(Shared:WaitForChild(M.DjGearTimes)) :: DjGearTimes
local ClubberLookData = require("./ClubberLookData")
local RaveLookData = require("./RaveLookData")
local DalbitNpcs = ServerScriptService:WaitForChild(M.DalbitNpcs)
local NpcBody = require(DalbitNpcs:WaitForChild(M.NpcBody)) :: NpcBody
local NpcWalk = require(DalbitNpcs:WaitForChild(M.NpcWalk)) :: NpcWalk
local Claims = require(DalbitNpcs:WaitForChild(M.Claims)) :: Claims
local HouseRules = require(DalbitNpcs:WaitForChild(M.HouseRules)) :: HouseRules
local ClubSpots = require(DalbitNpcs:WaitForChild(M.ClubSpots)) :: ClubSpots
local SeatGroups = require(DalbitNpcs:WaitForChild(M.SeatGroups)) :: SeatGroups
local Clubbers = require(DalbitNpcs:WaitForChild(M.Clubbers)) :: Clubbers
local LifeNames = require(DalbitNpcs:WaitForChild(M.LifeNames)) :: LifeNames
local LifeState = require(DalbitNpcs:WaitForChild(M.LifeState)) :: LifeState

-- the staff speech's lookup (a venue's S.speech)
export type SpeechLookup = { found: StaffSpeech?, failed: boolean }

-- the staff's speech, required on first use: nil while the module is absent, and for good once its require fails
local function staffSpeech(lookup: SpeechLookup): StaffSpeech?
	if lookup.found ~= nil or lookup.failed then
		return lookup.found
	end
	local child = DalbitNpcs:FindFirstChild(LifeNames.Module.StaffSpeech)
	if child == nil or not child:IsA(Names.Class.ModuleScript) then
		return nil
	end
	local ok, result = pcall(require, child)
	if not ok then
		lookup.failed = true
		warn("ClubLifeDeps: the staff's speech failed to load, so the DJs say no lines: " .. tostring(result))
		return nil
	end
	lookup.found = result :: StaffSpeech
	return lookup.found
end

type BeatCues = typeof((ClubBeat.parseCues(nil)))

-- one venue's values for its beat source: its name, its tracks' analyses and hand tempos, its bar, its semantic
-- params, where its cue maps are published (the Configuration under ReplicatedStorage and the attribute prefix; a venue
-- that publishes none gives no config) and optionally its warner for an absent Configuration
export type BeatVenue = {
	name: string,
	tracks: TrackData,
	tempo: { [string]: number },
	beatsPerBar: number,
	energyStep: number,
	maxLate: number,
	config: string?,
	cueMapAttribute: string,
	warn: ((reason: string, detail: string?) -> ())?,
}

-- a venue's beat source: ClubBeat.new over its values, its cues read from its published maps when a track is first
-- built (warned when a named Configuration is not there yet, and for each unreadable entry)
local function sourceFor(venue: BeatVenue)
	local function cuesOf(key: string): BeatCues?
		local name = venue.config
		if name == nil then
			return nil
		end
		local config = ReplicatedStorage:FindFirstChild(name)
		if config == nil then
			if venue.warn ~= nil then
				venue.warn("no published cue maps yet, so the shared beat has no peaks for the tracks built now", name)
				return nil
			end
			warn(
				"ClubLifeDeps: "
					.. venue.name
					.. " has no published cue maps yet, so the shared beat has no peaks for "
					.. key
			)
			return nil
		end
		local map = config:GetAttribute(venue.cueMapAttribute .. key)
		local cues, bad = ClubBeat.parseCues(if type(map) == "string" then map else nil)
		for _, entry in bad do
			warn(
				"ClubLifeDeps: "
					.. venue.name
					.. " "
					.. key
					.. " cue entry '"
					.. entry
					.. "' skipped by the shared beat"
			)
		end
		return cues
	end
	return ClubBeat.new({
		venue = venue.name,
		tracks = venue.tracks,
		tempo = venue.tempo,
		beatsPerBar = venue.beatsPerBar,
		params = { energyStep = venue.energyStep, maxLate = venue.maxLate, accent = nil },
		cuesOf = cuesOf,
	})
end

export type ClubCfg = typeof(Kit.ClubLife)
export type Clock = CueClock.Clock
export type EarlyState = EarlyDjs.State
export type EarlyRng = EarlyDjs.Rng
export type Request = GuestSet.Request
-- a track's parsed cues, as ClubCues.parse returns them (its types are not reachable through the cast require)
export type Cues = typeof((ClubCues.parse()))
-- (types only: typeof never runs the calls)
export type BeatSource = typeof(sourceFor(nil :: never))
export type BeatTrack = typeof(assert((sourceFor(nil :: never):track(nil)), "a track"))
export type Leg = B2B.Leg
export type Point = B2B.Point
-- DjPlan.Cfg's shape (its types are not reachable through the cast require): DjPlan.aside checks it at each call
export type DjPlanCfg = {
	stepGap: number,
	phonesHold: number,
	mixPhrases: number,
	peakDrop: string,
	dropWeights: { [string]: number },
	idle: { [string]: { club: number, hyped: number, beats: { number } } },
	dropClear: number,
	phraseBeats: number,
	barBeats: number,
	prepYield: number,
	hypeBeats: number,
	lateShare: number,
}

return table.freeze({
	Kit = Kit,
	Plan = Plan,
	BuildNames = BuildNames,
	BuildingFrame = BuildingFrame,
	ClubLooks = ClubLooks,
	EventLooks = EventLooks,
	B2B = B2B,
	CueClock = CueClock,
	EarlyDjs = EarlyDjs,
	GuestSet = GuestSet,
	ClubNames = ClubNames,
	ClubCues = ClubCues,
	CueMaps = CueMaps,
	TrackData = TrackData,
	BeatMap = BeatMap,
	ClubBeat = ClubBeat,
	sourceFor = sourceFor,
	VenueNames = VenueNames,
	KeyedRandom = KeyedRandom,
	ClubWarn = ClubWarn,
	VenueCrowdRules = VenueCrowdRules,
	Transport = Transport,
	ClubDance = ClubDance,
	DanceTempo = DanceTempo,
	GlassHold = GlassHold,
	DjPlan = DjPlan,
	DjGearTimes = DjGearTimes,
	ClubberLookData = ClubberLookData,
	RaveLookData = RaveLookData,
	NpcBody = NpcBody,
	NpcWalk = NpcWalk,
	Claims = Claims,
	HouseRules = HouseRules,
	ClubSpots = ClubSpots,
	SeatGroups = SeatGroups,
	Clubbers = Clubbers,
	LifeState = LifeState,
	staffSpeech = staffSpeech,
})
