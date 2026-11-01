--!strict
-- A seated NPC diner's poses between bites (brief 34, b3-features-design item 1.2), the wiring of DinerPoses: b3's four
-- seated poses (ReplicatedStorage.DalbitPlayer.SeatPoses, the players' same uploads) played over the sit as the
-- diner's overlay (LifeBodies.overlayAsset). Because a pose is the overlay, any bite, toast, grill gesture or stand-up
-- (each an overlay) ends it; and LifeWalkers.guestIdle asks here first at each activity pick, so a pose ends by its own
-- hold (Leave: the next pick waits its fade) before the next bite.
--
--   LifePoses.between(m) -> boolean -- at a seated guest's activity pick: true when it fell into a pose or left one
--                                   -- (m.nextActivity set), false for the usual activity
--   LifePoses.isPose(name) -> boolean -- whether an overlay name is a seated pose
-- A pose whose id is 0 (not uploaded yet) is skipped; one warning at load lists them. On the member record a guest's
-- last pose is m.lastPose, and m.leftPose is true when its last pick left a pose (the next is then an activity).
-- Kit values: Kit.Npc (SeatPose, Once), Kit.Emotes.Priority; SeatPoses (Ids, Order, FadeSeconds).
-- Mirror of studio/npc/LifePoses.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local D = require("./LifeDeps")
local S = require("./LifeState")
local N = require("./LifeNames")
local LifeBodies = require("./LifeBodies")
local DinerPoses = require("./DinerPoses")

-- b3's pose names and Config: types from their fixed place, the modules found by names (P5)
type SeatPoseNamesModule = typeof(require(ReplicatedStorage.DalbitPlayer.SeatPoseNames))
type SeatPosesModule = typeof(require(ReplicatedStorage.DalbitPlayer.SeatPoses))
local DalbitPlayer = ReplicatedStorage:WaitForChild(N.Module.DalbitPlayer)
local SeatPoseNames = require(DalbitPlayer:WaitForChild(N.Module.SeatPoseNames)) :: SeatPoseNamesModule
local SeatPoses = require(DalbitPlayer:WaitForChild(SeatPoseNames.Module.SeatPoses)) :: SeatPosesModule

-- a guest: a loose record many Life modules add fields to (LifeState's Record)
type Member = { [string]: any }

local C = D.Kit.Npc
local CFG: DinerPoses.Cfg = C.SeatPose
local PRIORITY_NAME: string = D.Kit.Emotes.Priority
local PRIORITY = Enum.AnimationPriority:FromName(PRIORITY_NAME)
local POSE_SET: { [string]: boolean } = {}
for _, pose in SeatPoses.Order do
	POSE_SET[pose] = true
end
table.freeze(POSE_SET)

-- the poses with an uploaded animation (none when the priority is not one: warned)
local READY: { string } = {}
do
	local ready, unready = DinerPoses.ready(SeatPoses.Order, SeatPoses.Ids)
	if PRIORITY == nil then
		warn("LifePoses: Kit.Emotes.Priority " .. PRIORITY_NAME .. " is no AnimationPriority: NPC diners do not pose")
	else
		READY = ready
	end
	if #unready > 0 then
		warn("LifePoses: no animation uploaded yet for " .. table.concat(unready, ", ") .. ": NPC diners skip them")
	end
end
table.freeze(READY)

local LifePoses = {}

function LifePoses.isPose(name: string?): boolean
	return name ~= nil and POSE_SET[name] == true
end

-- the poses the guest's tablemates hold now
local function taken(m: Member): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, o in m.party.members do
		local name = if o ~= m and o.npc ~= nil then o.npc.overlayName else nil
		if LifePoses.isPose(name) then
			out[name] = true
		end
	end
	return out
end

function LifePoses.between(m: Member): boolean
	local npc = m.npc
	local name: string? = npc.overlayName
	local playing = npc.overlay ~= nil and npc.overlay.IsPlaying
	local result = DinerPoses.decide({
		ready = READY,
		posing = if LifePoses.isPose(name) then name else nil,
		busy = name ~= nil and C.Once[name] == true and playing,
		left = m.leftPose == true,
		taken = taken(m),
		last = m.lastPose,
	}, CFG, SeatPoses.FadeSeconds, S.rng)
	local kind, pose = result.kind, result.pose
	m.leftPose = kind == DinerPoses.Decision.Leave
	if kind == DinerPoses.Decision.Leave then
		LifeBodies.overlay(npc, nil)
	elseif kind == DinerPoses.Decision.Pose and pose ~= nil and PRIORITY ~= nil then
		if not LifeBodies.overlayAsset(npc, pose, SeatPoses.Ids[pose], PRIORITY, SeatPoses.FadeSeconds) then
			return false
		end
		m.lastPose = pose
	else
		return false
	end
	m.nextActivity = os.clock() + result.seconds
	return true
end

return table.freeze(LifePoses)
