--!strict
-- Offline tests for the shared walker tick's rule (WalkerTick): each walker state's action once, and a pass that
-- visits each walker parked at its start exactly once. The failures they catch: a lent body idled while the club holds
-- it; a stopped body never resumed, so its caller's tail never runs (a sky car guest's parkExit unset, its party failed
-- after StuckTime); a walker resumed during a pass that parks again at once (a Stand want) run twice, or the walker
-- after it skipped. The walkers here are the test's own records; no clock is read.
-- Run from the repo root: luau studio/npc/tests/walkertick.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local WalkerTick = require("../WalkerTick")

local Action = WalkerTick.Action

type Walker = { name: string, stopped: boolean, lent: boolean, pending: boolean }

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok: boolean, err: unknown = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error((what or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
	end
end

local function walker(name: string): Walker
	return { name = name, stopped = false, lent = false, pending = false }
end

local function names(list: { Walker }): string
	local out = {}
	for _, w in list do
		table.insert(out, w.name)
	end
	return table.concat(out, ",")
end

-- a pass's hooks over test walkers, logging each call; onResume runs as the walker's own thread would
local function hooks(log: { string }, onResume: ((Walker) -> ())?): WalkerTick.Hooks<Walker>
	return {
		state = function(w: Walker): WalkerTick.State
			return { stopped = w.stopped, lent = w.lent, pending = w.pending }
		end,
		resume = function(w: Walker)
			table.insert(log, "resume " .. w.name)
			if onResume ~= nil then
				onResume(w)
			end
		end,
		idle = function(w: Walker)
			table.insert(log, "idle " .. w.name)
		end,
	}
end

test("each state's action, a stop first", function()
	eq(WalkerTick.decide({ stopped = true, lent = true, pending = true }), Action.Stop, "stopped and lent")
	eq(WalkerTick.decide({ stopped = false, lent = true, pending = true }), Action.Rest, "lent with a want")
	eq(WalkerTick.decide({ stopped = false, lent = false, pending = true }), Action.Run, "a new want")
	eq(WalkerTick.decide({ stopped = false, lent = false, pending = false }), Action.Idle, "nothing to do")
end)

test("an idle walker is idled by the pass and stays parked", function()
	local book = WalkerTick.new() :: WalkerTick.Book<Walker>
	WalkerTick.park(book, walker("a"))
	local log = {}
	WalkerTick.pass(book, hooks(log))
	eq(table.concat(log, ";"), "idle a", "calls")
	eq(names(book.parked), "a", "parked after")
end)

test("a lent walker is neither idled nor woken, and stays parked", function()
	local book = WalkerTick.new() :: WalkerTick.Book<Walker>
	local w = walker("a")
	w.lent, w.pending = true, true
	WalkerTick.park(book, w)
	local log = {}
	WalkerTick.pass(book, hooks(log))
	eq(#log, 0, "calls")
	eq(names(book.parked), "a", "parked after")
end)

test("a walker with a new want is woken and leaves the book", function()
	local book = WalkerTick.new() :: WalkerTick.Book<Walker>
	local w = walker("a")
	w.pending = true
	WalkerTick.park(book, w)
	local log = {}
	WalkerTick.pass(book, hooks(log))
	eq(table.concat(log, ";"), "resume a", "calls")
	eq(#book.parked, 0, "parked after")
end)

test("a stopped walker is woken so its caller's tail runs", function()
	local book = WalkerTick.new() :: WalkerTick.Book<Walker>
	local w = walker("a")
	w.stopped = true
	WalkerTick.park(book, w)
	local log = {}
	WalkerTick.pass(book, hooks(log))
	eq(table.concat(log, ";"), "resume a", "calls")
	eq(#book.parked, 0, "parked after")
end)

test("a walker that parks again while woken waits for the next pass, and the next walker is still visited", function()
	local book = WalkerTick.new() :: WalkerTick.Book<Walker>
	local a, b = walker("a"), walker("b")
	a.pending = true
	WalkerTick.park(book, a)
	WalkerTick.park(book, b)
	local log = {}
	-- a's want ends at once (a Stand want) and it parks again inside its resume
	WalkerTick.pass(
		book,
		hooks(log, function(w: Walker)
			w.pending = false
			WalkerTick.park(book, w)
		end)
	)
	eq(table.concat(log, ";"), "resume a;idle b", "calls")
	eq(names(book.parked), "a,b", "parked after")
	log = {}
	WalkerTick.pass(book, hooks(log))
	eq(table.concat(log, ";"), "idle a;idle b", "next pass")
end)

test("walkers left parked keep their order", function()
	local book = WalkerTick.new() :: WalkerTick.Book<Walker>
	local a, b, c = walker("a"), walker("b"), walker("c")
	b.pending = true
	WalkerTick.park(book, a)
	WalkerTick.park(book, b)
	WalkerTick.park(book, c)
	local log = {}
	WalkerTick.pass(book, hooks(log))
	eq(table.concat(log, ";"), "idle a;resume b;idle c", "calls")
	eq(names(book.parked), "a,c", "parked after")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("walkertick: " .. table.concat(failed, ", "))
end
