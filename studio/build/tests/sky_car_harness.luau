-- The harness studio/build/tests/sky_car.luau hands to build_mock_test.luau's mock (its EXTRA.harness), run once the
-- mock has built the Building. Not a suite: sky_car.luau runs it. It gets the mock's context and the test's sources (by
-- key, as MockSources keys them), sets the sky car's modules in the mock where the place holds them
-- (ReplicatedStorage.DalbitSkyCar's SkyCarNames, SkyCarRig, SkyCarTypes and SkyCarVec,
-- ServerScriptService.DalbitSkyCar's SkyCarModel and SkyCarBuild, the client's SkyCarMotion and what it requires, and
-- ReplicatedStorage.DalbitShared's Kit, Plan and Scope), gives the mock's HttpService a JSONDecode (a plain JSON parser, below), records each UnionAsync and
-- SubtractAsync call (its base and its other parts) beside the mock's own, builds the template (Build/SkyCar.template)
-- into ServerStorage twice, and checks, against the recipes decoded here and SkyCarModel's map:
-- (a) every recipe element is built once, stamped with its fingerprint: the 36 unions and 73 parts, 109 in all;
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
-- (l) each union of the collision hull (SkyCarNames.Hull) is made by a CSG call given CollisionFidelity
--     PreciseConvexDecomposition, and every other union by one given Default (the argument the call takes, read from
--     the recorded calls; no union's CollisionFidelity property is written); the mock records the arguments only, so
--     the collision shape itself, and whether it seals an opening, is Play's to see;
-- (j) SkyCarBuild.car assembles a car from the template (SkyCarBuild.assemble): only Root anchored; every other part
--     Part1 of exactly one joint in the car's SkyCarNames.Joint.Folder, its chain reaching Root; each body part on a
--     Weld from Root; each rig on one Motor6D from Root named SkyCarNames.joint(rig), C0 at its RigPoint unturned (the
--     identity for a slide), its other parts welded to that base; each gas strut on its own Motor6D from Root; the
--     collision hull (SkyCarNames.Hull, each name a part of the car) collides and every other piece but the Seats does
--     not; no joint
--     shares a part's name; and the joints, solved from Root (Part1 = Part0 * C0 * C1:Inverse(), the mock solves no
--     joints itself), put every part at the template's pose relative to Root, so level 0 is the built pose;
-- (k) SkyCarMotion on that car, its Root moved off by the server before the car is tracked: a step writes one CFrame,
--     Root's, at the frame's pose (RestAt raised by the hover), and no other part's; each rig's Motor6D C0 is its built
--     C0 times the level's turn or slide, so the solved car puts each rig part where the runtime's maths puts it (Root's
--     pose times the turn about RigPoint and RigAxis, or the slide, times its template pose: the doors open, a non-zero
--     level), and each gas strut on its span; a second step at the same clock writes nothing; a car tracked at its
--     departure and stepped to its flight's middle has Root on the flight's pose, its legs slid up and every rig and
--     strut where that maths puts them; a car whose Door2 joint is gone is warned and its Door2 stays put.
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
}
-- the client's car motion and its requires, beside SHARED in ReplicatedStorage.DalbitSkyCar
local MOTION = {
	SkyCarMotion = "../services/ReplicatedStorage/DalbitSkyCar/SkyCarMotion.luau",
	SkyCarPadLights = "../services/ReplicatedStorage/DalbitSkyCar/SkyCarPadLights.luau",
	SkyCarPath = "../services/ReplicatedStorage/DalbitSkyCar/SkyCarPath.luau",
	SkyCarPose = "../services/ReplicatedStorage/DalbitSkyCar/SkyCarPose.luau",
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
check(stamped == UNIONS + PARTS, "(a) 109 elements stamped with a fingerprint (" .. stamped .. ")")

local prims, bad = 0, {}
for _, u in R.unions do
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
	prims += #got
	local ok = e ~= nil and #got == #u.prims and e.__attr[ATTR.Fingerprint] == SkyCar.fingerprint(u) and finished(e, u)
	for k, p in expected do
		ok = ok and got[k] ~= nil and got[k].depth == DEPTH[p.op] and primitiveOk(got[k].part, p)
	end
	if not ok then
		table.insert(bad, u.name)
	end
end
check(#bad == 0, "(a, b) the 36 unions, each primitive as its recipe (bad: " .. table.concat(bad, ", ") .. ")")
check(prims == PRIMS, "(b) 199 primitives in the unions (" .. prims .. ")")

local belly = element(R.unions[1])
local deepest = 0
for _, l in leaves(belly, 0, {}) do
	deepest = math.max(deepest, l.depth)
end
check(R.unions[1].name == "BellyShell" and deepest == DEPTH["tool-negate"], "(b) BellyShell's cavity is two cuts deep")

bad = {}
for _, p in R.parts do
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
	"(c) the 73 parts as their recipes, the struts on their spans (bad: " .. table.concat(bad, ", ") .. ")"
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

-- ---------------------------------------------------------------- (l): the hull unions' collision fidelity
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
			"(l) the %d hull unions of %d are made PreciseConvexDecomposition, the rest Default (bad: %s)",
			hullUnions,
			unions,
			table.concat(wrong, ", ")
		)
	)
