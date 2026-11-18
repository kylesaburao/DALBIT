--!strict
-- The lookup behind each of Kit's section forwarders in ServerStorage.DalbitBuild (KitHallGear and the other
-- Kit<Section> modules beside Kit): a section's module lives once, in ReplicatedStorage.DalbitShared beside the clients'
-- copy of Kit, so that copy's `require(script.Parent.Kit<Section>)` finds it; the server's and Edit's Kit finds the
-- forwarder of the same name in DalbitBuild, which returns the shared module through here. Both are in place before
-- any script runs (Rojo's project), so the lookup doesn't wait; a missing one is an error naming it.
--
--     KitForward.shared(name: string): ModuleScript
--         the ModuleScript `name` (a PlaceNames Kit<Section> name) in ReplicatedStorage.DalbitShared
--
-- ModuleScript at ServerStorage.DalbitBuild.KitForward. Mirror of studio/build/KitForward.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PlaceNames = require(script.Parent.PlaceNames)

local KitForward = {}

function KitForward.shared(name: string): ModuleScript
	local shared = ReplicatedStorage:FindFirstChild(PlaceNames.Shared)
	if shared == nil then
		error(`KitForward: ReplicatedStorage has no {PlaceNames.Shared}, so Kit's {name} has no values`)
	end
	local found = shared:FindFirstChild(name)
	if found == nil or not found:IsA("ModuleScript") then
		error(`KitForward: {PlaceNames.Shared} has no ModuleScript {name}, so Kit's section has no values`)
	end
	return found
end

return table.freeze(KitForward)
