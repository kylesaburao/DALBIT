--!strict
-- Dalbit's south side, the plaza and the moon pool (District.build calls them): the plaza's paving joints and bands,
-- the brass axis line, the wordmark inlay, the benches and the wayfinding totem (DistrictPlan.PLACES.plaza), and the
-- moon pool with its coping, water, basin, the moon ring and its mirror image, stepping stones, seokdeung and lotus
-- (DistrictPlan.GROUND.pool, PLACES.D).
--
-- Contract:
--   DistrictPlaza.plaza(sinks)   the plaza, into its regions' Plaza chunks
--   DistrictPlaza.pool(sinks)    the moon pool, into its region's Plaza (fixed) and PoolProps chunks
-- ModuleScript at ServerStorage.DalbitContext.DistrictPlaza. Mirror of studio/context/DistrictPlaza.luau in the
-- project folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local Fitout = require(BuildRoot.Build.Fitout) :: BuildRoot.Fitout
local Props = require(BuildRoot.Build.Props) :: BuildRoot.Props
local Hall = require(BuildRoot.Build.Hall) :: BuildRoot.Hall
local Context = require("./Context")
local DP = require("./DistrictPlan")
local GroundParts = require("./GroundParts")
local Base = require("./DistrictBase")
local DistrictSinks = require("./DistrictSinks")

type Sinks = DistrictSinks.Sinks
type Opts = Base.Opts
type Finish = Base.Finish

local G = DP.GROUND
local D = G.D
local P = Kit.Palette
local KD = Kit.Detail
local Plan = Kit.Plan
local PL = DP.PLACES
local PD = PL.D
local CF = Context.Finish
local W = GroundParts
local GZ = GroundParts.Z
local F = Base.Finish
local DECOR, SOLID = Base.DECOR, Base.SOLID
local ROAD_Z, SET, TOP = Base.ROAD_Z, Base.SET, Base.TOP
local rect, planRun, lettering = Base.rect, Base.planRun, Base.lettering
local regionAt, dusk, pavingLine = Base.regionAt, Base.dusk, Base.pavingLine

-- the wordmark the plaza's inlay spells
local WORDMARK = "달빛 MOONLIGHT"

local DistrictPlaza = {}

