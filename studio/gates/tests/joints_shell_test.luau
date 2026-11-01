-- Offline tests of phase 5j's shell joint fixes (the survey's G1-G4, G8 and G9: the stair's glass
-- guards, the void balustrade and the facade bays), on plain numbers: no Roblox runtime. Plan.luau,
-- Kit.luau, Build/Facade.luau and Build/Stair.luau are passed in as source text and loaded in a shim
-- environment (plain stand-ins for script, require, Color3, Enum, Vector3, CFrame and Instance), so
-- the constructors run as written. Run from the repo root:
--   luau studio/gates/tests/joints_shell_test.luau -a "$(cat studio/build/Plan.luau)" \
--     "$(python3 studio/gates/kit_source.py)" "$(cat studio/build/Build/Facade.luau)" "$(cat studio/build/Build/Stair.luau)" \
--     "$(git show cc8efee:studio/build/Build/Facade.luau)" "$(git show cc8efee:studio/build/Build/Stair.luau)"
-- The last two (the constructors before the fixes) give the "before" numbers each fix is checked
-- against; without them only the "after" checks run.
-- Checks:
--   1. the pure run specs (Stair.guardRuns, Stair.voidRailPoints with Facade.balustradeRuns,
--      Facade.bayRuns) fed to Kit.Joint.plan and then Kit.Joint.audit: 0 offenders;
--   2. the constructors (Stair.stair, Facade.facadeBays) built under the shims and read back as the
--      joints gate reads parts (world frame, Material and Color): 0 offenders after, the survey's
--      offenders before;
--   3. the survey's numbers per offender, before and after, and part counts;
--   4. footprints, before against after: only the joints move (the changed parts listed are the
--      snapshot rows to expect).
-- Prints one line per check and "ALL PASS" or the failures; errors on a failure.
local planSrc, kitSrc, facadeSrc, stairSrc, oldFacadeSrc, oldStairSrc = ...
assert(planSrc and kitSrc and facadeSrc and stairSrc, "pass Plan, Kit, Facade and Stair source (see the header)")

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
local Enum = enumProxy("Enum")

local V3
V3 = {
	__index = function(v, k)
		if k == "Magnitude" then
			return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		elseif k == "Unit" then
			local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
			return V3.new(v.X / m, v.Y / m, v.Z / m)
		elseif k == "Cross" then
			return function(a, b)
				return V3.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
			end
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
	__div = function(a, b)
		return V3.new(a.X / b, a.Y / b, a.Z / b)
	end,
}
function V3.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end

-- CFrame: a rotation R (rows) and a position p. Angles is Roblox's XYZ order (Rx * Ry * Rz).
local CF = {}
local function mat(a, b)
	local r = {}
	for i = 1, 3 do
		r[i] = {}
		for j = 1, 3 do
			r[i][j] = a[i][1] * b[1][j] + a[i][2] * b[2][j] + a[i][3] * b[3][j]
		end
	end
	return r
end
local function cf(R, p)
	return setmetatable({ R = R, p = p }, CF)
end
local I3 = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }
CF.__index = function(c, k)
	if k == "Position" then
		return V3.new(c.p[1], c.p[2], c.p[3])
	elseif k == "XVector" then
		return V3.new(c.R[1][1], c.R[2][1], c.R[3][1])
	elseif k == "YVector" then
		return V3.new(c.R[1][2], c.R[2][2], c.R[3][2])
	elseif k == "ZVector" then
		return V3.new(c.R[1][3], c.R[2][3], c.R[3][3])
	end
	return nil
end
CF.__mul = function(a, b)
	local R = a.R
	local q = { b.p[1], b.p[2], b.p[3] }
	local p = {}
	for i = 1, 3 do
		p[i] = a.p[i] + R[i][1] * q[1] + R[i][2] * q[2] + R[i][3] * q[3]
	end
	return cf(mat(a.R, b.R), p)
end
local CFrame = {
	new = function(x, y, z)
		if type(x) == "table" then
			return cf(I3, { x.X, x.Y, x.Z })
		end
		return cf(I3, { x or 0, y or 0, z or 0 })
	end,
	Angles = function(rx, ry, rz)
		local cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
		local Rx = { { 1, 0, 0 }, { 0, cx, -sx }, { 0, sx, cx } }
		local Ry = { { cy, 0, sy }, { 0, 1, 0 }, { -sy, 0, cy } }
		local Rz = { { cz, -sz, 0 }, { sz, cz, 0 }, { 0, 0, 1 } }
		return cf(mat(mat(Rx, Ry), Rz), { 0, 0, 0 })
	end,
	fromMatrix = function(pos, X, Y)
		local Z = X:Cross(Y).Unit
		return cf({ { X.X, Y.X, Z.X }, { X.Y, Y.Y, Z.Y }, { X.Z, Y.Z, Z.Z } }, { pos.X, pos.Y, pos.Z })
	end,
}

-- Instances: plain tables with a parent, children and attributes.
local methods = {}
local InstMT = {
	__index = function(t, k)
		if k == "Parent" then
			return rawget(t, "_parent")
		end
		return methods[k]
	end,
	__newindex = function(t, k, v)
		if k == "Parent" then
			local old = rawget(t, "_parent")
			if old then
				local list = rawget(old, "_children")
				table.remove(list, table.find(list, t))
			end
			rawset(t, "_parent", v)
			if v then
				table.insert(rawget(v, "_children"), t)
			end
		else
			rawset(t, k, v)
		end
	end,
}
function methods.IsA(self, c)
	if c == "BasePart" then
		return self.ClassName == "Part" or self.ClassName == "WedgePart"
	end
	return self.ClassName == c
end
function methods.GetChildren(self)
	return table.clone(rawget(self, "_children"))
