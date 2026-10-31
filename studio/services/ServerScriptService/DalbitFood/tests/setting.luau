-- Offline tests for the live setting's layout (phase 6b1, brief 22 A5): SettingLayout on a stand-in table (a
-- rectangle as onTop), and Setting's game-free surface. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/setting.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The expectations are
-- worked out by hand from the stand-ins, not computed by the code under test.
local SettingLayout = require("../SettingLayout")
local Setting = require("../Setting")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function near(actual: number?, expected: number, what: string)
	if actual == nil or math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end
local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- the stand-ins: a grill of pan 1 at the origin, its rim 0.2, a gap of 0.1, a grid 0.5 apart
local cfg = { Gap = 0.1, RimT = 0.2, Pitch = 0.5 }
-- a table top |x| <= hx, |z| <= hz: a circle is on it when it lies whole inside
local function table_(hx: number, hz: number)
	local calls = 0
	return function(x: number, z: number, r: number): boolean
		calls += 1
		return math.abs(x) + r <= hx and math.abs(z) + r <= hz
	end, function()
		return calls
	end
end

test("the grill and its rim are kept clear", function()
	local onTop = table_(3, 2)
	local L = SettingLayout.new(cfg, 0, 0, 1, 4, onTop)
	-- 1 (pan) + 0.2 (rim) + 0.3 (r) + 0.1 (gap) = 1.6 from the centre at least
	eq(L:fits(1.55, 0, 0.3), false, "inside the clearance")
	eq(L:fits(1.65, 0, 0.3), true, "outside it")
end)

