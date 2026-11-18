-- Offline tests for an NPC diner's bite and sip (NpcBite, brief 72 item 17) on stand-in seams. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/npc_bite.luau
-- The values are the tests' own (not Kit's). It prints one line per test and ends with the totals; it exits with an
-- error when a test fails. Each test's name says the failure it catches.
local NpcBite = require("../NpcBite")
local Interact = require("../../../ReplicatedStorage/DalbitFood/Interact")
local Rules = require("../../../ReplicatedStorage/DalbitFood/FoodActRules")
local Hand = require("../../../ReplicatedStorage/DalbitFood/Hand")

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
local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local NONE = table.freeze({})
local LEVELS = { "full", "half", "little", "empty" }
local NAMES = {
	Level = "Level",
	Fill = "Fill",
	Recipe = "Recipe",
	Item = "Item",
	Kept = "Kept",
	Piece = "Piece",
	Glass = "Glass",
	Rice = "Rice",
}
local VALUES = {
	Levels = LEVELS,
	Bites = { Default = 2, Rice = 5 },
	Sips = { BeerGlass = 3, WaterCup = 2, Default = 1 },
	Portions = { Dish = { Banchan = 6, Stew = 8 } },
	Reach = 10,
	WaterItem = "Water",
	WaterSips = "WaterCup",
}
local KINDS = { Bite = "bite", Sip = "sip" }
local SEAT, DINER = { name = "seat" }, { name = "diner" }

-- a world of entries: { id, kind, attrs, held, own, distance, left (portions of a shared dish) }
local function world(entries: { any })
	local w = { entries = entries, taken = {}, writes = {}, removed = {}, said = {}, noTable = false }
	local function candidates(_seat: any): { NpcBite.Candidate }?
		if w.noTable then
			return nil
		end
		local out = {}
		for _, e in w.entries do
			if e.gone ~= true then
				table.insert(out, {
					entry = e,
					id = e.id,
					kind = e.kind,
					held = e.held == true,
					own = e.own == true,
					distance = e.distance,
					attrs = e.attrs,
				})
			end
		end
		return out
	end
	local seams: NpcBite.Seams = {
		candidates = candidates,
		takePortion = function(dish: any): boolean
			if dish.left <= 0 then
				return false
			end
			dish.left -= 1
			table.insert(w.taken, dish.id)
			return true
		end,
		portionsLeft = function(dish: any): number?
			return dish.left
		end,
		write = function(entry: any, attrs: { [string]: any })
			table.insert(w.writes, { id = entry.id, attrs = attrs })
			for k, v in attrs do
				entry.attrs[k] = if v == NONE then nil else v
			end
		end,
		remove = function(entry: any)
			entry.gone = true
			table.insert(w.removed, entry.id)
		end,
	}
	w.run = NpcBite.new({
		Rules = Rules,
		Interact = Interact,
		Hand = Hand,
		names = NAMES,
		values = VALUES,
		kinds = KINDS,
		stewKind = "Stew",
		none = NONE,
		seams = seams,
		say = function(message: string)
			table.insert(w.said, message)
		end,
	})
	return w
end
local function dish(id: string, distance: number, left: number, extra: any?): any
	local e = { id = id, kind = "Banchan", distance = distance, left = left, attrs = {} }
	for k, v in (extra or {}) :: any do
		e[k] = v
	end
	return e
end
local function glass(id: string, fill: number?, extra: any?): any
	local e = { id = id, kind = "Glass", distance = 2, attrs = { Fill = fill, Recipe = "BeerGlass", Item = "Beer" } }
	for k, v in (extra or {}) :: any do
		e[k] = v
	end
	return e
end

-- ---------------------------------------------------------------- the choice
local function cand(id: string, distance: number, own: boolean?, held: boolean?): NpcBite.Candidate
	return {
		entry = id,
		id = id,
		kind = "Banchan",
		held = held == true,
		own = own == true,
		distance = distance,
		attrs = {},
	}
