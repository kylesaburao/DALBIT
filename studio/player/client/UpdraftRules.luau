--!strict
-- The updraft's rules (brief 30; Kit.Updraft, README section 32): pure Luau on plain values, shared by the server
-- (ServerScriptService.DalbitPlayer.Updraft: the edges from the plans, the gusts it announces, the net), the client
-- (ReplicatedStorage.DalbitPlayer.Updraft: the carry it drives, the sound and streaks it plays) and the offline tests
-- (studio/player/tests/updraft.luau).
-- An edge is a fall edge's guard as a straight run in its owner's plan terms, UpdraftEdge.Edge (the sibling module
-- names its fields and its frame: a point on the guard's centre line, the unit directions along it and outward; a
-- point in its terms is (a, o, h), along, out past the centre line, up from its floor). The edges (UpdraftRules.edges):
-- GUST's ring (UpdraftRing, Kit.Updraft.Ring: the rail round block 2's band outside J, owner the Building, each run
-- catching only in its own sector from GUST's axis) and SKY GATE's park's open guards (UpdraftRules.parkEdges). Inside
-- GUST's junction storey (J, its court, the hall, the park round MOONLIGHT and the building in it) nothing is caught
-- (brief 66 21.37, the user: "just disable the safety lift inside gust skyfloor entirely"): every root there is inside
-- the ring's rail. Then the stand boxes' faces (UpdraftStand: a box of extra standing ground past a guard, a sky car
-- bay's deck, joins the Spared lists of the edges it meets and adds its own faces, each catching only where its
-- owner's other edges already have the root outside).
-- A sky car rider is never caught (UpdraftRules.exempt): both scripts skip a player whose seat carries one of
-- Kit.Updraft.ExemptSeatTags.
-- Each owner has its own frame (a BuildingFrame Frame): the Building's is the building frame (plate terms), the park's
-- SKY GATE's park page's FRAME, in which the park's guards run along plan x. A root's place is given in each owner's
-- plan terms (Places: Owner key -> { x, y, z }, the world point taken into the owner's frame), and so is the net's
-- bottom (Heights: Owner key -> a plan z): each edge reads its own owner's, so zoneOf, pastGuard and atRow test it in
-- its owner's frame. The callers keep one Places table and refill it, so a frame allocates nothing.
-- UpdraftRules.Kind names the zones (Band, Net, Direct: UpdraftRules.zoneOf's kinds), UpdraftRules.Owner the Kit.Updraft
-- keys an edge's owner is (OwnerBuilding, OwnerPark), UpdraftRules.Axis the park page's axes (x, y),
-- UpdraftRules.Child its published children's kinds (Spared) and UpdraftRules.Verdict the server's verdicts on a
-- client's Direct request (UpdraftRules.settle). The edge's frame (toLocal, toPlan, vecLocal, vecPlan) is
-- UpdraftEdge's, re-exported here.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.UpdraftRules. Mirror of studio/player/client/UpdraftRules.luau in the
-- project folder.
local UpdraftEdge = require("./UpdraftEdge")
local UpdraftRing = require("./UpdraftRing")
local UpdraftStand = require("./UpdraftStand")

local UpdraftRules = {}

-- Kit.Updraft (or a test's own table of its shape), read by name; the plans (Kit.Detail) the same
export type Tuning = { [string]: any }
export type PlanData = { [string]: any }
-- the part of SKY GATE's park page the edges are made from (SkyGateParkPlan's GUARD, DECK, EDGES and BOX), park-local
export type Rect = { x0: number, y0: number, x1: number, y1: number }
export type Park = {
	GUARD: { rect: Rect, shoe: number, top: number },
	DECK: { rect: Rect, rise: number },
	EDGES: { { axis: string, line: number, out: number, a0: number, a1: number } },
	BOX: { x0: number, y0: number, z0: number, x1: number, y1: number, z1: number },
}

UpdraftRules.Kind = table.freeze({ Band = "Band", Net = "Net", Direct = "Direct" })
UpdraftRules.Owner = table.freeze({ Building = "OwnerBuilding", Park = "OwnerPark" })
-- the park's edges' names: this then the edge's place in the page's EDGES (ParkEdge1, ParkEdge2)
UpdraftRules.ParkEdge = "ParkEdge"
-- the stand boxes' edges' names: this, the stand's place in its list, then UpdraftStand.Face and the face's number
-- (Stand1Face1)
UpdraftRules.StandEdge = "Stand"
UpdraftRules.Axis = table.freeze({ X = "x", Y = "y" })
-- an edge's published child Configurations by kind, in their CHILD field (UpdraftRules.fromConfig): a spared box,
-- its Configuration named its kind and its number
UpdraftRules.Child = table.freeze({ Spared = "Spared" })
UpdraftRules.CHILD = "child"
-- UpdraftRules.settle's verdicts on a client's pending Direct request
UpdraftRules.Verdict = table.freeze({
	Play = "Play", -- a set-down the server saw: announce its gust
	Covered = "Covered", -- a gust already runs for this body (announced by the scan): nothing lost
	Unseen = "Unseen", -- no scan saw the body out past a guard just before: refused
	NotSetDown = "NotSetDown", -- no scan saw the body on a set-down row within NetLatency: refused
})
local KIND, OWNER, AXIS = UpdraftRules.Kind, UpdraftRules.Owner, UpdraftRules.Axis
-- the order in which a stand box takes its owner among those whose edges it meets (UpdraftStand.join)
UpdraftRules.StandOwners = table.freeze({ OWNER.Building, OWNER.Park })

export type Edge = UpdraftEdge.Edge
export type Spared = UpdraftEdge.Spared
export type Stand = UpdraftStand.Stand
export type StandReport = UpdraftStand.Report
-- a root's place, and a height, in each owner's plan terms (UpdraftRules.Owner key -> { x, y, z }, -> a plan z)
export type Places = { [string]: { number } }
export type Heights = { [string]: number }
export type Zone = {
	kind: string,
	edge: Edge,
	a: number,
	o: number,
	h: number,
	ra: number,
	ro: number,
	rh: number,
	dist: number,
}
export type Move = { p0: number, m0: number, p1: number, from: number, to: number }
export type Phase = { T: number, t0: number, a: Move, o: Move, h: Move }
export type Path = { phases: { Phase }, duration: number, kind: string, ra: number, ro: number, rh: number }
export type Gust = { rise: number, total: number, fade: number }
-- a player's announcement record on the server: its last gust's end, the last scan times it was seen out past a live
-- guard (UpdraftRules.pastGuard) and on a set-down row (UpdraftRules.atRow) while no gust ran, and the time of its
-- client's pending Direct request
export type Announcements = { busyUntil: number, outAt: number?, rowAt: number?, requested: number? }

-- the published fields of an edge, by type (a hub's cx and cy absent where it has none, stand absent but on a stand
-- box's face), and of each spared box (its ux and uy absent where it lies along plan x and y) (UpdraftRules.fromConfig)
UpdraftRules.STRINGS = { "name", "owner" }
UpdraftRules.FLAGS = { "stand" }
UpdraftRules.NUMBERS = {
	"x",
	"y",
	"ux",
	"uy",
	"nx",
	"ny",
	"a0",
	"a1",
	"floor",
	"guardTop",
	"ceil",
	"outer",
	"inner",
	"slab",
	"slope",
	"stepA0",
	"stepA1",
	"stepRise",
	"cx",
	"cy",
}
UpdraftRules.SPARED = { "x0", "y0", "z0", "x1", "y1", "z1" }
-- a spared box's axis, published only where it has one (a stand box's footprint)
UpdraftRules.SPARED_AXIS = { "ux", "uy" }

-- SKY GATE's park's fall edges, from its page (park-local terms): one per EDGES entry, along its axis (the page's x or
-- y), its line (the guard's centre line) a plan y or x, its outward side and open span the page's; its floor the
-- park's datum (z 0), its guard GUARD.top high on a GUARD.shoe-deep shoe (outer, inner and slab half the shoe), open up
-- to the visit box's top (BOX.z1). Where the deck (DECK.rect) reaches the guard, within the shoe and the kit's joint
-- tolerance (detail.JOINT), the deck's span along the edge is a step DECK.rise up. Level, with no hub and no spared
-- box.
function UpdraftRules.parkEdges(park: Park, detail: PlanData): { Edge }
	local list: { Edge } = {}
	local tol = detail.JOINT -- page values meet within the kit's joint tolerance
	local g, d = park.GUARD, park.DECK
	local half = g.shoe / 2
	for i, pe in park.EDGES do
		-- the deck's span along the edge and across it, and the edge's frame: along plan x its line a plan y, along
		-- plan y its line a plan x, a measured from the plan's origin
		local along0, along1, across0, across1 = d.rect.x0, d.rect.x1, d.rect.y0, d.rect.y1
		local x, y, ux, uy, nx, ny = 0, pe.line, 1, 0, 0, pe.out
		if pe.axis == AXIS.Y then
			along0, along1, across0, across1 = d.rect.y0, d.rect.y1, d.rect.x0, d.rect.x1
			x, y, ux, uy, nx, ny = pe.line, 0, 0, 1, pe.out, 0
		end
		local reaches = if pe.out > 0 then across1 >= pe.line - half - tol else across0 <= pe.line + half + tol
		table.insert(list, {
			name = UpdraftRules.ParkEdge .. i,
			owner = OWNER.Park,
			x = x,
			y = y,
			ux = ux,
			uy = uy,
			nx = nx,
			ny = ny,
			a0 = pe.a0,
			a1 = pe.a1,
			floor = 0,
			guardTop = g.top,
			ceil = park.BOX.z1,
			outer = half,
			inner = half,
			slab = half,
			slope = 0,
			stepA0 = along0,
			stepA1 = if reaches then along1 else along0,
			stepRise = d.rise,
			spared = {},
		})
	end
	return list
end

-- The fall edges: detail = Kit.Detail, park = SKY GATE's park page (nil without one), K = Kit.Updraft, stands the
-- stand boxes (each in every owner's terms; nil or empty for none). SKY GATE's park's open edges
-- (UpdraftRules.parkEdges), in the park's own frame, then GUST's ring (UpdraftRing.edges on K.Ring, owner the
-- Building, in plate terms), then the stands' faces (UpdraftStand.join, which first joins each stand to the Spared
-- lists of the edges it meets, its owner by StandOwners). Returns the edges and the stands' report (the boxes left
-- out, and those that met more than one owner), for the caller to warn.
function UpdraftRules.edges(detail: PlanData, park: Park?, K: Tuning, stands: { Stand }?): ({ Edge }, StandReport)
	local list: { Edge } = if park ~= nil then UpdraftRules.parkEdges(park, detail) else {}
	for _, e in UpdraftRing.edges(K.Ring, OWNER.Building) do
		table.insert(list, e)
	end
	local faces, report = UpdraftStand.join(list, stands or {}, K, UpdraftRules.StandEdge, UpdraftRules.StandOwners)
	for _, e in faces do
		table.insert(list, e)
	end
	return list, report
end

-- Resolve each represented owner once per scan, including missing roots. Publish in edge order,
-- including the first false so a client can distinguish an absent owner from an unset flag.
function UpdraftRules.refreshLive(edges: { Edge }, resolveOwner: (string) -> boolean, publish: (Edge, boolean) -> ())
	local owners: { [string]: boolean } = {}
	for _, e in edges do
		local live = owners[e.owner]
		if live == nil then
			live = resolveOwner(e.owner)
			owners[e.owner] = live
		end
		if live ~= e.live then
			e.live = live
			publish(e, live)
		end
	end
end

-- Whether a player seated on a seat with seatTags (its CollectionService tags; nil when not seated) is exempt from
-- the updraft: never caught, carried, netted or set down, at any edge. exemptTags = Kit.Updraft.ExemptSeatTags (a sky
-- car's seats: the car flies out past the guards).
function UpdraftRules.exempt(seatTags: { string }?, exemptTags: { string }): boolean
	if seatTags == nil then
		return false
	end
	for _, tag in seatTags do
		if table.find(exemptTags, tag) ~= nil then
			return true
		end
	end
	return false
end

-- An edge from `get`, which reads its published fields by name (an attribute reader of its Configuration), and
-- `children`, a reader per child Configuration: a spared box's (its CHILD field Child.Spared) of the SPARED fields;
-- any other kind is an error.
function UpdraftRules.fromConfig(get: (string) -> any, children: { (string) -> any }): Edge
	local e: { [string]: any } = { spared = {} }
	for _, k in UpdraftRules.STRINGS do
		e[k] = get(k)
	end
	for _, k in UpdraftRules.NUMBERS do
		e[k] = get(k)
	end
	for _, k in UpdraftRules.FLAGS do
		e[k] = get(k)
	end
	for _, cget in children do
		local kind = cget(UpdraftRules.CHILD)
		if kind ~= UpdraftRules.Child.Spared then
			error("UpdraftRules.fromConfig: edge " .. tostring(e.name) .. " has a child of kind " .. tostring(kind))
		end
		local q: { [string]: any } = {}
		for _, k in UpdraftRules.SPARED do
			q[k] = cget(k)
		end
		for _, k in UpdraftRules.SPARED_AXIS do
			q[k] = cget(k)
		end
		table.insert(e.spared, q)
	end
	return e :: Edge
end

-- a stand box in one owner's plan terms, from its centre, its three axes (plan vectors) and its size along each
-- (UpdraftStand.box), for the server to build UpdraftRules.edges' stands
UpdraftRules.standBox = UpdraftStand.box

-- an edge's frame (UpdraftEdge's)
UpdraftRules.toLocal = UpdraftEdge.toLocal
UpdraftRules.toPlan = UpdraftEdge.toPlan
UpdraftRules.vecLocal = UpdraftEdge.vecLocal
UpdraftRules.vecPlan = UpdraftEdge.vecPlan

-- the floor's height over edge e's floor for a body (BodyHalf either side) at `a` along it: its slope's rise there
-- (a held to the span), and its step's rise where the body stands on any of the step
function UpdraftRules.floorAt(e: Edge, K: Tuning, a: number): number
	local rise = e.slope * math.clamp(a, e.a0, e.a1)
	if e.stepRise > 0 and a + K.BodyHalf > e.stepA0 and a - K.BodyHalf < e.stepA1 then
		return rise + e.stepRise
	end
	return rise
end

-- where a body at `a` along edge e is set down: ReturnInset inside its line, at `a` clamped to SetSide in from its
-- span's ends, on the floor there (UpdraftRules.floorAt). Returns a, o, h.
function UpdraftRules.returnPoint(e: Edge, K: Tuning, a: number): (number, number, number)
	local best = math.clamp(a, e.a0 + K.SetSide, e.a1 - K.SetSide)
	return best, -K.ReturnInset, UpdraftRules.floorAt(e, K, best)
end

-- Whether edge e may catch a root at p (its place in e's owner's plan terms): in its sector and inside none of its
-- spared boxes (UpdraftEdge.catches).
function UpdraftRules.catches(e: Edge, p: { number }): boolean
	return UpdraftEdge.catches(e, p[1], p[2], p[3])
end

-- Whether edge e of edges may catch a root at p: UpdraftRules.catches, and for a stand box's face only where its
-- owner's other edges have the root outside their guards (UpdraftStand.outside)
local function takes(edges: { Edge }, e: Edge, p: { number }): boolean
	return UpdraftRules.catches(e, p) and (e.stand ~= true or UpdraftStand.outside(edges, e.owner, p[1], p[2]))
end

-- The zone a root at `at` (its place in each owner's terms), standing rootUp over its feet, is in, of the live edges
-- (an edge whose `live` is false is skipped; each reads the place and netBottom in its owner's terms; a root the edge
-- doesn't take, UpdraftRules.catches and a stand face's outside rule, is never in its zones), or nil:
--   Band: past the guard's outer face by BodyHalf, out to BandOut, along the span and BandSide past its ends, from
--         NetDepth under the floor up to the edge's ceil;
--   Net:  as far out as NetOut, along the span and NetOut past its ends, from NetDepth under the floor down to where
--         the feet are over netBottom (the highest head the street reaches: no one on the street or its deck, even
--         on a prop a body tall, is netted); Direct instead when the set-down point is further than GustReach.
-- A band beats a net; among several, the nearest set-down point wins. Returns { kind, edge, a, o, h (the root in the
-- edge's terms), ra, ro, rh (its set-down point), dist (to it) }.
function UpdraftRules.zoneOf(edges: { Edge }, K: Tuning, at: Places, netBottom: Heights, rootUp: number): Zone?
	local best: Zone? = nil
	for _, e in edges do
		if e.live == false then
			continue
		end
		local p = at[e.owner]
		local z = p[3]
		if not takes(edges, e, p) then
			continue
		end
		local a, o, h = UpdraftEdge.toLocal(e, p[1], p[2], z)
		local past = o >= e.outer + K.BodyHalf
		local band = past
			and a >= e.a0 - K.BandSide
			and a <= e.a1 + K.BandSide
			and o <= K.BandOut
			and h >= -K.NetDepth
			and z <= e.ceil
		local net = past
			and not band
			and h < -K.NetDepth
			and z - rootUp > netBottom[e.owner]
			and o <= K.NetOut
			and a >= e.a0 - K.NetOut
			and a <= e.a1 + K.NetOut
		if band or net then
			local ra, ro, rh = UpdraftRules.returnPoint(e, K, a)
			local dist = math.sqrt((a - ra) ^ 2 + (o - ro) ^ 2 + (h - rh) ^ 2)
			local better = best == nil
				or (band and best.kind ~= KIND.Band)
				or ((band == (best.kind == KIND.Band)) and dist < best.dist)
			if better then
				local kind = if band then KIND.Band elseif dist <= K.GustReach then KIND.Net else KIND.Direct
				local zone: Zone =
					{ kind = kind, edge = e, a = a, o = o, h = h, ra = ra, ro = ro, rh = rh, dist = dist }
				best = zone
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
local function move(p0: number, v0: number, p1: number, T: number, from: number?, to: number?): Move
	local f: number, t: number = from or 0, to or 1
	return { p0 = p0, m0 = v0 * (t - f) * T, p1 = p1, from = f, to = t }
end

local function hold(p: number): Move
	return move(p, 0, p, 1)
end

-- an axis's value and velocity at u (0..1) of a phase of time T
local function axis(m: Move, u: number, T: number): (number, number)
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

local function clampSpeed(v: number, K: Tuning): number
	return math.clamp(v, -K.EntrySpeedMax, K.EntrySpeedMax)
end

-- The carry for zone z (UpdraftRules.zoneOf, kind Band or Net) of a body whose root stands rootUp over its feet,
-- entering at velocity (va, vo, vh) in the edge's terms. Three phases:
--   out: a Band carry's outward run is braked to rest over OutTime (a run at vo goes vo * OutTime / 2 further, to at
--        most OutMax past the line unless it is further already, at least clear of the slab's edge) while the body
--        lifts Lift over its entry, at least clear of the edge's guardTop by Clear; a Net
--        gust rises to clear it over its distance at NetSpeed (OutTime to NetRiseMax), standing off the slab's edge
--        within NetOutShare of its rise;
--   hang: still for HangTime (NetHang);
--   back: eased inward to its set-down point (UpdraftRules.returnPoint) over BackTime, holding its height while it
--        moves along onto it and until it is inside the guard's inner face by BodyHalf, then eased down to SetDrop
--        over standing height on the floor there.
-- Returns { phases = { { t0, T, a, o, h } }, duration, kind }.
function UpdraftRules.carry(z: Zone, K: Tuning, rootUp: number, va: number, vo: number, vh: number): Path
	local e = z.edge
	va, vo, vh = clampSpeed(va, K), clampSpeed(vo, K), clampSpeed(vh, K)
	local a0, o0, h0 = z.a, z.o, z.h
	local hClear = e.guardTop - e.floor + K.Clear + rootUp
	local oMin = math.max(o0, e.slab + K.BodyHalf + K.Clear)
	local net = z.kind == KIND.Net
	local T1: number
	if net then
		local reach = math.sqrt((math.max(oMin, o0) - o0) ^ 2 + (hClear - h0) ^ 2)
		T1 = math.clamp(reach / K.NetSpeed, K.OutTime, K.NetRiseMax)
	else
		T1 = K.OutTime
	end
	local a1 = a0 + math.clamp(va * T1 / 2, -K.OutMax, K.OutMax)
	local o1 = math.max(oMin, math.min(o0 + vo * T1 / 2, math.max(K.OutMax, o0)))
	local h1 = if net then hClear else math.max(h0 + K.Lift, hClear)
	local out: Phase = {
		T = T1,
		t0 = 0,
		a = move(a0, va, a1, T1),
		o = if net then move(o0, vo, o1, T1, 0, K.NetOutShare) else move(o0, vo, o1, T1),
		h = move(h0, vh, h1, T1),
	}
	local T2: number = if net then K.NetHang else K.HangTime
	local hang: Phase = { T = T2, t0 = 0, a = hold(a1), o = hold(o1), h = hold(h1) }
	local ra, ro, rh = UpdraftRules.returnPoint(e, K, a1)
	local oc = -(e.inner + K.BodyHalf)
	local uc = easeAt((o1 - oc) / (o1 - ro))
	local T3: number = K.BackTime
	local back: Phase = {
		T = T3,
		t0 = 0,
		a = move(a1, 0, ra, T3, 0, uc),
		o = move(o1, 0, ro, T3),
		h = move(h1, 0, rh + rootUp + K.SetDrop, T3, uc, 1),
	}
	local phases: { Phase }, t0 = {}, 0
	for _, p in { out, hang, back } do
		p.t0 = t0
		table.insert(phases, p)
		t0 += p.T
	end
	return { phases = phases, duration = t0, kind = z.kind, ra = ra, ro = ro, rh = rh }
end

-- A carry's point and velocity at t seconds (clamped to its span), in its edge's terms: a, o, h, va, vo, vh.
function UpdraftRules.sample(path: Path, t: number): (number, number, number, number, number, number)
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

-- A broken carry's release (the body CarryBreak off its curve, moved or stopped by something else): the share of its
-- speed the body keeps, so it leaves at no more than the curve's own speed there (at rest where the curve is) and the
-- force that pulled it toward the curve never throws it.
function UpdraftRules.release(speed: number, curveSpeed: number): number
	if speed <= curveSpeed then
		return 1
	end
	return curveSpeed / speed
end

-- A gust's sound and streak times by kind (a Band carry's, a Net gust's at its longest, a Direct set-down's): its
-- rise (the sound swells over it), its total and its fade (over the set-down).
function UpdraftRules.gust(kind: string, K: Tuning): Gust
	if kind == KIND.Net then
		return { rise = K.NetRiseMax, total = K.NetRiseMax + K.NetHang + K.BackTime, fade = K.BackTime }
	elseif kind == KIND.Direct then
		return { rise = K.OutTime, total = K.OutTime + K.BackTime, fade = K.BackTime }
	end
	return { rise = K.OutTime, total = K.OutTime + K.HangTime + K.BackTime, fade = K.BackTime }
end

-- Whether a gust of `kind` is announced now for a player whose announcement record is s: one per carry, so not while
-- the last one's carry still runs; when it is, s holds this one's end and its set-down record (outAt, rowAt,
-- requested) is spent, so no request replays it. The server's one gate for every announcement, across its sources: a carry its scan
-- sees start, a set-down it makes, and a client's Direct set-down the scan has corroborated (UpdraftRules.settle).
function UpdraftRules.announce(s: Announcements, kind: string, now: number, K: Tuning): boolean
	if now < s.busyUntil then
		return false
	end
	s.busyUntil = now + UpdraftRules.gust(kind, K).total
	s.outAt, s.rowAt, s.requested = nil, nil, nil
	return true
end

-- Whether a root at `at` (its place in each owner's terms), standing rootUp over its feet, is out past a live edge's
-- guard (each edge in its owner's terms, netBottom too), with its feet over netBottom and at most at the edge's ceil:
-- past its outer face by BodyHalf, out to NetOut and along its span NetOut past its ends (the band, the net and the
-- open air beside the band between them), where the edge takes it (as UpdraftRules.zoneOf).
function UpdraftRules.pastGuard(edges: { Edge }, K: Tuning, at: Places, netBottom: Heights, rootUp: number): boolean
	for _, e in edges do
		if e.live == false then
			continue
		end
		local p = at[e.owner]
		local z = p[3]
		if z - rootUp <= netBottom[e.owner] then
			continue
		end
		local a, o = UpdraftEdge.toLocal(e, p[1], p[2], z)
		local past = o >= e.outer + K.BodyHalf
			and o <= K.NetOut
			and a >= e.a0 - K.NetOut
			and a <= e.a1 + K.NetOut
			and z <= e.ceil
			and takes(edges, e, p)
		if past then
			return true
		end
	end
	return false
end

-- Whether a root at `at` (its place in each owner's terms), standing rootUp over its feet, stands on a live edge's
-- set-down row (UpdraftRules.returnPoint: ReturnInset inside its line, SetSide in from its span's ends, on the floor
-- there), within RowSlack of it each way.
function UpdraftRules.atRow(edges: { Edge }, K: Tuning, at: Places, rootUp: number): boolean
	for _, e in edges do
		if e.live == false then
			continue
		end
		local p = at[e.owner]
		local a, o, h = UpdraftRules.toLocal(e, p[1], p[2], p[3])
		if
			math.abs(o + K.ReturnInset) <= K.RowSlack
			and a >= e.a0 + K.SetSide - K.RowSlack
			and a <= e.a1 - K.SetSide + K.RowSlack
			and math.abs(h - UpdraftRules.floorAt(e, K, a) - rootUp) <= K.RowSlack
		then
			return true
		end
	end
	return false
end

-- One server scan's look at a player's set-down record s (UpdraftRules.announce's), its root out past a guard
-- (UpdraftRules.pastGuard) or on a set-down row (UpdraftRules.atRow) at time now. A root out while no gust runs marks
-- s.outAt, and one on a row s.rowAt. A pending client request (s.requested) is then settled, once:
--   Covered:    a gust already runs (the scan announced the same fall itself); the request is dropped;
--   Play:       a scan saw the body out within SetDownWindow before the request (or since) and on a set-down row since
--               then, no earlier than NetLatency before the request (the set-down can replicate before the request
--               lands, and a body still walking leaves the row within a scan or two): the caller announces its Direct
--               gust (which spends the record);
--   Unseen:     NetLatency after the request no scan has seen the body out; refused;
--   NotSetDown: NetLatency after the request it was seen out but never on a row after that; refused.
-- Returns nil while the request still waits (a request can arrive before the scans see its body's last moves), or
-- when there is none.
function UpdraftRules.settle(s: Announcements, out: boolean, row: boolean, now: number, K: Tuning): string?
	local VERDICT = UpdraftRules.Verdict
	if out and now >= s.busyUntil then
		s.outAt = now
	end
	if row and now >= s.busyUntil then
		s.rowAt = now
	end
	local requested = s.requested
	if requested == nil then
		return nil
	end
	local outAt, rowAt = s.outAt, s.rowAt
	local seen = outAt ~= nil and requested - outAt <= K.SetDownWindow
	local setDown = seen and rowAt ~= nil and rowAt >= (outAt :: number) and requested - rowAt <= K.NetLatency
	local verdict: string? = nil
	if now < s.busyUntil then
		verdict = VERDICT.Covered
	elseif setDown then
		return VERDICT.Play
	elseif now - requested > K.NetLatency then
		verdict = if seen then VERDICT.NotSetDown else VERDICT.Unseen
	end
	if verdict ~= nil then
		s.requested = nil
	end
	return verdict
end

-- The gust's sound at t seconds into gust g: its volume's share (swelling over the rise, fading over the fade, 0
-- after) and its pitch (SoundPitchFrom to SoundPitchTo over the rise).
function UpdraftRules.envelope(g: Gust, K: Tuning, t: number): (number, number)
	local share = math.clamp(t / g.rise, 0, 1)
	local level = math.min(share, math.clamp((g.total - t) / g.fade, 0, 1))
	return level, K.SoundPitchFrom + (K.SoundPitchTo - K.SoundPitchFrom) * share
end

-- A streak at `age` seconds: how far it has risen and its transparency (fading in from 1 to StreakTransparency at
-- mid-life and out again; 1 outside its life).
function UpdraftRules.streak(age: number, K: Tuning): (number, number)
	if age < 0 or age > K.StreakLife then
		return K.StreakSpeed * math.max(age, 0), 1
	end
	return K.StreakSpeed * age, 1 - (1 - K.StreakTransparency) * math.sin(math.pi * age / K.StreakLife)
end

return UpdraftRules
