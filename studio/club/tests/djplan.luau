-- Offline tests for the DJs at the gear (brief 18 items 52 to 57): DjPlan's schedule (studio/club/client/DjPlan.luau),
-- the B2B swap after the mix (studio/club/B2B.luau), the timed track start (studio/sound/client/Transport.luau) and the
-- DJ spots against the real Kit and Plan. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/djplan.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim (beside this test) loads Kit behind those stubs and
-- gives back studio/build/Plan.luau, the Plan Kit requires. It prints one line per test and ends with the totals; it exits with an error when a test fails. The animation times,
-- the gaps and the tempo are the tests' own (DjGearTimes' and Kit.ClubLife.Gear's shape, not their numbers), so a
-- regenerated DjGearTimes or a Kit tune doesn't move the hand-worked answers.
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("./KitShim")(kitSrc, stubsHostSrc)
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
	DjgPoint = { length = 2, loop = true, beats = 4 },
	DjgWave = { length = 2, loop = true, beats = 4 },
	DjgHandsUp = { length = 2, loop = false },
	DjgGroove = { length = 2, loop = true, beats = 4 },
	DjgSway = { length = 2, loop = true, beats = 4 },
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
	idle = Kit.ClubLife.Gear.Idle, -- the real pool: the shares and the ride's cap are checked against Kit's
	dropClear = Kit.ClubLife.Gear.DropClear,
	phraseBeats = 32,
	barBeats = 4,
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

test("at a stand (the stadium): no laptop load, the mix closes up, PLAY still on NextStart", function()
	local at = DjPlan.atStand(TIMES)
	eq(at.DjgLoad, nil, "no load")
	truthy(TIMES.DjgLoad ~= nil, "the full times keep it")
	local nextStart = Transport.nextStart(1000, 300)
	local steps = DjPlan.mix(nextStart, "B", at, CFG)
	eq(steps[1].name, "DjgMixCueB", "the chain starts at the mixer")
	eq(find(steps, "DjgLoad"), nil, "no load step")
	local play = find(steps, "DjgPlay") :: any
	near(play.start + play.hit, nextStart, "PLAY's contact")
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
	eq(DjPlan.late(play, play.hit + 0.01, CFG), false, "PLAY is kept: a client that missed the contact still plays it")
	local nudge = find(steps, "DjgNudge") :: any
	eq(DjPlan.late(nudge, nudge.hit + 0.01, CFG), true, "a client that missed another step's contact skips it")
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
		nextStart = 1300,
		trackStart = 1000,
		mixEnd = 1016,
		onAir = "A",
		players = PLAYERS,
		key = "MusicEclipse",
		cues = cues,
		times = TIMES,
		cfg = CFG,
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
end)

-- the idle chain over simulated tracks: TRACK seconds each, a build and drop every DROP_EVERY seconds from the first
-- downbeat, a peak at the last; the mix at the start ends MIX_END in
local TRACK, DROP_EVERY, MIX_END = 240, 64, 16
local function track(key: string, start: number, hyped: boolean, company: boolean?, onAir: string?)
	local parts, t = {}, 2
	while t + DROP_EVERY < TRACK - 16 do
		table.insert(parts, string.format("%.2f build", t + DROP_EVERY - 8))
		table.insert(parts, string.format("%.2f drop", t + DROP_EVERY))
		t += DROP_EVERY
	end
	local cues = ClubCues.parse(table.concat(parts, ", ") .. " peak")
	local s = {
		trackStart = start,
		nextStart = start + TRACK,
		mixEnd = start + MIX_END,
		downbeat = 2,
		bpm = BPM,
		key = key,
		cues = cues,
		onAir = onAir or "A",
		players = PLAYERS,
		hyped = hyped,
		company = company == true,
		times = TIMES,
		cfg = CFG,
	}
	return s, DjPlan.idle(s)
end

-- each entry's expected share of the idle's time: a chain that never repeats draws entry i after j with
-- w_i / (W - w_j), so its long-run share of draws is proportional to w_i (W - w_i); times its mean length
local function expected(hyped: boolean, without: string?)
	local W, raw, total = 0, {}, 0
	for name, e in CFG.idle do
		if name ~= without then
			W += if hyped then e.hyped else e.club
		end
	end
	for name, e in CFG.idle do
		if name ~= without then
			local w = if hyped then e.hyped else e.club
			raw[name] = w * (W - w) * (e.beats[1] + e.beats[2]) / 2
			total += raw[name]
		end
	end
	for name in raw do
		raw[name] /= total
	end
	return raw
