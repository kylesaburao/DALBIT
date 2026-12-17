-- Offline tests for the grill model (ReplicatedStorage/DalbitFood/Grill.luau). Plan.luau and Kit.luau are passed in
-- as source text and loaded in a shim environment (as menu.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitFood/tests/grill.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below
-- are the tests' own (not Kit's), so the expectations don't move when Kit is tuned. The last test checks the real
-- Kit.Food.Grill against the module.
local Grill = require("../Grill")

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
-- a colour with the methods Kit's other sections call while loading
local function colour(r, g, b)
	return {
		R = r,
		G = g,
		B = b,
		Lerp = function(self)
			return self
		end,
	}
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
				return colour(r / 255, g / 255, b / 255)
			end,
			new = colour,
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

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, what: string?)
	if math.abs(actual - expected) > 1e-6 then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

-- a seeded generator with Random's NextNumber (a 31-bit LCG: deterministic, good enough for tests)
local function rngOf(seed: number)
	local state = seed % 2147483647
	if state <= 0 then
		state += 2147483646
	end
	local r = {}
	function r:NextNumber(lo: number?, hi: number?): number
		state = (state * 48271) % 2147483647
		local a, b = lo or 0, hi or 1
		return a + (b - a) * (state / 2147483647)
	end
	return r
end

local CFG = {
	Classes = {
		Thin = { Kind = "meat", Fatty = false, BrowningAt = 4, DoneAt = 10, DoneWindow = 10 }, -- burnt at 50
		Thick = { Kind = "meat", Fatty = true, BrowningAt = 16, DoneAt = 40, DoneWindow = 20 }, -- burnt at 90
	},
	CharDelay = 30,
	BurntDeepen = 20,
	Capacity = { Small = 2, Large = 5 },
	SmokeDone = 0.25,
	SizzleRaw = 0.5,
	SizzleDone = 0.8,
	SizzleBurnt = 0.75,
	NpcReact = { 1, 3 },
	NpcDistractChance = 0.1,
	NpcLateReact = { 1, 2 },
	HelpAfter = 6,
	-- v2's sub-tables (6b3-C), which the tests of tests/grill_v2.luau exercise; these tests use whole pieces only
	Strip = { Pieces = 4, BiteMax = 0.4, MinPiece = 0.1, NpcCutAt = 0.5 },
	Flare = { Every = { 100, 140 }, Lasts = 10, Radius = 1, Rate = 2 },
	Dirt = { PerBurnt = 1, SwapAt = 3, RetryAfter = 30 },
}

local function withChance(chance: number)
	local c = table.clone(CFG)
	c.NpcDistractChance = chance
	return c
end

-- the stage name of a piece at a time
local function stageOf(piece, now): string
	return (Grill.stage(piece, now, CFG))
end

-- ---------------------------------------------------------------- stages
for cls, bounds in { Thin = { 4, 10, 50 }, Thick = { 16, 40, 90 } } do
	test("Grill.stage: " .. cls .. " goes raw, browning, done, burnt at its boundaries", function()
		local grill = Grill.new("Large", CFG)
		local p = Grill.place(grill, "x", cls, 100) :: any
		local b, d, bu = bounds[1], bounds[2], bounds[3]
		eq(stageOf(p, 100), "raw", "at placement")
		eq(stageOf(p, 100 + b - 0.01), "raw", "just before browning")
		eq(stageOf(p, 100 + b), "browning", "browning starts")
		eq(stageOf(p, 100 + d - 0.01), "browning", "just before done")
		eq(stageOf(p, 100 + d), "done", "done starts")
		eq(stageOf(p, 100 + bu - 0.01), "done", "just before burnt")
		eq(stageOf(p, 100 + bu), "burnt", "burnt starts")
		eq(stageOf(p, 100 + bu + 500), "burnt", "stays burnt")
		local t = Grill.times(cls, CFG)
		eq(t.browning, b, "times.browning")
		eq(t.done, d, "times.done")
		eq(t.burnt, bu, "times.burnt")
	end)
end

