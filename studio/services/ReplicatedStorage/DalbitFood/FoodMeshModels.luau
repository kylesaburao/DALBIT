--!strict
-- FoodMeshModels: the Roblox side of the table items' meshes (brief 72 items 14, 15 and 17; brief 74 item 38;
-- docs/detail-notes/72/runtime-switch.md section 1, docs/detail-notes/72/mesh-contract.md). It is the one owner that
-- builds a mesh model, on the server (held copies, trays, tablets, the held tools) and on every client (TableDetail's
-- models): a constructor builds the parts version, then dress swaps it for the item's meshes, and a stage change only
-- shows and hides them.
-- The templates are place content built at Edit time (ServerStorage.DalbitBuild.Build.FoodMeshTemplates fills
-- ReplicatedStorage.<FoodMeshNames.Folder>, one Folder per FoodMeshKeys template key holding one MeshPart), so they are
-- there before any script runs: an item is meshed from its first use, or shows its parts version all session. Its
-- template keys come from FoodMeshKeys.templates(FoodMeshes), the call the Build makes. This machine's one session
-- (ProfileMeshCache, keyed by item id; another for the chopsticks finishes) clones an item's uploads once, a local
-- FindFirstChild and Clone with no yield. An id FoodMeshes does not have is silent; an incomplete item, or a missing
-- template folder or MeshPart, warns once and keeps the parts version; with no template root at all one warning says so.
--
--   FoodMeshModels.itemFor(recipe, attrs) -> string?   the FoodMeshes item an entry is (FoodMeshRules.itemFor; a tie
--       warns once per recipe and gives nil). An item of a length family (a grill piece's short, mid and long) is the
--       family's nearest to the entry's PieceLen (Grill.ATTR.Length, its share of the cut's length) through
--       FoodMeshRules.nearestLength; past the family's longest (FoodMeshRules.pastLengths: a whole strip off a platter,
--       a strip lifted uncut) it is the cut's slab meat (Kit.Food.Mesh.SlabRecipe on the same attributes), which dress
--       shortens to the share as FoodRecipes.onSlab does; an entry without a PieceLen is the item its selector names
--   FoodMeshModels.ready(recipe, attrs) -> boolean     that item's template is ready (its first ask clones it)
--   FoodMeshModels.dress(model, recipe, attrs) -> boolean   after a constructor built the parts version: false (the
--       parts stay) with no item or no template. Else every BasePart goes but the item's keep list (matched by name and
--       nested Model path; a kept part with show false is hidden), nested Models stay, and every placement of every
--       stage (FoodMeshRules.parts) is added as a clone of its upload's MeshPart at the model's pivot: decor, named by
--       its placement (Liquid, Foam), in its nested Model (made at its pivot when missing), carrying the stages it
--       shows at (Kit.Food.Mesh StagesAttribute) and its shown transparency (T0Attribute); a liquid or rider its RelCF
--       at table scale (RelCFAttribute: its placement with FoodMeshes.Turn taken off, FoodMeshRules.unturn, the item's
--       frame setFill steps the fill in, while the part keeps the turn) and a liquid its FullH; a tinted role FoodSide
--       and FoodRole (Kit.Food.Models SideAttribute, RoleAttribute); a vessel VesselAttribute; liquid and glow their finish or look, a textured mesh
--       its finish's transparency. Then the model gets ItemAttribute, restage shows its stage, a model with a Liquid is
--       filled to attrs' Fill (FoodDrinks.setFill; 1 without one), each tinted mesh is painted as the parts version's
--       part of its side and role was (the raw tint the constructor gave), and a slab meat standing for a piece past its
--       length family is shortened to the piece's share (shorten)
--   FoodMeshModels.restage(model, attrs) -> changeAt?   nothing on a parts model. On a dressed one: StageAttribute =
--       FoodMeshRules.stageFor's stage; each mesh part at its shown transparency (TintAttribute when painted, else
--       T0Attribute) where it shows, else 1; the shown stage's liquids and riders get RelCF (RelCFAttribute times the
--       model's Kit.Food.Tools.ScaleAttribute, so a held copy HeldSize scaled stays in scale) and the others lose it; the
--       shown stage's liquid is named Liquid and the others ParkedName. No instance is made or destroyed. changeAt: the
--       server time a simmering pot's next spoonful shows
--   FoodMeshModels.paint(part, colour, material?, transparency?)   the one painter of tinted parts: a part with a
--       SurfaceAppearance takes the colour on it (its material stays), a plain part Color and Material. A transparency
--       on a mesh part is kept as TintAttribute and shown only while its stage shows; on a plain part it is set. No
--       transparency: no Transparency or attribute is written
--   FoodMeshModels.isVessel(part, keepAttribute) -> boolean   what a worn flair replaces: on a dressed model a part with
--       VesselAttribute, on a parts model a part without keepAttribute (FoodModels.ATTR.Keep)
--   FoodMeshModels.meshedIn(held) -> Model?   the dressed model of a held copy: a child Model of it (the chopsticks' morsel, whose bite stages
--       show), else the copy itself
--   FoodMeshModels.bitten(model) -> boolean   a dressed model's item shows its bites as stages (FoodMeshRules.driver is
--       PREFIX.Bites); false for a parts model or an item with no bite stages (a slab meat standing for a long piece)
--   FoodMeshModels.shorten(model, share)   a dressed grill meat at `share` (0..1) of its cut's length, as FoodMeat.meat's
--       share draws a cut bite: each mesh part's size and place along the pivot's X
--   FoodMeshModels.finish(model, key) -> boolean   a CHOPSTICKS cosmetic's flair model (ProfileParts.flair: its pieces
--       in its pivot's frame, item units times the house piece's size along its X, leaning as the house piece does) shown
--       as FoodMeshes.Finishes[key]'s meshes: its BaseParts replaced by the finish's meshes, each its size and place times
--       the finish's studs, at the house piece's lean (Kit.Profile.FlairBase[finish.part]); false (the parts stay) with
--       no finish, no template or an axis other than X
-- Types: Attrs, Template, FinishTemplate.
-- Values: Kit.Food.Mesh, Kit.Food.Models (SideAttribute, RoleAttribute, Levels), Kit.Food.Detail.Attr (Level, DishLeft,
-- Fill), Kit.Food.Table.PiecesAttribute, Hand.ATTR.EntryBitesLeft, Grill.ATTR.Length, Kit.Food.Stew, Kit.Food.Tools.ScaleAttribute,
-- Kit.Profile.FlairBase, FoodModelKit (PART, ATTR, PROP), the server's clock (workspace:GetServerTimeNow()).
-- Owner: the food area (the runtime switch, brief 72). Pure parts: FoodMeshRules, FoodMeshKeys, ProfileMeshCache.
-- Offline test: tests/foodmodels.luau's mesh section (on the build mock, fake templates).
-- ModuleScript at ReplicatedStorage.DalbitFood.FoodMeshModels. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FoodMeshModels.luau.
local FoodDrinks = require("./FoodDrinks")
local FoodMeshes = require("./FoodMeshes")
local FoodMeshKeys = require("./FoodMeshKeys")
local FoodMeshNames = require("./FoodMeshNames")
local FoodMeshRules = require("./FoodMeshRules")
local FoodModelKit = require("./FoodModelKit")
local Grill = require("./Grill")
local Hand = require("./Hand")
local ProfileMeshCache = require("../DalbitProfile/ProfileMeshCache")
local SayOnce = require("../DalbitShared/SayOnce")

