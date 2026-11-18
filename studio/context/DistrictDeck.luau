--!strict
-- The ground district's deck and its stairs (District.build calls them in this order): the deck's slab, edge and cross
-- beams, columns, guards, paving bands, stair-head mats, soffit glow and signs (DistrictPlan.GROUND.deck and
-- PLACES.deck), then the stairs and the static escalators (DistrictPlan.STAIRS, GROUND.escalators) with their side
-- guards, which meet the deck's guards.
--
-- Contract:
--   DistrictDeck.deck(sinks)     the deck and the bridges, into each span's Deck and DeckLights chunks
--   DistrictDeck.stairs(sinks)   the stairs and escalators, into each stair's Deck chunk
-- ModuleScript at ServerStorage.DalbitContext.DistrictDeck. Mirror of studio/context/DistrictDeck.luau in the project
-- folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local Fitout = require(BuildRoot.Build.Fitout) :: BuildRoot.Fitout
local DP = require("./DistrictPlan")
local GroundParts = require("./GroundParts")
local Base = require("./DistrictBase")
local DistrictSinks = require("./DistrictSinks")

type Sinks = DistrictSinks.Sinks
type Point = Base.Point

local G = DP.GROUND
local D = G.D
local P = Kit.Palette
local KD = Kit.Detail
local PL = DP.PLACES
local PD = PL.D
local W = GroundParts
local GZ = GroundParts.Z
local F = Base.Finish
local DECOR = Base.DECOR
local DZ, GW, SET, TOP = Base.DZ, Base.GW, Base.SET, Base.TOP
local rect, plate, planRun, guard, slope = Base.rect, Base.plate, Base.planRun, Base.guard, Base.slope
local lettering, spanAt, midpoint, dusk = Base.lettering, Base.spanAt, Base.midpoint, Base.dusk

local DistrictDeck = {}

