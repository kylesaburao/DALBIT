--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): the names the rave's pure modules share, every level, section, accent, look,
-- shape and attribute key the rave reads or compares, in one frozen table. ClubRave re-exports each under the same
-- name (ClubRave.NORMAL, ClubRave.LASER_LOOKS, ...). LIST_SEP is ClubNames.ListSep, re-exported; LEASE and
-- LEASES hold ClubNames.Cue's Off and Strobe.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveNames. Mirror of studio/club/client/RaveNames.luau in the project
-- folder.
local ClubNames = require("./ClubNames")

local RaveNames = {}

-- a set of names
export type Set = { [string]: boolean }

RaveNames.NORMAL, RaveNames.CLUB, RaveNames.RAVE, RaveNames.EVENT = "Normal", "Club", "Rave", "Event"
-- ClubRig's default cue: the rave runs under it only (the staff's other cues stay ClubRig's)
RaveNames.MUSIC = "Music"
-- the prefix of the rave's attributes on ReplicatedStorage.ClubLife (Kit.ClubLife's publishing loop)
RaveNames.PREFIX = "Rave_"
-- between a level and a value's name in a level's attribute (Rave_<Level>_<Name>, RaveCone_<Level>_<Name>)
RaveNames.LEVEL_SEP = "_"
-- between the entries of a published list (Hard, Looks, ClubAccents, AccentFixtures, ClubFixtures, MomentShapes)
RaveNames.LIST_SEP = ClubNames.ListSep
-- the values every level carries (Kit.ClubLife.Rave.Levels) and the shared ones (Kit.ClubLife.Rave)
RaveNames.LEVEL_KEYS = table.freeze({
	"LaserWidth",
	"LaserT",
	"LaserBrightness",
	"SweepScale",
	"SweepBeats",
	"TiltBeats",
	"PulseBeats",
	"LowFireBeats",
	"DropFanBeats",
	"FlashEvery",
	"FlashBeats",
	"RampDoublings",
	"FlashBoost",
	"Looks",
	"Density",
	"SpeedSteps",
	"Cap",
	"LitFloor",
	"LowShare",
	"LookBars",
	"Accent",
	"DropAccent",
	"DropPhrases",
	"AccentFixtures",
})
RaveNames.SHARED_KEYS = table.freeze({
	"Hard",
	"Own",
	"Yield",
	"Flash",
	"OwnLoop",
	"OwnAll",
	"ColorSteps",
	"PhraseBeats",
	"RampBeats",
	"HookWait",
	"OnsetSlowest",
	"NominalBeat",
	"BarBeats",
	"GroupMin",
	"GroupMax",
	"GroupSpacing",
	"LooksAtOnce",
	"PeakAllBeats",
	"RedLight",
	"RedLens",
	"AccentAttr",
	"AccentLensAttr",
	"ClubAccents",
	"ClubFixtures",
	"PeakRedBeats",
	"DropMinBeats",
	"AccentLit",
	"ClubLaserColor",
	"ClubLaserTone",
})
-- the room's accents (one at a time, with white), the Club lasers' colours, and the fixtures that take the accent
RaveNames.VIOLET, RaveNames.RED = "Violet", "Red"
RaveNames.ACCENTS = table.freeze({ [RaveNames.VIOLET] = true, [RaveNames.RED] = true } :: Set)
RaveNames.CLUB_LASER = table.freeze({ Accent = true, White = true, Blue = true } :: Set)
RaveNames.FIXTURES = table.freeze({ Wash = true, Lasers = true, Halo = true } :: Set)
-- the cones' flash cap modes (Kit.ClubLife.Rave.Cones.CapMode, ClubRave.coneGrid): on the whole rig, or on each cone
RaveNames.CAP_RIG, RaveNames.CAP_CONE = "Rig", "Cone"
RaveNames.CAP_MODES = table.freeze({ [RaveNames.CAP_RIG] = true, [RaveNames.CAP_CONE] = true } :: Set)
-- the cones' special moments' shapes (Kit.ClubLife.Rave.Cones.MomentShapes, ClubRave.momentAim)
RaveNames.CIRCLE, RaveNames.FAN, RaveNames.EIGHT = "circle", "fan", "eight"
RaveNames.MOMENT_SHAPES =
	table.freeze({ [RaveNames.CIRCLE] = true, [RaveNames.FAN] = true, [RaveNames.EIGHT] = true } :: Set)
