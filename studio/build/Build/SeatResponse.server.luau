--!strict
-- Grill table response to seating (README section 11): while anyone sits at this table
-- an indoor hood lowers HOOD_DROP and its light (if it has one) warms; a terrace vent
-- rises VENT_RISE. Both return when the last seat empties. The hood's rod keeps its top
-- on the raft and the vent's posts keep their bottoms on the table top; both lengthen.
-- The grill's own sizzle (Build.sizzle; DECISIONS 5d-11) eases with them from Kit.Sound.Sizzle's
-- rest to its seated volume: the fader the table's ObjectValue Sizzle names.
-- The table's part and child names come from BuildNames.GrillTables (ReplicatedStorage.DalbitShared.BuildNames);
-- Kit is ServerStorage's (PlaceNames.Build).
-- Template: Build.grillTable clones it into a table model. Mirror of
-- studio/build/Build/SeatResponse.server.luau in the project folder.
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- the names this script needs before it has the names: the clients' shared folder (PlaceNames.Shared) and the names
-- modules in it
local SHARED = "DalbitShared"
local PLACE_NAMES = "PlaceNames"
local BUILD_NAMES = "BuildNames"
type PlaceNames = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
type BuildNames = typeof(require(ReplicatedStorage.DalbitShared.BuildNames))
type Kit = typeof(require(ServerStorage.DalbitBuild.Kit))
local shared = ReplicatedStorage:WaitForChild(SHARED)
local PlaceNames = require(shared:WaitForChild(PLACE_NAMES)) :: PlaceNames
local BuildNames = require(shared:WaitForChild(BUILD_NAMES)) :: BuildNames
local Kit = require(ServerStorage:WaitForChild(PlaceNames.Build):WaitForChild(PlaceNames.Kit)) :: Kit
local G = BuildNames.GrillTables

local tableModel = script.Parent :: Instance
local hood = tableModel:FindFirstChild(G.Hood)
local assembly = if hood ~= nil then hood else tableModel:FindFirstChild(G.Vent)
local body = if hood ~= nil then hood:FindFirstChild(G.HoodBody) else nil
local lightChild = if body ~= nil then body:FindFirstChild(G.HoodLight) else nil
local light = if lightChild ~= nil and lightChild:IsA("Light") then lightChild else nil
local shift: number = if hood ~= nil then -Kit.Detail.HOOD_DROP else Kit.Detail.VENT_RISE
local info = TweenInfo.new(Kit.Detail.TWEEN_TIME, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

-- parts that stretch (vertical, along world Y) instead of moving: the rod or the posts
local function stretches(p: BasePart): boolean
	return p.Name == G.Rod or string.sub(p.Name, 1, #G.PostPrefix) == G.PostPrefix
end

local moving: { [BasePart]: CFrame } = {}
local stretching: { [BasePart]: { cframe: CFrame, size: Vector3 } } = {}
for _, p in (assembly :: Instance):GetDescendants() do
	if p:IsA("BasePart") then
		if stretches(p) then
			stretching[p] = { cframe = p.CFrame, size = p.Size }
		else
			moving[p] = p.CFrame
		end
	end
end
local restColor = if light ~= nil then light.Color else nil

-- the grill's sizzle fader (Build.sizzle; none in the vertical slice, which has no sound)
local ref = tableModel:FindFirstChild(G.Sizzle)
local sizzle = if ref ~= nil and ref:IsA("ObjectValue") then ref.Value else nil

local seats: { Seat } = {}
for _, d in tableModel:GetDescendants() do
	if d:IsA("Seat") then
		table.insert(seats, d)
	end
end

local moved = false
local function update()
	local occupied = false
	for _, s in seats do
		if s.Occupant ~= nil then
			occupied = true
			break
		end
	end
	if occupied == moved then
		return
	end
	moved = occupied
	local dz = if occupied then shift else 0
	local offset = CFrame.new(0, dz, 0)
	for p, cf in moving do
		TweenService:Create(p, info, { CFrame = offset * cf }):Play()
	end
	-- the fixed end stays put and the other end follows the moving parts
	for p, rest in stretching do
		TweenService:Create(p, info, {
			Size = rest.size + Vector3.new(0, math.abs(dz), 0),
			CFrame = CFrame.new(0, dz / 2, 0) * rest.cframe,
		}):Play()
	end
	if light ~= nil then
		TweenService:Create(light, info, { Color = if occupied then Kit.LightColorSeated else restColor }):Play()
	end
	if sizzle ~= nil then
		local Z = Kit.Sound.Sizzle
		TweenService:Create(sizzle, info, { Volume = if occupied then Z.seated else Z.rest }):Play()
	end
end

for _, s in seats do
	s:GetPropertyChangedSignal("Occupant"):Connect(update)
end