-- The deck: the walking slab, the edge beams (in two runs with a recessed brass line between them at mid-height, as
-- the mega-decks' edge bands), cross beams, columns with brass rings at the base and under the capital (as the
-- mega-columns'), the guards with bronze posts every PLACES post step; paving bands across the walk, a mat in a brass
-- ring at each stair's head, glow strips recessed between dark lips in the soffit where the deck shades a sidewalk
-- (on at dusk), and brass-on-dark-stone signs hung in the sign band under the edge beams at stair heads and bridge
-- ends (Korean over English).
function DistrictDeck.deck(B: Sinks)
	local K, PK = G.deck, PL.deck
	local under = DZ - DP.DECK.depth
	local soffit = DZ - D.slab_t
	for _, r in K.slabs do
		local cx, cy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
		rect(B:sink(spanAt(cx, cy), "Deck", true), "DeckSlab", r, soffit, DZ, F.Deck)
	end
	local mid, hb = (under + soffit) / 2, KD.BRASS_LINE / 2
	for i, pts in K.beams do
		local x, y = midpoint(pts)
		local m = B:sink(spanAt(x, y), "Deck", true)
		planRun(m, "EdgeBeam", { closed = true, pts = pts }, D.beam_w, under, mid - hb, F.Structure)
		planRun(m, "EdgeBeam", { closed = true, pts = pts }, D.beam_w, mid + hb, soffit, F.Structure)
		planRun(
			m,
			"EdgeBrass",
			{ closed = true, pts = PK.brass[i] },
			D.beam_w - KD.RECESS,
			mid - hb,
			mid + hb,
			P.Brass,
			nil,
			DECOR
		)
	end
	for _, r in K.cross do
		rect(
			B:sink(spanAt((r[1] + r[3]) / 2, (r[2] + r[4]) / 2), "Deck", true),
			"CrossBeam",
			r,
			under,
			soffit,
			F.Structure
		)
	end
	local ring = D.col_r + KD.RECESS
	for _, c in K.cols do
		local m = B:sink("Deck_" .. c[3], "Deck", true)
		local zc = under - D.cap.h
		W.cylinder(m, "Column", c[1], c[2], 0, zc, D.col_r, F.Structure)
		W.cylinder(m, "ColumnCap", c[1], c[2], zc, under, D.col_r + D.cap.grow, F.Structure)
		W.cylinder(m, "ColumnRing", c[1], c[2], 0, KD.RING_H, ring, P.Brass, DECOR)
		W.cylinder(m, "ColumnRing", c[1], c[2], zc - KD.RING_H, zc, ring, P.Brass, DECOR)
	end
	for _, run in K.guards do
		local x, y = midpoint(run.pts)
		guard(B:sink(spanAt(x, y), "Deck", true), run, DZ)
	end
	local w = PD.post.w
	local z0, z1 = DZ + D.shoe.h, DZ + D.guard_h - D.rail.h
	for _, q in PK.posts do
		W.boxAt(
			B:sink(spanAt(q[1], q[2]), "Deck", true),
			"GuardPost",
			q[1],
			q[2],
			(z0 + z1) / 2,
			w,
			w,
			z1 - z0,
			0,
			P.Fin
		)
	end
	-- bands: one COPLANAR_SET over the walk (clear of a foot's plane), those along y twice as thick as those along x
	for _, r in PK.bands do
		local t = (r[3] - r[1] > r[4] - r[2] and 1 or 2) * SET
		rect(
			B:sink(spanAt((r[1] + r[3]) / 2, (r[2] + r[4]) / 2), "Deck", true),
			"DeckBand",
			r,
			DZ + SET,
			DZ + SET + t,
			P.Stone,
			DECOR
		)
	end
	local bw = KD.BRASS_LINE
	for _, r in PK.mats do
		local m = B:sink(spanAt((r[1] + r[3]) / 2, (r[2] + r[4]) / 2), "Deck", true)
		Kit.trimRect(m, "MatRing", r, GZ + DZ + TOP, GZ + DZ + TOP + SET, bw, P.Brass, DECOR)
		rect(m, "Mat", { r[1] + bw, r[2] + bw, r[3] - bw, r[4] - bw }, DZ + TOP, DZ + TOP + SET, Kit.Finish.Mat, DECOR)
	end
	-- soffit strips {at, from, to, axis}: a strip along `axis` at `at` across it, from edge beam to edge beam
	local g, l = KD.GLOW_W / 2, PD.strip.lip
	for _, s in PK.strips do
		local function band(a0: number, a1: number): { number }
			if s[4] == "x" then
				return { s[2], s[1] + a0, s[3], s[1] + a1 }
			end
			return { s[1] + a0, s[2], s[1] + a1, s[3] }
		end
		local q = band(-g, g)
		local name = spanAt((q[1] + q[3]) / 2, (q[2] + q[4]) / 2)
		dusk(rect(B:sink(name, "DeckLights", false), "SoffitGlow", q, soffit - KD.DIFFUSER_T, soffit, P.Glow, DECOR))
		rect(B:sink(name, "Deck", true), "SoffitLip", band(-g - l, -g), soffit - PD.strip.drop, soffit, P.Hood, DECOR)
		rect(B:sink(name, "Deck", true), "SoffitLip", band(g, g + l), soffit - PD.strip.drop, soffit, P.Hood, DECOR)
	end
	-- signs {x0, y0, x1, y1, face, Korean, English}: the panel's top on the edge beam's underside, a brass line along
	-- the lettered face's lower edge
	local S = PD.sign
	for _, q in PK.signs do
		local m = B:sink(spanAt((q[1] + q[3]) / 2, (q[2] + q[4]) / 2), "Deck", true)
		local panel = W.box(m, "DeckSign", q[1], q[2], under - S.h, q[3], q[4], under, F.Blade)
		lettering(panel, Fitout.SIDE_FACE[q[5]], { q[6], q[7] }, S.pps, S.text)
		local d = KD.BRASS_LINE_D
		local r = ({
			N = { q[1], q[4], q[3], q[4] + d },
			S = { q[1], q[2] - d, q[3], q[2] },
			E = { q[3], q[2], q[3] + d, q[4] },
			W = { q[1] - d, q[2], q[1], q[4] },
		})[q[5]]
		rect(m, "DeckSignBrass", r, under - S.h, under - S.h + bw, P.Brass, DECOR)
	end
end

-- The stair's frame: the run's unit direction from its low end toward its high end, and the high edge.
local function stairFrame(rr: { number }, high: string): (Point, Point, number, number)
	local u = ({ N = { 0, 1 }, S = { 0, -1 }, E = { 1, 0 }, W = { -1, 0 } })[high]
	local lo = { (rr[1] + rr[3]) / 2 - u[1] * (rr[3] - rr[1]) / 2, (rr[2] + rr[4]) / 2 - u[2] * (rr[4] - rr[2]) / 2 }
	local len = math.abs(u[1]) * (rr[3] - rr[1]) + math.abs(u[2]) * (rr[4] - rr[2])
	local wide = math.abs(u[2]) * (rr[3] - rr[1]) + math.abs(u[1]) * (rr[4] - rr[2])
	return u, lo, len, wide
end

-- A side guard along a stair or escalator, pitched from (low end, z0) up to z1 `flat` short of the high end,
-- then level over the top tread or landing and on into the deck: its runs in the side's upright plane,
-- plumb at the foot. tail (GROUND.tails) says how it meets
-- the deck's guard: "corner", the level tail runs on to the far face of the guard across it; "inline", it
-- stops where that guard's run begins on its line.
local function pitchedGuard(
	m: Instance,
	u: Point,
	lo: Point,
	len: number,
	side: number,
	z0: number,
	z1: number,
	h: number,
	tail: string,
	flat: number
)
	local n = { u[2], -u[1] }
	local ox, oy = lo[1] + n[1] * side, lo[2] + n[2] * side
	for _, l in Base.guardLayers(0, h) do
		local mid = (l.z0 + l.z1) / 2
		local reach = len + GW / 2 + (tail == "corner" and l.w / 2 or 0)
		local a = { ox, oy, z0 + mid }
		local b = { ox + u[1] * (len - flat), oy + u[2] * (len - flat), z1 + mid }
		local c = { ox + u[1] * reach, oy + u[2] * reach, z1 + mid }
		W.run(
			m,
			l.name,
			{ a, b, c },
			{ across = l.z1 - l.z0, depth = l.w, normal = { n[1], n[2], 0 } },
			l.finish,
			{ start = { abut = 0, across = Kit.Joint.UP } }
		)
	end
end

function DistrictDeck.stairs(B: Sinks)
	for _, st in DP.STAIRS do
		local name = "Stair_" .. st.id
		local m = B:sink(name, "Deck", true)
		local u, lo, len, wide = stairFrame(st.rect, st.high)
		local z0, z1 = DP.LEVELS[st.low_level], DP.LEVELS[st.high_level]
		local n = math.floor(z1 - z0 + 0.5)
		local tread = len / n
		-- the treads stop COPLANAR_SET inside the guards' plane, so the shoes stand proud of their ends
		local half = wide / 2 - KD.COPLANAR_SET
		local px, py = -u[2], u[1] -- across the stair
		for i = 1, n do
			local a, b = (i - 1) * tread, i * tread
			local c0 = { lo[1] + u[1] * a, lo[2] + u[2] * a }
			local c1 = { lo[1] + u[1] * b, lo[2] + u[2] * b }
			local r = {
				math.min(c0[1], c1[1]) - math.abs(px) * half,
				math.min(c0[2], c1[2]) - math.abs(py) * half,
				math.max(c0[1], c1[1]) + math.abs(px) * half,
				math.max(c0[2], c1[2]) + math.abs(py) * half,
			}
			local top = z0 + i * (z1 - z0) / n
			rect(m, "Step", r, z0, top, F.Stone)
			local na = { lo[1] + u[1] * a, lo[2] + u[2] * a }
			local nb = { lo[1] + u[1] * (a + D.nosing), lo[2] + u[2] * (a + D.nosing) }
			plate(m, "Nosing", {
				math.min(na[1], nb[1]) - math.abs(px) * half,
				math.min(na[2], nb[2]) - math.abs(py) * half,
				math.max(na[1], nb[1]) + math.abs(px) * half,
				math.max(na[2], nb[2]) + math.abs(py) * half,
			}, top, F.Nosing)
		end
		for i, side in { -1, 1 } do
			pitchedGuard(m, u, lo, len, side * (wide / 2 - GW / 2), z0, z1, D.guard_h, G.tails[st.id][i], tread)
		end
	end
	-- escalators (static): truss, steps, skirts, comb and landing plates, and the stairs' guards as balustrades
	-- (so they meet the deck's guards as a stair's do)
	local E = D.esc
	for _, e in G.escalators do
		local name = "Stair_" .. e.stair
		local m = B:sink(name, "Deck", true)
		local u, lo, len, wide = stairFrame(e.rect, e.high)
		local rise = DZ
		local run = rise / math.tan(math.rad(E.slope))
		local land = (len - run) / 2
		local inner = wide - 2 * (GW + E.skirt)
		local half = wide / 2
		local px, py = -u[2], u[1]
		local function at(s: number, lat: number, z: number): Point
			return { lo[1] + u[1] * s + px * lat, lo[2] + u[2] * s + py * lat, z }
		end
		-- landings and comb plates at both ends (flat), the truss under the incline
		-- the landings and the truss stop COPLANAR_SET inside the guards' outer faces
		local inset = half - KD.COPLANAR_SET
		local function span(s0: number, s1: number): { number }
			local a, b = at(s0, -inset, 0), at(s1, inset, 0)
			return { math.min(a[1], b[1]), math.min(a[2], b[2]), math.max(a[1], b[1]), math.max(a[2], b[2]) }
		end
		plate(m, "EscalatorComb", span(0, land), 0, F.Steel)
		rect(m, "EscalatorLanding", span(len - land, len), rise - D.slab_t, rise, F.Steel)
		-- the truss a further COPLANAR_SET inside the landings' sides
		slope(
			m,
			"EscalatorTruss",
			at(land, 0, -D.slab_t / 2),
			at(len - land, 0, rise - D.slab_t / 2),
			2 * (inset - KD.COPLANAR_SET),
			D.slab_t,
			F.Metal
		)
		local steps = math.floor(rise / E.rise + 0.5)
		local depth = run / steps
		for i = 1, steps do
			local s = land + (i - 0.5) * depth
			local c = at(s, 0, (i - 1) * E.rise)
			W.boxAt(
				m,
				"EscalatorStep",
				c[1],
				c[2],
				(i - 0.5) * E.rise,
				math.abs(u[1]) * depth + math.abs(px) * inner,
				math.abs(u[2]) * depth + math.abs(py) * inner,
				E.rise,
				0,
				F.Grate
			)
		end
		for _, side in { -1, 1 } do
			local slat = side * (half - GW - E.skirt / 2)
			slope(
				m,
				"EscalatorSkirt",
				at(land, slat, E.skirt),
				at(len - land, slat, rise + E.skirt),
				E.skirt,
				E.skirt * 2,
				F.Steel
			)
			pitchedGuard(
				m,
				u,
				lo,
				len,
				side * (half - GW / 2),
				0,
				rise,
				D.guard_h,
				G.tails[e.stair .. " escalator"][side < 0 and 1 or 2],
				land
			)
		end
	end
end

return table.freeze(DistrictDeck)
