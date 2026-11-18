-- The harness studio/build/tests/sky_car.luau hands to build_mock_test.luau's mock (its EXTRA.harness), run once the
-- mock has built the Building. Not a suite: sky_car.luau runs it. It gets the mock's context and the test's sources (by
-- key, as MockSources keys them), sets the sky car's modules in the mock where the place holds them
-- (ReplicatedStorage.DalbitSkyCar's SkyCarNames, SkyCarRig, SkyCarTypes and SkyCarVec,
-- ServerScriptService.DalbitSkyCar's SkyCarModel, SkyCarBuild, SkyCarMass, SkyCarBodies and SkyCarBodyGroups, the
-- client's SkyCarMotion and what it requires, and ReplicatedStorage.DalbitShared's Kit, Plan and Scope), gives the mock's HttpService a JSONDecode (a
-- plain JSON parser, below), records each UnionAsync and SubtractAsync call (its base and its other parts) beside the
-- mock's own, builds the template (Build/SkyCar.template) into ServerStorage twice (g: the second build replaces the
-- first, one template under ServerStorage), and hands its context (the template, its names, the recipes decoded here,
-- SkyCarModel's map and the geometry helpers) in one table to the chunks that check it, in this order, each through
-- this harness's check (each chunk's header lists its checks):
--   tests/sky_car_elements.luau  (a) to (c): every recipe element and added entry, its primitives, parts and struts;
--   tests/sky_car_names.luau     (d) to (f): the runtime names, the rigs' attributes and the frame;
--   tests/sky_car_model.luau     (h), (o), (i), (m): the template against SkyCarModel, SkyCarRig and the CSG calls;
--   tests/sky_car_trim.luau      (n): the trim's dressing and placement;
--   tests/sky_car_assembly.luau  (j), (k), (l): a car's assembly, its modes and its client pose.
-- Prints one line per check, the template's instance count, and returns 0; errors on the first failure.
local ctx, sources = ...
local env, m, req, kit = ctx.env, ctx.methods, ctx.requireModule, ctx.kit
local Vector3, Enum = env.Vector3, env.Enum
local new = env.Instance.new
local game = env.game

-- studs and unit-vector components: float error only
local TOL = 1e-9
local RECIPES_KEY = "SkyCarRecipes.luau"
local SHARED = {
	SkyCarTypes = "../services/ReplicatedStorage/DalbitSkyCar/SkyCarTypes.luau",
	SkyCarVec = "../services/ReplicatedStorage/DalbitSkyCar/SkyCarVec.luau",
	SkyCarRig = "../services/ReplicatedStorage/DalbitSkyCar/SkyCarRig.luau",
	SkyCarNames = "../services/ReplicatedStorage/DalbitSkyCar/SkyCarNames.luau",
}
local SERVER = {
	SkyCarModel = "../services/ServerScriptService/DalbitSkyCar/SkyCarModel.luau",
	SkyCarBuild = "../services/ServerScriptService/DalbitSkyCar/SkyCarBuild.luau",
	SkyCarMass = "../services/ServerScriptService/DalbitSkyCar/SkyCarMass.luau",
	SkyCarBodies = "../services/ServerScriptService/DalbitSkyCar/SkyCarBodies.luau",
	SkyCarBodyGroups = "../services/ServerScriptService/DalbitSkyCar/SkyCarBodyGroups.luau",
}
-- the client's car motion and its requires, beside SHARED in ReplicatedStorage.DalbitSkyCar
local MOTION = {
	SkyCarMotion = "../services/ReplicatedStorage/DalbitSkyCar/SkyCarMotion.luau",
	SkyCarPadLights = "../services/ReplicatedStorage/DalbitSkyCar/SkyCarPadLights.luau",
	SkyCarPath = "../services/ReplicatedStorage/DalbitSkyCar/SkyCarPath.luau",
	SkyCarPose = "../services/ReplicatedStorage/DalbitSkyCar/SkyCarPose.luau",
	SkyCarFlight = "../services/ReplicatedStorage/DalbitSkyCar/SkyCarFlight.luau",
	SkyCarFlown = "../services/ReplicatedStorage/DalbitSkyCar/SkyCarFlown.luau",
	SkyCarProbe = "../services/ReplicatedStorage/DalbitSkyCar/SkyCarProbe.luau",
	SkyCarSteer = "../services/ReplicatedStorage/DalbitSkyCar/SkyCarSteer.luau",
	SkyCarPilotNames = "../services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotNames.luau",
}
local SCOPE_KEY = "../services/ReplicatedStorage/DalbitShared/Scope.luau"
-- the recipes' counts (brief 68 item 76: the accepted Lens car)
local UNIONS, PRIMS, PARTS = 36, 199, 73
-- each op's cuts deep in the built union: the adds none, the negates and the tool-adds one, the tool-negates two
local DEPTH = { add = 0, negate = 1, ["tool-add"] = 1, ["tool-negate"] = 2 }
local STAGES = { "add", "negate", "tool-add", "tool-negate" }
local MOVING = { hinge = true, swivel = true, slide = true }
local CLASS = { Part = "Part", Union = "UnionOperation", Seat = "Seat", Model = "Model", Attachment = "Attachment" }

