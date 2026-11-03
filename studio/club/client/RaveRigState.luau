--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): RaveRig's frame state, the one record RaveRig and its parts (RaveRigBeat,
-- RaveRigCones, RaveRigLasers, RaveRigLoop, RaveRigHaze, RaveRigDj) share. RaveRig makes it once at start and hands
-- it to each part; nothing else holds it.
--   RaveRigState.new() -> State -- a fresh record: no rig, no ClubLife, Normal, every section as at a track's start
-- State: each field and its one writer.
--   rig, cache            the club's Rig as it streams in and its RigCache (RaveRig: take, refreshRig)
--   life, params, halo    ReplicatedStorage.ClubLife, the rave's values (ClubRave.params) and the loop's
--                         (HaloShow.params) read from its attributes (RaveRig: refreshLife)
--   clock                 seconds of frames since start (RaveRig: onRender)
--   level                 the rave's level this frame, ClubRave's NORMAL, CLUB, RAVE or EVENT (RaveRig: ask)
--   lease                 the staff cue run as a scoped override this frame (ClubRave.lease: ClubRave.LEASE's OFF or
--                         STROBE), or nil (RaveRig: ask)
--   state                 ClubRave's State for the frame, filled in place by ClubRave's functions: frame and unison
--                         through RaveRig, cones and moment through RaveRigCones, lasers through RaveRigLasers
--   sec, lsec             the section now and the lasers' (on the half-beat grid) (RaveRigBeat: sections)
--   accentLight, accentLens
--                         the accents' colours for lights and lenses: violet ClubRig's, red Kit's (RaveRig: accents)
--   ownedLoop             the loop is this script's to write (RaveRig: write, handBack)
--   ownedLasers, overLasers
--                         the lasers are this script's, and written after a ClubRig without the hook ("over")
--                         (RaveRig: write, handBack)
--   forced                a special moment the player's MomentForce attribute starts (RaveRigBeat: moment)
--   momentAge, momentShape
--                         the beats into the special moment now (negative in its lead) and its shape; nil with none
--                         (RaveRigBeat: moment)
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveRigState. Mirror of studio/club/client/RaveRigState.luau in the
-- project folder.
local ClubRave = require("./ClubRave")
local HaloShow = require("./HaloShow")
local RigCache = require("./RigCache")

export type State = {
	rig: Model?,
	cache: RigCache.Cache?,
	life: Instance?,
	params: ClubRave.Params?,
	halo: HaloShow.Params?,
	clock: number,
	level: string,
	lease: string?,
	state: ClubRave.State,
	sec: ClubRave.Section,
	lsec: ClubRave.Section,
	accentLight: { [string]: Color3 },
	accentLens: { [string]: Color3 },
	ownedLoop: boolean,
	ownedLasers: boolean,
	overLasers: boolean,
	forced: ClubRave.Moment?,
	momentAge: number?,
	momentShape: string?,
}

local RaveRigState = {}

function RaveRigState.new(): State
	return {
		rig = nil,
		cache = nil,
		life = nil,
		params = nil,
		halo = nil,
		clock = 0,
		level = ClubRave.NORMAL,
		lease = nil,
		state = {},
		sec = ClubRave.newSection(),
		lsec = ClubRave.newSection(),
		accentLight = {},
		accentLens = {},
		ownedLoop = false,
		ownedLasers = false,
		overLasers = false,
		forced = nil,
		momentAge = nil,
		momentShape = nil,
	}
end

return table.freeze(RaveRigState)
