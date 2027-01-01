--!strict
-- Server-time rounds with local yielding to streamed avatars. A visible
-- worker keeps its own phase through a hold, tool stroke and return.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local Service = require("../DalbitShared/ResidenceService")
local Staff = require("../DalbitShared/ResidenceStaff")
local Names = require("../DalbitShared/Residence93Names")
local M = require("./DataCentreRobotMotion")
local Motion = require("./ResidenceRobotMotion")
local Rig = require("./ResidenceRobotRig")
local SCALE, GROUND = Kit.DataCentre.MetresPerStud, Kit.Residence.GroundY
local SITE = Kit.GroundHall
local ORIGIN = CFrame.new(SITE.siteX, GROUND, -SITE.siteY) * Kit.yaw(SITE.yaw)
local SCAN = Kit.ClientGate.Ambient.ScanInterval
local LOOKBACK = 15
local PROBE = Vector3.yAxis * M.Lift / SCALE
local support = RaycastParams.new()
support.FilterType = Enum.RaycastFilterType.Include
support.RespectCanCollide = true
local owner = Scope.new()
local roots: { BasePart } = {}
local RADIUS = Kit.House.AgentRadius * SCALE

type Station = {
	worker: Rig.Worker,
	clock: Motion.Clock,
	floor: CFrame,
	leg: Staff.Segment?,
	surface: BasePart?,
	target: Motion.Target?,
	parked: boolean,
}
local visible: { [Staff.Round]: Station } = {}
local function release(round: Staff.Round)
	local station = visible[round]
	if station ~= nil then
		visible[round] = nil
		station.worker.body.model:Destroy()
	end
end

local function gap(feet: Vector3): number
	local best = math.huge
	for _, root in roots do
		local p = root.Position
		if root.Parent and math.abs(p.Y - GROUND) <= Kit.Plan.AVATAR_H then
			best = math.min(best, (p.X - feet.X) ^ 2 + (p.Z - feet.Z) ^ 2)
		end
	end
	return math.sqrt(best) * SCALE - RADIUS
end

local function advance(station: Station, round: Staff.Round, now: number)
	local clock = station.clock
	local leg, t = Staff.sample(round, clock.at)
	if leg then
		Motion.advance(clock, leg, t, now, gap(station.worker.root.Position))
	elseif clock.last == clock.at or Staff.sample(round, now) == nil then
		-- A long obstruction may have consumed another departure.
		-- Stay on the contacts until that window has closed.
		clock.at, clock.last, clock.speed, clock.stop = now, now, 1, nil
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

local function scan(home: Instance, camera: Vector3, now: number, round: Staff.Round)
	local station = visible[round]
	local at = if station then station.clock.at else now
	local leg, t = Staff.sample(round, at)
	local pose = if leg and leg.count > 0 then Motion.gait(leg, t) elseif leg then leg.a else round.home
	local feet = ORIGIN:PointToWorldSpace(Vector3.new(pose.u / SCALE, 0, -pose.v / SCALE))
	if station == nil then
		-- Streaming in midway through an occupied crossing must not
		-- materialise a shell on top of the player. Acquire upstream.
		while gap(feet) <= Motion.clearance(leg) do
			if not leg then
				return
			end
			at -= if leg.count > 0 then leg.time / leg.count else leg.time * t + SCAN
			if now - at > LOOKBACK then
				return
			end
			leg, t = Staff.sample(round, at)
			pose = if leg and leg.count > 0 then Motion.gait(leg, t) elseif leg then leg.a else round.home
			feet = ORIGIN:PointToWorldSpace(Vector3.new(pose.u / SCALE, 0, -pose.v / SCALE))
		end
	end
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
		local clock = { at = at, last = now, speed = if at == now then 1 else 0 }
		station = { worker = Rig.make(Kit, round), clock = clock, floor = floor, parked = false }
		visible[round] = station
	end
	station.floor = floor
	if leg and leg.task then
		station.surface, station.target = surface(home, floor, leg)
	else
		station.surface, station.target = nil, nil
	end
	station.leg = leg
	Rig.show(station.worker, alpha)
end

local function clear()
	table.clear(roots)
	for round in visible do
		release(round)
	end
end
owner:add(clear)
local nextScan = 0
owner:add(RunService.Heartbeat:Connect(function()
	local now = workspace:GetServerTimeNow()
	local due = now >= nextScan
	if due then
		nextScan = now + SCAN
		local camera = workspace.CurrentCamera
		local home = child(child(workspace, Kit.WorldRoots.Dalbit), Kit.Residence.Root)
		if not camera or not home or math.abs(camera.CFrame.Position.Y - GROUND) > Kit.Motion.Range then
			clear()
			return
		end
		support.FilterDescendantsInstances = { home }
		table.clear(roots)
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = if character then character.PrimaryPart else nil
			if root and (root.Position - camera.CFrame.Position).Magnitude < Kit.Motion.Range then
				table.insert(roots, root)
			end
		end
		for _, round in Staff.rounds do
			local station = visible[round]
			if station then
				advance(station, round, now)
			end
			scan(home, camera.CFrame.Position, now, round)
		end
	end
	for round, station in visible do
		if not due then
			advance(station, round, now)
		end
		local leg, t = Staff.sample(round, station.clock.at)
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
