-- Offline joints test of the hall's runs (Build/Hall, phase 5c3): every run Hall.runs lists (the coffee bar's mirror
-- frame and bevel, the living wall's frame and trough line, the wine wall's frame and mullions, the hanji grid, the
-- lantern's rails, the head planters' rims and brass lines) is planned by Kit.Joint.plan exactly as Kit.run builds
-- it, joined by the plain boxes that meet them (Hall.boxes: the lantern's posts), and audited together by
-- Kit.Joint.audit, the joints gate's geometry: 0 offenders, and every T where a member stops on another found. No
-- Roblox runtime: Plan.luau, Kit.luau and Hall.luau are passed in as source text and loaded in a shim environment
-- (as joints_test.luau). Run from the repo root:
--   luau studio/gates/tests/hall_joints_test.luau -a "$(cat studio/build/Plan.luau)" "$(python3 studio/gates/kit_source.py)" \
--     "$(cat studio/build/Build/Hall.luau)"
-- Prints one line per check and "ALL PASS" or the failures; errors on a failure.
local planSrc, kitSrc, hallSrc = ...
assert(planSrc and kitSrc and hallSrc, "pass Plan.luau, Kit.luau and Hall.luau source as arguments (see the header)")

-- shims ---------------------------------------------------------------------------------------
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
		__tostring = function()
			return path
		end,
	})
end
local V3
V3 = {
	__index = function(v, k)
		if k == "Magnitude" then
			return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		end
		return nil
	end,
}
function V3.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end

local KIT, PLAN = {}, {} -- the sentinels the shim's require resolves
local function load(src, name, modules)
	local env = setmetatable({
		script = { Parent = { Plan = PLAN, Parent = { Kit = KIT } } },
		require = function(which)
			return modules[which] or {}
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = V3.new, xAxis = V3.new(1, 0, 0), yAxis = V3.new(0, 1, 0), zAxis = V3.new(0, 0, 1) },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end

local Plan = load(planSrc, "Plan", {})
local Kit = load(kitSrc, "Kit", { [PLAN] = Plan })
local Hall = load(hallSrc, "Hall", { [KIT] = Kit })
local J = Kit.Joint

-- checks ----------------------------------------------------------------------------------------
local failures, checks = {}, 0
local function check(ok, what)
	checks += 1
	print((ok and "pass " or "FAIL ") .. what)
	if not ok then
		table.insert(failures, what)
	end
end

-- a finish's family key, as the gate reads a part: its material and colour
local function key(finish)
	local c = finish[2]
	return string.format("%s|%.4f|%.4f|%.4f", tostring(finish[1]), c.R, c.G, c.B)
end

local function records(spec, list)
	for i, p in J.plan(spec.points, spec.section, spec.opts) do
		table.insert(list, { path = spec.name .. "." .. p.role .. i, shape = p.shape, pos = p.centre,
			axes = { p.x, p.y, p.z }, size = p.size, key = key(spec.finish) })
	end
	return list
end

local function boxRecord(b)
	return { path = "Box", shape = "Block", pos = b.centre, axes = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } },
		size = b.size, key = key(b.finish) }
end

local function summary(res)
	return string.format("%d members, joints corner %d tee %d end %d lap %d, met %d, %d offenders", res.members,
		res.joints.corner, res.joints.tee, res.joints["end"], res.joints.lap, res.met, #res.offenders)
end

local function report(res)
	for k, o in res.offenders do
		if k > 10 then
			break
		end
		print(string.format("  offender %s %s / %s gap %.4f plane %.4f height %.4f", o.kind, o.a, o.b, o.gap, o.plane,
			o.height))
	end
end

-- 1. each piece's runs alone ------------------------------------------------------------------
local mirror, living, wine, hanji, lantern = Hall.mirror(), Hall.living(), Hall.wine(), Hall.hanji(), Hall.lantern()
local groups = {
	{ "coffee bar mirror frame and bevel", { mirror.frame, mirror.bevel }, 0 },
	{ "living wall frame and trough line", { living.frame, living.brass }, 0 },
	{ "wine wall frame and mullions", wine.runs, 2 * (#wine.runs - 1) },
	{ "hanji grid", hanji.runs, nil },
	{ "lantern rails and posts", lantern.runs, nil, Hall.boxes() },
}
for i, r in Plan.HALL_PLANTERS do
	local q = Hall.planter(r)
	table.insert(groups, { "head planter " .. i .. " rim and brass line", { q.rim, q.brass }, 0 })
end
for _, g in groups do
	local list = {}
	for _, s in g[2] do
		records(s, list)
	end
	for _, b in g[4] or {} do
		table.insert(list, boxRecord(b))
	end
	local res = J.audit(list, { up = J.UP })
	check(#res.offenders == 0 and (g[3] == nil or res.joints.tee == g[3]),
		g[1] .. ": " .. summary(res) .. (g[3] and string.format(" (tees wanted %d)", g[3]) or ""))
	report(res)
end

-- 2. the lantern: every rail end meets a post (a T at the middle ring, a corner at the posts' ends) --------------
do
	local list = {}
	for _, s in lantern.runs do
		records(s, list)
	end
	for _, b in Hall.boxes() do
		table.insert(list, boxRecord(b))
	end
	local res = J.audit(list, { up = J.UP })
	local ends = 2 * #lantern.runs
	check(res.joints.tee + res.joints.corner >= ends and res.joints.tee == ends / 3,
		string.format("lantern: %d rail ends, %d tees (want %d, the middle ring) and %d corners", ends, res.joints.tee,
			ends / 3, res.joints.corner))
end

-- 3. the hanji grid's shape: every interior member ends on another (two tees each), the moon's bay open -----------
do
	local interior = #hanji.runs - 1
	local list = {}
	for _, s in hanji.runs do
		records(s, list)
	end
	local res = J.audit(list, { up = J.UP })
	check(res.joints.tee == 2 * interior and res.joints.corner == 4,
		string.format("hanji grid: %d interior members, %d tees (want %d), %d frame corners (want 4)", interior,
			res.joints.tee, 2 * interior, res.joints.corner))
	local m = hanji.moon
	local inside = 0
	for _, s in hanji.runs do
		for _, p in s.points do
			if p[1] > m[1] and p[1] < m[2] and p[3] > m[3] and p[3] < m[4] then
				inside += 1
			end
		end
	end
	check(inside == 0, string.format("hanji grid: %d member points inside the moon's square (want 0)", inside))
	check(#hanji.glows == 3, string.format("hanji glow sheets: %d (want 3: the band below the moon, either side)", #hanji.glows))
end

-- 4. everything together (the gate sees the whole hall at once) ---------------------------------------
do
	local list = {}
	for _, s in Hall.runs() do
		records(s, list)
	end
	for _, b in Hall.boxes() do
		table.insert(list, boxRecord(b))
	end
	local res = J.audit(list, { up = J.UP })
	check(#res.offenders == 0, "every hall run together: " .. summary(res))
	report(res)
end

print(string.format("%d checks, %d failures", checks, #failures))
if #failures > 0 then
	error("FAILED: " .. table.concat(failures, "; "))
end
print("ALL PASS")
