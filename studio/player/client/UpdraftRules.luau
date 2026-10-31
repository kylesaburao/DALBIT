-- The updraft's rules (brief 30; Kit.Updraft, README section 32): pure Luau on plain values, shared by the server
-- (ServerScriptService.DalbitPlayer.Updraft: the edges from the plans, the gusts it announces, the net), the client
-- (ReplicatedStorage.DalbitPlayer.Updraft: the carry it drives, the sound and streaks it plays) and the offline tests
-- (studio/player/tests/updraft.luau).
-- An edge is a fall edge's guard as a straight run in plan terms: it runs along plan x (axis "x", its line a plan y) or
-- along plan y (axis "y", its line a plan x), `out` (+1 or -1) is the plan direction across it that leads outward.
-- In an edge's own terms a point is (a, o, h): a along the edge, o out past the guard's centre line (negative inside),
-- h up from the edge's floor.
-- Fields: name, owner (OwnerBuilding or OwnerSkyGarden: the model whose presence makes it live), axis, line, out, a0
-- and a1 (the open span along it), floor (the plan z of the walking level inside it), guardTop (the plan z of its
-- top), ceil (the plan z the band reaches up to: the opening's head), outer (o of the guard's outer face), inner (how
-- far inside the line pieces at the guard's height stand: the shoe, the portal's lean rail), slab (o of the floor
-- slab's outer edge).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.UpdraftRules. Mirror of studio/player/client/UpdraftRules.luau in the
-- project folder.
local UpdraftRules = {}

-- the published fields of an edge, by type (UpdraftRules.fromConfig)
UpdraftRules.STRINGS = { "name", "owner", "axis" }
UpdraftRules.NUMBERS = { "line", "out", "a0", "a1", "floor", "guardTop", "ceil", "outer", "inner", "slab" }

-- The fall edges, from the plans: plan = Plan, detail = Kit.Detail, sky = SkyGardenPlan.
--   The main floor's portal ends (Systems.Portal's two Facade.portalEnd): the glass balustrade on its shoe
--   BALUSTRADE_INSET in from the plate edge, between the portal's glass lines (INT_X, PORTAL_X1), on the main floor,
--   open up to the soffit; the lean rail (Plan.LEAN_RAILS) on its inside.
--   The Sky Garden's guard ring (SkyGarden.guards: SG.GUARD round SG.GUARD.rect, the shoe inside the rect's edge, the
--   glass on its centre line), one edge a side, open up to the garden's ceiling (SG.CEIL): the west side is the
--   observation deck; a side the deck (SG.DECK) reaches has the deck's top as its floor, the others the garden's floor.
function UpdraftRules.edges(plan, detail, sky)
	local list = {}
	local shoeHalf = detail.SHOE_D / 2
	local outer = math.max(detail.SHOE_D, detail.GLASS_T) / 2
	for _, e in { { "PortalSouth", 0, 1 }, { "PortalNorth", plan.PLATE, -1 } } do
		local edgeY, inward = e[2], e[3]
		local line = edgeY + inward * plan.BALUSTRADE_INSET
		local inner = shoeHalf
		for _, r in plan.LEAN_RAILS do
			if r[2] <= line and line <= r[4] then
				inner = math.max(inner, line - r[2], r[4] - line)
			end
		end
		table.insert(list, {
			name = e[1], owner = "OwnerBuilding", axis = "x", line = line, out = -inward,
			a0 = plan.INT_X, a1 = plan.PORTAL_X1, floor = plan.Z_MAIN, guardTop = plan.Z_MAIN + plan.BALUSTRADE_H,
			ceil = plan.Z_SOFFIT, outer = outer, inner = inner, slab = plan.BALUSTRADE_INSET,
		})
	end
	local g = sky.GUARD
	local r = g.rect
	local half = g.shoe / 2
	local deck = sky.DECK.rect
	local deckTop = sky.Z + sky.DECK.rise
	-- a side: its name, axis, the rect's edge on it, outward, and whether the deck reaches its guard
	for _, s in {
		{ "SkyGardenSouth", "x", r[2], -1, deck[2] <= r[2] + g.shoe },
		{ "SkyGardenNorth", "x", r[4], 1, deck[4] >= r[4] - g.shoe },
		{ "ObservationDeck", "y", r[1], -1, deck[1] <= r[1] + g.shoe },
		{ "SkyGardenEast", "y", r[3], 1, deck[3] >= r[3] - g.shoe },
	} do
		local a0, a1 = r[1], r[3]
		if s[2] == "y" then
			a0, a1 = r[2], r[4]
		end
		table.insert(list, {
			name = s[1], owner = "OwnerSkyGarden", axis = s[2], line = s[3] - s[4] * half, out = s[4],
			a0 = a0, a1 = a1, floor = if s[5] then deckTop else sky.Z, guardTop = sky.Z + g.top, ceil = sky.CEIL,
			outer = half, inner = half, slab = half,
		})
	end
	return list
