--!strict
-- The house life's one shared state (6b3-L, the Life split): every value the Life modules share that is set at start
-- or changes while the house runs, in one table. Owner: the Life modules of ServerScriptService.DalbitNpcs, started by
-- Life.server.luau (LifeSetup.init fills the folders, the modules' values and the books; LifeController replaces the
-- books on a new Building). No module keeps state of its own, and nothing lives in _G or shared.
--
-- The rule: every reader reads a field through the table (S.q, S.groups, S.alive), never a local copy of it, since
-- fields are replaced while the house runs (S.q and S.kitchen on a new Building, S.groups and S.doors at each scan,
-- S.crowdScale and S.eventOn on their attributes' changes, the first-use finders' caches). Cycles: none. The Life
-- modules call one another only downward (LifeController -> LifePartyStep -> LifeArrive, LifeSeek, LifeLeave ->
-- LifeWalkers -> LifeCelebParty -> LifeClub, LifeParties -> LifeWalk -> LifeGeo -> LifeState), so no late-bound
-- function slots are needed here: where two sections of the old script called each other, the function the lower one
-- needed moved down into it (clubRoom into LifeClub, loss and newFixedParty into LifeParties, a guest's thread into
-- LifeWalkers).
--
-- Fields (the record types below are loose on purpose: a party, guest or server is a Machine or Staff record that
-- many modules add fields to):
--   alive                     -- false once Life.server is destroyed: every loop and thread stops
--   rng                       -- the one Random every draw comes from (their order is the house's looks and choices)
--   parties, partySet         -- the party records (Machine) in arrival order; party -> true while in the house
--   staff, servers            -- every staff record; the servers' (the queue's workers), once built
--   q, kitchen                -- the service queue (Service) and the kitchen's tickets on it (Kitchen; FoodBus.kitchen)
--   pop                       -- the arrivals' books (Population)
--   nextId                    -- the last party id given out
--   lookUses, clubberUses, eventUses -- look index -> how many NPCs wear it now (customers', clubbers', event dancers')
--   held                      -- swing door -> true while the house holds it open
--   visitOpen, visitGroup     -- the tables a player sits at (HouseRules.visits), and each visit or bill key's group
--   host                      -- { m (Staff.newHost), npc, record (the host's staff record), greeting, leading }; npc is
--                             -- nil while a player stands in for the host
--   inCore                    -- player -> inside the main lift core at the last pass (the host's greeting)
--   dalbit, building          -- Workspace.Dalbit and the Building the tables were scanned from
--   groups, seatsByZone, seatsTotal, clubSeats, doors -- LifeBuilding.scan's: seat groups, seats per zone, all seats,
--                             -- ECLIPSE's seats, swing door -> venue
--   crowdScale                -- the crowd level's factor (Population.crowdScale of Crowd.get)
--   clubState, eventOn        -- the club event's folder and whether its Event is on
--   config, hostLine, house, stats, parked -- ReplicatedStorage.DalbitHouse, its HostLine, Workspace.DalbitHouse, the
--                             -- stats folder, ServerStorage.DalbitHouseParked
--   cfg, narrowCfg            -- Kit.Npc with the house's floor exclusions (FloorExclude, shared by both), and the
--                             -- narrow venues' (AgentRadiusUmbra)
--   hostPost, photoPost       -- the host's place and a visit photographer's (LifePlaces.place, at start)
--   eventLooks, clubberLooks, clubberBuild, nightCount, nightCountLooked, celebLooked, celebModule, liftModule
--                             -- LifeLinks' first-use finders' caches
--   toLoad, aboard, toUnload, rideLoad, landings -- the service lift's trays by ticket id (LifeFood.kitchenStep,
--                             -- LifeWalkers' ride; aboard holds the rack model on the car) and each floor's landing
--                             -- (LifePlaces.landing); cleared with the trays on a new Building (LifeFood.resetTrays)
--   trays                     -- the visible trays' book: a Kitchen ticket id -> its TrayCarry set
--   trayOps                   -- TrayCarry's Ops (LifeJobs.trayOps, filled by LifeJobs.init)
--   ticketGroup               -- a player's ticket id -> its table's seat group (a bar ticket's: its seat's)
--                             -- while the kitchen holds it (LifeFood: dropped on delivery, or pruned once it leaves)
--   staffBook                 -- the NPCs players stand in for (StaffBus; LifeClock)
--   walkerTick                -- the walkers parked between wants for the shared walker tick (WalkerTick's Book;
--                             -- LifeWalkerTick parks and passes them)
--   menuItems                 -- the menu's items by key (ReplicatedStorage.DalbitFood.MenuData's), LifeLinks.menuItem's
--                             -- cache: nil until looked for, false where absent
--   tableJobs                 -- a table job's party (TableJobs.party) -> { key, spot } while it is on the queue
--                             -- (LifeJobs; its table is S.visitGroup[party])
--   jobWarned                 -- LifeJobs' and LifeTidy's rate-limited warnings: reason -> when last warned
--                             -- (TableJobs.warnDue)
--   empties                   -- the empty glasses and cups (TableItems Configurations tagged Kit.Food.Tools.EmptyTag)
--                             -- -> true, kept by
--                             -- LifeTidy from the tag's signals
--   placeWarned               -- LifePlaces.place's warnings: an NPC's unchecked slot -> true once warned
--   connections               -- the house's connections on instances it does not own, disconnected at teardown
-- Mirror of studio/npc/LifeState.luau in the project folder.
local WalkerTick = require("./WalkerTick")

export type Record = { [string]: any }

export type State = {
	alive: boolean,
	rng: any,
	parties: { Record },
	partySet: { [any]: boolean },
	staff: { Record },
	servers: { Record },
	q: any,
	kitchen: any,
	pop: any,
	nextId: number,
	lookUses: { [number]: number },
	clubberUses: { [number]: number },
	eventUses: { [number]: number },
	held: { [any]: boolean },
	visitOpen: { [any]: boolean },
	visitGroup: { [any]: any },
	host: Record,
	inCore: { [any]: boolean },
	dalbit: any,
	building: any,
	groups: { Record },
	seatsByZone: { [string]: number },
	seatsTotal: number,
	clubSeats: { any },
	doors: { [any]: string },
	crowdScale: number,
	clubState: any,
	eventOn: boolean,
	config: any,
	hostLine: any,
	house: any,
	stats: any,
	parked: any,
	cfg: Record,
	narrowCfg: Record,
	hostPost: Record,
	photoPost: Record,
	eventLooks: { any }?,
	clubberLooks: { any }?,
	clubberBuild: any,
	nightCount: any,
	nightCountLooked: boolean,
	celebLooked: boolean,
	celebModule: any,
	liftModule: any,
	toLoad: { [number]: any },
	aboard: { [number]: any },
	toUnload: { [number]: boolean },
	trays: { [number]: any },
	trayOps: any,
	rideLoad: { [number]: boolean },
	landings: { [any]: any },
	ticketGroup: { [number]: any },
	staffBook: any,
	walkerTick: WalkerTick.Book<any>,
	menuItems: any,
	tableJobs: { [string]: { key: string, spot: string? } },
	jobWarned: { [string]: number },
	empties: { [Configuration]: boolean },
	placeWarned: { [string]: boolean },
	connections: { any },
}

local S: State = {
	alive = true,
	rng = Random.new(),
	parties = {},
	partySet = {},
	staff = {},
	servers = {},
	q = nil,
	kitchen = nil,
	pop = nil,
	nextId = 0,
	lookUses = {},
	clubberUses = {},
	eventUses = {},
	held = {},
	visitOpen = {},
	visitGroup = {},
	host = {},
	inCore = {},
	dalbit = nil,
	building = nil,
	groups = {},
	seatsByZone = {},
	seatsTotal = 0,
	clubSeats = {},
	doors = {},
	crowdScale = 1,
	clubState = nil,
	eventOn = false,
	config = nil,
	hostLine = nil,
	house = nil,
	stats = nil,
	parked = nil,
	cfg = {},
	narrowCfg = {},
	hostPost = {},
	photoPost = {},
	eventLooks = nil,
	clubberLooks = nil,
	clubberBuild = nil,
	nightCount = nil,
	nightCountLooked = false,
	celebLooked = false,
	celebModule = nil,
	liftModule = nil,
	toLoad = {},
	aboard = {},
	toUnload = {},
	trays = {},
	trayOps = nil,
	rideLoad = {},
	landings = {},
	ticketGroup = {},
	staffBook = nil,
	walkerTick = WalkerTick.new(),
	menuItems = nil,
	tableJobs = {},
	jobWarned = {},
	empties = {},
	placeWarned = {},
	connections = {},
}

return S
