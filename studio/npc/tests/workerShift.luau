--!strict
-- luau studio/npc/tests/workerShift.luau
-- Suspend the same return used by LifeClock after parenting, before the body finishes entering.
local Shift = require("../WorkerShift")
local StaffBus = require("../StaffBus")
local Staff = require("../Staff")
local Service = require("../Service")

local zones = { Dining = true }
local carry = Service.KIND.Carry
local cfg = { ActTime = { [carry] = 1 }, JobRoles = { [carry] = { Server = true } } }

local function fixture()
	local s: Shift.House = { alive = true, house = { Parent = {} }, parked = {} }
	local r: { [string]: any } = { name = "A", retired = true, npc = { model = { Parent = s.parked } }, want = {} }
	r.m = Staff.newServer(r, zones, 0)
	local calls = { entered = 0, failed = 0, prepared = 0, refreshed = 0, reposted = 0 }
	local ops: Shift.Ops = {
		enter = function(worker)
			calls.entered += 1
			worker.npc.model.Parent = s.house
			coroutine.yield()
		end,
		prepare = function(worker)
			assert(not Shift.ready(s, worker), "published during setup")
			calls.prepared += 1
			if worker.m ~= nil then
				worker.m = Staff.newServer(worker, zones, 0)
			end
		end,
		failed = function(worker, _reason)
			calls.failed += 1
			worker.npc.model.Parent = nil
		end,
		refresh = function()
			calls.refreshed += 1
		end,
		repost = function(worker, want)
			assert(Shift.ready(s, worker) and worker.want == want, "post was not ready")
			calls.reposted += 1
		end,
	}
	return s, r, ops, calls
end

local function resume(thread: thread)
	local ok, why = coroutine.resume(thread)
	assert(ok, tostring(why))
end

local function delivery(second: boolean)
	local s, r, ops, calls = fixture()
	local q, book = Service.new(), StaffBus.new()
	local deliveries = 0
	local job = Service.post(q, carry, 1, "Dining", 0, {
		ticket = 1,
		onDone = function()
			deliveries += 1
		end,
	})
	local want = {}
	local t = coroutine.create(function()
		Shift.restore(s, r, want, ops)
	end)
	resume(t)
	assert(
		coroutine.status(t) == "suspended" and r.want == nil and r.npc.model.Parent == s.house,
		"did not suspend during entry"
	)
	local function pass(now: number)
		if Shift.ready(s, r) then
			Staff.update(r.m, q, now, cfg)
		end
	end
	local function take()
		return StaffBus.take(book, 1, if Shift.ready(s, r) then { r } else {}, { A = true })
	end
	pass(1)
	assert(job.staff == nil and take() == nil, "returning worker was offered")
	local other = Staff.newServer({}, zones, 0)
	if second then
		Staff.update(other, q, 1, cfg)
	end
	resume(t)
	assert(
		calls.prepared == 1 and calls.refreshed == 1 and r.want == want and Shift.ready(s, r),
		"return did not publish exactly once"
	)
	pass(1)
	local m = if second then other else r.m
	assert(m.job == job and job.staff == m.id and (not second or r.m.job == nil), "unexpected claimant")
	assert(Staff.handle(m, Staff.EVENT.Arrived, 2, q, cfg), "pickup")
	assert(#m.carry == 1 and m.carry[1] == job, "expected one tray")
	assert(Staff.handle(m, Staff.EVENT.Arrived, 3, q, cfg), "table")
	Staff.update(m, q, 3 + cfg.ActTime[carry], cfg)
	pass(4 + cfg.ActTime[carry])
	assert(
		deliveries == 1 and #q.jobs == 0 and m.job == nil and #m.carry == 0,
		"expected one delivery and no active job"
	)
	assert(take() == r, "ready worker could not be taken again")
end

delivery(false)
delivery(true)

do
	local s, r, ops, calls = fixture()
	r.npc.model.Parent = s.house
	local old = r.want
	local wait = coroutine.create(function()
		assert(not Shift.arrived(s, r, old, coroutine.yield), "late park after another takeover")
	end)
	resume(wait)
	Shift.restore(s, r, {}, ops)
	assert(calls.entered == 0 and Shift.ready(s, r), "returned before parking")
	r.retired, r.want, old.done = true, {}, true
	resume(wait)
end

do
	local s, r, ops, calls = fixture()
	r.m = nil
	local want = { done = false }
	local host = {}
	local wait = coroutine.create(function()
		if Shift.arrived(s, r, want, coroutine.yield) then
			host = r.npc
		end
	end)
	local t = coroutine.create(function()
		Shift.restore(s, r, want, ops)
	end)
	resume(t)
	resume(t)
	assert(calls.reposted == 1, "host did not repost once")
	resume(wait)
	local replacement = { model = { Parent = s.house } }
	r.npc, want.done = replacement, true
	local currentHost = host
	resume(wait)
	assert(host == currentHost, "old repost changed the host")
	assert(Shift.arrived(s, r, want, coroutine.yield), "live host cannot finish its own walk")
end

local function interrupted(change: (Shift.House, { [string]: any }) -> (), failure: boolean, posted: boolean)
	local s, r, ops, calls = fixture()
	if posted then
		r.m = nil
	end
	local m = r.m
	local t = coroutine.create(function()
		Shift.restore(s, r, {}, ops)
	end)
	resume(t)
	change(s, r)
	resume(t)
	assert(calls.prepared == 0 and calls.reposted == 0 and r.m == m, "interrupted entry published a worker")
	assert(
		calls.failed == (if failure then 1 else 0) and not Shift.ready(s, r),
		"invalid body was scheduled or disposed incorrectly"
	)
	assert(r.retired == (posted or not failure), "only failed queue posts release the recovery thread")
end

local function remove(_s: Shift.House, r: { [string]: any })
	r.npc.model.Parent = nil
end
interrupted(remove, true, false)
interrupted(remove, true, true)
interrupted(function(s)
	s.alive = false
end, false, false)
interrupted(function(_, r)
	r.dead = true
end, false, false)
interrupted(function(s, r)
	r.npc = { model = { Parent = s.house } }
end, false, false)
interrupted(function(_, r)
	r.restoring = {}
end, false, false)
interrupted(function(s)
	s.house = { Parent = {} }
end, false, false)

do
	local s, r, ops, calls = fixture()
	ops.enter = function(worker)
		worker.npc.model.Parent = s.house
		error("entry failed")
	end
	Shift.restore(s, r, {}, ops)
	assert(
		calls.failed == 1 and calls.refreshed == 1 and r.retired == false and not Shift.ready(s, r),
		"thrown entry did not release recovery"
	)
end

print("PASS workerShift")
