--!strict
-- ECLIPSE's rave (brief 18 items 21 and 29, README "ECLIPSE rave"), on each client. At Club (a club track on a normal
-- night) it runs HaloShow's calm patterns on the overhead loop (the halo's two glow lines and the corona); at Rave and
-- Event it also drives every laser beam on its own (its on and off, angle, sweep direction and speed), wider and faster
-- than the club show, and flashes the heads and strobes on the beat through ClubRig. At Normal (a staff cue other than
-- Music, or the player's reduce motion on) it writes nothing and ClubRig's show runs as it is. The pure half (the
-- levels, the clock, the sections, the laser patterns) is ClubRave's; the loop's patterns and colour are HaloShow's; its
-- cache of the rig's parts and values RigCache's (the cones' places round the rig ConePlaces').
-- The level: Event while ReplicatedStorage.SkySync's event flag (ClubLife's EventAttribute names it) is on (the staff's
-- event mode), Rave while the club set's Track is one of the hard tracks (ClubLife's Rave_Hard) or while the local
-- player's ClubLightsNames.Player.Sweep is true (the staff's LASER SWEEP, which ClubLightsRig sets: every laser group
-- then sweeps in unison, RaveLasers' s.unison), else Club.
-- Ownership: it sets the rig attribute ClubLife's Rave_Own names (on this client only) to a scope: Rave_OwnLoop at
-- Club, Rave_OwnAll at Rave and Event. A ClubRig with the rave hook leaves it the loop (and, under Rave_OwnAll, the
-- lasers) and answers the scope on the attribute Rave_Yield names; only then does this script write them ("own"), so
-- the two never write one property in the same frame. Under Rave_OwnAll it flashes the heads and strobes by setting
-- the attribute Rave_Flash names to the level's FlashBoost for FlashOn seconds on each flash beat (ClubRig keeps
-- FlashMaxRate and lights those flashes FlashBoost times as bright); at Club it never does. With no answer after
-- Rave_HookWait seconds (a ClubRig without the hook): at Rave and Event it writes the lasers and the loop after ClubRig
-- each frame instead ("over"), deferred from its RenderStepped handler, so they run once every RenderStepped handler
-- has, before the frame renders, with no beat flashes; at Club it leaves ClubRig's show.
-- The loop's colour: each Glow part (and each corona light) takes its built Color lerped toward ClubRig's LensA (the
-- ClubUv lens's violet) by HaloShow's violet, in Rave_ColorSteps steps, each colour made once, written only on a step
-- change. Handing anything back, in the frame it stops asking for it: the loop's, the beams' and the laser lenses'
-- built colours exactly (ClubRig never writes them) and the beams' built widths (nor those), and, after "over", the
-- beams' club transparency and the lenses' built one; ClubRig takes the rest again on its next frame.
-- The clock: a track with a published tempo (ClubLife's Tempo_<key>, BPM) runs on a beat grid anchored on its cue
-- map's first drop (the track's start with no drop in the map), beats = (TimePosition - anchor) * BPM / 60; any other
-- runs on ClubRig's Beat onsets (the rig's Beat reaching 1), the beat's length the last onset gap (Rave_NominalBeat
-- until there is one), re-anchored on each drop. A phrase is Rave_PhraseBeats beats. A beat faster than ClubRig's
-- FlashMaxRate is counted half time (ClubRave.tempoBeat, ClubRave.onset), so every once-a-beat flash keeps the cap.
-- The sections come from the track's cue map (ClubLife's CueMap_<key>, ClubCues.parse, a drop's peak flag where the map
-- carries one; ClubRig warns of the entries it can't read) against the set's TimePosition, else from ClubRig's detector
-- (its Drop count and Burst). While the player carries PausedAt the music's TimePosition holds, so the grid and the
-- sections hold too. A seek (TimePosition jumping more than a beat) moves the grid and the sections with it and starts
-- the onset clock's phrase there.
-- The lasers keep the club show's rules (DECISIONS "ECLIPSE detail" 10b): the fan tilts between LaserRise and
-- LaserTilt above level, never down; each lit beam ends where a ray along it hits (characters and the lasers
-- excluded), at most LaserMax; an emitter whose lens stands under LaserMinY stays dark. Each beam's transparency
-- moves in BeamFadeSteps steps, each step's NumberSequence made once per level.
-- Each laser's lens follows its beams (brief 19 item 12), in the lens colour the heads pair with its beams' light colour
-- (LensWhite for White, the accent's lens colour, LensWhite toned ClubLaserTone toward it at Club; ClubRig's built
-- blue lens at Normal): at Club it takes its beams' colour while ClubRig lights it with them; at Rave and Event it is
-- lit as its brightest lit beam (Transparency Dim * (1 - its step)) and at Dim while none is, in the accent while any
-- lit beam takes it (with none lit, while any of its beams does), else white, so even a dim lens never shows an old
-- accent beside the room's.
-- The heads through the show core (brief 41 item 13): with Kit.ClubLife.Show.Heads on (read once at start), the heads'
-- aims, levels and speed share on the bus come from the show core's BASELINE (RaveShow.fill, its light the levels and
-- white this script puts on the bus first) in place of this script's own head aim; the pars, the shaft, the cone
-- opening, the lasers, the halo, the flashes, the DJ front light, the levels and the handshake stay this script's. A
-- special moment and its ease stay this script's as below (its aim, speed, acceleration and blend); the core's intents
-- resume once the ease ends. The heads' sections, levels and moments come from a second State (RaveHeadCues) on the
-- logged track's cue list (RaveShow.cuesOf; a track with none keeps the Kit cue map); every other fixture keeps the Kit
-- map. A frame the core gives a reason for keeps this script's own cone maths, warned once per reason and track. At
-- start it compiles every Show/TrackData track's show, one a frame, off its frame handler. Off, the heads run today's
-- code.
-- Values: the rave's from ReplicatedStorage.ClubLife (Kit.ClubLife.Rave), the rig's from ClubRig's own build
-- attributes. Names: RaveNames' (through ClubRave), the music player's SoundNames', the rest RaveRigNames'. A rig part
-- it can't read (a laser with no lens, a head with no pivot, a wash with no haze) is left out with one warning.
-- Nothing it sets replicates. Script (RunContext Client) at ReplicatedStorage.DalbitClub.RaveRig. Mirror of
-- studio/club/client/RaveRig.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ClubRave = require("./ClubRave")
local ClubCues = require("./ClubCues")
local HaloShow = require("./HaloShow")
local RigCache = require("./RigCache")
local ClubFixtures = require("./ClubFixtures")
local LightsNames = require("./ClubLightsNames")
local N = require("./RaveRigNames")
local ClubWarn = require("./ClubWarn")
local RaveShow = require("./RaveShow")
local RaveHeadCues = require("./RaveHeadCues")
local Kit = require("../DalbitShared/Kit")
-- the sound system's names, once its folder has replicated
ReplicatedStorage:WaitForChild(N.Module.SoundFolder):WaitForChild(N.Module.SoundNames)
local SoundNames = require("../DalbitSound/SoundNames")

