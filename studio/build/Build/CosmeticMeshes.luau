--!strict
-- The cosmetics' mesh templates, built at Edit time (a script can't create a mesh or set a SurfaceAppearance's maps
-- from an asset id at run time): for each catalogue item whose CatalogueMeshes entry is complete, one Folder named by
-- the item id under ReplicatedStorage's template folder (ProfileMeshNames.Folder), holding one MeshPart per mesh in the
-- entry's order, named by the mesh's `name` (AssetService:CreateMeshPartAsync of its mesh id). A mesh with maps carries
-- a SurfaceAppearance whose map properties are set from its `maps` through MAP_SETTERS, the one table from a map kind to
-- its property; a glow mesh (no maps) carries none. ProfileMeshes clones these on the server and every client. Outside
-- Build.building: it runs on its own from execute_luau, never at server start.
--   CosmeticMeshes.build(parent, catalogue) -> Result
--       parent: the template folder's parent (ReplicatedStorage); the folder is made when missing. catalogue: the
--       CatalogueMeshes module, passed in because Edit's require cache keeps a module required by service path (the
--       caller requires a fresh :Clone() of it). Per element, from CosmeticMeshPlan.plan over the folders there: an
--       item is built only when it has no folder, its folder's fingerprint (ProfileMeshNames.Attr.Fingerprint, the
--       entry's CosmeticMeshPlan.fingerprint) differs, or two folders share its name; a folder of an item gone or no
--       longer complete is removed; the rest are left as they are. Each item is built unparented and checked locally
--       (one MeshPart per mesh, by name, a SurfaceAppearance exactly on those with maps), stamped with its fingerprint
--       last, then swapped in for its old folder. A failed create or check leaves that item with no folder (the
--       runtime shows its parts version), warns, and is listed in the result; it never stops the other items. Each
--       create is one pcall with no retry inside the run: the next run is the retry, since the failed item has no
--       folder and is built again. Yields (each create does).
--   Result: built, kept, removed, skipped (ids, sorted); failed ({ id, reason }); and the template folder's totals
--   after the run: items (folders), meshes (MeshParts) and appearances (SurfaceAppearances).
-- Owner: the profile's meshes (mb3). Pure part: CosmeticMeshPlan (test studio/build/tests/cosmetic_meshes.luau). The
-- Roblox calls are checked by the Studio build. ModuleScript at ServerStorage.DalbitBuild.Build.CosmeticMeshes. Mirror
-- of studio/build/Build/CosmeticMeshes.luau in the project folder.
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CosmeticMeshPlan = require("./CosmeticMeshPlan")
local CatalogueMeshes = require(ReplicatedStorage.DalbitProfile.CatalogueMeshes)
local ProfileMeshNames = require(ReplicatedStorage.DalbitProfile.ProfileMeshNames)

local CosmeticMeshes = {}

type Catalogue = typeof(CatalogueMeshes)
type Mesh = CatalogueMeshes.Mesh
type Build = CosmeticMeshPlan.Build<{ Mesh }>
export type Failure = { id: string, reason: string }
export type Result = {
	built: { string },
	kept: { string },
	removed: { string },
	skipped: { string },
	failed: { Failure },
	items: number,
	meshes: number,
	appearances: number,
}

local MODULE = "Build/CosmeticMeshes: "
local ATTR = ProfileMeshNames.Attr

