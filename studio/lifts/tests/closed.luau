-- Offline tests for a closed lift floor (Kit.Lifts.Closed, Kit.Lifts.isClosed): Kit loaded as it is (each floor its
-- Closed list names is closed, no staff TELEPORT chip and not live; every other floor a chip and live) and again with
-- its Closed line set to the lower floor alone in its source, where the floor is never offered (no TELEPORT chip;
-- LiftGeometry.open leaves it out of the live floors, so no passenger or service bank serves it, Lifts.banks) and never
-- landed on (each bank's Dispatch knows no such floor: a hall or car call to it is refused). The food side's gate
-- (LifeFood's Food.closed) reads the same Kit.Lifts.isClosed. Plan.luau and Kit.luau are passed in as source text and
-- loaded in a shim environment (LiftFixture's, as studio/lifts/tests/towerbanks.luau does). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/lifts/tests/closed.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Dispatch = require("../Dispatch")
local LiftGeometry = require("../LiftGeometry")
local LiftFixture = require("./LiftFixture")

local planSrc, kitSrc = ...
assert(planSrc ~= nil and kitSrc ~= nil, "pass Plan.luau and Kit.luau source (see the header)")

-- Kit's source with the lower floor alone closed in place of its Closed list, whatever that list holds
local CLOSED_LINE = "\nKit%.Lifts%.Closed = {[^\n]*}\n"
local CLOSING = "\nKit.Lifts.Closed = { Kit.Lifts.LOWER }\n"
local at, stop = string.find(kitSrc, CLOSED_LINE)
assert(at ~= nil and string.find(kitSrc, CLOSED_LINE, stop) == nil, "Kit holds one Kit.Lifts.Closed line")
local closedSrc = string.sub(kitSrc, 1, at - 1) .. CLOSING .. string.sub(kitSrc, stop + 1)

local today = LiftFixture.new(planSrc, kitSrc)
local closed = LiftFixture.new(planSrc, closedSrc)
local test, eq = today.test, today.eq

-- the floor keys of Kit's Lifts.Floors, lowest first
local function floorsOf(L: any): { string }
	local keys = {}
	for key in L.Floors do
		table.insert(keys, key)
	end
	table.sort(keys, function(a, b)
		return L.Floors[a].z < L.Floors[b].z
	end)
	return keys
end

-- the staff TELEPORT chips' keys (Kit.Atmosphere.Panel.Teleports)
local function chips(kit: any): { [string]: boolean }
	local out = {}
	for _, key in string.split(kit.Atmosphere.Panel.Teleports, ",") do
		out[key] = true
	end
	return out
end

-- a bank's Dispatch on spec's floors, as LiftBanks builds it (a ride of one second between any two)
local function dispatchOf(L: any, spec: LiftGeometry.BankSpec): Dispatch.Dispatcher
	local homes = {}
	for _, car in spec.cars do
		homes[car] = spec.home
	end
	return Dispatch.new({
		floors = spec.floors,
		ride = function(): number
			return 1
		end,
		dwell = L.Dwell,
		doorTime = L.SlideTime,
		reopenLimit = L.ReopenLimit,
		strandTimeout = L.StrandTimeout,
		arrivalLoadMax = L.ArrivalLoadMax,
	}, table.clone(spec.cars), homes)
end

test("Kit as it is: each floor Closed lists is closed, no chip and not live; every other a chip and live", function()
	local L = today.KIT.Lifts
	local keys, offered = floorsOf(L), chips(today.KIT)
	local live = LiftGeometry.open(keys, L.isClosed)
	local shut = 0
	for _, key in keys do
		local listed = table.find(L.Closed, key) ~= nil
		shut += if listed then 1 else 0
		eq(L.isClosed(key), listed, key .. " closed as Kit.Lifts.Closed lists it")
		eq(offered[key] == true, not listed, key .. "'s chip")
		eq(table.find(live, key) ~= nil, not listed, key .. " live")
	end
	eq(shut, #L.Closed, "every Kit.Lifts.Closed entry is a floor")
	eq(#live, #keys - #L.Closed, "the live floors")
end)

test("closed: the floor is never offered: no chip, not live, no bank serves it", function()
	local L = closed.KIT.Lifts
	local key = L.LOWER
	eq(L.isClosed(key), true, "isClosed")
	eq(chips(closed.KIT)[key], nil, "no TELEPORT chip")
	local live = LiftGeometry.open(floorsOf(L), L.isClosed)
	eq(table.find(live, key), nil, "not a live floor")
	eq(#live, #floorsOf(L) - 1, "the others stay live")
	for _, spec in LiftGeometry.banks(closed.PLAN, L, live) do
		eq(table.find(spec.floors, key), nil, spec.name .. " does not serve it")
	end
end)

test("closed: the floor is never landed on: a hall or car call to it is refused", function()
	local L = closed.KIT.Lifts
	local key = L.LOWER
	local live = LiftGeometry.open(floorsOf(L), L.isClosed)
	for _, spec in LiftGeometry.banks(closed.PLAN, L, live) do
		local d = dispatchOf(L, spec)
		eq((pcall(Dispatch.hall, d, key, 1, 0, true)), false, spec.name .. ": a hall call there")
		eq((pcall(Dispatch.car, d, spec.cars[1], key, 0)), false, spec.name .. ": a car call there")
		eq((pcall(Dispatch.summon, d, key, 0)), false, spec.name .. ": a summons there")
	end
end)

today.finish()
