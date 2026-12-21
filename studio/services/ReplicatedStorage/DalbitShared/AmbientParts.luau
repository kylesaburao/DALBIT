--!strict
-- Rest offsets for one Ambient fan or canopy piece. watch returns the live offsets and, for a model,
-- the cleanup to call when the piece leaves. Only Ambient writes these parts' transforms.
local Scope = require("./Scope")

local AmbientParts = {}
export type Offsets = { [BasePart]: CFrame }

function AmbientParts.watch(piece: Instance, pivot: CFrame): (Offsets, (() -> ())?)
	if piece:IsA("BasePart") then
		return { [piece] = pivot:ToObjectSpace(piece.CFrame) }, nil
	end

	local offsets: Offsets = {}
	local scope = Scope.new()
	local function add(part: Instance)
		if part:IsA("BasePart") then
			local known: CFrame? = offsets[part]
			if known == nil then
				offsets[part] = pivot:ToObjectSpace(part.CFrame)
			end
		end
	end
	for _, part in piece:GetDescendants() do
		add(part)
	end
	scope:add(piece.DescendantAdded:Connect(add))
	scope:add(piece.DescendantRemoving:Connect(function(part: Instance)
		if part:IsA("BasePart") then
			local offset: CFrame? = offsets[part]
			if offset ~= nil then
				-- A detached blade may rejoin as the same instance. Leave it at rest.
				part.CFrame = pivot * offset
				offsets[part] = nil
			end
		end
	end))
	return offsets, function()
		scope:clean()
	end
end

function AmbientParts.place(offsets: Offsets, frame: CFrame)
	for part, offset in offsets do
		part.CFrame = frame * offset
	end
end

return table.freeze(AmbientParts)
