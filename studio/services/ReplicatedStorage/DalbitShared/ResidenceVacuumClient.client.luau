--!strict
-- Local ambient machines. Only an installed, streamed residence floor
-- supports one. A scan collects nearby solids and player roots, then the
-- drive checks the roots' current positions throughout each stroke.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Kit = require("./Kit")
local Scope = require("./Scope")
local Gate = require("./ProximityGate")
local Drive = require("./ResidenceVacuum")
local Round = require("./ResidenceVacuumRound")
local Service = require("./ResidenceService")
local Appearance = require("./ResidenceVacuumModel")
local M = Kit.DataCentre.MetresPerStud
local FLOOR = Kit.Residence.GroundY
local SCAN = Kit.ClientGate.Ambient.ScanInterval
local REACH = Kit.House.AgentRadius * M
local RADIUS = Drive.Reach + Drive.LookAhead + Drive.Speed * SCAN
local HEIGHT = Drive.Height / M
local PROBE = Vector3.new(2 * RADIUS / M, HEIGHT * 0.8, 2 * RADIUS / M)
local DOWN = Vector3.new(0, -HEIGHT * 2, 0)
local SITE = Kit.GroundHall
local ORIGIN = CFrame.new(SITE.siteX, FLOOR, -SITE.siteY) * Kit.yaw(SITE.yaw)

type Obstacle = Drive.Obstacle
type Machine = {
	frame: CFrame,
	work: Round.State,
	model: Appearance.Cleaner?,
	obstacles: { Obstacle },
	roots: { [BasePart]: Obstacle },
	running: number,
}

local owner = Scope.new()
local machines: { Machine } = {}
local active: { [Machine]: boolean } = {}
local support = RaycastParams.new()
support.FilterType = Enum.RaycastFilterType.Include
support.RespectCanCollide = true

local function release(m: Machine)
	local model = m.model
	if model ~= nil then
		model.body:Destroy()
		m.model = nil
	end
	active[m] = nil
	table.clear(m.roots)
	table.clear(m.obstacles)
end

for i, route in Drive.Routes do
	table.insert(machines, {
		frame = ORIGIN * CFrame.new(route.u / M, 0, -route.v / M) * CFrame.Angles(0, route.yaw, 0),
		work = Round.new(i),
		obstacles = {},
		roots = {},
		running = 0,
	})
end
owner:add(function()
	for _, m in machines do
		release(m)
	end
end)

local function position(m: Machine): CFrame
	local s = m.work.drive
	return m.frame * CFrame.new(s.x / M, 0, -s.y / M)
end

-- Project solid parts into the sweep frame. Scan from above the veneer
-- to turret height, including the next turn and a scan's forward travel.
local function solids(m: Machine, frame: CFrame)
	table.clear(m.obstacles)
	for _, part in workspace:GetPartBoundsInBox(frame * CFrame.new(0, HEIGHT * 0.6, 0), PROBE) do
		if not part.CanCollide and part.Transparency == 1 then
			continue
		end
		local box = m.frame:ToObjectSpace(part.CFrame)
		local x, y, z = box.RightVector, box.UpVector, box.LookVector
		local half = part.Size * (M / 2)
		table.insert(m.obstacles, {
			x = box.Position.X * M,
			y = -box.Position.Z * M,
			w = math.abs(x.X) * half.X + math.abs(y.X) * half.Y + math.abs(z.X) * half.Z,
			d = math.abs(x.Z) * half.X + math.abs(y.Z) * half.Y + math.abs(z.Z) * half.Z,
		})
	end
end

local function players(m: Machine, here: Vector3, roster: { Player })
	table.clear(m.roots)
	for _, p in roster do
		local character = p.Character
		local root = if character ~= nil then character.PrimaryPart else nil
		if root ~= nil and (root.Position - here).Magnitude <= Kit.Motion.Range then
			local box = { x = 0, y = 0, w = REACH, d = REACH }
			m.roots[root] = box
			table.insert(m.obstacles, box)
		end
	end
end

local function scan()
	local camera = workspace.CurrentCamera
	local world = workspace:FindFirstChild(Kit.WorldRoots.Dalbit)
	local home = if world ~= nil then world:FindFirstChild(Kit.Residence.Root) else nil
	if camera == nil or home == nil or math.abs(camera.CFrame.Position.Y - FLOOR) > Kit.Motion.Range then
		for m in active do
			release(m)
		end
		return
	end
	support.FilterDescendantsInstances = { home }
	local roster = Players:GetPlayers()
	local service = home:FindFirstChild(Service.Root)
	local docks = if service ~= nil then service:FindFirstChild(Drive.Docks) else nil
	local now = workspace:GetServerTimeNow()
	for index, m in machines do
		if m.model == nil and Round.expired(m.work, now) then
			m.work = Round.new(index)
		end
		if
			m.work.phase == Round.Phase.Parked
			and (docks == nil or docks:FindFirstChild(m.work.drive.route.name) == nil)
		then
			release(m)
			continue
		end
		local frame = position(m)
		local distance = (frame.Position - camera.CFrame.Position).Magnitude
		if Gate.decide(active[m] == true, distance, Kit.Motion.Range, RADIUS / M) then
			local hit = workspace:Raycast(frame.Position + Vector3.yAxis * HEIGHT, DOWN, support)
			if hit ~= nil and math.abs(hit.Position.Y - FLOOR) <= Kit.Detail.JOINT_TOL then
				solids(m, frame)
				players(m, frame.Position, roster)
				active[m] = true
				continue
			end
		end
		release(m)
	end
end

local function advance(m: Machine, dt: number, now: number)
	for root, obstacle in m.roots do
		local p = m.frame:PointToObjectSpace(root.Position)
		obstacle.x = if math.abs(p.Y) <= Kit.Plan.AVATAR_H then p.X * M else math.huge
		obstacle.y = -p.Z * M
	end
	local existing = m.model
	if existing == nil and not Round.available(m.work, m.obstacles) then
		return
	end
	local model = if existing ~= nil then existing else Appearance.build(m.work.drive.route)
	local moving = Round.step(m.work, now, dt, m.obstacles)
	if moving ~= (model.body:GetAttribute(Drive.Running) == true) or existing == nil then
		model.body:SetAttribute(Drive.Running, moving)
	end
	if moving then
		m.running += dt
	elseif model.body.Parent ~= nil then
		return
	end
	Appearance.pose(model, position(m) * CFrame.Angles(0, m.work.drive.yaw, 0), m.running)
	if model.body.Parent == nil then
		m.model = model
		model.body:AddTag(Drive.Tag)
		model.body.Parent = workspace
	end
end

local elapsed = SCAN
owner:add(RunService.Heartbeat:Connect(function(dt: number)
	elapsed += dt
	if elapsed >= SCAN then
		elapsed = 0
		scan()
	end
	if next(active) ~= nil then
		local now = workspace:GetServerTimeNow()
		for m in active do
			advance(m, math.min(dt, SCAN), now)
		end
	end
end))
owner:add(script.Destroying:Connect(function()
	owner:clean()
end))