local TURN = 2 * math.pi -- a full turn, in radians
-- the corona's ring name in HaloShow.RINGS (its last)
local CORONA = HaloShow.RINGS[#HaloShow.RINGS]
-- Rave_ClubLaserColor's values (RaveNames.CLUB_LASER's keys, which RaveNames publishes as a set only)
local CLUB_LASER: { [string]: string } = table.freeze({ Accent = "Accent", White = "White", Blue = "Blue" })
for _, name in CLUB_LASER do
	assert(ClubRave.CLUB_LASER[name], "RaveRig: " .. name .. " is not a RaveNames.CLUB_LASER value")
end
-- the laser colours' cache keys: White, an accent's name, or Club's toned accent (Club_<accent>)
local WHITE_KEY = "White"
local CLUB_KEY: { [string]: string } = table.freeze({
	[ClubRave.VIOLET] = "Club_" .. ClubRave.VIOLET,
	[ClubRave.RED] = "Club_" .. ClubRave.RED,
})

type Cache = RigCache.Cache
type Laser = RigCache.Laser
type BeamEntry = RigCache.BeamEntry
type Tinted = { built: Color3, ramp: RigCache.Ramp }

local player = Players.LocalPlayer
local building = workspace:WaitForChild(N.Place.Root):WaitForChild(N.Place.Building)
local connections: { RBXScriptConnection } = {} -- the script's own, disconnected as it is destroyed

-- one warning per reason
local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("RaveRig: " .. message)
	end
end

-- the rig's parts, cached when a Rig streams in (it streams whole)
local rig: Model? = nil
local cache: Cache? = nil

-- the rig's cache (RigCache), with the lasers' rays (characters and the lasers excluded)
local function build(m: Model, cs: Instance): Cache
	local rays = RaycastParams.new()
	rays.FilterType = Enum.RaycastFilterType.Exclude
	return RigCache.build(m, cs, rays, warnOnce)
end

-- the haze machines' nozzle emitters (Club.hazeMachine's Haze, in the club's Haze chunk, streamed by part), each with
-- the puff made for it (none until the first drop)
local machines: { [ParticleEmitter]: true } = {}
local puffs: { [ParticleEmitter]: ParticleEmitter } = {}
local function take(inst: Instance)
	local found = ClubFixtures.rigOf(inst)
	local machine = if found == nil then ClubFixtures.machineOf(inst) else nil
	if found ~= nil then
		rig, cache = found, nil
	elseif machine ~= nil then
		machines[machine] = true
	end
end
for _, d in building:GetDescendants() do
	take(d)
end
table.insert(connections, building.DescendantAdded:Connect(take))

-- the rave's values, read again whenever ClubLife's attributes change (or ClubLife is replaced)
local life: Instance? = nil
local P: ClubRave.Params? = nil
local haloP: HaloShow.Params? = nil
local dirty = true
local lifeConn: RBXScriptConnection? = nil

-- the frame's state: the clock, the scope asked and for how long, what this script has written (the loop, the
-- lasers, and those over a ClubRig without the hook), the sections, the flash
local clock, asked = 0, 0
local asking: string? = nil
local ownedLoop, ownedLasers, overLasers = false, false, false
local state: ClubRave.State = {}
local sec, lsec = ClubRave.newSection(), ClubRave.newSection()
local lastHalf: number?, lastPos: number? = nil, nil
local onsets: ClubRave.Onsets? = nil
local lastEnv = 0
local cueTrack: string?, cueMap: string? = nil, nil
local cues: { ClubRave.Cue } = {}
local anchor = 0
local lastDropAt: number?, detDrops: number?, detDropAt: number? = nil, nil, nil
local flashUntil = -math.huge
local flashKey: number?, flashDrop: number? = nil, nil
local flashing: number | false = false
-- the cones' special moments: the cue map's for the level (ClubRave.moments, made again on a new map or the event mode
-- turning), and one the player's MomentForce attribute starts (a shape's name; its drop the lead after it is set); the
-- one now (momentAge beats into one of momentShape, set by the frame)
local moments: { ClubRave.Moment } = {}
local momentCues: { ClubRave.Cue }?, momentEvent: boolean? = nil, nil
local forceLast: unknown = nil
local forced: ClubRave.Moment? = nil
local momentAge: number?, momentShape: string? = nil, nil
local level: string = ClubRave.NORMAL

-- the accent ClubRig's wash was last handed (nil: none set)
local washAccent: string? = nil

