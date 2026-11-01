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
-- (Staff's Riding; Food.ride, the one riding step: a rider ticket on the service car, Lifts.depart with the service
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
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local DalbitBuild = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(DalbitBuild:WaitForChild("Kit"))
local Plan = require(DalbitBuild:WaitForChild("Plan"))
local Circulation = require(DalbitBuild:WaitForChild("Build"):WaitForChild("Circulation"))
local DalbitNpcs = script.Parent
local Machine = require(DalbitNpcs:WaitForChild("Machine"))
local Service = require(DalbitNpcs:WaitForChild("Service"))
local Seating = require(DalbitNpcs:WaitForChild("Seating"))
local Population = require(DalbitNpcs:WaitForChild("Population"))
local Staff = require(DalbitNpcs:WaitForChild("Staff"))
local Claims = require(DalbitNpcs:WaitForChild("Claims"))
local SeatGroups = require(DalbitNpcs:WaitForChild("SeatGroups"))
local NpcBody = require(DalbitNpcs:WaitForChild("NpcBody"))
local NpcWalk = require(DalbitNpcs:WaitForChild("NpcWalk"))
local NpcLooks = require(DalbitNpcs:WaitForChild("NpcLooks"))
local HouseLooks = require(DalbitNpcs:WaitForChild("HouseLooks"))
local ClubSpots = require(DalbitNpcs:WaitForChild("ClubSpots"))
local HouseRules = require(DalbitNpcs:WaitForChild("HouseRules"))
local Clubbers = require(DalbitNpcs:WaitForChild("Clubbers"))
local Lifts = require(ServerScriptService:WaitForChild("DalbitLifts"):WaitForChild("Lifts"))
local Kitchen = require(DalbitNpcs:WaitForChild("Kitchen"))
local FoodBus = require(DalbitNpcs:WaitForChild("FoodBus"))
local StaffBus = require(DalbitNpcs:WaitForChild("StaffBus"))
-- the food loop's state and helpers (phase 6b1), one table: Life's main chunk stays inside Luau's 200 locals
local Food = {}
Food.toLoad = {} -- ticket id -> the floor its tray rides to, waiting for the service car at the kitchen
Food.aboard = {} -- ticket ids whose tray is on the service car's rack
Food.toUnload = {} -- ticket ids whose tray a server came for at the pickup, waiting for the car to open there
Food.trays = {} -- ticket id -> the tray Model made for its load
Food.rideLoad = {} -- ride-along ticket ids whose tray may go on the car now (its rider aboard, or riding without it)
Food.landings = {} -- floor -> where a server stands at the service lift's door there (Food.landing)
Food.FOOD = Kit.Food.Kitchen

local C = Kit.Npc
local FLOORS, MAIN, LOWER = Kit.Lifts.Floors, Kit.Lifts.MAIN, Kit.Lifts.LOWER
local rng = Random.new()

local hold, facing, unseat, sitDown, rootHeight = NpcBody.hold, NpcBody.facing, NpcBody.unseat, NpcBody.sitDown,
	NpcBody.rootHeight
local animate, setAction = NpcBody.animate, NpcBody.setAction

-- ---------------------------------------------------------------- geometry
-- plan coordinates of a world point (Kit.world's axes)
local ORIGIN = Kit.world(0, 0, 0)
local EAST, NORTH, UP = Kit.world(1, 0, 0) - ORIGIN, Kit.world(0, 1, 0) - ORIGIN, Kit.world(0, 0, 1) - ORIGIN
local function planOf(v)
	local d = v - ORIGIN
	return d:Dot(EAST), d:Dot(NORTH), d:Dot(UP)
end

local function flat(p)
	return Vector3.new(p.X, 0, p.Z)
end

local function box(x0, y0, z0, x1, y1, z1)
	local a, b = Kit.world(x0, y0, z0), Kit.world(x1, y1, z1)
	return a:Min(b), a:Max(b)
end

local function within(p, lo, hi)
	return p.X >= lo.X and p.X <= hi.X and p.Y >= lo.Y and p.Y <= hi.Y and p.Z >= lo.Z and p.Z <= hi.Z
end

-- an instance under root by a dotted path ("Core.CoreMain.LiftLobby"), or nil
local function find(root, path)
	local node = root
	for _, name in string.split(path, ".") do
		node = node and node:FindFirstChild(name)
	end
	return node
end

-- ---------------------------------------------------------------- client values and folders
local function cleanOld(parent, name)
	local old = parent:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end

cleanOld(ReplicatedStorage, "DalbitHouse")
cleanOld(workspace, "DalbitHouse")
cleanOld(ServerStorage, C.StatsFolder)

local config = Instance.new("Configuration")
config.Name = "DalbitHouse"
for name, value in C.Client do
	config:SetAttribute(name, value)
end
local hostLine = Instance.new("RemoteEvent")
hostLine.Name = "HostLine"
hostLine.Parent = config
config.Parent = ReplicatedStorage

local house = Instance.new("Folder")
house.Name = "DalbitHouse"
house.Parent = workspace

-- every NPC's walking counts (NpcWalk.stats: the house's, ClubLife's and the pedestrians' walks), for the Play run
local stats = Instance.new("Folder")
stats.Name = C.StatsFolder
stats.Parent = ServerStorage
NpcWalk.publish(stats, C.StatsTick)
-- whether the waiting trace is on: Kit.Npc.Waiting.Trace true on the stats folder (a Play run's switch, off unless set)
local function tracing(): boolean
	return stats:GetAttribute(C.Waiting.Trace) == true
end

-- the modules' values: Kit.Npc's, with the floor raycast ignoring the NPCs (the house's and
-- ClubLife's crowd, set each pass); narrowCfg for walks into or out of a narrow venue
local cfg = table.clone(C)
cfg.FloorExclude = { house }
local narrowCfg = table.clone(cfg)
narrowCfg.AgentRadius = C.AgentRadiusUmbra

-- a post or a standing place found on the floor from half an avatar above its floor's height: over any plinth or ledge
-- it stands on, under any hood
local SNAP_ABOVE = Plan.AVATAR_H / 2
local function snap(v)
	return NpcWalk.floorUnder(v, SNAP_ABOVE, cfg) or v
end

local function floorPoint(p, floor)
	return snap(Kit.world(p[1], p[2], FLOORS[floor].z))
end

-- ---------------------------------------------------------------- state
local alive = true
local parties = {} -- the party records (Machine) in the house, in arrival order
local partySet = {} -- party -> true
local staff = {} -- every staff record
local servers = {} -- the servers' records, once built
local q = Service.new()
Food.kitchen = Kitchen.new(q, Food.FOOD) -- the food's tickets, on the same queue
FoodBus.kitchen = Food.kitchen
Food.ticketGroup = {} -- a player's ticket id -> its table's seat group, or for a bar's ticket its seat's (the Carry's walk)
Food.staffBook = StaffBus.new() -- the NPCs players stand in for
-- Food.orderFood (p, now): a seated party's order to the kitchen
-- Food.jobGroup (job): the seat group a job is at
local pop = Population.new(os.clock())
local nextId = 0
local lookUses = {} -- customer look index -> how many NPCs wear it now (HouseRules.takeLook)
local clubberUses = {} -- the same for the clubbers' looks
local eventUses = {} -- event look index -> how many event dancers wear it now
local held = {} -- swing door -> true while this script holds it open
local visitOpen, visitGroup = {}, {} -- the tables a player sits at (HouseRules.visits), and each visit key's group
local host = { m = Staff.newHost(os.clock()), npc = nil, greeting = nil }

local dalbit = workspace:WaitForChild("Dalbit")
local building = dalbit:WaitForChild("Building")

-- ---------------------------------------------------------------- the crowd level and the club event
-- the crowd level: ReplicatedStorage.<Crowd.folder>.<Crowd.name>'s attribute, made with the default when missing (it
-- outlives this script: only servers write it, the staff's verb and event mode too); its factor is read once here and
-- again on each change, an unknown value as the default's (Population.crowdScale)
local CROWD = C.Crowd
local crowdFolder = ReplicatedStorage:FindFirstChild(CROWD.folder)
if not crowdFolder then
	crowdFolder = Instance.new("Folder")
	crowdFolder.Name = CROWD.folder
	crowdFolder.Parent = ReplicatedStorage
end
local crowdConfig = crowdFolder:FindFirstChild(CROWD.name)
if not crowdConfig then
	crowdConfig = Instance.new("Configuration")
	crowdConfig.Name = CROWD.name
	crowdConfig.Parent = crowdFolder
end
if crowdConfig:GetAttribute(CROWD.attribute) == nil then
	crowdConfig:SetAttribute(CROWD.attribute, CROWD.default)
end
local crowdScale = Population.crowdScale(crowdConfig:GetAttribute(CROWD.attribute), C)
crowdConfig:GetAttributeChangedSignal(CROWD.attribute):Connect(function()
	crowdScale = Population.crowdScale(crowdConfig:GetAttribute(CROWD.attribute), C)
end)

-- the club event: ServerStorage.<Event.folder>'s attributes, made when missing (false, and no dancers); the staff's
-- event mode sets Event, this script writes the count of its event-only dancers alive
local EVENT = C.Event
local clubState = ServerStorage:FindFirstChild(EVENT.folder)
if not clubState then
	clubState = Instance.new("Folder")
	clubState.Name = EVENT.folder
	clubState.Parent = ServerStorage
end
if clubState:GetAttribute(EVENT.event) == nil then
	clubState:SetAttribute(EVENT.event, false)
end
clubState:SetAttribute(EVENT.count, 0)
local eventOn = clubState:GetAttribute(EVENT.event) == true
clubState:GetAttributeChangedSignal(EVENT.event):Connect(function()
	eventOn = clubState:GetAttribute(EVENT.event) == true
end)

-- the event dancers' looks (ServerScriptService.DalbitClub.EventLooks), found on first use; none where it is absent,
-- and its dancers are then built plain
local eventLooks = nil
local function eventLookList()
	if eventLooks == nil then
		local club = ServerScriptService:FindFirstChild("DalbitClub")
		local module = club and club:FindFirstChild("EventLooks")
		local ok, looks = false, nil
		if module then
			ok, looks = pcall(require, module)
		end
		eventLooks = if ok and looks then looks.LOOKS else {}
	end
	return eventLooks
end

-- the experienced clubbers' looks the house's clubber guests wear (ServerScriptService.DalbitClub.ClubberLookData,
-- built by its ClubLooks.build): the guests' part of them (Clubbers.partition, past the C.ClubberDancerLooks
-- ClubLife's clubber dancers wear), found on first use; none where they are absent, and the guests then wear the
-- customers' looks
local clubberLooks, clubberBuild = nil, nil
local function clubberLookList()
	if clubberLooks == nil then
		local club = ServerScriptService:FindFirstChild("DalbitClub")
		local data = club and club:FindFirstChild("ClubberLookData")
		local looks = club and club:FindFirstChild("ClubLooks")
		local ok, d, l = false, nil, nil
		if data and looks then
			ok, d = pcall(require, data)
			if ok then
				ok, l = pcall(require, looks)
			end
		end
		clubberLooks = {}
		if ok and d and l then
			local _, guests = Clubbers.partition(d.LOOKS, C.ClubberDancerLooks)
			clubberLooks = guests
		end
		clubberBuild = if ok and l then l.build else nil
	end
	return clubberLooks
end

-- the sky's own night rule (ReplicatedStorage.DalbitSky.NightCount, b2's), found on first use; nil where it is absent,
-- and then it is never night
local nightCount, nightCountLooked = nil, false
local function nightRule()
	if not nightCountLooked then
		local sky = ReplicatedStorage:FindFirstChild("DalbitSky")
		local module = sky and sky:FindFirstChild("NightCount")
		if module then
			nightCountLooked = true
			local ok, m = pcall(require, module)
			nightCount = if ok then m else nil
		end
	end
	return nightCount
end

-- the seconds left of the sky's night now (Clubbers.nightLeft, by ReplicatedStorage.SkySync's clock attributes); nil
-- by day, or with no sky running
local function nightLeft()
	local sync = ReplicatedStorage:FindFirstChild("SkySync")
	if not sync then
		return nil
	end
	return Clubbers.nightLeft(nightRule(), sync:GetAttributes(), workspace:GetServerTimeNow(), Kit.Atmosphere)
end

-- a clubber party in the club stays through the night: its stay's deadline at least the night's end (Clubbers.stay)
local function clubberStay(p, now)
	if p.clubber and p.deadline then
		p.deadline = now + Clubbers.stay(p.deadline - now, nightLeft())
	end
end

-- The celebrity visits' helpers, values and the runtime's handle (Visit.handleFor), in one table: this script's top
-- level is near Luau's 200 locals
local Visit = {}

-- the celebrity visits' runtime (ServerScriptService.DalbitCeleb.Celeb), found on first use (Visit.module, once
-- Visit.looked); nil where it is absent, and then no visit comes in
local function celeb()
	if not Visit.looked then
		local folder = ServerScriptService:FindFirstChild("DalbitCeleb")
		local module = folder and folder:FindFirstChild("Celeb")
		if module and module:IsA("ModuleScript") then
			Visit.looked = true
			local ok, m = pcall(require, module)
			if not ok then
				warn("Life: the celebrity visits: " .. tostring(m))
			end
			Visit.module = if ok then m else nil
		end
	end
	return Visit.module
end
local CELEB = Kit.Celeb

-- hand a lift ticket back (the party is out, or gone): ticket.done for an arrival
local function finishArrival(p)
	local ticket = p.arrival
	p.arrival = nil
	if ticket then
		pcall(ticket.done)
	end
end

script.Destroying:Connect(function()
	alive = false
	for door in held do
		pcall(door.SetAttribute, door, "HoldOpen", nil)
	end
	for _, p in parties do
		Claims.releaseAll(p)
		for _, m in p.members do
			Claims.releaseAll(m)
		end
		finishArrival(p)
		if p.depart then
			pcall(p.depart.release)
		end
		-- a visit's party is gone with the house: the runtime frees its place under Overlap
		if p.visit and Visit.module then
			pcall(Visit.module.gone, p.visit)
		end
	end
	house:Destroy()
	config:Destroy()
	stats:Destroy()
	clubState:SetAttribute(EVENT.count, 0)
end)

-- ---------------------------------------------------------------- the Building's tables and doors
local groups, seatsByZone, seatsTotal, clubSeats, doors = {}, {}, 0, {}, {}
local doorVenue = {} -- venue -> true when it has swing doors
for _, venue in C.Doors do
	doorVenue[venue] = true
end

local function isClub(venue)
	local v = venue and C.Venues[venue]
	return v ~= nil and v.club == true
end

local function scan(b)
	groups = SeatGroups.scan(b, C)
	seatsByZone, seatsTotal, clubSeats, doors = {}, 0, {}, {}
	for _, g in groups do
		-- the private room a table stands in (Kit.Npc.PrivateRooms), for a whole celebrity group's room pair
		if g.zone == C.PrivateRooms.zone then
			local x, y = planOf(g.centre)
			g.room = HouseRules.roomAt({ x, y }, C.PrivateRooms.rooms)
		end
		seatsByZone[g.zone] = (seatsByZone[g.zone] or 0) + g.capacity
		seatsTotal += g.capacity
		if isClub(g.venue) then
			for _, s in g.seats do
				table.insert(clubSeats, s)
			end
		end
	end
	for name, venue in C.Doors do
		local d = b:FindFirstChild(name, true)
		if d then
			doors[d] = venue
		end
	end
end

-- ---------------------------------------------------------------- places from Plan
-- the club: its pit spots (shared with ClubLife), the DJ console the dancers face, and where a leaving party regroups:
-- inside the club's flush door, half an aisle into the vestibule (HouseRules.regroupSpot)
local spots = ClubSpots.spots(Plan, Kit.world, C)
-- the dancing spot sets, each { spots, key (a spot's key in Claims) }: the pit's, and the VIP floor's (ClubSpots.vipSpots,
-- the dance inlay's tile centres, shared with ClubLife's VIP dancers) for a VIP party (the club event's, a visit's);
-- and the VIP ledge's standing places beside the inlay for a visit's party (Kit.Celeb.ClubStands, Visit.clubSeek)
local PIT = { spots = spots, key = ClubSpots.key }
local VIP = { spots = ClubSpots.vipSpots(Plan, Kit.world), key = ClubSpots.vipKey }
Visit.STANDS = { spots = ClubSpots.vipSpots(Plan, Kit.world, CELEB.ClubStands.at), key = function(i)
	return CELEB.ClubStands.key .. i
end }
-- a guest's spot set: its own where its party gave it one (a visit's, Visit.clubSeek), else its party's
local function spotSet(p, r)
	return if r and r.spotSet then r.spotSet elseif p.vip then VIP else PIT
end
local dj = Plan.DJ_CLUB
local djAt = Kit.world((dj[1] + dj[3]) / 2, (dj[2] + dj[4]) / 2, Plan.Z_LOWER)
local regroupAt, regroupDir = HouseRules.regroupSpot(Plan, C.AisleGap)
-- where leaving parties wait in each floor's lift hall: spots per lift door (door i is car i's) from the hall's built
-- geometry (HouseRules.liftHall, the pieces Circulation.lobbyPieces lays out; HouseRules.lobbySpots, Kit.Npc.Waiting)
local lobbySpots = {}
for key in FLOORS do
	lobbySpots[key] = HouseRules.lobbySpots(HouseRules.liftHall(Plan, key, Kit, Lifts.doors(Plan), Lifts.at,
		Circulation.lobbyPieces), C.Waiting)
