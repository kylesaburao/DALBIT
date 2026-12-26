--!strict
-- Offline tests for NPC parties by sky car and the bays' staff (brief 68 (b); studio/npc/SkyCarPartyRules.luau, the
-- rules LifeSkyCar drives) over the real Kit and SKY GATE's real park page (studio/context/SkyGateParkPlan.luau): one
-- arrival and one departure driven by a stand-in for SkyCarTrips (a fake trip stepping through its states) through
-- SkyCarPartyRules.run, as LifeSkyCar drives it, with the stand-in's effects recording the walk targets in LifeSkyCar's
-- order (LifeSkyCar itself, Roblox glue, does not load offline): the board, exit and door points, that guests are
-- removed only on the park's staff site, clear of the tea attendant's route, and each fallback to the lift (the calls
-- the trip saw); the park's door point and the route's keep-out; the bays' postings; and where the bay lobby
-- is (StaffSites.floorAt, LifeGeo.floorAt's rule, with the real Kit.Npc.FloorLevels); and where a party stands at the
-- bay's host stand (SkyCarPartyRules.greetSpot, with the bay page's stand numbers): fully in front of its front face. Kit loads offline behind
-- studio/npc/tests/kit.luau's stubs (kitload). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/npc/tests/skycarlife.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Rules = require("../SkyCarPartyRules")
local StaffSites = require("../StaffSites")
local HouseRules = require("../HouseRules")
local BuildingFrame = require("../../build/BuildingFrame")
local Park = require("../../context/SkyGateParkPlan")
local KitLoad = require("./kitload")
local PlanModule = require("../../build/Plan")

local kitSrc: string, stubsHostSrc: string = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and kit.luau's (see the header)")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, PlanModule)

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function truthy(v: any, what: string)
	if not v then
		error(what, 2)
	end
end

local C = Kit.Npc
local SC = C.SkyCar
local STAND = 3 -- studs from a standing body's feet to its root, the height floorAt is asked at (the tests' own)
local site = StaffSites.of(C.ParkSite, Park, BuildingFrame)
local SITES = { site }
local ROUTE: { Rules.Point } = {}
for i, step in Park.JEONGJA_ROUTE do
	ROUTE[i] = { x = step.x, y = step.y }
end
local LEGS = Rules.keepOut(ROUTE)
local LIMITS: Rules.Limits = { board = SC.BoardLimit, ride = SC.RideLimit }
-- SkyCarTrips.State's names, as the stand-in's own
local STATES: Rules.States = { Waiting = "Waiting", Flying = "Flying", Landed = "Landed", Done = "Done" }
local BOARDING = "Boarding"

type P = Rules.Point

-- the Sky Garden bay's points in the park's terms: site-and-route.md 2.3's ledge option, its arrival pad S3 at study
-- (80, 160), park-local (80, -160); three seats' board points beside it and their exit points toward the guard
local PAD: P = { x = 80, y = -160 }
local BOARD: { P } = { { x = 75, y = -158 }, { x = 75, y = -160 }, { x = 75, y = -162 } }
local EXIT: { P } = { { x = 77, y = -146 }, { x = 80, y = -146 }, { x = 83, y = -146 } }

-- whether a park point, at the park's datum and a body's root over it, is on the park's staff site
local function onSite(p: P): boolean
	local x, y, z = BuildingFrame.plateToWorld(Park.FRAME, p.x, p.y, STAND)
	return StaffSites.at(SITES, x, y, z, BuildingFrame) == C.ParkSite
end

-- the stand-in for SkyCarTrips: one trip whose state the test steps (advance), the calls it saw
local function fakeTrips(points: { P })
	local trips = { calls = {} :: { string } }
	local trip = { state = STATES.Waiting, points = points }
	function trips.book(): typeof(trip)
		table.insert(trips.calls, "book")
		return trip
	end
	function trips.seat()
		table.insert(trips.calls, "seat")
	end
	function trips.go()
		table.insert(trips.calls, "go")
		trip.state = BOARDING
	end
	function trips.finish()
		table.insert(trips.calls, "finish")
		trip.state = STATES.Done
	end
	function trips.advance(to: string)
		trip.state = to
	end
	return trips, trip
