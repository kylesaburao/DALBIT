-- Grill table response to seating (README section 11): while anyone sits at this table
-- an indoor hood lowers HOOD_DROP and its light (if it has one) warms; a terrace vent
-- rises VENT_RISE. Both return when the last seat empties. The hood's rod keeps its top
-- on the raft and the vent's posts keep their bottoms on the table top; both lengthen.
-- The grill's own sizzle (Systems.Sound; DECISIONS 5d-11) eases with them from Kit.Sound.Sizzle's
-- rest to its seated volume: the fader of the carrier the table's Sizzle attribute names, in the
-- building's Sound folder (none in the vertical slice, which has no sound).
-- Template: Build.grillTable clones it into a table model. Mirror of
-- studio/build/Build/SeatResponse.server.luau in the project folder.
local TweenService = game:GetService("TweenService")
local Kit = require(game:GetService("ServerStorage").DalbitBuild.Kit)

local tableModel = script.Parent
local hood = tableModel:FindFirstChild("HoodAssembly")
local assembly = hood or tableModel:FindFirstChild("VentAssembly")
local body = hood and hood:FindFirstChild("Hood")
local light = body and body:FindFirstChild("HoodLight")
local shift = hood and -Kit.Detail.HOOD_DROP or Kit.Detail.VENT_RISE
local info = TweenInfo.new(Kit.Detail.TWEEN_TIME, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

-- parts that stretch (vertical, along world Y) instead of moving: the rod or the posts
local function stretches(p)
	return p.Name == "Rod" or string.match(p.Name, "^Post_") ~= nil
end

local moving, stretching = {}, {}
for _, p in assembly:GetDescendants() do
	if p:IsA("BasePart") then
		if stretches(p) then
			stretching[p] = { p.CFrame, p.Size }
		else
			moving[p] = p.CFrame
		end
	end
end
local restColor = light and light.Color

-- the Sound folder beside this table's system folder, up the table's ancestors
local sizzle = nil
local key = tableModel:GetAttribute("Sizzle")
local up = tableModel.Parent
while key and up and not sizzle do
	local sound = up:FindFirstChild("Sound")
	local c = sound and sound:FindFirstChild(key, true)
	sizzle = c and c:FindFirstChild("Fader")
	up = up.Parent
end

local seats = {}
for _, d in tableModel:GetDescendants() do
	if d:IsA("Seat") then
		table.insert(seats, d)
	end
end

local moved = false
local function update()
	local occupied = false
	for _, s in seats do
		if s.Occupant then
			occupied = true
			break
		end
	end
	if occupied == moved then
		return
	end
	moved = occupied
	local dz = occupied and shift or 0
	local offset = CFrame.new(0, dz, 0)
	for p, cf in moving do
		TweenService:Create(p, info, { CFrame = offset * cf }):Play()
	end
	-- the fixed end stays put and the other end follows the moving parts
	for p, rest in stretching do
		TweenService:Create(p, info, {
			Size = rest[2] + Vector3.new(0, math.abs(dz), 0),
			CFrame = CFrame.new(0, dz / 2, 0) * rest[1],
		}):Play()
	end
	if light then
		TweenService:Create(light, info, { Color = occupied and Kit.LightColorSeated or restColor }):Play()
	end
	if sizzle then
		local Z = Kit.Sound.Sizzle
		TweenService:Create(sizzle, info, { Volume = occupied and Z.seated or Z.rest }):Play()
	end
end

for _, s in seats do
	s:GetPropertyChangedSignal("Occupant"):Connect(update)
end