-- the beams' built widths (and, after "over", the club show's beam transparency and the lenses' built one)
local function handBackLasers(c: Cache)
	local rest = if overLasers then NumberSequence.new(c.laserT) else nil
	for _, l in c.lasers do
		for _, e in l.beams do
			e.beam.Width0, e.beam.Width1 = e.w0, e.w1
			if rest ~= nil then
				e.beam.Transparency = rest
			end
		end
		-- after "over" the lens as built (a ClubRig without the hook never writes it); else ClubRig's next frame's
		if rest ~= nil then
			l.lens.Transparency = l.rest
		end
	end
end

-- the loop's built colours, and the beams' and the lenses' built colours
local function handBackLoop(c: Cache)
	for _, e in c.loop do
		if e.step ~= nil then
			e.part.Color = e.built
			e.step, e.accent = nil, nil
		end
	end
	for _, e in c.lights do
		if e.step ~= nil then
			e.light.Color = e.built
			e.step, e.accent = nil, nil
		end
	end
	for _, l in c.lasers do
		for _, e in l.beams do
			if e.colour ~= nil then
				e.beam.Color = e.built
				e.colour = nil
			end
		end
		if l.colour ~= nil then
			l.lens.Color = l.built
			l.colour = nil
		end
	end
end

-- hands back what this script no longer keeps (loop, lasers: whether it may go on writing each): the loop's built
-- colours, the beams' built widths (and, after "over", the club show's beam transparency), the beat flash, and the
-- wash's own colours back to ClubRig
local function handBack(loop: boolean, lasers: boolean)
	if cache ~= nil and ownedLasers and not lasers then
		handBackLasers(cache)
	end
	if not lasers then
		ownedLasers, overLasers = false, false
		if flashing ~= false and rig ~= nil and P ~= nil then
			rig:SetAttribute(P.Flash, false)
		end
		flashing = false
	end
	if cache ~= nil and ownedLoop and not loop then
		handBackLoop(cache)
	end
	if not loop then
		ownedLoop = false
		if washAccent ~= nil and rig ~= nil and P ~= nil then
			rig:SetAttribute(P.AccentAttr, nil)
			rig:SetAttribute(P.AccentLensAttr, nil)
		end
		washAccent = nil
	end
end

-- the accents' colours (lights and lenses): violet ClubRig's, red Kit's (filled by accents(), with the values)
local accentLight: { [string]: Color3 }, accentLens: { [string]: Color3 } = {}, {}

-- the cones' values for ClubRig (ClubRave.bus), or none: cleared whenever this script stops driving them, so nothing
-- carries over a hand-off
local bus = ClubRave.bus
-- the DJ front light this script drives (ClubRig's ObjectValue DjLight; it streams with the booth) and its built
-- brightness and colour, put back on a hand-off
local dj: Light?, djBrightness: number, djColor: Color3 = nil, 0, Color3.new()
local function djBack()
	if dj ~= nil then
		dj.Brightness, dj.Color = djBrightness, djColor
		dj = nil
	end
end

-- the heads through the show core (Kit.ClubLife.Show.Heads, RaveShow), built at start with the flag on (else nil):
-- the BASELINE light it reads is each head's level and white this frame as busCones has put them on the bus
local headComfort = { flashMaxRate = 0, reduceMotion = false }
local warnShow = ClubWarn.new("RaveShow", warn)
-- the warning of a frame with no track to show
local NO_TRACK = "no track on the club set; RaveRig keeps its own cones"
local function startHeads(): RaveShow.RaveShow<Vector3>?
	local Plan = require("../DalbitShared/Plan")
	local EclipseManifest = require("./EclipseManifest")
	local built = RaveShow.new({
		manifest = EclipseManifest.build(Plan, Kit),
		kit = Kit,
		tracks = require("./Show/TrackData"),
		levels = function(n: number): (number?, boolean)
			return bus.heads[n], bus.headWhite[n] == true
		end,
		point = Vector3.new,
		capShare = Kit.ClubLife.Rave.Cones.MomentSpeed,
		warn = warn,
	})
	if not built.ok then
		warnOnce(built.reason, "the heads keep their own cones, the show core failed (" .. built.reason .. ")")
		return nil
	end
	return built.value
end
local showHeads = if Kit.ClubLife.Show.Heads then startHeads() else nil
-- every logged track's show compiled ahead of the frames, one a frame, off the frame handler
local function warmHeads(show: RaveShow.RaveShow<Vector3>)
	for _, key in show.keys do
		show.warm(key)
		task.wait()
	end
end
if showHeads ~= nil then
	task.defer(warmHeads, showHeads)
end

-- the cones' bus cleared
local function busOff()
	bus.active = false
	bus.accel, bus.blend = nil, nil
	table.clear(bus.heads)
	table.clear(bus.aim)
	table.clear(bus.headWhite)
	table.clear(bus.pars)
	table.clear(bus.parWhite)
end

-- each head's aim this frame (see cones below), from s (RaveRig's State, or the heads' own) at its place k
local function aimHeads(c: Cache, C: ClubRave.Values, ledge: boolean, s: ClubRave.State)
	local blend = s.momentBlend
	local mid, half, floor = c.pitMid, c.pitHalf, c.pitY
	for _, e in c.heads do
		local k = if C.Mirror and e.pair ~= nil then e.pair else e.own
		if blend ~= nil then
			local x, z = ClubRave.momentAim(C, s.momentShape, s.momentAge, e.around / TURN, s.momentLap, half.X, half.Z)
			bus.aim[e.index] = Vector3.new(mid.X + x, floor + C.Air * (e.pos.Y - floor), mid.Z + z)
		elseif not C.Aim or e.vip and ledge then
			bus.aim[e.index] = nil
		else
			local y = if s.coneDown[k] then floor else floor + C.Air * (e.pos.Y - floor)
			bus.aim[e.index] = Vector3.new(mid.X + half.X * s.coneU[k], y, mid.Z + e.side * half.Z * s.coneV[k])
		end
	end
end

-- with Kit.ClubLife.Show.Heads, outside a special moment and its ease: the core's aim, levels and speed for every head
-- on the bus (RaveShow.fill, BASELINE lit by the levels just put there); false when RaveRig keeps its own cone maths
-- this frame (the flag off, a moment running, or the core's reason, warned once per reason and track)
local function headsShown(c: Cache, hs: ClubRave.State, music: AudioPlayer?, track: string?): boolean
	local show = showHeads
	if show == nil or hs.momentBlend ~= nil then
		return false
	end
	if music == nil or track == nil then
		warnShow(NO_TRACK)
		return false
	end
	headComfort.flashMaxRate = 1 / c.fastest
	local reason = show.fill(bus, track, music.TimePosition, music.TimeLength, headComfort)
	if reason ~= nil then
		warnShow(reason, track)
		return false
	end
	return true
end

-- the heads' State this frame: their own (RaveHeadCues, on the logged track's cue list) under Kit.ClubLife.Show.Heads
-- with a list for the track, else RaveRig's (the Kit cue map's, as every other fixture)
local headCues = RaveHeadCues.new()
local function headState(
	params: ClubRave.Params,
	n: number,
	fastest: number,
	factor: number,
	track: string?
): ClubRave.State
	local show = showHeads
	local list = if show ~= nil and track ~= nil then show.cuesOf(track) else nil
	if list == nil then
		return state
	end
	local f = headCues.frame
	f.unison, f.n, f.fastest, f.forced, f.factor = state.unison, n, fastest, forced, factor
	return RaveHeadCues.frame(headCues, list, params, f)
