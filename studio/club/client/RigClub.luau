--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"; brief 41 item 21, docs/detail-notes/show-control/venues.md section 4): the
-- drive of RigSession for a rig with a ClubRig script, on each client. RaveRig (RaveRig.client.luau) is the venue runner:
-- it finds the rigs and starts one session per rig through VenueRigs.registry; RigSession owns the frame's order, the room
-- writers and the session's lifetime, and this module is everything else per rig. Each session holds its own
-- frame record, beat clock, lasers, loop, haze, DJ light, room and cones, writes only its venue's bus (deps.bus,
-- RaveBuses.of its venue id) and the attributes and parts of its own rig, and reads its venue's Show and Rave values
-- (deps.venue, a Kit.ShowVenues entry). What a session does each frame is RaveRig's header ("The level", "Ownership",
-- "The clock", the lasers, the lenses, the heads through the show core and the room generators); the parts are its
-- strict siblings (RaveRigState, RaveRigBeat, RaveRigCones, RaveRigLoop, RaveRigRoom, RaveRigHaze, RoomHaze, RoomBus,
-- RaveRigDj), each handed the one frame record, and the lasers are LaserSystem's on LaserAims' aim inputs.
--   RigClub.start(deps, onAir?) -> RigSession.Session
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
--     deps.sight    the rig's sight (RigSight.of over Kit.ClientGate.ClubRig, the values ClubRig's own gate reads), or nil:
--                   RigSession hands the session back while it is false (see "Out of sight" below)
--     deps.warn     Roblox's warn: the family check's output (RigFamilies.check over RigFamilies.Club, at the start)
--     onAir         the rig's music source composer (ClubMusic.OnAir; nil: the house source alone). The house source is
--                   ClubRig's ObjectValue Music under the cache's script and its deps.track attribute (ClubMusic.house);
--                   onAir(house, prepare) gives the source every frame reads, once at start, prepare the venue session's
--                   VenueShow prepare of a key under the comfort record's values (no show: nothing prepared). While the
--                   source gives a player other than the house's (a player DJ's deck on air) the session publishes it
--                   under ClubRig's script for ClubRig's own readers (ClubAir.publish: its analyzer and mapped drops),
--                   and cleared there at stop (ClubAir.clear). The music's PlaybackSpeed reaches the seek check
--                   (VenueStep.jumped) and, on a published tempo's grid (song time), the beat clock's floor
--                   (RaveRigBeat.tick) and the cones' flash grid (RaveRigCones.write), so they keep their wall-time gaps
--                   at any tempo; the lamps' own limits are ClubRig's, on its frame clock (ClubRigLook)
--   RigSession.stop(session) stops it: its connections off (its Scope cleaned) and everything handed back to ClubRig: the
--     loop's, the beams' and the lenses' built colours, the bus cleared, the ask withdrawn
-- The hooks, each frame, in RigSession's order:
--   input  ClubLife's values, the rig's cache, the music, the ask and ClubRig's answer (the show's comfort takes the
--          player's reduce motion and ClubRig's flash rate), the beat clock, a moment and ClubRave.frame. No frame this tick
--          with no cache, rig, ClubLife or music, or while ClubRig's answer is NONE or WAIT
--   rest   with a part missing everything handed back; else the cones off, but held through the room's turn at Club
--   heads  the cones (the session steps at its first reader inside them) and the DJ front light
--   step   RaveRigRoom.step and the haze
--   render the beat flash, then the loop and the lasers, written now under OWN or deferred under OVER
-- Out of sight (F7-04): the session is in sight while deps.sight is and ClubRig is not dormant (the rig's BuildNames.Rig.
-- Dormant attribute, which ClubRig keeps while the camera is far from the rig). Out of sight RigSession releases it as at
-- stop (the ask withdrawn, every write handed back, the engine's lasers dark) and runs none of the hooks above, so the
-- rig's two scripts sleep and wake together: ClubRig's answer on Rave_Yield stays as it was while it sleeps, so a
-- session still asking would take it for a live answer, or, with none, write the lasers and the loop itself ("over")
-- after Rave_HookWait. ClubRig sets Dormant false and runs its frame in the same handler, so by the time the session reads
-- it false ClubRig has answered the ask for that frame. Back in sight, the clock, the sections and the show's stepper take
-- the music's moved position as a seek (VenueStep.jumped: the grid and the onset clock re-anchor, no drop's haze puff).
-- The laser engine (brief 55 items 5 and 12): while it draws ECLIPSE's lasers (LaserVenueInput.eclipseLive of the
-- venue's Rig), the rig's cache holds no laser (RigCache.build's engineLasers), so the rave writes none and ClubRig's
-- sweep none (ClubRigLasers), and EclipseLasers draws them over the room's LaserHost (deps.show's room, EclipseRoom's),
-- its values RigStadiumSetup.values and its colours RigStadiumSetup.paletteOf over the venue, bound under the rig each
-- time its cache is made. Each frame with music: in step with the session frame's room gate and accent, else (ClubRig
-- not answering) after rest with no room gate (no flash); always the playing track at its TimePosition, the player's
-- reduce motion and the rave's level. Only ECLIPSE's venue runs the engine. The staff's controls as today's
-- ECLIPSE lasers take them: the STAFF LASERS press and LIGHTS LASER SWEEP through the venue's LIGHTS cues
-- (StadiumLightsCues over its Configuration, VenueAt.configOf with ClubLife's name: its laser force alone, since
-- ClubLightsRig shows the LIGHTS cue itself), started with the engine's lasers and stopped with the session; and the
-- rig's Cue Hold (ClubNames.Cue.Hold, read each frame the ask runs) holds every laser where it stands
-- (EclipseLasers.step's hold). Dark with no music and under the rig's Cue Off, a lease or not, as ClubRig darkens
-- today's lasers whatever the show switches; as built at stop. Not live, or with the venue's Show.Families.Lasers off
-- or no LaserHost, none (the last two warned once: the lasers stay dark)
-- The venue session's seam: the per-venue show session (VenueShow: the heads' ShowCore, its scene plan and the room's
-- RoomShow, compiled once per track) plugs in through deps.show. The session is the venue's VenueShows entry while it
-- runs (RigSession's), so ClubBlastsWire's RoomBlasts reads
-- the same compiled tracks. Once a frame, after the beat clock, the session's input is set (VenueStep.begin: the
-- song time, track, length, jump and the heads' forced scene) and the session steps once, at its first reader
-- (VenueStep.frame): the heads (RaveRigCones' fill, after the frame's head levels are on the bus, so BASELINE reads
-- this frame's), else just after the cones. Its frame then feeds every family, one path each:
--   - the heads: RaveShow.fill of frame.heads and frame.headCount (no show compiled anywhere else);
--   - the lasers and the loop: RaveRigRoom.step with frame.room and frame.row (VenueStep.lasers) for a venue whose
--     session has a room (ECLIPSE: EclipseRoom); with none (no Room builder, or its module missing) RaveRigRoom's
--     RoomLights;
--   - the haze: the haze frame from frame.roomShow's puffs and frame.room's atmosphere (VenueStep.haze), nil with
--     no room, so RoomHaze keeps today's haze; its swell into each drop HazeSwell.level of the track at its position
--     (over deps.show's tracks, Kit.LaserEngine.Sections and Kit.HazeSwell; 0 with no show);
--   - the strobes, the wash, the LED walls, glass and leak, and the VIP inlay: RigSession's RoomBus.write of the frame into
--     the bus's strobe, wash, led and vip under OWN (the LED groups and inlay deps.show.fixtures, the venue's Room
--     builder's), calm at the
--     Normal level or under the staff's Off lease so the Off cue's darkness wins; all four nil with no frame, and off
--     wherever the haze is (the cones handed back, the session released);
--   - the blasts: ClubBlastsWire reads the session through VenueShows (its blastsSource);
--   - the pattern slot (brief 85, deps.show's coord; Kit.ShowCoord.Pattern.Enabled), through CoordVenue: its frame
--     resolved in the session's resolve step from the music readInput read (before its mode check), so the rest path has
--     it too; after the engine's lasers, its lamps on the bus (nil with no pattern, under the staff's Off cue or its lease
--     and on release) and its attributes on the rig (CoordVenue.mark), on the session's frame and on its rest path with
--     music (REDUCE MOTION rests it), where the bus takes the slot's heads too (CoordVenue.restHeads);
--     while its Led layer plays, the loop shows its halo, inner and corona elements (CoordVenueLamps.halo in place of the
--     room's loop, tinting toward their accent in the lasers' colours, CoordVenueLamps.colours), and the DJ front light
--     its DJ element's level and colour (RaveRigDj.drive's lamp, read from the last frame's lamps).
-- The rig's place: one VenueFrame place per session on the Building's frame (Kit.Building), the frame the Build sets
-- the rig on, handed to the engine's lasers and the heads' aim points (RaveRigCones.new; the saved show data stays in
-- construction terms, SavedFrame).
-- State: each session's own, made at start and dropped at stop; the module holds none.
-- Nothing it sets replicates. ModuleScript at ReplicatedStorage.DalbitClub.RigClub. Mirror of
-- studio/club/client/RigClub.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClubAir = require("./ClubAir")
local ClubMusic = require("./ClubMusic")
local ClubNames = require("./ClubNames")
local ClubRave = require("./ClubRave")
local EclipseLasers = require("./EclipseLasers")
local EclipseShowNames = require("./EclipseShowNames")
local LaserVenueInput = require("./Show/Laser/LaserVenueInput")
local RigStadiumSetup = require("./RigStadiumSetup")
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
local HazeSwell = require("./HazeSwell")
local RoomHaze = require("./RoomHaze")
local RoomBus = require("./RoomBus")
local RigFamilies = require("./RigFamilies")
local RigSession = require("./RigSession")
local VenueShow = require("./VenueShow")
local VenueStep = require("./VenueStep")
local VenueBeams = require("./VenueBeams")
local RoomShow = require("./Show/RoomShow")
local RoomTypes = require("./Show/RoomTypes")
local StadiumLightsCues = require("./StadiumLightsCues")
local VenueAt = require("./VenueAt")
local VenueFrame = require("./VenueFrame")
local Kit = require("../DalbitShared/Kit")
-- the pattern slot's glue (brief 85), loaded only with Kit.ShowCoord.Pattern.Enabled on (its lamps' rules,
-- CoordVenueLamps, load either way: the renderers read them)
local CoordVenue = if Kit.ShowCoord.Pattern.Enabled then require("./CoordVenue") else nil
-- the pattern slot's lamps (brief 85): its writer, made only while the venue has a pattern slot
local CoordVenueLamps = require("./CoordVenueLamps")
local CoordNames = require("./Show/Coord/CoordNames")
local CoordSites = require("./Show/Coord/CoordSites")
type CoordHandle = typeof(require("./CoordVenue").NoHandle)
local Plan = require("../DalbitShared/Plan")
local BuildingFrame = require("../DalbitShared/BuildingFrame")
local BuildNames = require("../DalbitShared/BuildNames")

local MODULE = "RigClub"

type Cache = RigCache.Cache

type Frame = VenueShow.Frame

export type Venue = RigSession.Venue
export type Deps = RigSession.RigDeps
export type Session = RigSession.Session

local RigClub = {}

-- a world direction's X and Z as the plate's x and y on the Building's frame (RigCache's plateDir)
local function plateDir(wx: number, wz: number): (number, number)
	local x, y = BuildingFrame.worldVectorToPlate(Kit.Building, wx, 0, wz)
	return x, y
end

-- a loop segment's ring, plan angle and place in its ring (CoordVenueLamps.halo's place)
local function segmentPlace(e: RigCache.Segment): (string, number, number)
	return e.ring, e.u, e.i
