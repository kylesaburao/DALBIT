--!nocheck
-- (the type checker gives up on the instance stand-in below: "Type inference failed to complete"; lint still runs)
-- Offline build test of Build/Circulation (phase 5c3): runs Circulation.restrooms, .lobby and .stair against a
-- small stand-in for the Roblox instance and CFrame API (no Studio), then checks what they built: every part
-- anchored and finite, the lock split (structure locked, nothing else), every light from Kit.Light, the parts and
-- lights per zone, and the joints gate's audit (Kit.Joint.audit, as studio/gates/joints.luau reads the parts) over
-- each zone's parts: 0 offenders. The modules are passed as source text. Run from the repo root:
--   luau studio/gates/tests/circulation_build_test.luau -a "$(cat studio/build/Plan.luau)" \
--     "$(cat studio/build/Kit.luau)" "$(cat studio/build/Build/Walls.luau)" "$(cat studio/build/Build/Surfaces.luau)" \
--     "$(cat studio/build/Build/Fitout.luau)" "$(cat studio/build/Build/Furniture.luau)" \
--     "$(cat studio/build/Build/Facade.luau)" "$(cat studio/build/Build/Stair.luau)" \
--     "$(cat studio/build/Build/Circulation.luau)"
-- Stair.luau must carry Stair.guardRuns, and Plan GUARD_JOINT_W and GUARD_JOINT_E (both 5j-shell's); before that
-- merge pass that branch's Stair.luau and a Plan with its two GUARD_JOINT lines added.
-- An optional tenth argument is another Kit's source whose Kit.Joint audits the parts instead (a branch with a newer
-- joints gate, before it is merged).
-- Prints the counts, one line per check and "ALL PASS" or the failures; errors on a failure.
local args: { string } = { ... }
local NAMES = { "Plan", "Kit", "Walls", "Surfaces", "Fitout", "Furniture", "Facade", "Stair", "Circulation" }
local SRC: { [string]: string } = {}
for i, n in NAMES do
	SRC[n] = assert(args[i], "pass the module sources in order: " .. table.concat(NAMES, ", "))
end

-- Vector3 ---------------------------------------------------------------------------------------
local V3: any = {}
V3.__index = function(v, k)
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		return V3.new(v.X / m, v.Y / m, v.Z / m)
	elseif k == "Dot" then
		return function(a, b)
			return a.X * b.X + a.Y * b.Y + a.Z * b.Z
		end
	elseif k == "Cross" then
		return function(a, b)
			return V3.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
		end
	end
	return nil
end
function V3.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, __v3 = true }, V3)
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
	if type(b) == "number" then
		return V3.new(a.X * b, a.Y * b, a.Z * b)
	end
	return V3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3.__div = function(a, b)
	return V3.new(a.X / b, a.Y / b, a.Z / b)
end
V3.__unm = function(a)
	return V3.new(-a.X, -a.Y, -a.Z)
end
local Vector3 = { new = V3.new, xAxis = V3.new(1, 0, 0), yAxis = V3.new(0, 1, 0), zAxis = V3.new(0, 0, 1),
	zero = V3.new(0, 0, 0) }

-- CFrame: a position and a rotation given by its three columns (right, up, back) --------------------
local CF: any = {}
local function cf(p, x, y, z)
	return setmetatable({ Position = p, XVector = x, YVector = y, ZVector = z, __cf = true }, CF)
end
local function rot(c, v) -- the rotation part applied to v
	return c.XVector * v.X + c.YVector * v.Y + c.ZVector * v.Z
end
CF.__index = function(c, k)
	if k == "Inverse" then
		return function(a)
			local x, y, z = a.XVector, a.YVector, a.ZVector
			-- the transpose's columns
			local nx, ny, nz = V3.new(x.X, y.X, z.X), V3.new(x.Y, y.Y, z.Y), V3.new(x.Z, y.Z, z.Z)
			local inv = cf(V3.new(0, 0, 0), nx, ny, nz)
			return cf(-rot(inv, a.Position), nx, ny, nz)
		end
	elseif k == "PointToObjectSpace" then
		return function(a, v)
			return a:Inverse() * v
		end
	elseif k == "LookVector" then
		return -c.ZVector
	elseif k == "X" then
		return c.Position.X
	elseif k == "Y" then
		return c.Position.Y
	elseif k == "Z" then
		return c.Position.Z
	end
	return nil
