--!strict
-- Client-only GUST hardware. Atomic portal streaming brings both pulleys
-- and all leaves together. Reconstruct every pose from its authored portal-local
-- open transform, even on a controller restart partway through a stroke.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Names = require("./BuildNames").OperationsDoor
local Door = require("./DataCentreDoor")
local Scope = require("./Scope")
local A, N = Names.Attr, Names.Name
local owner = Scope.new()

type Part = { model: Model, open: CFrame }
type Portal = {
	model: Model,
	clear: number,
	enclosed: boolean,
	stair: Door.Stair?,
	travel: number,
	radius: number,
	left: Part,
	right: Part?,
	drive: Part,
	idler: Part,
	arrival: number?,
	last: number?,
	minimum: number?,
	expiry: thread?,
	scope: Scope.Scope,
}
local portals: { [Instance]: Portal } = {}

local function component(m: Model, name: string): Part?
	local child = m:FindFirstChild(name)
	if child ~= nil and child:IsA("Model") and child.PrimaryPart ~= nil then
		local cf = child:GetAttribute(A.Open)
		if typeof(cf) == "CFrame" then
			return { model = child, open = cf }
		end
	end
	return nil
end

local function read(m: Model): Portal?
	local clear, travel, radius = m:GetAttribute(A.Clear), m:GetAttribute(A.Travel), m:GetAttribute(A.Radius)
	local lengths, rise = m:GetAttribute(A.Stair), m:GetAttribute(A.Rise)
	local stair = if typeof(lengths) == "Vector3" then Door.stair(lengths, rise) else nil
	if
		type(clear) ~= "number"
		or clear <= 0
		or type(travel) ~= "number"
		or travel <= 0
		or type(radius) ~= "number"
		or radius <= 0
		or ((lengths ~= nil or rise ~= nil) and stair == nil)
	then
		return nil
	end
	local left, right = component(m, N.Left), component(m, N.Right)
	local drive, idler = component(m, N.LeftPulley), component(m, N.RightPulley)
	if m.PrimaryPart == nil or left == nil or drive == nil or idler == nil then
		return nil
	end
	-- A partial pair must stay parked, even if the left leaf is complete.
	if m:GetAttribute(A.Single) == true then
		if m:FindFirstChild(N.Right) ~= nil then
			return nil
		end
	elseif right == nil then
		return nil
	end
	return {
		model = m,
		clear = clear,
		enclosed = m:GetAttribute(A.Enclosed) == true,
		stair = stair,
		travel = travel,
		radius = radius,
		left = left,
		right = right,
		drive = drive,
		idler = idler,
		scope = Scope.new(),
	}
end

-- A local root in the throat takes priority over a late closing command.
-- This includes first replication while already standing between the jambs.
local function requiredGap(p: Portal, frame: CFrame, now: number): (number?, boolean)
	local avatar = Players.LocalPlayer.Character
	local root = if avatar ~= nil then avatar.PrimaryPart else nil
	if root == nil then
		return p.travel, false
	end
	local pos = frame:PointToObjectSpace(root.Position)
	local last, arrival = p.last, p.arrival
	local opening = arrival ~= nil and arrival > 0
	local floor = if opening then p.minimum else nil
	if not Door.inside(p, pos.X, pos.Y, pos.Z, true) then
		return floor, false
	end
	if last == nil or last == 0 or (arrival ~= nil and arrival < -now) then
		local throat = Door.inside(p, pos.X, pos.Y, pos.Z, false)
		return if throat then p.travel else floor, false
	end
	local velocity = frame:VectorToObjectSpace(root.AssemblyLinearVelocity)
	local gap, approaching = Door.bodyGap(p, p.right == nil, pos.X, pos.Z, velocity.X, velocity.Z)
	-- Keep clearance through a pause and the first positive command. A
	-- canceled approach releases the local floor on leaving the sensor.
	return math.max(gap, p.minimum or 0), not opening and approaching
end

