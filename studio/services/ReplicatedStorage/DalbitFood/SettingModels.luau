-- The live table setting's own pieces (phase 6b1, decision 43; brief 22 A5): the ones FoodModels has no constructor
-- for. Each builds into a Model it adds to `parent`, standing on z at plate (x, y) turned by plate yaw (degrees, as
-- Kit.boxAt takes it; the piece's length along it) on the Building (TableItems.pivot: through Kit.Building, so a piece
-- built from TableItems.planOf(pivot) stands on that pivot), and returns { model, z } (z its top). The Model's pivot is
-- its foot at (x, y, z) turned by yaw, so PivotTo moves it as a unit (a flair piece takes its CFrame). Every part is decor
-- (no collision, touch or shadow) and anchored. Sizes and finishes: Kit.Food.Setting.Pieces and .Finish. Shared by the
-- server (Setting's layout reads half) and the clients (SettingRecipes builds from it); Kit from
-- ReplicatedStorage.DalbitShared.
--
--   SettingModels.utensils(parent, x, y, z, yaw)   chopsticks and a spoon side by side on a rest, their tips toward
--                                                  yaw, the spoon on the left of them seen from the handles; returns
--                                                  also .chopsticks and .spoon (Models in it, each its own pivot)
--   SettingModels.dish(parent, x, y, z, yaw)       the two-well dipping dish, its wells along yaw: sesame oil and
--                                                  salt, then ssamjang
--   SettingModels.tools(parent, x, y, z, yaw)      the tongs and scissors on their walnut rest, along yaw; .tongs
--                                                  (a Model)
--   SettingModels.basket(parent, x, y, z, yaw, seed)  the lettuce basket
--   SettingModels.half(kind)                       a piece's half length and half width on the table (for layout)
--   SettingModels.chopsticks(parent, f) -> Model   the table's chopsticks pair alone, in frame f (X from the handles'
--                                                  end at 0 to the tips, the pair centred across): the seated
--                                                  CHOPSTICKS' stand-in (HeldTools, brief 74 item 38)
--   SettingModels.scissors(parent, f) -> Model     the table's scissors alone, their pivot at f (blades along +X): the
--                                                  seated SCISSORS' stand-in
--   SettingModels.NAME                             the sub-models' names: Chopsticks, Spoon, Tongs, Scissors
-- ModuleScript at ReplicatedStorage.DalbitFood.SettingModels. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/SettingModels.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local TableItems = require("./TableItems")

local SettingModels = {}

local S = Kit.Food.Setting
local V, F = S.Pieces, S.Finish
local PROP = { decor = true, CastShadow = false }

-- the sub-models' names (a held model and a flair piece find them by these)
SettingModels.NAME = table.freeze({
	Chopsticks = "Chopsticks",
	Spoon = "Spoon",
	Tongs = "Tongs",
	Scissors = "Scissors",
})
local NAME = SettingModels.NAME

