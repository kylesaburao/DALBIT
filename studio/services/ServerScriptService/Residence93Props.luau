--!strict
-- Real portable parts are held as one unanchored assembly. A borrowed
-- jacket or microphone leaves its stand empty until that item is returned.
local Shared = require("./Residence93Shared")
local N = Shared.Names
local D, GRIP = N.Device, N.Ref.Grip
local function cleanCopy(target: BasePart): BasePart
	local copy = target:Clone()
	copy:ClearAllChildren()
	for _, tag in copy:GetTags() do
		copy:RemoveTag(tag)
	end
	for key in copy:GetAttributes() do
		copy:SetAttribute(key, nil)
	end

	copy.CanCollide, copy.CanTouch, copy.CanQuery = false, false, false
	copy.Massless, copy.Anchored = true, false

	return copy
end

local function borrow(scope: Shared.Lifetime, part: BasePart)
	local original = part.Transparency
	scope:add(function()
		part.Transparency = original
	end)
	part.Transparency = 1
end

type Weld = (a: BasePart, b: BasePart, name: string) -> ()
local function attach(
	scope: Shared.Lifetime,
	body: Model,
	hand: BasePart,
	target: BasePart,
	kind: Shared.Device,
	left: boolean,
	offset: CFrame,
	weld: Weld
): BasePart
	local copy = scope:add(cleanCopy(target))
	copy.Name = GRIP

	if kind == D.Sleeve then
		-- Grip the lower inside edge, with the print facing out.
		offset *= CFrame.new((if left then -1 else 1) * copy.Size.X / 3, copy.Size.Y / 3, -copy.Size.Z / 2)
	elseif kind == D.Glass then
		-- A turned vessel has local X up. An upright routed cup can have local
		-- Y up instead. Read the authored axis before moving the entire setting.
		local up = target.CFrame:VectorToObjectSpace(Vector3.yAxis)
		offset *= CFrame.Angles(0, 0, math.atan2(up.X, up.Y))
	elseif copy:IsA("Part") and copy.Shape == Enum.PartType.Cylinder then
		offset *= CFrame.Angles(0, 0, math.pi / 2)
	end
	copy.CFrame = hand.CFrame * offset
	local loan = Shared.Rules.loan(kind)
	for _, ref in target:GetChildren() do
		if ref:IsA("ObjectValue") and ref.Name == N.Ref.Detail then
			local detail = ref.Value
			if detail ~= nil and detail:IsA("BasePart") and detail.Parent == target.Parent then
				local piece = cleanCopy(detail)
				piece.CFrame = copy.CFrame * target.CFrame:ToObjectSpace(detail.CFrame)
				weld(copy, piece, GRIP)
				piece.Parent = copy
				if loan then
					borrow(scope, detail)
				end
			end
		end
	end
	if loan then
		borrow(scope, target)
	end
	weld(hand, copy, GRIP)
	copy.Parent = body
	return copy
end

return table.freeze({ attach = attach })