end

-- the cones this frame on the bus, from state: each head's and par's level and colour (white, or the room's accent where
-- the wash takes it) at its place (its pair's with Kit's Mirror, else its own), and each head's aim into the pit's box
local function busCones(c: Cache, params: ClubRave.Params, C: ClubRave.Values, music: AudioPlayer?, track: string?)
	local n = if C.Mirror then c.half else c.count
	ClubRave.cones(state, params, n, c.fastest)
	if c.momentAir ~= C.Air then
		-- the heads' drop to the circle: (1 - Air) of their height over the floor, made again when Air changes
		c.momentAir = C.Air
		for k, h in c.momentHeads do
			h.drop = (1 - C.Air) * c.momentHeights[k]
		end
	end
	local ring = C.MomentRing * math.min(c.pitHalf.X, c.pitHalf.Z)
	local factor = ClubRave.momentFactor(ring, c.momentHeads)
	ClubRave.moment(state, params, n, momentAge, momentShape, c.fastest, factor)
	local hs = headState(params, n, c.fastest, factor, track)
	local L = state.L
	local fixtures = if L ~= nil and L.fixtures ~= nil then L.fixtures else params.clubFixtures
	local wash = fixtures.Wash == true
	local ledge = not C.VipJoin and workspace:GetServerTimeNow() % c.vipPeriod < c.vipPeriod / 2
	for _, e in c.heads do
		local k = if C.Mirror and e.pair ~= nil then e.pair else e.own
		bus.heads[e.index] = hs.coneG[k]
		bus.headWhite[e.index] = not (wash and hs.coneAccent[k])
	end
	for _, e in c.pars do
		local k = if C.Mirror and e.pair ~= nil then e.pair else e.own
		bus.pars[e.lens] = state.coneG[k]
		bus.parWhite[e.lens] = not (wash and state.coneAccent[k])
	end
	bus.shaft = C.Shaft
	-- with Aim off the heads keep ClubRig's own speed and cone opening as well as its aim (but in a moment): the bus
	-- carries nil for ClubRig's own
	if C.Aim then
		bus.speed, bus.open, bus.openRange = hs.coneL.Speed, C.Open, C.Open
	else
		bus.speed, bus.open, bus.openRange = nil, nil, nil
	end
	local blend = hs.momentBlend
	if blend ~= nil then
		bus.speed, bus.accel, bus.blend = C.MomentSpeed, math.rad(C.MomentAccel), blend
	else
		bus.accel, bus.blend = nil, nil
	end
	-- the heads' aims: the show core's (its speed, accel and blend over the above), else this script's own
	if not headsShown(c, hs, music, track) then
		aimHeads(c, C, ledge, hs)
	end
	bus.active = true
end

-- the DJ front light, from ClubRave.dj
local function djLight(c: Cache, params: ClubRave.Params, C: ClubRave.Values)
	local ref = c.script:FindFirstChild(N.Rig.DjLight)
	local value = if ref ~= nil and ref:IsA("ObjectValue") then ref.Value else nil
	local light = if value ~= nil and value:IsA("Light") then value else nil
	if light ~= dj then
		djBack()
		if light ~= nil then
			dj, djBrightness, djColor = light, light.Brightness, light.Color
		end
	end
	if dj ~= nil then
		local djLevel, accented = ClubRave.dj(state, params)
		if djLevel ~= nil then
			dj.Brightness = C.DjBrightness * djLevel
			local accent = if accented and state.accent ~= nil then accentLight[state.accent] else nil
			dj.Color = if accent ~= nil then accent else c.white
		end
	end
end

-- the cones this frame, from state: each head's and par's level and colour (white, or the room's accent where the wash
-- takes it) at its place (its pair's with Kit's Mirror, else its own), and each head's aim into the pit's box: across
-- it by u, along it by v toward its own end (its side; the middle line for a cone on it), on the floor or up at Air of
-- the way to its own height. With VipJoin off the VIP heads keep ClubRig's ledge sweep through its half of each
-- VipPeriod. The heads and pars only while Kit's Cones.Enabled; the DJ front light whenever on.
-- A special moment (ClubRave.moment, from its lead before the drop, the heads moving in black): every head, the VIP
-- heads and floods too, aims by the shape at Air of the way up to its own height, moving at the moment's speed share
-- and acceleration, the bus's share of its aim blending back to ClubRig's scan after it. The lap comes from the
-- circle's fastest-turning beam (ClubRave.momentFactor)
local function cones(on: boolean, music: AudioPlayer?, track: string?)
	local params = P
	local C = if params ~= nil then params.cones else nil
	if on and cache ~= nil and params ~= nil and C ~= nil and C.Enabled then
		busCones(cache, params, C, music, track)
	elseif bus.active then
		busOff()
	end
	if on and cache ~= nil and params ~= nil and C ~= nil then
		djLight(cache, params, C)
	else
		djBack()
	end
