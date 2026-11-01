-- Offline tests of main-floor dining's joined runs (phase 5c3, Build.Dining; the joint rule, BUILDER.md): every
-- service station's gallery rail (Dining.gallery, built by Kit.run) planned by Kit.Joint.plan and read by the joints
-- gate's geometry (Kit.Joint.audit), on plain numbers: no Roblox runtime. Plan.luau, Kit.luau and Build/Dining.luau
-- are passed in as source text and loaded in a shim environment (plain stand-ins for script, require, Color3, Enum,
-- Vector3; no part is built). Run from the repo root:
--   luau studio/gates/tests/dining_joints_test.luau -a "$(cat studio/build/Plan.luau)" "$(python3 studio/gates/kit_source.py)" \
--     "$(cat studio/build/Build/Dining.luau)"
-- Prints one line per check and "ALL PASS" or the failures; errors on a failure.
local planSrc, kitSrc, diningSrc = ...
assert(planSrc and kitSrc and diningSrc, "pass Plan.luau, Kit.luau and Build/Dining.luau source as arguments (see the header)")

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
V3 = {}
V3.__index = V3
function V3.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end

-- the modules a loaded source may require, by the reference its `script` hands it
local KIT_REF, PLAN_REF = "Kit", "Plan"
local loaded = {}
local function load(src, name, scriptShim)
	local env = setmetatable({
		script = scriptShim,
		require = function(ref)
			return assert(loaded[ref], name .. " requires a module the test does not load: " .. tostring(ref))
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

loaded[PLAN_REF] = load(planSrc, "Plan", {})
local Plan = loaded[PLAN_REF]
loaded[KIT_REF] = load(kitSrc, "Kit", { Parent = { Plan = PLAN_REF } })
local Kit = loaded[KIT_REF]
-- Build/Dining.luau: script.Parent is the Build module, its Parent the folder holding Kit
local Dining = load(diningSrc, "Dining", { Parent = { Parent = { Kit = KIT_REF } } })
local J, D = Kit.Joint, Kit.Detail

-- checks ----------------------------------------------------------------------------------------
local failures, checks = {}, 0
local function check(ok, what)
	checks += 1
	print((ok and "pass " or "FAIL ") .. what)
	if not ok then
		table.insert(failures, what)
	end
end
local function near(a, b, eps)
	return math.abs(a - b) <= (eps or 1e-9)
end

-- planner pieces -> gate records (what the gate builds from parts), keyed by finish
local function records(pieces, key, prefix, list)
	list = list or {}
	for i, p in pieces do
		table.insert(list, { path = prefix .. "." .. p.role .. i, shape = p.shape, pos = p.centre, axes = { p.x, p.y, p.z },
			size = p.size, key = key })
	end
	return list
end
-- a piece's plan extent along plan axis k (1 x, 2 y, 3 z)
local function extent(p, k)
	local h = 0
	for i, a in { p.x, p.y, p.z } do
		h += math.abs(a[k]) * p.size[i] / 2
	end
	return p.centre[k] - h, p.centre[k] + h
end

-- the side a front facing plan yaw `yaw` looks toward (the test's own reading of the plan's FACE_* codes), and the
-- side opposite: a station's back
local SIDE = { [0] = "N", [90] = "W", [180] = "S", [270] = "E", [-90] = "E" }
local BACK = { N = "S", S = "N", W = "E", E = "W" }

-- The oracle for a gallery: the ideal U is its back strip GALLERY_T deep along the back edge and an end strip
-- GALLERY_T wide along each end from the back GALLERY_RETURN out. Points sampled over the station's top (an irrational
-- shift keeps them off the faces): inside the ideal each must lie in a piece; outside it in none; none in two (no
-- overlap that z-fights). The pieces meet at right angles, so each is an axis-aligned box.
local function oracle(pieces, r, back, label)
	local t, ret = D.GALLERY_T, D.GALLERY_RETURN
	local bx0 = ({ N = r[1], S = r[1], W = r[1], E = r[3] - ret })[back]
	local bx1 = ({ N = r[3], S = r[3], W = r[1] + ret, E = r[3] })[back]
	local by0 = ({ N = r[4] - ret, S = r[2], W = r[2], E = r[2] })[back]
	local by1 = ({ N = r[4], S = r[2] + ret, W = r[4], E = r[4] })[back]
	local alongX = back == "N" or back == "S"
	local function ideal(x, y)
		if x <= bx0 or x >= bx1 or y <= by0 or y >= by1 then
			return false
		end
		if alongX then
			local backStrip = back == "N" and y > r[4] - t or (back == "S" and y < r[2] + t)
			return backStrip or x < r[1] + t or x > r[3] - t
		end
		local backStrip = back == "E" and x > r[3] - t or (back == "W" and x < r[1] + t)
		return backStrip or y < r[2] + t or y > r[4] - t
	end
	local boxes = {}
	for _, p in pieces do
		local x0, x1 = extent(p, 1)
		local y0, y1 = extent(p, 2)
		table.insert(boxes, { x0, y0, x1, y1 })
	end
	local eps = 1e-6
	local missed, stray, doubled, samples = 0, 0, 0, 0
	local steps = 400
	for i = 0, steps do
		for j = 0, steps do
			local x = r[1] + (r[3] - r[1]) * (i + 0.137) / (steps + 1)
			local y = r[2] + (r[4] - r[2]) * (j + 0.291) / (steps + 1)
			local count = 0
			for _, b in boxes do
				if x > b[1] + eps and x < b[3] - eps and y > b[2] + eps and y < b[4] - eps then
					count += 1
				end
			end
			samples += 1
			local want = ideal(x, y)
			if want and count == 0 then
				missed += 1
			end
			if not want and count > 0 then
				stray += 1
			end
			if count > 1 then
				doubled += 1
			end
		end
	end
	return missed == 0 and stray == 0 and doubled == 0, string.format(
		"%s: %d samples, %d open inside the U, %d solid outside it, %d doubled", label, samples, missed, stray, doubled)
end

-- 1. Each station's gallery (Kit.run's plan of Dining.gallery): the U exactly, on the top's band; the gate clean ------
local zTop = Plan.Z_MAIN + D.STATION_H
local all = {}
for i, r in Plan.STATIONS do
	local back = BACK[SIDE[r[5]]]
	local g = Dining.gallery(r, back, zTop)
	local pieces = J.plan(g.points, g.section)
	local label = string.format("station %d (%g, %g), back %s", i, r[1], r[2], back)
	check(oracle(pieces, r, back, label))
	local z0, z1 = math.huge, -math.huge
	for _, p in pieces do
		local a, b = extent(p, 3)
		z0, z1 = math.min(z0, a), math.max(z1, b)
	end
	check(near(z0, zTop, D.JOINT_TOL) and near(z1, zTop + D.GALLERY_H, D.JOINT_TOL), string.format(
		"%s: the rail from the top (%g) up GALLERY_H (%g to %g)", label, zTop, z0, z1))
	records(pieces, "Walnut", "Station" .. i, all)
