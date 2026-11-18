--!strict
-- The PlayKit's walkability sweep (brief 70 item 2): the pathfinding gate of docs/ops/gates.md "Walkability gate in
-- Play mode" as a detached, chunked run. A sweep takes about 40 minutes, so start() returns at once and a worker
-- thread does the walking, yielding between targets; read() reports progress. Every execute_luau call requires a fresh
-- copy of the kit, so the run's state lives in the place: a Folder, PlayKitWalkRules.NAMES.Walk, in the run folder
-- (PlayKitRun), holding the status, the phase, the stop flag and one StringValue per finished row, so a stopped or
-- failed sweep resumes after its last row and close() ends it (the folder goes, and the worker stops at its next row).
-- Server only, in Play. In the Server data model:
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitWalk).start()
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitWalk).read()
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitWalk).stop()
--
--   PlayKitWalk.start(opts?) -> string   opens the run if none is (PlayKitRun.ensure), then starts the sweep detached and
--                                  returns { status = "started" } at once. The worker first holds every swing door
--                                  (each script named BuildNames.Templates.DoorSwing under the live Building: the ECLIPSE
--                                  flush door, both UMBRA bookcases, the restroom doors) through the attribute
--                                  BuildNames.Doors.Attr.HoldOpen, each recorded for undo just before, and waits
--                                  PlayKitWalkProbe's holdWait (the swing and Kit.Npc.DoorSettle); then it walks the
--                                  targets and the negative controls. With a sweep running it starts nothing and returns
--                                  { status = "running" }. opts.resume = true continues a stopped or errored sweep after
--                                  its last row (reply { status = "started", resumed = true }; a done sweep reads
--                                  { status = "done" }); otherwise a new sweep replaces the stored one
--   PlayKitWalk.read(opts?) -> string    JSON { status (running, done, stopped, error, or none with no sweep), phase,
--                                  targets, done, ok, narrow, leg, FAIL (the target rows' counts), controls,
--                                  controlsDone, controlsHeld, controlsFailed, held (swing doors held), holdsLost (held
--                                  doors whose hold the runtime has since released: a reading under Life with NPC walks
--                                  running may then be short), error, rows (the target rows that are not ok, FAIL first,
--                                  paged), rowsTotal, next (the offset of the next page), controlRows (every control's
--                                  row) }. opts: offset, limit (the page; DEFAULT_LIMIT, at most MAX_LIMIT), all (list the
--                                  ok rows too), maxChars. { open = false } with no run. A row: level|name|width|class
--                                  (ok, narrow, leg or FAIL)|the flat distance from the goal of the plan's end, of the
--                                  leg's start or the path status|the first point's x,y|the radius probed; a control's:
--                                  level|name|open <class>|narrowed <class>|ok or FAIL|the radius probed
--   PlayKitWalk.stop(opts?) -> string    asks a running sweep to stop at its next row: JSON { status, stopping }; the
--                                  sweep reads "stopped" once it has. The holds and everything else the sweep changed are
--                                  undone by PlayKit.close()
--   PlayKitWalk.NAMES                    PlayKitWalkRules.NAMES
-- The bar of a sweep is docs/ops/gates.md's: 0 FAIL beyond its baseline, both controls held. A failed control is a FAIL
-- row of its own and counts under controlsFailed.
-- Test: the rules are tests/playkit_walk_rules.luau's; this glue is proved by a Play run. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitWalk. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitWalk.luau.

local PlayKitGuard = require("./PlayKitGuard")
local PlayKitJson = require("./PlayKitJson")
local PlayKitNames = require("./PlayKitNames")
local PlayKitRun = require("./PlayKitRun")
local PlayKitUndo = require("./PlayKitUndo")
local PlayKitWalkProbe = require("./PlayKitWalkProbe")
local PlayKitWalkRules = require("./PlayKitWalkRules")

local BuildNames = require(game.ServerStorage.DalbitBuild.BuildNames)
local PlaceNames = require(game.ServerStorage.DalbitBuild.PlaceNames)

export type StartOptions = { resume: boolean?, maxChars: number? }
export type ReadOptions = { offset: number?, limit: number?, all: boolean?, maxChars: number? }
export type Options = { maxChars: number? }

local NAMES = PlayKitWalkRules.NAMES
local Attr = NAMES.Attr
local Status = NAMES.Status
local Phase = NAMES.Phase
type Row = PlayKitWalkRules.Row

local PlayKitWalk = {}
PlayKitWalk.NAMES = NAMES

local function reply(out: { [string]: any }, opts: Options?): string
	return PlayKitJson.encode(out, { maxChars = if opts ~= nil then opts.maxChars else nil })
end

local function childFolder(parent: Instance, name: string): Folder?
	local child = parent:FindFirstChild(name)
	if child ~= nil and child:IsA("Folder") then
		return child
	end
	return nil
end

local function ensureFolder(parent: Instance, name: string): Folder
	local found = childFolder(parent, name)
	if found ~= nil then
		return found
	end
	local made = Instance.new("Folder")
	made.Name = name
	made.Parent = parent
	return made
end

local function walkOf(run: Folder): Folder?
	return childFolder(run, NAMES.Walk)
end

local function statusOf(walk: Folder): PlayKitWalkRules.Status?
	return PlayKitWalkRules.statusOf(walk:GetAttribute(Attr.Status))
end

local function numberOf(walk: Folder, name: string): number
	local value = walk:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

-- the stored rows
local function rowsOf(walk: Folder): { Row }
	local out: { Row } = {}
	local rows = childFolder(walk, NAMES.Rows)
	if rows == nil then
		return out
	end
	for _, child in rows:GetChildren() do
		if child:IsA("StringValue") then
			local row = PlayKitWalkRules.rowOf(
				child.Name,
				child.Value,
				child:GetAttribute(Attr.Class),
				child:GetAttribute(Attr.Kind)
			)
			if row ~= nil then
				table.insert(out, row)
			end
		end
	end
	return out
end

local function addRow(walk: Folder, row: Row)
	local value = Instance.new("StringValue")
	value.Name = PlayKitWalkRules.rowName(row.seq)
	value.Value = row.line
	value:SetAttribute(Attr.Class, row.class)
	value:SetAttribute(Attr.Kind, row.kind)
	value.Parent = ensureFolder(walk, NAMES.Rows)
end

-- the swing doors of the live Building: the parents of its DoorSwing scripts
local function swingDoors(): { Instance }
	local doors: { Instance } = {}
	local root = workspace:FindFirstChild(PlaceNames.Root)
	local building = if root ~= nil then root:FindFirstChild(PlaceNames.Building) else nil
	if building == nil then
		return doors
	end
	for _, d in building:GetDescendants() do
		if d:IsA(NAMES.ScriptClass) and d.Name == BuildNames.Templates.DoorSwing and d.Parent ~= nil then
			table.insert(doors, d.Parent)
		end
	end
	return doors
end

-- holds every swing door open (each recorded for undo just before) and lists them in the walk folder
local function holdDoors(walk: Folder)
	local held = ensureFolder(walk, NAMES.Doors)
	local hold = BuildNames.Doors.Attr.HoldOpen
	for _, door in held:GetChildren() do
		door:Destroy()
	end
	for i, door in swingDoors() do
		PlayKitUndo.record(PlayKitNames.UndoKind.Attribute, { target = door, field = hold })
		door:SetAttribute(hold, true)
		local ref = Instance.new("ObjectValue")
		ref.Name = tostring(i)
		ref.Value = door
		ref.Parent = held
	end
end

-- how many held doors no longer carry their hold
local function holdsLost(walk: Folder): (number, number)
	local held = childFolder(walk, NAMES.Doors)
	local total, lost = 0, 0
	if held == nil then
		return total, lost
	end
	local hold = BuildNames.Doors.Attr.HoldOpen
	for _, ref in held:GetChildren() do
		if ref:IsA("ObjectValue") then
			total += 1
			local door = ref.Value
			if door == nil or door:GetAttribute(hold) ~= true then
				lost += 1
			end
		end
	end
	return total, lost
end

-- whether the sweep goes on: its folder is still in the place (close() removes it) and no stop is asked
local function live(walk: Folder): boolean
	return walk.Parent ~= nil and walk:GetAttribute(Attr.Stop) ~= true
end

local function setPhase(walk: Folder, phase: PlayKitWalkRules.Phase)
	walk:SetAttribute(Attr.Phase, phase)
end

local function recordProbe(folder: Folder)
	PlayKitUndo.record(PlayKitNames.UndoKind.Destroy, { target = folder })
end

-- the targets from index `from`; false when the sweep was stopped or ended before the last
local function walkTargets(walk: Folder, probe: PlayKitWalkProbe.Probe, from: number): boolean
	setPhase(walk, Phase.Targets)
	for i = from, probe.targets do
		if not live(walk) then
			return false
		end
		local result = probe.target(i)
		addRow(walk, { seq = i, kind = NAMES.RowKind.Target, class = result.class, line = result.line })
		if i % NAMES.YIELD_EVERY == 0 then
			task.wait()
		end
	end
	return true
end

local function walkControls(walk: Folder, probe: PlayKitWalkProbe.Probe, from: number): boolean
	setPhase(walk, Phase.Controls)
	for j = from, probe.controls do
		if not live(walk) then
			return false
		end
		local result = probe.control(j, recordProbe)
		local class: PlayKitWalkRules.Class = if result.held then NAMES.Class.Pass else NAMES.Class.Fail
		addRow(walk, { seq = probe.targets + j, kind = NAMES.RowKind.Control, class = class, line = result.line })
	end
	return true
end

local function count(rows: { Row }, kind: PlayKitWalkRules.RowKind): number
	local n = 0
	for _, row in rows do
		if row.kind == kind then
			n += 1
		end
	end
	return n
end

-- the sweep itself, in the worker thread
local function work(walk: Folder)
	setPhase(walk, Phase.Setup)
	local probe = PlayKitWalkProbe.new()
	walk:SetAttribute(Attr.Total, probe.targets)
	walk:SetAttribute(Attr.ControlTotal, probe.controls)
	setPhase(walk, Phase.Holding)
	holdDoors(walk)
	task.wait(probe.holdWait)
	local rows = rowsOf(walk)
	local at = PlayKitWalkRules.resume(
		count(rows, NAMES.RowKind.Target),
		count(rows, NAMES.RowKind.Control),
		probe.targets,
		probe.controls
	)
	local finished = true
	if at.phase == Phase.Targets then
		finished = walkTargets(walk, probe, at.index) and walkControls(walk, probe, 1)
	elseif at.phase == Phase.Controls then
		finished = walkControls(walk, probe, at.index)
	end
	if walk.Parent == nil then
		return
	end
	if finished then
		setPhase(walk, Phase.Done)
	end
	walk:SetAttribute(Attr.Status, if finished then Status.Done else Status.Stopped)
end

-- the worker: an error ends the sweep as "error" with its message, so a read never shows a dead run as running
local function worker(walk: Folder)
	local failure = ""
	local ok = xpcall(work, function(message: any)
		failure = debug.traceback(tostring(message), 2)
	end, walk)
	if not ok and walk.Parent ~= nil then
		walk:SetAttribute(Attr.Error, failure)
		walk:SetAttribute(Attr.Status, Status.Error)
	end
end

-- the walk folder a start works in: the stored one cleared for a resume, else a new one in place of it
local function begin(run: Folder, existing: Folder?, resuming: boolean): Folder
	if existing ~= nil and resuming then
		existing:SetAttribute(Attr.Stop, nil)
		existing:SetAttribute(Attr.Error, nil)
		return existing
	end
	if existing ~= nil then
		existing:Destroy()
	end
	return ensureFolder(run, NAMES.Walk)
end

function PlayKitWalk.start(opts: StartOptions?): string
	PlayKitGuard.assertPlay()
	local run = PlayKitRun.ensure()
	local resume = opts ~= nil and opts.resume == true
	local existing = walkOf(run)
	local action = PlayKitWalkRules.startAction(if existing ~= nil then statusOf(existing) else nil, resume)
	if action == NAMES.Start.Running then
		return reply({ status = Status.Running }, opts)
	elseif action == NAMES.Start.Finished then
		return reply({ status = Status.Done }, opts)
	end
	local resuming = action == NAMES.Start.Resume
	local walk = begin(run, existing, resuming)
	walk:SetAttribute(Attr.Status, Status.Running)
	task.defer(worker, walk)
	return reply({ status = NAMES.Reply.Started, resumed = resuming }, opts)
end

function PlayKitWalk.read(opts: ReadOptions?): string
	PlayKitGuard.assertPlay()
	local run = PlayKitRun.get()
	if run == nil then
		return reply({ open = false }, opts)
	end
	local walk = walkOf(run)
	if walk == nil then
		return reply({ status = NAMES.Reply.None }, opts)
	end
	local rows = rowsOf(walk)
	local tally = PlayKitWalkRules.tally(rows)
	local page = PlayKitWalkRules.page(
		PlayKitWalkRules.listing(rows, opts ~= nil and opts.all == true),
		if opts ~= nil then opts.offset else nil,
		if opts ~= nil then opts.limit else nil
	)
	local lines: { string } = {}
	for _, row in page.items do
		table.insert(lines, row.line)
	end
	local controlLines: { string } = {}
	for _, row in PlayKitWalkRules.controls(rows) do
		table.insert(controlLines, row.line)
	end
	local held, lost = holdsLost(walk)
	local out: { [string]: any } = {
		status = walk:GetAttribute(Attr.Status),
		phase = walk:GetAttribute(Attr.Phase),
		error = walk:GetAttribute(Attr.Error),
		targets = numberOf(walk, Attr.Total),
		done = count(rows, NAMES.RowKind.Target),
		controls = numberOf(walk, Attr.ControlTotal),
		controlsDone = count(rows, NAMES.RowKind.Control),
		controlsHeld = tally.controlsHeld,
		controlsFailed = tally.controlsFailed,
		held = held,
		holdsLost = lost,
		rowsTotal = page.total,
		next = page.next,
		rows = lines,
		controlRows = controlLines,
	}
	for class, n in tally.byClass do
		out[class] = n
	end
	return reply(out, opts)
end

function PlayKitWalk.stop(opts: Options?): string
	PlayKitGuard.assertPlay()
	local run = PlayKitRun.get()
	local walk = if run ~= nil then walkOf(run) else nil
	if walk == nil then
		return reply({ status = NAMES.Reply.None }, opts)
	end
	local stopping = statusOf(walk) == Status.Running
	if stopping then
		walk:SetAttribute(Attr.Stop, true)
	end
	return reply({ status = walk:GetAttribute(Attr.Status), stopping = stopping }, opts)
end

return table.freeze(PlayKitWalk)
