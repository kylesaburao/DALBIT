--!strict
-- Offline tests for the STAFF panel's pending rule (the pure module studio/sky/client/PendingRules.luau): what ends a
-- press's pending state and what leaves it, with the rows' own pending decisions (LightsRow.target and read, which
-- Configuration a LIGHTS or LASERS press waits on; PanelLayout.skipPends, when SKIP pulses). Each test's name says the state it holds and its comment the failure it
-- catches. The slots and states are the tests' own; no tuning value is read here.
-- Run from the repo root:
--     luau studio/sky/tests/pendingrules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local PendingRules = require("../client/PendingRules")
local LightsRow = require("../client/LightsRow")
local PanelLayout = require("../client/PanelLayout")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ...any)
	local ok, err = pcall(fn)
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

-- a control under test: its state's token, how many looks it drew and how many were stopped
type Control = { state: string, draws: number, stops: number, read: () -> string, draw: () -> () -> () }

local function control(state: string): Control
	local c: Control
	c = {
		state = state,
		draws = 0,
		stops = 0,
		read = function(): string
			return c.state
		end,
		draw = function(): () -> ()
			c.draws += 1
			return function()
				c.stops += 1
			end
		end,
	}
	return c
end

local SLOT_A, SLOT_B = "slot-a", "slot-b"

-- catches: a press that never draws, or a sweep that ends an entry still waiting (the pulse dying on the press's own
-- refresh, which every section runs straight after its ask)
test("an unchanged refresh leaves a press pending", function()
	local book, c = PendingRules.new(), control("one")
	PendingRules.press(book, SLOT_A, c.read, c.draw)
	eq(c.draws, 1, "the press draws once")
	PendingRules.sweep(book)
	PendingRules.sweep(book)
	eq(c.stops, 0, "still pending")
end)

-- catches: a pulse that runs on after the answer came back, or stops twice when the next refresh comes
test("a state change ends it, once", function()
	local book, c = PendingRules.new(), control("one")
	PendingRules.press(book, SLOT_A, c.read, c.draw)
	c.state = "two"
	PendingRules.sweep(book)
	eq(c.stops, 1, "ended by the change")
	PendingRules.sweep(book)
	eq(c.stops, 1, "ended once")
end)

-- catches: two outlines on one row, or the old look's stop running after the new draw and painting over it
test("a new press on a slot stops the old one before it draws", function()
	local book = PendingRules.new()
	local old, new = control("one"), control("one")
	PendingRules.press(book, SLOT_A, old.read, old.draw)
	local stopsAtDraw = -1
	PendingRules.press(book, SLOT_A, new.read, function()
		stopsAtDraw = old.stops
		return new.draw()
	end)
	eq(stopsAtDraw, 1, "the old look stopped before the new one drew")
	eq(new.draws, 1, "the new one drew")
	old.state = "two"
	PendingRules.sweep(book)
	eq(old.stops, 1, "the old one is out of the book")
	eq(new.stops, 0, "the new one still waits on its own state")
end)

-- catches: the replaced press's time limit cutting the new press short
test("a replaced press's late finish does nothing", function()
	local book = PendingRules.new()
	local old, new = control("one"), control("one")
	local first = PendingRules.press(book, SLOT_A, old.read, old.draw)
	local second = PendingRules.press(book, SLOT_A, new.read, new.draw)
	PendingRules.finish(book, SLOT_A, first)
	eq(new.stops, 0, "the new press stands")
	eq(old.stops, 1, "the old look isn't stopped again")
	PendingRules.finish(book, SLOT_A, second)
	eq(new.stops, 1, "its own time limit ends it")
	PendingRules.finish(book, SLOT_A, second)
	eq(new.stops, 1, "a finish after the end does nothing")
end)

-- catches: a press, change or finish on one row ending another row's outline
test("other slots are untouched", function()
	local book = PendingRules.new()
	local a, b = control("one"), control("one")
	local entryA = PendingRules.press(book, SLOT_A, a.read, a.draw)
	PendingRules.press(book, SLOT_B, b.read, b.draw)
	a.state = "two"
	PendingRules.sweep(book)
	eq(a.stops, 1, "the changed slot ended")
	eq(b.stops, 0, "the other stands")
	PendingRules.finish(book, SLOT_B, entryA)
	eq(b.stops, 0, "another slot's entry can't finish it")
	local again = control("one")
	PendingRules.press(book, SLOT_A, again.read, again.draw)
	eq(b.stops, 0, "a new press elsewhere leaves it")
end)

-- catches: an outline left running on a panel that's gone
test("clear ends every entry", function()
	local book = PendingRules.new()
	local a, b = control("one"), control("one")
	PendingRules.press(book, SLOT_A, a.read, a.draw)
	PendingRules.press(book, SLOT_B, b.read, b.draw)
	PendingRules.clear(book)
	eq(a.stops, 1, "the first")
	eq(b.stops, 1, "the second")
	PendingRules.sweep(book)
	eq(a.stops, 1, "gone from the book")
end)

