--!strict
-- Offline tests for the staff's player DJ controls (the pure module studio/sky/client/HallDj.luau): the ("Dj", value)
-- request's values, the "/dj" chat words, and the panel's refusal of skip, pause and pick while a zone is handed. The
-- words and states are the tests' own. Run from the repo root:
--     luau studio/sky/tests/halldj.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local HallDj = require("../client/HallDj")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: unknown, expected: unknown, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local V = HallDj.Value

test("the module and its tables are frozen; the two values differ", function()
	eq(table.isfrozen(HallDj), true, "HallDj frozen")
	eq(table.isfrozen(HallDj.Value), true, "Value frozen")
	eq(table.isfrozen(HallDj.Commands), true, "Commands frozen")
	eq(V.Remove ~= V.Bar, true, "Remove and Bar differ")
	eq(type(HallDj.Commands.dj), "string", "the /dj alias")
end)

test("only the displayed zone and its current tenure authorize the request", function()
	local tenures: { [string]: number } = { club = 3, stadium = 4 }
	local function current(zone: string): number?
		return tenures[zone]
	end
	for _, action in { V.Remove, V.Bar } do
		local packet = assert(HallDj.encode(action, "club", tenures.club))
		local target = assert(HallDj.read(packet, current))
		eq(target.zone, "club", "switching tabs cannot retarget a sent press")
		eq(target.tenure, tenures.club, "set")
		eq(target.bar, action == V.Bar, "penalty")
		for _, invalid in
			{
				action,
				"",
				packet .. " ",
				string.lower(packet),
				action .. " club 03",
				action .. " unknown 3",
				action .. " stadium 3",
				action .. " club -1",
				action .. " club 3.0",
				"Other club 3",
			}
		do
			eq(HallDj.read(invalid, current), nil, invalid)
		end
		tenures.club += 1
		eq(HallDj.read(packet, current), nil, "pair replaced")
		tenures.club -= 1
	end
	eq(HallDj.read(nil, current), nil, "absent")
	eq(HallDj.read(1, current), nil, "wrong type")
	eq(HallDj.encode(V.Remove, "club", nil), nil, "unset")
end)

test("the chat words: remove, or remove bar, in any case and spacing", function()
	eq(HallDj.chat("remove"), V.Remove, "remove")
	eq(HallDj.chat("  REMOVE  "), V.Remove, "upper case, spaced")
	eq(HallDj.chat("remove bar"), V.Bar, "remove bar")
	eq(HallDj.chat("Remove  Bar"), V.Bar, "mixed case, two spaces")
	eq(HallDj.chat(""), nil, "nothing")
	eq(HallDj.chat("bar"), nil, "bar alone")
	eq(HallDj.chat("remove ban"), nil, "another second word")
	eq(HallDj.chat("remove bar now"), nil, "a third word")
	eq(HallDj.chat("skip"), nil, "another verb")
end)

test("the panel refuses skip, pause and pick only while the zone is handed", function()
	eq(HallDj.refuses(true), true, "handed")
	eq(HallDj.refuses(false), false, "the house's")
	eq(HallDj.refuses(nil), false, "before SoundSync")
	eq(HallDj.refuses("true"), false, "not a boolean")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
