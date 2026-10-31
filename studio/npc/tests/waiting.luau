-- Offline tests of the lift halls' waiting spots (brief 24 item 6) on the real Plan, Kit and Circulation: in every
-- lift hall (G, 150, 151, 181) HouseRules.liftHall reads what the build lays out there and HouseRules.lobbySpots
-- (Kit.Npc.Waiting) gives each lift door its spots. Checked: every door has spots, or (its wall leaving none beside
-- it) a neighbour's for its party; they spread along the hall about Waiting.Gap apart on each free stretch (never
-- closer); each stands Waiting.Back from its door wall (a bench's depth plus Clear where
-- the hall has benches between its doors), beside the door openings and inside none of their spans, faces its own
-- door's middle and is nearest that door along the wall; none stands within Waiting.Clear of a call panel's or the
-- directory board's span, a piece in the hall (the benches, console, planters, the spawn pad), the staff teleport's landing or the hall's end
-- walls, nor in the middle walking line (the core door's span); every spot lies in Kit.Npc.Waiting.Zones with its
-- clearance; and a piece added to a hall (a vitrine) takes the spots near it away. Plan, Kit, Circulation and Stair
-- are passed in as source text and loaded in a shim environment (as studio/gates/tests/circulation_joints_test.luau's).
-- Run from the repo root:
--   luau studio/npc/tests/waiting.luau -a "$(cat studio/build/Plan.luau)" "$(cat studio/build/Kit.luau)" \
--     "$(cat studio/build/Build/Circulation.luau)" "$(cat studio/build/Build/Stair.luau)"
-- A fifth argument "plot" also prints each spot as a SPOT line (floor, door, x, y, toward x, toward y) and each
-- obstacle as PIECE and PANEL lines, for a plot. Prints one line per check and "ALL PASS" or the failures; errors on a
-- failure.
local planSrc, kitSrc, circSrc, stairSrc, mode = ...
assert(planSrc and kitSrc and circSrc and stairSrc, "pass Plan, Kit, Circulation and Stair source (see the header)")
local HouseRules = require("../HouseRules")
local Lifts = require("../../lifts/Lifts")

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
local V3 = {}
function V3.new(x, y, z)
	return { X = x or 0, Y = y or 0, Z = z or 0 }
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
local Stair = load(stairSrc, "Stair", { Parent = { Parent = { Kit = Kit }, Facade = {} } })
local Circulation = load(circSrc, "Circulation", {
	Parent = { Parent = { Kit = Kit }, Walls = {}, Fitout = { FACING = { N = 0, S = 180, W = 90, E = -90 } }, Stair = Stair },
})
local W, L = Kit.Npc.Waiting, Kit.Lifts

-- checks ----------------------------------------------------------------------------------------
local failures, checks = {}, 0
local function check(ok, what)
	checks += 1
	print((ok and "pass " or "FAIL ") .. what)
	if not ok then
		table.insert(failures, what)
	end
end
-- floating-point slack only
local EPS = 1e-6
local function dist(p, q)
	return math.sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2)
end
local function toRect(p, r)
	local dx = math.max(r[1] - p[1], 0, p[1] - r[3])
	local dy = math.max(r[2] - p[2], 0, p[2] - r[4])
	return math.sqrt(dx * dx + dy * dy)
end
local function within(p, r)
	return p[1] >= r[1] - EPS and p[1] <= r[3] + EPS and p[2] >= r[2] - EPS and p[2] <= r[4] + EPS
end

local doors = Lifts.doors(Plan)
local halls = { L.STREET, L.LOWER, L.MAIN, L.GARDEN }
check(#doors == #L.Banks * Plan.LIFTS_PER_BANK, string.format("%d lift doors, door i car i's", #doors))

for _, key in halls do
	local hall = HouseRules.liftHall(Plan, key, Kit, doors, Lifts.at, Circulation.lobbyPieces)
	local byDoor = HouseRules.lobbySpots(hall, W)
	local all = {}
	for i, d in doors do
		local list = byDoor[i].spots
		-- a door whose wall leaves no room beside it (the main floor's north west door: the directory board's span and
		-- the console in the corner) has none of its own; a party waiting for its car takes the nearest door's
		local fallback = HouseRules.waitSpots(byDoor, i, 1, nil, function()
			return true
		end)
		check(#list > 0 or (#fallback == 1 and #byDoor[fallback[1].door].spots > 0),
			string.format("%s door %d (car %s): %d spots, else a neighbour's", key, i, i, #list))
		for k, s in list do
			table.insert(all, { door = i, k = k, s = s, d = d })
			if mode == "plot" then
				print(string.format("SPOT %s %d %.3f %.3f %.3f %.3f", key, i, s.at[1], s.at[2], s.toward[1], s.toward[2]))
			end
		end
	end
	if mode == "plot" then
		for _, r in hall.pieces do
			print(string.format("PIECE %s %.3f %.3f %.3f %.3f", key, r[1], r[2], r[3], r[4]))
		end
		for _, p in hall.panels do
			print(string.format("PANEL %s %.3f %.3f %.3f %d", key, p.face, p.a0, p.a1, p.inward))
		end
	end
	-- spacing: never closer than Gap; spread along each wall over most of the hall's length
	local closest = math.huge
	for a = 1, #all do
		for b = a + 1, #all do
			closest = math.min(closest, dist(all[a].s.at, all[b].s.at))
		end
	end
	check(closest >= W.Gap - EPS, string.format("%s: spots at least Gap (%g) apart (closest %.2f)", key, W.Gap, closest))
	local length = hall.rect[4] - hall.rect[2]
	-- spread along the hall: both walls' spots together over most of its length (a wall's openings, call panel and
	-- directory board leave it room only beside some doors)
	local lo, hi = math.huge, -math.huge
	for _, e in all do
		lo, hi = math.min(lo, e.s.at[2]), math.max(hi, e.s.at[2])
	end
	check(hi - lo >= length / 2, string.format("%s: spots spread over %.1f of the hall's %.1f", key, hi - lo, length))
	for _, inward in { 1, -1 } do
		local vs = {}
		for _, e in all do
			if e.d.inward == inward then
				table.insert(vs, e.s.at[2])
			end
		end
		table.sort(vs)
		check(#vs > 0, string.format("%s wall %d: has spots", key, inward))
		-- "about 3 studs apart": neighbours never closer than Gap; on one free stretch (no opening or sign between
		-- them) less than half a Gap more than Gap apart
		for j = 2, #vs do
			local a, b = vs[j - 1], vs[j]
			local between = false
			for _, o in doors do
				between = between or (o.inward == inward and o.a1 > a and o.a0 < b)
			end
			for _, pn in hall.panels do
				between = between or (pn.inward == inward and pn.a1 > a and pn.a0 < b)
			end
			check(b - a >= W.Gap - EPS and (between or b - a < W.Gap * 1.5),
				string.format("%s wall %d: neighbours %.2f apart", key, inward, b - a))
		end
	end
	-- the row's step back: Back, or a bench's depth plus Clear on the halls whose layout has benches on the door walls'
	-- piers (Circulation.lobbyPieces' benches, LOBBY_BENCH_D deep)
	local expectBack = if Kit.LiftHall.Console[key] then math.max(W.Back, Plan.LOBBY_BENCH_D + W.Clear) else W.Back
	for _, e in all do
		local p, d, s = e.s.at, e.d, e.s
		local tag = string.format("%s door %d spot %d (%.2f, %.2f)", key, e.door, e.k, p[1], p[2])
		-- a step back from its door wall, facing its own door's middle, which is the nearest along the wall
		local u, v = p[1], p[2]
		local back = (u - d.face) * d.inward
		check(math.abs(back - expectBack) < EPS, tag .. string.format(": %.2f back from the door wall (%.2f)", back,
			expectBack))
		-- beside the openings: no spot's centre inside a door opening's span on its wall (the riders' exit lanes)
		local besideOk = true
		for _, o in doors do
			if o.inward == d.inward and v > o.a0 + EPS and v < o.a1 - EPS then
				besideOk = false
			end
		end
		check(besideOk, tag .. ": beside the openings, in none")
		check(dist(s.toward, Lifts.at(d, d.face, d.mid)) < EPS, tag .. ": faces its door's middle")
		local nearest = true
		for _, o in doors do
			if o.inward == d.inward and math.abs(v - o.mid) < math.abs(v - d.mid) - EPS then
				nearest = false
			end
		end
		check(nearest, tag .. ": its door the nearest along the wall")
		-- never in front of a call panel
		local panelOk = true
		for _, pn in hall.panels do
			if pn.inward == d.inward and v > pn.a0 - W.Clear + EPS and v < pn.a1 + W.Clear - EPS then
				panelOk = false
			end
		end
		check(panelOk, tag .. ": clear of the call panels")
		-- never in front of the directory board: its span worked from LiftBuild's directory (the bank's doors Between
		-- and the next, between their architraves), not from hall.panels
		local dr = L.Directory
		local first = (dr.Bank - 1) * Plan.LIFTS_PER_BANK + dr.Between
		local da, db = doors[first], doors[first + 1]
		local gap = Kit.Detail.LIFT_FRAME_W + dr.Margin
		local b0, b1 = da.a1 + gap, db.a0 - gap
		check(not (da.inward == d.inward and v > b0 - W.Clear + EPS and v < b1 + W.Clear - EPS),
			tag .. string.format(": clear of the directory board (%.2f to %.2f)", b0, b1))
		-- never in the middle walking line
		check(u <= hall.lane[1] + EPS or u >= hall.lane[2] - EPS, tag .. ": out of the middle walking line")
		-- clear of the hall's pieces and its end walls
		local pieceGap = math.huge
		for _, r in hall.pieces do
			pieceGap = math.min(pieceGap, toRect(p, r))
		end
		check(pieceGap >= W.Clear - EPS, tag .. string.format(": %.2f clear of the hall's pieces", pieceGap))
		check(v >= hall.rect[2] + W.Clear - EPS and v <= hall.rect[4] - W.Clear + EPS, tag .. ": clear of the end walls")
		-- clear of the staff teleport's landing (Kit.Lifts.Teleport)
		local tp = { L.Teleport.x, L.Teleport.y }
		check(dist(p, tp) >= W.Clear - EPS, tag .. string.format(": %.2f from the teleport landing", dist(p, tp)))
		-- inside a waiting zone
		local zoned = false
		for _, z in W.Zones do
			zoned = zoned or within({ p[1] - W.Clear, p[2] }, z) and within({ p[1] + W.Clear, p[2] }, z)
		end
		check(zoned, tag .. ": in Kit.Npc.Waiting.Zones with its clearance")
	end
	-- a piece added to the hall (a vitrine in a corner) takes the spots near it away and leaves the rest
	local extra = { hall.rect[3] - W.Back, hall.rect[4] - W.Back, hall.rect[3], hall.rect[4] }
	local withPiece = table.clone(hall)
	withPiece.pieces = table.clone(hall.pieces)
	table.insert(withPiece.pieces, extra)
	local after, count = 0, 0
	local cleared = true
	for i in doors do
		count += #byDoor[i].spots
		for _, s in HouseRules.lobbySpots(withPiece, W)[i].spots do
			after += 1
			cleared = cleared and toRect(s.at, extra) >= W.Clear - EPS
		end
	end
	check(cleared and after < count and after > 0, string.format("%s: a corner piece leaves %d of %d spots, all clear of it",
		key, after, count))
end

print(string.format("%d checks, %d failures", checks, #failures))
if #failures > 0 then
	error("FAILED: " .. table.concat(failures, "; "))
end
print("ALL PASS")
