--!strict
-- ProfileMeshNames: the names the cosmetics' mesh templates share between their Edit-time constructor
-- (ServerStorage.DalbitBuild.Build.CosmeticMeshes, studio/build/Build/CosmeticMeshes.luau), which writes them, and
-- ProfileMeshes, which reads them on the server and every client. Plain data that requires nothing.
--   Folder              the template folder's name, a child of ReplicatedStorage: one Folder per item id under it, each
--                       holding one MeshPart per mesh of the item's CatalogueMeshes entry, named by the mesh's `name`
--   Attr.Fingerprint    an item folder's number attribute: the fingerprint of the CatalogueMeshes entry it was built
--                       from (CosmeticMeshPlan.fingerprint)
-- Owner: the profile's meshes (mb3). ModuleScript at ReplicatedStorage.DalbitProfile.ProfileMeshNames. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshNames.luau in the project folder.
local ProfileMeshNames = {
	Folder = "DalbitCosmeticMeshes",
	Attr = table.freeze({
		Fingerprint = "Fingerprint",
	}),
}

return table.freeze(ProfileMeshNames)
