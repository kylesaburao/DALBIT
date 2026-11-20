--!strict
-- ECLIPSE's heads through the show core (brief 41 items 13 and 21), for RaveRig: with Kit.ClubLife.Show.Heads on,
-- RaveRig (RaveBus's only writer) takes the core's intents for the heads' aim and levels in place of its own cone maths.
-- The venue's show session (VenueShow) compiles and evaluates the heads once a frame; this module turns the session
-- frame's intents into the bus's head fields and gives the BASELINE light source the session's heads read. Pure Luau,
-- no Roblox API: the caller passes the manifest, Kit, the logged analyses, a reader of its own head levels, the point
-- maker, the session's scene source and a warn function in, and the bus is passed to each fill.
--   The heads' numbers: head N is the manifest's fixture N, its place in manifest.fixtures (any venue's; ECLIPSE's
--   fixture N is its built Head_N, EclipseManifest's build order). The bus's head fields (Target's heads, aim and
--   headWhite) and levels read and write head N for fixture N; no fixture's bindingKey is parsed.
--   RaveShow.baselineSource(manifest, levels, warn) -> BaselineSource?
--     the heads' BASELINE light source, backed by levels: for a fixture it reads its head number's level and gives it
--     as the intensity and white (WHITE) or the venue's own colour (nil). It fills one record, reused on every call
--     (ShowCore copies its fields at once). nil, warned, when two fixtures share an id (the source can't tell them
--     apart). RaveRig passes it to the venue session (VenueShow's deps)
--   RaveShow.new(deps) -> Outcome<RaveShow<V>>
--     the heads' renderer over deps.manifest; Reason.InvalidInput (warned) when two fixtures share an id, the manifest
--     has no floor zone (EclipseShow.baselineScan's) or no pit zone. It builds no show: deps.scenes (the venue
--     session) owns every compile
--   show.keys: every logged track's key (deps.tracks), sorted: the tracks the session warms
--   show.cuesOf(trackKey) -> { ClubRave.Cue }?
--     the heads' cue list for a logged track, deps.cues of its key and analysis, made once per track (a nil result
--     kept too); nil for a track deps.tracks lacks, with no deps.cues or where deps.cues gives nil: there the heads
--     keep the Kit cue map (brief 41 answer 9)
--   RaveShow.trackCues(cueKit, warnOnce) -> (trackKey, analysis) -> { ClubRave.Cue }?
--     the deps.cues RaveRig passes: Show/TrackCues.fromAnalysis over the analysis with cueKit
--     (Kit.ClubLife.Show.Cues) mapped onto TrackCues.CueParams once, so under Kit.ClubLife.Show.Heads the heads take
--     their drops, breaks, builds and bursts from the logged analysis. A report with a reason gives nil (the Kit cue
--     map for that track) and one with no bursts keeps the list; each warned through warnOnce (ClubWarn, module
--     RaveShow) with the track's key as the detail, so once per track.
--   RaveShow.showCues(cueKit, warnOnce) -> (trackKey, analysis) -> { TrackCues.Cue }?
--     the same cues as Show/TrackCues' own records (trackCues maps them onto ClubRave.Cue), the venue session's
--     trackCues (VenueTrack.CuesOf: the room's semantic stream takes its drops from them), with the same warnings
--   show.forcedScene() -> SceneId?
--     the scene deps.forced asks for (the player's Kit.ClubLife.Show.ForceScene attribute at runtime) when it is a
--     Show/ShowNames.SceneId value; nil without deps.forced, for no value, and for a value that names no scene (warned
--     once per value: the heads keep the plan). RaveRig passes it to the session as the frame's forced scene
--   show.sceneAt(trackKey, songTime) -> SceneId?
--     the scene the heads play at songTime: deps.scenes.sceneAt with forcedScene's scene (nil before the session has
--     compiled the track or where no cue covers the beat, BASELINE)
--   show.fill(target, frame, songTime, comfort) -> Reason?
--     the session frame's heads (frame.heads, frame.headCount, for frame.trackKey) on the target: for each fixture
--     whose head deps.levels knows (a level that isn't nil), writes target.aim[N] = deps.point of the point where its
--     beam at the intent's aim meets its target floor (nil when the intent has no aim): the pit zone's floor, or for a
--     VIP-tagged head under BASELINE the plane its scan target sits on, the pit's floor blended to its ledge zone's
--     floor by Show/BaselineScan.alternateWeight (so its ledge floor through its ledge half), and so the core's own
--     target. A VIP-tagged head's beam that misses that floor lands on the pit's floor, else its ledge zone's, when
--     it meets one within Throw: in the transition window before a change between BASELINE and another scene the
--     core blends its aim from one floor's target toward the other's while sceneAt names the outgoing scene.
--     The beam is Show/Aim.worldPointInto's point at Kit.ClubLife.Show.Throw (the heads' Range), into one
--     record per fixture; a beam that meets no floor within Throw keeps that Throw point, counted (show.fallbacks) and
--     warned once per fixture and case, the warning RaveShow.MissWarning[case] for RaveShow.ontoFloor's case
--     (Miss.Rising, Miss.Above or Miss.Beyond; Beyond is a scan target beyond Range of the head). Either way the point
--     is at most Range from the head, so ClubRig's HeadRange floor approach never moves it, and a Beyond point lies on
--     the core's own beam short of its floor.
--     target.heads[N] = the intent's intensity and target.headWhite[N] = whether its colour is WHITE (the reader's own
--     choice where the intent's colour is nil, the venue's own). Then target.blend = 1, target.speed = the largest
--     speed share any intent asks for (the bus carries one speed for every head, so the fastest head's share caps them
--     all; nil when none asks, ClubRig's own) times deps.capShare: an intent's share is of the manifest's caps, the
--     bus's of ClubRig's own. target.accel = math.rad(Kit.ClubLife.Rave.Cones.MomentAccel), so ClubRig slews like a
--     fixture with an acceleration limit as in a moment, when the scene (sceneAt) is any but BASELINE, a speed is
--     set and the player's reduce motion is off; else nil (ClubRig's own ease and caps: its reduce-motion calm cap
--     holds only there, as moments never run under reduce motion).
--     A frame with no intents (no track, a track not compiled yet or refused: the session warns its reasons) returns
--     Reason.Unknown and leaves the target untouched, so RaveRig keeps its own cone maths for that frame.
--   show.fallbacks() -> number
--     the aim points fill has kept at Throw because the beam met no floor within Throw, since new
--   RaveShow.ontoFloor(origin, p, floorY) -> Miss?
--     moves p (the beam's point at Throw from origin) along the beam onto the plane y = floorY and gives nil; or leaves
--     p and gives the case: Miss.Rising when the beam is level or rising, Miss.Above when it falls but the plane is at
--     or above origin, Miss.Beyond when it meets the plane past p
--   RaveShow.Miss, RaveShow.MissWarning: the cases ontoFloor gives, and the warning reason fill says for each
--   RaveShow.isWhite(color) -> boolean
--     whether a light's colour is WHITE, the white fill and BASELINE's light give
-- Allocation per fill: deps.point's result (a Vector3 value at runtime).
-- Names from EclipseShowNames and Show/ShowNames. Test: studio/club/tests/show/rave_show.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveShow. Mirror of studio/club/client/RaveShow.luau.
local ShowTypes = require("./Show/ShowTypes")
local ShowNames = require("./Show/ShowNames")
local EclipseShow = require("./EclipseShow")
local ClubWarn = require("./ClubWarn")
local Aim = require("./Show/Aim")
local ClubRave = require("./ClubRave")
local Names = require("./EclipseShowNames")
local TrackCues = require("./Show/TrackCues")
local BaselineScan = require("./Show/BaselineScan")

type Vec3 = ShowTypes.Vec3
type Reason = ShowTypes.Reason
type Manifest = ShowTypes.Manifest
type Outcome<T> = ShowTypes.Outcome<T>
type ComfortPolicy = ShowTypes.ComfortPolicy
type TrackAnalysis = ShowTypes.TrackAnalysis
type BaselineLight = ShowTypes.BaselineLight
type BaselineSource = ShowTypes.BaselineSource
type FixtureIntent = ShowTypes.FixtureIntent
type SceneId = ShowTypes.SceneId
type Zone = ShowTypes.Zone

local MODULE = "RaveShow"
local REASON = ShowNames.Reason
-- the warn keys of a track's cue report: no cue list (the heads keep the Kit cue map), no bursts looked for
local NO_CUES = "a track's analysis made no head cues; the heads keep the Kit cue map"
local NO_BURSTS = "a track's analysis gave no bursts; the heads take its drops, breaks and builds alone"
-- the warn key of a forced scene that names none
local NO_SCENE = "the forced scene attribute names no scene; the heads keep the plan"
-- the full blend: every head's aim is the bus's
local FULL_BLEND = 1
-- white light, in the core's linear RGB: a BASELINE head RaveRig lights white
local WHITE: Vec3 = table.freeze({ x = 1, y = 1, z = 1 })

-- the bus fields fill writes (RaveBus.Bus has them all), the aim points of type V (Vector3 at runtime)
export type Target<V> = {
	heads: { [number]: number },
	aim: { [number]: V },
	headWhite: { [number]: boolean },
	speed: number?,
	accel: number?,
	blend: number?,
}

-- Kit.ClubLife.Show.Cues: TrackCues.CueParams' values by Kit's names (Kit's comments say each)
export type CueKit = { PeakMargin: number, PeakMax: number, BurstRise: number, BurstWindow: number, BurstGap: number }

-- a logged track's heads' cue list from its key and analysis, or nil for the Kit cue map
export type CueMaker = (trackKey: string, analysis: TrackAnalysis) -> { ClubRave.Cue }?

-- the session frame's heads fill reads (VenueShow.Frame has them)
export type HeadsFrame = { trackKey: string?, heads: { FixtureIntent }, headCount: number }

-- the venue session's scene source (VenueShow's session.sceneAt)
export type SceneSource = { sceneAt: (trackKey: string, songTime: number, scene: SceneId?) -> SceneId? }

export type Deps<V> = {
	-- the heads' manifest, the venue's Manifest builder over its plan (the session's own)
	manifest: Manifest,
	kit: EclipseShow.KitInput,
	-- the logged analyses by track key (Show/TrackData)
	tracks: { [string]: TrackAnalysis },
	-- head N's level this frame and whether it is white (else the room's colour); a nil level: no such head
	levels: (head: number) -> (number?, boolean),
	-- a world point from the core's (Vector3.new at runtime)
	point: (x: number, y: number, z: number) -> V,
	-- the manifest's rate caps as a share of the renderer's own (ClubRig's): Kit.ClubLife.Rave.Cones.MomentSpeed
	capShare: number,
	-- the heads' cue list from a logged track's key and analysis (RaveShow.trackCues); nil, or a nil list: the heads
	-- keep the Kit cue map
	cues: CueMaker?,
	-- prints one warning line (Roblox's warn at runtime)
	warn: (message: string) -> (),
	-- the forced scene's raw value (the LocalPlayer's Kit.ClubLife.Show.ForceScene attribute at runtime); nil, or a
	-- nil value: the plan
	forced: (() -> unknown)?,
	-- the venue session's scenes
	scenes: SceneSource,
}

export type RaveShow<V> = {
	keys: { string },
	forcedScene: () -> SceneId?,
	sceneAt: (trackKey: string, songTime: number) -> SceneId?,
	fallbacks: () -> number,
	cuesOf: (trackKey: string) -> { ClubRave.Cue }?,
	fill: (target: Target<V>, frame: HeadsFrame, songTime: number, comfort: ComfortPolicy) -> Reason?,
}

local RaveShow = {}

-- why a beam meets no floor within Throw: it is level or rising, its floor is at or above the head, or it meets its
-- floor past Throw
export type Miss = "Rising" | "Above" | "Beyond"
local MISS: { Rising: Miss, Above: Miss, Beyond: Miss } = { Rising = "Rising", Above = "Above", Beyond = "Beyond" }
-- the warn key of each case: the aim point stays at Throw
local MISS_WARNING: { [Miss]: string } = {
	[MISS.Rising] = "a head's beam is level or rising, so it meets no floor; its aim point stays at Throw",
	[MISS.Above] = "a head's target floor is at or above the head; its aim point stays at Throw",
	[MISS.Beyond] = "a head's beam meets its floor past Throw (its scan target lies beyond Range); "
		.. "its aim point stays at Throw",
}
RaveShow.Miss = table.freeze(MISS)
RaveShow.MissWarning = table.freeze(MISS_WARNING)

-- each fixture's head number (its place in manifest.fixtures) by index and by id, or the first id two fixtures share
local function headsOf(manifest: Manifest): ({ number }, { [string]: number }, string?)
	local byIndex: { number }, byId: { [string]: number } = {}, {}
	for i, f in manifest.fixtures do
		if byId[f.id] ~= nil then
			return byIndex, byId, f.id
		end
		byIndex[i], byId[f.id] = i, i
	end
	return byIndex, byId, nil
end

-- a zone's floor height (a floor box's center.y, the box's bottom in general)
local function floorOf(zone: Zone): number
	return zone.center.y - zone.halfExtents.y
end

function RaveShow.ontoFloor(origin: Vec3, p: Vec3, floorY: number): Miss?
	local dy = p.y - origin.y
	if not (dy < 0) then
		return MISS.Rising
	end
	local s = (floorY - origin.y) / dy
	if not (s > 0) then
		return MISS.Above
	end
	if not (s <= 1) then
		return MISS.Beyond
	end
	p.x = origin.x + (p.x - origin.x) * s
	p.y = floorY
	p.z = origin.z + (p.z - origin.z) * s
	return nil
end

-- each fixture's ledge floor (nil when it has no alternate zone) and the pit's floor
local function floorsOf(manifest: Manifest, scan: ShowTypes.BaselineScan): ({ [number]: number }, number?)
	local zones: { [string]: Zone } = {}
	for _, z in manifest.zones do
		zones[z.id] = z
	end
	local pit = zones[Names.Zone.Pit]
	local ledges: { [number]: number } = {}
	for i, f in manifest.fixtures do
		local zoneId = scan.alternates[f.id]
		local ledge = if zoneId ~= nil then zones[zoneId] else nil
		if ledge ~= nil then
			ledges[i] = floorOf(ledge)
		end
	end
	return ledges, if pit ~= nil then floorOf(pit) else nil
end

function RaveShow.isWhite(color: Vec3): boolean
	return color.x == WHITE.x and color.y == WHITE.y and color.z == WHITE.z
end

function RaveShow.baselineSource(
	manifest: Manifest,
	levels: (head: number) -> (number?, boolean),
	warn: (message: string) -> ()
): BaselineSource?
	local _, headById, bad = headsOf(manifest)
	if bad ~= nil then
		warn(MODULE .. ": two fixtures share the id " .. bad .. "; the heads' BASELINE has no light source")
		return nil
	end
	local light: BaselineLight = { intensity = 0 }
	return function(fixtureId: string, _songTime: number, _beat: number): BaselineLight
		local n = headById[fixtureId]
		local level, white = nil, false
		if n ~= nil then
			level, white = levels(n)
		end
		light.intensity = if level ~= nil then level else 0
		light.color = if white then WHITE else nil
		return light
	end
end

function RaveShow.new<V>(deps: Deps<V>): Outcome<RaveShow<V>>
	local headOf, _, bad = headsOf(deps.manifest)
	if bad ~= nil then
		deps.warn(MODULE .. ": two fixtures share the id " .. bad .. "; RaveRig keeps its own cones")
		return { ok = false, reason = REASON.InvalidInput }
	end
	local manifest = deps.manifest
	local warnOnce = ClubWarn.new(MODULE, deps.warn)
	local fixtures, throw = manifest.fixtures, deps.kit.ClubLife.Show.Throw
	local scanned = EclipseShow.baselineScan(deps.kit, manifest)
	if scanned == nil then
		deps.warn(MODULE .. ": the manifest has no floor zone; RaveRig keeps its own cones")
		return { ok = false, reason = REASON.InvalidInput }
	end
	local scan: ShowTypes.BaselineScan = scanned
	local ledges, pitFloor = floorsOf(manifest, scan)
	if pitFloor == nil then
		deps.warn(MODULE .. ": the manifest has no pit zone; RaveRig keeps its own cones")
		return { ok = false, reason = REASON.InvalidInput }
	end
	local pit: number = pitFloor
	local accel = math.rad(deps.kit.ClubLife.Rave.Cones.MomentAccel)
	local fallbacks = 0
	-- each fixture's world aim point, rewritten in place every fill
	local points: { Vec3 } = table.create(#fixtures)
	for i in fixtures do
		points[i] = { x = 0, y = 0, z = 0 }
	end
	local function forcedScene(): SceneId?
		local read = deps.forced
		local value = if read ~= nil then read() else nil
		if value == nil then
			return nil
		end
		local scene: SceneId? = EclipseShow.sceneId(value)
		if scene == nil then
			warnOnce(NO_SCENE, tostring(value))
		end
		return scene
	end

	-- fixture i's target floor at songTime under BASELINE (baseline true) or another scene
	local function floorAt(i: number, baseline: boolean, songTime: number): number
		local ledge = ledges[i]
		if not baseline or ledge == nil then
			return pit
		end
		return pit + (ledge - pit) * BaselineScan.alternateWeight(scan, songTime)
	end

	-- fixture i's aim point on its floor, else at Throw (counted, warned once per fixture and case)
	local function aimPoint(i: number, pan: number, tilt: number, baseline: boolean, songTime: number): Vec3
		local fixture = fixtures[i]
		local p = Aim.worldPointInto(fixture, pan, tilt, throw, points[i])
		local miss: Miss? = RaveShow.ontoFloor(fixture.position, p, floorAt(i, baseline, songTime))
		local ledge = ledges[i]
		-- in the window before a change between BASELINE and another scene the core already blends a ledge head's aim
		-- from one floor's target toward the other's, while sceneAt still names the outgoing scene: its beam lands on
		-- the other of its two floors
		if miss ~= nil and ledge ~= nil then
			local origin = fixture.position
			if RaveShow.ontoFloor(origin, p, pit) == nil or RaveShow.ontoFloor(origin, p, ledge) == nil then
				miss = nil
			end
		end
		if miss ~= nil then
			fallbacks += 1
			warnOnce(MISS_WARNING[miss], fixture.id)
		end
		return p
	end

	-- the intents on the target, every reason already ruled out
	local function write(
		target: Target<V>,
		out: { ShowTypes.FixtureIntent },
		count: number,
		songTime: number,
		baseline: boolean,
		comfort: ComfortPolicy
	)
		local speed: number? = nil
		for i = 1, count do
			local n, intent = headOf[i], out[i]
			local level, white = deps.levels(n)
			local pan, tilt = intent.pan, intent.tilt
			if level ~= nil then
				if pan ~= nil and tilt ~= nil then
					local p = aimPoint(i, pan, tilt, baseline, songTime)
					target.aim[n] = deps.point(p.x, p.y, p.z)
				else
					target.aim[n] = nil
				end
				target.heads[n] = intent.intensity
				local color = intent.color
				target.headWhite[n] = if color ~= nil then RaveShow.isWhite(color) else white
			end
			local share = intent.speed
			if share ~= nil and (speed == nil or share > speed) then
				speed = share
			end
		end
		target.speed = if speed ~= nil then speed * deps.capShare else nil
		local slews = not baseline and speed ~= nil and not comfort.reduceMotion
		target.accel, target.blend = if slews then accel else nil, FULL_BLEND
	end

	local function sceneAt(trackKey: string, songTime: number): SceneId?
		return deps.scenes.sceneAt(trackKey, songTime, forcedScene())
	end

	local function fill(target: Target<V>, frame: HeadsFrame, songTime: number, comfort: ComfortPolicy): Reason?
		local trackKey, count = frame.trackKey, frame.headCount
		if trackKey == nil or count == 0 then
			return REASON.Unknown
		end
		local scene = sceneAt(trackKey, songTime)
		write(target, frame.heads, count, songTime, scene == nil or scene == ShowNames.SceneId.Baseline, comfort)
		return nil
	end

	local keys: { string } = {}
	for key in deps.tracks do
		table.insert(keys, key)
	end
	table.sort(keys)
	local cueLists: { [string]: { ClubRave.Cue } } = {}
	-- the tracks whose list was asked of deps.cues, a nil answer kept too, so none is made twice
	local asked: { [string]: boolean } = {}
	local function cuesOf(trackKey: string): { ClubRave.Cue }?
		local analysis, build = deps.tracks[trackKey], deps.cues
		if asked[trackKey] == nil and analysis ~= nil and build ~= nil then
			asked[trackKey] = true
			local made = build(trackKey, analysis)
			if made ~= nil then
				cueLists[trackKey] = made
			end
		end
		return cueLists[trackKey]
	end
	return {
		ok = true,
		value = {
			keys = keys,
			forcedScene = forcedScene,
			sceneAt = sceneAt,
			fallbacks = function(): number
				return fallbacks
			end,
			cuesOf = cuesOf,
			fill = fill,
		},
	}
end

function RaveShow.showCues(
	cueKit: CueKit,
	warnOnce: ClubWarn.Warner
): (trackKey: string, analysis: TrackAnalysis) -> { TrackCues.Cue }?
	local params: TrackCues.CueParams = {
		peakMargin = cueKit.PeakMargin,
		peakMax = cueKit.PeakMax,
		burstRise = cueKit.BurstRise,
		burstWindow = cueKit.BurstWindow,
		burstGap = cueKit.BurstGap,
	}
	return function(trackKey: string, analysis: TrackAnalysis): { TrackCues.Cue }?
		local made, report = TrackCues.fromAnalysis(analysis, params)
		local reason, bursts = report.reason, report.bursts
		if reason ~= nil then
			warnOnce(NO_CUES, trackKey .. ": " .. reason)
			return nil
		end
		if bursts ~= nil then
			warnOnce(NO_BURSTS, trackKey .. ": " .. bursts)
		end
		return made
	end
end

function RaveShow.trackCues(cueKit: CueKit, warnOnce: ClubWarn.Warner): CueMaker
	local cuesOf = RaveShow.showCues(cueKit, warnOnce)
	return function(trackKey: string, analysis: TrackAnalysis): { ClubRave.Cue }?
		local made = cuesOf(trackKey, analysis)
		if made == nil then
			return nil
		end
		local list: { ClubRave.Cue } = table.create(#made)
		for i, cue in made do
			list[i] = { t = cue.t, kind = cue.kind, peak = cue.peak }
		end
		return list
	end
end

return table.freeze(RaveShow)
