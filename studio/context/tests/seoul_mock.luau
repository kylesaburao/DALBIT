--!strict
-- The Seoul 2100 offline tests' mock (brief 42): plain stand-ins for Instance, Vector3, CFrame, Color3, Enum, task,
-- warn and a small DataModel (game, workspace, ServerStorage), lifted from studio/context/tests/district.luau's, and a
-- loader that runs a module's source under them. The core's test (seoul_core.luau) and each section's
-- (seoul_<area>.luau) require it as a sibling: `local Mock = require("./seoul_mock")`.
--   Mock.load(src, name, modules) -> the module's value: runs src (a module's text, handed in through
--     studio/gates/luau_bundle.py) with `require("./X")` answered from modules.X and `script.Parent.X` from modules too.
--   Mock.kit(kitSrc) -> the real Kit (kitSrc is luau_bundle's `kit` source) over the stand-ins and studio/build/Plan.
--   Mock.seoulKit(kitSrc) -> a SeoulKit record: { Kit = the real Kit, Finish = Context.Finish stand-ins (any key is a
--     material and a colour) }.
--   Mock.new(class) -> a stand-in Instance; Mock.game, Mock.workspace, Mock.ServerStorage: the DataModel's;
--   Mock.warnings: every warn's message, in order (cleared by Mock.clearWarnings()).
-- A stand-in Instance keeps its properties, children (GetChildren, GetDescendants, FindFirstChild), attributes
-- (SetAttribute, GetAttribute) and ancestry (IsDescendantOf); a CFrame keeps only its position.
local Plan = require("../../build/Plan")

local Mock = {}

local function enumProxy(path: string): any
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
		__tostring = function()
			return path
		end,
	})
end

local V3 = {}
V3.__index = function(v, k)
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		return V3.new(v.X / m, v.Y / m, v.Z / m)
	end
	return nil
end
V3.__add = function(a, b)
	return V3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V3.__sub = function(a, b)
	return V3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V3.__mul = function(a, b)
	if type(a) == "number" then
		a, b = b, a
	end
	return V3.new(a.X * b, a.Y * b, a.Z * b)
end
V3.__div = function(a, b)
	return V3.new(a.X / b, a.Y / b, a.Z / b)
end
function V3.new(x, y, z)
	local v = setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
	for _, c in { v.X, v.Y, v.Z } do
		assert(c == c and math.abs(c) < math.huge, "a Vector3 is not finite")
	end
	return v
end

-- CFrames carry only their position
local CF = {}
CF.__index = CF
CF.__mul = function(a, b)
	if getmetatable(b) == CF then
		return setmetatable({ Position = a.Position + b.Position }, CF)
	end
	return a.Position + b
end
local function cf(p)
	return setmetatable({ Position = p or V3.new(0, 0, 0) }, CF)
end

local PART_CLASSES = { Part = true, WedgePart = true, Seat = true }
local Inst = {}
Inst.__index = function(t, k)
	local m = rawget(Inst, k)
	if m then
		return m
	end
	return rawget(t, "_p")[k]
end
Inst.__newindex = function(t, k, v)
	local props = rawget(t, "_p")
	if k == "Parent" then
		local old = props.Parent
		if old then
			local list = rawget(old, "_c")
			for i, c in list do
				if c == t then
					table.remove(list, i)
					break
				end
			end
		end
		if v then
			table.insert(rawget(v, "_c"), t)
		end
	elseif k == "Size" and PART_CLASSES[props.ClassName] then
		assert(v.X > 0 and v.Y > 0 and v.Z > 0, (props.Name or props.ClassName) .. ": a part's size must be positive")
	end
	props[k] = v
end
function Inst:GetChildren()
	return table.clone(rawget(self, "_c"))
end
function Inst:GetDescendants()
	local out = {}
	local function walk(o)
		for _, c in rawget(o, "_c") do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(self)
	return out
end
function Inst:IsA(class)
	if class == "BasePart" then
		return PART_CLASSES[self.ClassName] == true
	end
	return self.ClassName == class
