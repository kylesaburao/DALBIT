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
--   disc(touching, clear, canJump) -> boolean      the touch RUN disc shows: on a touch screen whose last input was a
--                                                  touch, where the edge panels leave it (EdgeSlot.clear: no panel
--                                                  covering the rail keeps another disc, the hall DJ panel shut), and
--                                                  while the Humanoid's Jumping state is on, the condition Roblox's touch
--                                                  jump button follows: whatever hides the jump (a sky car's locked seat,
--                                                  the rail's cover, photo mode) hides RUN with it (the SKY CAR HUD
--                                                  boards' R9), and it is back once jumping is (unseated, a death's
--                                                  release, a respawn's new Humanoid)
--   beside(jump, diameter, gap) -> Rect   RUN's pinned square left of jump, gap a share of jump height
export type Rect = { x: number, y: number, w: number, h: number }
local SprintRules = {}

function SprintRules.beside(jump: Rect, diameter: number, gap: number): Rect
	return { x = jump.x - jump.h * gap - diameter, y = jump.y + (jump.h - diameter) / 2, w = diameter, h = diameter }
end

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

function SprintRules.disc(touching: boolean, clear: boolean, canJump: boolean): boolean
	return touching and clear and canJump
end

return table.freeze(SprintRules)
