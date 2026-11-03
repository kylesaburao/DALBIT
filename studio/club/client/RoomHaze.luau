--!strict
-- A venue's haze and mist on the show's scenes (brief 41 item 20, family 4 of docs/detail-notes/show-control/
-- eclipse-room.md), for RaveRig (the bus's only writer): each frame it turns the room's atmosphere (Show/Atmosphere,
-- injected) into the bus's haze field, which ClubRig, the haze's single writer, shows in place of its own haze. Pure
-- Luau, no Roblox API and no Kit: the caller passes the venue's Show and Rave values, its Plan, its scores, the
-- generator and the bus (docs/detail-notes/show-control/venues.md); every value is the handle's, none at module level,
-- so two venues run side by side.
--   RoomHaze.Zone.Pit, RoomHaze.Zone.Field: the atmosphere zones' ids
--   RoomHaze.zones(plan, haze) -> ({ AtmosphereZone }, number)
--     the pit (Plan.DANCE inset by DANCE_STEP, the Build's PitMin..PitMax) at weight haze.Base, and the silhouette
--     field (RaveHaze.hazeField's columns over the club box, Kit.clubBox's, less the vestibule with its walls,
--     ClubLifeGeo's, at haze.Cell and haze.Spread) at weight haze.Density - haze.Base, each with bias 0, so a field
--     density of 1 is today's haze in each; and the field's column count. With no columns the field is left out
--   RoomHaze.spans(score, map, rows, barBeats) -> { AtmosphereSpan }
--     one span per score cue that lasts (BeatMap.timeAt of its beats), its row rows[sceneId] (nil: BASELINE, or a
--     scene with no row), a pulse_clouds span's puffTimes its bar starts (every barBeats beats from its start)
--   RoomHaze.new(deps, bus) -> Handle
--     the venue's atmosphere rows by SceneId (deps.show.Rooms by ShowNames.SceneId field name; a SceneId other than
--     BASELINE with no row warned once, it keeps today's haze), its calibration (deps.show.Atmosphere) and zones;
--     bus is the venue's bus (RaveBus.of its id), whose haze field (bus.haze, colour roles from bus.ROLE) it alone writes
--   RoomHaze.write(h, frame) -> { RoomEvent }
--     this frame's bus.haze, and the puffs that fire now (a shared empty list when none; read-only). bus.haze is nil
--     (ClubRig's own haze, and the caller's own puff on a drop) with deps.show.Families.Haze off, under the player's
--     reduce motion or Normal (frame.calm), on a bus with no ROLE (warned once), with no track, before the track's score is ready, and under BASELINE, a
--     gap or after the last span (Atmosphere.sample false). Otherwise, from the atmosphere's pit and field samples:
--       pit   the pit zone's density, a multiple of the pit's build rate;
--       field, patch the field zone's density (of the pit's whole build rate), patch its accent share
--             (Rave.Mix.Accent / (White + Accent), Kit's RaveHaze_AccentShare) while the room has an accent, else 0;
--       mist  Rave.Haze.MistShare times the sample's mistShare, of the mist's build rate;
--       role  the sample's ColourRole as the bus's role: base Wash, accent Accent, impact_white White, ambient Blue;
--       burst the larger of the sample's lift and the last puff's (its intensity falling to 0 over its duration).
--     The sample's patchPhase stays unused: ClubRig keeps its patches' own drift. Each track's atmosphere compiles
--     once per score (Atmosphere.compile; a refusal warned once, the track keeps today's haze). Puffs come through
--     Show/EventCursor: a seek (frame.jumped), a new score or a backward step fires nothing and clears the last puff's
--     lift (I06, skip_on_seek)
--   RoomHaze.isActive(h) -> boolean
--     whether the last write set bus.haze (the caller's own drop puff stands down while it is)
--   RoomHaze.isPeak(h, event) -> boolean
--     whether a puff blows the machines' peak puff: its intensity at least Atmosphere.Puffs.PeakPuff
--   RoomHaze.off(h): bus.haze nil and the last puff cleared, so nothing carries over a hand-off
-- Allocation per frame: none after a score's first frame. Test: studio/club/tests/show/room_haze.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.RoomHaze. Mirror of studio/club/client/RoomHaze.luau.
local BeatMap = require("./Show/BeatMap")
local EventCursor = require("./Show/EventCursor")
local RoomNames = require("./Show/RoomNames")
local RoomTypes = require("./Show/RoomTypes")
local ShowNames = require("./Show/ShowNames")
local ShowTypes = require("./Show/ShowTypes")
local ClubWarn = require("./ClubWarn")
local RaveHaze = require("./RaveHaze")

type AtmosphereRow = RoomTypes.AtmosphereRow
type AtmosphereZone = RoomTypes.AtmosphereZone
type AtmosphereSpan = RoomTypes.AtmosphereSpan
type AtmosphereSample = RoomTypes.AtmosphereSample
type AtmosphereParams = RoomTypes.AtmosphereParams
type AtmospherePreset = RoomTypes.AtmospherePreset
type PresetShape = RoomTypes.PresetShape
type RoomEvent = RoomTypes.RoomEvent
type ColourRole = RoomTypes.ColourRole
type SceneId = ShowTypes.SceneId
type ShowScore = ShowTypes.ShowScore
type ShowEvent = ShowTypes.ShowEvent
type Outcome<T> = ShowTypes.Outcome<T>

local MODULE = "RoomHaze"
-- an atmosphere zone's bias: none, so a zone's density is the field's times its weight
local NO_BIAS = 0
-- the puffs a quiet frame fires: none, shared and never written
local NONE: { RoomEvent } = table.freeze({})

local ZONE = table.freeze({ Pit = "pit", Field = "field" })
local PIT, FIELD = 1, 2

-- the bus's haze field (RaveBus.Haze) and its colour roles (RaveBus.Roles)
export type HazeField = { pit: number, field: number, patch: number, mist: number, role: string, burst: number? }
export type Roles = { White: string, Accent: string, Blue: string, Wash: string }
-- ROLE nil: a bus with no haze field yet, so the haze keeps its own (warned once)
export type HazeBus = { haze: HazeField?, ROLE: Roles? }

export type Rect = { number }
-- the Plan values the zones read
export type PlanInput = {
	DANCE: Rect,
	DANCE_STEP: number,
	INT_X: number,
	INT_WALL: number,
	PARTITION_Y: number,
	PARTITION_T: number,
	PLATE: number,
	VESTIBULE: Rect,
	VESTIBULE_WALL: number,
}
-- the venue's Rave.Haze values RoomHaze reads
export type HazeInput = { Density: number, Base: number, Cell: number, Spread: number, MistShare: number }
export type RaveInput = { BarBeats: number, Mix: { White: number, Accent: number }, Haze: HazeInput }
export type ShapeInput = { Target: number, Drift: number, Lift: number, MistShare: number, SourceScale: number? }
export type AtmosphereInput = {
	Presets: { [string]: ShapeInput },
	SourceCap: number,
	InitialDensity: number,
	BaselineResponseSeconds: number,
	FadeSteps: number,
	TransitionSeconds: number,
	NoiseInterval: number,
	NoiseDepth: number,
	Puffs: {
		Enabled: boolean,
		Share: number,
		MaxPerSong: number,
		Cooldown: number,
		MaxLate: number,
		Duration: number,
		Pulse: number,
		Impact: number,
		PeakPuff: number,
		Emitter: string,
	},
}
export type RowInput = { preset: string, multiplier: number, responseSeconds: number }
-- the venue's Show values RoomHaze reads
export type ShowInput = {
	Families: { Haze: boolean },
	Rooms: { [string]: { atmosphere: RowInput } },
	Atmosphere: AtmosphereInput,
}

-- the injected atmosphere generator, Show/Atmosphere's API over its track type T
export type Generator<T> = {
	compile: (input: { spans: { AtmosphereSpan }, zones: { AtmosphereZone }, params: AtmosphereParams }) -> Outcome<T>,
	newSample: () -> AtmosphereSample,
	sample: (track: T, zoneIndex: number, songTime: number, role: ColourRole, out: AtmosphereSample) -> boolean,
	puffs: (track: T) -> { RoomEvent },
}

export type ScoreOf = (trackKey: string) -> (ShowScore?, BeatMap.BeatMap?)

export type Deps<T> = {
	show: ShowInput,
	rave: RaveInput,
	plan: PlanInput,
	atmosphere: Generator<T>,
	-- the score the venue's show plays on a track and its beat map (RaveShow's scoreOf); nil while it isn't ready
	scoreOf: ScoreOf,
	warn: (message: string) -> (),
}

-- this frame's inputs, a caller-owned record refilled each frame
export type Frame = { trackKey: string?, songTime: number, jumped: boolean, calm: boolean, accent: boolean }

-- one score's compiled atmosphere and its puffs' cursor (track nil: refused)
type Entry<T> = { track: T?, cursor: EventCursor.EventCursor?, byId: { [string]: RoomEvent } }

export type Handle<T> = {
	deps: Deps<T>,
	bus: HazeBus,
	rows: { [SceneId]: AtmosphereRow },
	zones: { AtmosphereZone },
	accentShare: number,
	entries: { [ShowScore]: Entry<T> },
	current: ShowScore?,
	active: boolean,
	epoch: number,
	pit: AtmosphereSample,
	field: AtmosphereSample,
	out: HazeField,
	fired: { RoomEvent },
	puffAt: number?,
	puffLevel: number,
	puffSeconds: number,
	warnOnce: ClubWarn.Warner,
}

local RoomHaze = {}
RoomHaze.Zone = ZONE

-- every AtmospherePreset value, to read Kit's preset strings as the union
local PRESET_BY_NAME: { [string]: AtmospherePreset } = table.clone(RoomNames.AtmospherePreset)
local PRESETS: { [string]: AtmospherePreset } = {}
for _, preset: AtmospherePreset in PRESET_BY_NAME do
	PRESETS[preset] = preset
end
table.freeze(PRESETS)
-- the colour roles, typed as their union
local COLOUR: { Base: ColourRole, Accent: ColourRole, ImpactWhite: ColourRole, Ambient: ColourRole } =
	RoomNames.ColourRole
-- every scene by its ShowNames.SceneId field name
local SCENE_BY_NAME: { [string]: SceneId } = table.clone(ShowNames.SceneId)
table.freeze(SCENE_BY_NAME)

-- a plan rect { x0, y0, x1, y1 } as world X and Z { minX, minZ, maxX, maxZ } (Kit.world: X = x, Z = -y)
local function worldRect(x0: number, y0: number, x1: number, y1: number): { number }
	return { math.min(x0, x1), math.min(-y0, -y1), math.max(x0, x1), math.max(-y0, -y1) }
end

function RoomHaze.zones(plan: PlanInput, haze: HazeInput): ({ AtmosphereZone }, number)
	local d, s = plan.DANCE, plan.DANCE_STEP
	local pit = worldRect(d[1] + s, d[2] + s, d[3] - s, d[4] - s)
	local club = worldRect(plan.INT_X + plan.INT_WALL, plan.PARTITION_Y + plan.PARTITION_T, plan.PLATE, plan.PLATE)
	local v, vw = plan.VESTIBULE, plan.VESTIBULE_WALL
	local vest = worldRect(v[1], v[2] - vw, v[3] + vw, v[4] + vw)
	local columns = RaveHaze.hazeField(club[1], club[2], club[3], club[4], pit, haze.Cell, haze.Spread, vest)
	local zones: { AtmosphereZone } = { { id = ZONE.Pit, weight = haze.Base, bias = NO_BIAS } }
	if #columns > 0 then
		table.insert(zones, { id = ZONE.Field, weight = haze.Density - haze.Base, bias = NO_BIAS })
	end
	return zones, #columns
end

-- a pulse_clouds span's bar starts in song seconds, inside [startTime, endTime)
local function barTimes(map: BeatMap.BeatMap, startBeat: number, endBeat: number, barBeats: number, endTime: number)
	local out: { number } = {}
	local beat = startBeat + barBeats
	while beat < endBeat do
		local t = BeatMap.timeAt(map, beat)
		if t ~= nil and t < endTime then
			table.insert(out, t)
		end
		beat += barBeats
	end
	return out
end

function RoomHaze.spans(
	score: ShowScore,
	map: BeatMap.BeatMap,
	rows: { [SceneId]: AtmosphereRow },
	barBeats: number
): { AtmosphereSpan }
	local spans: { AtmosphereSpan } = {}
	for _, cue in score.cues do
		local startTime, endTime = BeatMap.timeAt(map, cue.startBeat), BeatMap.timeAt(map, cue.endBeat)
		if startTime ~= nil and endTime ~= nil and endTime > startTime then
			local row: AtmosphereRow? = if cue.sceneId ~= ShowNames.SceneId.Baseline then rows[cue.sceneId] else nil
			local puffs = if row ~= nil and row.preset == RoomNames.AtmospherePreset.PulseClouds
				then barTimes(map, cue.startBeat, cue.endBeat, barBeats, endTime)
				else nil
			table.insert(spans, { startTime = startTime, endTime = endTime, row = row, puffTimes = puffs })
		end
	end
	return spans
end

-- the venue's rows by SceneId; a SceneId (not BASELINE) with no row, or a row whose preset isn't one, warned once
local function rowsOf(show: ShowInput, warnOnce: ClubWarn.Warner): { [SceneId]: AtmosphereRow }
	local rows: { [SceneId]: AtmosphereRow } = {}
	for name: string, id: SceneId in SCENE_BY_NAME do
		local given = show.Rooms[name]
		local preset: AtmospherePreset? = if given ~= nil then PRESETS[given.atmosphere.preset] else nil
		if given ~= nil and preset ~= nil then
			local a = given.atmosphere
			rows[id] = { preset = preset, multiplier = a.multiplier, responseSeconds = a.responseSeconds }
		elseif id ~= ShowNames.SceneId.Baseline then
			warnOnce("a scene has no atmosphere row; it keeps today's haze", name)
		end
	end
	return rows
end

-- the calibration as AtmosphereParams, its puffs' seed keyed by the track
local function paramsOf(a: AtmosphereInput, seedKey: string): AtmosphereParams
	local presets: { [AtmospherePreset]: PresetShape } = {}
	for name, shape in a.Presets do
		local preset: AtmospherePreset? = PRESETS[name]
		if preset ~= nil then
			presets[preset] = {
				target = shape.Target,
				drift = shape.Drift,
				lift = shape.Lift,
				mistShare = shape.MistShare,
				sourceScale = shape.SourceScale,
			}
		end
	end
	local p = a.Puffs
	return {
		presets = presets,
		sourceCap = a.SourceCap,
		initialDensity = a.InitialDensity,
		baselineResponseSeconds = a.BaselineResponseSeconds,
		fadeSteps = a.FadeSteps,
		transitionSeconds = a.TransitionSeconds,
		noiseInterval = a.NoiseInterval,
		noiseDepth = a.NoiseDepth,
		puffs = {
			enabled = p.Enabled,
			share = p.Share,
			maxPerSong = p.MaxPerSong,
			cooldown = p.Cooldown,
			maxLate = p.MaxLate,
			duration = p.Duration,
			pulseIntensity = p.Pulse,
			impactIntensity = p.Impact,
			emitterIds = { p.Emitter },
			seedKey = seedKey,
		},
	}
end

function RoomHaze.new<T>(deps: Deps<T>, bus: HazeBus): Handle<T>
	local warnOnce = ClubWarn.new(MODULE, deps.warn)
	local zones, columns = RoomHaze.zones(deps.plan, deps.rave.Haze)
	if columns == 0 then
		warnOnce("the club's haze field has no columns; the pit's haze alone follows the show")
	end
	local mix = deps.rave.Mix
	return {
		deps = deps,
		bus = bus,
		rows = rowsOf(deps.show, warnOnce),
		zones = zones,
		accentShare = mix.Accent / (mix.White + mix.Accent),
		entries = {},
		current = nil,
		active = false,
		epoch = 0,
		pit = deps.atmosphere.newSample(),
		field = deps.atmosphere.newSample(),
		out = { pit = 0, field = 0, patch = 0, mist = 0, role = "", burst = nil },
		fired = {},
		puffAt = nil,
		puffLevel = 0,
		puffSeconds = 0,
		warnOnce = warnOnce,
	}
end

-- the score's compiled atmosphere, made on its first frame (a refusal warned once and kept)
local function entryOf<T>(h: Handle<T>, trackKey: string, score: ShowScore, map: BeatMap.BeatMap): Entry<T>
	local found = h.entries[score]
	if found ~= nil then
		return found
	end
	local deps = h.deps
	local spans = RoomHaze.spans(score, map, h.rows, deps.rave.BarBeats)
	local built = deps.atmosphere.compile({
		spans = spans,
		zones = h.zones,
		params = paramsOf(deps.show.Atmosphere, trackKey),
	})
	local entry: Entry<T> = { track = nil, cursor = nil, byId = {} }
	if built.ok then
		entry.track = built.value
		local views: { ShowEvent } = {}
		for _, e in deps.atmosphere.puffs(built.value) do
			entry.byId[e.id] = e
			table.insert(views, { id = e.id, time = e.time, maxLate = e.maxLate, recovery = e.recovery })
		end
		local cursor = EventCursor.new(views)
		entry.cursor = if cursor.ok then cursor.value else nil
		if not cursor.ok then
			h.warnOnce("a track's puffs can't run (" .. cursor.reason .. "); its haze has no puffs", trackKey)
		end
	else
		h.warnOnce("a track's atmosphere can't compile (" .. built.reason .. "); it keeps today's haze", trackKey)
	end
	h.entries[score] = entry
	return entry
end

-- the puffs firing now, through the entry's cursor; a jump or a new score fires none and clears the last puff
local function puffs<T>(h: Handle<T>, entry: Entry<T>, songTime: number, jumped: boolean): { RoomEvent }
	local cursor = entry.cursor
	if cursor == nil then
		return NONE
	end
	if jumped then
		h.puffAt = nil
	end
	local fired = cursor.advance(h.epoch, songTime, jumped)
	if fired == nil or #fired == 0 then
		return NONE
	end
	table.clear(h.fired)
	for _, view in fired do
		local e = entry.byId[view.id]
		table.insert(h.fired, e)
		h.puffAt, h.puffLevel, h.puffSeconds = e.time, e.intensity, e.duration
	end
	return h.fired
end

-- the last puff's lift now: its intensity falling to 0 over its duration
local function puffLift<T>(h: Handle<T>, songTime: number): number
	local at = h.puffAt
	if at == nil or h.puffSeconds <= 0 then
		return 0
	end
	return h.puffLevel * math.clamp(1 - (songTime - at) / h.puffSeconds, 0, 1)
end

-- the bus's role for a ColourRole
local function roleOf(roles: Roles, role: ColourRole): string
	local R = COLOUR
	if role == R.Accent then
		return roles.Accent
	elseif role == R.ImpactWhite then
		return roles.White
	elseif role == R.Ambient then
		return roles.Blue
	end
	return roles.Wash
end

-- fills h.out from the samples at songTime; false when the atmosphere has no intent there
local function sampleInto<T>(h: Handle<T>, track: T, roles: Roles, frame: Frame): boolean
	local gen = h.deps.atmosphere
	local role: ColourRole = if frame.accent then COLOUR.Accent else COLOUR.Base
	if not gen.sample(track, PIT, frame.songTime, role, h.pit) then
		return false
	end
	local out, pit = h.out, h.pit
	local total = 0
	if #h.zones >= FIELD and gen.sample(track, FIELD, frame.songTime, role, h.field) then
		total = h.field.density
	end
	local share = if frame.accent then h.accentShare else 0
	out.pit = pit.density
	out.field, out.patch = total * (1 - share), total * share
	out.mist = h.deps.rave.Haze.MistShare * pit.mistShare
	out.role = roleOf(roles, pit.role)
	out.burst = math.max(pit.lift, puffLift(h, frame.songTime))
	return true
end

function RoomHaze.write<T>(h: Handle<T>, frame: Frame): { RoomEvent }
	local bus = h.bus
	local trackKey, roles = frame.trackKey, bus.ROLE
	local on = h.deps.show.Families.Haze
	if on and roles == nil then
		h.warnOnce("the bus carries no haze roles (RaveBus without its haze field); the haze keeps its own")
	end
	if roles == nil or not on or frame.calm or trackKey == nil then
		RoomHaze.off(h)
		return NONE
	end
	local score, map = h.deps.scoreOf(trackKey)
	if score == nil or map == nil then
		RoomHaze.off(h)
		return NONE
	end
	local entry = entryOf(h, trackKey, score, map)
	local track = entry.track
	if track == nil then
		RoomHaze.off(h)
		return NONE
	end
	local jumped = frame.jumped
	if score ~= h.current then
		h.current, h.epoch, jumped = score, h.epoch + 1, true
	end
	local fired = puffs(h, entry, frame.songTime, jumped)
	h.active = sampleInto(h, track, roles, frame)
	bus.haze = if h.active then h.out else nil
	return if h.active then fired else NONE
end

function RoomHaze.isActive<T>(h: Handle<T>): boolean
	return h.active
end

function RoomHaze.isPeak<T>(h: Handle<T>, event: RoomEvent): boolean
	return event.intensity >= h.deps.show.Atmosphere.Puffs.PeakPuff
end

function RoomHaze.off<T>(h: Handle<T>)
	h.bus.haze = nil
	h.current, h.puffAt, h.active = nil, nil, false
end

return table.freeze(RoomHaze)
