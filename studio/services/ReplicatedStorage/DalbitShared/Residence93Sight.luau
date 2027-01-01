--!strict
-- Use the same obstruction test for client selection and server activation.
-- Exclude the grip and its moving target so a glass shower door is usable
-- from either side. The first solid wall still blocks every control behind it.
local N = require("./Residence93Names")
local HUMANOID, REST = "Humanoid", "Rest"

-- A low pull can cross the invisible seat under its occupant when the
-- drawer opens. Exclude only that support from the original ray.
local function support(body: Model, drawer: Instance): Seat?
	local h = body:FindFirstChildOfClass(HUMANOID)
	if h == nil or not h:IsA("Humanoid") then
		return nil
	end
	local seat = h.SeatPart
	if seat == nil or not seat:IsA("Seat") or seat.Occupant ~= h then
		return nil
	end
	local bed = seat.Parent
	if
		bed ~= nil
		and bed.Name == N.Bed
		and drawer:IsDescendantOf(bed)
		and seat.Name == REST
		and seat.Transparency == 1
		and seat:HasTag(N.Tag.Seat)
		and seat:GetAttribute(N.Attr.Kind) == N.Pose.Sleep
	then
		return seat
	end
	return nil
end

local function clear(body: Model, origin: Vector3, delta: Vector3, part: Instance, target: Instance?): boolean
	local skip: { Instance } = { body, part }
	if target ~= nil then
		table.insert(skip, target)
		if part.Parent == target and part:GetAttribute(N.Attr.Kind) == N.Slide.Drawer then
			local seat = support(body, target)
			if seat ~= nil then
				table.insert(skip, seat)
			end
		end
	end
	local ray = RaycastParams.new()
	ray.RespectCanCollide = true
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(origin, delta, ray)
	return hit == nil or (part.Parent ~= nil and part.Parent:IsA("Model") and hit.Instance.Parent == part.Parent)
end

return table.freeze({ clear = clear })
