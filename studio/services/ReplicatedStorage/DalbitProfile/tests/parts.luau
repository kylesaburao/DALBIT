-- Offline tests for the wearables' and the table flair's parts (phase 6c1): every spec in studio/build/Catalogue.luau's
-- Parts built by studio/services/ReplicatedStorage/DalbitProfile/ProfileParts.luau with the real Kit.Profile, on small
-- stand-ins for Vector3, CFrame and Instance (their maths as Roblox's: CFrame.Angles is X then Y then Z, lookAt's -Z
-- faces the target, fromMatrix's Z is X x Y; as studio/npc's garment tests) and a stand-in R15 rig at rest. It checks
-- what a Studio build would only show: every wearable and flair item has a spec and builds; every part a positive,
-- finite size in a built-in material; a wearable's parts welded to its rig part where they stand, within the body's
-- box grown by Kit.Profile.Parts.Reach and above the floor, a HEAD item under the title billboard; a flair piece's
-- footprint within its house piece's grown by FlairReach, nothing under its foot, a cup's Liquid ready for the house's
-- fill; and no middle dot in any catalogue or finish string. The table flair's contract with 6b1: the slots
-- Kit.Profile.Flair names are Setting's and the food recipes' TableDetail slots; the set the profile server sends
-- (ProfileParts.flairSet) is the one Setting.equip stores; every 6b module the profile server hooks and that loads
-- offline (Setting, TableDetail) has each function the server's module() asks of it, read from Profile.server.luau's
-- source; and ProfileParts.flairs, registered on the real TableDetail, wears a slot's own items and nothing else. How an
-- item looks is the Studio look-check's. Plan.luau, Kit.luau and Profile.server.luau are passed in as source text, the
-- first two loaded in a shim environment (as tests/profile.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitProfile/tests/parts.luau studio/build/Plan.luau kit studio/services/ServerScriptService/DalbitProfile/Profile.server.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ProfileParts = require("../ProfileParts")
local Catalogue = require("../../../../build/Catalogue")

local Setting = require("../../../ServerScriptService/DalbitFood/Setting")
local TableDetail = require("../../DalbitFood/TableDetail")

local planSrc, kitSrc, profileSrc = ...
assert(planSrc and kitSrc and profileSrc, "pass Plan.luau, Kit.luau and Profile.server.luau source (see the header)")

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

-- ---------------------------------------------------------------- Instance
local Inst = {}
Inst.__index = Inst
function Inst:IsA(class)
	return class == self.ClassName
		or (class == "BasePart" and (self.ClassName == "Part" or self.ClassName == "WedgePart"))
end
function Inst:FindFirstChild(name)
	for _, c in self.children do
		if c.Name == name then
			return c
		end
	end
	return nil
end
function Inst:GetChildren()
	return table.clone(self.children)
end
function Inst:GetDescendants()
	local out = {}
	for _, c in self.children do
		table.insert(out, c)
		for _, d in c:GetDescendants() do
			table.insert(out, d)
		end
	end
	return out
end
function Inst:SetAttribute(k, v)
	self.attributes[k] = v
end
function Inst:GetAttribute(k)
	return self.attributes[k]
end
function Inst:AddTag(tag)
	self.tags[tag] = true
end
function Inst:HasTag(tag)
	return self.tags[tag] == true
end
local instances = setmetatable({}, { __mode = "k" })
local function newInstance(class)
	local o = setmetatable({ ClassName = class, Name = class, children = {}, attributes = {}, tags = {} }, Inst)
	local proxy = setmetatable({}, {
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
	o.proxy = proxy
	instances[proxy] = true
	return proxy
end
local Instance = { new = newInstance }
local Enum = {
	PartType = { Block = "Block", Cylinder = "Cylinder", Ball = "Ball" },
	SurfaceType = { Smooth = "Smooth" },
}

local env = getfenv(ProfileParts.pieces)
env.Vector3, env.CFrame, env.Instance, env.Enum = Vector3, CFrame, Instance, Enum
-- TableDetail.wear checks the builder's Model as Roblox's typeof would
local warnings = {}
local tdEnv = getfenv(TableDetail.wear)
tdEnv.typeof = function(x)
	return if instances[x] then "Instance" else type(x)
end
tdEnv.warn = function(...)
	table.insert(warnings, table.concat({ ... }, " "))
end

-- ---------------------------------------------------------------- Kit, offline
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
local modules = {}
local function load(src, name)
	local kenv = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return colour(r / 255, g / 255, b / 255)
			end,
			new = colour,
		},
		Enum = enumProxy("Enum"),
		Vector3 = Vector3,
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, kenv)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Plan = modules.Plan
local Kit = load(kitSrc, "Kit")
local K = Kit.Profile

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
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

-- ---------------------------------------------------------------- the stand-in rig: R15 at rest, facing -Z
-- Roblox's blocky R15 at body scale 1 (the part sizes Roblox gives it), stacked from the floor at 0: feet, legs, the
-- torso, the head; the arms hang from the shoulders at the torso's sides. Its height is checked against Plan.AVATAR_H.
local RIG = {
	LeftFoot = { V3.new(1, 0.3, 1), V3.new(-0.5, 0.15, 0) },
	RightFoot = { V3.new(1, 0.3, 1), V3.new(0.5, 0.15, 0) },
	LeftLowerLeg = { V3.new(1, 0.9, 1), V3.new(-0.5, 0.75, 0) },
	RightLowerLeg = { V3.new(1, 0.9, 1), V3.new(0.5, 0.75, 0) },
	LeftUpperLeg = { V3.new(1, 1.2, 1), V3.new(-0.5, 1.8, 0) },
	RightUpperLeg = { V3.new(1, 1.2, 1), V3.new(0.5, 1.8, 0) },
	LowerTorso = { V3.new(2, 0.4, 1), V3.new(0, 2.6, 0) },
	UpperTorso = { V3.new(2, 1.6, 1), V3.new(0, 3.6, 0) },
	Head = { V3.new(1.2, 1.2, 1.2), V3.new(0, 5, 0) },
	LeftUpperArm = { V3.new(1, 1.2, 1), V3.new(-1.5, 3.8, 0) },
	LeftLowerArm = { V3.new(1, 1, 1), V3.new(-1.5, 2.7, 0) },
	LeftHand = { V3.new(1, 0.3, 1), V3.new(-1.5, 2.05, 0) },
	RightUpperArm = { V3.new(1, 1.2, 1), V3.new(1.5, 3.8, 0) },
	RightLowerArm = { V3.new(1, 1, 1), V3.new(1.5, 2.7, 0) },
	RightHand = { V3.new(1, 0.3, 1), V3.new(1.5, 2.05, 0) },
}

local function rig()
	local model = newInstance("Model")
	for name, spec in RIG do
		local p = newInstance("Part")
		p.Name = name
		p.Size = spec[1]
		p.CFrame = CFrame.new(spec[2])
		p.Parent = model
	end
	return model
end

-- the body's box: every rig part's
local bodyMin, bodyMax = V3.new(math.huge, math.huge, math.huge), V3.new(-math.huge, -math.huge, -math.huge)
for _, spec in RIG do
	local h = spec[1] / 2
	local lo, hi = spec[2] - h, spec[2] + h
	bodyMin = V3.new(math.min(bodyMin.X, lo.X), math.min(bodyMin.Y, lo.Y), math.min(bodyMin.Z, lo.Z))
	bodyMax = V3.new(math.max(bodyMax.X, hi.X), math.max(bodyMax.Y, hi.Y), math.max(bodyMax.Z, hi.Z))
end

-- points on a part's surface that bound it (world): a block's eight corners; a Cylinder's two end circles (its axis
-- its X), a Ball's three great circles, each sampled every SAMPLE degrees, so a round piece is not judged by its box
local SAMPLE = 15
local function corners(p)
	local c, size, out = p.CFrame, p.Size, {}
	if p.Shape == "Cylinder" or p.Shape == "Ball" then
		local r = size.Y / 2
		for a = 0, 360 - SAMPLE, SAMPLE do
			local ca, sa = r * math.cos(math.rad(a)), r * math.sin(math.rad(a))
			if p.Shape == "Cylinder" then
				for _, sx in { -1, 1 } do
					table.insert(out, c * V3.new(sx * size.X / 2, ca, sa))
				end
			else
				table.insert(out, c * V3.new(ca, sa, 0))
				table.insert(out, c * V3.new(ca, 0, sa))
				table.insert(out, c * V3.new(0, ca, sa))
			end
		end
		return out
	end
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				table.insert(out, c * V3.new(sx * size.X / 2, sy * size.Y / 2, sz * size.Z / 2))
			end
		end
	end
	return out
