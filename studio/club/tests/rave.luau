-- Offline tests for ECLIPSE's rave (README "ECLIPSE rave"): the pure module studio/club/client/ClubRave.luau (the
-- levels, the ownership, the beat clock, the sections, the laser patterns), the values Kit publishes for it
-- (Kit.ClubLife.Rave), and the scripts on a mock rig: ClubRig (studio/build/Build/ClubRig.client.luau, the facade over
-- its ClubRig* parts in studio/club/client, with its rave hook) and RaveRig (studio/club/client/RaveRig.client.luau, with ClubRave, HaloShow and ClubCues) run frame by frame
-- against today's ClubRig (the template: ClubRig at BASE without its hook lines), every property and attribute write
-- logged. The mock's ReplicatedStorage holds the modules ClubRig requires: DalbitClub (ClubNames, ClubRig's parts and
-- the club's) and DalbitShared.BuildNames and PlaceNames, as in the place. Run
-- from the repo root:
--     sh studio/club/tests/rave.sh
-- (it passes the sources of Plan, Kit, the ClubRigs, RaveRig and the parts in, as the luau CLI has no file IO).
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The pure tests use their own values
-- (Kit's shape, not its numbers); the mock runs use Kit's published client values with the test's own tracks, cue
-- maps and rig. The mock rig has no moving heads (their CFrame maths is not mocked): the head and strobe flashes are
-- checked on the strobes, which share them.
local ClubRave = require("../client/ClubRave")
local ClubCues = require("../client/ClubCues")
local HaloShow = require("../client/HaloShow")
local ConePlaces = require("../client/ConePlaces")
local RigCache = require("../client/RigCache")
local RaveRigNames = require("../client/RaveRigNames")
local ClubFixtures = require("../client/ClubFixtures")
local ClubLightsNames = require("../client/ClubLightsNames")
local SoundNames = require("../../sound/client/SoundNames")
local ClubNames = require("../client/ClubNames")
local RaveNames = require("../client/RaveNames")
local ClubWarn = require("../client/ClubWarn")
local InlayTiles = require("../client/InlayTiles")
local RaveShow = require("../client/RaveShow")
local RaveHeadCues = require("../client/RaveHeadCues")
local EclipseManifest = require("../client/EclipseManifest")
local EclipseRoom = require("../client/EclipseRoom")
local VenueTrack = require("../client/VenueTrack")
local PreparedTracks = require("../client/PreparedTracks")
local EclipseShow = require("../client/EclipseShow")
local EclipseShowNames = require("../client/EclipseShowNames")
local TrackData = require("../client/Show/TrackData")
local RoomTypes = require("../client/Show/RoomTypes")
local RaveRigRoom = require("../client/RaveRigRoom")
local RoomLights = require("../client/RoomLights")
local RoomNames = require("../client/Show/RoomNames")
local ShowNames = require("../client/Show/ShowNames")
local RoomHaze = require("../client/RoomHaze")
local RoomBus = require("../client/RoomBus")
local BuildNames = require("../../build/BuildNames")
local PlaceNames = require("../../build/PlaceNames")
local VenueNames = require("../client/VenueNames")
local VenueRigs = require("../client/VenueRigs")
local RaveBuses = require("../client/RaveBuses")
local StepTint = require("../client/StepTint")
local VenueShow = require("../client/VenueShow")
local VenueShows = require("../client/VenueShows")
local VenueStep = require("../client/VenueStep")
local VenueBeams = require("../client/VenueBeams")
local ShowTypes = require("../client/Show/ShowTypes")
local Scope = require("../../services/ReplicatedStorage/DalbitShared/Scope")

-- prevSrc: ClubRig at rave.sh's PREV, the hook before the bus's headDown (the headDown tests run it beside today's)
local planSrc, kitSrc, rigSrc, baseSrc, raveSrc, prevSrc = ...
assert(planSrc and kitSrc and rigSrc and baseSrc and raveSrc and prevSrc,
	"run through studio/club/tests/rave.sh (see the header)")
-- RaveRig's parts (its strict siblings, rave.sh's sources after PREV's ClubRig, in this order): each runs in the mock's
-- globals, as RaveRig does, on its first require in a world
local RAVE_PARTS = {
	"RaveRigState",
	"RaveRigBeat",
	"RaveRigCones",
	"BeamCast",
	"LaserSystem",
	"LaserAims",
	"RaveRigLoop",
	"RaveRigHaze",
	"RaveRigDj",
	"RaveRigSession",
	"RaveRigVenue",
}
-- ClubRig at rave.sh's SPLIT (the last one-file ClubRig) after them, then ClubRig's parts (its strict ClubRig* modules,
-- in this order), each run in the mock's globals on its first require, as RaveRig's
local CLUB_PARTS = {
	"ClubRigNames",
	"ClubRigBus",
	"ClubRigConfig",
	"ClubRigFixtures",
	"ClubRigState",
	"ClubRigLevels",
	"ClubRigHook",
	"ClubRigDrops",
	"ClubRigLook",
	"ClubRigHeads",
	"ClubRigHaze",
	"ClubRigPars",
	"ClubRigLed",
	"ClubRigLasers",
	"ClubRigHalo",
	"ClubRigInlay",
}
local sources = table.pack(...)
local expectedSources = 6 + #RAVE_PARTS + 1 + #CLUB_PARTS
local importsOnly = sources.n == expectedSources + 1 and sources[sources.n] == "imports-only"
assert(sources.n == expectedSources or importsOnly, "rave.sh passes RaveRig's parts, SPLIT and ClubRig's parts in order")
local IMPORT_CHECK = "adapter: real published numerics load through mock RaveRigVenue dependencies"
if importsOnly then
	print("RAVE IMPORT CALIBRATION ONLY (the complete Rave suite is not running)")
end
local partSrcs = table.move(sources, 7, 6 + #RAVE_PARTS, 1, {})
local splitSrc = sources[7 + #RAVE_PARTS]
local clubPartSrcs = table.move(sources, 8 + #RAVE_PARTS, expectedSources, 1, {})
-- ClubRig's part by name, for the pins on its source
local function clubPart(name: string): string
	return assert(clubPartSrcs[table.find(CLUB_PARTS, name) :: number], name)
end

-- ClubRig without its rave hook lines: the (begin)...(end) blocks and the lines ending "-- rave hook" or "-- stick wash".
-- The template (baseSrc) is ClubRig at BASE through this.
local function withoutHook(src: string): string
	local stripped = string.gsub(src, "\t%-%- %-%-%-%- rave hook %(begin%) %-%-%-%-\n.-\t%-%- %-%-%-%- rave hook %(end%) %-%-%-%-\n", "")
	local lines = {}
	for line in string.gmatch(stripped .. "\n", "(.-)\n") do
		if not (string.find(line, "%-%- rave hook$") or string.find(line, "%-%- stick wash$")) then
			table.insert(lines, line)
		end
	end
	return table.concat(lines, "\n")
end
baseSrc = withoutHook(baseSrc)

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	if importsOnly and name ~= IMPORT_CHECK then
		return
	end
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > 1e-9 then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

-- ---------------------------------------------------------------- the pure module, on the test's own values
local LEVEL = {
	Rave = {
		LaserWidth = 1.5, LaserT = 0.1, LaserBrightness = 1.5, SweepScale = 1.5, SweepBeats = 8, TiltBeats = 16,
		PulseBeats = 0.5, LowFireBeats = 0, DropFanBeats = 4, FlashEvery = 2, FlashBeats = 16,
		RampDoublings = 2, FlashBoost = 1.15, Looks = "cross,alternate,scan,fan,stabs,alternate,chase,scan",
		LookBars = 16, Density = 0.5, SpeedSteps = 1, Cap = 0.5, LitFloor = 0.3, LowShare = 0,
		Accent = "Red", DropAccent = "Red", DropPhrases = 1, AccentFixtures = "Wash,Lasers,Halo",
	},
	Event = {
		LaserWidth = 2, LaserT = 0.05, LaserBrightness = 2, SweepScale = 2, SweepBeats = 4, TiltBeats = 8,
		PulseBeats = 0.35, LowFireBeats = 4, DropFanBeats = 8, FlashEvery = 1, FlashBeats = 32,
		RampDoublings = 2, FlashBoost = 1.3, Looks = "cross,stabs,alternate,cross,scan,stabs,fan,cross,chase,stabs",
		LookBars = 8, Density = 0.75, SpeedSteps = 1, Cap = 0.75, LitFloor = 0.45, LowShare = 0.35,
		Accent = "Violet", DropAccent = "Red", DropPhrases = 1, AccentFixtures = "Wash,Lasers,Halo",
	},
}
local SHARED = {
	Hard = "HardA,HardB", Own = "RaveOwn", Yield = "RaveYield", Flash = "RaveFlash", OwnLoop = "Loop", OwnAll = "All",
	ColorSteps = 16, PhraseBeats = 32, RampBeats = 16,
	HookWait = 1, OnsetSlowest = 1, NominalBeat = 0.5, BarBeats = 4, GroupMin = 2, GroupMax = 4, GroupSpacing = 0.06,
	LooksAtOnce = 1, PeakAllBeats = 1, RedLight = "red", RedLens = "red", AccentAttr = "RaveAccent",
	AccentLensAttr = "RaveAccentLens", ClubAccents = "Violet,Red", ClubFixtures = "Wash", PeakRedBeats = 2, DropMinBeats = 16,
	AccentLit = 1 / 3, ClubLaserColor = "Accent", ClubLaserTone = 0.6,
}
-- the share tolerance of the lit beams' accent (Kit.ClubLife.Rave.Mix's shape)
local SHARE_TOLERANCE = 0.1
-- the cones (Kit.ClubLife.Rave.Cones' shape)
local CONES = {
	Enabled = true, Mirror = false, GroupMin = 1, GroupMax = 2, BreakPeak = 0.5, SwellPeak = 0.75, Aim = true, Shaft = 0.8, Glow = 0.12, Open = 1, Air = 0.5, Down = 0.25, HitBeats = 1, GapBeats = 1, Seed = 1009,
	CapMode = "Rig", VipJoin = true, CalmSpeed = 0.25, ChaseSteps = 4, SlamBeats = 1, RampCurve = 2, DjAccentBeats = 2,
	DjBrightness = 1, MomentPhrases = 1, MomentEaseBeats = 8, MomentEventChance = 0.25, MomentShapes = "circle,fan,eight",
	MomentRing = 1.25, MomentChain = 0.25, MomentBase = 0.25, MomentPulse = 1, MomentPanSpeed = 360,
	MomentTiltSpeed = 270, MomentAccel = 1800, MomentBlackBeats = 0.5, MomentSpeed = 3, MomentForce = "RaveMoment",
	Levels = {
		Club = { Looks = "fan,scan,stabs,chase,cross", LookBars = 8, Step = 2, Decay = 0.4, Peak = 0.6, Density = 0.35,
			Cap = 0.35, SweepBeats = 16, SnapBeats = 4, Speed = 0.5,
			Fill = 0.7, Kick = 0.25, ChaseKick = 0.4, PulseBeats = 0.5, DjFloor = 0.6, MomentPace = 0.5 },
		Rave = { Looks = "stabs,cross,alternate,scan,chase,fan", LookBars = 8, Step = 1, Decay = 0.25, Peak = 1,
			Density = 0.5, Cap = 0.5, SweepBeats = 8, SnapBeats = 2, Speed = 0.8,
			Fill = 0.45, Kick = 0.5, ChaseKick = 0.8, PulseBeats = 0.4, DjFloor = 0.5, MomentPace = 1 },
		Event = { Looks = "stabs,chase,cross,alternate,fan,scan", LookBars = 8, Step = 0.5, Decay = 0.2, Peak = 1,
			Density = 0.75, Cap = 0.75, SweepBeats = 4, SnapBeats = 1, Speed = 1,
			Fill = 0.25, Kick = 0.6, ChaseKick = 1, PulseBeats = 0.35, DjFloor = 0.4, MomentPace = 1 },
	},
}
local function attrsOf(): { [string]: any }
	local attrs = {}
	for k, v in CONES do
		if type(v) ~= "table" then
			attrs[ClubRave.CONE_PREFIX .. k] = v
		end
	end
	for level, L in CONES.Levels do
		for k, v in L do
			attrs[ClubRave.CONE_PREFIX .. level .. "_" .. k] = v
		end
	end
	for k, v in SHARED do
		attrs[ClubRave.PREFIX .. k] = v
	end
	for level, L in LEVEL do
		for k, v in L do
			attrs[ClubRave.PREFIX .. level .. "_" .. k] = v
		end
	end
	return attrs
end
local P = assert(ClubRave.params(attrsOf()))
local BPM = 120
local BEAT = 60 / BPM
local MAP = "10 drop, 30 break, 40 build, 46 drop, 60 break, 76 drop"
local CUES = ClubCues.parse(MAP)

-- the beams a laser unit has (Kit's LASER_BEAMS)
local N = 7

-- the state at pos on the tempo grid of MAP at BPM, at `level`, its lasers' section on the half-beat grid as RaveRig's
local function stateAt(pos: number, level: string?, cues: { any }?, into: { [string]: any }?): ({ [string]: any }, any)
	local c = cues or CUES
	local sec, lsec = ClubRave.newSection(), ClubRave.newSection()
	local b = (pos - ClubRave.anchor(c)) / BEAT
	ClubRave.section(sec, c, pos, BEAT, P.RampBeats)
	ClubRave.section(lsec, c, pos - (b * 2 % 1) / 2 * BEAT, BEAT, P.RampBeats)
	local s = into or {}
	ClubRave.frame(s, P, level or ClubRave.RAVE, b, BEAT, sec, 0.5, 0, 0, lsec)
	if s.L then
		ClubRave.lasers(s, P, N)
	end
	return s, sec
end

test("params: nil until every value is there, then each level's values and the hard set", function()
	local attrs = attrsOf()
	attrs[ClubRave.PREFIX .. "Event_FlashBeats"] = nil
	truthy(ClubRave.params(attrs) == nil, "params with a level value missing")
	attrs = attrsOf()
	attrs[ClubRave.PREFIX .. "HookWait"] = nil
	truthy(ClubRave.params(attrs) == nil, "params with a shared value missing")
	truthy(P.levels.Event.Cap == 0.75 and P.levels.Rave.Cap == 0.5, "level values")
	truthy(#P.levels.Rave.looks == 8 and P.levels.Rave.looks[1] == "cross", "the looks list")
	local bad = attrsOf()
	bad[ClubRave.PREFIX .. "Rave_Looks"] = "cross,spin"
	truthy(ClubRave.params(bad) == nil, "an unknown look")
	truthy(P.hard.HardA and P.hard.HardB and not P.hard.ClubA, "hard set")
end)

test("levels: club tracks Club, hard tracks Rave, the event Event; other cues and reduce motion Normal", function()
	local L = ClubRave.level
	truthy(L("ClubA", P.hard, false, nil, false) == "Club", "club track")
	truthy(L("ClubA", P.hard, false, "Music", false) == "Club", "club track, Music")
	truthy(L(nil, P.hard, false, nil, false) == "Club", "no track")
	truthy(L("ClubA", P.hard, false, nil, true) == "Normal", "reduce motion, club track")
	truthy(L("ClubA", P.hard, false, "Scan", false) == "Normal", "cue Scan, club track")
	truthy(L("HardA", P.hard, false, nil, false) == "Rave", "hard track")
	truthy(L("HardA", P.hard, true, nil, false) == "Event", "hard track, event")
	truthy(L("ClubA", P.hard, true, "Music", false) == "Event", "club track, event")
	for _, cue in { "Scan", "Strobe", "Hold", "Off" } do
		truthy(L("HardA", P.hard, true, cue, false) == "Normal", "cue " .. cue)
	end
	truthy(L("HardA", P.hard, false, nil, true) == "Normal", "reduce motion, hard track")
	truthy(L("HardA", P.hard, true, nil, true) == "Normal", "reduce motion, event")
end)

test("levels: the staff's LASER SWEEP forces Rave at least; reduce motion and other cues keep Normal", function()
	local L = ClubRave.level
	truthy(L("ClubA", P.hard, false, nil, false, true) == "Rave", "club track, sweep")
	truthy(L(nil, P.hard, false, "Music", false, true) == "Rave", "no track, sweep")
	truthy(L("ClubA", P.hard, true, nil, false, true) == "Event", "event, sweep")
	truthy(L("ClubA", P.hard, false, nil, true, true) == "Normal", "reduce motion, sweep")
	truthy(L("ClubA", P.hard, false, "Off", false, true) == "Normal", "cue Off, sweep")
	truthy(L("ClubA", P.hard, false, nil, false, false) == "Club", "no sweep")
end)

test("leases: with a show switch on, Off and Strobe keep the level as leases; Hold, Scan and reduce motion stay Normal", function()
	-- every (cue, reduce motion, show switch) on a hard track and a club track: the level, the lease and the scope
	local cues = { "none", "Music", "Off", "Strobe", "Hold", "Scan" }
	for _, track in { "HardA", "ClubA" } do
		local byTrack = if track == "HardA" then "Rave" else "Club"
		for _, name in cues do
			local cue = if name == "none" then nil else name
			for _, calm in { false, true } do
				for _, shows in { false, true } do
					local what = track .. " cue " .. name .. (if calm then " calm" else "") .. (if shows then " shows" else "")
					local leased = shows and not calm and (cue == "Off" or cue == "Strobe")
					local normal = calm or (cue ~= nil and cue ~= "Music" and not leased)
					local level = ClubRave.level(track, P.hard, false, cue, calm, false, shows)
					truthy(level == (if normal then "Normal" else byTrack), what .. ": level " .. level)
					local lease = ClubRave.lease(cue, calm, shows)
					truthy(lease == (if leased then cue else nil), what .. ": lease " .. tostring(lease))
					local scope = ClubRave.scope(level, P, lease)
					local want = if normal
						then nil
						elseif byTrack == "Club" or lease == ClubRave.LEASE.OFF then P.OwnLoop
						else P.OwnAll
					truthy(scope == want, what .. ": scope " .. tostring(scope))
				end
			end
		end
	end
	-- the event mode and the sweep keep their levels under a lease; the Off lease asks the loop alone at every level
	truthy(ClubRave.level("ClubA", P.hard, true, "Off", false, false, true) == "Event", "Off lease, event")
	truthy(ClubRave.level("ClubA", P.hard, false, "Strobe", false, true, true) == "Rave", "Strobe lease, sweep")
	truthy(ClubRave.scope("Event", P, ClubRave.LEASE.OFF) == P.OwnLoop, "Off lease at Event")
	truthy(ClubRave.scope("Event", P, ClubRave.LEASE.STROBE) == P.OwnAll, "Strobe lease at Event")
	-- the names: the leases are ClubRig's Off and Strobe
	truthy(ClubRave.LEASE.OFF == "Off" and ClubRave.LEASE.STROBE == "Strobe", "the lease names")
end)

test("leases: any show family switch on turns them on", function()
	truthy(ClubRave.showOn({ Heads = true }, { "Heads" }), "Heads on")
	truthy(not ClubRave.showOn({ Heads = false }, { "Heads" }), "Heads off")
	truthy(ClubRave.showOn({ Heads = false, Lasers = true }, { "Heads", "Lasers" }), "a second family on")
	truthy(not ClubRave.showOn({ Heads = 1 }, { "Heads" }), "a switch that is not true")
	truthy(not ClubRave.showOn({ Heads = true }, {}), "no switches")
end)

test("ownership: the scope by level; written only once ClubRig answers it; over it only for the lasers", function()
	truthy(ClubRave.scope("Normal", P) == nil, "Normal asks nothing")
	truthy(ClubRave.scope("Club", P) == "Loop", "Club asks the loop")
	truthy(ClubRave.scope("Rave", P) == "All" and ClubRave.scope("Event", P) == "All", "Rave and Event ask all")
	local D = ClubRave.drive
	truthy(D(nil, "All", 5, 1, P) == "none", "Normal")
	truthy(D("All", false, 0.5, 1, P) == "wait", "asked, no answer")
	truthy(D("All", "Loop", 0.5, 1, P) == "wait", "the old scope's answer")
	truthy(D("All", "All", 0, 1, P) == "own", "answered")
	truthy(D("Loop", "Loop", 0, 1, P) == "own", "the loop answered")
	truthy(D("All", nil, 1, 1, P) == "over", "no hook, lasers")
	truthy(D("Loop", nil, 1, 1, P) == "none", "no hook, the loop: ClubRig's show")
end)

test("phrases: 32 beats on the tempo grid from the first drop, negative before it", function()
	truthy(ClubRave.anchor(CUES) == 10, "anchor " .. ClubRave.anchor(CUES))
	truthy(ClubRave.anchor(ClubCues.parse("5 break, 8 burst")) == 0, "no drop: the track's start")
	local phrase = P.PhraseBeats * BEAT
	local s = stateAt(10)
	truthy(s.phrase == 0 and s.beat == 0 and s.beatsPerPhrase == 32, "on the first drop")
	s = stateAt(10 + phrase - 0.01)
	truthy(s.phrase == 0 and s.beat > 31.9, "end of the first phrase")
	s = stateAt(10 + phrase)
	truthy(s.phrase == 1 and s.beat < 1e-9, "the second phrase")
	s = stateAt(9.99)
	truthy(s.phrase == -1 and s.beat > 31.9, "before the first drop")
end)

test("sections: drop to break, break, the build cue's ramp landing at 1 on the drop, the default ramp", function()
	local _, sec = stateAt(20)
	truthy(sec.section == "drop" and math.abs(sec.dropAge - 20) < 1e-9, "drop section, " .. sec.dropAge .. " beats in")
	_, sec = stateAt(35)
	truthy(sec.section == "break" and math.abs(sec.breakAge - 10) < 1e-9, "break, " .. sec.breakAge .. " beats in")
	-- the build cue at 40 runs the ramp to the drop at 46
	_, sec = stateAt(39.9)
	truthy(sec.section == "break", "before the build cue: " .. sec.section)
	local last = -1
	for pos = 40, 45.99, 0.25 do
		_, sec = stateAt(pos)
		truthy(sec.section == "build", "build at " .. pos .. ": " .. sec.section)
		truthy(sec.buildProgress > last, "the ramp rises at " .. pos)
		last = sec.buildProgress
	end
	near(select(2, stateAt(40)).buildProgress, 0, "the ramp starts at 0")
	_, sec = stateAt(46 - 1e-6)
	truthy(sec.buildProgress > 0.9999, "the ramp lands at 1: " .. sec.buildProgress)
	_, sec = stateAt(46)
	truthy(sec.section == "drop" and sec.dropAge == 0, "the drop on its time")
	-- the beats to the next drop, and the build's length in beats
	_, sec = stateAt(41)
	near(sec.beatsToDrop, 10, "beats to the drop at 46")
	near(sec.buildBeats, 12, "the build cue's build: 40 to 46")
	_, sec = stateAt(78)
	truthy(sec.beatsToDrop == math.huge, "no drop ahead")
	near(sec.buildBeats, P.RampBeats, "outside a build")
	-- no build cue before 76: the ramp is RampBeats before it (68 at 120 BPM), after the break at 60
	_, sec = stateAt(67.9)
	truthy(sec.section == "break", "before the default ramp: " .. sec.section)
	_, sec = stateAt(68)
	truthy(sec.section == "build" and sec.buildProgress == 0, "the default ramp starts RampBeats ahead")
	_, sec = stateAt(72)
	near(sec.buildProgress, 0.5, "half way")
	-- a ramp never reaches back past the break before it
	_, sec = stateAt(9, nil, ClubCues.parse("8 break, 10 drop"))
	truthy(sec.section == "build" and sec.buildProgress == 0.5, "short ramp " .. sec.buildProgress)
	-- bursts: inside a drop section one starts it again; in a break it is left out, so the build into the drop runs
	local bursts = ClubCues.parse("10 drop, 20 burst, 30 break, 33 burst, 36 burst, 40 drop")
	_, sec = stateAt(21, nil, bursts)
	truthy(sec.section == "drop" and math.abs(sec.dropAge - 2) < 1e-9, "a burst in a drop: " .. sec.dropAge)
	_, sec = stateAt(33.5, nil, bursts)
	truthy(sec.section == "build", "a burst in a break: " .. sec.section)
	_, sec = stateAt(32.5, nil, bursts)
	truthy(sec.section == "build" and math.abs(sec.buildProgress - 0.5 / 8) < 1e-9, "the ramp before the bursts")
	_, sec = stateAt(31, nil, bursts)
	truthy(sec.section == "break", "the break before the ramp: " .. sec.section)
	-- the intro, with no cue passed and the drop far ahead
	_, sec = stateAt(1)
	truthy(sec.section == "main" and sec.dropAge == math.huge, "intro: " .. sec.section)
end)

test("flashes: on the drop, every FlashEvery beats through FlashBeats, none in a break", function()
	local s = stateAt(10)
	truthy(s.flashKey == 0, "on the drop")
	truthy(stateAt(10 + BEAT).flashKey == nil, "beat 1 (FlashEvery 2)")
	truthy(stateAt(10 + 2 * BEAT).flashKey == 2, "beat 2")
	truthy(stateAt(10 + 16 * BEAT).flashKey == nil, "past FlashBeats")
	truthy(stateAt(10 + 2 * BEAT, "Event").flashKey == 2 and stateAt(10 + 3 * BEAT, "Event").flashKey == 3,
		"Event: every beat")
	truthy(stateAt(30.5).flashKey == nil, "a break")
end)

test("a peak drop runs at the Event level's values through its section", function()
	local peak = { { t = 10, kind = "drop", peak = true }, { t = 30, kind = "break", peak = false } }
	local s = stateAt(12, "Rave", peak)
	truthy(s.L == P.levels.Event and s.peak, "peak drop at Rave")
	s = stateAt(31, "Rave", peak)
	truthy(s.L == P.levels.Rave, "the break after it")
	truthy(stateAt(12, "Rave").L == P.levels.Rave, "a plain drop")
end)

-- a long drop section: a drop at 10 s, a break at 400 s
local LONG = ClubCues.parse("10 drop, 400 break, 410 drop")
-- samples at dt over [from, to] at a level, each with the state's copy of what the tests read
local function sweep(level: string, from: number, to: number, dt: number, cues: { any }?, fn: (s: any, pos: number) -> ())
	local s = {}
	local pos = from
	while pos <= to do
		stateAt(pos, level, cues or LONG, s)
		fn(s, pos)
		pos += dt
	end
end

test("lasers: the second unit mirrors the first, beam for beam", function()
	for _, level in { "Rave", "Event" } do
		sweep(level, 10, 200, 0.37, nil, function(s)
			for k = 1, N do
				local g1, y1, t1 = ClubRave.beam(s, 1, N + 1 - k, N)
				local g2, y2, t2 = ClubRave.beam(s, 2, k, N)
				truthy(g1 == g2 and y1 == -y2 and t1 == t2, level .. ": beam " .. k .. " not mirrored")
			end
		end)
	end
end)

test("lasers in unison (the staff's LASER SWEEP): every beam lit, one swing and tilt for every group, in a break too", function()
	for _, level in { "Rave", "Event" } do
		for _, pos in { 12.3, 33.1, 41.7, 47.9 } do
			local s = stateAt(pos, level, nil, { unison = true })
			local G = s.groups
			local swing: number? = nil
			for k = 1, N do
				truthy(s.beamG[k] == 1, level .. " at " .. pos .. ": beam " .. k .. " dark in unison")
				near(s.beamTilt[k], s.beamTilt[1], level .. " at " .. pos .. ": tilt in unison")
			end
			for gi = 1, s.groupCount do
				local start, size = G.start[gi], G.size[gi]
				local place = 2 * (start + (size - 1) / 2 - 1) / (N - 1) - 1
				local first, last = s.beamYaw[start], s.beamYaw[start + size - 1]
				if math.abs(first) < 1 and math.abs(last) < 1 then
					local angle = first + (size - 1) / 2 * P.GroupSpacing
					local own = (angle - place / 4) * 4 / 3
					if swing == nil then
						swing = own
					else
						near(own, swing, level .. " at " .. pos .. ": group " .. gi .. "'s swing")
					end
				end
			end
		end
	end
end)

test("lasers: groups of GroupMin to GroupMax move together, each beam a fixed spacing from its group's angle", function()
	for _, level in { "Rave", "Event" } do
		sweep(level, 15, 300, 0.11, nil, function(s)
			local G = s.groups
			local total = 0
			for gi = 1, s.groupCount do
				local size = G.size[gi]
				truthy(size >= P.GroupMin and size <= P.GroupMax, level .. ": group of " .. size)
				total += size
				local first = G.start[gi]
				for k = first, first + size - 1 do
					truthy(s.groupOf[k] == gi and (s.beamG[k] > 0) == (s.beamG[first] > 0), level .. ": on/off split in a group")
					-- off the clamp, a beam's offset from the group's first is fixed
					if math.abs(s.beamYaw[k]) < 1 and math.abs(s.beamYaw[first]) < 1 then
						near(s.beamYaw[k] - s.beamYaw[first], (k - first) * P.GroupSpacing, level .. ": offset in a group")
					end
				end
			end
			truthy(total == N, "groups cover the unit")
		end)
	end
end)

test("lasers: groups differ (angles, sweep directions); one look at once (the cones run the other); each look held its bars", function()
	for _, level in { "Rave", "Event" } do
		local L = P.levels[level]
		local spread, bothWays = 0, 0
		local periodPhrases = L.LookBars * P.BarBeats / P.PhraseBeats
		local seen, lastPeriod = {}, nil
		sweep(level, 15, 390, 0.13, nil, function(s, pos)
			local G = s.groups
			local looks, angles = {}, {}
			for gi = 1, s.groupCount do
				looks[G.look[gi]] = true
				seen[G.look[gi]] = true
				angles[gi] = s.beamYaw[G.start[gi]]
			end
			local nLooks = 0
			for _ in looks do
				nLooks += 1
			end
			truthy(nLooks <= P.LooksAtOnce, level .. ": " .. nLooks .. " looks at once")
			truthy(s.lookPeriod == math.floor(s.phrase / periodPhrases), level .. ": a look's period is not whole phrases")
			if lastPeriod and s.lookPeriod ~= lastPeriod then
				truthy(s.beat < 0.13 / BEAT + 1e-9, level .. ": the looks changed mid-phrase")
			end
			lastPeriod = s.lookPeriod
			-- the groups' angles now and a tenth of a beat on
			local later = stateAt(pos + BEAT / 10, level, LONG)
			local up, down, distinct = false, false, {}
			for gi = 1, s.groupCount do
				distinct[math.round(angles[gi] * 100)] = true
				if later.lookPeriod == s.lookPeriod then
					local d = later.beamYaw[later.groups.start[gi]] - angles[gi]
					up, down = up or d > 1e-6, down or d < -1e-6
				end
			end
			local n = 0
			for _ in distinct do
				n += 1
			end
			spread += n >= 2 and 1 or 0
			bothWays += (up and down) and 1 or 0
		end)
		truthy(spread > 0 and bothWays > 0, level .. ": groups never differ: " .. spread .. ", " .. bothWays)
		for _, look in L.looks do
			truthy(seen[look], level .. ": look " .. look .. " never shown")
		end
	end
end)

test("lasers: every start, stop and turn falls on the half-beat grid", function()
	for _, level in { "Rave", "Event" } do
		local prev, prevB = nil, nil
		local dt = BEAT / 23
		sweep(level, 5, 120, dt, CUES, function(s, pos)
			local b = (pos - ClubRave.anchor(CUES)) / BEAT
			local now = { on = {}, dir = {} }
			local later = stateAt(pos + dt / 4, level, CUES)
			for k = 1, N do
				now.on[k] = s.beamG[k] > 0
				now.dir[k] = math.sign(later.beamYaw[k] - s.beamYaw[k])
			end
			if prev then
				local crossed = math.floor(b * 2) ~= math.floor(prevB * 2)
				for k = 1, N do
					if now.on[k] ~= prev.on[k] then
						truthy(crossed, level .. ": beam " .. k .. " switched off the grid at " .. pos)
					end
					if now.dir[k] ~= 0 and prev.dir[k] ~= 0 and now.dir[k] ~= prev.dir[k] then
						-- a turn's sample pair spans a half-beat
						local laterB = b + dt / 4 / BEAT
						truthy(crossed or math.floor(laterB * 2) ~= math.floor(b * 2) or math.abs(b * 2 - math.round(b * 2)) < dt / BEAT * 2,
							level .. ": beam " .. k .. " turned off the grid at " .. pos)
					end
				end
			end
			prev, prevB = now, b
		end)
	end
end)

test("lasers: lit within each level's cap; all lit only on a peak drop's first beat; mean over LitFloor", function()
	local peak = { { t = 10, kind = "drop", peak = true }, { t = 200, kind = "break", peak = false },
		{ t = 210, kind = "drop", peak = false } }
	local means = {}
	for _, level in { "Rave", "Event" } do
		local L = P.levels[level]
		local sum, count, allLit = 0, 0, 0
		sweep(level, 10, 260, BEAT / 7, peak, function(s, pos)
			if s.litShare == 1 then
				truthy(s.lpeak and s.ldropAge < P.PeakAllBeats, level .. ": all lit off a peak's first beat")
				allLit += 1
			else
				-- the level's cap (Event's through a peak drop's section)
				local cap = math.max(math.round(s.L.Cap * N), P.GroupMax) / N
				truthy(s.litShare <= cap + 1e-9, level .. ": " .. s.litShare .. " lit over the cap at " .. pos .. " " .. s.lsection
					.. " " .. s.ldropAge .. " " .. tostring(s.lpeak))
			end
			if s.lsection == "drop" then
				sum += s.litShare
				count += 1
			end
		end)
		-- seven samples a beat: a beat's span holds at most eight (both its ends)
		truthy(allLit > 0 and allLit <= 8, level .. ": all lit for " .. allLit .. " samples (a beat is 7 gaps)")
		means[level] = sum / count
		truthy(means[level] >= L.LitFloor, level .. ": mean lit " .. means[level] .. " under " .. L.LitFloor)
	end
	truthy(means.Event > means.Rave, "Event's mean lit " .. means.Event .. " not over Rave's " .. means.Rave)
end)

test("lasers: a group's stabs and starts at most one a beat (the beat at most FlashMaxRate); never below level", function()
	for _, level in { "Rave", "Event" } do
		local lastOn, lastStart = {}, {}
		sweep(level, 10, 300, BEAT / 9, nil, function(s, pos)
			for gi = 1, s.groupCount do
				local on = s.groups.on[gi]
				if on and not lastOn[gi] then
					truthy(not lastStart[gi] or pos - lastStart[gi] >= BEAT - 1e-6, level .. ": two starts in a beat")
					lastStart[gi] = pos
				end
				lastOn[gi] = on
			end
			for k = 1, N do
				truthy(s.beamTilt[k] >= 0 and s.beamTilt[k] <= 1, "tilt " .. s.beamTilt[k])
				truthy(s.beamYaw[k] >= -1 and s.beamYaw[k] <= 1, "yaw " .. s.beamYaw[k])
			end
		end)
	end
	-- a random run over levels and sections
	local x = 7
	local function rand()
		x = (x * 1103515245 + 12345) % 2 ^ 31
		return x / 2 ^ 31
	end
	for _ = 1, 3000 do
		local s = stateAt(rand() * 500, rand() < 0.5 and "Rave" or "Event", CUES)
		for i = 1, 2 do
			for k = 1, N do
				local _, yaw, tilt = ClubRave.beam(s, i, k, N)
				truthy(tilt >= 0 and tilt <= 1 and yaw >= -1 and yaw <= 1, "beam out of range")
			end
		end
	end
end)

test("lasers: a Rave break dark, Event's breaks a sparse multi-beam texture, the build rising into the drop", function()
	sweep("Rave", 31, 39, BEAT / 3, CUES, function(s)
		truthy(s.litShare == 0, "Rave break lit " .. s.litShare)
	end)
	local most, lit = 0, 0
	sweep("Event", 31, 39, BEAT / 3, CUES, function(s)
		most = math.max(most, s.litShare)
		lit += s.litShare > 0 and 1 or 0
	end)
	truthy(most * N >= P.GroupMin and lit > 0, "Event break: " .. most)
	local early, late = 0, 0
	sweep("Rave", 40, 45.9, BEAT / 5, CUES, function(s)
		if s.lbuildProgress < 0.5 then
			early = math.max(early, s.litShare)
		else
			late = math.max(late, s.litShare)
		end
	end)
	truthy(late >= early and late > 0, "build: " .. early .. " then " .. late)
end)

test("the flash cap: a beat faster than maxRate is counted half time, on the grid and on onsets", function()
	near(ClubRave.tempoBeat(120, 3), 0.5, "120 BPM")
	near(ClubRave.tempoBeat(180, 3), 1 / 3, "180 BPM, at the cap")
	near(ClubRave.tempoBeat(200, 3), 0.6, "200 BPM, half time")
	near(ClubRave.tempoBeat(400, 3), 0.6, "400 BPM, quarter time")
	local c = ClubRave.newOnsets(0.5)
	for k = 0, 20 do
		ClubRave.onset(c, k * 0.25, 1, 1 / 3)
	end
	truthy(c.count == 11, "every other onset counted: " .. c.count)
	near(c.len, 0.5, "half time beat")
end)

test("the onset clock: beats from onsets, the gap as the beat's length, a drop starts a phrase", function()
	local c = ClubRave.newOnsets(0.5)
	near(ClubRave.onsetBeats(c, 3), 0, "no onset yet")
	for k = 0, 9 do
		ClubRave.onset(c, 1 + k * 0.4, 1, 0.3)
	end
	near(c.len, 0.4, "beat length")
	near(ClubRave.onsetBeats(c, 4.6 + 0.2), 10.5, "half way through the next")
	near(ClubRave.onsetBeats(c, 9), 11, "held at the next beat")
	ClubRave.onset(c, 9, 1, 0.3)
	near(c.len, 0.4, "a pause is not a beat length")
	local b = ClubRave.onsetBeats(c, 9)
	ClubRave.reanchor(c, 9, 32)
	truthy(c.phrases == 1 and c.base == b, "re-anchored: phrase " .. c.phrases)
end)

test("accent: Club alternates by phrase; Rave red; Event violet, red from a drop to the next phrase change", function()
	local phrase = P.PhraseBeats * BEAT
	truthy(stateAt(10, "Club").accent == "Violet" and stateAt(10 + phrase, "Club").accent == "Red", "Club alternates")
	truthy(not stateAt(10, "Club").allRed, "Club never all red")
	truthy(stateAt(35, "Rave").accent == "Red" and stateAt(12, "Rave").accent == "Red", "Rave red")
	truthy(stateAt(5, "Event").accent == "Violet", "Event before the drop")
	truthy(stateAt(10, "Event").accent == "Red" and stateAt(10 + phrase - 0.1, "Event").accent == "Red", "Event's drop phrase")
	truthy(stateAt(10 + phrase + 0.1, "Event").accent == "Violet", "Event after the drop's phrase")
end)

test("accent: a drop just before a phrase change keeps its red to the first change DropMinBeats or more after it", function()
	-- brief 19 item 17: EclipseGravityPulse's later drops land about half a beat before a phrase change on the grid
	-- anchored at its first drop; their red held for a fifth of a second
	local phrase = P.PhraseBeats * BEAT
	local late = 10 + 2 * phrase - BEAT / 2
	local cues = { { t = 10, kind = "drop", peak = false }, { t = 10 + phrase, kind = "break", peak = false },
		{ t = late, kind = "drop", peak = false } }
	local seen = {}
	sweep("Event", 0, 10 + 4 * phrase, BEAT / 8, cues, function(s, pos)
		for _, at in { late + BEAT / 4, late + BEAT, late + P.DropMinBeats * BEAT, 10 + 3 * phrase - BEAT / 4,
			10 + 3 * phrase + BEAT / 4 } do
			if seen[at] == nil and pos >= at then
				seen[at] = s.accent
			end
		end
	end)
	truthy(seen[late + BEAT / 4] == "Red", "red just after the late drop: " .. tostring(seen[late + BEAT / 4]))
	truthy(seen[late + BEAT] == "Red", "still red past the phrase change it fell before")
	truthy(seen[late + P.DropMinBeats * BEAT] == "Red", "red DropMinBeats after it")
	truthy(seen[10 + 3 * phrase - BEAT / 4] == "Red", "red to the first phrase change after DropMinBeats")
	truthy(seen[10 + 3 * phrase + BEAT / 4] == "Violet", "violet after it: " .. tostring(seen[10 + 3 * phrase + BEAT / 4]))
end)

test("accent: changes only on a phrase change or a drop; never on any other frame, at every level", function()
	local cues = { { t = 10, kind = "drop", peak = false }, { t = 37, kind = "break", peak = false },
		{ t = 41, kind = "build", peak = false }, { t = 47.3, kind = "drop", peak = true },
		{ t = 90, kind = "burst", peak = false }, { t = 101.7, kind = "drop", peak = false } }
	for _, level in { "Club", "Rave", "Event" } do
		local last, lastPhrase, lastDrop, changes = nil, nil, nil, 0
		local dt = BEAT / 11
		sweep(level, 0, 200, dt, cues, function(s, pos)
			local dropAt = s.dropAge < math.huge and pos - s.dropAge * BEAT or nil
			if last and s.accent ~= last then
				changes += 1
				truthy(s.phrase ~= lastPhrase or dropAt ~= lastDrop,
					level .. ": the accent changed off a phrase or drop at " .. pos)
			end
			if s.allRed then
				truthy(s.peak and s.dropAge < P.PeakRedBeats, level .. ": all red off a peak's first beats")
			end
			last, lastPhrase, lastDrop = s.accent, s.phrase, dropAt
		end)
		truthy(changes > 0 or level == "Rave", level .. ": the accent never changed")
	end
end)

test("accent: the lasers' lit split about two thirds white and a third accent; all accent only in a peak's red", function()
	local peak = { { t = 10, kind = "drop", peak = true }, { t = 380, kind = "break", peak = false } }
	for _, level in { "Rave", "Event" } do
		local white, accent, all = 0, 0, 0
		sweep(level, 10, 370, BEAT / 3, peak, function(s)
			local litW, litA = 0, 0
			for i = 1, 2 do
				for k = 1, N do
					local g, _, _, a = ClubRave.beam(s, i, k, N)
					local g2, _, _, a2 = ClubRave.beam(s, 3 - i, N + 1 - k, N)
					truthy(g == g2 and a == a2, level .. ": the units' colours differ")
					if g > 0 then
						if a then
							litA += 1
						else
							litW += 1
						end
					end
				end
			end
			if litA > 0 and litW == 0 and not s.allRed then
				all += 1
			end
			if s.allRed then
				truthy(litW == 0, level .. ": white in a peak's red")
			else
				white += litW
				accent += litA
			end
		end)
		local share = accent / (white + accent)
		truthy(math.abs(share - P.AccentLit) <= SHARE_TOLERANCE, level .. ": accent share " .. share)
		-- now and then a look's lit groups are all accent groups: rare, never the whole room
		truthy(all / (white + accent) < SHARE_TOLERANCE, level .. ": all-accent frames " .. all)
	end
end)

-- ---------------------------------------------------------------- Kit
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local kitModules = {}
local function loadKit(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(kitModules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
		},
		Enum = enumProxy("Enum"),
		Vector3 = {
			new = function(x, y, z)
				return { X = x or 0, Y = y or 0, Z = z or 0 }
			end,
		},
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
kitModules.Plan = loadKit(planSrc, "Plan")
local Kit = loadKit(kitSrc, "Kit")
local Plan = kitModules.Plan
local CLIENT = Kit.ClubLife.Client

test("Kit: the published values read as the rave's and the loop's, the hard tracks are the party list", function()
	local KP = ClubRave.params(CLIENT)
	truthy(KP ~= nil, "ClubRave.params on Kit.ClubLife.Client")
	truthy(HaloShow.params(CLIENT) ~= nil, "HaloShow.params on Kit.ClubLife.Client")
	truthy(KP.Hard == table.concat(Kit.Sound.Party.Eclipse, ","), "Rave_Hard")
	for _, key in Kit.Sound.Playlists.Eclipse do
		truthy(not KP.hard[key], key .. ": a club track is hard")
	end
	for name, v in CLIENT do
		local t = type(v)
		truthy(t == "number" or t == "string" or t == "boolean" or t == "table", name .. ": not attribute-typed")
	end
	for _, level in { "Rave", "Event" } do
		truthy(KP.levels[level].LaserT < Kit.Detail.LASER_T, level .. ": not stronger")
		truthy(KP.levels[level].FlashEvery >= 1, level .. ": flashes")
	end
	truthy(KP.levels.Event.SweepBeats <= KP.levels.Rave.SweepBeats and KP.levels.Event.Cap >= KP.levels.Rave.Cap
		and KP.levels.Event.LitFloor > KP.levels.Rave.LitFloor, "Event at least Rave")
	truthy(KP.levels.Rave.FlashBoost > 1 and KP.levels.Event.FlashBoost >= KP.levels.Rave.FlashBoost,
		"FlashBoost: Rave over 1, Event at least Rave")
end)

-- ---------------------------------------------------------------- the DJ front light's level (brief 18 item 38)
test("DJ light: a beat's kick falls back to the fill; Normal has none", function()
	for _, level in { "Club", "Rave", "Event" } do
		local L = P.cones.levels[level]
		-- a break, well off any drop: the pulse alone
		local on = ClubRave.cone(stateAt(31.0, level), P, 0.5)
		local late = ClubRave.cone(stateAt(31.0 + BEAT * 0.95, level), P, 0.5)
		near(on :: number, L.Fill + (1 - L.Fill) * L.Kick, level .. ": the kick on the beat")
		truthy((late :: number) < on and (late :: number) - L.Fill < (on :: number - L.Fill) * 0.2,
			level .. ": back toward the fill: " .. tostring(late))
	end
	truthy(ClubRave.cone(stateAt(31, "Normal"), P, 0) == nil, "Normal drives no cone")
end)

test("DJ light: the chase steps a band a beat from the middle out, the same either side, reversing each phrase", function()
	local cones = ClubCues.parse("10 drop")
	local steps = P.cones.ChaseSteps
	for _, p in { 1, 2 } do
		local lastBand = nil
		for k = 0, steps - 1 do
			local s = stateAt(10 + (p * P.PhraseBeats + 8 + k) * BEAT + 0.01, "Rave", cones)
			local L = P.cones.levels.Rave
			local lit = {}
			for band = 0, steps - 1 do
				local across = (band + 0.5) / steps
				local v = ClubRave.cone(s, P, across) :: number
				if v > L.Fill + (1 - L.Fill) * L.Kick + 1e-9 then
					table.insert(lit, band)
				end
			end
			truthy(#lit == 1, "phrase " .. p .. ": one band chased, got " .. #lit)
			if lastBand then
				truthy((lit[1] - lastBand) % steps == (s.dir > 0 and 1 or steps - 1), "phrase " .. p .. ": the order")
			end
			lastBand = lit[1]
		end
	end
	-- the mirror: a place across is the same either side, so both sides' cones read the same value
	local s = stateAt(30, "Event", cones)
	near(ClubRave.cone(s, P, 0.3) :: number, ClubRave.cone(s, P, 0.3) :: number, "mirror")
end)

test("DJ light: black on the gap beat, full on the drop, a build ramping to full into it", function()
	for _, level in { "Club", "Rave", "Event" } do
		truthy(ClubRave.cone(stateAt(46 - BEAT / 2, level), P, 0.5) == 0, level .. ": the gap beat black")
		truthy(ClubRave.cone(stateAt(46, level), P, 0.5) == 1, level .. ": the drop slams full")
		local last = 0
		for pos = 40, 46 - BEAT - 0.01, 0.25 do
			local v = ClubRave.cone(stateAt(pos, level), P, 0.5) :: number
			truthy(v >= last - 1e-9, level .. ": the build falls at " .. pos)
			last = v
		end
		local L = P.cones.levels[level]
		truthy(last >= L.Fill + (1 - L.Fill) / 2, level .. ": the build short of the way to full: " .. last)
	end
end)

test("DJ light: the fill Club over Rave over Event, never dark but on the gap beat; the DJs never under their floor", function()
	local C = P.cones.levels
	truthy(C.Club.Fill > C.Rave.Fill and C.Rave.Fill > C.Event.Fill and C.Event.Fill > 0, "the fill's order")
	for _, level in { "Club", "Rave", "Event" } do
		local floor = C[level].DjFloor
		sweep(level, 0, 120, BEAT / 7, CUES, function(s, pos)
			local v = ClubRave.cone(s, P, 0.4) :: number
			local gap = s.beatsToDrop > 0 and s.beatsToDrop <= P.cones.GapBeats
			truthy(gap or v >= C[level].Fill - 1e-9, level .. ": under the fill at " .. pos)
			local dj, accented = ClubRave.dj(s, P)
			truthy((dj :: number) >= floor - 1e-9, level .. ": the DJs under their floor at " .. pos)
			truthy(accented == (s.dropAge < P.cones.DjAccentBeats), level .. ": the DJ's accent off its window")
		end)
	end
end)

test("DJ light: a kick at most once a beat (the beat at most FlashMaxRate); the heads' speeds ordered, reduce motion slower", function()
	for _, level in { "Club", "Rave", "Event" } do
		local last, rising, kicks = nil, -math.huge, 0
		sweep(level, 0, 60, BEAT / 9, CUES, function(s, pos)
			local v = ClubRave.cone(s, P, 0.4) :: number
			if last and v > last + 1e-6 then
				if pos - rising > BEAT / 9 + 1e-6 then
					kicks += 1
					truthy(pos - rising >= BEAT - BEAT / 9 - 1e-6 or rising == -math.huge, level .. ": two kicks in a beat at " .. pos)
				end
				rising = pos
			end
			last = v
		end)
		truthy(kicks > 0, level .. ": no kick")
	end
	local C = P.cones.levels
	truthy(P.cones.CalmSpeed < C.Club.Speed and C.Club.Speed < C.Rave.Speed and C.Rave.Speed < C.Event.Speed
		and C.Event.Speed <= 1, "the speeds")
end)

-- ---------------------------------------------------------------- the cones (brief 18 items 39 to 42)
-- one half of NC places (the rig's: seven heads and two pars round the halo from the DJ's end); the least time between
-- flashes at the test's own cap of 3 a second
local NC, FASTEST = 9, 1 / 3
-- the cones' state at pos on CUES at `level` (into s), on parameters Q (P by default)
local function conesAt(pos: number, level: string, s: { [string]: any }?, Q: any?): { [string]: any }
	local st = stateAt(pos, level, CUES, s)
	ClubRave.cones(st, Q or P, NC, FASTEST)
	return st
end
-- samples the cones every dt over [from, to] at a level; fn gets the state and the beats since the grid's anchor
local function coneSweep(level: string, from: number, to: number, dt: number, fn: (s: any, b: number) -> (), Q: any?)
	local s = {}
	local pos = from
	while pos <= to do
		conesAt(pos, level, s, Q)
		fn(s, s.b)
		pos += dt
	end
end
-- whether a half-beat falls in (b0, b1]
local function gridIn(b0: number, b1: number): boolean
	return math.floor(b1 * 2 + 1e-9) > math.floor(b0 * 2 + 1e-9)
end
local LEVELS = { "Club", "Rave", "Event" }

test("cones: each group on its own (groups differ in one frame in on and off and in aim); a group's cones together", function()
	for _, level in LEVELS do
		local differOn, differAim = 0, 0
		coneSweep(level, 0, 120, BEAT / 4, function(s)
			local G = s.coneGroups
			for gi = 1, s.coneCount do
				local k0 = G.start[gi]
				for k = k0 + 1, k0 + G.size[gi] - 1 do
					truthy(s.coneG[k] == s.coneG[k0] and s.coneU[k] == s.coneU[k0] and s.coneV[k] == s.coneV[k0]
						and s.coneDown[k] == s.coneDown[k0] and s.coneAccent[k] == s.coneAccent[k0],
						level .. ": group " .. gi .. "'s cones apart at beat " .. s.b)
				end
			end
			local seenOn, seenAim = {}, {}
			for gi = 1, s.coneCount do
				local k = G.start[gi]
				seenOn[s.coneOn[k]] = true
				seenAim[string.format("%.6f,%.6f", s.coneU[k], s.coneV[k])] = true
			end
			if seenOn[true] and seenOn[false] then
				differOn += 1
			end
			local aims = 0
			for _ in seenAim do
				aims += 1
			end
			if aims > 1 then
				differAim += 1
			end
		end)
		truthy(differOn > 0 and differAim > 0, level .. ": the groups never differ")
	end
end)

test("cones: one look a look period, never the lasers'; two looks in the room at most", function()
	for _, level in LEVELS do
		local last, lastPhrase, lastL, changes = nil, nil, nil, 0
		coneSweep(level, 0, 120, BEAT / 2, function(s)
			truthy(s.coneLook ~= nil, level .. ": no look")
			local lasers = ClubRave.laserLooks(s, P)
			local n = 0
			for look in lasers do
				n += 1
				truthy(look ~= s.coneLook, level .. ": the cones run the lasers' " .. look)
			end
			truthy(n <= P.LooksAtOnce and n + 1 <= 2, level .. ": " .. (n + 1) .. " looks in the room")
			if last and s.coneLook ~= last then
				changes += 1
				truthy(s.phrase ~= lastPhrase or s.L ~= lastL, level .. ": the look changed inside a phrase at " .. s.b)
			end
			last, lastPhrase, lastL = s.coneLook, s.phrase, s.L
		end)
		truthy(changes > 0, level .. ": the look never changed")
	end
	truthy(conesAt(31, "Normal").coneLook == nil, "Normal runs no look")
end)

test("cones: every flash, on and off, snap and turn on the half-beat grid; no cone flashes within 1 / FlashMaxRate", function()
	local function check(level: string, Q: any, rigWide: boolean)
		local prev, lastFlash, lastRig, lastDu = nil, {}, -math.huge, {}
		local flashes = 0
		coneSweep(level, 0, 120, BEAT / 16, function(s, b)
			if prev then
				for k = 1, NC do
					if s.coneG[k] > prev.g[k] + 1e-9 then
						-- a flash: on the grid, and the cone's last at least FASTEST before
						flashes += 1
						truthy(gridIn(prev.b, b), level .. ": a flash off the grid at " .. b)
						local at = math.floor(b * 2 + 1e-9) / 2
						truthy(lastFlash[k] == nil or at == lastFlash[k] or (at - lastFlash[k]) * BEAT >= FASTEST - 1e-9,
							level .. ": place " .. k .. " flashed again within the cap at " .. b)
						truthy(not rigWide or at == lastRig or (at - lastRig) * BEAT >= FASTEST - 1e-9,
							level .. ": the rig flashed again within the cap at " .. b)
						lastFlash[k], lastRig = at, at
					end
					if s.coneOn[k] ~= prev.on[k] then
						truthy(gridIn(prev.b, b), level .. ": on or off off the grid at " .. b)
					end
					local snap = s.coneLook == "stabs" or s.coneLook == "alternate" or s.coneLook == "chase"
					if snap and s.coneLook == prev.look and (s.coneU[k] ~= prev.u[k] or s.coneV[k] ~= prev.v[k]) then
						truthy(gridIn(prev.b, b), level .. ": a snap off the grid at " .. b)
					end
					-- a sweep's turn: its across aim's direction reversing, a grid point within the last two samples
					local du = s.coneU[k] - prev.u[k]
					if not snap and s.coneLook == prev.look and lastDu[k] and du * lastDu[k] < -1e-12 then
						truthy(gridIn(prev.b - BEAT / 16 / BEAT, b), level .. ": a turn off the grid at " .. b)
					end
					lastDu[k] = math.abs(du) > 1e-12 and du or lastDu[k]
				end
			end
			prev = prev or { g = {}, on = {}, u = {}, v = {} }
			for k = 1, NC do
				prev.g[k], prev.on[k], prev.u[k], prev.v[k] = s.coneG[k], s.coneOn[k], s.coneU[k], s.coneV[k]
			end
			prev.b, prev.look = b, s.coneLook
		end, Q)
		truthy(flashes > 0, level .. ": no flash")
	end
	for _, level in LEVELS do
		check(level, P, true)
	end
	-- CapMode Cone (Kit's switch): Event keeps its half-beat steps, each cone within the cap
	local attrs = attrsOf()
	attrs[ClubRave.CONE_PREFIX .. "CapMode"] = ClubRave.CAP_CONE
	local PC = assert(ClubRave.params(attrs))
	local step, every = ClubRave.coneGrid(PC.cones.levels.Event, PC.cones, BEAT, FASTEST)
	truthy(step == PC.cones.levels.Event.Step and every > 1, "Cone: Event's half-beat steps kept")
	check("Event", PC, false)
end)

test("cones: Club half time, Rave on the beat, Event double time within the cap", function()
	local C = P.cones
	for _, case in { { bpm = 120, club = 2, rave = 1, event = 1 }, { bpm = 80, club = 2, rave = 1, event = 0.5 } } do
		local beatLen = ClubRave.tempoBeat(case.bpm, 1 / FASTEST)
		truthy(ClubRave.coneGrid(C.levels.Club, C, beatLen, FASTEST) == case.club, case.bpm .. ": Club's step")
		truthy(ClubRave.coneGrid(C.levels.Rave, C, beatLen, FASTEST) == case.rave, case.bpm .. ": Rave's step")
		truthy(ClubRave.coneGrid(C.levels.Event, C, beatLen, FASTEST) == case.event, case.bpm .. ": Event's step")
	end
	truthy(C.levels.Club.Peak < C.levels.Rave.Peak and C.levels.Club.SweepBeats > C.levels.Rave.SweepBeats
		and C.levels.Rave.SweepBeats > C.levels.Event.SweepBeats, "Club softer and slower, Event fastest")
end)

test("cones: the density cap per level; every cone lit only in a drop's hit, on every drop", function()
	local most = {}
	for _, level in LEVELS do
		local cap = math.max(math.round(P.cones.levels[level].Cap * NC), P.cones.GroupMax)
		most[level] = 0
		coneSweep(level, 0, 120, BEAT / 4, function(s)
			local lit = 0
			for k = 1, NC do
				lit += s.coneOn[k] and 1 or 0
			end
			truthy(s.coneHit or lit <= cap, level .. ": " .. lit .. " lit over the cap at " .. s.b)
			truthy(lit < NC or s.coneHit, level .. ": every cone lit off a hit at " .. s.b)
			most[level] = math.max(most[level], s.coneHit and 0 or lit)
		end)
		for _, drop in { 10, 46, 76 } do
			local s = conesAt(drop + BEAT / 8, level)
			truthy(s.coneHit, level .. ": no hit at the drop at " .. drop)
			for k = 1, NC do
				truthy(s.coneOn[k] and s.coneG[k] > P.cones.Glow, level .. ": place " .. k .. " not in the hit at " .. drop)
			end
		end
	end
	truthy(most.Club <= most.Rave and most.Rave <= most.Event, "Club not the fewest, Event not the most")
end)

test("cones: dark on the gap beat; a flash snaps to Peak and fades into the glow within its beat; the glow between", function()
	for _, level in LEVELS do
		local L = P.cones.levels[level]
		local s = conesAt(46 - BEAT / 2, level)
		for k = 1, NC do
			truthy(s.coneG[k] == 0, level .. ": the gap beat lit")
		end
		local prevOn = {}
		coneSweep(level, 0, 120, BEAT / 8, function(st, b)
			local gap = st.beatsToDrop > 0 and st.beatsToDrop <= P.cones.GapBeats
			local waiting = st.section == "drop" and st.dropAge < math.max(P.cones.HitBeats, st.coneStep * st.coneEvery)
			for k = 1, NC do
				truthy(gap or waiting or st.coneG[k] >= P.cones.Glow - 1e-9, level .. ": under the glow at " .. b)
				truthy(st.coneG[k] <= L.Peak + 1e-9, level .. ": over Peak at " .. b)
				-- a flash's start: its peak
				if st.coneOn[k] and not gap and math.abs(b % (st.coneStep * st.coneEvery)) < 1e-6 then
					near(st.coneG[k], st.conePeak, level .. ": the flash's peak")
				end
			end
		end)
		truthy((L.Peak - P.cones.Glow) * math.exp(-1 / L.Decay) < P.cones.Glow, level .. ": a flash outlasts its beat")
	end
end)

test("cones: a group white or the room's accent, about AccentLit of them, all in a peak's red; aims mostly up", function()
	local accented, down, total = 0, 0, 0
	for period = 0, 400 do
		local s = conesAt(10 + period * P.PhraseBeats * BEAT + BEAT / 4, "Rave", nil)
		for k = 1, NC do
			total += 1
			accented += (s.coneAccent[k] and not s.allRed) and 1 or 0
			down += s.coneDown[k] and 1 or 0
			truthy(math.abs(s.coneU[k]) <= 1 and math.abs(s.coneV[k]) <= 1, "an aim off the box")
		end
	end
	truthy(math.abs(accented / total - P.AccentLit) <= SHARE_TOLERANCE, "the accent's share " .. accented / total)
	truthy(math.abs(down / total - P.cones.Down) <= SHARE_TOLERANCE and down / total < 1 / 2, "the down share " .. down / total)
	-- a peak drop's red: every group in the accent (the room's red)
	local peak = ClubCues.parse("10 drop peak")
	local s = stateAt(10 + BEAT / 4, "Rave", peak)
	ClubRave.cones(s, P, NC, FASTEST)
	truthy(s.allRed, "a peak drop's red")
	for k = 1, NC do
		truthy(s.coneAccent[k], "a white cone in the peak's red")
	end
end)

test("cones: alone or in pairs (the cones' own group sizes), a new split across look periods; a group's level and colour one", function()
	local C = P.cones
	local changed, last, sizes = 0, nil, {}
	for _, level in LEVELS do
		coneSweep(level, 0, 120, BEAT / 4, function(s)
			local G = s.coneGroups
			for gi = 1, s.coneCount do
				truthy(G.size[gi] >= C.GroupMin and G.size[gi] <= C.GroupMax, level .. ": a group of " .. G.size[gi])
				sizes[G.size[gi]] = true
				for k = G.start[gi] + 1, G.start[gi] + G.size[gi] - 1 do
					truthy(s.coneG[k] == s.coneG[G.start[gi]] and s.coneAccent[k] == s.coneAccent[G.start[gi]],
						level .. ": a group's level or colour apart")
				end
			end
			local split = table.concat(G.size, ",", 1, s.coneCount)
			if last and s.conePeriod ~= last.period and split ~= last.split then
				changed += 1
			end
			last = { period = s.conePeriod, split = split }
		end)
	end
	truthy(changed > 0, "the groups never change across look periods")
	for size = C.GroupMin, C.GroupMax do
		truthy(sizes[size], "never a group of " .. size)
	end
end)

test("cones: the flash peak follows the energy: a break under main under a drop; a build up to full; over the glow", function()
	local C = P.cones
	for _, level in LEVELS do
		local CL = C.levels[level]
		local function at(section, progress, swell)
			return ClubRave.conePeak({ section = section, buildProgress = progress, swell = swell }, P, CL)
		end
		local drop = at(ClubRave.DROP, 0, 0)
		near(drop, CL.Peak, level .. ": a drop's flash under the level's Peak")
		truthy(at(ClubRave.BREAK, 0, 0) < at(ClubRave.MAIN, 0, 0) and at(ClubRave.MAIN, 0, 1 / 2) < drop,
			level .. ": a break not under main, or main not under a drop")
		local prev = at(ClubRave.BREAK, 0, 0)
		for i = 0, 8 do
			local p = at(ClubRave.BUILD, i / 8, 0)
			truthy(p >= prev - 1e-9, level .. ": the build falling")
			prev = p
		end
		near(prev, drop, level .. ": the build short of full on the drop")
		for _, section in { ClubRave.DROP, ClubRave.BREAK, ClubRave.BUILD, ClubRave.MAIN } do
			truthy(at(section, 0, 0) > C.Glow, level .. ": the " .. section .. "'s flash under the glow")
		end
	end
	-- the levels' order holds through every section
	for _, section in { ClubRave.DROP, ClubRave.BREAK, ClubRave.BUILD, ClubRave.MAIN } do
		local s = { section = section, buildProgress = 1 / 2, swell = 1 / 2 }
		truthy(ClubRave.conePeak(s, P, P.cones.levels.Club) <= ClubRave.conePeak(s, P, P.cones.levels.Rave)
			and ClubRave.conePeak(s, P, P.cones.levels.Rave) <= ClubRave.conePeak(s, P, P.cones.levels.Event),
			section .. ": the levels' peaks out of order")
	end
end)

-- ---------------------------------------------------------------- the cones' special moments (brief 18 item 51)
-- a map of many drops, every third a peak (its times in the cue map's hundredths), and the span a moment and its ease
-- take at BEAT
local MOMENT_MAP = {}
for i = 1, 60 do
	table.insert(MOMENT_MAP, string.format("%.2f drop%s", 10 + i * 37.31, i % 3 == 0 and " peak" or ""))
end
local MOMENT_CUES = ClubCues.parse(table.concat(MOMENT_MAP, ", "))
local MC = P.cones
local MOMENT_LEN = MC.MomentPhrases * P.PhraseBeats
local MOMENT_SPAN = (MOMENT_LEN + MC.MomentEaseBeats) * BEAT
-- the rig as Plan lays it out: the pit's half-sizes across and along it (Plan.DANCE inside its step, as Build's pit box),
-- and the heads round the halo's ovals (Plan.HALO_INNER and HALO_OUTER: centre, then the radii across and along; the
-- outer's heads and Kit's floods), each its bearing (a share of a turn, as RaveRig's around) and its distance from the
-- pit's middle in plan; the heads' height over the pit's floor the test's own
local SX = (Plan.DANCE[3] - Plan.DANCE[1]) / 2 - Plan.DANCE_STEP
local SZ = (Plan.DANCE[4] - Plan.DANCE[2]) / 2 - Plan.DANCE_STEP
local HEAD_H = 14
local HEADS = {}
for _, q in { { Plan.HALO_INNER, Plan.HALO_INNER_HEADS }, { Plan.HALO_OUTER, Plan.HALO_OUTER_HEADS },
	{ Plan.HALO_OUTER, Kit.Detail.HALO_FLOODS } } do
	for _, deg in q[2] do
		local x, z = q[1][3] * math.cos(math.rad(deg)), -q[1][4] * math.sin(math.rad(deg))
		table.insert(HEADS, { a = math.atan2(-z, x) / (2 * math.pi) % 1, r = math.sqrt(x * x + z * z),
			drop = HEAD_H * (1 - MC.Air) })
	end
end
local RING = MC.MomentRing * math.min(SX, SZ)
local FACTOR = ClubRave.momentFactor(RING, HEADS)
-- the cones' state at pos on CUES at `level`, age beats into a moment of `shape`, on parameters Q (P by default)
local function momentAt(pos: number, level: string, age: number?, shape: string?, Q: any?): { [string]: any }
	local st = conesAt(pos, level)
	ClubRave.moment(st, Q or P, NC, age, shape, FASTEST, FACTOR)
	return st
end
-- the bearings of NC heads evenly round the rig
local function bearing(k: number): number
	return (k - 1) / NC
end
-- a lap at Rave at BEAT on the test's rig
local LAP = ClubRave.momentLap(MC, MC.levels.Rave, BEAT, FACTOR)

test("moments: on peak drops only, and at Event some other drops too (never inside one); none under Normal", function()
	local peaks = 0
	for _, c in MOMENT_CUES do
		peaks += c.peak and 1 or 0
	end
	local plain = ClubRave.moments(MOMENT_CUES, false, MC, MOMENT_SPAN)
	truthy(#plain == peaks, "not one a peak drop: " .. #plain .. " of " .. peaks)
	for _, m in plain do
		local peak = false
		for _, c in MOMENT_CUES do
			peak = peak or c.t == m.t and c.peak
		end
		truthy(peak, "a moment off a peak drop at " .. m.t)
	end
	local event = ClubRave.moments(MOMENT_CUES, true, MC, MOMENT_SPAN)
	local extra = #event - peaks
	truthy(extra > 0 and extra < (#MOMENT_CUES - peaks) * 2 * MC.MomentEventChance,
		"Event's extra moments not about MomentEventChance of the plain drops: " .. extra)
	for i = 2, #event do
		truthy(event[i].t - event[i - 1].t >= MOMENT_SPAN, "a moment inside the last at " .. event[i].t)
	end
	truthy(#ClubRave.moments(ClubCues.parse("10 drop, 40 drop"), false, MC, MOMENT_SPAN) == 0, "a moment off a plain drop")
	truthy(ClubRave.momentAt(plain, plain[1].t - 1e-3) == nil and ClubRave.momentAt(plain, plain[1].t) == plain[1]
		and ClubRave.momentAt(plain, plain[2].t - 1e-3) == plain[1], "momentAt: not the latest at or before")
	for _, level in { "Normal" } do
		local st = momentAt(50, level, 1, ClubRave.CIRCLE)
		truthy(st.momentShape == nil and st.momentBlend == nil and not st.momentOn, "a moment under Normal")
	end
end)

test("moments: one shape each, never the last one's; every shape in turn", function()
	local seen = {}
	for _, event in { false, true } do
		local list = ClubRave.moments(MOMENT_CUES, event, MC, MOMENT_SPAN)
		for i, m in list do
			truthy(ClubRave.MOMENT_SHAPES[m.shape], "not a shape: " .. tostring(m.shape))
			seen[m.shape] = true
			truthy(i == 1 or m.shape ~= list[i - 1].shape, "the same shape twice running at " .. m.t)
		end
	end
	for _, shape in MC.momentShapes do
		truthy(seen[shape], shape .. " never drawn")
	end
end)

test("moments: a moment lasts its phrases, every cone on; then the blend eases back to ClubRig's over its beats", function()
	local dt = BEAT / 16 / BEAT -- beats a sample
	local slope = math.pi / 2 / MC.MomentEaseBeats
	local last = nil
	local age = 0
	while age < MOMENT_LEN + MC.MomentEaseBeats + 2 do
		local st = momentAt(50 + age * BEAT, "Rave", age, ClubRave.FAN)
		if age < MOMENT_LEN then
			truthy(st.momentOn and st.momentBlend == 1, "the moment off at " .. age)
		elseif age < MOMENT_LEN + MC.MomentEaseBeats then
			truthy(not st.momentOn and st.momentBlend <= 1 and st.momentBlend >= 0, "not easing at " .. age)
			truthy(st.momentBlend <= last, "the ease turns back at " .. age)
			truthy(last - st.momentBlend <= slope * dt + 1e-9, "the ease jumps at " .. age)
		else
			truthy(st.momentShape == nil and st.momentBlend == nil, "the moment outlasts its ease at " .. age)
		end
		last = st.momentBlend
		age += dt
	end
	truthy(momentAt(50, "Rave", -ClubRave.momentLead(MC) - 1, ClubRave.FAN).momentBlend == nil, "a moment before its lead")
	-- the aim ClubRig follows, its scan target blended toward the shape's, moves at most the shape's or the blend's rate
	local heads = clubPart("ClubRigHeads")
	truthy(string.find(heads, "aim:Lerp(busAim, cones.blend or 1)", 1, true)
		and string.find(heads, "raveSlew(wrap(phi - phi0), e.panVel or 0, panSpeed * busSpeed, accel, dt)", 1, true)
		and string.find(heads, "raveSlew(theta - theta0, e.tiltVel or 0, tiltSpeed * busSpeed, accel, dt)", 1, true),
		"ClubRigHeads: the hook's blend and slew")
end)

test("moments: the circle a true circle on the pit's short half, each head out on its bearing, a lap each momentLap", function()
	local rate = 2 * math.pi / LAP
	for k = 1, NC do
		local a = bearing(k)
		local x0, z0 = ClubRave.momentAim(MC, ClubRave.CIRCLE, 0, a, LAP, SX, SZ)
		near(math.atan2(-z0, x0) % (2 * math.pi), a * 2 * math.pi % (2 * math.pi), "head " .. k .. " not on its bearing")
		local age, dt = 0, 1 / 16
		while age < MOMENT_LEN do
			local x, z = ClubRave.momentAim(MC, ClubRave.CIRCLE, age, a, LAP, SX, SZ)
			local x1, z1 = ClubRave.momentAim(MC, ClubRave.CIRCLE, age + dt, a, LAP, SX, SZ)
			near(math.sqrt(x * x + z * z), MC.MomentRing * math.min(SX, SZ), "off the circle")
			local turn = (math.atan2(-z1, x1) - math.atan2(-z, x)) % (2 * math.pi)
			near(turn, rate * dt, "not a lap each momentLap")
			age += dt
		end
	end
end)

test("moments: the lap the fewest whole beats the cap allows; Club's twice Rave's, Event's Rave's", function()
	-- the halo's outer oval reaches past the circle: the lap still finite (a beam turns fastest passing under its head)
	local reach = 0
	for _, h in HEADS do
		reach = math.max(reach, h.r)
	end
	truthy(reach > RING and FACTOR < math.huge and LAP < math.huge, "the halo's heads all inside the circle, or no lap")
	local club = ClubRave.momentLap(MC, MC.levels.Club, BEAT, FACTOR)
	local event = ClubRave.momentLap(MC, MC.levels.Event, BEAT, FACTOR)
	near(club, 2 * LAP, "Club's lap not twice Rave's")
	near(event, LAP, "Event's lap not Rave's")
	truthy(LAP % 1 == 0, "Rave's lap not whole beats")
	-- the fastest-turning beam at the lap within the cap, a beat less over it
	truthy(360 * FACTOR / (LAP * BEAT) <= MC.MomentPanSpeed + 1e-9, "the lap's turn over MomentPanSpeed")
	truthy(360 * FACTOR / ((LAP - 1) * BEAT) > MC.MomentPanSpeed, "a beat faster lap still under the cap")
end)

-- each head's pan (in plan, from +X) and tilt (from straight down) toward an aim offset (x, z) from the pit's middle
-- at Air of its height
local function angles(h, x: number, z: number): (number, number)
	local hx, hz = h.r * math.cos(2 * math.pi * h.a), -h.r * math.sin(2 * math.pi * h.a)
	local dx, dz = x - hx, z - hz
	return math.atan2(dz, dx), math.atan2(math.sqrt(dx * dx + dz * dz), HEAD_H * (1 - MC.Air))
end
-- the unit direction from head h to an aim offset (x, z) at Air of its height
local function beamDir(h, x: number, z: number): (number, number, number)
	local dx, dz = x - h.r * math.cos(2 * math.pi * h.a), z + h.r * math.sin(2 * math.pi * h.a)
	local len = math.sqrt(dx * dx + dz * dz + h.drop * h.drop)
	return dx / len, -h.drop / len, dz / len
end
local function wrapTurn(x: number): number
	return (x + math.pi) % (2 * math.pi) - math.pi
end

test("moments: every head within MomentPanSpeed and MomentTiltSpeed, its speed changing within MomentAccel", function()
	local dt = 1 / 60
	local panCap, tiltCap, accel = math.rad(MC.MomentPanSpeed), math.rad(MC.MomentTiltSpeed), math.rad(MC.MomentAccel)
	local lead = ClubRave.momentLead(MC)
	local fastestTarget = 0
	for _, level in { "Club", "Rave" } do
		local lap = ClubRave.momentLap(MC, MC.levels[level], BEAT, FACTOR)
		for _, shape in MC.momentShapes do
			for hi, h in HEADS do
				-- the head starts still, pointing straight out, and follows the moment from its lead
				local pan, tilt, vp, vt = 2 * math.pi * h.a, 0, 0, 0
				local age, last = -lead, nil
				while age < MOMENT_LEN do
					local x, z = ClubRave.momentAim(MC, shape, math.max(age, 0), h.a, lap, SX, SZ)
					local tp, tt = angles(h, x, z)
					local bx, by, bz = beamDir(h, x, z)
					if shape == ClubRave.CIRCLE and last and age > 0 then
						local dot = math.clamp(bx * last[1] + by * last[2] + bz * last[3], -1, 1)
						fastestTarget = math.max(fastestTarget, math.acos(dot) / dt)
					end
					last = { bx, by, bz }
					local dp, dq, vp2, vt2
					dp, vp2 = ClubRave.slew(wrapTurn(tp - pan), vp, panCap, accel, dt)
					dq, vt2 = ClubRave.slew(tt - tilt, vt, tiltCap, accel, dt)
					local where = level .. " " .. shape .. " head " .. hi .. " at " .. age
					truthy(math.abs(vp2) <= panCap + 1e-9 and math.abs(vt2) <= tiltCap + 1e-9, where .. ": over the speed cap")
					truthy(math.abs(vp2 - vp) <= accel * dt + 1e-9 and math.abs(vt2 - vt) <= accel * dt + 1e-9,
						where .. ": over the acceleration limit")
					pan, tilt, vp, vt = pan + dp, tilt + dq, vp2, vt2
					age += dt / BEAT
				end
			end
		end
	end
	-- the circle itself turns no head's beam faster than the cap (its lap from the cap)
	truthy(fastestTarget <= panCap * (1 + 1e-3), "the circle turns a beam over MomentPanSpeed: " .. math.deg(fastestTarget))
end)

test("slew: a held target met and kept with no hunting; one past the tilt limit (clamped first) kept at the limit", function()
	local dt = 1 / 60
	local panCap, tiltCap, accel = math.rad(MC.MomentPanSpeed), math.rad(MC.MomentTiltSpeed), math.rad(MC.MomentAccel)
	local settle, hold = 1 / dt, 2 / dt -- frames: a second to arrive, then two seconds held
	-- follow a fixed target from rest at `from`; the step's sign changes and the spread of position over the hold
	local function follow(from: number, target: number, cap: number, wrapErr: boolean)
		local pos, vel, reversals, lo, hi, last = from, 0, 0, math.huge, -math.huge, 0
		for f = 1, settle + hold do
			local err = target - pos
			if wrapErr then err = wrapTurn(err) end
			local d
			d, vel = ClubRave.slew(err, vel, cap, accel, dt)
			pos += d
			if f > settle then
				local s = math.sign(d)
				if s ~= 0 and last ~= 0 and s ~= last then reversals += 1 end
				if s ~= 0 then last = s end
				lo, hi = math.min(lo, pos), math.max(hi, pos)
			end
		end
		return pos, reversals, hi - lo
	end
	for _, c in {
		{ "pan", 0, math.rad(40), panCap, true },
		{ "pan across the half turn", math.rad(-170), math.rad(175), panCap, true },
		{ "tilt", 0, math.rad(25), tiltCap, false },
		{ "a small nudge", 0, math.rad(0.05), tiltCap, false },
	} do
		local pos, reversals, spread = follow(c[2], c[3], c[4], c[5])
		local off = c[5] and wrapTurn(c[3] - pos) or c[3] - pos
		truthy(reversals == 0, c[1] .. ": hunts about a held target (" .. reversals .. " reversals)")
		truthy(spread < 1e-9 and math.abs(off) < 1e-9, c[1] .. ": not still on the target, " .. math.deg(off) .. " deg off")
	end
	-- ClubRig clamps the tilt TARGET to its limit before the hook slews, so the head settles at the limit
	local limit = math.rad(60) -- a stand-in limit: the case is a target past whatever the head's limit is
	local pos, reversals = follow(0, math.min(math.rad(80), limit), tiltCap, false)
	truthy(reversals == 0 and math.abs(pos - limit) < 1e-9, "past the limit: not settled at the limit")
	local heads = clubPart("ClubRigHeads")
	local clampAt = string.find(heads, "local theta = math.min(math.atan2(", 1, true)
	local slewAt = string.find(heads, "raveSlew(theta - theta0", 1, true)
	truthy(clampAt and slewAt and clampAt < slewAt, "ClubRigHeads: the tilt target not clamped to tiltMax before the slew")
end)

test("moments: dark from the gap beat until the drop, the heads already in the shape; lit in it on the drop", function()
	local lead = ClubRave.momentLead(MC)
	near(lead, MC.GapBeats, "the lead not the gap beat")
	for _, age in { -lead + 1e-6, -lead / 2, -1e-6 } do
		local st = momentAt(50, "Rave", age, ClubRave.CIRCLE)
		truthy(st.momentBlend == 1 and st.momentAge == 0 and not st.momentOn, "not moving into the shape at " .. age)
		for k = 1, NC do
			truthy(st.coneG[k] == 0 and not st.coneOn[k], "a beam lit before the drop at " .. age)
		end
	end
	truthy(momentAt(50, "Rave", -lead - 1e-6, ClubRave.CIRCLE).momentBlend == nil, "moving before the lead")
	local st = momentAt(50, "Rave", 0, ClubRave.CIRCLE)
	truthy(st.momentOn and st.momentAge == 0, "not lit on the drop")
	for k = 1, NC do
		truthy(st.coneOn[k] and st.coneG[k] >= MC.MomentBase, "a beam dark on the drop")
	end
	-- a drop with no gap beat: dark over the last MomentBlackBeats
	local attrs = attrsOf()
	attrs[ClubRave.CONE_PREFIX .. "GapBeats"] = 0
	local Q = assert(ClubRave.params(attrs))
	near(ClubRave.momentLead(Q.cones), MC.MomentBlackBeats, "no gap: the lead not MomentBlackBeats")
	local black = momentAt(50, "Rave", -MC.MomentBlackBeats / 2, ClubRave.FAN, Q)
	truthy(black.momentBlend == 1 and black.coneG[1] == 0, "no gap: not moving in black")
	truthy(momentAt(50, "Rave", -MC.MomentBlackBeats - 1e-6, ClubRave.FAN, Q).momentBlend == nil,
		"no gap: moving before the last half beat")
end)

test("moments: the fan sweeps the pit's length one head after another across it, and back the other way", function()
	-- the age each head's sweep crosses the pit's middle going and coming back, in the first lap
	local function crossings(k: number): (number, number)
		local go, back, age, dt = nil, nil, 0, LAP / 512
		local _, last = ClubRave.momentAim(MC, ClubRave.FAN, 0, bearing(k), LAP, SX, SZ)
		while age < LAP do
			age += dt
			local _, z = ClubRave.momentAim(MC, ClubRave.FAN, age, bearing(k), LAP, SX, SZ)
			truthy(math.abs(z - last) < MC.MomentRing * SZ, "head " .. k .. " jumps at " .. age)
			if last < 0 and z >= 0 then
				go = go or age
			elseif last >= 0 and z < 0 then
				back = back or age
			end
			last = z
		end
		return go, back
	end
	local order = {}
	for k = 1, NC do
		local x = ClubRave.momentAim(MC, ClubRave.FAN, 0, bearing(k), LAP, SX, SZ)
		local go, back = crossings(k)
		truthy(go and back and back > go, "head " .. k .. " not there and back in a lap")
		table.insert(order, { x = x, go = go, back = back })
	end
	table.sort(order, function(p, q)
		return p.x < q.x
	end)
	for i = 2, #order do
		if order[i].x > order[i - 1].x + 1e-9 then
			truthy(order[i].go > order[i - 1].go, "going: not west to east")
			truthy(order[i].back < order[i - 1].back, "coming back: not east to west")
		end
	end
end)

test("moments: the figure eight passes through the pit's middle and swings to both ends of its length", function()
	for k = 1, NC do
		local closest, lo, hi, age = math.huge, 0, 0, 0
		while age < LAP do
			local x, z = ClubRave.momentAim(MC, ClubRave.EIGHT, age, bearing(k), LAP, SX, SZ)
			closest = math.min(closest, math.sqrt(x * x + z * z))
			lo, hi = math.min(lo, z), math.max(hi, z)
			age += LAP / 1024
		end
		local far = MC.MomentRing * SZ
		truthy(closest < far / 64, "head " .. k .. " never crosses the middle")
		truthy(math.abs(lo + far) < far / 64 and math.abs(hi - far) < far / 64, "a loop short of the pit's ends")
	end
end)

test("moments: every cone on through one, pulsing to the flash peak each beat under the cap; the looks untouched outside", function()
	for _, level in LEVELS do
		local CL = P.cones.levels[level]
		local age = 0
		while age < MOMENT_LEN do
			local st = momentAt(50 + age * BEAT, level, age, ClubRave.CIRCLE)
			for k = 1, NC do
				truthy(st.coneOn[k], level .. ": place " .. k .. " off at " .. age)
				truthy(st.coneG[k] >= MC.MomentBase - 1e-9 and st.coneG[k] <= st.conePeak + 1e-9,
					level .. ": place " .. k .. " outside the base and the peak at " .. age)
				truthy(st.coneG[k] == st.coneG[1], level .. ": the cones apart at " .. age)
			end
			if st.b % MC.MomentPulse < 1e-9 then
				near(st.coneG[1], st.conePeak, level .. ": no pulse on the beat")
			end
			truthy(st.conePeak <= CL.Peak + 1e-9, level .. ": over the level's peak")
			age += 1 / 8
		end
	end
	-- a pulse at most FlashMaxRate a second: at a beat faster than the cap the pulses come every other beat
	local st = conesAt(50, "Event")
	st.beatLen = FASTEST / 2
	ClubRave.moment(st, P, NC, 1, ClubRave.CIRCLE, FASTEST, FACTOR)
	local fast = {}
	for _, b in { 0, 1 } do
		st.b = math.floor(st.b / 4) * 4 + b
		ClubRave.moment(st, P, NC, 1, ClubRave.CIRCLE, FASTEST, FACTOR)
		fast[b] = st.coneG[1]
	end
	truthy(math.abs(fast[0] - st.conePeak) < 1e-9 and fast[1] < st.conePeak, "a pulse each beat over the cap")
	-- outside a moment the cones are their looks', as without the moment
	for _, pos in { 31, 50, 77 } do
		local plain = conesAt(pos, "Rave")
		local with = momentAt(pos, "Rave", nil, nil)
		truthy(with.momentBlend == nil, "a blend outside a moment")
		for k = 1, NC do
			truthy(plain.coneG[k] == with.coneG[k] and plain.coneOn[k] == with.coneOn[k], "a look changed outside a moment")
		end
	end
end)

-- the Kit's own rave values
local KP = assert(ClubRave.params(CLIENT))

test("Kit's moments: the cones aim only in a moment (Aim off); the moment's speed share the real fixture's caps", function()
	local KC = KP.cones
	truthy(KC.Aim == false, "Kit.ClubLife.Rave.Cones.Aim: on")
	near(KC.MomentSpeed * Kit.Detail.HEAD_PAN_SPEED, KC.MomentPanSpeed, "MomentSpeed: not MomentPanSpeed over the pan cap")
	truthy(KC.MomentSpeed * Kit.Detail.HEAD_TILT_SPEED <= KC.MomentTiltSpeed + 1e-9, "MomentSpeed: over MomentTiltSpeed")
	truthy(KC.MomentBase > KC.Glow, "the moment's base under the glow")
	local peaks = 0
	for name, map in CLIENT do
		if string.sub(name, 1, 7) == "CueMap_" and map ~= "" then
			for _, m in ClubRave.moments(ClubCues.parse(map), false, KC, 0) do
				peaks += 1
			end
		end
	end
	truthy(peaks > 0, "no track with a peak drop")
end)

test("Kit's maps: every break runs into a build before its next drop, bursts in a break included", function()
	local checked = 0
	for name, map in CLIENT do
		if string.sub(name, 1, 7) == "CueMap_" and map ~= "" then
			local cues = ClubCues.parse(map)
			local sec = ClubRave.newSection()
			for i, c in cues do
				local nextDrop = nil
				for j = i + 1, #cues do
					if cues[j].kind == "drop" then
						nextDrop = cues[j]
						break
					end
				end
				if c.kind == "break" and nextDrop then
					-- just before the next drop, with no drop between: a build
					local between = false
					for j = i + 1, #cues do
						between = between or (cues[j].t < nextDrop.t and cues[j].kind == "break")
					end
					if not between then
						ClubRave.section(sec, cues, nextDrop.t - 1e-3, BEAT, P.RampBeats)
						truthy(sec.section == "build", name .. ": " .. sec.section .. " before the drop at " .. nextDrop.t)
						checked += 1
					end
				end
			end
		end
	end
	truthy(checked > 0, "no break checked")
end)

-- ---------------------------------------------------------------- the scripts on a mock rig
-- A small Roblox: instances with properties, children and attributes; every property and attribute write is logged as
-- "<frame> <writer> <path>.<name>=<value>" while a log is open; the writer is the script whose handler is running.
local log, writer, frame = nil, "-", 0
-- while on (withPoses), every BulkMoveTo is logged too, a line per part: "<frame> <writer> <path>.Pose=<its frame>"
local posesOn = false
local data = setmetatable({}, { __mode = "k" })
local Inst = {}
local ISA = {
	Part = { BasePart = true }, SpotLight = { Light = true }, SurfaceLight = { Light = true },
	Script = { BaseScript = true }, ModuleScript = {}, Model = {}, Folder = {}, Configuration = {},
}

local function fmt(v): string
	if type(v) == "number" then
		return string.format("%.17g", v)
	elseif type(v) == "table" and data[v] then
		return "@" .. data[v].name
	end
	return tostring(v)
end

-- a signal: its handlers in connection order; a connection's Disconnect marks its handler off, kept in place so the
-- handlers' positions hold, and every dispatch (play, the venue test's untagging) skips it, as Roblox's does
local function signal()
	local s = { handlers = {} }
	function s:Connect(fn)
		local handler = { fn = fn, writer = writer, off = false }
		table.insert(s.handlers, handler)
		return {
			Disconnect = function()
				handler.off = true
			end,
		}
	end
	return s
end

local methods = {}
local function new(class: string, name: string, parent: any?, props: { [string]: any }?)
	local o = setmetatable({}, Inst)
	data[o] = { class = class, name = name, parent = nil, children = {}, attrs = {}, props = props or {} }
	data[o].AttributeChanged = signal()
	data[o].DescendantAdded = signal()
	data[o].Destroying = signal()
	data[o].AncestryChanged = signal()
	data[o].ChildAdded = signal()
	if parent then
		o.Parent = parent
	end
	return o
end
local function path(o): string
	local d = data[o]
	return d.parent and path(d.parent) .. "." .. d.name or d.name
end
local function record(o, k, v)
	if log then
		table.insert(log, frame .. " " .. writer .. " " .. path(o) .. "." .. k .. "=" .. fmt(v))
	end
end
Inst.__index = function(o, k)
	local d = data[o]
	if methods[k] then
		return methods[k]
	elseif k == "Name" then
		return d.name
	elseif k == "ClassName" then
		return d.class
	elseif k == "Parent" then
		return d.parent
	elseif k == "AttributeChanged" or k == "DescendantAdded" or k == "Destroying" or k == "AncestryChanged"
		or k == "ChildAdded" then
		return d[k]
	elseif d.props[k] ~= nil then
		return d.props[k]
	end
	for _, c in d.children do
		if data[c].name == k then
			return c
		end
	end
	return nil
end
Inst.__newindex = function(o, k, v)
	local d = data[o]
	if k == "Parent" then
		if d.parent then
			local sib = data[d.parent].children
			table.remove(sib, table.find(sib, o))
		end
		d.parent = v
		if v then
			table.insert(data[v].children, o)
		end
		return
	end
	if k == "Name" then
		d.name = v
	end
	d.props[k] = v
	record(o, k, v)
end
Inst.__tostring = function(o)
	return path(o)
end
function methods.FindFirstChild(o, name)
	for _, c in data[o].children do
		if data[c].name == name then
			return c
		end
	end
	return nil
end
function methods.WaitForChild(o, name)
	return assert(methods.FindFirstChild(o, name), "WaitForChild: no " .. name .. " in " .. path(o))
end
function methods.GetChildren(o)
	return table.clone(data[o].children)
end
function methods.GetDescendants(o)
	local out = {}
	local function walk(x)
		for _, c in data[x].children do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(o)
	return out
end
function methods.IsA(o, class)
	local c = data[o].class
	return c == class or (ISA[c] and ISA[c][class]) == true or class == "Instance"
end
function methods.IsDescendantOf(o, a)
	local p = data[o].parent
	while p do
		if p == a then
			return true
		end
		p = data[p].parent
	end
	return false
end
function methods.FindFirstChildOfClass(o, class)
	for _, c in data[o].children do
		if data[c].class == class then
			return c
		end
	end
	return nil
end
function methods.FindFirstChildWhichIsA(o, class)
	for _, c in data[o].children do
		if methods.IsA(c, class) then
			return c
		end
	end
	return nil
end
function methods.GetAttribute(o, name)
	return data[o].attrs[name]
end
function methods.GetAttributes(o)
	return table.clone(data[o].attrs)
end
function methods.SetAttribute(o, name, v)
	data[o].attrs[name] = v
	if log then
		table.insert(log, frame .. " " .. writer .. " " .. path(o) .. "@" .. name .. "=" .. fmt(v))
	end
end
function methods.Emit() end
function methods.Clone(o)
	local d = data[o]
	return new(d.class, d.name, nil, table.clone(d.props))
end
function methods.Destroy(o)
	o.Parent = nil
end
function methods.Clear() end
function methods.GetSpectrum()
	return {}
end
-- an attribute or property set by the harness itself: not logged
local function put(o, k, v)
	data[o].props[k] = v
end

-- the datatypes the scripts use
local V3 = {}
V3.__index = function(v, k)
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		return setmetatable({ X = v.X / m, Y = v.Y / m, Z = v.Z / m }, V3)
	elseif k == "Lerp" then
		return function(a, b, t)
			return setmetatable({ X = a.X + (b.X - a.X) * t, Y = a.Y + (b.Y - a.Y) * t, Z = a.Z + (b.Z - a.Z) * t }, V3)
		end
	end
	return nil
end
local function v3(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end
V3.__add = function(a, b)
	return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V3.__sub = function(a, b)
	return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V3.__mul = function(a, b)
	if type(a) == "number" then
		a, b = b, a
	end
	return v3(a.X * b, a.Y * b, a.Z * b)
end
V3.__div = function(a, b)
	return v3(a.X / b, a.Y / b, a.Z / b)
end
V3.__eq = function(a, b)
	return a.X == b.X and a.Y == b.Y and a.Z == b.Z
end
V3.__tostring = function(v)
	return string.format("(%.17g,%.17g,%.17g)", v.X, v.Y, v.Z)
end
local Vector3 = { new = v3, zero = v3(0, 0, 0) }
-- a CFrame with no turn (the mock's lenses face +X): enough for the lasers, for ClubRig's head loop and for the heads'
-- writes (their turns are dropped: CFrame.Angles is no turn, and a frame times a frame adds their positions; the tests
-- read the heads' levels and the bus, never their angles)
local CF = {}
CF.__index = {
	VectorToWorldSpace = function(_, v)
		return v
	end,
	VectorToObjectSpace = function(_, v)
		return v
	end,
}
CF.__mul = function(cf, v)
	if getmetatable(v) == CF then
		return setmetatable({ Position = cf.Position + v.Position }, CF)
	end
	return cf.Position + v
end
CF.__tostring = function(cf)
	return "CF" .. tostring(cf.Position)
end
local function cframe(p)
	return setmetatable({ Position = p }, CF)
end
CF.__index.ToObjectSpace = function(a, b)
	return cframe(b.Position - a.Position)
end
-- the mock's lights face +X
Vector3.FromNormalId = function()
	return v3(1, 0, 0)
end
local C3 = {}
C3.__index = {
	Lerp = function(a, b, t)
		return setmetatable({ R = a.R + (b.R - a.R) * t, G = a.G + (b.G - a.G) * t, B = a.B + (b.B - a.B) * t }, C3)
	end,
}
C3.__eq = function(a, b)
	return a.R == b.R and a.G == b.G and a.B == b.B
end
C3.__tostring = function(c)
	return string.format("RGB(%.17g,%.17g,%.17g)", c.R, c.G, c.B)
end
local function color(r, g, b)
	return setmetatable({ R = r, G = g, B = b }, C3)
end
local seqMeta = {
	__tostring = function(s)
		return s.text
	end,
}
local NumberSequence = {
	new = function(a, b)
		if type(a) == "table" then
			-- keypoints (the mock's are their values)
			local parts = {}
			for _, v in a do
				table.insert(parts, fmt(v))
			end
			return setmetatable({ text = "NS(" .. table.concat(parts, ",") .. ")" }, seqMeta)
		end
		return setmetatable({ text = "NS(" .. fmt(a) .. "," .. fmt(b or a) .. ")", value = a }, seqMeta)
	end,
}
local ColorSequence = {
	new = function(c)
		return setmetatable({ text = "CS" .. tostring(c), color = c }, seqMeta)
	end,
}

-- one world: workspace's Dalbit.Building with the Rig (its ClubRig script and parts), ReplicatedStorage (ClubLife with
-- Kit's client values, SkySync, DalbitClub with the modules and RaveRig), the local player
local TRACK_CLUB = Kit.Sound.Playlists.Eclipse[1]
local TRACK_HARD = Kit.Sound.Party.Eclipse[1]
local TEST_MAP = "4 drop, 14 break, 18 build, 22 drop, 32 break"
local RIG_ATTRS = {
	PanSpeed = 90, TiltSpeed = 90, SpeedMin = 0.3, TiltMax = 60, ScanPeriod = 7, ScanRatio = 1.3, SpreadMin = 0.4,
	VipPeriod = 20, HeadMin = 0.2, HeadFlash = 1, HeadBrightness = 3, White = color(1, 1, 1),
	LensWhite = color(1, 1, 1), WashA = color(0.5, 0, 1), WashB = color(0, 0, 1), LensA = color(0.6, 0.1, 1),
	LensB = color(0.1, 0.1, 1), WashAngle = 90, WashRange = 20, WashLevel = 0.3, WashLens = 0.2, BurstAngle = 30,
	CoreTurn = 6, CoreSharp = 4, PhraseMin = 16, PhraseMax = 32, WashFade = 2, BeamT = 0.6, BeamGlowT = 0.8,
	BeamGlowW = 2, BeamClear = 6, LensR = 0.3, HazeBrightness = 1, BeamCoreW = 1, HazeBurst = 0.5, BeamSoft = 0.3,
	BeamSwell = 0.6, BeamEase = 1, ParBrightness = 2, BeamCapLength = 20, BeamFadeSteps = 8,
	FlashMaxRate = Kit.Detail.FLASH_MAX_RATE, FlashOn = Kit.Detail.FLASH_ON, StrobeBrightness = 5, LevelSmooth = 0.1,
	PeakFall = 0.1, Quiet = 0.01, DropFast = 0.2, DropSlow = 3, DropRatio = 1.6, DropTime = 1, DropCooldown = 8,
	Dim = Kit.Detail.LED_DIM, LedMode = 8, LedWave = 2, LedBrightness = 1, LaserFan = Kit.Detail.LASER_FAN,
	LaserTilt = Kit.Detail.LASER_TILT, LaserTiltPeriod = 9, LaserRise = 2, LaserMax = 60, LaserMinY = 5,
	LaserSweep = Kit.Detail.LASER_SWEEP, LaserPeriod = 5, GlassChase = 3, MotionSmooth = 2, LedSmooth = 0.5,
	HeadEase = 0.2, ClockResync = 5, LedBase = 0.15, LedKnee = 0.6, LedPeak = 0.5, HeadRange = 30,
	LeakBrightness = 1, PitMin = v3(-19, -2, -36), PitMax = v3(19, -2, 36), GlowMin = Kit.Detail.HALO_GLOW_MIN,
	LevelLo = 0.05, LevelHi = 0.2, SwellTau = 4, CoronaGlow = Kit.Detail.CORONA_GLOW, CoronaBrightness = 1,
	LaserFade = 1, LaserT = Kit.Detail.LASER_T, BurstRatio = 1.3, BurstSwell = 0.5, BurstHold = 4, BurstCool = 8,
}

-- the loop's built colour (the LED white), one object, so a restore is checked by identity; the lasers' built blue, and
-- their lenses' (the build's ClubBlue, the rig's LensB)
local LED_WHITE = color(1, 1, 1)
local BUILT_BLUE = ColorSequence.new(color(0.1, 0.25, 1))
local BUILT_LENS = RIG_ATTRS.LensB

-- RaveShow, its show's scene the given one (a scene, or a function of the song time; nil: the plan's), so a run picks
-- the room's scene
local function sceneShow(scene)
	if scene == nil then
		return RaveShow
	end
	return setmetatable({
		new = function(deps)
			local built = RaveShow.new(deps)
			if built.ok then
				built.value.sceneAt = function(_, t)
					return if type(scene) == "function" then scene(t) else scene
				end
			end
			return built
		end,
	}, { __index = RaveShow })
end
-- RaveRigRoom, with frames (fake(h, c) -> lasers?, arch?) fed through its seam in place of the generators' after each
-- step (nil: the module as it is)
local function roomModule(frames)
	if frames == nil then
		return RaveRigRoom
	end
	return setmetatable({
		step = function(h, ctx, c, ...)
			RaveRigRoom.step(h, ctx, c, ...)
			local lasers, arch = frames(h, c)
			RaveRigRoom.feed(h, c, lasers, arch)
		end,
	}, { __index = RaveRigRoom })
end

-- Kit with Kit.ClubLife.Show's fields overridden (every other value the repo's)
local function withShow(fields: { [string]: any })
	local show = setmetatable(table.clone(fields), { __index = Kit.ClubLife.Show })
	local life = setmetatable({ Show = show }, { __index = Kit.ClubLife })
	-- the ECLIPSE venue's Show is Kit.ClubLife.Show (one table, two names), so the venue runner reads the same
	local eclipse = setmetatable({ Show = show }, { __index = Kit.ShowVenues[VenueNames.Default] })
	local venues = setmetatable({ [VenueNames.Default] = eclipse }, { __index = Kit.ShowVenues })
	return setmetatable({ ClubLife = life, ShowVenues = venues }, { __index = Kit })
end
-- the room's families (brief 41 item 20) off and on: the runs of today's code take them off
local ROOM_OFF = table.freeze({ Lasers = false, Loop = false })
local ROOM_ON = table.freeze({ Lasers = true, Loop = true })
local KIT_TODAY = withShow({ Families = ROOM_OFF })
-- the VIP inlay's tiles in a world with opts.room: the Build's tiles 1 to ROOM_TILES, in that child order unless
-- opts.tiles lists the Build's numbers in child order
local ROOM_TILES = 3
-- the Build's VIP tile k's centre (Club.vipDanceFloor's grid: columns outside, rows inside), in world X and Z
local function tileAt(k: number)
	local r, s, n = Plan.CLUB_VIP_DANCE, Plan.VIP_DANCE_TILE, Plan.VIP_DANCE_TILES
	local column, row = (k - 1) // n[2], (k - 1) % n[2]
	return v3(r[1] + (column + 0.5) * s, 0, -(r[2] + (row + 0.5) * s))
end

local function world(opts)
	local w = { handlers = {}, deferred = {}, time = 0 }
	local game = new("DataModel", "game")
	local ws = new("Workspace", "Workspace", game)
	function methods.GetServerTimeNow()
		return w.time
	end
	function methods.Raycast()
		return nil
	end
	function methods.BulkMoveTo(_, parts, frames)
		if posesOn and log then
			for i, p in parts do
				table.insert(log, frame .. " " .. writer .. " " .. path(p) .. ".Pose=" .. tostring(frames[i]))
			end
		end
	end
	function methods.GetPlayers()
		return {}
	end
	local rs = new("ReplicatedStorage", "ReplicatedStorage", game)
	local players = new("Players", "Players", game)
	local lp = new("Player", "LocalPlayer", players)
	put(players, "LocalPlayer", lp)
	local runService = new("RunService", "RunService", game)
	local rendered = signal()
	put(runService, "RenderStepped", rendered)
	w.rendered = rendered
	-- CollectionService: the instances by tag (w.tagged, which a test fills before RaveRig runs) and one added and one
	-- removed signal for every tag (the tests use one tag, VenueNames.Tag.Rig)
	local collection = new("CollectionService", "CollectionService", game)
	w.tagged, w.tagAdded, w.tagRemoved = {}, signal(), signal()
	function methods.GetTagged(_, tag)
		return table.clone(w.tagged[tag] or {})
	end
	function methods.GetInstanceAddedSignal()
		return w.tagAdded
	end
	function methods.GetInstanceRemovedSignal()
		return w.tagRemoved
	end
	-- the warnings the scripts give (a list a test reads)
	w.warns = {}
	local services =
		{ RunService = runService, ReplicatedStorage = rs, Players = players, CollectionService = collection }
	function methods.GetService(_, name)
		return assert(services[name], "GetService " .. name)
	end
	-- ClubLife: Kit's client values, the test's maps and tempo
	local life = new("Configuration", "ClubLife", rs)
	for k, v in CLIENT do
		-- Kit's colours (the shim's plain tables) as the mock's Color3
		data[life].attrs[k] = type(v) == "table" and v.R and color(v.R, v.G, v.B) or v
	end
	-- the club's box (ClubLife.server's), round the mock's pit, for the silhouette haze's field
	data[life].attrs.ClubMin, data[life].attrs.ClubMax = v3(-60, -2, -80), v3(60, 18, 80)
	-- the cones' bus is the module's, shared by every world: none carried over from the last
	ClubRave.bus.active = false
	for _, t in { ClubRave.bus.heads, ClubRave.bus.aim, ClubRave.bus.headWhite, ClubRave.bus.pars, ClubRave.bus.parWhite } do
		table.clear(t)
	end
	-- the room's families (brief 41 item 20), nil: ClubRig's own
	local bus0 = ClubRave.bus
	bus0.strobe, bus0.wash, bus0.led, bus0.vip, bus0.haze = nil, nil, nil, nil, nil
	-- with opts.conesOff, Kit's Cones.Enabled switch off
	if opts.conesOff then
		data[life].attrs[ClubRave.CONE_PREFIX .. "Enabled"] = false
	end
	data[life].attrs["CueMap_" .. TRACK_CLUB] = TEST_MAP
	data[life].attrs["CueMap_" .. TRACK_HARD] = TEST_MAP
	if opts.tempo then
		data[life].attrs["Tempo_" .. TRACK_HARD] = opts.tempo
		data[life].attrs["Tempo_" .. TRACK_CLUB] = opts.tempo
	end
	local sky = new("Configuration", "SkySync", rs)
	data[sky].attrs.Event = opts.event == true
	data[lp].attrs[CLIENT.ReduceMotion] = opts.calm == true
	local club = new("Folder", "DalbitClub", rs)
	-- with opts.violet, HaloShow's violet is at least that (so the colour runs whatever its patterns give)
	local haloModule = HaloShow
	if opts.violet then
		haloModule = {
			RINGS = HaloShow.RINGS,
			params = HaloShow.params,
			glow = function(...)
				local g, v = HaloShow.glow(...)
				return g, math.max(v or 0, opts.violet)
			end,
		}
	end
	for name, m in {
		ClubCues = ClubCues,
		ClubRave = ClubRave,
		HaloShow = haloModule,
		ConePlaces = ConePlaces,
		RigCache = RigCache,
		RaveRigNames = RaveRigNames,
		ClubFixtures = ClubFixtures,
		ClubLightsNames = ClubLightsNames,
		ClubNames = ClubNames,
		ClubWarn = ClubWarn,
		InlayTiles = InlayTiles,
		RaveShow = sceneShow(opts.scene),
		RaveHeadCues = RaveHeadCues,
		EclipseManifest = EclipseManifest,
		EclipseRoom = EclipseRoom,
		VenueTrack = VenueTrack,
		PreparedTracks = PreparedTracks,
		EclipseShow = EclipseShow,
		EclipseShowNames = EclipseShowNames,
		RaveRigRoom = roomModule(opts.frames),
		RoomLights = RoomLights,
		RaveNames = RaveNames,
		RoomHaze = RoomHaze,
		RoomBus = RoomBus,
		VenueNames = VenueNames,
		VenueRigs = VenueRigs,
		RaveBuses = RaveBuses,
		StepTint = StepTint,
		VenueShow = VenueShow,
		VenueShows = VenueShows,
		VenueStep = VenueStep,
		VenueBeams = VenueBeams,
		-- the session for a rig with no ClubRig (the stadium's); every rig here carries ClubRig, so RaveRig never
		-- starts it, and a start fails the test
		VenueRigSession = {
			start = function()
				error("RaveRig started VenueRigSession for a rig carrying ClubRig")
			end,
		},
		-- the venue plan finder; no rig here names a Plan (every venue runs on the house Plan), so a lookup fails the test
		VenuePlans = {
			find = function()
				error("RaveRig looked up a venue plan module")
			end,
		},
	} do
		local ms = new("ModuleScript", name, club)
		data[ms].module = m
	end
	-- RaveRig's parts and ClubRig's, from their sources (run in the mock's globals on their first require)
	for k, name in RAVE_PARTS do
		local ms = new("ModuleScript", name, club)
		data[ms].source, data[ms].sourceName = partSrcs[k], name
	end
	for k, name in CLUB_PARTS do
		local ms = new("ModuleScript", name, club)
		data[ms].source, data[ms].sourceName = clubPartSrcs[k], name
	end
	-- the show core's logged analyses (RaveRig builds the heads' show from them with Kit.ClubLife.Show.Heads)
	local showFolder = new("Folder", "Show", club)
	data[new("ModuleScript", "TrackData", showFolder)].module = TrackData
	-- the room generators' types (LaserAims requires them for its room frames)
	data[new("ModuleScript", "RoomTypes", showFolder)].module = RoomTypes
	-- the show core's types (RaveRigVenue requires them for the session's records)
	data[new("ModuleScript", "ShowTypes", showFolder)].module = ShowTypes
	-- the sound system's names (RaveRig reads the set's Track by them)
	data[new("ModuleScript", "SoundNames", new("Folder", "DalbitSound", rs))].module = SoundNames
	-- the build's names (ClubRig reads the rig's parts and attributes by BuildNames.Rig)
	local shared = new("Folder", "DalbitShared", rs)
	data[new("ModuleScript", "BuildNames", shared)].module = BuildNames
	-- the place's names (RaveRig finds a venue's Plan module in the shared folder PlaceNames.Shared names)
	data[new("ModuleScript", "PlaceNames", shared)].module = PlaceNames
	-- Kit and Plan (RaveRig reads Kit.ClubLife.Show.Heads and .Families; with opts.kit, that Kit in place of the repo's
	-- with the room's families off)
	data[new("ModuleScript", "Kit", shared)].module = opts.kit or KIT_TODAY
	data[new("ModuleScript", "Plan", shared)].module = Plan
	data[new("ModuleScript", "Scope", shared)].module = Scope
	-- the rig
	local building = new("Folder", "Building", new("Folder", "Dalbit", ws))
	local rig = new("Model", "Rig", new("Folder", "Eclipse", building))
	local headsFolder = new("Folder", "Heads", rig)
	-- with opts.floods, Kit's floods alone (the last heads by number, so here every one), each lit and showing its
	-- beams as built (their attachments at the lens, as a head's, so with Kit's cones on they run as heads), and the
	-- DJ front light
	if opts.floods then
		for i = 1, CLIENT.RaveCone_Floods do
			local pan = new("Model", "Pan", new("Model", "Head_" .. i, headsFolder))
			local tilt = new("Model", "Tilt", pan)
			data[pan].attrs.Pivot = cframe(v3(4 * i, 14, 0))
			data[tilt].attrs.Pivot = cframe(v3(4 * i, 13, 0))
			local lens = new("Part", "Lens", tilt, { CFrame = cframe(v3(4 * i, 12, 0)), Transparency = 0 })
			new("SpotLight", "SpotLight", lens, { Enabled = true, Brightness = 3 })
			new("Attachment", "Origin", lens, { Position = v3(0, 0, 0) })
			new("Attachment", "End", lens, { Position = v3(0, 0, 0) })
			new("Beam", "Core", lens, { Enabled = true })
			new("Beam", "Glow", lens, { Enabled = true })
		end
	end
	-- with opts.heads, a head at each of its plan places (x, z) for ClubRig and RaveRig both: Pan and Tilt pivots, a
	-- lens with its light and its beams
	for i, q in opts.heads or {} do
		local pan = new("Model", "Pan", new("Model", "Head_" .. i, headsFolder))
		local tilt = new("Model", "Tilt", pan)
		data[pan].attrs.Pivot = cframe(v3(q[1], 14, q[2]))
		data[tilt].attrs.Pivot = cframe(v3(q[1], 13, q[2]))
		local lens = new("Part", "Lens", tilt, { CFrame = cframe(v3(q[1], 12, q[2])), Transparency = 0 })
		new("SpotLight", "SpotLight", lens, { Brightness = 0 })
		new("Attachment", "Origin", lens, { Position = v3(0, 0, 0) })
		new("Attachment", "End", lens, { Position = v3(0, 0, 0) })
		new("Beam", "Core", lens, { Enabled = false })
		new("Beam", "Glow", lens, { Enabled = false })
	end
	local strobes = new("Model", "Strobes", rig)
	for i = 1, 2 do
		local lens = new("Part", "Lens", new("Model", "Strobe_" .. i, strobes), { Transparency = 0.85 })
		new("SpotLight", "SpotLight", lens, { Brightness = 0 })
	end
	local lasers = new("Model", "Lasers", rig)
	for i = 1, 2 do
		local lens = new("Part", "Lens", new("Model", "Laser_" .. i, lasers), { CFrame = cframe(v3(10 * i, 8, 0)),
			Color = BUILT_LENS, Transparency = 0 })
		local origin = new("Attachment", "Origin", lens, { Position = v3(0.05, 0, 0) })
		for k = 1, 7 do
			local target = new("Attachment", "Target", lens, { Position = v3(10, 1, 0) })
			data[target].attrs.Index = k
			new("Beam", "Beam", lens, { Attachment0 = origin, Attachment1 = target, Width0 = 0.05, Width1 = 0.05,
				Enabled = false, Brightness = 1, Color = BUILT_BLUE })
		end
	end
	local wall = new("Model", "LedWall", rig)
	data[wall].attrs.Cols, data[wall].attrs.Rows = 2, 1
	for col = 1, 2 do
		local p = new("Part", "Panel", wall)
		data[p].attrs.Col, data[p].attrs.Row = col, 1
	end
	new("SurfaceLight", "Light", new("Part", "LedBacking", wall))
	local glassLines = new("Model", "GlassLines", rig)
	for k = 1, 2 do
		data[new("Part", "Line", glassLines)].attrs.Order = k
	end
	local halo = new("Model", "Halo", rig)
	for r, radius in { 15, 8 } do
		local ring = new("Model", "Ring_" .. r, halo)
		for k = 0, 7 do
			local a = k * math.pi / 4
			new("Part", "Glow", ring, { Position = v3(radius * math.cos(a), 13, -radius * math.sin(a)),
				Color = LED_WHITE })
			new("Part", "Band", ring, { Position = v3(radius * math.cos(a), 13, -radius * math.sin(a)) })
		end
	end
	local corona = new("Model", "Corona", rig)
	for k = 0, 7 do
		local a = k * math.pi / 4
		new("Part", "Glow", corona, { Position = v3(19 * math.cos(a), 16, -19 * math.sin(a)), Color = LED_WHITE })
	end
	for k = 0, 1 do
		local carrier = new("Part", "Carrier", corona, { Position = v3(19 * math.cos(k * math.pi), 16, 0) })
		new("SurfaceLight", "Light", carrier, { Color = LED_WHITE })
	end
	local washModel = new("Model", "Wash", rig)
	-- the column over the pit: the haze's box, which the accent's patches drift through
	local hazeBox = new("Part", "HazeWash", washModel, { Position = v3(0, 6, 0), Size = v3(24, 8, 40) })
	new("ParticleEmitter", "Haze", hazeBox, { Rate = 4, Lifetime = { Max = 6 }, Enabled = false })
	-- the white mist round it (17o)
	local mistBox = new("Part", "HazeWash", washModel, { Position = v3(0, 4, 50), Size = v3(40, 4, 20) })
	new("ParticleEmitter", "Mist", mistBox, { Rate = 1, Brightness = 0.5, Color = ColorSequence.new(LED_WHITE),
		Enabled = true })
	local pars = new("Model", "Pars", rig)
	-- three pars across the rig: either side of its middle line and on it (the cones' chase and mirror)
	for i, z in { -12, 12, 0 } do
		new("SpotLight", "SpotLight", new("Part", "Lens", new("Model", "Par_" .. i, pars), { Position = v3(0, 12, z) }))
	end
	-- the ClubRig script and the set's player
	local cs = new("Script", "ClubRig", rig)
	for k, v in RIG_ATTRS do
		data[cs].attrs[k] = v
	end
	data[rig].attrs.Cue = opts.cue
	local music = new("AudioPlayer", "Music", nil, { TimePosition = 0, PlaybackSpeed = 1 })
	data[music].attrs.Track = opts.track
	new("ObjectValue", "Music", cs, { Value = music })
	-- with opts.room, the door's leak (its light) and the VIP inlay (ROOM_TILES tiles), which stream in (else absent)
	local leak = nil
	if opts.room then
		leak = new("Part", "DoorLeak", rig, { Transparency = 0.85 })
		new("SurfaceLight", "Light", leak, { Brightness = 0 })
		local inlay = new("Model", "VipDance", rig)
		local order = opts.tiles
		if order == nil then
			order = {}
			for k = 1, ROOM_TILES do
				order[k] = k
			end
		end
		for _, k in order do
			new("Part", "DanceTile", inlay, { Transparency = 0.85, Position = tileAt(k) })
		end
		new("ObjectValue", "VipDance", cs, { Value = inlay })
	end
	new("ObjectValue", "Door", cs, { Value = leak })
	if opts.floods then
		w.dj = new("SurfaceLight", "DjFront", new("Part", "Console", rig), { Brightness = 1, Color = LED_WHITE })
		new("ObjectValue", "DjLight", cs, { Value = w.dj })
	end
	local raveScript = new("Script", "RaveRig", club)
	w.game, w.ws, w.rig, w.music, w.life, w.sky, w.lp, w.club = game, ws, rig, music, life, sky, lp, club
	w.scripts = { ClubRig = cs, RaveRig = raveScript }
	w.analyzers = {}
	if opts.angles then
		w.angles = function(x, y, z)
			return cframe(v3(x, y, z))
		end
	end
	return w
end

-- the mock's globals in world w for the script or module s: its string requires resolve from s's parent, and a module
-- with a source (one of RAVE_PARTS) runs in the same globals, as s's sibling, on its first require
local envFor
envFor = function(w, s)
	return setmetatable({
		game = w.game, workspace = w.ws, script = s,
		require = function(m)
			-- a string require ("./Name" a sibling, "../Folder/Name" one in the parent's folder), as Roblox's
			if type(m) == "string" then
				local at = s.Parent
				for part in string.gmatch(m, "[^/]+") do
					if part == ".." then
						at = data[at].parent
					elseif part ~= "." then
						at = methods.FindFirstChild(at, part)
					end
				end
				m = at
			end
			local d = data[m]
			if d ~= nil and d.module == nil and d.source ~= nil then
				local f = assert(loadstring(d.source, d.sourceName))
				setfenv(f, envFor(w, m))
				d.module = f()
			end
			return assert(d and d.module, "require " .. tostring(m))
		end,
		Instance = {
			new = function(class)
				local o = new(class, class)
				if class == "AudioAnalyzer" then
					put(o, "RmsLevel", 0)
					table.insert(w.analyzers, o)
				end
				return o
			end,
		},
		Vector3 = Vector3, Color3 = { new = color }, NumberSequence = NumberSequence, ColorSequence = ColorSequence,
		CFrame = {
			new = cframe,
			-- no turn, or with w.angles (opts.angles) the angles as a position, so a pose's writes carry its turns
			Angles = w.angles or function()
				return cframe(Vector3.zero)
			end,
		},
		NumberSequenceKeypoint = {
			new = function(_, v)
				return v
			end,
		},
		RaycastParams = {
			new = function()
				return {}
			end,
		},
		Enum = enumProxy("Enum"),
		task = {
			defer = function(fn, ...)
				local args = table.pack(...)
				table.insert(w.deferred, {
					fn = function()
						fn(table.unpack(args, 1, args.n))
					end,
					writer = writer,
				})
			end,
			-- a yield is no wait offline: the deferred work runs on to its end
			wait = function() end,
		},
		warn = function(message)
			table.insert(w.warns, tostring(message))
		end,
	}, { __index = _G })
end

-- This calibration uses the shipping loader and data, not a mocked numerical payload.
test(IMPORT_CHECK, function()
	local w = world({ track = TRACK_CLUB })
	local env = envFor(w, w.scripts.RaveRig)
	local facade = env.require("./PreparedTracks")
	truthy(facade == PreparedTracks, "the real loader is not registered in the mock")
	local venue = env.require("./RaveRigVenue")
	truthy(type(venue.start) == "function", "the sourced venue dependency chain failed")
	local payload = facade.get(Kit.ShowVenues[VenueNames.Default].Id, TRACK_CLUB)
	truthy(payload ~= nil and payload.trackKey == TRACK_CLUB, "the real shipping track did not load")
	truthy(table.isfrozen(payload) and table.isfrozen(payload.scenes), "published numerics are not immutable")
	truthy(next(payload.scenes) ~= nil, "published numerical scenes are empty")
end)

-- a script's source run in world w as `name`, its handlers labelled with it
local function run(w, name: string, src: string)
	local f = assert(loadstring(src, name))
	setfenv(f, envFor(w, w.scripts[name]))
	writer = name
	f()
	writer = "-"
end

-- the music's level at time t: a kick each beat at 120 BPM over a slow swell, the same in every run
local function level(t: number): number
	local kick = (t * 2) % 1 < 0.08 and 0.25 or 0
	return 0.08 + 0.06 * (1 + math.sin(t / 3)) + kick
end

-- plays world w for `seconds` at 60 frames a second from frame `from` (the music's TimePosition with it), the connected
-- handlers in their connection order (or reversed), then the deferred work; `each(frame)` runs before each frame if
-- given
local DT = 1 / 60
local function play(w, from: number, frames: number, reversed: boolean?, each: ((number) -> ())?)
	for f = from, from + frames - 1 do
		frame = f
		w.time = f * DT
		put(w.music, "TimePosition", f * DT)
		for _, a in w.analyzers do
			put(a, "RmsLevel", level(f * DT))
		end
		if each then
			each(f)
		end
		local hs = w.rendered.handlers
		local n = #hs
		for k = 1, n do
			local h = hs[reversed and n + 1 - k or k]
			if not h.off then
				writer = h.writer
				h.fn(DT)
			end
		end
		local queue = w.deferred
		w.deferred = {}
		for _, d in queue do
			writer = d.writer
			d.fn()
		end
		writer = "-"
	end
end

local FRAMES = 40 * 60

-- every write of a run: today's ClubRig alone, or the hooked ClubRig with RaveRig
local function writes(opts, scripts: { string }, reversed: boolean?)
	local w = world(opts)
	for _, name in scripts do
		-- today's ClubRig (Base), PREV's (Prev) and SPLIT's (Split) run as the ClubRig script
		local src = name == "Base" and baseSrc
			or name == "Prev" and prevSrc
			or name == "Split" and splitSrc
			or name == "ClubRig" and rigSrc
			or raveSrc
		local asClubRig = name == "Base" or name == "Prev" or name == "Split"
		run(w, asClubRig and "ClubRig" or name, src)
	end
	log = {}
	play(w, 0, FRAMES, reversed)
	local out = log
	log = nil
	return out, w
end
-- today's ClubRig alone, under ClubRig's name, so its log lines read the same
local function baseWrites(opts)
	local w = world(opts)
	run(w, "ClubRig", baseSrc)
	log = {}
	play(w, 0, FRAMES)
	local out = log
	log = nil
	return out
end

-- the lines off the pit's haze (the Wash model: its emitters and the accent's patches), which the silhouette haze
-- (brief 18 item 50) runs at Density times today's rate at every level
local function offHaze(lines: { string }): { string }
	local out = {}
	for _, line in lines do
		-- (a patch's writes before it is parented read from its own name)
		local target = string.match(line, "^%d+ %S+ ([^=]+)=") or ""
		if not (string.find(target, "%.Wash%.") or string.find(target, "^Haze%a+%.")) then
			table.insert(out, line)
		end
	end
	return out
end
-- the lines off the wash colour ClubRig publishes for the glowsticks (brief 27: ClubLife's StickWashAttribute)
local function offStick(lines: { string }): { string }
	local out = {}
	local mark = "%.ClubLife@" .. Kit.ClubLife.StickWashAttribute .. "$"
	for _, line in lines do
		if not string.find(string.match(line, "^%d+ %S+ ([^=]+)=") or "", mark) then
			table.insert(out, line)
		end
	end
	return out
end
-- the lines off the laser lenses' transparency, which ClubRig's hook writes with their beams (brief 19 item 12)
local function offLens(lines: { string }): { string }
	local out = {}
	for _, line in lines do
		if not string.find(string.match(line, "^%d+ %S+ ([^=]+)=") or "", "%.Lasers%.[^%.]+%.Lens%.Transparency$") then
			table.insert(out, line)
		end
	end
	return out
end
-- the haze emitter's writes in a log, keyed by frame and property ("<frame> <prop>"), the patches' aside
local function hazeWrites(lines: { string }): { [string]: string }
	local out = {}
	for _, line in lines do
		local f, prop, v = string.match(line, "^(%d+) %S+ [^=]*%.Wash%.HazeWash%.Haze%.(%a+)=(.*)$")
		if f then
			out[f .. " " .. prop] = v
		end
	end
	return out
end

local function sameLogs(a: { string }, b: { string }, what: string)
	for i = 1, math.max(#a, #b) do
		if a[i] ~= b[i] then
			error(what .. ": first difference at write " .. i .. ": '" .. tostring(a[i]) .. "' vs '" .. tostring(b[i])
				.. "'", 2)
		end
	end
end

-- Kit with Kit.ClubLife.Show.Heads set to on (true: the heads through the show core, RaveShow; false: RaveRig's own
-- cone maths), the room's families off
local function withHeads(on)
	return withShow({ Heads = on, Families = ROOM_OFF })
end

test("Normal: reduce motion and staff cues write exactly what today's ClubRig writes, with RaveRig running", function()
	for _, opts in {
		{ track = TRACK_CLUB, calm = true },
		{ track = TRACK_CLUB, tempo = 128, calm = true },
		{ track = TRACK_HARD, calm = true },
		{ track = TRACK_CLUB, event = true, calm = true },
		{ track = TRACK_CLUB, cue = "Scan" },
		{ track = TRACK_HARD, cue = "Hold" },
		-- every show family switch off: Off and Strobe Normal, as Scan and Hold
		{ track = TRACK_HARD, event = true, cue = "Strobe", kit = withHeads(false) },
		{ track = TRACK_HARD, cue = "Off", kit = withHeads(false) },
		{ track = TRACK_CLUB, tempo = 128, cue = "Strobe", kit = withHeads(false) },
		-- a switch on: reduce motion keeps Normal under the leases
		{ track = TRACK_HARD, cue = "Strobe", calm = true, kit = withHeads(true) },
		{ track = TRACK_HARD, cue = "Off", calm = true, kit = withHeads(true) },
		-- and Scan and Hold (no lease)
		{ track = TRACK_HARD, cue = "Scan", kit = withHeads(true) },
		{ track = TRACK_HARD, cue = "Hold", kit = withHeads(true) },
	} do
		local what = (opts.track or "-") .. (opts.tempo and " tempo" or "") .. (opts.event and " event" or "")
			.. (opts.calm and " calm" or "") .. (opts.cue and " " .. opts.cue or "")
			.. (opts.kit and (if opts.kit.ClubLife.Show.Heads then " shows" else " no shows") or "")
		local base = baseWrites(opts)
		truthy(#base > 0, "the base wrote nothing")
		local lines = writes(opts, { "ClubRig", "RaveRig" })
		sameLogs(offStick(offLens(offHaze(lines))), offHaze(base), what)
		sameLogs(offStick(offLens(offHaze(writes(opts, { "ClubRig", "RaveRig" }, true)))), offHaze(base),
			what .. ", handlers reversed")
		-- the pit's haze: today's, its rate Base of today's and its glow Glow of today's, and no patch lit
		local was, now = hazeWrites(base), hazeWrites(lines)
		for key, v in was do
			if string.find(key, " Rate$") then
				near(tonumber(now[key]), tonumber(v) * CLIENT.RaveHaze_Base, what .. ": haze rate at " .. key)
			elseif string.find(key, " Brightness$") then
				near(tonumber(now[key]), tonumber(v) * CLIENT.RaveHaze_Glow, what .. ": haze glow at " .. key)
			else
				truthy(now[key] == v, what .. ": haze " .. key .. " " .. tostring(now[key]) .. " vs " .. v)
			end
		end
		for _, line in lines do
			local rate = string.match(line, "%.HazePatch%.Rate=(.*)$")
			truthy(not rate or tonumber(rate) == 0, what .. ": a patch lit at Normal: " .. line)
		end
	end
end)

-- per frame, the properties each writer set (attributes aside)
local function byFrame(lines: { string })
	local frames = {}
	for _, line in lines do
		local f, who, target = string.match(line, "^(%d+) (%S+) ([^=]+)=")
		if not string.find(target, "@") then
			frames[f] = frames[f] or {}
			frames[f][target] = frames[f][target] or {}
			frames[f][target][who] = true
		end
	end
	return frames
end

test("Rave with the hook: RaveRig drives the lasers and the loop once ClubRig yields; never both in a frame", function()
	for _, reversed in { false, true } do
		for _, opts in { { track = TRACK_HARD }, { track = TRACK_HARD, tempo = 120 }, { track = TRACK_CLUB, event = true } } do
			local lines, w = writes(opts, { "ClubRig", "RaveRig" }, reversed)
			local raveLoop, raveBeam = 0, 0
			for f, targets in byFrame(lines) do
				for target, who in targets do
					truthy(not (who.ClubRig and who.RaveRig), "frame " .. f .. ": both wrote " .. target)
					if who.RaveRig and string.find(target, "Halo") then
						raveLoop += 1
					elseif who.RaveRig and string.find(target, "Beam") then
						raveBeam += 1
					end
					if who.ClubRig and tonumber(f) > 2 * 60 then
						truthy(not string.find(target, "Ring_") and not string.find(target, "Corona")
							and not string.find(target, "Lasers"), "ClubRig wrote " .. target .. " in frame " .. f)
					end
				end
			end
			truthy(raveLoop > 0 and raveBeam > 0, "RaveRig drove the loop " .. raveLoop .. ", beams " .. raveBeam)
			-- every beam end at or above its lens (the mock's lenses are level): never below level
			for _, line in lines do
				local y = string.match(line, "Target%.Position=%(%S-,(%S-),")
				truthy(not y or tonumber(y) >= 0, "a beam below level: " .. line)
			end
			truthy(data[w.rig].attrs[CLIENT.Rave_Yield] == CLIENT.Rave_OwnAll, "ClubRig yields all")
		end
	end
end)

test("Rave with the hook: the strobes flash on the beats after a drop, never faster than FlashMaxRate", function()
	local function flashes(lines, prefix)
		local starts, lit = {}, {}
		for _, line in lines do
			local f, v = string.match(line, "^(%d+) %S+ " .. prefix .. "Strobe_1%.Lens%.SpotLight%.Brightness=(%S+)")
			if f then
				local on = tonumber(v) > 0
				if on and not lit.on then
					table.insert(starts, tonumber(f))
				end
				lit.on = on
			end
		end
		return starts
	end
	local prefix = "game%.Workspace%.Dalbit%.Building%.Eclipse%.Rig%.Strobes%."
	local base = flashes(baseWrites({ track = TRACK_HARD }), prefix)
	local rave = flashes(writes({ track = TRACK_HARD, tempo = 120 }, { "ClubRig", "RaveRig" }), prefix)
	truthy(#rave > #base, "flashes: rave " .. #rave .. ", today " .. #base)
	for k = 2, #rave do
		truthy((rave[k] - rave[k - 1]) * DT >= 1 / RIG_ATTRS.FlashMaxRate - 1e-9, "flashes at frames " .. rave[k - 1]
			.. " and " .. rave[k])
	end
end)

test("FlashBoost: the beat flashes RaveRig starts are brighter; a drop's own flashes and Normal's are not", function()
	local strobe = "game%.Workspace%.Dalbit%.Building%.Eclipse%.Rig%.Strobes%.Strobe_1%.Lens%.SpotLight%.Brightness=(%S+)"
	local base = RIG_ATTRS.StrobeBrightness
	local boost = CLIENT.Rave_Rave_FlashBoost
	-- the test map's first drop is at 4 s: ClubRig's own drop flashes run DropTime from it, RaveRig's beat flashes on
	-- through FlashBeats beats at the 120 BPM grid
	local ownTo = (4 + RIG_ATTRS.DropTime) * 60
	local raveTo = (4 + CLIENT.Rave_Rave_FlashBeats * 60 / 120) * 60
	local own, rave = 0, 0
	for _, line in writes({ track = TRACK_HARD, tempo = 120 }, { "ClubRig", "RaveRig" }) do
		local f, v = string.match(line, "^(%d+) %S+ " .. strobe)
		f, v = tonumber(f), tonumber(v)
		if f and v > 0 and f >= 4 * 60 then
			if f < ownTo then
				near(v, base, "a drop's own flash at frame " .. f)
				own += 1
			elseif f < raveTo then
				near(v, base * boost, "a beat flash at frame " .. f)
				rave += 1
			end
		end
	end
	truthy(own > 0 and rave > 0, "flash frames: own " .. own .. ", rave " .. rave)
	-- at Normal every flash stays at the strobes' own brightness
	for _, line in baseWrites({ track = TRACK_CLUB }) do
		local v = tonumber(string.match(line, strobe))
		truthy(not v or v == 0 or v == base, "Normal flash " .. tostring(v))
	end
end)

-- a write's target is the loop's (a halo glow line or the corona)
local function isLoop(target: string): boolean
	return string.find(target, "%.Halo%.") ~= nil or string.find(target, "%.Corona%.") ~= nil
end
-- the lines that are not the rave's rig attributes (and, with offTheLoop, not the loop's)
local function without(lines: { string }, offTheLoop: boolean): { string }
	local out = {}
	for _, line in lines do
		local target = string.match(line, "^%d+ %S+ ([^=]+)=")
		local rave = string.find(target, "@" .. CLIENT.Rave_Own, 1, true) or string.find(target, "@" .. CLIENT.Rave_Yield, 1, true)
		if not (offTheLoop and isLoop(target)) and not rave then
			table.insert(out, line)
		end
	end
	return out
end
local function offLoop(lines: { string }): { string }
	return without(lines, true)
end
-- the colour writes the accent changes at Club: the wash's (the heads', the haze's, the pars'), the lasers', the hook's
-- attribute; the pars' levels stay today's ClubRig's (Kit.ClubLife.Rave.Cones.Enabled off)
local function colourWrite(target: string): boolean
	return (string.find(target, "%.Color$") ~= nil and (string.find(target, "%.Wash%.") or string.find(target, "%.Pars%.")
		or string.find(target, "%.Heads%.") or string.find(target, "%.Lasers%.")) ~= nil)
		or string.find(target, "@" .. CLIENT.Rave_AccentAttr, 1, true) ~= nil
end
-- the lines that are not the cones' (the pars': with Kit's Cones.Enabled RaveRig sets their levels and colours)
local function offCones(lines: { string }): { string }
	local out = {}
	for _, line in lines do
		if not string.find(string.match(line, "^%d+ %S+ ([^=]+)=") or "", "%.Pars%.") then
			table.insert(out, line)
		end
	end
	return out
end
local function offColour(lines: { string }): { string }
	local out = {}
	for _, line in lines do
		if not colourWrite(string.match(line, "^%d+ %S+ ([^=]+)=")) then
			table.insert(out, line)
		end
	end
	return out
end

test("Club: every write off the loop is today's ClubRig's; the loop is RaveRig's (HaloShow), never ClubRig's", function()
	for _, opts in { { track = TRACK_CLUB }, { track = TRACK_CLUB, tempo = 128 }, { track = TRACK_CLUB, violet = 0.5 } } do
		local base = baseWrites(opts)
		for _, reversed in { false, true } do
			local lines, w = writes(opts, { "ClubRig", "RaveRig" }, reversed)
			sameLogs(offStick(offLens(offHaze(offCones(offColour(offLoop(lines)))))), offHaze(offCones(offColour(offLoop(base)))),
				"Club, off the loop, the accent's colours and the cones" .. (reversed and ", reversed" or ""))
			local raveLoop = 0
			for _, line in lines do
				local f, who, target = string.match(line, "^(%d+) (%S+) ([^=]+)=")
				if isLoop(target) and not string.find(target, "@") then
					if who == "RaveRig" then
						raveLoop += 1
					else
						truthy(tonumber(f) <= 1, "ClubRig wrote " .. target .. " in frame " .. f)
					end
				end
				truthy(not string.find(target, "@" .. CLIENT.Rave_Flash, 1, true), "RaveFlash at Club")
			end
			truthy(raveLoop > 0, "RaveRig lit the loop")
			truthy(data[w.rig].attrs[CLIENT.Rave_Yield] == CLIENT.Rave_OwnLoop, "ClubRig yields the loop")
		end
	end
	-- a ClubRig without the hook keeps its own show at Club
	sameLogs(without(writes({ track = TRACK_CLUB }, { "Base", "RaveRig" }), false), baseWrites({ track = TRACK_CLUB }),
		"Club, no hook")
end)

test("cones off: ClubRig's pars at Rave and Event are today's ClubRig's levels (the accent's colours aside)", function()
	local function parLevels(lines: { string }): { string }
		local out = {}
		for _, line in lines do
			local target = string.match(line, "^%d+ %S+ ([^=]+)=")
			if string.find(target, "%.Pars%.") and not string.find(target, "%.Color$") then
				table.insert(out, line)
			end
		end
		return out
	end
	for _, opts in { { track = TRACK_HARD, tempo = 120, conesOff = true },
		{ track = TRACK_CLUB, tempo = 120, event = true, conesOff = true } } do
		local base = parLevels(baseWrites(opts))
		truthy(#base > 0, "the base wrote no par")
		sameLogs(parLevels(writes(opts, { "ClubRig", "RaveRig" })), base, opts.event and "Event" or "Rave")
	end
end)

test("cones off: the floods dark and still at Club, Rave, Event and Normal; the DJ front light RaveRig's", function()
	truthy(type(CLIENT.RaveCone_Enabled) == "boolean" and CLIENT.RaveCone_Floods == #Kit.Detail.HALO_FLOODS, "Kit's switch")
	for _, opts in {
		{ track = TRACK_CLUB, floods = true, conesOff = true }, { track = TRACK_HARD, tempo = 120, floods = true, conesOff = true },
		{ track = TRACK_CLUB, event = true, floods = true, conesOff = true },
		{ track = TRACK_CLUB, calm = true, floods = true, conesOff = true },
	} do
		local what = opts.calm and "Normal" or opts.event and "Event" or opts.track == TRACK_HARD and "Rave" or "Club"
		local lines, w = writes(opts, { "ClubRig", "RaveRig" })
		local djWrites = 0
		for _, line in lines do
			local target = string.match(line, "^%d+ %S+ ([^=]+)=")
			truthy(not string.find(target, "%.Heads%."), what .. ": wrote " .. target)
			if string.find(target, "DjFront", 1, true) then
				djWrites += 1
			end
		end
		truthy(#w.rig.Heads:GetChildren() == CLIENT.RaveCone_Floods, what .. ": the floods")
		for _, h in w.rig.Heads:GetChildren() do
			local lens = h.Pan.Tilt.Lens
			truthy(lens.SpotLight.Enabled == false and lens.Core.Enabled == false and lens.Glow.Enabled == false,
				what .. ": " .. h.Name .. " lit")
			truthy(lens.Transparency == RIG_ATTRS.Dim, what .. ": " .. h.Name .. "'s lens " .. lens.Transparency)
		end
		-- the DJ front light: RaveRig's at Club, Rave and Event; as built at Normal
		if opts.calm then
			truthy(djWrites == 0 and w.dj.Brightness == 1 and rawequal(w.dj.Color, LED_WHITE), "Normal: the DJ light")
		else
			truthy(djWrites > 0, what .. ": the DJ light never driven")
		end
	end
end)

test("cones on: ClubRig's pars take the bus's levels and colours, the mirrored pair alike; Normal hands them back", function()
	for _, opts in { { track = TRACK_CLUB, tempo = 120 }, { track = TRACK_HARD, tempo = 120 },
		{ track = TRACK_CLUB, tempo = 120, event = true } } do
		local w = world(opts)
		data[w.life].attrs[ClubRave.CONE_PREFIX .. "Mirror"] = true -- the mirrored pairs (Kit's Mirror off runs each alone)
		run(w, "ClubRig", rigSrc)
		run(w, "RaveRig", raveSrc)
		local pars = {}
		for i = 1, 3 do
			pars[i] = w.rig.Pars["Par_" .. i].Lens
		end
		-- ClubRig runs first each frame, so it shows the bus RaveRig left the frame before: seen the frame before
		local bus, seen, driven, whites, accents = ClubRave.bus, nil, 0, 0, 0
		play(w, 0, FRAMES, false, function()
			if seen then
				driven += 1
				for _, lens in pars do
					near(lens.Transparency, RIG_ATTRS.Dim * (1 - seen.level[lens]), "a par off its bus level")
					if seen.white[lens] then
						whites += 1
						truthy(rawequal(lens.Color, RIG_ATTRS.LensWhite), "a white par not white")
					else
						accents += 1
						truthy(not rawequal(lens.Color, RIG_ATTRS.LensWhite), "an accent par white")
					end
				end
			end
			seen = nil
			if bus.active then
				-- Par_1 and Par_2 mirror each other across the middle line (Par_3 is on it)
				truthy(bus.pars[pars[1]] == bus.pars[pars[2]] and bus.parWhite[pars[1]] == bus.parWhite[pars[2]],
					"the mirrored pars apart")
				seen = { level = table.clone(bus.pars), white = table.clone(bus.parWhite) }
			end
		end)
		truthy(driven > 0 and whites > 0 and accents > 0, "the cones never driven, or one colour only")
		-- reduce motion: Normal, the bus off and the pars ClubRig's own
		data[w.lp].attrs[CLIENT.ReduceMotion] = true
		play(w, FRAMES, 2)
		truthy(not bus.active and next(bus.pars) == nil, "the bus at Normal")
	end
end)

test("cones: RaveRig mirrors the heads and runs them by place round the rig; VipJoin off keeps the VIP ledge sweep", function()
	-- heads in mirrored pairs about the middle line (z 0), one on it, the first pair VIP
	local places = { { 10, 0 }, { 8, -10 }, { 8, 10 }, { 0, -14 }, { 0, 14 }, { -8, -10 }, { -8, 10 } }
	for _, vipJoin in { true, false } do
		-- RaveRig's own cone maths: the show core's heads have their own tests
		local w = world({ track = TRACK_HARD, tempo = 120, kit = withHeads(false) })
		data[w.life].attrs[ClubRave.CONE_PREFIX .. "VipJoin"] = vipJoin
		data[w.life].attrs[ClubRave.CONE_PREFIX .. "Aim"] = true -- the looks' aims (Kit's Aim off leaves them ClubRig's)
		data[w.life].attrs[ClubRave.CONE_PREFIX .. "Mirror"] = true -- the mirrored pairs (Kit's Mirror off runs each alone)
		for i, q in places do
			local h = new("Model", "Head_" .. i, w.rig.Heads)
			local tilt = new("Model", "Tilt", new("Model", "Pan", h))
			data[tilt].attrs.Pivot = cframe(v3(q[1], 13, q[2]))
			if i == 2 or i == 3 then
				data[h].attrs.VipLo = v3(0, 0, 0)
			end
		end
		run(w, "RaveRig", raveSrc)
		local bus, mid, ledge, joined = ClubRave.bus, (RIG_ATTRS.PitMin + RIG_ATTRS.PitMax) / 2, 0, 0
		play(w, 0, FRAMES, false, function()
			-- ClubRig's answer, as a hooked ClubRig gives it
			data[w.rig].attrs[CLIENT.Rave_Yield] = data[w.rig].attrs[CLIENT.Rave_Own]
			if not bus.active then
				return
			end
			for _, pair in { { 2, 3 }, { 4, 5 }, { 6, 7 } } do
				local a, b = pair[1], pair[2]
				truthy(bus.heads[a] == bus.heads[b] and bus.headWhite[a] == bus.headWhite[b], "a mirrored pair apart")
				local pa, pb = bus.aim[a], bus.aim[b]
				truthy((pa == nil) == (pb == nil), "one of a VIP pair on the ledge")
				if pa then
					near(pa.X, pb.X, "the pair's aims across")
					near(pa.Y, pb.Y, "the pair's aims' heights")
					near(pa.Z - mid.Z, -(pb.Z - mid.Z), "the pair's aims not mirrored")
				end
			end
			near(bus.aim[1].Z, mid.Z, "the head on the middle line off it")
			if bus.aim[2] == nil then
				ledge += 1
			else
				joined += 1
			end
		end)
		if vipJoin then
			truthy(ledge == 0 and joined > 0, "VipJoin: a VIP head off the looks")
		else
			truthy(ledge > 0 and joined > 0, "VipJoin off: the VIP heads never on their ledge, or never in the looks")
		end
	end
end)

test("cones: Show.Heads aims every head through the core outside a moment; off, Kit's Aim off leaves them ClubRig's", function()
	local places = { { 10, 0 }, { 8, -10 }, { 8, 10 }, { 0, -14 }, { 0, 14 }, { -8, -10 }, { -8, 10 } }
	for _, heads in { false, true } do
		local w = world({ track = TRACK_HARD, tempo = 120, kit = withHeads(heads) })
		put(w.music, "TimeLength", FRAMES * DT)
		for i, q in places do
			local tilt = new("Model", "Tilt", new("Model", "Pan", new("Model", "Head_" .. i, w.rig.Heads)))
			data[tilt].attrs.Pivot = cframe(v3(q[1], 13, q[2]))
		end
		run(w, "RaveRig", raveSrc)
		local bus, shown, own = ClubRave.bus, 0, 0
		play(w, 0, FRAMES, false, function()
			data[w.rig].attrs[CLIENT.Rave_Yield] = data[w.rig].attrs[CLIENT.Rave_Own]
			if not bus.active or bus.accel ~= nil then
				return -- off the bus, or a special moment (RaveRig's own, flag or not)
			end
			local aimed = 0
			for i in places do
				local a = bus.aim[i]
				if a ~= nil then
					truthy(a.X == a.X and a.Y == a.Y and a.Z == a.Z, "a head's aim not finite")
					aimed += 1
				end
			end
			if aimed == #places and bus.blend == 1 then
				shown += 1
			elseif aimed == 0 and bus.blend == nil then
				own += 1
			end
		end)
		if heads then
			truthy(shown > 0, "Show.Heads: no frame with every head aimed by the core")
		else
			truthy(shown == 0 and own > 0, "Show.Heads off: a head aimed on the bus outside a moment")
		end
	end
end)

-- a world under a staff cue with the heads at the test's places, each lit as built (its spotlight, beams and lens), the
-- hooked ClubRig and RaveRig running
local LEASE_PLACES = { { 10, 0 }, { 8, -10 }, { 8, 10 }, { 0, -14 }, { 0, 14 }, { -8, -10 }, { -8, 10 } }
local function leaseWorld(opts)
	local w = world(opts)
	put(w.music, "TimeLength", FRAMES * DT)
	for i, q in LEASE_PLACES do
		local pan = new("Model", "Pan", new("Model", "Head_" .. i, w.rig.Heads))
		local tilt = new("Model", "Tilt", pan)
		data[pan].attrs.Pivot = cframe(v3(q[1], 14, q[2]))
		data[tilt].attrs.Pivot = cframe(v3(q[1], 13, q[2]))
		local lens = new("Part", "Lens", tilt, { CFrame = cframe(v3(q[1], 12, q[2])), Transparency = 0 })
		new("SpotLight", "SpotLight", lens, { Enabled = true, Brightness = 3 })
		new("Attachment", "Origin", lens, { Position = Vector3.zero })
		new("Attachment", "End", lens, { Position = Vector3.zero })
		new("Beam", "Core", lens, { Enabled = true })
		new("Beam", "Glow", lens, { Enabled = true })
	end
	run(w, "ClubRig", rigSrc)
	run(w, "RaveRig", raveSrc)
	return w
end

test("leases: with Show.Heads on, Off keeps the level and darkens the heads (aims kept), the loop and the strobes", function()
	for _, track in { TRACK_HARD, TRACK_CLUB } do
		local w = leaseWorld({ track = track, tempo = 120, cue = "Off", kit = withHeads(true) })
		local glows = {}
		for _, d in methods.GetDescendants(w.rig) do
			if d.Name == "Glow" and d.ClassName == "Part" then
				table.insert(glows, d)
			end
		end
		local bus, driven, aimed = ClubRave.bus, 0, 0
		play(w, 0, FRAMES, false, function(f)
			if f < 2 then
				return -- the first ask and ClubRig's answer
			end
			truthy(data[w.rig].attrs[CLIENT.Rave_Own] == CLIENT.Rave_OwnLoop, track .. ": Off asks the loop alone")
			for _, h in w.rig.Heads:GetChildren() do
				local lens = h.Pan.Tilt.Lens
				truthy(lens.SpotLight.Brightness == 0, track .. ": frame " .. f .. " " .. h.Name .. " lit")
				near(lens.Transparency, RIG_ATTRS.Dim, track .. ": frame " .. f .. " " .. h.Name .. "'s lens")
			end
			for _, s in w.rig.Strobes:GetChildren() do
				truthy(s.Lens.SpotLight.Brightness == 0, track .. ": frame " .. f .. " " .. s.Name .. " lit")
			end
			if bus.active then
				driven += 1
				local n = 0
				for i in LEASE_PLACES do
					truthy(bus.heads[i] == 0, track .. ": head " .. i .. " on the bus at " .. tostring(bus.heads[i]))
					if bus.aim[i] ~= nil then
						n += 1
					end
				end
				for lens, v in bus.pars do
					truthy(v == 0, track .. ": " .. tostring(lens) .. " on the bus at " .. v)
				end
				if n == #LEASE_PLACES then
					aimed += 1
				end
				for _, g in glows do
					near(g.Transparency, RIG_ATTRS.Dim, track .. ": frame " .. f .. " a loop glow lit")
				end
			end
		end)
		truthy(driven > 0 and aimed > 0, track .. ": the heads never aimed on the bus under Off")
	end
end)

test("leases: with Show.Heads on, Strobe keeps the level; ClubRig flashes the heads at most FlashMaxRate", function()
	local w = leaseWorld({ track = TRACK_HARD, tempo = 120, cue = "Strobe", kit = withHeads(true) })
	local bus, driven, starts, lit = ClubRave.bus, 0, {}, false
	play(w, 0, FRAMES, false, function(f)
		-- the heads' light is followed from the first frame, so a flash already on at frame 2 is no new start
		local b = w.rig.Heads.Head_1.Pan.Tilt.Lens.SpotLight.Brightness
		local on, was = b > 0, lit
		lit = on
		if f < 2 then
			return -- the first ask and ClubRig's answer
		end
		truthy(data[w.rig].attrs[CLIENT.Rave_Own] == CLIENT.Rave_OwnAll, "Strobe at Rave asks all")
		if bus.active then
			driven += 1
		end
		for _, h in w.rig.Heads:GetChildren() do
			truthy(h.Pan.Tilt.Lens.SpotLight.Brightness == b, "frame " .. f .. ": the heads flash apart")
		end
		if on and not was then
			table.insert(starts, f)
		end
	end)
	truthy(driven > 0, "the bus never driven under the Strobe lease")
	truthy(#starts > FRAMES * DT * RIG_ATTRS.FlashMaxRate / 2, "the heads flashed " .. #starts .. " times")
	for k = 2, #starts do
		truthy((starts[k] - starts[k - 1]) * DT >= 1 / RIG_ATTRS.FlashMaxRate - 1e-9,
			"head flashes at frames " .. starts[k - 1] .. " and " .. starts[k])
	end
end)

test("leases: with every show switch off, Off and Strobe ask nothing and leave the bus off", function()
	for _, cue in { "Off", "Strobe" } do
		local w = leaseWorld({ track = TRACK_HARD, tempo = 120, cue = cue, kit = withHeads(false) })
		play(w, 0, 5 * 60, false, function()
			truthy(data[w.rig].attrs[CLIENT.Rave_Own] ~= CLIENT.Rave_OwnLoop
				and data[w.rig].attrs[CLIENT.Rave_Own] ~= CLIENT.Rave_OwnAll, cue .. ": asked")
			truthy(not ClubRave.bus.active, cue .. ": the bus on")
		end)
	end
end)

test("leases: the show switches are Kit.ClubLife.Show's booleans", function()
	for _, name in ClubRave.SHOW_SWITCHES do
		truthy(type(Kit.ClubLife.Show[name]) == "boolean", "Kit.ClubLife.Show." .. name)
	end
end)

-- ---------------------------------------------------------------- the heads' own drop flash (the bus's headDown)
-- heads at plan places round the mock rig (x, z), for ClubRig and RaveRig both (world's opts.heads)
local FLASH_HEADS = { { 10, 0 }, { 8, -10 }, { 8, 10 }, { 0, -14 }, { 0, 14 }, { -8, -10 }, { -8, 10 } }
local RIG_PATH = "game%.Workspace%.Dalbit%.Building%.Eclipse%.Rig%."
local HEAD_COLOR = "^(%d+) %S+ " .. RIG_PATH .. "Heads%.Head_1%.Pan%.Tilt%.Lens%.SpotLight%.Color=(%S+)$"
local HEAD_BRIGHT = "^(%d+) %S+ " .. RIG_PATH .. "Heads%.Head_1%.Pan%.Tilt%.Lens%.SpotLight%.Brightness=(%S+)$"
local STROBE_LIT = "^(%d+) %S+ " .. RIG_PATH .. "Strobes%.Strobe_1%.Lens%.SpotLight%.Brightness=(%S+)$"
local FLASH_FRAMES = math.ceil(RIG_ATTRS.FlashOn / DT) -- the frames a flash stays lit

-- the frames a pattern's write matched where keep(value) holds
local function framesOf(lines: { string }, pattern: string, keep: (string) -> boolean): { number }
	local out = {}
	for _, line in lines do
		local f, v = string.match(line, pattern)
		if f ~= nil and keep(v) then
			table.insert(out, tonumber(f))
		end
	end
	return out
end
local function isWhite(v: string): boolean
	return v == tostring(RIG_ATTRS.White)
end
local function isLit(v: string): boolean
	return tonumber(v) > 0
end
-- the lines that write the strobes
local function strobeLines(lines: { string }): { string }
	local out = {}
	for _, line in lines do
		if string.find(line, RIG_PATH .. "Strobes%.") then
			table.insert(out, line)
		end
	end
	return out
end
-- the door's leak and the VIP inlay's tiles (a world's opts.room)
local LEAK_T = "^(%d+) %S+ " .. RIG_PATH .. "DoorLeak%.Transparency=(%S+)$"
local TILE_T = "^(%d+) %S+ " .. RIG_PATH .. "VipDance%.DanceTile%.Transparency=(%S+)$"
local function isAny(_: string): boolean
	return true
end
-- the bus cleared, as RaveRigCones.off leaves it, so nothing a test scripted reaches the next
local function clearBus()
	local bus = ClubRave.bus
	bus.active, bus.accel, bus.blend, bus.headDown, bus.headBoost = false, nil, nil, nil, nil
	bus.strobe, bus.wash, bus.led, bus.vip, bus.haze = nil, nil, nil, nil, nil
	table.clear(bus.heads)
	table.clear(bus.aim)
	table.clear(bus.headWhite)
	table.clear(bus.pars)
	table.clear(bus.parWhite)
end

-- the PREV trace compare: for each run in RUNS (a world's opts, with the heads and Kit given), both handler orders,
-- today's ClubRig with RaveRig and PREV's with RaveRig write the same lines, frame by frame. check(opts, lines, what)
-- runs on today's lines first. A bus field ClubRig's hook reads, nil meaning ClubRig's own, is checked by a run whose
-- opts leave that field nil.
local PREV_RUNS = {
	{ track = TRACK_HARD, tempo = 120 },
	{ track = TRACK_HARD },
	{ track = TRACK_CLUB, event = true },
	{ track = TRACK_CLUB },
	{ track = TRACK_HARD, calm = true },
	{ track = TRACK_HARD, event = true, cue = "Strobe" },
}
local function samePrev(kit, check: ((opts: any, lines: { string }, what: string) -> ())?)
	for _, reversed in { false, true } do
		for _, run0 in PREV_RUNS do
			local opts = table.clone(run0)
			opts.heads, opts.kit, opts.room = FLASH_HEADS, kit, true
			local what = opts.track .. (opts.tempo and " tempo" or "") .. (opts.event and " event" or "")
				.. (opts.calm and " calm" or "") .. (opts.cue and " " .. opts.cue or "") .. (reversed and " reversed" or "")
			local now = writes(opts, { "ClubRig", "RaveRig" }, reversed)
			if check ~= nil then
				check(opts, now, what)
			end
			sameLogs(now, writes(opts, { "Prev", "RaveRig" }, reversed), what)
			clearBus()
		end
	end
end

test("headDown and the room's fields nil: today's ClubRig with RaveRig, heads, leak and inlay writes what PREV's does", function()
	samePrev(withHeads(false), function(opts, lines, what)
		truthy(#framesOf(lines, HEAD_COLOR, isWhite) > 0 or opts.calm, what .. ": the heads never flashed")
		local bus = ClubRave.bus
		truthy(bus.headDown == nil, what .. ": headDown left on the bus with Show.Heads off")
		truthy(bus.strobe == nil and bus.wash == nil and bus.led == nil and bus.vip == nil and bus.haze == nil,
			what .. ": a room field on the bus")
		-- the leak and the inlay are in the compare
		truthy(#framesOf(lines, LEAK_T, isAny) > 0 and #framesOf(lines, TILE_T, isAny) > 0, what .. ": no leak or tile write")
	end)
end)

test("headDown: ClubRig flashes the heads on the bus's headDown, its strobes on the cue map's drops; nil is PREV's", function()
	-- ClubRig alone under RaveRig's ask (Rave_OwnAll, no beat flash), the bus scripted each frame: every head at half
	-- level in the room's colour (so white is a flash), ClubRig's own aims, speed and cone opening, and headDown true
	-- over [on, off) frames (a drop flash, headBoost nil) and [beatOn, beatOff) (a beat flash at headBoost BOOST), false
	-- elsewhere (or nil throughout)
	local on, off, beatOn, beatOff, BOOST, LEVEL = 10 * 60, 11 * 60, 15 * 60, 16 * 60, 2, 0.5
	local function run1(src: string, scripted: boolean): { string }
		local w = world({ track = TRACK_HARD, heads = FLASH_HEADS })
		data[w.rig].attrs[CLIENT.Rave_Own] = CLIENT.Rave_OwnAll
		run(w, "ClubRig", src)
		local bus = ClubRave.bus
		log = {}
		play(w, 0, FRAMES, false, function(f)
			clearBus()
			bus.active, bus.shaft = true, 0
			bus.speed, bus.open, bus.openRange = nil, nil, nil
			for i in FLASH_HEADS do
				bus.heads[i], bus.headWhite[i] = LEVEL, false
			end
			local beat = f >= beatOn and f < beatOff
			bus.headDown = if scripted then f >= on and f < off or beat else nil
			bus.headBoost = if scripted and beat then BOOST else nil
		end)
		local out = log
		log = nil
		clearBus()
		return out
	end
	-- the test map's drops (4 s and 22 s), each DropTime long: ClubRig's own
	local drops = { { 4 * 60, (4 + RIG_ATTRS.DropTime) * 60 }, { 22 * 60, (22 + RIG_ATTRS.DropTime) * 60 } }
	local function inDrop(f: number): boolean
		for _, d in drops do
			if f >= d[1] and f < d[2] + FLASH_FRAMES then
				return true
			end
		end
		return false
	end
	local now = run1(rigSrc, true)
	local heads = framesOf(now, HEAD_COLOR, isWhite)
	truthy(#heads > 0 and heads[1] == on, "the heads' first flash at frame " .. tostring(heads[1]) .. ", not " .. on)
	local inBeat = false
	for _, f in heads do
		local beat = f >= beatOn and f < beatOff + FLASH_FRAMES
		inBeat = inBeat or beat
		truthy(f >= on and f < off + FLASH_FRAMES or beat, "a head flash off headDown at frame " .. f)
	end
	truthy(inBeat, "no head flash on the beat flash's headDown")
	-- a drop flash at the heads' own brightness, dark between its flashes; a beat flash BOOST times as bright, the heads
	-- at their bus level between (a beat the cap holds back is left out)
	local flash, white = RIG_ATTRS.HeadBrightness * RIG_ATTRS.HeadFlash, {}
	for _, f in heads do
		white[f] = true
	end
	for _, line in now do
		local f, v = string.match(line, HEAD_BRIGHT)
		f, v = tonumber(f), tonumber(v)
		if f ~= nil and f >= on and f < off then
			near(v, if white[f] then flash else 0, "a drop flash's head at frame " .. f)
		elseif f ~= nil and f >= beatOn and f < beatOff then
			near(v, if white[f] then flash * BOOST else RIG_ATTRS.HeadBrightness * LEVEL, "a beat flash's head at frame " .. f)
		end
	end
	local strobes = framesOf(now, STROBE_LIT, isLit)
	local seen = {}
	for _, f in strobes do
		truthy(inDrop(f), "a strobe flash off the cue map's drops at frame " .. f)
		seen[f < 13 * 60 and 1 or 2] = true
	end
	truthy(seen[1] and seen[2], "the strobes missed a cue map drop")
	-- the strobes as PREV's ClubRig writes them, and with headDown nil every write PREV's
	sameLogs(strobeLines(now), strobeLines(run1(prevSrc, true)), "the strobes beside PREV's")
	sameLogs(run1(rigSrc, false), run1(prevSrc, false), "headDown nil beside PREV's")
	-- PREV's heads flash on the cue map's drops instead
	for _, f in framesOf(run1(prevSrc, true), HEAD_COLOR, isWhite) do
		truthy(inDrop(f), "PREV's head flash off the cue map's drops at frame " .. f)
	end
end)

test("headDown on the bus: Show.Heads times it on the heads' own drop and beat flashes; off, nil; the strobes PREV's", function()
	local list = RaveShow.trackCues(Kit.ClubLife.Show.Cues, ClubWarn.new("test", function() end))(TRACK_HARD,
		TrackData[TRACK_HARD])
	local starts = {}
	for _, c in assert(list, "the hard track has a heads' list") do
		if (c.kind == ClubRave.CUE.DROP or c.kind == ClubRave.CUE.BURST) and c.t < FRAMES * DT - RIG_ATTRS.DropTime then
			table.insert(starts, c.t)
		end
	end
	truthy(#starts > 0, "no heads' drop in the run")
	-- a heads' drop's flashes: its drop flash (DropTime), then its beat flashes through the level's FlashBeats (Event's
	-- the longer, for a peak drop)
	local beatLen = ClubRave.tempoBeat(120, RIG_ATTRS.FlashMaxRate)
	local span = math.max(CLIENT.Rave_Rave_FlashBeats, CLIENT.Rave_Event_FlashBeats) * beatLen + RIG_ATTRS.FlashOn
	-- a run of ClubRig (src) with RaveRig, Show.Heads on or off: its writes, the song times RaveRig had headDown true
	-- and the frames it had any headDown
	local function run1(src: string, heads: boolean): ({ string }, { number }, number)
		local w = world({ track = TRACK_HARD, tempo = 120, heads = FLASH_HEADS, kit = withHeads(heads) })
		put(w.music, "TimeLength", FRAMES * DT)
		run(w, "ClubRig", src)
		run(w, "RaveRig", raveSrc)
		local bus, down, set, beats = ClubRave.bus, {}, 0, {}
		log = {}
		play(w, 0, FRAMES, false, function(f)
			-- RaveRig's values from the frame before (this runs before the frame's handlers)
			if bus.headDown ~= nil then
				set += 1
			end
			truthy(bus.headBoost == nil or bus.headDown == true, "headBoost without headDown at frame " .. f)
			if bus.headDown == true then
				table.insert(down, (f - 1) * DT)
			end
			if bus.headBoost ~= nil then
				table.insert(beats, (f - 1) * DT)
			end
		end)
		local lines = log
		log = nil
		clearBus()
		return lines, down, set, beats
	end
	local _, _, offSet = run1(rigSrc, false)
	truthy(offSet == 0, "Show.Heads off: headDown on the bus in " .. offSet .. " frames")
	local lines, down, _, beats = run1(rigSrc, true)
	truthy(#down > 0, "Show.Heads: headDown never on the bus")
	for _, pos in down do
		local inside = false
		for _, t in starts do
			inside = inside or pos >= t - 2 * DT and pos < t + span + 2 * DT
		end
		truthy(inside, "headDown off the heads' drops at " .. pos)
	end
	-- the beat flashes: some, and none inside a drop flash
	truthy(#beats > 0, "Show.Heads: no heads' beat flash")
	for _, pos in beats do
		for _, t in starts do
			truthy(not (pos >= t + 2 * DT and pos < t + RIG_ATTRS.DropTime - 2 * DT), "a beat boost in a drop flash at " .. pos)
		end
	end
	for _, t in starts do
		local hit = false
		for _, pos in down do
			hit = hit or pos >= t and pos < t + RIG_ATTRS.DropTime
		end
		truthy(hit, "no headDown on the heads' drop at " .. t)
	end
	-- the strobes keep the cue map's drops: PREV's ClubRig beside the same RaveRig writes them the same
	sameLogs(strobeLines(lines), strobeLines((run1(prevSrc, true))), "the strobes beside PREV's")
end)

-- ---------------------------------------------------------------- the room's families on the bus (brief 41 item 20)
-- ClubRig alone under RaveRig's ask (Rave_OwnAll, no beat flash), the leak and the inlay in the room, the bus scripted
-- each frame as the headDown runs script it (every head at half level in the room's colour, ClubRig's own aims and
-- cones), and set(bus, f), if given, adding the room's fields over [BUS_ON, BUS_OFF) (opts.window: {on, off}; the
-- rest of opts the world's). The mock logs property and
-- attribute writes only: the heads' CFrames (BulkMoveTo), Emit, Clear and the raycasts are not seen, and warn is silent.
local BUS_ON, BUS_OFF = 8 * 60, 12 * 60 -- between the test map's drops (4 s and 22 s)
local BUS_FRAMES = BUS_OFF + 2 * 60
local function busRun(src: string, set: ((bus: any, f: number) -> ())?, opts: { [string]: any }?): { string }
	local o = { track = TRACK_HARD, heads = FLASH_HEADS, room = true }
	local on, off = BUS_ON, BUS_OFF
	for k, v in opts or {} do
		if k == "window" then
			on, off = v[1], v[2]
		else
			o[k] = v
		end
	end
	local w = world(o)
	data[w.rig].attrs[CLIENT.Rave_Own] = CLIENT.Rave_OwnAll
	run(w, "ClubRig", src)
	local bus = ClubRave.bus
	log = {}
	play(w, 0, BUS_FRAMES, false, function(f)
		clearBus()
		bus.active, bus.shaft = true, 0
		bus.speed, bus.open, bus.openRange = nil, nil, nil
		for i in FLASH_HEADS do
			bus.heads[i], bus.headWhite[i] = 0.5, false
		end
		if set ~= nil and f >= on and f < off then
			set(bus, f)
		end
	end)
	local out = log
	log = nil
	clearBus()
	return out
end
-- by frame, the values a target's writes took in order (target: a pattern on the written "path.Property")
local function valuesOf(lines: { string }, target: string): { [number]: { string } }
	local out = {}
	for _, line in lines do
		local f, at, v = string.match(line, "^(%d+) %S+ ([^=]+)=(.*)$")
		if f ~= nil and string.find(at, target) then
			local k = assert(tonumber(f))
			out[k] = out[k] or {}
			table.insert(out[k], v)
		end
	end
	return out
end
local RIG_AT = "^" .. RIG_PATH
local DIM = RIG_ATTRS.Dim
local FLASH_GAP = 1 / RIG_ATTRS.FlashMaxRate

test("room fields: with none set (and every one set under reduce motion) ClubRig writes what PREV's does", function()
	sameLogs(busRun(rigSrc), busRun(prevSrc), "the scripted cones, no room field, beside PREV's")
	local ROLE, LED = ClubRave.bus.ROLE, ClubRave.bus.LED
	local function all(bus)
		bus.strobe = true
		bus.wash = { from = ROLE.White, to = ROLE.Blue, mix = 0.5 }
		bus.led = { [LED.Wall] = { 1, 1 }, [LED.Glass] = { 1, 1 }, [LED.Leak] = { 1 } }
		bus.vip = { 1, 1, 1 }
		bus.haze = { pit = 3, field = 1, patch = 1, mist = 0, role = ROLE.White, burst = 1 }
	end
	-- reduce motion hands the room back: every field set, every write PREV's
	sameLogs(busRun(rigSrc, all, { calm = true }), busRun(prevSrc, nil, { calm = true }), "reduce motion beside PREV's")
end)

-- the split (P7): today's ClubRig, the facade over its ClubRig* parts, writes what SPLIT's (the last one-file ClubRig)
-- does, write for write, with the heads' poses seen: each BulkMoveTo logged per part, and CFrame.Angles kept as a
-- position (opts.angles), so a pose's turns show in its writes. Alone and with RaveRig, both handler orders, on the
-- staff's cues, reduce motion, the event, the floods, Kit's cones off and the headDown Kit; then ClubRig alone under
-- RaveRig's ask with the bus scripted (no field, every room field, the cones' aim, blend, slew and openings, headDown,
-- white heads, the haze's and wash's roles, partial LED and VIP levels), with and without reduce motion.
local SPLIT_RUNS = {
	{ track = TRACK_CLUB, heads = FLASH_HEADS, room = true },
	{ track = TRACK_HARD, heads = FLASH_HEADS, room = true },
	{ track = TRACK_HARD, tempo = 120, heads = FLASH_HEADS, room = true },
	{ track = TRACK_CLUB, event = true, heads = FLASH_HEADS, room = true },
	{ track = TRACK_HARD, calm = true, heads = FLASH_HEADS, room = true },
	{ track = TRACK_HARD, event = true, cue = "Strobe", heads = FLASH_HEADS, room = true },
	{ track = TRACK_CLUB, cue = "Scan", heads = FLASH_HEADS },
	{ track = TRACK_HARD, cue = "Hold", heads = FLASH_HEADS },
	{ track = TRACK_CLUB, cue = "Off", heads = FLASH_HEADS, room = true },
	{ track = TRACK_HARD, floods = true },
	{ track = TRACK_HARD, conesOff = true, heads = FLASH_HEADS },
	{ track = TRACK_HARD, heads = FLASH_HEADS, room = true, showHeads = true },
	{ track = TRACK_CLUB, event = true, heads = FLASH_HEADS, room = true, showHeads = true },
}
-- runs fn with every BulkMoveTo logged (each part's path and its frame; world's BulkMoveTo writes them while posesOn),
-- as the split's compare sees the poses
local function withPoses(fn: () -> ())
	posesOn = true
	local ok, err = pcall(fn)
	posesOn = false
	if not ok then
		error(err, 0)
	end
end
-- the pose lines in a log (withPoses)
local function poseCount(lines: { string }): number
	local n = 0
	for _, line in lines do
		if string.find(line, ".Pose=", 1, true) then
			n += 1
		end
	end
	return n
end

test("the split: today's ClubRig writes what SPLIT's one-file ClubRig does, poses too, alone and with RaveRig", function()
	withPoses(function()
		for _, run0 in SPLIT_RUNS do
			for _, reversed in { false, true } do
				for _, withRave in { false, true } do
					local opts = table.clone(run0)
					opts.angles, opts.showHeads = true, nil
					if run0.showHeads then
						opts.kit = withHeads(true)
					end
					local what = opts.track .. (opts.tempo and " tempo" or "") .. (opts.event and " event" or "")
						.. (opts.calm and " calm" or "") .. (opts.cue and " " .. opts.cue or "")
						.. (opts.floods and " floods" or "") .. (opts.conesOff and " conesOff" or "")
						.. (run0.showHeads and " heads" or "") .. (reversed and " reversed" or "")
						.. (withRave and " with RaveRig" or " alone")
					local now = writes(opts, withRave and { "ClubRig", "RaveRig" } or { "ClubRig" }, reversed)
					clearBus()
					local before = writes(opts, withRave and { "Split", "RaveRig" } or { "Split" }, reversed)
					clearBus()
					truthy(#now > 0, what .. ": nothing written")
					truthy(poseCount(now) > 0 and poseCount(before) > 0, what .. ": no poses logged")
					sameLogs(now, before, what)
				end
			end
		end
	end)
end)

test("the split: under a scripted bus today's ClubRig writes what SPLIT's does, poses too", function()
	local ROLE, LED = ClubRave.bus.ROLE, ClubRave.bus.LED
	local function all(bus)
		bus.strobe = true
		bus.wash = { from = ROLE.White, to = ROLE.Blue, mix = 0.5 }
		bus.led = { [LED.Wall] = { 1, 1 }, [LED.Glass] = { 1, 1 }, [LED.Leak] = { 1 } }
		bus.vip = { 1, 1, 1 }
		bus.haze = { pit = 3, field = 1, patch = 1, mist = 0, role = ROLE.White, burst = 1 }
	end
	local function motion(bus, f)
		bus.speed, bus.open, bus.openRange, bus.accel, bus.blend = 0.5, 0.7, 0.4, 2, 0.5
		for i in FLASH_HEADS do
			bus.aim[i] = v3(3 * i - 10, -2, 12 - 4 * i)
		end
		bus.headWhite[2] = true
		bus.shaft = 0.6
		bus.headDown = f % 30 < 4
		bus.headBoost = if f % 60 < 4 then 2 else nil
	end
	local function roles(bus, f)
		bus.wash = { from = ROLE.Wash, to = if f % 120 < 60 then ROLE.Accent else "Unknown", mix = (f % 90) / 90 }
		bus.led = { [LED.Wall] = { 0.25 }, [LED.Face] = { 0.5, 0.75 }, [LED.Glass] = { [2] = 0.3 } }
		bus.vip = { [1] = (f % 20) / 20, [3] = 1 }
		bus.haze = { pit = 1.5, field = 0.5, patch = 0, mist = 0.4, role = ROLE.Wash }
		bus.strobe = f % 50 < 10
	end
	local function openOnly(bus)
		bus.openRange = 0.3
	end
	withPoses(function()
		local sets = { { "none" }, { "all", all }, { "motion", motion }, { "roles", roles }, { "openRange", openOnly } }
		for _, set in sets do
			for _, o in { {}, { calm = true }, { cue = "Scan" }, { cue = "Hold" }, { cue = "Off" } } do
				local opts = table.clone(o)
				opts.angles = true
				local what = set[1] .. (o.calm and " calm" or "") .. (o.cue and " " .. o.cue or "")
				local now, before = busRun(rigSrc, set[2], opts), busRun(splitSrc, set[2], opts)
				truthy(poseCount(now) > 0 and poseCount(before) > 0, what .. ": no poses logged")
				sameLogs(now, before, what)
			end
		end
	end)
end)

test("room strobe: the strobes flash on the bus's strobe through ClubRig's FlashMaxRate gate; false holds a drop's", function()
	local lines = busRun(rigSrc, function(bus)
		bus.strobe = true
	end)
	local lit, starts = {}, {}
	for _, f in framesOf(lines, STROBE_LIT, isLit) do
		lit[f] = true
	end
	for f in lit do
		if not lit[f - 1] then
			table.insert(starts, f)
		end
	end
	table.sort(starts)
	local inWindow = 0
	for k, f in starts do
		if f >= BUS_ON and f < BUS_OFF then
			inWindow += 1
		else
			-- outside the window only the cue map's 4 s drop flashes them
			truthy(f >= 4 * 60 and f < (4 + RIG_ATTRS.DropTime) * 60 + FLASH_FRAMES, "a strobe flash at frame " .. f)
		end
		if k > 1 then
			truthy((f - starts[k - 1]) * DT >= FLASH_GAP - 1e-9, "two strobe flashes within a flash gap at frame " .. f)
		end
	end
	-- held on, the gate lets one through each flash gap
	local most = math.floor((BUS_OFF - BUS_ON) * DT / FLASH_GAP) + 1
	truthy(inWindow >= most - 1 and inWindow <= most, "the strobe's flashes in the window: " .. inWindow .. " of " .. most)
	-- false over the 4 s drop: the strobes stay dark through it, the heads still flash on it (their own path)
	local over = { window = { 3 * 60, 6 * 60 } }
	local held = busRun(rigSrc, function(bus)
		bus.strobe = false
	end, over)
	truthy(#framesOf(busRun(rigSrc, nil, over), STROBE_LIT, isLit) > 0, "the drop never flashed the strobes")
	truthy(#framesOf(held, STROBE_LIT, isLit) == 0, "a strobe flash with the bus's strobe false")
	truthy(#framesOf(held, HEAD_COLOR, isWhite) > 0, "the heads lost the drop's flash")
end)

test("room wash: the heads, pars and the glowsticks' colour take the bus's roles' mix; Accent with none is ClubRig's", function()
	local ROLE, MIX = ClubRave.bus.ROLE, 0.25
	local lines = busRun(rigSrc, function(bus)
		bus.wash = { from = ROLE.White, to = ROLE.Blue, mix = MIX }
	end)
	local light = tostring(RIG_ATTRS.White:Lerp(RIG_ATTRS.WashB, MIX))
	local lens = tostring(RIG_ATTRS.LensWhite:Lerp(RIG_ATTRS.LensB, MIX))
	local targets = {
		{ RIG_AT .. "Pars%.Par_1%.Lens%.SpotLight%.Color$", light },
		{ RIG_AT .. "Pars%.Par_1%.Lens%.Color$", lens },
		{ RIG_AT .. "Heads%.Head_1%.Pan%.Tilt%.Lens%.SpotLight%.Color$", light },
		{ RIG_AT .. "Heads%.Head_1%.Pan%.Tilt%.Lens%.Color$", lens },
	}
	for _, q in targets do
		local by = valuesOf(lines, q[1])
		for f = BUS_ON, BUS_OFF - 1 do
			truthy(by[f] ~= nil and by[f][1] == q[2], q[1] .. " at frame " .. f .. ": " .. tostring(by[f] and by[f][1]))
		end
		truthy(by[BUS_OFF] ~= nil and by[BUS_OFF][1] ~= q[2], q[1] .. ": the bus's wash after its window")
	end
	-- ClubRig publishes what it shows for the glowsticks (ClubLife's StickWashAttribute)
	local stick = valuesOf(lines, "%.ClubLife@" .. Kit.ClubLife.StickWashAttribute .. "$")
	truthy(stick[BUS_ON] ~= nil and stick[BUS_ON][1] == light, "the glowsticks' colour off the bus's wash")
	-- Accent with no accent on the rig, or a role ClubRig has no colour for: its own wash
	local own = busRun(rigSrc)
	sameLogs(busRun(rigSrc, function(bus)
		bus.wash = { from = ROLE.Accent, to = ROLE.White, mix = MIX }
	end), own, "an Accent wash with no accent")
	sameLogs(busRun(rigSrc, function(bus)
		bus.wash = { from = "NoSuchRole", to = ROLE.White, mix = MIX }
	end), own, "an unknown role")
	-- Wash to Wash is the wash as ClubRig shows it
	sameLogs(busRun(rigSrc, function(bus)
		bus.wash = { from = ROLE.Wash, to = ROLE.Wash, mix = MIX }
	end), own, "Wash to Wash")
end)

test("room led: the walls' panels, the glass's lines and the leak show the bus's levels by the LED rule; gaps own", function()
	local LED = ClubRave.bus.LED
	local WALL, GLASS, LEAK = 0.3, 0.7, 0.4
	local levels = { [LED.Wall] = { WALL }, [LED.Glass] = { [2] = GLASS }, [LED.Leak] = { LEAK } }
	local lines = busRun(rigSrc, function(bus)
		bus.led = levels
	end)
	local own = busRun(rigSrc)
	-- n writes a frame; want[k] the k-th's value, nil for ClubRig's own
	local function check(target: string, n: number, want: { string? }, what: string)
		local by, was = valuesOf(lines, target), valuesOf(own, target)
		for f = BUS_ON, BUS_OFF - 1 do
			truthy(by[f] ~= nil and #by[f] == n, what .. ": the writes at frame " .. f)
			for k = 1, n do
				-- a level the bus gives, else ClubRig's own write at that frame
				local v = want[k] or was[f][k]
				truthy(by[f][k] == v, what .. " " .. k .. " at frame " .. f .. ": " .. by[f][k] .. " vs " .. v)
			end
		end
	end
	-- the wall's panels in their order: Col 1 (panel (1 - 1) * Cols + 1), then Col 2 (none on the bus)
	check(RIG_AT .. "LedWall%.Panel%.Transparency$", 2, { fmt(DIM * (1 - WALL)), nil }, "the wall's panels")
	check(RIG_AT .. "LedWall%.LedBacking%.Light%.Brightness$", 1, { nil }, "the wall's backing light")
	-- the glass's lines by Order: line 1 its own, line 2 the bus's
	check(RIG_AT .. "GlassLines%.Line%.Transparency$", 2, { nil, fmt(DIM * (1 - GLASS)) }, "the glass's lines")
	-- the leak and its light follow the bus's level
	check(RIG_AT .. "DoorLeak%.Transparency$", 1, { fmt(DIM * (1 - LEAK)) }, "the leak")
	check(RIG_AT .. "DoorLeak%.Light%.Brightness$", 1, { fmt(RIG_ATTRS.LeakBrightness * LEAK) }, "the leak's light")
	-- no colour write on any of them
	for _, line in lines do
		truthy(not string.find(line, "LedWall%.[%w%.]*Color=") and not string.find(line, "GlassLines%.[%w%.]*Color=")
			and not string.find(line, "DoorLeak%.[%w%.]*Color="), "a colour write: " .. line)
	end
end)

test("room vip: the inlay's tiles take the bus's levels through its own FlashMaxRate gate; the rest their own", function()
	-- tile 1 asked to flash full every other frame: full at most once a flash gap, held-back rises ramping
	local lines = busRun(rigSrc, function(bus, f)
		bus.vip = { if f % 2 == 0 then 1 else 0 }
	end)
	local own = valuesOf(busRun(rigSrc), RIG_AT .. "VipDance%.DanceTile%.Transparency$")
	local by = valuesOf(lines, RIG_AT .. "VipDance%.DanceTile%.Transparency$")
	local full, ramped, last = 0, 0, nil
	local rampT = fmt(DIM * (1 - DT / FLASH_GAP))
	for f = BUS_ON, BUS_OFF - 1 do
		local v = by[f][1]
		if v == fmt(0) then
			full += 1
			truthy(last == nil or (f - last) * DT >= FLASH_GAP - 1e-9, "two tile flashes within a flash gap at frame " .. f)
			last = f
		elseif v == rampT then
			ramped += 1
		else
			truthy(v == fmt(DIM), "tile 1 at frame " .. f .. ": " .. v)
		end
		-- tiles 2 and 3 have no level on the bus: their own glow
		truthy(by[f][2] == own[f][2] and by[f][3] == own[f][3], "an unset tile off its own glow at frame " .. f)
	end
	local most = math.floor((BUS_OFF - BUS_ON) * DT / FLASH_GAP) + 1
	truthy(full >= most - 1 and full <= most, "tile 1's flashes: " .. full .. " of " .. most)
	truthy(ramped > 0, "no held-back rise ramped")
	-- after the window, every tile its own again
	for f = BUS_OFF, BUS_FRAMES - 1 do
		truthy(by[f][1] == own[f][1], "tile 1 off its own glow after the window at frame " .. f)
	end
	-- a steady level shows as the LED rule
	local steady = valuesOf(busRun(rigSrc, function(bus)
		bus.vip = { 0.5, 0.5, 0.5 }
	end), RIG_AT .. "VipDance%.DanceTile%.Transparency$")
	for k = 1, ROOM_TILES do
		truthy(steady[BUS_ON + 30][k] == fmt(DIM * (1 - 0.5)), "a steady tile level " .. k)
	end
end)

test("room vip: each tile takes its Build number's level by position, its children shuffled and one missing", function()
	-- the Build's tiles 3 and 1 as the inlay's children, in that order (tile 2 not streamed in)
	local levels = { 0.2, 0.5, 0.8 }
	local steady = valuesOf(busRun(rigSrc, function(bus)
		bus.vip = levels
	end, { tiles = { 3, 1 } }), RIG_AT .. "VipDance%.DanceTile%.Transparency$")
	local f = BUS_ON + 30
	truthy(steady[f] ~= nil and #steady[f] == 2, "two tiles written at frame " .. f)
	truthy(steady[f][1] == fmt(DIM * (1 - levels[3])), "child 1 (the Build's tile 3): " .. steady[f][1])
	truthy(steady[f][2] == fmt(DIM * (1 - levels[1])), "child 2 (the Build's tile 1): " .. steady[f][2])
end)

test("room haze: the pit, the field, the patches and the mist run at the bus's zones' rates in its role's colour", function()
	local ROLE = ClubRave.bus.ROLE
	local PIT, FIELD, MIST = 2, 0.5, 0.25
	local lines = busRun(rigSrc, function(bus)
		bus.haze = { pit = PIT, field = FIELD, patch = 0, mist = MIST, role = ROLE.White, burst = 0 }
	end)
	-- the mock's pit emitter is built at Rate 4, its mist at 1
	local PIT_BUILT, MIST_BUILT = 4, 1
	local pit = valuesOf(lines, RIG_AT .. "Wash%.HazeWash%.Haze%.Rate$")
	local color = valuesOf(lines, RIG_AT .. "Wash%.HazeWash%.Haze%.Color$")
	local mist = valuesOf(lines, RIG_AT .. "Wash%.HazeWash%.Mist%.Rate$")
	local fieldRates = valuesOf(lines, RIG_AT .. "Wash%.HazeField%.HazeField%.Rate$")
	local patchRates = valuesOf(lines, RIG_AT .. "Wash%.HazePatch%.HazePatch%.Rate$")
	for f = BUS_ON, BUS_OFF - 1 do
		-- burst 0: no lift
		near(tonumber(pit[f][1]), PIT_BUILT * PIT, "the pit's rate at frame " .. f)
		local sum = 0
		for _, v in fieldRates[f] do
			sum += tonumber(v)
		end
		near(sum, PIT_BUILT * FIELD, "the field's rate at frame " .. f)
		for _, v in patchRates[f] or {} do
			near(tonumber(v), 0, "a patch's rate at frame " .. f)
		end
	end
	truthy(color[BUS_ON] ~= nil and color[BUS_ON][1] == "CS" .. tostring(RIG_ATTRS.White), "the haze's role colour")
	truthy(mist[BUS_ON] ~= nil and tonumber(mist[BUS_ON][1]) == MIST_BUILT * MIST, "the mist's rate")
	-- after the window, ClubRig's own: the mist back to MistShare of its build rate
	truthy(mist[BUS_OFF] ~= nil and tonumber(mist[BUS_OFF][1]) == MIST_BUILT * CLIENT.RaveHaze_MistShare,
		"the mist's own rate after the window")
	-- the burst's lift: full, the pit at 1 + HazeBurst of its rate
	local lifted = valuesOf(busRun(rigSrc, function(bus)
		bus.haze = { pit = PIT, field = FIELD, patch = 0, mist = MIST, role = ROLE.White, burst = 1 }
	end), RIG_AT .. "Wash%.HazeWash%.Haze%.Rate$")
	near(tonumber(lifted[BUS_ON][1]), PIT_BUILT * PIT * (1 + RIG_ATTRS.HazeBurst), "the burst's lift on the pit")
end)

test("cones: Mirror off (Kit's): every cone its own place, so a cone and its mirror flash apart", function()
	-- heads in mirrored pairs about the middle line (z 0), one on it
	local places = { { 10, 0 }, { 8, -10 }, { 8, 10 }, { 0, -14 }, { 0, 14 }, { -8, -10 }, { -8, 10 } }
	local w = world({ track = TRACK_HARD, tempo = 120 })
	data[w.life].attrs[ClubRave.CONE_PREFIX .. "Mirror"] = false
	for i, q in places do
		local tilt = new("Model", "Tilt", new("Model", "Pan", new("Model", "Head_" .. i, w.rig.Heads)))
		data[tilt].attrs.Pivot = cframe(v3(q[1], 13, q[2]))
	end
	run(w, "RaveRig", raveSrc)
	local bus, apart, driven = ClubRave.bus, 0, 0
	play(w, 0, FRAMES, false, function()
		data[w.rig].attrs[CLIENT.Rave_Yield] = data[w.rig].attrs[CLIENT.Rave_Own]
		if bus.active then
			driven += 1
			for _, pair in { { 2, 3 }, { 4, 5 }, { 6, 7 } } do
				if bus.heads[pair[1]] ~= bus.heads[pair[2]] then
					apart += 1
				end
			end
		end
	end)
	truthy(driven > 0 and apart > 0, "a cone and its mirror never apart")
end)

test("moments on the mock rig: the halo's heads move through a moment, never one shared way; nothing left on the bus after", function()
	-- the halo's heads (Plan's ovals, as the moments' own tests lay them out) 14 studs over the mock pit's floor; a map
	-- with a peak drop and a plain one, at Event (so the plain one may start a moment too)
	local map = "2 drop peak, 26 drop, 34 break"
	-- RaveRig's own cone maths outside the moments: the show core's heads have their own tests
	local w = world({ track = TRACK_HARD, tempo = 120, event = true, kit = withHeads(false) })
	data[w.life].attrs["CueMap_" .. TRACK_HARD] = map
	local mid = (RIG_ATTRS.PitMin + RIG_ATTRS.PitMax) / 2
	for i, h in HEADS do
		local tilt = new("Model", "Tilt", new("Model", "Pan", new("Model", "Head_" .. i, w.rig.Heads)))
		data[tilt].attrs.Pivot = cframe(v3(mid.X + h.r * math.cos(2 * math.pi * h.a), RIG_ATTRS.PitMin.Y + HEAD_H,
			mid.Z - h.r * math.sin(2 * math.pi * h.a)))
	end
	run(w, "RaveRig", raveSrc)
	-- the moments RaveRig runs (Kit's values: the test's beat at 120 BPM), each from its lead to its ease's end
	local KC = assert(ClubRave.params(CLIENT)).cones
	local beat = ClubRave.tempoBeat(120, RIG_ATTRS.FlashMaxRate)
	local span = (KC.MomentPhrases * P.PhraseBeats + KC.MomentEaseBeats) * beat
	local list = ClubRave.moments(ClubCues.parse(map), true, KC, span)
	truthy(#list > 0, "no moment on the peak drop")
	local lead = ClubRave.momentLead(KC) * beat
	local bus, lo, hi, spread, after, lastBlend = ClubRave.bus, {}, {}, 0, 0, nil
	play(w, 0, FRAMES, false, function(f)
		data[w.rig].attrs[CLIENT.Rave_Yield] = data[w.rig].attrs[CLIENT.Rave_Own]
		if not bus.active then
			return
		end
		-- within a frame of a moment's lead or its ease's end: either (RaveRig's frame reads the position first)
		local pos, inside, near, running = f * DT, false, false, false
		for _, m in list do
			inside = inside or pos >= m.t - lead + DT and pos < m.t + span - DT
			near = near or pos >= m.t - lead - DT and pos < m.t + span + DT
			running = running or pos >= m.t + beat and pos < m.t + KC.MomentPhrases * P.PhraseBeats * beat
		end
		if bus.blend == nil then
			-- outside a moment: nothing of one left on the bus, so every head runs ClubRig's own scan
			truthy(not inside, "no moment on the bus at " .. pos)
			truthy(bus.accel == nil and bus.speed == nil and next(bus.aim) == nil,
				"a moment's aim, speed or acceleration left on the bus at " .. pos)
			if lastBlend then
				-- the ease ended on ClubRig's own target: the blend all but 0 on its last frame
				truthy(lastBlend < 1e-3, "the ease cut short at " .. pos .. " (blend " .. lastBlend .. ")")
				after += 1
			end
		else
			truthy(near, "a moment's blend outside one at " .. pos)
			-- every head aimed, at a finite point inside the moment's reach
			local dirs = {}
			for i, h in HEADS do
				local a = bus.aim[i]
				truthy(a ~= nil, "head " .. i .. " unaimed in a moment at " .. pos)
				local off = a - mid
				truthy(off.X == off.X and math.abs(off.X) <= KC.MomentRing * (RIG_ATTRS.PitMax.X - mid.X) + 1e-6
					and math.abs(off.Z) <= KC.MomentRing * (RIG_ATTRS.PitMax.Z - mid.Z) + 1e-6,
					"head " .. i .. " aimed off the moment's reach at " .. pos)
				if running then
					lo[i] = lo[i] or { math.huge, math.huge }
					hi[i] = hi[i] or { -math.huge, -math.huge }
					lo[i] = { math.min(lo[i][1], a.X), math.min(lo[i][2], a.Z) }
					hi[i] = { math.max(hi[i][1], a.X), math.max(hi[i][2], a.Z) }
				end
				local d = a - v3(mid.X + h.r * math.cos(2 * math.pi * h.a), RIG_ATTRS.PitMin.Y + HEAD_H,
					mid.Z - h.r * math.sin(2 * math.pi * h.a))
				table.insert(dirs, d / d.Magnitude)
			end
			-- never one shared direction: some two heads' beams apart by more than a few degrees
			local widest = 1
			for i = 2, #dirs do
				widest = math.min(widest, dirs[1].X * dirs[i].X + dirs[1].Y * dirs[i].Y + dirs[1].Z * dirs[i].Z)
			end
			truthy(widest < math.cos(math.rad(10)), "every head aimed one way at " .. pos)
		end
		lastBlend = bus.blend
	end)
	-- through a moment each head's aim travels (the shape runs; never parked)
	for i in HEADS do
		spread = math.sqrt((hi[i][1] - lo[i][1]) ^ 2 + (hi[i][2] - lo[i][2]) ^ 2)
		truthy(spread > KC.MomentRing, "head " .. i .. " parked through the moment (" .. spread .. " studs)")
	end
	truthy(after > 0, "no moment eased out on the mock")
end)

-- the laser lenses follow their beams (brief 19 item 12): a check of world w's units as they stand at a frame's end (run
-- as play's `each`, so from frame 3, once RaveRig's ask is answered): a unit with no beam on is at Dim; else it is lit as
-- its brightest beam shows (its transparency between 1 and a full beam's, the rig's LaserT or the level's); lit or not,
-- it is in the lens colour the heads pair with its beams' light colour (its lit beams', or all of them with none lit;
-- the accent's where they differ). Counts the unit frames lit and dark, and the lit ones' colours.
local function lensCheck(w)
	local a, life = RIG_ATTRS, data[w.life].attrs
	local tone = life.Rave_ClubLaserTone
	local lensOf = {}
	local function pair(light, lens)
		lensOf[tostring(light)] = lens
	end
	pair(BUILT_BLUE.color, BUILT_LENS)
	pair(a.White, a.LensWhite)
	for _, accent in { { a.WashA, a.LensA }, { life.Rave_RedLight, life.Rave_RedLens } } do
		pair(accent[1], accent[2])
		pair(a.White:Lerp(accent[1], tone), a.LensWhite:Lerp(accent[2], tone))
	end
	local fulls = { a.LaserT, life.Rave_Rave_LaserT, life.Rave_Event_LaserT }
	local seen = { dark = 0, lit = 0, colours = {} }
	return function(f: number)
		if f < 3 then
			return
		end
		for _, l in w.rig.Lasers:GetChildren() do
			local lens, shares, light, any = l.Lens, {}, nil, nil
			for _, b in lens:GetChildren() do
				if b.ClassName == "Beam" then
					local col = b.Color.color
					if b.Enabled then
						for k, full in fulls do
							shares[k] = math.max(shares[k] or 0, (1 - b.Transparency.value) / (1 - full))
						end
						if not light or tostring(light) == tostring(a.White) then
							light = col
						end
					end
					if not any or tostring(any) == tostring(a.White) then
						any = col
					end
				end
			end
			local what = "frame " .. f .. " " .. l.Name .. "'s lens"
			local want = lensOf[tostring(light or any)]
			truthy(want and tostring(lens.Color) == tostring(want),
				what .. " " .. tostring(lens.Color) .. " with its beams " .. tostring(light or any))
			if not light then
				near(lens.Transparency, a.Dim, what .. " with its beams off")
				seen.dark += 1
			else
				local match = false
				for _, v in shares do
					match = match or math.abs(lens.Transparency - a.Dim * (1 - math.min(v, 1))) < 1e-9
				end
				truthy(match, what .. " at " .. lens.Transparency .. ", not as its beams show")
				seen.lit += 1
				seen.colours[tostring(want)] = true
			end
		end
	end, seen
end

test("hand-offs Club, Rave, Event, Normal: never two writers in a frame, the loop's colours restored exactly", function()
	local w = world({ track = TRACK_CLUB, tempo = 120, violet = 0.6 })
	run(w, "ClubRig", rigSrc)
	run(w, "RaveRig", raveSrc)
	local glows = {}
	for _, d in methods.GetDescendants(w.rig) do
		if (d.Name == "Glow" and d.ClassName == "Part") or (d.ClassName == "SurfaceLight" and d.Parent.Name == "Carrier") then
			table.insert(glows, d)
		end
	end
	local function violetSeen()
		for _, g in glows do
			if g.Color ~= LED_WHITE then
				return true
			end
		end
		return false
	end
	local function allWhite(what)
		for _, g in glows do
			truthy(rawequal(g.Color, LED_WHITE), what .. ": " .. tostring(g) .. " " .. tostring(g.Color))
		end
	end
	log = {}
	local steps = {
		{ "Club", function() end },
		{ "Rave", function()
			data[w.music].attrs.Track = TRACK_HARD
		end },
		{ "Event", function()
			data[w.sky].attrs.Event = true
		end },
		{ "Club again", function()
			data[w.sky].attrs.Event = false
			data[w.music].attrs.Track = TRACK_CLUB
		end },
		{ "Normal", function()
			data[w.lp].attrs[CLIENT.ReduceMotion] = true
		end },
	}
	local seg = 8 * 60
	local check, seen = lensCheck(w)
	for k, step in steps do
		step[2]()
		play(w, (k - 1) * seg, seg, false, check)
		if step[1] == "Rave" or step[1] == "Event" then
			truthy(violetSeen(), step[1] .. ": the loop never took the accent")
		elseif step[1] ~= "Normal" then
			allWhite(step[1] .. ": the halo at Club")
		end
	end
	allWhite("after Normal")
	for _, l in w.rig.Lasers:GetChildren() do
		for _, b in l.Lens:GetChildren() do
			if b.ClassName == "Beam" then
				truthy(b.Width0 == 0.05 and b.Width1 == 0.05, "beam width " .. b.Width0)
				truthy(rawequal(b.Color, BUILT_BLUE), "a beam's built colour not restored")
			end
		end
		truthy(rawequal(l.Lens.Color, BUILT_LENS), "a laser lens's built colour not restored")
	end
	truthy(seen.lit > 0 and seen.dark > 0, "the lenses lit " .. seen.lit .. ", dark " .. seen.dark .. " unit frames")
	local lines = log
	log = nil
	-- the room's colours, frame by frame (every coloured fixture's last write): never violet and red together, and no
	-- blue before Normal
	local hue = {}
	local function kind(text: string): string?
		local r, g, b = string.match(text, "RGB%(([^,]+),([^,]+),([^)]+)%)")
		r, g, b = tonumber(r), tonumber(g), tonumber(b)
		if not r then
			return nil
		elseif r > 0.97 and g > 0.97 and b > 0.97 then
			return "white"
		elseif r >= b then
			return "red"
		elseif r - g > 0.03 then
			return "violet"
		end
		return "blue"
	end
	local frames, normalFrom = {}, (#steps - 1) * seg
	for _, line in lines do
		local f, target, value = string.match(line, "^(%d+) %S+ ([^=]+)=(.*)$")
		if string.find(target, "%.Color$") then
			hue[target] = kind(value)
		end
		frames[tonumber(f)] = table.clone(hue)
	end
	local reds, violets = 0, 0
	for f, seen in frames do
		local has = {}
		for _, h in seen do
			has[h] = true
		end
		if has.violet and has.red then
			local parts = {}
			for t, h in seen do
				table.insert(parts, t .. "=" .. h)
			end
			error("frame " .. f .. ": violet and red at once: " .. table.concat(parts, " "))
		end
		-- (the first frames hold the build's colours while RaveRig's ask is answered)
		truthy(f >= normalFrom or f < 3 or not has.blue, "frame " .. f .. ": blue before Normal")
		reds += has.red and 1 or 0
		violets += has.violet and 1 or 0
	end
	truthy(reds > 0 and violets > 0, "the run showed red " .. reds .. " and violet " .. violets .. " frames")
	do
	end
	for f, targets in byFrame(lines) do
		for target, who in targets do
			truthy(not (who.ClubRig and who.RaveRig), "frame " .. f .. ": both wrote " .. target)
		end
	end
	-- the flashes across it all: at most FlashMaxRate a second
	local last, lit = -math.huge, false
	for _, line in lines do
		local f, v = string.match(line, "^(%d+) %S+ %S-Strobe_1%.Lens%.SpotLight%.Brightness=(%S+)")
		if f then
			local on = tonumber(v) > RIG_ATTRS.StrobeBrightness * 0.5
			if on and not lit then
				truthy((tonumber(f) - last) * DT >= 1 / RIG_ATTRS.FlashMaxRate - 1e-9, "flash at frame " .. f)
				last = tonumber(f)
			end
			lit = on
		end
	end
	truthy(data[w.rig].attrs[CLIENT.Rave_Own] == false, "RaveRig stopped asking at Normal")
end)

test("Club: the lasers take the phrase's accent, toned, never blue, changing only with it", function()
	local lines = writes({ track = TRACK_CLUB, tempo = 128 }, { "ClubRig", "RaveRig" })
	local function rgb(text)
		local r, g, b = string.match(text, "RGB%(([^,]+),([^,]+),([^)]+)%)")
		return tonumber(r), tonumber(g), tonumber(b)
	end
	local accentAt, accentKind, beamWrites = {}, nil, 0
	for _, line in lines do
		local f, target, value = string.match(line, "^(%d+) %S+ ([^=]+)=(.*)$")
		f = tonumber(f)
		if string.find(target, "@" .. CLIENT.Rave_AccentAttr .. "$") then
			local r, _, b = rgb(value)
			accentKind = r and (r >= b and "red" or "violet")
			accentAt[f] = true
		elseif string.find(target, "Beam%.Color$") then
			beamWrites += 1
			local r, g, b = rgb(value)
			truthy(accentAt[f] or accentAt[f - 1], "a laser recoloured off the accent's change at frame " .. f)
			if not (r > 0.97 and g > 0.97 and b > 0.97) then
				truthy((r >= b and "red" or "violet") == accentKind, "a laser off the accent at frame " .. f)
				-- toned: short of the accent's full colour
				truthy(g > 0.2, "a laser at the full accent at Club, frame " .. f)
			end
			truthy(r >= b or r - g > 0.03, "a blue laser at frame " .. f)
		end
	end
	truthy(beamWrites > 0 and next(accentAt) ~= nil, "no colour written")
end)

test("no hook: RaveRig writes the lasers and the loop after today's ClubRig each frame, past HookWait", function()
	for _, reversed in { false, true } do
		local lines = writes({ track = TRACK_HARD }, { "Base", "RaveRig" }, reversed)
		-- the last writer of each loop and beam property in each frame past HookWait is RaveRig
		local last = {}
		for _, line in lines do
			local f, who, target = string.match(line, "^(%d+) (%S+) ([^=]+)=")
			if not string.find(target, "@") and (string.find(target, "Halo") or string.find(target, "Corona")) then
				last[f .. " " .. target] = who
			end
		end
		local after = math.ceil(CLIENT.Rave_HookWait / DT) + 2
		local raveLast = 0
		for key, who in last do
			if tonumber(string.match(key, "^%d+")) > after then
				truthy(who == "RaveRig", key .. " last written by " .. who)
				raveLast += 1
			end
		end
		truthy(raveLast > 0, "RaveRig wrote the loop")
	end
end)

test("no track: RaveRig runs with the set's Track unset (its onset clock made all the same), then takes a track", function()
	local w = world({})
	run(w, "ClubRig", rigSrc)
	run(w, "RaveRig", raveSrc)
	play(w, 0, 5 * 60)
	data[w.music].attrs.Track = TRACK_HARD
	play(w, 5 * 60, 5 * 60)
end)

test("Rave to Club: the beams get their built widths and ClubRig takes the lasers back; RaveRig keeps the loop", function()
	local w = world({ track = TRACK_HARD })
	run(w, "ClubRig", rigSrc)
	run(w, "RaveRig", raveSrc)
	play(w, 0, 10 * 60)
	-- the next track is a club track
	data[w.music].attrs.Track = TRACK_CLUB
	log = {}
	play(w, 10 * 60, 10 * 60)
	local lines = log
	log = nil
	local clubLasers = false
	for _, line in lines do
		local f, who, target = string.match(line, "^(%d+) (%S+) ([^=]+)=")
		if who == "RaveRig" and tonumber(f) > 10 * 60 then
			truthy(string.find(target, "@") ~= nil or isLoop(target) or string.find(target, "Beam%.Color$") ~= nil
				or string.find(target, "Lens%.Color$") ~= nil,
				"RaveRig wrote " .. target .. " in frame " .. f)
		end
		clubLasers = clubLasers or (who == "ClubRig" and string.find(target, "Lasers") ~= nil)
		truthy(not (who == "ClubRig" and isLoop(target) and tonumber(f) > 10 * 60 + 1), "ClubRig wrote the loop")
	end
	truthy(clubLasers, "ClubRig ran the lasers again")
	for _, l in w.rig.Lasers:GetChildren() do
		for _, b in l.Lens:GetChildren() do
			if b.ClassName == "Beam" then
				truthy(b.Width0 == 0.05 and b.Width1 == 0.05, "beam width " .. b.Width0)
			end
		end
	end
	truthy(data[w.rig].attrs[CLIENT.Rave_Own] == CLIENT.Rave_OwnLoop, "RaveRig asks the loop alone")
end)

-- a run of the hooked ClubRig with RaveRig, the lenses checked every frame
local function lensRun(opts, reversed: boolean?)
	local w = world(opts)
	run(w, reversed and "RaveRig" or "ClubRig", reversed and raveSrc or rigSrc)
	run(w, reversed and "ClubRig" or "RaveRig", reversed and rigSrc or raveSrc)
	local check, seen = lensCheck(w)
	log = {}
	play(w, 0, FRAMES, false, check)
	local lines = log
	log = nil
	return seen, lines, w
end

test("the laser lenses follow their beams: Normal's blue, Club's colour, Rave's and Event's white or accent, else Dim", function()
	local blue, white = tostring(BUILT_LENS), tostring(RIG_ATTRS.LensWhite)
	for _, reversed in { false, true } do
		for _, case in {
			{ "Normal", { track = TRACK_CLUB, calm = true } },
			{ "Normal", { track = TRACK_HARD, cue = "Scan" } },
			{ "Normal", { track = TRACK_HARD, cue = "Hold" } },
			{ "Club", { track = TRACK_CLUB, tempo = 128 } },
			{ "Club", { track = TRACK_CLUB, violet = 0.5 } },
			{ "Rave", { track = TRACK_HARD, tempo = 120 } },
			{ "Event", { track = TRACK_CLUB, event = true } },
		} do
			local look, opts = case[1], case[2]
			local what = look .. " " .. (opts.cue or "") .. (reversed and " reversed" or "")
			local seen, lines = lensRun(opts, reversed)
			truthy(seen.lit > 0, what .. ": no lens lit")
			if look == "Normal" then
				-- the built blue lens, never recoloured
				truthy(seen.colours[blue] and next(seen.colours, next(seen.colours)) == nil, what .. ": not the built blue")
				for _, line in lines do
					truthy(not string.find(line, "%.Lasers%.%S-%.Lens%.Color="), what .. ": a lens recoloured at Normal: " .. line)
				end
			else
				truthy(not seen.colours[blue], what .. ": a blue lens")
				truthy(seen.dark > 0, what .. ": no lens dark")
			end
			if look == "Rave" or look == "Event" then
				local accent = false
				for c in seen.colours do
					accent = accent or c ~= white
				end
				truthy(seen.colours[white] and accent, what .. ": white and the accent not both lit")
			end
		end
	end
end)

test("the silhouette haze: its patches lit at Club, Rave and Event, never violet and red together", function()
	-- a colour's accent: red where it leans to red, violet where it leans to blue (white, even, neither)
	local function family(r: number, b: number): string?
		return r > b + 1e-6 and "red" or b > r + 1e-6 and "violet" or nil
	end
	for _, opts in {
		{ track = TRACK_CLUB, tempo = 128 }, { track = TRACK_HARD, tempo = 120 }, { track = TRACK_CLUB, event = true },
	} do
		local what = opts.track .. (opts.event and " event" or "")
		local lines = writes(opts, { "ClubRig", "RaveRig" })
		local now, seen, lit, last = {}, {}, false, nil
		local function check(f)
			local fam = {}
			for _, c in now do
				local k = family(c[1], c[2])
				if k then
					fam[k], seen[k] = true, true
				end
			end
			truthy(not (fam.red and fam.violet), what .. ": violet and red together in the haze at frame " .. f)
		end
		for _, line in lines do
			local f, target, r, b = string.match(line, "^(%d+) %S+ ([^=]*%.Wash%.[^=]*)%.Color=CSRGB%(([^,]+),[^,]+,([^%)]+)%)")
			local f2 = f or string.match(line, "^(%d+) ")
			if last and f2 ~= last then
				check(last)
			end
			last = f2
			if f then
				now[target] = { tonumber(r), tonumber(b) }
			end
			local rate = string.match(line, "%.HazePatch%.Rate=(.*)$")
			lit = lit or (rate ~= nil and tonumber(rate) > 0)
		end
		check(last)
		truthy(lit, what .. ": no patch lit")
		-- the mist in the haze's colour too (checked with it above)
		local mistTinted = false
		for target, c in now do
			mistTinted = mistTinted or (string.find(target, "%.Mist$") ~= nil and family(c[1], c[2]) ~= nil)
		end
		truthy(mistTinted, what .. ": the mist kept its white under an accent")
		truthy(opts.track ~= TRACK_CLUB or opts.event or (seen.red and seen.violet), what .. ": Club's accents not both seen")
	end
end)

test("the silhouette haze's field: full over the pit, thinning with distance from it into the room, the vestibule left out", function()
	local H = Kit.ClubLife.Rave.Haze
	local pit, skip = { -19, -36, 19, 36 }, { 40, 60, 60, 80 }
	local cells = ClubRave.hazeField(-60, -80, 60, 80, pit, H.Cell, H.Spread, skip)
	truthy(#cells > 0, "no field")
	local function dist(c)
		local dx, dz = math.max(pit[1] - c[1], 0, c[1] - pit[3]), math.max(pit[2] - c[2], 0, c[2] - pit[4])
		return math.sqrt(dx * dx + dz * dz)
	end
	local far = 0
	for _, a in cells do
		truthy(not (a[1] > skip[1] and a[1] < skip[3] and a[2] > skip[2] and a[2] < skip[4]), "a column in the vestibule")
		truthy(dist(a) > 0 or a[5] == 1, "a column over the pit under full")
		for _, b in cells do
			truthy(dist(a) >= dist(b) or a[5] >= b[5], "a nearer column thinner than a farther one")
		end
		far = math.max(far, dist(a))
	end
	-- the room's far corner thinner, but never cut off: e-folded over Spread
	for _, a in cells do
		if dist(a) == far then
			truthy(far > H.Spread, "the room within one Spread of the pit")
			near(a[5], math.exp(-far / H.Spread), "the far corner's weight")
		end
	end
end)

-- ---------------------------------------------------------------- the room's lasers and loop (brief 41 item 20)
-- The scene comes from the heads' show (sceneShow forces one); the families from Kit.ClubLife.Show.Families
local ROOM_FRAMES = 20 * 60
local ROOM_LEVELS = {
	{ track = TRACK_CLUB },
	{ track = TRACK_HARD, tempo = 120 },
	{ track = TRACK_CLUB, event = true },
}
local function roomRun(base, families, scene: string?, frames)
	local opts = table.clone(base)
	opts.kit, opts.scene, opts.frames = withShow({ Families = families }), scene, frames
	local w = world(opts)
	run(w, "ClubRig", rigSrc)
	run(w, "RaveRig", raveSrc)
	log = {}
	play(w, 0, ROOM_FRAMES)
	local out = log
	log = nil
	return out, w
end
-- the lines on the lasers or the loop
local function lasersAndLoop(lines: { string }): { string }
	local out = {}
	for _, line in lines do
		local target = string.match(line, "^%d+ %S+ ([^=]+)=") or ""
		if isLoop(target) or string.find(target, "%.Lasers%.") then
			table.insert(out, line)
		end
	end
	return out
end
-- whether RaveRig asked a scope (the Rave_Own attribute's value) in the lines
local function asked(lines: { string }, scope: string): boolean
	for _, line in lines do
		if string.find(line, "@" .. CLIENT.Rave_Own .. "=" .. scope, 1, true) then
			return true
		end
	end
	return false
end

test("room: BASELINE with the families on is today's code, write for write, at Club, Rave and Event", function()
	for _, base in ROOM_LEVELS do
		local off = roomRun(base, ROOM_OFF, ShowNames.SceneId.Baseline)
		local on = roomRun(base, ROOM_ON, ShowNames.SceneId.Baseline)
		sameLogs(on, off, "BASELINE, " .. base.track .. (if base.event then ", Event" else ""))
	end
end)

test("room: with the families off the lasers and the loop are today's in any scene", function()
	for _, base in ROOM_LEVELS do
		local baseline = roomRun(base, ROOM_OFF, ShowNames.SceneId.Baseline)
		local orbit = roomRun(base, ROOM_OFF, ShowNames.SceneId.Orbit)
		sameLogs(lasersAndLoop(orbit), lasersAndLoop(baseline), "families off, " .. base.track)
	end
end)

test("room: a scene with a row drives the lasers and the loop; at Club RaveRig asks Rave_OwnAll and never flashes", function()
	for _, base in ROOM_LEVELS do
		local today = roomRun(base, ROOM_OFF, ShowNames.SceneId.Orbit)
		local room = roomRun(base, ROOM_ON, ShowNames.SceneId.Orbit)
		local a, b = lasersAndLoop(room), lasersAndLoop(today)
		local same = #a == #b
		for i = 1, math.min(#a, #b) do
			same = same and a[i] == b[i]
		end
		truthy(not same, base.track .. ": the room's lasers and loop are today's")
		truthy(asked(room, CLIENT.Rave_OwnAll), base.track .. ": Rave_OwnAll never asked")
		if base.track == TRACK_CLUB and not base.event then
			truthy(asked(today, CLIENT.Rave_OwnLoop) and not asked(today, CLIENT.Rave_OwnAll), "Club today: not the loop")
			for _, line in room do
				local value = string.match(line, "@" .. CLIENT.Rave_Flash .. "=(%S+)$")
				truthy(value == nil or value == "false", "a beat flash at Club")
			end
		end
	end
end)

test("room: at Club a scene's turn to and from BASELINE moves the lasers between ClubRig and RaveRig, the cones held", function()
	local function scene(t: number): string
		return if t >= 6 and t < 14 then ShowNames.SceneId.Orbit else ShowNames.SceneId.Baseline
	end
	local opts = { track = TRACK_CLUB, kit = withShow({ Families = ROOM_ON }), scene = scene }
	local w = world(opts)
	run(w, "ClubRig", rigSrc)
	run(w, "RaveRig", raveSrc)
	log = {}
	local bus, on, dropped = ClubRave.bus, false, 0
	play(w, 0, ROOM_FRAMES, false, function()
		if bus.active then
			on = true
		elseif on then
			dropped += 1
		end
	end)
	local lines = log
	log = nil
	truthy(on, "the cones never on the bus")
	truthy(dropped == 0, "the cones dropped " .. dropped .. " frames at a scene's turn")
	truthy(asked(lines, CLIENT.Rave_OwnAll), "Rave_OwnAll never asked")
	local rave, clubAfter = 0, 0
	for _, line in lines do
		local f, who, target = string.match(line, "^(%d+) (%S+) ([^=]+)=")
		if target ~= nil and string.find(target, "%.Lasers%..-%.Beam%.Enabled$") then
			local t = tonumber(f) * DT
			if who == "RaveRig" and t >= 6 and t < 14 then
				rave += 1
			elseif who == "ClubRig" and t >= 15 then
				clubAfter += 1
			end
		end
	end
	truthy(rave > 0, "RaveRig never drove the lasers in the scene")
	truthy(clubAfter > 0, "ClubRig's fan never back after the scene")
end)

test("room: at Club a scene with a row but no room intent from the session keeps ClubRig's fan, never held", function()
	-- the track withheld from Show/TrackData (the Play check's attribute) plays BASELINE alone, so the session's room
	-- has no row all song while the heads' scene source says ORBIT, as a track does while it still compiles
	local opts = { track = TRACK_CLUB, kit = withShow({ Families = ROOM_ON }), scene = ShowNames.SceneId.Orbit }
	local w = world(opts)
	data[w.ws].attrs[EclipseShowNames.Attr.NoData] = TRACK_CLUB
	run(w, "ClubRig", rigSrc)
	run(w, "RaveRig", raveSrc)
	log = {}
	play(w, 0, ROOM_FRAMES)
	local lines = log
	log = nil
	local withheld, held = false, false
	for _, message in w.warns do
		withheld = withheld or string.find(message, EclipseShowNames.Attr.NoData, 1, true) ~= nil
		held = held or string.find(message, "the beams hold", 1, true) ~= nil
	end
	truthy(withheld, "the track wasn't withheld: the test proves nothing")
	truthy(not asked(lines, CLIENT.Rave_OwnAll), "Rave_OwnAll asked with no room intent")
	truthy(asked(lines, CLIENT.Rave_OwnLoop), "Rave_OwnLoop never asked")
	truthy(not held, "the lasers held")
end)

-- fake frames for the seam: unit k's odd rays lit (ray 1 the accent's role, the rest base) at the middle of the tilt,
-- the even ones invalid, the frame's brightness FAKE_BRIGHT; every loop sample at FAKE_LEVEL, white
local FAKE_BRIGHT, FAKE_LEVEL = 0.5, 0.5
local function fakeFrames(h, c)
	local lasers = {}
	for k, l in c.lasers do
		local rays = {}
		for i = 1, #l.beams do
			local lit = i % 2 == 1
			table.insert(rays, {
				x = 0,
				y = 0.5,
				intensity = if lit then 1 else 0,
				role = if i == 1 then RoomNames.ColourRole.Accent else RoomNames.ColourRole.Base,
				valid = lit,
			})
		end
		table.insert(lasers, { projectorId = RoomLights.Id.Projector .. k, rays = rays, width = 1, brightness = FAKE_BRIGHT })
	end
	local counts = {}
	for _, e in c.loop do
		counts[e.ring] = (counts[e.ring] or 0) + 1
	end
	local arch = {}
	for ring, n in counts do
		table.insert(arch, { domainId = ring, levels = table.create(n, FAKE_LEVEL), accentShares = table.create(n, 0) })
	end
	return lasers, arch
end

test("room: a beat flash on when the level drops from Rave to Club while the room holds the lasers ends, and stays off", function()
	-- LASER SWEEP lifts the club set to Rave; the room's scene (ORBIT, fed frames) keeps Rave_OwnAll at both levels.
	-- On the first frame the flash flag is a number, the sweep goes off, so the level drops to Club inside the window
	local opts = { track = TRACK_CLUB, kit = withShow({ Families = ROOM_ON }), scene = ShowNames.SceneId.Orbit }
	opts.frames = fakeFrames
	local w = world(opts)
	local sweep = ClubLightsNames.Player.Sweep
	data[w.lp].attrs[sweep] = true
	run(w, "ClubRig", rigSrc)
	run(w, "RaveRig", raveSrc)
	log = {}
	local dropped: number? = nil
	local stuck = 0
	play(w, 0, ROOM_FRAMES, false, function(f: number)
		local flag = data[w.rig].attrs[CLIENT.Rave_Flash]
		if dropped == nil then
			if type(flag) == "number" then
				dropped = f
				data[w.lp].attrs[sweep] = false
			end
		elseif f > dropped + 1 and type(flag) == "number" then
			stuck += 1
		end
	end)
	local lines = log
	log = nil
	truthy(dropped ~= nil, "the flash never came on at Rave: the test proves nothing")
	truthy(asked(lines, CLIENT.Rave_OwnAll), "Rave_OwnAll never asked")
	truthy(stuck == 0, "the flash flag stayed on " .. stuck .. " frames at Club")
	-- the room kept the lasers at Club: no hand-back to Rave_OwnLoop after the drop
	local after = false
	for _, line in lines do
		local f = tonumber(string.match(line, "^(%d+) "))
		if f ~= nil and dropped ~= nil and f > dropped and string.find(line, "@" .. CLIENT.Rave_Own .. "=" .. CLIENT.Rave_OwnLoop, 1, true) then
			after = true
		end
	end
	truthy(not after, "the scope fell back to Rave_OwnLoop at Club: the test doesn't hold the lasers")
end)

test("room: frames fed through the seam reach LaserSystem's and RaveRigLoop's writes, white or the one accent", function()
	for _, base in ROOM_LEVELS do
		local lines, w = roomRun(base, ROOM_ON, ShowNames.SceneId.Orbit, fakeFrames)
		local what = base.track .. (if base.event then ", Event" else "")
		local white = "CS" .. tostring(RIG_ATTRS.White)
		for _, unit in w.rig.Lasers:GetChildren() do
			local beams = {}
			for _, b in unit.Lens:GetChildren() do
				if b.ClassName == "Beam" then
					beams[data[b].props.Attachment1:GetAttribute("Index")] = b
				end
			end
			for i, b in beams do
				truthy(b.Enabled == (i % 2 == 1), what .. ": beam " .. i .. " lit as its ray")
				if i % 2 == 1 then
					-- the frame's brightness times the beams' values: the level's (Event's through a peak drop), Club's own
					local ratio, ok = b.Brightness / FAKE_BRIGHT, false
					for _, v in { Kit.ClubLife.Show.RoomClub, Kit.ClubLife.Rave.Levels.Rave, Kit.ClubLife.Rave.Levels.Event } do
						ok = ok or math.abs(ratio - v.LaserBrightness) < 1e-9
					end
					truthy(ok, what .. ": beam " .. i .. " brightness off the frame's")
				end
			end
			truthy(tostring(beams[3].Color) == white, what .. ": a base ray not white")
			truthy(tostring(beams[1].Color) ~= white, what .. ": the accent ray white")
		end
		local dim = RIG_ATTRS.Dim
		for _, model in { w.rig.Halo, w.rig.Corona } do
			for _, g in model:GetDescendants() do
				if g.Name == "Glow" then
					local scale = if model == w.rig.Corona then RIG_ATTRS.CoronaGlow else 1
					near(g.Transparency, dim * (1 - FAKE_LEVEL * scale), what .. ": a glow off its sample")
				end
			end
		end
		-- every laser colour written is white or the accent the room shows that frame, never two accents at once
		local byFrame = {}
		for _, line in lines do
			local f, who, target, value = string.match(line, "^(%d+) (%S+) ([^=]+)=(.*)$")
			if who == "RaveRig" and string.find(target, "%.Lasers%..-%.Beam%.Color$") then
				byFrame[f] = byFrame[f] or {}
				byFrame[f][value] = true
			end
		end
		for f, values in byFrame do
			local n = 0
			for value in values do
				if value ~= white then
					n += 1
				end
			end
			truthy(n <= 1, what .. ": two accents on the lasers in frame " .. f)
		end
		truthy(asked(lines, CLIENT.Rave_OwnAll), what .. ": Rave_OwnAll never asked")
	end
end)

-- ---------------------------------------------------------------- the venue runner (brief 41 item 21)
-- RaveRig runs one session per show rig (RaveRigSession), each writing only its venue's bus (RaveBuses.of its id)
test("venues: two rigs of two venues run two sessions on two buses; unknown and dormant venues run none", function()
	local VENUE_B, VENUE_D, VENUE_NONE = "venue_b", "venue_d", "venue_none"
	local base = withHeads(false)
	local venues = setmetatable({
		[VENUE_B] = { Id = VENUE_B, Show = base.ClubLife.Show, Rave = Kit.ClubLife.Rave },
		-- the dormant venue's smallest Show (venues.md section 1): no Rave
		[VENUE_D] = { Id = VENUE_D, Show = { Heads = false, Families = {} } },
	}, { __index = base.ShowVenues })
	local w = world({ track = TRACK_HARD, tempo = 120, kit = setmetatable({ ShowVenues = venues }, { __index = base }) })
	-- a second venue's rig in its own zone, tagged, with its own ClubRig script, the same set and one par; and two
	-- tagged rigs whose venues run nothing
	local function rigIn(zoneName: string, venue: string)
		local rig = new("Model", "Rig", new("Folder", zoneName, w.rig.Parent.Parent))
		data[rig].attrs[VenueNames.Attr.Venue] = venue
		local cs = new("Script", "ClubRig", rig)
		for k, v in RIG_ATTRS do
			data[cs].attrs[k] = v
		end
		new("ObjectValue", "Music", cs, { Value = w.music })
		new("SpotLight", "SpotLight", new("Part", "Lens", new("Model", "Par_1", new("Model", "Pars", rig)), { Position = v3(0, 12, 0) }))
		return rig
	end
	local rigB, rigNone, rigD = rigIn("Second", VENUE_B), rigIn("Third", VENUE_NONE), rigIn("Fourth", VENUE_D)
	w.tagged[VenueNames.Tag.Rig] = { rigB, rigNone, rigD }
	local busA, busB, busD = RaveBuses.of(VenueNames.Default), RaveBuses.of(VENUE_B), RaveBuses.of(VENUE_D)
	for _, bus in { busB, busD } do
		bus.active = false
		table.clear(bus.pars)
	end
	run(w, "RaveRig", raveSrc)
	-- each rig's ClubRig answers its own ask (as the hook does)
	local function answer()
		for _, rig in { w.rig, rigB } do
			data[rig].attrs[CLIENT.Rave_Yield] = data[rig].attrs[CLIENT.Rave_Own]
		end
	end
	local own = { [w.rig] = {}, [rigB] = {} }
	for _, rig in { w.rig, rigB } do
		for _, par in rig.Pars:GetChildren() do
			own[rig][par.Lens] = true
		end
	end
	local bothActive = 0
	play(w, 0, 10 * 60, false, function()
		answer()
		if busA.active and busB.active then
			bothActive += 1
		end
		for lens in busA.pars do
			truthy(own[w.rig][lens], "ECLIPSE's bus carries a par of another rig")
		end
		for lens in busB.pars do
			truthy(own[rigB][lens], "venue B's bus carries a par of another rig")
		end
	end)
	truthy(bothActive > 0, "the two venues' buses never both driven")
	truthy(next(busB.pars) ~= nil, "venue B's bus never carried its par")
	truthy(not busD.active and next(busD.pars) == nil, "the dormant venue's bus written")
	truthy(data[rigNone].attrs[CLIENT.Rave_Own] == nil and data[rigD].attrs[CLIENT.Rave_Own] == nil,
		"a rig whose venue runs nothing asked ClubRig")
	local unknown, dormant = 0, 0
	for _, message in w.warns do
		if string.find(message, VENUE_NONE, 1, true) then
			unknown += 1
		elseif string.find(message, VENUE_D, 1, true) then
			dormant += 1
		end
	end
	truthy(unknown == 1 and dormant == 1, "warnings: unknown " .. unknown .. ", dormant " .. dormant)
	-- venue B's rig untagged: its session stops and hands back (its bus cleared); ECLIPSE's runs on
	for _, h in w.tagRemoved.handlers do
		if not h.off then
			h.fn(rigB)
		end
	end
	truthy(not busB.active and next(busB.pars) == nil, "venue B's bus after its rig's untagging")
	play(w, 10 * 60, 60, false, answer)
	truthy(busA.active, "ECLIPSE's bus after venue B's rig left")
	truthy(not busB.active, "venue B's bus written after its rig left")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
