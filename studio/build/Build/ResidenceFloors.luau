--!strict
-- Floor finishes over the oak field, in the residence construction
-- frame. Every field is non-colliding. Loose carpets belong to the furniture.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local Plan = require("./ResidenceFloorsPlan")
local K, P, S = N.Kit, N.P, Plan.stock
local GOLDEN_ANGLE = math.pi * (3 - math.sqrt(5)) -- avoid repeating colour bands across rows
local FINISH: { [string]: N.Finish } = table.freeze({
	[S.Oak] = P.Oak,
	[S.Walnut] = P.Walnut,
	[S.Parquet] = P.Oak,
	[S.Border] = P.Walnut,
	[S.String] = P.Brass,
	[S.Tile] = P.Ceramic,
	[S.Slate] = P.BlackStone,
	[S.Paver] = P.Paving,
	[S.Wool] = P.CharcoalWool,
	[S.Sill] = P.Fin,
})

local function abut(slope: number): { abut: number, across: { number } }?
	if slope == 0 then
		return nil
	end
	local x, y = N.xyz(0, 0, 0)
	local a, b = N.xyz(slope, 1, 0)
	return { abut = 0, across = { a - x, b - y, 0 } }
end

local function lay(parent: Instance, room: string, p: Plan.Piece, index: number)
	local u, v = (p.u0 + p.u1) / 2, (p.v0 + p.v1) / 2
	local width, depth = p.u1 - p.u0, p.v1 - p.v0
	local stock = Plan.finishStock(room, p.stock)
	local finish = FINISH[stock]
	if p.stock == S.Wool then
		F.surface(parent, u, v, 0, width, depth, 0, Plan.top, finish)
		return
	end
	local options: N.Options = { decor = true, CastShadow = false }
	local wood = p.stock == S.Oak or p.stock == S.Walnut or p.stock == S.Parquet
	if wood or stock == S.Paver or stock == S.Tile then
		-- Keep neighbouring courses distinct even on a single material.
		local shade = K.Detail.TILE_TONE * (if wood then 3 else 1)
		local tone = math.round(shade * math.sin(index * GOLDEN_ANGLE))
		options.color = K.tone(finish[2], tone)
	end
	if p.left ~= 0 or p.right ~= 0 then
		local a, b, lo = N.xyz(p.u0, v, 0)
		local c, d, hi = N.xyz(p.u1, v, Plan.top)
		K.run(parent, p.stock, { { a, b }, { c, d } }, { across = depth / N.MetresPerStud, z0 = lo, z1 = hi }, finish, {
			start = abut(p.left),
			finish = abut(p.right),
			color = options.color,
			decor = true,
			CastShadow = false,
		})
	else
		if p.alongV then
			width, depth = depth, width
		end
		N.boxAt(
			parent,
			p.stock,
			u,
			v,
			Plan.top / 2,
			width,
			depth,
			Plan.top,
			if p.alongV then 90 else 0,
			finish,
			options
		)
	end
end

local function build(parent: Instance)
	for name, field in Plan.make(N.Plan.Pool, N.Plan.Piers) do
		local chunk, flush = K.chunk(name)
		for i, p in field do
			lay(chunk, name, p, i)
		end
		K.structural(flush(parent))
	end
end
return table.freeze({ build = build })
