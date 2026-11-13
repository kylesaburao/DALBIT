-- Offline tests for a closed lift floor (Kit.Lifts.Closed, Kit.Lifts.isClosed): Kit loaded as it is (no floor closed:
-- every floor is a staff TELEPORT chip and live) and again with the lower floor closed in its source (a stand-in for
-- the move's turn closing the Sky Garden's), where the floor is never offered (no TELEPORT chip; LiftGeometry.open
-- leaves it out of the live floors, so no passenger or service bank serves it, Lifts.banks) and never landed on (each
-- bank's Dispatch knows no such floor: a hall or car call to it is refused). The food side's gate (LifeFood's
-- Food.closed) reads the same Kit.Lifts.isClosed. Plan.luau and Kit.luau are passed in as source text and loaded in a
-- shim environment (LiftFixture's, as studio/lifts/tests/towerbanks.luau does). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/lifts/tests/closed.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Dispatch = require("../Dispatch")
local LiftGeometry = require("../LiftGeometry")
local LiftFixture = require("./LiftFixture")

local planSrc, kitSrc = ...
assert(planSrc ~= nil and kitSrc ~= nil, "pass Plan.luau and Kit.luau source (see the header)")

-- Kit's source with the lower floor closed in place of its empty list
local OPEN = "Kit.Lifts.Closed = {}\n"
local CLOSING = "Kit.Lifts.Closed = { Kit.Lifts.LOWER }\n"
local at = string.find(kitSrc, OPEN, 1, true)
assert(at ~= nil and string.find(kitSrc, OPEN, at + 1, true) == nil, "Kit holds one empty Kit.Lifts.Closed line")
local closedSrc = string.sub(kitSrc, 1, at - 1) .. CLOSING .. string.sub(kitSrc, at + #OPEN)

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

test("today: no floor is closed, every floor is a chip and live", function()
	local L = today.KIT.Lifts
	eq(#L.Closed, 0, "Kit.Lifts.Closed is empty")
	local keys, offered = floorsOf(L), chips(today.KIT)
	for _, key in keys do
		eq(L.isClosed(key), false, key .. " open")
		eq(offered[key], true, key .. "'s chip")
	end
	eq(#LiftGeometry.open(keys, L.isClosed), #keys, "every floor live")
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
