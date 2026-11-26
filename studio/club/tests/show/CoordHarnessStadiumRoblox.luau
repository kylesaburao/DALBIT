--!strict
-- The stadium coordination harness's fake Roblox (brief 85 round 2; not a suite): RaveRoblox's instances, signals and
-- datatypes (beside the rave tests, ../RaveRoblox), extended here for the stadium's renderers, which turn their parts:
--   CoordHarnessStadiumRoblox.new() -> Env, one per world (a suite may make several; their instances share RaveRoblox's records, keyed by instance):
--     env.globals     the globals a loaded source runs with: Instance.new, Vector3 (RaveRoblox's, with Dot, Cross,
--                     unary minus and a vector product), a turning CFrame (new, Angles, fromMatrix, lookAt; products,
--                     Inverse, ToObjectSpace, PointToObjectSpace, VectorToWorldSpace, VectorToObjectSpace, Position,
--                     Rotation, LookVector, UpVector, RightVector), Color3 (new, fromRGB, Lerp), NumberSequence and
--                     ColorSequence (each its Keypoints), NumberRange, Vector2, RaycastParams, an Enum whose items are their own names,
--                     task (spawn and defer run at once), typeof (the fakes' Roblox names), warn (into env.warns), game,
--                     workspace and the Luau built-ins
--     env.load(src, name, modules) -> the module src returns, run in env.globals: `require("./X")` answered by
--                     modules.X (the path with its "./" taken off, so "./Show/Laser/LaserEngine" is
--                     modules["Show/Laser/LaserEngine"] and "../DalbitShared/Kit" is itself), a ModuleScript fake by
--                     modules[that instance]; a require the map lacks errors naming the module and the path
--     env.new(class, name, parent?, props?) a fake instance (RaveRoblox.new); env.data its records
--     env.fire(signal, ...) runs a signal's live handlers in connection order
--     env.service(name) the DataModel's service of that name, made on first ask (Players with a LocalPlayer, RunService
--                     with RenderStepped and Heartbeat and the render steps (RaveRoblox.bindToRenderStep), CollectionService over env.tags, Lighting, ReplicatedStorage)
--     env.tag(instance, tag) tags an instance (CollectionService's GetTagged and HasTag read the tags)
--     env.workspace   the Workspace: Raycast answers env.raycast (nil: no hit), BulkMoveTo sets each part's CFrame
--     env.v3, env.cframe, env.color: the constructors
-- Every instance answers the signals the renderers connect (DescendantAdded, DescendantRemoving, ChildAdded,
-- ChildRemoved, AttributeChanged, Destroying, AncestryChanged, Changed, PlayerAdded, PlayerRemoving, CharacterAdded),
-- GetAttributeChangedSignal and GetPropertyChangedSignal, each made on first ask and kept on the instance. A BasePart's
-- Position reads its CFrame's. Nothing here is a Roblox API beyond what these renderers call.
local RaveRoblox = require("../RaveRoblox")

local CoordHarnessStadiumRoblox = {}

-- the Luau built-ins a loaded source falls back to after the fakes' globals (RaveSuite's GLOBALS, the rave tests' list)
local BUILTINS = table.freeze({
	assert = assert,
	error = error,
	getmetatable = getmetatable,
	setmetatable = setmetatable,
	ipairs = ipairs,
	pairs = pairs,
	next = next,
	pcall = pcall,
	xpcall = xpcall,
	print = print,
	rawequal = rawequal,
	rawget = rawget,
	rawlen = rawlen,
	rawset = rawset,
	select = select,
	tonumber = tonumber,
	tostring = tostring,
	type = type,
	unpack = unpack,
	newproxy = newproxy,
	math = math,
	string = string,
	table = table,
	coroutine = coroutine,
	os = os,
	utf8 = utf8,
	bit32 = bit32,
	buffer = buffer,
	debug = debug,
	vector = vector,
})

-- the fakes are as dynamic as the scripts that read them
export type Fake = any
export type Env = {
	globals: { [string]: any },
	load: (src: string, name: string, modules: { [any]: any }) -> any,
	new: (class: string, name: string, parent: Fake?, props: { [string]: any }?) -> Fake,
	data: { [any]: any },
	fire: (signal: Fake, ...any) -> (),
	service: (name: string) -> Fake,
	tag: (instance: Fake, tag: string) -> (),
	tags: { [string]: { Fake } },
	workspace: Fake,
	game: Fake,
	raycast: ((origin: Fake, direction: Fake, params: Fake) -> Fake?)?,
	warns: { string },
	v3: (x: number, y: number, z: number) -> Fake,
	cframe: (...any) -> Fake,
	color: (r: number, g: number, b: number) -> Fake,
}

local NAMES = table.freeze({
	Signals = table.freeze({
		"DescendantAdded",
		"DescendantRemoving",
		"ChildAdded",
		"ChildRemoved",
		"AttributeChanged",
		"Destroying",
		"AncestryChanged",
		"Changed",
		"PlayerAdded",
		"PlayerRemoving",
		"CharacterAdded",
	}),
	Brand = "__brand",
	Vector3 = "Vector3",
	CFrame = "CFrame",
	Color3 = "Color3",
	Instance = "Instance",
	BasePart = "BasePart",
	Position = "Position",
	CFrameProp = "CFrame",
	Parent = "Parent",
	Name = "Name",
	Relative = "^%./(.+)$",
	DataModel = "DataModel",
	Workspace = "Workspace",
	Players = "Players",
	LocalPlayer = "LocalPlayer",
	RunService = "RunService",
	CollectionService = "CollectionService",
	RenderStepped = "RenderStepped",
	Heartbeat = "Heartbeat",
	Classes = table.freeze({
		Part = true,
		MeshPart = true,
		WedgePart = true,
		UnionOperation = true,
	}),
	Lights = table.freeze({ SpotLight = true, SurfaceLight = true, PointLight = true }),
})

local data = RaveRoblox.data
local methods = RaveRoblox.methods
local v3 = RaveRoblox.v3
local V3 = RaveRoblox.V3

-- Vector3: RaveRoblox's, with the products and the minus the stadium's maths use
local baseIndex = V3.__index
V3.__index = function(v: Fake, k: string): any
	if k == "Dot" then
		return function(a: Fake, b: Fake): number
			return a.X * b.X + a.Y * b.Y + a.Z * b.Z
		end
	elseif k == "Cross" then
		return function(a: Fake, b: Fake): Fake
			return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
		end
	elseif k == "Abs" then
		return function(a: Fake): Fake
			return v3(math.abs(a.X), math.abs(a.Y), math.abs(a.Z))
		end
	end
	return baseIndex(v, k)
end
(V3 :: any).__unm = function(a: Fake): Fake
	return v3(-a.X, -a.Y, -a.Z)
end
V3.__mul = function(a: Fake, b: Fake): Fake
	if type(a) == "number" then
		return v3(b.X * a, b.Y * a, b.Z * a)
	elseif type(b) == "number" then
		return v3(a.X * b, a.Y * b, a.Z * b)
	end
	return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3[NAMES.Brand] = NAMES.Vector3

-- a CFrame: its position p and its rotation's columns (right x, up y, back z), Roblox's
local CF: { [string]: any } = { [NAMES.Brand] = NAMES.CFrame }
local function cf(p: Fake, x: Fake, y: Fake, z: Fake): Fake
	return setmetatable({ p = p, x = x, y = y, z = z }, CF)
end
local X_AXIS, Y_AXIS, Z_AXIS = v3(1, 0, 0), v3(0, 1, 0), v3(0, 0, 1)
local function rotate(c: Fake, v: Fake): Fake
	return v3(
		c.x.X * v.X + c.y.X * v.Y + c.z.X * v.Z,
		c.x.Y * v.X + c.y.Y * v.Y + c.z.Y * v.Z,
		c.x.Z * v.X + c.y.Z * v.Y + c.z.Z * v.Z
	)
end
local function unrotate(c: Fake, v: Fake): Fake
	return v3(
		c.x.X * v.X + c.x.Y * v.Y + c.x.Z * v.Z,
		c.y.X * v.X + c.y.Y * v.Y + c.y.Z * v.Z,
		c.z.X * v.X + c.z.Y * v.Y + c.z.Z * v.Z
	)
end
local function inverse(c: Fake): Fake
	-- the transpose's columns are the rows of c
	local x = v3(c.x.X, c.y.X, c.z.X)
	local y = v3(c.x.Y, c.y.Y, c.z.Y)
	local z = v3(c.x.Z, c.y.Z, c.z.Z)
	local back = cf(v3(0, 0, 0), x, y, z)
	return cf(-rotate(back, c.p), x, y, z)
end
local function compose(a: Fake, b: Fake): Fake
	return cf(a.p + rotate(a, b.p), rotate(a, b.x), rotate(a, b.y), rotate(a, b.z))
end
local cfMethods: { [string]: any } = {
	Inverse = inverse,
	ToObjectSpace = function(a: Fake, b: Fake): Fake
		return compose(inverse(a), b)
	end,
	ToWorldSpace = compose,
	PointToObjectSpace = function(a: Fake, p: Fake): Fake
		return unrotate(a, p - a.p)
	end,
	PointToWorldSpace = function(a: Fake, p: Fake): Fake
		return a.p + rotate(a, p)
	end,
	VectorToWorldSpace = rotate,
	VectorToObjectSpace = unrotate,
	Lerp = function(a: Fake, b: Fake, t: number): Fake
		return cf(a.p + (b.p - a.p) * t, b.x, b.y, b.z)
	end,
}
CF.__index = function(c: Fake, k: string): any
	if k == NAMES.Position then
		return c.p
	elseif k == "Rotation" then
		return cf(v3(0, 0, 0), c.x, c.y, c.z)
	elseif k == "LookVector" then
		return -c.z
	elseif k == "UpVector" then
		return c.y
	elseif k == "RightVector" then
		return c.x
	elseif k == "X" then
		return c.p.X
	elseif k == "Y" then
		return c.p.Y
	elseif k == "Z" then
		return c.p.Z
	end
	return cfMethods[k]
end
CF.__mul = function(a: Fake, b: Fake): Fake
	if getmetatable(b) == CF then
		return compose(a, b)
	end
	return a.p + rotate(a, b)
end
CF.__add = function(a: Fake, b: Fake): Fake
	return cf(a.p + b, a.x, a.y, a.z)
end
CF.__sub = function(a: Fake, b: Fake): Fake
	return cf(a.p - b, a.x, a.y, a.z)
end
CF.__eq = function(a: Fake, b: Fake): boolean
	return a.p == b.p and a.x == b.x and a.y == b.y and a.z == b.z
end
CF.__tostring = function(c: Fake): string
	return "CF" .. tostring(c.p)
end
local function unit(v: Fake): Fake
	return v / math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
end
local CFrame = table.freeze({
	new = function(a: any, b: any, c: any): Fake
		if type(a) == "number" then
			return cf(v3(a, b, c), X_AXIS, Y_AXIS, Z_AXIS)
		elseif a == nil then
			return cf(v3(0, 0, 0), X_AXIS, Y_AXIS, Z_AXIS)
		end
		return cf(a, X_AXIS, Y_AXIS, Z_AXIS)
	end,
	-- Roblox's: X, then Y, then Z, about the frame's own axes (Rx * Ry * Rz)
	Angles = function(rx: number, ry: number, rz: number): Fake
		local cx, sx, cy, sy, cz, sz =
			math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
		local zero = v3(0, 0, 0)
		local rX = cf(zero, X_AXIS, v3(0, cx, sx), v3(0, -sx, cx))
		local rY = cf(zero, v3(cy, 0, -sy), Y_AXIS, v3(sy, 0, cy))
		local rZ = cf(zero, v3(cz, sz, 0), v3(-sz, cz, 0), Z_AXIS)
		return compose(compose(rX, rY), rZ)
	end,
	fromMatrix = function(p: Fake, x: Fake, y: Fake, z: Fake?): Fake
		return cf(p, x, y, if z ~= nil then z else x:Cross(y))
	end,
	lookAt = function(at: Fake, target: Fake, up: Fake?): Fake
		local back = unit(at - target)
		local right = unit((if up ~= nil then up else Y_AXIS):Cross(back))
		return cf(at, right, back:Cross(right), back)
	end,
})

local C3 = RaveRoblox.C3
C3[NAMES.Brand] = NAMES.Color3
local Color3 = table.freeze({
	new = function(r: number?, g: number?, b: number?): Fake
		return RaveRoblox.color(r or 0, g or 0, b or 0)
	end,
	fromRGB = function(r: number, g: number, b: number): Fake
		return RaveRoblox.color(r / 255, g / 255, b / 255)
	end,
})

-- a NumberSequence or ColorSequence: its Keypoints, from a list of them or from one or two values at its ends
local Sequence = table.freeze({
	new = function(a: any, b: any?): { Keypoints: { { Time: number, Value: any } } }
		if type(a) == "table" and getmetatable(a) == nil then
			return { Keypoints = a }
		end
		return { Keypoints = { { Time = 0, Value = a }, { Time = 1, Value = if b ~= nil then b else a } } }
	end,
})

-- Enum.RenderPriority's item paths' start, whose Value is RaveRoblox.renderPriority's (the render steps' priorities)
local RENDER_PRIORITY_PATH = "Enum.RenderPriority."
local VALUE = "Value"
-- an Enum whose every item is its own dotted name (Enum.RenderPriority's with their Values)
local function enumOf(path: string): any
	return setmetatable({ Name = path }, {
		__index = function(_: any, k: string): any
			if k == VALUE and string.sub(path, 1, #RENDER_PRIORITY_PATH) == RENDER_PRIORITY_PATH then
				return RaveRoblox.renderPriority(string.sub(path, #RENDER_PRIORITY_PATH + 1))
			end
			return enumOf(path .. "." .. k)
		end,
		__tostring = function(): string
			return path
		end,
	})
end

-- instances: the signals any one answers, and a part's Position from its CFrame
local Inst = RaveRoblox.Inst
Inst[NAMES.Brand] = NAMES.Instance
local SIGNAL: { [string]: boolean } = {}
for _, name in NAMES.Signals do
	SIGNAL[name] = true
end
local baseInst = Inst.__index
-- a set property first (the renderers read them every frame), then RaveRoblox's own lookups
Inst.__index = function(o: Fake, k: any): any
	local d = data[o]
	local v = d.props[k]
	if v ~= nil then
		return v
	elseif SIGNAL[k] then
		local s = d[k]
		if s == nil then
			s = RaveRoblox.signal()
			d[k] = s
		end
		return s
	elseif k == NAMES.Position then
		local frame = d.props[NAMES.CFrameProp]
		if frame ~= nil then
			return frame.p
		end
	end
	return baseInst(o, k)
end
-- a property set straight into the record (no log is open here); Parent and Name through RaveRoblox, and a part's
-- Position into its CFrame
local baseNew = Inst.__newindex
Inst.__newindex = function(o: Fake, k: any, v: any)
	local props = data[o].props
	if k == NAMES.Position and props[NAMES.CFrameProp] ~= nil then
		local frame = props[NAMES.CFrameProp]
		props[NAMES.CFrameProp] = cf(v, frame.x, frame.y, frame.z)
	elseif k == NAMES.Parent or k == NAMES.Name then
		baseNew(o, k, v)
	else
		props[k] = v
	end
end
for class in NAMES.Classes do
	RaveRoblox.ISA[class] = { BasePart = true }
end
for class in NAMES.Lights do
	RaveRoblox.ISA[class] = { Light = true }
end
local function keyedSignal(o: Fake, kind: string, name: string): Fake
	local d = data[o]
	local key = kind .. name
	local s = d[key]
	if s == nil then
		s = RaveRoblox.signal()
		d[key] = s
	end
	return s
end
function methods.GetAttributeChangedSignal(o: Fake, name: string): Fake
	return keyedSignal(o, "attr:", name)
end
function methods.GetPropertyChangedSignal(o: Fake, name: string): Fake
	return keyedSignal(o, "prop:", name)
end
function methods.FindFirstAncestorWhichIsA(o: Fake, class: string): Fake?
	local p = data[o].parent
	while p ~= nil do
		if methods.IsA(p, class) then
			return p
		end
		p = data[p].parent
	end
	return nil
end
function methods.FindFirstChildWhichIsA(o: Fake, class: string, recursive: boolean?): Fake?
	for _, c in data[o].children do
		if methods.IsA(c, class) then
			return c
		end
		if recursive == true then
			local found = methods.FindFirstChildWhichIsA(c, class, true)
			if found ~= nil then
				return found
			end
		end
	end
	return nil
end
function methods.GetPivot(o: Fake): Fake
	local frame = data[o].props[NAMES.CFrameProp]
	return if frame ~= nil then frame else CFrame.new()
end

local function fire(signal: Fake, ...: any)
	for _, h: any in table.clone(signal.handlers) do
		if not h.off then
			h.fn(...)
		end
	end
end

function CoordHarnessStadiumRoblox.new(): Env
	local env: Env = {} :: Env
	env.new = RaveRoblox.new
	env.data = data :: any
	env.fire = fire
	env.warns = {}
	env.tags = {}
	env.v3 = v3
	env.cframe = CFrame.new
	env.color = Color3.new
	env.raycast = nil
	local game = RaveRoblox.new(NAMES.DataModel, NAMES.DataModel)
	env.game = game
	local ws = RaveRoblox.new(NAMES.Workspace, NAMES.Workspace, game)
	env.workspace = ws
	local services: { [string]: Fake } = { [NAMES.Workspace] = ws }
	local function service(name: string): Fake
		local s = services[name]
		if s == nil then
			s = RaveRoblox.new(name, name, game)
			services[name] = s
			if name == NAMES.Players then
				RaveRoblox.put(s, NAMES.LocalPlayer, RaveRoblox.new("Player", NAMES.LocalPlayer, s))
			elseif name == NAMES.RunService then
				RaveRoblox.put(s, NAMES.RenderStepped, RaveRoblox.signal())
				RaveRoblox.put(s, NAMES.Heartbeat, RaveRoblox.signal())
			end
		end
		return s
	end
	env.service = service
	function env.tag(instance: Fake, tag: string)
		local list = env.tags[tag]
		if list == nil then
			list = {}
			env.tags[tag] = list
		end
		table.insert(list, instance)
	end
	function methods.GetService(_: Fake, name: string): Fake
		return service(name)
	end
	function methods.GetTagged(_: Fake, tag: string): { Fake }
		return table.clone(env.tags[tag] or {})
	end
	function methods.HasTag(o: Fake, tag: string): boolean
		return table.find(env.tags[tag] or {}, o) ~= nil
	end
	function methods.GetInstanceAddedSignal(_: Fake, tag: string): Fake
		return keyedSignal(game, "added:", tag)
	end
	function methods.GetInstanceRemovedSignal(_: Fake, tag: string): Fake
		return keyedSignal(game, "removed:", tag)
	end
	function methods.GetPlayers(): { Fake }
		return {}
	end
	function methods.Raycast(_: Fake, origin: Fake, direction: Fake, params: Fake): Fake?
		local cast = env.raycast
		return if cast ~= nil then cast(origin, direction, params) else nil
	end
	function methods.BulkMoveTo(_: Fake, parts: { Fake }, frames: { Fake })
		for i, p in parts do
			p.CFrame = frames[i]
		end
	end
	local globals: { [string]: any } = {
		Instance = table.freeze({
			new = function(class: string, parent: Fake?): Fake
				return RaveRoblox.new(class, class, parent)
			end,
		}),
		Vector3 = table.freeze({
			new = function(x: number?, y: number?, z: number?): Fake
				return v3(x or 0, y or 0, z or 0)
			end,
			zero = v3(0, 0, 0),
			one = v3(1, 1, 1),
			xAxis = X_AXIS,
			yAxis = Y_AXIS,
			zAxis = Z_AXIS,
			FromNormalId = function(): Fake
				return v3(0, 0, -1)
			end,
		}),
		CFrame = CFrame,
		Color3 = Color3,
		NumberSequence = Sequence,
		ColorSequence = Sequence,
		NumberSequenceKeypoint = table.freeze({
			new = function(time: number, value: number, envelope: number?): { [string]: number }
				return { Time = time, Value = value, Envelope = envelope or 0 }
			end,
		}),
		ColorSequenceKeypoint = table.freeze({
			new = function(time: number, value: Fake): { [string]: any }
				return { Time = time, Value = value }
			end,
		}),
		NumberRange = RaveRoblox.NumberRange,
		Vector2 = RaveRoblox.Vector2,
		RaycastParams = table.freeze({
			new = function(): { [string]: any }
				return {}
			end,
		}),
		Enum = enumOf("Enum"),
		task = table.freeze({
			spawn = function(fn: (...any) -> ...any, ...: any)
				fn(...)
			end,
			defer = function(fn: (...any) -> ...any, ...: any)
				fn(...)
			end,
			delay = function() end,
			wait = function(): number
				return 0
			end,
		}),
		typeof = function(v: any): string
			local meta = if type(v) == "table" then getmetatable(v) else nil
			local brand = if type(meta) == "table" then rawget(meta, NAMES.Brand) else nil
			return if brand ~= nil then brand else typeof(v)
		end,
		warn = function(...: any)
			local parts: { string } = {}
			for i = 1, select("#", ...) do
				table.insert(parts, tostring((select(i, ...))))
			end
			table.insert(env.warns, table.concat(parts, " "))
		end,
		game = game,
		workspace = ws,
	}
	env.globals = globals
	local base = setmetatable(globals, { __index = BUILTINS })
	function env.load(src: string, name: string, modules: { [any]: any }): any
		local function requireFn(x: any): any
			local key = if type(x) == "string" then (string.match(x, NAMES.Relative) or x) else x
			local m = modules[key]
			assert(
				m ~= nil,
				`CoordHarnessStadiumRoblox: {name} requires {tostring(x)}, which the harness doesn't provide`
			)
			return m
		end
		local chunk, err = loadstring(src, name)
		assert(chunk ~= nil, `CoordHarnessStadiumRoblox: {name} does not compile: {tostring(err)}`)
		setfenv(chunk, setmetatable({ require = requireFn, script = { Name = name } }, { __index = base }) :: any)
		return chunk()
	end
	return env
end

return CoordHarnessStadiumRoblox
