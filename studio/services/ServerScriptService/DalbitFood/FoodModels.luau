-- The food loop's models (decision 23; brief 22 A2): detailed food and tableware built from Parts and built-in
-- materials, each a constructor that builds into a Model it adds to `parent`, standing on z at plan (x, y) turned by
-- plan yaw (degrees, as Kit.boxAt takes it), and returns a table: .model, .z (the top), and the parts a client
-- animates or recolours. Every part is decor (no collision, touch or shadow) and anchored. Sizes and finishes are
-- Kit.Food.Models.
--
--   FoodModels.meat(parent, x, y, z, yaw, cutKind, opts)    cutKind "thin" or "thick"; .top / .bottom = { tone, fat }
--   FoodModels.tone(cutKind, stage, fraction, class)        the side's Color3; stage "raw".."burnt"
--   FoodModels.fatTone(cutKind, stage, fraction, class)     the same side's fat
--   FoodModels.recolour(meat, side, stage, fraction)        recolours one side's parts
--   FoodModels.meatPlate(parent, x, y, z, yaw, cutKind, n, opts)   a grey stone plate with n raw pieces
--   FoodModels.stewPot(parent, x, y, z, yaw, opts)          .bubbles (tagged, for the client), .steam
--   FoodModels.sojuBottle(parent, x, y, z, yaw, opts)       sweating: .beads
--   FoodModels.sojuGlass / beerGlass(parent, x, y, z, yaw, opts)   FoodModels.setFill(model, fraction)
--   FoodModels.plate / banchan(parent, x, y, z, yaw, food, opts)   FoodModels.setLevel(model, stage)
--   FoodModels.tray(parent, x, y, z, yaw)                   the walnut tray with its brass edge
--   FoodModels.tablet(parent, x, y, z, yaw)                 the table tablet; .screen for a SurfaceGui
--
-- The prototype in TestPlace2 has no Kit.Food and none of the new Palette entries: FoodModels.use(values, palette)
-- swaps in a copy of Kit.Food.Models and a palette that has them.
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")

local Kit = require(ServerStorage.DalbitBuild.Kit)
local Props = require(ServerStorage.DalbitBuild.Build.Props)

local FoodModels = {}

local V = Kit.Food and Kit.Food.Models
local P = Kit.Palette
local D = Kit.Detail

