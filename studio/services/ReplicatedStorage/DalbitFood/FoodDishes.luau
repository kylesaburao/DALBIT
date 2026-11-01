--!strict
-- The food models' plates and dishes (FoodModels' split, brief 31 6b3-F): the ceramic plate, the grey stone meat
-- plate and its layout, the banchan dish with its piled food and levels. FoodModels re-exports every function here.
--
--   FoodDishes.plate(parent, x, y, z, yaw)                        .well, the inner disc's top
--   FoodDishes.plateSize(cutKind, n), platePieceAt(cutKind, n, i), plateTop()   the stone plate's layout
--   FoodDishes.meatPlate(parent, x, y, z, yaw, cutKind, n, opts?) .pieces (FoodMeat.meat), .length, .width
--   FoodDishes.banchan(parent, x, y, z, yaw, food, opts?)         a dish of `food` (a Kit.Finish.Banchan entry), full
--   FoodDishes.setLevel(model, stage, step?)                      shows a model's contents at "full", "half", "little"
--                                                                 or "empty"; `step` (FoodActRules.stepAt: a shared
--                                                                 dish's share left) steps it within the stage
--   FoodDishes.piece(parent, x, y, z, yaw, food, kind, name, opts?)   one pile piece of `kind` on its own (a laid morsel)
--   FoodDishes.wellTop()                                          the plate's well over its foot: where food on it stands
-- ModuleScript at ReplicatedStorage.DalbitFood.FoodDishes. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FoodDishes.luau in the project folder.
local K = require("./FoodModelKit")
local FoodMeat = require("./FoodMeat")

local Kit = K.Kit
local S = K.state
local ATTR, PART = K.ATTR, K.PART
local props, newModel, seal, rot, disc, block, ball, boxIn, ring, with, fin, keep =
	K.props, K.newModel, K.seal, K.rot, K.disc, K.block, K.ball, K.boxIn, K.ring, K.with, K.fin, K.keep

local FoodDishes = {}

-- a built model: its Model and its top
export type Built = { model: Model, z: number }

-- ----------------------------------------------------------------------------------------- plates
-- A round ceramic plate: a foot ring, the well with a stepped inner disc, and a raised rim with a rolled bead on its
-- outer edge. Returns the inner disc's top as .well.
function FoodDishes.plate(parent: Instance, x: number, y: number, z: number, yaw: number, _opts: any?): any
	local v = S.V.Plate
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
-- pieces are returned for the grill's client to recolour. opts as FoodMeat.meat's (class, seed, glaze).
-- The stone plate's length and width for n pieces of `cutKind` in rows of StonePlate.Cols.
function FoodDishes.plateSize(cutKind: string, n: number): (number, number)
	local V = S.V
	local v, cut = V.StonePlate, V.Cuts[cutKind]
	local rows = math.ceil(n / v.Cols)
	return v.Cols * cut.L + (v.Cols - 1) * v.Gap + 2 * v.Margin, rows * cut.W + (rows - 1) * v.Gap + 2 * v.Margin
end

-- Piece i's place on a stone plate of n: its offset along the plate and across it (before the plate's yaw).
function FoodDishes.platePieceAt(cutKind: string, n: number, i: number): (number, number)
	local V = S.V
	local v, cut = V.StonePlate, V.Cuts[cutKind]
	local rows = math.ceil(n / v.Cols)
	local col, row = (i - 1) % v.Cols, math.floor((i - 1) / v.Cols)
	return (col - (v.Cols - 1) / 2) * (cut.L + v.Gap), (row - (rows - 1) / 2) * (cut.W + v.Gap)
end

-- The stone plate's top (its slab and inset) over its foot.
function FoodDishes.plateTop(): number
	local v = S.V.StonePlate
	return v.T + v.TopT
end

function FoodDishes.meatPlate(
	parent: Instance,
	x: number,
	y: number,
	z: number,
	yaw: number,
	cutKind: string,
	n: number,
	options: any?
): any
	local opts: any = options or {}
	local v = S.V.StonePlate
	local L, W = FoodDishes.plateSize(cutKind, n)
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
		local dx, dy = FoodDishes.platePieceAt(cutKind, n, i)
		local ox, oy = rot(dx, dy, yaw)
		local jitter = (rng:NextNumber() - 0.5) * 2 * v.Yaw
		local o = table.clone(opts)
		o.seed = (opts.seed or 1) + i
		o.name = PART.Piece .. i
		o.sear = false -- raw: no bars have touched it yet
		local p = FoodMeat.meat(m, x + ox, y + oy, zt, yaw + jitter, cutKind, o)
		table.insert(pieces, p)
	end
	seal(m, x, y, z, yaw)
	return { model = m, z = zt, pieces = pieces, length = L, width = W }
