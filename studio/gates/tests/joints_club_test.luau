-- Offline test of phase 5j's ECLIPSE joint fixes: the pit rim rails, the VIP rails and their LED strips,
-- the glass bar's glass and ECLIPSE's north glass lines. Each run spec comes from Club.luau's pure
-- functions with the inputs Build.luau passes them; the test plans them (Kit.Joint.plan), audits the
-- pieces (Kit.Joint.audit, as the joints gate does) and asserts 0 offenders, and audits the geometry
-- the constructors built before (from the same Plan values, as the survey worked it out) to show
-- the misfit each fix removes. No Roblox runtime: Plan, Kit, Club and Facade (the rails' shoe and
-- glass, Facade.balustradeRuns) are passed in as source text and loaded under shims (as
-- studio/gates/tests/joints_test.luau). Run from the repo root:
--   luau studio/gates/tests/joints_club_test.luau -a "$(cat studio/build/Plan.luau)" \
--     "$(python3 studio/gates/kit_source.py)" "$(cat studio/build/Build/Club.luau)" "$(cat studio/build/Build/Facade.luau)"
-- Prints one line per check and "ALL PASS" or the failures; errors on a failure.
local planSrc, kitSrc, clubSrc, facadeSrc = ...
assert(planSrc and kitSrc and clubSrc and facadeSrc,
	"pass Plan.luau, Kit.luau, Club.luau and Facade.luau source as arguments (see the header)")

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
	__add = function(a, b)
		return V3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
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

