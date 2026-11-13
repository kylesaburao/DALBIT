-- Offline joints test of the room of GUST's cladding (Build/Room: the base, the band, the frame caps and the upper band,
-- brief 66 answer 21.23, and their near-view detail, design section 15): every piece Room.specs lists, its runs planned by Kit.Joint.plan exactly as Kit.run builds
-- them and its boxes as the gate reads them, audited by Kit.Joint.audit and Kit.Joint.coplanar, the joints gate's
-- geometry: 0 offenders and 0 coplanar overlaps among the pieces, and none against the facade bays the frame caps
-- stand on (Facade.bayRuns of every facade line, without fins). Room.specs asserts the keep-outs as it runs; the frame
-- caps stand Kit.Room.Caps.D in from the plate edge at their set's Kit.Room.Caps levels; the detail's classes at the
-- design's counts (kjoint 96, capjoint 112, bandplate 316: Room 1,408). Prints the pieces' count by part name and each
-- element's fingerprint. No Roblox runtime: the sources are passed in as text and loaded in a shim
-- environment (as hall_joints_test.luau). Run from the repo root:
--   python3 studio/gates/luau_bundle.py studio/gates/tests/room_joints_test.luau studio/build/Plan.luau kit studio/build/Build/Facade.luau studio/build/Snapshot.luau studio/build/Build/Room.luau
-- Prints one line per check and "ALL PASS" or the failures; errors on a failure.
local planSrc, kitSrc, facadeSrc, snapshotSrc, roomSrc = ...
assert(
	planSrc and kitSrc and facadeSrc and snapshotSrc and roomSrc,
	"pass Plan.luau, Kit.luau, Facade.luau, Snapshot.luau and Room.luau source as arguments (see the header)"
)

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

local KIT, PLAN = {}, {} -- the sentinels the shim's script-path require resolves
local KIT_PATH, FACADE_PATH, SNAPSHOT_PATH = "../Kit", "./Facade", "../Snapshot" -- Room's string requires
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
local Facade = load(facadeSrc, "Facade", { [KIT] = Kit })
local Snapshot = load(snapshotSrc, "Snapshot", {})
local Room = load(roomSrc, "Room", { [KIT_PATH] = Kit, [FACADE_PATH] = Facade, [SNAPSHOT_PATH] = Snapshot })
local J, R = Kit.Joint, Kit.Room
local EPS = 1e-6 -- float tolerance in studs, as Room's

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

local function blockRecord(list, path, k, b)
	table.insert(list, {
		path = path,
		shape = "Block",
		pos = { (b[1] + b[4]) / 2, (b[2] + b[5]) / 2, (b[3] + b[6]) / 2 },
		axes = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } },
		size = { b[4] - b[1], b[5] - b[2], b[6] - b[3] },
		key = k,
	})
end

local function runRecords(list, path, k, points, section, opts)
	for i, p in J.plan(points, section, opts) do
		table.insert(list, {
			path = path .. "." .. p.role .. i,
			shape = p.shape,
			pos = p.centre,
			axes = { p.x, p.y, p.z },
			size = p.size,
			key = k,
		})
	end
end

-- a Room spec's records, each path "<element>.<part>_<n>"
local function specRecords(list, specs)
	for n, s in specs do
		local k, path = key(R.Finish[s.role]), s.element .. "." .. s.name .. "_" .. n
		local b = s.box
		if b ~= nil then
			blockRecord(list, path, k, { b.x0, b.y0, b.z0, b.x1, b.y1, b.z1 })
		else
			runRecords(list, path, k, s.run.points, s.run.section, s.run.opts)
		end
	end
	return list
end

local function summary(res)
	local j = res.joints
	return string.format(
		"%d records, %d members, joints corner %d tee %d end %d lap %d, %d offenders",
		res.records,
		res.members,
		j.corner,
		j.tee,
		j["end"],
		j.lap,
		#res.offenders
	)
end

