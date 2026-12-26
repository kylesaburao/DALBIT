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

local Hand = require("../../../ReplicatedStorage/DalbitFood/Hand")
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

-- Grilling a Tool spends the already adopted slice. Use the real grill codec at both entry boundaries.
local function sideWorld(hand: any)
	local w = Stage.newWorld(hand)
	w.spot("Grill", Spots.KIND.Grill, 0)
	w.spot("Plate", Spots.KIND.Plate, 1)
	local mint = w.world.mintPiece
	w.world.mintPiece = function(c: any, key: string, p: Grill.Piece)
		local entry = mint(c, key, p)
		for k, v in Grill.encode(p) do
			entry.attrs[k] = v
		end
		return entry
	end
	w.world.pieceOf = function(e: any)
		return Grill.decode(e.attrs)
	end
	return w
end

local function roundTrip(recipe: string, cls: string, rawBite: boolean, stow: boolean)
	local notes, hand = setup()
	G.Classes[cls] = table.clone(G.Classes.Garlic)
	local w = sideWorld(hand)
	local diner = Stage.player("other")
	local tools = Stage.toolsOf(w)
	local kimchi = recipe == "Banchan"
	local counted = recipe == "MushroomPlate"
	local dish = w.entry(recipe, if kimchi then "Banchan" else "Side", {
		FoodItem = cls,
		Kimchi = kimchi,
		Pieces = if counted then 3 else nil,
		Level = if counted then nil else "full",
	})
	local before = w.api.portionsLeft(dish)
	assert(w.api.handPick(diner, Stage.KEY, dish.Name))
	eq(Stage.carried(w, diner).kind, Hand.ITEM.Side, "raw side")
	eq(w.api.portionsLeft(dish), before - 1, "pick debit")
	local function land()
		return tools.grill(diner, Stage.KEY, "Grill", nil)
	end
	local function lift()
		w.clock += 2
		assert(w.api.handPick(diner, Stage.KEY, "", tostring(grate.pieces[1].id)))
		eq(Stage.carried(w, diner).kind, Hand.ITEM.Side, "lifted side")
	end
	local first = 0
	w.api.onAct(function(_char: any, _act: string, _item: string?, info: any)
		if info ~= nil and info.first == true then
			first += 1
		end
	end)
	local function bite()
		assert(tools.use(diner))
		if stow then
			local tool = Stage.carried(w, diner).tool
			diner.equipped = nil
			tools.unequip(diner, tool)
			diner.equipped = tool
			assert(tools.equip(diner, tool))
		end
	end
	if rawBite then
		bite()
	end
	local current = Stage.carried(w, diner)
	eq(tools.grill(diner, Stage.KEY, "Missing", nil), false, "stale spot")
	diner.equipped = nil
	eq(land(), false, "stale equipped tool")
	diner.equipped = current.tool
	local cap = grate.cap
	grate.cap = Grill.slotsOf(G, cls) - 1
	eq(land(), false, "full grill")
	eq(#grate.pieces, 0, "nothing placed")
	eq(Stage.carried(w, diner).kind, Hand.ITEM.Side, "retained")
	grate.cap = cap
	assert(land())
	eq(land(), false, "duplicate click")
	eq(#grate.pieces, 1, "one slice")
	eq(grate.pieces[1].cls, cls, "mapped class")
	eq(Grill.state(grate.pieces[1], clock, G), Grill.STATE.Raw, "starts raw")
	clock = Grill.times(cls, G).done
	lift()
	if not rawBite then
		bite()
	end
	eq(diner.BitesLeft, 1, "after bite")
	grate.cap = Grill.slotsOf(G, cls) - 1
	eq(land(), false, "no room for the lifted side")
	eq(diner.BitesLeft, 1, "failed return keeps the bite")
	grate.cap = cap
	assert(land())
	eq(Grill.state(grate.pieces[1], clock, G), Grill.STATE.Done, "retained cooking")
	lift()
	eq(diner.BitesLeft, 1, "frozen return")
	local entry = Stage.carried(w, diner).entry
	assert(tools.putBack(diner, Stage.KEY, "Plate", nil))
	w.clock += 2
	assert(w.api.handPick(diner, Stage.KEY, entry.Name))
	eq(Stage.carried(w, diner).kind, Hand.ITEM.Piece, "plate relift")
	assert(land())
	lift()
	eq(diner.BitesLeft, 1, "plated return")
	eq(diner.scale, 0.5, "trimmed")
	assert(tools.use(diner))
	eq(Stage.carried(w, diner), nil, "finished")
	eq(w.api.portionsLeft(dish), before - 1, "no second debit")
	eq(first, 1, "first-bite event")
	eq(#notes, 0, "no side credit")
end

for recipe, cls in Stage.sideClass do
	for _, raw in { true, false } do
		for _, stow in { true, false } do
			local name = recipe
				.. (if raw then " raw" else " cooked")
				.. (if stow then " after stowing" else " still equipped")
			test(name .. " keeps one debit and one remaining bite through grill and plate", function()
				roundTrip(recipe, cls, raw, stow)
			end)
		end
	end
end

test("an unmapped side cannot be grilled even with a meat class on its entry", function()
	local _, hand = setup()
	local w = sideWorld(hand)
	local diner = Stage.player("other")
	local dish = w.entry("Other", "Side", { Level = "full" })
	assert(w.api.handPick(diner, Stage.KEY, dish.Name))
	local carried = Stage.carried(w, diner)
	carried.entry.attrs.Class = "Thin"
	eq(Stage.toolsOf(w).grill(diner, Stage.KEY, "Grill", nil), false, "unsupported")
	eq(Stage.carried(w, diner), carried, "retained")
	eq(#grate.pieces, 0, "nothing placed")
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
