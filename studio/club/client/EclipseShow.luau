--!strict
-- ECLIPSE's show adapter (brief 41 items 12 to 14): fills the show core's ShowConfig from ECLIPSE's Plan and Kit
-- values, compiles one Show per track through Show/ShowCore and evaluates it each frame. Pure Luau, no Roblox API and
-- no Instances: the caller passes the manifest, Kit, the BASELINE light source and a warn function in.
--   EclipseShow.new(deps) -> Outcome<Adapter>
--     validates deps.manifest, the heads' manifest the caller builds with EclipseManifest.build(Plan, Kit)
--     (Show/Manifest.validate); a manifest that fails is the Outcome's reason, warned once with the fixture or zone it
--     concerns
--   EclipseShow.config(manifest, kit, trackKey, duration, source, warn) -> Outcome<ShowConfig>
--     one track's config: the interim analysis (EclipseAnalysis.fromCues with the track's Kit.ClubLife.Tempo and
--     Kit.ClubLife.Cues and its duration; the cue entries it can't read warned once), the seed KeyedRandom.hash of the
--     track key, the scenes Kit.ClubLife.Show.Scenes names (ShowNames.SceneId field names) with their Fits, BASELINE's
--     scan over the pit from Kit.Detail (HEAD_SCAN_PERIOD, HEAD_SCAN_RATIO, HEAD_SPREAD_MIN, HEAD_SPEED_MIN,
--     MOTION_SMOOTH, HEAD_VIP_PERIOD) and Kit.ClubLife.Show (AlternateDuty, AlternateBlend), each VIP-tagged head
--     alternating with its ledge zone (EclipseManifest.vipZoneId), ORBIT and HAMMER over the pit from
--     Kit.ClubLife.Show (HAMMER's mirror plane the pit's middle line along its length), CalmShare, HardMax and the
--     planner's policy (Planner).
--     A track whose analysis has no beat grid (no tempo, or a tempo or duration that isn't positive) is refused with
--     the analysis's reason, as ShowCore refuses it; an unknown scene name is InvalidInput.
--   adapter:step(trackKey, songTime, duration, comfort) -> ({ FixtureIntent }, number, Reason?)
--     the track's intents at songTime, one per manifest fixture in order, and their count. The Show is compiled once
--     per (track key, duration) and cached with its intents table, which every later step refills in place, so a step
--     allocates nothing after its track's first. A refused track returns count 0 and its reason every step, warned
--     once per track and reason; duration 0 or less (the AudioPlayer's TimeLength before its asset loads) returns
--     count 0 and Reason.Unknown with no warning and caches nothing, so the track compiles once its length is known.
--   adapter:worldAim(i, intent) -> Vec3?
--     the world point Kit.ClubLife.Show.Throw along fixture i's beam at the intent's aim (Show/Aim.worldPoint, which
--     allocates its result); nil when the intent has no pan or tilt
--   adapter:sceneAt(trackKey, songTime) -> SceneId?
--     the scene of the compiled score's cue at songTime's beat; nil when the track isn't compiled or no cue covers it
--   adapter.manifest: the validated manifest
-- Errors are Outcomes or returned reasons, never thrown. Names from EclipseShowNames and Show/ShowNames.
-- Test: studio/club/tests/show/eclipse_show.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.EclipseShow. Mirror of studio/club/client/EclipseShow.luau.
local ShowTypes = require("./Show/ShowTypes")
local ShowNames = require("./Show/ShowNames")
local ShowCore = require("./Show/ShowCore")
local Manifest = require("./Show/Manifest")
local BeatMap = require("./Show/BeatMap")
local Aim = require("./Show/Aim")
local KeyedRandom = require("./Show/KeyedRandom")
local EclipseManifest = require("./EclipseManifest")
local EclipseAnalysis = require("./EclipseAnalysis")
local Names = require("./EclipseShowNames")

type Vec3 = ShowTypes.Vec3
type Zone = ShowTypes.Zone
type Reason = ShowTypes.Reason
type SceneId = ShowTypes.SceneId
type SceneFit = ShowTypes.SceneFit
type Show = ShowTypes.Show
type ShowConfig = ShowTypes.ShowConfig
type FixtureIntent = ShowTypes.FixtureIntent
type ComfortPolicy = ShowTypes.ComfortPolicy
type BaselineSource = ShowTypes.BaselineSource
type ManifestT = ShowTypes.Manifest
type Outcome<T> = ShowTypes.Outcome<T>

local MODULE = "EclipseShow"
-- the intents a step returns while its track can't compile yet: none, shared and never written
local NONE: { FixtureIntent } = table.freeze({})

-- a scene's fit as Kit.ClubLife.Show.Fits writes it
export type FitInput = { Energy: number, Fluidity: number, Rare: boolean }

-- Kit.ClubLife.Show's values the adapter reads (with the manifest's and the analysis's)
export type ShowKit = {
	Revision: number,
	MetersPerStud: number,
	PanHalfTurns: number,
	Throw: number,
	Energy: EclipseAnalysis.Energy,
	CueConfidence: number,
	AnalysisRevision: number,
	AlternateBlend: number,
	AlternateDuty: number,
	Scenes: { string },
	Fits: { [string]: FitInput },
	Orbit: { PeriodBeats: number, RadiusShare: number, Floor: number, Peak: number, BreathBeats: number },
	Hammer: {
		HoldBeats: number,
		SpreadShare: number,
		CenterToleranceMeters: number,
		MaximumMismatchMeters: number,
		Floor: number,
		Peak: number,
		Every: number,
		Width: number,
	},
	Planner: { RareBudget: number, MaxRepeat: number, RepetitionPenalty: number, PresetRevision: number },
	CalmShare: number,
	HardMax: number,
}

-- the Kit values the adapter reads: BASELINE's scan's in Detail, each track's tempo and cue map, the rave's bar,
-- phrase and ramp lengths, and Show's
export type KitInput = {
	Detail: {
		HEAD_SCAN_PERIOD: number,
		HEAD_SCAN_RATIO: number,
		HEAD_SPREAD_MIN: number,
		HEAD_SPEED_MIN: number,
		HEAD_VIP_PERIOD: number,
		MOTION_SMOOTH: number,
	},
	ClubLife: {
		Tempo: { [string]: number },
		Cues: { [string]: string },
		Rave: { BarBeats: number, PhraseBeats: number, RampBeats: number },
		Show: ShowKit,
	},
}

export type Deps = {
	-- the heads' manifest, EclipseManifest.build(Plan, Kit)
	manifest: ManifestT,
	kit: KitInput,
	-- BASELINE's light per fixture (the shadow's gives intensity 0; item 13 passes RaveRig's cone levels)
	baselineSource: BaselineSource,
	-- prints one warning line (the runtime passes Roblox's warn); called once per distinct failure
	warn: (message: string) -> (),
}

-- one compiled track: its duration, and its Show, beat map and intents table, or the reason it was refused
type Entry = {
	duration: number,
	show: Show?,
	beats: BeatMap.BeatMap?,
	out: { FixtureIntent },
	reason: Reason?,
}

export type Adapter = {
	manifest: ManifestT,
	step: (
		self: Adapter,
		trackKey: string,
		songTime: number,
		duration: number,
		comfort: ComfortPolicy
	) -> ({ FixtureIntent }, number, Reason?),
	worldAim: (self: Adapter, i: number, intent: FixtureIntent) -> Vec3?,
	sceneAt: (self: Adapter, trackKey: string, songTime: number) -> SceneId?,
}

local EclipseShow = {}

local function fail<T>(reason: Reason): Outcome<T>
	return { ok = false, reason = reason }
end

local function zoneOf(manifest: ManifestT, id: string): Zone?
	for _, z in manifest.zones do
		if z.id == id then
			return z
		end
	end
	return nil
end

-- the scenes Kit names, by ShowNames.SceneId field name, and their fits; nil for an unknown name
local function scenesOf(show: ShowKit): ({ SceneId }?, { [SceneId]: SceneFit }?)
	local ids = ShowNames.SceneId
	local byName: { [string]: SceneId } = { Baseline = ids.Baseline, Orbit = ids.Orbit, Hammer = ids.Hammer }
	local scenes: { SceneId } = {}
	for _, name in show.Scenes do
		local id = byName[name]
		if id == nil then
			return nil, nil
		end
		table.insert(scenes, id)
	end
	local fits: { [SceneId]: SceneFit } = {}
	for name, fit in show.Fits do
		local id: SceneId? = byName[name]
		if id == nil then
			return nil, nil
		end
		local fitOf: SceneFit = { energy = fit.Energy, fluidity = fit.Fluidity, rare = fit.Rare }
		fits[id] = fitOf
	end
	return scenes, fits
end

-- each VIP-tagged head scans its ledge zone half of each alternate period
local function alternatesOf(manifest: ManifestT): { [string]: string }
	local out: { [string]: string } = {}
	for _, f in manifest.fixtures do
		if table.find(f.tags, Names.Tag.Vip) ~= nil then
			out[f.id] = EclipseManifest.vipZoneId(f.id)
		end
	end
	return out
end

local function baselineScan(kit: KitInput, manifest: ManifestT): ShowTypes.BaselineScan
	local d, show = kit.Detail, kit.ClubLife.Show
	return {
		zoneId = Names.Zone.Pit,
		period = d.HEAD_SCAN_PERIOD,
		ratio = d.HEAD_SCAN_RATIO,
		spreadMin = d.HEAD_SPREAD_MIN,
		speedMin = d.HEAD_SPEED_MIN,
		energySmooth = d.MOTION_SMOOTH,
		alternates = alternatesOf(manifest),
		alternatePeriod = d.HEAD_VIP_PERIOD,
		alternateDuty = show.AlternateDuty,
		alternateBlend = show.AlternateBlend,
	}
end

-- HAMMER over the pit: the mirror plane through its center along its length (its normal the shorter half extent's
-- axis), the pairing's tolerances from metres to studs
local function hammerOf(show: ShowKit, pit: Zone): ShowTypes.HammerParams
	local h, studs = show.Hammer, show.MetersPerStud
	local alongX = pit.halfExtents.x >= pit.halfExtents.z
	return {
		zoneId = pit.id,
		holdBeats = h.HoldBeats,
		spreadShare = h.SpreadShare,
		planePoint = { x = pit.center.x, y = pit.center.y, z = pit.center.z },
		planeNormal = if alongX then { x = 0, y = 0, z = 1 } else { x = 1, y = 0, z = 0 },
		centerTolerance = h.CenterToleranceMeters / studs,
		maximumMismatch = h.MaximumMismatchMeters / studs,
		floor = h.Floor,
		peak = h.Peak,
		every = h.Every,
		width = h.Width,
	}
end

function EclipseShow.config(
	manifest: ManifestT,
	kit: KitInput,
	trackKey: string,
	duration: number,
	source: BaselineSource,
	warn: (message: string) -> ()
): Outcome<ShowConfig>
	local life, show = kit.ClubLife, kit.ClubLife.Show
	local rave = life.Rave
	local analysis, bad = EclipseAnalysis.fromCues(trackKey, life.Tempo[trackKey], life.Cues[trackKey], duration, {
		barBeats = rave.BarBeats,
		phraseBeats = rave.PhraseBeats,
		rampBeats = rave.RampBeats,
		energy = show.Energy,
		confidence = show.CueConfidence,
		revision = show.AnalysisRevision,
	})
	if #bad > 0 then
		warn(MODULE .. ": " .. trackKey .. "'s cue map has entries it can't read: " .. table.concat(bad, ", "))
	end
	if not BeatMap.fromAnalysis(analysis).ok then
		return fail(if analysis.reason ~= nil then analysis.reason else ShowNames.Reason.InvalidInput)
	end
	local scenes, fits = scenesOf(show)
	local pit = zoneOf(manifest, Names.Zone.Pit)
	if scenes == nil or fits == nil or pit == nil then
		return fail(ShowNames.Reason.InvalidInput)
	end
	local orbit = show.Orbit
	return {
		ok = true,
		value = {
			manifest = manifest,
			analysis = analysis,
			seed = KeyedRandom.hash({ trackKey }),
			scenes = scenes,
			fits = fits,
			baselineScan = baselineScan(kit, manifest),
			baselineSource = source,
			orbit = {
				zoneId = pit.id,
				periodBeats = orbit.PeriodBeats,
				radiusShare = orbit.RadiusShare,
				floor = orbit.Floor,
				peak = orbit.Peak,
				breathBeats = orbit.BreathBeats,
			},
			hammer = hammerOf(show, pit),
			calmShare = show.CalmShare,
			hardMax = show.HardMax,
			planner = {
				rareBudget = show.Planner.RareBudget,
				maxRepeat = show.Planner.MaxRepeat,
				repetitionPenalty = show.Planner.RepetitionPenalty,
				presetRevision = show.Planner.PresetRevision,
			},
		},
	}
end

-- compiles one track: its Show, beat map and intents table, or the reason it is refused (warned once)
local function compile(deps: Deps, manifest: ManifestT, trackKey: string, duration: number): Entry
	local entry: Entry = { duration = duration, out = table.create(#manifest.fixtures) }
	local config = EclipseShow.config(manifest, deps.kit, trackKey, duration, deps.baselineSource, deps.warn)
	local built: Outcome<Show> = if config.ok then ShowCore.new(config.value) else fail(config.reason)
	if not built.ok then
		entry.reason = built.reason
		deps.warn(MODULE .. ": " .. trackKey .. " has no show (" .. built.reason .. "); today's rig keeps its heads")
		return entry
	end
	entry.show = built.value
	if config.ok then
		local beats = BeatMap.fromAnalysis(config.value.analysis)
		entry.beats = if beats.ok then beats.value else nil
	end
	return entry
end

function EclipseShow.new(deps: Deps): Outcome<Adapter>
	local checked = Manifest.validate(deps.manifest)
	if not checked.ok then
		local problem = Manifest.check(deps.manifest)
		local subject = if problem ~= nil then problem.subject else Names.Venue
		deps.warn(MODULE .. ": the heads' manifest fails at " .. subject .. " (" .. checked.reason .. ")")
		return fail(checked.reason)
	end
	local manifest = checked.value
	local throw = deps.kit.ClubLife.Show.Throw
	local cache: { [string]: Entry } = {}

	local function entryOf(trackKey: string, duration: number): Entry?
		local entry = cache[trackKey]
		if entry ~= nil and entry.duration == duration then
			return entry
		end
		if not (duration > 0) then
			return nil
		end
		local made = compile(deps, manifest, trackKey, duration)
		cache[trackKey] = made
		return made
	end

	local adapter: Adapter = {
		manifest = manifest,
		step = function(_self: Adapter, trackKey: string, songTime: number, duration: number, comfort: ComfortPolicy)
			local entry = entryOf(trackKey, duration)
			if entry == nil then
				return NONE, 0, ShowNames.Reason.Unknown
			end
			local show = entry.show
			if show == nil then
				return entry.out, 0, entry.reason
			end
			return entry.out, show.evaluate(songTime, comfort, entry.out), nil
		end,
		worldAim = function(_self: Adapter, i: number, intent: FixtureIntent): Vec3?
			local fixture = manifest.fixtures[i]
			local pan, tilt = intent.pan, intent.tilt
			if fixture == nil or pan == nil or tilt == nil then
				return nil
			end
			return Aim.worldPoint(fixture, pan, tilt, throw)
		end,
		sceneAt = function(_self: Adapter, trackKey: string, songTime: number): SceneId?
			local entry = cache[trackKey]
			local show = if entry ~= nil then entry.show else nil
			local beats = if entry ~= nil then entry.beats else nil
			local beat = if beats ~= nil then BeatMap.beatAt(beats, songTime) else nil
			if show == nil or beat == nil then
				return nil
			end
			for _, cue in show.score.cues do
				if beat >= cue.startBeat and beat < cue.endBeat then
					return cue.sceneId
				end
			end
			return nil
		end,
	}
	return { ok = true, value = adapter }
end

return table.freeze(EclipseShow)
