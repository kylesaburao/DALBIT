--!strict
-- The house life's places from Plan (6b3-L, the Life split): the club's dancing spot sets and the DJ the dancers face,
-- where a leaving club party regroups, each floor's lift hall waiting spots and the lifts' call direction, the host's
-- post and the greeting spot, the staff posts and pickups, a post's place on the floor, a visit's lobby floor and its
-- photographer's post, the service lift's floors and landings, and the main lift core. All are Plan's and Kit's,
-- worked out at require but for the places found on the floor (place: LifePlaces.init and the callers' own, after
-- LifeSetup.init made S.cfg).
--
--   LifePlaces.spots, PIT, VIP, STANDS -- the pit's spots (ClubSpots.spots, shared with ClubLife); the dancing spot sets,
--                         -- each { spots, key (a spot's key in Claims) }: the pit's, the VIP floor's (ClubSpots.vipSpots,
--                         -- the dance inlay's tile centres, shared with ClubLife's VIP dancers) for a VIP party, and the
--                         -- VIP ledge's standing places beside the inlay for a visit's party (Kit.Celeb.ClubStands)
--   LifePlaces.spotSet(p, r) -- a guest's spot set: its own where its party gave it one (a visit's), else its party's
--   LifePlaces.djAt        -- the DJ console the dancers face (Plan.DJ_CLUB's middle)
--   LifePlaces.regroupAt, regroupDir -- where a leaving club party regroups: inside the club's flush door, half an aisle
--                         -- into the vestibule (HouseRules.regroupSpot)
--   LifePlaces.lobbyHalls  -- floor -> its lift hall (HouseRules.liftHall: its floor rect, doors, pieces and signs)
--   LifePlaces.lobbySpots  -- floor -> the lift hall's waiting spots per lift door (door i is car i's) from the hall's
--                         -- built geometry (HouseRules.liftHall, Circulation.lobbyPieces; HouseRules.lobbySpots)
--   LifePlaces.assignedCar(floor, dir) -- the car assigned to the parties' call at floor in dir (1 up, -1 down): its
--                         -- number (Kit.Lifts.Numbers), or nil while none is (Lifts.assignedCar where the lifts have it)
--   LifePlaces.leaveDir(floor) -- the way a leaving party's call goes (Lifts.depart's): toward the street where there is
--                         -- one, else down, or up from the lowest floor
--   LifePlaces.CLUB_FLOOR  -- ECLIPSE's floor
--   LifePlaces.greetAt, greetDir -- where an arriving party stops for its bow, between the host's post and the core door
--                         -- the guests come out of (HouseRules.greetSpot)
--   LifePlaces.greetFrom   -- where they come out: the core door's middle on the core's south face (FillOrder's from)
--   LifePlaces.POSTS, PICKUPS -- the staff posts (Kit.Npc.Staff's post keys) and the servers' pickups: each { rect, side,
--                         -- gap } beside a counter or desk, or { at, toward }, with its floor; the cart's where Plan
--                         -- has CART_BAR_POST and CART_BAR_PICKUP, the lower bars' pickups (Kit.Bars.Places); and each
--                         -- staff site's (LifeGeo.SITES: the park's, keyed Kit.Npc.ParkSite) post and pickup, { site
--                         -- = { at, face, plan } } with the site's key as its floor, where the site's page is: without
--                         -- it the site's post is missing and a roster entry on it is skipped (warned)
--   LifePlaces.place(spec, k, n, taken, who) -- a post's place: { at (on the floor), face (the world point it faces),
--                         -- plan, out }; one that falls back to its unchecked slot warns, once per who and slot; out
--                         -- (beside a counter, in a row of stands: inRow): where a walker leaving it steps first (rowOut);
--                         -- a site's is its page's point snapped onto the floor (LifeGeo.snap), facing its page's way,
--                         -- with no out
--   LifePlaces.init()      -- the places found on the floor at start: S.hostPost (the host's), S.photoPost (a visit's
--                         -- photographer's, beside the host desk, Kit.Celeb.PhotoPost)
--   LifePlaces.lobbyFloor, lobbyVenue, greetFace -- a visit's fans' floor (Kit.Celeb.LobbyFloor), the venue whose guests
--                         -- come up there (their itinerary), and the point they face (the greeting spot)
--   LifePlaces.SERVICE     -- the service lift's floors (Kit.Lifts.Service.Floors) that Kit.Lifts.Floors knows, by key
--   LifePlaces.foodFloor(g) -- the floor a seat group's food rides the service lift to (nil on the main floor)
--   LifePlaces.STAND, landing(floor), liftLoad() -- where a server stands at the service lift's door on a floor
--                         -- (ServiceLift.stand, else the floor's pickup, else its lift lobby's teleport spot,
--                         -- FloorLanding.teleport; S.landings)
--   LifePlaces.coreMin, coreMax -- the main lift core (the lobby and its door passage) as a plate box (LifeGeo.box and
--                         -- within), where a player stepping out onto the hall gets a greeting
-- The places' world points stand on the Building through the building frame (LifeGeo.world), a floor's by its own
-- (LifeGeo.floorWorld), a staff site's by the site's (StaffSites).
-- Kit values: Kit.Npc (AisleGap, CounterGap, GreetGap, StandRoom, AgentRadius, StreetFloor, Waiting, FloorLevels,
-- Manners.Pass and Manners.Room),
-- Kit.Celeb (ClubStands, LobbyFloor, PhotoPost), Kit.Bars.Places, Kit.Lifts (Floors, MAIN, LOWER, Service.Floors).
-- Mirror of studio/npc/LifePlaces.luau in the project folder.
local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any
local N = require(DalbitNpcs.LifeNames) :: any
local LifeGeo = require(DalbitNpcs.LifeGeo) :: any
local LifeLinks = require(DalbitNpcs.LifeLinks) :: any
local PostSlots = require("./PostSlots")

-- the place warnings' key part for a stand with no room to step out of its row (rowOut)
local ROW_OUT = "out"

local Kit, Plan, Circulation, ClubSpots, HouseRules, NpcWalk, Lifts =
	D.Kit, D.Plan, D.Circulation, D.ClubSpots, D.HouseRules, D.NpcWalk, D.Lifts
local FloorLanding = D.FloorLanding -- a lift floor's landing through its frame: the teleport spot's world point
local C, CELEB = Kit.Npc, Kit.Celeb
local FLOORS, MAIN, LOWER = Kit.Lifts.Floors, Kit.Lifts.MAIN, Kit.Lifts.LOWER
local box, floorPoint, floorWorld, world = LifeGeo.box, LifeGeo.floorPoint, LifeGeo.floorWorld, LifeGeo.world

-- a party (Machine's record) and a guest: loose records many Life modules add fields to
type Party = any
type Member = any
-- a dancing spot set: its spots (world points) and a spot's key in Claims
export type SpotSet = { spots: { any }, key: (number) -> any }
-- a post or pickup: beside a counter (rect, side, gap) or at a plan point (at), facing toward, on floor; or a staff
-- site's (site: its world point, the world point it faces and its plan point), its floor the site's key
export type PostSpec = { [string]: any }
-- a post's place: on the floor, the world point it faces, its plan point
export type Place = { at: any, face: any, plan: { number }, out: any? }

local LifePlaces = {}

-- the club: its pit spots (shared with ClubLife), the DJ console the dancers face, and where a leaving party regroups:
-- inside the club's flush door, half an aisle into the vestibule (HouseRules.regroupSpot)
local spots = ClubSpots.spots(Plan, world, C)
-- the dancing spot sets, each { spots, key (a spot's key in Claims) }: the pit's, and the VIP floor's (ClubSpots.vipSpots,
-- the dance inlay's tile centres, shared with ClubLife's VIP dancers) for a VIP party (the club event's, a visit's);
-- and the VIP ledge's standing places beside the inlay for a visit's party (Kit.Celeb.ClubStands, LifeCelebParty.clubSeek)
local CLUB_VENUE = Kit.ClubLife.Venue -- the show venue whose spots these are: its id prefixes their Claims keys
local PIT: SpotSet = {
	spots = spots,
	key = function(i)
		return ClubSpots.key(CLUB_VENUE, i)
	end,
}
local VIP: SpotSet = {
	spots = ClubSpots.vipSpots(Plan, world),
	key = function(i)
		return ClubSpots.vipKey(CLUB_VENUE, i)
	end,
}
local STANDS: SpotSet = {
	spots = ClubSpots.vipSpots(Plan, world, CELEB.ClubStands.at),
	key = function(i)
		return CELEB.ClubStands.key .. i
	end,
}
-- a guest's spot set: its own where its party gave it one (a visit's, LifeCelebParty.clubSeek), else its party's
local function spotSet(p: Party, r: Member?): SpotSet
	return if r and r.spotSet then r.spotSet elseif p.vip then VIP else PIT
end
local dj = Plan.DJ_CLUB
local djAt = world((dj[1] + dj[3]) / 2, (dj[2] + dj[4]) / 2, Plan.Z_LOWER)
local regroupAt, regroupDir = HouseRules.regroupSpot(Plan, C.AisleGap)
-- where leaving parties wait in each floor's lift hall: spots per lift door (door i is car i's) from the hall's built
-- geometry (HouseRules.liftHall, the pieces Circulation.lobbyPieces lays out; HouseRules.lobbySpots, Kit.Npc.Waiting)
local lobbyHalls: { [string]: any } = {}
local lobbySpots: { [string]: any } = {}
for key in FLOORS do
	lobbyHalls[key] = HouseRules.liftHall(Plan, key, Kit, Lifts.doors(Plan), Lifts.at, Circulation.lobbyPieces)
	lobbySpots[key] = HouseRules.lobbySpots(lobbyHalls[key], C.Waiting)
end
-- The car assigned to the parties' call at floor in dir (1 up, -1 down): its number (Kit.Lifts.Numbers, "1" to "6",
-- its door's index in Lifts.doors), or nil while none is. Lifts.assignedCar (brief 26) where the lifts have it.
local function assignedCar(floor: string, dir: number): string?
	local assigned: ((string, number) -> string?)? = Lifts.assignedCar
	return if assigned then assigned(floor, dir) else nil
end
-- the way a leaving party's call goes from floor (Lifts.depart's): toward the street where there is one, else down,
-- or up from the lowest floor (by the floors' world heights, Kit.Npc.FloorLevels)
local LEVELS = C.FloorLevels
local function leaveDir(floor: string): number
	local to = C.StreetFloor
	if to and LEVELS[to] and to ~= floor then
		return if LEVELS[to].z > LEVELS[floor].z then 1 else -1
	end
	for _, f in LEVELS do
		if f.z < LEVELS[floor].z then
			return -1
		end
	end
	return 1
end
local CLUB_FLOOR = LOWER

-- the host's post (south of the desk, which stands against the core) and where an arriving party stops for its bow,
-- between the post and the core door the guests come out of (HouseRules.greetSpot); the host faces it
local hostPlan = HouseRules.post(Plan.HOST_DESK, N.Side.S, C.CounterGap).at
local greetAt, greetDir = HouseRules.greetSpot(Plan, hostPlan, C.GreetGap)
-- where an arriving party comes out into the hall: the core door's middle on the core's south face
local greetFrom = { (Plan.CORE_DOOR[1] + Plan.CORE_DOOR[2]) / 2, Plan.CORE[2] }

-- staff posts (Kit.Npc.Staff's post keys): beside a counter or desk (rect, side, gap), staff sharing one spread along
-- it, facing it unless toward says otherwise; floor: a key of Kit.Lifts.Floors
-- the core's north face east of the service lift's lower door, to half an aisle short of the fire stair's door (the
-- core's blank wall between them): the servers' stations there stand off the pickup in front of the service door
local serviceLift = { Plan.SVC_DOOR_LOWER[2], Plan.CORE[4], Plan.FIRE_DOOR_LOWER[1] - C.AisleGap, Plan.CORE[4] }
local serviceDoor = { Plan.SVC_DOOR_LOWER[1], Plan.CORE[4], Plan.SVC_DOOR_LOWER[2], Plan.CORE[4] }
local POSTS: { [string]: PostSpec } = {
	HostDesk = { rect = Plan.HOST_DESK, side = N.Side.S, gap = C.CounterGap, toward = greetAt, floor = MAIN },
	KitchenLine = { rect = Plan.KITCHEN_WEST, side = N.Side.E, gap = C.CounterGap, floor = MAIN },
	Pass = { rect = Plan.KITCHEN_PASS, side = N.Side.S, gap = C.CounterGap, floor = MAIN },
	GlassBar = { rect = Plan.BAR_COUNTER, side = N.Side.S, gap = C.CounterGap, floor = LOWER },
	UmbraBar = { rect = Plan.UMBRA_BAR, side = N.Side.N, gap = C.CounterGap, floor = LOWER },
	ServiceBar = { rect = Plan.SERVICE_BAR, side = N.Side.W, gap = C.CounterGap, floor = LOWER },
	HallDj = { at = Plan.DJ_SPOT, toward = Plan.DJ_FRONT, floor = MAIN },
	CoatCheck = { rect = Plan.COAT_CHECK, side = N.Side.N, gap = C.CounterGap, floor = LOWER },
	Podium = { rect = Plan.SECURITY_PODIUM, side = N.Side.W, gap = C.CounterGap, floor = LOWER },
	VipStand = { rect = Plan.VIP_HOST_STAND, side = N.Side.S, gap = C.CounterGap, floor = LOWER },
	-- the servers' stations: the pass's dining side upstairs, along the service lift east of its door downstairs
	Station = { rect = Plan.KITCHEN_PASS, side = N.Side.N, gap = C.AisleGap, floor = MAIN },
	ServiceLift = { rect = serviceLift, side = N.Side.N, gap = C.AisleGap, floor = LOWER },
}
-- the servers' pickups: the kitchen pass's dining side, in front of the lower service lift door
local PICKUPS: { [string]: PostSpec } = {
	Pass = { rect = Plan.KITCHEN_PASS, side = N.Side.N, gap = C.AisleGap, floor = MAIN },
	ServiceLift = { rect = serviceDoor, side = N.Side.N, gap = C.AisleGap, floor = LOWER },
	-- where a Lift job loads the service lift on 151: in front of its door on the core's west face, the kitchen side
	LiftLoad = {
		rect = { Plan.CORE[1], Plan.SVC_DOOR_MAIN[1], Plan.CORE[1], Plan.SVC_DOOR_MAIN[2] },
		side = N.Side.W,
		gap = C.AisleGap,
		floor = MAIN,
	},
}
-- the terrace drinks cart (6b2), where Plan has it: its bartender's post behind the counter ({ x, y, yaw }), facing the
-- way its yaw turns (HouseRules.ahead), and its pickup, facing the post; without them the Cart post is missing
-- and a roster entry on it is skipped
if Plan.CART_BAR_POST and Plan.CART_BAR_PICKUP then
	local post = Plan.CART_BAR_POST
	POSTS.Cart = { at = post, toward = HouseRules.ahead(post), floor = MAIN }
	PICKUPS.Cart = { at = Plan.CART_BAR_PICKUP, toward = post, floor = MAIN }
end
-- the lower bars' pickups (6b2, Kit.Bars.Places): at the counter's end, facing the counter, on its post's floor
for _, bar in Kit.Bars.Places do
	local r = POSTS[bar.post].rect
	PICKUPS[bar.post] =
		{ at = bar.pickup, toward = { (r[1] + r[3]) / 2, (r[2] + r[4]) / 2 }, floor = POSTS[bar.post].floor }
end
-- each staff site's post and pickup (the park's, brief 67), keyed by the site's key, which is also their floor: the
-- post facing its page's way, the pickup facing the post
for _, site in LifeGeo.SITES do
	local post = Vector3.new(site.post.X, site.post.Y, site.post.Z)
	POSTS[site.key] = {
		site = { at = post, face = Vector3.new(site.face.X, site.face.Y, site.face.Z), plan = site.plan },
		floor = site.key,
	}
	PICKUPS[site.key] = {
		site = { at = Vector3.new(site.pickup.X, site.pickup.Y, site.pickup.Z), face = post, plan = site.pickupPlan },
		floor = site.key,
	}
end

-- the nearest spot along spec's side (spec.rect, length long) to slot base (PostSlots.pick: StandRoom steps from it,
-- and the room left between the places given before), whose place is clear for room (NpcWalk.clear: a box room
-- across; nil: not checked, by spacing alone) and at least room (StandRoom at least) from every place in given; nil
-- when none is
-- a side's stand line (spec.rect's side, gap out) as its two ends: HouseRules.post at 0 and 1
local function sideOf(spec: PostSpec): { { number } }
	return {
		HouseRules.post(spec.rect, spec.side, spec.gap, 0).at,
		HouseRules.post(spec.rect, spec.side, spec.gap, 1).at,
	}
