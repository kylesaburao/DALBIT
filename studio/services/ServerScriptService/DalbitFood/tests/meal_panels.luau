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
local players = { a, b }
local seats: { [any]: string } = { [a] = "desk", [b] = "desk" }
local places = table.clone(seats)
local occupied: { [string]: { number } } = { desk = { 1, 2 }, other = { 3 } }
local calls, reads, sorts, sends = 0, 0, 0, 0
local getPlayers = function()
	return players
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
local gifts: { [any]: any } = {}
local entries: { [string]: { any } } = {}
local function entry(attrs: { [string]: any })
	return {
		GetAttribute = function(_: any, name: string)
			return attrs[name]
		end,
	}
end
local m = {
	Kit = {
		Food = {
			Table = t,
			Eat = {},
			Tools = {},
			Menu = { TabletNoteState = "Ready", GiftMaxTargets = 1, TableFormat = "TABLE %s" },
			Open = { CapDiners = 1 },
			Place = { Hold = 20 },
			Detail = {
				Attr = {
					FoodItem = "item",
					FoodKind = "kind",
					Owner = "owner",
					GiftFrom = "gift",
					Level = "level",
					Fill = "fill",
					Pieces = "pieces",
				},
			},
			Models = {
				Levels = {},
			},
		},
	},
	FoodRules = setmetatable({
		giftCandidates = function(...: any)
			sorts += 1
			return rules.giftCandidates(...)
		end,
		stateWord = function(...: any)
			visits += 1
			return rules.stateWord(...)
		end,
	}, { __index = rules }),
	Tables = {
		classOf = function(key: string)
			if key == "open" then
				return t.Class.Open
			end
			return "Grill"
		end,
		placeOf = noop,
		all = function()
			return { "desk", "other" }
		end,
	},
	Setting = {
		numberOf = function(key: string)
			return if key == "desk" then 1 else 2
		end,
		placeOf = function(p: any)
			calls += 1
			return places[p]
		end,
	},
	MenuServer = {
		showGifts = function(p: any, on: boolean, targets: any)
			sends += 1
			gifts[p] = { on = on, targets = targets }
		end,
		showOrders = function(p: any, key: any, list: any, checked: any, open: any)
			sends += 1
			seen[p] = { key = key, checked = checked, list = list, open = open }
		end,
	},
	FoodBus = { giftRule = noop :: (() -> ())?, kitchen = { tickets = ticketList } },
	Kitchen = { drop = noop },
	TableItems = {
		entries = function(key: string)
			reads += 1
			return entries[key] or {}
		end,
	},
}
local root = { FindFirstChild = noop }
local world = {
	menuItems = { { key = "Tea", class = "Drink" } },
	mealEvent = { Parent = root },
	tablesRoot = {
		FindFirstChild = function(_: any, key: string)
			return key
		end,
	},
	now = function()
		return 2
	end,
	seatOf = function(p: any)
		return seats[p], p
	end,
	occupiedSeats = function(key: string)
		return occupied[key] or {}
	end,
}
local state: any = { meals = {}, tabs = {}, standing = {} }
local meals = module.new(m, world, state)
local says = meals.step(1)
assert(visits == 3 and says.desk.onItsWay, "single pass through personal tickets")
assert(seen[a].open.table == 6 and seen[a].open.player == 1 and seen[b].open.player == 2, "count absent owner once")
assert(#seen[a].list == 1 and seen[a].list[1].id == 1, "personal row")
ticketList[3].key = "other"
assert(meals.openAt(b, "desk").table == 3, "transfer seen immediately")
ticketList[2].state = "Served"
assert(meals.openAt(a, "desk").table == 1, "completion seen immediately")

local function equal(actual: any, expected: any, path: string)
	if type(expected) == "table" then
		assert(type(actual) == "table", path)
		for k, v in expected do
			equal(actual[k], v, path .. "." .. tostring(k))
		end
		for k in actual do
			assert(expected[k] ~= nil, path .. " unexpected " .. tostring(k))
		end
	else
		assert(actual == expected, path .. " got " .. tostring(actual) .. " expected " .. tostring(expected))
	end
end
local function pass()
	calls, reads, sorts, sends = 0, 0, 0, 0
	return meals.step(2)
end
local function workload(n: number, diners: number, key: string)
	table.clear(players)
	for i = 1, n do
		local p = player(i + 10)
		table.insert(players, p)
		if i <= diners then
			seats[p], places[p] = key, key
		end
	end
	occupied[key] = table.create(diners, 1)
	pass()
	print(n, diners, key, "places, entries, sorts, sends", calls, reads, sorts, sends)
	local active = if diners > 0 then 1 else 0
	assert(calls == n + (if key == "open" then 0 else n * active), "one settled scan for assigned tables only")
	assert(reads == active and sorts == active, "one held scan per key and one gift sort per publication")
	assert(sends == 2 * diners, "orders and gifts sent once for every new diner")
	pass()
	assert(sends == 0, "unchanged panels suppressed")
end
entries.desk =
	{ entry({ item = "Tea", owner = a.UserId }), entry({ item = "Cake" }), entry({ item = "Tea", gift = "friend" }) }
ticketList[2].state = "Ready"
table.insert(ticketList, ticket(6, a, 2))
state.meals[b].checked = true
local away, elsewhere, other = player(4), player(5), player(6)
players = { a, b, away, elsewhere, other }
places[away], places[elsewhere], places[other] = "desk", "desk", "other"
seats[elsewhere], seats[other] = "other", "other"
occupied.other = { 1, 2 }
occupied.desk = { 1, 2, 3 }
equal(pass(), { desk = { checked = true, onItsWay = true }, other = { checked = false, onItsWay = false } }, "tablet")
assert(calls == 2 * #players and reads == 2 and sorts == 1, "shared scans across two assigned keys")
equal(seen[a], {
	key = "desk",
	checked = false,
	list = { { id = 1, state = "Ready", items = { Tea = 1 } }, { id = 6, state = "Ready", items = { Tea = 2 } } },
	open = { player = 4, table = 7, seated = 5 },
}, "first")
equal(seen[b], {
	key = "desk",
	checked = true,
	list = { { id = 2, state = "Ready", items = { Tea = 2 } } },
	open = {
		player = 2,
		table = 7,
		seated = 5,
	},
}, "second")
equal(seen[other], { key = "other", checked = false, list = {}, open = { player = 0, table = 3, seated = 2 } }, "other")
equal(gifts[a], { on = true, targets = { { key = "other", name = "TABLE 2", seated = 2 } } }, "gifts")
equal(gifts[other], { on = true, targets = { { key = "desk", name = "TABLE 1", seated = 3 } } }, "reverse gifts")
pass()
assert(sends == 0, "unchanged panels suppressed")
assert(meals.giftsAt("desk") == 1, "held gift")
entries.desk = {}
places[away] = nil
equal(meals.openAt(a, "desk"), { player = 3, table = 5, seated = 4 }, "fresh admission")
assert(meals.giftsAt("desk") == 0, "gift cleared between ticks")
-- Last visit closes a checked meal and moves a ticket and a held place after the earlier visits.
state.meals[other].checked = true
seats[other] = nil
m.Kitchen.drop = function()
	ticketList[3].key = "desk"
	places[away] = "desk"
end
pass()
equal(seen[a].open, { player = 3, table = 8, seated = 5 }, "settled")
m.FoodBus.giftRule = nil
pass()
assert(sorts == 0, "disabled gifts skip sorting")
equal(gifts[a], { on = false, targets = {} }, "disabled")
m.FoodBus.giftRule = noop
workload(40, 0, "desk")
workload(40, 20, "desk")
workload(30, 6, "desk")
workload(6, 6, "open")
assert(seen[players[1]].open.seated == m.Kit.Food.Open.CapDiners, "Open cap overrides occupied seats")
print("1 passed, 0 failed")
