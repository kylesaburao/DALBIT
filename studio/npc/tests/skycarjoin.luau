--!strict
-- Offline tests for SkyCarJoin (every house NPC body in the sky cars' Characters group; brief 69 item 73). Run from the
-- repo root:
--     luau studio/npc/tests/skycarjoin.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. A fake join records
-- its calls and a fake connection its disconnects; the body's end is a callback the test fires.
local SkyCarJoin = require("../SkyCarJoin")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- a fake sky car: join records each model and gives a connection that counts its disconnects
local function fakeSkyCar()
	local joined: { any } = {}
	local drops = { count = 0 }
	local function join(model: any): SkyCarJoin.Connection
		table.insert(joined, model)
		local conn: SkyCarJoin.Connection = {
			Disconnect = function()
				drops.count += 1
			end,
		}
		return conn
	end
	return join, joined, drops
end

test("each body joins once at its birth and its connection drops once when it ends", function()
	local join, joined, drops = fakeSkyCar()
	local joiner = SkyCarJoin.new(function()
		return join
	end, function(text)
		error(text)
	end)
	local a, b = { name = "a" }, { name = "b" }
	local endA: (() -> ())? = nil
	joiner.attach(a, function(cb)
		endA = cb
	end)
	joiner.attach(b, function() end)
	eq(#joined, 2, "one join per body")
	eq(joined[1], a, "the first body")
	eq(joined[2], b, "the second body")
	eq(drops.count, 0, "nothing dropped while the bodies live")
	assert(endA ~= nil, "route found")
	endA()
	eq(drops.count, 1, "the ended body's connection is dropped, not the other's")
end)

test("no sky car: bodies still spawn, one warning, and they join once it appears", function()
	local join, joined = fakeSkyCar()
	local present = false
	local said: { string } = {}
	local joiner = SkyCarJoin.new(function()
		return if present then join else nil
	end, function(text)
		table.insert(said, text)
	end)
	local ended = 0
	for _ = 1, 3 do
		joiner.attach({}, function()
			ended += 1
		end)
	end
	eq(#said, 1, "one warning for three bodies")
	eq(#joined, 0, "nothing joined")
	eq(ended, 0, "no end callback registered for a body never joined")
	present = true
	joiner.attach({}, function() end)
	eq(#joined, 1, "the next body joins once the sky car is there")
	eq(#said, 1, "no further warning")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
