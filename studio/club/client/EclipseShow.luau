--!strict
-- ECLIPSE's show adapter (brief 41 items 12 to 14): fills the show core's ShowConfig from ECLIPSE's Plan and Kit
-- values, compiles one Show per track through Show/ShowCore and evaluates it each frame. Pure Luau, no Roblox API and
-- no Instances: the caller passes the manifest, Kit, the BASELINE light source and a warn function in.
--   EclipseShow.new(deps) -> Outcome<Adapter>
--     validates deps.manifest, the heads' manifest the caller builds with EclipseManifest.build(Plan, Kit)
--     (Show/Manifest.validate); a manifest that fails is the Outcome's reason, warned once with the fixture or zone it
--     concerns
--     deps.tracks is the logged analyses by track key (Show/TrackData); a track it holds uses that analysis, any other
--     track the interim one
--   EclipseShow.Source.TrackData, EclipseShow.Source.Interim: a track's analysis source (TrackSource)
--   EclipseShow.sourceOf(tracks, trackKey) -> TrackSource
--     TrackData when tracks holds the key, else Interim
--   EclipseShow.sceneId(value) -> SceneId?
--     value when it is one of Show/ShowNames.SceneId's values (a forced scene, Kit.ClubLife.Show.ForceScene), else nil
--   EclipseShow.baselineScan(kit, manifest) -> ShowTypes.BaselineScan
--     BASELINE's scan as config writes it (below): RaveShow reads its VIP heads' alternates and weight from it
--   EclipseShow.config(manifest, kit, tracks, trackKey, duration?, baseline, warn, scene?) -> Outcome<ShowConfig>
--     one track's config: its analysis, tracks[trackKey] when present (its length the analysis's own duration, the
--     duration argument unused), else the interim one (EclipseAnalysis.fromCues with the track's Kit.ClubLife.Tempo
--     and Kit.ClubLife.Cues and duration, nil read as 0; the cue entries it can't read warned once), the seed
--     KeyedRandom.hash of the
--     track key, the scenes Kit.ClubLife.Show.Scenes names (ShowNames.SceneId field names; any SceneId, so a new
--     scene plugs in with its Kit values) with their Fits, or with scene given that scene alone (a one-scene list:
--     every cue plays it, no plan; the forced path's one call into the core is compile's ShowCore.new); a track on
--     the interim analysis plays BASELINE alone unless forced (I08: its energy is not measured), BASELINE's
--     scan over the pit from Kit.Detail (HEAD_SCAN_PERIOD, HEAD_SCAN_RATIO, HEAD_SPREAD_MIN, HEAD_SPEED_MIN,
--     MOTION_SMOOTH, HEAD_VIP_PERIOD) and Kit.ClubLife.Show (AlternateDuty, AlternateBlend, LimitSpread), its speed
--     share scaled by 1 / Kit.ClubLife.Rave.Cones.MomentSpeed (BaselineScan.speedScale), each VIP-tagged head
--     alternating with its ledge zone (EclipseManifest.vipZoneId), ORBIT and HAMMER over the pit from
--     Kit.ClubLife.Show (HAMMER's mirror plane the pit's middle line along its length), CalmShare, HardMax and the
--     planner's policy (Planner).
--     A track whose analysis has no beat grid (no tempo, or a tempo or duration that isn't positive) is refused with
--     the analysis's reason, as ShowCore refuses it; an unknown scene name, or a scene given with no Fits entry, is
--     InvalidInput.
--   adapter:prepare(trackKey, duration?, scene?) -> Outcome<Show>
--     compiles the track's Show and caches it with its intents table, as its first step would; the caller runs it
--     ahead of the frames (the shadow does every TrackData track at start) so no compile lands in a frame. A TrackData
--     track is compiled once per track key, its duration argument unused. An interim track is compiled once per
--     (track key, duration); a duration that is nil, 0 or less (the AudioPlayer's TimeLength before its asset loads)
--     fails with Reason.Unknown, no warning and nothing cached, so the track compiles once its length is known. A
--     refused track fails with its reason, warned once per track and reason. With scene, the track's show with that
--     scene alone (config's scene), compiled and cached once per (track, scene) beside the planned one.
--   adapter:step(trackKey, songTime, duration?, comfort, scene?) -> ({ FixtureIntent }, number, Reason?)
--     the track's intents at songTime, one per manifest fixture in order, and their count, through prepare's cache
--     (compiled on the first step when not prepared), so a step allocates nothing after its track's first and every
--     later step refills the intents table in place. A refused track returns count 0 and its reason every step; an
--     interim track whose length isn't known returns count 0 and Reason.Unknown. With scene, the forced show's
--     (prepare's), compiled on its first step when not prepared.
--   adapter:sourceOf(trackKey) -> TrackSource
--     the track's analysis source, EclipseShow.sourceOf over deps.tracks
--   adapter:worldAim(i, intent) -> Vec3?
--     the world point Kit.ClubLife.Show.Throw along fixture i's beam at the intent's aim (Show/Aim.worldPoint, which
--     allocates its result); nil when the intent has no pan or tilt
--   adapter:sceneAt(trackKey, songTime, scene?) -> SceneId?
--     the scene of the compiled score's cue at songTime's beat (the forced show's with scene); nil when that show isn't
--     compiled or no cue covers it (the core then plays BASELINE)
--   adapter:scoreOf(trackKey, scene?) -> (ShowScore?, BeatMap?)
--     the compiled show's score and its beat map (the forced show's with scene); nil for either before the show is
--     compiled or where the track was refused (the room families build their spans from them, brief 41 item 20)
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
type TrackAnalysis = ShowTypes.TrackAnalysis

local MODULE = "EclipseShow"
-- joins a track key and a forced scene in the cache's key: a byte no key or scene id holds
local KEY_SEPARATOR = "\0"
-- every scene by its ShowNames.SceneId field name, and every SceneId value
local SCENE_BY_NAME: { [string]: SceneId } = table.clone(ShowNames.SceneId)
local SCENE_IDS: { [string]: SceneId } = {}
for _, id: SceneId in SCENE_BY_NAME do
	SCENE_IDS[id] = id
end
table.freeze(SCENE_BY_NAME)
table.freeze(SCENE_IDS)
-- the intents a step returns while its track can't compile yet: none, shared and never written
local NONE: { FixtureIntent } = table.freeze({})

-- a track's analysis source: the logged analysis (Show/TrackData) or the interim one from its cue map
export type TrackSource = "trackData" | "interim"
local SOURCE: { TrackData: TrackSource, Interim: TrackSource } = table.freeze({
	TrackData = "trackData" :: TrackSource,
	Interim = "interim" :: TrackSource,
})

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
	LimitSpread: boolean,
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
	ForceScene: string,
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
		Rave: {
			BarBeats: number,
			PhraseBeats: number,
			RampBeats: number,
			Cones: { MomentSpeed: number, MomentAccel: number },
		},
		Show: ShowKit,
	},
}

export type Deps = {
	-- the heads' manifest, EclipseManifest.build(Plan, Kit)
	manifest: ManifestT,
	kit: KitInput,
	-- BASELINE's light per fixture (the shadow's gives intensity 0; item 13 passes RaveRig's cone levels)
	baselineSource: BaselineSource,
	-- the logged analyses by Kit.Sound.Assets key (Show/TrackData); a track absent from it uses the interim analysis
	tracks: { [string]: TrackAnalysis },
	-- prints one warning line (the runtime passes Roblox's warn); called once per distinct failure
	warn: (message: string) -> (),
}

-- one compiled track: its source and duration, and its Show, beat map and intents table, or the reason it was refused
type Entry = {
	source: TrackSource,
	duration: number,
	show: Show?,
	beats: BeatMap.BeatMap?,
	out: { FixtureIntent },
	reason: Reason?,
}

export type Adapter = {
	manifest: ManifestT,
	prepare: (self: Adapter, trackKey: string, duration: number?, scene: SceneId?) -> Outcome<Show>,
	step: (
		self: Adapter,
		trackKey: string,
		songTime: number,
		duration: number?,
		comfort: ComfortPolicy,
		scene: SceneId?
	) -> ({ FixtureIntent }, number, Reason?),
	sourceOf: (self: Adapter, trackKey: string) -> TrackSource,
	worldAim: (self: Adapter, i: number, intent: FixtureIntent) -> Vec3?,
	sceneAt: (self: Adapter, trackKey: string, songTime: number, scene: SceneId?) -> SceneId?,
	scoreOf: (self: Adapter, trackKey: string, scene: SceneId?) -> (ShowTypes.ShowScore?, BeatMap.BeatMap?),
}

local EclipseShow = {}

EclipseShow.Source = SOURCE

function EclipseShow.sceneId(value: unknown): SceneId?
	return if type(value) == "string" then SCENE_IDS[value] else nil
end

function EclipseShow.sourceOf(tracks: { [string]: TrackAnalysis }, trackKey: string): TrackSource
	return if tracks[trackKey] ~= nil then SOURCE.TrackData else SOURCE.Interim
end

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

-- the scenes Kit names (or the forced scene alone), by ShowNames.SceneId field name, and their fits; nil for an
-- unknown name or a forced scene without a fit
local function scenesOf(show: ShowKit, forced: SceneId?): ({ SceneId }?, { [SceneId]: SceneFit }?)
	local scenes: { SceneId } = {}
	if forced ~= nil then
		scenes[1] = forced
	else
		for _, name in show.Scenes do
			local id = SCENE_BY_NAME[name]
			if id == nil then
				return nil, nil
			end
			table.insert(scenes, id)
		end
	end
	local fits: { [SceneId]: SceneFit } = {}
	for name, fit in show.Fits do
		local id: SceneId? = SCENE_BY_NAME[name]
		if id == nil then
			return nil, nil
		end
		local fitOf: SceneFit = { energy = fit.Energy, fluidity = fit.Fluidity, rare = fit.Rare }
		fits[id] = fitOf
	end
	if forced ~= nil and fits[forced] == nil then
		return nil, nil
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

function EclipseShow.baselineScan(kit: KitInput, manifest: ManifestT): ShowTypes.BaselineScan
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
		limitSpread = show.LimitSpread,
		-- the manifest's caps are the moments' (MomentSpeed times ClubRig's own): BASELINE's share is of ClubRig's
		speedScale = 1 / kit.ClubLife.Rave.Cones.MomentSpeed,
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

-- the interim analysis from the track's tempo and cue map, its unreadable cue entries warned
local function interimOf(
	kit: KitInput,
	trackKey: string,
	duration: number,
	warn: (message: string) -> ()
): TrackAnalysis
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
	return analysis
end

function EclipseShow.config(
	manifest: ManifestT,
	kit: KitInput,
	tracks: { [string]: TrackAnalysis },
	trackKey: string,
	duration: number?,
	baseline: BaselineSource,
	warn: (message: string) -> (),
	scene: SceneId?
): Outcome<ShowConfig>
	local show = kit.ClubLife.Show
	local logged = tracks[trackKey]
	local analysis = if logged ~= nil
		then logged
		else interimOf(kit, trackKey, if duration ~= nil then duration else 0, warn)
	if not BeatMap.fromAnalysis(analysis).ok then
		return fail(if analysis.reason ~= nil then analysis.reason else ShowNames.Reason.InvalidInput)
	end
	-- a track with no logged analysis plays BASELINE alone: its interim energy is a guess, and an unknown stays calm
	local scenes, fits = scenesOf(show, if scene == nil and logged == nil then ShowNames.SceneId.Baseline else scene)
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
			baselineScan = EclipseShow.baselineScan(kit, manifest),
			baselineSource = baseline,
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

-- compiles one track (with scene, that scene alone): its Show, beat map and intents table, or the reason it is
-- refused (warned once)
local function compile(deps: Deps, manifest: ManifestT, trackKey: string, duration: number, scene: SceneId?): Entry
	local entry: Entry = {
		source = EclipseShow.sourceOf(deps.tracks, trackKey),
		duration = duration,
		out = table.create(#manifest.fixtures),
	}
	local config =
		EclipseShow.config(manifest, deps.kit, deps.tracks, trackKey, duration, deps.baselineSource, deps.warn, scene)
	local built: Outcome<Show> = if config.ok then ShowCore.new(config.value) else fail(config.reason)
	if not built.ok then
		entry.reason = built.reason
		local what = if scene ~= nil then trackKey .. " forced to " .. scene else trackKey
		deps.warn(MODULE .. ": " .. what .. " has no show (" .. built.reason .. "); today's rig keeps its heads")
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

	-- the track's cached entry (the forced scene's with scene), compiled when missing or (interim) its duration
	-- changed; nil while an interim track's length isn't known
	local function entryOf(trackKey: string, duration: number?, scene: SceneId?): Entry?
		local logged = deps.tracks[trackKey]
		local length = if logged ~= nil then logged.duration else duration
		local key = if scene ~= nil then trackKey .. KEY_SEPARATOR .. scene else trackKey
		local entry = cache[key]
		if entry ~= nil and (logged ~= nil or entry.duration == length) then
			return entry
		end
		if length == nil or not (length > 0) then
			return nil
		end
		local made = compile(deps, manifest, trackKey, length, scene)
		cache[key] = made
		return made
	end

	local adapter: Adapter = {
		manifest = manifest,
		prepare = function(_self: Adapter, trackKey: string, duration: number?, scene: SceneId?): Outcome<Show>
			local entry = entryOf(trackKey, duration, scene)
			if entry == nil then
				return fail(ShowNames.Reason.Unknown)
			end
			local show = entry.show
			if show == nil then
				return fail(if entry.reason ~= nil then entry.reason else ShowNames.Reason.Unknown)
			end
			return { ok = true, value = show }
		end,
		step = function(
			_self: Adapter,
			trackKey: string,
			songTime: number,
			duration: number?,
			comfort: ComfortPolicy,
			scene: SceneId?
		)
			local entry = entryOf(trackKey, duration, scene)
			if entry == nil then
				return NONE, 0, ShowNames.Reason.Unknown
			end
			local show = entry.show
			if show == nil then
				return entry.out, 0, entry.reason
			end
			return entry.out, show.evaluate(songTime, comfort, entry.out), nil
		end,
		sourceOf = function(_self: Adapter, trackKey: string): TrackSource
			return EclipseShow.sourceOf(deps.tracks, trackKey)
		end,
		worldAim = function(_self: Adapter, i: number, intent: FixtureIntent): Vec3?
			local fixture = manifest.fixtures[i]
			local pan, tilt = intent.pan, intent.tilt
			if fixture == nil or pan == nil or tilt == nil then
				return nil
			end
			return Aim.worldPoint(fixture, pan, tilt, throw)
		end,
		sceneAt = function(_self: Adapter, trackKey: string, songTime: number, scene: SceneId?): SceneId?
			local entry = cache[if scene ~= nil then trackKey .. KEY_SEPARATOR .. scene else trackKey]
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
		scoreOf = function(_self: Adapter, trackKey: string, scene: SceneId?): (ShowTypes.ShowScore?, BeatMap.BeatMap?)
			local entry = cache[if scene ~= nil then trackKey .. KEY_SEPARATOR .. scene else trackKey]
			local show = if entry ~= nil then entry.show else nil
			if entry == nil or show == nil then
				return nil, nil
			end
			return show.score, entry.beats
		end,
	}
	return { ok = true, value = adapter }
end

return table.freeze(EclipseShow)
