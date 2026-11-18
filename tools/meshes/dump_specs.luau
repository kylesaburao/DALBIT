-- Dumps every item's parts spec as JSON for the Blender mesh pipeline (tools/meshes/README.md): per item id with a
-- spec, its slot frame, its unit in studs, and every piece of ProfileParts.pieces(spec, 1) (item units) with its
-- resolved finish. It runs the real Kit, ProfileParts and Catalogue sources on small Vector3 / CFrame stand-ins (their
-- maths as Roblox's, the same as studio/services/ReplicatedStorage/DalbitProfile/tests/parts.luau). Run by
-- tools/meshes/dump_specs.py, which passes the sources in as `...` through studio/gates/luau_bundle.py's bundle text:
-- Plan, Kit, ProfileParts, Catalogue, then ProfileParts' siblings as require path and source pairs (dump_specs.py
-- SIBLINGS, each before the ones that require it; an empty source is one an older ref lacks). The JSON goes to stdout.
local planSrc, kitSrc, partsSrc, catSrc = ...
local siblingArgs = { select(5, ...) }
assert(planSrc and kitSrc and partsSrc and catSrc, "pass Plan, Kit, ProfileParts and Catalogue source")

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
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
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
		return V3.new(a * b.X, a * b.Y, a * b.Z)
	elseif type(b) == "number" then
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
local Vector3 = { new = V3.new, zero = V3.new(0, 0, 0), xAxis = V3.new(1, 0, 0), yAxis = V3.new(0, 1, 0),
	zAxis = V3.new(0, 0, 1) }

-- ---------------------------------------------------------------- CFrame: a position and three unit columns
local CF = {}
local function cf(p, x, y, z)
	return setmetatable({ p = p, x = x, y = y, z = z }, CF)
end
local function rot(c, v)
	return c.x * v.X + c.y * v.Y + c.z * v.Z
end
CF.__index = function(c, k)
	if k == "Position" then
		return c.p
	end
	return rawget(CF, k)
end
CF.__mul = function(a, b)
	if getmetatable(b) == V3 then
		return a.p + rot(a, b)
	end
	return cf(a.p + rot(a, b.p), rot(a, b.x), rot(a, b.y), rot(a, b.z))
end
local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local CFrame = {}
function CFrame.new(a, b, c)
	if getmetatable(a) == V3 then
		return cf(a, X, Y, Z)
	end
	return cf(V3.new(a or 0, b or 0, c or 0), X, Y, Z)
end
CFrame.identity = CFrame.new()
local function rx(t)
	return cf(Vector3.zero, X, V3.new(0, math.cos(t), math.sin(t)), V3.new(0, -math.sin(t), math.cos(t)))
end
local function ry(t)
	return cf(Vector3.zero, V3.new(math.cos(t), 0, -math.sin(t)), Y, V3.new(math.sin(t), 0, math.cos(t)))
end
local function rz(t)
	return cf(Vector3.zero, V3.new(math.cos(t), math.sin(t), 0), V3.new(-math.sin(t), math.cos(t), 0), Z)
end
function CFrame.Angles(a, b, c)
	return rx(a) * ry(b) * rz(c)
end
function CFrame.lookAt(at, target, up)
	local look = (target - at).Unit
	local right = look:Cross(up or Y).Unit
	return cf(at, right, right:Cross(look), -look)
end
function CFrame.fromMatrix(p, vx, vy, vz)
	return cf(p, vx, vy, vz or vx:Cross(vy).Unit)
end

-- ---------------------------------------------------------------- Kit, ProfileParts, Catalogue
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local Colour = {}
Colour.__index = Colour
local function colour(r, g, b)
	return setmetatable({ R = r, G = g, B = b }, Colour)