end

-- ----------------------------------------------------------------------------------------- banchan dishes
-- The piece builders: each places one piece standing on pz at plan (px, py), its parts carrying Keep k (the last level
-- at which they show: 1 full, 2 half, 3 little). ctx: pc (the kind's sizes), food (the Banchan entry), tone(step),
-- jit() (a random tone step), rng, zBase (the dish's lining top), x, y and ri (the dish's middle and inner radius).
local PIECES: { [string]: (ctx: any, px: number, py: number, pz: number, k: number) -> () } = {}

-- kimchi: a leaf piece with a pale rib and a curled far end
function PIECES.leaf(ctx: any, px: number, py: number, pz: number, k: number)
	local c, rng = ctx.pc, ctx.rng
	local finish = with(ctx.food, ctx.tone(ctx.jit()))
	local frame = CFrame.new(Kit.world(px, py, pz + c.T / 2))
		* Kit.yaw(rng:NextNumber() * 360)
		* CFrame.Angles(math.rad((rng:NextNumber() - 0.5) * 2 * c.Roll), 0, 0)
	keep(boxIn(ctx.m, "Food", frame, 0, 0, 0, c.L, c.W, c.T, 0, finish), k)
	keep(
		boxIn(
			ctx.m,
			"FoodRib",
			frame,
			c.L * c.RibAt,
			0,
			c.T / 2 + c.RibT / 2,
			c.L * c.RibLen,
			c.Rib,
			c.RibT,
			0,
			fin("LeafStem")
		),
		k
	)
	local curl = c.L * c.Turn
	local frame2 = frame * CFrame.new(c.L / 2 - curl, c.T / 2, 0) * CFrame.Angles(0, 0, math.rad(c.Curl))
	keep(
		boxIn(
			ctx.m,
			"FoodCurl",
			frame2,
			curl / 2,
			0,
			c.T / 2,
			curl,
			c.W * c.CurlW,
			c.T,
			0,
			with(ctx.food, ctx.tone(ctx.jit() + c.CurlStep))
		),
		k
	)
end

-- bean sprouts: a pale stem of two tubes with a bend between, lying up off the dish, a yellow head at its high end
function PIECES.sprout(ctx: any, px: number, py: number, pz: number, k: number)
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
	-- a noodle (OwnFood) takes the dish's food and has no head
	local stem = if c.OwnFood == true then ctx.food else fin("Sprout")
	local finish = with(stem, Kit.tone(stem[2], ctx.jit()))
	keep(Kit.tube(ctx.m, "Food", ox, oy, z0, ox + ex, oy + ey, z0 + ez, c.R, finish, props()), k)
	keep(Kit.tube(ctx.m, "Food", ox + ex, oy + ey, z0 + ez, ox + tx, oy + ty, z0 + tz, c.R, finish, props()), k)
	if c.Head ~= nil then
		local head = fin("SproutHead")
		keep(ball(ctx.m, "FoodHead", ox + tx, oy + ty, z0 + tz, c.Head, with(head, Kit.tone(head[2], c.HeadStep))), k)
	end
end
-- noodles (a plated dish's): a sprout's two-tube strand in the dish's food, with no head
PIECES.noodle = PIECES.sprout

-- spinach: a loose low heap of wilted leaves and stems, glossy with sesame oil, a few sesame seeds. A cluster is a
-- leaf with a wilted tip curled off it, a second leaf, a thin stem and a seed on the first leaf; the heap's height is
-- pressed down by Squash.
function PIECES.heap(ctx: any, px: number, py: number, pz: number, k: number)
	local c, rng = ctx.pc, ctx.rng
	local function between(range: { number }): number
		return range[1] + (range[2] - range[1]) * rng:NextNumber()
	end
	-- a spot near the cluster, pulled in so a piece of length `len` stays within the dish's lining
	local function spot(len: number): (number, number)
		local a, rr = rng:NextNumber() * 2 * math.pi, rng:NextNumber() * c.Spread * c.R
		local x, y = px + rr * math.cos(a) - ctx.x, py + rr * math.sin(a) - ctx.y
		local d, limit = math.sqrt(x * x + y * y), ctx.ri - len * c.Fit
		local pull = d > limit and limit / d or 1
		return ctx.x + x * pull, ctx.y + y * pull
	end
	local z = ctx.zBase + (pz - ctx.zBase) * c.Squash
	local spinach = fin("Spinach")
	local function leafFinish(step: number): any
		return with(spinach, Kit.tone(spinach[2], step + ctx.jit()))
	end
	-- a leaf lying at a spot, turned and tipped, its frame returned with its length and width
	local function leaf(len: number, w: number): CFrame
		local x, y = spot(len)
		local pitch, roll = (rng:NextNumber() - 0.5) * 2 * c.Tilt, (rng:NextNumber() - 0.5) * 2 * c.Tilt
		local lift = len / 2 * math.sin(math.rad(math.abs(pitch))) + w / 2 * math.sin(math.rad(math.abs(roll)))
		return CFrame.new(Kit.world(x, y, z + c.T / 2 + lift))
			* Kit.yaw(rng:NextNumber() * 360)
			* CFrame.Angles(math.rad(roll), 0, math.rad(pitch))
	end
	local len, w = between(c.Blade), between(c.BladeW)
	local frame = leaf(len, w)
	keep(boxIn(ctx.m, "Food", frame, 0, 0, 0, len, w, c.T, 0, leafFinish(0)), k)
	-- the wilted tip: hinged at the blade's far end, turned off its line and curled up
	local tip = len * c.Tip
	local hinge = frame
		* CFrame.new(len / 2, 0, 0)
		* CFrame.Angles(0, math.rad((rng:NextNumber() - 0.5) * 2 * c.Turn), math.rad(between(c.Curl)))
	keep(boxIn(ctx.m, "Food", hinge, tip / 2, 0, 0, tip, w * c.TipW, c.T, 0, leafFinish(c.Stem.Step / 2)), k)
	local len2, w2 = between(c.Blade), between(c.BladeW)
	keep(boxIn(ctx.m, "Food", leaf(len2, w2), 0, 0, 0, len2, w2, c.T, 0, leafFinish(0)), k)
	local sv = c.Stem
	keep(boxIn(ctx.m, "Food", leaf(sv.L, sv.W), 0, 0, 0, sv.L, sv.W, sv.T, 0, leafFinish(sv.Step)), k)
	local sd = c.Seed
	local sx, sy = (rng:NextNumber() - 0.5) * (len - sd.L), (rng:NextNumber() - 0.5) * (w - sd.W)
	keep(
		boxIn(
			ctx.m,
			"FoodSeed",
			frame,
			sx,
			sy,
			c.T / 2 + sd.T / 2,
			sd.L,
			sd.W,
			sd.T,
			rng:NextNumber() * 180,
			fin("Sesame")
		),
		k
	)
end

-- radish or potato: a cube turned and tipped
function PIECES.cube(ctx: any, px: number, py: number, pz: number, k: number)
	local c, rng = ctx.pc, ctx.rng
	local s = c.S * (c.Size[1] + (c.Size[2] - c.Size[1]) * rng:NextNumber())
	local a, b = (rng:NextNumber() - 0.5) * 2 * c.Tilt, (rng:NextNumber() - 0.5) * 2 * c.Tilt
	local lift = s / 2 * (math.sin(math.rad(math.abs(a))) + math.sin(math.rad(math.abs(b))))
	local frame = CFrame.new(Kit.world(px, py, pz + s / 2 + lift))
		* Kit.yaw(rng:NextNumber() * 360)
		* CFrame.Angles(math.rad(a), 0, math.rad(b))
	keep(boxIn(ctx.m, "Food", frame, 0, 0, 0, s, s, s, 0, with(ctx.food, ctx.tone(ctx.jit()))), k)
end

-- A pile of food pieces in a dish with its floor at zFloor and inner radius ri; the parts carry Keep, the last level
-- at which they show (1 full, 2 half, 3 little): the heaped top, the half layer on a lining of juice, the last bits.
local function pile(m: Instance, x: number, y: number, zFloor: number, ri: number, food: any, kind: string, rng: any)
	local V, D = S.V, S.D
	local pv, pc = V.Pile, V.Pieces[kind]
	local counts = pv.Counts[kind]
	local function tone(step: number): Color3
		return Kit.tone(food[2], step)
	end
	local zBase = zFloor + pv.BaseH
	local ctx = {
		m = m,
		pc = pc,
		food = food,
		rng = rng,
		tone = tone,
		zBase = zBase,
		x = x,
		y = y,
		ri = ri,
		jit = function()
			return rng:NextInteger(-pv.Jitter, pv.Jitter)
		end,
	}
	local build = PIECES[kind]
	local function scatter(reach: number): (number, number, number)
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
		build(
			ctx,
			px,
			py,
			zBase + pc.H * pv.Rest + pv.Rise * (1 - rr / (pv.MoundReach * ri)) + rng:NextNumber() * pc.H * pv.Stack,
			1
		)
	end
	-- the last bits and the smear they leave, off the middle on one side
	local a = rng:NextNumber() * 2 * math.pi
	local sx, sy = x + pv.SmearAt * ri * math.cos(a), y + pv.SmearAt * ri * math.sin(a)
	local _, smear = disc(m, "Smear", sx, sy, zFloor, pv.SmearR * ri, D.COPLANAR_SET, liner)
	keep(smear, 3)
	for _ = 1, counts.Little do
		build(
			ctx,
			sx + (rng:NextNumber() - 0.5) * ri * pv.LittleSpread,
			sy + (rng:NextNumber() - 0.5) * ri * pv.LittleSpread,
			zFloor + D.COPLANAR_SET,
			3
		)
	end
end

-- whether part a shows before part b goes: the higher first (the top of a pile goes first), then by place, so every
-- client hides the same parts
local function goesFirst(a: BasePart, b: BasePart): boolean
	local pa, pb = a.Position, b.Position
	if pa.Y ~= pb.Y then
		return pa.Y > pb.Y
	elseif pa.X ~= pb.X then
		return pa.X < pb.X
	end
	return pa.Z < pb.Z
end

-- Show a model's contents at `stage` ("full", "half", "little" or "empty"): parts carrying Keep k form band k, shown
-- while the stage's index is at most k. `step` (the place on the stages' scale FoodActRules.stepAt gives a shared dish's
-- share left, from the stage's index to the next's) hides that much of the band being eaten, its top parts first.
function FoodDishes.setLevel(model: Instance, stage: string, step: number?)
	local idx = table.find(S.V.Levels, stage)
	assert(idx, "FoodDishes.setLevel: no stage " .. tostring(stage))
	local at = if step ~= nil then math.clamp(step, idx, idx + 1) else idx
	model:SetAttribute(ATTR.Level, stage)
	local bands: { [number]: { BasePart } } = {}
	for _, p in model:GetDescendants() do
		local k = p:GetAttribute(ATTR.Keep)
		if k ~= nil then
			-- keep() marks only parts, with their own transparency beside the index
			assert(
				p:IsA("BasePart") and type(k) == "number" and type(p:GetAttribute(ATTR.T0)) == "number",
				"FoodDishes.setLevel: a Keep without its part's T0"
			)
			local band = bands[k]
			if band == nil then
				band = {}
				bands[k] = band
			end
			table.insert(band, p)
		end
	end
	for k, parts in bands do
		local gone = math.clamp(math.floor((at - k) * #parts + 0.5), 0, #parts)
		if gone > 0 and gone < #parts then
			table.sort(parts, goesFirst)
		end
		for i, p in parts do
			p.Transparency = if i <= gone then 1 else p:GetAttribute(ATTR.T0) :: number
		end
	end
end

-- A round dish's body (a banchan dish's sizes `v`: R, H, FootR, FootH, FloorT, WallN, WallT, Lip): the foot ring, the
-- floor, the wall and the rolled lip that flares outward from the wall's inner face, in `finish`. Returns the floor's top
-- and the lip's top.
local function bowl(m: Instance, x: number, y: number, z: number, v: any, finish: any): (number, number)
	local zf = disc(m, "Foot", x, y, z, v.R * v.FootR, v.FootH, finish)
	local zfl = disc(m, "Floor", x, y, zf, v.R - v.WallT / 2, v.FloorT, finish)
	local zw = ring(m, "Wall", x, y, zfl, v.R, v.H - v.FootH - v.FloorT - v.Lip.H, v.WallT, v.WallN, finish)
	local zl = ring(m, "Lip", x, y, zw, v.R + v.Lip.T - v.WallT, v.Lip.H, v.Lip.T, v.WallN, finish)
	return zfl, zl
end

-- A small cream ceramic banchan dish (decision 40) with a flared rolled lip, holding `food` (a Kit.Finish.Banchan
-- entry), full; setLevel empties it. opts: seed, kind (a V.Pieces key; default by food).
function FoodDishes.banchan(
	parent: Instance,
	x: number,
	y: number,
	z: number,
	yaw: number,
	food: any,
	options: any?
): any
	local opts: any = options or {}
	local v = S.V.Banchan
	local m = newModel(parent, "Banchan", x, y, z, yaw)
	local zfl, zl = bowl(m, x, y, z, v, fin("Ceramic"))
	pile(m, x, y, zfl, v.R - v.WallT, food, opts.kind or v.Kind[food], Random.new(opts.seed or 1))
	seal(m, x, y, z, yaw)
	FoodDishes.setLevel(m, S.V.Levels[1])
	return { model = m, z = zl }
end

-- ----------------------------------------------------------------------------------------- for the composed dishes
-- What FoodSides (6b3-F's dishes) builds with: a dish's body, a pile of pieces, and a new kind of piece.
FoodDishes.bowl = bowl

-- A pile of `kind` pieces of `food` (a resolved finish) on a floor at zFloor of inner radius ri (the banchan dishes', a
-- plate's well): the heaped top, the half layer on a lining, the last bits, each part carrying Keep for setLevel. rng: a
-- Random, the pile's draw.
function FoodDishes.pile(
	m: Instance,
	x: number,
	y: number,
	zFloor: number,
	ri: number,
	food: any,
	kind: string,
	rng: any
)
	assert(S.V.Pieces[kind] ~= nil and PIECES[kind] ~= nil, "FoodDishes.pile: no pieces of kind " .. tostring(kind))
	pile(m, x, y, zFloor, ri, food, kind, rng)
end

-- One piece of `kind` (a V.Pieces key) of `food` (a resolved finish) standing on z at plan (x, y), in a Model `name` of
-- its own: a morsel off a dish laid by itself, drawn as the dish's pile draws its pieces. opts.seed. .z its top.
function FoodDishes.piece(
	parent: Instance,
	x: number,
	y: number,
	z: number,
	yaw: number,
	food: any,
	kind: string,
	name: string,
	options: any?
): Built
	local V = S.V
	local pv, pc, build = V.Pile, V.Pieces[kind], PIECES[kind]
	assert(pc ~= nil and build ~= nil, "FoodDishes.piece: no pieces of kind " .. tostring(kind))
	local opts: any = options or {}
	local rng = Random.new(if opts.seed ~= nil then opts.seed else 1)
	local m = newModel(parent, name, x, y, z, yaw)
	build({
		m = m,
		pc = pc,
		food = food,
		rng = rng,
		tone = function(step: number): Color3
			return Kit.tone(food[2], step)
		end,
		zBase = z,
		x = x,
		y = y,
		ri = math.huge, -- no dish round it: nothing pulls a piece in
		jit = function(): number
			return rng:NextInteger(-pv.Jitter, pv.Jitter)
		end,
	}, x, y, z, 1)
	seal(m, x, y, z, yaw)
	return { model = m, z = z + pc.H }
end

-- The height of the plate's stepped well over its foot (FoodDishes.plate's .well less its z): where food set on a plate
-- stands
function FoodDishes.wellTop(): number
	local v = S.V.Plate
	return v.FootH + v.WellT + v.StepH
end

-- Adds a kind of piece (its sizes Kit.Food.Models.Pieces[kind], its counts Pile.Counts[kind]): fn(ctx, px, py, pz, k)
-- builds one piece standing on pz at (px, py), its parts carrying Keep k (ctx as PIECES' builders take it).
function FoodDishes.definePiece(kind: string, fn: (ctx: any, px: number, py: number, pz: number, k: number) -> ())
	assert(PIECES[kind] == nil, "FoodDishes.definePiece: " .. kind .. " is defined")
	PIECES[kind] = fn
end

return FoodDishes