end
CF.__mul = function(a, b)
	if b.__v3 then
		return rot(a, b) + a.Position
	end
	return cf(rot(a, b.Position) + a.Position, rot(a, b.XVector), rot(a, b.YVector), rot(a, b.ZVector))
end
CF.__add = function(a, v)
	return cf(a.Position + v, a.XVector, a.YVector, a.ZVector)
end
local CFrame: any = {}
function CFrame.new(x, y, z)
	local p = type(x) == "table" and x or V3.new(x, y, z)
	return cf(p, V3.new(1, 0, 0), V3.new(0, 1, 0), V3.new(0, 0, 1))
end
function CFrame.fromMatrix(p, vx, vy, vz)
	vz = vz or vx:Cross(vy)
	return cf(p, vx, vy, vz)
end
local function rx(a)
	local c, s = math.cos(a), math.sin(a)
	return cf(Vector3.zero, V3.new(1, 0, 0), V3.new(0, c, s), V3.new(0, -s, c))
end
local function ry(a)
	local c, s = math.cos(a), math.sin(a)
	return cf(Vector3.zero, V3.new(c, 0, -s), V3.new(0, 1, 0), V3.new(s, 0, c))
end
local function rz(a)
	local c, s = math.cos(a), math.sin(a)
	return cf(Vector3.zero, V3.new(c, s, 0), V3.new(-s, c, 0), V3.new(0, 0, 1))
end
function CFrame.Angles(a, b, c)
	return rx(a) * ry(b) * rz(c)
end
function CFrame.fromAxisAngle(axis, a)
	assert(axis.X == 0 and axis.Z == 0, "only vertical axes in this stand-in")
	return ry(a * (axis.Y >= 0 and 1 or -1))
end
function CFrame.lookAt(at, target, up)
	local look = (target - at).Unit
	local right = look:Cross(up or Vector3.yAxis).Unit
	local u = right:Cross(look)
	return cf(at, right, u, -look)
end

-- instances ---------------------------------------------------------------------------------------
local BASEPARTS = { Part = true, WedgePart = true, Seat = true, SpawnLocation = true, UnionOperation = true }
local LIGHTS = { SpotLight = true, PointLight = true, SurfaceLight = true }
local Inst: any = {}
local function newInstance(class)
	local o = { ClassName = class, Name = class, _children = {}, _attrs = {}, _props = {} }
	if BASEPARTS[class] then
		o._props.Anchored = false
		o._props.Locked = false
		o._props.CanCollide = true
		o._props.CastShadow = true
		o._props.Transparency = 0
	end
	return setmetatable(o, Inst)
end
Inst.__index = function(o, k)
	local m = rawget(Inst, k)
	if m then
		return m
	end
	if k == "Parent" then
		return rawget(o, "_parent")
	end
	local v = o._props[k]
	if v ~= nil then
		return v
	end
	for _, c in o._children do
		if c.Name == k then
			return c
		end
	end
	return nil
end
Inst.__newindex = function(o, k, v)
	if k == "Parent" then
		local old = rawget(o, "_parent")
		if old then
			for i, c in old._children do
				if c == o then
					table.remove(old._children, i)
					break
				end
			end
		end
		rawset(o, "_parent", v)
		if v then
			table.insert(v._children, o)
		end
		return
	end
	if k == "Name" or k == "ClassName" then
		rawset(o, k, v)
		return
	end
	o._props[k] = v
end
function Inst.IsA(o, class)
	if class == "BasePart" then
		return BASEPARTS[o.ClassName] == true
	elseif class == "Light" then
		return LIGHTS[o.ClassName] == true
	end
	return o.ClassName == class
end
function Inst.GetChildren(o)
	return table.clone(o._children)
end
function Inst.GetDescendants(o)
	local out = {}
	local function walk(n)
		for _, c in n._children do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(o)
	return out
