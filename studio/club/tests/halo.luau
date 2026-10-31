-- Offline tests for ECLIPSE's overhead loop in the rave (the pure module studio/club/client/HaloShow.luau), on Kit's own
-- values (Kit.ClubLife.Rave.Halo, as Kit.ClubLife.Client publishes them). Plan.luau and Kit.luau are passed in as
-- source text and loaded in a shim environment (as studio/player/tests/edge.luau's). Run from the repo root:
--     luau studio/club/tests/halo.luau -a "$(cat studio/build/Plan.luau)" "$(cat studio/build/Kit.luau)"
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The rings' segments
-- are the tests' own (evenly spread), not the built halo's; RaveRig's state and its Normal and reduce motion paths
-- are covered by studio/club/tests/rave.luau.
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

local function state(over)
	local s = {
		level = "Rave", beat = 0, beatsPerPhrase = PHRASE, phrase = 0, section = "main", buildProgress = 0,
		dropAge = math.huge, breakAge = math.huge, peak = false, swell = SWELL,
	}
	for k, v in over or {} do
		s[k] = v
	end
	return s
end

-- the glow's min, max and mean over the tests' segments in state s (with params Q)
local function stats(s, Q)
	local lo, hi, sum = math.huge, -math.huge, 0
	for _, g in segs do
		local v = HaloShow.glow(s, Q or P, g.u, g.i, g.ring)
		lo, hi, sum = math.min(lo, v), math.max(hi, v), sum + v
	end
	return lo, hi, sum / #segs
end

test("params reads every published value, and is nil while one is missing", function()
	truthy(P, "params is nil on Kit.ClubLife.Client")
	truthy(#P.patterns == #string.split(H.Patterns, ","), "a pattern of Kit's list didn't read")
	for _, level in HaloShow.LEVELS do
		truthy(P.levels[level], "no " .. level .. " level")
	end
	local partial = table.clone(attrs)
	partial["RaveHalo_Event_" .. HaloShow.LEVEL[1]] = nil
	truthy(HaloShow.params(partial) == nil, "params read with a level value missing")
	local bad = table.clone(attrs)
	bad.RaveHalo_Patterns = "all,nosuch"
	truthy(HaloShow.params(bad) == nil, "params read an unknown pattern")
end)

test("the chase moves one way through a phrase and the other way through the next", function()
	-- the chase alone: the pattern list cut to "all"
	local only = table.clone(attrs)
	only.RaveHalo_Patterns = HaloShow.PATTERNS[1]
	local Q = HaloShow.params(only)
	local N = 720 -- sample points round the ring: fine enough to find the crest within a step's motion
	local function crest(s)
		local best, at = -1, 0
		for k = 0, N - 1 do
			local v = HaloShow.glow(s, Q, k / N, k + 1, "Outer")
			if v > best then
				best, at = v, k / N
			end
		end
		return at
	end
	for _, level in HaloShow.LEVELS do
		local L = Q.levels[level]
		local step = 0.25 -- beats between the two looks: the crest moves Rate * step / Lobes of a turn
		local spacing = 1 / L.Lobes
		local function motion(phrase)
			local a = crest(state({ level = level, phrase = phrase, beat = 1 }))
			local b = crest(state({ level = level, phrase = phrase, beat = 1 + step }))
			-- the shortest signed move, mod a lobe spacing (the lobes are alike)
			return (b - a + spacing / 2) % spacing - spacing / 2
		end
		local want = L.Rate * step / L.Lobes
		for _, phrase in { -1, 0, 1, 2 } do
			local m = motion(phrase)
			local dir = phrase % 2 == 0 and 1 or -1
			truthy(math.abs(m - dir * want) <= 1 / N, level .. " phrase " .. phrase .. ": moved " .. m .. ", want "
				.. dir * want)
		end
	end
end)

test("a drop's flash lights the whole loop and decays over the beats after it", function()
	for _, level in HaloShow.LEVELS do
		local L = P.levels[level]
		local prev = math.huge
		for _, age in { 0, 0.5, 1, 2, 4, 8 } do
			local lo = stats(state({ level = level, section = "drop", beat = 0.5, dropAge = age }))
			truthy(lo >= L.Flash * math.exp(-age / L.FlashDecay) - EPS, level .. ": a segment under the flash at " .. age)
			truthy(lo < prev, level .. ": the flash didn't fall by " .. age .. " beats")
			prev = lo
		end
		local lo0 = stats(state({ level = level, section = "drop", beat = 0.5, dropAge = 0 }))
		truthy(lo0 >= L.Flash - EPS, level .. ": the flash didn't light the whole loop")
	end
end)

test("a peak's flash is stronger than a drop's", function()
	for _, level in HaloShow.LEVELS do
		for _, age in { 0, 1, 2, 4 } do
			local dropLo, _, dropMean = stats(state({ level = level, section = "drop", dropAge = age }))
			local peakLo, _, peakMean = stats(state({ level = level, section = "drop", dropAge = age, peak = true }))
			truthy(peakLo > dropLo and peakMean > dropMean, level .. ": a peak no stronger at " .. age .. " beats")
		end
	end
end)

test("a break blacks the loop out, then a dim ember", function()
	for _, level in HaloShow.LEVELS do
		local L = P.levels[level]
		for _, age in { 0, H.BlackBeats / 2, H.BlackBeats } do
			local _, hi = stats(state({ level = level, section = "break", breakAge = age, dropAge = 0, peak = true }))
			truthy(hi == 0, level .. ": lit " .. age .. " beats into a break")
		end
		for _, age in { H.BlackBeats + H.EmberBeats / 2, H.BlackBeats + H.EmberBeats, H.BlackBeats + 4 * H.EmberBeats } do
			for _, beat in { 0, PHRASE / 3, PHRASE / 2 } do
				local _, hi = stats(state({ level = level, section = "break", breakAge = age, beat = beat }))
				truthy(hi > 0 and hi <= L.Ember * SWELL + EPS, level .. ": the ember at " .. hi .. ", " .. age .. " beats in")
			end
		end
	end
end)

test("a build climbs steadily to full on the drop", function()
	-- the climb's envelope: its crests, troughs and mean on a ring sampled finely enough that they are the chase's own,
	-- whatever the speeding chase's phase
	local N = 720
	local function fine(s)
		local lo, hi, sum = math.huge, -math.huge, 0
		for k = 0, N - 1 do
			local v = HaloShow.glow(s, P, k / N, k + 1, "Outer")
			lo, hi, sum = math.min(lo, v), math.max(hi, v), sum + v
		end
		return lo, hi, sum / N
	end
	for _, level in HaloShow.LEVELS do
		local L = P.levels[level]
		-- the most a crest can stray from the samples: half a sample step off it, on the raised cosine's power
		local slack = 1 - math.cos(math.pi * L.Lobes / N) ^ (2 * L.Sharp)
		for _, beat in { 0, 3.3, 17.6 } do
			local loPrev, hiPrev, meanPrev = -1, -1, -1
			local STEPS = 100
			for k = 0, STEPS do
				local s = state({ level = level, section = "build", beat = beat, buildProgress = k / STEPS })
				local lo, hi, mean = fine(s)
				truthy(lo >= loPrev - EPS and hi >= hiPrev - slack and mean >= meanPrev - EPS,
					level .. ": the build fell at " .. k / STEPS .. " (beat " .. beat .. ")")
				loPrev, hiPrev, meanPrev = lo, hi, mean
			end
			truthy(math.abs(loPrev - 1) <= EPS, level .. ": not full on the drop")
			local lo0, hi0 = stats(state({ level = level, section = "build", beat = beat }))
			truthy(hi0 <= SWELL + EPS and lo0 >= 0, level .. ": the build's start over the swell")
		end
	end
end)

test("Event is above Rave", function()
	for _, sec in { "main", "drop" } do
		for phrase = 0, #P.patterns - 1 do
			for _, beat in { 0.25, 5.5, 20 } do
				local rLo, rHi = stats(state({ level = "Rave", section = sec, phrase = phrase, beat = beat }))
				local eLo, eHi = stats(state({ level = "Event", section = sec, phrase = phrase, beat = beat }))
				truthy(eHi >= rHi - EPS, sec .. " phrase " .. phrase .. ": Event's crests under Rave's")
				truthy(eHi - eLo > rHi - rLo, sec .. " phrase " .. phrase .. ": Event's contrast not over Rave's")
			end
		end
	end
	for _, age in { 0, 1, 3 } do
		for _, peak in { false, true } do
			local rLo = stats(state({ level = "Rave", section = "drop", dropAge = age, peak = peak }))
			local eLo = stats(state({ level = "Event", section = "drop", dropAge = age, peak = peak }))
			truthy(eLo >= rLo - EPS, "the flash at " .. age .. " beats: Event's under Rave's")
		end
	end
end)

test("each phrase's pattern changes on the beat, the first lights the whole loop", function()
	local only = table.clone(attrs)
	only.RaveHalo_Patterns = HaloShow.PATTERNS[1]
	local whole = HaloShow.params(only)
	for k, id in P.patterns do
		local phrase = k - 1
		local differs, dark = false, false
		for _, g in segs do
			local function masked(beat)
				-- the pattern's effect alone: the glow over the same state's with the pattern list cut to "all", 1 or
				-- MaskFloor
				local s = state({ phrase = phrase, beat = beat })
				local free = HaloShow.glow(s, whole, g.u, g.i, g.ring)
				return free > 0 and HaloShow.glow(s, P, g.u, g.i, g.ring) / free or 1
			end
			local a, b = masked(2), masked(3)
			dark = dark or a < 1 - EPS
			differs = differs or math.abs(a - b) > EPS
		end
		if id == 1 then
			truthy(not dark, "phrase " .. phrase .. " (all) dims a segment")
		else
			truthy(dark and differs, "phrase " .. phrase .. " (" .. HaloShow.PATTERNS[id] .. ") doesn't step on the beat")
		end
	end
end)

test("every glow stays within 0..1", function()
	math.randomseed(1)
	local sections = { "main", "build", "drop", "break" }
	local ages = { 0, 0.3, 2, 40, math.huge }
	for _ = 1, 20000 do
		local g = segs[math.random(#segs)]
		local s = state({
			level = HaloShow.LEVELS[math.random(#HaloShow.LEVELS)],
			section = sections[math.random(#sections)],
			beat = math.random() * PHRASE,
			phrase = math.random(-3, 40),
			buildProgress = math.random(),
			dropAge = ages[math.random(#ages)],
			breakAge = ages[math.random(#ages)],
			peak = math.random() < 0.5,
			swell = math.random(),
		})
		local v = HaloShow.glow(s, P, g.u, g.i, g.ring)
		truthy(v == v and v >= 0 and v <= 1, "glow " .. tostring(v) .. " out of 0..1")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
