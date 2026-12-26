--!strict
-- NPC parties by sky car and the bays' staff (brief 68 (b), answers 4, 12, 19, 22 and 39; docs/detail-notes/68/proposals.md
-- (b)): the seam LifeArrive and LifeLeave each call once, driving sky-car's ticket API (ServerScriptService.DalbitSkyCar.
-- SkyCarTrips) by SkyCarPartyRules' steps, and the bays' host and bartender posts LifeStaff places and LifeHost runs.
--
-- Arrival (about Kit.Npc.SkyCar.ArriveShare of the parties eligible: no visit, fans or event party, a venue with a host
-- whose arrival floor is the house bay's, the house bay's host posted, both bays ready and a door point clear of the tea
-- attendant's route): a car is booked at the Sky Garden's bay; the guests are made at the park's door point on SKY GATE's
-- park staff site (Kit.Npc.ParkSite), walk to the trip's board points, are seated, and the car goes. On Landed they are
-- unseated at their exit points, count as entered and walk to the bay desk's greeting spot (SkyCarPartyRules.greetSpot:
-- in front of the bay stand, on the host's line, clear of its front face by the agent's radius and the spot's reach, its
-- rows stepping away from the stand; the stand's depth is read from its desk point, HostDesks'); then the house's
-- arrival goes on (LifeArrive.arriveStep's verdict, Greet), and LifeHost's bay host (desk Kit.Party.Desks.SkyCar)
-- greets them. Until Landed the guests count as not entered, so the house never prunes them off its floors.
-- The party's deadline in Arrive is Kit.Npc.SkyCar.ArriveLimit (p.arriveLimit).
-- Leaving (about LeaveShare, the same eligibility, on the house bay's floor, before any lift gather): a car is booked
-- at MOONLIGHT's bay, the party's claims go and it walks to the board points; once all stand there the guests are seated
-- and the car goes, the party leaves the house's books (its members the ride's, p.boarding, Arrived) and the ride walks
-- them from their exit points to the park's door point, where alone they are removed.
-- Fallbacks: book nil (players come first) or no door point leaves the lift path untouched. A trip no longer Waiting
-- or past BoardLimit before go, or a ride refused at go, is finished; an arrival's park bodies are removed and its
-- guests made again by the lift (false to LifeArrive), a leaving party gathers for the lift. Past RideLimit after go,
-- the trip is finished (SkyCarTrips.finish sets the guests out at the far bay) and the party goes on from there. Every
-- path that books a trip finishes it.
-- The park: the door point is SkyCarPartyRules.doorPoint on the park page's EDGES nearest the trip's first point at the
-- Sky Garden bay; its walk to every board or exit point keeps Kit.Npc.SkyCar.KeepOut from each leg of the page's
-- JEONGJA_ROUTE (SkyCarPartyRules.clear), else car trips stay off (warned once).
-- The bays' staff: every Attachment tagged Kit.SkyCar.Names.PostTag with string Bay and Role attributes is a post;
-- SkyCarPartyRules.postings gives one host and one bartender per bay (the roster's bay entries, Kit.Npc.Staff, or their
-- copies for another bay). A post off every floor and staff site is skipped, warned; with no post, nobody is posted,
-- silently. Each bay's host has its own greeting record ({ m: Staff.newHost, npc, record, greeting, leading, post,
-- floor }), the house bay's desk Kit.Party.Desks.SkyCar.
--
--   LifeSkyCar.arrive(p) -> boolean        -- LifeArrive.arrive's first step: true when the car took the party (or it
--                                          -- was removed on the way), false for the lift path; yields
--   LifeSkyCar.leaveStep(p, now) -> boolean -- LifeLeave.leaveStep's step: true while the car has the party
--   LifeSkyCar.postings() -> { BayPost }   -- the bays' staff to post: { entry, source (its roster entry), spec (a site
--                                          -- post spec for LifePlaces.place), floor }
--   LifeSkyCar.hostPosted(r)               -- a bay host's staff record with its body: its bay's greeting record takes it
--   LifeSkyCar.hosts() -> { [string]: Host } -- each bay's greeting record by bay key
--   LifeSkyCar.HOUSE_DESK                  -- the house bay host's desk (Kit.Party.Desks.SkyCar)
-- SkyCarTrips is found on first use (ServerScriptService.DalbitSkyCar.SkyCarTrips, required under pcall): absent or
-- failing to load, car parties are off, warned once, and every party takes the lift; Life loads without it.
-- State: the posts found, the bays' greeting records, SkyCarTrips' link and the warnings said once,
-- LifeSkyCar's own.
-- Kit values: Kit.Npc (SkyCar, Venues, Tick, SpotReach, AgentRadius, AisleGap, GreetGap, FloorBand, ParkSite, Staff),
-- Kit.SkyCar.Names, Kit.Party.Desks.SkyCar.
-- Mirror of studio/npc/LifeSkyCar.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ServerScriptService = game:GetService("ServerScriptService")

