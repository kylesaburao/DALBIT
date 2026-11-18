--!strict
-- Offline tests for a bite's moment (ServerScriptService/DalbitFood/EatMoments.luau) over stand-in deps: only a
-- player's bite with an ActInfo says anything; the first bite of a PERFECT meat piece (or of a wrap holding one) pays
-- once with the meal's id and never again for its other bites, a grill side never pays, the meal's cap and a missing meal
-- stop the pay but not the word, a new classic wrap is the bite's moment, and the reaction the others hear follows Kit's
-- order (Burnt, hot, PERFECT). Values come from the real Kit. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/eat_moments.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../../../build/Plan"))
local EatDepthNames = require("../../../ReplicatedStorage/DalbitFood/EatDepthNames")
local EatMoments = require("../EatMoments")
local Hand = require("../../../ReplicatedStorage/DalbitFood/Hand")

local React, GRADE, MOMENT = Kit.Food.Eat.React, EatDepthNames.GRADE, EatDepthNames.MOMENT
local POINTS = Kit.Profile.Earn.Perfect

local passed, failed = 0, {} :: { string }
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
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

type Harness = {
	moments: EatMoments.EatMoments,
	grants: { { any } },
	fired: { { any } },
	noted: { number },
	suffixes: { string? },
	wrapNew: { value: boolean },
}

local PLAYER, NPC = { UserId = 1 }, { UserId = 0 }
local CHAR = { name = "char" }

-- the moments over stand-ins: notePerfect hands out the suffixes in order (nil entries: the cap), the wrap is new when
-- wrapNew.value says so
local function harness(suffixes: { string? }): Harness
	local grants: { { any } }, fired: { { any } }, noted: { number } = {}, {}, {}
	local wrapNew = { value = false }
	local nextSuffix = 0
	local moments = EatMoments.new({
		react = {
			ByKind = React.ByKind,
			Order = React.Order,
			Clips = React.Clips,
			Sounds = React.Sounds,
			Word = Kit.Food.Eat.Word.Text,
		},
		perfectPoints = POINTS,
		playerOf = function(char: any): any
			return if char == CHAR then PLAYER else nil
		end,
		notePerfect = function(_player: any): string?
			nextSuffix += 1
			table.insert(noted, nextSuffix)
			return suffixes[nextSuffix]
		end,
		grant = function(player: any, id: string, points: number): boolean
			table.insert(grants, { player, id, points })
			return true
		end,
		newWrap = function(_player: any, _info: any): boolean
			return wrapNew.value
		end,
		fire = function(char: any, moment: any)
			table.insert(fired, { char, moment })
		end,
	})
	return { moments = moments, grants = grants, fired = fired, noted = noted, suffixes = suffixes, wrapNew = wrapNew }
end

-- an ActInfo from its fields (the kinds and grades are the real names, not the declared string)
local function info(fields: any): any
	return fields
end

local function piece(grade: string, first: boolean?, hot: boolean?): any
	return { kind = Hand.ITEM.Piece, grade = grade, first = first ~= false, hot = hot == true }
end

