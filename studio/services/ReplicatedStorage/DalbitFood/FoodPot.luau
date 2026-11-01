--!strict
-- The food models' stew pot (FoodModels' split, brief 31 6b3-F): the bubbling ttukbaegi. FoodModels re-exports it.
--
--   FoodPot.stewPot(parent, x, y, z, yaw, opts?)   .surface, .bubbles (tagged Kit.Food.Models.Bubble.Tag, for the
--                                                  client), .steam (Props.steam; opts.steam false for none); opts.seed
-- ModuleScript at ReplicatedStorage.DalbitFood.FoodPot. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FoodPot.luau in the project folder.
local CollectionService = game:GetService("CollectionService")

local K = require(if script then script.Parent.FoodModelKit else "./FoodModelKit")

local Kit = K.Kit
local S = K.state
local ATTR = K.ATTR
local Props = K.Props
local props, newModel, seal, rot, disc, block, ball, boxIn, ring, coin, with, fin =
	K.props, K.newModel, K.seal, K.rot, K.disc, K.block, K.ball, K.boxIn, K.ring, K.coin, K.with, K.fin

local FoodPot = {}

-- A black earthenware ttukbaegi of bubbling stew. The pot's lower body is solid, its neck a ring wall; the stew
-- surface (an oil ring and a lighter bubbling surface under a glossy chili-oil film with oil spots) sits StewDrop
-- under the rim with tofu, zucchini half-moons, scallion rings, pork and kimchi afloat, and small tagged bubble parts
-- the client animates. Props.steam rises off the surface.
function FoodPot.stewPot(parent: Instance, x: number, y: number, z: number, yaw: number, options: any?): any
	local opts: any = options or {}
	local V, P, D = S.V, S.P, S.D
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
	local surf =
		Kit.cylinder(m, "Stew", x, y, zStew, zStew + D.FOOT_H / 2 + D.COPLANAR_SET, ri * v.SurfaceR, stew, props())
	local zs = zStew + D.FOOT_H / 2 + D.COPLANAR_SET
	local reach = ri * v.Scatter
	local function spot(): (number, number)
		local a, rr = rng:NextNumber() * 2 * math.pi, math.sqrt(rng:NextNumber()) * reach
		return x + rr * math.cos(a), y + rr * math.sin(a)
	end
	-- the chili oil: a glossy film over the surface and lighter spots on it
	disc(m, "StewSheen", x, y, zs, ri * v.SurfaceR * v.SheenR, D.COPLANAR_SET, fin("Oil"))
	for _ = 1, v.Spots do
		local px, py = spot()
		disc(
			m,
			"OilSpot",
			px,
			py,
			zs + D.COPLANAR_SET,
			v.SpotR[1] + rng:NextNumber() * (v.SpotR[2] - v.SpotR[1]),
			D.COPLANAR_SET,
			fin("OilSpot")
		)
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
		local cf = CFrame.new(Kit.world(px, py, zs - v.ZucchiniR * v.ZucchiniSink))
			* Kit.yaw(a)
			* CFrame.Angles(0, 0, math.rad(v.ZucchiniLean))
		coin(m, "ZucchiniRind", cf, v.ZucchiniT, v.ZucchiniR, fin("Zucchini"))
		coin(
			m,
			"ZucchiniFlesh",
			cf * CFrame.new((v.ZucchiniT + D.COPLANAR_SET) / 2, 0, 0),
			D.COPLANAR_SET,
			v.ZucchiniR * v.ZucchiniRind,
			fin("ZucchiniFlesh")
		)
	end
	-- scallion rings lying on the stew: a green ring with a pale core
	for _ = 1, v.Scallion do
		local px, py = spot()
		disc(m, "Scallion", px, py, zs - v.ScallionT / 2, v.ScallionR, v.ScallionT, fin("Scallion"))
		disc(
			m,
			"ScallionCore",
			px,
			py,
			zs - v.ScallionT / 2 + D.COPLANAR_SET / 2,
			v.ScallionR * v.ScallionHole,
			v.ScallionT,
			fin("ScallionCore")
		)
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
		boxIn(
			m,
			"StewKimchiCurl",
			frame * CFrame.new(s / 2 - curl, h, 0) * CFrame.Angles(0, 0, math.rad(v.KimchiCurl)),
			curl / 2,
			0,
			h / 2,
			curl,
			s * v.KimchiCurlW,
			h,
			0,
			finish
		)
	end
	-- bubbles: small balls on the surface the client swells and bursts
	local bv = V.Bubble
	local bubbles: { any } = {}
	for _ = 1, bv.Count do
		local a, rr = rng:NextNumber() * 2 * math.pi, math.sqrt(rng:NextNumber()) * bv.Reach * ri * v.SurfaceR
		local r = bv.Min + rng:NextNumber() * (bv.Max - bv.Min)
		local p = ball(m, "Bubble", x + rr * math.cos(a), y + rr * math.sin(a), zs, r, fin("Bubble"))
		p:SetAttribute(ATTR.BaseR, r)
		p:SetAttribute(ATTR.Rise, bv.Rise)
		p:SetAttribute(ATTR.Period, bv.Period[1] + rng:NextNumber() * (bv.Period[2] - bv.Period[1]))
		p:SetAttribute(ATTR.Phase, rng:NextNumber())
		CollectionService:AddTag(p, bv.Tag)
		bubbles[#bubbles + 1] = p
	end
	local steam = if opts.steam ~= false then Props.steam(surf) else nil
	seal(m, x, y, z, yaw)
	return { model = m, z = zTop, surface = surf, bubbles = bubbles, steam = steam }
end

return FoodPot