end

-- one party's trip, run as LifeSkyCar runs it: the guests' walk targets in order (each a list of park points), the
-- action that ended it and where they were removed (nil: not removed); the script gives, per step, the trip state to
-- set first, whether everyone stands at the board points, and the time
type Step = { to: string?, atBoard: boolean, now: number }
local function drive(trips: any, trip: any, script: { Step }, leaving: boolean): ({ { P } }, Rules.Action?, P?)
	local walks: { { P } } = {}
	local door = Rules.doorPoint(Park.EDGES, PAD, SC.KeepOut) :: P
	trips.book()
	if not leaving then
		table.insert(walks, { door }) -- made at the park's door
	end
	table.insert(walks, BOARD)
	local ride = Rules.new(0)
	local ended: P? = nil
	local fx: Rules.Effects = {
		go = function(): boolean
			trips.seat()
			trips.go()
			return trip.state ~= STATES.Done
		end,
		out = function()
			trips.finish()
			table.insert(walks, EXIT)
			if leaving then
				table.insert(walks, { door })
				ended = door
			end
		end,
		back = function()
			trips.finish()
		end,
	}
	for _, s in script do
		if s.to ~= nil then
			trips.advance(s.to)
		end
		local action = Rules.run(ride, { now = s.now, state = trip.state, atBoard = s.atBoard }, LIMITS, STATES, fx)
		if action == Rules.Action.Back or action == Rules.Action.Out then
			return walks, action, ended
		end
	end
	return walks, nil, nil
end

local function show(points: { P }): string
	local out = {}
	for _, p in points do
		table.insert(out, string.format("(%g,%g)", p.x, p.y))
	end
	return table.concat(out, " ")
end

test("a party takes a car at its share: drawn under it, never at or over it", function()
	eq(Rules.takes(SC.ArriveShare, SC.ArriveShare / 2), true, "under the share")
	eq(Rules.takes(SC.ArriveShare, SC.ArriveShare), false, "at the share")
	eq(Rules.takes(SC.LeaveShare, 1), false, "over the share")
end)

test("Kit.Npc.SkyCar: the limits are the house's waits, the ride covers the car's settle and flight", function()
	eq(SC.BoardLimit, C.WalkPatience, "BoardLimit")
	eq(SC.RideLimit, C.LiftWait, "RideLimit")
	eq(SC.ArriveLimit, SC.BoardLimit + SC.RideLimit + C.ArriveLimit, "ArriveLimit")
	truthy(SC.RideLimit >= Kit.SkyCar.SinkTime + Kit.SkyCar.FlightTime, "RideLimit under the settle and flight")
	eq(SC.HouseBay, Kit.SkyCar.Bar.Bay, "the house bay is the bay bar's")
end)

test("the park's door: inside the guard nearest the bay, on the park's site, its walks clear of the route", function()
	local door = Rules.doorPoint(Park.EDGES, PAD, SC.KeepOut) :: P
	eq(show({ door }), string.format("(80,%g)", Park.EDGES[1].line + SC.KeepOut), "the door point")
	truthy(onSite(door), "the door is off the park's site")
	truthy(not onSite(PAD), "the bay's pad reads as the park's site")
	for _, p in BOARD do
		truthy(Rules.clear(LEGS, door, p, SC.KeepOut), "the walk to a board point comes near the route")
	end
	-- a bay inward of the deck walk: the walk from the guard to it crosses the attendant's route
	truthy(not Rules.clear(LEGS, door, { x = 70, y = -60 }, SC.KeepOut), "a walk across the deck walk is clear")
	-- a walk alongside a leg within the keep-out
	truthy(
		not Rules.clear(LEGS, { x = 40, y = -80 + SC.KeepOut / 2 }, { x = 100, y = -80 + SC.KeepOut / 2 }, SC.KeepOut),
		"a walk beside the deck walk is clear"
	)
	eq(Rules.doorPoint({}, PAD, SC.KeepOut), nil, "a door with no edge")
end)