end

-- hands everything back and stops asking
local function release()
	cones(false)
	handBack(false, false)
	if asking ~= nil and rig ~= nil and P ~= nil then
		rig:SetAttribute(P.Own, false)
	end
	asking = nil
end

local function accents(c: Cache, params: ClubRave.Params)
	accentLight[ClubRave.VIOLET], accentLens[ClubRave.VIOLET] = c.violet, c.violetLens
	accentLight[ClubRave.RED], accentLens[ClubRave.RED] = params.RedLight, params.RedLens
end

-- e's colour at accent step `step` of `steps` toward `accent`: its built colour lerped toward the accent's lens
-- colour, made once
local function tint(e: Tinted, accent: string?, step: number, steps: number): Color3
	if step == 0 or accent == nil then
		return e.built
	end
	local ramp = e.ramp[accent]
	if ramp == nil then
		ramp = {}
		e.ramp[accent] = ramp
	end
	local made: Color3? = ramp[step]
	if made ~= nil then
		return made
	end
	local col = e.built:Lerp(accentLens[accent], step / steps)
	ramp[step] = col
	return col
end

-- a laser colour key's colour: White (white), an accent (its colour) or Club's toned accent (Club_<accent>: ClubLaserTone
-- of the way from white to it), from a white and the accents' colours (the lights' for the beams, the lenses' for the
-- lenses, as the heads pair them)
local function keyColour(
	key: string,
	accent: string?,
	white: Color3,
	colours: { [string]: Color3 },
	tone: number
): Color3
	if accent ~= nil and key == accent then
		return colours[accent]
	elseif accent ~= nil then
		return white:Lerp(colours[accent], tone)
	end
	return white
end

-- the beams' colour sequences and the lenses' colours by key, made once
local beamSeqs: { [string]: ColorSequence }, lensColours: { [string]: Color3 } = {}, {}

-- a beam's colour by key, written on a change
local function colourBeam(c: Cache, params: ClubRave.Params, e: BeamEntry, key: string, accent: string?)
	if e.colour ~= key then
		e.colour = key
		local made: ColorSequence? = beamSeqs[key]
		local cs = if made ~= nil
			then made
			else ColorSequence.new(keyColour(key, accent, c.white, accentLight, params.ClubLaserTone))
		beamSeqs[key] = cs
		e.beam.Color = cs
	end
end

-- a laser unit's lens colour by its beams' key (brief 19 item 12: the lens follows its beams), the lens's own colour
-- for it as the heads' lenses take theirs, written on a change
local function colourLens(c: Cache, params: ClubRave.Params, l: Laser, key: string, accent: string?)
	if l.colour ~= key then
		l.colour = key
		local made: Color3? = lensColours[key]
		local col = if made ~= nil then made else keyColour(key, accent, c.lensWhite, accentLens, params.ClubLaserTone)
		lensColours[key] = col
		l.lens.Color = col
	end
end

-- a lit beam's transparency at level values L and lit step q, made once each and written every frame (so a ClubRig
-- without the hook, which rewrites it only when its own fan moves, never leaves its value showing)
local seqs: { [ClubRave.Values]: { [number]: NumberSequence } } = {}
local function seq(L: ClubRave.Values, q: number): NumberSequence
	local byStep = seqs[L]
	if byStep == nil then
		byStep = {}
		seqs[L] = byStep
	end
	local made: NumberSequence? = byStep[q]
	if made ~= nil then
		return made
	end
	local s = NumberSequence.new(1 - (1 - L.LaserT) * q)
	byStep[q] = s
	return s
end

-- the loop: HaloShow's glow, its accent share toward the room's accent (none where the halo takes no accent)
local function writeLoop(c: Cache, params: ClubRave.Params, halo: HaloShow.Params, accent: string?, haloAccent: boolean)
	local steps = params.ColorSteps
	for _, e in c.loop do
		local g, share = HaloShow.glow(state, halo, e.u, e.i, e.ring)
		e.part.Transparency = c.dim * (1 - g * e.scale)
		local step = if haloAccent and accent ~= nil then math.round((share or 0) * steps) else 0
		if step ~= e.step or (step > 0 and accent ~= e.accent) then
			e.step, e.accent = step, accent
			e.part.Color = tint(e, accent, step, steps)
		end
	end
	for _, e in c.lights do
		local g, share = HaloShow.glow(state, halo, e.u, e.i, CORONA)
		e.light.Brightness = c.coronaBright * c.coronaGlow * g
		local step = if haloAccent and accent ~= nil then math.round((share or 0) * steps) else 0
		if step ~= e.step or (step > 0 and accent ~= e.accent) then
			e.step, e.accent = step, accent
			e.light.Color = tint(e, accent, step, steps)
		end
	end
end

-- Club: the lasers stay ClubRig's but for their colour (Rave_ClubLaserColor)
local function writeClubLasers(c: Cache, params: ClubRave.Params, accent: string?)
	if params.ClubLaserColor == CLUB_LASER.Blue then
		return
	end
	local toned = if params.ClubLaserColor == CLUB_LASER.Accent then accent else nil
	local key = if toned ~= nil then CLUB_KEY[toned] else WHITE_KEY
	for _, l in c.lasers do
		for _, e in l.beams do
			colourBeam(c, params, e, key, toned)
		end
		colourLens(c, params, l, key, toned)
	end
end

-- the characters and the lasers, which the beams' rays pass through
local function excludeRays(c: Cache)
	table.clear(c.exclude)
	table.insert(c.exclude, if c.lasersModel ~= nil then c.lasersModel else script)
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(c.exclude, p.Character)
		end
	end
	c.rays.FilterDescendantsInstances = c.exclude
