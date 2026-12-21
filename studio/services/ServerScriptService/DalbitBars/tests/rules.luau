-- Offline tests for the bars' pure rules (BarRules, phase 6b2, decisions 19, 24, 34, 73) with the real Kit.Bars,
-- Kit.Food.Table, MenuData and builder2's FoodRules.layPieces, and a stand-in for the downward cast: plan tops as rects
-- at heights. Plan.luau and Kit.luau are passed in as source text and loaded in a shim environment (as
-- DalbitFood/tests/menu.luau's). Run from the repo root with studio/services/ServerScriptService/DalbitBars/tests/run.sh.
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local BarRules = require("../BarRules")
local EatNames = require("../../DalbitFood/EatNames")
local TableHolds = require("../../DalbitFood/TableHolds")
local FoodRules = require("../../DalbitFood/FoodRules")
local MenuData = require("../../../ReplicatedStorage/DalbitFood/MenuData")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")

-- ---------------------------------------------------------------- Kit, offline
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
-- a colour with the methods Kit's other sections call while loading
local function colour(r, g, b)
	return {
		R = r,
		G = g,
		B = b,
		Lerp = function(self)
			return self
		end,
	}
end
local function vector(x, y, z)
	return { X = x or 0, Y = y or 0, Z = z or 0 }
end
local modules = {}
local function load(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return colour(r / 255, g / 255, b / 255)
			end,
			new = colour,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = vector },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")

local B, T, Plan = Kit.Bars, Kit.Food.Table, Kit.Plan
local L, TW, C = B.Lay, B.Tower, B.Coupe
local A = Kit.Food.Detail.Attr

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

local function near(actual, expected, what: string?)
	if type(actual) ~= "number" or math.abs(actual - expected) > 1e-6 then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

-- a cast over plan tops { x0, y0, x1, y1, z, own? }: the highest under `from` (the first surface straight down) and
-- whether it is the seat's own (own true), else nil
local function caster(tops, from: number)
	return function(x: number, y: number): (number?, boolean?)
		local best, own
		for _, t in tops do
			if
				x >= t[1]
				and x <= t[3]
				and y >= t[2]
				and y <= t[4]
				and t[5] <= from
				and (best == nil or t[5] > best)
			then
				best, own = t[5], t[6] == true
			end
		end
		return best, own
	end
end

-- a bar stool facing north at the glass bar: its seat top BAR_SEAT_Z, BAR_STOOL_SET south of the counter's front
local zL = Plan.Z_LOWER
local counter = Plan.BAR_COUNTER
local stoolX = (counter[1] + counter[3]) / 2
local stool = { x = stoolX, y = counter[4] + Plan.BAR_STOOL_SET, z = zL + Plan.BAR_SEAT_Z, lx = 0, ly = -1 }
local counterTop = { counter[1], counter[2], counter[3], counter[4], zL + Plan.COUNTER_Z }
-- the foot rail in front of the counter and the stool's own seat: lower than the counter
local footRail = { counter[1], counter[4], counter[3], counter[4] + 0.2, zL + Plan.FOOTREST_Z }
local seatTop = { stoolX - 0.8, stool.y - 0.8, stoolX + 0.8, stool.y + 0.8, stool.z }

-- ---------------------------------------------------------------- tests
-- a player's one-item tray as FoodBus.Delivered gives it: the basket and its kitchen classes
local function trayFor(basket)
	return { items = FoodRules.classes(basket, MenuData.items, T), payload = { basket = basket } }
end
local function noPick(): string
	error("a player's tray picks no cut")
end

test(
	"trayOf: the champagne tower comes out of the basket and is counted; the rest lays by FoodRules.layPieces",
	function()
		local drink
		for _, item in MenuData.items do
			if item.key ~= TW.Item and T.KitchenClass[item.class] == "Drink" then
				drink = item.key
				break
			end
		end
		truthy(drink, "a drink on the menu")
		local tray = trayFor({ [TW.Item] = 1, [drink :: string] = 3 })
		local rest, towers = BarRules.trayOf(tray, TW.Item)
		eq(towers, 1, "the tower counted apart")
		local food = { items = { Plate = 1 }, payload = tray.payload }
		eq(select(2, BarRules.trayOf(food, TW.Item)), 0, "the food lane cannot deliver the same tower")
		eq(tray.payload.basket[TW.Item], 1, "the delivered tray untouched")
		eq(rest.payload.basket[TW.Item], nil, "no tower in the basket laid")
		local pieces, refill, unknown = FoodRules.layPieces(rest, MenuData.items, Kit, false, noPick)
		eq(#unknown, 0, "every item has its rule")
		eq(refill, false, "no refill")
		eq(#pieces, math.ceil(3 / T.GlassesPerBottle) + 3, "the drink's bottle and glasses, nothing for the tower")
		local buyer = 42
		BarRules.markOwner(pieces, A.Owner, buyer)
		local held = {}
		for _, piece in pieces do
			eq(piece.attrs[A.Owner], buyer, "owner on every planned piece")
			table.insert(held, {
				item = piece.attrs[A.FoodItem],
				kind = piece.attrs[A.FoodKind],
				owner = piece.attrs[A.Owner],
				finished = false,
			})
		end
		local cfg = { free = { [EatNames.KIND.Bottle] = true }, per = {} }
		local mine, total = TableHolds.count(held, buyer, cfg)
		eq(total, 3, "glasses count once each")
		eq(mine, total, "unfinished items count for buyer")
		eq(TableHolds.count(held, buyer + 1, cfg), 0, "other diner")
		for _, piece in pieces do
			eq(piece.attrs[A.FoodItem], drink, "each piece names its item")
			truthy(piece.attrs[A.FoodKind], "each piece has its FoodKind")
		end
	end
)

test("trayOf: a tray with no tower is laid as it came; an NPC party's tray (no basket) brings none", function()
	local tray = trayFor({})
	local rest, towers = BarRules.trayOf(tray, TW.Item)
	eq(rest, tray, "the same tray")
	eq(towers, 0, "no tower")
	local party = { items = { Drink = 2 } }
	rest, towers = BarRules.trayOf(party, TW.Item)
	eq(rest, party, "the party's tray")
	eq(towers, 0, "a party's tray brings no tower")
end)

test("layPieces: every menu item but the tower has a laying rule at a seat (a refill only refills)", function()
	for _, item in MenuData.items do
		if item.key ~= TW.Item then
			local _, refill, unknown =
				FoodRules.layPieces(trayFor({ [item.key] = 1 }), MenuData.items, Kit, false, noPick)
			eq(#unknown, 0, item.key .. " has a rule")
			eq(refill, item.refill == true, item.key .. "'s refill")
		end
	end
end)

test(
	"spots: a low table a little over the seat counts; nothing above the seat's top, or past Reach, is none",
	function()
		local seat = { x = 0, y = 0, z = Plan.SEAT_Z, lx = 1, ly = 0 }
		local low = { 2, -1, 5, 1, Plan.LOUNGE_TABLE_H }
		local spot = BarRules.spots(seat, { 0.1 }, caster({ low }, seat.z + L.Over), {}, L)[1]
		truthy(spot, "a place on the low table")
		near(spot.z, Plan.LOUNGE_TABLE_H, "on its top")
		local rug = { 0, -3, 6, 3, 0.05 }
		eq(BarRules.spots(seat, { 0.1 }, caster({ rug }, seat.z + L.Over), {}, L)[1], false, "a rug is no top")
		local far = { L.Reach + 1, -1, L.Reach + 4, 1, Plan.SEAT_Z + 1 }
		eq(
			BarRules.spots(seat, { 0.1 }, caster({ far }, seat.z + L.Over), {}, L)[1],
			false,
			"a table past Reach is none"
		)
	end
)

test("spots: past the counter's front by the item's width, side by side, clear of what stands there", function()
	local cast = caster({ counterTop, footRail, seatTop }, stool.z + L.Over)
	local r = 0.1
	local taken = {}
	local spots = BarRules.spots(stool, { r, r, r }, cast, taken, L)
	for i, s in spots do
		truthy(s, "spot " .. i)
		near(s.z, counterTop[5], "on the counter's top")
		truthy(s.y <= counter[4] - r and s.y >= counter[2] + r, "inside the counter's depth")
		near(s.y, spots[1].y, "a row across the stool")
		near(s.yaw % 360, Plan.FACE_S, "turned as the sitter faces")
	end
	near(spots[1].x, stoolX, "the first in front of the stool")
	truthy(math.abs(spots[2].x - spots[3].x) >= 4 * r - 1e-6, "either side of it")
	eq(#taken, 3, "each place taken")
	-- one more past them: it takes another slot
	local again = BarRules.spots(stool, { r }, cast, taken, L)
	truthy(again[1], "a fourth fits")
	for i = 1, 3 do
		truthy((again[1].x - spots[i].x) ^ 2 + (again[1].y - spots[i].y) ^ 2 >= (2 * r) ^ 2 - 1e-9, "clear of " .. i)
	end
end)

test("spots: a seat with no top in front gets false for every piece (SeatServe.lay's to place)", function()
	local seat = { x = 0, y = 0, z = Plan.SEAT_Z, lx = 0, ly = 1 }
	local spots = BarRules.spots(seat, { 0.1, 0.2 }, caster({}, seat.z + L.Over), {}, L)
	eq(spots[1], false, "no top")
	eq(spots[2], false, "no top for the second either")
end)

-- a U booth's corner seat facing north, its table off to its right (east) and ahead: nothing straight ahead (the
-- table's west edge a stud east of the seat, its south edge an arm's depth ahead)
local corner = { x = 0, y = 0, z = Plan.SEAT_Z, lx = 0, ly = 1 }
local h = Plan.BOOTH_TABLE_HALF
local cx, cy = h + 1, h + Plan.BOOTH_ARM
local boothTop = Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T
local function onRect(s, r, radius: number): boolean
	return s.x - radius >= r[1] - 1e-9
		and s.x + radius <= r[3] + 1e-9
		and s.y - radius >= r[2] - 1e-9
		and s.y + radius <= r[4] + 1e-9
end

test("spots: a corner seat with nothing straight ahead turns to its table; the pieces stand wholly on it", function()
	local tableTop = { cx - h, cy - h, cx + h, cy + h, boothTop, true }
	local radii = { 0.25, 0.15, 0.15 }
	local spots = BarRules.spots(corner, radii, caster({ tableTop }, corner.z + L.Over), {}, L)
	for i, s in spots do
		truthy(s, "spot " .. i)
		near(s.z, boothTop, "on the table's top")
		truthy(onRect(s, tableTop, radii[i]), "spot " .. i .. " wholly on the table")
		truthy(math.abs(s.yaw - BarRules.yawOf(corner.lx, corner.ly)) > 1e-6, "turned from the facing toward the table")
	end
end)

test(
	"spots: of the ways turned, the seat's own table before a nearer, higher rail's cap that takes the item",
	function()
		local tableTop = { cx - h, cy - h, cx + h, cy + h, boothTop, true }
		local r = 0.25
		-- a glass rail at the seat's left (west), nearer than the table's corner and higher, its cap as wide as the item
		local rail = { -0.8, 0.3, -0.8 + 2 * r, L.Reach, corner.z + L.Over - 0.1 }
		local spot = BarRules.spots(corner, { r }, caster({ tableTop, rail }, corner.z + L.Over), {}, L)[1]
		truthy(spot, "a place")
		near(spot.z, boothTop, "on the table, not the rail")
	end
)

test(
	"spots: of the ways turned onto no top of the seat's own, a nearer rail's cap too narrow for the item is none",
	function()
		local tableTop = { cx - h, cy - h, cx + h, cy + h, boothTop }
		local r = 0.25
		local rail = { -0.8, 0.3, -0.8 + r, L.Reach, corner.z + L.Over - 0.1 }
		local spot = BarRules.spots(corner, { r }, caster({ tableTop, rail }, corner.z + L.Over), {}, L)[1]
		truthy(spot, "a place")
		near(spot.z, boothTop, "on the table, not the rail")
	end
)

test("spots: on a profiled top (a field over its edge band) the pieces stand on the field", function()
	local band = 0.3
	local edge = { cx - h, cy - h, cx + h, cy + h, boothTop - 0.04, true }
	local field = { cx - h + band, cy - h + band, cx + h - band, cy + h - band, boothTop, true }
	local radii = { 0.25, 0.15 }
	local spots = BarRules.spots(corner, radii, caster({ edge, field }, corner.z + L.Over), {}, L)
	for i, s in spots do
		truthy(s, "spot " .. i)
		near(s.z, boothTop, "on the field's height")
		truthy(onRect(s, field, radii[i]), "spot " .. i .. " wholly on the field")
	end
end)

test(
	"spots: past the first thing above the seat, what stands beyond (a chair's arm across the table) is no top",
	function()
		local seat = { x = 0, y = 0, z = Plan.SEAT_Z, lx = 1, ly = 0 }
		local low = { 2, -1, 4, 1, Plan.LOUNGE_TABLE_H }
		local arm = { 5, -1, 5.5, 1, Plan.SEAT_Z + 0.6 }
		local spot = BarRules.spots(seat, { 0.1 }, caster({ low, arm }, seat.z + L.Over), {}, L)[1]
		truthy(spot, "a place")
		near(spot.z, Plan.LOUNGE_TABLE_H, "on the low table, not the higher arm past it")
	end
)

test("yaw: a facing's plan yaw is the build's FACE_* convention", function()
	near(BarRules.yawOf(0, 1), Plan.FACE_N, "north")
	near(BarRules.yawOf(-1, 0), Plan.FACE_W, "west")
	near(BarRules.yawOf(0, -1) % 360, Plan.FACE_S, "south")
	near(BarRules.yawOf(1, 0) % 360, Plan.FACE_E, "east")
end)

test("tower: tiers of n x n coupes, top first, each tier a coupe's height up on the rims, on the tray", function()
	local t = BarRules.tower(C, TW.Tiers, TW.Gap)
	local want = 0
	for n = 1, TW.Tiers do
		want += n * n
	end
	eq(#t.coupes, want, "coupes")
	local h = C.FootH + C.StemH + C.BowlH
	near(t.coupes[1].z, (TW.Tiers - 1) * h, "the top one first")
	near(t.coupes[1].x, 0, "centred")
	near(t.coupes[#t.coupes].z, 0, "the foot tier on the tray")
	-- no two coupes in a tier closer than a bowl's width plus the gap; every coupe on the tray
	for i, a in t.coupes do
		truthy(math.sqrt(a.x ^ 2 + a.y ^ 2) + C.BowlR <= t.trayR + 1e-9, "coupe " .. i .. " over the tray")
		for j = i + 1, #t.coupes do
			local b = t.coupes[j]
			if math.abs(a.z - b.z) < 1e-9 then
				truthy(math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) >= 2 * C.BowlR + TW.Gap - 1e-9, "rims apart")
			end
		end
	end
	near(t.height, TW.Tiers * h, "its height")
	-- its footprint is Kit's (the Build keeps a VIP booth table's props off it), and a VIP booth's table takes it
	near(t.trayR + TW.Tray.Margin + TW.Tray.Rim, TW.Footprint, "Kit.Bars.Tower.Footprint: the tray's rim")
	truthy(TW.Footprint <= Plan.BOOTH_TABLE_HALF, "on a VIP booth's table")
end)

-- ---------------------------------------------------------------- chunkIndex
test("chunkIndex stops at the zone's Folder", function()
	eq(BarRules.chunkIndex({ true, true, false, true }), 2, "the Models up to the Folder")
	eq(BarRules.chunkIndex({ true, false, true }), 1, "its chunk only")
	eq(BarRules.chunkIndex({ false, true }), nil, "a seat straight in a Folder has no chunk")
	eq(BarRules.chunkIndex({}), nil, "no ancestors")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
