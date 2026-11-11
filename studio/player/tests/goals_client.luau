--!strict
-- Offline tests for the retention client's pure parts (GoalsPillRules, GoalsRowText, GoalsInvite). The remote, the tab's
-- drawing and the pill's instances are Roblox glue, not run here. Run from the repo root:
--     luau studio/player/tests/goals_client.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local GoalsConfig = require("../../services/ReplicatedStorage/DalbitGoals/GoalsConfig")
local GoalsInvite = require("../client/GoalsInvite")
local GoalsPillRules = require("../client/GoalsPillRules")
local GoalsRowText = require("../client/GoalsRowText")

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
local T: GoalsPillRules.Place = { ScreenMargin = 8, ButtonGap = 8, ToastRowHeight = 18, RowGap = 4 }

test("pill: shown only with words and no banner up", function()
	expect(GoalsPillRules.shown("FIRST NIGHT", 0, 10), "words, no banner")
	expect(not GoalsPillRules.shown("", 0, 10), "no words")
	expect(not GoalsPillRules.shown("FIRST NIGHT", 20, 10), "banner up")
	expect(GoalsPillRules.shown("FIRST NIGHT", 20, 20), "banner gone")
end)
test("pill: one toast row and a gap below the toast, at the HUD scale", function()
	local _, y = GoalsPillRules.position(1000, 100, nil, 2, T)
	expect(y == (T.ScreenMargin + T.ToastRowHeight + T.RowGap) * 2, "y")
end)
test("pill: centred with no panel, left of an open panel, never past the margin", function()
	local x = GoalsPillRules.position(1000, 100, nil, 1, T)
	expect(x == 500, "centred")
	local xp = GoalsPillRules.position(1000, 100, 600, 1, T)
	expect(xp < 600 and xp - 50 >= T.ScreenMargin, "clear of the panel")
	local tight = GoalsPillRules.position(1000, 400, 300, 1, T)
	expect(tight - 200 >= T.ScreenMargin, "kept inside the margin")
end)

local words = GoalsConfig.Words
test("row text: the count, then the MOON, from GoalsConfig", function()
	local v = GoalsRowText.value(words, { have = 4, need = 8, points = 20 })
	expect(v == "4 / 8" .. words.ValueJoin .. "+20 MOON", v)
end)
test("row text: a bonus only for a section with one", function()
	local sectionId = next(words.Bonus :: { [string]: string }) :: string
	local b = GoalsRowText.bonus(words, { id = sectionId, bonus = 20 })
	expect(b == words.Bonus[sectionId] .. " +20 MOON", tostring(b))
	expect(GoalsRowText.bonus(words, { id = sectionId, bonus = nil }) == nil, "no bonus value")
	expect(GoalsRowText.bonus(words, { id = "Nowhere", bonus = 5 }) == nil, "unknown section")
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
