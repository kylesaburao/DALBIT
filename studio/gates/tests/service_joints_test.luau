-- Offline proof that phase 5c3's Build/Service runs pass the joints gate: every linear run Service builds through
-- Kit.run (Service.Runs: the pass gantry, the meat rail, the pot rack, the walk-in frame, the lean ledges, the light
-- strings, the umbrella valances, the lounger frames, the baduk border, the herb edge, the drinks cart's frame, canopy
-- and counter edge) is planned by Kit.Joint.plan
-- from the same Plan inputs the build uses, and Kit.Joint.audit, the gate's own geometry, finds no offender in it,
-- together with the members of the same finish that Service builds beside it (the ticket rail, the hooks, the rods).
-- No Roblox runtime: Plan.luau, Kit.luau and Service.luau are passed in as source text and loaded in a shim
-- environment (as studio/gates/tests/joints_test.luau). Run from the repo root:
--   python3 studio/gates/luau_bundle.py studio/gates/tests/service_joints_test.luau studio/build/Plan.luau \
--     kit studio/build/Build/Service.luau
-- Prints one line per check and "ALL PASS" or the failures; errors on a failure.
local planSrc, kitSrc, serviceSrc = ...
assert(planSrc and kitSrc and serviceSrc, "pass Plan.luau, Kit.luau and Service.luau source as arguments (see the header)")

-- shims ---------------------------------------------------------------------------------------
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local V3
V3 = {
	__add = function(a, b)
		return V3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
	end,
}
function V3.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end

