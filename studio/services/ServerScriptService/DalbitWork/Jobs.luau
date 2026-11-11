--!strict
-- A clocked-in player's jobs on 6b's queue (6c-design.md decisions 4 and 8-11, 14): the station prompts a player is offered,
-- the job in hand and the PASS card. The presses are JobPress's, the prompts JobOffers', the stations JobStations'. The
-- player is the taker key on FoodBus.kitchen.q, so Kitchen.update (Life's) moves a ticket on after a finish as after any
-- taker's. Queue times are Life's clock, os.clock(). ModuleScript at ServerScriptService.DalbitWork.Jobs.
--
--   Jobs.new(ctx) -> Jobs   ctx: JobTypes.Ctx (the kit, the config, the food's hooks, the kitchen, the house's modules,
--                           the entries players hold, and done(player, verb): a job finished, for the profile's Job event)
--   jobs.start(player, chip, entry)  the player works chip (WorkRules.chips' copy) as roster entry (nil for a seat chip):
--                           its role, its zones (WorkRules.zonesOf: none for an entry that works no queue), its pickup and
--                           its post's stand, where the house's NPC worked (StaffBus.postOf)
--   jobs.stop(player)       the job in hand goes back open (Service.giveBack; a Cook job tells LineHooks.stopped, a GRILL FOR GUESTS
--                           visit TablesideHooks.stopped); the player's offers end; the front roles' claims (ctx.front) given up
--   jobs.step(now)          every WorkConfig.Tick with os.clock(): a job dropped meanwhile (its party left) leaves the hand;
--                           one not stepped on for HoldSeconds goes back open with the line Released (decision 4,
--                           WorkRules.stale); a held GRILL FOR GUESTS visit asks the food side whether it is over
--                           (TablesidePress.step); the cover (an open ticket job older than CoverSeconds that only held entries
--                           could take, WorkRules.stalled) is taken by the house and finished after its act time
--                           (job.duration, else Kit.Npc.ActTime), a lower tray's taken off the car first; the called trays
--                           and passing lines expire
--   jobs.view(player) -> JobView?  State.job: { offers, card, pass, mix, line }, nil off shift; every point a { x, y, z }.
--                           The card and the pass stay for the roles whose offers have no target (brief 61 item 88)
--   jobs.cooks() -> { CookView }  each clocked-in player's Cook in hand: { player, ticket, method, i (the current
--                           step's index), stepAt (the GetServerTimeNow it began: the take or the last step's press, so
--                           FLIP's is the FRY's), holdAt (the GetServerTimeNow of its hold's begin, nil once its Do
--                           arrives) }
--   jobs.called() -> { [number]: number }  the called trays: ticket id to os.clock() until (a copy)
--   jobs.floor() -> Floor   the jobs' server state for the shared props (WorkProps reads it, never writes): plates (the
--                           Ready tickets' ids in the pass's one order, JobRules.plates with the pass's seed), called
--                           (the called trays' ticket ids, sorted) and held ({ HeldJob }: each clocked-in player's job
--                           in hand, its kind, ticket, and for a Cook its method and current step's index)
-- One shuffle seed per pass (Jobs.new's), so two PASS workers see one pass. Jobs.new registers StaffBus.setPlayerTickets:
-- the tickets a player's tray hand carries now (JobRules.handTickets: a Lift's, a kitchen or lift Carry's, never a bar
-- lane's; lift true for a Lift's), so Life steps the player's tray hand with them.
--   jobs.request(player, verb, a, b) -> boolean  a press (JobPress.request); true when the view may have changed
--   jobs.numberOf(key) -> number?  a table's number for the HOST panel
-- Types: Jobs, JobView, HeldJob, Floor, CookView.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JobRules = require(ReplicatedStorage.DalbitWork.JobRules)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local WorkNames = require(ReplicatedStorage.DalbitWork.WorkNames)
local WorkRules = require(ReplicatedStorage.DalbitWork.WorkRules)
local JobOffers = require("./JobOffers")
local JobPress = require("./JobPress")
local LineHooks = require("./LineHooks")
local JobStations = require("./JobStations")
local JobTypes = require("./JobTypes")
local TablesideHooks = require("./TablesideHooks")
local TablesidePress = require("./TablesidePress")

export type JobView = {
	offers: { { [string]: any } },
	card: JobRules.Card?,
	pass: JobRules.PassCard?,
	mix: JobTypes.Mix?,
	line: string?,
}
export type HeldJob = { player: Player, kind: string, ticket: number?, method: string?, step: number? }
export type CookView = {
	player: Player,
	ticket: number,
	method: string,
	i: number,
	stepAt: number?,
	holdAt: number?,
}
export type Floor = { plates: { number }, called: { number }, held: { HeldJob } }
export type Jobs = {
	start: (player: Player, chip: WorkConfig.Chip, entry: WorkRules.RosterEntry?) -> (),
	stop: (player: Player) -> (),
	step: (now: number) -> (),
	view: (player: Player) -> JobView?,
	request: (player: Player, verb: string, a: unknown, b: unknown) -> boolean,
	numberOf: (key: unknown) -> number?,
	floor: () -> Floor,
	cooks: () -> { CookView },
	called: () -> { [number]: number },
}

local Jobs = {}

-- ctx.say's reasons (each said once)
local SAY = table.freeze({ NoTicketGetter = "noPlayerTickets" })

local function point(v: Vector3?): { number }?
	return if v ~= nil then { v.X, v.Y, v.Z } else nil
end

function Jobs.new(ctx: JobTypes.Ctx): Jobs
	local W, N = ctx.W, ctx.Kit.Npc
	local KITCHEN = ctx.Kit.Food.Kitchen
	local Service, KitchenModule = ctx.Service, ctx.KitchenModule
	local stations = JobStations.new({ Kit = ctx.Kit, Plan = ctx.Plan, W = W, hooks = ctx.hooks, say = ctx.say })
	-- the pass's one shuffle seed: the server's start time, so each server's pass has its own order
	local env: JobTypes.Env = { ctx = ctx, stations = stations, players = {}, called = {}, passSeed = os.time() }
	-- the house's own hand on a job it covers (Service's taker key)
	local cover = table.freeze({ name = "DalbitWork.Cover" })

	local function start(player: Player, chip: WorkConfig.Chip, entry: WorkRules.RosterEntry?)
		local verbs: { [string]: boolean } = {}
		for _, v in chip.jobs do
			verbs[v] = true
		end
		local p: JobTypes.PlayerJob = {
			player = player,
			chip = chip,
			entry = entry,
			verbs = verbs,
			role = if entry ~= nil then entry.role else chip.role,
			zones = if entry ~= nil then WorkRules.zonesOf(entry, N.JobRoles, KITCHEN) else nil,
			steppedAt = os.clock(),
			lineAt = 0,
		}
		-- the entry's own places, as the house built them for its NPC: the post's stand (the bar's counter, the host desk)
		-- and the pickup; a bartender with no pickup fetches at its post, as the house's
		local postOf = ctx.StaffBus.postOf
		if entry ~= nil and postOf ~= nil then
			local at, pickup = postOf(entry.name)
			p.counter = stations.raised(at)
			p.pickup = stations.raised(pickup) or p.counter
		end
		if verbs[WorkNames.Verb.Greet] == true then
			p.desk = p.counter
		end
		env.players[player] = p
		ctx.front.start(p)
	end

	local function stop(player: Player)
		local p = env.players[player]
		env.players[player] = nil
		if p ~= nil and p.cook ~= nil then
			LineHooks.stopped(player) -- the shift ended or the player left with a Cook job in hand
		end
		if p ~= nil and p.grill ~= nil then
			TablesideHooks.stopped(player, p.grill.key) -- ... or with a GRILL FOR GUESTS visit in hand
		end
		ctx.front.stop(player)
		local _, q = JobOffers.queueOf(env)
		if p ~= nil and q ~= nil then
			Service.giveBack(q, player)
		end
	end

	local function finishCover(job: JobTypes.Job)
		local _, q = JobOffers.queueOf(env)
		if q ~= nil and job.staff == cover and table.find(q.jobs, job) ~= nil then
			Service.finish(q, job)
		end
	end

	-- one player's held job: dropped when it went on without them, released when stale; their passing lines expire
	local function stepPlayer(q: { jobs: { JobTypes.Job } }, p: JobTypes.PlayerJob, now: number)
		local job = p.job
		if job ~= nil and (job.done == true or job.staff ~= p.player or table.find(q.jobs, job) == nil) then
			JobPress.drop(p) -- its party left, or the job went on without the player
		elseif job ~= nil and WorkRules.stale(p.steppedAt, now, W) then
			Service.release(q, job)
			JobPress.drop(p, W.Client.Released :: string)
		elseif job ~= nil and p.grill ~= nil then
			TablesidePress.step(env, p, q, JobPress) -- the visit's end, if the food side says it is over
		end
		if p.line ~= nil and now - p.lineAt >= (W.Client.LineSeconds :: number) then
			p.line = nil
		end
		if p.result ~= nil and now >= p.result.untilAt then
			p.result = nil
		end
	end

	-- the cover: an open ticket job only players' entries could take, the house's after CoverSeconds
	local function stepCover(k: JobTypes.Kitchen, q: { jobs: { JobTypes.Job } }, now: number)
		local held = ctx.held()
		if next(held) == nil then
			return
		end
		for _, job in table.clone(q.jobs) do
			if job.staff == nil and Service.TICKET_KINDS[job.kind] == true then
				local stalled = WorkRules.stalled(N.Staff, held, job.kind, job.zone, N.JobRoles, KITCHEN)
				if WorkRules.cover(job, now, W, not stalled) then
					job.staff = cover
					local t = if job.ticket ~= nil then KitchenModule.get(k, job.ticket) else nil
					local unload = ctx.StaffBus.unload
					if job.kind == WorkNames.Kind.Carry and t ~= nil and t.lift ~= nil and unload ~= nil then
						pcall(unload, t.id)
					end
					task.delay(job.duration or N.ActTime[job.kind] or 0, finishCover, job)
				end
			end
		end
	end

	local function step(now: number)
		ctx.front.step(now)
		local k, q = JobOffers.queueOf(env)
		if k == nil or q == nil then
			return
		end
		for _, p in env.players do
			stepPlayer(q, p, now)
		end
		for id, untilAt in env.called do
			if now >= untilAt then
				env.called[id] = nil
			end
		end
		stepCover(k, q, now)
	end

	-- the tickets a player's tray hand carries now (JobRules.handTickets), for StaffBus's tray hands
	local function playerTickets(taker: any): ({ number }, boolean)
		local p = env.players[taker]
		local job = if p ~= nil then p.job else nil
		local k = JobOffers.queueOf(env)
		if p == nil or job == nil or p.ticket == nil or k == nil then
			return {}, false
		end
		return JobRules.handTickets(job.kind, KitchenModule.get(k, p.ticket), KITCHEN.Zone)
	end
	local setPlayerTickets = ctx.StaffBus.setPlayerTickets
	if setPlayerTickets ~= nil then
		setPlayerTickets(playerTickets)
	else
		ctx.say(
			SAY.NoTicketGetter,
			"DalbitWork.Jobs: no StaffBus.setPlayerTickets, so a player's tray is let go each step"
		)
	end

	-- the Ready tickets in the rail's order
	local function readyOf(k: JobTypes.Kitchen): { JobTypes.Ticket }
		local ready: { JobTypes.Ticket } = {}
		for _, t in KitchenModule.rail(k) do
			if t.state == KitchenModule.STATE.Ready then
				table.insert(ready, t)
			end
		end
		return ready
	end

	local function calledIds(): { number }
		local calls: { number } = {}
		for id in env.called do
			table.insert(calls, id)
		end
		table.sort(calls)
		return calls
	end

	local function cooks(): { CookView }
		local out: { CookView } = {}
		for player, p in env.players do
			local cook = p.cook
			if cook ~= nil and p.ticket ~= nil then
				table.insert(out, {
					player = player,
					ticket = p.ticket,
					method = cook.method,
					i = cook.i,
					stepAt = p.stepAt,
					holdAt = p.holdAt,
				})
			end
		end
		return out
	end

	local function floor(): Floor
		local k = ctx.kitchen()
		local held: { HeldJob } = {}
		for player, p in env.players do
			if p.job ~= nil then
				local cook = p.cook
				table.insert(held, {
					player = player,
					kind = p.job.kind,
					ticket = p.ticket,
					method = if cook ~= nil then cook.method else nil,
					step = if cook ~= nil then cook.i else nil,
				})
			end
		end
		return {
			plates = if k ~= nil then JobRules.plates(readyOf(k), env.passSeed) else {},
			called = calledIds(),
			held = held,
		}
	end

	local function view(player: Player): JobView?
		local p = env.players[player]
		if p == nil then
			return nil
		end
		local k = ctx.kitchen()
		local offers: { { [string]: any } } = {}
		for _, o in JobOffers.offers(env, p) do
			local c = table.clone(o) :: { [string]: any }
			c.at = point(o.at)
			table.insert(offers, c)
		end
		local ticket = if k ~= nil and p.ticket ~= nil then KitchenModule.get(k, p.ticket) else nil
		local card: JobRules.Card? = nil
		if p.job ~= nil then
			local called = p.ticket ~= nil
				and p.job.kind == WorkNames.Kind.Carry
				and (env.called[p.ticket] or 0) > os.clock()
			card = JobRules.card(
				p.job,
				ticket,
				p.cook,
				ctx.menu,
				W,
				if ticket ~= nil
					then stations.numberOf(ticket.key)
					elseif p.grill ~= nil then stations.numberOf(p.grill.key)
					else nil,
				{ called = if called then true else nil, done = if p.grill ~= nil and p.grill.acted then true else nil }
			)
		elseif p.result ~= nil then
			card = { verb = WorkNames.Verb.Mix, dish = p.result.dish, look = p.result.look, table = p.result.table }
		end
		local pass: JobRules.PassCard? = nil
		if p.verbs[WorkNames.Verb.Plate] == true and k ~= nil then
			pass = JobRules.passCard(readyOf(k), ctx.menu, env.passSeed, stations.numberOf, p.picked, calledIds())
		end
		return { offers = offers, card = card, pass = pass, mix = p.mix, line = p.line }
	end

	return {
		start = start,
		stop = stop,
		step = step,
		view = view,
		request = function(player: Player, verb: string, a: unknown, b: unknown): boolean
			return JobPress.request(env, player, verb, a, b)
		end,
		numberOf = stations.numberOf,
		floor = floor,
		cooks = cooks,
		called = function(): { [number]: number }
			return table.clone(env.called)
		end,
	}
end

return Jobs