-- the lasers' looks. Each unit's beams move in groups (runs of GroupMin..GroupMax beams, a new split each look): a
-- group's beams share their on and off, angle and motion, GroupSpacing apart round the group's angle, and each group
-- has its own phase, sweep period (SweepBeats halved or doubled up to SpeedSteps times) and direction. The second unit
-- mirrors the first. A look holds LookBars bars; LooksAtOnce looks run at once, the groups taking them in turn:
--   cross      lit, swinging wide, so the two units' beams cross between them
--   fan        lit, each group opening out from the aim to its place in the fan and closing again
--   alternate  the groups lit a beat each in turn, each sweeping its own way
--   scan       about half the groups swinging, the rest lit and holding still at their place
--   stabs      on each beat about Density of the groups fire together and fall over PulseBeats
--   chase      one group lit at a time, a beat each, across the fan
-- Every start, stop and stab falls on a beat and every turn on a beat or half-beat; at most Cap of a unit's beams are
-- lit at once (the groups the beat ranks first), all of them only through PeakAllBeats of a peak drop.
-- The cones take their looks from the same names (each its own way, ClubRave.cones), so they can pass over the lasers'.
RaveNames.LOOK = table.freeze({
	CROSS = "cross",
	FAN = "fan",
	ALTERNATE = "alternate",
	SCAN = "scan",
	STABS = "stabs",
	CHASE = "chase",
})
RaveNames.LASER_LOOKS = table.freeze({
	[RaveNames.LOOK.CROSS] = true,
	[RaveNames.LOOK.FAN] = true,
	[RaveNames.LOOK.ALTERNATE] = true,
	[RaveNames.LOOK.SCAN] = true,
	[RaveNames.LOOK.STABS] = true,
	[RaveNames.LOOK.CHASE] = true,
} :: Set)
-- the cones' values (Kit.ClubLife.Rave.Cones, published as RaveCone_<Name> and RaveCone_<Level>_<Name>); Enabled is
-- read apart (whether RaveRig drives the cones; off when unpublished)
RaveNames.CONE_PREFIX = "RaveCone_"
RaveNames.CONE_ENABLED = "Enabled"
RaveNames.CONE_SHARED = table.freeze({
	"Mirror",
	"GroupMin",
	"GroupMax",
	"BreakPeak",
	"SwellPeak",
	"Aim",
	"Shaft",
	"Glow",
	"Open",
	"Air",
	"Down",
	"HitBeats",
	"GapBeats",
	"Seed",
	"CapMode",
	"VipJoin",
	"CalmSpeed",
	"ChaseSteps",
	"SlamBeats",
	"RampCurve",
	"DjAccentBeats",
	"DjBrightness",
	"MomentPhrases",
	"MomentEaseBeats",
	"MomentEventChance",
	"MomentShapes",
	"MomentRing",
	"MomentChain",
	"MomentBase",
	"MomentPulse",
	"MomentPanSpeed",
	"MomentTiltSpeed",
	"MomentAccel",
	"MomentBlackBeats",
	"MomentSpeed",
	"MomentForce",
})
RaveNames.CONE_LEVEL = table.freeze({
	"Looks",
	"LookBars",
	"Step",
	"Decay",
	"Peak",
	"Density",
	"Cap",
	"SweepBeats",
	"SnapBeats",
	"Speed",
	"Fill",
	"Kick",
	"ChaseKick",
	"PulseBeats",
	"DjFloor",
	"MomentPace",
})
-- the sections: a drop (from a drop or burst until the next break), a break (from a break until the build), a build
-- (the ramp into a mapped drop) and main (no map information)
RaveNames.DROP, RaveNames.BREAK, RaveNames.BUILD, RaveNames.MAIN = "drop", "break", "build", "main"
-- a cue's kind in a track's cue map: the keys of ClubCues.KINDS, which owns them (it publishes them as a set only)
RaveNames.CUE = table.freeze({ DROP = "drop", BREAK = "break", BUILD = "build", BURST = "burst" })
-- how RaveRig writes, given what ClubRig answered (ClubRave.drive)
RaveNames.DRIVE = table.freeze({ NONE = "none", WAIT = "wait", OWN = "own", OVER = "over" })
-- the show families' switches, by their field names in Kit.ClubLife.Show (brief 41): while any is on, a staff cue in
-- LEASES runs as a scoped override over the rave (RaveLevel.lease). A family adds its switch's name here
RaveNames.SHOW_SWITCHES = table.freeze({ "Heads" })
-- the rig cues (ClubRig's Cue values, ClubNames.Cue) that run as leases with a show switch on, Off and Strobe
-- (RaveLevel's header says what each does); Hold and Scan have no writer, so they keep Normal
RaveNames.LEASE = table.freeze({ OFF = ClubNames.Cue.Off, STROBE = ClubNames.Cue.Strobe })
RaveNames.LEASES = table.freeze({ [RaveNames.LEASE.OFF] = true, [RaveNames.LEASE.STROBE] = true } :: Set)

return table.freeze(RaveNames)
