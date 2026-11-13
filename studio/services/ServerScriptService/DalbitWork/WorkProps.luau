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
--   WorkProps.start(deps)   the props made and kept; a second start replaces the first, and deps.scope's clean stops
--       them. deps: { Kit, Plan, W (WorkConfig.build's), jobs (Jobs: floor().plates, the pass's one order of the Ready
--       plates; cooks(), each player's Cook in hand with its step index, stepAt and holdAt on GetServerTimeNow; called(),
--       the called trays' os.clock() ends), say, scope }. The rest WorkProps finds itself: the food's Tables and Setting
--       (WorkWatch at W.Hooks), and DalbitNpcs' FoodBus (the kitchen), Kitchen and StaffBus (liftLoad, lowerPickup)
--   WorkProps.stop()        the props removed and the refresh ended
-- Places: the ticket rail and the stations by JobStations (part names TicketRail, and WorkConfig.Cook.Stations':
-- ButcherBlock, Burner, GreaseLip, FridgeDisplay); the pass along Plan.KITCHEN_PASS ({ 6, 164, 36, 168 }, x 6 to 36) on
-- its top at Plan.Z_MAIN + Plan.COUNTER_Z: the plates on the kitchen's half at WorkGearConfig.Pass.SlotPitch, the trays
-- on the dining half from the hot (east) end, the bell at the row's west end. Sounds: WorkPropsCues.
-- State: the one running instance (its scope, folder, live props and the plates' slots), owned by Work.server through start and stop.
-- Types: Deps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local BuildingFrame = require(ServerStorage.DalbitBuild.BuildingFrame) -- Kit's sibling (deps.Kit is DalbitBuild's)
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
local Jobs = require("./Jobs")
local WorkPaths = require("./WorkPaths")
local WorkWatch = require("./WorkWatch")
local WorkPropsCues = require("./WorkPropsCues")
local WorkPropsParts = require("./WorkPropsParts")

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlanT = typeof(require(ServerStorage.DalbitBuild.Plan))
type Prop = WorkPropsRules.Prop
type Vec = WorkPropsRules.Vec

type FoodBusT = typeof(require(ServerScriptService.DalbitNpcs.FoodBus))
type KitchenT = typeof(require(ServerScriptService.DalbitNpcs.Kitchen))
type StaffBusT = typeof(require(ServerScriptService.DalbitNpcs.StaffBus))
type CookProgress = Jobs.CookView

export type Deps = {
	Kit: KitT,
	Plan: PlanT,
	W: WorkConfig.Config,
	jobs: Jobs.Jobs,
	say: (reason: string, message: string) -> (),
	scope: Scope.Scope,
}
-- the other systems' modules WorkProps reads, found once the house runs
type Seams = { FoodBus: FoodBusT, Kitchen: KitchenT, StaffBus: StaffBusT }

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
	-- the kitchen's plate points and the pass's run on the Building, through its frame
	local frame = Kit.Building
	local centre = BuildingFrame.toWorld(
		frame,
		(Plan.KITCHEN[1] + Plan.KITCHEN[3]) * HALF,
		(Plan.KITCHEN[2] + Plan.KITCHEN[4]) * HALF,
		Plan.Z_MAIN
	)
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
		from = vec(BuildingFrame.toWorld(frame, pass[1], pass[2] + depth * QUARTER, z)),
		along = { BuildingFrame.plateVectorToWorld(frame, 1, 0, 0) },
		length = pass[3] - pass[1],
	}
	snap.trays = {
		from = vec(BuildingFrame.toWorld(frame, pass[3], pass[4] - depth * QUARTER, z)),
		along = { BuildingFrame.plateVectorToWorld(frame, -1, 0, 0) },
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

local function railOf(km: any, k: any, stations: JobStations.Stations, menu: Menu): { WorkPropsRules.RailTicket }
	local out: { WorkPropsRules.RailTicket } = {}
	for _, t in km.rail(k) do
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

-- the players' Cook jobs (Jobs.cooks), each with the basket item its method cooks, the dish its model shows
local function cooksOf(deps: Deps, km: any, k: any, menu: Menu): { WorkPropsRules.Cook }
	local out: { WorkPropsRules.Cook } = {}
	for _, c: CookProgress in deps.jobs.cooks() do
		local t = km.get(k, c.ticket)
		if t ~= nil then
			local _, item = JobRules.cookMethod(t, menu.classOf, deps.W, deps.Kit.Food)
			table.insert(out, {
				ticket = c.ticket,
				method = c.method,
				i = c.i,
				dish = if item ~= nil then item else JobRules.dish(t, menu.classOf),
				holdAt = c.holdAt,
				stepAt = c.stepAt,
			})
		end
	end
	return out
end

-- the trays: carry-ready at the pass (a Plated ticket whose Carry or Lift is open), delivery tables (a player's Carry
-- out), the racks (151's while a player holds a Lift; 150's while an arrived tray's Carry is open)
local function traysOf(
	seams: Seams,
	k: any,
	jobs: { [number]: { [string]: any } },
	stations: JobStations.Stations,
	snap: WorkPropsRules.Snapshot,
	say: (reason: string, message: string) -> ()
)
	local km, bus = seams.Kitchen, seams.StaffBus
	for _, t in km.lamps(k) do
		local job = jobs[t.id]
		if job ~= nil and job.staff == nil and job.waiting ~= true and (job.kind == K.Carry or job.kind == K.Lift) then
			table.insert(snap.lamps, { id = t.id })
		end
	end
	local loading, arrived = false, false
	for id, job in jobs do
		local t = km.get(k, id)
		if job.kind == K.Carry and isPlayer(job.staff) and t ~= nil and type(t.key) == "string" then
			local at = stations.tableAt(t)
			if at ~= nil then
				table.insert(snap.carries, { key = t.key, at = vec(at) })
			end
		end
		loading = loading or (job.kind == K.Lift and isPlayer(job.staff))
		arrived = arrived or (job.kind == K.Carry and job.staff == nil and t ~= nil and t.state == km.STATE.Arrived)
	end
	local liftLoad, lowerPickup = bus.liftLoad, bus.lowerPickup
	if (loading and liftLoad == nil) or (arrived and lowerPickup == nil) then
		say(
			"racks",
			"DalbitWork.WorkProps: StaffBus has no liftLoad or lowerPickup yet, so a service car's rack shows no box"
		)
	end
	local load = if loading and liftLoad ~= nil then liftLoad() else nil
	local pickup = if arrived and lowerPickup ~= nil then lowerPickup() else nil
	snap.rackLoad = if load ~= nil then vec(load) else nil
	snap.rackPickup = if pickup ~= nil then vec(pickup) else nil
end

local function calledOf(jobs: Jobs.Jobs): { [number]: boolean }
	local out: { [number]: boolean } = {}
	local now = os.clock()
	for id, untilAt in jobs.called() do
		if untilAt > now then
			out[id] = true
		end
	end
	return out
end

-- the plates' slots: each kept from its placing until it leaves the pass, a new one in the first free slot by the pass's
-- one order (Jobs.floor().plates)
local function slotsOf(snap: WorkPropsRules.Snapshot, prev: { [number]: number }, jobs: Jobs.Jobs): { [number]: number }
	local line = snap.plates
	local count = if line ~= nil then math.floor(line.length / WorkGearConfig.Pass.SlotPitch) else 0
	return WorkPropsRules.slots(prev, jobs.floor().plates, count)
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

-- DalbitNpcs' modules, waited for a bounded time in the refresh's own thread (Work.server has them by then)
local function seamsOf(say: (reason: string, message: string) -> ()): Seams?
	local npcs = ServerScriptService:WaitForChild(WorkPaths.Npcs, C.WaitSeconds)
	local function find(name: string): ModuleScript?
		local m = if npcs ~= nil then npcs:WaitForChild(name, C.WaitSeconds) else nil
		return if m ~= nil and m:IsA("ModuleScript") then m else nil
	end
	local food, kitchen, bus = find(WorkPaths.Npc.FoodBus), find(WorkPaths.Npc.Kitchen), find(WorkPaths.Npc.StaffBus)
	if food == nil or kitchen == nil or bus == nil then
		say(
			"seams",
			"DalbitWork.WorkProps: DalbitNpcs' FoodBus, Kitchen or StaffBus is missing, so no work props stand"
		)
		return nil
	end
	return {
		FoodBus = require(food) :: FoodBusT,
		Kitchen = require(kitchen) :: KitchenT,
		StaffBus = require(bus) :: StaffBusT,
	}
end

function WorkProps.stop()
	local r = running
	running = nil
	if r ~= nil then
		r.alive = false
		r.scope:clean()
	end
end

-- the food's Tables and Setting (a table's place and number), found when they appear, as Work.server finds them
local function hooksOf(deps: Deps, scope: Scope.Scope): JobStations.Hooks
	local hooks: JobStations.Hooks = { tables = nil, setting = nil }
	WorkWatch.at(scope, deps.W.Hooks.Tables, function(m)
		hooks.tables = WorkWatch.module(m, { "partOf", "anchorOf", "all" }, deps.say)
	end)
	WorkWatch.at(scope, deps.W.Hooks.Setting, function(m)
		hooks.setting = WorkWatch.module(m, { "numberOf" }, deps.say)
	end)
	return hooks
end

local function partsOf(
	Kit: KitT,
	menu: Menu,
	cues: WorkPropsCues.Cues,
	say: (string, string) -> ()
): WorkPropsParts.Parts
	local card = MenuCardFood.new(Kit)
	local T = Kit.Food.Table
	local reps = WorkPropsRules.representatives(menu.classOf, T.KitchenClass)
	-- the menu item a dish names: a menu key, or an NPC ticket's kitchen class as its representative item
	local function itemOf(dish: string?): MenuData.Item?
		if dish == nil then
			return nil
		end
		local key = if menu.items[dish] ~= nil then dish else reps[dish]
		return if key ~= nil then menu.items[key] else nil
	end
	return WorkPropsParts.new({
		Kit = Kit,
		cues = cues,
		say = say,
		food = function(dish: string?): Model?
			local item = itemOf(dish)
			return if item ~= nil then card(item) else nil
		end,
		cut = function(dish: string?): string
			local item = itemOf(dish)
			local grill = if item ~= nil then T.GrillClass[item.class] else nil
			local cut = if grill ~= nil then T.CutKind[grill] else nil
			return if cut ~= nil then cut else T.CutKind.Thick
		end,
	})
end

function WorkProps.start(deps: Deps)
	WorkProps.stop()
	local r: Running = { scope = Scope.new(), alive = true }
	running = r
	deps.scope:add(function()
		if running == r then
			WorkProps.stop()
		end
	end)
	local Kit, say = deps.Kit, deps.say
	local folder = Instance.new("Folder")
	folder.Name = WorkGearNames.Folder
	r.scope:add(folder)
	local stations =
		JobStations.new({ Kit = Kit, Plan = deps.Plan, W = deps.W, hooks = hooksOf(deps, r.scope), say = say })
	local menu = menuOf()
	local cues = WorkPropsCues.new({ Kit = Kit, say = say })
	local parts = partsOf(Kit, menu, cues, say)
	local live: { [string]: Live } = {}
	local chimed: { [number]: boolean } = {}
	local slots: { [number]: number } = {} -- the plates' slots, this instance's: kept from refresh to refresh

	local function snapshot(seams: Seams): WorkPropsRules.Snapshot
		local snap = emptySnapshot()
		places(deps, stations, snap)
		local k = seams.FoodBus.kitchen
		if k == nil then
			say("kitchen", "DalbitWork.WorkProps: no kitchen on the FoodBus yet, so only the bell stands")
			return snap
		end
		local km = seams.Kitchen
		local jobs = jobsOf(k)
		snap.rail = railOf(km, k, stations, menu)
		snap.cooks = cooksOf(deps, km, k, menu)
		traysOf(seams, k, jobs, stations, snap, say)
		snap.called = calledOf(deps.jobs)
		slots = slotsOf(snap, slots, deps.jobs)
		snap.slots = slots
		return snap
	end

	local function refresh(seams: Seams, ctx: WorkPropsRules.Ctx)
		local now = workspace:GetServerTimeNow()
		local seen: { [string]: boolean } = {}
		for _, p in WorkPropsRules.wanted(snapshot(seams), ctx) do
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
		local seams = seamsOf(say)
		if seams == nil then
			return
		end
		local ctx: WorkPropsRules.Ctx = {
			work = deps.W,
			states = seams.Kitchen.STATE,
			names = menu.names,
			cookSeconds = function(dish: string?): number?
				return WorkPropsRules.cookSeconds(dish, menu.classOf, Kit.Food)
			end,
		}
		while r.alive do
			local ok: boolean, err: unknown = pcall(refresh, seams, ctx)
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
