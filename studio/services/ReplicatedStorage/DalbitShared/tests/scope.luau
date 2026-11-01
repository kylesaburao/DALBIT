--!strict
-- Offline tests for the shared cleanup helper Scope (ReplicatedStorage.DalbitShared.Scope). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitShared/tests/scope.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Scope = require("../Scope")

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
local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

test("everything released once, newest first", function()
	local order = {}
	local s = Scope.new()
	local conn = s:add({
		Disconnect = function(_self)
			table.insert(order, "conn")
		end,
	})
	s:add({
		Destroy = function(_self)
			table.insert(order, "inst")
		end,
	})
	s:add(function()
		table.insert(order, "fn")
	end)
	eq(conn ~= nil, true, "add hands the item back")
	eq(s:size(), 3, "three held")
	s:clean()
	eq(table.concat(order, ","), "fn,inst,conn", "newest first")
	s:clean()
	eq(#order, 3, "only once")
	eq(s:size(), 0, "empty after")
end)

test("the scope stays usable after a clean", function()
	local runs = 0
	local s = Scope.new()
	s:add(function()
		runs += 1
	end)
	s:clean()
	s:add(function()
		runs += 10
	end)
	eq(s:size(), 1, "held again")
	s:clean()
	eq(runs, 11, "each item ran once")
end)

test("an item with both Disconnect and Destroy is disconnected", function()
	local said = {}
	local s = Scope.new()
	s:add({
		Disconnect = function(_self)
			table.insert(said, "disconnect")
		end,
		Destroy = function(_self)
			table.insert(said, "destroy")
		end,
	})
	s:clean()
	eq(table.concat(said, ","), "disconnect", "Disconnect first")
end)

test("scopes are independent", function()
	local a, b = Scope.new(), Scope.new()
	local ran = false
	b:add(function()
		ran = true
	end)
	a:clean()
	eq(ran, false, "cleaning a leaves b")
	eq(b:size(), 1, "b holds its item")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("scope tests failed: " .. table.concat(failed, ", "))
end