end
-- The car assigned to the parties' call at floor in dir (1 up, -1 down): its number (Kit.Lifts.Numbers, "1" to "6",
-- its door's index in Lifts.doors), or nil while none is. Lifts.assignedCar (brief 26) where the lifts have it.
local function assignedCar(floor: string, dir: number): string?
	return if Lifts.assignedCar then Lifts.assignedCar(floor, dir) else nil
end
-- the way a leaving party's call goes from floor (Lifts.depart's): toward the street where there is one, else down,
-- or up from the lowest floor
local function leaveDir(floor: string): number
	local to = C.StreetFloor
	if to and FLOORS[to] and to ~= floor then
		return if FLOORS[to].z > FLOORS[floor].z then 1 else -1
	end
	for _, f in FLOORS do
		if f.z < FLOORS[floor].z then
			return -1
		end
	end
	return 1
end
local CLUB_FLOOR = LOWER

-- the host's post (south of the desk, which stands against the core) and where an arriving party stops for its bow,
-- between the post and the core door the guests come out of (HouseRules.greetSpot); the host faces it
local hostPlan = HouseRules.post(Plan.HOST_DESK, "S", C.CounterGap).at
local greetAt, greetDir = HouseRules.greetSpot(Plan, hostPlan, C.GreetGap)

