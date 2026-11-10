--!strict
-- The room's lasers and overhead loop on the show's room generators (brief 41 item 20, families 1 and 2 of
-- docs/detail-notes/show-control/eclipse-room.md): the venue adapter between a venue's values and the room generators'
-- contract (Show/RoomTypes). Pure Luau, no Roblox API, no Kit, no module-level state: a venue's values, its laser
-- mounts and loop rings, its generators' tuning and its flash gates are passed in, so two venues run side by side
-- (docs/detail-notes/show-control/venues.md).
--   RoomLights.rows(rooms, warn) -> { [string]: RoomRows }
--     a venue's Show.Rooms (by Show/ShowNames.SceneId field name, as Kit's Show tables key scenes: each { laser =
--     LaserRow, arch = ArchRow } and any other family's rows, the archive's strings) as rows by scene preset id
--     (ShowNames.SceneId's values, what step's input.scene carries), each string checked against Show/RoomNames; a
--     key that is no SceneId field name, or a row naming a value RoomNames lacks, is left out, warned once with its
--     key. BASELINE has no row (brief 41 answer 19: today's room)
--   RoomLights.projectors(mounts, centre, rayCount) -> { Projector }
--     one projector per laser mount ({x, y} in plan, the Plan's order), id Id.Projector .. its place, rayCount rays:
--     coordinate its place along the line from the first mount to the last (0 to 1; 0.5 for one mount) and side the
--     side of centre ({x, y}) it stands on along that line (-1 or +1), so mounts either side of the centre mirror
--   RoomLights.domains(rings) -> { ArchDomain }
--     one ring domain per ring { id, oval = {cx, cy, rx, ry}, count, origin }: its sampleCount the ring's segment
--     count, origin the plan angle u (0..1) of its sample 1, direction +1 (u rising, as the segments sort) and radius
--     its mean semi-axis over the largest ring's (the outermost 1)
--   RoomLights.pitch(y, rise, top) -> number
--     a ray's tilt in radians: y (0..1, clamped) of the way from rise to top, so never under rise (the lowest allowed,
--     above level) nor over top
--   RoomLights.sampleIndex(domain, u) -> number
--     the sample of domain nearest plan angle u (a turn's share), 1..sampleCount
--   RoomLights.isAccent(role) -> boolean
--     the role shows the room's one current accent; every other role (base, impact white, ambient) shows white, so a
--     frame maps only onto the room's existing colours
--   RoomLights.new(deps) -> Room
--     deps.projectors, deps.domains: the venue's records; deps.rows: rows(...)'s; deps.laserParams, deps.archParams:
--     the venue's Show/Lasers and Show/ArchFields tuning (nil, or records or tuning the generator refuses, warned once:
--     that family stays today's; Show/Lasers checks its tuning as it evaluates, a refusal warned per row); deps.gates:
--     the room's flash gates by family (Show/FlashGuard's plan; nil: each generator's own pulses with today's caps);
--     deps.accents: the venue's accent names to RoomAccent; deps.families: the venue's Show.Families switches;
--     deps.warn. room.lasers and room.laserById (by projector id), room.arch and room.archById (by domain id) are the
--     generators' frames, the same tables every step.
--   RoomLights.step(room, input) -> (lasers: boolean, loop: boolean)
--     this frame's room intent, the one seam where the room generators are called: with a row for input.scene (nil,
--     BASELINE or a scene with no row: none) it fills room.context from input (Show/RoomTypes.RoomContext; the cue's
--     beats are input's phrase) and evaluates each family whose switch is on, Show/Lasers and Show/ArchFields, each
--     with its gate (a stab or an impact the gate refuses holds at the floor; a row the generator refuses gives false
--     for the frame, warned once). Then today's cap, the final one: a sample rising faster than full scale over
--     input.rampGap seconds (the floor, whatever the cap) is an onset, and a projector's or domain's onset jumps only when
--     its own flash limiter takes it (FlashGuard.emitter at input.flashMaxRate, keyed FlashGuard.emitterKey of its family
--     and id, the keys the room's flash plan gives it), at least 1 / input.flashMaxRate after its last flash by the
--     room's frame clock; else its rising samples ramp at full scale a rampGap. The
--     capped levels are written back into the frames
--     (each ray's intensity, 0 for an invalid ray; each domain's levels). Returns which families the frames drive.
-- Allocation: new allocates; step allocates nothing.
-- Test: studio/club/tests/show/room_lights.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.RoomLights. Mirror of studio/club/client/RoomLights.luau.
local ArchFields = require("./Show/ArchFields")
local FlashGuard = require("./Show/FlashGuard")
local Lasers = require("./Show/Lasers")
local RoomNames = require("./Show/RoomNames")
local RoomTypes = require("./Show/RoomTypes")
local ShowNames = require("./Show/ShowNames")

type LaserRow = RoomTypes.LaserRow
type ArchRow = RoomTypes.ArchRow
type ArchParams = RoomTypes.ArchParams
type LaserParams = RoomTypes.LaserParams
type Projector = RoomTypes.Projector
type ArchDomain = RoomTypes.ArchDomain
type LaserFrame = RoomTypes.LaserFrame
type ArchFrame = RoomTypes.ArchFrame
type RoomContext = RoomTypes.RoomContext
type RoomAccent = RoomTypes.RoomAccent
type ColourRole = RoomTypes.ColourRole

-- one scene's rows for these two families
export type RoomRows = { laser: LaserRow, arch: ArchRow }
export type Families = { Lasers: boolean, Loop: boolean }
export type Ring = { id: string, oval: { number }, count: number, origin: number }
export type Warn = (reason: string, detail: string?) -> ()
export type Gates = { lasers: RoomTypes.FlashGate?, architecture: RoomTypes.FlashGate? }
export type Deps = {
	projectors: { Projector },
	domains: { ArchDomain },
	rows: { [string]: RoomRows },
	laserParams: LaserParams?,
	archParams: ArchParams?,
	gates: Gates,
	accents: { [string]: RoomAccent },
	families: Families,
	warn: Warn,
}
-- this frame's inputs: the scene, song time, beat and its period, the phrase's beats, the variation (an integer, as a
-- score cue's), the venue's accent name, the room-wide accent flag, energy, reduce motion, the flash cap, and the frame's
-- seconds
export type Input = {
	scene: string?,
	songTime: number,
	beat: number,
	beatSeconds: number,
	phraseStart: number,
	phraseEnd: number,
	variation: number,
	accent: string?,
	allAccent: boolean,
	energy: number,
	reduceMotion: boolean,
	flashMaxRate: number,
	rampGap: number,
	dt: number,
}
-- one projector's or domain's cap: each sample's shown and wanted level and its flash limiter key
-- (FlashGuard.emitterKey of its family and id)
type Limit = { shown: { number }, want: { number }, key: string }
export type Room = {
	deps: Deps,
	context: RoomContext,
	laserRig: Lasers.LaserRig?,
	lasers: { LaserFrame },
	laserById: { [string]: LaserFrame },
	archRig: ArchFields.ArchRig?,
	arch: { ArchFrame },
	archById: { [string]: ArchFrame },
	laserLimits: { Limit },
	archLimits: { Limit },
	flashes: FlashGuard.EmitterState,
	clock: number,
}

local RoomLights = {}

-- the reasons warned
local REFUSED = "a room row was refused; today's room plays this family"
local NO_RIG = "a family's records or tuning were refused; today's room plays it in every scene"

local FAMILY = RoomNames.RoomFamily
-- a limiter's last flash before its first: far enough back that the first flash is always free
local NO_FLASH = -math.huge

-- the ids this module gives: a projector's prefix
RoomLights.Id = table.freeze({ Projector = "laser_" })

-- a RoomNames table's values as a set (its values listed: a frozen record's values iterate untyped)
local function setOf(values: { string }): { [string]: boolean }
	local set = {}
	for _, v in values do
		set[v] = true
	end
	return table.freeze(set)
end
-- a scene's preset id by its ShowNames.SceneId field name (Show.Rooms' keys)
local SCENE_ID: { [string]: ShowNames.SceneId } = table.clone(ShowNames.SceneId)
local L, R, F = RoomNames.LaserLook, RoomNames.Relationship, RoomNames.ArchField
local LOOKS = setOf({
	L.NegativeSpace,
	L.Curtain,
	L.Pendulum,
	L.CounterSweep,
	L.Lattice,
	L.Scissors,
	L.FragmentedChase,
	L.ProgressiveStack,
	L.CollapseBloom,
	L.Fan,
	L.Tunnel,
	L.RhythmicGate,
})
local RELATIONSHIPS = setOf({ R.Identical, R.Mirrored, R.Inverted, R.Counterphase, R.Independent })
local FIELDS = setOf({
	F.BreathingHalo,
	F.LunarDrift,
	F.CounterRotation,
	F.Aurora,
	F.Clockwork,
	F.Alternate,
	F.BrokenOrbit,
	F.Barfill,
	F.Eclipse,
	F.RadialRipple,
	F.ConcentricImpact,
	F.FallingEmbers,
	F.PhaseLock,
	F.HoldRelease,
})

function RoomLights.rows(rooms: { [string]: RoomRows }, warn: Warn): { [string]: RoomRows }
	local out: { [string]: RoomRows } = {}
	for name, r in rooms do
		local scene = SCENE_ID[name]
		local l, a = r.laser, r.arch
		if scene == nil then
			warn("a room row's key is no ShowNames.SceneId field name; today's room plays it", name)
		elseif scene == ShowNames.SceneId.Baseline then
			warn("BASELINE keeps today's room; its row is left out", name)
		elseif LOOKS[l.look] == nil or RELATIONSHIPS[l.relationship] == nil or FIELDS[a.field] == nil then
			warn("a room row names a look, relationship or field Show/RoomNames lacks; today's room plays it", name)
		else
			out[scene] = r
		end
	end
	return out
end

function RoomLights.projectors(mounts: { { number } }, centre: { number }, rayCount: number): { Projector }
	local first, last = mounts[1], mounts[#mounts]
	local ax, ay = last[1] - first[1], last[2] - first[2]
	local len2 = ax * ax + ay * ay
	local out: { Projector } = {}
	for k, m in mounts do
		local along = if len2 > 0 then ((m[1] - first[1]) * ax + (m[2] - first[2]) * ay) / len2 else 0.5
		local off = (m[1] - centre[1]) * ax + (m[2] - centre[2]) * ay
		table.insert(out, {
			id = RoomLights.Id.Projector .. k,
			rayCount = rayCount,
			coordinate = along,
			side = if off < 0 then -1 else 1,
		})
	end
	return out
end

function RoomLights.domains(rings: { Ring }): { ArchDomain }
	local widest = 0
	for _, r in rings do
		widest = math.max(widest, (r.oval[3] + r.oval[4]) / 2)
	end
	local out: { ArchDomain } = {}
	for _, r in rings do
		table.insert(out, {
			id = r.id,
			topology = RoomNames.DomainTopology.Ring,
			sampleCount = r.count,
			origin = r.origin % 1,
			direction = 1,
			radius = if widest > 0 then (r.oval[3] + r.oval[4]) / 2 / widest else 1,
		})
	end
	return out
end

function RoomLights.pitch(y: number, rise: number, top: number): number
	return rise + (top - rise) * math.clamp(y, 0, 1)
end

function RoomLights.sampleIndex(domain: ArchDomain, u: number): number
	local n = domain.sampleCount
	local t = ((u - domain.origin) * domain.direction) % 1
	return math.round(t * n) % n + 1
end

function RoomLights.isAccent(role: ColourRole): boolean
	return role == RoomNames.ColourRole.Accent
end

-- a projector's or domain's cap over n samples, its limiter key entered in flashes as free (so a step's first flash
-- allocates nothing)
local function limitOf(n: number, key: string, flashes: FlashGuard.EmitterState): Limit
	flashes[key] = NO_FLASH
	return { shown = table.create(n, 0), want = table.create(n, 0), key = key }
end

-- the reason a family's rig or tuning was refused (nil: both taken), from their generator's Outcomes
local function refusal(rigOk: boolean, rigReason: string?, checked: boolean, checkReason: string?): string?
	if not rigOk then
		return rigReason
	elseif not checked then
		return checkReason
	end
	return nil
end

-- the lasers' rig, or nil (warned) when the projectors are refused
local function laserRigOf(deps: Deps): Lasers.LaserRig?
	if deps.laserParams == nil or #deps.projectors == 0 then
		return nil
	end
	local built = Lasers.new(deps.projectors)
	if not built.ok then
		deps.warn(NO_RIG, RoomNames.RoomFamily.Lasers .. " " .. built.reason)
		return nil
	end
	return built.value
end

-- the loop's rig, or nil (warned) when the domains or the tuning are refused
local function archRigOf(deps: Deps): ArchFields.ArchRig?
	local params = deps.archParams
	if params == nil or #deps.domains == 0 then
		return nil
	end
	local built = ArchFields.new(deps.domains)
	local checked = ArchFields.checkParams(params)
	if built.ok and checked.ok then
		return built.value
	end
	local why = refusal(
		built.ok,
		if not built.ok then built.reason else nil,
		checked.ok,
		if not checked.ok then checked.reason else nil
	)
	deps.warn(NO_RIG, RoomNames.RoomFamily.Architecture .. " " .. tostring(why))
	return nil
end

function RoomLights.new(deps: Deps): Room
	local laserRig, archRig = laserRigOf(deps), archRigOf(deps)
	local lasers: { LaserFrame } = if laserRig ~= nil then Lasers.frames(laserRig) else {}
	local arch: { ArchFrame } = if archRig ~= nil then ArchFields.frames(archRig) else {}
	local flashes = FlashGuard.emitters()
	local laserById, laserLimits = {}, {}
	for _, f in lasers do
		laserById[f.projectorId] = f
		table.insert(laserLimits, limitOf(#f.rays, FlashGuard.emitterKey(FAMILY.Lasers, f.projectorId), flashes))
	end
	local archById, archLimits = {}, {}
	for _, f in arch do
		archById[f.domainId] = f
		table.insert(archLimits, limitOf(#f.levels, FlashGuard.emitterKey(FAMILY.Architecture, f.domainId), flashes))
	end
	local context: RoomContext = {
		songTime = 0,
		beat = 0,
		beatSeconds = 0,
		cueStartBeat = 0,
		cueEndBeat = 0,
		variation = 0,
		accent = RoomNames.Accent.AccentA,
		allAccent = false,
		energy = 0,
		reduceMotion = false,
		flashMaxRate = 0,
	}
	return {
		deps = deps,
		context = context,
		laserRig = laserRig,
		lasers = lasers,
		laserById = laserById,
		archRig = archRig,
		arch = arch,
		archById = archById,
		laserLimits = laserLimits,
		archLimits = archLimits,
		flashes = flashes,
		clock = 0,
	}
end

-- the frame's context from input (the accent kept when input's names no RoomAccent)
local function fillContext(room: Room, input: Input)
	local c = room.context
	c.songTime, c.beat, c.beatSeconds = input.songTime, input.beat, input.beatSeconds
	c.cueStartBeat, c.cueEndBeat, c.variation = input.phraseStart, input.phraseEnd, input.variation
	local accent: RoomAccent? = if input.accent ~= nil then room.deps.accents[input.accent] else nil
	if accent ~= nil then
		c.accent = accent
	end
	c.allAccent, c.energy = input.allAccent, input.energy
	c.reduceMotion, c.flashMaxRate = input.reduceMotion, input.flashMaxRate
end

-- today's cap on one projector's or domain's wanted levels (lim.want, filled by the caller), into lim.shown
local function limit(room: Room, lim: Limit, input: Input)
	local ramp = input.dt / input.rampGap
	local shown, want = lim.shown, lim.want
	local rising = false
	for i, w in want do
		if w - shown[i] > ramp then
			rising = true
			break
		end
	end
	local jump = rising and FlashGuard.emitter(room.flashes, lim.key, room.clock, input.flashMaxRate)
	for i, w in want do
		shown[i] = if jump or w <= shown[i] + ramp then w else shown[i] + ramp
	end
end

local function stepLasers(room: Room, row: LaserRow, input: Input): boolean
	local deps = room.deps
	local rig, params = room.laserRig, deps.laserParams
	if rig == nil or params == nil or not deps.families.Lasers then
		return false
	end
	if not Lasers.evaluate(rig, row, room.context, params, deps.gates.lasers) then
		deps.warn(REFUSED, row.look)
		return false
	end
	for k, f in room.lasers do
		local lim = room.laserLimits[k]
		for i, r in f.rays do
			lim.want[i] = if r.valid then math.clamp(r.intensity, 0, 1) else 0
		end
		limit(room, lim, input)
		for i, r in f.rays do
			r.intensity = lim.shown[i]
		end
	end
	return true
end

local function stepLoop(room: Room, row: ArchRow, input: Input): boolean
	local deps = room.deps
	local rig, params = room.archRig, deps.archParams
	if rig == nil or params == nil or not deps.families.Loop then
		return false
	end
	if not ArchFields.evaluate(rig, row, room.context, params, deps.gates.architecture) then
		deps.warn(REFUSED, row.field)
		return false
	end
	for k, f in room.arch do
		local lim = room.archLimits[k]
		for i, v in f.levels do
			lim.want[i] = math.clamp(v, 0, 1)
		end
		limit(room, lim, input)
		for i in f.levels do
			f.levels[i] = lim.shown[i]
		end
	end
	return true
end

function RoomLights.step(room: Room, input: Input): (boolean, boolean)
	room.clock += input.dt
	local scene = input.scene
	local rows = if scene ~= nil and scene ~= ShowNames.SceneId.Baseline then room.deps.rows[scene] else nil
	if rows == nil then
		return false, false
	end
	fillContext(room, input)
	return stepLasers(room, rows.laser, input), stepLoop(room, rows.arch, input)
end

return table.freeze(RoomLights)