end
local res = J.audit(all, { up = J.UP })
check(#res.offenders == 0, string.format("all stations' galleries: the joints gate's audit, %d offenders (%d members)",
	#res.offenders, res.members))

-- 2. The oracle catches a gallery built the old way (each member run to the centre-line point) ----------------------
do
	local r = Plan.STATIONS[1]
	local back = BACK[SIDE[r[5]]]
	local g = Dining.gallery(r, back, zTop)
	local zc, h = (g.section.z0 + g.section.z1) / 2, g.section.z1 - g.section.z0
	local old = {}
	for i = 1, #g.points - 1 do
		local a, b = g.points[i], g.points[i + 1]
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local len = math.sqrt(dx * dx + dy * dy)
		local x = { dx / len, dy / len, 0 }
		table.insert(old, { shape = "Block", role = "member", centre = { (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, zc }, x = x,
			y = J.UP, z = { x[2], -x[1], 0 }, size = { len, h, g.section.across } })
	end
	local ok, what = oracle(old, r, back, "the old way (to the centre-line points)")
	check(not ok, what .. ": caught")
end

-- 3. The window ledges are straight runs apart from each other: no joint to make --------------------------------
for i, r in Plan.DINING_LEDGES do
	local along = math.max(r[3] - r[1], r[4] - r[2])
	local across = math.min(r[3] - r[1], r[4] - r[2])
	check(near(across, Plan.WINDOW_LEDGE_D) and along >= Plan.WINDOW_LEDGE_MIN * Plan.STOOL_PITCH, string.format(
		"ledge %d (%g, %g): one straight run %g long, %g deep", i, r[1], r[2], along, across))
	for k = i + 1, #Plan.DINING_LEDGES do
		local q = Plan.DINING_LEDGES[k]
		local gap = math.max(q[1] - r[3], r[1] - q[3], q[2] - r[4], r[2] - q[4])
		check(gap > D.JOINT_REACH, string.format("ledges %d and %d: %g apart, beyond the gate's reach", i, k, gap))
	end
end

-- 4. The places the build numbers and the boosters it seats ------------------------------------------------------
do
	local lists = { Plan.DINING_SOUTH, Plan.BOOTHS_SOUTH, Plan.DINING_CORE, Plan.BOOTHS_CORE, Plan.DINING_SOBANS,
		Plan.DINING_NORTH, Plan.BOOTHS_NORTH, Plan.DINING_NORTH_BANQUETTE, Plan.DINING_WING, Plan.BOOTHS_WING }
	local want = 0
	for _, l in lists do
		want += #l
	end
	local boosters = 0
	for _, p in Dining.places() do
		if p.booster then
			boosters += 1
		end
	end
	check(Dining.placeCount() == want, string.format("%d grill places numbered (Plan's lists hold %d)", Dining.placeCount(),
		want))
	check(boosters == 4, string.format("%d boosters (A2: one in each of the four chaired tuple lists)", boosters))
end

print(string.format("%d checks, %d failures", checks, #failures))
if #failures > 0 then
	error("FAILED: " .. table.concat(failures, "; "))
end
print("ALL PASS")
