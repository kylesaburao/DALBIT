--!strict
-- ECLIPSE's light rig: ClubRig's state, the one record ClubRig (Build.ClubRig, the facade) and its parts share. ClubRig
-- makes it once at start and hands it to each part; nothing else holds it.
--   ClubRigState.new(rig, script, clubLife, music, analyzer, cfg, fx, bus, cueReader) -> State
-- State: each field and its one writer (the values a frame derives are rewritten each frame, never allocated).
--   rig, script, clubLife, music, analyzer, cfg, fx, bus, cueReader
--                        the rig model, ClubRig's script, ReplicatedStorage.ClubLife, the set's AudioPlayer, the
--                        analyzer on it, the build values (ClubRigConfig), the lookups (ClubRigFixtures), the rave bus
--                        (ClubRigBus) and the cue map's reader (ClubCues) (ClubRig, at start)
--   clock, offset, t     seconds of frames, the drift toward the server's clock, the shared clock (ClubRigLevels.clock;
--                        ClubRigLevels.resume clears offset)
--   dt, cue, life, calm  this frame's step, the rig's Cue, ClubLife as found this frame and the local player's reduce
--                        motion (ClubRig's frame)
--   level, peak, lvl, move, ledLvl, settle, swell, swellLift, heard, fast, slow
--                        the music's level and its averages; fast and slow start at the first level heard (heard)
--                        (ClubRigLevels.step; ClubRigLevels.resume clears heard)
--   bandHeard, bandFast, bandSlow, lastOnset, beatEnv
--                        the Beat's low band averages (from the first band heard), its last onset and envelope
--                        (ClubRigLevels.beat; ClubRigLevels.resume clears bandHeard)
--   said                 the warnings said once, by reason (ClubRigHook.warnOnce)
--   owns, raving, looping, raveFlash, boostAt, raveAccent, raveAccentLens, cones, calmCap, room, vipLevels, lamps
--                        the rave's ask and the bus's reads this frame (ClubRigHook.ask; lamps the pattern slot's,
--                        RaveBus's lamps, nil with no pattern)
--   lampAccents, lampWhite
--                        the pattern slot's lamp colours, the lasers' (CoordVenueLamps.colours over Kit; ClubRig, at
--                        start; none and the rig's white until then)
--   strobeFire, strobeLevel
--                        each strobe's last flashed fire beat by its number (CoordVenueLamps.flashed) and the level of its
--                        pattern flash by place, nil outside one (ClubRigLook.flashes)
--   lampLed, lampWallColour, lampWallBuilt
--                        the LED walls' pattern levels by wall key, the LED wall's pattern colour written last (nil: its
--                        built colours) and each of its panels' built colour (ClubRigLed.walls)
--   dropUntil, peakUntil, rampUntil, drops, cuePos, holdDrops, holdPeaks, burst
--                        the drops, peaks and the cue map's ramps (ClubRigDrops)
--   emitters, strobeKeys, headKeys
--                        the venue's flash limiter (FlashGuard.emitters: each lamp's last accepted flash, its strobes',
--                        its heads' and the inlay's tiles') and each strobe's and head's limiter key, by its place in
--                        fx.strobes and fx.heads (ClubRig, at start: a strobe's id is Rig.Strobes and its place, a
--                        head's its number; ClubRigInlay adds its tiles' keys)
--   down, headsDown, headBoost, raveBoost, strobing, flashing, headStrobing, headFlashing, strobeLit, headOn, headLit
--                        this frame's flashes (ClubRigLook.flashes): per lamp, each strobe lit (strobeLit) and each
--                        head flashing at all (headOn) and lit (headLit), by place; the rest true when any lamp is
--   off, hold, steady, glow, fan, fanOn, open, beamLvl, shaft, breath, spread
--                        this frame's looks and the eased levels they keep (ClubRigLook.levels; breath as the pars leave
--                        it, ClubRigPars.pars)
--   washFrom, washTo, fadeAt, phraseAt, wasDrop, wasBurst, washColor, lensColor, washSeq, washLast
--                        the wash's colour (ClubRigLook.wash)
--   parts, frames        the heads' parts and CFrames for one BulkMoveTo (ClubRigHeads)
--   hazeFrame, hazeLast, hazeLook, hazeEmission, mistLast, field, fieldShape
--                        the frame's haze values, the haze's last colour and looks, and the silhouette haze's field
--                        (ClubRigHaze)
--   fanT, rays, exclude  the lasers' last transparency and their rays (ClubRigLasers)
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigState. Mirror of studio/club/client/ClubRigState.luau in the
-- project folder.
local ClubCues = require("./ClubCues")
local ClubRigBus = require("./ClubRigBus")
local ClubRigConfig = require("./ClubRigConfig")
local ClubRigFixtures = require("./ClubRigFixtures")
local FlashGuard = require("./Show/FlashGuard")
local RaveBuses = require("./RaveBuses")
local RoomNames = require("./Show/RoomNames")
local BuildNames = require("../DalbitShared/BuildNames")

export type Bus = ClubRigBus.Bus
-- the frame's haze values the pit, the mist and the field share (ClubRigHaze): whether the RaveHaze_ values are here,
-- the accent's share of the field and the field's rate, the brightness, the colour (its ColorSequence when it changed
-- this frame), the puffs' LightEmission, the bus's mist share and the burst's opening
export type HazeFrame = {
	hazeOn: boolean,
	accentShare: number,
	fieldRate: number,
	hazeBright: number,
	hazeColor: Color3,
	hazeSeq: ColorSequence?,
	-- ClubLife's RaveHaze_Emission: any, as it is the attribute's own value (nil while unset)
	emission: any,
	busMist: number?,
	open: number,
}
-- a patch or column of the silhouette haze's field
export type FieldBox = { box: BasePart, e: ParticleEmitter, share: number, patch: boolean, color: Color3? }

export type State = {
	rig: Instance,
	script: Instance,
	clubLife: Instance,
	music: AudioPlayer?,
	analyzer: AudioAnalyzer,
	cfg: ClubRigConfig.Config,
	fx: ClubRigFixtures.Fixtures,
	bus: Bus,
	cueReader: ClubCues.Reader,
	clock: number,
	offset: number?,
	t: number,
	dt: number,
	cue: string,
	life: Instance?,
	calm: boolean,
	level: number,
	peak: number,
	lvl: number,
	move: number,
	ledLvl: number,
	settle: number,
	swell: number,
	swellLift: number,
	heard: boolean,
	fast: number,
	slow: number,
	bandHeard: boolean,
	bandFast: number,
	bandSlow: number,
	lastOnset: number,
	beatEnv: number,
	said: { [string]: boolean },
	owns: unknown,
	raving: boolean,
	looping: boolean,
	raveFlash: boolean,
	boostAt: number?,
	raveAccent: Color3?,
	raveAccentLens: Color3?,
	cones: Bus?,
	calmCap: number?,
	room: Bus?,
	vipLevels: { number }?,
	lamps: RaveBuses.Lamps?,
	lampAccents: { [string]: Color3 },
	lampWhite: Color3,
	strobeFire: { [number]: number },
	strobeLevel: { [number]: number? },
	lampLed: { [string]: { number } },
	lampWallColour: Color3?,
	lampWallBuilt: { [BasePart]: Color3 },
	dropUntil: number,
	peakUntil: number,
	rampUntil: number,
	drops: number,
	cuePos: number?,
	holdDrops: boolean,
	holdPeaks: boolean,
	burst: boolean,
	emitters: FlashGuard.EmitterState,
	strobeKeys: { string },
	headKeys: { string },
	down: boolean,
	headsDown: boolean,
	headBoost: number,
	raveBoost: number,
	strobing: boolean,
	flashing: boolean,
	headStrobing: boolean,
	headFlashing: boolean,
	strobeLit: { boolean },
	headOn: { boolean },
	headLit: { boolean },
	off: boolean,
	hold: boolean,
	steady: boolean,
	glow: number,
	fan: number,
	fanOn: boolean,
	open: number,
	beamLvl: number,
	shaft: number,
	breath: number,
	spread: number,
	washFrom: number,
	washTo: number,
	fadeAt: number,
	phraseAt: number?,
	wasDrop: boolean,
	wasBurst: boolean,
	washColor: Color3,
	lensColor: Color3,
	washSeq: ColorSequence?,
	washLast: Color3?,
	parts: { BasePart },
	frames: { CFrame },
	hazeFrame: HazeFrame,
	hazeLast: Color3?,
	hazeLook: string?,
	hazeEmission: number?,
	mistLast: string?,
	field: { FieldBox },
	fieldShape: string?,
	fanT: number?,
	rays: RaycastParams,
	exclude: { Instance },
}

local ClubRigState = {}

-- each strobe's and each head's flash limiter key, by its place (built once)
local function lampKeys(fx: ClubRigFixtures.Fixtures): ({ string }, { string })
	local family = RoomNames.RoomFamily
	local strobeKeys, headKeys = table.create(#fx.strobes), table.create(#fx.heads)
	for i in fx.strobes do
		strobeKeys[i] = FlashGuard.emitterKey(family.Architecture, BuildNames.Rig.Strobes .. i)
	end
	for i, e in fx.heads do
		headKeys[i] = FlashGuard.emitterKey(family.Heads, tostring(e.index))
	end
	return strobeKeys, headKeys
end

function ClubRigState.new(
	rig: Instance,
	script: Instance,
	clubLife: Instance,
	music: AudioPlayer?,
	analyzer: AudioAnalyzer,
	cfg: ClubRigConfig.Config,
	fx: ClubRigFixtures.Fixtures,
	bus: Bus,
	cueReader: ClubCues.Reader
): State
	local rays = RaycastParams.new()
	rays.FilterType = Enum.RaycastFilterType.Exclude
	local strobeKeys, headKeys = lampKeys(fx)
	return {
		rig = rig,
		script = script,
		clubLife = clubLife,
		music = music,
		analyzer = analyzer,
		cfg = cfg,
		fx = fx,
		bus = bus,
		cueReader = cueReader,
		clock = 0,
		offset = nil,
		t = 0,
		dt = 0,
		cue = "",
		life = nil,
		calm = false,
		level = 0,
		peak = 0,
		lvl = 1,
		move = 1,
		ledLvl = 1,
		settle = cfg.levelLo,
		swell = cfg.levelLo,
		swellLift = 0,
		heard = false,
		fast = 0,
		slow = 0,
		bandHeard = false,
		bandFast = 0,
		bandSlow = 0,
		lastOnset = -math.huge,
		beatEnv = 0,
		said = {},
		owns = nil,
		raving = false,
		looping = false,
		raveFlash = false,
		boostAt = nil,
		raveAccent = nil,
		raveAccentLens = nil,
		cones = nil,
		calmCap = nil,
		room = nil,
		vipLevels = nil,
		lamps = nil,
		lampAccents = {},
		lampWhite = cfg.white,
		strobeFire = {},
		strobeLevel = {},
		lampLed = {},
		lampWallColour = nil,
		lampWallBuilt = {},
		dropUntil = -math.huge,
		peakUntil = -math.huge,
		rampUntil = -math.huge,
		drops = 0,
		cuePos = nil,
		holdDrops = false,
		holdPeaks = false,
		burst = false,
		emitters = FlashGuard.emitters(),
		strobeKeys = strobeKeys,
		headKeys = headKeys,
		down = false,
		headsDown = false,
		headBoost = 1,
		raveBoost = 1,
		strobing = false,
		flashing = false,
		headStrobing = false,
		headFlashing = false,
		strobeLit = table.create(#fx.strobes, false),
		headOn = table.create(#fx.heads, false),
		headLit = table.create(#fx.heads, false),
		off = false,
		hold = false,
		steady = false,
		glow = 0,
		fan = 0,
		fanOn = false,
		open = 0,
		beamLvl = 0,
		shaft = 0,
		breath = 0,
		spread = 0,
		washFrom = 0,
		washTo = 0,
		fadeAt = -math.huge,
		phraseAt = nil,
		wasDrop = false,
		wasBurst = false,
		washColor = cfg.washA,
		lensColor = cfg.lensA,
		washSeq = nil,
		washLast = nil,
		parts = {},
		frames = {},
		hazeFrame = {
			hazeOn = false,
			accentShare = 0,
			fieldRate = 0,
			hazeBright = 0,
			hazeColor = cfg.washA,
			hazeSeq = nil,
			emission = nil,
			busMist = nil,
			open = 0,
		},
		hazeLast = nil,
		hazeLook = nil,
		hazeEmission = nil,
		mistLast = nil,
		field = {},
		fieldShape = nil,
		fanT = nil,
		rays = rays,
		exclude = {},
	}
end

return table.freeze(ClubRigState)
