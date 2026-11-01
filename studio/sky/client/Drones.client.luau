--!strict
-- The drone light show on each client (brief 34, docs/detail-notes/b5-features-design.md section 1): two mirrored
-- swarms of DroneConfig.Count neon spheres each (no lights), the south one about plan (-20, -920) and the north one
-- about plan (170, 900) (DroneConfig.Swarms), moved here from the server's clock so every player sees the same show.
-- While SkySync's DronesStart <= now < DronesEnd (DroneShow.live) the swarms run DroneShow's timeline from
-- DronesStart: they rise as scattered stars, form the full moon, the 달빛 MOONLIGHT wordmark, a grill table with three
-- rising wisps and a heart, scatter into stars again and sink away (DroneConfig.Sequence). Each drone flies its own
-- way (DroneFlight, the same for both swarms): it takes off at its own moment in a move, flies a gentle curve, passes
-- its place a little and brakes back, all inside DroneConfig.Move, and it drifts all the time on its own wobble, the
-- shared breeze and the gusts that sweep across the shape. A drone is SkySync.Drones' Cool (the lift displays' LED
-- white) or, in the moon and the grill's embers, its Warm (the embers' gold), taking the coming shape's colour halfway
-- through its own flight; the drones fade in as they rise and out as they sink.
-- Each sphere carries its glow (DroneConfig.Glow): a camera-facing, self-lit BillboardGui holding one soft image in
-- the drone's colour, which rises a little (DroneFlight.twinkle) as a gust passes. The parts are made once, anchored,
-- with no collision, queries, touches or shadows, in a folder (SkyNames.Inst.Drones) that stands in the Workspace only
-- while a show is live. Each frame of a show moves all of them in one workspace:BulkMoveTo into arrays made once, and
-- writes a colour, a fade or a glow only where its step changed. The script wakes on DronesStart and DronesEnd
-- changing, and at a show's end, so nothing runs between shows; a show stopped early (DronesEnd moved to now) takes
-- the folder out at once. Reduce motion changes nothing in the show (the user).
-- Script at ReplicatedStorage.DalbitSky.Drones (RunContext Client). Mirror of studio/sky/client/Drones.client.luau in
-- the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local N = require("./SkyNames")
local DroneConfig = require("./DroneConfig")
local DroneShow = require("./DroneShow")
local DroneFlight = require("./DroneFlight")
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
local drones = DroneFlight.drones(DroneConfig)
local gusts = DroneFlight.gusts(DroneConfig, timeline.length)
local litSteps = DroneConfig.LitSteps
local count = DroneConfig.Count
local glow = DroneConfig.Glow

-- each swarm in the world: its centre and one stud of the show's u (across), v (up) and w (toward the viewers), as
-- DroneShow.place lays a point out
type Frame = { centre: Vector3, u: Vector3, v: Vector3, w: Vector3 }
local swarms: { Frame } = {}
for _, swarm in DroneConfig.Swarms do
	table.insert(swarms, {
		centre = V.Origin + V.PlanX * swarm.x + V.PlanY * swarm.y + V.PlanZ * swarm.z,
		u = V.PlanX * -swarm.toward,
		v = V.PlanZ,
		w = V.PlanY * swarm.toward,
	})
end

-- drone k of swarm s is part (s - 1) * count + k: both swarms fly the same drones, mirrored
local folder = Instance.new("Folder")
folder.Name = N.Inst.Drones
local parts: { BasePart } = {}
local glows: { ImageLabel } = {}
local frames: { CFrame } = {}
local warmNow: { boolean } = {} -- each drone's colour as set: true warm, false cool
local glowNow: { number } = {} -- each drone's glow step as set (-1 none yet)
for s, at in swarms do
	for k, point in shapes[1] do
		local i = (s - 1) * count + k
		local color = if point.warm then V.Warm else V.Cool
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Ball
		p.Material = Enum.Material.Neon
		p.Size = Vector3.one * DroneConfig.Size
		p.Color = color
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Transparency = 1
		p.CFrame = CFrame.new(at.centre + at.u * point.u + at.v * point.v + at.w * point.w)
		-- the glow: a soft image facing the camera, self-lit, as the part's child so the bulk move carries it
		local board = Instance.new("BillboardGui")
		board.Size = UDim2.fromScale(DroneConfig.Size * glow.size, DroneConfig.Size * glow.size)
		board.LightInfluence = 0
		board.Brightness = glow.brightness
		local image = Instance.new("ImageLabel")
		image.Size = UDim2.fromScale(1, 1)
		image.BackgroundTransparency = 1
		image.Image = glow.texture
		image.ImageColor3 = color
		image.ImageTransparency = 1
		image.Parent = board
		board.Parent = p
		p.Parent = folder
		parts[i], glows[i], frames[i] = p, image, p.CFrame
		warmNow[i], glowNow[i] = point.warm, -1
	end
end

local litNow = -1 -- the fade step last written (none yet)
local beat: RBXScriptConnection? = nil -- the frame's update while a show is live
local ending: thread? = nil -- the wake at the live show's end
local showStart = 0 -- the live show's DronesStart

-- one drone's colour and glow step, written only when they change
local function shade(i: number, warm: boolean, step: number)
	if warmNow[i] ~= warm then
		warmNow[i] = warm
		local color = if warm then V.Warm else V.Cool
		parts[i].Color = color
		glows[i].ImageColor3 = color
	end
	if glowNow[i] ~= step then
		glowNow[i] = step
		glows[i].ImageTransparency = 1 - step / litSteps
	end
end

-- the swarms at `t` seconds into the show: every drone on its own flight with its drift, in one bulk move; each takes
-- the coming shape's colour halfway through its own flight, and its glow rises a little as a gust passes
local function frame(t: number)
	local from, to, f, dropFrom, dropTo, lit = DroneShow.at(timeline, t)
	local a, b = shapes[from], shapes[to]
	local step = math.round(lit * litSteps)
	if step ~= litNow then
		litNow = step
		for _, part in parts do
			part.Transparency = 1 - step / litSteps
		end
	end
	for k, drone in drones do
		local u, v, w, q = DroneFlight.travel(DroneConfig, drone, f, a[k], b[k], dropFrom, dropTo)
		local du, dv, dw, level = DroneFlight.drift(DroneConfig, drone, gusts, t, u)
		u, v, w = u + du, v + dv, w + dw
		local warm = if q < 0.5 then a[k].warm else b[k].warm
		local shine = math.round(lit * (glow.alpha + DroneFlight.twinkle(DroneConfig, drone, t, level)) * litSteps)
		for s, at in swarms do
			local i = (s - 1) * count + k
			frames[i] = CFrame.new(at.centre + at.u * u + at.v * v + at.w * w)
			shade(i, warm, shine)
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

local function stop()
	if beat ~= nil then
		beat:Disconnect()
		beat = nil
	end
	folder.Parent = nil
	litNow = -1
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
