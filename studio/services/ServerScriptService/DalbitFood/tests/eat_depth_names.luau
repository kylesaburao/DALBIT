--!strict
-- Offline test that brief 74's names tables and Kit blocks load and agree (EatDepthNames, ToolNames.ACT's Dip and Blow,
-- Kit.Food.Eat's Hot, Word, React, Full, Flash, Etiquette, Summary and Hints, Kit.Food.Wraps, Kit.Settings.Hints,
-- Kit.Profile's Perfect and Bond), with the real Kit. Kit comes in as source text with the stubs' host
-- (studio/npc/tests/kitload.luau loads it), Plan straight from studio/build. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/eat_depth_names.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../../../build/Plan"))
local EatDepthNames = require("../../../ReplicatedStorage/DalbitFood/EatDepthNames")
local ToolNames = require("../../../ReplicatedStorage/DalbitFood/ToolNames")
local BiteRules = require("../../../ReplicatedStorage/DalbitFood/BiteRules")
local BondRules = require("../BondRules")

type Classic = { id: string, sauce: string, meats: { string }, extras: { string } }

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

local function valuesOf(names: { [string]: any }): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, value in names do
		set[value] = true
	end
	return set
end

test("the tool acts Dip and Blow exist and nothing feeds", function()
	assert(ToolNames.ACT.Dip == "Dip" and ToolNames.ACT.Blow == "Blow", "Dip or Blow missing")
	assert(rawget(ToolNames.ACT, "Feed") == nil, "a Feed act came back")
	assert(Kit.Food.Tools.Gaps.Dip ~= nil and Kit.Food.Tools.Gaps.Blow ~= nil, "no Gaps for Dip or Blow")
end)

test("the remotes and their classes agree", function()
	for name in valuesOf(EatDepthNames.REMOTE) do
		local class = EatDepthNames.REMOTE_CLASS[name]
		assert(class == "RemoteEvent", name .. ": no class")
	end
end)

test("every classic wrap is made of known tokens and a known sauce", function()
	local tokens, sauces = valuesOf(EatDepthNames.INGREDIENT), valuesOf(EatDepthNames.SAUCE)
	sauces[EatDepthNames.NONE] = true
	assert(#Kit.Food.Wraps.Classics == 20, "the book is not 20 classics")
	for _, row: Classic in Kit.Food.Wraps.Classics do
		assert(sauces[row.sauce] == true, row.id .. ": sauce " .. row.sauce)
		for _, group in { row.meats, row.extras } do
			for _, token: string in group do
				assert(tokens[token] == true, row.id .. ": token " .. token)
			end
		end
	end
	local ing = Kit.Food.Wraps.Ingredients
	for _, group: { [any]: string } in { ing.Items, ing.Sides, ing.Banchan } do
		for _, token in group do
			assert(tokens[token] == true, "ingredient " .. token)
		end
	end
end)

test("the hint ids, their flags and their words agree", function()
	local ids = Kit.Settings.Hints.Ids
	local names = valuesOf(EatDepthNames.HINT)
	assert(#ids == 3, "hint count")
	for _, id in ids do
		assert(names[id] == true, id .. ": not in EatDepthNames.HINT")
		assert(Kit.Settings.Hints.Seen[id] ~= nil, id .. ": no flag")
		assert(Kit.Food.Eat.Hints[id] ~= nil, id .. ": no words")
	end
end)

test("the Kit blocks carry their numbers", function()
	local E, P = Kit.Food.Eat, Kit.Profile
	assert(E.Hot.Seconds > 0 and E.Hot.HoldSeconds > 0, "Hot")
	assert(E.Word.Seconds > 0 and E.Word.Distance > 0 and E.Word.Text ~= nil, "Word")
	assert(E.Full.Bites > 0 and E.Full.GapMax >= E.Full.GapMin, "Full")
	assert(E.Etiquette.RefillSeconds > 0 and E.Flash.Seconds > 0, "Etiquette or Flash")
	assert(E.Summary.CardSeconds > 0 and E.Summary.PageSeconds > 0, "Summary")
	assert(P.Earn.Perfect > 0 and P.Earn.Wrap > 0 and P.Perfect.Cap > 0 and P.Bond.Cap > 0, "Profile")
	assert(
		table.find(P.Counters, "wrapsFound") ~= nil and table.find(P.Client.Tabs, "Wraps") ~= nil,
		"wrapsFound or tab"
	)
end)

test("the stubs of S1 to S4 error until built", function()
	assert(not pcall(BiteRules.hot, { class = "", secs1 = 0, secs2 = 0, frozen = true }, 0, nil, 0), "BiteRules.hot")
	assert(not pcall(BondRules.new), "BondRules.new")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
