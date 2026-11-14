--!strict
-- The proximity prompts' hold reasons, counted (PromptGate's pure part, brief 68): the prompts are off while any reason
-- is held and on when none is. A reason is held once: holding it again changes nothing, and releasing a reason that
-- isn't held changes nothing, so a caller may hold or release on every change of its own state. Pure Luau, no Roblox
-- API: PromptGate (studio/player/client/PromptGate.luau) writes ProximityPromptService.Enabled from it.
--   PromptGateRules.Reason.<r>        the reasons, one per feature that hides the prompts: PhotoMode (photo mode is on),
--                                     SkyCar (a sky car's rider sits in its seat)
--   PromptGateRules.isReason(value) -> boolean   the value is one of Reason's
--   PromptGateRules.new() -> Holds    no reason held: the prompts on
--   holds.hold(reason) -> boolean     holds the reason; true when the prompts' state flipped (on to off)
--   holds.release(reason) -> boolean  releases the reason; true when the prompts' state flipped (off to on)
--   holds.enabled() -> boolean        the prompts' state: on while no reason is held
-- Test: studio/player/tests/prompt_gate.luau. ModuleScript at ReplicatedStorage.DalbitPlayer.PromptGateRules. Mirror of
-- studio/player/client/PromptGateRules.luau in the project folder.
export type Reason = "PhotoMode" | "SkyCar"

export type Holds = {
	hold: (reason: Reason) -> boolean,
	release: (reason: Reason) -> boolean,
	enabled: () -> boolean,
}

local REASON = table.freeze({
	PhotoMode = "PhotoMode" :: "PhotoMode",
	SkyCar = "SkyCar" :: "SkyCar",
})

local PromptGateRules = {}

PromptGateRules.Reason = REASON

function PromptGateRules.isReason(value: string): boolean
	for _, reason in REASON do
		if reason == value then
			return true
		end
	end
	return false
end

function PromptGateRules.new(): Holds
	local held: { [Reason]: true } = {}
	local count = 0

	local holds = {} :: Holds

	function holds.hold(reason: Reason): boolean
		if held[reason] ~= nil then
			return false
		end
		held[reason] = true
		count += 1
		return count == 1
	end

	function holds.release(reason: Reason): boolean
		if held[reason] == nil then
			return false
		end
		held[reason] = nil
		count -= 1
		return count == 0
	end

	function holds.enabled(): boolean
		return count == 0
	end

	return holds
end

return table.freeze(PromptGateRules)
