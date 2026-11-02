--!strict
-- Offline tests for the Footsteps client's records (the pure module studio/sound/client/FootstepRoster.luau): a model
-- touched every round keeps its one record, a model no longer touched is dropped at the next sweep (nothing keeps it
-- alive), a record set this round survives the sweep, and a dropped key starts again with no record. Run from the repo
-- root:
--     luau studio/sound/tests/footsteproster.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The keys stand in for
-- character models (any table).
local FootstepRoster = require("../client/FootstepRoster")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): any
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

type Model = { name: string }
type Record = { model: Model }

local function count(r: FootstepRoster.Roster<Model, Record>): number
	local n = 0
	for _ in r.records do
		n += 1
	end
	return n
end

test("a model touched each round keeps its one record", function()
	local r = FootstepRoster.new() :: FootstepRoster.Roster<Model, Record>
	local m = { name = "a" }
	eq(FootstepRoster.touch(r, m), nil, "no record at first")
	local rec = { model = m }
	FootstepRoster.set(r, m, rec)
	eq(FootstepRoster.sweep(r), 0, "nothing dropped in the round it was set")
	for round = 1, 3 do
		eq(FootstepRoster.touch(r, m), rec, "the same record, round " .. round)
		eq(FootstepRoster.sweep(r), 0, "nothing dropped, round " .. round)
	end
end)

test("a model no longer touched is dropped at the next sweep, though its record holds it", function()
	local r = FootstepRoster.new() :: FootstepRoster.Roster<Model, Record>
	local gone, kept = { name = "gone" }, { name = "kept" }
	FootstepRoster.set(r, gone, { model = gone })
	FootstepRoster.set(r, kept, { model = kept })
	FootstepRoster.sweep(r)
	FootstepRoster.touch(r, kept)
	eq(FootstepRoster.sweep(r), 1, "one dropped")
	eq(r.records[gone], nil, "the untouched model's record is gone")
	eq(count(r), 1, "one record left")
	eq(FootstepRoster.touch(r, gone), nil, "a dropped model starts again with no record")
end)

test("a round that touches nothing drops every record", function()
	local r = FootstepRoster.new() :: FootstepRoster.Roster<Model, Record>
	for i = 1, 5 do
		local m = { name = tostring(i) }
		FootstepRoster.set(r, m, { model = m })
	end
	FootstepRoster.sweep(r)
	eq(FootstepRoster.sweep(r), 5, "all five dropped")
	eq(count(r), 0, "none left")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("footstep roster tests failed")
end