test("an arrival: made at the door, to the board points, seated and flown, out at the exit points", function()
	local trips, trip = fakeTrips(BOARD)
	local walks, action = drive(trips, trip, {
		{ atBoard = false, now = 1 },
		{ atBoard = true, now = 5 },
		{ to = STATES.Flying, atBoard = true, now = 8 },
		{ to = STATES.Landed, atBoard = true, now = 30 },
	}, false)
	eq(action, Rules.Action.Out, "the end")
	local door = Rules.doorPoint(Park.EDGES, PAD, SC.KeepOut) :: P
	eq(show(walks[1]), show({ door }), "made at")
	eq(show(walks[2]), show(BOARD), "walks to")
	eq(show(walks[3]), show(EXIT), "out at")
	eq(table.concat(trips.calls, ","), "book,seat,go,finish", "the trips calls")
end)

test("a departure: to the board points, flown, out and walked to the door, removed on the park's site alone", function()
	local trips, trip = fakeTrips(BOARD)
	local walks, action, removedAt = drive(trips, trip, {
		{ atBoard = true, now = 2 },
		{ to = STATES.Flying, atBoard = true, now = 4 },
		{ atBoard = true, now = 20 },
		{ to = STATES.Landed, atBoard = true, now = 29 },
	}, true)
	eq(action, Rules.Action.Out, "the end")
	eq(show(walks[1]), show(BOARD), "walks to")
	eq(show(walks[2]), show(EXIT), "out at")
	truthy(removedAt ~= nil and onSite(removedAt), "removed off the park's site")
	truthy(
		removedAt ~= nil and Rules.clear(LEGS, removedAt, EXIT[2], SC.KeepOut),
		"the walk to removal nears the route"
	)
end)