end

-- one laser unit i: the fan full, swept and tilted on the beat. A beam's yaw of 1 is the fan's half and the level's
-- sweep either side of the unit's aim (Kit keeps it inside a quarter turn); its tilt runs from LaserRise to LaserTilt,
-- never down. The lens follows its beams: lit as its brightest lit beam; in the accent while any lit beam takes it
-- (with none lit, while any beam does), else white
local function writeLaser(c: Cache, params: ClubRave.Params, i: number, l: Laser, accent: string?, span: number)
	local L = state.L
	local n = #l.beams
	local o = if l.origin ~= nil then l.origin.Position else Vector3.zero
	local cf = l.lens.CFrame
	local from = cf * o
	local safe = from.Y >= c.laserMinY
	local lit, toned, anyToned = 0, false, false
	for k, e in l.beams do
		local g, yaw, tilt, accented = ClubRave.beam(state, i, k, n)
		local q = if safe then math.round(g * c.steps) / c.steps else 0
		if accented and accent ~= nil and L.fixtures.Lasers then
			colourBeam(c, params, e, accent, accent)
			toned, anyToned = toned or q > 0, true
		else
			colourBeam(c, params, e, WHITE_KEY, nil)
		end
		lit = math.max(lit, q)
		e.beam.Enabled = q > 0
		if q > 0 then
			local phi = span * math.clamp(yaw, -1, 1)
			local pitch = c.laserRise + (c.laserTilt - c.laserRise) * math.clamp(tilt, 0, 1)
			local dir = Vector3.new(math.cos(pitch) * math.cos(phi), math.sin(pitch), -math.cos(pitch) * math.sin(phi))
			local hit = workspace:Raycast(from, cf:VectorToWorldSpace(dir) * c.laserMax, c.rays)
			e.target.Position = o + dir * (if hit ~= nil then (hit.Position - from).Magnitude else c.laserMax)
			e.beam.Transparency = seq(L, q)
			e.beam.Brightness = L.LaserBrightness
			e.beam.Width0, e.beam.Width1 = e.w0 * L.LaserWidth, e.w1 * L.LaserWidth
		end
	end
	l.lens.Transparency = c.dim * (1 - lit)
	local keyed = if lit > 0 then toned else anyToned
	colourLens(c, params, l, if keyed and accent ~= nil then accent else WHITE_KEY, if keyed then accent else nil)
end

-- the loop, and with writeAll the lasers, for this frame's state
local writeAll, writeOver = false, false
local accentDirty = true
local function write()
	local c, r, params, halo = cache, rig, P, haloP
	if c == nil or r == nil or r.Parent == nil or params == nil or halo == nil then
		return
	end
	ownedLoop = true
	local accent = state.accent
	local L = state.L
	local fixtures = if L ~= nil and L.fixtures ~= nil then L.fixtures else params.clubFixtures
	-- the wash's accent, through ClubRig's hook. ClubRig takes a new one on its next frame, or this one, whichever
	-- order the two run in, so for the frame the accent is handed over this script's own fixtures show white: the old
	-- and the new accent never show together
	local wash = if fixtures.Wash then accent else nil
	if wash ~= washAccent then
		washAccent = wash
		r:SetAttribute(params.AccentAttr, if wash ~= nil then accentLight[wash] else nil)
		r:SetAttribute(params.AccentLensAttr, if wash ~= nil then accentLens[wash] else nil)
		accent = nil
	end
	writeLoop(c, params, halo, accent, fixtures.Halo == true)
	if not writeAll then
		writeClubLasers(c, params, accent)
		return
	end
	ownedLasers, overLasers = true, writeOver
	ClubRave.lasers(state, params, if c.lasers[1] ~= nil then #c.lasers[1].beams else 0)
	local span = c.laserFan / 2 + c.laserSweep * L.SweepScale
	excludeRays(c)
	for i, l in c.lasers do
		writeLaser(c, params, i, l, accent, span)
	end
end

-- the haze machines' puff on a drop (brief 18 item 50; ClubLife's RaveHaze_ values, Kit.ClubLife.Rave.Haze): each machine
-- streamed in blows ClubLife's RaveHaze_Burst puffs (PeakBurst times as many on a peak drop) from a copy of the pit's
-- haze emitter on its nozzle, out along its aim, in the haze's colour now (the room's accent toned toward white, as
-- ClubRig's hook shows it) at the haze's brightness and LightEmission now
-- the puff made for a machine, from the pit's haze emitter
local function newPuff(src: ParticleEmitter, haze: ParticleEmitter): ParticleEmitter
	local e = haze:Clone()
	e.Name, e.Rate = N.Made.Puff, 0
	e.Shape = Enum.ParticleEmitterShape.Box
	e.EmissionDirection = src.EmissionDirection
	e.Parent = src.Parent
	puffs[src] = e
	return e
end

local function puff(peak: boolean)
	local c, lf = cache, life
	local haze = if c ~= nil then c.haze else nil
	if c == nil or haze == nil or lf == nil then
		return
	end
	-- a haze value: any, as attributes are dynamic (each is a number by Kit.ClubLife.Rave.Haze)
	local function h(name: string): any
		return lf:GetAttribute(N.Haze.Prefix .. name)
	end
	local H = N.Haze
	local count = h(H.Burst) * (if peak then h(H.PeakBurst) else 1)
	local accent = if state.accent ~= nil then accentLight[state.accent] else nil
	local color =
		ColorSequence.new(if accent ~= nil then c.white:Lerp(accent, h(H.Tone)) else haze.Color.Keypoints[1].Value)
	for src in machines do
		if not src:IsDescendantOf(workspace) then
			machines[src], puffs[src] = nil, nil
			continue
		end
		local made: ParticleEmitter? = puffs[src]
		local e = if made ~= nil then made else newPuff(src, haze)
		local size = haze.Size.Keypoints[1].Value
		e.Speed = NumberRange.new(h(H.PuffSpeed) / 2, h(H.PuffSpeed))
		e.Drag = h(H.PuffDrag)
		e.SpreadAngle = Vector2.new(h(H.PuffSpread), h(H.PuffSpread))
		e.Size = NumberSequence.new(size, size * h(H.PuffGrow))
		e.Color, e.Brightness, e.LightEmission = color, haze.Brightness, h(H.Emission)
		e:Emit(count)
	end
