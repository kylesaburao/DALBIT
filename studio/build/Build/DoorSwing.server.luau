--!strict
-- Swing door (DECISIONS F17, the bookcase doors, and the ECLIPSE flush door): a leaf part, or a
-- model of leaf parts, built parked open. Walls.swing sets its attributes: Hinge (a world point on
-- the hinge axis), HingeAxis, OpenYaw and ClosedYaw (degrees about the axis from the closed leaf;
-- the built state is OpenYaw), Reach (the leaf's width), SwingTime and AutoClose (seconds). At run
-- start it swings closed. A ProximityPrompt in it opens it; it swings closed again AutoClose seconds
-- after the last character within Reach of the hinge has left. While the attribute HoldOpen is true
-- (the pathfinding gate sets it) it opens and stays open. Its colliding parts stop colliding while
-- it moves. The parts under each ObjectValue named "Carry" in it (a bookcase's books) move with it.
-- It publishes its state in the attribute Open (true from the moment it starts opening until it
-- starts closing), which MusicRooms reads for the doors into ECLIPSE (the flush door, the UMBRA bookcase).
-- Each swing after run start (its silent closing) plays the door's AudioPlayer DoorOpen or
-- DoorClose from the leaf (Walls.swing, Kit.Sound.Doors), if it has one.
-- Every name it reads or writes comes from BuildNames.Doors (ReplicatedStorage.DalbitShared.BuildNames).
-- Template: Walls.swing clones it into each door. Mirror of
-- studio/build/Build/DoorSwing.server.luau in the project folder.
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- the names this script needs before it has the names: the clients' shared folder (PlaceNames.Shared) and the build's
-- names module in it
local SHARED = "DalbitShared"
local BUILD_NAMES = "BuildNames"
-- Roblox's name for a character's root part
local ROOT_PART = "HumanoidRootPart"
type BuildNames = typeof(require(ReplicatedStorage.DalbitShared.BuildNames))
local BuildNames = require(ReplicatedStorage:WaitForChild(SHARED):WaitForChild(BUILD_NAMES)) :: BuildNames
local A = BuildNames.Doors.Attr
local ServerStorage = game:GetService("ServerStorage")
local BUILD = "DalbitBuild"
local CLEARANCE = "DoorClearance"
type ClearanceApi = typeof(require(ServerStorage.DalbitBuild.DoorClearance))
local Clearance = require(ServerStorage:WaitForChild(BUILD):WaitForChild(CLEARANCE)) :: ClearanceApi

local door = script.Parent :: Instance
local hinge = door:GetAttribute(A.Hinge) :: Vector3
local axis = door:GetAttribute(A.HingeAxis) :: Vector3
local openYaw, closedYaw = door:GetAttribute(A.OpenYaw) :: number, door:GetAttribute(A.ClosedYaw) :: number
local reach = door:GetAttribute(A.Reach) :: number
local autoClose = door:GetAttribute(A.AutoClose) :: number
local info = TweenInfo.new(door:GetAttribute(A.SwingTime) :: number, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

-- every part that swings, with its built (open) CFrame and whether it collides at rest
type Swung = { part: BasePart, cf: CFrame, collide: boolean }
local parts: { Swung } = {}
local function collect(root: Instance)
	local list = root:GetDescendants()
	table.insert(list, root)
	for _, p in list do
		if p:IsA("BasePart") then
			table.insert(parts, { part = p, cf = p.CFrame, collide = p.CanCollide })
		end
	end
end
collect(door)
for _, c in door:GetChildren() do
	if c:IsA("ObjectValue") and c.Name == BuildNames.Doors.Carry and c.Value ~= nil then
		collect(c.Value)
	end
end

local span = { low = math.huge, high = -math.huge }
for _, leaf in parts do
	local size, cf = leaf.part.Size, leaf.cf
	local along = cf:VectorToObjectSpace(axis)
	Clearance.include(span, (cf.Position - hinge):Dot(axis), along.X * size.X, along.Y * size.Y, along.Z * size.Z)
end

local prompts: { ProximityPrompt } = {}
for _, d in door:GetDescendants() do
	if d:IsA("ProximityPrompt") then
		table.insert(prompts, d)
	end
end

-- the swing angle about the hinge axis, from the closed leaf
local pivot = CFrame.new(hinge)
local angle = Instance.new("NumberValue")
angle.Value = openYaw
angle.Changed:Connect(function(a: number)
	local r = pivot * CFrame.fromAxisAngle(axis, math.rad(a - openYaw)) * pivot:Inverse()
	for _, p in parts do
		p.part.CFrame = r * p.cf
	end
end)

local sounds: { [boolean]: Instance? } = {
	[true] = door:FindFirstChild(BuildNames.Doors.Sounds.Open),
	[false] = door:FindFirstChild(BuildNames.Doors.Sounds.Close),
}

local isOpen = true
local tween: Tween? = nil
local lastNear = os.clock()
local started = false
local function swing(open: boolean)
	isOpen = open
	door:SetAttribute(A.Open, open)
	local sound = if started then sounds[open] else nil
	if sound ~= nil and sound:IsA("AudioPlayer") then
		sound:Stop()
		sound.TimePosition = 0
		sound:Play()
	end
	lastNear = os.clock()
	if tween ~= nil then
		tween:Cancel()
	end
	for _, p in parts do
		p.part.CanCollide = false
	end
	for _, pr in prompts do
		pr.Enabled = not open
	end
	local t = TweenService:Create(angle, info, { Value = if open then openYaw else closedYaw })
	tween = t
	t.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed then
			for _, p in parts do
				p.part.CanCollide = p.collide
			end
		end
	end)
	t:Play()
end

-- a character's root within Reach of the hinge axis
local function anyoneNear()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character ~= nil then character:FindFirstChild(ROOT_PART) else nil
		if root ~= nil and root:IsA("BasePart") then
			local d = root.Position - hinge
			local height = d:Dot(axis)
			if Clearance.near(span, height, (d - axis * height).Magnitude, reach) then
				return true
			end
		end
	end
	return false
end

for _, pr in prompts do
	pr.Triggered:Connect(function()
		if not isOpen then
			swing(true)
		end
	end)
end
door:GetAttributeChangedSignal(A.HoldOpen):Connect(function()
	if door:GetAttribute(A.HoldOpen) and not isOpen then
		swing(true)
	end
	lastNear = os.clock()
end)
RunService.Heartbeat:Connect(function()
	if not isOpen or door:GetAttribute(A.HoldOpen) then
		return
	end
	if anyoneNear() then
		lastNear = os.clock()
	elseif os.clock() - lastNear >= autoClose then
		swing(false)
	end
end)

if not door:GetAttribute(A.HoldOpen) then
	swing(false)
end
started = true
