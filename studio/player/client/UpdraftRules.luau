--!strict
-- The updraft's rules (brief 30; Kit.Updraft, README section 32): pure Luau on plain values, shared by the server
-- (ServerScriptService.DalbitPlayer.Updraft: the edges from the plans, the gusts it announces, the net), the client
-- (ReplicatedStorage.DalbitPlayer.Updraft: the carry it drives, the sound and streaks it plays) and the offline tests
-- (studio/player/tests/updraft.luau).
-- An edge is a fall edge's guard as a straight run in plan terms: it runs along plan x (axis "x", its line a plan y) or
-- along plan y (axis "y", its line a plan x), `out` (+1 or -1) is the plan direction across it that leads outward.
-- In an edge's own terms a point is (a, o, h): a along the edge, o out past the guard's centre line (negative inside),
-- h up from the edge's floor.
-- Fields: name, owner (OwnerBuilding or OwnerPark: the model whose presence makes it live), axis, line, out, a0
-- and a1 (the open span along it), floor (the plan z of its lowest walking level inside), guardTop (the plan z of its
-- top), clearTop (the plan z the carry clears: the guard's top or a taller piece by it), ceil (the plan z the band
-- reaches up to: the opening's head), outer (o of the guard's outer face), inner (how far inside the line pieces at
-- the guard's height stand: the shoe, the portal's lean rail), slab (o of the floor slab's outer edge), stepA0, stepA1
-- and stepRise (a raised floor along the edge from stepA0 to stepA1, stepRise over floor: the park's deck; 0 where
-- none), pieces (the furniture inside it a set-down keeps clear of: { a0, a1, o0, o1, top }), catchTop (the plan z a
-- root is caught at or under), spared (boxes in its owner's plan terms, { x0, y0, z0, x1, y1, z1 }, a root inside
-- which is never caught) and courts (the court round a plate, in its owner's plan terms: { x0, y0, x1, y1 } the
-- room's interior, which bounds the edge's catch, { px0, py0, px1, py1 } the plate inside it, UpdraftRules.onCourt, and
-- fz, the plan z the feet must last have stood at or above for a fall onto it to be caught).
-- With the walls built (Kit.Room.Built), each portal end catches only a root inside J (the court's outer bound) under
-- the deck's top, never one inside the sitting steps' boxes; on the court round the plate it catches only a fall (its
-- net and its Direct set-down, UpdraftFall.takes: the user, "Catch falls only"), and nowhere else on it; otherwise each
-- edge catches up to its ceil, sparing nothing, with no court.
-- Each owner has its own frame (a BuildingFrame Frame): the Building's is the building frame, the park's SKY GATE's
-- park page's FRAME, in which the park's guards run along plan x. A root's place is given in each owner's plan terms
-- (Places: Owner key -> { x, y, z }, the world point taken into the owner's frame), and so is the net's bottom
-- (Heights: Owner key -> a plan z): each edge reads its own owner's, so zoneOf, pastGuard and atRow test it in its
-- owner's frame. The callers keep one Places table and refill it, so a frame allocates nothing. A body's fall
-- (UpdraftRules.Fall, the sibling UpdraftFall, re-exported for the server) is the callers' too.
-- UpdraftRules.Kind names the zones (Band, Net, Direct: UpdraftRules.zoneOf's kinds), UpdraftRules.Owner the Kit.Updraft
-- keys an edge's owner is (OwnerBuilding, OwnerPark), UpdraftRules.Axis an edge's axis (x, y), UpdraftRules.Child its
-- published children's kinds (Piece, Spared, Court) and UpdraftRules.Verdict the server's verdicts on a client's Direct
-- request (UpdraftRules.settle).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.UpdraftRules. Mirror of studio/player/client/UpdraftRules.luau in the
-- project folder.
local UpdraftFall = require("./UpdraftFall")

local UpdraftRules = {}
UpdraftRules.Fall = UpdraftFall
export type Fall = UpdraftFall.Fall

-- Kit.Updraft (or a test's own table of its shape), read by name; the plans (Plan, Kit.Detail) the same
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
UpdraftRules.Axis = table.freeze({ X = "x", Y = "y" })
-- an edge's published child Configurations by kind, in their CHILD field (UpdraftRules.fromConfig): a piece, a spared
-- box or a court; a spared box's or a court's Configuration is named its kind and its number
UpdraftRules.Child = table.freeze({ Piece = "Piece", Spared = "Spared", Court = "Court" })
UpdraftRules.CHILD = "child"
-- UpdraftRules.settle's verdicts on a client's pending Direct request
UpdraftRules.Verdict = table.freeze({
	Play = "Play", -- a set-down the server saw: announce its gust
	Covered = "Covered", -- a gust already runs for this body (announced by the scan): nothing lost
	Unseen = "Unseen", -- no scan saw the body out past a guard just before: refused
	NotSetDown = "NotSetDown", -- no scan saw the body on a set-down row within NetLatency: refused
})
local KIND, OWNER, AXIS = UpdraftRules.Kind, UpdraftRules.Owner, UpdraftRules.Axis

export type Piece = { a0: number, a1: number, o0: number, o1: number, top: number }
export type Spared = { x0: number, y0: number, z0: number, x1: number, y1: number, z1: number }
export type Court = {
	x0: number,
	y0: number,
	x1: number,
	y1: number,
	px0: number,
	py0: number,
	px1: number,
	py1: number,
	fz: number,
}
-- a root's place, and a height, in each owner's plan terms (UpdraftRules.Owner key -> { x, y, z }, -> a plan z)
export type Places = { [string]: { number } }
export type Heights = { [string]: number }
export type Box = { owner: string, x0: number, y0: number, x1: number, y1: number, top: number }
export type Edge = {
	name: string,
	owner: string,
	axis: string,
	line: number,
	out: number,
	a0: number,
	a1: number,
	floor: number,
	guardTop: number,
	clearTop: number,
	ceil: number,
	outer: number,
	inner: number,
	slab: number,
	stepA0: number,
	stepA1: number,
	stepRise: number,
	catchTop: number,
	pieces: { Piece },
	spared: { Spared },
	courts: { Court },
	live: boolean?,
}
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

-- the published fields of an edge, by type, and of each of its pieces (UpdraftRules.fromConfig)
UpdraftRules.STRINGS = { "name", "owner", "axis" }
UpdraftRules.NUMBERS = {
	"line",
	"out",
	"a0",
	"a1",
	"floor",
	"guardTop",
	"clearTop",
	"ceil",
	"outer",
	"inner",
	"slab",
	"stepA0",
	"stepA1",
	"stepRise",
	"catchTop",
}
UpdraftRules.PIECE = { "a0", "a1", "o0", "o1", "top" }
UpdraftRules.SPARED = { "x0", "y0", "z0", "x1", "y1", "z1" }
UpdraftRules.COURT = { "x0", "y0", "x1", "y1", "px0", "py0", "px1", "py1", "fz" }

-- The corridor ends' opening (room = Kit.Room, answer 21.19), which exists only while the room's walls do
-- (room.Built): a telescope whose x is inside room.Gate is not built, and a lean rail's east end stops at
-- room.LeanRailEnd. With room.Built false there is no opening: nothing is inside the gate and the rails are the
-- plan's. The two helpers are pure, for a builder to share.
function UpdraftRules.inGate(room: PlanData, x: number): boolean
	return room.Built and room.Gate[1] <= x and x <= room.Gate[2]
end

-- Plan.LEAN_RAILS ({ x0, y0, x1, y1 }) with each east end (x1) clamped to room.LeanRailEnd; a rail starting at or
-- east of it lies wholly in the opening and is left out. With room.Built false, Plan.LEAN_RAILS itself.
function UpdraftRules.leanRails(plan: PlanData, room: PlanData): { { number } }
	if not room.Built then
		return plan.LEAN_RAILS
	end
	local rails: { { number } } = {}
	for _, r in plan.LEAN_RAILS do
		if r[1] >= room.LeanRailEnd then
			continue
		end
		table.insert(rails, { r[1], r[2], math.min(r[3], room.LeanRailEnd), r[4] })
	end
	return rails
end

-- The furniture standing by the fall edges, as plan boxes { owner, x0, y0, x1, y1, top (plan z) }: plan = Plan,
-- detail = Kit.Detail, room = Kit.Room.
--   The portal's telescopes (Plan.TELESCOPES, Service.telescope; none inside room.Gate while room.Built): the PEDESTAL_W
--   base and the barrel tilted TELESCOPE_TILT up along y toward the nearer end, its eyepiece behind; its top the
--   barrel's raised end.
--   The portal's loungers (Plan.LOUNGER_X across Plan.LOUNGER_ROWS, LOUNGER_HALF either side), LOUNGER_BACK_H high.
-- The park has none by its guards.
function UpdraftRules.pieces(plan: PlanData, detail: PlanData, room: PlanData): { Box }
	local list: { Box } = {}
	local function add(owner: string, xs: { number }, ys: { number }, pad: number, top: number)
		table.insert(list, {
			owner = owner,
			x0 = math.min(table.unpack(xs)) - pad,
			y0 = math.min(table.unpack(ys)) - pad,
			x1 = math.max(table.unpack(xs)) + pad,
			y1 = math.max(table.unpack(ys)) + pad,
			top = top,
		})
	end
	local tilt = math.rad(detail.TELESCOPE_TILT)
	local a = detail.TELESCOPE_L / 2
	local base = plan.PEDESTAL_W / 2
	for _, t in plan.TELESCOPES do
		local x: number, y: number = t[1], t[2]
		if UpdraftRules.inGate(room, x) then
			continue
		end
		local out = if y < plan.PLATE / 2 then -1 else 1
		local front = y + out * math.cos(tilt) * (a + detail.DIFFUSER_T)
		local back = y - out * math.cos(tilt) * (a + detail.EYEPIECE_L)
		add(
			OWNER.Building,
			{ x - base, x + base },
			{ y - base, y + base, front, back },
			detail.TELESCOPE_R,
			plan.Z_MAIN + detail.TELESCOPE_EYE + math.sin(tilt) * (a + detail.DIFFUSER_T) + detail.TELESCOPE_R
		)
	end
	for _, row in plan.LOUNGER_ROWS do
		for _, x in plan.LOUNGER_X do
			add(
				OWNER.Building,
				{ x - plan.LOUNGER_HALF, x + plan.LOUNGER_HALF },
				{ row[1], row[2] },
				0,
				plan.Z_MAIN + detail.LOUNGER_BACK_H
			)
		end
	end
	return list
end

-- SKY GATE's park's fall edges, from its page (park-local terms): one per EDGES entry, its axis, line (the guard's
-- centre line), outward side and open span the page's; its floor the park's datum (z 0), its guard GUARD.top high on a
-- GUARD.shoe-deep shoe (outer, inner and slab half the shoe), open up to the visit box's top (BOX.z1). Where the deck
-- (DECK.rect) reaches the guard, within the shoe and the kit's joint tolerance (detail.JOINT), the deck's span along
-- the edge is a step DECK.rise up. Each catches up to its ceiling (catchTop BOX.z1), spares nothing and has no court.
function UpdraftRules.parkEdges(park: Park, detail: PlanData): { Edge }
	local list: { Edge } = {}
	local tol = detail.JOINT -- page values meet within the kit's joint tolerance
	local g, d = park.GUARD, park.DECK
	local half = g.shoe / 2
	for i, pe in park.EDGES do
		-- the deck's span along the edge and across it
		local along0, along1, across0, across1 = d.rect.x0, d.rect.x1, d.rect.y0, d.rect.y1
		if pe.axis == AXIS.Y then
			along0, along1, across0, across1 = d.rect.y0, d.rect.y1, d.rect.x0, d.rect.x1
		end
		local reaches = if pe.out > 0 then across1 >= pe.line - half - tol else across0 <= pe.line + half + tol
		table.insert(list, {
			name = UpdraftRules.ParkEdge .. i,
			owner = OWNER.Park,
			axis = pe.axis,
			line = pe.line,
			out = pe.out,
			a0 = pe.a0,
			a1 = pe.a1,
			floor = 0,
			guardTop = g.top,
			ceil = park.BOX.z1,
			outer = half,
			inner = half,
			slab = half,
			stepA0 = along0,
			stepA1 = if reaches then along1 else along0,
			stepRise = d.rise,
			catchTop = park.BOX.z1,
			clearTop = g.top,
			pieces = {},
			spared = {},
			courts = {},
		})
	end
	return list
end

-- The fall edges, from the plans: plan = Plan, detail = Kit.Detail, park = SKY GATE's park page (nil without one),
-- K = Kit.Updraft, room = Kit.Room, whose Built says whether the walls are built.
--   The main floor's portal ends (Systems.Portal's two Facade.portalEnd): the glass balustrade on its shoe
--   BALUSTRADE_INSET in from the plate edge, between the portal's glass lines (INT_X, PORTAL_X1), on the main floor,
--   open up to the soffit; the lean rail (Plan.LEAN_RAILS) on its inside. With the walls built each catches only a
--   root under the deck's top (room.Deck.Boards') and spares the sitting steps' boxes (room.KeepOut.StepsW, StepsN,
--   in plate terms), so no one on the deck or over it, or on the steps, is carried back; and its court is J's
--   interior (K.Court) round the plate (room.KeepOut.Plate), where it catches only a fall that began with the feet at
--   or above its fz, and none outside J. Without them it catches up to the soffit, spares nothing and has no court.
--   SKY GATE's park's open edges (UpdraftRules.parkEdges), in the park's own frame; each catches up to its ceiling,
--   spares nothing and has no court.
-- Each edge takes the pieces (UpdraftRules.pieces) of its owner that stand in its sweep: from its guard's outer face
-- in to a body's half past its set-down row, along its span and BandSide past it.
function UpdraftRules.edges(plan: PlanData, detail: PlanData, park: Park?, K: Tuning, room: PlanData): { Edge }
	local list: { Edge } = {}
	local function box(b: { number }): Spared
		return { x0 = b[1], y0 = b[2], z0 = b[3], x1 = b[4], y1 = b[5], z1 = b[6] }
	end
	local portalTop = if room.Built then room.Deck.Boards[2] else plan.Z_SOFFIT
	local J, plate = K.Court, room.KeepOut.Plate
	-- the court's fz: the midpoint between the two levels it separates, the steps' top tier's top (room.Steps, the
	-- highest a body stands on the court) and the house's lowest floor (plan.Z_LOWER, the lowest a fall onto it begins
	-- from), so each side keeps half the gap (room.CapH) against a world position's float noise
	local ST = room.Steps
	local fz = (ST.Base + ST.Tiers * ST.Rise + plan.Z_LOWER) / 2
	local court: Court = {
		x0 = J[1],
		y0 = J[2],
		x1 = J[3],
		y1 = J[4],
		px0 = plate[1],
		py0 = plate[2],
		px1 = plate[4],
		py1 = plate[5],
		fz = fz,
	}
	local rails = UpdraftRules.leanRails(plan, room)
	local tol = detail.JOINT -- plan values meet within the kit's joint tolerance
	local shoeHalf = detail.SHOE_D / 2
	local outer = math.max(detail.SHOE_D, detail.GLASS_T) / 2
	for _, e in { { "PortalSouth", 0, 1 }, { "PortalNorth", plan.PLATE, -1 } } :: { { any } } do
		local edgeY: number, inward: number = e[2], e[3]
		local line = edgeY + inward * plan.BALUSTRADE_INSET
		local inner = shoeHalf
		for _, r in rails do
			if r[2] - tol <= line and line <= r[4] + tol then
				inner = math.max(inner, line - r[2], r[4] - line)
			end
		end
		local guardTop = plan.Z_MAIN + plan.BALUSTRADE_H
		table.insert(list, {
			name = e[1],
			owner = OWNER.Building,
			axis = AXIS.X,
			line = line,
			out = -inward,
			a0 = plan.INT_X,
			a1 = plan.PORTAL_X1,
			floor = plan.Z_MAIN,
			guardTop = guardTop,
			ceil = plan.Z_SOFFIT,
			outer = outer,
			inner = inner,
			slab = plan.BALUSTRADE_INSET,
			stepA0 = plan.INT_X,
			stepA1 = plan.INT_X,
			stepRise = 0,
			catchTop = portalTop,
			clearTop = guardTop, -- the guard's top until a taller piece raises it (below)
			pieces = {},
			spared = if room.Built then { box(room.KeepOut.StepsW), box(room.KeepOut.StepsN) } else {},
			courts = if room.Built then { table.clone(court) } else {},
		})
	end
	if park ~= nil then
		for _, e in UpdraftRules.parkEdges(park, detail) do
			table.insert(list, e)
		end
	end
	local pieces = UpdraftRules.pieces(plan, detail, room)
	for _, e in list do
		for _, p in pieces do
			if p.owner ~= e.owner then
				continue
			end
			local pa0, po0 = UpdraftRules.toLocal(e, p.x0, p.y0, 0)
			local pa1, po1 = UpdraftRules.toLocal(e, p.x1, p.y1, 0)
			local q: Piece = {
				a0 = math.min(pa0, pa1),
				a1 = math.max(pa0, pa1),
				o0 = math.min(po0, po1),
				o1 = math.max(po0, po1),
				top = p.top,
			}
			if
				q.o1 >= -(K.ReturnInset + K.BodyHalf)
				and q.o0 <= e.outer
				and q.a1 >= e.a0 - K.BandSide
				and q.a0 <= e.a1 + K.BandSide
			then
				table.insert(e.pieces, q)
				e.clearTop = math.max(e.clearTop, q.top)
			end
		end
	end
	return list
