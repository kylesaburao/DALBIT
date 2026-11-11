--!strict
-- WorkProps: the shared props of the work tools (brief 61 item 88, mech-design.md section 2 "Who sees what" and "Targets",
-- section 3 "COOK and THE LINE", "PASS" and "Trays"; slice 1): what every player sees of the kitchen's and the trays' jobs,
-- built on the server from the jobs' server state, never from a client's State. Thin runtime over the pure
-- ReplicatedStorage.DalbitWork.WorkPropsRules; WorkPropsParts builds each prop and WorkPropsCues plays its cues. Every
-- WorkPropsConfig.Refresh it reads a snapshot (the kitchen's rail, lamps and queue read-only; the cooks' progress and the
-- called trays from Jobs' getters), asks the rules for the props wanted and diffs them by key: a new or changed prop is
-- built, a gone one destroyed, and FLIP's piece recoloured in place. A prop goes as soon as anyone, player or NPC, takes
-- its job. Everything sits in workspace[WorkGearNames.Folder], anchored, CanCollide, CanTouch and CanQuery off but the pick
-- boxes. ModuleScript at ServerScriptService.DalbitWork.WorkProps.
--
--   WorkProps.start(deps)   the props made and kept; a second start replaces the first. deps:
--       Kit, Plan, W (WorkConfig.build's), say, hooks (Work's JobStations.Hooks: the tables and their numbers),
--       kitchen() (FoodBus.kitchen), KitchenModule (DalbitNpcs.Kitchen), liftLoad (StaffBus.liftLoad), and the getters
--       not yet on Jobs, each nil-safe (missing: warned once and its props left out or plain):
--         cooks() -> { CookProgress }   each player's Cook job in hand: its ticket, its step index i, the server time
--                                       (GetServerTimeNow) its current step's hold began (holdAt, nil once its Do press
--                                       came) and its current step began (stepAt: FLIP's FRY time). Without it a
--                                       player's Cook is found on the queue with no step lit
--         called() -> { [ticketId]: untilAt }   the called trays (os.clock() until their CALL glow ends)
--         lowerPickup() -> Vector3?     the service lift's pickup on 150, where an arrived tray waits
--   WorkProps.stop()        the props removed and the refresh ended
-- Places: the ticket rail and the stations by JobStations (part names TicketRail, and WorkConfig.Cook.Stations':
-- ButcherBlock, Burner, GreaseLip, FridgeDisplay); the pass along Plan.KITCHEN_PASS ({ 6, 164, 36, 168 }, x 6 to 36) on
-- its top at Plan.Z_MAIN + Plan.COUNTER_Z: the plates on the kitchen's half at WorkGearConfig.Pass.SlotPitch, the trays
-- on the dining half from the hot (east) end, the bell at the row's west end. Sounds: WorkPropsCues.
-- State: the one running instance (its scope, folder and the plates' slots), owned by Work.server through start and stop.
-- Types: Deps, CookProgress.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local LineNames = require(ReplicatedStorage.DalbitLine.LineNames)
local MenuCardFood = require(ReplicatedStorage.DalbitFood.MenuCardFood)
local MenuData = require(ReplicatedStorage.DalbitFood.MenuData)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local JobRules = require(ReplicatedStorage.DalbitWork.JobRules)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local WorkGearConfig = require(ReplicatedStorage.DalbitWork.WorkGearConfig)
local WorkGearNames = require(ReplicatedStorage.DalbitWork.WorkGearNames)
local WorkNames = require(ReplicatedStorage.DalbitWork.WorkNames)
local WorkPropsConfig = require(ReplicatedStorage.DalbitWork.WorkPropsConfig)
local WorkPropsRules = require(ReplicatedStorage.DalbitWork.WorkPropsRules)
local JobStations = require("./JobStations")
local WorkPaths = require("./WorkPaths")
local WorkPropsCues = require("./WorkPropsCues")
local WorkPropsParts = require("./WorkPropsParts")

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlanT = typeof(require(ServerStorage.DalbitBuild.Plan))
type Prop = WorkPropsRules.Prop
type Vec = WorkPropsRules.Vec

export type CookProgress = { player: Player, ticket: number, i: number, holdAt: number?, stepAt: number? }
export type Deps = {
	Kit: KitT,
	Plan: PlanT,
	W: WorkConfig.Config,
	say: (reason: string, message: string) -> (),
	hooks: JobStations.Hooks,
	kitchen: () -> any,
	KitchenModule: any,
	liftLoad: (() -> Vector3?)?,
	lowerPickup: (() -> Vector3?)?,
	cooks: (() -> { CookProgress })?,
	called: (() -> { [number]: number })?,
}

type Live = { prop: Prop, model: Model }
type Running = { scope: Scope.Scope, alive: boolean }

local C, Kind, Stage = WorkPropsConfig, WorkPropsConfig.Kind, WorkPropsConfig.Stage
local K = WorkNames.Kind
local HALF, QUARTER = 0.5, 0.25 -- a centre; the middle of a pass's half (a quarter of its depth in from an edge)

local WorkProps = {}

local running: Running? = nil

local function vec(v: Vector3): Vec
	return { v.X, v.Y, v.Z }
end

local function isPlayer(x: unknown): boolean
	return typeof(x) == "Instance" and x:IsA("Player")
end

-- a part's horizontal face toward the kitchen's centre, and the row along it as its viewer reads (left to right)
local function facingOf(part: BasePart, centre: Vector3): (Vector3, Vector3)
	local look = Vector3.new(part.CFrame.LookVector.X, 0, part.CFrame.LookVector.Z)
	if look.Magnitude == 0 then
		look = Vector3.zAxis
	end
	look = look.Unit
	local toward = centre - part.Position
	if look:Dot(Vector3.new(toward.X, 0, toward.Z)) < 0 then
		look = -look
	end
	return look, (-look):Cross(Vector3.yAxis)
end

local function places(deps: Deps, stations: JobStations.Stations, snap: WorkPropsRules.Snapshot)
	local Kit, Plan = deps.Kit, deps.Plan
	local centre =
		Kit.world((Plan.KITCHEN[1] + Plan.KITCHEN[3]) * HALF, (Plan.KITCHEN[2] + Plan.KITCHEN[4]) * HALF, Plan.Z_MAIN)
	local rail = stations.station(WorkPaths.Station.Rail)
	if rail ~= nil then
		local facing, along = facingOf(rail, centre)
		local length = math.abs(rail.CFrame.RightVector:Dot(along)) * rail.Size.X
			+ math.abs(rail.CFrame.LookVector:Dot(along)) * rail.Size.Z
		local from = rail.Position - along * (length * HALF) - Vector3.yAxis * (rail.Size.Y * HALF)
		snap.railLine = { from = vec(from), along = vec(along), length = length }
		snap.railFacing = vec(facing)
	else
		deps.say("rail", "DalbitWork.WorkProps: no ticket rail found, so no slips or bell hang")
	end
	for key, _ in deps.W.Cook.Stations do
		local part = stations.station(key)
		if part ~= nil then
			local facing, along = facingOf(part, centre)
			local top = part.Position + Vector3.yAxis * (part.Size.Y * HALF)
			snap.stations[key] = { top = vec(top), along = vec(along), facing = vec(facing) }
		else
			deps.say(
				"station:" .. key,
				"DalbitWork.WorkProps: no " .. key .. " station found, so its cooks show no clip or dish"
			)
		end
	end
	local pass, z = Plan.KITCHEN_PASS, Plan.Z_MAIN + Plan.COUNTER_Z
	local depth = pass[4] - pass[2]
	snap.plates = {
		from = vec(Kit.world(pass[1], pass[2] + depth * QUARTER, z)),
		along = { 1, 0, 0 },
		length = pass[3] - pass[1],
	}
	snap.trays = {
		from = vec(Kit.world(pass[3], pass[4] - depth * QUARTER, z)),
		along = { -1, 0, 0 },
		length = pass[3] - pass[1],
	}
	snap.trayPitch = Kit.Food.Models.Tray.L + C.Tray.Gap
end

local function emptySnapshot(): WorkPropsRules.Snapshot
	return {
		rail = {},
		cooks = {},
		lamps = {},
		called = {},
		carries = {},
		slots = {},
		railFacing = { 0, 0, 1 },
		stations = {},
		trayPitch = 1,
	}
end

type Menu = { names: { [string]: string }, classOf: { [string]: string }, items: { [string]: MenuData.Item } }

local function railOf(deps: Deps, k: any, stations: JobStations.Stations, menu: Menu): { WorkPropsRules.RailTicket }
	local out: { WorkPropsRules.RailTicket } = {}
	for _, t in deps.KitchenModule.rail(k) do
		local payload = t.payload
		local mark = if type(payload) == "table" then payload[LineNames.PayloadKey] else nil
		table.insert(out, {
			id = t.id,
			state = t.state,
			dish = JobRules.dish(t, menu.classOf),
			number = stations.numberOf(t.key),
			perfect = if mark == LineNames.Mark.Perfect then true else nil,
		})
	end
	return out
end

-- each ticket's one job on the queue
local function jobsOf(k: any): { [number]: { [string]: any } }
	local out: { [number]: { [string]: any } } = {}
	for _, job in k.q.jobs do
		if job.ticket ~= nil then
			out[job.ticket] = job
		end
	end
	return out
end

local function cookOf(deps: Deps, k: any, menu: Menu, c: CookProgress): WorkPropsRules.Cook?
	local t = deps.KitchenModule.get(k, c.ticket)
	if t == nil then
		return nil
	end
	local method, item = JobRules.cookMethod(t, menu.classOf, deps.W, deps.Kit.Food)
	if method == nil then
		return nil
	end
	return {
		ticket = c.ticket,
		method = method,
		i = c.i,
		dish = item or JobRules.dish(t, menu.classOf),
		holdAt = c.holdAt,
		stepAt = c.stepAt,
	}
end

-- the players' Cook jobs: Jobs' progress, else the queue's taken Cooks with no step lit
local function cooksOf(deps: Deps, k: any, jobs: { [number]: { [string]: any } }, menu: Menu): { WorkPropsRules.Cook }
	local progress: { CookProgress } = {}
	if deps.cooks ~= nil then
		progress = deps.cooks()
	else
		deps.say(
			"cooks",
			"DalbitWork.WorkProps: Jobs gives no cooks() getter, so a cook's clip lights no step and the pot shows no hold"
		)
		for id, job in jobs do
			if job.kind == K.Cook and isPlayer(job.staff) then
				table.insert(progress, { player = job.staff, ticket = id, i = 0 })
			end
		end
	end
	local out: { WorkPropsRules.Cook } = {}
	for _, c in progress do
		local cook = cookOf(deps, k, menu, c)
		if cook ~= nil then
			table.insert(out, cook)
		end
	end
	return out
end

-- the trays: carry-ready at the pass (a Plated ticket whose Carry or Lift is open), delivery tables (a player's Carry
-- out), the racks (151's while a player holds a Lift; 150's while an arrived tray's Carry is open)
local function traysOf(
	deps: Deps,
	k: any,
	jobs: { [number]: { [string]: any } },
	stations: JobStations.Stations,
	snap: WorkPropsRules.Snapshot
)
	local KM = deps.KitchenModule
	for _, t in KM.lamps(k) do
		local job = jobs[t.id]
		if job ~= nil and job.staff == nil and job.waiting ~= true and (job.kind == K.Carry or job.kind == K.Lift) then
			table.insert(snap.lamps, { id = t.id })
		end
	end
	local loading, arrived = false, false
	for id, job in jobs do
		local t = KM.get(k, id)
		if job.kind == K.Carry and isPlayer(job.staff) and t ~= nil and type(t.key) == "string" then
			local at = stations.tableAt(t)
			if at ~= nil then
				table.insert(snap.carries, { key = t.key, at = vec(at) })
			end
		end
		loading = loading or (job.kind == K.Lift and isPlayer(job.staff))
		arrived = arrived or (job.kind == K.Carry and job.staff == nil and t ~= nil and t.state == KM.STATE.Arrived)
	end
	local load = if loading and deps.liftLoad ~= nil then deps.liftLoad() else nil
	snap.rackLoad = if load ~= nil then vec(load) else nil
	if arrived and deps.lowerPickup == nil then
		deps.say("pickup", "DalbitWork.WorkProps: no lowerPickup() getter, so 150's rack shows no tray to take")
	end
	local pickup = if arrived and deps.lowerPickup ~= nil then deps.lowerPickup() else nil
	snap.rackPickup = if pickup ~= nil then vec(pickup) else nil
end

local function calledOf(deps: Deps): { [number]: boolean }
	local out: { [number]: boolean } = {}
	if deps.called == nil then
		deps.say(
			"called",
			"DalbitWork.WorkProps: Jobs gives no called() getter, so a called tray's lamp does not brighten"
		)
		return out
	end
	local now = os.clock()
	for id, untilAt in deps.called() do
		if untilAt > now then
			out[id] = true
		end
	end
	return out
end

-- the plates' slots: Ready and Plating tickets in JobRules' seeded order, kept where they stand
local function slotsOf(
	snap: WorkPropsRules.Snapshot,
	prev: { [number]: number },
	seed: number,
	states: any
): { [number]: number }
	local ready: { { id: number } } = {}
	for _, t in snap.rail do
		if t.state == states.Ready or t.state == states.Plating then
			table.insert(ready, { id = t.id })
		end
	end
	local line = snap.plates
	local count = if line ~= nil then math.floor(line.length / WorkGearConfig.Pass.SlotPitch) else 0
	return WorkPropsRules.slots(prev, JobRules.plates(ready :: any, seed), seed, count)
end

local function menuOf(): Menu
	local m: Menu = { names = {}, classOf = {}, items = {} }
	for _, item in MenuData.items do
		m.names[item.key], m.classOf[item.key], m.items[item.key] = item.name, item.class, item
	end
	return m
end

-- the props' sounds that mark a change: SLICE's knock as the slab becomes strips, a PERFECT plate's chime once
local function marks(cues: WorkPropsCues.Cues, chimed: { [number]: boolean }, old: Live?, p: Prop, model: Model)
	if p.kind == Kind.Dish and old ~= nil and old.prop.stage == Stage.Slab and p.stage ~= Stage.Slab then
		cues.knock(model)
	elseif p.kind == Kind.Plate and p.perfect == true and p.ticket ~= nil and not chimed[p.ticket] then
		chimed[p.ticket] = true
		cues.chime(model)
	end
end

function WorkProps.stop()
	local r = running
	running = nil
	if r ~= nil then
		r.alive = false
		r.scope:clean()
	end
end

function WorkProps.start(deps: Deps)
	WorkProps.stop()
	local r: Running = { scope = Scope.new(), alive = true }
	running = r
	local Kit, say = deps.Kit, deps.say
	local folder = Instance.new("Folder")
	folder.Name = WorkGearNames.Folder
	r.scope:add(folder)
	local stations = JobStations.new({ Kit = Kit, Plan = deps.Plan, W = deps.W, hooks = deps.hooks, say = say })
	local menu = menuOf()
	local card = MenuCardFood.new(Kit)
	local T = Kit.Food.Table
	local cues = WorkPropsCues.new({ Kit = Kit, say = say })
	local parts = WorkPropsParts.new({
		Kit = Kit,
		cues = cues,
		say = say,
		food = function(dish: string?): Model?
			local item = if dish ~= nil then menu.items[dish] else nil
			return if item ~= nil then card(item) else nil
		end,
		cut = function(dish: string?): string
			local item = if dish ~= nil then menu.items[dish] else nil
			local grill = if item ~= nil then T.GrillClass[item.class] else nil
			local cut = if grill ~= nil then T.CutKind[grill] else nil
			return if cut ~= nil then cut else T.CutKind.Thick
		end,
	})
	local ctx: WorkPropsRules.Ctx = {
		work = deps.W,
		states = deps.KitchenModule.STATE,
		names = menu.names,
		cookSeconds = function(dish: string?): number?
			return WorkPropsRules.cookSeconds(dish, menu.classOf, Kit.Food)
		end,
	}
	local seed = Random.new():NextInteger(1, 2 ^ 30) -- one pass, one seed: every PASS worker sees these plates
	local slots: { [number]: number } = {}
	local live: { [string]: Live } = {}
	local chimed: { [number]: boolean } = {}

	local function snapshot(): WorkPropsRules.Snapshot
		local snap = emptySnapshot()
		places(deps, stations, snap)
		local k = deps.kitchen()
		if k == nil then
			say("kitchen", "DalbitWork.WorkProps: no kitchen on the FoodBus yet, so only the bell stands")
			return snap
		end
		local jobs = jobsOf(k)
		snap.rail = railOf(deps, k, stations, menu)
		snap.cooks = cooksOf(deps, k, jobs, menu)
		traysOf(deps, k, jobs, stations, snap)
		snap.called = calledOf(deps)
		slots = slotsOf(snap, slots, seed, ctx.states)
		snap.slots = slots
		return snap
	end

	local function refresh()
		local now = workspace:GetServerTimeNow()
		local seen: { [string]: boolean } = {}
		for _, p in WorkPropsRules.wanted(snapshot(), ctx) do
			seen[p.key] = true
			local old = live[p.key]
			if old == nil or old.prop.sig ~= p.sig then
				if old ~= nil then
					old.model:Destroy()
				end
				local model = parts.build(p, now)
				model.Parent = folder
				live[p.key] = { prop = p, model = model }
				marks(cues, chimed, old, p, model)
			else
				parts.tick(old.model, old.prop, now)
			end
		end
		for key, l in live do
			if not seen[key] then
				l.model:Destroy()
				live[key] = nil
				if l.prop.kind == Kind.Plate and l.prop.ticket ~= nil then
					chimed[l.prop.ticket] = nil
				end
			end
		end
	end

	folder.Parent = workspace
	task.spawn(function()
		while r.alive do
			local ok: boolean, err: unknown = pcall(refresh)
			if not ok then
				say(
					"refresh:" .. tostring(err),
					"DalbitWork.WorkProps: a refresh failed, the props stand as they were: " .. tostring(err)
				)
			end
			task.wait(C.Refresh)
		end
	end)
end

return WorkProps
