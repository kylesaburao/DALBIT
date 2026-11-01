--!strict
-- A seated NPC diner's poses between bites (brief 34, b3-features-design item 1.2): whether the diner falls into one of
-- b3's seated poses (ReplicatedStorage.DalbitPlayer.SeatPoses) at its next activity pick, which one, and for how long.
-- Pure Luau, no Roblox API, so the offline tests drive it (studio/npc/tests/dinerposes.luau). LifePoses is its wiring.
--
-- At each of a seated diner's activity picks:
--   posing        -> Leave: the pose stops, and the next pick waits the pose's fade (so it is gone before a bite)
--   left          -> Skip, with no draw: the pick right after a Leave is the usual activity
--   busy          -> Skip: a once-off (a bite, a toast, a hand action) is still playing; the activity goes on as usual
--   none ready    -> Skip, with no draw (no pose uploaded: the house's draws stay as they are)
--   else          -> one draw against cfg.Chance; a hit picks a pose none of its tablemates holds now and not its own
--                    last one (Skip when every ready pose is taken), held for a draw in cfg.Hold seconds
-- So a pose never follows a pose: the pick after one is always an activity.
--
--   DinerPoses.Decision.<d>                    -- Pose, Leave or Skip
--   DinerPoses.ready(order, ids) -> (ready, unready) -- order's poses split by whether their id is uploaded (not 0)
--   DinerPoses.choose(ready, taken, last, rng) -> string? -- a ready pose not in taken and not last, at random
--   DinerPoses.decide(input, cfg, fade, rng) -> Result -- the pick's decision, its pose and its seconds (a Pose's hold,
--                                              -- a Leave's fade; 0 for a Skip)
-- Kit values: Kit.Npc.SeatPose (Chance, Hold), passed in as cfg.
-- Mirror of studio/npc/DinerPoses.luau in the project folder.
local Machine = require("./Machine")

type Rng = Machine.Rng

-- Kit.Npc.SeatPose: Chance (0..1, a pick's chance to pose), Hold ({ min, max } seconds a pose holds)
export type Cfg = { Chance: number, Hold: { number } }
export type Input = {
	ready: { string }, -- the poses with an uploaded animation, in SeatPoses.Order
	posing: string?, -- the pose the diner holds now, if any
	busy: boolean, -- a once-off animation is still playing over the sit
	left: boolean, -- the diner's last pick left a pose
	taken: { [string]: boolean }, -- the poses its tablemates hold now
	last: string?, -- the diner's own last pose
}
export type Result = { kind: string, pose: string?, seconds: number }

local DinerPoses = {}

DinerPoses.Decision = table.freeze({
	Pose = "Pose", -- fall into pose for seconds
	Leave = "Leave", -- stop the pose held; the next pick after seconds (the pose's fade)
	Skip = "Skip", -- no pose: the usual activity
})

local SKIP: Result = table.freeze({ kind = DinerPoses.Decision.Skip, pose = nil, seconds = 0 })

function DinerPoses.ready(order: { string }, ids: { [string]: number }): ({ string }, { string })
	local ready, unready = {}, {}
	for _, pose in order do
		local id = ids[pose]
		if id ~= nil and id ~= 0 then
			table.insert(ready, pose)
		else
			table.insert(unready, pose)
		end
	end
	return ready, unready
end

function DinerPoses.choose(ready: { string }, taken: { [string]: boolean }, last: string?, rng: Rng): string?
	local free = {}
	for _, pose in ready do
		if taken[pose] ~= true and pose ~= last then
			table.insert(free, pose)
		end
	end
	if #free == 0 then
		return nil
	end
	return free[rng:NextInteger(1, #free)]
end

function DinerPoses.decide(input: Input, cfg: Cfg, fade: number, rng: Rng): Result
	if input.posing ~= nil then
		return { kind = DinerPoses.Decision.Leave, pose = input.posing, seconds = fade }
	end
	if input.left or input.busy or #input.ready == 0 then
		return SKIP
	end
	if rng:NextNumber() >= cfg.Chance then
		return SKIP
	end
	local pose = DinerPoses.choose(input.ready, input.taken, input.last, rng)
	if pose == nil then
		return SKIP
	end
	return { kind = DinerPoses.Decision.Pose, pose = pose, seconds = rng:NextNumber(cfg.Hold[1], cfg.Hold[2]) }
end

return table.freeze(DinerPoses)
