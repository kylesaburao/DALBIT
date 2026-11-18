--!strict
-- Offline tests for the staff's laser force reader (studio/club/client/Show/Laser/LaserForce.luau, brief 51 items 39,
-- 53 and 82): the snap to the next downbeat (a press on a downbeat starts on it), the hold for the passed bars, expiry,
-- LASER SWEEP as a venue sweep, the newer press winning, and garbage attribute values reading as no press. The clock,
-- downbeats and bars are the tests' own (one beat a second from server time 100, a downbeat every 4 beats), so the
-- expectations don't move when a venue is tuned. Run from the repo root:
--     luau studio/club/tests/show/laser_force.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local LaserDraw = require("../../client/Show/Laser/LaserDraw")
local LaserForce = require("../../client/Show/Laser/LaserForce")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local LaserPlanSteps = require("../../client/Show/Laser/LaserPlanSteps")
local ClubLightsNames = require("../../client/ClubLightsNames")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok: boolean, err: unknown = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual: unknown, expected: unknown, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local L, SHAPE, WHY = LaserNames.Level, LaserNames.Shape, LaserForce.Why
local SWEEP, BLACKOUT = ClubLightsNames.Kind.Sweep, ClubLightsNames.Kind.Blackout
local START = 100 -- the server time of beat 0
local BAR = 4 -- beats in a bar
local DOWNBEATS = { 0, 4, 8, 12, 16, 20, 24, 28 }
local SECTION_BARS = 2 -- every section's shape length here
local SWEEP_BARS = 3

local function beatAt(t: number): number?
	return t - START
end
local function bars(_level: LaserNames.Level, shape: LaserNames.Shape?, _atBeat: number): number?
	return if shape == SHAPE.Sweep then SWEEP_BARS else SECTION_BARS
end
-- an input with no press, now at beat `now`; fields set by each test
local function input(now: number): LaserForce.Input
	return {
		level = nil,
		pressedAt = nil,
		kind = nil,
		at = nil,
		nowBeat = now,
		beatAt = beatAt,
		downbeats = DOWNBEATS,
		beatsPerBar = BAR,
		bars = bars,
	}
end

test("no press: no force", function()
	local force, why = LaserForce.read(input(5))
	eq(force, nil, "no force")
	eq(why, WHY.None, "why")
end)

test("a press snaps to the next downbeat and holds for the section's bars", function()
	-- catches a force that starts at the press, or holds for beats instead of bars
	local i = input(5)
	i.level, i.pressedAt = L.Group, START + 5.5
	local force = LaserForce.read(i)
	assert(force ~= nil, "a force")
	eq(force.level, L.Group, "level")
	eq(force.shape, nil, "the engine picks the shape")
	eq(force.atBeat, 8, "the next downbeat")
	eq(force.untilBeat, 8 + SECTION_BARS * BAR, "two bars on")
end)

test("a press exactly on a downbeat starts on that downbeat", function()
	-- catches a strict 'after' that would wait a whole bar
	local i = input(4)
	i.level, i.pressedAt = L.Fan, START + 4
	local force = LaserForce.read(i)
	assert(force ~= nil, "a force")
	eq(force.atBeat, 4, "on the press's downbeat")
end)

test("a force not yet started is returned for the engine to wait on", function()
	local i = input(6)
	i.level, i.pressedAt = L.Venue, START + 6
	local force = LaserForce.read(i)
	assert(force ~= nil, "a force")
	eq(force.atBeat > i.nowBeat, true, "starts later")
end)

test("expiry: over once now reaches its end", function()
	-- catches a force that plays forever, or ends a beat early
	local i = input(15.9)
	i.level, i.pressedAt = L.Fan, START + 5
	eq(LaserForce.read(i) ~= nil, true, "still on just before its end")
	i.nowBeat = 16
	local force, why = LaserForce.read(i)
	eq(force, nil, "over at its end")
	eq(why, WHY.Expired, "why")
end)

test("past the last downbeat the length counts beatsPerBar beats a bar", function()
	local i = input(27)
	i.level, i.pressedAt = L.Fan, START + 26
	local force = LaserForce.read(i)
	assert(force ~= nil, "a force")
	eq(force.atBeat, 28, "the last downbeat")
	eq(force.untilBeat, 28 + SECTION_BARS * BAR, "bars past the end")
end)

test("no downbeat after the press: no force", function()
	local i = input(30)
	i.level, i.pressedAt = L.Fan, START + 29
	local force, why = LaserForce.read(i)
	eq(force, nil, "no force")
	eq(why, WHY.NoDownbeat, "why")
end)

test("LASER SWEEP is a venue sweep, snapped and held for its bars", function()
	-- catches a sweep read at fan level, or with the section's shape
	local i = input(1)
	i.kind, i.at = SWEEP, START + 1
	local force = LaserForce.read(i)
	assert(force ~= nil, "a force")
	eq(force.level, L.Venue, "venue level")
	eq(force.shape, SHAPE.Sweep, "the sweep shape")
	eq(force.atBeat, 4, "next downbeat")
	eq(force.untilBeat, 4 + SWEEP_BARS * BAR, "its bars")
end)

test("another LIGHTS cue is no laser force", function()
	local i = input(1)
	i.kind, i.at = BLACKOUT, START + 1
	eq(LaserForce.read(i), nil, "a blackout forces no laser shape")
end)

