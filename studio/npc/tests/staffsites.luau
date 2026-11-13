--!strict
-- Offline tests for the staff sites (studio/npc/StaffSites.luau) and the park's tea attendant (brief 67) over the real
-- Kit, on a stand-in for SKY GATE's park page (studio/context/tests/skygatepark_fixture.luau, turned by a yaw that is
-- no right angle): the site's post, pickup and box in the park's frame; where a point is (a site's key inside its box,
-- else a floor); a pavilion order made and carried by the attendant alone; the CHECK and the tidying at the pavilion
-- going to it in the park's key; its walk back to its post by the park's route (FoodBus.route on the site's key); and a
-- ticket's move refused between the park and the restaurant. Kit loads offline behind studio/npc/tests/kit.luau's
-- stubs (kitload). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/npc/tests/staffsites.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local StaffSites = require("../StaffSites")
local Kitchen = require("../Kitchen")
local Service = require("../Service")
local Staff = require("../Staff")
local HouseRules = require("../HouseRules")
local FoodBus = require("../FoodBus")
local BuildingFrame = require("../../build/BuildingFrame")
local JeongjaRoute = require("../../context/JeongjaRoute")
local Park = require("../../context/tests/skygatepark_fixture")
local KitLoad = require("./kitload")
local PlanModule = require("../../build/Plan")

local kitSrc: string, stubsHostSrc: string = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and kit.luau's (see the header)")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, PlanModule)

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

local EPS = 1e-6 -- studs: a frame's round trip on coordinates of about 2,000
local WALK = 2 -- seconds every walk takes in these tests
local STAND = 3 -- studs from a standing body's feet to its root, the height floorAt is asked at (the tests' own)

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > EPS then
		error(string.format("%s: expected %.6f, got %.6f", what, b, a), 2)
	end
end

local C, K, G = Kit.Npc, Kit.Food.Kitchen, Kit.SkyGarden
local KIND, EVENT = Service.KIND, Staff.EVENT
local SITE = C.ParkSite
local LANE = K.Bar.Prefix .. G.Place
local F = Park.FRAME
local site = StaffSites.of(SITE, Park, BuildingFrame)
local SITES = { site }

-- a world point of the park's plan point (x, y, z)
local function world(x: number, y: number, z: number): StaffSites.WorldPoint
	local wx, wy, wz = BuildingFrame.plateToWorld(F, x, y, z)
	return { X = wx, Y = wy, Z = wz }
end

local function floorAt(p: StaffSites.WorldPoint, levels: { [string]: { z: number } }?): string?
	return StaffSites.floorAt(SITES, p.X, p.Y, p.Z, levels or C.FloorLevels, BuildingFrame)
end

-- the service lift's floors' heights (LifePlaces' SERVICE_LEVELS: where a seat group's food rides to)
local SERVICE_LEVELS: { [string]: { z: number } } = {}
for _, key in Kit.Lifts.Service.Floors do
	SERVICE_LEVELS[key] = C.FloorLevels[key]
end

local route = JeongjaRoute.route(Park)
local stand = route[#route]
-- the pavilion's seat, beside the stand on the plinth, at a seated root's height
local seat = world(stand.x + 0.5, stand.y - 0.5, stand.level + STAND)

local function zoneSet(list: { string }): { [string]: boolean }
	local out = {}
	for _, z in list do
		out[z] = true
	end
	return out
end

-- the roster's tea attendant (the entry posted at the park's site), and every other entry's zones, together
local attendant, restaurant = nil, {}
for _, e in C.Staff do
	if e.post == SITE then
		attendant = e
	else
		for _, z in e.zones or {} do
			restaurant[z] = true
		end
	end
end
assert(attendant ~= nil, "no roster entry at the park's site")
local ATTENDANT = attendant
-- the house's staff, by role: a server and a pass covering every zone but the attendant's, and the kitchen
local function crew(): { [string]: Staff.Server }
	return {
		tea = Staff.new("tea", ATTENDANT.role, zoneSet(ATTENDANT.zones), 0, K.Slots[ATTENDANT.role], K.CarryTrays),
		server = Staff.newServer("server", table.clone(restaurant), 0),
		pass = Staff.new("pass", "Pass", { [K.Zone] = true }, 0, K.Slots.Pass),
	}
end

