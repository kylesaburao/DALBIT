-- Offline build of the ground district (phase 5o, step A: District.build) with no Roblox runtime: it runs
-- the real Kit (part helpers, Kit.run's joint planner, Kit.structural, Kit.light) and District over plain
-- stand-ins for Instance, Vector3, CFrame, Enum and the services, and counts parts per family (the
-- chunk names' last word), lights and locks. It catches runtime errors and the planner's assertions.
-- Run from the repo root:
--     luau studio/context/tests/district.luau -a "$(cat studio/build/Kit.luau)" "$(cat studio/context/District.luau)"
-- Prints the counts per family and model kind, then "ALL PASS" or the failures; errors on a failure.
local kitSrc, districtSrc = ...
assert(kitSrc and districtSrc, "pass Kit.luau and District.luau source as arguments (see the header)")
local Plan = require("../../build/Plan")
local ContextPlan = require("../ContextPlan")
local DistrictPlan = require("../DistrictPlan")

-- stand-ins --------------------------------------------------------------------------------------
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

local V3 = {}
V3.__index = function(v, k)
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		return V3.new(v.X / m, v.Y / m, v.Z / m)
	elseif k == "Cross" then
		return function(a, b)
			return V3.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
		end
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
V3.__unm = function(a)
	return V3.new(-a.X, -a.Y, -a.Z)
end
function V3.new(x, y, z)
	local v = setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
	for _, c in { v.X, v.Y, v.Z } do
		assert(c == c and math.abs(c) < math.huge, "a Vector3 is not finite")
	end
	return v
end

-- CFrames carry only their position (enough for the counts and the bounds checks).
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

local tags = {}
local Inst = {}
local function isPart(c)
	return c == "Part" or c == "WedgePart" or c == "Seat"
end
Inst.__index = function(t, k)
	local m = rawget(Inst, k)
	if m then
		return m
	end
	local props = rawget(t, "_p")
	return props[k]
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
	elseif k == "Size" and isPart(props.ClassName) then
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
		return isPart(self.ClassName)
	end
	return self.ClassName == class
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
local function new(class)
	local o = setmetatable({ _p = { ClassName = class, Name = class }, _c = {}, _a = {} }, Inst)
	if isPart(class) then
		o.Anchored = false
	end
	return o
end

local services = {
	CollectionService = {
		AddTag = function(_, inst, tag)
			tags[tag] = (tags[tag] or 0) + 1
			rawget(inst, "_a")["@tag"] = tag
		end,
	},
	ServerStorage = {
		DalbitBuild = { Kit = "Kit" },
		FindFirstChild = function()
			return nil
		end,
	},
}
local game = {
	GetService = function(_, name)
		return services[name]
	end,
}

local env = setmetatable({
	game = game,
	Instance = { new = new },
	Vector3 = { new = V3.new, xAxis = V3.new(1, 0, 0), yAxis = V3.new(0, 1, 0), zAxis = V3.new(0, 0, 1) },
	CFrame = {
		new = function(p)
			return cf(type(p) == "table" and p or nil)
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
	},
	Enum = enumProxy("Enum"),
	task = { wait = function() end },
	Random = {
		new = function(seed)
			local state = seed % 2147483648
			return {
				NextNumber = function(_, a, b)
					state = (state * 1103515245 + 12345) % 2147483648
					return a + (b - a) * state / 2147483648
				end,
			}
		end,
	},
}, { __index = _G })

local function load(src, name, scriptObj, requireFn)
	local f = assert(loadstring(src, name))
	local e = setmetatable({ script = scriptObj, require = requireFn }, { __index = env })
	setfenv(f, e)
	return f()
end

local Kit = load(kitSrc, "Kit", { Parent = { Plan = "Plan" } }, function()
	return Plan
end)
-- Context's finishes as stand-ins: any entry is a material and a colour
local Context = { Plan = ContextPlan, Finish = setmetatable({}, {
	__index = function()
		return { "Material", { R = 0, G = 0, B = 0 } }
	end,
}) }
local modules = { Context = Context, DistrictPlan = DistrictPlan, Kit = Kit }
local parent = setmetatable({}, {
	__index = function(_, k)
		return modules[k] and k or nil
	end,
})
parent.FindFirstChild = function(_, k)
	return nil -- Shophouse and Traffic are not part of this harness
end
local District = load(districtSrc, "District", { Parent = parent }, function(x)
	if x == nil then
		error("module absent")
	end
	return modules[x]
end)

-- build and count ---------------------------------------------------------------------------------
local folder = new("Folder")
folder.Name = "DalbitDistrict"
local ok, err = pcall(District.build, folder)
local failures = {}
local function check(c, what)
	print((c and "pass " or "FAIL ") .. what)
	if not c then
		table.insert(failures, what)
	end
end
check(ok, "District.build runs" .. (ok and "" or ": " .. tostring(err)))
if not ok then
	error("District.build failed")
end

local family, kinds, lights, locked, unlockedStruct, seats, models = {}, {}, 0, 0, {}, 0, 0
local biggest, lampsLocked, lampsBad = 0, 0, 0
-- the band of world heights round GROUND_Z the district's parts may stand in (b1's bound: the market's
-- floor and the ground plate below the street, the deck's guards and the signal arms above)
local BAND = { -20, 100 }
local outside, firstOutside = 0, nil
for _, model in folder:GetChildren() do
	models += 1
	local kind = string.match(model.Name, "^(%a+)")
	for _, chunk in model:GetChildren() do
		local fam = string.match(chunk.Name, "_(%a+)%d*$")
		local n = 0
		for _, d in chunk:GetDescendants() do
			if isPart(d.ClassName) then
				n += 1
				-- every part stands at the ground: world Y within the district's band round GROUND_Z
				local y = d.CFrame.Position.Y
				if y < DistrictPlan.GROUND_Z + BAND[1] or y > DistrictPlan.GROUND_Z + BAND[2] then
					outside += 1
					firstOutside = firstOutside or d:GetFullName() .. " at Y " .. y
				end
				if d.Locked then
					locked += 1
				end
				if d.ClassName == "Seat" then
					seats += 1
				end
				if d:GetAttribute("@tag") then
					if d.Locked then
						lampsLocked += 1
					end
					for _, a in { "Node", "Phase", "Approach", "Colour", "LitColor" } do
						if d:GetAttribute(a) == nil then
							lampsBad += 1
						end
					end
				end
			elseif d.ClassName == "SpotLight" or d.ClassName == "PointLight" or d.ClassName == "SurfaceLight" then
				lights += 1
			end
		end
		biggest = math.max(biggest, n)
		family[fam] = (family[fam] or 0) + n
		kinds[kind] = (kinds[kind] or 0) + n
	end
end

-- the brief's five families
local groups = {
	{ "streets, curbs and markings", { "Streets" }, 6293 },
	{ "deck, bridges and stairs", { "Deck" }, 1902 },
	{ "plaza, market, pool and canopy", { "Plaza", "PlazaProps" }, 577 },
	{ "furniture and trees", { "Furniture" }, 1718 },
	{ "signals", { "Signals", "Lamps" }, 1624 },
}
local total, est = 0, 0
print("family                              parts   plan est")
for _, g in groups do
	local n = 0
	for _, f in g[2] do
		n += family[f] or 0
	end
	total += n
	est += g[3]
	print(string.format("  %-32s %6d   %6d", g[1], n, g[3]))
end
print(string.format("  %-32s %6d   %6d", "total", total, est))
local keys = {}
for k in kinds do
	table.insert(keys, k)
end
table.sort(keys)
for _, k in keys do
	print(string.format("  by model kind %-18s %6d", k, kinds[k]))
end
print(string.format("models %d, largest chunk %d parts, lights %d, seats %d, locked parts %d, signal lamps %d",
	models, biggest, lights, seats, locked, tags[DistrictPlan.TRAFFIC.lamp_tag] or 0))
check(biggest <= DistrictPlan.GROUND.D.chunk, "every chunk holds at most D.chunk parts")
check(outside == 0, "every part's world Y lies within GROUND_Z - 20 .. GROUND_Z + 100" ..
	(firstOutside and " (" .. outside .. " outside, e.g. " .. firstOutside .. ")" or ""))
check(lampsLocked == 0, "the signal lamps are unlocked")
check(lampsBad == 0, "every signal lamp carries Node, Phase, Approach, Colour and LitColor")
if #failures > 0 then
	error(#failures .. " failure(s)")
end
print("ALL PASS")
