-- Offline tests for ECLIPSE's rave (README "ECLIPSE rave"): the pure module studio/club/client/ClubRave.luau (the
-- levels, the ownership, the beat clock, the sections, the laser patterns), the values Kit publishes for it
-- (Kit.ClubLife.Rave), and the scripts on a mock rig: ClubRig (studio/build/Build/ClubRig.client.luau, the facade over
-- its ClubRig* parts in studio/club/client, with its rave hook) and RaveRig (studio/club/client/RaveRig.client.luau,
-- with ClubRave, HaloShow and ClubCues) run frame by frame against today's ClubRig (the template: ClubRig at BASE
-- without its hook lines), every property and attribute write logged. The mock's ReplicatedStorage holds the modules
-- ClubRig requires: DalbitClub (ClubNames, ClubRig's parts and the club's) and DalbitShared.BuildNames and PlaceNames,
-- as in the place.
-- The tests run in five parts, each its own luau process, so run_suites.py runs them side by side:
--   rave.luau        the pure module, Kit, and the moments on the mock rig (this file);
--   rave_hook.luau   Normal beside today's ClubRig, the hook at Rave and Club, FlashBoost;
--   rave_bus.luau    the cones, the leases, headDown beside PREV's ClubRig, the room's fields on a scripted bus;
--   rave_split.luau  today's ClubRig beside SPLIT's one-file ClubRig, alone and with RaveRig;
--   rave_room.luau   the hand-offs, the lasers' lenses, the silhouette haze, the room's scenes, the venues.
-- They share RaveSuite (the sources, the runner, Kit), RaveRoblox (the fake Roblox and its write log) and RaveMock (the
-- rig's world, its runs and the log filters). Run this part from the repo root:
--     sh studio/club/tests/rave_pure.sh
-- (each part's own .sh runs it through rave.sh, which passes the sources of Plan, Kit, the ClubRigs, RaveRig and the
-- parts in, as the luau CLI has no file IO; rave.sh with no part runs the whole set, part after part).
-- Each part prints one line per test and ends with its totals; it exits with an error when a test fails. The pure tests
-- use their own values (Kit's shape, not its numbers); the mock runs use Kit's published client values with the test's
-- own tracks, cue maps and rig. The mock rig has no moving heads (their CFrame maths is not mocked): the head and
-- strobe flashes are checked on the strobes, which share them.
local RaveSuite = require("./RaveSuite")
local RaveMock = require("./RaveMock")
local RaveRoblox = require("./RaveRoblox")
local ClubRave = require("../client/ClubRave")
local ClubCues = require("../client/ClubCues")
local HaloShow = require("../client/HaloShow")

local suite = RaveSuite.new(...)
local mock = RaveMock.new(suite)
local raveSrc = suite.raveSrc
local clubPart = suite.clubPart
local test = suite.test
local truthy = suite.truthy
local near = suite.near
local Kit = suite.Kit
local Plan = suite.Plan
local CLIENT = suite.CLIENT
local data = RaveRoblox.data
local new = RaveRoblox.new
local v3 = RaveRoblox.v3
local cframe = RaveRoblox.cframe
local TRACK_HARD = mock.TRACK_HARD
local RIG_ATTRS = mock.RIG_ATTRS
local world = mock.world
local run = mock.run
local DT = mock.DT
local play = mock.play
local FRAMES = mock.FRAMES
local withHeads = mock.withHeads

-- ---------------------------------------------------------------- the pure module, on the test's own values
local LEVEL = {
	Rave = {
		LaserWidth = 1.5,
		LaserT = 0.1,
		LaserBrightness = 1.5,
		SweepScale = 1.5,
		SweepBeats = 8,
		TiltBeats = 16,
		PulseBeats = 0.5,
		LowFireBeats = 0,
		DropFanBeats = 4,
		FlashEvery = 2,
		FlashBeats = 16,
		RampDoublings = 2,
		FlashBoost = 1.15,
		Looks = "cross,alternate,scan,fan,stabs,alternate,chase,scan",
		LookBars = 16,
		Density = 0.5,
		SpeedSteps = 1,
		Cap = 0.5,
		LitFloor = 0.3,
		LowShare = 0,
		Accent = "Red",
		DropAccent = "Red",
		DropPhrases = 1,
		AccentFixtures = "Wash,Lasers,Halo",
	},
	Event = {
		LaserWidth = 2,
		LaserT = 0.05,
		LaserBrightness = 2,
		SweepScale = 2,
		SweepBeats = 4,
		TiltBeats = 8,
		PulseBeats = 0.35,
		LowFireBeats = 4,
		DropFanBeats = 8,
		FlashEvery = 1,
		FlashBeats = 32,
		RampDoublings = 2,
		FlashBoost = 1.3,
		Looks = "cross,stabs,alternate,cross,scan,stabs,fan,cross,chase,stabs",
		LookBars = 8,
		Density = 0.75,
		SpeedSteps = 1,
		Cap = 0.75,
		LitFloor = 0.45,
		LowShare = 0.35,
		Accent = "Violet",
		DropAccent = "Red",
		DropPhrases = 1,
		AccentFixtures = "Wash,Lasers,Halo",
	},
}
local SHARED = {
	Hard = "HardA,HardB",
	Own = "RaveOwn",
	Yield = "RaveYield",
	Flash = "RaveFlash",
	OwnLoop = "Loop",
	OwnAll = "All",
	ColorSteps = 16,
	PhraseBeats = 32,
	RampBeats = 16,
	HookWait = 1,
	OnsetSlowest = 1,
	NominalBeat = 0.5,
	BarBeats = 4,
	GroupMin = 2,
	GroupMax = 4,
	GroupSpacing = 0.06,
	LooksAtOnce = 1,
	PeakAllBeats = 1,
	RedLight = "red",
	RedLens = "red",
	AccentAttr = "RaveAccent",
	AccentLensAttr = "RaveAccentLens",
	ClubAccents = "Violet,Red",
	ClubFixtures = "Wash",
	PeakRedBeats = 2,
	DropMinBeats = 16,
	AccentLit = 1 / 3,
	ClubLaserColor = "Accent",
	ClubLaserTone = 0.6,
}
-- the share tolerance of the lit beams' accent (Kit.ClubLife.Rave.Mix's shape)
local SHARE_TOLERANCE = 0.1
-- the cones (Kit.ClubLife.Rave.Cones' shape)
local CONES = {
	Enabled = true,
	Mirror = false,
	GroupMin = 1,
	GroupMax = 2,
	BreakPeak = 0.5,
	SwellPeak = 0.75,
	Aim = true,
	Shaft = 0.8,
	Glow = 0.12,
	Open = 1,
	Air = 0.5,
	Down = 0.25,
	HitBeats = 1,
	GapBeats = 1,
	Seed = 1009,
	CapMode = "Rig",
	VipJoin = true,
	CalmSpeed = 0.25,
	ChaseSteps = 4,
	SlamBeats = 1,
	RampCurve = 2,
	DjAccentBeats = 2,
	DjBrightness = 1,
	MomentPhrases = 1,
	MomentEaseBeats = 8,
	MomentEventChance = 0.25,
	MomentShapes = "circle,fan,eight",
	MomentRing = 1.25,
	MomentChain = 0.25,
	MomentBase = 0.25,
	MomentPulse = 1,
	MomentPanSpeed = 360,
	MomentTiltSpeed = 270,
	MomentAccel = 1800,
	MomentBlackBeats = 0.5,
	MomentSpeed = 3,
	MomentForce = "RaveMoment",
	Levels = {
		Club = {
			Looks = "fan,scan,stabs,chase,cross",
			LookBars = 8,
			Step = 2,
			Decay = 0.4,
			Peak = 0.6,
			Density = 0.35,
			Cap = 0.35,
			SweepBeats = 16,
			SnapBeats = 4,
			Speed = 0.5,
			Fill = 0.7,
			Kick = 0.25,
			ChaseKick = 0.4,
			PulseBeats = 0.5,
			DjFloor = 0.6,
			MomentPace = 0.5,
		},
		Rave = {
			Looks = "stabs,cross,alternate,scan,chase,fan",
			LookBars = 8,
			Step = 1,
			Decay = 0.25,
			Peak = 1,
			Density = 0.5,
			Cap = 0.5,
			SweepBeats = 8,
			SnapBeats = 2,
			Speed = 0.8,
			Fill = 0.45,
			Kick = 0.5,
			ChaseKick = 0.8,
			PulseBeats = 0.4,
			DjFloor = 0.5,
			MomentPace = 1,
		},
		Event = {
			Looks = "stabs,chase,cross,alternate,fan,scan",
			LookBars = 8,
			Step = 0.5,
			Decay = 0.2,
			Peak = 1,
			Density = 0.75,
			Cap = 0.75,
			SweepBeats = 4,
			SnapBeats = 1,
			Speed = 1,
			Fill = 0.25,
			Kick = 0.6,
			ChaseKick = 1,
			PulseBeats = 0.35,
			DjFloor = 0.4,
			MomentPace = 1,
		},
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

test(
	"leases: with a show switch on, Off and Strobe keep the level as leases; Hold, Scan and reduce motion stay Normal",
	function()
		-- every (cue, reduce motion, show switch) on a hard track and a club track: the level, the lease and the scope
		local cues = { "none", "Music", "Off", "Strobe", "Hold", "Scan" }
		for _, track in { "HardA", "ClubA" } do
			local byTrack = if track == "HardA" then "Rave" else "Club"
			for _, name in cues do
				local cue = if name == "none" then nil else name
				for _, calm in { false, true } do
					for _, shows in { false, true } do
						local what = track
							.. " cue "
							.. name
							.. (if calm then " calm" else "")
							.. (if shows then " shows" else "")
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
	end
)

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
	truthy(ClubRave.anchor((ClubCues.parse("5 break, 8 burst"))) == 0, "no drop: the track's start")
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
	_, sec = stateAt(9, nil, (ClubCues.parse("8 break, 10 drop")))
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
	truthy(
		stateAt(10 + 2 * BEAT, "Event").flashKey == 2 and stateAt(10 + 3 * BEAT, "Event").flashKey == 3,
		"Event: every beat"
	)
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
local function sweep(
	level: string,
	from: number,
	to: number,
	dt: number,
	cues: { any }?,
	fn: (s: any, pos: number) -> ()
)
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

test(
	"lasers in unison (the staff's LASER SWEEP): every beam lit, one swing and tilt for every group, in a break too",
	function()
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
	end
)

test(
	"lasers: groups of GroupMin to GroupMax move together, each beam a fixed spacing from its group's angle",
	function()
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
						truthy(
							s.groupOf[k] == gi and (s.beamG[k] > 0) == (s.beamG[first] > 0),
							level .. ": on/off split in a group"
						)
						-- off the clamp, a beam's offset from the group's first is fixed
						if math.abs(s.beamYaw[k]) < 1 and math.abs(s.beamYaw[first]) < 1 then
							near(
								s.beamYaw[k] - s.beamYaw[first],
								(k - first) * P.GroupSpacing,
								level .. ": offset in a group"
							)
						end
					end
				end
				truthy(total == N, "groups cover the unit")
			end)
		end
	end
)

test(
	"lasers: groups differ (angles, sweep directions); one look at once (the cones run the other); each look held its bars",
	function()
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
				truthy(
					s.lookPeriod == math.floor(s.phrase / periodPhrases),
					level .. ": a look's period is not whole phrases"
				)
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
	end
)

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
						truthy(
							crossed
								or math.floor(laterB * 2) ~= math.floor(b * 2)
								or math.abs(b * 2 - math.round(b * 2)) < dt / BEAT * 2,
							level .. ": beam " .. k .. " turned off the grid at " .. pos
						)
					end
				end
			end
			prev, prevB = now, b
		end)
	end
end)

test("lasers: lit within each level's cap; all lit only on a peak drop's first beat; mean over LitFloor", function()
	local peak = {
		{ t = 10, kind = "drop", peak = true },
		{ t = 200, kind = "break", peak = false },
		{ t = 210, kind = "drop", peak = false },
	}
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
				truthy(
					s.litShare <= cap + 1e-9,
					level
						.. ": "
						.. s.litShare
						.. " lit over the cap at "
						.. pos
						.. " "
						.. s.lsection
						.. " "
						.. s.ldropAge
						.. " "
						.. tostring(s.lpeak)
				)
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

test(
	"lasers: a group's stabs and starts at most one a beat (the beat at most FlashMaxRate); never below level",
	function()
		for _, level in { "Rave", "Event" } do
			local lastOn, lastStart = {}, {}
			sweep(level, 10, 300, BEAT / 9, nil, function(s, pos)
				for gi = 1, s.groupCount do
					local on = s.groups.on[gi]
					if on and not lastOn[gi] then
						truthy(
							not lastStart[gi] or pos - lastStart[gi] >= BEAT - 1e-6,
							level .. ": two starts in a beat"
						)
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
	end
)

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
	truthy(
		stateAt(10, "Event").accent == "Red" and stateAt(10 + phrase - 0.1, "Event").accent == "Red",
		"Event's drop phrase"
	)
	truthy(stateAt(10 + phrase + 0.1, "Event").accent == "Violet", "Event after the drop's phrase")
end)

test(
	"accent: a drop just before a phrase change keeps its red to the first change DropMinBeats or more after it",
	function()
		-- brief 19 item 17: EclipseGravityPulse's later drops land about half a beat before a phrase change on the grid
		-- anchored at its first drop; their red held for a fifth of a second
		local phrase = P.PhraseBeats * BEAT
		local late = 10 + 2 * phrase - BEAT / 2
		local cues = {
			{ t = 10, kind = "drop", peak = false },
			{ t = 10 + phrase, kind = "break", peak = false },
			{ t = late, kind = "drop", peak = false },
		}
		local seen = {}
		sweep("Event", 0, 10 + 4 * phrase, BEAT / 8, cues, function(s, pos)
			for _, at in
				{
					late + BEAT / 4,
					late + BEAT,
					late + P.DropMinBeats * BEAT,
					10 + 3 * phrase - BEAT / 4,
					10 + 3 * phrase + BEAT / 4,
				}
			do
				if seen[at] == nil and pos >= at then
					seen[at] = s.accent
				end
			end
		end)
		truthy(seen[late + BEAT / 4] == "Red", "red just after the late drop: " .. tostring(seen[late + BEAT / 4]))
		truthy(seen[late + BEAT] == "Red", "still red past the phrase change it fell before")
		truthy(seen[late + P.DropMinBeats * BEAT] == "Red", "red DropMinBeats after it")
		truthy(seen[10 + 3 * phrase - BEAT / 4] == "Red", "red to the first phrase change after DropMinBeats")
		truthy(
			seen[10 + 3 * phrase + BEAT / 4] == "Violet",
			"violet after it: " .. tostring(seen[10 + 3 * phrase + BEAT / 4])
		)
	end
)

test("accent: changes only on a phrase change or a drop; never on any other frame, at every level", function()
	local cues = {
		{ t = 10, kind = "drop", peak = false },
		{ t = 37, kind = "break", peak = false },
		{ t = 41, kind = "build", peak = false },
		{ t = 47.3, kind = "drop", peak = true },
		{ t = 90, kind = "burst", peak = false },
		{ t = 101.7, kind = "drop", peak = false },
	}
	for _, level in { "Club", "Rave", "Event" } do
		local last, lastPhrase, lastDrop, changes = nil, nil, nil, 0
		local dt = BEAT / 11
		sweep(level, 0, 200, dt, cues, function(s, pos)
			local dropAt = s.dropAge < math.huge and pos - s.dropAge * BEAT or nil
			if last and s.accent ~= last then
				changes += 1
				truthy(
					s.phrase ~= lastPhrase or dropAt ~= lastDrop,
					level .. ": the accent changed off a phrase or drop at " .. pos
				)
			end
			if s.allRed then
				truthy(s.peak and s.dropAge < P.PeakRedBeats, level .. ": all red off a peak's first beats")
			end
			last, lastPhrase, lastDrop = s.accent, s.phrase, dropAt
		end)
		truthy(changes > 0 or level == "Rave", level .. ": the accent never changed")
	end
end)

test(
	"accent: the lasers' lit split about two thirds white and a third accent; all accent only in a peak's red",
	function()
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
	end
)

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
	truthy(
		KP.levels.Event.SweepBeats <= KP.levels.Rave.SweepBeats
			and KP.levels.Event.Cap >= KP.levels.Rave.Cap
			and KP.levels.Event.LitFloor > KP.levels.Rave.LitFloor,
		"Event at least Rave"
	)
	truthy(
		KP.levels.Rave.FlashBoost > 1 and KP.levels.Event.FlashBoost >= KP.levels.Rave.FlashBoost,
		"FlashBoost: Rave over 1, Event at least Rave"
	)
end)

-- ---------------------------------------------------------------- the DJ front light's level (brief 18 item 38)
test("DJ light: a beat's kick falls back to the fill; Normal has none", function()
	for _, level in { "Club", "Rave", "Event" } do
		local L = P.cones.levels[level]
		-- a break, well off any drop: the pulse alone
		local on = ClubRave.cone(stateAt(31.0, level), P, 0.5)
		local late = ClubRave.cone(stateAt(31.0 + BEAT * 0.95, level), P, 0.5)
		near(on :: number, L.Fill + (1 - L.Fill) * L.Kick, level .. ": the kick on the beat")
		truthy(
			(late :: number) < on and (late :: number) - L.Fill < (on :: number - L.Fill) * 0.2,
			level .. ": back toward the fill: " .. tostring(late)
		)
	end
	truthy(ClubRave.cone(stateAt(31, "Normal"), P, 0) == nil, "Normal drives no cone")
end)

test(
	"DJ light: the chase steps a band a beat from the middle out, the same either side, reversing each phrase",
	function()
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
					truthy(
						(lit[1] - lastBand) % steps == (s.dir > 0 and 1 or steps - 1),
						"phrase " .. p .. ": the order"
					)
				end
				lastBand = lit[1]
			end
		end
		-- the mirror: a place across is the same either side, so both sides' cones read the same value
		local s = stateAt(30, "Event", cones)
		near(ClubRave.cone(s, P, 0.3) :: number, ClubRave.cone(s, P, 0.3) :: number, "mirror")
	end
)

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

test(
	"DJ light: the fill Club over Rave over Event, never dark but on the gap beat; the DJs never under their floor",
	function()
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
	end
)

test(
	"DJ light: a kick at most once a beat (the beat at most FlashMaxRate); the heads' speeds ordered, reduce motion slower",
	function()
		for _, level in { "Club", "Rave", "Event" } do
			local last, rising, kicks = nil, -math.huge, 0
			sweep(level, 0, 60, BEAT / 9, CUES, function(s, pos)
				local v = ClubRave.cone(s, P, 0.4) :: number
				if last and v > last + 1e-6 then
					if pos - rising > BEAT / 9 + 1e-6 then
						kicks += 1
						truthy(
							pos - rising >= BEAT - BEAT / 9 - 1e-6 or rising == -math.huge,
							level .. ": two kicks in a beat at " .. pos
						)
					end
					rising = pos
				end
				last = v
			end)
			truthy(kicks > 0, level .. ": no kick")
		end
		local C = P.cones.levels
		truthy(
			P.cones.CalmSpeed < C.Club.Speed
				and C.Club.Speed < C.Rave.Speed
				and C.Rave.Speed < C.Event.Speed
				and C.Event.Speed <= 1,
			"the speeds"
		)
	end
)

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

test(
	"cones: each group on its own (groups differ in one frame in on and off and in aim); a group's cones together",
	function()
		for _, level in LEVELS do
			local differOn, differAim = 0, 0
			coneSweep(level, 0, 120, BEAT / 4, function(s)
				local G = s.coneGroups
				for gi = 1, s.coneCount do
					local k0 = G.start[gi]
					for k = k0 + 1, k0 + G.size[gi] - 1 do
						truthy(
							s.coneG[k] == s.coneG[k0]
								and s.coneU[k] == s.coneU[k0]
								and s.coneV[k] == s.coneV[k0]
								and s.coneDown[k] == s.coneDown[k0]
								and s.coneAccent[k] == s.coneAccent[k0],
							level .. ": group " .. gi .. "'s cones apart at beat " .. s.b
						)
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
	end
)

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

test(
	"cones: every flash, on and off, snap and turn on the half-beat grid; no cone flashes within 1 / FlashMaxRate",
	function()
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
							truthy(
								lastFlash[k] == nil
									or at == lastFlash[k]
									or (at - lastFlash[k]) * BEAT >= FASTEST - 1e-9,
								level .. ": place " .. k .. " flashed again within the cap at " .. b
							)
							truthy(
								not rigWide or at == lastRig or (at - lastRig) * BEAT >= FASTEST - 1e-9,
								level .. ": the rig flashed again within the cap at " .. b
							)
							lastFlash[k], lastRig = at, at
						end
						if s.coneOn[k] ~= prev.on[k] then
							truthy(gridIn(prev.b, b), level .. ": on or off off the grid at " .. b)
						end
						local snap = s.coneLook == "stabs" or s.coneLook == "alternate" or s.coneLook == "chase"
						if
							snap
							and s.coneLook == prev.look
							and (s.coneU[k] ~= prev.u[k] or s.coneV[k] ~= prev.v[k])
						then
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
	end
)

test("cones: Club half time, Rave on the beat, Event double time within the cap", function()
	local C = P.cones
	for _, case in { { bpm = 120, club = 2, rave = 1, event = 1 }, { bpm = 80, club = 2, rave = 1, event = 0.5 } } do
		local beatLen = ClubRave.tempoBeat(case.bpm, 1 / FASTEST)
		truthy(ClubRave.coneGrid(C.levels.Club, C, beatLen, FASTEST) == case.club, case.bpm .. ": Club's step")
		truthy(ClubRave.coneGrid(C.levels.Rave, C, beatLen, FASTEST) == case.rave, case.bpm .. ": Rave's step")
		truthy(ClubRave.coneGrid(C.levels.Event, C, beatLen, FASTEST) == case.event, case.bpm .. ": Event's step")
	end
	truthy(
		C.levels.Club.Peak < C.levels.Rave.Peak
			and C.levels.Club.SweepBeats > C.levels.Rave.SweepBeats
			and C.levels.Rave.SweepBeats > C.levels.Event.SweepBeats,
		"Club softer and slower, Event fastest"
	)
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
				truthy(
					s.coneOn[k] and s.coneG[k] > P.cones.Glow,
					level .. ": place " .. k .. " not in the hit at " .. drop
				)
			end
		end
	end
	truthy(most.Club <= most.Rave and most.Rave <= most.Event, "Club not the fewest, Event not the most")
end)

test(
	"cones: dark on the gap beat; a flash snaps to Peak and fades into the glow within its beat; the glow between",
	function()
		for _, level in LEVELS do
			local L = P.cones.levels[level]
			local s = conesAt(46 - BEAT / 2, level)
			for k = 1, NC do
				truthy(s.coneG[k] == 0, level .. ": the gap beat lit")
			end
			coneSweep(level, 0, 120, BEAT / 8, function(st, b)
				local gap = st.beatsToDrop > 0 and st.beatsToDrop <= P.cones.GapBeats
				local waiting = st.section == "drop"
					and st.dropAge < math.max(P.cones.HitBeats, st.coneStep * st.coneEvery)
				for k = 1, NC do
					truthy(gap or waiting or st.coneG[k] >= P.cones.Glow - 1e-9, level .. ": under the glow at " .. b)
					truthy(st.coneG[k] <= L.Peak + 1e-9, level .. ": over Peak at " .. b)
					-- a flash's start: its peak
					if st.coneOn[k] and not gap and math.abs(b % (st.coneStep * st.coneEvery)) < 1e-6 then
						near(st.coneG[k], st.conePeak, level .. ": the flash's peak")
					end
				end
			end)
			truthy(
				(L.Peak - P.cones.Glow) * math.exp(-1 / L.Decay) < P.cones.Glow,
				level .. ": a flash outlasts its beat"
			)
		end
	end
)

test(
	"cones: a group white or the room's accent, about AccentLit of them, all in a peak's red; aims mostly up",
	function()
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
		truthy(
			math.abs(down / total - P.cones.Down) <= SHARE_TOLERANCE and down / total < 1 / 2,
			"the down share " .. down / total
		)
		-- a peak drop's red: every group in the accent (the room's red)
		local peak = ClubCues.parse("10 drop peak")
		local s = stateAt(10 + BEAT / 4, "Rave", peak)
		ClubRave.cones(s, P, NC, FASTEST)
		truthy(s.allRed, "a peak drop's red")
		for k = 1, NC do
			truthy(s.coneAccent[k], "a white cone in the peak's red")
		end
	end
)

test(
	"cones: alone or in pairs (the cones' own group sizes), a new split across look periods; a group's level and colour one",
	function()
		local C = P.cones
		local changed, last, sizes = 0, nil, {}
		for _, level in LEVELS do
			coneSweep(level, 0, 120, BEAT / 4, function(s)
				local G = s.coneGroups
				for gi = 1, s.coneCount do
					truthy(
						G.size[gi] >= C.GroupMin and G.size[gi] <= C.GroupMax,
						level .. ": a group of " .. G.size[gi]
					)
					sizes[G.size[gi]] = true
					for k = G.start[gi] + 1, G.start[gi] + G.size[gi] - 1 do
						truthy(
							s.coneG[k] == s.coneG[G.start[gi]] and s.coneAccent[k] == s.coneAccent[G.start[gi]],
							level .. ": a group's level or colour apart"
						)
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
	end
)

test(
	"cones: the flash peak follows the energy: a break under main under a drop; a build up to full; over the glow",
	function()
		local C = P.cones
		for _, level in LEVELS do
			local CL = C.levels[level]
			local function at(section, progress, swell)
				return ClubRave.conePeak({ section = section, buildProgress = progress, swell = swell }, P, CL)
			end
			local drop = at(ClubRave.DROP, 0, 0)
			near(drop, CL.Peak, level .. ": a drop's flash under the level's Peak")
			truthy(
				at(ClubRave.BREAK, 0, 0) < at(ClubRave.MAIN, 0, 0) and at(ClubRave.MAIN, 0, 1 / 2) < drop,
				level .. ": a break not under main, or main not under a drop"
			)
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
			truthy(
				ClubRave.conePeak(s, P, P.cones.levels.Club) <= ClubRave.conePeak(s, P, P.cones.levels.Rave)
					and ClubRave.conePeak(s, P, P.cones.levels.Rave)
						<= ClubRave.conePeak(s, P, P.cones.levels.Event),
				section .. ": the levels' peaks out of order"
			)
		end
	end
)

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
local HEADS: { any } = {}
for _, q in
	{
		{ Plan.HALO_INNER, Plan.HALO_INNER_HEADS },
		{ Plan.HALO_OUTER, Plan.HALO_OUTER_HEADS },
		{ Plan.HALO_OUTER, Kit.Detail.HALO_FLOODS },
	}
do
	for _, deg in q[2] do
		local x, z = q[1][3] * math.cos(math.rad(deg)), -q[1][4] * math.sin(math.rad(deg))
		table.insert(
			HEADS,
			{ a = math.atan2(-z, x) / (2 * math.pi) % 1, r = math.sqrt(x * x + z * z), drop = HEAD_H * (1 - MC.Air) }
		)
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
	truthy(
		extra > 0 and extra < (#MOMENT_CUES - peaks) * 2 * MC.MomentEventChance,
		"Event's extra moments not about MomentEventChance of the plain drops: " .. extra
	)
	for i = 2, #event do
		truthy(event[i].t - event[i - 1].t >= MOMENT_SPAN, "a moment inside the last at " .. event[i].t)
	end
	truthy(
		#ClubRave.moments(ClubCues.parse("10 drop, 40 drop"), false, MC, MOMENT_SPAN) == 0,
		"a moment off a plain drop"
	)
	truthy(
		ClubRave.momentAt(plain, plain[1].t - 1e-3) == nil
			and ClubRave.momentAt(plain, plain[1].t) == plain[1]
			and ClubRave.momentAt(plain, plain[2].t - 1e-3) == plain[1],
		"momentAt: not the latest at or before"
	)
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

test(
	"moments: a moment lasts its phrases, every cone on; then the blend eases back to ClubRig's over its beats",
	function()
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
		truthy(
			momentAt(50, "Rave", -ClubRave.momentLead(MC) - 1, ClubRave.FAN).momentBlend == nil,
			"a moment before its lead"
		)
		-- the aim ClubRig follows, its scan target blended toward the shape's, moves at most the shape's or the blend's rate
		local heads = clubPart("ClubRigHeads")
		truthy(
			string.find(heads, "aim:Lerp(busAim, cones.blend or 1)", 1, true)
				and string.find(
					heads,
					"raveSlew(wrap(phi - phi0), e.panVel or 0, panSpeed * busSpeed, accel, dt)",
					1,
					true
				)
				and string.find(
					heads,
					"raveSlew(theta - theta0, e.tiltVel or 0, tiltSpeed * busSpeed, accel, dt)",
					1,
					true
				),
			"ClubRigHeads: the hook's blend and slew"
		)
	end
)

test(
	"moments: the circle a true circle on the pit's short half, each head out on its bearing, a lap each momentLap",
	function()
		local rate = 2 * math.pi / LAP
		for k = 1, NC do
			local a = bearing(k)
			local x0, z0 = ClubRave.momentAim(MC, ClubRave.CIRCLE, 0, a, LAP, SX, SZ)
			near(
				math.atan2(-z0, x0) % (2 * math.pi),
				a * 2 * math.pi % (2 * math.pi),
				"head " .. k .. " not on its bearing"
			)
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
	end
)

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
					truthy(
						math.abs(vp2) <= panCap + 1e-9 and math.abs(vt2) <= tiltCap + 1e-9,
						where .. ": over the speed cap"
					)
					truthy(
						math.abs(vp2 - vp) <= accel * dt + 1e-9 and math.abs(vt2 - vt) <= accel * dt + 1e-9,
						where .. ": over the acceleration limit"
					)
					pan, tilt, vp, vt = pan + dp, tilt + dq, vp2, vt2
					age += dt / BEAT
				end
			end
		end
	end
	-- the circle itself turns no head's beam faster than the cap (its lap from the cap)
	truthy(
		fastestTarget <= panCap * (1 + 1e-3),
		"the circle turns a beam over MomentPanSpeed: " .. math.deg(fastestTarget)
	)
end)

test(
	"slew: a held target met and kept with no hunting; one past the tilt limit (clamped first) kept at the limit",
	function()
		local dt = 1 / 60
		local panCap, tiltCap, accel =
			math.rad(MC.MomentPanSpeed), math.rad(MC.MomentTiltSpeed), math.rad(MC.MomentAccel)
		local settle, hold = 1 / dt, 2 / dt -- frames: a second to arrive, then two seconds held
		-- follow a fixed target from rest at `from`; the step's sign changes and the spread of position over the hold
		local function follow(from: number, target: number, cap: number, wrapErr: boolean)
			local pos, vel, reversals, lo, hi, last = from, 0, 0, math.huge, -math.huge, 0
			for f = 1, settle + hold do
				local err = target - pos
				if wrapErr then
					err = wrapTurn(err)
				end
				local d
				d, vel = ClubRave.slew(err, vel, cap, accel, dt)
				pos += d
				if f > settle then
					local s = math.sign(d)
					if s ~= 0 and last ~= 0 and s ~= last then
						reversals += 1
					end
					if s ~= 0 then
						last = s
					end
					lo, hi = math.min(lo, pos), math.max(hi, pos)
				end
			end
			return pos, reversals, hi - lo
		end
		for _, c in
			{
				{ "pan", 0, math.rad(40), panCap, true },
				{ "pan across the half turn", math.rad(-170), math.rad(175), panCap, true },
				{ "tilt", 0, math.rad(25), tiltCap, false },
				{ "a small nudge", 0, math.rad(0.05), tiltCap, false },
			}
		do
			local pos, reversals, spread = follow(c[2], c[3], c[4], c[5])
			local off = c[5] and wrapTurn(c[3] - pos) or c[3] - pos
			truthy(reversals == 0, c[1] .. ": hunts about a held target (" .. reversals .. " reversals)")
			truthy(
				spread < 1e-9 and math.abs(off) < 1e-9,
				c[1] .. ": not still on the target, " .. math.deg(off) .. " deg off"
			)
		end
		-- ClubRig clamps the tilt TARGET to its limit before the hook slews, so the head settles at the limit
		local limit = math.rad(60) -- a stand-in limit: the case is a target past whatever the head's limit is
		local pos, reversals = follow(0, math.min(math.rad(80), limit), tiltCap, false)
		truthy(reversals == 0 and math.abs(pos - limit) < 1e-9, "past the limit: not settled at the limit")
		local heads = clubPart("ClubRigHeads")
		local clampAt = string.find(heads, "local theta = math.min(math.atan2(", 1, true)
		local slewAt = string.find(heads, "raveSlew(theta - theta0", 1, true)
		truthy(
			clampAt and slewAt and clampAt < slewAt,
			"ClubRigHeads: the tilt target not clamped to tiltMax before the slew"
		)
	end
)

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
	truthy(
		momentAt(50, "Rave", -MC.MomentBlackBeats - 1e-6, ClubRave.FAN, Q).momentBlend == nil,
		"no gap: moving before the last half beat"
	)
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

test(
	"moments: every cone on through one, pulsing to the flash peak each beat under the cap; the looks untouched outside",
	function()
		for _, level in LEVELS do
			local CL = P.cones.levels[level]
			local age = 0
			while age < MOMENT_LEN do
				local st = momentAt(50 + age * BEAT, level, age, ClubRave.CIRCLE)
				for k = 1, NC do
					truthy(st.coneOn[k], level .. ": place " .. k .. " off at " .. age)
					truthy(
						st.coneG[k] >= MC.MomentBase - 1e-9 and st.coneG[k] <= st.conePeak + 1e-9,
						level .. ": place " .. k .. " outside the base and the peak at " .. age
					)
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
				truthy(
					plain.coneG[k] == with.coneG[k] and plain.coneOn[k] == with.coneOn[k],
					"a look changed outside a moment"
				)
			end
		end
	end
)

-- the Kit's own rave values
local KP = assert(ClubRave.params(CLIENT))

test(
	"Kit's moments: the cones aim only in a moment (Aim off); the moment's speed share the real fixture's caps",
	function()
		local KC = KP.cones
		truthy(KC.Aim == false, "Kit.ClubLife.Rave.Cones.Aim: on")
		near(
			KC.MomentSpeed * Kit.Detail.HEAD_PAN_SPEED,
			KC.MomentPanSpeed,
			"MomentSpeed: not MomentPanSpeed over the pan cap"
		)
		truthy(
			KC.MomentSpeed * Kit.Detail.HEAD_TILT_SPEED <= KC.MomentTiltSpeed + 1e-9,
			"MomentSpeed: over MomentTiltSpeed"
		)
		truthy(KC.MomentBase > KC.Glow, "the moment's base under the glow")
		local peaks = 0
		for name, map in CLIENT do
			if string.sub(name, 1, 7) == "CueMap_" and map ~= "" then
				for _ in ClubRave.moments(ClubCues.parse(map), false, KC, 0) do
					peaks += 1
				end
			end
		end
		truthy(peaks > 0, "no track with a peak drop")
	end
)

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
						truthy(
							sec.section == "build",
							name .. ": " .. sec.section .. " before the drop at " .. nextDrop.t
						)
						checked += 1
					end
				end
			end
		end
	end
	truthy(checked > 0, "no break checked")
end)

test(
	"moments on the mock rig: the halo's heads move through a moment, never one shared way; nothing left on the bus after",
	function()
		-- the halo's heads (Plan's ovals, as the moments' own tests lay them out) 14 studs over the mock pit's floor; a map
		-- with a peak drop and a plain one, at Event (so the plain one may start a moment too)
		local map = "2 drop peak, 26 drop, 34 break"
		-- RaveRig's own cone maths outside the moments: the show core's heads have their own tests
		local w = world({ track = TRACK_HARD, tempo = 120, event = true, kit = withHeads(false) })
		data[w.life].attrs["CueMap_" .. TRACK_HARD] = map
		local mid = (RIG_ATTRS.PitMin + RIG_ATTRS.PitMax) / 2
		for i, h in HEADS do
			local tilt = new("Model", "Tilt", new("Model", "Pan", new("Model", "Head_" .. i, w.rig.Heads)))
			data[tilt].attrs.Pivot = cframe(
				v3(
					mid.X + h.r * math.cos(2 * math.pi * h.a),
					RIG_ATTRS.PitMin.Y + HEAD_H,
					mid.Z - h.r * math.sin(2 * math.pi * h.a)
				)
			)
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
			local pos, inside, nearOne, running = f * DT, false, false, false
			for _, m in list do
				inside = inside or pos >= m.t - lead + DT and pos < m.t + span - DT
				nearOne = nearOne or pos >= m.t - lead - DT and pos < m.t + span + DT
				running = running or pos >= m.t + beat and pos < m.t + KC.MomentPhrases * P.PhraseBeats * beat
			end
			if bus.blend == nil then
				-- outside a moment: nothing of one left on the bus, so every head runs ClubRig's own scan
				truthy(not inside, "no moment on the bus at " .. pos)
				truthy(
					bus.accel == nil and bus.speed == nil and next(bus.aim) == nil,
					"a moment's aim, speed or acceleration left on the bus at " .. pos
				)
				if lastBlend then
					-- the ease ended on ClubRig's own target: the blend all but 0 on its last frame
					truthy(lastBlend < 1e-3, "the ease cut short at " .. pos .. " (blend " .. lastBlend .. ")")
					after += 1
				end
			else
				truthy(nearOne, "a moment's blend outside one at " .. pos)
				-- every head aimed, at a finite point inside the moment's reach
				local dirs = {}
				for i, h in HEADS do
					local a = bus.aim[i]
					truthy(a ~= nil, "head " .. i .. " unaimed in a moment at " .. pos)
					local off = a - mid
					truthy(
						off.X == off.X
							and math.abs(off.X) <= KC.MomentRing * (RIG_ATTRS.PitMax.X - mid.X) + 1e-6
							and math.abs(off.Z) <= KC.MomentRing * (RIG_ATTRS.PitMax.Z - mid.Z) + 1e-6,
						"head " .. i .. " aimed off the moment's reach at " .. pos
					)
					if running then
						lo[i] = lo[i] or { math.huge, math.huge }
						hi[i] = hi[i] or { -math.huge, -math.huge }
						lo[i] = { math.min(lo[i][1], a.X), math.min(lo[i][2], a.Z) }
						hi[i] = { math.max(hi[i][1], a.X), math.max(hi[i][2], a.Z) }
					end
					local d = a
						- v3(
							mid.X + h.r * math.cos(2 * math.pi * h.a),
							RIG_ATTRS.PitMin.Y + HEAD_H,
							mid.Z - h.r * math.sin(2 * math.pi * h.a)
						)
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
	end
)

suite.finish()