test(
	"the park's site: its post, the point it faces and its pickup are the page's points in the park's frame",
	function()
		eq(site.key, SITE, "its key")
		local p = world(Park.POST.x, Park.POST.y, Park.POST.z)
		near(site.post.X, p.X, "post X")
		near(site.post.Y, p.Y, "post Y")
		near(site.post.Z, p.Z, "post Z")
		local f = world(Park.POST.x + Park.POST.face.dx, Park.POST.y + Park.POST.face.dy, Park.POST.z)
		near(site.face.X, f.X, "the faced point's X")
		near(site.face.Z, f.Z, "the faced point's Z")
		local q = world(Park.PICKUP.x, Park.PICKUP.y, Park.PICKUP.z)
		near(site.pickup.X, q.X, "pickup X")
		near(site.pickup.Z, q.Z, "pickup Z")
		local _, outside = StaffSites.of(SITE, Park, BuildingFrame)
		eq(#outside, 0, "the page's post and pickup lie in its box")
		local off = table.clone(Park)
		off.POST = { x = Park.BOX.x1 + 1, y = 0, z = 0, face = Park.POST.face }
		local _, named = StaffSites.of(SITE, off, BuildingFrame)
		eq(named[1], "POST", "a post outside the box is named")
	end
)

-- catches the park read as the nearest floor by height (the silent "150"), so no route or post walk finds it
test(
	"floorAt inside the park's box returns the site key, in the park's frame, whatever floors it is asked among",
	function()
		eq(floorAt(seat), SITE, "the pavilion's seat")
		eq(floorAt(seat, SERVICE_LEVELS), SITE, "the pavilion's seat among the service floors")
		eq(floorAt(site.post), SITE, "the post")
		eq(floorAt(site.pickup), SITE, "the pickup")
		for _, p in route do
			eq(floorAt(world(p.x, p.y, p.level + STAND)), SITE, p.name .. ", a standing root's height over it")
		end
		eq(
			StaffSites.floorAt({}, seat.X, seat.Y, seat.Z, C.FloorLevels, BuildingFrame) ~= SITE,
			true,
			"no site, no key"
		)
		-- just past the box's x1 side by its y0 corner, in the park's own axes: off the site, though a box in world axes round
		-- the turned park would hold it
		local b = Park.BOX
		local out = world(b.x1 + 1, b.y0 + 1, 0)
		eq(floorAt(out) ~= SITE, true, "past the box in the park's frame")
		eq(floorAt(out), HouseRules.floorAt(out.Y, C.FloorLevels), "a floor by height there")
	end
)

-- catches the order falling back to the kitchen (the jeongja not a bar place, or its bar not making everything)
test(
	"a pavilion order is a Bar:Jeongja ticket plated and carried by the attendant, with no kitchen ticket and no ride",
	function()
		local q = Service.new()
		local k = Kitchen.new(q, K)
		local floor = floorAt(seat, SERVICE_LEVELS)
		eq(floor, SITE, "its floor is the park's")
		eq(Kitchen.ride(K, floor), nil, "no ride to the park")
		local KC = Kit.Food.Table.KitchenClass
		local items = { [KC.Drink] = 1, [KC.Dessert] = 1 }
		local tickets = Kitchen.order(k, {
			owner = "pl",
			key = G.Key,
			zone = G.Place,
			floor = floor,
			items = items,
			isPlayer = true,
			place = G.Place,
			seat = "Cushion",
		}, 0)
		eq(#tickets, 1, "one ticket")
		local t = tickets[1]
		eq(t.lane, LANE, "the jeongja's bar lane")
		eq(t.lift, false, "no lift stage")
		eq(t.rideAlong, nil, "no ride")
		local w = crew()
		local arrive: { [any]: number } = {}
		local delivered = {}
		for now = 0, 600 do
			for _, name in { "tea", "server", "pass" } do
				local s = w[name]
				if Staff.goal(s) ~= nil and arrive[s] == nil then
					arrive[s] = now + WALK
				elseif Staff.goal(s) ~= nil and now >= arrive[s] then
					arrive[s] = nil
					Staff.handle(s, EVENT.Arrived, now, q, C)
				end
				Staff.update(s, q, now, C)
			end
			eq(w.server.job, nil, "a restaurant server took a job at " .. now)
			eq(w.pass.job, nil, "the pass took a job at " .. now)
			for _, d in Kitchen.update(k, now) do
				table.insert(delivered, d)
			end
		end
		eq(#delivered, 1, "delivered")
		eq(delivered[1].lane, LANE)
		eq(delivered[1].times.cooked, nil, "no kitchen cook stage")
		eq(delivered[1].times.loaded, nil, "never in the service car")
	end
)

-- catches the CHECK or the tidying at the pavilion going to nobody once no ride serves the park
test("the CHECK and a tidy job at the pavilion go to the attendant", function()
	local served = HouseRules.covered(C.Staff)
	eq(served[G.Place], true, "the jeongja is a covered area")
	for _, kind in { KIND.Bill, KIND.CollectEmpties, KIND.WipeSpill, KIND.ClearOpenTable } do
		local q = Service.new()
		local w = crew()
		local job = Service.post(q, kind, kind .. G.Key, G.Place, 0, { priority = C.Priority.Bill })
		Staff.update(w.server, q, 0, C)
		eq(w.server.job, nil, "a restaurant server takes the pavilion's " .. kind)
		Staff.update(w.tea, q, 0, C)
		eq(w.tea.job, job, "the attendant takes the pavilion's " .. kind)
	end
end)

-- catches a bill or tidy job at the pavilion posted for a ride (the RideZone) or on a floor of the restaurant
test("a bill or tidy job at the pavilion resolves to the park key: its area, no ride", function()
	local floor = floorAt(seat, SERVICE_LEVELS)
	eq(floor, SITE, "the pavilion's floor")
	local _, rideAlong = Kitchen.ride(K, floor)
	eq(rideAlong, false, "no ride-along")
	eq(Kit.Lifts.isClosed(floor), false, "the park takes orders")
	eq(HouseRules.covered(C.Staff)[G.Place], true, "posted in the jeongja's own area, not the ride zone")
end)

-- catches a walk back planned through the pool: on the site the route registered under its key answers the post walk
test("the attendant's walk back to its post follows the park's route (FoodBus.route on the site's key)", function()
	FoodBus.setRoute(SITE, function(_npc: any, from: any, to: any)
		local fx, fy, fz = BuildingFrame.worldToPlate(F, from.X, from.Y, from.Z)
		local tx, ty, tz = BuildingFrame.worldToPlate(F, to.X, to.Y, to.Z)
		local points, hops = JeongjaRoute.path(route, Park, { x = fx, y = fy, z = fz }, { x = tx, y = ty, z = tz })
		if points == nil then
			return nil
		end
		local out = {}
		for i, p in points do
			out[i] = world(p.x, p.y, p.z)
		end
		return out, hops
	end)
	local from = world(stand.x, stand.y, stand.level)
	local here = floorAt(from)
	eq(here, SITE, "the stand reads as the park's site")
	local points, hops = FoodBus.route(here, nil, from :: any, site.post :: any)
	FoodBus.setRoute(SITE, nil)
	assert(points ~= nil and hops ~= nil, "a route back to the post")
	eq(#points, #route + 1, "every route point back, then the post")
	local last = points[#points] :: any
	near(last.X, site.post.X, "ends at the post")
	near(last.Z, site.post.Z, "ends at the post")
	local first = JeongjaRoute.firstScripted(route) :: number
	for i = 1, #route - first + 1 do
		eq(hops[i], true, "stepped back over the stones and the plinth: point " .. i)
	end
	eq(hops[#points], nil, "the post walked to")
end)

-- catches staff teleported between towers: a stuck carry sets its taker onto the table it walks to
test(
	"moving a pavilion ticket to a restaurant table is refused, and back; a move inside the restaurant is not",
	function()
		local main, lower = nil, Kit.Lifts.LOWER
		eq(StaffSites.mayMove(SITES, SITE, main), false, "the park to a main-floor table")
		eq(StaffSites.mayMove(SITES, SITE, lower), false, "the park to a lower-floor table")
		eq(StaffSites.mayMove(SITES, lower, SITE), false, "a lower-floor ticket to the jeongja")
		eq(StaffSites.mayMove(SITES, main, SITE), false, "a main-floor ticket to the jeongja")
		eq(StaffSites.mayMove(SITES, SITE, SITE), true, "within the park")
		eq(
			StaffSites.mayMove(SITES, lower, lower),
			true,
			"the glass bar to UMBRA, or to a grill table, on the lower floor"
		)
		eq(StaffSites.mayMove(SITES, main, lower), true, "the cart to a lower-floor table, as before")
		eq(StaffSites.mayMove({}, SITE, main), true, "no site, no edge")
	end
)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " StaffSites test(s) failed: " .. table.concat(failed, "; "))
end