local D = require("./LifeDeps")
local S = require("./LifeState")
local N = require("./LifeNames")
local LifeGeo = require("./LifeGeo")
local LifeBodies = require("./LifeBodies")
local LifeParties = require("./LifeParties")
local LifeWalkers = require("./LifeWalkers")
local Rules = require("./SkyCarPartyRules")
local StaffSites = require("./StaffSites")
local HostDesks = require("./HostDesks")

type Party = { [string]: any }
type Member = { [string]: any }
-- sky-car's trips API, its type from its fixed location (never run); the module is found on first use (trips)
type TripsApi = typeof(require(ServerScriptService.DalbitSkyCar.SkyCarTrips))
type Place = { at: Vector3, face: Vector3, plan: { number } }
export type Host = {
	m: any,
	npc: any,
	record: any,
	greeting: any,
	leading: boolean,
	post: Place?,
	floor: string?,
	desk: string?,
}
export type BayPost = { entry: Rules.Entry, source: Rules.Entry, spec: { [string]: any }, floor: string }
type Door = { at: Vector3, face: Vector3 }

local Kit, Machine, Staff, NpcBody, Claims = D.Kit, D.Machine, D.Staff, D.NpcBody, D.Claims
local FRAMES: StaffSites.Frames = D.BuildingFrame
local C = Kit.Npc
local SC = C.SkyCar
local NAMES = Kit.SkyCar.Names
local Want, What, Event = N.Want, N.What, N.Event
local ACTION = Rules.Action
local LIMITS: Rules.Limits = { board = SC.BoardLimit, ride = SC.RideLimit }
local POST_CFG: Rules.PostCfg = { host = N.Role.Host, bartender = Kit.Food.Kitchen.Bar.Role, houseBay = SC.HouseBay }
local MODULE = "LifeSkyCar: "
local CLASS = table.freeze({ Attachment = "Attachment", Module = "ModuleScript" })
local INST = table.freeze({ DalbitSkyCar = "DalbitSkyCar", SkyCarTrips = "SkyCarTrips" })

local LifeSkyCar = {}
LifeSkyCar.HOUSE_DESK = Kit.Party.Desks.SkyCar :: string

-- each bay's greeting record: the house bay's from load (its desk's lead is set at LifeHost.init), another's once posted
local hosts: { [string]: Host } = {
	[SC.HouseBay] = { m = Staff.newHost(os.clock()), leading = false, desk = LifeSkyCar.HOUSE_DESK },
}
local said: { [string]: boolean } = {}
-- SkyCarTrips, found on first use
local LINK: Rules.Link<TripsApi> = { tried = false, api = nil }

-- SkyCarTrips (ServerScriptService.DalbitSkyCar.SkyCarTrips), found and required on first use under pcall; absent or
-- failing, nil for good, warned once, and every party takes the lift
local function trips(): TripsApi?
	local api, failed = Rules.link(LINK, function(): (boolean, TripsApi?)
		local folder = ServerScriptService:FindFirstChild(INST.DalbitSkyCar)
		local module = if folder ~= nil then folder:FindFirstChild(INST.SkyCarTrips) else nil
		if module == nil or not module:IsA(CLASS.Module) then
			return false, nil
		end
		local ok, loaded = pcall(require, module :: ModuleScript)
		return ok, if ok then loaded :: TripsApi else nil
	end)
	if failed then
		warn(MODULE .. "no SkyCarTrips (absent or failed to load): car parties are off, every party takes the lift")
	end
	return api
end

-- SkyCarTrips once a trip is booked (it was found then)
local function carApi(): TripsApi
	return assert(LINK.api, "LifeSkyCar: a trip without SkyCarTrips")
end

type Trip = typeof(assert(carApi().book("", "", 0)))

-- the trip's state names SkyCarPartyRules reads (SkyCarTrips.State's)
local function states(): Rules.States
	local s = carApi().State
	return { Waiting = s.Waiting, Flying = s.Flying, Landed = s.Landed, Done = s.Done }
