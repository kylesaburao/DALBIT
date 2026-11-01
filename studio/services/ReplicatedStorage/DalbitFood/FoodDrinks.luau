--!strict
-- The food models' drinks (FoodModels' split, brief 31 6b3-F): the soju shot glass, the beer glass, the soju, brown and
-- water bottles, and setFill, which fills any of them. FoodModels re-exports every function here.
--
--   FoodDrinks.setFill(model, fraction)                      fills a model's Liquid (and what rides on it) to 0..1
--   FoodDrinks.sojuGlass / beerGlass(parent, x, y, z, yaw, opts?)   opts.fill (default 1)
--   FoodDrinks.sojuBottle(parent, x, y, z, yaw, opts?)       sweating: .beads, .liquid; opts.seed. It serves the swig
--                                                            (item 43): a swig is a setFill lower, as a pour is
--   FoodDrinks.brownBottle(parent, x, y, z, yaw, opts?)      the brown bottle a beer order brings: .beads, .liquid;
--                                                            opts.seed, opts.fill (default 1)
--   FoodDrinks.spill(parent, x, y, z, yaw, opts?)            a thin wet puddle with a few drops; opts.seed
--   FoodDrinks.waterBottle(parent, x, y, z, yaw, opts?)      the steel water bottle; .liquid; opts.fill (default 1)
--   FoodDrinks.DRINK                                         what a beer glass holds: opts.drink Beer (default) or Somaek
-- ModuleScript at ReplicatedStorage.DalbitFood.FoodDrinks. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FoodDrinks.luau in the project folder.
local K = require("./FoodModelKit")

local Kit = K.Kit
local S = K.state
local ATTR, PART = K.ATTR, K.PART
local props, newModel, seal, rot, disc, block, ball, ring, with, fin, liquid, rides =
	K.props, K.newModel, K.seal, K.rot, K.disc, K.block, K.ball, K.ring, K.with, K.fin, K.liquid, K.rides

local FoodDrinks = {}

-- a glass's fill from its opts: opts.fill, else full
local function fillOf(opts: any?): number
	if opts ~= nil and opts.fill ~= nil then
		return opts.fill
	end
	return 1
end

-- ----------------------------------------------------------------------------------------- glasses
-- Fill a glass or bottle model (a part named Liquid, and optionally parts that ride on it, such as Foam) to
-- `fraction` (0 empty to 1 full).
function FoodDrinks.setFill(model: Model, fraction: number)
	local fill = model:FindFirstChild(PART.Liquid)
	assert(fill ~= nil and fill:IsA("BasePart"), "FoodDrinks.setFill: no Liquid part")
	local relFull, h0 = fill:GetAttribute(ATTR.RelCF), fill:GetAttribute(ATTR.FullH)
	assert(typeof(relFull) == "CFrame" and type(h0) == "number", "FoodDrinks.setFill: the Liquid has no RelCF or FullH")
	local pivot = model:GetPivot()
	local full = pivot * relFull
	local h = math.max(h0 * math.clamp(fraction, 0, 1), S.D.COPLANAR_SET)
	fill.Size = Vector3.new(h, fill.Size.Y, fill.Size.Z)
	fill.CFrame = full * CFrame.new(-(h0 - h) / 2, 0, 0)
	fill.Transparency = if fraction <= 0 then 1 else 0
	for _, p in model:GetChildren() do
		local rel = p:GetAttribute(ATTR.RelCF)
		if typeof(rel) == "CFrame" and p ~= fill and p:IsA("BasePart") then
			p.CFrame = pivot * rel * CFrame.new(-(h0 - h), 0, 0)
			p.Transparency = if fraction <= 0 then 1 else 0
		end
	end
end

-- A soju shot glass: a thick glass base on a flared foot, the glass wall with a rolled rim, and the soju in it
-- (opaque: a transparent part vanishes behind Glass).
function FoodDrinks.sojuGlass(parent: Instance, x: number, y: number, z: number, yaw: number, opts: any?): any
	local v = S.V.Shot
	local m = newModel(parent, "SojuGlass", x, y, z, yaw)
	disc(m, "Body", x, y, z, v.R, v.H, fin("Glass"))
	disc(m, "Base", x, y, z, v.R, v.BaseT, fin("Glass"), { Transparency = v.BaseTransparency })
	disc(m, "Foot", x, y, z, v.R * (1 + v.FootR), v.FootH, fin("Glass"), { Transparency = v.BaseTransparency })
	ring(m, "Lip", x, y, z + v.H - v.LipH, v.R + v.LipR, v.LipH, v.LipT, v.LipN, fin("Glass"))
	local room = v.H - v.BaseT
	liquid(m, PART.Liquid, x, y, z + v.BaseT, v.R - v.Wall, room * v.Fill, fin("SojuLiquid"))
	seal(m, x, y, z, yaw)
	local r = { model = m, z = z + v.H }
	FoodDrinks.setFill(m, fillOf(opts))
	return r
