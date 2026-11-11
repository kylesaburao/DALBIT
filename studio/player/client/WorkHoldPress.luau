--!strict
-- WorkHoldPress: the once-per-hold latch of a held station prompt (THE LINE's SIMMER, STEAM and BREW; brief 61 item
-- 52). Pure Luau, no Roblox API and no requires, so the offline test reads it (studio/player/tests/work_hold_press.luau).
-- The server grades the Do by how long the hold lasted, so a hold sends one Do: when the player lets go before the
-- prompt completes (PromptButtonHoldEnded) or when the full hold completes (Triggered), whichever comes first; the
-- other event of the same hold is dropped.
--   WorkHoldPress.new() -> Latch
--   latch.began()     a hold began (PromptButtonHoldBegan); arms the latch
--   latch.finish()    the hold ended or completed; true when this is the hold's first finish (send the Do), false when
--                     the hold already sent its Do or none is armed
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkHoldPress. Mirror of studio/player/client/WorkHoldPress.luau in
-- the project folder.
local WorkHoldPress = {}

export type Latch = {
	began: () -> (),
	finish: () -> boolean,
}

function WorkHoldPress.new(): Latch
	local armed = false
	local latch = {} :: Latch
	function latch.began()
		armed = true
	end
	function latch.finish(): boolean
		if not armed then
			return false
		end
		armed = false
		return true
	end
	return latch
end

return WorkHoldPress
