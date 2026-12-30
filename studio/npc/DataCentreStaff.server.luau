--!strict
-- NARAE's observers live under the built centre. Only the animation
-- tag is shared with Life. The robot runs on its own rig.
local Storage = game:GetService("ServerStorage")
local Body = require("./NpcBody")
local Slots = require("./NpcAnimSlots")
local Names = require("./NpcAnimNames")
local Record = require("./NpcAnimRecord")
local Retry = require("./BuildRetry")
local House = require("./HouseLooks")
local Rounds = require("./DataCentreStaffRounds")

type PlaceApi = typeof(require(Storage.DalbitBuild.PlaceNames))
type KitApi = typeof(require(Storage.DalbitBuild.Kit))
type FrameApi = typeof(require(Storage.DalbitBuild.BuildingFrame))
type LayoutApi = typeof(require(Storage.DalbitBuild.Build.DataCentreLayout))
type DisplaysApi = typeof(require(Storage.DalbitBuild.Build.DataCentreKitOperations))
type RacksApi = typeof(require(Storage.DalbitBuild.Build.DataCentreKitRacks))
local MODULE = table.freeze({
	Folder = "DalbitBuild",
	Place = "PlaceNames",
	Build = "Build",
	Plan = "DataCentreLayout",
	Displays = "DataCentreKitOperations",
	Racks = "DataCentreKitRacks",
})
local folder = Storage:WaitForChild(MODULE.Folder)
local Place = require(folder:WaitForChild(MODULE.Place)) :: PlaceApi
local Kit = require(folder:WaitForChild(Place.Kit)) :: KitApi
local data = Kit.DataCentre
if not data.Enabled then
	return
end
local root = workspace:FindFirstChild(Place.Root)
local building = if root ~= nil then root:FindFirstChild(Place.Building) else nil
local centre = if building ~= nil then building:FindFirstChild(data.Root) else nil
if centre == nil then
	return -- other places and partial builds have no staff
end

local Frame = require(folder:WaitForChild(Place.BuildingFrame)) :: FrameApi
local drawings = folder:WaitForChild(MODULE.Build)
local plan = require(drawings:WaitForChild(MODULE.Plan)) :: LayoutApi
local displays = require(drawings:WaitForChild(MODULE.Displays)) :: DisplaysApi
local racks = require(drawings:WaitForChild(MODULE.Racks)) :: RacksApi
local cfg = Kit.Npc
local TURN_SECONDS = 0.65
local READING_SECONDS = 5
local rng = Random.new()

-- The upper grid turns with GroundHall about the building's site point.
local function world(u: number, v: number, h: number): Vector3
	local scale = data.MetresPerStud
	local delta = Frame.toWorldVector(Kit.GroundHall, u / scale, v / scale, h / scale)
	return Vector3.new(Kit.Building.siteX, data.MachineY, -Kit.Building.siteY) + delta
end

local function pose(feet: Vector3, target: Vector3): Record.Pose
	local look = target - feet
	return { x = feet.X, y = feet.Y, z = feet.Z, yaw = math.atan2(-look.X, -look.Z) }
end

local function pivot(npc: Body.Npc, p: Record.Pose)
	npc.model:PivotTo(CFrame.new(p.x, p.y + Body.rootHeight(npc), p.z) * CFrame.fromEulerAnglesYXZ(0, p.yaw, 0))
end

-- Leave the last endpoint published for delayed listeners and stream-in.
local function travel(npc: Body.Npc, a: Record.Pose, b: Record.Pose, seconds: number)
	if not npc.model:IsDescendantOf(workspace) then
		return
	end
	Slots.path(
		npc,
		{ clock = Names.Clock.Server, start = workspace:GetServerTimeNow(), duration = seconds, from = a, to = b }
	)
	task.wait(seconds)
	if npc.model:IsDescendantOf(workspace) then
		pivot(npc, b)
	end
end

local replicated = game:GetService("ReplicatedStorage")
type IdleApi = typeof(require(replicated.DalbitNpcs.DataCentreWorkIdle))
local NPCS, WORK_IDLE = "DalbitNpcs", "DataCentreWorkIdle"
local Idle = require(replicated:WaitForChild(NPCS):WaitForChild(WORK_IDLE)) :: IdleApi
local Visits = require("./DataCentreVisits")
local function sight(stop: Rounds.Stop): Record.Pose
	return pose(world(stop.u, stop.v, stop.h), world(stop.aimU, stop.aimV, stop.h))
end

local function walk(npc: Body.Npc, from: Record.Pose, to: Record.Pose)
	local start = Vector3.new(from.x, from.y, from.z)
	local finish = Vector3.new(to.x, to.y, to.z)
	local heading = pose(start, finish)
	local arrival = pose(finish, finish + (finish - start))
	travel(npc, from, heading, TURN_SECONDS)
	travel(npc, heading, arrival, (finish - start).Magnitude / cfg.WalkSpeed)
	travel(npc, arrival, to, TURN_SECONDS)
