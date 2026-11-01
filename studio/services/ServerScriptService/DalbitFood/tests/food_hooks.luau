-- Offline test of the MENU's order hook (FoodHooks.install's MenuServer.hooks.onOrder, the module
-- studio/services/ServerScriptService/DalbitFood/FoodHooks.luau): it returns true only when the kitchen took a ticket,
-- and false, with the player told why (FoodNotice.REASON), when no kitchen runs (NoKitchen) or none was taken
-- (NotServed). MenuServer answers the panel with it, so a basket the kitchen never took goes back. The runtime's parts
-- are the test's own stand-ins. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/food_hooks.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local FoodHooks = require("../FoodHooks")
local FoodNotice = require("../FoodNotice")

-- the module's warnings go to a list (the luau CLI has no warn)
local said: { string } = {}
getfenv(FoodHooks.new).warn = function(why: string)
	table.insert(said, why)
end

-- ---------------------------------------------------------------- harness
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

local PLAYER = { Name = "Diner", UserId = 1 }
local KEY = "t1"

-- the hooks installed over stand-ins: `order` is FoodBus.order (nil: no kitchen running); returns the hooks and the
-- reasons the player was told
local function installed(order: ((any) -> any)?): (any, { string })
	local told: { string } = {}
	local MenuServer = { hooks = {} }
	local m = {
		Kit = { Food = { Table = {}, Menu = {} } },
		Tables = {
			mayOrder = function()
				return true
			end,
		},
		Setting = {},
		FoodRules = {
			classes = function(basket)
				return basket
			end,
		},
		MenuServer = MenuServer,
		FoodBus = { order = order },
		notice = {
			tell = function(_player, reason: string): boolean
				table.insert(told, reason)
				return true
			end,
		},
	}
	local world = {
		seatOf = function()
			return KEY, nil
		end,
		menuItems = {},
	}
	local tablets = {
		placeOf = function()
			return "Grill"
		end,
	}
	FoodHooks.new(m, world, {} :: any, {}, {}, tablets).install()
	return MenuServer.hooks, told
end

-- ---------------------------------------------------------------- tests
test("an order the kitchen takes: true, nothing told", function()
	local hooks, told = installed(function()
		return { {} }
	end)
	eq(hooks.onOrder(PLAYER, KEY, { a = 1 }), true, "taken")
	eq(#told, 0, "nothing told")
end)

test("no kitchen running: false, NoKitchen told", function()
	table.clear(said)
	local hooks, told = installed(nil)
	eq(hooks.onOrder(PLAYER, KEY, { a = 1 }), false, "not taken")
	eq(told[1], FoodNotice.REASON.NoKitchen, "told NoKitchen")
	eq(#said, 1, "warned once")
end)

test("no ticket taken: false, NotServed told", function()
	table.clear(said)
	local hooks, told = installed(function()
		return nil
	end)
	eq(hooks.onOrder(PLAYER, KEY, { a = 1 }), false, "not taken")
	eq(told[1], FoodNotice.REASON.NotServed, "told NotServed")
	eq(#said, 1, "warned once")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
