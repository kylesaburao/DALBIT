--!strict
-- The drive of RigSession for a rig with no ClubRig script (brief 42 answers 143 and 144: the Seoul stadium's), on each
-- client: its start and its hooks; RigStadiumSetup holds what the start builds, with the values, plan and fixture contract
-- in its header. RaveRig's runner starts it for such a rig, in place of RigClub; RigSession owns the frame's order, the room
-- writers and the session's lifetime. There is no ClubRig handshake: the venue's show
-- session alone drives the rig, rendered by StadiumRig, and the session is the venue bus's one writer: the heads' BASELINE
-- levels (VenueHeadLevels) and the room's strobe, wash, LED and VIP fields (RoomBus, the writer path ECLIPSE's session runs
-- too). The strips read the bus's led, the session's colours its wash and the bars' strobe lights its strobe; nothing on
-- the stadium reads its vip.
--   RigStadium.start(deps, onAir?) -> RigSession.Session
--     deps.rig      the rig model (tagged VenueNames.Tag.Rig; its fixture models stream in with it)
--     deps.venueId  the rig's venue id (a Kit.ShowVenues key); deps.venue its entry
--     deps.show     the venue's show session (RaveRigVenue.start's handle: its manifest, session, stepper and comfort)
--     deps.bus      the venue's bus (RaveBuses.of its id), the one RaveRigVenue's heads' BASELINE light reads: this
--                   session alone writes its head levels and whites and its room fields (no ClubRig reads it, so it
--                   stays inactive)
--     deps.track    the music player's attribute naming the playing Kit.Sound.Assets key (SoundNames.Attr.Track)
--     deps.sight    the rig's sight (RigSight.of over Kit.ClientGate.Stadium, the stadium rig's bounding box), or nil:
--                   RigSession hands the session back while it is false (release, below) and runs no frame until it is
--                   true again, the music's moved position taken as a seek (VenueStep.jumped)
--     deps.warn     Roblox's warn
--     onAir         the rig's music source composer (nil: the house source alone). The music is a Source, a reader
--                   giving the playing AudioPlayer and its Kit.Sound.Assets key (nil, nil with no music). The house
--                   source is the zone's placed music player (RigStadiumSetup.musicOf) and its deps.track attribute (a
--                   key only when a string). onAir(house, prepare) gives the source the session reads, once at start:
--                   house to fall back on, and prepare(key) the venue session's VenueShow prepare of a track key
--                   ahead of a switch to it, under the comfort record's values as they stand (true once prepared).
--                   RigSession has no prepare; the session never calls it itself, so house playback prepares lazily
--     A session that runs warns once at its start of any family the stadium doesn't turn into light (RigFamilies.check
--     over RigFamilies.Stadium).
--     The session is the venue's VenueShows entry while it runs (RigSession's). Each RenderStepped frame, in RigSession's
--     order (input the source's music and the comfort's values and forced scene; rest the no music below; heads the
--     BASELINE levels; step the energy and the bus's level; render everything after the room writers): the
--     comfort record (deps.show.comfort) takes the local player's reduce motion (Kit.House.ReduceMotion) and the
--     venue's rate for it (Comfort.flashRate of Show.Flash); the frame's input is set (VenueStep.begin: the source's key, its player's TimePosition and
--     TimeLength, whether it jumped by VenueStep.jumped at the venue's Rave.NominalBeat, the venue having no beat
--     clock, and the forced scene: the rig model's attribute named the venue's Show.ForceScene, for a Play check, set
--     locally on a client and read every frame, EclipseShow.sceneId of it, a value naming no scene warned once and playing
--     the plan, cleared the plan); the heads' BASELINE levels go on the bus (VenueHeadLevels.write: the track, its
--     TimePosition, the last session frame's energy as the swell, the player's reduce motion as calm, the venue's own event: VenueEvent,
--     and the music's PlaybackSpeed, which scales the heads' song-time flash cap); the session
--     steps once (VenueStep.frame); the bus's room fields take the frame (RoomBus.write, over the venue's Show.Families with
--     the families RigFamilies.Stadium lists absent off (RigFamilies.present), its Show.Arch and deps.show.fixtures, at
--     Normal under the player's reduce motion, else the heads' level, Club with none); the session's colours take the frame's accent, that wash and whether the
--     level's lasers take the accent (VenueColours.frame, VenueHeadLevels.lasersTakeAccent; true with no levels) and the
--     frame's hits (VenueColours.engineHits: a lit engine beam in a flash and the room's strobe strength; none under a
--     staff cue), and
--     StadiumRig renders the frame in them, the heads at the level's FlashBoost on a flash (VenueHeadLevels.flashBoost), in a special moment's aims (StadiumMoments, over VenueHeadLevels.state; a staff cue wins) and under the Beams' cap on the ring heads (VenueBeams.headCap, stepped on VenueHeadLevels.beat); with the venue's pattern slot (deps.show.coord, CoordVenue; brief 85) and no special moment, or over one through its lead and a stage the heads lead (CoordVenue.overMoment: RISER's black beat and BURST's hit; the moment's from the next stage), the slot's heads' levels and aims in the moment's place, each head in its role's lasers' colour (CoordVenue.heads' colourOf over VenueColours.laser, StadiumRig.intentColours, with no staff cue) and lit as drawn, with no ring-head cap and no flash boost (StadiumRig.slotHeads, brief 85 item 27), its landing brightness (StadiumRig.landingBase) and its attributes on the rig model (CoordVenue.mark), and its lamps (CoordVenueLamps.stadiumFrame over its bound ids: with no staff cue's lit, the Led and LedBars layers' levels on the strips and bars in place of the ring patterns, each run and bar tinted by its own role (CoordVenueLamps.ledTints); the Strobes layer's fires, else the LedBars layer's, on the bars' strobes (CoordVenueLamps.barStrobes, StadiumStrobes.writeLamps); the Wash layer's levels and colours on the washes); then the LED strips and bars, and the washes and cabinets (below); then the
--     rig model's Swell (ClubNames.Signal.Swell, as ClubRig's: the DANCE disc's breath reads it): the frame's energy
--     as a level (VenueLevel.step) over Kit.Detail.HALO_SWELL_TAU. With no music
--     player the rig rests dark, its head levels and room fields cleared, its Swell unset and the strips, bars, reveals, washes
--     and cabinets as built (from dusk the stadium wall's runs breathe, below), warned once. A venue with no published rave values keeps its heads' BASELINE dark (RigStadiumSetup).
--     The venue's Beams are read once at start (VenueBeams.of, a bad value warned once). A plan that is missing or has no
--     floor warns once and draws no cones. The cones, the haze and StadiumRig's lasers' stops share the venue's plan, found
--     once at start (the lasers in its terms through the venue's frame: the site's, Kit.Site, at the plan's Root.z, a
--     VenueFrame.Place), the stops with the sky's BowlRoof: either missing warns once and the casts run with no limit. Each frame
--     before the render VenueHeadLevels.level picks the lasers' look at Rave and Event (RigStadiumSetup's values), and
--     the laser engine gives the lasers' frame in every phase (StadiumLasers.step over the room's laserHost, SeoulRoom's:
--     the playing track, its TimePosition, the player's reduce motion, the room's laser gate and the staff's laser
--     force from the cues); a room with no laserHost warns once at start and its lasers stay dark.
--     The bowl's haze (StadiumHaze) starts with the rig. Each frame it eases toward the session frame's energy
--     (StadiumHaze.write after VenueColours.frame, so its colour is this frame's wash), swelling into each drop up to the
--     thick haze (HazeSwell.level of the track at its TimePosition, over deps.show's tracks, Kit.LaserEngine.Sections and
--     Kit.HazeSwell), and with no music toward thin (energy and swell nil) in its own colour.
--     The stadium's CO2 jets, fog and confetti (StadiumBlasts) start with the rig too, each frame's after VenueColours.frame
--     (StadiumBlasts.frame) and with no music StadiumBlasts.idle; an entry with no Blasts warns once and runs none.
--     The staff's LIGHTS cues (StadiumLightsCues; LASER SWEEP and the LASERS row are laser engine forces) step each frame after
--     VenueStep.frame, on top of it: the session still steps and the haze, blasts and wash still run. A dark cue holds the
--     heads, cones and lasers dark (StadiumRig.render's over), the strips and bars at dark, the bars' strobe lights off and
--     the washes and cabinets as built, and the DJ front lights dark (StadiumDjLights.frame); a strips cue shows them full or dark in place of the bus's levels and the wall's
--     pattern; a held cue (STROBE BURST) leaves the heads, cones, lasers, washes and cabinets as they stand, so the strips'
--     pattern, which the bars' strobe lights share, is the only flash in the stadium, with no recompile of the room; its
--     on-edges pass each strip's and each bar's own limiter (below). With no music the cue is cleared, and the session's stop stops it.
--     The LED bars' strobe lights (StadiumStrobes over deps.show.fixtures' bars; no bars warned, none bound): each frame after
--     the strips, on the bus's strobe, or a staff cue's lit in its place (StadiumStrobes.lit). With the venue's
--     Show.Families.Strobes on, the stadium's own flashes (StadiumStrobes.own): through a drop's first Kit.Detail.DROP_TIME
--     seconds (VenueHeadLevels.dropping) under any bus strobe, unlike ECLIPSE's ClubRigLook where a room row's strobe overrides
--     a drop's, and with the bus's strobe nil on the level's beat flashes (VenueHeadLevels.flashBoost at Rave and Event), each
--     Kit.ClubLife.Show.Flash.OnSeconds seconds, under the 1 / Show.Flash.MaxRate gap (20 a second, 0.05 s). Every on-edge
--     of a bar's light, the room's, a cue's or its own, passes the bar's own limiter (brief 55 items 6, 7 and 23).
--     Off with no music.
--     The flash limit is per lamp: the session holds one FlashGuard.emitters state, and each bar's strobe light, each LED
--     strip (its wall key, the ring runs' patterns asking the same key for a ring run's wall), and each head (VenueHeadLevels)
--     flashes at most once in each 1 / Show.Flash.MaxRate seconds on its own (FlashGuard.emitter at the venue's MaxRate).
--     The strips and ring runs ask on the session's clock (the render frames' seconds), the heads on the song time at a
--     rate scaled by the music's PlaybackSpeed (VenueHeadLevels.write), the bars on the strobes' clock. Under reduce
--     motion nothing reaches them: no grid, no bus strobe, no strip source.
--     The LED strips and bars (RigStadiumSetup): each frame StadiumStrips.write: the bus's led levels, the colours' stripTint, the music's TimePosition, steady under reduce
--     motion (there at time 0, the level bars' pattern, whose every 1-row panel holds LedPeak), the ring runs' patterns
--     (StadiumLedPatterns.frame on the track's energy step at its TimePosition, StadiumLedSeams.stepAt, and the hit below;
--     only with the bus's led nil or flat over the ring runs (StadiumLedPatterns.roomWins: the runs' means within
--     FlatSpread, as a path field paints every run alike, decided at each bar's first frame and held for the bar; the
--     runs then show the patterns and the walls, bars and reveals the bus's levels), no
--     reduce motion and no staff cue's lit, else
--     StadiumLedPatterns.idle; none with no step, the runs keeping the wall's own pattern), and the level: the frame's
--     energy over its running peak for the track, eased over Kit.Detail.LED_SMOOTH (VenueLevel.step), lifted on each hit
--     (VenueLevel.hit: each accepted strobe where there's a room row, each beat of the heads' grid on BASELINE, eased off
--     over Kit.Detail.LED_SMOOTH; VenueLevel.strips: each strip's own, through its limiter, the ring runs' walls left to
--     their patterns while those show; StadiumStrips.write). A staff cue's lit shows on the strips when its on-edge passes
--     the strips' limiters (VenueLevel.flash); under reduce motion its steady lit shows as it is. The washes and cabinets keep
--     the level unlifted. The colour: each panel tints toward frame.accent's colour (the rig's
--     accents, as the heads' and lasers') in the venue's Rave.ColorSteps, on BASELINE and under reduce motion too, and shows
--     Kit.LightColorLed on a hit (VenueColours.stripTint), the built colour with no room.
--     The stadium wall's runs (RigStadiumSetup.stadiumRunsOf: the fork lines and the wall's lines) keep their built Tower
--     white in every frame (StadiumStrips' white, brief 56 item 53). Between shows they breathe (item 57; item 69 names the
--     show): from dusk (RigStadiumSetup.duskOf) with no show (the venue's event off, VenueEvent.on, or no music, so with an
--     event on but no music they breathe too, item 69) and no staff cue, StadiumStrips.breathe holds them at StadiumStrips.breathLevel of Kit.StadiumBreath on the shared clock
--     (workspace.DistributedGameTime, so every client breathes together), at Kit.StadiumBreath.Low under reduce motion;
--     otherwise StadiumStrips.endBreath gives them back to the show (by day, as built with no music)
--     The five rings' ripple (StadiumRings over RigStadiumSetup.ringsOf; RingRipple's maths): each frame before the render the
--     rings' drops step on the track and its TimePosition, whatever the cue and all 0 under reduce motion, and StadiumRig carries
--     them (StadiumRig.carry). Never on the session's energy or the heads' levels, so every client's drop is one function of
--     the song position. StadiumRig.rest puts the rings back as built with no music and at release.
--     The drum washes, haze cabinets and sensor and monitor lenses (RigStadiumSetup): each frame after the strips, on the session's colours' wash, that
--     level, calm the reduce motion; StadiumFixtures.dark with no music and under a dark cue.
--     The DJ front lights on the platform's counters (StadiumDjLights), on the heads' levels, on the scope, by the stage on
--     the venue's Configuration (VenueAt.namedConfig), its plan's stands and its Djs.IdleFront; each frame after the cues
--     step they take the dark cue, and with no music it clears.
--     The glowsticks' wash: each frame after VenueColours.frame the colours' wash goes on the venue's Configuration
--     (VenueStickWash, for StickColor), held with no music, cleared at stop.
--     With no show session (deps.show nil: the venue's heads off or its manifest missing) it warns and runs nothing
--     (RigSession.idle)
--   RigSession.stop(session) stops it: its connections off, the cones and the haze destroyed (its Scope cleaned:
--     StadiumRig.close, StadiumHaze.stop, StadiumStrips' watches), the rig back as built (StadiumRig.rest,
--     StadiumStrips.rest, StadiumStrobes.rest, StadiumFixtures.rest), its Swell unset and the bus's head levels and room fields cleared
-- State: each session's own; the module holds none. Nothing it sets replicates. ModuleScript at
-- ReplicatedStorage.DalbitClub.RigStadium. Mirror of studio/club/client/RigStadium.luau.
-- Test: python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render_session.luau (its header has the sources).
local Players = game:GetService("Players")

local ClubNames = require("./ClubNames")
local ClubRave = require("./ClubRave")
local EclipseShow = require("./EclipseShow")
local RaveRigVenue = require("./RaveRigVenue")
local RoomBus = require("./RoomBus")
local RigFamilies = require("./RigFamilies")
local RigSession = require("./RigSession")
local RigStadiumSetup = require("./RigStadiumSetup")
local RigWatch = require("./RigWatch")
local SeoulRoom = require("./SeoulRoom")
local StadiumLightsCues = require("./StadiumLightsCues")
local StadiumMoments = require("./StadiumMoments")
local StadiumBlasts = require("./StadiumBlasts")
local StadiumDjLights = require("./StadiumDjLights")
local StadiumFixtures = require("./StadiumFixtures")
local StadiumHaze = require("./StadiumHaze")
local StadiumLedPatterns = require("./StadiumLedPatterns")
local StadiumLedSeams = require("./StadiumLedSeams")
local HazeSwell = require("./HazeSwell")
local StadiumLasers = require("./StadiumLasers")
local StadiumRig = require("./StadiumRig")
local StadiumRings = require("./StadiumRings")
local StadiumStrips = require("./StadiumStrips")
local StadiumStrobes = require("./StadiumStrobes")
local VenueBeams = require("./VenueBeams")
local VenueColours = require("./VenueColours")
local VenueEvent = require("./VenueEvent")
local VenueHeadLevels = require("./VenueHeadLevels")
local VenueAt = require("./VenueAt")
local VenueStickWash = require("./VenueStickWash")
local VenueLevel = require("./VenueLevel")
local VenueShow = require("./VenueShow")
local VenueStep = require("./VenueStep")
local VenueFrame = require("./VenueFrame")
local ClubWarn = require("./ClubWarn")
local ShowTypes = require("./Show/ShowTypes")
local LaserNames = require("./Show/Laser/LaserNames")
local Comfort = require("./Show/Comfort")
local FlashGuard = require("./Show/FlashGuard")
local Kit = require("../DalbitShared/Kit")
-- the pattern slot's glue (brief 85), loaded only with Kit.ShowCoord.Pattern.Enabled on (its lamps' rules,
-- CoordVenueLamps, load either way: the renderers read them)
local CoordVenue = if Kit.ShowCoord.Pattern.Enabled then require("./CoordVenue") else nil
-- the pattern slot's lamps (brief 85): its renderers' rules, used only while the venue has a pattern slot
local CoordVenueLamps = require("./CoordVenueLamps")
type CoordHandle = typeof(require("./CoordVenue").NoHandle)
local BuildingFrame = require("../DalbitShared/BuildingFrame")
local Scope = require("../DalbitShared/Scope")

local MODULE = RigStadiumSetup.MODULE
local SWELL = ClubNames.Signal.Swell
-- the song time the strips stand at under reduce motion: the level bars' pattern, every 1-row panel full
local STILL_TIME = 0
-- the strips' share of their tint while there is a room: all of it
local TINT_FULL = 1
-- the strobe strength with no room or under a staff cue: no flash
local NO_FLASH = 0

type Session = RigSession.Session
-- the session's clock, which render advances
type Clock = { t: number }
type Frame = VenueShow.Frame
type Input = RigSession.Input
export type Venue = RigSession.Venue
export type Deps = RigStadiumSetup.Deps
-- the rig's music: the playing AudioPlayer and its Kit.Sound.Assets key (the header's Source)
export type Source = () -> (AudioPlayer?, string?)
-- the source composer (the header's onAir): the house source and the venue session's prepare of a key
export type OnAir = (house: Source, prepare: (trackKey: string) -> boolean) -> Source

local RigStadium = {}

-- the room's fields off the bus, the strips and bars as built and the strobe lights off
local function roomOff(roomBus: RoomBus.Handle, strips: StadiumStrips.Strips?, strobes: StadiumStrobes.Strobes?)
	RoomBus.off(roomBus)
	if strips ~= nil then
		StadiumStrips.rest(strips)
	end
	if strobes ~= nil then
		StadiumStrobes.rest(strobes)
	end
end

-- the strips and bars this frame, from the bus's levels, the ring runs' patterns (ring) on the runs they cover; lit (a
-- staff cue's, nil: none) holds them full or dark, with no levels or pattern
local function stripsWrite(
	strips: StadiumStrips.Strips?,
	levels: { [string]: { number } }?,
	frame: VenueShow.Frame,
	colours: VenueColours.Colours,
	pos: number,
	calm: boolean,
	level: number,
	lit: boolean?,
	hits: { [string]: number }?,
	ring: { [string]: { number } }?,
	lampTints: { [string]: { string } }?
)
	if strips == nil then
		return
	end
	local share = if frame.room ~= nil then TINT_FULL else nil
	local tint = VenueColours.stripTint(colours, frame.accent)
	if lit ~= nil then
		StadiumStrips.write(strips, nil, share, tint, STILL_TIME, lit, 0)
	else
		local t = if calm then STILL_TIME else pos
		StadiumStrips.write(strips, levels, share, tint, t, calm, level, hits, ring, lampTints)
	end
end

-- the ring runs' patterns this frame, nil where the room's levels differ run to run (roomLed, not flat: the decision
-- StadiumLedPatterns.roomWins holds for each bar), reduce motion or a staff cue's lit show instead (shown false), or the
-- track has no energy step: the patterns idle then. A flat room row leaves the runs to the patterns, read before the
-- strips' hits lift the room's levels. hit is the strips' unlimited source (VenueLevel.hit): each run's own limit is the
-- one on its flash
local function ringLevels(
	ringLeds: RigStadiumSetup.RingLeds?,
	roomLed: { [string]: { number } }?,
	track: string?,
	pos: number,
	shown: boolean,
	dt: number,
	hit: number?
): { [string]: { number } }?
	if ringLeds == nil then
		return nil
	end
	local patterns = ringLeds.patterns
	local now = if shown then StadiumLedSeams.stepAt(ringLeds.steps, track, pos) else nil
	if StadiumLedPatterns.roomWins(patterns, roomLed, track, now) or now == nil then
		StadiumLedPatterns.idle(patterns, dt)
		return nil
	end
	return StadiumLedPatterns.frame(patterns, now, dt, if hit ~= nil then hit else 0)
end

-- the level the room's fields are written at: Normal under reduce motion, where the heads' levels give none, else the
-- heads' level, Club with none
local function busLevelOf(levels: VenueHeadLevels.Levels?, calm: boolean): string
	if calm then
		return ClubRave.NORMAL
	end
	local level = if levels ~= nil then VenueHeadLevels.level(levels) else nil
	return if level ~= nil then level else ClubRave.CLUB
end

-- this frame's own flash wish of the strobe lights (StadiumStrobes.own): switched the venue's Strobes switch, strobe the
-- bus's field (a level's beat flash stands only where it is nil, a drop's under any)
local function ownFlash(
	strobes: StadiumStrobes.Strobes,
	levels: VenueHeadLevels.Levels?,
	switched: boolean,
	strobe: boolean?,
	dt: number
): boolean
	local wanted = switched
		and levels ~= nil
		and (
			VenueHeadLevels.dropping(levels, Kit.Detail.DROP_TIME)
			or (strobe == nil and VenueHeadLevels.flashBoost(levels, true, false) ~= nil)
		)
	return StadiumStrobes.own(strobes, wanted, dt)
end

-- whether a staff cue's lit (nil: none) shows on the strips this frame, shown last frame's: while it stands and they are
-- dark they ask the strips' limiters each frame (VenueLevel.flash at t), so a refused flash starts on the first frame the
-- gap allows, and they stay lit while it stands; under reduce motion its steady lit shows as it is
local function cueStrips(hit: VenueLevel.Hit, shown: boolean, lit: boolean?, calm: boolean, t: number): boolean
	if lit ~= true then
		return false
	elseif calm or shown then
		return true
	end
	return VenueLevel.flash(hit, t)
end

-- the between-show breath's inputs: the walls that breathe, whether it is dusk and whether no show is on
type BreathDeps = { keys: { [string]: boolean }, dusk: () -> boolean, noShow: () -> boolean }

-- the breath this frame: idle true with no music; calm the player's reduce motion; cued a staff cue standing
local function breatheFrame(
	strips: StadiumStrips.Strips?,
	breath: BreathDeps?,
	idle: boolean,
	calm: boolean,
	cued: boolean
)
	if strips == nil or breath == nil then
		return
	end
	if not cued and breath.dusk() and (idle or breath.noShow()) then
		local B = Kit.StadiumBreath
		local level = if calm then B.Low else StadiumStrips.breathLevel(workspace.DistributedGameTime, B)
		StadiumStrips.breathe(strips, breath.keys, level)
	elseif StadiumStrips.breathing(strips) then
		StadiumStrips.endBreath(strips)
	end
end

-- the pattern slot's lamps this frame (CoordVenueLamps.stadiumFrame over the slot's frame, its track's colour pair and
-- its bound ids), after the lasers resolved the frame; nil with no slot or no pattern
local function lampsOf(
	coord: CoordHandle,
	st: CoordVenueLamps.Stadium?
): (CoordVenueLamps.Lamps?, CoordVenueLamps.StadiumIndex?)
	if coord == nil or st == nil then
		return nil, nil
	end
	local bound, laserEngine = coord.bound, coord.engine
	return CoordVenueLamps.stadiumFrame(
		st,
		coord.frame,
		if laserEngine ~= nil then laserEngine.colourPair else nil,
		if bound ~= nil then bound.ids else nil
	)
end

-- the strips' and bars' levels under the slot's Led and LedBars layers (CoordVenueLamps.ledLevels over the bus's, each
-- fire through its strip's limiter, ask), nil while neither plays
local function lampLevels(
	st: CoordVenueLamps.Stadium?,
	lamps: CoordVenueLamps.Lamps?,
	index: CoordVenueLamps.StadiumIndex?,
	led: { [string]: { number } }?,
	ask: (wall: string) -> boolean
): { [string]: { number } }?
	if st == nil or lamps == nil or index == nil then
		return nil
	end
	return CoordVenueLamps.ledLevels(st.writer, lamps, index, led, st.walls, st.bars, ask)
end

-- what the start built, for the hooks
type Built = {
	rig: StadiumRig.Rig,
	source: Source,
	levels: VenueHeadLevels.Levels?,
	haze: StadiumHaze.Handle?,
	hazeSwell: HazeSwell.Host,
	roomBus: RoomBus.Handle,
	colours: VenueColours.Colours,
	blasts: StadiumBlasts.Handle?,
	strips: StadiumStrips.Strips?,
	strobes: StadiumStrobes.Strobes?,
	fixtures: StadiumFixtures.Fixtures?,
	-- the pattern slot's lamps' context (nil with the slot off, no slot or no plan)
	lamps: CoordVenueLamps.Stadium?,
	cues: StadiumLightsCues.Handle?,
	djLights: StadiumDjLights.Handle?,
	sticks: VenueStickWash.Publisher,
	moments: StadiumMoments.Moments?,
	lasers: StadiumLasers.Lasers?,
	rings: StadiumRings.Rings?,
	ringLeds: RigStadiumSetup.RingLeds?,
	comfort: ShowTypes.ComfortPolicy,
	-- the session's flash limiter state, and its clock (the frames' seconds) the strips' and ring runs' flashes share
	emitters: FlashGuard.EmitterState,
	clock: Clock,
	stripKeys: { [string]: string },
	event: VenueEvent.Event,
	breath: BreathDeps?,
}