end

-- An edge from `get`, which reads its published fields by name (an attribute reader of its Configuration), and
-- `children`, a reader per child Configuration: a spared box's (its CHILD field Child.Spared) of the SPARED fields, a
-- court's (Child.Court) of the COURT fields, any other a piece's of the PIECE fields.
function UpdraftRules.fromConfig(get: (string) -> any, children: { (string) -> any }): Edge
	local e: { [string]: any } = { pieces = {}, spared = {}, courts = {} }
	for _, k in UpdraftRules.STRINGS do
		e[k] = get(k)
	end
	for _, k in UpdraftRules.NUMBERS do
		e[k] = get(k)
	end
	local CHILD = UpdraftRules.Child
	for _, cget in children do
		local kind = cget(UpdraftRules.CHILD)
		local fields: { string }, list: { any } = UpdraftRules.PIECE, e.pieces
		if kind == CHILD.Spared then
			fields, list = UpdraftRules.SPARED, e.spared
		elseif kind == CHILD.Court then
			fields, list = UpdraftRules.COURT, e.courts
		end
		local q: { [string]: any } = {}
		for _, k in fields do
			q[k] = cget(k)
		end
		table.insert(list, q)
	end
	return e :: Edge
end

-- a plan point in edge e's terms, and back
function UpdraftRules.toLocal(e: Edge, x: number, y: number, z: number): (number, number, number)
	local along, across = x, y
	if e.axis == AXIS.Y then
		along, across = y, x
	end
	return along, (across - e.line) * e.out, z - e.floor
