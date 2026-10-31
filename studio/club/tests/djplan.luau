-- Offline tests for the DJs at the gear (brief 18 items 52 to 57): DjPlan's schedule (studio/club/client/DjPlan.luau),
-- the B2B swap after the mix (studio/club/B2B.luau), the timed track start (studio/sound/client/Transport.luau) and the
-- DJ spots against the real Kit. Run from the repo root, after the Kit copy is built:
--     sh studio/npc/tests/kit.sh && luau studio/club/tests/djplan.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The animation times,
-- the gaps and the tempo are the tests' own (DjGearTimes' and Kit.ClubLife.Gear's shape, not their numbers), so a
-- regenerated DjGearTimes or a Kit tune doesn't move the hand-worked answers.
local Kit = require("../../npc/tests/.kitcheck/Kit")
local Plan = require("../../npc/tests/.kitcheck/Plan")
local DjPlan = require("../client/DjPlan")
local B2B = require("../B2B")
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

local EPS = 1e-9

local function eq(a, b, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > EPS then
		error(string.format("%s: expected %.6f, got %.6f", what, b, a), 2)
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

-- the tests' DjGearTimes: the A/B variants of the player-dependent one-shots, as generated
local TIMES = {
	DjgLoad = { length = 3, loop = false },
	DjgPhonesUp = { length = 2, loop = true, beats = 4 },
	DjgFilter = { length = 2, loop = true, beats = 4 },
	DjgRide = { length = 2, loop = true, beats = 4 },
	DjgDropBass = { length = 3, hit = 2, loop = false },
	DjgDropFilter = { length = 3, hit = 2.5, loop = false },
	DjgPrepJogA = { length = 4, loop = true },
	DjgPrepJogB = { length = 4, loop = true },
	DjgPrepLaptop = { length = 4, loop = true },
	DjgPrepPhonesS = { length = 4, loop = true },
	DjgPrepPhonesN = { length = 4, loop = true },
}
for _, p in { "A", "B" } do
	TIMES["DjgMixCue" .. p] = { length = 1, hit = 0.5, loop = false }
	TIMES["DjgJogFind" .. p] = { length = 2, loop = false }
	TIMES["DjgCue" .. p] = { length = 1, hit = 0.4, loop = false }
	TIMES["DjgPlay" .. p] = { length = 1.5, hit = 0.7, loop = false }
	TIMES["DjgNudge" .. p] = { length = 1, hit = 0.3, loop = false }
	TIMES["DjgFader" .. p] = { length = 2, loop = false }
	TIMES["DjgEqSwap" .. p] = { length = 2.5, loop = false }
	TIMES["DjgDropSlam" .. p] = { length = 3, hit = 1.8, loop = false }
end

local CFG = {
	stepGap = 0.15,
	phonesHold = 2,
	mixPhrases = 1,
	peakDrop = "DjgDropSlam",
	dropWeights = { DjgDropBass = 2, DjgDropFilter = 2, DjgDropSlam = 1 },
	idleCycle = { "DjgRide", "DjgRide", "DjgPhonesUp" },
	phraseBeats = 32,
	prepYield = 0.3,
	hypeBeats = 8,
	lateShare = 0.5,
}
local PLAYERS = { "A", "B" }
local PRESS_LEAD = 0.6 -- the tests' reach (Kit.Sound.Sync.PressLead's shape)
local BPM = 120 -- a 16 s phrase
local B2B_CFG = { PhraseBeats = 32, HandoverPhrases = 2, TempoRange = { 100, 200 }, NominalBpm = 120 }

