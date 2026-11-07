-- The street's pieces (phase 5g), built in the house's vocabulary (HWA's fit-out: built pieces, two or three finishes,
-- brass lines): the bronze street lamp with its flush head and recessed diffuser, the seokdeung lantern on its stone
-- pedestal (Hall.seokdeung on top), the slatted bench on cast end frames, the bin, the bollard, the planter
-- (Fitout.planter), the tree grate in its frame, the street tree (a zelkova), the Korean maple (Context.maple) and its
-- trough, and the street life: the cafe set, the bike rack with its bikes, the A-frame menu board,
-- produce crates, the potted plant and the delivery cart. Each is the one constructor of its piece in the district. Sizes come from
-- DistrictPlan GROUND.street (district_plan.py's STREET) and the house's Kit and Plan; finishes are Kit.Palette's
-- and Context.Finish's.
-- Every constructor builds into the model it is given at plan point (x, y) on the world plan height z of the floor
-- under it (the district's GROUND_Z plus its level), facing f = {fx, fy} (a plan unit vector) where it has a front: a
-- lamp's head reaches that way, a bench's sitters and a front's street life look that way. Locks are the caller's:
-- the grate is built into structural chunks, the rest into the district's furniture chunks. A Seat looks along f, its
-- sitter facing away from the back. StreetKit.Names: the Seat's, the backs' and the cafe table top's part names.
-- Mirror of studio/context/StreetKit.luau in the project folder.
local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit)
local Fitout = require(DalbitBuild.Build.Fitout)
local Hall = require(DalbitBuild.Build.Hall)
local Context = require(script.Parent.Context)
local DP = require(script.Parent.DistrictPlan)

local ST = DP.GROUND.street
local S = ST.D
local P, KD, Plan = Kit.Palette, Kit.Detail, Kit.Plan
local DT = KD.DIFFUSER_T
local CF = Context.Finish

local StreetKit = {}

local F = {
	Bronze = P.Fin, Brass = P.Brass, Dark = P.BlackStone, Stone = P.Stone, Black = P.Hood, Oak = P.Oak,
	Seokdeung = Kit.Finish.Seokdeung, Glow = P.Glow, Grate = P.Grate, Bark = P.Bark,
	Foliage = P.Foliage, Planter = { box = P.Concrete, lip = P.Brass, soil = P.Lawn },
	Maple = { bark = P.Bark, red = CF.MapleRed, green = CF.MapleRed },
	Board = P.BlackStone, Lettering = P.Brass, Produce = { P.Greens, P.Kimchi, P.Pork },
	Parcel = { P.Oak, P.Paving }, Tyre = P.Hood,
}
StreetKit.Finish = F
-- The part names a sitter's facing is read from (the seat-facing test pairs each Seat with its back and its table).
local NAMES = table.freeze({
	Seat = "Seat",
	BenchUpright = "BenchUpright",
	BenchBack = "BenchBack",
	ChairBack = "ChairBack",
	TableTop = "TableTop",
})
StreetKit.Names = NAMES
-- Out of reach (heads, canopies, lettering): no collision. Uprights a walker meets: collide, without shadows.
local DECOR = { decor = true, CastShadow = false }
local CROWN = { decor = true }   -- a tree's limbs and leaves: out of reach, no collision, their shade cast
local TURN = 2 * math.pi         -- a full turn, in radians
local HALF_TURN_DEG = math.deg(TURN) / 2
local HALF_CUBE = math.sqrt(3) / 2   -- a turned cube's reach from its centre, per unit of side

local function hypot(a, b)
	return math.sqrt(a * a + b * b)
end
local UPRIGHT = { CastShadow = false }

-- ------------------------------------------------------------------------------------------- the frame
-- A piece's frame at plan (x, y) on floor z facing f: u runs across the facing (f turned a quarter left), v along it.
local function frame(x, y, z, f)
	local a = { -f[2], f[1] }
	return { x = x, y = y, z = z, f = f, a = a, yaw = math.deg(math.atan2(a[2], a[1])) }
end

local function at(fr, u, v)
	return fr.x + fr.a[1] * u + fr.f[1] * v, fr.y + fr.a[2] * u + fr.f[2] * v
end

-- a box u0..u1 across, v0..v1 along, z0..z1 over the floor
local function lbox(m, name, fr, u0, u1, v0, v1, z0, z1, finish, opts)
	local cx, cy = at(fr, (u0 + u1) / 2, (v0 + v1) / 2)
	return Kit.boxAt(m, name, cx, cy, fr.z + (z0 + z1) / 2, u1 - u0, v1 - v0, z1 - z0, fr.yaw, finish, opts)
end

-- the Seat over u0..u1 across, v0..v1 along, z0..z1: lbox's box turned a half turn about its centre, so it looks along
-- the frame's f (a frame's yaw looks along -f) and its sitter faces away from the back at -v
local function lseat(m, fr, u0, u1, v0, v1, z0, z1, finish)
	local cx, cy = at(fr, (u0 + u1) / 2, (v0 + v1) / 2)
	local yaw = fr.yaw + HALF_TURN_DEG
	return Kit.boxAt(m, NAMES.Seat, cx, cy, fr.z + (z0 + z1) / 2, u1 - u0, v1 - v0, z1 - z0, yaw, finish, {
		className = NAMES.Seat,
	})