local function pose(p: Portal, now: number): boolean
	local origin = p.model:GetPivot()
	local gap, tracking = requiredGap(p, origin, now)
	local dx, angle, moving = Door.stroke(p.arrival, now, p.travel, p.radius, gap)
	p.minimum = if dx > 0 then gap else nil
	if dx ~= p.last then
		local shift = CFrame.new(dx, 0, 0)
		local turn = CFrame.Angles(0, 0, angle)
		p.left.model:PivotTo(origin * shift * p.left.open)
		if p.right ~= nil then
			p.right.model:PivotTo(origin * shift:Inverse() * p.right.open)
		end
		p.drive.model:PivotTo(origin * p.drive.open * turn)
		p.idler.model:PivotTo(origin * p.idler.open * turn)
		p.last = dx
	end
	return moving or tracking
end

-- A nearby sprint can reach a settled door before the first opening
-- notification. Share one check across shut portals while rendering sleeps.
local guard: thread? = nil
local sleeping: { [Model]: () -> () } = {}
local function checkClosed()
	guard = nil
	for _, wake in sleeping do
		wake()
	end
end

local function follow(p: Portal)
	local render: RBXScriptConnection? = nil
	local function stop()
		if render ~= nil then
			render:Disconnect()
			render = nil
		end
	end
	local function frame()
		if not pose(p, workspace:GetServerTimeNow()) then
			stop()
		end
	end
	local function wake()
		if render == nil and pose(p, workspace:GetServerTimeNow()) then
			render = RunService.RenderStepped:Connect(frame)
		end
		if guard == nil then
			guard = task.delay(Door.Scan, checkClosed)
		end
	end
	local function unguard()
		sleeping[p.model] = nil
		if next(sleeping) == nil and guard ~= nil then
			task.cancel(guard)
			guard = nil
		end
	end
	local function cancelExpiry()
		if p.expiry ~= nil then
			task.cancel(p.expiry)
			p.expiry = nil
		end
	end
	local function park()
		unguard()
		stop()
		p.arrival = nil
		if p.model:IsDescendantOf(workspace) then
			pose(p, workspace:GetServerTimeNow())
		end
	end
	local function sync()
		cancelExpiry()
		local now = workspace:GetServerTimeNow()
		local arrival, expiry = Door.read(p.model:GetAttribute(A.Motion), now)
		if expiry == nil then
			park()
			return
		end
		p.expiry = task.delay(expiry - now, function()
			p.expiry = nil
			park()
		end)
		p.arrival = arrival
		if arrival ~= nil and arrival < 0 then
			sleeping[p.model] = wake
			wake()
		else
			unguard()
			if pose(p, now) then
				if render == nil then
					render = RunService.RenderStepped:Connect(frame)
				end
			else
				stop()
			end
		end
	end
	p.scope:add(park)
	p.scope:add(cancelExpiry)
	p.scope:add(p.model:GetAttributeChangedSignal(A.Motion):Connect(sync))
	sync()
end

local function add(inst: Instance)
	if not inst:IsA("Model") or not inst:IsDescendantOf(workspace) or portals[inst] ~= nil then
		return
	end
	local p = read(inst)
	if p == nil then
		warn("DataCentreDoorClient: incomplete portal, leaving open", inst:GetFullName())
		return
	end
	portals[inst] = p
	follow(p)
end

local function remove(inst: Instance)
	local p = portals[inst]
	if p ~= nil then
		portals[inst] = nil
		p.scope:clean()
	end
end
owner:add(function()
	for inst in portals do
		remove(inst)
	end
end)
owner:add(CollectionService:GetInstanceAddedSignal(Names.Tag):Connect(add))
owner:add(CollectionService:GetInstanceRemovedSignal(Names.Tag):Connect(remove))
owner:add(script.Destroying:Connect(function()
	owner:clean()
end))
for _, inst in CollectionService:GetTagged(Names.Tag) do
	add(inst)
end
