--!strict
-- Offline tests for the PlayKit recorder's rules (ServerStorage.DalbitPlayKit.PlayKitRecRules; brief 70 item 2). They
-- catch: a bad spec accepted (empty, too long, no path, an entry naming nothing, a non-list of names); a path split or
-- a sample key wrong; a sample holding a key for an absent reading or missing one that read; the sampler not stopping
-- when its folder is gone or at the sample limit; and a page outside its bounds. Test data only. Run from the repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_rec_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Rules = require("../PlayKitRecRules")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local Kind = Rules.NAMES.Kind

test("a good spec passes", function()
	local good: { Rules.Target } = { { path = "A.B", attrs = { "x" } }, { path = "C", props = { "Position" } } }
	assert((Rules.validateSpec(good)), "(Rules.validateSpec(good))")
end)

test("a bad spec is refused", function()
	assert(not Rules.validateSpec(nil), "not Rules.validateSpec(nil)")
	assert(not Rules.validateSpec({}), "not Rules.validateSpec({})")
	assert(
		not Rules.validateSpec({ { attrs = { "x" } } :: any }),
		"not Rules.validateSpec({ { attrs = { 'x' } } :: any })"
	)
	assert(not Rules.validateSpec({ { path = "A" } }), "not Rules.validateSpec({ { path = 'A' } })")
	assert(
		not Rules.validateSpec({ { path = "A", attrs = "x" } }),
		"not Rules.validateSpec({ { path = 'A', attrs = 'x' } })"
	)
	assert(
		not Rules.validateSpec({ { path = "A", props = { 1 } } }),
		"not Rules.validateSpec({ { path = 'A', props = { 1 } } })"
	)
	local many = {}
	for _ = 1, Rules.MAX_TARGETS + 1 do
		table.insert(many, { path = "A", attrs = { "x" } })
	end
	assert(not Rules.validateSpec(many), "not Rules.validateSpec(many)")
end)

test("a path splits on its separator and a key marks its kind", function()
	local parts = Rules.splitPath("Workspace.Door.Hinge")
	assert(
		#parts == 3 and parts[1] == "Workspace" and parts[3] == "Hinge",
		"#parts == 3 and parts[1] == 'Workspace' and parts[3] == 'Hinge'"
	)
	assert(Rules.keyOf("A.B", Kind.Attr, "Open") == "A.B@Open", "Rules.keyOf('A.B', Kind.Attr, 'Open') == 'A.B@Open'")
	assert(Rules.keyOf("A.B", Kind.Prop, "Size") == "A.B.Size", "Rules.keyOf('A.B', Kind.Prop, 'Size') == 'A.B.Size'")
end)

test("a sample keeps what read and leaves out what is absent", function()
	local spec = { { path = "A", attrs = { "x", "gone" }, props = { "P" } } }
	local out = Rules.values(spec, function(_path, kind, name)
		if name == "gone" then
			return nil
		end
		return kind .. name
	end)
	assert(
		out["A@x"] == "attrx" and out["A.P"] == "propP" and out["A@gone"] == nil,
		"out['A@x'] == 'attrx' and out['A.P'] == 'propP' and out['A@gone'] == nil"
	)
	local shaped = Rules.shape(1.5, out)
	assert(shaped.t == 1.5 and shaped.v == out, "shaped.t == 1.5 and shaped.v == out")
end)

test("the sampler stops when gone or full, else samples", function()
	assert(Rules.tick(0, false) == Rules.NAMES.Tick.Gone, "Rules.tick(0, false) == Rules.NAMES.Tick.Gone")
	assert(
		Rules.tick(Rules.MAX_SAMPLES, false) == Rules.NAMES.Tick.Gone,
		"Rules.tick(Rules.MAX_SAMPLES, false) == Rules.NAMES.Tick.Gone"
	)
	assert(
		Rules.tick(Rules.MAX_SAMPLES, true) == Rules.NAMES.Tick.Full,
		"Rules.tick(Rules.MAX_SAMPLES, true) == Rules.NAMES.Tick.Full"
	)
	assert(
		Rules.tick(Rules.MAX_SAMPLES - 1, true) == Rules.NAMES.Tick.Sample,
		"Rules.tick(Rules.MAX_SAMPLES - 1, true) == Rules.NAMES.Tick.Sample"
	)
end)

test("a page stays inside the samples and the limits", function()
	local first, last = Rules.page(100, nil, nil)
	assert(first == 1 and last == Rules.PAGE_LIMIT, "first == 1 and last == Rules.PAGE_LIMIT")
	first, last = Rules.page(10, 8, 5)
	assert(first == 9 and last == 10, "first == 9 and last == 10")
	first, last = Rules.page(10, 20, 5)
	assert(last < first, "last < first")
	first, last = Rules.page(1000, 0, 100000)
	assert(last == Rules.PAGE_LIMIT_MAX, "last == Rules.PAGE_LIMIT_MAX")
	first, last = Rules.page(5, -3, 2)
	assert(first == 1 and last == 2, "first == 1 and last == 2")
	first, last = Rules.page(0, nil, nil)
	assert(last < first, "last < first")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("playkit_rec_rules: " .. table.concat(failed, ", "))
end