end

local SHARE_TOL = 0.05 -- the shares' tolerance over TRACKS tracks (the free deck's slots end on their last step, a
-- little under a whole slot, and the dig and track ends cut slots short)
local TRACKS = 60
-- the stem tuning's share (Kit.ClubLife.Gear.Tuning's entries) of a share table
local function tuning(shares: { [string]: number }): number
	local sum = 0
	for _, name in Kit.ClubLife.Gear.Tuning do
		sum += shares[name] or 0
	end
	return sum
end

test("the idle: each entry's share near its weight's, the ride under RideShare, the tuning under GearShare", function()
	local tuned = {}
	for _, hyped in { false, true } do
		local time, total = {}, 0
		for i = 1, TRACKS do
			local _, steps = track("EclipseTrack" .. i, 1000 + i * 1000, hyped)
			for _, x in steps do
				local e = x.entry :: string
				if e ~= "DjgLoad" then
					time[e] = (time[e] or 0) + x.length
					total += x.length
				end
			end
		end
		local want = expected(hyped)
		local line = {}
		for name, share in want do
			local got = (time[name] or 0) / total
			table.insert(line, string.format("%s %.2f (%.2f)", name, got, share))
			truthy(math.abs(got - share) < SHARE_TOL, string.format("%s: %.3f against %.3f", name, got, share))
		end
		table.sort(line)
		print("      " .. (if hyped then "hyped: " else "club:  ") .. table.concat(line, ", "))
		truthy((time.DjgRide or 0) / total < Kit.ClubLife.Gear.RideShare, "the ride over RideShare")
		truthy(want.DjgRide < Kit.ClubLife.Gear.RideShare, "the ride's expected share over RideShare")
		truthy(
			expected(hyped, DjPlan.FREE_DECK).DjgRide < Kit.ClubLife.Gear.RideShare,
			"with company, the ride over RideShare"
		)
		local shares = {}
		for name, t in time do
			shares[name] = t / total
		end
		local G = Kit.ClubLife.Gear
		tuned[hyped] = tuning(shares)
		print(
			string.format(
				"      tuning %.2f (%.2f), with company %.2f, under GearShare %.2f",
				tuned[hyped],
				tuning(want),
				tuning(expected(hyped, DjPlan.FREE_DECK)),
				G.GearShare
			)
		)
		truthy(tuned[hyped] < G.GearShare, "the tuning over GearShare")
		truthy(tuning(want) < G.GearShare, "the tuning's expected share over GearShare")
		truthy(tuning(expected(hyped, DjPlan.FREE_DECK)) < G.GearShare, "with company, the tuning over GearShare")
		if hyped then
			truthy(time.HandsUpWave / total > want.DjgFilter, "hyped leans to the hands up")
		end
	end
	truthy(tuned[true] < tuned[false], "hyped leans further off the gear than club")
end)