test("the newer press wins", function()
	-- catches a reader that always prefers one source
	local i = input(9)
	i.level, i.pressedAt = L.Fan, START + 9
	i.kind, i.at = SWEEP, START + 2
	local force = LaserForce.read(i)
	assert(force ~= nil, "a force")
	eq(force.level, L.Fan, "the later LASERS press")
	i.at = START + 10
	force = LaserForce.read(i)
	assert(force ~= nil, "a force")
	eq(force.shape, SHAPE.Sweep, "the later sweep")
	i.at = START + 9
	force = LaserForce.read(i)
	assert(force ~= nil, "a force")
	eq(force.level, L.Fan, "a tie: the LASERS press")
end)

test("a newer press that is over leaves no force, though the older would still run", function()
	-- catches an older force coming back when the newer one ends
	local i = input(13)
	i.kind, i.at = SWEEP, START + 1 -- runs 4 to 16
	i.level, i.pressedAt = L.Fan, START + 2 -- runs 4 to 12
	local force, why = LaserForce.read(i)
	eq(force, nil, "no force")
	eq(why, WHY.Expired, "why")
end)

test("garbage attribute values read as no press", function()
	-- catches a reader that trusts an attribute's type or value
	local garbage: { { level: unknown, pressedAt: unknown } } = {
		{ level = "Fan", pressedAt = START + 1 }, -- a level must be LaserNames.Level's own value
		{ level = "laser", pressedAt = START + 1 },
		{ level = 3, pressedAt = START + 1 },
		{ level = L.Fan, pressedAt = "101" },
		{ level = L.Fan, pressedAt = 0 / 0 },
		{ level = L.Fan, pressedAt = math.huge },
		{ level = L.Fan, pressedAt = nil },
		{ level = nil, pressedAt = START + 1 },
	}
	for n, g in garbage do
		local i = input(1)
		i.level, i.pressedAt = g.level, g.pressedAt
		eq(LaserForce.read(i), nil, "garbage " .. n)
	end
	-- a garbage LASERS press leaves a good sweep standing
	local i = input(1)
	i.level, i.pressedAt = "nope", START + 3
	i.kind, i.at = SWEEP, START + 1
	local force = LaserForce.read(i)
	eq(force ~= nil and force.shape == SHAPE.Sweep, true, "the sweep stands")
	-- a sweep with a time that isn't a number is none
	i.level, i.at = nil, "soon"
	eq(LaserForce.read(i), nil, "a sweep with a bad At")
end)

test("an unusable clock or length is invalid", function()
	local i = input(1)
	i.level, i.pressedAt = L.Fan, START + 1
	i.beatAt = function(_t: number): number?
		return nil
	end
	local force, why = LaserForce.read(i)
	eq(force, nil, "no clock: no force")
	eq(why, WHY.Invalid, "why")
	for _, n in { 0, 1.5, -2, 0 / 0 } do
		local j = input(1)
		j.level, j.pressedAt = L.Fan, START + 1
		j.bars = function(): number?
			return n
		end
		eq(select(2, LaserForce.read(j)), WHY.Invalid, "bars " .. tostring(n))
	end
end)

test("the LASERS row's levels are the engine's levels, each labelled", function()
	-- catches a request value the engine can't read
	local laser = ClubLightsNames.Laser
	eq(#laser.LEVELS, 3, "three levels")
	for _, level in laser.LEVELS do
		local i = input(1)
		i.level, i.pressedAt = level, START + 1
		local force = LaserForce.read(i)
		eq(force ~= nil and force.level == level, true, "reads " .. level)
		local label = laser.Label[level]
		eq(type(label) == "string" and label == string.upper(label), true, level .. "'s label upper case")
		eq(string.find(label, "\u{00B7}", 1, true), nil, level .. "'s label has no middle dot")
	end
	eq(ClubLightsNames.Attr.LaserLevel ~= ClubLightsNames.Attr.LaserAt, true, "two attributes")
end)

test("a force at any level the engine reads has a layer to draw (catches a level stepOf never fills)", function()
	-- a force naming no shape draws the step's layer at its level (LaserFrame's drawForce), so each level a force may
	-- name, the room's included, is one stepOf fills
	for _, level in LaserNames.Level do
		local i = input(1)
		i.level, i.pressedAt = level, START + 1
		local force = LaserForce.read(i)
		eq(force ~= nil and force.level == level, true, "reads " .. level)
		eq(table.find(LaserPlanSteps.Levels, level) ~= nil, true, level .. " is a level stepOf fills")
	end
end)

test("running: a force's level from its downbeat until its end, nil before, after and with none", function()
	local force: LaserForce.Force = { level = L.Fan, shape = nil, atBeat = 8, untilBeat = 24 }
	assert(LaserForce.running(nil, 10) == nil, "no force")
	assert(LaserForce.running(force, 7.5) == nil, "before its downbeat")
	assert(LaserForce.running(force, 8) == L.Fan, "from its downbeat")
	assert(LaserForce.running(force, 23.9) == L.Fan, "until its end")
	assert(LaserForce.running(force, 24) == nil, "at its end")
end)

test(
	"a force names only a shape the engine draws in full (catches a stub shape forced, which draws nothing)",
	function()
		for name in LaserNames.LevelOf do
			eq(LaserForce.forceable(name), LaserDraw.isReady(name), name .. " forceable")
		end
		eq(LaserForce.forceable(SHAPE.Sweep), true, "the venue sweep's shape")
		eq(LaserForce.forceable("no_such_shape"), false, "an unknown shape")
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