local passed = 0
local function check(ok, what)
	if not ok then
		error("FAIL " .. what, 2)
	end
	print("ok    " .. what)
	passed += 1
end

-- ---------------------------------------------------------------- JSON
-- A plain JSON parser (objects, arrays, strings with their escapes, numbers, true, false, null): the mock's
-- HttpService:JSONDecode and the test's own read of the recipes.
local ESCAPES = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }
local function decode(text)
	local i = 1
	local function skip()
		i = string.find(text, "[^ \t\r\n]", i) or #text + 1
	end
	local function at()
		return string.sub(text, i, i)
	end
	local function str()
		assert(at() == '"', "json: no string at " .. i)
		i += 1
		local out = {}
		while at() ~= '"' do
			if at() == "\\" then
				local e = string.sub(text, i + 1, i + 1)
				if e == "u" then
					local code = assert(tonumber(string.sub(text, i + 2, i + 5), 16), "json: bad \\u escape at " .. i)
					table.insert(out, utf8.char(code))
					i += 6
				else
					table.insert(out, assert(ESCAPES[e], "json: bad escape at " .. i))
					i += 2
				end
			else
				local j = assert(string.find(text, '["\\]', i), "json: an open string at " .. i)
				table.insert(out, string.sub(text, i, j - 1))
				i = j
			end
		end
		i += 1
		return table.concat(out)
	end
	local value
	local function list(close, item)
		i += 1
		skip()
		if at() == close then
			i += 1
			return
		end
		while true do
			item()
			skip()
			local sep = at()
			i += 1
			if sep == close then
				return
			end
			assert(sep == ",", "json: no comma at " .. i - 1)
		end
	end
	function value()
		skip()
		local c = at()
		if c == "{" then
			local t = {}
			list("}", function()
				skip()
				local k = str()
				skip()
				assert(at() == ":", "json: no colon at " .. i)
				i += 1
				t[k] = value()
			end)
			return t
		elseif c == "[" then
			local t, n = {}, 0
			list("]", function()
				n += 1
				t[n] = value()
			end)
			return t
		elseif c == '"' then
			return str()
		end
		for word, v in { ["true"] = true, ["false"] = false, null = "null" } do
			if string.sub(text, i, i + #word - 1) == word then
				i += #word
				return if v == "null" then nil else v
			end
		end
		local s, e = string.find(text, "^-?[%d%.eE+-]+", i)
		assert(s ~= nil, "json: no value at " .. i)
		i = e + 1
		return tonumber(string.sub(text, s, e))
	end
	local v = value()
	skip()
	assert(i > #text, "json: text after the value at " .. i)
	return v
end

-- ---------------------------------------------------------------- the mock's sky car
local function module(name, key, parent)
	local ms = new("ModuleScript")
	ms.Name = name
	rawset(ms, "__source", (assert(sources[key], "sky_car_harness: no source " .. key)))
	ms.Parent = parent
	return ms
end
local function folderIn(service, names)
	local f = new("Folder")
	f.Parent = m.GetService(game, service)
	for name, key in names do
		module(name, key, f)
	end
	return f
end
local shared = folderIn("ReplicatedStorage", SHARED)
local server = folderIn("ServerScriptService", SERVER)
local SkyCarNames = req(m.FindFirstChild(shared, "SkyCarNames"))
local folderName = SkyCarNames.Folder.SkyCar
shared.Name, server.Name = folderName, folderName
local SkyCarVec = req(m.FindFirstChild(shared, "SkyCarVec"))
local SkyCarRig = req(m.FindFirstChild(shared, "SkyCarRig"))
local SkyCarModel = req(m.FindFirstChild(server, "SkyCarModel"))
local Kit = req(m.FindFirstChild(kit, "Kit"))

local recipesText = req(m.FindFirstChild(kit, string.match(RECIPES_KEY, "^(%w+)")))
local R = decode(recipesText)
check(type(R) == "table" and #R.unions == UNIONS and #R.parts == PARTS, "the recipes decode: 36 unions and 73 parts")
local SkyCarAdditions = req(m.FindFirstChild(kit, "SkyCarAdditions"))
local ADD = SkyCarAdditions.entries(R.unions)
-- every entry the build makes an element of: the recipes' and the additions'
local ALL_UNIONS, ALL_PARTS = table.clone(R.unions), table.clone(R.parts)
table.move(ADD.unions, 1, #ADD.unions, #ALL_UNIONS + 1, ALL_UNIONS)
table.move(ADD.parts, 1, #ADD.parts, #ALL_PARTS + 1, ALL_PARTS)
m.JSONDecode = function(_, text)
	return decode(text)
end

-- each CSG call's result, its kind, its base and its other parts and the collision fidelity it was made with, beside
-- the mock's own
local made = {}
local subtract = m.SubtractAsync
m.SubtractAsync = function(o, others, fidelity)
	local u = subtract(o, others)
	made[u] = { cut = true, base = o, others = table.clone(others), fidelity = fidelity }
	return u
end
m.UnionAsync = function(o, others, fidelity)
	local u = subtract(o, others)
	made[u] = { cut = false, base = o, others = table.clone(others), fidelity = fidelity }
	return u
end

-- ---------------------------------------------------------------- build
local SkyCar = req(m.FindFirstChild(m.FindFirstChild(kit, "Build"), "SkyCar"))
local storage = m.GetService(game, "ServerStorage")
SkyCar.template(storage)
local template = SkyCar.template(storage)
local count = 0
for _, c in m.GetChildren(storage) do
	if c.Name == Kit.SkyCar.Names.Template then
		count += 1
	end
end
check(count == 1 and template.__props.Parent == storage, "(g) a second build replaces the first: one template")

local P, ATTR = SkyCarNames.Part, SkyCarNames.Attr
local descendants = m.GetDescendants(template)
local byName = {}
for _, d in descendants do
	byName[d.Name] = byName[d.Name] or {}
	table.insert(byName[d.Name], d)
end
local function one(name)
	local list = byName[name]
	return if list ~= nil and #list == 1 then list[1] else nil
end

-- ---------------------------------------------------------------- geometry helpers
local function near(a, b)
	return math.abs(a - b) <= TOL
end
local function nearV(v, x, y, z)
	return near(v.X, x) and near(v.Y, y) and near(v.Z, z)
end
local function vec(t)
	return SkyCarVec.new(t[1], t[2], t[3])
end
local function point(t)
	return SkyCarModel.fromRecipe(vec(t), R.ground)
end
local function dir(t)
	return SkyCarModel.axisFromRecipe(vec(t))
end
-- a recipe turn's local X and Y axes in Root's frame: the Z turn, then X, then Y (the preview's YXZ), by Rodrigues
local function axes(rot)
	local turns = {
		{ SkyCarVec.new(0, 0, 1), rot[3] },
		{ SkyCarVec.new(1, 0, 0), rot[1] },
		{ SkyCarVec.new(0, 1, 0), rot[2] },
	}
	local out = {}
	for k, a in { SkyCarVec.new(1, 0, 0), SkyCarVec.new(0, 1, 0) } do
		for _, t in turns do
			a = SkyCarVec.rotate(a, t[1], math.rad(t[2]))
		end
		out[k] = SkyCarModel.axisFromRecipe(a)
	end
	return out[1], out[2]
end
local function placed(part, pos, rot)
	local p, x, y = point(pos), axes(rot)
	local c = part.CFrame
	return nearV(c.Position, p.x, p.y, p.z) and nearV(c.RightVector, x.x, x.y, x.z) and nearV(c.UpVector, y.x, y.y, y.z)
end
local function sized(part, size)
	return nearV(part.Size, size[1], size[2], size[3])
end

-- a union's primitives in build order, each with how many cuts deep it sits
local function leaves(u, depth, out)
	local rec = made[u]
	if rec == nil or (not rec.cut and #rec.others == 0) then
		table.insert(out, { part = u, depth = depth })
		return out
	end
	leaves(rec.base, depth, out)
	for _, o in rec.others do
		leaves(o, if rec.cut then depth + 1 else depth, out)
	end
	return out
end

-- a primitive or part as built against its recipe: shape, size, place, turn, and the one-part resize where needed
local function primitiveOk(leaf, prim)
	local rec = made[leaf]
	local source = if rec ~= nil then rec.base else leaf
	local shapeOk = source.Shape == Enum.PartType:FromName(prim.shape)
	local s = prim.size
	local even = prim.shape == "Block"
		or (prim.shape == "Ball" and s[1] == s[2] and s[2] == s[3])
		or (prim.shape == "Cylinder" and s[2] == s[3])
	local most = math.max(s[1], s[2], s[3])
	local resizeOk = if even
		then leaf.ClassName == CLASS.Part
		else rec ~= nil and leaf.ClassName == CLASS.Union and nearV(source.Size, most, most, most)
	return shapeOk and resizeOk and sized(leaf, s) and placed(leaf, prim.pos, prim.rot)
end

-- the swatch a palette name names: Kit.Palette, else Kit.Finish
local function swatch(name)
	return Kit.Palette[name] or Kit.Finish[name]
end

-- ---------------------------------------------------------------- the chunks
-- each in its own chunk, run in this harness's environment on its mock and template
local CHUNKS = {
	"tests/sky_car_elements.luau",
	"tests/sky_car_names.luau",
	"tests/sky_car_model.luau",
	"tests/sky_car_trim.luau",
	"tests/sky_car_assembly.luau",
}
local context = {
	ctx = ctx,
	check = check,
	module = module,
	shared = shared,
	server = server,
	SkyCarNames = SkyCarNames,
	SkyCarRig = SkyCarRig,
	SkyCarModel = SkyCarModel,
	SkyCarVec = SkyCarVec,
	SkyCar = SkyCar,
	Kit = Kit,
	Enum = Enum,
	Vector3 = Vector3,
	template = template,
	descendants = descendants,
	byName = byName,
	one = one,
	near = near,
	nearV = nearV,
	point = point,
	dir = dir,
	made = made,
	leaves = leaves,
	primitiveOk = primitiveOk,
	swatch = swatch,
	R = R,
	ADD = ADD,
	ALL_UNIONS = ALL_UNIONS,
	ALL_PARTS = ALL_PARTS,
	STAGES = STAGES,
	DEPTH = DEPTH,
	PRIMS = PRIMS,
	MOVING = MOVING,
	CLASS = CLASS,
	MOTION = MOTION,
	SCOPE_KEY = SCOPE_KEY,
	P = P,
	ATTR = ATTR,
}
for _, key in CHUNKS do
	local chunk = assert(loadstring(assert(sources[key], "sky_car_harness: no source " .. key)))
	setfenv(chunk, getfenv(1))
	chunk(context)
end

print(string.format("Template: %d instances (%d descendants and the Model)", #descendants + 1, #descendants))
print(string.format("ALL PASS (%d checks)", passed))
return 0
