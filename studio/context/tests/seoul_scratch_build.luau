--!strict
-- The scratch build snippet (brief 60): pasted into execute_luau (datamodel Edit) in a test place, it builds the
-- scratch rows ServerStorage.DalbitContext.<MODULE> holds (written there by studio/context/seoul_scratch.py, which
-- prints this snippet with MODULE and PARENT filled in) under a Model named MODULE, replacing the one there before.
-- Not a test and not a module: Rojo ignores this folder, and nothing requires it.
-- Steps: requires run from fresh clones of DalbitBuild and DalbitContext under one held Folder (Build5o's header:
-- require caches a module per instance for the Edit session, so the clone reads what Rojo last synced); the rows are
-- built by SeoulRows.build into a new unparented Model, with SeoulBuild.deps()'s plan and kit (it yields every
-- plan.Root.chunk writes); the old Model of that name leaves the place, then the new one goes in, both through
-- SwapMover, whose writes and stretches between yields carry at most plan.Root.chunk + Kit.SeoulSwap.overCap parts.
-- PARENT is a dotted path from game; "" is the Seoul root's Towers model (SeoulNames.Root, SeoulNames.Models.Towers),
-- so CityLights switches its screens. It prints the parts, lights and models built: the parts equal the Parts rows
-- the tool printed when the sync is whole.
local MODULE = "ScratchName"
local PARENT = ""

local NAMES = table.freeze({
	Build = "DalbitBuild",
	Context = "DalbitContext",
	SeoulBuild = "SeoulBuild",
	SeoulRows = "SeoulRows",
	SeoulNames = "SeoulNames",
	SwapMover = "SwapMover",
	PathSep = ".",
	Model = "Model",
	Module = "ModuleScript",
	Folder = "Folder",
})

local ServerStorage = game:GetService("ServerStorage")

local function child(parent: Instance, name: string): Instance
	local found = parent:FindFirstChild(name)
	if found == nil then
		error(`seoul_scratch_build: {parent:GetFullName()} has no {name}`)
	end
	return found
end

-- the instance at a dotted path from game
local function resolve(path: string): Instance
	local at: Instance = game
	for _, name in string.split(path, NAMES.PathSep) do
		at = child(at, name)
	end
	return at
end

local tree = Instance.new(NAMES.Folder)
child(ServerStorage, NAMES.Build):Clone().Parent = tree
local context = child(ServerStorage, NAMES.Context):Clone()
context.Parent = tree

local rowsModule = child(context, MODULE)
if not rowsModule:IsA(NAMES.Module) then
	error(`seoul_scratch_build: {MODULE} is a {rowsModule.ClassName}, not a ModuleScript`)
end
local SeoulNames = (require :: any)(child(context, NAMES.SeoulNames))
local SeoulBuild = (require :: any)(child(context, NAMES.SeoulBuild))
local SeoulRows = (require :: any)(child(context, NAMES.SeoulRows))
local SwapMover = (require :: any)(child(context, NAMES.SwapMover))
local tables = (require :: any)(rowsModule)

local parent = if PARENT == ""
	then child(child(workspace, SeoulNames.Root), SeoulNames.Models.Towers)
	else resolve(PARENT)
local deps = SeoulBuild.deps()
local limit = deps.plan.Root.chunk + deps.kit.Kit.SeoulSwap.overCap
local pace = SwapMover.pacer(limit)

local model = Instance.new(NAMES.Model)
model.Name = MODULE
local counts = SeoulRows.build(model, tables, deps.plan, deps.kit)

local old = parent:FindFirstChild(MODULE)
if old ~= nil then
	SwapMover.run(SwapMover.plan(old, limit), nil, pace)
	old:Destroy()
end
SwapMover.run(SwapMover.plan(model, limit), parent, pace)
tree:Destroy()
print(`{MODULE}: {counts.parts} parts, {counts.lights} lights, {counts.models} models under {parent:GetFullName()}`)
