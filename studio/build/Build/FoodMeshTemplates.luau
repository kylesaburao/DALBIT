--!strict
-- The table meshes' templates, built at Edit time (a script can't create a mesh or set a SurfaceAppearance's maps from
-- an asset id at run time; docs/detail-notes/72/runtime-switch.md section 1): one Folder per template key
-- (FoodMeshKeys.templates over the generated FoodMeshes: the table items' uploads and the chopsticks finishes' meshes)
-- under ReplicatedStorage's template folder (FoodMeshNames.Folder), holding one MeshPart named by its upload name
-- (AssetService:CreateMeshPartAsync of its mesh id). An upload with maps carries a SurfaceAppearance whose map
-- properties are set from its `maps` through MAP_SETTERS, the one table from a map kind to its property, with AlphaMode
-- Transparency when its spec has `alpha`; an upload with no maps (a liquid, a glow) carries none. The food runtime
-- clones these on the server and every client. Outside Build.building: it runs on its own from execute_luau, never at
-- server start.
--   FoodMeshTemplates.build(parent, source) -> Result
--       parent: the template folder's parent (ReplicatedStorage); the folder is made when missing. source: the
--       FoodMeshes module, passed in because Edit's require cache keeps a module required by service path (the caller
--       requires it from a fresh :Clone() of its folder). Per template, from CosmeticMeshPlan.plan over the folders
--       there: a key is built only when it has no folder, its folder's fingerprint (FoodMeshNames.Attr.Fingerprint, the
--       spec's CosmeticMeshPlan.fingerprint) differs, or two folders share its name; a folder of a key no complete item
--       or finish uses is removed; the rest are left as they are. Each template is built unparented and checked locally
--       (one MeshPart named by the upload, a SurfaceAppearance exactly when it has maps), stamped with its fingerprint
--       last, then swapped in for its old folder. A failed create or check leaves that key with no folder (what uses it
--       shows its parts version), warns, and is listed in the result; it never stops the other templates. Each create
--       is one pcall with no retry inside the run: the next run is the retry, since the failed key has no folder and is
--       built again. Yields (each create does).
--   Result: built, kept, removed (keys, sorted); incomplete and incompleteFinishes (ids, sorted: they have no keys and
--   show their parts version); failed ({ key, reason }); and the template folder's totals after the run: templates
--   (folders), meshes (MeshParts) and appearances (SurfaceAppearances).
-- Owner: the meshes area (brief 72). Pure parts: FoodMeshKeys (test studio/services/ReplicatedStorage/DalbitFood/tests/
-- foodmeshkeys.luau) and CosmeticMeshPlan (mb3's, reused as it is; test studio/build/tests/food_mesh_templates.luau).
-- The Roblox calls are checked by the Studio build. ModuleScript at ServerStorage.DalbitBuild.Build.FoodMeshTemplates.
-- Mirror of studio/build/Build/FoodMeshTemplates.luau in the project folder.
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CosmeticMeshPlan = require("./CosmeticMeshPlan")
local FoodMeshKeys = require(ReplicatedStorage.DalbitFood.FoodMeshKeys)
local FoodMeshNames = require(ReplicatedStorage.DalbitFood.FoodMeshNames)

local FoodMeshTemplates = {}

type Spec = FoodMeshKeys.Spec
type Build = CosmeticMeshPlan.Build<Spec>
export type Failure = { key: string, reason: string }
export type Result = {
	built: { string },
	kept: { string },
	removed: { string },
	incomplete: { string },
	incompleteFinishes: { string },
	failed: { Failure },
	templates: number,
	meshes: number,
	appearances: number,
}

local MODULE = "Build/FoodMeshTemplates: "
local ATTR = FoodMeshNames.Attr

-- a map kind (FoodMeshRules.Maps' keys) to the SurfaceAppearance property it sets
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

local function hasMaps(s: Spec): boolean
	return next(s.maps) ~= nil
end

-- the upload's MeshPart, named, with its SurfaceAppearance when it has maps; errors on a create or an unknown map kind
local function makePart(s: Spec): MeshPart
	local part = AssetService:CreateMeshPartAsync(Content.fromUri(s.mesh))
	part.Name = s.name
	if hasMaps(s) then
		local sa = Instance.new("SurfaceAppearance")
		if s.alpha then
			sa.AlphaMode = Enum.AlphaMode.Transparency
		end
		for kind, map in s.maps :: { [string]: string } do
			local set = MAP_SETTERS[kind]
			if set == nil then
				sa:Destroy()
				part:Destroy()
				error(s.name .. " has a map kind with no property: " .. kind)
			end
			set(sa, Content.fromUri(map))
		end
		sa.Parent = part
	end
	return part
end

-- the local check: the folder holds exactly the upload's MeshPart, with a SurfaceAppearance exactly when it has maps;
-- the problem, or nil
local function problem(folder: Folder, s: Spec): string?
	if #folder:GetChildren() ~= 1 then
		return string.format("%d children for one upload", #folder:GetChildren())
	end
	local part = folder:FindFirstChild(s.name)
	if part == nil or not part:IsA("MeshPart") then
		return s.name .. " is not a MeshPart in the folder"
	end
	local dressed = false
	for _, child in part:GetChildren() do
		dressed = dressed or child:IsA("SurfaceAppearance")
	end
	if dressed ~= hasMaps(s) then
		return s.name .. "'s SurfaceAppearance does not match its maps"
	end
	return nil
end

-- the key's folder, built unparented and checked, stamped last; nil and the reason on any failure
local function buildTemplate(b: Build): (Folder?, string?)
	local folder = Instance.new("Folder")
	folder.Name = b.id
	local ok, made = pcall(makePart, b.meshes)
	if not ok then
		folder:Destroy()
		return nil, tostring(made)
	end
	(made :: MeshPart).Parent = folder
	local why = problem(folder, b.meshes)
	if why ~= nil then
		folder:Destroy()
		return nil, why
	end
	folder:SetAttribute(ATTR.Fingerprint, b.fingerprint)
	return folder, nil
end

-- every child of root named key destroyed
local function clear(root: Instance, key: string)
	for _, child in root:GetChildren() do
		if child.Name == key then
			child:Destroy()
		end
	end
end

local function templateRoot(parent: Instance): Instance
	local root = parent:FindFirstChild(FoodMeshNames.Folder)
	if root ~= nil then
		return root
	end
	local made = Instance.new("Folder")
	made.Name = FoodMeshNames.Folder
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
	for _, template in root:GetChildren() do
		result.templates += 1
		for _, d in template:GetDescendants() do
			if d:IsA("MeshPart") then
				result.meshes += 1
			elseif d:IsA("SurfaceAppearance") then
				result.appearances += 1
			end
		end
	end
end

function FoodMeshTemplates.build(parent: Instance, source: FoodMeshKeys.Source): Result
	local root = templateRoot(parent)
	local templates = FoodMeshKeys.templates(source)
	local plan = CosmeticMeshPlan.plan(templates.specs, templates.lookup, existing(root))
	local result: Result = {
		built = {},
		kept = plan.kept,
		removed = plan.removals,
		incomplete = templates.incomplete,
		incompleteFinishes = templates.incompleteFinishes,
		failed = {},
		templates = 0,
		meshes = 0,
		appearances = 0,
	}
	for _, key in plan.removals do
		clear(root, key)
	end
	for _, b in plan.builds do
		local folder, why = buildTemplate(b)
		clear(root, b.id)
		if folder == nil then
			local reason = why or "no reason given"
			table.insert(result.failed, { key = b.id, reason = reason })
			warn(MODULE .. b.id .. " has no template (what uses it shows its parts version): " .. reason)
		else
			folder.Parent = root
			table.insert(result.built, b.id)
		end
	end
	count(root, result)
	return result
end

return table.freeze(FoodMeshTemplates)