end

-- An edge from `get`, which reads its published fields by name (an attribute reader of its Configuration).
function UpdraftRules.fromConfig(get: (string) -> any)
	local e = {}
	for _, k in UpdraftRules.STRINGS do
		e[k] = get(k)
	end
	for _, k in UpdraftRules.NUMBERS do
		e[k] = get(k)
	end
	return e
end

-- a plan point in edge e's terms, and back
function UpdraftRules.toLocal(e, x: number, y: number, z: number): (number, number, number)
	local along, across = x, y
	if e.axis == "y" then
		along, across = y, x
	end
	return along, (across - e.line) * e.out, z - e.floor
end

function UpdraftRules.toPlan(e, a: number, o: number, h: number): (number, number, number)
	local across = e.line + o * e.out
	if e.axis == "y" then
		return across, a, e.floor + h
	end
	return a, across, e.floor + h
end

-- a plan vector in edge e's terms, and back (no offset)
function UpdraftRules.vecLocal(e, dx: number, dy: number, dz: number): (number, number, number)
	if e.axis == "y" then
		return dy, dx * e.out, dz
	end
	return dx, dy * e.out, dz
end

function UpdraftRules.vecPlan(e, va: number, vo: number, vh: number): (number, number, number)
	if e.axis == "y" then
		return vo * e.out, va, vh
	end
	return va, vo * e.out, vh
end

-- where a body at `a` along edge e is set down: ReturnInset inside its line, SetSide in from its span's ends, on the
-- floor (h 0)
function UpdraftRules.returnPoint(e, K, a: number): (number, number, number)
	return math.clamp(a, e.a0 + K.SetSide, e.a1 - K.SetSide), -K.ReturnInset, 0
end

