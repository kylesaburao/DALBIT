-- The house's NPCs (phase 6a, docs/detail-notes/6a/README.md, README section 14 "HOUSE LIFE"): customer parties and
-- the staff, run by the pure modules of ServerScriptService.DalbitNpcs (Machine, Service, Seating, Population, Staff,
-- SeatGroups, HouseRules) with NpcBody and NpcWalk for the bodies, Claims for every reserved seat and pit spot and
-- HouseLooks for the looks; the lifts only through ServerScriptService.DalbitLifts.Lifts' contract (arrive, depart and
-- their tickets). Values come from Kit.Npc (and Kit.Lifts' floors); geometry from Plan, never typed. The NPCs live in
-- Workspace.DalbitHouse (outside the Building, so its snapshot is unchanged, and not DalbitCrowd, which ClubLife clears).
--
-- Client values: ReplicatedStorage.DalbitHouse (a Configuration) carries one attribute per Kit.Npc.Client entry and a
-- RemoteEvent HostLine, fired with the host's head at each greeting. Destroying this script removes both folders, frees
-- its parties' claims, lets go of the doors it holds open and hands back its lift tickets.
--
-- A controller pass every ControlTick seconds, mirroring the offline evening (studio/npc/tests/run.luau): the seat
-- groups' view (SeatGroups; a group an NPC party holds counts as the NPCs', ClubLife's dancers' seats do not), an
-- arrival (Population), early leavers for players' tables, the servers and the host (Staff), each party's machine
-- (Machine), the players' visits, walla and the doors. Each party, server and step runs in a pcall: one that errors is
-- warned about and, for a party, sent out of the house, and the rest go on. The host also leads players the host desk
-- holds a table for (HostDesk.setLeader, brief 29): to the table on its floor and back to its post.
--
-- Parties: a party arrives by lift on its first venue's floor once its guests are built, riding up from the street
-- (Kit.Npc.StreetFloor) where the lifts have a street floor (Lifts.arrive, the ticket's
-- open, the guests set on its spots; done once the party has moved on and none of its guests is still in the car, the
-- ticket's aboard, so the doors stay open on the walk out) and at HWA walks to the host desk for its bow.
-- Seek claims a whole table for it (Seating.choose, owner the party) and each guest walks to its seat
-- (SeatGroups.seats order) in its own thread. A bench seat with no near place to stand (SeatGroups.bench: a booth seat
-- closed by the glass) is taken from its bench's open end: the guest sits there and slides along the bench to its seat
-- (NpcWalk.slide, SlideTime), once no one sits on the way and no partymate is still to slide past it; leaving, it
-- slides back and steps off there. A party moves on when every guest is there or
-- RegroupWait after the first (a guest who could not get there is set onto its seat), and fails when none got there.
-- Seated, each guest plays Machine.activity's animation over the sit. Its table's jobs (Order, Serve, Bill) go to the
-- service queue under the table's area (HouseRules.area). Leaving, it gathers in its floor's lift hall on waiting spots
-- claimed for it by one lift door (HouseRules.lobbySpots and waitSpots), each guest walking there; once everyone is
-- there it calls a lift (Lifts.depart, down to the street floor where there is one: the doors open), and once its call
-- has a car (Lifts.assignedCar) it moves to the spots by that car's door. Each guest given one of the ticket's
-- spots (clear of anyone already in the car) steps to it, never set onto it; the rest stand. The doors wait on the step
-- while the ticket holds them (Kit.Lifts.BoardHold at most, ended at once by a rider's floor or close request); then,
-- or once every step is over, whoever is aboard rides (the ticket's close shuts the doors on them; a guest then in
-- the doorway, the ticket's inDoor, is set once onto its car spot if aboard, else its lobby point) and the rest stand
-- back on the lobby's spots and call the next car once this one has gone (LiftWait at most). LiftTries calls in all,
-- and after that the party is removed where it stands, in the lobby. Riding down to the street, once its car has
-- opened there (the ticket's landed) it is handed to the street (StreetGuests, 5o's), which walks it off and removes it
-- out of sight; a guest still in the car once its doors stop waiting (Kit.Lifts.ExitHold at most) is set once onto
-- the landing in front of them (the ticket's exits), warned; with no street, or no room there, it is removed in the
-- shut car.
-- At server start the house fills at once, each party placed in its seats part-way through its stay (HouseRules.warm),
-- without walking.
-- ECLIPSE (a club venue): Seek claims a free pit spot (ClubSpots, shared with ClubLife's dancers) for each guest; then
-- each dances there facing the DJ, sits at a free ECLIPSE seat now and then (not during the club event), and dances
-- again, until the stay ends; the party then regroups inside the club's door before it goes on.
-- The experienced clubbers (brief 18 item 25; Clubbers): Population's clubber parties (Kit.Npc.ClubberShare of the
-- club-bound parties) come for ECLIPSE alone, wear ClubberLookData's looks (ServerScriptService.DalbitClub, built by
-- ClubLooks.build) and take free pit spots among those nearest the DJ booth first (ClubSpots.nearBooth,
-- ClubberBooth). Their stay in the club runs through the night: at night (the sky's night, NightCount's rule on the
-- shared clock read from ReplicatedStorage.SkySync) it ends no sooner than the night does (Clubbers.stay), and they
-- then leave as any club party does. A guest of a party whose itinerary starts at UMBRA wears a clubber look at
-- ClubberUmbra.chance (clubbers skip dinner: a party that dines at HWA first never wears one). The guests wear only
-- the guests' part of the looks (Clubbers.partition; ClubLife's clubber dancers wear the other). Every clubber's body
-- carries npc.clubber, which b1's ClubDance weights the moves by.
-- Walking: NpcWalk.walkTo, AgentRadius on the aisles and AgentRadiusUmbra for walks into or out of a narrow venue (U10),
-- with the walking manners (Kit.Npc.Manners) but for the exact moves: boarding the car, and the walk to a bench seat's
-- open end before its slide. A party walks together, in formation (NpcWalk.party, setWants' together): from the lift to
-- the host's bow, to its table, from the table to the lift hall's waiting spots and on to its car's door.
-- A walk into or out of a venue behind swing doors (Kit.Npc.Doors) holds them open with their HoldOpen attribute while
-- it lasts. A walk gives up only when truly stuck (NpcWalk: no path for StuckTime, tried again after
-- HouseRules.retryWait's gaps, BlockedTime doubled each try; or no progress for StuckTime; one that found no path from
-- a pocket narrower than the path agent steps out of it once first, and a walker already at its goal has arrived
-- without a plan); one to a standing place (the host desk, a pit spot, a post, a lobby spot) that gave up is reset
-- onto its goal once, the reason warned with the walk's purpose and plan x and y, so
-- nobody is left stuck, and a walker making progress is never reset; the step into a lift is never reset, and stops
-- when the doors stop waiting. A dancer walks back to its spot at most once every BlockedTime (HouseRules.walkBack).
-- A guest is removed at a lift (or after LiftTries calls with no lift), or once its body is lost: a reset onto its
-- place did not take, a dancer's walk back gave up again under StuckTime after a reset, or its body is off every floor
-- (further than FloorBand from each: fallen out of the house). A party leaves from the floor of its first guest on a
-- floor, else its venue's. An arriving guest whose car spot has no floor under it (the car did not come) never enters.
--
-- Staff (Kit.Npc.Staff): posts from Plan (HouseRules.post; place moves one off furniture along its side, to room for
-- the path agent where it can, never onto another's or a pickup). Servers walk the service queue (Staff): to the pickup (the
-- kitchen pass upstairs, the service lift downstairs) for a Serve, to the table, acting there (Tablet for an order, a
-- bill or a visit; CarryTray from the pickup), and back to their station. The host greets parties in turn and players
-- stepping out of the main lift core: a bow and the line on every client. The rest are anchored at their posts facing
-- their work, looping it (Kit.Npc.Work). The terrace cart's bartender works the cart's bar lane (Bar:Cart), making at
-- the cart and carrying each order to the seat it came from (the cart's stools, the loungers, the hall lounge: the
-- cart's tablet places' seats, Kit.Cart); its errand (Kit.Npc.Errands.CartDrinks, a walk not tied to an order) is off, since the
-- lane's carries are the real ones. A player sitting at a free table gets a server's visit once per sitting.
--
-- The crowd level (phase 5q): ReplicatedStorage.<Kit.Npc.Crowd.folder>.<Crowd.name>'s Level attribute (made with
-- the default when missing; servers write it) scales the customer ceiling by Kit.Npc.CrowdScale (Population), read at
-- start and on each change; the seat reserve holds at every level. A rise brings arrivals at the usual gap; a drop
-- only stops them until the house has thinned to the new ceiling (Population.settle keeps the leavers' ceiling at the
-- old level till then), so nobody is sent home or removed for it.
-- The club event (phase 5q): while ServerStorage.<Kit.Npc.Event.folder>'s Event attribute is true, EventDancers
-- event-only dancers for the pit and VipEventDancers for the VIP floor (the dance inlay's tile centres, the spots
-- ClubLife's VIP dancers share: Plan's CLUB_VIP_DANCE_SPOTS) arrive as ECLIPSE parties (Population.eventArrival,
-- EventGap apart), by lift and through the club's flush door and vestibule as its customers do, in EventLooks' looks
-- (ServerScriptService.DalbitClub.EventLooks); they stay dancing, outside the customer ceiling and the leavers, till
-- Event turns false, then leave as any club party does (regroup inside the club's door, the lobby, a lift down) and
-- are removed out of sight. The folder's EventDancers attribute carries the count of them alive (written each pass).
-- While Event is true no club guest sits: a seated one stands and dances, and each dance stint is held till the event
-- ends, then runs on part-way through a new one.
--
-- The celebrity visits (phase 6b2, decisions 48-52, 69, 72): ServerScriptService.DalbitCeleb.Celeb (found on first
-- use; none where it is absent) keeps the visits and their rules; this script brings each waiting visit in as a party
-- (Population.starArrival, as soon as its first venue can seat it: a star at a lower private room or a terrace grill,
-- Seating.choose's zones and the visit's seating opts; never a table kept for players) and gives the runtime a handle
-- on it. A whole UNBROKEN may take a private room's two tables together (Seating.choose's pairs over each table's room,
-- Kit.Npc.PrivateRooms and HouseRules.roomAt at the scan; SeatGroups.join makes them one group) or one table of at
-- least PartyMax. Its people are fixed (the visit's members, with their looks): it counts all of them toward the
-- ceiling but is never a leaver (keep), and while it waits its size counts as the house's excess, so the party
-- furthest into its stay pays and goes. Its first `seated` members sit, as many as the table has seats; its bodyguards
-- follow the leader (the first star, or VIP) on their diamond points while it walks (a Follow want, re-aimed each Tick
-- from Celeb.follow), then stand at the table's posts facing out (Celeb.stands) with the members that have no seat,
-- and step playfully into a nearing player's way and back (Celeb.sidestep); the stars wave at the host desk. The
-- handle plays a gesture over one star or all (a prompt's wave or signing, a toast), holds a star's photo pose, and
-- names its table by builder2's GrillKey where there is one. For the chef's kitchen visit (decision 74) and the guest
-- set it walks a star away from its party, from any floor (its bodyguards following and holding where told; a Claims
-- key held for the party where given), reports the walk, and brings it back to its party (HouseRules.rejoin: its
-- seat, its club dancing, or its party's own newer walk) with the guards that followed it (Visit.away, Visit.arrived,
-- Visit.back). Its ECLIPSE leg always lands while the club has room anywhere (Visit.clubSeek, HouseRules.clubRoom):
-- its dancers on the VIP floor's free tiles, its bodyguards and the dancers left on the ledge's standing places beside
-- them (Kit.Celeb.ClubStands), whoever is left in the pit; with too few even there it moves on, warned. For HEXA's
-- guest set (6b2 interfaces 15) the runtime walks the star from that leg to the club's hand-over point and lends its body to the
-- club there (Visit.lend: no wants started, no idle, the party's stay held) till the club gives it back. A visit sent home (the STAFF row) leaves as an early party does. Its fans and its
-- photographer come up the main lift a visit's lobbyDelay after it leaves its lift (Celeb.leftLift, Celeb.fansDue) as
-- their own party, outside the ceiling and the leavers as the event's dancers are: the fans on the main lift lobby's
-- gathering spots (claimed, as a leaving party's), the photographer at its post beside the host desk
-- (Kit.Celeb.PhotoPost), each with its role's excitement (Kit.Celeb.Work), and they leave when the visit does.
--
-- The food (phase 6b1): the kitchen's tickets (Kitchen, on the same service queue; FoodBus.kitchen) go in as a party
-- enters Wait (Kitchen.partyOrder; raw meat only at a grill) and as a player orders (FoodBus.order); each pass
-- Kitchen.update's trays fire FoodBus.Delivered and an order's last sends its party Served. The cooks and the pass are
-- Staff workers on Kit.Food.Kitchen.Zone (with the runners), animated by what they act on, their Work loop the idle
-- fill; a Lift job walks to the service lift on 151 (ServerScriptService.DalbitLifts.ServiceLift when it exists); the
-- tray's Carry is posted as it boards the car (Kitchen.boarded), so a lower server walks to the pickup on 150 during the
-- ride, waits there (Staff's AtPickup) and asks the tray off when the car opens. A ride-along floor's tray (Kitchen.ride:
-- the Sky Garden's) is loaded by a main-floor server (its Lift is in Kit.Food.Kitchen.RideZone) who then rides with it
-- (Staff's Riding; LifeWalkers.ride, the one riding step: a rider ticket on the service car, Lifts.depart with the service
-- bank, the tray loaded during its boarding hold; with no car, set onto the floor's landing), carries it from the
-- landing to the table and comes home the same way (its Returning while away: walk to the landing, ride to its post's
-- floor, walk to its post). A player's CHECK at a table on that floor no server there covers (FoodBus.bill) is a
-- Bill in RideZone with the floor to ride to: its taker walks to the landing, rides up with no tray, walks to the
-- table and comes home the same way. On a floor with a route (FoodBus.setRoute) the walks to a table and back to the
-- landing follow it. A seat in no seat group (the jeongja's cushions) orders and asks for the check as a one-seat
-- table, its area its place. An order from a place with a bar (FoodBus.order's place, FoodBus.placeOf for a party)
-- sends its drinks to that bar's lane (Kitchen.lane) while a bartender's roster zones cover it: the bartender makes
-- them at its post and walks them to the seat, its Work loop the idle fill; the cart's post and pickup come from Plan
-- (CART_BAR_POST, CART_BAR_PICKUP) where it has them, and with none the cart's lane has no bartender, so its drinks go
-- the kitchen's way. A party at a grill grills through FoodBus.npcGrill, a server acting at one sometimes helps
-- (FoodBus.help), and a guest eats only with food on its table. StaffBus.clockIn and clockOut park and return an NPC
-- for a clocked-in player.
-- Counts: ServerStorage.<Kit.Npc.StatsFolder> carries NpcWalk.stats as attributes, written every StatsTick seconds.
-- Its attribute Kit.Npc.Waiting.Trace, when a Play run sets it true, has Life print each leaving party's waiting spots
-- (plan x and y, door) as it gathers and where a halted Board walk stopped.
--
-- Walla: each walla zone's Building.Sound.Sound_<zone> gets WallaLevel (0..1) from its seat zones' seated count (5d's
-- beds read it); a missing model is skipped. Every NPC here carries the CollectionService tag Kit.Npc.Tag.
-- Mirror of studio/npc/Life.server.luau in the project folder.
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps)
local S = require(DalbitNpcs.LifeState)
local N = require(DalbitNpcs.LifeNames)
local LifeGeo = require(DalbitNpcs.LifeGeo)
local LifeSetup = require(DalbitNpcs.LifeSetup)
local LifeLinks = require(DalbitNpcs.LifeLinks)
local Kit, Machine, Service, Seating, Population, Staff, Claims, SeatGroups, NpcBody, NpcWalk =
	D.Kit, D.Machine, D.Service, D.Seating, D.Population, D.Staff, D.Claims, D.SeatGroups, D.NpcBody, D.NpcWalk
local HouseLooks, ClubSpots, HouseRules, Lifts, Kitchen, FoodBus, StaffBus =
	D.HouseLooks, D.ClubSpots, D.HouseRules, D.Lifts, D.Kitchen, D.FoodBus, D.StaffBus
-- the food loop's helpers (phase 6b1), one table: Life's main chunk stays inside Luau's 200 locals
local Food = {}
Food.FOOD = Kit.Food.Kitchen

local C = Kit.Npc
local CLUB_EVENT = C.Event
local Want, What, State, Event = N.Want, N.What, N.State, N.Event
local MAIN, LOWER = Kit.Lifts.MAIN, Kit.Lifts.LOWER

local hold, facing = NpcBody.hold, NpcBody.facing
local animate, setAction = NpcBody.animate, NpcBody.setAction

local planOf, flat, within, find = LifeGeo.planOf, LifeGeo.flat, LifeGeo.within, LifeGeo.find
local SNAP_ABOVE, snap = LifeGeo.SNAP_ABOVE, LifeGeo.snap
local clubberStay, celeb = LifeLinks.clubberStay, LifeLinks.celeb

-- the client values and folders, the modules' values, the books, the Building, the crowd level and the club event
LifeSetup.init()

local CELEB = Kit.Celeb
local Visit = require(DalbitNpcs.LifeCelebParty)
local LifeWalkers = require(DalbitNpcs.LifeWalkers)
local walkerLoop, animateOnly, guestThread = LifeWalkers.walkerLoop, LifeWalkers.animateOnly, LifeWalkers.guestThread
local LifeParties = require(DalbitNpcs.LifeParties)
local finishArrival, handOver, despawn, newParty =
	LifeParties.finishArrival, LifeParties.handOver, LifeParties.despawn, LifeParties.newParty
local removeParty, setWants, verdict, prune =
	LifeParties.removeParty, LifeParties.setWants, LifeParties.verdict, LifeParties.prune
local standing, lobbyPoints, floorOf = LifeParties.standing, LifeParties.lobbyPoints, LifeParties.floorOf

script.Destroying:Connect(function()
	S.alive = false
	for _, connection in S.connections do
		connection:Disconnect()
	end
	for door in S.held do
		pcall(door.SetAttribute, door, N.Attr.HoldOpen, nil)
	end
	for _, p in S.parties do
		Claims.releaseAll(p)
		for _, m in p.members do
			Claims.releaseAll(m)
		end
		finishArrival(p)
		if p.depart then
			pcall(p.depart.release)
		end
		-- a visit's party is gone with the house: the runtime frees its place under Overlap
		if p.visit and S.celebModule then
			pcall(S.celebModule.gone, p.visit)
		end
	end
	S.house:Destroy()
	S.config:Destroy()
	S.stats:Destroy()
	S.clubState:SetAttribute(CLUB_EVENT.count, 0)
end)

-- ---------------------------------------------------------------- the Building's tables, places, bodies
local LifeBuilding = require(DalbitNpcs.LifeBuilding)
local LifePlaces = require(DalbitNpcs.LifePlaces)
local LifeBodies = require(DalbitNpcs.LifeBodies)
local isClub, scan = LifeBuilding.isClub, LifeBuilding.scan
local spots, PIT, VIP, spotSet, djAt =
	LifePlaces.spots, LifePlaces.PIT, LifePlaces.VIP, LifePlaces.spotSet, LifePlaces.djAt
local regroupAt, regroupDir = LifePlaces.regroupAt, LifePlaces.regroupDir
local assignedCar, leaveDir, CLUB_FLOOR = LifePlaces.assignedCar, LifePlaces.leaveDir, LifePlaces.CLUB_FLOOR
local greetAt, greetDir, POSTS, PICKUPS, place =
	LifePlaces.greetAt, LifePlaces.greetDir, LifePlaces.POSTS, LifePlaces.PICKUPS, LifePlaces.place
local makeBody, overlay, wholeTrack = LifeBodies.makeBody, LifeBodies.overlay, LifeBodies.wholeTrack

-- the host's post and a visit photographer's, found on the floor
LifePlaces.init()

local LifeWalk = require(DalbitNpcs.LifeWalk)
local go, setOnto = LifeWalk.go, LifeWalk.setOnto
local face = LifeWalk.face

local LifeClub = require(DalbitNpcs.LifeClub)
local freeSpots, takeSpot = LifeClub.freeSpots, LifeClub.takeSpot

-- ---------------------------------------------------------------- walkers
-- ---------------------------------------------------------------- guests and parties


-- a seated party's order (Kitchen.partyOrder), keyed by its grill (FoodBus.keyOf), its tablet's place
-- (FoodBus.placeOf) or its table; no raw meat where there is no grill (decision 30), a drink each instead when that
-- leaves nothing; at a place with a bar its drinks are the bar's (Food.barPlace). Nil when it is not seated in an area
function Food.foodSpec(p)
	local g = p.group
	if not g or not p.area then
		return nil
	end
	p.grillKey = FoodBus.keyOf and FoodBus.keyOf(g.seats[1]) or nil
	local placeKey, place = nil, nil
	if FoodBus.placeOf then
		placeKey, place = FoodBus.placeOf(g.seats[1])
	end
	local items = Kitchen.partyOrder(Food.FOOD, p.size, S.rng)
	if not p.grillKey then
		items.MeatSet = nil
		if next(items) == nil then
			items.Drink = math.ceil(Food.FOOD.PartyOrder.Drink.perGuest * p.size)
		end
	end
	return {
		owner = p,
		key = p.grillKey or placeKey or g.key,
		zone = p.area,
		floor = LifePlaces.foodFloor(g),
		items = items,
		place = Food.barPlace(place),
	}
end

-- a seated party's order to the kitchen
Food.orderFood = function(p, now)
	local spec = Food.foodSpec(p)
	if spec then
		Kitchen.order(S.kitchen, spec, now)
	end
end

-- ---------------------------------------------------------------- a celebrity visit's party

-- the lift up: build the guests, call a lift when they are ready, open it and set them on its spots; a call that times
-- out leaves the party with nobody in the house, so it fails unseen
local function arrive(p)
	for _, m in p.members do
		task.spawn(guestThread, m)
	end
	while S.alive and S.partySet[p] do
		local waiting = false
		for _, m in p.members do
			if not m.built and not m.failed then
				waiting = true
			end
		end
		if not waiting then
			break
		end
		task.wait(C.Tick)
	end
	if not S.alive or not S.partySet[p] then
		return
	end
	local ready = {}
	for _, m in p.members do
		if m.built then
			table.insert(ready, m)
		end
	end
	local ticket = nil
	if #ready > 0 then
		local ok, res = pcall(Lifts.arrive, C.Venues[p.itinerary[1]].arrive, #ready, C.LiftWait, C.StreetFloor)
		if ok and res then
			ticket = res
			p.arrival = ticket
			-- the car at the floor with its doors shut (ticket.ready); a Lifts without it opens first, as before
			if ticket.ready then
				pcall(ticket.ready)
			else
				pcall(ticket.open)
			end
		elseif not ok then
			warn("Life: party " .. p.id .. " could not call a lift: " .. tostring(res))
		end
	end
	if not S.alive or not S.partySet[p] then
		-- removed (or the script stopped) while its lift came, before it held the ticket: the ticket goes back here
		finishArrival(p)
		return
	end
	if ticket and #ticket.spots > 0 then
		for k, m in ready do
			-- up to n spots: a guest past the last shares one, round again. A spot with no floor under it (the car is
			-- not there: its doors did not open at the floor within LiftWait) fails its guest, who never enters
			local spot = ticket.spots[(k - 1) % #ticket.spots + 1]
			local feet = NpcWalk.floorUnder(spot.Position, SNAP_ABOVE, S.cfg)
			if feet then
				m.enterAt = CFrame.new(feet) * spot.Rotation
			else
				m.failed = "no floor under its lift spot"
			end
		end
	else
		for _, m in ready do
			m.failed = if ticket then "its lift had no spots" else "no lift came"
		end
	end
	if ticket and ticket.ready then
		-- the doors open once every guest has entered (or failed), so nobody appears in an open car; Lifts opens the
		-- car anyway at its own cap, and ArriveEntryWait bounds the wait here
		local deadline = os.clock() + C.ArriveEntryWait
		local waiting = true
		while waiting and S.alive and os.clock() < deadline do
			waiting = false
			for _, m in ready do
				if not (m.entered or m.failed or m.dead) then
					waiting = true
				end
			end
			if waiting then
				task.wait(C.Tick)
			end
		end
		pcall(ticket.open)
	end
	p.entered = true
end

-- arrive in a pcall: if it errors, every guest not yet in the house fails and the party goes on with the rest
local function arriveThread(p)
	local ok, err = pcall(arrive, p)
	if not ok then
		warn("Life: party " .. p.id .. "'s arrival: " .. tostring(err))
		for _, m in p.members do
			if not m.entered then
				m.failed = "its arrival failed"
			end
		end
		p.entered = true
	end
end

local function arriveStep(p, now)
	-- not out of the lift by ArriveLimit (Arrive is the party's first state, so since is its start): failed and removed
	if now - p.since >= C.ArriveLimit then
		warn("Life: party " .. p.id .. " never came out of the lift; removed")
		Machine.handle(p, Event.Failed, now, C, S.rng)
		return
	end
	if not p.entered then
		return
	end
	if #p.members == 0 then
		LifeParties.loss(p, "nobody came out of the lift")
		Machine.handle(p, Event.Failed, now, C, S.rng)
		return
	end
	-- out of the lift only once every guest is in the house (each enters or fails)
	for _, m in p.members do
		if not m.entered then
			return
		end
	end
	-- a visit's fans come up its lobbyDelay after this (Celeb.leftLift)
	local cm = p.visit and celeb()
	if cm then
		cm.leftLift(p.visit, now)
	end
	if p.lobby then
		-- the fans skip the host: straight to their places (Seek, Visit.lobbyStep)
		Machine.handle(p, Event.Arrived, now, C, S.rng)
		Machine.handle(p, Event.Greeted, now, C, S.rng)
		return
	end
	if not C.Venues[Machine.venue(p)].host then
		Machine.handle(p, Event.Arrived, now, C, S.rng)
		return
	end
	if not p.greetWalk then
		p.greetWalk = true
		local pts = standing(greetAt, greetDir, #p.members, POSTS.HostDesk.floor)
		setWants(
			p,
			Visit.withGuards(p, function(_, k)
				return {
					kind = Want.Walk,
					points = { pts[k] },
					reach = C.SpotReach,
					reset = true,
					face = S.hostPost.at,
					what = What.Greet,
				}
			end),
			true
		)
		return
	end
	local v = verdict(p, now, C.RegroupWait)
	if v then
		Machine.handle(p, v, now, C, S.rng)
	end
end

-- a club party gathers inside the club's door before it goes on; true while it is still gathering
local function regroupStep(p, now)
	if not p.regroup then
		return false
	end
	if not p.regrouping then
		p.regrouping = true
		local pts = standing(regroupAt, regroupDir, #p.members, CLUB_FLOOR)
		local venue = p.clubVenue
		setWants(p, function(_, k)
			return {
				kind = Want.Walk,
				points = { pts[k] },
				reach = C.SpotReach,
				reset = true,
				to = venue,
				what = What.Regroup,
			}
		end)
		return true
	end
	if verdict(p, now, C.RegroupWait) then
		p.regroup, p.regrouping = false, false
		Claims.releaseAll(p)
		return false
	end
	return true
end

local function seek(p, view, now)
	if regroupStep(p, now) then
		return
	end
	Claims.releaseAll(p)
	p.group, p.area = nil, nil
	local venue = Machine.venue(p)
	if isClub(venue) and p.visit then
		Visit.clubSeek(p, venue, now)
		return
	end
	if isClub(venue) then
		local set = spotSet(p)
		local free = freeSpots(set)
		if #free < #p.members then
			Machine.handle(p, Event.NoSeats, now, C, S.rng)
			return
		end
		setWants(p, function(m)
			local i = takeSpot(free, m.clubber and set == PIT)
			Claims.claim(set.key(i), p)
			m.spot = i
			return {
				kind = Want.Walk,
				points = { set.spots[i] },
				reach = C.SpotReach,
				reset = true,
				to = venue,
				face = djAt,
				what = What.Spot,
			}
		end)
		Machine.handle(p, Event.Found, now, C, S.rng)
		return
	end
	local g = Seating.choose(view, venue, p.seated or p.size, C, S.rng, p.zones, p.visit and p.visit.seating)
	if not g then
		LifeParties.loss(p, "no table in " .. tostring(venue) .. " for " .. tostring(p.seated or p.size))
		Machine.handle(p, Event.NoSeats, now, C, S.rng)
		return
	end
	-- the whole table is the party's (a room's two, for a whole celebrity group: one group joined from both); the
	-- view sees it taken for the rest of this pass
	local group
	if g.pair then
		for _, t in g.pair do
			t.npc, t.free = true, 0
		end
		group = SeatGroups.join(g.pair[1].group, g.pair[2].group)
	else
		g.npc, g.free = true, 0
		group = g.group
	end
	for _, s in group.seats do
		Claims.claim(s, p)
	end
	p.group = group
	local _, y = planOf(group.centre)
	p.area = HouseRules.area(group.zone, y, C)
	local seats = SeatGroups.seats(group)
	-- together to the table; a bench seat taken from the bench's open end (SeatGroups.bench, then the slide) is an
	-- exact move, without manners or the formation
	local function seatWant(m, seat)
		m.seatTarget, m.forcedSeat = seat, nil
		local bench = SeatGroups.bench(seat, S.cfg, NpcWalk.approaches)
		return { kind = Want.Seat, seat = seat, to = venue, manners = if bench then false else nil }
	end
	if not p.visit then
		setWants(p, function(m, k)
			return seatWant(m, seats[k])
		end, true)
		Machine.handle(p, Event.Found, now, C, S.rng)
		return
	end
	-- a visit: its first seated members who are no bodyguards sit, the rest stand at the table's posts (the bodyguards
	-- following the leader there first)
	local stands = Visit.standsAt(p, group, venue)
	local sat = 0
	local function standWant(m)
		return stands[m.index] or { kind = Want.Stand, stand = true }
	end
	setWants(p, Visit.withGuards(p, function(m)
		if not m.guard and sat < math.min(p.seated, #seats) then
			sat += 1
			return seatWant(m, seats[sat])
		end
		m.seatTarget = nil
		return standWant(m)
	end, standWant), true)
	Machine.handle(p, Event.Found, now, C, S.rng)
end

local function toSeatsStep(p, now)
	-- the table taken on the way (a player sat on one of its seats, or a player hold or booking claimed one): the party
	-- picks again (Seek, no try spent; NoSeats there moves it on), never failing or being set onto a taken seat
	if p.group then
		local mine, seats = {}, {}
		for _, m in p.members do
			if m.npc then
				mine[m.npc.humanoid] = true
			end
		end
		for _, s in p.group.seats do
			table.insert(seats, { occupant = s.Occupant, owner = Claims.owner(s) })
		end
		if Seating.taken(seats, p, function(h)
			return mine[h] == true
		end) then
			Machine.handle(p, Event.Taken, now, C, S.rng)
			return
		end
	end
	local v = verdict(p, now, C.RegroupWait)
	if not v then
		return
	end
	if v == Event.Failed then
		LifeParties.loss(p, "nobody got to its places in " .. tostring(Machine.venue(p)))
	end
	if v == Event.Arrived then
		-- a guest who could not get to its seat is set onto it, so the party sits together
		for _, m in p.members do
			local w = m.want
			if w and w.epoch == p.epoch and w.done and not w.ok and w.kind == Want.Seat then
				m.forcedSeat = w.seat
				m.want = { kind = Want.Seat, seat = w.seat, force = true, to = w.to }
			end
		end
	end
	Machine.handle(p, v, now, C, S.rng)
end

-- a guest of a seated party who is not in its seat once its walk is over (a straggler whose walk ended badly after the
-- party sat down) is set onto it, once per seat; a star away from its table (Visit.away) is left where it went
local function seatStragglers(p)
	if not (p.group and Machine.seated(p)) then
		return
	end
	for _, m in p.members do
		local w, seat = m.want, m.seatTarget
		if seat and m.entered and m.forcedSeat ~= seat and w and w.done and not w.away and not m.npc.humanoid.SeatPart
		then
			m.forcedSeat = seat
			m.want = { kind = Want.Seat, seat = seat, force = true, to = Machine.venue(p) }
		end
	end
end

-- the party (or what is left of it) gathers on lobby spots claimed for it, each guest walking there under the stuck rule
local function gather(p)
	p.waitCar = assignedCar(p.leaveFloor, leaveDir(p.leaveFloor))
	local pts = lobbyPoints(p, #p.members)
	setWants(p, function(_, k)
		return {
			kind = Want.Walk,
			points = { pts[k].at },
			reach = C.SpotReach,
			reset = true,
			face = pts[k].face,
			what = What.Gather,
		}
	end, true)
end

-- call a lift on the party's floor (Lifts.depart yields until its doors are open); then the step in: guest k walks to
-- the ticket's spot k (never set onto it; the walk halts once the doors stop waiting), a guest past the last spot
-- stands. A car with no room for anyone is let go, and the party calls again once it has gone
local function callLift(p)
	local ok, ticket = pcall(Lifts.depart, p.leaveFloor, #p.members, C.LiftWait, C.StreetFloor)
	p.calling = false
	if not ok then
		warn("Life: party " .. p.id .. " could not call a lift: " .. tostring(ticket))
		ticket = nil
	end
	if not S.partySet[p] then
		if ticket then
			pcall(ticket.release)
		end
		return
	end
	p.liftCalls = (p.liftCalls or 0) + 1
	if not ticket then
		return
	end
	if #ticket.spots == 0 then
		ticket.release()
		p.missed, p.missedAt = ticket, os.clock()
		return
	end
	-- out of the lobby to the lift: its lobby spots are free for the next party
	Claims.releaseAll(p)
	p.depart = ticket
	setWants(p, function(_, k)
		local spot = ticket.spots[k]
		if not spot then
			return { kind = Want.Stand }
		end
		return {
			kind = Want.Walk,
			points = { snap(spot.Position) },
			reach = C.SpotReach,
			halt = true,
			manners = false,
			face = spot.Position + spot.LookVector,
			what = What.Board,
		}
	end)
end

-- guests handed to the street still in their car once it no longer stands open at the street (its doors held
-- Kit.Lifts.ExitHold at most, or less on a rider's request: the ticket's exiting): each is set once onto a landing
-- point in front of its doors (the ticket's exits), warned, so none rides on with the car, a player's ride included
local function setOut(handed, ticket)
	local deadline = os.clock() + C.LiftWait
	while S.alive and ticket.exiting() and os.clock() < deadline do
		task.wait(C.Tick)
	end
	local exits = ticket.exits
	if not S.alive or #exits == 0 then
		return
	end
	for k, h in handed do
		local npc = h.npc
		if npc.model.Parent and ticket.aboard(npc.root.Position) then
			local spot = exits[(k - 1) % #exits + 1]
			local feet = NpcWalk.floorUnder(spot.Position, SNAP_ABOVE, S.cfg) or spot.Position
			warn("Life: " .. tostring(h.name) .. " set out of the lift at the street: still in the car as its doors closed")
			NpcWalk.setOnto(npc, feet, spot.Rotation)
		end
	end
end

-- guests riding down: the ticket's close shuts the doors on them; at the street (the ticket's landed, with the street
-- there to take them) they are handed to it, and any still in the car once its doors stop waiting on the step out are
-- set out (setOut); else they are removed in the car. Any of the party's stragglers (p.members) found in the shut car
-- after all rides with them
local function ride(p, leaving, ticket)
	local guests = if ticket.landed then LifeLinks.streetGuests() else nil
	task.spawn(function()
		local ok, err = pcall(ticket.close)
		if not ok then
			warn("Life: party " .. p.id .. "'s lift would not close: " .. tostring(err))
		end
		if S.partySet[p] and ticket.gone() then
			for i = #p.members, 1, -1 do
				local m = p.members[i]
				if m.npc and m.npc.model.Parent and ticket.aboard(m.npc.root.Position) then
					table.remove(p.members, i)
					m.want = { kind = Want.Stand }
					table.insert(leaving, m)
				end
			end
		end
		if guests ~= nil and guests.room(#leaving) then
			local landedOk, landed = pcall(ticket.landed, C.LiftWait)
			local handed = {}
			if landedOk and landed then
				for _, m in leaving do
					local npc = m.npc
					if handOver(m, guests) then
						table.insert(handed, { name = m.name, npc = npc })
					end
				end
			end
			for _, m in leaving do
				despawn(m)
			end
			if #handed == 0 then
				-- nobody steps out: the doors need not wait (with guests out, Lifts holds them till no NPC is in the cab)
				pcall(ticket.out)
			else
				local setOk, setErr = pcall(setOut, handed, ticket)
				if not setOk then
					warn("Life: party " .. p.id .. "'s step out at the street: " .. tostring(setErr))
				end
			end
			return
		end
		for _, m in leaving do
			despawn(m)
		end
	end)
end

-- The doors stop waiting (the ticket's hold is over, or every step is): whoever is aboard rides; a guest still
-- stepping there stops where it stands. The rest are stragglers: they stand back on the lobby's spots and take the
-- next car once this one has gone. An NPC never holds the doors past the hold: a guest still holding them
-- (the ticket's inDoor, Lifts' door-line test) is set once, warned (HouseRules.unblock), onto its spot in the car when
-- aboard, else onto its lobby point; no other guest is set onto a spot in a car, so nobody lands in a closing one
local function board(p, ticket, now)
	local toLobby = {}
	for k, m in p.members do
		local npc = m.npc
		if npc and npc.model.Parent then
			local fix = HouseRules.unblock(ticket.inDoor(npc.root), ticket.aboard(npc.root.Position))
			local spot = ticket.spots[k]
			if fix == N.Unblock.Cab and spot then
				warn("Life: " .. tostring(m.name) .. " set onto its lift spot: in the doorway as the doors stopped waiting")
				NpcWalk.setOnto(npc, snap(spot.Position), spot.Rotation)
			elseif fix then
				toLobby[m] = true
			end
		end
	end
	local aboard, left = {}, {}
	for _, m in p.members do
		if m.npc and m.npc.model.Parent and ticket.aboard(m.npc.root.Position) then
			m.want = { kind = Want.Stand }
			table.insert(aboard, m)
		else
			table.insert(left, m)
		end
	end
	-- the party is its stragglers from here (ride's check for any in the shut car sees only them)
	p.depart, p.members = nil, left
	if #aboard > 0 then
		ride(p, aboard, ticket)
	else
		ticket.release()
	end
	if #left == 0 then
		p.boarding = true
		Machine.handle(p, Event.Arrived, now, C, S.rng)
		return
	end
	p.missed, p.missedAt = ticket, now
	gather(p)
	for _, m in left do
		local w = m.want
		if toLobby[m] and m.npc and w.points then
			setOnto(m, w.points[1], nil, "in the lift's doorway as its doors stopped waiting", w.what)
		end
	end
end

-- The walk out (brief 14 §5 item 6): the party gathers in its floor's lift lobby, each guest walking under the stuck
-- rule (reset onto its place only when stuck); only once everyone is there does it call a lift. The lift come, each
-- guest with a spot steps in; the doors wait on the step while the ticket holds them (BoardHold at most, or till a
-- rider's request), then close with whoever is aboard (board). Stragglers let that car go before they call the next
-- (LiftWait at most), LiftTries calls in all
local function leaveStep(p, now)
	if not p.entered or regroupStep(p, now) then
		return
	end
	if #p.members == 0 and not p.calling and not p.depart then
		-- nobody left to take: no lift needed
		Machine.handle(p, Event.Arrived, now, C, S.rng)
		return
	end
	if not p.depart then
		if p.calling then
			-- its call's car assigned (or another): over to that car's door
			local car = assignedCar(p.leaveFloor, leaveDir(p.leaveFloor))
			if car and car ~= p.waitCar then
				Claims.releaseAll(p)
				gather(p)
			end
			return
		end
		if not p.leaveFloor then
			Claims.releaseAll(p)
			p.group, p.area = nil, nil
			p.leaveFloor = floorOf(p)
			gather(p)
			return
		end
		if not verdict(p, now, math.huge) then
			return -- still gathering in the lobby
		end
		if p.missed and not p.missed.gone() and now - p.missedAt < C.LiftWait then
			return -- letting the car it missed go
		end
		p.missed = nil
		if (p.liftCalls or 0) >= C.LiftTries then
			-- no lift took it: the last resort, out of the house where it stands
			warn("Life: no lift took party " .. p.id .. "; removed where it stood")
			Machine.handle(p, Event.Failed, now, C, S.rng)
			return
		end
		p.calling = true
		task.spawn(callLift, p)
		return
	end
	-- the step in: the doors wait while the ticket holds them and a guest is still stepping
	if p.depart.holding() and not verdict(p, now, math.huge) then
		return
	end
	board(p, p.depart, now)
end

-- what changes with the party's state: the host's queue, the service queue, the club's guests, removal
local function changed(p, before, now)
	p.seen = p.state
	if before == State.Greet then
		Staff.leave(S.host.m, p)
	end
	Service.drop(S.q, p)
	local kind = Service.JOB[p.state]
	if kind and p.area then
		Service.post(S.q, kind, p, p.area, now)
	end
	-- the food: ordered on entering Wait; its tickets dropped once the party is past its meal, and what its guests
	-- hold put back as they leave
	if p.state == State.Wait and before ~= State.Wait then
		Food.orderFood(p, now)
	elseif (before == State.Wait or before == State.Stay) and p.state ~= State.Wait and p.state ~= State.Stay then
		Kitchen.drop(S.kitchen, p)
	end
	if p.state == State.Leave then
		for _, m in p.members do
			LifeLinks.eatDrop(m)
		end
	end
	if before == State.Stay and p.clubVenue then
		p.regroup, p.regrouping = true, false
	end
	if p.state == State.Greet and p.visit then
		Visit.gesture(p, CELEB.ArriveAnim)
	end
	if p.state == State.Stay and isClub(Machine.venue(p)) then
		local venue = Machine.venue(p)
		p.clubVenue = venue
		clubberStay(p, now)
		-- a visit's bodyguards stand on their places (Visit.clubSeek) while the rest dance
		setWants(p, function(m)
			return if m.guard then { kind = Want.Stand, stand = true } else { kind = Want.Club }
		end)
	elseif p.state ~= State.Stay and not p.regroup then
		p.clubVenue = nil
	end
	if p.state == State.Gone then
		removeParty(p, p.boarding)
	end
end

-- whether any of the party's guests still stands in its arrival's car (the ticket's aboard)
local function inArrivalCar(p)
	local ticket = p.arrival
	for _, m in p.members do
		local npc = m.npc
		if npc and npc.model.Parent and not m.lost and ticket.aboard(npc.root.Position) then
			return true
		end
	end
	return false
end

local function stepParty(p, view, now)
	prune(p)
	-- the party has moved on from the lift and none of its guests is still in the car: its doors may close (the
	-- ticket's OpenHold lets the car go regardless)
	if p.arrival and p.state ~= State.Arrive and not inArrivalCar(p) then
		finishArrival(p)
	end
	-- a state changed outside this step (an early leave) is caught up first
	if p.state ~= (p.seen or State.Arrive) then
		changed(p, p.seen or State.Arrive, now)
	end
	if
		p.entered
		and #p.members == 0
		and p.state ~= State.Arrive
		and p.state ~= State.Leave
		and p.state ~= State.Gone
	then
		Machine.handle(p, Event.Leave, now, C, S.rng)
		if p.state ~= p.seen then
			changed(p, p.seen, now)
		end
	end
	local before = p.state
	if before == State.Arrive then
		arriveStep(p, now)
	elseif before == State.Greet then
		Staff.arrive(S.host.m, p, p)
		Machine.tick(p, now, C, S.rng)
	elseif before == State.Seek then
		if p.lobby then
			Visit.lobbyStep(p)
		else
			seek(p, view, now)
		end
	elseif before == State.ToSeats then
		toSeatsStep(p, now)
	elseif before == State.Leave then
		leaveStep(p, now)
	elseif
		before ~= State.Gone
		and not (p.event and before == State.Stay)
		and not (before == State.Stay and Visit.lent(p))
	then
		-- an event party stays till the event ends (the controller then sends it out); a celebrity party while the club
		-- has its star's body (the guest set) till it is back
		Machine.tick(p, now, C, S.rng)
	end
	if p.state ~= before then
		changed(p, before, now)
	end
	seatStragglers(p)
end

-- ---------------------------------------------------------------- warm start
-- the house fills at once, each party in its seats (or on its pit spots) part-way through its stay, without walking
local function warm(now)
	local view = SeatGroups.view(S.groups, Players:GetPlayers(), function(owner)
		return S.partySet[owner] == true
	end, C)
	local starts = {}
	-- at most the level's Cap parties fit (each holds a guest at least); a draw that can't be placed is another try
	for _ = 1, Population.customersMax(0, S.seatsTotal, C, S.crowdScale) do
		local customers = 0
		for _, p in S.parties do
			customers += p.size
		end
		local a = Population.arrival(S.pop, {
			players = #Players:GetPlayers(),
			customers = customers,
			seats = S.seatsTotal,
			canSeat = function(venue, size)
				if isClub(venue) then
					return #freeSpots() >= size
				end
				return Seating.choose(view, venue, size, C, S.rng) ~= nil
			end,
			scale = S.crowdScale,
		}, now, C, S.rng, true)
		if a then
			local p = newParty(a, now)
			local venue = a.itinerary[1]
			local placed = false
			if isClub(venue) then
				local free = freeSpots()
				if #free >= #p.members then
					for _, m in p.members do
						local i = takeSpot(free, m.clubber)
						Claims.claim(ClubSpots.key(i), p)
						m.spot, m.at = i, venue
						m.enterAt = facing(spots[i], djAt)
					end
					placed = true
				end
			else
				local g = Seating.choose(view, venue, p.size, C, S.rng)
				if g then
					g.npc, g.free = true, 0
					for _, s in g.group.seats do
						Claims.claim(s, p)
					end
					p.group = g.group
					local _, y = planOf(g.group.centre)
					p.area = HouseRules.area(g.group.zone, y, C)
					local seats = SeatGroups.seats(g.group)
					for k, m in p.members do
						local seat = seats[k]
						local at = SeatGroups.approaches(seat, S.cfg, NpcWalk.approaches)[1]
							or (seat.Position - Vector3.new(0, seat.Size.Y / 2, 0))
						m.enterAt = facing(at, seat.Position)
						m.at = venue
						m.seatTarget, m.forcedSeat = seat, seat
						m.want = { kind = Want.Seat, seat = seat, force = true, to = venue }
					end
					placed = true
				end
			end
			if placed then
				HouseRules.warm(p, now, C, S.rng)
				p.entered, p.seen = true, p.state
				if p.state == State.Wait then
					Food.orderFood(p, now)
				elseif p.state == State.Stay then
					p.warmServe = true -- its food is laid by kitchenStep once the food runtime is up (FoodBus.keyOf)
				end
				if isClub(venue) then
					p.clubVenue = venue
					clubberStay(p, now)
					setWants(p, function()
						return { kind = Want.Club }
					end)
				end
				for _, m in p.members do
					table.insert(starts, m)
				end
			else
				removeParty(p)
			end
		end
	end
	-- the guests' builds, spread out
	task.spawn(function()
		for _, m in starts do
			if not S.alive then
				return
			end
			task.spawn(guestThread, m)
			task.wait(C.SpawnGap)
		end
	end)
end

-- ---------------------------------------------------------------- staff
-- the seat group a job is at: its party's, a player's ticket's or the visited one's
Food.jobGroup = function(job)
	if type(job.party) == "table" then
		return job.party.group
	end
	return (job.ticket and S.ticketGroup[job.ticket]) or S.visitGroup[job.party]
end

-- a server's walk for its state's goal; every one halts (walkWant's halt) once a newer want replaces it, which happens
-- only when the server's state changes, so a server turning for a bill (Staff's preemption) leaves its walk at once
local function serverWant(s, goal)
	local postFloor = POSTS[s.entry.post].floor
	if goal == N.Goal.Pickup then
		return { kind = Want.Walk, points = { s.pickup }, reach = C.SpotReach, what = What.Pickup, halt = true }
	elseif goal == N.Goal.Ride then
		-- up from the kitchen's floor: with a ride-along tray (s.m.ride its ticket) from the lift, where it loaded, to the
		-- tray's floor; for a ride-along Bill (no ticket) by the landing, to the bill's floor (job.ride)
		local t = s.m.ride and Kitchen.get(S.kitchen, s.m.ride)
		local to = if s.m.ride then t and t.floor else s.m.job and s.m.job.ride
		return {
			kind = Want.Ride,
			from = MAIN,
			to = to or LifeGeo.floorAt(s.npc.root.Position),
			ticket = s.m.ride,
			landing = s.m.ride == nil,
		}
	elseif goal == N.Goal.Post and s.m.away and LifeGeo.floorAt(s.npc.root.Position) ~= postFloor then
		-- home from the floor it rode to
		return { kind = Want.Ride, from = LifeGeo.floorAt(s.npc.root.Position), to = postFloor, home = true }
	elseif goal == N.Goal.Post then
		return {
			kind = Want.Walk,
			points = { s.post.at },
			reach = C.SpotReach,
			reset = true,
			face = s.post.face,
			what = What.Post,
			halt = true,
		}
	elseif goal == N.Goal.Lift then
		return {
			kind = Want.Walk,
			points = { LifePlaces.liftLoad() },
			reach = C.SpotReach,
			what = What.Lift,
			halt = true,
		}
	end
	-- the table, the job's party's or the visited one: behind its seats (ServeGap past each back edge, where a body
	-- fits: NpcWalk.floorBy and clear), by turns with the seats' own approaches (a wall-backed booth or bench has no
	-- floor behind), each kind nearest first; those with room for the walk's path agent (a 2 * AgentRadius box clear, so
	-- the walk on from there finds a path) before those with room for a body alone. Every point is on the diners' own
	-- level: none more than StandStep below the highest of the seat's approaches (behind a raised platform's seats, the
	-- jeongja's maru, the floor below its railing is not a place to serve from)
	local job = s.m.job
	local group = job and Food.jobGroup(job)
	local behind, beside = {}, {}
	if group then
		for _, seat in group.seats do
			local back = flat(seat.CFrame.LookVector)
			if back.Magnitude > 1e-3 and seat.Parent then
				local near = NpcWalk.approaches(seat, S.cfg)
				local level = -math.huge
				for _, a in near do
					level = math.max(level, a.Y)
				end
				local function onLevel(p)
					return p.Y >= level - C.StandStep
				end
				local p = NpcWalk.floorBy(seat, -back.Unit * (seat.Size.Z / 2 + C.ServeGap), S.cfg)
				if p and onLevel(p) and NpcWalk.clear(p, S.cfg) then
					table.insert(behind, p)
				end
				for _, a in near do
					if onLevel(a) then
						table.insert(beside, a)
					end
				end
			end
		end
		local from = s.npc.root.Position
		local function nearer(a, b)
			return (a - from).Magnitude < (b - from).Magnitude
		end
		table.sort(behind, nearer)
		table.sort(beside, nearer)
	end
	local wide = 2 * (if group and C.NarrowVenues[group.venue] then S.narrowCfg else S.cfg).AgentRadius
	local function split(list)
		local roomy, tight = {}, {}
		for _, p in list do
			table.insert(if NpcWalk.clear(p, S.cfg, wide) then roomy else tight, p)
		end
		return roomy, tight
	end
	local behindRoomy, behindTight = split(behind)
	local besideRoomy, besideTight = split(beside)
	local points = HouseRules.interleave(behindRoomy, besideRoomy)
	for _, p in HouseRules.interleave(behindTight, besideTight) do
		table.insert(points, p)
	end
	-- on a floor with a route (FoodBus.setRoute) the walk follows it; off its post's floor (a rider) a walk that gives
	-- up is set onto its first point, so a ridden tray is always served
	local here = LifeGeo.floorAt(s.npc.root.Position)
	local path, hops = nil, nil
	if points[1] then
		path, hops = FoodBus.route(here, s.npc, s.npc.root.Position, points[1])
	end
	return {
		kind = Want.Walk,
		points = points,
		reach = C.SitReach,
		to = group and group.venue,
		face = group and group.centre,
		what = What.Table,
		halt = true,
		reset = here ~= postFloor or nil,
		path = path,
		hops = hops,
	}
end

-- the animation over a server's walk or stand: the tray from the pickup to the table, the tablet while acting
local function serverAnim(s)
	local job = s.m.job
	if s.kitchen or (s.bar and (s.m.state == N.Server.AtPost or Staff.acting(s.m) == N.Job.Plate)) then
		-- a cook and the pass: what they act on, the tray to the lift, else their Work loop as the idle fill; a
		-- bartender the same at its post (its Plate is the make); walking a drink out it animates as a server
		local acting, work = Staff.acting(s.m), C.Work[s.entry.work]
		if acting == N.Job.Plate and s.plateSince ~= s.m.since then
			s.plateSince, s.plateAnim = s.m.since, Machine.pick(work.anims, S.rng)
		end
		if acting == N.Job.Cook or acting == N.Job.Plate then
			return if acting == N.Job.Cook then N.Anim.Cook else s.plateAnim
		elseif acting == N.Job.Lift then
			return C.StaffAct.Lift
		elseif s.m.state == N.Server.ToLift then
			return N.Anim.CarryTray
		elseif os.clock() >= (s.fillUntil or 0) then
			s.fillAnim, s.fillUntil =
				Machine.pick(work.anims, S.rng), os.clock() + S.rng:NextNumber(work.gap[1], work.gap[2])
		end
		return s.fillAnim
	end
	if not job then
		return nil
	end
	if os.clock() < (s.unloadUntil or 0) then
		return C.StaffAct.Unload -- taking its tray off the service car at the pickup
	elseif s.m.state == N.Server.Acting then
		return C.StaffAct[job.kind]
	elseif job.kind == N.Job.Carry or job.kind == N.Job.Lift then
		return if s.m.state == N.Server.ToTable or s.m.state == N.Server.ToLift then N.Anim.CarryTray else nil
	end
	return nil
end

local function serverStep(s, now)
	-- the walk the machine waits on reports
	local w = s.want
	if w and w.done and w.since == s.m.since then
		s.want = nil
		Staff.handle(s.m, if w.ok then N.StaffEvent.Arrived else N.StaffEvent.Failed, now, S.q, C)
	end
	local done = Staff.update(s.m, S.q, now, C)
	if done and S.partySet[done.party] then
		Machine.handle(done.party, done.event, now, C, S.rng)
	end
	-- the machine moved on: a new walk to its goal, if it has one
	if s.m.since ~= s.since then
		s.since = s.m.since
		if s.m.state == N.Server.ToTable and #s.m.carry > 1 then
			-- two trays: the nearer table's first
			local best, bestD = nil, math.huge
			for _, j in s.m.carry do
				local g = Food.jobGroup(j)
				local d = g and (g.centre - s.npc.root.Position).Magnitude or math.huge
				if d < bestD then
					best, bestD = j, d
				end
			end
			if best then
				Staff.aim(s.m, best)
			end
		end
		-- at the pickup (waiting there for the car, or leaving it with the trays): a tray on the car's rack is asked off,
		-- and the unload plays as the server leaves with a lower-floor tray
		if
			(s.prevState == N.Server.ToPickup or s.prevState == N.Server.AtPickup or s.prevState == N.Server.Riding)
			and LifeLinks.liftCar()
		then
			for _, j in s.m.carry do
				local t = j.ticket and Kitchen.get(S.kitchen, j.ticket)
				if t and t.lift and s.m.state == N.Server.ToTable then
					s.unloadUntil = os.clock() + C.ActTime.Lift
				end
				if t and S.aboard[t.id] then
					S.toUnload[t.id] = true -- kitchenStep takes it off the rack, calling the car till it can
				end
			end
		end
		s.prevState = s.m.state
		local goal = Staff.goal(s.m)
		s.want = goal and serverWant(s, goal) or nil
		if s.want then
			s.want.since = s.m.since
		end
	end
	-- a server acting at a grill table now and then flips a neglected piece there (decision 5)
	if
		FoodBus.help
		and not s.kitchen
		and s.m.state == N.Server.Acting
		and s.m.job
		and s.m.job.kind ~= N.Job.Lift
		and s.m.job.kind ~= N.Job.Plate
		and s.helped ~= s.m.since then
		s.helped = s.m.since
		local g = s.m.job and Food.jobGroup(s.m.job)
		local key = g and FoodBus.keyOf(g.seats[1])
		if key and S.rng:NextNumber() < Kit.Food.Table.HelpChance then
			FoodBus.help(key)
		end
	end
	-- a once-off act plays once per state (overlay replays a once-off it is handed again)
	local anim = serverAnim(s)
	local key = if anim and C.Once[anim] then anim .. N.Key.Sep .. tostring(s.m.since) else nil
	if not key or key ~= s.onceKey then
		s.onceKey = key
		overlay(s.npc, anim)
	end
	-- a tray in hand, from the job (a Carry walked to its table, a tray walked to the lift), whatever the animation (the
	-- unload's plays as it leaves the pickup): right of way among the walkers
	local carrying = (s.m.state == N.Server.ToTable and #s.m.carry > 0)
		or (s.m.state == N.Server.ToLift and s.m.job ~= nil)
	s.npc.model:SetAttribute(C.CarryAttribute, if carrying then true else nil)
	-- a server acting at a table, a cook at the line, the pass at its counter: a standing obstacle to the walkers
	s.npc.model:SetAttribute(C.BusyAttribute, if Staff.acting(s.m) ~= nil then true else nil)
end

-- the roles that work the kitchen's line and pass (Kit.Npc.JobRoles' Cook and Plate takers but the bars' own)
Food.KITCHEN_ROLES = {}
for _, kind in { N.Job.Cook, N.Job.Plate } do
	for role in C.JobRoles[kind] do
		Food.KITCHEN_ROLES[role] = role ~= Food.FOOD.Bar.Role or nil
	end
end

local function zoneSet(list)
	local out = {}
	for _, z in list do
		out[z] = true
	end
	return out
end

-- a posted worker's loop (Kit.Npc.Work): its animations by weight, each for a gap; after a pick, a worker whose errand
-- is on (Kit.Npc.Errands) walks it at the errand's chance
local function workLoop(r)
	local work = C.Work[r.entry.work]
	if not work then
		return
	end
	local errand = work.errand and C.Errands[work.errand]
	local pickupSpec = errand and PICKUPS[errand.pickup]
	local pickup = pickupSpec and place(pickupSpec, 1, 1).at
	-- the errand (Kit.Npc.Errands; a walk not tied to an order): a seat of one of its targets (picked evenly, then a seat
	-- at random); from the post to the pickup, then carrying to the seat's first approach, a stay facing it, back to the
	-- pickup and to the post (set onto it if that walk gives up), held there again. The legs between the post and the
	-- pickup walk straight where no path is found (the cart's strip is narrower than the path agent)
	local function errandWalk()
		local t = errand.targets[S.rng:NextInteger(1, #errand.targets)]
		local folder = find(S.building, t.zone)
		local seats = {}
		for _, d in if folder then folder:GetDescendants() else {} do
			if d:IsA("Seat") then
				local holder, node = d, d.Parent
				while node and node ~= folder do
					if node:IsA("Model") then
						holder = node
					end
					node = node.Parent
				end
				if not t.holder or string.match(holder.Name, t.holder) then
					table.insert(seats, d)
				end
			end
		end
		if #seats == 0 then
			return
		end
		local seat = seats[S.rng:NextInteger(1, #seats)]
		local points = NpcWalk.approaches(seat, S.cfg)
		if #points == 0 then
			return
		end
		local npc = r.npc
		overlay(npc, nil)
		hold(npc, false)
		go(r, pickup, C.SpotReach, nil, nil, nil, nil, true)
		overlay(npc, errand.carry)
		if go(r, points[1], C.SitReach) then
			face(r, seat.Position)
			overlay(npc, nil)
			task.wait(errand.stay)
		end
		overlay(npc, nil)
		go(r, pickup, C.SpotReach)
		if not go(r, r.post.at, C.SpotReach, nil, nil, nil, nil, true) then
			setOnto(r, r.post.at, r.post.face, "its errand's walk back gave up")
		end
		face(r, r.post.face)
		hold(npc, true)
		animate(npc)
	end
	local current = nil
	r.npc.model:SetAttribute(C.BusyAttribute, true) -- working its post: a standing obstacle to the walkers
	while S.alive and r.npc.model.Parent do
		local name = if work.rotate
			then HouseRules.pickOther(work.anims, current, S.rng)
			else Machine.pick(work.anims, S.rng)
		current = name
		if work.whole then
			setAction(r.npc, name and wholeTrack(r.npc, name))
		else
			overlay(r.npc, name)
		end
		task.wait(S.rng:NextNumber(work.gap[1], work.gap[2]))
		if errand and errand.on and pickup and S.rng:NextNumber() < errand.chance then
			local ok, err = pcall(errandWalk)
			if not ok then
				warn("Life: " .. tostring(r.name) .. "'s errand: " .. tostring(err))
			end
			current = nil
		end
	end
end

local function staffMain(r, look)
	local npc = makeBody(look, r.name, N.Group.Staff)
	if not npc or not S.alive then
		return
	end
	r.npc = npc
	local ok, err = pcall(NpcBody.enter, npc, facing(r.post.at, r.post.face), S.house)
	if not ok then
		warn("Life: " .. tostring(r.name) .. " could not enter: " .. tostring(err))
		npc.model:Destroy()
		return
	end
	local e = r.entry
	-- a bartender whose roster zones cover a bar's lane works the queue there; one with none keeps its work loop
	local bar = e.role == Food.FOOD.Bar.Role and e.zones ~= nil
	if e.role == N.Role.Server or Food.KITCHEN_ROLES[e.role] or bar then
		hold(npc, false)
		local zones = zoneSet(e.zones or {})
		if Food.KITCHEN_ROLES[e.role] or e.runner then
			zones[Food.FOOD.Zone] = true
		end
		r.kitchen = Food.KITCHEN_ROLES[e.role]
		r.bar = bar
		r.m = Staff.new(r, e.role, zones, os.clock(), Food.FOOD.Slots[e.role], if r.kitchen then nil else Food.FOOD.CarryTrays)
		r.since = r.m.since
		local pickup = PICKUPS[e.pickup]
		r.pickup = if pickup then place(pickup, 1, 1).at else r.post.at
		table.insert(S.servers, r)
		walkerLoop(r, animateOnly)
	else
		hold(npc, true)
		animate(npc)
		if e.role == N.Role.Host then
			S.host.npc = npc
		else
			workLoop(r)
		end
	end
end

local function spawnStaff()
	-- per post key: its staff count, how many are placed, and the plan points given out on it (place's taken)
	local counts, seen, given = {}, {}, {}
	for _, e in C.Staff do
		counts[e.post] = (counts[e.post] or 0) + 1
	end
	-- each uniform's looks in roster order, worn again past the last by the staff furthest from its wearers
	local lookOf = HouseRules.staffLooks(C.Staff, function(key)
		local pool = HouseLooks.STAFF[key]
		return if pool then #pool else 0
	end, function(e)
		local spec = POSTS[e.post]
		return { post = e.post, floor = spec and spec.floor }
	end)
	-- the servers' pickups count as given out on their posts' keys, so no post lands on a pickup
	for _, e in C.Staff do
		local pickup = PICKUPS[e.pickup]
		if pickup and not given[e.post] then
			given[e.post] = { place(pickup, 1, 1).plan }
		end
	end
	for idx, e in C.Staff do
		local spec = POSTS[e.post]
		if not spec then
			warn("Life: no post " .. tostring(e.post) .. " for " .. tostring(e.name))
			continue
		end
		seen[e.post] = (seen[e.post] or 0) + 1
		given[e.post] = given[e.post] or {}
		local post = place(spec, seen[e.post], counts[e.post], given[e.post])
		local pool, k = HouseLooks.STAFF[e.look], lookOf[idx]
		local look = if pool and k then pool[k] else nil
		local r = { name = e.name, entry = e, post = post }
		table.insert(S.staff, r)
		task.spawn(staffMain, r, look)
		task.wait(C.SpawnGap)
	end
end

-- ---------------------------------------------------------------- the host

Players.PlayerRemoving:Connect(function(player)
	S.inCore[player] = nil
	Staff.leave(S.host.m, player)
	if StaffBus.clockOut then
		pcall(StaffBus.clockOut, player)
	end
end)

local function hostStep(now)
	-- a player stepping out of the main lift core onto the hall is queued; one who walked on out of reach is skipped
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild(N.Inst.HumanoidRootPart)
		if root then
			local inside = within(root.Position, LifePlaces.coreMin, LifePlaces.coreMax)
			if S.inCore[player] and not inside then
				Staff.arrive(S.host.m, player, nil)
			end
			S.inCore[player] = inside
			if (flat(root.Position) - flat(S.hostPost.at)).Magnitude > C.GreetReach then
				Staff.leave(S.host.m, player)
			end
		end
	end
	local done = Staff.updateHost(S.host.m, now, C)
	if done then
		if S.partySet[done.party] then
			Machine.handle(done.party, Event.Greeted, now, C, S.rng)
		end
		if S.host.npc then
			overlay(S.host.npc, nil)
		end
	end
	-- a greeting begins: the bow, and the line over the host on every client (not while it leads a party away)
	local current = S.host.m.current
	if current and current ~= S.host.greeting and S.host.npc and not S.host.leading then
		overlay(S.host.npc, N.Anim.Bow)
		local head = S.host.npc.model:FindFirstChild(N.Inst.Head)
		if head then
			S.hostLine:FireAllClients(head)
		end
	end
	S.host.greeting = current
end

-- the host's lead (brief 29, HostDesk): asked to lead a party or an invitee to a seat on its floor, the host walks to
-- the seat's approach and stands there LeadPause, then walks back to its post (set onto it when no walk gets there),
-- facing the greeting spot again, one lead at a time; no host, or one already leading, sends instead (false). A host
-- desk that fails to load is warned about and the house runs on without the lead
xpcall(function()
	require(DalbitNpcs:WaitForChild(N.Module.HostDesk)).setLeader(function(seat)
		local npc = S.host.npc
		if not npc or S.host.leading or not npc.model.Parent then
			return false
		end
		S.host.leading = true
		task.spawn(function()
			local r = { name = N.Role.Host, npc = npc }
			local fine, err = pcall(function()
				hold(npc, false)
				local points = SeatGroups.approaches(seat, S.cfg, NpcWalk.approaches)
				for k = 1, math.min(#points, C.TargetTries) do
					if go(r, points[k], C.SitReach) then
						break
					end
				end
				task.wait(Kit.Party.LeadPause)
				if not go(r, S.hostPost.at, C.SpotReach) then
					setOnto(r, S.hostPost.at, S.hostPost.face, "no walk back", What.Post)
				end
				face(r, S.hostPost.face)
			end)
			if not fine then
				warn("Life: the host's lead: " .. tostring(err))
			end
			if npc.model.Parent then
				hold(npc, true)
				animate(npc)
			end
			S.host.leading = false
		end)
		return true
	end)
end, function(err)
	warn("Life: the host desk's lead: " .. tostring(err))
end)

-- ---------------------------------------------------------------- visits and walla
-- the service areas some server covers: a player's visit is posted only there
local served = HouseRules.covered(C.Staff)

-- ---------------------------------------------------------------- the food
-- a place whose bar lane a bartender covers (Kitchen.lane), else nil: an order's place as Kitchen.order takes it, so a
-- bar with nobody on its lane sends its drinks the kitchen's way
function Food.barPlace(place)
	local lane = Kitchen.lane(Food.FOOD, place)
	return if lane and served[lane] then place else nil
end

-- a bar ticket's walk: to the seat it was ordered from, in its table's venue when it has one
function Food.seatGroup(seat, g)
	return { seats = { seat }, centre = seat.Position, venue = g and g.venue, zone = g and g.zone,
		key = if g then g.key else seat:GetFullName() }
end

-- where an order (or a CHECK) from a seat goes: its seat group (a one-seat one for a seat in none), service area,
-- floor, whether its floor's trays ride with a server some server can be, and the bar place whose lane makes its drinks.
-- A seat in no seat group (a lounger, a cart stool, the jeongja's cushions in the Sky Garden) is a one-seat table
-- (Food.seatGroup) whose area is its place (specPlace): a roster entry covering that place serves it
function Food.orderAt(seat, specPlace)
	local g = nil
	for _, group in S.groups do
		if table.find(group.seats, seat) then
			g = group
			break
		end
	end
	local area = nil
	if g then
		local _, y = planOf(g.centre)
		area = HouseRules.area(g.zone, y, C)
	elseif seat then
		g = Food.seatGroup(seat, nil)
		area = specPlace
	end
	local floor = g and LifePlaces.foodFloor(g)
	local rides = select(2, Kitchen.ride(Food.FOOD, floor)) and served[Food.FOOD.RideZone]
	local place = if seat then Food.barPlace(specPlace) else nil
	return g, area, floor, rides, place
end

-- a player's order (FoodBus.order): the seat's table, its area and floor, and the place's bar lane (Food.barPlace) for
-- what its bar makes; nil when a ticket would have nobody to carry it (no server covers the table, the floor is not
-- one a server rides to with the tray (Kitchen.ride) from an area some server covers (Kit.Food.Kitchen.RideZone), and
-- the bar does not make it all)
FoodBus.order = function(spec)
	local g, area, floor, rides, place = Food.orderAt(spec.seat, spec.place)
	for class in spec.items do
		if not Kitchen.barMakes(Food.FOOD, place, class) and not (area and served[area]) and not rides then
			return nil
		end
	end
	local tickets = Kitchen.order(
		S.kitchen,
		{
			owner = spec.owner,
			key = spec.key,
			zone = area or Kitchen.lane(Food.FOOD, place) or (rides and Food.FOOD.RideZone),
			floor = floor,
			items = spec.items,
			isPlayer = true,
			payload = spec.payload,
			place = place,
			seat = spec.seat,
		},
		os.clock()
	)
	for _, t in tickets do
		S.ticketGroup[t.id] = if t.lane == Food.FOOD.Zone then g else Food.seatGroup(spec.seat, g)
	end
	return tickets
end

-- a player's ticket going to another table (FoodBus.move, brief 22 item 38): `classes` of it split off first (all of it
-- when nil), then re-keyed to the seat's table as an order there would be (Food.orderAt), its Carry's walk to that
-- table; a server already walking the tray turns for the new table. The moved ticket, or nil when it stays (none of
-- those classes, or a plated tray for another floor)
FoodBus.move = function(t, classes, key, seat, specPlace)
	local now = os.clock()
	local moving = if classes then Kitchen.split(S.kitchen, t, classes, now) else t
	if not moving then
		return nil
	end
	if moving ~= t then
		S.ticketGroup[moving.id] = S.ticketGroup[t.id]
	end
	local g, area, floor, rides, place = Food.orderAt(seat, specPlace)
	local zone = area or Kitchen.lane(Food.FOOD, place) or (rides and Food.FOOD.RideZone)
	if
		not zone
		or not Kitchen.rekey(
			S.kitchen,
			moving,
			{ key = key, seat = seat, zone = zone, floor = floor, place = place },
			now
		)
	then
		return nil
	end
	S.ticketGroup[moving.id] = if moving.lane == Food.FOOD.Zone then g else Food.seatGroup(seat, g)
	local job = moving.job
	if job and job.kind == N.Job.Carry then
		for _, s in S.servers do
			if s.m.state == N.Server.ToTable and table.find(s.m.carry, job) then
				s.since = nil -- its walk is planned again, to the new table
			end
		end
	end
	return moving
end

-- a player's CHECK (FoodBus.bill): a server brings it to the seat's table (Food.orderAt, by the seat's place from
-- FoodBus.placeOf), a Bill job above every other job (Kit.Npc.Priority.Bill: a server walking to a lesser job or back to
-- its post turns for it; its act presents the check). Posted in the table's area where a server covers it; else, on a
-- ride-along floor (Kitchen.ride) whose ride-along area some server covers, in Kit.Food.Kitchen.RideZone with the floor
-- to ride to (job.ride: its taker rides the service car up first, Staff's Riding). False where nobody can bring it
FoodBus.bill = function(seat)
	local specPlace = if FoodBus.placeOf then select(2, FoodBus.placeOf(seat)) else nil
	local g, area, floor, rides = Food.orderAt(seat, specPlace)
	local zone = if area and served[area] then area elseif rides then Food.FOOD.RideZone else nil
	if not g or not zone then
		return false
	end
	local key = N.Key.Bill .. g.key
	S.visitGroup[key] = g
	Service.drop(S.q, key)
	Service.post(
		S.q,
		N.Job.Bill,
		key,
		zone,
		os.clock(),
		{ priority = C.Priority.Bill, ride = if zone ~= area then floor else nil }
	)
	return true
end

-- the kitchen's pass: delivered trays to the food runtime (a party record does not cross the event), an order's last
-- tray sends its party Served; loads that ended go into the service lift's car where there is one
function Food.deliver(tray, now, warm)
	local owner = tray.owner
	if S.partySet[owner] then
		owner.fed = true
		if tray.complete and not warm then
			Machine.handle(owner, Event.Served, now, C, S.rng)
		end
	end
	S.ticketGroup[tray.ticket] = nil
	local out = table.clone(tray)
	out.owner = if typeof(owner) == "Instance" then owner else nil
	FoodBus.Delivered:Fire(out)
end

function Food.kitchenStep(now)
	local delivered, loaded = Kitchen.update(S.kitchen, now)
	for _, tray in delivered do
		Food.deliver(tray, now, false)
	end
	-- a warm-started party part-way through its stay has its meal on the table already (Kitchen.served), laid once
	-- the food runtime is up to place it
	if FoodBus.keyOf then
		for _, p in S.parties do
			if p.warmServe then
				p.warmServe = nil
				local spec = p.state == State.Stay and Food.foodSpec(p)
				if spec then
					for _, tray in Kitchen.served(S.kitchen, spec, now) do
						Food.deliver(tray, now, true)
					end
				end
			end
		end
	end
	-- the service car (ServiceLift): a loaded tray goes on its rack, tried each step (load calls the car to the
	-- kitchen until it stands open there; the ride is timed from boarding), and comes off at the pickup the same way;
	-- a tray the ride timer arrived first, or one whose party left, comes off when the car next opens there
	local lift = LifeLinks.liftCar()
	if lift then
		for _, t in loaded do
			S.toLoad[t.id] = t.floor
		end
		for id, floor in table.clone(S.toLoad) do
			local t = Kitchen.get(S.kitchen, id)
			if not t or t.stage ~= N.Stage.Ride then
				S.toLoad[id], S.rideLoad[id] = nil, nil
			elseif t.rider ~= nil and not S.rideLoad[id] then
				-- a ride-along tray waits for its rider's car (LifeWalkers.ride), so both ride in it
				continue
			else
				local tray = S.trays[id] or (FoodBus.trayFor and FoodBus.trayFor(id))
				S.trays[id] = tray
				local ok, on = pcall(lift.load, MAIN, floor, tray, tostring(id))
				if ok and on then
					S.toLoad[id], S.trays[id], S.rideLoad[id] = nil, nil, nil
					S.aboard[id] = true
					Kitchen.boarded(S.kitchen, id, now)
				end
			end
		end
		for id in S.aboard do
			if not Kitchen.get(S.kitchen, id) then
				S.toUnload[id] = true -- its party left: off the rack all the same
			end
		end
		for id in table.clone(S.toUnload) do
			local ok, tray = pcall(lift.unload, tostring(id))
			if ok and tray then
				tray:Destroy()
				S.toUnload[id], S.aboard[id] = nil, nil
			end
		end
	end
	for id, tray in table.clone(S.trays) do
		if not S.toLoad[id] then
			tray:Destroy()
			S.trays[id] = nil
		end
	end
end

-- the seated parties at a grill grill (FoodBus.npcGrill): a guest gestures each act, a laugh at a burn
function Food.grillStep()
	if not FoodBus.npcGrill then
		return
	end
	for _, p in S.parties do
		if p.grillKey == nil and p.group and (p.state == State.Wait or p.state == State.Stay) then
			p.grillKey = FoodBus.keyOf(p.group.seats[1]) -- one seated before the grills were registered
		end
		if p.grillKey and (p.state == State.Wait or p.state == State.Stay) and #p.members > 0 then
			for _, a in FoodBus.npcGrill(p.grillKey, S.rng) do
				local m = p.members[S.rng:NextInteger(1, #p.members)]
				if m.npc and m.npc.humanoid.SeatPart then
					local g = C.GrillAnim[a.kind]
					overlay(m.npc, if type(g) == "table" then g[S.rng:NextInteger(1, #g)] else g)
					m.nextActivity = os.clock() + C.GrillActTime
				end
			end
		end
	end
end

-- clocking in (StaffBus): the NPC walks to its floor's service door and is parked in ServerStorage till clock-out
Food.parked = Instance.new("Folder")
Food.parked.Name = N.Inst.DalbitHouseParked
Food.parked.Parent = ServerStorage
script.Destroying:Connect(function()
	Food.parked:Destroy()
end)
function Food.doorOf(r)
	return if POSTS[r.entry.post].floor == LOWER then place(PICKUPS.ServiceLift, 1, 1).at else LifePlaces.liftLoad()
end
function Food.freshMachine(r)
	r.m = Staff.new(r, r.m.role, r.m.zones, os.clock(), r.m.slots, r.m.trays)
	r.since = r.m.since
end
StaffBus.clockIn = function(taker, role)
	local free = {}
	for _, r in S.servers do
		if r.m and r.npc and not r.retired and not r.m.away then
			table.insert(free, r)
		end
	end
	local r = StaffBus.take(S.staffBook, taker, free, role)
	if not r or r.retired then
		return r and r.name
	end
	r.retired = true
	Service.giveBack(S.q, r)
	Food.freshMachine(r)
	overlay(r.npc, nil)
	local want = { kind = Want.Walk, points = { Food.doorOf(r) }, reach = C.SpotReach, reset = true }
	r.want = want
	task.spawn(function()
		while r.retired and not want.done and S.alive do
			task.wait(C.Tick)
		end
		if r.retired and r.npc.model.Parent then
			hold(r.npc, true)
			r.npc.model.Parent = Food.parked
		end
	end)
	return r.name
end
StaffBus.clockOut = function(taker)
	local r = StaffBus.give(S.staffBook, taker)
	if not r or not r.retired then
		return
	end
	r.retired = false
	if r.npc.model.Parent == Food.parked then
		NpcBody.enter(r.npc, facing(Food.doorOf(r), r.post.at), S.house)
	end
	hold(r.npc, false)
	Food.freshMachine(r)
	r.want = { kind = Want.Walk, points = { r.post.at }, reach = C.SpotReach, reset = true, face = r.post.face }
end

local function visitsAndWalla(players, now)
	local characters = {}
	for _, player in players do
		if player.Character then
			characters[player.Character] = true
		end
	end
	local sitting, seated = {}, {}
	for _, g in S.groups do
		local playerSits, partyHeld = false, false
		for _, s in g.seats do
			local occupant = s.Occupant
			if occupant then
				seated[g.zone] = (seated[g.zone] or 0) + 1
				if characters[occupant.Parent] then
					playerSits = true
				end
			end
			if S.partySet[Claims.owner(s)] then
				partyHeld = true
			end
		end
		if playerSits and not partyHeld then
			local key = N.Key.Visit .. g.key
			sitting[key] = true
			S.visitGroup[key] = g
		end
	end
	local started, ended = HouseRules.visits(S.visitOpen, sitting)
	for _, key in started do
		local g = S.visitGroup[key]
		local _, y = planOf(g.centre)
		local area = HouseRules.area(g.zone, y, C)
		if served[area] then
			Service.post(S.q, N.Job.Visit, key, area, now)
		end
	end
	for _, key in ended do
		Service.drop(S.q, key)
		S.visitGroup[key] = nil
	end
	for name, level in HouseRules.walla(seated, S.seatsByZone, C) do
		local model = find(S.building, string.format(C.WallaModel, name))
		if model and S.wallaSent[model] ~= level then
			S.wallaSent[model] = level
			model:SetAttribute(C.WallaAttribute, level)
		end
	end
end

-- let go of the doors no walk needs now
local function releaseDoors()
	local need = {}
	local function add(r)
		if r.walking and r.doorVenues then
			for v in r.doorVenues do
				need[v] = true
			end
		end
	end
	for _, p in S.parties do
		for _, m in p.members do
			add(m)
		end
	end
	for _, s in S.staff do
		add(s)
	end
	for door in S.held do
		if not need[S.doors[door]] or not door.Parent then
			S.held[door] = nil
			if door.Parent then
				door:SetAttribute(N.Attr.HoldOpen, nil)
			end
		end
	end
end

-- ---------------------------------------------------------------- the controller
-- a new Building (a rebuild or a swap): everyone out, the tables found again, the house filled again; the Building
-- counts as taken only once both succeed, so a failure is tried again next pass
local function newBuilding(b)
	for _, p in table.clone(S.parties) do
		removeParty(p)
	end
	for door in S.held do
		pcall(door.SetAttribute, door, N.Attr.HoldOpen, nil)
	end
	table.clear(S.held)
	S.q = Service.new()
	S.kitchen = Kitchen.new(S.q, Food.FOOD)
	FoodBus.kitchen = S.kitchen
	table.clear(S.ticketGroup)
	table.clear(S.visitOpen)
	table.clear(S.visitGroup)
	table.clear(S.wallaSent)
	local ok, err = pcall(scan, b)
	if not ok then
		warn("Life: the new Building's seat groups: " .. tostring(err))
		return
	end
	ok, err = pcall(warm, os.clock())
	if not ok then
		warn("Life: the warm start: " .. tostring(err))
		return
	end
	S.building = b
end

local function isParty(owner)
	return S.partySet[owner] == true
end

local function pass()
	local now = os.clock()
	local b = S.dalbit:FindFirstChild(N.Inst.Building)
	if not b then
		return
	end
	if b ~= S.building then
		newBuilding(b)
		if b ~= S.building then
			return
		end
	end
	S.cfg.FloorExclude[2] = workspace:FindFirstChild(C.CrowdFolder)
	local players = Players:GetPlayers()
	local view = SeatGroups.view(S.groups, players, isParty, C)
	-- the customers and the club event's dancers, kept apart: the event's are outside the ceiling and the leavers
	local customers, guests, extras, vipExtras, dancers = 0, {}, 0, 0, 0
	for _, p in S.parties do
		if p.event then
			-- the ones staying count against EventDancers (VipEventDancers on the VIP floor); a party already leaving is
			-- not waited for
			if p.state ~= State.Leave and p.vip then
				vipExtras += #p.members
			elseif p.state ~= State.Leave then
				extras += #p.members
			end
			for _, m in p.members do
				if m.npc and not m.dead and m.npc.model.Parent then
					dancers += 1
				end
			end
		elseif not p.lobby then
			-- a visit's fans and photographer count nowhere (49, 69)
			customers += p.size
			table.insert(guests, p)
		end
	end
	if S.clubState:GetAttribute(CLUB_EVENT.count) ~= dancers then
		S.clubState:SetAttribute(CLUB_EVENT.count, dancers)
	end
	local function canSeat(venue, size, vip)
		if isClub(venue) then
			return #freeSpots(if vip then VIP else PIT) >= size
		end
		return Seating.choose(view, venue, size, C, S.rng) ~= nil
	end
	local popView = {
		players = #players,
		customers = customers,
		seats = S.seatsTotal,
		canSeat = canSeat,
		zoneOf = function(p)
			return p.group and p.group.zone
		end,
		scale = S.crowdScale,
	}
	-- the celebrity visits waiting to come in: their sizes count as in (the house thins for them), and the first its
	-- venue can seat comes in
	local cm = celeb()
	local waiting = if cm then cm.waiting() else {}
	popView.incoming = 0
	for _, v in waiting do
		popView.incoming += v.size
	end
	popView.leaveScale = Population.settle(S.pop, S.crowdScale, popView, C)
	local visit = Population.starArrival(S.pop, {
		visits = waiting,
		canSeat = function(venue, seated, zones, v)
			if isClub(venue) then
				-- the club places every member: the VIP floor's tiles and standing places, else the pit (LifeClub.clubRoom)
				return (LifeClub.clubRoom(v.members)) ~= nil
			end
			return Seating.choose(view, venue, seated, C, S.rng, zones, v.seating) ~= nil
		end,
	}, now, C)
	if visit then
		local vp = newParty(visit, now)
		cm.entered(visit, Visit.handleFor(vp))
		task.spawn(arriveThread, vp)
	end
	local a = Population.arrival(S.pop, popView, now, C, S.rng)
	if a then
		task.spawn(arriveThread, newParty(a, now))
	end
	local e = Population.eventArrival(
		S.pop,
		{ event = S.eventOn, extras = extras, vipExtras = vipExtras, canSeat = canSeat },
		now,
		C,
		S.rng
	)
	if e then
		task.spawn(arriveThread, newParty(e, now, true))
	end
	for _, p in Population.leavers(guests, popView, Seating.evictions(view, C), C) do
		Machine.handle(p, Event.Leave, now, C, S.rng)
	end
	-- a visit sent home leaves as an early party does; its fans come up lobbyDelay after it, and go when it does
	for _, p in table.clone(S.parties) do
		local going = p.state == State.Leave or p.state == State.Gone
		if p.visit and not going and p.visit.home then
			Machine.handle(p, Event.Leave, now, C, S.rng)
		elseif p.visit and not going and not p.fans and #p.visit.lobby > 0 and cm and cm.fansDue(p.visit, now) then
			p.fans = newParty({ members = p.visit.lobby, starParty = p, itinerary = { LifePlaces.lobbyVenue } }, now)
			task.spawn(arriveThread, p.fans)
		elseif p.lobby and not going then
			local star = p.starParty
			if not S.partySet[star] or star.state == State.Leave or star.state == State.Gone then
				Machine.handle(p, Event.Leave, now, C, S.rng)
			end
		end
	end
	-- the event over: its dancers leave as any club party does (regroup inside the club's door, the lobby, a lift
	-- down), each once out of its arriving lift
	if not S.eventOn then
		for _, p in S.parties do
			if p.event and p.state ~= State.Arrive and p.state ~= State.Leave and p.state ~= State.Gone then
				Machine.handle(p, Event.Leave, now, C, S.rng)
			end
		end
	end
	for _, s in S.servers do
		if not s.retired then
			local ok, err = pcall(serverStep, s, now)
			if not ok then
				warn("Life: server " .. tostring(s.name) .. ": " .. tostring(err))
			end
		end
	end
	local ok, err = pcall(Food.kitchenStep, now)
	if not ok then
		warn("Life: kitchen: " .. tostring(err))
	end
	ok, err = pcall(Food.grillStep)
	if not ok then
		warn("Life: grills: " .. tostring(err))
	end
	ok, err = pcall(hostStep, now)
	if not ok then
		warn("Life: host: " .. tostring(err))
	end
	for _, p in table.clone(S.parties) do
		local fine, why = pcall(stepParty, p, view, now)
		if not fine then
			warn("Life: party " .. p.id .. " sent out: " .. tostring(why))
			removeParty(p)
		end
	end
	ok, err = pcall(visitsAndWalla, players, now)
	if not ok then
		warn("Life: visits and walla: " .. tostring(err))
	end
	ok, err = pcall(releaseDoors)
	if not ok then
		warn("Life: doors: " .. tostring(err))
	end
end

-- ---------------------------------------------------------------- start
local started, why = pcall(scan, S.building)
if not started then
	warn("Life: no seat groups: " .. tostring(why))
end
task.spawn(spawnStaff)
started, why = pcall(warm, os.clock())
if not started then
	warn("Life: the warm start: " .. tostring(why))
end
while S.alive do
	local ok, err = pcall(pass)
	if not ok then
		warn("Life: " .. tostring(err))
	end
	task.wait(C.ControlTick)
end