local function report(offenders)
	for i, o in offenders do
		if i > 10 then
			break
		end
		print(
			string.format("    %s gap %.4f plane %.4f height %.4f  %s | %s", o.kind, o.gap, o.plane, o.height, o.a, o.b)
		)
	end
end

local function reportOverlaps(overlaps)
	for i, o in overlaps do
		if i > 10 then
			break
		end
		print(string.format("    %s | %s area %.4f", o.a, o.b, o.area))
	end
end

-- 1. the specs, asserted against the keep-outs; their parts by name -------------------------------
local specs
do
	local ok, err = pcall(function()
		specs = Room.specs()
	end)
	check(
		ok,
		"Room.specs: every piece inside the plate and clear of the keep-outs" .. (ok and "" or (": " .. tostring(err)))
	)
	if not ok then
		error("FAILED: " .. tostring(err))
	end
	local byName, names, total = {}, {}, 0
	for _, s in specs do
		local n = if s.box ~= nil then 1 else #J.plan(s.run.points, s.run.section, s.run.opts)
		if byName[s.name] == nil then
			byName[s.name] = 0
			table.insert(names, s.name)
		end
		byName[s.name] += n
		total += n
	end
	for _, name in names do
		print(string.format("  %-12s %d", name, byName[name]))
	end
	print(string.format("  parts %d", total))
	local P = R.Names.Part
	for _, want in { { P.KerbJoint, 96 }, { P.CapJoint, 112 }, { P.BandPlate, 316 } } do
		local got = byName[want[1]] or 0
		check(got == want[2], string.format("%s: %d parts (want %d)", want[1], got, want[2]))
	end
	check(total == 1408, string.format("Room: %d parts (want 1408)", total))
	for _, e in Room.elements(specs) do
		print(string.format("  element %-16s pieces %3d fingerprint %d", e.name, #e.pieces, Room.fingerprint(e)))
	end
end

-- 1b. the declared contacts (Room.Declared, b6's ruling): each class's overreach is Kit.Detail.COPLANAR_SET, and no
-- piece of it passes the plate's keep-out by more ------------------------------------------------------------------
do
	local plate, names = R.KeepOut.Plate, {}
	for name in Room.Declared do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		local by, worst = Room.Declared[name], 0
		for _, s in specs do
			if s.name == name then
				for _, b in Room.bounds(s) do
					worst = math.max(
						worst,
						plate[1] - b.x0,
						plate[2] - b.y0,
						plate[3] - b.z0,
						b.x1 - plate[4],
						b.y1 - plate[5],
						b.z1 - plate[6]
					)
				end
			end
		end
		print(string.format("ACCEPTED %s overreach %.3f (measured %.3f)", name, by, worst))
		check(
			by == Kit.Detail.COPLANAR_SET and worst <= by + EPS,
			string.format("%s: overreach %.3f is COPLANAR_SET, no piece past it", name, by)
		)
	end
end

-- 2. each package alone, then the whole cladding together ----------------------------------------
-- (the detail stands on its hosts' faces, which fill the gaps between its strips and plates, so it is audited with
-- them, in the whole cladding)
for _, pkg in { { "base", Room.base() }, { "band", Room.band() }, { "caps", Room.caps() }, { "upper", Room.upper() } } do
	local res = J.audit(specRecords({}, pkg[2]), { up = J.UP })
	check(#res.offenders == 0, pkg[1] .. ": " .. summary(res))
	report(res.offenders)
end
local mine = specRecords({}, specs)
do
	local res = J.audit(mine, { up = J.UP })
	check(#res.offenders == 0, "the cladding together: " .. summary(res))
	report(res.offenders)
	local cop = J.coplanar(mine)
	check(
		#cop.overlaps == 0,
		string.format("the cladding together: %d faces, %d coplanar overlaps", cop.faces, #cop.overlaps)
	)
	reportOverlaps(cop.overlaps)
end

-- 3. the cladding with the facade bays (glass, sills, heads, mullions and corner posts, no fins) ---------------------------
do
	local sets = {
		{ lines = Facade.mainLines(), z0 = Plan.Z_MAIN, z1 = Plan.Z_SOFFIT },
		{ lines = Facade.lowerLines(), z0 = Plan.Z_LOWER, z1 = Plan.Z_LOWER_CEIL },
	}
	local list = table.clone(mine)
	for _, set in sets do
		for _, line in set.lines do
			local o = line.opts or {}
			local bays = Facade.bayRuns(line, set.z0, set.z1, set.z0, set.z1, {
				noFins = true,
				cornerA0 = o.cornerA0,
				cornerA1 = o.cornerA1,
				postA0 = o.postA0,
				postA1 = o.postA1,
			})
			for i, r in bays.runs do
				runRecords(
					list,
					"Facade" .. line.name .. "." .. r.name .. i,
					key(r.finish),
					r.points,
					r.section,
					r.opts
				)
			end
			for i, p in bays.posts do
				blockRecord(list, "Facade" .. line.name .. "." .. p.name .. "_" .. i, key(p.finish), p.box)
			end
		end
	end
	local own = {}
	for _, r in mine do
		own[r.path] = true
	end
	local function isMine(path)
		return own[path] == true
	end
	local res = J.audit(list, { up = J.UP })
	local ours = {}
	for _, o in res.offenders do
		if isMine(o.a) or isMine(o.b) then
			table.insert(ours, o)
		end
	end
	check(
		#ours == 0,
		string.format("the cladding with the facade bays: %s; %d offenders with a Room piece", summary(res), #ours)
	)
	report(ours)
	local cop = J.coplanar(list)
	local overlaps = {}
	for _, o in cop.overlaps do
		if isMine(o.a) or isMine(o.b) then
			table.insert(overlaps, o)
		end
	end
	check(
		#overlaps == 0,
		string.format("the cladding with the facade bays: %d coplanar overlaps with a Room piece", #overlaps)
	)
	reportOverlaps(overlaps)
end

-- 4. the frame caps: Kit.Room.Caps.D in from the plate edge, CapT thick, at their set's levels ----------------------------
do
	local P, d0 = Plan.PLATE, R.Caps.D[1]
	local levels = { R.Caps.Main, R.Caps.Lower }
	local bad, n = 0, 0
	for _, s in Room.caps() do
		local boxes = {}
		if s.box ~= nil then
			table.insert(boxes, s.box)
		else
			for _, p in J.plan(s.run.points, s.run.section, s.run.opts) do
				local h = { 0, 0, 0 }
				for i, axis in { p.x, p.y, p.z } do
					for k = 1, 3 do
						h[k] += math.abs(axis[k]) * p.size[i] / 2
					end
				end
				local c = p.centre
				table.insert(boxes, {
					x0 = c[1] - h[1],
					y0 = c[2] - h[2],
					z0 = c[3] - h[3],
					x1 = c[1] + h[1],
					y1 = c[2] + h[2],
					z1 = c[3] + h[3],
				})
			end
		end
		for _, b in boxes do
			n += 1
			local near = math.min(b.x0, b.y0, P - b.x1, P - b.y1)
			local thin = math.min(b.x1 - b.x0, b.y1 - b.y0)
			local level = false
			for _, z in levels do
				level = level or (math.abs(b.z0 - z[1]) < EPS and math.abs(b.z1 - z[2]) < EPS)
			end
			if math.abs(near - d0) > EPS or math.abs(thin - R.CapT) > EPS or not level then
				bad += 1
			end
		end
	end
	check(bad == 0, string.format("frame caps: %d parts, %d off Kit.Room.Caps.D, CapT or the Caps levels", n, bad))
end

print(string.format("%d checks, %d failures", checks, #failures))
if #failures > 0 then
	error("FAILED: " .. table.concat(failures, "; "))
end
print("ALL PASS")
