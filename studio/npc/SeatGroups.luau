-- The house's customer tables (phase 6a): finds the seat groups in the live Building and gives Seating its view of
-- them each time the NPC script asks. The grouping (docs/detail-notes/6a/seat-groups.md) is pure functions over
-- plain numbers, so the offline tests drive it; the Roblox scanning is a thin layer over them. Values come from cfg
-- (Kit.Npc, passed in, never required): Zones, Strays, PartyMax, BarRun, CommunalRun, SeatFloorProbe (how far under
-- a seat the floor ray looks for its group's centre) and PlayerNear; for benches, ApproachGap, SitReach and StandRoom.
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
-- Benches (brief 14 §5 item 7): a seat whose first approach (approaches(seat, cfg, extra)[1], NpcWalk.approaches passed
-- in) is not near it (within its longest half-side + ApproachGap + SitReach, flat), such as a booth seat closed by the
-- glass or the back of a horseshoe (brief 20), is taken from the nearest seat of its bench that has a near one, sliding
-- along the bench through the seats between (NpcWalk.slide). Its bench: the Seats under the same parent, within half
-- its height of it, joined side by side (less than StandRoom, a body's width, between neighbours' edges along the
-- bench), either straight (facing the same way, in line with it: within half its depth) or, when no other seat is in
-- line with it, curved (facing one centre, each at its distance from it within half its depth: SeatGroups.ring), in
-- order round the centre from the bench's widest gap (its opening) and measured along the arc. A curved bench's end
-- seats are also approached from its opening (SeatGroups.mouth: points on the seats' circle past the end, the extra
-- offsets approaches tries first), so a horseshoe is taken through its opening.
--   SeatGroups.bench(seat, cfg, approaches)    -- nil when seat is sat on from the floor, else { from (the bench's
--       seat it is taken from), seat, path (the seats from from to seat, both included, in order along the bench),
--       points (from's approaches) }
--   SeatGroups.approaches(seat, cfg, approaches) -- seat's approaches, with its opening's when it ends a curved bench
--   SeatGroups.clear(bench, humanoid)          -- no one but humanoid sits on its path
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
--   SeatGroups.entry(row, j, gap)      -- a bench's seats in order along it, each { a (along it), w (its width), near };
--                                      -- the index of the nearest near seat seat j is taken from, joined to it
--                                      -- (neighbours' edges less than gap apart), or nil when j is near or none is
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

-- ---------------------------------------------------------------- pure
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
		local gap = if k < n then angles[sorted[k + 1]] - angles[sorted[k]] else angles[sorted[1]] + TURN - angles[sorted[n]]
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

function SeatGroups.entry(row: { { a: number, w: number, near: boolean } }, j: number, gap: number): number?
	if row[j].near then
		return nil
	end
	local best, bestD = nil, math.huge
	for _, step in { -1, 1 } do
		local k = j
		while row[k + step] and math.abs(row[k + step].a - row[k].a) - (row[k].w + row[k + step].w) / 2 < gap do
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

function SeatGroups.mouth(centre: { number }, radius: number, angle: number, side: number, from: number, gap: number,
	step: number, open: number): { { number } }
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

local function middleOf(points: { { number } }): { number }
	local x, y = 0, 0
	for _, p in points do
		x += p[1]
		y += p[2]
	end
	return { x / #points, y / #points }
end

local function pick(list, idx)
	local out = {}
	for _, i in idx do
		table.insert(out, list[i])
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
	for _, p in patterns or {} do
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
		local order = pick(seats, SeatGroups.around(pointsOf(seats), middleOf(pointsOf(seats))))
		if #order <= cfg.PartyMax then
			add(holder:GetFullName(), zone, order, { holder })
			return
		end
		for k, run in SeatGroups.chunk(#order, cfg.PartyMax) do
			add(holder:GetFullName() .. "#" .. k, zone, pick(order, run), { holder })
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
					add(tables[t]:GetFullName(), zone, pick(seats, SeatGroups.around(pointsOf(seats), centres[t])), held)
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
	return { key = a.key, zone = a.zone, venue = a.venue, seats = seats, capacity = a.capacity + b.capacity,
		centre = (a.centre + b.centre) / 2, room = a.room, tables = { a, b } }
end

-- whether a seat's first approach (points[1]) is near it: within its longest half-side + ApproachGap + SitReach
-- (flat), so sitting from there is a step, not a pull across the furniture
local function near(seat, points, cfg): boolean
	local p = points[1]
	return p ~= nil and math.sqrt((p.X - seat.Position.X) ^ 2 + (p.Z - seat.Position.Z) ^ 2)
		<= math.max(seat.Size.X, seat.Size.Z) / 2 + cfg.ApproachGap + cfg.SitReach
end

-- seat's bench (the module header): its seats in order along it, each { seat, a (along it), w (its width), extra (a
-- curved bench's end seat: its opening's offsets, SeatGroups.mouth, as flat Vector3s) }, seat among them
local function benchRow(seat, cfg)
	local cf = seat.CFrame
	local row, level = {}, {}
	for _, s in seat.Parent:GetChildren() do
		local off = s:IsA("Seat") and s.Position - seat.Position
		if off and math.abs(off:Dot(cf.UpVector)) <= seat.Size.Y / 2 then
			table.insert(level, s)
			if
				s.CFrame.LookVector:Dot(cf.LookVector) > 1 - FACING_TOL
				and math.abs(off:Dot(cf.LookVector)) <= seat.Size.Z / 2
			then
				table.insert(row, { a = off:Dot(cf.RightVector), w = s.Size.X, seat = s })
			end
		end
	end
	if #row > 1 then
		table.sort(row, function(u, v)
			return u.a < v.a
		end)
		return row
	end
	-- no seat in line with it: a curved bench, if its siblings face one centre with it
	local recs, j = {}, nil
	for i, s in level do
		local look = Vector3.new(s.CFrame.LookVector.X, 0, s.CFrame.LookVector.Z).Unit
		recs[i] = { p = pointOf(s.Position), look = { look.X, look.Z } }
		if s == seat then
			j = i
		end
	end
	local ring = SeatGroups.ring(recs, j, seat.Size.Z / 2)
	if not ring then
		return row
	end
	local members = pick(level, ring.members)
	local order = pick(members, SeatGroups.around(pointsOf(members), ring.centre))
	local c, r = ring.centre, ring.radius
	local angles = {}
	for k, s in order do
		local p = pointOf(s.Position)
		angles[k] = math.atan2(p[2] - c[2], p[1] - c[1])
	end
	-- the opening: the turn from the last seat round to the first
	local open = (angles[1] - angles[#order]) % TURN
	row = {}
	for k, s in order do
		local entry = { a = r * ((angles[k] - angles[1]) % TURN), w = s.Size.X, seat = s }
		if k == 1 or k == #order then
			entry.extra = {}
			for _, o in SeatGroups.mouth(c, r, angles[k], if k == 1 then -1 else 1, s.Size.X / 2, cfg.ApproachGap,
				cfg.StandRoom, open) do
				table.insert(entry.extra, Vector3.new(o[1], 0, o[2]))
			end
		end
		table.insert(row, entry)
	end
	return row
end

local function indexIn(row, seat)
	for k, e in row do
		if e.seat == seat then
			return k
		end
	end
	return nil
end

function SeatGroups.approaches(seat, cfg, approaches): { any }
	local row = benchRow(seat, cfg)
	return approaches(seat, cfg, row[indexIn(row, seat)].extra)
end

function SeatGroups.bench(seat, cfg, approaches): any
	local row = benchRow(seat, cfg)
	local j = indexIn(row, seat)
	if near(seat, approaches(seat, cfg, row[j].extra), cfg) then
		return nil
	end
	for _, e in row do
		e.points = if e.seat == seat then {} else approaches(e.seat, cfg, e.extra)
		e.near = e.seat ~= seat and near(e.seat, e.points, cfg)
	end
	local i = SeatGroups.entry(row, j, cfg.StandRoom)
	if not i then
		return nil
	end
	local path = {}
	for k = i, j, if i < j then 1 else -1 do
		table.insert(path, row[k].seat)
	end
	return { from = row[i].seat, seat = seat, path = path, points = row[i].points }
end

function SeatGroups.clear(bench, humanoid): boolean
	for _, s in bench.path do
		if s.Occupant and s.Occupant ~= humanoid then
			return false
		end
	end
	return true
end

return SeatGroups
