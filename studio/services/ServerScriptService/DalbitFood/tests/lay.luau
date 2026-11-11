--!strict
-- Offline test for the glint's server side in FoodLay (brief 61 item 52, THE LINE): a tray whose ticket payload marks its
-- dish Perfect (LineRules.payloadKey() = LineNames.Mark.Perfect) lays entries carrying LineNames.GlintAttr, and a Good,
-- Plain, missing or non-table payload lays entries without it. Plain stand-ins for the tables, the setting and the entry
-- store; no Instance is made. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/lay.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local FoodLay = require("../FoodLay")
local LineRules = require("../../../ReplicatedStorage/DalbitLine/LineRules")
local LineNames = require("../../../ReplicatedStorage/DalbitLine/LineNames")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: any)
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

local KEY, RECIPE_NAME, KIND_NAME = "G1", "Bowl", "Dish"
local function makeLay()
	local entries: { any } = {}
	local m = {
		Kit = { Food = { Table = {}, Detail = { Attr = { Seed = "Seed" } }, Models = { Levels = {}, GiftCard = {} } } },
		Tables = {
			grillOf = function(key: string)
				return if key == KEY then {} else nil
			end,
		},
		Setting = {
			spot = function()
				return 0, 0, 0, 0
			end,
		},
		FoodRules = {
			layPieces = function()
				return { { recipe = RECIPE_NAME, kind = KIND_NAME, attrs = {} } }, false, {}
			end,
		},
		FoodModels = {
			footprint = function()
				return 1, 1
			end,
		},
		TableItems = {
			entries = function()
				return {}
			end,
			pivot = function()
				return 0
			end,
			add = function(_folder: any, _recipe: string, _pivot: any, attrs: { [string]: any })
				local entry = { attrs = attrs }
				table.insert(entries, entry)
				return entry
			end,
			set = function(entry: any, marks: { [string]: any })
				for k, v in marks do
					entry.attrs[k] = v
				end
			end,
		},
		LineRules = LineRules,
		LineNames = LineNames,
	}
	local world = {
		rng = {
			NextNumber = function()
				return 0.5
			end,
			NextInteger = function(_self: any, lo: number)
				return lo
			end,
		},
		tablesRoot = { FindFirstChild = function() end },
		settingsRoot = { FindFirstChild = function() end },
		tableFolder = function()
			return {}
		end,
	}
	return FoodLay.new(m, world :: any), entries
end

local function laidWith(payload: any): any
	local lay, entries = makeLay()
	lay.lay({ key = KEY, payload = payload })
	assert(#entries == 1, "one piece laid")
	return entries[1].attrs[LineNames.GlintAttr]
end

-- catches: a Perfect dish laid with no glint attribute (the client never sparkles it)
test("a Perfect payload lays an entry with the glint attribute", function()
	eq(laidWith({ [LineRules.payloadKey()] = LineNames.Mark.Perfect }), true, "glint")
end)

-- catches: a Good or Plain dish glinting, or a plain order's payload being misread
test("a Good, Plain, missing or non-table payload lays no glint", function()
	eq(laidWith({ [LineRules.payloadKey()] = LineNames.Mark.Good }), nil, "good")
	eq(laidWith({ [LineRules.payloadKey()] = LineNames.Mark.Plain }), nil, "plain")
	eq(laidWith({}), nil, "empty payload")
	eq(laidWith(nil), nil, "no payload")
	eq(laidWith("Perfect"), nil, "non-table payload")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
