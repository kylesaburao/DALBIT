--!strict
-- Offline test of where the DJ line's console prompt stands (DalbitMix/MixLineSpot.luau), on the real Plan and MixLineConfig. Each
-- test names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_spot.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixLineConfig = require("../MixLineConfig")
local MixLineSpot = require("../MixLineSpot")
local Plan = require("../../../../build/Plan")

local passed, failed = 0, {}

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

local GAP, REACH = MixLineConfig.Prompt.FrontGap, MixLineConfig.Prompt.Distance
local rect = Plan.DJ_CONSOLE

test("the prompt stands on the hall side of the console, clear of it", function()
	-- catches a prompt behind the console on the DJ's side, or inside the console's footprint
	local p = MixLineSpot.prompt(Plan, GAP)
	assert(p[2] > rect[4], "north of the console's hall-facing edge")
	assert(p[2] > Plan.DJ_SPOT[2] and p[2] < Plan.DJ_FRONT[2], "between the DJ's spot and the hall's front point")
	assert(p[1] > rect[1] and p[1] < rect[3], "on the console's width")
	assert(
		p[3] > Plan.Z_MAIN and p[3] < Plan.Z_MAIN + Plan.AVATAR_H,
		"within a standing player's height of the hall floor"
	)
end)

test("a player at Plan.DJ_FRONT reaches the prompt", function()
	-- catches the line's front point left out of the prompt's reach
	local d = MixLineSpot.reach(Plan, GAP, Plan.DJ_FRONT, Plan.Z_MAIN)
	assert(d < REACH, "DJ_FRONT is " .. d .. " away, reach " .. REACH)
end)

test("a player on the hall floor 1 to 3 studs off the console, on its centre line, reaches the prompt", function()
	-- catches a prompt too high or too far for the players standing against the console
	local x = (rect[1] + rect[3]) / 2
	for y = rect[4] + 1, rect[4] + 3 do
		local d = MixLineSpot.reach(Plan, GAP, { x, y }, Plan.Z_MAIN)
		assert(d < REACH, "y " .. y .. " is " .. d .. " away, reach " .. REACH)
	end
end)

test("the DJ at Plan.DJ_SPOT on the plinth reaches the prompt", function()
	-- catches a called-up DJ who cannot press TAKE THE DECKS or LEAVE from the decks
	local d = MixLineSpot.reach(Plan, GAP, Plan.DJ_SPOT, Plan.Z_MAIN + Plan.DJ_PLINTH)
	assert(d < REACH, "DJ_SPOT is " .. d .. " away, reach " .. REACH)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " failed: " .. table.concat(failed, ", "))
end