end

-- the plan rect of the frame's u0..u1 by v0..v1 (the pieces stand square to the plan axes)
local function lrect(fr, u0, u1, v0, v1)
	local ax, ay = at(fr, u0, v0)
	local bx, by = at(fr, u1, v1)
	return { math.min(ax, bx), math.min(ay, by), math.max(ax, bx), math.max(ay, by) }
end

-- an upright cylinder at (u, v) from z0 to z1 over the floor
local function lcyl(m, name, fr, u, v, z0, z1, r, finish, opts)
	local cx, cy = at(fr, u, v)
	return Kit.cylinder(m, name, cx, cy, fr.z + z0, fr.z + z1, r, finish, opts)
end

-- a tube between frame points {u, v, z}
local function ltube(m, name, fr, p, q, r, finish, opts)
	local ax, ay = at(fr, p[1], p[2])
	local bx, by = at(fr, q[1], q[2])
	return Kit.tube(m, name, ax, ay, fr.z + p[3], bx, by, fr.z + q[3], r, finish, opts)
end

-- --------------------------------------------------------------------------------------------- lamps
-- The street lamp: a dark stone footing with a brass collar, the bronze pole stepping slimmer at a brass ring half way
-- up, and the flush head: a bronze blade reaching over the walk from just behind the pole, its diffuser recessed DT
-- in a bezel under the blade's outer part (the StreetLamp light; on at dusk). The head's underside is step A's lamp
-- height. Returns the diffuser.
function StreetKit.lamp(m, x, y, z, f)
	local L = S.lamp
	local h = DP.GROUND.D.lamp.h
	local fr = frame(x, y, z, f)
	local zc = L.foot_h + L.collar_h
	local zr = h / 2
	lcyl(m, "LampFoot", fr, 0, 0, 0, L.foot_h, L.foot_r, F.Dark, UPRIGHT)
	lcyl(m, "LampCollar", fr, 0, 0, L.foot_h, zc, L.collar_r, F.Brass, UPRIGHT)
	lcyl(m, "LampPole", fr, 0, 0, zc, zr, L.r, F.Bronze, UPRIGHT)
	lcyl(m, "LampRing", fr, 0, 0, zr, zr + L.ring_h, L.ring_r, F.Brass, UPRIGHT)
	lcyl(m, "LampPole", fr, 0, 0, zr + L.ring_h, h, L.top_r, F.Bronze, DECOR)
	local w = L.head_w / 2
	local v1 = L.head_l - L.tail
	lbox(m, "LampHead", fr, -w, w, -L.tail, v1, h, h + L.head_t, F.Bronze, DECOR)
	local bezel = lrect(fr, -w, w, L.top_r, v1)
	Kit.trimRect(m, "LampBezel", bezel, fr.z + h - 2 * DT, fr.z + h, L.bezel, F.Bronze, DECOR)
	local b = L.bezel
	local lens = Kit.box(m, "LampLens", bezel[1] + b, bezel[2] + b, fr.z + h - DT, bezel[3] - b, bezel[4] - b, fr.z + h,
		F.Glow, DECOR)
	Kit.light(lens, "StreetLamp")
	Kit.dayNight(lens) -- on at dusk (Kit.Atmosphere.DayNight)
	return lens
