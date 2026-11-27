--!strict
-- The food models' drinks (FoodModels' split, brief 31 6b3-F): the soju shot glass, the beer glass, the soju, brown and
-- water bottles, the vessel each other drink comes in (brief 72 item 18), and setFill, which fills any of them.
-- FoodModels re-exports every function here.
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
--   FoodDrinks.highballGlass / tallGlass / rocksGlass / coupe / stemGlass / brassBowl / teaCup(parent, x, y, z, yaw, opts?)
--                                                            the poured drinks' glasses and the bowl and cup a kettle and a
--                                                            teapot pour into: opts.fill (default 1), opts.drink (the menu
--                                                            item it holds: its liquid's finish, its ice or glow stick)
--   FoodDrinks.brassKettle / teapot(parent, x, y, z, yaw, opts?)   a pourer, its drink unseen in the body; .liquid;
--                                                            opts.fill (default 1), opts.drink
--   FoodDrinks.VESSEL                                        the vessels' recipe and model names (Kit.Food.Table.Vessel)
--   FoodDrinks.vesselFootprint(kind) -> number?              the radius a vessel takes on the table top; nil for any
--                                                            other kind
--
-- Every vessel is built from Kit.Food.Models' values (Highball, Tall, Rocks, Coupe, Stem, Bowl, Cup, Kettle, Teapot) and
-- carries a direct-child Liquid with RelCF and FullH, so setFill and the stage details work as on the shot glass. A
-- glass's ice and glow stick are plain parts that setFill leaves in place: it forces a rider's transparency.
-- ModuleScript at ReplicatedStorage.DalbitFood.FoodDrinks. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FoodDrinks.luau in the project folder.
local K = require("./FoodModelKit")

local Kit = K.Kit
local S = K.state
local ATTR, PART = K.ATTR, K.PART
local props, newModel, seal, rot, disc, block, ball, ring, with, fin, liquid, rides =
	K.props, K.newModel, K.seal, K.rot, K.disc, K.block, K.ball, K.ring, K.with, K.fin, K.liquid, K.rides

local FoodDrinks = {}

local VESSEL = Kit.Food.Table.Vessel
FoodDrinks.VESSEL = VESSEL

-- a glass's fill from its opts: opts.fill, else full
local function fillOf(opts: any?): number
	if opts ~= nil and opts.fill ~= nil then
		return opts.fill
	end
	return 1
end

-- ----------------------------------------------------------------------------------------- glasses
-- the part's own turn about its RelCF pose (pivot * rel): none on a parts liquid; a mesh's import turn (FoodMeshes.Turn)
-- on a meshed one, whose RelCF is its pose in the item's frame
local function ownTurn(p: BasePart, at: CFrame): CFrame
	local own = at:ToObjectSpace(p.CFrame)
	return own - own.Position
end

-- Fill a glass or bottle model (a part named Liquid, and optionally parts that ride on it, such as Foam) to
-- `fraction` (0 empty to 1 full). Each part steps in its RelCF pose's frame (the level along its X) and keeps its own
-- turn about that pose.
function FoodDrinks.setFill(model: Model, fraction: number)
	local fill = model:FindFirstChild(PART.Liquid)
	assert(fill ~= nil and fill:IsA("BasePart"), "FoodDrinks.setFill: no Liquid part")
	local relFull, h0 = fill:GetAttribute(ATTR.RelCF), fill:GetAttribute(ATTR.FullH)
	assert(typeof(relFull) == "CFrame" and type(h0) == "number", "FoodDrinks.setFill: the Liquid has no RelCF or FullH")
	local pivot = model:GetPivot()
	local full = pivot * relFull
	local h = math.max(h0 * math.clamp(fraction, 0, 1), S.D.COPLANAR_SET)
	fill.Size = Vector3.new(h, fill.Size.Y, fill.Size.Z)
	fill.CFrame = full * CFrame.new(-(h0 - h) / 2, 0, 0) * ownTurn(fill, full)
	fill.Transparency = if fraction <= 0 then 1 else 0
	for _, p in model:GetChildren() do
		local rel = p:GetAttribute(ATTR.RelCF)
		if typeof(rel) == "CFrame" and p ~= fill and p:IsA("BasePart") then
			local at = pivot * rel
			p.CFrame = at * CFrame.new(-(h0 - h), 0, 0) * ownTurn(p, at)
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

-- ----------------------------------------------------------------------------------------- the vessels
-- a drink's liquid finish: the one named for the menu item it holds (opts.drink), else the vessel's own
local function liquidFinish(v: any, opts: any?): any
	local finishes = S.V.Finish
	local item = if opts ~= nil then opts.drink else nil
	return fin(if item ~= nil and finishes[item] ~= nil then item else v.Liquid.Finish)
end

-- a plan point in a frame (lx along the piece, ly across, lz up), as boxIn places
local function pointIn(frame: CFrame, lx: number, ly: number, lz: number): Vector3
	return frame * Vector3.new(lx, lz, -ly)
end

-- the share of a way's length that is vertical past which it counts as standing straight up
local STRAIGHT_UP = 0.99

-- a frame lying from a to b with its X along the way (the part axis of a cylinder or the length of a slab)
local function alongFrame(a: Vector3, b: Vector3): CFrame
	-- a way that stands straight up has no side to turn from, so it turns from the X axis instead
	local up = if math.abs((b - a).Unit.Y) > STRAIGHT_UP then Vector3.xAxis else Vector3.yAxis
	return CFrame.lookAt((a + b) * 0.5, b, up) * CFrame.Angles(0, math.pi / 2, 0)
end

-- a round rod from a to b
local function rod(m: Instance, name: string, a: Vector3, b: Vector3, r: number, finish: any): BasePart
	return K.coin(m, name, alongFrame(a, b), (b - a).Magnitude, r, finish)
end

-- a flat slab from a to b: its length along the way, `thick` across it in the plane that holds the way and up, `width`
-- out of that plane
local function slab(m: Instance, name: string, a: Vector3, b: Vector3, thick: number, width: number, finish: any)
	local p = Kit.boxAt(m, name, 0, 0, 0, (b - a).Magnitude + thick * 0.4, width, thick, 0, finish, props())
	p.CFrame = alongFrame(a, b)
	return p
end

-- a straight glass's ice and glow stick: standing parts that setFill leaves where they are
local function iceIn(m: Model, v: any, x: number, y: number, z: number, yaw: number, opts: any?)
	local ice = fin("Ice")
	local zb = z + v.BaseT
	for _, c in v.Ice or {} do
		local ox, oy = rot(c[1], c[2], yaw)
		block(m, "Ice", x + ox, y + oy, zb + c[3], c[4], c[4], c[4], yaw + c[5], ice)
	end
	local cr = v.Crescent
	if cr ~= nil then
		local frame = K.frame(x, y, z, yaw)
		local last: Vector3? = nil
		for k = 0, cr.Steps do
			local a = math.rad(-cr.Half + 2 * cr.Half * k / cr.Steps)
			local at = pointIn(frame, cr.R * math.sin(a), 0, v.BaseT + cr.Z + cr.R * (1 - math.cos(a)))
			if last ~= nil then
				slab(m, "Ice", last, at, cr.T, cr.W, ice)
			end
			last = at
		end
	end
	local st = v.Stick
	if st ~= nil and opts ~= nil and opts.drink == st.Item then
		local frame = K.frame(x, y, z, yaw)
		rod(
			m,
			"GlowStick",
			pointIn(frame, 0, 0, v.BaseT + st.Z),
			pointIn(frame, st.Lean, 0, v.H + st.Over),
			st.R,
			fin("GlowStick")
		)
	end
end

-- A straight glass of Kit.Food.Models' v: a thick base, a hollow wall in tiers under a rolled rim, the drink inside it (its
-- radius under the narrowest tier's wall) and the ice or glow stick standing in it.
local function straightGlass(
	v: any,
	name: string,
	parent: Instance,
	x: number,
	y: number,
	z: number,
	yaw: number,
	opts: any?
): any
	local m = newModel(parent, name, x, y, z, yaw)
	local glass = fin("Glass")
	local tierH = (v.H - v.BaseT) / #v.Taper
	disc(m, "Base", x, y, z, v.R * v.Taper[1], v.BaseT, glass, { Transparency = v.BaseTransparency })
	for i, share in v.Taper do
		ring(m, "Body", x, y, z + v.BaseT + (i - 1) * tierH, v.R * share, tierH, v.Wall, v.LipN, glass)
	end
	ring(m, "Lip", x, y, z + v.H - v.LipH, v.R + v.LipR, v.LipH, v.LipT, v.LipN, glass)
	local inner = v.R * v.Taper[1] - v.Wall - v.Gap
	liquid(m, PART.Liquid, x, y, z + v.BaseT, inner, (v.H - v.BaseT) * v.Fill, liquidFinish(v, opts))
	iceIn(m, v, x, y, z, yaw, opts)
	seal(m, x, y, z, yaw)
	FoodDrinks.setFill(m, fillOf(opts))
	return { model = m, z = z + v.H }
end

function FoodDrinks.highballGlass(parent: Instance, x: number, y: number, z: number, yaw: number, opts: any?): any
	return straightGlass(S.V.Highball, VESSEL.HighballGlass, parent, x, y, z, yaw, opts)
end

function FoodDrinks.tallGlass(parent: Instance, x: number, y: number, z: number, yaw: number, opts: any?): any
	return straightGlass(S.V.Tall, VESSEL.TallGlass, parent, x, y, z, yaw, opts)
end

function FoodDrinks.rocksGlass(parent: Instance, x: number, y: number, z: number, yaw: number, opts: any?): any
	return straightGlass(S.V.Rocks, VESSEL.RocksGlass, parent, x, y, z, yaw, opts)
end

-- slice k's radius of a bowl (Kit.Food.Models' Coupe: Bowl.Curve and Bowl.Base)
local function bowlRadius(v: any, k: number): number
	local b = v.Bowl
	local t = (k - 0.5) / b.Steps
	return v.R * (b.Base + (1 - b.Base) * (1 - (1 - t) ^ b.Curve) ^ (1 / b.Curve))
