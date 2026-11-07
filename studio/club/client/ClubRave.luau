--!strict
-- ECLIPSE's rave (brief 18 item 21, README "ECLIPSE rave"): the pure half of the rave lighting, plain numbers, strings and
-- tables, so ReplicatedStorage.DalbitClub.RaveRig drives the rig from it on each client and the offline tests
-- (studio/club/tests/rave.luau) drive it frame by frame. This module is the facade: it re-exports, under these names,
-- the small modules beside it that own each part (each one's header is the contract for its part).
--   names (RaveNames): NORMAL, CLUB, RAVE, EVENT, MUSIC, PREFIX, LEVEL_KEYS, SHARED_KEYS, VIOLET, RED, ACCENTS,
--     CLUB_LASER, FIXTURES, CAP_RIG, CAP_CONE, CAP_MODES, CIRCLE, FAN, EIGHT, MOMENT_SHAPES, LOOK, LASER_LOOKS,
--     CONE_PREFIX, CONE_SHARED, CONE_LEVEL, DROP, BREAK, BUILD, MAIN, CUE, DRIVE, SHOW_SWITCHES, LEASE, LEASES
--   ClubRave.bus (RaveBus)      -- the cones' values this frame, from RaveRig to ClubRig's hook on the same client
--   ClubRave.params(attrs)      -- (RaveParams) the rave's values from ReplicatedStorage.ClubLife's attributes
--                               -- (Kit.ClubLife.Rave, published as Rave_<Name> and Rave_<Level>_<Name>), or nil until
--                               -- every one is there
--   ClubRave.hardSet(list)      -- (RaveParams) the hard tracks' keys (a comma-joined list) as a set
--   ClubRave.showOn(show, switches)
--                               -- (RaveLevel) whether any show family switch (RaveNames.SHOW_SWITCHES) is on
--   ClubRave.level(track, hard, event, cue, calm, forced, shows)
--                               -- (RaveLevel) Normal, Club, Rave or Event: Normal with reduce motion on or under a cue
--                               -- other than Music that is not a lease, Event while the event mode is on, Rave for a
--                               -- hard track or while forced (the staff's LASER SWEEP), else Club
--   ClubRave.lease(cue, calm, shows)
--                               -- (RaveLevel) the staff cue run as a scoped override (Off or Strobe with a show switch
--                               -- on, reduce motion off), or nil
--   ClubRave.scope(level, P, lease)
--                               -- (RaveLevel) what RaveRig asks ClubRig for at a level: nothing at Normal, the loop
--                               -- alone at Club or under the Off lease (P.OwnLoop), the loop and the lasers with the
--                               -- beat flashes at Rave and Event (P.OwnAll)
--   ClubRave.drive(scope, answer, asked, hookWait, P)
--                               -- (RaveLevel) how to write, given what ClubRig answered: "none", "wait", "own" or
--                               -- "over" (ClubRave.DRIVE)
--   ClubRave.anchor(cues)       -- (RaveClock) the beat grid's anchor: the first drop's time, or 0 (the track's start)
--   ClubRave.tempoBeat(bpm, maxRate)
--                               -- (RaveClock) the grid's beat length, in seconds: a beat at bpm, counted half time
--                               -- (and again) while it would come more than maxRate times a second
--   ClubRave.newOnsets(beatLen), ClubRave.onset(c, now, slowest, fastest), ClubRave.onsetBeats(c, now),
--   ClubRave.reanchor(c, now)   -- (RaveClock) the fallback clock on ClubRig's Beat onsets (a track with no tempo)
-- Every beat the rave counts comes at most Kit.Detail.FLASH_CALM_RATE (the floor, not the flash cap) a second, so the loop's and the lasers'
-- once-a-beat flashes and pumps keep under it at any tempo: a faster track is counted half time.
--   ClubRave.newSection(), ClubRave.section(sec, cues, pos, beatLen, rampBeats)
--                               -- (RaveSection) where pos stands in a track's cue map (fills sec)
--   ClubRave.detected(sec, now, dropAt, bursting, beatLen)
--                               -- (RaveSection) the same from ClubRig's loudness detector (a track with no map)
--   ClubRave.frame(s, P, level, b, beatLen, sec, swell, base, phraseBase)
--                               -- (RaveFrame) this frame's state (fills s): the clock, the section, the level's values
--   ClubRave.hash(a, b), ClubRave.partition(g, n, key, gmin, gmax, draw)
--                               -- (RaveShared) the hash every client draws the same from; splits a unit's n beams into
--                               -- runs of gmin..gmax beams (fills g.start, g.size), returns how many
--   ClubRave.lasers(s, P, n)    -- (RaveLasers) this frame's lasers (fills s's beam arrays for a unit of n beams)
--   ClubRave.beam(s, i, k, n)   -- (RaveLasers) laser unit i's beam k of n in state s: how lit (0..1), its yaw, its tilt
--                               -- and whether it takes the accent (else white)
--   ClubRave.laserLooks(s, P)   -- (RaveLasers) the lasers' looks now (a set)
--   ClubRave.coneLook(s, P)     -- (RaveCones) the cones' look now (never a laser look) and its look period
--   ClubRave.coneGrid(CL, C, beatLen, fastest)
--                               -- (RaveCones) the cones' flash grid: its step in beats, and the steps between a
--                               -- group's flashes
--   ClubRave.conePeak(s, P, CL) -- (RaveCones) the cones' flash peak now (the level's Peak by the track's energy)
--   ClubRave.cones(s, P, n, fastest)
--                               -- (RaveCones) this frame's cones (fills s's cone arrays for n places)
--   ClubRave.dj(s, P), ClubRave.cone(s, P, across)
--                               -- (RaveDj) the DJ front light (its level and accent) and the level it follows
--   ClubRave.moments(cues, event, C, span), ClubRave.momentAt(list, pos)
--                               -- (RaveMoments) the cones' special moments in a cue map and the one at pos
--   ClubRave.momentLead(C), ClubRave.momentFactor(ring, heads), ClubRave.momentLap(C, CL, beatLen, factor)
--                               -- (RaveMoments) the beats a moment's heads move in black before its drop; how much
--                               -- faster than the lap the circle turns the fastest-turning beam; its lap in beats
--   ClubRave.moment(s, P, n, age, shape, fastest, factor), ClubRave.momentAim(C, shape, age, a, lap, sx, sz)
--                               -- (RaveMoments) a moment's state this frame and a head's aim in it
--   ClubRave.slew(err, vel, maxRate, accel, dt)
--                               -- (RaveMoments) one frame of a head axis's motion in a moment (ClubRig's hook)
--   ClubRave.hazeField(x0, z0, x1, z1, pit, cell, spread, skip)
--                               -- (RaveHaze) the silhouette haze's field over the club's plan (brief 18 item 50)
-- The lasers and the cones share the grouping (partition, each its own group sizes), the look schedule (one look list
-- in turn a look period), the density cap and the look names; the room runs LooksAtOnce laser looks and one cone look.
-- The room's accent (s.accent, Violet or Red, and s.allRed) is decided in ClubRave.frame, the one source RaveRig,
-- ClubRig's wash (through RaveRig's rig attributes) and HaloShow's loop all follow.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRave. Mirror of studio/club/client/ClubRave.luau in the project folder.
local RaveNames = require("./RaveNames")
local RaveBus = require("./RaveBus")
local RaveParams = require("./RaveParams")
local RaveLevel = require("./RaveLevel")
local RaveClock = require("./RaveClock")
local RaveSection = require("./RaveSection")
local RaveFrame = require("./RaveFrame")
local RaveShared = require("./RaveShared")
local RaveLasers = require("./RaveLasers")
local RaveCones = require("./RaveCones")
local RaveDj = require("./RaveDj")
local RaveMoments = require("./RaveMoments")
local RaveHaze = require("./RaveHaze")

