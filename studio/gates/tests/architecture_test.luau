-- Offline test of the main floor's architecture detail (Build/Architecture, phase 5c3), on plain numbers: no
-- Roblox runtime. Architecture.plan() describes every piece Architecture.main builds (Kit.run runs, boxes,
-- cylinders); this plans every run with Kit.Joint.plan, turns every piece into a gate record and audits them all
-- together with Kit.Joint.audit (the joints gate's geometry): every linear family must close with 0 offenders.
-- It also checks the locks, the cladding's reach, the service points' exclusions, and prints the part counts per
-- item. Plan.luau, Kit.luau, Facade.luau, Furniture.luau, Architecture.luau and ArchitectureSpec.luau are passed in as
-- source text and loaded in a shim environment (as joints_test.luau's; Fitout, used only to build the ceiling services, is a
-- stand-in). Run from the repo root:
--   python3 studio/gates/luau_bundle.py studio/gates/tests/architecture_test.luau studio/build/Plan.luau kit \
--     studio/build/Build/Facade.luau studio/build/Build/Furniture.luau \
--     studio/build/Build/Architecture.luau studio/build/Build/ArchitectureSpec.luau
-- Prints one line per check and "ALL PASS" or the failures; errors on a failure.
local planSrc, kitSrc, facadeSrc, furnitureSrc, archSrc, specSrc = ...
assert(planSrc and kitSrc and facadeSrc and furnitureSrc and archSrc and specSrc,
	"pass Plan.luau, Kit.luau, Facade.luau, Furniture.luau, Architecture.luau and ArchitectureSpec.luau source (see the header)")

-- shims (as joints_test.luau's) ---------------------------------------------------------------------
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

-- modules by the stand-in a script path resolves to
local modules = {}
local scriptShim =
	{ Parent = { Plan = "Plan", Facade = "Facade", Fitout = "Fitout", Furniture = "Furniture", ArchitectureSpec = "ArchitectureSpec", Parent = { Kit = "Kit" } } }
local function load(src, name)
	local env = setmetatable({
		script = scriptShim,
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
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

modules.Plan = load(planSrc, "Plan")
modules.Kit = load(kitSrc, "Kit")
modules.Facade = load(facadeSrc, "Facade")
modules.Fitout = {}
modules.Furniture = load(furnitureSrc, "Furniture")
local Plan, Kit = modules.Plan, modules.Kit
modules.ArchitectureSpec = load(specSrc, "ArchitectureSpec")
local Arch = load(archSrc, "Architecture")
local J, D, F = Kit.Joint, Kit.Detail, Kit.Finish

-- checks --------------------------------------------------------------------------------------------
local failures, checks = {}, 0
local function check(ok, what)
	checks += 1
	print((ok and "pass " or "FAIL ") .. what)
	if not ok then
		table.insert(failures, what)
	end
end

-- a finish's gate key: its material and colour (two Finish names on one palette entry are one family, as in Studio)
local function key(name)
	local f = F[name]
	assert(f, "no Kit.Finish." .. tostring(name))
	return string.format("%s|%.4f,%.4f,%.4f", tostring(f[1]), f[2].R, f[2].G, f[2].B)
end

-- every piece -> gate records (the run's planned pieces, boxes and cylinders as their boxes)
local X, Y, Z = { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 }
local list = Arch.plan()
local records, parts, byChunk = {}, {}, {}
local function add(spec, rec)
	table.insert(records, rec)
	table.insert(parts, { spec = spec, rec = rec })
	byChunk[spec.chunk] = (byChunk[spec.chunk] or 0) + 1
end
local runs, plannedOk = 0, true
for n, s in list do
	if s.kind == "run" then
		runs += 1
		local ok, pieces = pcall(J.plan, s.points, s.section, s.opts)
		if not ok then
			plannedOk = false
			print("  plan error in " .. s.chunk .. "." .. s.name .. ": " .. tostring(pieces))
		else
			for i, p in pieces do
				add(s, { path = s.chunk .. "." .. s.name .. "#" .. n .. "." .. p.role .. i, shape = p.shape, pos = p.centre,
					axes = { p.x, p.y, p.z }, size = p.size, key = key(s.finish) })
			end
		end
	elseif s.kind == "box" then
		local r = s.r
		add(s, { path = s.chunk .. "." .. s.name .. "#" .. n, shape = "Block",
			pos = { (r[1] + r[4]) / 2, (r[2] + r[5]) / 2, (r[3] + r[6]) / 2 }, axes = { X, Y, Z },
			size = { r[4] - r[1], r[5] - r[2], r[6] - r[3] }, key = key(s.finish) })
	elseif s.kind == "cyl" then
		add(s, { path = s.chunk .. "." .. s.name .. "#" .. n, shape = "Cylinder", pos = { s.cx, s.cy, (s.z0 + s.z1) / 2 },
			axes = { X, Y, Z }, size = { 2 * s.r, 2 * s.r, s.z1 - s.z0 }, key = key(s.finish) })
	elseif s.kind == "tube" then
		-- the tubes here run along a plan axis: their box
		local size = {}
		for i = 1, 3 do
			size[i] = math.abs(s.b[i] - s.a[i]) + (s.b[i] == s.a[i] and 2 * s.r or 0)
		end
		add(s, { path = s.chunk .. "." .. s.name .. "#" .. n, shape = "Cylinder",
			pos = { (s.a[1] + s.b[1]) / 2, (s.a[2] + s.b[2]) / 2, (s.a[3] + s.b[3]) / 2 }, axes = { X, Y, Z }, size = size,
			key = key(s.finish) })
	else
		-- a ceiling service: Fitout.ceilingService's parts (no linear members), counted by its kind
		local count = ({ sprinkler = 2, detector = 1, speaker = 2, diffuser = 3 })[s.service]
		assert(count, "no service kind " .. tostring(s.service))
		byChunk[s.chunk] = (byChunk[s.chunk] or 0) + count
	end
end
check(plannedOk, string.format("every run plans (%d runs)", runs))

-- 1. The joints gate on everything at once ----------------------------------------------------------------
local res = J.audit(records, { up = J.UP })
for i, o in res.offenders do
	if i > 20 then
		break
	end
	print(string.format("  offender %s %s / %s at (%.2f, %.2f, %.2f): gap %.4f plane %.4f height %.4f", o.kind, o.a, o.b,
		o.at[1], o.at[2], o.at[3], o.gap, o.plane, o.height))
end
check(#res.offenders == 0, string.format(
	"joints gate: %d offenders; %d records, %d members in %d families; joints corner %d tee %d end %d lap %d, met %d",
	#res.offenders, res.records, res.members, res.families, res.joints.corner, res.joints.tee, res.joints["end"],
	res.joints.lap, res.met))

-- 2. Each run family closes its corners: every right-angle turn is a joint the gate sees ---------------------
do
	local families = {}
	for _, s in list do
		if s.kind == "run" then
			local f = families[s.name] or { runs = 0, records = {} }
			families[s.name] = f
			f.runs += 1
			local pieces = J.plan(s.points, s.section, s.opts)
			for i, p in pieces do
				table.insert(f.records, { path = s.name .. "." .. f.runs .. "." .. i, shape = p.shape, pos = p.centre,
					axes = { p.x, p.y, p.z }, size = p.size, key = key(s.finish) })
			end
		end
	end
	local names = {}
	for name in families do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		local f = families[name]
		local r = J.audit(f.records, { up = J.UP })
		check(#r.offenders == 0, string.format("%s: %d runs, %d parts, %d offenders, joints corner %d tee %d end %d lap %d",
			name, f.runs, #f.records, #r.offenders, r.joints.corner, r.joints.tee, r.joints["end"], r.joints.lap))
	end
end

-- 3. Locks: the hardware, the blinds and the mats stay editable; everything else is structural --------------
do
	local wrong = {}
	for _, s in list do
		local free = s.chunk == "DoorHardware" or s.name == "Blind" or s.name == "Mat"
		if s.lock == free then
			table.insert(wrong, s.chunk .. "." .. s.name)
		end
	end
	check(#wrong == 0, "locks: hardware, blinds and mats unlocked, the rest structural (" .. #wrong .. " wrong" ..
		(#wrong > 0 and (": " .. table.concat(wrong, ", ", 1, math.min(#wrong, 10))) or "") .. ")")
end

-- 4. The cladding stays within the columns' rings (COL_R + RECESS, 5c2's R8) --------------------------------
do
	local reach = Plan.COL_R + D.RECESS
	local worst = 0
	for _, s in list do
		if s.kind == "cyl" then
			worst = math.max(worst, s.r)
		end
	end
	local cx, cy = Plan.CROSS[1], Plan.CROSS[2]
	local crossWorst = 0
	for _, p in parts do
		if p.spec.chunk == "ColumnCladding" and p.rec.shape ~= "Cylinder" then
			local r = p.rec
			for _, a in { 1, 2 } do
				local half = 0
				for i = 1, 3 do
					half += math.abs(r.axes[i][a]) * r.size[i] / 2
				end
				local c = a == 1 and cx or cy
				crossWorst = math.max(crossWorst, math.abs(r.pos[a] - c) + half - Plan.CROSS_SPAN / 2)
			end
		end
	end
	check(worst <= reach + 1e-9 and crossWorst <= D.RECESS + 1e-9, string.format(
		"cladding within the rings: round %.3f (rings %.3f), cruciform %.3f past its arms (rings %.3f)", worst, reach,
		crossWorst, D.RECESS))
end

-- 5. Service points: none in the core, the restroom block, the light shaft, the portal or on a hood's rod -------
do
	local pts = Arch.servicePoints()
	local bad = 0
	local function inRect(r, x, y)
		return x >= r[1] and x <= r[3] and y >= r[2] and y <= r[4]
	end
	local rods = {}
	for _, l in { Plan.DINING_SOUTH, Plan.DINING_NORTH, Plan.DINING_NORTH_BANQUETTE, Plan.DINING_WING,
		Plan.DINING_BOOTHS, Plan.DINING_SOBANS } do
		for _, t in l do
			table.insert(rods, t)
		end
	end
	local raft, soffit = 0, 0
	for _, p in pts do
		local x, y = p[1], p[2]
		if inRect(Plan.CORE, x, y) or inRect(Plan.RR_BLOCK_MAIN, x, y) or inRect(Plan.SHAFT, x, y)
			or (x > Plan.INT_X and x < Plan.PORTAL_X1) then
			bad += 1
		end
		for _, r in rods do
			if math.sqrt((x - r[1]) ^ 2 + (y - r[2]) ^ 2) < D.SERVICE_CLEAR then
				bad += 1
			end
		end
		if p[3] == Plan.Z_RAFT then
			raft += 1
		else
			soffit += 1
		end
	end
	check(bad == 0 and #pts > 0, string.format("service points: %d (%d under rafts, %d on the soffit), %d misplaced", #pts,
		raft, soffit, bad))
end

-- 6. Part counts per item, against budget.md section 5's base tier -------------------------------------------
do
	local item = {
		Panelling = "I2", Skirting = "I3", Crown = "I3", Casings = "I4", DoorHardware = "I4", ColumnCladding = "I5",
		Thresholds = "I9", Inlays = "inlays and mats",
	}
	local totals, total = {}, 0
	for chunk, n in byChunk do
		local k = item[chunk] or (chunk:find("^Services_") and "I6") or (chunk:find("^MullionDetail_") and "I10")
			or chunk
		totals[k] = (totals[k] or 0) + n
		total += n
	end
	local budget = { I2 = 600, I3 = 80, I4 = 60, I5 = 54, I6 = 445, I9 = 15, I10 = 420, ["inlays and mats"] = 140 }
	for _, k in { "I2", "I3", "I4", "I5", "I6", "I9", "I10", "inlays and mats" } do
		print(string.format("  %-16s %4d parts (budget %d)", k, totals[k] or 0, budget[k]))
	end
	print(string.format("  %-16s %4d parts", "total", total))
	check(total > 0, "part counts printed")
end

print(string.format("%d checks, %d failures", checks, #failures))
if #failures > 0 then
	error("FAILED: " .. table.concat(failures, "; "))
end
print("ALL PASS")