end

local function finite(v)
	return v == v and v > -math.huge and v < math.huge
end

local function sizeOk(p)
	local s = p.Size
	return finite(s.X) and finite(s.Y) and finite(s.Z) and s.X > 0 and s.Y > 0 and s.Z > 0
end

-- the slots whose items are parts: wearables (an `on` part) and flair (a `house` piece)
local function kindOf(slot)
	local d = Catalogue.PartSlots[slot]
	return d and (if d.on then "wear" elseif d.house then "flair" else nil)
end

-- ---------------------------------------------------------------- the built-in materials (Enum.Material's names)
local BUILT_IN = {}
for _, n in
	{
		"Plastic",
		"SmoothPlastic",
		"Neon",
		"Wood",
		"WoodPlanks",
		"Marble",
		"Slate",
		"Concrete",
		"Granite",
		"Brick",
		"Pebble",
		"Cobblestone",
		"CorrodedMetal",
		"DiamondPlate",
		"Foil",
		"Metal",
		"Grass",
		"Sand",
		"Fabric",
		"Ice",
		"Glass",
		"ForceField",
		"Basalt",
		"Asphalt",
		"LeafyGrass",
		"Salt",
		"Limestone",
		"Pavement",
		"Rock",
		"Ground",
		"Mud",
		"Snow",
		"Sandstone",
		"CrackedLava",
		"Glacier",
		"Cardboard",
		"Carpet",
		"CeramicTiles",
		"ClayRoofTiles",
		"RoofShingles",
		"Leather",
		"Plaster",
		"Rubber",
	}
do
	BUILT_IN["Enum.Material." .. n] = true
end

-- ---------------------------------------------------------------- tests

test("the stand-in rig stands about Plan.AVATAR_H tall", function()
	check(
		math.abs(bodyMax.Y - bodyMin.Y - Plan.AVATAR_H) <= 0.05 * Plan.AVATAR_H,
		`rig height {bodyMax.Y - bodyMin.Y} vs AVATAR_H {Plan.AVATAR_H}`
	)
	check(math.abs(bodyMin.Y) < EPS, "the rig stands on the floor at 0")
end)

test("every wearable and flair item has a spec, and only those", function()
	local n = 0
	for _, item in Catalogue.List do
		local kind = kindOf(item.slot)
		if kind then
			n += 1
			check(Catalogue.Parts[item.id], "no spec for " .. item.id)
		end
	end
	for id in Catalogue.Parts do
		local item = Catalogue.Items[id]
		check(item, "a spec for no item: " .. id)
		check(kindOf(item.slot), "a spec in a slot without parts: " .. id)
	end
	-- decision 25's list and brief 61's VIP set and premium line: the first NEW IN SHOP batch: 34 wearables (5 PIN, 9 NECK, 7 HEAD,
	-- 4 FACE, 2 POCKET, 7 HAND) and 23 flair (12 CHOPSTICKS, 5 of them the TONGS made chopsticks, 7 CUP, 4 PLATE)
	check(n == 57, "34 wearables and 23 flair items, got " .. n)
end)

test("every slot with parts names its part, anchor and unit; every flair slot is a Kit.Profile.Flair slot", function()
	for slot, d in Catalogue.PartSlots do
		check(table.find(Catalogue.Slots, slot), "no slot " .. slot)
		if d.on then
			check(RIG[d.on], slot .. ": no rig part " .. d.on)
			check(#d.anchor == 3, slot .. ": anchor")
		else
			check(K.Flair[slot] == d.house, slot .. ": house " .. tostring(d.house) .. " is not Kit.Profile.Flair's")
			check(K.FlairBase[d.house], slot .. ": no FlairBase " .. d.house)
		end
	end
	for slot in K.Flair do
		check(Catalogue.PartSlots[slot], "Kit.Profile.Flair's " .. slot .. " has no PartSlots entry")
	end
end)

test("every finish is a built-in material with a colour", function()
	for name in K.Finish do
		local f = ProfileParts.finish(Kit, name)
		check(BUILT_IN[f[1].Name], name .. ": not a built-in material: " .. tostring(f[1].Name))
		check(type(f[2]) == "table" and f[2].R, name .. ": no colour")
		check(f.Transparency >= 0 and f.Transparency < 1, name .. ": transparency")
	end
end)

test("every piece names a finish in Kit.Profile.Finish", function()
	for id, spec in Catalogue.Parts do
		for i, op in spec.pieces do
			check(type(op[2]) == "string", `{id} piece {i}: no name`)
			check(K.Finish[op.f], `{id} {op[2]}: no finish {tostring(op.f)}`)
		end
	end
end)

test("every wearable builds on the rig, welded where it stands, within the body and above the floor", function()
	local T = K.Title
	for _, item in Catalogue.List do
		if kindOf(item.slot) == "wear" then
			local character = rig()
			local model, top = ProfileParts.wear(character, item.id, Kit, Catalogue)
			check(model, item.id .. ": no model")
			check(model.Name == string.format(K.Parts.Model, item.slot), item.id .. ": model name")
			local parts = model:GetChildren()
			check(#parts > 0, item.id .. ": no parts")
			local spec = ProfileParts.spec(Catalogue, item.id)
			local body = character:FindFirstChild(spec.on)
			for _, p in parts do
				check(p:IsA("BasePart"), item.id .. ": not a part")
				check(sizeOk(p), `{item.id} {p.Name}: size`)
				check(
					p.Massless and not p.CanCollide and not p.CanQuery and not p.CanTouch and not p.Anchored,
					`{item.id} {p.Name}: not a massless decor piece`
				)
				local w = p:FindFirstChild("Weld")
				check(w and w.Part0 == body and w.Part1 == p, `{item.id} {p.Name}: not welded to {spec.on}`)
				local at = (body.CFrame * w.C0).p
				check((at - p.CFrame.p).Magnitude < EPS, `{item.id} {p.Name}: not where its weld holds it`)
				for _, c in corners(p) do
					check(c.Y > 0, `{item.id} {p.Name}: under the floor`)
					check(
						c.X > bodyMin.X - K.Parts.Reach
							and c.X < bodyMax.X + K.Parts.Reach
							and c.Y < bodyMax.Y + K.Parts.Reach
							and c.Z > bodyMin.Z - K.Parts.Reach
							and c.Z < bodyMax.Z + K.Parts.Reach,
						`{item.id} {p.Name}: outside the body's box by more than Reach`
					)
				end
			end
			if item.slot == "HEAD" then
				check(
					top <= T.Offset - T.Height / 2,
					`{item.id}: top {top} over the head's centre reaches the title (from {T.Offset - T.Height / 2})`
				)
			end
		end
	end
end)

test("every flair piece builds anchored at its house piece's foot, within its footprint", function()
	for _, item in Catalogue.List do
		if kindOf(item.slot) == "flair" then
			local model = ProfileParts.flair(item.id, Kit, Catalogue)
			check(model, item.id .. ": no model")
			check(model.WorldPivot.p.Magnitude < EPS, item.id .. ": pivot not at the foot")
			local spec = ProfileParts.spec(Catalogue, item.id)
			local base = K.FlairBase[spec.house].size
			local hx, hz = base.X / 2 + K.Parts.FlairReach, base.Z / 2 + K.Parts.FlairReach
			local liquids = 0
			for _, p in model:GetChildren() do
				check(sizeOk(p), `{item.id} {p.Name}: size`)
				check(p.Anchored and not p.CanCollide and not p.CanTouch, `{item.id} {p.Name}: not anchored decor`)
				for _, c in corners(p) do
					check(c.Y > -EPS, `{item.id} {p.Name}: under its foot ({c.Y})`)
					if spec.house == "Cup" or spec.house == "Plate" then
						-- round pieces: within the house circle grown by FlairReach
						check(
							math.sqrt(c.X * c.X + c.Z * c.Z) <= base.X / 2 + K.Parts.FlairReach + EPS,
							`{item.id} {p.Name}: past the house footprint`
						)
					else
						check(
							math.abs(c.X) <= hx + EPS and math.abs(c.Z) <= hz + EPS,
							`{item.id} {p.Name}: past the house footprint ({c.X}, {c.Z})`
						)
					end
				end
				if p.Name == K.Parts.Liquid then
					liquids += 1
					check(
						p.Shape == "Cylinder" and p:GetAttribute("FullH") == p.Size.X and p:GetAttribute("RelCF"),
						item.id .. ": Liquid lacks the fill attributes"
					)
					check(p.Transparency == 1, item.id .. ": Liquid not laid empty")
				end
			end
			check(liquids == (if item.slot == "CUP" then 1 else 0), `{item.id}: {liquids} Liquid parts`)
		end
	end
end)

test("every cup's liquid fits inside the hollow walls round it", function()
	for id, spec in Catalogue.Parts do
		if Catalogue.Items[id].slot == "CUP" then
			local liquid
			for _, op in spec.pieces do
				if op[1] == "liquid" then
					liquid = op
				end
			end
			local lo, hi = liquid.p[2], liquid.p[2] + liquid.h
			local function inside(y0, y1, inner, what)
				if y1 > lo + EPS and y0 < hi - EPS then
					check(
						inner > liquid.d,
						`{id}: the liquid ({liquid.d} across) pokes through {what} ({inner} inside)`
					)
				end
			end
			for _, op in spec.pieces do
				if op[1] == "lathe" and op.wall then
					local y0 = op.p[2]
					for _, st in op.steps do
						inside(y0, op.p[2] + st[1], st[2] - 2 * op.wall, op[2])
						y0 = op.p[2] + st[1]
					end
				elseif op[1] == "ring" then
					inside(op.p[2] - op.h / 2, op.p[2] + op.h / 2, op.d - 2 * op.t, op[2])
				end
			end
		end
	end
end)

test("the display rig (Kit.Profile.Display.Rig) is the stand-in rig's sizes", function()
	for name, size in K.Display.Rig do
		local mine = RIG[name]
		check(mine, "the stand-in rig has no " .. name)
		check(size.X == mine[1].X and size.Y == mine[1].Y and size.Z == mine[1].Z, name .. ": another size")
	end
end)

test("every wearable and flair item builds on show: anchored, still, its base at its pivot", function()
	for _, item in Catalogue.List do
		local kind = kindOf(item.slot)
		if kind then
			local m = ProfileParts.display(item.id, Kit, Catalogue)
			check(m, item.id .. ": nothing on show")
			local parts = m:GetChildren()
			local built = if kind == "wear"
				then ProfileParts.wear(rig(), item.id, Kit, Catalogue)
				else ProfileParts.flair(item.id, Kit, Catalogue)
			-- a wearable on show stands on its slot's stand (Catalogue.PartSlots' `stand`), if any
			local spec = ProfileParts.spec(Catalogue, item.id)
			local stand = if kind == "wear" and spec.stand then #ProfileParts.pieces({ pieces = spec.stand }, 1) else 0
			check(#parts == #built:GetChildren() + stand, item.id .. ": not the worn item's parts and its stand")
			local pivot = m.WorldPivot.p
			local lo, hi = math.huge, -math.huge
			local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
			for _, p in parts do
				check(
					p.Anchored == true and p.CanCollide == false and p.CanQuery == false and p.CanTouch == false,
					item.id .. "." .. p.Name .. ": not still"
				)
				check(sizeOk(p), item.id .. "." .. p.Name .. ": a bad size")
				for _, c in corners(p) do
					lo, hi = math.min(lo, c.Y), math.max(hi, c.Y)
					x0, x1, z0, z1 = math.min(x0, c.X), math.max(x1, c.X), math.min(z0, c.Z), math.max(z1, c.Z)
				end
			end
			check(lo >= pivot.Y - EPS, item.id .. ": below its base by " .. (pivot.Y - lo))
			check(hi > pivot.Y, item.id .. ": nothing over its base")
			check(
				pivot.X >= x0 - EPS and pivot.X <= x1 + EPS and pivot.Z >= z0 - EPS and pivot.Z <= z1 + EPS,
				item.id .. ": its base outside its footprint"
			)
		end
	end
	check(ProfileParts.display("title_vip", Kit, Catalogue) == nil, "a title on show")
	check(ProfileParts.display("move_tutting", Kit, Catalogue) == nil, "a dance on show")
end)

test("no item without parts builds, and a missing rig part builds nothing", function()
	check(ProfileParts.wear(rig(), "title_vip", Kit, Catalogue) == nil, "a title built")
	check(ProfileParts.flair("pin_brass_moon", Kit, Catalogue) == nil, "a pin built as flair")
	check(ProfileParts.wear(rig(), "cup_brass_soju", Kit, Catalogue) == nil, "a cup built as a wearable")
	check(ProfileParts.wear(newInstance("Model"), "pin_brass_moon", Kit, Catalogue) == nil, "built on no rig")
end)

test("no middle dot in any catalogue or finish string", function()
	local seen = {}
	local function scan(v, path)
		if type(v) == "string" then
			check(not string.find(v, "\u{00B7}", 1, true), "a middle dot at " .. path)
		elseif type(v) == "table" and not seen[v] then
			seen[v] = true
			for k, x in v do
				scan(k, path .. "." .. tostring(k))
				scan(x, path .. "." .. tostring(k))
			end
		end
	end
	scan(Catalogue, "Catalogue")
	scan(K.Parts, "Kit.Profile.Parts")
	scan(K.Finish, "Kit.Profile.Finish")
end)

-- ---------------------------------------------------------------- the table flair's contract with 6b1

test("Kit.Profile.Flair's slots are Setting's and the food recipes' TableDetail slots, each a house piece", function()
	local S, D = Kit.Food.Setting, Kit.Food.Detail
	local want = {}
	for _, slot in S.Slots do
		want[slot] = true
	end
	local seen = {}
	for slot, name in K.Flair do
		check(want[name], `{slot}: {name} is not a Kit.Food.Setting slot`)
		check(
			Catalogue.PartSlots[slot] and Catalogue.PartSlots[slot].house == name,
			`{slot}: no PartSlots house {name}`
		)
		seen[name] = true
	end
	for name in want do
		check(seen[name], `Setting's slot {name} has no Kit.Profile.Flair slot`)
	end
	check(seen[D.CupSlot] and seen[D.PlateSlot], "the food recipes' Cup or Plate slot is not a flair slot")
end)

test("the set the profile server sends is the shape Setting.equip stores", function()
	local equipped, items = {}, {}
	for _, item in Catalogue.List do
		if K.Flair[item.slot] and not equipped[item.slot] then
			equipped[item.slot] = item.id
			items[K.Flair[item.slot]] = item.id
		end
	end
	equipped.PIN = "pin_brass_moon" -- a wearable never reaches the set
	local set = ProfileParts.flairSet(Kit, equipped)
	local n = 0
	for name, id in set do
		n += 1
		check(items[name] == id, `{name}: {id}`)
	end
	for _, name in K.Flair do
		check(set[name] ~= nil, `{name} missing from a full set`)
	end
	local player = {}
	Setting.equip(player, set)
	local stored = Setting.setOf(player) :: { [string]: string }
	for _, slot in Kit.Food.Setting.Slots do
		check(stored[slot] == items[slot], `Setting reads {slot} as {tostring(stored[slot])}`)
	end
	Setting.equip(player, ProfileParts.flairSet(Kit, {}))
	check(next(Setting.setOf(player) :: { [string]: string }) == nil, "an empty view sends a non-empty set")
	Setting.equip(player, nil)
end)

test("every 6b module the profile server hooks and that loads offline has the functions it asks for", function()
	local offline = { Setting = Setting, TableDetail = TableDetail }
	local checked = {}
	for chunk in string.gmatch(profileSrc, "\nwatch%(H%.(.-)\nend%)") do
		local hook = string.match(chunk, "^(%w+)")
		local needs = string.match(chunk, "module%(%w+, {(.-)}%)")
		if hook and needs and offline[hook] then
			check(K.Hooks[hook], `Kit.Profile.Hooks has no {hook}`)
			for fn in string.gmatch(needs, '"(%w+)"') do
				check(type(offline[hook][fn]) == "function", `{hook} lacks {fn}`)
			end
			checked[hook] = true
		end
	end
	for hook in offline do
		check(checked[hook], `Profile.server.luau hooks no {hook} through module()`)
	end
end)

test("the flair builders on the real TableDetail wear their slot's items and nothing else", function()
	for slot, build in ProfileParts.flairs(Kit, Catalogue) do
		TableDetail.flair(slot, build)
	end
	for catSlot, name in K.Flair do
		check(TableDetail.flairFor(name), `no builder for {name}`)
		check(TableDetail.wear(name, nil, {}) == nil, `{name}: built without an id`)
		check(TableDetail.wear(name, "pin_brass_moon", {}) == nil, `{name}: built a wearable`)
		for _, item in Catalogue.List do
			local model = TableDetail.wear(name, item.id, {})
			if item.slot == catSlot then
				check(model and model:IsA("Model"), `{name}: {item.id} built nothing`)
				for _, p in model:GetDescendants() do
					check(p.Anchored and not p.CanCollide and not p.CanTouch, `{item.id} {p.Name}: not decor`)
				end
			else
				check(model == nil, `{name}: built {item.id} of {item.slot}`)
			end
		end
	end
	check(#warnings == 0, "TableDetail warned: " .. table.concat(warnings, "; "))
end)

test(
	"moving looks: every fx names a Catalogue.Fx effect the real Kit tunes, a Drift one a finish, a worn one is tagged",
	function()
		local E = K.Effects
		local fxIds = 0
		for name in Catalogue.Fx do
			check(E[name] ~= nil, `Kit.Profile.Effects has no entry for {name}`)
		end
		for _, item in Catalogue.List do
			local spec = ProfileParts.spec(Catalogue, item.id)
			for _, r in if spec then ProfileParts.pieces(spec, 1) else {} do
				if r.fx ~= nil then
					check(Catalogue.Fx[r.fx] == r.fx, `{item.id} {r.name}: unknown effect {r.fx}`)
					check((r.fx == Catalogue.Fx.Drift) == (r.fxTo ~= nil), `{item.id} {r.name}: fxTo wrong for {r.fx}`)
					if r.fxTo ~= nil then
						check(K.Finish[r.fxTo] ~= nil, `{item.id} {r.name}: no finish {r.fxTo}`)
					end
				end
			end
			local model = ProfileParts.wear(rig(), item.id, Kit, Catalogue)
			for _, p in if model then model:GetChildren() else {} do
				local fx = p:GetAttribute(E.Attr)
				check((fx ~= nil) == p:HasTag(E.Tag), `{item.id} {p.Name}: attribute and tag disagree`)
				if fx ~= nil then
					fxIds += 1
				end
			end
		end
		check(fxIds > 0, "no worn piece carries an effect")
		for id, effect in
			{
				hand_unbroken_lightstick = Catalogue.Fx.Pulse,
				holo_lightstick = Catalogue.Fx.Shimmer,
				aurora_scarf = Catalogue.Fx.Drift,
				moon_halo = Catalogue.Fx.Breathe,
			}
		do
			local found = false
			for _, p in ProfileParts.wear(rig(), id, Kit, Catalogue):GetChildren() do
				found = found or p:GetAttribute(E.Attr) == effect
			end
			check(found, `{id} carries no {effect} part`)
		end
	end
)

-- ---------------------------------------------------------------- meshes
-- a ready template of fake MeshParts: ProfileParts clones each, sizes and places it; a source that is not ready or
-- cannot place leaves the parts version. These catch: a mesh item built at the wrong size or place (the unit not
-- applied), the Liquid not matching the parts version's (the house's fill would then misplace it), a glow mesh losing
-- its fx or tag, a not-ready source changing the parts build, and a failed placing not warning once. And Roblox's import
-- turn (ProfileMeshRules' `turn`, a half turn about the mesh's own y): a worn, flair or held mesh part not carrying it
-- (it shows turned), carrying it on the item's side of the centre, the lean or the rig anchor (it lands mirrored to the
-- far side), or a flair Liquid's RelCF carrying it (setFill would step the level the wrong way).
local E = K.Effects
local function near(a, b)
	return math.abs(a - b) < 1e-6
end
local function fakeSource(meshes, ready)
	local parts = {}
	for i, m in meshes do
		local template = newInstance("MeshPart")
		template.Name = m.name
		template.Clone = function()
			local c = newInstance("MeshPart")
			c.Name = m.name
			return c
		end
		parts[i] = template
	end
	local src = { faults = {} }
	src.get = function()
		return if ready then { meshes = meshes, parts = parts } else nil
	end
	src.fault = function(id, reason)
		table.insert(src.faults, id .. ": " .. reason)
	end
	return src
end

-- a frame's axes are its own with x and z reversed and y kept (the import turn in the frame's own axes), at the same
-- position
local function turnedFrom(c, from)
	return (c.p - from.p).Magnitude < EPS
		and (c.x + from.x).Magnitude < EPS
		and (c.y - from.y).Magnitude < EPS
		and (c.z + from.z).Magnitude < EPS
end

local function meshOf(name, size, centre, extra)
	local m = { name = name, maps = {}, want = {}, size = size, centre = centre }
	for k, v in extra or {} do
		m[k] = v
	end
	return m
end

test("a ready mesh template builds a worn item at its meshes' size and place, glow meshes carrying the fx", function()
	local meshes = {
		meshOf("ScarfTeal", { x = 0.5, y = 0.25, z = 0.75 }, { x = 0.1, y = -0.2, z = 0.3 }, { glow = "SilkTeal" }),
		meshOf("ScarfViolet", { x = 0.5, y = 0.25, z = 0.75 }, { x = 0, y = 0, z = 0 }, { glow = "VisorEdge" }),
	}
	local character = rig()
	local model = ProfileParts.wear(character, "aurora_scarf", Kit, Catalogue, fakeSource(meshes, true))
	local spec = ProfileParts.spec(Catalogue, "aurora_scarf")
	local u = character:FindFirstChild(spec.on).Size[spec.unit]
	local kids = model:GetChildren()
	check(#kids == 2 and kids[1].ClassName == "MeshPart", "built from the meshes only")
	check(near(kids[1].Size.X, 0.5 * u) and near(kids[1].Size.Z, 0.75 * u), "size is the mesh's times the unit")
	local weld = kids[1]:FindFirstChild("Weld")
	local origin = spec.anchor
	local on = character:FindFirstChild(spec.on)
	local s = on.Size
	local at = CFrame.new(origin[1] * s.X + 0.1 * u, origin[2] * s.Y - 0.2 * u, origin[3] * s.Z + 0.3 * u)
	check(weld ~= nil and turnedFrom(weld.C0, at), "welded at its centre times the unit from the anchor, turned")
	check(turnedFrom(kids[1].CFrame, on.CFrame * at), "standing where its weld holds it, turned")
	check(
		kids[1]:GetAttribute(E.Attr) == Catalogue.Fx.Drift
			and kids[1]:GetAttribute(E.ToAttr) == "SilkRoyal"
			and kids[1]:HasTag(E.Tag),
		"the glow mesh carries its piece's drift and the tag"
	)
	check(kids[2]:GetAttribute(E.Attr) == nil and not kids[2]:HasTag(E.Tag), "a glow with no fx piece carries none")
end)

test("a mesh cup's Liquid is the parts version's: size, cframe, fill attributes, laid empty", function()
	local meshes = {
		meshOf("MoonCup", { x = 1, y = 1, z = 1 }, { x = 0, y = 0.5, z = 0 }),
		meshOf("MoonCupFill", { x = 0.5, y = 0.8, z = 0.8 }, nil, { liquid = true, finish = "Liquid" }),
	}
	local partsModel = ProfileParts.flair("gold_moon_cup", Kit, Catalogue)
	local want = partsModel:FindFirstChild(K.Parts.Liquid)
	local model = ProfileParts.flair("gold_moon_cup", Kit, Catalogue, fakeSource(meshes, true))
	local liquid = model:FindFirstChild(K.Parts.Liquid)
	check(liquid ~= nil and liquid.ClassName == "MeshPart", "a MeshPart named Liquid")
	check(near(liquid.Size.X, want.Size.X) and near(liquid.Size.Y, want.Size.Y), "the parts liquid's size")
	local rel, wantRel = liquid:GetAttribute("RelCF"), want:GetAttribute("RelCF")
	check(liquid:GetAttribute("FullH") == want:GetAttribute("FullH") and rel ~= nil, "the fill attributes")
	check(
		(rel.p - wantRel.p).Magnitude < EPS
			and (rel.x - wantRel.x).Magnitude < EPS
			and (rel.y - wantRel.y).Magnitude < EPS
			and (rel.z - wantRel.z).Magnitude < EPS,
		"RelCF is the parts liquid's pose, without the turn"
	)
	check(turnedFrom(liquid.CFrame, rel), "the Liquid part is its RelCF pose turned")
	local cup = model:FindFirstChild("MoonCup")
	check(cup ~= nil and turnedFrom(cup.CFrame, CFrame.new(0, 0.5 * K.FlairBase.Cup.size.Y, 0)), "the cup turned")
	check(liquid.Transparency == 1, "laid empty")
	check(#model:GetChildren() == 2 and model.WorldPivot.p.Magnitude < EPS, "the cup and its liquid, pivot at the foot")
end)

test("a source not ready builds the parts version; a placing that fails warns and builds it too", function()
	local meshes = { meshOf("X", { x = 1, y = 1, z = 1 }, { x = 0, y = 0, z = 0 }) }
	local plain = ProfileParts.wear(rig(), "aurora_scarf", Kit, Catalogue)
	local waiting = ProfileParts.wear(rig(), "aurora_scarf", Kit, Catalogue, fakeSource(meshes, false))
	check(
		#waiting:GetChildren() == #plain:GetChildren() and waiting:GetChildren()[1].ClassName == "Part",
		"parts, same count"
	)
	local liquidOnly = { meshOf("L", { x = 1, y = 1, z = 1 }, nil, { liquid = true }) }
	local src = fakeSource(liquidOnly, true)
	local failed = ProfileParts.wear(rig(), "aurora_scarf", Kit, Catalogue, src)
	check(#failed:GetChildren() == #plain:GetChildren() and #src.faults == 1, "parts, one fault reported")
end)

test("a CHOPSTICKS mesh (TableDetail.wear) is turned in its own frame inside the house piece's lean", function()
	local base = K.FlairBase.Chopsticks
	check(base.lean ~= nil and base.lean ~= 0, "the chopsticks lean (the test needs one)")
	local centre = { x = 0.1, y = 0.02, z = 0.05 }
	local meshes = { meshOf("LacquerChopsticks", { x = 1, y = 0.04, z = 0.13 }, centre) }
	for slot, build in ProfileParts.flairs(Kit, Catalogue, fakeSource(meshes, true)) do
		TableDetail.flair(slot, build)
	end
	local model = TableDetail.wear(K.Flair.CHOPSTICKS, "chopsticks_lacquer", nil)
	for slot, build in ProfileParts.flairs(Kit, Catalogue) do
		TableDetail.flair(slot, build)
	end
	local kids = if model ~= nil then model:GetChildren() else {}
	check(#kids == 1 and kids[1].ClassName == "MeshPart", "built from the mesh")
	local u = base.size.X
	local half = u / 2
	local lean = CFrame.new(-half, 0, 0) * CFrame.Angles(0, 0, base.lean) * CFrame.new(half, 0, 0)
	check(turnedFrom(kids[1].CFrame, lean * CFrame.new(centre.x * u, centre.y * u, centre.z * u)), "leaning, turned")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("parts tests failed: " .. table.concat(failed, "; "))
end
