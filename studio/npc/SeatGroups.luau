-- The house's customer tables (phase 6a): finds the seat groups in the live Building and gives Seating its view of
-- them each time the NPC script asks. The grouping (docs/detail-notes/6a/seat-groups.md) is pure functions over
-- plain numbers, so the offline tests drive it; the Roblox scanning is a thin layer over them. Values come from cfg
-- (Kit.Npc, passed in, never required): Zones, Strays, PartyMax, BarRun, CommunalRun, SeatFloorProbe (how far under
-- a seat the floor ray looks for its group's centre) and PlayerNear; for benches, ApproachGap, SitReach, StandRoom and
-- PartyMax.
--
-- Where: every Seat in a zone of cfg.Zones (Building.<System>.<Zone>, with its venue), and the tables of cfg.Strays
-- (built outside any zone) in their neighbours' zone; a holder whose name matches a pattern of cfg.Unseated takes no
-- customers (the terrace cart's stools: SeatGroups.unseated). A seat's holder is its outermost Model under the zone folder
-- (a stray table is its own). By the holder's name (the Build's, studio/build/Build.luau):
--   a stool run (BarStools, UmbraBarStools, ServiceBarStools): ordered along the run, cfg.BarRun stools a group,
--     a short last run (the odd stool) its own group;
--   the communal counter's rows (Stools_S, Stools_N): each row ordered along the counter, cfg.CommunalRun facing
--     pairs a group, a short last run its own group;
--   a banquette (UMBRA's and ECLIPSE's Banquette_i): each seat to the nearest table top in the model;
--   ECLIPSE's sunken-lounge sofas (Sofa_i): each sofa, by its seats' middle, to the nearest CoffeeTable_j's top;
--   anything else (a grill table, the soban, a lounge group, a cluster, a high-top, a rail table, a booth): its seats
--     are one table, ordered round their middle from the widest gap on (a booth's open side); one with more than
--     cfg.PartyMax seats (a booth of 9) is split along that order into groups of cfg.PartyMax and the rest (one arm
--     and the back, then the smaller run on the other arm), so a party of cfg.PartyMax finds seats in UMBRA and
--     ECLIPSE, where the booths are the only places that big.
--
--   SeatGroups.scan(building, cfg)             -- { Group } in a stable order, every zone's
--       Group = { key, zone, venue, seats = { Seat }, capacity, centre = Vector3 (its seats' middle, on the floor) }
--   SeatGroups.view(groups, players, isParty, cfg) -- { Seating.Group } for Seating, each with group = its Group and
--       its room (the Group's room, which the runtime sets: the private room it stands in, or nil):
--       free: its seats with no Occupant, not Disabled and free in Claims; kept: its seats with no Occupant, not
--       Disabled and held by a player hold (HostRules.isPlayerHold: a table reserved for players, brief 29), taken to an
--       NPC party but not to the seat reserve (Seating's header); npc: a seat whose Claims owner is an NPC party's
--       (isParty(owner); every owner when isParty is nil); player: a seat a player's character sits on, or a player's
--       HumanoidRootPart within cfg.PlayerNear (flat) of its centre. players: the Players to count.
--   SeatGroups.seats(group)                    -- its seats in seating order (along a run, round a table)
--   SeatGroups.join(a, b)                      -- two tables taken as one (a room's pair, Seating.choose's pairs): a
--       Group with both tables' seats (a's then b's, each in its order), their capacity, a's key and zone, its centre
--       between theirs, and tables = { a, b }
--
-- Benches (brief 14 §5 item 7; brief 66 answer 25): a seat whose first approach (approaches(seat, cfg, extra)[1],
-- NpcWalk.approaches passed in) is not near it (within its longest half-side + ApproachGap + SitReach, flat), such as
-- a booth seat closed by the glass or the back of a horseshoe (brief 20), or an inner seat of a joined bench, is taken
-- from the nearest seat of its bench that has a near one, sliding along the bench through the seats between
-- (NpcSlide.slide). Its bench: the Seats under the same parent, within half its height of it, joined side by side
-- (less than StandRoom, a body's width, between neighbours' edges along the bench), either straight (facing the same
-- way, in line with it: within half its depth) or, when no other seat is in line with it, curved (facing one centre,
-- each at its distance from it within half its depth: SeatGroups.ring), in order round the centre from the bench's
-- widest gap (its opening) and measured along the arc. A curved bench's end seats are also approached from its opening
-- (SeatGroups.mouth: points on the seats' circle past the end, the extra offsets approaches tries first), so a
-- horseshoe is taken through its opening. A straight run that ends on another straight run of the same seats' level
-- facing back along it (an inner corner: each faces the other's run, 90 degrees in), their end seats' edges less than
-- StandRoom apart, joins it into one bench round the corner (SeatGroups.line), ordered end to end and measured along
-- it centre to centre: a U booth's three runs are one bench. Only a joined bench's two end seats are near (its inner
-- seats' own approaches lie inside it), and each is also approached from its opening first: out along its run, half
-- its long side + ApproachGap past its middle. A joined bench is a whole table, and a seat's path along it never passes
-- a seat of another seating group: its seats split as scan splits a table (SeatGroups.split, groups of cfg.PartyMax),
-- so an inner seat is taken from the nearest near seat whose way holds only its own group's seats (its group's end); a
-- seat with none is warned of. Other benches are one group.
--   SeatGroups.bench(seat, cfg, approaches, size) -- nil when seat is sat on from the floor, else { from (the bench's
--       seat it is taken from), seat, path (the seats from from to seat, both included, in order along the bench),
--       points (from's approaches), seats (how many seats the bench holds) }; size: the seating groups' size
--       (cfg.PartyMax when nil, for a cfg without it: ClubLife's)
--   SeatGroups.approaches(seat, cfg, approaches) -- seat's approaches, with its opening's when it ends a curved or
--       joined bench
--   SeatGroups.clear(bench, humanoid)          -- no one but humanoid sits on its path
--   SeatGroups.leaveTo(bench, slid, stored)    -- where a sitter steps off: once slid out to bench.from, that end seat's
--       own approach (stored when one of bench.points, else points[1]), never one inside the bench; else stored
--   SeatGroups.unseated(name, patterns)  -- whether a holder named name matches one of patterns (nil: none), so its
--                                        -- seats are left to players
-- Pure, on plain numbers (a point is { x, y }):
--   SeatGroups.chunk(n, size)          -- 1..n in contiguous runs of size; the last run holds the remainder
--   SeatGroups.order(values)           -- the indices of values, smallest value first (ties by index)
--   SeatGroups.axis(points)            -- 1 or 2: the coordinate the points spread furthest along
--   SeatGroups.around(points, centre)  -- the indices round centre by angle, from the one after the widest gap
--   SeatGroups.nearest(points, centres) -- per centre, the indices of the points nearest it (a tie: the first centre)
--   SeatGroups.rows(rows, size)        -- facing rows (each a list of positions along them) ordered along, size
--                                      -- columns a group: each group a list of { row, index }, column by column
--   SeatGroups.split(points, size)     -- a table's seats as scan splits it: in order round their middle from the
--                                      -- widest gap (around), in contiguous runs of size (chunk)
--   SeatGroups.groups(points, size)    -- per point, the number of its run in split
--   SeatGroups.entry(row, j, gap)      -- a bench's seats in order along it (Step: a along it, w its width, near, and
--                                      -- optionally edge, its edges' gap to the seat before, and g, its group); the
--                                      -- index of the nearest near seat seat j is taken from, joined to it
--                                      -- (neighbours' edges less than gap apart: edge, else from a and w) through
--                                      -- seats of j's group alone, or nil when j is near or none is
--   SeatGroups.line(recs, j, cfg)      -- recs { Rec: p, look (flat, unit), w (long side), d (depth) }, the seats of a
--                                      -- level under one parent: seat j's bench in order along it, as Steps (k, its
--                                      -- index in recs; a; w; edge on a joined bench; extra, an end's opening
--                                      -- offsets { x, y }), and whether it is joined; straight, joined round inner
--                                      -- corners, curved, or j alone (cfg: ApproachGap, StandRoom)
--   SeatGroups.ring(seats, j, tol)     -- seats { p = { x, y }, look = { x, y } (flat, unit) }: the curved bench
--                                      -- through seat j: { centre, radius, members (indices, j among them) } for the
--                                      -- centre the most others' looks meet j's at (in front of both, each that far
--                                      -- from it within tol), or nil when fewer than two others do (three seats make
--                                      -- a curve)
--   SeatGroups.mouth(centre, radius, angle, side, from, gap, step, open) -- the points on the circle (centre, radius)
--                                      -- past a curved bench's end seat (at angle, radians) into its opening (side 1:
--                                      -- the way angles grow, -1 the other), from + gap along the arc past the
--                                      -- seat's middle, then every step, up to the opening's middle (open: the
--                                      -- opening's angle between the end seats' middles); each as an offset { x, y }
--                                      -- from the seat
-- Mirror of studio/npc/SeatGroups.luau in the project folder.
local SeatGroups = {}

-- the shared claims: by instance in the place, by path in the offline tests
local Claims = require(if script then script.Parent.Claims else "./Claims")
-- what a player hold is (a reservation's owner)
local HostRules = require(if script then script.Parent.HostRules else "./HostRules")

-- the Build's holder and part names the rules go by (studio/build/Build.luau, Build/Fitout.luau)
local RUN = "Stools$" -- a bar's stool run
local ROW = "^Stools_" -- a row of the communal counter
local BANQUETTE = "^Banquette_" -- a banquette with its tables in its model
local SOFA = "^Sofa_" -- a sunken-lounge sofa
local COFFEE = "^CoffeeTable_" -- a sunken-lounge coffee table
local TOPS = { TableTop = true, Top = true } -- a table's top: a plain round table's, an A7 top's field

local TURN = 2 * math.pi
local FACING_TOL = 1e-3 -- two seats' looks within this (1 - their dot product) face the same way

-- a bench seat as plain numbers (SeatGroups.line): its middle and flat look (unit) on the floor plane, its long side
-- (along the bench) and its depth
export type Rec = { p: { number }, look: { number }, w: number, d: number }
-- one seat of a bench in order along it (SeatGroups.line): its index among the Recs, where it lies along the bench, its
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

-- ---------------------------------------------------------------- pure
-- the items of list at idx, in idx's order
local function pick(list, idx)
	local out = {}
	for _, i in idx do
		table.insert(out, list[i])
	end
	return out
end

local function middleOf(points: { { number } }): { number }
	local x, y = 0, 0
	for _, p in points do
		x += p[1]
		y += p[2]
	end
	return { x / #points, y / #points }
end

function SeatGroups.chunk(n: number, size: number): { { number } }
	local out = {}
	for i = 1, n, size do
		local run = {}
		for j = i, math.min(n, i + size - 1) do
			table.insert(run, j)
		end
		table.insert(out, run)
	end
	return out
end

function SeatGroups.order(values: { number }): { number }
	local idx = {}
	for i = 1, #values do
		idx[i] = i
	end
	table.sort(idx, function(a, b)
		if values[a] ~= values[b] then
			return values[a] < values[b]
		end
		return a < b
	end)
	return idx
end

function SeatGroups.axis(points: { { number } }): number
	local lo, hi = { math.huge, math.huge }, { -math.huge, -math.huge }
	for _, p in points do
		for k = 1, 2 do
			lo[k] = math.min(lo[k], p[k])
			hi[k] = math.max(hi[k], p[k])
		end
	end
	return if hi[1] - lo[1] >= hi[2] - lo[2] then 1 else 2
end

function SeatGroups.around(points: { { number } }, centre: { number }): { number }
	local n = #points
	local angles = {}
	for i, p in points do
		angles[i] = math.atan2(p[2] - centre[2], p[1] - centre[1]) % TURN
	end
	local sorted = SeatGroups.order(angles)
	-- the widest gap between neighbours round the turn (the last one's gap wraps to the first)
	local start, widest = 1, -1
	for k = 1, n do
		local gap = if k < n
			then angles[sorted[k + 1]] - angles[sorted[k]]
			else angles[sorted[1]] + TURN - angles[sorted[n]]
		if gap > widest then
			widest, start = gap, k % n + 1
		end
	end
	local out = {}
	for k = 0, n - 1 do
		table.insert(out, sorted[(start - 1 + k) % n + 1])
	end
	return out
end

function SeatGroups.nearest(points: { { number } }, centres: { { number } }): { { number } }
	local out = {}
	for c = 1, #centres do
		out[c] = {}
	end
	for i, p in points do
		local best, bestD = nil, math.huge
		for c, q in centres do
			local d = (p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2
			if d < bestD then
				best, bestD = c, d
			end
		end
		if best then
			table.insert(out[best], i)
		end
	end
	return out
end

function SeatGroups.rows(rows: { { number } }, size: number): { { { number } } }
	local orders, n = {}, 0
	for r, row in rows do
		orders[r] = SeatGroups.order(row)
		n = math.max(n, #row)
	end
	local out = {}
	for _, run in SeatGroups.chunk(n, size) do
		local group = {}
		for _, j in run do
			for r, ord in orders do
				if ord[j] then
					table.insert(group, { r, ord[j] })
				end
			end
		end
		table.insert(out, group)
	end
	return out
end

function SeatGroups.entry(row: { Step }, j: number, gap: number): number?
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

function SeatGroups.ring(seats: { { p: { number }, look: { number } } }, j: number, tol: number): any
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

function SeatGroups.mouth(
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

function SeatGroups.split(points: { { number } }, size: number): { { number } }
	local order = SeatGroups.around(points, middleOf(points))
	local out = {}
	for _, run in SeatGroups.chunk(#order, size) do
		table.insert(out, pick(order, run))
	end
	return out
end

function SeatGroups.groups(points: { { number } }, size: number): { number }
	local out = {}
	for g, run in SeatGroups.split(points, size) do
		for _, i in run do
			out[i] = g
		end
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
local function corner(recs: { Rec }, e: number, dir: { number }, used: { [number]: boolean }, room: number)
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

-- the curved bench through seat j (SeatGroups.ring), in order round its centre from its opening and measured along the
-- arc, its end seats with their opening's offsets (SeatGroups.mouth); nil when it is on none
local function curvedRow(recs: { Rec }, j: number, cfg: { ApproachGap: number, StandRoom: number }): { Step }?
	local looks = {}
	for i, r in recs do
		looks[i] = { p = r.p, look = r.look }
	end
	local ring = SeatGroups.ring(looks, j, recs[j].d / 2)
	if not ring then
		return nil
	end
	local c, r = ring.centre, ring.radius
	local points = {}
	for i, k in ring.members do
		points[i] = recs[k].p
	end
	local order = pick(ring.members, SeatGroups.around(points, c))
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
			step.extra = SeatGroups.mouth(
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

function SeatGroups.line(recs: { Rec }, j: number, cfg: { ApproachGap: number, StandRoom: number }): ({ Step }, boolean)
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

-- ---------------------------------------------------------------- the place
-- a plain point on the floor plane (world x and z)
local function pointOf(p): { number }
	return { p.X, p.Z }
end

local function pointsOf(seats): { { number } }
	local out = {}
	for i, s in seats do
		out[i] = pointOf(s.Position)
	end
	return out
end

-- an instance under building by a dotted path ("Main.Furniture"), or nil
local function find(building, path: string)
	local node = building
	for _, name in string.split(path, ".") do
		node = node and node:FindFirstChild(name)
	end
	return node
end

local function seatsUnder(inst)
	local out = {}
	for _, d in inst:GetDescendants() do
		if d:IsA("Seat") then
			table.insert(out, d)
		end
	end
	return out
end

-- the tops (TOPS) among a model's children, their middles as plain points ordered along their spread
local function topsOf(model): { { number } }
	local out = {}
	for _, c in model:GetChildren() do
		if TOPS[c.Name] and c:IsA("BasePart") then
			table.insert(out, pointOf(c.Position))
		end
	end
	if #out > 1 then
		local ax = SeatGroups.axis(out)
		local along = {}
		for i, p in out do
			along[i] = p[ax]
		end
		out = pick(out, SeatGroups.order(along))
	end
	return out
end

-- the seats ordered along the axis they spread furthest along
local function alongRun(seats)
	local points = pointsOf(seats)
	local ax = SeatGroups.axis(points)
	local along = {}
	for i, p in points do
		along[i] = p[ax]
	end
	return pick(seats, SeatGroups.order(along))
end

local function byName(a, b)
	if a.Name ~= b.Name then
		return a.Name < b.Name
	end
	return a:GetFullName() < b:GetFullName()
end

-- the floor under a group's seats (the lowest hit straight below them, its holders ignored), else its lowest seat's
-- underside
local function floorY(seats, holders, cfg): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = holders
	local floor, low = nil, math.huge
	for _, s in seats do
		low = math.min(low, s.Position.Y - s.Size.Y / 2)
		local hit = workspace:Raycast(s.Position, Vector3.new(0, -cfg.SeatFloorProbe, 0), params)
		if hit then
			floor = math.min(floor or math.huge, hit.Position.Y)
		end
	end
	return floor or low
end

function SeatGroups.unseated(name: string, patterns: { string }?): boolean
	if patterns == nil then
		return false
	end
	for _, p in patterns do
		if string.match(name, p) then
			return true
		end
	end
	return false
end

function SeatGroups.scan(building, cfg): { any }
	local groups, keys = {}, {}
	local function add(key: string, zone: string, seats, holders)
		if #seats == 0 then
			return
		end
		local base, n = key, 1
		while keys[key] do
			n += 1
			key = base .. "~" .. n
		end
		keys[key] = true
		local mid = middleOf(pointsOf(seats))
		table.insert(groups, {
			key = key,
			zone = zone,
			venue = cfg.Zones[zone],
			seats = seats,
			capacity = #seats,
			centre = Vector3.new(mid[1], floorY(seats, holders, cfg), mid[2]),
		})
	end
	-- one holder's seats as one table, split past PartyMax
	local function oneTable(holder, zone: string, seats)
		local runs = SeatGroups.split(pointsOf(seats), cfg.PartyMax)
		if #runs <= 1 then
			add(holder:GetFullName(), zone, pick(seats, runs[1] or {}), { holder })
			return
		end
		for k, run in runs do
			add(holder:GetFullName() .. "#" .. k, zone, pick(seats, run), { holder })
		end
	end

	local zones = {}
	for zone in cfg.Zones do
		table.insert(zones, zone)
	end
	table.sort(zones)
	for _, zone in zones do
		-- the holders: the outermost Model under the zone folder over each seat (the seat itself in none)
		local folder = find(building, zone)
		local seatsOf, holders = {}, {}
		local function hold(holder, seat)
			if not seatsOf[holder] then
				seatsOf[holder] = {}
				table.insert(holders, holder)
			end
			table.insert(seatsOf[holder], seat)
		end
		if folder then
			for _, seat in seatsUnder(folder) do
				local holder, node = seat, seat.Parent
				while node and node ~= folder do
					if node:IsA("Model") then
						holder = node
					end
					node = node.Parent
				end
				if not SeatGroups.unseated(holder.Name, cfg.Unseated) then
					hold(holder, seat)
				end
			end
		end
		for _, stray in cfg.Strays do
			local from = stray.zone == zone and find(building, stray.folder)
			if from then
				for _, child in from:GetChildren() do
					if string.match(child.Name, stray.name) then
						for _, seat in seatsUnder(child) do
							hold(child, seat)
						end
					end
				end
			end
		end
		table.sort(holders, byName)

		local rows, sofas = {}, {}
		for _, holder in holders do
			local seats, name = seatsOf[holder], holder.Name
			if string.match(name, ROW) then
				table.insert(rows, holder)
			elseif string.match(name, SOFA) then
				table.insert(sofas, holder)
			elseif string.match(name, RUN) then
				local run = alongRun(seats)
				for k, idx in SeatGroups.chunk(#run, cfg.BarRun) do
					add(holder:GetFullName() .. "#" .. k, zone, pick(run, idx), { holder })
				end
			elseif string.match(name, BANQUETTE) and holder:IsA("Model") and #topsOf(holder) > 0 then
				for k, idx in SeatGroups.nearest(pointsOf(seats), topsOf(holder)) do
					if #idx > 0 then
						add(holder:GetFullName() .. "#" .. k, zone, alongRun(pick(seats, idx)), { holder })
					end
				end
			else
				oneTable(holder, zone, seats)
			end
		end

		-- the communal counter: its rows, facing pairs along it
		if #rows > 0 then
			local positions, all = {}, {}
			for r, holder in rows do
				for _, p in pointsOf(seatsOf[holder]) do
					table.insert(all, p)
				end
				positions[r] = {}
			end
			local ax = SeatGroups.axis(all)
			for r, holder in rows do
				for i, p in pointsOf(seatsOf[holder]) do
					positions[r][i] = p[ax]
				end
			end
			for k, group in SeatGroups.rows(positions, cfg.CommunalRun) do
				local seats = {}
				for _, ri in group do
					table.insert(seats, seatsOf[rows[ri[1]]][ri[2]])
				end
				add(rows[1].Parent:GetFullName() .. ".Rows#" .. k, zone, seats, rows)
			end
		end

		-- the sunken lounge: each sofa to its nearest coffee table
		if #sofas > 0 then
			local tables, centres = {}, {}
			for _, c in (folder and folder:GetChildren() or {}) do
				if string.match(c.Name, COFFEE) and c:IsA("Model") then
					local top = topsOf(c)[1]
					if top then
						table.insert(tables, c)
						table.insert(centres, top)
					end
				end
			end
			if #tables == 0 then
				for _, holder in sofas do
					oneTable(holder, zone, seatsOf[holder])
				end
			else
				local middles = {}
				for i, holder in sofas do
					middles[i] = middleOf(pointsOf(seatsOf[holder]))
				end
				for t, idx in SeatGroups.nearest(middles, centres) do
					local seats, held = {}, { tables[t] }
					for _, i in idx do
						table.insert(held, sofas[i])
						for _, s in seatsOf[sofas[i]] do
							table.insert(seats, s)
						end
					end
					add(
						tables[t]:GetFullName(),
						zone,
						pick(seats, SeatGroups.around(pointsOf(seats), centres[t])),
						held
					)
				end
			end
		end
	end
	return groups
end

function SeatGroups.view(groups: { any }, players: { any }, isParty: ((any) -> boolean)?, cfg): { any }
	local characters, roots = {}, {}
	for _, p in players do
		local character = p.Character
		if character then
			characters[character] = true
			local root = character:FindFirstChild("HumanoidRootPart")
			if root then
				table.insert(roots, root.Position)
			end
		end
	end
	local out = {}
	for _, g in groups do
		local free, kept, npc, player = 0, 0, false, false
		for _, s in g.seats do
			local occupant, owner = s.Occupant, Claims.owner(s)
			if occupant == nil and not s.Disabled and owner == nil and s.Parent ~= nil then
				free += 1
			elseif occupant == nil and not s.Disabled and s.Parent ~= nil and HostRules.isPlayerHold(owner) then
				kept += 1
			end
			if owner ~= nil and (isParty == nil or isParty(owner)) then
				npc = true
			end
			if occupant and characters[occupant.Parent] then
				player = true
			end
		end
		if not player then
			for _, r in roots do
				if math.sqrt((r.X - g.centre.X) ^ 2 + (r.Z - g.centre.Z) ^ 2) <= cfg.PlayerNear then
					player = true
					break
				end
			end
		end
		table.insert(out, {
			key = g.key,
			zone = g.zone,
			venue = g.venue,
			capacity = g.capacity,
			free = free,
			kept = kept,
			npc = npc,
			player = player,
			room = g.room,
			group = g,
		})
	end
	return out
end

function SeatGroups.seats(group): { any }
	return table.clone(group.seats)
end

function SeatGroups.join(a, b)
	local seats = table.clone(a.seats)
	for _, s in b.seats do
		table.insert(seats, s)
	end
	return {
		key = a.key,
		zone = a.zone,
		venue = a.venue,
		seats = seats,
		capacity = a.capacity + b.capacity,
		centre = (a.centre + b.centre) / 2,
		room = a.room,
		tables = { a, b },
	}
end

-- whether a seat's first approach (points[1]) is near it: within its longest half-side + ApproachGap + SitReach
-- (flat), so sitting from there is a step, not a pull across the furniture
local function near(seat, points, cfg): boolean
	local p = points[1]
	return p ~= nil
		and math.sqrt((p.X - seat.Position.X) ^ 2 + (p.Z - seat.Position.Z) ^ 2)
			<= math.max(seat.Size.X, seat.Size.Z) / 2 + cfg.ApproachGap + cfg.SitReach
end

-- seat's bench (the module header): its seats in order along it, each { seat, a (along it), w (its width), edge (a
-- joined bench's gap to the seat before), extra (an end seat's opening offsets, as flat Vector3s) }, seat among them,
-- and whether it is joined round corners
local function benchRow(seat, cfg): ({ any }, boolean)
	local level, recs, j = {}, {}, 1
	for _, s in seat.Parent:GetChildren() do
		if s:IsA("Seat") and math.abs((s.Position - seat.Position):Dot(seat.CFrame.UpVector)) <= seat.Size.Y / 2 then
			table.insert(level, s)
			local look = Vector3.new(s.CFrame.LookVector.X, 0, s.CFrame.LookVector.Z).Unit
			table.insert(recs, { p = pointOf(s.Position), look = { look.X, look.Z }, w = s.Size.X, d = s.Size.Z })
			if s == seat then
				j = #level
			end
		end
	end
	local line, joined = SeatGroups.line(recs, j, cfg)
	local row = {}
	for i, e in line do
		local extra = nil
		if e.extra ~= nil then
			extra = {}
			for _, o in e.extra do
				table.insert(extra, Vector3.new(o[1], 0, o[2]))
			end
		end
		row[i] = { seat = level[e.k], a = e.a, w = e.w, edge = e.edge, extra = extra }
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

function SeatGroups.approaches(seat, cfg, approaches): { any }
	local row = benchRow(seat, cfg)
	return approaches(seat, cfg, row[indexIn(row, seat)].extra)
end

function SeatGroups.bench(seat, cfg, approaches, size: number?): any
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
		groups = SeatGroups.groups(points, groupSize)
	end
	for k, e in row do
		e.g = groups[k]
		e.points = if e.seat ~= seat and open(k) then approaches(e.seat, cfg, e.extra) else {}
		e.near = e.seat ~= seat and open(k) and near(e.seat, e.points, cfg)
	end
	local i = SeatGroups.entry(row, j, cfg.StandRoom)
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

function SeatGroups.clear(bench, humanoid): boolean
	for _, s in bench.path do
		if s.Occupant and s.Occupant ~= humanoid then
			return false
		end
	end
	return true
end

function SeatGroups.leaveTo<P>(bench: { points: { P } }?, slid: boolean, stored: P?): P?
	if not slid or bench == nil or (stored ~= nil and table.find(bench.points, stored) ~= nil) then
		return stored
	end
	return if bench.points[1] ~= nil then bench.points[1] else stored
end

return SeatGroups
