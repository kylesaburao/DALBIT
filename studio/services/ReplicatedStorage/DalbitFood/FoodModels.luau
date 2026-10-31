-- The food loop's models (decision 23; brief 22 A2): detailed food and tableware built from Parts and built-in
-- materials, each a constructor that builds into a Model it adds to `parent`, standing on z at plan (x, y) turned by
-- plan yaw (degrees, as Kit.boxAt takes it), and returns a table: .model, .z (the top), and the parts a client
-- animates or recolours. Every part is decor (no collision, touch or shadow) and anchored. Sizes and finishes are
-- Kit.Food.Models.
--
--   FoodModels.meat(parent, x, y, z, yaw, cutKind, opts)    cutKind "thin" or "thick"; .top / .bottom = { tone, fat, sear, glaze }
--                                                           opts: class, seed, name, sear (default true), glaze (a marinade's gloss)
--   FoodModels.tones()                                      the ramp as FoodTone's data (cached)
--   FoodModels.publishTones(parent)                         a Configuration "Tones" under parent holding the ramp as attributes
--   FoodModels.tone(cutKind, stage, fraction, class)        the side's Color3, material name (FoodTone.tone)
--   FoodModels.fatTone(cutKind, stage, fraction, class)     the same side's fat (FoodTone.fatTone)
--   FoodModels.recolour(meat, side, stage, fraction)        recolours one side's parts by role (FoodTone.part)
--   FoodModels.slab(parent, name, cutKind, class, cf)      a grill piece as one Part (its far look, the server's)
--   FoodModels.meatPlate(parent, x, y, z, yaw, cutKind, n, opts)   a grey stone plate with n raw pieces;
--                                                           plateSize(cutKind, n), platePieceAt(cutKind, n, i), plateTop()
--   FoodModels.stewPot(parent, x, y, z, yaw, opts)          .bubbles (tagged, for the client), .steam
--   FoodModels.sojuBottle(parent, x, y, z, yaw, opts)       sweating: .beads
--   FoodModels.sojuGlass / beerGlass(parent, x, y, z, yaw, opts)   FoodModels.setFill(model, fraction)
--   FoodModels.plate / banchan(parent, x, y, z, yaw, food, opts)   FoodModels.setLevel(model, stage)
--   FoodModels.tray(parent, x, y, z, yaw)                   the walnut tray with its brass edge and corners
--   FoodModels.tablet(parent, x, y, z, yaw)                 the table tablet; .screen for a SurfaceGui
--   FoodModels.note(screen)                                 the tablet's note on its screen; FoodModels.setNote(note, lines)
--   FoodModels.giftCard(parent, x, y, z, yaw, name)         a folded paper tent card reading FROM over <NAME> on both faces
--
-- Every meat part that belongs to a side carries the attributes the client reads (Kit.Food.Models.SideAttribute and
-- RoleAttribute): FoodSide 1 (the Grill side that is down when the piece is placed) or 2, and FoodRole "tone", "fat",
-- "sear" or "glaze".
--
-- FoodModels.resolve(finish) is a Kit.Food.Models finish (a Palette entry or a composition) as a Palette entry.
--
-- The server (the tray, the tablet, a held item's copy) and each client (TableDetail's recipes) build with it alike, so
-- it reads Kit and Props from ReplicatedStorage.DalbitShared, the client's copies of studio/build's.
-- The prototype in TestPlace2 has no Kit.Food and none of the new Palette entries: FoodModels.use(values, palette)
-- swaps in a copy of Kit.Food.Models and a palette that has them.
-- ModuleScript at ReplicatedStorage.DalbitFood.FoodModels. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FoodModels.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local TextService = game:GetService("TextService")

local DalbitShared = ReplicatedStorage:WaitForChild("DalbitShared")
local Kit = require(DalbitShared:WaitForChild("Kit"))
local Props = require(DalbitShared:WaitForChild("Build"):WaitForChild("Props"))
local FoodTone = require(script.Parent:WaitForChild("FoodTone"))

local FoodModels = {}

local V = Kit.Food and Kit.Food.Models
local P = Kit.Palette
local D = Kit.Detail

local tonesCache

-- Swap the values and the palette (the prototype, where the place's Kit predates Kit.Food).
function FoodModels.use(values, palette)
	V, P = values, palette
	tonesCache = nil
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

-- A box placed in a world frame (a piece's or a segment's, X along its length, Y up, Z the plan's -y): lx along it,
-- ly across (plan y), lz up, turned by `byaw` degrees about the up axis. Sizes: sx along, sy across, sz thick.
local function boxIn(m, name, frame, lx, ly, lz, sx, sy, sz, byaw, finish, o)
	local p = Kit.boxAt(m, name, 0, 0, 0, sx, sy, sz, 0, finish, props(o))
	p.CFrame = frame * CFrame.new(lx, lz, -ly) * CFrame.Angles(0, math.rad(byaw or 0), 0)
	return p
end

-- A flat disc in a frame: radius r, h thick, its bottom at lz.
local function discIn(m, name, frame, lx, ly, lz, r, h, finish, o)
	local p = Kit.cylinder(m, name, 0, 0, 0, h, r, finish, props(o))
	p.CFrame = frame * CFrame.new(lx, lz + h / 2, -ly) * CFrame.Angles(0, 0, math.pi / 2)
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

-- A finish resolved (a Palette entry as it is; a composition blended once).
function FoodModels.resolve(finish)
	return with(finish)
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
-- The ramp as FoodTone's data, from Kit.Food.Models. The clients get the same table from the Configuration that
-- publishTones makes.
function FoodModels.tones()
	if tonesCache then
		return tonesCache
	end
	assert(table.concat(V.Stages, ",") == table.concat(FoodTone.STAGES, ","), "FoodModels: the stages differ from FoodTone's")
	local classes = {}
	for class, list in V.Tones do
		classes[class] = {}
		for i, stage in V.Stages do
			classes[class][stage] = { Color = list[i][2], Material = list[i][1].Name }
		end
	end
	local fat, sear, glaze = with(V.Fat), with(V.Sear), with(V.Glaze)
	tonesCache = {
		Classes = classes,
		Fat = { Color = fat[2], Material = fat[1].Name },
		MarbleMix = V.MarbleMix,
		FatPull = V.FatPull,
		Sear = { Color = sear[2], Material = sear[1].Name, Mix = V.Sear.Mix, From = V.Sear.From, To = V.Sear.To },
		Glaze = { Color = glaze[2], Material = glaze[1].Name, Mix = V.Glaze.Mix },
	}
	return tonesCache
end

-- A Configuration "Tones" under `parent` (ReplicatedStorage.DalbitFood) with the ramp as attributes.
function FoodModels.publishTones(parent: Instance): Configuration
	local config = parent:FindFirstChild("Tones") or Instance.new("Configuration")
	config.Name = "Tones"
	for name, value in FoodTone.publish(FoodModels.tones()) do
		config:SetAttribute(name, value)
	end
	config.Parent = parent
	return config
end

-- A side's tone: `stage`'s Palette tone blended `fraction` (0..1) of the way to the next stage's; burnt holds.
function FoodModels.tone(cutKind, stage, fraction, class)
	return FoodTone.tone(FoodModels.tones(), class or V.Cuts[cutKind].Class, stage, fraction)
end

-- The same side's fat: pale when raw, pulled FatPull of the way to the side's tone as it cooks to burnt.
function FoodModels.fatTone(cutKind, stage, fraction, class)
	return FoodTone.fatTone(FoodModels.tones(), class or V.Cuts[cutKind].Class, stage, fraction)
end

-- Recolour one side ("top" or "bottom") of a meat piece built by FoodModels.meat, each part by its role.
function FoodModels.recolour(meat, side, stage, fraction)
	local tones = FoodModels.tones()
	for role, parts in meat[side] do
		local color, material, transparency = FoodTone.part(tones, meat.class, role, stage, fraction)
		local enum = Enum.Material[material]
		for _, p in parts do
			p.Color = color
			p.Material = enum
			p.Transparency = transparency
		end
	end
end

-- ----------------------------------------------------------------------------------------- marbled meat
-- A piece of meat: Segments pieces side by side along its length, each a stack of layers (the bottom crust, the
-- interior bands, the top crust) with its own width, offset, turn, roll and pitch, so the outline is ragged, the sheet
-- waves and its ends curl. Interior bands stand in from the edge a step further each, so the cut face reads as
-- stripes. The crusts, fat, sear marks and glaze are in per-side, per-role tables so a client can recolour a side.
-- opts: class (Beef/Pork), seed, name, sear (false for a raw plate piece), glaze (a marinade's gloss).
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
		top = { tone = {}, fat = {}, sear = {}, glaze = {} },
		bottom = { tone = {}, fat = {}, sear = {}, glaze = {} },
	}
	local function between(range)
		return range[1] + rng:NextNumber() * (range[2] - range[1])
	end
	local function jitter(amount)
		return (rng:NextNumber() - 0.5) * 2 * amount
	end
	local function mark(p, side, role)
		p:SetAttribute(V.SideAttribute, side == "bottom" and V.SideDown or V.SideUp)
		p:SetAttribute(V.RoleAttribute, role)
		table.insert(r[side][role], p)
		return p
	end

	local base = CFrame.new(Kit.world(x, y, z)) * Kit.yaw(yaw)
	local glazeT = opts.glaze and V.Glaze.T or 0
	local T = 2 * cut.SideT -- the layers' total thickness
	for _, band in cut.Bands do
		T += band[2]
	end
	local face = T / 2 + glazeT -- a face's height from the stack's middle
	local S, capW = cut.Segments, cut.FatCap or 0
	local leanW = cut.W - capW -- the lean's width; the fat cap takes the rest
	local oy = -capW / 2 -- the lean's centre across the piece
	local segLen = cut.L / S * cut.Overlap
	local phase = rng:NextNumber() * 2 * math.pi
	local fatFinish = with(V.Fat, (FoodModels.fatTone(cutKind, "raw", 0, class)))

	local segs, top = {}, 0
	for i = 1, S do
		local t = (i - 0.5) / S
		local angle = 2 * math.pi * cut.Wave.Cycles * t + phase
		local rise = cut.Wave.Amp * (1 + math.sin(angle))
		local pitch = math.deg(math.atan(cut.Wave.Amp * 2 * math.pi * cut.Wave.Cycles / cut.L * math.cos(angle)))
		if i == 1 then
			pitch -= cut.Curl
		elseif i == S then
			pitch += cut.Curl
		end
		local roll = jitter(cut.Roll)
		local w = leanW * (1 + cut.WidthJitter * (cut.OutlineSwell * math.sin(2 * math.pi * t * cut.OutlineWaves + phase) + jitter(1 - cut.OutlineSwell)))
		local dy = oy + jitter(cut.AcrossJitter) * cut.W
		-- an end segment curls up about its inner edge: lift its middle so the curled end's low edge stays on z; the
		-- others follow the wave, so neighbours meet along it
		local lift = (i == 1 or i == S) and math.sin(math.rad(cut.Curl)) * segLen / 2 or 0
		local cz = rise + lift + face
		local frame = base * CFrame.new((t - 0.5) * cut.L, cz, -dy) * CFrame.Angles(0, math.rad(jitter(cut.YawJitter)), 0)
			* CFrame.Angles(math.rad(roll), 0, math.rad(pitch))
		segs[i] = { frame = frame, w = w, len = segLen }
		top = math.max(top, cz + face + lift)

		local lz = -T / 2
		local function layer(name, thick, finish, k, side)
			local inset = k * V.BandStep
			local p = boxIn(m, name, frame, 0, 0, lz + thick / 2, segLen - 2 * inset, w - 2 * inset, thick, 0, finish)
			lz += thick
			if side then
				mark(p, side, "tone")
			end
		end
		layer("BottomCrust", cut.SideT, with(raw), 0, "bottom")
		for k, band in cut.Bands do
			layer(band[1] == "fat" and "Fat" or "Lean", band[2], band[1] == "fat" and with(V.Fat) or with(V.Lean[class]), k)
		end
		layer("TopCrust", cut.SideT, with(raw), 0, "top")

		-- the fat cap along one side, in two halves so each side recolours its half
		if capW > 0 then
			local cw = capW * (1 + jitter(cut.CapJitter))
			local cy = w / 2 + cw / 2 - V.BandStep / 2
			mark(boxIn(m, "FatCapLower", frame, 0, cy, -T / 4, segLen, cw, T / 2, 0, fatFinish), "bottom", "fat")
			mark(boxIn(m, "FatCapUpper", frame, 0, cy, T / 4, segLen, cw, T / 2, 0, fatFinish), "top", "fat")
		end

		-- a marinade's gloss over both faces
		if opts.glaze then
			local gv = V.Glaze
			local gloss = with(V.Glaze, (FoodTone.glaze(FoodModels.tones(), class, "raw", 0)))
			mark(boxIn(m, "GlazeTop", frame, 0, 0, T / 2 + glazeT / 2, segLen - 2 * gv.Inset, w - 2 * gv.Inset, glazeT, 0, gloss), "top", "glaze")
			mark(boxIn(m, "GlazeBottom", frame, 0, 0, -T / 2 - glazeT / 2, segLen - 2 * gv.Inset, w - 2 * gv.Inset, glazeT, 0, gloss), "bottom", "glaze")
		end
	end

	-- pale fat seams through the top: a run of one piece per segment, each turned a little off the line
	if cut.Seams then
		local fl, sm = cut.Flecks, cut.Seams
		for s = 1, sm.Count do
			local line = ((s - 0.5) / sm.Count - 0.5) * sm.Spread
			for i = 1, S do
				local sg = segs[i]
				local len = sg.len / cut.Overlap * sm.Run
				local zb = face + fl.Proud - fl.T
				mark(boxIn(m, "Seam", sg.frame, jitter(sm.Wobble), line * sg.w + jitter(sm.Drift), zb + fl.T / 2, len, between(sm.W), fl.T, jitter(sm.Yaw), fatFinish), "top", "fat")
			end
		end
	end

	-- fat flecks on the faces: round ones and short blocks, mostly sunk into the crust
	local fl = cut.Flecks
	local function fleck(side)
		local sg = segs[rng:NextInteger(1, S)]
		local lx, ly = jitter(fl.Along * sg.len / cut.Overlap), jitter(fl.Across * sg.w)
		local up = side == "top"
		local zb = up and (face + fl.Proud - fl.T) or (-face - fl.Proud)
		local p
		if rng:NextNumber() < fl.BlockShare then
			local len = between(fl.BlockL)
			p = boxIn(m, "Fleck", sg.frame, lx, ly, zb + fl.T / 2, len, len * fl.BlockAspect, fl.T, rng:NextNumber() * 180, fatFinish)
		else
			p = discIn(m, "Fleck", sg.frame, lx, ly, zb, between(fl.R), fl.T, fatFinish)
		end
		mark(p, side, "fat")
	end
	for _ = 1, fl.Top do
		fleck("top")
	end
	for _ = 1, fl.Bottom do
		fleck("bottom")
	end

	-- grill-bar sear marks on each face: short dashes of different lengths, off the middle and clear of the edges,
	-- shown by the client once the side browns
	if opts.sear ~= false then
		local sv = V.Sear
		local bar = with(V.Sear)
		for i = 1, S do
			local sg = segs[i]
			local n = cut.Sear[i]
			for j = 1, n do
				local lx = n == 1 and jitter(sv.Wobble) or ((j - 1) / (n - 1) - 0.5) * sv.Spread * sg.len / cut.Overlap
				for _, side in { "top", "bottom" } do
					local zc = (side == "top" and 1 or -1) * (face + sv.T * sv.Proud)
					local reach = between(sv.Reach)
					local ly = jitter((1 - reach) / 2 * sv.Slack) * sg.w
					mark(boxIn(m, "Sear", sg.frame, lx, ly, zc, sv.W, sg.w * reach, sv.T, jitter(sv.Yaw), bar), side, "sear")
				end
			end
		end
	end

	seal(m, x, y, z, yaw)
	FoodModels.recolour(r, "bottom", "raw", 0)
	FoodModels.recolour(r, "top", "raw", 0)
	r.z = z + top
	return r
end

-- ----------------------------------------------------------------------------------------- a piece's slab
-- A grill piece as one Part (the server's on the grill, and the far recipe's): the cut's L along cf's X, W across and
-- its own thickness (Kit.Food.Detail.SlabT) up, centred on cf, in the class's raw tone; decor, and queryable so a click
-- finds it.
function FoodModels.slab(parent, name, cutKind, class, cf)
	local cut = V.Cuts[cutKind]
	local color, material = FoodModels.tone(cutKind, "raw", 0, class)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(cut.L, Kit.Food.Detail.SlabT[cutKind], cut.W)
	p.CFrame = cf
	Kit.finish(p, { Enum.Material[material], color }, PROP)
	p.Parent = parent
	return p
end

-- ----------------------------------------------------------------------------------------- footprints
-- The radius a model of a kind takes on the table top, from the values its constructor builds with (Setting.spot
-- keeps the delivered items this far apart). A MeatPlate's depends on its cut and its pieces (meatPlate's cutKind, n).
function FoodModels.footprint(kind: string, cutKind: string?, n: number?): number
	if kind == "MeatPlate" then
		local L, W = FoodModels.plateSize(cutKind :: string, n :: number)
		return math.sqrt(L * L + W * W) / 2
	elseif kind == "StewPot" then
		local v = V.Pot
		return v.R * v.WallR + v.EarW - v.WallT / 2 -- out to the ears' ends
	elseif kind == "Plate" then
		return V.Plate.R + V.Plate.BeadT
	elseif kind == "Banchan" then
		local v = V.Banchan
		return v.R + v.Lip.T - v.WallT
	elseif kind == "SojuBottle" then
		return V.Soju.R
	elseif kind == "SojuGlass" then
		local v = V.Shot
		return math.max(v.R * (1 + v.FootR), v.R + v.LipR)
	elseif kind == "BeerGlass" then
		return V.BeerGlass.R + V.BeerGlass.LipR
	elseif kind == "GiftCard" then
		local v = V.GiftCard
		return math.sqrt((v.Base / 2 + v.T) ^ 2 + (v.W / 2) ^ 2)
	end
	error("FoodModels.footprint: no footprint for " .. tostring(kind))
end

-- ----------------------------------------------------------------------------------------- plates
-- A round ceramic plate: a foot ring, the well with a stepped inner disc, and a raised rim with a rolled bead on its
-- outer edge. Returns the inner disc's top as .well.
function FoodModels.plate(parent, x, y, z, yaw, opts)
	local v = V.Plate
	local m = newModel(parent, "Plate", x, y, z, yaw)
	local ceramic = fin("Ceramic")
	local zf = disc(m, "Foot", x, y, z, v.R * v.FootR, v.FootH, ceramic)
	local zw = disc(m, "Well", x, y, zf, v.R - v.RimT / 2, v.WellT, ceramic)
	local zs = disc(m, "WellStep", x, y, zw, v.R * v.WellR, v.StepH, ceramic)
	local zr = ring(m, "Rim", x, y, zw, v.R, v.Rim, v.RimT, v.RimN, ceramic)
	local zt = ring(m, "Bead", x, y, zr, v.R, v.BeadH, v.BeadT, v.RimN, ceramic)
	seal(m, x, y, z, yaw)
	return { model = m, z = zt, well = zs }
end

-- A grey stone plate (decision 40: raw meat on grey stone) with n raw pieces of `cutKind` laid on it in rows; the
-- pieces are returned for the grill's client to recolour. opts as FoodModels.meat's (class, seed, glaze).
-- The stone plate's length and width for n pieces of `cutKind` in rows of StonePlate.Cols.
function FoodModels.plateSize(cutKind: string, n: number): (number, number)
	local v, cut = V.StonePlate, V.Cuts[cutKind]
	local rows = math.ceil(n / v.Cols)
	return v.Cols * cut.L + (v.Cols - 1) * v.Gap + 2 * v.Margin, rows * cut.W + (rows - 1) * v.Gap + 2 * v.Margin
end

-- Piece i's place on a stone plate of n: its offset along the plate and across it (before the plate's yaw).
function FoodModels.platePieceAt(cutKind: string, n: number, i: number): (number, number)
	local v, cut = V.StonePlate, V.Cuts[cutKind]
	local rows = math.ceil(n / v.Cols)
	local col, row = (i - 1) % v.Cols, math.floor((i - 1) / v.Cols)
	return (col - (v.Cols - 1) / 2) * (cut.L + v.Gap), (row - (rows - 1) / 2) * (cut.W + v.Gap)
end

-- The stone plate's top (its slab and inset) over its foot.
function FoodModels.plateTop(): number
	return V.StonePlate.T + V.StonePlate.TopT
end

function FoodModels.meatPlate(parent, x, y, z, yaw, cutKind, n, opts)
	opts = opts or {}
	local v = V.StonePlate
	local L, W = FoodModels.plateSize(cutKind, n)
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
		local dx, dy = FoodModels.platePieceAt(cutKind, n, i)
		local ox, oy = rot(dx, dy, yaw)
		local jitter = (rng:NextNumber() - 0.5) * 2 * v.Yaw
		local o = table.clone(opts)
		o.seed = (opts.seed or 1) + i
		o.name = "Piece" .. i
		o.sear = false -- raw: no bars have touched it yet
		local p = FoodModels.meat(m, x + ox, y + oy, zt, yaw + jitter, cutKind, o)
		table.insert(pieces, p)
	end
	seal(m, x, y, z, yaw)
	return { model = m, z = zt, pieces = pieces, length = L, width = W }
end

-- ----------------------------------------------------------------------------------------- banchan dishes
-- The piece builders: each places one piece standing on pz at plan (px, py), its parts carrying Keep k (the last level
-- at which they show: 1 full, 2 half, 3 little). ctx: pc (the kind's sizes), food (the Banchan entry), tone(step),
-- jit() (a random tone step), rng, zBase (the dish's lining top), x, y and ri (the dish's middle and inner radius).
local PIECES = {}

-- kimchi: a leaf piece with a pale rib and a curled far end
function PIECES.leaf(ctx, px, py, pz, k)
	local c, rng = ctx.pc, ctx.rng
	local finish = with(ctx.food, ctx.tone(ctx.jit()))
	local frame = CFrame.new(Kit.world(px, py, pz + c.T / 2)) * Kit.yaw(rng:NextNumber() * 360)
		* CFrame.Angles(math.rad((rng:NextNumber() - 0.5) * 2 * c.Roll), 0, 0)
	keep(boxIn(ctx.m, "Food", frame, 0, 0, 0, c.L, c.W, c.T, 0, finish), k)
	keep(boxIn(ctx.m, "FoodRib", frame, c.L * c.RibAt, 0, c.T / 2 + c.RibT / 2, c.L * c.RibLen, c.Rib, c.RibT, 0, fin("LeafStem")), k)
	local curl = c.L * c.Turn
	local frame2 = frame * CFrame.new(c.L / 2 - curl, c.T / 2, 0) * CFrame.Angles(0, 0, math.rad(c.Curl))
	keep(boxIn(ctx.m, "FoodCurl", frame2, curl / 2, 0, c.T / 2, curl, c.W * c.CurlW, c.T, 0, with(ctx.food, ctx.tone(ctx.jit() + c.CurlStep))), k)
end

-- bean sprouts: a pale stem of two tubes with a bend between, lying up off the dish, a yellow head at its high end
function PIECES.sprout(ctx, px, py, pz, k)
	local c, rng = ctx.pc, ctx.rng
	local len = c.L * (c.Size[1] + (c.Size[2] - c.Size[1]) * rng:NextNumber())
	local a = rng:NextNumber() * 2 * math.pi
	local bend = (rng:NextNumber() < 0.5 and -1 or 1) * (c.Bend[1] + (c.Bend[2] - c.Bend[1]) * rng:NextNumber())
	local a2 = a + math.rad(bend)
	local l1, l2 = len * c.Split, len * (1 - c.Split)
	local rise = math.sin(math.rad(c.Lift))
	-- the elbow and the tip, from the stem's low end; the stem is centred on (px, py)
	local ex, ey, ez = l1 * math.cos(a), l1 * math.sin(a), l1 * rise
	local tx, ty, tz = ex + l2 * math.cos(a2), ey + l2 * math.sin(a2), ez + l2 * rise
	local ox, oy = px - tx / 2, py - ty / 2
	local z0 = pz + c.R
	local stem = fin("Sprout")
	local finish = with(stem, Kit.tone(stem[2], ctx.jit()))
	keep(Kit.tube(ctx.m, "Food", ox, oy, z0, ox + ex, oy + ey, z0 + ez, c.R, finish, props()), k)
	keep(Kit.tube(ctx.m, "Food", ox + ex, oy + ey, z0 + ez, ox + tx, oy + ty, z0 + tz, c.R, finish, props()), k)
	local head = fin("SproutHead")
	keep(ball(ctx.m, "FoodHead", ox + tx, oy + ty, z0 + tz, c.Head, with(head, Kit.tone(head[2], c.HeadStep))), k)
end

-- spinach: a loose low heap of wilted leaves and stems, glossy with sesame oil, a few sesame seeds. A cluster is a
-- leaf with a wilted tip curled off it, a second leaf, a thin stem and a seed on the first leaf; the heap's height is
-- pressed down by Squash.
function PIECES.heap(ctx, px, py, pz, k)
	local c, rng = ctx.pc, ctx.rng
	local function between(range)
		return range[1] + (range[2] - range[1]) * rng:NextNumber()
	end
	-- a spot near the cluster, pulled in so a piece of length `len` stays within the dish's lining
	local function spot(len)
		local a, rr = rng:NextNumber() * 2 * math.pi, rng:NextNumber() * c.Spread * c.R
		local x, y = px + rr * math.cos(a) - ctx.x, py + rr * math.sin(a) - ctx.y
		local d, limit = math.sqrt(x * x + y * y), ctx.ri - len * c.Fit
		local pull = d > limit and limit / d or 1
		return ctx.x + x * pull, ctx.y + y * pull
	end
	local z = ctx.zBase + (pz - ctx.zBase) * c.Squash
	local spinach = fin("Spinach")
	local function leafFinish(step)
		return with(spinach, Kit.tone(spinach[2], step + ctx.jit()))
	end
	-- a leaf lying at a spot, turned and tipped, its frame returned with its length and width
	local function leaf(len, w)
		local x, y = spot(len)
		local pitch, roll = (rng:NextNumber() - 0.5) * 2 * c.Tilt, (rng:NextNumber() - 0.5) * 2 * c.Tilt
		local lift = len / 2 * math.sin(math.rad(math.abs(pitch))) + w / 2 * math.sin(math.rad(math.abs(roll)))
		return CFrame.new(Kit.world(x, y, z + c.T / 2 + lift)) * Kit.yaw(rng:NextNumber() * 360)
			* CFrame.Angles(math.rad(roll), 0, math.rad(pitch))
	end
	local len, w = between(c.Blade), between(c.BladeW)
	local frame = leaf(len, w)
	keep(boxIn(ctx.m, "Food", frame, 0, 0, 0, len, w, c.T, 0, leafFinish(0)), k)
	-- the wilted tip: hinged at the blade's far end, turned off its line and curled up
	local tip = len * c.Tip
	local hinge = frame * CFrame.new(len / 2, 0, 0) * CFrame.Angles(0, math.rad((rng:NextNumber() - 0.5) * 2 * c.Turn), math.rad(between(c.Curl)))
	keep(boxIn(ctx.m, "Food", hinge, tip / 2, 0, 0, tip, w * c.TipW, c.T, 0, leafFinish(c.Stem.Step / 2)), k)
	local len2, w2 = between(c.Blade), between(c.BladeW)
	keep(boxIn(ctx.m, "Food", leaf(len2, w2), 0, 0, 0, len2, w2, c.T, 0, leafFinish(0)), k)
	local sv = c.Stem
	keep(boxIn(ctx.m, "Food", leaf(sv.L, sv.W), 0, 0, 0, sv.L, sv.W, sv.T, 0, leafFinish(sv.Step)), k)
	local sd = c.Seed
	local sx, sy = (rng:NextNumber() - 0.5) * (len - sd.L), (rng:NextNumber() - 0.5) * (w - sd.W)
	keep(boxIn(ctx.m, "FoodSeed", frame, sx, sy, c.T / 2 + sd.T / 2, sd.L, sd.W, sd.T, rng:NextNumber() * 180, fin("Sesame")), k)
end

-- radish or potato: a cube turned and tipped
function PIECES.cube(ctx, px, py, pz, k)
	local c, rng = ctx.pc, ctx.rng
	local s = c.S * (c.Size[1] + (c.Size[2] - c.Size[1]) * rng:NextNumber())
	local a, b = (rng:NextNumber() - 0.5) * 2 * c.Tilt, (rng:NextNumber() - 0.5) * 2 * c.Tilt
	local lift = s / 2 * (math.sin(math.rad(math.abs(a))) + math.sin(math.rad(math.abs(b))))
	local frame = CFrame.new(Kit.world(px, py, pz + s / 2 + lift)) * Kit.yaw(rng:NextNumber() * 360) * CFrame.Angles(math.rad(a), 0, math.rad(b))
	keep(boxIn(ctx.m, "Food", frame, 0, 0, 0, s, s, s, 0, with(ctx.food, ctx.tone(ctx.jit()))), k)
end

-- A pile of food pieces in a dish with its floor at zFloor and inner radius ri; the parts carry Keep, the last level
-- at which they show (1 full, 2 half, 3 little): the heaped top, the half layer on a lining of juice, the last bits.
local function pile(m, x, y, zFloor, ri, food, kind, rng)
	local pv, pc = V.Pile, V.Pieces[kind]
	local counts = pv.Counts[kind]
	local function tone(step)
		return Kit.tone(food[2], step)
	end
	local zBase = zFloor + pv.BaseH
	local ctx = {
		m = m, pc = pc, food = food, rng = rng, tone = tone, zBase = zBase, x = x, y = y, ri = ri,
		jit = function()
			return rng:NextInteger(-pv.Jitter, pv.Jitter)
		end,
	}
	local build = PIECES[kind]
	local function scatter(reach)
		local a, rr = rng:NextNumber() * 2 * math.pi, math.sqrt(rng:NextNumber()) * reach * ri
		return x + rr * math.cos(a), y + rr * math.sin(a), rr
	end
	local liner = pc.Liner and fin(pc.Liner) or with(food, tone(pv.JuiceStep))
	local _, juice = disc(m, "Juice", x, y, zFloor, ri - D.FOOT_H / 2, pv.BaseH, liner)
	keep(juice, 2)
	for _ = 1, counts.Layer do
		local px, py = scatter(pv.LayerReach)
		build(ctx, px, py, zBase, 2)
	end
	for _ = 1, counts.Mound do
		local px, py, rr = scatter(pv.MoundReach)
		build(ctx, px, py, zBase + pc.H * pv.Rest + pv.Rise * (1 - rr / (pv.MoundReach * ri)) + rng:NextNumber() * pc.H * pv.Stack, 1)
	end
	-- the last bits and the smear they leave, off the middle on one side
	local a = rng:NextNumber() * 2 * math.pi
	local sx, sy = x + pv.SmearAt * ri * math.cos(a), y + pv.SmearAt * ri * math.sin(a)
	local _, smear = disc(m, "Smear", sx, sy, zFloor, pv.SmearR * ri, D.COPLANAR_SET, liner)
	keep(smear, 3)
	for _ = 1, counts.Little do
		build(ctx, sx + (rng:NextNumber() - 0.5) * ri * pv.LittleSpread, sy + (rng:NextNumber() - 0.5) * ri * pv.LittleSpread, zFloor + D.COPLANAR_SET, 3)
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

-- A small cream ceramic banchan dish (decision 40) with a flared rolled lip, holding `food` (a Kit.Finish.Banchan
-- entry), full; setLevel empties it. opts: seed, kind (a V.Pieces key; default by food).
function FoodModels.banchan(parent, x, y, z, yaw, food, opts)
	opts = opts or {}
	local v = V.Banchan
	local m = newModel(parent, "Banchan", x, y, z, yaw)
	local ceramic = fin("Ceramic")
	local zf = disc(m, "Foot", x, y, z, v.R * v.FootR, v.FootH, ceramic)
	local zfl = disc(m, "Floor", x, y, zf, v.R - v.WallT / 2, v.FloorT, ceramic)
	local zw = ring(m, "Wall", x, y, zfl, v.R, v.H - v.FootH - v.FloorT - v.Lip.H, v.WallT, v.WallN, ceramic)
	-- the lip flares outward from the wall's inner face
	local zl = ring(m, "Lip", x, y, zw, v.R + v.Lip.T - v.WallT, v.Lip.H, v.Lip.T, v.WallN, ceramic)
	pile(m, x, y, zfl, v.R - v.WallT, food, opts.kind or v.Kind[food], Random.new(opts.seed or 1))
	seal(m, x, y, z, yaw)
	FoodModels.setLevel(m, "full")
	return { model = m, z = zl }
end

-- ----------------------------------------------------------------------------------------- glasses
-- Fill a glass or bottle model (a part named Liquid, and optionally parts that ride on it, such as Foam) to
-- `fraction` (0 empty to 1 full).
function FoodModels.setFill(model, fraction)
	local liquid = model:FindFirstChild("Liquid")
	local pivot = model:GetPivot()
	local full = pivot * liquid:GetAttribute("RelCF")
	local h0 = liquid:GetAttribute("FullH")
	local h = math.max(h0 * math.clamp(fraction, 0, 1), D.COPLANAR_SET)
	liquid.Size = Vector3.new(h, liquid.Size.Y, liquid.Size.Z)
	liquid.CFrame = full * CFrame.new(-(h0 - h) / 2, 0, 0)
	liquid.Transparency = fraction <= 0 and 1 or 0
	for _, p in model:GetChildren() do
		local rel = p:GetAttribute("RelCF")
		if rel and p ~= liquid then
			p.CFrame = pivot * rel * CFrame.new(-(h0 - h), 0, 0)
			p.Transparency = fraction <= 0 and 1 or 0
		end
	end
end

local function liquid(m, name, x, y, z, r, h, finish)
	local p = Kit.cylinder(m, name, x, y, z, z + h, r, finish, props())
	p:SetAttribute("FullCF", p.CFrame)
	p:SetAttribute("FullH", h)
	return p
end

-- A part that rides on the liquid's top (the foam): setFill moves it with the level.
local function rides(p)
	p:SetAttribute("FullCF", p.CFrame)
	return p
end

-- A soju shot glass: a thick glass base on a flared foot, the glass wall with a rolled rim, and the soju in it
-- (opaque: a transparent part vanishes behind Glass).
function FoodModels.sojuGlass(parent, x, y, z, yaw, opts)
	local v = V.Shot
	local m = newModel(parent, "SojuGlass", x, y, z, yaw)
	disc(m, "Body", x, y, z, v.R, v.H, fin("Glass"))
	disc(m, "Base", x, y, z, v.R, v.BaseT, fin("Glass"), { Transparency = v.BaseTransparency })
	disc(m, "Foot", x, y, z, v.R * (1 + v.FootR), v.FootH, fin("Glass"), { Transparency = v.BaseTransparency })
	ring(m, "Lip", x, y, z + v.H - v.LipH, v.R + v.LipR, v.LipH, v.LipT, v.LipN, fin("Glass"))
	local room = v.H - v.BaseT
	liquid(m, "Liquid", x, y, z + v.BaseT, v.R - v.Wall, room * v.Fill, fin("SojuLiquid"))
	seal(m, x, y, z, yaw)
	local r = { model = m, z = z + v.H }
	FoodModels.setFill(m, (opts and opts.fill) or 1)
	return r
end

-- A beer glass: a tall glass that widens in three tiers to a rolled rim, amber beer and a cream head with a domed
-- crown that rides on the beer (setFill moves them).
function FoodModels.beerGlass(parent, x, y, z, yaw, opts)
	local v = V.BeerGlass
	local m = newModel(parent, "BeerGlass", x, y, z, yaw)
	local tiers = #v.Taper
	local tierH = (v.H - v.BaseT) / tiers
	for i, share in v.Taper do
		local z0 = z + v.BaseT + (i - 1) * tierH
		if i == tiers then
			-- the top tier is a hollow wall: a solid disc would lid the beer and its head
			ring(m, "Body", x, y, z0, v.R * share, tierH, v.Wall, v.LipN, fin("Glass"))
		else
			disc(m, "Body", x, y, z0, v.R * share, tierH, fin("Glass"))
		end
	end
	disc(m, "Base", x, y, z, v.R * v.Taper[1], v.BaseT, fin("Glass"), { Transparency = v.BaseTransparency })
	ring(m, "Lip", x, y, z + v.H - v.LipH, v.R + v.LipR, v.LipH, v.LipT, v.LipN, fin("Glass"))
	local room = v.H - v.BaseT
	local h = room * v.Fill
	local inner = v.R * v.Taper[1] - v.Wall -- the beer fills the narrowest tier
	liquid(m, "Liquid", x, y, z + v.BaseT, inner, h - v.HeadH, fin("Beer"))
	local zf = z + v.BaseT + h - v.HeadH
	rides(Kit.cylinder(m, "Foam", x, y, zf, zf + v.HeadH, inner, fin("Foam"), props()))
	rides(Kit.cylinder(m, "FoamCrown", x, y, zf + v.HeadH, zf + v.HeadH + v.CrownH, inner * v.Crown, fin("Foam"), props()))
	m:FindFirstChild("Liquid"):SetAttribute("FullH", h - v.HeadH)
	seal(m, x, y, z, yaw)
	FoodModels.setFill(m, (opts and opts.fill) or 1)
	return { model = m, z = z + v.H }
end

-- ----------------------------------------------------------------------------------------- the soju bottle
-- A green soju bottle that sweats: a slim body of glass with the soju opaque inside it, a long smooth shoulder
-- (stacked discs on an S curve) into a long neck, a ribbed screw cap, a label with a green band at each end, and a few
-- irregular condensation beads (near-transparent, on the glass) with two drip trails. Returns .beads.
function FoodModels.sojuBottle(parent, x, y, z, yaw, opts)
	opts = opts or {}
	local v, b = V.Soju, V.Bead
	local m = newModel(parent, "SojuBottle", x, y, z, yaw)
	local glass = P.SojuGlass
	local rng = Random.new(opts.seed or 1)
	local zb = z + v.BaseT
	local zBody = z + v.BodyShare * v.H
	local zTop = z + v.H
	disc(m, "Base", x, y, z, v.R, v.BaseT, glass, { Transparency = v.BaseTransparency })
	disc(m, "Body", x, y, zb, v.R, zBody - zb, glass)
	-- the soju, opaque, inside the body
	local lq = liquid(m, "Liquid", x, y, zb, v.R - v.Wall, (zBody - zb) * v.Fill, fin("SojuLiquid"))
	-- the shoulder: discs stepping in along a smoothstep from the body's radius to the neck's foot
	local footR = v.NeckR * (1 + v.NeckFlare)
	local zs = zBody
	for k = 1, v.ShoulderSteps do
		local t = (k - 0.5) / v.ShoulderSteps
		zs = disc(m, "Shoulder", x, y, zs, v.R + (footR - v.R) * t * t * (3 - 2 * t), v.ShoulderShare * v.H / v.ShoulderSteps, glass)
	end
	-- the neck, widest at its foot, up to the cap
	local zNeck = zTop - v.CapH
	local neckH = (zNeck - zs) / v.NeckSteps
	for k = 1, v.NeckSteps do
		local t = (k - 1) / (v.NeckSteps - 1)
		zs = disc(m, "Neck", x, y, zs, footR + (v.NeckR - footR) * t, neckH, glass)
	end
	disc(m, "Lip", x, y, zNeck - v.LipH, v.NeckR + v.LipR, v.LipH, glass)
	local capR = v.NeckR * (1 + v.CapR)
	local capFin = fin("Cap")
	disc(m, "Cap", x, y, zNeck, capR, v.CapH, capFin)
	for k = 0, v.CapRibs - 1 do
		local a = 2 * math.pi * k / v.CapRibs
		local rr = capR + v.CapRibT / 2
		block(m, "CapRib", x + rr * math.cos(a), y + rr * math.sin(a), zNeck + v.CapH * v.CapRibLow, v.CapRibT, 2 * math.pi * capR / v.CapRibs / 2, v.CapH * v.CapRibH, math.deg(a), capFin)
	end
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
	-- condensation on the bare glass: below the label and on the shoulder side above it, at random places
	local beads = {}
	local zones = { { zb + b.Margin, l0 - b.Margin }, { l1 + b.Margin, zBody - b.Margin } }
	for i = 1, b.Count do
		local z0, z1 = unpack(zones[i % 2 + 1])
		local r = b.R[1] + rng:NextNumber() * (b.R[2] - b.R[1])
		local ox, oy = rot(v.R + r * b.Sit, 0, rng:NextNumber() * 360)
		table.insert(beads, ball(m, "Bead", x + ox, y + oy, z0 + rng:NextNumber() * (z1 - z0), r, with(b.Finish), { Transparency = b.Transparency }))
	end
	for _ = 1, b.Drips do
		local ox, oy = rot(v.R + b.DripR * b.Sit, 0, rng:NextNumber() * 360)
		local zt = zones[2][1] + rng:NextNumber() * b.DripBand
		local _, drip = disc(m, "Drip", x + ox, y + oy, zt - b.DripLen, b.DripR, b.DripLen, with(b.Finish), { Transparency = b.Transparency })
		table.insert(beads, drip)
		table.insert(beads, ball(m, "Bead", x + ox, y + oy, zt - b.DripLen, b.DripR * b.DripBeadR, with(b.Finish), { Transparency = b.Transparency }))
	end
	seal(m, x, y, z, yaw)
	return { model = m, z = zTop, beads = beads, liquid = lq }
end

-- ----------------------------------------------------------------------------------------- the stew pot
-- A part with its axis along the frame's X (a coin on its edge): len along the axis, radius r.
local function coin(m, name, cf, len, r, finish, o)
	local p = Kit.cylinder(m, name, 0, 0, 0, len, r, finish, props(o))
	p.CFrame = cf
	return p
end

-- A black earthenware ttukbaegi of bubbling stew. The pot's lower body is solid, its neck a ring wall; the stew
-- surface (an oil ring and a lighter bubbling surface under a glossy chili-oil film with oil spots) sits StewDrop
-- under the rim with tofu, zucchini half-moons, scallion rings, pork and kimchi afloat, and small tagged bubble parts
-- the client animates. Props.steam rises off the surface.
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
	-- the chili oil: a glossy film over the surface and lighter spots on it
	disc(m, "StewSheen", x, y, zs, ri * v.SurfaceR * v.SheenR, D.COPLANAR_SET, fin("Oil"))
	for _ = 1, v.Spots do
		local px, py = spot()
		disc(m, "OilSpot", px, py, zs + D.COPLANAR_SET, v.SpotR[1] + rng:NextNumber() * (v.SpotR[2] - v.SpotR[1]), D.COPLANAR_SET, fin("OilSpot"))
	end
	-- tofu: a cube with a turned cube through it, so its corners are cut
	for _ = 1, v.Tofu do
		local px, py = spot()
		local s, a = v.TofuSize, rng:NextNumber() * 360
		block(m, "Tofu", px, py, zs - s * v.Sink, s, s, s, a, fin("Tofu"))
		block(m, "Tofu", px, py, zs - s * v.Sink, s, s, s - D.COPLANAR_SET, a + v.TofuTurn, fin("Tofu"))
	end
	-- zucchini half-moons: a coin on its edge, half under the stew, its rind round a pale flesh face
	for _ = 1, v.Zucchini do
		local px, py = spot()
		local a = rng:NextNumber() * 360
		local cf = CFrame.new(Kit.world(px, py, zs - v.ZucchiniR * v.ZucchiniSink)) * Kit.yaw(a) * CFrame.Angles(0, 0, math.rad(v.ZucchiniLean))
		coin(m, "ZucchiniRind", cf, v.ZucchiniT, v.ZucchiniR, fin("Zucchini"))
		coin(m, "ZucchiniFlesh", cf * CFrame.new((v.ZucchiniT + D.COPLANAR_SET) / 2, 0, 0), D.COPLANAR_SET, v.ZucchiniR * v.ZucchiniRind, fin("ZucchiniFlesh"))
	end
	-- scallion rings lying on the stew: a green ring with a pale core
	for _ = 1, v.Scallion do
		local px, py = spot()
		disc(m, "Scallion", px, py, zs - v.ScallionT / 2, v.ScallionR, v.ScallionT, fin("Scallion"))
		disc(m, "ScallionCore", px, py, zs - v.ScallionT / 2 + D.COPLANAR_SET / 2, v.ScallionR * v.ScallionHole, v.ScallionT, fin("ScallionCore"))
	end
	for _ = 1, v.Meat do
		local px, py = spot()
		block(m, "StewPork", px, py, zs - v.MeatT * v.Sink, v.MeatL, v.MeatW, v.MeatT, rng:NextNumber() * 360, P.Pork)
	end
	-- kimchi pieces: a slab with its far end curled up
	for _ = 1, v.Kimchi do
		local px, py = spot()
		local s = v.KimchiSize
		local h = s * v.KimchiH
		local finish = with(P.Kimchi, Kit.tone(P.Kimchi[2], v.PieceStep))
		local frame = CFrame.new(Kit.world(px, py, zs - h * v.Sink)) * Kit.yaw(rng:NextNumber() * 360)
		boxIn(m, "StewKimchi", frame, 0, 0, h / 2, s, s * v.KimchiW, h, 0, finish)
		local curl = s * v.KimchiTurn
		boxIn(m, "StewKimchiCurl", frame * CFrame.new(s / 2 - curl, h, 0) * CFrame.Angles(0, 0, math.rad(v.KimchiCurl)), curl / 2, 0, h / 2, curl, s * v.KimchiCurlW, h, 0, finish)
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
-- The walnut tray: inlaid planks with grain lines, a raised border capped in brass with a hand-bar on each short end
-- and a brass corner piece (two arms and a rivet) on each corner.
function FoodModels.tray(parent, x, y, z, yaw, opts)
	local v = V.Tray
	local m = newModel(parent, "Tray", x, y, z, yaw)
	local rng = Random.new((opts and opts.seed) or 1)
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
	-- grain lines along the board, darker than it, lying on the planks
	local g = v.Grain
	for _ = 1, g.Count do
		local len = g.L[1] + rng:NextNumber() * (g.L[2] - g.L[1])
		local dx = (rng:NextNumber() - 0.5) * (v.L - 2 * v.Border - len)
		local dy = (rng:NextNumber() - 0.5) * (inner - g.W)
		local ox, oy = rot(dx, dy, yaw)
		block(m, "Grain", x + ox, y + oy, zb + D.COPLANAR_SET, len, g.W, D.COPLANAR_SET, yaw, with(wal, Kit.tone(wal[2], g.Step)))
	end
	-- the border: the long strips run the full length, the short ones between them
	local zbt = zb + v.BorderH
	local c = v.Corner
	for _, s in { -1, 1 } do
		local ax, ay = rot(0, s * (v.W / 2 - v.Border / 2), yaw)
		block(m, "BorderLong", x + ax, y + ay, zb, v.L, v.Border, v.BorderH, yaw, wal)
		block(m, "EdgeLong", x + ax, y + ay, zbt, v.L, v.Border, v.Brass, yaw, brass)
		local bx, by = rot(s * (v.L / 2 - v.Border / 2), 0, yaw)
		block(m, "BorderShort", x + bx, y + by, zb, v.Border, v.W - 2 * v.Border, v.BorderH, yaw, wal)
		block(m, "EdgeShort", x + bx, y + by, zbt, v.Border, v.W - 2 * v.Border, v.Brass, yaw, brass)
		-- a brass hand-bar on each short end, across the border
		block(m, "Handle", x + bx, y + by, zbt + v.Brass, v.HandleW, v.HandleL, v.Brass, yaw, brass)
		-- the corner pieces: one arm along the long edge, one along the short edge up to its inner face, a rivet at the corner
		for _, t in { -1, 1 } do
			local zc = zbt + v.Brass
			local ex, ey = rot(s * (v.L / 2 - c.Leg / 2), t * (v.W / 2 - v.Border / 2), yaw)
			block(m, "CornerLong", x + ex, y + ey, zc, c.Leg, c.W, v.Brass, yaw, brass)
			local armLen = c.Leg - v.Border / 2 - c.W / 2
			local fx, fy = rot(s * (v.L / 2 - v.Border / 2), t * (v.W / 2 - v.Border / 2 - c.W / 2 - armLen / 2), yaw)
			block(m, "CornerShort", x + fx, y + fy, zc, c.W, armLen, v.Brass, yaw, brass)
			local rx, ry = rot(s * (v.L / 2 - v.Border / 2), t * (v.W / 2 - v.Border / 2), yaw)
			disc(m, "CornerRivet", x + rx, y + ry, zc + v.Brass, c.Rivet, v.Brass, brass)
		end
	end
	seal(m, x, y, z, yaw)
	return { model = m, z = zb }
end

-- ----------------------------------------------------------------------------------------- the table tablet
-- The table's order tablet (decision 39): a slim slab of the house UI kit's black glass leaning back on a small brass
-- stand (a foot plate, a lip under its lower edge and a strut behind), with a faint lit screen and three faint menu
-- rows set in its face. .screen is the lit part, where a SurfaceGui goes. It faces local -y (the diner's side).
local SCREEN_ROW = "ScreenRow" -- the tablet's faint menu rows' name, by which setNote finds them
function FoodModels.tablet(parent, x, y, z, yaw)
	local v = V.Tablet
	local m = newModel(parent, "Tablet", x, y, z, yaw)
	local brass = P.Brass
	local frame = CFrame.new(Kit.world(x, y, z)) * Kit.yaw(yaw)
	local f = v.Foot
	boxIn(m, "TabletFoot", frame, 0, 0, f.T / 2, f.W, f.D, f.T, 0, brass)
	local alpha = math.rad(v.Tilt)
	local ly0 = -f.D / 2 + v.Lip.T * 2 -- the slab's lower edge, set back from the foot's front
	local zLow = f.T + v.Lip.H / 2
	boxIn(m, "TabletLip", frame, 0, ly0 - v.Lip.T / 2, f.T + v.Lip.H / 2, v.W * v.Lip.Share, v.Lip.T, v.Lip.H, 0, brass)
	-- the slab: its lower edge on the lip, leaning back by Tilt from lying flat
	local slabCF = frame * CFrame.new(0, zLow + v.D / 2 * math.sin(alpha), -(ly0 + v.D / 2 * math.cos(alpha))) * CFrame.Angles(alpha, 0, 0)
	local slab = Kit.boxAt(m, "Tablet", 0, 0, 0, v.W, v.D, v.T, 0, fin("TabletGlass"), props())
	slab.CFrame = slabCF
	-- the strut: from the foot's back to the slab's back, two thirds up it (local -Z runs up the slab)
	local back = frame:PointToObjectSpace((slabCF * CFrame.new(0, -v.T / 2, v.D / 2 - v.D * v.StrutAt)).Position)
	local function atPlan(lx, ly)
		local ox, oy = rot(lx, ly, yaw)
		return x + ox, y + oy
	end
	local x0, y0 = atPlan(0, f.D / 2 - v.Strut / 2)
	local x1, y1 = atPlan(back.X, -back.Z)
	Kit.segment(m, "TabletStrut", x0, y0, z + f.T, x1, y1, z + back.Y, v.Strut, brass, props())
	-- the lit screen and its rows
	local sw, sd = v.W - 2 * v.Bezel, v.D - 2 * v.Bezel
	local screen = Kit.boxAt(m, "Screen", 0, 0, 0, sw, sd, v.GlowT, 0, fin("Glow"), props())
	screen.CFrame = slabCF * CFrame.new(0, (v.T + v.GlowT) / 2, 0)
	for i = 1, v.Rows do
		local row = Kit.boxAt(m, SCREEN_ROW, 0, 0, 0, sw * v.RowW[i], v.RowH, v.GlowT, 0, fin("Glow"), props({ Transparency = v.RowTransparency }))
		row.CFrame = slabCF * CFrame.new(0, (v.T + v.GlowT) / 2 + v.GlowT, -sd / 2 + v.RowGap * i)
	end
	seal(m, x, y, z, yaw)
	return { model = m, z = zLow + v.D * math.sin(alpha), tablet = slab, screen = screen }
end

-- The tablet's note (Kit.Food.Models.TabletNote): a SurfaceGui on the tablet's screen part (its Top face, the lit face)
-- with a label for each of Lines lines, one row each in the house sign type at Line high (no scaling), Row tall, Gap
-- apart, Margin in from the screen's edges; off until FoodModels.setNote gives it lines. Returns the SurfaceGui.
function FoodModels.note(screen: BasePart): SurfaceGui
	local v = V.TabletNote
	local gui = Instance.new("SurfaceGui")
	gui.Name = v.Name
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = v.Pps
	gui.Enabled = false
	for i = 1, v.Lines do
		local line = Instance.new("TextLabel")
		line.Name = v.Name .. i
		line.BackgroundTransparency = 1
		line.Font = D.SIGN_FONT
		line.TextColor3 = v.Color
		line.TextScaled = false
		line.TextWrapped = false
		line.TextTruncate = Enum.TextTruncate.AtEnd
		line.TextSize = v.Line * v.Pps
		line.TextXAlignment = Enum.TextXAlignment.Center
		line.AnchorPoint = Vector2.new(0.5, 0)
		line.Size = UDim2.new(1, -2 * v.Margin * v.Pps, 0, v.Row * v.Pps)
		line.Parent = gui
	end
	gui.Parent = screen
	return gui
end

-- Shows `lines` (at most TabletNote.Lines) on the note, the block centred on the screen's height, and hides the screen's
-- faint menu rows under it (brief 22 item 39: no text over them); nil turns it off and brings the rows back.
function FoodModels.setNote(gui: SurfaceGui, lines: { string }?)
	local v = V.TabletNote
	local n = if lines then #lines else 0
	local block = n * v.Row + math.max(0, n - 1) * v.Gap
	for i = 1, v.Lines do
		local line = gui:FindFirstChild(v.Name .. i) :: TextLabel
		line.Visible = i <= n
		line.Text = if lines and i <= n then lines[i] else ""
		line.Position = UDim2.new(0.5, 0, 0.5, (-block / 2 + (i - 1) * (v.Row + v.Gap)) * v.Pps)
	end
	gui.Enabled = n > 0
	local screen = gui.Parent
	local tablet = screen and screen.Parent
	for _, row in if tablet then tablet:GetChildren() else {} do
		if row.Name == SCREEN_ROW and row:IsA("BasePart") then
			row.Transparency = if n > 0 then 1 else V.Tablet.RowTransparency
		end
	end
end

-- ----------------------------------------------------------------------------------------- the gift card
-- A folded paper tent card (6c-design 28): two cream panels meeting at a fold Base apart at their feet, each foot edged
-- in a brass strip, FROM over <NAME> in dark lettering (a SurfaceGui, the house sign type as the table numbers') on each
-- panel's outer face so a diner on either side reads it. Its local +x is the way its front faces; yaw turns it.
function FoodModels.giftCard(parent, x, y, z, yaw, name)
	local v = V.GiftCard
	local m = newModel(parent, "GiftCard", x, y, z, yaw)
	local paper, brass = with(v.Paper), with(v.Brass)
	local frame = CFrame.new(Kit.world(x, y, z)) * Kit.yaw(yaw)
	local half = v.Base / 2
	local len = math.sqrt(v.H * v.H + half * half) -- a panel's slope length
	local lean = math.atan2(half, v.H) -- how far a panel tips off vertical
	-- FROM over the name, each one row Row tall, Gap apart, the block centred on the face; the name at Text high, or
	-- smaller when too wide for the face less its margins
	local text = string.upper(name)
	local full, room = v.Text * v.Pps, (v.W - 2 * v.Margin) * v.Pps
	local wide = TextService:GetTextSize(text, full, D.SIGN_FONT, Vector2.new(math.huge, full)).X
	local nameSize = if wide > room then full * room / wide else full
	local rowPx, gapPx = v.Row * v.Pps, v.Gap * v.Pps
	for _, side in { 1, -1 } do
		-- the panel's centre is a quarter of the base off the fold; its top tips toward the fold
		local panel = Kit.boxAt(m, "CardPanel", 0, 0, 0, v.T, v.W, len, 0, paper, props())
		panel.CFrame = frame * CFrame.new(side * half / 2, v.H / 2, 0) * CFrame.Angles(0, 0, side * lean)
		local strip = Kit.boxAt(m, "CardTrim", 0, 0, 0, v.Trim.T, v.W, v.Trim.H, 0, brass, props())
		strip.CFrame = frame * CFrame.new(side * (half - v.Trim.T / 2), v.Trim.H / 2, 0) * CFrame.Angles(0, 0, side * lean)
		local gui = Instance.new("SurfaceGui")
		gui.Name = v.GuiName
		gui.Face = if side > 0 then Enum.NormalId.Right else Enum.NormalId.Left
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = v.Pps
		gui.LightInfluence = D.WORDMARK_LIGHT
		for i, row in { { words = v.From, size = full }, { words = text, size = nameSize } } do
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Text = row.words
			label.Font = D.SIGN_FONT
			label.TextColor3 = v.Ink[2]
			label.TextXAlignment = Enum.TextXAlignment.Center
			label.TextScaled = false
			label.TextWrapped = false
			label.AnchorPoint = Vector2.new(0.5, 0)
			label.Position = UDim2.new(0.5, 0, 0.5, -(2 * rowPx + gapPx) / 2 + (i - 1) * (rowPx + gapPx))
			label.Size = UDim2.fromOffset(room, rowPx)
			label.TextSize = row.size
			label.Parent = gui
		end
		gui.Parent = panel
	end
	seal(m, x, y, z, yaw)
	return { model = m, z = z + v.H }
end

return FoodModels
