--!strict
-- ECLIPSE's show adapter (brief 41 items 12 to 16): fills the show core's ShowConfig from ECLIPSE's Plan and Kit
-- values, compiles one Show per track through Show/ShowCore and evaluates it each frame. Pure Luau, no Roblox API and
-- no Instances: the caller passes the manifest, Kit, the BASELINE light source and a warn function in.
--   EclipseShow.new(deps) -> Outcome<Adapter>
--     validates deps.manifest, the heads' manifest the caller builds with EclipseManifest.build(Plan, Kit)
--     (Show/Manifest.validate); a manifest that fails is the Outcome's reason, warned once with the fixture or zone it
--     concerns; the scenes playable leaves out are warned once in one line, and Kit spec rows that name nothing fail
--     with Reason.InvalidInput, warned once
--     deps.tracks is the logged analyses by track key (Show/TrackData); a track it holds uses that analysis, any other
--     track the interim one (config), warned once per track key when it first compiles, naming the key (brief 41 item
--     18: a listed track with no data plays BASELINE, never an error)
--   EclipseShow.Source.TrackData, EclipseShow.Source.Interim: a track's analysis source (TrackSource)
--   EclipseShow.sourceOf(tracks, trackKey) -> TrackSource
--     TrackData when tracks holds the key, else Interim
--   EclipseShow.withhold(tracks, value) -> ({ [string]: TrackAnalysis }, string?)
--     the analyses a Play check runs on (EclipseShowNames.Attr.NoData, read once by RaveRigCones): for a string value
--     tracks holds, a copy of tracks without that key and a warning line naming it; for a value tracks doesn't hold,
--     tracks itself and a warning line saying so; for nil, tracks itself and no line
--   EclipseShow.sceneId(value) -> SceneId?
--     value when it is one of Show/ShowNames.SceneId's values (a forced scene, Kit.ClubLife.Show.ForceScene), else nil
--   EclipseShow.setOf(kit, trackKey) -> SetKind
--     the track's set for the scene rule's drops: ShowNames.SetKind.Hard for a key in Kit.Sound.Party.Eclipse, else Club
--   EclipseShow.floorZone(manifest) -> Zone?
--     the venue's floor, the zone its scenes and BASELINE's scan aim at: the manifest's root Surface zone (no parentId,
--     topology ShowNames.Topology.Surface) with the largest plan footprint (halfExtents.x * halfExtents.z), the first
--     in the manifest's zone order on a tie; nil when it has none. ECLIPSE's is its pit (EclipseShowNames.Zone.Pit:
--     its VIP ledge boxes are smaller), the stadium's (SeoulManifest) its floor (its sectors are the floor's children,
--     its pylons volumes)
--   EclipseShow.specs(kit, pit) -> { [SceneId]: SceneSpec }?
--     every Kit.ClubLife.Show.Specs row as a SceneSpec over the pit zone (the venue's floor zone): its ShowNames field names read as their
--     values (its Extras keys as ShowNames.Extra's), its knobs (SpreadShare, Groups, PulseEvery, PulseWidth) the row's
--     own, rare the scene's Kit.ClubLife.Show.Fits Rare (false for a scene with no fit, which playable leaves out), and
--     for a MirrorPairs grouping HAMMER's mirror plane (below); nil when a row, a field or an Extras key names nothing
--     in ShowNames
--   EclipseShow.playable(kit, specs) -> ({ SceneId }?, { string })
--     the scenes Kit.ClubLife.Show.Scenes names that the core can play, in Kit's order: BASELINE, and each other scene
--     with a Kit fit and either a spec whose pattern Show/Scenes registers a family for, or (without a spec) ORBIT and
--     HAMMER's own parameters; then a line per scene left out, saying why. nil for a name ShowNames lacks
--   EclipseShow.baselineScan(kit, manifest) -> ShowTypes.BaselineScan?
--     BASELINE's scan as config writes it (below), over the manifest's floor zone (floorZone); nil when the manifest
--     has none. RaveShow reads its VIP heads' alternates and weight from it
--   EclipseShow.config(manifest, kit, tracks, trackKey, duration?, baseline, warn) -> Outcome<ShowConfig>
--     one track's config: its analysis, tracks[trackKey] when present (its length the analysis's own duration, the
--     duration argument unused), else the interim one, EclipseAnalysis.steady: a beat grid at the track's
--     Kit.ClubLife.Tempo, or with none the club set's nominal tempo (Kit.Detail.WASH_BPM), over duration (nil read as
--     0), under one section at the default energy (Kit.ClubLife.Show.Energy.Main); its cue map is the lasers' and
--     halo's alone (warn is unused, kept for callers), the seed
--     KeyedRandom.hash of the track key, the scenes playable gives with their Fits and specs (EclipseShow.specs), the
--     track's set (setOf), so the core's scene rule picks each phrase's scene; a track on the interim analysis plays
--     BASELINE alone (I08: its energy is not measured), BASELINE's scan over the pit (the manifest's floor zone,
--     floorZone) from Kit.Detail
--     (HEAD_SCAN_PERIOD, HEAD_SCAN_RATIO, HEAD_SPREAD_MIN, HEAD_SPEED_MIN, MOTION_SMOOTH, HEAD_VIP_PERIOD) and
--     Kit.ClubLife.Show (AlternateDuty, AlternateBlend, LimitSpread, Throw as its reach), its speed share scaled by
--     ECLIPSE's EclipseManifest.speedScale (BaselineScan.speedScale; VenueTrack sets a venue's own), each VIP-tagged
--     head alternating with its
--     ledge zone (EclipseManifest.vipZoneId), ORBIT and HAMMER's own parameters over the pit from Kit.ClubLife.Show
--     (HAMMER's mirror plane the pit's middle line along its length, its normal the shorter half extent's axis, the
--     pairing's tolerances from metres to studs), CalmShare, HardMax, TransitionBeats (each cue boundary's transition
--     window, ShowConfig.transitionBeats) and the planner's policy (Planner).
--     A track whose analysis has no beat grid (a tempo or duration that isn't positive and finite) is refused with
--     the analysis's reason, as ShowCore refuses it; a manifest with no floor zone, an unknown scene name or spec row
--     is InvalidInput.
--   adapter:prepare(trackKey, duration?) -> Outcome<Show>
--     compiles the track's Show and caches it with its intents table, as its first step would; the caller runs it
--     ahead of the frames (the shadow does every TrackData track at start) so no compile lands in a frame. A TrackData
--     track is compiled once per track key, its duration argument unused. An interim track is compiled once per
--     (track key, duration); a duration that is nil, 0 or less (the AudioPlayer's TimeLength before its asset loads)
--     fails with Reason.Unknown, no warning and nothing cached, so the track compiles once its length is known. A
--     refused track fails with its reason, warned once per track and reason. A score the scene rule downgraded
--     somewhere (ShowScore.notes) is warned once per track, with its notes' count and reasons.
--   adapter:step(trackKey, songTime, duration?, comfort, scene?) -> ({ FixtureIntent }, number, Reason?)
--     the track's intents at songTime, one per manifest fixture in order, and their count, through prepare's cache
--     (compiled on the first step when not prepared), so a step allocates nothing after its track's first and every
--     later step refills the intents table in place. A refused track returns count 0 and its reason every step; an
--     interim track whose length isn't known returns count 0 and Reason.Unknown. With scene, the track's own Show plays
--     that scene over the whole track (show.evaluateForced, which compiles it on its first call) when the Show lists
--     it; a scene it doesn't list (an interim track's, or one the core can't play) keeps the plan, warned once per
--     track and scene.
--   adapter:sourceOf(trackKey) -> TrackSource
--     the track's analysis source, EclipseShow.sourceOf over deps.tracks
--   adapter:worldAim(i, intent) -> Vec3?
--     the world point Kit.ClubLife.Show.Throw along fixture i's beam at the intent's aim (Show/Aim.worldPoint, which
--     allocates its result); nil when the intent has no pan or tilt
--   adapter:sceneAt(trackKey, songTime, scene?) -> SceneId?
--     the scene of the compiled score's cue at songTime's beat, or with a scene step would force, that scene within the
--     track's beats; nil when the show isn't compiled or no cue covers the beat (the core then plays BASELINE)
--   adapter.manifest: the validated manifest
-- Errors are Outcomes or returned reasons, never thrown. Names from EclipseShowNames and Show/ShowNames.
-- Test: studio/club/tests/show/eclipse_show.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.EclipseShow. Mirror of studio/club/client/EclipseShow.luau.
local ShowTypes = require("./Show/ShowTypes")
local ShowNames = require("./Show/ShowNames")
local ShowCore = require("./Show/ShowCore")
local Scenes = require("./Show/Scenes")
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
type SceneSpec = ShowTypes.SceneSpec
type MirrorPlane = ShowTypes.MirrorPlane
type SetKind = ShowTypes.SetKind
type Show = ShowTypes.Show
type ShowConfig = ShowTypes.ShowConfig
type FixtureIntent = ShowTypes.FixtureIntent
type ComfortPolicy = ShowTypes.ComfortPolicy
type BaselineSource = ShowTypes.BaselineSource
type ManifestT = ShowTypes.Manifest
type Outcome<T> = ShowTypes.Outcome<T>
type TrackAnalysis = ShowTypes.TrackAnalysis

local MODULE = "EclipseShow"
local SCENE = ShowNames.SceneId
-- every scene by its ShowNames.SceneId field name, and every SceneId value
local SCENE_BY_NAME: { [string]: SceneId } = table.clone(ShowNames.SceneId)
local SCENE_IDS: { [string]: SceneId } = {}
for _, id: SceneId in SCENE_BY_NAME do
	SCENE_IDS[id] = id
end
table.freeze(SCENE_BY_NAME)
table.freeze(SCENE_IDS)
-- a spec row's values by their ShowNames field names, as Kit writes them
local PATTERN_BY_NAME: { [string]: ShowTypes.Pattern } = table.freeze(table.clone(ShowNames.Pattern))
local GROUPING_BY_NAME: { [string]: ShowTypes.Grouping } = table.freeze(table.clone(ShowNames.Grouping))
local ENVELOPE_BY_NAME: { [string]: ShowTypes.Envelope } = table.freeze(table.clone(ShowNames.Envelope))
local TRANSITION_BY_NAME: { [string]: ShowTypes.Transition } = table.freeze(table.clone(ShowNames.Transition))
local EXTRA_BY_NAME: { [string]: ShowNames.Extra } = table.freeze(table.clone(ShowNames.Extra))
-- the intents a step returns while its track can't compile yet: none, shared and never written
local NONE: { FixtureIntent } = table.freeze({})
-- why playable leaves a scene out
local NO_FIT = "no fit in Kit.ClubLife.Show.Fits"
local NO_FAMILY = "no pattern family registered in Show/Scenes"
local NO_SPEC = "no spec in Kit.ClubLife.Show.Specs"
-- the warnings of a track with no logged analysis, and of withhold's attribute value
local NO_DATA = " has no Show/TrackData analysis; its heads play BASELINE alone at the default energy"
local WITHHELD = " is withheld from Show/TrackData by the test attribute "
local NOT_LOGGED = " names no Show/TrackData track, so nothing is withheld: the test attribute "

-- a track's analysis source: the logged analysis (Show/TrackData) or the interim one (EclipseAnalysis.steady)
export type TrackSource = "trackData" | "interim"
local SOURCE: { TrackData: TrackSource, Interim: TrackSource } = table.freeze({
	TrackData = "trackData" :: TrackSource,
	Interim = "interim" :: TrackSource,
})

-- a scene's fit as Kit.ClubLife.Show.Fits writes it
export type FitInput = { Energy: number, Fluidity: number, Rare: boolean }

-- a scene's heads row as Kit.ClubLife.Show.Specs writes it: Pattern, Grouping, Envelope, Entry and Exit are field names
-- of ShowNames.Pattern, Grouping, Envelope and Transition, and Extras' keys field names of ShowNames.Extra
export type SpecInput = {
	Pattern: string,
	Grouping: string,
	PeriodBeats: number,
	Envelope: string,
	Floor: number,
	Peak: number,
	ActiveShare: number,
	Entry: string,
	Exit: string,
	DurationBeats: number,
	SpreadShare: number,
	Groups: number,
	PulseEvery: number,
	PulseWidth: number,
	Extras: { [string]: number }?,
}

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
	Specs: { [string]: SpecInput },
	TransitionBeats: number,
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

-- the Kit values the adapter reads: BASELINE's scan's and the club set's nominal tempo in Detail, each track's tempo
-- and cue map, the rave's bar, phrase and ramp lengths, Show's, and the hard set's tracks (Sound.Party.Eclipse)
export type KitInput = {
	Detail: {
		WASH_BPM: number,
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
	Sound: { Party: { Eclipse: { string } } },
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

-- one compiled track: its source and duration, and its Show, the scenes it lists, its beat map and its span in beats,
-- its intents table, or the reason it was refused
type Entry = {
	source: TrackSource,
	duration: number,
	show: Show?,
	scenes: { [SceneId]: boolean },
	beats: BeatMap.BeatMap?,
	firstBeat: number,
	lastBeat: number,
	out: { FixtureIntent },
	reason: Reason?,
}

export type Adapter = {
	manifest: ManifestT,
	prepare: (self: Adapter, trackKey: string, duration: number?) -> Outcome<Show>,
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
}

local EclipseShow = {}

EclipseShow.Source = SOURCE

function EclipseShow.sceneId(value: unknown): SceneId?
	return if type(value) == "string" then SCENE_IDS[value] else nil
end

function EclipseShow.sourceOf(tracks: { [string]: TrackAnalysis }, trackKey: string): TrackSource
	return if tracks[trackKey] ~= nil then SOURCE.TrackData else SOURCE.Interim
end

function EclipseShow.withhold(
	tracks: { [string]: TrackAnalysis },
	value: unknown
): ({ [string]: TrackAnalysis }, string?)
	if value == nil then
		return tracks, nil
	end
	local key = tostring(value)
	if type(value) ~= "string" or tracks[key] == nil then
		return tracks, MODULE .. ": " .. key .. NOT_LOGGED .. Names.Attr.NoData
	end
	local copy = table.clone(tracks)
	copy[key] = nil
	return table.freeze(copy), MODULE .. ": " .. key .. WITHHELD .. Names.Attr.NoData
end

function EclipseShow.setOf(kit: KitInput, trackKey: string): SetKind
	return if table.find(kit.Sound.Party.Eclipse, trackKey) ~= nil
		then ShowNames.SetKind.Hard
		else ShowNames.SetKind.Club
end

local function fail<T>(reason: Reason): Outcome<T>
	return { ok = false, reason = reason }
end

function EclipseShow.floorZone(manifest: ManifestT): Zone?
	local best: Zone? = nil
	local bestArea = 0
	for _, z in manifest.zones do
		local area = z.halfExtents.x * z.halfExtents.z
		local root = z.parentId == nil and z.topology == ShowNames.Topology.Surface
		if root and (best == nil or area > bestArea) then
			best, bestArea = z, area
		end
	end
	return best
end

-- HAMMER's mirror plane over the pit: through its center along its length (its normal the shorter half extent's
-- axis), the pairing's tolerances from metres to studs
local function mirrorOf(show: ShowKit, pit: Zone): MirrorPlane
	local h, studs = show.Hammer, show.MetersPerStud
	local alongX = pit.halfExtents.x >= pit.halfExtents.z
	return {
		point = { x = pit.center.x, y = pit.center.y, z = pit.center.z },
		normal = if alongX then { x = 0, y = 0, z = 1 } else { x = 1, y = 0, z = 0 },
		centerTolerance = h.CenterToleranceMeters / studs,
		maximumMismatch = h.MaximumMismatchMeters / studs,
	}
end

-- whether every key of a Kit row's Extras names a ShowNames.Extra, and the Extras by their values (nil when the row
-- has none)
local function extrasOf(row: SpecInput): (boolean, { [string]: number }?)
	local extras = row.Extras
	if extras == nil then
		return true, nil
	end
	local out: { [string]: number } = {}
	for name, x in extras do
		local key: ShowNames.Extra? = EXTRA_BY_NAME[name]
		if key == nil then
			return false, nil
		end
		out[key] = x
	end
	return true, out
end

-- one Kit spec row as a SceneSpec over the pit, rare from the scene's fit, or nil when a field or an Extras key names
-- nothing in ShowNames
local function specOf(row: SpecInput, fit: FitInput?, pit: Zone, mirror: MirrorPlane): SceneSpec?
	local pattern: ShowTypes.Pattern? = PATTERN_BY_NAME[row.Pattern]
	local grouping: ShowTypes.Grouping? = GROUPING_BY_NAME[row.Grouping]
	local envelope: ShowTypes.Envelope? = ENVELOPE_BY_NAME[row.Envelope]
	local entry: ShowTypes.Transition? = TRANSITION_BY_NAME[row.Entry]
	local exit: ShowTypes.Transition? = TRANSITION_BY_NAME[row.Exit]
	local named, extras = extrasOf(row)
	if pattern == nil or grouping == nil or envelope == nil or entry == nil or exit == nil or not named then
		return nil
	end
	return {
		pattern = pattern,
		grouping = grouping,
		periodBeats = row.PeriodBeats,
		envelope = envelope,
		floor = row.Floor,
		peak = row.Peak,
		activeShare = row.ActiveShare,
		entry = entry,
		exit = exit,
		durationBeats = row.DurationBeats,
		-- a scene with no fit is never played (playable leaves it out, warned), so its rare is never read
		rare = if fit ~= nil then fit.Rare else false,
		zoneId = pit.id,
		spreadShare = row.SpreadShare,
		groups = row.Groups,
		pulseEvery = row.PulseEvery,
		pulseWidth = row.PulseWidth,
		mirror = if grouping == ShowNames.Grouping.MirrorPairs then mirror else nil,
		extras = extras,
	}
end

function EclipseShow.specs(kit: KitInput, pit: Zone): { [SceneId]: SceneSpec }?
	local show = kit.ClubLife.Show
	local mirror = mirrorOf(show, pit)
	local out: { [SceneId]: SceneSpec } = {}
	for name, row in show.Specs do
		local id: SceneId? = SCENE_BY_NAME[name]
		local spec = specOf(row, show.Fits[name], pit, mirror)
		if id == nil or spec == nil then
			return nil
		end
		out[id] = spec
	end
	return out
end

-- why the core can't play a scene Kit lists (playable), or nil when it can
local function leftOut(show: ShowKit, specs: { [SceneId]: SceneSpec }, name: string, id: SceneId): string?
	if id == SCENE.Baseline then
		return nil
	elseif show.Fits[name] == nil then
		return NO_FIT
	end
	local spec = specs[id]
	if spec ~= nil then
		return if Scenes.family(spec.pattern) ~= nil then nil else NO_FAMILY
	end
	return if id == SCENE.Orbit or id == SCENE.Hammer then nil else NO_SPEC
end

function EclipseShow.playable(kit: KitInput, specs: { [SceneId]: SceneSpec }): ({ SceneId }?, { string })
	local show = kit.ClubLife.Show
	local scenes: { SceneId }, skipped: { string } = {}, {}
	for _, name in show.Scenes do
		local id: SceneId? = SCENE_BY_NAME[name]
		if id == nil then
			return nil, skipped
		end
		local why = leftOut(show, specs, name, id)
		if why == nil then
			table.insert(scenes, id)
		else
			table.insert(skipped, id .. " (" .. why .. ")")
		end
	end
	return scenes, skipped
end

-- the fits Kit names, by SceneId; nil for a name ShowNames lacks
local function fitsOf(show: ShowKit): { [SceneId]: SceneFit }?
	local fits: { [SceneId]: SceneFit } = {}
	for name, fit in show.Fits do
		local id: SceneId? = SCENE_BY_NAME[name]
		if id == nil then
			return nil
		end
		local fitOf: SceneFit = { energy = fit.Energy, fluidity = fit.Fluidity, rare = fit.Rare }
		fits[id] = fitOf
	end
	return fits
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

function EclipseShow.baselineScan(kit: KitInput, manifest: ManifestT): ShowTypes.BaselineScan?
	local floor = EclipseShow.floorZone(manifest)
	if floor == nil then
		return nil
	end
	local d, show = kit.Detail, kit.ClubLife.Show
	return {
		zoneId = floor.id,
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
		-- ECLIPSE's manifest's caps are the moments' (MomentSpeed times ClubRig's own): BASELINE's share is of ClubRig's
		-- (a venue session sets its own venue's, VenueTrack.Deps.speedScale)
		speedScale = EclipseManifest.speedScale(kit.ClubLife.Rave.Cones),
		-- the farthest beam the heads draw (Show.Throw, their Range): a target beyond it slides in along the floor, as
		-- ClubRig's HeadRange floor approach does
		reach = show.Throw,
	}
end

-- HAMMER's own parameters over the pit, its plane mirrorOf's
local function hammerOf(show: ShowKit, pit: Zone): ShowTypes.HammerParams
	local h, plane = show.Hammer, mirrorOf(show, pit)
	return {
		zoneId = pit.id,
		holdBeats = h.HoldBeats,
		spreadShare = h.SpreadShare,
		planePoint = plane.point,
		planeNormal = plane.normal,
		centerTolerance = plane.centerTolerance,
		maximumMismatch = plane.maximumMismatch,
		floor = h.Floor,
		peak = h.Peak,
		every = h.Every,
		width = h.Width,
	}
end

-- the interim analysis: a beat grid at the track's tempo, else the club set's nominal tempo, at the default energy
local function interimOf(kit: KitInput, trackKey: string, duration: number): TrackAnalysis
	local life, show = kit.ClubLife, kit.ClubLife.Show
	local rave = life.Rave
	local tempo = life.Tempo[trackKey]
	return EclipseAnalysis.steady(trackKey, if tempo ~= nil then tempo else kit.Detail.WASH_BPM, duration, {
		barBeats = rave.BarBeats,
		phraseBeats = rave.PhraseBeats,
		rampBeats = rave.RampBeats,
		energy = show.Energy,
		confidence = show.CueConfidence,
		revision = show.AnalysisRevision,
	})
end

function EclipseShow.config(
	manifest: ManifestT,
	kit: KitInput,
	tracks: { [string]: TrackAnalysis },
	trackKey: string,
	duration: number?,
	baseline: BaselineSource,
	_warn: (message: string) -> ()
): Outcome<ShowConfig>
	local show = kit.ClubLife.Show
	local logged = tracks[trackKey]
	local analysis = if logged ~= nil then logged else interimOf(kit, trackKey, if duration ~= nil then duration else 0)
	if not BeatMap.fromAnalysis(analysis).ok then
		return fail(if analysis.reason ~= nil then analysis.reason else ShowNames.Reason.InvalidInput)
	end
	local pit = EclipseShow.floorZone(manifest)
	local scan = EclipseShow.baselineScan(kit, manifest)
	local specs = if pit ~= nil then EclipseShow.specs(kit, pit) else nil
	local fits = fitsOf(show)
	local playable = if specs ~= nil then EclipseShow.playable(kit, specs) else nil
	if pit == nil or scan == nil or specs == nil or fits == nil or playable == nil then
		return fail(ShowNames.Reason.InvalidInput)
	end
	-- a track with no logged analysis plays BASELINE alone: its energy isn't measured (I08)
	local scenes: { SceneId } = if logged ~= nil then playable else { SCENE.Baseline }
	local orbit = show.Orbit
	return {
		ok = true,
		value = {
			manifest = manifest,
			analysis = analysis,
			seed = KeyedRandom.hash({ trackKey }),
			scenes = scenes,
			fits = fits,
			specs = specs,
			set = EclipseShow.setOf(kit, trackKey),
			baselineScan = scan,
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
			transitionBeats = show.TransitionBeats,
			planner = {
				rareBudget = show.Planner.RareBudget,
				maxRepeat = show.Planner.MaxRepeat,
				repetitionPenalty = show.Planner.RepetitionPenalty,
				presetRevision = show.Planner.PresetRevision,
			},
		},
	}
end

-- a score's downgrade notes in one warning: their count and their distinct reasons
local function warnNotes(deps: Deps, trackKey: string, show: Show)
	local notes = show.score.notes
	if notes == nil or #notes == 0 then
		return
	end
	local reasons: { string } = {}
	for _, note in notes do
		if table.find(reasons, note.reason) == nil then
			table.insert(reasons, note.reason)
		end
	end
	deps.warn(
		MODULE
			.. ": "
			.. trackKey
			.. "'s score plays "
			.. #notes
			.. " cue(s) other than the scene rule ("
			.. table.concat(reasons, ", ")
			.. ")"
	)
end

-- compiles one track: its Show, listed scenes, beat map and intents table, or the reason it is refused (warned once)
local function compile(deps: Deps, manifest: ManifestT, trackKey: string, duration: number): Entry
	local entry: Entry = {
		source = EclipseShow.sourceOf(deps.tracks, trackKey),
		duration = duration,
		scenes = {},
		firstBeat = 0,
		lastBeat = 0,
		out = table.create(#manifest.fixtures),
	}
	local config =
		EclipseShow.config(manifest, deps.kit, deps.tracks, trackKey, duration, deps.baselineSource, deps.warn)
	local built: Outcome<Show> = if config.ok then ShowCore.new(config.value) else fail(config.reason)
	if not built.ok then
		entry.reason = built.reason
		deps.warn(MODULE .. ": " .. trackKey .. " has no show (" .. built.reason .. "); today's rig keeps its heads")
		return entry
	end
	entry.show = built.value
	warnNotes(deps, trackKey, built.value)
	if config.ok then
		for _, id: SceneId in config.value.scenes do
			entry.scenes[id] = true
		end
		local beats = BeatMap.fromAnalysis(config.value.analysis)
		if beats.ok then
			entry.beats = beats.value
			entry.firstBeat = beats.value.firstBeat
			entry.lastBeat = beats.value.firstBeat + #beats.value.times - 1
		end
	end
	return entry
end

-- the manifest's floor zone and the specs over it, the left-out scenes warned once; false (warned) when the manifest
-- has no floor zone or Kit's specs name nothing
local function checkScenes(deps: Deps, manifest: ManifestT): boolean
	local pit = EclipseShow.floorZone(manifest)
	if pit == nil then
		deps.warn(MODULE .. ": the heads' manifest has no floor zone (a root surface); today's rig keeps its heads")
		return false
	end
	local specs = EclipseShow.specs(deps.kit, pit)
	local playable, skipped = if specs ~= nil then EclipseShow.playable(deps.kit, specs) else nil, {}
	if specs == nil or playable == nil then
		deps.warn(
			MODULE .. ": Kit.ClubLife.Show's Specs or Scenes name what ShowNames lacks; today's rig keeps its heads"
		)
		return false
	end
	if #skipped > 0 then
		deps.warn(MODULE .. ": scenes the core can't play yet, left out of the plan: " .. table.concat(skipped, ", "))
	end
	return true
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
	if not checkScenes(deps, manifest) then
		return fail(ShowNames.Reason.InvalidInput)
	end
	local throw = deps.kit.ClubLife.Show.Throw
	local cache: { [string]: Entry } = {}
	-- the (track, forced scene) pairs whose show doesn't list the scene, warned once each
	local unlisted: { [string]: { [SceneId]: boolean } } = {}
	-- the tracks with no logged analysis, warned once each
	local unlogged: { [string]: boolean } = {}

	-- the track's cached entry, compiled when missing or (interim) its duration changed; nil while an interim track's
	-- length isn't known
	local function entryOf(trackKey: string, duration: number?): Entry?
		local logged = deps.tracks[trackKey]
		local length = if logged ~= nil then logged.duration else duration
		local entry = cache[trackKey]
		if entry ~= nil and (logged ~= nil or entry.duration == length) then
			return entry
		end
		if length == nil or not (length > 0) then
			return nil
		end
		if logged == nil and unlogged[trackKey] == nil then
			unlogged[trackKey] = true
			deps.warn(MODULE .. ": " .. trackKey .. NO_DATA)
		end
		local made = compile(deps, manifest, trackKey, length)
		cache[trackKey] = made
		return made
	end

	-- the scene step forces on the entry's show: scene when the show lists it, else nil (the plan; warned once)
	local function forcedOn(entry: Entry, trackKey: string, scene: SceneId?): SceneId?
		if scene == nil or entry.scenes[scene] == true then
			return scene
		end
		local seen = unlisted[trackKey]
		if seen == nil then
			seen = {}
			unlisted[trackKey] = seen
		end
		if seen[scene] == nil then
			seen[scene] = true
			deps.warn(
				MODULE
					.. ": "
					.. trackKey
					.. "'s show doesn't list the forced scene "
					.. scene
					.. "; the heads keep the plan"
			)
		end
		return nil
	end

	local adapter: Adapter = {
		manifest = manifest,
		prepare = function(_self: Adapter, trackKey: string, duration: number?): Outcome<Show>
			local entry = entryOf(trackKey, duration)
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
			local entry = entryOf(trackKey, duration)
			if entry == nil then
				return NONE, 0, ShowNames.Reason.Unknown
			end
			local show = entry.show
			if show == nil then
				return entry.out, 0, entry.reason
			end
			local forced: SceneId? = forcedOn(entry, trackKey, scene)
			if forced ~= nil then
				return entry.out, show.evaluateForced(forced, songTime, comfort, entry.out), nil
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
			local entry = cache[trackKey]
			local show = if entry ~= nil then entry.show else nil
			local beats = if entry ~= nil then entry.beats else nil
			local beat = if beats ~= nil then BeatMap.beatAt(beats, songTime) else nil
			if entry == nil or show == nil or beat == nil then
				return nil
			end
			if scene ~= nil and entry.scenes[scene] == true then
				-- the forced cue spans the track's beats (ScenePlan.forcedCue)
				return if beat >= entry.firstBeat and beat < entry.lastBeat then scene else nil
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
