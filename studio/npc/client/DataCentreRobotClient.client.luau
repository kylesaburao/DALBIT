--!strict
-- Only the server Humanoid and its root stream. Fit a local shell on
-- approach, seeking the current stroke before it becomes visible.
local Collection = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Scope = require("../DalbitShared/Scope")
local Kit = require("../DalbitShared/Kit")
local Motion = require("./DataCentreRobotMotion")
local Rig = require("./DataCentreRobotRig")
local Work = require("./DataCentreRobotWork")
local owner = Scope.new()
local data = Kit.DataCentre
local CHECK_SECONDS = 0.12 -- stage nearby builds on separate beats
local FADE_SECONDS = 0.5 -- arriving by lift or streaming in at close range

type Shell = {
	rig: Rig.Body,
	frames: { Motion.Frame },
	index: number,
	alpha: number,
	parts: { BasePart },
	shown: number,
	born: number,
}
type Station = {
	model: Model,
	root: BasePart,
	phase: number,
	epoch: number,
	ordinal: number,
	targets: { Motion.Target },
	shell: Shell?,
}
local stations: { [Instance]: Station } = {}

local function blend(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function rotate(joint: Weld, angle: CFrame)
	local goal = angle + joint.C0.Position
	if joint.C0 ~= goal then
		joint.C0 = goal
	end
end

local function stride(rig: Rig.Body, a: Motion.Foot, b: Motion.Foot, t: number)
	local side = b.side
	rotate(rig.legs[side], CFrame.Angles(0, blend(a.yaw, b.yaw, t), 0))
	local boot = rig.boots[side]
	local slide = CFrame.new(rig.slopes[side] * (blend(a.lift, b.lift, t) / rig.scale))
	if boot.C0 ~= slide then
		boot.C0 = slide
	end
end

local function pose(shell: Shell, now: number, phase: number)
	local index, t = Motion.sample(shell.frames, now, phase)
	if index == shell.index and t == shell.alpha then
		return -- the entire dwell, even in a long read
	end
	local a = shell.frames[math.max(1, index - 1)]
	local b = shell.frames[index]
	local seek = index ~= shell.index
	shell.index, shell.alpha = index, t
	local rig = shell.rig
	if seek or a.waist ~= b.waist or a.gaze ~= b.gaze then
		local waist = blend(a.waist, b.waist, t)
		rotate(rig.waist, CFrame.Angles(0, waist, 0))
		rotate(rig.pan, CFrame.Angles(0, blend(a.gaze.yaw, b.gaze.yaw, t) - waist, 0))
		rotate(rig.neck, CFrame.Angles(blend(a.gaze.pitch, b.gaze.pitch, t), 0, 0))
	end
	if seek or a.left ~= b.left or a.right ~= b.right then
		rotate(rig.pelvis, CFrame.Angles(0, blend(a.pelvis, b.pelvis, t), 0))
		stride(rig, a.left, b.left, t)
		stride(rig, a.right, b.right, t)
	end
	local from, to = a.arm, b.arm
	if seek or from ~= to then
		local arm = rig.arm
		rotate(arm.shoulder, CFrame.Angles(blend(from.shoulder, to.shoulder, t), 0, 0))
		rotate(arm.elbow, CFrame.Angles(blend(from.elbow, to.elbow, t), 0, 0))
		rotate(arm.hand.wrist, CFrame.Angles(blend(from.wrist, to.wrist, t), 0, 0))
		rotate(arm.hand.roll, CFrame.Angles(0, blend(from.roll, to.roll, t), 0))
		local grip = blend(from.grip, to.grip, t)
		for i, digit in arm.hand.fingers do
			rotate(digit, CFrame.Angles(0, 0, if i == 2 then -grip else grip))
		end
	end
end

local function show(shell: Shell, amount: number)
	if amount ~= shell.shown then
		for _, part in shell.parts do
			part.LocalTransparencyModifier = 1 - amount
		end
		shell.shown = amount
	end
end

local function fit(station: Station, now: number)
	local frames = Motion.frames(Work.make(station.targets, station.ordinal))
	local rig = Rig.make(Kit, station.root, station.targets[1].x)
	local shell: Shell = { rig = rig, frames = frames, index = 0, alpha = 0, parts = {}, shown = -1, born = now }
	for _, piece in rig.model:GetChildren() do
		if piece:IsA("BasePart") then
			table.insert(shell.parts, piece)
		end
	end
	show(shell, 0)
	pose(shell, now - station.epoch, station.phase)
	station.shell = shell
	rig.model.Parent = station.model
end

local function release(station: Station)
	if station.shell ~= nil then
		station.shell.rig.model:Destroy()
		station.shell = nil
	end
end

local function add(model: Instance)
	if not model:IsA("Model") or stations[model] ~= nil then
		return
	end
	local root = model.PrimaryPart
	local ordinal = model:GetAttribute(Motion.Ordinal)
	local phase = model:GetAttribute(Motion.Phase)
	local epoch = model:GetAttribute(Motion.Epoch)
	if root == nil or typeof(ordinal) ~= "number" or typeof(phase) ~= "number" or typeof(epoch) ~= "number" then
		warn("DataCentreRobotClient: incomplete station", model)
		return
	end
	local targets: { Motion.Target } = {}
	for _, key in Motion.Combs do
		local aim = model:GetAttribute(key)
		if typeof(aim) ~= "Vector3" then
			warn("DataCentreRobotClient: missing comb", key, model)
			return
		end
		table.insert(targets, { x = aim.X, height = aim.Y, depth = aim.Z })
	end
	stations[model] = { model = model, root = root, ordinal = ordinal, epoch = epoch, phase = phase, targets = targets }
end

local function remove(model: Instance)
	local station = stations[model]
	if station ~= nil then
		release(station)
		stations[model] = nil
	end
end

local function approach(camera: Vector3, now: number)
	local nearest: Station? = nil
	local best = math.huge
	for _, station in stations do
		local shell = station.shell
		local distance = (station.root.Position - camera).Magnitude * data.MetresPerStud
		local keep, visibility = Motion.visibility(distance, camera.Y - data.MachineY, shell ~= nil)
		if not keep then
			release(station)
		elseif shell ~= nil then
			show(shell, math.min(visibility, (now - shell.born) / FADE_SECONDS))
		elseif distance < best then
			nearest, best = station, distance
		end
	end
	if nearest ~= nil then
		fit(nearest, now)
	end
end

local nextCheck = 0
owner:add(Collection:GetInstanceAddedSignal(Motion.Tag):Connect(add))
owner:add(Collection:GetInstanceRemovedSignal(Motion.Tag):Connect(remove))
for _, model in Collection:GetTagged(Motion.Tag) do
	add(model)
end
owner:add(RunService.Heartbeat:Connect(function()
	local camera = workspace.CurrentCamera
	if camera == nil or next(stations) == nil then
		return
	end
	local now = workspace:GetServerTimeNow()
	if now >= nextCheck then
		nextCheck = now + CHECK_SECONDS
		approach(camera.CFrame.Position, now)
	end
	for _, station in stations do
		local shell = station.shell
		if shell ~= nil and shell.shown > 0 then
			pose(shell, now - station.epoch, station.phase)
		end
	end
end))
owner:add(script.Destroying:Connect(function()
	owner:clean()
	for model in stations do
		remove(model)
	end
end))
