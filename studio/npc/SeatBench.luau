--!strict
-- The house's benches (brief 14 section 5 item 7; brief 66 answer 25): a bench's seats joined side by side or round
-- corners, and how an NPC reaches a seat of one that its own approaches don't. Pure geometry over plain numbers (a point
-- is { x, y }) with a thin layer over Seat instances (bench, approaches); SeatGroups re-exports every name here, and
-- its grouping (split, groups) is SeatOrder's. Values come from cfg (Kit.Npc, passed in, never required):
-- ApproachGap, SitReach, StandRoom and PartyMax.
--
-- A seat whose first approach (approaches(seat, cfg, extra)[1], NpcWalk.approaches passed in) is not near it (within its longest half-side + ApproachGap + SitReach, flat), such as
-- a booth seat closed by the glass or the back of a horseshoe (brief 20), or an inner seat of a joined bench, is taken
-- from the nearest seat of its bench that has a near one, sliding along the bench through the seats between
-- (NpcSlide.slide). Its bench: the Seats under the same parent, within half its height of it, joined side by side
-- (less than StandRoom, a body's width, between neighbours' edges along the bench), either straight (facing the same
-- way, in line with it: within half its depth) or, when no other seat is in line with it, curved (facing one centre,
-- each at its distance from it within half its depth: SeatBench.ring), in order round the centre from the bench's
-- widest gap (its opening) and measured along the arc. A curved bench's end seats are also approached from its opening
-- (SeatBench.mouth: points on the seats' circle past the end, the extra offsets approaches tries first), so a
-- horseshoe is taken through its opening. A straight run that ends on another straight run of the same seats' level
-- facing back along it (an inner corner: each faces the other's run, 90 degrees in), their end seats' edges less than
-- StandRoom apart, joins it into one bench round the corner (SeatBench.line), ordered end to end and measured along
-- it centre to centre: a U booth's three runs are one bench. Only a joined bench's two end seats are near (its inner
-- seats' own approaches lie inside it), and each is also approached from its opening first: out along its run, half
-- its long side + ApproachGap past its middle. A joined bench is a whole table, and a seat's path along it never passes
-- a seat of another seating group: its seats split as scan splits a table (SeatOrder.split, groups of cfg.PartyMax),
-- so an inner seat is taken from the nearest near seat whose way holds only its own group's seats (its group's end); a
-- seat with none is warned of. Other benches are one group.
--   SeatBench.bench(seat, cfg, approaches, size) -- nil when seat is sat on from the floor, else { from (the bench's
--       seat it is taken from), seat, path (the seats from from to seat, both included, in order along the bench),
--       points (from's approaches), seats (how many seats the bench holds) }; size: the seating groups' size
--       (cfg.PartyMax when nil, for a cfg without it: ClubLife's)
--   SeatBench.approaches(seat, cfg, approaches) -- seat's approaches, with its opening's when it ends a curved or
--       joined bench
--   SeatBench.clear(bench, humanoid)          -- no one but humanoid sits on its path
--   SeatBench.leaveTo(bench, slid, stored)    -- where a sitter steps off: once slid out to bench.from, that end seat's
--       own approach (stored when one of bench.points, else points[1]), never one inside the bench; else stored
--   SeatBench.entry(row, j, gap)      -- a bench's seats in order along it (Step: a along it, w its width, near, and
--                                      -- optionally edge, its edges' gap to the seat before, and g, its group); the
--                                      -- index of the nearest near seat seat j is taken from, joined to it
--                                      -- (neighbours' edges less than gap apart: edge, else from a and w) through
--                                      -- seats of j's group alone, or nil when j is near or none is
--   SeatBench.line(recs, j, cfg)      -- recs { Rec: p, look (flat, unit), w (long side), d (depth) }, the seats of a
--                                      -- level under one parent: seat j's bench in order along it, as Steps (k, its
--                                      -- index in recs; a; w; edge on a joined bench; extra, an end's opening
--                                      -- offsets { x, y }), and whether it is joined; straight, joined round inner
--                                      -- corners, curved, or j alone (cfg: ApproachGap, StandRoom)
--   SeatBench.ring(seats, j, tol)     -- seats { p = { x, y }, look = { x, y } (flat, unit) }: the curved bench
--                                      -- through seat j: { centre, radius, members (indices, j among them) } for the
--                                      -- centre the most others' looks meet j's at (in front of both, each that far
--                                      -- from it within tol), or nil when fewer than two others do (three seats make
--                                      -- a curve)
--   SeatBench.mouth(centre, radius, angle, side, from, gap, step, open) -- the points on the circle (centre, radius)
--                                      -- past a curved bench's end seat (at angle, radians) into its opening (side 1:
--                                      -- the way angles grow, -1 the other), from + gap along the arc past the
--                                      -- seat's middle, then every step, up to the opening's middle (open: the
--                                      -- opening's angle between the end seats' middles); each as an offset { x, y }
--                                      -- from the seat

-- Mirror of studio/npc/SeatBench.luau in the project folder.
local SeatBench = {}

local SeatOrder = require("./SeatOrder")
local pick, pointOf = SeatOrder.pick, SeatOrder.pointOf

local TURN = 2 * math.pi
local FACING_TOL = 1e-3 -- two seats' looks within this (1 - their dot product) face the same way

-- a bench seat as plain numbers (SeatBench.line): its middle and flat look (unit) on the floor plane, its long side
-- (along the bench) and its depth
-- the Kit.Npc values a bench reads (PartyMax: nil for a cfg without it, ClubLife's)
export type Cfg = { ApproachGap: number, StandRoom: number, SitReach: number, PartyMax: number? }
-- NpcWalk.approaches (its cfg is the caller's own, so it is typed there): a seat's approach points, the extra offsets
-- tried first
export type Approaches = (Seat, any, { Vector3 }?) -> { Vector3? }
export type Rec = { p: { number }, look: { number }, w: number, d: number }
-- one seat of a bench in order along it (SeatBench.line): its index among the Recs, where it lies along the bench, its
-- width, its edges' gap to the seat before it (a joined bench's), the offsets { x, y } its opening is approached from
-- first (an end seat's) and, for SeatGroups.entry, its seating group and whether it has a near approach
export type Step = {
	k: number?,
	a: number,
	w: number,
	edge: number?,
	extra: { { number } }?,
	g: number?,
	near: boolean?,
}

function SeatBench.entry(row: { Step }, j: number, gap: number): number?
	if row[j].near then
		return nil
	end
	-- whether row[k + step] is joined to row[k] (neighbours' edges less than gap apart) and in j's group
	local function joined(k: number, step: number): boolean
		local n = row[k + step]
		if n == nil or n.g ~= row[j].g then
			return false
		end
		local later = if step > 0 then n else row[k]
		local edge = if later.edge ~= nil then later.edge else math.abs(n.a - row[k].a) - (row[k].w + n.w) / 2
		return edge < gap
	end
	local best, bestD = nil, math.huge
	for _, step in { -1, 1 } do
		local k = j
		while joined(k, step) do
			k += step
			local d = math.abs(row[k].a - row[j].a)
			if row[k].near and d < bestD then
				best, bestD = k, d
			end
		end
	end
	return best
end

local function dist(a: { number }, b: { number }): number
	return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
end

function SeatBench.ring(seats: { { p: { number }, look: { number } } }, j: number, tol: number): any
	local a = seats[j]
	local cands = {}
	for i, b in seats do
		-- where a's look meets b's: a.p + t a.look = b.p + s b.look
		local den = a.look[1] * b.look[2] - a.look[2] * b.look[1]
		if i ~= j and math.abs(den) > FACING_TOL then
			local dx, dy = b.p[1] - a.p[1], b.p[2] - a.p[2]
			local t = (dx * b.look[2] - dy * b.look[1]) / den
			local s = (dx * a.look[2] - dy * a.look[1]) / den
			if t > 0 and s > 0 and math.abs(t - s) <= tol then
				table.insert(cands, { i = i, c = { a.p[1] + t * a.look[1], a.p[2] + t * a.look[2] }, r = t })
			end
		end
	end
	local best, most = nil, 0
	for _, c in cands do
		local n = 0
		for _, d in cands do
			if dist(c.c, d.c) <= tol then
				n += 1
			end
		end
		if n > most then
			best, most = c, n
		end
	end
	if not best or most < 2 then
		return nil
	end
	local members = { j }
	for _, d in cands do
		if dist(best.c, d.c) <= tol then
			table.insert(members, d.i)
		end
	end
	table.sort(members)
	return { centre = best.c, radius = best.r, members = members }
end

function SeatBench.mouth(
	centre: { number },
	radius: number,
	angle: number,
	side: number,
	from: number,
	gap: number,
	step: number,
	open: number
): { { number } }
	local seat = { centre[1] + radius * math.cos(angle), centre[2] + radius * math.sin(angle) }
	local out = {}
	local d = from + gap
	while d / radius <= open / 2 do
		local t = angle + side * d / radius
		table.insert(out, { centre[1] + radius * math.cos(t) - seat[1], centre[2] + radius * math.sin(t) - seat[2] })
		d += step
	end
	return out
end

local function dot(u: { number }, v: { number }): number
	return u[1] * v[1] + u[2] * v[2]
end

-- a flat look's right (a Roblox frame's RightVector on the floor plane, x and z)
local function rightOf(look: { number }): { number }
	return { -look[2], look[1] }
end

-- how far a seat reaches from its middle along the unit direction u
local function extent(r: Rec, u: { number }): number
	return math.abs(dot(u, rightOf(r.look))) * r.w / 2 + math.abs(dot(u, r.look)) * r.d / 2
end

-- the gap between two seats' edges, along a's sides (negative when they overlap)
local function edgeGap(a: Rec, b: Rec): number
	local off = { b.p[1] - a.p[1], b.p[2] - a.p[2] }
	local gaps = {}
	for i, u in { rightOf(a.look), a.look } do
		gaps[i] = math.abs(dot(off, u)) - extent(a, u) - extent(b, u)
	end
	if gaps[1] <= 0 and gaps[2] <= 0 then
		return math.max(gaps[1], gaps[2])
	end
	return math.sqrt(math.max(gaps[1], 0) ^ 2 + math.max(gaps[2], 0) ^ 2)
end

-- the straight run through seat j: the seats facing its way in line with it (within half its depth), ordered along its
-- right, each at its offset along it
local function runOf(recs: { Rec }, j: number): { Step }
	local s = recs[j]
	local right = rightOf(s.look)
	local run: { Step } = {}
	for i, r in recs do
		local off = { r.p[1] - s.p[1], r.p[2] - s.p[2] }
		if dot(r.look, s.look) > 1 - FACING_TOL and math.abs(dot(off, s.look)) <= s.d / 2 then
			table.insert(run, { k = i, a = dot(off, right), w = r.w })
		end
	end
	table.sort(run, function(u, v)
		return u.a < v.a
	end)
	return run
end

-- the straight run that joins seat e's run at its end (outward along dir) round an inner corner: one of more than one
-- seat, none in used, facing back along dir, with its own end's outward direction against e's look and its end seat's
-- edges less than room from e's; its seats in order from the corner, and its far end's outward direction
local function corner(
	recs: { Rec },
	e: number,
	dir: { number },
	used: { [number]: boolean },
	room: number
): ({ number }?, { number }?)
	local a = recs[e]
	for c, b in recs do
		if not used[c] and dot(b.look, dir) < FACING_TOL - 1 and edgeGap(a, b) < room then
			local run = runOf(recs, c)
			local n = #run
			local atLow = run[1].k == c
			local right = rightOf(b.look)
			local out = if atLow then { -right[1], -right[2] } else right
			local free = true
			for _, r in run do
				free = free and not used[r.k :: number]
			end
			if n > 1 and free and (atLow or run[n].k == c) and dot(a.look, out) < FACING_TOL - 1 then
				local seq = {}
				for i = 1, n do
					table.insert(seq, (if atLow then run[i] else run[n + 1 - i]).k :: number)
				end
				return seq, { -out[1], -out[2] }
			end
		end
	end
	return nil, nil
end

-- a joined bench's seats (seq, indices into recs) in order: along it centre to centre, each with its edges' gap to the
-- one before, and its two end seats' openings: along the run out past the end, half the seat's long side + ApproachGap
local function joinedRow(recs: { Rec }, seq: { number }, cfg: { ApproachGap: number }): { Step }
	local row: { Step } = {}
	local a = 0
	for i, k in seq do
		local r = recs[k]
		local step: Step = { k = k, a = a, w = r.w }
		if i > 1 then
			local q = recs[seq[i - 1]]
			a += dist(q.p, r.p)
			step.a, step.edge = a, edgeGap(q, r)
		end
		table.insert(row, step)
	end
	for _, ends in { { 1, 2 }, { #seq, #seq - 1 } } do
		local r, q = recs[seq[ends[1]]], recs[seq[ends[2]]]
		local reach = (r.w / 2 + cfg.ApproachGap) / dist(q.p, r.p)
		row[ends[1]].extra = { { (r.p[1] - q.p[1]) * reach, (r.p[2] - q.p[2]) * reach } }
	end
	return row
end

-- the curved bench through seat j (SeatBench.ring), in order round its centre from its opening and measured along the
-- arc, its end seats with their opening's offsets (SeatBench.mouth); nil when it is on none
local function curvedRow(recs: { Rec }, j: number, cfg: { ApproachGap: number, StandRoom: number }): { Step }?
	local looks = {}
	for i, r in recs do
		looks[i] = { p = r.p, look = r.look }
	end
	local ring = SeatBench.ring(looks, j, recs[j].d / 2)
	if not ring then
		return nil
	end
	local c, r = ring.centre, ring.radius
	local points = {}
	for i, k in ring.members do
		points[i] = recs[k].p
	end
	local order = pick(ring.members, SeatOrder.around(points, c))
	local angles = {}
	for i, k in order do
		local p = recs[k].p
		angles[i] = math.atan2(p[2] - c[2], p[1] - c[1])
	end
	-- the opening: the turn from the last seat round to the first
	local open = (angles[1] - angles[#order]) % TURN
	local row: { Step } = {}
	for i, k in order do
		local step: Step = { k = k, a = r * ((angles[i] - angles[1]) % TURN), w = recs[k].w }
		if i == 1 or i == #order then
			step.extra = SeatBench.mouth(
				c,
				r,
				angles[i],
				if i == 1 then -1 else 1,
				recs[k].w / 2,
				cfg.ApproachGap,
				cfg.StandRoom,
				open
			)
		end
		table.insert(row, step)
	end
	return row
end

function SeatBench.line(recs: { Rec }, j: number, cfg: { ApproachGap: number, StandRoom: number }): ({ Step }, boolean)
	local run = runOf(recs, j)
	if #run == 1 then
		return curvedRow(recs, j, cfg) or run, false
	end
	local seq, used = {}, {}
	for _, r in run do
		local k = r.k :: number
		table.insert(seq, k)
		used[k] = true
	end
	local right = rightOf(recs[j].look)
	local joined = false
	for _, side in { 1, -1 } do
		local dir = { side * right[1], side * right[2] }
		while true do
			local more, further = corner(recs, if side > 0 then seq[#seq] else seq[1], dir, used, cfg.StandRoom)
			if more == nil or further == nil then
				break
			end
			joined = true
			for _, k in more do
				used[k] = true
				table.insert(seq, if side > 0 then #seq + 1 else 1, k)
			end
			dir = further
		end
	end
	if not joined then
		return run, false
	end
	return joinedRow(recs, seq, cfg), true
end

-- whether a seat's first approach (points[1]) is near it: within its longest half-side + ApproachGap + SitReach
-- (flat), so sitting from there is a step, not a pull across the furniture
local function near(seat: Seat, points: { Vector3? }, cfg: Cfg): boolean
	local p: Vector3? = points[1]
	return p ~= nil
		and math.sqrt((p.X - seat.Position.X) ^ 2 + (p.Z - seat.Position.Z) ^ 2)
			<= math.max(seat.Size.X, seat.Size.Z) / 2 + cfg.ApproachGap + cfg.SitReach
end

-- seat's bench (the module header): its seats in order along it, each { seat, a (along it), w (its width), edge (a
-- joined bench's gap to the seat before), extra (an end seat's opening offsets, as flat Vector3s) }, seat among them,
-- and whether it is joined round corners
local function benchRow(seat: Seat, cfg: Cfg): ({ any }, boolean)
	local level, recs, j = {}, {}, 1
	for _, s in (seat.Parent :: Instance):GetChildren() do
		if s:IsA("Seat") and math.abs((s.Position - seat.Position):Dot(seat.CFrame.UpVector)) <= seat.Size.Y / 2 then
			table.insert(level, s)
			local look = Vector3.new(s.CFrame.LookVector.X, 0, s.CFrame.LookVector.Z).Unit
			table.insert(recs, { p = pointOf(s.Position), look = { look.X, look.Z }, w = s.Size.X, d = s.Size.Z })
			if s == seat then
				j = #level
			end
		end
	end
	local line, joined = SeatBench.line(recs, j, cfg)
	local row = {}
	for i, e in line do
		local extra = nil
		if e.extra ~= nil then
			extra = {}
			for _, o in e.extra do
				table.insert(extra, Vector3.new(o[1], 0, o[2]))
			end
		end
		row[i] = { seat = level[e.k :: number], a = e.a, w = e.w, edge = e.edge, extra = extra }
	end
	return row, joined
end

local function indexIn(row, seat): number
	for k, e in row do
		if e.seat == seat then
			return k
		end
	end
	error("SeatGroups: a seat missing from its own bench: " .. seat:GetFullName())
end

function SeatBench.approaches(seat: Seat, cfg: Cfg, approaches: Approaches): { Vector3? }
	local row = benchRow(seat, cfg)
	return approaches(seat, cfg, row[indexIn(row, seat)].extra)
end

function SeatBench.bench(seat: Seat, cfg: Cfg, approaches: Approaches, size: number?): any
	local row, joined = benchRow(seat, cfg)
	local j = indexIn(row, seat)
	-- a joined bench is open at its two ends alone
	local function open(k: number): boolean
		return not joined or k == 1 or k == #row
	end
	if open(j) and near(seat, approaches(seat, cfg, row[j].extra), cfg) then
		return nil
	end
	-- a joined bench is a whole table (a U booth), so its seating groups are scan's split of it
	local groups = {}
	if joined then
		local groupSize = size or cfg.PartyMax
		if groupSize == nil then
			error("SeatGroups.bench: no seating group size (cfg.PartyMax, or size)")
		end
		local points = {}
		for k, e in row do
			points[k] = pointOf(e.seat.Position)
		end
		groups = SeatOrder.groups(points, groupSize)
	end
	for k, e in row do
		e.g = groups[k]
		e.points = if e.seat ~= seat and open(k) then approaches(e.seat, cfg, e.extra) else {}
		e.near = e.seat ~= seat and open(k) and near(e.seat, e.points, cfg)
	end
	local i = SeatBench.entry(row, j, cfg.StandRoom)
	if not i then
		if not open(j) then
			warn("SeatGroups: no open end of its seating group's on the bench of " .. seat:GetFullName())
		end
		return nil
	end
	local path = {}
	for k = i, j, if i < j then 1 else -1 do
		table.insert(path, row[k].seat)
	end
	return { from = row[i].seat, seat = seat, path = path, points = row[i].points, seats = #row }
end

function SeatBench.clear(bench, humanoid): boolean
	for _, s in bench.path do
		if s.Occupant and s.Occupant ~= humanoid then
			return false
		end
	end
	return true
end

function SeatBench.leaveTo<P>(bench: { points: { P } }?, slid: boolean, stored: P?): P?
	if not slid or bench == nil or (stored ~= nil and table.find(bench.points, stored) ~= nil) then
		return stored
	end
	return if bench.points[1] ~= nil then bench.points[1] else stored
end

return SeatBench
