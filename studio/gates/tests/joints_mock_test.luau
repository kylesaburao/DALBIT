-- Offline joints and coplanar gate on the whole Building: build_mock_test.luau builds Build.building on its mock of the
-- Roblox API and hands the mock to this chunk, which runs studio/gates/joints.luau on the built Building (its report
-- as in Studio) and then groups what the gate found by the two parts' names, so a family of offenders reads as one line.
-- Run from the repo root (a few seconds):
--   python3 studio/gates/tests/joints_mock_test.py
-- The chunk's arguments: the mock's context table (root, methods, env, requireModule, kit, BASEPART, Enum) and the
-- gate's source. Prints the gate's report (which already groups the coplanar overlaps by class), the gate's timing and
-- the joint offenders grouped by kind and name pair (count, one example's gap, plane and height); errors when the gate
-- reports FAIL. The mock's geometry is the Building's own (CFrames, sizes, materials, colors), so the counts are the
-- Studio gate's for the same constructors; CSG results (unions, SubtractAsync) are stand-ins and not gated here.
local ctx, GATE = ...
local env, root, requireModule = ctx.env, ctx.root, ctx.requireModule

-- keep Kit.Joint.audit's result as the gate computes it
local audited
local function wrapped(ms)
	local r = requireModule(ms)
	if type(r) == "table" and r.Joint and not r.Joint.__wrapped then
		local audit = r.Joint.audit
		r.Joint.__wrapped = true
		r.Joint.audit = function(recs, opts)
			audited = audit(recs, opts)
			return audited
		end
	end
	return r
end

-- the gate runs as in Studio, but over the mock's Building and with the wrapped require
local gate = assert(loadstring(GATE, "joints"))
setfenv(gate, setmetatable({ require = wrapped, _G = { gateRoots = { root } } }, { __index = env }))
local started = os.clock()
local report = gate()
print(report)
print(string.format("gate %.2f s", os.clock() - started))
assert(audited, "joints_mock_test: the gate did not call Kit.Joint.audit")

-- a part's family name: the last path segment without its numbering
local function family(path)
	return (string.gsub(string.match(path, "([^%.]+)$"), "[_%d%.%-]+$", ""))
end

local groups, keys = {}, {}
local function add(key, example)
	local g = groups[key]
	if not g then
		g = { n = 0, example = example }
		groups[key] = g
		table.insert(keys, key)
	end
	g.n += 1
end
local function listGroups(title, line)
	table.sort(keys, function(a, b)
		if groups[a].n ~= groups[b].n then
			return groups[a].n > groups[b].n
		end
		return a < b
	end)
	print(title)
	for _, key in keys do
		print(line(key, groups[key]))
	end
	groups, keys = {}, {}
end

for _, o in audited.offenders do
	add(o.kind .. "  " .. family(o.a) .. " | " .. family(o.b), o)
end
listGroups("Joint offenders by kind and name pair:", function(key, g)
	local o = g.example
	return string.format("%5d  %-60s gap %.2f plane %.2f height %.2f  e.g. %s", g.n, key, o.gap, o.plane, o.height, o.a)
end)

if not string.find(report, "PASS", 1, true) or string.find(report, "FAIL", 1, true) then
	error("joints gate: FAIL")
end
print("JOINTS PASS")
