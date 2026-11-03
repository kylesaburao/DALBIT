--!strict
-- Offline tests for the city lights' roots (the pure module studio/sky/client/CityRoots.luau): on a mock Workspace,
-- both roots present, only the context's, and the Seoul root appearing later with its towers after it. Run from the
-- repo root:
--     luau studio/sky/tests/cityroots.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The names below are
-- the tests' own, so the expectations don't move when Kit's names change.
local CityRoots = require("../client/CityRoots")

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

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- a mock node: its name, its children and its ChildAdded listeners
type Node = { Name: string, children: { Node }, listeners: { [number]: (Node) -> () }, nextId: number }

local function node(name: string): Node
	return { Name = name, children = {}, listeners = {}, nextId = 0 }
end

-- parents child to parent and fires parent's ChildAdded
local function parent(child: Node, to: Node)
	table.insert(to.children, child)
	local fns = {}
	for _, fn in to.listeners do
		table.insert(fns, fn)
	end
	for _, fn in fns do
		fn(child)
	end
end

local function listening(n: Node): number
	local count = 0
	for _ in n.listeners do
		count += 1
	end
	return count
end

local CONTEXT, SEOUL, TOWERS = "Context", "Seoul", "Towers"
local PATHS: { CityRoots.Path } = { { CONTEXT }, { SEOUL, TOWERS } }

-- runs watch on top, recording what it finds, what it waits for and what it keeps
local function run(top: Node)
	local log = { found = {} :: { Node }, waiting = {} :: { string }, kept = {} :: { () -> () } }
	CityRoots.watch(top, PATHS, {
		find = function(p: Node, name: string): Node?
			for _, c in p.children do
				if c.Name == name then
					return c
				end
			end
			return nil
		end,
		onChild = function(p: Node, fn: (Node) -> ()): () -> ()
			p.nextId += 1
			local id = p.nextId
			p.listeners[id] = fn
			return function()
				p.listeners[id] = nil
			end
		end,
		nameOf = function(n: Node): string
			return n.Name
		end,
		found = function(root: Node, _path: CityRoots.Path)
			table.insert(log.found, root)
		end,
		waiting = function(_path: CityRoots.Path, segment: string)
			table.insert(log.waiting, segment)
		end,
		keep = function(disconnect: () -> ())
			table.insert(log.kept, disconnect)
		end,
	})
	return log
end

test("both roots present: each found once, nothing waits", function()
	local ws, context, seoul, towers = node("Workspace"), node(CONTEXT), node(SEOUL), node(TOWERS)
	parent(context, ws)
	parent(towers, seoul)
	parent(seoul, ws)
	local log = run(ws)
	eq(#log.found, 2, "roots found")
	eq(log.found[1], context, "the context root")
	eq(log.found[2], towers, "the towers root")
	eq(#log.waiting, 0, "waits")
	eq(#log.kept, 0, "listeners kept")
	eq(listening(ws), 0, "listeners on Workspace")
end)

test("only the context: it is found, the Seoul path waits on Workspace without error", function()
	local ws, context = node("Workspace"), node(CONTEXT)
	parent(context, ws)
	local log = run(ws)
	eq(#log.found, 1, "roots found")
	eq(log.found[1], context, "the context root")
	eq(#log.waiting, 1, "waits")
	eq(log.waiting[1], SEOUL, "waits for")
	eq(listening(ws), 1, "listeners on Workspace")
	-- another child is not the root
	parent(node("Other"), ws)
	eq(#log.found, 1, "roots found after another child")
	eq(listening(ws), 1, "still listening")
	-- the caller's lifetime ends the listener
	for _, disconnect in log.kept do
		disconnect()
	end
	eq(listening(ws), 0, "listeners after the lifetime ends")
end)

test("Seoul appears later, its towers after it: found once, every listener gone", function()
	local ws, context = node("Workspace"), node(CONTEXT)
	parent(context, ws)
	local log = run(ws)
	local seoul = node(SEOUL)
	parent(seoul, ws)
	eq(listening(ws), 0, "Workspace listener disconnected on the hit")
	eq(#log.found, 1, "towers not there yet")
	eq(#log.waiting, 2, "waits")
	eq(log.waiting[2], TOWERS, "then waits for")
	eq(listening(seoul), 1, "listening on Seoul")
	local towers = node(TOWERS)
	parent(towers, seoul)
	eq(#log.found, 2, "roots found")
	eq(log.found[2], towers, "the towers root")
	eq(listening(seoul), 0, "Seoul listener disconnected on the hit")
	-- a second Seoul is not taken again
	parent(node(SEOUL), ws)
	eq(#log.found, 2, "roots found after a second Seoul")
end)

test("Seoul appears later with its towers already in it: found at once", function()
	local ws = node("Workspace")
	local log = run(ws)
	eq(#log.waiting, 2, "both paths wait")
	local seoul, towers = node(SEOUL), node(TOWERS)
	parent(towers, seoul)
	parent(seoul, ws)
	eq(#log.found, 1, "roots found")
	eq(log.found[1], towers, "the towers root")
	eq(listening(ws), 1, "the context's listener stays")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("cityroots: " .. table.concat(failed, ", "))
end
