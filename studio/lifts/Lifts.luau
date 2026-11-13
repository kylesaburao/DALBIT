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
-- Kit.Lifts.Service.Floors that are live (150, 151 and 181) and takes only the rider tickets depart names it for. A
-- car meets each of its floors' landings through a door: a passenger car through its one door
-- (Lifts.doors) on every floor, the service car through the core face's service door its floor's landing names
-- (Lifts.serviceDoors: 150's north face, 151's and 181's west), a door wall of its own for each face.
-- The tower banks (Kit.Lifts.Towers, LiftTowers' records; brief 42): banks in other towers and below the street, each
-- on its own floors (never Kit.Lifts.Floors'), doors, shafts, car names and numbers, home floor and cab size, its
-- landings, call panels, displays and directory plate on its own floors only, its lobbies' leaves tagged to its own
-- cars; no NPC tickets ride one. Each starts on its own lobbies (under Workspace, found at start): one with a lobby
-- missing or bad data warns and stays off, and Moonlight's banks stay off (warned) when Workspace.Dalbit.Building or
-- two of its lobbies are missing, without stopping the tower banks. The bank records and their start are LiftBanks'.
--
-- The contract (agreed with phase 6a):
--   - floors are strings, the keys of Kit.Lifts.Floors: "151" is the main floor (the spawn floor), "150" the lower
--     floor; "G" and "181" once their lobbies are built;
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
--     With bank = Kit.Lifts.Service.Bank (a rider ticket: a server riding the service car, 6b2's 181), floor and to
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
-- with its landing's; it moves only by PivotTo, never visibly: at a ride's end with everyone inside (the stationary
-- ride), and empty when summoned. Whatever is parented under a car's model (the service car's trays) moves with it.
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
--     En_<key> per floor; Towers, Tower_<bank> and each tower floor's N_, Ko_, En_ and Fig_ (LiftConfig's); GroundN (the street's counter number); LeafTag, DisplayTag, CallTag, PlayerAttribute, RideFar, HeldAttribute, HeldTag, HeldPulse,
--     InvertStates, LoadQuiet, LoadQuietMost; every Kit.Lifts.Hud and Kit.Lifts.Rumble entry; HeldOff and HeldLit (the held strips' colours,
--     Kit.Finish.LiftHeldOff and LiftHeldLit). The HUD's look is the house UI kit's (ReplicatedStorage.DalbitDisplay,
--     Kit.Display).
--   Cars.<car> (Configuration per car): Bank; Number (its car number, Kit.Lifts.Numbers); Floors (its bank's floors,
--     lowest first, comma-separated: the HUD's floor buttons); Floor (where it stands; a ride's start floor while
--     riding), Dir (1, -1, 0), Riding, RideFrom, RideTo, RideT0, RideDuration (riding only); Ride (the ride's number,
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
--   Leaves and their seam strips (tagged LeafTag): LiftCar, LiftSlide (the world offset fully open: sideways for the
--     passenger leaves, straight up for the service lift's, LiftBuild.rise), and LiftFloor (a landing's) or LiftShut (a
--     car's: its shut CFrame in its Cab's frame); a service car gate and its stiffeners also LiftServes (the floors
--     whose landing door its wall meets, comma-separated). Displays (tagged DisplayTag): LiftCar, and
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
local LiftBanks = require("./LiftBanks")
local LiftBuild = require("./LiftBuild")
local LiftBodies = require("./LiftBodies")
local LiftConfig = require("./LiftConfig")
-- the shared limiter and its warning, from their fixed paths (types only, never run)
type LimiterApi = typeof(require(ReplicatedStorage.DalbitShared.Limiter))
type SayOnceApi = typeof(require(ReplicatedStorage.DalbitShared.SayOnce))
local shared = ReplicatedStorage:WaitForChild(N.Module.Shared)
local Limiter = require(shared:WaitForChild(N.Module.Limiter)) :: LimiterApi
local SayOnce = require(shared:WaitForChild(N.Module.SayOnce)) :: SayOnceApi

local Plan = Kit.Plan
local L = Kit.Lifts
local ATTR, ACTION, DOOR = N.Attr, N.Action, Dispatch.Door
-- LiftRequest's per-player limiter (onRequest), keyed by the action; Lifts.start drops a leaving player's record
local requests = Limiter.new(LiftRules.requestGaps(ACTION, L.RequestGap), SayOnce.new(warn))
local localXY, planZ, rootsIn, inside = LiftBodies.localXY, LiftBodies.planZ, LiftBodies.rootsIn, LiftBodies.inside
local rootOf, aboardInCab, stand, carry = LiftBodies.rootOf, LiftBodies.aboardIn, LiftBodies.stand, LiftBodies.carry

type Dispatcher = Dispatch.Dispatcher
type State = Dispatch.State
type Event = Dispatch.Event
type Door = LiftGeometry.Door
type Point = LiftGeometry.Point
type Doorway = LiftBuild.Doorway
-- the banks and cars Lifts runs (LiftBanks'), and a ride's arrival wait (loadRide) and destination focus
type Bank = LiftBanks.Bank
type Car = LiftBanks.Car
type Wait = LiftBanks.Wait
type Focus = LiftBanks.Focus
-- an NPC ticket's record (tend, overrule, spots): its car and floor, and as it applies: expires (an arrival's
-- reservation's end), shutUntil (when a car held shut opens) and unshut, hold (a hold on the doors, Dispatch.hold's
-- key), untilEmpty (held till no NPC is in the cab), spots (the plan points it gave out); finish ends it
type TicketRec = {
	car: Car,
	floor: string,
	expires: number?,
	shutUntil: number?,
	hold: boolean?,
	untilEmpty: boolean?,
	spots: { Point }?,
	lost: boolean?, -- an arrival's car was taken by a player's hall call (Dispatch's Unreserved): it is not this one's
	finish: () -> (),
	unshut: () -> (),
}
-- a party call (joinCall): its key, bank, floor and way, its car's name once known, when it was last pressed and how
-- many parties wait on it
type Call = { key: string, bank: Bank, floor: string, dir: number, car: string?, t0: number, parties: number }
-- a player carried by a ride's move: the car, the floor it carried them to and their root in its Cab's frame
type Carried = { car: Car, floor: string, offset: CFrame }

local started, ready = false, false
local live: { [string]: boolean } = {} -- floor key -> true for Moonlight's floors the lifts serve (the tickets')
local banks: { Bank } = {}
local cars: { [string]: Car } = {} -- car name -> its record
local tickets: { [TicketRec]: boolean } = {} -- NPC ticket record -> true
-- the NPC parties' hall calls, callKey -> its Call: every party departing one floor one way shares one call, on one
-- passenger bank, or on the service bank for its riders (Lifts.depart)
local partyCalls: { [string]: Call } = {}

-- a party call's key: "<floor>_<Ways[dir]>" on the passenger banks (one call across both, Lifts.assignedCar's), the
-- service bank's lamp name (Kit.Lifts.hallName) for its riders, which Lifts.assignedCar never reads
local function callKey(service: Bank?, floor: string, dir: number): string
	return if service ~= nil then L.hallName(service.name, floor, dir) else LiftRules.partyKey(floor, L.Ways[dir])
end
local halls: Configuration? = nil -- ReplicatedStorage.DalbitLifts' HallsName Configuration (clientSide)
local carried: { [Player]: Carried } = {} -- player -> how a ride's move carried them
local clock = 0 -- the last time handed to the dispatches

-- the server clock, never going backwards (Dispatch asserts it). Every Dispatch call reads it at the call: a time read
-- earlier is never passed on, since any call in between (a ticket's finish) may have handed the dispatch a later one
local function now(): number
	clock = math.max(clock, workspace:GetServerTimeNow())
	return clock
end

-- waits until done() or the os.clock deadline, polling every Scan; whether done() came true
local function waitFor(done: () -> boolean, deadline: number): boolean
	while not done() do
		if os.clock() >= deadline then
			return false
		end
		task.wait(L.Scan)
	end
	return true
end

-- everyone aboard car: model -> root (LiftBodies.aboardIn, at the car's floor)
local function aboardIn(car: Car): { [Model]: BasePart }
	return aboardInCab(car.cab, car.shaft, car.at, car.bank.levels[car.at], car.bank.frame)
end

local function stateOf(car: Car): State
	return Dispatch.state(car.bank.d, car.name)
end

-- car's doorway onto floor's landing (LiftBuild's: { leaves, zone, zoneSize, serves }): a passenger car's one, the
-- service car's in the wall whose door meets floor's
local function doorwayAt(car: Car, floor: string): Doorway
	for _, way in car.doorways do
		local serves = way.serves
		if serves == nil or serves[floor] then
			return way
		end
	end
	error("Lifts: " .. car.name .. " has no doorway onto " .. floor)
end

-- the roots whose bounds touch car's doorway where it stands (the door line's box: model -> root)
local function inDoorway(car: Car): { [Model]: BasePart }
	local way = doorwayAt(car, car.at)
	return rootsIn(car.cab.CFrame * way.zone, way.zoneSize)
end

-- whether a body (its root) holds car's doors open (Lifts.holdsDoor)
local function inDoor(car: Car, root: BasePart): boolean
	local model = root.Parent
	local touches = model ~= nil and inDoorway(car)[model :: Model] == root
	return Lifts.holdsDoor(touches, inside(car.cab, root.Position))
end

-- the car's leaves onto floor and its landing's leaves there collide (doors shut) or not (open, opening or closing)
local function collide(car: Car, floor: string, on: boolean)
	for _, leaf in doorwayAt(car, floor).leaves do
		leaf.CanCollide = on
	end
	local landing = car.landing[floor]
	if landing ~= nil then
		for _, leaf in landing do
			leaf.CanCollide = on
		end
	end
end

-- the players among riders (aboardIn(car)) with their roots' places in car's Cab's frame: model -> offset (RideStart's
-- record)
local function boardedIn(riders: { [Model]: BasePart }, car: Car): { [Model]: CFrame }
	local out = {}
	for model, root in riders do
		if Players:GetPlayerFromCharacter(model) ~= nil then
			out[model] = car.cab.CFrame:ToObjectSpace(root.CFrame)
		end
	end
	return out
end

-- moves the car to floor by PivotTo and everyone aboard (aboardIn) with it, landing to landing (LiftBodies.carry).
-- A player aboard as the ride started (car.boarded) whom the server no longer sees aboard (a lagging client's stale
-- position: the doors were shut all ride) is set at their place in the cab as it started, so they ride with it
local function moveTo(car: Car, floor: string)
	if car.at == floor then
		return
	end
	local from, to = car.bank.landings[car.at], car.bank.landings[floor]
	local riders = aboardIn(car)
	LiftBodies.carryCar(car.model, from, to)
	for model in riders do
		model:PivotTo(carry(from, to, model:GetPivot()))
	end
	local boarded = car.boarded
	if boarded ~= nil then
		for model, offset in boarded do
			local humanoid, root = rootOf(if model.Parent ~= nil then model else nil)
			if (riders[model] :: BasePart?) == nil and humanoid ~= nil and humanoid.Health > 0 and root ~= nil then
				model:PivotTo(car.cab.CFrame * offset * root.CFrame:ToObjectSpace(model:GetPivot()))
				root.AssemblyLinearVelocity = Vector3.zero
				riders[model] = root
			end
		end
	end
	car.boarded = nil
	for model, root in riders do
		local player = Players:GetPlayerFromCharacter(model)
		if player ~= nil then
			carried[player] = { car = car, floor = floor, offset = car.cab.CFrame:ToObjectSpace(root.CFrame) }
		end
	end
	car.at = floor
end

-- n CFrames on floor in front of car's landing door there (Lifts.front), facing into the hall (its bank's frame's)
local function exitsAt(car: Car, floor: string, n: number): { CFrame }
	local landing = car.bank.landings[floor]
	local door = car.doors[floor]
	local o = Lifts.outward(door)
	local out = {}
	for k, p in Lifts.front(door, n, L) do
		out[k] = LiftBuild.facing(car.bank.frame, p, o, landing)
	end
	return out
end

-- a ticket's step out of car at floor for its k-th of n guests (Lifts' contract: stepOut): the doorway's middle on the
-- cab's door line, the front row's middle (Lifts.through) and the k-th front point (Lifts.front), floor points on
-- floor's landing through its bank's frame
local function stepOutAt(car: Car, floor: string, k: number, n: number): { Vector3 }
	local landing, door, frame = car.bank.landings[floor], car.doors[floor], car.bank.frame
	local o = Lifts.outward(door)
	local points = Lifts.through(door, car.shaft, L)
	table.insert(points, Lifts.front(door, math.max(n, k), L)[k])
	local out = {}
	for i, p in points do
		out[i] = LiftBuild.facing(frame, p, o, landing).Position
	end
	return out
end

-- the players' characters aboard car (aboardIn): model -> root
local function playersIn(car: Car): { [Model]: BasePart }
	local out = {}
	for model, root in aboardIn(car) do
		if Players:GetPlayerFromCharacter(model) ~= nil then
			out[model] = root
		end
	end
	return out
end

-- every player in car's Cab set out in front of its doors on floor (the rider keep ran out)
local function setOut(car: Car, floor: string)
	local list: { { model: Model, root: BasePart } } = {}
	for model, root in playersIn(car) do
		table.insert(list, { model = model, root = root })
	end
	local exits = exitsAt(car, floor, #list)
	for k, body in list do
		carried[Players:GetPlayerFromCharacter(body.model) :: Player] = nil
		stand(body.model, body.root, exits[k])
	end
end

-- whether car carries cargo: anything parented under its model that LiftBuild did not build (the service car's trays)
local function carriesCargo(car: Car): boolean
	for _, child in car.model:GetChildren() do
		if car.fixtures[child] == nil then
			return true
		end
	end
	return false
end

-- The ride starting now (RideStart, riders = aboardIn(car)): the car is loading (Dispatch.loading: it lands with its
-- doors shut, ArrivalLoadMax at most from the ride's end) until its arrival is ready (car.arrival, this ride's wait,
-- ride = car.loads, published as the car state's Ride). That waits on each player aboard until their client reports
-- the destination streamed in (LiftRequest's Loaded with this ride's number: LiftClient) and, when the car carries an
-- NPC rider or cargo, on the settle: SettleHold from the ride's move (RideEnd arms it), so every carried body and tray
-- stands in the cab before the doors open. The destination streams in while the ride runs: each player gets the car's
-- landing at the destination as an added replication focus (Player:AddReplicationFocus; their character stays one)
-- till RideEnd's move, and a RequestStreamAroundAsync there. A player who leaves, dies or respawns meanwhile is waited
-- on no more (arrive). A later ride's wait replaces an earlier one's
local function loadRide(car: Car, to: string, duration: number, riders: { [Model]: BasePart })
	local landings = car.bank.landings
	local destination = carry(landings[car.at], landings[to], car.cab.CFrame).Position
	car.loads += 1
	local wait: Wait = { ride = car.loads, players = {}, settling = carriesCargo(car), settleAt = nil }
	local landing = car.landing[to]
	local focus = if landing ~= nil then landing[1] else nil
	local carFocus: Focus? = if focus ~= nil then { part = focus, players = {} } else nil
	car.focus = carFocus
	for model in riders do
		local player = Players:GetPlayerFromCharacter(model)
		if player ~= nil then
			wait.players[player] = model
			if carFocus ~= nil and focus ~= nil then
				carFocus.players[player] = true
				local ok, err = pcall(player.AddReplicationFocus, player, focus)
				if not ok then
					warn("Lifts: AddReplicationFocus failed for " .. player.Name .. ": " .. tostring(err))
				end
			end
			task.spawn(pcall, player.RequestStreamAroundAsync, player, destination, duration + L.ArrivalLoadMax)
		else
			wait.settling = true
		end
	end
	car.arrival = wait
	Dispatch.loading(car.bank.d, car.name, next(wait.players) ~= nil or wait.settling, now())
end

-- the ride's destination focus taken off player, or off every player it was added for (player nil)
local function unfocus(car: Car, player: Player?)
	local f = car.focus
	if f == nil then
		return
	end
	local from: { [Player]: boolean } = if player ~= nil then { [player] = true } else table.clone(f.players)
	for p in from do
		if f.players[p] then
			f.players[p] = nil
			pcall(p.RemoveReplicationFocus, p, f.part)
		end
	end
end

-- car's arrival wait (loadRide), each Heartbeat and on a Loaded: the settle released SettleHold after the ride's move
-- (server clock); a player gone, dead or on a new character waited on no more; the car loaded once nothing is left
local function arrive(car: Car)
	local w = car.arrival
	if w == nil then
		return
	end
	local settleAt = w.settleAt
	if settleAt ~= nil and now() >= settleAt then
		w.settling = false
	end
	for player, model in w.players do
		local humanoid = if player.Character == model then rootOf(model) else nil
		if player.Parent == nil or humanoid == nil or humanoid.Health <= 0 then
			w.players[player] = nil
			unfocus(car, player)
		end
	end
	if next(w.players) == nil and not w.settling then
		car.arrival = nil
		Dispatch.loading(car.bank.d, car.name, false, now())
	end
end

local EVENT = Dispatch.Event
local function onEvent(e: Event)
	local car = cars[e.car]
	if e.kind == EVENT.DoorsOpening then
		collide(car, e.floor, false)
		car.arrival = nil -- loaded, or ArrivalLoadMax passed: a later Loaded for this ride is ignored
	elseif e.kind == EVENT.DoorsClosed then
		collide(car, e.floor, true)
	elseif e.kind == EVENT.RideStart then
		car.hum:Play()
		local riders = aboardIn(car)
		car.boarded = boardedIn(riders, car)
		loadRide(car, e.to, e.duration, riders)
		for player, rec in carried do
			if rec.car == car then
				carried[player] = nil
			end
		end
	elseif e.kind == EVENT.DoorsOpen then
		local opened = car.bank.opened
		if opened ~= nil then
			opened:Fire(e.floor)
		end
	elseif e.kind == EVENT.RideEnd then
		moveTo(car, e.at)
		unfocus(car) -- the riders' characters stand at the destination now: their own focus covers it
		local arrival = car.arrival
		if arrival ~= nil and arrival.settling then
			arrival.settleAt = now() + L.SettleHold -- the carried riders stand in the cab from the move
		end
		car.hum:Stop()
		car.chime:Play()
	elseif e.kind == EVENT.Strand then
		setOut(car, e.floor)
	elseif e.kind == EVENT.Unreserved then
		-- a player's hall call took an arrival's car before it stood ready: that ticket waits for another (Lifts.arrive)
		for rec in tickets do
			if rec.car == car then
				rec.lost = true
			end
		end
	elseif e.kind == EVENT.HallServed then
		-- a party call's car, when it was locked and served in one input (the lamp never named it)
		local rec = partyCalls[callKey(if car.bank.service then car.bank else nil, e.floor, e.dir)]
		if rec ~= nil and rec.bank == car.bank and rec.car == nil and e.t >= rec.t0 then
			rec.car = e.car
		end
	end
end

-- the car panel's buttons from its state s: a floor's lit while it is one of the car's calls, open while the doors
-- open, close while they close; each set only when it changes
local function carButtons(car: Car, s: State)
	local open, close, calls = LiftRules.buttonsWant(s.calls, s.doors)
	local want = { [car.buttons.open] = open, [car.buttons.close] = close }
	for key, button in car.buttons.floors do
		want[button] = calls[key] == true
	end
	for button, lit in want do
		if (car.lit[button] == true) ~= lit then
			car.lit[button] = lit
			LiftBuild.light(button, lit)
		end
	end
end

-- the car's state attributes, each set only when it changes, and its panel's buttons with them; an empty car standing at
-- another floor (summoned) is moved there first
local function publish(car: Car)
	local s = stateOf(car)
	if not s.riding and s.floor ~= car.at then
		moveTo(car, s.floor)
	end
	local values = LiftRules.stateValues(s, ATTR, L.HeldAttribute)
	values[ATTR.Calls] = table.concat(s.calls, N.Separator)
	local arrival = car.arrival
	values[ATTR.Ride] = if arrival ~= nil then arrival.ride else nil
	if values[ATTR.Calls] ~= car.shown[ATTR.Calls] or values[ATTR.DoorState] ~= car.shown[ATTR.DoorState] then
		carButtons(car, s)
	end
	-- each changed key written, and the keys absent from values (a standing car's ride, a shut car's door times) cleared
	for _, change in LiftRules.changes(car.shown, values) do
		car.shown[change.name] = change.value
		car.state:SetAttribute(change.name, change.value)
	end
end

-- the call panels' buttons, each lit while its bank's hall call its way waits at their floor (the panel's Lit while
-- either does); and the bank's calls on the Halls Configuration, <bank>_<floor>_<Ways[way]> (Dispatch.shown): the car
-- the call is locked to, or that served it while its doors are open there for it (brief 26 item 10: a call taken at
-- once by a car standing open shows it too), "" lit and unassigned, absent otherwise. Each set only when it changes.
-- The buttons go out as the call is served (lit); the LEDs and the coming car's pulse read Halls
local function callButtons(bank: Bank)
	local lamps = halls :: Configuration -- made before the dispatches step (Lifts.start)
	for floor, panel in bank.panels do
		for way, button in panel.buttons do
			local lit = Dispatch.lit(bank.d, floor, way)
			if (panel.lit[way] == true) ~= lit then
				panel.lit[way] = lit
				LiftBuild.light(button, lit)
			end
		end
		local any = Dispatch.lit(bank.d, floor)
		if panel.any ~= any then
			panel.any = any
			panel.part:SetAttribute(ATTR.Lit, any)
		end
	end
	for _, floor in bank.floors do
		for way in L.Ways do
			local attr = L.hallName(bank.name, floor, way)
			local lamp = Dispatch.shown(bank.d, floor, way)
			if bank.halls[attr] ~= lamp then
				bank.halls[attr] = lamp
				lamps:SetAttribute(attr, lamp)
			end
		end
	end
end

-- the void net for a player in no Cab: a root in a shaft's void (Lifts.void, at its bank's floors, each floor's in
-- its own plan terms in its bank's frame: LiftBodies.localXY and planZ) is set back in the cab that carried it while
-- that car stands at the floor it carried them to, else in front of the shaft's door on the nearest of its bank's floors
local function rescue(player: Player)
	local model = player.Character
	local _, root = rootOf(model)
	if model == nil or root == nil then
		carried[player] = nil
		return
	end
	for _, car in cars do
		local bank = car.bank
		for key, level in bank.levels do
			local p, z = localXY(root.Position, bank.frame, key), planZ(root.Position, key)
			local carZ = bank.heights[car.at] - bank.landings[key].frame.y0 -- the car's level in key's frame
			if Lifts.void(car.shaft, p, z, carZ, L.AboardReach, { [key] = level }, L.VoidDepth) then
				local rec = carried[player]
				if rec ~= nil and rec.car.at == rec.floor then
					local cf = rec.car.cab.CFrame * rec.offset
					model:PivotTo(cf * root.CFrame:ToObjectSpace(model:GetPivot()))
					root.AssemblyLinearVelocity = Vector3.zero
				else
					carried[player] = nil
					local floor = Lifts.nearest(bank.heights, root.Position.Y) :: string
					stand(model, root, exitsAt(car, floor, 1)[1])
				end
				return
			end
		end
	end
	carried[player] = nil -- out of every cab and every shaft: stepped out
end

-- who is in each Cab (occupied, the players' LiftCar, and whether any NPC is: car.npcs) and who stands in each open or
-- closing doorway (blocked: a body in the doorway whose root is not in the Cab)
local function scan()
	local inCar: { [Player]: string } = {}
	for _, car in cars do
		local riders = aboardIn(car)
		Dispatch.occupied(car.bank.d, car.name, next(riders) ~= nil)
		car.npcs = false
		local players = false
		for model in riders do
			local player = Players:GetPlayerFromCharacter(model)
			if player ~= nil then
				inCar[player] = car.name
				players = true
			else
				car.npcs = true
			end
		end
		Dispatch.aboard(car.bank.d, car.name, players, now())
		-- the doorway's bodies whatever the doors do, so a reopen or a shutting never restarts a body's count
		local present: { Model } = {}
		for model, root in inDoorway(car) do
			if Lifts.holdsDoor(true, inside(car.cab, root.Position)) then
				table.insert(present, model)
			end
		end
		if Lifts.doorBlocks(car.doorSince, present, stateOf(car).doors, now(), L) then
			Dispatch.blocked(car.bank.d, car.name, now())
		end
	end
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(L.PlayerAttribute) ~= inCar[player] then
			player:SetAttribute(L.PlayerAttribute, inCar[player])
		end
		if inCar[player] == nil then
			rescue(player)
		end
	end
end

-- whether a hold ticket's hold has ended: Dispatch has let it go (its time, or a rider's overrule), or it holds till the
-- party is out and the party has stepped out (the Scan's NPC riders): the doors may close
local function letGo(rec: TicketRec): boolean
	return LiftRules.letGo(rec.hold, function(): boolean
		return Dispatch.holding(rec.car.bank.d, rec.car.name, rec)
	end, rec.untilEmpty, rec.car.npcs)
end

-- the NPC tickets: an arrival's reservation ends at its time, and its car held shut at the floor opens at its shut
-- time (rec.shutUntil: SettleHold from ticket.open, at the latest the ticket's timeout and SettleHold past standing
-- ready); a hold (Dispatch.hold: a boarding party's, BoardHold at most, or a landed party's, ExitHold at most) ends with
-- Dispatch's (its time, or a rider's overrule), or once no NPC is left in the cab for a hold till the party is out
local STEP = LiftRules.Step
local function tend()
	local clockNow = os.clock()
	for rec in tickets do
		local step = LiftRules.ticketStep(rec.expires, rec.shutUntil, clockNow, function(): boolean
			return letGo(rec)
		end)
		if step == STEP.Unshut then
			rec.unshut()
		elseif step == STEP.Finish then
			rec.finish()
		end
	end
end

-- a rider's request (a floor, or close): every NPC ticket's hold on the car ends now, an arrival's reservation too
local function overrule(car: Car)
	for rec in tickets do
		if rec.car == car and rec.lost ~= true then
			rec.finish()
		end
	end
	Dispatch.overrule(car.bank.d, car.name, now())
end

-- up to n CFrames inside car on floor, behind its landing door there (Lifts.board: clear of every body in its cab and
-- of the spots other live tickets gave out there), facing that door (out) or into the car; and the plan points they
-- stand on
local function spots(car: Car, floor: string, n: number, out: boolean): ({ CFrame }, { Point })
	local taken: { Point } = {}
	for _, root in rootsIn(car.cab.CFrame, car.cab.Size) do
		table.insert(taken, localXY(root.Position, car.bank.frame, floor))
	end
	for rec in tickets do
		local given = rec.spots
		if rec.car == car and rec.floor == floor and given ~= nil then
			table.move(given, 1, #given, #taken + 1, taken)
		end
	end
	local landing = car.bank.landings[floor]
	local door = car.doors[floor]
	local o = Lifts.outward(door)
	local toward = if out then 1 else -1
	local points = Lifts.board(door, car.shaft, n, taken, L, Kit.Npc.AgentRadius)
	local list: { CFrame } = {}
	for k, p in points do
		list[k] = LiftBuild.facing(car.bank.frame, p, { toward * o[1], toward * o[2] }, landing)
	end
	return list, points
end

-- the banks 6a's tickets ride, in a random order
local function shuffled(): { Bank }
	local list: { Bank } = {}
	for _, bank in banks do
		if bank.tickets then
			table.insert(list, bank)
		end
	end
	return LiftRules.shuffle(list, math.random)
end

-- a client's request. Loaded (with a ride's number): the player's client has the ride's destination streamed in, taken
-- while the car's arrival wait is that ride's and waits on them (loadRide; a lagging client's position does not
-- matter); taken once per player and ride, it needs no limit, and a stale one never uses up the next. The HUD's,
-- through the limiter once the action checks out (requests: one per action's gap), honoured while the player is aboard
-- the car (aboardIn), a floor only when the car's bank serves it; a floor or close request overrules every NPC hold on
-- the car first
local function onRequest(player: Player, carName: unknown, action: unknown, floor: unknown)
	local car = if type(carName) == "string" then cars[carName] else nil
	if car == nil then
		return
	end
	if action == ACTION.Loaded then
		local w = car.arrival
		if w ~= nil and w.ride == floor and (w.players[player] :: Model?) ~= nil then
			w.players[player] = nil
			arrive(car)
		end
		return
	end
	local honoured = LiftRules.honoured(action, floor, car.bank.serves, ACTION)
	if honoured == nil or not requests.allow(player, honoured, os.clock()) then
		return
	end
	local character = player.Character
	if character == nil or (aboardIn(car)[character] :: BasePart?) == nil then
		return
	end
	local d = car.bank.d
	if honoured == ACTION.Floor then
		overrule(car)
		Dispatch.car(d, car.name, floor :: string, now())
	elseif honoured == ACTION.Open then
		Dispatch.doorOpen(d, car.name, now())
	elseif honoured == ACTION.Close then
		overrule(car)
		Dispatch.doorClose(d, car.name, now())
	end
end

-- each Heartbeat: the Scan and the tickets every Scan s, then each bank's arrivals, its dispatch's step and events, its
-- cars' state and its call panels
local nextScan = 0
local function heartbeat()
	local t = now()
	if t >= nextScan then
		nextScan = t + L.Scan
		scan()
		tend()
	end
	for _, bank in banks do
		for _, car in bank.cars do
			arrive(car)
		end
		for _, e in Dispatch.step(bank.d, now()) do
			onEvent(e)
		end
		for _, car in bank.cars do
			publish(car)
		end
		callButtons(bank)
	end
end

-- the Lift hold LiftBodies.place frees a rider from (LiftBodies.holdBy, in Lifts.start): a player the lifts carry (a
-- ride's move carried them: carried; or aboard as a ride started: a car's boarded), let go by forgetting them in both,
-- so no ride's end or void net sets them back in a cab (g2, brief 61 item 174)
local function carries(model: Model): boolean
	local player = Players:GetPlayerFromCharacter(model)
	if player ~= nil and carried[player] ~= nil then
		return true
	end
	for _, car in cars do
		local boarded = car.boarded
		if boarded ~= nil and (boarded[model] :: CFrame?) ~= nil then
			return true
		end
	end
	return false
end
local function forgetRider(model: Model)
	local player = Players:GetPlayerFromCharacter(model)
	if player ~= nil then
		carried[player] = nil
	end
	for _, car in cars do
		local boarded = car.boarded
		if boarded ~= nil then
			boarded[model] = nil
		end
	end
end

-- Builds the cars and landings, starts the dispatches and the Heartbeat loop. Called once by LiftServer; later calls do
-- nothing.
function Lifts.start()
	if started then
		return
	end
	started = true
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
		live[key] = true
	end
	local towers = LiftBanks.towers()
	if not moon and #towers == 0 then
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
	local states, remote, lamps = LiftConfig.make(floors, groups)
	halls = lamps

	if built ~= nil then
		banks = LiftBanks.moonlight(specs, built, doors, shafts, service, states, now)
		for _, bank in banks do
			for _, car in bank.cars do
				cars[car.name] = car
			end
		end
		LiftBanks.tagLandings(lobbies, doors, function(i: number): Car
			return cars[built.cars[i].name]
		end, banks[1].landings, banks[1].frame)
		if serviceSpec ~= nil then
			LiftBanks.tagServiceLandings(lobbies, serviceSpec, cars[serviceSpec.cars[1]])
		end
	end
	for _, run in towers do
		local bank = LiftBanks.tower(run, folder, states, now)
		table.insert(banks, bank)
		for _, car in bank.cars do
			cars[car.name] = car
		end
	end
	LiftBodies.exclude({ folder })
	LiftBodies.holdBy(LiftBodies.Holder.Lift, { holds = carries, free = forgetRider })

	-- the server's for its life: Lifts.start runs once, and the remote is its own
	remote.OnServerEvent:Connect(onRequest)
	Players.PlayerRemoving:Connect(requests.forget)
	RunService.Heartbeat:Connect(heartbeat)
	ready = true
end

-- The service lift's handle for ServiceLift (the kitchen's trays), or nil until Lifts.start has built its car: floors
-- (its live floors, lowest first); model (its car's Model: whatever is parented under it rides with it); slots (its
-- rack's places, LiftBuild.service's: { part, at }); state() (its car's Dispatch.state); call(floor, dir?) (a hall call
-- there way dir, as its call panel's button; with no dir, the way toward the car, Lifts.toward, from where it stands or
-- the end of its ride); send(floor) (a car call, as its panel's floor button); opened (an RBXScriptSignal: (floor) each
-- time its doors finish opening). call and send ignore a floor it does not serve.
local serviceHandle: ServiceHandle? = nil
function Lifts.service(): ServiceHandle?
	if not ready or serviceHandle ~= nil then
		return serviceHandle
	end
	for _, bank in banks do
		local opened = bank.opened
		if opened ~= nil then
			local car = bank.cars[1]
			serviceHandle = {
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
						Dispatch.hall(bank.d, floor, way, now())
					end
				end,
				send = function(floor: string)
					if bank.serves[floor] then
						Dispatch.car(bank.d, car.name, floor, now())
					end
				end,
				opened = opened.Event,
			}
		end
	end
	return serviceHandle
end

-- ---------------------------------------------------------------- 6a's tickets

-- an arriving party's car: summoned at start on a bank the tickets ride (moved there at once, behind its shut doors),
-- given a car call to floor when start is another floor (the ride up, shut; reserved, it lands shut at floor); nil
-- while no bank has one free
local function summonCar(start: string, floor: string): Car?
	for _, bank in shuffled() do
		local id = Dispatch.summon(bank.d, start, now())
		if id ~= nil then
			local car = cars[id]
			publish(car)
			if start ~= floor then
				Dispatch.car(bank.d, car.name, floor, now())
			end
			return car
		end
	end
	return nil
end

function Lifts.arrive(floor: string, n: number, timeout: number, from: string?): ArriveTicket?
	local deadline = os.clock() + timeout
	if not waitFor(function()
		return ready
	end, deadline) or not live[floor] then
		return nil
	end
	-- where the car is summoned: from, when it is another live floor (the car then rides up), else floor
	local start = if from ~= nil and from ~= floor and live[from] then from else floor
	local summoned: Car? = nil
	waitFor(function()
		summoned = summonCar(start, floor)
		return summoned ~= nil
	end, deadline)
	if summoned == nil then
		return nil
	end
	-- the ticket's car: another one when a player's hall call takes it before it stands ready (standReady)
	local car: Car = summoned
	-- the reservation; shutUntil, once the car stands ready, when it opens (tend); unshut opens it
	local rec: TicketRec
	local function unshut()
		rec.shutUntil = nil
		Dispatch.open(car.bank.d, car.name, now())
	end
	rec = {
		car = car,
		floor = floor,
		expires = os.clock() + timeout + L.OpenHold,
		shutUntil = nil,
		unshut = unshut,
		finish = function()
			if tickets[rec] then
				tickets[rec] = nil
				if rec.lost == true then
					return -- its car went to a player's call, and no other came: there is nothing to let go
				end
				if rec.shutUntil ~= nil then
					unshut() -- a car held shut for its party never ends shut with it
				end
				Dispatch.release(car.bank.d, car.name, now())
			end
		end,
	}
	tickets[rec] = true
	local ticket: ArriveTicket
	local isReady = false
	local function standReady(): boolean
		if isReady then
			return true
		end
		isReady = waitFor(function()
			if tickets[rec] == nil then
				return true
			end
			local s = stateOf(car)
			if rec.lost == true or not s.reserved then
				-- taken by a player's hall call (its Unreserved maybe not yet heard): the party waits for another car
				rec.lost = true
				local again = summonCar(start, floor)
				if again ~= nil then
					car, rec.car, rec.lost, ticket.car = again, again, nil, again.name
				end
				return false
			end
			return not s.riding and s.floor == floor and s.doors == DOOR.Closed
		end, os.clock() + timeout) and tickets[rec] ~= nil
		if not isReady then
			-- the car never stood at floor for the party (or the ticket ended first): no spots, and the car is let go
			ticket.spots = {}
			rec.finish()
			return false
		end
		-- firm: no player's hall call takes the car now the party is set in it; held shut till open, the ticket's timeout
		-- at most (then it opens as if open were called)
		Dispatch.firm(car.bank.d, car.name, now())
		rec.shutUntil = os.clock() + timeout + L.SettleHold
		ticket.spots = spots(car, floor, n, true)
		return true
	end
	ticket = {
		floor = floor,
		car = car.name,
		spots = spots(car, floor, n, true),
		ready = standReady,
		open = function(): boolean
			if not standReady() then
				return false
			end
			local shutUntil = rec.shutUntil
			if shutUntil ~= nil then
				rec.shutUntil = math.min(shutUntil, os.clock() + L.SettleHold)
			end
			local opened = waitFor(function()
				local s = stateOf(car)
				return s.floor == floor and s.doors == DOOR.Open
			end, os.clock() + timeout)
			if not opened then
				ticket.spots = {}
			end
			return opened
		end,
		aboard = function(p: Vector3): boolean
			return inside(car.cab, p)
		end,
		stepOut = function(k: number): { Vector3 }
			return stepOutAt(car, floor, k, n)
		end,
		done = function()
			rec.finish()
		end,
	}
	return ticket
end

-- presses a party call's hall button on its bank, learning its car when the press locks it to one or a car takes it
-- at once
-- a hall call's lamp while lit and not yet locked to a car (Dispatch.hall's and Dispatch.lamp's)
local UNASSIGNED = LiftRules.UNASSIGNED
local function press(call: Call)
	call.t0 = now()
	local id = Dispatch.hall(call.bank.d, call.floor, call.dir, call.t0)
	call.car = if id ~= UNASSIGNED then id else nil
end

-- the party call at floor way dir, joined: the one parties already wait on, else a new one, pressed: on the service
-- bank when given, else on the passenger bank whose lamp that way is lit (a player's call), else one with a car free
-- there (not riding, reserved or kept), else either (of the banks the tickets ride)
local function joinCall(floor: string, dir: number, service: Bank?): Call
	local key = callKey(service, floor, dir)
	local joined = partyCalls[key]
	if joined ~= nil then
		joined.parties += 1
		return joined
	end
	local bank: Bank
	if service ~= nil then
		bank = service
	else
		bank = LiftRules.pickBank(shuffled(), function(b: Bank): boolean
			for _, c in b.cars do
				if LiftRules.carFree(stateOf(c), floor) then
					return true
				end
			end
			return false
		end, function(b: Bank): boolean
			return Dispatch.lit(b.d, floor, dir)
		end)
	end
	local call: Call = { key = key, bank = bank, floor = floor, dir = dir, car = nil, t0 = 0, parties = 1 }
	partyCalls[key] = call
	press(call)
	return call
end

-- a party stops waiting on its call; the call is forgotten once no party waits on it
local function leaveCall(call: Call)
	call.parties -= 1
	if call.parties == 0 then
		partyCalls[call.key] = nil
	end
end

-- the car a party waiting on call boards, or nil while there is none to board: once its locked car has served the
-- call (the lamp no longer names it), that car standing open at the call's floor, not reserved or kept. Its car known
-- from the lamp; one that has served the call but left, shut its doors there or is kept for a player has the call
-- pressed again (that car again, or another).
local BOARD = LiftRules.Board
local function boardable(call: Call): Car?
	local lamp = Dispatch.lamp(call.bank.d, call.floor, call.dir)
	call.car = LiftRules.lampCar(call.car, lamp)
	local name = call.car
	local step = LiftRules.boardStep(name, lamp, function(id: string): State
		return stateOf(cars[id])
	end, call.floor)
	if step == BOARD.Board then
		return cars[name :: string]
	elseif step == BOARD.Press then
		press(call)
	end
	return nil
end

-- The number (Kit.Lifts.Numbers) of the car the NPC parties' call at floor way dir is locked to (or was served by,
-- while a party still waits for it to open), nil while no party's call waits there or it has no car yet
function Lifts.assignedCar(floor: string, dir: number): string?
	local way = L.Ways[dir]
	local call = if way ~= nil then partyCalls[LiftRules.partyKey(floor, way)] else nil
	if call == nil then
		return nil
	end
	call.car = LiftRules.lampCar(call.car, Dispatch.lamp(call.bank.d, floor, dir))
	local name = call.car
	return if name ~= nil then L.Numbers[name] else nil
end

function Lifts.depart(floor: string, n: number, timeout: number, to: string?, bankName: string?): DepartTicket?
	assert(bankName == nil or bankName == L.Service.Bank, "Lifts.depart: bank is nil or " .. L.Service.Bank)
	assert(
		bankName == nil
			or (
				table.find(L.Service.Floors, floor) ~= nil
				and to ~= nil
				and to ~= floor
				and table.find(L.Service.Floors, to) ~= nil
			),
		"Lifts.depart: a service ride is between two of Kit.Lifts.Service.Floors"
	)
	local deadline = os.clock() + timeout
	if not waitFor(function()
		return ready
	end, deadline) or not live[floor] then
		return nil
	end
	local call: Call
	if bankName ~= nil then
		-- the service car's riders: its bank's own call, toward to (both of its live floors)
		local service: Bank? = nil
		for _, bank in banks do
			if bank.service then
				service = bank
			end
		end
		if service == nil or not service.serves[floor] or not service.serves[to :: string] then
			return nil
		end
		call = joinCall(floor, Lifts.way(service.floors, floor, to), service)
	else
		-- every passenger bank serves the same live floors
		call = joinCall(floor, Lifts.way(shuffled()[1].floors, floor, to))
	end
	local found: Car? = nil
	waitFor(function()
		found = boardable(call)
		return found ~= nil
	end, deadline)
	leaveCall(call)
	if found == nil then
		return nil
	end
	local car: Car = found
	-- the party's spots, clear of everyone in the car and of the spots of any other party boarding it; then its hold,
	-- BoardHold at most (none when a rider has just overruled the car's holds: the party boards as the dwell allows)
	local list, points = spots(car, floor, n, false)
	local rec: TicketRec
	rec = {
		car = car,
		floor = floor,
		hold = true,
		spots = points,
		unshut = function() end, -- a boarding hold is never held shut
		finish = function()
			if tickets[rec] then
				tickets[rec] = nil
				Dispatch.unhold(car.bank.d, car.name, rec, now())
			end
		end,
	}
	local t = now()
	if Dispatch.hold(car.bank.d, car.name, rec, t + L.BoardHold, t) then
		tickets[rec] = true
	end
	-- the ride's destination: to, when it is another live floor
	local rides = to ~= nil and to ~= floor and live[to] == true
	-- whether the car has left floor or shut its doors there
	local function gone(): boolean
		local s = stateOf(car)
		return s.riding or s.floor ~= floor or s.doors == DOOR.Closed
	end
	-- whether the car stands opening or open at to
	local function openAt(): boolean
		local s = stateOf(car)
		return not s.riding and s.floor == to and (s.doors == DOOR.Opening or s.doors == DOOR.Open)
	end
	local held: TicketRec? = nil
	local ticket: DepartTicket
	ticket = {
		floor = floor,
		car = car.name,
		spots = list,
		exits = {},
		holding = function(): boolean
			return tickets[rec] ~= nil and Dispatch.holding(car.bank.d, car.name, rec)
		end,
		aboard = function(p: Vector3): boolean
			return inside(car.cab, p)
		end,
		inDoor = function(root: BasePart): boolean
			return inDoor(car, root)
		end,
		stepIn = function(k: number): { Vector3 }
			local out = stepOutAt(car, floor, k, n)
			local back = {}
			for i = #out, 1, -1 do
				table.insert(back, out[i])
			end
			return back
		end,
		stepOut = function(k: number): { Vector3 }
			assert(rides, "Lifts: a depart ticket steps out only at the floor it rides to")
			return stepOutAt(car, to :: string, k, n)
		end,
		release = function()
			rec.finish()
		end,
		gone = gone,
		close = function()
			rec.finish()
			if rides then
				Dispatch.car(car.bank.d, car.name, to :: string, now()) -- the party's ride down, lit as theirs
			end
			local until_ = os.clock() + timeout
			Dispatch.doorClose(car.bank.d, car.name, now())
			waitFor(gone, until_)
		end,
		landed = function(limit: number): boolean
			if not rides then
				return false
			end
			if not waitFor(openAt, os.clock() + limit) then
				return false
			end
			-- held open till no NPC is left in the cab, ExitHold at most; the landing points in front of the doors for
			-- any guest still in the car once they stop standing open (ticket.exiting)
			local exit: TicketRec
			exit = {
				car = car,
				floor = to :: string,
				hold = true,
				untilEmpty = true,
				unshut = function() end, -- a landed hold is never held shut
				finish = function()
					if tickets[exit] then
						tickets[exit] = nil
						Dispatch.unhold(car.bank.d, car.name, exit, now())
					end
				end,
			}
			held = exit
			ticket.exits = exitsAt(car, to :: string, n)
			local tHold = now()
			if Dispatch.hold(car.bank.d, car.name, exit, tHold + L.ExitHold, tHold) then
				tickets[exit] = true
			end
			return true
		end,
		exiting = function(): boolean
			return held ~= nil and openAt()
		end,
		out = function()
			if held ~= nil then
				held.finish()
			end
		end,
	}
	return ticket
end

return Lifts
