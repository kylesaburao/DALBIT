--!strict
-- ProfileMeshes: the Roblox side of the cosmetics' meshes. It builds an item's template from CatalogueMeshes at run time
-- (AssetService:CreateMeshPartAsync for each mesh, AssetService:CreateSurfaceAppearanceAsync for its maps) and holds
-- this machine's one session cache of them (ProfileMeshCache), so the server and each client build an item's template
-- once and ProfileParts clones it for every use.
--
--   ProfileMeshes.session() -> Cache<Template>   the machine's cache (the same one every call): get(id) is the item's
--                                                template when it is ready, else nil (the parts version is built), and
--                                                the first get for an id starts the build; fault(id, reason) warns
--                                                once per item; onReady(fn) calls fn(id) when an item's template becomes ready
--                                                and returns the function that stops the calls
--   ProfileMeshes.cache(list, read) -> Cache<MeshTemplate<M>>   a new session cache over another mesh table (the table
--                                                items' FoodMeshes): list(id) gives the item's meshes to build (nil, with
--                                                the reason to warn or none to stay silent), read(mesh) the fields build
--                                                makes it from; each template is { meshes, parts }
--   ProfileMeshes.build(meshes, read) -> { MeshPart }  a template's parts, one per mesh in order, each unparented with
--                                                its SurfaceAppearance when it has maps; yields; errors (after
--                                                destroying what it made) when any create call fails
-- Types: Buildable (what build reads of a mesh), MeshTemplate (an item's meshes and their MeshParts, parallel),
-- Template (the cosmetics'), Source (the cosmetics' cache's type).
-- Creation yields, so nothing waits on it: an item built before its template is ready is the parts version and stays
-- so; items worn, shown or set down after that use the meshes; the boutique and vitrine rebuild a Model on onReady, and a
-- MOON shop card builds its preview from the meshes the next time it is drawn. An item with no CatalogueMeshes entry is silent; an
-- entry whose ids are not all set, or whose build fails, shows its parts version with one warning per item.
-- Values: the map kinds' CreateSurfaceAppearanceAsync keys are in MAP_KEYS. Owner: the profile (mb1). Pure parts:
-- ProfileMeshRules and ProfileMeshCache. Offline test: none (Roblox calls only; the Studio play run checks them).
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileMeshes. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshes.luau in the project folder.
local AssetService = game:GetService("AssetService")

local CatalogueMeshes = require("./CatalogueMeshes")
local ProfileMeshCache = require("./ProfileMeshCache")

local ProfileMeshes = {}

type Mesh = CatalogueMeshes.Mesh
export type Buildable = { name: string, mesh: string?, maps: CatalogueMeshes.Maps }
export type MeshTemplate<M> = { meshes: { M }, parts: { MeshPart } }
export type Template = MeshTemplate<Mesh>
export type Source = ProfileMeshCache.Cache<Template>

local MAP_KEYS: { [string]: string } = table.freeze({
	color = "ColorMap",
	normal = "NormalMap",
	roughness = "RoughnessMap",
	metalness = "MetalnessMap",
})

local function createPart(m: Buildable): MeshPart
	local uri = m.mesh
	if uri == nil then
		error(m.name .. " has no mesh id")
	end
	local part = AssetService:CreateMeshPartAsync(Content.fromUri(uri))
	local maps: { [string]: Content } = {}
	for kind, key in MAP_KEYS do
		local map = (m.maps :: { [string]: string })[kind]
		if map ~= nil then
			maps[key] = Content.fromUri(map)
		end
	end
	if next(maps) ~= nil then
		local ok, appearance = pcall(AssetService.CreateSurfaceAppearanceAsync, AssetService, maps)
		if not ok then
			part:Destroy()
			error(m.name .. " surface appearance: " .. tostring(appearance))
		end
		(appearance :: SurfaceAppearance).Parent = part
	end
	return part
end

function ProfileMeshes.build<M>(meshes: { M }, read: (M) -> Buildable): { MeshPart }
	local made: { MeshPart } = {}
	for _, m in meshes do
		local ok, part = pcall(createPart, read(m))
		if not ok then
			for _, p in made do
				p:Destroy()
			end
			error(tostring(part), 0)
		end
		table.insert(made, part :: MeshPart)
	end
	return made
end

function ProfileMeshes.cache<M>(
	list: (id: string) -> ({ M }?, string?),
	read: (M) -> Buildable
): ProfileMeshCache.Cache<MeshTemplate<M>>
	return ProfileMeshCache.new({
		list = list,
		create = function(_id: string, meshes: { M }): MeshTemplate<M>
			return { meshes = meshes, parts = ProfileMeshes.build(meshes, read) }
		end,
		spawn = function(fn: () -> ())
			task.spawn(fn)
		end,
		warn = function(message: string)
			warn(message)
		end,
	})
end

local session: Source = ProfileMeshes.cache(function(id: string): ({ Mesh }?, string?)
	local entry = CatalogueMeshes.Items[id]
	if entry == nil then
		return nil, nil
	end
	local meshes = CatalogueMeshes.complete(id)
	if meshes == nil then
		return nil, "its mesh or map ids are not all set"
	end
	return meshes, nil
end, function(m: Mesh): Buildable
	return m
end)

function ProfileMeshes.session(): Source
	return session
end

return table.freeze(ProfileMeshes)
