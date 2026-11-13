--!strict
-- Offline tests for DryZone (studio/sky/client/DryZone.luau), the roof's polygons under the name the club's beam limit
-- reads: each of its fields is BowlRoof's own, so the club and the bowl read one rule (BowlRoof's own tests are
-- studio/sky/tests/bowlroof.luau). Run from the repo root:
--     luau studio/sky/tests/dryzone.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local BowlRoof = require("../client/BowlRoof")
local DryZone = require("../client/DryZone")

local passed = 0
local failed: { string } = {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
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

local function truthy(v: boolean, what: string)
	if not v then
		error(what, 2)
	end
end

test("every field is BowlRoof's own, and there are no others", function()
	local fields = { "Keys", "DentTolerance", "fromPlan", "toPlan", "inside" }
	local count = 0
	for key, value in DryZone :: any do
		count += 1
		truthy(table.find(fields, key) ~= nil, `DryZone.{key} is one of BowlRoof's fields`)
		truthy(value == (BowlRoof :: any)[key], `DryZone.{key} is BowlRoof.{key}`)
	end
	truthy(count == #fields, `{#fields} fields, got {count}`)
	truthy(table.isfrozen(DryZone), "frozen")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " test(s) failed: " .. table.concat(failed, ", "))
end