-- the step named `prefix` (its variant) in steps
local function find(steps, prefix: string)
	for _, s in steps do
		if string.sub(s.name, 1, #prefix) == prefix then
			return s
		end
	end
	return nil
end

test("a natural end: PLAY's hit lands exactly on NextStart, the chain backward by the lengths and gaps", function()
	local start, length = 1000, 300
	local nextStart = Transport.nextStart(start, length)
	local steps = DjPlan.mix(nextStart, "B", TIMES, CFG)
	local play = find(steps, "DjgPlay") :: any
	eq(play.name, "DjgPlayB", "the incoming player's variant")
	near(play.start + play.hit, nextStart, "PLAY's contact")
	local order = { "DjgLoad", "DjgMixCueB", "DjgPhonesUp", "DjgJogFindB", "DjgCueB", "DjgPlayB", "DjgNudgeB" }
	for i, name in order do
		eq(steps[i].name, name, "step " .. i)
	end
	for i = 1, 5 do
		near(steps[i + 1].start - (steps[i].start + steps[i].length), CFG.stepGap, "the gap after " .. order[i])
	end
	near(steps[3].length, CFG.phonesHold, "the headphones held")
	near(steps[7].start, play.start + play.length + CFG.stepGap, "the nudge after PLAY")
	eq(steps[1].control, DjPlan.LAPTOP, "the load holds the laptop")
	eq(steps[4].control, "B", "the jog holds the incoming player")
end)

test("a skip or pick: the track starts one reach after it loads and PLAY's hit lands on it", function()
	local loaded = 2000
	local nextStart = Transport.pressAt(loaded, PRESS_LEAD)
	local steps = DjPlan.mix(nextStart, "A", TIMES, CFG)
	local play = find(steps, "DjgPlay") :: any
	near(play.start + play.hit, nextStart, "PLAY's contact on the delayed start")
	-- the client hears of it at `loaded`: PLAY is already under way (its reach is longer than the lead), so it starts
	-- that far in and is not skipped; the steps before it have passed
	local s, elapsed = DjPlan.at(steps, loaded)
	eq(s and s.name, "DjgPlayA", "PLAY showing at once")
	near(elapsed, play.hit - PRESS_LEAD, "started that far in")
	eq(DjPlan.late(play, elapsed, CFG), false, "not skipped")
	eq(DjPlan.late(play, play.hit + 0.01, CFG), true, "a client that missed the contact skips it")
	-- a next track loaded late starts one reach on, and PLAY follows it
	near(Transport.nextAt(1300, 1302, PRESS_LEAD), 1302.6, "late load")
end)

test("after the start: fader and EQ alternate, each done by the mix's end", function()
	local steps = DjPlan.blend(100, 116, "A", TIMES, CFG)
	truthy(#steps >= 2, "some blend")
	for i, s in steps do
		eq(s.name, if i % 2 == 1 then "DjgFaderA" else "DjgEqSwapA", "step " .. i)
		truthy(s.start + s.length <= 116 + EPS, "done by the mix's end")
	end
end)

test("a drop: the action's hit lands on the drop; peaks take PeakDrop; every client draws the same", function()
	for _, c in { { 47.25, false }, { 78.7, false }, { 330.5, true } } do
		local t = 5000 + c[1]
		local d = DjPlan.drop("EclipseDarkTechno", t, c[2], "B", TIMES, CFG) :: any
		near(d.start + d.hit, t, "contact on the drop at " .. c[1])
		if c[2] then
			eq(d.name, "DjgDropSlamB", "the peak's action")
		end
	end
	-- the draw: the same for the same cue, and each action drawn over a set's drops
	local seen = {}
	for k = 1, 200 do
		local t = k * 7.35
		local a = DjPlan.dropAction("EclipseDarkHouse", t, false, CFG)
		eq(DjPlan.dropAction("EclipseDarkHouse", t, false, CFG), a, "the same draw")
		seen[a] = (seen[a] or 0) + 1
	end
	for name in CFG.dropWeights do
		truthy((seen[name] or 0) > 0, name .. " drawn")
	end
	truthy(seen.DjgDropSlam < seen.DjgDropBass, "the slam rarer than its weight's peers")
end)

test("the deck plan: the drop action outranks the mix; a build rides the filter to its drop", function()
	local cues = ClubCues.parse("10.00 build, 16.05 drop, 96.05 drop peak")
	local steps = DjPlan.deck({
		nextStart = 1300, trackStart = 1000, mixEnd = 1016, onAir = "A", players = PLAYERS, key = "MusicEclipse",
		cues = cues, times = TIMES, cfg = CFG,
	})
	local s = DjPlan.at(steps, 1016.05)
	truthy(s and string.sub(s.name, 1, 7) == "DjgDrop", "the drop action at the drop")
	local f = find(steps, "DjgFilter") :: any
	near(f.start, 1010, "the filter from the build")
	near(f.length, 6.05, "to the drop")
	local peak = DjPlan.at(steps, 1096.05) :: any
	eq(peak.name, "DjgDropSlamB", "the peak's slam on the free player")
	-- the next mix plays into B (A on air)
	eq((find(steps, "DjgPlayB") :: any).start + 0.7, 1300, "the next PLAY on B")
	eq(DjPlan.idle(1000 + 16.05 + 1, 1000, 16.05, BPM, CFG), "DjgRide", "the first phrase rides")
	eq(DjPlan.idle(1000 + 16.05 + 32 + 1, 1000, 16.05, BPM, CFG), "DjgPhonesUp", "the third: headphones")
end)

-- DjGear's plan across a track change: TrackStart and NextStart (the AudioPlayer's) and DjOnAir (ClubLife's, a Tick
-- later on the server) may reach a client in either order; the mixes remembered by NextStart hold the PLAY
test("a track change holds the PLAY whichever of the start and DjOnAir arrives first", function()
	local SEEK = 0.25
	local function client()
		local mixes = {}
		return function(start, nextStart, djOnAir, now)
			local onAir = DjPlan.onAirFor(mixes, start, djOnAir, SEEK)
			local into = DjPlan.intoFor(mixes, nextStart, onAir, PLAYERS)
			if not (mixes[1] and mixes[1].start == nextStart) then
				table.insert(mixes, 1, { into = into, start = nextStart })
			end
			local steps = DjPlan.deck({
				nextStart = nextStart, trackStart = start, mixEnd = start + 16, onAir = onAir, into = into,
				players = PLAYERS, key = "MusicEclipse", cues = {}, times = TIMES, cfg = CFG,
			})
			local s = DjPlan.at(steps, now)
			return s and (s.name .. "@" .. s.start)
		end
	end
	local T, L = 1300, 300
	local playing = "DjgPlayB@" .. (T - 0.7)
	-- the start first, then DjOnAir
	local c = client()
	eq(c(1000, T, "A", T - 0.5), playing, "before the start")
	eq(c(T, T + L, "A", T + 0.1), playing, "TrackStart in, DjOnAir stale")
	eq(c(T, T + L, "B", T + 0.2), playing, "DjOnAir in")
	-- DjOnAir first, then the start
	c = client()
	eq(c(1000, T, "A", T - 0.5), playing, "before the start")
	eq(c(1000, T, "B", T + 0.1), playing, "DjOnAir in, TrackStart stale")
	eq(c(T, T + L, "B", T + 0.2), playing, "TrackStart in")
	-- the next mix plays into A
	local after = c(T, T + L, "B", T + L - 0.5)
	eq(after, "DjgPlayA@" .. (T + L - 0.7), "the next mix into the other player")
end)

-- the control a prep animation holds
local PREP_CONTROL = {
	DjgPrepJogA = "A",
	DjgPrepJogB = "B",
	DjgPrepLaptop = DjPlan.LAPTOP,
	DjgPrepPhonesS = DjPlan.PHONES,
}

test("the upcoming DJ never preps on the on-air player, nor on any control the deck DJ holds", function()
	local nextStart = 1300
	for _, onAir in PLAYERS do
		local deckSteps = DjPlan.mix(nextStart, DjPlan.other(PLAYERS, onAir), TIMES, CFG)
		local load = deckSteps[1]
		eq(load.name, "DjgLoad", "the load first")
		for side = 1, 2 do
			local used = {}
			for k = 0, 400 do
				local now = 1280 + k * 0.05
				local name = DjPlan.prep({
					side = side, onAir = onAir, players = PLAYERS, deckSteps = deckSteps, drops = {}, bpm = BPM,
					now = now, times = TIMES, cfg = CFG,
				})
				local control = name and PREP_CONTROL[name]
				if control then
					truthy(control ~= onAir, "on air " .. onAir .. ": " .. name .. " at " .. now)
					truthy(not DjPlan.busy(deckSteps, control, now), name .. " while the deck DJ holds it at " .. now)
					if now >= load.start and now < load.start + load.length then
						truthy(control ~= DjPlan.LAPTOP, "the laptop during the load")
					end
				end
				used[name or "hype"] = true
			end
			-- north reaches the laptop and player B: during the load, B is used when it is free, else its phones
			if side == 2 then
				truthy(used.DjgPrepLaptop, "north browses the laptop when free")
			end
			if side == 1 and onAir == "B" then
				truthy(used.DjgPrepJogA, "south cues player A while B plays")
			end
		end
	end
end)

test("the upcoming DJ hypes each drop", function()
	local name = DjPlan.prep({
		side = 1, onAir = "B", players = PLAYERS, deckSteps = {}, drops = { 500 }, bpm = BPM, now = 501,
		times = TIMES, cfg = CFG,
	})
	eq(name, nil, "hype through the drop")
	name = DjPlan.prep({
		side = 1, onAir = "B", players = PLAYERS, deckSteps = {}, drops = { 500 }, bpm = BPM, now = 505,
		times = TIMES, cfg = CFG,
	})
	eq(name, "DjgPrepJogA", "back to prep after HypeBeats")
end)

test("the swap comes after the mix completes, on a phrase mark", function()
	local cues = ClubCues.parse("20.00 drop, 50.00 drop")
	local swap, mixEnd = B2B.swapAt(200, cues, 0.5, B2B_CFG, CFG.mixPhrases)
	local blend = DjPlan.blend(0, mixEnd, "A", TIMES, CFG)
	local last = blend[#blend]
	truthy((swap :: number) >= last.start + last.length, "after the blend")
	local marks = B2B.boundaries(200, B2B.drops(cues), B2B.phrase(120, B2B_CFG))
	truthy(table.find(marks, swap) ~= nil, "on a phrase mark")
end)

test("solo: no upcoming DJ, so no prep and no swap", function()
	eq(B2B.upcoming(false, 1, 3), nil, "the event off")
	eq(B2B.upcoming(true, 1, 1), nil, "Hina alone")
	eq(B2B.upcoming(true, 3, 3), 1, "B2B: the next in the rotation")
	eq(B2B.primaryFor(false, 2, 3), 1, "Hina at the deck")
end)

test("the DJ spots: at the console's edge, shoulder to shoulder, facing -x, clear of the booth", function()
	local B, G = Kit.ClubLife.B2B, Kit.ClubLife.Gear
	near(B.Deck[1], Plan.DJ_CLUB[3] + G.WorkGap, "the deck at the console's edge")
	for _, w in B.Wait do
		near(w[1], B.Deck[1], "the same line")
		near(math.abs(w[2] - B.Deck[2]), B.BodySpan, "shoulder to shoulder")
	end
	eq(B.Facing[1], -1, "facing -x")
	eq(B.Facing[2], 0, "exactly")
	for _, spot in { "Deck", "Wait1", "Wait2" } do
		for _, what in { "Platform", "Console", "Stacks", "Monitor1", "Monitor2", "Haze1" } do
			local gap = B.Clearance[spot .. what]
			truthy(gap and gap >= 0, spot .. " clear of the " .. what)
		end
	end
	near(B.Clearance.DeckConsole, G.WorkClear, "the torso WorkClear off the console")
end)

test("the deck DJ's load: the north waiting DJ stands aside, so the bodies never overlap", function()
	local B, G, C = Kit.ClubLife.B2B, Kit.ClubLife.Gear, Kit.ClubLife
	local span, depth = B.BodySpan, B.BodyDepth
	local north = B.Wait[2]
	local walk = (B.Back - north[1]) / C.WalkSpeed -- as ClubLife's standAside
	local nextStart = 1300
	local from, to = DjPlan.aside(nextStart, "B", TIMES, CFG, walk)
	local load = DjPlan.mix(nextStart, "B", TIMES, CFG)[1]
	eq(load.name, "DjgLoad", "the load")
	truthy(from and to, "a stand-aside")
	near(from :: number, load.start - walk, "stepped back by the load's start")
	near(to :: number, load.start + load.length, "back in once it ends")
	-- each body facing the crowd: depth across x, span across y; the deck DJ carried LoadShift north through the load
	local function box(x, y)
		return { x - depth / 2, y - span / 2, x + depth / 2, y + span / 2 }
	end
	local function overlap(p, q)
		return p[1] < q[3] - EPS and q[1] < p[3] - EPS and p[2] < q[4] - EPS and q[2] < p[4] - EPS
	end
	for k = 0, 400 do
		local t = (from :: number) - 1 + k * ((to :: number) - (from :: number) + 2 * walk + 2) / 400
		local shift = if t >= load.start and t < load.start + load.length then G.LoadShift else 0
		local deck = box(B.Deck[1], B.Deck[2] + shift)
		-- the north DJ: at its spot, stepping back over `walk`, on the back line, stepping in after `to`
		local u = if t < from then 0 elseif t < from + walk then (t - from) / walk elseif t < to then 1
			elseif t < to + walk then 1 - (t - to) / walk else 0
		local nx = north[1] + (B.Back - north[1]) * u
		truthy(not overlap(deck, box(nx, north[2])), "the bodies overlap at " .. t)
	end
	-- the back line is clear of the LED wall (Kit's own check)
	truthy(B.Clearance.back >= 0, "the back line fits")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " DjPlan test(s) failed: " .. table.concat(failed, "; "))
end
