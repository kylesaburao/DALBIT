--!strict
-- Use the same obstruction test for client selection and server activation.
-- Exclude the grip and its moving target so a glass shower door is usable
-- from either side. The first solid wall still blocks every control behind it.
local function clear(body: Model, origin: Vector3, delta: Vector3, part: Instance, target: Instance?): boolean
	local skip: { Instance } = { body, part }
	if target ~= nil then
		table.insert(skip, target)
	end
	local ray = RaycastParams.new()
	ray.RespectCanCollide = true
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(origin, delta, ray)
	return hit == nil or (part.Parent ~= nil and part.Parent:IsA("Model") and hit.Instance.Parent == part.Parent)
end

return table.freeze({ clear = clear })
