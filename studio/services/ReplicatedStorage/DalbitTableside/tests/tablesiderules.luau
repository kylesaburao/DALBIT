--!strict
-- Offline test of TABLESIDE GRILL's pure rules (DalbitTableside/TablesideRules.luau, TablesideConfig.luau). The grill's
-- numbers are this test's own, and the config is built from a stand-in Kit view, so the expectations do not move when
-- Kit is tuned. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitTableside/tests/tablesiderules.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local Grill = require("../../DalbitFood/Grill")
local TablesideConfig = require("../TablesideConfig")
local TablesideNames = require("../TablesideNames")
local TablesideRules = require("../TablesideRules")

local Chip, Press = TablesideNames.Chip, TablesideNames.Press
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

local GRILL: Grill.Config = {
	Classes = {
		Thin = { Kind = "meat", Fatty = false, Flip = true, BrowningAt = 4, DoneAt = 10, DoneWindow = 10 },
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
	VisitPieces = 2,
	Strip = { Pieces = 4, BiteMax = 0.4, MinPiece = 0.1, NpcCutAt = 0.5 },
	Flare = { Every = { 100, 140 }, Lasts = 10, Radius = 1, Rate = 2 },
	Dirt = { PerBurnt = 1, SwapAt = 3, RetryAfter = 30 },
}
local KIT = {
	Food = {
		Grill = GRILL,
		GrillFor = { Pieces = 2, IdleSeconds = 40, TableGap = 200 },
		Menu = { GrillGap = 7 },
	},
	Npc = { ActTime = { GrillFor = 3 } },
}
local CFG = TablesideConfig.from(KIT)
local DONE_AT = 10 -- Thin's done second: the down side is done from here

test("the config reads Kit's values by name", function()
	eq(CFG.Pieces, KIT.Food.GrillFor.Pieces, "Pieces")
	eq(CFG.IdleSeconds, KIT.Food.GrillFor.IdleSeconds, "IdleSeconds")
	eq(CFG.TableGap, KIT.Food.GrillFor.TableGap, "TableGap")
	eq(CFG.GrillGap, KIT.Food.Menu.GrillGap, "GrillGap")
	eq(CFG.ActSeconds, KIT.Npc.ActTime.GrillFor, "ActSeconds")
	eq(CFG.Grill, GRILL, "the grill's config")
end)

test("a request needs a piece on the grill or a meat plate on the table", function()
	eq((TablesideRules.requestAllowed(0, 0)), false, "empty table")
	local _, why = TablesideRules.requestAllowed(0, 0)
	eq(why, TablesideNames.Reason.NothingToGrill, "the reason")
	eq((TablesideRules.requestAllowed(1, 0)), true, "a piece")
	eq((TablesideRules.requestAllowed(0, 1)), true, "a plate")
end)

test("a press posts, cancels or is refused; the chip follows", function()
	eq(TablesideRules.press(false, 1, 0), Press.Post, "post")
	eq(TablesideRules.press(true, 1, 0), Press.Cancel, "cancel")
	eq(TablesideRules.press(true, 0, 0), Press.Cancel, "cancel even with the grill empty")
	eq(TablesideRules.press(false, 0, 0), Press.Refuse, "refuse")
	eq(TablesideRules.chip(false, 0, 1), Chip.Request, "ask")
	eq(TablesideRules.chip(true, 0, 0), Chip.Asked, "asked")
	eq(TablesideRules.chip(false, 0, 0), Chip.OrderFirst, "order meat first")
end)

test("a visit ends at Pieces taken, a request at IdleSeconds", function()
	eq(TablesideRules.visitDone(CFG.Pieces - 1, CFG), false, "one short")
	eq(TablesideRules.visitDone(CFG.Pieces, CFG), true, "Pieces")
	eq(TablesideRules.idleExpired(100, 100 + CFG.IdleSeconds - 0.1, CFG), false, "just before")
	eq(TablesideRules.idleExpired(100, 100 + CFG.IdleSeconds, CFG), true, "at IdleSeconds")
end)

test("a visit pays at Pieces taken; an unrequested one once per TableGap", function()
	eq(TablesideRules.paysVisit(true, CFG.Pieces - 1, nil, 0, CFG), false, "too few pieces")
	eq(TablesideRules.paysVisit(true, CFG.Pieces, 0, 1, CFG), true, "a requested one always pays")
	eq(TablesideRules.paysVisit(false, CFG.Pieces, nil, 0, CFG), true, "the first unrequested one")
	eq(TablesideRules.paysVisit(false, CFG.Pieces, 50, 50 + CFG.TableGap - 1, CFG), false, "inside the gap")
	eq(TablesideRules.paysVisit(false, CFG.Pieces, 50, 50 + CFG.TableGap, CFG), true, "at the gap")
end)

-- a grill with Thin pieces placed at the given seconds
local function grillWith(...: number): ({ Grill.Piece }, Grill.GrillRecord)
	local grill = Grill.new("Large", GRILL)
	for _, at in { ... } do
		Grill.place(grill, "x", "Thin", at)
	end
	return grill.pieces, grill
end

test("turnPick: the most neglected piece whose other side is raw, any age; none when all are turned", function()
	local pieces, grill = grillWith(0, 3)
	eq(TablesideRules.turnPick(pieces, DONE_AT - 1, CFG), nil, "nothing done yet")
	eq(TablesideRules.turnPick(pieces, DONE_AT + 0.5, CFG), pieces[1].id, "just done: no HelpAfter asked")
	eq(TablesideRules.turnPick(pieces, DONE_AT + 4, CFG), pieces[1].id, "the older one is more neglected")
	Grill.flip(grill, pieces[1].id, DONE_AT + 4)
	eq(TablesideRules.turnPick(pieces, DONE_AT + 4, CFG), pieces[2].id, "the turned one is passed over")
	Grill.flip(grill, pieces[2].id, DONE_AT + 4)
	eq(TablesideRules.turnPick(pieces, DONE_AT + 4, CFG), nil, "all turned")
end)

test("takePick: a done piece, the lowest id; none while cooking or burnt", function()
	local pieces, grill = grillWith(0, 0)
	local first, second = pieces[1], pieces[2]
	eq(TablesideRules.takePick(pieces, DONE_AT + 1, CFG), nil, "only one side done")
	Grill.flip(grill, second.id, DONE_AT)
	Grill.flip(grill, first.id, DONE_AT)
	local both = DONE_AT + DONE_AT + 1
	eq(TablesideRules.takePick(pieces, both, CFG), math.min(first.id, second.id), "the lowest id")
	eq(TablesideRules.takePick(pieces, 10000, CFG), nil, "burnt")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