end
function methods.GetDescendants(self)
	local out = {}
	local function walk(o)
		for _, ch in rawget(o, "_children") do
			table.insert(out, ch)
			walk(ch)
		end
	end
	walk(self)
	return out
end
function methods.GetFullName(self)
	local p = rawget(self, "_parent")
	return p and (p:GetFullName() .. "." .. self.Name) or self.Name
end
function methods.SetAttribute(self, k, v)
	rawget(self, "_attrs")[k] = v
end
function methods.GetAttribute(self, k)
	return rawget(self, "_attrs")[k]
end
function methods.FindFirstChild(self, name)
	for _, ch in rawget(self, "_children") do
		if ch.Name == name then
			return ch
		end
	end
	return nil
end
function methods.Destroy(self)
	self.Parent = nil
end
local Instance = {
	new = function(class)
		local o = setmetatable({ _children = {}, _attrs = {} }, InstMT)
		o.ClassName = class
		o.Name = class
		if class == "Part" then
			o.Shape = Enum.PartType.Block
		end
		return o
	end,
}

local function load(src, name, mods)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan", Facade = "Facade", Parent = { Kit = "Kit" } } },
		require = function(key)
			return assert(mods[key], "shim require: no module " .. tostring(key))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
		},
		Enum = Enum,
		Vector3 = { new = V3.new, xAxis = V3.new(1, 0, 0), yAxis = V3.new(0, 1, 0), zAxis = V3.new(0, 0, 1) },
		CFrame = CFrame,
		Instance = Instance,
		task = { wait = function() end },
		game = { GetService = function() error("shim: no services offline") end },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end

local mods = {}
mods.Plan = load(planSrc, "Plan", mods)
mods.Kit = load(kitSrc, "Kit", mods)
mods.Facade = load(facadeSrc, "Facade", mods)
local Stair = load(stairSrc, "Stair", mods)
local Facade, Kit, Plan = mods.Facade, mods.Kit, mods.Plan
local J, D = Kit.Joint, Kit.Detail
local old
if oldFacadeSrc and oldStairSrc then
	local m = { Plan = mods.Plan, Kit = mods.Kit }
	m.Facade = load(oldFacadeSrc, "FacadeBefore", m)
	old = { Facade = m.Facade, Stair = load(oldStairSrc, "StairBefore", m) }
end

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
	return math.abs(a - b) <= (eps or 1e-6)
end
local function dot(a, b)
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end
local function sub(a, b)
	return { a[1] - b[1], a[2] - b[2], a[3] - b[3] }
end

-- records, as the joints gate builds them
local function colour(c)
	return string.format("%02x%02x%02x", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5),
		math.floor(c.B * 255 + 0.5))
end
local function keyOf(material, color)
	return tostring(material) .. " " .. colour(color)
end
-- the run specs through the planner, in plan coordinates
local function planRecords(runs, list)
	list = list or {}
	for _, r in runs do
		for i, p in J.plan(r.points, r.section, r.opts) do
			table.insert(list, { path = r.name .. "." .. p.role .. i, shape = p.shape, pos = p.centre,
				axes = { p.x, p.y, p.z }, size = p.size, key = keyOf(r.finish[1], r.finish[2]) })
		end
	end
	return list
end
local function vec(v)
	return { v.X, v.Y, v.Z }
end
-- built parts under root, in the world frame (as studio/gates/joints.luau)
local function partRecords(root, list)
	list = list or {}
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") and (p.Transparency or 0) < 1 then
			local shape = p.ClassName == "WedgePart" and "Wedge" or "Block"
			local c = p.CFrame
			table.insert(list, { path = p:GetFullName(), shape = shape, pos = vec(c.Position),
				axes = { vec(c.XVector), vec(c.YVector), vec(c.ZVector) }, size = vec(p.Size),
				key = keyOf(p.Material, p.Color), part = p })
		end
	end
	return list
end
local WORLD_UP = { 0, 1, 0 }
local function world(x, y, z)
	return { x, Kit.Y0 + z, -y }
end

local function summary(res)
	local j = res.joints
	return string.format("%d members, joints corner %d tee %d end %d lap %d, met %d, %d offenders", res.members,
		j.corner, j.tee, j["end"], j.lap, res.met, #res.offenders)
end
local function listOffenders(res, label)
	for _, o in res.offenders do
		print(string.format("  %s: %s gap %.3f plane %.3f height %.3f | %s | %s", label, o.kind, o.gap, o.plane, o.height,
			o.a, o.b))
	end
end
-- the offender between paths matching pa and pb (Lua patterns), or nil
local function offender(res, pa, pb)
	for _, o in res.offenders do
		if (string.find(o.a, pa) and string.find(o.b, pb)) or (string.find(o.a, pb) and string.find(o.b, pa)) then
			return o
		end
	end
	return nil
end

local function partCount(root)
	local n = 0
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") then
			n += 1
		end
	end
	return n
end
local function locked(root)
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") and not (p:GetAttribute(Kit.STRUCTURAL) == true and p.Locked and p.Anchored) then
			return false
		end
	end
	return true
end

local function newRoot()
	local r = Instance.new("Folder")
	r.Name = "Root"
	return r
end
-- world -> plan (Kit.world inverted)
local function plan(v)
	return { v[1], -v[3], v[2] - Kit.Y0 }
end
-- a record's solid's vertices, in plan coordinates (a wedge has no vertex at its top front)
local function vertices(r)
	local out = {}
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				if not (r.shape == "Wedge" and sy > 0 and sz < 0) then
					local v = { r.pos[1], r.pos[2], r.pos[3] }
					for k, sg in { sx, sy, sz } do
						for c = 1, 3 do
							v[c] += sg * r.axes[k][c] * r.size[k] / 2
						end
					end
					table.insert(out, plan(v))
				end
			end
		end
	end
	return out
end
local function named(recs, pattern)
	local out = {}
	for _, r in recs do
		if string.find(r.path, pattern) then
			table.insert(out, r)
		end
	end
	return out
end
-- plan-area overlap of two records' bounding boxes (the balustrade's pieces are all square to plan)
local function overlapArea(a, b)
	local function box(r)
		local lo, hi = { math.huge, math.huge }, { -math.huge, -math.huge }
		for _, v in vertices(r) do
			for c = 1, 2 do
				lo[c], hi[c] = math.min(lo[c], v[c]), math.max(hi[c], v[c])
			end
		end
		return lo, hi
	end
	local la, ha = box(a)
	local lb, hb = box(b)
	local w = math.min(ha[1], hb[1]) - math.max(la[1], lb[1])
	local h = math.min(ha[2], hb[2]) - math.max(la[2], lb[2])
	return (w > 1e-9 and h > 1e-9) and w * h or 0
