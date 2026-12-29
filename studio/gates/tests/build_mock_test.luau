-- Offline smoke build of the whole Building (Build.building) and of the vertical slice (Build.slice) on a mock of the
-- Roblox API: plain stand-ins for Instance, Vector2, Vector3, CFrame, Color3, Enum, Random and the services, with
-- SubtractAsync returning a stand-in union and task.wait returning at once. It catches a constructor's runtime error
-- (a nil finish or detail, a missing argument, a NaN or negative size) before a Studio build, and counts what the
-- build makes. It doesn't check CSG results, collisions, z-fighting or how anything looks: that is the Studio build's.
-- The luau CLI has no file IO and the kit's sources outgrow the command line, so a driver bundles them with this file:
-- run from the repo root:
--   python3 studio/gates/tests/build_mock_test.py
-- (the driver passes the sources of studio/build/*.luau, studio/build/Build/*.luau, studio/npc/ClubSpots.luau,
-- SeatGroups.luau, Claims.luau and HostRules.luau, ReplicatedStorage.DalbitFood's FoodModels and FoodTone,
-- ServerScriptService.DalbitBars' BarRules and BarModels, studio/context/*.luau and the park page's stand-in
-- studio/context/tests/skygatepark_fixture.luau, keyed by their paths under
-- studio/build, as this chunk's argument). Prints the totals (parts, lights, shadowed lights), the parts per system
-- folder and per zone and Props folder, the audio instances by class, the lights and shadowed lights per light name,
-- the communal counter's grill sections, the tablet places' seats, their tablets' facing and clearance, the champagne
-- towers' clearance and where a drink lays at the bars' seats, the context build's floor 181 storey and the park's sound,
-- and Build.slice's;
-- errors on any constructor failure.
-- A second chunk argument, EXTRA = { harness = <Luau source>, gate = <Luau source> }, makes the run stop once the
-- Building is built and hand the mock to the harness instead (joints_mock_test.py's): the harness chunk gets the mock's
-- context table (root, methods, env, requireModule, kit, BASEPART, Enum) and the gate source, and its return value is
-- this chunk's. A harness that needs no built Building sets EXTRA.build = false: the mock then skips Build.building and
-- hands over an empty root.
local SOURCES, EXTRA = ...

-- ---------------------------------------------------------------- Vector3
local V3 = {}
V3.__index = function(v, k)
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		return V3.new(v.X / m, v.Y / m, v.Z / m)
	end
	return rawget(V3, k)
end
function V3.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, __kind = "Vector3" }, V3)
end
V3.__add = function(a, b)
	return V3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V3.__sub = function(a, b)
	return V3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V3.__unm = function(a)
	return V3.new(-a.X, -a.Y, -a.Z)
end
V3.__mul = function(a, b)
	if type(a) == "number" then
		a, b = b, a
	end
	if type(b) == "number" then
		return V3.new(a.X * b, a.Y * b, a.Z * b)
	end
	return V3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3.__div = function(a, b)
	return V3.new(a.X / b, a.Y / b, a.Z / b)
end
function V3.Dot(a, b)
	return a.X * b.X + a.Y * b.Y + a.Z * b.Z
end
function V3.Cross(a, b)
	return V3.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
end
function V3.Min(a, b)
	return V3.new(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z))
end
function V3.Max(a, b)
	return V3.new(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z))
end
function V3.Abs(a)
	return V3.new(math.abs(a.X), math.abs(a.Y), math.abs(a.Z))
end
local V2 = {}
V2.__index = function(v, k)
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y)
	elseif k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y)
		return setmetatable({ X = v.X / m, Y = v.Y / m, __kind = "Vector2" }, V2)
	end
	return nil
end
local function v2(x, y)
	return setmetatable({ X = x or 0, Y = y or 0, __kind = "Vector2" }, V2)
end
V2.__add = function(a, b) return v2(a.X + b.X, a.Y + b.Y) end
V2.__sub = function(a, b) return v2(a.X - b.X, a.Y - b.Y) end
V2.__mul = function(a, b) if type(a) == "number" then a, b = b, a end return v2(a.X * b, a.Y * b) end
V2.__div = function(a, b) return v2(a.X / b, a.Y / b) end
local Vector2 = { new = v2 }
local Vector3 = {
	new = V3.new,
	xAxis = V3.new(1, 0, 0),
	yAxis = V3.new(0, 1, 0),
	zAxis = V3.new(0, 0, 1),
	zero = V3.new(0, 0, 0),
	one = V3.new(1, 1, 1),
}

-- ---------------------------------------------------------------- CFrame (rotation as columns rx, ry, rz)
local CF = {}
local function cf(p, rx, ry, rz)
	return setmetatable({ p = p, rx = rx, ry = ry, rz = rz, __kind = "CFrame" }, CF)
end
CF.__index = function(c, k)
	if k == "Position" then
		return c.p
	elseif k == "X" then
		return c.p.X
	elseif k == "Y" then
		return c.p.Y
	elseif k == "Z" then
		return c.p.Z
	elseif k == "RightVector" then
		return c.rx
	elseif k == "UpVector" then
		return c.ry
	elseif k == "LookVector" then
		return -c.rz
	elseif k == "XVector" then
		return c.rx
	elseif k == "YVector" then
		return c.ry
	elseif k == "ZVector" then
		return c.rz
	end
	return rawget(CF, k)
end
local function rot(c, v)
	return c.rx * v.X + c.ry * v.Y + c.rz * v.Z
end
CF.__mul = function(a, b)
	if getmetatable(b) == V3 then
		return a.p + rot(a, b)
	end
	return cf(a.p + rot(a, b.p), rot(a, b.rx), rot(a, b.ry), rot(a, b.rz))
end
CF.__add = function(a, v)
	return cf(a.p + v, a.rx, a.ry, a.rz)
end
CF.__sub = function(a, v)
	return cf(a.p - v, a.rx, a.ry, a.rz)
end
function CF.Inverse(c)
	-- transpose
	local rx = V3.new(c.rx.X, c.ry.X, c.rz.X)
	local ry = V3.new(c.rx.Y, c.ry.Y, c.rz.Y)
	local rz = V3.new(c.rx.Z, c.ry.Z, c.rz.Z)
	local inv = cf(V3.new(0, 0, 0), rx, ry, rz)
	inv.p = -rot(inv, c.p)
	return inv
end
function CF.ToObjectSpace(a, b)
	return CF.Inverse(a) * b
end
function CF.ToWorldSpace(a, b)
	return a * b
end
function CF.PointToWorldSpace(a, v)
	return a * v
end
function CF.PointToObjectSpace(a, v)
	return CF.Inverse(a) * v
end
-- a direction turned by the frame's rotation alone (no translation), and back
function CF.VectorToWorldSpace(a, v)
	return rot(a, v)
end
function CF.VectorToObjectSpace(a, v)
	return rot(CF.Inverse(a), v)
end
function CF.GetComponents(c)
	return c.p.X, c.p.Y, c.p.Z, c.rx.X, c.ry.X, c.rz.X, c.rx.Y, c.ry.Y, c.rz.Y, c.rx.Z, c.ry.Z, c.rz.Z
end
local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local CFrame = {}
function CFrame.new(a, b, c, ...)
	if a == nil then
		return cf(V3.new(0, 0, 0), X, Y, Z)
	elseif type(a) == "number" then
		return cf(V3.new(a, b, c), X, Y, Z)
	end
	return cf(a, X, Y, Z)
end
local function rx(t)
	return cf(V3.new(0, 0, 0), X, V3.new(0, math.cos(t), math.sin(t)), V3.new(0, -math.sin(t), math.cos(t)))
end
local function ry(t)
	return cf(V3.new(0, 0, 0), V3.new(math.cos(t), 0, -math.sin(t)), Y, V3.new(math.sin(t), 0, math.cos(t)))
end
local function rz(t)
	return cf(V3.new(0, 0, 0), V3.new(math.cos(t), math.sin(t), 0), V3.new(-math.sin(t), math.cos(t), 0), Z)
end
function CFrame.Angles(a, b, c)
	return rx(a) * ry(b) * rz(c)
end
CFrame.fromEulerAnglesXYZ = CFrame.Angles
function CFrame.fromAxisAngle(axis, t)
	-- only used rarely; approximate via Rodrigues
	local u = axis.Unit
	local c, s = math.cos(t), math.sin(t)
	local function R(v)
		return v * c + u:Cross(v) * s + u * (u:Dot(v) * (1 - c))
	end
	return cf(V3.new(0, 0, 0), R(X), R(Y), R(Z))
end
function CFrame.lookAt(at, target, up)
	up = up or Y
	local look = (target - at).Unit
	local right = look:Cross(up).Unit
	local u = right:Cross(look)
	return cf(at, right, u, -look)
end
function CFrame.fromMatrix(pos, vx, vy, vz)
	vz = vz or vx:Cross(vy)
	return cf(pos, vx, vy, vz)
end
CFrame.identity = CFrame.new()

-- ---------------------------------------------------------------- Enum and Color3
-- Enum: every path is an enum item standing for itself; its Name is the last segment, as an EnumItem's (Enum.Material.Glass
-- is "Glass"), and tostring gives the whole path. Each path also answers :FromName(name), an enum's lookup by item name
-- (Enum.Material:FromName("Wood") is Enum.Material.Wood): every non-empty string names an item, anything else is nil.
-- typeof gives "EnumItem" for every path (ENUM_ITEMS holds them).
local proxy
local ENUM_ITEMS = setmetatable({}, { __mode = "k" })
local function fromName(t, name)
	if type(name) ~= "string" or name == "" then
		return nil
	end
	return t[name]
end
function proxy(path)
	local item = setmetatable({ Name = string.match(path, "([^%.]+)$"), FromName = fromName }, {
		__index = function(t, k)
			local v = proxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
		__tostring = function()
			return path
		end,
	})
	ENUM_ITEMS[item] = true
	return item
end
local Enum = proxy("Enum")
assert(Enum.Material:FromName("Wood") == Enum.Material.Wood and Enum.Material:FromName("") == nil, "mock: Enum FromName")
-- Color3 with Lerp, and ToHex ("rrggbb", lowercase, each channel rounded to 0..255 as Roblox does)
local Color3Methods = { __index = { ToHex = function(c)
	local function channel(v)
		return math.floor(math.clamp(v, 0, 1) * 255 + 0.5)
	end
	return string.format("%02x%02x%02x", channel(c.R), channel(c.G), channel(c.B))
end, Lerp = function(a, b, t)
	return setmetatable({ R = a.R + (b.R - a.R) * t, G = a.G + (b.G - a.G) * t, B = a.B + (b.B - a.B) * t,
		__kind = "Color3" }, getmetatable(a))
end } }
local Color3 = {
	new = function(r, g, b)
		return setmetatable({ R = r, G = g, B = b, __kind = "Color3" }, Color3Methods)
	end,
	fromRGB = function(r, g, b)
		return setmetatable({ R = r / 255, G = g / 255, B = b / 255, __kind = "Color3" }, Color3Methods)
	end,
}

-- ---------------------------------------------------------------- Instances
local BASEPART = { Part = true, Seat = true, WedgePart = true, UnionOperation = true, SpawnLocation = true,
	CornerWedgePart = true, TrussPart = true, VehicleSeat = true, MeshPart = true }
local LIGHT = { SpotLight = true, PointLight = true, SurfaceLight = true }
local SCRIPTS = { Script = true, LocalScript = true, ModuleScript = true }
local Inst = {}
local methods = {}
local created = 0
local function new(className)
	created += 1
	local o = { ClassName = className, Name = className, __children = {}, __attr = {}, __props = {}, __tags = {} }
	return setmetatable(o, Inst)
end
Inst.__index = function(o, k)
	local m = methods[k]
	if m then
		return m
	end
	local props = rawget(o, "__props")
	local v = props[k]
	if v ~= nil then
		return v
	end
	if k == "Parent" then
		return nil
	end
	for _, c in rawget(o, "__children") do
		if c.Name == k then
			return c
		end
	end
	if k == "CFrame" then
		return CFrame.new()
	elseif k == "Size" then
		return V3.new(1, 1, 1)
	elseif k == "Position" then
		local c = props.CFrame
		return c and c.p or V3.new(0, 0, 0)
	elseif k == "Anchored" or k == "Locked" or k == "Enabled" or k == "Disabled" then
		return false
	elseif k == "Shape" and methods.IsA(o, "Part") then -- Part, Seat and SpawnLocation have a Shape
		return Enum.PartType.Block
	elseif k == "Material" and BASEPART[o.ClassName] then
		return Enum.Material.Plastic
	elseif k == "Color" and BASEPART[o.ClassName] then
		return Color3.fromRGB(163, 162, 165) -- Medium stone grey, a new part's color
	elseif k == "Transparency" or k == "Reflectance" then
		return 0
	elseif k == "CanCollide" or k == "CanTouch" or k == "CastShadow" or k == "Shadows" then
		return true
	end
	if BASEPART[o.ClassName] or o.ClassName == "Model" or o.ClassName == "Folder" then
		error("mock: " .. o.ClassName .. " " .. o.Name .. " has no child or property " .. tostring(k), 2)
	end
	return nil
end
Inst.__newindex = function(o, k, v)
	if k == "Parent" then
		local old = o.__props.Parent
		if old then
			for i, c in old.__children do
				if c == o then
					table.remove(old.__children, i)
					break
				end
			end
		end
		o.__props.Parent = v
		if v ~= nil then
			assert(getmetatable(v) == Inst, "mock: Parent must be an Instance")
			table.insert(v.__children, o)
		end
		return
	end
	if k == "Size" and BASEPART[o.ClassName] then
		assert(v.X >= 0 and v.Y >= 0 and v.Z >= 0, "mock: negative Size on " .. o.Name)
		assert(v.X == v.X and v.Y == v.Y and v.Z == v.Z, "mock: NaN Size on " .. o.Name)
	end
	if k == "CFrame" then
		assert(v.p.X == v.p.X and v.p.Y == v.p.Y and v.p.Z == v.p.Z, "mock: NaN CFrame on " .. o.Name)
	end
	o.__props[k] = v
end
Inst.__tostring = function(o)
	return o.Name
end
function methods.GetChildren(o)
	return table.clone(o.__children)
end
function methods.GetDescendants(o)
	local out = {}
	local function walk(x)
		for _, c in x.__children do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(o)
	return out
end
function methods.FindFirstChild(o, name, recursive)
	for _, c in o.__children do
		if c.Name == name then
			return c
		end
	end
	if recursive then
		for _, c in o.__children do
			local f = methods.FindFirstChild(c, name, true)
			if f then
				return f
			end
		end
	end
	return nil
end
function methods.WaitForChild(o, name)
	return assert(methods.FindFirstChild(o, name), "mock: WaitForChild " .. name)
end
function methods.FindFirstChildOfClass(o, cls)
	for _, c in o.__children do
		if c.ClassName == cls then
			return c
		end
	end
	return nil
end
function methods.FindFirstChildWhichIsA(o, cls)
	for _, c in o.__children do
		if methods.IsA(c, cls) then
			return c
		end
	end
	return nil
end
function methods.IsA(o, cls)
	if cls == o.ClassName or cls == "Instance" then
		return true
	end
	if cls == "BasePart" or cls == "PVInstance" then
		return BASEPART[o.ClassName] == true or (cls == "PVInstance" and o.ClassName == "Model")
	end
	if cls == "Part" then
		return o.ClassName == "Seat" or o.ClassName == "SpawnLocation"
	end
	if cls == "Light" then
		return LIGHT[o.ClassName] == true
	end
	if cls == "LuaSourceContainer" or cls == "BaseScript" then
		return SCRIPTS[o.ClassName] == true
	end
	return false
end
function methods.SetAttribute(o, k, v)
	o.__attr[k] = v
end
function methods.GetAttribute(o, k)
	return o.__attr[k]
end
function methods.GetAttributes(o)
	return table.clone(o.__attr)
end
function methods.AddTag(o, t)
	o.__tags[t] = true
end
function methods.HasTag(o, t)
	return o.__tags[t] == true
end
function methods.GetTags(o)
	local out = {}
	for t in o.__tags do
		table.insert(out, t)
	end
	return out
end
function methods.Destroy(o)
	o.Parent = nil
	o.__destroyed = true
end
function methods.ClearAllChildren(o)
	for _, c in table.clone(o.__children) do
		c.Parent = nil
	end
end
function methods.GetFullName(o)
	local p = o.__props.Parent
	return p and (methods.GetFullName(p) .. "." .. o.Name) or o.Name
end
function methods.Clone(o)
	local c = new(o.ClassName)
	c.Name = o.Name
	for k, v in o.__props do
		if k ~= "Parent" then
			c.__props[k] = v
		end
	end
	for k, v in o.__attr do
		c.__attr[k] = v
	end
	rawset(c, "__source", rawget(o, "__source"))
	for _, ch in o.__children do
		local cc = methods.Clone(ch)
		cc.Parent = c
	end
	return c
end
local function solidProxy(o, cutters)
	for _, c in cutters do
		assert(BASEPART[c.ClassName], "mock: cutter is not a part")
	end
	local u = new("UnionOperation")
	u.Name = o.Name
	u.CFrame = o.CFrame
	u.Size = o.Size
	return u
end
function methods.SubtractAsync(o, cutters)
	assert(o.__props.Parent ~= nil, "mock: SubtractAsync needs the base in the DataModel")
	return solidProxy(o, cutters)
end
function methods.UnionAsync(o, others, operands, options)
	-- GeometryService also accepts detached inputs. Proxy geometry follows the first part,
	-- just as it does for SubtractAsync. Split outputs need a real CSG engine.
	if o.ClassName == "GeometryService" then
		assert(options.SplitApart == false, "mock: only a single union is supported")
		assert(BASEPART[others.ClassName], "mock: union base is not a part")
		return { solidProxy(others, operands) }
	end
	return methods.SubtractAsync(o, others)
end
-- a Model's pivot is its PrimaryPart's CFrame, else its WorldPivot (as Roblox's, PivotOffset aside); else the CFrame
function methods.GetPivot(o)
	local props = o.__props
	if o.ClassName == "Model" then
		if props.PrimaryPart ~= nil then
			return props.PrimaryPart.CFrame
		elseif props.WorldPivot ~= nil then
			return props.WorldPivot
		end
	end
	return props.CFrame or CFrame.new()
end
function methods.PivotTo(o, c)
	if o.ClassName ~= "Model" then
		o.CFrame = c
		return
	end
	local delta = c * methods.GetPivot(o):Inverse()
	for _, child in methods.GetDescendants(o) do
		if BASEPART[child.ClassName] then
			child.CFrame = delta * child.CFrame
		elseif child.ClassName == "Model" and child.__props.WorldPivot ~= nil then
			child.WorldPivot = delta * child.WorldPivot
		end
	end
	o.WorldPivot = c
end
function methods.GetBoundingBox(o)
	return CFrame.new(), V3.new(1, 1, 1)
end
function methods.GetPropertyChangedSignal()
	return { Connect = function() end }
end

local Instance = { new = function(cls, parent)
	local o = new(cls)
	if parent then
		o.Parent = parent
	end
	return o
end }

local services = {}
local game = new("DataModel")
game.Name = "game"
function methods.GetService(o, name)
	if not services[name] then
		local s = new(name)
		s.Name = name
		s.Parent = game
		services[name] = s
	end
	return services[name]
end
local workspace = methods.GetService(game, "Workspace")

local function ctor(kind)
	return { new = function(...)
		return { __kind = kind, ... }
	end, fromRGB = function(r, g, b)
		return { R = r / 255, G = g / 255, B = b / 255, __kind = "Color3" }
	end, fromScale = function(...)
		return { __kind = kind, ... }
	end, fromOffset = function(...)
		return { __kind = kind, ... }
	end }
end

local function typeOf(v)
	if type(v) == "table" then
		if getmetatable(v) == Inst then
			return "Instance"
		end
		if ENUM_ITEMS[v] then
			return "EnumItem"
		end
		if v.__kind then
			return v.__kind
		end
	end
	return type(v)
end

-- ---------------------------------------------------------------- module loading
local env
local cache = {}
-- a string require resolves as Roblox's does, relative to the requiring ModuleScript: "./X" is a child X of its Parent,
-- each ".." steps up one Parent, segments split on "/"
local function resolvePath(path, from)
	assert(from ~= nil, "mock: string require \"" .. path .. "\" needs a requiring module")
	local node = from.Parent
	for seg in string.gmatch(path, "[^/]+") do
		if seg == ".." then
			node = node.Parent
		elseif seg ~= "." then
			node = methods.FindFirstChild(node, seg)
		end
		assert(node ~= nil, "mock: require \"" .. path .. "\" from " .. from.Name .. ": no " .. seg)
	end
	return node
end
local function requireModule(ms, from)
	if type(ms) == "string" then
		ms = resolvePath(ms, from)
	end
	assert(getmetatable(ms) == Inst and ms.ClassName == "ModuleScript", "mock: require of a non-module " .. tostring(ms))
	if cache[ms] ~= nil then
		return cache[ms]
	end
	local src = assert(rawget(ms, "__source"), "mock: no source for " .. ms.Name)
	local f = assert(loadstring(src, ms.Name))
	local e = setmetatable({ script = ms, require = function(target)
		return requireModule(target, ms)
	end }, { __index = env })
	setfenv(f, e)
	local r = f()
	cache[ms] = r
	return r
end
env = setmetatable({
	Vector3 = Vector3, CFrame = CFrame, Instance = Instance, Enum = Enum, game = game, workspace = workspace,
	Color3 = Color3, UDim2 = ctor("UDim2"), UDim = ctor("UDim"), NumberRange = ctor("NumberRange"),
	NumberSequence = ctor("NumberSequence"), ColorSequence = ctor("ColorSequence"),
	NumberSequenceKeypoint = ctor("NumberSequenceKeypoint"), ColorSequenceKeypoint = ctor("ColorSequenceKeypoint"),
	TweenInfo = ctor("TweenInfo"), Rect = ctor("Rect"), Vector2 = Vector2, BrickColor = ctor("BrickColor"),
	PhysicalProperties = ctor("PhysicalProperties"),
	task = { wait = function() end, spawn = function(f, ...) f(...) end, defer = function() end, delay = function() end },
	Random = { new = function(seed)
		local x = (seed or 1) % 2147483647
		if x <= 0 then x += 2147483646 end
		local function step()
			x = (x * 16807) % 2147483647
			return x
		end
		return {
			NextInteger = function(_, a, b) return a + step() % (b - a + 1) end,
			NextNumber = function(_, a, b) a = a or 0; b = b or 1; return a + (b - a) * step() / 2147483647 end,
		}
	end },
	typeof = typeOf, require = requireModule, tick = os.clock, time = os.clock,
	-- Font.new(family: string, weight: Enum.FontWeight?, style: Enum.FontStyle?), as the pinned Roblox definitions
	-- (tools/luau/globalTypes.None.d.luau) declare it: a wrong argument count or kind errors as Roblox's does
	Font = { new = function(...)
		local family, weight, style = ...
		assert(select("#", ...) <= 3, "mock: Font.new takes (family, weight?, style?)")
		assert(type(family) == "string", "mock: Font.new's family is a string")
		assert(weight == nil or tostring(weight):find("^Enum%.FontWeight%."), "mock: Font.new's weight is an Enum.FontWeight")
		assert(style == nil or tostring(style):find("^Enum%.FontStyle%."), "mock: Font.new's style is an Enum.FontStyle")
		return { Family = family, Weight = weight, Style = style }
	end },
	warn = function(...) end,
}, { __index = _G })

-- the kit: ServerStorage.DalbitBuild with Plan, Kit, Snapshot, the other *.luau beside them (generated plans such as
-- MoonPlan) and Build (Build/init.luau), the Build module's children from Build/*.luau (ModuleScripts, and Scripts for
-- the .server and .client templates, which are cloned, never run)
local ss = methods.GetService(game, "ServerStorage")
local kit = new("Folder")
kit.Name = "DalbitBuild"
kit.Parent = ss
local function module(name, path, parent, cls)
	local m = new(cls or "ModuleScript")
	m.Name = name
	rawset(m, "__source", assert(SOURCES[path], "build_mock_test: no source for " .. path))
	m.Parent = parent
	return m
end
module("Plan", "Plan.luau", kit)
module("Kit", "Kit.luau", kit)
module("Snapshot", "Snapshot.luau", kit)
local build = module("Build", "Build/init.luau", kit)
local paths = {}
for path in SOURCES do
	table.insert(paths, path)
end
table.sort(paths)
for _, path in paths do
	local base = string.match(path, "^(%w+)%.luau$")
	if base and base ~= "Plan" and base ~= "Kit" and base ~= "Snapshot" then
		module(base, path, kit)
	end
end
for _, path in paths do
	local base, kind = string.match(path, "^Build/([%w]+)%.?(%a*)%.luau$")
	if base and base ~= "init" then
		module(base, path, build, (kind == "server" or kind == "client") and "Script" or "ModuleScript")
	end
end

-- the NPCs' seat grouping the Build reads for the communal counter's grill sections: ServerScriptService.DalbitNpcs's
-- SeatGroups beside its Claims
local npcs = new("Folder")
npcs.Name = "DalbitNpcs"
npcs.Parent = methods.GetService(game, "ServerScriptService")
module("Claims", "../npc/Claims.luau", npcs)
module("HostRules", "../npc/HostRules.luau", npcs)
module("SeatOrder", "../npc/SeatOrder.luau", npcs)
module("SeatBench", "../npc/SeatBench.luau", npcs)
local seatGroups = module("SeatGroups", "../npc/SeatGroups.luau", npcs)

-- ---------------------------------------------------------------- the build and its counts
local Build = requireModule(build)
local failures = {}
local function count(f)
	local parts, lights, shadowed = 0, 0, 0
	for _, d in methods.GetDescendants(f) do
		if BASEPART[d.ClassName] then
			parts += 1
		elseif LIGHT[d.ClassName] then
			lights += 1
			if d.Shadows then
				shadowed += 1
			end
		end
	end
	return parts, lights, shadowed
end

local root = new("Folder")
root.Name = "Building"
-- the construction checks below read world space as construction space, so their run stands on Kit.Site (Kit.world's
-- mapping) to its end; on_frame proves the build on Kit.Building is exactly F times that one. A harness (EXTRA) gets
-- Kit.Building's
if not EXTRA then
	local siteKit = requireModule(methods.FindFirstChild(kit, "Kit"))
	siteKit.Building = siteKit.Site
end
local ok, err = true, nil
if not EXTRA or EXTRA.build ~= false then
	ok, err = xpcall(Build.building, debug.traceback, root)
end
if not ok then
	table.insert(failures, "Build.building: " .. tostring(err))
end
if EXTRA then
	if #failures > 0 then
		error("FAILED: " .. table.concat(failures, "\n"))
	end
	local harness = assert(loadstring(EXTRA.harness, "harness"))
	setfenv(harness, setmetatable({}, { __index = env }))
	return harness({ root = root, methods = methods, env = env, requireModule = requireModule, kit = kit,
		BASEPART = BASEPART, Enum = Enum }, EXTRA.gate)
end
local parts, lights, shadowed = count(root)
print(string.format("Building%s: %d parts, %d lights, %d shadowed", ok and "" or " (incomplete)", parts, lights,
	shadowed))
-- per system folder, then per zone folder in it, then each zone's Props folder
for _, system in methods.GetChildren(root) do
	local p, l, s = count(system)
	print(string.format("  %-28s %6d parts %4d lights %4d shadowed", system.Name, p, l, s))
	for _, zone in methods.GetChildren(system) do
		if zone.ClassName == "Folder" then
			local zp, zl, zs = count(zone)
			print(string.format("    %-26s %6d parts %4d lights %4d shadowed", system.Name .. "/" .. zone.Name, zp, zl, zs))
			local props = methods.FindFirstChild(zone, "Props")
			if props and props.ClassName == "Folder" then
				print(string.format("    %-26s %6d parts", system.Name .. "/" .. zone.Name .. "/Props", (count(props))))
			end
		end
	end
end
-- audio instances by class (Systems.Sound, Build.sizzle and the swing doors)
local AUDIO = { "AudioPlayer", "AudioEmitter", "AudioFader", "AudioFilter", "Wire" }
local audio = {}
for _, d in methods.GetDescendants(root) do
	audio[d.ClassName] = (audio[d.ClassName] or 0) + 1
end
local audioLine = {}
for _, class in AUDIO do
	table.insert(audioLine, string.format("%d %s", audio[class] or 0, class))
end
print("Audio: " .. table.concat(audioLine, ", "))
-- lights per name (Kit.Light's kind)
local byName, names = {}, {}
for _, d in methods.GetDescendants(root) do
	if LIGHT[d.ClassName] then
		local b = byName[d.Name]
		if not b then
			b = { 0, 0 }
			byName[d.Name] = b
			table.insert(names, d.Name)
		end
		b[1] += 1
		if d.Shadows then
			b[2] += 1
		end
	end
end
-- the audio graph's instances per class (every Audio class and Wire, from the counts above)
local audioNames = {}
for class in audio do
	if string.match(class, "^Audio") or class == "Wire" then
		table.insert(audioNames, class)
	end
end
table.sort(audioNames)
print("Audio by class:")
for _, n in audioNames do
	print(string.format("  %-28s %4d", n, audio[n]))
end
table.sort(names)
print("Lights by name:")
for _, n in names do
	print(string.format("  %-28s %4d lights %4d shadowed", n, byName[n][1], byName[n][2]))
end

-- the dance pit's dancing spots (ClubSpots, as ClubLife and Life make them) stand on the built pit floor: each at the
-- top of the DancePit's Floor and inside it, so a walk's goal there is a floor point, not one inside the slab
local Plan = requireModule(methods.FindFirstChild(kit, "Plan"))
local Kit = requireModule(methods.FindFirstChild(kit, "Kit"))
local ClubSpots = requireModule(module("ClubSpots", "../npc/ClubSpots.luau", new("Folder")))
local pitFloor
for _, d in methods.GetDescendants(root) do
	if d.Name == "DancePit" then
		pitFloor = methods.FindFirstChild(d, "Floor")
		break
	end
end
if not pitFloor then
	table.insert(failures, "pit spots: no DancePit Floor in the Building")
else
	local c, s = pitFloor.CFrame.Position, pitFloor.Size
	local top = c.Y + s.Y / 2
	local spots = ClubSpots.spots(Plan, Kit.world, Kit.ClubLife)
	local bad = 0
	for _, p in spots do
		if math.abs(p.Y - top) > 1e-6 or math.abs(p.X - c.X) > s.X / 2 or math.abs(p.Z - c.Z) > s.Z / 2 then
			bad += 1
		end
	end
	print(string.format("Pit spots: %d on the pit floor's top (%.2f), %d off it", #spots - bad, top, bad))
	if bad > 0 or #spots == 0 then
		table.insert(failures, string.format("pit spots: %d of %d off the pit floor's top", bad, #spots))
	end
end

-- the communal trench's grill sections (6b1, brief 22 item 7; Kit.Grills): one invisible grill Part (no collisions,
-- touches or queries) per NPC seat group at the counter (SeatGroups.rows over the built Stools_ rows, as
-- SeatGroups.scan groups them), keyed west to east, its top the grate's; its Seats folder that group's Seats, so every
-- communal Seat is in exactly one section; its TabletAt a CFrame in its span, south of the trench; every SettingOf in
-- the zone names a section, each section having some; and every part of the zone's props carries one
do
	local G = Kit.Grills
	local SeatGroups = requireModule(seatGroups)
	local zone = methods.FindFirstChild(methods.FindFirstChild(root, "Lower"), "Communal")
	local function fail(what)
		table.insert(failures, "communal grills: " .. what)
	end
	local grills, byKey, rows, grateTop = {}, {}, {}, nil
	for _, d in methods.GetDescendants(zone) do
		if methods.HasTag(d, G.Tag) then
			table.insert(grills, d)
			local key = d:GetAttribute(G.Key)
			if byKey[key] then
				fail("key " .. tostring(key) .. " twice")
			end
			byKey[key] = d
		elseif d.Name == "GrateBar" then
			grateTop = d.CFrame.Y + d.Size.Y / 2
		end
	end
	for _, c in methods.GetChildren(zone) do
		if string.match(c.Name, "^Stools_") then
			table.insert(rows, c)
		end
	end
	table.sort(rows, function(a, b)
		return a.Name < b.Name
	end)
	local positions, seatsOf, inGrill = {}, {}, {}
	for r, row in rows do
		positions[r], seatsOf[r] = {}, {}
		for _, d in methods.GetDescendants(row) do
			if d.ClassName == "Seat" then
				table.insert(seatsOf[r], d)
				table.insert(positions[r], d.Position.X)
				inGrill[d] = 0
			end
		end
	end
	local groups = SeatGroups.rows(positions, Kit.Npc.CommunalRun)
	if #grills ~= #groups or #groups == 0 then
		fail(string.format("%d grills for %d seat groups", #grills, #groups))
	end
	for k, group in groups do
		local grill = byKey[G.Communal.Key .. k]
		if not grill then
			fail("no grill " .. G.Communal.Key .. k)
			continue
		end
		local want, got = {}, 0
		for _, ri in group do
			want[seatsOf[ri[1]][ri[2]]] = true
		end
		local ref = methods.FindFirstChild(grill, G.Seats)
		for _, v in (ref and ref.Value and methods.GetChildren(ref.Value) or {}) do
			got += 1
			if not want[v.Value] then
				fail(grill.Name .. " holds a seat outside its group")
			end
			inGrill[v.Value] = (inGrill[v.Value] or 0) + 1
		end
		if got ~= #group then
			fail(string.format("%s holds %d seats, its group %d", grill.Name, got, #group))
		end
		if grill.Transparency ~= 1 or grill.CanCollide or grill.CanTouch or grill.CanQuery ~= false
			or not grill.Anchored or grill:GetAttribute(G.Size) ~= G.Communal.Size then
			fail(grill.Name .. " is not an anchored invisible trench grill without collisions, touches or queries")
		end
		local top = grill.CFrame.Y + grill.Size.Y / 2
		if not grateTop or math.abs(top - grateTop) > 1e-6 then
			fail(string.format("%s's top %.3f, the grate's %s", grill.Name, top, tostring(grateTop)))
		end
		local at = grill:GetAttribute(G.TabletAt)
		local c, h = grill.CFrame.Position, grill.Size / 2
		if typeOf(at) ~= "CFrame" or math.abs(at.X - c.X) > h.X or at.Z <= c.Z + h.Z then
			fail(grill.Name .. "'s TabletAt is not a CFrame in its span south of the trench")
		end
	end
	local seats = 0
	for seat, n in inGrill do
		seats += 1
		if n ~= 1 then
			fail(string.format("%s in %d grills", seat:GetFullName(), n))
		end
	end
	local settings, pieces = {}, 0
	for _, d in methods.GetDescendants(zone) do
		local key = d:GetAttribute(G.SettingOf)
		if key ~= nil then
			pieces += 1
			settings[key] = (settings[key] or 0) + 1
			if not byKey[key] then
				fail(d.Name .. "'s SettingOf " .. tostring(key) .. " names no grill")
			end
		end
	end
	for key in byKey do
		if not settings[key] then
			fail(key .. " has no empty setting")
		end
	end
	local props = methods.FindFirstChild(zone, "Props")
	for _, d in (props and methods.GetDescendants(props) or {}) do
		if BASEPART[d.ClassName] and d:GetAttribute(G.SettingOf) == nil then
			fail(d.Name .. " in the Props has no SettingOf")
		end
	end
	print(string.format("Communal grills: %d sections over %d seats, %d setting pieces", #grills, seats, pieces))
end

-- the tablet places' seats (6b2, Build.placeSeats; brief 23 answer 11: each group its own TABLE): every group of the
-- lower bars (Kit.Bars.Places: every Seat of its zones) and of the cart (Kit.Cart.Home, its own stools in the terrace
-- zone, and each of Kit.Cart.Serves, the wind portal's loungers and the hall lounge): unique local
-- surfaces under each key, exactly one primary, a device only on a primary that already has one.
-- Each seat belongs to one local surface of its own group, with seats from
-- every zone. No Seat is named by two places, or by a place and a grill (a trench section's Seats, or a grill table's
-- model, Kit.Food.Table.Kinds). And the champagne tower's place on every VIP booth
local tabletPlaces = {} -- key -> { attachment, seats }: the facing check below reads them
do
	local TP, B = Kit.Food.Table, Kit.Bars
	local function fail(what)
		table.insert(failures, "tablet places: " .. what)
	end
	local function zoneOf(zone)
		local system, name = string.match(zone, "^(%w+)%.(%w+)$")
		return methods.FindFirstChild(methods.FindFirstChild(root, system), name)
	end
	local places = {}
	for _, bar in B.Places do
		for _, g in bar.groups do
			local sources = {}
			for _, z in g.zones do
				table.insert(sources, { zone = B.System .. "." .. z })
			end
			table.insert(
				places,
				{
					place = bar.place,
					key = g.key,
					name = g.name,
					tablet = g.tablet ~= false,
					sources = sources,
					assigned = g.clearAssigned,
				}
			)
		end
	end
	local C = Kit.Cart
	table.insert(places, { place = C.Place, key = C.Key, name = C.Name, tablet = true, sources = { C.Home } })
	for _, g in C.Serves do
		table.insert(places, { place = C.Place, key = g.key, name = g.name, tablet = false, sources = { g } })
	end
	-- every tagged place in the Building, by key
	local byKey = {}
	for _, d in methods.GetDescendants(root) do
		if d.ClassName == "Attachment" and methods.HasTag(d, TP.TabletPlaceTag) then
			local key = d:GetAttribute(TP.TabletPlaceKeyAttribute)
			byKey[key] = byKey[key] or {}
			table.insert(byKey[key], d)
		end
	end
	local counts, bySurface = {}, {}
	for _, pl in places do
		local found = byKey[pl.key] or {}
		local primary = nil
		for _, a in found do
			local id = a:GetAttribute(TP.SurfaceAttribute)
			assert(
				type(id) == "string" and #id <= Kit.Food.Menu.MaxKeyLength and not bySurface[id],
				pl.key .. ": missing, overlong or duplicate surface"
			)
			bySurface[id] = a
			if id == pl.key then
				primary = a
			end
			local tablet = pl.tablet and id == pl.key
			assert(
				a.Name == TP.TabletPlaceName
					and a:GetAttribute(TP.TabletPlaceAttribute) == pl.place
					and a:GetAttribute(TP.TabletPlaceTitleAttribute) == pl.name
					and a:GetAttribute(TP.ClassAttribute) == (if pl.assigned then TP.Class.Assigned else TP.Class.Open)
					and a:GetAttribute(TP.TabletPlaceTabletAttribute) == (if tablet then nil else false),
				id .. ": incorrect group, class or tablet"
			)
			local part, size = a.Parent, a:GetAttribute(TP.SurfaceSizeAttribute)
			local top = part.CFrame * a.CFrame * a:GetAttribute(TP.SurfaceFrameAttribute)
			if part:IsA("Seat") then
				assert(size.Magnitude == 0 and not tablet, id .. ": routing marker cannot hold food")
			else
				local round = part.Shape == Enum.PartType.Cylinder
				local height = if round then part.Size.X else part.Size.Y
				assert(
					math.abs(top.Position.Y - part.Position.Y - height / 2) < Kit.Detail.JOINT_TOL
						and top.UpVector.Y > 1 - Kit.Detail.JOINT_TOL
						and size.X > 0
						and size.Y == 0
						and size.Z > 0,
					id .. ": tilted, empty or off the top"
				)
			end
		end
		assert(primary, pl.key .. ": missing primary")
		local want, n, perZone = {}, 0, {}
		for _, src in pl.sources do
			local zf = zoneOf(src.zone)
			local k = 0
			for _, d in methods.GetDescendants(zf) do
				if d.ClassName == "Seat" then
					local holder = d
					local node = d.Parent
					while node and node ~= zf do
						if node.ClassName == "Model" then
							holder = node
						end
						node = node.Parent
					end
					if not src.holder or string.match(holder.Name, src.holder) then
						want[d], n, k = true, n + 1, k + 1
					end
				end
			end
			if k == 0 then
				fail(pl.key .. ": no seat in " .. src.zone .. (src.holder and " under " .. src.holder or ""))
			end
			table.insert(perZone, src.zone .. " " .. k)
		end
		local got, seen, seats = 0, {}, {}
		for _, a in found do
			local ref = methods.FindFirstChild(a, TP.TabletPlaceSeats)
			local refs = methods.GetChildren(ref.Value)
			assert(#refs > 0, pl.key .. ": empty anchor")
			for _, v in refs do
				got += 1
				if not want[v.Value] or seen[v.Value] then
					fail(pl.key .. " names a seat outside its zones, or one twice")
				end
				seen[v.Value] = a.Parent
				table.insert(seats, v.Value)
			end
		end
		if got ~= n then
			fail(string.format("%s names %d seats, its zones hold %d", pl.key, got, n))
		end
		-- Refresh a retained zone in place and verify stable physical IDs, seats and device pose.
		for _, src in pl.sources do
			Build.placeSeats(root, src.zone)
		end
		local fresh = 0
		for _, d in methods.GetDescendants(zoneOf(pl.sources[1].zone)) do
			if d.ClassName == "Attachment" and methods.HasTag(d, TP.TabletPlaceTag) then
				local id = d:GetAttribute(TP.SurfaceAttribute)
				local old = bySurface[id]
				assert(
					old
						and old.Parent == nil
						and old ~= d
						and (old.CFrame.Position - d.CFrame.Position).Magnitude < Kit.Detail.JOINT_TOL,
					id .. ": stale or moved anchor"
				)
				for _, v in methods.GetChildren(methods.FindFirstChild(d, TP.TabletPlaceSeats).Value) do
					assert(seen[v.Value] == d.Parent, id .. ": seat changed top")
					seen[v.Value] = nil
				end
				if id == pl.key then
					tabletPlaces[pl.key] = { attachment = d, seats = seats, tablet = pl.tablet }
				end
				fresh += 1
			end
		end
		assert(fresh == #found and next(seen) == nil, pl.key .. ": lost a seat or surface on refresh")
		counts[#counts + 1] =
			string.format("%s %q %d over %d surfaces (%s)", pl.key, pl.name, got, fresh, table.concat(perZone, ", "))
	end
	-- every Seat a grill or a place names, by how many name it
	local named = {}
	local function name(seat)
		named[seat] = (named[seat] or 0) + 1
	end
	for _, d in methods.GetDescendants(root) do
		if d.ClassName == "Attachment" and methods.HasTag(d, TP.TabletPlaceTag) then
			local ref = methods.FindFirstChild(d, TP.TabletPlaceSeats)
			for _, v in (ref and ref.Value and methods.GetChildren(ref.Value) or {}) do
				name(v.Value)
			end
		elseif methods.HasTag(d, Kit.Grills.Tag) then
			local ref = methods.FindFirstChild(d, Kit.Grills.Seats)
			for _, v in (ref and ref.Value and methods.GetChildren(ref.Value) or {}) do
				name(v.Value)
			end
		elseif d.ClassName == "Model" then
			for _, pattern in TP.Kinds do
				if string.match(d.Name, pattern) then
					for _, s in methods.GetDescendants(d) do
						if s.ClassName == "Seat" then
							name(s)
						end
					end
					break
				end
			end
		end
	end
	for seat, n in named do
		if n > 1 then
			fail(string.format("%s is named by %d grills or places", methods.GetFullName(seat), n))
		end
	end
	local towers = 0
	for _, x0 in Plan.VIP_BOOTH_X do
		local m = methods.FindFirstChild(methods.FindFirstChild(methods.FindFirstChild(root, B.System), "Eclipse"),
			"VipBooth_" .. x0)
		local at = m and methods.FindFirstChild(m, B.Tower.PlaceName, true)
		if at and at.ClassName == "Attachment" then
			towers += 1
		else
			fail("VipBooth_" .. x0 .. " has no " .. B.Tower.PlaceName)
		end
	end
	print(string.format("Tablet places: %s seats; %d tower places", table.concat(counts, "; "), towers))
end

-- the bare ledges' set-down anchors (interfaces.md C8, brief 70 item 6; Kit.setDowns): every ledge and rail on brief 22
-- item 44's list (ECLIPSE's pit ledges, wall ledges and column rings, the garden's lean rails, HWA's column-wrap and cross
-- ledges) carries its anchors on the top of each of its boards, and nothing else does (the window ledges with stools and
-- the nook's ledges carry none). Each anchor is an Attachment tagged Kit.Food.Table.SetDownTag with a unique key and a
-- flat Size, its Y up on the board's top face, its run no longer than Kit.Food.Table.SetDownSpan; the anchors on a board
-- tile its whole top. Prints the counts
do
	local TP = Kit.Food.Table
	local function fail(what)
		table.insert(failures, "set-downs: " .. what)
	end
	-- the float32 slack of the mock's sums (its own tolerance: no Kit value names it)
	local EPS = 1e-6
	-- the boards a bare ledge's chunk is built of, by the part's name, and the chunks' families (their Plan lists)
	local TOPS = { LedgeTop = true, RingTop = true, LeanLedge = true }
	local leanBuilt = 0
	for _, r in Plan.LEAN_RAILS do
		if not Kit.Room.Built or r[1] < Kit.Room.LeanRailEnd then
			leanBuilt += 1
		end
	end
	-- zTop: the plan height of the boards' tops (a leaning ledge's COUNTER_Z over the lower floor; the lean rail's
	-- BALUSTRADE_H over the main floor)
	local zLedge, zLean = Plan.Z_LOWER + Plan.COUNTER_Z, Plan.Z_MAIN + Plan.BALUSTRADE_H
	local families = {
		{ prefix = "PitLedge_", want = #Plan.PIT_LEDGES, zTop = zLedge },
		{ prefix = "WallLedge_", want = #Plan.CLUB_WALL_LEDGES, zTop = zLedge },
		{ prefix = "ColumnRing_", want = #Plan.CLUB_COL_RINGS, zTop = zLedge },
		{ prefix = "WrapLedge_", want = #Plan.COL_LEDGE_ARCS, zTop = zLedge },
		{ prefix = "CrossLedge_", want = #Plan.COL_CROSS_LEDGES, zTop = zLedge },
		{ prefix = "LeanRail_", want = leanBuilt, zTop = zLean },
	}
	local chunks, keys, anchors, onBoard, boards = {}, {}, 0, {}, {}
	for _, d in methods.GetDescendants(root) do
		if d.ClassName == "Attachment" and methods.HasTag(d, TP.SetDownTag) then
			anchors += 1
			local top = d.Parent
			local chunk = top.Parent
			local label = chunk.Name .. "/" .. top.Name
			chunks[chunk.Name] = true
			local family
			for _, fam in families do
				if string.sub(chunk.Name, 1, #fam.prefix) == fam.prefix then
					family = fam
				end
			end
			if family == nil then
				fail(label .. ": an anchor on a ledge that is not on item 44's list")
			end
			if d.Name ~= TP.SetDownName or not TOPS[top.Name] then
				fail(label .. ": the anchor's name or its board's is wrong")
			end
			local key, size = d:GetAttribute(TP.SetDownKeyAttribute), d:GetAttribute(TP.SetDownSizeAttribute)
			local named = type(key) == "string" and string.sub(key, 1, #TP.SetDownKeyPrefix) == TP.SetDownKeyPrefix
			if not named or keys[key] then
				fail(label .. ": its key is no unique " .. TP.SetDownKeyPrefix .. " name: " .. tostring(key))
			end
			keys[key] = true
			if type(size) ~= "table" or size.__kind ~= "Vector3" or size.Y ~= 0 or size.X <= 0 or size.Z <= 0 then
				fail(label .. ": its Size is no flat Vector3")
			else
				local run = math.max(size.X, size.Z)
				if run > TP.SetDownSpan + EPS then
					fail(label .. string.format(": a run of %.2f studs, over SetDownSpan", run))
				end
				onBoard[top] = (onBoard[top] or 0) + size.X * size.Z
			end
			local world = top.CFrame * d.CFrame
			local topY = top.CFrame.Position.Y + top.Size.Y / 2
			if math.abs(world.Position.Y - topY) > EPS or world.UpVector.Y < 1 - EPS then
				fail(label .. ": not on the board's top face, Y up")
			end
			if family ~= nil and math.abs(world.Position.Y - Kit.world(0, 0, family.zTop).Y) > EPS then
				fail(label .. ": not at the ledge's plan height")
			end
		end
	end
	local perFamily = {}
	for name in chunks do
		for _, fam in families do
			if string.sub(name, 1, #fam.prefix) == fam.prefix then
				perFamily[fam.prefix] = (perFamily[fam.prefix] or 0) + 1
			end
		end
	end
	-- every board of every chunk of the families has anchors that tile it
	for _, d in methods.GetDescendants(root) do
		if TOPS[d.Name] and d.Parent ~= nil and d.Parent.ClassName == "Model" then
			for _, fam in families do
				if string.sub(d.Parent.Name, 1, #fam.prefix) == fam.prefix then
					boards[d] = true
					local area = d.Size.X * d.Size.Z
					if onBoard[d] == nil or math.abs(onBoard[d] - area) > EPS * math.max(1, area) then
						fail(d.Parent.Name .. "/" .. d.Name .. ": its anchors do not tile the board's top")
					end
				end
			end
		end
	end
	local famCounts = {}
	for _, fam in families do
		local got = perFamily[fam.prefix] or 0
		if got ~= fam.want then
			fail(string.format("%s*: %d chunks with anchors, %d on the Plan's list", fam.prefix, got, fam.want))
		end
		table.insert(famCounts, string.format("%s %d", fam.prefix, got))
	end
	local nBoards = 0
	for _ in boards do
		nBoards += 1
	end
	print(string.format("Set-downs: %d anchors on %d boards (%s)", anchors, nBoards, table.concat(famCounts, ", ")))
end

-- the tablets face their sitters (6b interfaces "TabletPlace": a place's CFrame is the tablet's foot turned as its
-- diners face, as a grill's Kit.Grills.TabletAt): the runtime builds FoodModels.tablet at the CFrame (Food.server's
-- buildTablet: built unturned, then pivoted onto it), so the tablet's Screen, the real FoodModels.tablet's, is turned
-- by it. For every tablet place with a tablet (the bars' counters and the cart; one with Tablet false has none to face)
-- and every trench
-- section's TabletAt: its nearest seat (in plan) lies in front of the screen's face, and that seat's sitter faces the
-- tablet (the Seat's front toward it)
do
	local function fail(what)
		table.insert(failures, "tablet facing: " .. what)
	end
	-- ReplicatedStorage.DalbitShared, the client's copies of Kit, BuildingFrame and Build (studio/build's), stands for
	-- the kit's own modules here; ReplicatedStorage.DalbitFood holds FoodModels and FoodTone
	local rs = methods.GetService(game, "ReplicatedStorage")
	local shared = new("Folder")
	shared.Name = "DalbitShared"
	shared.Parent = rs
	table.insert(rawget(shared, "__children"), methods.FindFirstChild(kit, "Kit"))
	table.insert(rawget(shared, "__children"), methods.FindFirstChild(kit, "BuildingFrame"))
	table.insert(rawget(shared, "__children"), build)
	local food = new("Folder")
	food.Name = "DalbitFood"
	food.Parent = rs
	-- FoodModels' composed modules beside it (and FoodTone): every DalbitFood source the driver passed
	for path in SOURCES do
		local base = string.match(path, "^%.%./services/ReplicatedStorage/DalbitFood/(%w+)%.luau$")
		if base ~= nil and base ~= "FoodModels" then
			module(base, path, food)
		end
	end
	local FoodModels = requireModule(module("FoodModels", "../services/ReplicatedStorage/DalbitFood/FoodModels.luau",
		food))
	local built = FoodModels.tablet(new("Model"), 0, 0, 0, 0)
	-- the screen's face, in the tablet's own frame (its pivot's): the lit part's top face, its thin side
	local face = built.model.WorldPivot:ToObjectSpace(built.screen.CFrame).UpVector
	local checks = {}
	for key, p in tabletPlaces do
		if p.tablet then
			table.insert(checks, { name = key, at = p.attachment.Parent.CFrame * p.attachment.CFrame, seats = p.seats })
		end
	end
	for _, d in methods.GetDescendants(root) do
		local at = methods.HasTag(d, Kit.Grills.Tag) and d:GetAttribute(Kit.Grills.TabletAt)
		if at then
			local seats = {}
			local ref = methods.FindFirstChild(d, Kit.Grills.Seats)
			for _, v in (ref and ref.Value and methods.GetChildren(ref.Value) or {}) do
				table.insert(seats, v.Value)
			end
			table.insert(checks, { name = d:GetAttribute(Kit.Grills.Key), at = at, seats = seats })
		end
	end
	local names = {}
	for _, c in checks do
		local near, best = nil, math.huge
		for _, seat in c.seats do
			local off = seat.Position - c.at.Position
			local dist = math.sqrt(off.X * off.X + off.Z * off.Z)
			if dist < best then
				near, best = seat, dist
			end
		end
		if not near then
			fail(tostring(c.name) .. " has no seats")
			continue
		end
		local screen = c.at * CFrame.new() -- the place's own frame, no offset
		local normal = (screen * face) - screen.Position
		local toSeat = near.Position - c.at.Position
		local level = Vector3.new(toSeat.X, 0, toSeat.Z)
		if level:Dot(normal) <= 0 then
			fail(string.format("%s: its tablet's screen faces away from its nearest seat %s", tostring(c.name),
				methods.GetFullName(near)))
		end
		if near.CFrame.LookVector:Dot(-level) <= 0 then
			fail(string.format("%s: its nearest seat %s faces away from the tablet", tostring(c.name),
				methods.GetFullName(near)))
		end
		table.insert(names, tostring(c.name))
	end
	table.sort(names)
	print(string.format("Tablet facing: %d places checked (%s)", #names, table.concat(names, ", ")))
	-- every tablet place with a tablet keeps its tablet clear (Props.offTablet: a counter prop never stands on a tablet
	-- place's footprint): the runtime's tablet (FoodModels.tablet) placed there, no part of the Building that shows
	-- (Transparency under 1: an invisible light carrier or haze volume is no clash) has a box that
	-- reaches into a box of the tablet's parts; and the built tablet stands inside the footprint Props.offTablet keeps
	-- clear, the square of its slab width (Kit.Food.Models.Tablet.W) centred on its pivot
	local function box(cfr, size)
		local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local p = cfr * (size / 2 * Vector3.new(sx, sy, sz))
					lo, hi = lo:Min(p), hi:Max(p)
				end
			end
		end
		return lo, hi
	end
	local pivot, half = built.model.WorldPivot, Kit.Food.Models.Tablet.W / 2
	local own = {} -- the tablet's parts, each its CFrame in the tablet's own frame and its size
	for _, d in methods.GetDescendants(built.model) do
		if BASEPART[d.ClassName] then
			local rel = pivot:ToObjectSpace(d.CFrame)
			table.insert(own, { cf = rel, size = d.Size })
			local lo, hi = box(rel, d.Size)
			if lo.X < -half or hi.X > half or lo.Z < -half or hi.Z > half then
				clash("the tablet's " .. d.Name .. " reaches out of Props.offTablet's footprint")
			end
		end
	end
	local function clash(what)
		table.insert(failures, "tablets clear: " .. what)
	end
	local touch = 1e-3 -- studs: parts meeting face to face (the tablet's foot on its top or pad) don't clash
	local places = {} -- the Building's tablet places with a tablet
	for key, p in tabletPlaces do
		if p.tablet then
			table.insert(places, { name = key, at = p.attachment.Parent.CFrame * p.attachment.CFrame })
		end
	end
	local clear = {}
	for _, pl in places do
		local boxes = {}
		for _, t in own do
			local lo, hi = box(pl.at * t.cf, t.size)
			table.insert(boxes, { lo = lo, hi = hi })
		end
		local before = #failures
		for _, d in methods.GetDescendants(root) do
			if BASEPART[d.ClassName] and d.Transparency < 1 then
				local lo, hi = box(d.CFrame, d.Size)
				for _, t in boxes do
					if lo.X < t.hi.X - touch and hi.X > t.lo.X + touch and lo.Y < t.hi.Y - touch
						and hi.Y > t.lo.Y + touch and lo.Z < t.hi.Z - touch and hi.Z > t.lo.Z + touch then
						clash(string.format("%s's tablet clashes with %s", tostring(pl.name), methods.GetFullName(d)))
						break
					end
				end
			end
		end
		if #failures == before then
			table.insert(clear, tostring(pl.name))
		end
	end
	table.sort(clear)
	print(string.format("Tablets clear: %d of %d places (%s)", #clear, #places, table.concat(clear, ", ")))

	-- 6b2's bars (ServerScriptService.DalbitBars, its BarRules and BarModels here): the champagne tower stands clear on
	-- every VIP booth's table (the runtime's BarModels.tower built at its TowerAt, as Bars builds it: no part of the
	-- bars' floor (Kit.Bars.System) that shows reaches into a box of the tower's parts, past `touch`; the booth's
	-- bottle service kept beside it, Props.offFootprint), and a drink delivered to a seat of a U booth or a banquette
	-- run (its Booth_, VipBooth_ or Banquette_ chunk) stands wholly on that chunk's own table (BarRules.spots over a
	-- cast straight down through the built parts as Bars' seatOf casts: past non-colliding parts and the seat itself)
	local B = Kit.Bars
	local function barFail(what)
		table.insert(failures, "bars: " .. what)
	end
	local sss = methods.GetService(game, "ServerScriptService")
	local barsFolder = new("Folder")
	barsFolder.Name = "DalbitBars"
	barsFolder.Parent = sss
	local BarRules = requireModule(module("BarRules", "../services/ServerScriptService/DalbitBars/BarRules.luau",
		barsFolder))
	local BarModels = requireModule(module("BarModels", "../services/ServerScriptService/DalbitBars/BarModels.luau",
		barsFolder))
	local eclipse = methods.FindFirstChild(methods.FindFirstChild(root, B.System), "Eclipse")
	local towersClear = 0
	for _, x0 in Plan.VIP_BOOTH_X do
		local m = methods.FindFirstChild(eclipse, "VipBooth_" .. x0)
		local at = m and methods.FindFirstChild(m, B.Tower.PlaceName, true)
		local service = methods.FindFirstChild(methods.FindFirstChild(eclipse, "Props"), "BottleService_" .. x0)
		if not (service and #methods.GetChildren(service) > 0) then
			barFail("VipBooth_" .. x0 .. "'s bottle service was dropped off the tower's footprint")
		end
		if at then
			local p = (at.Parent.CFrame * at.CFrame).Position
			local tower = BarModels.tower(new("Folder"), p.X, -p.Z, p.Y - Kit.Y0)
			local boxes = {}
			for _, d in methods.GetDescendants(tower) do
				if BASEPART[d.ClassName] then
					local lo, hi = box(d.CFrame, d.Size)
					table.insert(boxes, { lo = lo, hi = hi })
				end
			end
			local before = #failures
			for _, d in methods.GetDescendants(methods.FindFirstChild(root, B.System)) do
				if BASEPART[d.ClassName] and d.Transparency < 1 then
					local lo, hi = box(d.CFrame, d.Size)
					for _, t in boxes do
						if lo.X < t.hi.X - touch and hi.X > t.lo.X + touch and lo.Y < t.hi.Y - touch
							and hi.Y > t.lo.Y + touch and lo.Z < t.hi.Z - touch and hi.Z > t.lo.Z + touch then
							barFail(string.format("VipBooth_%s's tower clashes with %s", x0, methods.GetFullName(d)))
							break
						end
					end
				end
			end
			if #failures == before then
				towersClear += 1
			end
		end
	end
	print(string.format("Towers clear: %d of %d VIP booths", towersClear, #Plan.VIP_BOOTH_X))

	-- the cast: the colliding parts of the bars' floor (Kit.Bars.System), by the plan cells (half a seat pitch: a cast
	-- tests a handful of parts) their boxes cover
	local CELL = Plan.SEAT_PITCH / 2
	local cells = {}
	for _, d in methods.GetDescendants(methods.FindFirstChild(root, B.System)) do
		if BASEPART[d.ClassName] and d.CanCollide then
			local lo, hi = box(d.CFrame, d.Size)
			for i = math.floor(lo.X / CELL), math.floor(hi.X / CELL) do
				for j = math.floor(-hi.Z / CELL), math.floor(-lo.Z / CELL) do
					local k = i .. "," .. j
					cells[k] = cells[k] or {}
					table.insert(cells[k], d)
				end
			end
		end
	end
	-- the first part straight down from world point `from` within len, skipping `seat`, and the distance to it: a ray
	-- starting inside a part does not meet it (as Roblox's); a Part's Cylinder shape by its round section
	local function down(from, len: number, seat)
		local best, bestT
		for _, d in cells[math.floor(from.X / CELL) .. "," .. math.floor(-from.Z / CELL)] or {} do
			if d ~= seat then
				local inv = d.CFrame:Inverse()
				local o = inv * from
				local dir = (inv * (from - Vector3.yAxis)) - o
				local h = d.Size / 2
				local cyl = d.ClassName == "Part" and tostring(d.Shape) == "Enum.PartType.Cylinder"
				local t0, t1, ok = -math.huge, math.huge, true
				for _, a in (if cyl then { "X" } else { "X", "Y", "Z" }) do
					if math.abs(dir[a]) < 1e-9 then
						ok = ok and o[a] >= -h[a] and o[a] <= h[a]
					else
						local ta, tb = (-h[a] - o[a]) / dir[a], (h[a] - o[a]) / dir[a]
						t0, t1 = math.max(t0, math.min(ta, tb)), math.min(t1, math.max(ta, tb))
					end
				end
				if ok and cyl then
					-- the round section in the part's own y and z
					local r = math.min(h.Y, h.Z)
					local qa = dir.Y ^ 2 + dir.Z ^ 2
					local qb = 2 * (o.Y * dir.Y + o.Z * dir.Z)
					local qc = o.Y ^ 2 + o.Z ^ 2 - r * r
					if qa < 1e-12 then
						ok = qc <= 0
					else
						local disc = qb * qb - 4 * qa * qc
						ok = disc >= 0
						if ok then
							local sq = math.sqrt(disc)
							t0, t1 = math.max(t0, (-qb - sq) / (2 * qa)), math.min(t1, (-qb + sq) / (2 * qa))
						end
					end
				end
				if ok and t0 <= t1 and t0 >= 0 and t0 <= len and (bestT == nil or t0 < bestT) then
					best, bestT = d, t0
				end
			end
		end
		return best, bestT
	end
	local radii = { FoodModels.footprint("SojuBottle"), FoodModels.footprint("SojuGlass") }
	local OWN = { "^Booth_", "^VipBooth_", "^Banquette_" }
	local laid, total, own, owned = 0, 0, 0, 0
	for _, bar in B.Places do
		for _, g in bar.groups do
			for _, seat in (tabletPlaces[g.key] or { seats = {} }).seats do
				total += 1
				-- the seat as Bars' seatOf takes it
				local cf = seat.CFrame
				local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z).Unit
				local top = cf.Position.Y + seat.Size.Y / 2 - Kit.Y0
				local s = { x = cf.Position.X, y = -cf.Position.Z, z = top, lx = look.X, ly = -look.Z }
				-- its furniture, as Bars' holderOf: its outermost Model (a chunk under its zone's folder)
				local chunk, node = nil, seat.Parent
				while node and node ~= root do
					if node.ClassName == "Model" then
						chunk = node
					end
					node = node.Parent
				end
				local function within(part): boolean
					local q = part
					while q and q ~= chunk do
						q = q.Parent
					end
					return q ~= nil and chunk ~= nil
				end
				local from = top + B.Lay.Over
				local function cast(x: number, y: number): (number?, boolean?)
					local part, t = down(Kit.world(x, y, from), from, seat)
					if not part then
						return nil, nil
					end
					return from - t, within(part)
				end
				local spots = BarRules.spots(s, radii, cast, {}, B.Lay)
				local all = true
				for i in radii do
					all = all and spots[i] ~= false
				end
				if all then
					laid += 1
				end
				local mine = false
				for _, pattern in OWN do
					mine = mine or (chunk ~= nil and string.match(chunk.Name, pattern) ~= nil)
				end
				if mine then
					own += 1
					local ok, where = all, {}
					for _, sp in spots do
						local part = sp and down(Kit.world(sp.x, sp.y, from), from, seat)
						ok = ok and part ~= nil and within(part)
						table.insert(where, if sp then string.format("(%.2f, %.2f) on %s", sp.x, sp.y,
							part and methods.GetFullName(part) or "nothing") else "no place")
					end
					if ok then
						owned += 1
					else
						barFail(string.format("%s at plan (%.2f, %.2f): a drink not wholly on its own table: %s",
							methods.GetFullName(seat), s.x, s.y, table.concat(where, ", ")))
					end
				end
			end
		end
	end
	print(string.format("Bar seats: %d of %d lay a drink in front; %d of %d booth and banquette seats on their own table",
		laid, total, owned, own))
end

-- the door plates (brief 29; Kit.Party.Plate, HostDesk's): one DoorPlate part per Plan.NORTH_DOOR_PLATES and
-- WEST_DOOR_PLATES entry, anchored, tagged Plate.Tag with Plate.RoomAttribute a Kit.Party.Rooms id; its face toward the
-- room's corridor (Rooms.out) at least Plate.Line + 2 * Plate.Margin high (the runtime's one line in its margins); its
-- back in the plane of a corridor face of the room's front that meets it (its front wall's, or a screen frame's in its
-- screens chunk: a plate between two stiles meets them at its ends), and no other part of the Building inside it (the
-- screens, the coat racks or anything else)
do
	local Q = Kit.Party.Plate
	local function fail(what)
		table.insert(failures, "door plates: " .. what)
	end
	local rooms, want = {}, 0
	for _, room in Kit.Party.Rooms do
		rooms[room.id] = room
	end
	for _, set in { Plan.NORTH_DOOR_PLATES, Plan.WEST_DOOR_PLATES } do
		for _, plates in set do
			want += #plates
		end
	end
	-- a part's world AABB {lo, hi} (the mock's CFrame columns are its axes)
	local function box(d)
		local c, h = d.CFrame, d.Size / 2
		local function ab(v)
			return V3.new(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
		end
		local e = ab(c.rx) * h.X + ab(c.ry) * h.Y + ab(c.rz) * h.Z
		return { c.p - e, c.p + e }
	end
	local AXES = { "X", "Y", "Z" }
	local all, plates = {}, {}
	for _, d in methods.GetDescendants(root) do
		if BASEPART[d.ClassName] then
			table.insert(all, { part = d, box = box(d) })
			if d.Name == "DoorPlate" then
				table.insert(plates, all[#all])
			end
		end
	end
	if #plates ~= want or want == 0 then
		fail(string.format("%d DoorPlate parts for %d plan plates", #plates, want))
	end
	local EPS = 1e-4
	for _, pl in plates do
		local d, b = pl.part, pl.box
		local id = d:GetAttribute(Q.RoomAttribute)
		local room = rooms[id]
		if not (room and methods.HasTag(d, Q.Tag) and d.Anchored) then
			fail(d:GetFullName() .. " is not anchored, tagged " .. Q.Tag .. " with a Kit.Party.Rooms id: " .. tostring(id))
			continue
		end
		-- the corridor's world axis (plan x is world X, plan y is world -Z) and sign
		local k, sgn = room.out[1] ~= 0 and "X" or "Z", room.out[1] ~= 0 and room.out[1] or -room.out[2]
		local height = b[2].Y - b[1].Y
		if height < Q.Line + 2 * Q.Margin - 1e-6 then
			fail(string.format("%s (%s) is %.3f high, under the runtime's %.3f", d:GetFullName(), id, height,
				Q.Line + 2 * Q.Margin))
		end
		local back = sgn > 0 and b[1][k] or b[2][k]
		local front = string.gsub(room.screens, "_Screens$", "_Front")
		local on
		for _, o in all do
			if o.part == d then
				continue
			end
			local ob = o.box
			local inside, across = true, true
			for _, a in AXES do
				if ob[1][a] > b[2][a] - EPS or ob[2][a] < b[1][a] + EPS then
					inside = false
				end
				if a ~= k and (ob[1][a] > b[2][a] + EPS or ob[2][a] < b[1][a] - EPS) then
					across = false
				end
			end
			if inside then
				fail(string.format("%s (%s) overlaps %s", d:GetFullName(), id, o.part:GetFullName()))
			end
			local face = sgn > 0 and ob[2][k] or ob[1][k]
			local chunk = o.part.Parent
			if across and math.abs(face - back) < 1e-6
				and (o.part.Name == front or (chunk and chunk.Name == room.screens)) then
				on = o.part
			end
		end
		if not on then
			fail(string.format("%s (%s): its back meets no corridor face of %s or %s", d:GetFullName(), id, front,
				room.screens))
		end
	end
	print(string.format("Door plates: %d for %d plan plates, each tagged %s with its room, on its front's face plane",
		#plates, want, Q.Tag))
end

-- the context build (README section 24: floor 181 is a closed sky storey): Build5o.context builds Context.build into
-- a Folder, as the place build does. Fails on a context build that makes the retired garden model anywhere in it, on a
-- JunctionAbove or JunctionMid (MOONLIGHT's old slot, brief 81) left bare (its piece kinds, by part name, are not
-- JunctionBelow's: the glass rail, the lawn and trees, the glass room and its lit ceiling) and on a JunctionAbove or
-- JunctionMid part that collides (no reach: nothing brings players onto them). The kinds Build5o swaps are the context, district and seoul only.
-- SKY GATE's park's sound (brief 67): with the park page's stand-in (studio/context/tests/skygatepark_fixture.luau,
-- bundled by the driver) as DalbitContext.SkyGateParkPlan, the context build makes SkyGateParkSound.Model; fails on a
-- context build without it (a swap would drop the park's sound), on a zone model that isn't Atomic, on a zone whose
-- carriers aren't SkyGateParkSound.points' through the page's turned frame, or whose emitters aren't each wired from
-- every player's chain, and on garden faders not tagged for the day and the night.
do
	local GARDEN = "SkyGarden" -- the retired garden model's name (Workspace.DalbitContext.SkyGarden), which no build makes
	local KINDS = { "context", "district", "seoul", "skymask" }
	local function fail(what)
		table.insert(failures, "context build: " .. what)
	end
	-- ServerStorage.DalbitContext beside DalbitBuild (its BuildRoot finds the kit), as ModuleScripts, and Scripts for the
	-- .client templates, which are cloned, never run
	local ctx = new("Folder")
	ctx.Name = "DalbitContext"
	ctx.Parent = ss
	-- ReplicatedStorage.DalbitSound.StreetSoundNames, the street sound names DistrictSound and Context read
	local soundFolder = new("Folder")
	soundFolder.Name = "DalbitSound"
	soundFolder.Parent = methods.GetService(game, "ReplicatedStorage")
	module("StreetSoundNames", "../sound/client/StreetSoundNames.luau", soundFolder)
	for _, path in paths do
		local base, kind = string.match(path, "^%.%./context/([%w]+)%.?(%a*)%.luau$")
		if base then
			module(base, path, ctx, (kind == "server" or kind == "client") and "Script" or "ModuleScript")
		end
	end
	-- the park page's stand-in, as the context's page
	local FIXTURE = "../context/tests/skygatepark_fixture.luau"
	if SOURCES[FIXTURE] ~= nil then
		module(requireModule(methods.FindFirstChild(kit, "PlaceNames")).SkyGateParkPlan, FIXTURE, ctx)
	else
		fail("no park page stand-in " .. FIXTURE .. " bundled")
	end
	-- A rotated tea table with a tablet offset, through the actual park row reader and constructor.
	-- This fixture uses its own pose and sizes so the expected top is independent of Kit.tabletTop.
	do
		local rows = requireModule(methods.FindFirstChild(ctx, "SeoulRows"))
		local park = new("Model")
		local garden, t = Kit.SkyGarden, Kit.Food.Table
		local data = {
			Strings = { "box", "P:Walnut", "S", garden.Place, garden.Key, garden.Name.en, "Cushion" },
			Parts = {
				{ 1, 13, 15, 5, 6, 4, 1, 37, 0, 0, 2, 0, 0, 0 },
				{ 1, 18, 15, 4, 2, 2, 1, 37, 0, 0, 2, 0, 3, 0 },
			},
			TabletPlaces = { { 1, 4, 5, 6, 1, 2, 0, 0.5, 90, 0, 0 } },
			TabletSeats = { { 1, 2, 7 } },
		}
		rows.build(park, data, { Root = { z = 0, chunk = 10 } }, { Kit = Kit })
		local a = methods.FindFirstChild(park, t.TabletPlaceName, true)
		local part, foot = a.Parent, a.CFrame
		local function checkTea()
			local top = part.CFrame * a.CFrame * a:GetAttribute(t.SurfaceFrameAttribute)
			local size = a:GetAttribute(t.SurfaceSizeAttribute)
			assert(
				a:GetAttribute(t.ClassAttribute) == t.Class.Open
					and a:GetAttribute(t.SurfaceAttribute) == garden.Key
					and a.CFrame == foot
					and size.X == 6
					and size.Z == 4
					and a:HasTag(t.TabletPlaceTag)
					and (top.Position - (part.CFrame * Vector3.new(0, 0.5, 0))).Magnitude < Kit.Detail.JOINT_TOL
					and (top.RightVector - part.CFrame.RightVector).Magnitude < Kit.Detail.JOINT_TOL,
				"Jeongja: tablet offset leaked into surface frame"
			)
			assert(
				methods.FindFirstChild(a, t.TabletPlaceSeats).Value:GetChildren()[1].Value:IsA("Seat"),
				"Jeongja: lost cushion"
			)
		end
		checkTea()
		for _, key in { t.ClassAttribute, t.SurfaceAttribute, t.SurfaceFrameAttribute, t.SurfaceSizeAttribute } do
			a:SetAttribute(key, nil)
		end
		Kit.tabletSurface(a, part, t.Class.Open, garden.Key)
		checkTea()

		-- The sky car bay serves seats only. The marker offset is independent of the tabletop.
		local bay, bar = new("Model"), Kit.SkyCar.Bar
		data.Strings[4], data.Strings[5], data.Strings[6] = bar.Place, bar.Key, bar.Name
		data.TabletPlaces[1][5] = 0
		rows.build(bay, data, { Root = { z = 0, chunk = 10 } }, { Kit = Kit })
		local marker = methods.FindFirstChild(bay, t.TabletPlaceName, true)
		assert(
			marker:HasTag(t.TabletPlaceTag)
				and marker:GetAttribute(t.TabletPlaceKeyAttribute) == bar.Key
				and marker:GetAttribute(t.TabletPlaceTabletAttribute) == false
				and (marker.CFrame.Position - foot.Position).Magnitude < Kit.Detail.JOINT_TOL
				and (marker.CFrame.LookVector - foot.LookVector).Magnitude < Kit.Detail.JOINT_TOL
				and marker:FindFirstChild(t.TabletPlaceSeats).Value:GetChildren()[1].Value:IsA("Seat"),
			"sky car bay: lost seat-only registration or marker pose"
		)
		for _, key in { t.ClassAttribute, t.SurfaceAttribute, t.SurfaceFrameAttribute, t.SurfaceSizeAttribute } do
			assert(marker:GetAttribute(key) == nil, "sky car bay: unexpected " .. key)
		end
	end
	local Build5o = requireModule(methods.FindFirstChild(ctx, "Build5o"))
	local kinds = {}
	for _, k in Build5o.Kinds do
		table.insert(kinds, k)
	end
	table.sort(kinds)
	table.sort(KINDS)
	if table.concat(kinds, ",") ~= table.concat(KINDS, ",") then
		fail("Build5o's kinds are " .. table.concat(kinds, ",") .. ", not " .. table.concat(KINDS, ","))
	end
	local folder = new("Folder")
	folder.Name = "DalbitContext"
	local okContext, errContext = xpcall(Build5o.context, debug.traceback, folder)
	if not okContext then
		fail("Build5o.context: " .. tostring(errContext))
	end
	local function pieces(model)
		local names, parts, colliding = {}, 0, 0
		for _, d in methods.GetDescendants(model) do
			if BASEPART[d.ClassName] then
				names[d.Name] = true
				parts += 1
				if d.CanCollide then
					colliding += 1
				end
			end
		end
		local list = {}
		for n in names do
			table.insert(list, n)
		end
		table.sort(list)
		return table.concat(list, ","), parts, colliding
	end
	for _, d in methods.GetDescendants(folder) do
		if d.Name == GARDEN then
			fail("the context build made " .. methods.GetFullName(d))
		end
	end
	local own = methods.FindFirstChild(folder, "OwnTower")
	local above = own and methods.FindFirstChild(own, "JunctionAbove")
	local mid = own and methods.FindFirstChild(own, "JunctionMid")
	local below = own and methods.FindFirstChild(own, "JunctionBelow")
	if not (above and mid and below) then
		fail("no OwnTower.JunctionAbove, JunctionMid and JunctionBelow")
	else
		local bNames, bParts = pieces(below)
		local counts = {}
		for _, storey in { { "JunctionAbove", above }, { "JunctionMid", mid } } do
			local label, model = storey[1], storey[2]
			local kinds, count, colliding = pieces(model)
			counts[label] = count
			if kinds ~= bNames then
				fail(label .. "'s pieces (" .. kinds .. ") are not the full storey's (" .. bNames .. ")")
			end
			if colliding > 0 then
				fail(string.format("%d of %s's parts collide: nothing brings players onto it", colliding, label))
			end
		end
		local _, ownParts = pieces(own)
		print(string.format("Context: OwnTower %d parts: JunctionAbove %d, JunctionMid %d, JunctionBelow %d; no %s",
			ownParts, counts.JunctionAbove, counts.JunctionMid, bParts, GARDEN))
	end
	-- SKY GATE's park's sound
	local P = requireModule(methods.FindFirstChild(kit, "PlaceNames"))
	local BF = requireModule(methods.FindFirstChild(kit, "BuildingFrame"))
	local Sound = requireModule(methods.FindFirstChild(ctx, "SkyGateParkSound"))
	local pageModule = methods.FindFirstChild(ctx, P.SkyGateParkPlan)
	local sound = methods.FindFirstChild(folder, Sound.Model)
	if not (sound and pageModule) then
		fail("the context build made no " .. Sound.Model)
	else
		local park = requireModule(pageModule)
		local points = Sound.points(park)
		local DN = Kit.Atmosphere.DayNight
		local carriers, faders = 0, {}
		for _, name in Sound.ZONES do
			local zm = methods.FindFirstChild(sound, P.SoundPrefix .. name)
			if not zm then
				fail(Sound.Model .. " has no zone " .. name)
				continue
			end
			if zm.ModelStreamingMode ~= Enum.ModelStreamingMode.Atomic then
				fail(Sound.Model .. "." .. zm.Name .. " isn't Atomic")
			end
			local zoneCarriers, emitters, players, wires = 0, 0, 0, 0
			for _, d in methods.GetDescendants(zm) do
				if BASEPART[d.ClassName] then
					zoneCarriers += 1
					local i = tonumber(string.match(d.Name, "_(%d+)$"))
					local p = i and points[name][i]
					if not p then
						fail(Sound.Model .. "." .. zm.Name .. ": a carrier " .. d.Name .. " with no point")
					else
						local wx, wy, wz = BF.plateToWorld(park.FRAME, p[1], p[2], p[3])
						local at = d.CFrame.Position
						if math.abs(at.X - wx) > 1e-6 or math.abs(at.Y - wy) > 1e-6 or math.abs(at.Z - wz) > 1e-6 then
							fail(string.format("%s.%s: %s not at its point through the park's frame", Sound.Model,
								zm.Name, d.Name))
						end
					end
				elseif d.ClassName == "AudioEmitter" then
					emitters += 1
				elseif d.ClassName == "AudioPlayer" then
					players += 1
				elseif d.ClassName == "Wire" then
					wires += 1
				elseif d.ClassName == "AudioFader" and methods.HasTag(d, DN.tag) then
					table.insert(faders, d)
				end
			end
			carriers += zoneCarriers
			if zoneCarriers ~= #points[name] or emitters ~= zoneCarriers then
				fail(string.format("%s.%s: %d carriers and %d emitters for %d points", Sound.Model, zm.Name,
					zoneCarriers, emitters, #points[name]))
			end
			if wires < players * emitters then
				fail(string.format("%s.%s: %d wires for %d players to %d emitters", Sound.Model, zm.Name, wires,
					players, emitters))
			end
		end
		local times = {}
		for _, f in faders do
			times[methods.GetAttribute(f, DN.sound)] = true
		end
		if #faders ~= 2 or not (times.day and times.night) then
			fail(Sound.Model .. ": the garden's faders aren't one for the day and one for the night, tagged " .. DN.tag)
		end
		print(string.format("Context: %s %d carriers (%s), %d DayNight faders", Sound.Model, carriers,
			table.concat(Sound.ZONES, ", "), #faders))
	end
end

local slice = new("Folder")
slice.Name = "Slice"
local okSlice, errSlice = xpcall(Build.slice, debug.traceback, slice)
if not okSlice then
	table.insert(failures, "Build.slice: " .. tostring(errSlice))
end
local sp, sl, ss2 = count(slice)
print(string.format("Slice%s: %d parts, %d lights, %d shadowed", okSlice and "" or " (incomplete)", sp, sl, ss2))

if #failures > 0 then
	error("FAILED: " .. table.concat(failures, "\n"))
end
print("ALL PASS")
