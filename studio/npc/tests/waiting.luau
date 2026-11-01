-- Offline tests of the lift halls' waiting spots (brief 24 items 6 and 8) on the real Plan, Kit and Circulation: in
-- every lift hall (G, 150, 151, 181) HouseRules.liftHall reads what the build lays out there and
-- HouseRules.lobbySpots (Kit.Npc.Waiting) flanks each lift door. Checked per door: two spots, less any within
-- Waiting.Clear of a piece in the hall (the benches, console, planters, the spawn pad, the staff teleport's landing)
-- or the hall's end walls (worked here, so a missing one is explained); each Waiting.Back from its door wall (a
-- bench's depth plus Clear on a wall with benches between its doors), facing
-- its opening's middle, its centre on a jamb line or moved toward the middle just clear of a sign, within the
-- opening's span, its body (Waiting.Body each side) in front of no call panel or directory board (their spans worked
-- here from LiftBuild's rules, not from hall.panels), out of the middle walking line (the core door's span) and in
-- Kit.Npc.Waiting.Zones with its clearance; the riders' middle lane between a door's two waiters (the opening less a
-- body, narrower where a jamb moved; LANE lines print the narrowed ones); and a piece added to a hall (a vitrine)
-- takes the spots near it away, each door keeping what it can. Plan, Kit, Circulation and Stair
-- are passed in as source text and loaded in a shim environment (as studio/gates/tests/circulation_joints_test.luau's).
-- Run from the repo root:
--   python3 studio/gates/luau_bundle.py studio/npc/tests/waiting.luau studio/build/Plan.luau kit \
--     studio/build/Build/Circulation.luau studio/build/Build/Stair.luau
-- A fifth argument "plot" also prints each spot as a SPOT line (floor, door, x, y, toward x, toward y), each door's
-- lane as a LANE line (floor, door, width) and each obstacle as PIECE and PANEL lines, for a plot; SPOTS lines (floor,
-- count) always print. Prints one line per check and "ALL PASS" or the failures; errors on a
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

-- the signs on the door walls, worked from LiftBuild's own rules (not from hall.panels): each bank's call panel centred
-- between its first two doors, CallPanel.w wide (LiftBuild.landing), and the directory board between the architraves
-- of Directory's doors Between and the next (LiftBuild's directory); each { inward, a0, a1, name }
local signs = {}
for b in L.Banks do
	local d1, d2 = doors[(b - 1) * Plan.LIFTS_PER_BANK + 1], doors[(b - 1) * Plan.LIFTS_PER_BANK + 2]
	local mid = (d1.a1 + d2.a0) / 2
	table.insert(signs, { inward = d1.inward, a0 = mid - L.CallPanel.w / 2, a1 = mid + L.CallPanel.w / 2, name = "call panel" })
end
do
	local dr = L.Directory
	local first = (dr.Bank - 1) * Plan.LIFTS_PER_BANK + dr.Between
	local da, db = doors[first], doors[first + 1]
	local gap = Kit.Detail.LIFT_FRAME_W + dr.Margin
	table.insert(signs, { inward = da.inward, a0 = da.a1 + gap, a1 = db.a0 - gap, name = "directory board" })
end

-- a jamb's spot along the wall as the user's rule places it, worked here: the jamb line, or moved toward the door's
-- middle until the body clears every sign on its wall
local function jambSpot(d, v, dir)
	local moved = true
	while moved do
		moved = false
		for _, sg in signs do
			if sg.inward == d.inward and v + W.Body > sg.a0 + EPS and v - W.Body < sg.a1 - EPS then
				v = if dir > 0 then sg.a1 + W.Body else sg.a0 - W.Body
				moved = true
			end
		end
	end
	return v
end

