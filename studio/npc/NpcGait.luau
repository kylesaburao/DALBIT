--!strict
-- An NPC body's gait (brief 61 item 242): which base track a body plays for how fast its root moves, and at what
-- rate, so the feet keep pace whatever moves the body. Pure (no Roblox API, values passed in), so a server and each
-- client's animation runner pick the same track at the same rate. It gives the same tracks and rates as
-- NpcBody.gait, and the same names as NpcBody.Track (npcgait.luau checks both).
--   NpcGait.Track                               -- the base track names: Walk, Run, Idle, Sit
--   NpcGait.gait(speed, heightScale, hasRun, cfg) -> (track, rate)  -- Idle at rate 1 at cfg.MovingSpeed or under;
--                                               -- the run above cfg.RunSpeed * heightScale when the rig has one (hasRun),
--                                               -- at speed / (cfg.RunStride * heightScale); else the walk, at
--                                               -- speed / (cfg.WalkStride * heightScale)
-- cfg (Kit.Npc's, as NpcBody's cfg carries them): MovingSpeed, RunSpeed, WalkStride, RunStride. heightScale is the rig's
-- HipHeight over cfg.StrideHipHeight: the walk's and run's strides match their speeds at rate 1 on a rig of that height.
-- ModuleScript at ServerScriptService.DalbitNpcs.NpcGait and, through the symlink studio/npc/client/NpcGait.luau, at
-- ReplicatedStorage.DalbitNpcs.NpcGait (one source). Tested by studio/npc/tests/npcgait.luau.

local NpcGait = {}

-- the values the gait reads (a caller's cfg may carry more)
export type Cfg = {
	MovingSpeed: number,
	RunSpeed: number,
	WalkStride: number,
	RunStride: number,
	[string]: any,
}

local Track = table.freeze({ Walk = "Walk", Run = "Run", Idle = "Idle", Sit = "Sit" })
NpcGait.Track = Track

function NpcGait.gait(speed: number, heightScale: number, hasRun: boolean, cfg: Cfg): (string, number)
	if speed <= cfg.MovingSpeed then
		return Track.Idle, 1
	elseif hasRun and speed > cfg.RunSpeed * heightScale then
		return Track.Run, speed / (cfg.RunStride * heightScale)
	end
	return Track.Walk, speed / (cfg.WalkStride * heightScale)
end

return table.freeze(NpcGait)
