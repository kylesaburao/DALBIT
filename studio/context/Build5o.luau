--!strict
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
--   Build5o.context(folder)   Context.build: the skyline, Dalbit's own tower and the air taxis; then
--                             SkyGateParkSound.build: SKY GATE's park's sound (nothing, warned, without the park page)
--   Build5o.district(folder)  District.build: the ground district (with Shophouse, Shops, Traffic, DistrictSound)
--   Build5o.seoul(folder)     SeoulBuild.build: the Seoul 2100 development's root model (Workspace.DalbitSeoul once
--                             swapped), holding only what SeoulPlan's sections hold: a section whose plan table is
--                             empty, or whose module is absent, is left empty with a warning (SeoulBuild's header)
--   Build5o.skymask(folder)   SkyMask.build: ReplicatedStorage.DalbitSkyMask, the sky mask and the wet glass read from
--                             the live Workspace, left in folder; returns its stats line (SkyMask.statsLine). It reads
--                             the world as it stands, so a turn builds and swaps it after every other swap; it reads
--                             its job's stopped() at every slice
-- Build5o.Kinds names the kinds (context, district, seoul, skymask): each is the name of its build function.
-- Build5o.spawn(kind, folder) runs one of them in its own thread so each Studio call stays short, and returns at once.
-- The job lives in _G.Build5oJobs (it persists between execute_luau calls) with its kind's next generation number;
-- a running job of the same kind is cancelled first, so a retry after an MCP timeout leaves one build running for a
-- build that reads stopped(); one that doesn't (context, district, seoul today) runs on to its end beside the new one.
-- A superseded context or district build still holds a full, valid build; the writer swaps only the newest done job's
-- folder.
-- Each build function gets the job's Context as its second argument: stopped(), true once the job is cancelled or a
-- newer spawn of its kind supersedes it, and progress(text), which sets the job's progress line in its record in
-- _G.Build5oJobs. Nothing is written on the job's folder, which for context, district and seoul becomes the live root
-- at the swap. A build that reads stopped() at its yields stops at the next one, its pcall catching the error;
-- one that doesn't runs to its end. Either way the job then reads cancelled, and everything it made stays in its own
-- unparented folder, so a cancel leaves nothing half-swapped.
-- Build5o.status(kind) reports the job: running (seconds, generation, "cancelling" once asked, then the progress line,
-- or the parts built so far for a build that writes none), or done, failed or cancelled (seconds, generation, result).
-- Build5o.cancel(kind) asks the running job of kind to stop and returns its status.
-- Build5o.swap(kind, built) moves the live model to ServerStorage as a backup and parents the new one where it is
-- expected (Kit.WorldRoots.District for the district; for seoul, Workspace; for skymask, ReplicatedStorage). Every
-- kind but skymask (a few ModuleScripts, one write) moves through SwapMover, its limit its own plan's chunk plus
-- Kit.SeoulSwap.overCap (limitOf below): no single write and no stretch between yields carries more, across every tree
-- of the swap. As its last step every kind but skymask (no Workspace root) writes a new swap stamp
-- (DalbitBuild.SwapStamp) on the new root; the seoul kind's is SeoulBuild.swap's.
-- Build5o.settings() sets Workspace.FallenPartsDestroyHeight from ContextPlan.FALL_Z.
-- Nothing here runs long without a yield (the user's rule): the constructors yield after every chunk (Kit.chunk's
-- flush), the swap whenever a stretch would pass its limit (SwapMover), the counts after every chunk's worth of parts.
-- Mirror of studio/context/Build5o.luau in the project folder (ServerStorage.DalbitContext.Build5o).
local ServerStorage = game:GetService("ServerStorage")
local DalbitBuild = require(script.Parent.BuildRoot)
local SwapMover = require("./SwapMover")
-- this DalbitContext (the constructors) and the folder holding it, held while the module lives (a module required from
-- an unparented clone can lose script.Parent once nothing holds the clone; TOOLING, phase 5a)
local Modules = script.Parent
local Tree = Modules.Parent

local Build5o = {}

-- The live roots. The context's folder is named as its kit folder (README section 20); the district's name is
-- Kit.WorldRoots.District, whichever arrival Kit.Arrival holds (the street lobby's path lies under Dalbit's own root
-- or the district's, so it names neither reliably).
local CONTEXT = "DalbitContext"
-- the backups' names: <root>_Pre<phase>, as the house's (Building_Pre5c2)
local BACKUP = "_Pre5o"

-- The kinds spawn, status and swap take; each is the name of its build function below.
local KINDS = table.freeze({
	context = "context",
	district = "district",
	seoul = "seoul",
	skymask = "skymask",
})
Build5o.Kinds = KINDS

-- a spawned job's states (Build5o.status prints them)
local JOB = table.freeze({
	running = "running",
	done = "done",
	failed = "failed",
	cancelled = "cancelled",
})

-- what a build function gets from its job (header)
export type Context = {
	generation: number,
	stopped: () -> boolean,
	progress: (text: string) -> (),
}
-- a job in _G.Build5oJobs
type Job = {
	state: string,
	folder: Instance,
	t0: number,
	generation: number,
	cancel: boolean,
	progress: string?, -- the progress line its build last set (Context.progress)
	result: string?,
	seconds: number?,
}

-- the Kit the constructors require, in the DalbitBuild beside this DalbitContext (BuildRoot's first choice)
local function kit()
	return require(script.Parent.Parent.DalbitBuild.Kit)
end

-- The district's root.
local function districtName(): string
	return kit().WorldRoots.District
end

-- Calls fn on every descendant of root, yielding (task.wait) after each SkyGardenPlan.CHUNK of them, so no Studio call
-- runs long without a yield (the user's rule).
local function walk(root: Instance, fn: (Instance) -> ())
	local cap = require("./SkyGardenPlan").CHUNK
	for i, d in root:GetDescendants() do
		fn(d)
		if i % cap == 0 then
			task.wait()
		end
	end
end

-- Counts under root, one line: parts, lights, structural (marked by Kit.structural), locked, unanchored, seats,
-- models, scripts (client motion and sound scripts cloned in) and audio players.
function Build5o.counts(root: Instance): string
	local mark = kit().STRUCTURAL
	local n = {
		parts = 0,
		lights = 0,
		structural = 0,
		locked = 0,
		unanchored = 0,
		seats = 0,
		models = 0,
		scripts = 0,
		audio = 0,
	}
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
	return string.format(
		"%s parts %d lights %d structural %d locked %d unanchored %d seats %d models %d scripts %d "
			.. "audio players %d",
		root:GetFullName(),
		n.parts,
		n.lights,
		n.structural,
		n.locked,
		n.unanchored,
		n.seats,
		n.models,
		n.scripts,
		n.audio
	)
end

-- A new Folder holding clones of ServerStorage.DalbitBuild and ServerStorage.DalbitContext, unparented: a fresh tree
-- to require Build5o from (header). The caller holds it in _G.
function Build5o.fresh(): Folder
	local tree = Instance.new("Folder")
	tree.Name = "Build5oTree"
	ServerStorage.DalbitBuild:Clone().Parent = tree
	ServerStorage.DalbitContext:Clone().Parent = tree
	return tree
end

-- The DalbitBuild the constructors build with: "fresh clone <path>" when it is the clone beside this DalbitContext
-- outside the DataModel, else "live <path>" (cached for the Edit session: require Build5o from a fresh tree, header).
function Build5o.kit(): string
	local fresh = DalbitBuild.Parent == Tree and not DalbitBuild:IsDescendantOf(game)
	return (fresh and "fresh clone " or "live ") .. DalbitBuild:GetFullName()
end

-- ---------------------------------------------------------------- builds (unparented)
function Build5o.context(folder: Instance): string
	require(Modules.Context).build(folder)
	require(Modules.SkyGateParkSound).build(folder)
	return Build5o.counts(folder)
end

function Build5o.district(folder: Instance): string
	require(Modules.District).build(folder)
	return Build5o.counts(folder)
end

-- The Seoul development's root model SeoulBuild.build makes inside folder.
function Build5o.seoul(folder: Instance): string
	return Build5o.counts(require(Modules.SeoulBuild).build(folder))
end

-- The sky mask SkyMask.build makes from the live Workspace, left in folder (run it after every other swap); it reads
-- the job's Context, so a cancel stops it at its next slice.
function Build5o.skymask(folder: Instance, context: Context?): string
	local SkyMask = require(Modules.SkyMask)
	local _, stats = SkyMask.build(folder, context)
	return SkyMask.statsLine(stats)
end

-- The build function of each kind.
local BUILDS: { [string]: (Instance, Context?) -> string } = table.freeze({
	[KINDS.context] = Build5o.context,
	[KINDS.district] = Build5o.district,
	[KINDS.seoul] = Build5o.seoul,
	[KINDS.skymask] = Build5o.skymask,
})

-- the jobs, by kind (header)
local function jobs(): { [string]: Job }
	if _G.Build5oJobs == nil then
		_G.Build5oJobs = {}
	end
	return _G.Build5oJobs
end

-- One build in its own thread: Build5o.spawn("district", folder), then Build5o.status("district") until it reads done.
function Build5o.spawn(kind: string, folder: Instance): string
	local build = BUILDS[kind]
	assert(build ~= nil, "Build5o.spawn: no build " .. tostring(kind))
	local all = jobs()
	local prev = all[kind]
	if prev ~= nil and prev.state == JOB.running then
		prev.cancel = true
	end
	local job: Job = {
		state = JOB.running,
		folder = folder,
		t0 = os.clock(),
		generation = (if prev ~= nil and prev.generation ~= nil then prev.generation else 0) + 1,
		cancel = false,
	}
	all[kind] = job
	local context: Context = table.freeze({
		generation = job.generation,
		stopped = function(): boolean
			local newest = jobs()[kind]
			return job.cancel or newest == nil or newest.generation ~= job.generation
		end,
		progress = function(text: string)
			job.progress = text
		end,
	})
	task.spawn(function()
		local ok, res = pcall(build, folder, context)
		job.state = if context.stopped() then JOB.cancelled elseif ok then JOB.done else JOB.failed
		job.result = tostring(res)
		job.seconds = os.clock() - job.t0
	end)
	return Build5o.status(kind)
end

function Build5o.cancel(kind: string): string
	local job = jobs()[kind]
	if job ~= nil and job.state == JOB.running then
		job.cancel = true
	end
	return Build5o.status(kind)
end

function Build5o.status(kind: string): string
	local job = (_G.Build5oJobs or {})[kind]
	if job == nil then
		return kind .. ": no job"
	end
	local generation = job.generation or 0
	if job.state == JOB.running then
		local progress = job.progress
		local text: string
		if progress ~= nil then
			text = progress
		else
			local parts = 0
			walk(job.folder, function(d)
				if d:IsA("BasePart") then
					parts += 1
				end
			end)
			text = string.format("%d parts so far", parts)
		end
		return string.format(
			"%s: running %.0f s, generation %d%s: %s",
			kind,
			os.clock() - job.t0,
			generation,
			if job.cancel then ", cancelling" else "",
			text
		)
	end
	return string.format(
		"%s: %s in %.0f s, generation %d: %s",
		kind,
		job.state,
		job.seconds or 0,
		generation,
		tostring(job.result)
	)
end

-- ---------------------------------------------------------------- swap into the place
-- The limit of a kind's swap: the district's plan's chunk (DistrictPlan's GROUND.D.chunk) plus Kit.SeoulSwap.overCap.
-- The context's plan has no chunk value, so it takes SkyGardenPlan.CHUNK.
local function limitOf(kind: string): number
	local chunk = if kind == KINDS.district
		then require("./DistrictPlan").GROUND.D.chunk
		else require("./SkyGardenPlan").CHUNK
	return chunk + kit().SeoulSwap.overCap
end

-- What a swap moves when given built: built itself if it carries the name, else its child of that name.
local function builtModel(built: Instance, name: string): Instance
	if built.Name == name then
		return built
	end
	local child = built:FindFirstChild(name)
	assert(child ~= nil, "Build5o.swap: no " .. name .. " model in what was built")
	return child
end

-- The seoul swap: SeoulBuild.swap's own, with built the root model or the folder Build5o.seoul built into.
local function swapSeoul(built: Instance): string
	local root = builtModel(built, require("./SeoulNames").Root)
	assert(root:IsA("Model"), "Build5o.swap: the built " .. root.Name .. " isn't a Model")
	return Build5o.counts(require("./SeoulBuild").swap(root))
end

-- The skymask swap: the live ReplicatedStorage.DalbitSkyMask to ServerStorage as <name>_Pre5o (refusing an existing
-- backup), then built (the mask folder, or the folder Build5o.skymask built into) into ReplicatedStorage. Returns the
-- new mask's rows (SkyMask.rows).
local function swapSkyMask(built: Instance): string
	local SkyMask = require(Modules.SkyMask)
	local mask = builtModel(built, SkyMask.Name)
	assert(not mask:IsDescendantOf(game), "Build5o.swap: the new " .. SkyMask.Name .. " must be outside the DataModel")
	local replicated = game:GetService("ReplicatedStorage")
	local old = replicated:FindFirstChild(SkyMask.Name)
	if old ~= nil then
		local backup = SkyMask.Name .. BACKUP
		assert(
			ServerStorage:FindFirstChild(backup) == nil,
			"Build5o.swap: ServerStorage." .. backup .. " exists already: delete it or keep the live " .. SkyMask.Name
		)
		old.Name = backup
		old.Parent = ServerStorage
	end
	mask.Parent = replicated
	return SkyMask.rows(mask)
end

-- Where a kind's root goes: its parent and its name.
local function placeOf(kind: string): (Instance, string)
	if kind == KINDS.context then
		return workspace, CONTEXT
	elseif kind == KINDS.district then
		return workspace, districtName()
	end
	error("Build5o.swap: no swap " .. tostring(kind))
end

-- Moves the live root to ServerStorage as a backup (refusing an existing one) and parents built in its place.
--   "context":  built (Context.build's folder) becomes Workspace.DalbitContext; everything in the old context, a model
--               another build left in it included, goes to the backup
--   "district": built (District.build's folder) becomes Workspace.<district root>
--   these two back up as <name>_Pre5o
--   "seoul":    built (the root model, or the folder Build5o.seoul built into) becomes Workspace.DalbitSeoul through
--               SeoulBuild.swap, which backs the live one up as ServerStorage.DalbitSeoul<SeoulNames.BackupSuffix>
--               and refuses a Workspace holding more than one root
--   "skymask":  built (the mask folder, or the folder Build5o.skymask built into) becomes
--               ReplicatedStorage.DalbitSkyMask, the live one backed up as ServerStorage.DalbitSkyMask_Pre5o; returns
--               the mask's rows (SkyMask.rows) in place of counts, and writes no swap stamp
-- Every other kind's new root takes a new swap stamp (SwapStamp.write) as the last step. Returns the new root's counts.
function Build5o.swap(kind: string, built: Instance): string
	if kind == KINDS.seoul then
		return swapSeoul(built)
	elseif kind == KINDS.skymask then
		return swapSkyMask(built)
	end
	local parent, name = placeOf(kind)
	assert(
		not built:IsDescendantOf(game),
		"Build5o.swap: the new " .. name .. " must be outside the DataModel (built by Build5o)"
	)
	local limit = limitOf(kind)
	local builtMove = SwapMover.plan(built, limit)
	local pace = SwapMover.pacer(limit)
	local old = parent:FindFirstChild(name)
	if old ~= nil then
		local backup = name .. BACKUP
		assert(
			ServerStorage:FindFirstChild(backup) == nil,
			"Build5o.swap: ServerStorage." .. backup .. " exists already: delete it or keep the live " .. name
		)
		local oldMove = SwapMover.plan(old, limit)
		old.Name = backup
		SwapMover.run(oldMove, ServerStorage, pace)
	end
	built.Name = name
	SwapMover.run(builtMove, parent, pace)
	require(script.Parent.Parent.DalbitBuild.SwapStamp).write(built)
	return Build5o.counts(built)
end

-- ---------------------------------------------------------------- place settings
-- Workspace.FallenPartsDestroyHeight at ContextPlan.FALL_Z (context_plan.py: under the district's lowest floor), read
-- back. execute_luau may not write every Workspace property: on a refusal it says so, for the user to set it in the
-- Properties window.
function Build5o.settings(): string
	local CP = require(Modules.ContextPlan)
	local y = kit().world(0, 0, CP.FALL_Z).Y
	local ok, err = pcall(function()
		workspace.FallenPartsDestroyHeight = y
	end)
	if not ok then
		return string.format(
			"FallenPartsDestroyHeight not written (%s): set it to %s in Workspace's Properties",
			err,
			tostring(y)
		)
	end
	return string.format(
		"FallenPartsDestroyHeight %s (ContextPlan.FALL_Z %s)",
		tostring(workspace.FallenPartsDestroyHeight),
		tostring(CP.FALL_Z)
	)
end

return Build5o
