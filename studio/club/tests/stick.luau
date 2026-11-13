-- Offline tests for the glowsticks' colour choice (the pure module studio/club/client/StickTone.luau; StickColor, the
-- client script, wires it to the sticks, the clock and ClubRig's wash). Run from the repo root:
--     luau studio/club/tests/stick.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The box, the
-- fade and the colours are the tests' own (Kit's shape, not its numbers); points and colours are plain stand-ins, as
-- the module reads only .X .Y .Z and .R .G .B and builds a colour with Color3.new.
local StickTone = require("../client/StickTone")

local function vec(x, y, z)
	return { X = x, Y = y, Z = z }
end
-- the module's own environment gets the Color3 stand-in (a module's globals are its own)
local env = getfenv(StickTone.colour)
env.Color3 = {
	new = function(r, g, b)
		return { R = r, G = g, B = b }
	end,
}
-- a colour stand-in, made by the same constructor the module uses
local function rgb(r: number, g: number, b: number)
	return env.Color3.new(r, g, b)
end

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

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %.9f, got %.9f", what, expected, actual), 2)
	end
end

local function nearColour(c, r: number, g: number, b: number, what: string)
	near(c.R, r, what .. " R")
	near(c.G, g, what .. " G")
	near(c.B, b, what .. " B")
end

-- ---------------------------------------------------------------- the box
local LO, HI = vec(-10, 0, -20), vec(10, 8, 20)

test("inside: the middle is in, far points are out", function()
	eq(StickTone.inside(vec(0, 4, 0), LO, HI), true, "middle")
	eq(StickTone.inside(vec(11, 4, 0), LO, HI), false, "east of it")
	eq(StickTone.inside(vec(0, 9, 0), LO, HI), false, "above it")
	eq(StickTone.inside(vec(0, 4, -21), LO, HI), false, "south of it")
	eq(StickTone.inside(vec(0, -1, 0), LO, HI), false, "below it")
end)

test("inside: the faces and corners count as in, a hair past them does not", function()
	eq(StickTone.inside(vec(-10, 4, 0), LO, HI), true, "min X face")
	eq(StickTone.inside(vec(10, 4, 0), LO, HI), true, "max X face")
	eq(StickTone.inside(vec(0, 0, 0), LO, HI), true, "min Y face")
	eq(StickTone.inside(vec(0, 8, 0), LO, HI), true, "max Y face")
	eq(StickTone.inside(vec(0, 4, 20), LO, HI), true, "max Z face")
	eq(StickTone.inside(vec(-10, 0, -20), LO, HI), true, "min corner")
	eq(StickTone.inside(vec(10, 8, 20), LO, HI), true, "max corner")
	eq(StickTone.inside(vec(10.001, 4, 0), LO, HI), false, "past max X")
	eq(StickTone.inside(vec(-10, -0.001, 0), LO, HI), false, "past min Y")
end)

test("insideAt: a point's three numbers answer as the point does", function()
	eq(StickTone.insideAt(0, 4, 0, LO, HI), true, "middle")
	eq(StickTone.insideAt(10, 8, 20, LO, HI), true, "max corner")
	eq(StickTone.insideAt(10.001, 4, 0, LO, HI), false, "past max X")
end)

-- ---------------------------------------------------------------- the mix
test("step: fading in from 0 inside reaches 1 after the fade, never overshoots", function()
	local fade, dt = 0.6, 0.1
	local mix = 0
	mix = StickTone.step(mix, true, dt, fade, false)
	near(mix, 1 / 6, "after one tick")
	mix = StickTone.step(mix, true, dt, fade, false)
	near(mix, 2 / 6, "after two")
	for _ = 3, 6 do
		mix = StickTone.step(mix, true, dt, fade, false)
	end
	near(mix, 1, "after the fade (six ticks of 0.1 s)")
	mix = StickTone.step(mix, true, dt, fade, false)
	eq(mix, 1, "held at 1")
	eq(StickTone.step(0.9, true, 1, fade, false), 1, "a long frame clamps at 1")
end)

test("step: fading out from 1 outside is the mirror, held at 0", function()
	local fade, dt = 0.6, 0.1
	local mix = 1
	mix = StickTone.step(mix, false, dt, fade, false)
	near(mix, 5 / 6, "after one tick")
	for _ = 2, 6 do
		mix = StickTone.step(mix, false, dt, fade, false)
	end
	near(mix, 0, "after the fade")
	eq(StickTone.step(0, false, dt, fade, false), 0, "held at 0")
	eq(StickTone.step(0.1, false, 1, fade, false), 0, "a long frame clamps at 0")
end)

test("step: half the fade's seconds move the mix half way, from wherever it is", function()
	near(StickTone.step(0, true, 0.3, 0.6, false), 0.5, "in")
	near(StickTone.step(1, false, 0.3, 0.6, false), 0.5, "out")
	near(StickTone.step(0.25, true, 0.3, 0.6, false), 0.75, "in from a quarter")
end)

test("step: reduce motion snaps to the target at once, from any mix", function()
	eq(StickTone.step(0, true, 0.01, 0.6, true), 1, "snaps in")
	eq(StickTone.step(1, false, 0.01, 0.6, true), 0, "snaps out")
	eq(StickTone.step(0.4, true, 0.01, 0.6, true), 1, "snaps in from the middle")
	eq(StickTone.step(0.4, false, 0.01, 0.6, true), 0, "snaps out from the middle")
	near(StickTone.step(0, true, 0.1, 0.6, nil), 1 / 6, "nil calm is not calm")
end)

