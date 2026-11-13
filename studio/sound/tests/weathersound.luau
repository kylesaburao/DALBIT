-- Offline tests for the weather sounds' rules (the pure module studio/sound/client/WeatherSoundRules.luau) on the real
-- values (WeatherSoundConfig): the thunder's delay, lateness and reach by place, the drone show's window, the wet
-- footstep decision and the drone hum's points (on Plan, the building frame Kit.Building's shape and SKY GATE's park
-- page's stand-in, studio/context/tests/skygatepark_fixture.luau, through BuildingFrame). Run from the repo root:
--     luau studio/sound/tests/weathersound.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. Times are the
-- tests' own; every expected value is worked from Config's values, read by name.
local Rules = require("../client/WeatherSoundRules")
local Config = require("../client/WeatherSoundConfig")
local N = require("../client/WeatherSoundNames")
local BuildingFrame = require("../../build/BuildingFrame")
local Plan = require("../../build/Plan")
local Park = require("../../context/tests/skygatepark_fixture")

local T, W = Config.Thunder, Config.Wet
local A = N.Area

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local FLASH = 1000 -- a flash's server time

-- ---------------------------------------------------------------- the thunder's timing
test("a strong flash's thunder comes after delayNear, a weak one's after delayFar", function()
	near(Rules.thunderDelay(T, 1), T.delayNear, "strength 1")
	near(Rules.thunderDelay(T, 0), T.delayFar, "strength 0")
	near(Rules.thunderDelay(T, 0.5), (T.delayNear + T.delayFar) / 2, "strength 0.5")
	near(Rules.thunderDelay(T, 2), T.delayNear, "a strength past 1 counts as 1")
	assert(T.delayNear < T.delayFar, "a closer storm is heard sooner")
end)

test("the thunder is due its delay after the flash, at once once its time has come, none once too late", function()
	near(Rules.thunderDue(T, FLASH, 1, FLASH) :: number, T.delayNear, "seen at the flash")
	near(Rules.thunderDue(T, FLASH, 1, FLASH + T.delayNear) :: number, 0, "seen at its time")
	near(Rules.thunderDue(T, FLASH, 1, FLASH + T.delayNear + T.late / 2) :: number, 0, "seen a little late")
	eq(Rules.thunderDue(T, FLASH, 1, FLASH + T.delayNear + T.late * 2), nil, "seen far too late")
end)

-- ---------------------------------------------------------------- the thunder's reach
test("full in the portal, the Sky Garden, the street and outside every area", function()
	for _, place in { A.Terrace, A.SkyGarden, A.Stadium, A.Street } do
		local h = Rules.thunder(T, 1, place)
		assert(h ~= nil, place .. ": heard")
		eq(h.cutoff, nil, place .. ": unfiltered")
		near(h.volume, T.volume, place .. ": full volume")
	end
	local out = Rules.thunder(T, 1, nil)
	assert(out ~= nil and out.cutoff == nil, "outside: full")
end)

test("muffled inside the main floor, faint and quieter on the lower floor and in UMBRA", function()
	local main = Rules.thunder(T, 1, A.HwaMain)
	local lower = Rules.thunder(T, 1, A.HwaLower)
	local umbra = Rules.thunder(T, 1, A.Umbra)
	assert(main ~= nil and lower ~= nil and umbra ~= nil, "all heard")
	assert(main.cutoff ~= nil and lower.cutoff ~= nil, "both low-passed")
	assert(main.volume < T.volume, "the main floor's quieter than the open")
	assert(lower.volume < main.volume, "the lower floor's fainter than the main floor's")
	assert((lower.cutoff :: number) < (main.cutoff :: number), "the lower floor's duller")
	eq(main.asset, Rules.FAR, "through a wall, the far take")
	near(umbra.volume, lower.volume, "UMBRA as the lower floor")
end)

test("never in the club", function()
	eq(Rules.thunder(T, 1, A.Eclipse), nil, "ECLIPSE")
end)

test("the close roll for a strong flash in the open, the far one for a weak flash", function()
	eq((Rules.thunder(T, 1, A.Street) :: Rules.Heard).asset, Rules.NEAR, "strong")
	eq((Rules.thunder(T, T.nearStrength / 2, A.Street) :: Rules.Heard).asset, Rules.FAR, "weak")
	near((Rules.thunder(T, 0.5, A.Street) :: Rules.Heard).volume, T.volume * 0.5, "the volume follows the strength")
	eq(Rules.thunder(T, 0, A.Street), nil, "a flash of strength 0 makes no thunder")
end)

test("under cover: the roofed reach, muffled as indoors, in an area louder than it", function()
	eq(T.roofed, N.Reach.Muffled, "the roof's reach")
	local indoors = Rules.thunder(T, 1, A.HwaMain) :: Rules.Heard
	for _, place: string? in { A.Street, nil :: string? } do
		local under = Rules.thunder(T, 1, place, true) :: Rules.Heard
		eq(under.asset, Rules.FAR, "through the roof: the far take")
		near(under.volume, indoors.volume, "as loud as indoors")
		eq(under.cutoff, indoors.cutoff, "the same low-pass")
	end
	local open = Rules.thunder(T, 1, A.Street, false) :: Rules.Heard
	eq(open.asset, Rules.NEAR, "the site's open air keeps its close roll")
	eq(open.cutoff, nil, "and no low-pass")
end)