test("Grill.stage: fractions run 0..1 within raw and browning, hold through the window, rise while charring", function()
	local p = Grill.place(Grill.new("Large", CFG), "x", "Thin", 0) :: any
	local function f(now)
		local _, frac = Grill.stage(p, now, CFG)
		return frac
	end
	near(f(0), 0, "raw start")
	near(f(2), 0.5, "raw middle")
	near(f(4), 0, "browning start")
	near(f(7), 0.5, "browning middle")
	near(f(10), 0, "done start")
	near(f(19.9), 0, "end of the window")
	near(f(20), 0, "window ends")
	near(f(35), 0.5, "charring halfway")
	truthy(f(49.99) > 0.99 and f(49.99) <= 1, "nearly burnt")
	near(f(50), 0, "burnt start")
	near(f(60), 0.5, "burnt deepening")
	near(f(70), 1, "fully charred")
	near(f(500), 1, "stays charred")
	near(Grill.tone(p, 0, CFG), 0, "tone at placement")
	near(Grill.tone(p, 7, CFG), 1.5, "tone in browning")
	near(Grill.tone(p, 35, CFG), 2.5, "tone while charring")
	near(Grill.tone(p, 70, CFG), 4, "tone fully charred")
	local last = -1
	for i = 0, 800 do
		local tone = Grill.tone(p, i / 10, CFG)
		truthy(tone >= last, "tone never falls while it stays on")
		last = tone
	end
end)

-- ---------------------------------------------------------------- one doneness, state
-- catches a side model coming back: a piece cooks through as one, its seconds counted from its landing alone
test("Grill.seconds: a piece cooks through as one from its landing", function()
	local grill = Grill.new("Large", CFG)
	local p = Grill.place(grill, "x", "Thin", 0) :: any
	near(Grill.seconds(p, 0), 0, "at placement")
	near(Grill.seconds(p, 12), 12, "every second counts toward done")
	eq(rawget(Grill, "flip"), nil, "no flip")
	eq(rawget(Grill, "turnOver"), nil, "nothing to turn over")
end)

-- catches a piece needing a second side to be done, or a burnt piece reading anything but burnt
test("Grill.state: raw, then cooking, done at DoneAt with nothing else asked, burnt at its burnt time", function()
	local grill = Grill.new("Large", CFG)
	local p = Grill.place(grill, "x", "Thin", 0) :: any
	eq(Grill.state(p, 0, CFG), "raw")
	eq(Grill.state(p, 3, CFG), "raw", "still raw before browning")
	eq(Grill.state(p, 6, CFG), "cooking")
	eq(Grill.state(p, 9.9, CFG), "cooking", "almost done")
	eq(Grill.state(p, 10, CFG), "done", "done at DoneAt, no flip")
	eq(Grill.state(p, 40, CFG), "done", "in its window and charring")
	eq(Grill.state(p, 50, CFG), "burnt", "still burns if left")
end)

