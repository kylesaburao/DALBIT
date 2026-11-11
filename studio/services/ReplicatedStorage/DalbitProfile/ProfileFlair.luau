-- The table flair's builders on a TableDetail (phase 6c1; 6c-design decision 25, 6a-14; docs/detail-notes/6b/
-- interfaces.md, "Item 22: TableDetail"). builder1's Setting writes a seated player's Chopsticks, Cup and Plate as the
-- FlairId of their place's Utensils, SojuGlass and Plate entries and the table's Tongs on its ToolRest; the recipes
-- (SettingRecipes, FoodRecipes) build that id through TableDetail.wear(slot, id), which calls the slot's registered
-- builder. This registers ours, ProfileParts.flairs: each slot's builder builds an item of its own Catalogue slot and
-- gives nil for any other id, so the house piece stays.
--
--   ProfileFlair.register(TableDetail)   -- TableDetail.flair(slot, fn) for every Kit.Profile.Flair slot
--
-- Kit and the catalogue are ReplicatedStorage.DalbitShared's, read at the call, so it works the same on the server
-- (Profile registers the server's TableDetail, which builds a held copy) and on each client (ProfileFlairClient).
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileFlair. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileFlair.luau in the project folder.
local ProfileFlair = {}

-- the modules found beside this one, by name
local NAME = table.freeze({ Parts = "ProfileParts", Meshes = "ProfileMeshes" })

function ProfileFlair.register(TableDetail)
	local shared = game:GetService("ReplicatedStorage"):WaitForChild("DalbitShared")
	local Kit = require(shared:WaitForChild("Kit"))
	local Catalogue = require(shared:WaitForChild("Catalogue"))
	local ProfileParts = require(script.Parent:WaitForChild(NAME.Parts))
	local ProfileMeshes = require(script.Parent:WaitForChild(NAME.Meshes))
	for slot, build in ProfileParts.flairs(Kit, Catalogue, ProfileMeshes.session()) do
		TableDetail.flair(slot, build)
	end
end

return ProfileFlair
