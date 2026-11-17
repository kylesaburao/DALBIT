-- Offline test of the order row's published shape (studio/services/ReplicatedStorage/DalbitFood/OrderRowRules.luau):
-- encode then decode returns the same entries, a bad entry is dropped with a reason, and a broken string is refused.
-- Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/order_row.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local Rules = require("../OrderRowRules")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function same(a: any, b: any, what: string)
	if a ~= b then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

local P, F = Rules.PHASE, Rules.FIELD
local entries: { Rules.Entry } = {
	{ id = "12:Soju", item = "Soju", count = 2, phase = P.Cooking, start = 1234.567, length = 41.25, done = false },
	{ id = '13:Odd"\\Item', item = 'Odd"\\Item', count = 1, phase = P.Landed, start = 0.1, length = 0, done = true },
	{ id = "14:PorkSet", item = "PorkSet", count = 3, phase = P.Waiting, start = -1, length = 1e-3, done = false },
}

test("encode then decode round-trips every field", function()
	local back, why = Rules.decode(Rules.encode(entries))
	assert(back ~= nil, tostring(why))
	same(#back, #entries, "count")
	for i, e in entries do
		for _, field in F do
			same((back[i] :: any)[field], (e :: any)[field], "entry " .. i .. " " .. field)
		end
	end
end)

test("an empty row round-trips", function()
	local back = Rules.decode(Rules.encode({}))
	assert(back ~= nil, "decode failed")
	same(#back, 0, "count")
end)

test("a bad entry is dropped and the reason says so", function()
	local raw = Rules.encode(entries):gsub('"Cooking"', '"Boiling"')
	local back, why = Rules.decode(raw)
	assert(back ~= nil, "decode failed")
	same(#back, #entries - 1, "count")
	assert(why ~= nil, "no reason")
end)

test("a broken string is refused", function()
	local back = Rules.decode("{nope")
	same(back, nil, "result")
	same((Rules.decode("[{" :: string)), nil, "truncated")
end)

test("the stubs say not yet", function()
	local ok, err = pcall(Rules.fillHalves, 0.5)
	same(ok, false, "ok")
	assert(tostring(err):find("not yet") ~= nil, "message")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
