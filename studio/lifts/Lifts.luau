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
--     while reserved. ticket.aboard(p) says whether a world point is in the car (as depart's). ticket.done() is called
--     when the party is out (none of its guests aboard): the car is released, dwells and closes.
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
--     Lifts.holdsDoor); ticket.release() ends the hold with nobody riding (no call; the doors close as their dwell
--     allows); ticket.gone() says whether the car has left the floor or shut its doors there. With to (a live floor
--     other than floor: the street), close() first gives the car a car call to to, so it rides down with the party's
--     call lit, as theirs, and the party rides in it, landing with its doors shut SettleHold past the ride's move (a
--     car carrying an NPC rides so: RideStart below); ticket.landed(timeout) then yields until the car's doors open at
--     to (true; false when they did not within timeout, or there is no ride) and holds them open until no NPC is left
--     in the cab (at most ExitHold s), or until ticket.out(), called when no one is stepping out; ticket.exiting() says
--     whether the car still stands open at to, and ticket.exits = n CFrames on to's floor in front of its doors
--     (Lifts.front), facing out, where the caller sets any guest still in the car once it no longer is. The car then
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
--   Config (Configuration): Floors (the live floor keys, lowest first, comma-separated), N_<key>, Ko_<key>, En_<key>
--     per floor; LeafTag, DisplayTag, CallTag, PlayerAttribute, RideFar, HeldAttribute, HeldTag, HeldPulse,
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

local CollectionService = game:GetService("CollectionService")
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
local DOORS = Lifts.doors(Plan)
local ATTR, ACTION, DOOR = N.Attr, N.Action, Dispatch.Door
-- LiftRequest's per-player limiter (onRequest), keyed by the action; Lifts.start drops a leaving player's record
local requests = Limiter.new(LiftRules.requestGaps(ACTION, L.RequestGap), SayOnce.new(warn))
local planXY, planZ, rootsIn, inside = LiftBodies.planXY, LiftBodies.planZ, LiftBodies.rootsIn, LiftBodies.inside
local rootOf, aboardInCab, stand = LiftBodies.rootOf, LiftBodies.aboardIn, LiftBodies.stand

