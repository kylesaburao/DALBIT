-- The lift stub's doors on each client (phase 6a; phase 5o, b1, replaces it with real cars): slides a lift door's two
-- leaves open while ReplicatedStorage.DalbitLiftState says it is open (Lift_<floor>_<index>, a server time), and shut
-- after. Client-side CFrames only: the Building's leaves are anchored and the server's stay shut, so nothing
-- replicates. The values are the Lifts module's attributes (from Kit.Lifts and Plan): each door's middle
-- (LiftDoor_<floor>_<index>), each floor's lobby path (LiftLobby_<floor>), LiftAxis (along the lobby walls), DoorName
-- and SlideTime.
--
-- A door's leaves are the DoorName parts in its floor's lobby (Building.Core.Core<floor>.LiftLobby) whose middle is
-- nearer its middle than any other door's; each slides along the wall away from the door's middle by its own width,
-- into the wall. The leaves are found again at each opening and closing, so a lobby streamed out and in again (a fresh,
-- shut copy) is handled.
-- Script (RunContext Client) at ReplicatedStorage.DalbitLifts.LiftStub. Mirror of studio/lifts/LiftStub.client.luau in
-- the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local state = ReplicatedStorage:WaitForChild("DalbitLiftState")
local dalbit = workspace:WaitForChild("Dalbit")

local function a(name)
	return state:GetAttribute(name)
end

-- an instance under root by a dotted path, or nil
local function find(root, path)
	local node = root
	for _, name in string.split(path, ".") do
		node = node and node:FindFirstChild(name)
	end
	return node
end

local closedAt = setmetatable({}, { __mode = "k" }) -- leaf -> its shut CFrame (the server's, which never moves)
local tweens = setmetatable({}, { __mode = "k" }) -- leaf -> its running slide

-- floor's door middles, by index
local function middles(floor)
	local out, i = {}, 1
	while a("LiftDoor_" .. floor .. "_" .. i) do
		out[i] = a("LiftDoor_" .. floor .. "_" .. i)
		i += 1
	end
	return out
end

-- the leaves of floor's door index, each with its shut CFrame recorded at first sight
local function leavesOf(floor, index)
	local building = dalbit:FindFirstChild("Building")
	local path = a("LiftLobby_" .. floor)
	local lobby = building and path and find(building, path)
	if not lobby then
		return {}
	end
	local mids = middles(floor)
	local out = {}
	for _, leaf in lobby:GetChildren() do
		if leaf.Name == a("DoorName") and leaf:IsA("BasePart") then
			local shut = closedAt[leaf] or leaf.CFrame
			closedAt[leaf] = shut
			local best, bestD = nil, math.huge
			for i, m in mids do
				local d = (shut.Position - m).Magnitude
				if d < bestD then
					best, bestD = i, d
				end
			end
			if best == index then
				table.insert(out, leaf)
			end
		end
	end
	return out
end

local function slide(floor, index, open)
	local mid = a("LiftDoor_" .. floor .. "_" .. index)
	local axis = a("LiftAxis")
	if not mid or not axis then
		return
	end
	local info = TweenInfo.new(a("SlideTime"), Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	for _, leaf in leavesOf(floor, index) do
		local shut = closedAt[leaf]
		local goal = shut
		if open then
			local side = if (shut.Position - mid):Dot(axis) >= 0 then 1 else -1
			local along = shut:VectorToObjectSpace(axis)
			local width = math.abs(along.X) * leaf.Size.X + math.abs(along.Y) * leaf.Size.Y + math.abs(along.Z) * leaf.Size.Z
			goal = shut + axis * side * width
		end
		if tweens[leaf] then
			tweens[leaf]:Cancel()
		end
		local t = TweenService:Create(leaf, info, { CFrame = goal })
		tweens[leaf] = t
		t:Play()
	end
end

-- per door: whether it is open here, and a token so a superseded close timer does nothing
local doors = {}

local function update(floor, index)
	local key = floor .. "_" .. index
	local d = doors[key] or { open = false, token = 0 }
	doors[key] = d
	d.token += 1
	local token = d.token
	local left = (a("Lift_" .. key) or 0) - workspace:GetServerTimeNow()
	if left <= 0 then
		if d.open then
			d.open = false
			slide(floor, index, false)
		end
		return
	end
	if not d.open then
		d.open = true
		slide(floor, index, true)
	end
	task.delay(left, function()
		if d.token == token and d.open then
			d.open = false
			slide(floor, index, false)
		end
	end)
end

local function changed(name)
	local floor, index = string.match(name, "^Lift_(%w+)_(%d+)$")
	if floor then
		update(floor, tonumber(index))
	end
end

state.AttributeChanged:Connect(changed)
for name in state:GetAttributes() do
	changed(name)
end
