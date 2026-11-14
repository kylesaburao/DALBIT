--!strict
-- The proximity prompts' gate (brief 68), on each client: the one writer of ProximityPromptService.Enabled. A feature
-- that hides the house prompts holds its reason and releases it when done; the prompts are off while any reason is held
-- and on when none is (PromptGateRules counts them). This module owns the client's one set of held reasons; no other
-- script writes the service's Enabled.
--   PromptGate.Reason.<r>      the reasons (PromptGateRules.Reason): PhotoMode (PhotoCamera, while photo mode is on),
--                              SkyCar (the sky car's client, while its rider sits in a sky car seat, in every car
--                              state: the boards' R2; it releases the reason on unseat, Humanoid.Died,
--                              CharacterRemoving and its own cleanup)
--   PromptGate.hold(reason)    holds the reason: the prompts off. Holding a held reason changes nothing
--   PromptGate.release(reason) releases the reason: the prompts on once no reason is held. Releasing a reason that
--                              isn't held changes nothing
-- A value that is no Reason is warned and ignored. Test (the counting): studio/player/tests/prompt_gate.luau.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.PromptGate. Mirror of studio/player/client/PromptGate.luau in the
-- project folder.
local ProximityPromptService = game:GetService("ProximityPromptService")

local PromptGateRules = require("./PromptGateRules")

export type Reason = PromptGateRules.Reason

local MODULE = "PromptGate"

local holds = PromptGateRules.new()

local function known(reason: Reason): boolean
	if PromptGateRules.isReason(reason) then
		return true
	end
	warn(string.format("%s: %s is no reason (PromptGate.Reason); the prompts are left as they are", MODULE, reason))
	return false
end

local function apply()
	ProximityPromptService.Enabled = holds.enabled()
end

local PromptGate = {}

PromptGate.Reason = PromptGateRules.Reason

function PromptGate.hold(reason: Reason)
	if known(reason) and holds.hold(reason) then
		apply()
	end
end

function PromptGate.release(reason: Reason)
	if known(reason) and holds.release(reason) then
		apply()
	end
end

return table.freeze(PromptGate)