-- ---------------------------------------------------------------- capacity, take, anyone
test("Grill.place: refuses past the size class's capacity, and a take makes room", function()
	local grill = Grill.new("Small", CFG)
	eq(grill.cap, 2)
	local a = Grill.place(grill, "a", "Thin", 0) :: any
	truthy(Grill.place(grill, "b", "Thin", 0), "second fits")
	truthy(Grill.full(grill), "full")
	local p, why = Grill.place(grill, "c", "Thin", 0)
	eq(p, nil, "refused")
	eq(why, "full", "reason")
	eq(#grill.pieces, 2)
	Grill.take(grill, a.id, 5)
	truthy(not Grill.full(grill), "room again")
	truthy(Grill.place(grill, "c", "Thin", 5), "fits after a take")
	eq(Grill.new("Large", CFG).cap > Grill.new("Small", CFG).cap, true, "a larger class holds more")
	local ok = pcall(Grill.new, "Huge", CFG)
	eq(ok, false, "unknown size class")
end)

test("Grill.take: returns the piece, removes it, and freezes it", function()
	local grill = Grill.new("Large", CFG)
	local p = Grill.place(grill, "chadol", "Thin", 0) :: any
	Grill.place(grill, "other", "Thick", 0)
	local got = Grill.take(grill, p.id, 14) :: any
	eq(got, p, "the same piece")
	eq(got.cut, "chadol")
	eq(Grill.find(grill, p.id), nil, "removed")
	eq(#grill.pieces, 1)
	near(Grill.seconds(got, 14), 14)
	near(Grill.seconds(got, 500), 14, "frozen on the plate")
	eq(Grill.state(got, 500, CFG), "done", "stays as taken")
	eq(Grill.take(grill, p.id, 20), nil, "already gone")
end)

-- catches a lock on a piece: a taken piece goes back on another grill and anyone takes it again
test("anyone acts on any piece: nothing locks a piece", function()
	local grill = Grill.new("Large", CFG)
	local p = Grill.place(grill, "x", "Thin", 0, "a") :: any
	local taken = Grill.take(grill, p.id, 5) :: any -- one diner
	local back = Grill.adopt(grill, taken, 8, "b") :: any -- another puts it back on
	near(Grill.seconds(back, 20), 5 + 12, "its 5 s kept, cooking on from the re-place")
	truthy(Grill.take(grill, back.id, 20), "a third party takes it")
end)

-- ---------------------------------------------------------------- replication
test("Grill.encode and decode: round trip at several times", function()
	local grill = Grill.new("Large", CFG)
	local p = Grill.place(grill, "samgyeopsal", "Thick", 100) :: any
	local times = { 100, 110, 140, 160, 190, 200 }
	for _, now in times do
		local attrs = Grill.encode(p)
		for k, v in attrs do
			local t = type(v)
			truthy(t == "number" or t == "string" or t == "boolean", "attribute " .. k .. " is a plain value")
		end
		local q = Grill.decode(attrs) :: any
		eq(q.id, p.id)
		eq(q.cut, p.cut)
		eq(q.cls, p.cls)
		eq(q.frozen, false)
		for _, at in { now, now + 7, now + 90 } do
			near(Grill.seconds(q, at), Grill.seconds(p, at), "seconds")
			eq(stageOf(q, at), stageOf(p, at), "stage")
			eq(Grill.state(q, at, CFG), Grill.state(p, at, CFG), "state")
		end
	end
	local plated = Grill.take(grill, p.id, 210) :: any
	local back = Grill.decode(Grill.encode(plated)) :: any
	eq(back.frozen, true, "frozen survives")
	near(Grill.seconds(back, 999), Grill.seconds(plated, 999))
	eq(Grill.decode({}), nil, "no attributes, no piece")
	eq(Grill.decode({ Unrelated = 3 }), nil, "foreign attributes only")
	local names = {}
	for _, n in Grill.ATTR do
		table.insert(names, n)
	end
	local wire = Grill.encode(p)
	for _, name in names do
		truthy(wire[name] ~= nil, "encoded attribute " .. name)
	end
	for k in Grill.encode(p) do
		truthy(table.find(names, k), "encoded name " .. k .. " is in ATTR")
	end
end)

-- ---------------------------------------------------------------- smoke and sizzle
test("Grill.smoke: rises toward done, holds in the window, rises on charring, none when empty or plated", function()
	local grill = Grill.new("Large", CFG)
	near(Grill.smoke(grill.pieces, 0, CFG), 0, "empty grill")
	local p = Grill.place(grill, "x", "Thin", 0) :: any
	local function s(now)
		return Grill.smoke(grill.pieces, now, CFG)
	end
	near(s(0), 0, "raw")
	near(s(3.9), 0, "still raw")
	near(s(7), CFG.SmokeDone * 0.5, "halfway through browning")
	near(s(10), CFG.SmokeDone, "done")
	near(s(19), CFG.SmokeDone, "in the window")
	truthy(s(35) > CFG.SmokeDone and s(35) < 1, "charring")
	near(s(50), 1, "burnt")
	near(s(500), 1, "stays 1")
	local last = -1
	for i = 0, 700 do
		local v = s(i / 10)
		truthy(v >= last and v <= 1, "monotonic within 0..1")
		last = v
	end
	local q = Grill.place(grill, "y", "Thin", 30) :: any
	near(Grill.smoke({ q }, 40, CFG), CFG.SmokeDone, "a fresh piece done")
	near(s(40), Grill.smoke({ p }, 40, CFG), "the smokiest piece sets the level")
	Grill.take(grill, q.id, 40)
	Grill.take(grill, p.id, 40)
	near(Grill.smoke({ p, q }, 100, CFG), 0, "plated pieces don't smoke")
end)

test("Grill.sizzle: loud on landing, rising toward done, softer once done, quieter once burnt", function()
	local grill = Grill.new("Large", CFG)
	near(Grill.sizzle(grill.pieces, 0, CFG), 0, "empty grill")
	Grill.place(grill, "x", "Thin", 0)
	local function z(now)
		return Grill.sizzle(grill.pieces, now, CFG)
	end
	near(z(0), CFG.SizzleRaw)
	near(z(5), CFG.SizzleRaw + (1 - CFG.SizzleRaw) * 0.5)
	near(z(9.999999), 1, "full just before done")
	near(z(10), CFG.SizzleDone, "softens at done (item 43)")
	near(z(30), CFG.SizzleDone, "soft through the window and the charring")
	near(z(50), CFG.SizzleBurnt)
end)

-- ---------------------------------------------------------------- NPC diners
-- applies a step's actions the way the runtime would; returns the taken pieces and the burn events
local function apply(grill, actions, now, taken, burns)
	for _, a in actions do
		if a.kind == "take" then
			local p = Grill.take(grill, a.id, now)
			if p then
				table.insert(taken, p)
			end
		elseif a.kind == "burn" then
			table.insert(burns, a)
		end
	end
end

-- an evening at one grill: a piece lands every 12 s while there is room, thin and thick alternating
local function evening(seed: number, cfg, length: number)
	local rng = rngOf(seed)
	local grill = Grill.new("Large", cfg)
	local taken, burns, placed = {}, {}, 0
	local dt, nextPlace = 0.5, 0
	local t = 0
	while t <= length do
		if t >= nextPlace then
			nextPlace += 12
			local cls = if placed % 2 == 0 then "Thin" else "Thick"
			if Grill.place(grill, "cut" .. placed, cls, t) then
				placed += 1
			end
		end
		apply(grill, Grill.npcStep(grill, t, rng, cfg), t, taken, burns)
		t += dt
	end
	return taken, burns, placed, grill
end

test("Grill.npcStep: nothing happens before a piece is done", function()
	local grill = Grill.new("Large", CFG)
	Grill.place(grill, "x", "Thin", 0)
	local rng = rngOf(7)
	for t = 0, 9 do
		eq(#Grill.npcStep(grill, t, rng, CFG), 0, "t=" .. t)
	end
end)

-- catches an NPC diner flipping, or taking a piece before it is done or long after the reaction delay
test("Grill.npcStep: a diner takes a whole piece within the reaction delay after it is done, never flips", function()
	local cfg = withChance(0)
	local grill = Grill.new("Large", cfg)
	local p = Grill.place(grill, "x", "Thin", 0) :: any
	local rng = rngOf(3)
	local takenAt
	local t = 0
	while t < 60 and not takenAt do
		for _, a in Grill.npcStep(grill, t, rng, cfg) do
			truthy(a.kind ~= "flip", "no flip action")
			if a.kind == "take" then
				takenAt = t
				Grill.take(grill, a.id, t)
			end
		end
		t += 0.1
	end
	local done = cfg.Classes.Thin.DoneAt
	truthy(
		takenAt and takenAt >= done + cfg.NpcReact[1] - 1e-6 and takenAt <= done + cfg.NpcReact[2] + 0.2,
		"take in the delay after done"
	)
	eq(Grill.state(p, takenAt, cfg), "done", "taken done")
end)

test("Grill.npcStep: the same plan whatever the spacing of the calls", function()
	local cfg = withChance(0)
	local function takeTime(dt: number): number
		local grill = Grill.new("Large", cfg)
		Grill.place(grill, "x", "Thin", 0)
		local rng = rngOf(11)
		local t = 0
		while t < 30 do
			for _, a in Grill.npcStep(grill, t, rng, cfg) do
				if a.kind == "take" then
					return a.id and t
				end
			end
			t += dt
		end
		return -1
	end
	local fine, coarse = takeTime(0.05), takeTime(1)
	truthy(math.abs(fine - coarse) <= 1, "the coarse step lands within its own spacing of the fine one")
end)

test("Grill.npcStep: over an evening most pieces are taken done and a few burn", function()
	local taken, burns, placed = evening(42, CFG, 3600)
	local counts = { done = 0, burnt = 0, other = 0 }
	for _, p in taken do
		local s = Grill.state(p, 1e9, CFG) -- frozen: any time
		counts[if s == "done" or s == "burnt" then s else "other"] += 1
	end
	truthy(#taken >= 200, "a busy evening takes many pieces, got " .. #taken)
	truthy(placed >= #taken, "all taken were placed")
	eq(counts.other, 0, "nothing is taken half cooked")
	truthy(counts.done / #taken >= 0.8, "most pieces done: " .. counts.done .. " of " .. #taken)
	truthy(counts.burnt >= 1, "a few burn")
	truthy(counts.burnt / #taken <= 0.2, "burns stay a minority: " .. counts.burnt .. " of " .. #taken)
	eq(#burns, counts.burnt, "one burn event per burnt piece")
	local seen = {}
	for _, b in burns do
		truthy(not seen[b.id], "each piece reports its burn once")
		seen[b.id] = true
	end
end)

test("Grill.npcStep: with no distraction chance nothing burns; with certainty every piece does", function()
	local taken, burns = evening(5, withChance(0), 1800)
	truthy(#taken > 50, "pieces taken")
	eq(#burns, 0, "no burn events")
	for _, p in taken do
		eq(Grill.state(p, 1e9, CFG), "done", "done")
	end
	local taken2, burns2 = evening(5, withChance(1), 1800)
	truthy(#taken2 > 10, "pieces taken")
	truthy(#burns2 >= #taken2, "every piece burned (those still on the grill too)")
	local burned = {}
	for _, b in burns2 do
		burned[b.id] = true
	end
	for _, p in taken2 do
		truthy(burned[p.id], "a burn event for piece " .. p.id)
		eq(Grill.state(p, 1e9, CFG), "burnt", "burnt")
	end
end)

test("Grill.npcStep: deterministic for a seed", function()
	local a, ba = evening(99, CFG, 1200)
	local b, bb = evening(99, CFG, 1200)
	eq(#a, #b)
	eq(#ba, #bb)
	for i, p in a do
		eq(p.cut, b[i].cut)
		near(p.secs, b[i].secs)
	end
end)

-- ---------------------------------------------------------------- staff help
-- catches a passing server flipping, taking too early, or taking a burnt piece
test("Grill.helpStep: takes only a piece left done for HelpAfter seconds, before it burns", function()
	local grill = Grill.new("Large", CFG)
	local p = Grill.place(grill, "x", "Thin", 0) :: any
	eq(Grill.helpStep(grill, 5, CFG), nil, "raw")
	eq(Grill.helpStep(grill, 10 + CFG.HelpAfter - 0.1, CFG), nil, "done only briefly")
	local act = Grill.helpStep(grill, 10 + CFG.HelpAfter, CFG) :: any
	eq(act.kind, Grill.ACTION.Take, "a take")
	eq(act.id, p.id)
	eq(Grill.helpStep(grill, 50, CFG), nil, "already burnt: left on the grill")
end)

test("Grill.helpStep: picks the most neglected of several", function()
	local grill = Grill.new("Large", CFG)
	local a = Grill.place(grill, "a", "Thin", 0) :: any
	local b = Grill.place(grill, "b", "Thin", -5) :: any
	local c = Grill.place(grill, "c", "Thin", 8) :: any
	local act = Grill.helpStep(grill, 20, CFG) :: any
	eq(act.id, b.id, "b went on earliest")
	Grill.take(grill, b.id, 20)
	eq((Grill.helpStep(grill, 20, CFG) :: any).id, a.id, "then a")
	truthy(c, "c was not neglected")
end)

test("Grill.helpStep: staff takes catch pieces diners neglect", function()
	local cfg = withChance(1) -- every diner is distracted
	local grill = Grill.new("Large", cfg)
	Grill.place(grill, "x", "Thick", 0)
	local rng = rngOf(2)
	local t, helped = 0, false
	while t < 120 and not helped do
		local act = Grill.helpStep(grill, t, cfg)
		if act then
			truthy(Grill.take(grill, act.id, t), "the take lands")
			helped = true
			truthy(t >= 40 + cfg.HelpAfter - 1e-6 and t < 90, "staff step in before it burns")
		end
		apply(grill, Grill.npcStep(grill, t, rng, cfg), t, {}, {})
		t += 0.5
	end
	truthy(helped, "staff helped")
end)

-- catches a visit flipping or taking more than VisitPieces, or taking a raw or burnt piece
test("Grill.visitStep: takes done pieces only, the lowest ids first, at most VisitPieces", function()
	local cfg = table.clone(CFG)
	cfg.VisitPieces = 2
	local grill = Grill.new("Large", cfg)
	local early = Grill.place(grill, "x", "Thin", -45) :: any -- burnt by 5
	eq(#Grill.visitStep(grill, 5, cfg), 0, "nothing done while the rest are raw, the burnt one left")
	local doneA = Grill.place(grill, "x", "Thin", 0) :: any
	local doneB = Grill.place(grill, "x", "Thin", 0) :: any
	Grill.place(grill, "x", "Thin", 0)
	local acts = Grill.visitStep(grill, 12, cfg) :: any
	eq(#acts, 2, "at most VisitPieces takes")
	eq(acts[1].kind, Grill.ACTION.Take, "takes")
	eq(acts[1].id, doneA.id, "the lowest id first")
	eq(acts[2].id, doneB.id, "then the next")
	truthy(early, "the burnt piece stays")
	eq(#Grill.visitStep(grill, 100, cfg), 0, "burnt pieces are left on the grill")
end)

test("Grill.visitStep: a config with no VisitPieces is an error; takeable reads one piece", function()
	local grill = Grill.new("Large", CFG)
	local p = Grill.place(grill, "x", "Thin", 0) :: any
	eq(pcall(Grill.visitStep, grill, 0, CFG), false, "no VisitPieces")
	eq(Grill.takeable(p, 5, CFG), false, "cooking")
	eq(Grill.takeable(p, 13, CFG), true, "done")
	eq(Grill.takeable(p, 60, CFG), false, "burnt")
end)

-- ---------------------------------------------------------------- the real Kit
test("Kit.Food.Grill: the real values satisfy the module's contract", function()
	local K = Kit.Food.Grill
	truthy(K, "Kit.Food.Grill exists")
	for cls, c in K.Classes do
		truthy(c.BrowningAt > 0 and c.BrowningAt < c.DoneAt, cls .. ": browning before done")
		truthy(c.DoneWindow > 0, cls .. ": a done window")
	end
	truthy(K.Classes.Thin.DoneAt <= K.Classes.Thick.DoneAt, "thin cooks no slower than thick")
	for cls, c in K.Classes do
		eq(c.Flip, nil, cls .. ": no Flip key (brief 74 item 34)")
	end
	truthy(K.Capacity.Large > K.Capacity.Small, "a 6-top's grill is larger than a small one")
	truthy(K.NpcDistractChance > 0 and K.NpcDistractChance < 0.5, "NPCs grill mostly well")
	truthy(K.NpcReact[1] <= K.NpcReact[2] and K.NpcLateReact[1] <= K.NpcLateReact[2], "ranges ordered")
	truthy(K.HelpAfter > K.NpcReact[2], "staff don't pre-empt attentive diners")
	truthy(K.SmokeDone > 0 and K.SmokeDone < 1, "smoke at done is a wisp")
	-- a whole evening runs on it
	for size in K.Capacity do
		local grill = Grill.new(size, K)
		local rng = rngOf(8)
		Grill.place(grill, "x", "Thin", 0)
		Grill.place(grill, "y", "Thick", 0)
		for t = 0, 200 do
			apply(grill, Grill.npcStep(grill, t, rng, K), t, {}, {})
			local smoke = Grill.smoke(grill.pieces, t, K)
			truthy(smoke >= 0 and smoke <= 1, "smoke in range")
		end
	end
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
