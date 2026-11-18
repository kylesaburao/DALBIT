--!strict
-- The walkability sweep's rules and names (brief 70 item 2, the pathfinding gate as a kit tool): which class a target's
-- walk earns, a row's text, the radius a goal is judged at, the jambs a negative control narrows, how a stored run
-- resumes and how its rows are listed and paged. Pure Luau, no Roblox API, so the offline test drives it; PlayKitWalk
-- (the run) and PlayKitWalkProbe (the navmesh queries) use it. The gate's contract is docs/ops/gates.md "Walkability
-- gate in Play mode".
--   PlayKitWalkRules.NAMES         the tool's names: Walk (the run's Folder under the run folder), Rows, Doors, the
--                                  Attr names (Status, Phase, Stop, Total, ControlTotal, Error, Kind, Class), Status
--                                  (Running, Done, Stopped, Error), Phase (Setup, Holding, Targets, Controls, Done), Reply
--                                  (Started, None), Start (Fresh, Resume, Running, Finished), ScriptClass, ShutError,
--                                  RowKind (Target, Control), Class (Pass, Narrow, Leg, Fail), the probe's folder name
--                                  Probe and the numbers (YIELD_EVERY, DEFAULT_LIMIT, MAX_LIMIT)
--   PlayKitWalkRules.classOf(s) -> Class?, kindOf(s) -> RowKind?, statusOf(s) -> Status?   a stored value as the type, nil
--                                  when it is none
--   PlayKitWalkRules.rowOf(name, line, class, kind) -> Row?   a stored row read back: its name's seq, its text, its
--                                  class and kind attributes; nil when any is none
--   PlayKitWalkRules.startAction(status, resume) -> StartAction   what start does with the stored run's status (nil: no
--                                  run) and opts.resume: Running when one runs (nothing starts), Finished for a done run
--                                  asked to resume, Resume for a stopped or errored one asked to, else Fresh
--   PlayKitWalkRules.better(a, b) -> boolean       whether class a is strictly better than class b (ok, narrow, leg,
--                                  FAIL, best first)
--   PlayKitWalkRules.radiusAt(boxes, radii, x, y, z) -> number   radii.narrow when plate point (x, y, z) lies in any
--                                  narrow venue's box (inclusive), else radii.normal
--   PlayKitWalkRules.targetLine(f) -> string       a target's row: level|name|width|class|shown|x,y|radius
--   PlayKitWalkRules.controlHeld(open, ran, shut) -> boolean   a control held when its goal was reached with the doorways
--                                  open (open ~= FAIL) and failed with them narrowed (the narrowed probe ran and shut is FAIL)
--   PlayKitWalkRules.controlLine(f) -> string      a control's row: level|name|open <class>|narrowed <class or error>|
--                                  ok or FAIL|radius
--   PlayKitWalkRules.jambs(span, gap) -> { { number } }   the two runs of a doorway's span left to block, leaving a gap
--                                  of `gap` at its middle: { span[1], mid - gap / 2 } and { mid + gap / 2, span[2] }
--   PlayKitWalkRules.rowName(seq) -> string        the stored row's name, sorted as its order
--   PlayKitWalkRules.tally(rows) -> Tally          the target rows' count per class, and the control rows held or not
--   PlayKitWalkRules.listing(rows, includeOk) -> { Row }   the target rows that are not ok (all with includeOk), FAIL
--                                  first then narrow then leg (then ok), each class in row order
--   PlayKitWalkRules.controls(rows) -> { Row }     the control rows, in row order
--   PlayKitWalkRules.page(list, offset, limit) -> Page   a slice: items, total, offset and next (the next offset, nil at
--                                  the end); offset defaults to 0 and limit to DEFAULT_LIMIT, capped at MAX_LIMIT
--   PlayKitWalkRules.resume(targetsDone, controlsDone, targetTotal, controlTotal) -> Resume   where a stored run
--                                  goes on: the phase (Targets, Controls or Done) and the next target or control index
-- Test: studio/services/ServerStorage/DalbitPlayKit/tests/playkit_walk_rules.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitWalkRules. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitWalkRules.luau.

export type Class = "ok" | "narrow" | "leg" | "FAIL"
export type RowKind = "target" | "control"
export type Status = "running" | "done" | "stopped" | "error"
export type StartAction = "fresh" | "resume" | "running" | "finished"
export type Phase = "setup" | "holding" | "targets" | "controls" | "done"

