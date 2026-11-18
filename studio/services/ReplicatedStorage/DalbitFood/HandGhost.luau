--!strict
-- HandGhost: what a placement ghost is made of (the hand client's preview at a spot's landing). The ghost shows the
-- held food's own shape, never the utensil it rides on: a platter strip or a Tool's portion is a food on chopsticks,
-- tongs or a spoon, and the utensil's parts carry Kit.Food.Tools.UtensilAttribute (EatHeldModel.utensilModel), so a ghost
-- of the whole held model would lie the utensil across the grate. HandTools makes every ghost through this, whether the
-- model sits in a Tool (a food tool out) or under the character (a hand-held item: a strip off a platter, a leaf).
-- Pure: only methods of the instances passed in (GetDescendants, IsA, GetAttribute, Clone, Destroy), so the offline test
-- drives it on stand-ins.
--
--   HandGhost.hasUtensil(model, utensilAttr) -> boolean   the model has a part marked as a utensil's
--   HandGhost.without(model, utensilAttr) -> Model        a copy of the model with every utensil part destroyed (the
--       model itself is untouched); the copy keeps the model's pivot
-- Values: utensilAttr is Kit.Food.Tools.UtensilAttribute, passed in.
-- ModuleScript at ReplicatedStorage.DalbitFood.HandGhost. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HandGhost.luau.
local HandGhost = {}

-- Roblox's own class name read
local ROBLOX = table.freeze({ BasePart = "BasePart" })

local function isUtensil(d: Instance, utensilAttr: string): boolean
	return d:IsA(ROBLOX.BasePart) and d:GetAttribute(utensilAttr) == true
end

function HandGhost.hasUtensil(model: Instance, utensilAttr: string): boolean
	for _, d in model:GetDescendants() do
		if isUtensil(d, utensilAttr) then
			return true
		end
	end
	return false
end

function HandGhost.without(model: Model, utensilAttr: string): Model
	local copy = model:Clone()
	for _, d in copy:GetDescendants() do
		if isUtensil(d, utensilAttr) then
			d:Destroy()
		end
	end
	return copy
end

return table.freeze(HandGhost)
