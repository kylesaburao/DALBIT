-- Offline geometry tests for the Part garments (studio/npc/Garments.luau): every kind dressed on a stand-in R15 rig at
-- rest with the real Kit.Npc.Garments, on small stand-ins for Vector3, CFrame and Instance (their maths as Roblox's:
-- CFrame.Angles is X then Y then Z, lookAt's -Z faces the target, fromMatrix's Z is X x Y). It checks what a Studio
-- build would only show: every piece a positive, finite size, welded to a rig part where it stands (Part0's CFrame
-- times C0), near that part, massless and without collision, in a colour Kit.Npc.Garments names; and the wedge
-- triangles (HEXA's facets, the hoodie's pocket sides) landing on their corners; and the light lines (brief 58): one
-- thin line per kind in Kit.Palette.LedWhite, its rods joined end to end, where its placement says. How a garment looks
-- is the outfit look-check's (captures in Studio). Kit comes in as source text with the stubs' host (kitload.luau loads
-- it), Plan straight from studio/build. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/npc/tests/garments.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("./kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../build/Plan"))
local Garments = require("../Garments")

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function check(cond: any, what: string)
	if not cond then
		error(what, 2)
	end
end

local EPS = 1e-6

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
local Vector3 = {
	new = V3.new,
	zero = V3.new(0, 0, 0),
	xAxis = V3.new(1, 0, 0),
	yAxis = V3.new(0, 1, 0),
	zAxis = V3.new(0, 0, 1),
}

-- ---------------------------------------------------------------- CFrame: a position and three unit columns
local CF = {}
local function cf(p, x, y, z)
	return setmetatable({ p = p, x = x, y = y, z = z }, CF)
end
local function rot(c, v) -- the rotation part applied to v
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
function CF.PointToObjectSpace(c, v)
	local d = v - c.p
	return V3.new(d:Dot(c.x), d:Dot(c.y), d:Dot(c.z))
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

-- ---------------------------------------------------------------- Instance
local Inst = {}
Inst.__index = Inst
function Inst:IsA(class)
	return class == self.ClassName or (class == "BasePart" and (self.ClassName == "Part" or self.ClassName == "WedgePart"))
end
function Inst:FindFirstChild(name)
	for _, c in self.children do
		if c.Name == name then
			return c
		end
	end
	return nil
end
local function newInstance(class)
	local o = setmetatable({ ClassName = class, Name = class, children = {} }, Inst)
	return setmetatable({}, {
		__index = o,
		__newindex = function(_, k, v)
			if k == "Parent" then
				if o.Parent then
					local list = o.Parent.children
					table.remove(list, table.find(list, o.proxy) :: number)
				end
				if v then
					table.insert(v.children, o.proxy)
				end
			end
			o[k] = v
		end,
	})
end
local Instance = {
	new = function(class)
		local p = newInstance(class)
		rawget(getmetatable(p), "__index").proxy = p
		return p
	end,
}
local Enum = { PartType = { Cylinder = "Cylinder", Ball = "Ball" } }

local env = getfenv(Garments.dress)
env.Vector3, env.CFrame, env.Instance, env.Enum = Vector3, CFrame, Instance, Enum

