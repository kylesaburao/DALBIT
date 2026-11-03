--!strict
-- ECLIPSE's rave (brief 18 items 21 and 29, README "ECLIPSE rave"), on each client. At Club (a club track on a normal
-- night) it runs HaloShow's calm patterns on the overhead loop (the halo's two glow lines and the corona); at Rave and
-- Event it also drives every laser beam on its own (its on and off, angle, sweep direction and speed), wider and faster
-- than the club show, and flashes the heads and strobes on the beat through ClubRig. At Normal (a staff cue other than
-- Music that is not a lease, or the player's reduce motion on) it writes nothing and ClubRig's show runs as it is.
-- Staff cues as leases (brief 41 item 20, RaveLevel's header): with any show family switch on (ClubRave.SHOW_SWITCHES
-- in Kit.ClubLife.Show, read once at start), the cues Off and Strobe keep the level and run as scoped overrides. Under
-- Off it asks the loop alone, writes the loop dark, puts the heads' and pars' levels at 0 on the bus (the heads' aims
-- going on), puffs no haze and hands the DJ front light back; under Strobe ClubRig's own Strobe flashes the heads and
-- strobes. With every switch off, every cue other than Music is Normal.
-- The pure half (the levels, the clock, the sections, the laser patterns) is ClubRave's; the loop's patterns and colour
-- are HaloShow's; its cache of the rig's parts and values RigCache's (the cones' places round the rig ConePlaces').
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
-- The lasers and the loop on the room generators (brief 41 item 20): with Kit.ClubLife.Show.Families.Lasers or .Loop
-- on, in every scene the heads' plan picks but BASELINE (answer 19), at Club, Rave and Event, RaveRigRoom gives the
-- room's frames (RoomLights) and RaveRigLasers and RaveRigLoop write them in place of ClubRave.lasers and HaloShow;
-- at Club this script asks Rave_OwnAll while the room drives the lasers (with no beat flashes: Club has no level
-- values). Under BASELINE, a switch off or at Normal, today's code.
-- Values: the rave's from ReplicatedStorage.ClubLife (Kit.ClubLife.Rave), the rig's from ClubRig's own build
-- attributes. Names: RaveNames' (through ClubRave), the music player's SoundNames', the rest RaveRigNames'. A rig part
-- it can't read (a laser with no lens, a head with no pivot, a wash with no haze) is left out with one warning.
-- Its parts: this script is the wiring (the rig's and ClubLife's streams, the handshake with ClubRig, the hand-backs, the
-- beat flashes and the frame handler); the rest are its strict siblings, each handed the one frame record:
--   RaveRigState   the frame record and each field's writer
--   RaveRigBeat    the beat clock, the sections and the special moments
--   RaveRigCones   the cones on the bus, the heads through the show core (RaveShow, RaveHeadCues) with the flag on
--   RaveRigLasers  the lasers' colours, beams and lenses
--   RaveRigLoop    the overhead loop's glow and colour
--   RaveRigRoom    the lasers' and the loop's room frames (RoomLights) and the scope they need at Club
--   RaveRigHaze    the haze machines' puffs on a drop
--   RoomHaze       the haze and mist on the show's scenes (Kit.ClubLife.Show.Families.Haze): the bus's haze field,
--                  nil under BASELINE, Normal, reduce motion, the switch off or with no room show (hazeFrame's
--                  fields from the venue session's evaluated RoomShow); its puffs replace the drop's own
--   RaveRigDj      the DJ front light
-- Nothing it sets replicates. Script (RunContext Client) at ReplicatedStorage.DalbitClub.RaveRig. Mirror of
-- studio/club/client/RaveRig.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ClubRave = require("./ClubRave")
local HaloShow = require("./HaloShow")
local RigCache = require("./RigCache")
local ClubFixtures = require("./ClubFixtures")
local LightsNames = require("./ClubLightsNames")
local N = require("./RaveRigNames")
local RaveRigState = require("./RaveRigState")
local RaveRigBeat = require("./RaveRigBeat")
local RaveRigCones = require("./RaveRigCones")
local RaveRigLasers = require("./RaveRigLasers")
local RaveRigLoop = require("./RaveRigLoop")
local RaveRigHaze = require("./RaveRigHaze")
local RaveRigDj = require("./RaveRigDj")
local RaveRigRoom = require("./RaveRigRoom")
local ClubWarn = require("./ClubWarn")
local RoomHaze = require("./RoomHaze")
local Kit = require("../DalbitShared/Kit")
local Plan = require("../DalbitShared/Plan")
-- the sound system's names, once its folder has replicated
ReplicatedStorage:WaitForChild(N.Module.SoundFolder):WaitForChild(N.Module.SoundNames)
local SoundNames = require("../DalbitSound/SoundNames")

type Cache = RigCache.Cache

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

-- the frame record every part reads (RaveRigState lists each field's writer), and the parts' own state
local ctx = RaveRigState.new()
local beat = RaveRigBeat.new()
local haze = RaveRigHaze.new()
local beams = RaveRigLasers.new(script)
local djLight = RaveRigDj.new()
-- ECLIPSE's lasers and loop on the room generators: the venue's values (Kit.ClubLife.Show is Kit.Venues.eclipse.Show)
local room = RaveRigRoom.new({
	show = Kit.ClubLife.Show,
	mounts = Plan.CLUB_LASERS,
	centre = Plan.HALO_OUTER,
	rays = Kit.Detail.LASER_BEAMS,
	ovals = { Plan.HALO_OUTER, Plan.HALO_INNER, Plan.CORONA },
}, ClubWarn.new("RaveRigRoom", warn))

-- the rig's cache (RigCache), with the lasers' rays (characters and the lasers excluded)
local function build(m: Model, cs: Instance): Cache
	local rays = RaycastParams.new()
	rays.FilterType = Enum.RaycastFilterType.Exclude
	return RigCache.build(m, cs, rays, warnOnce)
end

-- the rig's parts, cached when a Rig streams in (it streams whole); the haze machines' nozzle emitters as they stream in
local function take(inst: Instance)
	local found = ClubFixtures.rigOf(inst)
	local machine = if found == nil then ClubFixtures.machineOf(inst) else nil
	if found ~= nil then
		ctx.rig, ctx.cache = found, nil
	elseif machine ~= nil then
		RaveRigHaze.add(haze, machine)
	end
end
for _, d in building:GetDescendants() do
	take(d)
end
table.insert(connections, building.DescendantAdded:Connect(take))

-- the rave's values, read again whenever ClubLife's attributes change (or ClubLife is replaced)
local dirty = true
local lifeConn: RBXScriptConnection? = nil

-- the handshake: the scope asked and for how long; the flash; the accent ClubRig's wash was last handed (nil: none set)
local asked = 0
local asking: string? = nil
local flashUntil = -math.huge
local flashKey: number?, flashDrop: number? = nil, nil
local flashing: number | false = false
local washAccent: string? = nil
-- the level of the last ask, and whether the scope asked last changed for the room alone (RaveRigRoom.scope)
local askedLevel: string? = nil
local roomTurn = false

-- the cones' bus, and the heads' show core with Kit.ClubLife.Show.Heads on (RaveRigCones builds it once, here)
local coneBus = RaveRigCones.new(warnOnce)
-- whether any show family switch is on (read once): the staff's Off and Strobe then run as leases (RaveLevel)
local shows = ClubRave.showOn(Kit.ClubLife.Show, ClubRave.SHOW_SWITCHES)

-- the Off lease on the bus: every head's and par's level 0, the aims kept
local function blackout(bus: ClubRave.Bus)
	for n in bus.heads do
		bus.heads[n] = 0
	end
	for lens in bus.pars do
		bus.pars[lens] = 0
	end
end
-- the haze on the show's scenes, ECLIPSE's values and bus passed in (venues.md), its frame refilled each frame; the
-- frame's puffs, hasAtmosphere and atmosphere come from the venue session's RoomShow, evaluated at the frame's song
-- time (puffs nil until the session sets them)
local roomHaze = RoomHaze.new({
	show = Kit.ClubLife.Show,
	rave = Kit.ClubLife.Rave,
	plan = Plan,
	warn = warn,
}, ClubRave.bus)
local hazeFrame: RoomHaze.Frame =
	{ puffs = nil, hasAtmosphere = false, atmosphere = {}, songTime = 0, jumped = false, calm = false, accent = false }

-- hands back what this script no longer keeps (loop, lasers: whether it may go on writing each): the loop's built
-- colours, the beams' built widths (and, after "over", the club show's beam transparency), the beat flash, and the
-- wash's own colours back to ClubRig
local function handBack(loop: boolean, lasers: boolean)
	local cache, rig, P = ctx.cache, ctx.rig, ctx.params
	if cache ~= nil and ctx.ownedLasers and not lasers then
		RaveRigLasers.handBack(ctx, cache)
	end
	if not lasers then
		ctx.ownedLasers, ctx.overLasers = false, false
		if flashing ~= false and rig ~= nil and P ~= nil then
			rig:SetAttribute(P.Flash, false)
		end
		flashing = false
	end
	if cache ~= nil and ctx.ownedLoop and not loop then
		RaveRigLoop.handBack(cache)
		RaveRigLasers.handBackColours(cache)
	end
	if not loop then
		ctx.ownedLoop = false
		if washAccent ~= nil and rig ~= nil and P ~= nil then
			rig:SetAttribute(P.AccentAttr, nil)
			rig:SetAttribute(P.AccentLensAttr, nil)
		end
		washAccent = nil
	end
end

-- the cones (RaveRigCones: the heads and pars, only while Kit's Cones.Enabled; dark under the Off lease) and the DJ
-- front light (RaveRigDj, whenever on but under the Off lease) this frame, or handed back
local function cones(on: boolean, music: AudioPlayer?, track: string?)
	local cache, params = ctx.cache, ctx.params
	local C = if params ~= nil then params.cones else nil
	local off = ctx.lease == ClubRave.LEASE.OFF
	if on and cache ~= nil and params ~= nil and C ~= nil and C.Enabled then
		RaveRigCones.write(coneBus, ctx, cache, params, C, music, track)
		if off then
			blackout(coneBus.bus)
		end
	elseif coneBus.bus.active then
		RaveRigCones.off(coneBus)
	end
	if not on then
		RoomHaze.off(roomHaze)
	end
	if on and not off and cache ~= nil and params ~= nil and C ~= nil then
		RaveRigDj.drive(djLight, ctx, cache, params, C)
	else
		RaveRigDj.back(djLight)
	end
end

-- hands everything back and stops asking
local function release()
	cones(false)
	handBack(false, false)
	local rig, P = ctx.rig, ctx.params
	if asking ~= nil and rig ~= nil and P ~= nil then
		rig:SetAttribute(P.Own, false)
	end
	asking = nil
end

-- the accents' colours (lights and lenses): violet ClubRig's, red Kit's
local function accents(c: Cache, params: ClubRave.Params)
	ctx.accentLight[ClubRave.VIOLET], ctx.accentLens[ClubRave.VIOLET] = c.violet, c.violetLens
	ctx.accentLight[ClubRave.RED], ctx.accentLens[ClubRave.RED] = params.RedLight, params.RedLens
end

-- the loop, and with writeAll the lasers, for this frame's state
local writeAll, writeOver = false, false
local accentDirty = true
local function write()
	local c, r, params, halo = ctx.cache, ctx.rig, ctx.params, ctx.halo
	if c == nil or r == nil or r.Parent == nil or params == nil or halo == nil then
		return
	end
	ctx.ownedLoop = true
	local state = ctx.state
	local accent = state.accent
	local L = state.L
	local fixtures = if L ~= nil and L.fixtures ~= nil then L.fixtures else params.clubFixtures
	-- the wash's accent, through ClubRig's hook. ClubRig takes a new one on its next frame, or this one, whichever
	-- order the two run in, so for the frame the accent is handed over this script's own fixtures show white: the old
	-- and the new accent never show together
	local wash = if fixtures.Wash then accent else nil
	if wash ~= washAccent then
		washAccent = wash
		r:SetAttribute(params.AccentAttr, if wash ~= nil then ctx.accentLight[wash] else nil)
		r:SetAttribute(params.AccentLensAttr, if wash ~= nil then ctx.accentLens[wash] else nil)
		accent = nil
	end
	if ctx.lease == ClubRave.LEASE.OFF then
		RaveRigLoop.dark(c)
	else
		RaveRigLoop.write(ctx, c, params, halo, accent, fixtures.Halo == true, RaveRigRoom.loopOf(room))
	end
	if not writeAll then
		RaveRigLasers.writeClub(beams, ctx, c, params, accent)
		return
	end
	ctx.ownedLasers, ctx.overLasers = true, writeOver
	if room.lasersOn then
		RaveRigLasers.writeRoom(beams, ctx, c, params, accent, room.beams)
	elseif state.L ~= nil then
		RaveRigLasers.write(beams, ctx, c, params, accent)
	else
		warnOnce("roomLasers", "the room's lasers have no frame at Club this frame; the beams hold")
	end
end

-- ClubLife, its values read again when they change
local function refreshLife()
	local now = ReplicatedStorage:FindFirstChild(N.Life.Folder)
	if now ~= ctx.life then
		ctx.life, dirty = now, true
		if lifeConn ~= nil then
			lifeConn:Disconnect()
		end
		lifeConn = if now ~= nil
			then now.AttributeChanged:Connect(function()
				dirty = true
			end)
			else nil
	end
	local life = ctx.life
	if dirty and life ~= nil then
		local attrs = life:GetAttributes()
		local P = ClubRave.params(attrs)
		ctx.params = P
		ctx.halo = if P ~= nil then HaloShow.params(attrs) else nil
		RaveRigLasers.clearLevels(beams)
		RaveRigLasers.clearColours(beams)
		accentDirty = true
		dirty = false
	end
end

-- the rig's cache, made when a Rig has streamed in and dropped when it streams out
local function refreshRig()
	local old = ctx.rig
	if old ~= nil and old.Parent == nil then
		ctx.rig, ctx.cache = nil, nil
	end
	local rig = ctx.rig
	local cs = if rig ~= nil then rig:FindFirstChild(N.Rig.Script) else nil
	if rig ~= nil and ctx.cache == nil and cs ~= nil then
		ctx.cache = build(rig, cs)
		RaveRigLasers.clearColours(beams)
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
local function ask(
	r: Model,
	lf: Instance,
	params: ClubRave.Params,
	track: string?,
	dt: number,
	scene: string?
): (string?, string)
	local sky = ReplicatedStorage:FindFirstChild(N.Sky.Sync)
	local eventName = lf:GetAttribute(N.Life.EventAttribute)
	local event = sky ~= nil and type(eventName) == "string" and sky:GetAttribute(eventName) == true
	local calmName = lf:GetAttribute(N.Life.ReduceMotion)
	local calm = type(calmName) == "string" and player:GetAttribute(calmName) == true
	coneBus.comfort.reduceMotion = calm
	-- the staff's LASER SWEEP (ClubLightsRig sets the flag on this client): Rave at least, every laser group in unison
	local sweep = player:GetAttribute(LightsNames.Player.Sweep) == true
	ctx.state.unison = sweep
	local cue = r:GetAttribute(N.Live.Cue) :: string?
	ctx.level = ClubRave.level(track, params.hard, event, cue, calm, sweep, shows)
	ctx.lease = ClubRave.lease(cue, calm, shows)
	local c = ctx.cache
	local scope = ClubRave.scope(ctx.level, params, ctx.lease)
	-- the room's lasers take the fan at Club, but never under the Off lease (ClubRig keeps the lasers dark)
	scope = if c ~= nil and ctx.lease ~= ClubRave.LEASE.OFF
		then RaveRigRoom.scope(room, c, ctx.level, scope, params, scene)
		else scope
	if scope ~= asking then
		-- the room's turn at Club (Rave_OwnLoop and Rave_OwnAll, the level kept): the cones hold while ClubRig answers
		roomTurn = scope ~= nil and asking ~= nil and ctx.level == askedLevel
		asking, asked = scope, 0
		r:SetAttribute(params.Own, if scope ~= nil then scope else false)
	end
	askedLevel = ctx.level
	asked += dt
	local mode = ClubRave.drive(scope, r:GetAttribute(params.Yield), asked, params.HookWait, params)
	-- what may stay this script's: the scope asked, while ClubRig answers it or the answer is awaited
	local holding = mode ~= ClubRave.DRIVE.NONE
	handBack(holding, holding and scope == params.OwnAll)
	return scope, mode
end

-- the beat flashes, through ClubRig (one with the hook), under Rave_OwnAll only: the flag carries the level's
-- FlashBoost while on (false while off)
local function flash(c: Cache, r: Model, params: ClubRave.Params)
	local state, sec = ctx.state, ctx.sec
	if state.flashKey ~= nil and (state.flashKey ~= flashKey or sec.dropAt ~= flashDrop) then
		flashUntil = ctx.clock + c.flashOn
	end
	flashKey, flashDrop = state.flashKey, sec.dropAt
	local on = if ctx.clock < flashUntil then state.L.FlashBoost else false
	if on ~= flashing then
		flashing = on
		r:SetAttribute(params.Flash, on)
	end
end

local function onRender(dt: number)
	ctx.clock += dt
	refreshLife()
	refreshRig()
	local c, r, params, lf = ctx.cache, ctx.rig, ctx.params, ctx.life
	local music = if c ~= nil then musicOf(c) else nil
	if c == nil or r == nil or params == nil or ctx.halo == nil or lf == nil or music == nil then
		release()
		return
	end
	local value = music:GetAttribute(SoundNames.Attr.Track)
	local track = if type(value) == "string" then value else nil
	local scene = RaveRigRoom.scene(room, coneBus.show, track, music.TimePosition)
	local scope, mode = ask(r, lf, params, track, dt, scene)
	local pos = music.TimePosition
	local clockNow, b, beatLen, base, phraseBase, bpm = RaveRigBeat.tick(beat, ctx, c, r, lf, params, track, pos)
	-- a seek (the set's TimePosition jumping more than a beat off its run): the onset clock starts a phrase there (the
	-- tempo grid and the sections follow the position by themselves)
	local lastPos = beat.lastPos
	local jumped = lastPos ~= nil and math.abs(pos - lastPos - dt * music.PlaybackSpeed) > clockNow.len
	beat.lastPos = pos
	RaveRigBeat.sections(beat, ctx, r, params, pos, b, beatLen)
	-- a drop's start (not a seek into one): the haze machines puff, at Club, Rave and Event only; on the onset clock
	-- each drop starts a phrase
	local sec = ctx.sec
	local newDrop = sec.dropAt ~= nil and sec.dropAt ~= beat.lastDropAt and not jumped
	if sec.dropAt ~= beat.lastDropAt or jumped then
		beat.lastDropAt = sec.dropAt
		if (sec.dropAt ~= nil or jumped) and bpm == nil then
			ClubRave.reanchor(clockNow, ctx.clock, params.PhraseBeats)
			base, phraseBase = clockNow.base, clockNow.phrases
		end
	end
	if mode ~= ClubRave.DRIVE.OWN and mode ~= ClubRave.DRIVE.OVER then
		if not (roomTurn and mode == ClubRave.DRIVE.WAIT) then
			cones(false)
		end
		return
	end
	roomTurn = false
	RaveRigBeat.moment(beat, ctx, params, pos, beatLen)
	if accentDirty then
		accents(c, params)
		accentDirty = false
	end
	local swell = r:GetAttribute(N.Live.Swell) :: number?
	local breath = c.glowMin + (1 - c.glowMin) * (if swell ~= nil then swell else 0)
	ClubRave.frame(ctx.state, params, ctx.level, b, beatLen, sec, breath, base, phraseBase, ctx.lsec)
	RaveRigRoom.step(room, ctx, c, scene, pos, dt, track, coneBus.comfort.reduceMotion)
	local hf = coneBus.headCues.frame
	hf.level, hf.b, hf.beatLen, hf.pos, hf.breath, hf.base, hf.phraseBase =
		ctx.level, b, beatLen, pos, breath, base, phraseBase
	hazeFrame.songTime, hazeFrame.jumped = pos, jumped
	hazeFrame.calm, hazeFrame.accent = ctx.level == ClubRave.NORMAL, ctx.state.accent ~= nil
	-- no haze puff under the Off lease (RaveLevel)
	local puffs = ctx.lease ~= ClubRave.LEASE.OFF
	if mode == ClubRave.DRIVE.OWN then
		for _, e in RoomHaze.write(roomHaze, hazeFrame) do
			if puffs then
				RaveRigHaze.puff(haze, ctx, RoomHaze.isPeak(roomHaze, e))
			end
		end
	end
	if newDrop and puffs and not RoomHaze.isActive(roomHaze) then
		RaveRigHaze.puff(haze, ctx, sec.peak)
	end
	writeAll, writeOver = scope == params.OwnAll, mode == ClubRave.DRIVE.OVER
	-- the cones, through ClubRig's hook (a ClubRig without it never reads them)
	cones(mode == ClubRave.DRIVE.OWN, music, track)
	if mode == ClubRave.DRIVE.OWN then
		if writeAll and ctx.state.L ~= nil then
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