end

local function clearSlot(spec: PostSpec, base: number, length: number, room: number?, given: { { number } }): any?
	local r = spec.rect
	local ends = sideOf(spec)
	local a, b = ends[1], ends[2]
	local apart = if room ~= nil then math.max(room, C.StandRoom) else C.StandRoom
	local found = nil
	local t = PostSlots.pick(a, b, base, apart, C.StandRoom / length, given, function(p: { number }): boolean
		local qa = floorPoint(p, spec.floor)
		found = qa
		return room == nil or NpcWalk.clear(qa, S.cfg, room)
	end)
	if t == nil or found == nil then
		return nil
	end
	return { p = HouseRules.post(r, spec.side, spec.gap, t), at = found }
end

-- a post's slot k of n at plan point slot, with no clear room near it, stands there unchecked: warned once per who (the
-- NPC it is for) and slot
local function warnUnchecked(slot: { number }, k: number, n: number, who: string?)
	-- the slot by its plan point, so two posts' slot k never share a warning
	local key = tostring(who) .. N.Key.Sep .. slot[1] .. N.Key.Sep .. slot[2]
	if S.placeWarned[key] then
		return
	end
	S.placeWarned[key] = true
	warn(
		string.format(
			"LifePlaces: %s's place %d of %d has no clear room; it stands on its slot unchecked (plan %.1f,%.1f)",
			tostring(who),
			k,
			n,
			slot[1],
			slot[2]
		)
	)
