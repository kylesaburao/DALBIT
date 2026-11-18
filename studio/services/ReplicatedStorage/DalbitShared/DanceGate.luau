--!strict
-- DanceGate: the one rule for whether a dance may start now, read by the DANCE panel (DanceHudDance, the client) and by
-- Emotes.server (the Playing report), so both refuse the same states. Pure Luau on plain values.
--
--   DanceGate.canDance(health, seated) -> boolean   a character's Humanoid is there (health not nil), alive (health
--                                                   above 0) and not seated
-- Offline test: tests/dancegate.luau.
-- ModuleScript at ReplicatedStorage.DalbitShared.DanceGate. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/DanceGate.luau.
local DanceGate = {}

function DanceGate.canDance(health: number?, seated: boolean): boolean
	return health ~= nil and health > 0 and not seated
end

return table.freeze(DanceGate)