test("a PERFECT piece's first bite pays once with the meal's id and says Perfect with a Nod", function()
	-- catches a pay that is lost, paid twice or paid without the meal's id, and a word with no reaction
	local h = harness({ "t1:1:0:1" })
	h.moments.onAct(CHAR, "bite", "Samgyeopsal", piece(GRADE.Perfect))
	eq(#h.grants, 1, "one grant")
	eq(h.grants[1][2], EatDepthNames.GRANT.Perfect .. "t1:1:0:1", "its id")
	eq(h.grants[1][3], POINTS, "its points")
	eq(h.fired[1][1], CHAR, "the eater")
	eq(h.fired[1][2].kind, MOMENT.Perfect, "kind")
	eq(h.fired[1][2].reaction, "Nod", "reaction")
end)

test("the piece's other bites pay nothing and are plain bites", function()
	-- catches a pay per bite (a piece is two bites), which would break the cap's meaning of ten pieces
	local h = harness({ "x" })
	h.moments.onAct(CHAR, "bite", "Samgyeopsal", piece(GRADE.Perfect, false))
	eq(#h.grants, 0, "no grant")
	eq(#h.noted, 0, "the meal is not asked")
	eq(h.fired[1][2].kind, MOMENT.Bite, "kind")
end)

test("a Done, Under or Burnt piece pays nothing", function()
	-- catches a pay for the old done-piece meaning of perfect (item 22 keeps it apart)
	local h = harness({ "x", "y", "z" })
	for _, grade in { GRADE.Done, GRADE.Under, GRADE.Burnt } do
		h.moments.onAct(CHAR, "bite", "Samgyeopsal", piece(grade))
	end
	eq(#h.grants, 0, "no grants")
	eq(#h.fired, 3, "each bite still has its moment")
end)

test("only meat pieces pay: a side graded Perfect, or a morsel, does not", function()
	-- catches a PERFECT pay for a grilled side or banchan (decision 23: meat only)
	local h = harness({ "x", "y" })
	h.moments.onAct(CHAR, "bite", "Garlic", info({ kind = Hand.ITEM.Side, grade = GRADE.Perfect, first = true }))
	h.moments.onAct(CHAR, "bite", "Banchan", info({ kind = Hand.ITEM.Morsel, grade = GRADE.Perfect, first = true }))
	eq(#h.grants, 0, "no grants")
	eq(h.fired[1][2].kind, MOMENT.Bite, "side is a bite")
end)

test("a wrap holding a PERFECT piece pays its eater once, on its first bite", function()
	-- catches a wrap that loses its PERFECT piece, or pays on each of its bites
	local h = harness({ "m:1" })
	h.moments.onAct(CHAR, "bite", "Wrap", info({ kind = Hand.ITEM.Wrap, first = true, perfect = true }))
	h.moments.onAct(CHAR, "bite", "Wrap", info({ kind = Hand.ITEM.Wrap, first = false, perfect = true }))
	eq(#h.grants, 1, "one grant")
	eq(h.fired[1][2].kind, MOMENT.Perfect, "first bite")
	eq(h.fired[2][2].kind, MOMENT.Bite, "second bite")
end)

test("at the meal's cap or with no meal the word shows and nothing is paid", function()
	-- catches a cap that also hides the word, or a pay with no meal id
	local h = harness({ nil })
	h.moments.onAct(CHAR, "bite", "Samgyeopsal", piece(GRADE.Perfect))
	eq(#h.noted, 1, "the meal was asked")
	eq(#h.grants, 0, "no grant")
	eq(h.fired[1][2].kind, MOMENT.Perfect, "kind")
end)

test("a new classic wrap is the bite's moment, and a PERFECT piece in it still pays", function()
	-- catches a new wrap that is named a plain bite, and one that swallows the PERFECT pay
	local h = harness({ "m:1" })
	h.wrapNew.value = true
	h.moments.onAct(CHAR, "bite", "Wrap", info({ kind = Hand.ITEM.Wrap, first = true, perfect = true }))
	eq(h.fired[1][2].kind, MOMENT.NewWrap, "kind")
	eq(h.fired[1][2].reaction, MOMENT.NewWrap, "the Sounds key")
	eq(React.Sounds[MOMENT.NewWrap] ~= nil, true, "that key is in Kit")
	eq(#h.grants, 1, "the PERFECT pay")
end)

test("a sip, or any act with no info, says nothing", function()
	-- catches a BiteMoment for every sip, pick and pour
	local h = harness({})
	h.moments.onAct(CHAR, "sip", "Beer", nil)
	eq(#h.fired, 0, "nothing fired")
end)

test("an NPC diner's bite says nothing and pays nothing", function()
	-- catches the PERFECT word over an NPC, or a grant to a non-player
	local h = harness({ "x" })
	h.moments.onAct(NPC, "bite", "Samgyeopsal", piece(GRADE.Perfect))
	eq(#h.fired, 0, "nothing fired")
	eq(#h.grants, 0, "no grant")
end)

test("the reaction follows Kit's order: Burnt Grimace, hot Huff, PERFECT Nod, else none", function()
	-- catches a reaction order that differs from the eater's own clip (ToolReact), so the others hear another sound
	local cfg = {
		ByKind = React.ByKind,
		Order = React.Order,
		Clips = React.Clips,
		Sounds = React.Sounds,
		Word = Kit.Food.Eat.Word.Text,
	}
	local function of(grade: string?, hot: boolean): string?
		return EatMoments.reactionOf({ kind = Hand.ITEM.Piece, grade = grade, hot = hot }, cfg)
	end
	eq(of(GRADE.Burnt, true), "Grimace", "burnt over hot")
	eq(of(GRADE.Perfect, true), "Huff", "hot over PERFECT")
	eq(of(GRADE.Perfect, false), "Nod", "PERFECT")
	eq(of(GRADE.Done, false), nil, "Done")
	eq(of(nil, false), nil, "no grade")
	eq(EatMoments.reactionOf({ kind = "Unknown" }, cfg), nil, "a kind with no food type")
	eq(EatMoments.reactionOf({}, cfg), nil, "no kind")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
