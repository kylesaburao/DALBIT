--!strict
-- WorkPiping: the piping a SENIOR or LEAD rank puts on a shift's uniform (brief 61 item 34), decided on plain numbers with
-- no Roblox API, so the offline tests drive it (tests/locks.luau). The band's values are WorkConfig.Piping's.
--
--   WorkPiping.pipes(u) -> boolean   whether a WorkConfig.Uniforms entry has a piece to pipe: a garment or a jacket
--   WorkPiping.spec(part, cfg) -> Spec   the band round a rig part of size `part` ({ x, y, z }): its size and the height of
--                                    its centre over the part's centre (Rise over the bottom edge)
-- Types: Uniform, Config, Spec. Offline test: tests/locks.luau.
-- ModuleScript at ReplicatedStorage.DalbitWork.WorkPiping. Mirror of
-- studio/services/ReplicatedStorage/DalbitWork/WorkPiping.luau.
local WorkPiping = {}

export type Uniform = { garments: { string }?, jacket: string? }
export type Config = { Grow: number, Height: number, Rise: number }
export type Spec = { size: { number }, y: number }

function WorkPiping.pipes(u: Uniform): boolean
	return (u.garments ~= nil and #u.garments > 0) or u.jacket ~= nil
end

function WorkPiping.spec(part: { number }, cfg: Config): Spec
	return {
		size = { part[1] + 2 * cfg.Grow, cfg.Height, part[3] + 2 * cfg.Grow },
		y = -part[2] / 2 + cfg.Rise + cfg.Height / 2,
	}
end

return table.freeze(WorkPiping)