end
function Inst.FindFirstChild(o, name)
	for _, c in o._children do
		if c.Name == name then
			return c
		end
	end
	return nil
end
function Inst.SetAttribute(o, k, v)
	o._attrs[k] = v
end
function Inst.GetAttribute(o, k)
	return o._attrs[k]
end
function Inst.AddTag(o, tag)
	o._attrs["tag:" .. tag] = true
end
function Inst.Clone(o)
	local c = newInstance(o.ClassName)
	c.Name = o.Name
	return c
end
function Inst.GetFullName(o)
	local parts, n = {}, o
	while n do
		table.insert(parts, 1, n.Name)
		n = rawget(n, "_parent")
	end
	return table.concat(parts, ".")
end
local Instance = { new = newInstance }

-- the environment and the module tree ------------------------------------------------------------
local function enumProxy(path)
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
local RandomShim = {}
function RandomShim.new(seed)
	local state = (seed or 1) % 2147483647
	return {
		NextNumber = function(_, a, b)
			state = (state * 48271) % 2147483647
			return a + (b - a) * state / 2147483647
		end,
	}
end
local loaded: any = {}
local env: any
local function node(name: string, parent: any): any
	return { Name = name, Parent = parent, _module = name }
end
local root: any = { Name = "DalbitBuild" }
local buildNode: any = node("Build", root)
root.Plan, root.Kit, root.Build = node("Plan", root), node("Kit", root), buildNode
for _, n in NAMES do
	if n ~= "Plan" and n ~= "Kit" then
		buildNode[n] = node(n, buildNode)
	end
end
buildNode.DoorSwing = newInstance("Script")
buildNode.DoorSwing.Name = "DoorSwing"
local function req(n: any): any
	local name = n._module
	if loaded[name] == nil then
		local f: any = assert(loadstring(SRC[name], name))
		local fenv: any = setmetatable({ script = n }, { __index = env })
		setfenv(f, fenv)
		loaded[name] = f()
	end
	return loaded[name]
end
local globals: any = {
	require = req,
	Color3 = {
		fromRGB = function(r, g, b)
			return { R = r / 255, G = g / 255, B = b / 255 }
		end,
		new = function(r, g, b)
			return { R = r, G = g, B = b }
		end,
	},
	Enum = enumProxy("Enum"),
	Vector3 = Vector3,
	CFrame = CFrame,
	Instance = Instance,
	UDim2 = {
		fromScale = function(x, y)
			return { x, y }
		end,
		-- the lobby directory's text box and Kit.fitLine's rows
		new = function(xs, xo, ys, yo)
			return { xs, xo, ys, yo }
		end,
		fromOffset = function(x, y)
			return { 0, x, 0, y }
		end,
	},
	Random = RandomShim,
	-- Walls.swing's door sounds (5d): an emitter's distance bounds
	NumberRange = { new = function(a, b)
		return { Min = a, Max = b or a }
	end },
	task = { wait = function() end },
}
env = setmetatable(globals, { __index = _G })

