--!strict
-- Offline test of the full diner's look (brief 74 item 15): the pure module
-- studio/services/ReplicatedStorage/DalbitFood/FullRules.luau (the fading chance, the gaps, the clip, when it may
-- play). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/full_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The tests use their
-- own seconds, so the expectations don't move when Kit's are tuned.
local FullRules = require("../FullRules")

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

local CFG = { FadeSeconds = 100, GapMin = 10, GapMax = 30 }

-- catches: a chance that does not fade to 0, or goes negative or above 1
test("the chance is 1 when the meal fills and falls in a line to 0 after FadeSeconds, and stays 0", function()
	eq(FullRules.chance(50, 50, CFG), 1, "at fullAt")
	eq(FullRules.chance(100, 50, CFG), 0.5, "half way")
	eq(FullRules.chance(150, 50, CFG), 0, "at the end")
	eq(FullRules.chance(900, 50, CFG), 0, "long after")
	eq(FullRules.chance(10, 50, CFG), 1, "a clock before fullAt is no more than 1")
end)

-- catches: a division by zero when FadeSeconds is 0
test("a fade of no seconds gives no chance: nothing divides by zero", function()
	eq(FullRules.chance(5, 5, { FadeSeconds = 0, GapMin = 1, GapMax = 2 }), 0)
end)

-- catches: a gap outside GapMin to GapMax, or an unclamped roll
test("the gap runs GapMin to GapMax by the roll, and a roll out of range is clamped", function()
	eq(FullRules.gap(0, CFG), 10)
	eq(FullRules.gap(1, CFG), 30)
	eq(FullRules.gap(0.5, CFG), 20)
	eq(FullRules.gap(7, CFG), 30, "high")
	eq(FullRules.gap(-1, CFG), 10, "low")
end)

-- catches: a full diner still sighing after the fade, or never at first
test("a try plays when its roll falls under the chance: always at first, never once faded", function()
	eq(FullRules.due(0.99, 50, 50, CFG), true, "fresh")
	eq(FullRules.due(0.6, 100, 50, CFG), false, "half chance, a high roll")
	eq(FullRules.due(0.4, 100, 50, CFG), true, "half chance, a low roll")
	eq(FullRules.due(0, 150, 50, CFG), false, "faded: not even a zero roll")
end)

-- catches: one clip only, or the wrong half
test("the clip is a sigh below half and a pat above", function()
	eq(FullRules.pick(0.1), FullRules.CLIP.Sigh)
	eq(FullRules.pick(0.5), FullRules.CLIP.Pat)
	eq(FullRules.pick(0.9), FullRules.CLIP.Pat)
end)

-- catches: a sigh played mid-bite, mid-emote or while walking
test("it plays only seated or idle, never over a use gesture or an emote", function()
	local base = { seated = false, idle = false, using = false, emoting = false }
	local function with(over: { [string]: boolean }): FullRules.State
		local state = table.clone(base)
		for k, v in over do
			state[k] = v
		end
		return state
	end
	eq(FullRules.mayPlay(base), false, "walking")
	eq(FullRules.mayPlay(with({ seated = true })), true, "seated")
	eq(FullRules.mayPlay(with({ idle = true })), true, "idle")
	eq(FullRules.mayPlay(with({ seated = true, using = true })), false, "mid-bite")
	eq(FullRules.mayPlay(with({ idle = true, emoting = true })), false, "mid-emote")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("full_rules: " .. table.concat(failed, ", "))
end
