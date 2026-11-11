--!strict
-- TablesidePress: a staff player's GRILL FOR GUESTS visit (brief 61 item 57), JobPress's and JobOffers' seam into the food
-- side's grills (TablesideHooks). The decisions are TablesideRules' and JobRules'; this gathers the state and runs the
-- presses. A visit is a GrillFor job on the NPC queue (Service) taken by the player and held in PlayerJob.grill; its end is
-- always the bound handler's say (TablesideHooks.finished). ModuleScript at ServerScriptService.DalbitWork.TablesidePress.
--
--   TablesidePress.is(verb) -> boolean      an offer verb this module presses: Grill, Turn, Take, GrillDone
--   TablesidePress.press(env, p, q, offer, seam)   Grill: the hook's start, then the table's job taken (Service.take with a
--                          filter for the table, its zone allowed); Turn and Take: the hook's act, then finished; GrillDone:
--                          pressedDone told, then finished. A finished visit pays through seam.finish (JOB 5) or, unpaid, finishes the queue's job and
--                          drops it with nothing paid
--   TablesidePress.step(env, p, q, seam)    each Jobs.step pass while a visit is held: finished asked; an unpaid end drops
--                          with the line WorkConfig.Client.NothingToGrill
--   TablesidePress.grillState(env, p) -> JobRules.GrillState?   what JobRules.offers needs: nil without the Grill verb
-- Types: Seam (JobPress's finish and drop).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JobRules = require(ReplicatedStorage.DalbitWork.JobRules)
local WorkNames = require(ReplicatedStorage.DalbitWork.WorkNames)
local JobTypes = require("./JobTypes")
local TablesideHooks = require("./TablesideHooks")
local TablesideRules = require("./TablesideRules")

local Kind, Verb, Offer = WorkNames.Kind, WorkNames.Verb, WorkNames.Offer
local Outcome = TablesideRules.Outcome

type Queue = { jobs: { JobTypes.Job } }
export type Seam = {
	finish: (env: JobTypes.Env, p: JobTypes.PlayerJob, q: Queue, verb: string) -> (),
	drop: (p: JobTypes.PlayerJob, line: string?) -> (),
}

local TablesidePress = {}

function TablesidePress.is(verb: string): boolean
	return verb == Offer.Grill or verb == Offer.Turn or verb == Offer.Take or verb == Offer.GrillDone
end

local function keysOf(env: JobTypes.Env): { string }
	local tables = env.ctx.hooks.tables
	return if tables ~= nil then tables.all() else {}
end

-- the table's open GrillFor job taken by the player: Service.take, which the job's zone is allowed for (the visit is at a
-- table, not in the kitchen's zones)
local function takeAt(env: JobTypes.Env, p: JobTypes.PlayerJob, q: Queue, key: string): JobTypes.Job?
	local ctx = env.ctx
	local party = ctx.tableParty(Kind.GrillFor, key)
	local zones: { [string]: boolean } = table.clone(p.zones or {})
	for _, job in q.jobs do
		if job.kind == Kind.GrillFor and TablesideRules.isAt(job, key, party) and type(job.zone) == "string" then
			zones[job.zone] = true
		end
	end
	local skip = JobRules.skip(Kind.GrillFor, {
		can = function(job: JobTypes.Job): boolean
			return TablesideRules.isAt(job, key, party)
		end,
	})
	local job = ctx.Service.take(q, p.player, zones, os.clock(), skip)
	if job ~= nil then
		p.job, p.ticket, p.steppedAt, p.result = job, nil, os.clock(), nil
		p.grill = { key = key, acted = false }
	end
	return job
end

-- ask finished and act on the answer: Paid pays through the seam, Unpaid finishes the queue's job and drops it (the line
-- said when one is given), Keep leaves the visit in hand
local function settle(env: JobTypes.Env, p: JobTypes.PlayerJob, q: Queue, seam: Seam, line: string?)
	local grill = p.grill
	if grill == nil then
		return
	end
	local done, paid = TablesideHooks.finished(p.player, grill.key)
	local outcome = TablesideRules.settle(done, paid)
	if outcome == Outcome.Paid then
		seam.finish(env, p, q, Verb.Grill)
	elseif outcome == Outcome.Unpaid then
		if p.job ~= nil and table.find(q.jobs, p.job) ~= nil then
			env.ctx.Service.finish(q, p.job) -- fires the food side's JobDone, which closes the request
		end
		seam.drop(p, line)
	end
end

local function startVisit(env: JobTypes.Env, p: JobTypes.PlayerJob, q: Queue, key: string)
	if not TablesideHooks.start(p.player, key) then
		env.ctx.say(
			"tablesideStart",
			"DalbitWork.TablesidePress: the food side refused a GRILL FOR GUESTS start at " .. key
		)
		return
	end
	if takeAt(env, p, q, key) == nil then
		env.ctx.say(
			"tablesideTake",
			"DalbitWork.TablesidePress: no open GrillFor job to take at " .. key .. " after start"
		)
	end
end

function TablesidePress.press(env: JobTypes.Env, p: JobTypes.PlayerJob, q: Queue, offer: JobRules.Offer, seam: Seam)
	local key, verb = offer.key, offer.verb
	if key == nil then
		env.ctx.say("tablesideKey", "DalbitWork.TablesidePress: a " .. verb .. " offer carries no table key; ignored")
		return
	end
	if verb == Offer.Grill then
		if p.job == nil then
			startVisit(env, p, q, key)
		end
		return
	end
	local grill = p.grill
	if grill == nil or grill.key ~= key then
		return -- no visit at that table in hand: the offer was stale
	end
	if verb == Offer.GrillDone then
		TablesideHooks.pressedDone(p.player, key)
		if grill.acted then
			settle(env, p, q, seam, nil)
		end
		return
	end
	local acted = if verb == Offer.Turn then TablesideHooks.turn(p.player, key) else TablesideHooks.take(p.player, key)
	if acted then
		grill.acted = true
		p.steppedAt = os.clock()
		settle(env, p, q, seam, nil)
	end
end

function TablesidePress.step(env: JobTypes.Env, p: JobTypes.PlayerJob, q: Queue, seam: Seam)
	settle(env, p, q, seam, env.ctx.W.Client.NothingToGrill :: string)
end

function TablesidePress.grillState(env: JobTypes.Env, p: JobTypes.PlayerJob): JobRules.GrillState?
	if p.verbs[Verb.Grill] ~= true then
		return nil
	end
	local stations = env.stations
	local function spot(key: string): Vector3?
		return stations.raised(stations.tableAt({ key = key }))
	end
	local grill = p.grill
	if p.job ~= nil then
		if grill == nil then
			return nil
		end
		local can = TablesideHooks.can(grill.key)
		local held = { key = grill.key, at = spot(grill.key), turn = can.turn, take = can.take, acted = grill.acted }
		return { tables = {}, held = held }
	end
	local k = env.ctx.kitchen()
	local keys = keysOf(env)
	local open = if k ~= nil
		then TablesideRules.openKeys(k.q.jobs, keys, Kind.GrillFor, function(key: string): string
			return env.ctx.tableParty(Kind.GrillFor, key)
		end)
		else {}
	local tables: { JobRules.GrillTable } = {}
	for _, key in keys do
		table.insert(tables, {
			key = key,
			at = spot(key),
			start = open[key] == true or TablesideHooks.offerable(p.player, key),
		})
	end
	return { tables = tables, held = nil }
end

return TablesidePress
