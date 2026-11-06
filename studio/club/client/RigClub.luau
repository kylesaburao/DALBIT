--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"; brief 41 item 21, docs/detail-notes/show-control/venues.md section 4): one
-- show rig's RaveRig session, on each client. RaveRig (RaveRig.client.luau) is the venue runner: it finds the rigs and
-- starts one session per rig through VenueRigs.registry; this module is the per-rig body. Each session holds its own
-- frame record, beat clock, lasers, loop, haze, DJ light, room and cones, writes only its venue's bus (deps.bus,
-- RaveBuses.of its venue id) and the attributes and parts of its own rig, and reads its venue's Show and Rave values
-- (deps.venue, a Kit.ShowVenues entry). What a session does each frame is RaveRig's header ("The level", "Ownership",
-- "The clock", the lasers, the lenses, the heads through the show core and the room generators); the parts are its
-- strict siblings (RaveRigState, RaveRigBeat, RaveRigCones, RaveRigLoop, RaveRigRoom, RaveRigHaze, RoomHaze, RoomBus,
-- RaveRigDj), each handed the one frame record, and the lasers are LaserSystem's on LaserAims' aim inputs.
--   RigClub.start(deps) -> Session
--     deps.rig      the rig model (Build's Rig, carrying its ClubRig script; it streams whole)
--     deps.venueId  the rig's venue id (a Kit.ShowVenues key)
--     deps.venue    the venue's entry: Show (its family switches, rooms and haze values) and Rave
--     deps.bus      the venue's bus (RaveBuses.of(venueId)): the session is its one writer
--     deps.zone     where the venue's haze machines stream in (the rig's parent, the venue's zone): its descendants and
--                   those added after
--     deps.fallback the instance the lasers' rays exclude when the rig has no Lasers model (the runner script)
--     deps.track    the music player's attribute naming the playing Kit.Sound.Assets key (SoundNames.Attr.Track)
--     deps.show     the venue's show session (RaveRigVenue's handle), or nil when the venue runs none: the heads
--                   then keep today's cone maths and the room's families today's code
--     deps.beams    the venue's beam limits (VenueBeams.of its entry): the lasers' reach is its laserRange, else the
--                   rig's LaserMax (VenueBeams.laserMax)
--     deps.warn     Roblox's warn: the family check's output (RigFamilies.check over RigFamilies.Club, at the start)
--   RigClub.idle() -> Session
--     a session that runs nothing (a rig whose venue runs no RaveRig session, VenueRigs.idle): nothing to clean or
--     hand back
--   RigClub.stop(session)
--     its connections off (its Scope cleaned) and everything handed back to ClubRig: the loop's, the beams' and the
--     lenses' built colours, the bus cleared, the ask withdrawn
-- The venue session's seam: the per-venue show session (VenueShow: the heads' ShowCore, its scene plan and the room's
-- RoomShow, compiled once per track) plugs in through deps.show. The session is the venue's VenueShows entry while it
-- runs (set at start, cleared at stop: this module is the entry's one writer), so ClubBlastsWire's RoomBlasts reads
-- the same compiled tracks. Once a frame, after the beat clock, the session's input is set (VenueStep.begin: the
-- song time, track, length, jump and the heads' forced scene) and the session steps once, at its first reader
-- (VenueStep.frame): the heads (RaveRigCones' fill, after the frame's head levels are on the bus, so BASELINE reads
-- this frame's), else just after the cones. Its frame then feeds every family, one path each:
--   - the heads: RaveShow.fill of frame.heads and frame.headCount (no show compiled anywhere else);
--   - the lasers and the loop: RaveRigRoom.step with frame.room and frame.row (VenueStep.lasers) for a venue whose
--     session has a room (ECLIPSE: EclipseRoom); with none (no Room builder, or its module missing) RaveRigRoom's
--     RoomLights;
--   - the haze: the haze frame from frame.roomShow's puffs and frame.room's atmosphere (VenueStep.haze), nil with
--     no room, so RoomHaze keeps today's haze;
--   - the strobes, the wash, the LED walls, glass and leak, and the VIP inlay: RoomBus.write of the frame into the bus's
--     strobe, wash, led and vip (the LED groups and inlay deps.show.fixtures, the venue's Room builder's), calm at the
--     Normal level or under the staff's Off lease so the Off cue's darkness wins; all four nil with no frame, and off
--     wherever the haze is (the cones handed back, the session released);
--   - the blasts: ClubBlastsWire reads the session through VenueShows (its blastsSource).
-- State: each session's own, made at start and dropped at stop; the module holds none.
-- Nothing it sets replicates. ModuleScript at ReplicatedStorage.DalbitClub.RigClub. Mirror of
-- studio/club/client/RigClub.luau in the project folder.
-- RaveRigSession is the forward over this module.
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
local LaserAims = require("./LaserAims")
local RaveRigLoop = require("./RaveRigLoop")
local RaveRigHaze = require("./RaveRigHaze")
local RaveRigDj = require("./RaveRigDj")
local RaveRigRoom = require("./RaveRigRoom")
local ClubWarn = require("./ClubWarn")
local RoomHaze = require("./RoomHaze")
local RoomBus = require("./RoomBus")
local RaveRigVenue = require("./RaveRigVenue")
local RigFamilies = require("./RigFamilies")
local VenueShows = require("./VenueShows")
local VenueStep = require("./VenueStep")
local VenueBeams = require("./VenueBeams")
local Kit = require("../DalbitShared/Kit")
local Plan = require("../DalbitShared/Plan")
local Scope = require("../DalbitShared/Scope")

local MODULE = "RigClub"

type Cache = RigCache.Cache

-- a venue's entry (Kit.ShowVenues' shape: ECLIPSE's; another venue's entry has the same fields)
export type Venue = typeof(Kit.ShowVenues.eclipse)
export type Deps = {
	rig: Model,
	venueId: string,
	venue: Venue,
	bus: ClubRave.Bus,
	zone: Instance,
	fallback: Instance,
	track: string,
	show: RaveRigVenue.Handle?,
	beams: VenueBeams.Beams,
	warn: (message: string) -> (),
}
export type Session = { scope: Scope.Scope, release: () -> () }

local RigClub = {}

function RigClub.start(deps: Deps): Session
	RigFamilies.check(deps.venueId, deps.venue.Show, RigFamilies.Club, deps.warn)
	local player = Players.LocalPlayer
	local scope = Scope.new()
	local venue, bus, rigModel = deps.venue, deps.bus, deps.rig

	-- one warning per reason
	local warned: { [string]: boolean } = {}
	local function warnOnce(key: string, message: string)
		if warned[key] == nil then
			warned[key] = true
			warn(MODULE .. " (" .. deps.venueId .. "): " .. message)
		end
	end

	-- the frame record every part reads (RaveRigState lists each field's writer), and the parts' own state
	local ctx = RaveRigState.new()
	local beat = RaveRigBeat.new()
	local haze = RaveRigHaze.new()
	local beams = LaserAims.new(deps.fallback)
	local djLight = RaveRigDj.new()
	-- the lasers and loop on the room generators: the venue's Show values
	local venueShow = deps.show
	local room = RaveRigRoom.new({
		show = venue.Show,
		-- the venue session's RoomShow drives the room when the session has the venue's room values (its Room
		-- builder's); without them RoomLights, today's
		fromSession = venueShow ~= nil and venueShow.room ~= nil,
		mounts = Plan.CLUB_LASERS,
		centre = Plan.HALO_OUTER,
		rays = Kit.Detail.LASER_BEAMS,
		ovals = { Plan.HALO_OUTER, Plan.HALO_INNER, Plan.CORONA },
	}, ClubWarn.new("RaveRigRoom", warn))

	-- the rig's cache (RigCache), with the lasers' rays (characters and the lasers excluded), its lasers' reach the
	-- venue's
	local function build(m: Model, cs: Instance): Cache
		local rays = RaycastParams.new()
		rays.FilterType = Enum.RaycastFilterType.Exclude
		local cache = RigCache.build(m, cs, rays, warnOnce, Kit.ClubLife.Show.Flash)
		cache.laserMax = VenueBeams.laserMax(deps.beams, cache.laserMax)
		return cache
	end

	-- the rig (it streams whole, so it arrives with its script); the haze machines' nozzle emitters as they stream in
	ctx.rig = rigModel
	local function take(inst: Instance)
		local machine = ClubFixtures.machineOf(inst)
		if machine ~= nil then
			RaveRigHaze.add(haze, machine)
		end
	end
	for _, d in deps.zone:GetDescendants() do
		take(d)
	end
	scope:add(deps.zone.DescendantAdded:Connect(take))

	-- the rave's values, read again whenever ClubLife's attributes change (or ClubLife is replaced)
	local dirty = true
	local lifeConn: RBXScriptConnection? = nil

	-- the handshake: the scope asked and for how long; the flash; the accent ClubRig's wash was last handed (nil: none)
	local asked = 0
	local asking: string? = nil
	local flashUntil = -math.huge
	local flashKey: number?, flashDrop: number? = nil, nil
	local flashing: number | false = false
	local washAccent: string? = nil
	-- the level of the last ask, and whether the scope asked last changed for the room alone (RaveRigRoom.scope)
	local askedLevel: string? = nil
	local roomTurn = false

	-- the cones on the venue's bus, and the heads' show core with Show.Heads on (RaveRigCones builds it once, here)
	local coneBus = RaveRigCones.new(warnOnce, bus, venueShow)
	-- the venue's session, its VenueShows entry while this session runs (this module the entry's one writer)
	local stepper = if venueShow ~= nil then venueShow.stepper else nil
	if venueShow ~= nil then
		local session = venueShow.session
		VenueShows.set(deps.venueId, session)
		scope:add(function()
			VenueShows.clear(deps.venueId, session)
			venueShow.stop()
		end)
	end
	-- whether any show family switch is on (read once): the staff's Off and Strobe then run as leases (RaveLevel)
	local shows = ClubRave.showOn(venue.Show, ClubRave.SHOW_SWITCHES)

	-- the Off lease on the bus: every head's and par's level 0, the aims kept
	local function blackout(b: ClubRave.Bus)
		for n in b.heads do
			b.heads[n] = 0
		end
		for lens in b.pars do
			b.pars[lens] = 0
		end
	end
	-- the haze on the show's scenes, the venue's values and bus passed in (venues.md), its frame refilled each frame; the
	-- frame's puffs, hasAtmosphere and atmosphere come from the venue session's frame (VenueStep.haze; puffs nil with no
	-- session or no room show)
	local roomHaze = RoomHaze.new({
		show = venue.Show,
		rave = venue.Rave,
		plan = Plan,
		warn = warn,
	}, bus)
	local hazeFrame: RoomHaze.Frame = {
		puffs = nil,
		hasAtmosphere = false,
		atmosphere = {},
		songTime = 0,
		jumped = false,
		calm = false,
		accent = false,
	}
	-- the strobes, wash, LED and inlay on the show's scenes, the venue's fixtures from its show session (none: the LED
	-- and inlay writers stay off)
	local roomBus = RoomBus.new({
		show = venue.Show,
		fixtures = if venueShow ~= nil then venueShow.fixtures else nil,
		warn = warn,
	}, bus)

	-- the beat flash off (the rig attribute Rave_Flash names false) and its window ended, so ClubRig stops flashing at
	-- the cap and nothing resumes it
	local function flashOff(rig: Model?, P: ClubRave.Params?)
		if flashing ~= false and rig ~= nil and P ~= nil then
			rig:SetAttribute(P.Flash, false)
		end
		flashing, flashUntil = false, -math.huge
	end

	-- hands back what this session no longer keeps (loop, lasers: whether it may go on writing each): the loop's built
	-- colours, the beams' built widths (and, after "over", the club show's beam transparency), the beat flash, and the
	-- wash's own colours back to ClubRig
	local function handBack(loop: boolean, lasers: boolean)
		local cache, rig, P = ctx.cache, ctx.rig, ctx.params
		if cache ~= nil and ctx.ownedLasers and not lasers then
			LaserAims.handBack(ctx, cache)
		end
		if not lasers then
			ctx.ownedLasers, ctx.overLasers = false, false
			flashOff(rig, P)
		end
		if cache ~= nil and ctx.ownedLoop and not loop then
			RaveRigLoop.handBack(cache)
			LaserAims.handBackColours(cache)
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
			RoomBus.off(roomBus)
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
		-- order the two run in, so for the frame the accent is handed over this session's own fixtures show white: the
		-- old and the new accent never show together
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
			LaserAims.writeClub(beams, ctx, c, params, accent)
			return
		end
		ctx.ownedLasers, ctx.overLasers = true, writeOver
		if room.lasersOn then
			LaserAims.writeRoom(beams, ctx, c, params, accent, room.beams)
		elseif state.L ~= nil then
			LaserAims.write(beams, ctx, c, params, accent)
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
			LaserAims.clearLevels(beams)
			LaserAims.clearColours(beams)
			accentDirty = true
			dirty = false
		end
	end

	-- the rig's cache, made once the rig carries its script and dropped while the rig is out of the place
	local function refreshRig()
		local rig = ctx.rig
		if rig ~= nil and rig.Parent == nil then
			ctx.cache = nil
			return
		end
		local cs = if rig ~= nil then rig:FindFirstChild(N.Rig.Script) else nil
		if rig ~= nil and ctx.cache == nil and cs ~= nil then
			ctx.cache = build(rig, cs)
			LaserAims.clearColours(beams)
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
		local scope_ = ClubRave.scope(ctx.level, params, ctx.lease)
		-- the room's lasers take the fan at Club, but never under the Off lease (ClubRig keeps the lasers dark)
		scope_ = if c ~= nil and ctx.lease ~= ClubRave.LEASE.OFF
			then RaveRigRoom.scope(room, c, ctx.level, scope_, params, scene)
			else scope_
		if scope_ ~= asking then
			-- the room's turn at Club (Rave_OwnLoop and Rave_OwnAll, the level kept): the cones hold while ClubRig answers
			roomTurn = scope_ ~= nil and asking ~= nil and ctx.level == askedLevel
			asking, asked = scope_, 0
			r:SetAttribute(params.Own, if scope_ ~= nil then scope_ else false)
		end
		askedLevel = ctx.level
		asked += dt
		local mode = ClubRave.drive(scope_, r:GetAttribute(params.Yield), asked, params.HookWait, params)
		-- what may stay this session's: the scope asked, while ClubRig answers it or the answer is awaited
		local holding = mode ~= ClubRave.DRIVE.NONE
		handBack(holding, holding and scope_ == params.OwnAll)
		return scope_, mode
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

	-- the beat clock, the sections and the drop's start (a seek moves the grid; on the onset clock each drop starts a
	-- phrase): this frame's beats, beat length, phrase bases and whether a drop starts or the set jumped
	local function clock(
		c: Cache,
		r: Model,
		lf: Instance,
		params: ClubRave.Params,
		music: AudioPlayer,
		track: string?,
		dt: number
	)
		local pos = music.TimePosition
		local clockNow, b, beatLen, base, phraseBase, bpm = RaveRigBeat.tick(beat, ctx, c, r, lf, params, track, pos)
		-- a seek (the set's TimePosition jumping more than a beat off its run): the onset clock starts a phrase there
		-- (the tempo grid and the sections follow the position by themselves)
		local jumped = VenueStep.jumped(pos, beat.lastPos, dt, music.PlaybackSpeed, clockNow.len)
		beat.lastPos = pos
		RaveRigBeat.sections(beat, ctx, r, params, pos, b, beatLen)
		-- a drop's start (not a seek into one): the haze machines puff, at Club, Rave and Event only
		local sec = ctx.sec
		local newDrop = sec.dropAt ~= nil and sec.dropAt ~= beat.lastDropAt and not jumped
		if sec.dropAt ~= beat.lastDropAt or jumped then
			beat.lastDropAt = sec.dropAt
			if (sec.dropAt ~= nil or jumped) and bpm == nil then
				ClubRave.reanchor(clockNow, ctx.clock, params.PhraseBeats)
				base, phraseBase = clockNow.base, clockNow.phrases
			end
		end
		return pos, b, beatLen, base, phraseBase, jumped, newDrop
	end

	-- the haze: the room's puffs (while ClubRig answers the ask) and the drop's own puff where the room's haze is off;
	-- none under the Off lease (RaveLevel)
	local function hazeStep(mode: string, newDrop: boolean)
		local puffs = ctx.lease ~= ClubRave.LEASE.OFF
		if mode == ClubRave.DRIVE.OWN then
			for _, e in RoomHaze.write(roomHaze, hazeFrame) do
				if puffs then
					RaveRigHaze.puff(haze, ctx, RoomHaze.isPeak(roomHaze, e))
				end
			end
		end
		if newDrop and puffs and not RoomHaze.isActive(roomHaze) then
			RaveRigHaze.puff(haze, ctx, ctx.sec.peak)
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
		local value = music:GetAttribute(deps.track)
		local track = if type(value) == "string" then value else nil
		local scene = RaveRigRoom.scene(room, coneBus.show, track, music.TimePosition)
		local scope_, mode = ask(r, lf, params, track, dt, scene)
		local pos, b, beatLen, base, phraseBase, jumped, newDrop = clock(c, r, lf, params, music, track, dt)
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
		ClubRave.frame(ctx.state, params, ctx.level, b, beatLen, ctx.sec, breath, base, phraseBase, ctx.lsec)
		local hf = coneBus.headCues.frame
		hf.level, hf.b, hf.beatLen, hf.pos, hf.breath, hf.base, hf.phraseBase =
			ctx.level, b, beatLen, pos, breath, base, phraseBase
		-- the venue session's seam: this frame's input; the session steps at its first reader (the header)
		if stepper ~= nil then
			coneBus.comfort.flashMaxRate = RigCache.flashRate(c, coneBus.comfort.reduceMotion)
			local show = coneBus.show
			VenueStep.begin(
				stepper,
				track,
				pos,
				music.TimeLength,
				jumped,
				if show ~= nil then show.forcedScene() else nil
			)
		end
		writeAll, writeOver = scope_ == params.OwnAll, mode == ClubRave.DRIVE.OVER
		-- the cones, through ClubRig's hook (a ClubRig without it never reads them)
		cones(mode == ClubRave.DRIVE.OWN, music, track)
		local frame = if stepper ~= nil then VenueStep.frame(stepper) else nil
		RaveRigRoom.step(room, ctx, c, scene, pos, dt, track, coneBus.comfort.reduceMotion, frame)
		hazeFrame.songTime, hazeFrame.jumped = pos, jumped
		hazeFrame.calm, hazeFrame.accent = ctx.level == ClubRave.NORMAL, ctx.state.accent ~= nil
		if frame ~= nil then
			VenueStep.haze(frame, hazeFrame)
		end
		hazeStep(mode, newDrop)
		if mode == ClubRave.DRIVE.OWN then
			RoomBus.write(roomBus, frame, ctx.level, ctx.lease)
		end
		if writeAll and ctx.state.L == nil then
			-- the lasers held at a level with no beat flashes (Club, the room's scene): a flash on when the level
			-- dropped never ends through flash(), so it ends here
			flashOff(r, params)
		end
		if mode == ClubRave.DRIVE.OWN then
			if writeAll and ctx.state.L ~= nil then
				flash(c, r, params)
			end
			write()
		else
			task.defer(write)
		end
	end
	scope:add(RunService.RenderStepped:Connect(onRender))
	scope:add(function()
		if lifeConn ~= nil then
			lifeConn:Disconnect()
			lifeConn = nil
		end
	end)

	return { scope = scope, release = release }
end

function RigClub.idle(): Session
	return { scope = Scope.new(), release = function() end }
end

function RigClub.stop(session: Session)
	session.scope:clean()
	session.release()
end

return table.freeze(RigClub)
