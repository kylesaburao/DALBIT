--!strict
-- Run from the root with the runtime source and fake Roblox services.
-- python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/meal_panels.luau studio/services/ServerScriptService/DalbitFood/FoodMeals.luau
local src = ...
local function noop() end
local function empty()
	return {}
end
local function player(n: number)
	return { UserId = n, SetAttribute = noop }
end
local a, b, departed = player(1), player(2), player(3)
local getPlayers = function()
	return { a, b }
end
local modules: { [string]: any } = {
	["./FoodState"] = require("../FoodState"),
	["./FoodFollow"] = require("../FoodFollow"),
	["./MealMoon"] = require("../MealMoon"),
	["./TableHolds"] = require("../TableHolds"),
	["./FoodNames"] = require("../FoodNames"),
	["./EatNames"] = require("../EatNames"),
	["../../ReplicatedStorage/DalbitFood/EatDepthNames"] = require(
		"../../../ReplicatedStorage/DalbitFood/EatDepthNames"
	),
}
local env: { [string]: any } = {
	game = {
		GetService = function()
			return { GetPlayers = getPlayers }
		end,
	},
	Instance = { new = empty },
	require = function(name: string): any
		return assert(modules[name], "missing " .. name)
	end,
}
local chunk, err = loadstring(src)
assert(chunk ~= nil, tostring(err))
setfenv(chunk, env)
setmetatable(env, { __index = getfenv() })
local module = chunk()
local rules = require("../FoodRules")
local visits = 0
local function ticket(id: number, owner: any, n: number)
	return {
		id = id,
		key = "desk",
		owner = owner,
		items = { Drink = n },
		state = "Ready",
		isPlayer = true,
		payload = {
			basket = { Tea = n },
		},
	}
end
local ticketList = { ticket(1, a, 1), ticket(2, b, 2), ticket(3, departed, 3), ticket(4, "gift", 4), ticket(5, {}, 5) }
ticketList[5].isPlayer = false
local seen: { [any]: any } = {}
local t =
	{ Class = { Open = "Open" }, KitchenClass = { Drink = "Drink" }, TicketState = { Ready = "Ready" }, BanchanPer = 1 }
local m = {
	Kit = {
		Food = {
			Table = t,
			Eat = {},
			Tools = {},
			Menu = { TabletNoteState = "Ready" },
			Detail = { Attr = {} },
			Models = {
				Levels = {},
			},
		},
	},
	FoodRules = setmetatable({
		stateWord = function(...: any)
			visits += 1
			return rules.stateWord(...)
		end,
	}, { __index = rules }),
	Tables = {
		classOf = function()
			return "Grill"
		end,
		placeOf = noop,
		all = empty,
	},
	Setting = {
		placeOf = function()
			return "desk"
		end,
	},
	MenuServer = {
		showGifts = noop,
		showOrders = function(p: any, _key: any, list: any, _checked: any, open: any)
			seen[p] = { list = list, open = open }
		end,
	},
	FoodBus = { kitchen = { tickets = ticketList } },
	Kitchen = {},
	TableItems = { entries = empty },
}
local root = { FindFirstChild = noop }
local world = {
	menuItems = { { key = "Tea", class = "Drink" } },
	mealEvent = { Parent = root },
	tablesRoot = root,
	seatOf = function()
		return "desk"
	end,
	occupiedSeats = function()
		return { 1, 2 }
	end,
}
local meals = module.new(m, world, { meals = {}, tabs = {}, standing = {} })
local says = meals.step(1)
assert(visits == 3 and says.desk.onItsWay, "single pass through personal tickets")
assert(seen[a].open.table == 6 and seen[a].open.player == 1 and seen[b].open.player == 2, "count absent owner once")
assert(#seen[a].list == 1 and seen[a].list[1].id == 1, "personal row")
ticketList[3].key = "other"
assert(meals.openAt(b, "desk").table == 3, "transfer seen immediately")
ticketList[2].state = "Served"
assert(meals.openAt(a, "desk").table == 1, "completion seen immediately")
print("1 passed, 0 failed")
