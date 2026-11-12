--!strict
-- The stadium's DJ front lights (brief 46 item 53), on each client: one Kit.Light.DjFront SurfaceLight on the DJ side of
-- each DJ stand (brief 53: four under each DJ set's model, all of one name). Each takes its stand's part in the stage the
-- server publishes (brief 53 items 3 and 14: the one playing is lit, the other set stands ready, lit low; StadiumDjStands):
--   Play, the stand playing at the stage's set: as ECLIPSE's light (DjLight, RaveRigDj's writer), ClubRave.dj on the heads'
--     own State (VenueHeadLevels.state), DjBrightness times its level, the accent while it takes it (violet
--     Kit.LightColorUv, red the published RedLight), else white Kit.LightColorLed; BASELINE and a scene's frame run alike,
--     as ClubRave.dj has no such split;
--   Dark, another stand at that set: Brightness 0;
--   Idle, a stand at the other set: steady at the venue's Djs.IdleFront share of its built Brightness, in white
--     Kit.LightColorLed (no share: warned once, it stands as built).
-- Dark and Idle are written on a change of part alone. The stage is the venue Configuration's Kit.ShowVenueAttr DjSet
-- (the set's plan number) and the stands playing there: MixShowStands.Attr's stands while a player DJ holds the decks
-- (brief 61 item 148: both stands they stand between light), else DjStand (the stand playing), VenueStage's over VenueDjs,
-- read as any of them changes; it moves at the track change that starts the DJs' walk to the other set. With no stage
-- every light plays as Play: none published (no DJs on stage: the server runs none, or hasn't yet) quietly, as before the
-- stage; no Configuration name, a stage that isn't two numbers, a ShowStands MixShowStands can't read (DjStand then
-- stands), no plan stands, or a light whose parent is no part warned once each.
-- With no state (reduce motion, no track, no grid) or no music (the bus's heads cleared, which VenueHeadLevels.write
-- then isn't refreshing) a light at Play goes back to its built Brightness and Color, and Dark and Idle stand as they
-- are, so the stage's stands still read (a player DJ's two lit, the set's others dark) whatever the music. A staff dark cue holds them dark: no ECLIPSE
-- light has a dark state to copy (its Off lease hands the light back as built, and built is lit), so here Brightness is 0.
--   StadiumDjLights.start(rig, levels, bus, scope, venueId, warn, stage) -> Handle?
--     rig      the show rig: the lights are found under the Stadium section beside its own section
--              (StadiumRigNames.StadiumSection), each named StadiumRigNames.DjFrontLight, bound through a RigWatch as they
--              stream in and out; one that leaves goes back as built. Each maps to its stand once, as it binds, by its
--              parent part's centre (StadiumDjStands.standAt)
--     levels   the session's VenueHeadLevels (nil: warned, the lights stay as built, no handle)
--     bus      the venue's bus, whose head levels the session writes and clears
--     scope    the session's: takes the frame's RenderStepped connection, the watches and the stage's signal; cleaning it
--              puts every light back as built. The connection's order against the session's own is free, so a light may
--              read last frame's State
--     venueId  for the warnings; warn Roblox's warn
--     stage    where the stage comes from: plan (the venue's plan module, its stands StadiumDjStands.spotsOf's), config (the
--              venue's Configuration under ReplicatedStorage, VenueAt.namedConfig, waited for as it replicates) and idle
--              (the venue's Djs.IdleFront)
--     Warned once: no light bound at the first frame (not streamed in, or not built), no section to look in
--   StadiumDjLights.dark(h, isDark)
--     whether a staff dark cue holds the lights dark, called each session frame after the cues step and written only on a
--     change. isDark: every light at Brightness 0 over any state, one streaming in taking it too; cleared: they play again
--     that call, as built where there's no state
-- State: each start's own; the module holds none. ModuleScript at ReplicatedStorage.DalbitClub.StadiumDjLights. Mirror of
-- studio/club/client/StadiumDjLights.luau.
-- Test: python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render_fixtures.luau (its header has the sources).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ClubRave = require("./ClubRave")
local ClubWarn = require("./ClubWarn")
local DjLight = require("./DjLight")
local RigWatch = require("./RigWatch")
local StadiumDjStands = require("./StadiumDjStands")
local StadiumRigNames = require("./StadiumRigNames")
local VenueHeadLevels = require("./VenueHeadLevels")
local Kit = require("../DalbitShared/Kit")
local MixShowStands = require("../DalbitMix/MixShowStands")
local Scope = require("../DalbitShared/Scope")

local MODULE = "StadiumDjLights"
local NAME = StadiumRigNames.DjFrontLight
local ATTR = Kit.ShowVenueAttr
local ROLE = StadiumDjStands.ROLE
-- a light giving no light: an off switch, not a look
local DARK_BRIGHTNESS = 0

export type Plan = StadiumDjStands.Plan
export type Stage = { plan: Plan?, config: string?, idle: number? }
export type Handle = Lights

-- a bound light: its writer, its stand (nil: none found, it plays) and the part last written (nil: none since built)
type Bound = { held: DjLight.Held, set: number?, stand: number?, role: StadiumDjStands.Role? }
-- the stage published: the set's plan number and the stands playing there
type Playing = { set: number, stands: { number } }

type Lights = {
	levels: VenueHeadLevels.Levels,
	bus: VenueHeadLevels.Target,
	accents: { [string]: Color3 },
	held: { [Light]: Bound },
	spots: StadiumDjStands.Spots?,
	idle: number?,
	playing: Playing?,
	-- a staff dark cue holds them dark
	isDark: boolean,
	warned: boolean,
	venueId: string,
	warnOnce: ClubWarn.Warner,
}

local StadiumDjLights = {}

-- the stand inst lights, by its parent part's centre; nil, warned, with no plan stands or no part
local function standOf(l: Lights, inst: Instance): (number?, number?)
	local spots = l.spots
	if spots == nil then
		return nil, nil
	end
	local part = inst.Parent
	if part == nil or not part:IsA("BasePart") then
		l.warnOnce("a DJ front light's parent is no part: it maps to no stand and plays", l.venueId)
		return nil, nil
	end
	local at = part.Position
	local x, y = StadiumDjStands.planXY(at.X, at.Z)
	return StadiumDjStands.standAt(x, y, spots)
end

local function take(l: Lights, inst: Instance)
	if inst.Name == NAME and inst:IsA("Light") and l.held[inst] == nil then
		local h = DjLight.new()
		DjLight.hold(h, inst)
		local set, stand = standOf(l, inst)
		l.held[inst] = { held = h, set = set, stand = stand, role = nil }
		if l.isDark then
			inst.Brightness = DARK_BRIGHTNESS
		end
	end
end

local function drop(l: Lights, inst: Instance)
	if inst:IsA("Light") and l.held[inst] ~= nil then
		DjLight.back(l.held[inst].held)
		l.held[inst] = nil
	end
end

-- one light back at its built values, still held
local function restOne(light: Light, b: Bound)
	DjLight.back(b.held)
	DjLight.hold(b.held, light)
	b.role = nil
end

-- every light at its built values, still held
local function rest(l: Lights)
	for light, b in l.held do
		restOne(light, b)
	end
end

-- the light's part in the stage: Play with no stage or no stand, else Play at any stand playing, else its part
local function roleOf(l: Lights, b: Bound): StadiumDjStands.Role
	local playing, set, stand = l.playing, b.set, b.stand
	if playing == nil or set == nil or stand == nil then
		return ROLE.Play
	end
	return StadiumDjStands.roleAmong(set, stand, playing.set, playing.stands)
end

-- a light at Dark or Idle, written as its part changes
local function writeStill(l: Lights, light: Light, b: Bound, role: StadiumDjStands.Role)
	if role == ROLE.Dark then
		light.Brightness = DARK_BRIGHTNESS
		return
	end
	local idle = l.idle
	if idle == nil then
		l.warnOnce("the venue has no Djs.IdleFront: the other set's DJ front lights stand as built", l.venueId)
		restOne(light, b)
		return
	end
	light.Brightness = b.held.brightness * idle
	light.Color = Kit.LightColorLed
end

-- each light's part this frame: a stand playing follows the heads' State (as built with none), every other part stands
-- whatever the music
local function step(l: Lights)
	if not l.warned then
		l.warned = true
		if next(l.held) == nil then
			l.warnOnce("no DJ front light is bound yet (not streamed in, or not built)", l.venueId)
		end
	end
	if l.isDark then
		return
	end
	local state = if next(l.bus.heads) ~= nil then VenueHeadLevels.state(l.levels) else nil
	local P = l.levels.deps.params
	for light, b in l.held do
		local role = roleOf(l, b)
		if role ~= ROLE.Play then
			if role ~= b.role then
				writeStill(l, light, b, role)
				b.role = role
			end
		elseif state == nil then
			if b.role ~= nil then
				restOne(light, b)
			end
		else
			if b.role ~= nil and b.role ~= ROLE.Play then
				restOne(light, b)
			end
			DjLight.write(b.held, state, P, P.cones, l.accents, Kit.LightColorLed)
			b.role = role
		end
	end
end

-- whether an attribute's value is no number, where it is set
local function notNumber(value: unknown): boolean
	return value ~= nil and type(value) ~= "number"
end

-- the stage from the Configuration's attributes: nil while either isn't published (no DJs on stage, or the first
-- stage's set not yet there), and warned when either is set to no number
local function readStage(l: Lights, config: Instance)
	local set, stand = config:GetAttribute(ATTR.DjSet), config:GetAttribute(ATTR.DjStand)
	local held, readable = MixShowStands.decode(config:GetAttribute(MixShowStands.Attr))
	if not readable then
		l.warnOnce("the venue's " .. MixShowStands.Attr .. " is unreadable: its DjStand plays alone", l.venueId)
	end
	if type(set) == "number" and held ~= nil and #held > 0 then
		l.playing = { set = set, stands = held }
		return
	end
	if type(set) == "number" and type(stand) == "number" then
		l.playing = { set = set, stands = { stand } }
		return
	end
	l.playing = nil
	if notNumber(set) or notNumber(stand) then
		l.warnOnce("the venue's DJ stage is not two numbers: every DJ front light plays", l.venueId)
	end
end

-- the stage watched on the venue's Configuration as it replicates; warned once with no Configuration name or no stands
local function watchStage(l: Lights, scope: Scope.Scope, stage: Stage)
	if l.spots == nil then
		l.warnOnce("the venue's plan has no DJ stands: every DJ front light plays", l.venueId)
	end
	local name = stage.config
	if name == nil then
		l.warnOnce("the venue names no Configuration: every DJ front light plays", l.venueId)
		return
	end
	RigWatch.whenChild(scope, ReplicatedStorage, name, function(config: Instance)
		readStage(l, config)
		scope:add(config.AttributeChanged:Connect(function(attribute: string)
			if attribute == ATTR.DjSet or attribute == ATTR.DjStand or attribute == MixShowStands.Attr then
				readStage(l, config)
			end
		end))
	end)
end

function StadiumDjLights.start(
	rig: Instance,
	levels: VenueHeadLevels.Levels?,
	bus: VenueHeadLevels.Target,
	scope: Scope.Scope,
	venueId: string,
	warn: (message: string) -> (),
	stage: Stage
): Handle?
	local warnOnce = ClubWarn.new(MODULE, warn)
	local home = rig.Parent
	local root = if home ~= nil then home.Parent else nil
	if levels == nil or root == nil then
		local why = if levels == nil then "no head levels" else "no root above the rig's section"
		warnOnce("the DJ front lights stay as built: " .. why, venueId)
		return nil
	end
	local l: Lights = {
		levels = levels,
		bus = bus,
		accents = {
			[ClubRave.VIOLET] = Kit.LightColorUv,
			[ClubRave.RED] = levels.deps.params.RedLight,
		},
		held = {},
		spots = StadiumDjStands.spotsOf(stage.plan),
		idle = stage.idle,
		playing = nil,
		isDark = false,
		warned = false,
		venueId = venueId,
		warnOnce = warnOnce,
	}
	watchStage(l, scope, stage)
	RigWatch.whenChild(scope, root, StadiumRigNames.StadiumSection, function(section: Instance)
		RigWatch.add(RigWatch.new(section, scope), function(inst: Instance)
			take(l, inst)
		end, function(inst: Instance)
			drop(l, inst)
		end)
	end)
	scope:add(RunService.RenderStepped:Connect(function()
		step(l)
	end))
	scope:add(function()
		rest(l)
	end)
	return l
end

function StadiumDjLights.dark(h: Handle, isDark: boolean)
	if h.isDark == isDark then
		return
	end
	h.isDark = isDark
	if isDark then
		for light in h.held do
			light.Brightness = DARK_BRIGHTNESS
		end
	else
		rest(h)
		step(h)
	end
end

return table.freeze(StadiumDjLights)