-- a point with X, Y and Z: a Vector3, or a plain table in the offline test
export type Point = { X: number, Y: number, Z: number }
export type Box = { lo: Point, hi: Point }
export type Radii = { narrow: number, normal: number }
export type Row = { seq: number, kind: RowKind, class: Class, line: string }
export type Tally = { byClass: { [Class]: number }, controlsHeld: number, controlsFailed: number }
export type Page<T> = { items: { T }, total: number, offset: number, next: number? }
export type Resume = { phase: Phase, index: number }
export type TargetLine = {
	level: string,
	name: string,
	width: number,
	class: Class,
	shown: string,
	x: number,
	y: number,
	radius: number,
}
export type ControlLine = {
	level: string,
	name: string,
	open: Class,
	shut: string,
	held: boolean,
	radius: number,
}

local Class = table.freeze({
	Pass = "ok" :: Class,
	Narrow = "narrow" :: Class,
	Leg = "leg" :: Class,
	Fail = "FAIL" :: Class,
})
-- a row's class, best first
local RANK: { [Class]: number } = { [Class.Pass] = 1, [Class.Narrow] = 2, [Class.Leg] = 3, [Class.Fail] = 4 }
-- a listing's order: the faults first, so a trimmed reply keeps them
local LISTED: { [Class]: number } = { [Class.Fail] = 1, [Class.Narrow] = 2, [Class.Leg] = 3, [Class.Pass] = 4 }