test("nearest: the closest grid point that fits, ties by angle, and it is taken", function()
	local onTop = table_(3, 2)
	local L = SettingLayout.new(cfg, 0, 0, 1, 4, onTop)
	-- grid points: (1.5, 0) is 1.5 off (< 1.6); (1.5, 0.5) 1.58 (< 1.6); the eight at (+-1.5, +-1) and (+-1, +-1.5)
	-- are 1.80 off. Lowest angle first (atan2 from -pi): (-1.5, -1) at -2.55, then (-1, -1.5) at -2.16, 0.71 from the
	-- first (>= 0.3 + 0.3 + 0.1)
	local x, z = L:nearest(0.3)
	near(x, -1.5, "first x")
	near(z, -1, "first z")
	x, z = L:nearest(0.3)
	near(x, -1, "second x")
	near(z, -1.5, "second z")
	eq(#L:taken(), 3, "the grill and two circles")
end)

test("onTop rules out spots off the table", function()
	local onTop = table_(3, 1.2)
	local L = SettingLayout.new(cfg, 0, 0, 1, 4, onTop)
	-- |z| + 0.3 <= 1.2 leaves |z| <= 0.9: the eight 1.80 off all have |z| >= 1. Of the four 2.0 off, (0, +-2) are off
	-- the table; (-2, 0) is at angle pi and (2, 0) at 0, so (2, 0) comes first
	local x, z = L:nearest(0.3)
	near(x, 2, "x")
	near(z, 0, "z")
end)

test("nothing fits: nil, nothing taken", function()
	local onTop = table_(1.5, 1.5)
	local L = SettingLayout.new(cfg, 0, 0, 1, 2, onTop)
	local x = L:nearest(0.3)
	eq(x, nil, "no spot")
	eq(#L:taken(), 1, "the grill only")
end)

test("fitsAll checks each circle against those laid, not against each other; takeAll lays them", function()
	local onTop = table_(3, 2)
	local L = SettingLayout.new(cfg, 0, 0, 1, 4, onTop)
	local capsule = { { 2, 0, 0.3 }, { 2.3, 0, 0.3 } } -- overlapping: one piece
	eq(L:fitsAll(capsule), true, "a capsule fits")
	L:takeAll(capsule)
	eq(L:fits(2.6, 0.5, 0.3), false, "next to the capsule")
	eq(L:fitsAll({ { 2, 1.8, 0.3 } }), false, "over the table's edge (1.8 + 0.3 > 2)")
end)

test("onTop is asked only of points clear of the circles, once per point and radius", function()
	local onTop, calls = table_(3, 1.2)
	local L = SettingLayout.new(cfg, 0, 0, 1, 4, onTop)
	-- the clear points before (2, 0) are the eight 1.80 off and (-2, 0)... by distance, then angle: the eight at 1.80
	-- (all off the top), then (0, -2) (angle -pi/2, off), (2, 0) (on): ten asked
	L:nearest(0.3)
	eq(calls(), 10, "first search")
	-- the second search meets the same nine off-top points from the cache; (2, 0) is now not clear; past it, (-2, 0)
	-- (angle pi) is the next point 2.0 off after (0, 2) (angle pi/2, off): two new asks
	L:nearest(0.3)
	eq(calls(), 12, "second search")
end)

test("nearestShape: the first grid point where every circle of the shape fits, all taken", function()
	local onTop = table_(3, 2)
	local L = SettingLayout.new(cfg, 0, 0, 1, 4, onTop)
	-- a pair along z, 1 apart, r 0.3: at (x, z) the circles (x, z - 0.5) and (x, z + 0.5). Each must be 1.6 off the
	-- centre and |z| + 0.5 + 0.3 <= 2. The nearest grid points by distance: (+-1.5, +-1) etc. at 1.80 fail (a circle at
	-- z 1.5 or 0.5 off with x 1.5 is 1.58 off; at z +-1.5 the outer circle reaches 2.3). (2, 0) and (-2, 0) at 2.0:
	-- circles (2, +-0.5) are 2.06 off and |0.5| + 0.3 <= 2: fit. By angle (2, 0) (0) beats (-2, 0) (pi); (0, +-2) fail
	local function pair(x: number, z: number)
		return { { x, z - 0.5, 0.3 }, { x, z + 0.5, 0.3 } }
	end
	local x, z = L:nearestShape(pair)
	near(x, 2, "x")
	near(z, 0, "z")
	eq(#L:taken(), 3, "the grill and the two circles")
	eq(L:clear(2, 0.5, 0.3), false, "taken")
end)

test("Setting without a game: no plate for an unknown table; equip with no sittings", function()
	eq(Setting.plateOf("Nowhere", {}), nil, "plateOf")
	local p = {}
	Setting.equip(p, { Cup = "glass1" })
	eq(Setting.flairOf(p).Cup, "glass1", "stored")
	Setting.equip(p, nil)
	eq(Setting.flairOf(p), nil, "cleared")
end)

test("Setting.supports: the field and the border band under it count as the top; the edge and a raised face do not", function()
	-- a stand-in cfg: TopTolerance 0.03, TopStep 0.04 (the border band two 0.02 steps under the field), Level 0.9
	local c = { TopTolerance = 0.03, TopStep = 0.04, Level = 0.9 }
	eq(Setting.supports(10, 1, 10, c), true, "the field")
	eq(Setting.supports(9.96, 1, 10, c), true, "the border band, 0.04 under")
	eq(Setting.supports(9.935, 1, 10, c), true, "within the band's tolerance, 0.065 under")
	eq(Setting.supports(9.92, 1, 10, c), false, "0.08 under: the edge's step")
	eq(Setting.supports(10.025, 1, 10, c), true, "0.025 over")
	eq(Setting.supports(10.04, 1, 10, c), false, "0.04 over: a table number's plate")
	eq(Setting.supports(10, 0.5, 10, c), false, "a slope")
end)

-- one place per diner (brief 22 item 27): stand-in seats and diners are plain tables; grace 5
test("claim: a diner's first seat is their place for the sitting", function()
	local seat1, seat2, seat3 = { n = 1 }, { n = 2 }, { n = 3 }
	local player, npc = { who = "player" }, { who = "npc" }
	local owners = {}
	local grace = 5
	-- the player sits on seat 1: one claim, seat 1
	local claims, dropped = Setting.claim(owners, { [seat1] = player }, 0, grace)
	eq(#claims, 1, "first sit: claims")
	eq(claims[1].seat, seat1, "first sit: the seat")
	eq(#dropped, 0, "first sit: dropped")
	-- they move to seat 2 at the same table: no claim, the place stays seat 1
	claims = Setting.claim(owners, { [seat2] = player }, 1, grace)
	eq(#claims, 0, "switch: claims")
	eq(owners[player].seat, seat1, "switch: the place")
	-- an NPC sits on seat 3: its own first seat
	claims = Setting.claim(owners, { [seat2] = player, [seat3] = npc }, 2, grace)
	eq(#claims, 1, "npc: claims")
	eq(claims[1].diner, npc, "npc: the diner")
	eq(claims[1].seat, seat3, "npc: the seat")
	-- the NPC moves to seat 1 (the player's place's seat): nothing new
	claims = Setting.claim(owners, { [seat2] = player, [seat1] = npc }, 3, grace)
	eq(#claims, 0, "npc switch: claims")
	eq(owners[npc].seat, seat3, "npc switch: the place")
	-- the player stands; the NPC stays. At 3 + 4.9 the player still holds seat 1's place
	claims, dropped = Setting.claim(owners, { [seat1] = npc }, 7.9, grace)
	eq(#dropped, 0, "away under grace: dropped")
	eq(owners[player].seat, seat1, "away under grace: the place")
	-- back on seat 2 within the grace: still the same diner, nothing new
	claims = Setting.claim(owners, { [seat2] = player, [seat1] = npc }, 8, grace)
	eq(#claims, 0, "back within grace: claims")
	-- away again from 8: at 13 (grace exactly) the place is no longer theirs
	claims, dropped = Setting.claim(owners, { [seat1] = npc }, 13, grace)
	eq(#dropped, 1, "away the grace: dropped")
	eq(dropped[1], player, "away the grace: the diner")
	eq(owners[player], nil, "away the grace: no place")
	-- sitting down after that, on seat 2, they are new: seat 2 is their first seat
	claims = Setting.claim(owners, { [seat2] = player, [seat1] = npc }, 14, grace)
	eq(#claims, 1, "new sitting: claims")
	eq(claims[1].seat, seat2, "new sitting: the seat")
	-- the check (Setting.release drops the owner): the diner still seated on seat 2 takes it again
	owners[player] = nil
	claims = Setting.claim(owners, { [seat2] = player, [seat1] = npc }, 15, grace)
	eq(#claims, 1, "after the check: claims")
	eq(claims[1].seat, seat2, "after the check: the seat")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