end
function Inst:IsDescendantOf(ancestor)
	local p = self.Parent
	while p ~= nil do
		if p == ancestor then
			return true
		end
		p = p.Parent
	end
	return false
end
function Inst:SetAttribute(k, v)
	rawget(self, "_a")[k] = v
end
function Inst:GetAttribute(k)
	return rawget(self, "_a")[k]
end
function Inst:GetFullName()
	local p = rawget(self, "_p")
	return (p.Parent and p.Parent:GetFullName() .. "." or "") .. tostring(p.Name)
end
function Inst:FindFirstChild(name)
	for _, c in rawget(self, "_c") do
		if c.Name == name then
			return c
		end
	end
	return nil
end
function Inst:GetService(name)
	return self:FindFirstChild(name)
end

function Mock.new(class: string): any
	local o = setmetatable({ _p = { ClassName = class, Name = class }, _c = {}, _a = {} }, Inst)
	if PART_CLASSES[class] then
		o.Anchored = false
	end
	return o
end

-- the DataModel: game holding Workspace and ServerStorage, named as their services
Mock.game = Mock.new("DataModel")
Mock.workspace = Mock.new("Workspace")
Mock.workspace.Parent = Mock.game
Mock.ServerStorage = Mock.new("ServerStorage")
Mock.ServerStorage.Parent = Mock.game

Mock.warnings = {} :: { string }
function Mock.clearWarnings()
	table.clear(Mock.warnings)
end

local env = setmetatable({
	game = Mock.game,
	workspace = Mock.workspace,
	Instance = { new = Mock.new },
	Vector3 = { new = V3.new, xAxis = V3.new(1, 0, 0), yAxis = V3.new(0, 1, 0), zAxis = V3.new(0, 0, 1) },
	CFrame = {
		new = function(p)
			return cf(if type(p) == "table" then p else nil)
		end,
		lookAt = function(p)
			return cf(p)
		end,
		fromMatrix = function(p)
			return cf(p)
		end,
		Angles = function()
			return cf()
		end,
	},
	Color3 = {
		fromRGB = function(r, g, b)
			return { R = r / 255, G = g / 255, B = b / 255 }
		end,
		new = function(r, g, b)
			return { R = r, G = g, B = b }
		end,
	},
	UDim2 = {
		fromScale = function(x, y)
			return { x, y }
		end,
		new = function(xs, xo, ys, yo)
			return { xs, xo, ys, yo }
		end,
	},
	NumberRange = {
		new = function(a, b)
			return { Min = a, Max = b }
		end,
	},
	Enum = enumProxy("Enum"),
	task = { wait = function() end },
	warn = function(...)
		local parts = {}
		for i = 1, select("#", ...) do
			table.insert(parts, tostring((select(i, ...))))
		end
		table.insert(Mock.warnings, table.concat(parts, " "))
	end,
}, { __index = _G })

-- `require("./X")` and `require(script.Parent.X)` (which reads as the name X) answered from modules
local RELATIVE = "^%./(.+)$"

function Mock.load(src: string, name: string, modules: { [string]: any }): any
	local function requireFn(x)
		local key = if type(x) == "string" then (string.match(x, RELATIVE) or x) else x
		local m = modules[key]
		assert(m ~= nil, `seoul_mock: {name} requires {tostring(x)}, which this test doesn't provide`)
		return m
	end
	local parent = setmetatable({}, {
		__index = function(_, k)
			return if modules[k] ~= nil then k else nil
		end,
	})
	local f = assert(loadstring(src, name))
	setfenv(f, setmetatable({ script = { Parent = parent }, require = requireFn }, { __index = env }))
	return f()
end

function Mock.kit(kitSrc: string): any
	return Mock.load(kitSrc, "Kit", { Plan = Plan })
end

-- Context.Finish's stand-ins: any entry is a material and a colour
local Finish = setmetatable({}, {
	__index = function()
		return { "Material", { R = 0, G = 0, B = 0 } }
	end,
})

function Mock.seoulKit(kitSrc: string): any
	return { Kit = Mock.kit(kitSrc), Finish = Finish }
end

return Mock
