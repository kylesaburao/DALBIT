--!strict
-- Offline tests for how an emote or a dance meets the food hand (studio/player/EmoteFood.luau): the StowFood tracker
-- (on while an emote or a dance plays, cleared only when neither does, once per change; brief 37 answers 22 and 87) and
-- the CHEERS TO ALL variant (the real glass when a drink is out and the toast stands, else the empty-hand version;
-- answer 88). Run from the repo root:
--     luau studio/player/tests/emote_food.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. Players are plain
-- tables; the drink kinds and the toast are stand-ins passed in, as Emotes.server passes Hand's and Eat's.
local EmoteFood = require("../EmoteFood")

local passed, failed = 0, {} :: { string }

local function test(name: string, fn: () -> ())
	local ok: boolean, err: unknown = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: unknown, expected: unknown, what: string)
	if actual ~= expected then
		error(what .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
	end
end

-- ---------------------------------------------------------------- the tracker
type Player = { name: string }

-- a tracker over a stand-in effect that logs each change it is told
local function world()
	local w = { log = {} :: { string } }
	local tracker = EmoteFood.tracker(function(player: Player, on: boolean)
		table.insert(w.log, player.name .. (if on then " on" else " off"))
	end)
	return w, tracker
end

local function player(name: string): Player
	return { name = name }
end

test("on is either playing; off only when neither is", function()
	eq(EmoteFood.stowing(false, false), false, "neither")
	eq(EmoteFood.stowing(true, false), true, "an emote")
	eq(EmoteFood.stowing(false, true), true, "a dance")
	eq(EmoteFood.stowing(true, true), true, "both")
end)

test("an emote sets it and its end clears it", function()
	local w, t = world()
	local a = player("a")
	t:emote(a, true)
	eq(t:stows(a), true, "on while the emote plays")
	t:emote(a, false)
	eq(t:stows(a), false, "off after it")
	eq(table.concat(w.log, ","), "a on,a off", "one change each way")
end)

test("a dance sets it and its end clears it", function()
	local w, t = world()
	local a = player("a")
	t:dance(a, true)
	t:dance(a, false)
	eq(table.concat(w.log, ","), "a on,a off", "one change each way")
end)

test("an emote ending under a dance keeps it on", function()
	local w, t = world()
	local a = player("a")
	t:emote(a, true)
	t:dance(a, true)
	t:emote(a, false)
	eq(t:stows(a), true, "the dance still plays")
	t:dance(a, false)
	eq(t:stows(a), false, "neither plays")
	eq(table.concat(w.log, ","), "a on,a off", "no flap in between")
end)

test("a dance ending under an emote keeps it on", function()
	local w, t = world()
	local a = player("a")
	t:dance(a, true)
	t:emote(a, true)
	t:dance(a, false)
	eq(t:stows(a), true, "the emote still plays")
	t:emote(a, false)
	eq(table.concat(w.log, ","), "a on,a off", "no flap in between")
end)

test("repeated reports change nothing", function()
	local w, t = world()
	local a = player("a")
	t:emote(a, true)
	t:emote(a, true)
	t:dance(a, false)
	t:emote(a, false)
	t:emote(a, false)
	eq(table.concat(w.log, ","), "a on,a off", "only the real changes")
end)

test("gone clears both, once, and a new character starts clean", function()
	local w, t = world()
	local a = player("a")
	t:emote(a, true)
	t:dance(a, true)
	t:gone(a)
	eq(t:stows(a), false, "off when gone")
	t:gone(a)
	eq(table.concat(w.log, ","), "a on,a off", "cleared once")
	t:dance(a, true)
	t:dance(a, false)
	eq(t:stows(a), false, "the old emote is forgotten")
	eq(table.concat(w.log, ","), "a on,a off,a on,a off", "a dance alone after gone")
end)

test("players are apart", function()
	local w, t = world()
	local a, b = player("a"), player("b")
	t:emote(a, true)
	t:dance(b, true)
	t:emote(a, false)
	eq(t:stows(b), true, "b still dances")
	eq(table.concat(w.log, ","), "a on,b on,a off", "each their own")
end)

-- ---------------------------------------------------------------- CHEERS TO ALL
local DRINKS = { DrinkA = true, DrinkB = true } -- stand-in kinds: the rule asks whatever isDrink is passed in
local function isDrink(kind: string): boolean
	return DRINKS[kind] == true
end
local function toasting(result: boolean): (() -> boolean, { number })
	local calls = { 0 }
	return function(): boolean
		calls[1] += 1
		return result
	end, calls
end

test("a drink out raises the real glass through the toast", function()
	local toast, calls = toasting(true)
	eq(EmoteFood.cheers("DrinkA", isDrink, toast), true, "the glass")
	eq(calls[1], 1, "the toast ran once")
end)

test("a drink out whose toast is refused falls back to the empty hand", function()
	local toast, calls = toasting(false)
	eq(EmoteFood.cheers("DrinkB", isDrink, toast), false, "the empty hand")
	eq(calls[1], 1, "the toast was tried")
end)

test("no drink out is the empty hand and no toast", function()
	local toast, calls = toasting(true)
	eq(EmoteFood.cheers(nil, isDrink, toast), false, "an empty hand")
	eq(EmoteFood.cheers("Food", isDrink, toast), false, "food in hand")
	eq(EmoteFood.cheers(3, isDrink, toast), false, "not a kind")
	eq(calls[1], 0, "no toast tried")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("emote_food tests failed: " .. table.concat(failed, ", "))
end
