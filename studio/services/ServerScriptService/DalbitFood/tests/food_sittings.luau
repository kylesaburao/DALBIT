--!strict
-- Assigned group vacancy with fake time and real meal membership, plus offline tests for which Models the grill tables' setting match collects (ServerScriptService/DalbitFood/
-- FoodSittings.luau, isSettingChunk): a chunk named with the setting prefix, and a built name without it (the soban's,
-- BuildNames.GrillTables.SobanSetting); and the key a chunk marked Kit.Grills.SettingOf belongs to (ownerOf), which no
-- other table may claim. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/food_sittings.luau
-- The soban's name comes from BuildNames; the prefix is a stand-in for Kit.Food.Table.SettingPrefix. The expectations are
-- worked out by hand. Exits with an error when a test fails.
local FoodSittings = require("../FoodSittings")
local BuildNames = require("../../../../build/BuildNames")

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

-- Kit.Food.Table.SettingPrefix's role: any prefix the chunks share
local PREFIX = "Prefix_"
local SOBAN = BuildNames.GrillTables.SobanSetting
local UNPREFIXED = { SOBAN }

test("a chunk named with the prefix is collected", function()
	eq(FoodSittings.isSettingChunk(PREFIX .. "60_123", PREFIX, UNPREFIXED), true, "prefixed chunk")
	eq(FoodSittings.isSettingChunk(PREFIX, PREFIX, UNPREFIXED), true, "the bare prefix")
end)

test("the soban's setting chunk is collected without the prefix", function()
	eq(string.sub(SOBAN, 1, #PREFIX) == PREFIX, false, "the soban's name carries no prefix")
	eq(FoodSittings.isSettingChunk(SOBAN, PREFIX, UNPREFIXED), true, "soban chunk")
	eq(FoodSittings.isSettingChunk(SOBAN, PREFIX, {}), false, "soban chunk with no unprefixed names")
end)

test("other models are not collected", function()
	eq(FoodSittings.isSettingChunk("GrillTable_60_123", PREFIX, UNPREFIXED), false, "a grill table")
	eq(FoodSittings.isSettingChunk(SOBAN .. "_1", PREFIX, UNPREFIXED), false, "a longer name")
	eq(FoodSittings.isSettingChunk("x" .. PREFIX, PREFIX, UNPREFIXED), false, "the prefix inside a name")
end)

test("a chunk marked SettingOf belongs to the key its pieces name", function()
	eq(FoodSittings.ownerOf({ "Soban", "Soban" }), "Soban", "marked pieces")
	eq(FoodSittings.ownerOf({ 3, true, "Soban" }), "Soban", "the first string among other values")
	eq(FoodSittings.ownerOf({}), nil, "no marked piece")
	eq(FoodSittings.ownerOf({ 1, false }), nil, "no string")
end)

local FoodState = require("../FoodState")
local key, place, grace = "group", "bar", 10
local class = { Assigned = "assigned", Open = "open" }
local function fixture()
	local st = FoodState.new()
	local f = {
		anchor = {} :: {}?,
		seats = {} :: { number },
		held = false,
		entries = {} :: { any },
		after = nil :: (() -> ())?,
		class = class.Assigned,
	}
	local function stillLoose(k: string, e: any)
		return e.key == k and not e.held
	end
	local function loose(k: string)
		local snapshot = {}
		for _, e in f.entries do
			if stillLoose(k, e) then
				table.insert(snapshot, e)
			end
		end
		return snapshot
	end
	local function remove(e: any)
		table.remove(f.entries, assert(table.find(f.entries, e)))
		local after = f.after
		if after ~= nil then
			after()
		end
	end
	local groups: { { key: string, clearAssigned: boolean? } } =
		{ { key = key, clearAssigned = true }, { key = "counter" } }
	local m = {
		Kit = {
			Grills = {},
			Food = { Table = { SittingGrace = grace } },
			Bars = { Places = { { place = place, groups = groups } } },
		},
		BuildNames = BuildNames,
		Tables = {
			CLASS = class,
			anchorOf = function()
				return f.anchor
			end,
			classOf = function()
				return f.class
			end,
			placeOf = function()
				return place
			end,
		},
		Setting = {
			held = function()
				return f.held
			end,
		},
		TableItems = { remove = remove },
	}
	local tablets = { loose = loose, stillLoose = stillLoose, placeTablet = function() end }
	local world = {
		occupiedSeats = function()
			return f.seats
		end,
	}
	return f, st, FoodSittings.new(m, world, st, {}, tablets).assigned
end

test(
	"the last occupied seat, return and live tab protect every booth, without restarting grace after a hold",
	function()
		local f, st, tick = fixture()
		f.seats = { 1, 2 }
		tick(0)
		f.entries = { { key = key, fill = 1 }, { key = key, fill = 0 }, { key = key, bottle = true } }
		f.seats = { 2 }
		tick(grace)
		f.seats = {}
		tick(grace * 1.5)
		f.seats = { 3 }
		tick(grace * 2)
		f.seats = {}
		tick(grace * 2.5)
		eq(#f.entries, 3)
		st.tabs[3] = FoodState.newMeal(key, grace * 2, 3)
		tick(grace * 4)
		eq(#f.entries, 3)
		st.tabs[3] = nil
		f.held = true
		tick(grace * 5)
		eq(#f.entries, 3)
		f.held = false
		tick(grace * 5)
		tick(grace * 5)
		eq(#f.entries, 0)
	end
)

test("checked departure or disconnect leaves only loose entries to expire", function()
	for _, checked in { true, false } do
		local f, st, tick = fixture()
		local meal = FoodState.newMeal(key, 0, 1)
		st.meals[1] = meal
		f.entries = { { key = key }, { key = key, held = true }, { key = "counter" } }
		tick(0)
		tick(grace)
		eq(#f.entries, 3)
		meal.checked = checked
		st.meals[1] = nil
		tick(grace)
		eq(#f.entries, 2)
		eq(f.entries[1].held, true)
		eq(f.entries[2].key, "counter")
	end
end)

test("idle first delivery, unregister, reset and a same-key replacement each get fresh grace", function()
	local f, st, tick = fixture()
	tick(0)
	f.entries = { { key = key } }
	tick(grace)
	tick(grace * 1.5)
	eq(#f.entries, 1)
	f.anchor = nil
	FoodState.drop(st, key)
	tick(grace * 2)
	f.anchor = {}
	tick(grace * 3)
	eq(#f.entries, 1)
	FoodState.reset(st)
	tick(grace * 4)
	eq(#f.entries, 1)
	tick(grace * 5)
	eq(#f.entries, 0)
end)

test("removal rechecks pickup and skips a new delivery", function()
	local f, _, tick = fixture()
	local pickup = { key = key, held = false }
	local delivery = { key = key }
	f.entries = { { key = key }, pickup }
	tick(0)
	f.after = function()
		pickup.held = true
		table.insert(f.entries, delivery)
	end
	tick(grace)
	eq(#f.entries, 2)
	eq(f.entries[1], pickup)
	eq(f.entries[2], delivery)
end)

test("changing anchor, occupancy or visit during removal stops the batch", function()
	for _, change in { "anchor", "occupancy", "visit" } do
		local f, st, tick = fixture()
		f.entries = { { key = key }, { key = key } }
		tick(0)
		f.after = function()
			if change == "anchor" then
				f.anchor = {}
			elseif change == "occupancy" then
				f.seats = { 1 }
			else
				st.meals[1] = FoodState.newMeal(key, grace, 1)
			end
		end
		tick(grace)
		eq(#f.entries, 1, change)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("food_sittings: " .. table.concat(failed, ", "))
end