end

-- ---------------------------------------------------------------- (j), (k): a car's assembly and its client pose
-- in a do block: the harness's top-level locals stay well under Luau's 200 registers
do
	local PlaceNames = req(m.FindFirstChild(kit, "PlaceNames"))
	local CF_KIND, V3_KIND = getmetatable(env.CFrame.new()), getmetatable(Vector3.new())
	local JOINT, CLASS_J = SkyCarNames.Joint, SkyCarNames.Class
	-- the Roblox API SkyCarBuild and SkyCarMotion use that the mock lacks: FuzzyEq, a Model's PivotTo moving its parts
	-- (as a welded assembly moves whole), a Model's unset PrimaryPart, the server clock, the signals (never fired here)
	-- and a Seat's Occupant (nobody)
	local OCCUPANT, PRIMARY, MODEL = "Occupant", "PrimaryPart", "Model"
	function V3_KIND.FuzzyEq(a, b, eps)
		return math.abs(a.X - b.X) <= eps and math.abs(a.Y - b.Y) <= eps and math.abs(a.Z - b.Z) <= eps
	end
	function CF_KIND.FuzzyEq(a, b, eps)
		return a.p:FuzzyEq(b.p, eps) and a.rx:FuzzyEq(b.rx, eps) and a.ry:FuzzyEq(b.ry, eps) and a.rz:FuzzyEq(b.rz, eps)
	end
	local pivotTo = m.PivotTo
	m.PivotTo = function(o, c)
		local primary = o.__props.PrimaryPart
		if o.ClassName ~= MODEL or primary == nil then
			pivotTo(o, c)
			return
		end
		local delta = c * primary.CFrame:Inverse()
		for _, d in m.GetDescendants(o) do
			if ctx.BASEPART[d.ClassName] then
				d.CFrame = delta * d.CFrame
			end
		end
	end
	local clock = 1000
	m.GetServerTimeNow = function()
		return clock
	end
	local signal = {
		Connect = function()
			return { Disconnect = function() end }
		end,
	}
	m.AttributeChanged = signal
	m.GetPropertyChangedSignal = function()
		return signal
	end
	local Inst = getmetatable(template)
	local index, newindex = Inst.__index, Inst.__newindex
	Inst.__index = function(o, k)
		if k == OCCUPANT or (k == PRIMARY and o.ClassName == MODEL) then
			return o.__props[k]
		end
		return index(o, k)
	end
	-- each property write while recording: { o, k }
	local writes = nil
	Inst.__newindex = function(o, k, v)
		if writes ~= nil then
			table.insert(writes, { o = o, k = k })
		end
		return newindex(o, k, v)
	end
	local warned = {}
	env.warn = function(...)
		table.insert(warned, table.concat({ ... }, " "))
	end

	local rs = m.GetService(game, "ReplicatedStorage")
	local lib = new("Folder")
	lib.Name = PlaceNames.Shared
	lib.Parent = rs
	for _, name in { PlaceNames.Kit, PlaceNames.Plan, PlaceNames.KitPalette } do
		local found = m.FindFirstChild(kit, name)
		if found ~= nil then
			m.Clone(found).Parent = lib
		end
	end
	module("Scope", SCOPE_KEY, lib)
	for name, key in MOTION do
		module(name, key, shared)
	end
	local SkyCarBuild = req(m.FindFirstChild(server, "SkyCarBuild"))
	local SkyCarMotion = req(m.FindFirstChild(shared, "SkyCarMotion"))

	local function nearCF(a, b)
		return a:FuzzyEq(b, 1e-6)
	end
	local function partsOf(model)
		local list = {}
		for _, d in m.GetDescendants(model) do
			if ctx.BASEPART[d.ClassName] then
				table.insert(list, d)
			end
		end
		return list
	end

	-- (j) the assembly
	local tRoot = one(P.Root)
	local cars = new("Folder")
	cars.Parent = workspace
	local rest = CFrame.new(120, 40, -35) * CFrame.Angles(0, 0.7, 0)
	local built = SkyCarBuild.car(cars, "SkyCarTest", template, rest)
	local model, carRoot = built.model, built.root
	local carParts = partsOf(model)
	local joints = m.FindFirstChild(model, JOINT.Folder)
	assert(joints ~= nil and joints.ClassName == CLASS_J.Folder, "SkyCarBuild: no " .. JOINT.Folder .. " folder")
	local anchoredOk = carRoot.__props.Anchored == true
	for _, d in carParts do
		anchoredOk = anchoredOk and (d == carRoot or d.__props.Anchored == false)
	end
	check(
		anchoredOk and #carParts == #partsOf(template),
		"(j) of the car's " .. #carParts .. " parts only Root is anchored"
	)

	-- each part's joint (the one whose Part1 it is) and how many it has
	local jointOf, jointCount = {}, {}
	for _, j in m.GetChildren(joints) do
		local p1 = j.__props.Part1
		jointOf[p1] = j
		jointCount[p1] = (jointCount[p1] or 0) + 1
	end
	-- the rig a part sits in (its ancestor Model, a child of the car), and each gas strut's door
	local function rigOf(d)
		local node = d.__props.Parent
		while node ~= nil and node ~= model do
			if node.ClassName == MODEL and node.__props.Parent == model then
				return node
			end
			node = node.__props.Parent
		end
		return nil
	end
	local strutDoor = {}
	for _, d in P.Doors do
		for _, name in d.Struts do
			strutDoor[name] = d.name
		end
	end
	local function reachesRoot(d)
		for _ = 1, 3 do
			local j = jointOf[d]
			if j == nil then
				return false
			end
			d = j.__props.Part0
			if d == carRoot then
				return true
			end
		end
		return false
	end
	local badJoint = {}
	for _, d in carParts do
		local j = jointOf[d]
		local rig = rigOf(d)
		local ok
		if d == carRoot then
			ok = j == nil
		elseif jointCount[d] ~= 1 or not reachesRoot(d) then
			ok = false
		elseif rig ~= nil then
			local motor = m.FindFirstChild(joints, SkyCarNames.joint(rig.Name))
			ok = motor ~= nil
				and (j == motor or (j.ClassName == CLASS_J.Weld and j.__props.Part0 == motor.__props.Part1))
		elseif strutDoor[d.Name] ~= nil then
			ok = j.ClassName == CLASS_J.Motor6D and j.Name == SkyCarNames.joint(d.Name) and j.__props.Part0 == carRoot
		else
			ok = j.ClassName == CLASS_J.Weld and j.Name == JOINT.Weld and j.__props.Part0 == carRoot
		end
		if not ok then
			table.insert(badJoint, d.Name)
		end
	end
	check(
		#badJoint == 0,
		"(j) every part but Root has one joint reaching Root: body parts a Weld from Root, gas struts their Motor6D, rig "
			.. "parts their rig's (bad: "
			.. table.concat(badJoint, ", ")
			.. ")"
	)

	local rigList = {}
	for _, d in P.Doors do
		table.insert(rigList, { name = d.name, turns = true, level = "doorOpen" })
	end
	for i, pod in P.Pods do
		table.insert(rigList, { name = pod.name, turns = true, level = "swivels", i = i })
	end
	for _, leg in P.Legs do
		table.insert(rigList, { name = leg.name, turns = false, level = "legsUp" })
	end
	local motorsOk = true
	for _, r in rigList do
		local rig = m.FindFirstChild(model, r.name)
		local motor = m.FindFirstChild(joints, SkyCarNames.joint(r.name))
		local c0 = motor ~= nil and motor.__props.C0
		local want = if r.turns then CFrame.new(rig.__attr[ATTR.RigPoint]) else CFrame.identity
		local motorCount = 0
		for _, j in m.GetChildren(joints) do
			if j.ClassName == CLASS_J.Motor6D and rigOf(j.__props.Part1) == rig then
				motorCount += 1
			end
		end
		motorsOk = motorsOk
			and motor ~= nil
			and motor.ClassName == CLASS_J.Motor6D
			and motor.__props.Part0 == carRoot
			and rigOf(motor.__props.Part1) == rig
			and motorCount == 1
			and nearCF(c0, want)
	end
	check(
		motorsOk,
		"(j) each of the " .. #rigList .. " rigs hangs on one Motor6D from Root, C0 at its RigPoint unturned"
	)
	-- the hull collides, the trim does not (the Seats are solid as built)
	local inHull, hullBad = {}, {}
	for _, name in SkyCarNames.Hull do
		inHull[name] = true
	end
	for _, d in carParts do
		local collides = d.CanCollide
		if d.ClassName ~= CLASS.Seat and collides ~= (inHull[d.Name] == true) then
			table.insert(hullBad, d.Name)
		end
	end
	check(
		#hullBad == 0 and #SkyCarBuild.hull(model) == #SkyCarNames.Hull,
		"(j) the "
			.. #SkyCarNames.Hull
			.. " hull pieces (SkyCarNames.Hull) collide and every other piece does not (bad: "
			.. table.concat(hullBad, ", ")
			.. ")"
	)
	local namesOk = true
	for _, j in m.GetChildren(joints) do
		namesOk = namesOk and byName[j.Name] == nil
	end
	check(namesOk, "(j) no joint carries a name the template's instances carry")

	-- every part's CFrame solved from Root through its joint
	local function solve(at)
		local out = { [carRoot] = at }
		local function place(d)
			if out[d] == nil then
				local j = jointOf[d]
				out[d] = place(j.__props.Part0) * j.__props.C0 * j.__props.C1:Inverse()
			end
			return out[d]
		end
		for _, d in carParts do
			place(d)
		end
		return out
	end
	local function templateRel(d)
		return tRoot.CFrame:ToObjectSpace(one(d.Name).CFrame)
	end
	local solved, builtOk = solve(rest), nearCF(carRoot.CFrame, rest)
	for _, d in carParts do
		builtOk = builtOk and nearCF(solved[d], rest * templateRel(d)) and nearCF(d.CFrame, solved[d])
	end
	check(builtOk, "(j) the joints solved from Root put every part at its template pose: level 0 is the built pose")

	-- (k) the server moves Root before the client tracks the car
	local STATE = SkyCarNames.State
	local restAt = CFrame.new(-60, 12, 80) * CFrame.Angles(0, -1.2, 0)
	m.SetAttribute(model, ATTR.RestAt, restAt)
	m.SetAttribute(model, ATTR.State, STATE.Docked)
	carRoot.CFrame = CFrame.new(-60, 30, 80)
	local lights = { groups = {}, groupOf = {}, peak = 1, clean = function() end }
	local car = assert(SkyCarMotion.track(model, Kit.SkyCar, lights, clock), "SkyCarMotion.track: no car")
	writes = {}
	SkyCarMotion.step(car, clock)
	local stepWrites = writes
	writes = nil
	local rootWrites, otherParts = 0, {}
	for _, w in stepWrites do
		if w.k == "CFrame" and w.o == carRoot then
			rootWrites += 1
		elseif ctx.BASEPART[w.o.ClassName] and w.k ~= "Size" and w.k ~= "Transparency" then
			table.insert(otherParts, w.o.Name .. "." .. w.k)
		end
	end
	local hovered = restAt.Position + Vector3.yAxis * car.levels.hover
	check(
		rootWrites == 1
			and #otherParts == 0
			and car.cframe.Position:FuzzyEq(hovered, 1e-6)
			and nearCF(carRoot.CFrame, car.cframe),
		"(k) a step writes Root's CFrame once, at RestAt raised by the hover, and no other part's place (others: "
			.. table.concat(otherParts, ", ")
			.. ")"
	)
	check(car.levels.doorOpen > 0, "(k) the doors stand open while Docked (level " .. car.levels.doorOpen .. ")")

	-- every part of a car solved from its Root through its own joints
	local function solveCar(mdl, mdlRoot)
		local byPart = {}
		for _, j in m.GetChildren(m.FindFirstChild(mdl, JOINT.Folder)) do
			byPart[j.__props.Part1] = j
		end
		local out = { [mdlRoot] = mdlRoot.CFrame }
		local function place(d)
			if out[d] == nil then
				local j = byPart[d]
				out[d] = place(j.__props.Part0) * j.__props.C0 * j.__props.C1:Inverse()
			end
			return out[d]
		end
		for _, d in partsOf(mdl) do
			place(d)
		end
		return out
	end
	-- the parts of car c (its model mdl) that its joints, solved from Root, put off the runtime's maths at c's levels:
	-- each rig part at Root times its rig's turn or slide times its template pose, each gas strut on its span; and how
	-- many turning and sliding rigs stand off level 0
	local function posedOff(c, mdl, mdlRoot)
		local at, s = mdlRoot.CFrame, solveCar(mdl, mdlRoot)
		local off, turned, slid = {}, 0, 0
		for _, r in rigList do
			local rig = m.FindFirstChild(mdl, r.name)
			local a = rig.__attr
			local level = c.levels[r.level]
			level = if r.i ~= nil then level[r.i] else level
			local move
			if r.turns then
				local rigPoint = a[ATTR.RigPoint]
				local deg = level * (a[ATTR.RigOpenDeg] or a[ATTR.RigRangeDeg])
				move = CFrame.new(rigPoint)
					* CFrame.fromAxisAngle(a[ATTR.RigAxis].Unit, math.rad(deg))
					* CFrame.new(-rigPoint)
			else
				move = CFrame.new(a[ATTR.RigAxis].Unit * (level * a[ATTR.RigTravel]))
			end
			if level ~= 0 then
				turned += if r.turns then 1 else 0
				slid += if r.turns then 0 else 1
			end
			for _, d in partsOf(rig) do
				if not nearCF(s[d], at * move * templateRel(d)) then
					table.insert(off, d.Name)
				end
			end
		end
		for name, doorName in strutDoor do
			local d = m.FindFirstChild(mdl, name, true)
			local a = m.FindFirstChild(mdl, doorName).__attr
			local f, t, hp = d.__attr[ATTR.StrutFrom], d.__attr[ATTR.StrutTo], a[ATTR.RigPoint]
			local ax = a[ATTR.RigAxis].Unit
			local deg = c.levels.doorOpen * a[ATTR.RigOpenDeg]
			local tx, ty, tz = SkyCarRig.turn(hp.X, hp.Y, hp.Z, ax.X, ax.Y, ax.Z, deg, t.X, t.Y, t.Z)
			local cx, cy, cz = SkyCarRig.span(f.X, f.Y, f.Z, tx, ty, tz)
			if not at:ToObjectSpace(s[d]).Position:FuzzyEq(Vector3.new(cx, cy, cz), 1e-6) then
				table.insert(off, name)
			end
		end
		return off, turned, slid
	end
	local posedBad, turnedDocked = posedOff(car, model, carRoot)
	check(
		#posedBad == 0 and turnedDocked > 0,
		"(k) docked, each rig's C0 is its built C0 times the level's move: "
			.. turnedDocked
			.. " turned rigs off level 0 stand where the runtime's maths puts them, the struts on their spans (bad: "
			.. table.concat(posedBad, ", ")
			.. ")"
	)
	writes = {}
	SkyCarMotion.step(car, clock)
	local again = #writes
	writes = nil
	check(again == 0, "(k) a second step at the same clock writes nothing (" .. again .. " writes)")
	SkyCarMotion.destroy(car)

	-- a car in flight, tracked at its departure and stepped to its flight's middle: Root on the flight's pose, the legs
	-- slid up and every rig and strut where the runtime's maths puts them
	local flying = SkyCarBuild.car(cars, "SkyCarTestFlying", template, rest)
	local fromPad = CFrame.lookAt(Vector3.new(0, 600, 0), Vector3.new(0, 600, -1))
	local toPad = CFrame.lookAt(Vector3.new(-300, 400, -250), Vector3.new(-299, 400, -250))
	for k, v in
		{
			[ATTR.From] = fromPad,
			[ATTR.To] = toPad,
			[ATTR.FromClimb] = Kit.SkyCar.Climb,
			[ATTR.ToClimb] = Kit.SkyCar.Climb,
			[ATTR.Start] = clock,
			[ATTR.RestAt] = fromPad,
			[ATTR.State] = STATE.Flying,
		}
	do
		m.SetAttribute(flying.model, k, v)
	end
	local flyCar = assert(SkyCarMotion.track(flying.model, Kit.SkyCar, lights, clock), "SkyCarMotion.track: no car")
	local landsAt = assert(SkyCarMotion.arrivesAt(flyCar), "SkyCarMotion.arrivesAt: no flight")
	SkyCarMotion.step(flyCar, (clock + landsAt) / 2)
	local flyOff, flyTurned, flySlid = posedOff(flyCar, flying.model, flying.root)
	check(
		#flyOff == 0
			and flyCar.levels.legsUp > 0
			and flySlid == #P.Legs
			and nearCF(flying.root.CFrame, flyCar.cframe)
			and not flyCar.cframe.Position:FuzzyEq(fromPad.Position, 1),
		string.format(
			"(k) mid-flight, Root on the flight's pose, the %d legs slid up (level %.3f) and %d turned rigs where the "
				.. "runtime's maths puts them (bad: %s)",
			flySlid,
			flyCar.levels.legsUp,
			flyTurned,
			table.concat(flyOff, ", ")
		)
	)
	SkyCarMotion.destroy(flyCar)

	-- a car whose Door2 joint is gone: warned, and Door2 stays put
	local lone = SkyCarBuild.car(cars, "SkyCarTestLone", template, rest)
	local loneJoints = m.FindFirstChild(lone.model, JOINT.Folder)
	local door2 = P.Doors[2].name
	local gone = m.FindFirstChild(loneJoints, SkyCarNames.joint(door2))
	gone.Parent = nil
	m.SetAttribute(lone.model, ATTR.RestAt, restAt)
	m.SetAttribute(lone.model, ATTR.State, STATE.Docked)
	local before = #warned
	local loneCar = assert(SkyCarMotion.track(lone.model, Kit.SkyCar, lights, clock), "SkyCarMotion.track: no car")
	writes = {}
	SkyCarMotion.step(loneCar, clock)
	local touched = false
	for _, w in writes do
		touched = touched or w.o == gone
	end
	writes = nil
	local said = #warned > before and string.find(warned[#warned], SkyCarNames.joint(door2), 1, true) ~= nil
	check(
		said
			and not touched
			and #loneCar.doors == #P.Doors - 1
			and nearCF(gone.__props.C0, CFrame.new(m.FindFirstChild(lone.model, door2).__attr[ATTR.RigPoint])),
		"(k) a car without its " .. SkyCarNames.joint(door2) .. " is warned and its " .. door2 .. " stays put"
	)
	SkyCarMotion.destroy(loneCar)
end

print(string.format("Template: %d instances (%d descendants and the Model)", #descendants + 1, #descendants))
print(string.format("ALL PASS (%d checks)", passed))
return 0
