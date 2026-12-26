--!strict
-- JobTypes: the types a clocked-in player's jobs share (Jobs, JobOffers, JobPress): the player's record, the NPC queue's
-- jobs and tickets as Jobs reads them, the modules of other systems it calls, and the environment the three share. Types
-- only (an empty table at run time). ModuleScript at ServerScriptService.DalbitWork.JobTypes.
--
--   Job, Ticket, Kitchen  Service's job, Kitchen's ticket and the kitchen record (FoodBus.kitchen: q the queue); loose,
--                         the npc modules own their fields
--   Grill                 a held GRILL FOR GUESTS visit: its table's grill key and whether the player has turned or taken
--   PlayerJob             a clocked-in player's record: the chip, the roster entry, its verbs, role, zones and places,
--                         the job in hand (job, ticket, cook, mix), when it was last stepped, the passing line and the
--                         last mixed drink (result), and the visit in hand (grill); for a Cook, stepAt (the
--                         GetServerTimeNow its current step began: the take, or the last step's press) and holdAt
--                         (the GetServerTimeNow of the current step's hold begin, nil once its Do arrives)
--   StaffBusApi           the StaffBus slots the jobs call (the house fills them; any may be nil): carry and setDown (a
--                         player's tray, brief 61 item 88) and setPlayerTickets (Jobs registers the tickets a player's
--                         Carry or Lift holds)
--   Ctx                   what Work passes Jobs.new (with the front roles' FrontJobs, the TEAM bonus's WorkTeam and
--                         tableParty, TableJobs.party at the table's Grill spot: the party string of a table's GrillFor,
--                         as the food side posts it; heldTool(player), the work Tool the character has out by its key
--                         attribute, WorkGear.held: nil refuses every press on an offer with a target)
--   Env                   the shared environment: ctx, the stations, the menu, the players, the called trays, the
--                         pass's one shuffle seed and the npc modules (Service, Kitchen)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local FrontJobs = require("./FrontJobs")
local JobStations = require("./JobStations")
local WorkTeam = require("./WorkTeam")

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlanT = typeof(require(ServerStorage.DalbitBuild.Plan))

export type Job = { [string]: any }
export type Ticket = { [string]: any }
export type Kitchen = { q: { jobs: { Job } }, [string]: any }
export type Mix = { drink: string?, order: boolean? }
export type Grill = { key: string, acted: boolean }
export type Result = { dish: string?, look: string?, table: number?, untilAt: number }
export type PlayerJob = {
	player: Player,
	chip: WorkConfig.Chip,
	entry: { name: string, role: string, zones: { string }?, runner: boolean? }?,
	verbs: { [string]: boolean },
	role: string?,
	zones: { [string]: boolean }?,
	counter: Vector3?,
	pickup: Vector3?,
	desk: Vector3?,
	job: Job?,
	ticket: number?,
	cook: { method: string, i: number }?,
	stepAt: number?,
	holdAt: number?,
	mix: Mix?,
	steppedAt: number,
	line: string?,
	lineAt: number,
	result: Result?,
	picked: number?,
	grill: Grill?,
}
export type StaffBusApi = {
	postOf: ((name: string) -> (Vector3?, Vector3?))?,
	liftLoad: (() -> Vector3?)?,
	unload: ((ticketId: number) -> ())?,
	greet: ((taker: any) -> number?)?,
	carry: ((taker: any, ticketId: number) -> boolean)?,
	setDown: ((taker: any, ticketId: number) -> (boolean?, { ticket: any, diner: Player }?))?,
	setPlayerTickets: ((fn: ((taker: any) -> ({ number }, boolean))?) -> ())?,
}
export type Ctx = {
	Kit: KitT,
	Plan: PlanT,
	W: WorkConfig.Config,
	hooks: JobStations.Hooks,
	say: (reason: string, message: string) -> (),
	kitchen: () -> Kitchen?,
	StaffBus: StaffBusApi,
	Service: any,
	KitchenModule: any,
	menu: { [string]: string },
	held: () -> { [string]: boolean },
	done: (player: Player, verb: string) -> (),
	fed: (worker: Player, diner: Player, ticket: number) -> (),
	front: FrontJobs.FrontJobs,
	team: WorkTeam.Team,
	tableParty: (kind: string, key: string) -> string,
	heldTool: ((player: Player) -> string?)?,
}
export type Env = {
	ctx: Ctx,
	stations: JobStations.Stations,
	players: { [Player]: PlayerJob },
	called: { [number]: number },
	passSeed: number,
}

return {}
