--!strict
-- Atomic residence doors have anchored leaves. One client scan
-- considers every streamed player, including the local avatar immediately.
-- Only moving portals render. Private doors receive each intentional
-- stroke by signal. Shared openings respond directly to approach.
-- The local listener's wake range also prepares that portal's 3D effects.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Door = require("./ResidenceDoor")
local Audio = require("./ResidenceDoorAudio")
local SayOnce = require("./SayOnce")
local Scope = require("./Scope")

type Leaf = { model: Model, closed: CFrame, shift: Vector3 }
type Portal = {
	manual: Model?,
	connection: RBXScriptConnection?,
	sensor: BasePart,
	frame: CFrame,
	halfWidth: number,
	halfHeight: number,
	wakeRadius: number,
	leaves: { Leaf },
	tracks: number,
	audio: Audio.Channel?,
	state: Door.State,
	last: number?,
}

local owner = Scope.new()
local say = SayOnce.new(warn)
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
	local left = 0
	for _, child in model:GetChildren() do
		if child:IsA("Model") then
			local travel = child:GetAttribute(Door.Travel)
			local closed = child:GetAttribute(Door.Closed)
			if child.PrimaryPart == nil or type(travel) ~= "number" or typeof(closed) ~= "CFrame" then
				return nil
			end
			if travel < 0 then
				left += 1
			end
			table.insert(leaves, { model = child, closed = frame * closed, shift = frame.RightVector * travel })
		end
	end
	if #leaves == 0 then
		return nil
	end
	local halfWidth = sensor.Size.X / 2
	return {
		manual = if Door.Private[model.Name] ~= nil then model else nil,
		sensor = sensor,
		frame = frame,
		halfWidth = halfWidth,
		halfHeight = sensor.Size.Y / 2,
		wakeRadius = Door.Wake + halfWidth,
		leaves = leaves,
		-- Multiple leaves entering the same pocket telescope together.
		tracks = math.max(left, #leaves - left),
		state = Door.new(),
	}
end

local function quiet(p: Portal)
	if p.audio ~= nil then
		p.audio.destroy()
		p.audio = nil
	end
end

local function pose(p: Portal, fraction: number)
	if p.last ~= fraction then
		for _, leaf in p.leaves do
			leaf.model:PivotTo(leaf.closed + leaf.shift * fraction)
		end
		p.last = fraction
	end
end

local function update(p: Portal, now: number, listener: Vector3?)
	local fraction, active = Door.pose(p.state, now)
	pose(p, fraction)
	if p.audio ~= nil and listener ~= nil then
		p.audio.sample(listener, fraction, active or moving[p] ~= nil)
	end
	if p.audio ~= nil and (active or moving[p] ~= nil) then
		p.audio.update(fraction, p.state.target, active, now)
	end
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

local function contact(p: Portal, listener: number?): (number?, boolean, boolean)
	local earliest: number? = nil
	local near, localNear = false, false
	for i, position in positions do
		if (position - p.frame.Position).Magnitude <= p.wakeRadius then
			near = true
			if i == listener then
				localNear = true
			end
			if p.manual ~= nil then
				continue
			end
			local x = p.frame:PointToObjectSpace(position)
			local v = p.frame:VectorToObjectSpace(velocities[i])
			local eta = Door.approach(p.halfWidth, p.halfHeight, x.X, x.Y, x.Z, v.X, v.Z)
			if eta ~= nil and (earliest == nil or eta < earliest) then
				earliest = eta
			end
		end
	end
	return earliest, near, localNear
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
	local listener: number? = nil
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character ~= nil then character.PrimaryPart else nil
		if root ~= nil then
			local position = root.Position
			if position.Y >= minY and position.Y <= maxY then
				table.insert(positions, position)
				table.insert(velocities, root.AssemblyLinearVelocity)
				if player == Players.LocalPlayer then
					listener = #positions
				end
			end
		end
	end
	local now = os.clock()
	local interval = Door.IdleScan
	for _, p in portals do
		local eta, near, localNear = contact(p, listener)
		if not localNear then
			quiet(p)
		elseif p.audio == nil then
			p.audio = Audio.new(p.sensor, #p.leaves, p.tracks, now, say)
		end
		if p.manual == nil then
			Door.step(p.state, now, eta)
		end
		update(p, now, if listener then positions[listener] else nil)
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

local function wake()
	stopScan()
	timer = task.defer(scan)
end

local function follow(p: Portal, model: Model)
	local function receive()
		local command = model:GetAttribute(Door.Command)
		if type(command) == "string" then
			Door.follow(p.state, command, workspace:GetServerTimeNow(), os.clock(), p.last)
		end
	end
	receive()
	p.connection = model:GetAttributeChangedSignal(Door.Command):Connect(function()
		receive()
		wake()
	end)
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
	if p.manual ~= nil then
		follow(p, inst)
	end
	wake()
end

local function remove(inst: Instance)
	local p = portals[inst]
	if p ~= nil then
		if p.connection ~= nil then
			p.connection:Disconnect()
		end
		portals[inst] = nil
		boundsDirty = true
		moving[p] = nil
		quiet(p)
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
