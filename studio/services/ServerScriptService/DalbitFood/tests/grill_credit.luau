--!strict
-- Offline test of the CHEF credit a taken piece carries (FoodGrillHand.noteTaken, which a hand's lift and a seated diner's
-- legacy Grill take share): a Done piece counts one grilled note for its actor; a piece taken before it is Done, a side,
-- a strip piece that needs a cut, and a piece nobody placed count none. The grill's numbers are the test's own. Run from
-- the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/grill_credit.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local FoodGrill = require("../FoodGrill")
local FoodState = require("../FoodState")
local FoodGrillHand = require("../FoodGrillHand")
local Grill = require("../../../ReplicatedStorage/DalbitFood/Grill")

local Stage = require("./tool_stage")
local Spots = require("../../../ReplicatedStorage/DalbitFood/Spots")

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
		Thin = { Kind = "meat", Fatty = false, BrowningAt = 4, DoneAt = 10, DoneWindow = 10 },
		Garlic = { Kind = "side", Fatty = false, BrowningAt = 4, DoneAt = 10, DoneWindow = 10 },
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
local grate = Grill.new("Large", G)
local clock = 0
local m = {
	Kit = { Food = { Grill = G, Detail = { Attr = {} } } },
	Tables = {
		grillOf = function()
			return grate
		end,
		plane = function()
			return nil
		end,
		partOf = function()
			return nil
		end,
		all = function()
			return { Stage.KEY }
		end,
	},
	Grill = Grill,
	TableItems = {},
}
local world = {
	now = function(): number
		return clock
	end,
	rng = {
		NextNumber = function(_: any, first: number)
			return first
		end,
	},
}
local mirrors = {
	freeAt = function()
		return { x = 0, z = 0 }
	end,
	mirrorPlace = function() end,
	mirrorUpdate = function() end,
	forget = function() end,
	log = function(message: string)
		error(message)
	end,
}
local ACTOR = 42

local function setup(): ({ { any } }, { [string]: any })
	grate = Grill.new("Large", G)
	clock = 0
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

-- The tool entry carries only encoded attributes. A second diner returns it.
local function returnTool(hand: any, piece: Grill.Piece)
	local w = Stage.newWorld(hand)
	local diner = Stage.player("other")
	w.spot("Grill", Spots.KIND.Grill, 0)
	local attrs = Grill.encode(piece)
	attrs.FoodItem = piece.cut
	local entry = w.entry("Piece", "Piece", attrs)
	w.world.pieceOf = function(e: any)
		return Grill.decode(e.attrs)
	end
	eq(w.api.handPick(diner, Stage.KEY, entry.Name), true, "pick")
	eq(Stage.toolsOf(w).grill(diner, Stage.KEY, "Grill", 0.5), true, "land")
end

test("a credited plate serializes settlement before a second diner returns its piece", function()
	local notes, hand = setup()
	local pivot = { Position = {} }
	local env = getfenv(FoodGrill.new)
	local original = env.typeof
	env.typeof = function(v: any)
		return if v == pivot then "CFrame" else typeof(v)
	end
	local snapshot: { [string]: any } = {}
	local grill = FoodGrill.new({
		Kit = {
			Food = {
				Grill = G,
				Table = {},
				Eat = { Piece = "Piece" },
				Models = { Cuts = {}, Plate = { FootH = 0, WellT = 0 } },
				Detail = {
					Attr = {
						Pivot = "Pivot",
						FoodKind = "FoodKind",
						FoodItem = "FoodItem",
						MeatClass = "MeatClass",
						Seed = "Seed",
					},
				},
			},
		},
		Tables = m.Tables,
		Grill = Grill,
		Setting = {
			plateOf = function()
				return {
					GetAttribute = function()
						return pivot
					end,
				}
			end,
		},
		TableItems = {
			add = function(_: any, _recipe: any, _at: any, attrs: { [string]: any })
				snapshot = attrs
				return {}
			end,
			seat = function() end,
			pivot = function()
				return pivot
			end,
		},
	}, {
		now = world.now,
		rng = {
			NextNumber = function()
				return 0
			end,
		},
		tableFolder = function()
			return {}
		end,
		menuItem = function()
			return { meat = "Thin" }
		end,
		planOf = function()
			return 0, 0, 0
		end,
	}, FoodState.new())
	grill.setChef(function(actor: any, grilled: number, burnt: number)
		table.insert(notes, { actor, grilled, burnt })
		return true
	end)
	local piece = assert(Grill.place(grate, "Brisket", "Thin", 0, ACTOR))
	clock = G.Classes.Thin.DoneAt
	grill.takeCredited(Stage.KEY, piece.id, {})
	env.typeof = original
	returnTool(hand, assert(Grill.decode(snapshot)))
	hand.lift(Stage.KEY, grate.pieces[1].id, ACTOR)
	eq(#notes, 1, "plate credit carried")
end)

test("one Done piece through successive Tool returns credits the original actor once", function()
	local notes, hand = setup()
	assert(Grill.place(grate, "Brisket", "Thin", 0, ACTOR))
	clock = G.Classes.Thin.DoneAt
	for _ = 1, 2 do
		returnTool(hand, hand.lift(Stage.KEY, grate.pieces[1].id, ACTOR))
	end
	hand.lift(Stage.KEY, grate.pieces[1].id, ACTOR)
	eq(#notes, 1, "single credit")
	eq(notes[1][1], ACTOR, "first actor")
	local second = assert(Grill.place(grate, "Brisket", "Thin", 0, ACTOR))
	hand.lift(Stage.KEY, second.id, ACTOR)
	eq(#notes, 2, "another piece")
end)

test("burn and grate dirt settle independently through the tool", function()
	local notes, hand = setup()
	assert(Grill.place(grate, "Brisket", "Thin", 0, ACTOR))
	clock = Grill.times("Thin", G).burnt
	for _ = 1, 2 do
		hand.step(clock)
		returnTool(hand, hand.lift(Stage.KEY, grate.pieces[1].id, ACTOR))
	end
	eq(grate.dirt, G.Dirt.PerBurnt, "one burn")
	eq(#notes, 1, "one penalty")
end)

test("cuts inherit settlement but a legacy piece has no markers", function()
	local notes, hand = setup()
	local strip = assert(Grill.placeStrip(grate, "Brisket", "Thin", 0, ACTOR))
	clock = G.Classes.Thin.DoneAt
	returnTool(hand, hand.lift(Stage.KEY, strip.id, ACTOR))
	local other = assert(Grill.cut(grate, grate.pieces[1].id, 0.5, clock, ACTOR))
	hand.lift(Stage.KEY, other.id, ACTOR)
	eq(#notes, 1, "split after credit")
	local old =
		assert(Grill.decode({ [Grill.ATTR.Class] = "Thin", [Grill.ATTR.Since] = 0, [Grill.ATTR.Actor] = ACTOR }))
	hand.noteTaken(old, true)
	eq(#notes, 2, "unsettled legacy")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
