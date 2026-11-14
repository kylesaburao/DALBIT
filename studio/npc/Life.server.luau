--!strict
-- The house's NPCs (phase 6a, docs/detail-notes/6a/README.md, README section 14 "HOUSE LIFE"): customer parties and
-- the staff, run by the pure modules of ServerScriptService.DalbitNpcs (Machine, Service, Seating, Population, Staff,
-- SeatGroups, HouseRules) with NpcBody and NpcWalk for the bodies, Claims for every reserved seat and pit spot and
-- HouseLooks for the looks; the lifts only through ServerScriptService.DalbitLifts.Lifts' contract (arrive, depart and
-- their tickets). Values come from Kit.Npc (and Kit.Lifts' floors); geometry from Plan, never typed. The NPCs live in
-- Workspace.DalbitHouse (outside the Building, so its snapshot is unchanged, and not DalbitCrowd, which ClubLife clears).
--
-- Client values: ReplicatedStorage.DalbitHouse (a Configuration) carries one attribute per Kit.Npc.Client entry and a
-- RemoteEvent HostLine, fired with the host's head at each greeting and with a head and a line for every other staff
-- chat bubble (StaffSpeech.say). Destroying this script removes both folders, frees its parties' claims, lets go of
-- the doors it holds open and hands back its lift tickets.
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
-- closed by the glass, or a U booth's inner seat, from its seating group's end) is taken from its bench's open end:
-- the guest sits there and slides along the bench to its seat (NpcSlide: SlideTime per seat passed), once no one sits
-- on the way and no partymate is still to slide past it (LifeWalk's bench wait); leaving, it slides back and steps off
-- there. A party moves on when every guest is there or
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
-- lane's carries are the real ones. The park's tea attendant (brief 67) works SKY GATE's park, a staff site (a key that
-- is no lift floor's, Kit.Npc.ParkSite; LifeGeo.SITES from the park's page, absent: no post, warned): at its post by the
-- tea kiosk it makes every jeongja order (the jeongja's bar lane, Bar:Jeongja) and carries it over the stepping stones
-- by the park's route (FoodBus.setRoute on the site, Bars'), walking back to its pickup and post the same way, brings
-- the CHECK and tidies at the jeongja, with no restaurant staff and no lift; nobody clocks in for it (LifeClock), and
-- no ticket moves between the park and the restaurant (LifeFood's move). A player sitting at a free table gets a
-- server's visit once per sitting.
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
-- ride, waits there (Staff's AtPickup) and asks the tray off when the car opens. A ride-along floor's tray (Kitchen.ride;
-- no floor has one now) is loaded by a main-floor server (its Lift is in Kit.Food.Kitchen.RideZone) who then rides with it
-- (Staff's Riding; LifeWalkers.ride, the one riding step: a rider ticket on the service car, Lifts.depart with the service
-- bank, the tray loaded during its boarding hold; with no car, set onto the floor's landing), carries it from the
-- landing to the table and comes home the same way (its Returning while away: walk to the landing, ride to its post's
-- floor, walk to its post). A player's CHECK at a table on that floor no server there covers (FoodBus.bill) is a
-- Bill in RideZone with the floor to ride to: its taker walks to the landing, rides up with no tray, walks to the
-- table and comes home the same way. On a floor or staff site with a route (FoodBus.setRoute) the walks to a table, to
-- the pickup, to the post and back to the landing follow it. A seat in no seat group (the jeongja's cushions) orders and
-- asks for the check as a one-seat table, its area its place. An order from a place with a bar (FoodBus.order's place, FoodBus.placeOf for a party)
-- sends its drinks to that bar's lane (Kitchen.lane) while a bartender's roster zones cover it: the bartender makes
-- them at its post and walks them to the seat, its Work loop the idle fill; the cart's post and pickup come from Plan
-- (CART_BAR_POST, CART_BAR_PICKUP) where it has them, and with none the cart's lane has no bartender, so its drinks go
-- the kitchen's way; a staff site's post and pickup come from its page. A party at a grill grills through FoodBus.npcGrill, a server acting at one sometimes helps
-- (FoodBus.help), and a guest eats only with food on its table. StaffBus (LifeClock: clockIn
-- by role or by roster names, clockOut, postOf, liftLoad, unload; LifeHost: greet) lets a clocked-in player stand in for
-- an NPC: any staff NPC on a lift floor, the posted ones and the host too, which leaves its post (a queue worker's jobs go back open)
-- and walks to its floor's service door, parked till clock-out, then walks back; while a player stands in for the host,
-- StaffBus.greet is the greeting, and StaffBus.unload takes a lower-floor tray off the service car for a player at its
-- pickup.
-- Counts: ServerStorage.<Kit.Npc.StatsFolder> carries NpcWalk.stats as attributes, written every StatsTick seconds.
-- Its attribute Kit.Npc.Waiting.Trace, when a Play run sets it true, has Life print each leaving party's waiting spots
-- (plan x and y, door) as it gathers and where a halted Board walk stopped.
--
-- Walla: each walla zone's Building.Sound.Sound_<zone> gets WallaLevel (0..1) from its seat zones' seated count (5d's
-- beds read it); a missing model is skipped. Every NPC here carries the CollectionService tag Kit.Npc.Tag.
--
-- The code (6b3-L, the Life split): this script is the wiring (the modules' start in the original order, the
-- controller's tick, the start); the house lives in ModuleScripts beside it, each a section of the old script, each
-- `--!strict` with its contract in its header. They share one state table (LifeState: every value set at start or
-- changed while the house runs, read as S.x) and one names table (LifeNames), and call one another only downward:
--   LifeNames, LifeDeps, LifeState      -- the names; the modules required once, in order; the shared state
--   LifeGeo, LifeSetup, LifeLinks       -- geometry; the folders, values, books, crowd level and club event; the other
--                                       -- systems found on first use
--   LifeBuilding, LifePlaces, LifeBodies -- the Building's tables and doors; the places from Plan; bodies and animation
--   LifeWalk, LifeClub                  -- doors and walking; the club
--   LifeParties, LifeCelebParty, LifeWalkers -- the party records; a celebrity visit's party (Visit.x); the walkers
--   LifeFood                            -- the food (Food.x), FoodBus' fills
--   LifeClock                           -- StaffBus' fills: clocking in and out, the posts, the lift's load and unload
--   LifeJobs                            -- the table jobs (FoodBus.postJob and JobDone), their spots and held props
--   LifeTidy                            -- the servers' tidy: the empty glasses and cups collected on their rounds
--   LifeArrive, LifeSeek, LifeLeave, LifePartyStep, LifeWarm -- a party's steps by state, its step, the warm start
--   LifeStaff, LifeHost, LifeVisits     -- the staff, the host, visits, walla and doors
--   LifeController                      -- the pass and the teardown
-- At start it publishes the NPC animation switch for the clients (NpcAnimSwitch.publish, Kit.Npc.ClientAnim; the
-- server's own readers read Kit, NpcAnimSlots.enabled).
-- Mirror of studio/npc/Life.server.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DalbitNpcs = script.Parent
local C = (require(DalbitNpcs.LifeDeps) :: any).Kit.Npc
-- the switch's mirror for the clients: whether they play the NPCs' animation (Kit.Npc.ClientAnim)
local NpcAnimSwitch = require(ReplicatedStorage.DalbitNpcs.NpcAnimSwitch)
NpcAnimSwitch.publish(C.ClientAnim == true)
local S = require(DalbitNpcs.LifeState) :: any
local LifeSetup = require(DalbitNpcs.LifeSetup) :: any
local LifeBuilding = require(DalbitNpcs.LifeBuilding) :: any
local LifePlaces = require(DalbitNpcs.LifePlaces) :: any
local LifeFood = require(DalbitNpcs.LifeFood) :: any
local LifeClock = require(DalbitNpcs.LifeClock)
local LifeJobs = require(DalbitNpcs.LifeJobs) :: any
local LifeTidy = require(DalbitNpcs.LifeTidy)
local LifeWarm = require(DalbitNpcs.LifeWarm) :: any
local LifeStaff = require(DalbitNpcs.LifeStaff) :: any
local LifeHost = require(DalbitNpcs.LifeHost) :: any
local LifeController = require(DalbitNpcs.LifeController) :: any

-- the client values and folders, the modules' values, the books, the Building, the crowd level and the club event
LifeSetup.init()
script.Destroying:Connect(LifeController.teardown)
-- the host's post and a visit photographer's, found on the floor
LifePlaces.init()
-- a player leaving, the host desk's lead
LifeHost.init()
-- the food: a player's orders, moves and CHECKs, the parked folder
LifeFood.init()
script.Destroying:Connect(LifeFood.teardown)
-- the staff a player stands in for: StaffBus' clocking in and out, posts, lift load and unload
LifeClock.init()
-- the table jobs: FoodBus.postJob (cleared at the teardown)
LifeJobs.init()
-- the servers' tidy: the empty glasses and cups' tag (its connections go at the teardown)
LifeTidy.init()

-- ---------------------------------------------------------------- start
local started, why = pcall(LifeBuilding.scan, S.building)
if not started then
	warn("Life: no seat groups: " .. tostring(why))
end
task.spawn(LifeStaff.spawnStaff)
started, why = pcall(LifeWarm.warm, os.clock())
if not started then
	warn("Life: the warm start: " .. tostring(why))
end
while S.alive do
	local ok, err = pcall(LifeController.pass)
	if not ok then
		warn("Life: " .. tostring(err))
	end
	task.wait(C.ControlTick)
end