end

-- where a walker leaving a stand in a row beside a counter (inRow; p: HouseRules.post's, at and the counter's face
-- toward) steps first: Manners.Pass further out across the side (PostSlots.out), so its neighbours on the row are a pass
-- to its side and the way it walks on starts clear of them, on floor, when a steered body's room (Manners.Room) is clear
-- there; else nil (it walks off from its stand), warned once per who
local function rowOut(p: { at: { number }, toward: { number } }, floor: string, who: string?): any?
	local M = C.Manners
	local plan = PostSlots.out(p.at, p.toward, M.Pass)
	if plan ~= nil then
		local q = floorPoint(plan, floor)
		if NpcWalk.clear(q, S.cfg, M.Room) then
			return q
		end
	end
	local key = tostring(who) .. N.Key.Sep .. p.at[1] .. N.Key.Sep .. p.at[2] .. N.Key.Sep .. ROW_OUT
	if not S.placeWarned[key] then
		S.placeWarned[key] = true
		warn(
			string.format(
				"LifePlaces: %s's place has no room to step out of its row; it walks off from its stand (plan %.1f,%.1f)",
				tostring(who),
				p.at[1],
				p.at[2]
			)
		)
	end
	return nil
end

-- whether a stand on spec's side, one of n there, stands in a row it steps out of first (place's out): n stands share
-- the side, or another post's or pickup's side of the same facing lies on its line within a pass of it
-- (PostSlots.sharesLine: the kitchen pass's pickup among the servers' stations, the service lift's pickup beside their
-- row). A stand alone on its line has no neighbours to step out from (the coat check's and the podium's, each with a wall
-- a stud or two behind it)
local function inRow(spec: PostSpec, n: number): boolean
	if n > 1 then
		return true
	end
	local others: { { { number } } } = {}
	for _, specs in { POSTS, PICKUPS } do
		for _, other in specs do
			if other ~= spec and other.rect ~= nil and other.side == spec.side then
				table.insert(others, sideOf(other))
			end
		end
	end
	local own = sideOf(spec)
	return PostSlots.sharesLine(own[1], own[2], others, C.Manners.Pass)
