--!strict
-- The flash limit on each emitter (brief 55 items 6 and 7): every laser emitter and every lamp flashes at most `rate`
-- times a second on its own; no emitter's flashes take another's turn, and there is no room-wide count. Under reduced
-- motion nothing flashes. The guard only drops flashes: it never adds a flash or moves one. It counts timing only
-- (archive docs/11 "Aggregate flash scheduling"): it is not a screen-space flash evaluator and makes no
-- accessibility-compliance claim (archive docs/16): luminance, red flash, area and moving beams are outside it.
--
-- The limiter: an emitter's flash at t is accepted when it is the emitter's first, when it stands at the same time as
-- the emitter's last accepted flash (the same flash, asked twice), when t is earlier than that last one (a seek back:
-- the emitter starts again from t), or when t is at least 1 / rate after it. An accepted flash becomes the emitter's
-- last. A non-finite t or a rate that isn't finite and positive accepts nothing.
--
-- The track's plan (compiled once per track over every family's onsets, so a seek or a join gets the same answer, I05
-- and I06): requests are taken in (time, id) order, and a request is accepted when every one of its emitters accepts
-- it. A request's emitters are its emitters field, each keyed by its family (emitterKey); a request with none is one
-- flash of its family's shared schedule (the heads, the lasers' engine and the architecture's fields while their onsets
-- name no emitter), keyed by the family alone: each of that family's fixtures flashes on a subset of the schedule, so
-- it stays within the rate too, though a chase that moves across fixtures faster than the rate loses flashes no single
-- fixture would. No Kit and no venue names: the rate arrives in params.
--
-- API:
--   emitters() -> EmitterState: a new limiter state, one per venue (or per compile); it holds each emitter's last
--     accepted flash time;
--   emitter(state, key: string, t: number, rate: number) -> boolean: whether the emitter named key may flash at song
--     time t (the limiter above), recording the flash when it accepts it. It allocates only on an emitter's first
--     flash;
--   emitterKey(family: RoomFamily, emitterId: string?) -> string: the limiter key compile gives a request's emitter
--     (the family alone when emitterId is nil);
--   compile(requests: { FlashRequest }, params: FlashParams, reduceMotion: boolean) -> Outcome<FlashPlan>: the
--     track's plan, frozen. It fails with Reason.InvalidInput for a non-finite time or priority, an empty or duplicate
--     id, an empty emitter id, or a maxRate that isn't finite and positive. Under reduceMotion the input is still
--     checked and nothing is accepted. It is planning-time and allocates;
--   accepted(plan, id: string) -> boolean: the request was accepted;
--   acceptedIds(plan) -> { [string]: boolean }: the accepted ids (the plan's frozen set);
--   allowedAt(plan, family: RoomFamily, time: number, tolerance: number) -> boolean: an accepted onset of that
--     family lies in [time - tolerance, time + tolerance]; false for a non-finite time. A binary search: it allocates
--     nothing, so it is safe per frame;
--   gate(plan, family: RoomFamily, tolerance: number) -> RoomTypes.FlashGate: allowedAt for one family and
--     tolerance, a closure built once per family for the family's evaluate gate argument; it allocates nothing per
--     call;
--   emitterTimes(plan) -> { [string]: { number } }: each emitter key's accepted flash times ascending, for tests and
--     diagnostics.
-- Pure: no Roblox API, no Kit, no module state (the limiter's state is the caller's EmitterState). ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.FlashGuard. Mirror of studio/club/client/Show/FlashGuard.luau.
local BeatMap = require("./BeatMap")
local RoomTypes = require("./RoomTypes")
local ShowNames = require("./ShowNames")
local ShowTypes = require("./ShowTypes")

type FlashRequest = RoomTypes.FlashRequest
type FlashParams = RoomTypes.FlashParams
type FlashPlan = RoomTypes.FlashPlan
type RoomFamily = RoomTypes.RoomFamily
type FlashGate = RoomTypes.FlashGate
type Outcome<T> = ShowTypes.Outcome<T>

-- each emitter's last accepted flash time, by limiter key
export type EmitterState = { [string]: number }

local FlashGuard = {}

-- an emitter's limiter key: its family, then its id
local EMITTER_KEY = "%s/%s"

local isFinite = BeatMap.isFinite
local bisectRight = BeatMap.bisectRight

local function invalid(): Outcome<FlashPlan>
	return { ok = false, reason = ShowNames.Reason.InvalidInput }
end

local function rateValid(rate: number): boolean
	return isFinite(rate) and rate > 0
end

-- whether the emitter's last accepted flash (nil: none) lets a flash at t through at rate
local function ready(last: number?, t: number, rate: number): boolean
	return last == nil or t <= last or t - last >= 1 / rate
end

function FlashGuard.emitters(): EmitterState
	return {}
end

function FlashGuard.emitter(state: EmitterState, key: string, t: number, rate: number): boolean
	if not (isFinite(t) and rateValid(rate)) or not ready(state[key], t, rate) then
		return false
	end
	state[key] = t
	return true
end

function FlashGuard.emitterKey(family: RoomFamily, emitterId: string?): string
	if emitterId == nil then
		return family
	end
	return string.format(EMITTER_KEY, family, emitterId)
end

local function requestsValid(requests: { FlashRequest }): boolean
	local seen: { [string]: boolean } = {}
	for _, request in requests do
		if #request.id == 0 or seen[request.id] ~= nil then
			return false
		end
		if not (isFinite(request.time) and isFinite(request.priority)) then
			return false
		end
		local ids = request.emitters
		if ids ~= nil then
			for _, id in ids do
				if #id == 0 then
					return false
				end
			end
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

-- a request's limiter keys: one per emitter, or its family alone when it names none
local function keysOf(request: FlashRequest): { string }
	local ids = request.emitters
	if ids == nil or #ids == 0 then
		return { FlashGuard.emitterKey(request.family, nil) }
	end
	local keys = table.create(#ids)
	for i, id in ids do
		keys[i] = FlashGuard.emitterKey(request.family, id)
	end
	return keys
end

-- the requests every emitter of which accepts, in (time, id) order, with each accepted emitter key's times
local function accept(requests: { FlashRequest }, rate: number): ({ FlashRequest }, { [string]: { number } })
	local sorted = table.clone(requests)
	table.sort(sorted, byTimeThenId)
	local state = FlashGuard.emitters()
	local chosen: { FlashRequest } = {}
	local times: { [string]: { number } } = {}
	for _, request in sorted do
		local keys = keysOf(request)
		local fits = true
		for _, key in keys do
			fits = fits and ready(state[key], request.time, rate)
		end
		if fits then
			table.insert(chosen, request)
			for _, key in keys do
				FlashGuard.emitter(state, key, request.time, rate)
				local list = times[key]
				if list == nil then
					list = {}
					times[key] = list
				end
				if list[#list] ~= request.time then
					table.insert(list, request.time)
				end
			end
		end
	end
	return chosen, times
end

local function buildPlan(chosen: { FlashRequest }, emitterTimes: { [string]: { number } }): FlashPlan
	local ids: { [string]: boolean } = {}
	local familyTimes: { [RoomFamily]: { number } } = {}
	for _, request in chosen do
		ids[request.id] = true
		local times = familyTimes[request.family]
		if times == nil then
			times = {}
			familyTimes[request.family] = times
		end
		table.insert(times, request.time)
	end
	for _, times in familyTimes do
		table.freeze(times)
	end
	for _, times in emitterTimes do
		table.freeze(times)
	end
	return table.freeze({
		acceptedIds = table.freeze(ids),
		familyTimes = table.freeze(familyTimes),
		emitterTimes = table.freeze(emitterTimes),
	})
end

function FlashGuard.compile(requests: { FlashRequest }, params: FlashParams, reduceMotion: boolean): Outcome<FlashPlan>
	if not (rateValid(params.maxRate) and requestsValid(requests)) then
		return invalid()
	end
	if reduceMotion then
		return { ok = true, value = buildPlan({}, {}) }
	end
	local chosen, times = accept(requests, params.maxRate)
	return { ok = true, value = buildPlan(chosen, times) }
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

function FlashGuard.emitterTimes(plan: FlashPlan): { [string]: { number } }
	return plan.emitterTimes
end

return table.freeze(FlashGuard)