-- A finish from a Palette entry or a composition of two ({ Base, Toward, Mix, Material, Transparency, Reflectance },
-- as Kit.Food.Models' finishes are written).
local resolved = {}
local function fin(name: string)
	local f = resolved[name]
	if f then
		return f
	end
	local e = F[name]
	if e[1] then
		f = e
	else
		local base = e.Base
		f = {
			e.Material or base[1],
			if e.Toward then base[2]:Lerp(e.Toward[2], e.Mix) else base[2],
			Transparency = e.Transparency or base.Transparency,
			Reflectance = e.Reflectance or base.Reflectance,
		}
	end
	resolved[name] = f
	return f
end

local function newModel(parent: Instance, name: string, x: number, y: number, z: number, yaw: number): Model
	local m = Instance.new("Model")
	m.Name = name
	m.WorldPivot = TableItems.pivot(x, y, z, yaw)
	m.Parent = parent
	return m
end

-- A box in a frame (a CFrame: X along the piece, Y up, Z to the right of X): centre (lx, ly, lz), size sx along, sy
-- up, sz across, turned by byaw degrees about the frame's up.
local function box(m: Instance, name: string, frame: CFrame, lx, ly, lz, sx, sy, sz, finish, byaw: number?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(sx, sy, sz)
	p.CFrame = frame * CFrame.new(lx, ly, lz) * CFrame.Angles(0, math.rad(byaw or 0), 0)
	Kit.finish(p, finish, PROP)
	p.Parent = m
	return p
end

-- A flat disc in a frame: radius r, h thick, its bottom at ly.
local function disc(m: Instance, name: string, frame: CFrame, lx, ly, lz, r, h, finish): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(h, 2 * r, 2 * r)
	p.CFrame = frame * CFrame.new(lx, ly + h / 2, lz) * CFrame.Angles(0, 0, math.pi / 2)
	Kit.finish(p, finish, PROP)
	p.Parent = m
	return p
end

local function ball(m: Instance, name: string, frame: CFrame, lx, ly, lz, r, finish): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(2 * r, 2 * r, 2 * r)
	p.CFrame = frame * CFrame.new(lx, ly, lz)
	Kit.finish(p, finish, PROP)
	p.Parent = m
	return p
end

-- A ring of n chord blocks in a frame, outer radius r, `thick` thick, h high from ly, about (lx, lz).
local function ring(m: Instance, name: string, frame: CFrame, lx, ly, lz, r, h, thick, n, finish)
	local rc = r - thick / 2
	local len = 2 * rc * math.tan(math.pi / n) + thick / 2
	for k = 0, n - 1 do
		local a = 2 * math.pi * k / n
		box(m, name, frame, lx + rc * math.cos(a), ly + h / 2, lz - rc * math.sin(a), thick, h, len, finish, math.deg(a))
	end
end

-- The frame of a piece at plate (x, y, z) turned by yaw, on the Building (TableItems.pivot): X along yaw, Y up, Z to
-- the right of X.
local function frameOf(x, y, z, yaw): CFrame
	return TableItems.pivot(x, y, z, yaw)
end

-- ---------------------------------------------------------------- the utensils
-- One flat stick in frame f (X along it from its top end at 0 to its tip at L): a grip, a tapered tip, a band.
local function stick(m: Instance, f: CFrame, lz: number)
	local c = V.Chopsticks
	local grip = c.L * c.GripShare
	box(m, "ChopstickGrip", f, grip / 2, c.T / 2, lz, grip, c.T, c.GripW, fin("Stainless"))
	-- the tip tapers in two steps to TipW
	local rest = c.L - grip
	local w1 = (c.GripW + c.TipW) / 2
	box(m, "ChopstickShank", f, grip + rest / 4, c.T / 2, lz, rest / 2, c.T, w1, fin("Stainless"))
	box(m, "ChopstickTip", f, grip + rest * 3 / 4, c.T / 2, lz, rest / 2, c.T, c.TipW, fin("Stainless"))
	box(m, "ChopstickBand", f, c.BandAt + c.BandL / 2, c.T / 2, lz, c.BandL, c.T + Kit.Detail.COPLANAR_SET,
		c.GripW + Kit.Detail.COPLANAR_SET, fin("Band"))
end

-- The spoon in frame f (X from its handle's end at 0 to the bowl's tip at L).
local function spoon(m: Instance, f: CFrame, lz: number)
	local s = V.Spoon
	local bowlL = 2 * s.BowlR + s.BowlStep
	local handle = s.L - bowlL
	local neck = handle * s.NeckShare
	box(m, "SpoonHandle", f, (handle - neck) / 2, s.T / 2, lz, handle - neck, s.T, s.EndW, fin("Stainless"))
	box(m, "SpoonNeck", f, handle - neck / 2, s.T / 2, lz, neck, s.T, s.NeckW, fin("Stainless"))
	-- the oval bowl: two discs, the broader at the tip
	-- (the narrower one a COPLANAR_SET thinner inside the broader's faces, where they overlap)
	local set = Kit.Detail.COPLANAR_SET
	disc(m, "SpoonBowl", f, s.L - s.BowlR, 0, lz, s.BowlR, s.BowlT, fin("Stainless"))
	disc(m, "SpoonBowl", f, handle + s.BowlR * s.NeckBowl, set / 2, lz, s.BowlR * s.NeckBowl, s.BowlT - set,
		fin("Stainless"))
end

-- the utensils' width across: the spoon's bowl, a gap, the chopsticks' pair
local function utensilWidth(): number
	local c, s = V.Chopsticks, V.Spoon
	return 2 * s.BowlR + S.Gap + 2 * c.GripW + c.Gap
end

-- a dipping dish's well centre from the dish's: the wells overlap by R - Bridge, so the dish reads as one piece
local function wellOff(): number
	local d = V.Dish
	return (d.R + d.Bridge) / 2
end

function SettingModels.half(kind: string): (number, number)
	if kind == "Utensils" then
		local c, s = V.Chopsticks, V.Spoon
		return math.max(c.L, s.L) / 2, utensilWidth() / 2 + V.Rest.EndL
	elseif kind == "Dish" then
		local d = V.Dish
		return wellOff() + d.R, d.R
	elseif kind == "Tools" then
		local t = V.ToolRest
		return t.L / 2, t.W / 2
	elseif kind == "Basket" then
		local b = V.Basket
		return b.R, b.R
	end
	error("SettingModels.half: no piece " .. tostring(kind))
end

-- Chopsticks and a spoon side by side, their handles' ends on the table at plan (x, y) turned so their tips point
-- along yaw, their eating ends raised on the rest; the spoon on the left (seen from the handles), the chopsticks on
-- the right.
function SettingModels.utensils(parent: Instance, x, y, z, yaw)
	local c, s, r = V.Chopsticks, V.Spoon, V.Rest
	local m = newModel(parent, "Utensils", x, y, z, yaw)
	local base = frameOf(x, y, z, yaw)
	local L = math.max(c.L, s.L)
	local halfL = L / 2
	-- across: the spoon's centre line and the chopsticks' (the pair's middle), the group centred on the pivot
	local width = utensilWidth()
	local zs = -width / 2 + s.BowlR
	local zc = width / 2 - c.GripW - c.Gap / 2
	-- the rest: across both, Under of their length back from the tips
	local restAt = halfL - r.Under * L
	box(m, "Rest", base, restAt, r.H / 2, 0, r.W, r.H, width + 2 * r.EndL, fin("Ceramic"))
	for _, e in { -1, 1 } do
		box(m, "RestEnd", base, restAt, r.H + r.EndH / 2, e * (width / 2 + r.EndL / 2), r.W, r.EndH, r.EndL,
			fin("Ceramic"))
	end
	-- the utensils tilt from their handles' ends on the table up over the rest's top
	local run = restAt + halfL
	local tilt = math.atan2(r.H, run)
	local f = base * CFrame.new(-halfL, 0, 0) * CFrame.Angles(0, 0, tilt)
	local sticks = Instance.new("Model")
	sticks.Name = NAME.Chopsticks
	sticks.Parent = m
	for _, e in { -1, 1 } do
		stick(sticks, f, zc + e * (c.GripW + c.Gap) / 2)
	end
	sticks.WorldPivot = base * CFrame.new(0, 0, zc)
	local sp = Instance.new("Model")
	sp.Name = NAME.Spoon
	sp.Parent = m
	spoon(sp, f, zs)
	sp.WorldPivot = base * CFrame.new(0, 0, zs)
	return { model = m, z = z + r.H + r.EndH, chopsticks = sticks, spoon = sp }
end

-- ---------------------------------------------------------------- the dipping dish
function SettingModels.dish(parent: Instance, x, y, z, yaw, seed: number?)
	local d = V.Dish
	local m = newModel(parent, "DippingDish", x, y, z, yaw)
	local f = frameOf(x, y, z, yaw)
	local rng = Random.new(seed or 1)
	local off = wellOff()
	for _, e in { -1, 1 } do
		disc(m, "DishWell", f, e * off, 0, 0, d.R, d.H, fin("Ceramic"))
	end
	box(m, "DishBridge", f, 0, d.H / 2, 0, 2 * off, d.H, d.Bridge, fin("Ceramic"))
	-- the oil well (behind, -X) and its salt; the ssamjang well (+X) and its mound and seeds
	local top = d.H + Kit.Detail.COPLANAR_SET
	disc(m, "SesameOil", f, -off, top - d.OilT, 0, d.OilR, d.OilT, fin("Oil"))
	for _ = 1, d.Salt do
		local a, rr = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(0, d.OilR * 0.6)
		ball(m, "Salt", f, -off + rr * math.cos(a), top, rr * math.sin(a), d.SaltR, fin("Salt"))
	end
	local zm = top - d.OilT
	for i, r in d.MoundR do
		disc(m, "Ssamjang", f, off, zm + (i - 1) * d.MoundT, 0, r, d.MoundT, fin("Ssamjang"))
	end
	local zTop = zm + #d.MoundR * d.MoundT
	for _ = 1, d.Seeds do
		local a, rr = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(0, d.MoundR[#d.MoundR] * 0.6)
		box(m, "Sesame", f, off + rr * math.cos(a), zTop + d.SeedW / 4, rr * math.sin(a), d.SeedL, d.SeedW / 2,
			d.SeedW, fin("Seed"), rng:NextNumber(0, 180))
	end
	return { model = m, z = z + zTop }
end

-- ---------------------------------------------------------------- the tongs and scissors on their rest
local function tongs(m: Instance, f: CFrame)
	local t = V.Tongs
	local head = t.L * t.HeadShare
	local shaft = t.L - head
	for k, e in { -1, 1 } do
		-- each arm from the hinge (X = 0) out at Spread degrees, the second stacked on the first where they meet; a
		-- broader head at the end with a raised grip ridge across it
		local arm = f * CFrame.new(0, (k - 1) * t.T, 0) * CFrame.Angles(0, math.rad(e * t.Spread / 2), 0)
		box(m, "TongArm", arm, shaft / 2, t.T / 2, 0, shaft, t.T, t.ShaftW, fin("Stainless"))
		box(m, "TongHead", arm, shaft + head / 2, t.T / 2, 0, head, t.T, t.HeadW, fin("Stainless"))
		for r = 1, t.Ridges do
			box(m, "TongRidge", arm, shaft + head * r / (t.Ridges + 1), t.T + t.RidgeH / 2, 0, t.RidgeW, t.RidgeH,
				t.HeadW, fin("Stainless"))
		end
	end
	local hinge = Instance.new("Part")
	hinge.Name = "TongHinge"
	hinge.Shape = Enum.PartType.Cylinder
	hinge.Size = Vector3.new(2 * t.ShaftW, 2 * t.HingeR, 2 * t.HingeR)
	hinge.CFrame = f * CFrame.new(0, t.HingeR, 0) * CFrame.Angles(0, math.pi / 2, 0)
	Kit.finish(hinge, fin("Stainless"), PROP)
	hinge.Parent = m
end

local function scissors(m: Instance, f: CFrame)
	local s = V.Scissors
	local blade = s.L * s.BladeShare
	local handle = s.L - blade
	for k, e in { -1, 1 } do
		-- one half: a blade forward of the pivot, a handle with its loop behind; the halves stacked, crossed by Open
		local half = f * CFrame.new(0, (k - 1) * s.T, 0) * CFrame.Angles(0, math.rad(e * s.Open / 2), 0)
		box(m, "ScissorBlade", half, blade / 4, s.T / 2, 0, blade / 2, s.T, s.BladeW, fin("Stainless"))
		box(m, "ScissorTip", half, blade * 3 / 4, s.T / 2, 0, blade / 2, s.T, s.TipW, fin("Stainless"))
		box(m, "ScissorShank", half, -(handle - 2 * s.LoopR) / 2, s.T / 2, 0, handle - 2 * s.LoopR, s.T, s.BladeW,
			fin("Stainless"))
		ring(m, "ScissorLoop", half, -handle + s.LoopR, 0, e * s.LoopR / 2, s.LoopR, s.T, s.LoopT, s.LoopN,
			fin("Handle"))
	end
	disc(m, "ScissorPivot", f, 0, 2 * s.T, 0, s.PivotR, s.T / 2, fin("Stainless"))
end

function SettingModels.tools(parent: Instance, x, y, z, yaw)
	local r = V.ToolRest
	local m = newModel(parent, "ToolRest", x, y, z, yaw)
	local f = frameOf(x, y, z, yaw)
	box(m, "Tray", f, 0, r.T / 2, 0, r.L, r.T, r.W, fin("Tray"))
	for _, e in { -1, 1 } do
		box(m, "TrayLip", f, 0, r.T + r.Lip / 2, e * (r.W / 2 - r.LipW / 2), r.L, r.Lip, r.LipW, fin("Stainless"))
		box(m, "TrayLip", f, e * (r.L / 2 - r.LipW / 2), r.T + r.Lip / 2, 0, r.LipW, r.Lip, r.W - 2 * r.LipW,
			fin("Stainless"))
	end
	-- the tongs on the tray's one half across, the scissors on the other, both pointing along +X
	local inner = r.W / 2 - r.LipW
	local t = Instance.new("Model")
	t.Name = NAME.Tongs
	t.Parent = m
	local tf = f * CFrame.new(-V.Tongs.L / 2, r.T, -inner / 2)
	tongs(t, tf)
	t.WorldPivot = f * CFrame.new(0, r.T, -inner / 2)
	local sc = Instance.new("Model")
	sc.Name = NAME.Scissors
	sc.Parent = m
	-- the pivot set back so the whole pair is centred on the tray
	scissors(sc, f * CFrame.new(-V.Scissors.L * (V.Scissors.BladeShare - 0.5), r.T, inner / 2))
	return { model = m, z = z + r.T + r.Lip, tongs = t }
end

-- ---------------------------------------------------------------- the seated tools' stand-ins (brief 74 item 38)
function SettingModels.chopsticks(parent: Instance, f: CFrame): Model
	local c = V.Chopsticks
	local m = Instance.new("Model")
	m.Name = NAME.Chopsticks
	for _, e in { -1, 1 } do
		stick(m, f, e * (c.GripW + c.Gap) / 2)
	end
	m.WorldPivot = f
	m.Parent = parent
	return m
end

function SettingModels.scissors(parent: Instance, f: CFrame): Model
	local m = Instance.new("Model")
	m.Name = NAME.Scissors
	scissors(m, f)
	m.WorldPivot = f
	m.Parent = parent
	return m
end

-- ---------------------------------------------------------------- the lettuce basket
function SettingModels.basket(parent: Instance, x, y, z, yaw, seed: number?)
	local b = V.Basket
	local m = newModel(parent, "LettuceBasket", x, y, z, yaw)
	local f = frameOf(x, y, z, yaw)
	local rng = Random.new(seed or 1)
	disc(m, "BasketBase", f, 0, 0, 0, b.R - b.SlatT, b.BaseT, fin("Rattan"))
	ring(m, "BasketSlat", f, 0, 0, 0, b.R, b.H - b.RimH, b.SlatT, b.SlatN, fin("Rattan"))
	ring(m, "BasketRim", f, 0, b.H - b.RimH, 0, b.R + (b.RimT - b.SlatT) / 2, b.RimH, b.RimT, b.SlatN, fin("Rattan"))
	-- leaves standing round the inside, leaning out over the rim, lettuce and perilla in turn
	local n = b.Lettuce + b.Perilla
	for k = 1, n do
		local a = 2 * math.pi * (k - 1) / n + rng:NextNumber(-0.2, 0.2)
		local kind = if k % math.ceil(n / b.Perilla) == 0 then "Perilla" else "Lettuce"
		local w = if kind == "Perilla" then b.LeafW * 0.75 else b.LeafW
		local rr = b.R * 0.35
		local leaf = f * CFrame.new(rr * math.cos(a), b.BaseT + b.LeafL / 2 * math.cos(math.rad(b.LeafTilt)),
			-rr * math.sin(a)) * CFrame.Angles(0, a, 0) * CFrame.Angles(0, 0, -math.rad(b.LeafTilt + rng:NextNumber(-6, 6)))
		local p = Instance.new("Part")
		p.Name = kind
		p.Size = Vector3.new(b.LeafT, b.LeafL, w)
		p.CFrame = leaf
		Kit.finish(p, fin(kind), PROP)
		p.Parent = m
	end
	-- garlic slices and green chillies on the basket's floor among the leaves' feet
	local zTop = b.BaseT
	for _ = 1, b.Garlic do
		local a, rr = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(0, b.R * 0.3)
		disc(m, "Garlic", f, rr * math.cos(a), zTop, -rr * math.sin(a), b.GarlicR, b.GarlicT, fin("Garlic"))
	end
	for _ = 1, b.Chilli do
		local a, rr = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(0, b.R * 0.3)
		local p = Instance.new("Part")
		p.Name = "Chilli"
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(b.ChilliL, 2 * b.ChilliR, 2 * b.ChilliR)
		p.CFrame = f * CFrame.new(rr * math.cos(a), zTop + b.GarlicT + b.ChilliR, -rr * math.sin(a))
			* CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
		Kit.finish(p, fin("Chilli"), PROP)
		p.Parent = m
	end
	return { model = m, z = z + b.H }
end

return SettingModels
