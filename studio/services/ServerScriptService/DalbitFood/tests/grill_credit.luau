--!strict
-- Offline test of the CHEF credit a taken piece carries (FoodGrillHand.noteTaken, which a hand's lift and a seated diner's
-- legacy Grill take share): a Done piece counts one grilled note for its actor; a piece taken before it is Done, a side,
-- a strip piece that needs a cut, and a piece nobody placed count none. The grill's numbers are the test's own. Run from
-- the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/grill_credit.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local FoodGrillHand = require("../FoodGrillHand")
local Grill = require("../../../ReplicatedStorage/DalbitFood/Grill")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

local G: Grill.Config = {
	Classes = {
		Thin = { Kind = "meat", Fatty = false, Flip = true, BrowningAt = 4, DoneAt = 10, DoneWindow = 10 },
		Garlic = { Kind = "side", Fatty = false, Flip = false, BrowningAt = 4, DoneAt = 10, DoneWindow = 10 },
	},
	CharDelay = 30,
	BurntDeepen = 20,
	Capacity = { Large = 5 },
	SmokeDone = 0.25,
	SizzleRaw = 0.5,
	SizzleDone = 0.8,
	SizzleBurnt = 0.75,
	NpcReact = { 1, 3 },
	NpcDistractChance = 0.1,
	NpcLateReact = { 1, 2 },
	HelpAfter = 6,
	Strip = { Pieces = 4, BiteMax = 0.4, MinPiece = 0.1, NpcCutAt = 0.5 },
	Flare = { Every = { 100, 140 }, Lasts = 10, Radius = 1, Rate = 2 },
	Dirt = { PerBurnt = 1, SwapAt = 3, RetryAfter = 30 },
}
local m = { Kit = { Food = { Grill = G, Detail = { Attr = {} } } }, Tables = {}, Grill = Grill, TableItems = {} }
local world = {
	now = function(): number
		return 0
	end,
	rng = {},
}
local mirrors = {
	mirrorPlace = function() end,
	mirrorUpdate = function() end,
	forget = function() end,
	log = function(message: string)
		error(message)
	end,
}
local ACTOR = 42

local function setup(): ({ { any } }, { [string]: any })
	local notes: { { any } } = {}
	local hand = FoodGrillHand.new(m, world, mirrors)
	hand.setChef(function(actor: any, grilled: number, burnt: number): boolean
		table.insert(notes, { actor, grilled, burnt })
		return true
	end)
	return notes, hand
end

test("a Done piece taken credits its actor one grilled piece", function()
	local notes, hand = setup()
	local grill = Grill.new("Large", G)
	local piece = Grill.place(grill, "x", "Thin", 0, ACTOR) :: any
	hand.noteTaken(piece, true)
	eq(#notes, 1, "one note")
	eq(notes[1][1], ACTOR, "the actor")
	eq(notes[1][2], 1, "grilled")
	eq(notes[1][3], 0, "burnt")
end)

test("a piece taken before it is Done, a side, or one nobody placed counts none", function()
	local notes, hand = setup()
	local grill = Grill.new("Large", G)
	local thin = Grill.place(grill, "x", "Thin", 0, ACTOR) :: any
	hand.noteTaken(thin, false)
	eq(#notes, 0, "not Done")
	local side = Grill.place(grill, "x", "Garlic", 0, ACTOR) :: any
	hand.noteTaken(side, true)
	eq(#notes, 0, "a side")
	local nobody = Grill.place(grill, "x", "Thin", 0) :: any
	nobody.actor = nil
	hand.noteTaken(nobody, true)
	eq(#notes, 0, "no actor")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