-- The zone a root at plan (x, y, z) is in, of the live edges (an edge whose `live` is false is skipped), or nil:
--   Band: past the guard's outer face by BodyHalf, out to BandOut, along the span and BandSide past its ends, from
--         NetDepth under the floor up to the edge's ceil;
--   Net:  as far out as NetOut, along the span and NetOut past its ends, from NetDepth under the floor down to
--         netBottom (the district's reach: the street's players are never netted); Direct instead when the set-down
--         point is further than GustReach.
-- A band beats a net; among several, the nearest set-down point wins. Returns { kind, edge, a, o, h (the root in the
-- edge's terms), ra, ro (its set-down point), dist (to it) }.
function UpdraftRules.zoneOf(edges, K, x: number, y: number, z: number, netBottom: number)
	local best
	for _, e in edges do
		if e.live == false then
			continue
		end
		local a, o, h = UpdraftRules.toLocal(e, x, y, z)
		if o < e.outer + K.BodyHalf then
			continue
		end
		local band = a >= e.a0 - K.BandSide and a <= e.a1 + K.BandSide and o <= K.BandOut and h >= -K.NetDepth
			and z <= e.ceil
		local net = not band and h < -K.NetDepth and z >= netBottom and o <= K.NetOut and a >= e.a0 - K.NetOut
			and a <= e.a1 + K.NetOut
		if band or net then
			local ra, ro, rh = UpdraftRules.returnPoint(e, K, a)
			local dist = math.sqrt((a - ra) ^ 2 + (o - ro) ^ 2 + (h - rh) ^ 2)
			local better = not best or (band and best.kind ~= "Band") or ((band == (best.kind == "Band")) and dist < best.dist)
			if better then
				local kind = if band then "Band" elseif dist <= K.GustReach then "Net" else "Direct"
				best = { kind = kind, edge = e, a = a, o = o, h = h, ra = ra, ro = ro, dist = dist }
			end
		end
	end
	return best
end

-- the cubic Hermite from p0 (slope m0) to p1 (slope m1) over u 0..1: its value and its slope per u
local function hermite(p0: number, m0: number, p1: number, m1: number, u: number): (number, number)
	local u2, u3 = u * u, u * u * u
	local v = (2 * u3 - 3 * u2 + 1) * p0 + (u3 - 2 * u2 + u) * m0 + (-2 * u3 + 3 * u2) * p1 + (u3 - u2) * m1
	local d = (6 * u2 - 6 * u) * p0 + (3 * u2 - 4 * u + 1) * m0 + (-6 * u2 + 6 * u) * p1 + (3 * u2 - 2 * u) * m1
	return v, d
end

-- an axis's move within a phase: p0 at velocity v0 to p1 at rest, over the phase's share from..to (still before and
-- after it); T is the phase's time
local function move(p0: number, v0: number, p1: number, T: number, from: number?, to: number?)
	local f, t = from or 0, to or 1
	return { p0 = p0, m0 = v0 * (t - f) * T, p1 = p1, from = f, to = t }
end

local function hold(p: number)
	return move(p, 0, p, 1)
end

-- an axis's value and velocity at u (0..1) of a phase of time T
local function axis(m, u: number, T: number): (number, number)
	if u <= m.from then
		return m.p0, if m.from == 0 then m.m0 / ((m.to - m.from) * T) else 0
	elseif u >= m.to then
		return m.p1, 0
	end
	local span = m.to - m.from
	local v, d = hermite(m.p0, m.m0, m.p1, 0, (u - m.from) / span)
	return v, d / (span * T)
end

-- the u (0..1) at which the ease 3u^2 - 2u^3 reaches s (0..1)
local function easeAt(s: number): number
	local lo, hi = 0, 1
	for _ = 1, 40 do
		local mid = (lo + hi) / 2
		if 3 * mid * mid - 2 * mid * mid * mid < s then
			lo = mid
		else
			hi = mid
		end
	end
	return (lo + hi) / 2
end

local function clampSpeed(v: number, K): number
	return math.clamp(v, -K.EntrySpeedMax, K.EntrySpeedMax)
end

-- The carry for zone z (UpdraftRules.zoneOf, kind Band or Net) of a body whose root stands rootUp over its feet,
-- entering at velocity (va, vo, vh) in the edge's terms. Three phases:
--   out: a Band carry's outward run is braked to rest over OutTime (a run at vo goes vo * OutTime / 2 further, to at
--        most OutMax past the line unless it is further already, at least clear of the slab's edge) while the body
--        lifts Lift over its entry, at least clear of the guard's top; a Net gust rises to clear the guard over its
--        distance at NetSpeed (OutTime to NetRiseMax), clearing the slab's edge in its first half;
--   hang: still for HangTime (NetHang);
--   back: eased inward to its set-down point over BackTime, holding its height until it is inside the guard's inner
--        pieces by BodyHalf, then eased down to SetDrop over standing height.
-- Returns { phases = { { t0, T, a, o, h } }, duration, kind }.
function UpdraftRules.carry(z, K, rootUp: number, va: number, vo: number, vh: number)
	local e = z.edge
	va, vo, vh = clampSpeed(va, K), clampSpeed(vo, K), clampSpeed(vh, K)
	local a0, o0, h0 = z.a, z.o, z.h
	local hClear = e.guardTop - e.floor + K.Clear + rootUp
	local oMin = math.max(o0, e.slab + K.BodyHalf + K.Clear)
	local net = z.kind == "Net"
	local T1
	if net then
		local reach = math.sqrt((math.max(oMin, o0) - o0) ^ 2 + (hClear - h0) ^ 2)
		T1 = math.clamp(reach / K.NetSpeed, K.OutTime, K.NetRiseMax)
	else
		T1 = K.OutTime
	end
	local a1 = a0 + math.clamp(va * T1 / 2, -K.OutMax, K.OutMax)
	local o1 = math.max(oMin, math.min(o0 + vo * T1 / 2, math.max(K.OutMax, o0)))
	local h1 = if net then hClear else math.max(h0 + K.Lift, hClear)
	local out = {
		T = T1,
		a = move(a0, va, a1, T1),
		o = if net then move(o0, vo, o1, T1, 0, 0.5) else move(o0, vo, o1, T1),
		h = move(h0, vh, h1, T1),
	}
	local T2 = if net then K.NetHang else K.HangTime
	local hang = { T = T2, a = hold(a1), o = hold(o1), h = hold(h1) }
	local ra = math.clamp(a1, e.a0 + K.SetSide, e.a1 - K.SetSide)
	local ro = -K.ReturnInset
	local oc = -(e.inner + K.BodyHalf)
	local uc = easeAt((o1 - oc) / (o1 - ro))
	local T3 = K.BackTime
	local back = {
		T = T3,
		a = move(a1, 0, ra, T3),
		o = move(o1, 0, ro, T3),
		h = move(h1, 0, rootUp + K.SetDrop, T3, uc, 1),
	}
	local phases, t0 = {}, 0
	for _, p in { out, hang, back } do
		p.t0 = t0
		table.insert(phases, p)
		t0 += p.T
	end
	return { phases = phases, duration = t0, kind = z.kind }
end

-- A carry's point and velocity at t seconds (clamped to its span), in its edge's terms: a, o, h, va, vo, vh.
function UpdraftRules.sample(path, t: number): (number, number, number, number, number, number)
	local p = path.phases[#path.phases]
	for _, q in path.phases do
		if t < q.t0 + q.T then
			p = q
			break
		end
	end
	local u = math.clamp((t - p.t0) / p.T, 0, 1)
	local a, va = axis(p.a, u, p.T)
	local o, vo = axis(p.o, u, p.T)
	local h, vh = axis(p.h, u, p.T)
	return a, o, h, va, vo, vh
end

-- A gust's sound and streak times by kind (a Band carry's, a Net gust's at its longest, a Direct set-down's): its
-- rise (the sound swells over it), its total and its fade (over the set-down).
function UpdraftRules.gust(kind: string, K): { rise: number, total: number, fade: number }
	if kind == "Net" then
		return { rise = K.NetRiseMax, total = K.NetRiseMax + K.NetHang + K.BackTime, fade = K.BackTime }
	elseif kind == "Direct" then
		return { rise = K.OutTime, total = K.OutTime + K.BackTime, fade = K.BackTime }
	end
	return { rise = K.OutTime, total = K.OutTime + K.HangTime + K.BackTime, fade = K.BackTime }
end

-- The gust's sound at t seconds into gust g: its volume's share (swelling over the rise, fading over the fade, 0
-- after) and its pitch (SoundPitchFrom to SoundPitchTo over the rise).
function UpdraftRules.envelope(g, K, t: number): (number, number)
	local share = math.clamp(t / g.rise, 0, 1)
	local level = math.min(share, math.clamp((g.total - t) / g.fade, 0, 1))
	return level, K.SoundPitchFrom + (K.SoundPitchTo - K.SoundPitchFrom) * share
end

-- A streak at `age` seconds: how far it has risen and its transparency (fading in from 1 to StreakTransparency at
-- mid-life and out again; 1 outside its life).
function UpdraftRules.streak(age: number, K): (number, number)
	if age < 0 or age > K.StreakLife then
		return K.StreakSpeed * math.max(age, 0), 1
	end
	return K.StreakSpeed * age, 1 - (1 - K.StreakTransparency) * math.sin(math.pi * age / K.StreakLife)
end

return UpdraftRules