end
local function any(_c: NpcBite.Candidate): boolean
	return true
end

test("choose: a dish at the diner's own place beats a nearer shared one (own place first)", function()
	local pick = NpcBite.choose({ cand("near", 1), cand("mine", 5, true) }, 10, any)
	eq(pick and pick.id, "mine", "pick")
end)
test("choose: with no own place the nearest wins, and an equal distance falls to the lower id", function()
	eq((NpcBite.choose({ cand("far", 6), cand("near", 2) }, 10, any) :: any).id, "near", "nearest")
	eq((NpcBite.choose({ cand("b", 3), cand("a", 3) }, 10, any) :: any).id, "a", "tie")
end)
test("choose: a held entry and one past Reach are never chosen", function()
	eq(NpcBite.choose({ cand("held", 1, true, true), cand("far", 11) }, 10, any), nil, "none")
	eq((NpcBite.choose({ cand("held", 1, false, true), cand("edge", 10) }, 10, any) :: any).id, "edge", "at reach")
end)

-- ---------------------------------------------------------------- bites on a shared dish
test(
	"bite: one morsel takes one portion for all its bites, not one per bite (a dish must not empty twice as fast)",
	function()
		local d = dish("d", 3, 6)
		local w = world({ d })
		eq(w.run(DINER, SEAT, "bite"), true, "bite 1")
		eq(w.run(DINER, SEAT, "bite"), true, "bite 2")
		eq(#w.taken, 1, "portions after one morsel (2 bites)")
		eq(w.run(DINER, SEAT, "bite"), true, "bite 3")
		eq(#w.taken, 2, "the next morsel takes its own")
	end
)
test("bite: two diners at one dish each take their own morsel's portion", function()
	local w = world({ dish("d", 3, 6) })
	w.run(DINER, SEAT, "bite")
	w.run({ name = "other" }, SEAT, "bite")
	eq(#w.taken, 2, "one portion each")
end)
test("bite: a dish with no portion left is skipped for one that has some; none left at all is false", function()
	local w = world({ dish("empty", 1, 0), dish("some", 4, 2) })
	eq(w.run(DINER, SEAT, "bite"), true, "bite")
	eq(w.taken[1], "some", "portion from")
	local none = world({ dish("empty", 1, 0) })
	eq(none.run(DINER, SEAT, "bite"), false, "nothing unfinished")
end)
test("bite: the stew pot's morsel is a spoonful, the same one portion a morsel", function()
	local pot = dish("pot", 2, 8, { kind = "Stew" })
	local w = world({ pot })
	w.run(DINER, SEAT, "bite")
	w.run(DINER, SEAT, "bite")
	eq(#w.taken, 1, "one spoonful for two bites")
end)
test("bite: a morsel in progress whose dish was cleared starts a new portion at another dish", function()
	local first, second = dish("first", 1, 6), dish("second", 5, 6)
	local w = world({ first, second })
	w.run(DINER, SEAT, "bite")
	first.gone = true
	w.run(DINER, SEAT, "bite")
	eq(w.taken[2], "second", "the new morsel's dish")
end)
test("bite: a dish out of Reach is not eaten (false)", function()
	local w = world({ dish("far", 11, 6) })
	eq(w.run(DINER, SEAT, "bite"), false, "out of reach")
	eq(#w.taken, 0, "nothing taken")
end)

-- ---------------------------------------------------------------- whole items
test("bite: a taken piece keeps its bites left on its entry and is gone on the last", function()
	local piece: any = { id = "p", kind = "Piece", distance = 2, attrs = {} }
	local w = world({ piece })
	w.run(DINER, SEAT, "bite")
	eq(piece.attrs.Kept, 1, "one bite left (2 bites a piece)")
	eq(piece.gone, nil, "still there after bite 1")
	w.run(DINER, SEAT, "bite")
	eq(piece.gone, true, "eaten up on the last")
	eq(w.run(DINER, SEAT, "bite"), false, "nothing left")
end)
test("bite: a half-eaten piece resumes from the bites it kept, not from whole", function()
	local piece: any = { id = "p", kind = "Piece", distance = 2, attrs = { Kept = 1 } }
	local w = world({ piece })
	w.run(DINER, SEAT, "bite")
	eq(piece.gone, true, "the last kept bite finishes it")
end)
test("bite: a rice bowl shows its bites by Level and stays, empty, for the servers to clear", function()
	local rice: any = { id = "r", kind = "Rice", distance = 2, attrs = { Level = "full" } }
	local w = world({ rice })
	local want = { "full", "half", "half", "little", "empty" }
	for i = 1, 5 do
		eq(w.run(DINER, SEAT, "bite"), true, "bite " .. i)
		eq(rice.attrs.Level, want[i], "level after bite " .. i)
	end
	eq(rice.attrs.Kept, nil, "no bites kept once empty")
	eq(rice.gone, nil, "the bowl stays")
	eq(w.run(DINER, SEAT, "bite"), false, "an empty bowl is not eaten again")
end)
test("bite: the diner's own plate is eaten before a nearer shared dish", function()
	local piece: any = { id = "p", kind = "Piece", distance = 6, own = true, attrs = {} }
	local w = world({ dish("d", 1, 6), piece })
	w.run(DINER, SEAT, "bite")
	eq(#w.taken, 0, "no shared portion")
	eq(piece.attrs.Kept, 1, "the piece was bitten")
end)

-- ---------------------------------------------------------------- sips
test("sip: a glass goes down its sips to empty by the same steps a player's sip takes", function()
	local g = glass("g", 1)
	local w = world({ g })
	local want = { 2 / 3, 1 / 3, 0 }
	for i = 1, 3 do
		eq(w.run(DINER, SEAT, "sip"), true, "sip " .. i)
		eq(g.attrs.Fill, Interact.sip(i == 1 and 1 or want[i - 1], 3), "fill after sip " .. i)
		eq(g.attrs.Fill, want[i], "fill value " .. i)
	end
	eq(w.run(DINER, SEAT, "sip"), false, "an empty glass is not drunk")
end)
test("sip: a glass with no Fill attribute is full", function()
	local g = glass("g", nil)
	local w = world({ g })
	w.run(DINER, SEAT, "sip")
	eq(g.attrs.Fill, 2 / 3, "from full")
end)
test("sip: a cup of water sips by the water cup's count, not its model's", function()
	local g = glass("g", 1, { attrs = { Fill = 1, Recipe = "BeerGlass", Item = "Water" } })
	local w = world({ g })
	w.run(DINER, SEAT, "sip")
	eq(g.attrs.Fill, 0.5, "two sips a cup")
end)
test("sip: a dish is not drunk and a glass is not eaten", function()
	eq(world({ dish("d", 1, 6) }).run(DINER, SEAT, "sip"), false, "no glass")
	local g = glass("g", 1)
	eq(world({ g }).run(DINER, SEAT, "bite"), false, "no dish")
	eq(g.attrs.Fill, 1, "untouched")
end)
test("sip: a glass held by a diner (a toast) is left alone", function()
	local g = glass("g", 1, { held = true })
	eq(world({ g }).run(DINER, SEAT, "sip"), false, "held")
end)

-- ---------------------------------------------------------------- the edges
test("a seat at no table answers true with nothing written (a party's seat group has no food to take down)", function()
	local w = world({ dish("d", 1, 6) })
	w.noTable = true
	eq(w.run(DINER, SEAT, "bite"), true, "bite")
	eq(w.run(DINER, SEAT, "sip"), true, "sip")
	eq(#w.taken + #w.writes, 0, "no change")
end)
test("a kind that is neither bite nor sip is false and said, never eaten", function()
	local w = world({ dish("d", 1, 6) })
	eq(w.run(DINER, SEAT, "gulp"), false, "unknown kind")
	eq(#w.said, 1, "warned")
	eq(#w.taken, 0, "nothing taken")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