end

function UpdraftRules.toPlan(e: Edge, a: number, o: number, h: number): (number, number, number)
	local across = e.line + o * e.out
	if e.axis == AXIS.Y then
		return across, a, e.floor + h
	end
	return a, across, e.floor + h
end

-- a plan vector in edge e's terms, and back (no offset)
function UpdraftRules.vecLocal(e: Edge, dx: number, dy: number, dz: number): (number, number, number)
	if e.axis == AXIS.Y then
		return dy, dx * e.out, dz
	end
	return dx, dy * e.out, dz
end

function UpdraftRules.vecPlan(e: Edge, va: number, vo: number, vh: number): (number, number, number)
	if e.axis == AXIS.Y then
		return vo * e.out, va, vh
	end
	return va, vo * e.out, vh
end

-- the floor's height over edge e's floor for a body (BodyHalf either side) at `a` along it: its step's rise where the
-- body stands on any of the step, else 0
function UpdraftRules.floorAt(e: Edge, K: Tuning, a: number): number
	if e.stepRise > 0 and a + K.BodyHalf > e.stepA0 and a - K.BodyHalf < e.stepA1 then
		return e.stepRise
	end
	return 0
end

-- where a body at `a` along edge e is set down: ReturnInset inside its line, SetSide in from its span's ends, the
-- nearest such spot along the edge whose body (BodyHalf either side) stands clear of every piece of the edge, on the
-- floor there (UpdraftRules.floorAt). Returns a, o, h.
function UpdraftRules.returnPoint(e: Edge, K: Tuning, a: number): (number, number, number)
	local lo: number, hi: number = e.a0 + K.SetSide, e.a1 - K.SetSide
	local blocked: { { number } } = {}
	for _, q in e.pieces do
		table.insert(blocked, { q.a0 - K.BodyHalf, q.a1 + K.BodyHalf })
	end
	local function free(v: number): boolean
		if v < lo or v > hi then
			return false
		end
		for _, b in blocked do
			if v > b[1] and v < b[2] then
				return false
			end
		end
		return true
	end
	local best = math.clamp(a, lo, hi)
	if not free(best) then
		local d = math.huge
		local candidates: { number } = { lo, hi }
		for _, b in blocked do
			table.insert(candidates, b[1])
			table.insert(candidates, b[2])
		end
		for _, v in candidates do
			if free(v) and math.abs(v - a) < d then
				best, d = v, math.abs(v - a)
			end
		end
	end
	return best, -K.ReturnInset, UpdraftRules.floorAt(e, K, best)
