--!strict
-- Offline tests for the retention client's pure parts (GoalsPillRules, GoalsRowText, GoalsInvite). The remote, the tab's
-- drawing and the pill's instances are Roblox glue, not run here. Run from the repo root:
--     luau studio/player/tests/goals_client.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local GoalsConfig = require("../../services/ReplicatedStorage/DalbitGoals/GoalsConfig")
local GoalsInvite = require("../client/GoalsInvite")
local GoalsPillRules = require("../client/GoalsPillRules")
local GoalsRowText = require("../client/GoalsRowText")
local HudNames = require("../client/HudNames")

local passed, failed = 0, 0
local function expect(cond: any, what: string?)
	if not cond then
		error(what or "expectation failed", 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

-- stand-ins for the Kit values the HUD passes
local T: GoalsPillRules.Place = { ScreenMargin = 8, ButtonGap = 8 }

test("hide chip: a glass Secondary chip, not the plateless Tertiary", function()
	expect(GoalsPillRules.HideRole == HudNames.ButtonRole.Secondary, "secondary")
	expect(GoalsPillRules.HideRole ~= HudNames.ButtonRole.Tertiary, "not tertiary")
end)
test("pill: shown whenever it has words (a passing banner or toast never hides it)", function()
	expect(GoalsPillRules.shown("FIRST NIGHT"), "words")
	expect(not GoalsPillRules.shown(""), "no words")
end)
test("pill: centred with no panel, left of an open panel, never past the margin", function()
	local x = GoalsPillRules.centreX(1000, 100, nil, 1, T)
	expect(x == 500, "centred")
	local xp = GoalsPillRules.centreX(1000, 100, 600, 1, T)
	expect(xp < 600 and xp - 50 >= T.ScreenMargin, "clear of the panel")
	local tight = GoalsPillRules.centreX(1000, 400, 300, 1, T)
	expect(tight - 200 >= T.ScreenMargin, "kept inside the margin")
end)

local words = GoalsConfig.Words
test("row text: the count and the reward as separate elements, the reward a signed MOON Amount (BC-MOON-3)", function()
	local row = { have = 4, need = 8, points = 20 }
	expect(GoalsRowText.count(words, row) == "4 / 8", "count")
	local reward = GoalsRowText.reward(row)
	expect(reward.currency == HudNames.Currency.Moon and reward.value == 20 and reward.sign == true, "reward")
	expect(reward.tier == HudNames.Tier.Meta, "reward on the META tier, never above the words or the count")
end)
test("row text: a bonus's words and Amount only for a section with one", function()
	local sectionId = next(words.Bonus :: { [string]: string }) :: string
	expect(GoalsRowText.bonusWords(words, { id = sectionId, bonus = 20 }) == words.Bonus[sectionId], "words")
	local b = GoalsRowText.bonus({ bonus = 20 })
	expect(b ~= nil and b.value == 20 and b.sign == true and b.tier == HudNames.Tier.Meta, "amount")
	expect(GoalsRowText.bonusWords(words, { id = sectionId, bonus = nil }) == nil, "no bonus value")
	expect(GoalsRowText.bonus({ bonus = nil }) == nil, "no bonus amount")
	expect(GoalsRowText.bonusWords(words, { id = "Nowhere", bonus = 5 }) == nil, "unknown section")
end)

local player = (({}) :: any) :: Player
local function social(can: boolean | string, prompt: boolean, calls: { string }): GoalsInvite.Social
	return {
		CanSendGameInviteAsync = function(_)
			table.insert(calls, "can")
			if can == "error" then
				error("service down")
			end
			return can == true
		end,
		PromptGameInvite = function(_)
			table.insert(calls, "prompt")
			if not prompt then
				error("prompt failed")
			end
		end,
	}
end
test("invite: a yes shows the prompt once", function()
	local calls: { string } = {}
	expect(GoalsInvite.prompt(social(true, true, calls), player, function() end), "shown")
	expect(#calls == 2 and calls[2] == "prompt", "can then prompt")
end)
test("invite: a no from Roblox prompts nothing and says nothing", function()
	local calls: { string } = {}
	local said = 0
	expect(not GoalsInvite.prompt(social(false, true, calls), player, function()
		said += 1
	end), "not shown")
	expect(#calls == 1 and said == 0, "no prompt, no warning")
end)
test("invite: a failing check or prompt is said and returns false", function()
	local said: { string } = {}
	local say = function(reason: string, _: string)
		table.insert(said, reason)
	end
	expect(not GoalsInvite.prompt(social("error", true, {}), player, say), "check failed")
	expect(not GoalsInvite.prompt(social(true, false, {}), player, say), "prompt failed")
	expect(#said == 2 and said[1] ~= said[2], "two reasons")
end)

print(("%d passed, %d failed"):format(passed, failed))
if failed > 0 then
	error("tests failed")
end