end
-- Footprints, before against after: every block part's plan-and-height box (wedges are the new
-- corner pieces). Parts whose box is unchanged pair off; each remaining part is paired with the
-- remaining part of its name (the model path less sub-models) it overlaps most. Returns the changed
-- pairs { name, d = the six bound shifts (x0, y0, z0, x1, y1, z1) } and the unpaired parts' names.
local function bounds(r)
	local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for _, v in vertices(r) do
		for c = 1, 3 do
			lo[c], hi[c] = math.min(lo[c], v[c]), math.max(hi[c], v[c])
		end
	end
	return { lo[1], lo[2], lo[3], hi[1], hi[2], hi[3] }
end
local function footprintChanges(before, after, nameOf)
	local function blocks(rs)
		local out = {}
		for _, r in rs do
			if r.shape == "Block" then
				table.insert(out, { name = nameOf(r.path), b = bounds(r) })
			end
		end
		return out
	end
	local function same(a, b)
		for k = 1, 6 do
			if math.abs(a[k] - b[k]) > 1e-6 then
				return false
			end
		end
		return true
	end
	local olds, news = blocks(before), blocks(after)
	local used = {}
	local left = {}
	for _, n in news do
		local hit = false
		for j, o in olds do
			if not used[j] and o.name == n.name and same(o.b, n.b) then
				used[j], hit = true, true
				break
			end
		end
		if not hit then
			table.insert(left, n)
		end
	end
	local changed, unpaired = {}, {}
	for _, n in left do
		local best, bj = 0, nil
		for j, o in olds do
			if not used[j] and o.name == n.name then
				local v = 1
				for c = 1, 3 do
					v *= math.max(0, math.min(n.b[c + 3], o.b[c + 3]) - math.max(n.b[c], o.b[c]))
				end
				if v > best then
					best, bj = v, j
				end
			end
		end
		if bj then
			used[bj] = true
			local d = {}
			for k = 1, 6 do
				d[k] = n.b[k] - olds[bj].b[k]
			end
			table.insert(changed, { name = n.name, d = d })
		else
			table.insert(unpaired, "new " .. n.name)
		end
	end
	for j, o in olds do
		if not used[j] then
			table.insert(unpaired, "old " .. o.name)
		end
	end
	return changed, unpaired
end
-- the changed pairs by name: count and the distinct bound shifts
local function changeSummary(changed)
	local byName, names = {}, {}
	for _, c in changed do
		local key = string.gsub(c.name, "_[%d%.]+$", "_*")
		if not byName[key] then
			byName[key] = { n = 0, shifts = {} }
			table.insert(names, key)
		end
		local e = byName[key]
		e.n += 1
		local sh = {}
		for k, v in c.d do
			if math.abs(v) > 1e-6 then
				table.insert(sh, string.format("%s%+.3f", ({ "x0", "y0", "z0", "x1", "y1", "z1" })[k], v))
			end
		end
		e.shifts[table.concat(sh, " ")] = true
	end
	table.sort(names)
	local lines = {}
	for _, k in names do
		local sh = {}
		for t in byName[k].shifts do
			table.insert(sh, "[" .. t .. "]")
		end
		table.sort(sh)
		table.insert(lines, string.format("    %-34s %3d  %s", k, byName[k].n, table.concat(sh, " ")))
	end
	return lines, byName
end
local TOL = D.JOINT_TOL
local zM, zL = Plan.Z_MAIN, Plan.Z_LANDING
local g = D.GLASS_T

