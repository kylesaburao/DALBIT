-- Swing door (DECISIONS F17, the bookcase doors, and the ECLIPSE flush door): a leaf part, or a
-- model of leaf parts, built parked open. Walls.swing sets its attributes: Hinge (a world point on
-- the hinge axis), HingeAxis, OpenYaw and ClosedYaw (degrees about the axis from the closed leaf;
-- the built state is OpenYaw), Reach (the leaf's width), SwingTime and AutoClose (seconds). At run
-- start it swings closed. A ProximityPrompt in it opens it; it swings closed again AutoClose seconds
-- after the last character within Reach of the hinge has left. While the attribute HoldOpen is true
-- (the pathfinding gate sets it) it opens and stays open. Its colliding parts stop colliding while
-- it moves. The parts under each ObjectValue named "Carry" in it (a bookcase's books) move with it.
-- It publishes its state in the attribute Open (true from the moment it starts opening until it
-- starts closing), which ClubMuffle reads for the doors into ECLIPSE (the flush door, the UMBRA bookcase).
-- Each swing after run start (its silent closing) plays the door's AudioPlayer DoorOpen or
-- DoorClose from the leaf (Walls.swing, Kit.Sound.Doors), if it has one.
-- Template: Walls.swing clones it into each door. Mirror of
-- studio/build/Build/DoorSwing.server.luau in the project folder.
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local door = script.Parent
local hinge = door:GetAttribute("Hinge")
local axis = door:GetAttribute("HingeAxis")
local openYaw, closedYaw = door:GetAttribute("OpenYaw"), door:GetAttribute("ClosedYaw")
local reach = door:GetAttribute("Reach")
local autoClose = door:GetAttribute("AutoClose")
local info = TweenInfo.new(door:GetAttribute("SwingTime"), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

-- every part that swings, with its built (open) CFrame and whether it collides at rest
local parts = {}
local function collect(root)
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
	if c:IsA("ObjectValue") and c.Name == "Carry" and c.Value then
		collect(c.Value)
	end
end

local prompts = {}
for _, d in door:GetDescendants() do
	if d:IsA("ProximityPrompt") then
		table.insert(prompts, d)
	end
end

-- the swing angle about the hinge axis, from the closed leaf
local pivot = CFrame.new(hinge)
local angle = Instance.new("NumberValue")
angle.Value = openYaw
angle.Changed:Connect(function(a)
	local r = pivot * CFrame.fromAxisAngle(axis, math.rad(a - openYaw)) * pivot:Inverse()
	for _, p in parts do
		p.part.CFrame = r * p.cf
	end
end)

local sounds = { [true] = door:FindFirstChild("DoorOpen"), [false] = door:FindFirstChild("DoorClose") }

local isOpen, tween = true, nil
local lastNear = os.clock()
local started = false
local function swing(open)
	isOpen = open
	door:SetAttribute("Open", open)
	local sound = started and sounds[open]
	if sound then
		sound:Stop()
		sound.TimePosition = 0
		sound:Play()
	end
	lastNear = os.clock()
	if tween then
		tween:Cancel()
	end
	for _, p in parts do
		p.part.CanCollide = false
	end
	for _, pr in prompts do
		pr.Enabled = not open
	end
	tween = TweenService:Create(angle, info, { Value = open and openYaw or closedYaw })
	tween.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed then
			for _, p in parts do
				p.part.CanCollide = p.collide
			end
		end
	end)
	tween:Play()
end

-- a character's root within Reach of the hinge axis
local function anyoneNear()
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local d = root.Position - hinge
			if (d - axis * d:Dot(axis)).Magnitude <= reach then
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
door:GetAttributeChangedSignal("HoldOpen"):Connect(function()
	if door:GetAttribute("HoldOpen") and not isOpen then
		swing(true)
	end
	lastNear = os.clock()
end)
RunService.Heartbeat:Connect(function()
	if not isOpen or door:GetAttribute("HoldOpen") then
		return
	end
	if anyoneNear() then
		lastNear = os.clock()
	elseif os.clock() - lastNear >= autoClose then
		swing(false)
	end
end)

if not door:GetAttribute("HoldOpen") then
	swing(false)
end
started = true