test(
	"the fallbacks: no car leaving within BoardLimit, a car gone before go, a ride refused, a ride past RideLimit",
	function()
		local trips, trip = fakeTrips(BOARD)
		local _, action = drive(trips, trip, { { atBoard = false, now = SC.BoardLimit } }, false)
		eq(action, Rules.Action.Back, "past BoardLimit: back to the lift")
		trips, trip = fakeTrips(BOARD)
		_, action = drive(trips, trip, { { to = STATES.Done, atBoard = false, now = 1 } }, false)
		eq(action, Rules.Action.Back, "the trip Done before go: back to the lift")
		trips, trip = fakeTrips(BOARD)
		_, action =
			drive(trips, trip, { { atBoard = true, now = 1 }, { to = STATES.Done, atBoard = true, now = 2 } }, true)
		eq(action, Rules.Action.Back, "Done before it flew: back to the lift")
		trips, trip = fakeTrips(BOARD)
		trips.go = function()
			table.insert(trips.calls, "go")
			trip.state = STATES.Done -- the ride refused at go
		end
		_, action = drive(trips, trip, { { atBoard = true, now = 1 } }, true)
		eq(action, Rules.Action.Back, "a ride refused at go: back to the lift at once")
		eq(table.concat(trips.calls, ","), "book,seat,go,finish", "the refused trip's calls")
		trips, trip = fakeTrips(BOARD)
		local walks
		walks, action = drive(trips, trip, {
			{ atBoard = true, now = 1 },
			{ to = STATES.Flying, atBoard = true, now = 2 },
			{ atBoard = true, now = 1 + SC.RideLimit },
		}, true)
		eq(action, Rules.Action.Out, "past RideLimit: finished, out at the far bay")
		eq(show(walks[#walks - 1]), show(EXIT), "set out at the exit points")
		eq(trips.calls[#trips.calls], "finish", "the trip finished")
	end
)

test(
	"SkyCarTrips missing or failing: looked for once, nil for good, warned once; found: kept and not looked for again",
	function()
		local loads = 0
		local missing: Rules.Link<string> = { tried = false, api = nil }
		local function absent(): (boolean, string?)
			loads += 1
			return false, nil
		end
		local api, warnNow = Rules.link(missing, absent)
		eq(api, nil, "the missing module's api")
		eq(warnNow, true, "warned on the first call")
		api, warnNow = Rules.link(missing, absent)
		eq(api, nil, "the missing module's api, again")
		eq(warnNow, false, "warned again")
		eq(loads, 1, "looked for")
		local failing: Rules.Link<string> = { tried = false, api = nil }
		api, warnNow = Rules.link(failing, function(): (boolean, string?)
			return true, nil -- required, but gave nothing
		end)
		eq(api == nil and warnNow, true, "a module that gives nothing is missing, warned")
		local present: Rules.Link<string> = { tried = false, api = nil }
		local function found(): (boolean, string?)
			loads += 1
			return true, "trips"
		end
		api, warnNow = Rules.link(present, found)
		eq(api, "trips", "the found module's api")
		eq(warnNow, false, "warned when found")
		api = Rules.link(present, found)
		eq(api, "trips", "the kept api")
		eq(loads, 2, "looked for, both links")
	end
)

test(
	"a throw after booking finishes the trip once and sends the party to the lift; a leg that returns is kept",
	function()
		local trips, trip = fakeTrips(BOARD)
		local booked = trips.book()
		local lift = false
		local ok, took = Rules.guarded(function(): boolean
			local _ = booked.points[1].x -- the leg starts on the booked trip
			error("a leg's error")
		end, function(err: unknown)
			truthy(string.find(tostring(err), "a leg's error", 1, true) ~= nil, "the error passed on")
			trips.finish()
			lift = true
		end)
		eq(ok, false, "the guarded leg")
		eq(took, nil, "its result")
		eq(lift, true, "sent to the lift")
		eq(trip.state, STATES.Done, "the trip after the throw")
		eq(table.concat(trips.calls, ","), "book,finish", "the trip's calls")
		ok, took = Rules.guarded(function(): boolean
			return true
		end, function()
			error("onError on a leg that returned")
		end)
		eq(ok and took, true, "a leg that returns")
	end
)

-- the roster's bay entries, by role
local function rosterOf(role: string): any
	for _, e in C.Staff do
		if e.role == role and e.bay == SC.HouseBay then
			return e
		end
	end
	return nil
end

test(
	"the bays' posts: none without a post; one host and one bartender per bay; the lane for the house bay alone",
	function()
		local cfg: Rules.PostCfg = { host = "Host", bartender = Kit.Food.Kitchen.Bar.Role, houseBay = SC.HouseBay }
		eq(#Rules.postings({}, C.Staff, cfg), 0, "postings with no post")
		local found: { Rules.Found } = {
			{ bay = SC.HouseBay, role = "Host", name = "W.Bay.HostPost" },
			{ bay = SC.HouseBay, role = cfg.bartender, name = "W.Bay.BarPost" },
			{ bay = SC.HouseBay, role = "Host", name = "W.Bay.HostPost2" },
			{ bay = SC.ParkBay, role = "Host", name = "W.Park.HostPost" },
			{ bay = SC.ParkBay, role = cfg.bartender, name = "W.Park.BarPost" },
			{ bay = SC.ParkBay, role = "Server", name = "W.Park.Other" },
		}
		local out = Rules.postings(found, C.Staff, cfg)
		eq(#out, 4, "postings")
		local byPost: { [string]: Rules.Posting } = {}
		for _, p in out do
			byPost[found[p.found].name] = p
		end
		eq(byPost["W.Bay.HostPost2"], nil, "a second host post at one bay is posted")
		eq(byPost["W.Bay.HostPost"].entry, rosterOf("Host"), "the house bay's host is the roster's")
		local bar = byPost["W.Bay.BarPost"].entry
		eq(bar, rosterOf(cfg.bartender), "the house bay's bartender is the roster's")
		local B = Kit.Food.Kitchen.Bar
		eq(
			table.concat(bar.zones or {}, ","),
			B.Prefix .. Kit.SkyCar.Bar.Place .. "," .. Kit.SkyCar.Bar.Place,
			"its zones"
		)
		local parkBar = byPost["W.Park.BarPost"]
		eq(parkBar.entry.bay, SC.ParkBay, "the park bay's bartender's bay")
		eq(parkBar.entry.zones, nil, "the park bay's bartender's zones")
		eq(parkBar.source, rosterOf(cfg.bartender), "the park bay's bartender's uniform's entry")
		eq(parkBar.entry.look, rosterOf(cfg.bartender).look, "its look")
		eq(byPost["W.Park.HostPost"].entry.role, "Host", "the park bay's host")
	end
)

-- the bay lobby's corners (site-and-route.md section 1b's lobby box, world X, Y, Z: the floor at 2,032.6, world 32.6)
local LOBBY = { { 1430.6, 32.6, -54.9 }, { 1526.5, 32.6, 2.6 }, { 1517.0, 32.6, 18.6 }, { 1421.0, 32.6, -38.9 } }

test(
	"floorAt over the bay lobby is MOONLIGHT's main floor; a Sky Garden post reads as the park's only inside its box",
	function()
		for i, c in LOBBY do
			local at = StaffSites.floorAt(SITES, c[1], c[2] + STAND, c[3], C.FloorLevels, BuildingFrame)
			eq(at, Kit.Lifts.MAIN, "lobby corner " .. i)
		end
		local door = Rules.doorPoint(Park.EDGES, PAD, SC.KeepOut) :: P
		local x, y, z = BuildingFrame.plateToWorld(Park.FRAME, door.x, door.y, STAND)
		eq(StaffSites.floorAt(SITES, x, y, z, C.FloorLevels, BuildingFrame), C.ParkSite, "a post at the park's door")
		x, y, z = BuildingFrame.plateToWorld(Park.FRAME, PAD.x, PAD.y, STAND)
		truthy(StaffSites.at(SITES, x, y, z, BuildingFrame) == nil, "a post on the ledge reads as the park's")
		eq(HouseRules.floorNear(y, C.FloorLevels, C.FloorBand), nil, "a post on the ledge is near a floor")
	end
)

-- MOONLIGHT's bay page (tools/rs/seoul-facades/data/skycar_pieces.json, "Host stand"): the BlackStone box centred
-- (154, 169) sized 4 by 2 (x 152..156, z 168..170, the front face z 170, guests at +z), its tablet (the desk point) at
-- (153.1, 169.25); the host's post stands Kit.Npc.AisleGap behind the back face (build.rs), so z 165
local BAY_STAND = { x0 = 152, x1 = 156, z0 = 168, z1 = 170 }
local POST: P = { x = 154, y = BAY_STAND.z0 - C.AisleGap }
local DESK: P = { x = 153.1, y = 169.25 }
local CLEAR = C.AgentRadius + C.SpotReach

-- the party's standing places for n guests as LifeParties.standing lays them (HouseRules.spread), in the bay's frame
-- turned by yaw (radians) about the post
local function greetPlaces(n: number, yaw: number): ({ P }, Rules.Spot)
	local cos, sin = math.cos(yaw), math.sin(yaw)
	local function turn(p: P): P
		local dx, dy = p.x - POST.x, p.y - POST.y
		return { x = POST.x + dx * cos - dy * sin, y = POST.y + dx * sin + dy * cos }
	end
	local face = turn({ x = POST.x, y = POST.y + 1 })
	local spot =
		Rules.greetSpot(POST, { x = face.x - POST.x, y = face.y - POST.y }, turn(DESK), C.AisleGap, CLEAR) :: Rules.Spot
	local out: { P } = {}
	for k, pt in HouseRules.spread({ spot.at.x, spot.at.y }, { spot.dir.x, spot.dir.y }, n, C.PartyGap, C.PartyRow) do
		-- back into the bay's frame, to measure against the stand's box
		local dx, dy = pt[1] - POST.x, pt[2] - POST.y
		out[k] = { x = POST.x + dx * cos + dy * sin, y = POST.y - dx * sin + dy * cos }
	end
	return out, spot
end

test(
	"greetSpot: every guest of every party size stands in front of the bay stand, clear of it and reachable",
	function()
		for _, yaw in { 0, 0.54, -2.1 } do
			for n = 1, 2 * C.PartyRow do
				local places = greetPlaces(n, yaw)
				eq(#places, n, "places for " .. n)
				for k, at in places do
					local what = string.format("guest %d of %d at yaw %.2f", k, n, yaw)
					truthy(
						at.y - BAY_STAND.z1 >= C.AgentRadius,
						what .. " is within the agent's radius of the front face"
					)
					truthy(
						at.y - BAY_STAND.z1 >= C.AgentRadius + C.SpotReach,
						what .. " stopping its reach short would touch the stand's clearance"
					)
					local inside = at.x > BAY_STAND.x0 - C.AgentRadius
						and at.x < BAY_STAND.x1 + C.AgentRadius
						and at.y > BAY_STAND.z0 - C.AgentRadius
						and at.y < BAY_STAND.z1 + C.AgentRadius
					truthy(not inside, what .. " is inside the stand's footprint inflated by the agent's radius")
				end
			end
		end
	end
)

test("greetSpot: on the host's line, its rows step away from the stand, and nil when it cannot be measured", function()
	local places, spot = greetPlaces(2 * C.PartyRow, 0)
	eq(spot.dir.x, 0, "rows run along x")
	eq(spot.dir.y, 1, "rows step away from the stand")
	eq(spot.at.x, POST.x, "on the host's line")
	for k = C.PartyRow + 1, 2 * C.PartyRow do
		truthy(places[k].y > places[k - C.PartyRow].y, "a second row is further from the stand")
	end
	eq(Rules.greetSpot(POST, { x = 0, y = 0 }, DESK, C.AisleGap, CLEAR), nil, "a post that faces nowhere")
	eq(Rules.greetSpot(POST, { x = 0, y = 1 }, POST, C.AisleGap, CLEAR), nil, "a desk not past the stand's back face")
end)

test("an immediate departure watcher stays live until the party disappears", function()
	local party: { [string]: any } = {}
	local present, finishes = true, 0
	local car = {
		finish = function()
			finishes += 1
		end,
	}
	local watch = coroutine.wrap(function()
		Rules.watch(party, car, function()
			return present
		end, function()
			coroutine.yield()
		end)
	end)
	truthy(
		Rules.hold(party, car, function()
			watch()
			return true
		end),
		"waiting"
	)
	eq(finishes, 0, "still walking")
	present = false
	watch()
	eq(finishes, 1, "swap releases the car")
	Rules.release(party, car)
	eq(finishes, 1, "teardown is idempotent")
end)

test(
	"a waiting departure releases once on removal, delayed watch, failed setup or walk, never after transfer",
	function()
		local party: { [string]: any } = {}
		local finishes = 0
		local function booking()
			return {
				finish = function()
					finishes += 1
				end,
			}
		end
		for _, immediate in { true, false } do
			local car = booking()
			local before = finishes
			local function watch()
				Rules.watch(party, car, function()
					return false
				end, function()
					error("removed party kept waiting")
				end)
			end
			local waiting = Rules.hold(party, car, function()
				eq(party.skyCarLeave, car, "published before spawn")
				if immediate then
					watch()
				end
				return true
			end)
			eq(waiting, not immediate, "setup cannot restore a finished car")
			Rules.release(party, car)
			eq(finishes, before + 1, "teardown after swap or failed walk")
			local nextCar = booking()
			truthy(
				Rules.hold(party, nextCar, function()
					return true
				end),
				"rebook"
			)
			watch()
			truthy(Rules.transfer(party, nextCar), "old watch left the new booking alone")
			Rules.release(party, nextCar)
			eq(finishes, before + 1, "ride owns the boarded trip")
		end
		local before = finishes
		eq(
			Rules.hold(party, booking(), function()
				return false
			end),
			false,
			"missing door"
		)
		local ok = pcall(Rules.hold, party, booking(), function(): boolean
			error("walk setup")
		end)
		eq(ok, false, "setup error reaches controller")
		eq(finishes, before + 2, "both setup failures returned their holds")
	end
)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " sky car life test(s) failed: " .. table.concat(failed, "; "))
end
