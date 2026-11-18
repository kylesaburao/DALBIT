--!strict
-- Offline tests for the dances on the show's shared beat (brief 41 item 20): DanceTempo's beat-domain siblings
-- (positionAt, steerAt, dipAt, gridSeconds; studio/club/client/DanceTempo.luau) and DanceCrowd's grid path (env.grid,
-- studio/club/DanceCrowd.luau) against the real Kit.ClubLife and DanceBeats. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/dancebeat.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau in as `...`; KitShim (beside this test) loads Kit
-- behind those stubs. On a constant tempo each sibling equals its seconds function (beats = (seconds - downbeat) *
-- bpm / 60); on a tempo that changes, the loops follow the beats. The crowd publishes each move as a record (env.anim); the
-- fake setAction sets its track's speed and place where a client places the record now (NpcAnimPlace). It prints one line per test and ends with the
-- totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local DanceTempo = require("../client/DanceTempo")
local DanceCrowd = require("../DanceCrowd")
local DanceBeats: { [string]: DanceTempo.Beat } = require("../client/DanceBeats")
local ClubCues = require("../client/ClubCues")
local Transport = require("../../sound/client/Transport")
local SoundNames = require("../../sound/client/SoundNames")
local ClubBeat = require("../client/ClubBeat")
local TrackData = require("../client/Show/TrackData")
local VenueNames = require("../client/VenueNames")
local NpcAnimNames = require("../../npc/NpcAnimNames")
local NpcAnimPlace = require("../../npc/NpcAnimPlace")

local CL = Kit.ClubLife
local SECONDS_A_MINUTE = 60 -- a BPM's minute
local CLOSE = 1e-6 -- float rounding through a rate and a modulo
local TIMES = { -3.7, 0, 0.41, 12.5, 61.25, 187.9 } -- song seconds, before the downbeat too
local TEMPOS = { 87, 120, 128, 150, 174 } -- the tests' own BPMs (Kit.ClubLife.Tempo is b3's)
local DOWNBEAT = 1.85 -- the tests' first cue

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok: boolean, err: unknown = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function truthy(v: unknown, what: string)
	if not v then
		error(what, 2)
	end
end