test("the idle: no entry twice in a row; the chain covers the track; the same seed, the same plan", function()
	for i = 1, TRACKS do
		local s, steps = track("EclipseTrack" .. i, 5000 + i * 1000, i % 2 == 0)
		local reach = s.trackStart
		for _, x in steps do
			truthy(x.start <= reach + CFG.stepGap + EPS, "a gap before " .. x.name .. " at " .. x.start)
			reach = math.max(reach, x.start + x.length)
		end
		near(math.min(reach, s.nextStart), s.nextStart, "covered to the next start")
		-- the entries in turn (the free deck's steps are one entry)
		local seq = {}
		for _, x in steps do
			if seq[#seq] ~= x.entry or x.entry ~= DjPlan.FREE_DECK then
				table.insert(seq, x.entry)
			end
		end
		for k = 2, #seq do
			truthy(seq[k] ~= seq[k - 1], "twice in a row: " .. tostring(seq[k]))
		end
		local _, again = track("EclipseTrack" .. i, 5000 + i * 1000, i % 2 == 0)
		eq(#again, #steps, "the same count")
		for k, x in steps do
			eq(again[k].name .. "@" .. again[k].start, x.name .. "@" .. x.start, "the same step " .. k)
		end
	end
	local _, a = track("EclipseA", 9000, false)
	local _, b = track("EclipseB", 9000, false)
	truthy(
		#a ~= #b or a[2].name ~= b[2].name or a[3].name ~= b[3].name or a[4].name ~= b[4].name,
		"another track, another chain"
	)
end)

test("the crate dig: once a track, near its middle, never in the mix or DropClear of a drop", function()
	local beat = 60 / BPM
	local digs = 0
	for i = 1, TRACKS do
		local s, steps = track("EclipseTrack" .. i, 1000 + i * 1000, i % 2 == 0)
		local n = 0
		for _, x in steps do
			if x.name == "DjgLoad" then
				n += 1
				eq(x.prio, DjPlan.PRIO.dig, "the dig's priority")
				truthy(x.start >= s.mixEnd, "the dig in the mix after the start")
				local mix = DjPlan.mix(s.nextStart, DjPlan.other(PLAYERS, s.onAir), TIMES, CFG)
				truthy(x.start + x.length <= mix[1].start, "the dig in the next mix")
				for _, c in s.cues do
					if c.kind == "drop" then
						local d = s.trackStart + c.t
						local clear = Kit.ClubLife.Gear.DropClear * beat
						truthy(
							x.start + x.length <= d - clear or x.start >= d + clear,
							string.format("the dig at %.2f within DropClear of the drop at %.2f", x.start, d)
						)
					end
				end
				truthy(math.abs(x.start - (s.trackStart + TRACK / 2)) < TRACK / 4, "near the middle")
			end
		end
		truthy(n <= 1, "one dig a track")
		digs += n
	end
	eq(digs, TRACKS, "a dig on every track")
	-- with company in the booth, neither the dig nor the free deck's prep
	local _, steps = track("EclipseTrack1", 1000, true, true)
	for _, x in steps do
		truthy(x.name ~= "DjgLoad" and x.entry ~= DjPlan.FREE_DECK, "with company: " .. x.name)
	end
end)

test("the free deck's prep: JogFind and CUE on the player not on air, never PLAY", function()
	for _, onAir in PLAYERS do
		local free = DjPlan.other(PLAYERS, onAir)
		local seen = 0
		for i = 1, TRACKS do
			local _, steps = track("EclipseTrack" .. i, 1000 + i * 1000, false, false, onAir)
			for _, x in steps do
				truthy(string.sub(x.name, 1, 7) ~= "DjgPlay", "PLAY in the idle")
				if x.entry == DjPlan.FREE_DECK then
					seen += 1
					truthy(
						x.name == "DjgJogFind" .. free or x.name == "DjgCue" .. free,
						"on air " .. onAir .. ": " .. x.name
					)
					eq(x.control, free, "holds the free player")
				end
				truthy(x.control ~= onAir, "the idle holds the on-air player: " .. x.name)
			end
		end
		truthy(seen > 0, "the free deck prepped")
	end
end)

test("the deck DJ's idle sits under the mix, builds and drops", function()
	local s, idle = track("EclipseTrack3", 3000, false)
	local steps = DjPlan.deck({
		nextStart = s.nextStart,
		trackStart = s.trackStart,
		mixEnd = s.mixEnd,
		onAir = "A",
		players = PLAYERS,
		key = s.key,
		cues = s.cues,
		times = TIMES,
		cfg = CFG,
	})
	local all = table.clone(steps)
	for _, x in idle do
		table.insert(all, x)
	end
	for k = 0, TRACK * 10 do
		local now = s.trackStart + k * 0.1
		local top = DjPlan.at(steps, now)
		local shown = DjPlan.at(all, now)
		if top then
			eq(shown, top, "the plan's step over the idle at " .. now)
		end
	end
end)

test(
	"a skip mid drop action: PLAY's contact on the new NextStart, the drop action cut, CUE and PLAY never late",
	function()
		local start, drop = 1000, 50
		local cues = ClubCues.parse(string.format("%.2f drop", drop))
		local key = "EclipseDarkHouse"
		local d = DjPlan.drop(key, start + drop, false, "B", TIMES, CFG) :: any
		-- the skip lands inside the drop action, before its end
		local loaded = d.start + d.length - PRESS_LEAD
		local nextStart = Transport.pressAt(loaded, PRESS_LEAD)
		local steps = DjPlan.deck({
			nextStart = nextStart,
			trackStart = start,
			mixEnd = start + 16,
			onAir = "A",
			players = PLAYERS,
			key = key,
			cues = cues,
			times = TIMES,
			cfg = CFG,
		})
		-- the next mix's (the plan starts with the mix into trackStart)
		local play, cue
		for _, x in steps do
			if x.start > start then
				play = if string.sub(x.name, 1, 7) == "DjgPlay" then x else play
				cue = if string.sub(x.name, 1, 6) == "DjgCue" then x else cue
			end
		end
		near(play.start + play.hit, nextStart, "PLAY's contact on the new NextStart")
		local cut = find(steps, d.name) :: any
		truthy(cut.start + cut.length <= cue.start + EPS, "the drop action cut at the CUE")
		local s = DjPlan.at(steps, play.start + play.hit)
		eq(s, play, "PLAY showing at its contact")
		local first, elapsed = DjPlan.at(steps, loaded)
		truthy(first == cue or first == play, "the CUE or PLAY at the load, not the drop action")
		eq(DjPlan.late(first :: any, elapsed, CFG), false, "kept, though reached late")
		eq(DjPlan.late(play, play.hit + 0.2, CFG), false, "PLAY never dropped as late")
	end
)

test(
	"a seek: the mix and drops move with the new TrackStart and NextStart; the old plan's one-shot is dropped",
	function()
		local length, drop = 300, 120
		local cues = ClubCues.parse(string.format("10.00 build, %.2f drop", drop))
		local function plan(start)
			return DjPlan.deck({
				nextStart = Transport.nextStart(start, length),
				trackStart = start,
				mixEnd = start + 16,
				onAir = "A",
				players = PLAYERS,
				key = "EclipseHardstyle",
				cues = cues,
				times = TIMES,
				cfg = CFG,
			})
		end
		local before = plan(1000)
		-- the deck DJ in the drop action at 1000 + drop, then a seek to 15 s before the end
		local now = 1000 + drop + 0.1
		local held = DjPlan.at(before, now) :: any
		truthy(string.sub(held.name, 1, 7) == "DjgDrop", "the drop action showing")
		local start = Transport.resume(Transport.seek(-15, length), now)
		local after = plan(start)
		eq(DjPlan.has(after, DjPlan.key(held)), false, "the old drop action is not in the new plan (faded out)")
		local play
		for _, x in after do
			if x.start > start and string.sub(x.name, 1, 7) == "DjgPlay" then
				play = x
			end
		end
		near(play.start + play.hit, now + 15, "PLAY's contact on the new NextStart")
		local d = DjPlan.drop("EclipseHardstyle", start + drop, false, "B", TIMES, CFG) :: any
		truthy(DjPlan.has(after, DjPlan.key(d)), "the drop action at the new start's drop time")
		-- a seek to 5 s before the drop: its action's contact 5 s on
		start = Transport.resume(Transport.seek(drop - 5, length), now)
		local s = DjPlan.at(plan(start), now + 5) :: any
		near(s.start + s.hit, now + 5, "the drop action's contact on the drop")
	end
)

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
				nextStart = nextStart,
				trackStart = start,
				mixEnd = start + 16,
				onAir = onAir,
				into = into,
				players = PLAYERS,
				key = "MusicEclipse",
				cues = {},
				times = TIMES,
				cfg = CFG,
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
					side = side,
					onAir = onAir,
					players = PLAYERS,
					deckSteps = deckSteps,
					drops = {},
					bpm = BPM,
					now = now,
					times = TIMES,
					cfg = CFG,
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
		side = 1,
		onAir = "B",
		players = PLAYERS,
		deckSteps = {},
		drops = { 500 },
		bpm = BPM,
		now = 501,
		times = TIMES,
		cfg = CFG,
	})
	eq(name, nil, "hype through the drop")
	name = DjPlan.prep({
		side = 1,
		onAir = "B",
		players = PLAYERS,
		deckSteps = {},
		drops = { 500 },
		bpm = BPM,
		now = 505,
		times = TIMES,
		cfg = CFG,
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
		local u = if t < from
			then 0
			elseif t < from + walk then (t - from) / walk
			elseif t < to then 1
			elseif t < to + walk then 1 - (t - to) / walk
			else 0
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
