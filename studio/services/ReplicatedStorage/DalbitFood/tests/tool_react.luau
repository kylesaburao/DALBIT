--!strict
-- Offline tests for the reaction a bite earns (ReplicatedStorage/DalbitFood/ToolReact.luau), with the real
-- Kit.Food.Eat.React and Word. Kit comes in as source text with the stubs' host (studio/npc/tests/kitload.luau loads
-- it), Plan straight from studio/build. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitFood/tests/tool_react.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../../../build/Plan"))
local EatDepthNames = require("../EatDepthNames")
local ToolReact = require("../ToolReact")

local passed, failed = 0, {} :: { string }
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
		return nil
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

local React = Kit.Food.Eat.React
local cfg = {
	ByKind = React.ByKind,
	Order = React.Order,
	Clips = React.Clips,
	Sounds = React.Sounds,
	Word = Kit.Food.Eat.Word.Text,
}
local GRADE = EatDepthNames.GRADE
local NOW = 100
local alone = { others = false }

local function facts(kind: string, grade: string?, hotUntil: number?, left: boolean?): any
	return { kind = kind, item = nil, grade = grade, hotUntil = hotUntil, now = NOW, left = left == true }
end

test("each kind's use gesture and sound come from its food type", function()
	for kind, foodType in React.ByKind do
		local result = ToolReact.of(facts(kind), alone, cfg)
		eq(result.use, React.Clips[foodType].Key, kind .. " use")
		eq(result.sound, React.Sounds[foodType], kind .. " sound")
		eq(result.reaction, nil, kind .. " reaction")
		eq(result.word, nil, kind .. " word")
	end
end)

test("burnt gives Grimace over hot and PERFECT (the order decides)", function()
	local result = ToolReact.of(facts("Piece", GRADE.Burnt, NOW + 1), alone, cfg)
	eq(result.reaction, React.Clips.Grimace.Key, "Grimace")
	eq(result.sound, React.Sounds.Grimace, "its sound")
end)

test("hot gives Huff over PERFECT, and a PERFECT piece eaten hot still shows the word", function()
	local result = ToolReact.of(facts("Piece", GRADE.Perfect, NOW + 1), alone, cfg)
	eq(result.reaction, React.Clips.Huff.Key, "Huff")
	eq(result.word, Kit.Food.Eat.Word.Text, "the word")
end)

test("a hotUntil already past is not hot", function()
	local result = ToolReact.of(facts("Piece", GRADE.Done, NOW), alone, cfg)
	eq(result.reaction, nil, "at the instant")
	eq(ToolReact.of(facts("Piece", GRADE.Done, NOW - 5), alone, cfg).reaction, nil, "past")
end)

test("PERFECT cool gives Nod and the word; Done and Under give neither", function()
	local result = ToolReact.of(facts("Piece", GRADE.Perfect), alone, cfg)
	eq(result.reaction, React.Clips.Nod.Key, "Nod")
	eq(result.sound, React.Sounds.Nod, "its sound")
	eq(result.word, Kit.Food.Eat.Word.Text, "word")
	eq(ToolReact.of(facts("Piece", GRADE.Done), alone, cfg).word, nil, "Done")
	eq(ToolReact.of(facts("Piece", GRADE.Under), alone, cfg).reaction, nil, "Under")
end)

test("a sip with others seated layers Aside; a bite or a sip alone does not", function()
	eq(ToolReact.of(facts("Glass"), { others = true }, cfg).aside, React.Clips.Aside.Key, "sip with company")
	eq(ToolReact.of(facts("Glass"), alone, cfg).aside, nil, "sip alone")
	eq(ToolReact.of(facts("Piece"), { others = true }, cfg).aside, nil, "bite with company")
end)

test("left-handed picks each clip's Left key, for the use, the reaction and the aside", function()
	local result = ToolReact.of(facts("Glass", GRADE.Perfect, NOW + 1, true), { others = true }, cfg)
	eq(result.use, React.Clips.Sip.Left, "use")
	eq(result.reaction, React.Clips.Huff.Left, "reaction")
	eq(result.aside, React.Clips.Aside.Left, "aside")
end)

test("an unknown kind errors instead of guessing", function()
	assert(not pcall(ToolReact.of, facts("NoSuchKind"), alone, cfg), "did not error")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
