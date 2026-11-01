--!strict
-- Offline tests for the held utensil's parts (ServerScriptService/DalbitFood/HeldUtensil.luau): the model follows the
-- Utensil, a spoon for a spoonful (the MOONLIGHT lounge-booth run: a held spoonful's Utensil read Spoon while its model
-- held two Chopstick parts). Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/held_utensil.luau
-- The values are the tests' own (not Kit's). Exits with an error when a test fails.
local EatNames = require("../EatNames")
local HeldUtensil = require("../HeldUtensil")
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
local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local PART, U = EatNames.PART, Hand.UTENSIL
local CHOP = { L = 1, W = 0.1, Gap = 0.2, Finish = { "Wood", "Brown" } }
local SPOON = { L = 0.8, W = 0.05, Gap = 0, Finish = { "Metal", "Grey" } }
local TONGS = { L = 1.4, W = 0.12, Gap = 0.3, Finish = { "Metal", "Grey" } }
local BOWL = { BowlR = 0.2, BowlT = 0.05 }
local function sizes(wired: boolean): HeldUtensil.Sizes
	return {
		chopsticks = CHOP,
		tools = { [U.Spoon] = SPOON, [U.Tongs] = TONGS },
		bowl = BOWL,
		names = if wired then { Spoon = U.Spoon, Tongs = U.Tongs } else nil,
	}
end

test("the spoon is one handle with the table spoon's bowl at its tip, its own size and finish", function()
	local s = HeldUtensil.shape(U.Spoon, sizes(true))
	eq(#s.sticks, 1, "one handle")
	eq(s.sticks[1].name, PART.SpoonHandle)
	eq(s.sticks[1].across, 0, "on the centre line")
	eq(s.length, SPOON.L)
	eq(s.width, SPOON.W)
	eq(s.finish, SPOON.Finish)
	local bowl = assert(s.bowl, "a bowl")
	eq(bowl.name, PART.SpoonBowl)
	eq(bowl.radius, BOWL.BowlR)
	eq(bowl.thickness, BOWL.BowlT)
end)

test("the chopsticks are a pair Gap apart; nil, an unknown utensil and the scissors are the chopsticks too", function()
	local NONE = "none" -- the case with no utensil at all (nil)
	for _, name in { U.Chopsticks, NONE, "Ladle", U.Scissors } do
		local utensil: string? = if name == NONE then nil else name
		local s = HeldUtensil.shape(utensil, sizes(true))
		local what = name
		eq(#s.sticks, 2, what .. ": a pair")
		eq(s.sticks[1].name, PART.Chopstick, what)
		eq(s.sticks[2].name, PART.Chopstick, what)
		eq(s.sticks[2].across - s.sticks[1].across, CHOP.Gap, what .. ": Gap apart")
		eq(s.length, CHOP.L, what)
		eq(s.bowl, nil, what .. ": no bowl")
	end
end)

test("the tongs are a pair named for the tongs, at their own size", function()
	local s = HeldUtensil.shape(U.Tongs, sizes(true))
	eq(#s.sticks, 2)
	eq(s.sticks[1].name, PART.Tong)
	eq(s.sticks[2].across - s.sticks[1].across, TONGS.Gap)
	eq(s.length, TONGS.L)
	eq(s.bowl, nil)
end)

test("with the hand not wired (no utensil names) a tool's row is still its size, as a pair", function()
	local s = HeldUtensil.shape(U.Spoon, sizes(false))
	eq(#s.sticks, 2)
	eq(s.length, SPOON.L)
	eq(s.bowl, nil)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("held_utensil: " .. table.concat(failed, "; "))
end
