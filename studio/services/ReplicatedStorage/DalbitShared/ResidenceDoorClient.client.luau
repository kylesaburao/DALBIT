--!strict
-- Atomic residence doors are anchored and noncolliding. One client scan
-- considers every streamed player, including the local avatar immediately.
-- Only moving portals render, with no server writes or replicated strokes.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Door = require("./ResidenceDoor")
local Scope = require("./Scope")

type Leaf = { model: Model, closed: CFrame, shift: Vector3 }
type Portal = {
	frame: CFrame,
	halfWidth: number,
	halfHeight: number,
	wakeRadius: number,
	leaves: { Leaf },
	state: Door.State,
	last: number?,
}

local owner = Scope.new()
local portals: { [Instance]: Portal } = {}
local minY, maxY = math.huge, -math.huge
local boundsDirty = true
local moving: { [Portal]: boolean } = {}
local timer: thread? = nil
local render: RBXScriptConnection? = nil

local function read(model: Model): Portal?
	local sensor = model.PrimaryPart
	if sensor == nil then
		return nil
	end
	local frame = sensor.CFrame
	local leaves: { Leaf } = {}
	for _, child in model:GetChildren() do
		if child:IsA("Model") then
			local travel = child:GetAttribute(Door.Travel)
			local closed = child:GetAttribute(Door.Closed)
			if child.PrimaryPart == nil or type(travel) ~= "number" or typeof(closed) ~= "CFrame" then
				return nil
			end
			table.insert(leaves, { model = child, closed = frame * closed, shift = frame.RightVector * travel })
		end
	end
	if #leaves == 0 then
		return nil
	end
	local halfWidth = sensor.Size.X / 2
	return {
		frame = frame,
		halfWidth = halfWidth,
		halfHeight = sensor.Size.Y / 2,
		wakeRadius = Door.Wake + halfWidth,
		leaves = leaves,
		state = Door.new(),
	}
end

local function pose(p: Portal, fraction: number)
	if p.last ~= fraction then
		for _, leaf in p.leaves do
			leaf.model:PivotTo(leaf.closed + leaf.shift * fraction)
		end
		p.last = fraction
	end
end

local function update(p: Portal, now: number)
	local fraction, active = Door.pose(p.state, now)
	pose(p, fraction)
	if active then
		moving[p] = true
	else
		moving[p] = nil
	end
end

local function stopRender()
	if render ~= nil then
		render:Disconnect()
		render = nil
	end
end

local function frame()
	local now = os.clock()
	for p in moving do
		update(p, now)
	end
	if next(moving) == nil then
		stopRender()
	end
end

-- A single pass gathers positions and velocities once per scan, not once
-- per entrance. Keep both arrays between scans.
local positions: { Vector3 } = {}
local velocities: { Vector3 } = {}

local function contact(p: Portal): (number?, boolean)
	local earliest: number? = nil
	local near = false
	for i, position in positions do
		if (position - p.frame.Position).Magnitude <= p.wakeRadius then
			near = true
			local x = p.frame:PointToObjectSpace(position)
			local v = p.frame:VectorToObjectSpace(velocities[i])
			local eta = Door.approach(p.halfWidth, p.halfHeight, x.X, x.Y, x.Z, v.X, v.Z)
			if eta ~= nil and (earliest == nil or eta < earliest) then
				earliest = eta
			end
		end
	end
	return earliest, near
end

local function scan()
	timer = nil
	-- Refit once per streaming batch. Outside this span a root cannot
	-- reach any portal's wake sphere, even at the widest aperture.
	if boundsDirty then
		minY, maxY = math.huge, -math.huge
		for _, p in portals do
			local y = p.frame.Position.Y
			minY = math.min(minY, y - p.wakeRadius)
			maxY = math.max(maxY, y + p.wakeRadius)
		end
		boundsDirty = false
	end
	table.clear(positions)
	table.clear(velocities)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character ~= nil then character.PrimaryPart else nil
		if root ~= nil then
			local position = root.Position
			if position.Y >= minY and position.Y <= maxY then
				table.insert(positions, position)
				table.insert(velocities, root.AssemblyLinearVelocity)
			end
		end
	end
	local now = os.clock()
	local interval = Door.IdleScan
	for _, p in portals do
		local eta, near = contact(p)
		Door.step(p.state, now, eta)
		update(p, now)
		if near or p.state.target ~= 0 then
			interval = Door.Scan
		end
	end
	if render == nil and next(moving) ~= nil then
		render = RunService.RenderStepped:Connect(frame)
	end
	timer = task.delay(interval, scan)
end

local function stopScan()
	if timer ~= nil then
		task.cancel(timer)
		timer = nil
	end
end

local function add(inst: Instance)
	if not inst:IsA("Model") or not inst:IsDescendantOf(workspace) or portals[inst] ~= nil then
		return
	end
	local p = read(inst)
	if p == nil then
		warn("ResidenceDoorClient: incomplete pocket door", inst:GetFullName())
		return
	end
	portals[inst] = p
	boundsDirty = true
	stopScan()
	timer = task.defer(scan)
end

local function remove(inst: Instance)
	local p = portals[inst]
	if p ~= nil then
		portals[inst] = nil
		boundsDirty = true
		moving[p] = nil
		if inst:IsDescendantOf(workspace) then
			pose(p, 0)
		end
		if next(portals) == nil then
			stopScan()
			stopRender()
		end
	end
end

owner:add(function()
	for inst in portals do
		remove(inst)
	end
end)
owner:add(CollectionService:GetInstanceAddedSignal(Door.Tag):Connect(add))
owner:add(CollectionService:GetInstanceRemovedSignal(Door.Tag):Connect(remove))
owner:add(script.Destroying:Connect(function()
	owner:clean()
end))
for _, inst in CollectionService:GetTagged(Door.Tag) do
	add(inst)
end
