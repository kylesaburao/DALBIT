-- Phase 5o's place build (docs/detail-notes/5o/place-runbook.md): the builder runs it in Edit through execute_luau;
-- nothing requires it at server start. require caches a module per instance for the whole Edit session, so the build
-- runs from a fresh tree: a Folder holding clones of ServerStorage.DalbitBuild and ServerStorage.DalbitContext,
-- unparented, held in _G (it persists between execute_luau calls), with Build5o required from the clone:
--   local tmp = Instance.new("Folder")
--   game.ServerStorage.DalbitBuild:Clone().Parent = tmp
--   game.ServerStorage.DalbitContext:Clone().Parent = tmp
--   _G.B5tree = tmp
--   _G.B5 = require(tmp.DalbitContext.Build5o)
-- (Build5o.fresh() makes the same Folder, for the next tree in a session that already holds a fresh Build5o.)
-- The constructors are Build5o's siblings and build with the DalbitBuild beside them (BuildRoot), so every module of
-- the build is the one Rojo last synced. Build5o.kit() names the DalbitBuild they resolved. Each build function builds
-- unparented into the folder it is given and returns the folder's counts:
--   Build5o.context(folder)   Context.build: the skyline, Dalbit's own tower and the air taxis
--   Build5o.district(folder)  District.build: the ground district (with Shophouse, Shops, Traffic, DistrictSound)
--   Build5o.garden(folder)    SkyGarden.build: the Sky Garden model (with SkyGardenSound)
--   Build5o.seoul(folder)     SeoulBuild.build: the Seoul 2100 development's root model (Workspace.DalbitSeoul once
--                             swapped), holding only what SeoulPlan's sections hold: a section whose plan table is
--                             empty, or whose module is absent, is left empty with a warning (SeoulBuild's header)
-- Build5o.Kinds names the kinds (context, district, garden, seoul): each is the name of its build function.
-- Build5o.spawn(kind, folder) runs one of them in its own thread so each Studio call stays short, and
-- Build5o.status(kind) reports it (the job lives in _G.Build5oJobs, which persists between execute_luau calls).
-- Build5o.swap(kind, built) moves the live model to ServerStorage as a backup and parents the new one where it is
-- expected (Kit.Lifts.Floors' lobby paths; for seoul, Workspace), a chunk per write with a task.wait() after each.
-- Build5o.settings() sets Workspace.FallenPartsDestroyHeight from ContextPlan.FALL_Z.
-- Nothing here runs long without a yield (the user's rule): the constructors yield after every chunk (Kit.chunk's
-- flush), the swap after every write, the counts after every chunk's worth of parts.
-- Mirror of studio/context/Build5o.luau in the project folder (ServerStorage.DalbitContext.Build5o).
local ServerStorage = game:GetService("ServerStorage")
local DalbitBuild = require(script.Parent.BuildRoot)
-- this DalbitContext (the constructors) and the folder holding it, held while the module lives (a module required from
-- an unparented clone can lose script.Parent once nothing holds the clone; TOOLING, phase 5a)
local Modules = script.Parent
local Tree = Modules.Parent

local Build5o = {}

-- The live roots. The context's folder is named as its kit folder (README section 20); the district's and the Sky
-- Garden's names are read from the lift lobby paths (Kit.Lifts.Floors), where the lifts look for the G and 181 lobbies.
local CONTEXT = "DalbitContext"
-- the backups' names: <root>_Pre<phase>, as the house's (Building_Pre5c2)
local BACKUP = "_Pre5o"

-- The kinds spawn, status and swap take; each is the name of its build function below.
local KINDS = table.freeze({
	context = "context",
	district = "district",
	garden = "garden",
	seoul = "seoul",
})
Build5o.Kinds = KINDS

-- a spawned job's states (Build5o.status prints them)
local JOB = table.freeze({
	running = "running",
	done = "done",
	failed = "failed",
})

-- the Kit the constructors require
local function kit()
	return require(DalbitBuild.Kit)
end

-- The district's root (the street lobby's path starts at it) and the Sky Garden's model (the one lobby path under the
-- context's root names it next).
local function rootNames()
	local L = kit().Lifts
	local street = string.split(L.Floors[L.STREET].lobby, ".")
	local garden
	for _, f in L.Floors do
		local p = string.split(f.lobby or "", ".")
		if p[1] == CONTEXT then
			assert(not garden or garden == p[2], "Build5o: two models under " .. CONTEXT .. " hold lift lobbies")
			garden = p[2]
		end
	end
	assert(garden, "Build5o: no lift lobby path runs under " .. CONTEXT)
	return street[1], garden
end

-- The parts one write may carry: the largest chunk a 5o constructor builds (SkyGardenPlan.CHUNK, the brief's about
-- 1,000), so every constructor's chunk moves whole.
local function chunkSize()
	return require(Modules.SkyGardenPlan).CHUNK
end

-- Calls fn on every descendant of root, yielding (task.wait) after each chunk's worth of them, so no Studio call runs
-- long without a yield (the user's rule).
local function walk(root, fn)
	local cap = chunkSize()
	for i, d in root:GetDescendants() do
		fn(d)
		if i % cap == 0 then
			task.wait()
		end
	end
end

-- Counts under root, one line: parts, lights, structural (marked by Kit.structural), locked, unanchored, seats,
-- models, scripts (client motion and sound scripts cloned in) and audio players.
function Build5o.counts(root)
	local mark = kit().STRUCTURAL
	local n = { parts = 0, lights = 0, structural = 0, locked = 0, unanchored = 0, seats = 0, models = 0, scripts = 0,
		audio = 0 }
	walk(root, function(d)
		if d:IsA("BasePart") then
			n.parts += 1
			if d:GetAttribute(mark) == true then
				n.structural += 1
			end
			if d.Locked then
				n.locked += 1
			end
			if not d.Anchored then
				n.unanchored += 1
			end
			if d:IsA("Seat") then
				n.seats += 1
			end
		elseif d:IsA("Light") then
			n.lights += 1
		elseif d:IsA("Model") then
			n.models += 1
		elseif d:IsA("BaseScript") then
			n.scripts += 1
		elseif d:IsA("AudioPlayer") then
			n.audio += 1
		end
	end)
	return string.format("%s parts %d lights %d structural %d locked %d unanchored %d seats %d models %d scripts %d "
		.. "audio players %d", root:GetFullName(), n.parts, n.lights, n.structural, n.locked, n.unanchored, n.seats,
		n.models, n.scripts, n.audio)
end

-- A new Folder holding clones of ServerStorage.DalbitBuild and ServerStorage.DalbitContext, unparented: a fresh tree
-- to require Build5o from (header). The caller holds it in _G.
function Build5o.fresh()
	local tree = Instance.new("Folder")
	tree.Name = "Build5oTree"
	ServerStorage.DalbitBuild:Clone().Parent = tree
	ServerStorage.DalbitContext:Clone().Parent = tree
	return tree
end

-- The DalbitBuild the constructors build with: "fresh clone <path>" when it is the clone beside this DalbitContext
-- outside the DataModel, else "live <path>" (cached for the Edit session: require Build5o from a fresh tree, header).
function Build5o.kit()
	local fresh = DalbitBuild.Parent == Tree and not DalbitBuild:IsDescendantOf(game)
	return (fresh and "fresh clone " or "live ") .. DalbitBuild:GetFullName()
end

-- ---------------------------------------------------------------- builds (unparented)
function Build5o.context(folder)
	require(Modules.Context).build(folder)
	return Build5o.counts(folder)
end

function Build5o.district(folder)
	require(Modules.District).build(folder)
	return Build5o.counts(folder)
end

-- The Sky Garden model SkyGarden.build makes inside folder.
function Build5o.garden(folder)
	return Build5o.counts(require(Modules.SkyGarden).build(folder))
end

-- The Seoul development's root model SeoulBuild.build makes inside folder.
function Build5o.seoul(folder)
	return Build5o.counts(require(Modules.SeoulBuild).build(folder))
end

-- One build in its own thread: Build5o.spawn("district", folder), then Build5o.status("district") until it reads done.
function Build5o.spawn(kind, folder)
	assert(KINDS[kind] ~= nil, "Build5o.spawn: no build " .. tostring(kind))
	_G.Build5oJobs = _G.Build5oJobs or {}
	local job = { state = JOB.running, folder = folder, t0 = os.clock() }
	_G.Build5oJobs[kind] = job
	task.spawn(function()
		local ok, res = pcall(Build5o[kind], folder)
		job.state = if ok then JOB.done else JOB.failed
		job.result = res
		job.seconds = os.clock() - job.t0
	end)
	return Build5o.status(kind)
end

function Build5o.status(kind)
	local job = (_G.Build5oJobs or {})[kind]
	if job == nil then
		return kind .. ": no job"
	end
	if job.state == JOB.running then
		local parts = 0
		walk(job.folder, function(d)
			if d:IsA("BasePart") then
				parts += 1
			end
		end)
		return string.format("%s: running %.0f s, %d parts so far", kind, os.clock() - job.t0, parts)
	end
	return string.format("%s: %s in %.0f s: %s", kind, job.state, job.seconds, tostring(job.result))
end

-- ---------------------------------------------------------------- swap into the place
-- Moves inst into parent (nil: out of the DataModel) a chunk per write, with a task.wait() after each: a container holding more than cap parts and holding containers moves empty, its children
-- following one by one (a live one's children leave first); anything else (a constructor's chunk, a part) moves whole.
local function partsIn(inst, cap)
	local n = 0
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
			if n > cap then
				break
			end
		end
	end
	return n
end

local function holdsContainers(inst)
	for _, c in inst:GetChildren() do
		if c:IsA("Model") or c:IsA("Folder") then
			return true
		end
	end
	return false
end

local function live(inst)
	return inst ~= nil and inst:IsDescendantOf(game)
end

local function move(inst, parent, cap)
	if partsIn(inst, cap) <= cap or not holdsContainers(inst) then
		inst.Parent = parent
		task.wait()
		return
	end
	local kids = inst:GetChildren()
	local primary = inst:IsA("Model") and inst.PrimaryPart or nil
	for _, k in kids do
		move(k, nil, cap)
	end
	inst.Parent = parent
	task.wait()
	for _, k in kids do
		move(k, inst, cap)
	end
	if primary then
		inst.PrimaryPart = primary
	end
end

-- The seoul swap: SeoulBuild.swap's own chunked move, with built the root model or the folder Build5o.seoul built into.
local function swapSeoul(built)
	local root = require(Modules.SeoulNames).Root
	if built.Name ~= root then
		built = built:FindFirstChild(root)
	end
	assert(built ~= nil, "Build5o.swap: no " .. root .. " model in what was built")
	return Build5o.counts(require(Modules.SeoulBuild).swap(built))
end

-- Moves the live root to ServerStorage as a backup (refusing an existing one) and parents built in its place.
--   "context":  built (Context.build's folder) becomes Workspace.DalbitContext; a Sky Garden in the old context moves
--               across to the new one, so a context rebuild keeps the live garden (the backup holds the rest)
--   "district": built (District.build's folder) becomes Workspace.<district root>
--   "garden":   built (the SkyGarden model, or the folder Build5o.garden built into) goes into Workspace.DalbitContext,
--               which must be the new context: swap the context first
--   these three back up as <name>_Pre5o
--   "seoul":    built (the root model, or the folder Build5o.seoul built into) becomes Workspace.DalbitSeoul through
--               SeoulBuild.swap, which backs the live one up as ServerStorage.DalbitSeoul<SeoulNames.BackupSuffix>
--               and refuses a Workspace holding more than one root
-- Returns the new root's counts.
function Build5o.swap(kind, built)
	if kind == KINDS.seoul then
		return swapSeoul(built)
	end
	local districtName, gardenName = rootNames()
	local cap = chunkSize()
	local parent, name
	if kind == KINDS.context then
		parent, name = workspace, CONTEXT
	elseif kind == KINDS.district then
		parent, name = workspace, districtName
	elseif kind == KINDS.garden then
		parent, name = workspace:FindFirstChild(CONTEXT), gardenName
		assert(parent ~= nil, "Build5o.swap: no Workspace." .. CONTEXT .. " for the garden: swap the context first")
		if built.Name ~= gardenName then
			built = built:FindFirstChild(gardenName)
		end
		assert(built ~= nil, "Build5o.swap: no " .. gardenName .. " model in what was built")
	else
		error("Build5o.swap: no swap " .. tostring(kind))
	end
	assert(not live(built), "Build5o.swap: the new " .. name .. " must be outside the DataModel (built by Build5o)")
	local old = parent:FindFirstChild(name)
	local keep = nil
	if old ~= nil then
		local backup = name .. BACKUP
		assert(
			ServerStorage:FindFirstChild(backup) == nil,
			"Build5o.swap: ServerStorage." .. backup .. " exists already: delete it or keep the live " .. name
		)
		if kind == KINDS.context then
			keep = old:FindFirstChild(gardenName)
		end
		if keep ~= nil then
			move(keep, nil, cap)
		end
		old.Name = backup
		move(old, ServerStorage, cap)
	end
	built.Name = name
	move(built, parent, cap)
	if keep ~= nil then
		assert(built:FindFirstChild(gardenName) == nil, "Build5o.swap: the new context already holds a " .. gardenName)
		move(keep, built, cap)
	end
	return Build5o.counts(built)
end

-- ---------------------------------------------------------------- place settings
-- Workspace.FallenPartsDestroyHeight at ContextPlan.FALL_Z (context_plan.py: under the district's lowest floor), read
-- back. execute_luau may not write every Workspace property: on a refusal it says so, for the user to set it in the
-- Properties window.
function Build5o.settings()
	local CP = require(Modules.ContextPlan)
	local y = kit().world(0, 0, CP.FALL_Z).Y
	local ok, err = pcall(function()
		workspace.FallenPartsDestroyHeight = y
	end)
	if not ok then
		return string.format("FallenPartsDestroyHeight not written (%s): set it to %s in Workspace's Properties", err,
			tostring(y))
	end
	return string.format("FallenPartsDestroyHeight %s (ContextPlan.FALL_Z %s)", tostring(workspace.FallenPartsDestroyHeight),
		tostring(CP.FALL_Z))
end

return Build5o