end

local function gesture(npc: Body.Npc, round: Rounds.Round)
	Slots.shot(npc, round.gesture, { priority = Names.Priority.Action, fade = cfg.Fade })
	-- A cold track can have zero Length on publication. Allow the normal
	-- load window, then honour any remaining track time before releasing it.
	if Slots.endsAt(npc, Names.Slot.Shot) == nil then
		task.wait(Kit.Emotes.LoadWait)
	end
	if not npc.model:IsDescendantOf(workspace) then
		return
	end
	local finish = Slots.endsAt(npc, Names.Slot.Shot)
	if finish ~= nil then
		task.wait(math.max(0, finish - workspace:GetServerTimeNow()))
	end
	if npc.model:IsDescendantOf(workspace) then
		Slots.stop(npc, Names.Slot.Shot)
		task.wait(cfg.Fade)
	end
end

local function inspect(
	npc: Body.Npc,
	round: Rounds.Round,
	card: Visits.Card,
	station: Rounds.Station,
	side: number
): Record.Pose
	local facing = station.front
	local weight = 0
	for _, beat in card do
		weight += beat.weight
	end
	local unit = (round.pause + rng:NextNumber(0, READING_SECONDS)) / weight
	for _, beat in card do
		if not npc.model:IsDescendantOf(workspace) then
			break
		end
		if beat.shot then
			gesture(npc, round)
		else
			local target = if beat.command
				then assert(station.command, "command check off centre")
				elseif beat.across then assert(station.across, "missing opposite display")
				else station.front
			if target ~= facing then
				travel(
					npc,
					sight(facing),
					sight(target),
					if beat.command or facing == station.command then TURN_SECONDS * 2 else TURN_SECONDS
				)
				facing = target
			end
			if not npc.model:IsDescendantOf(workspace) then
				break
			end
			local duration = unit * beat.weight
			npc.model:SetAttribute(Idle.Beat, Idle.encode(workspace:GetServerTimeNow(), duration, beat, side))
			task.wait(duration)
			if npc.model:IsDescendantOf(workspace) then
				npc.model:SetAttribute(Idle.Beat, nil)
			end
		end
	end
	return sight(facing)
end

local function observe(npc: Body.Npc, round: Rounds.Round)
	local deck = Visits.new(round.pool)
	local function draw(n: number): number
		return rng:NextInteger(1, n)
	end
	local current, previous = 0, nil :: number?
	local side = if draw(2) == 1 then -1 else 1
	local station = round.station(current, side)
	pivot(npc, sight(station.front))
	task.wait(rng:NextNumber(cfg.Fade, READING_SECONDS))
	local card = Visits.draw(deck, draw)
	while npc.model:IsDescendantOf(workspace) do
		local from = inspect(npc, round, card, station, side)
		if not npc.model:IsDescendantOf(workspace) then
			return
		end
		card = Visits.draw(deck, draw)
		previous, current = current, Rounds.nextStation(round, card, current, previous, draw)
		side = if draw(2) == 1 then -1 else 1
		station = round.station(current, side)
		walk(npc, from, sight(station.front))
	end
end

local function start(parent: Instance, round: Rounds.Round)
	local Physics = require("./DataCentreStaffPhysics")
	local retry = cfg.BuildRetry
	local function alive(): boolean
		return parent:IsDescendantOf(workspace)
	end
	Retry.post(retry.Tries, retry.Gap, alive, function()
		local npc, reason = Body.spawn(round.look, House.build, cfg)
		if npc == nil then
			warn("DataCentreStaff: cannot build", round.look.name, reason)
			return false
		end
		if not alive() then
			npc.model:Destroy()
			return true
		end
		npc.humanoid.EvaluateStateMachine = false
		Physics.prepare(npc.model)
		npc.model:SetAttribute(Idle.Attribute, rng:NextNumber(0, 2 * math.pi))
		local stop = round.stops[1]
		Body.enter(npc, Body.facing(world(stop.u, stop.v, stop.h), world(stop.aimU, stop.aimV, stop.h)), parent)
		if alive() then
			Body.hold(npc, true)
			observe(npc, round)
		end
		return true
	end, task.wait)
end

for _, round in Rounds.make(plan, displays, racks.Pitch, cfg.Anim) do
	task.spawn(start, centre, round)
end

-- A custom rig has no wardrobe or shared animation slots. Load it in
-- its own task so a failed constructor cannot interrupt the human rounds.
task.spawn(function()
	require("./DataCentreRobot").start(centre, world, Kit, plan, racks)
end)