-- The plaza: paving joints and bands, the brass axis line from the boulevard to the tower, the wordmark inlay on
-- the axis, the long dark-stone benches and the wayfinding totem.
function DistrictPlaza.plaza(B: Sinks)
	local Z = PL.plaza
	for _, q in Z.joints do
		pavingLine(B:sink(regionAt((q[1] + q[3]) / 2, (q[2] + q[4]) / 2), "Plaza", true), q, 0)
	end
	local h = KD.BRASS_LINE / 2
	for _, a in Z.axis do
		W.box(
			B:sink(regionAt(a[1], (a[2] + a[4]) / 2), "Plaza", true),
			"AxisBrass",
			a[1] - h,
			a[2],
			TOP,
			a[3] + h,
			a[4],
			TOP + SET,
			P.Brass,
			DECOR
		)
	end
	-- the inlay: a brass ring, a dark-stone plate, "달빛 MOONLIGHT" in brass upright to people walking to the doors
	-- (a Top-face SurfaceGui reads with its top toward the part's local -X, plan west unturned: the plate turns a
	-- right angle clockwise, its yaw facing east's, so that is plan north)
	local r = PD.inlay
	local m = B:sink(regionAt((r[1] + r[3]) / 2, (r[2] + r[4]) / 2), "Plaza", true)
	local w = KD.INLAY_RING
	Kit.trimRect(m, "InlayRing", r, GZ + TOP, GZ + TOP + SET, w, P.Brass, DECOR)
	local sx, sy = r[3] - r[1] - 2 * w, r[4] - r[2] - 2 * w
	local plate = W.boxAt(
		m,
		"InlayPlate",
		(r[1] + r[3]) / 2,
		(r[2] + r[4]) / 2,
		TOP + SET / 2,
		sy,
		sx,
		SET,
		Fitout.FACING.E,
		P.BlackStone,
		DECOR
	)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PD.inlay_pps
	gui.LightInfluence = KD.WORDMARK_LIGHT
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = P.Invisible.Transparency
	label.Text = WORDMARK
	label.Font = KD.SIGN_FONT
	Kit.fitLine(label, PD.inlay_text * sy * PD.inlay_pps, sy * PD.inlay_pps)
	label.TextColor3 = P.Brass[2]
	label.Parent = gui
	gui.Parent = plate
	-- benches: Fitout.bench in dark stone, a Seat per seat pitch, facing the pool or the axis
	for _, b in PD.benches do
		local q = b[1]
		Fitout.bench(
			B:sink(regionAt(q[1], q[2]), "Plaza", true),
			q,
			GZ,
			GZ + Plan.SEAT_Z,
			Fitout.FACING[b[2]],
			P.BlackStone
		)
	end
	-- the totem: a dark-stone stele on a wider base with a brass cap, its lines in brass on its south face
	local T = PD.totem
	local c = T.c
	m = B:sink(regionAt(c[1], c[2]), "Plaza", true)
	local hw, hd = T.w / 2, T.d / 2
	W.box(
		m,
		"TotemBase",
		c[1] - hw - T.base,
		c[2] - hd - T.base,
		0,
		c[1] + hw + T.base,
		c[2] + hd + T.base,
		T.base,
		P.BlackStone
	)
	local body = W.box(m, "Totem", c[1] - hw, c[2] - hd, T.base, c[1] + hw, c[2] + hd, T.h - T.cap, P.BlackStone)
	W.box(m, "TotemCap", c[1] - hw, c[2] - hd, T.h - T.cap, c[1] + hw, c[2] + hd, T.h, P.Brass)
	local lines = {}
	for _, pair in PD.totem_lines do
		table.insert(lines, pair[1])
		table.insert(lines, pair[2])
	end
	lettering(body, Fitout.SIDE_FACE.S, lines, PD.board.pps, 1 / (2 * #lines))
end

-- The moon ring and its plinth, at heights over the water (zmap maps a height over the water's top to a z: the
-- ring itself, or its mirror image under the water): the plinth in dark stone on a recessed kick with a brass line
-- round its top, and the ring, a brass tube in segments about seg long round its centre line, with a glow line
-- along its inner face that lights at dusk.
local function moonRing(
	m: Instance,
	glow: Instance,
	zmap: (number) -> number,
	prefix: string,
	opts: Opts,
	glowOpts: Opts
)
	local Rg, Pn = PD.ring, PD.plinth
	local x, y = Rg.x, Rg.y
	local function box(
		name: string,
		x0: number,
		y0: number,
		h0: number,
		x1: number,
		y1: number,
		h1: number,
		finish: Finish,
		o: Opts
	)
		local za, zb = zmap(h0), zmap(h1)
		return W.box(m, prefix .. name, x0, y0, math.min(za, zb), x1, y1, math.max(za, zb), finish, o)
	end
	local hw, hd, k = Pn.w / 2, Pn.d / 2, KD.KICK_D
	box("PlinthKick", x - hw + k, y - hd + k, 0, x + hw - k, y + hd - k, KD.KICK_H, P.BlackStone, opts)
	box("Plinth", x - hw, y - hd, KD.KICK_H, x + hw, y + hd, Pn.h, P.BlackStone, opts)
	local o = KD.BRASS_LINE_D / 2
	local za, zb = zmap(Pn.h - KD.BRASS_LINE), zmap(Pn.h)
	planRun(m, prefix .. "PlinthBrass", {
		closed = true,
		pts = {
			{ x - hw - o, y - hd - o },
			{ x + hw + o, y - hd - o },
			{ x + hw + o, y + hd + o },
			{ x - hw - o, y + hd + o },
		},
	}, KD.BRASS_LINE_D, math.min(za, zb), math.max(za, zb), P.Brass, nil, opts)
	local R = Rg.d / 2 - Rg.r
	local Ri = R - Rg.r
	local n = math.ceil(2 * math.pi * R / Rg.seg)
	local zc = Pn.h + R
	for i = 0, n - 1 do
		local a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
		W.tube(
			m,
			prefix .. "MoonRing",
			x + R * math.cos(a0),
			y,
			zmap(zc + R * math.sin(a0)),
			x + R * math.cos(a1),
			y,
			zmap(zc + R * math.sin(a1)),
			Rg.r,
			P.Brass,
			opts
		)
		dusk(
			W.tube(
				glow,
				prefix .. "MoonRingGlow",
				x + Ri * math.cos(a0),
				y,
				zmap(zc + Ri * math.sin(a0)),
				x + Ri * math.cos(a1),
				y,
				zmap(zc + Ri * math.sin(a1)),
				Rg.glow_r,
				P.Glow,
				glowOpts
			)
		)
	end
end

-- Lotus on the pool (inside its water's rect `inner` at the water's top zw): pads (Kit.Detail's lotus sizes) round
-- each cluster's centre, none overlapping another, a flower on the first pad of each.
local function lotus(p: Instance, inner: { number }, zw: number)
	local rng = Random.new(KD.LOTUS_SEED)
	local Lo = PD.lotus
	for _, q in Lo.clusters do
		local placed: { { number } } = {}
		for k = 1, Lo.pads do
			local pr = KD.LOTUS_PAD_R[(k - 1) % #KD.LOTUS_PAD_R + 1]
			for _ = 1, Lo.pads * Lo.pads do
				local x = q[1] + rng:NextNumber(-Lo.spread, Lo.spread)
				local y = q[2] + rng:NextNumber(-Lo.spread, Lo.spread)
				local free = x - pr > inner[1] and x + pr < inner[3] and y - pr > inner[2] and y + pr < inner[4]
				for _, o in placed do
					free = free and math.sqrt((x - o[1]) ^ 2 + (y - o[2]) ^ 2) > pr + o[3]
				end
				if free then
					table.insert(placed, { x, y, pr })
					local zt = Props.disc(p, "LotusPad", x, y, GZ + zw, pr, KD.LOTUS_PAD_T, P.Greens)
					if k == 1 then
						local zf = Props.disc(p, "LotusFlower", x, y, zt, KD.LOTUS_FLOWER_R, KD.LOTUS_FLOWER_H, P.Pork)
						Props.disc(p, "LotusHeart", x, y, zf, KD.LOTUS_HEART_R, KD.LOTUS_PAD_T, P.Oak)
					end
					break
				end
			end
		end
	end
end

-- The moon pool: its coping with a brass rim line, the water (GardenWater: part clear, collidable, so people walk on
-- it) over a dark-stone basin down to PLACES.pool_bed, the moon ring on its plinth standing on the water with its
-- mirror image under it (the water shows it as the ring's reflection), stepping stones behind the ring, two seokdeung
-- on the walks beside it and lotus pads in the corners.
function DistrictPlaza.pool(B: Sinks)
	local r = G.pool.rect
	local name = regionAt(r[1], r[2])
	local m = B:sink(name, "Plaza", true)
	local p = B:sink(name, "PoolProps", false) -- its own family: the ring's glow, its mirror, lanterns, lotus
	local c = D.pool.coping
	local h = c / 2
	local function loop(i: number): Base.Run
		return {
			closed = true,
			pts = { { r[1] + i, r[2] + i }, { r[3] - i, r[2] + i }, { r[3] - i, r[4] - i }, { r[1] + i, r[4] - i } },
		}
	end
	planRun(m, "PoolCoping", loop(h), c, ROAD_Z, 0, F.Setts)
	planRun(m, "PoolRim", loop(c - KD.BRASS_LINE / 2), KD.BRASS_LINE, 0, SET, P.Brass, nil, DECOR)
	local zw = -D.pool.water
	local bed = PL.pool_bed
	local inner = { r[1] + c, r[2] + c, r[3] - c, r[4] - c }
	rect(m, "PoolWater", inner, ROAD_Z, zw, CF.GardenWater)
	planRun(m, "PoolBasinWall", loop(h), c, bed, ROAD_Z, P.BlackStone)
	rect(m, "PoolBasin", r, bed - D.ground_t, bed, P.BlackStone)
	local mirror: Opts = { decor = true, CastShadow = false }
	moonRing(m, p, function(z: number): number
		return zw + z
	end, "", SOLID, mirror)
	moonRing(p, p, function(z: number): number
		return ROAD_Z - z
	end, "Mirror", mirror, mirror)
	-- stepping stones across the pool behind the ring, from the basin's floor to the paving's level
	local S = PD.stones
	local n = math.floor((inner[3] - inner[1]) / S.pitch)
	local x0 = (inner[1] + inner[3]) / 2 - (n - 1) * S.pitch / 2
	for i = 0, n - 1 do
		local x = x0 + i * S.pitch
		W.box(m, "SteppingStone", x - S.w / 2, S.y - S.d / 2, bed, x + S.w / 2, S.y + S.d / 2, 0, P.Stone)
	end
	for _, q in PD.lanterns do
		local _, fire = Hall.seokdeung(p, q, GZ)
		dusk(fire)
	end
	lotus(p, inner, zw)
end

return table.freeze(DistrictPlaza)