-- Swap the values and the palette (the prototype, where the place's Kit predates Kit.Food).
function FoodModels.use(values, palette)
	V, P = values, palette
end

local PROP = { decor = true, CastShadow = false }

-- opts merged over the decor options
local function props(o)
	if not o then
		return PROP
	end
	local t = table.clone(PROP)
	for k, v in o do
		t[k] = v
	end
	return t
end

local function newModel(parent, name, x, y, z, yaw)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	m:SetAttribute("PivotYaw", yaw)
	m:SetAttribute("PivotPlan", Vector3.new(x, y, z))
	return m
end

-- The model's pivot is its foot at plan (x, y, z), turned by yaw: PivotTo moves it as a unit.
local function seal(m, x, y, z, yaw)
	m.WorldPivot = CFrame.new(Kit.world(x, y, z)) * Kit.yaw(yaw)
	-- a liquid's or foam's full-height pose, kept relative to the pivot so setFill still works after a PivotTo
	for _, p in m:GetDescendants() do
		local full = p:GetAttribute("FullCF")
		if full then
			p:SetAttribute("RelCF", m.WorldPivot:ToObjectSpace(full))
			p:SetAttribute("FullCF", nil)
		end
	end
end

-- Plan offset (dx, dy) in a piece's frame (dx along its length) turned by plan yaw.
local function rot(dx, dy, yaw)
	local r = math.rad(yaw)
	return dx * math.cos(r) - dy * math.sin(r), dx * math.sin(r) + dy * math.cos(r)
end

-- Vertical cylinder of radius r and height h on z; returns its top z, and the part second.
local function disc(m, name, x, y, z, r, h, finish, o)
	local p = Kit.cylinder(m, name, x, y, z, z + h, r, finish, props(o))
	return z + h, p
end

-- Block sx along its yaw, sy across, h high, standing on z.
local function block(m, name, x, y, z, sx, sy, h, yaw, finish, o)
	local p = Kit.boxAt(m, name, x, y, z + h / 2, sx, sy, h, yaw, finish, props(o))
	return z + h, p
end

local function ball(m, name, x, y, zc, r, finish, o)
	local p = Kit.boxAt(m, name, x, y, zc, 2 * r, 2 * r, 2 * r, 0, finish, props(o))
	p.Shape = Enum.PartType.Ball
	return p
end

-- A round wall of n chord blocks, outer radius r, `thick` thick, h high on z. Each block overlaps its neighbour by
-- half its thickness so the polygon's corners have no wedge gaps.
local function ring(m, name, x, y, z, r, h, thick, n, finish, o)
	local rc = r - thick / 2
	local len = 2 * rc * math.tan(math.pi / n) + thick / 2
	for k = 0, n - 1 do
		local a = 2 * math.pi * k / n
		block(m, name, x + rc * math.cos(a), y + rc * math.sin(a), z, thick, len, h, math.deg(a), finish, o)
	end
	return z + h
end

-- A finish from a Palette entry or a composition of two ({ Base, Toward, Mix, Material }, see Kit.Food.Models), with
-- its colour replaced by `color` when given.
local resolved = setmetatable({}, { __mode = "k" })
local function with(finish, color)
	local f = finish
	if not finish[1] then
		f = resolved[finish]
		if not f then
			local base = finish.Base
			local c = finish.Toward and base[2]:Lerp(finish.Toward[2], finish.Mix) or base[2]
			f = { finish.Material or base[1], c, Transparency = finish.Transparency or base.Transparency, Reflectance = finish.Reflectance or base.Reflectance }
			resolved[finish] = f
		end
	end
	if color then
		return { f[1], color, Transparency = f.Transparency, Reflectance = f.Reflectance }
	end
	return f
end

-- Kit.Food.Models.Finish's entry `name`, resolved.
local function fin(name)
	return with(V.Finish[name])
end

-- Mark a part as shown or hidden by setLevel: visible while the level index is at most `keep`.
local function keep(p, k)
	p:SetAttribute("Keep", k)
	p:SetAttribute("T0", p.Transparency)
	return p
end

-- ----------------------------------------------------------------------------------------- the cooking ramp
local function stageIndex(stage)
	local i = table.find(V.Stages, stage)
	assert(i, "FoodModels: no stage " .. tostring(stage))
	return i
end

-- A side's tone: `stage`'s Palette tone blended `fraction` (0..1) of the way to the next stage's; burnt holds.
function FoodModels.tone(cutKind, stage, fraction, class)
	local tones = V.Tones[class or V.Cuts[cutKind].Class]
	local i = stageIndex(stage)
	local a, b = tones[i][2], tones[math.min(i + 1, #tones)][2]
	return a:Lerp(b, math.clamp(fraction or 0, 0, 1))
end

-- The same side's fat: pale when raw, pulled FatPull of the way to the side's tone as it cooks to burnt.
function FoodModels.fatTone(cutKind, stage, fraction, class)
	local cooked = ((stageIndex(stage) - 1) + math.clamp(fraction or 0, 0, 1)) / (#V.Stages - 1)
	local pull = V.MarbleMix + (V.FatPull - V.MarbleMix) * math.min(cooked, 1)
	return with(V.Fat)[2]:Lerp(FoodModels.tone(cutKind, stage, fraction, class), pull)
end

-- Recolour one side ("top" or "bottom") of a meat piece built by FoodModels.meat.
function FoodModels.recolour(meat, side, stage, fraction)
	local s = meat[side]
	local c = FoodModels.tone(meat.cutKind, stage, fraction, meat.class)
	local material = V.Tones[meat.class][stageIndex(stage)][1]
	for _, p in s.tone do
		p.Color = c
		p.Material = material
	end
	local f = FoodModels.fatTone(meat.cutKind, stage, fraction, meat.class)
	for _, p in s.fat do
		p.Color = f
	end
end

-- ----------------------------------------------------------------------------------------- marbled meat
-- A piece of meat: layers from the underside up (the bottom crust, the interior bands, the top crust), the crusts
-- and the marbling streaks on them in per-side tables so a client can recolour a side. Interior bands stand in from
-- the edge a step further each, so the cut face reads as stripes. opts: class (Beef/Pork), seed, name.
function FoodModels.meat(parent, x, y, z, yaw, cutKind, opts)
	opts = opts or {}
	local cut = V.Cuts[cutKind]
	assert(cut, "FoodModels.meat: no cut " .. tostring(cutKind))
	local class = opts.class or cut.Class
	local raw = V.Tones[class][1]
	local m = newModel(parent, opts.name or ("Meat_" .. cutKind), x, y, z, yaw)
	local rng = Random.new(opts.seed or 1)
	local r = {
		model = m, cutKind = cutKind, class = class,
		top = { tone = {}, fat = {} }, bottom = { tone = {}, fat = {} },
	}
	local function mark(p, side)
		p:SetAttribute(V.SideAttribute, side)
		return p
	end

	local capW = cut.FatCap or 0
	local W = cut.W - capW -- the lean's width; the fat cap takes the rest
	local oy = -capW / 2 -- the lean's centre across the piece
	local function put(name, dx, dy, zb, sx, sy, h, byaw, finish, o)
		local ox, oyy = rot(dx, dy, yaw)
		return Kit.boxAt(m, name, x + ox, y + oyy, zb + h / 2, sx, sy, h, yaw + byaw, finish, props(o))
	end

	local zc = z
	local bottom = put("BottomCrust", 0, oy, zc, cut.L, W, cut.SideT, 0, with(raw))
	table.insert(r.bottom.tone, mark(bottom, "bottom"))
	zc += cut.SideT
	for k, band in cut.Bands do
		local kind, t = band[1], band[2]
		local inset = k * V.BandStep
		local finish = kind == "fat" and with(V.Fat) or with(V.Lean[class])
		put(kind == "fat" and "Fat" or "Lean", 0, oy, zc, cut.L - 2 * inset, W - 2 * inset, t, 0, finish)
		zc += t
	end
	local topCrust = put("TopCrust", 0, oy, zc, cut.L, W, cut.SideT, 0, with(raw))
	table.insert(r.top.tone, mark(topCrust, "top"))
	local zTop = zc + cut.SideT

	-- the fat edge, in two halves so each side recolours its half
	if capW > 0 then
		local h = zTop - z
		local dy = cut.W / 2 - capW / 2
		local lower = put("FatCapLower", 0, dy, z, cut.L, capW, h / 2, 0, with(V.Fat, FoodModels.fatTone(cutKind, "raw", 0, class)))
		local upper = put("FatCapUpper", 0, dy, z + h / 2, cut.L, capW, h / 2, 0, with(V.Fat, FoodModels.fatTone(cutKind, "raw", 0, class)))
		table.insert(r.bottom.fat, mark(lower, "bottom"))
		table.insert(r.top.fat, mark(upper, "top"))
	end

	-- the folded-over end of a thin sheet: a lean layer and a crust over the top
	if cut.Fold then
		local f = cut.Fold
		local dx, dy = f.At * cut.L, f.Across * cut.W
		put("FoldLean", dx, dy, zTop, f.L, f.W, cut.Bands[1][2], f.Yaw, with(raw))
		local fc = put("FoldCrust", dx, dy, zTop + cut.Bands[1][2], f.L, f.W, cut.SideT, f.Yaw, with(raw))
		table.insert(r.top.tone, mark(fc, "top"))
		zTop += cut.Bands[1][2] + cut.SideT
	end

	-- marbling: thin fat streaks lying on the faces, scattered about a diagonal
	local st = cut.Streaks
	local diag = math.deg(math.atan2(W, cut.L))
	local marble = with(V.Fat, FoodModels.fatTone(cutKind, "raw", 0, class))
	local function between(range)
		return range[1] + rng:NextNumber() * (range[2] - range[1])
	end
	-- dashes mostly sunk into the crust, standing st.Proud off it
	local function streaks(n, face, up, side, list)
		for _ = 1, n do
			local len = between(st.L)
			local dx = (rng:NextNumber() - 0.5) * (cut.L - st.L[2])
			local dy = oy + (rng:NextNumber() - 0.5) * (W - 2 * st.W[2])
			local a = diag * (rng:NextNumber() < 0.5 and 1 or -1) * 0.5 + (rng:NextNumber() - 0.5) * st.Spread
			local zb = up and (face + st.Proud - st.T) or (face - st.Proud)
			local p = put("Marbling", dx, dy, zb, len, between(st.W), st.T, a, marble)
			table.insert(list, mark(p, side))
		end
	end
	streaks(st.Top, zc + cut.SideT, true, "top", r.top.fat)
	streaks(st.Bottom, z, false, "bottom", r.bottom.fat)

	seal(m, x, y, z, yaw)
	r.z = zTop
	return r
end

-- ----------------------------------------------------------------------------------------- plates
-- A round ceramic plate: a foot ring, the well and a raised rim of chord blocks. Returns the well's top as .well.
function FoodModels.plate(parent, x, y, z, yaw, opts)
	local v = V.Plate
	local m = newModel(parent, "Plate", x, y, z, yaw)
	local ceramic = fin("Ceramic")
	local zf = disc(m, "Foot", x, y, z, v.R * v.FootR, v.FootH,ceramic)
	local zw = disc(m, "Well", x, y, zf, v.R - v.RimT / 2, v.WellT,ceramic)
	local zr = ring(m, "Rim", x, y, zw, v.R, v.Rim, v.RimT, v.RimN,ceramic)
	seal(m, x, y, z, yaw)
	return { model = m, z = zr, well = zw }
end

-- A grey stone plate (decision 40: raw meat on grey stone) with n raw pieces of `cutKind` laid on it in rows; the
-- pieces are returned for the grill's client to recolour. opts as FoodModels.meat's (class, seed).
function FoodModels.meatPlate(parent, x, y, z, yaw, cutKind, n, opts)
	opts = opts or {}
	local v = V.StonePlate
	local cut = V.Cuts[cutKind]
	local rows = math.ceil(n / v.Cols)
	local L = v.Cols * cut.L + (v.Cols - 1) * v.Gap + 2 * v.Margin
	local W = rows * cut.W + (rows - 1) * v.Gap + 2 * v.Margin
	local m = newModel(parent, "MeatPlate", x, y, z, yaw)
	local stone = fin("Stone")
	local zs = block(m, "Slab", x, y, z, L, W, v.T, yaw, stone)
	local zt = block(m, "Inset", x, y, zs, L - 2 * v.Inset, W - 2 * v.Inset, v.TopT, yaw, stone)
	-- the lip: four strips round the inset's edge
	local li, wi = L - 2 * v.Inset, W - 2 * v.Inset
	for _, s in { -1, 1 } do
		local ax, ay = rot(0, s * (wi / 2 - v.LipW / 2), yaw)
		block(m, "LipLong", x + ax, y + ay, zt, li, v.LipW, v.Lip, yaw, stone)
		local bx, by = rot(s * (li / 2 - v.LipW / 2), 0, yaw)
		block(m, "LipShort", x + bx, y + by, zt, v.LipW, wi - 2 * v.LipW, v.Lip, yaw, stone)
	end
	local pieces = {}
	local rng = Random.new((opts.seed or 1) * 7919)
	for i = 1, n do
		local col, row = (i - 1) % v.Cols, math.floor((i - 1) / v.Cols)
		local dx = (col - (v.Cols - 1) / 2) * (cut.L + v.Gap)
		local dy = (row - (rows - 1) / 2) * (cut.W + v.Gap)
		local ox, oy = rot(dx, dy, yaw)
		local jitter = (rng:NextNumber() - 0.5) * 2 * v.Yaw
		local o = table.clone(opts)
		o.seed = (opts.seed or 1) + i
		o.name = "Piece" .. i
		local p = FoodModels.meat(m, x + ox, y + oy, zt, yaw + jitter, cutKind, o)
		table.insert(pieces, p)
	end
	seal(m, x, y, z, yaw)
	return { model = m, z = zt, pieces = pieces, length = L, width = W }
end

-- ----------------------------------------------------------------------------------------- banchan dishes
-- A pile of food pieces in a dish with its floor at zFloor and inner radius ri; the parts carry Keep, the last level
-- at which they show (1 full, 2 half, 3 little): the heaped top, the half layer on a lining of juice, the last bits.
local function pile(m, x, y, zFloor, ri, food, kind, rng)
	local pv, pc = V.Pile, V.Pieces[kind]
	local foodFin = food
	local function tone(step)
		return Kit.tone(food[2], step)
	end
	local function piece(name, px, py, pz, k)
		local c = tone(rng:NextInteger(-pv.Jitter, pv.Jitter))
		local ox = pc.L * (0.8 + 0.4 * rng:NextNumber())
		local _, p = block(m, name, px, py, pz, ox, pc.W, pc.H, rng:NextNumber() * 360, with(foodFin, c))
		keep(p, k)
	end
	local function scatter(reach)
		local a, rr = rng:NextNumber() * 2 * math.pi, math.sqrt(rng:NextNumber()) * reach * ri
		return x + rr * math.cos(a), y + rr * math.sin(a), rr
	end
	local _, juice = disc(m, "Juice", x, y, zFloor, ri - D.FOOT_H / 2, pv.BaseH, with(foodFin, tone(pv.JuiceStep)))
	keep(juice, 2)
	local zBase = zFloor + pv.BaseH
	for _ = 1, pv.Layer do
		local px, py = scatter(pv.LayerReach)
		piece("Food", px, py, zBase, 2)
	end
	for _ = 1, pv.Mound do
		local px, py, rr = scatter(pv.MoundReach)
		piece("FoodHeap", px, py, zBase + pc.H * 0.8 + pv.Rise * (1 - rr / (pv.MoundReach * ri)), 1)
	end
	-- the last bits and the smear they leave, off the middle on one side
	local a = rng:NextNumber() * 2 * math.pi
	local sx, sy = x + 0.5 * ri * math.cos(a), y + 0.5 * ri * math.sin(a)
	local _, smear = disc(m, "Smear", sx, sy, zFloor, pv.SmearR * ri, D.COPLANAR_SET, with(foodFin, tone(pv.JuiceStep)))
	keep(smear, 3)
	for _ = 1, pv.Little do
		piece("FoodLast", sx + (rng:NextNumber() - 0.5) * ri * 0.6, sy + (rng:NextNumber() - 0.5) * ri * 0.6, zFloor + D.COPLANAR_SET, 3)
	end
end

-- Show a model's contents at `stage` ("full", "half", "little" or "empty"): parts carrying Keep show while their
-- Keep is at least the stage's index, and hide (Transparency 1) otherwise.
function FoodModels.setLevel(model, stage)
	local idx = table.find(V.Levels, stage)
	assert(idx, "FoodModels.setLevel: no stage " .. tostring(stage))
	model:SetAttribute("Level", stage)
	for _, p in model:GetDescendants() do
		local k = p:GetAttribute("Keep")
		if k then
			p.Transparency = idx <= k and p:GetAttribute("T0") or 1
		end
	end
end

-- A small cream ceramic banchan dish (decision 40) holding `food` (a Kit.Finish.Banchan entry), full; setLevel
-- empties it. opts: seed, kind (a V.Pieces key; default by food).
function FoodModels.banchan(parent, x, y, z, yaw, food, opts)
	opts = opts or {}
	local v = V.Banchan
	local m = newModel(parent, "Banchan", x, y, z, yaw)
	local ceramic = fin("Ceramic")
	local zf = disc(m, "Foot", x, y, z, v.R * v.FootR, v.FootH,ceramic)
	local zfl = disc(m, "Floor", x, y, zf, v.R - v.WallT / 2, v.FloorT,ceramic)
	local zw = ring(m, "Wall", x, y, zfl, v.R, v.H - v.FootH - v.FloorT, v.WallT, v.WallN,ceramic)
	pile(m, x, y, zfl, v.R - v.WallT, food, opts.kind or v.Kind[food], Random.new(opts.seed or 1))
	seal(m, x, y, z, yaw)
	FoodModels.setLevel(m, "full")
	return { model = m, z = zw }
end

-- ----------------------------------------------------------------------------------------- glasses
-- Fill a glass or bottle model (a part named Liquid, and optionally Foam) to `fraction` (0 empty to 1 full).
function FoodModels.setFill(model, fraction)
	local liquid = model:FindFirstChild("Liquid")
	local pivot, foam = model:GetPivot(), model:FindFirstChild("Foam")
	local full = pivot * liquid:GetAttribute("RelCF")
	local h0 = liquid:GetAttribute("FullH")
	local h = math.max(h0 * math.clamp(fraction, 0, 1), D.COPLANAR_SET)
	liquid.Size = Vector3.new(h, liquid.Size.Y, liquid.Size.Z)
	liquid.CFrame = full * CFrame.new(-(h0 - h) / 2, 0, 0)
	liquid.Transparency = fraction <= 0 and 1 or 0
	if foam then
		foam.CFrame = pivot * foam:GetAttribute("RelCF") * CFrame.new(-(h0 - h), 0, 0)
		foam.Transparency = fraction <= 0 and 1 or 0
	end
end

local function liquid(m, name, x, y, z, r, h, finish)
	local p = Kit.cylinder(m, name, x, y, z, z + h, r, finish, props())
	p:SetAttribute("FullCF", p.CFrame)
	p:SetAttribute("FullH", h)
	return p
end

-- A soju shot glass: a thick glass base, the glass wall and the soju in it (opaque: a transparent part vanishes
-- behind Glass).
function FoodModels.sojuGlass(parent, x, y, z, yaw, opts)
	local v = V.Shot
	local m = newModel(parent, "SojuGlass", x, y, z, yaw)
	disc(m, "Body", x, y, z, v.R, v.H, fin("Glass"))
	disc(m, "Base", x, y, z, v.R, v.BaseT, fin("Glass"), { Transparency = v.BaseTransparency })
	local room = v.H - v.BaseT
	liquid(m, "Liquid", x, y, z + v.BaseT, v.R - v.Wall, room * v.Fill, fin("SojuLiquid"))
	seal(m, x, y, z, yaw)
	local r = { model = m, z = z + v.H }
	FoodModels.setFill(m, (opts and opts.fill) or 1)
	return r
end

-- A beer glass: a tall straight glass, amber beer and a cream head that rides on the beer (setFill moves it).
function FoodModels.beerGlass(parent, x, y, z, yaw, opts)
	local v = V.BeerGlass
	local m = newModel(parent, "BeerGlass", x, y, z, yaw)
	disc(m, "Body", x, y, z, v.R, v.H, fin("Glass"))
	disc(m, "Base", x, y, z, v.R, v.BaseT, fin("Glass"), { Transparency = v.BaseTransparency })
	local room = v.H - v.BaseT
	local h = room * v.Fill
	liquid(m, "Liquid", x, y, z + v.BaseT, v.R - v.Wall, h - v.HeadH, fin("Beer"))
	local foam = Kit.cylinder(m, "Foam", x, y, z + v.BaseT + h - v.HeadH, z + v.BaseT + h, v.R - v.Wall, fin("Foam"), props())
	foam:SetAttribute("FullCF", foam.CFrame)
	m:FindFirstChild("Liquid"):SetAttribute("FullH", h - v.HeadH)
	seal(m, x, y, z, yaw)
	FoodModels.setFill(m, (opts and opts.fill) or 1)
	return { model = m, z = z + v.H }
end

-- ----------------------------------------------------------------------------------------- the soju bottle
-- A green soju bottle that sweats: opaque soju inside the glass, a label, a screw cap, and condensation beads
-- (near-transparent, on the glass) with a few drip trails. Returns .beads.
function FoodModels.sojuBottle(parent, x, y, z, yaw, opts)
	opts = opts or {}
	local v, b = V.Soju, V.Bead
	local m = newModel(parent, "SojuBottle", x, y, z, yaw)
	local glass = P.SojuGlass
	local rng = Random.new(opts.seed or 1)
	local zb = z + v.BaseT
	disc(m, "Base", x, y, z, v.R, v.BaseT, glass, { Transparency = 0.1 })
	local bodyTop = disc(m, "Body", x, y, zb, v.R, v.H - v.BaseT, glass)
	-- the soju, opaque, inside the body
	local lq = liquid(m, "Liquid", x, y, zb, v.R - v.Wall, (v.H - v.BaseT) * v.Fill, fin("SojuLiquid"))
	local zs1 = disc(m, "Shoulder", x, y, bodyTop, v.R - (v.R - v.NeckR) / 3, v.ShoulderH / 2, glass)
	local zs = disc(m, "Shoulder", x, y, zs1, v.R - 2 * (v.R - v.NeckR) / 3, v.ShoulderH / 2, glass)
	local neckH = v.NeckH - v.CapH - v.ShoulderH
	local zn = disc(m, "Neck", x, y, zs, v.NeckR, neckH, glass)
	disc(m, "Lip", x, y, zn - v.LipH, v.NeckR + v.LipR, v.LipH, glass)
	local zc = disc(m, "Cap", x, y, zn, v.NeckR + v.LipR, v.CapH, fin("Cap"))
	-- the label with a green band at each end and a dark name strip front and back
	local l0, l1 = z + v.LabelFrom * v.H, z + v.LabelTo * v.H
	local lr = v.R + v.LabelProud
	disc(m, "Label", x, y, l0, lr, l1 - l0, fin("Ceramic"))
	disc(m, "LabelBandLow", x, y, l0, lr + D.COPLANAR_SET, v.BandH, fin("LabelBand"))
	disc(m, "LabelBandHigh", x, y, l1 - v.BandH, lr + D.COPLANAR_SET, v.BandH, fin("LabelBand"))
	for _, s in { 0, 180 } do
		local ox, oy = rot(lr + v.TextT / 2, 0, yaw + s)
		block(m, "LabelName", x + ox, y + oy, (l0 + l1) / 2 - v.TextH / 2, v.TextT, v.TextW, v.TextH, yaw + s, P.Hood)
	end
	-- condensation on the bare glass: below the label and on the shoulder side above it
	local beads = {}
	local function bead(angle, zc2, r)
		local rr = v.R + r * b.Sit
		local ox, oy = rot(rr, 0, angle)
		local p = ball(m, "Bead", x + ox, y + oy, zc2, r, with(b.Finish), { Transparency = b.Transparency })
		table.insert(beads, p)
		return p
	end
	local zones = { { zb + 0.02, l0 - 0.02 }, { l1 + 0.02, bodyTop - 0.02 } }
	for i = 1, b.Count do
		local z0, z1 = unpack(zones[i % 2 + 1])
		bead(i * 137.5 + rng:NextNumber() * 20, z0 + rng:NextNumber() * (z1 - z0), b.R[1] + rng:NextNumber() * (b.R[2] - b.R[1]))
	end
	for i = 1, b.Drips do
		local a = i * 137.5 * 3.1 + 40
		local zt = zones[2][1] + rng:NextNumber() * 0.1
		local ox, oy = rot(v.R + b.DripR * b.Sit, 0, a)
		local _, drip = disc(m, "Drip", x + ox, y + oy, zt - b.DripLen, b.DripR, b.DripLen, with(b.Finish), { Transparency = b.Transparency })
		table.insert(beads, drip)
		bead(a, zt - b.DripLen, b.DripR * 1.4)
	end
	seal(m, x, y, z, yaw)
	return { model = m, z = zc, beads = beads, liquid = lq }
end

-- ----------------------------------------------------------------------------------------- the stew pot
-- A black earthenware ttukbaegi of bubbling stew. The pot's lower body is solid, its neck a ring wall; the stew
-- surface (an oil ring and a lighter bubbling surface) sits StewDrop under the rim with tofu, scallion, pork and
-- kimchi afloat, and small tagged bubble parts the client animates. Props.steam rises off the surface.
function FoodModels.stewPot(parent, x, y, z, yaw, opts)
	opts = opts or {}
	local v = V.Pot
	local m = newModel(parent, "StewPot", x, y, z, yaw)
	local rng = Random.new(opts.seed or 1)
	local pot = fin("Pot")
	local R = v.R
	local zf = disc(m, "Foot", x, y, z, R * v.FootR, v.FootH, pot)
	local zl = disc(m, "BellyLower", x, y, zf, R * v.LowerR, v.LowerH, pot)
	local zb = disc(m, "Belly", x, y, zl, R, v.BellyH, pot)
	local zTop = z + v.H
	local zStew = zTop - v.StewDrop
	-- the neck: a ring wall from the belly to the rim, then a thicker lip
	local wallR = R * v.WallR
	ring(m, "Neck", x, y, zb, wallR, zTop - v.LipH - zb, v.WallT, v.WallN, pot)
	ring(m, "Lip", x, y, zTop - v.LipH, wallR + (v.LipT - v.WallT) / 2, v.LipH, v.LipT, v.WallN, pot)
	-- the stew's fill under the neck, up to the surface
	local ri = wallR - v.WallT
	disc(m, "StewFill", x, y, zb, ri, zStew - zb, fin("Pot"))
	-- two ear handles
	for _, s in { 0, 180 } do
		local ox, oy = rot(wallR + v.EarW / 2 - v.WallT / 2, 0, yaw + s)
		block(m, "Ear", x + ox, y + oy, z + v.H * v.EarZ, v.EarW, v.EarT, v.EarH, yaw + s, pot)
	end
	-- the stew: an oil ring, the bubbling surface on it
	local oil = with(Kit.Finish.Stew, Kit.tone(Kit.Finish.Stew[2], v.OilStep))
	local stew = Kit.Finish.Stew
	disc(m, "StewOil", x, y, zStew, ri, D.FOOT_H / 2, oil)
	local surf = Kit.cylinder(m, "Stew", x, y, zStew, zStew + D.FOOT_H / 2 + D.COPLANAR_SET, ri * v.SurfaceR, stew, props())
	local zs = zStew + D.FOOT_H / 2 + D.COPLANAR_SET
	local reach = ri * v.Scatter
	local function spot()
		local a, rr = rng:NextNumber() * 2 * math.pi, math.sqrt(rng:NextNumber()) * reach
		return x + rr * math.cos(a), y + rr * math.sin(a)
	end
	for _ = 1, v.Tofu do
		local px, py = spot()
		local s = v.TofuSize
		block(m, "Tofu", px, py, zs - s * v.Sink, s, s, s, rng:NextNumber() * 360, fin("Tofu"))
	end
	for _ = 1, v.Scallion do
		local px, py = spot()
		-- a round of scallion lying flat: a short tube along a random direction
		local dx, dy = rot(v.ScallionL / 2, 0, rng:NextNumber() * 360)
		Kit.tube(m, "Scallion", px - dx, py - dy, zs, px + dx, py + dy, zs, v.ScallionR, P.Greens, props())
	end
	for _ = 1, v.Meat do
		local px, py = spot()
		block(m, "StewPork", px, py, zs - v.MeatT * v.Sink, v.MeatL, v.MeatW, v.MeatT, rng:NextNumber() * 360, P.Pork)
	end
	for _ = 1, v.Kimchi do
		local px, py = spot()
		local s = v.KimchiSize
		block(m, "StewKimchi", px, py, zs - s * v.Sink, s, s * 0.7, s * 0.6, rng:NextNumber() * 360, with(P.Kimchi, Kit.tone(P.Kimchi[2], v.PieceStep)))
	end
	-- bubbles: small balls on the surface the client swells and bursts
	local bv = V.Bubble
	local bubbles = {}
	for _ = 1, bv.Count do
		local a, rr = rng:NextNumber() * 2 * math.pi, math.sqrt(rng:NextNumber()) * bv.Reach * ri * v.SurfaceR
		local r = bv.Min + rng:NextNumber() * (bv.Max - bv.Min)
		local p = ball(m, "Bubble", x + rr * math.cos(a), y + rr * math.sin(a), zs, r, fin("Bubble"))
		p:SetAttribute("BaseR", r)
		p:SetAttribute("Rise", bv.Rise)
		p:SetAttribute("Period", bv.Period[1] + rng:NextNumber() * (bv.Period[2] - bv.Period[1]))
		p:SetAttribute("Phase", rng:NextNumber())
		CollectionService:AddTag(p, bv.Tag)
		table.insert(bubbles, p)
	end
	local steam = opts.steam ~= false and Props.steam(surf) or nil
	seal(m, x, y, z, yaw)
	return { model = m, z = zTop, surface = surf, bubbles = bubbles, steam = steam }
end

-- ----------------------------------------------------------------------------------------- the walnut tray
function FoodModels.tray(parent, x, y, z, yaw)
	local v = V.Tray
	local m = newModel(parent, "Tray", x, y, z, yaw)
	local wal, brass = fin("Walnut"), fin("Brass")
	local zb = block(m, "Board", x, y, z, v.L, v.W, v.T, yaw, wal)
	-- inlay strips along the board, each a shade off the board
	local inner = v.W - 2 * v.Border
	local pw = inner / v.Planks
	for i = 1, v.Planks do
		local step = (i % 2 == 0 and 1 or -1) * v.PlankStep
		local ox, oy = rot(0, (i - (v.Planks + 1) / 2) * pw, yaw)
		block(m, "Plank", x + ox, y + oy, zb, v.L - 2 * v.Border, pw - D.SEAM_W, D.COPLANAR_SET, yaw, with(wal, Kit.tone(wal[2], step)))
	end
	-- the border: the long strips run the full length, the short ones between them
	local zbt = zb + v.BorderH
	for _, s in { -1, 1 } do
		local ax, ay = rot(0, s * (v.W / 2 - v.Border / 2), yaw)
		block(m, "BorderLong", x + ax, y + ay, zb, v.L, v.Border, v.BorderH, yaw, wal)
		block(m, "EdgeLong", x + ax, y + ay, zbt, v.L, v.Border, v.Brass, yaw, brass)
		local bx, by = rot(s * (v.L / 2 - v.Border / 2), 0, yaw)
		block(m, "BorderShort", x + bx, y + by, zb, v.Border, v.W - 2 * v.Border, v.BorderH, yaw, wal)
		block(m, "EdgeShort", x + bx, y + by, zbt, v.Border, v.W - 2 * v.Border, v.Brass, yaw, brass)
		-- a brass hand-bar on each short end, across the border
		block(m, "Handle", x + bx, y + by, zbt + v.Brass, v.HandleW, v.HandleL, v.Brass, yaw, brass)
	end
	seal(m, x, y, z, yaw)
	return { model = m, z = zb }
end

-- ----------------------------------------------------------------------------------------- the table tablet
-- The host desk's reservation tablet (Hall.deskProps): a brass foot, stem and cradle, a slim black glass slab tipped
-- toward the diner, and a faint lit screen set in its face. .screen is the lit part, where a SurfaceGui goes.
function FoodModels.tablet(parent, x, y, z, yaw)
	local v = V.Tablet
	local m = newModel(parent, "Tablet", x, y, z, yaw)
	local st = D.HOST_TABLET_STAND
	local zf = block(m, "TabletFoot", x, y, z, st, st, D.MAT_T, 0, P.Brass)
	block(m, "TabletStem", x, y, zf, D.SEAM_W, D.SEAM_W, D.HOST_TABLET_STAND_H, 0, P.Brass)
	local zt = zf + D.HOST_TABLET_STAND_H
	block(m, "TabletCradle", x, y, zt - v.Cradle.T - D.HOST_TABLET_T / 2, v.Cradle.W, v.Cradle.D, v.Cradle.T, yaw, P.Brass)
	local tablet = Kit.boxAt(m, "Tablet", x, y, zt, D.HOST_TABLET_W, D.HOST_TABLET_D, D.HOST_TABLET_T, yaw, P.Water, props())
	tablet.CFrame *= CFrame.Angles(math.rad(D.HOST_TABLET_TILT), 0, 0)
	local screen = Kit.boxAt(m, "Screen", x, y, zt, D.HOST_TABLET_W - 2 * v.Bezel, D.HOST_TABLET_D - 2 * v.Bezel, v.GlowT, yaw, fin("Glow"), props())
	screen.CFrame = tablet.CFrame * CFrame.new(0, (D.HOST_TABLET_T + v.GlowT) / 2, 0)
	seal(m, x, y, z, yaw)
	return { model = m, z = zt, tablet = tablet, screen = screen }
end

return FoodModels
