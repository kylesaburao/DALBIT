-- Offline build of the ground district (phase 5o, step A: District.build) with no Roblox runtime: it runs
-- the real Kit (part helpers, Kit.run's joint planner, Kit.structural, Kit.light) and District with its sibling
-- modules over plain stand-ins for Instance, Vector3, CFrame, Enum and the services, and counts parts per family (the
-- chunk names' last word), lights and locks. It catches runtime errors and the planner's assertions.
-- Given its source too, it runs the sound (phase 5o atmosphere): DistrictSound through District.build's call (with a
-- stand-in Traffic model for the street script's clone), and checks its zones, wires and tags.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/context/tests/district.luau kit studio/context/District.luau \
--         studio/context/GroundParts.luau studio/context/DistrictNames.luau studio/context/DistrictSinks.luau \
--         studio/context/DistrictBase.luau studio/context/DistrictDeck.luau studio/context/DistrictPlaza.luau \
--         studio/context/DistrictMarket.luau studio/context/DistrictFurniture.luau
-- and with the sound, its source after those:
--     python3 studio/gates/luau_bundle.py studio/context/tests/district.luau kit studio/context/District.luau \
--         studio/context/GroundParts.luau studio/context/DistrictNames.luau studio/context/DistrictSinks.luau \
--         studio/context/DistrictBase.luau studio/context/DistrictDeck.luau studio/context/DistrictPlaza.luau \
--         studio/context/DistrictMarket.luau studio/context/DistrictFurniture.luau studio/context/DistrictSound.luau \
--         studio/sound/client/StreetSoundNames.luau
-- Prints the counts per family and model kind, then "ALL PASS" or the failures; errors on a failure.
local kitSrc, districtSrc = ...
-- District's sibling modules, in the order each is loaded (each requires only those before it), then the sound's
local SIBLINGS = {
	"GroundParts",
	"DistrictNames",
	"DistrictSinks",
	"DistrictBase",
	"DistrictDeck",
	"DistrictPlaza",
	"DistrictMarket",
	"DistrictFurniture",
}
local siblingSrc = { select(3, ...) }
local soundSrc = siblingSrc[#SIBLINGS + 1]
local namesSrc = siblingSrc[#SIBLINGS + 2]
assert(
	kitSrc and districtSrc and siblingSrc[#SIBLINGS],
	"pass Kit, District.luau and its siblings' sources as arguments (see the header)"
)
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
-- a copy with its properties and attributes, no children (the street script's template)
function Inst:Clone()
	local o = setmetatable({ _p = table.clone(rawget(self, "_p")), _c = {}, _a = table.clone(rawget(self, "_a")) }, Inst)
	rawget(o, "_p").Parent = nil
	return o
end
function Inst:FindFirstChildOfClass(class)
	for _, c in rawget(self, "_c") do
		if c.ClassName == class then
			return c
		end
	end
	return nil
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
	ReplicatedStorage = { DalbitSound = { StreetSoundNames = "StreetSoundNames" } },
	ServerStorage = {
		DalbitBuild = { Kit = "Kit", Build = { Fitout = "Fitout", Furniture = "Furniture", Props = "Props", Hall = "Hall" } },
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
		new = function(xs, xo, ys, yo)
			return { xs, xo, ys, yo }
		end,
	},
	Enum = enumProxy("Enum"),
	NumberRange = {
		new = function(a, b)
			return { Min = a, Max = b }
		end,
	},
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
-- StreetKit's stand-in: the real StreetKit needs the house's Build modules (Fitout, Hall), so the mock harness builds
-- it; here each street piece is one small part where GROUND.street puts it, the lamps and the seokdeung with their
-- lights on the day's hours as StreetKit lights them
local function piece(name)
	return function(m, x, y, z)
		local s = Kit.Detail.DIFFUSER_T
		return Kit.boxAt(m, name, x, y, z + s / 2, s, s, s, 0, Kit.Palette.Stone)
	end
end
local StreetKit = {}
for _, k in { "bench", "bin", "bollard", "planter", "grate", "tree", "cafe", "rack", "board", "crates", "pot", "cart" } do
	StreetKit[k] = piece(k)
end
function StreetKit.lamp(m, x, y, z)
	local p = piece("LampLens")(m, x, y, z)
	Kit.light(p, "StreetLamp")
	Kit.dayNight(p)
end
function StreetKit.lantern(m, x, y, z)
	local p = piece("SeokFire")(m, x, y, z)
	Kit.light(p, "Seokdeung")
	Kit.dayNight(p, Kit.Atmosphere.DayNight.kinds.StreetLamp)
end
function StreetKit.maple(m, t, z)
	piece("Maple")(m, t.x, t.y, z)
end
function StreetKit.trough(m, r, z)
	piece("Trough")(m, (r[1] + r[3]) / 2, (r[2] + r[4]) / 2, z)
end
-- the house's Build modules the places call (5g): stand-ins that put one part at the ground per call into the model
-- they are given and return it (Hall.seokdeung's fire), with what District reads back: Fitout's facings and faces
-- (any), Props.spread's cell centres and Props.disc's top
local function standIn(extra)
	return setmetatable(extra, {
		__index = function(_, name)
			return function(m)
				local p = new("Part")
				p.Name = name
				p.Anchored = true
				p.CFrame = cf(V3.new(0, DistrictPlan.GROUND_Z, 0))
				p.Parent = m
				return m, p
			end
		end,
	})
end
local any = setmetatable({}, {
	__index = function()
		return 0
	end,
})
-- BuildRoot stands in as the mock's ServerStorage.DalbitBuild, since this harness's DalbitContext has no parent
local modules = { Context = Context, DistrictPlan = DistrictPlan, Kit = Kit,
	StreetKit = StreetKit, BuildRoot = services.ServerStorage.DalbitBuild,
	Fitout = standIn({ FACING = any, SIDE_FACE = setmetatable({}, {
		__index = function(_, k)
			return enumProxy("Enum.NormalId." .. k)
		end,
	}) }),
	Furniture = standIn({}), Hall = standIn({}),
	Props = standIn({
		spread = function(a0, a1, n)
			local out = {}
			for i = 1, n do
				table.insert(out, a0 + (i - 1 / 2) * (a1 - a0) / n)
			end
			return out
		end,
		disc = function(m, name, x, y, z, r, h)
			return z + h
		end,
	}) }
local streetSound = new("Script")
streetSound.Name = "StreetSound"
local parent = setmetatable({ StreetSound = streetSound }, {
	__index = function(_, k)
		return modules[k] and k or nil
	end,
})
parent.FindFirstChild = function(_, k)
	-- Shophouse and Traffic are not part of this harness; DistrictSound is when its source is given
	return if k == "DistrictSound" and modules.DistrictSound then k else nil
end
-- a module by its stand-in name, or by a sibling's string path ("./Name")
local function requireFn(x)
	if x == nil then
		error("module absent")
	end
	if type(x) == "string" and string.sub(x, 1, 2) == "./" then
		x = string.sub(x, 3)
	end
	return modules[x]
end
for i, name in SIBLINGS do
	modules[name] = load(siblingSrc[i], name, { Parent = parent }, requireFn)
end
local District = load(districtSrc, "District", { Parent = parent }, requireFn)
if soundSrc then
	assert(namesSrc, "pass StreetSoundNames.luau source after DistrictSound.luau (see the header)")
	modules.StreetSoundNames = load(namesSrc, "StreetSoundNames", {}, requireFn)
	modules.DistrictSound = load(soundSrc, "DistrictSound", { Parent = parent }, requireFn)
end

-- build and count ---------------------------------------------------------------------------------
local folder = new("Folder")
folder.Name = "DalbitDistrict"
-- the stand-in for Traffic.build's model, which DistrictSound clones the street script into
local trafficModel = new("Model")
trafficModel.Name = "Traffic"
trafficModel.Parent = folder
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
local biggest, lampsLocked, lampsBad, dayNight, dayNightBad = 0, 0, 0, 0, 0
local dayNightBy = {} -- tagged part name -> count
-- the band of world heights round GROUND_Z the district's parts may stand in (b1's bound: the market's
-- floor, the ground plate and the moon pool's basin below the street, the deck's guards and the signal arms above)
local BAND = { math.min(-20, DistrictPlan.PLACES.pool_bed - DistrictPlan.GROUND.D.ground_t), 100 }
local outside, firstOutside = 0, nil
-- the sound's models (Sound_<zone>_<cell>, Crossing_<node>) and the stand-in Traffic are checked below
local function isSound(model)
	return string.match(model.Name, "^Sound_") or string.match(model.Name, "^Crossing_")
end
for _, model in folder:GetChildren() do
	if isSound(model) or model == trafficModel then
		continue
	end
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
				if d:GetAttribute("@tag") == Kit.Atmosphere.DayNight.tag then
					dayNight += 1
					dayNightBy[d.Name] = (dayNightBy[d.Name] or 0) + 1
					local kinds = 0
					for kind in Kit.Atmosphere.DayNight.kinds do
						kinds += if d:FindFirstChild(kind) then 1 else 0
					end
					dayNightBad += if kinds == 1 or d:GetAttribute(Kit.Atmosphere.DayNight.attribute) then 0 else 1
				end
				if d:GetAttribute("@tag") == DistrictPlan.TRAFFIC.lamp_tag then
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

-- the brief's five families, each with its count on the full mock build (the real Build modules and StreetKit, 5g)
local groups = {
	{ "streets, curbs and markings", { "Streets" }, 7464 },
	{ "deck, bridges and stairs", { "Deck" }, 2684 },
	{ "plaza, market, pool and canopy", { "Plaza", "PlazaProps" }, 1394 },
	{ "furniture and trees", { "Furniture" }, 12560 },
	{ "signals", { "Signals", "Lamps" }, 1096 },
}
local total, mock = 0, 0
print("family                              parts       mock")
for _, g in groups do
	local n = 0
	for _, f in g[2] do
		n += family[f] or 0
	end
	total += n
	mock += g[3]
	print(string.format("  %-32s %6d   %6d", g[1], n, g[3]))
end
print(string.format("  %-32s %6d   %6d", "total", total, mock))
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
local byName = {}
for name, n in dayNightBy do
	table.insert(byName, name .. " " .. n)
end
table.sort(byName)
print(string.format("day-night lights %d (by part: %s)", dayNight, table.concat(byName, ", ")))
check(dayNight > 0 and dayNightBad == 0, "every day-night light has its hour (one light of a known kind, or OnAt)")

-- the sound ---------------------------------------------------------------------------------------
-- every audio instance in a model; its wires' both ends must be in the same model (an Atomic model streams whole)
local function audio(model)
	local n = { players = 0, emitters = 0, faders = 0, wires = 0, carriers = 0, stray = 0 }
	local inside = {}
	for _, d in model:GetDescendants() do
		inside[d] = true
	end
	for _, d in model:GetDescendants() do
		local c = d.ClassName
		if c == "AudioPlayer" then
			n.players += 1
		elseif c == "AudioEmitter" then
			n.emitters += 1
		elseif c == "AudioFader" then
			n.faders += 1
		elseif c == "Wire" then
			n.wires += 1
			if not (inside[d.SourceInstance] and inside[d.TargetInstance]) then
				n.stray += 1
			end
		elseif isPart(c) then
			n.carriers += 1
		end
	end
	return n
end
local function sum(list)
	local t = { models = 0, players = 0, emitters = 0, faders = 0, wires = 0, carriers = 0, stray = 0, atomic = 0 }
	for _, m in list do
		t.models += 1
		if m.ModelStreamingMode == env.Enum.ModelStreamingMode.Atomic then
			t.atomic += 1
		end
		for k, v in audio(m) do
			t[k] += v
		end
	end
	return t
end
local function report(name, t)
	print(string.format("%s: %d models (%d atomic), %d carriers, %d players, %d emitters, %d faders, %d wires", name,
		t.models, t.atomic, t.carriers, t.players, t.emitters, t.faders, t.wires))
end
if modules.DistrictSound then
	local zones, crossings = {}, {}
	for _, model in folder:GetChildren() do
		if string.match(model.Name, "^Sound_") then
			table.insert(zones, model)
		elseif string.match(model.Name, "^Crossing_") then
			table.insert(crossings, model)
		end
	end
	local z, c = sum(zones), sum(crossings)
	report("street zones", z)
	report("crossings", c)
	local signalled, badCarriers = 0, 0
	for _, nd in DistrictPlan.NODES do
		if nd.signal then
			signalled += 1
		end
	end
	for _, m in crossings do
		for _, d in m:GetChildren() do
			if isPart(d.ClassName) and (d:GetAttribute("@tag") ~= Kit.Sound.Crossing.tag or not d:GetAttribute("Node")
				or not d:GetAttribute("Phase")) then
				badCarriers += 1
			end
		end
	end
	check(z.models > 0 and z.atomic == z.models and c.atomic == c.models, "every sound model is Atomic")
	check(z.stray == 0 and c.stray == 0, "every street wire's ends are in its own model")
	check(z.emitters == z.carriers and z.wires == z.emitters, "a street zone's one player per sound feeds its emitters")
	check(#crossings == signalled and c.players == signalled, "a crossing model and player per signalled node")
	check(badCarriers == 0, "every crossing carrier is tagged with its Node and Phase")
	local s = trafficModel:FindFirstChild("StreetSound")
	check(s ~= nil and s.Enabled == true and s:GetAttribute("HumAsset1") ~= nil and s:GetAttribute("CrossingTag") ~= nil,
		"the street script is cloned into Traffic, enabled, with its attributes")
end
if #failures > 0 then
	error(#failures .. " failure(s)")
end
print("ALL PASS")
