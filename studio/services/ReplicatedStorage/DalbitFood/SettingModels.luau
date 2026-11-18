-- The live table setting's own pieces (phase 6b1, decision 43; brief 22 A5): the ones FoodModels has no constructor
-- for. Each builds into a Model it adds to `parent`, standing on z at plate (x, y) turned by plate yaw (degrees, as
-- Kit.boxAt takes it; the piece's length along it) on the Building (TableItems.pivot: through Kit.Building, so a piece
-- built from TableItems.planOf(pivot) stands on that pivot), and returns { model, z } (z its top). The Model's pivot is
-- its foot at (x, y, z) turned by yaw, so PivotTo moves it as a unit (a flair piece takes its CFrame). Every part is decor
-- (no collision, touch or shadow) and anchored. Sizes and finishes: Kit.Food.Setting.Pieces and .Finish. Shared by the
-- server (Setting's layout reads half) and the clients (SettingRecipes builds from it); Kit from
-- ReplicatedStorage.DalbitShared.
--
--   SettingModels.utensils(parent, x, y, z, yaw)   the chopsticks on a rest, their tips toward yaw (brief 74 item 35:
--                                                  chopsticks do it all, no spoon); returns also .chopsticks (a Model
--                                                  in it, its own pivot)
--   SettingModels.dish(parent, x, y, z, yaw)       the two-well dipping dish, its wells along yaw: sesame oil and
--                                                  salt, then ssamjang
--   SettingModels.tools(parent, x, y, z, yaw)      the scissors on their walnut rest, along yaw (decor: no tongs,
--                                                  brief 74 item 35)
--   SettingModels.basket(parent, x, y, z, yaw, seed)  the lettuce basket
--   SettingModels.half(kind)                       a piece's half length and half width on the table (for layout)
--   SettingModels.chopsticks(parent, f) -> Model   the table's chopsticks pair alone, in frame f (X from the handles'
--                                                  end at 0 to the tips, the pair centred across): the seated
--                                                  CHOPSTICKS' stand-in (HeldTools, brief 74 item 38)
--   SettingModels.scissors(parent, f) -> Model     the table's scissors alone, their pivot at f (blades along +X): the
--                                                  seated SCISSORS' stand-in
--   SettingModels.NAME                             the sub-models' names: Chopsticks, Scissors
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

-- the utensils' width across: the chopsticks' pair
local function utensilWidth(): number
	local c = V.Chopsticks
	return 2 * c.GripW + c.Gap
end

-- a dipping dish's well centre from the dish's: the wells overlap by R - Bridge, so the dish reads as one piece
local function wellOff(): number
	local d = V.Dish
	return (d.R + d.Bridge) / 2
end

function SettingModels.half(kind: string): (number, number)
	if kind == "Utensils" then
		return V.Chopsticks.L / 2, utensilWidth() / 2 + V.Rest.EndL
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

-- The chopsticks, their handles' ends on the table at plan (x, y) turned so their tips point along yaw, their eating
-- ends raised on the rest.
function SettingModels.utensils(parent: Instance, x, y, z, yaw)
	local c, r = V.Chopsticks, V.Rest
	local m = newModel(parent, "Utensils", x, y, z, yaw)
	local base = frameOf(x, y, z, yaw)
	local L = c.L
	local halfL = L / 2
	-- across: the pair's middle on the pivot
	local width = utensilWidth()
	local zc = 0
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
	return { model = m, z = z + r.H + r.EndH, chopsticks = sticks }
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

-- ---------------------------------------------------------------- the scissors on their rest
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
	-- the scissors on the tray's middle, pointing along +X, the pivot set back so the whole pair is centred on it
	local sc = Instance.new("Model")
	sc.Name = NAME.Scissors
	sc.Parent = m
	scissors(sc, f * CFrame.new(-V.Scissors.L * (V.Scissors.BladeShare - 0.5), r.T, 0))
	return { model = m, z = z + r.T + r.Lip }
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