for _, key in halls do
	local hall = HouseRules.liftHall(Plan, key, Kit, doors, Lifts.at, Circulation.lobbyPieces)
	local byDoor = HouseRules.lobbySpots(hall, W)
	local total = 0
	for i, d in doors do
		local list = byDoor[i].spots
		local tag0 = string.format("%s door %d (car %d)", key, i, i)
		total += #list
		-- the two flanking places, worked here, and why one may be missing: within Clear of a piece or an end wall
		-- the row's step back: Back, or a bench's depth plus Clear on a wall whose layout has benches on its piers
		-- (Circulation.lobbyPieces' benches, LOBBY_BENCH_D deep)
		local benched = false
		for _, r in hall.pieces do
			local p0, p1 = Lifts.at(d, r[1], r[2]), Lifts.at(d, r[3], r[4])
			local near = math.min((p0[1] - d.face) * d.inward, (p1[1] - d.face) * d.inward)
			benched = benched or (near >= -EPS and near < W.Clear and math.abs(math.abs(p1[1] - p0[1]) - Plan.LOBBY_BENCH_D) < EPS)
		end
		local expectBack = if benched then math.max(W.Back, Plan.LOBBY_BENCH_D + W.Clear) else W.Back
		local u = d.face + d.inward * expectBack
		local want = { jambSpot(d, d.a0, 1), jambSpot(d, d.a1, -1) }
		local kept = {}
		for _, v in want do
			local p = Lifts.at(d, u, v)
			local gap = math.min(v - hall.rect[2], hall.rect[4] - v)
			for _, r in hall.pieces do
				gap = math.min(gap, toRect(p, r))
			end
			if gap >= W.Clear - EPS then
				table.insert(kept, v)
			end
		end
		check(#list == #kept and #list >= 1, string.format("%s: %d spots (2, less any within Clear of a piece or an end wall)",
			tag0, #list))
		local vs = {}
		for k, s in list do
			local p = s.at
			local tag = string.format("%s spot %d (%.2f, %.2f)", tag0, k, p[1], p[2])
			local v = p[2]
			table.insert(vs, v)
			-- Back from its door wall, facing its opening's middle
			check(math.abs((p[1] - d.face) * d.inward - expectBack) < EPS, tag .. string.format(": %.2f back from the door wall",
				expectBack))
			check(dist(s.toward, Lifts.at(d, d.face, d.mid)) < EPS, tag .. ": faces its opening's middle")
			-- on a jamb line, or moved off a sign toward the middle
			local placed = false
			for _, w in kept do
				placed = placed or math.abs(v - w) < EPS
			end
			check(placed, tag .. ": on its jamb line, or moved just clear of a sign")
			check(v >= d.a0 - EPS and v <= d.a1 + EPS, tag .. ": within its opening's span (flanking it)")
			-- its body in front of no sign
			local clearOfSigns = true
			for _, sg in signs do
				if sg.inward == d.inward and v + W.Body > sg.a0 + EPS and v - W.Body < sg.a1 - EPS then
					clearOfSigns = false
				end
			end
			check(clearOfSigns, tag .. ": its body in front of no call panel or directory board")
			-- out of the middle walking line, clear of the hall's pieces, its end walls and the teleport landing
			check(p[1] <= hall.lane[1] + EPS or p[1] >= hall.lane[2] - EPS, tag .. ": out of the middle walking line")
			local pieceGap = math.huge
			for _, r in hall.pieces do
				pieceGap = math.min(pieceGap, toRect(p, r))
			end
			check(pieceGap >= W.Clear - EPS, tag .. string.format(": %.2f clear of the hall's pieces", pieceGap))
			check(v >= hall.rect[2] + W.Clear - EPS and v <= hall.rect[4] - W.Clear + EPS, tag .. ": clear of the end walls")
			local tp = { L.Teleport.x, L.Teleport.y }
			check(dist(p, tp) >= W.Clear - EPS, tag .. string.format(": %.2f from the teleport landing", dist(p, tp)))
			local zoned = false
			for _, z in W.Zones do
				zoned = zoned or within({ p[1] - W.Clear, p[2] }, z) and within({ p[1] + W.Clear, p[2] }, z)
			end
			check(zoned, tag .. ": in Kit.Npc.Waiting.Zones with its clearance")
			if mode == "plot" then
				print(string.format("SPOT %s %d %.3f %.3f %.3f %.3f", key, i, p[1], p[2], s.toward[1], s.toward[2]))
			end
		end
		-- the riders' lane between the two waiters: the opening less a body where neither moved, narrower where one did
		if #vs == 2 then
			local lane = math.abs(vs[2] - vs[1]) - 2 * W.Body
			local full = d.a1 - d.a0 - 2 * W.Body
			check(lane > 0 and lane <= full + EPS, string.format("%s: middle lane %.2f (the opening less a body: %.2f)",
				tag0, lane, full))
			if mode == "plot" or lane < full - EPS then
				print(string.format("LANE %s %d %.3f", key, i, lane))
			end
		end
	end
	print(string.format("SPOTS %s %d", key, total))
	-- the largest party (Kit.Npc.PartySizes' largest size) finds a spot for every guest in an empty hall; two leaving at
	-- once may not, and the second waits at its table for free spots (WaitHold, Kit.Npc.Waiting.Hold)
	local largest = 0
	for size in Kit.Npc.PartySizes do
		largest = math.max(largest, size)
	end
	check(total >= largest, string.format("%s: %d spots hold the largest party (%d)", key, total, largest))
	if mode == "plot" then
		for _, r in hall.pieces do
			print(string.format("PIECE %s %.3f %.3f %.3f %.3f", key, r[1], r[2], r[3], r[4]))
		end
		for _, p in hall.panels do
			print(string.format("PANEL %s %.3f %.3f %.3f %d", key, p.face, p.a0, p.a1, p.inward))
		end
	end
	-- a piece added to the hall (a vitrine by the north east door) takes the spots near it away, each door keeping
	-- what it can, and leaves the rest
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