export type Params = RaveParams.Params
export type Values = RaveParams.Values
export type Bus = RaveBus.Bus
export type Cue = RaveClock.Cue
export type Onsets = RaveClock.Onsets
export type Section = RaveSection.Section
export type State = RaveFrame.State
export type Groups = RaveShared.Groups
export type Moment = RaveMoments.Moment
export type Head = RaveMoments.Head

local ClubRave = {
	-- names
	NORMAL = RaveNames.NORMAL,
	CLUB = RaveNames.CLUB,
	RAVE = RaveNames.RAVE,
	EVENT = RaveNames.EVENT,
	MUSIC = RaveNames.MUSIC,
	PREFIX = RaveNames.PREFIX,
	LEVEL_KEYS = RaveNames.LEVEL_KEYS,
	SHARED_KEYS = RaveNames.SHARED_KEYS,
	VIOLET = RaveNames.VIOLET,
	RED = RaveNames.RED,
	ACCENTS = RaveNames.ACCENTS,
	CLUB_LASER = RaveNames.CLUB_LASER,
	FIXTURES = RaveNames.FIXTURES,
	CAP_RIG = RaveNames.CAP_RIG,
	CAP_CONE = RaveNames.CAP_CONE,
	CAP_MODES = RaveNames.CAP_MODES,
	CIRCLE = RaveNames.CIRCLE,
	FAN = RaveNames.FAN,
	EIGHT = RaveNames.EIGHT,
	MOMENT_SHAPES = RaveNames.MOMENT_SHAPES,
	LOOK = RaveNames.LOOK,
	LASER_LOOKS = RaveNames.LASER_LOOKS,
	CONE_PREFIX = RaveNames.CONE_PREFIX,
	CONE_SHARED = RaveNames.CONE_SHARED,
	CONE_LEVEL = RaveNames.CONE_LEVEL,
	DROP = RaveNames.DROP,
	BREAK = RaveNames.BREAK,
	BUILD = RaveNames.BUILD,
	MAIN = RaveNames.MAIN,
	CUE = RaveNames.CUE,
	DRIVE = RaveNames.DRIVE,
	SHOW_SWITCHES = RaveNames.SHOW_SWITCHES,
	LEASE = RaveNames.LEASE,
	LEASES = RaveNames.LEASES,
	-- the bus (the same table RaveRig writes and ClubRig's hook reads)
	bus = RaveBus,
	-- values, level and ownership
	params = RaveParams.params,
	hardSet = RaveParams.hardSet,
	showOn = RaveLevel.showOn,
	level = RaveLevel.level,
	lease = RaveLevel.lease,
	scope = RaveLevel.scope,
	drive = RaveLevel.drive,
	-- the clock and the sections
	tempoBeat = RaveClock.tempoBeat,
	anchor = RaveClock.anchor,
	newOnsets = RaveClock.newOnsets,
	onset = RaveClock.onset,
	onsetBeats = RaveClock.onsetBeats,
	reanchor = RaveClock.reanchor,
	newSection = RaveSection.newSection,
	section = RaveSection.section,
	detected = RaveSection.detected,
	frame = RaveFrame.frame,
	-- the lasers
	hash = RaveShared.hash,
	partition = RaveShared.partition,
	lasers = RaveLasers.lasers,
	beam = RaveLasers.beam,
	laserLooks = RaveLasers.laserLooks,
	-- the cones and the DJ front light
	coneLook = RaveCones.coneLook,
	coneGrid = RaveCones.coneGrid,
	conePeak = RaveCones.conePeak,
	cones = RaveCones.cones,
	dj = RaveDj.dj,
	cone = RaveDj.cone,
	-- the special moments
	moments = RaveMoments.moments,
	momentAt = RaveMoments.momentAt,
	momentLead = RaveMoments.momentLead,
	momentFactor = RaveMoments.momentFactor,
	momentLap = RaveMoments.momentLap,
	moment = RaveMoments.moment,
	momentAim = RaveMoments.momentAim,
	slew = RaveMoments.slew,
	-- the haze
	hazeField = RaveHaze.hazeField,
}

return table.freeze(ClubRave)
