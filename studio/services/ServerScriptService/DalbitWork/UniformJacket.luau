--!strict
-- UniformJacket: the layered jacket of a WORK uniform, added to a character's applied HumanoidDescription as the outermost
-- layer over the player's own and taken off again by applying the description as it was. Roblox glue (the calls yield, so
-- each runs in a pcall inside the caller's own thread). ModuleScript at ServerScriptService.DalbitWork.UniformJacket.
--
--   UniformJacket.put(humanoid, assetId) -> HumanoidDescription?   the description before the jacket (to restore), or
--                                  nil when the jacket could not go on (warned)
--   UniformJacket.restore(humanoid, saved)   the saved description applied again (warned when it fails)
local UniformJacket = {}

local FIRST_ORDER = 0

function UniformJacket.put(humanoid: Humanoid, assetId: number): HumanoidDescription?
	local ok, saved = pcall(function(): HumanoidDescription
		local before = humanoid:GetAppliedDescription()
		local desc = before:Clone()
		local list = desc:GetAccessories(true)
		local order = FIRST_ORDER
		for _, a in list do
			if a.IsLayered and a.Order ~= nil then
				order = math.max(order, a.Order + 1)
			end
		end
		table.insert(
			list,
			{ AssetId = assetId, AccessoryType = Enum.AccessoryType.Jacket, IsLayered = true, Order = order }
		)
		desc:SetAccessories(list, true)
		humanoid:ApplyDescriptionAsync(desc)
		return before
	end)
	if not ok then
		warn("DalbitWork.UniformJacket: the jacket did not go on: " .. tostring(saved))
		return nil
	end
	return saved
end

function UniformJacket.restore(humanoid: Humanoid, saved: HumanoidDescription)
	local ok, err = pcall(humanoid.ApplyDescriptionAsync, humanoid, saved)
	if not ok then
		warn("DalbitWork.UniformJacket: the jacket did not come off: " .. tostring(err))
	end
end

return UniformJacket
