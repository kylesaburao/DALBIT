--!strict
-- A venue's haze and mist on the show's scenes (brief 41 item 20, family 4 of docs/detail-notes/show-control/
-- eclipse-room.md), for RaveRig (the bus's only writer): each frame it turns the room composer's atmosphere output
-- (Show/RoomShow, evaluated by the venue's session) into the bus's haze field, which ClubRig, the haze's single writer,
-- shows in place of its own haze. Pure Luau, no Roblox API and no Kit: the caller passes the venue's Show and Rave
-- values, its Plan and its bus (docs/detail-notes/show-control/venues.md); every value is the handle's, none at module
-- level, so two venues run side by side. It compiles nothing: the session compiles the RoomShow with this module's
-- atmosphere config and rows.
--   RoomHaze.Zone.Pit, RoomHaze.Zone.Field: the atmosphere zones' ids
--   RoomHaze.zones(plan, haze) -> ({ AtmosphereZone }, number)
--     the pit (Plan.DANCE inset by DANCE_STEP, the Build's PitBox and PitSize) at weight haze.Base, and the silhouette
--     field (RaveHaze.hazeField's columns over the club box, Kit.clubPlate's, less the vestibule with its walls,
--     ClubLifeGeo's, laid out in construction terms as ClubRigHaze lays out its field, at haze.Cell and haze.Spread) at weight haze.Density - haze.Base, each with bias 0, so a field
--     density of 1 is today's haze in each; and the field's column count. With no columns the field is left out
--   RoomHaze.new(deps, bus) -> Handle
--     the venue's atmosphere rows by SceneId (h.rows, deps.show.Rooms by ShowNames.SceneId field name; a SceneId
--     other than BASELINE with no row warned once, it keeps today's haze) and its zones (h.zones). bus is the venue's
--     bus (RaveBus.of its id), whose haze field (bus.haze, colour roles from bus.ROLE) it alone writes
--   RoomHaze.params(atmosphere, seedKey) -> AtmosphereParams
--     a venue's calibration (its Show.Atmosphere) as the composer's AtmosphereParams, the puffs' seed keyed by seedKey
--     (the track's key) and their one emitter Puffs.Emitter; a preset name that is no AtmospherePreset is left out
--   RoomHaze.atmosphereConfig(h, trackKey, puffBeats) -> RoomShow.AtmosphereConfig
--     the composer's atmosphere input for one track: h.zones, RoomHaze.params of deps.show.Atmosphere keyed by the
--     track, and the beats a pulse_clouds puff may land on
--   RoomHaze.write(h, frame) -> { RoomEvent }
--     this frame's bus.haze, and the puffs that fire now (a shared empty list when none; read-only). bus.haze is nil
--     (ClubRig's own haze, and the caller's own puff on a drop) with deps.show.Families.Haze off, under the player's
--     reduce motion or Normal (frame.calm), on a bus with no ROLE (warned once, with the switch on), with no show
--     (frame.puffs nil: no track, or its RoomShow not compiled), and while frame.hasAtmosphere is false (BASELINE, a
--     scene with no row, a gap). The caller copies the frame's fields from its RoomShow, evaluated this frame:
--     hasAtmosphere and atmosphere from show.output, puffs from show.puffs. Otherwise, from the samples (in h.zones'
--     order):
--       pit   the pit zone's density, a multiple of the pit's build rate;
--       field, patch the field zone's density (of the pit's whole build rate), patch its accent share
--             (Rave.Mix.Accent / (White + Accent), Kit's RaveHaze_AccentShare) while the room has an accent, else 0;
--       mist  Rave.Haze.MistShare times the pit sample's mistShare, of the mist's build rate;
--       role  the sample's ColourRole as the bus's role (RoomRoles.of: base Wash, accent Accent, impact_white White,
--             ambient Blue);
--       burst the largest of the sample's lift, the last puff's (its intensity falling to 0 over its duration) and
--             frame.swell (HazeSwell.level's drop swell, held to 0..1), so the swell lifts the haze no further than a
--             full puff already does (brief 51 item 71: ECLIPSE's current values, no new maximum).
--     The samples' patchPhase stays unused: ClubRig keeps its patches' own drift. Puffs are frame.puffs played
--     through Show/EventCursor (RoomEvents.cursorEvents and byId), one cursor per show's list: a seek (frame.jumped), a
--     new show or a backward step fires nothing and clears the last puff's lift (I06, skip_on_seek)
--   RoomHaze.isActive(h) -> boolean
--     whether the last write set bus.haze (the caller's own drop puff stands down while it is)
--   RoomHaze.isPeak(h, event) -> boolean
--     whether a puff blows the machines' peak puff: its intensity at least Atmosphere.Puffs.PeakPuff
--   RoomHaze.off(h): bus.haze nil and the last puff cleared, so nothing carries over a hand-off
-- Allocation per frame: none after a show's first frame. Test: studio/club/tests/show/room_haze.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.RoomHaze. Mirror of studio/club/client/RoomHaze.luau.
local EventCursor = require("./Show/EventCursor")
local RoomEvents = require("./Show/RoomEvents")
local RoomNames = require("./Show/RoomNames")
local RoomShow = require("./Show/RoomShow")
local RoomTypes = require("./Show/RoomTypes")
local ShowNames = require("./Show/ShowNames")
local ShowTypes = require("./Show/ShowTypes")
local ClubWarn = require("./ClubWarn")
local RaveHaze = require("./RaveHaze")
local RoomRoles = require("./RoomRoles")

type AtmosphereRow = RoomTypes.AtmosphereRow
type AtmosphereZone = RoomTypes.AtmosphereZone
type AtmosphereSample = RoomTypes.AtmosphereSample
type AtmosphereParams = RoomTypes.AtmosphereParams
type AtmospherePreset = RoomTypes.AtmospherePreset
type PresetShape = RoomTypes.PresetShape
type RoomEvent = RoomTypes.RoomEvent
type SceneId = ShowTypes.SceneId

local MODULE = "RoomHaze"
-- an atmosphere zone's bias: none, so a zone's density is the field's times its weight
local NO_BIAS = 0
-- the puffs a quiet frame fires: none, shared and never written
local NONE: { RoomEvent } = table.freeze({})

local ZONE = table.freeze({ Pit = "pit", Field = "field" })
local PIT, FIELD = 1, 2
-- the most a burst lifts the haze (ClubRigHaze's opening, 0..1): a full puff's
local FULL_LIFT = 1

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
-- the venue's Rave values RoomHaze reads
export type HazeInput = { Density: number, Base: number, Cell: number, Spread: number, MistShare: number }
export type RaveInput = { Mix: { White: number, Accent: number }, Haze: HazeInput }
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

export type Deps = { show: ShowInput, rave: RaveInput, plan: PlanInput, warn: (message: string) -> () }

-- this frame's inputs, a caller-owned record refilled each frame: from the track's RoomShow evaluated at songTime this
-- frame, its puffs (show.puffs; nil: no show), whether it has atmosphere and its samples (show.output's); whether the
-- music jumped, whether the level is Normal (reduce motion included), whether the room has an accent and the drop's
-- swell (HazeSwell.level of the track at songTime, 0..1)
export type Frame = {
	puffs: { RoomEvent }?,
	hasAtmosphere: boolean,
	atmosphere: { AtmosphereSample },
	songTime: number,
	jumped: boolean,
	calm: boolean,
	accent: boolean,
	swell: number,
}

-- one show's puff cursor
type Entry = { cursor: EventCursor.EventCursor?, byId: { [string]: RoomEvent } }

export type Handle = {
	deps: Deps,
	bus: HazeBus,
	rows: { [SceneId]: AtmosphereRow },
	zones: { AtmosphereZone },
	accentShare: number,
	entries: { [{ RoomEvent }]: Entry },
	current: { RoomEvent }?,
	active: boolean,
	epoch: number,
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
-- every scene by its ShowNames.SceneId field name
local SCENE_BY_NAME: { [string]: SceneId } = table.clone(ShowNames.SceneId)
table.freeze(SCENE_BY_NAME)

-- a plan rect { x0, y0, x1, y1 } in construction terms { minX, minZ, maxX, maxZ } (Kit.world's: X = x, Z = -y), the
-- terms ClubRigHaze lays its field out in before it sets the field on the building frame
local function constructionRect(x0: number, y0: number, x1: number, y1: number): { number }
	return { math.min(x0, x1), math.min(-y0, -y1), math.max(x0, x1), math.max(-y0, -y1) }
end

function RoomHaze.zones(plan: PlanInput, haze: HazeInput): ({ AtmosphereZone }, number)
	local d, s = plan.DANCE, plan.DANCE_STEP
	local pit = constructionRect(d[1] + s, d[2] + s, d[3] - s, d[4] - s)
	local club =
		constructionRect(plan.INT_X + plan.INT_WALL, plan.PARTITION_Y + plan.PARTITION_T, plan.PLATE, plan.PLATE)
	local v, vw = plan.VESTIBULE, plan.VESTIBULE_WALL
	local vest = constructionRect(v[1], v[2] - vw, v[3] + vw, v[4] + vw)
	local columns = RaveHaze.hazeField(club[1], club[2], club[3], club[4], pit, haze.Cell, haze.Spread, vest)
	local zones: { AtmosphereZone } = { { id = ZONE.Pit, weight = haze.Base, bias = NO_BIAS } }
	if #columns > 0 then
		table.insert(zones, { id = ZONE.Field, weight = haze.Density - haze.Base, bias = NO_BIAS })
	end
	return zones, #columns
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

function RoomHaze.params(a: AtmosphereInput, seedKey: string): AtmosphereParams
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

function RoomHaze.new(deps: Deps, bus: HazeBus): Handle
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
		out = { pit = 0, field = 0, patch = 0, mist = 0, role = "", burst = nil },
		fired = {},
		puffAt = nil,
		puffLevel = 0,
		puffSeconds = 0,
		warnOnce = warnOnce,
	}
end

function RoomHaze.atmosphereConfig(h: Handle, trackKey: string, puffBeats: { number }): RoomShow.AtmosphereConfig
	return { zones = h.zones, params = RoomHaze.params(h.deps.show.Atmosphere, trackKey), puffBeats = puffBeats }
end

-- the show's puff cursor, made on its first frame (a cursor that can't be made warned once)
local function entryOf(h: Handle, list: { RoomEvent }): Entry
	local found = h.entries[list]
	if found ~= nil then
		return found
	end
	local made = EventCursor.new(RoomEvents.cursorEvents(list))
	local entry: Entry = { cursor = if made.ok then made.value else nil, byId = RoomEvents.byId(list) }
	if not made.ok then
		h.warnOnce("a show's puffs can't run; its haze has no puffs", made.reason)
	end
	h.entries[list] = entry
	return entry
end

-- the puffs firing now, through the entry's cursor; a jump or a new show fires none and clears the last puff
local function puffs(h: Handle, entry: Entry, songTime: number, jumped: boolean): { RoomEvent }
	local cursor = entry.cursor
	if jumped then
		h.puffAt = nil
	end
	if cursor == nil then
		return NONE
	end
	local fired = cursor.advance(h.epoch, songTime, jumped)
	if fired == nil or #fired == 0 then
		return NONE
	end
	table.clear(h.fired)
	for _, view in fired do
		local e = entry.byId[view.id]
		if e ~= nil then
			table.insert(h.fired, e)
			h.puffAt, h.puffLevel, h.puffSeconds = e.time, e.intensity, e.duration
		end
	end
	return h.fired
end

-- the last puff's lift now: its intensity falling to 0 over its duration
local function puffLift(h: Handle, songTime: number): number
	local at = h.puffAt
	if at == nil or h.puffSeconds <= 0 then
		return 0
	end
	return h.puffLevel * math.clamp(1 - (songTime - at) / h.puffSeconds, 0, 1)
end

-- fills h.out from the frame's samples; false when the composer has no atmosphere this frame
local function sampleInto(h: Handle, roles: Roles, frame: Frame): boolean
	local pit = frame.atmosphere[PIT]
	if not frame.hasAtmosphere or pit == nil then
		return false
	end
	local field = if #h.zones >= FIELD then frame.atmosphere[FIELD] else nil
	local total = if field ~= nil then field.density else 0
	local share = if frame.accent then h.accentShare else 0
	local out = h.out
	out.pit = pit.density
	out.field, out.patch = total * (1 - share), total * share
	out.mist = h.deps.rave.Haze.MistShare * pit.mistShare
	out.role = RoomRoles.of(roles, pit.role)
	out.burst = math.max(pit.lift, puffLift(h, frame.songTime), math.clamp(frame.swell, 0, FULL_LIFT))
	return true
end

function RoomHaze.write(h: Handle, frame: Frame): { RoomEvent }
	local roles, list = h.bus.ROLE, frame.puffs
	local on = h.deps.show.Families.Haze
	if on and roles == nil then
		h.warnOnce("the bus carries no haze roles (RaveBus without its haze field); the haze keeps its own")
	end
	if roles == nil or not on or frame.calm or list == nil then
		RoomHaze.off(h)
		return NONE
	end
	local jumped = frame.jumped
	if list ~= h.current then
		h.current, h.epoch, jumped = list, h.epoch + 1, true
	end
	local fired = puffs(h, entryOf(h, list), frame.songTime, jumped)
	h.active = sampleInto(h, roles, frame)
	h.bus.haze = if h.active then h.out else nil
	return if h.active then fired else NONE
end

function RoomHaze.isActive(h: Handle): boolean
	return h.active
end

function RoomHaze.isPeak(h: Handle, event: RoomEvent): boolean
	return event.intensity >= h.deps.show.Atmosphere.Puffs.PeakPuff
end

function RoomHaze.off(h: Handle)
	h.bus.haze = nil
	h.current, h.puffAt, h.active = nil, nil, false
end

return table.freeze(RoomHaze)