-- ---------------------------------------------------------------- the stand-in rig (R15 at rest, facing -Z)
local RIG = {
	Head = { V3.new(1.2, 1.2, 1.2), V3.new(0, 4.5, 0) },
	UpperTorso = { V3.new(2, 1.6, 1), V3.new(0, 3.3, 0) },
	LowerTorso = { V3.new(2, 0.4, 1), V3.new(0, 2.3, 0) },
	LeftUpperLeg = { V3.new(1, 1.2, 1), V3.new(-0.5, 1.5, 0) },
	RightUpperLeg = { V3.new(1, 1.2, 1), V3.new(0.5, 1.5, 0) },
	LeftUpperArm = { V3.new(1, 1.2, 1), V3.new(-1.5, 3.4, 0) },
	LeftLowerArm = { V3.new(1, 1, 1), V3.new(-1.5, 2.3, 0) },
	LeftHand = { V3.new(1, 0.3, 1), V3.new(-1.5, 1.65, 0) },
	RightUpperArm = { V3.new(1, 1.2, 1), V3.new(1.5, 3.4, 0) },
	RightLowerArm = { V3.new(1, 1, 1), V3.new(1.5, 2.3, 0) },
	RightHand = { V3.new(1, 0.3, 1), V3.new(1.5, 1.65, 0) },
}
local REACH = 3 -- studs: no piece's centre further than this from its part's (the garment bag's hem is the furthest)

local function rig()
	local model = Instance.new("Model")
	for name, spec in RIG do
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame = name, spec[1], CFrame.new(spec[2])
		p.Parent = model
	end
	return model
end

local G = Kit.Npc.Garments
local colours = {}
for _, v in G do
	if type(v) == "table" and v[2] then
		colours[v[2]] = true
	end
end

local function finite(n: number): boolean
	return n == n and n ~= math.huge and n ~= -math.huge
end

local function near(a, b): boolean
	return (a - b).Magnitude < EPS
end

-- every piece of a dressed kind, checked
local function pieces(model, kind: string): { any }
	local folder = model:FindFirstChild("Garment_" .. kind)
	check(folder, kind .. ": no Garment_" .. kind .. " folder")
	local out = {}
	for _, p in folder.children do
		local where = kind .. "." .. p.Name
		check(p:IsA("BasePart"), where .. " is not a part")
		local s = p.Size
		check(finite(s.X) and finite(s.Y) and finite(s.Z) and s.X > 0 and s.Y > 0 and s.Z > 0,
			where .. ": size not positive and finite")
		check(finite(p.CFrame.p.X) and finite(p.CFrame.p.Y) and finite(p.CFrame.p.Z), where .. ": no finite place")
		local weld = p.children[1]
		check(weld and weld.ClassName == "Weld" and weld.Part1 == p, where .. ": no weld")
		local part0 = weld.Part0
		check(RIG[part0.Name], where .. ": welded to no rig part")
		local placed = part0.CFrame * weld.C0
		check(near(placed.p, p.CFrame.p) and near(placed.x, p.CFrame.x) and near(placed.y, p.CFrame.y),
			where .. ": its weld does not hold it where it stands")
		check((p.CFrame.p - part0.CFrame.p).Magnitude <= REACH, where .. ": far from " .. part0.Name)
		check(p.Massless and p.CanCollide == false and p.CanQuery == false and p.CanTouch == false,
			where .. ": not massless, or collides")
		check(colours[p.Color], where .. ": a colour Kit.Npc.Garments does not name")
		table.insert(out, p)
	end
	check(#out > 0, kind .. ": no pieces")
	return out
end

-- the corners of a WedgePart's triangle (its bottom front, bottom back and top back edges' middles), in part's frame
local function wedgeCorners(w, part)
	local s = w.Size
	local out = {}
	for _, c in { V3.new(0, -s.Y / 2, -s.Z / 2), V3.new(0, -s.Y / 2, s.Z / 2), V3.new(0, s.Y / 2, s.Z / 2) } do
		table.insert(out, part.CFrame:PointToObjectSpace(w.CFrame * c))
	end
	return out
end

-- ---------------------------------------------------------------- tests
test("every kind dresses the rig: sizes, welds, places and colours", function()
	local kinds = {}
	for kind in Garments.KINDS do
		table.insert(kinds, kind)
	end
	table.sort(kinds)
	for _, kind in kinds do
		local model = rig()
		Garments.dress(model, { kind }, G)
		pieces(model, kind)
	end
end)

test("the lightstick glows in Kit.Celeb's signal red, on the right hand", function()
	local model = rig()
	Garments.dress(model, { "Lightstick" }, G)
	local glow = model:FindFirstChild("Garment_Lightstick"):FindFirstChild("Glow")
	check(glow and glow.Color == Kit.Celeb.SignalRed[2], "the glow's colour")
	check(glow.Material == Kit.Celeb.SignalRed[1], "the glow's material")
	check(glow.children[1].Part0.Name == "RightHand", "in the right hand")
end)

test("HEXA's mask: six facets whose wedges meet at the raised centre and the hexagon's corners", function()
	local model = rig()
	Garments.dress(model, { "HexMask" }, G)
	local head = model:FindFirstChild("Head")
	local fit, h = G.HexMaskFit, RIG.Head[1]
	local plane = -(h.Z / 2 + fit.Standoff * h.Z)
	local cy = fit.Y * h.Y
	local apex = V3.new(0, cy, plane - fit.Rise * h.X)
	local r = fit.Radius * h.X
	local folder = model:FindFirstChild("Garment_HexMask")
	for k = 1, 6 do
		local t0, t1 = 2 * math.pi * (k - 1) / 6, 2 * math.pi * k / 6
		local a = V3.new(r * math.cos(t0), cy + r * math.sin(t0), plane)
		local b = V3.new(r * math.cos(t1), cy + r * math.sin(t1), plane)
		local corners = {}
		for i = 1, 2 do
			local w = folder:FindFirstChild(`Facet{k}_{i}`)
			check(w and w.ClassName == "WedgePart", `facet {k} wedge {i}`)
			for _, c in wedgeCorners(w, head) do
				table.insert(corners, c)
			end
		end
		for _, want in { a, b, apex } do
			local found = false
			for _, c in corners do
				found = found or near(c, want)
			end
			check(found, `facet {k}: no wedge corner at a triangle corner`)
		end
		-- every wedge corner is a triangle corner or on one of its sides (the foot, on the longest)
		local function onSide(c, p, q)
			local t = (c - p):Dot(q - p) / (q - p):Dot(q - p)
			return t >= -EPS and t <= 1 + EPS and (c - p):Cross(q - p).Magnitude < EPS
		end
		for _, c in corners do
			check(onSide(c, a, b) or onSide(c, b, apex) or onSide(c, apex, a), `facet {k}: a wedge corner off the triangle`)
		end
	end
end)

test("the hoodie's pocket sides: right triangles from the pocket's top edge out to its bottom corner", function()
	local model = rig()
	Garments.dress(model, { "Hood" }, G)
	local upper = model:FindFirstChild("UpperTorso")
	local folder = model:FindFirstChild("Garment_Hood")
	local fit, s = G.HoodFit, RIG.UpperTorso[1]
	local top, bottom = -s.Y / 2 + fit.PocketTop * s.Y, -s.Y / 2
	local width, lip = fit.PocketWidth * s.X, fit.PocketLip * s.X
	for _, side in { { "PocketLeft", -1 }, { "PocketRight", 1 } } do
		local corners = {}
		for i = 1, 2 do
			local w = folder:FindFirstChild(side[1] .. i)
			if w then
				for _, c in wedgeCorners(w, upper) do
					table.insert(corners, c)
				end
			end
		end
		check(#corners >= 3, side[1] .. ": no wedge")
		local sx = side[2]
		for _, want in { { sx * (width / 2 - lip), top }, { sx * (width / 2 - lip), bottom }, { sx * width / 2, bottom } } do
			local found = false
			for _, c in corners do
				found = found or (math.abs(c.X - want[1]) < EPS and math.abs(c.Y - want[2]) < EPS)
			end
			check(found, side[1] .. ": a corner missing")
		end
	end
end)

test("the team jacket's sleeves go on each arm part; the earpiece's tube runs from the ear to the collar", function()
	local model = rig()
	Garments.dress(model, { "TeamJacket", "Earpiece" }, G)
	local jacket = model:FindFirstChild("Garment_TeamJacket")
	for _, arm in { "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm" } do
		local sleeve = jacket:FindFirstChild("Sleeve" .. arm)
		check(sleeve and sleeve.children[1].Part0.Name == arm, arm .. ": no sleeve on it")
	end
	local ear = model:FindFirstChild("Garment_Earpiece")
	local fit = G.EarpieceFit
	local first, last = ear:FindFirstChild("Coil1"), ear:FindFirstChild("Coil" .. fit.Segments)
	check(first and last, "the tube's segments")
	local head = RIG.Head
	-- the tube's first segment starts under the bud on the head's right, the last ends at the collar
	local bud = model:FindFirstChild("Garment_Earpiece"):FindFirstChild("Bud")
	check(bud.CFrame.p.X > head[2].X, "the bud on the right")
	local collar = RIG.UpperTorso[2] + V3.new(fit.CollarX * RIG.UpperTorso[1].X, RIG.UpperTorso[1].Y / 2,
		fit.CollarZ * RIG.UpperTorso[1].Z)
	local axis = last.CFrame.x * (last.Size.X / 2)
	check(near(last.CFrame.p + axis, collar) or near(last.CFrame.p - axis, collar), "the tube ends at the collar")
end)

test("the team jacket stays under the face: no piece above the lip line, the collar's front ends off the chin",
	function()
	local model = rig()
	Garments.dress(model, { "TeamJacket" }, G)
	local head, upper = RIG.Head, RIG.UpperTorso
	-- the classic faces' mouth: a quarter of the head's height under its centre (the tests' own reading of the face
	-- textures); the chin sits just under UpperTorso's top (docs/DECISIONS.md, the Kit lock's seated measures)
	local lip = head[2].Y - head[1].Y / 4
	for _, p in pieces(model, "TeamJacket") do
		local s = p.Size / 2
		for _, c in { V3.new(-s.X, -s.Y, -s.Z), V3.new(s.X, -s.Y, -s.Z), V3.new(-s.X, s.Y, -s.Z),
			V3.new(s.X, s.Y, -s.Z), V3.new(-s.X, -s.Y, s.Z), V3.new(s.X, -s.Y, s.Z), V3.new(-s.X, s.Y, s.Z),
			V3.new(s.X, s.Y, s.Z) } do
			check((p.CFrame * c).Y < lip, p.Name .. " rises to the lip line")
		end
	end
	-- the collar's front ends: beside the chin, no nearer the middle than its half-width (the chin taken as half the
	-- head's width, the jaw narrowing under the cheeks)
	local open = G.TeamJacketFit.Opening * upper[1].X / 2
	check(open >= head[1].X / 4, "the collar's front ends under the chin")
end)

-- the light lines (brief 58): each kind and its placement in Kit.Npc.Garments.LightLineFit
local LIGHT_LINES = {
	LightLineCap = "Cap",
	LightLineSeam = "Seam",
	LightLineShoulder = "Shoulder",
	LightLineCuff = "Cuff",
}

-- a light line's rods in order, each as its two ends in its part's frame: { a, b, part }
local function lineRods(model, kind: string): { any }
	local out = {}
	for _, p in pieces(model, kind) do
		local part = p.children[1].Part0
		local axis = p.CFrame.x * (p.Size.X / 2)
		local a = part.CFrame:PointToObjectSpace(p.CFrame.p - axis)
		local b = part.CFrame:PointToObjectSpace(p.CFrame.p + axis)
		table.insert(out, { a = a, b = b, part = part, piece = p })
	end
	return out
end

test("the light lines: one thin cool-white Neon line per kind, rods end to end, no light object", function()
	local thick = G.LightLineFit.Thick * RIG.UpperTorso[1].X
	for kind, key in LIGHT_LINES do
		check(Garments.KINDS[kind], kind .. ": not a Garments kind")
		local model = rig()
		Garments.dress(model, { kind }, G)
		local rods = lineRods(model, kind)
		for k, r in rods do
			local p, where = r.piece, `{kind}.{r.piece.Name}`
			local white = Kit.Palette.LedWhite
			check(p.Color == white[2] and p.Material == white[1], where .. ": not Kit.Palette.LedWhite")
			check(p.Shape == Enum.PartType.Cylinder, where .. ": not a round rod")
			local across = math.abs(p.Size.Y - thick) < EPS and math.abs(p.Size.Z - thick) < EPS
			check(across, where .. ": not LightLineFit.Thick of UpperTorso's width across")
			check(p.Size.X > thick, where .. ": shorter than it is thick, a dot, not a line")
			check(#p.children == 1, where .. ": something besides its weld (a light object?)")
			check(r.part.Name == G.LightLineFit[key].Part, where .. ": not on " .. G.LightLineFit[key].Part)
			local nextRod = rods[k + 1]
			if nextRod ~= nil then
				check(near(r.b, nextRod.a), where .. ": does not meet the next rod")
			end
		end
	end
end)

test("the light lines sit at their placements: brim front, left chest, right shoulder, left wrist", function()
	local function ends(kind: string): ({ any }, any)
		local model = rig()
		Garments.dress(model, { kind }, G)
		local rods = lineRods(model, kind)
		local points = {}
		for _, r in rods do
			table.insert(points, r.a)
			table.insert(points, r.b)
		end
		return points, rods[1].part
	end
	local cap, head = ends("LightLineCap")
	for _, c in cap do
		check(c.Z < -head.Size.Z / 2 and c.Y > 0, "the cap line: in front of the face, above the head's middle")
	end
	local seam, upper = ends("LightLineSeam")
	for _, c in seam do
		check(c.Z < -upper.Size.Z / 2 and c.X < 0, "the seam: on the front of the chest, its left")
	end
	local shoulder = ends("LightLineShoulder")
	for _, c in shoulder do
		check(c.Y > upper.Size.Y / 2 and c.X > 0, "the shoulder line: over the torso's top, its right")
	end
	local cuff, arm = ends("LightLineCuff")
	check(near(arm.CFrame.p, RIG.LeftLowerArm[2]), "the cuff: on the left lower arm")
	for _, c in cuff do
		-- outside the round arm the part's box holds (the ellipse its sides touch)
		local outside = (c.X / (arm.Size.X / 2)) ^ 2 + (c.Z / (arm.Size.Z / 2)) ^ 2 > 1
		check(c.Y < 0 and outside, "the cuff: round the wrist end, clear of the arm")
	end
	check(near(cuff[1], cuff[#cuff]), "the cuff: a closed ring")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
