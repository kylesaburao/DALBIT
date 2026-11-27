--!strict
-- Offline test of studio/player/client/MixLeaveAsk.luau: which console prompt presses ask to leave the decks. It catches a
-- Take, Join or Leave press opening the LEAVE THE DECKS? confirm, and a press on the decks not opening it. Run from the repo
-- root:
--     luau studio/player/tests/mix_leave_ask.luau
-- It prints one line per test; it exits with an error when a test fails.
local MixLeaveAsk = require("../client/MixLeaveAsk")
local MixLineNames = require("../../services/ReplicatedStorage/DalbitMix/MixLineNames")

local Action = MixLineNames.Action
local failed = {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		print("PASS " .. name)
	else
		table.insert(failed, name)
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

test("a press on the decks asks to leave (catches a prompt that does nothing there)", function()
	assert(MixLeaveAsk.opens(Action.LeaveDecks, Action.LeaveDecks), "LeaveDecks did not open")
end)

test("no other action's press asks to leave (catches TAKE or JOIN opening the confirm)", function()
	for name, action in Action :: { [string]: string } do
		if action ~= Action.LeaveDecks then
			assert(not MixLeaveAsk.opens(action, Action.LeaveDecks), name .. " opened")
		end
	end
end)

print(string.format("%d failed", #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