end

-- The seokdeung lantern: a dark stone footing, a stone shaft with a brass band under its cap, and the house's
-- seokdeung (Hall.seokdeung) on the cap, its fire at a standing head's height. Its Seokdeung light lights at the
-- street's hour (the StreetLamp kind's). Returns the fire.
function StreetKit.lantern(m, x, y, z)
	local Ln = S.lantern
	local zTop = z + Plan.AVATAR_H - (KD.SEOK_SHAFT_TOP + KD.SEOK_DECK_T + KD.SEOK_BOX_H / 2)
	local function square(name, side, z0, z1, finish, opts)
		local hs = side / 2
		return Kit.box(m, name, x - hs, y - hs, z0, x + hs, y + hs, z1, finish, opts)
	end
	square("LanternFoot", Ln.foot, z, z + Ln.foot_h, F.Dark)
	local zc = zTop - Ln.cap_t
	square("LanternShaft", Ln.shaft, z + Ln.foot_h, zc, F.Seokdeung)
	square("LanternBand", Ln.shaft + 2 * KD.RECESS, zc - Ln.band, zc, F.Brass)
	square("LanternCap", Ln.cap, zc, zTop, F.Seokdeung)
	local _, fire = Hall.seokdeung(m, { x, y }, zTop)
	Kit.dayNight(fire, Kit.Atmosphere.DayNight.kinds.StreetLamp)
	return fire
end

-- ---------------------------------------------------------------------------------------- furniture
-- The bench: two cast bronze end frames (a front leg up to the armrest, a back upright, a seat rail between them,
-- a broad armrest), oak seat slats between the frames (the second from the front the Seat, at the house's seat
-- height, looking along f) and oak back slats between the uprights.
function StreetKit.bench(m, x, y, z, f)
	local B = S.bench
	local fr = frame(x, y, z, f)
	local l2, d2, t = B.l / 2, B.d / 2, B.frame
	local zs = Plan.SEAT_Z
	local zb = zs - KD.SEAT_T
	local aw = (B.arm_w - t) / 2
	for _, s in { -1, 1 } do
		local u0, u1 = s > 0 and l2 - t or -l2, s > 0 and l2 or -l2 + t
		lbox(m, "BenchLeg", fr, u0, u1, d2 - t, d2, 0, zs + B.arm, F.Bronze)
		lbox(m, NAMES.BenchUpright, fr, u0, u1, -d2, -d2 + t, 0, zs + B.back, F.Bronze)
		lbox(m, "BenchRail", fr, u0, u1, -d2 + t, d2 - t, zb - t, zb, F.Bronze)
		-- the armrest from inside the upright to the front leg's face, wider than the frame
		lbox(m, "BenchArm", fr, u0 - aw, u1 + aw, -d2 + t / 2, d2, zs + B.arm, zs + B.arm + t, F.Bronze)
	end
	local n, g = B.slats, B.slat_gap
	local sw = (B.d - t - (n - 1) * g) / n
	for i = 1, n do
		local v1 = d2 - (i - 1) * (sw + g)
		if i == B.seat_slat then
			lseat(m, fr, -l2 + t, l2 - t, v1 - sw, v1, zb, zs, F.Oak)
		else
			lbox(m, "BenchSlat", fr, -l2 + t, l2 - t, v1 - sw, v1, zb, zs, F.Oak)
		end
	end
	local nb = B.back_slats
	local z0 = zs + B.arm / 2
	local bh = (zs + B.back - z0 - (nb - 1) * g) / nb
	for i = 1, nb do
		local zt = zs + B.back - (i - 1) * (bh + g)
		lbox(m, NAMES.BenchBack, fr, -l2 + t, l2 - t, -d2 + t / 2 - B.back_t / 2, -d2 + t / 2 + B.back_t / 2, zt - bh, zt,
			F.Oak)
	end