-- catches: a nil dropped from the values, so a value arriving or moving between positions reads as no change
test("a token tells apart nil, position and value", function()
	local token = PendingRules.token
	eq(token(nil, "a") ~= token("a", nil), true, "nil's position counts")
	eq(token("a") ~= token("a", nil), true, "a trailing nil counts")
	eq(token(true) ~= token(false), true, "the value counts")
	eq(token("a", "b") ~= token("b", "a"), true, "the order counts")
	eq(token("ab", "c") ~= token("a", "bc"), true, "the separator keeps values apart")
	eq(token(1.5, nil), token(1.5, nil), "equal values give equal tokens")
end)

-- two venues' Configurations, as attribute tables by name, and the venues' Configuration names by id
local CLUB_LIFE, STADIUM_LIFE, STADIUM, AT = "club-life", "stadium-life", "stadium", "at"
local CONFIG_OF: { [string]: string } = { [STADIUM] = STADIUM_LIFE }

local function configFor(id: string): string?
	return CONFIG_OF[id]
end

-- catches: a LIGHTS press's wait reading every venue's Configuration, so another venue's cue ends its pulse early
test("a LIGHTS wait ends on its own venue's change only", function()
	local lives: { [string]: { [string]: unknown } } = { [CLUB_LIFE] = { [AT] = 1 }, [STADIUM_LIFE] = { [AT] = 2 } }
	local function get(config: string, attr: string): unknown
		local life = lives[config]
		return if life ~= nil then life[attr] else nil
	end
	local target = LightsRow.target(STADIUM, CLUB_LIFE, configFor)
	eq(target, STADIUM_LIFE, "a press in the stadium waits on the stadium's Configuration")
	local read = LightsRow.read(target :: string, AT, get, PendingRules.token)
	local book, c = PendingRules.new(), control("")
	PendingRules.press(book, SLOT_A, read, c.draw)
	lives[CLUB_LIFE][AT] = 3
	PendingRules.sweep(book)
	eq(c.stops, 0, "another venue's change leaves it pending")
	lives[STADIUM_LIFE][AT] = 4
	PendingRules.sweep(book)
	eq(c.stops, 1, "its own venue's change ends it")
end)

-- catches: a press outside every venue waiting on no Configuration, or one in a venue Kit doesn't hold waiting on
-- one the server never writes
test("a LIGHTS press outside every venue waits on ClubLife, an unknown venue on none", function()
	eq(LightsRow.target(nil, CLUB_LIFE, configFor), CLUB_LIFE, "no venue is ClubLife")
	eq(LightsRow.target("nowhere", CLUB_LIFE, configFor), nil, "an id with no Configuration")
end)

-- catches: a LASERS press ending on a LIGHTS cue (its own row's LaserAt is what it waits on), on another venue's press,
-- or never ending when the same level is pressed again (the server stamps a new time each press)
test("a LASERS wait ends on its own venue's laser press only", function()
	local LASER_AT, LEVEL = "laser-at", "level"
	local lives: { [string]: { [string]: unknown } } = {
		[CLUB_LIFE] = { [AT] = 1, [LASER_AT] = 1, [LEVEL] = "fan" },
		[STADIUM_LIFE] = { [AT] = 2, [LASER_AT] = 2, [LEVEL] = "fan" },
	}
	local function get(config: string, attr: string): unknown
		local life = lives[config]
		return if life ~= nil then life[attr] else nil
	end
	local target = LightsRow.target(nil, CLUB_LIFE, configFor) :: string
	local read = LightsRow.read(target, LASER_AT, get, PendingRules.token)
	local book, c = PendingRules.new(), control("")
	PendingRules.press(book, SLOT_A, read, c.draw)
	lives[CLUB_LIFE][AT] = 5
	lives[STADIUM_LIFE][LASER_AT] = 5
	PendingRules.sweep(book)
	eq(c.stops, 0, "a LIGHTS cue and another venue's press leave it pending")
	lives[CLUB_LIFE][LASER_AT] = 6 -- the same level again: only the time moves
	PendingRules.sweep(book)
	eq(c.stops, 1, "its own venue's new press time ends it")
end)

-- catches: SKIP pulsing on a one-track list, where the server starts the same track and nothing comes back, or not
-- pulsing where something does
test("SKIP pulses only where something comes back", function()
	local ONE, TWO = "one", "two"
	eq(PanelLayout.skipPends({ ONE }, ONE, false), false, "one track playing")
	eq(PanelLayout.skipPends({ ONE, TWO }, ONE, false), true, "two tracks")
	eq(PanelLayout.skipPends({ ONE }, ONE, true), true, "one track paused: the start clears the pause")
	eq(PanelLayout.skipPends({ ONE }, TWO, false), true, "one track, another playing")
	eq(PanelLayout.skipPends({}, nil, false), false, "no list")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " test(s) failed: " .. table.concat(failed, "; "))
end