end

-- a post's place: { at (on the floor), face (the world point it faces), plan (its plan point) }; a staff site's, its
-- page's point snapped onto the floor (LifeGeo.snap), facing its page's way; else slot k of n along it
-- (HouseRules.slotApart: places at least the path agent's room apart where the side is long enough, else in equal
-- shares). On a side (spec.rect) it is the nearest spot along that side to the slot (PostSlots.pick: StandRoom steps
-- from it, and the room left between the places given before), with room for
-- the path agent (a 2 * AgentRadius box clear and that far from the places given out before, so a walk from it finds a
-- path; for a post at least AgentRadius off its side), else with room for a body alone (StandRoom), else the slot as it
-- is, unchecked: warned once per who (the NPC it is for, when given) and slot. A work top's stand (HouseRules.postRooms:
-- gap below half a StandRoom, its body touching its counter by design) is placed by spacing alone, unchecked and not
-- warned unless no spaced spot is left. Never within StandRoom of a place given out before on the same post key (taken:
-- their plan points, the new one added)
local function place(spec: PostSpec, k: number, n: number, taken: { { number } }?, who: string?): Place
	local site = spec.site
	if site ~= nil then
		if taken then
			table.insert(taken, site.plan)
		end
		return { at = LifeGeo.snap(site.at), face = site.face, plan = site.plan }
	end
	local p: { at: { number }, toward: { number } } = { at = spec.at, toward = spec.toward }
	local at = nil
	if spec.rect then
		local r = spec.rect
		local length = if spec.side == N.Side.N or spec.side == N.Side.S then r[3] - r[1] else r[4] - r[2]
		local rooms: { number } = HouseRules.postRooms(spec.gap, C.AgentRadius, C.StandRoom)
		local base = HouseRules.slotApart(k, n, length, if #rooms > 0 then rooms[1] else C.StandRoom)
		local given: { { number } } = if taken ~= nil then taken else {}
		for _, room in rooms do
			local found = clearSlot(spec, base, length, room, given)
			if found ~= nil then
				p, at = found.p, found.at
				break
			end
		end
		if #rooms == 0 then
			local found = clearSlot(spec, base, length, nil, given)
			if found ~= nil then
				p, at = found.p, found.at
			end
		end
		if at == nil then
			p = HouseRules.post(r, spec.side, spec.gap, base)
			warnUnchecked(p.at, k, n, who)
		end
	end
	if at == nil then
		at = floorPoint(p.at, spec.floor)
	end
	if taken then
		table.insert(taken, p.at)
	end
	local toward = spec.toward or p.toward
	return {
		at = at,
		face = floorWorld(toward[1], toward[2], spec.floor),
		plan = p.at,
		out = if spec.rect and inRow(spec, n) then rowOut(p, spec.floor, who) else nil,
	}
end

-- a visit's fans and photographer (49): their floor, the venue whose guests come up there (their itinerary), the
-- photographer's post beside the host desk and the way they all face: toward where the star stops for the host's bow
local lobbyFloor = CELEB.LobbyFloor
local lobbyVenue: string? = nil
do
	local names: { string } = {}
	for name in C.Venues do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		if not lobbyVenue and C.Venues[name].arrive == lobbyFloor then
			lobbyVenue = name
		end
	end
end
local greetFace = floorWorld(greetAt[1], greetAt[2], lobbyFloor)

-- the places found on the floor at start (after LifeSetup.init): the host's post, a visit photographer's
function LifePlaces.init()
	S.hostPost = place(POSTS.HostDesk, 1, 1, nil, N.Role.Host)
	S.photoPost = place({
		rect = CELEB.PhotoPost.rect,
		side = CELEB.PhotoPost.side,
		gap = CELEB.PhotoPost.gap,
		toward = greetAt,
		floor = lobbyFloor,
	}, 1, 1, nil, N.Post.Photo)
end

-- the service lift's floors (Kit.Lifts.Service.Floors) that Kit.Lifts.Floors knows, by key, and their world heights
-- (Kit.Npc.FloorLevels)
local SERVICE: { [string]: any } = {}
local SERVICE_LEVELS: { [string]: { z: number } } = {}
for _, key in Kit.Lifts.Service.Floors do
	SERVICE[key] = FLOORS[key]
	SERVICE_LEVELS[key] = C.FloorLevels[key]
end
-- the floor a seat group's food rides the service lift to, the service floor nearest its height (Kitchen's floor: nil
-- on the main floor, the kitchen's)
local function foodFloor(g: any): string?
	local key = LifeGeo.floorAt(g.centre, SERVICE_LEVELS)
	return if key ~= MAIN then key else nil
end

-- where a server stands at the service lift's door on floor (ServiceLift.stand): the 151 load point, the 150 pickup, the
-- 181 landing; without the car, the floor's own pickup (LiftLoad, ServiceLift), else its lift lobby's teleport spot
-- (Kit.Lifts.Floors), else nil
local STAND = { [MAIN] = PICKUPS.LiftLoad, [LOWER] = PICKUPS.ServiceLift }
local function landing(floor: string): any
	if not S.landings[floor] then
		local lift = LifeLinks.liftCar()
		local ok, at = false, nil
		if lift then
			ok, at = pcall(lift.stand, floor)
		end
		local own = STAND[floor]
		S.landings[floor] = if ok and at
			then at.Position
			elseif own then place(own, 1, 1, nil, floor).at
			elseif FLOORS[floor] ~= nil then (FloorLanding.teleport(
				FloorLanding.of(Kit, floor),
				Kit.Lifts.Teleport
			))
			else nil
	end
	return S.landings[floor]
end
local function liftLoad(): any
	return landing(MAIN)
end

-- the main lift core (the lobby and its door passage), where a player who steps out onto the hall gets a greeting: a
-- plate box (LifeGeo.within)
local coreMin, coreMax =
	box(Plan.CORE[1], Plan.CORE[2], FLOORS[MAIN].z, Plan.CORE[3], Plan.CORE[4], FLOORS[MAIN].z + Plan.LOBBY_H)

LifePlaces.spots = spots
LifePlaces.PIT, LifePlaces.VIP, LifePlaces.STANDS = PIT, VIP, STANDS
LifePlaces.spotSet = spotSet
LifePlaces.djAt = djAt
LifePlaces.regroupAt, LifePlaces.regroupDir = regroupAt, regroupDir
LifePlaces.lobbyHalls = lobbyHalls
LifePlaces.lobbySpots = lobbySpots
LifePlaces.assignedCar = assignedCar
LifePlaces.leaveDir = leaveDir
LifePlaces.CLUB_FLOOR = CLUB_FLOOR
LifePlaces.greetAt, LifePlaces.greetDir, LifePlaces.greetFrom = greetAt, greetDir, greetFrom
LifePlaces.POSTS, LifePlaces.PICKUPS = POSTS, PICKUPS
LifePlaces.place = place
LifePlaces.lobbyFloor, LifePlaces.lobbyVenue, LifePlaces.greetFace = lobbyFloor, lobbyVenue, greetFace
LifePlaces.SERVICE = SERVICE
LifePlaces.foodFloor = foodFloor
LifePlaces.STAND = STAND
LifePlaces.landing = landing
LifePlaces.liftLoad = liftLoad
LifePlaces.coreMin, LifePlaces.coreMax = coreMin, coreMax

return LifePlaces