local FoodMeshModels = {}

type Mesh = FoodMeshRules.Mesh
type Item = FoodMeshRules.Item
type FinishMesh = FoodMeshRules.FinishMesh
export type Attrs = { [string]: any }
-- an item's session template: its item, each upload's MeshPart (a session clone) by upload name, its placements
export type Template = { item: Item, uploads: { [string]: MeshPart }, parts: { FoodMeshRules.Part } }
-- a finish's session template: the finish and each mesh's MeshPart by upload name
export type FinishTemplate = { finish: FoodMeshRules.Finish, uploads: { [string]: MeshPart } }

local Kit = FoodModelKit.Kit
local MESH = Kit.Food.Mesh
local MODELS = Kit.Food.Models
local A = Kit.Food.Detail.Attr
local PART, ATTR, PROP = FoodModelKit.PART, FoodModelKit.ATTR, FoodModelKit.PROP
local ROLE, TINTED = FoodMeshRules.ROLE, FoodMeshRules.TINTED
-- Roblox's class names read here
local CLASS = table.freeze({
	Part = "BasePart",
	MeshPart = "MeshPart",
	Model = "Model",
	Appearance = "SurfaceAppearance",
})
-- a hidden mesh part's transparency
local HIDDEN = 1
-- between the segments of a nested Model's path (FoodMeshes' models keys) and of a Kit finish's path
local PATH_SEP, FINISH_SEP = "/", "."
-- the only unit axis a finish is placed along (the house piece's length, its X)
local FINISH_AXIS = "X"
local WARNING = "FoodMeshModels: "

local say = SayOnce.new(function(message: string)
	warn(message)
end)

-- the stage context's names (runtime-switch.md section 1 "The stage context")
local NAMES: FoodMeshRules.Names = {
	level = A.Level,
	dishLeft = A.DishLeft,
	fill = A.Fill,
	pieces = Kit.Food.Table.PiecesAttribute,
	bitesLeft = Hand.ATTR.EntryBitesLeft,
}

local templates = FoodMeshKeys.templates(FoodMeshes)
local index = FoodMeshRules.index(FoodMeshes.Items)

-- ---------------------------------------------------------------- the sessions

-- ReplicatedStorage's template folder (this module's folder's parent holds it); nil, warned once, when it is not there
local function root(): Instance?
	local here = script.Parent
	local storage = if here ~= nil then here.Parent else nil
	local found = if storage ~= nil then storage:FindFirstChild(FoodMeshNames.Folder) else nil
	if found == nil then
		say(
			FoodMeshNames.Folder,
			WARNING .. "there is no " .. FoodMeshNames.Folder .. ": every table item shows its parts"
		)
	end
	return found
end

-- each upload's template MeshPart cloned, by upload name; errors naming the first missing folder or MeshPart
local function cloneUploads(keys: { [string]: string }?, names: { string }): { [string]: MeshPart }
	local folders = root()
	if folders == nil or keys == nil then
		error("no template keys or folder", 0)
	end
	local out: { [string]: MeshPart } = {}
	for _, name in names do
		local key = keys[name]
		local folder = if key ~= nil then folders:FindFirstChild(key) else nil
		local part = if folder ~= nil then folder:FindFirstChild(name) else nil
		if part == nil or not part:IsA(CLASS.MeshPart) then
			error("its template " .. tostring(key) .. " has no MeshPart " .. name, 0)
		end
		out[name] = (part :: MeshPart):Clone()
	end
	return out
end

local items: ProfileMeshCache.Cache<Template> = ProfileMeshCache.new({
	list = function(id: string): ({ Mesh }?, string?)
		if FoodMeshes.Items[id] == nil then
			return nil, nil
		end
		local item = FoodMeshes.complete(id)
		if item == nil then
			return nil, "its mesh or map ids are not all set"
		end
		if root() == nil then
			return nil, nil
		end
		return FoodMeshRules.uploads(item), nil
	end,
	create = function(id: string, uploads: { Mesh }): Template
		local item = FoodMeshes.complete(id) :: Item
		local names: { string } = {}
		for _, u in uploads do
			table.insert(names, u.name)
		end
		return { item = item, uploads = cloneUploads(templates.keys[id], names), parts = FoodMeshRules.parts(item) }
	end,
	warn = function(message: string)
		warn(message)
	end,
})

local finishes: ProfileMeshCache.Cache<FinishTemplate> = ProfileMeshCache.new({
	list = function(key: string): ({ FinishMesh }?, string?)
		if FoodMeshes.Finishes[key] == nil then
			return nil, nil
		end
		local finish = FoodMeshes.finishComplete(key)
		if finish == nil then
			return nil, "its mesh or map ids are not all set"
		end
		if root() == nil then
			return nil, nil
		end
		return finish.meshes, nil
	end,
	create = function(key: string, meshes: { FinishMesh }): FinishTemplate
		local names: { string } = {}
		for _, m in meshes do
			table.insert(names, m.name)
		end
		local finish = FoodMeshes.finishComplete(key) :: FoodMeshRules.Finish
		return { finish = finish, uploads = cloneUploads(templates.finishes[key], names) }
	end,
	warn = function(message: string)
		warn(message)
	end,
})

-- ---------------------------------------------------------------- the item

-- the item an entry of `recipe` is by its selectors; a tie warns once per recipe and gives nil
local function selected(recipe: string, attrs: Attrs): string?
	local id, reason = FoodMeshRules.itemFor(index, recipe, attrs)
	if reason ~= nil then
		say(recipe, WARNING .. reason .. ": it shows its parts")
	end
	return id
end

-- the nearest of the item's length family to the entry's share of its cut; past the family's longest, the cut's slab
-- meat and the share it is shortened to; the item itself without a family or a share
local function sizedFor(id: string, attrs: Attrs): (string?, number?)
	local item = FoodMeshes.Items[id]
	local share = attrs[Grill.ATTR.Length]
	if item == nil or type(share) ~= "number" then
		return id, nil
	end
	if FoodMeshRules.pastLengths(item, share) then
		return selected(MESH.SlabRecipe, attrs), share
	end
	return FoodMeshRules.nearestLength(item, share) or id, nil
end

-- the item an entry is, and the share its slab meat is shortened to (nil for any other item)
local function resolve(recipe: string?, attrs: Attrs): (string?, number?)
	if type(recipe) ~= "string" then
		return nil, nil
	end
	local id = selected(recipe, attrs)
	if id == nil then
		return nil, nil
	end
	return sizedFor(id, attrs)
end

function FoodMeshModels.itemFor(recipe: string?, attrs: Attrs): string?
	return (resolve(recipe, attrs))
end

function FoodMeshModels.ready(recipe: string?, attrs: Attrs): boolean
	local id = FoodMeshModels.itemFor(recipe, attrs)
	return id ~= nil and items.get(id) ~= nil
end

local function vector(v: FoodMeshRules.Vec, k: number): Vector3
	return Vector3.new(v.x * k, v.y * k, v.z * k)
end

-- FoodMeshRules.components' 12 numbers as a CFrame, its position k times as far (a finish's item units in studs); the
-- rotation's columns are its x, y and z axes
local function frameOf(c: { number }, k: number): CFrame
	return CFrame.fromMatrix(
		Vector3.new(c[1] * k, c[2] * k, c[3] * k),
		Vector3.new(c[4], c[7], c[10]),
		Vector3.new(c[5], c[8], c[11]),
		Vector3.new(c[6], c[9], c[12])
	)