end

-- ClubLife, its values read again when they change
local function refreshLife()
	local now = ReplicatedStorage:FindFirstChild(N.Life.Folder)
	if now ~= life then
		life, dirty = now, true
		if lifeConn ~= nil then
			lifeConn:Disconnect()
		end
		lifeConn = if now ~= nil
			then now.AttributeChanged:Connect(function()
				dirty = true
			end)
			else nil
	end
	if dirty and life ~= nil then
		local attrs = life:GetAttributes()
		P = ClubRave.params(attrs)
		haloP = if P ~= nil then HaloShow.params(attrs) else nil
		table.clear(seqs)
		table.clear(beamSeqs)
		table.clear(lensColours)
		accentDirty = true
		dirty = false
	end
end

-- the rig's cache, made when a Rig has streamed in and dropped when it streams out
local function refreshRig()
	if rig ~= nil and rig.Parent == nil then
		rig, cache = nil, nil
	end
	local cs = if rig ~= nil then rig:FindFirstChild(N.Rig.Script) else nil
	if rig ~= nil and cache == nil and cs ~= nil then
		cache = build(rig, cs)
		table.clear(beamSeqs)
		table.clear(lensColours)
		accentDirty = true
	end
end

-- the club set's player (ClubRig's ObjectValue Music)
local function musicOf(c: Cache): AudioPlayer?
	local ref = c.script:FindFirstChild(N.Rig.Music)
	local value = if ref ~= nil and ref:IsA("ObjectValue") then ref.Value else nil
	return if value ~= nil and value:IsA("AudioPlayer") then value else nil
end

-- the level and the scope asked for it, and how to write given ClubRig's answer; hands back what is no longer kept
local function ask(r: Model, lf: Instance, params: ClubRave.Params, track: string?, dt: number): (string?, string)
	local sky = ReplicatedStorage:FindFirstChild(N.Sky.Sync)
	local eventName = lf:GetAttribute(N.Life.EventAttribute)
	local event = sky ~= nil and type(eventName) == "string" and sky:GetAttribute(eventName) == true
	local calmName = lf:GetAttribute(N.Life.ReduceMotion)
	local calm = type(calmName) == "string" and player:GetAttribute(calmName) == true
	headComfort.reduceMotion = calm
	-- the staff's LASER SWEEP (ClubLightsRig sets the flag on this client): Rave at least, every laser group in unison
	local sweep = player:GetAttribute(LightsNames.Player.Sweep) == true
	state.unison = sweep
	level = ClubRave.level(track, params.hard, event, r:GetAttribute(N.Live.Cue) :: string?, calm, sweep)
	local scope = ClubRave.scope(level, params)
	if scope ~= asking then
		asking, asked = scope, 0
		r:SetAttribute(params.Own, if scope ~= nil then scope else false)
	end
	asked += dt
	local mode = ClubRave.drive(scope, r:GetAttribute(params.Yield), asked, params.HookWait, params)
	-- what may stay this script's: the scope asked, while ClubRig answers it or the answer is awaited
	local holding = mode ~= ClubRave.DRIVE.NONE
	handBack(holding, holding and scope == params.OwnAll)
	return scope, mode
end

-- the onset clock, and the cue map's cues and anchor: made again on a new track or map
local function clockFor(lf: Instance, params: ClubRave.Params, track: string?): ClubRave.Onsets
	local map = if track ~= nil then lf:GetAttribute(N.Life.CueMapPrefix .. track) else nil
	local mapText = if type(map) == "string" then map else nil
	local current = onsets
	if current ~= nil and track == cueTrack and mapText == cueMap then
		return current
	end
	cueTrack, cueMap = track, mapText
	cues = ClubCues.parse(mapText)
	anchor = ClubRave.anchor(cues)
	local fresh = ClubRave.newOnsets(params.NominalBeat)
	onsets, lastDropAt, detDrops, detDropAt = fresh, nil, nil, nil
	return fresh
end

-- the beat clock (kept through Normal, so a level change lands on the beat): the onset clock, this frame's beats, the
-- beat's length, the phrase bases and the tempo (nil on the onset clock)
local function tick(
	c: Cache,
	r: Model,
	lf: Instance,
	params: ClubRave.Params,
	track: string?,
	pos: number
): (ClubRave.Onsets, number, number, number, number, number?)
	local clockNow = clockFor(lf, params, track)
	local beat = r:GetAttribute(N.Live.Beat) :: number?
	local env = if beat ~= nil then beat else 0
	if env >= 1 and lastEnv < 1 then
		ClubRave.onset(clockNow, clock, params.OnsetSlowest, c.fastest)
	end
	lastEnv = env
	local tempo = if track ~= nil then lf:GetAttribute(N.Life.TempoPrefix .. track) else nil
	local bpm = if type(tempo) == "number" then tempo else nil
	if bpm ~= nil then
		local beatLen = ClubRave.tempoBeat(bpm, 1 / c.fastest)
		return clockNow, (pos - anchor) / beatLen, beatLen, 0, 0, bpm
	end
	return clockNow, ClubRave.onsetBeats(clockNow, clock), clockNow.len, clockNow.base, clockNow.phrases, nil
end

