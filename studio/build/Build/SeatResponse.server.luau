-- Grill table response to seating (README section 11): while anyone sits at this table
-- the hood lowers slightly and its light warms; it returns when the last seat empties.
-- The rod keeps its top on the raft and lengthens as the hood drops.
-- Template: Build.grillTable clones it into a table model. Mirror of
-- studio/build/Build/SeatResponse.server.luau in the project folder.
local TweenService = game:GetService("TweenService")
local Kit = require(game:GetService("ServerStorage").DalbitBuild.Kit)

local tableModel = script.Parent
local assembly = tableModel:WaitForChild("HoodAssembly")
local light = assembly:WaitForChild("Hood"):WaitForChild("HoodLight")
local rod = assembly:WaitForChild("Rod")
local info = TweenInfo.new(Kit.Detail.TWEEN_TIME, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

local moving = {}
for _, p in assembly:GetDescendants() do
	if p:IsA("BasePart") and p ~= rod then
		moving[p] = p.CFrame
	end
end
local rodCFrame, rodSize = rod.CFrame, rod.Size
local restColor = light.Color

local seats = {}
for _, d in tableModel:GetDescendants() do
	if d:IsA("Seat") then
		table.insert(seats, d)
	end
end

local lowered = false
local function update()
	local occupied = false
	for _, s in seats do
		if s.Occupant then
			occupied = true
			break
		end
	end
	if occupied == lowered then
		return
	end
	lowered = occupied
	local drop = occupied and Kit.Detail.HOOD_DROP or 0
	local down = CFrame.new(0, -drop, 0)
	for p, cf in moving do
		TweenService:Create(p, info, { CFrame = down * cf }):Play()
	end
	-- rod: top stays at the raft, bottom follows the hood (the rod is vertical, along world Y)
	TweenService:Create(rod, info, {
		Size = rodSize + Vector3.new(0, drop, 0),
		CFrame = CFrame.new(0, -drop / 2, 0) * rodCFrame,
	}):Play()
	TweenService:Create(light, info, { Color = occupied and Kit.LightColorSeated or restColor }):Play()
end

for _, s in seats do
	s:GetPropertyChangedSignal("Occupant"):Connect(update)
end
