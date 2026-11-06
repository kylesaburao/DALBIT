--!strict
-- The rave tests' fake Roblox (rave.luau's header names the set; not a suite): instances with properties, children
-- and attributes, signals, and the datatypes the scripts use (Vector3, CFrame with no turn, Color3, NumberSequence,
-- ColorSequence, NumberRange, Vector2). Every property and attribute write is logged as "<frame> <writer> <path>.<name>=<value>" while a log
-- is open; the writer is the script whose handler is running.
--   RaveRoblox.state: the log's state (log, writer, frame, posesOn), set by RaveMock's runs; this module owns it, and
--     each part's process requires it once
--   RaveRoblox.new(class, name, parent?, props?) an instance; .data[o] its record (class, name, parent, children, attrs,
--     props, its signals); .methods its methods (RaveMock's world adds the services'); .put(o, k, v) a property the
--     harness sets, not logged; .path(o) its path; .fmt(v) a value as the log writes it; .linePrefix() a line's start
--   RaveRoblox.signal(), .v3, .Vector3, .cframe, .color, .NumberSequence, .ColorSequence, .NumberRange, .Vector2 and their
--     metatables (V3, CF, C3, seqMeta)
-- A path is kept on its instance until a Parent or Name write; a line's "<frame> <writer> " start until either changes.
local RaveRoblox = {}

-- the fake instances and their records are as dynamic as the scripts that read them, so a fake's value is any
export type Fake = any

-- the log's state, which RaveMock's runs set and every write reads: the open log (nil: closed), the writer (the script
-- whose handler is running, "-" between) and the frame; posesOn adds the BulkMoveTo lines (RaveMock's withPoses)
local state: { log: { string }?, writer: string, frame: number, posesOn: boolean } =
	{ log = nil, writer = "-", frame = 0, posesOn = false }
RaveRoblox.state = state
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

local function fmt(v: any): string
	if type(v) == "number" then
		return string.format("%.17g", v)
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
	d.path, d.pathEpoch = p, pathEpoch
	return p
end
-- a log line's start, "<frame> <writer> ", made again only when the frame or the writer changes
local lineFrame, lineWriter, lineStart = -1, "", ""
local function linePrefix(): string
	if state.frame ~= lineFrame or state.writer ~= lineWriter then
		lineFrame, lineWriter = state.frame, state.writer
		lineStart = lineFrame .. " " .. lineWriter .. " "
	end
	return lineStart
end
RaveRoblox.linePrefix = linePrefix
local function record(o: any, k: any, v: any)
	local log = state.log
	if log then
		table.insert(log, linePrefix() .. path(o) .. "." .. k .. "=" .. fmt(v))
	end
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
	record(o, k, v)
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
	data[o].attrs[name] = v
	local log = state.log
	if log then
		table.insert(log, linePrefix() .. path(o) .. "@" .. name .. "=" .. fmt(v))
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
	return string.format("(%.17g,%.17g,%.17g)", v.X, v.Y, v.Z)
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
	return string.format("RGB(%.17g,%.17g,%.17g)", c.R, c.G, c.B)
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