test("step: a crossing keeps the mix continuous (no pop), turning round mid-fade", function()
	local fade, dt = 0.6, 0.1
	local mix, last, biggest = 0, 0, 0
	-- 0.3 s in (half the fade), 0.6 s back out, then 0.6 s in again: six, then six, then six ticks of 0.1 s
	local legs = { { true, 3 }, { false, 6 }, { true, 6 } }
	local after = {}
	for _, leg in legs do
		for _ = 1, leg[2] do
			mix = StickTone.step(mix, leg[1], dt, fade, false)
			biggest = math.max(biggest, math.abs(mix - last))
			last = mix
		end
		table.insert(after, mix)
	end
	near(biggest, dt / fade, "the biggest change in a tick is dt / fade")
	near(after[1], 0.5, "half in after the first leg")
	near(after[2], 0, "out again after the second (0.5 down to 0 in the first half of it, held)")
	near(after[3], 1, "fully in after the third")
	-- the turn itself starts from where the first leg left it
	near(StickTone.step(after[1], false, dt, fade, false), 0.5 - dt / fade, "turning round at 0.5")
end)

-- ---------------------------------------------------------------- the colour
local BASE, WASH = rgb(0.5, 0.25, 1), rgb(1, 0.5, 0)

test("colour: the stick's own at mix 0, the wash at 1, the average at 0.5", function()
	nearColour(StickTone.colour(BASE, WASH, 0), 0.5, 0.25, 1, "mix 0")
	nearColour(StickTone.colour(BASE, WASH, 1), 1, 0.5, 0, "mix 1")
	nearColour(StickTone.colour(BASE, WASH, 0.5), 0.75, 0.375, 0.5, "mix 0.5")
	nearColour(StickTone.colour(BASE, WASH, 0.25), 0.625, 0.3125, 0.75, "mix 0.25")
end)

test("colour: no wash yet gives the stick's own, at any mix", function()
	eq(StickTone.colour(BASE, nil, 0), BASE, "mix 0")
	eq(StickTone.colour(BASE, nil, 1), BASE, "mix 1")
	eq(StickTone.colour(BASE, nil, 0.5), BASE, "mix 0.5")
end)

test("colour through a crossing: the stick's own to the wash, step by step, with no jump", function()
	local mix, last = 0, StickTone.colour(BASE, WASH, 0)
	for _ = 1, 6 do
		mix = StickTone.step(mix, true, 0.1, 0.6, false)
		local c = StickTone.colour(BASE, WASH, mix)
		-- each tick moves R by (1 - 0.5) / 6 and B by (0 - 1) / 6
		near(c.R - last.R, 0.5 / 6, "R step")
		near(c.B - last.B, -1 / 6, "B step")
		last = c
	end
	nearColour(last, 1, 0.5, 0, "arrives at the wash")
end)

-- ---------------------------------------------------------------- a new stick (a thrown one, or one first seen)
test("birth: a new stick starts at the held rule's settled mix, 1 inside and 0 outside", function()
	local fade, dt = 0.6, 0.1
	eq(StickTone.birth(true), 1, "inside")
	eq(StickTone.birth(false), 0, "outside")
	-- settled: a held stick that stays where it is keeps that mix
	eq(StickTone.step(StickTone.birth(true), true, dt, fade, false), StickTone.birth(true), "settled inside")
	eq(StickTone.step(StickTone.birth(false), false, dt, fade, false), StickTone.birth(false), "settled outside")
	-- a held stick long inside (or long outside) has reached the same mix
	local held = 0
	for _ = 1, 10 do
		held = StickTone.step(held, true, dt, fade, false)
	end
	eq(StickTone.birth(true), held, "a held stick settled inside")
	for _ = 1, 10 do
		held = StickTone.step(held, false, dt, fade, false)
	end
	eq(StickTone.birth(false), held, "a held stick settled outside")
end)

test("birth colour: a thrown stick's first colour is the one a settled held stick shows", function()
	local fade, dt = 0.6, 0.1
	local heldIn = StickTone.colour(BASE, WASH, StickTone.step(1, true, dt, fade, false))
	nearColour(StickTone.colour(BASE, WASH, StickTone.birth(true)), heldIn.R, heldIn.G, heldIn.B, "inside")
	nearColour(StickTone.colour(BASE, WASH, StickTone.birth(true)), 1, 0.5, 0, "inside is the wash")
	nearColour(StickTone.colour(BASE, WASH, StickTone.birth(false)), 0.5, 0.25, 1, "outside is its own")
	eq(StickTone.colour(BASE, nil, StickTone.birth(true)), BASE, "no wash yet: its own, inside")
	eq(StickTone.colour(BASE, nil, StickTone.birth(false)), BASE, "no wash yet: its own, outside")
end)

-- ---------------------------------------------------------------- whose box and wash
test("source: ECLIPSE and nowhere read ClubLife; another venue its own Configuration, once it has arrived", function()
	local LIFE, OWN = "life", "own"
	local function ofOther(id: string): string?
		return if id == "other" then OWN else nil
	end
	eq(StickTone.source(nil, "default", LIFE, ofOther), LIFE, "in no venue")
	eq(StickTone.source("default", "default", LIFE, ofOther), LIFE, "in ECLIPSE")
	eq(StickTone.source("other", "default", LIFE, ofOther), OWN, "in the other venue")
	eq(StickTone.source("late", "default", LIFE, ofOther), LIFE, "its Configuration not there yet")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
