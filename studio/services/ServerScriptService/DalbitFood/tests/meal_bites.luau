--!strict
-- Offline tests for what FoodMeals does with a meal's bites (ServerScriptService/DalbitFood/FoodMeals.luau) over stand-in
-- services: the bite that takes a meal's count to Full.Bites sets the player's MealFullAt once to the server clock
-- (earlier and later bites do not), a new meal clears it, and notePerfect numbers a meal's PERFECT pieces in the grant id's
-- tail up to the cap, then gives nothing, and gives nothing with no meal (warned once). Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/meal_bites.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local EatDepthNames = require("../../../ReplicatedStorage/DalbitFood/EatDepthNames")
local FoodMeals = require("../FoodMeals")

local said: { string } = {}
getfenv(FoodMeals.new).warn = function(why: string)
	table.insert(said, why)
end

local passed, failed = 0, {} :: { string }
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local KEY, FULL, CAP, SIP_AT, NOW = "t1", 3, 2, "SipAt", 42
local MEAL_FULL_AT = EatDepthNames.ATTR.MealFullAt

-- a player stand-in with a character whose SipAt signal the test fires, and the attributes the meals set on it
type Diner = {
	Name: string,
	UserId: number,
	Character: any,
	attrs: { [string]: any },
	bite: () -> (),
	[string]: any,
}
local function diner(): Diner
	local handlers: { () -> () } = {}
	local self: any = { Name = "Diner", UserId = 1, attrs = {} }
	self.Character = {
		GetAttributeChangedSignal = function(_self: any, _name: string): any
			return {
				Connect = function(_signal: any, fn: () -> ())
					table.insert(handlers, fn)
				end,
			}
		end,
	}
	self.CharacterAdded = { Connect = function() end }
	self.SetAttribute = function(_self: any, name: string, value: any)
		self.attrs[name] = value
	end
	self.bite = function()
		for _, fn in handlers do
			fn()
		end
	end
	return self
end

-- the real FoodMeals over stand-in services; the player sits at KEY, so the first step begins their meal
local function meals(player: Diner): any
	local services = {
		Players = {
			GetPlayers = function()
				return { player }
			end,
		},
		ServerStorage = {},
	}
	local env = getfenv(FoodMeals.new)
	env.game = {
		GetService = function(_self: any, name: string)
			return services[name]
		end,
	}
	env.Instance = {
		new = function()
			return {}
		end,
	}
	local Kit = {
		Food = {
			Table = { Class = { Open = "Open" }, SpillEvent = "Spill", SittingGrace = 1 },
			Menu = {},
			Open = { CapDiners = 1 },
			Detail = { Attr = {} },
			Models = { Levels = {} },
			Place = { Hold = 1 },
			Tools = { ToolAttr = {}, CarriedFolder = "Carried" },
			Eat = { SipAtAttribute = SIP_AT, Full = { Bites = FULL } },
		},
		Profile = { Perfect = { Cap = CAP } },
	}
	local m = {
		Kit = Kit,
		Tables = {
			classOf = function()
				return "Assigned"
			end,
			placeOf = function()
				return nil
			end,
			all = function()
				return {}
			end,
		},
		Setting = {
			placeOf = function()
				return nil
			end,
			numberOf = function()
				return 1
			end,
		},
		FoodRules = {
			mealId = function(key: string, userId: number, startMs: number): string
				return key .. ":" .. userId .. ":" .. startMs
			end,
			mealComplete = function()
				return false
			end,
			giftSignature = function()
				return ""
			end,
			giftTargets = function()
				return {}
			end,
		},
		MenuServer = {
			showOrders = function() end,
			showGifts = function() end,
		},
		FoodBus = {},
		Kitchen = {},
		TableItems = {
			entries = function()
				return {}
			end,
		},
	}
	local world = {
		now = function()
			return NOW
		end,
		seatOf = function()
			return KEY, {}
		end,
		menuItems = {},
		occupiedSeats = function()
			return { {} }
		end,
		tablesRoot = {
			FindFirstChild = function()
				return nil
			end,
		},
		mealEvent = {
			Parent = {
				FindFirstChild = function()
					return nil
				end,
			},
		},
	}
	local FoodState = require("../FoodState")
	local api = FoodMeals.new(m, world, FoodState.new())
	api.joined(player)
	api.step(0)
	return api
end

test("the bite that reaches Full.Bites sets MealFullAt to the server clock, once", function()
	-- catches a fullness mark that never sets, sets a bite early, or is rewritten by every later bite
	local player = diner()
	meals(player)
	for _ = 1, FULL - 1 do
		player.bite()
	end
	eq(player.attrs[MEAL_FULL_AT], nil, "not yet")
	player.bite()
	eq(player.attrs[MEAL_FULL_AT], NOW, "at the bite")
	player.attrs[MEAL_FULL_AT] = -1
	player.bite()
	eq(player.attrs[MEAL_FULL_AT], -1, "later bites leave it")
end)

test("a new meal clears MealFullAt", function()
	-- catches a stale fullness from the last sitting that would make the next meal sigh at once
	local player = diner()
	player.attrs[MEAL_FULL_AT] = 7
	meals(player)
	eq(player.attrs[MEAL_FULL_AT], nil, "cleared by the meal's start")
end)

test("notePerfect numbers the meal's PERFECT pieces in the id's tail, up to the cap", function()
	-- catches ids that repeat (the profile counts each id once), and a cap that never stops the pay
	local player = diner()
	local api = meals(player)
	local first, second = api.notePerfect(player), api.notePerfect(player)
	eq(first, KEY .. ":1:0:1", "the first")
	eq(second, KEY .. ":1:0:2", "the second")
	eq(api.notePerfect(player), nil, "at the cap")
end)

test("notePerfect with no meal gives nothing and warns once", function()
	-- catches a PERFECT paid for a bite outside a meal, and a warning on each one
	table.clear(said)
	local player = diner()
	local api = meals(player)
	api.endMeal(player)
	eq(api.notePerfect(player), nil, "no meal")
	eq(api.notePerfect(player), nil, "still none")
	eq(#said, 1, "warned once")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
