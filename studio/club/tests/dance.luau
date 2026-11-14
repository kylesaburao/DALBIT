-- Offline tests for ECLIPSE's dancing: DanceTempo (studio/club/client/DanceTempo.luau) and ClubDance's controller
-- (studio/club/ClubDance.luau) against the real Kit.ClubLife. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/dance.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim (beside this test) loads Kit behind those stubs. It
-- prints one line per test and ends with the totals; it exits with an error when a test fails.
-- DanceTempo's tests use their own beats and fold (Kit's shape, not its numbers), so a Kit tune doesn't move the
-- hand-worked answers; the controller's use Kit.ClubLife's values, the placeholder or generated DanceBeats, tempos of
-- their own (Kit.ClubLife.Tempo is b3's) and fakes for the npcs, the music and the clock. A seeded math.random stands
-- in for Roblox's Random. Not covered: ClubDance.start's wiring in the place and ClubDance.sticks' parts.
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local DanceTempo = require("../client/DanceTempo")
local ClubDance = require("../ClubDance")
local DanceBeats = require("../client/DanceBeats")
local ClubCues = require("../client/ClubCues")
local Transport = require("../../sound/client/Transport")
local SoundNames = require("../../sound/client/SoundNames")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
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

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local CLOSE = 1e-9 -- float rounding
local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > CLOSE then
		error(string.format("%s: expected %.6f, got %.6f", what, expected, actual), 2)
	end
end

local now = 0
local CL = Kit.ClubLife
-- DanceTempo over beats, a fold and hyped cycles (Kit's shape); MaxRate, the slider's steps and the lock's and
-- bounce's values Kit's unless given in `over` (any: an override replaces any of DanceTempo's mixed values; the test's
-- table stands in for the place's DanceTempo config)
local function useTempo(beats, fold, cycles, over: { [string]: any }?)
	local d: DanceTempo.Deps = {
		beats = beats,
		cues = { parse = ClubCues.parse },
		transport = Transport,
		music = SoundNames.Attr,
		fold = fold,
		hard = Kit.Sound.Party[CL.SoundZone],
		cycles = cycles,
		maxRate = CL.MaxRate,
		bar = CL.BarBeats,
		steps = CL.SliderSteps,
		double = CL.DoubleStep,
		gain = CL.LockGain,
		clamp = CL.LockClamp,
		tolerance = CL.LockTolerance,
		bounce = { depth = CL.BounceDepth, attack = CL.BounceAttack, decay = CL.BounceDecay, skip = CL.BounceSkip },
		now = function()
			return now
		end,
	}
	for k, v in over or {} do
		d[k] = v
	end
	DanceTempo.use(d)
end

-- ---------------------------------------------------------------- DanceTempo
-- one loop of 2 s holding 4 beats (120 BPM), its hit a quarter second in; Fast, a 1 s loop of 2 beats run in one
-- track beat while hyped (double time); Hop, an airborne one; an octave fold of the tests' own
local HIT = {
	Hit = { period = 2, beats = 4, phase = 0.25, airborne = false },
	Fast = { period = 1, beats = 2, phase = 0, airborne = false },
	Hop = { period = 1, beats = 2, phase = 0, airborne = true },
}
local CYCLES = { Hit = 4, Fast = 1, Hop = 2 }
local FOLD = { 0.75, 1.5 }

test("speed: bpm over the base tempo, halved or doubled into the fold; 1 without a tempo or an entry", function()
	useTempo(HIT, FOLD, CYCLES)
	near(DanceTempo.base("Hit") :: number, 120, "base")
	near(DanceTempo.speed("Hit", 120), 1, "on tempo")
	near(DanceTempo.speed("Hit", 150), 1.25, "150 BPM")
	near(DanceTempo.speed("Hit", 300), 1.25, "300 BPM folds to half time")
	near(DanceTempo.speed("Hit", 60), 1, "60 BPM folds to double time")
	near(DanceTempo.speed("Hit", 45), 0.75, "45 BPM doubles once, onto the fold's floor")
	near(DanceTempo.speed("Hit", nil), 1, "no tempo")
	near(DanceTempo.speed("Nope", 150), 1, "no entry")
	truthy(DanceTempo.base("Nope") == nil, "no entry has no base")
end)

test("speed with Kit's fold: every tempo lands in it at a power of two off bpm / base", function()
	local fold = CL.TempoFold
	useTempo(HIT, fold, CYCLES)
	for bpm = 40, 240, 7 do
		local s = DanceTempo.speed("Hit", bpm)
		truthy(s >= fold[1] and s <= fold[2], bpm .. " BPM: " .. s .. " outside the fold")
		local k = math.log(s / (bpm / 120), 2)
		near(k, math.round(k), bpm .. " BPM: a power of two")
	end
end)

test(
	"rate: a normal night's speed; hyped, the loop in its cycle's beats, doubled past MaxRate; 1 without a tempo",
	function()
		useTempo(HIT, FOLD, CYCLES)
		near(DanceTempo.rate("Hit", 150, false), 1.25, "a normal night: speed")
		-- hyped at 150 BPM, a 0.4 s beat: Hit's 2 s loop in 4 beats (1.6 s), 1.25; Fast's 1 s loop in one beat, 2.5
		near(DanceTempo.rate("Hit", 150, true), 1.25, "hyped, whole beat")
		near(DanceTempo.rate("Fast", 150, true), 2.5, "hyped, double time")
		eq(DanceTempo.cycle("Fast", 150, true), 1, "Fast's cycle")
		near(DanceTempo.rate("Fast", 150, true, 1 / 2), 0.625, "a player's half time: of its own beats at the tempo")
		near(DanceTempo.rate("Fast", 150, false, 2), 2.5, "a player's 2x: its own beats doubled, hyped or not")
		near(DanceTempo.rate("Hit", nil, true), 1, "no tempo")
		useTempo(HIT, FOLD, CYCLES, { maxRate = 2.4 })
		eq(DanceTempo.cycle("Fast", 150, true), 2, "past MaxRate the cycle doubles")
		near(DanceTempo.rate("Fast", 150, true), 1.25, "past MaxRate")
	end
)

test(
	"no dance (a name DanceBeats lacks, the lounge's Drink): rate 1, no position, no lock, no bounce, hyped or not",
	function()
		useTempo(HIT, FOLD, CYCLES)
		for _, hyped in { false, true } do
			near(DanceTempo.rate("Drink", 150, hyped), 1, "rate")
			truthy(DanceTempo.position("Drink", 150, 10, 1.5, hyped) == nil, "position")
			truthy(DanceTempo.cycle("Drink", 150, hyped) == nil, "cycle")
			local t = { TimePosition = 0.3, Speed = 1, set = 0 }
			function t:AdjustSpeed(v)
				self.Speed = v
				self.set += 1
			end
			DanceTempo.steer(t, "Drink", 150, 10, 1.5, hyped)
			near(t.Speed, 1, "steered speed")
			eq(t.set, 0, "never set: it stays at 1")
		end
		near(DanceTempo.dip("Drink", 150, 10, 0), 0, "bounce")
		near(DanceTempo.scale("Drink", 150, 2, true), 1, "the slider's step")
	end
)

test("position on a normal night: the hit on the track's beat grid, hand-worked", function()
	useTempo(HIT, FOLD, CYCLES)
	-- 150 BPM: speed 1.25, a track beat 0.4 s. At 10 s with the downbeat at 1.5 s, 8.5 s is 21.25 beats in, a quarter
	-- beat past one. The loop has run 8.5 * 1.25 = 10.625 authored seconds past its hit: 0.25 + 10.625 = 10.875, mod 2
	-- = 0.875, which is 1.25 authored beats (of 0.5 s) past the hit: the same quarter beat past one
	near(DanceTempo.position("Hit", 150, 10, 1.5, false) :: number, 0.875, "mid-track")
	near(DanceTempo.position("Hit", 150, 1.5, 1.5, false) :: number, 0.25, "on the downbeat the hit plays")
	-- before the downbeat: -0.5 * 1.25 + 0.25 = -0.375, mod 2 = 1.625
	near(DanceTempo.position("Hit", 150, 1, 1.5, false) :: number, 1.625, "before the downbeat")
	-- 300 BPM folds to 1.25 too: a 0.2 s beat, 42.5 of them, half a beat past one; 0.875 is 1.25 authored beats past
	-- the hit, a half time beat (two track beats) a quarter of the way in: half a track beat
	near(DanceTempo.position("Hit", 300, 10, 1.5, false) :: number, 0.875, "half time")
	truthy(DanceTempo.position("Hit", nil, 10, 1.5, false) == nil, "no tempo")
end)

test("position hyped: double time, hand-worked", function()
	useTempo(HIT, FOLD, CYCLES)
	-- Fast at 150 BPM runs 2.5 authored seconds a second: 8.5 s past the downbeat is 21.25 authored seconds, mod 1 =
	-- 0.25, a quarter loop, a quarter of its one-beat cycle: the quarter beat past one the track is at
	near(DanceTempo.position("Fast", 150, 10, 1.5, true) :: number, 0.25, "mid-track")
	near(DanceTempo.position("Fast", 150, 1.5, 1.5, true) :: number, 0, "on the downbeat")
end)

test("correct: the error wrapped to half a loop, the nudge LockGain times its share, within LockClamp", function()
	useTempo(HIT, FOLD, CYCLES, { gain = 1, clamp = 0.1, tolerance = 0.03 })
	-- a loop of 2, behind by 0.1: rate * (1 + 0.1 / 2)
	near(DanceTempo.correct(1.0, 1.1, 1.25, 2), 1.25 * 1.05, "behind")
	near(DanceTempo.correct(1.1, 1.0, 1.25, 2), 1.25 * 0.95, "ahead")
	-- 1.9 to 0.05 is 0.15 ahead across the wrap, not 1.85 behind
	near(DanceTempo.correct(1.9, 0.05, 1, 2), 1 * 1.075, "across the wrap")
	near(DanceTempo.correct(0, 0.8, 1, 2), 1.1, "clamped")
	near(DanceTempo.correct(1, 1.01, 1, 2), 1, "inside half the tolerance: no nudge")
end)

test("track: key and seconds from Track, TrackStart and PausedAt", function()
	useTempo(HIT, FOLD, CYCLES)
	local attrs: { [string]: unknown } = {}
	-- a stand-in for the AudioPlayer: it has only GetAttribute (DanceTempo.Attributed)
	local player: DanceTempo.Attributed = {
		GetAttribute = function(_: DanceTempo.Attributed, name: string): unknown?
			return attrs[name]
		end,
	}
	now = 112.5
	local key, seconds = DanceTempo.track(player)
	truthy(key == nil and seconds == nil, "no track")
	attrs[SoundNames.Attr.Track] = "A"
	key, seconds = DanceTempo.track(player)
	truthy(key == "A" and seconds == nil, "a track with no start")
	attrs[SoundNames.Attr.TrackStart] = 100
	key, seconds = DanceTempo.track(player)
	truthy(key == "A", "the key")
	near(seconds :: number, 12.5, "playing: now - TrackStart")
	attrs[SoundNames.Attr.PausedAt] = 30
	key, seconds = DanceTempo.track(player)
	near(seconds :: number, 30, "paused: PausedAt")
end)

test("downbeat: the map's first cue, its start with none", function()
	useTempo(HIT, FOLD, CYCLES)
	near(DanceTempo.downbeat("5.5 break, 2.25 drop, 9 burst"), 2.25, "first cue")
	near(DanceTempo.downbeat(""), 0, "empty map")
	near(DanceTempo.downbeat(nil), 0, "no map")
end)

test("hyped: the event on or a hard track", function()
	useTempo(HIT, FOLD, CYCLES)
	local hard, club = Kit.Sound.Party[CL.SoundZone][1], Kit.Sound.Playlists[CL.SoundZone][1]
	truthy(not DanceTempo.hyped(false, club), "a normal night, a club track")
	truthy(DanceTempo.hyped(false, hard), "a normal night, a hard track")
	truthy(DanceTempo.hyped(true, club), "the event, a club track")
	truthy(not DanceTempo.hyped(false, nil), "no track")
	truthy(DanceTempo.hyped(true, nil), "no track, the event on")
	truthy(not DanceTempo.hyped(false, "NoSuchTrack"), "an unknown track")
end)

-- ---------------------------------------------------------------- the rule against Kit and DanceBeats
local CLOSE_BEAT = 1e-6 -- a cycle this close to a whole number of beats is whole (float rounding through the rate)
local function whole(x: number): boolean
	return math.abs(x - math.round(x)) < CLOSE_BEAT
end
local function beatsOf(name, bpm, hyped, scale)
	return DanceBeats[name].period / DanceTempo.rate(name, bpm, hyped, scale) * bpm / 60
end

test(
	"HardCycle: every DanceBeats animation has one, its beats or half of them, whole beats, whole bars from a bar up",
	function()
		local n = 0
		for name, b in DanceBeats do
			n += 1
			local c = CL.HardCycle[name]
			truthy(c, name .. ": no HardCycle")
			truthy(c == b.beats or c == b.beats / 2, name .. ": " .. tostring(c) .. " is neither its beats nor half")
			truthy(c % 1 == 0, name .. ": not whole beats")
			truthy(c < CL.BarBeats or c % CL.BarBeats == 0, name .. ": not whole bars")
			truthy(CL.Anim[name], name .. ": no Kit.ClubLife.Anim id")
		end
		for name in CL.HardCycle do
			truthy(DanceBeats[name], "HardCycle." .. name .. ": not in DanceBeats")
		end
		for name in CL.Anim do
			truthy(DanceBeats[name] or table.find(CL.GearOnce, name), "Anim." .. name .. ": not in DanceBeats")
		end
		truthy(n > 0, "DanceBeats is empty")
	end
)

test("the lock is stable: LockGain * MaxRate * LockTick under the shortest loop", function()
	local shortest = math.huge
	for _, b in DanceBeats do
		shortest = math.min(shortest, b.period)
	end
	truthy(CL.LockGain * CL.MaxRate * CL.LockTick < shortest, "the lock would overshoot")
end)

test(
	"every cycle ends on a beat: hyped whole beats (whole bars from a bar up), a normal night's too, at every track's BPM",
	function()
		useTempo(DanceBeats, CL.TempoFold, CL.HardCycle)
		for key, bpm in CL.Tempo do
			for name in DanceBeats do
				for _, hyped in { true, false } do
					local c = beatsOf(name, bpm, hyped)
					local what = name .. " at " .. key .. (if hyped then " hyped" else "")
					truthy(whole(c), what .. ": " .. c .. " beats")
					truthy(
						c < CL.BarBeats + 0.5 or whole(c / CL.BarBeats),
						what .. ": " .. c .. " beats, not whole bars"
					)
					near(c, DanceTempo.cycle(name, bpm, hyped) :: number, what .. ": cycle")
				end
			end
		end
	end
)

test("long moves start on a bar's downbeat, every move on a beat, counted from the cue map's first cue", function()
	useTempo(DanceBeats, CL.TempoFold, CL.HardCycle)
	for key, bpm in CL.Tempo do
		local downbeat = DanceTempo.downbeat(CL.Cues[key])
		for name, b in DanceBeats do
			for _, hyped in { true, false } do
				local rate = DanceTempo.rate(name, bpm, hyped)
				local c = DanceTempo.cycle(name, bpm, hyped) :: number
				for n = 0, 6 do
					-- the nth loop's beat 0 after the downbeat: where position comes back to phase
					local t = downbeat + n * b.period / rate
					local off = (DanceTempo.position(name, bpm, t, downbeat, hyped) :: number) - b.phase
					near((off + b.period / 2) % b.period - b.period / 2, 0, name .. " loop " .. n .. " at its hit")
					local beat = (t - downbeat) * bpm / 60
					truthy(whole(beat), name .. " at " .. key .. ": loop " .. n .. " starts off the beat")
					if c >= CL.BarBeats then
						truthy(
							whole(beat / CL.BarBeats),
							name .. " at " .. key .. ": loop " .. n .. " off a bar's downbeat"
						)
					end
				end
			end
		end
	end
end)

-- the double-time moves: a cycle of half their beats
local DOUBLE = {}
for name, b in DanceBeats do
	if CL.HardCycle[name] == b.beats / 2 then
		DOUBLE[name] = true
	end
end

test(
	"rates: slow moves never past their whole-beat rate, none past MaxRate, every double-time move double on every track",
	function()
		useTempo(DanceBeats, CL.TempoFold, CL.HardCycle)
		truthy(not DOUBLE.BerlinSway and not DOUBLE.Liquid, "BerlinSway or Liquid in double time")
		for key, bpm in CL.Tempo do
			for name, b in DanceBeats do
				local r = DanceTempo.rate(name, bpm, true)
				local wholeBeat = b.period / (b.beats * 60 / bpm)
				truthy(r <= CL.MaxRate, name .. " at " .. key .. ": " .. r .. " past MaxRate")
				if DOUBLE[name] then
					near(r, 2 * wholeBeat, name .. " at " .. key .. ": double time")
				else
					near(r, wholeBeat, name .. " at " .. key .. ": its whole-beat rate")
				end
			end
		end
	end
)

test("club tracks on a normal night are unchanged: the track's tempo, folded, from the old offset", function()
	useTempo(DanceBeats, CL.TempoFold, CL.HardCycle)
	for _, key in Kit.Sound.Playlists[CL.SoundZone] do
		local bpm = CL.Tempo[key]
		local downbeat = DanceTempo.downbeat(CL.Cues[key])
		for name, b in DanceBeats do
			local s = bpm / (60 * b.beats / b.period)
			while s > CL.TempoFold[2] do
				s /= 2
			end
			while s < CL.TempoFold[1] do
				s *= 2
			end
			near(DanceTempo.rate(name, bpm, false), s, name .. " at " .. key)
			for _, t in { 0, 17.3, 95.25 } do
				near(
					DanceTempo.position(name, bpm, t, downbeat, false) :: number,
					((t - downbeat) * s + b.phase) % b.period,
					name .. " at " .. key .. ", " .. t .. " s"
				)
			end
		end
	end
end)

test(
	"the lock: 10 simulated minutes at each track's BPM, every loop's error under LockTolerance once settled",
	function()
		useTempo(DanceBeats, CL.TempoFold, CL.HardCycle)
		local MINUTES = 10
		local SETTLE = 20 -- seconds a start a quarter loop off takes to pull in at LockClamp, with room
		local DRIFT = 0.005 -- the track's own playback off its set speed by half a percent (frame stepping, replication)
		local JITTER = 1 / 60 -- a lock tick late by up to a frame
		math.randomseed(7)
		local worst = 0
		for key, bpm in CL.Tempo do
			local downbeat = DanceTempo.downbeat(CL.Cues[key])
			for name, b in DanceBeats do
				local t = 30
				local rate = DanceTempo.rate(name, bpm, true)
				local track = { Speed = rate, Looped = true }
				track.TimePosition = ((DanceTempo.position(name, bpm, t, downbeat, true) :: number) + b.period / 4)
					% b.period
				function track:AdjustSpeed(v)
					self.Speed = v
				end
				local stop = t + MINUTES * 60
				while t < stop do
					local dt = CL.LockTick + math.random() * JITTER
					t += dt
					track.TimePosition = (track.TimePosition + dt * track.Speed * (1 + DRIFT)) % b.period
					DanceTempo.steer(track, name, bpm, t, downbeat, true)
					if t > 30 + SETTLE then
						local target = DanceTempo.position(name, bpm, t, downbeat, true) :: number
						local err = math.abs((target - track.TimePosition + b.period / 2) % b.period - b.period / 2)
							/ rate
						worst = math.max(worst, err)
						truthy(
							err < CL.LockTolerance,
							string.format("%s at %s: %.4f s off at %.1f s", name, key, err, t)
						)
					end
				end
			end
		end
		print(
			string.format("      the lock's worst settled error: %.4f s (LockTolerance %.3f)", worst, CL.LockTolerance)
		)
	end
)

-- the track beats until a loop of `loop` beats starts back on the grid: the fewest loops making whole beats, up to the
-- slowest step's loop
local function realign(loop: number, within: number): number?
	local n = 1
	while n * loop <= within + CLOSE_BEAT do
		if whole(n * loop) then
			return math.round(n * loop)
		end
		n += 1
	end
	return nil
end

test(
	"the slider's steps at each track's BPM: every move more than two, on the beat, within MaxRate, 2x for double time only",
	function()
		useTempo(DanceBeats, CL.TempoFold, CL.HardCycle)
		local slowest = CL.SliderSteps[1]
		for key, bpm in CL.Tempo do
			eq(table.concat(DanceTempo.scales("BerlinSway", bpm), ","), "0.5,1,1.5", "BerlinSway at " .. key)
			eq(table.concat(DanceTempo.scales("Hakken", bpm), ","), "0.5,1,1.5,2", "Hakken at " .. key)
			for _, name in CL.Dances do
				local b = DanceBeats[name]
				local double = CL.HardCycle[name] < b.beats
				local steps = DanceTempo.scales(name, bpm)
				local what = name .. " at " .. key
				truthy(#steps > 2, what .. ": " .. table.concat(steps, ",") .. ", two steps or fewer")
				truthy(table.find(steps, 1), what .. ": no 1x")
				eq(table.find(steps, CL.DoubleStep) ~= nil, double, what .. ": 2x offered to a double-time move only")
				local cycle = beatsOf(name, bpm, false, 1)
				for _, m in steps do
					truthy(DanceTempo.rate(name, bpm, true, m) <= CL.MaxRate, what .. " x" .. m .. ": over MaxRate")
					local span = realign(beatsOf(name, bpm, true, m), cycle / slowest)
					truthy(span, what .. " x" .. m .. ": its loop never lands back on the beat")
					truthy(
						(span :: number) < CL.BarBeats or (span :: number) % CL.BarBeats == 0,
						what
							.. " x"
							.. m
							.. ": lands back on the beat after "
							.. tostring(span)
							.. " beats, not whole bars"
					)
				end
				if double then
					near(
						DanceTempo.rate(name, bpm, false, CL.DoubleStep),
						DanceTempo.rate(name, bpm, true),
						what .. ": DoubleStep is its HardCycle"
					)
				end
			end
		end
		-- 1.5 on a 4-beat loop: three loops in 8 beats, two bars; on a 2-beat loop, three in 4 beats, a bar
		near(realign(beatsOf("BerlinSway", 120, false, 1.5), 8) :: number, 8, "BerlinSway at 1.5 realigns in two bars")
		near(realign(beatsOf("Hakken", 120, false, 1.5), 4) :: number, 4, "Hakken at 1.5 realigns in a bar")
	end
)

test(
	"the slider's step: the nearest (the larger on a tie); untouched, the HardCycle step for double time while hyped",
	function()
		useTempo(DanceBeats, CL.TempoFold, CL.HardCycle)
		local hardstyle = CL.Tempo.EclipseHardstyle
		eq(DanceTempo.scale("BerlinSway", hardstyle, CL.Client.SliderMin, true), 0.5, "the bottom")
		eq(DanceTempo.scale("BerlinSway", hardstyle, CL.Client.SliderMax, true), 1.5, "a slow move's top: 1.5x")
		eq(DanceTempo.scale("Hakken", hardstyle, CL.Client.SliderMax, true), 2, "a double-time move's top: 2x")
		eq(DanceTempo.scale("BerlinSway", hardstyle, 0.73, false), 0.5, "0.73: half time")
		eq(DanceTempo.scale("BerlinSway", hardstyle, 0.75, false), 1, "the tie between 0.5 and 1, the larger")
		eq(DanceTempo.scale("Hakken", hardstyle, 1.3, false), 1.5, "1.3: 1.5x")
		eq(
			DanceTempo.scale("Hakken", hardstyle, nil, true),
			CL.DoubleStep,
			"Hakken untouched while hyped: its HardCycle"
		)
		eq(DanceTempo.scale("Hakken", hardstyle, nil, false), 1, "Hakken untouched on a club track: 1x")
		eq(DanceTempo.scale("BerlinSway", hardstyle, nil, true), 1, "a slow move untouched while hyped: 1x")
		eq(table.concat(DanceTempo.scales("Hakken", nil), ","), "1", "no tempo: 1x alone")
	end
)

test("the slider's steps, hand-worked: a 3-beat loop drops half time, and 2x past MaxRate is dropped", function()
	-- Three: a 1.5 s loop of 3 beats (120 BPM). Half time is 6 beats, not whole bars; at 1.5x it is 2 beats, on the beat
	-- every loop. Quick: double time; at 120 BPM its 2x is a rate of 2, dropped under a MaxRate of 1.8
	local beats = {
		Three = { period = 1.5, beats = 3, phase = 0, airborne = false },
		Quick = { period = 1, beats = 2, phase = 0, airborne = false },
		Slow = { period = 1, beats = 2, phase = 0, airborne = false },
	}
	useTempo(beats, FOLD, { Three = 3, Quick = 1, Slow = 2 })
	eq(table.concat(DanceTempo.scales("Three", 120), ","), "1,1.5", "Three's steps")
	eq(table.concat(DanceTempo.scales("Quick", 120), ","), "0.5,1,1.5,2", "Quick's steps")
	eq(table.concat(DanceTempo.scales("Slow", 120), ","), "0.5,1,1.5", "Slow's steps: the same loop on its own beats")
	useTempo(beats, FOLD, { Three = 3, Quick = 1, Slow = 2 }, { maxRate = 1.8 })
	eq(table.concat(DanceTempo.scales("Quick", 120), ","), "0.5,1,1.5", "Quick's 2x past MaxRate: dropped")
	eq(DanceTempo.scale("Quick", 120, nil, true), 1, "untouched with 2x dropped: 1x")
end)

test(
	"the lock at 1.5x: 10 simulated minutes on each hard track, every loop's error under LockTolerance once settled",
	function()
		useTempo(DanceBeats, CL.TempoFold, CL.HardCycle)
		local MINUTES = 10
		local SETTLE = 20 -- seconds a start a quarter loop off takes to pull in at LockClamp, with room
		local DRIFT = 0.005 -- the track's own playback off its set speed by half a percent (frame stepping, replication)
		local JITTER = 1 / 60 -- a lock tick late by up to a frame
		local STEP = 1.5
		math.randomseed(11)
		local worst = 0
		for _, key in Kit.Sound.Party[CL.SoundZone] do
			local bpm = CL.Tempo[key]
			local downbeat = DanceTempo.downbeat(CL.Cues[key])
			for _, name in CL.Dances do
				local b = DanceBeats[name]
				local t = 30
				local rate = DanceTempo.rate(name, bpm, true, STEP)
				local track = { Speed = rate, Looped = true }
				track.TimePosition = (
					(DanceTempo.position(name, bpm, t, downbeat, true, STEP) :: number) + b.period / 4
				) % b.period
				function track:AdjustSpeed(v)
					self.Speed = v
				end
				local stop = t + MINUTES * 60
				while t < stop do
					local dt = CL.LockTick + math.random() * JITTER
					t += dt
					track.TimePosition = (track.TimePosition + dt * track.Speed * (1 + DRIFT)) % b.period
					DanceTempo.steer(track, name, bpm, t, downbeat, true, STEP)
					if t > 30 + SETTLE then
						local target = DanceTempo.position(name, bpm, t, downbeat, true, STEP) :: number
						local err = math.abs((target - track.TimePosition + b.period / 2) % b.period - b.period / 2)
							/ rate
						worst = math.max(worst, err)
						truthy(
							err < CL.LockTolerance,
							string.format("%s at %s: %.4f s off at %.1f s", name, key, err, t)
						)
					end
				end
			end
		end
		print(
			string.format(
				"      the lock's worst settled error at 1.5x: %.4f s (LockTolerance %.3f)",
				worst,
				CL.LockTolerance
			)
		)
	end
)

test(
	"the bounce: deepest on the beat, easing in before and out after, zero for an airborne move or a deck loop",
	function()
		useTempo(DanceBeats, CL.TempoFold, CL.HardCycle)
		local bpm, downbeat = 150, 1.5
		local beat = 60 / bpm
		near(DanceTempo.dip("Hakken", bpm, downbeat + 3 * beat, downbeat), CL.BounceDepth, "on the beat")
		local STEPS = 200
		for i = 0, STEPS - 1 do
			local t = downbeat + 3 * beat + i / STEPS * beat
			local d = DanceTempo.dip("Hakken", bpm, t, downbeat)
			truthy(d >= 0 and d <= CL.BounceDepth + CLOSE, "the dip at " .. i .. " is outside 0..BounceDepth")
			if i > 0 and i / STEPS < 1 - CL.BounceAttack then
				truthy(d < DanceTempo.dip("Hakken", bpm, t - beat / STEPS, downbeat), "not easing out at " .. i)
			end
			near(DanceTempo.dip("Jump", bpm, t, downbeat), 0, "Jump (airborne)")
			near(DanceTempo.dip("Jumpstyle", bpm, t, downbeat), 0, "Jumpstyle (airborne)")
			for _, name in CL.BounceSkip do
				near(DanceTempo.dip(name, bpm, t, downbeat), 0, name .. " (BounceSkip)")
			end
		end
		near(
			DanceTempo.dip("DjHandsUp", bpm, downbeat + 3 * beat, downbeat),
			CL.BounceDepth,
			"a DJ off the decks bounces"
		)
		eq(CL.Client.BounceSkip, table.concat(CL.BounceSkip, ","), "published for the clients")
		truthy(
			DanceTempo.dip("Hakken", bpm, downbeat + 3 * beat - CL.BounceAttack * beat / 2, downbeat) > 0,
			"no ease in"
		)
		near(
			DanceTempo.dip("Hakken", bpm, downbeat + (3 + (1 - CL.BounceAttack)) * beat, downbeat),
			0,
			"rests where the ease in starts"
		)
	end
)

-- ---------------------------------------------------------------- the controller
local HARD_KEY, CLUB_KEY = Kit.Sound.Party.Eclipse[1], Kit.Sound.Playlists.Eclipse[1]
local BPM = { [HARD_KEY] = 150, [CLUB_KEY] = 125 }

math.randomseed(1)
local rng = {
	NextNumber = function(_, a: number?, b: number?): number
		local lo, hi = a or 0, b or 1
		return lo + (hi - lo) * math.random()
	end,
	NextInteger = function(_, a: number, b: number): number
		return math.random(a, b)
	end,
}

-- Roblox's Random.new(seed) for ClubDance.lag: an xorshift32 over the seed, stepped a few times so near seeds part
local XOR_MIX, WARM = 0x9E3779B9, 8 -- the golden ratio's bits, so a seed of 0 is no stuck state; steps before use
local function newRandom(seed: number)
	local x = bit32.bxor(seed, XOR_MIX)
	local function step(): number
		x = bit32.bxor(x, bit32.lshift(x, 13))
		x = bit32.bxor(x, bit32.rshift(x, 17))
		x = bit32.bxor(x, bit32.lshift(x, 5))
		return x
	end
	for _ = 1, WARM do
		step()
	end
	return {
		NextNumber = function(): number
			return step() / 2 ^ 32
		end,
	}
end

-- a controller over fakes: w.key, w.seconds and w.speed (nil: 1) are the music, w.event the event mode, w.now the clock;
-- every npc stands at its x, z
local function world()
	local C = table.clone(CL)
	C.Tempo = BPM
	local w = { key = CLUB_KEY, seconds = 30, speed = nil :: number?, event = false, now = 0, sticksOn = 0 }
	useTempo(DanceBeats, CL.TempoFold, CL.HardCycle)
	w.crowd = ClubDance.new({
		C = C,
		hard = Kit.Sound.Party.Eclipse,
		tempo = DanceTempo,
		rng = rng,
		clock = function()
			return w.now
		end,
		music = function()
			return w.key, w.seconds, w.speed
		end,
		eventOn = function()
			return w.event
		end,
		setAction = function(npc, t)
			npc.action = t
		end,
		load = function(_, name)
			return { name = name, AdjustSpeed = function() end, TimePosition = 0 }
		end,
		flat = function(npc)
			return npc.x, npc.z
		end,
		moving = function()
			return false
		end,
		facing = function(npc)
			return npc.rot
		end,
		setFacing = function(npc, r)
			npc.rot = r
		end,
		toward = function(_, other)
			return other
		end,
		sticks = function()
			w.sticksOn += 1
			return function()
				w.sticksOn -= 1
			end
		end,
		random = newRandom,
		drop = ClubCues.KIND.drop,
		warn = function(_message: string) end,
	})
	return w
end

-- an npc with every move loaded (the pair's partner too, once asked for), at x on a line; extra (any: its fields are
-- any of the npc's) is set on it
local function npc(x: number, extra: { [string]: any }?)
	local n = { name = "Dancer" .. x, x = x, z = 0, rot = "dj", model = { Parent = true }, dances = {} }
	for _, name in CL.Dances do
		n.dances[name] = {
			name = name,
			AdjustSpeed = function(self, s)
				self.speed = s
			end,
			TimePosition = 0,
		}
	end
	for k, v in extra or {} do
		n[k] = v
	end
	return n
end

local function setOf(name: string): string
	for set, list in CL.Moves do
		if table.find(list, name) then
			return set
		end
	end
	error("no set for " .. name)
end

-- each set's share of n draws by one npc
local function shares(w, who, n: number)
	local counts = {}
	for _ = 1, n do
		w.crowd:play(who)
		local set = setOf(who.club.name)
		counts[set] = (counts[set] or 0) + 1
	end
	for set, c in counts do
		counts[set] = c / n
	end
	return counts
end

local DRAWS = 20000
local SIGMAS = 4 -- a share within this many standard errors of its expected value
local function within(got: { [string]: number }, expected: { [string]: number }, what: string)
	for _, set in CL.MoveOrder do
		local p, g = expected[set] or 0, got[set] or 0
		local tolerance = SIGMAS * math.sqrt(p * (1 - p) / DRAWS)
		truthy(
			math.abs(g - p) <= tolerance,
			string.format("%s: %s drawn %.4f, expected %.4f within %.4f", what, set, g, p, tolerance)
		)
	end
end

test("the mix: each set's share of many draws is Kit.ClubLife.Mix's, on a hard and a club track", function()
	local w = world()
	w.key = HARD_KEY
	within(shares(w, npc(0), DRAWS), CL.Mix.Hard, "hard track")
	w.key = CLUB_KEY
	within(shares(w, npc(0), DRAWS), CL.Mix.Club, "club track")
end)

test(
	"the mix after a drop: on a hard track or in the event the hard share is lifted for DropBoost phrases, then back",
	function()
		local w = world()
		w.key = HARD_KEY
		w.crowd:cue({ track = HARD_KEY, kind = "drop", time = w.seconds, peak = false })
		within(shares(w, npc(0), DRAWS), ClubDance.weights(CL, "Hard", true, false), "a hard track, boosted")
		w.now += CL.DropBoost * CL.PhraseBeats * 60 / BPM[HARD_KEY]
		within(shares(w, npc(0), DRAWS), CL.Mix.Hard, "a hard track, after the boost")
		w = world()
		w.key, w.event = CLUB_KEY, true
		w.crowd:cue({ track = CLUB_KEY, kind = "drop", time = w.seconds, peak = false })
		local boosted = ClubDance.weights(CL, "Club", true, false)
		near(boosted.Hard, CL.Mix.Club.Hard + CL.DropLift, "lifted hard share")
		within(shares(w, npc(0), DRAWS), boosted, "a club track in the event, boosted")
		w.now += CL.DropBoost * CL.PhraseBeats * 60 / BPM[CLUB_KEY]
		within(shares(w, npc(0), DRAWS), CL.Mix.Club, "a club track in the event, after the boost")
	end
)

test("a club track's drop on a normal night lifts nothing", function()
	local w = world()
	w.key = CLUB_KEY
	w.crowd:cue({ track = CLUB_KEY, kind = "drop", time = w.seconds, peak = false })
	within(shares(w, npc(0), DRAWS), CL.Mix.Club, "a club track on a normal night")
end)

test("hype DJs draw Mix.Hype: hard and arm moves only", function()
	local w = world()
	within(shares(w, npc(0, { role = "Hype" }), DRAWS), CL.Mix.Hype, "hype")
end)

test("clubbers draw more hard moves on a club track, at ClubberHard times the weight, renormalised", function()
	local w = world()
	w.key = CLUB_KEY
	local clubber = shares(w, npc(0, { clubber = true }), DRAWS)
	local other = shares(w, npc(0), DRAWS)
	truthy(clubber.Hard > other.Hard, "a clubber draws more hard moves")
	local expected = ClubDance.weights(CL, "Club", false, true)
	near(expected.Hard / expected.Club, CL.ClubberHard * CL.Mix.Club.Hard / CL.Mix.Club.Club, "hard over club")
	within(clubber, expected, "clubber")
end)

test("every move plays at DanceTempo's rate and position for the track (a club track on a normal night)", function()
	local w = world()
	w.key, w.seconds = CLUB_KEY, 47.3
	local n = npc(0)
	for _ = 1, 50 do
		w.crowd:play(n)
		local name, t = n.club.name, n.action
		near(t.speed, DanceTempo.speed(name, BPM[CLUB_KEY]), name .. " speed")
		near(
			t.TimePosition,
			DanceTempo.position(name, BPM[CLUB_KEY], w.seconds, DanceTempo.downbeat(CL.Cues[CLUB_KEY]), false) :: number,
			name .. " position"
		)
	end
end)

test("every dancer plays at the hyped rate on a hard track or in the event, a DJ the same, from the beat", function()
	local w = world()
	local dj, dancer = npc(0, { role = "Hype" }), npc(0)
	for _, case in { { HARD_KEY, false, true }, { CLUB_KEY, false, false }, { CLUB_KEY, true, true } } do
		w.key, w.seconds, w.event = case[1], 47.3, case[2]
		local bpm, downbeat = BPM[w.key], DanceTempo.downbeat(CL.Cues[w.key])
		local what = w.key .. (if w.event then " in the event" else "")
		for _ = 1, 50 do
			for _, d in { dj, dancer } do
				w.crowd:play(d)
				local name, t = d.club.name, d.action
				near(
					t.speed,
					DanceTempo.rate(name, bpm, case[3]),
					name .. (if d.role then " DJ" else " crowd") .. " speed on " .. what
				)
				near(
					t.TimePosition,
					DanceTempo.position(name, bpm, w.seconds, downbeat, case[3]) :: number,
					name .. " position on " .. what
				)
			end
		end
	end
end)

test(
	"lock: a hyped dancer off the beat is nudged back, a normal night's is set to its rate, an event change takes",
	function()
		local w = world()
		w.key, w.seconds = HARD_KEY, 47.3
		local d = npc(0)
		w.crowd:play(d)
		local name, t = d.club.name, d.action
		local bpm, downbeat = BPM[w.key], DanceTempo.downbeat(CL.Cues[w.key])
		local rate = DanceTempo.rate(name, bpm, true)
		local period = DanceBeats[name].period
		t.TimePosition = ((DanceTempo.position(name, bpm, w.seconds, downbeat, true) :: number) - period / 8) % period
		w.crowd:lock()
		truthy(t.speed > rate, name .. ": behind the beat but not sped up")
		t.TimePosition = ((DanceTempo.position(name, bpm, w.seconds, downbeat, true) :: number) + period / 8) % period
		w.crowd:lock()
		truthy(t.speed < rate, name .. ": ahead of the beat but not slowed")
		w.key = CLUB_KEY
		w.crowd:lock()
		near(t.speed, DanceTempo.rate(name, BPM[CLUB_KEY], false), "a club track on a normal night: its rate, no nudge")
		w.event = true
		w.crowd:lock()
		local hyped = DanceTempo.rate(name, BPM[CLUB_KEY], true)
		truthy(math.abs(t.speed / hyped - 1) <= CL.LockClamp + CLOSE, "the event's rate, within the lock's nudge")
	end
)

-- n dancers PairGap apart on a line, each dancing (clubbers where given), not hype DJs
local function floor(w, n: number, clubbers: number?)
	local list = {}
	for i = 1, n do
		local d = npc(i * CL.PairGap, { clubber = i <= (clubbers or 0) })
		w.crowd:play(d)
		table.insert(list, d)
	end
	return list
end

local function inMoment(list)
	local out = {}
	for _, d in list do
		if d.club.busy == "moment" then
			table.insert(out, d)
		end
	end
	return out
end

test(
	"the moment lag: 10,000 draws never early, never over the cap, the median and 5-95% band as MomentLag says",
	function()
		local L = CL.MomentLag
		local DRAWS = 10000
		local MEDIAN_CLOSE = 0.002 -- seconds: the sample median of 10,000 lognormal draws is well within 2 ms of the true one
		local BAND = { 0.028, 0.09 } -- MomentLag's comment: about 28 to 89 ms is its 5% to 95%
		local BAND_SHARE, BAND_CLOSE = 0.9, 0.02 -- about 90% in the band, give or take 2%
		local draws, inBand = {}, 0
		for i = 1, DRAWS do
			local lag = ClubDance.lag(CL, HARD_KEY, i * 0.5, "Dancer" .. i, newRandom)
			truthy(lag >= 0, "early: " .. lag)
			truthy(lag <= L.cap, "over the cap: " .. lag)
			table.insert(draws, lag)
			if lag >= BAND[1] and lag <= BAND[2] then
				inBand += 1
			end
		end
		table.sort(draws)
		local median = (draws[DRAWS / 2] + draws[DRAWS / 2 + 1]) / 2
		truthy(math.abs(median - L.median) < MEDIAN_CLOSE, string.format("median %.4f s", median))
		truthy(math.abs(inBand / DRAWS - BAND_SHARE) < BAND_CLOSE, string.format("%.3f in the band", inBand / DRAWS))
		print(
			string.format(
				"      median %.4f s, %.1f%% in 28-90 ms, the longest %.4f s",
				median,
				100 * inBand / DRAWS,
				draws[DRAWS]
			)
		)
		eq(
			ClubDance.lag(CL, HARD_KEY, 12.5, "Dancer1", newRandom),
			ClubDance.lag(CL, HARD_KEY, 12.5, "Dancer1", newRandom),
			"the same drop and dancer: the same lag"
		)
		truthy(
			ClubDance.lag(CL, HARD_KEY, 12.5, "Dancer1", newRandom)
				~= ClubDance.lag(CL, HARD_KEY, 12.5, "Dancer2", newRandom),
			"another dancer: another lag"
		)
	end
)

test("a moment's dancers start their own lag behind the beat, and the lock holds them there", function()
	local w = world()
	w.event = true
	w.key = HARD_KEY
	local list = floor(w, 8)
	w.crowd:cue({ track = w.key, kind = "drop", time = w.seconds, peak = true })
	local name = CL.Moment.Hard
	local downbeat = DanceTempo.downbeat(CL.Cues[w.key])
	local bpm = BPM[w.key]
	local dancers = inMoment(list)
	truthy(#dancers > 0, "no moment")
	for _, d in dancers do
		local lag = ClubDance.lag(CL, w.key, w.seconds, d.name, newRandom)
		local t = d.dances[name]
		near(
			t.TimePosition,
			DanceTempo.position(name, bpm, w.seconds - lag, downbeat, true) :: number,
			d.name .. ": its lag behind the beat"
		)
		w.crowd:lock()
		near(t.speed, DanceTempo.rate(name, bpm, true), d.name .. ": on its lagged grid, no nudge")
	end
end)

test("a moment takes a share in MomentShare of the free dancers, and every peak has one in the event", function()
	local N, TRIALS = 12, 200
	for _ = 1, TRIALS do
		local w = world()
		w.event = true
		local list = floor(w, N)
		w.crowd:cue({ track = w.key, kind = "drop", time = w.seconds, peak = true })
		local k = #inMoment(list)
		truthy(k >= 1, "a peak in the event had no moment")
		truthy(
			k >= math.round(CL.MomentShare[1] * N) and k <= math.round(CL.MomentShare[2] * N),
			"moment of " .. k .. " of " .. N
		)
		local name = CL.Moment[if table.find(Kit.Sound.Party.Eclipse, w.key) then "Hard" else "Club"]
		for _, d in inMoment(list) do
			truthy(d.action == d.dances[name], "a moment dancer plays " .. name)
		end
	end
end)

test("outside the event a peak has a moment at about MomentChance; a drop that is no peak, never", function()
	local TRIALS, fired = 2000, 0
	for _ = 1, TRIALS do
		local w = world()
		local list = floor(w, 4)
		w.crowd:cue({ track = w.key, kind = "drop", time = w.seconds, peak = false })
		truthy(#inMoment(list) == 0, "a drop with no peak had a moment")
		w.crowd:cue({ track = w.key, kind = "drop", time = w.seconds, peak = true })
		if #inMoment(list) > 0 then
			fired += 1
		end
	end
	local p = CL.MomentChance
	local tolerance = SIGMAS * math.sqrt(p * (1 - p) / TRIALS)
	truthy(math.abs(fired / TRIALS - p) <= tolerance, string.format("fired %.3f, expected %.3f", fired / TRIALS, p))
end)

test("a good blend's cheer is this venue's only: a firing with its zone, never one with none or another's", function()
	local zone = Kit.ClubLife.SoundZone
	truthy(ClubDance.cheers(zone, zone), "its own zone cheers")
	truthy(not ClubDance.cheers(zone, nil), "a firing with no zone does not")
	truthy(not ClubDance.cheers(zone, Kit.ShowVenues.hanmadang.Zone), "another venue's zone does not")
	truthy(not ClubDance.cheers(nil, zone), "a venue with no zone hears none")
end)

test("a cheer is a crowd moment every time, on a normal night too; with no track, nothing", function()
	for _ = 1, 50 do
		local w = world()
		local list = floor(w, 4)
		ClubDance.cheer(w.crowd)
		truthy(#inMoment(list) > 0, "a cheer had no moment")
	end
	local w = world()
	local list = floor(w, 4)
	w.key = nil
	ClubDance.cheer(w.crowd)
	eq(#inMoment(list), 0, "no track, no moment")
end)

test("every clubber is in every moment; the share is drawn over the rest", function()
	local N, CLUBBERS = 12, 4
	for _ = 1, 100 do
		local w = world()
		w.event = true
		local list = floor(w, N, CLUBBERS)
		w.crowd:cue({ track = w.key, kind = "drop", time = w.seconds, peak = true })
		local others = 0
		for _, d in list do
			if d.clubber then
				truthy(d.club.busy == "moment", "a clubber left out of a moment")
			elseif d.club.busy == "moment" then
				others += 1
			end
		end
		truthy(
			others >= math.round(CL.MomentShare[1] * (N - CLUBBERS)) and others <= N - CLUBBERS,
			"moment of " .. others .. " of the " .. N - CLUBBERS .. " others"
		)
	end
end)

test("a moment ends after MomentBeats beats, back to each dancer's move on the beat", function()
	local w = world()
	w.event = true
	local list = floor(w, 6)
	w.crowd:cue({ track = w.key, kind = "drop", time = w.seconds, peak = true })
	-- each dancer's move: drawn again at the drop (the boost), before the moment
	local moment, before = inMoment(list), {}
	for _, d in list do
		before[d] = d.club.name
	end
	w.now += CL.MomentBeats * 60 / BPM[w.key]
	w.crowd:tick()
	for _, d in moment do
		truthy(d.club.busy == nil, "still in the moment")
		truthy(d.action == d.dances[before[d]], "not back to its move")
	end
end)

test("pairs never take a dancer in a moment; a pair faces each other and plays PairMove and PairPartner", function()
	local paired = 0
	for _ = 1, 100 do
		local w = world()
		w.event = true
		local list = floor(w, 12)
		w.crowd:cue({ track = w.key, kind = "drop", time = w.seconds, peak = true })
		local moment = {}
		for _, d in inMoment(list) do
			moment[d] = true
		end
		for _ = 1, #list do
			w.crowd:pair()
		end
		for _, d in list do
			if d.club.busy == "pair" then
				paired += 1
				truthy(not moment[d], "a pair took a dancer in a moment")
				local p = d.club.partner
				truthy(p and p.club.partner == d, "partners")
				truthy(d.rot == p, "faces its partner")
				local names = { [d.action.name] = true, [p.action.name] = true }
				truthy(names[CL.PairMove] and names[CL.PairPartner], "PairMove and PairPartner")
				near(d.action.TimePosition, p.action.TimePosition, "one start")
			end
		end
	end
	truthy(paired > 0, "no pair formed in any trial")
end)

test("a pair leaving its place ends for both, and they face as they did", function()
	local w = world()
	local list = floor(w, 2)
	w.crowd:pair()
	local a, b = list[1], list[2]
	truthy(a.club.busy == "pair" and b.club.busy == "pair", "the pair formed")
	b.x += CL.SpotReach * 2
	w.crowd:tick()
	truthy(a.club.busy == nil and b.club.busy == nil, "still paired")
	truthy(a.rot == "dj", "the one in place turns back")
end)

test("held: a pair's two dancers and a moment's are held until released; the rest never", function()
	local w = world()
	local list = floor(w, 3)
	truthy(not w.crowd:held(npc(0)), "an npc ClubDance never played is held")
	w.crowd:pair()
	local paired, free = {}, {}
	for _, d in list do
		table.insert(if d.club.busy == "pair" then paired else free, d)
	end
	truthy(#paired == 2 and #free == 1, "the pair formed")
	truthy(w.crowd:held(paired[1]) and w.crowd:held(paired[2]), "a pair's dancer not held")
	truthy(not w.crowd:held(free[1]), "a free dancer held")
	w.now += CL.PairBeats * 60 / BPM[w.key]
	w.crowd:tick()
	truthy(not w.crowd:held(paired[1]) and not w.crowd:held(paired[2]), "held after the pair ended")
	w.event = true
	w.crowd:cue({ track = w.key, kind = "drop", time = w.seconds, peak = true })
	for _, d in list do
		truthy(w.crowd:held(d) == (d.club.busy == "moment"), "held is not the moment")
	end
end)

test("stickChance: StickShare's, the event's over a normal night's, a clubber's StickClubber times it", function()
	near(ClubDance.stickChance(CL, false, false), CL.StickShare.normal, "a normal night")
	near(ClubDance.stickChance(CL, true, false), CL.StickShare.event, "the event")
	truthy(ClubDance.stickChance(CL, true, false) > ClubDance.stickChance(CL, false, false), "the event not above")
	near(ClubDance.stickChance(CL, false, true), CL.StickShare.normal * CL.StickClubber, "a clubber's night")
	truthy(ClubDance.stickChance(CL, true, true) <= 1, "a clubber's event chance over 1")
end)

-- the share of n fresh dancers (extra on each, npc's) who pick the sticks up as their stint starts
local function stickShare(w, n: number, extra: { [string]: any }?): number
	for _ = 1, n do
		local d = npc(0, extra)
		w.crowd:play(d)
		w.crowd:stint(d)
	end
	return w.sticksOn / n
end

test(
	"the stint's draw: about StickShare of the dancers, more in the event, more for clubbers, never a hype DJ",
	function()
		local DRAWS = 4000
		local SPREAD = 4 * math.sqrt(0.25 / DRAWS) -- four standard deviations of a share drawn DRAWS times, at its widest
		local normal = stickShare(world(), DRAWS)
		truthy(math.abs(normal - CL.StickShare.normal) < SPREAD, "a normal night's share " .. normal)
		local w = world()
		w.event = true
		local event = stickShare(w, DRAWS)
		truthy(math.abs(event - CL.StickShare.event) < SPREAD, "the event's share " .. event)
		truthy(event > normal, "the event not above a normal night")
		local clubbers = stickShare(world(), DRAWS, { clubber = true })
		truthy(math.abs(clubbers - CL.StickShare.normal * CL.StickClubber) < SPREAD, "the clubbers' share " .. clubbers)
		local djs = world()
		djs.event = true
		eq(stickShare(djs, DRAWS, { role = "hype", clubber = true }), 0, "hype DJs' share")
	end
)

test("stickSwitch: a rise takes (b - a) / (1 - a) of those without, a fall keeps b / a of the holders", function()
	local n, e, k = CL.StickShare.normal, CL.StickShare.event, CL.StickClubber
	near(ClubDance.stickSwitch(CL, false, true, false, false), (e - n) / (1 - n), "the event starts, no sticks")
	near(ClubDance.stickSwitch(CL, true, false, false, true), 1 - n / e, "the event ends, holding")
	near(
		ClubDance.stickSwitch(CL, false, true, true, false),
		(e * k - n * k) / (1 - n * k),
		"a clubber, the event starts"
	)
	near(ClubDance.stickSwitch(CL, true, false, true, true), 1 - n / e, "a clubber, the event ends")
	eq(ClubDance.stickSwitch(CL, false, true, false, true), 0, "a holder as the event starts")
	eq(ClubDance.stickSwitch(CL, true, false, false, false), 0, "no sticks as the event ends")
	eq(ClubDance.stickSwitch(CL, true, true, false, false), 0, "no change of mode")
end)

-- the share of the stints in w (n dancers) once a tick has seen the event mode set to event, and whether every holder
-- before it still holds (event on) or every holder after it held before (event off)
local function switchTo(w, n: number, event: boolean): (number, boolean)
	local before = {}
	for _, d in w.crowd.npcs do
		before[d] = d.club.sticks ~= nil
	end
	w.event = event
	w.crowd:tick()
	local kept = true
	for _, d in w.crowd.npcs do
		local now = d.club.sticks ~= nil
		if (event and before[d] and not now) or (not event and now and not before[d]) then
			kept = false
		end
	end
	return w.sticksOn / n, kept
end

test("the event mode changing mid-stint: the share goes to the event's as it starts and back as it ends", function()
	local DRAWS = 4000
	local SPREAD = 4 * math.sqrt(0.25 / DRAWS) -- four standard deviations of a share drawn DRAWS times, at its widest
	for _, clubber in { false, true } do
		local scale = if clubber then CL.StickClubber else 1
		local who = if clubber then "clubbers: " else "dancers: "
		local w = world()
		stickShare(w, DRAWS, { clubber = clubber })
		local on, kept = switchTo(w, DRAWS, true)
		truthy(math.abs(on - CL.StickShare.event * scale) < SPREAD, who .. "the share as the event starts " .. on)
		truthy(kept, who .. "a holder put its sticks down as the event started")
		local off, keptOff = switchTo(w, DRAWS, false)
		truthy(math.abs(off - CL.StickShare.normal * scale) < SPREAD, who .. "the share as the event ends " .. off)
		truthy(keptOff, who .. "a dancer took sticks up as the event ended")
	end
	-- stints drawn in the event are not drawn again by the tick that sees it
	local w = world()
	w.event = true
	local held = stickShare(w, DRAWS) * DRAWS
	w.crowd:tick()
	eq(w.sticksOn, held, "a tick in the mode of the draw")
	-- a hype DJ never holds them, whichever way the mode goes
	local djs = world()
	stickShare(djs, DRAWS, { role = "hype", clubber = true })
	switchTo(djs, DRAWS, true)
	eq(djs.sticksOn, 0, "hype DJs as the event starts")
	switchTo(djs, DRAWS, false)
	eq(djs.sticksOn, 0, "hype DJs as the event ends")
end)

-- stints for d until one draws the sticks
local function drawSticks(w, d)
	local TRIES = 1000 -- far past any share's run of misses
	for _ = 1, TRIES do
		w.crowd:stint(d)
		if w.sticksOn > 0 then
			return
		end
	end
	error("no stint drew the sticks")
end

test("the sticks stay over every move and moment of the stint, and go when it ends", function()
	local w = world()
	local d = npc(0, { clubber = true })
	w.crowd:play(d)
	drawSticks(w, d)
	eq(w.sticksOn, 1, "one pair of sticks")
	for _ = 1, 20 do
		w.crowd:play(d)
	end
	w.crowd:perform(d, CL.Moment.Hard)
	w.event = true
	w.crowd:cue({ track = w.key, kind = "drop", time = w.seconds, peak = true })
	w.crowd:tick()
	eq(w.sticksOn, 1, "the sticks over the move changes and the moment")
	d.action = nil -- a walk back (ClubLife's setAction(npc, nil)) inside the stint
	w.crowd:tick()
	eq(w.sticksOn, 1, "the sticks over a walk back")
	w.crowd:rest(d)
	eq(w.sticksOn, 0, "the sticks after the stint")
	drawSticks(w, d)
	d.model.Parent = nil -- the dancer is gone
	w.crowd:tick()
	eq(w.sticksOn, 0, "the sticks of a dancer gone")
end)

test("tempo: a deck's speed scales the rate, on the song's beat (catches dancers off time at +8%)", function()
	local SPEED = 1.08
	local kept = 0
	for _, case in { { CLUB_KEY, false }, { HARD_KEY, true } } do
		local w = world()
		w.key, w.seconds, w.event = case[1], 47.3, case[2]
		local bpm = BPM[w.key]
		local d = npc(0)
		w.crowd:play(d)
		local name, t = d.club.name, d.action
		w.crowd:perform(d, name)
		local ownSpeed, ownPlace = t.speed, t.TimePosition
		w.speed = 1
		w.crowd:perform(d, name)
		eq(t.speed, ownSpeed, name .. ": speed 1 keeps the rate")
		eq(t.TimePosition, ownPlace, name .. ": speed 1 keeps the place")
		w.speed = SPEED
		w.crowd:perform(d, name)
		local heard = DanceTempo.rate(name, bpm * SPEED, case[2])
		near(t.speed, heard, name .. ": the rate at the heard tempo")
		-- a loop whose fold or cycle stays put keeps its place on the song's beat at the speed times its rate
		if math.abs(heard - SPEED * ownSpeed) <= CLOSE then
			kept += 1
			near(t.speed, SPEED * ownSpeed, name .. ": the speed times the track's own rate")
			near(t.TimePosition, ownPlace, name .. ": the same place on the song's beat")
		end
		if not case[2] then
			w.crowd:lock()
			near(t.speed, heard, name .. ": the lock keeps the heard rate")
		end
	end
	truthy(kept > 0, "no move kept its fold under the speed to check its place")
end)

-- ---------------------------------------------------------------- the clients' play (brief 61 item 242)
local NpcAnimNames = require("../../npc/NpcAnimNames")
local NpcAnimPlace = require("../../npc/NpcAnimPlace")
local SERVER_NOW = 1763112345.5 -- a server time's magnitude, the fake's clock

-- a world whose controller publishes (env.anim on): each setAction's record is kept on the npc as npc.rec, counted in
-- w.records
local function clientWorld()
	local w = world()
	w.records = 0
	local env = w.crowd.env :: any
	env.anim = {
		on = function(): boolean
			return true
		end,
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
	}
	env.setAction = function(n, t, rec)
		n.action = t
		n.rec = rec
		if rec ~= nil then
			w.records += 1
		end
	end
	return w
end

-- the place the server path gives name on a fresh world at the same music: its track's TimePosition and speed
local function serverPlace(name: string, speed: number?): (number, number)
	local w = world()
	w.speed = speed
	local d = npc(1)
	w.crowd:state(d)
	local t = w.crowd:perform(d, name)
	return t.TimePosition, t.speed
end

test("clients' play: a move is a Music record on the song that places it where the server path would", function()
	local w = clientWorld()
	local d = npc(1)
	w.crowd:state(d)
	local name = CL.Moves.Club[1]
	local t = w.crowd:perform(d, name)
	local rec = d.rec
	truthy(rec ~= nil, "no record")
	eq(rec.clock, NpcAnimNames.Clock.Music, "clock")
	eq(rec.track, CLUB_KEY, "the song's key")
	eq(rec.name, name, "the move's name")
	eq(rec.looped, true, "looped")
	truthy(t.speed == nil, "the server set the track's speed")
	local at, rate = serverPlace(name)
	near(rec.rate, rate, "rate")
	near((w.seconds - NpcAnimPlace.begins(rec)) * rec.rate, at, "place")
end)

test("clients' play: at a deck's speed the record's rate is per song second, its place the server path's", function()
	local w = clientWorld()
	w.speed = 1.08
	local d = npc(1)
	w.crowd:state(d)
	local name = CL.Moves.Club[1]
	w.crowd:perform(d, name)
	local at, rate = serverPlace(name, 1.08)
	near(d.rec.rate * 1.08, rate, "the real rate")
	near((w.seconds - NpcAnimPlace.begins(d.rec)) * d.rec.rate, at, "place")
end)

test("clients' play: with no song the record is on the Server clock from now, at the loop's start", function()
	local w = clientWorld()
	w.key = nil
	local d = npc(1)
	w.crowd:state(d)
	w.crowd:perform(d, CL.Moves.Club[1])
	eq(d.rec.clock, NpcAnimNames.Clock.Server, "clock")
	eq(d.rec.start, SERVER_NOW, "from now")
	eq(d.rec.track, nil, "no song")
end)

test("clients' play: lock steers nothing and publishes again only on a key or rate change", function()
	local w = clientWorld()
	local list = floor(w, 3)
	local before = w.records
	w.crowd:lock()
	eq(w.records, before, "nothing changed, nothing published")
	for _, d in list do
		truthy(d.action.speed == nil, "the lock set a track's speed")
	end
	w.key = HARD_KEY
	w.crowd:lock()
	eq(w.records, before + #list, "a new track: each dancer's record again")
	for _, d in list do
		eq(d.rec.track, HARD_KEY, "on the new song")
	end
end)

test("clients' play: a moment's records carry its lag and beats", function()
	local w = clientWorld()
	w.event = true
	local list = floor(w, 6)
	w.crowd:cue({ track = w.key, kind = "drop", time = w.seconds, peak = true })
	local held = 0
	for _, d in list do
		if d.club.busy == "moment" then
			held += 1
			eq(d.rec.beats, CL.MomentBeats, "beats")
			truthy(d.rec.lag ~= nil and d.rec.lag > 0, "a moment's lag")
		end
	end
	truthy(held > 0, "no moment formed")
end)

test("clients' play: a pair's move starts on its loop after the turn, and the pair is held that much longer", function()
	local w = clientWorld()
	local list = floor(w, 2)
	w.crowd:pair()
	local a = list[1]
	truthy(a.club.busy == "pair", "the pair formed")
	local begins = NpcAnimPlace.begins(a.rec)
	truthy(begins >= w.seconds + CL.PairTurn - CLOSE, "starts before the turn ends")
	eq(a.rec.beats, CL.PairBeats, "beats")
	near(a.club.untilT, w.now + CL.PairBeats * 60 / BPM[w.key] + (begins - w.seconds), "held until its beats are done")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
