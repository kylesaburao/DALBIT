-- Offline tests for the bars' pure rules (BarRules, phase 6b2, decisions 19, 24, 34, 73) with the real Kit.Bars,
-- Kit.Food.Table, MenuData and builder2's FoodRules.layPieces, and a stand-in for the downward cast: plan tops as rects
-- at heights. Run from the repo root with studio/services/ServerScriptService/DalbitBars/tests/run.sh (it makes the
-- stubbed Kit copy first). It prints one line per test and ends with the totals; it exits with an error when a test
-- fails.
local Kit = require("../../../../npc/tests/.kitcheck/Kit")
local BarRules = require("../BarRules")
local FoodRules = require("../../DalbitFood/FoodRules")
local MenuData = require("../../../ReplicatedStorage/DalbitFood/MenuData")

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

-- a cast over plan tops { x0, y0, x1, y1, z }: the highest under `from` (the first surface straight down), else nil
local function caster(tops, from: number)
	return function(x: number, y: number): number?
		local best
		for _, t in tops do
			if x >= t[1] and x <= t[3] and y >= t[2] and y <= t[4] and t[5] <= from and (best == nil or t[5] > best) then
				best = t[5]
			end
		end
		return best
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

test("trayOf: the champagne tower comes out of the basket and is counted; the rest lays by FoodRules.layPieces", function()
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
	eq(tray.payload.basket[TW.Item], 1, "the delivered tray untouched")
	eq(rest.payload.basket[TW.Item], nil, "no tower in the basket laid")
	local pieces, refill, unknown = FoodRules.layPieces(rest, MenuData.items, Kit, false, noPick)
	eq(#unknown, 0, "every item has its rule")
	eq(refill, false, "no refill")
	eq(#pieces, math.ceil(3 / T.GlassesPerBottle) + 3, "the drink's bottle and glasses, nothing for the tower")
	for _, piece in pieces do
		eq(piece.attrs[A.FoodItem], drink, "each piece names its item")
		truthy(piece.attrs[A.FoodKind], "each piece has its FoodKind")
	end
end)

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
			local _, refill, unknown = FoodRules.layPieces(trayFor({ [item.key] = 1 }), MenuData.items, Kit, false,
				noPick)
			eq(#unknown, 0, item.key .. " has a rule")
			eq(refill, item.refill == true, item.key .. "'s refill")
		end
	end
end)

test("top: at a bar stool, the counter (not the foot rail, not the stool's own seat)", function()
	local cast = caster({ counterTop, footRail, seatTop }, stool.z + L.Over)
	local z, d0, d1 = BarRules.top(stool, cast, L)
	near(z, counterTop[5], "the counter's top")
	truthy(d0 >= Plan.BAR_STOOL_SET - L.Step and d0 <= Plan.BAR_STOOL_SET, "its near edge at the counter's front")
	truthy(d1 > d0, "a run along it")
end)

test("top: a low table a little over the seat counts; nothing above the seat's top is none", function()
	local seat = { x = 0, y = 0, z = Plan.SEAT_Z, lx = 1, ly = 0 }
	local low = { 2, -1, 5, 1, Plan.LOUNGE_TABLE_H }
	eq(BarRules.top(seat, caster({ low }, seat.z + L.Over), L), Plan.LOUNGE_TABLE_H, "the low table")
	local rug = { 0, -3, 6, 3, 0.05 }
	eq(BarRules.top(seat, caster({ rug }, seat.z + L.Over), L), nil, "a rug is no top")
	local far = { L.Reach + 1, -1, L.Reach + 4, 1, Plan.SEAT_Z + 1 }
	eq(BarRules.top(seat, caster({ far }, seat.z + L.Over), L), nil, "a table past Reach is none")
end)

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

test("spots: a seat with no top gets false; beside the tablet then, clear of the tablet's own room", function()
	local seat = { x = 0, y = 0, z = Plan.SEAT_Z, lx = 0, ly = 1 }
	local spots = BarRules.spots(seat, { 0.1 }, caster({}, seat.z + L.Over), {}, L)
	eq(spots[1], false, "no top")
	local at = { x = 10, y = 20, z = 3.6, lx = 0, ly = 1 }
	local room = Kit.Food.Models.Tablet.W / 2
	local taken = { { x = at.x, y = at.y, r = room } }
	local b = BarRules.beside(at, { 0.1, 0.1 }, taken, L)
	for i = 1, 2 do
		truthy(b[i], "beside " .. i)
		truthy(math.abs(b[i].x - at.x) >= room + 0.1 - 1e-6, "off the tablet")
		near(b[i].y, at.y, "along the counter")
		near(b[i].z, at.z, "on its top")
	end
end)

test("nearest: a seat with no top in front eats at the nearest top within reach, not one past it", function()
	local E = Kit.Food.Eat
	-- a lounger facing north, its seat top SEAT_Z; a low side table east of it, a taller counter farther west
	local seat = { x = 0, y = 0, z = Plan.SEAT_Z, lx = 0, ly = 1 }
	local side = { 1, -0.5, 2, 0.5, Plan.LOUNGE_TABLE_H }
	local far = { -E.Reach - 2, -1, -E.Reach - 1, 1, Plan.COUNTER_Z }
	local cast = caster({ side, far }, seat.z + L.Over)
	eq(BarRules.top(seat, cast, L), nil, "no top in front")
	local lx, ly = BarRules.nearest(seat, cast, E.Reach, L)
	truthy(lx and lx > 0.9, "toward the side table, east")
	near(lx * lx + ly * ly, 1, "a unit way")
	local turned, wide = table.clone(seat), table.clone(L)
	turned.lx, turned.ly, wide.Reach = lx, ly, E.Reach
	local spot = BarRules.spots(turned, { 0.2 }, cast, {}, wide)[1]
	truthy(spot, "a place on the side table")
	near(spot.z, Plan.LOUNGE_TABLE_H, "on its top")
	truthy(spot.x >= side[1] and spot.x <= side[3], "within it")
	eq(BarRules.nearest(seat, caster({ far }, seat.z + L.Over), E.Reach, L), nil, "nothing within reach: none")
end)

test("tabletKey: a group with a tablet uses its own; one without uses its place's first with one", function()
	local places = {
		Cart_1 = { place = "Cart", tablet = true },
		Cart_Garden = { place = "Cart", tablet = false },
		Cart_Lounge = { place = "Cart", tablet = false },
		GlassBar_1 = { place = "GlassBar", tablet = true },
		GlassBar_Lounge = { place = "GlassBar", tablet = false },
		Lonely = { place = "Umbra", tablet = false },
	}
	eq(BarRules.tabletKey("Cart_1", places), "Cart_1", "its own")
	eq(BarRules.tabletKey("Cart_Garden", places), "Cart_1", "the cart's")
	eq(BarRules.tabletKey("Cart_Lounge", places), "Cart_1", "the cart's")
	eq(BarRules.tabletKey("GlassBar_Lounge", places), "GlassBar_1", "the glass bar's, not the cart's")
	eq(BarRules.tabletKey("Lonely", places), nil, "no tablet in its place")
	eq(BarRules.tabletKey("Nowhere", places), nil, "not a place")
end)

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
	-- a VIP booth's table takes it, tray and all
	truthy(t.trayR + TW.Tray.Margin + TW.Tray.Rim <= Plan.BOOTH_TABLE_HALF, "on a VIP booth's table")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
