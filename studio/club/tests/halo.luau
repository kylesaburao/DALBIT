-- Offline tests for ECLIPSE's overhead loop in the rave (the pure module studio/club/client/HaloShow.luau), on Kit's own
-- values (Kit.ClubLife.Rave.Halo, as Kit.ClubLife.Client publishes them). Plan.luau and Kit.luau are passed in as
-- source text and loaded in a shim environment (as studio/player/tests/edge.luau's). Run from the repo root:
--     luau studio/club/tests/halo.luau -a "$(cat studio/build/Plan.luau)" "$(cat studio/build/Kit.luau)"
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The rings' segments
-- are the tests' own (evenly spread), not the built halo's; the state, the level decision and the Normal and reduce
-- motion paths are RaveRig's, not this module's. A test that looks at one pattern gives that level a list of just that
-- pattern (patterned below).
local HaloShow = require("../client/HaloShow")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")

-- ---------------------------------------------------------------- Kit, offline
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local function vector(x, y, z)
	return { X = x or 0, Y = y or 0, Z = z or 0 }
end
local modules = {}
local function load(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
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
		Vector3 = { new = vector },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")
local H = Kit.ClubLife.Rave.Halo
local attrs = Kit.ClubLife.Client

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

local EPS = 1e-9 -- float slack in the comparisons
local SWELL = 0.7 -- a swell between GlowMin and full
local PHRASE = Kit.ClubLife.Rave.PhraseBeats
local BAR = H.BarBeats
local FINE = 720 -- samples round a ring where a test needs the shape itself: far finer than any lobe or patch

-- the tests' rings: each ring's segments evenly spread round it, from u = 0
local COUNTS = { Outer = 48, Inner = 32, Corona = 8 }
local segs = {}
for _, ring in HaloShow.RINGS do
	local n = COUNTS[ring]
	for i = 1, n do
		table.insert(segs, { ring = ring, u = (i - 1) / n, i = i })
	end
end

local P = HaloShow.params(attrs)
local LV = P and P.levels

-- params with level's pattern list cut to the one pattern
local function patterned(level, pattern)
	local only = table.clone(attrs)
	only["RaveHalo_" .. level .. "_Patterns"] = pattern
	return assert(HaloShow.params(only), "params with " .. level .. "'s list cut to " .. pattern)
end

local function state(over)
	local s = {
		level = "Rave", beat = 0, beatsPerPhrase = PHRASE, phrase = 0, section = "main", buildProgress = 0,
		buildBeats = Kit.ClubLife.Rave.RampBeats, dropAge = math.huge, breakAge = math.huge, peak = false,
		beatsToDrop = math.huge, allRed = false, swell = SWELL,
	}
	for k, v in over or {} do
		s[k] = v
	end
	return s
end

-- the glow's and the accent's min, max and mean over the tests' segments in state s (with params Q)
local function stats(s, Q)
	local lo, hi, sum, vlo, vhi, vsum = math.huge, -math.huge, 0, math.huge, -math.huge, 0
	for _, g in segs do
		local v, a = HaloShow.glow(s, Q or P, g.u, g.i, g.ring)
		lo, hi, sum = math.min(lo, v), math.max(hi, v), sum + v
		vlo, vhi, vsum = math.min(vlo, a), math.max(vhi, a), vsum + a
	end
	return lo, hi, sum / #segs, vlo, vhi, vsum / #segs
end

-- the glow at FINE points round one ring
local function ringOf(s, Q, ring)
	local out = {}
	for k = 0, FINE - 1 do
		out[k + 1] = (HaloShow.glow(s, Q or P, k / FINE, k + 1, ring))
	end
	return out
end

-- where round the ring (0..1) the glow is highest
local function crest(s, Q, ring)
	local best, at = -1, 0
	for k, v in ringOf(s, Q, ring) do
		if v > best then
			best, at = v, (k - 1) / FINE
		end
	end
	return at
end

-- the signed way from a to b round a ring with period `period` (a turn, or a lobe spacing): the shorter
local function moved(a, b, period)
	return (b - a + period / 2) % period - period / 2
end

-- the runs of the ring at FINE points over `above` (contiguous, round the ring)
local function runs(values, above)
	local n, count = #values, 0
	for k = 1, n do
		local prev = values[(k - 2) % n + 1]
		if values[k] > above and prev <= above then
			count += 1
		end
	end
	return count
end

-- the room's mix (Kit.ClubLife.Rave.Mix: white, accent and dark shares, and their tolerance)
local MIX = Kit.ClubLife.Rave.Mix
-- a long run at level: LONG_CYCLES of a drop (DROP beats), a break (BREAK) and a build into the next drop (the
-- RampBeats before it), every other drop a peak (its first PeakRedBeats allRed), sampled SAMPLES times a beat; visit
-- gets each frame's state
local LONG_CYCLES, DROP, BREAK, SAMPLES = 8, 48, 8, 4
local function longRun(level, visit)
	local build = Kit.ClubLife.Rave.RampBeats
	local cycle = DROP + BREAK + build
	for k = 0, LONG_CYCLES - 1 do
		local peak = k % 2 == 1
		for j = 0, cycle * SAMPLES - 1 do
			local x = j / SAMPLES
			local b = k * cycle + x
			local s = state({ level = level, phrase = b // PHRASE, beat = b % PHRASE, peak = peak, dropAge = x,
				buildBeats = build })
			if x < DROP then
				s.section, s.allRed = "drop", peak and x < Kit.ClubLife.Rave.PeakRedBeats
			elseif x < DROP + BREAK then
				s.section, s.breakAge = "break", x - DROP
			else
				s.section, s.buildProgress, s.beatsToDrop = "build", (x - DROP - BREAK) / build, cycle - x
			end
			visit(s)
		end
	end
end

test("params reads every published value, and is nil while one is missing or a pattern doesn't read", function()
	truthy(P, "params is nil on Kit.ClubLife.Client")
	for _, level in HaloShow.LEVELS do
		truthy(#LV[level].patterns == #string.split(H.Levels[level].Patterns, ","), level .. ": a pattern didn't read")
	end
	local partial = table.clone(attrs)
	partial["RaveHalo_Club_" .. HaloShow.LEVEL[#HaloShow.LEVEL]] = nil
	truthy(HaloShow.params(partial) == nil, "params read with a level value missing")
	local bad = table.clone(attrs)
	bad.RaveHalo_Event_Patterns = "spiral,nosuch"
	truthy(HaloShow.params(bad) == nil, "params read an unknown pattern")
end)

test("each level draws only from its own list, and the lists keep the user's split", function()
	local split = {
		Club = { chase = true, comet = true, ripple = true, counter = true },
		Rave = { scanner = true, barfill = true, halves = true, alternate = true, quarters = true, sparkle = true },
		Event = { spiral = true, rings = true, strobe = true },
	}
	local owner = {}
	for _, level in HaloShow.LEVELS do
		local seen = {}
		for _, name in string.split(H.Levels[level].Patterns, ",") do
			truthy(split[level][name], level .. " lists " .. name .. ", not its own")
			truthy(not owner[name] or owner[name] == level, name .. " is both " .. tostring(owner[name]) .. "'s and "
				.. level .. "'s")
			owner[name] = level
		end
		for phrase = -3, 40 do
			local name = HaloShow.pattern(state({ level = level, phrase = phrase }), P)
			truthy(split[level][name], level .. " phrase " .. phrase .. " shows " .. tostring(name))
			seen[name] = true
		end
		for name in split[level] do
			truthy(seen[name] or level ~= "Rave", "Rave never shows " .. name)
		end
	end
end)

test("the chase turns each phrase; Club's runs at half Rave's rate, Event's at double", function()
	local speed = {}
	for _, level in HaloShow.LEVELS do
		local Q = patterned(level, "chase")
		local L = Q.levels[level]
		local step = 0.1 -- beats between the two looks: well under a lobe spacing's travel at every tempo
		local spacing = 1 / L.Lobes
		for _, phrase in { -1, 0, 1, 2 } do
			local a = crest(state({ level = level, phrase = phrase, beat = 1 }), Q, "Outer")
			local b = crest(state({ level = level, phrase = phrase, beat = 1 + step }), Q, "Outer")
			local m = moved(a, b, spacing)
			local dir = phrase % 2 == 0 and 1 or -1
			truthy(m * dir > 0, level .. " phrase " .. phrase .. ": the chase turned the wrong way")
			speed[level] = math.abs(m) * L.Lobes / step -- lobe spacings a beat
		end
	end
	local tol = 2 / FINE * 3 / 0.1 -- two samples' error in a crest, in spacings a beat at the most lobes
	truthy(math.abs(speed.Club - speed.Rave / 2) <= tol, "Club's chase " .. speed.Club .. ", Rave's " .. speed.Rave)
	truthy(math.abs(speed.Event - speed.Rave * 2) <= tol, "Event's chase " .. speed.Event .. ", Rave's " .. speed.Rave)
end)

test("counter-rotate: the outer and inner rings turn opposite ways", function()
	local Q = patterned("Club", "counter")
	local spacing = 1 / Q.levels.Club.Lobes
	for _, phrase in { 0, 1 } do
		local function move(ring)
			return moved(crest(state({ level = "Club", phrase = phrase, beat = 2 }), Q, ring),
				crest(state({ level = "Club", phrase = phrase, beat = 2.5 }), Q, ring), spacing)
		end
		local o, i = move("Outer"), move("Inner")
		truthy(o * i < 0, "phrase " .. phrase .. ": the rings turned the same way (" .. o .. ", " .. i .. ")")
	end
end)

test("spiral: the corona leads, the inner ring behind it, the outer behind that", function()
	local Q = patterned("Event", "spiral")
	local L = Q.levels.Event
	local spacing = 1 / L.Lobes
	local want = H.SpiralTwist / L.Lobes -- of a turn, each ring behind the one inside it
	for _, phrase in { 0, 1 } do
		local dir = phrase % 2 == 0 and 1 or -1
		for _, beat in { 0.5, 3.25 } do
			local s = state({ level = "Event", phrase = phrase, beat = beat })
			local c, i, o = crest(s, Q, "Corona"), crest(s, Q, "Inner"), crest(s, Q, "Outer")
			truthy(math.abs(moved(i, c, spacing) - dir * want) <= 2 / FINE, "the corona not ahead of the inner ring")
			truthy(math.abs(moved(o, i, spacing) - dir * want) <= 2 / FINE, "the inner ring not ahead of the outer")
		end
	end
end)

test("scanner: two patches meet on the beat and stand opposite between", function()
	local Q = patterned("Rave", "scanner")
	local floor = SWELL * Q.levels.Rave.Floor + EPS
	for k = 0, 3 do
		local meet = k * H.ScanBeats
		truthy(runs(ringOf(state({ beat = meet }), Q, "Outer"), floor) == 1, "not one patch at beat " .. meet)
		local apart = ringOf(state({ beat = meet + H.ScanBeats / 2 }), Q, "Outer")
		truthy(runs(apart, floor) == 2, "not two patches at beat " .. meet + H.ScanBeats / 2)
		-- the two stand a half turn apart: the glow a quarter turn either side of the meeting point is the crest
		truthy(apart[FINE / 4 + 1] > 1 - EPS - (1 - SWELL) * (1 - Q.levels.Rave.Lift) and apart[1] <= floor,
			"the patches not opposite at beat " .. meet + H.ScanBeats / 2)
	end
end)

test("bar fill: a bar's share more each beat, full on the bar's last beat, then one share again", function()
	local Q = patterned("Rave", "barfill")
	local L = Q.levels.Rave
	local top = SWELL + (1 - SWELL) * L.Lift
	for b = 0, 2 * BAR - 1 do
		local values = ringOf(state({ beat = b + 0.5 }), Q, "Outer")
		local litN = 0
		for _, v in values do
			litN += v >= top - EPS and 1 or 0
		end
		local want = (b % BAR + 1) / BAR
		truthy(math.abs(litN / FINE - want) <= 1 / FINE, "beat " .. b .. ": " .. litN / FINE .. " lit, want " .. want)
	end
end)

test("ripple: each kick pulses the corona first, then the inner ring, then the outer", function()
	local Q = patterned("Club", "ripple")
	local L = Q.levels.Club
	local kick = 1 / L.Tempo -- beats between the ripple's kicks at Club's half time
	local STEP = 0.005 -- beats between samples: fine against RippleLag
	local peakAt = {}
	for _, ring in HaloShow.RINGS do
		local best, at = -1, 0
		for k = 0, math.floor(kick / STEP) - 1 do
			local v = HaloShow.glow(state({ level = "Club", beat = 4 + k * STEP }), Q, 0, 1, ring)
			if v > best + EPS then
				best, at = v, k * STEP
			end
		end
		peakAt[ring] = at
	end
	local lag = H.RippleLag / L.Tempo
	truthy(math.abs(peakAt.Inner - peakAt.Corona - lag) <= STEP + EPS, "the inner ring not RippleLag after the corona")
	truthy(math.abs(peakAt.Outer - peakAt.Inner - lag) <= STEP + EPS, "the outer ring not RippleLag after the inner")
end)

test("comet: one head, its tail fading behind it, a lap a bar of its level's time", function()
	local Q = patterned("Club", "comet")
	local L = Q.levels.Club
	local lap = BAR / L.Tempo
	for _, phrase in { 0, 1 } do
		local dir = phrase % 2 == 0 and 1 or -1
		local s = state({ level = "Club", phrase = phrase, beat = 1.3 })
		local values = ringOf(s, Q, "Outer")
		local headK, best = 1, -1
		for k, v in values do
			if v > best then
				headK, best = k, v
			end
		end
		-- behind the head (against its way) the glow falls steadily for most of the lap
		for step = 1, FINE * 3 / 4 do
			local a = values[(headK - 1 - dir * (step - 1)) % FINE + 1]
			local b = values[(headK - 1 - dir * step) % FINE + 1]
			truthy(b <= a + EPS, "phrase " .. phrase .. ": the tail rose " .. step .. " samples behind the head")
		end
		truthy(runs(values, (best + values[(headK - 1 - dir * FINE / 2) % FINE + 1]) / 2) == 1, "not one head")
		local h0 = crest(s, Q, "Outer")
		local h1 = crest(state({ level = "Club", phrase = phrase, beat = 1.3 + lap }), Q, "Outer")
		local hHalf = crest(state({ level = "Club", phrase = phrase, beat = 1.3 + lap / 2 }), Q, "Outer")
		truthy(math.abs(moved(h0, h1, 1)) <= 1 / FINE, "the comet not back after a lap")
		truthy(math.abs(math.abs(moved(h0, hHalf, 1)) - 0.5) <= 1 / FINE, "the comet not half way at half a lap")
	end
end)

test("strobe ring: an Event peak strobes at most once a beat for StrobeBeats, white", function()
	local L = LV.Event
	local from = L.BlinderBeats + L.BlinderBlack
	local STEP = 0.01 -- beats between samples
	local edges, last, perBeat = 0, 0, {}
	for k = 0, math.floor(L.StrobeBeats / STEP) - 1 do
		local age = from + k * STEP
		local lo, hi, _, _, vhi = stats(state({ level = "Event", section = "drop", dropAge = age, peak = true }))
		truthy(lo == hi, "the strobe not the whole loop at " .. age)
		truthy(vhi == 0, "the strobe in the accent at " .. age)
		if hi > 0.5 and last <= 0.5 then
			edges += 1
			local b = math.floor(age + EPS)
			perBeat[b] = (perBeat[b] or 0) + 1
			truthy(perBeat[b] <= 1, "two strobes in beat " .. b)
		end
		last = hi
	end
	truthy(edges == L.StrobeBeats, edges .. " strobes, want " .. L.StrobeBeats)
	-- one strobe a beat, and RaveRig's clock never runs a beat shorter than 1 / FLASH_MAX_RATE
	truthy(edges / L.StrobeBeats <= 1, "more than a strobe a beat")
	for _, level in { "Club", "Rave" } do
		for k = 0, 40 do
			local _, hi = stats(state({ level = level, section = "drop", dropAge = k * 0.1, peak = true }))
			truthy(hi > 0, level .. " goes dark after a peak")
		end
	end
end)

test("blinder: an Event peak is full for a beat, then black for a beat", function()
	local L = LV.Event
	for _, age in { 0, 0.5, L.BlinderBeats - 0.01 } do
		local lo, _, _, _, vhi = stats(state({ level = "Event", section = "drop", dropAge = age, peak = true }))
		truthy(lo == 1 and vhi == 0, "not full white at " .. age)
	end
	for _, age in { L.BlinderBeats, L.BlinderBeats + L.BlinderBlack - 0.01 } do
		local _, hi = stats(state({ level = "Event", section = "drop", dropAge = age, peak = true }))
		truthy(hi == 0, "not black at " .. age)
	end
end)

test("gap hits: Event is black the beat before a mapped drop and full on it; the others keep going", function()
	local L = LV.Event
	for _, sec in { "build", "main", "drop" } do
		local _, hi = stats(state({ level = "Event", section = sec, buildProgress = 0.95, beatsToDrop = L.GapBeats / 2 }))
		truthy(hi == 0, "Event lit in the gap (" .. sec .. ")")
	end
	local lo = stats(state({ level = "Event", section = "drop", dropAge = 0.3 }))
	truthy(lo == 1, "Event not full on the drop")
	for _, level in { "Club", "Rave" } do
		local _, hi = stats(state({ level = level, section = "build", buildProgress = 0.95, beatsToDrop = 0.5 }))
		truthy(hi > 0, level .. " dark before a drop")
	end
end)

test("rising chase: Event's build is a solid ring on the drop; no build starts darker than its level's chase", function()
	local lo1 = stats(state({ level = "Event", section = "build", buildProgress = 1 }))
	truthy(lo1 == 1, "Event's build not solid on the drop")
	local lo, hi = stats(state({ level = "Event", section = "build", buildProgress = 0.97, beat = 7 }))
	truthy(hi - lo < (1 - 0.97 ^ H.BuildCurve) + EPS, "Event's build not near solid just before the drop")
	for _, level in HaloShow.LEVELS do
		local Q = patterned(level, "chase")
		local L2 = Q.levels[level]
		local blo, bhi = stats(state({ level = level, section = "build", buildProgress = 0, beat = 3 }), Q)
		local mlo, mhi = stats(state({ level = level, section = "main", beat = 3 }), Q)
		truthy(bhi >= mhi - 2 * (1 - math.cos(math.pi * L2.Lobes / COUNTS.Corona)) and blo >= mlo - EPS,
			level .. ": the build starts darker than its chase")
	end
	-- the chase speeds up: its way over the build's last tenth is more than over its first
	local function way(p0, p1)
		local Q = patterned("Rave", "chase")
		local a = crest(state({ section = "build", buildProgress = p0 }), Q, "Outer")
		local b = crest(state({ section = "build", buildProgress = p1 }), Q, "Outer")
		return math.abs(moved(a, b, 1 / Q.levels.Rave.Lobes))
	end
	truthy(way(0.9, 0.91) > way(0, 0.01), "the build's chase didn't speed up")
end)

test("a build climbs steadily to full on the drop", function()
	for _, level in HaloShow.LEVELS do
		local L = LV[level]
		-- the most a crest can stray from the samples: half a sample step off it, on the raised cosine's power
		local slack = 1 - math.cos(math.pi * L.Lobes / FINE) ^ (2 * L.Sharp)
		for _, beat in { 0, 3.3, 17.6 } do
			local loPrev, hiPrev, meanPrev = -1, -1, -1
			local STEPS = 100
			for k = 0, STEPS do
				local values = ringOf(state({ level = level, section = "build", beat = beat, buildProgress = k / STEPS }),
					nil, "Outer")
				local lo, hi, sum = math.huge, -math.huge, 0
				for _, v in values do
					lo, hi, sum = math.min(lo, v), math.max(hi, v), sum + v
				end
				local mean = sum / FINE
				truthy(lo >= loPrev - EPS and hi >= hiPrev - slack and mean >= meanPrev - EPS,
					level .. ": the build fell at " .. k / STEPS .. " (beat " .. beat .. ")")
				loPrev, hiPrev, meanPrev = lo, hi, mean
			end
			truthy(math.abs(loPrev - 1) <= EPS, level .. ": not full on the drop")
		end
	end
end)

test("a drop's flash lights the whole loop and decays over the beats after it", function()
	for _, level in HaloShow.LEVELS do
		local L = LV[level]
		local prev = math.huge
		for _, age in { 1, 1.5, 2, 4, 8 } do
			local lo = stats(state({ level = level, section = "drop", beat = 0.5, dropAge = age }))
			truthy(lo >= L.Flash * math.exp(-age / L.FlashDecay) - EPS, level .. ": a segment under the flash at " .. age)
			truthy(lo < prev, level .. ": the flash didn't fall by " .. age .. " beats")
			prev = lo
		end
	end
end)

test("a peak's flash is stronger than a drop's (Club and Rave; Event's peak is the blinder)", function()
	for _, level in { "Club", "Rave" } do
		for _, age in { 0, 1, 2, 4 } do
			local dropLo, _, dropMean = stats(state({ level = level, section = "drop", dropAge = age }))
			local peakLo, _, peakMean = stats(state({ level = level, section = "drop", dropAge = age, peak = true }))
			truthy(peakLo > dropLo and peakMean > dropMean, level .. ": a peak no stronger at " .. age .. " beats")
		end
	end
end)

test("a break: Rave and Event black out, then a dim ember; Club never goes dark", function()
	for _, level in { "Rave", "Event" } do
		local L = LV[level]
		for _, age in { 0, L.BlackBeats / 2, L.BlackBeats } do
			local _, hi = stats(state({ level = level, section = "break", breakAge = age, dropAge = 0, peak = true }))
			truthy(hi == 0, level .. ": lit " .. age .. " beats into a break")
		end
		for _, age in { L.BlackBeats + H.EmberBeats / 2, L.BlackBeats + 4 * H.EmberBeats } do
			for _, beat in { 0, PHRASE / 3 } do
				local _, hi = stats(state({ level = level, section = "break", breakAge = age, beat = beat }))
				truthy(hi > 0 and hi <= L.Ember * SWELL + EPS, level .. ": the ember at " .. hi .. ", " .. age .. " in")
			end
		end
	end
	for _, age in { 0, 1, 10 } do
		local lo = stats(state({ level = "Club", section = "break", breakAge = age }))
		truthy(lo >= LV.Club.Min and lo > 0, "Club dark " .. age .. " beats into a break")
	end
end)

test("accent: Club's is always 0; flashes, hits and strobes are white; the whole loop only while allRed", function()
	for phrase = 0, 11 do
		for _, sec in { "main", "drop", "build", "break" } do
			for _, beat in { 0.5, 2.25, 9.75 } do
				local over = { level = "Club", section = sec, phrase = phrase, beat = beat, breakAge = 6, dropAge = 0.5,
					peak = true, allRed = true, buildProgress = 0.5 }
				local _, _, _, _, ahi = stats(state(over))
				truthy(ahi == 0, "Club's accent in phrase " .. phrase .. " (" .. sec .. ")")
			end
		end
	end
	for _, level in { "Rave", "Event" } do
		local _, _, _, _, ahi, amean = stats(state({ level = level, section = "drop", beat = 0.5 }))
		truthy(ahi > 0.5 and amean < 0.5, level .. ": no accent band, or mostly accent")
		local alo = select(4, stats(state({ level = level, section = "drop", dropAge = 0.5, peak = true, allRed = true })))
		truthy(alo == 1, level .. ": not all accent while allRed")
		local _, _, _, _, _, flashA = stats(state({ level = level, section = "drop", dropAge = 1, beat = 0.5 }))
		truthy(flashA < amean, level .. ": a flash not whiter than its pattern")
	end
	-- Event's gap hit, blinder (without allRed) and strobes are white
	local _, _, _, _, ahi = stats(state({ level = "Event", section = "drop", dropAge = 0.2 }))
	truthy(ahi == 0, "Event's drop hit not white")
	_, _, _, _, ahi = stats(state({ level = "Event", section = "drop", dropAge = 0.2, peak = true }))
	truthy(ahi == 0, "Event's blinder not white without allRed")
end)

test("the long run: Rave and Event within Mix's tolerance of its white, accent and dark; full accent only while allRed",
	function()
	for _, level in { "Rave", "Event" } do
		local n, white, accent, dark = 0, 0, 0, 0
		longRun(level, function(s)
			local all = true
			for _, g in segs do
				local v, a = HaloShow.glow(s, P, g.u, g.i, g.ring)
				n += 1
				if v < H.DarkGlow then
					dark += 1
				elseif a >= 0.5 then
					accent += 1
				else
					white += 1
				end
				all = all and a == 1
			end
			truthy(not all or s.allRed, level .. ": the whole loop in the accent outside the peak's window")
		end)
		local tol = MIX.Tolerance
		local w, ac, d = white / n, accent / n, dark / n
		local shares = string.format("%.3f white, %.3f accent, %.3f dark", w, ac, d)
		truthy(math.abs(w - MIX.White) <= tol and math.abs(ac - MIX.Accent) <= tol and math.abs(d - MIX.Dark) <= tol,
			level .. ": " .. shares)
		print("      " .. level .. ": " .. shares)
	end
end)

test("Club is calmer than Rave; Event has deeper blacks and stronger flashes than Rave", function()
	for phrase = 0, 11 do
		for _, beat in { 0.5, 6.25 } do
			local clo, chi = stats(state({ level = "Club", phrase = phrase, beat = beat }))
			local rlo, rhi = stats(state({ level = "Rave", phrase = phrase, beat = beat }))
			local elo = stats(state({ level = "Event", phrase = phrase, beat = beat }))
			truthy(chi - clo < rhi - rlo, "Club's contrast not under Rave's in phrase " .. phrase)
			truthy(elo <= rlo, "Event's troughs over Rave's in phrase " .. phrase)
		end
	end
	-- a flash's strength: how far it lifts the loop's darkest segment of the way to full, over the same moment unflashed
	local function flash(level, age)
		local lit = stats(state({ level = level, section = "drop", dropAge = age, beat = 0.5 }))
		local calm = stats(state({ level = level, section = "drop", beat = 0.5 }))
		return (lit - calm) / (1 - calm)
	end
	for _, age in { 1, 2, 3 } do
		local c, r, e = flash("Club", age), flash("Rave", age), flash("Event", age)
		truthy(c < r, "Club's flash not under Rave's at " .. age)
		truthy(e > r, "Event's flash not over Rave's at " .. age)
	end
	-- the blacks: the long run's whole-loop dark frames (the gaps, the blinder's black, the strobes' off, the breaks)
	local black = {}
	for _, level in { "Rave", "Event" } do
		black[level] = 0
		longRun(level, function(s)
			local _, hi = stats(s)
			black[level] += hi == 0 and 1 or 0
		end)
	end
	truthy(black.Event > black.Rave, "Event's long run no blacker than Rave's")
	local _, rEmber = stats(state({ level = "Rave", section = "break", breakAge = 100 }))
	local _, eEmber = stats(state({ level = "Event", section = "break", breakAge = 100 }))
	truthy(eEmber < rEmber, "Event's break not darker than Rave's")
end)

test("the drop moments by level: Rave flashes every drop and goes full on peaks; Club's stay soft; four are Event's", function()
	local rave, club, event = LV.Rave, LV.Club, LV.Event
	truthy(rave.Flash > 0 and rave.PeakFlash == 1, "Rave: no flash on a drop, or its peak flash not full")
	truthy(club.PeakFlash < 1, "Club's peak flash goes to full")
	for _, level in { "Club", "Rave" } do
		for _, name in { "GapBeats", "BlinderBeats", "BlinderBlack", "StrobeBeats" } do
			truthy(LV[level][name] == 0, level .. " has Event's " .. name)
		end
	end
	for _, name in { "GapBeats", "BlinderBeats", "StrobeBeats" } do
		truthy(event[name] > 0, "Event lacks " .. name)
	end
	truthy(event.Doublings > rave.Doublings and rave.Doublings > club.Doublings - EPS,
		"Event's rising chase not over Rave's build")
	-- as drawn: Rave's peak drop full on its moment, its plain drop lit by its flash; Club's peak short of full
	local lo = stats(state({ level = "Rave", section = "drop", dropAge = 0, peak = true }))
	truthy(lo == 1, "Rave's peak drop not full")
	lo = stats(state({ level = "Rave", section = "drop", dropAge = 0 }))
	truthy(lo >= rave.Flash - EPS, "Rave's drop not flashed")
	local _, hi = stats(state({ level = "Club", section = "drop", dropAge = 0, peak = true }))
	truthy(hi < 1, "Club's peak goes to full")
end)

test("every glow and accent stays within 0..1; Club never under its Min and never in the accent", function()
	math.randomseed(1)
	local sections = { "main", "build", "drop", "break" }
	local ages = { 0, 0.3, 1.5, 2, 40, math.huge }
	for _ = 1, 20000 do
		local g = segs[math.random(#segs)]
		local s = state({
			level = HaloShow.LEVELS[math.random(#HaloShow.LEVELS)],
			section = sections[math.random(#sections)],
			beat = math.random() * PHRASE,
			phrase = math.random(-3, 40),
			buildProgress = math.random(),
			buildBeats = math.random(1, 32),
			dropAge = ages[math.random(#ages)],
			breakAge = ages[math.random(#ages)],
			beatsToDrop = ages[math.random(#ages)],
			peak = math.random() < 0.5,
			allRed = math.random() < 0.2,
			swell = math.random(),
		})
		local v, a = HaloShow.glow(s, P, g.u, g.i, g.ring)
		truthy(v == v and v >= 0 and v <= 1, "glow " .. tostring(v) .. " out of 0..1")
		truthy(a == a and a >= 0 and a <= 1, "accent " .. tostring(a) .. " out of 0..1")
		if s.level == "Club" then
			truthy(v >= LV.Club.Min and a == 0, "Club at " .. v .. ", accent " .. a)
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