-- 1. The stair: guards and the void balustrade ------------------------------------------------------
local SLOPED = { "WestFlightOuter", "WestFlightInner", "EastFlightInner", "EastFlightOuter" }
do
	-- 1a. the pure specs, through the planner and the gate's geometry
	local runs = Stair.guardRuns()
	local pure = planRecords(runs)
	planRecords(Facade.balustradeRuns(Stair.voidRailPoints(), zM, zM + Plan.BALUSTRADE_H), pure)
	local res = J.audit(pure, { up = J.UP })
	print("stair, pure specs: " .. summary(res))
	listOffenders(res, "pure")
	check(#res.offenders == 0 and res.joints.corner == 10, "stair specs: every joint meets")
	local names = {}
	for _, r in runs do
		names[r.name] = r
	end
	check(names.WestFlightOuter and names.WestFlightInnerEnd and names.EastFlightInnerLanding and names.Landing
		and names.SlotWest and names.SlotEast and #runs == 9,
		"Stair.guardRuns: the four sloped guards, the west inner guard's end, the east inner guard's level start, "
		.. "the landing U and the slots")

	-- 1b. the constructor as built, read back as the gate reads parts
	local root = newRoot()
	Stair.stair(root, "MonolithicStair")
	local recs = partRecords(root)
	local built = J.audit(recs, { up = WORLD_UP })
	print("stair, built: " .. summary(built) .. ", " .. partCount(root) .. " parts")
	listOffenders(built, "built")
	check(#built.offenders == 0, "stair as built: every joint meets")
	local guardParts = #named(recs, "%.Guards%.") + #named(recs, "%.VoidBalustrade%.")
	check(guardParts == #pure, string.format("stair as built: its guards and balustrade are the specs' %d pieces (%d)",
		#pure, guardParts))
	check(locked(root), "stair as built: every part structural, locked and anchored (Kit.structural)")

	-- a guard's parts: its member and its corner pieces (the plumb cuts' wedges)
	local function guard(rs, n)
		local out = named(rs, "%.Guards%." .. n .. "$")
		for _, r in named(rs, "%.Guards%." .. n .. "Corner$") do
			table.insert(out, r)
		end
		return out
	end
	-- a sloped guard's ends: how far its farthest point lies past (or short of) each declared end y,
	-- and the top and bottom of its solid on that end's vertical line
	local function lean(rs, ya, yb)
		local vs = {}
		for _, r in rs do
			for _, v in vertices(r) do
				table.insert(vs, v)
			end
		end
		local worstLean, ends = 0, {}
		for e, y in { ya, yb } do
			local ext = vs[1][2]
			for _, v in vs do
				ext = e == 1 and math.min(ext, v[2]) or math.max(ext, v[2])
			end
			worstLean = math.max(worstLean, math.abs(ext - y))
			local top, bot = -math.huge, math.huge
			for _, v in vs do
				if math.abs(v[2] - y) <= TOL then
					top, bot = math.max(top, v[3]), math.min(bot, v[3])
				end
			end
			ends[e] = { top = top, bot = bot }
		end
		return worstLean, ends
	end
	-- the y of a solid's highest point (the farthest along y, among equals)
	local function topY(rs)
		local best, y = -math.huge, -math.huge
		for _, r in rs do
			for _, v in vertices(r) do
				if v[3] > best + TOL then
					best, y = v[3], v[2]
				elseif math.abs(v[3] - best) <= TOL then
					best, y = math.max(best, v[3]), math.max(y, v[2])
				end
			end
		end
		return y, best
	end
	local oldRecs, oldRoot
	if old then
		oldRoot = newRoot()
		old.Stair.stair(oldRoot, "MonolithicStair")
		oldRecs = partRecords(oldRoot)
		local before = J.audit(oldRecs, { up = WORLD_UP })
		print("stair, before: " .. summary(before) .. ", " .. partCount(oldRoot) .. " parts")
		listOffenders(before, "before")
		print(string.format("part count: stair %d -> %d (%+d)", partCount(oldRoot), partCount(root),
			partCount(root) - partCount(oldRoot)))
		check(partCount(root) - partCount(oldRoot) == 2 * #SLOPED + 2, "stair: two wedges more per sloped guard (the "
			.. "plumb cuts), the west inner guard's end and the east inner guard's level start, nothing else")
		-- G4: the void balustrade's glass at its corners
		local function rail(res, a, b)
			return offender(res, "VoidBalustrade%." .. a .. "%.Glass", "VoidBalustrade%." .. b .. "%.Glass")
		end
		local ne, se, sw = rail(before, "North", "East"), rail(before, "East", "South"), rail(before, "South", "West")
		check(ne and se and sw and near(ne.gap, 0.15) and near(ne.plane, 0.15) and near(se.plane, 0.15)
			and near(sw.gap, 0.15), "G4 before: NE gap 0.15 and stub 0.15, SE crossing stubs 0.15, SW gap and stub 0.15")
	end
	-- G1-G3 per sloped guard
	local declared = {}
	for _, r in runs do
		declared[r.name] = r.points
	end
	local hGuard = Plan.STAIR_RISER + Plan.LANDING_SLAB + Plan.BALUSTRADE_H
	for _, n in SLOPED do
		local pts = declared[n]
		local nl, ends = lean(guard(recs, n), pts[1][2], pts[2][2])
		local line = string.format("%s: plumb ends on y %.2f and %.2f, lean %.3f, tops %.2f / %.2f, bottoms %.2f / %.2f",
			n, pts[1][2], pts[2][2], nl, ends[1].top, ends[2].top, ends[1].bot, ends[2].bot)
		if oldRecs then
			local ol = lean(guard(oldRecs, n), Plan.LANDING_N, pts[2][2]) -- every guard started on LANDING_N
			line ..= string.format(" (before: lean %.3f)", ol)
			check(near(ol, 0.825, 1e-3), n .. " before: the ends lean 0.825 off their declared y (survey G1/G3)")
		end
		check(nl <= TOL and near(ends[1].top - ends[1].bot, hGuard) and near(ends[2].top - ends[2].bot, hGuard), line)
	end
	-- G2: the west inner guard's top against the void balustrade's north glass
	do
		local northFace = Stair.voidRailPoints()[1][2] - g / 2
		local y, z = topY(named(recs, "%.Guards%.WestFlightInner"))
		local line = string.format("G2: the west inner guard's top reaches the north balustrade glass (gap %.3f) at %.2f",
			northFace - y, z)
		if oldRecs then
			local oy = topY(named(oldRecs, "%.Guards%.WestFlightInner"))
			line ..= string.format(" (before: gap %.3f)", northFace - oy)
			check(near(northFace - oy, 0.975, 1e-3), "G2 before: a 0.975 gap at the top (survey 0.97)")
		end
		check(math.abs(northFace - y) <= TOL and near(z, zM + Plan.BALUSTRADE_H), line .. ", level with its top")
	end
	-- G4 after: no doubled glass or shoe anywhere round the void
	do
		local rails = named(recs, "%.VoidBalustrade%.")
		local doubled, oldDoubled = { Glass = 0, Shoe = 0 }, { Glass = 0, Shoe = 0 }
		local function sum(list, into)
			for i = 1, #list do
				for j = i + 1, #list do
					local a, b = list[i], list[j]
					local kind = string.find(a.path, "Glass") and "Glass" or "Shoe"
					if (string.find(b.path, "Glass") and "Glass" or "Shoe") == kind then
						into[kind] += overlapArea(a, b)
					end
				end
			end
		end
		sum(rails, doubled)
		local line = string.format("G4: doubled plan area round the void: glass %.3f, shoe %.3f", doubled.Glass, doubled.Shoe)
		if oldRecs then
			sum(named(oldRecs, "%.VoidBalustrade%."), oldDoubled)
			line ..= string.format(" (before glass %.3f, shoe %.3f)", oldDoubled.Glass, oldDoubled.Shoe)
		end
		check(doubled.Glass < 1e-9 and doubled.Shoe < 1e-9, line)
		local bal = J.audit(rails, { up = WORLD_UP })
		check(#bal.offenders == 0 and bal.joints.corner == 6, "G4 after: the void balustrade alone: " .. summary(bal))
	end

	-- 1d. The flight/landing joints (b2's decision on the hGuard heights). A plumb joint is flush
	-- only where both bands share their top and bottom: the outer sloped guards meet the landing U
	-- where the nosing lines reach the landing (Plan.GUARD_JOINT_W, GUARD_JOINT_E), the U as tall as
	-- a sloped guard (its bottom a riser below the landing's underside). The east inner guard starts
	-- with a level piece of that band from its slot guard's T (tops level) to GUARD_JOINT_E; the west
	-- inner guard's flight is above the landing at the slot guard (LANDING_N), so that T keeps a step.
	do
		local zTop = zL + Plan.BALUSTRADE_H
		local zBot = zL - Plan.STAIR_RISER - Plan.LANDING_SLAB
		local function band(rs, y)
			local _, ends = lean(rs, y, y)
			return ends[1].top, ends[1].bot
		end
		-- the top and bottom of a pitched block's band (its length taken as unbounded: the old ends
		-- leaned off their point) on the vertical line through its centre's x at plan y
		local function vertical(r, y)
			local base = world(plan(r.pos)[1], y, 0)
			local lo, hi = -math.huge, math.huge
			local long = 1
			for k = 2, 3 do
				if r.size[k] > r.size[long] then
					long = k
				end
			end
			for k = 1, 3 do
				local a = r.axes[k]
				local c = dot(sub(base, r.pos), a)
				local d = a[2] -- the axis's share of world up
				if k ~= long and math.abs(d) > 1e-12 then
					local t0, t1 = (-r.size[k] / 2 - c) / d, (r.size[k] / 2 - c) / d
					lo, hi = math.max(lo, math.min(t0, t1)), math.min(hi, math.max(t0, t1))
				end
			end
			return hi - Kit.Y0, lo - Kit.Y0
		end
		for _, j in { { "WestFlightOuter", Plan.GUARD_JOINT_W }, { "EastFlightOuter", Plan.GUARD_JOINT_E },
			{ "EastFlightInner", Plan.GUARD_JOINT_E } } do
			local top, bot = band(guard(recs, j[1]), j[2])
			local line = string.format("%s at y %g: top %.3f bottom %.3f, the landing's band %.3f / %.3f", j[1], j[2], top,
				bot, zTop, zBot)
			if oldRecs then
				local ot, ob = vertical(named(oldRecs, "%.Guards%." .. j[1] .. "$")[1], Plan.LANDING_N)
				line ..= string.format(" (before, at y %g: %.3f / %.3f against %.3f / %.3f)", Plan.LANDING_N, ot, ob,
					zTop, zL - Plan.LANDING_SLAB)
			end
			check(near(top, zTop) and near(bot, zBot), line)
		end
		local eastStart = named(recs, "%.Guards%.EastFlightInnerLanding$")
		local et, eb = band(eastStart, Plan.GUARD_JOINT_E)
		check(#eastStart == 1 and near(et, zTop) and near(eb, zBot), string.format(
			"the east inner guard's level start: band %.3f / %.3f, its top level with the slot guard's %.3f", et, eb, zTop))
		local wt = band(guard(recs, "WestFlightInner"), Plan.LANDING_N)
		print(string.format("kept: the west inner guard's T with its slot guard at y %g: top %.3f against %.3f (step %.3f)",
			Plan.LANDING_N, wt, zTop, wt - zTop))
		-- the landing U now hangs a riser lower: the headroom under it, against an avatar
		local margin = zBot - Plan.Z_LOWER - Plan.AVATAR_H
		check(margin > 0, string.format("headroom under the landing guards %.2f, AVATAR_H %.2f: margin %.2f", zBot - Plan.Z_LOWER,
			Plan.AVATAR_H, margin))
	end
end

-- 2. The facade: corner posts, sills and heads (G8) and the fins' roots (G9) -------------------------
local function facade(F)
	local r = newRoot()
	for _, l in Facade.mainLines() do
		F.facadeBays(r, "Glass" .. l.name, "Fins" .. l.name, l, Plan.Z_MAIN, Plan.Z_SOFFIT, Plan.Z_LOWER, Plan.Z_SOFFIT,
			l.opts)
	end
	for _, l in Facade.lowerLines() do
		F.facadeBays(r, "Glass" .. l.name, "Fins" .. l.name, l, Plan.Z_LOWER, Plan.Z_LOWER_CEIL, Plan.Z_LOWER,
			Plan.Z_LOWER_CEIL, l.opts)
	end
	return r
end
-- The portal's glass lines (main floor), as Systems.Portal builds them: the wing lines' sills and
-- heads run on past their first mullion to end on this glass, so the gate reads those as tees. Built
-- once (Facade.glassLine is not part of the fixes) and added to every facade audit, world frame, as
-- solids only (left out of the pairing: the joints within and against the portal lines are the
-- Studio gate's, phase 5j's place audit).
local portal = newRoot()
do
	local zSlab = Plan.Z_MAIN - D.FINISH_T
	local mullions = { origin = Plan.GLASS_IN, pitch = Plan.PAVING }
	for _, l in { { "GlassInterior", Plan.INT_X, Plan.PORTAL_DOOR }, { "GlassEast", Plan.PORTAL_X1, Plan.WING_DOOR } } do
		Facade.glassLine(portal, l[1], { axis = "y", c = l[2], a0 = 0, a1 = Plan.PLATE, lo = "S", hi = "N" }, zSlab,
			Plan.Z_SOFFIT, Plan.Z_MAIN, { l[3] }, { endA0 = true, endA1 = true, mullions = mullions, panelSide = -1 })
	end
end
local portalRecs = partRecords(portal)
for _, r in portalRecs do
	r.portal = true
end
local function notPortal(r)
	return r.portal == true
end
local function withPortal(list)
	local out = table.clone(list)
	for _, r in portalRecs do
		table.insert(out, r)
	end
	return out
end
-- a plan-frame record in the world frame (Kit.world)
local function toWorld(r)
	local function d(v)
		return { v[1], v[3], -v[2] }
	end
	return { path = r.path, shape = r.shape, pos = world(r.pos[1], r.pos[2], r.pos[3]),
		axes = { d(r.axes[1]), d(r.axes[2]), d(r.axes[3]) }, size = r.size, key = r.key }
end
do
	-- 2a. the pure specs: every line's runs and posts, through the planner and the gate
	local pure = {}
	local nFins = 0
	local function add(lines, z0, z1, f0, f1)
		for _, l in lines do
			local spec = Facade.bayRuns(l, z0, z1, f0, f1, l.opts)
			for _, r in spec.runs do
				r.name = "Glass" .. l.name .. "." .. r.name
			end
			planRecords(spec.runs, pure)
			for _, p in spec.posts do
				local b = p.box
				table.insert(pure, { path = "Glass" .. l.name .. "." .. p.name, shape = "Block",
					pos = { (b[1] + b[4]) / 2, (b[2] + b[5]) / 2, (b[3] + b[6]) / 2 }, axes = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } },
					size = { b[4] - b[1], b[5] - b[2], b[6] - b[3] }, key = keyOf(p.finish[1], p.finish[2]) })
			end
			if spec.fins then
				nFins += #spec.fins
				for _, r in spec.fins do
					r.name = "Fins" .. l.name .. "." .. r.name
				end
				planRecords(spec.fins, pure)
			end
		end
	end
	add(Facade.mainLines(), Plan.Z_MAIN, Plan.Z_SOFFIT, Plan.Z_LOWER, Plan.Z_SOFFIT)
	add(Facade.lowerLines(), Plan.Z_LOWER, Plan.Z_LOWER_CEIL, Plan.Z_LOWER, Plan.Z_LOWER_CEIL)
	local inWorld = {}
	for _, r in pure do
		table.insert(inWorld, toWorld(r))
	end
	local res = J.audit(withPortal(inWorld), { up = WORLD_UP, skip = notPortal })
	print("facade, pure specs: " .. summary(res))
	listOffenders(res, "pure")
	check(#res.offenders == 0, "facade specs, with the portal's glass lines: every joint meets")

	-- 2b. as built
	local root = facade(Facade)
	local recs = partRecords(root)
	local built = J.audit(withPortal(recs), { up = WORLD_UP, skip = notPortal })
	print("facade, built: " .. summary(built) .. ", " .. partCount(root) .. " parts")
	listOffenders(built, "built")
	check(#built.offenders == 0 and #recs == #pure, "facade as built, with the portal's glass lines: the specs' pieces, 0 offenders")
	check(locked(root), "facade as built: every part structural, locked and anchored (Kit.structural)")
	-- G8: the glass models alone (sills, heads, posts, glass; the fins can hide a notch)
	local glassOnly = {}
	for _, r in recs do
		if string.find(r.path, "^Root%.Glass") then
			table.insert(glassOnly, r)
		end
	end
	local gres = J.audit(withPortal(glassOnly), { up = WORLD_UP, skip = notPortal })
	local corners = 0
	for _, l in Facade.mainLines() do
		corners += (l.opts.postA0 and 1 or 0) + (l.opts.postA1 and 1 or 0)
	end
	for _, l in Facade.lowerLines() do
		corners += (l.opts.postA0 and 1 or 0) + (l.opts.postA1 and 1 or 0)
	end
	local line = string.format("G8: the glass models at the %d corners: %s", corners, summary(gres))
	local oldRoot, oldRecs
	if old then
		oldRoot = facade(old.Facade)
		oldRecs = partRecords(oldRoot)
		local oldGlass = {}
		for _, r in oldRecs do
			if string.find(r.path, "^Root%.Glass") then
				table.insert(oldGlass, r)
			end
		end
		local ob = J.audit(withPortal(oldGlass), { up = WORLD_UP, skip = notPortal })
		local notches = 0
		for _, o in ob.offenders do
			if near(o.gap, D.MULLION_D / 2) and o.kind == "corner" then
				notches += 1
			end
		end
		line ..= string.format(" (before: %d sill and head notches of %.2f, %d offenders)", notches, D.MULLION_D / 2,
			#ob.offenders)
		check(notches == 2 * corners, "G8 before: a notch at every corner's sill and head")
		print(string.format("part count: facade %d -> %d (%+d; %d fins)", partCount(oldRoot), partCount(root),
			partCount(root) - partCount(oldRoot), nFins))
		check(partCount(root) - partCount(oldRoot) == 2 * nFins, "facade: two wedges more per fin (its root), nothing else")
	end
	check(#gres.offenders == 0, line)
	-- the outer corner of every corner, at sill and head height, lies in a sill or head
	local G, w = Plan.GLASS_IN, Plan.PLATE - Plan.GLASS_IN
	local h = D.MULLION_D / 2
	local missing = 0
	for _, c in { { G - h, G - h }, { G - h, w + h }, { w + h, G - h }, { w + h, w + h } } do
		for _, z in { Plan.Z_MAIN, Plan.Z_SOFFIT, Plan.Z_LOWER, Plan.Z_LOWER_CEIL } do
			local p = world(c[1] + (c[1] < G and 1e-3 or -1e-3), c[2] + (c[2] < G and 1e-3 or -1e-3),
				z + ((z == Plan.Z_SOFFIT or z == Plan.Z_LOWER_CEIL) and -1 or 1) * D.MULLION / 2)
			local hit = false
			for _, r in glassOnly do
				if (string.find(r.path, "Sill$") or string.find(r.path, "Head$")) and J.distTo(r, p) <= 0 then
					hit = true
				end
			end
			missing += hit and 0 or 1
		end
	end
	check(missing == 0, "G8: every corner's outer corner is filled at sill and head height (" .. missing .. " open)")

	-- G9: each fin's root on its mullion or post: how far it pokes into the mullion's face, how wide
	-- it sits on the face, how far its seat runs past the mullion's or post's sides, how low its lowest
	-- corner past those sides stands over the face, and how far its centre line lands from a mullion or post
	local function finStats(rs)
		local poke, minContact, standoff, n = 0, math.huge, 0, 0
		local over, low = -math.huge, math.huge
		local posts = named(rs, "^Root%.Glass[%a]+%.Mullion_")
		local lines = {}
		for _, l in Facade.mainLines() do
			l.zIn = Plan.Z_MAIN
			table.insert(lines, l)
		end
		for _, l in Facade.lowerLines() do
			l.zIn = Plan.Z_LOWER
			table.insert(lines, l)
		end
		for _, l in lines do
			local nrm = l.axis == "x" and { 0, l.outward } or { l.outward, 0 }
			local face = l.c + l.outward * h
			local byFin = {}
			for _, r in named(rs, "^Root%.Fins" .. l.name .. "%.") do
				local a = string.match(r.path, "Fin_([%d%.]+)")
				byFin[a] = byFin[a] or {}
				table.insert(byFin[a], r)
			end
			for key, parts in byFin do
				n += 1
				-- the abutted member's half width along the line: a corner post's or a mullion's
				local a0 = tonumber(key)
				local atCorner = (a0 == l.a0 and (l.opts.cornerA0 or l.opts.postA0))
					or (a0 == l.a1 and (l.opts.cornerA1 or l.opts.postA1))
				local hm = (atCorner and D.MULLION_D or D.MULLION) / 2
				local lo, at = math.huge, {}
				for _, r in parts do
					for _, v in vertices(r) do
						local o = (l.axis == "x" and v[2] or v[1]) * l.outward - face * l.outward
						local va = l.axis == "x" and v[1] or v[2]
						lo = math.min(lo, o)
						if math.abs(o) <= TOL then
							table.insert(at, va)
						elseif math.abs(va - a0) > hm + TOL then
							low = math.min(low, o)
						end
					end
				end
				poke = math.max(poke, -lo)
				local spread = 0
				for _, a in at do
					over = math.max(over, math.abs(a - a0) - hm)
					for _, b in at do
						spread = math.max(spread, a - b)
					end
				end
				minContact = math.min(minContact, spread)
				-- the member's centre line where it crosses the face plane
				local m = parts[1]
				for _, r in parts do
					if r.shape == "Block" then
						m = r
					end
				end
				local best, ax = -1, nil
				for k = 1, 3 do
					if math.abs(dot(m.axes[k], WORLD_UP)) < 0.5 and m.size[k] > best then
						best, ax = m.size[k], m.axes[k]
					end
				end
				local pc, pa = plan(m.pos), plan({ ax[1], ax[2] + Kit.Y0, ax[3] })
				local off = (pc[1] * nrm[1] + pc[2] * nrm[2]) - face * l.outward
				local rate = pa[1] * nrm[1] + pa[2] * nrm[2]
				local t = -off / rate
				local root = world(pc[1] + pa[1] * t, pc[2] + pa[2] * t, l.zIn + D.MULLION * 2)
				local d = math.huge
				for _, p in posts do
					d = math.min(d, J.distTo(p, root))
				end
				standoff = math.max(standoff, d)
			end
		end
		return poke, minContact, standoff, n, over, low
	end
	local poke, contact, standoff, n, over, low = finStats(recs)
	local fl = string.format("G9: %d fins: poke into the mullion %.3f, narrowest seat on its face %.3f, worst seat past "
		.. "the mullion's or post's side %.3f, its lowest corner over the face past those sides %.3f, worst root off a "
		.. "mullion %.3f",
		n, poke, contact, over, low, standoff)
	if oldRecs then
		local op, oc, os = finStats(oldRecs)
		fl ..= string.format(" (before: poke %.3f, seat %.3f, root off %.3f)", op, oc, os)
		check(near(op, (D.FIN_T / 2) * math.sin(math.rad(-Plan.FIN_ANGLE)), 1e-3) and oc <= TOL and near(os, h - D.MULLION / 2),
			"G9 before: the fins touch their mullions along a line, poke in, and the corner fins stand off the post")
	end
	check(poke <= TOL and contact > TOL and over <= TOL and low > TOL and standoff <= TOL, fl)
end

-- 3. Footprints, before against after (with the before sources): only the joints move ----------------
-- Every block part pairs with its old self unchanged, except: the sloped guards (plumb ends), the
-- void balustrade's glass at its corners and the south shoe at the SE corner (by GLASS_T / 2 steps
-- of a shoe or glass), the facade's corner posts, the glass, sills and heads ending at a corner (by
-- half a post), and the fins (their roots); the west flight's waist stands COPLANAR_SET in from its
-- steps' sides (5j-48); the one new block is the west inner guard's end. No height changes but the
-- sloped guards'. The lists printed are the snapshot rows to expect.
if old then
	local function nm(path)
		path = string.gsub(path, "^Root%.", "")
		path = string.gsub(path, "VoidBalustrade%.%a+%.", "VoidBalustrade.")
		path = string.gsub(path, "Guards%.Landing%a+", "Guards.Landing")
		return path
	end
	local step = D.GLASS_T / 2
	-- every shift a whole number of GLASS_T / 2 steps, at most a shoe; none in height
	local function onGrid(changed, skip)
		for _, c in changed do
			if not skip(c.name) then
				for k, v in c.d do
					local n = v / step
					if (k == 3 or k == 6) and math.abs(v) > 1e-6 or math.abs(n - math.floor(n + 0.5)) > 1e-6
						or math.abs(v) > D.SHOE_D + 1e-6 then
						return false
					end
				end
			end
		end
		return true
	end
	local a, b = newRoot(), newRoot()
	old.Stair.stair(a, "MonolithicStair")
	Stair.stair(b, "MonolithicStair")
	local changed, unpaired = footprintChanges(partRecords(a), partRecords(b), nm)
	local lines, by = changeSummary(changed)
	print("stair footprints changed:")
	for _, l in lines do
		print(l)
	end
	local sloped = 0
	for _, n in SLOPED do
		sloped += by["MonolithicStair.Guards." .. n] and 1 or 0
	end
	local glassN = by["MonolithicStair.VoidBalustrade.Glass"] and by["MonolithicStair.VoidBalustrade.Glass"].n or 0
	local shoeN = by["MonolithicStair.VoidBalustrade.Shoe"] and by["MonolithicStair.VoidBalustrade.Shoe"].n or 0
	-- the landing U: every member a riser lower at its foot, the west one ending at GUARD_JOINT_W and
	-- the east one at GUARD_JOINT_E (from LANDING_N), the west outer plane COPLANAR_SET west (off the slab's and the
	-- HWA ceiling's edge faces, DECISIONS j0-5), nothing else
	local landing = by["MonolithicStair.Guards.Landing"]
	local landingOk = landing and landing.n == 3
	for _, c in changed do
		if c.name == "MonolithicStair.Guards.Landing" then
			local d = c.d
			local function west(v)
				return near(v, 0) or near(v, -D.COPLANAR_SET)
			end
			landingOk = landingOk and near(d[3], -Plan.STAIR_RISER) and west(d[1]) and near(d[2], 0) and west(d[4])
				and near(d[6], 0) and (near(d[5], 0) or near(d[5], Plan.GUARD_JOINT_W - Plan.LANDING_N)
				or near(d[5], Plan.GUARD_JOINT_E - Plan.LANDING_N))
		end
	end
	-- the west waist: COPLANAR_SET in from the steps' sides on both, nothing else
	local waist = by["MonolithicStair.WestWaist"]
	local waistOk = waist and waist.n == 1
	for _, c in changed do
		if c.name == "MonolithicStair.WestWaist" then
			local d = c.d
			waistOk = waistOk and near(d[1], D.COPLANAR_SET) and near(d[4], -D.COPLANAR_SET) and near(d[2], 0)
				and near(d[3], 0) and near(d[5], 0) and near(d[6], 0)
		end
	end
	table.sort(unpaired)
	check(#changed == #SLOPED + 4 + 1 + 3 + 1 and sloped == #SLOPED and glassN == 4 and shoeN == 1 and landingOk
		and waistOk and #unpaired == 2 and unpaired[1] == "new MonolithicStair.Guards.EastFlightInnerLanding"
		and unpaired[2] == "new MonolithicStair.Guards.WestFlightInnerEnd" and onGrid(changed, function(n)
			return string.find(n, "Flight") ~= nil or string.find(n, "Landing") ~= nil or n == "MonolithicStair.WestWaist"
		end), "stair footprints: only the sloped guards, the landing U (a riser lower, its ends on the guard "
		.. "joints, its west plane COPLANAR_SET west), the balustrade's glass at three corners, its SE shoe and the west waist (COPLANAR_SET in from "
		.. "the steps' sides) move; the new blocks are the inner guards' end and start pieces")
	local fa, fb = facade(old.Facade), facade(Facade)
	changed, unpaired = footprintChanges(partRecords(fa), partRecords(fb), nm)
	lines, by = changeSummary(changed)
	print("facade footprints changed:")
	for _, l in lines do
		print(l)
	end
	local fins, posts, ends, owners, meeting = 0, 0, 0, 0, 0
	for _, l in Facade.mainLines() do
		owners += (l.opts.postA0 or l.opts.postA1) and 1 or 0
		meeting += (l.opts.cornerA0 or l.opts.cornerA1) and 1 or 0
	end
	for _, l in Facade.lowerLines() do
		owners += (l.opts.postA0 or l.opts.postA1) and 1 or 0
		meeting += (l.opts.cornerA0 or l.opts.cornerA1) and 1 or 0
	end
	for k, e in by do
		if string.find(k, "%.Fin_") then
			fins += e.n
		elseif string.find(k, "%.Mullion_") then
			posts += e.n
		else
			ends += e.n
		end
	end
	check(#unpaired == 0 and 2 * fins == partCount(fb) - partCount(fa) and posts == 2 * owners
		and ends == 3 * (owners + meeting) and onGrid(changed, function(n)
			return string.find(n, "%.Fin_") ~= nil
		end), string.format("facade footprints: only the %d fins, the %d corner posts and the glass, sill and head "
		.. "of the %d lines at a corner move (in plan, by GLASS_T / 2 steps)", fins, posts, owners + meeting))
end

print(string.format("%d checks, %d failures", checks, #failures))
if #failures > 0 then
	error("FAILED: " .. table.concat(failures, "; "))
end
print("ALL PASS")
