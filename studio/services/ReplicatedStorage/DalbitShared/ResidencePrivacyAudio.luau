--!strict
-- Local acoustics for water, cleaning motors and door drives. DoorClient
-- supplies only portals in the local wake range, on its existing scan.
-- A physics ray sees the fixed walls but not the moving, noncolliding
-- leaves. Measure the segment through those apertures independently.
local Kit = require("./Kit")
local Tower = require("./TowerSound")
local Upper = require("./Residence93StructurePlan")
local Muffle = Kit.Sound.Muffle
local READING_Y = Kit.Residence.GroundY + Upper.level / Kit.DataCentre.MetresPerStud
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
	if listener.Y >= READING_Y then
		local u, v = Tower.residence(listener)
		if u ~= nil and v ~= nil and Upper.inReading(u, v) then
			gain = STUDY
			-- Keep the nearby study door audible from its inside prompt.
			-- Return to the quiet room mix beyond the approach.
			if own ~= nil and portals[own] ~= nil and source.Y >= READING_Y then
				local distance = (source - listener).Magnitude
				-- The private OPEN prompt uses this reach from either side.
				local near = math.clamp(2 - distance / Kit.Seats.Distance, 0, 1)
				gain += (1 - STUDY) * near
			end
		end
	end
	for sensor, fraction in portals do
		if sensor ~= own and fraction < 1 and crosses(sensor, listener, source) then
			gain *= CLOSED + (1 - CLOSED) * fraction
		end
	end
	return gain
end

-- A private core becomes solid as it seats. Only the sounding portal's
-- own leaf cores are exempt, including neither jambs nor adjacent doors.
local function selfHit(own: BasePart?, hit: Instance): boolean
	local leaf = hit.Parent
	return own ~= nil
		and portals[own] ~= nil
		and leaf ~= nil
		and leaf.Parent == own.Parent
		and leaf:IsA("Model")
		and leaf.PrimaryPart == hit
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
		if hit and hit.Instance ~= own and not selfHit(own, hit.Instance) then
			return math.min(fraction, CLOSED)
		end
	end
	return fraction
end

local function openness(transmission: number): number
	return math.clamp((transmission - CLOSED) / (1 - CLOSED), 0, 1)
end

local function frequency(transmission: number): number
	return THROUGH * (FULL / THROUGH) ^ openness(transmission)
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
	openness = openness,
	frequency = frequency,
	filter = filter,
	closed = CLOSED,
})
