--!strict
-- Edit-only CSG for same-finish, detached stock. Consume the input parts and return one
-- unparented piece. The first part owns the name, finish, shadow and collision flags.
-- Box fidelity is requested. GeometryService can return Hull instead. Open assemblies
-- must use noncolliding decoration with separate simple stock for collision.
local geometry = game:GetService("GeometryService")
local OPTIONS = table.freeze({ SplitApart = false, CollisionFidelity = Enum.CollisionFidelity.Box })
local CSG_TRIES = 2
local Union = {}

function Union.join(parts: { BasePart }): BasePart
	local first = table.remove(parts, 1)
	assert(first ~= nil, "Empty data centre batch")
	if #parts == 0 then
		first.Parent = nil
		return first
	end
	local failure = ""
	for _ = 1, CSG_TRIES do
		local ok, result = pcall(function()
			return geometry:UnionAsync(first, parts, OPTIONS)
		end)
		if ok then
			assert(#result == 1, "Data centre batch must stay grouped: " .. first.Name)
			local merged: BasePart = result[1]
			merged.Name = first.Name
			merged.Material = first.Material
			merged.Color = first.Color
			merged.Transparency = first.Transparency
			merged.Reflectance = first.Reflectance
			merged.Anchored = first.Anchored
			merged.CanCollide = first.CanCollide
			merged.CanQuery = first.CanQuery
			merged.CanTouch = first.CanTouch
			merged.CastShadow = first.CastShadow
			first:Destroy()
			for _, part in parts do
				part:Destroy()
			end
			return merged
		end
		failure = tostring(result)
	end
	error("DataCentreUnion: cannot union " .. first.Name .. " " .. failure)
end

return table.freeze(Union)
