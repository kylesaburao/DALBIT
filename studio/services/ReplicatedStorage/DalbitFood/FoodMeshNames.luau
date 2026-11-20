--!strict
-- FoodMeshNames: the names the table meshes' templates share between their Edit-time constructor
-- (ServerStorage.DalbitBuild.Build.FoodMeshTemplates, studio/build/Build/FoodMeshTemplates.luau), which writes them, and
-- the runtime that clones them on the server and every client (docs/detail-notes/72/runtime-switch.md section 1).
-- Plain data that requires nothing.
--   Folder              the template folder's name, a child of ReplicatedStorage: one Folder per template key
--                       (FoodMeshKeys) under it, each holding one MeshPart named by its upload name
--   Attr.Fingerprint    a template folder's number attribute: the fingerprint of the upload spec it was built from
--                       (CosmeticMeshPlan.fingerprint of FoodMeshKeys.Spec)
-- Owner: the meshes area (brief 72). ModuleScript at ReplicatedStorage.DalbitFood.FoodMeshNames. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FoodMeshNames.luau in the project folder.
local FoodMeshNames = {
	Folder = "DalbitFoodMeshes",
	Attr = table.freeze({
		Fingerprint = "Fingerprint",
	}),
}

return table.freeze(FoodMeshNames)
