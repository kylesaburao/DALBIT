--!strict
-- Local ambient machines follow their scheduled routes whenever the
-- camera is nearby and the structural floor has streamed in.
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
-- Keep the camera margin through adjacent passes and a scan of travel.
local MARGIN = (Drive.Reach + 2 * Drive.Pitch + Drive.Speed * SCAN) / M
local HEIGHT = Drive.Height / M
local DOWN = Vector3.new(0, -HEIGHT * 2, 0)
local SITE = Kit.GroundHall
local ORIGIN = CFrame.new(SITE.siteX, FLOOR, -SITE.siteY) * Kit.yaw(SITE.yaw)

type Machine = {
	frame: CFrame,
	work: Round.State,
	model: Appearance.Cleaner?,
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
end

for i, route in Drive.Routes do
	table.insert(machines, {
		frame = ORIGIN * CFrame.new(route.u / M, 0, -route.v / M) * CFrame.Angles(0, route.yaw, 0),
		work = Round.new(i),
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

local function scan()
	local camera = workspace.CurrentCamera
	local world = workspace:FindFirstChild(Kit.WorldRoots.Dalbit)
	local home = if world ~= nil then world:FindFirstChild(Kit.Residence.Root) else nil
	local structure = if home ~= nil then home:FindFirstChild(Drive.Frame) else nil
	local floor = if structure ~= nil then structure:FindFirstChild(Drive.Floor) else nil
	if
		camera == nil
		or home == nil
		or floor == nil
		or math.abs(camera.CFrame.Position.Y - FLOOR) > Kit.Motion.Range
	then
		for m in active do
			release(m)
		end
		return
	end
	support.FilterDescendantsInstances = { floor }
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
		if Gate.decide(active[m] == true, distance, Kit.Motion.Range, MARGIN) then
			local hit = workspace:Raycast(frame.Position + Vector3.yAxis * HEIGHT, DOWN, support)
			if hit ~= nil and math.abs(hit.Position.Y - FLOOR) <= Kit.Detail.JOINT_TOL then
				active[m] = true
				continue
			end
		end
		release(m)
	end
end

local function advance(m: Machine, dt: number, now: number)
	local existing = m.model
	local model = if existing ~= nil then existing else Appearance.build(m.work.drive.route)
	local moving = Round.step(m.work, now, dt)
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
