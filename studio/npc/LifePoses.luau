--!strict
-- A seated NPC diner's poses between bites (brief 34, b3-features-design item 1.2), the wiring of DinerPoses: b3's four
-- seated poses (ReplicatedStorage.DalbitPlayer.SeatPoses, the players' same uploads) played over the sit as the
-- diner's overlay (LifeBodies.overlayAsset). Because a pose is the overlay, any bite, toast, grill gesture or stand-up
-- (each an overlay) ends it, and LifeBodies ends it when any other action starts on the body outside the overlay
-- (DalbitFood's sips, bites and toasts, a hiccup); LifeWalkers.guestIdle asks here first at each activity pick, so a
-- pose ends by its own hold (Leave: the next pick waits its fade) before the next bite, and a pose no pick ended by
-- DinerPoses.backstop seconds stops then (warned). At that backstop, and at each pick, any pose track still playing
-- outside the slot is stopped too (LifeBodies.stopStrays, warned), whatever the slot holds. However it ends, the
-- guest's next pick is an activity, at the time it was (so an action that cut the pose plays out). A guest is busy (no pose) while any action plays on its body (LifeBodies.busy). Its tablemates are everyone
-- seated at its seat group or its table (DinerPoses.sameTable), of any party, and their poses count until their fade
-- ends (LifeBodies.fading).
--
--   LifePoses.between(m) -> boolean -- at a seated guest's activity pick: true when it fell into a pose or left one
--                                   -- (m.nextActivity set), false for the usual activity
--   LifePoses.isPose(name) -> boolean -- whether an overlay name is a seated pose
-- A pose whose id is 0 (not uploaded yet) is skipped; one warning at load lists them. On the member record a guest's
-- last pose is m.lastPose, m.poses counts its poses (the backstop's check), and m.leftPose is true when its pose ended
-- since its last pick (the next is then an activity).
-- Kit values: Kit.Npc (SeatPose, Tick), Kit.Emotes.Priority; SeatPoses (Ids, Order, FadeSeconds).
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
local FoodBus = D.FoodBus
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

-- a party's place: its seat group and its table's key (FoodBus.placeOf's, else keyOf's)
local function placeOf(p: Member): DinerPoses.Place
	local seat = if p.group ~= nil then p.group.seats[1] else nil
	local key: string? = nil
	if seat ~= nil and FoodBus.placeOf ~= nil then
		key = FoodBus.placeOf(seat)
	end
	if key == nil and seat ~= nil and FoodBus.keyOf ~= nil then
		key = FoodBus.keyOf(seat)
	end
	return { group = p.group, key = key }
end

-- the poses the guest's tablemates (any party at its seat group or table) hold or are fading out of now
local function taken(m: Member): { [string]: boolean }
	local mine = placeOf(m.party)
	local mates: { DinerPoses.Mate } = {}
	for _, p in S.parties do
		if p == m.party or DinerPoses.sameTable(mine, placeOf(p)) then
			for _, o in p.members do
				if o ~= m and o.npc ~= nil then
					local name: string? = o.npc.overlayName
					local fadingName, fadeUntil = LifeBodies.fading(o.npc)
					table.insert(mates, {
						pose = if LifePoses.isPose(name) then name else nil,
						fading = if LifePoses.isPose(fadingName) then fadingName else nil,
						fadeUntil = fadeUntil,
					})
				end
			end
		end
	end
	return DinerPoses.taken(mates, os.clock())
end

-- the guest's pose started as its count-th on the slot's track: one no pick ended stops after DinerPoses.backstop
-- seconds (warned), and then any pose track of the body still playing outside the slot stops (LifeBodies.stopStrays)
local function started(m: Member, pose: string, hold: number)
	local npc = m.npc
	local track = npc.overlay
	m.poses = (m.poses or 0) + 1
	local count = m.poses
	task.delay(DinerPoses.backstop(hold, SeatPoses.FadeSeconds, C.Tick), function()
		if npc.model.Parent == nil then
			return
		end
		if m.poses == count and m.npc == npc and npc.overlay == track then
			warn("LifePoses: " .. tostring(m.name) .. "'s " .. pose .. " outlived its hold unpicked; stopped")
			LifeBodies.overlay(npc, nil)
		else
			LifeBodies.stopStrays(npc)
		end
	end)
end

-- the guest's pose ended, by any path (LifeBodies.overlayAsset's ended): its next pick is an activity
local function ended(m: Member)
	m.leftPose = true
end

function LifePoses.between(m: Member): boolean
	local npc = m.npc
	LifeBodies.stopStrays(npc)
	local name: string? = npc.overlayName
	local result = DinerPoses.decide({
		ready = READY,
		posing = if LifePoses.isPose(name) then name else nil,
		busy = LifeBodies.busy(npc),
		left = m.leftPose == true,
		taken = taken(m),
		last = m.lastPose,
	}, CFG, SeatPoses.FadeSeconds, S.rng)
	local kind, pose = result.kind, result.pose
	m.leftPose = kind == DinerPoses.Decision.Leave
	if kind == DinerPoses.Decision.Leave then
		LifeBodies.overlay(npc, nil)
	elseif kind == DinerPoses.Decision.Pose and pose ~= nil and PRIORITY ~= nil then
		local function onEnd()
			ended(m)
		end
		if not LifeBodies.overlayAsset(npc, pose, SeatPoses.Ids[pose], PRIORITY, SeatPoses.FadeSeconds, onEnd) then
			return false
		end
		m.lastPose = pose
		started(m, pose, result.seconds)
	else
		return false
	end
	m.nextActivity = os.clock() + result.seconds
	return true
end

return table.freeze(LifePoses)