test("under cover: an area quieter than the roofed reach keeps its own", function()
	for _, place in { A.HwaLower, A.Umbra, A.Eclipse, A.HwaMain } do
		local own, covered = Rules.thunder(T, 1, place), Rules.thunder(T, 1, place, true)
		eq(covered == nil, own == nil, place .. ": heard as without cover")
		if own ~= nil and covered ~= nil then
			near(covered.volume, own.volume, place .. ": its own volume")
			eq(covered.cutoff, own.cutoff, place .. ": its own low-pass")
		end
	end
end)

test("every place maps to a reach the config defines", function()
	for _, area in A do
		local reach = T.places[area]
		assert(reach ~= nil, area .. ": no reach")
		assert(T.reach[reach] ~= nil, area .. ": reach " .. reach .. " undefined")
	end
end)

-- ---------------------------------------------------------------- the drone window
test("the hum runs from DronesStart up to DronesEnd", function()
	eq(Rules.dronesLive(100, 190, 99), false, "before")
	eq(Rules.dronesLive(100, 190, 100), true, "at the start")
	eq(Rules.dronesLive(100, 190, 189.9), true, "in the show")
	eq(Rules.dronesLive(100, 190, 190), false, "at the end")
	eq(Rules.dronesLive(nil, nil, 150), false, "no show")
	eq(Rules.dronesLive(100, nil, 150), false, "no end")
	eq(Rules.dronesLive("100", 190, 150), false, "not a number")
end)

test("the next edge: the start before the show, the end in it, none after", function()
	near(Rules.dronesNext(100, 190, 40) :: number, 60, "before")
	near(Rules.dronesNext(100, 190, 150) :: number, 40, "in it")
	eq(Rules.dronesNext(100, 190, 190), nil, "after")
	eq(Rules.dronesNext(nil, 190, 150), nil, "no start")
end)

-- ---------------------------------------------------------------- wet footsteps
test("wet outdoors in rain, the street included", function()
	for _, place in { A.Terrace, A.SkyGarden, A.Stadium, A.Street } do
		eq(Rules.isWet(W, 1, place, false), true, place)
	end
	eq(Rules.isWet(W, 0.01, A.Street, false), true, "a light shower")
	eq(Rules.isWet(W, 1, nil, false), W.outside, "outside every area")
end)

test("dry indoors, under a roof and with no rain", function()
	for _, place in { A.HwaMain, A.HwaLower, A.Umbra, A.Eclipse } do
		eq(Rules.isWet(W, 1, place, false), false, place)
	end
	eq(Rules.isWet(W, 1, A.Street, true), false, "under a roof")
	eq(Rules.isWet(W, 1, A.Stadium, true), false, "on the bowl's floor under the stadium's roof (the sky mask's cover)")
	eq(Rules.isWet(W, 0, A.Street, false), false, "no rain")
end)

-- ---------------------------------------------------------------- the drone hum's points
-- the test's own turned, raised building frame
local BUILDING = table.freeze({ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 })
local EAR = 5 -- the test's own ear height
local function hum(park)
	return Rules.humPoints({
		building = BUILDING,
		Plan = Plan,
		ear = EAR,
		park = park,
		toWorld = BuildingFrame.plateToWorld,
	})
end

-- Catches hum points taken from anywhere but the park page (the retired garden's plan, or its points in world axes):
-- the park's two are the page's HUM, in order, through the page's turned FRAME, exactly.
test("the hum points: the park's from its page, the portal's on the building frame", function()
	local points = hum(Park)
	for i, name in { N.Hum.GardenSouth, N.Hum.GardenNorth } do
		local h = Park.HUM[i]
		local wx, wy, wz = BuildingFrame.plateToWorld(Park.FRAME, h.x, h.y, h.z)
		local p = points[name]
		assert(p ~= nil, name .. ": a point")
		eq(p[1], wx, name .. " x")
		eq(p[2], wy, name .. " y")
		eq(p[3], wz, name .. " z")
	end
	local portalX = (Plan.INT_X + Plan.PORTAL_X1) / 2
	for name, y in { [N.Hum.PortalSouth] = 0, [N.Hum.PortalNorth] = Plan.PLATE } do
		local wx, wy, wz = BuildingFrame.plateToWorld(BUILDING, portalX, y, Plan.Z_MAIN + EAR)
		local p = points[name]
		assert(p ~= nil, name .. ": a point")
		eq(p[1], wx, name .. " x")
		eq(p[2], wy, name .. " y")
		eq(p[3], wz, name .. " z")
	end
end)

test("the hum points: no park page, no park points", function()
	local points = hum(nil)
	eq(points[N.Hum.GardenSouth], nil, "GardenSouth")
	eq(points[N.Hum.GardenNorth], nil, "GardenNorth")
	assert(points[N.Hum.PortalSouth] ~= nil and points[N.Hum.PortalNorth] ~= nil, "the portal's two")
end)

test("the config is frozen all the way down", function()
	assert(table.isfrozen(Config), "Config")
	assert(table.isfrozen(Config.Thunder.reach), "Thunder.reach")
	assert(table.isfrozen(Config.Wet.layer.roll), "Wet.layer.roll")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