type Dispatcher = Dispatch.Dispatcher
type State = Dispatch.State
type Event = Dispatch.Event
type Door = LiftGeometry.Door
type Point = LiftGeometry.Point
type Doorway = LiftBuild.Doorway
-- a ride's arrival wait (loadRide): its number, the players it waits on (player -> their character then), and whether
-- it waits on the settle (settling, released at settleAt)
type Wait = { ride: number, players: { [Player]: Model }, settling: boolean, settleAt: number? }
-- the ride's destination focus: the landing part added for each player (focus.players)
type Focus = { part: BasePart, players: { [Player]: boolean } }
-- a call panel at a floor: its faceplate, its buttons by way and which are lit, and whether either is (Lit)
type Panel = { part: BasePart, buttons: { [number]: LiftBuild.Button }, lit: { [number]: boolean }, any: boolean }
-- a bank: its name, its Dispatch (d), its cars, its panels (floor -> Panel), its live floors (lowest first), serves
-- (floor -> true for those), levels (floor -> its level, for Lifts.void and Lifts.nearest), tickets (arrive and a
-- passenger depart choose among it), service (the service bank), halls (its Halls attributes as last set), opened (the
-- service bank's BindableEvent: (floor) as its car's doors finish opening)
type Bank = {
	name: string,
	d: Dispatcher,
	cars: { Car },
	panels: { [string]: Panel },
	floors: { string },
	serves: { [string]: boolean },
	levels: { [string]: number },
	tickets: boolean,
	service: boolean,
	halls: { [string]: string? },
	opened: BindableEvent?,
}
-- a car: LiftBuild's record's pieces, and its bank, doors (floor -> its landing door, Lifts.doors' or
-- Lifts.serviceDoors'), shaft, state (its Cars.<car> Configuration), shown (the state attributes as last set), at (the
-- floor it stands at), landing (floor -> its landing's leaves there), lit (its panel's buttons as last lit), fixtures
-- (carriesCargo), loads, arrival and focus (loadRide), boarded (RideStart's players), npcs (the Scan's) and doorSince
-- (Lifts.doorBlocks' memory)
type Car = {
	name: string,
	model: Model,
	cab: BasePart,
	hum: AudioPlayer,
	chime: AudioPlayer,
	buttons: LiftBuild.CarButtons,
	doorways: { Doorway },
	slots: { Slot },
	bank: Bank,
	doors: { [string]: Door },
	shaft: LiftGeometry.Cab,
	state: Configuration,
	shown: { [string]: unknown },
	at: string,
	landing: { [string]: { BasePart } },
	lit: { [LiftBuild.Button]: boolean },
	fixtures: { [Instance]: boolean },
	loads: number,
	arrival: Wait?,
	focus: Focus?,
	boarded: { [Model]: CFrame }?,
	npcs: boolean,
	doorSince: { [Model]: number },
}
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
local live: { [string]: boolean } = {} -- floor key -> true for the floors the lifts serve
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

-- an instance under root by a dotted path, or nil
-- what separates the names in a dotted path (Kit.Lifts.Floors' lobby)
local PATH_DOT = "."
local function find(root: Instance, path: string): Instance?
	local node: Instance? = root
	for _, name in string.split(path, PATH_DOT) do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(name)
	end
	return node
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
	return aboardInCab(car.cab, car.shaft, L.Floors[car.at].z)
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

-- moves the car to floor by PivotTo, and everyone aboard (aboardIn) by the same height, keeping their place in the car.
-- A player aboard as the ride started (car.boarded) whom the server no longer sees aboard (a lagging client's stale
-- position: the doors were shut all ride) is set at their place in the cab as it started, so they ride with it
local function moveTo(car: Car, floor: string)
	if car.at == floor then
		return
	end
	local rise = Vector3.new(0, L.Floors[floor].z - L.Floors[car.at].z, 0)
	local riders = aboardIn(car)
	car.model:PivotTo(car.model:GetPivot() + rise)
	for model in riders do
		model:PivotTo(model:GetPivot() + rise)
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

-- n CFrames on floor in front of car's landing door there (Lifts.front), facing into the hall
local function exitsAt(car: Car, floor: string, n: number): { CFrame }
	local z = L.Floors[floor].z
	local door = car.doors[floor]
	local o = Lifts.outward(door)
	local out = {}
	for k, p in Lifts.front(door, n, L) do
		out[k] = CFrame.lookAt(Kit.world(p[1], p[2], z), Kit.world(p[1] + o[1], p[2] + o[2], z))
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
	local destination = car.cab.Position + Vector3.new(0, L.Floors[to].z - L.Floors[car.at].z, 0)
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

-- the void net for a player in no Cab: a root in a shaft's void (Lifts.void, at its bank's floors) is set back in the
-- cab that carried it while that car stands at the floor it carried them to, else in front of the shaft's door on the
-- nearest of its bank's floors
local function rescue(player: Player)
	local model = player.Character
	local _, root = rootOf(model)
	if model == nil or root == nil then
		carried[player] = nil
		return
	end
	local p, z = planXY(root.Position), planZ(root.Position)
	for _, car in cars do
		local levels = car.bank.levels
		if Lifts.void(car.shaft, p, z, L.Floors[car.at].z, L.AboardReach, levels, L.VoidDepth) then
			local rec = carried[player]
			if rec ~= nil and rec.car.at == rec.floor then
				local cf = rec.car.cab.CFrame * rec.offset
				model:PivotTo(cf * root.CFrame:ToObjectSpace(model:GetPivot()))
				root.AssemblyLinearVelocity = Vector3.zero
			else
				carried[player] = nil
				local floor = Lifts.nearest(levels, z) :: string
				stand(model, root, exitsAt(car, floor, 1)[1])
			end
			return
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
		table.insert(taken, planXY(root.Position))
	end
	for rec in tickets do
		local given = rec.spots
		if rec.car == car and rec.floor == floor and given ~= nil then
			table.move(given, 1, #given, #taken + 1, taken)
		end
	end
	local z = L.Floors[floor].z
	local door = car.doors[floor]
	local o = Lifts.outward(door)
	local toward = if out then 1 else -1
	local points = Lifts.board(door, car.shaft, n, taken, L, Kit.Npc.AgentRadius)
	local list: { CFrame } = {}
	for k, p in points do
		list[k] = CFrame.lookAt(Kit.world(p[1], p[2], z), Kit.world(p[1] + toward * o[1], p[2] + toward * o[2], z))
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

-- Builds the cars and landings, starts the dispatches and the Heartbeat loop. Called once by LiftServer; later calls do
-- nothing.
-- the live floors (keys, lowest first) and their lobbies: the floors whose lobby (Kit.Lifts.Floors' lobby: a path under
-- Workspace.Dalbit.Building, else under Workspace) is built
local function liveFloors(): ({ string }, { [string]: Instance })
	local dalbit = workspace:WaitForChild(N.Inst.Dalbit)
	local building = dalbit:WaitForChild(N.Inst.Building)
	local lobbies: { [string]: Instance } = {}
	local floors: { string } = {}
	for key, f in L.Floors do
		local lobby = if f.lobby ~= nil then find(building, f.lobby) or find(workspace, f.lobby) else nil
		if lobby ~= nil then
			lobbies[key] = lobby
			live[key] = true
			table.insert(floors, key)
		end
	end
	LiftRules.byLevel(floors, function(key: string): number
		return L.Floors[key].z
	end)
	return floors, lobbies
end

-- a car's record for its bank from LiftBuild's: its landing doors (floor -> door), shaft and state Configuration
-- (under states), at its bank's home floor
local function carRecord(
	built: LiftBuild.CarRecord,
	bank: Bank,
	home: string,
	doors: { [string]: Door },
	shaft: LiftGeometry.Cab,
	states: Folder
): Car
	local state = Instance.new("Configuration")
	state.Name = built.name
	state:SetAttribute(ATTR.Bank, bank.name)
	state:SetAttribute(ATTR.Number, L.Numbers[built.name])
	state:SetAttribute(ATTR.Floors, table.concat(bank.floors, N.Separator))
	state.Parent = states
	-- what LiftBuild built under the car's model: anything else parented there later is cargo (carriesCargo)
	local fixtures: { [Instance]: boolean } = {}
	for _, child in built.model:GetChildren() do
		fixtures[child] = true
	end
	return {
		name = built.name,
		model = built.model,
		cab = built.cab,
		hum = built.hum,
		chime = built.chime,
		buttons = built.buttons,
		doorways = built.doorways,
		slots = built.slots,
		bank = bank,
		doors = doors,
		shaft = shaft,
		state = state,
		shown = {},
		at = home,
		landing = {},
		lit = {},
		fixtures = fixtures,
		loads = 0,
		arrival = nil,
		focus = nil,
		boarded = nil,
		npcs = false,
		doorSince = {},
	}
end

-- the bank of spec (Lifts.banks') with its Dispatch, its cars (LiftBuild's records in built: a passenger car's one
-- door at every floor, the service car's door on each of its floors) and its call panels, whose prompts call it
local function startBank(
	b: number,
	spec: LiftGeometry.BankSpec,
	built: LiftBuild.Built,
	shafts: { LiftGeometry.Shaft },
	service: LiftBuild.ServiceBuild?,
	states: Folder
): Bank
	local cfg: Dispatch.Cfg = {
		floors = spec.floors,
		ride = function(from: string, to: string): number
			return Lifts.ride(L, from, to)
		end,
		dwell = L.Dwell,
		doorTime = L.SlideTime,
		reopenLimit = L.ReopenLimit,
		strandTimeout = L.StrandTimeout,
		arrivalLoadMax = L.ArrivalLoadMax,
	}
	local ids, homes = {}, {}
	for _, name in spec.cars do
		table.insert(ids, name)
		homes[name] = spec.home
	end
	local bank: Bank = {
		name = spec.name,
		d = Dispatch.new(cfg, ids, homes),
		cars = {},
		panels = {},
		floors = spec.floors,
		serves = {},
		levels = {},
		tickets = spec.tickets,
		service = spec.service,
		halls = {},
		opened = nil,
	}
	for _, key in spec.floors do
		bank.serves[key] = true
		bank.levels[key] = L.Floors[key].z
	end
	local builtService = built.service
	if spec.service then
		local svc = service :: LiftBuild.ServiceBuild -- the service bank is there only with its build
		local doors: { [string]: Door } = {}
		for _, key in spec.floors do
			doors[key] = svc.doors[key]
		end
		assert(builtService ~= nil, "Lifts: the service bank has no service car built")
		local record = builtService.car
		table.insert(bank.cars, carRecord(record, bank, spec.home, doors, svc.shaft, states))
		bank.opened = Instance.new("BindableEvent")
	else
		for k, i in spec.doors do
			local record = built.cars[i]
			assert(record.name == spec.cars[k], "Lifts: car " .. record.name .. " is not its bank's " .. spec.cars[k])
			local doors: { [string]: Door } = {}
			for _, key in spec.floors do
				doors[key] = DOORS[i]
			end
			table.insert(bank.cars, carRecord(record, bank, spec.home, doors, shafts[i], states))
		end
	end
	for _, car in bank.cars do
		cars[car.name] = car
	end
	for _, floor in spec.floors do
		local panel = if spec.service
			then (builtService :: { car: LiftBuild.CarRecord, landings: { [string]: LiftBuild.ServiceLanding } }).landings[floor].panel
			else built.landings[floor].panels[b]
		bank.panels[floor] = { part = panel.part, buttons = panel.buttons, lit = {}, any = false }
		-- a hall call its way, unless the player is a rider (no calls from inside a car)
		for way, prompt in panel.prompts do
			-- the prompt's: it ends with the prompt (a rebuild destroys the panels)
			prompt.Triggered:Connect(function(player: Player)
				if player:GetAttribute(L.PlayerAttribute) == nil then
					Dispatch.hall(bank.d, floor, way, now(), true) -- a player's call: it may take a reserved car
				end
			end)
		end
	end
	return bank
end

-- the landing leaves and their seam strips: each lobby's DoorName and Seam.name parts, each to the door whose middle is
-- nearest, tagged for the clients, each sliding the half of the door its leaf shuts; the leaves collide while the doors
-- are shut (the strips are decor)
local function tagLandings(lobbies: { [string]: Instance }, built: LiftBuild.Built)
	local axis = Kit.world(0, 1, 0) - Kit.world(0, 0, 0)
	for floor, lobby in lobbies do
		local z = L.Floors[floor].z
		for _, leaf in lobby:GetDescendants() do
			local isLeaf = leaf.Name == L.DoorName
			if (isLeaf or leaf.Name == L.Seam.name) and leaf:IsA(N.Class.BasePart) then
				local part = leaf :: BasePart
				local best, bestD = 1, math.huge
				for i, door in DOORS do
					local d = (part.Position - Kit.world(door.x, door.mid, z)).Magnitude
					if d < bestD then
						best, bestD = i, d
					end
				end
				local car, door = cars[built.cars[best].name], DOORS[best]
				local leaves = car.landing[floor]
				if leaves == nil then
					leaves = {}
					car.landing[floor] = leaves
				end
				if isLeaf then
					table.insert(leaves, part)
				end
				part:SetAttribute(ATTR.LiftCar, car.name)
				part:SetAttribute(ATTR.LiftFloor, floor)
				part:SetAttribute(
					ATTR.LiftSlide,
					LiftBuild.slide(part, Kit.world(door.x, door.mid, z), axis, (door.a1 - door.a0) / 2)
				)
				CollectionService:AddTag(part, L.LeafTag)
			end
		end
	end
end

-- the service lift's landing leaves on each of its floors: the Service.DoorName parts in the Doors model beside the
-- floor's lobby (Core.floor's), tagged for the clients, rising with the car's gate (LiftBuild.rise) and colliding while
-- the doors are shut
local function tagServiceLandings(lobbies: { [string]: Instance }, spec: LiftGeometry.BankSpec)
	local car = cars[spec.cars[1]]
	local rise = LiftBuild.rise(L.Service.DoorH)
	for _, floor in spec.floors do
		local parent = lobbies[floor].Parent
		local doorsModel = if parent ~= nil then parent:FindFirstChild(N.Inst.Doors) else nil
		local leaves: { BasePart } = {}
		local found: { Instance } = if doorsModel ~= nil then doorsModel:GetChildren() else {}
		for _, leaf in found do
			if leaf.Name == L.Service.DoorName and leaf:IsA(N.Class.BasePart) then
				local part = leaf :: BasePart
				table.insert(leaves, part)
				part:SetAttribute(ATTR.LiftCar, car.name)
				part:SetAttribute(ATTR.LiftFloor, floor)
				part:SetAttribute(ATTR.LiftSlide, rise)
				CollectionService:AddTag(part, L.LeafTag)
			end
		end
		if #leaves == 0 then
			warn("Lifts: no " .. L.Service.DoorName .. " leaves beside the " .. floor .. " lobby")
		end
		car.landing[floor] = leaves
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
	local floors, lobbies = liveFloors()
	assert(#floors >= 2, "Lifts: fewer than two lift lobbies are built")

	local shafts: { LiftGeometry.Shaft } = {}
	for i, door in DOORS do
		shafts[i] = Lifts.shaft(Plan, door, L)
	end
	-- the banks (Lifts.banks): the passenger banks, and the service lift's while two of its floors are live
	local specs = Lifts.banks(Plan, L, floors)
	local serviceSpec: LiftGeometry.BankSpec? = nil
	for _, spec in specs do
		if spec.service then
			serviceSpec = spec
		end
	end
	local service: LiftBuild.ServiceBuild? = if serviceSpec ~= nil
		then { floors = serviceSpec.floors, doors = Lifts.serviceDoors(Plan, L), shaft = Lifts.serviceShaft(Plan, L) }
		else nil
	local old = workspace:FindFirstChild(L.Folder)
	if old ~= nil then
		old:Destroy()
	end
	local built = LiftBuild.build(workspace, floors, DOORS, shafts, service)
	local states, remote, lamps = LiftConfig.make(floors)
	halls = lamps

	for b, spec in specs do
		banks[b] = startBank(b, spec, built, shafts, service, states)
	end
	tagLandings(lobbies, built)
	if serviceSpec ~= nil then
		tagServiceLandings(lobbies, serviceSpec)
	end
	LiftBodies.exclude({ built.folder })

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