-- the hooks over the parts the start built
local function driveOf(deps: Deps, built: Built): RigSession.Drive
	local player = Players.LocalPlayer
	local venue = deps.venue
	local rig, levels, haze, roomBus = built.rig, built.levels, built.haze, built.roomBus
	local colours, blasts, strips, strobes = built.colours, built.blasts, built.strips, built.strobes
	local fixtures, cues, moments, lasers = built.fixtures, built.cues, built.moments, built.lasers
	local djLights, rings = built.djLights, built.rings
	-- the venue's pattern slot (brief 85; nil: off)
	local coord = if deps.show ~= nil then deps.show.coord else nil
	local stadiumLamps = built.lamps
	local lastPos: number? = nil
	-- the last session frame's energy: the heads' swell
	local energy = 0
	local lit, warned = false, false
	local ledLevel = VenueLevel.new()
	local swell = VenueLevel.new()
	local maxRate = venue.Show.Flash.MaxRate
	local emitters, clock = built.emitters, built.clock
	local ledHit = VenueLevel.newHit(built.stripKeys, function(key: string, t: number): boolean
		return FlashGuard.emitter(emitters, key, t, maxRate)
	end)
	-- a pattern fire on a strip's wall through that strip's limiter (the strips' keys, at the venue's rate)
	local function stripAsk(wall: string): boolean
		local key = built.stripKeys[wall]
		return key ~= nil and FlashGuard.emitter(emitters, key, clock.t, maxRate)
	end
	-- whether a staff cue's lit shows on the strips: its on-edge through the strips' limiters
	local cueShown = false
	local warnOnce = ClubWarn.new(MODULE, deps.warn)
	local event = built.event
	-- this frame's player and its PlaybackSpeed, which readInput sets for heads and render: with a frame on, they stand
	-- all frame
	local playing: AudioPlayer? = nil
	local speed = 1
	-- the frame's record for RigSession, reused every frame; the stadium has no leases and writes its room fields every frame
	local input: Input = {
		track = nil,
		pos = 0,
		length = nil,
		jumped = false,
		forced = nil,
		calm = false,
		flashMaxRate = venue.Show.Flash.MaxRate,
		level = ClubRave.CLUB,
		lease = nil,
		writesBus = true,
	}

	-- the slot's attributes on the rig cleared (its frame cleared first)
	local function unmark()
		if CoordVenue ~= nil and coord ~= nil then
			CoordVenue.resolve(coord, nil, nil, nil, 0, input.calm)
			CoordVenue.mark(coord, deps.rig)
		end
	end

	-- no music: the rig rests dark, its haze easing toward thin and its blasts idle
	local function rest(dt: number)
		if lit then
			lit = false
			unmark()
			StadiumRig.rest(rig)
			VenueHeadLevels.clear(deps.bus)
			roomOff(roomBus, strips, strobes)
			VenueLevel.clear(ledLevel)
			VenueLevel.clearHit(ledHit)
			cueShown = false
			VenueLevel.clear(swell)
			deps.rig:SetAttribute(SWELL, nil)
			if fixtures ~= nil then
				StadiumFixtures.dark(fixtures)
			end
			if cues ~= nil then
				StadiumLightsCues.clear(cues)
			end
		end
		if djLights ~= nil then
			StadiumDjLights.frame(djLights, false)
		end
		breatheFrame(
			strips,
			built.breath,
			true,
			player ~= nil and player:GetAttribute(Kit.House.ReduceMotion) == true,
			false
		)
		if not warned then
			warned = true
			deps.warn(
				MODULE .. " (" .. deps.venueId .. "): no music player for zone " .. venue.Zone .. "; the rig rests dark"
			)
		end
		lastPos = nil
		if haze ~= nil then
			StadiumHaze.write(haze, nil, dt, nil, nil)
		end
		if blasts ~= nil then
			StadiumBlasts.idle(blasts)
		end
	end

	local function readInput(dt: number): Input?
		local m, key = built.source()
		if m == nil then
			playing = nil
			return nil
		end
		local pos = m.TimePosition
		speed = m.PlaybackSpeed
		local jumped = VenueStep.jumped(pos, lastPos, dt, speed, venue.Rave.NominalBeat)
		lastPos = pos
		local asked = deps.rig:GetAttribute(venue.Show.ForceScene)
		local forced: ShowTypes.SceneId? = EclipseShow.sceneId(asked)
		if asked ~= nil and forced == nil then
			warnOnce("the rig's forced scene names no scene; it plays the plan", tostring(asked))
		end
		playing = m
		input.track = key
		input.pos, input.length, input.jumped, input.forced = pos, m.TimeLength, jumped, forced
		input.calm = player ~= nil and player:GetAttribute(Kit.House.ReduceMotion) == true
		input.flashMaxRate = Comfort.flashRate(venue.Show.Flash, input.calm)
		return input
	end

	local function heads(frameInput: Input)
		if levels ~= nil then
			VenueHeadLevels.write(
				levels,
				deps.bus,
				frameInput.track,
				frameInput.pos,
				energy,
				frameInput.calm,
				VenueEvent.on(event),
				speed
			)
		end
	end

	-- a show session always runs here, so the frame is always one
	local function step(frame: Frame?, frameInput: Input)
		energy = (frame :: Frame).energy
		frameInput.level = busLevelOf(levels, frameInput.calm)
	end

	-- a head's colour for its slot role (CoordVenue.heads' colourOf): the lasers' colour of the role in the track's pair
	-- (VenueColours.laser), the heads' one colour (VenueColours.head) with no pair
	local function headColour(role: string): ShowTypes.Vec3
		local laserEngine = if coord ~= nil then coord.engine else nil
		local pair = if laserEngine ~= nil then laserEngine.colourPair else nil
		return if pair ~= nil
			then VenueColours.laser(colours, role :: LaserNames.Colour, pair)
			else VenueColours.head(colours)
	end

	-- everything after the room writers, on the bus they wrote
	local function render(maybe: Frame?, frameInput: Input, dt: number)
		local frame = maybe :: Frame
		local track, pos, calm = frameInput.track, frameInput.pos, frameInput.calm
		clock.t += dt
		if rings ~= nil then
			StadiumRings.step(rings, track, pos, calm, dt)
		end
		local takes = if levels ~= nil then VenueHeadLevels.lasersTakeAccent(levels) else true
		VenueColours.frame(colours, frame.accent, deps.bus.wash, takes)
		VenueStickWash.write(built.sticks, colours.wash)
		if haze ~= nil then
			StadiumHaze.write(haze, energy, dt, colours.wash, HazeSwell.level(built.hazeSwell, track, pos))
		end
		if blasts ~= nil then
			StadiumBlasts.frame(blasts, playing :: AudioPlayer, track, calm, dt, frame.puffs)
		end
		local over = if cues ~= nil then StadiumLightsCues.step(cues, track, pos, calm) else nil
		if djLights ~= nil then
			StadiumDjLights.frame(djLights, over ~= nil and over.dark)
		end
		local room = frame.room
		local engine = if lasers ~= nil then StadiumLasers.step(lasers, track, pos, calm, frame.roomShow, cues) else nil
		if over ~= nil then
			VenueColours.engineHits(colours, false, NO_FLASH)
		else
			VenueColours.engineHits(colours, StadiumLasers.flash(engine), if room ~= nil then room.strobe else NO_FLASH)
		end
		StadiumRig.look(rig, if levels ~= nil then VenueHeadLevels.level(levels) else nil)
		local boost = if levels ~= nil
			then VenueHeadLevels.flashBoost(levels, frame.row == nil, colours.headHit)
			else nil
		local moment = if moments ~= nil and levels ~= nil
			then StadiumMoments.write(moments, VenueHeadLevels.state(levels), frame)
			else nil
		local beat = if levels ~= nil then VenueHeadLevels.beat(levels) else nil
		local look = if moment ~= nil and moments ~= nil then moments.look else nil
		local slotHeads = false
		if CoordVenue ~= nil and coord ~= nil then
			-- the pattern slot: its heads (levels, aims and colour roles in the lasers' colours) where no special moment
			-- runs, and over one through its lead and a stage the heads lead (CoordVenue.overMoment: RISER's black beat,
			-- BURST's hit), with no moment look; its landing light's brightness and the rig's attributes
			local state = if moment ~= nil and levels ~= nil then VenueHeadLevels.state(levels) else nil
			local holds = moment == nil
				or (state ~= nil and CoordVenue.overMoment(coord, state.momentOn == true, state.momentAge or 0))
			local own = if holds then CoordVenue.heads(coord, frame.heads, frame.headCount, headColour) else nil
			if own ~= nil then
				moment, look, slotHeads = own, nil, true
			end
			StadiumRig.landingBase(rig, CoordVenue.landing(coord))
			CoordVenue.mark(coord, deps.rig)
		end
		StadiumRig.intentColours(rig, slotHeads and over == nil)
		StadiumRig.slotHeads(rig, slotHeads and over == nil)
		local lamps, lampIndex = lampsOf(coord, stadiumLamps)
		StadiumRig.render(rig, frame, colours, dt, over, boost, moment, engine, beat, look)
		local level = VenueLevel.step(ledLevel, track, energy, dt, Kit.Detail.LED_SMOOTH)
		local source = VenueLevel.hit(ledHit, frame.row ~= nil, colours.stripHit, beat, dt, Kit.Detail.LED_SMOOTH)
		local cueLit = if over ~= nil then over.lit else nil
		local ring = ringLevels(built.ringLeds, deps.bus.led, track, pos, not calm and cueLit == nil, dt, source)
		local hits = VenueLevel.strips(ledHit, clock.t, ring, cueLit == nil)
		cueShown = cueStrips(ledHit, cueShown, cueLit, calm, clock.t)
		local stripsLit = if cueLit == true then cueShown else cueLit
		breatheFrame(strips, built.breath, false, calm, over ~= nil)
		local led, lampTints = deps.bus.led, nil
		local lampLed = if cueLit == nil then lampLevels(stadiumLamps, lamps, lampIndex, led, stripAsk) else nil
		if stadiumLamps ~= nil and lampIndex ~= nil and lampLed ~= nil then
			-- the slot's levels as they are (no ring pattern and no drop hit lifts them), each run and bar in its own tint
			led, ring, hits = lampLed, nil, nil
			lampTints = CoordVenueLamps.ledTints(
				stadiumLamps.writer,
				lamps,
				lampIndex,
				stadiumLamps.walls,
				stadiumLamps.bars,
				VenueColours.HitTint
			)
		end
		stripsWrite(strips, led, frame, colours, pos, calm, level, stripsLit, hits, ring, lampTints)
		if strobes ~= nil then
			local strobe = deps.bus.strobe
			local own = ownFlash(strobes, levels, venue.Show.Families.Strobes == true, strobe, dt)
			local layer, barIndex = nil, nil
			if (over == nil or over.lit == nil) and lampIndex ~= nil then
				layer, barIndex = CoordVenueLamps.barStrobes(lamps, lampIndex)
			end
			if layer ~= nil and barIndex ~= nil then
				StadiumStrobes.writeLamps(strobes, layer, barIndex, calm)
			else
				StadiumStrobes.write(
					strobes,
					StadiumStrobes.lit(strobe, over, calm, own),
					StadiumStrobes.held(strobe, over)
				)
			end
		end
		if fixtures ~= nil then
			if over ~= nil and over.dark then
				StadiumFixtures.dark(fixtures)
			elseif over == nil or over.hold ~= true then
				local washes = if lampIndex ~= nil then lampIndex.washes else nil
				StadiumFixtures.write(fixtures, frame, colours.wash, level, calm, lamps, washes)
			end
		end
		deps.rig:SetAttribute(SWELL, VenueLevel.step(swell, track, energy, dt, Kit.Detail.HALO_SWELL_TAU))
		lit = true
	end

	-- the pattern slot's frame, once a frame before the frame or the rest (RigSession's resolve): on the track's engine
	-- at the music's place (StadiumLasers.locate), cleared with no music, engine or beat
	local function resolve(_dt: number)
		if CoordVenue == nil or coord == nil then
			return
		end
		local engine, map, beat = nil, nil, nil
		if playing ~= nil and lasers ~= nil then
			engine, map, beat = StadiumLasers.locate(lasers, input.track, input.pos)
		end
		if engine == nil or map == nil or beat == nil then
			CoordVenue.resolve(coord, nil, nil, nil, 0, input.calm)
		else
			CoordVenue.resolve(coord, input.track, engine, map, beat, input.calm)
		end
	end

	local function release()
		if haze ~= nil then
			StadiumHaze.sleep(haze)
		end
		if djLights ~= nil then
			StadiumDjLights.sleep(djLights)
		end
		unmark()
		StadiumRig.rest(rig)
		VenueHeadLevels.clear(deps.bus)
		roomOff(roomBus, strips, strobes)
		if fixtures ~= nil then
			StadiumFixtures.rest(fixtures)
		end
		deps.rig:SetAttribute(SWELL, nil)
		VenueStickWash.clear(built.sticks)
	end

	return {
		comfort = built.comfort,
		input = readInput,
		resolve = resolve,
		rest = rest,
		heads = heads,
		step = step,
		render = render,
		release = release,
	}
end

-- the laser engine's frames (StadiumLasers) over the room's LaserHost; nil, warned, with no room or host or with the
-- venue's Show.Families.Lasers off
local function lasersOf(deps: Deps, show: RaveRigVenue.Handle): StadiumLasers.Lasers?
	if deps.venue.Show.Families.Lasers ~= true then
		deps.warn(MODULE .. " (" .. deps.venueId .. "): the venue's Show.Families.Lasers is off; its lasers stay dark")
		return nil
	end
	local room = show.room
	local host = if room ~= nil then room.laserHost else nil
	if host == nil then
		deps.warn(MODULE .. " (" .. deps.venueId .. "): the venue's room has no laser engine; its lasers stay dark")
		return nil
	end
	local coord = show.coord
	return StadiumLasers.new(
		host,
		show.tracks,
		deps.warn,
		if CoordVenue ~= nil and coord ~= nil then CoordVenue.lasersFor(coord) else nil
	)
end

-- the venue's Djs.IdleFront: its DJ front lights' share at the set the stage isn't at (nil: none)
local function djIdleOf(venueId: string): number?
	local entry = Kit.ShowVenues[venueId]
	local djs = if entry ~= nil then entry.Djs else nil
	return if djs ~= nil then djs.IdleFront else nil
end

-- the house source: the zone's placed player (music) and its deps.track attribute, a key only when a string
local function houseOf(music: () -> AudioPlayer?, track: string): Source
	return function(): (AudioPlayer?, string?)
		local m = music()
		if m == nil then
			return nil, nil
		end
		local value = m:GetAttribute(track)
		return m, if type(value) == "string" then value else nil
	end
end

-- the source the session reads: the house source, through onAir when given, with the venue session's prepare
local function sourceOf(deps: Deps, show: RaveRigVenue.Handle, scope: Scope.Scope, onAir: OnAir?): Source
	local house = houseOf(RigStadiumSetup.musicOf(scope, deps.venue.Zone), deps.track)
	if onAir == nil then
		return house
	end
	return onAir(house, function(trackKey: string): boolean
		return show.session.prepare(trackKey, nil, show.comfort)
	end)
end

-- builds the session's parts over its scope and room writers, and the drive over them
local function build(deps: Deps, show: RaveRigVenue.Handle, parts: RigSession.Parts, onAir: OnAir?): RigSession.Drive
	local scope = parts.scope
	local beams = VenueBeams.of(deps.venue, ClubWarn.new(MODULE, deps.warn))
	local plan, missing = RigStadiumSetup.planOf(deps.venue)
	local floorY = RigStadiumSetup.floorOf(plan)
	if floorY == nil and VenueBeams.hasCones(beams) then
		local reason = if missing ~= nil then missing else "the venue's plan has no floor"
		deps.warn(MODULE .. " (" .. deps.venueId .. "): " .. reason .. "; the venue draws no cones")
	end
	local heads, lasers, cones = RigStadiumSetup.values(deps.venue, beams, floorY)
	if plan == nil then
		local reason = if missing ~= nil then missing else "no plan"
		deps.warn(MODULE .. " (" .. deps.venueId .. "): " .. reason .. "; the lasers cast with no limit")
	end
	local rigPlan: StadiumRig.Plan? = if plan ~= nil then plan :: StadiumRig.Plan else nil
	local rig = StadiumRig.new(deps.rig, {
		manifest = show.manifest,
		heads = heads,
		lasers = lasers,
		cones = cones,
		headCap = VenueBeams.headCap(beams),
		plan = rigPlan,
		place = if rigPlan ~= nil
			then VenueFrame.place(BuildingFrame, VenueFrame.raised(Kit.Site, rigPlan.Root.z))
			else nil,
		bowlRoof = RigStadiumSetup.bowlRoofOf(deps),
		bodies = RigStadiumSetup.bodiesOf(deps.venue),
		warn = deps.warn,
	})
	scope:add(function()
		StadiumRig.close(rig)
	end)
	StadiumRig.watch(rig, scope)
	local haze = RigStadiumSetup.hazeOf(deps, plan, missing)
	if haze ~= nil then
		scope:add(function()
			StadiumHaze.stop(haze)
		end)
	end
	local source = sourceOf(deps, show, scope, onAir)
	local emitters = FlashGuard.emitters()
	local clock: Clock = { t = 0 }
	local levels = RigStadiumSetup.levelsOf(deps, show, beams, emitters)
	local djLights = StadiumDjLights.start(deps.rig, levels, deps.bus, scope, deps.venueId, deps.warn, {
		plan = if plan ~= nil then plan :: StadiumDjLights.Plan else nil,
		config = VenueAt.namedConfig(deps.venue),
		idle = djIdleOf(deps.venueId),
	})
	local colours = VenueColours.new(RigStadiumSetup.paletteOf(), deps.bus.ROLE, deps.warn)
	local blasts = StadiumBlasts.start({
		venueId = deps.venueId,
		entry = deps.venue,
		plan = plan,
		missing = missing,
		session = show.session,
		colours = colours,
		warn = deps.warn,
	})
	if blasts ~= nil then
		scope:add(function()
			StadiumBlasts.stop(blasts)
		end)
	end
	local watch = RigWatch.new(deps.rig, scope)
	local keys = if plan ~= nil then SeoulRoom.keys(plan :: SeoulRoom.PlanInput) else nil
	local stadiumRuns = RigStadiumSetup.stadiumRunsOf(plan)
	local strips = RigStadiumSetup.stripsOf(deps, show, scope, watch, keys, stadiumRuns)
	local event = VenueEvent.new(deps.venueId)
	local dusk = if strips ~= nil and stadiumRuns ~= nil then RigStadiumSetup.duskOf(deps) else nil
	local strobes = RigStadiumSetup.strobesOf(deps, show, watch, emitters)
	local fixtures = RigStadiumSetup.fixturesOf(deps, watch, keys, beams.washRange)
	local rings = RigStadiumSetup.ringsOf(deps, plan, floorY, watch, scope)
	if rings ~= nil then
		StadiumRig.carry(rig, rings.carry)
	end
	local cues = StadiumLightsCues.start({
		venueId = deps.venueId,
		entry = deps.venue,
		warn = deps.warn,
	})
	if cues ~= nil then
		scope:add(function()
			StadiumLightsCues.stop(cues)
		end)
	end
	return driveOf(deps, {
		rig = rig,
		source = source,
		levels = levels,
		haze = haze,
		roomBus = parts.roomBus,
		colours = colours,
		blasts = blasts,
		strips = strips,
		strobes = strobes,
		fixtures = fixtures,
		lamps = if show.coord ~= nil and plan ~= nil
			then CoordVenueLamps.stadium(plan :: SeoulRoom.PlanInput, show.fixtures)
			else nil,
		cues = cues,
		djLights = djLights,
		sticks = VenueStickWash.new(VenueAt.namedConfig(deps.venue), deps.warn),
		moments = if levels ~= nil
			then StadiumMoments.new(show.manifest, levels.deps.params.cones, beams, deps.warn)
			else nil,
		lasers = lasersOf(deps, show),
		rings = rings,
		ringLeds = RigStadiumSetup.ringLedsOf(deps, show, plan, strips, emitters, function(): number
			return clock.t
		end),
		comfort = show.comfort,
		emitters = emitters,
		clock = clock,
		stripKeys = RigStadiumSetup.stripKeysOf(show),
		event = event,
		breath = if stadiumRuns ~= nil and dusk ~= nil
			then {
				keys = stadiumRuns,
				dusk = dusk,
				-- brief 56 item 69: between shows is while the venue's event is off
				noShow = function(): boolean
					return not VenueEvent.on(event)
				end,
			}
			else nil,
		hazeSwell = HazeSwell.new(
			show.tracks,
			Kit.LaserEngine.Sections,
			Kit.HazeSwell,
			ClubWarn.new(MODULE .. " (" .. deps.venueId .. ")", deps.warn)
		),
	})
end

function RigStadium.start(deps: Deps, onAir: OnAir?): Session
	local show = deps.show
	if show == nil then
		deps.warn(MODULE .. " (" .. deps.venueId .. "): the venue runs no show session; its rig stays as built")
		return RigSession.idle()
	end
	return RigSession.start({
		venueId = deps.venueId,
		venue = deps.venue,
		bus = deps.bus,
		show = show,
		coverage = RigFamilies.Stadium,
		sight = deps.sight,
		warn = deps.warn,
	}, function(parts: RigSession.Parts): RigSession.Drive
		return build(deps, show, parts, onAir)
	end)
end

return table.freeze(RigStadium)