end
function Colour.Lerp(a, b, t)
	return colour(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
end
local EnumStub = { PartType = { Block = "Block", Cylinder = "Cylinder", Ball = "Ball" }, SurfaceType = { Smooth = "Smooth" } }
local modules = {}
local function load(src, name, extra)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = { fromRGB = function(r, g, b) return colour(r / 255, g / 255, b / 255) end, new = colour },
		Enum = enumProxy("Enum"),
		Vector3 = Vector3,
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")
local Catalogue = load(catSrc, "Catalogue")
for i = 1, #siblingArgs, 2 do
	local name, src = siblingArgs[i], siblingArgs[i + 1]
	if src ~= "" then
		modules[name] = load(src, name)
	end
end
local ProfileParts = load(partsSrc, "ProfileParts")
local penv = getfenv(ProfileParts.pieces)
penv.Vector3, penv.CFrame, penv.Enum = Vector3, CFrame, EnumStub

-- ---------------------------------------------------------------- JSON
local function isList(t)
	return #t > 0 or next(t) == nil
end
local function round(n)
	return math.floor(n * 1e6 + 0.5) / 1e6
end
local function encode(v): string
	local t = type(v)
	if t == "number" then
		return tostring(round(v))
	elseif t == "string" then
		return string.format("%q", v)
	elseif t == "boolean" then
		return tostring(v)
	elseif t == "table" then
		local out = {}
		if isList(v) then
			for _, x in v do
				table.insert(out, encode(x))
			end
			return "[" .. table.concat(out, ",") .. "]"
		end
		local keys = {}
		for k in v do
			table.insert(keys, k)
		end
		table.sort(keys)
		for _, k in keys do
			table.insert(out, string.format("%q:%s", k, encode(v[k])))
		end
		return "{" .. table.concat(out, ",") .. "}"
	end
	error("cannot encode " .. t)
end

-- ---------------------------------------------------------------- dump
local function last(enumValue): string
	return (string.match(enumValue.Name, "[^.]+$"))
end

local function vec(v)
	return { v.X, v.Y, v.Z }
end

-- a CFrame as a position and a 3x3 rotation, row-major: row i is the i-th world component of the three columns
local function cfOut(c)
	local p = c.p
	return {
		pos = vec(p),
		rot = { { c.x.X, c.y.X, c.z.X }, { c.x.Y, c.y.Y, c.z.Y }, { c.x.Z, c.y.Z, c.z.Z } },
	}
end

local finishes = {}
local function finishOut(name)
	if not finishes[name] then
		local f = ProfileParts.finish(Kit, name)
		finishes[name] = {
			material = last(f[1]),
			rgb = { f[2].R * 255, f[2].G * 255, f[2].B * 255 },
			transparency = f.Transparency,
			reflectance = f.Reflectance,
		}
	end
	return finishes[name]
end

local function pieceOut(r, isStand)
	return {
		name = r.name, class = r.class, shape = r.shape, size = vec(r.size), cf = cfOut(r.cf), finish = r.finish,
		resolved = finishOut(r.finish), fx = r.fx, fxTo = r.fxTo, liquid = r.liquid == true, stand = isStand,
	}
end

local rigSizes = Kit.Profile.Display.Rig
local items = {}
local ids = {}
for id in Catalogue.Parts do
	table.insert(ids, id)
end
table.sort(ids)
for _, id in ids do
	local spec = ProfileParts.spec(Catalogue, id)
	if spec and spec.pieces then
		local axis = spec.unit
		local unitName = spec.on
		local frame = { on = spec.on, anchor = spec.anchor, house = spec.house }
		local unitStuds
		if spec.house then
			local base = Kit.Profile.FlairBase[spec.house]
			unitStuds = base.size[axis]
			unitName = spec.house
			frame.lean = base.lean
			frame.houseSize = vec(base.size)
		else
			if type(axis) == "table" then
				unitName, axis = axis[1], axis[2]
			end
			unitStuds = rigSizes[unitName][axis]
			frame.partSize = vec(rigSizes[spec.on])
		end
		frame.unit = { part = unitName, axis = axis, studs = unitStuds }
		local pieces = {}
		for _, r in ProfileParts.pieces(spec, 1) do
			table.insert(pieces, pieceOut(r, false))
		end
		if spec.stand then
			for _, r in ProfileParts.pieces({ pieces = spec.stand }, 1) do
				table.insert(pieces, pieceOut(r, true))
			end
		end
		local item = Catalogue.Items[id]
		items[id] = { slot = spec.slot, name = item and item.name, frame = frame, pieces = pieces }
	end
end

print(encode({ items = items, finishes = finishes }))