local Kit = req(root.Kit)
local C = req(buildNode.Circulation)
local Joint = Kit.Joint
if args[#NAMES + 1] then
	SRC.AuditKit = args[#NAMES + 1]
	Joint = req(node("AuditKit", root)).Joint
end

-- checks ----------------------------------------------------------------------------------------
local failures, checks = {}, 0
local function check(ok, what)
	checks += 1
	print((ok and "pass " or "FAIL ") .. what)
	if not ok then
		table.insert(failures, what)
	end
end
local function finite(v)
	return v == v and v ~= math.huge and v ~= -math.huge
end
-- a part as the joints gate reads it (studio/gates/joints.luau): world centre, axes, size, finish key; nil for a
-- part it leaves out (invisible, or a ball)
local function record(p)
	if p.Transparency >= 1 then
		return nil
	end
	local c = p.CFrame
	local shape = p.ClassName == "WedgePart" and "Wedge" or "Block"
	local sh = p.Shape and tostring(p.Shape) or ""
	if sh:find("Ball") then
		return nil
	elseif sh:find("Cylinder") then
		shape = "Cylinder"
	end
	local function v(x)
		return { x.X, x.Y, x.Z }
	end
	return { path = p:GetFullName(), shape = shape, pos = v(c.Position), axes = { v(c.XVector), v(c.YVector), v(c.ZVector) },
		size = { p.Size.X, p.Size.Y, p.Size.Z }, key = tostring(p.Material) .. string.format(":%.4f,%.4f,%.4f", p.Color.R,
			p.Color.G, p.Color.B) }
end

local zones = {
	{ "Main/Restrooms", function(f)
		C.restrooms(f, "main")
	end },
	{ "Lower/Restrooms", function(f)
		C.restrooms(f, "lower")
	end },
	{ "Main/Lobby", function(f)
		C.lobby(f, "main")
	end },
	{ "Lower/Lobby", function(f)
		C.lobby(f, "lower")
	end },
	{ "Main/Stair", function(f)
		C.stair(f)
	end },
}
local total, totalLights, totalShadow = 0, 0, 0
for _, z in zones do
	local f = newInstance("Folder")
	f.Name = z[1]
	local ok, err = pcall(z[2], f)
	check(ok, z[1] .. ": builds" .. (ok and "" or (": " .. tostring(err))))
	if ok then
		local parts, lights, shadow, locked, structural, bad = 0, 0, 0, 0, 0, {}
		local records = {}
		for _, d in f:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
				local s, p = d.Size, d.CFrame
				if not (d.Anchored and s and p and finite(s.X) and finite(s.Y) and finite(s.Z) and s.X > 0 and s.Y > 0
					and s.Z > 0 and finite(p.Position.X) and finite(p.Position.Y) and finite(p.Position.Z)) then
					table.insert(bad, d:GetFullName())
				end
				local isStructural = d:GetAttribute(Kit.STRUCTURAL) == true
				if isStructural then
					structural += 1
				end
				if d.Locked then
					locked += 1
				end
				if d.Locked ~= isStructural then
					table.insert(bad, "lock " .. d:GetFullName())
				end
				local r = record(d)
				if r then
					table.insert(records, r)
				end
			elseif d:IsA("Light") then
				lights += 1
				check(Kit.Light[d.Name] ~= nil, z[1] .. ": light " .. d.Name .. " is a Kit.Light type")
				if d.Shadows then
					shadow += 1
				end
			elseif d:IsA("TextLabel") then
				check(not string.find(d.Text, "·"), z[1] .. ": no middle dot in " .. d.Text:gsub("\n", " / "))
			elseif d:IsA("Attachment") then
				-- a swing door's prompt sits inside its leaf (Walls.swing places it in the parked leaf's frame)
				local p, s = d.Position, d.Parent.Size
				check(math.abs(p.X) <= s.X / 2 and math.abs(p.Y) <= s.Y / 2 and math.abs(p.Z) <= s.Z / 2,
					string.format("%s: %s's prompt inside its leaf (%.2f, %.2f, %.2f)", z[1], d.Parent:GetFullName(), p.X,
						p.Y, p.Z))
			end
		end
		total += parts
		totalLights += lights
		totalShadow += shadow
		print(string.format("  %s: %d parts (%d structural, locked), %d lights (%d shadowed)", z[1], parts, structural,
			lights, shadow))
		check(#bad == 0, z[1] .. ": every part anchored, sized and placed, locked exactly when structural"
			.. (#bad > 0 and (": " .. table.concat(bad, ", ", 1, math.min(#bad, 5))) or ""))
		local a = Joint.audit(records, { up = { 0, 1, 0 } })
		for k, o in a.offenders do
			if k <= 10 then
				print(string.format("    offender %s %s / %s gap %.3f plane %.3f height %.3f", o.kind, o.a, o.b, o.gap,
					o.plane, o.height))
			end
		end
		check(#a.offenders == 0, string.format("%s: joints audit, %d members, 0 offenders (%d)", z[1], a.members,
			#a.offenders))
	end
end
print(string.format("total: %d parts, %d lights (%d shadowed)", total, totalLights, totalShadow))
print(string.format("%d checks, %d failures", checks, #failures))
if #failures > 0 then
	error("FAILED: " .. table.concat(failures, "; "))
end
print("ALL PASS")
