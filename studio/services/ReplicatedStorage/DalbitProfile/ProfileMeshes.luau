--!strict
-- ProfileMeshes: the Roblox side of the cosmetics' meshes. An item's template is cloned from its Edit-time folder under
-- ReplicatedStorage (ProfileMeshNames.Folder: one Folder per item id holding one MeshPart per mesh, named by the mesh's
-- `name`, built by ServerStorage.DalbitBuild.Build.CosmeticMeshes, since a script can't create a mesh or set a
-- SurfaceAppearance's maps from an asset id at run time), and this machine's one session cache of them
-- (ProfileMeshCache) holds it, so the server and each client clone an item's template once and ProfileParts clones it
-- for every use.
--
--   ProfileMeshes.session() -> Cache<Template>   the machine's cache (the same one every call): get(id) is the item's
--                                                template when it is ready, else nil (the parts version is built), and
--                                                the first get for an id starts the clone; fault(id, reason) warns
--                                                once per item; onReady(fn) calls fn(id) when an item's template becomes ready
--                                                and returns the function that stops the calls
-- Types: Template (the item's meshes and their MeshParts, parallel: the folder's MeshParts cloned in the entry's mesh
-- order, unparented), Source (the cache's type).
-- The clone runs on the cache's own thread, so an item built before its template is ready is the parts version and
-- stays so; items worn, shown or set down after that use the meshes; the boutique and vitrine rebuild a Model on
-- onReady, and a MOON shop card builds its preview from the meshes the next time it is drawn. An item with no
-- CatalogueMeshes entry is silent; an entry whose ids are not all set, with no template folder, or whose folder lacks a
-- mesh's MeshPart shows its parts version with one warning per item.
-- Owner: the profile (mb1). Names: ProfileMeshNames. Pure parts: ProfileMeshRules and ProfileMeshCache. Offline test:
-- none (Roblox calls only; the Studio play run checks them).
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileMeshes. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshes.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CatalogueMeshes = require("./CatalogueMeshes")
local ProfileMeshCache = require("./ProfileMeshCache")
local ProfileMeshNames = require("./ProfileMeshNames")

local ProfileMeshes = {}

type Mesh = CatalogueMeshes.Mesh
export type Template = { meshes: { Mesh }, parts: { MeshPart } }
export type Source = ProfileMeshCache.Cache<Template>

-- the item's template MeshPart for each mesh, in order; nil and the reason when the folder or a mesh's MeshPart is
-- missing
local function templateParts(id: string, meshes: { Mesh }): ({ MeshPart }?, string?)
	local root = ReplicatedStorage:FindFirstChild(ProfileMeshNames.Folder)
	local folder = if root ~= nil then root:FindFirstChild(id) else nil
	if folder == nil then
		return nil, "it has no template folder in " .. ProfileMeshNames.Folder
	end
	local out: { MeshPart } = {}
	for _, m in meshes do
		local part = folder:FindFirstChild(m.name)
		if part == nil or not part:IsA("MeshPart") then
			return nil, "its template folder has no MeshPart " .. m.name
		end
		table.insert(out, part)
	end
	return out, nil
end

local session: Source = ProfileMeshCache.new({
	list = function(id: string): ({ Mesh }?, string?)
		local entry = CatalogueMeshes.Items[id]
		if entry == nil then
			return nil, nil
		end
		local meshes = CatalogueMeshes.complete(id)
		if meshes == nil then
			return nil, "its mesh or map ids are not all set"
		end
		local _, reason = templateParts(id, meshes)
		if reason ~= nil then
			return nil, reason
		end
		return meshes, nil
	end,
	create = function(id: string, meshes: { Mesh }): Template
		local found, reason = templateParts(id, meshes)
		if found == nil then
			error(reason, 0)
		end
		local parts: { MeshPart } = {}
		for _, p in found do
			table.insert(parts, p:Clone())
		end
		return { meshes = meshes, parts = parts }
	end,
	spawn = function(fn: () -> ())
		task.spawn(fn)
	end,
	warn = function(message: string)
		warn(message)
	end,
})

function ProfileMeshes.session(): Source
	return session
end

return table.freeze(ProfileMeshes)