-- two loop positions equal within CLOSE, across the wrap of a loop of `period`
local function sameLoop(a: number, b: number, period: number, what: string)
	local d = (a - b + period / 2) % period - period / 2
	if math.abs(d) > CLOSE then
		error(string.format("%s: %.6f vs %.6f", what, a, b), 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > CLOSE then
		error(string.format("%s: expected %.6f, got %.6f", what, b, a), 2)
	end
end

local function useTempo()
	DanceTempo.use({
		beats = DanceBeats,
		cues = { parse = ClubCues.parse },
		transport = Transport,
		music = SoundNames.Attr,
		fold = CL.TempoFold,
		hard = Kit.Sound.Party[CL.SoundZone],
		cycles = CL.HardCycle,
		maxRate = CL.MaxRate,
		bar = CL.BarBeats,
		steps = CL.SliderSteps,
		double = CL.DoubleStep,
		gain = CL.LockGain,
		clamp = CL.LockClamp,
		tolerance = CL.LockTolerance,
		bounce = { depth = CL.BounceDepth, attack = CL.BounceAttack, decay = CL.BounceDecay, skip = CL.BounceSkip },
		now = function()
			return 0
		end,
	})
end

-- the constant tempo's beats since the downbeat
local function beatsOf(bpm: number, seconds: number): number
	return (seconds - DOWNBEAT) * bpm / SECONDS_A_MINUTE
end

-- a stand-in AnimationTrack: Looped, TimePosition, Speed and AdjustSpeed (the speed it was set to)
type Stand = { Looped: boolean, TimePosition: number, Speed: number, AdjustSpeed: (Stand, number) -> () }
local function stand(at: number): Stand
	return {
		Looped = true,
		TimePosition = at,
		Speed = 0,
		AdjustSpeed = function(self: Stand, s: number)
			self.Speed = s
		end,
	}
end

useTempo()

test("gridSeconds: a constant tempo's seconds for beats", function()
	near(DanceTempo.gridSeconds(120, 8), 4, "8 beats at 120 BPM")
	near(DanceTempo.gridSeconds(150, beatsOf(150, 10)), 10 - DOWNBEAT, "the inverse of beatsOf")
end)

test("positionAt equals position on a constant tempo: every move, hyped or not, every step", function()
	for name, b in DanceBeats do
		for _, bpm in TEMPOS do
			for _, hyped in { false, true } do
				for _, scale in { nil :: number?, table.unpack(DanceTempo.scales(name, bpm)) } do
					for _, t in TIMES do
						local want = DanceTempo.position(name, bpm, t, DOWNBEAT, hyped, scale) :: number
						local got = DanceTempo.positionAt(name, bpm, beatsOf(bpm, t), hyped, scale) :: number
						sameLoop(got, want, b.period, name .. " at " .. bpm .. " BPM, " .. t .. " s")
					end
				end
			end
		end
	end
	truthy(DanceTempo.positionAt("NoSuchMove", 120, 4, false) == nil, "no dance: nil")
	truthy(DanceTempo.positionAt(next(DanceBeats) :: string, nil, 4, false) == nil, "no bpm: nil")
end)

test("dipAt equals dip on a constant tempo, 0 for no dance", function()
	for name in DanceBeats do
		for _, bpm in TEMPOS do
			for _, t in TIMES do
				local want = DanceTempo.dip(name, bpm, t, DOWNBEAT)
				near(DanceTempo.dipAt(name, beatsOf(bpm, t)), want, name .. " at " .. bpm .. " BPM, " .. t .. " s")
			end
		end
	end
	truthy(DanceTempo.dipAt("NoSuchMove", 3.5) == 0, "no dance: 0")
end)

test("steerAt sets the speed steer sets on a constant tempo, hyped or not, rate alone with no beats", function()
	for name, b in DanceBeats do
		for _, bpm in TEMPOS do
			for _, hyped in { false, true } do
				for _, t in TIMES do
					local from = (t * 0.37) % b.period -- somewhere off the beat, so the lock nudges
					local a, c = stand(from), stand(from)
					DanceTempo.steer(a :: any, name, bpm, t, DOWNBEAT, hyped)
					DanceTempo.steerAt(c :: any, name, bpm, beatsOf(bpm, t), hyped)
					near(c.Speed, a.Speed, name .. " at " .. bpm .. " BPM, " .. t .. " s")
				end
			end
			local c = stand(0)
			DanceTempo.steerAt(c :: any, name, bpm, nil, true)
			near(c.Speed, DanceTempo.rate(name, bpm, true), name .. ": no beats, the rate")
		end
	end
end)

-- a tempo that changes: NOMINAL BPM to KNOT beats, then FASTER; beats at song seconds, counted from DOWNBEAT
local NOMINAL, FASTER, KNOT = 128, 132, 64
local function changing(seconds: number): number
	local s = seconds - DOWNBEAT
	local knotAt = KNOT * SECONDS_A_MINUTE / NOMINAL
	if s <= knotAt then
		return s * NOMINAL / SECONDS_A_MINUTE
	end
	return KNOT + (s - knotAt) * FASTER / SECONDS_A_MINUTE
end
local function changingTime(beats: number): number
	if beats <= KNOT then
		return DOWNBEAT + beats * SECONDS_A_MINUTE / NOMINAL
	end
	return DOWNBEAT + KNOT * SECONDS_A_MINUTE / NOMINAL + (beats - KNOT) * SECONDS_A_MINUTE / FASTER
end

test("on a tempo that changes, every loop still starts on a grid beat past the knot", function()
	for name, b in DanceBeats do
		for _, hyped in { false, true } do
			local cycle = DanceTempo.cycle(name, NOMINAL, hyped) :: number
			for n = 0, 8 do
				local beat = (math.ceil(KNOT / cycle) + n) * cycle -- a loop's start, past the knot
				local at = DanceTempo.positionAt(name, NOMINAL, changing(changingTime(beat)), hyped) :: number
				sameLoop(at, b.phase, b.period, name .. " loop " .. n .. " past the knot")
			end
		end
	end
end)

test("grids: off, no key or no Track give nil (no Track warned once); on, each track's beats at its bpm", function()
	local source = ClubBeat.new({
		venue = VenueNames.Default,
		tracks = TrackData,
		tempo = if CL.Tempo ~= nil then CL.Tempo else {},
		beatsPerBar = CL.BarBeats,
		params = { energyStep = CL.ShowBeat.EnergyStep, maxLate = CL.ShowBeat.MaxLate },
		cuesOf = function(_key: string): { ClubBeat.Cue }?
			return nil
		end,
	})
	local on, warned = true, 0
	local grid = DanceTempo.grids(source, function()
		return on
	end, function(_reason: string, _detail: string?)
		warned += 1
	end)
	local key = next(TrackData) :: string
	local track = assert((source:track(key)), "the first TrackData key builds")
	local g = assert(grid(key), "on: a grid")
	truthy(grid(key) == g, "kept per track")
	truthy(g.bpm == track.bpm, "the Track's nominal bpm")
	for _, t in TIMES do
		local want = ClubBeat.beats(track, t)
		local got = g.at(t)
		truthy(want ~= nil and got ~= nil and math.abs(got - want) < CLOSE, "beats at " .. t .. " s")
	end
	truthy(grid(nil) == nil, "no key")
	truthy(grid("NoSuchTrack") == nil and warned == 1, "no Track: nil, warned")
	on = false
	truthy(grid(key) == nil, "off: nil")
end)

test("grid: the deps' lookup, nil without one", function()
	local only: DanceTempo.Grid = { bpm = NOMINAL, at = changing }
	useTempo()
	truthy(DanceTempo.grid("Any") == nil, "no lookup: nil")
	DanceTempo.use({
		beats = DanceBeats,
		cues = { parse = ClubCues.parse },
		transport = Transport,
		music = SoundNames.Attr,
		fold = CL.TempoFold,
		hard = {},
		cycles = CL.HardCycle,
		maxRate = CL.MaxRate,
		bar = CL.BarBeats,
		steps = CL.SliderSteps,
		double = CL.DoubleStep,
		gain = CL.LockGain,
		clamp = CL.LockClamp,
		tolerance = CL.LockTolerance,
		bounce = { depth = CL.BounceDepth, attack = CL.BounceAttack, decay = CL.BounceDecay, skip = CL.BounceSkip },
		now = function()
			return 0
		end,
		grid = function(key: string?): DanceTempo.Grid?
			return if key == "One" then only else nil
		end,
	})
	truthy(DanceTempo.grid("One") == only, "the lookup's grid")
	truthy(DanceTempo.grid("Other") == nil, "another key: nil")
	useTempo()
end)

test("grid by venue: the venue reaches the lookup", function()
	local only: DanceTempo.Grid = { bpm = NOMINAL, at = changing }
	DanceTempo.use({
		beats = DanceBeats,
		cues = { parse = ClubCues.parse },
		transport = Transport,
		music = SoundNames.Attr,
		fold = CL.TempoFold,
		hard = {},
		cycles = CL.HardCycle,
		maxRate = CL.MaxRate,
		bar = CL.BarBeats,
		steps = CL.SliderSteps,
		double = CL.DoubleStep,
		gain = CL.LockGain,
		clamp = CL.LockClamp,
		tolerance = CL.LockTolerance,
		bounce = { depth = CL.BounceDepth, attack = CL.BounceAttack, decay = CL.BounceDecay, skip = CL.BounceSkip },
		now = function()
			return 0
		end,
		grid = function(_key: string?, venue: string?): DanceTempo.Grid?
			return if venue == "stadium" then only else nil
		end,
	})
	truthy(DanceTempo.grid("Key", "stadium") == only, "the stadium's grid")
	truthy(DanceTempo.grid("Key") == nil, "no venue: not the stadium's grid")
	useTempo()
end)

test("grids: a key with no Track is warned once and not asked again", function()
	local asked, warned = 0, 0
	local source: ClubBeat.Source = {
		venue = VenueNames.Default,
		track = function(_self: ClubBeat.Source, _key: string?): (ClubBeat.Track?, string?)
			asked += 1
			return nil, ClubBeat.Reason.NoData
		end,
	}
	local grid = DanceTempo.grids(source, function()
		return true
	end, function(_reason: string, _detail: string?)
		warned += 1
	end)
	for _ = 1, 3 do
		truthy(grid("Missing") == nil, "nil")
	end
	truthy(asked == 1 and warned == 1, "asked and warned once")
end)

-- ---------------------------------------------------------------- DanceCrowd's grid path
local KEY = Kit.Sound.Party[CL.SoundZone][1]
local MOVE = CL.Moves.Hard[1]

local SERVER_NOW = 1763112345.5 -- a server time's magnitude, the fake's clock

-- records: the records the crowd has published
type World = { seconds: number, grid: DanceCrowd.Grid?, crowd: DanceCrowd.Crowd, records: number }
-- a crowd on KEY at NOMINAL BPM: the hand tempo's, or with `published` none in Kit and the published Tempo_<key>
local function world(on: boolean, published: boolean?): World
	local C = table.clone(CL)
	C.Tempo = if published == true then {} else { [KEY] = NOMINAL }
	C.Cues = { [KEY] = string.format("%.3f %s", DOWNBEAT, ClubCues.KIND.drop) }
	local w = {} :: World
	w.seconds = 30
	w.records = 0
	w.grid = if on then { bpm = NOMINAL, at = changing } else nil
	local env = {
		C = C,
		hard = { KEY },
		tempo = DanceTempo,
		rng = { -- no draws in these tests: the crowd's rng is never asked
			NextNumber = function(): number
				return 0
			end,
			NextInteger = function(_: any, lo: number): number
				return lo
			end,
		},
		clock = function()
			return 0
		end,
		music = function(): (string?, number?)
			return KEY, w.seconds
		end,
		eventOn = function()
			return false
		end,
		-- a published record's track is set where a client places it now (NpcAnimPlace)
		setAction = function(npc, t, rec)
			npc.action = t
			if rec ~= nil then
				w.records += 1
			end
			if t ~= nil and rec ~= nil then
				t.Speed = rec.rate
				t.TimePosition = (w.seconds - NpcAnimPlace.begins(rec)) * rec.rate
			end
		end,
		load = function()
			return nil
		end,
		drop = ClubCues.KIND.drop,
		warn = function(_message: string) end,
		grid = function(_key: string): DanceCrowd.Grid?
			return w.grid
		end,
		published = function(key: string): number?
			return if published == true and key == KEY then NOMINAL else nil
		end,
		anim = {
			clock = NpcAnimNames.Clock,
			priority = NpcAnimNames.Priority.Action,
			shotPriority = NpcAnimNames.Priority.Action2,
			serverNow = function(): number
				return SERVER_NOW
			end,
			id = function(name: string): number?
				local id = CL.Anim[name]
				return if id ~= nil and id ~= 0 then id else 1
			end,
		},
	}
	w.crowd = DanceCrowd.new(env :: any)
	return w
end

local function dancer(): any
	local t = stand(0)
	return { name = "Dancer", model = { Parent = true }, dances = { [MOVE] = t } }
end

test("the crowd on the shared beat: before the knot as the cue map's grid, past it on the changing beats", function()
	local off, on = world(false), world(true)
	local a, c = dancer(), dancer()
	off.crowd:state(a)
	on.crowd:state(c)
	local period = DanceBeats[MOVE].period
	off.crowd:perform(a, MOVE)
	on.crowd:perform(c, MOVE)
	sameLoop(c.dances[MOVE].TimePosition, a.dances[MOVE].TimePosition, period, "before the knot")
	local late = changingTime(KNOT + 37.25)
	on.seconds = late
	on.crowd:perform(c, MOVE)
	local want = DanceTempo.positionAt(MOVE, NOMINAL, changing(late), true) :: number
	sameLoop(c.dances[MOVE].TimePosition, want, period, "past the knot")
	on.grid = nil -- the switch off, or no Track: the cue map's grid at once
	on.crowd:perform(c, MOVE)
	local today = DanceTempo.position(MOVE, NOMINAL, late, DOWNBEAT, true) :: number
	sameLoop(c.dances[MOVE].TimePosition, today, period, "back on the cue map's grid")
end)

test("a track with no hand tempo takes its published one: the same place as with a hand tempo", function()
	local hand, pub = world(false), world(false, true)
	local a, c = dancer(), dancer()
	hand.crowd:state(a)
	pub.crowd:state(c)
	hand.crowd:perform(a, MOVE)
	pub.crowd:perform(c, MOVE)
	near(c.dances[MOVE].Speed, a.dances[MOVE].Speed, "the speed")
	sameLoop(c.dances[MOVE].TimePosition, a.dances[MOVE].TimePosition, DanceBeats[MOVE].period, "the place")
	local _, bpm = pub.crowd:music()
	truthy(bpm == NOMINAL, "the published tempo")
end)

test(
	"the crowd's lock publishes nothing again while the track and the move's rate stand (the clients keep the beat)",
	function()
		local w = world(true)
		local c = dancer()
		w.crowd:state(c)
		w.crowd:perform(c, MOVE)
		c.action = c.dances[MOVE]
		local published = w.records
		w.seconds = changingTime(KNOT + 9.6)
		w.crowd:lock()
		truthy(w.records == published, "no record again on the same track and rate")
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