end

-- A stemmed vessel of Kit.Food.Models' v in `ware`: a foot, a stem, a solid floor under an opaque bowl, and the bowl's
-- slices (the top Open of them a hollow wall, the rest solid) under a rolled rim. The drink is one cylinder standing on the
-- first slice wide enough to hold it.
local function stemmedVessel(
	v: any,
	name: string,
	ware: any,
	parent: Instance,
	x: number,
	y: number,
	z: number,
	yaw: number,
	opts: any?
): any
	local b = v.Bowl
	local m = newModel(parent, name, x, y, z, yaw)
	local zs = disc(m, "Foot", x, y, z, v.Foot.R, v.Foot.T, ware, { Transparency = v.FootTransparency })
	if v.Stem.H > 0 then
		zs = disc(m, "Stem", x, y, zs, v.Stem.R, v.Stem.H, ware)
	end
	if b.Floor > 0 then
		zs = disc(m, "Floor", x, y, zs, bowlRadius(v, 1), b.Floor, ware)
	end
	local stepH = b.H / b.Steps
	local liquidR = v.R * v.Liquid.R
	local liquidZ: number? = nil
	for k = 1, b.Steps do
		local r, zk = bowlRadius(v, k), zs + (k - 1) * stepH
		if k > b.Steps - b.Open then
			ring(m, "Bowl", x, y, zk, r, stepH, v.Wall, v.LipN, ware)
		else
			disc(m, "Bowl", x, y, zk, r, stepH, ware)
		end
		if liquidZ == nil and r - v.Wall - v.Gap >= liquidR then
			liquidZ = zk
		end
	end
	assert(liquidZ ~= nil, "FoodDrinks: no slice of the " .. name .. "'s bowl is wide enough for its drink")
	ring(m, "Lip", x, y, zs + b.H - v.LipH, v.R + v.LipR, v.LipH, v.LipT, v.LipN, ware)
	liquid(m, PART.Liquid, x, y, liquidZ, liquidR, zs + b.H * v.Liquid.Top - liquidZ, liquidFinish(v, opts))
	seal(m, x, y, z, yaw)
	FoodDrinks.setFill(m, fillOf(opts))
	return { model = m, z = zs + b.H }