local NAMES = table.freeze({
	Walk = "Walk",
	Rows = "Rows",
	Doors = "Doors",
	-- the probe's own blockers' folder in the Workspace, destroyed after each control
	Probe = "PathGateControl",
	Attr = table.freeze({
		Status = "Status",
		Phase = "Phase",
		Stop = "Stop",
		Total = "Total",
		ControlTotal = "ControlTotal",
		Error = "Error",
		Kind = "Kind",
		Class = "Class",
	}),
	Status = table.freeze({
		Running = "running" :: Status,
		Done = "done" :: Status,
		Stopped = "stopped" :: Status,
		Error = "error" :: Status,
	}),
	Phase = table.freeze({
		Setup = "setup" :: Phase,
		Holding = "holding" :: Phase,
		Targets = "targets" :: Phase,
		Controls = "controls" :: Phase,
		Done = "done" :: Phase,
	}),
	RowKind = table.freeze({
		Target = "target" :: RowKind,
		Control = "control" :: RowKind,
	}),
	Class = Class,
	-- what start does (startAction)
	Start = table.freeze({
		Fresh = "fresh" :: StartAction,
		Resume = "resume" :: StartAction,
		Running = "running" :: StartAction,
		Finished = "finished" :: StartAction,
	}),
	-- the replies' own status words: a start made, no sweep stored
	Reply = table.freeze({ Started = "started", None = "none" }),
	-- the class of the scripts that carry a swing door (BuildNames.Templates.DoorSwing's clones)
	ScriptClass = "Script",
	-- a control row's narrowed field when the narrowed probe itself errored
	ShutError = "error",
	-- targets between yields to the engine
	YIELD_EVERY = 20,
	-- the rows a read lists at most by default, and its ceiling
	DEFAULT_LIMIT = 30,
	MAX_LIMIT = 200,
})

local ROW_NAME = "%04d"

local PlayKitWalkRules = {}

PlayKitWalkRules.NAMES = NAMES

local function classOf(s: any): Class?
	if s == Class.Pass then
		return Class.Pass
	elseif s == Class.Narrow then
		return Class.Narrow
	elseif s == Class.Leg then
		return Class.Leg
	elseif s == Class.Fail then
		return Class.Fail
	end
	return nil
end

local function kindOf(s: any): RowKind?
	if s == NAMES.RowKind.Target then
		return NAMES.RowKind.Target
	elseif s == NAMES.RowKind.Control then
		return NAMES.RowKind.Control
	end
	return nil
end

PlayKitWalkRules.classOf = classOf
PlayKitWalkRules.kindOf = kindOf

function PlayKitWalkRules.statusOf(s: any): Status?
	if s == NAMES.Status.Running then
		return NAMES.Status.Running
	elseif s == NAMES.Status.Done then
		return NAMES.Status.Done
	elseif s == NAMES.Status.Stopped then
		return NAMES.Status.Stopped
	elseif s == NAMES.Status.Error then
		return NAMES.Status.Error
	end
	return nil
end

function PlayKitWalkRules.rowOf(name: string, line: string, class: any, kind: any): Row?
	local seq = tonumber(name)
	local readClass = classOf(class)
	local readKind = kindOf(kind)
	if seq == nil then
		return nil
	elseif readClass == nil then
		return nil
	elseif readKind == nil then
		return nil
	end
	return { seq = seq, kind = readKind :: RowKind, class = readClass :: Class, line = line }
end

function PlayKitWalkRules.startAction(status: Status?, resume: boolean): StartAction
	local Start = NAMES.Start
	if status == NAMES.Status.Running then
		return Start.Running
	elseif resume and status == NAMES.Status.Done then
		return Start.Finished
	elseif resume and status ~= nil then
		return Start.Resume
	end
	return Start.Fresh
end

function PlayKitWalkRules.better(a: Class, b: Class): boolean
	return RANK[a] < RANK[b]
end

function PlayKitWalkRules.radiusAt(boxes: { Box }, radii: Radii, x: number, y: number, z: number): number
	for _, b in boxes do
		if x >= b.lo.X and x <= b.hi.X and y >= b.lo.Y and y <= b.hi.Y and z >= b.lo.Z and z <= b.hi.Z then
			return radii.narrow
		end
	end
	return radii.normal
end

function PlayKitWalkRules.targetLine(f: TargetLine): string
	return string.format("%s|%s|%d|%s|%s|%g,%g|%g", f.level, f.name, f.width, f.class, f.shown, f.x, f.y, f.radius)
end

function PlayKitWalkRules.controlHeld(open: Class, ran: boolean, shut: Class?): boolean
	return open ~= Class.Fail and ran and shut == Class.Fail
end

function PlayKitWalkRules.controlLine(f: ControlLine): string
	return string.format(
		"%s|%s|open %s|narrowed %s|%s|%g",
		f.level,
		f.name,
		f.open,
		f.shut,
		if f.held then Class.Pass else Class.Fail,
		f.radius
	)
end

function PlayKitWalkRules.jambs(span: { number }, gap: number): { { number } }
	local mid = (span[1] + span[2]) / 2
	return { { span[1], mid - gap / 2 }, { mid + gap / 2, span[2] } }
end

function PlayKitWalkRules.rowName(seq: number): string
	return string.format(ROW_NAME, seq)
end

function PlayKitWalkRules.tally(rows: { Row }): Tally
	local out: Tally = {
		byClass = { [Class.Pass] = 0, [Class.Narrow] = 0, [Class.Leg] = 0, [Class.Fail] = 0 },
		controlsHeld = 0,
		controlsFailed = 0,
	}
	for _, row in rows do
		if row.kind == NAMES.RowKind.Control then
			if row.class == Class.Pass then
				out.controlsHeld += 1
			else
				out.controlsFailed += 1
			end
		else
			out.byClass[row.class] += 1
		end
	end
	return out
end

function PlayKitWalkRules.listing(rows: { Row }, includeOk: boolean): { Row }
	local out: { Row } = {}
	for _, row in rows do
		if row.kind == NAMES.RowKind.Target and (includeOk or row.class ~= Class.Pass) then
			table.insert(out, row)
		end
	end
	table.sort(out, function(a: Row, b: Row): boolean
		if a.class ~= b.class then
			return LISTED[a.class] < LISTED[b.class]
		end
		return a.seq < b.seq
	end)
	return out
end

function PlayKitWalkRules.controls(rows: { Row }): { Row }
	local out: { Row } = {}
	for _, row in rows do
		if row.kind == NAMES.RowKind.Control then
			table.insert(out, row)
		end
	end
	table.sort(out, function(a: Row, b: Row): boolean
		return a.seq < b.seq
	end)
	return out
end

function PlayKitWalkRules.page<T>(list: { T }, offset: number?, limit: number?): Page<T>
	local from = math.max(offset or 0, 0)
	local count = math.clamp(limit or NAMES.DEFAULT_LIMIT, 0, NAMES.MAX_LIMIT)
	local items: { T } = {}
	for i = from + 1, math.min(from + count, #list) do
		table.insert(items, list[i])
	end
	local after = from + #items
	return { items = items, total = #list, offset = from, next = if after < #list then after else nil }
end

function PlayKitWalkRules.resume(
	targetsDone: number,
	controlsDone: number,
	targetTotal: number,
	controlTotal: number
): Resume
	if targetsDone < targetTotal then
		return { phase = NAMES.Phase.Targets, index = targetsDone + 1 }
	elseif controlsDone < controlTotal then
		return { phase = NAMES.Phase.Controls, index = controlsDone + 1 }
	end
	return { phase = NAMES.Phase.Done, index = controlTotal + 1 }
end

return table.freeze(PlayKitWalkRules)
