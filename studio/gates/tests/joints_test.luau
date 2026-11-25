-- Offline tests of the joint helper's planner (Kit.Joint.plan) and the joints gate's geometry
-- (Kit.Joint.audit), on plain numbers: no Roblox runtime. Kit.luau and Plan.luau are passed in as
-- source text and loaded in a shim environment (plain stand-ins for script, require, Color3, Enum,
-- Vector3; the part helpers are never called). Run from the repo root:
--   python3 studio/gates/tests/joints_test.py
-- The third argument (optional) is the Kit at the branch's fork point: every value it defines in Kit.Detail and
-- Kit.Joint, the values the joint helper can affect, must be unchanged in the Kit under test (the helper is opt-in:
-- nothing that exists changes). Other Kit sections are reviewed through their briefs.
-- Prints one line per check and "ALL PASS" or the failures; errors on a failure.
local planSrc, kitSrc, baseSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source as arguments (see the header)")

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
	__add = function(a, b)
		return V3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
	end,
	__sub = function(a, b)
		return V3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
	end,
	__mul = function(a, b)
		if type(a) == "number" then
			a, b = b, a
		end
		return V3.new(a.X * b, a.Y * b, a.Z * b)
	end,
}
function V3.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end

local function load(src, name, plan)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function()
			return plan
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

local Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit", Plan)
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

-- plain vectors (as Kit's own, kept local to the test)
local function add(a, b)
	return { a[1] + b[1], a[2] + b[2], a[3] + b[3] }
end
local function sub(a, b)
	return { a[1] - b[1], a[2] - b[2], a[3] - b[3] }
end
local function mul(a, s)
	return { a[1] * s, a[2] * s, a[3] * s }
end
local function dot(a, b)
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end
local function cross(a, b)
	return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end
local function unit(a)
	return mul(a, 1 / math.sqrt(dot(a, a)))
end

-- planner pieces -> gate records (what the gate builds from parts)
local function records(pieces, key, prefix, list)
	list = list or {}
	for i, p in pieces do
		table.insert(list, { path = (prefix or "Run") .. "." .. p.role .. i, shape = p.shape, pos = p.centre,
			axes = { p.x, p.y, p.z }, size = p.size, key = key or "Glass" })
	end
	return list
end
local function audit(list)
	return J.audit(list, { up = J.UP })
end
local function strictlyInside(p, x, eps)
	local q = sub(x, p.centre)
	local axes = { p.x, p.y, p.z }
	local l = {}
	for i = 1, 3 do
		l[i] = dot(q, axes[i])
		if math.abs(l[i]) >= p.size[i] / 2 - eps then
			return false
		end
	end
	if p.shape == "Wedge" then
		local y, z = p.size[2], p.size[3]
		return (l[2] * z - l[3] * y) / math.sqrt(y * y + z * z) < -eps
	end
	return true
end
local function asRecord(p)
	return { shape = p.shape, pos = p.centre, axes = { p.x, p.y, p.z }, size = p.size }
end

-- The oracle for a corner at P (incoming along a, outgoing along b, in a plane with normal n, width w,
-- depth d): the ideal joined shape is each strip up to the mitre line. Points sampled round the
-- corner: strictly inside the ideal must lie in a piece; strictly outside must lie in none; no point
-- may lie strictly inside two pieces (no overlap: glass reads darker where it doubles).
-- tee = true: a T instead (a through along a, the branch leaving P along b): the ideal is the through
-- strip and the branch strip on its side of the through member's centre line; a number gives the
-- through member's width when it is not w (0: a plumb cut, the branch alone up to the line).
-- reach: the sampled half-width round P (default three widths).
local function oracle(pieces, P, a, b, n, w, d, label, tee, reach)
	local eps = 1e-6
	local hw = w / 2
	local pa, pb = cross(n, a), cross(n, b)
	local bis = add(a, b) -- the mitre line's normal: incoming side negative
	local side = unit(sub(b, mul(a, dot(a, b)))) -- across the through member, toward the branch
	local function ideal(x)
		local q = sub(x, P)
		local dd = d / 2 - math.abs(dot(q, n))
		if tee then
			local inA = (type(tee) == "number" and tee or w) / 2 - math.abs(dot(q, pa))
			local inB = math.min(hw - math.abs(dot(q, pb)), dot(q, side))
			return math.min(dd, math.max(inA, inB))
		end
		local inA = math.min(hw - math.abs(dot(q, pa)), -dot(q, bis) / math.sqrt(dot(bis, bis)))
		local inB = math.min(hw - math.abs(dot(q, pb)), dot(q, bis) / math.sqrt(dot(bis, bis)))
		return math.min(dd, math.max(inA, inB)) -- signed margin
	end
	local missed, stray, doubled, samples = 0, 0, 0, 0
	local r = reach or 3 * w
	local steps = 41
	for i = 0, steps do
		for j = 0, steps do
			for k = 0, 4 do
				-- an irrational shift keeps samples off the faces
				local x = add(P, add(add(mul(a, -r + 2 * r * (i + 0.137) / steps), mul(pa, -r + 2 * r * (j + 0.291) / steps)),
					mul(n, d * (k - 2 + 0.173) / 5)))
				local m = ideal(x)
				local count, touched = 0, false
				for _, p in pieces do
					if strictlyInside(p, x, eps) then
						count += 1
					end
					if J.distTo(asRecord(p), x) <= eps then
						touched = true
					end
				end
				samples += 1
				if m > eps and not touched then
					missed += 1
				end
				if m < -eps and count > 0 then
					stray += 1
				end
				if count > 1 then
					doubled += 1
				end
			end
		end
	end
	check(missed == 0 and stray == 0 and doubled == 0, string.format(
		"%s: %d samples, %d open inside the ideal, %d solid outside it, %d doubled", label, samples, missed, stray,
		doubled))
end

local function count(pieces, role, shape)
	local c = 0
	for _, p in pieces do
		if p.role == role and (shape == nil or p.shape == shape) then
			c += 1
		end
	end
	return c
end
local function clean(res, label, kind, n)
	check(#res.offenders == 0 and (kind == nil or res.joints[kind] == n), string.format(
		"%s: gate %d offenders, joints corner %d tee %d end %d lap %d", label, #res.offenders, res.joints.corner,
		res.joints.tee, res.joints["end"], res.joints.lap))
