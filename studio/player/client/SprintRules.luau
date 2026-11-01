--!strict
-- The local player's WalkSpeed rule (Sprint, studio/player/client/Sprint.client.luau, its one writer): pure Luau on plain
-- values, no Roblox API. The speed is a base times SprintScale while sprinting (1 otherwise). The base is the WalkSpeed
-- the Humanoid had at spawn; while the character is wobbly (Tipsy.effects' Walk, contract C5) it is the wobbly walk's
-- speed (Tipsy.walkSpeed) when that is slower, so sprint still scales it and the walk keeps its feet planted at the same
-- scale. Sprint writes only while the WalkSpeed is still the value it last set (or the spawn base): a lift, seat or
-- cutscene that set its own keeps it, and sprint takes over again once that system puts one of those values back.
-- Driven by the offline tests (studio/player/tests/sprint.luau).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.SprintRules. Mirror of studio/player/client/SprintRules.luau in the
-- project folder.
--
-- API:
--   base(spawnBase, tipsySpeed?) -> number         the spawn base, or the tipsy walk speed when given and slower
--   target(spawnBase, tipsySpeed?, sprinting, scale) -> number   base times scale while sprinting, the base otherwise
--   write(current, lastSet, spawnBase, target) -> number?        the WalkSpeed to write: target when the current value
--                                                  is sprint's own (lastSet or spawnBase) and differs from it; nil to
--                                                  leave the WalkSpeed alone
local SprintRules = {}

function SprintRules.base(spawnBase: number, tipsySpeed: number?): number
	if tipsySpeed ~= nil and tipsySpeed < spawnBase then
		return tipsySpeed
	end
	return spawnBase
end

function SprintRules.target(spawnBase: number, tipsySpeed: number?, sprinting: boolean, scale: number): number
	local base = SprintRules.base(spawnBase, tipsySpeed)
	return if sprinting then base * scale else base
end

function SprintRules.write(current: number, lastSet: number, spawnBase: number, target: number): number?
	if current ~= lastSet and current ~= spawnBase then
		return nil
	end
	if current == target then
		return nil
	end
	return target
end

return table.freeze(SprintRules)