end

-- the warnings said once: a post's (by its full name) and the park's, which also turn car parties off (carsOff)
local OFF = table.freeze({ Page = "page", Edge = "edge", Route = "route" })
-- the warning said once when the bay stand's greeting spot cannot be measured
local WARN = table.freeze({ Greet = "greet" })

local function warnOnce(key: string, text: string)
	if not said[key] then
		said[key] = true
		warn(MODULE .. text)
	end
end

-- whether the park has turned car parties off (no page, no guard edge, a door crossing the route): warned once
local function carsOff(): boolean
	return said[OFF.Page] == true or said[OFF.Edge] == true or said[OFF.Route] == true
end

-- the park's page, LifeGeo's (the one its site comes from); nil without it
local page = LifeGeo.PARK_PAGE
local LEGS: { Rules.Leg } = {}
if page ~= nil then
	local route: { Rules.Point } = {}
	for i, step in page.JEONGJA_ROUTE do
		route[i] = { x = step.x, y = step.y }
	end
	LEGS = Rules.keepOut(route)
end

-- a world point in the park's plan terms
local function parkPlan(f: StaffSites.Frame, v: Vector3): Rules.Point
	local x, y = FRAMES.worldToPlate(f, v.X, v.Y, v.Z)
	return { x = x, y = y }
end

-- the park's door point for points at the Sky Garden bay (a trip's board or exit points): nil, warned once, without the
-- park's page or when a walk from it to any point comes within KeepOut of the tea attendant's route
local function doorFor(points: { CFrame }): Door?
	if page == nil or #points == 0 then
		warnOnce(OFF.Page, "no park page: car parties are off")
		return nil
	end
	local f = page.FRAME
	local door = Rules.doorPoint(page.EDGES, parkPlan(f, points[1].Position), SC.KeepOut)
	if door == nil then
		warnOnce(OFF.Edge, "the park page has no guard edge: car parties are off")
		return nil
	end
	for _, cf in points do
		if not Rules.clear(LEGS, door, parkPlan(f, cf.Position), SC.KeepOut) then
			warnOnce(
				OFF.Route,
				"the park's door to the Sky Garden bay crosses the tea attendant's route: car parties are off"
			)
			return nil
		end
	end
	local x, y, z = FRAMES.plateToWorld(f, door.x, door.y, 0)
	return { at = LifeGeo.snap(Vector3.new(x, y, z)), face = points[1].Position }
end

-- the house bay's host, posted with a body, else nil
local function houseHost(): Host?
	local h = hosts[SC.HouseBay]
	return if h.npc ~= nil and h.post ~= nil then h else nil
end

-- whether a party may take a car at all: no visit, fans or event party, its venue hosted and arriving at the bay's floor
local function eligible(p: Party, h: Host): boolean
	local venue = C.Venues[Machine.venue(p)]
	return p.visit == nil
		and not p.lobby
		and not p.event
		and p.starParty == nil
		and venue.host == true
		and venue.arrive == h.floor
end

-- one of the trip's steps with its effects (SkyCarPartyRules.run) as the trip stands now
local function runTrip(ride: Rules.Ride, trip: Trip, now: number, atBoard: boolean, fx: Rules.Effects): Rules.Action
	return Rules.run(ride, { now = now, state = trip.state :: string, atBoard = atBoard }, LIMITS, states(), fx)
end

-- whether every guest's walk of the party's newest epoch is done
local function allDone(p: Party): boolean
	local n = 0
	for _ in LifeParties.results(p) do
		n += 1
	end
	return n >= #p.members
