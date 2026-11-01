-- Offline tests for the visible tray (brief 22 item 42; interfaces.md C6): TrayRules' split of a ticket's pieces over
-- one or two boards (a small order on one, a big order on two, the overflow past two, a piece wider than the board, an
-- empty plan), the C1 spot kind of a piece, the set-down's target, and FoodTray.setDown refusing a ticket whose table is
-- gone or a tray it did not fill (plain stand-ins; no Instance is made on those paths). Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/tray.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The expectations are
-- worked out by hand from the stand-ins, not computed by the code under test.
local TrayRules = require("../TrayRules")
local FoodTray = require("../FoodTray")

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
local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end
local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end
local function indices(slots): string
	local out = {}
	for _, s in slots do
		table.insert(out, tostring(s.index))
	end
	return table.concat(out, ",")
end

-- stand-ins: the walnut tray's board inside its border (2.8 by 1.8 less a 0.1 border each side), pieces 0.04 apart;
-- a meat plate's radius 0.8 (1.6 across: the board's width), a soju bottle's 0.12, a shot glass's 0.09
local BOARD = { l = 2.6, w = 1.6 }
local GAP, TRAYS = 0.04, 2
local MEAT, BOTTLE, GLASS = 0.8, 0.12, 0.09

test("a small order rides on one tray, largest first along the board", function()
	local split = TrayRules.split({ GLASS, MEAT, BOTTLE }, BOARD, GAP, TRAYS)
	eq(#split.trays, 1, "trays")
	eq(#split.overflow, 0, "overflow")
	eq(indices(split.trays[1]), "1,2,3", "slots by index")
	local byIndex = {}
	for _, s in split.trays[1] do
		byIndex[s.index] = s
	end
	-- the meat plate first at the row's start: centre 0.8 in from the left end, on the board's middle line
	near(byIndex[2].x, -1.3 + 0.8, "meat x")
	near(byIndex[2].y, -0.8 + 0.8, "meat y")
	-- the bottle next, after the plate and a gap: 1.64 along, its centre 0.12 further, 0.12 up from the near edge
	near(byIndex[3].x, -1.3 + 1.64 + 0.12, "bottle x")
	near(byIndex[3].y, -0.8 + 0.12, "bottle y")
	-- the glass after the bottle: 1.64 + 0.28 along
	near(byIndex[1].x, -1.3 + 1.92 + 0.09, "glass x")
end)

test("a big order splits over two trays", function()
	-- two meat plates, a bottle, four glasses: the second plate has no room beside the first; the bottle and three
	-- glasses fill the first tray's row (1.64, 1.92, 2.14, 2.36, 2.58 along), the fourth glass goes to the second
	local split = TrayRules.split({ MEAT, MEAT, BOTTLE, GLASS, GLASS, GLASS, GLASS }, BOARD, GAP, TRAYS)
	eq(#split.trays, 2, "trays")
	eq(#split.overflow, 0, "overflow")
	eq(indices(split.trays[1]), "1,3,4,5,6", "first tray")
	eq(indices(split.trays[2]), "2,7", "second tray")
end)

test("past two trays the rest overflows, laid with the last", function()
	local split = TrayRules.split({ MEAT, MEAT, MEAT }, BOARD, GAP, TRAYS)
	eq(#split.trays, 2, "trays")
	eq(#split.overflow, 1, "overflow count")
	eq(split.overflow[1], 3, "the third plate")
end)

test("a piece wider than the board overflows, and there is still one tray", function()
	local split = TrayRules.split({ 1.0 }, BOARD, GAP, TRAYS)
	eq(#split.trays, 1, "trays")
	eq(#split.trays[1], 0, "an empty board")
	eq(split.overflow[1], 1, "overflow")
end)

test("an empty plan (a refill only) is one empty tray", function()
	local split = TrayRules.split({}, BOARD, GAP, TRAYS)
	eq(#split.trays, 1, "trays")
	eq(#split.trays[1], 0, "slots")
	eq(#split.overflow, 0, "overflow")
end)

test("a piece fitting the board exactly is held", function()
	local split = TrayRules.split({ 0.8, 0.8 }, { l = 1.6, w = 1.6 }, 0, 1)
	eq(#split.trays[1], 1, "one plate on the board")
	eq(split.overflow[1], 2, "the other overflows on one tray")
end)

test("each piece's C1 spot kind", function()
	local kinds = { Drink = "D", Bottle = "B", Bowl = "W" }
	local F = TrayRules.FOOD_KIND
	eq(TrayRules.spotKind(F.Glass, kinds), "D", "glass")
	eq(TrayRules.spotKind(F.Bottle, kinds), "B", "bottle")
	eq(TrayRules.spotKind(F.Stew, kinds), "W", "stew")
	eq(TrayRules.spotKind("Meat", kinds), nil, "a dish takes a free spot")
	eq(TrayRules.spotKind(nil, kinds), nil, "no kind")
end)

test("a set-down's target", function()
	local T = TrayRules.TARGET
	eq(TrayRules.target(true, false), T.Lay, "a grill table")
	eq(TrayRules.target(false, true), T.Seat, "a tablet place")
	eq(TrayRules.target(false, false), T.Gone, "no table")
end)

-- FoodTray with stand-ins: Tables knows one grill key "G1"; lay.place counts its calls
local placed = 0
local m = {
	Kit = {
		Food = {
			Detail = { Attr = {} },
			Tray = { Trays = TRAYS, Gap = GAP },
			Models = { Tray = { L = 2.8, W = 1.8, Border = 0.1 } },
		},
	},
	Tables = {
		grillOf = function(key: string)
			return if key == "G1" then {} else nil
		end,
		placeOf = function(_key: string)
			return nil
		end,
	},
	FoodModels = {},
	TableItems = {},
}
local lay = {
	place = function()
		placed += 1
		return {}
	end,
}
local tray = FoodTray.new(m, lay, { TableDetail = {}, Spots = {} })

test("setDown returns false for a missing table and lays nothing", function()
	eq(tray.setDown({ id = 7, key = "Gone1" }, {}), false, "a table that is gone")
	eq(placed, 0, "nothing laid")
end)

test("setDown returns false for a tray trayFor did not fill", function()
	eq(tray.setDown({ id = 8, key = "G1" }, {}), false, "an unknown tray")
	eq(placed, 0, "nothing laid")
end)

test("setDown returns false for a record that is not a ticket", function()
	eq(tray.setDown(nil, {}), false, "no ticket")
	eq(tray.setDown({ id = 9 }, {}), false, "no key")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
