--!strict
-- Offline tests for the show core's compositor (studio/club/client/Show/Compositor.luau): every golden row of
-- fixtures/compositor.luau within 1e-6, the input errors, the caller's layers left in order, and the final-writer
-- guard (one writer per channel, a second refused with a reason; I03, A07). Run from the repo root:
--     luau studio/club/tests/show/compositor.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Compositor = require("../../client/Show/Compositor")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local fixtures = require("./fixtures/compositor")

type Layer = ShowTypes.Layer
type LayerOp = ShowTypes.LayerOp

-- the golden tolerance for replayed target values (archive docs/18-validation-and-acceptance.md)
local TOLERANCE = 1e-6

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function near(a: number, b: number, what: string)
	if not (math.abs(a - b) <= TOLERANCE) then
		error(string.format("%s: expected %.17g, got %.17g", what, b, a), 2)
	end
end

local function raises(fn: () -> (), what: string)
	local ok = pcall(fn)
	if ok then
		error(what .. ": expected an error", 2)
	end
end

-- the fixture's operation text as the typed op
local OP = ShowNames.LayerOp
local OP_BY_TEXT: { [string]: LayerOp } = {
	[OP.Replace] = OP.Replace,
	[OP.Multiply] = OP.Multiply,
	[OP.Add] = OP.Add,
	[OP.Cap] = OP.Cap,
}

local function opOf(text: string): LayerOp
	local op: LayerOp? = OP_BY_TEXT[text]
	if op == nil then
		error("fixture has an unknown operation " .. text)
	end
	return op
end

test("composeScalar matches every golden row", function()
	for _, row in fixtures.composeScalar do
		local layers: { Layer } = {}
		for _, l in row.layers do
			table.insert(layers, { id = l.id, priority = l.priority, op = opOf(l.operation), value = l.value })
		end
		near(Compositor.composeScalar(row.base, layers, row.hardMax, row.accessibilityMax), row.result, row.name)
	end
end)

test("the caller's layers keep their order", function()
	local layers: { Layer } = {
		{ id = "b", priority = 2, op = ShowNames.LayerOp.Add, value = 0.2 },
		{ id = "a", priority = 1, op = ShowNames.LayerOp.Multiply, value = 2 },
	}
	Compositor.composeScalar(0.2, layers, 1, 1)
	eq(layers[1].id, "b", "first layer")
	eq(layers[2].id, "a", "second layer")
end)

test("no layer lifts the value past either cap", function()
	local staff: { Layer } = {
		{ id = "staff", priority = 100, op = ShowNames.LayerOp.Replace, value = 1 },
		{ id = "lift", priority = 101, op = ShowNames.LayerOp.Cap, value = 5 },
	}
	near(Compositor.composeScalar(0.1, staff, 1, 0.3), 0.3, "accessibility cap holds")
	near(Compositor.composeScalar(0.1, staff, 0.4, 1), 0.4, "hard cap holds")
end)

test("invalid input raises", function()
	local ok: { Layer } = { { id = "x", priority = 1, op = ShowNames.LayerOp.Add, value = 0.1 } }
	raises(function()
		Compositor.composeScalar(-0.1, ok, 1, 1)
	end, "negative base")
	raises(function()
		Compositor.composeScalar(0.1, ok, math.huge, 1)
	end, "infinite hard cap")
	raises(function()
		Compositor.composeScalar(0.1, ok, 1, 0 / 0)
	end, "NaN accessibility cap")
	raises(function()
		Compositor.composeScalar(0.1, {
			{ id = "x", priority = 1, op = ShowNames.LayerOp.Add, value = 0.1 },
			{ id = "x", priority = 2, op = ShowNames.LayerOp.Add, value = 0.1 },
		}, 1, 1)
	end, "duplicate id")
	raises(function()
		Compositor.composeScalar(0.1, { { id = "x", priority = 1, op = ShowNames.LayerOp.Add, value = -1 } }, 1, 1)
	end, "negative layer value")
end)

test("the writer guard keeps one writer per channel", function()
	local guard = Compositor.newWriterGuard()
	eq(guard.owner("head-00.intensity"), nil, "free at first")
	local first = guard.claim("head-00.intensity", "core")
	eq(first.ok, true, "first claim")
	eq(guard.claim("head-00.intensity", "core").ok, true, "same writer again")
	local second = guard.claim("head-00.intensity", "rave")
	if second.ok then
		error("a second writer was accepted")
	else
		eq(second.reason, ShowNames.Reason.WriterConflict, "refusal reason")
	end
	eq(guard.owner("head-00.intensity"), "core", "holder unchanged")
	eq(guard.claim("head-00.pan", "rave").ok, true, "another channel is independent")
end)

test("only the holder releases a channel", function()
	local guard = Compositor.newWriterGuard()
	guard.claim("c", "core")
	local wrong = guard.release("c", "rave")
	if wrong.ok then
		error("another writer released the channel")
	else
		eq(wrong.reason, ShowNames.Reason.WriterConflict, "refusal reason")
	end
	eq(guard.owner("c"), "core", "still held")
	eq(guard.release("c", "core").ok, true, "holder releases")
	eq(guard.owner("c"), nil, "free after release")
	eq(guard.claim("c", "rave").ok, true, "a new writer after release")
end)

test("guards are independent", function()
	local a, b = Compositor.newWriterGuard(), Compositor.newWriterGuard()
	a.claim("c", "core")
	eq(b.owner("c"), nil, "other guard untouched")
	eq(b.claim("c", "rave").ok, true, "other guard accepts its own writer")
end)

test("the module is frozen", function()
	eq(table.isfrozen(Compositor), true, "frozen")
	eq(table.isfrozen(Compositor.newWriterGuard()), true, "guard frozen")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " compositor test(s) failed: " .. table.concat(failed, "; "))
end
