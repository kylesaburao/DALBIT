-- Offline tests for studio/lifts/client/LiftRead.luau, the lift client's reckoning on plain values (a car's door
-- fraction, a ride's counter number, list attributes and the held pulse). Run from the repo root:
--     luau studio/lifts/tests/liftread.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The names and values
-- below are the tests' own.
local LiftRead = require("../client/LiftRead")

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

local function near(actual: number, expected: number, what: string?)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local DOOR = { Open = "dOpen", Opening = "dOpening", Closing = "dClosing" }

test("doorFrac: open, shut and unknown", function()
	near(LiftRead.doorFrac(DOOR.Open, nil, nil, nil, 5, DOOR), 1)
	near(LiftRead.doorFrac("dClosed", 0.5, 1, 2, 5, DOOR), 0)
	near(LiftRead.doorFrac(nil, nil, nil, nil, 5, DOOR), 0)
end)

test("doorFrac: opening from a part-open door, linear", function()
	-- from 0.5 at t0 = 10 over 2 s: a quarter of the way at 10.5 -> 0.5 + 0.5 * 0.25
	near(LiftRead.doorFrac(DOOR.Opening, 0.5, 10, 2, 10.5, DOOR), 0.625)
	near(LiftRead.doorFrac(DOOR.Opening, 0.5, 10, 2, 13, DOOR), 1, "clamped past the end")
	near(LiftRead.doorFrac(DOOR.Opening, 0.5, 10, 2, 9, DOOR), 0.5, "clamped before the start")
end)

test("doorFrac: closing, and the defaults for missing values", function()
	near(LiftRead.doorFrac(DOOR.Closing, 0.8, 0, 4, 1, DOOR), 0.6)
	near(LiftRead.doorFrac(DOOR.Closing, nil, 0, 4, 1, DOOR), 0, "from defaults to 0")
	near(LiftRead.doorFrac(DOOR.Opening, nil, nil, nil, 7, DOOR), 1, "no duration: at once")
	near(LiftRead.doorFrac(DOOR.Opening, 0, nil, 4, 7, DOOR), 0, "no t0: starts now")
end)

test("rideNumber runs and rounds from one floor's number to the other's", function()
	eq(LiftRead.rideNumber(150, 181, 0, 10, 0), 150)
	eq(LiftRead.rideNumber(150, 181, 0, 10, 5), 166) -- 165.5 rounds up
	eq(LiftRead.rideNumber(150, 181, 0, 10, 20), 181)
	eq(LiftRead.rideNumber(181, 0, 0, 10, 5), 91) -- 90.5 rounds up, going down
end)

test("listed finds whole keys only", function()
	eq(LiftRead.listed("150,151,181", "151", ","), true)
	eq(LiftRead.listed("150,151,181", "15", ","), false)
	eq(LiftRead.listed("150,151,181", nil, ","), false)
	eq(LiftRead.listed("G", "G", ","), true)
end)

test("set holds each key", function()
	local s = LiftRead.set("a,b", ",")
	eq(s.a, true)
	eq(s.b, true)
	eq(s.c, nil)
	eq(LiftRead.set("", ",")[""], true, "an empty list is one empty key")
end)

test("pulse: 0 at the start, 1 at half the period, back at the period", function()
	near(LiftRead.pulse(0, 2), 0)
	near(LiftRead.pulse(1, 2), 1)
	near(LiftRead.pulse(0.5, 2), 0.5)
	near(LiftRead.pulse(2, 2), 0)
end)

-- the counter over every bank's floors: Moonlight's (G at the street), a tower's lobby to its sky floor, and two banks
-- below the street numbered from the street's counter (STREET): a stage lift with no stop at it, a goods lift with one
local STREET = 0
local CONFIG = {
	Floors = "G,150,151,181",
	Towers = "STAGE,GOODS,TOWER",
	Ground = STREET,
	Tower_STAGE = "PIT,STAGE",
	Tower_GOODS = "PLANT,DOCK,PLAZA",
	Tower_TOWER = "LOBBY,SKY",
	N_G = STREET,
	N_150 = 150,
	N_151 = 151,
	N_181 = 181,
	N_PIT = STREET - 1,
	N_STAGE = STREET + 1,
	N_PLANT = STREET - 2,
	N_DOCK = STREET - 1,
	N_PLAZA = STREET,
	N_LOBBY = STREET,
	N_SKY = 200,
}
local FIGURE = { PIT = "B1", STAGE = "S", PLANT = "B2", DOCK = "B1", PLAZA = "L", LOBBY = "L", SKY = "200" }
local NAMES: LiftRead.FloorNames =
	{ Floors = "Floors", Towers = "Towers", Ground = "Ground", Number = "N_", Tower = "Tower_", Separator = "," }
local TABLES = LiftRead.floorTables(function(name: string): any
	return CONFIG[name]
end, NAMES)
local STEPS = 1000 -- samples over a ride

-- the texts a ride from floor a to b shows, sampled every 1/STEPS of it, each change once, in order
local function shownTexts(a: string, b: string): { string }
	local out = {}
	for i = 0, STEPS do
		local n, key = LiftRead.counter(TABLES, a, b, 0, 1, i / STEPS)
		assert(n ~= nil, "a known ride has a number")
		local text = if key ~= nil then (if FIGURE[key] ~= nil then FIGURE[key] else key) else tostring(n)
		if out[#out] ~= text then
			table.insert(out, text)
		end
	end
	return out
end

test("rideNumber never gives -0", function()
	for i = 0, STEPS do
		local n = LiftRead.rideNumber(STREET + 1, STREET - 1, 0, 1, i / STEPS)
		eq(1 / n ~= -math.huge, true, "-0 at " .. i .. "/" .. STEPS)
		n = LiftRead.rideNumber(STREET - 1, STREET + 1, 0, 1, i / STEPS)
		eq(1 / n ~= -math.huge, true, "-0 rising at " .. i .. "/" .. STEPS)
	end
end)

test("counter: STAGE to PIT shows S then B1, never the street's number", function()
	eq(table.concat(shownTexts("STAGE", "PIT"), ","), "S,B1")
end)

test("counter: PIT to STAGE shows B1 then S", function()
	eq(table.concat(shownTexts("PIT", "STAGE"), ","), "B1,S")
end)

test("counter: PLAZA to PLANT shows each stop it passes, L, B1, B2", function()
	eq(table.concat(shownTexts("PLAZA", "PLANT"), ","), "L,B1,B2")
end)

test("counter: a tower's lobby to its sky floor counts the numbers between", function()
	local texts = shownTexts("LOBBY", "SKY")
	eq(#texts, CONFIG.N_SKY - CONFIG.N_LOBBY + 1, "every number once")
	eq(texts[1], "L", "the lobby")
	eq(texts[2], tostring(CONFIG.N_LOBBY + 1), "the first number above it")
	eq(texts[#texts - 1], tostring(CONFIG.N_SKY - 1), "the last number below the sky floor")
	eq(texts[#texts], "200", "the sky floor")
end)

test("counter: Moonlight's G to 181 counts 1 to 180 bare, and back", function()
	local up = shownTexts("G", "181")
	eq(#up, CONFIG.N_181 - CONFIG.N_G + 1, "every number once")
	eq(up[1], "G", "the street")
	eq(up[2], tostring(CONFIG.N_G + 1), "the first number above it")
	eq(up[#up], "181", "the sky garden")
	local down = shownTexts("181", "G")
	eq(down[#down - 1], tostring(CONFIG.N_G + 1), "down: the last number above the street")
	eq(down[#down], "G", "down: the street")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("liftread: " .. #failed .. " failed")
end
