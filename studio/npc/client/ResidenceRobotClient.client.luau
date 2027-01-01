--!strict
-- Nonblocking attendants follow the server clock through crossings,
-- tool strokes and returns, even when first seen beside a player.
local RunService = game:GetService("RunService")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local Service = require("../DalbitShared/ResidenceService")
local Staff = require("../DalbitShared/ResidenceStaff")
local Native = require("../DalbitShared/ResidenceRobotPaths")
local Names = require("../DalbitShared/Residence93Names")
local M = require("./DataCentreRobotMotion")
local Motion = require("./ResidenceRobotMotion")
local Rig = require("./ResidenceRobotRig")
local SCALE, GROUND = Kit.DataCentre.MetresPerStud, Kit.Residence.GroundY
local ORIGIN = Native.origin(Kit)
local SCAN = Kit.ClientGate.Ambient.ScanInterval
local PROBE = Vector3.yAxis * M.Lift / SCALE
local support = RaycastParams.new()
support.FilterType = Enum.RaycastFilterType.Include
support.RespectCanCollide = true
local owner = Scope.new()

type Station = {
	worker: Rig.Worker,
	schedule: Staff.Round,
	floor: CFrame,
	leg: Staff.Segment?,
	surface: BasePart?,
	target: Motion.Target?,
	parked: boolean,
}
local visible: { [Staff.Round]: Station } = {}
local prepared: { Staff.Round }? = nil
local function release(round: Staff.Round)
	local station = visible[round]
	if station ~= nil then
		visible[round] = nil
		station.worker.body.model:Destroy()
	end
end

-- Restrict each search to the fixture's group and the working arm's
-- vertical plane. Read the actual leading edge and height in metres.
local function child(parent: Instance?, name: string): Instance?
	return if parent then parent:FindFirstChild(name) else nil
end

local function surface(home: Instance, floor: CFrame, leg: Staff.Segment): (BasePart?, Motion.Target?)
	local job, p = leg.task, leg.a
	local frame = floor * CFrame.new(p.u / SCALE, 0, -p.v / SCALE) * CFrame.Angles(0, p.yaw, 0)
	local fit = child(home, "Fitout")
	local east = child(fit, "East")
	if job == "Skim" then
		local tray = child(child(child(east, "Conservatory"), Names.Room.Garden), "ReflectingTray")
		local water = child(tray, "StillWater")
		if water and water:IsA("BasePart") then
			local c = frame:PointToObjectSpace(water.Position)
			return water, { depth = (-c.Z - water.Size.Z / 2) * SCALE, height = (c.Y + water.Size.Y / 2) * SCALE }
		end
		return nil, nil
	end
	local dust = job == "Dust"
	local group = if dust
		then child(child(east, "HallCorners"), "NorthWalk")
		else child(child(child(fit, "Wellness"), Names.Room.Plant), "DryPlant")
	local name = if dust then "LacquerTable" elseif job == "Dial" then "Pivot" else "Hub"
	if group ~= nil then
		for _, item in group:GetChildren() do
			if item.Name ~= name then
				continue
			end
			local part = if dust then child(item, "Centre") else item
			if part and part:IsA("BasePart") then
				local c = frame:PointToObjectSpace(part.Position)
				if math.abs(c.X + Staff.ShoulderX / SCALE) <= Kit.Detail.JOINT_TOL then
					local half = if dust then part.Size.Z / 2 else part.Size.X / 2
					local h = if dust then c.Y + part.Size.Y / 2 else c.Y
					return part, { depth = (-c.Z - half) * SCALE, height = h * SCALE }
				end
			end
		end
	end
	return nil, nil
end

local function scan(home: Instance, camera: Vector3, now: number, round: Staff.Round, ready: Staff.Round)
	local station = visible[round]
	-- A late publication takes effect on acquisition or at the charger.
	-- Never swap under a planted boot during a walk.
	local schedule = if station ~= nil and not station.parked then station.schedule else ready
	local leg, t = Staff.sample(schedule, now)
	local pose = if leg == nil then round.home elseif leg.count > 0 then Motion.gait(leg, t) else leg.a
	local feet = ORIGIN:PointToWorldSpace(Vector3.new(pose.u / SCALE, 0, -pose.v / SCALE))
	local keep, alpha = M.visibility((camera - feet).Magnitude * SCALE, camera.Y - GROUND, station ~= nil)
	if not keep then
		release(round)
		return
	end
	local hit = workspace:Raycast(feet + PROBE, -2 * PROBE, support)
	if hit == nil or math.abs(hit.Position.Y - GROUND) > PROBE.Y then
		release(round)
		return
	end
	-- At rest the actual charging plate sets the vertical datum. Do not
	-- park in empty space while its surrounding cupboard is streamed out.
	local height = hit.Position.Y
	if leg == nil then
		local plate = child(child(child(home, Service.Root), round.name), "ChargingPlate")
		if not plate or not plate:IsA("BasePart") then
			release(round)
			return
		end
		height = plate.Position.Y - Staff.Terminal / SCALE
	end
	local floor = ORIGIN + Vector3.yAxis * (height - GROUND)
	if station == nil then
		station = { worker = Rig.make(Kit, round), floor = floor, parked = false, schedule = schedule }
		visible[round] = station
	end
	station.schedule = schedule
	station.floor = floor
	if leg ~= nil and leg.task ~= nil then
		station.surface, station.target = surface(home, floor, leg)
	else
		station.surface, station.target = nil, nil
	end
	station.leg = leg
	Rig.show(station.worker, alpha)
end

local function clear()
	for round in visible do
		release(round)
	end
end
owner:add(clear)
local nextScan = 0
owner:add(RunService.Heartbeat:Connect(function()
	local now = workspace:GetServerTimeNow()
	if now >= nextScan then
		nextScan = now + SCAN
		local camera = workspace.CurrentCamera
		local home = child(child(workspace, Kit.WorldRoots.Dalbit), Kit.Residence.Root)
		if not camera or not home or math.abs(camera.CFrame.Position.Y - GROUND) > Kit.Motion.Range then
			clear()
			return
		end
		support.FilterDescendantsInstances = { home }
		if prepared == nil then
			local provider = Native.provider()
			if provider ~= nil then
				prepared = Staff.prepare(provider)
			end
		end
		local schedules = if prepared ~= nil then prepared else Staff.rounds
		for i, round in Staff.rounds do
			scan(home, camera.CFrame.Position, now, round, schedules[i])
		end
	end
	for round, station in visible do
		local leg, t = Staff.sample(station.schedule, now)
		if leg == nil and station.parked then
			continue
		end
		local part = station.surface
		local target = if part and leg == station.leg and part:IsDescendantOf(workspace) then station.target else nil
		Rig.apply(station.worker, station.floor, round, leg, t, target)
		station.parked = leg == nil
		local model = station.worker.body.model
		if model.Parent == nil then
			model.Parent = workspace
		end
	end
end))
owner:add(script.Destroying:Connect(function()
	owner:clean()
end))
