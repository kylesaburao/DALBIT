--!strict
-- Local acoustics for water, cleaning motors and door drives. DoorClient
-- supplies only portals in the local wake range, on its existing scan.
-- A physics ray sees the fixed walls but not the moving, noncolliding
-- leaves. Measure the segment through those apertures independently.
local Kit = require("./Kit")
local Tower = require("./TowerSound")
local Upper = require("./Residence93StructurePlan")
local Muffle = Kit.Sound.Muffle
local FULL, THROUGH = Muffle.Inside.frequency, Muffle.Open.frequency
local CLOSED = 0.08 -- fraction of the unobstructed level behind a partition
local STUDY = 0.04 -- library upper room retains only a trace of service sound
local portals: { [BasePart]: number } = {}
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Include
rays.RespectCanCollide = true
local home: Instance? = nil

local function portal(sensor: BasePart, fraction: number?)
	if fraction == nil then
		portals[sensor] = nil
	else
		portals[sensor] = fraction
	end
end

local function crosses(sensor: BasePart, listener: Vector3, source: Vector3): boolean
	local frame = sensor.CFrame
	local a, b = frame:PointToObjectSpace(listener), frame:PointToObjectSpace(source)
	if a.Z * b.Z >= 0 then
		return false
	end
	local t = a.Z / (a.Z - b.Z)
	return math.abs(a.X + t * (b.X - a.X)) <= sensor.Size.X / 2 and math.abs(a.Y + t * (b.Y - a.Y)) <= sensor.Size.Y / 2
end

local function doorway(listener: Vector3, source: Vector3, own: BasePart?): number
	local gain = 1
	if (listener.Y - Kit.Residence.GroundY) * Kit.DataCentre.MetresPerStud >= Upper.level then
		local u, v = Tower.residence(listener)
		if u ~= nil and v ~= nil and Upper.inReading(u, v) then
			gain = STUDY
		end
	end
	for sensor, fraction in portals do
		if sensor ~= own and fraction < 1 and crosses(sensor, listener, source) then
			gain *= CLOSED + (1 - CLOSED) * fraction
		end
	end
	return gain
end

local function gain(listener: Vector3, source: Vector3, own: BasePart?): number
	local world = workspace:FindFirstChild(Kit.WorldRoots.Dalbit)
	local root = if world then world:FindFirstChild(Kit.Residence.Root) else nil
	if root ~= home then
		home = root
		rays.FilterDescendantsInstances = if root then { root } else {}
	end
	local fraction = doorway(listener, source, own)
	if root then
		local hit = workspace:Raycast(listener, source - listener, rays)
		if hit and hit.Instance ~= own then
			return math.min(fraction, CLOSED)
		end
	end
	return fraction
end

local function frequency(transmission: number): number
	local amount = math.clamp((transmission - CLOSED) / (1 - CLOSED), 0, 1)
	return THROUGH * (FULL / THROUGH) ^ amount
end

local function filter(parent: Instance): AudioFilter
	local node = Instance.new("AudioFilter")
	node.FilterType = Muffle.filter
	node.Frequency = FULL
	node.Parent = parent
	return node
end

return table.freeze({
	portal = portal,
	doorway = doorway,
	gain = gain,
	frequency = frequency,
	filter = filter,
	closed = CLOSED,
})