end

-- The bin: a bronze drum on a dark foot, a brass band, a matte black lid.
function StreetKit.bin(m, x, y, z)
	local Bi = S.bin
	Kit.cylinder(m, "BinFoot", x, y, z, z + Bi.foot_h, Bi.foot_r, F.Dark)
	Kit.cylinder(m, "Bin", x, y, z + Bi.foot_h, z + Bi.h - Bi.lid_h, Bi.r, F.Bronze)
	Kit.cylinder(m, "BinBand", x, y, z + Bi.band_z, z + Bi.band_z + Bi.band_h, Bi.r + KD.RECESS, F.Brass)
	Kit.cylinder(m, "BinLid", x, y, z + Bi.h - Bi.lid_h, z + Bi.h, Bi.lid_r, F.Black)
end

-- The bollard: stone, a brass band, a dark cap.
function StreetKit.bollard(m, x, y, z)
	local Bo = S.bollard
	Kit.cylinder(m, "Bollard", x, y, z, z + Bo.h - Bo.cap_h, Bo.r, F.Stone)
	Kit.cylinder(m, "BollardBand", x, y, z + Bo.band_z, z + Bo.band_z + Bo.band_h, Bo.r + KD.RECESS, F.Brass)
	Kit.cylinder(m, "BollardCap", x, y, z + Bo.h - Bo.cap_h, z + Bo.h, Bo.cap_r, F.Dark)
end

-- The planter: the house's planter box (Fitout.planter: kick, board-formed walls, brass lip, soil), its length
-- across f, with shrubs on the soil (sizes and turns from rng).
function StreetKit.planter(m, x, y, z, f, rng)
	local Pl = S.planter
	local fr = frame(x, y, z, f)
	local zSoil = Fitout.planter(m, lrect(fr, -Pl.l / 2, Pl.l / 2, -Pl.w / 2, Pl.w / 2), z, F.Planter)
	for i = 1, Pl.shrubs do
		local u = (i - (Pl.shrubs + 1) / 2) * Pl.l / Pl.shrubs
		local s = rng:NextNumber(Pl.shrub[1], Pl.shrub[2])
		local h = rng:NextNumber(Pl.shrub_h[1], Pl.shrub_h[2])
		local cx, cy = at(fr, u, 0)
		Kit.boxAt(m, "PlanterShrub", cx, cy, zSoil + h / 2, s, s, h, rng:NextNumber(0, 90), F.Foliage, DECOR)
	end
end