end

-- The drinks a beer glass holds (opts.drink; the menu's item keys): beer, or somaek, a shot of soju poured into it,
-- slightly paler (item 43)
FoodDrinks.DRINK = table.freeze({ Beer = "Beer", Somaek = "Somaek" })

-- A beer glass: a tall glass that widens in three tiers to a rolled rim, amber beer (or somaek, opts.drink) and a cream
-- head with a domed crown that rides on the beer (setFill moves them; opts.fill 0 is an empty glass).
function FoodDrinks.beerGlass(parent: Instance, x: number, y: number, z: number, yaw: number, opts: any?): any
	local v = S.V.BeerGlass
	local drink = if opts ~= nil and opts.drink == FoodDrinks.DRINK.Somaek
		then FoodDrinks.DRINK.Somaek
		else FoodDrinks.DRINK.Beer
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
	local beer = liquid(m, PART.Liquid, x, y, z + v.BaseT, inner, h - v.HeadH, fin(drink))
	local zf = z + v.BaseT + h - v.HeadH
	rides(Kit.cylinder(m, PART.Foam, x, y, zf, zf + v.HeadH, inner, fin("Foam"), props()))
	rides(
		Kit.cylinder(
			m,
			PART.FoamCrown,
			x,
			y,
			zf + v.HeadH,
			zf + v.HeadH + v.CrownH,
			inner * v.Crown,
			fin("Foam"),
			props()
		)
	)
	beer:SetAttribute(ATTR.FullH, h - v.HeadH)
	seal(m, x, y, z, yaw)
	FoodDrinks.setFill(m, fillOf(opts))
	return { model = m, z = z + v.H }
end

-- ----------------------------------------------------------------------------------------- the bottles
-- Condensation on a bottle of radius R (Kit.Food.Models.Bead): Count irregular near-transparent beads in the two height
-- zones { {z0, z1}, {z0, z1} } (alternating, the second first), and Drips drip trails from the second zone's foot, each
-- ending in a bead, at random places from rng. Returns the parts.
local function sweat(m: Model, x: number, y: number, R: number, zones: { { number } }, rng: Random): { BasePart }
	local b = S.V.Bead
	local beads: { BasePart } = {}
	for i = 1, b.Count do
		local zone = zones[i % 2 + 1]
		local z0, z1 = zone[1], zone[2]
		local r = b.R[1] + rng:NextNumber() * (b.R[2] - b.R[1])
		local ox, oy = rot(R + r * b.Sit, 0, rng:NextNumber() * 360)
		local zb = z0 + rng:NextNumber() * (z1 - z0)
		beads[#beads + 1] = ball(m, "Bead", x + ox, y + oy, zb, r, with(b.Finish), { Transparency = b.Transparency })
	end
	for _ = 1, b.Drips do
		local ox, oy = rot(R + b.DripR * b.Sit, 0, rng:NextNumber() * 360)
		local zt = zones[2][1] + rng:NextNumber() * b.DripBand
		local zd = zt - b.DripLen
		local _, drip =
			disc(m, "Drip", x + ox, y + oy, zd, b.DripR, b.DripLen, with(b.Finish), { Transparency = b.Transparency })
		beads[#beads + 1] = drip
		local br = b.DripR * b.DripBeadR
		beads[#beads + 1] = ball(m, "Bead", x + ox, y + oy, zd, br, with(b.Finish), { Transparency = b.Transparency })
	end
	return beads
end

-- ----------------------------------------------------------------------------------------- the soju bottle
-- A green soju bottle that sweats: a slim body of glass with the soju opaque inside it, a long smooth shoulder
-- (stacked discs on an S curve) into a long neck, a ribbed screw cap, a label with a green band at each end, and a few
-- irregular condensation beads (near-transparent, on the glass) with two drip trails. Returns .beads.
function FoodDrinks.sojuBottle(parent: Instance, x: number, y: number, z: number, yaw: number, options: any?): any
	local opts: any = options or {}
	local V, P, D = S.V, S.P, S.D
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
	local lq = liquid(m, PART.Liquid, x, y, zb, v.R - v.Wall, (zBody - zb) * v.Fill, fin("SojuLiquid"))
	-- the shoulder: discs stepping in along a smoothstep from the body's radius to the neck's foot
	local footR = v.NeckR * (1 + v.NeckFlare)
	local zs = zBody
	for k = 1, v.ShoulderSteps do
		local t = (k - 0.5) / v.ShoulderSteps
		zs = disc(
			m,
			"Shoulder",
			x,
			y,
			zs,
			v.R + (footR - v.R) * t * t * (3 - 2 * t),
			v.ShoulderShare * v.H / v.ShoulderSteps,
			glass
		)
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
		block(
			m,
			"CapRib",
			x + rr * math.cos(a),
			y + rr * math.sin(a),
			zNeck + v.CapH * v.CapRibLow,
			v.CapRibT,
			2 * math.pi * capR / v.CapRibs / 2,
			v.CapH * v.CapRibH,
			math.deg(a),
			capFin
		)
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
	local beads = sweat(m, x, y, v.R, { { zb + b.Margin, l0 - b.Margin }, { l1 + b.Margin, zBody - b.Margin } }, rng)
	seal(m, x, y, z, yaw)
	return { model = m, z = zTop, beads = beads, liquid = lq }
end

-- ----------------------------------------------------------------------------------------- the brown bottle
-- The brown bottle a beer order brings (item 43): brown glass with the beer opaque inside it, a short round shoulder
-- (stacked discs on an S curve) into a long neck narrowing to a bead, a crimped crown cap, a cream label banded in brass
-- with a dark name strip front and back, a brass foil band round the neck, and the soju bottle's condensation. Returns
-- .beads and .liquid; opts.seed places the beads, opts.fill (default 1) its level.
function FoodDrinks.brownBottle(parent: Instance, x: number, y: number, z: number, yaw: number, opts: any?): any
	local V, P, D = S.V, S.P, S.D
	local v, b = V.BrownBottle, V.Bead
	local m = newModel(parent, "BrownBottle", x, y, z, yaw)
	local glass = P.BrownGlass
	local rng = Random.new(if opts ~= nil and opts.seed ~= nil then opts.seed else 1)
	local zb = z + v.BaseT
	local zBody = z + v.BodyShare * v.H
	local zTop = z + v.H
	disc(m, "Base", x, y, z, v.R, v.BaseT, glass, { Transparency = v.BaseTransparency })
	disc(m, "Body", x, y, zb, v.R, zBody - zb, glass)
	local lq = liquid(m, PART.Liquid, x, y, zb, v.R - v.Wall, (zBody - zb) * v.Fill, fin("Beer"))
	-- the shoulder: discs stepping in along a smoothstep from the body's radius to the neck's foot
	local neckR = v.R * v.NeckR
	local footR = neckR * (1 + v.NeckFlare)
	local zs = zBody
	for k = 1, v.ShoulderSteps do
		local t = (k - 0.5) / v.ShoulderSteps
		local r = v.R + (footR - v.R) * t * t * (3 - 2 * t)
		zs = disc(m, "Shoulder", x, y, zs, r, v.ShoulderShare * v.H / v.ShoulderSteps, glass)
	end
	-- the neck, widest at its foot, up to the bead under the cap; the foil wraps the widest neck disc it overlaps
	local zNeck = zTop - v.CapH
	local neckH = (zNeck - v.LipH - zs) / v.NeckSteps
	local n0, n1 = z + v.NeckFrom * v.H, z + v.NeckTo * v.H
	local foilR = 0
	for k = 1, v.NeckSteps do
		local r = footR + (neckR - footR) * (k - 1) / (v.NeckSteps - 1)
		if zs < n1 and zs + neckH > n0 then
			foilR = math.max(foilR, r)
		end
		zs = disc(m, "Neck", x, y, zs, r, neckH, glass)
	end
	disc(m, "Lip", x, y, zNeck - v.LipH, neckR + v.LipR, v.LipH, glass)
	-- the crown cap: a disc and its crimped skirt of flutes
	local capR = neckR * (1 + v.CapR)
	local capFin = fin("CrownCap")
	disc(m, "Cap", x, y, zNeck, capR, v.CapH, capFin)
	for k = 0, v.Crimps - 1 do
		local a = 2 * math.pi * k / v.Crimps
		local rr = capR + v.CrimpT / 2
		local cx, cy = x + rr * math.cos(a), y + rr * math.sin(a)
		block(m, "Crimp", cx, cy, zNeck, v.CrimpT, math.pi * capR / v.Crimps, v.CapH * v.CrimpH, math.deg(a), capFin)
	end
	-- the label with a brass band at each end and a dark name strip front and back
	local l0, l1 = z + v.LabelFrom * v.H, z + v.LabelTo * v.H
	local lr = v.R + v.LabelProud
	disc(m, "Label", x, y, l0, lr, l1 - l0, fin("Ceramic"))
	disc(m, "LabelBandLow", x, y, l0, lr + D.COPLANAR_SET, v.BandH, fin("Brass"))
	disc(m, "LabelBandHigh", x, y, l1 - v.BandH, lr + D.COPLANAR_SET, v.BandH, fin("Brass"))
	for _, s in { 0, 180 } do
		local ox, oy = rot(lr + v.TextT / 2, 0, yaw + s)
		block(m, "LabelName", x + ox, y + oy, (l0 + l1) / 2 - v.TextH / 2, v.TextT, v.TextW, v.TextH, yaw + s, P.Hood)
	end
	-- the foil round the neck
	disc(m, "NeckFoil", x, y, n0, foilR + v.NeckProud, n1 - n0, fin("Brass"))
	-- condensation below the label and between the label and the shoulder
	local beads = sweat(m, x, y, v.R, { { zb + b.Margin, l0 - b.Margin }, { l1 + b.Margin, zBody - b.Margin } }, rng)
	seal(m, x, y, z, yaw)
	FoodDrinks.setFill(m, fillOf(opts))
	return { model = m, z = zTop, beads = beads, liquid = lq }
end

-- ----------------------------------------------------------------------------------------- a spill
-- A spill (item 43: a pour held past full, until a server wipes it; Kit.Food.Pour.SpillRecipe): a thin wet puddle of
-- Blobs overlapping discs round (x, y), each a hair above the last so none share a face, and a few loose drops past its
-- edge, at random from opts.seed.
function FoodDrinks.spill(parent: Instance, x: number, y: number, z: number, yaw: number, opts: any?): any
	local v, D = S.V.Spill, S.D
	local m = newModel(parent, Kit.Food.Pour.SpillRecipe, x, y, z, yaw)
	local wet = fin("Spill")
	local rng = Random.new(if opts ~= nil and opts.seed ~= nil then opts.seed else 1)
	local function between(range: { number }): number
		return range[1] + rng:NextNumber() * (range[2] - range[1])
	end
	local top = z
	for i = 1, v.Blobs do
		local ox, oy = rot(v.R * v.Spread * rng:NextNumber(), 0, rng:NextNumber() * 360)
		top = disc(m, "Puddle", x + ox, y + oy, z + (i - 1) * D.COPLANAR_SET, v.R * between(v.BlobR), v.T, wet)
	end
	for _ = 1, v.Drops do
		local ox, oy = rot(v.R * between(v.DropOut), 0, rng:NextNumber() * 360)
		disc(m, "Drop", x + ox, y + oy, z, between(v.DropR), v.T, wet)
	end
	seal(m, x, y, z, yaw)
	return { model = m, z = top }
end

-- ----------------------------------------------------------------------------------------- the water bottle
-- The steel water bottle (item 43: one on every table, poured like any bottle; a server replaces it when it empties): a
-- slim brushed-steel body on a thin floor, a short shoulder stepping in to a wide neck, a darker cap and two thin darker
-- bands. The water inside is unseen; its Liquid carries the bottle's fill (setFill). Returns .liquid.
function FoodDrinks.waterBottle(parent: Instance, x: number, y: number, z: number, yaw: number, opts: any?): any
	local v = S.V.WaterBottle
	local m = newModel(parent, "WaterBottle", x, y, z, yaw)
	local steel, dark = fin("Steel"), fin("SteelCap")
	local zb = z + v.BaseT
	local zBody = z + v.BodyShare * v.H
	local zTop = z + v.H
	disc(m, "Base", x, y, z, v.R, v.BaseT, steel)
	disc(m, "Body", x, y, zb, v.R, zBody - zb, steel)
	local lq = liquid(m, PART.Liquid, x, y, zb, v.R - v.Wall, (zBody - zb) * v.Fill, fin("Water"))
	local neckR = v.R * v.NeckR
	local zs = zBody
	for k = 1, v.ShoulderSteps do
		local t = (k - 0.5) / v.ShoulderSteps
		zs = disc(
			m,
			"Shoulder",
			x,
			y,
			zs,
			v.R + (neckR - v.R) * t * t * (3 - 2 * t),
			v.ShoulderShare * v.H / v.ShoulderSteps,
			steel
		)
	end
	local zNeck = zTop - v.CapH
	disc(m, "Neck", x, y, zs, neckR, zNeck - zs, steel)
	disc(m, "Cap", x, y, zNeck, neckR * (1 + v.CapR), v.CapH, dark)
	for _, at in v.Bands do
		disc(m, "Band", x, y, z + at * v.H, v.R + v.BandProud, v.BandH, dark)
	end
	seal(m, x, y, z, yaw)
	FoodDrinks.setFill(m, fillOf(opts))
	return { model = m, z = zTop, liquid = lq }
end

return FoodDrinks
