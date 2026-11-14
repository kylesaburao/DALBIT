--!strict
-- A seated NPC diner's poses between bites (brief 34, b3-features-design item 1.2): whether the diner falls into one of
-- b3's seated poses (ReplicatedStorage.DalbitPlayer.SeatPoses) at its next activity pick, which one, and for how long.
-- Pure Luau, no Roblox API, so the offline tests drive it (studio/npc/tests/dinerposes.luau). LifePoses is its wiring.
--
-- At each of a seated diner's activity picks:
--   posing        -> Leave: the pose stops, and the next pick waits the pose's fade (so it is gone before a bite)
--   left          -> Skip, with no draw: the pick right after a Leave is the usual activity
--   busy          -> Skip: an action (a bite, a sip, a toast, a hand action) is playing; the activity goes on as usual
--   none ready    -> Skip, with no draw (no pose uploaded: the house's draws stay as they are)
--   else          -> one draw against cfg.Chance; a hit picks a pose none of its tablemates (everyone at its seat group
--                    or table, any party) holds or is fading out of now, and not its own
--                    last one (Skip when every ready pose is taken), held for a draw in cfg.Hold seconds
-- So a pose never follows a pose: the pick after one is always an activity. A pose that ends any other way (another
-- action cuts it, a grill act or a stand-up replaces it) counts as left too; its next pick stays when it was, so the
-- action that cut it plays out.
--
-- One pose track per body, and none under another action: every track the body's Animator starts is sorted into a
-- Track kind, and played() says what happens to it or to the pose held. Busy is any action playing on the body, the
-- overlay slot's once-off or a track played outside the slot (DalbitFood's NPC sips, bites and toasts). A pose track
-- still playing outside the slot once its own fade is over (a Stop that did not take, a second pose) is a stray, and
-- is stopped wherever the body's pose tracks are swept (each stop of the slot, each pick, the backstop).
--
--   DinerPoses.Decision.<d>                    -- Pose, Leave or Skip
--   DinerPoses.Track.<k>                       -- a started track's kind: Base, Own, Pose or Action (below)
--   DinerPoses.Reaction.<r>                    -- what a started track does: None, StopPose or StopTrack
--   DinerPoses.ready(order, ids) -> (ready, unready) -- order's poses split by whether their id is uploaded (not 0)
--   DinerPoses.choose(ready, taken, last, rng) -> string? -- a ready pose not in taken and not last, at random
--   DinerPoses.decide(input, cfg, fade, rng) -> Result -- the pick's decision, its pose and its seconds (a Pose's hold,
--                                              -- a Leave's fade; 0 for a Skip)
--   DinerPoses.played(kind, posing) -> string -- a Reaction for a track of kind just started on a body that holds a
--                                              -- pose in its overlay slot (posing). AnimationPlayed fires because Play
--                                              -- was called, so the start counts whatever the track's IsPlaying reads
--                                              -- when the handler runs (a track not loaded yet, a deferred handler)
--   DinerPoses.slotKind(slot, own, asset) -> string -- with the NPC animation switch on, the Track kind of a record
--                                              -- just started on a body's slot (NpcAnimNames.Slot): the Walk slot's
--                                              -- Base; an Over record that is the overlay (own) Own, one an asset
--                                              -- overlay's (asset) Pose, any other Action; Act, Shot and Pose Action
--   DinerPoses.stray(track, now) -> boolean    -- a pose track (PoseTrack) to stop now: outside the slot, playing, and
--                                              -- never stopped or past the end of its last stop's fade
--   DinerPoses.busy(slotOnce, kinds) -> boolean -- the slot's once-off plays, or any Action track of kinds does
--   DinerPoses.sameTable(a, b) -> boolean      -- two diners' places share a seat group or a table key
--   DinerPoses.taken(mates, now) -> { [pose]: true } -- the poses held, or still fading at now, by mates
--   DinerPoses.backstop(hold, fade, tick) -> number -- seconds after a pose starts that it is stopped if no pick ended
--                                              -- it: its hold, its fade and one walker tick (the pick's own lateness)
-- Kit values: Kit.Npc.SeatPose (Chance, Hold), passed in as cfg.
-- Mirror of studio/npc/DinerPoses.luau in the project folder.
local Machine = require("./Machine")
local NpcAnimNames = require("./NpcAnimNames")

type Rng = Machine.Rng

-- Kit.Npc.SeatPose: Chance (0..1, a pick's chance to pose), Hold ({ min, max } seconds a pose holds)
export type Cfg = { Chance: number, Hold: { number } }
export type Input = {
	ready: { string }, -- the poses with an uploaded animation, in SeatPoses.Order
	posing: string?, -- the pose the diner holds now, if any
	busy: boolean, -- an action is playing on the body (DinerPoses.busy)
	left: boolean, -- the diner's last pick left a pose, or its pose ended another way since
	taken: { [string]: boolean }, -- the poses its tablemates hold or are fading out of now (DinerPoses.taken)
	last: string?, -- the diner's own last pose
}
export type Result = { kind: string, pose: string?, seconds: number }
-- a diner's place: its seat group and its table's key (FoodBus.placeOf's, else keyOf's), either nil when unknown
export type Place = { group: unknown, key: string? }
-- a tablemate's pose: the one its slot holds, and the one fading out of it until fadeUntil (os.clock seconds)
export type Mate = { pose: string?, fading: string?, fadeUntil: number }
-- a body's pose track as the runtime sees it: whether it is the overlay slot's, whether it plays, and the os.clock()
-- its last stop's fade ends (nil when it was never stopped)
export type PoseTrack = { slot: boolean, playing: boolean, stopUntil: number? }

local DinerPoses = {}

DinerPoses.Decision = table.freeze({
	Pose = "Pose", -- fall into pose for seconds
	Leave = "Leave", -- stop the pose held; the next pick after seconds (the pose's fade)
	Skip = "Skip", -- no pose: the usual activity
})

-- a track just started on a body's Animator
DinerPoses.Track = table.freeze({
	Base = "Base", -- a base track (walk, run, idle, sit)
	Own = "Own", -- the overlay slot's own track (a pose's own start, or the slot's next overlay)
	Pose = "Pose", -- a pose track that is not the slot's: a second pose
	Action = "Action", -- any other track: a once-off or a loop played outside the slot
})

-- what a started track does
DinerPoses.Reaction = table.freeze({
	None = "None", -- nothing
	StopPose = "StopPose", -- the pose held in the slot stops now: another action started
	StopTrack = "StopTrack", -- the started track stops now: a second pose never plays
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

function DinerPoses.played(kind: string, posing: boolean): string
	local T, R = DinerPoses.Track, DinerPoses.Reaction
	if kind == T.Pose then
		return R.StopTrack
	end
	if kind == T.Action and posing then
		return R.StopPose
	end
	return R.None
end

function DinerPoses.slotKind(slot: string, own: boolean, asset: boolean): string
	local T, S = DinerPoses.Track, NpcAnimNames.Slot
	if slot == S.Walk then
		return T.Base
	elseif slot ~= S.Over then
		return T.Action
	elseif own then
		return T.Own
	end
	return if asset then T.Pose else T.Action
end

function DinerPoses.busy(slotOnce: boolean, kinds: { string }): boolean
	if slotOnce then
		return true
	end
	for _, kind in kinds do
		if kind == DinerPoses.Track.Action then
			return true
		end
	end
	return false
end

function DinerPoses.stray(track: PoseTrack, now: number): boolean
	if track.slot or not track.playing then
		return false
	end
	return track.stopUntil == nil or now >= track.stopUntil
end

function DinerPoses.sameTable(a: Place, b: Place): boolean
	if a.group ~= nil and a.group == b.group then
		return true
	end
	return a.key ~= nil and a.key == b.key
end

function DinerPoses.taken(mates: { Mate }, now: number): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, mate in mates do
		if mate.pose ~= nil then
			out[mate.pose] = true
		end
		if mate.fading ~= nil and now < mate.fadeUntil then
			out[mate.fading] = true
		end
	end
	return out
end

function DinerPoses.backstop(hold: number, fade: number, tick: number): number
	return hold + fade + tick
end

return table.freeze(DinerPoses)
