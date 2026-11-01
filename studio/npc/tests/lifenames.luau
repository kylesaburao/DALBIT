-- Offline tests for the house life's names (LifeNames, 6b3-L): the party states and events are Machine's own, the job
-- kinds Life names are Service's, and every name is a string keyed by itself where it is one of a set. Run from the
-- repo root:
--     luau studio/npc/tests/lifenames.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local LifeNames = require("../LifeNames")
local Machine = require("../Machine")
local Service = require("../Service")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function count(t): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

test("State and Event: Machine's states and events, each keyed by itself, none else", function()
	eq(count(LifeNames.State), #Machine.STATES, "states")
	for _, s in Machine.STATES do
		eq(LifeNames.State[s], s, "state " .. s)
	end
	eq(count(LifeNames.Event), #Machine.EVENTS, "events")
	for _, e in Machine.EVENTS do
		eq(LifeNames.Event[e], e, "event " .. e)
	end
end)

test("Job: every job kind Life names is one Service knows (its KINDS, or a ticket's Carry)", function()
	for k, v in LifeNames.Job do
		eq(k, v, "job " .. k)
		eq(Service.KINDS[v] == true or Service.TICKET_KINDS[v] == true, true, "Service knows job " .. v)
	end
end)

test("the keyed sets: each name is its own key, and the tables are frozen", function()
	for _, group in { "Want", "What", "Goal", "StaffEvent", "Server", "Role", "Side", "Set", "Rejoin", "Unblock", "Anim",
		"Attr", "Inst", "Module", "Class", "Post" } do
		local t = LifeNames[group]
		eq(type(t), "table", group)
		eq(table.isfrozen(t), true, group .. " frozen")
		for k, v in t do
			eq(k, v, group .. "." .. tostring(k))
		end
	end
	eq(table.isfrozen(LifeNames), true, "LifeNames frozen")
end)

test("the named values: key prefixes end in the separator, the rest are strings", function()
	local K = LifeNames.Key
	for _, prefix in { K.Lobby, K.Bill, K.Visit } do
		eq(string.sub(prefix, -#K.Sep), K.Sep, prefix)
	end
	for _, group in { "Why", "Group", "Stat", "Stage" } do
		for k, v in LifeNames[group] do
			eq(type(v), "string", group .. "." .. k)
		end
	end
	eq(type(LifeNames.GuestName), "string", "GuestName")
	eq(type(LifeNames.GuestSep), "string", "GuestSep")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " failed: " .. table.concat(failed, "; "))
end
