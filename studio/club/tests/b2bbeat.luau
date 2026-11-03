--!strict
-- Offline tests for B2B's beat-domain siblings (studio/club/B2B.luau: phraseGrid, handoversOn, swapOn,
-- trackHandoversOn), the B2B schedule on the show's phrase starts (ClubBeat.phrases) instead of the drops: the opening
-- phrase left out, every HandoverPhrases-th boundary, none with under a phrase of the track left, the swap after the
-- mix, and the same answers as the drop path on an even grid. Run from the repo root:
--     luau studio/club/tests/b2bbeat.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The cfg is the tests'
-- own (Kit.ClubLife.B2B's shape, not its numbers), so the expectations don't move when Kit is tuned.
local B2B = require("../B2B")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ...unknown)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local EPS = 1e-6 -- float tolerance for times built by repeated addition

local function near(a: number?, b: number, what: string)
	if a == nil or math.abs(a - b) > EPS then
		error(string.format("%s: expected %.4f, got %s", what, b, tostring(a)), 2)
	end
end

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function list(actual: { number }, expected: { number }, what: string)
	eq(#actual, #expected, what .. " count")
	for i, v in expected do
		near(actual[i], v, what .. " [" .. i .. "]")
	end
end

local CFG = { PhraseBeats = 32, HandoverPhrases = 2, TempoRange = { 100, 200 }, NominalBpm = 120 }
local PHRASE = B2B.phrase(CFG.NominalBpm, CFG) -- a phrase at the cfg's NominalBpm
local MIX = 2 -- the tests' mixPhrases

-- phrase starts every `phrase` seconds from `zero` up to `last`
local function grid(zero: number, phrase: number, last: number): { number }
	local out = {}
	local t = zero
	while t <= last + EPS do
		table.insert(out, t)
		t += phrase
	end
	return out
end

test("the grid leaves the opening phrase out and keeps the starts inside the track", function()
	local b, phrase = B2B.phraseGrid(100, grid(0.5, PHRASE, 120), CFG)
	near(phrase, PHRASE, "phrase")
	list(b, { 16.5, 32.5, 48.5, 64.5, 80.5, 96.5 }, "boundaries")
end)

test("the grid sorts its starts and takes the median spacing for the phrase", function()
	local b, phrase = B2B.phraseGrid(70, { 48, 0, 32, 16, 64, 66 }, CFG)
	near(phrase, PHRASE, "median phrase")
	list(b, { 16, 32, 48, 64, 66 }, "boundaries")
end)

test("fewer than two starts: the phrase is NominalBpm's", function()
	local b, phrase = B2B.phraseGrid(100, { 20 }, CFG)
	near(phrase, B2B.phrase(CFG.NominalBpm, CFG), "phrase")
	list(b, { 20 }, "boundaries")
	local none, p2 = B2B.phraseGrid(100, {}, CFG)
	near(p2, PHRASE, "empty phrase")
	list(none, {}, "no boundaries")
end)

test("handovers fall on every second phrase, none with under a phrase left", function()
	-- boundaries 16, 32, 48, 64, 80, 96 in a 104 s track: every second is 32, 64, 96; 96 has 8 s left, skipped
	local h, phrase = B2B.handoversOn(104, grid(0, PHRASE, 112), CFG)
	near(phrase, PHRASE, "phrase")
	list(h, { 32, 64 }, "handovers")
	-- with a whole phrase left after 96 it stays
	list((B2B.handoversOn(112, grid(0, PHRASE, 112), CFG)), { 32, 64, 96 }, "a phrase left")
end)

test("the swap is the first boundary at or after the mix's end", function()
	local swap, mixEnd = B2B.swapOn(200, grid(0.5, PHRASE, 200), CFG, MIX)
	near(mixEnd, MIX * PHRASE, "mix end")
	near(swap, 32.5, "swap")
	local exact = B2B.swapOn(200, grid(0, PHRASE, 200), CFG, MIX)
	near(exact, 32, "a boundary at the mix's end")
end)

test("a track that ends before the mix does has no swap", function()
	local swap, mixEnd = B2B.swapOn(20, grid(0, PHRASE, 20), CFG, MIX)
	eq(swap, nil, "swap")
	near(mixEnd, MIX * PHRASE, "mix end")
end)

test("a track's handovers: the swap, then the handovers after it", function()
	list(B2B.trackHandoversOn(200, grid(0, PHRASE, 208), CFG, MIX), { 32, 64, 96, 128, 160 }, "even grid")
	list(B2B.trackHandoversOn(200, grid(0.5, PHRASE, 208), CFG, MIX), { 32.5, 64.5, 96.5, 128.5, 160.5 }, "offset")
end)

test("on an even grid from the start the beat path matches the drop path", function()
	local beat = PHRASE / CFG.PhraseBeats -- seconds a beat at the cfg's NominalBpm
	for _, length in { 50, 104, 200, 333 } do
		local starts = grid(0, PHRASE, length + PHRASE)
		list((B2B.handoversOn(length, starts, CFG)), (B2B.handovers(length, nil, beat, CFG)), "handovers " .. length)
		local s1, m1 = B2B.swapOn(length, starts, CFG, MIX)
		local s2, m2 = B2B.swapAt(length, nil, beat, CFG, MIX)
		eq(s1 ~= nil, s2 ~= nil, "swap found " .. length)
		if s1 ~= nil and s2 ~= nil then
			near(s1, s2, "swap " .. length)
		end
		near(m1, m2, "mix end " .. length)
		list(
			B2B.trackHandoversOn(length, starts, CFG, MIX),
			B2B.trackHandovers(length, nil, beat, CFG, MIX),
			"track handovers " .. length
		)
	end
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("b2bbeat: " .. #failed .. " failed")
end