end

-- a Kit value by its dotted path (Palette.Glass, Food.Models.Finish.Beer); nil, warned once, when Kit has none
local function kitValue(path: string): any
	local node: any = Kit
	for seg in string.gmatch(path, "[^" .. FINISH_SEP .. "]+") do
		node = if type(node) == "table" then node[seg] else nil
	end
	if node == nil then
		say(path, WARNING .. "Kit has no finish " .. path .. ": its meshes keep their template look")
	end
	return node
end

-- the part as decor: anchored, never colliding, touched or casting a shadow (FoodModelKit's parts')
local function decor(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = false
end

-- a resolved look on the part
local function applyLook(p: BasePart, look: FoodMeshRules.Look)
	local material = Enum.Material:FromName(look.material)
	if material ~= nil then
		p.Material = material
	else
		say(look.material, WARNING .. "no Enum.Material " .. look.material .. ": that look keeps its template material")
	end
	p.Color = Color3.fromRGB(look.rgb[1], look.rgb[2], look.rgb[3])
	p.Transparency = look.transparency
	p.Reflectance = look.reflectance
end

-- the mesh's finish or look on the part (liquid and glow take the whole finish, a textured mesh its transparency);
-- returns the part's shown transparency
local function finishPart(p: BasePart, m: Mesh): number
	local whole = m.role == ROLE.Liquid or m.role == ROLE.Glow
	local look = m.look
	if look ~= nil then
		if whole then
			applyLook(p, look)
		end
		p.Transparency = look.transparency
		return look.transparency
	end
	local value = if m.finish ~= nil then kitValue(m.finish) else nil
	local resolved = if value ~= nil then FoodModelKit.with(value) else nil
	if resolved ~= nil and whole then
		Kit.finish(p, resolved, PROP)
	end
	local t = if resolved ~= nil and resolved.Transparency ~= nil then resolved.Transparency else 0
	p.Transparency = t
	return t
end

-- the nested Model at `path` under the model, each missing one made at its pivot (the item's models, else its parent's)
local function nested(model: Model, pivot: CFrame, item: Item, path: string?): Model
	if path == nil then
		return model
	end
	local at: Model = model
	local joined = ""
	for seg in string.gmatch(path, "[^" .. PATH_SEP .. "]+") do
		joined = if joined == "" then seg else joined .. PATH_SEP .. seg
		local found = at:FindFirstChild(seg)
		if found ~= nil and found:IsA(CLASS.Model) then
			at = found :: Model
		else
			local made = Instance.new("Model")
			made.Name = seg
			local frame = item.models[joined]
			made.WorldPivot = if frame ~= nil
				then pivot * frameOf(FoodMeshRules.components(frame), 1)
				else at:GetPivot()
			made.Parent = at
			at = made
		end
	end
	return at
end

-- one placement added: a clone of its upload's MeshPart at the pivot, carrying what the switch and setFill read
local function addPart(model: Model, pivot: CFrame, t: Template, placed: FoodMeshRules.Part)
	local m = placed.mesh
	local at = FoodMeshRules.placement(m)
	local p = t.uploads[m.name]:Clone()
	p.Name = at.name
	p.Size = vector(at.size, 1)
	local rel = frameOf(at.frame, 1)
	p.CFrame = pivot * rel
	decor(p)
	if at.rides then
		p:SetAttribute(MESH.RelCFAttribute, frameOf(FoodMeshRules.unturn(at.frame, FoodMeshes.Turn), 1))
	end
	if at.fullH ~= nil then
		p:SetAttribute(ATTR.FullH, at.fullH)
	end
	if TINTED[m.role] and m.side ~= nil then
		p:SetAttribute(MODELS.SideAttribute, m.side)
		p:SetAttribute(MODELS.RoleAttribute, m.role)
	end
	if m.vessel == true then
		p:SetAttribute(MESH.VesselAttribute, true)
	end
	p:SetAttribute(MESH.T0Attribute, finishPart(p, m))
	p:SetAttribute(MESH.StagesAttribute, FoodMeshRules.joinStages(placed.stages))
	p.Parent = nested(model, pivot, t.item, at.model)
end

-- the nested Model names from the model down to the part's parent
local function pathOf(model: Model, part: Instance): { string }
	local out: { string } = {}
	local at = part.Parent
	while at ~= nil and at ~= model do
		if at:IsA(CLASS.Model) then
			table.insert(out, 1, at.Name)
		end
		at = at.Parent
	end
	return out
end

local function keepOf(keep: { FoodMeshRules.Keep }, name: string, path: { string }): FoodMeshRules.Keep?
	local joined = table.concat(path, PATH_SEP)
	for _, k in keep do
		if k.name == name and table.concat(k.path, PATH_SEP) == joined then
			return k
		end
	end
	return nil
end

-- a tinted part's look, by its side and role
type Tint = { colour: Color3, material: Enum.Material, transparency: number }

local function tintKey(side: any, role: any): string
	return tostring(side) .. PATH_SEP .. tostring(role)
end

-- the parts version's BaseParts gone but the kept ones (a kept part not shown hidden); the raw tint of each side and
-- role it had
local function strip(model: Model, keep: { FoodMeshRules.Keep }): { [string]: Tint }
	local tints: { [string]: Tint } = {}
	for _, d in model:GetDescendants() do
		if not d:IsA(CLASS.Part) then
			continue
		end
		local p = d :: BasePart
		local k = keepOf(keep, p.Name, pathOf(model, p))
		if k ~= nil then
			if not k.show then
				p.Transparency = HIDDEN
			end
			continue
		end
		local side = p:GetAttribute(MODELS.SideAttribute)
		if side ~= nil then
			local key = tintKey(side, p:GetAttribute(MODELS.RoleAttribute))
			tints[key] = tints[key] or { colour = p.Color, material = p.Material, transparency = p.Transparency }
		end
		p:Destroy()
	end
	return tints
end

-- each tinted mesh part painted as the parts version's part of its side and role was
local function paintRaw(model: Model, tints: { [string]: Tint })
	for _, d in model:GetDescendants() do
		local side = d:GetAttribute(MODELS.SideAttribute)
		if side ~= nil and d:IsA(CLASS.Part) then
			local tint = tints[tintKey(side, d:GetAttribute(MODELS.RoleAttribute))]
			if tint ~= nil then
				FoodMeshModels.paint(d :: BasePart, tint.colour, tint.material, tint.transparency)
			end
		end
	end
end

function FoodMeshModels.dress(model: Model, recipe: string, attrs: Attrs): boolean
	local id, share = resolve(recipe, attrs)
	local t = if id ~= nil then items.get(id) else nil
	if id == nil or t == nil then
		return false
	end
	local pivot = model:GetPivot()
	local tints = strip(model, t.item.keep)
	-- the pivot stays where it was, whichever part went (a PrimaryPart among them)
	model.WorldPivot = pivot
	for _, placed in t.parts do
		addPart(model, pivot, t, placed)
	end
	model:SetAttribute(MESH.ItemAttribute, id)
	FoodMeshModels.restage(model, attrs)
	if model:FindFirstChild(PART.Liquid) ~= nil then
		local fill = attrs[A.Fill]
		FoodDrinks.setFill(model, if type(fill) == "number" then fill else 1)
	end
	paintRaw(model, tints)
	if share ~= nil then
		FoodMeshModels.shorten(model, share)
	end
	return true
end

-- ---------------------------------------------------------------- the stage

local function context(): FoodMeshRules.Context
	return { names = NAMES, levels = MODELS.Levels, stew = Kit.Food.Stew, now = workspace:GetServerTimeNow() }
end

-- the model's HeldSize scale (1 at table size)
local function scaleOf(model: Model): number
	local s = model:GetAttribute(Kit.Food.Tools.ScaleAttribute)
	return if type(s) == "number" and s > 0 then s else 1
end

-- a mesh part's shown transparency: its tint's when painted, else its own
local function shownOf(p: BasePart): number
	local tint = p:GetAttribute(MESH.TintAttribute)
	if type(tint) == "number" then
		return tint
	end
	local t0 = p:GetAttribute(MESH.T0Attribute)
	return if type(t0) == "number" then t0 else 0
end

-- the mesh part shown or hidden, the fill handles with it
local function show(p: BasePart, on: boolean, k: number)
	p.Transparency = if on then shownOf(p) else HIDDEN
	local rel = p:GetAttribute(MESH.RelCFAttribute)
	if typeof(rel) ~= "CFrame" then
		return
	end
	-- its offset from the pivot k times as far (HeldSize's scaling of RelCF)
	p:SetAttribute(ATTR.RelCF, if on then rel + rel.Position * (k - 1) else nil)
	if p:GetAttribute(ATTR.FullH) ~= nil then
		p.Name = if on then PART.Liquid else MESH.ParkedName
	end
end

function FoodMeshModels.restage(model: Model, attrs: Attrs): number?
	local id = model:GetAttribute(MESH.ItemAttribute)
	local item = if type(id) == "string" then FoodMeshes.Items[id] else nil
	if item == nil then
		return nil
	end
	local stage, changeAt = FoodMeshRules.stageFor(item, attrs, context())
	if stage == nil then
		return nil
	end
	model:SetAttribute(MESH.StageAttribute, stage)
	local k = scaleOf(model)
	for _, d in model:GetDescendants() do
		local stages = d:GetAttribute(MESH.StagesAttribute)
		if type(stages) == "string" and d:IsA(CLASS.Part) then
			show(d :: BasePart, FoodMeshRules.showsAt(stages, stage), k)
		end
	end
	return changeAt
end

-- whether a mesh part's stage shows now (its dressed model's StageAttribute)
local function showsNow(p: BasePart, stages: string): boolean
	local at = p.Parent
	while at ~= nil do
		if at:GetAttribute(MESH.ItemAttribute) ~= nil then
			local stage = at:GetAttribute(MESH.StageAttribute)
			return type(stage) == "string" and FoodMeshRules.showsAt(stages, stage)
		end
		at = at.Parent
	end
	return true
end

function FoodMeshModels.paint(part: BasePart, colour: Color3, material: Enum.Material?, transparency: number?)
	local appearance = part:FindFirstChildOfClass(CLASS.Appearance)
	if appearance ~= nil then
		(appearance :: SurfaceAppearance).Color = colour
	else
		part.Color = colour
		if material ~= nil then
			part.Material = material
		end
	end
	if transparency == nil then
		return
	end
	local stages = part:GetAttribute(MESH.StagesAttribute)
	if type(stages) ~= "string" then
		part.Transparency = transparency
		return
	end
	-- the same tint again (a cooking side's colour moving): restage and the last paint already show it
	if part:GetAttribute(MESH.TintAttribute) == transparency then
		return
	end
	part:SetAttribute(MESH.TintAttribute, transparency)
	if showsNow(part, stages) then
		part.Transparency = transparency
	end
end

function FoodMeshModels.isVessel(part: BasePart, keepAttribute: string): boolean
	local parent = part.Parent
	if parent ~= nil and parent:GetAttribute(MESH.ItemAttribute) ~= nil then
		return part:GetAttribute(MESH.VesselAttribute) == true
	end
	return part:GetAttribute(keepAttribute) == nil
end

function FoodMeshModels.meshedIn(held: Instance): Model?
	for _, c in held:GetChildren() do
		if c:IsA(CLASS.Model) and c:GetAttribute(MESH.ItemAttribute) ~= nil then
			return c :: Model
		end
	end
	if held:IsA(CLASS.Model) and held:GetAttribute(MESH.ItemAttribute) ~= nil then
		return held :: Model
	end
	return nil
end

function FoodMeshModels.bitten(model: Model): boolean
	local id = model:GetAttribute(MESH.ItemAttribute)
	local item = if type(id) == "string" then FoodMeshes.Items[id] else nil
	return item ~= nil and FoodMeshRules.driver(item) == FoodMeshRules.PREFIX.Bites
end

function FoodMeshModels.shorten(model: Model, share: number)
	local pivot = model:GetPivot()
	for _, d in model:GetDescendants() do
		if d:IsA(CLASS.Part) and d:GetAttribute(MESH.StagesAttribute) ~= nil then
			local p = d :: BasePart
			local rel = pivot:ToObjectSpace(p.CFrame)
			p.Size = Vector3.new(p.Size.X * share, p.Size.Y, p.Size.Z)
			p.CFrame = pivot * (rel + Vector3.new(rel.Position.X * (share - 1), 0, 0))
		end
	end
end

-- ---------------------------------------------------------------- the chopsticks finishes

-- the house piece's lean in the flair model's frame (ProfileParts.flair turns its pieces so, about its -X end)
local function leanOf(part: string): CFrame
	local base = Kit.Profile.FlairBase[part]
	if base == nil or base.lean == nil then
		return CFrame.new()
	end
	local half = base.size.X / 2
	return CFrame.new(-half, 0, 0) * CFrame.Angles(0, 0, base.lean) * CFrame.new(half, 0, 0)
end

function FoodMeshModels.finish(model: Model, key: string): boolean
	local t = finishes.get(key)
	if t == nil then
		return false
	end
	local f = t.finish
	if f.axis ~= FINISH_AXIS then
		finishes.fault(key, "its axis is " .. f.axis .. ", not " .. FINISH_AXIS)
		return false
	end
	local frame = model:GetPivot() * leanOf(f.part)
	for _, d in model:GetDescendants() do
		if d:IsA(CLASS.Part) then
			d:Destroy()
		end
	end
	for _, m in f.meshes do
		local p = t.uploads[m.name]:Clone()
		p.Size = vector(m.size, f.studs)
		p.CFrame = frame * frameOf(FoodMeshRules.components(m.cf), f.studs)
		decor(p)
		p.Parent = model
	end
	return true
end

return table.freeze(FoodMeshModels)
