--!strict
-- Offline tests for the show core's keyed variation (studio/club/client/Show/KeyedRandom.luau): every golden row of
-- fixtures/hash.luau (the archive's hash vectors and the mixed str/int rows), matched exactly, plus fromInt's
-- canonical decimal text and the per-field extend path. Run from the repo root:
--     luau studio/club/tests/show/hash.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local KeyedRandom = require("../../client/Show/KeyedRandom")
local fixtures = require("./fixtures/hash")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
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

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function raises(fn: () -> (), what: string)
	local ok = pcall(fn)
	if ok then
		error(what .. ": expected an error", 2)
	end
end

local function label(fields: { string }): string
	return "{" .. table.concat(fields, ",") .. "}"
end

test("every golden vector matches exactly", function()
	for _, row in fixtures.vectors do
		eq(KeyedRandom.hash(row.fields), row.u32, "hash " .. label(row.fields))
		eq(KeyedRandom.unit(row.fields), row.unit, "unit " .. label(row.fields))
	end
end)

test("every mixed row matches exactly, int parts through fromInt", function()
	for _, row in fixtures.mixed do
		local fields: { string } = {}
		for i, field in row.fields do
			if row.intField[i] then
				local n = tonumber(field)
				if n == nil then
					error("fixture int field is not a number: " .. field)
				end
				fields[i] = KeyedRandom.fromInt(n)
			else
				fields[i] = field
			end
		end
		eq(KeyedRandom.hash(fields), row.u32, "hash " .. label(row.fields))
		eq(KeyedRandom.unit(fields), row.unit, "unit " .. label(row.fields))
	end
end)

test("extend folds one field at a time", function()
	for _, row in fixtures.vectors do
		local h = KeyedRandom.EMPTY
		for _, field in row.fields do
			h = KeyedRandom.extend(h, field)
		end
		eq(h, row.u32, "extend " .. label(row.fields))
		eq(KeyedRandom.toUnit(h), row.unit, "toUnit " .. label(row.fields))
	end
end)

test("fromInt is Python's str(int)", function()
	eq(KeyedRandom.fromInt(0), "0", "zero")
	eq(KeyedRandom.fromInt(-0), "0", "negative zero")
	eq(KeyedRandom.fromInt(math.floor(-0 / 2)), "0", "floored negative zero")
	eq(KeyedRandom.fromInt(-7), "-7", "negative")
	eq(KeyedRandom.fromInt(4294967295), "4294967295", "u32 max")
	eq(KeyedRandom.fromInt(10 ^ 15), "1000000000000000", "10^15")
	eq(KeyedRandom.fromInt(2 ^ 53), "9007199254740992", "2^53")
end)

test("fromInt refuses a non-integer", function()
	raises(function()
		KeyedRandom.fromInt(1.5)
	end, "fraction")
	raises(function()
		KeyedRandom.fromInt(0 / 0)
	end, "NaN")
	raises(function()
		KeyedRandom.fromInt(math.huge)
	end, "infinity")
end)

test("the module is frozen", function()
	eq(table.isfrozen(KeyedRandom), true, "frozen")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " keyed random test(s) failed: " .. table.concat(failed, "; "))
end
