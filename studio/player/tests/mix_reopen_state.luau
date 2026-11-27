--!strict
-- Offline test of studio/player/client/MixReopenState.luau: the part the DJ panel's reopen prompt shows on, shared by the reopen
-- prompt and the line's console prompt. Each test names the failure it catches. Run from the repo root:
--     luau studio/player/tests/mix_reopen_state.luau
-- It prints one line per test; it exits with an error when a test fails.
local MixReopenState = require("../client/MixReopenState")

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

test(
	"a change reaches the listener once and an unchanged set does not (catches a console prompt repainted for nothing)",
	function()
		local heard = 0
		local stop = MixReopenState.onChange(function()
			heard += 1
		end)
		MixReopenState.set("DeckPart")
		MixReopenState.set("DeckPart")
		assert(heard == 1, "heard " .. heard .. " times for one change")
		assert(MixReopenState.get() == "DeckPart", "the part is held")
		MixReopenState.set(nil)
		assert(heard == 2 and MixReopenState.get() == nil, "the hide is heard")
		stop()
	end
)

test("a stopped listener hears nothing more (catches a rebind leaking the old script's listener)", function()
	local heard = 0
	local stop = MixReopenState.onChange(function()
		heard += 1
	end)
	stop()
	MixReopenState.set("Part")
	MixReopenState.set(nil)
	assert(heard == 0, "a stopped listener ran")
end)

if #failed > 0 then
	error(#failed .. " failed: " .. table.concat(failed, "; "))
end