end

function FoodDrinks.coupe(parent: Instance, x: number, y: number, z: number, yaw: number, opts: any?): any
	return stemmedVessel(S.V.Coupe, VESSEL.Coupe, fin("Glass"), parent, x, y, z, yaw, opts)
end

function FoodDrinks.stemGlass(parent: Instance, x: number, y: number, z: number, yaw: number, opts: any?): any
	return stemmedVessel(S.V.Stem, VESSEL.StemGlass, fin("Glass"), parent, x, y, z, yaw, opts)
end

function FoodDrinks.brassBowl(parent: Instance, x: number, y: number, z: number, yaw: number, opts: any?): any
	return stemmedVessel(S.V.Bowl, VESSEL.BrassBowl, fin("Brass"), parent, x, y, z, yaw, opts)
end

function FoodDrinks.teaCup(parent: Instance, x: number, y: number, z: number, yaw: number, opts: any?): any
	return stemmedVessel(S.V.Cup, VESSEL.TeaCup, fin("TeaCeramic"), parent, x, y, z, yaw, opts)
end

-- The body radius of a pourer at height `up` over its foot's top (the slice it lies in)
local function bodyRadius(v: any, up: number): number
	local i = math.clamp(math.floor(up / (v.BodyH / #v.Profile)) + 1, 1, #v.Profile)
	return v.R * v.Profile[i]
end

-- A pourer of Kit.Food.Models' v in `ware`: a foot and a solid body of stacked slices (the drink in it unseen, its Liquid
-- the fill setFill moves), a lid with its dome and knob, and the spout; `handle` adds the one the pourer has.
local function pourer(
	v: any,
	name: string,
	ware: any,
	handle: (m: Model, v: any, x: number, y: number, z: number, yaw: number) -> (),
	parent: Instance,
	x: number,
	y: number,
	z: number,
	yaw: number,
	opts: any?
): any
	local m = newModel(parent, name, x, y, z, yaw)
	local zb = disc(m, "Foot", x, y, z, v.R * v.FootR, v.FootT, ware)
	local stepH = v.BodyH / #v.Profile
	local zTop = zb
	local narrowest = math.huge
	for i, share in v.Profile do
		zTop = disc(m, "Body", x, y, zb + (i - 1) * stepH, v.R * share, stepH, ware)
		narrowest = math.min(narrowest, v.R * share)
	end
	local lq = liquid(m, PART.Liquid, x, y, zb, narrowest - v.Wall, v.BodyH * v.Fill, liquidFinish(v, opts))
	local lid = v.Lid
	zTop = disc(m, "Lid", x, y, zTop, lid.R, lid.T, ware)
	zTop = disc(m, "LidDome", x, y, zTop, lid.Dome.R, lid.Dome.T, ware)
	ball(m, "Knob", x, y, zTop + lid.Knob * 0.5, lid.Knob, ware)
	local frame = K.frame(x, y, z, yaw)
	local sp = v.Spout
	rod(m, "Spout", pointIn(frame, sp.In, 0, sp.Z0), pointIn(frame, sp.Out, 0, sp.Z1), sp.R, ware)
	handle(m, v, x, y, z, yaw)
	seal(m, x, y, z, yaw)
	FoodDrinks.setFill(m, fillOf(opts))
	return { model = m, z = zTop + lid.Knob * 1.5, liquid = lq }
end

-- the kettle's bail: a lug on each side of the belly and an arc over the lid between them
local function bail(m: Model, v: any, x: number, y: number, z: number, yaw: number)
	local h = v.Handle
	local frame = K.frame(x, y, z, yaw)
	local reach = bodyRadius(v, h.Z - v.FootT) + h.Lug
	local last: Vector3? = nil
	for k = 0, h.Steps do
		local a = math.pi * k / h.Steps
		local at = pointIn(frame, 0, reach * math.cos(a), h.Z + h.Rise * math.sin(a))
		if last ~= nil then
			rod(m, "Handle", last, at, h.Rod, fin("Brass"))
		end
		last = at
	end
	for _, side in { -1, 1 } do
		local ox, oy = rot(0, side * reach, yaw)
		ball(m, "Lug", x + ox, y + oy, z + h.Z, h.Lug, fin("Brass"))
	end
end

-- the teapot's loop handle on the side away from the spout
local function loop(m: Model, v: any, x: number, y: number, z: number, yaw: number)
	local h = v.Handle
	local frame = K.frame(x, y, z, yaw)
	local mid, half = (h.Z0 + h.Z1) / 2, (h.Z1 - h.Z0) / 2
	local last: Vector3? = nil
	for k = 0, h.Steps do
		local a = math.rad(-90 + 180 * k / h.Steps)
		local at = pointIn(frame, -(h.In + (h.Out - h.In) * math.cos(a)), 0, mid + half * math.sin(a))
		if last ~= nil then
			rod(m, "Handle", last, at, h.Rod, fin("TeaCeramic"))
		end
		last = at
	end
end

function FoodDrinks.brassKettle(parent: Instance, x: number, y: number, z: number, yaw: number, opts: any?): any
	return pourer(S.V.Kettle, VESSEL.BrassKettle, fin("Brass"), bail, parent, x, y, z, yaw, opts)
end

function FoodDrinks.teapot(parent: Instance, x: number, y: number, z: number, yaw: number, opts: any?): any
	return pourer(S.V.Teapot, VESSEL.Teapot, fin("TeaCeramic"), loop, parent, x, y, z, yaw, opts)
end

-- the radius a vessel takes on the table top, by its recipe name
function FoodDrinks.vesselFootprint(kind: string): number?
	local V = S.V
	if kind == VESSEL.HighballGlass then
		return V.Highball.R + V.Highball.LipR
	elseif kind == VESSEL.TallGlass then
		return V.Tall.R + V.Tall.LipR
	elseif kind == VESSEL.RocksGlass then
		return V.Rocks.R + V.Rocks.LipR
	elseif kind == VESSEL.Coupe then
		return math.max(V.Coupe.Foot.R, V.Coupe.R + V.Coupe.LipR)
	elseif kind == VESSEL.StemGlass then
		return math.max(V.Stem.Foot.R, V.Stem.R + V.Stem.LipR)
	elseif kind == VESSEL.BrassBowl then
		return math.max(V.Bowl.Foot.R, V.Bowl.R + V.Bowl.LipR)
	elseif kind == VESSEL.TeaCup then
		return math.max(V.Cup.Foot.R, V.Cup.R + V.Cup.LipR)
	elseif kind == VESSEL.BrassKettle then
		return math.max(V.Kettle.R, V.Kettle.Spout.Out + V.Kettle.Spout.R)
	elseif kind == VESSEL.Teapot then
		local v = V.Teapot
		return math.max(v.R, v.Spout.Out + v.Spout.R, v.Handle.Out + v.Handle.Rod)
	end
	return nil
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
