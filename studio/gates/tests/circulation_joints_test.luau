-- Offline tests of Build/Circulation's geometry (phase 5c3: restrooms, lift lobbies, the stair's detail): the
-- pure functions mirror render_plan.py's restroom block (_rr_rooms, _rr_fit, _lobby_pieces), and every run and
-- linear member the zones build meets its neighbours (Kit.Joint.plan -> Kit.Joint.audit, 0 offenders), on plain
-- numbers: no Roblox runtime. Plan, Kit, Circulation and Stair are passed in as source text and loaded in a shim
-- environment (as joints_test.luau's). Run from the repo root:
--   luau studio/gates/tests/circulation_joints_test.luau -a "$(cat studio/build/Plan.luau)" \
--     "$(python3 studio/gates/kit_source.py)" "$(cat studio/build/Build/Circulation.luau)" "$(cat studio/build/Build/Stair.luau)"
-- Stair.luau must carry Stair.guardRuns, and Plan GUARD_JOINT_W and GUARD_JOINT_E (both 5j-shell's); before that
-- merge pass that branch's Stair.luau and a Plan with its two GUARD_JOINT lines added.
-- Prints one line per check and "ALL PASS" or the failures; errors on a failure.
local planSrc, kitSrc, circSrc, stairSrc = ...
assert(planSrc and kitSrc and circSrc and stairSrc, "pass Plan, Kit, Circulation and Stair source (see the header)")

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

local function load(src, name, scriptObj)
	local env = setmetatable({
		script = scriptObj,
		require = function(x)
			return x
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
local Kit = load(kitSrc, "Kit", { Parent = { Plan = Plan } })
local stairScript = { Parent = { Parent = { Kit = Kit }, Facade = {} } }
local Stair = load(stairSrc, "Stair", stairScript)
local FACING = { N = 0, S = 180, W = 90, E = -90 }
local C = load(circSrc, "Circulation", {
	Parent = { Parent = { Kit = Kit }, Walls = {}, Fitout = { FACING = FACING }, Stair = Stair },
})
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
local function near(a, b)
	return math.abs(a - b) <= 1e-9
end

-- a finish's gate key (the gate reads Material and Color)
local function key(f)
	return tostring(f[1]) .. string.format(":%.4f,%.4f,%.4f", f[2].R, f[2].G, f[2].B)
end
-- an axis-aligned plan box as a gate record
local function box(list, path, x0, y0, z0, x1, y1, z1, f)
	table.insert(list, { path = path, shape = "Block", pos = { (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2 },
		axes = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }, size = { math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0) },
		key = key(f) })
end
-- a run's planned pieces as gate records
local function runRecords(list, r)
	for i, p in J.plan(r.points, r.section, r.opts) do
		table.insert(list, { path = r.name .. "." .. p.role .. i, shape = p.shape, pos = p.centre, axes = { p.x, p.y, p.z },
			size = p.size, key = key(r.finish) })
	end
end
local function audit(list, what)
	local a = J.audit(list, { up = J.UP })
	local j = a.joints
	print(string.format("  %s: %d records, %d members, %d families; corner %d, tee %d, end %d, lap %d; met %d", what,
		a.records, a.members, a.families, j.corner, j.tee, j["end"], j.lap, a.met))
	for k, o in a.offenders do
		if k <= 12 then
			print(string.format("    offender %s %s / %s gap %.3f plane %.3f height %.3f at (%.2f, %.2f, %.2f)", o.kind, o.a,
				o.b, o.gap, o.plane, o.height, o.at[1], o.at[2], o.at[3]))
		end
	end
	return a
end

-- 1. the pair mirrors render_plan.py (its printed restroom check: doors, stall sizes, vanity, aisle) -------------
local expect = {
	main = { doors = { { 84, 90 }, { 91, 97 } }, stallW = 14.3 / 3, aisle = 8.4, room = { 15.4, 14.3 } },
	lower = { doors = { { 49, 55 }, { 57, 63 } }, stallW = 14.8 / 3, aisle = 23.2, room = { 30.2, 14.8 } },
}
for _, level in { "main", "lower" } do
	local e = expect[level]
	for i, rm in C.rooms(level) do
		local r = rm.room
		check(near(rm.door[1], e.doors[i][1]) and near(rm.door[2], e.doors[i][2]),
			string.format("%s %s: door at y %g-%g (render_plan %g-%g)", level, rm.key, rm.door[1], rm.door[2], e.doors[i][1],
				e.doors[i][2]))
		check(math.abs(r[3] - r[1] - e.room[1]) < 1e-6 and math.abs(r[4] - r[2] - e.room[2]) < 1e-6,
			string.format("%s %s: room %.2f x %.2f", level, rm.key, r[3] - r[1], r[4] - r[2]))
		local stalls, vanity, _, aisle = C.fit(r, rm.door)
		check(#stalls == Plan.RR_STALLS_MAX and math.abs(stalls[1][4] - stalls[1][2] - e.stallW) < 1e-6,
			string.format("%s %s: %d stalls %.2f wide", level, rm.key, #stalls, stalls[1][4] - stalls[1][2]))
		check(math.abs(aisle - e.aisle) < 1e-6 and math.abs(vanity[4] - vanity[2] - 8.2) < 1e-6,
			string.format("%s %s: aisle %.2f, vanity %.2f long", level, rm.key, aisle, vanity[4] - vanity[2]))
		-- as built (lined): the stalls still at least RR_STALL_W wide, the aisle at least CLEAR_AISLE, every stall door
		-- inside its stall's front
		local lr = C.lined(r)
		local ls, lv, _, la = C.fit(lr, rm.door)
		check(ls[1][4] - ls[1][2] >= Plan.RR_STALL_W and la >= Plan.CLEAR_AISLE,
			string.format("%s %s lined: stalls %.2f wide, aisle %.2f", level, rm.key, ls[1][4] - ls[1][2], la))
		local _, doors = C.stallPanels(ls, lr, 0)
		local inside = true
		for k, d in doors do
			inside = inside and d[1] > ls[k][2] and d[2] < ls[k][4]
		end
		check(inside and lv[2] >= lr[2] and lv[4] <= lr[4], string.format("%s %s lined: stall doors and vanity fit", level,
			rm.key))
	end
	local benches = {}
	for _, p in C.lobbyPieces(level) do
		if p.name == "bench" then
			table.insert(benches, p.rect)
		end
	end
	check(benches[2][1] - benches[1][3] >= Plan.CLEAR_PRIMARY - 1e-6,
		string.format("%s lobby: %.2f between the benches (need %d)", level, benches[2][1] - benches[1][3],
			Plan.CLEAR_PRIMARY))
end

-- 2. joints: every run and linear member of each zone, one audit per zone ---------------------------------------
local F = Kit.Finish
for _, level in { "main", "lower" } do
	local list = {}
	for _, r in C.runs(level) do
		runRecords(list, r)
	end
	local zF = level == "main" and Plan.Z_MAIN or Plan.Z_LOWER
	local zTop = zF + Plan.LOBBY_H + D.LOBBY_CEILING_T
	local zB = zF - D.FINISH_T
	local b = level == "main" and Plan.RR_BLOCK_MAIN or Plan.RR_BLOCK_LOWER
	local x0, y0, x1, y1 = b[1], b[2], b[3], b[4]
	local t, ym = Plan.RR_WALL, (b[2] + b[4]) / 2
	local rooms = C.rooms(level)
	if level == "main" then
		box(list, "Pier", x1 - t, rooms[1].door[2], zB, x1, rooms[2].door[1], zTop, F.RestroomBlock)
		for _, rm in rooms do
			box(list, "Lintel", x1 - t, rm.door[1], zF + Plan.DOOR_H, x1, rm.door[2], zTop, F.RestroomBlock)
		end
		box(list, "Partition", x0 + t, ym - t / 2, zB, x1 - t, ym + t / 2, zTop, F.RestroomBlock)
	else
		-- the new front, and 5c2's room shell round it (Systems.Lower: walls from FINISH_T under the floor to FINISH_T
		-- over the ceiling, the front open from ROOM_OPEN_INSET up to DOOR_H)
		local zC = Plan.Z_LOWER_CEIL + D.FINISH_T
		local o0, o1 = y0 + Plan.ROOM_OPEN_INSET, y1 - Plan.ROOM_OPEN_INSET
		local pos = o0
		for _, rm in rooms do
			box(list, "Front", x1 - t, pos, zB, x1, rm.door[1], zF + Plan.DOOR_H, F.RestroomFront)
			pos = rm.door[2]
		end
		box(list, "Front", x1 - t, pos, zB, x1, o1, zF + Plan.DOOR_H, F.RestroomFront)
		box(list, "Partition", x0, ym - t / 2, zB, x1 - t, ym + t / 2, zTop, F.RestroomBlock)
		box(list, "Shell_S", x0, y0, zB, x1, y0 + t, zC, F.RoomWall)
		box(list, "Shell_N", x0, y1 - t, zB, x1, y1, zC, F.RoomWall)
		box(list, "Shell_FrontS", x1 - t, y0, zB, x1, o0, zC, F.RoomWall)
		box(list, "Shell_FrontN", x1 - t, o1, zB, x1, y1, zC, F.RoomWall)
		box(list, "Shell_Head", x1 - t, o0, zF + Plan.DOOR_H, x1, o1, zC, F.RoomWall)
	end
	for i = 1, #rooms - 1 do
		box(list, "CasingPost", x1, rooms[i].door[2], zF, x1 + D.RR_CASING_D, rooms[i + 1].door[1], zF + Plan.DOOR_H,
			F.RestroomTrim)
	end
	for _, rm in rooms do
		local lr = C.lined(rm.room)
		local stalls = C.fit(lr, rm.door)
		local panels, _, xf0, xf1 = C.stallPanels(stalls, lr, zF)
		for _, p in panels do
			box(list, p.name, p.rect[1], p.rect[2], p.z0, p.rect[3], p.rect[4], p.z1, F.Stall)
		end
		local xc, hr = (xf0 + xf1) / 2, D.RR_HEADRAIL / 2
		local z1 = zF + D.RR_STALL_TOP
		box(list, "Headrail", xc - hr, lr[2], z1, xc + hr, lr[4], z1 + D.RR_HEADRAIL, F.RestroomTrim)
	end
	local a = audit(list, level)
	check(#a.offenders == 0, string.format("%s: 0 joint offenders (%d)", level, #a.offenders))
end

-- the stair: the cap rail from the guards' runs, and the nosing strips
do
	local list = {}
	local caps = C.runs("stair")
	check(#caps == #C.guardRuns(), string.format("stair: a cap on every guard run (%d)", #caps))
	for _, r in caps do
		runRecords(list, r)
	end
	local vy1, ly = Plan.VOID[4], Plan.LANDING_Y
	local w0, w1 = Plan.FLIGHT_W[1][1], Plan.FLIGHT_W[1][2]
	local e0, e1 = Plan.FLIGHT_W[2][1], Plan.FLIGHT_W[2][2]
	local n = (Plan.Z_MAIN - Plan.Z_LANDING) // Plan.STAIR_RISER
	local gt, gw = D.DIFFUSER_T, D.GLOW_W
	for k = 0, n - 1 do
		local y, z = vy1 - k * Plan.STAIR_TREAD, Plan.Z_MAIN - k * Plan.STAIR_RISER
		box(list, "NosingW" .. k, w0, y - gt, z - gw, w1, y, z, F.Nosing)
		local ye, ze = ly + (k + 1) * Plan.STAIR_TREAD, Plan.Z_LANDING - k * Plan.STAIR_RISER
		box(list, "NosingE" .. k, e0, ye, ze - gw, e1, ye + gt, ze, F.Nosing)
	end
	local a = audit(list, "stair")
	check(#a.offenders == 0, string.format("stair: 0 joint offenders (%d)", #a.offenders))
	-- each sloped cap sits on its glass: its underside on the glass's top edge at both ends
	for i, g in C.guardRuns() do
		local s, c = g.section, caps[i]
		if not s.z0 then
			for _, k in { 1, #g.points } do
				local p, q = g.points[k], c.points[k]
				local u = { g.points[#g.points][1] - g.points[1][1], g.points[#g.points][2] - g.points[1][2],
					g.points[#g.points][3] - g.points[1][3] }
				local l = math.sqrt(u[1] ^ 2 + u[2] ^ 2 + u[3] ^ 2)
				local cosA = math.sqrt(u[1] ^ 2 + u[2] ^ 2) / l
				local glassTop = p[3] + s.across / 2 / cosA
				local capBottom = q[3] - D.CAP_RAIL_H / 2 / cosA
				check(math.abs(glassTop - capBottom) < 1e-9, string.format("stair: %s cap on its glass at point %d", g.name, k))
			end
		end
	end
end

print(string.format("%d checks, %d failures", checks, #failures))
if #failures > 0 then
	error("FAILED: " .. table.concat(failures, "; "))
end
print("ALL PASS")