end

-- the laser engine's lasers while it draws the venue's (the header's), on the rig's place, or nil
local function engineOf(deps: Deps, parts: RigSession.Parts, place: VenueFrame.Place): EclipseLasers.Lasers?
	local venue, show = deps.venue, deps.show
	local function say(reason: string)
		deps.warn(MODULE .. " (" .. deps.venueId .. "): " .. reason)
	end
	if venue.Show.Families.Lasers ~= true then
		say("the venue's Show.Families.Lasers is off; the laser engine's lasers stay dark")
		return nil
	end
	local room = if show ~= nil then show.room else nil
	local host = if room ~= nil then room.laserHost else nil
	if show == nil or host == nil then
		say("the laser engine draws the venue's lasers, but its room has no laser engine; they stay dark")
		return nil
	end
	local _, values = RigStadiumSetup.values(venue, deps.beams, nil)
	-- the staff's laser force: the venue's LIGHTS cues on its Configuration (ClubLife's), its flash rate ClubLife's
	local cues = StadiumLightsCues.start({
		venueId = deps.venueId,
		entry = {
			Names = { Config = VenueAt.configOf(venue, ClubNames.Inst.ClubLife) },
			Show = { Flash = Kit.ClubLife.Show.Flash },
		},
		warn = deps.warn,
	})
	if cues ~= nil then
		parts.scope:add(function()
			StadiumLightsCues.stop(cues)
		end)
	end
	local l = EclipseLasers.new({
		host = host,
		tracks = show.tracks,
		values = values,
		palette = RigStadiumSetup.paletteOf(),
		roles = deps.bus.ROLE,
		place = place,
		cues = cues,
		coord = if CoordVenue ~= nil and show.coord ~= nil then CoordVenue.lasersFor(show.coord) else nil,
		warn = deps.warn,
	})
	EclipseLasers.watch(l, parts.scope)
	return l
end

-- the drive over the session's scope and room writers
local function driveOf(deps: Deps, parts: RigSession.Parts, onAir: ClubMusic.OnAir?): RigSession.Drive
	local player = Players.LocalPlayer
	local scope, roomBus = parts.scope, parts.roomBus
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
	-- the rig's place: the Building's frame (Kit.Building), which the Build sets the rig on; the engine's lasers and the
	-- heads' aim points (RaveRigCones) take it
	local place = VenueFrame.place(BuildingFrame, Kit.Building)
	-- the laser engine draws the venue's lasers (ECLIPSE only, Kit's switch over its Rig; any other venue keeps today's
	-- lasers), and its lasers when it can
	local engineLive = deps.venueId == EclipseShowNames.Venue
		and venue.Rig ~= nil
		and LaserVenueInput.eclipseLive(venue.Rig, Kit.LaserRigNames)
	local engine = if engineLive then engineOf(deps, parts, place) else nil
	-- the music, track and frame time the engine's lasers draw at when there is no session frame (nil: no music)
	local engineMusic: AudioPlayer? = nil
	local engineTrack: string? = nil
	local engineDt = 0
	-- whether the rig's Cue holds the lasers where they stand or darkens them (both read by the ask), and the engine's
	-- frame input, reused
	local engineHold, engineOff = false, false
	local engineInput: EclipseLasers.Input = {
		key = nil,
		pos = 0,
		calm = false,
		roomShow = nil,
		accent = nil,
		wash = nil,
		level = nil,
		dt = 0,
		hold = false,
	}
	local djLight = RaveRigDj.new()
	-- the music's PlaybackSpeed while the beat clock runs on a published tempo's grid, else nil (clock sets it)
	local gridSpeed: number? = nil
	-- the lasers and loop on the room generators: the venue's Show values
	local venueShow = deps.show
	-- the pattern slot's handle and its lamps' writer (nil with the slot off)
	local coord: CoordHandle = if venueShow ~= nil then venueShow.coord else nil
	local lampWriter = if coord ~= nil then CoordVenueLamps.new() else nil
	-- the pattern slot's colours: the lasers' accents and white (nil with no slot)
	local lampColours: { accents: { [string]: Color3 }, white: Color3 }? = nil
	if lampWriter ~= nil then
		local accents, white = CoordVenueLamps.colours(Kit)
		lampColours = { accents = accents, white = white }
	end
	local lampTints = if lampColours ~= nil then lampColours.accents else nil
	-- the DJ front light's level and colour from the pattern slot's Led layer (its DJ element, in the lasers' colours),
	-- nil while no pattern addresses it (the bus's lamps, written last frame: the cones run before the lasers resolve)
	local djLamp = CoordVenueLamps.EclipseLed[CoordSites.LedId.Dj]
	local function djLampOf(): (number?, Color3?)
		local lamps = bus.lamps
		local layer = CoordVenueLamps.layerOf(lamps, CoordNames.Layer.Led)
		local level = if layer ~= nil then CoordVenueLamps.level(layer, djLamp) else nil
		if lamps == nil or layer == nil or level == nil or lampColours == nil then
			return nil, nil
		end
		local colour = CoordVenueLamps.colourOf(lamps, layer.colour[djLamp], lampColours.accents, lampColours.white)
		return level, colour
	end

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
		local cache = RigCache.build(m, cs, rays, warnOnce, Kit.ClubLife.Show.Flash, plateDir, engineLive)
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
	-- the frame's record for RigSession, reused every frame
	local input: RigSession.Input = {
		track = nil,
		pos = 0,
		length = nil,
		jumped = false,
		forced = nil,
		calm = false,
		flashMaxRate = 0,
		level = ClubRave.NORMAL,
		lease = nil,
		writesBus = false,
	}

	-- the cones on the venue's bus, and the heads' show core with Show.Heads on (RaveRigCones builds it once, here)
	local coneBus = RaveRigCones.new(warnOnce, bus, venueShow, place)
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
		swell = 0,
	}
	-- the drop's swell for the haze frame: the session's logged tracks on the section map (none with no session)
	local hazeSwell = if venueShow ~= nil
		then HazeSwell.new(
			venueShow.tracks,
			Kit.LaserEngine.Sections,
			Kit.HazeSwell,
			ClubWarn.new(MODULE .. " (" .. deps.venueId .. ")", warn)
		)
		else nil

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
			RaveRigCones.write(coneBus, ctx, cache, params, C, music, track, gridSpeed)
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
			local djLevel, djColour = djLampOf()
			RaveRigDj.drive(djLight, ctx, cache, params, C, djLevel, djColour)
		else
			RaveRigDj.back(djLight)
		end
	end

	-- hands everything back and stops asking
	local function release()
		cones(false)
		handBack(false, false)
		if engine ~= nil then
			EclipseLasers.dark(engine)
		end
		local rig, P = ctx.rig, ctx.params
		if asking ~= nil and rig ~= nil and P ~= nil then
			rig:SetAttribute(P.Own, false)
		end
		asking = nil
		if CoordVenue ~= nil and coord ~= nil then
			CoordVenue.release(coord, bus, rigModel)
		else
			bus.lamps = nil
		end
	end

	-- the pattern slot's lamps on the bus and its attributes on the rig, after the engine's lasers resolved its frame
	-- (the header's); none under the staff's Off cue or its lease, when the lasers don't step and the frame is stale
	local function lampsStep()
		if CoordVenue ~= nil and coord ~= nil and lampWriter ~= nil then
			CoordVenue.busLamps(coord, lampWriter, bus, rigModel, engineOff or ctx.lease == ClubRave.LEASE.OFF)
		end
	end

	-- the loop's frames, its accent, whether it tints and the colours its accent names: the pattern slot's halo while
	-- its Led layer plays, toward its room accent in the lasers' colours (lampTints), else the room's loop (nil:
	-- HaloShow) with the frame's accent in the rave's own (nil tints)

	local function loopOf(
		c: Cache,
		accent: string?,
		tints: boolean
	): (RaveRigRoom.Loop?, string?, boolean, { [string]: Color3 }?)
		local lamps = bus.lamps
		local pattern = if lampWriter ~= nil
			then CoordVenueLamps.halo(lampWriter, lamps, c.loop, segmentPlace, #c.lights)
			else nil
		if lamps == nil or pattern == nil then
			return RaveRigRoom.loopOf(room), accent, tints, nil
		end
		return pattern, CoordVenueLamps.haloAccent(lamps), true, lampTints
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
			local loop, loopAccent, tints, colours = loopOf(c, accent, fixtures.Halo == true)
			RaveRigLoop.write(ctx, c, params, halo, loopAccent, tints, loop, colours)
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
			if engine ~= nil then
				EclipseLasers.bind(engine, rig)
			end
			LaserAims.clearColours(beams)
			accentDirty = true
		end
	end

	-- the music every frame reads (the header's onAir): the house set (ClubRig's ObjectValue Music under the cache's
	-- script), through the player DJ's on-air composer when given
	local function scriptOf(): Instance?
		local c = ctx.cache
		return if c ~= nil then c.script else nil
	end
	local function prepare(trackKey: string): boolean
		local show = deps.show
		return if show ~= nil then show.session.prepare(trackKey, nil, show.comfort) else false
	end
	local source = ClubMusic.compose(ClubMusic.house(scriptOf, deps.track), onAir, prepare)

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
		input.calm = calm
		-- the staff's LASER SWEEP (ClubLightsRig sets the flag on this client): Rave at least, every laser group in unison
		local sweep = player:GetAttribute(LightsNames.Player.Sweep) == true
		ctx.state.unison = sweep
		local cue = r:GetAttribute(N.Live.Cue) :: string?
		engineHold, engineOff = cue == ClubNames.Cue.Hold, cue == ClubNames.Cue.Off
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
		local speed = music.PlaybackSpeed
		local clockNow, b, beatLen, base, phraseBase, bpm =
			RaveRigBeat.tick(beat, ctx, c, r, lf, params, track, pos, speed)
		-- the cones' flash grid is in song time on a published tempo's grid, in frame time on the onset clock
		gridSpeed = if bpm ~= nil then speed else nil
		-- a seek (the set's TimePosition jumping more than a beat off its run): the onset clock starts a phrase there
		-- (the tempo grid and the sections follow the position by themselves)
		local jumped = VenueStep.jumped(pos, beat.lastPos, dt, speed, clockNow.len)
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

	-- the frame's own parts, which readInput sets for the hooks after it: the music, ClubRig's answer, the scene and whether a
	-- drop starts. With a frame on, its cache, rig and values stand all frame: readInput returned only with each there
	local playing: AudioPlayer? = nil
	local mode: string = ClubRave.DRIVE.NONE
	local scene: string? = nil
	local newDrop = false

	-- ClubRig hasn't taken the ask (NONE or WAIT): the cones off, but held through the room's turn
	local function unanswered()
		if not (roomTurn and mode == ClubRave.DRIVE.WAIT) then
			cones(false)
		end
	end
	-- why this tick has no frame
	local resting: () -> () = release

	local function readInput(dt: number): RigSession.Input?
		ctx.clock += dt
		refreshLife()
		refreshRig()
		local c, r, params, lf = ctx.cache, ctx.rig, ctx.params, ctx.life
		local music: AudioPlayer?, track: string? = nil, nil
		if c ~= nil then
			music, track = source()
			ClubAir.publish(c.script, music, track, ClubMusic.houseOf(c.script))
		end
		engineMusic, engineDt, engineHold, engineOff = nil, dt, false, false
		if c == nil or r == nil or params == nil or ctx.halo == nil or lf == nil or music == nil then
			resting = release
			return nil
		end
		engineMusic, engineTrack = music, track
		scene = RaveRigRoom.scene(room, coneBus.show, track, music.TimePosition)
		local scope_, answer = ask(r, lf, params, track, dt, scene)
		mode = answer
		local pos, b, beatLen, base, phraseBase, jumped, dropped = clock(c, r, lf, params, music, track, dt)
		newDrop = dropped
		if mode ~= ClubRave.DRIVE.OWN and mode ~= ClubRave.DRIVE.OVER then
			resting = unanswered
			return nil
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
		writeAll, writeOver = scope_ == params.OwnAll, mode == ClubRave.DRIVE.OVER
		playing = music
		local show = coneBus.show
		input.track, input.pos, input.length, input.jumped = track, pos, music.TimeLength, jumped
		input.forced = if show ~= nil then show.forcedScene() else nil
		input.flashMaxRate = RigCache.flashRate(c, input.calm)
		input.level, input.lease, input.writesBus = ctx.level, ctx.lease, mode == ClubRave.DRIVE.OWN
		return input
	end

	-- the engine's lasers this frame (the header's): dark under the Off cue (the lease's too), held under the Hold cue
	local function engineStep(
		track: string?,
		pos: number,
		calm: boolean,
		roomShow: RoomShow.RoomShow?,
		accent: RoomTypes.RoomAccent?
	)
		if engine == nil then
			return
		end
		if engineOff or ctx.lease == ClubRave.LEASE.OFF then
			EclipseLasers.dark(engine)
			return
		end
		local e = engineInput
		e.key, e.pos, e.calm, e.roomShow, e.accent = track, pos, calm, roomShow, accent
		e.wash, e.level, e.dt, e.hold = bus.wash, ctx.level, engineDt, engineHold
		EclipseLasers.step(engine, e)
	end
	-- with no session frame: the engine's lasers on the music with no room gate, dark with none
	local function engineIdle()
		local music = engineMusic
		if engine == nil or ctx.cache == nil then
			return
		end
		if music == nil then
			EclipseLasers.dark(engine)
		else
			engineStep(engineTrack, music.TimePosition, input.calm, nil, nil)
		end
	end

	-- the pattern slot's frame (RigSession's resolve step): on the engine of the music readInput read, at its place
	-- (EclipseLasers.locate), cleared with no music, engine or beat; the bus's slotHeads with it
	local function resolve()
		if CoordVenue == nil or coord == nil then
			return
		end
		local music, track = engineMusic, engineTrack
		local laserEngine, map, at = nil, nil, nil
		if engine ~= nil and music ~= nil and track ~= nil then
			laserEngine, map, at = EclipseLasers.locate(engine, track, music.TimePosition)
		end
		if laserEngine == nil or map == nil or at == nil then
			CoordVenue.resolve(coord, nil, nil, nil, 0, input.calm)
		else
			CoordVenue.resolve(coord, track, laserEngine, map, at, input.calm)
		end
		CoordVenue.slotHeads(coord, bus)
	end

	-- the cones, through ClubRig's hook (a ClubRig without it never reads them)
	local function heads(frameInput: RigSession.Input)
		cones(mode == ClubRave.DRIVE.OWN, playing, frameInput.track)
	end

	local function step(frame: Frame?, frameInput: RigSession.Input, dt: number)
		local pos = frameInput.pos
		RaveRigRoom.step(room, ctx, ctx.cache :: Cache, scene, pos, dt, frameInput.track, frameInput.calm, frame)
		hazeFrame.songTime, hazeFrame.jumped = pos, frameInput.jumped
		hazeFrame.swell = if hazeSwell ~= nil then HazeSwell.level(hazeSwell, frameInput.track, pos) else 0
		hazeFrame.calm, hazeFrame.accent = ctx.level == ClubRave.NORMAL, ctx.state.accent ~= nil
		if frame ~= nil then
			VenueStep.haze(frame, hazeFrame)
		end
		hazeStep(mode, newDrop)
		local roomShow = if frame ~= nil then frame.roomShow else nil
		engineStep(frameInput.track, pos, frameInput.calm, roomShow, if frame ~= nil then frame.accent else nil)
		lampsStep()
	end

	local function render()
		local c, r, params = ctx.cache :: Cache, ctx.rig :: Model, ctx.params :: ClubRave.Params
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
	scope:add(function()
		if lifeConn ~= nil then
			lifeConn:Disconnect()
			lifeConn = nil
		end
		if engine ~= nil then
			EclipseLasers.rest(engine)
		end
		local c = ctx.cache
		if c ~= nil then
			ClubAir.clear(c.script, ClubMusic.houseOf(c.script))
		end
	end)

	return {
		comfort = coneBus.comfort,
		input = readInput,
		resolve = resolve,
		rest = function()
			resting()
			engineIdle()
			local music, show = engineMusic, coneBus.show
			if CoordVenue ~= nil and coord ~= nil and music ~= nil then
				-- the slot's frame reaches the rig with no session frame too (REDUCE MOTION, a cue that rests it); the
				-- heads only once the cones are handed back (the room's turn holds them on the bus)
				lampsStep()
				if not bus.active then
					local dark = engineOff or ctx.lease == ClubRave.LEASE.OFF
					local fill = if show ~= nil then show.fill else nil
					CoordVenue.restHeads(coord, bus, fill, engineTrack, music.TimePosition, input.calm, dark)
				end
			end
		end,
		heads = heads,
		step = step,
		render = render,
		release = release,
	}
end

-- the rig's sight with ClubRig's Dormant as a veto (the header's "Out of sight"); the sight is asked first each frame, so its
-- gate keeps measuring while ClubRig sleeps
local function sightOf(deps: Deps): RigSession.Sight?
	local sight = deps.sight
	if sight == nil then
		return nil
	end
	local rig = deps.rig
	return function(dt: number): boolean
		local seen = sight(dt)
		return seen and rig:GetAttribute(BuildNames.Rig.Dormant) ~= true
	end
end

function RigClub.start(deps: Deps, onAir: ClubMusic.OnAir?): Session
	return RigSession.start({
		venueId = deps.venueId,
		venue = deps.venue,
		bus = deps.bus,
		show = deps.show,
		coverage = RigFamilies.Club,
		sight = sightOf(deps),
		warn = deps.warn,
	}, function(parts: RigSession.Parts): RigSession.Drive
		return driveOf(deps, parts, onAir)
	end)
end

return table.freeze(RigClub)
