-- Offline tests for grill v2 (6b3-C: Grill.luau's facade over GrillPiece, GrillCuts, GrillFlare, GrillGrate, GrillChef;
-- contract C4, docs/detail-notes/6b/6b3-c4-grill.md). Plan.luau and Kit.luau are passed in as source text and loaded
-- in a shim environment (as grill.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitFood/tests/grill_v2.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below are
-- the tests' own, shaped like item 43's (20 s a side, 20 s more to burnt, sides 15 s), so the expectations don't move
-- when Kit is tuned. The last test checks the real Kit.Food.Grill.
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
	return { R = r, G = g, B = b, Lerp = function(self)
		return self
	end }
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

-- a seeded generator with Random's NextNumber (a 31-bit LCG)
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

-- a generator that always draws the middle: Flare.Every's midpoint, the first of the fatty pieces' middle one
local MID = {}
function MID:NextNumber(lo: number?, hi: number?): number
	local a, b = lo or 0, hi or 1
	return (a + b) / 2
end

local CFG = {
	Classes = {
		Lean = { Kind = "meat", Fatty = false, BrowningAt = 7, DoneAt = 20, DoneWindow = 10 }, -- burnt at 40
		Belly = { Kind = "meat", Fatty = true, BrowningAt = 7, DoneAt = 20, DoneWindow = 10 },
		Garlic = { Kind = "side", Fatty = false, BrowningAt = 5, DoneAt = 15, DoneWindow = 10 }, -- burnt 35
		Mushroom = { Kind = "side", Fatty = false, BrowningAt = 5, DoneAt = 30, DoneWindow = 10 },
	},
	CharDelay = 10,
	BurntDeepen = 20,
	Capacity = { Small = 4, Large = 8 },
	SmokeDone = 0.3,
	SizzleRaw = 0.4,
	SizzleDone = 0.6,
	SizzleBurnt = 0.3,
	NpcReact = { 1, 3 },
	NpcDistractChance = 0,
	NpcLateReact = { 1, 2 },
	HelpAfter = 6,
	Strip = { Pieces = 4, BiteMax = 0.4, MinPiece = 0.1, NpcCutAt = 0.5 },
	Flare = { Every = { 100, 140 }, Lasts = 10, Radius = 1, Rate = 2 },
	Dirt = { PerBurnt = 1, SwapAt = 3, RetryAfter = 30 },
}

local S, ST, L, E = Grill.STAGE, Grill.STATE, Grill.LOOK, Grill.EVENT

local function stageOf(p, now)
	return (Grill.stage(p, now, CFG))
end

local function kinds(events)
	local out = {}
	for _, e in events do
		table.insert(out, e.kind)
	end
	return table.concat(out, ",")
end

-- ---------------------------------------------------------------- times
-- catches a piece needing more than its own DoneAt, or not burning when left
test("times: done at DoneAt with no flip, burnt DoneWindow + CharDelay after", function()
	local t = Grill.times("Lean", CFG)
	eq(t.done, 20, "done")
	eq(t.burnt, 40, "burnt")
	local g = Grill.new("Large", CFG)
	local p = Grill.place(g, "x", "Lean", 0) :: any
	eq(stageOf(p, 19.9), S.Browning, "browning before 20")
	eq(stageOf(p, 20), S.Done, "done at 20")
	eq(Grill.state(p, 20, CFG), ST.Done, "the piece is done")
	eq(stageOf(p, 39.9), S.Done, "still done")
	eq(Grill.state(p, 40, CFG), ST.Burnt, "burnt if left")
end)

-- ---------------------------------------------------------------- strips and cuts
test("cuts: 3 cuts make 4 pieces that keep their seconds, strip and cut index", function()
	local g = Grill.new("Large", CFG)
	local s = Grill.placeStrip(g, "belly", "Lean", 0, 11) :: any
	eq(s.strip, 1, "the first strip")
	eq(s.len, 1, "uncut")
	eq(Grill.needsCut(s, CFG), true, "an uncut strip is one an NPC cuts")
	eq(Grill.portions(s, CFG), CFG.Strip.Pieces, "an uncut strip is the strip's bites")
	local b = Grill.cut(g, s.id, 0.5, 15, 22) :: any
	truthy(b ~= nil, "the first cut")
	eq(Grill.needsCut(s, CFG), true, "a half is still one an NPC cuts")
	eq(Grill.portions(s, CFG), CFG.Strip.Pieces / 2, "a half is half the bites")
	local c = Grill.cut(g, s.id, 0.5, 16, 22) :: any
	local d = Grill.cut(g, b.id, 0.5, 17, 22) :: any
	eq(#g.pieces, 4, "3 cuts, 4 pieces")
	local cutIndex, lens, slots = {}, 0, 0
	for _, p in g.pieces do
		eq(p.strip, s.strip, "same strip")
		near(p.len, 0.25, "a quarter")
		eq(Grill.needsCut(p, CFG), false, "a quarter is a bite")
		eq(Grill.portions(p, CFG), 1, "one bite's worth")
		near(Grill.seconds(p, 30), 30, "its seconds kept, still cooking")
		eq(p.actor, 11, "the placer keeps the credit")
		eq(p.cutBy, 22, "the cutter")
		table.insert(cutIndex, p.cutIndex)
		lens += p.len
		slots += p.slots
	end
	table.sort(cutIndex)
	eq(table.concat(cutIndex, ","), "0,1,2,3", "cut indices")
	near(lens, 1, "the lengths sum to the strip")
	near(slots, CFG.Strip.Pieces, "the slots sum to the strip's")
	eq(c.cutIndex, 2, "the second cut's piece")
	eq(d.cutIndex, 3, "the third cut's piece")
end)

test("cuts: at is a fraction along the piece from its start end; uneven cuts; refusals", function()
	local g = Grill.new("Large", CFG)
	local s = Grill.placeStrip(g, "belly", "Lean", 0, 1, { x = 0, z = 0 }, { x = 1, z = 0, length = 4 }) :: any
	local b = Grill.cut(g, s.id, 0.25, 1) :: any
	near(s.len, 0.25, "the part before at")
	near(b.len, 0.75, "the rest")
	near(s.pos.x, -1.5, "first part's centre")
	near(b.pos.x, 0.5, "second part's centre")
	near(s.axis.length, 1, "first part's length in studs")
	near(b.axis.length, 3, "second part's length in studs")
	eq(Grill.needsCut(s, CFG), false, "a quarter")
	eq(Grill.needsCut(b, CFG), true, "three quarters")
	eq(Grill.portions(b, CFG), 3, "three bites' worth")
	local c = Grill.cut(g, b.id, 0.45, 2) :: any
	near(b.len, 0.3375, "an uneven cut's part")
	near(c.len, 0.4125, "the other part, just over a bite")
	eq(Grill.needsCut(b, CFG), false, "a little over a quarter is a bite")
	eq(Grill.needsCut(c, CFG), true, "over BiteMax an NPC cuts it")
	eq(Grill.portions(c, CFG), 2, "rounded to its nearest bites, 0.4125 of 4")
	local none, why = Grill.cut(g, s.id, 0.2, 3)
	eq(none, nil, "too short a part")
	eq(why, Grill.REASON.Short, "reason short")
	local whole = Grill.place(g, "garlic", "Garlic", 0) :: any
	local _, why2 = Grill.cut(g, whole.id, 0.5, 3)
	eq(why2, Grill.REASON.Whole, "a whole piece is not cut")
	eq(Grill.portions(whole, CFG), 1, "a whole piece is one bite's worth")
	eq((Grill.cut(g, 999, 0.5, 3)), nil, "absent piece")
end)

-- ---------------------------------------------------------------- capacity
test("capacity: 8 slots hold one order's 2 strips; 4 hold one; cuts need no room", function()
	local big = Grill.new("Large", CFG)
	local a = Grill.placeStrip(big, "x", "Lean", 0) :: any
	local b = Grill.placeStrip(big, "x", "Lean", 0) :: any
	truthy(a ~= nil and b ~= nil, "two strips fit")
	eq(Grill.full(big), true, "full")
	local none, why = Grill.placeStrip(big, "x", "Lean", 0)
	eq(none, nil, "a third strip does not")
	eq(why, Grill.REASON.Full, "reason full")
	eq((Grill.place(big, "x", "Lean", 0)), nil, "nor a whole piece")
	local half = Grill.cut(big, a.id, 0.5, 1) :: any
	truthy(Grill.cut(big, a.id, 0.5, 1) ~= nil and Grill.cut(big, half.id, 0.5, 1) ~= nil, "a full grill still cuts")
	eq(#big.pieces, 5, "4 bites and a strip")
	near(Grill.used(big), 8, "cutting keeps the slots")
	local small = Grill.new("Small", CFG)
	truthy(Grill.placeStrip(small, "x", "Lean", 0) ~= nil, "one strip on a 2-seat")
	eq((Grill.placeStrip(small, "x", "Lean", 0)), nil, "not two")
	Grill.take(small, small.pieces[1].id, 1)
	for i = 1, 4 do
		truthy(Grill.place(small, "x", "Lean", 1) ~= nil, "whole piece " .. i)
	end
	eq(Grill.full(small), true, "4 whole pieces fill it")
	eq(Grill.fits(small, 1), false, "no slot free")
end)

test("capacity: a side takes its class's Slots, a class naming none one; a full grill refuses it", function()
	local cfg = table.clone(CFG)
	cfg.Classes = table.clone(CFG.Classes)
	local sideSlots = 2
	cfg.Classes.Garlic = table.clone(CFG.Classes.Garlic)
	cfg.Classes.Garlic.Slots = sideSlots
	local g = Grill.new("Small", cfg)
	local side = Grill.place(g, "x", "Garlic", 0) :: any
	eq(side.slots, sideSlots, "a side takes its Slots")
	eq(Grill.slotsOf(cfg, "Garlic"), sideSlots, "Grill.slotsOf")
	eq(Grill.slotsOf(cfg, "Lean"), 1, "a class with no Slots takes one")
	near(Grill.used(g), sideSlots, "used counts them")
	for _ = 1, (cfg.Capacity.Small - sideSlots) // sideSlots do
		truthy(Grill.place(g, "x", "Garlic", 0) ~= nil, "another side")
	end
	local none, why = Grill.place(g, "x", "Garlic", 0)
	eq(none, nil, "no side past the capacity")
	eq(why, Grill.REASON.Full, "reason full")
	-- a slot is left only when the capacity is odd in sides: one slot fits a bite but not a side
	local odd = Grill.new("Small", cfg)
	odd.cap = cfg.Capacity.Small - 1
	for _ = 1, odd.cap // sideSlots do
		Grill.place(odd, "x", "Garlic", 0)
	end
	eq((Grill.place(odd, "x", "Garlic", 0)), nil, "one slot left refuses a side")
	truthy(Grill.place(odd, "x", "Lean", 0) ~= nil, "and takes a bite")
end)

-- ---------------------------------------------------------------- sides
-- catches a side needing a flip, or a mushroom done at one side's time
test("sides: garlic done at its DoneAt, burnt if left; mushrooms at theirs; NPCs take them", function()
	local g = Grill.new("Large", CFG)
	local garlic = Grill.place(g, "garlic", "Garlic", 0) :: any
	local mush = Grill.place(g, "mushroom", "Mushroom", 0) :: any
	eq(Grill.isSide(garlic, CFG), true, "garlic is a side")
	eq(Grill.state(garlic, 14.9, CFG), ST.Cooking, "cooking")
	eq(Grill.state(garlic, 15, CFG), ST.Done, "done at 15 s")
	eq(Grill.state(garlic, 35, CFG), ST.Burnt, "burns if left")
	eq(Grill.state(mush, 15, CFG), ST.Cooking, "a mushroom takes its own DoneAt")
	eq(Grill.state(mush, 30, CFG), ST.Done, "done at 30 s")
	local g3 = Grill.new("Large", CFG)
	local x = Grill.place(g3, "garlic", "Garlic", 0) :: any
	local acts = Grill.npcStep(g3, 18.5, rngOf(1), CFG)
	eq(#acts, 1, "one action")
	eq(acts[1].kind, Grill.ACTION.Take, "taken")
	eq(acts[1].id, x.id)
end)

-- ---------------------------------------------------------------- flare-ups
test("flare: only fatty pieces count, starting at the exact fatty second whatever the step spacing", function()
	local lean = Grill.new("Large", CFG)
	Grill.place(lean, "x", "Lean", 0)
	for t = 0, 600, 5 do
		eq(#Grill.step(lean, t, MID), 0, "lean meat never flares")
	end
	local function startAt(dt: number): number
		local g = Grill.new("Large", CFG)
		Grill.place(g, "x", "Belly", 0, 1, { x = 0, z = 0 })
		local t = 0
		while t < 400 do
			for _, e in Grill.step(g, t, MID) do
				if e.kind == E.FlareStart then
					return e.at
				end
			end
			t += dt
		end
		error("no flare")
	end
	near(startAt(0.5), 120, "fine steps: Flare.Every's midpoint")
	near(startAt(7), 120, "coarse steps: the same moment")
	-- fatty seconds pause while no fatty piece is on
	local g = Grill.new("Large", CFG)
	Grill.step(g, 0, MID)
	local p = Grill.place(g, "x", "Belly", 0) :: any
	Grill.take(g, p.id, 50)
	eq(#Grill.step(g, 150, MID), 0, "50 fatty seconds so far")
	Grill.place(g, "x", "Belly", 200)
	local events = Grill.step(g, 300, MID)
	eq(kinds(events), E.FlareStart .. "," .. E.FlareOut, "a flare, already out by this late step")
	near(events[1].at, 270, "70 more fatty seconds after 200")
end)

test("flare: pieces in the spot cook twice as fast; it dies after 10 s; outside pieces are untouched", function()
	local g = Grill.new("Large", CFG)
	local inside = Grill.place(g, "x", "Belly", 0, 1, { x = 0, z = 0 }) :: any
	local near1 = Grill.place(g, "x", "Lean", 0, 1, { x = 0.5, z = 0.5 }) :: any
	local far = Grill.place(g, "x", "Lean", 0, 1, { x = 3, z = 0 }) :: any
	local events = Grill.step(g, 125, MID)
	eq(events[1].kind, E.FlareStart, "started (the burnt pieces post SwapGrate too)")
	local flare = Grill.flare(g, 125) :: any
	near(flare.from, 120, "from")
	near(flare.untilAt, 130, "until")
	near(Grill.seconds(inside, 125), 130, "5 s of flare count 10")
	near(Grill.seconds(near1, 125), 130, "a neighbour in the radius too")
	near(Grill.seconds(far, 125), 125, "outside the radius: normal")
	near(Grill.seconds(inside, 200), 210, "the flare's 10 s counted 20, then normal")
	eq(kinds(Grill.step(g, 131, MID)), E.FlareOut, "it dies down")
	eq(Grill.flare(g, 131), nil, "gone")
	-- taken and laid back out of the spot, the boost goes
	local g3 = Grill.new("Large", CFG)
	local r = Grill.place(g3, "x", "Belly", 0, 1, { x = 0, z = 0 }) :: any
	Grill.step(g3, 120, MID)
	local moved = Grill.adopt(g3, Grill.take(g3, r.id, 122) :: any, 122, 1, { x = 5, z = 0 }) :: any
	near(Grill.seconds(moved, 130), 124 + 8, "moved away: its 124 s kept, then normal pace")
	-- placed into a live flare, a piece takes the boost from landing
	local s = Grill.place(g3, "x", "Lean", 125, 2, { x = 0.2, z = 0 }) :: any
	near(Grill.seconds(s, 127), 4, "2 s doubled from landing")
	near(Grill.seconds(s, 140), 20, "its 5 s under the flare counted 10")
end)

test("flare: water douses it at once", function()
	local g = Grill.new("Large", CFG)
	local p = Grill.place(g, "x", "Belly", 0, 1, { x = 0, z = 0 }) :: any
	eq(Grill.douse(g, 10), false, "nothing to douse")
	Grill.step(g, 120, MID)
	local late = Grill.place(g, "x", "Lean", 122, 2, { x = 0.3, z = 0 }) :: any
	near(Grill.seconds(late, 123), 2, "placed into the flare: doubled from landing")
	eq(Grill.douse(g, 123), true, "doused")
	eq(Grill.flare(g, 123), nil, "out")
	near(Grill.seconds(p, 123), 126, "3 s doubled")
	near(Grill.seconds(p, 133), 136, "then normal")
	near(Grill.seconds(late, 133), 12, "its boost ended too")
	eq(#Grill.step(g, 124, MID), 0, "no FlareOut for a doused flare")
	-- the next flare comes after another Flare.Every of fatty grilling
	local events = Grill.step(g, 243.5, MID)
	eq(kinds(events), E.FlareStart, "the next flare")
	near(events[1].at, 243, "120 fatty seconds after the dousing")
end)

-- ---------------------------------------------------------------- grate dirt
test("grate: burnt pieces add dirt; past the threshold SwapGrate is posted once; a swap clears it", function()
	local g = Grill.new("Large", CFG)
	local a = Grill.place(g, "x", "Lean", 0) :: any
	Grill.place(g, "x", "Lean", 0)
	Grill.place(g, "x", "Lean", 10)
	eq(Grill.dirt(g, 39), 0, "nothing burnt yet")
	eq(Grill.dirt(g, 40), 2, "two burnt")
	near(Grill.grime(g, 40), 2 / 3, "darkening")
	eq(Grill.needsSwap(g, 40), false, "a few, not yet")
	eq(#Grill.step(g, 40, MID), 0, "no event")
	Grill.take(g, a.id, 45)
	eq(Grill.dirt(g, 45), 2, "a taken burnt piece still counts")
	eq(Grill.dirt(g, 50), 3, "the third burns")
	eq(Grill.needsSwap(g, 50), true, "needs a swap")
	eq(kinds(Grill.step(g, 50, MID)), E.SwapGrate, "SwapGrate posted")
	eq(#Grill.step(g, 51, MID), 0, "only once")
	Grill.swapGrate(g, 60)
	eq(Grill.dirt(g, 60), 0, "a clean grate")
	eq(Grill.needsSwap(g, 60), false, "no swap due")
	eq(Grill.dirt(g, 100), 0, "the burnt pieces still on it don't count again")
	Grill.place(g, "x", "Lean", 60)
	eq(Grill.dirt(g, 100), 1, "a new burn counts")
	eq(#Grill.step(g, 100, MID), 0, "below the threshold again")
end)

test("grate: a dirty grate raises SwapGrate again each RetryAfter until it is swapped, never after", function()
	local retry = CFG.Dirt.RetryAfter
	local g = Grill.new("Large", CFG)
	for _ = 1, CFG.Dirt.SwapAt do
		Grill.place(g, "x", "Lean", 0)
	end
	eq(Grill.needsSwap(g, 40), true, "dirty at 40")
	eq(kinds(Grill.step(g, 40, MID)), E.SwapGrate, "raised")
	eq(#Grill.step(g, 40 + retry - 1, MID), 0, "not again before the interval")
	eq(kinds(Grill.step(g, 40 + retry, MID)), E.SwapGrate, "raised again once the interval has passed (the job dropped)")
	eq(#Grill.step(g, 40 + retry + 1, MID), 0, "and not again at once")
	Grill.swapGrate(g, 40 + retry + 2)
	for _, t in { 40 + 2 * retry, 40 + 3 * retry, 40 + 10 * retry } do
		eq(#Grill.step(g, t, MID), 0, "never after the swap, at " .. t)
	end
end)

-- ---------------------------------------------------------------- the last actor and CHEF
-- catches CHEF credit going to anyone but the last placer, a cutter, or a side
test("chef: the last placer owns the piece; a re-place counts for the one who moved it; sides don't count", function()
	local A, B, NPC = 101, 202, "Party3.Guest1"
	local g = Grill.new("Large", CFG)
	local plated = {}
	-- A places and takes it done: A grilled one
	local p1 = Grill.place(g, "x", "Lean", 0, A) :: any
	table.insert(plated, Grill.take(g, p1.id, 21))
	-- A places and walks away; B moves it back on and takes it done: B's
	local p2 = Grill.place(g, "x", "Lean", 0, A) :: any
	local m2 = Grill.adopt(g, Grill.take(g, p2.id, 10) :: any, 10, B) :: any
	table.insert(plated, Grill.take(g, m2.id, 21))
	-- A places, B moves it, then B leaves it to burn: against B
	local p3 = Grill.place(g, "x", "Lean", 0, A) :: any
	local m3 = Grill.adopt(g, Grill.take(g, p3.id, 10) :: any, 10, B) :: any
	table.insert(plated, Grill.take(g, m3.id, 45))
	-- A places, it burns: against A
	local p4 = Grill.place(g, "x", "Lean", 0, A) :: any
	table.insert(plated, Grill.take(g, p4.id, 45))
	-- a cut doesn't change the actor
	local p5 = Grill.placeStrip(g, "x", "Lean", 0, NPC) :: any
	Grill.cut(g, p5.id, 0.5, 1, A)
	eq(p5.actor, NPC, "the cutter is not the chef")
	eq(p5.cutBy, A, "but is recorded")
	-- a side does not count; nobody (0) is skipped
	local side = Grill.place(g, "garlic", "Garlic", 0, A) :: any
	table.insert(plated, Grill.take(g, side.id, 20))
	local nobody = Grill.place(g, "x", "Lean", 0, 0) :: any
	eq(nobody.actor, nil, "0 is nobody")
	table.insert(plated, Grill.take(g, nobody.id, 21))
	for _, p in g.pieces do
		table.insert(plated, p)
	end
	local tally = Grill.chefTally(plated, 21, CFG)
	eq(tally[A].grilled, 1, "A grilled one")
	eq(tally[A].burnt, 1, "A burnt one")
	eq(tally[B].grilled, 1, "B's rescue")
	eq(tally[B].burnt, 1, "B's neglect")
	eq(tally[NPC].grilled, 2, "the NPC's strip, both halves done at 21")
	eq(tally[0], nil, "nobody has no entry")
	eq(Grill.chefEarns(tally[A], 1), false, "a burn loses CHEF")
	eq(Grill.chefEarns(tally[NPC], 2), true, "2 grilled, none burnt")
	eq(Grill.chefEarns(tally[NPC], 3), false, "fewer than the minimum")
	eq(Grill.chefEarns(nil, 1), false, "no entry")
	-- adopt keeps the actor unless given one
	local g2 = Grill.new("Large", CFG)
	local moved = Grill.adopt(g2, plated[1], 100) :: any
	eq(moved.actor, A, "adopted keeps the chef")
	local moved2 = Grill.adopt(g2, plated[2], 100, NPC) :: any
	eq(moved2.actor, NPC, "or takes the adopter's")
end)

-- ---------------------------------------------------------------- the look and the sizzle
-- catches a look that needs a flip (the Flipped look) or faces that disagree on a piece cooking through as one
test("look: raw, browning at the edges, golden at done, burnt with a wisp; top and edge alike", function()
	local g = Grill.new("Large", CFG)
	local p = Grill.place(g, "x", "Lean", 0) :: any
	local function look(t)
		return Grill.look(p, t, CFG)
	end
	eq(rawget(L, "Flipped"), nil, "no flipped look")
	eq(look(0).look, L.Raw, "raw at landing")
	eq(look(0).top, S.Raw, "a raw pink top")
	eq(look(8).look, L.Edges, "browning shows at the edges")
	eq(look(8).edge, S.Browning, "the edge's stage")
	near(look(5).sizzle, CFG.SizzleRaw + (1 - CFG.SizzleRaw) * 0.25, "sizzle rising")
	eq(look(20).look, L.Golden, "golden at done")
	near(look(20).sizzle, CFG.SizzleDone, "softens when done")
	eq(look(20).wisp, false, "no smoke wisp yet")
	eq(look(40).look, L.Burnt, "burnt")
	eq(look(40).wisp, true, "with a smoke wisp")
	near(look(40).sizzle, CFG.SizzleBurnt, "quieter once burnt")
	for _, t in { 0, 8, 21, 40, 60 } do
		truthy(table.find(Grill.STAGES, look(t).top) ~= nil, "top stage is a FoodTone stage")
		eq(look(t).top, look(t).edge, "top and edge agree")
		near(look(t).topFraction, look(t).edgeFraction, "and their fractions")
	end
end)

-- ---------------------------------------------------------------- replication
test("encode and decode: strip, cut index, length, actor (number or NPC key), boost; the grill's flare and grime", function()
	local g = Grill.new("Large", CFG)
	local p = Grill.placeStrip(g, "belly", "Belly", 0, "Party1.Guest2", { x = 0, z = 0 }) :: any
	local b = Grill.cut(g, p.id, 0.5, 1, 77) :: any
	Grill.step(g, 125, MID)
	for _, piece in { p, b } do
		local attrs = Grill.encode(piece)
		for k, v in attrs do
			local t = type(v)
			truthy(t == "number" or t == "string" or t == "boolean", "attribute " .. k .. " is a plain value")
		end
		local q = Grill.decode(attrs) :: any
		eq(q.strip, piece.strip, "strip")
		eq(q.cutIndex, piece.cutIndex, "cut index")
		near(q.len, piece.len, "length")
		near(q.slots, piece.slots, "slots")
		eq(q.actor, "Party1.Guest2", "the NPC key")
		eq(q.cutBy, 77, "the cutter's UserId")
		truthy(q.boost ~= nil, "the boost")
		for _, at in { 121, 125, 129, 200 } do
			near(Grill.seconds(q, at), Grill.seconds(piece, at), "seconds across the flare")
		end
	end
	local plain = Grill.decode(Grill.encode(Grill.place(g, "x", "Lean", 0) :: any)) :: any
	eq(plain.actor, nil, "nobody decodes as nil")
	eq(plain.boost, nil, "no boost")
	-- a Part with only the core attributes decodes as a whole piece
	local old = Grill.decode({ PieceId = 3, Cut = "x", Class = "Lean", CookSince = 5, CookSecs = 0 }) :: any
	eq(old.strip, 0, "a whole piece")
	eq(old.len, 1, "full length")
	-- the grill Part: flare and grime
	local view = Grill.decodeGrill(Grill.encodeGrill(g, 125))
	truthy(view.flare ~= nil, "the flare")
	near((view.flare :: any).from, 120, "from")
	near((view.flare :: any).pos.x, 0, "its spot")
	near((view.flare :: any).radius, CFG.Flare.Radius, "its radius")
	eq(view.needsSwap, true, "its pieces burnt long ago")
	local quiet = Grill.decodeGrill(Grill.encodeGrill(g, 135))
	eq(quiet.flare, nil, "out after Lasts")
	local names = {}
	for _, n in Grill.GRILL_ATTR do
		names[n] = true
	end
	for k in Grill.encodeGrill(g, 0) do
		truthy(names[k], "grill attribute " .. k .. " is in GRILL_ATTR")
	end
end)

-- ---------------------------------------------------------------- NPC diners and strips
test("npcStep: a diner cuts a cooked strip in halves, then takes 4 bites", function()
	local g = Grill.new("Large", CFG)
	Grill.placeStrip(g, "belly", "Lean", 0, "npc")
	local rng = rngOf(3)
	local taken, cuts = {}, 0
	local t = 0
	while t < 120 and #taken < 4 do
		for _, a in Grill.npcStep(g, t, rng, CFG) do
			truthy(a.kind ~= "flip", "no flip action")
			if a.kind == Grill.ACTION.Cut then
				eq(a.at, CFG.Strip.NpcCutAt, "at the NPC's cut")
				truthy(Grill.cut(g, a.id, a.at :: number, t, "npc") ~= nil, "cut applies")
				cuts += 1
			elseif a.kind == Grill.ACTION.Take then
				local p = Grill.take(g, a.id, t) :: any
				eq(Grill.needsCut(p, CFG), false, "only bites are taken")
				table.insert(taken, p)
			end
		end
		t += 0.25
	end
	eq(cuts, 3, "3 cuts")
	eq(#taken, 4, "4 bites")
	for _, p in taken do
		eq(Grill.state(p, 0, CFG), ST.Done, "taken done")
	end
end)

test("adopt: a strip's piece keeps its length and slots under a new strip id", function()
	local from = Grill.new("Large", CFG)
	local s = Grill.placeStrip(from, "belly", "Lean", 0, 5) :: any
	Grill.cut(from, s.id, 0.5, 1)
	local piece = Grill.take(from, s.id, 10) :: any
	local to = Grill.new("Small", CFG)
	Grill.placeStrip(to, "belly", "Lean", 0)
	eq((Grill.adopt(to, piece, 10)), nil, "no room for its 2 slots")
	Grill.take(to, to.pieces[1].id, 10)
	local a = Grill.adopt(to, piece, 10) :: any
	near(a.len, 0.5, "length kept")
	near(a.slots, 2, "slots kept")
	truthy(a.strip ~= 0, "still a strip's piece")
	eq(Grill.needsCut(a, CFG), true, "still one an NPC cuts")
	near(Grill.seconds(a, 15), 15, "its seconds go on")
end)

-- ---------------------------------------------------------------- the real Kit
test("Kit.Food.Grill: item 43's times and v2's values satisfy the modules", function()
	local K = Kit.Food.Grill
	local kindSet = {}
	for _, k in Grill.KIND do
		kindSet[k] = true
	end
	for cls, c in K.Classes do
		truthy(kindSet[c.Kind], cls .. ": Kind is one of Grill.KIND")
		truthy(type(c.Fatty) == "boolean", cls .. ": Fatty")
		eq(c.Flip, nil, cls .. ": no Flip key")
	end
	for _, cls in { "Thin", "Thick" } do
		local t = Grill.times(cls, K)
		truthy(t.done >= 30 and t.done <= 50, cls .. ": about 20 s a side, both sides' time")
		truthy(t.burnt - t.done >= 15 and t.burnt - t.done <= 25, cls .. ": about 20 s more to burnt")
		eq(K.Classes[cls].Kind, Grill.KIND.Meat, cls .. " is meat")
	end
	eq(K.Classes.Thick.Fatty, true, "belly and galbi flare up")
	eq(K.Classes.Thin.Fatty, false, "brisket does not")
	-- item 34: done in the time both sides took (the meat's and mushrooms' two faces); kimchi and garlic in one face's
	eq(K.Classes.Thin.DoneAt, K.Classes.Thick.DoneAt, "the meats cook alike")
	eq(K.Classes.Mushroom.DoneAt, 2 * K.Classes.Garlic.DoneAt, "mushrooms take both faces' time, garlic one")
	eq(K.Classes.Kimchi.DoneAt, K.Classes.Garlic.DoneAt, "kimchi as garlic")
	eq(K.Capacity.Large, 4 * K.Strip.Pieces, "a 6-top holds 4 strips (two orders)")
	eq(K.Capacity.Small, 2 * K.Strip.Pieces, "a 2-top holds 2 strips")
	eq(K.Capacity.Trench, K.Capacity.Small, "a trench section holds what a 2-top does")
	for cls, c in K.Classes do
		local twice = cls == "Garlic" or cls == "Mushroom"
		eq(Grill.slotsOf(K, cls), if twice then 2 * Grill.slotsOf(K, "Thin") else Grill.slotsOf(K, "Thin"), cls .. ": garlic and mushroom take twice a bite's slots, the rest a bite's")
	end
	truthy(1 / K.Strip.Pieces <= K.Strip.BiteMax and K.Strip.BiteMax < 0.5, "a quarter is a bite, a half is not")
	truthy(K.SizzleDone < 1 and K.SizzleBurnt < K.SizzleDone, "the sizzle softens at done, more once burnt")
	truthy(K.Flare.Every[1] <= K.Flare.Every[2], "range ordered")
	truthy(type(K.Dirt.RetryAfter) == "number" and K.Dirt.RetryAfter > 0, "a dirty grate's SwapGrate retry")
	-- an evening of fatty grilling on the real values flares about every 2 minutes
	local g = Grill.new("Large", K)
	Grill.place(g, "x", "Thick", 0, 1, { x = 0, z = 0 })
	local rng, flares = rngOf(5), 0
	for t = 0, 1200 do
		for _, e in Grill.step(g, t, rng) do
			if e.kind == E.FlareStart then
				flares += 1
			end
		end
	end
	truthy(flares >= 7 and flares <= 12, "about one flare per 2 min over 20 min, got " .. flares)
end)

test("a player at the grill: NPC diners leave Kit's PlayerRoom slots free, with nobody seated they fill it", function()
	local K = table.clone(Kit.Food.Grill)
	truthy(K.PlayerRoom >= 2, "Garlic and Mushroom take 2, so PlayerRoom is at least 2")
	local strip = K.Strip.Pieces
	local function filled(playerSeated: boolean): number
		local g = Grill.new("Large", K)
		local placed = 0
		while Grill.npcMayAdd(g, strip, playerSeated, K) do
			Grill.placeStrip(g, "x", "Thick", 0)
			placed += 1
		end
		return Grill.used(g) -- free slots left: K.Capacity.Large - used
	end
	local alone = filled(false)
	eq(alone, K.Capacity.Large, "no player: NPCs fill the grate as before")
	local shared = filled(true)
	truthy(K.Capacity.Large - shared >= K.PlayerRoom, "a player seated: at least PlayerRoom slots stay free")
	-- the failure: a last strip that would leave fewer than PlayerRoom free is skipped
	local g = Grill.new("Small", K)
	Grill.placeStrip(g, "x", "Thick", 0)
	eq(Grill.npcMayAdd(g, strip, true, K), false, "a player seated: the second strip would leave no room")
	eq(Grill.npcMayAdd(g, strip, false, K), true, "no player: the second strip goes on")
end)

test("Kit's counts: NPC diners fill a Large grill with strips and clear it; a visit takes at most VisitPieces", function()
	local K = table.clone(Kit.Food.Grill)
	K.NpcDistractChance = 0 -- attentive diners: nothing is missed, so nothing is left to burn
	local g = Grill.new("Large", K)
	local rng = rngOf(7)
	local strips = 2 * (K.Capacity.Large // K.Strip.Pieces) -- two rounds of the grill's strips
	local placed, taken, fullest = 0, 0, 0
	for t = 0, 3000 do
		-- a diner lays a strip whenever one fits (FoodGrill.npcGrill)
		if placed < strips and Grill.fits(g, K.Strip.Pieces) then
			Grill.placeStrip(g, "x", "Thick", t)
			placed += 1
		end
		fullest = math.max(fullest, Grill.used(g))
		for _, a in Grill.npcStep(g, t, rng, K) do
			if a.kind == Grill.ACTION.Cut then
				Grill.cut(g, a.id, a.at or K.Strip.NpcCutAt, t)
			elseif a.kind == Grill.ACTION.Take then
				Grill.take(g, a.id, t)
				taken += 1
			end
		end
	end
	eq(placed, strips, "every strip went on")
	eq(fullest, K.Capacity.Large, "the grill filled")
	eq(taken, strips * K.Strip.Pieces, "every bite was taken")
	eq(#g.pieces, 0, "the grill cleared")
	-- a tableside visit on a full grill of done bites takes VisitPieces and no more
	local full = Grill.new("Large", K)
	for _ = 1, K.Capacity.Large do
		Grill.place(full, "x", "Thick", 0)
	end
	local acts = Grill.visitStep(full, Grill.times("Thick", K).done + 1, K) -- done, none yet burnt
	local takes = 0
	for _, a in acts do
		if a.kind == Grill.ACTION.Take then
			takes += 1
		end
	end
	eq(takes, K.VisitPieces, "a visit takes VisitPieces")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