-- the sections: the cue map's, else the detector's (the lasers' on the half-beat grid: every laser start and stop
-- falls on it)
local function sections(r: Model, params: ClubRave.Params, pos: number, b: number, beatLen: number)
	if #cues > 0 then
		ClubRave.section(sec, cues, pos, beatLen, params.RampBeats)
		ClubRave.section(lsec, cues, pos - (b * 2 % 1) / 2 * beatLen, beatLen, params.RampBeats)
		return
	end
	local count = r:GetAttribute(N.Live.Drop) :: number?
	local drops = if count ~= nil then count else 0
	if detDrops ~= nil and drops > detDrops then
		detDropAt = clock
	end
	detDrops = drops
	ClubRave.detected(sec, clock, detDropAt, r:GetAttribute(N.Live.Burst) == true, beatLen)
	-- the lasers take the detector's section at each half-beat only
	if math.floor(b * 2) ~= lastHalf then
		lastHalf = math.floor(b * 2)
		lsec.section, lsec.dropAge, lsec.buildProgress, lsec.peak =
			sec.section, sec.dropAge, sec.buildProgress, sec.peak
	end
end

-- the special moment now or within its lead (its heads moving in black before the drop), the latest of the map's and
-- a forced one, and the beats into it (negative in the lead)
local function moment(params: ClubRave.Params, pos: number, beatLen: number)
	local C = params.cones
	local event = level == ClubRave.EVENT
	if cues ~= momentCues or event ~= momentEvent then
		momentCues, momentEvent = cues, event
		moments = ClubRave.moments(cues, event, C, (C.MomentPhrases * params.PhraseBeats + C.MomentEaseBeats) * beatLen)
	end
	local lead = ClubRave.momentLead(C) * beatLen
	local force = player:GetAttribute(C.MomentForce)
	if force ~= forceLast then
		forceLast = force
		forced = if type(force) == "string" and ClubRave.MOMENT_SHAPES[force]
			then { t = pos + lead, shape = force }
			else nil
	end
	local m = ClubRave.momentAt(moments, pos + lead)
	if forced ~= nil and pos + lead >= forced.t and (m == nil or forced.t >= m.t) then
		m = forced
	end
	momentAge = if m ~= nil then (pos - m.t) / beatLen else nil
	momentShape = if m ~= nil then m.shape else nil
end

-- the beat flashes, through ClubRig (one with the hook), under Rave_OwnAll only: the flag carries the level's
-- FlashBoost while on (false while off)
local function flash(c: Cache, r: Model, params: ClubRave.Params)
	if state.flashKey ~= nil and (state.flashKey ~= flashKey or sec.dropAt ~= flashDrop) then
		flashUntil = clock + c.flashOn
	end
	flashKey, flashDrop = state.flashKey, sec.dropAt
	local on = if clock < flashUntil then state.L.FlashBoost else false
	if on ~= flashing then
		flashing = on
		r:SetAttribute(params.Flash, on)
	end
end

local function onRender(dt: number)
	clock += dt
	refreshLife()
	refreshRig()
	local c, r, params, lf = cache, rig, P, life
	local music = if c ~= nil then musicOf(c) else nil
	if c == nil or r == nil or params == nil or haloP == nil or lf == nil or music == nil then
		release()
		return
	end
	local value = music:GetAttribute(SoundNames.Attr.Track)
	local track = if type(value) == "string" then value else nil
	local scope, mode = ask(r, lf, params, track, dt)
	local pos = music.TimePosition
	local clockNow, b, beatLen, base, phraseBase, bpm = tick(c, r, lf, params, track, pos)
	-- a seek (the set's TimePosition jumping more than a beat off its run): the onset clock starts a phrase there (the
	-- tempo grid and the sections follow the position by themselves)
	local jumped = lastPos ~= nil and math.abs(pos - lastPos - dt * music.PlaybackSpeed) > clockNow.len
	lastPos = pos
	sections(r, params, pos, b, beatLen)
	-- a drop's start (not a seek into one): the haze machines puff, at Club, Rave and Event only; on the onset clock
	-- each drop starts a phrase
	local newDrop = sec.dropAt ~= nil and sec.dropAt ~= lastDropAt and not jumped
	if sec.dropAt ~= lastDropAt or jumped then
		lastDropAt = sec.dropAt
		if (sec.dropAt ~= nil or jumped) and bpm == nil then
			ClubRave.reanchor(clockNow, clock, params.PhraseBeats)
			base, phraseBase = clockNow.base, clockNow.phrases
		end
	end
	if mode ~= ClubRave.DRIVE.OWN and mode ~= ClubRave.DRIVE.OVER then
		cones(false)
		return
	end
	moment(params, pos, beatLen)
	if accentDirty then
		accents(c, params)
		accentDirty = false
	end
	local swell = r:GetAttribute(N.Live.Swell) :: number?
	local breath = c.glowMin + (1 - c.glowMin) * (if swell ~= nil then swell else 0)
	ClubRave.frame(state, params, level, b, beatLen, sec, breath, base, phraseBase, lsec)
	local hf = headCues.frame
	hf.level, hf.b, hf.beatLen, hf.pos, hf.breath, hf.base, hf.phraseBase =
		level, b, beatLen, pos, breath, base, phraseBase
	if newDrop then
		puff(sec.peak)
	end
	writeAll, writeOver = scope == params.OwnAll, mode == ClubRave.DRIVE.OVER
	-- the cones, through ClubRig's hook (a ClubRig without it never reads them)
	cones(mode == ClubRave.DRIVE.OWN, music, track)
	if mode == ClubRave.DRIVE.OWN then
		if writeAll then
			flash(c, r, params)
		end
		write()
	else
		task.defer(write)
	end
end
table.insert(connections, RunService.RenderStepped:Connect(onRender))

-- destroyed (a script sync): its connections off and everything handed back to ClubRig
local stopping: RBXScriptConnection
stopping = script.Destroying:Connect(function()
	stopping:Disconnect()
	for _, conn in connections do
		conn:Disconnect()
	end
	if lifeConn ~= nil then
		lifeConn:Disconnect()
	end
	release()
end)