-- The tree grate: a bronze frame proud of the walk by DT round a grate whose top stands COPLANAR_SET over the
-- furniture band's plate; both set into the walk a plate's thickness. Structural (the caller's chunk).
function StreetKit.grate(m, x, y, z)
	local Gr = S.grate
	local h = Gr.w / 2
	local r = { x - h, y - h, x + h, y + h }
	local pt = DP.GROUND.plate_t
	Kit.trimRect(m, "GrateFrame", r, z - pt, z + DT, Gr.frame, F.Bronze)
	local w = Gr.frame
	Kit.box(m, "TreeGrate", r[1] + w, r[2] + w, z - pt, r[3] - w, r[4] - w, z + pt + KD.COPLANAR_SET, F.Grate)
end

-- The street tree (the plan's tree, a zelkova), its trunk from (x, y, z), every size times `scale` (1 on the
-- street): the trunk in a few lengths, each leaning a little, to the fork a standing head and a jump up; limbs out
-- of the fork in a vase, each in lengths rising toward the light, forking into twigs; leaf masses (balls and
-- turned blocks) at the twigs' ends and over a dome round them, the gaps between showing the limbs. A crown
-- reaching wider than `crown` (the plan's crown times scale if not given) is drawn in to it about the trunk. Drawn
-- from `seed`, so no two match. The trunk collides; the limbs, twigs and leaves, all above the fork, don't.
function StreetKit.tree(m, x, y, z, seed, scale, crown)
	local T, k = S.tree, scale or 1
	local rng = Random.new(seed)
	local function draw(r)
		return rng:NextNumber(r[1], r[2])
	end
	local function count(r)
		return rng:NextInteger(r[1], r[2])
	end
	-- a point len from a, leaning tilt (radians) from upright toward the plan heading h
	local function toward(a, tilt, h, len)
		local s = math.sin(tilt) * len
		return { a[1] + math.cos(h) * s, a[2] + math.sin(h) * s, a[3] + math.cos(tilt) * len }
	end
	local kink, spread = math.rad(T.kink), math.rad(T.twig_spread)
	local wood, leaves = {}, {}     -- { a, b, r, collides }; { centre, size, ball, turn }
	local a, r = { x, y, z }, T.trunk_r * k
	local rise = T.clear * k / T.trunk_segs
	for _ = 1, T.trunk_segs do
		local tilt = rng:NextNumber(0, kink)
		local b = toward(a, tilt, rng:NextNumber(0, TURN), rise / math.cos(tilt))
		table.insert(wood, { a, b, r, true })
		a, r = b, r * T.taper
	end
	local fork, tips = a, {}
	local n, h0 = count(T.limbs), rng:NextNumber(0, TURN)
	for i = 1, n do
		local h = h0 + TURN * (i - 1) / n + rng:NextNumber(-kink, kink)
		local lean = math.rad(draw(T.limb_lean))
		local p, w = fork, r * T.limb_r
		for s = 1, T.limb_segs do
			if s > 1 then
				lean -= kink
				h += rng:NextNumber(-kink, kink)
			end
			local b = toward(p, lean, h, draw(T.limb_len) * k)
			table.insert(wood, { p, b, w, false })
			p, w = b, w * T.taper
		end
		for _ = 1, count(T.twigs) do
			local b = toward(p, lean + rng:NextNumber(-spread, spread), h + rng:NextNumber(-spread, spread),
				draw(T.twig_len) * k)
			table.insert(wood, { p, b, w * T.taper, false })
			table.insert(tips, b)
		end
	end
	local function leaf(c)
		local size = draw(T.leaf) * k
		local turn = { rng:NextNumber(0, TURN), rng:NextNumber(0, TURN), rng:NextNumber(0, TURN) }
		table.insert(leaves, { c, size, rng:NextNumber() < T.ball, turn })
	end
	-- the dome round the twigs' ends: centred over the fork, as wide as the farthest end, from the lowest end to
	-- `dome` over the highest
	local R, zLo, zHi = 0, math.huge, -math.huge
	for _, b in tips do
		R = math.max(R, hypot(b[1] - fork[1], b[2] - fork[2]))
		zLo, zHi = math.min(zLo, b[3]), math.max(zHi, b[3])
		for _ = 1, count(T.tip_leaves) do
			local j = T.leaf[2] * k * T.tip_jitter
			leaf({ b[1] + rng:NextNumber(-j, j), b[2] + rng:NextNumber(-j, j), b[3] + rng:NextNumber(-j, j) })
		end
	end
	local zMid = (zLo + zHi + T.dome * k) / 2
	local Rv = zHi + T.dome * k - zMid
	for _ = 1, count(T.fill) do
		local h = rng:NextNumber(0, TURN)
		local up = math.asin(rng:NextNumber(T.fill_low, 1))
		local out = draw(T.fill_out)
		local d = R * math.cos(up) * out
		leaf({ fork[1] + math.cos(h) * d, fork[2] + math.sin(h) * d, zMid + Rv * math.sin(up) * out })
	end
	-- draw a crown reaching past the plan's crown in about the trunk's axis
	local reach, half = 0, 0
	for _, l in leaves do
		reach = math.max(reach, hypot(l[1][1] - x, l[1][2] - y))
		half = math.max(half, l[2] * HALF_CUBE)
	end
	for _, wd in wood do
		reach = math.max(reach, hypot(wd[2][1] - x, wd[2][2] - y))
	end
	local q = math.min(1, ((crown or T.crown * k) - half) / reach)
	local function fit(c)
		return { x + (c[1] - x) * q, y + (c[2] - y) * q, c[3] }
	end
	-- each length runs its radius past both ends, so the joints close at the bends
	for _, wd in wood do
		local a, b, w = fit(wd[1]), fit(wd[2]), wd[3]
		local d = { b[1] - a[1], b[2] - a[2], b[3] - a[3] }
		local e = w / math.sqrt(d[1] * d[1] + d[2] * d[2] + d[3] * d[3])
		Kit.tube(m, if wd[4] then "TreeTrunk" else "TreeBranch", a[1] - d[1] * e, a[2] - d[2] * e, a[3] - d[3] * e,
			b[1] + d[1] * e, b[2] + d[2] * e, b[3] + d[3] * e, w, F.Bark, if wd[4] then nil else CROWN)
	end
	for _, l in leaves do
		local c, size, t = fit(l[1]), l[2], l[4]
		local p = Kit.boxAt(m, "TreeLeaves", c[1], c[2], c[3], size, size, if l[3] then size else size * T.leaf_flat,
			0, F.Foliage, CROWN)
		if l[3] then
			p.Shape = Enum.PartType.Ball
		end
		p.CFrame = CFrame.new(Kit.world(c[1], c[2], c[3])) * CFrame.Angles(t[1], t[2], t[3])
	end
	return m
end

-- A red Korean maple (the plan's record t, its heights levels over z), its trunk sunk `sink` into the ground.
function StreetKit.maple(m, t, z, sink)
	Context.maple(m, t, z, sink, F.Maple)
end

-- A maple's trough: the house's planter box over plan rect r with the maple t in its soil.
function StreetKit.trough(m, r, z, t)
	local zSoil = Fitout.planter(m, r, z, F.Planter)
	StreetKit.maple(m, t, zSoil, KD.PLANTER_GRASS_DROP)
end

-- ------------------------------------------------------------------------------------------- street life
-- A chair facing along its frame's f: four bronze legs, the oak seat (a Seat at the house's height, looking along f),
-- an oak back at -f.
local function chair(m, fr)
	local C = S.cafe
	local s2 = C.seat / 2
	local zs = Plan.SEAT_Z
	for _, su in { -1, 1 } do
		for _, sv in { -1, 1 } do
			lcyl(m, "ChairLeg", fr, su * (s2 - C.leg), sv * (s2 - C.leg), 0, zs - C.seat_t, C.leg, F.Bronze)
		end
	end
	lseat(m, fr, -s2, s2, -s2, s2, zs - C.seat_t, zs, F.Oak)
	lbox(m, NAMES.ChairBack, fr, -s2, s2, -s2, -s2 + C.back_t, zs, zs + C.back_h, F.Oak)
end

-- The cafe set: a round bistro table (bronze foot and column, a brass rim under a dark stone top) with a chair each
-- side across the facing, both turned to the table.
function StreetKit.cafe(m, x, y, z, f)
	local C = S.cafe
	local fr = frame(x, y, z, f)
	lcyl(m, "TableFoot", fr, 0, 0, 0, C.foot_t, C.foot_r, F.Bronze)
	lcyl(m, "TableColumn", fr, 0, 0, C.foot_t, C.z - C.top_t - C.rim_t, C.col_r, F.Bronze)
	lcyl(m, "TableRim", fr, 0, 0, C.z - C.top_t - C.rim_t, C.z - C.top_t, C.rim_r, F.Brass)
	lcyl(m, NAMES.TableTop, fr, 0, 0, C.z - C.top_t, C.z, C.top_r, F.Dark)
	local off = C.top_r + C.gap + C.seat / 2
	for _, s in { -1, 1 } do
		local cx, cy = at(fr, s * off, 0)
		chair(m, frame(cx, cy, z, { -s * fr.a[1], -s * fr.a[2] }))
	end
end

-- A city bike along the frame's u at (u, v): two wheels, the frame (chain stay, seat tube, top tube, down tube,
-- fork), the saddle and the bars.
local function bike(m, fr, u, v)
	local Bk = S.bike
	local r, b2 = Bk.wheel_r, Bk.base / 2
	for _, s in { -1, 1 } do
		ltube(m, "BikeWheel", fr, { u + s * b2, v - Bk.wheel_t / 2, r }, { u + s * b2, v + Bk.wheel_t / 2, r }, r, F.Tyre)
	end
	local rear, bb = { u - b2, v, r }, { u, v, r }
	local seat, head, front = { u - b2 / 2, v, Bk.z }, { u + b2 / 2, v, Bk.z }, { u + b2, v, r }
	for _, q in { { rear, bb }, { bb, seat }, { seat, head }, { head, bb }, { head, front } } do
		ltube(m, "BikeFrame", fr, q[1], q[2], Bk.frame / 2, F.Bronze)
	end
	local sd = Bk.saddle
	lbox(m, "BikeSaddle", fr, seat[1] - sd[1] / 2, seat[1] + sd[1] / 2, v - sd[2] / 2, v + sd[2] / 2, Bk.z, Bk.z + sd[3],
		F.Black)
	ltube(m, "BikeBar", fr, { head[1], v - Bk.bar / 2, Bk.z }, { head[1], v + Bk.bar / 2, Bk.z }, Bk.frame / 2, F.Black)
end

-- The bike rack: a row of Sheffield stands along the frame's u (inverted U's of bronze tube), a bike parked beside
-- each on the facing's side.
function StreetKit.rack(m, x, y, z, f)
	local R, Bk = S.rack, S.bike
	local fr = frame(x, y, z, f)
	local n = ST.D.rack_bikes
	local pitch = Bk.base + 2 * Bk.wheel_r + S.life_gap
	for k = 1, n do
		local u = (k - (n + 1) / 2) * pitch
		local zt = R.h - R.r
		for _, s in { -1, 1 } do
			lcyl(m, "RackStand", fr, u + s * R.w / 2, 0, 0, zt, R.r, F.Bronze)
		end
		ltube(m, "RackStand", fr, { u - R.w / 2 - R.r, 0, zt }, { u + R.w / 2 + R.r, 0, zt }, R.r, F.Bronze)
		bike(m, fr, u, R.r + Bk.bar / 2)
	end