local function load(src, name, required)
	local env = setmetatable({
		script = { Parent = { Parent = {}, Plan = "Plan" } },
		require = function()
			return required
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
local Service = load(serviceSrc, "Service", Kit)
local J, D, R = Kit.Joint, Kit.Detail, Service.Runs

-- checks ----------------------------------------------------------------------------------------
local failures, checks = {}, 0
local function check(ok, what)
	checks += 1
	print((ok and "pass " or "FAIL ") .. what)
	if not ok then
		table.insert(failures, what)
	end
end

-- a run's pieces as gate records of one finish (key)
local function runRecords(spec, key, list, label)
	list = list or {}
	for i, p in J.plan(spec.points, spec.section, spec.opts) do
		table.insert(list, { path = label .. "." .. p.role .. i, shape = p.shape, pos = p.centre, axes = { p.x, p.y, p.z },
			size = p.size, key = key })
	end
	return list
end
-- an axis-aligned plan box as a gate record
local function boxRecord(list, label, key, x0, y0, z0, x1, y1, z1)
	table.insert(list, { path = label, shape = "Block", pos = { (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2 },
		axes = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }, size = { x1 - x0, y1 - y0, z1 - z0 }, key = key })
end
local function clean(list, label, minJoints)
	local res = J.audit(list, { up = J.UP })
	local j = res.joints
	local n = j.corner + j.tee + j["end"] + j.lap
	check(#res.offenders == 0 and n >= (minJoints or 0), string.format(
		"%s: %d records, %d members, joints corner %d tee %d end %d lap %d, %d offenders", label, res.records,
		res.members, j.corner, j.tee, j["end"], j.lap, #res.offenders))
	for _, o in res.offenders do
		print(string.format("    %s gap %.4f plane %.4f height %.4f  %s | %s", o.kind, o.gap, o.plane, o.height, o.a, o.b))
	end
end
local function spread(a0, a1, n)
	local out, w = {}, (a1 - a0) / n
	for i = 1, n do
		table.insert(out, a0 + (i - 1 / 2) * w)
	end
	return out
end

-- the build's inputs (Build.luau's kitchenLayout, from Plan) ------------------------------------
local zM = Plan.Z_MAIN
local zTop = zM + Plan.COUNTER_Z
local zClear = zM + Plan.AVATAR_H + D.WALL_SHELF_CLEAR
local k, door = Plan.KITCHEN, Plan.KITCHEN_DOOR
local xWall = k[3] - Plan.ROOM_WALL
local leaf = { xWall - D.LEAF_T, door[2], xWall, door[2] + (door[2] - door[1]) }
local pp = Plan.KITCHEN_PASS
local px1 = math.min(pp[3], xWall)
if pp[2] < leaf[4] and pp[4] > leaf[2] then
	px1 = math.min(px1, leaf[1])
end
local pass = { pp[1], pp[2], px1, pp[4] }

-- 1. the pass gantry with its ticket rail (both stainless) ---------------------------------------
do
	local spec, zBar = R.passGantry(pass, zTop)
	local list = runRecords(spec, "Stainless", nil, "PassGantry")
	local w = D.GANTRY_W
	local x0, x1, y = spec.points[1][1] + w / 2, spec.points[4][1] - w / 2, spec.points[1][2]
	local yr, zr = y - w / 2, zBar + w / 2
	boxRecord(list, "TicketRail", "Stainless", x0, yr - D.TICKET_RAIL_D, zr - D.TICKET_RAIL_H, x1, yr, zr)
	clean(list, "pass gantry and ticket rail", 2)
end

-- 2. the meat rail with its hooks ---------------------------------------------------------------
do
	local zUnder = zClear + D.MEAT_CUT_L + D.RACK_HOOK_L
	local spec = R.meatRail(Plan.BUTCHER, zUnder, Plan.Z_RAFT)
	local list = runRecords(spec, "Stainless", nil, "MeatRail")
	local w, hw, y = D.MEAT_RAIL_W, D.RACK_HOOK_W / 2, spec.points[1][2]
	for i, x in spread(spec.points[1][1] + w, spec.points[4][1] - w, D.MEAT_CUTS) do
		boxRecord(list, "MeatHook" .. i, "Stainless", x - hw, y - hw, zUnder - D.RACK_HOOK_L, x + hw, y + hw, zUnder)
	end
	clean(list, "meat rail and hooks", 2)
end

-- 3. the pot rack with its rods and hooks -------------------------------------------------------
do
	local zUnder = zClear + D.HANGING_POT_H + D.RACK_HOOK_L
	local spec = R.potRack(Plan.KITCHEN_ISLAND, zUnder)
	local list = runRecords(spec, "Stainless", nil, "PotRack")
	local hh, hw, w = D.POT_RACK_ROD / 2, D.RACK_HOOK_W / 2, D.POT_RACK_W
	local pts = spec.points
	for i, p in pts do
		boxRecord(list, "PotRackRod" .. i, "Stainless", p[1] - hh, p[2] - hh, spec.section.z1, p[1] + hh, p[2] + hh,
			Plan.Z_RAFT)
	end
	for _, y in { pts[1][2], pts[4][2] } do
		for i, x in spread(pts[1][1] + w, pts[2][1] - w, D.POTS_PER_SIDE) do
			boxRecord(list, "PotHook" .. y .. "_" .. i, "Stainless", x - hw, y - hw, zUnder - D.RACK_HOOK_L, x + hw, y + hw,
				zUnder)
		end
	end
	clean(list, "pot rack, rods and hooks", 4)
end

-- 4. the walk-in door's frame -------------------------------------------------------------------
do
	local wy0 = 0
	for _, r in Plan.KITCHEN_SOUTH do
		if r[3] >= xWall then
			wy0 = math.max(wy0, r[4])
		end
	end
	wy0 += D.WALKIN_GAP
	clean(runRecords(R.walkInFrame(xWall, wy0, wy0 + D.WALKIN_W, zM, zM + D.WALKIN_H), "Stainless", nil, "WalkInFrame"),
		"walk-in frame", 2)
end

-- 5. the lean ledges, as Zones.Portal.Garden builds them: with Kit.Room.Built cut at the corridor ends' opening (answer
-- 21.19: Kit.Room.LeanRailEnd; a rail wholly east of it is not built), else from glass line to glass line ---------
local built, railEnd, westPost = Kit.Room.Built, Kit.Room.LeanRailEnd, Kit.Room.Post.West
for i, r in Plan.LEAN_RAILS do
	if not built or r[1] < railEnd then
		local spec = R.leanLedge(if built then { r[1], r[2], math.min(r[3], railEnd), r[4] } else r, zM)
		local list = runRecords(spec, "Oak", nil, "LeanLedge")
		local g = D.GLASS_T / 2
		local x1 = if built then westPost[1] else Plan.PORTAL_X1 - g
		local to = if built then "the west gate post's face" else "the glass line"
		check(
			math.abs(spec.points[1][1] - (Plan.INT_X + g)) < 1e-9 and math.abs(spec.points[2][1] - x1) < 1e-9,
			"lean ledge " .. i .. ": runs from the glass line to " .. to
		)
		clean(list, "lean ledge " .. i)
	end
end

-- 6. the light strings --------------------------------------------------------------------------
do
	local zLow = R.stringLow()
	check(zLow >= zM + Plan.DOOR_H + D.STRING_CLEAR and zLow >= zM + Plan.CABANA + D.STRING_CLEAR,
		string.format("light strings: lowest point %.2f over the floor, at least DOOR_H + STRING_CLEAR and over the cabanas",
			zLow - zM))
	for _, y in Plan.TERRACE_Y do
		clean(runRecords(R.stringWire(y, zLow), "Hood", nil, "StringWire"), "light string at y " .. y,
			D.STRING_SEGS - 1)
	end
end

-- 7. the umbrella valances and the lounger frames ------------------------------------------------
do
	local lx = Plan.LOUNGER_X
	local h = Plan.LOUNGER_HALF
	for _, row in Plan.LOUNGER_ROWS do
		local zSeat = zM + D.LOUNGER_Z + D.CUSHION_T
		local zs = zSeat - D.CUSHION_T - D.LOUNGER_SLAT_T
		local list = {}
		for _, x in lx do
			runRecords(R.loungerFrame({ x - h, row[1], x + h, row[2] }, zs - D.LOUNGER_RAIL_H, zs), "Oak", list,
				"Lounger" .. x)
		end
		clean(list, "lounger frames at y " .. row[1], 4 * #lx)
		local valances = {}
		for _, g in D.UMBRELLA_GAPS do
			local ux = (lx[g] + lx[g + 1]) / 2
			runRecords(R.umbrellaValance(ux, (row[1] + row[2]) / 2, zM + D.UMBRELLA_Z + D.FABRIC_T), "Fabric", valances,
				"Valance" .. ux)
		end
		clean(valances, "umbrella valances at y " .. row[1], 4 * #D.UMBRELLA_GAPS)
	end
end

-- 8. the baduk border and the herb edge ---------------------------------------------------------
do
	local g = Plan.GAME_TABLE
	clean(runRecords(R.badukBorder(g[1], g[2], zM), "Hood", nil, "BadukLine"), "baduk border", 4)
	local bay = Plan.PLANTER_BAYS[Plan.HERB_BAY + 1]
	clean(runRecords(R.herbEdge(bay, zM), "Oak", nil, "HerbEdge"), "herb box edge", 4)
end

-- 9. the ripple sheets stay between the water and RIPPLE_REACH -----------------------------------
do
	local M = Kit.Motion
	local worst = 0
	for _, c in Plan.CHANNELS do
		local half = (c[3] - c[1]) / 2 - D.KERB
		worst = math.max(worst, D.RIPPLE_T + 2 * (M.RippleAmplitude + half * math.sin(math.rad(M.RippleTilt))))
	end
	check(worst <= D.RIPPLE_REACH + 1e-9 and D.RIPPLE_REACH < Plan.CHANNEL_DROP,
		string.format("ripple sheets: reach %.3f over the water, under the floor's %.3f", D.RIPPLE_REACH,
			Plan.CHANNEL_DROP))
end

-- 10. the drinks cart (phase 6b2): its frame, canopy and counter edge; its footprint, headroom and fridge tiers --------
do
	local w = D.CART_POST
	local frame = {}
	for _, y in R.cartGableYs() do
		runRecords(R.cartGable(y), "CartBody", frame, "CartGable" .. y)
	end
	for i, q in R.cartRails() do
		runRecords(R.cartRail(q[1], q[2]), "CartBody", frame, "CartRail" .. i)
	end
	clean(frame, "cart frame: two gables (three turns each) and three rails", 6)
	local canopy, a = R.cartCanopy()
	local fabric = runRecords(canopy, "CartCanopy", nil, "CartCanopy")
	for i, v in R.cartValances() do
		boxRecord(fabric, "CartValance" .. i, "CartCanopy", v[1], v[2], v[3], v[4], v[5], v[6])
	end
	clean(fabric, "cart canopy and valances")
	local zTop = zM + Plan.COUNTER_Z
	clean(runRecords(R.cartEdge(zTop), "Brass", nil, "CartEdge"), "cart counter's brass edge", 4)
	-- every post and the counter stand inside the plan's footprint (the bench aisle is exactly CLEAR_AISLE)
	local F, cc = Plan.CART_RECT, Plan.CART_COUNTER
	local Rr = R.cartFrame()
	check(Rr[1] >= F[1] and Rr[2] >= F[2] and Rr[3] <= F[3] and Rr[4] <= F[4] and cc[1] >= F[1] and cc[3] <= F[3]
		and cc[2] >= F[2] and cc[4] <= F[4], "cart: the frame and the counter inside Plan.CART_RECT")
	-- the valances' lowest edge over a standing head
	local low = math.huge
	for _, v in R.cartValances() do
		low = math.min(low, v[3])
	end
	check(low - zM > Plan.AVATAR_H, string.format("cart: valances' underside %.2f over the floor, over AVATAR_H",
		low - zM))
	check(a > 0, string.format("cart canopy: pitched %.1f degrees", math.deg(a)))
	-- the fridges' two tiers of bottles fit under the shelf and under the glow (Fitout.vitrine's levels)
	local L = Service.cartLayout()
	local zb = zM + D.CART_FRIDGE_BASE
	local zc = L.zUnder - D.VITRINE_CAP_H
	local n = D.CART_FRIDGE_SHELVES
	local bottle = D.BOTTLE_H + D.NECK_H
	local ok = true
	local floorZ = zb
	for i = 1, n do
		local shelf = zb + i * (zc - zb) / (n + 1)
		ok = ok and floorZ + bottle < shelf - D.WALL_SHELF_T
		floorZ = shelf
	end
	ok = ok and floorZ + bottle < zc - D.DIFFUSER_T and D.CART_FRIDGE_BASE > D.KICK_H
	check(ok, "cart fridges: each tier's bottles clear the shelf or the glow above, the base over its kick")
	check(#L.stools >= 2, string.format("cart: %d stools", #L.stools))
end

print(string.format("%d checks, %d failures", checks, #failures))
if #failures > 0 then
	error("FAILED: " .. table.concat(failures, "; "))
end
print("ALL PASS")
