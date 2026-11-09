--!strict
-- The stadium's DJ front lights (brief 46 item 53), on each client: one Kit.Light.DjFront SurfaceLight on the DJ side of
-- each DJ stand (brief 53: four under each DJ set's model, all of one name). They play as ECLIPSE's does (DjLight,
-- RaveRigDj's writer): ClubRave.dj on the heads' own State
-- (VenueHeadLevels.state), DjBrightness times its level, the accent while it takes it (violet Kit.LightColorUv, red the
-- published RedLight), else white Kit.LightColorLed. BASELINE and a scene's frame run alike, as ClubRave.dj has no such
-- split. With no state (reduce motion, no track, no grid) or no music (the bus's heads cleared, which VenueHeadLevels.write
-- then isn't refreshing) each goes back to its built Brightness and Color. A staff dark cue holds them dark: no ECLIPSE
-- light has a dark state to copy (its Off lease hands the light back as built, and built is lit), so here Brightness is 0.
--   StadiumDjLights.start(rig, levels, bus, scope, venueId, warn) -> Handle?
--     rig      the show rig: the lights are found under the Stadium section beside its own section
--              (StadiumRigNames.StadiumSection), each named StadiumRigNames.DjFrontLight, bound through a RigWatch as they
--              stream in and out; one that leaves goes back as built
--     levels   the session's VenueHeadLevels (nil: warned, the lights stay as built, no handle)
--     bus      the venue's bus, whose head levels the session writes and clears
--     scope    the session's: takes the frame's RenderStepped connection and the watches; cleaning it puts every light
--              back as built. The connection's order against the session's own is free, so a light may read last
--              frame's State
--     venueId  for the warnings; warn Roblox's warn
--     Warned once: no light bound at the first frame (not streamed in, or not built), no section to look in
--   StadiumDjLights.dark(h, isDark)
--     whether a staff dark cue holds the lights dark, called each session frame after the cues step and written only on a
--     change. isDark: every light at Brightness 0 over any state, one streaming in taking it too; cleared: they play again
--     that call, as built where there's no state
-- State: each start's own; the module holds none. ModuleScript at ReplicatedStorage.DalbitClub.StadiumDjLights. Mirror of
-- studio/club/client/StadiumDjLights.luau.
-- Test: python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render_fixtures.luau (its header has the sources).
local RunService = game:GetService("RunService")

local ClubRave = require("./ClubRave")
local ClubWarn = require("./ClubWarn")
local DjLight = require("./DjLight")
local RigWatch = require("./RigWatch")
local StadiumRigNames = require("./StadiumRigNames")
local VenueHeadLevels = require("./VenueHeadLevels")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")

local MODULE = "StadiumDjLights"
local NAME = StadiumRigNames.DjFrontLight
-- a light giving no light: an off switch, not a look
local DARK_BRIGHTNESS = 0

export type Handle = Lights

type Lights = {
	levels: VenueHeadLevels.Levels,
	bus: VenueHeadLevels.Target,
	accents: { [string]: Color3 },
	held: { [Light]: DjLight.Held },
	-- whether a frame has written them since they were last back as built
	lit: boolean,
	-- a staff dark cue holds them dark
	isDark: boolean,
	warned: boolean,
	venueId: string,
	warnOnce: ClubWarn.Warner,
}

local StadiumDjLights = {}

local function take(l: Lights, inst: Instance)
	if inst.Name == NAME and inst:IsA("Light") and l.held[inst] == nil then
		local h = DjLight.new()
		DjLight.hold(h, inst)
		l.held[inst] = h
		if l.isDark then
			inst.Brightness = DARK_BRIGHTNESS
		end
	end
end

local function drop(l: Lights, inst: Instance)
	if inst:IsA("Light") and l.held[inst] ~= nil then
		DjLight.back(l.held[inst])
		l.held[inst] = nil
	end
end

-- every light at its built values, still held
local function rest(l: Lights)
	for light, h in l.held do
		DjLight.back(h)
		DjLight.hold(h, light)
	end
	l.lit = false
end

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
	if state == nil then
		if l.lit then
			rest(l)
		end
		return
	end
	l.lit = true
	local P = l.levels.deps.params
	for _, h in l.held do
		DjLight.write(h, state, P, P.cones, l.accents, Kit.LightColorLed)
	end
end

function StadiumDjLights.start(
	rig: Instance,
	levels: VenueHeadLevels.Levels?,
	bus: VenueHeadLevels.Target,
	scope: Scope.Scope,
	venueId: string,
	warn: (message: string) -> ()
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
		lit = false,
		isDark = false,
		warned = false,
		venueId = venueId,
		warnOnce = warnOnce,
	}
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