end

-- whether plan point p is inside court c's outer bound (the room's interior)
local function inRoom(c: Court, p: { number }): boolean
	return c.x0 <= p[1] and p[1] <= c.x1 and c.y0 <= p[2] and p[2] <= c.y1
end

-- Whether edge e catches a root at p (its place in e's owner's plan terms) by height and box: at or under its catchTop,
-- inside none of its spared boxes, and inside its courts' outer bound when it has a court.
function UpdraftRules.catches(e: Edge, p: { number }): boolean
	if p[3] > e.catchTop then
		return false
	end
	for _, b in e.spared do
		if b.x0 <= p[1] and p[1] <= b.x1 and b.y0 <= p[2] and p[2] <= b.y1 and b.z0 <= p[3] and p[3] <= b.z1 then
			return false
		end
	end
	if #e.courts == 0 then
		return true
	end
	for _, c in e.courts do
		if inRoom(c, p) then
			return true
		end
	end
	return false
end

-- the court of edge e a root at p (its place in e's owner's plan terms) is on by plan, or nil
local function courtAt(e: Edge, p: { number }): Court?
	for _, c in e.courts do
		if inRoom(c, p) and (p[1] < c.px0 or p[1] > c.px1 or p[2] < c.py0 or p[2] > c.py1) then
			return c
		end
	end
	return nil
