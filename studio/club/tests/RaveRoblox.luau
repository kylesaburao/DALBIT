--!strict
-- The rave tests' fake Roblox (rave.luau's header names the set; not a suite): instances with properties, children
-- and attributes, signals, and the datatypes the scripts use (Vector3, CFrame with no turn, Color3, NumberSequence,
-- ColorSequence, NumberRange, Vector2). Every property and attribute write is logged as "<frame> <writer> <path>.<name>=<value>" while a log
-- is open; the writer is the script whose handler is running.
--   RaveRoblox.state: the log's state (log, targets, keep, writer, frame, posesOn), set by RaveMock's runs; this module owns it,
--     and each part's process requires it once
--   RaveRoblox.new(class, name, parent?, props?) an instance; .data[o] its record (class, name, parent, children, attrs,
--     props, its signals); .methods its methods (RaveMock's world adds the services'); .put(o, k, v) a property the
--     harness sets, not logged; .path(o) its path; .fmt(v) a value as the log writes it; .linePrefix() a line's start
--   RaveRoblox.bindToRenderStep(o, name, priority, fn), .unbindFromRenderStep(o, name) and .stepBound(o, dt, reversed?):
--     a RunService's render steps, as Roblox runs them (Creator Docs, RunService:BindToRenderStep): each frame every
--     bound function in ascending priority; one bound again under its name is replaced; functions of one priority run in
--     bind order (Roblox fixes none; reversed? runs them reversed, so a test sees both). Each runs as the script that
--     bound it (the log's writer). stepBound runs them; a caller fires RenderStepped's handlers after (the docs fix no
--     order between the two; the scripts judged here use one or the other). .renderPriority(item) the Value of
--     Enum.RenderPriority's item (the docs' values), for the stand-in Enums
--   RaveRoblox.signal(), .v3, .Vector3, .cframe, .color, .NumberSequence, .ColorSequence, .NumberRange, .Vector2 and their
--     metatables (V3, CF, C3, seqMeta)
--   RaveRoblox.openLog(keep?) and .closeLog() -> its lines: a log that holds each write as its line's parts and makes a
--     line's text when it is read, and with a keep (a filter or a target pass) only the writes whose target it passes (a
--     skipped write isn't formatted). It and a targetFilter's output read with #lines, lines[i] and `for i, line in lines`;
--     table.concat, table.find, ipairs and the like read raw and see nothing, so they take a plain list.
--     .wanted(target) whether the open log keeps a write's target; .logWrite(log, target, value) one write's line, as
--     parts in an openLog log and as text in a plain list (rave_golden's, with state.targets nil)
--   RaveRoblox.firstDifference(a, b) -> the first i where the lists' lines differ, or nil: the same answer as comparing
--     their texts, without making them where both are parts
--   RaveRoblox.targetsOf(lines) a list's targets, one per line, each what "^%d+ %S+ ([^=]+)=" captures in its line or ""
--     when that doesn't match: kept in a closed log and a targetFilter's output, parsed from the lines for any other
--     list; .targetFilter(pass) -> (lines) -> lines, the lines whose target passes as a view of their log, pass asked once
--     per distinct target;
--     .onTarget(pattern) that filter for the targets the pattern finds; .memoTarget(pass) pass asked once per distinct
--     target; .lineHead(line, target) -> a line's frame, writer and where
--     its value starts, for a line and its target from targetsOf (all nil for the target "")
--   RaveRoblox.keepAny(...) and .keepAll(...) a keep that passes a target when any or all of its arguments do, each a
--     targetFilter's or onTarget's filter (its own pass, so a keep can't drift from the filter it stands for) or a
--     target pass. A run logged under keepAny(f1, ..., fn) gives each fi the lines it gives on the full log, in order.
-- A path and its property and attribute targets are kept on the instance until a Parent or Name write; a line's
-- "<frame> <writer> " start until either changes.
local RaveRoblox = {}

-- the fake instances and their records are as dynamic as the scripts that read them, so a fake's value is any
export type Fake = any
-- whether a write's target passes a filter
export type TargetPass = (target: string) -> boolean
-- the lines of a list whose targets pass
export type LogFilter = ({ string }) -> { string }

-- the log's state, which RaveMock's runs set and every write reads: the open log (nil: closed), its targets (nil: this
-- log keeps none, as rave_golden's own logs), the targets it keeps (nil: every one), the writer (the script whose handler
-- is running, "-" between) and the frame; posesOn adds the BulkMoveTo lines (RaveMock's withPoses)
local state: {
	log: { string }?,
	targets: { string }?,
	keep: TargetPass?,
	writer: string,
	frame: number,
	posesOn: boolean,
} =
	{ log = nil, targets = nil, keep = nil, writer = "-", frame = 0, posesOn = false }
RaveRoblox.state = state
-- a filter's pass, by the filter
local filterPass: { [any]: TargetPass } = {}
setmetatable(filterPass, { __mode = "k" })
local data: { [any]: any } = {}
setmetatable(data, { __mode = "k" })
local Inst = {}
local ISA = {
	Part = { BasePart = true },
	SpotLight = { Light = true },
	SurfaceLight = { Light = true },
	Script = { BaseScript = true },
	ModuleScript = {},
	Model = {},
	Folder = {},
	Configuration = {},
}

-- a number's text, the texts kept (the rig's numbers repeat), cleared at NUMBER_TEXTS so a long dump's stay small. Zero
-- and NaN aren't kept: a table can't tell -0 from 0 or hold NaN as a key
local NUMBER_TEXTS = 2 ^ 18
local numberTexts: { [number]: string } = {}
local numberTextCount = 0
local function numberText(v: number): string
	local text = numberTexts[v]
	if text == nil then
		text = string.format("%.17g", v)
		if v == v and v ~= 0 then
			if numberTextCount >= NUMBER_TEXTS then
				table.clear(numberTexts)
				numberTextCount = 0
			end
			numberTexts[v] = text
			numberTextCount += 1
		end
	end
	return text
end
local function fmt(v: any): string
	if type(v) == "number" then
		return numberText(v)
	elseif type(v) == "table" and data[v] then
		return "@" .. data[v].name
	end
	return tostring(v)
end

-- a signal: its handlers in connection order; a connection's Disconnect marks its handler off, kept in place so the
-- handlers' positions hold, and every dispatch (play, the venue test's untagging) skips it, as Roblox's does
local function signal()
	local s = { handlers = {} }
	function s:Connect(fn: any)
		local handler = { fn = fn, writer = state.writer, off = false }
		table.insert(s.handlers, handler)
		return {
			Disconnect = function()
				handler.off = true
			end,
		}
	end
	return s
end

local methods: { [string]: any } = {}
local function new(class: string, name: string, parent: any?, props: { [string]: any }?)
	local o = setmetatable({}, Inst)
	data[o] = { class = class, name = name, parent = nil, children = {}, attrs = {}, props = props or {} }
	data[o].AttributeChanged = signal()
	data[o].DescendantAdded = signal()
	data[o].Destroying = signal()
	data[o].AncestryChanged = signal()
	data[o].ChildAdded = signal()
	if parent then
		o.Parent = parent
	end
	return o
end
-- an instance's path ("game.Workspace...."), kept on the instance until any Parent or Name write moves a path
-- (pathEpoch counts those writes, so a kept path from an older epoch is made again)
local pathEpoch = 0
local function path(o: any): string
	local d = data[o]
	if d.pathEpoch == pathEpoch then
		return d.path
	end
	local p = if d.parent ~= nil then path(d.parent) .. "." .. d.name else d.name
	d.path, d.pathEpoch, d.propTargets, d.attrTargets = p, pathEpoch, nil, nil
	return p
end
-- a write's target, "<path>.<property>" or "<path>@<attribute>", kept on the instance with its path
local function propTarget(o: any, d: any, k: any): string
	local p = if d.pathEpoch == pathEpoch then d.path else path(o)
	local made = d.propTargets
	if made == nil then
		made = {}
		d.propTargets = made
	end
	local target = made[k]
	if target == nil then
		target = p .. "." .. k
		made[k] = target
	end
	return target
end
local function attrTarget(o: any, d: any, k: any): string
	local p = if d.pathEpoch == pathEpoch then d.path else path(o)
	local made = d.attrTargets
	if made == nil then
		made = {}
		d.attrTargets = made
	end
	local target = made[k]
	if target == nil then
		target = p .. "@" .. k
		made[k] = target
	end
	return target
end
RaveRoblox.propTarget = function(o: any, k: any): string
	return propTarget(o, data[o], k)
end
-- a log line's start, "<frame> <writer> ", made again only when the frame or the writer changes; lineStartPlain: that
-- start is what the target's pattern reads up to, so the target a write names is the line's unless it holds "="
local LINE_START = "^%d+ %S+ $"
local LINE_TARGET = "^%d+ %S+ ([^=]+)="
local lineFrame, lineWriter, lineStart, lineStartPlain = -1, "", "", false
local function linePrefix(): string
	if state.frame ~= lineFrame or state.writer ~= lineWriter then
		lineFrame, lineWriter = state.frame, state.writer
		lineStart = lineFrame .. " " .. lineWriter .. " "
		lineStartPlain = string.find(lineStart, LINE_START) ~= nil
	end
	return lineStart
end
RaveRoblox.linePrefix = linePrefix
-- a line's target, parsed
local function lineTarget(line: string): string
	return string.match(line, LINE_TARGET) or ""
end
-- whether a target holds no "=", so its line's target pattern stops where the target ends; each target is searched once
local plainTargets: { [string]: boolean } = {}
local function plainTarget(target: string): boolean
	local plain = plainTargets[target]
	if plain == nil then
		plain = string.find(target, "=", 1, true) == nil
		plainTargets[target] = plain
	end
	return plain
end
-- an openLog log: per row (a write) the line's start, target and value, its text made when read, or for a row whose
-- text those don't give back (a start or target that holds what the target pattern stops on) its whole text, with the
-- target the pattern reads from it. A filter's view shares its log's rows through picks, the rows it keeps (false: all
-- of them). In a log without whole texts, two rows' texts are equal exactly when their three parts are, since a start
-- ends at its second space and a target at the first "=".
local LineLog: any = {}
local function newLog(): any
	return setmetatable({
		starts = {},
		targets = {},
		values = {},
		wholes = {},
		hasWholes = false,
		picks = false,
		viewTargets = false,
		count = 0,
	}, LineLog)
end
local function rowText(log: any, row: number): string
	local whole = log.wholes[row]
	if whole ~= nil then
		return whole
	end
	return log.starts[row] .. log.targets[row] .. "=" .. log.values[row]
end
LineLog.__index = function(log: any, i: any): string?
	local picks = log.picks
	local row = if picks ~= false then picks[i] else i
	if row == nil or log.targets[row] == nil then
		return nil
	end
	return rowText(log, row)
end
LineLog.__newindex = function(_: any, i: any)
	error("RaveRoblox: a log's lines are read-only, written at " .. tostring(i))
end
LineLog.__len = function(log: any): number
	return log.count
end
local function nextLine(log: any, i: number): (number?, string?)
	i += 1
	if i > log.count then
		return nil, nil
	end
	local picks = log.picks
	return i, rowText(log, if picks ~= false then picks[i] else i)
end
LineLog.__iter = function(log: any)
	return nextLine, log, 0
end
-- a list as a log: itself if it is one, else its lines as whole texts, their targets parsed
local function asLog(lines: any): any
	if getmetatable(lines) == LineLog then
		return lines
	end
	local log = newLog()
	for i, line in lines do
		log.targets[i], log.wholes[i] = lineTarget(line), line
		log.count = i
	end
	log.hasWholes = log.count > 0
	return log
end
local function logWrite(log: { string }, target: string, value: string)
	local start = linePrefix()
	if state.targets == nil then
		table.insert(log, start .. target .. "=" .. value)
		return
	end
	local parts: any = log
	local row = parts.count + 1
	parts.count = row
	if lineStartPlain and plainTarget(target) then
		parts.starts[row], parts.targets[row], parts.values[row] = start, target, value
	else
		local line = start .. target .. "=" .. value
		parts.targets[row], parts.wholes[row], parts.hasWholes = lineTarget(line), line, true
	end
end
RaveRoblox.logWrite = logWrite
-- whether the open log keeps a write to this target, read as the write's line would carry it
local function wanted(target: string): boolean
	local keep = state.keep
	if keep == nil then
		return true
	end
	local lineStartNow = linePrefix()
	local carried = lineStartPlain and plainTarget(target)
	return keep(if carried then target else lineTarget(lineStartNow .. target .. "="))
end
RaveRoblox.wanted = wanted
local function record(o: any, d: any, k: any, v: any)
	local log = state.log
	if log then
		local target = propTarget(o, d, k)
		if wanted(target) then
			logWrite(log, target, fmt(v))
		end
	end
end
local function openLog(keep: any?)
	local log = newLog()
	state.log = log
	state.targets = log.targets
	state.keep = if keep ~= nil then filterPass[keep] or keep else nil
end
local function closeLog(): { string }
	local out: any = state.log
	state.log = nil
	state.targets = nil
	state.keep = nil
	return out
end
RaveRoblox.openLog = openLog
RaveRoblox.closeLog = closeLog
local function targetsOf(lines: { string }): { string }
	local log: any = lines
	if getmetatable(log) == LineLog then
		local picks = log.picks
		if picks == false then
			return log.targets
		end
		if log.viewTargets == false then
			local targets = table.create(log.count)
			for i, row in picks do
				targets[i] = log.targets[row]
			end
			log.viewTargets = targets
		end
		return log.viewTargets
	end
	local parsed = table.create(#lines)
	for i, line in lines do
		parsed[i] = lineTarget(line)
	end
	return parsed
end
RaveRoblox.targetsOf = targetsOf
RaveRoblox.firstDifference = function(a: { string }, b: { string }): number?
	local logA: any, logB: any = a, b
	local countA, countB = #a, #b
	local shared = math.min(countA, countB)
	if
		getmetatable(logA) == LineLog
		and getmetatable(logB) == LineLog
		and not logA.hasWholes
		and not logB.hasWholes
	then
		local startsA, targetsA, valuesA, picksA = logA.starts, logA.targets, logA.values, logA.picks
		local startsB, targetsB, valuesB, picksB = logB.starts, logB.targets, logB.values, logB.picks
		for i = 1, shared do
			local rowA = if picksA ~= false then picksA[i] else i
			local rowB = if picksB ~= false then picksB[i] else i
			if valuesA[rowA] ~= valuesB[rowB] or targetsA[rowA] ~= targetsB[rowB] or startsA[rowA] ~= startsB[rowB] then
				return i
			end
		end
	else
		for i = 1, shared do
			if a[i] ~= b[i] then
				return i
			end
		end
	end
	return if countA ~= countB then shared + 1 else nil
end
RaveRoblox.memoTarget = function(pass: TargetPass): TargetPass
	local memo: { [string]: boolean } = {}
	return function(target: string): boolean
		local keep = memo[target]
		if keep == nil then
			keep = pass(target)
			memo[target] = keep
		end
		return keep
	end
end
RaveRoblox.targetFilter = function(pass: TargetPass): LogFilter
	local memo: { [string]: boolean } = {}
	local function filter(lines: { string }): { string }
		local log = asLog(lines)
		local targets, picks = log.targets, log.picks
		local kept, count = {}, 0
		for i = 1, log.count do
			local row = if picks ~= false then picks[i] else i
			local target = targets[row]
			local keep = memo[target]
			if keep == nil then
				keep = pass(target)
				memo[target] = keep
			end
			if keep then
				count += 1
				kept[count] = row
			end
		end
		local view = table.clone(log)
		view.picks, view.viewTargets, view.count = kept, false, count
		return view
	end
	filterPass[filter] = function(target: string): boolean
		local keep = memo[target]
		if keep == nil then
			keep = pass(target)
			memo[target] = keep
		end
		return keep
	end
	return filter
end
RaveRoblox.onTarget = function(pattern: string): LogFilter
	return RaveRoblox.targetFilter(function(target: string): boolean
		return string.find(target, pattern) ~= nil
	end)
end
-- the passes of a keep's arguments, each a filter or a pass
local function passesOf(...: any): { TargetPass }
	local passes = {}
	for i = 1, select("#", ...) do
		local given = select(i, ...)
		passes[i] = filterPass[given] or given
	end
	return passes
end
RaveRoblox.keepAny = function(...: any): TargetPass
	local passes = passesOf(...)
	return RaveRoblox.memoTarget(function(target: string): boolean
		for _, pass in passes do
			if pass(target) then
				return true
			end
		end
		return false
	end)
end
RaveRoblox.keepAll = function(...: any): TargetPass
	local passes = passesOf(...)
	return RaveRoblox.memoTarget(function(target: string): boolean
		for _, pass in passes do
			if not pass(target) then
				return false
			end
		end
		return true
	end)
end
RaveRoblox.lineHead = function(line: string, target: string): (string?, string?, number?)
	if target == "" then
		return nil, nil, nil
	end
	local frameEnd = assert(string.find(line, " ", 1, true))
	local writerEnd = assert(string.find(line, " ", frameEnd + 1, true))
	return string.sub(line, 1, frameEnd - 1), string.sub(line, frameEnd + 1, writerEnd - 1), writerEnd + #target + 2
end
Inst.__index = function(o: any, k: any)
	local d = data[o]
	if methods[k] then
		return methods[k]
	elseif k == "Name" then
		return d.name
	elseif k == "ClassName" then
		return d.class
	elseif k == "Parent" then
		return d.parent
	elseif
		k == "AttributeChanged"
		or k == "DescendantAdded"
		or k == "Destroying"
		or k == "AncestryChanged"
		or k == "ChildAdded"
	then
		return d[k]
	elseif d.props[k] ~= nil then
		return d.props[k]
	end
	for _, c in d.children do
		if data[c].name == k then
			return c
		end
	end
	return nil
end
Inst.__newindex = function(o: any, k: any, v: any)
	local d = data[o]
	if k == "Parent" then
		pathEpoch += 1
		if d.parent then
			local sib = data[d.parent].children
			table.remove(sib, table.find(sib, o))
		end
		d.parent = v
		if v then
			table.insert(data[v].children, o)
		end
		return
	end
	if k == "Name" then
		pathEpoch += 1
		d.name = v
	end
	d.props[k] = v
	record(o, d, k, v)
end
Inst.__tostring = function(o: any)
	return path(o)
end
function methods.FindFirstChild(o: any, name: any)
	for _, c in data[o].children do
		if data[c].name == name then
			return c
		end
	end
	return nil
end
function methods.WaitForChild(o: any, name: any)
	return assert(methods.FindFirstChild(o, name), "WaitForChild: no " .. name .. " in " .. path(o))
end
function methods.GetChildren(o: any)
	return table.clone(data[o].children)
end
function methods.GetDescendants(o: any)
	local out = {}
	local function walk(x: any)
		for _, c in data[x].children do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(o)
	return out
end
function methods.IsA(o: any, class: any)
	local c = data[o].class
	return c == class or (ISA[c] and ISA[c][class]) == true or class == "Instance"
end
function methods.GetFullName(o: any)
	return path(o)
end
function methods.IsDescendantOf(o: any, a: any)
	local p = data[o].parent
	while p do
		if p == a then
			return true
		end
		p = data[p].parent
	end
	return false
end
function methods.FindFirstChildOfClass(o: any, class: any)
	for _, c in data[o].children do
		if data[c].class == class then
			return c
		end
	end
	return nil
end
function methods.FindFirstChildWhichIsA(o: any, class: any)
	for _, c in data[o].children do
		if methods.IsA(c, class) then
			return c
		end
	end
	return nil
end
function methods.GetAttribute(o: any, name: any)
	return data[o].attrs[name]
end
function methods.GetAttributes(o: any)
	return table.clone(data[o].attrs)
end
function methods.SetAttribute(o: any, name: any, v: any)
	local d = data[o]
	d.attrs[name] = v
	local log = state.log
	if log then
		local target = attrTarget(o, d, name)
		if wanted(target) then
			logWrite(log, target, fmt(v))
		end
	end
end
function methods.Emit() end
function methods.Clone(o: any)
	local d = data[o]
	return new(d.class, d.name, nil, table.clone(d.props))
end
function methods.Destroy(o: any)
	o.Parent = nil
end
function methods.Clear() end
function methods.GetSpectrum()
	return {}
end
-- an attribute or property set by the harness itself: not logged
local function put(o: any, k: any, v: any)
	data[o].props[k] = v
end

-- the datatypes the scripts use
local V3 = {}
V3.__index = function(v: any, k: any): any
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		return setmetatable({ X = v.X / m, Y = v.Y / m, Z = v.Z / m }, V3)
	elseif k == "Lerp" then
		return function(a: any, b: any, t: any)
			return setmetatable({ X = a.X + (b.X - a.X) * t, Y = a.Y + (b.Y - a.Y) * t, Z = a.Z + (b.Z - a.Z) * t }, V3)
		end
	end
	return nil
end
local function v3(x: any, y: any, z: any)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end
V3.__add = function(a: any, b: any)
	return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V3.__sub = function(a: any, b: any)
	return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V3.__mul = function(a: any, b: any)
	if type(a) == "number" then
		a, b = b, a
	end
	return v3(a.X * b, a.Y * b, a.Z * b)
end
V3.__div = function(a: any, b: any)
	return v3(a.X / b, a.Y / b, a.Z / b)
end
V3.__eq = function(a: any, b: any)
	return a.X == b.X and a.Y == b.Y and a.Z == b.Z
end
V3.__tostring = function(v: any)
	return "(" .. numberText(v.X) .. "," .. numberText(v.Y) .. "," .. numberText(v.Z) .. ")"
end
local Vector3 = { new = v3, zero = v3(0, 0, 0) }
-- a CFrame with no turn (the mock's lenses face +X): enough for the lasers, for ClubRig's head loop and for the heads'
-- writes (their turns are dropped: CFrame.Angles is no turn, and a frame times a frame adds their positions; the tests
-- read the heads' levels and the bus, never their angles)
local CF = {}
CF.__index = {
	VectorToWorldSpace = function(_: any, v: any)
		return v
	end,
	VectorToObjectSpace = function(_: any, v: any)
		return v
	end,
}
CF.__mul = function(cf: any, v: any)
	if getmetatable(v) == CF then
		return setmetatable({ Position = cf.Position + v.Position }, CF)
	end
	return cf.Position + v
end
CF.__tostring = function(cf: any)
	return "CF" .. tostring(cf.Position)
end
local function cframe(p: any)
	return setmetatable({ Position = p }, CF)
end
CF.__index.ToObjectSpace = function(a: any, b: any)
	return cframe(b.Position - a.Position)
end
CF.__index.PointToObjectSpace = function(a: any, p: any)
	return p - a.Position
end
-- the mock's lights face +X
Vector3.FromNormalId = function()
	return v3(1, 0, 0)
end
local C3 = {}
C3.__index = {
	Lerp = function(a: any, b: any, t: any)
		return setmetatable({ R = a.R + (b.R - a.R) * t, G = a.G + (b.G - a.G) * t, B = a.B + (b.B - a.B) * t }, C3)
	end,
}
C3.__eq = function(a: any, b: any)
	return a.R == b.R and a.G == b.G and a.B == b.B
end
C3.__tostring = function(c: any)
	return "RGB(" .. numberText(c.R) .. "," .. numberText(c.G) .. "," .. numberText(c.B) .. ")"
end
local function color(r: any, g: any, b: any)
	return setmetatable({ R = r, G = g, B = b }, C3)
end
local seqMeta = {
	__tostring = function(s: any)
		return s.text
	end,
}
local NumberSequence = {
	new = function(a: any, b: any)
		if type(a) == "table" then
			-- keypoints (the mock's are their values)
			local parts = {}
			for _, v in a do
				table.insert(parts, fmt(v))
			end
			return setmetatable({ text = "NS(" .. table.concat(parts, ",") .. ")" }, seqMeta)
		end
		return setmetatable({ text = "NS(" .. fmt(a) .. "," .. fmt(b or a) .. ")", value = a }, seqMeta)
	end,
}
local ColorSequence = {
	new = function(c: any)
		return setmetatable({ text = "CS" .. tostring(c), color = c }, seqMeta)
	end,
}

-- the haze machines' puffs set these (RaveRigHaze), and a write logs them as their text
local NumberRange = {
	new = function(a: any, b: any)
		return setmetatable({ text = "NR(" .. fmt(a) .. "," .. fmt(b or a) .. ")", Min = a, Max = b or a }, seqMeta)
	end,
}
local Vector2 = {
	new = function(x: any, y: any)
		return setmetatable({ text = "V2(" .. fmt(x) .. "," .. fmt(y) .. ")", X = x, Y = y }, seqMeta)
	end,
}

-- Enum.RenderPriority's items' values (Creator Docs, Enum.RenderPriority)
local RENDER_PRIORITY: { [string]: number } =
	table.freeze({ First = 0, Input = 100, Camera = 200, Character = 300, Last = 2000 })
-- the render steps bound on each RunService, by the service: name, priority, function, writer and bind order
local bound: { [any]: { { name: string, priority: number, fn: (number) -> (), writer: string, order: number } } } = {}
local bindCount = 0

RaveRoblox.renderPriority = function(item: string): number?
	return RENDER_PRIORITY[item]
end
RaveRoblox.bindToRenderStep = function(o: any, name: string, priority: number, fn: (number) -> ())
	local list = bound[o] or {}
	bound[o] = list
	for i = #list, 1, -1 do
		if list[i].name == name then
			table.remove(list, i)
		end
	end
	bindCount += 1
	table.insert(list, { name = name, priority = priority, fn = fn, writer = state.writer, order = bindCount })
end
RaveRoblox.unbindFromRenderStep = function(o: any, name: string)
	local list = bound[o]
	if list == nil then
		return
	end
	for i = #list, 1, -1 do
		if list[i].name == name then
			table.remove(list, i)
		end
	end
end
RaveRoblox.stepBound = function(o: any, dt: number, reversed: boolean?)
	local list = bound[o]
	if list == nil or #list == 0 then
		return
	end
	local run = table.clone(list)
	table.sort(run, function(a, b)
		if a.priority ~= b.priority then
			return a.priority < b.priority
		end
		return if reversed then a.order > b.order else a.order < b.order
	end)
	for _, b in run do
		state.writer = b.writer
		b.fn(dt)
	end
end
function methods.BindToRenderStep(o: any, name: string, priority: number, fn: (number) -> ())
	RaveRoblox.bindToRenderStep(o, name, priority, fn)
end
function methods.UnbindFromRenderStep(o: any, name: string)
	RaveRoblox.unbindFromRenderStep(o, name)
end
RaveRoblox.data = data
RaveRoblox.Inst = Inst
RaveRoblox.ISA = ISA
RaveRoblox.fmt = fmt
RaveRoblox.signal = signal
RaveRoblox.methods = methods
RaveRoblox.new = new
RaveRoblox.path = path
RaveRoblox.put = put
RaveRoblox.V3 = V3
RaveRoblox.v3 = v3
RaveRoblox.Vector3 = Vector3
RaveRoblox.CF = CF
RaveRoblox.cframe = cframe
RaveRoblox.C3 = C3
RaveRoblox.color = color
RaveRoblox.seqMeta = seqMeta
RaveRoblox.NumberSequence = NumberSequence
RaveRoblox.ColorSequence = ColorSequence
RaveRoblox.NumberRange = NumberRange
RaveRoblox.Vector2 = Vector2

return RaveRoblox
