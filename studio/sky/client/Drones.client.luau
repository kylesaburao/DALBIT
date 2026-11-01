--!strict
-- The drone light show on each client (brief 34, docs/detail-notes/b5-features-design.md section 1): two mirrored
-- swarms of DroneConfig.Count neon spheres each (no lights), the south one about plan (-20, -720) and the north one
-- about plan (170, 900) (DroneConfig.Swarms), moved here from the server's clock so every player sees the same show.
-- While SkySync's DronesStart <= now < DronesEnd (DroneShow.live) the swarms run DroneShow's timeline from
-- DronesStart: they rise as scattered stars, form the full moon, the 달빛 MOONLIGHT wordmark, a grill table with three
-- rising wisps and a heart, scatter into stars again and sink away (DroneConfig.Sequence). A drone is SkySync.Drones'
-- Cool (the lift displays' LED white) or, in the moon and the grill's embers, its Warm (the embers' gold), taking the
-- coming shape's colour halfway through each move; the drones fade in as they rise and out as they sink.
-- The parts are made once, anchored, with no collision, queries, touches or shadows, in a folder (SkyNames.Inst.Drones)
-- that stands in the Workspace only while a show is live. Each frame of a show moves all of them in one
-- workspace:BulkMoveTo into arrays made once. The script wakes on DronesStart and DronesEnd changing, and at a show's
-- end, so nothing runs between shows.
-- Script at ReplicatedStorage.DalbitSky.Drones (RunContext Client). Mirror of studio/sky/client/Drones.client.luau in
-- the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local N = require("./SkyNames")
local DroneConfig = require("./DroneConfig")
local DroneShow = require("./DroneShow")
local ATTR = N.Attr

local sync = ReplicatedStorage:WaitForChild(N.Inst.SkySync)
local values = sync:WaitForChild(N.Inst.Drones)

-- SkySync.Drones' values (SkyDrones, from Kit)
type Values = {
	Cool: Color3,
	Warm: Color3,
	Origin: Vector3,
	PlanX: Vector3,
	PlanY: Vector3,
	PlanZ: Vector3,
}
local V = values:GetAttributes() :: Values

local shapes = DroneShow.shapes(DroneConfig)
local timeline = DroneShow.timeline(DroneConfig)
local litSteps = DroneConfig.LitSteps

-- a plan point in the world
local function world(x: number, y: number, z: number): Vector3
	return V.Origin + V.PlanX * x + V.PlanY * y + V.PlanZ * z
end

-- every drone's place in every shape (by the sequence's index), and whether it is warm there; drones of both swarms
-- in one list
local places: { { Vector3 } } = {}
local warmth: { { boolean } } = {}
for s, points in shapes do
	places[s], warmth[s] = {}, {}
	for _, swarm in DroneConfig.Swarms do
		for _, p in points do
			table.insert(places[s], world(DroneShow.place(swarm, p, 0)))
			table.insert(warmth[s], p.warm)
		end
	end
end
local down = -V.PlanZ -- one stud of drop

local folder = Instance.new("Folder")
folder.Name = N.Inst.Drones
local parts: { BasePart } = {}
local frames: { CFrame } = {}
local warmNow: { boolean } = {} -- each drone's colour as set: true warm, false cool
for i, at in places[1] do
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Material = Enum.Material.Neon
	p.Size = Vector3.one * DroneConfig.Size
	p.Color = if warmth[1][i] then V.Warm else V.Cool
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.CFrame = CFrame.new(at)
	p.Parent = folder
	parts[i] = p
	frames[i] = p.CFrame
	warmNow[i] = warmth[1][i]
end

local litNow = -1 -- the fade step last written (none yet)
-- the swarm's state last moved to (shapes, alpha and drop): a hold moves nothing
local lastFrom, lastTo, lastAlpha, lastDrop = 0, 0, -1, -1
local beat: RBXScriptConnection? = nil -- the frame's update while a show is live
local ending: thread? = nil -- the wake at the live show's end
local showStart = 0 -- the live show's DronesStart

-- every drone between its places in shapes `from` and `to`, `alpha` of the way, `drop` studs down, in one bulk move;
-- each takes the coming shape's colour halfway
local function move(from: number, to: number, alpha: number, drop: number)
	local a, b = places[from], places[to]
	local warmTo = if alpha < 0.5 then warmth[from] else warmth[to]
	local offset = down * drop
	for i, part in parts do
		frames[i] = CFrame.new(a[i]:Lerp(b[i], alpha) + offset)
		if warmNow[i] ~= warmTo[i] then
			warmNow[i] = warmTo[i]
			part.Color = if warmTo[i] then V.Warm else V.Cool
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- the swarm at `t` seconds into the show
local function frame(t: number)
	local from, to, alpha, drop, lit = DroneShow.at(timeline, t)
	if from ~= lastFrom or to ~= lastTo or alpha ~= lastAlpha or drop ~= lastDrop then
		lastFrom, lastTo, lastAlpha, lastDrop = from, to, alpha, drop
		move(from, to, alpha, drop)
	end
	local step = math.round(lit * litSteps)
	if step ~= litNow then
		litNow = step
		for _, part in parts do
			part.Transparency = 1 - step / litSteps
		end
	end
end

local function stop()
	if beat ~= nil then
		beat:Disconnect()
		beat = nil
	end
	folder.Parent = nil
	litNow, lastAlpha = -1, -1
end

-- follow SkySync: run the show while it is live, from its start, and wake at its end
local function follow()
	if ending ~= nil then
		task.cancel(ending)
		ending = nil
	end
	local start, finish = sync:GetAttribute(ATTR.DronesStart), sync:GetAttribute(ATTR.DronesEnd)
	local now = workspace:GetServerTimeNow()
	if not DroneShow.live(now, start, finish) then
		stop()
		return
	end
	showStart = start :: number
	ending = task.delay((finish :: number) - now, function()
		ending = nil
		follow()
	end)
	if beat == nil then
		folder.Parent = workspace
		beat = RunService.Heartbeat:Connect(function()
			frame(workspace:GetServerTimeNow() - showStart)
		end)
	end
end

local connections: { RBXScriptConnection } = {
	sync:GetAttributeChangedSignal(ATTR.DronesStart):Connect(follow),
	sync:GetAttributeChangedSignal(ATTR.DronesEnd):Connect(follow),
}
follow()

-- this script's connections and its parts end with it
table.insert(
	connections,
	script.Destroying:Connect(function()
		for _, c in connections do
			c:Disconnect()
		end
		if ending ~= nil then
			task.cancel(ending)
		end
		stop()
		folder:Destroy()
	end)
)