end

-- Whether a root at p (its place in e's owner's plan terms) is on one of edge e's courts by plan: inside its outer bound
-- and outside the plate inside it. Height and the spared boxes are UpdraftRules.catches'.
function UpdraftRules.onCourt(e: Edge, p: { number }): boolean
	return courtAt(e, p) ~= nil
end

-- The zone a root at `at` (its place in each owner's terms), standing rootUp over its feet, in fall `fall` (the body's
-- record, UpdraftFall; nil: none known), is in, of the live edges (an edge whose `live` is false is skipped; each reads
-- the place and netBottom in its owner's terms; a root the edge doesn't catch, UpdraftRules.catches, is never in its
-- zones), or nil. A root on a court (UpdraftRules.onCourt) is in its edge's net or court only in a fall the court takes
-- (UpdraftFall.takes: airborne, begun at or above its fz), so a body standing, walking or jumping on the court or its
-- furniture is left alone; the band is the same either way:
--   Band: past the guard's outer face by BodyHalf, out to BandOut, along the span and BandSide past its ends, from
--         NetDepth under the floor up to the edge's ceil;
--   Net:  as far out as NetOut, along the span and NetOut past its ends, from NetDepth under the floor down to where
--         the feet are over netBottom (the highest head the street reaches: no one on the street or its deck, even
--         on a prop a body tall, is netted); Direct instead when the set-down point is further than GustReach;
--   Direct: anywhere else on its court with the feet over netBottom, however near: a gust runs only from out past the
--         guard, and the way back from beside the plate crosses the house.
-- A band beats a net or a court; among several, the nearest set-down point wins. Returns { kind, edge, a, o, h (the
-- root in the edge's terms), ra, ro, rh (its set-down point), dist (to it) }.
function UpdraftRules.zoneOf(
	edges: { Edge },
	K: Tuning,
	at: Places,
	netBottom: Heights,
	rootUp: number,
	fall: Fall?
): Zone?
	local best: Zone? = nil
	for _, e in edges do
		if e.live == false then
			continue
		end
		local p = at[e.owner]
		local z = p[3]
		if not UpdraftRules.catches(e, p) then
			continue
		end
		local a, o, h = UpdraftRules.toLocal(e, p[1], p[2], z)
		local past = o >= e.outer + K.BodyHalf
		local band = past
			and a >= e.a0 - K.BandSide
			and a <= e.a1 + K.BandSide
			and o <= K.BandOut
			and h >= -K.NetDepth
			and z <= e.ceil
		local c = courtAt(e, p)
		local taken = c == nil or UpdraftFall.takes(fall, e.owner, c.fz)
		local net = past
			and not band
			and taken
			and h < -K.NetDepth
			and z - rootUp > netBottom[e.owner]
			and o <= K.NetOut
			and a >= e.a0 - K.NetOut
			and a <= e.a1 + K.NetOut
		local court = c ~= nil and taken and not band and not net and z - rootUp > netBottom[e.owner]
		if band or net or court then
			local ra, ro, rh = UpdraftRules.returnPoint(e, K, a)
			local dist = math.sqrt((a - ra) ^ 2 + (o - ro) ^ 2 + (h - rh) ^ 2)
			local better = best == nil
				or (band and best.kind ~= KIND.Band)
				or ((band == (best.kind == KIND.Band)) and dist < best.dist)
			if better then
				local kind = if band then KIND.Band elseif net and dist <= K.GustReach then KIND.Net else KIND.Direct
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
--        lifts Lift over its entry, at least clear of the edge's clearTop (its guard or a taller piece by it); a Net
--        gust rises to clear it over its distance at NetSpeed (OutTime to NetRiseMax), standing off the slab's edge
--        within NetOutShare of its rise;
--   hang: still for HangTime (NetHang);
--   back: eased inward to its set-down point (UpdraftRules.returnPoint, clear of the edge's pieces) over BackTime,
--        holding its height while it moves along onto it and until it is inside the guard's inner pieces by
--        BodyHalf, then eased down to SetDrop over standing height on the floor there.
-- Returns { phases = { { t0, T, a, o, h } }, duration, kind }.
function UpdraftRules.carry(z: Zone, K: Tuning, rootUp: number, va: number, vo: number, vh: number): Path
	local e = z.edge
	va, vo, vh = clampSpeed(va, K), clampSpeed(vo, K), clampSpeed(vh, K)
	local a0, o0, h0 = z.a, z.o, z.h
	local hClear = e.clearTop - e.floor + K.Clear + rootUp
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

-- Whether a root at `at` (its place in each owner's terms), standing rootUp over its feet, in fall `fall` (as zoneOf's),
-- is out past a live edge's guard (each edge in its owner's terms, netBottom too), with its feet over netBottom and at
-- most at the edge's ceil: off a court, past its outer face by BodyHalf, out to NetOut and along its span NetOut past
-- its ends (the band, the net and the open air beside the band between them), where the edge catches it
-- (UpdraftRules.catches); on a court, wherever its feet last stood at or above the court's fz (UpdraftFall.from,
-- airborne or not): a fall onto the court is set down by its client within a frame of its catch, so the scans count
-- where it ran or began (the deck, the air over the court), and never a body that has only stood on the court.
function UpdraftRules.pastGuard(
	edges: { Edge },
	K: Tuning,
	at: Places,
	netBottom: Heights,
	rootUp: number,
	fall: Fall?
): boolean
	for _, e in edges do
		if e.live == false then
			continue
		end
		local p = at[e.owner]
		local z = p[3]
		if z - rootUp <= netBottom[e.owner] then
			continue
		end
		local c = courtAt(e, p)
		if c ~= nil then
			if z <= e.ceil and UpdraftFall.from(fall, e.owner, c.fz) then
				return true
			end
			continue
		end
		local a, o = UpdraftRules.toLocal(e, p[1], p[2], z)
		local past = o >= e.outer + K.BodyHalf
			and o <= K.NetOut
			and a >= e.a0 - K.NetOut
			and a <= e.a1 + K.NetOut
			and z <= e.ceil
			and UpdraftRules.catches(e, p)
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
