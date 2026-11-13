--!strict
-- Offline tests for the Hanmadang stadium's bowl zone (brief 65 answer 2: the pure module
-- studio/sky/client/BowlZone.luau, over its roof's polygons, BowlRoof). Run from the repo root:
--     luau studio/sky/tests/bowlzone.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The plans and ground
-- height below are the tests' own (SeoulShowPlan's shape, not its numbers), so the expectations don't move when the
-- plan is regenerated; the last tests read the real SeoulShowPlan and expect only what holds for any stadium: the
-- floor's centre is in, the whole round of the glazing is in from the floor up, and past it, under the street or over
-- the roof is out.
local BowlRoof = require("../client/BowlRoof")
local BowlZone = require("../client/BowlZone")
local SeoulShowPlan = require("../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")

local passed = 0
local failed: { string } = {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function truthy(v: boolean, what: string)
	if not v then
		error(what, 2)
	end
end

local DK = BowlRoof.Keys
local GROUND = -500 -- the test plan's street height (Root.z)
local Z_MIN, Z_MAX, Z_TOP = 0, 40, 80
local RADIUS = 50

-- a plan whose roof is a square 120 across round the origin and whose bowl is RADIUS round it
local function plan(): any
	local square = { { x = -60, y = -60 }, { x = 60, y = -60 }, { x = 60, y = 60 }, { x = -60, y = 60 } }
	local zone = { Polygons = { square }, ZMin = Z_MIN, ZMax = Z_MAX, ZTop = Z_TOP }
	local anchors = { FloorCentre = { x = 0, y = 0, z = 0 }, Stands = { OuterR = RADIUS } }
	local out: any = { Root = { x = 0, y = 0, z = GROUND }, Production = { Anchors = anchors } }
	out[DK.Section] = { [DK.Zone] = zone }
	return out
end

local function bowlOf(p: any): (BowlZone.Zone?, string?)
	return BowlZone.fromPlan(p)
end

-- whether plan point (px, py, pz) is in the bowl, through the world transform
local function inAt(zone: BowlZone.Zone?, ground: number, px: number, py: number, pz: number): boolean
	return BowlZone.inside(zone, px, ground + pz, -py)
end

test("fromPlan: a plan with every field gives a bowl", function()
	local zone, why = bowlOf(plan())
	truthy(zone ~= nil and why == nil, "a bowl: " .. tostring(why))
end)

test("fromPlan: no roof, no bowl and no reason", function()
	local noRoof = plan()
	noRoof[DK.Section] = nil
	local zone, why = bowlOf(noRoof)
	truthy(zone == nil and why == nil, "nothing")
end)

test("fromPlan: a malformed roof gives its reason", function()
	local badRoof = plan()
	badRoof[DK.Section][DK.Zone].Polygons = {}
	local zone, why = bowlOf(badRoof)
	truthy(zone == nil and why ~= nil, "no bowl and a reason")
end)

test("fromPlan: a missing or bad field gives a reason", function()
	local noTop = plan()
	noTop[DK.Section][DK.Zone].ZTop = nil
	local lowTop = plan()
	lowTop[DK.Section][DK.Zone].ZTop = Z_MIN
	local noCentre = plan()
	noCentre.Production.Anchors.FloorCentre = nil
	local noRadius = plan()
	noRadius.Production.Anchors.Stands = nil
	local zeroRadius = plan()
	zeroRadius.Production.Anchors.Stands.OuterR = 0
	local noProduction = plan()
	noProduction.Production = nil
	local cases = {
		noTop = noTop,
		lowTop = lowTop,
		noCentre = noCentre,
		noRadius = noRadius,
		zeroRadius = zeroRadius,
		noProduction = noProduction,
	}
	for name, p in cases do
		local zone, why = bowlOf(p)
		truthy(zone == nil and why ~= nil, `{name}: no bowl and a reason`)
	end
end)

test("inside: in the circle, under the roof, from ZMin to ZTop", function()
	local zone = bowlOf(plan())
	truthy(inAt(zone, GROUND, 0, 0, Z_MIN), "the centre on the floor")
	truthy(inAt(zone, GROUND, 0, RADIUS, Z_TOP), "on the circle at the top")
	truthy(inAt(zone, GROUND, 30, -30, (Z_MAX + Z_TOP) / 2), "over the dry zone's ZMax, under the top")
end)

test("inside: past the circle, under the floor or over the top is out", function()
	local zone = bowlOf(plan())
	truthy(not inAt(zone, GROUND, RADIUS + 0.01, 0, 5), "past the circle, still under the roof")
	truthy(not inAt(zone, GROUND, 40, 40, 5), "the roof's corner, past the circle")
	truthy(not inAt(zone, GROUND, 0, 0, Z_MIN - 0.01), "under the floor")
	truthy(not inAt(zone, GROUND, 0, 0, Z_TOP + 0.01), "over the top")
end)

test("inside: the circle is cut by the roof", function()
	local p = plan()
	local half = { { x = 0, y = -60 }, { x = 60, y = -60 }, { x = 60, y = 60 }, { x = 0, y = 60 } }
	p[DK.Section][DK.Zone].Polygons = { half }
	local zone = bowlOf(p)
	truthy(inAt(zone, GROUND, 10, 0, 5), "under the half roof")
	truthy(not inAt(zone, GROUND, -10, 0, 5), "in the circle, no roof over it")
end)

test("inside: no zone is never in", function()
	truthy(not BowlZone.inside(nil, 0, 0, 0), "no zone")
end)

-- the real plan's bowl
local realGround = SeoulShowPlan.Root.z
local anchors = SeoulShowPlan.Production.Anchors
local centre, radius = anchors.FloorCentre, anchors.Stands.OuterR
local roof = SeoulShowPlan.Roof.DryZone

local function realBowl(): BowlZone.Zone
	local zone, why = bowlOf(SeoulShowPlan)
	truthy(zone ~= nil and why == nil, "the real plan's bowl: " .. tostring(why))
	return zone :: BowlZone.Zone
end

test("the real plan: the floor's centre is in, on the floor and up to the top", function()
	local zone = realBowl()
	truthy(inAt(zone, realGround, centre.x, centre.y, roof.ZMin), "on the floor")
	truthy(inAt(zone, realGround, centre.x, centre.y, roof.ZTop), "at the top")
end)

test("the real plan: the whole round just inside the glazing is in, from the floor to the roof's edge", function()
	local zone = realBowl()
	for deg = 0, 359 do
		local a = math.rad(deg)
		local x, y = centre.x + 0.99 * radius * math.cos(a), centre.y + 0.99 * radius * math.sin(a)
		for _, z in { roof.ZMin, roof.ZMax } do
			truthy(inAt(zone, realGround, x, y, z), `{deg} degrees at {z}: in`)
		end
	end
end)

test("the real plan: past the glazing, under the street or over the roof is out", function()
	local zone = realBowl()
	for deg = 0, 359, 15 do
		local a = math.rad(deg)
		local x, y = centre.x + 1.01 * radius * math.cos(a), centre.y + 1.01 * radius * math.sin(a)
		truthy(not inAt(zone, realGround, x, y, roof.ZMin), `{deg} degrees past the glazing: out`)
	end
	truthy(not inAt(zone, realGround, centre.x, centre.y, roof.ZMin - 1), "under the street")
	truthy(not inAt(zone, realGround, centre.x, centre.y, roof.ZTop + 1), "over the roof")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " test(s) failed: " .. table.concat(failed, ", "))
end
