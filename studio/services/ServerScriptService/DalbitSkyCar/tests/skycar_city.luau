--!strict
-- Offline tests for the player-flown sky car's city limits (ServerScriptService.DalbitSkyCar.SkyCarCity with
-- SkyCarFlight.limits; brief 69 item 28) on the real plans: studio/context/ContextPlan.luau, studio/context/SeoulPlan.luau
-- and Kit (Kit.world, Kit.Building, Kit.SkyCar.Flight). They catch: a ceiling under a tower's top or the junction's mast,
-- or not CeilingAbove over the tallest; an edge that leaves out a tower or the development the bays and the restaurant
-- stand in (Kit.Building's site point); plan north mapped the wrong way in world Z; and a street off GROUND_Z. Kit comes
-- in as source text with the stubs' host (studio/npc/tests/kitload.luau loads it). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_city.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Plan = require("../../../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local ContextPlan = require("../../../../context/ContextPlan")
local SeoulPlan = require("../../../../context/SeoulPlan")
local SkyCarCity = require("../SkyCarCity")
local SkyCarFlight = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarFlight")

local F: SkyCarFlight.Config = Kit.SkyCar.Flight
-- the tests' own tolerance for a float's last bits
local EPS = 1e-6

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local function world(x: number, y: number, z: number): (number, number, number)
	local p = Kit.world(x, y, z)
	return p.X, p.Y, p.Z
end

local city: SkyCarCity.City = {
	towers = ContextPlan.TOWERS,
	own = ContextPlan.OWN,
	seoul = SeoulPlan.Root.bounds,
	ground = ContextPlan.GROUND_Z,
}
local boxes, tops, street = SkyCarCity.read(city, world)
local limits = SkyCarFlight.limits(boxes, tops, F) :: SkyCarFlight.Limits

test("the ceiling is CeilingAbove over the tallest top, the mast included", function()
	check(limits ~= nil, "no limits from the real plans")
	local tallest = -math.huge
	for _, t in ContextPlan.TOWERS do
		local _, y = world(t.c[1], t.c[2], t.top)
		check(y < limits.ceiling, "tower " .. t.name .. " stands over the ceiling")
		tallest = math.max(tallest, y)
	end
	local _, mast = world(0, 0, ContextPlan.OWN.top + ContextPlan.OWN.mast)
	check(mast < limits.ceiling, "the junction's mast stands over the ceiling")
	tallest = math.max(tallest, mast)
	check(math.abs(limits.ceiling - tallest - F.CeilingAbove) < EPS, "not CeilingAbove over the tallest")
end)

test("the edge holds every tower and the development, the restaurant's site inside", function()
	for _, t in ContextPlan.TOWERS do
		local x, _, z = world(t.c[1], t.c[2], 0)
		check(x > limits.minX and x < limits.maxX and z > limits.minZ and z < limits.maxZ, t.name .. " outside")
	end
	local b = SeoulPlan.Root.bounds
	for _, corner in { { b[1], b[2] }, { b[3], b[4] } } do
		local x, _, z = world(corner[1], corner[2], 0)
		check(x >= limits.minX + F.EdgeBeyond - EPS and x <= limits.maxX - F.EdgeBeyond + EPS, "the development's x")
		check(z >= limits.minZ + F.EdgeBeyond - EPS and z <= limits.maxZ - F.EdgeBeyond + EPS, "the development's z")
	end
	local x, _, z = world(Kit.Building.siteX, Kit.Building.siteY, 0)
	check(x > limits.minX and x < limits.maxX and z > limits.minZ and z < limits.maxZ, "the restaurant's site outside")
end)

test("plan north is world -Z, and the street is GROUND_Z", function()
	local north = SkyCarCity.read({
		towers = { { c = { 0, 100 }, s = { 10, 10 }, top = 1 } },
		own = { top = 0, mast = 0 },
		seoul = nil,
		ground = ContextPlan.GROUND_Z,
	}, world)
	check(north[1].maxZ < 0 and math.abs(north[1].minZ + 105) < EPS, "plan north is not world -Z")
	local _, y = world(0, 0, ContextPlan.GROUND_Z)
	check(street == y, "the street is not GROUND_Z's world height")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_city: " .. table.concat(failed, ", "))
end
