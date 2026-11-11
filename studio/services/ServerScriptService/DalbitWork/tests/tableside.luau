--!strict
-- Offline tests for TABLESIDE GRILL's seam on a staff player's visit (TablesideHooks) and its pure rules (TablesideRules). Run
-- from the repo root:
--     luau studio/services/ServerScriptService/DalbitWork/tests/tableside.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. TablesidePress needs the
-- Roblox runtime (instance requires), so the wiring that calls these is checked in Studio; what it decides is here.
local TablesideHooks = require("../TablesideHooks")
local TablesideRules = require("../TablesideRules")
local Service = require("../../../../npc/Service")
local TableJobs = require("../../../../npc/TableJobs")
local Spots = require("../../../ReplicatedStorage/DalbitFood/Spots")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local player = {} :: any
local KEY, KIND = "T1", "K"

test("unbound: nothing is offered and every answer is false", function()
	-- catches a default that offers a visit or reports a shift with no binder (a player must behave as without the grills)
	eq(TablesideHooks.offerable(player, KEY), false)
	eq(TablesideHooks.start(player, KEY), false)
	eq(TablesideHooks.turn(player, KEY), false)
	eq(TablesideHooks.take(player, KEY), false)
	eq(TablesideHooks.can(KEY).turn, false)
	eq(TablesideHooks.can(KEY).take, false)
	local done, paid = TablesideHooks.finished(player, KEY)
	eq(done or paid, false)
	TablesideHooks.stopped(player, KEY)
	eq(TablesideHooks.onShift(player), false)
	eq(TablesideHooks.grillStaff(), false)
end)

test("bound: each call reaches its handler with the player and key; a missing handler keeps its default", function()
	-- catches a forward that drops an argument or errors when a handler is left out
	local seen: { string } = {}
	local unbind = TablesideHooks.bind({
		start = function(p, key)
			table.insert(seen, "start:" .. key)
			return p == player
		end,
		can = function(key)
			return { turn = key == KEY, take = false }
		end,
		finished = function(_, key)
			return key == KEY, false
		end,
		stopped = function(_, key)
			table.insert(seen, "stopped:" .. key)
		end,
	})
	eq(TablesideHooks.start(player, KEY), true)
	eq(TablesideHooks.can(KEY).turn, true)
	local done, paid = TablesideHooks.finished(player, KEY)
	eq(done, true)
	eq(paid, false)
	TablesideHooks.stopped(player, KEY)
	eq(table.concat(seen, ","), "start:T1,stopped:T1")
	eq(TablesideHooks.turn(player, KEY), false, "no turn handler")
	unbind()
	eq(TablesideHooks.start(player, KEY), false, "unbound again")
end)

test("pressedDone: the done handler hears the press before finished is asked; nothing when unbound", function()
	-- catches a forward that drops the press or an order where finished comes first (the order TablesidePress calls them in)
	local seen: { string } = {}
	TablesideHooks.pressedDone(player, KEY)
	local unbind = TablesideHooks.bind({
		done = function(p, key)
			table.insert(seen, if p == player then "done:" .. key else "wrong player")
		end,
		finished = function(_, key)
			table.insert(seen, "finished:" .. key)
			return true, true
		end,
	})
	TablesideHooks.pressedDone(player, KEY)
	TablesideHooks.finished(player, KEY)
	eq(table.concat(seen, ","), "done:T1,finished:T1")
	unbind()
end)

test("a stale unbind leaves a newer bind alone", function()
	-- catches an unbind that clears a handler set bound after it
	local unbindOld = TablesideHooks.bind({
		offerable = function()
			return false
		end,
	})
	local unbindNew = TablesideHooks.bind({
		offerable = function()
			return true
		end,
	})
	unbindOld()
	eq(TablesideHooks.offerable(player, KEY), true)
	unbindNew()
	eq(TablesideHooks.offerable(player, KEY), false)
end)