end

-- The A-frame menu board: two dark painted panels leaning together to a brass hinge (the back one DT narrower each
-- side, so where they meet under the hinge no edge face lies in the other's plane), the menu lettered in brass on the
-- street's side (Korean over English).
function StreetKit.board(m, x, y, z, f)
	local Bd = S.board
	local fr = frame(x, y, z, f)
	local ax = Vector3.new(fr.a[1], 0, -fr.a[2])
	for _, s in { -1, 1 } do
		local bx, by = at(fr, 0, s * Bd.splay)
		local tx, ty = at(fr, 0, 0)
		local p0, p1 = Kit.world(bx, by, z), Kit.world(tx, ty, z + Bd.h)
		local look = (p1 - p0).Unit
		local p = Instance.new("Part")
		p.Name = "MenuBoard"
		p.Size = Vector3.new(s > 0 and Bd.w or Bd.w - 2 * DT, Bd.t, (p1 - p0).Magnitude)
		p.CFrame = CFrame.fromMatrix((p0 + p1) / 2, ax, look:Cross(ax))
		Kit.finish(p, F.Board)
		p.Parent = m
		if s > 0 then
			-- the panel's +Y face looks along look x ax; the face toward the street is the one with +v in it
			local out = look:Cross(ax)
			local fw = Vector3.new(fr.f[1], 0, -fr.f[2])
			local gui = Instance.new("SurfaceGui")
			gui.Face = out:Dot(fw) > 0 and Enum.NormalId.Top or Enum.NormalId.Bottom
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = DP.DETAIL_BUILDINGS.sign.pps
			gui.LightInfluence = KD.WORDMARK_LIGHT
			local lines = { "오늘의 메뉴", "TODAY'S MENU" }
			for i, text in lines do
				local label = Instance.new("TextLabel")
				label.Size = UDim2.fromScale(1, Bd.text / #lines)
				label.Position = UDim2.fromScale(0, (i - 1) * Bd.text / #lines)
				label.BackgroundTransparency = P.Invisible.Transparency
				label.Text = text
				label.Font = KD.SIGN_FONT
				label.TextScaled = true
				label.TextColor3 = F.Lettering[2]
				label.Parent = gui
			end
			gui.Parent = p
		end
	end
	ltube(m, "BoardHinge", fr, { -Bd.w / 2, 0, Bd.h }, { Bd.w / 2, 0, Bd.h }, Bd.hinge_r, F.Brass)
end

-- Produce crates in a row across the facing: oak crates, each heaped with produce inside its boards (finishes from
-- rng).
function StreetKit.crates(m, x, y, z, f, rng)
	local Cr = S.crate
	local fr = frame(x, y, z, f)
	for k = 1, Cr.n do
		local u = (k - (Cr.n + 1) / 2) * Cr.w
		local w2, d2 = Cr.w / 2, Cr.d / 2
		lbox(m, "Crate", fr, u - w2, u + w2, -d2, d2, 0, Cr.h, F.Oak)
		local i = rng:NextInteger(1, #F.Produce)
		lbox(m, "Produce", fr, u - w2 + Cr.wall, u + w2 - Cr.wall, -d2 + Cr.wall, d2 - Cr.wall, Cr.h - Cr.wall,
			Cr.h + Cr.heap, F.Produce[i], DECOR)
	end
end

-- A potted plant: a stone pot with a brass rim, a shrub in it (sizes and turn from rng).
function StreetKit.pot(m, x, y, z, rng)
	local Pt = S.pot
	Kit.cylinder(m, "Pot", x, y, z, z + Pt.h, Pt.r, F.Stone)
	Kit.cylinder(m, "PotRim", x, y, z + Pt.h - Pt.rim, z + Pt.h, Pt.r + Pt.rim, F.Brass)
	local s = rng:NextNumber(Pt.plant[1], Pt.plant[2])
	local h = rng:NextNumber(Pt.plant_h[1], Pt.plant_h[2])
	Kit.boxAt(m, "PotPlant", x, y, z + Pt.h + h / 2 - Pt.rim, s, s, h, rng:NextNumber(0, 90), F.Foliage, DECOR)
end

-- The delivery cart: a bronze deck on two black rollers, a handle at one end, two parcels on the deck.
function StreetKit.cart(m, x, y, z, f)
	local Ct = S.cart
	local fr = frame(x, y, z, f)
	local l2, w2, r = Ct.l / 2, Ct.w / 2, Ct.wheel_r
	lbox(m, "CartDeck", fr, -l2, l2, -w2, w2, Ct.deck_z - Ct.deck_t, Ct.deck_z, F.Bronze)
	for _, s in { -1, 1 } do
		ltube(m, "CartRoller", fr, { s * (l2 - r), -w2, r }, { s * (l2 - r), w2, r }, r, F.Tyre)
		lcyl(m, "CartHandle", fr, l2 - Ct.grip_r, s * (w2 - Ct.grip_r), Ct.deck_z, Ct.handle, Ct.grip_r, F.Bronze)
	end
	ltube(m, "CartHandle", fr, { l2 - Ct.grip_r, -w2, Ct.handle }, { l2 - Ct.grip_r, w2, Ct.handle }, Ct.grip_r, F.Brass)
	local q = Ct.parcel
	local u0 = -l2 + Ct.grip_r
	for i, fin in F.Parcel do
		local a = u0 + (i - 1) * (q[1] + S.life_gap)
		lbox(m, "Parcel", fr, a, a + q[1], -q[2] / 2, q[2] / 2, Ct.deck_z, Ct.deck_z + q[3], fin)
	end
end

return StreetKit
