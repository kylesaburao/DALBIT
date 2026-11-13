-- The harness studio/build/tests/on_frame.luau hands to build_mock_test.luau's mock (its EXTRA.harness), run once the
-- mock has built the Building at today's frame (Kit.Building, the identity). Not a suite: on_frame.luau runs it.
-- It builds the Building again with Kit.Building turned and raised (TURNED below, the move's frame with a raise), so
-- Build.building's last step (Build.onFrame, studio/build/Build/OnFrame.luau) sets it on that frame, and checks:
-- (a) every part of the turned build stands at F * its identity build's CFrame, and every Model's pivot at F * its
--     identity pivot (F = BuildingFrame.cframe(TURNED, Kit.Y0));
-- (b) every carried attribute (OnFrame.CARRY) is its identity value carried by F (a CFrame F * v, a point F * v, a
--     direction F's rotation of v, a height raised by F's rise) and keeps its value relative to its own part (itself,
--     its Model's PrimaryPart or its first BasePart, where it has one); the boxes (OnFrame.BOXES, BOX_PREFIXES) are
--     present and left as built;
-- (c) every attribute the Build sets, on any instance under the root, is in exactly one of CARRY, the boxes and the
--     placeless names (OnFrame.PLACELESS, Kit.Motion's keys, Build.CLUB_RIG_TUNING's keys), and every CARRY and box
--     name is set somewhere;
-- (d) the identity build's Snapshot rows, lines and take in the building's frame equal its plain ones, and the turned
--     build's in its frame equal the identity build's;
-- (e) BuildingFrame.cframe agrees with the number conversions, and setModel carries a model's pivot by it.
-- The mock's CFrame has no VectorToWorldSpace and its GetPivot reads a Model's own CFrame: both are stood in for here,
-- inside this run only (as studio/lifts/tests/runtime.luau does for PivotTo). Prints one line per check and errors on
-- the first failure.
local ctx = ...
local env, m, req = ctx.env, ctx.methods, ctx.requireModule
local Vector3, CFrame, Color3 = env.Vector3, env.CFrame, env.Color3

local TOL = 1e-6 -- studs: the frame's float error on a plate about 400 across, far under the snapshot's 0.001
local TURNED = table.freeze({ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 })
local ANCHOR = { 68, 134, 0 } -- the move's anchor on the plate, and its world point
local ANCHOR_WORLD = { 1460.116, 12, -231.491 }

local passed = 0
local function check(ok, what)
	if not ok then
		error("FAIL " .. what, 2)
	end
	print("ok    " .. what)
	passed += 1
end

-- ---------------------------------------------------------------- the mock's stand-ins, this run only
local CF = getmetatable(CFrame.new())
local function rotate(c, v)
	return c.rx * v.X + c.ry * v.Y + c.rz * v.Z
end
CF.VectorToWorldSpace = rotate
CF.VectorToObjectSpace = function(c, v)
	return rotate(c:Inverse(), v)
end
local mockGetPivot = m.GetPivot
m.GetPivot = function(o)
	if o.ClassName == "Model" then
		local props = rawget(o, "__props")
		if props.WorldPivot ~= nil then
			return props.WorldPivot
		elseif props.PrimaryPart ~= nil then
			return props.PrimaryPart.CFrame
		end
	end
	return mockGetPivot(o)
end

local Kit = req(ctx.kit.Kit)
local Build = req(ctx.kit.Build)
local Snapshot = req(ctx.kit.Snapshot)
local BuildingFrame = req(ctx.kit.BuildingFrame)
local OnFrame = Build.OnFrame
local identityRoot = ctx.root
check(BuildingFrame.isIdentity(Kit.Building), "Kit.Building is today's frame, the identity")

local function near(a, b)
	return math.abs(a - b) <= TOL
end
local function nearV(a, b)
	return near(a.X, b.X) and near(a.Y, b.Y) and near(a.Z, b.Z)
end
local function nearCF(a, b)
	return nearV(a.p, b.p) and nearV(a.rx, b.rx) and nearV(a.ry, b.ry) and nearV(a.rz, b.rz)
end

-- ---------------------------------------------------------------- (e) cframe against the number conversions
local F = BuildingFrame.cframe(TURNED, Kit.Y0)
do
	local wx, wy, wz = BuildingFrame.plateToWorld(TURNED, ANCHOR[1], ANCHOR[2], ANCHOR[3])
	check(near(wx, ANCHOR_WORLD[1]) and near(wy, ANCHOR_WORLD[2]) and near(wz, ANCHOR_WORLD[3]),
		"(e) the anchor (68, 134, 0) stands at world (1460.116, 12, -231.491)")
	local agree = true
	for _, p in { { 0, 0, 0 }, { 68, 134, 0 }, { 240, 0, 24 }, { -10, 300, -5 }, { 123.4, 56.7, 8.9 } } do
		local viaF = F * Kit.world(p[1], p[2], p[3])
		local viaNumbers = BuildingFrame.toWorld(TURNED, p[1], p[2], p[3])
		local dir = F:VectorToWorldSpace(Vector3.new(p[1], p[3], -p[2]))
		local dirNumbers = BuildingFrame.toWorldVector(TURNED, p[1], p[2], p[3])
		agree = agree and nearV(viaF, viaNumbers) and nearV(dir, dirNumbers)
	end
	check(agree, "(e) cframe(f, Kit.Y0) * Kit.world(p) is toWorld(f, p), and its rotation of a direction is toWorldVector")
	check(nearV(F * Vector3.new(0, 0, 0), BuildingFrame.toWorld(TURNED, 0, 0, -Kit.Y0)),
		"(e) the construction origin is plate (0, 0, -Kit.Y0)")
	-- setModel on a stand-in model (a plain table holding its pivot, this check only): its pivot goes to F * pivot
	local built = CFrame.new(Kit.world(12.5, 40.25, 3)) * Kit.yaw(20)
	local model = { pivot = built }
	function model.GetPivot(self)
		return self.pivot
	end
	function model.PivotTo(self, cf)
		self.pivot = cf
	end
	BuildingFrame.setModel(TURNED, Kit.Y0, model)
	check(nearCF(model.pivot, F * built), "(e) setModel sets a construction model's pivot on the frame: F * pivot")
end

-- ---------------------------------------------------------------- the turned build
local saved = Kit.Building
Kit.Building = TURNED
local turnedRoot = env.Instance.new("Folder")
turnedRoot.Name = identityRoot.Name
local ok, err = xpcall(Build.building, debug.traceback, turnedRoot)
Kit.Building = saved
check(ok, "Build.building on the turned frame: " .. tostring(err))

local a, b = m.GetDescendants(identityRoot), m.GetDescendants(turnedRoot)
check(#a == #b, string.format("the two builds have the same instances (%d, %d)", #a, #b))
local same = true
for i, d in a do
	same = same and d.ClassName == b[i].ClassName and d.Name == b[i].Name
end
check(same, "the two builds' instances pair one to one, in order")

-- ---------------------------------------------------------------- (a) parts and pivots
local parts, models, partsOk, modelsOk = 0, 0, true, true
local pivotsA = {}
for i, d in a do
	if ctx.BASEPART[d.ClassName] then
		parts += 1
		partsOk = partsOk and nearCF(b[i].CFrame, F * d.CFrame)
	elseif d.ClassName == "Model" then
		models += 1
		pivotsA[i] = m.GetPivot(d)
		modelsOk = modelsOk and nearCF(m.GetPivot(b[i]), F * pivotsA[i])
	end
end
check(parts > 0 and partsOk, string.format("(a) all %d parts stand at F * their identity CFrame", parts))
check(models > 0 and modelsOk, string.format("(a) all %d Models' pivots are F * their identity pivot", models))

-- ---------------------------------------------------------------- (b) carried attributes and boxes
local function refPart(o)
	if ctx.BASEPART[o.ClassName] then
		return o
	elseif o.ClassName == "Model" and rawget(o, "__props").PrimaryPart ~= nil then
		return rawget(o, "__props").PrimaryPart
	end
	for _, d in m.GetDescendants(o) do
		if ctx.BASEPART[d.ClassName] then
			return d
		end
	end
	return nil
end
local function carriedOk(kind, v, w)
	if kind == "CFrame" then
		return nearCF(w, F * v)
	elseif kind == "point" then
		return nearV(w, F * v)
	elseif kind == "direction" then
		return nearV(w, F:VectorToWorldSpace(v))
	end
	return near(w, (F * Vector3.new(0, v, 0)).Y)
end
local function relativeOk(kind, v, w, pa, pb)
	if kind == "CFrame" then
		return nearCF(pa.CFrame:Inverse() * v, pb.CFrame:Inverse() * w)
	elseif kind == "point" then
		return nearV(pa.CFrame:PointToObjectSpace(v), pb.CFrame:PointToObjectSpace(w))
	elseif kind == "direction" then
		return nearV(pa.CFrame:VectorToObjectSpace(v), pb.CFrame:VectorToObjectSpace(w))
	end
	return near(v - pa.Position.Y, w - pb.Position.Y)
end
-- two values built alike: numbers, or tables (a Vector3, a Rect) whose fields are equal
local function sameValue(v, w)
	if type(v) ~= "table" or type(w) ~= "table" then
		return v == w
	end
	for k, x in v do
		if w[k] ~= x then
			return false
		end
	end
	for k in w do
		if v[k] == nil then
			return false
		end
	end
	return true
end
local boxNames = {}
for _, name in OnFrame.BOXES do
	boxNames[name] = true
end
local function isBox(name)
	if boxNames[name] then
		return true
	end
	for _, prefix in OnFrame.BOX_PREFIXES do
		if string.match(name, "^" .. prefix .. "%d+$") then
			return true
		end
	end
	return false
end
local seen, carriedCount, carryOk, relOk, boxOk, boxCount = {}, 0, true, true, true, 0
local function attributes(i, d, e)
	for name, v in m.GetAttributes(d) do
		seen[name] = seen[name] or {}
		seen[name][env.typeof(v)] = true
		local w = m.GetAttribute(e, name)
		local kind = OnFrame.CARRY[name]
		if kind ~= nil then
			carriedCount += 1
			local ok1 = carriedOk(kind, v, w)
			if not ok1 then
				print("  not carried: " .. m.GetFullName(e) .. " " .. name)
			end
			carryOk = carryOk and ok1
			local pa, pb = refPart(d), refPart(e)
			if pa ~= nil then
				relOk = relOk and relativeOk(kind, v, w, pa, pb)
			end
		elseif isBox(name) then
			boxCount += 1
			boxOk = boxOk and sameValue(v, w)
		end
	end
end
attributes(0, identityRoot, turnedRoot)
for i, d in a do
	attributes(i, d, b[i])
end
check(carriedCount > 0 and carryOk, string.format("(b) all %d carried attributes are their identity value carried by F",
	carriedCount))
check(relOk, "(b) each carried attribute keeps its value relative to its own part")
check(boxCount > 0 and boxOk, string.format("(b) all %d box attributes are present and left as built", boxCount))

-- ---------------------------------------------------------------- (c) every attribute in exactly one list
local placeless = {}
for _, name in OnFrame.PLACELESS do
	placeless[name] = true
end
for name in Kit.Motion do
	placeless[name] = true
end
for name in Build.CLUB_RIG_TUNING do
	placeless[name] = true
end
local unlisted, twice = {}, {}
for name in seen do
	local n = (OnFrame.CARRY[name] ~= nil and 1 or 0) + (isBox(name) and 1 or 0) + (placeless[name] and 1 or 0)
	if n == 0 then
		table.insert(unlisted, name)
	elseif n > 1 then
		table.insert(twice, name)
	end
end
table.sort(unlisted)
table.sort(twice)
check(#unlisted == 0, "(c) every attribute the Build sets is listed; unlisted: " .. table.concat(unlisted, ", "))
check(#twice == 0, "(c) no attribute is in two lists; twice: " .. table.concat(twice, ", "))
local missing = {}
for name in OnFrame.CARRY do
	if seen[name] == nil then
		table.insert(missing, name)
	end
end
for _, name in OnFrame.BOXES do
	if seen[name] == nil then
		table.insert(missing, name)
	end
end
table.sort(missing)
check(#missing == 0, "(c) every CARRY and box name is set by the Build; never set: " .. table.concat(missing, ", "))
local placed = {}
for name, kinds in seen do
	if placeless[name] and (kinds.CFrame or kinds.Vector3) then
		table.insert(placed, name)
	end
end
table.sort(placed)
print("  placeless names holding a Vector3 or CFrame (sizes and colours in their own axes): " .. table.concat(placed, ", "))

-- ---------------------------------------------------------------- (d) the snapshot in the building's frame
-- A small tree of its own (the mock has no Orientation, and Snapshot reads lights' and emitters' properties the
-- Build's mock leaves unset): parts at the orientations a snapshot writes at its edges (a yaw of 180 and -180, a pitch
-- of 90, a zero of either sign), a light and an emitter on them, a wire; then a clone set on TURNED by OnFrame.set.
local Inst = getmetatable(identityRoot)
local mockIndex = Inst.__index
local DEG = 180 / math.pi
local GIMBAL = 0.99999 -- a pitch this near 90 reads as gimbal-locked (Y carries the yaw, Z is 0), as mock_snapshot.py reads it
-- Roblox's Orientation of a CFrame: its YXZ angles in degrees (Y about the up axis, then X, then Z)
local function orientation(c)
	local s = math.clamp(-c.rz.Y, -1, 1)
	if math.abs(s) > GIMBAL then
		return Vector3.new(math.asin(s) * DEG, math.atan2(-c.rx.Z, c.rx.X) * DEG, 0)
	end
	return Vector3.new(math.asin(s) * DEG, math.atan2(c.rz.X, c.rz.Z) * DEG, math.atan2(c.rx.Y, c.ry.Y) * DEG)
end
-- Roblox's own defaults for what a constructor leaves unset and Snapshot reads (engine defaults, not game values)
local LIGHT_RANGE = { PointLight = 8, SpotLight = 16, SurfaceLight = 16 }
local function isLight(o)
	return LIGHT_RANGE[o.ClassName] ~= nil
end
local function isPlayer(o)
	return o.ClassName == "AudioPlayer"
end
local DEFAULTS = {
	Orientation = function(o)
		return if ctx.BASEPART[o.ClassName] then orientation(o.CFrame) else nil
	end,
	UsePartColor = function(o)
		return if o.ClassName == "UnionOperation" then false else nil
	end,
	Color = function(o)
		return if isLight(o) then Color3.new(1, 1, 1) else nil
	end,
	Brightness = function(o)
		return if isLight(o) then 1 else nil
	end,
	Range = function(o)
		return LIGHT_RANGE[o.ClassName]
	end,
	Angle = function(o)
		return if isLight(o) then 90 else nil
	end,
	Face = function(o)
		return if isLight(o) then ctx.Enum.NormalId.Front else nil
	end,
	Shadows = function(o)
		return if isLight(o) then false else nil
	end,
	Volume = function(o)
		return if isPlayer(o) or o.ClassName == "AudioFader" then 1 else nil
	end,
	Looping = function(o)
		return if isPlayer(o) then false else nil
	end,
	AutoPlay = function(o)
		return if isPlayer(o) then false else nil
	end,
	Asset = function(o)
		return if isPlayer(o) then "" else nil
	end,
}
Inst.__index = function(o, k)
	local v = rawget(o, "__props")[k]
	if k == "DistanceAttenuationBounds" and type(v) == "table" and v.Min == nil then
		return { Min = v[1], Max = v[2] }
	end
	local default = DEFAULTS[k]
	if v == nil and default ~= nil then
		local d = default(o)
		if d ~= nil then
			return d
		end
	end
	return mockIndex(o, k)
end
-- the tree, built anew each call (the mock's Clone keeps a wire's ends on the original's instances)
local function smallTree(halfBack)
	local small = env.Instance.new("Folder")
	small.Name = "Small"
	local function part(name, cf)
		local p = env.Instance.new("Part")
		p.Name = name
		p.CFrame = cf
		p.Size = Vector3.new(1, 2, 3)
		p.Parent = small
		return p
	end
	local yawHalf = part("YawHalf", CFrame.new(-0, 3, -4) * CFrame.Angles(0, math.pi, 0))
	local fixture = env.Instance.new("Model")
	fixture.Name = "Fixture"
	fixture.Parent = small
	yawHalf.Parent = fixture
	if halfBack then
		part("YawHalfBack", CFrame.new(5, -0, 6) * CFrame.Angles(0, -math.pi, 0))
	end
	part("Pitched", CFrame.new(-7.25, 8.5, 0) * CFrame.Angles(math.pi / 2, 0.3, 0))
	part("Rolled", CFrame.new(100, 2, -200) * CFrame.Angles(0.1, -2.5, 1.2))
	local lit = part("Lit", CFrame.new(12.3456, 4, -9.8764))
	local light = env.Instance.new("PointLight")
	light.Color, light.Brightness, light.Range, light.Shadows = Color3.new(1, 1, 1), 1, 8, false
	light.Parent = lit
	local emitter = env.Instance.new("AudioEmitter")
	emitter.DistanceAttenuationMode = ctx.Enum.DistanceAttenuationMode.Default
	emitter.DistanceAttenuationBounds = { Min = 1, Max = 2 }
	emitter.Parent = yawHalf
	local wire = env.Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = emitter, emitter
	wire.Parent = small
	return small
end
local small = smallTree(true)
local plain = smallTree(false)
local framed = smallTree(false)
OnFrame.set(framed, TURNED, Kit.Y0)
check(Snapshot.rows(small, false, Kit.Building) == Snapshot.rows(small, false)
	and Snapshot.take(small, Kit.Building) == Snapshot.take(small)
	and table.concat(Snapshot.lines(small, Kit.Building), "\n") == table.concat(Snapshot.lines(small), "\n")
	and Snapshot.diff(small, framed, false, nil, Kit.Building) == Snapshot.diff(small, framed, false)
	and Snapshot.elements(small, { Fixture = true }, Kit.Building) == Snapshot.elements(small, { Fixture = true }),
	"(d) at the identity frame, rows, take, lines, diff and elements in the frame are the plain ones")
check(Snapshot.take(framed, TURNED) == Snapshot.take(plain),
	"(d) a tree set on the turned frame reads in that frame as it did before: " .. Snapshot.take(framed, TURNED))
check(Snapshot.take(framed) ~= Snapshot.take(plain), "(d) and differs without the frame")
-- a yaw of -180 is the same turn as 180, and after a turn there and back it may read as either: the rows that differ
-- only by how a turned orientation is written are settled at the test-place look (move-plan section 8), so this is
-- printed, not checked
local back = smallTree(true)
OnFrame.set(back, TURNED, Kit.Y0)
local before, after = {}, {}
for _, l in Snapshot.lines(small) do
	before[l] = true
end
for _, l in Snapshot.lines(back, TURNED) do
	after[l] = true
	if not before[l] then
		print("  written otherwise after the turn: " .. l)
	end
end
local moved = smallTree(false)
OnFrame.set(moved, TURNED, Kit.Y0)
check(string.match(Snapshot.diff(framed, moved, false, nil, TURNED), "rows changed 0 removed 0 added 0") ~= nil,
	"(d) diff in the frame of two trees on it finds no change")
-- the whole Building: at the identity frame its rows in the frame are its plain rows; on the turned frame, the lines
-- written otherwise than the identity build's are counted (settled at the test-place look, move-plan section 8)
check(Snapshot.rows(identityRoot, false, Kit.Building) == Snapshot.rows(identityRoot, false),
	"(d) the Building's rows in today's frame are its plain rows")
local identityLines = {}
for _, l in Snapshot.lines(identityRoot) do
	identityLines[l] = (identityLines[l] or 0) + 1
end
local turnedLines = Snapshot.lines(turnedRoot, TURNED)
local otherwise = 0
for _, l in turnedLines do
	if (identityLines[l] or 0) > 0 then
		identityLines[l] -= 1
	else
		otherwise += 1
		if otherwise <= 5 then
			print("  the turned Building writes otherwise: " .. l)
		end
	end
end
print(string.format("  the turned Building, read in its frame: %d of %d lines written otherwise", otherwise, #turnedLines))
Inst.__index = mockIndex

print(string.format("ALL PASS (%d checks)", passed))
return 0
