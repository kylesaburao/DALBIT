-- The harness studio/build/tests/sky_car.luau hands to build_mock_test.luau's mock (its EXTRA.harness), run once the
-- mock has built the Building. Not a suite: sky_car.luau runs it. It gets the mock's context and the test's sources (by
-- key, as MockSources keys them), sets the sky car's modules in the mock where the place holds them
-- (ReplicatedStorage.DalbitSkyCar's SkyCarNames, SkyCarRig, SkyCarTypes and SkyCarVec,
-- ServerScriptService.DalbitSkyCar's SkyCarModel, SkyCarBuild and SkyCarMass, the client's SkyCarMotion and what it
-- requires, and
-- ReplicatedStorage.DalbitShared's Kit, Plan and Scope), gives the mock's HttpService a JSONDecode (a plain JSON parser, below), records each UnionAsync and
-- SubtractAsync call (its base and its other parts) beside the mock's own, builds the template (Build/SkyCar.template)
-- into ServerStorage twice, and checks, against the recipes decoded here and SkyCarModel's map:
-- (a) every recipe element is built once, stamped with its fingerprint: the 36 unions and 73 parts, 109, and every
--     SkyCarAdditions entry (the trim: the plates, end lamps and landing light), each union and part checked as a
--     recipe's is in (b) and (c);
-- (b) each union's primitives, read back through the recorded CSG calls, are its recipe's 199 in all, each of its
--     shape, size, place and turn (the turn checked through SkyCarVec.rotate, apart from the build's own Euler
--     composition): a Part where it can take the size, else a one-part union of a Part at its largest axis resized to
--     the size; each in its stage: the adds joined, the negates cut from them, and the cavity tool (the tool-adds,
--     less the tool-negates) cut from that once, so BellyShell's floor stays (its tool-negate sits two cuts deep);
-- (c) each part at its size, place and turn; each gas strut on its a-to-b span at the recipe's diameter with StrutFrom
--     and StrutTo; every element in its recipe material, coloured by its palette name (Kit.Palette, else Kit.Finish),
--     neither colliding, touched nor queried;
-- (d) every runtime name in SkyCarNames.Part resolves once in the template, in its class and its home: Root (the
--     PrimaryPart, invisible, at Root's frame's origin unturned, which is the recipes' ground under the centre by
--     SkyCarModel.fromRecipe), ThrustAt and each door's RideAt Attachments in Root (the RideAt on the recipes' point,
--     facing its `faces`), each seat a solid invisible Seat facing the car's centre holding its Belt, Buckle and Shell,
--     each door, pod and leg a Model holding its pieces, the cruise thrusters' pieces in the car; every name in the
--     template is unique;
-- (e) each rig's attributes are the recipe's through SkyCarModel's map and SkyCarNames' sign rule, written out here
--     (not read from SkyCarModel.turnFromRecipe, so a flipped rule fails): RigAxis axisFromRecipe(axis), RigPoint
--     fromRecipe(point), RigOpenDeg -openDeg, RigRangeDeg -rangeDeg, RigTravel +travel;
-- (f) SkyCar.frame() puts every recipe point where SkyCarModel.fromRecipe does;
-- (g) a second build replaces the first: one template under ServerStorage;
-- (h) the template read as a part list passes SkyCarModel.missing (each door's Panel in its rig, each gas strut loose
--     in the car with StrutFrom and StrutTo, every rig with its kind's values), and each rig's attributes are the
--     stand-in's (SkyCarModel.pieces), so the build, the stand-in and the runtime agree;
-- (i) Door1 opens outward by the runtime's maths: the stand-in's Door1.Panel point (the mock's CSG leaves a union at
--     its first block, the car's centre line), turned by SkyCarRig.turn about the template's RigPoint and RigAxis by
--     its RigOpenDeg as SkyCarMotion applies it, rises and moves away from the centre line;
-- (m) each union of the collision hull (SkyCarNames.Hull) is made by a CSG call given CollisionFidelity
--     PreciseConvexDecomposition, and every other union by one given Default (the argument the call takes, read from
--     the recorded calls; no union's CollisionFidelity property is written); the mock records the arguments only, so
--     the collision shape itself, and whether it seals an opening, is Play's to see;
--     each added union is one solid (its first primitive, the only add) less its cuts, so a recipe primitive taken as
--     a cutter never adds to the car;
-- (n) the trim's dressing and placement: each lamp's Head and Tail and the landing Lens built unlit (Transparency 1,
--     its swatch's transparency in LitTransparency, no shadow) carrying its named light (Head's and the Lens's a
--     SpotLight on the Right side, Tail's a PointLight) at Kit.SkyCar.Lamps' and .Landing's look, disabled; each plate's
--     Face carrying its disabled SurfaceGui (Right side, Kit.SkyCar.Plate's Pps, self-lit) with WordRow and PilotRow
--     Frames, each holding its empty TextLabel (Word in TextBrass, Pilot in Led) and its named size cap; and, from the
--     built CFrames against the recipes' own trim (not the entries' numbers): every plate and lamp piece faces out of
--     its end on its Right side (the plate reclined, its text's up leaning in), the Lens faces down, each lamp sits on
--     its side (R on Root's +X), inside the car's length, outside the sensor pane's width and under the running light,
--     and each plate's bezel stands over the belt line;
-- (o) SkyCarModel.missing takes the trim as one optional set: the template without any of it passes, and without one
--     piece of it fails naming that piece;
-- (j), (k), (l) a car's assembly from the template, its modes and its client pose: tests/sky_car_assembly.luau, a
--     chunk this harness runs on its mock and template (its header lists them).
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

-- ---------------------------------------------------------------- (a) to (c)
local function swatch(name)
	return Kit.Palette[name] or Kit.Finish[name]
end
local function finished(e, entry)
	local sw = swatch(entry.palette)
	return sw ~= nil
		and e.Material == Enum.Material:FromName(entry.material)
		and e.Color == sw[2]
		and e.CanCollide == false
		and e.CanTouch == false
		and e.CanQuery == false
end
local function element(entry)
	local seat = nil
	for _, s in P.Seats do
		if s.name == entry.name then
			seat = s
		end
	end
	return one(if seat ~= nil then seat.Shell else entry.name)
end

local stamped = 0
for _, d in descendants do
	if d.__attr[ATTR.Fingerprint] ~= nil then
		stamped += 1
	end
end
check(
	stamped == #ALL_UNIONS + #ALL_PARTS,
	string.format(
		"(a) %d elements stamped with a fingerprint: 109 recipes' and %d unions and %d parts added (%d)",
		#ALL_UNIONS + #ALL_PARTS,
		#ADD.unions,
		#ADD.parts,
		stamped
	)
)

local prims, bad = 0, {}
for _, u in ALL_UNIONS do
	local e = element(u)
	local expected = {}
	for _, stage in STAGES do
		for _, p in u.prims do
			if p.op == stage then
				table.insert(expected, p)
			end
		end
	end
	local got = if e ~= nil then leaves(e, 0, {}) else {}
	if table.find(R.unions, u) ~= nil then
		prims += #got
	end
	local ok = e ~= nil and #got == #u.prims and e.__attr[ATTR.Fingerprint] == SkyCar.fingerprint(u) and finished(e, u)
	for k, p in expected do
		ok = ok and got[k] ~= nil and got[k].depth == DEPTH[p.op] and primitiveOk(got[k].part, p)
	end
	if not ok then
		table.insert(bad, u.name)
	end
end
check(
	#bad == 0,
	"(a, b) the 36 unions and the added, each primitive as its entry (bad: " .. table.concat(bad, ", ") .. ")"
)
check(prims == PRIMS, "(b) 199 primitives in the unions (" .. prims .. ")")

-- each added union is its own piece less its cutters: one solid at no depth, every other primitive a cut
do
	local wrong = {}
	for _, u in ADD.unions do
		local e, solids = element(u), 0
		for _, l in (if e ~= nil then leaves(e, 0, {}) else {}) do
			if l.depth == 0 then
				solids += 1
			end
		end
		if solids ~= 1 then
			table.insert(wrong, u.name)
		end
		for k, pr in u.prims do
			if (k == 1) ~= (pr.op == "add") then
				table.insert(wrong, u.name .. "'s " .. k)
			end
		end
	end
	check(#wrong == 0, "(b) each added union is one solid less its cuts (bad: " .. table.concat(wrong, ", ") .. ")")
end

local belly = element(R.unions[1])
local deepest = 0
for _, l in leaves(belly, 0, {}) do
	deepest = math.max(deepest, l.depth)
end
check(R.unions[1].name == "BellyShell" and deepest == DEPTH["tool-negate"], "(b) BellyShell's cavity is two cuts deep")

bad = {}
for _, p in ALL_PARTS do
	local e = element(p)
	local ok = e ~= nil and e.__attr[ATTR.Fingerprint] == SkyCar.fingerprint(p) and finished(e, p)
	if ok and p.strut ~= nil then
		local a, b = point(p.strut.a), point(p.strut.b)
		local mid = SkyCarVec.scale(SkyCarVec.add(a, b), 0.5)
		local span = SkyCarVec.unit(SkyCarVec.sub(b, a))
		local from, to = e.__attr[ATTR.StrutFrom], e.__attr[ATTR.StrutTo]
		ok = nearV(e.CFrame.Position, mid.x, mid.y, mid.z)
			and nearV(e.CFrame.RightVector, span.x, span.y, span.z)
			and nearV(e.Size, SkyCarVec.len(SkyCarVec.sub(b, a)), p.size[2], p.size[3])
			and nearV(from, a.x, a.y, a.z)
			and nearV(to, b.x, b.y, b.z)
	elseif ok then
		ok = primitiveOk(e, p)
	end
	if not ok then
		table.insert(bad, p.name)
	end
end
check(
	#bad == 0,
	"(c) the 73 parts and the added as their entries, the struts on their spans (bad: "
		.. table.concat(bad, ", ")
		.. ")"
)

-- ---------------------------------------------------------------- (d) names
local dupes = {}
for name, list in byName do
	if #list > 1 then
		table.insert(dupes, name)
	end
end
check(#dupes == 0, "(d) every name in the template is unique (twice: " .. table.concat(dupes, ", ") .. ")")

local root = one(P.Root)
check(
	root ~= nil
		and template.PrimaryPart == root
		and root.Transparency == 1
		and nearV(root.CFrame.Position, 0, 0, 0)
		and nearV(root.CFrame.RightVector, 1, 0, 0)
		and nearV(root.CFrame.UpVector, 0, 1, 0),
	"(d) Root is the PrimaryPart, invisible, at Root's frame unturned"
)
local ground = point({ 0, R.ground, 0 })
check(
	nearV(root.CFrame.Position, ground.x, ground.y, ground.z),
	"(d) Root's frame is fromRecipe's: the recipes' ground"
)

local thrust = one(P.ThrustAt)
check(thrust ~= nil and thrust.ClassName == CLASS.Attachment and thrust.__props.Parent == root, "(d) ThrustAt in Root")

local function inside(name, parentName, class)
	local x = one(name)
	return x ~= nil
		and x.__props.Parent ~= nil
		and x.__props.Parent.Name == parentName
		and (class == nil or x.ClassName == class)
end
local okDoors = true
for _, d in P.Doors do
	local pt = nil
	for _, q in R.points do
		if q.name == d.RideAt then
			pt = q
		end
	end
	local a = one(d.RideAt)
	local p, f = point(pt.pos), dir(pt.faces)
	okDoors = okDoors
		and inside(d.name, template.Name, CLASS.Model)
		and inside(d.RideAt, P.Root, CLASS.Attachment)
		and nearV(a.CFrame.Position, p.x, p.y, p.z)
		and nearV(a.CFrame.LookVector, f.x, f.y, f.z)
end
check(okDoors, "(d) Door1 and Door2 are Models; their RideAts in Root on the recipes' points, facing their faces")

local okSeats = true
for _, s in P.Seats do
	local seat = one(s.name)
	local toCentre = if seat ~= nil then -math.sign(seat.CFrame.Position.Z) else 0
	okSeats = okSeats
		and inside(s.name, template.Name, CLASS.Seat)
		and seat.Transparency == 1
		and seat.CanCollide == true
		and nearV(seat.CFrame.LookVector, 0, 0, toCentre)
		and inside(s.Belt, s.name)
		and inside(s.Buckle, s.name)
		and inside(s.Shell, s.name)
end
check(okSeats, "(d) six solid invisible Seats facing the centre, each holding its Belt, Buckle and Shell")

local okRigs = true
for _, t in P.Pods do
	okRigs = okRigs and inside(t.name, template.Name, CLASS.Model)
	for _, piece in { t.Nozzle, t.Glow, t.Line } do
		okRigs = okRigs and inside(piece, t.name)
	end
end
for _, l in P.Legs do
	okRigs = okRigs and inside(l.name, template.Name, CLASS.Model) and inside(l.Pad, l.name) and inside(l.Strut, l.name)
end
for _, c in P.Cruise do
	for _, piece in { c.Nozzle, c.Glow, c.Line } do
		okRigs = okRigs and inside(piece, template.Name)
	end
end
check(okRigs, "(d) the pods and legs are Models holding their pieces; the cruise thrusters' pieces in the car")

-- ---------------------------------------------------------------- (e) and (f)
local rigs, okAttrs = 0, true
for key, r in R.rigs do
	if MOVING[r.kind] then
		rigs += 1
		local holder = nil
		for _, list in { R.unions, R.parts } do
			for _, e in list do
				if e.rig == key then
					holder = string.match(e.name, "^(%w+)%.")
				end
			end
		end
		local model = one(holder)
		local attr = if model ~= nil then model.__attr else {}
		local ax = dir(r.axis)
		okAttrs = okAttrs and model ~= nil and nearV(attr[ATTR.RigAxis], ax.x, ax.y, ax.z)
		if r.point ~= nil then
			local p = point(r.point)
			okAttrs = okAttrs and nearV(attr[ATTR.RigPoint], p.x, p.y, p.z)
		end
		if r.kind == "hinge" then
			okAttrs = okAttrs and attr[ATTR.RigOpenDeg] == -r.openDeg
		elseif r.kind == "swivel" then
			okAttrs = okAttrs and attr[ATTR.RigRangeDeg] == -r.rangeDeg
		else
			okAttrs = okAttrs and attr[ATTR.RigTravel] == r.travel
		end
	end
end
check(rigs == 10 and okAttrs, "(e) the 10 rigs' attributes: the recipe's through SkyCarModel and the sign rule")

local frame, okFrame = SkyCar.frame(), true
for _, u in R.unions do
	for _, p in u.prims do
		local want, got = point(p.pos), frame * Vector3.new(p.pos[1], p.pos[2], p.pos[3])
		okFrame = okFrame and nearV(got, want.x, want.y, want.z)
	end
end
check(okFrame, "(f) SkyCar.frame() maps every primitive's point as SkyCarModel.fromRecipe does")

-- ---------------------------------------------------------------- (h) and (i)
local function vecOfV3(v3)
	return if v3 ~= nil then SkyCarVec.new(v3.X, v3.Y, v3.Z) else nil
end
-- the template as SkyCarModel's part list: each descendant's kind, its parent's name (nil in the car itself), a rig
-- Model's values and a gas strut's ends from their attributes
local KIND_OF = { [CLASS.Seat] = "Seat", [CLASS.Attachment] = "Attachment", [CLASS.Model] = "Rig" }
local pieces = {}
for _, d in descendants do
	local parent = d.__props.Parent
	local attr = d.__attr
	local kind = KIND_OF[d.ClassName] or "Part"
	local from, to = vecOfV3(attr[ATTR.StrutFrom]), vecOfV3(attr[ATTR.StrutTo])
	local at = vecOfV3(if kind == "Rig" or d.CFrame == nil then Vector3.new(0, 0, 0) else d.CFrame.Position)
	table.insert(pieces, {
		name = d.Name,
		kind = kind,
		parent = if parent == template then nil else parent.Name,
		at = { pos = at, yaw = 0 },
		hidden = false,
		solid = false,
		rig = if kind == "Rig"
			then {
				point = vecOfV3(attr[ATTR.RigPoint]),
				axis = vecOfV3(attr[ATTR.RigAxis]),
				openDeg = attr[ATTR.RigOpenDeg],
				rangeDeg = attr[ATTR.RigRangeDeg],
				travel = attr[ATTR.RigTravel],
			}
			else nil,
		strut = if from ~= nil and to ~= nil then { from = from, to = to } else nil,
	})
end
local problems = SkyCarModel.missing(pieces, Kit.SkyCar)
check(#problems == 0, "(h) the template passes SkyCarModel.missing (" .. table.concat(problems, "; ") .. ")")

-- (o): the trim, one optional set
do
	local isTrim = {}
	for _, n in SkyCarNames.Trim do
		isTrim[n] = true
	end
	local dropped = SkyCarNames.Trim[1]
	local without, lessOne = {}, {}
	for _, p in pieces do
		if not isTrim[p.name] then
			table.insert(without, p)
		end
		if p.name ~= dropped then
			table.insert(lessOne, p)
		end
	end
	local none, partial = SkyCarModel.missing(without, Kit.SkyCar), SkyCarModel.missing(lessOne, Kit.SkyCar)
	check(
		#none == 0 and #partial == 1 and string.find(partial[1], dropped, 1, true) == 1,
		"(o) SkyCarModel.missing: no trim passes, the trim less "
			.. dropped
			.. " fails naming it ("
			.. table.concat(partial, "; ")
			.. ")"
	)
end

local function sameV(a, b)
	return (a == nil and b == nil) or (a ~= nil and b ~= nil and near(a.x, b.x) and near(a.y, b.y) and near(a.z, b.z))
end
local standIn = {}
for _, p in SkyCarModel.pieces() do
	standIn[p.name] = p
end
local agree, rigsSeen = true, 0
for _, p in pieces do
	if p.kind == "Rig" then
		rigsSeen += 1
		local want = standIn[p.name] and standIn[p.name].rig
		local got = p.rig
		agree = agree
			and want ~= nil
			and sameV(got.point, want.point)
			and sameV(got.axis, want.axis)
			and got.openDeg == want.openDeg
			and got.rangeDeg == want.rangeDeg
			and got.travel == want.travel
	end
end
check(rigsSeen == 10 and agree, "(h) the 10 rigs' attributes are the stand-in's (SkyCarModel.pieces)")

local door = P.Doors[1]
local rigAttr = one(door.name).__attr
local hingeAt, hingeAxis = rigAttr[ATTR.RigPoint], rigAttr[ATTR.RigAxis]
local panelAt = standIn[door.Panel].at.pos
local ox, oy = SkyCarRig.turn(
	hingeAt.X,
	hingeAt.Y,
	hingeAt.Z,
	hingeAxis.X,
	hingeAxis.Y,
	hingeAxis.Z,
	rigAttr[ATTR.RigOpenDeg],
	panelAt.x,
	panelAt.y,
	panelAt.z
)
check(
	oy > panelAt.y and math.abs(ox) > math.abs(panelAt.x) and panelAt.x > 0,
	"(i) Door1 opens up and out on its own side by SkyCarRig.turn and the template's rig ("
		.. string.format("%.3f, %.3f from %.3f, %.3f", ox, oy, panelAt.x, panelAt.y)
		.. ")"
)

-- ---------------------------------------------------------------- (m): the hull unions' collision fidelity
do
	local isHull, unions, hullUnions, wrong = {}, 0, 0, {}
	for _, name in SkyCarNames.Hull do
		isHull[name] = true
	end
	for _, d in descendants do
		if d.ClassName == CLASS.Union then
			unions += 1
			local call = made[d]
			local fidelity = if call ~= nil then call.fidelity else nil
			local want = if isHull[d.Name]
				then Enum.CollisionFidelity.PreciseConvexDecomposition
				else Enum.CollisionFidelity.Default
			if isHull[d.Name] then
				hullUnions += 1
			end
			if fidelity ~= want or d.__props.CollisionFidelity ~= nil then
				table.insert(wrong, d.Name)
			end
		end
	end
	check(
		#wrong == 0 and hullUnions > 0,
		string.format(
			"(m) the %d hull unions of %d are made PreciseConvexDecomposition, the rest Default (bad: %s)",
			hullUnions,
			unions,
			table.concat(wrong, ", ")
		)
	)
end

-- ---------------------------------------------------------------- (n): the trim's dressing and placement
do
	local K, D = Kit.SkyCar, Kit.Display
	local RIGHT = Enum.NormalId.Right
	local TRIM_CLASS = {
		Spot = "SpotLight",
		Point = "PointLight",
		Gui = "SurfaceGui",
		Frame = "Frame",
		Label = "TextLabel",
		Fit = "UITextSizeConstraint",
	}
	local function parentIs(x, parent)
		return x ~= nil and parent ~= nil and x.__props.Parent == parent
	end
	local function entryOf(name)
		for _, e in ALL_PARTS do
			if e.name == name then
				return e
			end
		end
		return nil
	end
	local function unlitOk(name)
		local p, e = one(name), entryOf(name)
		local lit = if e ~= nil then swatch(e.palette).Transparency or 0 else nil
		return p ~= nil and p.Transparency == 1 and p.__attr[ATTR.LitTransparency] == lit and p.CastShadow == false
	end
	local function lightOk(partName, name, class, spec)
		local l = one(name)
		return parentIs(l, one(partName))
			and l.ClassName == class
			and l.Enabled == false
			and l.Color == spec.Color
			and l.Brightness == spec.Brightness
			and l.Range == spec.Range
			and l.Shadows == spec.Shadows
			and (class ~= TRIM_CLASS.Spot or (l.Angle == spec.Angle and l.Face == RIGHT))
	end
	local okLit = unlitOk(P.Landing.Lens) and lightOk(P.Landing.Lens, P.Landing.Light, TRIM_CLASS.Spot, K.Landing.Light)
	for _, lamp in P.Lamps do
		okLit = okLit
			and unlitOk(lamp.Head)
			and unlitOk(lamp.Tail)
			and lightOk(lamp.Head, lamp.HeadLight, TRIM_CLASS.Spot, K.Lamps.Head)
			and lightOk(lamp.Tail, lamp.TailLight, TRIM_CLASS.Point, K.Lamps.Tail)
	end
	check(okLit, "(n) each Head, Tail and Lens built unlit, carrying its named light at Kit's look, disabled")

	local okPlate = true
	for _, n in P.Plates do
		local gui = one(n.Gui)
		okPlate = okPlate
			and parentIs(gui, one(n.Face))
			and gui.ClassName == TRIM_CLASS.Gui
			and gui.Enabled == false
			and gui.Face == RIGHT
			and gui.PixelsPerStud == K.Plate.Pps
			and gui.LightInfluence == 0
		for _, row in { { n.WordRow, n.Word, n.WordFit, D.TextBrass }, { n.PilotRow, n.Pilot, n.PilotFit, D.Led } } do
			local f, label, fit = one(row[1]), one(row[2]), one(row[3])
			okPlate = okPlate
				and parentIs(f, gui)
				and f.ClassName == TRIM_CLASS.Frame
				and parentIs(label, f)
				and label.ClassName == TRIM_CLASS.Label
				and label.Text == ""
				and label.TextColor3 == row[4]
				and parentIs(fit, label)
				and fit.ClassName == TRIM_CLASS.Fit
		end
	end
	check(
		okPlate,
		"(n) each plate's Face carries its disabled SurfaceGui: two sections, each an empty label and its cap"
	)

	-- the recipes' own trim, in Root's height: a union's negate Block's face (its top, or bottom, by side), and its
	-- negate Block's inner edge across
	local function negateBlock(name, pick)
		for _, u in R.unions do
			if u.name == name then
				for _, pr in u.prims do
					if pr.op == "negate" and pr.shape == "Block" and pick(pr.pos) then
						return pr
					end
				end
			end
		end
		error("sky_car_harness: no negate Block in " .. name)
	end
	local beltTop = (function()
		local b = negateBlock("BeltLine", function(pos)
			return pos[2] > 0
		end)
		return b.pos[2] - b.size[2] / 2 - R.ground
	end)()
	local runningBottom = (function()
		local b = negateBlock("RunningLightA", function(pos)
			return pos[2] < 0
		end)
		return b.pos[2] + b.size[2] / 2 - R.ground
	end)()
	local paneEdge = (function()
		local b = negateBlock("SensorWindowA", function(pos)
			return pos[3] > 0
		end)
		return b.pos[3] - b.size[3] / 2
	end)()
	local halfLength = R.size[1] / 2

	local okFaces = true
	for i, n in P.Plates do
		local ends = SkyCarNames.thrusterEnd(i)
		for _, name in { n.Bezel, n.Face } do
			local c = one(name).CFrame
			okFaces = okFaces
				and near(c.RightVector.X, 0)
				and c.RightVector.Y > 0
				and c.RightVector.Z * ends < 0
				and c.UpVector.Y > 0
				and c.UpVector.Z * ends > 0
		end
		local b = one(n.Bezel)
		local c = b.CFrame
		local low = c.Position.Y - (math.abs(c.UpVector.Y) * b.Size.Y + math.abs(c.RightVector.Y) * b.Size.X) / 2
		okFaces = okFaces and low > beltTop
	end
	check(okFaces, "(n) each plate faces out of its end, reclined, its text leaning in, its bezel over the belt line")

	local okLamps = true
	for _, lamp in P.Lamps do
		local side = if string.sub(lamp.name, -1) == "R" then 1 else -1
		local bezel = one(lamp.Bezel)
		local r = bezel.Size.Y / 2
		for _, name in { lamp.Housing, lamp.Bezel, lamp.Tail, lamp.Head } do
			local e = one(name)
			local c = e.CFrame
			okLamps = okLamps
				and nearV(c.RightVector, 0, 0, -lamp.End)
				and c.Position.X * side > 0
				and math.abs(c.Position.Z) + e.Size.X / 2 < halfLength
		end
		local at = bezel.CFrame.Position
		okLamps = okLamps and math.abs(at.X) - r > paneEdge and at.Y + r < runningBottom
	end
	for _, name in { P.Landing.Housing, P.Landing.Bezel, P.Landing.Lens } do
		okLamps = okLamps and nearV(one(name).CFrame.RightVector, 0, -1, 0)
	end
	check(
		okLamps,
		"(n) each lamp faces out of its end on its side, inside the car's length, clear of the sensor pane and under the"
			.. " running light; the landing light faces down"
	)

	local byClass = {}
	for _, name in SkyCarNames.Trim do
		local cls = one(name).ClassName
		byClass[cls] = (byClass[cls] or 0) + 1
	end
	local classes = {}
	for cls, n in byClass do
		table.insert(classes, cls .. " " .. n)
	end
	table.sort(classes)
	print("Trim per car: " .. table.concat(classes, ", "))
end

-- ---------------------------------------------------------------- (j), (k), (l): a car's assembly, its modes and pose
-- in their own chunk, tests/sky_car_assembly.luau (its header lists the checks), on this harness's mock and template
local ASSEMBLY_KEY = "tests/sky_car_assembly.luau"
local assembly = assert(loadstring(assert(sources[ASSEMBLY_KEY], "sky_car_harness: no source " .. ASSEMBLY_KEY)))
setfenv(assembly, getfenv(1))
assembly({
	ctx = ctx,
	check = check,
	module = module,
	shared = shared,
	server = server,
	SkyCarNames = SkyCarNames,
	SkyCarRig = SkyCarRig,
	Kit = Kit,
	template = template,
	byName = byName,
	one = one,
	CLASS = CLASS,
	MOTION = MOTION,
	SCOPE_KEY = SCOPE_KEY,
})

print(string.format("Template: %d instances (%d descendants and the Model)", #descendants + 1, #descendants))
print(string.format("ALL PASS (%d checks)", passed))
return 0
