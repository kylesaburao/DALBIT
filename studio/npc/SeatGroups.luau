-- The house's customer tables (phase 6a): finds the seat groups in the live Building and gives Seating its view of
-- them each time the NPC script asks. The grouping (docs/detail-notes/6a/seat-groups.md) is pure functions over
-- plain numbers (SeatOrder's), so the offline tests drive them; the Roblox scanning is a thin layer over them. The benches
-- (a seat taken from its bench's near seat, the joining and approaches) are SeatBench's. Both modules' names are
-- re-exported here, so every caller reaches them as SeatGroups.<name>. Values come from cfg (Kit.Npc, passed in, never
-- required): Zones, Strays, PartyMax, BarRun, CommunalRun, SeatFloorProbe (how far under a seat the floor ray looks for
-- its group's centre) and PlayerNear.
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
--   SeatGroups.unseated(name, patterns)  -- whether a holder named name matches one of patterns (nil: none), so its
--                                        -- seats are left to players
-- Re-exported from SeatOrder (pure, on plain numbers; a point is { x, y }): chunk, order, axis, around, nearest, rows,
-- split, groups (SeatOrder's header says each). Re-exported from SeatBench (the benches, brief 14 section 5 item 7):
-- bench, approaches, clear, leaveTo, entry, line, ring, mouth and the types Rec and Step (SeatBench's header says each).
-- Mirror of studio/npc/SeatGroups.luau in the project folder.
local SeatGroups = {}

-- the shared claims: by instance in the place, by path in the offline tests
local Claims = require(if script then script.Parent.Claims else "./Claims")
-- what a player hold is (a reservation's owner)
local HostRules = require(if script then script.Parent.HostRules else "./HostRules")
local SeatOrder = require("./SeatOrder")
local SeatBench = require("./SeatBench")

-- the Build's holder and part names the rules go by (studio/build/Build.luau, Build/Fitout.luau)
local RUN = "Stools$" -- a bar's stool run
local ROW = "^Stools_" -- a row of the communal counter
local BANQUETTE = "^Banquette_" -- a banquette with its tables in its model
local SOFA = "^Sofa_" -- a sunken-lounge sofa
local COFFEE = "^CoffeeTable_" -- a sunken-lounge coffee table
local TOPS = { TableTop = true, Top = true } -- a table's top: a plain round table's, an A7 top's field

export type Rec = SeatBench.Rec
export type Step = SeatBench.Step

local pick, middleOf, pointOf = SeatOrder.pick, SeatOrder.middleOf, SeatOrder.pointOf

-- ---------------------------------------------------------------- re-exports
SeatGroups.chunk = SeatOrder.chunk
SeatGroups.order = SeatOrder.order
SeatGroups.axis = SeatOrder.axis
SeatGroups.around = SeatOrder.around
SeatGroups.nearest = SeatOrder.nearest
SeatGroups.rows = SeatOrder.rows
SeatGroups.split = SeatOrder.split
SeatGroups.groups = SeatOrder.groups
SeatGroups.entry = SeatBench.entry
SeatGroups.line = SeatBench.line
SeatGroups.ring = SeatBench.ring
SeatGroups.mouth = SeatBench.mouth
SeatGroups.approaches = SeatBench.approaches
SeatGroups.bench = SeatBench.bench
SeatGroups.clear = SeatBench.clear
SeatGroups.leaveTo = SeatBench.leaveTo

-- ---------------------------------------------------------------- the place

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

return SeatGroups
