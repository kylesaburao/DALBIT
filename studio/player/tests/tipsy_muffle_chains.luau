--!strict
-- Offline tests for where Tipsy's muffle goes in the audio graph (brief 37 answers 105 to 115: the pure module
-- studio/player/client/TipsyMuffleChains.luau) on a mock tree of plain tables. Run from the repo root:
--     luau studio/player/tests/tipsy_muffle_chains.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local Chains = require("../client/TipsyMuffleChains")

local ROLE, RESULT = Chains.ROLE, Chains.RESULT

-- a mock instance: its class and, for a Wire, its ends
type Node = { class: string, source: Node?, target: Node?, parent: Node? }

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

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

local function node(class: string): Node
	return { class = class }
end

local function wire(from: Node?, to: Node?): Node
	return { class = "Wire", source = from, target = to }
end

-- a muffle over the mock tree; `onAttach` runs as the chain is parented (a Wire signal firing then)
local function setup(onAttach: ((made: { Node }) -> ())?)
	local built: { { input: Node, made: { Node } } } = {}
	local chains: Chains.Chains<Node>
	chains = Chains.new({
		isOutput = function(inst: Node): boolean
			return inst.class == "AudioDeviceOutput"
		end,
		target = function(w: Node): Node?
			return if w.class == "Wire" then w.target else nil
		end,
		setTarget = function(w: Node, inst: Node)
			w.target = inst
		end,
		build = function(output: Node): (Node, { Node })
			local filter, echo = node("AudioFilter"), node("AudioEcho")
			local made = { filter, echo, wire(filter, echo), wire(echo, output) }
			table.insert(built, { input = filter, made = made })
			return filter, made
		end,
		attach = function(output: Node, made: { Node })
			for _, inst in made do
				inst.parent = output
			end
			if onAttach ~= nil then
				onAttach(made)
			end
		end,
	})
	return chains, built
end

test("a Wire into an output is re-pointed to a new chain's input; its source stays", function()
	local chains, built = setup(nil)
	local listener, out = node("AudioListener"), node("AudioDeviceOutput")
	local w = wire(listener, out)
	eq(chains.wrap(w), RESULT.Wrapped, "wrapped")
	eq(#built, 1, "one chain")
	eq(w.target, built[1].input, "into the chain")
	eq(w.source, listener, "source kept")
	eq(built[1].made[4].target, out, "the chain ends at the output")
	eq(built[1].made[1].parent, out, "the chain is parented under its output")
end)

test("one chain per output: every Wire into it shares it; another output gets its own", function()
	local chains, built = setup(nil)
	local out = node("AudioDeviceOutput")
	local a, b = wire(node("AudioListener"), out), wire(node("AudioFader"), out)
	chains.wrap(a)
	chains.wrap(b)
	eq(#built, 1, "one chain for the output")
	eq(a.target, b.target, "both into the same chain")
	local other = wire(node("AudioFilter"), node("AudioDeviceOutput"))
	chains.wrap(other)
	eq(#built, 2, "a second output, a second chain")
	assert(other.target ~= a.target, "its own chain")
end)

test("roles: the chain's input is Input, the rest Inner, anything else nil", function()
	local chains, built = setup(nil)
	local out = node("AudioDeviceOutput")
	chains.wrap(wire(node("AudioListener"), out))
	local made = built[1].made
	eq(chains.role(made[1]), ROLE.Input, "the filter")
	for i = 2, #made do
		eq(chains.role(made[i]), ROLE.Inner, "made " .. i)
	end
	eq(chains.role(out), nil, "the output is not the chain's")
end)

test("skips: the chain's own Wires, a Wire already in a chain, not into an output, or no target", function()
	local chains, built = setup(nil)
	local out = node("AudioDeviceOutput")
	local w = wire(node("AudioListener"), out)
	chains.wrap(w)
	local into = w.target
	eq(chains.wrap(w), RESULT.Skip, "already in its chain")
	eq(w.target, into, "left as it is")
	eq(chains.wrap(built[1].made[4]), RESULT.Skip, "the chain's own Wire into the output")
	eq(built[1].made[4].target, out, "still into the output")
	eq(chains.wrap(wire(node("AudioPlayer"), node("AudioEmitter"))), RESULT.Skip, "into an emitter")
	eq(chains.wrap(wire(node("AudioPlayer"), nil)), RESULT.Skip, "no target yet")
	eq(chains.wrap(node("AudioDeviceOutput")), RESULT.Skip, "not a Wire")
	eq(#built, 1, "no other chain made")
end)

test("a Wire signal while the chain is parented finds it owned: no second chain", function()
	local chains: Chains.Chains<Node>
	local results: { string } = {}
	local built
	chains, built = setup(function(made: { Node })
		for _, inst in made do
			if inst.class == "Wire" then
				table.insert(results, chains.wrap(inst))
			end
		end
	end)
	local w = wire(node("AudioListener"), node("AudioDeviceOutput"))
	eq(chains.wrap(w), RESULT.Wrapped, "wrapped")
	eq(#built, 1, "one chain")
	eq(#results, 2, "both of the chain's Wires seen while parented")
	for _, r in results do
		eq(r, RESULT.Skip, "the chain's own Wire")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tipsy muffle chains tests failed: " .. table.concat(failed, "; "))
end
