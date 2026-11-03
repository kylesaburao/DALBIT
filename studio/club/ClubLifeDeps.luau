--!strict
-- The modules the club life uses (ClubLife, the club's crowd), required once here in the order ClubLife has always
-- required them, so the ClubLife modules share one copy, and the types of theirs the ClubLife modules name. Owns
-- nothing else but the staff speech's lookup (below): no other state, no instances. The club's own modules (siblings in ServerScriptService.DalbitClub) are
-- required by string; the rest (Kit and Plan from ServerStorage.DalbitBuild, ReplicatedStorage.DalbitClub's shared
-- ones, the sound's Transport, ServerScriptService.DalbitNpcs' shared NPC modules) are each waited for by name
-- (ClubLifeNames.Module) and typed from their fixed location (a type only, never run). The first require of this
-- module yields until each is there.
--
--   ClubLifeDeps.Kit, .Plan                          -- the build's data
--   ClubLifeDeps.ClubLooks, .EventLooks, .B2B, .CueClock, .EarlyDjs, .GuestSet, .ClubDance, .ClubberLookData
--                                                    -- ServerScriptService.DalbitClub's
--   ClubLifeDeps.ClubNames, .ClubCues, .CueMaps, .DanceTempo, .GlassHold, .DjPlan, .DjGearTimes
--                                                    -- ReplicatedStorage.DalbitClub's (ClubNames: the club's shared
--                                                    -- names; CueMaps: each track's published cue map)
--   ClubLifeDeps.TrackData                           -- ReplicatedStorage.DalbitClub.Show.TrackData, the tracks'
--                                                    -- analyses (CueMaps' source for a track without a hand map)
--   ClubLifeDeps.ClubBeat, .BeatMap                  -- ReplicatedStorage.DalbitClub.ClubBeat (the club's shared beat)
--                                                    -- and Show.BeatMap (BeatMap.meanBpm: a track's own tempo)
--   ClubLifeDeps.beatSource                          -- the server's ClubBeat source: ClubBeat.new over TrackData,
--       -- Kit.ClubLife.Tempo, BarBeats and Kit.ClubLife.ShowBeat's EnergyStep and MaxLate (no accent policy), its
--       -- cuesOf ClubBeat.parseCues of the track's published CueMap_<key> on ReplicatedStorage.ClubLife (ClubLifeSetup's),
--       -- read when the source first builds that track: with ReplicatedStorage.ClubLife absent it warns and the track
--       -- has no peaks; a map's unreadable entries are warned
--   ClubLifeDeps.Transport                           -- ReplicatedStorage.DalbitSound.Transport
--   ClubLifeDeps.NpcBody, .NpcWalk, .Claims, .HouseRules, .ClubSpots, .SeatGroups, .Clubbers
--                                                    -- ServerScriptService.DalbitNpcs'
--   ClubLifeDeps.staffSpeech() -> StaffSpeech?       -- ServerScriptService.DalbitNpcs.StaffSpeech (the staff's chat
--       -- bubbles), found on first use, not waited for, by the name the house life's LifeNames.Module gives it, and
--       -- kept once found. nil while it is absent (looked for again at the next call; ClubLifeSpeech warns once) and
--       -- for good once its require fails (warned once here, with the error, and not retried). Its first require waits
--       -- on the folders the house life's LifeDeps waits on
-- State: the staff speech's lookup (the module once found, whether its require failed); only staffSpeech reads or
-- writes it. beatSource keeps its own built tracks inside itself (ClubBeat.new's).
-- Types:
--   ClubLifeDeps.ClubCfg     -- Kit.ClubLife's
--   ClubLifeDeps.Clock       -- CueClock.Clock, a cue clock
--   ClubLifeDeps.EarlyState, .EarlyRng -- EarlyDjs.State and EarlyDjs.Rng
--   ClubLifeDeps.Request     -- GuestSet.Request, a guest set's request
--   ClubLifeDeps.Cues        -- a track's parsed cues (ClubCues.parse's)
--   ClubLifeDeps.Leg, .Point -- B2B.Leg (a leg under way) and B2B.Point (a route's point)
--   ClubLifeDeps.DjPlanCfg   -- DjPlan.Cfg's shape
--   ClubLifeDeps.BeatSource, .BeatTrack -- ClubBeat.Source and ClubBeat.Track (by typeof: the cast require hides them)
-- Mirror of studio/club/ClubLifeDeps.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Names = require("./ClubLifeNames")
local M = Names.Module

-- the other folders' modules: each one's type from its fixed location (never run)
type Kit = typeof(require(ServerStorage.DalbitBuild.Kit))
type Plan = typeof(require(ServerStorage.DalbitBuild.Plan))
type ClubNames = typeof(require(ReplicatedStorage.DalbitClub.ClubNames))
type ClubCues = typeof(require(ReplicatedStorage.DalbitClub.ClubCues))
type CueMaps = typeof(require(ReplicatedStorage.DalbitClub.CueMaps))
type TrackData = typeof(require(ReplicatedStorage.DalbitClub.Show.TrackData))
type ClubBeat = typeof(require(ReplicatedStorage.DalbitClub.ClubBeat))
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
type StaffSpeech = typeof(require(ServerScriptService.DalbitNpcs.StaffSpeech))

local DalbitBuild = ServerStorage:WaitForChild(M.DalbitBuild)
local Kit = require(DalbitBuild:WaitForChild(M.Kit)) :: Kit
local Plan = require(DalbitBuild:WaitForChild(M.Plan)) :: Plan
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
local Transport = require(ReplicatedStorage:WaitForChild(M.DalbitSound):WaitForChild(M.Transport)) :: Transport
local ClubDance = require("./ClubDance")
local DanceTempo = require(Shared:WaitForChild(M.DanceTempo)) :: DanceTempo
local GlassHold = require(Shared:WaitForChild(M.GlassHold)) :: GlassHold
local DjPlan = require(Shared:WaitForChild(M.DjPlan)) :: DjPlan
local DjGearTimes = require(Shared:WaitForChild(M.DjGearTimes)) :: DjGearTimes
local ClubberLookData = require("./ClubberLookData")
local DalbitNpcs = ServerScriptService:WaitForChild(M.DalbitNpcs)
local NpcBody = require(DalbitNpcs:WaitForChild(M.NpcBody)) :: NpcBody
local NpcWalk = require(DalbitNpcs:WaitForChild(M.NpcWalk)) :: NpcWalk
local Claims = require(DalbitNpcs:WaitForChild(M.Claims)) :: Claims
local HouseRules = require(DalbitNpcs:WaitForChild(M.HouseRules)) :: HouseRules
local ClubSpots = require(DalbitNpcs:WaitForChild(M.ClubSpots)) :: ClubSpots
local SeatGroups = require(DalbitNpcs:WaitForChild(M.SeatGroups)) :: SeatGroups
local Clubbers = require(DalbitNpcs:WaitForChild(M.Clubbers)) :: Clubbers
local LifeNames = require(DalbitNpcs:WaitForChild(M.LifeNames)) :: LifeNames

-- the staff speech's lookup (see the header)
local speechFound: StaffSpeech? = nil
local speechFailed = false

-- the staff's speech, required on first use: nil while the module is absent, and for good once its require fails
local function staffSpeech(): StaffSpeech?
	if speechFound ~= nil or speechFailed then
		return speechFound
	end
	local child = DalbitNpcs:FindFirstChild(LifeNames.Module.StaffSpeech)
	if child == nil or not child:IsA(Names.Class.ModuleScript) then
		return nil
	end
	local ok, result = pcall(require, child)
	if not ok then
		speechFailed = true
		warn("ClubLifeDeps: the staff's speech failed to load, so the DJs say no lines: " .. tostring(result))
		return nil
	end
	speechFound = result :: StaffSpeech
	return speechFound
end

-- a track's drop cues for the beat source: its published map on ReplicatedStorage.ClubLife, parsed by ClubBeat
type BeatCues = typeof((ClubBeat.parseCues(nil)))

local function beatCuesOf(key: string): BeatCues?
	local config = ReplicatedStorage:FindFirstChild(ClubNames.Inst.ClubLife)
	if config == nil then
		warn("ClubLifeDeps: no ReplicatedStorage.ClubLife yet, so the shared beat has no peaks for " .. key)
		return nil
	end
	local map = config:GetAttribute(Kit.ClubLife.CueMapAttribute .. key)
	local cues, bad = ClubBeat.parseCues(if type(map) == "string" then map else nil)
	for _, entry in bad do
		warn("ClubLifeDeps: " .. key .. " cue entry '" .. entry .. "' skipped by the shared beat")
	end
	return cues
end

local beatSource = ClubBeat.new({
	tracks = TrackData,
	tempo = Kit.ClubLife.Tempo,
	beatsPerBar = Kit.ClubLife.BarBeats,
	params = { energyStep = Kit.ClubLife.ShowBeat.EnergyStep, maxLate = Kit.ClubLife.ShowBeat.MaxLate, accent = nil },
	cuesOf = beatCuesOf,
})

export type ClubCfg = typeof(Kit.ClubLife)
export type Clock = CueClock.Clock
export type EarlyState = EarlyDjs.State
export type EarlyRng = EarlyDjs.Rng
export type Request = GuestSet.Request
-- a track's parsed cues, as ClubCues.parse returns them (its types are not reachable through the cast require)
export type Cues = typeof((ClubCues.parse()))
export type BeatSource = typeof(beatSource)
-- (a type only: typeof never runs the call)
export type BeatTrack = typeof(assert((beatSource:track(nil)), "a track"))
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
	beatSource = beatSource,
	Transport = Transport,
	ClubDance = ClubDance,
	DanceTempo = DanceTempo,
	GlassHold = GlassHold,
	DjPlan = DjPlan,
	DjGearTimes = DjGearTimes,
	ClubberLookData = ClubberLookData,
	NpcBody = NpcBody,
	NpcWalk = NpcWalk,
	Claims = Claims,
	HouseRules = HouseRules,
	ClubSpots = ClubSpots,
	SeatGroups = SeatGroups,
	Clubbers = Clubbers,
	staffSpeech = staffSpeech,
})
