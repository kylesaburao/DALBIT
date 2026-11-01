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

local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps)
local S = require(DalbitNpcs.LifeState)
local N = require(DalbitNpcs.LifeNames)
local LifeSetup = require(DalbitNpcs.LifeSetup)
local LifeLinks = require(DalbitNpcs.LifeLinks)
local Kit, Machine, Service, Seating, Population, Claims, SeatGroups =
	D.Kit, D.Machine, D.Service, D.Seating, D.Population, D.Claims, D.SeatGroups
local Kitchen, FoodBus = D.Kitchen, D.FoodBus
local Food = require(DalbitNpcs.LifeFood)

local C = Kit.Npc
local CLUB_EVENT = C.Event
local State, Event = N.State, N.Event


local celeb = LifeLinks.celeb

-- the client values and folders, the modules' values, the books, the Building, the crowd level and the club event
LifeSetup.init()

local Visit = require(DalbitNpcs.LifeCelebParty)
local LifeParties = require(DalbitNpcs.LifeParties)
local finishArrival, newParty = LifeParties.finishArrival, LifeParties.newParty
local removeParty = LifeParties.removeParty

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
local isClub, scan = LifeBuilding.isClub, LifeBuilding.scan
local PIT, VIP = LifePlaces.PIT, LifePlaces.VIP

-- the host's post and a visit photographer's, found on the floor
LifePlaces.init()


local LifeClub = require(DalbitNpcs.LifeClub)
local freeSpots = LifeClub.freeSpots
local LifeArrive = require(DalbitNpcs.LifeArrive)
local LifePartyStep = require(DalbitNpcs.LifePartyStep)
local LifeWarm = require(DalbitNpcs.LifeWarm)
local LifeStaff = require(DalbitNpcs.LifeStaff)
local serverStep, spawnStaff = LifeStaff.serverStep, LifeStaff.spawnStaff
local warm = LifeWarm.warm
local stepParty = LifePartyStep.stepParty
local arriveThread = LifeArrive.arriveThread

-- ---------------------------------------------------------------- walkers
-- ---------------------------------------------------------------- guests and parties


-- ---------------------------------------------------------------- a celebrity visit's party

-- ---------------------------------------------------------------- warm start
-- ---------------------------------------------------------------- staff
-- ---------------------------------------------------------------- the host
local LifeHost = require(DalbitNpcs.LifeHost)
local hostStep = LifeHost.hostStep
local LifeVisits = require(DalbitNpcs.LifeVisits)
local visitsAndWalla, releaseDoors = LifeVisits.visitsAndWalla, LifeVisits.releaseDoors
LifeHost.init()

-- ---------------------------------------------------------------- visits and walla

-- ---------------------------------------------------------------- the food
-- the food: a player's orders, moves and CHECKs, the parked folder, clocking in and out
Food.init()
script.Destroying:Connect(Food.teardown)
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
