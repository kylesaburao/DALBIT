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
--   Mock.script(class, name, source) -> a script template's stand-in, as SeoulRows' Scripts rows and Walls' DoorSwing
--     find them: IsA("LuaSourceContainer") holds, a Script starts disabled as the templates sit, and Clone copies its
--     class, Name, Source and Enabled.
--   Mock.allowlistScripts(entry) -> a SeoulNames.Scripts entry's stand-ins in its order, as SkyGlow's sit: the first a
--     ModuleScript (the queue), the rest Scripts, each Source naming it;
--   Mock.warnings: every warn's message, in order (cleared by Mock.clearWarnings()); Mock.waits: the task.wait calls
--     so far.
-- A stand-in Instance keeps its properties, children (GetChildren, GetDescendants, FindFirstChild), attributes
-- (SetAttribute, GetAttribute, GetAttributes), tags (AddTag, RemoveTag, HasTag, GetTags; game's
-- CollectionService:AddTag too) and ancestry (IsDescendantOf); Destroy takes it out of its parent. A part's
-- SubtractAsync(cutters) answers a UnionOperation stand-in with the part's Size and CFrame, holding the cutters it was
-- given as its Cutters (a test reads them; Roblox's union keeps the same box). A part or light
-- answers what studio/build/Snapshot.luau reads: an unset property reads as Roblox's default (a Roblox class default is
-- the one thing these tables copy), a part's Position and Orientation follow its CFrame (a Position set by itself stays
-- as set), and IsA("Light") holds for the three light classes. Vector3s, CFrames and Color3s compare by value. A CFrame keeps its position and its rotation (CFrame.new,
-- CFrame.Angles as Roblox composes it, products, Inverse, ToObjectSpace, PointToObjectSpace, VectorToWorldSpace,
-- VectorToObjectSpace, RightVector, UpVector,
-- LookVector); CFrame.lookAt and fromMatrix keep only the position. An Enum's FromName(name) answers its item for a capitalised word, else nil.
-- NumberSequence and ColorSequence hold Keypoints as Roblox's do (Time, Value, a NumberSequence's Envelope), a ColorSequence
-- from one colour keeping it as Color too; UDim2 reads as Roblox's (X and Y, each Scale and Offset) and as the list of its
-- arguments; NumberRange and Vector2 keep what they are given, Rect its corners as Min and Max, and Font.new its family and
-- weight, in the normal style.
-- RaycastParams.new() is a plain table (a test stubs workspace's Raycast itself). Mock.Random stands in for Roblox's
-- Random (a seeded draw: only its range matters to these tests), and the loaded module's global Random is it.
-- A module's typeof answers Roblox's name for each of these values and for a stand-in Instance (each value's metatable
-- carries BRAND), and script.Parent answers a module that is a stand-in Instance as itself, by index or by
-- FindFirstChild (GetFullName names it as the module's parent); script.Parent.Parent answers as script.Parent does.
local Plan = require("../../build/Plan")

local Mock = {}

-- an Enum item's name as Roblox writes them: a capitalised word
local ENUM_NAME = "^%u%a*$"

-- where a mock value's metatable names the Roblox type typeof answers for it
local BRAND = "__brand"

local function enumProxy(path: string): any
	return setmetatable({ Name = path }, {
		[BRAND] = "EnumItem",
		__index = function(t, k)
			if k == "FromName" then
				return function(self, name: string)
					return if string.match(name, ENUM_NAME) ~= nil then self[name] else nil
				end
			end
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
		__tostring = function()
			return path
		end,
	})
end

type Vec = { X: number, Y: number, Z: number }
local V3 = {}
V3[BRAND] = "Vector3"
V3.__index = function(v: Vec, k: string): (number | Vec)?
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		return V3.new(v.X / m, v.Y / m, v.Z / m)
	end
	return nil
end
V3.__add = function(a: Vec, b: Vec): Vec
	return V3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V3.__sub = function(a: Vec, b: Vec): Vec
	return V3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V3.__mul = function(a: Vec | number, b: Vec | number): Vec
	local v, s = if type(a) == "number" then b :: Vec else a :: Vec, if type(a) == "number" then a else b :: number
	return V3.new(v.X * s, v.Y * s, v.Z * s)
end
V3.__div = function(a: Vec, b: number): Vec
	return V3.new(a.X / b, a.Y / b, a.Z / b)
end
V3.__eq = function(a: Vec, b: Vec): boolean
	return a.X == b.X and a.Y == b.Y and a.Z == b.Z
end
function V3.new(x: number?, y: number?, z: number?): Vec
	local v: Vec = { X = x or 0, Y = y or 0, Z = z or 0 }
	for _, c in { v.X, v.Y, v.Z } do
		assert(c == c and math.abs(c) < math.huge, "a Vector3 is not finite")
	end
	local out: Vec = v
	setmetatable(v, V3)
	return out
end

-- CFrames carry a position and a rotation R, a row-major 3x3 matrix
type Mat = { number }
type Frame = { Position: Vec, R: Mat }
local IDENTITY: Mat = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
local function matMul(a: Mat, b: Mat): Mat
	local out = {}
	for i = 0, 2 do
		for j = 1, 3 do
			out[i * 3 + j] = a[i * 3 + 1] * b[j] + a[i * 3 + 2] * b[3 + j] + a[i * 3 + 3] * b[6 + j]
		end
	end
	return out
end
local function transpose(a: Mat): Mat
	return { a[1], a[4], a[7], a[2], a[5], a[8], a[3], a[6], a[9] }
end
local function rotate(r: Mat, v: Vec): Vec
	local x, y, z = v.X, v.Y, v.Z
	return V3.new(r[1] * x + r[2] * y + r[3] * z, r[4] * x + r[5] * y + r[6] * z, r[7] * x + r[8] * y + r[9] * z)
end
local function shift(a: Vec, b: Vec): Vec
	return V3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
local CF = {}
CF[BRAND] = "CFrame"
local function cf(p: Vec?, r: Mat?): Frame
	local f: Frame = { Position = p or V3.new(0, 0, 0), R = r or IDENTITY }
	local out: Frame = f
	setmetatable(f, CF)
	return out
end
local AXES = {
	RightVector = function(r: Mat): Vec
		return V3.new(r[1], r[4], r[7])
	end,
	UpVector = function(r: Mat): Vec
		return V3.new(r[2], r[5], r[8])
	end,
	LookVector = function(r: Mat): Vec
		return V3.new(-r[3], -r[6], -r[9])
	end,
}
CF.__index = function(c: Frame, k: string)
	local axis = AXES[k]
	if axis ~= nil then
		return axis(c.R)
	end
	return rawget(CF, k)
end
CF.__mul = function(a: Frame, b: Frame | Vec): Frame | Vec
	local f = b :: Frame
	if f.R ~= nil then
		return cf(shift(a.Position, rotate(a.R, f.Position)), matMul(a.R, f.R))
	end
	return shift(a.Position, rotate(a.R, b :: Vec))
end
CF.__eq = function(a: Frame, b: Frame): boolean
	if a.Position ~= b.Position then
		return false
	end
	for i, v in a.R do
		if v ~= b.R[i] then
			return false
		end
	end
	return true
end
function CF.Inverse(c: Frame): Frame
	local t = transpose(c.R)
	local p = rotate(t, c.Position)
	return cf(V3.new(-p.X, -p.Y, -p.Z), t)
end
function CF.ToObjectSpace(c: Frame, o: Frame): Frame
	local inv = CF.Inverse(c)
	return cf(shift(inv.Position, rotate(inv.R, o.Position)), matMul(inv.R, o.R))
end
function CF.PointToObjectSpace(c: Frame, v: Vec): Vec
	local inv = CF.Inverse(c)
	return shift(inv.Position, rotate(inv.R, v))
end
function CF.VectorToWorldSpace(c: Frame, v: Vec): Vec
	return rotate(c.R, v)
end
function CF.VectorToObjectSpace(c: Frame, v: Vec): Vec
	return rotate(transpose(c.R), v)
end
-- Roblox's CFrame.Angles(rx, ry, rz): Rx * Ry * Rz
local function angles(rx: number, ry: number, rz: number): Frame
	local cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
	local x: Mat = { 1, 0, 0, 0, cx, -sx, 0, sx, cx }
	local y: Mat = { cy, 0, sy, 0, 1, 0, -sy, 0, cy }
	local z: Mat = { cz, -sz, 0, sz, cz, 0, 0, 0, 1 }
	return cf(nil, matMul(matMul(x, y), z))
end

-- Roblox's Orientation of a rotation R = Ry * Rx * Rz, in degrees
local function orientation(r: Mat): Vec
	return V3.new(
		math.deg(math.asin(math.clamp(-r[6], -1, 1))),
		math.deg(math.atan2(r[3], r[9])),
		math.deg(math.atan2(r[4], r[5]))
	)
end

local ENUM = enumProxy("Enum")
local ATTACHMENT = "Attachment"
local PART_CLASSES = { Part = true, WedgePart = true, Seat = true, SpawnLocation = true, UnionOperation = true }
local LIGHT_CLASSES = { PointLight = true, SpotLight = true, SurfaceLight = true }
local COLOUR = {
	[BRAND] = "Color3",
	__eq = function(a: { R: number, G: number, B: number }, b: { R: number, G: number, B: number }): boolean
		return a.R == b.R and a.G == b.G and a.B == b.B
	end,
}
local function colour(r: number, g: number, b: number): any
	return setmetatable({ R = r, G = g, B = b }, COLOUR)
end
local WHITE = colour(1, 1, 1)
-- Roblox's class defaults for what Snapshot reads, answered when a property was never set
local PART_DEFAULTS = {
	Shape = ENUM.PartType.Block,
	Material = ENUM.Material.Plastic,
	Color = colour(163 / 255, 162 / 255, 165 / 255),
	Transparency = 0,
	Reflectance = 0,
	CanCollide = true,
	CanTouch = true,
	CastShadow = true,
	Locked = false,
	UsePartColor = false,
	Position = V3.new(0, 0, 0),
	Orientation = V3.new(0, 0, 0),
	Size = V3.new(4, 1.2, 2),
}
local LIGHT_DEFAULTS = {
	Color = WHITE,
	Brightness = 1,
	Range = 16,
	Shadows = false,
	Angle = 90,
	Face = ENUM.NormalId.Front,
}
local Inst = {}
Inst[BRAND] = "Instance"
Inst.__index = function(t: any, k: any)
	local m = rawget(Inst, k)
	if m then
		return m
	end
	local props: any = rawget(t, "_p")
	local v = props[k]
	if v ~= nil then
		return v
	end
	if PART_CLASSES[props.ClassName] then
		return PART_DEFAULTS[k]
	elseif LIGHT_CLASSES[props.ClassName] then
		return LIGHT_DEFAULTS[k]
	end
	return nil
end
Inst.__newindex = function(t: any, k: any, v: any)
	local props: any = rawget(t, "_p")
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
	elseif k == "CFrame" and (PART_CLASSES[props.ClassName] or props.ClassName == ATTACHMENT) and v.R ~= nil then
		props.Position = v.Position
		props.Orientation = orientation(v.R)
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
	elseif class == "Light" then
		return LIGHT_CLASSES[self.ClassName] == true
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
function Inst:AddTag(tag)
	rawget(self, "_t")[tag] = true
end
Inst.RemoveTag = function(self: any, tag: string)
	rawget(self, "_t")[tag] = nil
end
function Inst:HasTag(tag)
	return rawget(self, "_t")[tag] == true
end
Inst.GetTags = function(self: any): { string }
	local out = {}
	for tag in rawget(self, "_t") do
		table.insert(out, tag)
	end
	return out
end
function Inst:SetAttribute(k, v)
	rawget(self, "_a")[k] = v
end
function Inst:GetAttribute(k)
	return rawget(self, "_a")[k]
end
Inst.GetAttributes = function(self: any): { [string]: any }
	return table.clone(rawget(self, "_a"))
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
function Inst:Destroy()
	self.Parent = nil
end
function Inst:SubtractAsync(cutters)
	local u = Mock.new("UnionOperation")
	u.Size, u.CFrame = self.Size, self.CFrame
	rawset(u, "Cutters", cutters)
	return u
end
function Inst:GetService(name)
	return self:FindFirstChild(name)
end

function Mock.new(class: string): any
	local o = setmetatable({ _p = { ClassName = class, Name = class }, _c = {}, _a = {}, _t = {} }, Inst)
	if PART_CLASSES[class] then
		o.Anchored = false
	end
	return o
end

-- the script templates' classes, and what IsA answers for each
local SCRIPT, MODULE_SCRIPT, SOURCE_CONTAINER = "Script", "ModuleScript", "LuaSourceContainer"

function Mock.script(class: string, name: string, source: string): any
	local o = Mock.new(class)
	o.Name = name
	o.Source = source
	if class == SCRIPT then
		o.Enabled = false
	end
	rawset(o, "IsA", function(self, c: string): boolean
		return c == SOURCE_CONTAINER or self.ClassName == c
	end)
	rawset(o, "Clone", function(self): any
		local copy = Mock.script(self.ClassName, self.Name, self.Source)
		if self.ClassName == SCRIPT then
			copy.Enabled = self.Enabled
		end
		return copy
	end)
	return o
end

function Mock.allowlistScripts(entry: { scripts: { string } }): { any }
	local out = {}
	for i, name in entry.scripts do
		table.insert(out, Mock.script(if i == 1 then MODULE_SCRIPT else SCRIPT, name, `-- {name}`))
	end
	return out
end

-- the DataModel: game holding Workspace and ServerStorage, named as their services
Mock.game = Mock.new("DataModel")
Mock.workspace = Mock.new("Workspace")
Mock.workspace.Parent = Mock.game
Mock.ServerStorage = Mock.new("ServerStorage")
Mock.ServerStorage.Parent = Mock.game
-- CollectionService:AddTag(inst, tag) tags inst as inst:AddTag(tag) does
Mock.CollectionService = Mock.new("CollectionService")
rawset(Mock.CollectionService, "AddTag", function(_, inst, tag)
	inst:AddTag(tag)
end)
Mock.CollectionService.Parent = Mock.game
Mock.waits = 0

-- Roblox's Random: a seeded linear congruential draw
local LCG_A, LCG_C, LCG_M = 1103515245, 12345, 2 ^ 31
Mock.Random = {
	new = function(seed: number)
		local state = math.floor(math.abs(seed)) % LCG_M
		local function draw(): number
			state = (LCG_A * state + LCG_C) % LCG_M
			return state / LCG_M
		end
		local rng = {}
		function rng.NextNumber(_self, lo: number?, hi: number?): number
			local a, b = lo or 0, hi or 1
			return a + (b - a) * draw()
		end
		function rng.NextInteger(_self, lo: number, hi: number): number
			return lo + math.floor(draw() * (hi - lo + 1))
		end
		return rng
	end,
}

local function branded(name: string, value: any): any
	return setmetatable(value, { [BRAND] = name })
end

-- a sequence's two ends, or its keypoints as given
local function keypoints(first: any, last: any, point: (time: number, value: any) -> any): { any }
	if type(first) == "table" and getmetatable(first) == nil then
		return first
	end
	return { point(0, first), point(1, if last ~= nil then last else first) }
end

local function numberPoint(time: number, value: number, envelope: number?): any
	return { Time = time, Value = value, Envelope = envelope or 0 }
end

local function colourPoint(time: number, value: any): any
	return { Time = time, Value = value }
end

local function udim2(xs: number, xo: number, ys: number, yo: number): any
	return branded("UDim2", { xs, xo, ys, yo, X = { Scale = xs, Offset = xo }, Y = { Scale = ys, Offset = yo } })
end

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
		new = function(p, y, z)
			if type(p) == "number" then
				return cf(V3.new(p, y, z))
			end
			return cf(if type(p) == "table" then p else nil)
		end,
		lookAt = function(p)
			return cf(p)
		end,
		fromMatrix = function(p)
			return cf(p)
		end,
		Angles = angles,
	},
	Color3 = {
		fromRGB = function(r, g, b)
			return colour(r / 255, g / 255, b / 255)
		end,
		new = function(r, g, b)
			return colour(r, g, b)
		end,
	},
	UDim2 = {
		fromScale = function(x, y)
			return udim2(x, 0, y, 0)
		end,
		new = udim2,
	},
	Rect = {
		new = function(x0, y0, x1, y1)
			return branded("Rect", { Min = { X = x0, Y = y0 }, Max = { X = x1, Y = y1 } })
		end,
	},
	NumberRange = {
		new = function(a, b)
			return branded("NumberRange", { Min = a, Max = if b ~= nil then b else a })
		end,
	},
	NumberSequence = {
		new = function(first, last)
			return branded("NumberSequence", { Keypoints = keypoints(first, last, numberPoint) })
		end,
	},
	NumberSequenceKeypoint = {
		new = numberPoint,
	},
	ColorSequence = {
		new = function(first, last)
			return branded("ColorSequence", { Color = first, Keypoints = keypoints(first, last, colourPoint) })
		end,
	},
	Vector2 = {
		new = function(x, y)
			return branded("Vector2", { X = x, Y = y })
		end,
	},
	Font = {
		new = function(family, weight)
			return branded("Font", { Family = family, Weight = weight, Style = ENUM.FontStyle.Normal })
		end,
	},
	RaycastParams = {
		new = function()
			return {}
		end,
	},
	Random = Mock.Random,
	typeof = function(v: any): string
		local meta = if type(v) == "table" then getmetatable(v) else nil
		local brand = if type(meta) == "table" then rawget(meta, BRAND) else nil
		return if brand ~= nil then brand else typeof(v)
	end,
	Enum = ENUM,
	task = {
		wait = function()
			Mock.waits += 1
		end,
	},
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
	local function standIn(m: any): boolean
		return type(m) == "table" and getmetatable(m) == Inst
	end
	-- what script.Parent answers as an Instance: the modules that are stand-in Instances, as its children
	local folder = {
		FindFirstChild = function(_, child: string): any
			local m = modules[child]
			return if standIn(m) then m else nil
		end,
		GetFullName = function(): string
			return `{name}'s parent`
		end,
	}
	local parent
	parent = setmetatable({}, {
		__index = function(_, k)
			if k == "Parent" then
				return parent
			end
			local method = folder[k]
			if method ~= nil then
				return method
			end
			local m = modules[k]
			if standIn(m) then
				return m
			end
			return if m ~= nil then k else nil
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
		return { "Material", colour(0, 0, 0) }
	end,
})

function Mock.seoulKit(kitSrc: string): any
	return { Kit = Mock.kit(kitSrc), Finish = Finish }
end

return Mock
