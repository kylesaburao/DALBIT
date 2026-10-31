-- Offline tests for ECLIPSE's dancing: DanceTempo (studio/club/client/DanceTempo.luau) and ClubDance's controller
-- (studio/club/ClubDance.luau) against the real Kit.ClubLife. Run from the repo root, after the Kit copy is built:
--     sh studio/npc/tests/kit.sh && luau studio/club/tests/dance.luau
-- kit.sh writes studio/npc/tests/.kitcheck/Kit.luau (the current Kit with its Roblox stubs; see that test's header),
-- which this test requires. It prints one line per test and ends with the totals; it exits with an error when a test
-- fails.
-- DanceTempo's tests use their own beats and fold (Kit's shape, not its numbers), so a Kit tune doesn't move the
-- hand-worked answers; the controller's use Kit.ClubLife's values, the placeholder or generated DanceBeats, tempos of
-- their own (Kit.ClubLife.Tempo is b3's) and fakes for the npcs, the music and the clock. A seeded math.random stands
-- in for Roblox's Random. Not covered: ClubDance.start's wiring in the place and ClubDance.sticks' parts.
local Kit = require("../../npc/tests/.kitcheck/Kit")
local DanceTempo = require("../client/DanceTempo")
local ClubDance = require("../ClubDance")
local DanceBeats = require("../client/DanceBeats")
local ClubCues = require("../client/ClubCues")
local Transport = require("../../sound/client/Transport")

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
local function useTempo(beats, fold)
	DanceTempo.use({
		beats = beats,
		cues = ClubCues,
		transport = Transport,
		fold = fold,
		locks = Kit.ClubLife.BeatLocks,
		hard = Kit.Sound.Party[Kit.ClubLife.SoundZone],
		hardSpeed = Kit.ClubLife.HardSpeed,
		now = function()
			return now
		end,
	})
end

-- ---------------------------------------------------------------- DanceTempo
-- one loop of 2 s holding 4 beats (120 BPM), its hit a quarter second in; an octave fold of the tests' own
local HIT = { Hit = { period = 2, beats = 4, phase = 0.25 } }
local FOLD = { 0.75, 1.5 }

test("speed: bpm over the base tempo, halved or doubled into the fold; 1 without a tempo or an entry", function()
	useTempo(HIT, FOLD)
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
	local fold = Kit.ClubLife.TempoFold
	useTempo(HIT, fold)
	for bpm = 40, 240, 7 do
		local s = DanceTempo.speed("Hit", bpm)
		truthy(s >= fold[1] and s <= fold[2], bpm .. " BPM: " .. s .. " outside the fold")
		local k = math.log(s / (bpm / 120), 2)
		near(k, math.round(k), bpm .. " BPM: a power of two")
	end
end)

test("offset: the hit on the track's beat grid, hand-worked", function()
	useTempo(HIT, FOLD)
	-- 150 BPM: speed 1.25, a track beat 0.4 s. At 10 s with the downbeat at 1.5 s, 8.5 s is 21.25 beats in, a quarter
	-- beat past one. The loop has run 8.5 * 1.25 = 10.625 authored seconds past its hit: 0.25 + 10.625 = 10.875, mod 2
	-- = 0.875, which is 1.25 authored beats (of 0.5 s) past the hit: the same quarter beat past one
	near(DanceTempo.offset("Hit", 150, 10, 1.5), 0.875, "mid-track")
	near(DanceTempo.offset("Hit", 150, 1.5, 1.5), 0.25, "on the downbeat the hit plays")
	-- before the downbeat: -0.5 * 1.25 + 0.25 = -0.375, mod 2 = 1.625
	near(DanceTempo.offset("Hit", 150, 1, 1.5), 1.625, "before the downbeat")
	-- 300 BPM folds to 1.25 too: a 0.2 s beat, 42.5 of them, half a beat past one; 0.875 is 1.25 authored beats past
	-- the hit, a half time beat (two track beats) a quarter of the way in: half a track beat
	near(DanceTempo.offset("Hit", 300, 10, 1.5), 0.875, "half time")
	near(DanceTempo.offset("Nope", 150, 10, 1.5), 0, "no entry")
end)

test("track: key and seconds from Track, TrackStart and PausedAt", function()
	useTempo(HIT, FOLD)
	local attrs = {}
	local player = {
		GetAttribute = function(_, name)
			return attrs[name]
		end,
	}
	now = 112.5
	local key, seconds = DanceTempo.track(player :: any)
	truthy(key == nil and seconds == nil, "no track")
	attrs.Track = "A"
	key, seconds = DanceTempo.track(player :: any)
	truthy(key == "A" and seconds == nil, "a track with no start")
	attrs.TrackStart = 100
	key, seconds = DanceTempo.track(player :: any)
	truthy(key == "A", "the key")
	near(seconds :: number, 12.5, "playing: now - TrackStart")
	attrs.PausedAt = 30
	key, seconds = DanceTempo.track(player :: any)
	near(seconds :: number, 30, "paused: PausedAt")
end)

test("downbeat: the map's first cue, its start with none", function()
	useTempo(HIT, FOLD)
	near(DanceTempo.downbeat("5.5 break, 2.25 drop, 9 burst"), 2.25, "first cue")
	near(DanceTempo.downbeat(""), 0, "empty map")
	near(DanceTempo.downbeat(nil), 0, "no map")
end)

test("snap: the nearest beat lock, the larger on a tie; lock is speed times it", function()
	useTempo(HIT, FOLD)
	local L = Kit.ClubLife.BeatLocks
	near(DanceTempo.snap(1.4), 3 / 2, "1.4")
	near(DanceTempo.snap(1.2), 1, "1.2, nearer 1 than 3/2")
	near(DanceTempo.snap(1.25), 3 / 2, "1.25, the tie, the larger")
	near(DanceTempo.snap(1), 1, "1")
	near(DanceTempo.snap(1.8), 2, "1.8")
	for i = 1, #L - 1 do
		near(DanceTempo.snap((L[i] + L[i + 1]) / 2), L[i + 1], "the tie between " .. L[i] .. " and " .. L[i + 1])
	end
	for _, bpm in { 120, 150, 300 } do
		near(DanceTempo.lock("Hit", bpm, 1), DanceTempo.speed("Hit", bpm), bpm .. " BPM, target 1")
		near(DanceTempo.lock("Hit", bpm, 1.4), DanceTempo.speed("Hit", bpm) * 1.5, bpm .. " BPM, target 1.4")
	end
end)

test("hype: HardSpeed in the event or on a hard track, else 1; locked, it snaps to 3/2", function()
	useTempo(HIT, FOLD)
	local hard, club = Kit.Sound.Party[Kit.ClubLife.SoundZone][1], Kit.Sound.Playlists[Kit.ClubLife.SoundZone][1]
	local H = Kit.ClubLife.HardSpeed
	near(DanceTempo.hype(false, club), 1, "a normal night, a club track")
	near(DanceTempo.hype(false, hard), H, "a normal night, a hard track")
	near(DanceTempo.hype(true, club), H, "the event, a club track")
	near(DanceTempo.hype(true, hard), H, "the event, a hard track")
	near(DanceTempo.hype(false, nil), 1, "no track")
	near(DanceTempo.hype(true, nil), H, "no track, the event on")
	near(DanceTempo.hype(false, "NoSuchTrack"), 1, "an unknown track")
	near(DanceTempo.snap(H), 3 / 2, "HardSpeed's lock")
	near(DanceTempo.lock("Hit", 150, DanceTempo.hype(false, hard)), DanceTempo.speed("Hit", 150) * 3 / 2, "a hard track's lock")
end)

test("offset at a lock's speed: beat 0 on the downbeat, a speed given overrides the tempo's", function()
	useTempo(HIT, FOLD)
	-- 150 BPM at 1.5x: 1.875 authored seconds a track second; 2 s past the downbeat, 3.75 + 0.25 = 4, mod 2 = 0
	near(DanceTempo.offset("Hit", 150, 1.5, 1.5, 1.875), 0.25, "on the downbeat the hit plays")
	near(DanceTempo.offset("Hit", 150, 3.5, 1.5, 1.875), 0, "two seconds on")
end)

-- ---------------------------------------------------------------- the controller
local CL = Kit.ClubLife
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

-- a controller over fakes: w.key and w.seconds are the music, w.event the event mode, w.now the clock; every npc
-- stands at its x, z
local function world()
	local C = table.clone(CL)
	C.Tempo = BPM
	local w = { key = CLUB_KEY, seconds = 30, event = false, now = 0, sticksOn = 0 }
	useTempo(DanceBeats, CL.TempoFold)
	w.crowd = ClubDance.new({
		C = C,
		hard = Kit.Sound.Party.Eclipse,
		tempo = DanceTempo,
		rng = rng,
		clock = function()
			return w.now
		end,
		music = function()
			return w.key, w.seconds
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
	})
	return w
end

-- an npc with every move loaded (the pair's partner too, once asked for), at x on a line
local function npc(x: number, extra: { [string]: any }?)
	local n = { x = x, z = 0, rot = "dj", model = { Parent = true }, dances = {} }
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
		truthy(math.abs(g - p) <= tolerance,
			string.format("%s: %s drawn %.4f, expected %.4f within %.4f", what, set, g, p, tolerance))
	end
end

test("the mix: each set's share of many draws is Kit.ClubLife.Mix's, on a hard and a club track", function()
	local w = world()
	w.key = HARD_KEY
	within(shares(w, npc(0), DRAWS), CL.Mix.Hard, "hard track")
	w.key = CLUB_KEY
	within(shares(w, npc(0), DRAWS), CL.Mix.Club, "club track")
end)

test("the mix after a drop: on a hard track or in the event the hard share is lifted for DropBoost phrases, then back", function()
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
end)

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

test("every move plays at DanceTempo's speed and offset for the track (a club track on a normal night)", function()
	local w = world()
	w.key, w.seconds = CLUB_KEY, 47.3
	local n = npc(0)
	for _ = 1, 50 do
		w.crowd:play(n)
		local name, t = n.club.name, n.action
		near(t.speed, DanceTempo.speed(name, BPM[CLUB_KEY]), name .. " speed")
		near(t.TimePosition, DanceTempo.offset(name, BPM[CLUB_KEY], w.seconds, DanceTempo.downbeat(CL.Cues[CLUB_KEY])),
			name .. " offset")
	end
end)

test("every dancer plays at the hype's lock: x3/2 on a hard track or in the event, a DJ the same, never twice", function()
	local w = world()
	local dj, dancer = npc(0, { role = "Hype" }), npc(0)
	for _, case in { { HARD_KEY, false, 3 / 2 }, { CLUB_KEY, false, 1 }, { CLUB_KEY, true, 3 / 2 } } do
		w.key, w.seconds, w.event = case[1], 47.3, case[2]
		local bpm, downbeat = BPM[w.key], DanceTempo.downbeat(CL.Cues[w.key])
		local what = w.key .. (if w.event then " in the event" else "")
		for _ = 1, 50 do
			for _, d in { dj, dancer } do
				w.crowd:play(d)
				local name, t = d.club.name, d.action
				local speed = DanceTempo.speed(name, bpm) * case[3]
				near(t.speed, speed, name .. (if d.role then " DJ" else " crowd") .. " speed on " .. what)
				near(t.TimePosition, DanceTempo.offset(name, bpm, w.seconds, downbeat, speed), name .. " offset on " .. what)
			end
		end
	end
end)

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

test("a moment takes a share in MomentShare of the free dancers, and every peak has one in the event", function()
	local N, TRIALS = 12, 200
	for _ = 1, TRIALS do
		local w = world()
		w.event = true
		local list = floor(w, N)
		w.crowd:cue({ track = w.key, kind = "drop", time = w.seconds, peak = true })
		local k = #inMoment(list)
		truthy(k >= 1, "a peak in the event had no moment")
		truthy(k >= math.round(CL.MomentShare[1] * N) and k <= math.round(CL.MomentShare[2] * N),
			"moment of " .. k .. " of " .. N)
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
		truthy(others >= math.round(CL.MomentShare[1] * (N - CLUBBERS)) and others <= N - CLUBBERS,
			"moment of " .. others .. " of the " .. N - CLUBBERS .. " others")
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

-- the share of n fresh dancers (extra on each) who pick the sticks up as their stint starts
local function stickShare(w, n: number, extra: { [string]: any }?): number
	for _ = 1, n do
		local d = npc(0, extra)
		w.crowd:play(d)
		w.crowd:stint(d)
	end
	return w.sticksOn / n
end

test("the stint's draw: about StickShare of the dancers, more in the event, more for clubbers, never a hype DJ", function()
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
end)

test("stickSwitch: a rise takes (b - a) / (1 - a) of those without, a fall keeps b / a of the holders", function()
	local n, e, k = CL.StickShare.normal, CL.StickShare.event, CL.StickClubber
	near(ClubDance.stickSwitch(CL, false, true, false, false), (e - n) / (1 - n), "the event starts, no sticks")
	near(ClubDance.stickSwitch(CL, true, false, false, true), 1 - n / e, "the event ends, holding")
	near(ClubDance.stickSwitch(CL, false, true, true, false), (e * k - n * k) / (1 - n * k), "a clubber, the event starts")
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

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