-- modules: name -> loaded module; a module's script.Parent (and its Parent) name the modules it requires
local modules = {}
local function load(src, name, script)
	local env = setmetatable({
		script = script,
		require = function(m)
			return assert(modules[m], "joints_club_test: no shim for require(" .. tostring(m) .. ")")
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
		},
		CFrame = {
			-- Club's module-level turns; never used to build here
			Angles = function()
				return {}
			end,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = V3.new, xAxis = V3.new(1, 0, 0), yAxis = V3.new(0, 1, 0), zAxis = V3.new(0, 0, 1) },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	modules[name] = f()
	return modules[name]
end

local Plan = load(planSrc, "Plan", { Parent = { Plan = "Plan" } })
local Kit = load(kitSrc, "Kit", { Parent = { Plan = "Plan" } })
modules.Fitout, modules.Props = {}, {} -- Club's module level only keeps references
local Club = load(clubSrc, "Club", { Parent = { Parent = { Kit = "Kit" }, Fitout = "Fitout", Props = "Props" } })
local Facade = load(facadeSrc, "Facade", { Parent = { Parent = { Kit = "Kit" } } })
local J, D, P = Kit.Joint, Kit.Detail, Kit.Palette

-- checks ----------------------------------------------------------------------------------------
local failures, checks = {}, 0
local function check(ok, what)
	checks += 1
	print((ok and "pass " or "FAIL ") .. what)
	if not ok then
		table.insert(failures, what)
	end
end
local EPS = 1e-6
local function near(a, b)
	return math.abs(a - b) <= EPS
end

local X, Y, Z = { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 }

-- a finish as the gate keys it
local function key(finish)
	return tostring(finish[1]) .. "|" .. finish[2].R .. "," .. finish[2].G .. "," .. finish[2].B
end
-- planner pieces -> gate records
local function pieceRecords(pieces, k, prefix, list)
	for i, p in pieces do
		table.insert(list, { path = prefix .. "." .. p.role .. i, shape = p.shape, pos = p.centre,
			axes = { p.x, p.y, p.z }, size = p.size, key = k })
	end
	return list
end
-- a plan box (Kit.box's extents) -> a gate record
local function box(list, path, x0, y0, z0, x1, y1, z1, finish)
	table.insert(list, { path = path, shape = "Block", pos = { (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2 },
		axes = { X, Y, Z }, size = { math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0) }, key = key(finish) })
end
local function audit(list)
	return J.audit(list, { up = J.UP })
end
local function count(pieces, role)
	local c = 0
	for _, p in pieces do
		if p.role == role then
			c += 1
		end
	end
	return c
end
-- the extents of a piece along plan axis k
local function extent(p, k)
	local h = 0
	for i, a in { p.x, p.y, p.z } do
		h += math.abs(a[k]) * p.size[i] / 2
	end
	return p.centre[k] - h, p.centre[k] + h
end
local function summary(res)
	local worst = { gap = 0, plane = 0, height = 0 }
	for _, o in res.offenders do
		worst.gap = math.max(worst.gap, o.gap)
		worst.plane = math.max(worst.plane, o.plane)
		worst.height = math.max(worst.height, o.height)
	end
	return string.format("%d offenders (gap %.3f, plane %.3f, height %.3f), joints corner %d tee %d end %d lap %d",
		#res.offenders, worst.gap, worst.plane, worst.height, res.joints.corner, res.joints.tee, res.joints["end"],
		res.joints.lap), worst
end
-- every offender of the old geometry carries field = value, and there are n of them
local function before(res, label, n, want)
	local text = summary(res)
	local ok = #res.offenders == n
	for _, o in res.offenders do
		for f, v in want do
			ok = ok and near(o[f], v)
		end
	end
	local w = {}
	for f, v in want do
		table.insert(w, string.format("%s %.3f", f, v))
	end
	check(ok, string.format("%s before: %s; want %d, each %s", label, text, n, table.concat(w, ", ")))
end
local function after(res, label, kind, n)
	check(#res.offenders == 0 and res.joints[kind] == n, string.format("%s after: %s", label, (summary(res))))
end
-- plans a list of run specs into gate records (and returns the pieces by spec)
local function planned(specs, prefix, list)
	local all = {}
	for i, r in specs do
		local pieces = J.plan(r.points, r.section, r.opts)
		all[i] = pieces
		pieceRecords(pieces, key(r.finish), prefix .. i .. "." .. r.name, list)
	end
	return all
end

local zL, zC, H = Plan.Z_LOWER, Plan.Z_LOWER_CEIL, Plan.BALUSTRADE_H
local G, SD = D.GLASS_T / 2, D.SHOE_D / 2

-- 1. The dance pit's rim rails (survey G5) ------------------------------------------------------
do
	local dn = Plan.DANCE
	local zStep, zTop = zL - Plan.PIT_DEPTH / 2, zL + H
	-- before: Facade.balustrade per Plan.PIT_RAILS, each set SD into the pit on its own plan extents
	local old = {}
	local cxm, cym = (dn[1] + dn[3]) / 2, (dn[2] + dn[4]) / 2
	for i, s in Plan.PIT_RAILS do
		local ax, ay, bx, by = s[1], s[2], s[3], s[4]
		if ax == bx then
			local x = ax + (ax < cxm and SD or -SD)
			box(old, "RimRail" .. i .. ".Shoe", x - SD, ay, zStep, x + SD, by, zStep + D.SHOE_H, P.Fin)
			box(old, "RimRail" .. i .. ".Glass", x - G, ay, zStep, x + G, by, zTop, P.Glass)
		else
			local y = ay + (ay < cym and SD or -SD)
			box(old, "RimRail" .. i .. ".Shoe", ax, y - SD, zStep, bx, y + SD, zStep + D.SHOE_H, P.Fin)
			box(old, "RimRail" .. i .. ".Glass", ax, y - G, zStep, bx, y + G, zTop, P.Glass)
		end
	end
	-- two corners: the glasses cross, each running GLASS_T / 2 past the other's outer face (double glass
	-- in a GLASS_T square); the shoes overlap in a SHOE_D square flush outside (not a misfit)
	before(audit(old), "pit rim rails", 2, { gap = 0, plane = G, height = 0 })

	-- after
	local lines = Club.pitRailLines()
	check(#lines == 4, "pit rim rails: " .. #lines .. " runs (two L corners, two straight stretches)")
	local list, pieces = {}, {}
	for i, pts in lines do
		pieces[i] = planned(Facade.balustradeRuns(pts, zStep, zTop), "RimRail" .. i .. ".", list)
	end
	after(audit(list), "pit rim rails", "corner", 4)
	-- same footprint: the shoes reach the rim (their outer faces on it) at both corners and stop on the
	-- openings' and the open side's points as before; no corner pieces
	local lo, hi = math.huge, -math.huge
	local xMin, yMin, yMax, xMax = math.huge, math.huge, -math.huge, -math.huge
	local corners = 0
	for _, run in pieces do
		for _, ps in run do
			corners += count(ps, "corner")
			for _, p in ps do
				local x0, x1 = extent(p, 1)
				local y0, y1 = extent(p, 2)
				xMin, xMax, yMin, yMax = math.min(xMin, x0), math.max(xMax, x1), math.min(yMin, y0), math.max(yMax, y1)
				local z0, z1 = extent(p, 3)
				lo, hi = math.min(lo, z0), math.max(hi, z1)
			end
		end
	end
	check(near(xMin, dn[1]) and near(yMin, dn[2]) and near(yMax, dn[4]) and near(xMax, dn[3]) and near(lo, zStep)
		and near(hi, zTop) and corners == 0, string.format(
		"pit rim rails: footprint x %.2f..%.2f y %.2f..%.2f (the rim), z %.2f..%.2f, %d corner pieces", xMin, xMax, yMin,
		yMax, lo, hi, corners))
end

-- 2. The VIP rails and their LED strips (survey G6, L2) -----------------------------------------
do
	local zRail = zL + Plan.VIP_RISE + H
	local old, strips = {}, {}
	local w = D.GLOW_W / 2
	for i, r in Plan.VIP_RAILS do
		local cx, cy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
		if r[3] - r[1] < r[4] - r[2] then
			box(old, "Rail" .. i .. ".Shoe", cx - SD, r[2], zL, cx + SD, r[4], zL + D.SHOE_H, P.Fin)
			box(old, "Rail" .. i .. ".Glass", cx - G, r[2], zL, cx + G, r[4], zRail, P.Glass)
			box(strips, "RailStrip" .. i, cx - w, r[2], zRail, cx + w, r[4], zRail + D.DIFFUSER_T, P.LedWhite)
		else
			box(old, "Rail" .. i .. ".Shoe", r[1], cy - SD, zL, r[3], cy + SD, zL + D.SHOE_H, P.Fin)
			box(old, "Rail" .. i .. ".Glass", r[1], cy - G, zL, r[3], cy + G, zRail, P.Glass)
			box(strips, "RailStrip" .. i, r[1], cy - w, zRail, r[3], cy + w, zRail + D.DIFFUSER_T, P.LedWhite)
		end
	end
	-- the survey's misfit: each rect is one rail's footprint, rw wide; the side member runs rw / 2 - its
	-- half width past the north member's outer face, and the north member starts as far short of the
	-- side member's face
	local rw = Plan.VIP_RAILS[1][3] - Plan.VIP_RAILS[1][1]
	local function misfit(across)
		return rw / 2 - across / 2
	end
	local glassOld, shoeOld = {}, {}
	for _, r in old do
		table.insert(string.find(r.path, "Glass") and glassOld or shoeOld, r)
	end
	before(audit(glassOld), "VIP rail glass", 2, { gap = misfit(D.GLASS_T), plane = misfit(D.GLASS_T) })
	before(audit(shoeOld), "VIP rail shoes", 2, { gap = misfit(D.SHOE_D), plane = misfit(D.SHOE_D) })
	before(audit(strips), "VIP rail LED strips", 2, { gap = misfit(D.GLOW_W), plane = misfit(D.GLOW_W) })

	-- after
	local lines = Club.vipRailLines()
	check(#lines == 2 and #lines[1] == 3 and #lines[2] == 3, "VIP rails: two runs of three points (an L each side of the gap)")
	local list, stripList, stripPieces = {}, {}, {}
	for i, pts in lines do
		planned(Facade.balustradeRuns(pts, zL, zRail), "Rail" .. i .. ".", list)
		local s = planned({ Club.vipStripRun(pts, zRail) }, "Strip" .. i .. ".", stripList)
		stripPieces[i] = s[1]
	end
	after(audit(list), "VIP rails (shoe and glass)", "corner", 4)
	after(audit(stripList), "VIP rail LED strips", "corner", 2)
	-- the same free ends (the partition face, the gap's sides), four strips (one light each), no corner pieces
	local ends = {}
	for _, pts in lines do
		table.insert(ends, string.format("(%.1f, %.1f)", pts[1][1], pts[1][2]))
		table.insert(ends, string.format("(%.1f, %.1f)", pts[#pts][1], pts[#pts][2]))
	end
	local r1, r2, r3, r4 = Plan.VIP_RAILS[1], Plan.VIP_RAILS[2], Plan.VIP_RAILS[3], Plan.VIP_RAILS[4]
	local want = {
		string.format("(%.1f, %.1f)", (r1[1] + r1[3]) / 2, r1[2]), string.format("(%.1f, %.1f)", r3[3], (r3[2] + r3[4]) / 2),
		string.format("(%.1f, %.1f)", (r2[1] + r2[3]) / 2, r2[2]), string.format("(%.1f, %.1f)", r4[1], (r4[2] + r4[4]) / 2),
	}
	check(table.concat(ends, " ") == table.concat(want, " "), "VIP rails: free ends " .. table.concat(ends, " "))
	local members, corners = 0, 0
	for _, ps in stripPieces do
		members += count(ps, "member")
		corners += count(ps, "corner")
	end
	check(members == #Plan.VIP_RAILS and corners == 0, string.format(
		"VIP rail LED strips: %d members (lights) for %d rails, %d corner pieces", members, #Plan.VIP_RAILS, corners))
	-- the side member runs to the north member's outer face, the north one starts on its inner face
	local side, north = stripPieces[1][1], stripPieces[1][2]
	local _, sy1 = extent(side, 2)
	local nx0 = extent(north, 1)
	local cy = (r3[2] + r3[4]) / 2
	local cx = (r1[1] + r1[3]) / 2
	check(near(sy1, cy + w) and near(nx0, cx + w), string.format(
		"VIP rail LED strips: the west strip runs to y %.2f (was %.2f), the north one starts at x %.2f (was %.2f)", sy1,
		r1[4], nx0, r3[1]))
end

-- 3. The glass bar (survey G7) ---------------------------------------------------------------
do
	local z0 = zL - D.FINISH_T
	local bg, bt = Plan.BAR_GLASS, Plan.BAR_GLASS_T
	local mw = D.MULLION
	-- Facade.glassLine's glass between its door jambs, and its end mullions (endA0 / endA1)
	local function lineRecords(list, name, line, openings, ends)
		local segs, pos = {}, line.a0
		for _, o in openings do
			table.insert(segs, { pos, o[1] - mw })
			pos = o[2] + mw
		end
		table.insert(segs, { pos, line.a1 })
		local function on(path, a0, a1, c0, c1, finish)
			if line.axis == "x" then
				box(list, path, a0, line.c + c0, z0, a1, line.c + c1, zC, finish)
			else
				box(list, path, line.c + c0, a0, z0, line.c + c1, a1, zC, finish)
			end
		end
		for i, s in segs do
			on(name .. ".Glass" .. i, s[1], s[2], -G, G, P.Glass)
		end
		if ends then
			on(name .. ".MullionEnd0", line.a0, line.a0 + mw, -D.MULLION_D / 2, D.MULLION_D / 2, P.Fin)
			on(name .. ".MullionEnd1", line.a1 - mw, line.a1, -D.MULLION_D / 2, D.MULLION_D / 2, P.Fin)
		end
	end
	-- before
	local old = {}
	lineRecords(old, "GlassNorth", { axis = "x", c = bg[4] - bt / 2, a0 = bg[1], a1 = bg[3] }, { Plan.BAR_DOOR }, true)
	lineRecords(old, "GlassWest", { axis = "y", c = bg[1] + bt / 2, a0 = bg[2], a1 = bg[4] - bt }, {})
	lineRecords(old, "GlassEast", { axis = "y", c = bg[3] - bt / 2, a0 = bg[2], a1 = bg[4] - bt }, {})
	-- the side glass stops bt / 2 - G short of the north glass, which runs as far past its outer face
	local miss = bt / 2 - G
	local res = audit(old)
	local ok = #res.offenders == 2
	for _, o in res.offenders do
		ok = ok and near(o.gap, miss)
	end
	check(ok, string.format("glass bar before: %s; want 2, each gap %.3f", (summary(res)), miss))
	local oldMullion = bg[1] + mw / 2
	-- after
	local run, lines = Club.glassBarLines(z0, zC)
	local pieces = J.plan(run.points, run.section, run.opts)
	after(audit(pieceRecords(pieces, key(run.finish), "BarRun", {})), "glass bar (the planned run)", "corner", 2)
	local built, byName = {}, {}
	for _, b in lines do
		byName[b.name] = b.line
		if b.line.axis == "x" then
			lineRecords(built, b.name, b.line, { Plan.BAR_DOOR }, true)
		else
			lineRecords(built, b.name, b.line, {})
		end
	end
	after(audit(built), "glass bar (the glass as Facade.glassLine builds it from the lines)", "corner", 2)
	local n, w, e = byName.GlassNorth, byName.GlassWest, byName.GlassEast
	local xw, xe = bg[1] + bt / 2, bg[3] - bt / 2
	check(near(n.a0 + mw / 2, xw) and near(n.a1 - mw / 2, xe), string.format(
		"glass bar: the end mullions are centred on the side lines' planes x %.2f and %.2f (was %.2f, %.2f off)",
		n.a0 + mw / 2, n.a1 - mw / 2, oldMullion, xw - oldMullion))
	check(near(w.a1, bg[4] - bt / 2 - G) and near(e.a1, w.a1) and near(w.a0, bg[2]) and near(e.a0, bg[2]),
		string.format("glass bar: the side lines run %.2f..%.2f (was %.2f..%.2f), onto the north glass's inner face", w.a0,
			w.a1, bg[2], bg[4] - bt))
	check(near(n.a0, xw - G) and near(n.a1, xe + G) and near(n.c, bg[4] - bt / 2) and near(w.c, xw) and near(e.c, xe),
		string.format("glass bar: the north line runs %.2f..%.2f (was %.2f..%.2f), to the side glasses' outer faces", n.a0,
			n.a1, bg[1], bg[3]))
	check(count(pieces, "corner") == 0, "glass bar: no corner pieces (the end mullions cover the corners)")
end

-- 4. ECLIPSE's north glass lines (survey L1) --------------------------------------------------
do
	-- Build.luau clubRig's inputs
	local PLATE, GI = Plan.PLATE, Plan.GLASS_IN
	local a0, a1 = Plan.INT_X + Plan.INT_WALL, PLATE - (GI + D.MULLION_D / 2)
	local args = { "x", PLATE - GI, -1, a0, a1, GI, Plan.FIN_STEP, zL, zC }
	local l, mu = D.CLUB_LINE, D.MULLION
	local zs, zh = zL + mu, zC - mu
	local face = PLATE - GI - D.MULLION_D / 2
	-- before: Club.glassLines as it built them (Fitout.offFace, 0..l off the face toward the room)
	local stops = { a0 }
	local a = GI + math.ceil((a0 - GI) / Plan.FIN_STEP) * Plan.FIN_STEP
	while a < a1 do
		if a > a0 then
			table.insert(stops, a)
		end
		a += Plan.FIN_STEP
	end
	table.insert(stops, a1)
	local old = {}
	for i = 1, #stops - 1 do
		local s0 = i > 1 and stops[i] + mu / 2 or stops[i]
		local s1 = i < #stops - 1 and stops[i + 1] - mu / 2 or stops[i + 1]
		box(old, "Line" .. i .. "h", s0, face - l, zs - l, s1, face, zs, Kit.Finish.ClubLine)
		if i < #stops - 1 then
			local s = stops[i + 1]
			box(old, "Line" .. i .. "v", s - l / 2, face - l, zs, s + l / 2, face, zh, Kit.Finish.ClubLine)
		end
	end
	local nT = #stops - 2 -- an upright at every mullion between the ends
	-- each T: both bays' lines stop (MULLION - CLUB_LINE) / 2 short of the upright (two corners), and
	-- MULLION apart from each other (an end joint), and the upright lands on nothing
	local res = audit(old)
	local corners, ends = 0, 0
	for _, o in res.offenders do
		if o.kind == "corner" and near(o.gap, (mu - l) / 2) and near(o.plane, 0) and near(o.height, 0) then
			corners += 1
		elseif o.kind == "end" and near(o.gap, mu) and near(o.plane, 0) and near(o.height, 0) then
			ends += 1
		end
	end
	check(#res.offenders == 3 * nT and corners == 2 * nT and ends == nT, string.format(
		"glass lines before: %s; %d Ts, each two corners %.3f short and the sill line broken %.3f", (summary(res)), nT,
		(mu - l) / 2, mu))
	-- after
	local runs = Club.glassLineRuns(table.unpack(args))
	local list, parts, lastOrder = {}, 0, 0
	local hMin, hMax = math.huge, -math.huge
	local uprightsOk = true
	for _, r in runs do
		local ps = J.plan(r.points, r.section, r.opts)
		pieceRecords(ps, key(Kit.Finish.ClubLine), "Line" .. r.order, list)
		parts += #ps
		lastOrder = math.max(lastOrder, r.order)
		for _, p in ps do
			local x0, x1 = extent(p, 1)
			local y0, y1 = extent(p, 2)
			local z0, z1 = extent(p, 3)
			uprightsOk = uprightsOk and near(y0, face - l) and near(y1, face)
			if z1 - z0 > l + EPS then
				-- an upright: on its mullion's centre line, sill to head
				uprightsOk = uprightsOk and near((x0 + x1) / 2, stops[r.order + 1]) and near(z0, zs) and near(z1, zh)
			else
				uprightsOk = uprightsOk and near(z0, zs - l) and near(z1, zs)
				hMin, hMax = math.min(hMin, x0), math.max(hMax, x1)
			end
		end
	end
	local res2 = audit(list)
	check(#res2.offenders == 0 and res2.joints.corner >= nT and res2.joints["end"] == nT, string.format(
		"glass lines after: %s", (summary(res2))))
	check(parts == #old and lastOrder == #stops - 1 and uprightsOk and near(hMin, a0) and near(hMax, a1), string.format(
		"glass lines: %d parts (was %d), orders 1..%d, uprights unchanged, the sill line %.2f..%.2f at one depth", parts, #old,
		lastOrder, hMin, hMax))
end

print(string.format("%d checks, %d failures", checks, #failures))
if #failures > 0 then
	error("FAILED: " .. table.concat(failures, "; "))
end
print("ALL PASS")