end
local function flagged(res, label, field, value)
	local o = res.offenders[1]
	check(#res.offenders == 1 and near(o[field], value, 1e-6), string.format("%s: gate flags %s %.4f (want %.4f), %d offenders",
		label, field, o and o[field] or -1, value, #res.offenders))
end

local G, H = D.GLASS_T, Plan.BALUSTRADE_H
local glass = { across = G, z0 = 0, z1 = H }
local X, Y, Z, UP = { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 }, J.UP

-- 1. L corner, each right-angle rule -----------------------------------------------------------
do
	local pts = { { 0, 0 }, { 10, 0 }, { 10, 8 } }
	local butt = J.plan(pts, glass)
	local m1, m2 = butt[1], butt[2]
	check(#butt == 2 and near(m1.centre[1] + m1.size[1] / 2, 10 + G / 2) and near(m2.centre[2] - m2.size[1] / 2, G / 2),
		"L butt: the incoming member runs to the other's outer face, the outgoing starts on its inner face")
	check(near(m1.centre[3], H / 2) and near(m1.size[2], H) and near(m1.size[3], G), "L butt: section and band")
	oracle(butt, { 10, 0, H / 2 }, X, Y, UP, G, H, "L butt")
	clean(audit(records(butt)), "L butt", "corner", 1)
	local out = J.plan(pts, glass, { through = "out" })
	oracle(out, { 10, 0, H / 2 }, X, Y, UP, G, H, "L butt, outgoing through")
	clean(audit(records(out)), "L butt, outgoing through", "corner", 1)
	local block = J.plan(pts, glass, { corner = "block" })
	check(count(block, "corner", "Block") == 1, "L block: one corner block")
	oracle(block, { 10, 0, H / 2 }, X, Y, UP, G, H, "L block")
	clean(audit(records(block)), "L block", "corner", 1)
	local mitre = J.plan(pts, glass, { corner = "mitre" })
	check(count(mitre, "corner", "Wedge") == 2, "L mitre: two wedges")
	oracle(mitre, { 10, 0, H / 2 }, X, Y, UP, G, H, "L mitre")
	clean(audit(records(mitre)), "L mitre", "corner", 1)
end

-- 2. A 135-degree corner (the user's angled glass dividers) -------------------------------------
do
	local s = math.sqrt(0.5)
	local pts = { { 0, 0 }, { 10, 0 }, { 10 + 8 * s, 8 * s } }
	local p = J.plan(pts, glass)
	check(count(p, "corner", "Wedge") == 2, "135: mitred with two wedges")
	oracle(p, { 10, 0, H / 2 }, X, { s, s, 0 }, UP, G, H, "135 mitre")
	clean(audit(records(p)), "135 mitre", "corner", 1)
	-- a sharp turn (45-degree inside angle) and a shallow one
	local sharp = J.plan({ { 0, 0 }, { 10, 0 }, { 10 - 8 * s, 8 * s } }, glass)
	oracle(sharp, { 10, 0, H / 2 }, X, { -s, s, 0 }, UP, G, H, "45 inside mitre")
	clean(audit(records(sharp)), "45 inside mitre", "corner", 1)
	local c, sn = math.cos(math.rad(10)), math.sin(math.rad(10))
	local shallow = J.plan({ { 0, 0 }, { 10, 0 }, { 10 + 8 * c, 8 * sn } }, glass)
	oracle(shallow, { 10, 0, H / 2 }, X, { c, sn, 0 }, UP, G, H, "170 mitre")
	clean(audit(records(shallow)), "170 mitre", "corner", 1)
end

-- 3. A closed loop -----------------------------------------------------------------------------
do
	local pts = { { 0, 0 }, { 10, 0 }, { 14, 4 }, { 14, 10 }, { 0, 10 } }
	local p = J.plan(pts, glass, { closed = true })
	check(count(p, "member") == 5 and count(p, "corner", "Wedge") == 4, "loop: five members, two mitred corners")
	clean(audit(records(p)), "loop", "corner", 5)
	local s = math.sqrt(0.5)
	oracle(p, { 10, 0, H / 2 }, X, { s, s, 0 }, UP, G, H, "loop, mitred corner")
	oracle(p, { 0, 0, H / 2 }, { 0, -1, 0 }, X, UP, G, H, "loop, closing corner")
	-- traversed the other way: the same shape
	local back = J.plan({ pts[5], pts[4], pts[3], pts[2], pts[1] }, glass, { closed = true })
	clean(audit(records(back)), "loop reversed", "corner", 5)
end

-- 4. A T, square and angled -------------------------------------------------------------------
do
	local through = J.plan({ { 0, 0 }, { 20, 0 } }, glass)
	local branch = J.plan({ { 10, 0 }, { 10, 8 } }, glass, { start = { abut = G, across = X } })
	check(near(branch[1].centre[2] - branch[1].size[1] / 2, G / 2), "T: the branch stops on the through member's face")
	local list = records(through, "Glass", "Through")
	records(branch, "Glass", "Branch", list)
	clean(audit(list), "T", "tee", 1)
	local s = math.sqrt(0.5)
	local angled = J.plan({ { 10, 0 }, { 16, 6 } }, glass, { start = { abut = G, across = X } })
	local l2 = records(through, "Glass", "Through")
	records(angled, "Glass", "Angled", l2)
	clean(audit(l2), "T at 45 degrees", "tee", 1)
	check(count(angled, "corner", "Wedge") == 1 and count(branch, "corner") == 0,
		"T: a wedge fills the far side at 45 degrees, none when square")
	local both = table.clone(through)
	for _, p in angled do
		table.insert(both, p)
	end
	oracle(both, { 10, 0, H / 2 }, X, { s, s, 0 }, UP, G, H, "T at 45 degrees", true)
	local sq = table.clone(through)
	table.insert(sq, branch[1])
	oracle(sq, { 10, 0, H / 2 }, X, Y, UP, G, H, "T square", true)
	-- the branch at the finish end, arriving the other way
	local arriving = J.plan({ { 4, 6 }, { 10, 0 } }, glass, { finish = { abut = G, across = X } })
	local l3 = records(through, "Glass", "Through")
	records(arriving, "Glass", "Arriving", l3)
	clean(audit(l3), "T at 45 degrees, at the finish end", "tee", 1)
end

-- 4a. A seated T: a branch twice the glass thick, leaning off the square, abutting a face only one glass wide (the
-- facade fins on their mullions): its root narrows onto the seat in two wedges, nothing past the seat's sides on the
-- face, nothing behind the face or outside the branch's strip, nothing doubled, and the branch whole past the root
do
	local thick = { across = 2 * G, z0 = 0, z1 = H }
	local hw = G
	local lean = math.rad(25)
	local d = { math.sin(lean), math.cos(lean), 0 }
	local face = G / 2 -- the through member's near face (y)
	local at = { face * math.tan(lean), face, H / 2 } -- where the centre line from (0, 0) crosses it
	local seated = J.plan({ { 0, 0 }, { 6 * d[1], 6 * d[2] } }, thick, { start = { abut = G, across = X, seat = G } })
	check(count(seated, "corner", "Wedge") == 2, "seated T: two wedges at the root")
	local lo, hi, behind = math.huge, -math.huge, -math.huge
	for _, p in seated do
		local hx, hy, hz = p.size[1] / 2, p.size[2] / 2, p.size[3] / 2
		local corners = p.shape == "Wedge"
				and { { -1, -1, -1 }, { -1, -1, 1 }, { -1, 1, 1 }, { 1, -1, -1 }, { 1, -1, 1 }, { 1, 1, 1 } }
			or { { -1, -1, -1 }, { -1, -1, 1 }, { -1, 1, -1 }, { -1, 1, 1 }, { 1, -1, -1 }, { 1, -1, 1 }, { 1, 1, -1 },
				{ 1, 1, 1 } }
		for _, c in corners do
			local v = add(p.centre, add(add(mul(p.x, c[1] * hx), mul(p.y, c[2] * hy)), mul(p.z, c[3] * hz)))
			behind = math.max(behind, face - v[2])
			if math.abs(v[2] - face) <= 1e-6 then
				lo, hi = math.min(lo, v[1] - at[1]), math.max(hi, v[1] - at[1])
			end
		end
	end
	check(behind <= 1e-6 and lo >= -G / 2 - 1e-6 and hi <= G / 2 + 1e-6 and hi - lo > 0, string.format(
		"seated T: on the face from %.3f to %.3f of the seat's -+%.3f, %.3f behind it", lo, hi, G / 2, math.max(behind, 0)))
	local m = cross(UP, d) -- across the branch
	local stray, missed, doubled = 0, 0, 0
	for i = 0, 60 do
		for j = 0, 40 do
			-- along the branch from half a stud behind the face, and across it to twice its width
			local x = add(at, add(mul(d, (i + 0.291) / 60 * 3 - 0.5), mul(m, (j + 0.137) / 40 * 4 * hw - 2 * hw)))
			local q = sub(x, at)
			local n = 0
			for _, p in seated do
				if strictlyInside(p, x, 1e-6) then
					n += 1
				end
			end
			if n > 0 and (q[2] < 0 or math.abs(dot(q, m)) > hw + 1e-6) then
				stray += 1
			end
			-- past the root (the end face's farther corner stands under 2 hw off the face): the whole branch
			if math.abs(dot(q, m)) < hw - 1e-6 and q[2] > 2 * hw and n == 0 then
				missed += 1
			end
			doubled += n > 1 and 1 or 0
		end
	end
	check(stray == 0 and missed == 0 and doubled == 0, string.format(
		"seated T: %d solid behind the face or outside the strip, %d open in the branch past its root, %d doubled", stray,
		missed, doubled))
	local list = records(J.plan({ { -6, 0 }, { 6, 0 } }, glass), "Glass", "Through")
	records(seated, "Glass", "Seated", list)
	clean(audit(list), "seated T (two sections: no pair, nothing flagged)")
end

-- 4b. A plumb cut: a pitched member (a sloped stair guard, drawn in its glass plane) whose ends stop
-- on the vertical line through their points: abut a zero-width member running up --------------------
do
	local hGuard = Plan.STAIR_RISER + Plan.LANDING_SLAB + H -- a guard's height across its slope
	local pitch = { across = hGuard, depth = G, normal = X }
	local rise = Plan.STAIR_RISER * 10 / Plan.STAIR_TREAD -- ten studs of run at the stair's pitch
	local p0, p1 = { 0, 0, 0 }, { 0, 10, rise }
	local plumb = { abut = 0, across = UP }
	local p = J.plan({ p0, p1 }, pitch, { start = plumb, finish = plumb })
	check(count(p, "corner", "Wedge") == 2, "plumb cut: a wedge at each end of a pitched member")
	local u = unit(sub(p1, p0))
	oracle(p, p0, UP, u, X, hGuard, G, "plumb cut, the low end", 0, 10 / 2)
	oracle(p, p1, UP, mul(u, -1), X, hGuard, G, "plumb cut, the high end", 0, 10 / 2)
end

-- 5. Free ends --------------------------------------------------------------------------------
do
	local p = J.plan({ { 2, 3 }, { 9, 3 } }, glass)
	check(near(p[1].centre[1] - p[1].size[1] / 2, 2) and near(p[1].centre[1] + p[1].size[1] / 2, 9),
		"free ends stop on their points")
	local e = J.plan({ { 2, 3 }, { 9, 3 } }, glass, { start = { extend = G }, finish = { extend = -G } })
	check(near(e[1].centre[1] - e[1].size[1] / 2, 2 - G) and near(e[1].centre[1] + e[1].size[1] / 2, 9 - G),
		"extend runs past (or short of) the point")
	local res = audit(records(p))
	check(#res.offenders == 0 and res.joints.corner + res.joints.tee + res.joints["end"] == 0, "a lone run: no joints")
end

-- 6. The LED right angle on a wall (horizontal meets vertical, same depth) -----------------------
do
	local led = { across = D.GLOW_W, depth = D.DIFFUSER_T } -- face width on the wall, depth off it
	local y = -D.DIFFUSER_T / 2 -- the wall's face at plan y = 0, the strip on its south side
	local p = J.plan({ { 0, y, 3 }, { 10, y, 3 }, { 10, y, 8 } }, led)
	check(near(p[1].centre[2], y) and near(p[2].centre[2], y) and near(math.abs(p[1].y[2]), 1),
		"LED: both strips at one depth, the normal off the wall")
	check(near(p[1].centre[1] + p[1].size[1] / 2, 10 + D.GLOW_W / 2) and near(p[2].centre[3] - p[2].size[1] / 2, 3 + D.GLOW_W / 2),
		"LED: the horizontal strip runs to the vertical one's outer edge, the vertical starts on its top")
	oracle(p, { 10, y, 3 }, X, Z, Y, D.GLOW_W, D.DIFFUSER_T, "LED corner")
	clean(audit(records(p, "Neon")), "LED corner", "corner", 1)
	-- a straight vertical strip needs its normal
	local ok = pcall(J.plan, { { 0, y, 0 }, { 0, y, 5 } }, led)
	local ok2, v = pcall(J.plan, { { 0, y, 0 }, { 0, y, 5 } }, { across = D.GLOW_W, depth = D.DIFFUSER_T, normal = Y })
	check(not ok and ok2 and #v == 1, "a straight vertical strip asks for section.normal and builds with it")
end

-- 7. The gate flags deliberate faults ------------------------------------------------------------
local function moved(pieces, i, by)
	local out = table.clone(pieces)
	out[i] = table.clone(pieces[i])
	out[i].centre = add(pieces[i].centre, by)
	return out
end
local function grown(pieces, i, by)
	local out = table.clone(pieces)
	local p = table.clone(pieces[i])
	p.size = { p.size[1] + by, p.size[2], p.size[3] }
	p.centre = add(p.centre, mul(p.x, by / 2))
	out[i] = p
	return out
end
do
	local L = J.plan({ { 0, 0 }, { 10, 0 }, { 10, 8 } }, glass)
	local fault = 0.2
	flagged(audit(records(moved(L, 2, { 0, fault, 0 }))), "L, the outgoing member short by 0.2", "gap", fault)
	flagged(audit(records(grown(L, 1, fault))), "L, the through member 0.2 past the other's outer face", "plane", fault)
	flagged(audit(records(moved(L, 2, { 0, 0, fault }))), "L, the outgoing member 0.2 high", "height", fault)
	-- the old way: both members run to the centre-line point (Kit.segment, Kit.box to the corner)
	local old = {
		{ shape = "Block", role = "member", centre = { 5, 0, H / 2 }, x = X, y = UP, z = cross(X, UP), size = { 10, H, G } },
		{ shape = "Block", role = "member", centre = { 10, 4, H / 2 }, x = Y, y = UP, z = cross(Y, UP), size = { 8, H, G } },
	}
	flagged(audit(records(old)), "L to the centre-line point (the old way)", "gap", G / 2)
	-- 135 degrees, both to the centre-line point: the outer notch
	local s = math.sqrt(0.5)
	local b = { s, s, 0 }
	local old135 = {
		old[1],
		{ shape = "Block", role = "member", centre = add({ 10, 0, H / 2 }, mul(b, 4)), x = b, y = UP, z = cross(b, UP), size = { 8, H, G } },
	}
	flagged(audit(records(old135)), "135 to the centre-line point (the old way)", "gap", G / 2 * math.tan(math.rad(22.5)))
	-- two panels end to end, one 0.1 off the line (stepped) and one with a 0.1 gap
	local a1 = J.plan({ { 0, 0 }, { 10, 0 } }, glass)
	local a2 = J.plan({ { 10, 0 }, { 20, 0 } }, glass)
	local list = records(a1, "Glass", "A")
	records(moved(a2, 1, { 0, 0.1, 0 }), "Glass", "B", list)
	flagged(audit(list), "end to end, 0.1 out of plane", "plane", 0.1)
	local l2 = records(a1, "Glass", "A")
	records(moved(a2, 1, { 0.1, 0, 0 }), "Glass", "B", l2)
	flagged(audit(l2), "end to end, a 0.1 gap", "gap", 0.1)
	local l3 = records(a1, "Glass", "A")
	records(a2, "Glass", "B", l3)
	clean(audit(l3), "end to end, flush", "end", 1)
	-- the same gap filled by a mullion (another finish): met, not open
	local l4 = records(a1, "Glass", "A")
	records(moved(a2, 1, { D.MULLION, 0, 0 }), "Glass", "B", l4)
	table.insert(l4, { path = "Mullion", shape = "Block", pos = { 10 + D.MULLION / 2, 0, H / 2 }, axes = { X, Y, Z },
		size = { D.MULLION, D.MULLION_D, H }, key = "Metal" })
	local r4 = audit(l4)
	check(#r4.offenders == 0 and r4.met >= 1, "end to end across a mullion: met, no offender")
	-- the LED strips at different depths (the user's second capture)
	local led = { across = D.GLOW_W, depth = D.DIFFUSER_T }
	local y = -D.DIFFUSER_T / 2
	local p = J.plan({ { 0, y, 3 }, { 10, y, 3 }, { 10, y, 8 } }, led)
	flagged(audit(records(moved(p, 2, { 0, -0.05, 0 }), "Neon")), "LED corner, the vertical strip 0.05 prouder", "plane", 0.05)
	-- a T whose branch stops 0.2 short
	local through = J.plan({ { 0, 0 }, { 20, 0 } }, glass)
	local branch = J.plan({ { 10, 0 }, { 10, 8 } }, glass, { start = { abut = G, across = X } })
	local l5 = records(through, "Glass", "Through")
	records(moved(branch, 1, { 0, 0.2, 0 }), "Glass", "Branch", l5)
	flagged(audit(l5), "T, the branch 0.2 short", "gap", 0.2)
	-- a member shorter than JOINT_REACH (a 1-stud bay of ECLIPSE's glass lines): the neighbours past its
	-- far end are in reach too, and its far end makes no joint with the corner at its near end
	local line = { across = D.CLUB_LINE, z0 = 0, z1 = D.CLUB_LINE }
	local shortL = J.plan({ { 0, 0 }, { 1, 0 }, { 1, 8 } }, line)
	local nextRun = J.plan({ { 1, 0 }, { 7, 0 } }, line, { start = { abut = D.CLUB_LINE, across = Y } })
	local l7 = records(shortL, "Neon", "Short")
	records(nextRun, "Neon", "Next", l7)
	clean(audit(l7), "a member shorter than JOINT_REACH, then an L and an end-to-end run", "end", 1)
	-- a different family (another finish) is not paired
	local l6 = records(moved(L, 2, { 0, fault, 0 }))
	l6[2].key = "Metal"
	check(#audit(l6).offenders == 0, "members of different finishes are not paired")
	-- a T with a short arm: a sill (MULLION_D deep, MULLION high) running on past a mullion's face (a
	-- facade wing line's first bay) to end on another part (the portal glass, another finish); the
	-- same sill ending free is a stub
	local function box(path, c, size, key)
		return { path = path, shape = "Block", pos = c, axes = { X, Y, Z }, size = size, key = key or "Metal" }
	end
	local arm = 1 -- the sill's run past the mullion's centre line, under JOINT_REACH
	local sill = box("Sill", { 10 / 2, 0, D.MULLION / 2 }, { 10, D.MULLION_D, D.MULLION })
	local mullion = box("Mullion", { arm, 0, H / 2 }, { D.MULLION, D.MULLION_D, H })
	local endGlass = box("EndGlass", { -G / 2, 0, H / 2 }, { G, 4 * D.MULLION_D, H }, "Glass")
	local onGlass = audit({ sill, mullion, endGlass })
	check(#onGlass.offenders == 0 and onGlass.joints.tee >= 1, string.format(
		"a sill running on past a mullion to end on another part is a T: %d offenders, %d tees", #onGlass.offenders,
		onGlass.joints.tee))
	flagged(audit({ sill, mullion }), "the same sill ending free past the mullion is a stub", "plane",
		arm - D.MULLION / 2)
end

-- 8. Recognition: what the gate reads as a linear member ------------------------------------------
do
	local function rec(size)
		return { shape = "Block", pos = { 0, 0, 0 }, axes = { X, Y, Z }, size = size, key = "k" }
	end
	check(#J.views(rec({ 10, 0.3, 0.3 }), UP) == 1, "a rail is a bar")
	check(#J.views(rec({ 10, 0.3, H }), UP) == 2, "an upright glass panel is a run and a stack")
	check(#J.views(rec({ 4, 4, D.FINISH_T }), UP) == 0, "a floor tile is not a member")
	check(#J.views(rec({ 2, 2, 2 }), UP) == 0, "a cube is not a member")
	check(#J.views(rec({ 0.1, 0.3, 8 }), UP) == 1 and J.views(rec({ 0.1, 0.3, 8 }), UP)[1].axis == Z,
		"a vertical strip is a bar up its length")
end

-- 8b. Members apart don't meet: runs side by side, courses of a stack ------------------------------
do
	local function bar(path, c, size, key)
		return { path = path, shape = "Block", pos = c, axes = { X, Y, Z }, size = size, key = key or "Wood" }
	end
	local R = 0.3 -- a rail's section: R across, 4/3 R up (so across reads as plane, up as height)
	local function rails(dy, dz, r)
		r = r or R
		return { bar("RailA", { 5, 0, 1 }, { 10, r, r * 4 / 3 }), bar("RailB", { 15, dy, 1 + dz }, { 10, r, r * 4 / 3 }) }
	end
	local stacked = audit(rails(0, 2.1))
	check(#stacked.offenders == 0 and stacked.joints["end"] == 0 and stacked.joints.lap == 0,
		"two rails stacked 2.1 apart, end to end: not a joint (" .. #stacked.offenders .. " offenders)")
	local over = audit({ bar("RailA", { 5, 0, 1 }, { 10, R, R }), bar("RailB", { 6, 0, 3.1 }, { 10, R, R }) })
	check(#over.offenders == 0 and over.joints.lap == 0, "two rails stacked 2.1 apart over one span: not a joint")
	local touching = audit(rails(R, 0))
	check(#touching.offenders == 0 and touching.joints["end"] == 0,
		"two rails side by side, their sections touching: two runs, not a joint")
	flagged(audit(rails(0, 0.2)), "the same rail 0.2 out of line (up)", "height", 0.2)
	flagged(audit(rails(0.2, 0)), "the same rail 0.2 out of line (across)", "plane", 0.2)
	flagged(audit(rails(0, 0.1)), "the same rail 0.1 out of line (up)", "height", 0.1)
	flagged(audit(rails(0, 0.5, 0.6)), "a 0.6 rail 0.5 out of line (up)", "height", 0.5)
	-- a deck's edge bands either side of its brass line, round a corner: each course turns its corner
	-- with its own partner; the other course passing the corner is not a second joint (bands long enough
	-- to read as bars, as a deck's are, so no stack view pairs the courses across the line)
	local band, line = 0.15, 0.3
	local lo = J.plan({ { 0, 0 }, { 20, 0 }, { 20, 16 } }, { across = band, z0 = 0, z1 = 2 })
	local hi = J.plan({ { 0, 0 }, { 20, 0 }, { 20, 16 } }, { across = band, z0 = 2 + line, z1 = 4 + line })
	local courses = records(lo, "Concrete", "Lo")
	records(hi, "Concrete", "Hi", courses)
	clean(audit(courses), "two courses of bands round a corner", "corner", 2)
	-- the high course's outgoing member alone over the low course's incoming one: its end meets nothing
	-- in line, so the corner is judged (and flagged)
	local single = records({ lo[1] }, "Concrete", "Lo")
	records({ hi[2] }, "Concrete", "Hi", single)
	local alone = audit(single)
	check(#alone.offenders == 1, "a member passing above a corner with no partner in line is still judged ("
		.. #alone.offenders .. " offenders)")
	-- the LED strips with the vertical one set off the wall by more than the strips' depth: apart, but the
	-- corner has no other partner, so it is flagged (the user's second capture, past the strip's depth)
	local led = { across = D.GLOW_W, depth = D.DIFFUSER_T }
	local y = -D.DIFFUSER_T / 2
	local p = J.plan({ { 0, y, 3 }, { 10, y, 3 }, { 10, y, 8 } }, led)
	local off = 2 * D.DIFFUSER_T
	local deep = audit(records(moved(p, 2, { 0, -off, 0 }), "Neon"))
	check(#deep.offenders == 1 and deep.offenders[1].plane >= off - 1e-9, string.format(
		"LED corner, the vertical strip %.2f proud (past its depth): flagged plane %.3f, %d offenders", off,
		deep.offenders[1] and deep.offenders[1].plane or -1, #deep.offenders))
end

-- 8b2. Laps: parallel members one over the other's end are a lap only when their solids overlap -------------------
do
	local tolJ = D.JOINT_TOL
	local FAR = 1800 -- world coordinates of the Seoul roof's skin
	local TURN = 0.018 -- the pitch between two neighbouring skin plates, about their width axis
	local LEN, THICK, WIDE = 16, 0.2, 1.4 -- a plate: long enough that its length times TURN passes the clearances
	local OVER = 1 -- how far the upper plate's low end runs back over the lower plate's end
	-- a lower plate along X at the origin and an upper plate pitched TURN about Z (rising along X), whose low end's
	-- underside stands clear above the lower plate's top, OVER back from its end; both moved by at
	local function plates(clear, at)
		local c, s = math.cos(TURN), math.sin(TURN)
		local ux, uy = { c, s, 0 }, { -s, c, 0 }
		local low = { LEN / 2 - OVER, THICK / 2 + clear, 0 }
		local mid = add(low, add(mul(ux, LEN / 2), mul(uy, THICK / 2)))
		return {
			{
				path = "Low",
				shape = "Block",
				pos = table.clone(at),
				axes = { X, Y, Z },
				size = { LEN, THICK, WIDE },
				key = "Metal",
			},
			{
				path = "High",
				shape = "Block",
				pos = add(at, mid),
				axes = { ux, uy, Z },
				size = { LEN, THICK, WIDE },
				key = "Metal",
			},
		}
	end
	local function laps(res)
		local n = 0
		for _, o in res.offenders do
			if o.kind == "lap" then
				n += 1
			end
		end
		return n
	end
	local far = { FAR, FAR, FAR }
	for _, clear in { 0.035, 0.1 } do
		local res = audit(plates(clear, far))
		check(
			#res.offenders == 0 and res.joints.lap == 0,
			string.format(
				"plates %s clear, pitched %s apart, at %s studs: not a lap (%d offenders, %d laps)",
				clear,
				TURN,
				FAR,
				#res.offenders,
				res.joints.lap
			)
		)
	end
	-- run into each other by twice the tolerance: a lap, near and far
	for _, at in { { 0, 0, 0 }, far } do
		local res = audit(plates(-2 * tolJ, at))
		check(
			laps(res) == 1,
			string.format(
				"plates run %s into each other, pitched %s apart, at %s: one lap (%d)",
				2 * tolJ,
				TURN,
				at[1],
				laps(res)
			)
		)
	end
	-- touching, or within the tolerance: only touching (as members apart are), not a lap
	for _, clear in { 0, -tolJ / 2 } do
		local res = audit(plates(clear, far))
		check(
			laps(res) == 0 and res.joints.lap == 0,
			string.format(
				"plates %s clear (touching within JOINT_TOL), at %s studs: not a lap (%d)",
				clear,
				FAR,
				laps(res)
			)
		)
	end
	-- two rails on one line, one running 1 back over the other: a lap
	local R = 0.3
	local rails = {
		{ path = "RailA", shape = "Block", pos = { 5, 0, 1 }, axes = { X, Y, Z }, size = { 10, R, R }, key = "Wood" },
		{ path = "RailB", shape = "Block", pos = { 14, 0, 1 }, axes = { X, Y, Z }, size = { 10, R, R }, key = "Wood" },
	}
	local res = audit(rails)
	check(
		laps(res) == 1 and near(res.offenders[1].gap, 1, 1e-9),
		string.format(
			"two rails on one line, one running 1 back over the other: one lap, gap %.4f (%d)",
			res.offenders[1] and res.offenders[1].gap or -1,
			laps(res)
		)
	)
end

-- 8c. The gate's scope (Kit.Joint.member) ----------------------------------------------------------
do
	local function m(path, structural, material)
		return J.member({ path = path, structural = structural, material = material })
	end
	check(m("B.Envelope.GlassNorth.Mullion", true, "Metal"), "scope: a structural part")
	check(m("B.Lower.Eclipse.GlassLine.Glass", false, "Glass"), "scope: any Glass part")
	check(m("B.Lower.Eclipse.Rig.Halo.Glow", false, "Neon"), "scope: any Neon part (LED and glow strips)")
	check(m("B.Main.Hall.Desk.DeskBrassLine", false, "Metal") and m("B.Lower.Eclipse.VipBooth.CapRail", false,
		"SmoothPlastic") and m("B.Lower.Eclipse.LoungeNosings.Nosing", false, "Metal")
		and m("B.Lower.Bar.Bar.FootRail", false, "Metal") and m("B.Lower.Umbra.Walls.Skirting", false, "Slate"),
		"scope: the named trim families (Kit.Joint.TRIMS)")
	check(not m("B.Lower.Umbra.Fan_1.Blades.FanBladeEdge", false, "Wood")
		and not m("B.Main.Dining.GrillTable_1.Chair_N1.Apron", false, "Wood"),
		"scope: furniture and fittings in other finishes are out")
	check(not m("B.Lower.Umbra.Props.TableTop_1.LampFringe", false, "Foil")
		and not m("B.Lower.Bar.Props.Bottles.Glass", false, "Glass"), "scope: nothing in a Props folder")
	check(not m("B.Main.Dining.Chair.BackRail", nil, nil), "scope: a record without structural or material is out")
	-- out of scope still fills: a gap closed by a part outside the scope is met
	local function box(path, c, size, key)
		return { path = path, shape = "Block", pos = c, axes = { X, Y, Z }, size = size, key = key, material = key }
	end
	local list = {
		box("A.Glass", { 5, 0, H / 2 }, { 10, G, H }, "Glass"),
		box("B.Glass", { 15 + D.MULLION, 0, H / 2 }, { 10, G, H }, "Glass"),
		box("Post", { 10 + D.MULLION / 2, 0, H / 2 }, { D.MULLION, D.MULLION_D, H }, "Metal"),
	}
	local scoped = J.audit(list, { up = UP, skip = function(r)
		return not J.member(r)
	end })
	check(#scoped.offenders == 0 and scoped.met >= 1, "scope: a post outside the scope still fills the glass's gap")
end

-- 8d. Depth across: a shallower member dying into a deeper one's face -----------------------------
do
	local function box(path, c, size)
		return { path = path, shape = "Block", pos = c, axes = { X, Y, Z }, size = size, key = "Oak" }
	end
	-- a raft's fascia (0.65 thick, 1 tall) and a slat (1 wide, 0.7 deep) butting its inner face, undersides flush:
	-- one family by their sorted sections
	local function raft(depth)
		return audit({ box("Fascia", { 5, 0, 0.5 }, { 10, 0.65, 1 }),
			box("Slat", { 5, 4.325, depth / 2 }, { 1, 8, depth }) })
	end
	local slat = raft(0.7)
	check(#slat.offenders == 0, "a slat 0.7 deep into a fascia 1 tall, flush beneath: not one run turning ("
		.. #slat.offenders .. " offenders)")
	flagged(raft(0.85), "the same slat 0.85 deep (within JOINT_SECTION across): its centre 0.075 low", "height", 0.075)
end

-- 8e. Coplanar overlaps (Kit.Joint.coplanar) -------------------------------------------------------
do
	local tolC = D.COPLANAR_TOL
	local function box(path, c, size, key)
		return { path = path, shape = "Block", pos = c, axes = { X, Y, Z }, size = size, key = key or "Stone" }
	end
	local wall = box("Wall", { 0, 0, 5 }, { 20, 1, 10 })
	-- a sign 0.1 thick set into the wall's south face (y = -0.5), its face flush
	local flush = J.coplanar({ wall, box("Sign", { 0, -0.45, 5 }, { 4, 0.1, 2 }, "Metal") })
	check(#flush.overlaps == 1 and near(flush.overlaps[1].area, 8, 1e-6) and not flush.overlaps[1].same,
		"a sign flush in a wall face: one overlap, its area 8, two finishes (" .. #flush.overlaps .. ")")
	check(#J.coplanar({ wall, box("Sign", { 0, -0.55 - 2 * tolC, 5 }, { 4, 0.1, 2 }, "Metal") }).overlaps == 0,
		"a sign standing proud of the wall: no overlap")
	check(#J.coplanar({ wall, box("Plinth", { 0, 0, -0.5 }, { 20, 1, 1 }) }).overlaps == 0,
		"a wall standing on a plinth (faces facing each other): no overlap")
	check(#J.coplanar({ wall, box("Next", { 20, 0, 5 }, { 20, 1, 10 }) }).overlaps == 0,
		"two walls end to end (faces meeting at an edge): no overlap")
	-- a leaf buried in the wall, its top face level with the joint between two courses: the face is inside the
	-- upper course, so it can't flicker
	local lower, upper = box("Course1", { 0, 0, 2.5 }, { 20, 1, 5 }), box("Course2", { 0, 0, 7.5 }, { 20, 1, 5 })
	check(#J.coplanar({ lower, upper, box("Leaf", { 0, 0, 3 }, { 4, 0.4, 4 }, "Metal") }).overlaps == 0,
		"a leaf buried in a wall, its top level with a course joint: no overlap")
	check(#J.coplanar({ wall, box("Sign", { 0, -0.45, 5 }, { 4, 0.1, 2 }, "Metal") }, { skip = function(r)
		return r.path == "Sign"
	end }).overlaps == 0, "an exempt part is left out")
	-- signed zeros: a negated axis carries -0 components, and a face's offset can come out -0; both still meet the
	-- faces they share a plane with
	local signed = { path = "Sign", shape = "Block", pos = { 0, -0.45, 5 }, axes = { { 1, -0, -0 }, { -0, 1, -0 },
		{ -0, -0, 1 } }, size = { 4, 0.1, 2 }, key = "Metal" }
	check(#J.coplanar({ wall, signed }).overlaps == 1, "a flush sign whose axes carry -0: one overlap")
	-- two blocks east of x = 0, their undersides on z = 0 (both offsets -0: -0 times a positive x), their tops buried
	-- in a cover, their sides apart
	local one, two = box("One", { 1, 0, 0.5 }, { 2, 1, 1 }), box("Two", { 1.5, 0, 0.5 }, { 2, 0.8, 1 }, "Metal")
	local under = J.coplanar({ one, two, box("Cover", { 1, 0, 1.5 }, { 4, 1, 1 }) }).overlaps
	check(#under == 1 and near(under[1].at[3], 0, 1e-6),
		"undersides on z = 0 whose offsets are -0: one overlap, on z = 0 (" .. #under .. ")")
end

-- 8e2. Coplanar overlaps far from the origin: the gap is measured along a face's normal ----------------------------
do
	local tolC = D.COPLANAR_TOL
	local FAR = 1800 -- world coordinates of the Seoul roof's skin, where the offsets of two faces read wrong
	local TILT = 0.004 -- the angle between the two faces' normals: inside one normal key (rounded to tolC)
	local s, c = math.sin(TILT), math.cos(TILT)
	-- a plate whose top face (normal +Y) has its centre at top, and a sign over it tilted TILT about Z, the sign's top
	-- face centred at sign; each record list both ways round
	local function pair(top, sign, tilted)
		local plate = {
			path = "Plate",
			shape = "Block",
			pos = { top[1], top[2] - 0.5, top[3] },
			axes = { X, Y, Z },
			size = { 20, 1, 20 },
			key = "Stone",
		}
		local t = tilted and TILT or 0
		local ax, ay = { math.cos(t), math.sin(t), 0 }, { -math.sin(t), math.cos(t), 0 }
		local hy = 0.05
		local sgn = {
			path = "Sign",
			shape = "Block",
			pos = { sign[1] - ay[1] * hy, sign[2] - ay[2] * hy, sign[3] - ay[3] * hy },
			axes = { ax, ay, Z },
			size = { 4, 2 * hy, 2 },
			key = "Metal",
		}
		return #J.coplanar({ plate, sgn }).overlaps, #J.coplanar({ sgn, plate }).overlaps, ay
	end
	local function offset(n, p)
		return n[1] * p[1] + n[2] * p[2] + n[3] * p[3]
	end
	-- a sign gap above the plate, at the x where its tilted offset equals the plate's: the two faces' own offsets
	-- agree within tolC though the faces stand gap apart
	local function apart(gap)
		local y = FAR
		local x = (c * (y + gap) - y) / s
		local sign = { x, y + gap, FAR }
		local a, b, ay = pair({ x, y, FAR }, sign, true)
		local same = math.abs(offset(ay, sign) - y) <= tolC
		return a, b, same
	end
	for _, gap in { 0.16, 0.9 } do
		local a, b, same = apart(gap)
		local what = string.format("a sign %s over a plate at %s studs, normals %s apart", gap, FAR, TILT)
		check(
			same and a == 0 and b == 0,
			what .. ", the faces' own offsets within COPLANAR_TOL: no overlap (" .. a .. ", " .. b .. ")"
		)
	end
	local a, b = pair({ FAR, FAR, FAR }, { FAR, FAR, FAR })
	check(a == 1 and b == 1, "a sign flush in a plate at " .. FAR .. " studs: one overlap (" .. a .. ", " .. b .. ")")
	-- the tilted sign flush at its centre, near the origin (where its offset and the plate's agree): its face within
	-- tolC of the plate's plane across the overlap
	a, b = pair({ 0, 1, 0 }, { 0, 1, 0 }, true)
	check(
		a == 1 and b == 1,
		"a sign flush in a plate, normals " .. TILT .. " apart: one overlap (" .. a .. ", " .. b .. ")"
	)
end

-- 8f. Working swing doors: no pairing or face check across a door's boundary ----------------------
do
	local led = { across = D.GLOW_W, depth = D.DIFFUSER_T }
	local y = -D.DIFFUSER_T / 2
	local p = J.plan({ { 0, y, 3 }, { 10, y, 3 }, { 10, y, 8 } }, led)
	local list = records(J.plan({ { 0, y, 3 }, { 10, y, 3 }, { 10, y, 8 } }, led), "Neon")
	local fault = records(moved(p, 2, { 0, 0.2, 0 }), "Neon")
	fault[2].door = "Leaf"
	local across = audit(fault)
	check(#across.offenders == 0 and across.joints.corner == 0,
		"a strip on a swing door's leaf and one off it: not paired (the leaf is built parked open)")
	fault[1].door = "Leaf"
	local same = audit(fault)
	check(#same.offenders == 1, "both strips on the same leaf: still paired, the fault flagged (" .. #same.offenders .. ")")
	list[1].door, list[2].door = "Leaf", "Leaf"
	clean(audit(list), "a leaf's own corner, joined: clean", "corner", 1)
	local wall = { path = "Wall", shape = "Block", pos = { 0, 0, 5 }, axes = { X, Y, Z }, size = { 20, 1, 10 }, key = "Stone" }
	local sign = { path = "Sign", shape = "Block", pos = { 0, -0.45, 5 }, axes = { X, Y, Z }, size = { 4, 0.1, 2 },
		key = "Metal", door = "Leaf" }
	check(#J.coplanar({ wall, sign }).overlaps == 0, "faces across a swing door's boundary are not compared")
end

-- 8g. One verdict on any building frame, and through Studio's float32 (Kit.Joint.rounding) ------------------------
-- Designed values set exactly on a bound, built in plan terms and set on the world as the Building is: on the unturned
-- frame and on the move's turned one (Kit.Building's fields; world (x', y0 + z, -y') for x', y' the plate point turned
-- by yaw about the plate point onto the site point), each read as given and rounded through float32 as Studio keeps a
-- part. The four readings give one verdict.
do
	local IDENTITY = table.freeze({ plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = 0 })
	local TURNED =
		table.freeze({ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 })
	local F32 = buffer.create(4)
	local function f32(x)
		buffer.writef32(F32, 0, x)
		return buffer.readf32(F32, 0)
	end
	local function as(v, rounded)
		return rounded and { f32(v[1]), f32(v[2]), f32(v[3]) } or v
	end
	-- a plan record's world record on frame f
	local function onFrame(r, f, rounded)
		local c, s = math.cos(math.rad(f.yaw)), math.sin(math.rad(f.yaw))
		local function vector(v)
			return { c * v[1] - s * v[2], v[3], -(s * v[1] + c * v[2]) }
		end
		local x, y = r.pos[1] - f.plateX, r.pos[2] - f.plateY
		local pos = { f.siteX + c * x - s * y, f.y0 + r.pos[3], -(f.siteY + s * x + c * y) }
		local axes = {}
		for i, a in r.axes do
			axes[i] = as(vector(a), rounded)
		end
		return {
			path = r.path,
			shape = r.shape,
			pos = as(pos, rounded),
			axes = axes,
			size = as(r.size, rounded),
			key = r.key,
		}
	end
	local WORLD_UP = { 0, 1, 0 }
	-- what the gate reports for a plan record list on frame f: the coplanar pairs, and the joint counts and offenders
	local function verdict(list, f, rounded)
		local world = {}
		for i, r in list do
			world[i] = onFrame(r, f, rounded)
		end
		local shared = {}
		for _, o in J.coplanar(world).overlaps do
			table.insert(shared, o.a < o.b and (o.a .. "|" .. o.b) or (o.b .. "|" .. o.a))
		end
		table.sort(shared)
		local res = J.audit(world, { up = WORLD_UP })
		local j = res.joints
		return string.format(
			"coplanar [%s] members %d families %d corner %d tee %d end %d lap %d met %d offenders %d",
			table.concat(shared, ", "),
			res.members,
			res.families,
			j.corner,
			j.tee,
			j["end"],
			j.lap,
			res.met,
			#res.offenders
		)
	end
	local function box(path, c, size, key)
		return { path = path, shape = "Block", pos = c, axes = { X, Y, Z }, size = size, key = key }
	end
	-- each fixture's verdict on the unturned frame as given, and every other reading's against it
	local function oneVerdict(list, what)
		local ref = verdict(list, IDENTITY, false)
		for _, case in
			{
				{ IDENTITY, true, "unturned, float32" },
				{ TURNED, false, "turned" },
				{ TURNED, true, "turned, float32" },
			}
		do
			local got = verdict(list, case[1], case[2])
			check(
				got == ref,
				what .. ", " .. case[3] .. ": " .. got .. (got == ref and "" or (" (unturned: " .. ref .. ")"))
			)
		end
		return ref
	end
	-- a buried-face probe on a part's side face: glass and the mullions through it stand on a ledge that ends at the
	-- glass line, so the probe under each mullion's shared underside lies on the ledge's end face; a head buries their
	-- tops. A south facade line's run of bays (its plan x, mullions a bay apart), where the turn rounds some probes off
	-- the face and some onto it
	local zG, hG, line, x0, x1, bay = 20, 3, 3, 60, 150, 6
	local facade = {
		box("Ledge", { (x0 + x1) / 2, line / 2, zG - 0.1 }, { x1 - x0, line, 0.2 }, "Stone"),
		box("Glass", { (x0 + x1) / 2, line, zG + hG / 2 }, { x1 - x0, D.GLASS_T, hG }, "Glass"),
		box("Head", { (x0 + x1) / 2, line, zG + hG + D.MULLION / 2 }, { x1 - x0, D.MULLION_D, D.MULLION }, "Metal"),
	}
	for x = x0 + bay / 2, x1, bay do
		table.insert(facade, box("Mullion_" .. x, { x, line, zG + hG / 2 }, { D.MULLION, D.MULLION_D, hG }, "Metal"))
	end
	local probe = oneVerdict(facade, "glass and mullion undersides over a ledge's end face")
	check(
		string.find(probe, "coplanar [] ", 1, true) ~= nil,
		"their shared undersides are buried: no overlap (" .. probe .. ")"
	)
	-- two faces COPLANAR_TOL apart: a sign standing in a plate, its top that far proud of the plate's
	local tolC, zS = D.COPLANAR_TOL, 0.2
	local proud = oneVerdict({
		box("Plate", { 0, 0, 0.5 }, { 10, 10, 1 }, "Stone"),
		box("Sign", { 0, 0, (zS + 1 + tolC) / 2 }, { 2, 2, 1 + tolC - zS }, "Metal"),
	}, "a sign's top COPLANAR_TOL proud of a plate's")
	check(
		string.find(proud, "coplanar [Plate|Sign] ", 1, true) ~= nil,
		"one plane within COPLANAR_TOL: one overlap (" .. proud .. ")"
	)
	-- ends JOINT_REACH off: a ring of bands 2 JOINT_REACH wide, the south and north running the room's width and the
	-- west and east between them, so each long band runs JOINT_REACH past a short band's centre line and each short
	-- band stops JOINT_REACH short of a long band's
	local w, room, hB = 2 * D.JOINT_REACH, 40, 0.5
	local ring = oneVerdict({
		box("BandS", { room / 2, w / 2, hB / 2 }, { room, w, hB }, "Lacquer"),
		box("BandN", { room / 2, room - w / 2, hB / 2 }, { room, w, hB }, "Lacquer"),
		box("BandW", { w / 2, room / 2, hB / 2 }, { w, room - 2 * w, hB }, "Lacquer"),
		box("BandE", { room - w / 2, room / 2, hB / 2 }, { w, room - 2 * w, hB }, "Lacquer"),
	}, "a ring of bands, ends JOINT_REACH off")
	check(string.find(ring, "members 4 ", 1, true) ~= nil, "the four bands are members (" .. ring .. ")")
end

-- 9. Kit's joint values are otherwise unchanged (the helper is opt-in) -----------------------------
-- the Kit sections the base-Kit guard compares: the values the joint helper can affect
local GUARDED = { "Detail", "Joint" }
-- values changed on purpose, each with its DECISIONS row
local CHANGED = {
	["Kit.Detail.INLAY_STEP"] = "COPLANAR_SET: an inlay or a top's ring stands past COPLANAR_TOL (DECISIONS 5j-40)",
	["Kit.Detail.FLASH_MAX_RATE"] = "removed: no reader once ECLIPSE's lasers run on the engine (brief 55 item 28)",
	["Kit.Detail.FLASH_CAP_RATE"] = "20 a second for every laser and lamp (brief 76 items 5, 8, 18; DECISIONS brief 76)",
	["Kit.Detail.HEAD_PAN_SPEED"] = "180 degrees a second, 1.5 times the heads' pan (brief 85 item 10; DECISIONS brief 85)",
	["Kit.Detail.HEAD_TILT_SPEED"] = "135 degrees a second, 1.5 times the heads' tilt (brief 85 item 10; DECISIONS brief 85)",
}
-- A table key (a Palette entry keying Kit.Food.Models.Banchan.Kind, say) is a different object in each load, so it
-- matches the other Kit's one key whose contents are deep-equal; none or several is a difference, named by content.
local function deepEq(x, y)
	if type(x) ~= type(y) then
		return false
	end
	if type(x) == "function" then
		return true -- code: compared by the snapshots in Studio
	end
	if type(x) ~= "table" then
		return x == y or (type(x) == "number" and x ~= x and y ~= y)
	end
	if x == y then
		return true
	end
	local nx, ny = 0, 0
	for _ in y do
		ny += 1
	end
	for k, v in x do
		nx += 1
		if type(k) == "table" then
			local found, other = 0, nil
			for k2, v2 in y do
				if type(k2) == "table" and deepEq(k, k2) then
					found += 1
					other = v2
				end
			end
			if found ~= 1 or not deepEq(v, other) then
				return false
			end
		elseif not deepEq(v, y[k]) then
			return false
		end
	end
	return nx == ny
end
local function keyMatches(k, t)
	local found = {}
	for k2 in t do
		if type(k2) == "table" and deepEq(k, k2) then
			table.insert(found, k2)
		end
	end
	return found
end
local function keyName(k)
	if type(k) ~= "table" then
		return tostring(k)
	end
	local mt = getmetatable(k)
	if mt ~= nil and mt.__tostring ~= nil then
		return tostring(k)
	end
	local parts = {}
	for kk, vv in k do
		table.insert(parts, keyName(kk) .. "=" .. keyName(vv))
	end
	table.sort(parts)
	return "{" .. table.concat(parts, ", ") .. "}"
end
-- the paths of the base Kit's values in the named sections that differ in the Kit under test (values it adds are not
-- compared)
local function compareKits(base, kit, changed, sections)
	local diffs = {}
	local function same(a, b, path, seen)
		if type(a) ~= type(b) then
			if not changed[path] then -- a value removed or retyped on purpose is listed in changed too
				table.insert(diffs, path)
			end
			return
		end
		if type(a) == "table" then
			if seen[a] then
				return
			end
			seen[a] = true
			for k, v in a do
				if type(k) == "table" then
					local mine, theirs = keyMatches(k, a), keyMatches(k, b)
					local keyPath = path .. "." .. keyName(k)
					if #mine ~= 1 or #theirs ~= 1 then
						table.insert(diffs, keyPath)
					else
						same(v, b[theirs[1]], keyPath, seen)
					end
				else
					same(v, b[k], path .. "." .. tostring(k), seen)
				end
			end
		elseif type(a) == "function" then
			return -- code: compared by the snapshots in Studio
		elseif a ~= b and not (type(a) == "number" and a ~= a and b ~= b) and not changed[path] then
			table.insert(diffs, path)
		end
	end
	for _, k in sections do
		same(base[k], kit[k], "Kit." .. k, {})
	end
	return diffs
end

-- the comparison's own checks, on small Kits keyed by table entries the way Banchan.Kind is
do
	local palette = "local P = { Red = { Enum.Material.SmoothPlastic, Color3.fromRGB(190, 70, 40) }, "
		.. "Green = { Enum.Material.SmoothPlastic, Color3.fromRGB(110, 150, 70) } }\n"
	local function synth(kind)
		return load(palette .. "return { Palette = P, Kind = " .. kind .. " }", "KitSelfTest")
	end
	local equal = '{ [P.Red] = "leaf", [P.Green] = "heap" }'
	local sections = { "Palette", "Kind" }
	local d = compareKits(synth(equal), synth(equal), {}, sections)
	check(#d == 0, "compare: two loads of equal table-keyed data match (" .. #d .. " differ)")
	d = compareKits(synth(equal), synth('{ [P.Red] = "cube", [P.Green] = "heap" }'), {}, sections)
	check(#d == 1 and string.find(d[1], "table: ", 1, true) == nil,
		"compare: a changed value under a table key differs, by a content path (" .. table.concat(d, ", ") .. ")")
	d = compareKits(synth(equal), synth('{ [P.Red] = "leaf" }'), {}, sections)
	check(#d == 1, "compare: a table key on one side only differs (" .. table.concat(d, ", ") .. ")")
end

-- the guard's scope, on small Kits with a guarded section each and one outside them
do
	local function synth(detail, joint, celeb)
		return load(string.format("return { Detail = { STEP = %s }, Joint = { GAP = %s }, Celeb = { CAP = %s } }",
			detail, joint, celeb), "KitScopeTest")
	end
	local base = synth("1", "2", "3")
	local d = compareKits(base, synth("5", "2", "3"), {}, GUARDED)
	check(#d == 1, "compare: a changed Kit.Detail value differs (" .. table.concat(d, ", ") .. ")")
	d = compareKits(base, synth("1", "5", "3"), {}, GUARDED)
	check(#d == 1, "compare: a changed Kit.Joint value differs (" .. table.concat(d, ", ") .. ")")
	d = compareKits(base, synth("1", "2", "5"), {}, GUARDED)
	check(#d == 0, "compare: a changed Kit.Celeb value is outside the guard (" .. #d .. " differ)")
end

if baseSrc then
	local Base = load(baseSrc, "KitBase", Plan)
	local diffs = compareKits(Base, Kit, CHANGED, GUARDED)
	local added = {}
	for k in Kit.Detail do
		if Base.Detail[k] == nil then
			table.insert(added, k)
		end
	end
	table.sort(added)
	check(#diffs == 0, "every Kit.Detail and Kit.Joint value of the base Kit is unchanged (" .. #diffs .. " differ" ..
		(#diffs > 0 and (": " .. table.concat(diffs, ", ")) or "") .. "); new Detail: " .. table.concat(added, ", "))
end

print(string.format("%d checks, %d failures", checks, #failures))
if #failures > 0 then
	error("FAILED: " .. table.concat(failures, "; "))
end
print("ALL PASS")