test("attachOnShift: asked through the attached function; a stale detach leaves a newer attach alone", function()
	-- catches onShift answering after its detach, or a stale detach removing the newer function
	local detachOld = TablesideHooks.attachOnShift(function()
		return false
	end)
	local detachNew = TablesideHooks.attachOnShift(function(p)
		return p == player
	end)
	detachOld()
	eq(TablesideHooks.onShift(player), true)
	detachNew()
	eq(TablesideHooks.onShift(player), false)
end)

test("attachGrillStaff: asked through the attached function; a stale detach leaves a newer attach alone", function()
	-- catches grillStaff answering after its detach, or a stale detach removing the newer function
	local detachOld = TablesideHooks.attachGrillStaff(function()
		return false
	end)
	local detachNew = TablesideHooks.attachGrillStaff(function()
		return true
	end)
	detachOld()
	eq(TablesideHooks.grillStaff(), true)
	detachNew()
	eq(TablesideHooks.grillStaff(), false)
end)

test(
	"a GrillFor the food side posts is found at its table by the Grill spot's party (Work.server's tableParty)",
	function()
		-- catches a party built without the spot: the posted job's party names Spots.KIND.Grill and a Service job carries no
		-- key, so a spotless party matches nothing and the visit's take finds no job after start
		local q = Service.new()
		local grill = Spots.KIND.Grill
		local job = TableJobs.post(q, {
			kind = Service.KIND.GrillFor,
			key = KEY,
			spot = grill,
			zone = "Z",
			now = 0,
			onDone = function() end,
		})
		assert(job ~= nil, "posted")
		eq(
			TablesideRules.isAt(job, KEY, TableJobs.party(Service.KIND.GrillFor, KEY, grill)),
			true,
			"the Grill spot's party"
		)
		eq(TablesideRules.isAt(job, KEY, TableJobs.party(Service.KIND.GrillFor, KEY)), false, "a spotless party")
		local jobs: { TablesideRules.Job } = { job }
		local open = TablesideRules.openKeys(jobs, { KEY }, Service.KIND.GrillFor, function(key: string): string
			return TableJobs.party(Service.KIND.GrillFor, key, grill)
		end)
		eq(open[KEY], true, "open at its table")
	end
)

test("settle: keep until done; done and counted pays; done and not counted is unpaid", function()
	-- catches an unpaid end paying JOB 5, a paid end skipping the pay, or a visit closing before it is done
	local O = TablesideRules.Outcome
	eq(TablesideRules.settle(false, false), O.Keep)
	eq(TablesideRules.settle(false, true), O.Keep, "paid means nothing before done")
	eq(TablesideRules.settle(true, true), O.Paid)
	eq(TablesideRules.settle(true, false), O.Unpaid)
end)

test(
	"isAt, keyOf and openKeys: a job is a table's by its key or its party; only open jobs of the kind count",
	function()
		-- catches a taken, waiting or other-kind job counted as a request, or a party that does not resolve to its table
		local function partyOf(key: string): string
			return "Job:" .. key
		end
		local keys = { "T1", "T2", "T3" }
		eq(TablesideRules.isAt({ kind = KIND, party = "Job:T2" }, "T2", partyOf("T2")), true)
		eq(TablesideRules.isAt({ kind = KIND, party = "Job:T2" }, "T1", partyOf("T1")), false)
		eq(TablesideRules.isAt({ kind = KIND, key = "T1" }, "T1", partyOf("T1")), true, "its own key")
		eq(TablesideRules.keyOf({ kind = KIND, party = "Job:T3" }, keys, partyOf), "T3")
		eq(TablesideRules.keyOf({ kind = KIND, party = "Job:T9" }, keys, partyOf), nil)
		local open = TablesideRules.openKeys({
			{ kind = KIND, party = "Job:T1" },
			{ kind = KIND, party = "Job:T2", staff = player },
			{ kind = KIND, party = "Job:T3", waiting = true },
			{ kind = "Other", party = "Job:T3" },
		}, keys, KIND, partyOf)
		eq(open.T1, true)
		eq(open.T2, nil, "taken")
		eq(open.T3, nil, "waiting or another kind")
	end
)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tableside tests failed: " .. table.concat(failed, ", "))
end