-- staff posts (Kit.Npc.Staff's post keys): beside a counter or desk (rect, side, gap), staff sharing one spread along
-- it, facing it unless toward says otherwise; floor: a key of Kit.Lifts.Floors
-- the core's north face east of the service lift's lower door, to half an aisle short of the fire stair's door (the
-- core's blank wall between them): the servers' stations there stand off the pickup in front of the service door
local serviceLift = { Plan.SVC_DOOR_LOWER[2], Plan.CORE[4], Plan.FIRE_DOOR_LOWER[1] - C.AisleGap, Plan.CORE[4] }
local serviceDoor = { Plan.SVC_DOOR_LOWER[1], Plan.CORE[4], Plan.SVC_DOOR_LOWER[2], Plan.CORE[4] }
local POSTS = {
	HostDesk = { rect = Plan.HOST_DESK, side = "S", gap = C.CounterGap, toward = greetAt, floor = MAIN },
	KitchenLine = { rect = Plan.KITCHEN_WEST, side = "E", gap = C.CounterGap, floor = MAIN },
	Pass = { rect = Plan.KITCHEN_PASS, side = "S", gap = C.CounterGap, floor = MAIN },
	GlassBar = { rect = Plan.BAR_COUNTER, side = "S", gap = C.CounterGap, floor = LOWER },
	UmbraBar = { rect = Plan.UMBRA_BAR, side = "N", gap = C.CounterGap, floor = LOWER },
	ServiceBar = { rect = Plan.SERVICE_BAR, side = "W", gap = C.CounterGap, floor = LOWER },
	HallDj = { at = Plan.DJ_SPOT, toward = Plan.DJ_FRONT, floor = MAIN },
	CoatCheck = { rect = Plan.COAT_CHECK, side = "N", gap = C.CounterGap, floor = LOWER },
	Podium = { rect = Plan.SECURITY_PODIUM, side = "W", gap = C.CounterGap, floor = LOWER },
	VipStand = { rect = Plan.VIP_HOST_STAND, side = "S", gap = C.CounterGap, floor = LOWER },
	-- the servers' stations: the pass's dining side upstairs, along the service lift east of its door downstairs
	Station = { rect = Plan.KITCHEN_PASS, side = "N", gap = C.AisleGap, floor = MAIN },
	ServiceLift = { rect = serviceLift, side = "N", gap = C.AisleGap, floor = LOWER },
}
-- the servers' pickups: the kitchen pass's dining side, in front of the lower service lift door
local PICKUPS = {
	Pass = { rect = Plan.KITCHEN_PASS, side = "N", gap = C.AisleGap, floor = MAIN },
	ServiceLift = { rect = serviceDoor, side = "N", gap = C.AisleGap, floor = LOWER },
	-- where a Lift job loads the service lift on 151: in front of its door on the core's west face, the kitchen side
	LiftLoad = { rect = { Plan.CORE[1], Plan.SVC_DOOR_MAIN[1], Plan.CORE[1], Plan.SVC_DOOR_MAIN[2] }, side = "W",
		gap = C.AisleGap, floor = MAIN },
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
	PICKUPS[bar.post] = { at = bar.pickup, toward = { (r[1] + r[3]) / 2, (r[2] + r[4]) / 2 }, floor = POSTS[bar.post].floor }
end

-- a post's place: { at (on the floor), face (the world point it faces), plan (its plan point) }; slot k of n along it.
-- On a side (spec.rect) it is the nearest spot along that side, StandRoom steps from the slot, with room for the path
-- agent (a 2 * AgentRadius box clear, so a walk from it finds a path; for a post at least AgentRadius off its side),
-- else with room for a body alone (StandRoom), else the slot as it is; never within StandRoom of a place given out
-- before on the same post key (taken: their plan points, the new one added)
local function place(spec, k, n, taken)
	local p = if spec.rect then HouseRules.post(spec.rect, spec.side, spec.gap, HouseRules.slot(k, n))
		else { at = spec.at, toward = spec.toward }
	local at = floorPoint(p.at, spec.floor)
	if spec.rect then
		local r = spec.rect
		local length = if spec.side == "N" or spec.side == "S" then r[3] - r[1] else r[4] - r[2]
		local step, base = C.StandRoom / length, HouseRules.slot(k, n)
		local function free(q)
			for _, t in taken or {} do
				if Vector2.new(q[1] - t[1], q[2] - t[2]).Magnitude < C.StandRoom then
					return false
				end
			end
			return true
		end
		-- a post nearer its side than the agent's radius (a work top's stand) never has the agent's room
		local rooms = if spec.gap >= C.AgentRadius then { 2 * C.AgentRadius, C.StandRoom } else { C.StandRoom }
		local found = false
		for _, room in rooms do
			for i = 0, math.floor(length / C.StandRoom) do
				for _, t in if i == 0 then { base } else { base + i * step, base - i * step } do
					if t >= 0 and t <= 1 then
						local q = HouseRules.post(r, spec.side, spec.gap, t)
						if free(q.at) then
							local qa = floorPoint(q.at, spec.floor)
							if NpcWalk.clear(qa, cfg, room) then
								p, at, found = q, qa, true
								break
							end
						end
					end
				end
				if found then
					break
				end
			end
			if found then
				break
			end
		end
	end
	if taken then
		table.insert(taken, p.at)
	end
	local toward = spec.toward or p.toward
	return { at = at, face = Kit.world(toward[1], toward[2], FLOORS[spec.floor].z), plan = p.at }
end

local hostPost = place(POSTS.HostDesk, 1, 1)

-- a visit's fans and photographer (49): their floor, the venue whose guests come up there (their itinerary), the
-- photographer's post beside the host desk and the way they all face: toward where the star stops for the host's bow
Visit.lobbyFloor = CELEB.LobbyFloor
Visit.lobbyVenue = nil
do
	local names = {}
	for name in C.Venues do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		if not Visit.lobbyVenue and C.Venues[name].arrive == Visit.lobbyFloor then
			Visit.lobbyVenue = name
		end
	end
end
Visit.photoPost = place({ rect = CELEB.PhotoPost.rect, side = CELEB.PhotoPost.side, gap = CELEB.PhotoPost.gap,
	toward = greetAt, floor = Visit.lobbyFloor }, 1, 1)
-- builder3's working service lift (ServerScriptService.DalbitLifts.ServiceLift), once it exists: its car takes a
-- loaded tray and reports it arrived (Kitchen.arrive); until then Kitchen's ride timer stands in
function Food.liftCar()
	if Food.liftModule == nil then
		local m = ServerScriptService.DalbitLifts:FindFirstChild("ServiceLift")
		local ok, lift = false, nil
		if m then
			ok, lift = pcall(require, m)
		end
		Food.liftModule = if ok and lift then lift else false
		if Food.liftModule then
			-- Arrived: a signal, or a BindableEvent's
			local arrived = Food.liftModule.Arrived
			pcall(function()
				(if typeof(arrived) == "Instance" then arrived.Event else arrived):Connect(function(id)
					local n = tonumber(id)
					if n then
						Kitchen.arrive(Food.kitchen, n, os.clock())
					end
				end)
			end)
		end
	end
	return Food.liftModule or nil
end
-- where a server stands at the service lift's door on floor (ServiceLift.stand): the 151 load point, the 150 pickup, the
-- 181 landing; without the car, the floor's own pickup (LiftLoad, ServiceLift), else its lift lobby's teleport spot
-- (Kit.Lifts.Floors), else nil
Food.STAND = { [MAIN] = PICKUPS.LiftLoad, [LOWER] = PICKUPS.ServiceLift }
function Food.landing(floor)
	if not Food.landings[floor] then
		local lift = Food.liftCar()
		local ok, at = false, nil
		if lift then
			ok, at = pcall(lift.stand, floor)
		end
		local own = Food.STAND[floor]
		Food.landings[floor] = if ok and at then at.Position elseif own then place(own, 1, 1).at
			else FLOORS[floor] and FLOORS[floor].teleport
	end
	return Food.landings[floor]
end
function Food.liftLoad()
	return Food.landing(MAIN)
end

-- the main lift core (the lobby and its door passage), where a player who steps out onto the hall gets a greeting
local coreMin, coreMax = box(Plan.CORE[1], Plan.CORE[2], FLOORS[MAIN].z, Plan.CORE[3], Plan.CORE[4],
	FLOORS[MAIN].z + Plan.LOBBY_H)

-- ---------------------------------------------------------------- bodies and animation
-- a body for look (a plain one named name when nil; built by build, HouseLooks.build when nil), counted in
-- NpcWalk.stats under group ("house" or "staff")
local function makeBody(look, name, group, build)
	local npc, err
	if look then
		npc, err = NpcBody.spawn(look, build or HouseLooks.build, cfg)
	else
		npc, err = NpcBody.spawn({ name = name }, function(l)
			return NpcLooks.plain(l.name)
		end, cfg)
	end
	if not npc then
		warn("Life: skipping " .. tostring(name) .. ": " .. tostring(err))
		return nil
	end
	CollectionService:AddTag(npc.model, C.Tag)
	npc.group = group
	npc.overlays = {}
	npc.wholeTracks = {}
	return npc
end

-- an upper-body animation over the base track (walk, idle or sit), loaded on first use; false when it has no id
local function overlayTrack(npc, name)
	local t = npc.overlays[name]
	if t == nil then
		t = NpcBody.loadTrack(npc.animator, C.Anim[name], Enum.AnimationPriority.Action, not C.Once[name]) or false
		npc.overlays[name] = t
	end
	return t or nil
end

-- plays name over the base (nil: none) at weight (0..1, whole where nil); a looping one already playing goes on, a
-- once-off one plays again
local function overlay(npc, name, weight)
	if npc.overlayName == name and not (name and C.Once[name]) then
		return
	end
	if npc.overlay then
		npc.overlay:Stop(C.Fade)
	end
	npc.overlay, npc.overlayName = nil, name
	local t = name and overlayTrack(npc, name)
	if t then
		t:Play(C.Fade, weight or 1)
		npc.overlay = t
	end
end

-- a whole-body loop played as the action (the hall DJ's, as Hina's)
local function wholeTrack(npc, name)
	local t = npc.wholeTracks[name]
	if t == nil then
		t = NpcBody.loadTrack(npc.animator, C.Anim[name], Enum.AnimationPriority.Action, true) or false
		npc.wholeTracks[name] = t
	end
	return t or nil
end

-- ---------------------------------------------------------------- doors and walking
-- the venues whose swing doors a walk from `from` to `to` passes (none within one venue)
local function doorVenues(from, to)
	if from == to then
		return nil
	end
	local out = nil
	if from and doorVenue[from] then
		out = out or {}
		out[from] = true
	end
	if to and doorVenue[to] then
		out = out or {}
		out[to] = true
	end
	return out
end

-- hold those venues' doors open now, and wait for any that was shut to swing open (its own SwingTime) and settle
local function holdDoors(venues)
	local wait = 0
	for door, venue in doors do
		if venues[venue] and door.Parent then
			if not door:GetAttribute("Open") then
				wait = math.max(wait, door:GetAttribute("SwingTime") or 0)
			end
			if not held[door] then
				held[door] = true
				door:SetAttribute("HoldOpen", true)
			end
		end
	end
	if wait > 0 then
		task.wait(wait + C.DoorSettle)
	end
end

-- walk opts without the party's handle: a try after the party's walk walks alone, with the same manners
local function alone(opts)
	return if opts and opts.party then { manners = opts.manners } else opts
end

-- walk r (a guest or a server) to goal, from the venue it is in (r.at) toward venue `to`, while keep() (when given)
-- says so, along path (a route's floor points to goal, Vector3s: FoodBus.route's, or a run of Food.followRoute's)
-- instead of a planned one when given, as NpcWalk.walkTo's kept waypoints (records with a Position, the walker's own
-- feet first, as a planned path's start, and goal last); true on
-- arrival, else false and why (NpcWalk.walkTo's reason, or the error). A walk that finds no path is tried again after
-- HouseRules.retryWait (BlockedTime, doubled each try) until StuckTime has passed: the navmesh may be rebuilding round
-- a door or a car that moved. Its caller sets it onto its place once after that, where it does. A walker already there
-- (standing within reach of goal, StandStep of its height) has arrived without a plan, as a plan from its goal can find
-- no path. One that found no path from a pocket narrower than the path agent (a chair's end against a rail) steps out
-- of it once (NpcWalk.roomNear, stepOff; counted as stepOuts) and plans again at once.
-- opts: NpcWalk.walkTo's (manners, party); a party's handle is for its first try only, the tries after it walk alone.
-- direct is NpcWalk.walkTo's: a straight walk where no path is found (a short way out of a narrow spot)
local function go(r, goal, reach, to, keep, opts, path, direct)
	local npc = r.npc
	if not npc.humanoid.SeatPart then
		local feet = npc.root.Position - Vector3.new(0, rootHeight(npc), 0)
		if (flat(feet) - flat(goal)).Magnitude <= reach and math.abs(feet.Y - goal.Y) <= C.StandStep then
			return true
		end
	end
	local venues = doorVenues(r.at, to)
	r.doorVenues, r.walking = venues, true
	if venues then
		holdDoors(venues)
	end
	npc.cfg = if C.NarrowVenues[r.at] or C.NarrowVenues[to] then narrowCfg else cfg
	local waypoints = nil
	if path then
		waypoints = { { Position = npc.root.Position - Vector3.new(0, rootHeight(npc), 0) } }
		for _, p in path do
			table.insert(waypoints, { Position = p })
		end
		if path[#path] ~= goal then
			table.insert(waypoints, { Position = goal })
		end
	end
	local since, tries, out = os.clock(), 0, false
	local ok, arrived, why
	while true do
		ok, arrived, why = pcall(NpcWalk.walkTo, npc, goal, reach, nil, waypoints, keep, direct, opts)
		tries += 1
		opts = alone(opts)
		if not ok or arrived or why ~= "NoPath" then
			break
		end
		if not out and alive and npc.model.Parent and (not keep or keep()) then
			out = true
			local room = NpcWalk.roomNear(npc)
			if room then
				NpcWalk.count("stepOuts", npc.group)
				NpcWalk.stepOff(npc, nil, room)
				continue
			end
		end
		local wait = HouseRules.retryWait(tries, os.clock() - since, C)
		if not wait or not alive or npc.model.Parent == nil or (keep and not keep()) then
			break
		end
		task.wait(wait)
	end
	npc.cfg = cfg
	r.walking, r.doorVenues = false, nil
	if not ok then
		warn("Life: " .. tostring(r.name) .. " could not walk: " .. tostring(arrived))
		return false, "error"
	end
	return arrived, why
end

-- r's body is lost: something other than this script holds or moves it (a set onto its place did not take, or it
-- keeps being moved off it); warned once. prune takes a lost guest out of its party and the house
local function lose(r, why)
	if r.lost then
		return
	end
	r.lost = true
	local p = r.npc.root.Position
	warn(string.format("Life: %s lost: %s (at %.0f,%.0f,%.0f, at %s)", tostring(r.name), why, p.X, p.Y, p.Z,
		tostring(r.at)))
end

-- whether r's body stands on feet (within SpotReach, flat): a set onto it took
local function placed(r, feet)
	return (flat(r.npc.root.Position) - flat(feet)).Magnitude <= C.SpotReach
end

-- set r onto feet (a floor point), facing toward when given: the reset, the only move without walking, made only
-- after a walk gave up (why, warned when given, with what: the want's purpose, e.g. "Post"); never into a lift car.
-- The warning gives plan x and y (from the root, to feet) and r.at, the last venue r walked into (nil before its
-- first walk ends). True when the body is there; one that is not is lost (lose)
local function setOnto(r, feet, toward, why, what)
	if why then
		local fx, fy = planOf(r.npc.root.Position)
		local tx, ty = planOf(feet)
		warn(string.format("Life: %s set onto its place (%s): %s (from plan %.1f,%.1f to plan %.1f,%.1f, last venue %s)",
			tostring(r.name), tostring(what), why, fx, fy, tx, ty, tostring(r.at)))
	end
	NpcWalk.setOnto(r.npc, feet, if toward then facing(feet, toward).Rotation else nil)
	if not placed(r, feet) then
		lose(r, "a set onto its place did not take")
		return false
	end
	return true
end

-- turn r where it stands to face a point
local function face(r, toward)
	local npc = r.npc
	local feet = npc.root.Position - Vector3.new(0, rootHeight(npc), 0)
	if (flat(toward) - flat(feet)).Magnitude > 1e-3 then
		npc.model:PivotTo(facing(feet, toward) + Vector3.new(0, rootHeight(npc), 0))
	end
end

-- off its seat (a club seat's claim, the guest's own, given up), stepping back to where it walked up from, as
-- ClubLife's sitters do
local function standUp(r)
	local npc = r.npc
	overlay(npc, nil)
	local seat = npc.humanoid.SeatPart
	-- a bench seat is left the way it was taken: along the bench to the seat it is taken from, once no one sits in the
	-- way (RegroupWait at most, else straight off it)
	local bench = seat and SeatGroups.bench(seat, cfg, NpcWalk.approaches)
	if bench then
		local stop = os.clock() + C.RegroupWait
		while not SeatGroups.clear(bench, npc.humanoid) and os.clock() < stop do
			task.wait(C.Tick)
		end
		if SeatGroups.clear(bench, npc.humanoid) and NpcWalk.slide(npc, seat, bench.from, bench.path) then
			seat = bench.from
		end
	end
	unseat(npc)
	if r.seat and r.clubSeat then
		Claims.release(r.seat, r)
	end
	r.seat, r.clubSeat = nil, false
	if seat and r.approach then
		-- off the furniture onto the floor, so the next path starts there (NpcWalk.stepOff)
		NpcWalk.stepOff(npc, seat, r.approach)
	end
	r.approach = nil
end

-- whether a partymate of r is still on its way to a seat further along a bench than seat, taken past it
local function behind(r, seat)
	for _, m in (r.party and r.party.members or {}) do
		local b = m ~= r and m.bench
		local w = m.want
		if b and b.seat ~= seat and table.find(b.path, seat) and w and w.kind == "Seat" and w.seat == b.seat
			and not w.done and m.npc and m.npc.humanoid.SeatPart ~= b.seat
		then
			return true
		end
	end
	return false
end

-- walk to one of seat's approaches (TargetTries of them) and sit from there; force: set onto the first approach (onto
-- the seat itself when it has none) when no walk got there; true when seated. A bench seat (SeatGroups.bench) is
-- taken from its bench's seat with a near approach and slid into (NpcWalk.slide). Before sitting it waits its turn
-- (RegroupWait at most): a seat on a partymate's way further in waits for that one to slide past, and a slide waits
-- for no one to sit on its way; a forced guest whose way is still taken is sat straight in.
local function takeSeat(r, seat, force, to, opts)
	local npc = r.npc
	if not seat.Parent then
		return false
	end
	local bench = SeatGroups.bench(seat, cfg, NpcWalk.approaches)
	r.bench = bench
	local first = if bench then bench.from else seat
	local points = if bench then bench.points else SeatGroups.approaches(seat, cfg, NpcWalk.approaches)
	local at = nil
	if not force then
		for k = 1, math.min(#points, C.TargetTries) do
			if go(r, points[k], C.SitReach, to, nil, opts) then
				at = points[k]
				break
			end
			opts = alone(opts)
		end
	end
	if not at then
		if not force then
			return false
		end
		at = points[1] or (first.Position - Vector3.new(0, first.Size.Y / 2, 0))
		setOnto(r, at, first.Position)
	end
	r.approach = at
	r.at = to
	-- sat from where it stands: within SitReach of the approach it got to
	if (flat(npc.root.Position) - flat(at)).Magnitude > C.SitReach then
		return false
	end
	local function blocked()
		return seat.Occupant ~= nil or (bench ~= nil and not SeatGroups.clear(bench, nil)) or behind(r, seat)
	end
	local stop = os.clock() + C.RegroupWait
	while blocked() and os.clock() < stop do
		task.wait(C.Tick)
	end
	if seat.Occupant then
		return false
	end
	if bench and not SeatGroups.clear(bench, nil) then
		if not force then
			return false
		end
		bench, first = nil, seat
	end
	sitDown(npc, first)
	task.wait(C.Tick)
	if npc.humanoid.SeatPart == first and (not bench or NpcWalk.slide(npc, first, seat, bench.path)) then
		r.seat = seat
		animate(npc)
		return true
	end
	unseat(npc)
	return false
end

-- a want's NpcWalk.walkTo opts: its manners and its party's walk handle
local function walkOpts(want)
	return { manners = want.manners, party = want.party }
end

-- a Walk want: { points (tried in order, TargetTries of them), reach, to (the venue it ends in), reset (set onto the
-- first point when no walk got there), face (a point to face on arrival), what (its purpose, named in a reset's
-- warning: Greet, Regroup, Spot, Gather, Board, Pickup, Post or Table), halt (the walk stops where it is once a newer
-- want replaces it, never reset then; a step of a Ride want halts with that want, its parent), path (a route's
-- waypoints to the first point: FoodBus.route), hops (the route's scripted points, FoodBus.route's: Food.followRoute),
-- manners (false: an exact move, NpcWalk.walkTo's), party (the party's walk handle, setWants')
-- a route with scripted steps (FoodBus.route's hops, 6b2's stepping stones): its walked runs as one NpcWalk path each
-- (go, along the run's points), each hop a scripted leg: the body's pivot moved every Heartbeat along the straight
-- line from where it stands to the hop point, height included (a riser or a stone is climbed, never jumped), over the
-- time a stroll takes there (its length / C.WalkSpeed), facing the way it goes, its velocity the stroll's, then set
-- exactly onto the hop point (NpcWalk.setOnto); true at its end, else false and why as go's (a walk that failed, or
-- "Halted" once keep(), asked every frame of a leg, says no: the body stays where it is)
function Food.followRoute(r, points, hops, keep)
	local run = {}
	local function walkRun()
		if #run == 0 then
			return true, nil
		end
		local goal = run[#run]
		local ok, why = go(r, goal, C.SpotReach, nil, keep, nil, if #run > 1 then table.clone(run) else nil)
		table.clear(run)
		return ok, why
	end
	for i, p in points do
		if hops[i] then
			local ok, why = walkRun()
			if not ok then
				return false, why
			end
			local npc = r.npc
			local up = Vector3.new(0, rootHeight(npc), 0)
			local feet = npc.root.Position - up
			local leg = p - feet
			local turn = if (flat(p) - flat(feet)).Magnitude > 1e-3 then facing(feet, p).Rotation
				else npc.root.CFrame.Rotation
			local span = leg.Magnitude / C.WalkSpeed
			local heartbeat = game:GetService("RunService").Heartbeat
			local still = Vector3.zero
			NpcBody.unseat(npc)
			local t = 0
			while t < span do
				t += heartbeat:Wait()
				if keep and not keep() then
					npc.root.AssemblyLinearVelocity = still
					return false, "Halted"
				end
				npc.model:PivotTo(turn + feet + leg * math.min(t / span, 1) + up)
				npc.root.AssemblyLinearVelocity = leg / span
			end
			NpcWalk.setOnto(npc, p, turn)
			npc.root.AssemblyLinearVelocity = still
		else
			table.insert(run, p)
		end
	end
	return walkRun()
end

local function walkWant(r, want)
	local ok, why = false, nil
	local keep = if want.halt then function()
		return r.want == (want.parent or want)
	end else nil
	local opts = walkOpts(want)
	local path = want.path
	if path and want.hops and next(want.hops) then
		-- a route with scripted steps is followed first; the walk goes on from its end to the first point
		ok, why = Food.followRoute(r, path, want.hops, keep)
		path = nil
	end
	for k = 1, if why == "Halted" then 0 else math.min(#want.points, C.TargetTries) do
		ok, why = go(r, want.points[k], want.reach, want.to, keep, opts, if k == 1 then path else nil)
		if ok or why == "Halted" then
			break
		end
		opts = alone(opts)
	end
	if why == "Halted" then
		if want.what == "Board" and tracing() then
			local x, y = planOf(r.npc.root.Position)
			local tx, ty = planOf(want.points[1])
			print(string.format("Life: %s's Board walk halted at plan %.1f,%.1f (to plan %.1f,%.1f)", tostring(r.name),
				x, y, tx, ty))
		end
		return false
	end
	if not ok and want.reset and want.points[1] then
		ok = setOnto(r, want.points[1], want.face, why, want.what)
	end
	if ok then
		r.at = want.to
		if want.face then
			face(r, want.face)
		end
	end
	return ok
end

-- ---------------------------------------------------------------- the club
local function spotClear(set, i, roots)
	for _, root in roots do
		if (flat(root.Position) - flat(set.spots[i])).Magnitude < C.SpotSpacing / 2 then
			return false
		end
	end
	return true
end

-- the free spots of a set (the pit's when none is given): unclaimed, no player standing on them
local function freeSpots(set)
	set = set or PIT
	local roots, out = NpcWalk.playerRoots(), {}
	for i in set.spots do
		if Claims.isFree(set.key(i)) and spotClear(set, i, roots) then
			table.insert(out, i)
		end
	end
	return out
end

-- take one of free (removed from it) at random; a clubber's from those nearest the booth (PIT_NEAR) when one is free
local PIT_NEAR = ClubSpots.nearBooth(Plan, C, C.ClubberBooth)
local function takeSpot(free, clubber)
	local choices = if clubber then Clubbers.prefer(free, PIT_NEAR) else free
	local i = choices[rng:NextInteger(1, #choices)]
	table.remove(free, table.find(free, i) :: number)
	return i
end

local function releaseSpot(r)
	if r.spot then
		Claims.release(spotSet(r.party, r).key(r.spot), r.party)
		r.spot = nil
	end
end

-- dance on r.spot facing the DJ for duration (held while the club event is on), or until its want changes: a move
-- every MoveChange seconds. Pushed
-- SpotReach off its spot it shuffles back after SettleTime, dancing; pushed off the floor's reach (further than
-- WalkBackReach), or not back by DriftTimeout, it stops dancing and walks back on the navmesh (NpcWalk.walkBack, set onto
-- the spot only when stuck, the reason warned), as ClubLife's dancers do, at most once every BlockedTime
-- (HouseRules.walkBack). A walk back that gives up again under StuckTime after the last set onto the spot
-- (HouseRules.lostOnReset), or a set that did not take, leaves it lost (lose), and it stops
local function dance(r, duration, want)
	local npc = r.npc
	local h = npc.humanoid
	local spot = spotSet(r.party, r).spots[r.spot]
	hold(npc, false)
	h.AutoRotate = false
	npc.align.CFrame = (facing(spot, djAt) * CFrame.Angles(0, math.rad(rng:NextNumber(-C.FaceJitter, C.FaceJitter)), 0))
		.Rotation
	npc.align.Enabled = true
	local stop, nextMove, offSince, holding = os.clock() + duration, 0, nil, false
	local backAt, setAt = -math.huge, -math.huge
	while (os.clock() < stop or eventOn) and r.want == want and alive and not r.dead and not r.lost and npc.model.Parent do
		-- the club event holds the stint; when it ends the stint runs on part-way through a new one, so the guests
		-- leave the floor one at a time
		if eventOn then
			holding = true
		elseif holding then
			holding = false
			stop = math.max(stop, os.clock() + rng:NextNumber(C.StartMin, C.ClubDanceTime[2]))
		end
		if os.clock() >= nextMove then
			local names = r.danceNames
			local t = if #names > 0 then r.dances[names[rng:NextInteger(1, #names)]] else nil
			setAction(npc, t)
			if t then
				t:AdjustSpeed(rng:NextNumber(C.DanceSpeed[1], C.DanceSpeed[2]))
			end
			nextMove = os.clock() + rng:NextNumber(C.MoveChange[1], C.MoveChange[2])
		end
		local off, now = (flat(npc.root.Position) - flat(spot)).Magnitude, os.clock()
		if HouseRules.walkBack(off, if offSince then now - offSince else nil, now - backAt, C) then
			offSince = nil
			setAction(npc, nil)
			local arrived, why = NpcWalk.walkBack(npc, spot, C.SpotReach, npc.align.CFrame.Rotation)
			backAt = os.clock()
			if not arrived then
				if HouseRules.lostOnReset(backAt - setAt, C) then
					lose(r, "its walk back gave up again soon after it was set onto its spot: " .. tostring(why))
					break
				end
				setAt = backAt
				warn("Life: " .. tostring(r.name) .. " set onto its spot: " .. tostring(why))
				if not placed(r, spot) then
					lose(r, "a set onto its spot did not take")
					break
				end
			end
			nextMove = 0
		elseif off > C.SpotReach then
			offSince = offSince or now
			if now - offSince >= C.SettleTime then
				h:MoveTo(spot)
			end
		elseif offSince then
			offSince = nil
			h:MoveTo(npc.root.Position)
		end
		animate(npc)
		task.wait(C.Tick)
	end
	h:MoveTo(npc.root.Position)
	npc.align.Enabled = false
	h.AutoRotate = true
	setAction(npc, nil)
end

-- sit at a free ECLIPSE seat (a random one of the nearest SeatChoice, TargetTries of them) for ClubSitTime, or until
-- its want changes or the club event starts. The seat is claimed by the guest itself, so a seat a party-mate holds is never taken or freed.
local function clubSit(r, want)
	local pos = r.npc.root.Position
	local candidates = {}
	for _, s in clubSeats do
		if Claims.isFree(s) and not s.Occupant and not s.Disabled and s.Parent then
			table.insert(candidates, s)
		end
	end
	table.sort(candidates, function(a, b)
		return (a.Position - pos).Magnitude < (b.Position - pos).Magnitude
	end)
	local tries = 0
	while #candidates > 0 and tries < C.TargetTries and r.want == want do
		tries += 1
		local seat = table.remove(candidates, rng:NextInteger(1, math.min(C.SeatChoice, #candidates)))
		if Claims.isFree(seat) and not seat.Occupant and Claims.claim(seat, r) then
			if takeSeat(r, seat, false, r.at) then
				r.clubSeat = true
				local stop = os.clock() + rng:NextNumber(C.ClubSitTime[1], C.ClubSitTime[2])
				while os.clock() < stop and r.want == want and r.npc.humanoid.SeatPart and not eventOn do
					task.wait(C.Tick)
					animate(r.npc)
				end
				standUp(r)
				return
			end
			Claims.release(seat, r)
		end
	end
end

-- a guest's evening in the club until its want changes: dance, now and then sit (never while the club event is on),
-- dance again
local function clubCycle(r, want)
	local npc = r.npc
	if not r.dances then
		r.dances = NpcBody.loadSet(npc, C.Dances, Enum.AnimationPriority.Action, true)
		r.danceNames = {}
		for _, name in C.Dances do
			if r.dances[name] then
				table.insert(r.danceNames, name)
			end
		end
	end
	while r.want == want and alive and not r.dead and not r.lost and npc.model.Parent do
		if not r.spot then
			local set = spotSet(r.party, r)
			if r.party.visit then
				-- a visit's dancer (back from a walk away, or between stints) takes the best place free now: a VIP tile,
				-- else a standing place, else the pit (Visit.clubRoom); with none it keeps its set and waits
				local room, sets = Visit.clubRoom({ r })
				set = if room then sets[room[1]] else set
				r.spotSet = set
			end
			local free = freeSpots(set)
			if #free == 0 then
				-- no spot to be had: wait where it stands, then try again
				task.wait(C.BlockedTime)
				continue
			end
			local i = free[rng:NextInteger(1, #free)]
			Claims.claim(set.key(i), r.party)
			r.spot = i
			local arrived, why = go(r, set.spots[i], C.SpotReach, r.at)
			if not arrived and not setOnto(r, set.spots[i], djAt, why, "Spot") then
				break
			end
		end
		dance(r, rng:NextNumber(C.ClubDanceTime[1], C.ClubDanceTime[2]), want)
		releaseSpot(r)
		if r.want == want and not eventOn and rng:NextNumber() < C.ClubSitChance then
			clubSit(r, want)
		end
	end
	releaseSpot(r)
end

-- ---------------------------------------------------------------- walkers
-- a Follow want (a visit's bodyguard while its leader walks, decision 48): { leader (the member it guards), slot (its
-- place among the guards), final (a Walk want, or nil) }. Each Tick it walks straight to its diamond point off the
-- leader's feet and heading (Celeb.follow; the leader's own path leads it), until the leader's walk then is over (its
-- want done or replaced, or the leader gone); then on to final (its stand at the table), else it stops where it is
function Visit.followWant(r, want)
	local leader, npc = want.leader, r.npc
	local cm, visit = celeb(), r.party.visit
	local leaderWant = leader.want
	-- unheld and owned by the server, as a dancer's walk is: this walk drives the humanoid itself
	hold(npc, false)
	while cm and visit and r.want == want and alive and not r.dead and npc.model.Parent do
		local lnpc = leader.npc
		if leader.dead or not lnpc or not lnpc.model.Parent or leader.want ~= leaderWant
			or (leaderWant and leaderWant.done) then
			break
		end
		local root = lnpc.root
		local feet = root.Position - Vector3.new(0, rootHeight(lnpc), 0)
		local x, y, z = planOf(feet)
		local look = root.CFrame.LookVector
		local pt = cm.follow(visit, want.slot, { x, y }, { look:Dot(EAST), look:Dot(NORTH) })
		npc.humanoid:MoveTo(Kit.world(pt[1], pt[2], z))
		animate(npc)
		task.wait(C.Tick)
	end
	npc.humanoid:MoveTo(npc.root.Position)
	if r.want ~= want then
		return false
	end
	if want.final then
		return walkWant(r, want.final)
	end
	return true
end

-- A Ride want (a ride-along server, Staff's Riding, and its way home): { from, to (Kit.Lifts floor keys), ticket (the
-- tray's Kitchen ticket id going up with a tray; nil going up for a bill and going home), landing (first the walk to the
-- landing on from: going up for a bill), home (going home: first the walk to the landing on from, last the walk to its
-- post) }. Food.ride is the one riding step: a rider ticket on the service car (Lifts.depart with
-- Kit.Lifts.Service.Bank, one spot), the walk aboard, the tray let onto the car (Food.rideLoad; kitchenStep loads it
-- during the boarding hold), the doors closed, the ride, the step out at the exits. With no ticket (a floor not live, no
-- spot, a timeout, a boarding walk the hold ran out on) or no landing, the rider is set onto the landing on to and
-- the tray rides alone. True when r stands on to (going home: at its post)
function Food.ride(r, want)
	local from, to = want.from, want.to
	local function keep()
		return alive and r.want == want and r.npc.model.Parent ~= nil
	end
	if (want.home or want.landing) and from then
		local landing = Food.landing(from)
		local path, hops = FoodBus.route(from, r.npc, r.npc.root.Position, landing)
		walkWant(r, { kind = "Walk", points = { landing }, reach = C.SpotReach, reset = true, what = "Landing",
			halt = true, parent = want, path = path, hops = hops })
	end
	if not keep() then
		return false
	end
	local ticket, rode = nil, false
	if from and from ~= to and Food.SERVICE[from] and Food.SERVICE[to] then
		local ok, res = pcall(Lifts.depart, from, 1, C.LiftWait, to, Kit.Lifts.Service.Bank)
		if not ok then
			warn("Life: " .. tostring(r.name) .. " could not call the service lift: " .. tostring(res))
		end
		ticket = if ok then res else nil
	end
	if ticket and (#ticket.spots == 0 or not keep()) then
		pcall(ticket.release)
		ticket = nil
	end
	if ticket then
		local spot = ticket.spots[1]
		go(r, snap(spot.Position), C.SpotReach, nil, function()
			return keep() and ticket.holding()
		end)
		if ticket.aboard(r.npc.root.Position) then
			-- aboard: the tray goes on during the hold, then the doors close on both
			if want.ticket and Food.toLoad[want.ticket] then
				Food.rideLoad[want.ticket] = true
			end
			-- toLoad clears once it is on, or once the ride timer arrived it without the car
			while keep() and ticket.holding() and want.ticket and Food.toLoad[want.ticket] do
				task.wait(C.Tick)
			end
			pcall(ticket.close)
			local ok, landed = pcall(ticket.landed, C.LiftWait)
			rode = ok and landed == true
			local exit = rode and ticket.exits[1]
			if exit then
				local feet = snap(exit.Position)
				go(r, feet, C.SpotReach, nil, ticket.exiting)
				if ticket.aboard(r.npc.root.Position) then
					setOnto(r, feet, exit.Position + exit.LookVector, "still in the service car as it stopped waiting",
						"Exit")
				end
			end
			pcall(ticket.out)
		else
			pcall(ticket.release)
		end
	end
	if want.ticket and Food.toLoad[want.ticket] then
		Food.rideLoad[want.ticket] = true -- not loaded yet: it rides without its server
	end
	if not rode then
		-- the fallback only (no rider ticket, or no landing at to): set onto the landing's pickup in front of the service
		-- door (ServiceLift.stand), never inside the car, which lands shut and opens after the riders it carries are
		-- moved (Kit.Lifts.SettleHold); the rider waits there in Riding till the car's Arrived (or the ride timer)
		local landing = Food.landing(to)
		if not landing then
			warn("Life: " .. tostring(r.name) .. " has no landing on " .. tostring(to))
			return false
		end
		if not setOnto(r, landing, nil, "no ride on the service lift", "Ride") then
			return false
		end
	end
	if want.home then
		return walkWant(r, { kind = "Walk", points = { r.post.at }, reach = C.SpotReach, reset = true, face = r.post.face,
			what = "Post", halt = true, parent = want })
	end
	return true
end

-- a want: { kind = "Walk" (walkWant), "Seat" ({ seat, force, to }), "Club", "Follow" (Visit.followWant), "Ride"
-- (Food.ride) or "Stand" (stay where it is: a guest with no spot in its lift, or aboard as the doors close), epoch (the
-- party's walk it belongs to), stand (once there it stands in its role's Work: a visit's guard at the table, its fans
-- at the lobby) }; the walker sets done, ok and at (when it ended) on it
local function runWant(r, want)
	if r.npc.humanoid.SeatPart or r.seat then
		standUp(r)
	end
	if want.kind == "Walk" then
		return walkWant(r, want)
	elseif want.kind == "Follow" then
		return Visit.followWant(r, want)
	elseif want.kind == "Ride" then
		return Food.ride(r, want)
	elseif want.kind == "Seat" then
		return takeSeat(r, want.seat, want.force, want.to, walkOpts(want))
	elseif want.kind == "Club" then
		clubCycle(r, want)
		return true
	elseif want.kind == "Stand" then
		return true
	end
	return false
end

-- one thread per NPC: it carries out its newest want, one at a time, and idles between (idle(r), every Tick)
local function walkerLoop(r, idle)
	while alive and not r.dead and r.npc.model.Parent do
		local want = r.want
		if r.lent then
			task.wait(C.Tick) -- lent to the club (Visit.lend): its wants wait till it is back
		elseif want and not want.started then
			want.started = true
			local ok, res = pcall(runWant, r, want)
			if not ok then
				warn("Life: " .. tostring(r.name) .. ": " .. tostring(res))
			end
			want.ok, want.at, want.done = ok and res == true, os.clock(), true
		else
			local ok, err = pcall(idle, r)
			if not ok then
				warn("Life: " .. tostring(r.name) .. ": " .. tostring(err))
			end
			task.wait(C.Tick)
		end
	end
end

-- a celebrity visit's leader: the first member still in it who is no bodyguard (a star, or a VIP)
function Visit.leaderOf(p)
	for _, m in p.members do
		if not m.guard and not m.dead then
			return m
		end
	end
	return nil
end

-- a visit's bodyguard standing at its post (w, a done stand want) as a player comes near: a short sidestep towards the
-- player's line to the star (Celeb.sidestep, never nearer the player than its clear), GuardScan, a hold, and back to
-- the post (Kit.Celeb.Sidestep); true while it is stepping or back from it
function Visit.guardStep(m, w)
	local S, npc, now = CELEB.Sidestep, m.npc, os.clock()
	if m.stepBack then
		if now >= m.stepBack then
			m.stepBack = nil
			npc.humanoid:MoveTo(w.points[1])
		end
		return true
	end
	local cm, leader = celeb(), Visit.leaderOf(m.party)
	if now < (m.nextStep or 0) or not (cm and w.points and w.points[1] and leader and leader.npc) then
		return false
	end
	local px, py, pz = planOf(w.points[1])
	local sx, sy = planOf(leader.npc.root.Position)
	for _, player in Players:GetPlayers() do
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if r then
			local x, y = planOf(r.Position)
			local at = cm.sidestep({ px, py }, { sx, sy }, { x, y })
			if at then
				npc.humanoid:MoveTo(Kit.world(at[1], at[2], pz))
				overlay(npc, S.anim)
				m.stepBack, m.nextStep = now + S.hold, now + S.gap
				return true
			end
		end
	end
	return false
end

-- a seated guest's activity (Machine.activity) over the sit while its party is seated; a visit's member standing in
-- its place (a want with stand, done) its role's Work by turns (Kit.Celeb.Work), a bodyguard's sidestep first
-- (Visit.guardStep); one with a walk animation (Kit.Celeb.WalkAnims: the manager's tablet) plays it while up; else none,
-- once a once-off gesture is over
local function guestIdle(m)
	local npc, p = m.npc, m.party
	local w = m.want
	if m.guard and w and w.stand and w.done and w.kind == "Walk" and Machine.seated(p) and Visit.guardStep(m, w) then
		animate(npc)
	elseif npc.humanoid.SeatPart and Machine.seated(p) then
		if os.clock() >= (m.nextActivity or 0) then
			local a = Machine.activity(p, C, rng)
			local fed = if p.grillKey and FoodBus.hasFood then FoodBus.hasFood(p.grillKey) else p.fed
			local anim = a.anim
			if anim == "Eat" and FoodBus.hasFood and not fed then
				anim = C.NoFoodAnim
			elseif anim == "Eat" and not m.firstBite then
				m.firstBite = true
				anim = C.FirstBite
			elseif anim == "Eat" then
				anim = C.FedEat[rng:NextInteger(1, #C.FedEat)]
			end
			overlay(npc, anim)
			m.nextActivity = os.clock() + a.duration
		end
	elseif m.work and w and w.stand and w.done then
		if os.clock() >= (m.nextActivity or 0) then
			overlay(npc, Machine.pick(m.work.anims, rng))
			m.nextActivity = os.clock() + rng:NextNumber(m.work.gap[1], m.work.gap[2])
		end
	elseif m.walkAnim and not npc.humanoid.SeatPart then
		overlay(npc, m.walkAnim)
	elseif npc.overlayName and not (C.Once[npc.overlayName] and npc.overlay and npc.overlay.IsPlaying) then
		overlay(npc, nil)
	end
	animate(npc)
end

local function animateOnly(r)
	animate(r.npc)
end

-- ---------------------------------------------------------------- guests and parties
-- the street's hand-off (ServerScriptService.<Kit.Npc.StreetScripts>.StreetGuests, 5o's), or nil where the street
-- does not run
local function streetGuests()
	local folder = ServerScriptService:FindFirstChild(C.StreetScripts)
	local module = folder and folder:FindFirstChild("StreetGuests")
	if not module then
		return nil
	end
	local ok, guests = pcall(require, module)
	return if ok then guests else nil
end

-- hand a guest's body to the street (its car open at the street floor): the street walks it off and removes it out of
-- sight; here the guest is done (despawn then frees its claims and look, and leaves the body alone)
local function handOver(m, guests): boolean
	local npc = m.npc
	if m.dead or not npc or not npc.model.Parent then
		return false
	end
	m.dead = true
	m.npc = nil
	overlay(npc, nil)
	setAction(npc, nil)
	guests.hand(npc)
	return true
end

-- a diner's held glass or food goes back to the table (ServerScriptService.DalbitFood.Eat.drop, where it runs)
function Food.eatDrop(m)
	local food = ServerScriptService:FindFirstChild("DalbitFood")
	local module = food and food:FindFirstChild("Eat")
	if module and m.npc then
		pcall(function()
			require(module).drop(m.npc.model)
		end)
	end
end

local function despawn(m)
	m.dead = true
	Claims.releaseAll(m)
	if m.npc then
		Food.eatDrop(m)
		m.npc.model:Destroy()
	end
	if m.lookIndex then
		local left = (m.lookUse[m.lookIndex] or 0) - 1
		m.lookUse[m.lookIndex] = if left > 0 then left else nil
		m.lookIndex = nil
	end
end

-- a guest's thread: build, wait for its place (the lift's or its seat's), enter, then walk its wants
local function guestMain(m)
	local npc = makeBody(m.look, m.name, "house", if m.clubber then clubberBuild else nil)
	if not npc then
		m.failed = "no body built"
		return
	end
	-- a clubber's moves are weighted by it (b1's ClubDance)
	npc.clubber = m.clubber == true
	if m.dead or not alive then
		npc.model:Destroy()
		return
	end
	m.npc = npc
	m.built = true
	while alive and not m.dead and not m.enterAt do
		task.wait(C.Tick)
	end
	if m.dead or not alive then
		npc.model:Destroy()
		return
	end
	local ok, err = pcall(NpcBody.enter, npc, m.enterAt, house)
	if not ok then
		warn("Life: " .. tostring(m.name) .. " could not enter: " .. tostring(err))
		m.failed = "could not enter"
		npc.model:Destroy()
		return
	end
	-- its base track before it counts as entered: an arrival's doors open only once every guest stands in the car idling
	animate(npc)
	m.entered = true
	walkerLoop(m, guestIdle)
end

-- guestMain in a pcall: a guest whose thread errors fails, so its party never waits on it
local function guestThread(m)
	local ok, err = pcall(guestMain, m)
	if not ok then
		warn("Life: " .. tostring(m.name) .. ": " .. tostring(err))
		m.failed = "its thread failed"
	end
end

-- the event looks (indices in EventLooks.LOOKS) ClubLife's VIP dancers wear now: look index -> how many (they set
-- Kit.Npc.VipLookAttribute on their models; read at each new party, as they may spawn after this script starts)
local function vipWorn()
	local out = {}
	local crowd = workspace:FindFirstChild(C.CrowdFolder)
	if crowd then
		for _, model in crowd:GetChildren() do
			local k = model:GetAttribute(C.VipLookAttribute)
			if type(k) == "number" then
				out[k] = (out[k] or 0) + 1
			end
		end
	end
	return out
end

-- a celebrity visit's party losing members or leaving the house other than by its walk out: warned, with why (its
-- slot under Kit.Celeb.Overlap is freed where the party is removed: removeParty's Celeb.gone)
function Visit.loss(p, why)
	if p.visit then
		warn("Life: celebrity visit " .. tostring(p.visit.act) .. " (party " .. p.id .. "): " .. why)
	end
end

-- a party whose people are given, not drawn (a celebrity visit's, or its fans and photographer: a.starParty, the party
-- they go with, HouseRules.fansOf), each member from a.members' { look, role, star, guard, work, walkAnim, post }. A
-- visit's party (a, the visit's record itself) counts a.size toward the ceiling, sits its first a.seated in a.zones,
-- is kept (never a leaver) and dances in ECLIPSE on the VIP floor first (Visit.clubSeek); its fans' party counts nowhere (lobby) and goes
-- with its star party
function Visit.newFixedParty(a, now)
	local star = HouseRules.fansOf(a)
	local p = Machine.new(nextId, if star then #a.members else a.seated, a.itinerary, now, C)
	p.members, p.epoch, p.event, p.vip = {}, 0, false, star == nil
	if star then
		p.lobby, p.starParty = true, star
	else
		p.size, p.seated, p.zones, p.keep, p.visit = a.size, a.seated, a.zones, true, a
	end
	for k, c in a.members do
		table.insert(p.members, { party = p, look = c.look, name = c.look.name, role = c.role, star = c.star,
			guard = c.guard == true, work = c.work, walkAnim = c.walkAnim, post = c.post, index = k })
	end
	partySet[p] = true
	table.insert(parties, p)
	return p
end

-- a new party in the house's books; event, one of the club event's dancers (its looks EventLooks', the customers'
-- HouseLooks.CUSTOMERS; each pool with its own wear counts, the least-worn look taken: HouseRules.takeLook); a party
-- with its people given (a.members) is Visit.newFixedParty's
local function newParty(a, now, event)
	nextId += 1
	if a.members then
		return Visit.newFixedParty(a, now)
	end
	local p = Machine.new(nextId, a.size, a.itinerary, now, C)
	p.members, p.epoch, p.event, p.vip = {}, 0, event == true, a.vip == true
	-- the experienced clubbers (Population's clubber parties, and UMBRA's few: Clubbers.umbraClubber per guest) wear
	-- the guests' part of ClubberLookData's looks, with their own wear counts
	local clubberPool = if event then {} else clubberLookList()
	p.clubber = a.clubber == true and #clubberPool > 0
	local clubberNear = {}
	local pool = if event then eventLookList() else HouseLooks.CUSTOMERS
	local uses = if event then eventUses else lookUses
	-- the looks of this pool worn in the party's first venue now: a look worn again goes to another venue while one is
	-- left
	local near = {}
	-- an event dancer counts ClubLife's VIP dancers' looks as worn, and a VIP party also as near (the same floor)
	local worn = if event then vipWorn() else {}
	local pick = if next(worn) then HouseRules.addWorn(uses, worn) else uses
	if p.vip then
		for k in worn do
			near[k] = 1
		end
	end
	for _, other in parties do
		if other.state ~= "Gone" and Machine.venue(other) == a.itinerary[1] then
			for _, m in other.members do
				if m.lookIndex and m.lookUse == uses and not m.dead then
					near[m.lookIndex] = 1
				end
			end
		end
	end
	if #clubberPool > 0 then
		for _, other in parties do
			if other.state ~= "Gone" and Machine.venue(other) == a.itinerary[1] then
				for _, m in other.members do
					if m.lookIndex and m.lookUse == clubberUses and not m.dead then
						clubberNear[m.lookIndex] = 1
					end
				end
			end
		end
	end
	for i = 1, a.size do
		if #clubberPool > 0 and (p.clubber or Clubbers.umbraClubber(a.itinerary, rng:NextNumber(), C.ClubberUmbra)) then
			local k = HouseRules.takeLook(#clubberPool, clubberUses, rng, clubberNear) :: number
			clubberUses[k] = (clubberUses[k] or 0) + 1
			clubberNear[k] = 1
			local look = clubberPool[k]
			table.insert(p.members, { party = p, look = look, lookIndex = k, lookUse = clubberUses, clubber = true,
				name = look.name })
			continue
		end
		local k = HouseRules.takeLook(#pool, pick, rng, near)
		if k then
			uses[k] = (uses[k] or 0) + 1
			if pick ~= uses then
				pick[k] = (pick[k] or 0) + 1
			end
			near[k] = 1
		end
		local look = k and pool[k]
		table.insert(p.members, { party = p, look = look, lookIndex = k, lookUse = uses,
			name = if look then look.name else "Guest" .. nextId .. "_" .. i })
	end
	partySet[p] = true
	table.insert(parties, p)
	return p
end

-- the service lift's floors (Kit.Lifts.Service.Floors) that Kit.Lifts.Floors knows, by key
Food.SERVICE = {}
for _, key in Kit.Lifts.Service.Floors do
	Food.SERVICE[key] = FLOORS[key]
end
-- the floor a seat group's food rides the service lift to, the service floor nearest its height (Kitchen's floor: nil
-- on the main floor, the kitchen's)
function Food.foodFloor(g)
	local _, _, z = planOf(g.centre)
	local key = HouseRules.floorAt(z, Food.SERVICE)
	return if key ~= MAIN then key else nil
end
-- the Kit.Lifts floor nearest a world point's height
function Food.floorAt(p)
	local _, _, z = planOf(p)
	return HouseRules.floorAt(z, FLOORS)
end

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
	local items = Kitchen.partyOrder(Food.FOOD, p.size, rng)
	if not p.grillKey then
		items.MeatSet = nil
		if next(items) == nil then
			items.Drink = math.ceil(Food.FOOD.PartyOrder.Drink.perGuest * p.size)
		end
	end
	return { owner = p, key = p.grillKey or placeKey or g.key, zone = p.area, floor = Food.foodFloor(g), items = items,
		place = Food.barPlace(place) }
end

-- a seated party's order to the kitchen
Food.orderFood = function(p, now)
	local spec = Food.foodSpec(p)
	if spec then
		Kitchen.order(Food.kitchen, spec, now)
	end
end

-- the party leaves the house's books: claims, jobs, the host's queue and its lift tickets (an arrival's, or a hold on a
-- car it was boarding); its guests go too unless a lift takes them
local function removeParty(p, keepGuests)
	if not partySet[p] then
		return
	end
	partySet[p] = nil
	local i = table.find(parties, p)
	if i then
		table.remove(parties, i)
	end
	Claims.releaseAll(p)
	Service.drop(q, p)
	Kitchen.drop(Food.kitchen, p)
	Staff.leave(host.m, p)
	finishArrival(p)
	if p.depart then
		pcall(p.depart.release)
		p.depart = nil
	end
	if p.state ~= "Gone" then
		Visit.loss(p, "removed from the house in " .. p.state)
	end
	local cm = p.visit and celeb()
	if cm then
		local ok, err = pcall(cm.gone, p.visit)
		if not ok then
			warn("Life: party " .. p.id .. "'s visit: " .. tostring(err))
		end
	end
	if not keepGuests then
		for _, m in p.members do
			despawn(m)
		end
	end
end

-- a new walk for every guest: make(m, k) gives guest k's want. together: the party walks it together, in formation
-- (brief 24 item 7, NpcWalk.party; the first member walking with manners leads, the party's id seeds its jitter): every
-- Walk or Seat want with manners shares one handle, the party's walk
local function setWants(p, make, together)
	p.epoch += 1
	local walkers, wants = {}, {}
	for k, m in p.members do
		local w = make(m, k)
		w.epoch = p.epoch
		m.want = w
		if together and m.npc and (w.kind == "Walk" or w.kind == "Seat") and w.manners ~= false then
			table.insert(walkers, m.npc)
			table.insert(wants, w)
		end
	end
	if #walkers > 1 then
		local handle = NpcWalk.party(walkers, { seed = p.id })
		for _, w in wants do
			w.party = handle
		end
	end
end

-- the party's walk verdict (HouseRules.regroup), wait seconds after the first guest got there
local function verdict(p, now, wait)
	local results = {}
	for i, m in p.members do
		local w = m.want
		if w and w.epoch == p.epoch and w.done then
			results[i] = { ok = w.ok, at = w.at }
		end
	end
	return HouseRules.regroup(results, #p.members, now, wait)
end

-- whether an entered guest's body is off every floor (further than FloorBand from each: fallen out of the house)
local function offFloors(m)
	local _, _, z = planOf(m.npc.root.Position)
	return HouseRules.floorNear(z, FLOORS, C.FloorBand) == nil
end

-- guests whose build failed (m.failed, the reason), whose body is gone or lost (lose), or off every floor, leave the
-- party and the house; a celebrity visit's are warned (Visit.loss)
local function prune(p)
	for i = #p.members, 1, -1 do
		local m = p.members[i]
		local gone = m.failed or m.lost or (m.entered and (not m.npc or not m.npc.model.Parent))
		if not gone and m.entered and offFloors(m) then
			lose(m, "off every floor")
			gone = true
		end
		if gone then
			Visit.loss(p, tostring(m.name) .. " left the party: " .. (if type(m.failed) == "string" then m.failed
				elseif m.lost then "lost" else "its body was removed"))
			despawn(m)
			table.remove(p.members, i)
		end
	end
end

-- standing places for n guests round a plan point, rows stepping along dir, on floor
local function standing(at, dir, n, floor)
	local out = {}
	for k, pt in HouseRules.spread(at, dir, n, C.PartyGap, C.PartyRow) do
		out[k] = floorPoint(pt, floor)
	end
	return out
end

-- the waiting spots a leaving party gathers on, n of them in its floor's lift hall (p.leaveFloor), together by the door
-- of the car assigned to its call (assignedCar; p.waitCar, nil before one is), else by the nearest door with room
-- (HouseRules.waitSpots): free ones, claimed for the party (Claims) till its lift comes, so two parties never head for
-- one spot; with too few free, the rest shared. Each { at, face } (world points)
local function lobbyPoints(p, n)
	local byDoor = lobbySpots[p.leaveFloor]
	local function key(door, k)
		return "Lobby:" .. p.leaveFloor .. ":" .. door .. ":" .. k
	end
	local from = nil
	for _, m in p.members do
		if m.npc and m.npc.model.Parent and not m.lost then
			local x, y = planOf(m.npc.root.Position)
			from = { x, y }
			break
		end
	end
	local out, trace = {}, {}
	for _, pick in HouseRules.waitSpots(byDoor, if p.waitCar then tonumber(p.waitCar) else nil, n, from,
		function(door, k)
			return Claims.isFree(key(door, k))
		end) do
		Claims.claim(key(pick.door, pick.k), p)
		local s = byDoor[pick.door].spots[pick.k]
		table.insert(out, { at = floorPoint(s.at, p.leaveFloor), face = floorPoint(s.toward, p.leaveFloor) })
		table.insert(trace, string.format("door %d at %.1f,%.1f", pick.door, s.at[1], s.at[2]))
	end
	if tracing() then
		print(string.format("Life: party %s waits on %s (car %s): %s", tostring(p.id), tostring(p.leaveFloor),
			tostring(p.waitCar), table.concat(trace, "; ")))
	end
	return out
end

-- the floor the party stands on now: its first guest's
local function floorOf(p)
	for _, m in p.members do
		if m.npc and m.npc.model.Parent and not m.lost then
			local _, _, z = planOf(m.npc.root.Position)
			local key = HouseRules.floorNear(z, FLOORS, C.FloorBand)
			if key then
				return key
			end
		end
	end
	return C.Venues[Machine.venue(p) or p.itinerary[1]].arrive
end

-- ---------------------------------------------------------------- a celebrity visit's party

-- a visit's walk: its bodyguards follow the leader on their diamond points (Follow) instead of make's walk, each ending
-- at final(m) when given; any other party's walk is make's
function Visit.withGuards(p, make, final)
	local leader = p.visit and Visit.leaderOf(p)
	if not leader then
		return make
	end
	local slot = 0
	return function(m, k)
		if m.guard then
			slot += 1
			local f = final and final(m)
			return { kind = "Follow", leader = leader, slot = slot, final = f, stand = f ~= nil and f.stand }
		end
		return make(m, k)
	end
end

-- a visit's stands at the table of group (Celeb.stands, decision 48): member index -> a Walk want onto it, facing as
-- the visit's rules say, ending standing (stand)
function Visit.standsAt(p, group, venue)
	local cm = celeb()
	local out = {}
	if not cm then
		return out
	end
	local pts = {}
	for _, seat in group.seats do
		local x, y = planOf(seat.Position)
		table.insert(pts, { x, y })
	end
	local _, _, z = planOf(group.centre)
	local floor = HouseRules.floorAt(z, FLOORS)
	for k, st in cm.stands(p.visit, pts) do
		out[k] = { kind = "Walk", points = { floorPoint(st.at, floor) }, reach = C.SpotReach, reset = true,
			face = Kit.world(st.face[1], st.face[2], FLOORS[floor].z), to = venue, stand = true }
	end
	return out
end

-- an animation over the visit's stars (a wave, a toast), or over one of them (starId), at weight (whole where nil)
function Visit.gesture(p, name, starId, weight)
	for _, m in p.members do
		if m.star and m.npc and m.npc.model.Parent and (starId == nil or m.star == starId) then
			overlay(m.npc, name, weight)
		end
	end
end

-- a star holding a pose (a player's photo, Kit.Celeb.PhotoHold; the chef's plating): name looped over the base for
-- seconds, then off; seconds 0 stops it now
function Visit.pose(p, starId, name, seconds)
	for _, m in p.members do
		local npc = m.npc
		if m.star == starId and npc and npc.model.Parent then
			npc.poses = npc.poses or {}
			local t = npc.poses[name]
			if t == nil then
				t = NpcBody.loadTrack(npc.animator, C.Anim[name], Enum.AnimationPriority.Action, true) or false
				npc.poses[name] = t
			end
			if t and seconds <= 0 then
				npc.poseUntil = nil
				t:Stop(C.Fade)
			elseif t then
				t:Play(C.Fade)
				npc.poseUntil = os.clock() + seconds
				task.delay(seconds, function()
					if os.clock() >= (npc.poseUntil or 0) then
						t:Stop(C.Fade)
					end
				end)
			end
		end
	end
end

-- a table's key for its toasts (Toast.start's opts.key, 6b2 interfaces 5): builder2's GrillKey for its first seat
-- (ServerScriptService.<Kit.Celeb.Food.folder>.<tables>'s ofSeat), else the seat group's key
function Visit.tableKeyOf(group)
	local food = ServerScriptService:FindFirstChild(CELEB.Food.folder)
	local module = food and food:FindFirstChild(CELEB.Food.tables)
	if module and group.seats[1] then
		local ok, key = pcall(function()
			return require(module).ofSeat(group.seats[1])
		end)
		if ok and key ~= nil then
			return key
		end
	end
	return group.key
end

-- the players seated at group's table or the next one (the nearest other table's), decision 52's toast
function Visit.playersNear(group)
	local out = {}
	if not group then
		return out
	end
	-- its own tables: the group, or a room pair's two
	local own = {}
	for _, t in group.tables or { group } do
		own[t] = true
	end
	local nearest, best = nil, math.huge
	for _, g in groups do
		local d = (g.centre - group.centre).Magnitude
		if not own[g] and d < best then
			nearest, best = g, d
		end
	end
	local seats = {}
	for _, g in { group, nearest } do
		for _, seat in g.seats do
			seats[seat] = true
		end
	end
	for _, player in Players:GetPlayers() do
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if h and h.SeatPart and seats[h.SeatPart] then
			table.insert(out, player)
		end
	end
	return out
end

-- a visit's star walking about the house while its party stays seated (the chef's kitchen visit, decision 74;
-- CelebRuntime's chef): the member with that star, in the house
function Visit.starOf(p, starId)
	for _, m in p.members do
		if m.star == starId and not m.dead and m.npc and m.npc.model.Parent then
			return m
		end
	end
	return nil
end

-- the star walks (on the navmesh, never set onto it; halted by a newer want) to spot { at, face } (plan) on floor, from
-- wherever it is (across floors by the stair: the path agent's radius is within the stair's), its walk marked away
-- (seatStragglers leaves it there); false when it is not in the house or lent to the club. With holds ({ { at, face }
-- }, plan) its bodyguards follow it and stand on them, by their slots, once it is there. opts (optional): claim, a
-- Claims key held for the party till the star is back (false when another holds it); venue, the venue the walk goes
-- into (its doors held), else its party's
function Visit.away(p, starId, spot, floor, holds, opts)
	local m, F = Visit.starOf(p, starId), FLOORS[floor]
	if not (m and F) or m.lent then
		return false
	end
	opts = opts or {}
	if opts.claim and opts.claim ~= m.claim then
		if not Claims.claim(opts.claim, p) then
			return false
		end
		if m.claim then
			Claims.release(m.claim, p)
		end
		m.claim = opts.claim
	end
	local venue = opts.venue or Machine.venue(p)
	local function walk(s, stand)
		return { kind = "Walk", points = { floorPoint(s.at, floor) }, reach = C.SpotReach,
			face = s.face and Kit.world(s.face[1], s.face[2], F.z), to = venue, stand = stand, epoch = p.epoch }
	end
	-- halt only on the star's own want (a guard's final runs under its Follow, so it is never the guard's want)
	local want = walk(spot, false)
	want.away, want.halt = true, true
	-- the star's want first: a guard's Follow leads off the leader's want as it is when it starts
	m.want = want
	local slot = 0
	for _, g in p.members do
		if g.guard then
			slot += 1
			local h = holds and holds[slot]
			if h and not g.dead then
				g.want = { kind = "Follow", leader = m, slot = slot, final = walk(h, true), stand = true, epoch = p.epoch }
			end
		end
	end
	return true
end

-- the star's away walk: nil while walking, true there, false when it did not get there or another want replaced it
function Visit.arrived(p, starId)
	local m = Visit.starOf(p, starId)
	local w = m and m.want
	if not (w and w.away) then
		return false
	end
	if not w.done then
		return nil
	end
	return w.ok == true
end

-- the star back with its party (HouseRules.rejoin): lent to the club, the house takes its body again; its claim goes;
-- if its party gave it a newer want meanwhile (it moved on, or leaves) it carries that out, else back to its seat (set
-- onto it once if no walk gets there: seatStragglers), or to its club dancing, or it stands. Its bodyguards that
-- followed it follow it back, on to their stands at the table when it sits
function Visit.back(p, starId)
	local m = Visit.starOf(p, starId)
	if not m then
		return
	end
	local lent, w = m.lent, m.want
	m.lent = nil
	if m.claim then
		Claims.release(m.claim, p)
		m.claim = nil
	end
	local mine = w ~= nil and (w.away == true or (lent ~= nil and w == lent.want))
	local how = HouseRules.rejoin(mine, Machine.seated(p) and p.group ~= nil and m.seatTarget ~= nil,
		Visit.inClub(p))
	local venue = Machine.venue(p)
	if how == "Seat" then
		m.forcedSeat = nil
		m.want = { kind = "Seat", seat = m.seatTarget, to = venue, epoch = p.epoch }
	elseif how == "Club" then
		m.want = { kind = "Club", epoch = p.epoch }
	elseif how == "Stand" then
		m.want = { kind = "Stand", epoch = p.epoch }
	end
	if how == "Party" then
		return
	end
	local stands = if how == "Seat" then Visit.standsAt(p, p.group, venue) else {}
	local slot = 0
	for k, g in p.members do
		if g.guard then
			slot += 1
			local gw = g.want
			if not g.dead and gw and gw.kind == "Follow" and gw.leader == m then
				local f = stands[k]
				g.want = { kind = "Follow", leader = m, slot = slot, final = f, stand = f ~= nil and f.stand,
					epoch = p.epoch }
			end
		end
	end
end

-- the party staying in its ECLIPSE leg (dancing there, not gathering to leave)
function Visit.inClub(p)
	return partySet[p] == true and p.state == "Stay" and p.clubVenue ~= nil and not p.regroup
end

-- the star's body lent to the club (GuestSet, 6b2 interfaces 15): the house stops driving it (no wants started, no
-- idle) and holds its party's stay till Visit.back; its body, or nil when it is not in the house
function Visit.lend(p, starId)
	local m = Visit.starOf(p, starId)
	if not m or m.lent then
		return nil
	end
	m.lent = { want = m.want }
	overlay(m.npc, nil)
	setAction(m.npc, nil)
	return m.npc
end

-- whether any of the party's bodies is lent to the club
function Visit.lent(p)
	for _, m in p.members do
		if m.lent then
			return true
		end
	end
	return false
end

-- the visit's party as the runtime sees it (CelebRuntime's handle)
function Visit.handleFor(p)
	return {
		seated = function()
			return partySet[p] == true and Machine.seated(p) and p.group ~= nil
		end,
		walking = function()
			local st = p.state
			return partySet[p] == true and (st == "Seek" or st == "ToSeats" or st == "Leave")
		end,
		leaderAt = function()
			local m = Visit.leaderOf(p)
			if not (m and m.npc and m.npc.model.Parent) then
				return nil
			end
			local x, y = planOf(m.npc.root.Position)
			return { x, y }
		end,
		seatPoints = function()
			if not p.group then
				return nil
			end
			local out = {}
			for _, seat in p.group.seats do
				local x, y = planOf(seat.Position)
				table.insert(out, { x, y })
			end
			return out
		end,
		tableKey = function()
			return p.group and Visit.tableKeyOf(p.group)
		end,
		stars = function()
			local out = {}
			for _, m in p.members do
				if m.star and m.npc and m.npc.model.Parent then
					table.insert(out, { id = m.star, model = m.npc.model })
				end
			end
			return out
		end,
		playersNear = function()
			return Visit.playersNear(p.group)
		end,
		play = function(name, starId, weight)
			Visit.gesture(p, name, starId, weight)
		end,
		pose = function(starId, name, seconds)
			Visit.pose(p, starId, name, seconds)
		end,
		away = function(starId, spot, floor, holds, opts)
			return Visit.away(p, starId, spot, floor, holds, opts)
		end,
		arrived = function(starId)
			return Visit.arrived(p, starId)
		end,
		back = function(starId)
			Visit.back(p, starId)
		end,
		inClub = function()
			return Visit.inClub(p)
		end,
		lend = function(starId)
			return Visit.lend(p, starId)
		end,
	}
end

-- the fans and the photographer once in (49): the fans on the main lift lobby's gathering spots (claimed for the
-- party, as a leaving party's; it leaves from them), the photographer at its post beside the host desk, all facing
-- where the star stopped for its bow, then each in its role's Work till the star party goes
Visit.greetFace = Kit.world(greetAt[1], greetAt[2], FLOORS[Visit.lobbyFloor].z)
function Visit.lobbyStep(p)
	if p.standing then
		return
	end
	p.standing = true
	p.leaveFloor = Visit.lobbyFloor
	local posts, fans = {}, 0
	for k, m in p.members do
		posts[k] = m.post
		if m.post ~= "Photo" then
			fans += 1
		end
	end
	local places = HouseRules.lobbyPlaces(posts, lobbyPoints(p, fans), Visit.photoPost.at)
	setWants(p, function(m, k)
		return { kind = "Walk", points = { places[k] }, reach = C.SpotReach, reset = true, face = Visit.greetFace,
			stand = true, what = m.post }
	end)
end

-- the lift up: build the guests, call a lift when they are ready, open it and set them on its spots; a call that times
-- out leaves the party with nobody in the house, so it fails unseen
local function arrive(p)
	for _, m in p.members do
		task.spawn(guestThread, m)
	end
	while alive and partySet[p] do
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
	if not alive or not partySet[p] then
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
	if not alive or not partySet[p] then
		-- removed (or the script stopped) while its lift came, before it held the ticket: the ticket goes back here
		finishArrival(p)
		return
	end
	if ticket and #ticket.spots > 0 then
		for k, m in ready do
			-- up to n spots: a guest past the last shares one, round again. A spot with no floor under it (the car is
			-- not there: its doors did not open at the floor within LiftWait) fails its guest, who never enters
			local spot = ticket.spots[(k - 1) % #ticket.spots + 1]
			local feet = NpcWalk.floorUnder(spot.Position, SNAP_ABOVE, cfg)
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
		while waiting and alive and os.clock() < deadline do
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
		Machine.handle(p, "Failed", now, C, rng)
		return
	end
	if not p.entered then
		return
	end
	if #p.members == 0 then
		Visit.loss(p, "nobody came out of the lift")
		Machine.handle(p, "Failed", now, C, rng)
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
		Machine.handle(p, "Arrived", now, C, rng)
		Machine.handle(p, "Greeted", now, C, rng)
		return
	end
	if not C.Venues[Machine.venue(p)].host then
		Machine.handle(p, "Arrived", now, C, rng)
		return
	end
	if not p.greetWalk then
		p.greetWalk = true
		local pts = standing(greetAt, greetDir, #p.members, POSTS.HostDesk.floor)
		setWants(p, Visit.withGuards(p, function(_, k)
			return { kind = "Walk", points = { pts[k] }, reach = C.SpotReach, reset = true, face = hostPost.at,
				what = "Greet" }
		end), true)
		return
	end
	local v = verdict(p, now, C.RegroupWait)
	if v then
		Machine.handle(p, v, now, C, rng)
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
			return { kind = "Walk", points = { pts[k] }, reach = C.SpotReach, reset = true, to = venue,
				what = "Regroup" }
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

-- a celebrity visit's places in the club (HouseRules.clubRoom, in members' order: each { guard, star }): the set
-- each takes, the free spots of each set by name, and the shortfall where even the pit has too few
function Visit.clubRoom(members)
	local sets = { Vip = VIP, Stand = Visit.STANDS, Pit = PIT }
	local free, counts = {}, {}
	for name, set in sets do
		free[name] = freeSpots(set)
		counts[name] = #free[name]
	end
	local room, short = HouseRules.clubRoom(members, counts)
	return room, sets, free, short
end

-- a visit's party seeks its places in the club (its ECLIPSE leg always lands while the club has room anywhere): the
-- dancers on the VIP floor's free tiles, the bodyguards and the dancers left on the ledge's standing places, whoever is
-- left in the pit (Visit.clubRoom); each member keeps its set (m.spotSet). With too few even in the pit it moves on,
-- warned (Visit.loss) with the counts
function Visit.clubSeek(p, venue, now)
	local room, sets, free, short = Visit.clubRoom(p.members)
	if not room then
		Visit.loss(p, string.format("no room in %s for %d members: %d VIP tiles, %d standing places, %d pit spots free"
			.. " (%d short)", venue, #p.members, #free.Vip, #free.Stand, #free.Pit, short))
		Machine.handle(p, "NoSeats", now, C, rng)
		return
	end
	setWants(p, function(m, k)
		local set = sets[room[k]]
		local i = takeSpot(free[room[k]], false)
		Claims.claim(set.key(i), p)
		m.spot, m.spotSet = i, set
		return { kind = "Walk", points = { set.spots[i] }, reach = C.SpotReach, reset = true, to = venue,
			face = djAt, what = "Spot" }
	end)
	Machine.handle(p, "Found", now, C, rng)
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
			Machine.handle(p, "NoSeats", now, C, rng)
			return
		end
		setWants(p, function(m)
			local i = takeSpot(free, m.clubber and set == PIT)
			Claims.claim(set.key(i), p)
			m.spot = i
			return { kind = "Walk", points = { set.spots[i] }, reach = C.SpotReach, reset = true, to = venue,
				face = djAt, what = "Spot" }
		end)
		Machine.handle(p, "Found", now, C, rng)
		return
	end
	local g = Seating.choose(view, venue, p.seated or p.size, C, rng, p.zones, p.visit and p.visit.seating)
	if not g then
		Visit.loss(p, "no table in " .. tostring(venue) .. " for " .. tostring(p.seated or p.size))
		Machine.handle(p, "NoSeats", now, C, rng)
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
		local bench = SeatGroups.bench(seat, cfg, NpcWalk.approaches)
		return { kind = "Seat", seat = seat, to = venue, manners = if bench then false else nil }
	end
	if not p.visit then
		setWants(p, function(m, k)
			return seatWant(m, seats[k])
		end, true)
		Machine.handle(p, "Found", now, C, rng)
		return
	end
	-- a visit: its first seated members who are no bodyguards sit, the rest stand at the table's posts (the bodyguards
	-- following the leader there first)
	local stands = Visit.standsAt(p, group, venue)
	local sat = 0
	local function standWant(m)
		return stands[m.index] or { kind = "Stand", stand = true }
	end
	setWants(p, Visit.withGuards(p, function(m)
		if not m.guard and sat < math.min(p.seated, #seats) then
			sat += 1
			return seatWant(m, seats[sat])
		end
		m.seatTarget = nil
		return standWant(m)
	end, standWant), true)
	Machine.handle(p, "Found", now, C, rng)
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
			Machine.handle(p, "Taken", now, C, rng)
			return
		end
	end
	local v = verdict(p, now, C.RegroupWait)
	if not v then
		return
	end
	if v == "Failed" then
		Visit.loss(p, "nobody got to its places in " .. tostring(Machine.venue(p)))
	end
	if v == "Arrived" then
		-- a guest who could not get to its seat is set onto it, so the party sits together
		for _, m in p.members do
			local w = m.want
			if w and w.epoch == p.epoch and w.done and not w.ok and w.kind == "Seat" then
				m.forcedSeat = w.seat
				m.want = { kind = "Seat", seat = w.seat, force = true, to = w.to }
			end
		end
	end
	Machine.handle(p, v, now, C, rng)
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
			m.want = { kind = "Seat", seat = seat, force = true, to = Machine.venue(p) }
		end
	end
end

-- the party (or what is left of it) gathers on lobby spots claimed for it, each guest walking there under the stuck rule
local function gather(p)
	p.waitCar = assignedCar(p.leaveFloor, leaveDir(p.leaveFloor))
	local pts = lobbyPoints(p, #p.members)
	setWants(p, function(_, k)
		return { kind = "Walk", points = { pts[k].at }, reach = C.SpotReach, reset = true, face = pts[k].face,
			what = "Gather" }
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
	if not partySet[p] then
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
			return { kind = "Stand" }
		end
		return { kind = "Walk", points = { snap(spot.Position) }, reach = C.SpotReach, halt = true, manners = false,
			face = spot.Position + spot.LookVector, what = "Board" }
	end)
end

-- guests handed to the street still in their car once it no longer stands open at the street (its doors held
-- Kit.Lifts.ExitHold at most, or less on a rider's request: the ticket's exiting): each is set once onto a landing
-- point in front of its doors (the ticket's exits), warned, so none rides on with the car, a player's ride included
local function setOut(handed, ticket)
	local deadline = os.clock() + C.LiftWait
	while alive and ticket.exiting() and os.clock() < deadline do
		task.wait(C.Tick)
	end
	local exits = ticket.exits
	if not alive or #exits == 0 then
		return
	end
	for k, h in handed do
		local npc = h.npc
		if npc.model.Parent and ticket.aboard(npc.root.Position) then
			local spot = exits[(k - 1) % #exits + 1]
			local feet = NpcWalk.floorUnder(spot.Position, SNAP_ABOVE, cfg) or spot.Position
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
	local guests = if ticket.landed then streetGuests() else nil
	task.spawn(function()
		local ok, err = pcall(ticket.close)
		if not ok then
			warn("Life: party " .. p.id .. "'s lift would not close: " .. tostring(err))
		end
		if partySet[p] and ticket.gone() then
			for i = #p.members, 1, -1 do
				local m = p.members[i]
				if m.npc and m.npc.model.Parent and ticket.aboard(m.npc.root.Position) then
					table.remove(p.members, i)
					m.want = { kind = "Stand" }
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
			if fix == "Cab" and spot then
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
			m.want = { kind = "Stand" }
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
		Machine.handle(p, "Arrived", now, C, rng)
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
		Machine.handle(p, "Arrived", now, C, rng)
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
			Machine.handle(p, "Failed", now, C, rng)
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
	if before == "Greet" then
		Staff.leave(host.m, p)
	end
	Service.drop(q, p)
	local kind = Service.JOB[p.state]
	if kind and p.area then
		Service.post(q, kind, p, p.area, now)
	end
	-- the food: ordered on entering Wait; its tickets dropped once the party is past its meal, and what its guests
	-- hold put back as they leave
	if p.state == "Wait" and before ~= "Wait" then
		Food.orderFood(p, now)
	elseif (before == "Wait" or before == "Stay") and p.state ~= "Wait" and p.state ~= "Stay" then
		Kitchen.drop(Food.kitchen, p)
	end
	if p.state == "Leave" then
		for _, m in p.members do
			Food.eatDrop(m)
		end
	end
	if before == "Stay" and p.clubVenue then
		p.regroup, p.regrouping = true, false
	end
	if p.state == "Greet" and p.visit then
		Visit.gesture(p, CELEB.ArriveAnim)
	end
	if p.state == "Stay" and isClub(Machine.venue(p)) then
		local venue = Machine.venue(p)
		p.clubVenue = venue
		clubberStay(p, now)
		-- a visit's bodyguards stand on their places (Visit.clubSeek) while the rest dance
		setWants(p, function(m)
			return if m.guard then { kind = "Stand", stand = true } else { kind = "Club" }
		end)
	elseif p.state ~= "Stay" and not p.regroup then
		p.clubVenue = nil
	end
	if p.state == "Gone" then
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
	if p.arrival and p.state ~= "Arrive" and not inArrivalCar(p) then
		finishArrival(p)
	end
	-- a state changed outside this step (an early leave) is caught up first
	if p.state ~= (p.seen or "Arrive") then
		changed(p, p.seen or "Arrive", now)
	end
	if p.entered and #p.members == 0 and p.state ~= "Arrive" and p.state ~= "Leave" and p.state ~= "Gone" then
		Machine.handle(p, "Leave", now, C, rng)
		if p.state ~= p.seen then
			changed(p, p.seen, now)
		end
	end
	local before = p.state
	if before == "Arrive" then
		arriveStep(p, now)
	elseif before == "Greet" then
		Staff.arrive(host.m, p, p)
		Machine.tick(p, now, C, rng)
	elseif before == "Seek" then
		if p.lobby then
			Visit.lobbyStep(p)
		else
			seek(p, view, now)
		end
	elseif before == "ToSeats" then
		toSeatsStep(p, now)
	elseif before == "Leave" then
		leaveStep(p, now)
	elseif before ~= "Gone" and not (p.event and before == "Stay") and not (before == "Stay" and Visit.lent(p)) then
		-- an event party stays till the event ends (the controller then sends it out); a celebrity party while the club
		-- has its star's body (the guest set) till it is back
		Machine.tick(p, now, C, rng)
	end
	if p.state ~= before then
		changed(p, before, now)
	end
	seatStragglers(p)
end

-- ---------------------------------------------------------------- warm start
-- the house fills at once, each party in its seats (or on its pit spots) part-way through its stay, without walking
local function warm(now)
	local view = SeatGroups.view(groups, Players:GetPlayers(), function(owner)
		return partySet[owner] == true
	end, C)
	local starts = {}
	-- at most the level's Cap parties fit (each holds a guest at least); a draw that can't be placed is another try
	for _ = 1, Population.customersMax(0, seatsTotal, C, crowdScale) do
		local customers = 0
		for _, p in parties do
			customers += p.size
		end
		local a = Population.arrival(pop, {
			players = #Players:GetPlayers(),
			customers = customers,
			seats = seatsTotal,
			canSeat = function(venue, size)
				if isClub(venue) then
					return #freeSpots() >= size
				end
				return Seating.choose(view, venue, size, C, rng) ~= nil
			end,
			scale = crowdScale,
		}, now, C, rng, true)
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
				local g = Seating.choose(view, venue, p.size, C, rng)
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
						local at = SeatGroups.approaches(seat, cfg, NpcWalk.approaches)[1]
							or (seat.Position - Vector3.new(0, seat.Size.Y / 2, 0))
						m.enterAt = facing(at, seat.Position)
						m.at = venue
						m.seatTarget, m.forcedSeat = seat, seat
						m.want = { kind = "Seat", seat = seat, force = true, to = venue }
					end
					placed = true
				end
			end
			if placed then
				HouseRules.warm(p, now, C, rng)
				p.entered, p.seen = true, p.state
				if p.state == "Wait" then
					Food.orderFood(p, now)
				elseif p.state == "Stay" then
					p.warmServe = true -- its food is laid by kitchenStep once the food runtime is up (FoodBus.keyOf)
				end
				if isClub(venue) then
					p.clubVenue = venue
					clubberStay(p, now)
					setWants(p, function()
						return { kind = "Club" }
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
			if not alive then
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
	return (job.ticket and Food.ticketGroup[job.ticket]) or visitGroup[job.party]
end

-- a server's walk for its state's goal; every one halts (walkWant's halt) once a newer want replaces it, which happens
-- only when the server's state changes, so a server turning for a bill (Staff's preemption) leaves its walk at once
local function serverWant(s, goal)
	local postFloor = POSTS[s.entry.post].floor
	if goal == "Pickup" then
		return { kind = "Walk", points = { s.pickup }, reach = C.SpotReach, what = "Pickup", halt = true }
	elseif goal == "Ride" then
		-- up from the kitchen's floor: with a ride-along tray (s.m.ride its ticket) from the lift, where it loaded, to the
		-- tray's floor; for a ride-along Bill (no ticket) by the landing, to the bill's floor (job.ride)
		local t = s.m.ride and Kitchen.get(Food.kitchen, s.m.ride)
		local to = if s.m.ride then t and t.floor else s.m.job and s.m.job.ride
		return { kind = "Ride", from = MAIN, to = to or Food.floorAt(s.npc.root.Position), ticket = s.m.ride,
			landing = s.m.ride == nil }
	elseif goal == "Post" and s.m.away and Food.floorAt(s.npc.root.Position) ~= postFloor then
		-- home from the floor it rode to
		return { kind = "Ride", from = Food.floorAt(s.npc.root.Position), to = postFloor, home = true }
	elseif goal == "Post" then
		return { kind = "Walk", points = { s.post.at }, reach = C.SpotReach, reset = true, face = s.post.face,
			what = "Post", halt = true }
	elseif goal == "Lift" then
		return { kind = "Walk", points = { Food.liftLoad() }, reach = C.SpotReach, what = "Lift", halt = true }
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
				local near = NpcWalk.approaches(seat, cfg)
				local level = -math.huge
				for _, a in near do
					level = math.max(level, a.Y)
				end
				local function onLevel(p)
					return p.Y >= level - C.StandStep
				end
				local p = NpcWalk.floorBy(seat, -back.Unit * (seat.Size.Z / 2 + C.ServeGap), cfg)
				if p and onLevel(p) and NpcWalk.clear(p, cfg) then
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
	local wide = 2 * (if group and C.NarrowVenues[group.venue] then narrowCfg else cfg).AgentRadius
	local function split(list)
		local roomy, tight = {}, {}
		for _, p in list do
			table.insert(if NpcWalk.clear(p, cfg, wide) then roomy else tight, p)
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
	local here = Food.floorAt(s.npc.root.Position)
	local path, hops = nil, nil
	if points[1] then
		path, hops = FoodBus.route(here, s.npc, s.npc.root.Position, points[1])
	end
	return { kind = "Walk", points = points, reach = C.SitReach, to = group and group.venue,
		face = group and group.centre, what = "Table", halt = true, reset = here ~= postFloor or nil,
		path = path, hops = hops }
end

-- the animation over a server's walk or stand: the tray from the pickup to the table, the tablet while acting
local function serverAnim(s)
	local job = s.m.job
	if s.kitchen or (s.bar and (s.m.state == "AtPost" or Staff.acting(s.m) == "Plate")) then
		-- a cook and the pass: what they act on, the tray to the lift, else their Work loop as the idle fill; a
		-- bartender the same at its post (its Plate is the make); walking a drink out it animates as a server
		local acting, work = Staff.acting(s.m), C.Work[s.entry.work]
		if acting == "Plate" and s.plateSince ~= s.m.since then
			s.plateSince, s.plateAnim = s.m.since, Machine.pick(work.anims, rng)
		end
		if acting == "Cook" or acting == "Plate" then
			return if acting == "Cook" then "Cook" else s.plateAnim
		elseif acting == "Lift" then
			return C.StaffAct.Lift
		elseif s.m.state == "ToLift" then
			return "CarryTray"
		elseif os.clock() >= (s.fillUntil or 0) then
			s.fillAnim, s.fillUntil = Machine.pick(work.anims, rng), os.clock() + rng:NextNumber(work.gap[1], work.gap[2])
		end
		return s.fillAnim
	end
	if not job then
		return nil
	end
	if os.clock() < (s.unloadUntil or 0) then
		return C.StaffAct.Unload -- taking its tray off the service car at the pickup
	elseif s.m.state == "Acting" then
		return C.StaffAct[job.kind]
	elseif job.kind == "Carry" or job.kind == "Lift" then
		return if s.m.state == "ToTable" or s.m.state == "ToLift" then "CarryTray" else nil
	end
	return nil
end

local function serverStep(s, now)
	-- the walk the machine waits on reports
	local w = s.want
	if w and w.done and w.since == s.m.since then
		s.want = nil
		Staff.handle(s.m, if w.ok then "Arrived" else "Failed", now, q, C)
	end
	local done = Staff.update(s.m, q, now, C)
	if done and partySet[done.party] then
		Machine.handle(done.party, done.event, now, C, rng)
	end
	-- the machine moved on: a new walk to its goal, if it has one
	if s.m.since ~= s.since then
		s.since = s.m.since
		if s.m.state == "ToTable" and #s.m.carry > 1 then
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
		if (s.prevState == "ToPickup" or s.prevState == "AtPickup" or s.prevState == "Riding") and Food.liftCar() then
			for _, j in s.m.carry do
				local t = j.ticket and Kitchen.get(Food.kitchen, j.ticket)
				if t and t.lift and s.m.state == "ToTable" then
					s.unloadUntil = os.clock() + C.ActTime.Lift
				end
				if t and Food.aboard[t.id] then
					Food.toUnload[t.id] = true -- kitchenStep takes it off the rack, calling the car till it can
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
	if FoodBus.help and not s.kitchen and s.m.state == "Acting" and s.m.job and s.m.job.kind ~= "Lift"
		and s.m.job.kind ~= "Plate"
		and s.helped ~= s.m.since then
		s.helped = s.m.since
		local g = s.m.job and Food.jobGroup(s.m.job)
		local key = g and FoodBus.keyOf(g.seats[1])
		if key and rng:NextNumber() < Kit.Food.Table.HelpChance then
			FoodBus.help(key)
		end
	end
	-- a once-off act plays once per state (overlay replays a once-off it is handed again)
	local anim = serverAnim(s)
	local key = if anim and C.Once[anim] then anim .. ":" .. tostring(s.m.since) else nil
	if not key or key ~= s.onceKey then
		s.onceKey = key
		overlay(s.npc, anim)
	end
	-- a tray in hand, from the job (a Carry walked to its table, a tray walked to the lift), whatever the animation (the
	-- unload's plays as it leaves the pickup): right of way among the walkers
	local carrying = (s.m.state == "ToTable" and #s.m.carry > 0) or (s.m.state == "ToLift" and s.m.job ~= nil)
	s.npc.model:SetAttribute(C.CarryAttribute, if carrying then true else nil)
	-- a server acting at a table, a cook at the line, the pass at its counter: a standing obstacle to the walkers
	s.npc.model:SetAttribute(C.BusyAttribute, if Staff.acting(s.m) ~= nil then true else nil)
end

-- the roles that work the kitchen's line and pass (Kit.Npc.JobRoles' Cook and Plate takers but the bars' own)
Food.KITCHEN_ROLES = {}
for _, kind in { "Cook", "Plate" } do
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
		local t = errand.targets[rng:NextInteger(1, #errand.targets)]
		local folder = find(building, t.zone)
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
		local seat = seats[rng:NextInteger(1, #seats)]
		local points = NpcWalk.approaches(seat, cfg)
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
	while alive and r.npc.model.Parent do
		local name = if work.rotate then HouseRules.pickOther(work.anims, current, rng) else Machine.pick(work.anims, rng)
		current = name
		if work.whole then
			setAction(r.npc, name and wholeTrack(r.npc, name))
		else
			overlay(r.npc, name)
		end
		task.wait(rng:NextNumber(work.gap[1], work.gap[2]))
		if errand and errand.on and pickup and rng:NextNumber() < errand.chance then
			local ok, err = pcall(errandWalk)
			if not ok then
				warn("Life: " .. tostring(r.name) .. "'s errand: " .. tostring(err))
			end
			current = nil
		end
	end
end

local function staffMain(r, look)
	local npc = makeBody(look, r.name, "staff")
	if not npc or not alive then
		return
	end
	r.npc = npc
	local ok, err = pcall(NpcBody.enter, npc, facing(r.post.at, r.post.face), house)
	if not ok then
		warn("Life: " .. tostring(r.name) .. " could not enter: " .. tostring(err))
		npc.model:Destroy()
		return
	end
	local e = r.entry
	-- a bartender whose roster zones cover a bar's lane works the queue there; one with none keeps its work loop
	local bar = e.role == Food.FOOD.Bar.Role and e.zones ~= nil
	if e.role == "Server" or Food.KITCHEN_ROLES[e.role] or bar then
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
		table.insert(servers, r)
		walkerLoop(r, animateOnly)
	else
		hold(npc, true)
		animate(npc)
		if e.role == "Host" then
			host.npc = npc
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
		table.insert(staff, r)
		task.spawn(staffMain, r, look)
		task.wait(C.SpawnGap)
	end
end

-- ---------------------------------------------------------------- the host
local inCore = {} -- player -> inside the main lift core at the last pass

Players.PlayerRemoving:Connect(function(player)
	inCore[player] = nil
	Staff.leave(host.m, player)
	if StaffBus.clockOut then
		pcall(StaffBus.clockOut, player)
	end
end)

local function hostStep(now)
	-- a player stepping out of the main lift core onto the hall is queued; one who walked on out of reach is skipped
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local inside = within(root.Position, coreMin, coreMax)
			if inCore[player] and not inside then
				Staff.arrive(host.m, player, nil)
			end
			inCore[player] = inside
			if (flat(root.Position) - flat(hostPost.at)).Magnitude > C.GreetReach then
				Staff.leave(host.m, player)
			end
		end
	end
	local done = Staff.updateHost(host.m, now, C)
	if done then
		if partySet[done.party] then
			Machine.handle(done.party, "Greeted", now, C, rng)
		end
		if host.npc then
			overlay(host.npc, nil)
		end
	end
	-- a greeting begins: the bow, and the line over the host on every client (not while it leads a party away)
	local current = host.m.current
	if current and current ~= host.greeting and host.npc and not host.leading then
		overlay(host.npc, "Bow")
		local head = host.npc.model:FindFirstChild("Head")
		if head then
			hostLine:FireAllClients(head)
		end
	end
	host.greeting = current
end

-- the host's lead (brief 29, HostDesk): asked to lead a party or an invitee to a seat on its floor, the host walks to
-- the seat's approach and stands there LeadPause, then walks back to its post (set onto it when no walk gets there),
-- facing the greeting spot again, one lead at a time; no host, or one already leading, sends instead (false). A host
-- desk that fails to load is warned about and the house runs on without the lead
xpcall(function()
	require(DalbitNpcs:WaitForChild("HostDesk")).setLeader(function(seat)
		local npc = host.npc
		if not npc or host.leading or not npc.model.Parent then
			return false
		end
		host.leading = true
		task.spawn(function()
			local r = { name = "Host", npc = npc }
			local fine, err = pcall(function()
				hold(npc, false)
				local points = SeatGroups.approaches(seat, cfg, NpcWalk.approaches)
				for k = 1, math.min(#points, C.TargetTries) do
					if go(r, points[k], C.SitReach) then
						break
					end
				end
				task.wait(Kit.Party.LeadPause)
				if not go(r, hostPost.at, C.SpotReach) then
					setOnto(r, hostPost.at, hostPost.face, "no walk back", "Post")
				end
				face(r, hostPost.face)
			end)
			if not fine then
				warn("Life: the host's lead: " .. tostring(err))
			end
			if npc.model.Parent then
				hold(npc, true)
				animate(npc)
			end
			host.leading = false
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
	for _, group in groups do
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
	local floor = g and Food.foodFloor(g)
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
	local tickets = Kitchen.order(Food.kitchen, { owner = spec.owner, key = spec.key,
		zone = area or Kitchen.lane(Food.FOOD, place) or (rides and Food.FOOD.RideZone), floor = floor,
		items = spec.items,
		isPlayer = true, payload = spec.payload, place = place, seat = spec.seat }, os.clock())
	for _, t in tickets do
		Food.ticketGroup[t.id] = if t.lane == Food.FOOD.Zone then g else Food.seatGroup(spec.seat, g)
	end
	return tickets
end

-- a player's ticket going to another table (FoodBus.move, brief 22 item 38): `classes` of it split off first (all of it
-- when nil), then re-keyed to the seat's table as an order there would be (Food.orderAt), its Carry's walk to that
-- table; a server already walking the tray turns for the new table. The moved ticket, or nil when it stays (none of
-- those classes, or a plated tray for another floor)
FoodBus.move = function(t, classes, key, seat, specPlace)
	local now = os.clock()
	local moving = if classes then Kitchen.split(Food.kitchen, t, classes, now) else t
	if not moving then
		return nil
	end
	if moving ~= t then
		Food.ticketGroup[moving.id] = Food.ticketGroup[t.id]
	end
	local g, area, floor, rides, place = Food.orderAt(seat, specPlace)
	local zone = area or Kitchen.lane(Food.FOOD, place) or (rides and Food.FOOD.RideZone)
	if not zone or not Kitchen.rekey(Food.kitchen, moving, { key = key, seat = seat, zone = zone, floor = floor,
		place = place }, now) then
		return nil
	end
	Food.ticketGroup[moving.id] = if moving.lane == Food.FOOD.Zone then g else Food.seatGroup(seat, g)
	local job = moving.job
	if job and job.kind == "Carry" then
		for _, s in servers do
			if s.m.state == "ToTable" and table.find(s.m.carry, job) then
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
	local key = "Bill:" .. g.key
	visitGroup[key] = g
	Service.drop(q, key)
	Service.post(q, "Bill", key, zone, os.clock(), { priority = C.Priority.Bill,
		ride = if zone ~= area then floor else nil })
	return true
end

-- the kitchen's pass: delivered trays to the food runtime (a party record does not cross the event), an order's last
-- tray sends its party Served; loads that ended go into the service lift's car where there is one
function Food.deliver(tray, now, warm)
	local owner = tray.owner
	if partySet[owner] then
		owner.fed = true
		if tray.complete and not warm then
			Machine.handle(owner, "Served", now, C, rng)
		end
	end
	Food.ticketGroup[tray.ticket] = nil
	local out = table.clone(tray)
	out.owner = if typeof(owner) == "Instance" then owner else nil
	FoodBus.Delivered:Fire(out)
end

function Food.kitchenStep(now)
	local delivered, loaded = Kitchen.update(Food.kitchen, now)
	for _, tray in delivered do
		Food.deliver(tray, now, false)
	end
	-- a warm-started party part-way through its stay has its meal on the table already (Kitchen.served), laid once
	-- the food runtime is up to place it
	if FoodBus.keyOf then
		for _, p in parties do
			if p.warmServe then
				p.warmServe = nil
				local spec = p.state == "Stay" and Food.foodSpec(p)
				if spec then
					for _, tray in Kitchen.served(Food.kitchen, spec, now) do
						Food.deliver(tray, now, true)
					end
				end
			end
		end
	end
	-- the service car (ServiceLift): a loaded tray goes on its rack, tried each step (load calls the car to the
	-- kitchen until it stands open there; the ride is timed from boarding), and comes off at the pickup the same way;
	-- a tray the ride timer arrived first, or one whose party left, comes off when the car next opens there
	local lift = Food.liftCar()
	if lift then
		for _, t in loaded do
			Food.toLoad[t.id] = t.floor
		end
		for id, floor in table.clone(Food.toLoad) do
			local t = Kitchen.get(Food.kitchen, id)
			if not t or t.stage ~= "ride" then
				Food.toLoad[id], Food.rideLoad[id] = nil, nil
			elseif t.rider ~= nil and not Food.rideLoad[id] then
				-- a ride-along tray waits for its rider's car (Food.ride), so both ride in it
				continue
			else
				local tray = Food.trays[id] or (FoodBus.trayFor and FoodBus.trayFor(id))
				Food.trays[id] = tray
				local ok, on = pcall(lift.load, MAIN, floor, tray, tostring(id))
				if ok and on then
					Food.toLoad[id], Food.trays[id], Food.rideLoad[id] = nil, nil, nil
					Food.aboard[id] = true
					Kitchen.boarded(Food.kitchen, id, now)
				end
			end
		end
		for id in Food.aboard do
			if not Kitchen.get(Food.kitchen, id) then
				Food.toUnload[id] = true -- its party left: off the rack all the same
			end
		end
		for id in table.clone(Food.toUnload) do
			local ok, tray = pcall(lift.unload, tostring(id))
			if ok and tray then
				tray:Destroy()
				Food.toUnload[id], Food.aboard[id] = nil, nil
			end
		end
	end
	for id, tray in table.clone(Food.trays) do
		if not Food.toLoad[id] then
			tray:Destroy()
			Food.trays[id] = nil
		end
	end
end

-- the seated parties at a grill grill (FoodBus.npcGrill): a guest gestures each act, a laugh at a burn
function Food.grillStep()
	if not FoodBus.npcGrill then
		return
	end
	for _, p in parties do
		if p.grillKey == nil and p.group and (p.state == "Wait" or p.state == "Stay") then
			p.grillKey = FoodBus.keyOf(p.group.seats[1]) -- one seated before the grills were registered
		end
		if p.grillKey and (p.state == "Wait" or p.state == "Stay") and #p.members > 0 then
			for _, a in FoodBus.npcGrill(p.grillKey, rng) do
				local m = p.members[rng:NextInteger(1, #p.members)]
				if m.npc and m.npc.humanoid.SeatPart then
					local g = C.GrillAnim[a.kind]
					overlay(m.npc, if type(g) == "table" then g[rng:NextInteger(1, #g)] else g)
					m.nextActivity = os.clock() + C.GrillActTime
				end
			end
		end
	end
end

-- clocking in (StaffBus): the NPC walks to its floor's service door and is parked in ServerStorage till clock-out
Food.parked = Instance.new("Folder")
Food.parked.Name = "DalbitHouseParked"
Food.parked.Parent = ServerStorage
script.Destroying:Connect(function()
	Food.parked:Destroy()
end)
function Food.doorOf(r)
	return if POSTS[r.entry.post].floor == LOWER then place(PICKUPS.ServiceLift, 1, 1).at else Food.liftLoad()
end
function Food.freshMachine(r)
	r.m = Staff.new(r, r.m.role, r.m.zones, os.clock(), r.m.slots, r.m.trays)
	r.since = r.m.since
end
StaffBus.clockIn = function(taker, role)
	local free = {}
	for _, r in servers do
		if r.m and r.npc and not r.retired and not r.m.away then
			table.insert(free, r)
		end
	end
	local r = StaffBus.take(Food.staffBook, taker, free, role)
	if not r or r.retired then
		return r and r.name
	end
	r.retired = true
	Service.giveBack(q, r)
	Food.freshMachine(r)
	overlay(r.npc, nil)
	local want = { kind = "Walk", points = { Food.doorOf(r) }, reach = C.SpotReach, reset = true }
	r.want = want
	task.spawn(function()
		while r.retired and not want.done and alive do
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
	local r = StaffBus.give(Food.staffBook, taker)
	if not r or not r.retired then
		return
	end
	r.retired = false
	if r.npc.model.Parent == Food.parked then
		NpcBody.enter(r.npc, facing(Food.doorOf(r), r.post.at), house)
	end
	hold(r.npc, false)
	Food.freshMachine(r)
	r.want = { kind = "Walk", points = { r.post.at }, reach = C.SpotReach, reset = true, face = r.post.face }
end
local wallaSent = {} -- walla model -> the level last written on it: a level is written only when it changes

local function visitsAndWalla(players, now)
	local characters = {}
	for _, player in players do
		if player.Character then
			characters[player.Character] = true
		end
	end
	local sitting, seated = {}, {}
	for _, g in groups do
		local playerSits, partyHeld = false, false
		for _, s in g.seats do
			local occupant = s.Occupant
			if occupant then
				seated[g.zone] = (seated[g.zone] or 0) + 1
				if characters[occupant.Parent] then
					playerSits = true
				end
			end
			if partySet[Claims.owner(s)] then
				partyHeld = true
			end
		end
		if playerSits and not partyHeld then
			local key = "Visit:" .. g.key
			sitting[key] = true
			visitGroup[key] = g
		end
	end
	local started, ended = HouseRules.visits(visitOpen, sitting)
	for _, key in started do
		local g = visitGroup[key]
		local _, y = planOf(g.centre)
		local area = HouseRules.area(g.zone, y, C)
		if served[area] then
			Service.post(q, "Visit", key, area, now)
		end
	end
	for _, key in ended do
		Service.drop(q, key)
		visitGroup[key] = nil
	end
	for name, level in HouseRules.walla(seated, seatsByZone, C) do
		local model = find(building, string.format(C.WallaModel, name))
		if model and wallaSent[model] ~= level then
			wallaSent[model] = level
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
	for _, p in parties do
		for _, m in p.members do
			add(m)
		end
	end
	for _, s in staff do
		add(s)
	end
	for door in held do
		if not need[doors[door]] or not door.Parent then
			held[door] = nil
			if door.Parent then
				door:SetAttribute("HoldOpen", nil)
			end
		end
	end
end

-- ---------------------------------------------------------------- the controller
-- a new Building (a rebuild or a swap): everyone out, the tables found again, the house filled again; the Building
-- counts as taken only once both succeed, so a failure is tried again next pass
local function newBuilding(b)
	for _, p in table.clone(parties) do
		removeParty(p)
	end
	for door in held do
		pcall(door.SetAttribute, door, "HoldOpen", nil)
	end
	table.clear(held)
	q = Service.new()
	Food.kitchen = Kitchen.new(q, Food.FOOD)
	FoodBus.kitchen = Food.kitchen
	table.clear(Food.ticketGroup)
	table.clear(visitOpen)
	table.clear(visitGroup)
	table.clear(wallaSent)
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
	building = b
end

local function isParty(owner)
	return partySet[owner] == true
end

local function pass()
	local now = os.clock()
	local b = dalbit:FindFirstChild("Building")
	if not b then
		return
	end
	if b ~= building then
		newBuilding(b)
		if b ~= building then
			return
		end
	end
	cfg.FloorExclude[2] = workspace:FindFirstChild(C.CrowdFolder)
	local players = Players:GetPlayers()
	local view = SeatGroups.view(groups, players, isParty, C)
	-- the customers and the club event's dancers, kept apart: the event's are outside the ceiling and the leavers
	local customers, guests, extras, vipExtras, dancers = 0, {}, 0, 0, 0
	for _, p in parties do
		if p.event then
			-- the ones staying count against EventDancers (VipEventDancers on the VIP floor); a party already leaving is
			-- not waited for
			if p.state ~= "Leave" and p.vip then
				vipExtras += #p.members
			elseif p.state ~= "Leave" then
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
	if clubState:GetAttribute(EVENT.count) ~= dancers then
		clubState:SetAttribute(EVENT.count, dancers)
	end
	local function canSeat(venue, size, vip)
		if isClub(venue) then
			return #freeSpots(if vip then VIP else PIT) >= size
		end
		return Seating.choose(view, venue, size, C, rng) ~= nil
	end
	local popView = {
		players = #players,
		customers = customers,
		seats = seatsTotal,
		canSeat = canSeat,
		zoneOf = function(p)
			return p.group and p.group.zone
		end,
		scale = crowdScale,
	}
	-- the celebrity visits waiting to come in: their sizes count as in (the house thins for them), and the first its
	-- venue can seat comes in
	local cm = celeb()
	local waiting = if cm then cm.waiting() else {}
	popView.incoming = 0
	for _, v in waiting do
		popView.incoming += v.size
	end
	popView.leaveScale = Population.settle(pop, crowdScale, popView, C)
	local visit = Population.starArrival(pop, { visits = waiting, canSeat = function(venue, seated, zones, v)
		if isClub(venue) then
			-- the club places every member: the VIP floor's tiles and standing places, else the pit (Visit.clubRoom)
			return (Visit.clubRoom(v.members)) ~= nil
		end
		return Seating.choose(view, venue, seated, C, rng, zones, v.seating) ~= nil
	end }, now, C)
	if visit then
		local vp = newParty(visit, now)
		cm.entered(visit, Visit.handleFor(vp))
		task.spawn(arriveThread, vp)
	end
	local a = Population.arrival(pop, popView, now, C, rng)
	if a then
		task.spawn(arriveThread, newParty(a, now))
	end
	local e = Population.eventArrival(pop, { event = eventOn, extras = extras, vipExtras = vipExtras,
		canSeat = canSeat }, now, C, rng)
	if e then
		task.spawn(arriveThread, newParty(e, now, true))
	end
	for _, p in Population.leavers(guests, popView, Seating.evictions(view, C), C) do
		Machine.handle(p, "Leave", now, C, rng)
	end
	-- a visit sent home leaves as an early party does; its fans come up lobbyDelay after it, and go when it does
	for _, p in table.clone(parties) do
		local going = p.state == "Leave" or p.state == "Gone"
		if p.visit and not going and p.visit.home then
			Machine.handle(p, "Leave", now, C, rng)
		elseif p.visit and not going and not p.fans and #p.visit.lobby > 0 and cm and cm.fansDue(p.visit, now) then
			p.fans = newParty({ members = p.visit.lobby, starParty = p, itinerary = { Visit.lobbyVenue } }, now)
			task.spawn(arriveThread, p.fans)
		elseif p.lobby and not going then
			local star = p.starParty
			if not partySet[star] or star.state == "Leave" or star.state == "Gone" then
				Machine.handle(p, "Leave", now, C, rng)
			end
		end
	end
	-- the event over: its dancers leave as any club party does (regroup inside the club's door, the lobby, a lift
	-- down), each once out of its arriving lift
	if not eventOn then
		for _, p in parties do
			if p.event and p.state ~= "Arrive" and p.state ~= "Leave" and p.state ~= "Gone" then
				Machine.handle(p, "Leave", now, C, rng)
			end
		end
	end
	for _, s in servers do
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
	for _, p in table.clone(parties) do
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
local started, why = pcall(scan, building)
if not started then
	warn("Life: no seat groups: " .. tostring(why))
end
task.spawn(spawnStaff)
started, why = pcall(warm, os.clock())
if not started then
	warn("Life: the warm start: " .. tostring(why))
end
while alive do
	local ok, err = pcall(pass)
	if not ok then
		warn("Life: " .. tostring(err))
	end
	task.wait(C.ControlTick)
end
