--!strict
-- The room's aggregate flash guard (brief 41 item 19): it keeps the whole room, every family together, within the
-- flash cap (params.maxRate flashes a second over params.window seconds). Each family's per-fixture gate caps that
-- family alone, so out of phase the room can pass the cap; every family's flashes gate on the one plan this module
-- compiles, and the families' own gates stay as a final cap. The guard only drops flashes: it never raises a rate,
-- adds a flash or moves one. It counts timing only (archive docs/11 "Aggregate flash scheduling"): it is not a
-- screen-space flash evaluator and makes no accessibility-compliance claim (archive docs/16): luminance, red flash,
-- area and moving beams are outside it.
--
-- The family order is params.rank, which the venue adapter fills from Kit with the user's ruling (heads, then the
-- architecture tier, then lasers, then events); onsets within params.clusterWindow of a cluster's start count as one
-- flash; under reduced motion nothing flashes. No Kit and no venue names: every value arrives in params.
--
-- Algorithm (deterministic, compiled once per track over every family's onsets, so a seek or a join gets the same
-- answer, I05 and I06):
--   1. requests are sorted by (time, id); a cluster starts at the first request not yet in one and takes every later
--      request at most clusterWindow after that start. Its time is the start, its rank the highest
--      params.rank[family] of its members and its priority the highest member priority;
--   2. clusters are taken in (rank desc, priority desc, time asc, first id asc) order, and one is accepted when, with
--      it, no half-open window (s - window, s] holds more than floor(maxRate * window) accepted cluster starts
--      (RoomMath.FLASH_SLACK on the open end, as the reference). With every cluster of one rank and one priority this
--      is the reference flash_schedule (RoomMath.flashSchedule) over the cluster starts;
--   3. every member of an accepted cluster is accepted, at its own time.
--
-- API:
--   compile(requests: { FlashRequest }, params: FlashParams, reduceMotion: boolean) -> Outcome<FlashPlan>: the
--     track's plan, frozen. It fails with Reason.InvalidInput for a non-finite time or priority, an empty or
--     duplicate id, a family with no finite rank, a negative or non-finite maxRate or clusterWindow, or a window
--     that isn't finite and positive. Under reduceMotion the input is still checked and nothing is accepted. It is
--     planning-time and allocates;
--   accepted(plan, id: string) -> boolean: the request was accepted;
--   acceptedIds(plan) -> { [string]: boolean }: the accepted ids (the plan's frozen set);
--   allowedAt(plan, family: RoomFamily, time: number, tolerance: number) -> boolean: an accepted onset of that
--     family lies in [time - tolerance, time + tolerance]; false for a non-finite time. A binary search: it allocates
--     nothing, so it is safe per frame;
--   gate(plan, family: RoomFamily, tolerance: number) -> RoomTypes.FlashGate: allowedAt for one family and
--     tolerance, a closure built once per family for the family's evaluate gate argument; it allocates nothing per
--     call;
--   count(plan, from: number, to: number) -> number: the accepted cluster starts in (from, to], for tests and
--     diagnostics, with RoomMath.FLASH_SLACK on the open end as the guard's own window.
-- Pure: no Roblox API, no Kit, no state. ModuleScript at ReplicatedStorage.DalbitClub.Show.FlashGuard. Mirror of
-- studio/club/client/Show/FlashGuard.luau.
local BeatMap = require("./BeatMap")
local RoomMath = require("./RoomMath")
local RoomTypes = require("./RoomTypes")
local ShowNames = require("./ShowNames")
local ShowTypes = require("./ShowTypes")

type FlashRequest = RoomTypes.FlashRequest
type FlashParams = RoomTypes.FlashParams
type FlashPlan = RoomTypes.FlashPlan
type RoomFamily = RoomTypes.RoomFamily
type FlashGate = RoomTypes.FlashGate
type Outcome<T> = ShowTypes.Outcome<T>

-- one cluster of requests: its start time, rank, priority, first member's id and its members
type Cluster = { time: number, rank: number, priority: number, firstId: string, members: { FlashRequest } }

local FlashGuard = {}

local isFinite = BeatMap.isFinite
local bisectRight = BeatMap.bisectRight

local function invalid(): Outcome<FlashPlan>
	return { ok = false, reason = ShowNames.Reason.InvalidInput }
end

local function paramsValid(params: FlashParams): boolean
	return isFinite(params.maxRate)
		and params.maxRate >= 0
		and isFinite(params.window)
		and params.window > 0
		and isFinite(params.clusterWindow)
		and params.clusterWindow >= 0
end

local function requestsValid(requests: { FlashRequest }, params: FlashParams): boolean
	local seen: { [string]: boolean } = {}
	for _, request in requests do
		local rank = params.rank[request.family]
		if #request.id == 0 or seen[request.id] ~= nil then
			return false
		end
		if not (isFinite(request.time) and isFinite(request.priority) and rank ~= nil and isFinite(rank)) then
			return false
		end
		seen[request.id] = true
	end
	return true
end

local function byTimeThenId(a: FlashRequest, b: FlashRequest): boolean
	if a.time ~= b.time then
		return a.time < b.time
	end
	return a.id < b.id
end

local function byAcceptOrder(a: Cluster, b: Cluster): boolean
	if a.rank ~= b.rank then
		return a.rank > b.rank
	end
	if a.priority ~= b.priority then
		return a.priority > b.priority
	end
	if a.time ~= b.time then
		return a.time < b.time
	end
	return a.firstId < b.firstId
end

local function clusterize(requests: { FlashRequest }, params: FlashParams): { Cluster }
	local sorted = table.clone(requests)
	table.sort(sorted, byTimeThenId)
	local clusters: { Cluster } = {}
	for _, request in sorted do
		-- requestsValid has checked every family's rank, so this is never the default
		local rank = params.rank[request.family] or -math.huge
		local current = clusters[#clusters]
		if current ~= nil and request.time - current.time <= params.clusterWindow then
			table.insert(current.members, request)
			current.rank = math.max(current.rank, rank)
			current.priority = math.max(current.priority, request.priority)
		else
			local cluster: Cluster = {
				time = request.time,
				rank = rank,
				priority = request.priority,
				firstId = request.id,
				members = { request },
			}
			table.insert(clusters, cluster)
		end
	end
	return clusters
end

-- the accepted starts in (s - window, s], the window ending at s
local function inWindow(starts: { number }, s: number, window: number): number
	return bisectRight(starts, s) - bisectRight(starts, s - window + RoomMath.FLASH_SLACK)
end

-- whether adding a start at t keeps every window ending at t or at a later accepted start that reaches back to t
-- within capacity
local function fits(starts: { number }, t: number, window: number, capacity: number): boolean
	if inWindow(starts, t, window) + 1 > capacity then
		return false
	end
	for k = bisectRight(starts, t) + 1, #starts do
		local s = starts[k]
		if s - window + RoomMath.FLASH_SLACK >= t then
			break
		end
		if inWindow(starts, s, window) + 1 > capacity then
			return false
		end
	end
	return true
end

local function accept(clusters: { Cluster }, params: FlashParams): { Cluster }
	local capacity = math.floor(params.maxRate * params.window)
	local order = table.clone(clusters)
	table.sort(order, byAcceptOrder)
	local starts: { number } = {}
	local chosen: { Cluster } = {}
	for _, cluster in order do
		if fits(starts, cluster.time, params.window, capacity) then
			table.insert(starts, bisectRight(starts, cluster.time) + 1, cluster.time)
			table.insert(chosen, cluster)
		end
	end
	return chosen
end

local function buildPlan(chosen: { Cluster }): FlashPlan
	local ids: { [string]: boolean } = {}
	local familyTimes: { [RoomFamily]: { number } } = {}
	local starts: { number } = {}
	for _, cluster in chosen do
		table.insert(starts, cluster.time)
		for _, member in cluster.members do
			ids[member.id] = true
			local times = familyTimes[member.family]
			if times == nil then
				times = {}
				familyTimes[member.family] = times
			end
			table.insert(times, member.time)
		end
	end
	table.sort(starts)
	for _, times in familyTimes do
		table.sort(times)
		table.freeze(times)
	end
	return table.freeze({
		acceptedIds = table.freeze(ids),
		familyTimes = table.freeze(familyTimes),
		starts = table.freeze(starts),
	})
end

function FlashGuard.compile(requests: { FlashRequest }, params: FlashParams, reduceMotion: boolean): Outcome<FlashPlan>
	if not (paramsValid(params) and requestsValid(requests, params)) then
		return invalid()
	end
	if reduceMotion then
		return { ok = true, value = buildPlan({}) }
	end
	return { ok = true, value = buildPlan(accept(clusterize(requests, params), params)) }
end

function FlashGuard.accepted(plan: FlashPlan, id: string): boolean
	return plan.acceptedIds[id] == true
end

function FlashGuard.acceptedIds(plan: FlashPlan): { [string]: boolean }
	return plan.acceptedIds
end

function FlashGuard.allowedAt(plan: FlashPlan, family: RoomFamily, time: number, tolerance: number): boolean
	local times = plan.familyTimes[family]
	if times == nil or not isFinite(time) then
		return false
	end
	local k = bisectRight(times, time + tolerance)
	return k >= 1 and times[k] >= time - tolerance
end

function FlashGuard.gate(plan: FlashPlan, family: RoomFamily, tolerance: number): FlashGate
	return function(time: number): boolean
		return FlashGuard.allowedAt(plan, family, time, tolerance)
	end
end

function FlashGuard.count(plan: FlashPlan, from: number, to: number): number
	return bisectRight(plan.starts, to) - bisectRight(plan.starts, from + RoomMath.FLASH_SLACK)
end

return table.freeze(FlashGuard)