end

local function walkTo(p: Party, points: { CFrame }, what: string)
	LifeParties.setWants(p, function(_: Member, k: number)
		local cf = points[k]
		return {
			kind = Want.Walk,
			points = { LifeGeo.snap(cf.Position) },
			reach = C.SpotReach,
			reset = true,
			manners = false,
			face = cf.Position + cf.LookVector,
			what = what,
		}
	end)
end

-- what becomes of a guest the car did not seat: it stays behind at the bay it boards at
local BEHIND = table.freeze({
	Arrive = "it stays in the park and is removed once the car lands",
	Leave = "it stays at MOONLIGHT, walks toward the park's door for BoardLimit once the car lands, then is removed",
})

-- seat each guest in its held seat (its done walk stays its want, so its walker leaves it seated), then go; false when
-- the trip is Done at once (its ride refused). One not seated is warned with what becomes of it (behind: BEHIND's)
local function seatAndGo(trip: Trip, members: { Member }, behind: string): boolean
	for k, m in members do
		if m.npc ~= nil and not carApi().seat(trip, m.npc.humanoid, k) then
			warn(MODULE .. tostring(m.name) .. " was not seated in its car; " .. behind)
		end
	end
	carApi().go(trip)
	return trip.state ~= carApi().State.Done
end

-- the guests out of their seats at their exit points (Landed), then the trip finished (the rest set out by it)
local function getOut(trip: Trip, members: { Member })
	if trip.state == carApi().State.Landed then
		for _, m in members do
			if m.npc ~= nil then
				carApi().unseat(trip, m.npc.humanoid)
			end
		end
	end
	carApi().finish(trip)
end

-- an arriving guest's body made at the park's door and walking its wants while its park token is the trip's; it
-- counts as entered only off the car
local function parkMain(m: Member, door: Door, token: number)
	local npc = LifeBodies.makeBody(m.look, m.name, N.Group.House, nil)
	if npc == nil then
		m.failed = "no body built"
		return
	end
	if m.parkToken ~= token or m.dead or not S.alive then
		npc.model:Destroy() -- given back to the lift, or the party gone, while it was made
		return
	end
	m.npc, m.built = npc, true
	local ok, err = pcall(NpcBody.enter, npc, NpcBody.facing(door.at, door.face), S.house)
	if not ok then
		warn(MODULE .. tostring(m.name) .. " could not enter the park: " .. tostring(err))
		m.failed = "could not enter"
		npc.model:Destroy()
		return
	end
	NpcBody.animate(npc)
	m.inPark = true
	LifeWalkers.walkerLoop(m, LifeWalkers.guestIdle)
end

-- parkMain in a pcall; its end recorded (parkExit), so a give-back waits for it
local function parkGuest(m: Member, door: Door, token: number)
	local ok: boolean, err: unknown = pcall(parkMain, m, door, token)
	if not ok then
		warn(MODULE .. tostring(m.name) .. ": " .. tostring(err))
		m.failed = "its park thread failed"
	end
	m.parkExit = token
end

-- an arrival given back to the lift: the trip finished, the park's bodies removed and, once each park thread has
-- stopped (StuckTime at most), each guest as before it was made; one whose thread has not stopped fails
local function backToLift(p: Party, trip: Trip)
	carApi().finish(trip)
	for _, m in p.members do
		m.parkToken = nil
		if m.npc ~= nil then
			m.npc.model:Destroy()
		end
	end
	local deadline = os.clock() + C.StuckTime
	local waiting = true
	while S.alive and waiting and os.clock() < deadline do
		waiting = false
		for _, m in p.members do
			waiting = waiting or m.parkExit ~= trip.id
		end
		if waiting then
			task.wait(C.Tick)
		end
	end
	for _, m in p.members do
		if m.parkExit == trip.id then
			m.npc, m.built, m.inPark, m.want, m.failed, m.parkExit = nil, nil, nil, nil, nil, nil
		else
			m.failed = "its park body did not stop"
		end
	end
	warn(MODULE .. "party " .. tostring(p.id) .. "'s car did not leave the Sky Garden; it comes up by lift")
end

-- where the party stands at the bay stand, on the Building's plan: SkyCarPartyRules.greetSpot from the host's post, the
-- way it faces and the stand's desk point, clear of the stand's front face by the agent's radius and the spot's reach
-- (a walker may stop that far short). With no desk point or no facing, warned once, it stands GreetGap (the main desk's)
-- clear of the post along the facing, as unmeasured
local function greetSpot(h: Host, post: Place): Rules.Spot
	local postAt: Rules.Point = { x = post.plan[1], y = post.plan[2] }
	local fx, fy = LifeGeo.planVector(post.face - post.at)
	local face: Rules.Point = { x = fx, y = fy }
	local clear = C.AgentRadius + C.SpotReach
	local desk = HostDesks.point(h.desk)
	local spot: Rules.Spot? = nil
	if desk ~= nil then
		local dx, dy = LifeGeo.planOf(desk.WorldPosition)
		spot = Rules.greetSpot(postAt, face, { x = dx, y = dy }, C.AisleGap, clear)
	end
	if spot ~= nil then
		return spot
	end
	warnOnce(WARN.Greet, "the bay stand's desk point or the host's facing is missing: the party stands unmeasured")
	local length = math.sqrt(fx ^ 2 + fy ^ 2)
	local dir: Rules.Point = if length > 0 then { x = fx / length, y = fy / length } else { x = 1, y = 0 }
	local out = C.GreetGap + clear
	return { at = { x = postAt.x + dir.x * out, y = postAt.y + dir.y * out }, dir = dir }
end

-- the greeting walk at the bay desk: standing places round the greeting spot in front of the bay stand (greetSpot),
-- rows stepping away from the stand, facing the host
local function greetWalk(p: Party, h: Host)
	local post, floor = h.post, h.floor
	if post == nil or floor == nil then
		return
	end
	local spot = greetSpot(h, post)
	local places = LifeParties.standing({ spot.at.x, spot.at.y }, { spot.dir.x, spot.dir.y }, #p.members, floor)
	LifeParties.setWants(p, function(_: Member, k: number)
		return {
			kind = Want.Walk,
			points = { places[k] },
			reach = C.SpotReach,
			reset = true,
			face = post.at,
			what = What.Greet,
		}
	end, true)
	p.greetWalk = true
end

-- the car's leg of an arrival, from booking: true once off the car (or the party gone), false given back to the lift
local function fly(p: Party, trip: Trip, door: Door): boolean
	for _, m in p.members do
		m.parkToken = trip.id
		task.spawn(parkGuest, m, door, trip.id)
	end
	local ride = Rules.new(os.clock())
	local walking = false
	local fx: Rules.Effects = {
		go = function(): boolean
			return seatAndGo(trip, p.members, BEHIND.Arrive)
		end,
		out = function()
			getOut(trip, p.members)
		end,
		back = function()
			backToLift(p, trip)
		end,
	}
	while S.alive and S.partySet[p] do
		if not walking then
			walking = true
			for _, m in p.members do
				walking = walking and (m.inPark == true or m.failed ~= nil)
			end
			if walking then
				walkTo(p, trip.boardPoints, What.Board)
			end
		end
		local action = runTrip(ride, trip, os.clock(), walking and allDone(p), fx)
		if action == ACTION.Back then
			return false
		elseif action == ACTION.Out then
			return true
		end
		task.wait(C.Tick)
	end
	carApi().finish(trip)
	return true
end

-- an arrival's leg from booking: the door, the car's flight and, off the car, the greeting walk; true once the car
-- took the party (or it was removed on the way), false given back to the lift
local function carLeg(p: Party, h: Host, trip: Trip): boolean
	local door = doorFor(trip.boardPoints)
	if door == nil then
		carApi().finish(trip)
		return false
	end
	-- the car's deadline stays on a party given back to the lift: it holds the lift's whole arrival
	p.arriveLimit, p.skyCarBay = SC.ArriveLimit, SC.HouseBay
	if not fly(p, trip, door) then
		p.skyCarBay = nil
		return false
	end
	if not S.alive or not S.partySet[p] then
		return true
	end
	for _, m in p.members do
		m.entered = m.npc ~= nil
		m.inPark = nil
	end
	greetWalk(p, h)
	p.entered = true
	return true
end

function LifeSkyCar.arrive(p: Party): boolean
	local h = houseHost()
	if h == nil or carsOff() or not eligible(p, h) or not Rules.takes(SC.ArriveShare, S.rng:NextNumber()) then
		return false
	end
	local api = trips()
	if api == nil or not api.ready(SC.ParkBay, SC.HouseBay) then
		return false
	end
	local trip = api.book(SC.ParkBay, SC.HouseBay, #p.members)
	if trip == nil then
		return false
	end
	-- the leg from booking: an error in it finishes the trip and sends the party to the lift
	local ok, took = Rules.guarded(function(): boolean
		return carLeg(p, h, trip)
	end, function(err: unknown)
		warn(MODULE .. "party " .. tostring(p.id) .. "'s car: " .. tostring(err) .. "; it comes up by lift")
		carApi().finish(trip)
		local cleaned: boolean, why: unknown = pcall(backToLift, p, trip)
		if not cleaned then
			warn(MODULE .. "party " .. tostring(p.id) .. "'s give-back to the lift: " .. tostring(why))
		end
		p.skyCarBay = nil
	end)
	return ok and took == true
end

-- the leaving guests out at the Sky Garden walk to the park's door (BoardLimit at most) and are removed there
local function toDoor(members: { Member }, door: Door)
	local want = { kind = Want.Walk, points = { door.at }, reach = C.SpotReach, reset = true }
	for _, m in members do
		m.want = table.clone(want)
	end
	local deadline = os.clock() + SC.BoardLimit
	local walking = true
	while S.alive and walking and os.clock() < deadline do
		task.wait(C.Tick)
		walking = false
		for _, m in members do
			walking = walking or not (m.want ~= nil and m.want.done == true)
		end
	end
end

-- the leaving ride after go: Out, the guests walk to the park's door; Back (the car never flew), they are removed by
-- the house bay, warned. Either way the trip is finished and the guests removed
local function rideOut(members: { Member }, trip: Trip, ride: Rules.Ride, door: Door)
	local done = false
	local fx: Rules.Effects = {
		go = function(): boolean
			return true
		end,
		out = function()
			getOut(trip, members)
			toDoor(members, door)
			done = true
		end,
		back = function()
			warn(MODULE .. "a leaving party's car never flew; its guests are removed by the house bay")
			done = true
		end,
	}
	local ok, err = pcall(function()
		while S.alive and not done do
			runTrip(ride, trip, os.clock(), true, fx)
			if not done then
				task.wait(C.Tick)
			end
		end
	end)
	if not ok then
		warn(MODULE .. "a leaving party's ride: " .. tostring(err))
	end
	carApi().finish(trip)
	for _, m in members do
		LifeParties.despawn(m)
	end
end

-- a leaving party's car held while it walks to the board points: finished if the party leaves the house first
local function holdWatch(p: Party, car: Rules.Booking)
	Rules.watch(p, car, function()
		return S.alive and S.partySet[p] == true
	end, function()
		task.wait(C.Tick)
	end)
end

-- a leaving party's car, booked: its claims go and it walks to the board points; false when no car or door
local function bookOut(p: Party, now: number): boolean
	local h = houseHost()
	if h == nil or carsOff() or not eligible(p, h) or p.leaveFloor ~= nil or p.calling or p.depart ~= nil then
		return false
	end
	if #p.members == 0 or LifeParties.floorOf(p) ~= h.floor or not Rules.takes(SC.LeaveShare, S.rng:NextNumber()) then
		return false
	end
	local api = trips()
	local trip = if api ~= nil and api.ready(SC.HouseBay, SC.ParkBay)
		then api.book(SC.HouseBay, SC.ParkBay, #p.members)
		else nil
	if trip == nil then
		return false
	end
	local car = {
		trip = trip,
		ride = Rules.new(now),
		door = nil :: Door?,
		finish = function()
			carApi().finish(trip)
		end,
	}
	return Rules.hold(p, car, function()
		car.door = doorFor(trip.exitPoints)
		if car.door == nil or not S.alive or not S.partySet[p] then
			return false
		end
		Claims.releaseAll(p)
		p.group, p.area = nil, nil
		walkTo(p, trip.boardPoints, What.Board)
		task.spawn(holdWatch, p, car)
		return true
	end)
end

function LifeSkyCar.leaveStep(p: Party, now: number): boolean
	if p.skyCarLeave == false then
		return false
	end
	if p.skyCarLeave == nil then
		p.skyCarLeave = false
		return bookOut(p, now)
	end
	local car = p.skyCarLeave
	local trip: Trip = car.trip
	local fx: Rules.Effects = {
		go = function(): boolean
			return seatAndGo(trip, p.members, BEHIND.Leave)
		end,
		out = function() end, -- not before go: the ride's own (rideOut)
		back = function()
			Rules.release(p, car)
			warn(MODULE .. "party " .. tostring(p.id) .. "'s car did not leave MOONLIGHT; it takes the lift")
		end,
	}
	local count = 0
	for _, result in LifeParties.results(p) do
		count += 1
		if not result.ok then
			fx.back()
			return false
		end
	end
	local action = runTrip(car.ride, trip, now, count == #p.members, fx)
	if action == ACTION.Go and Rules.transfer(p, car) then
		local riders = p.members
		p.members, p.boarding = {}, true
		task.spawn(rideOut, riders, trip, car.ride, car.door)
		Machine.handle(p, Event.Arrived, now, C, S.rng)
	end
	return action ~= ACTION.Back
end

-- the posts found in the place: each tagged Attachment with string Bay and Role; others warned once
local function findPosts(): ({ Rules.Found }, { Attachment })
	local found: { Rules.Found }, at: { Attachment } = {}, {}
	for _, inst in CollectionService:GetTagged(NAMES.PostTag) do
		local bay, role = inst:GetAttribute(NAMES.BayAttribute), inst:GetAttribute(NAMES.RoleAttribute)
		if inst:IsA(CLASS.Attachment) and type(bay) == "string" and type(role) == "string" then
			table.insert(found, { bay = bay, role = role, name = inst:GetFullName() })
			table.insert(at, inst :: Attachment)
		else
			warnOnce(
				inst:GetFullName(),
				inst:GetFullName() .. " is no Attachment with a Bay and a Role: nobody is posted there"
			)
		end
	end
	return found, at
end

-- a post's spec for LifePlaces.place (a site's: its point, the point it faces, its plan point) on the floor or staff
-- site it stands on; nil, warned, off every floor and site
local function specOf(a: Attachment): ({ [string]: any }?, string?)
	local at = a.WorldPosition
	local floor = LifeGeo.floorAt(at)
	if floor == nil or (Kit.Lifts.Floors[floor] ~= nil and LifeGeo.floorNear(at, C.FloorBand) == nil) then
		warnOnce(a:GetFullName(), a:GetFullName() .. " stands on no floor or staff site: nobody is posted there")
		return nil, nil
	end
	local x, y = LifeGeo.planOf(at)
	local face = at + LifeGeo.flat(a.WorldCFrame.LookVector)
	return { site = { at = at, face = face, plan = { x, y } }, floor = floor }, floor
end

function LifeSkyCar.postings(): { BayPost }
	local found, at = findPosts()
	local out: { BayPost } = {}
	for _, posting in Rules.postings(found, C.Staff, POST_CFG) do
		local spec, floor = specOf(at[posting.found])
		if spec ~= nil and floor ~= nil then
			table.insert(out, { entry = posting.entry, source = posting.source, spec = spec, floor = floor })
		end
	end
	return out
end

function LifeSkyCar.hostPosted(r: { [string]: any })
	local bay: string = r.entry.bay
	local h = hosts[bay]
	if h == nil then
		h = { m = Staff.newHost(os.clock()), leading = false }
		hosts[bay] = h
	end
	h.npc, h.record, h.post, h.floor = r.npc, r, r.post, r.postFloor
end

function LifeSkyCar.hosts(): { [string]: Host }
	return hosts
end

return LifeSkyCar