-- a map kind (CatalogueMeshes.Maps' keys) to the SurfaceAppearance property it sets
local MAP_SETTERS: { [string]: (SurfaceAppearance, Content) -> () } = table.freeze({
	color = function(sa: SurfaceAppearance, c: Content)
		sa.ColorMapContent = c
	end,
	normal = function(sa: SurfaceAppearance, c: Content)
		sa.NormalMapContent = c
	end,
	roughness = function(sa: SurfaceAppearance, c: Content)
		sa.RoughnessMapContent = c
	end,
	metalness = function(sa: SurfaceAppearance, c: Content)
		sa.MetalnessMapContent = c
	end,
})

local function hasMaps(m: Mesh): boolean
	return next(m.maps) ~= nil
end

-- one mesh's MeshPart, named, with its SurfaceAppearance when it has maps; errors on a create or an unknown map kind
local function makePart(m: Mesh): MeshPart
	local uri = m.mesh
	if uri == nil then
		error(m.name .. " has no mesh id")
	end
	local part = AssetService:CreateMeshPartAsync(Content.fromUri(uri))
	part.Name = m.name
	if hasMaps(m) then
		local sa = Instance.new("SurfaceAppearance")
		for kind, map in m.maps :: { [string]: string } do
			local set = MAP_SETTERS[kind]
			if set == nil then
				part:Destroy()
				error(m.name .. " has a map kind with no property: " .. kind)
			end
			set(sa, Content.fromUri(map))
		end
		sa.Parent = part
	end
	return part
end

-- the local check: the folder holds exactly one MeshPart per mesh, by name, each with a SurfaceAppearance exactly when
-- its mesh has maps; the first problem, or nil
local function problem(folder: Folder, meshes: { Mesh }): string?
	if #folder:GetChildren() ~= #meshes then
		return string.format("%d children for %d meshes", #folder:GetChildren(), #meshes)
	end
	for _, m in meshes do
		local part = folder:FindFirstChild(m.name)
		if part == nil or not part:IsA("MeshPart") then
			return m.name .. " is not a MeshPart in the folder"
		end
		local dressed = false
		for _, child in part:GetChildren() do
			dressed = dressed or child:IsA("SurfaceAppearance")
		end
		if dressed ~= hasMaps(m) then
			return m.name .. "'s SurfaceAppearance does not match its maps"
		end
	end
	return nil
end

-- the item's folder, built unparented and checked, stamped last; nil and the reason on any failure
local function buildItem(b: Build): (Folder?, string?)
	local folder = Instance.new("Folder")
	folder.Name = b.id
	for _, m in b.meshes do
		local ok, made = pcall(makePart, m)
		if not ok then
			folder:Destroy()
			return nil, m.name .. ": " .. tostring(made)
		end
		(made :: MeshPart).Parent = folder
	end
	local why = problem(folder, b.meshes)
	if why ~= nil then
		folder:Destroy()
		return nil, why
	end
	folder:SetAttribute(ATTR.Fingerprint, b.fingerprint)
	return folder, nil
end

-- every child of root named id destroyed
local function clear(root: Instance, id: string)
	for _, child in root:GetChildren() do
		if child.Name == id then
			child:Destroy()
		end
	end
end

local function templateRoot(parent: Instance): Instance
	local root = parent:FindFirstChild(ProfileMeshNames.Folder)
	if root ~= nil then
		return root
	end
	local made = Instance.new("Folder")
	made.Name = ProfileMeshNames.Folder
	made.Parent = parent
	return made
end

local function existing(root: Instance): { CosmeticMeshPlan.Folder }
	local out: { CosmeticMeshPlan.Folder } = {}
	for _, child in root:GetChildren() do
		local print = child:GetAttribute(ATTR.Fingerprint)
		table.insert(out, { id = child.Name, fingerprint = if type(print) == "number" then print else nil })
	end
	return out
end

-- the result's totals over the template folder as it stands
local function count(root: Instance, result: Result)
	for _, item in root:GetChildren() do
		result.items += 1
		for _, d in item:GetDescendants() do
			if d:IsA("MeshPart") then
				result.meshes += 1
			elseif d:IsA("SurfaceAppearance") then
				result.appearances += 1
			end
		end
	end
end

function CosmeticMeshes.build(parent: Instance, catalogue: Catalogue): Result
	local root = templateRoot(parent)
	local plan = CosmeticMeshPlan.plan(catalogue.Items, catalogue.complete, existing(root))
	local result: Result = {
		built = {},
		kept = plan.kept,
		removed = plan.removals,
		skipped = plan.skipped,
		failed = {},
		items = 0,
		meshes = 0,
		appearances = 0,
	}
	for _, id in plan.removals do
		clear(root, id)
	end
	for _, b in plan.builds do
		local folder, why = buildItem(b)
		clear(root, b.id)
		if folder == nil then
			local reason = why or "no reason given"
			table.insert(result.failed, { id = b.id, reason = reason })
			warn(MODULE .. b.id .. " has no template (its parts version shows): " .. reason)
		else
			folder.Parent = root
			table.insert(result.built, b.id)
		end
	end
	count(root, result)
	return result
end

return table.freeze(CosmeticMeshes)
