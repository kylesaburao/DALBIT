--!strict
-- The lifts (phase 5o; docs/detail-notes/5o/lifts.md): six passenger cars in two banks of three behind the lift
-- lobbies' doors, and the service lift (brief 22 B1: one car of its own bank in the core's SVC_LIFT, Kit.Lifts.Service);
-- one Dispatch per bank, the seamless ride, the call panels, the cars' HUD requests and the house NPCs' tickets. Every
-- lift interaction of the house's NPCs (ServerScriptService.DalbitNpcs.Life) goes through this module and only through
-- the contract below; the kitchen's trays go through ServiceLift (its own contract), which reaches the service car
-- through Lifts.service. Values come from Kit.Lifts (the floors with their levels and lobbies, the ride and door times,
-- the spots' spacing, the service lift's floors, doors and look), the doors and shafts from Plan.
--
-- The banks (Lifts.banks): each bank is its cars, the live floors it serves (lowest first), its own Dispatch on those
-- floors, a call panel on each of them, and whether 6a's tickets ride it (arrive, and depart without a bank, choose
-- among those). The passenger banks (West, East) serve every live floor and take tickets; the service bank serves
-- Kit.Lifts.Service.Floors that are live (150 and 151) and takes only the rider tickets depart names it for. A
-- car meets each of its floors' landings through a door: a passenger car through its one door
-- (Lifts.doors) on every floor, the service car through the core face's service door its floor's landing names
-- (Lifts.serviceDoors: 150's north face, 151's west), a door wall of its own for each face.
-- The tower banks (Kit.Lifts.Towers, LiftTowers' records; brief 42): banks in other towers and below the street, each
-- on its own floors (never Kit.Lifts.Floors'), doors, shafts, car names and numbers, home floor and cab size, its
-- landings, call panels, displays and directory plate on its own floors only, its lobbies' leaves tagged to its own
-- cars; no NPC tickets ride one. Each starts on its own lobbies (under Workspace, found at start): one with a lobby
-- missing or bad data warns and stays off, and Moonlight's banks stay off (warned) when Workspace.Dalbit.Building or
-- two of its lobbies are missing, without stopping the tower banks. The bank records and their start are LiftBanks'.
-- The park lift (Kit.Lifts.Park; brief 66 items 21.2 and 21.33): a bank of one car between the two fixed cabs of the
-- hall's tower, on stops of its own (ParkMain at 151, ParkCourt on J's court; never Kit.Lifts.Floors'), each with its
-- own landing door, call panel and display, published to the clients as a bank group (Towers, Tower_Park and its stops'
-- figures); no NPC tickets ride it. ParkLift reads the built lift (a missing one warns and the bank stays off) and
-- starts it.
--
-- The contract (agreed with phase 6a):
--   - floors are strings, the keys of Kit.Lifts.Floors: "151" is the main floor (the spawn floor), "150" the lower
--     floor; "G" once its lobby is built;
--   - Lifts.arrive(floor, n, timeout, from?) -> ticket (or nil on timeout). Takes an idle empty car of either passenger
--     bank (Dispatch summon: moved to floor at once, unseen, its doors shut, reserved). With from (a live floor other than
--     floor: the street, where the party came in), the car is summoned to from instead and given a car call to floor,
--     so it rides up shut, its displays counting, and lands shut at floor (a reserved car does: Dispatch). Either way
--     the car then stands at floor with its doors shut, held there for the party: it never opens by itself.
--     Players win: until the car so stands, a player's hall call that finds no car free may take it (Dispatch's
--     Unreserved); the ticket then summons another the same way within ticket.ready's wait (ticket.car names the car
--     it has), and once the car stands ready its reservation is firm (Dispatch.firm) and no call takes it.
--     ticket.ready() yields until the car so stands (at most timeout) and returns whether it does; ticket.spots = up to
--     n CFrames inside the car, on floor, facing its doors, clear of anyone in the car (Lifts.board; fewer when there is
--     no room), valid from then on (empty when ready fails: the car is then let go). The caller sets its guests at the
--     spots, in the shut car, then calls ticket.open(): the doors stay shut SettleHold from the call (the bodies reach
--     every client and settle), then open; it yields until they are open at floor (at most timeout) and returns
--     whether they opened, ticket.spots then empty if not. open() without ready() first calls ready() itself. The car
--     held shut opens anyway timeout and SettleHold after it stood ready (as if open were called then), or as the
--     ticket ends (done, its reservation's time, a rider's overrule), so no one is left shut in. The car stays open
--     while reserved. ticket.aboard(p) says whether a world point is in the car (as depart's). ticket.stepOut(k) is
--     guest k's (of n) straight step out of the car at floor, world floor points in order: the doorway's middle on the
--     cab's door line and the front row's middle (Lifts.through), then the k-th front point (Lifts.front), each through
--     the landing's frame. A guest walks it straight, not by a planned path: the navmesh's world-square voxels can
--     close a lift doorway on a turned landing. ticket.done() is called when the party is out (none of its guests
--     aboard): the car is released, dwells and closes.
--   - Lifts.depart(floor, n, timeout, to?, bank?) -> ticket (or nil on timeout). Without bank: a hall call at floor
--     on one passenger bank, its way (Lifts.way) toward to when given, else down (the street), or up on the lowest
--     floor. Every party departing one floor one way shares one call on one bank (a new one goes to the bank whose
--     lamp that way is lit, else one with a car free there, else either), so they wait for one car: the car Dispatch
--     locks the call to. It yields until that car has served the call and stands there with its doors open (not
--     another car of the bank opening there); when it served the call but left, shut its doors there or is kept for a
--     player, the call is pressed again. ticket.spots = up to n CFrames inside the car, past the door line, facing in,
--     clear of every body in the cab and every other party's spots there (Lifts.board; fewer
--     when there is no room). The ticket holds the doors open for the party's step in, BoardHold s at most:
--     ticket.holding() says whether it still does; ticket.aboard(p) whether a world point is in the car (rides with
--     it). ticket.close() ends the hold, shuts the doors with whoever is aboard and yields until they are shut (at most
--     timeout); ticket.inDoor(root) whether a body (its root part) holds the car's doors open (the door line,
--     Lifts.holdsDoor); ticket.stepIn(k) is guest k's straight step into the car at floor (arrive's stepOut there, the
--     other way: the k-th front point first, the cab's door line last); ticket.release() ends the hold with nobody
--     riding (no call; the doors close as their dwell allows); ticket.gone() says whether the car has left the floor or
--     shut its doors there. With to (a live floor
--     other than floor: the street), close() first gives the car a car call to to, so it rides down with the party's
--     call lit, as theirs, and the party rides in it, landing with its doors shut SettleHold past the ride's move (a
--     car carrying an NPC rides so: RideStart below); ticket.landed(timeout) then yields until the car's doors open at
--     to (true; false when they did not within timeout, or there is no ride) and holds them open until no NPC is left
--     in the cab (at most ExitHold s), or until ticket.out(), called when no one is stepping out; ticket.exiting() says
--     whether the car still stands open at to, and ticket.exits = n CFrames on to's floor in front of its doors
--     (Lifts.front), facing out, where the caller sets any guest still in the car once it no longer is;
--     ticket.stepOut(k) is guest k's straight step out at to (arrive's, an error without a ride). The car then
--     serves its car calls, any player's included, or stays idle.
--     With bank = Kit.Lifts.Service.Bank (a rider ticket: a server riding the service car), floor and to
--     must both be Kit.Lifts.Service.Floors (else an error; nil when either is not live): the call is the service
--     bank's, way toward to, every rider leaving floor that way sharing it, and the ticket is the same, its spots
--     inside the service car behind its landing door at floor (that floor's face: Lifts.serviceDoors) and its exits
--     in front of the door at to. The kitchen's trays (ServiceLift) ride the same car meanwhile: a tray's car call and
--     the rider's go to the one car, and a load during the boarding hold leaves the hold as it is.
--   - A rider's floor or close request (LiftRequest) ends every NPC ticket's hold on that car at once, an arrival's
--     reservation included (Dispatch.overrule), and the car takes none again till its doors shut: a player is never
--     kept waiting on NPCs.
--   - Someone in the doorway of open or closing doors keeps them open (Dispatch.blocked; Lifts.holdsDoor); a rider
--     whose root is in the Cab, its body over the door line at the cab's front edge, does not. A player may hold the
--     doors so; an NPC never past its party's boarding hold (Life sets any in the doorway off it as the hold ends).
--   - Every wait honours its timeout, so nothing strands. A ticket nobody hands back lets its car go: a boarding hold
--     after BoardHold, a landed one after ExitHold, an arrival after timeout + OpenHold (opening it first if it was
--     still held shut).
--   - No rider appears in an open car: the arrivals' guests stand in the shut car before ticket.open, and a ride
--     carrying any NPC body or cargo lands shut SettleHold past its move (RideStart below).
--   - A car kept for a player (Dispatch's rider keep: it arrived with them aboard and no car call or locked hall call
--     left, StrandTimeout s at most) gives no ticket: Lifts.depart presses its call again for another car.
--   - Lifts.assignedCar(floor, dir) -> string? the number (Kit.Lifts.Numbers) of the car the NPC parties' own call at
--     floor way dir is locked to (or served by, while a party still waits for its doors to open), nil while no party's
--     call waits there or it has no car yet. A passenger car's number is its door's index in Lifts.doors; never the
--     service lift's: it reads the passenger banks' party calls only, never a rider ticket's. A party waits by that
--     car's door (HouseRules.lobbySpots).
--
-- The cars. Lifts.doors(Plan) lists the six doors in Build/Core.luau's order (the west bank from the south, then the
-- east); car i (Kit.Lifts.CarName .. i) stands behind door i in its shaft (Lifts.shaft), built by LiftBuild into
-- Workspace.<Kit.Lifts.Folder> at Lifts.start with the call panels and landing displays of every floor whose lobby
-- (Kit.Lifts.Floors[key].lobby: a path under Workspace.Dalbit.Building, else under Workspace) is built; the other
-- floors are left out. The service car (Kit.Lifts.Service.CarName) fills SVC_LIFT (Lifts.serviceShaft), built there too
-- with a call panel beside its door on each of its floors. Every car starts at Kit.Lifts.MAIN. A car's floor is flush
-- with its landing's; the server moves it only by PivotTo: a teleporting bank's never visibly, at a ride's end with
-- everyone inside (the stationary ride), and empty when summoned; a moving bank's (Kit.Lifts.Kind.Moving: the park
-- lift) travels on every client (LiftGlide) while the server holds it at the ride's start, then sets it at GlideTo.
-- Whatever is parented under a car's model (the service car's trays) moves with it.
--
-- Each Heartbeat the dispatches step (time is workspace:GetServerTimeNow(), the clients' clock too) and their events
-- act:
--   DoorsOpening / DoorsClosed   the car's leaves onto that floor and its landing's leaves there stop and start
--                                colliding (they never move on the server: each client slides or raises them,
--                                LiftClient); DoorsOpening ends the last ride's arrival wait (a later Loaded for it
--                                is ignored)
--   DoorsOpen                    the service bank's opened signal fires (Lifts.service: ServiceLift's Arrived)
--   RideStart                    the hum plays; the players aboard are noted with their places in the cab (moveTo
--                                carries them even if the server no longer sees them aboard at RideEnd: a lagging
--                                client); the destination streams to every player inside while the ride runs (the
--                                car's landing there an added replication focus, and a RequestStreamAroundAsync),
--                                the car loading (Dispatch.loading) until each of them still in the game, alive, has
--                                reported it streamed in (LiftRequest's Loaded for this ride, the car state's Ride)
--                                and, when it carries an NPC (its root in the Cab) or cargo (a tray under its model),
--                                until SettleHold past RideEnd's move (loadRide, arrive): it lands with its doors shut
--                                till then, ArrivalLoadMax at most from RideEnd
--   RideEnd                      the car and everyone aboard move by the ride's height (the settle's SettleHold starts);
--                                the riders' added focus comes off (their characters stand there now); the hum
--                                stops; the chime plays. Each player carried is remembered with their place in the cab
--                                until the car next leaves or they step out
--   Strand                       the rider keep ran out: every player still aboard is set out in front of the
--                                car's landing door (Lifts.front), facing into the hall
--   HallServed                   an NPC party call's car, when the call was locked and served in one input
-- Aboard: a player any part of whom is in the car's Cab, or whose root is over the cab's floor within AboardReach
-- (mid-jump; Lifts.aboard); an NPC whose root is in the Cab. Every Scan s: who is aboard each car (occupied; whether a
-- player is: Dispatch.aboard; each player's LiftCar attribute; whether any NPC is) and who stands in each open or closing doorway, root outside the Cab (blocked); then the NPC
-- tickets whose holds have ended are let go. A body in a doorway holds the doors DoorHoldMax s at most from entering
-- it (Lifts.doorBlocks: it counts till Dwell short of that, and the dwell it last restarted runs out at DoorHoldMax),
-- then no more until it has left the doorway and come back, whatever the doors do meanwhile; nobody is pushed. The void net, in the same Scan: a player whose root is in a shaft
-- (Lifts.void: in its footprint at a landing, VoidDepth under a live floor to AboardReach over it, and not within
-- AboardReach over its car's floor) is set back in the cab that
-- carried them while it still stands at that floor (a lagging client's stale position after the ride's move), else in
-- front of that car's landing door on the nearest of its bank's floors (Lifts.nearest).
-- The buttons (LiftBuild's panels) are lit here, on the server, which replicates, by LiftBuild.light: a call panel's
-- button per way while its bank's hall call that way waits at its floor; a car panel's floor button while that floor
-- is one of the car's calls (a player's or an NPC ticket's), its open button while the doors open and its close button
-- while they close. Each call panel has a ProximityPrompt per way (LiftBuild's panel.prompts[way]): Dispatch.hall that
-- way as a player's call (Dispatch's Players win: with no car free it takes an arriving party's car).
--
-- To the clients (ReplicatedStorage.DalbitLifts; the cars stream, so their state is not on their models):
--   Config (Configuration): Floors (Moonlight's live floor keys, lowest first, comma-separated), N_<key>, Ko_<key>,
--     En_<key> per floor; Towers, Tower_<bank> and each tower floor's N_, Ko_, En_ and Fig_ (LiftConfig's); GroundN (the street's counter number); LeafTag, DisplayTag, CallTag, PlayerAttribute, RideFar, HeldAttribute, HeldTag, HeldPulse, Folder, Moving,
--     InvertStates, LoadQuiet, LoadQuietMost; every Kit.Lifts.Hud and Kit.Lifts.Rumble entry; HeldOff and HeldLit (the held strips' colours,
--     Kit.Finish.LiftHeldOff and LiftHeldLit). The HUD's look is the house UI kit's (ReplicatedStorage.DalbitDisplay,
--     Kit.Display).
--   Cars.<car> (Configuration per car): Bank; Kind (Kit.Lifts.Kind's); GlideSoft (a moving car's); Number (its car number, Kit.Lifts.Numbers); Floors (its bank's floors,
--     lowest first, comma-separated: the HUD's floor buttons); Floor (where it stands; a ride's start floor while
--     riding), Dir (1, -1, 0), Riding, RideFrom, RideTo, RideT0, RideDuration (riding only), RideCab (the destination
--     Cab CFrame on rides to or from the residence, false on other stationary rides, absent otherwise;
--     independent of the loading wait); GlideFrom, GlideTo (a
--     moving car's pivots at the ride's ends, CFrames, riding only); Ride (the ride's number,
--     from its start while its arrival waits: loadRide); Loading (landed, the doors shut till the ride's arrival is
--     ready); DoorState (Closed, Opening, Open, Closing),
--     DoorT0, DoorFrom (the fraction open at DoorT0), DoorDuration (Opening and Closing); Calls (its lit car calls,
--     comma-separated); <Kit.Lifts.HeldAttribute> (Config's HeldAttribute names it): true while the doors are held
--     open (Dispatch.state's held: an NPC party's hold, a reserved car, a reopen, or open past the plain dwell), false
--     once they start to close.
--   <Kit.Lifts.HallsName> (Configuration): every bank's hall lamps, attribute <bank>_<floor>_<Kit.Lifts.Ways[dir]>
--     (West_150_Up): the name of the car the call is locked to (it never changes while lit) or that served it, till
--     that car's doors begin to close there (Dispatch.shown: a call a car standing open takes at once names it too),
--     "" while lit and unassigned, absent otherwise. The call buttons go out as the call is served (Dispatch.lit).
--   LiftRequest (RemoteEvent): client -> server (car, action, floor), action "Floor" (with floor, one of its bank's),
--     "Open" or "Close", honoured only while the player is aboard that car; or (car, "Loaded", ride): the player's
--     client has that ride's destination streamed in (LiftClient), taken only while the car's arrival waits on that
--     ride and that player. Each player's Floor, Open and Close go through DalbitShared.Limiter, one per action per
--     Kit.Lifts.RequestGap seconds; Loaded is taken at most once per player and ride, so it needs no limit. A malformed,
--     refused or too-quick request is dropped without a word (a client's bad request is never the server's to report).
--   Leaves and their seam strips (tagged LeafTag): LiftCar, LiftSlide (the offset fully open: sideways for the
--     passenger leaves, straight up for the service lift's, LiftBuild.rise), and LiftFloor (a landing's, slide in
--     world space) or LiftShut (a car's, shut CFrame and slide in the Cab frame). A service car gate and its
--     stiffeners also have LiftServes (the floors whose landing door its wall meets, comma-separated).
--     Displays (tagged DisplayTag): LiftCar, and
--     LiftFloor (a landing's). Held strips (tagged HeldTag): LiftCar, and LiftFloor (a landing's). Call panels (tagged
--     CallTag): Lit (either way's hall call waits there).
--   Players: the LiftCar attribute (Kit.Lifts.PlayerAttribute) while they are aboard a car (the Scan).
--     A player with it set is a rider: their client turns every call panel's prompt off, and the server ignores a call
--     panel triggered by them. The NPCs' tickets call through Dispatch, not the prompts, so riders' calls alone are
--     ignored.
-- The geometry and rules on plain numbers (Lifts.at, Lifts.doors, Lifts.shaft, ... Lifts.toward) are LiftGeometry's,
-- re-exported here under the same names; the runtime's decisions on plain values (the state attributes and their
-- writes, the buttons, a rider's request, the NPC tickets' steps, a party call's bank and car) are LiftRules',
-- re-exported as Lifts.Rules; the records handed out (ArriveTicket, DepartTicket, ServiceHandle, Slot) are LiftTypes',
-- re-exported under the same names; the body queries are LiftBodies', the client values' publishing LiftConfig's;
-- every name the lifts publish or find is ReplicatedStorage.DalbitLifts.LiftNames'.
-- The runtime (docs/ops/architecture.md P7): this module is its facade, keeping this contract, the pure re-exports,
-- Lifts.start, Lifts.service and the tickets' entry points; each require of it makes its own state (LiftState.new: the
-- banks, cars, tickets, party calls, carried players, clock and limiter, its fields and their writers in LiftState's
-- header) and hands it to the parts, which keep none of their own:
--   LiftCars    a car and the bodies in it: doorways and collision, a ride's move and arrival wait, a ticket's spots,
--               steps and exits, the rider keep's setting out, the void net and the Lift hold
--   LiftLoop    the Heartbeat (the Scan, the NPC tickets' tending, the dispatches' events, the state attributes and
--               the buttons) and LiftRequest's handler
--   LiftArrive  Lifts.arrive's ticket
--   LiftDepart  Lifts.depart's ticket, the parties' shared hall calls and Lifts.assignedCar
-- They call down only (LiftArrive and LiftDepart -> LiftLoop -> LiftCars -> LiftState), and read the geometry from
-- LiftGeometry, never through Lifts.
-- Mirror of studio/lifts/Lifts.luau in the project folder (ServerScriptService.DalbitLifts.Lifts).
local LiftGeometry = require("./LiftGeometry")
local LiftRules = require("./LiftRules")
local LiftTypes = require("./LiftTypes")

local Lifts = {}

-- the records Lifts hands out (LiftTypes')
export type ArriveTicket = LiftTypes.ArriveTicket
export type DepartTicket = LiftTypes.DepartTicket
export type ServiceHandle = LiftTypes.ServiceHandle
export type Slot = LiftTypes.Slot

-- ---------------------------------------------------------------- pure
-- (LiftGeometry's: plain numbers, so the offline tests drive them)
Lifts.at = LiftGeometry.at
Lifts.doors = LiftGeometry.doors
Lifts.pick = LiftGeometry.pick
Lifts.front = LiftGeometry.front
Lifts.outward = LiftGeometry.outward
Lifts.through = LiftGeometry.through
Lifts.shaft = LiftGeometry.shaft
Lifts.depth = LiftGeometry.depth
Lifts.cab = LiftGeometry.cab
Lifts.board = LiftGeometry.board
Lifts.holdsDoor = LiftGeometry.holdsDoor
Lifts.doorHold = LiftGeometry.doorHold
Lifts.doorBlocks = LiftGeometry.doorBlocks
Lifts.ride = LiftGeometry.ride
Lifts.aboard = LiftGeometry.aboard
Lifts.inShaft = LiftGeometry.inShaft
Lifts.void = LiftGeometry.void
Lifts.nearest = LiftGeometry.nearest
Lifts.onBuilding = LiftGeometry.onBuilding
Lifts.serviceDoors = LiftGeometry.serviceDoors
Lifts.serviceShaft = LiftGeometry.serviceShaft
Lifts.banks = LiftGeometry.banks
Lifts.way = LiftGeometry.way
Lifts.toward = LiftGeometry.toward
-- (LiftRules': the runtime's decisions on plain values)
Lifts.Rules = LiftRules

-- ---------------------------------------------------------------- the runtime
if not script then
	return Lifts -- the offline tests: the pure part only
end
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

-- the lifts' names, the clients' own (Rojo puts studio/lifts/client in ReplicatedStorage.DalbitLifts)
local N = require(ReplicatedStorage.DalbitLifts.LiftNames)
-- Kit's type from its static path; the runtime require waits for it by name
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi
local Dispatch = require("./Dispatch")
local LiftArrive = require("./LiftArrive")
local LiftBanks = require("./LiftBanks")
local LiftBuild = require("./LiftBuild")
local LiftBodies = require("./LiftBodies")
local LiftCars = require("./LiftCars")
local LiftConfig = require("./LiftConfig")
local LiftDepart = require("./LiftDepart")
local LiftLoop = require("./LiftLoop")
local LiftState = require("./LiftState")
local ParkLift = require("./ParkLift")

local Plan = Kit.Plan
local L = Kit.Lifts
local stateOf = LiftState.stateOf

type State = Dispatch.State
type Car = LiftBanks.Car

-- this require's runtime state (LiftState: every module of the runtime reads and writes it through this one record)
local S = LiftState.new()

-- Builds the cars and landings, starts the dispatches and the Heartbeat loop. Called once by LiftServer; later calls do
-- nothing.
function Lifts.start()
	if S.started then
		return
	end
	S.started = true
	assert(L.SettleHold < L.ArrivalLoadMax, "Lifts: SettleHold must stay below ArrivalLoadMax, which caps a landing")
	assert(
		L.LoadQuiet < L.RideNear,
		"Lifts: LoadQuiet must stay below RideNear, so a loaded destination reports in a ride"
	)
	local floors, lobbies = LiftBanks.moonFloors()
	local moon = #floors >= 2
	if not moon then
		warn("Lifts: fewer than two of Moonlight's lift lobbies are built: its banks stay off")
		floors = {}
	end
	for _, key in floors do
		S.live[key] = true
	end
	local towers = LiftBanks.towers()
	local park = ParkLift.read()
	if not moon and #towers == 0 and park == nil then
		warn("Lifts: no bank has its lobbies built: the lifts stay off")
		return
	end
	-- Moonlight's banks (Lifts.banks): the passenger banks, and the service lift's while two of its floors are live
	local doors = Lifts.doors(Plan)
	local shafts: { LiftGeometry.Shaft } = {}
	for i, door in doors do
		shafts[i] = Lifts.shaft(Plan, door, L)
	end
	local specs: { LiftGeometry.BankSpec } = if moon then Lifts.banks(Plan, L, floors) else {}
	local serviceSpec: LiftGeometry.BankSpec? = nil
	for _, spec in specs do
		if spec.service then
			serviceSpec = spec
		end
	end
	local service: LiftBuild.ServiceBuild? = if serviceSpec ~= nil
		then { floors = serviceSpec.floors, doors = Lifts.serviceDoors(Plan, L), shaft = Lifts.serviceShaft(Plan, L) }
		else nil
	local built = if moon then LiftBuild.build(workspace, floors, doors, shafts, service) else nil
	local folder = if built ~= nil then built.folder else LiftBuild.folder(workspace)
	local groups: { LiftConfig.Group } = {}
	for _, run in towers do
		table.insert(groups, { id = run.spec.name, floors = run.spec.floors, served = run.served })
	end
	if park ~= nil then
		table.insert(groups, { id = park.spec.name, floors = park.spec.floors, served = park.served })
	end
	local states, remote, lamps = LiftConfig.make(floors, groups)
	S.halls = lamps

	if built ~= nil then
		S.banks = LiftBanks.moonlight(specs, built, doors, shafts, service, states, S.now)
		for _, bank in S.banks do
			for _, car in bank.cars do
				S.cars[car.name] = car
			end
		end
		LiftBanks.tagLandings(lobbies, doors, function(i: number): Car
			return S.cars[built.cars[i].name]
		end, S.banks[1].landings, S.banks[1].frame)
		if serviceSpec ~= nil then
			LiftBanks.tagServiceLandings(lobbies, serviceSpec, S.cars[serviceSpec.cars[1]])
		end
	end
	for _, run in towers do
		local bank = LiftBanks.tower(run, folder, states, S.now)
		table.insert(S.banks, bank)
		for _, car in bank.cars do
			S.cars[car.name] = car
		end
	end
	if park ~= nil then
		local bank = ParkLift.start(park, folder, states, S.now)
		table.insert(S.banks, bank)
		S.cars[bank.cars[1].name] = bank.cars[1]
	end
	LiftBodies.exclude({ folder })
	LiftBodies.holdBy(LiftBodies.Holder.Lift, {
		holds = function(model: Model): boolean
			return LiftCars.carries(S, model)
		end,
		free = function(model: Model)
			LiftCars.forgetRider(S, model)
		end,
	})

	-- the server's for its life: Lifts.start runs once, and the remote is its own
	remote.OnServerEvent:Connect(function(player: Player, carName: unknown, action: unknown, floor: unknown)
		LiftLoop.onRequest(S, player, carName, action, floor)
	end)
	Players.PlayerRemoving:Connect(S.requests.forget)
	RunService.Heartbeat:Connect(function()
		LiftLoop.heartbeat(S)
	end)
	S.ready = true
end

-- The service lift's handle for ServiceLift (the kitchen's trays), or nil until Lifts.start has built its car: floors
-- (its live floors, lowest first); model (its car's Model: whatever is parented under it rides with it); slots (its
-- rack's places, LiftBuild.service's: { part, at }); state() (its car's Dispatch.state); call(floor, dir?) (a hall call
-- there way dir, as its call panel's button; with no dir, the way toward the car, Lifts.toward, from where it stands or
-- the end of its ride); send(floor) (a car call, as its panel's floor button); opened (an RBXScriptSignal: (floor) each
-- time its doors finish opening). call and send ignore a floor it does not serve.
function Lifts.service(): ServiceHandle?
	if not S.ready or S.serviceHandle ~= nil then
		return S.serviceHandle
	end
	for _, bank in S.banks do
		local opened = bank.opened
		if opened ~= nil then
			local car = bank.cars[1]
			S.serviceHandle = {
				floors = bank.floors,
				model = car.model,
				slots = car.slots,
				state = function(): State
					return stateOf(car)
				end,
				call = function(floor: string, dir: number?)
					if bank.serves[floor] then
						local s = stateOf(car)
						local at = if s.riding then s.to :: string else s.floor
						local way = if dir ~= nil then dir else Lifts.toward(bank.floors, floor, at)
						Dispatch.hall(bank.d, floor, way, S.now())
					end
				end,
				send = function(floor: string)
					if bank.serves[floor] then
						Dispatch.car(bank.d, car.name, floor, S.now())
					end
				end,
				opened = opened.Event,
			}
		end
	end
	return S.serviceHandle
end

-- ---------------------------------------------------------------- 6a's tickets
-- (LiftArrive's and LiftDepart's, on this require's state)

function Lifts.arrive(floor: string, n: number, timeout: number, from: string?): ArriveTicket?
	return LiftArrive.arrive(S, floor, n, timeout, from)
end

-- The number (Kit.Lifts.Numbers) of the car the NPC parties' call at floor way dir is locked to (or was served by,
-- while a party still waits for it to open), nil while no party's call waits there or it has no car yet
function Lifts.assignedCar(floor: string, dir: number): string?
	return LiftDepart.assignedCar(S, floor, dir)
end

function Lifts.depart(floor: string, n: number, timeout: number, to: string?, bankName: string?): DepartTicket?
	return LiftDepart.depart(S, floor, n, timeout, to, bankName)
end

return Lifts
