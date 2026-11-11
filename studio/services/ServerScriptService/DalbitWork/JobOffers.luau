--!strict
-- JobOffers: the station prompts a clocked-in player is offered each pass (6c-design.md decisions 8-11), from the NPC
-- queue's open jobs, the player's held job and the places of the house: JobRules.offers decides, this gathers the
-- state. ModuleScript at ServerScriptService.DalbitWork.JobOffers.
--
--   JobOffers.offers(env, p) -> { Offer }   the prompts to show the player now: the front roles' first, then the kitchen's
--                                           (none while the house is not running)
--   JobOffers.queueOf(env) -> (Kitchen?, queue?)   the kitchen and its service queue (FoodBus.kitchen), nil off the house
-- Offer is JobRules.Offer.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JobRules = require(ReplicatedStorage.DalbitWork.JobRules)
local WorkNames = require(ReplicatedStorage.DalbitWork.WorkNames)
local JobTypes = require("./JobTypes")
local TablesidePress = require("./TablesidePress")
local WorkPaths = require("./WorkPaths")

local Kind, Verb = WorkNames.Kind, WorkNames.Verb

local JobOffers = {}

function JobOffers.queueOf(env: JobTypes.Env): (JobTypes.Kitchen?, { jobs: { JobTypes.Job } }?)
	local k = env.ctx.kitchen()
	return k, if k ~= nil then k.q else nil
end

-- whether an open job of kind waits for the player in its zones (one it may take, its place known), and whether a
-- called tray is among them
local function openOf(
	env: JobTypes.Env,
	p: JobTypes.PlayerJob,
	q: { jobs: { JobTypes.Job } },
	kind: string
): (boolean, boolean)
	local ctx = env.ctx
	if p.zones == nil or not ctx.Service.mayTake(p.role, kind, ctx.Kit.Npc) then
		return false, false
	end
	local k = ctx.kitchen()
	local can: ((JobTypes.Job) -> boolean)? = nil
	if kind == Kind.Carry and k ~= nil then
		can = function(job)
			local t = if job.ticket ~= nil then ctx.KitchenModule.get(k, job.ticket) else nil
			return t ~= nil and env.stations.tableAt(t) ~= nil
		end
	end
	local skip = JobRules.skip(kind, { can = can })
	local any, glow = false, false
	local now = os.clock()
	for _, job in ctx.Service.open(q, p.zones) do
		if not skip(job) then
			any = true
			glow = glow or (job.ticket ~= nil and (env.called[job.ticket] or 0) > now)
		end
	end
	return any, glow
end

local function kitchenOffers(env: JobTypes.Env, p: JobTypes.PlayerJob): { JobRules.Offer }
	local ctx = env.ctx
	local k, q = JobOffers.queueOf(env)
	if k == nil or q == nil then
		return {}
	end
	local open: { [string]: boolean } = {}
	local glow = false
	if p.job == nil then
		open[Kind.Cook] = p.verbs[Verb.Cook] == true and (openOf(env, p, q, Kind.Cook))
		open[Kind.Lift] = p.verbs[Verb.Run] == true and (openOf(env, p, q, Kind.Lift))
		if p.verbs[Verb.Carry] == true then
			open[Kind.Carry], glow = openOf(env, p, q, Kind.Carry)
		end
	end
	local ticket = if p.ticket ~= nil then ctx.KitchenModule.get(k, p.ticket) else nil
	local rail = env.stations.station(WorkPaths.Station.Rail)
	local load = ctx.StaffBus.liftLoad
	local at: JobRules.AtPlaces = {
		rail = if rail ~= nil then rail.Position else nil,
		lift = if p.verbs[Verb.Run] == true and load ~= nil then env.stations.raised(load()) else nil,
		pickup = p.pickup,
		bar = p.counter,
		desk = p.desk,
		table = if ticket ~= nil
				and p.job ~= nil
				and p.job.kind == Kind.Carry
			then env.stations.tableAt(ticket)
			else nil,
		station = function(key: string): Vector3?
			local s = env.stations.station(key)
			return if s ~= nil then s.Position else nil
		end,
	}
	return JobRules.offers({
		verbs = p.verbs,
		job = p.job,
		cook = p.cook,
		open = open,
		glow = glow,
		at = at,
		grill = TablesidePress.grillState(env, p),
	}, ctx.W)
end

-- the front roles' prompts (FrontJobs: no kitchen needed), then the kitchen's
function JobOffers.offers(env: JobTypes.Env, p: JobTypes.PlayerJob): { JobRules.Offer }
	local out: { JobRules.Offer } = {}
	for _, o in env.ctx.front.offers(p) do
		table.insert(out, o)
	end
	for _, o in kitchenOffers(env, p) do
		table.insert(out, o)
	end
	return out
end

return JobOffers
