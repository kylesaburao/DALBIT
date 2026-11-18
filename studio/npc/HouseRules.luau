-- The house life's rules (phase 6a): the decisions the Life script (ServerScriptService.DalbitNpcs.Life) makes beyond
-- the party and staff machines, as pure functions over plain numbers and tables, so the offline tests drive them. No
-- Roblox API. A plan point is { x, y }; values come from cfg (Kit.Npc, passed in, never required).
--
--   HouseRules.regroup(results, n, now, wait) -- a party walk's verdict: "Arrived", "Failed" or nil (still walking)
--       results[i]: member i's walk, nil while walking, else { ok = boolean, at = when it ended }. Arrived when every
--       member is done and one got there (or the party has no members), or wait seconds after the first got there;
--       Failed when every member is done and none got there.
--   HouseRules.lateGuests(results, n, since, now, limit) -- a leaving party's gather in the lift hall, cut at limit
--       seconds after it began (since): the indices (in order) of the members whose walk (results, as regroup's) is
--       not done once the limit is up, so the party goes on without them; none before it
--   HouseRules.spread(centre, dir, n, gap, perRow) -- n plan points for a group standing together: rows of perRow
--       across dir, gap apart, centred on the line through centre; the first row at centre, each next row gap further
--       along dir (dir a plan vector, its length ignored)
--   HouseRules.guardsBehind(guards, centre, dir, gap, perRow) -- a visit's party standing together (the greeting):
--       member i's plan point (guards[i] true for a bodyguard). The others spread from centre (spread's rows, in
--       their order), the bodyguards in rows of their own starting a gap past the others' last row, so no bodyguard's
--       place is another member's
--   HouseRules.clearStands(stands, isClear) -- the stands (by member index) whose isClear(stand) is true, and the
--       sorted indices of those that are not (a stand on a bench, past glass): kept, dropped
--   HouseRules.post(rect, side, gap, along) -- a post beside a counter or desk: { at, toward }, at gap out from rect's
--       side ("N", "S", "E" or "W"), along of the way along that side (0 its west or south end, 1 the other; nil the
--       middle), toward the point on the side straight in front, so whoever stands there faces the rect
--   HouseRules.slot(k, n)              -- the k-th of n evenly spaced places along a side: k / (n + 1)
--   HouseRules.slotApart(k, n, length, room) -- slot's place along a side length long, where its places stand at least
--       room apart; else the middle of the k-th of n equal shares of the side, (k - 0.5) / n, its places length / n apart
--   HouseRules.postRooms(gap, agentRadius, standRoom) -- the clear rooms a post gap off its side tries, widest first:
--       the path agent's (2 * agentRadius) then a body's (standRoom) at gap agentRadius or more; a body's alone below
--       it; none (placed by spacing alone, no clear check) below standRoom / 2, a work top's stand whose body touches
--       its counter by design
--   HouseRules.greetSpot(plan, host, gap) -- where an arriving party stops for the host's bow, and the way its rows
--       step: midway between the core door's middle (CORE_DOOR, in the core's south face) and the host's post (host),
--       gap south of that face, rows stepping on south, away from the core
--   HouseRules.liftHall(plan, key, kit, doors, at, lobbyPieces) -- the lift hall on floor key (a Kit.Lifts.Floors key)
--       as lobbySpots reads it, from what the build lays out there: rect, plan.LOBBY inside its cladding
--       (kit.LiftHall.CLAD_D); doors (Lifts.doors) and at (Lifts.at); panels, the signs on the door walls no body
--       stands in front of (LiftBuild.landing's): each bank's call panel centred on its wall between the bank's first
--       two doors, kit.Lifts.CallPanel.w wide, and the directory board (kit.Lifts.Directory) on the wall between its
--       bank's doors Between and the next, between their architraves (kit.Detail.LIFT_FRAME_W and Margin in); pieces, the rects
--       of lobbyPieces(layout) (Circulation.lobbyPieces) for the layout kit.LiftHall.Console names for the floor (none
--       without one), on kit.Lifts.MAIN the spawn pad (plan.LOBBY_SPAWN, kit.Detail.SPAWN square), and on every floor the
--       staff teleport's landing (kit.Lifts.Teleport, a point); lane, the span of the core door the hall is entered by
--       (plan.CORE_DOOR)
--   HouseRules.lobbySpots(hall, cfg) -- a lift hall's waiting spots, from its built geometry: { [door index] = {
--       toward (the door's middle on its face), spots = { { at, toward } } } }, one row per lift door (hall.doors' order:
--       Lifts.doors', so door i is car i's), nearest the door's middle first. Each door is flanked (the user's choice,
--       brief 24 item 8): two spots a step back from its wall (cfg.Back, or a piece's depth plus cfg.Clear when deeper:
--       the deepest piece standing against that wall between its outermost doors, a bench on a pier), their centres on
--       its opening's jamb lines, both facing the
--       opening's middle, so the riders' lane between the two waiters is the opening less a body. A jamb's spot whose
--       body (cfg.Body each side) would stand in front of a sign on its wall (hall.panels: a call panel, the directory
--       board; { axis, face, inward, a0, a1 }, as a door) moves toward the door's middle just clear of it (that door's
--       lane narrows), never past the middle. A spot within cfg.Clear of the hall's end walls or of a piece standing in
--       it (hall.pieces: plan rects) is left out, its door keeping the other; none on a wall whose row would stand in
--       the hall's middle walking line (hall.lane: the span across the hall its entry door takes, { u0, u1 } along the
--       doors' normal) or within cfg.Clear of the hall's far wall.
--       hall: { rect (the hall inside its walls' faces, a plan rect), doors (Lifts.doors), at (Lifts.at), lane, pieces,
--       panels }; cfg: Kit.Npc.Waiting.
--   HouseRules.waitSpots(byDoor, door, n, from, free) -- where a waiting party of n stands: up to n { door, k } picks
--       of byDoor (lobbySpots'), together, never one spot twice. Round door (an index: its assigned car's), else round
--       the door with room for all n (free(door, k) true) nearest from (a plan point: the party; nil for any), else the
--       one with the most room: that door's free spots, then the free spots of the others by their distance from it.
--       Fewer than n when the hall has too few free spots: no spot is shared and there is no second row (the user,
--       bug triage 2026-10-31 item 3), so the guests past the last wait where they are
--   HouseRules.regroupSpot(plan, gap)  -- where a party leaving ECLIPSE gathers, and the way its rows step: inside the
--       club's flush door (CLUB_DOOR, in the bar-lounge wall at INT_X), gap into the vestibule, rows stepping on east
--   HouseRules.area(zone, y, cfg)      -- the service area of a table in zone whose centre is at plan y: cfg.Areas splits
--       a zone at a plan y into a south and a north area; any other zone is its own area
--   HouseRules.covered(roster, empty)  -- the set of service areas some server covers (a roster entry's zones); the
--       entries in empty (a set keyed by entry: a post whose body could not be built) cover none
--   HouseRules.interleave(a, b)        -- a's and b's items taken by turns (a first), the longer list's rest after
--   HouseRules.walla(seated, seats, cfg) -- { [walla zone] = level 0..1 }: cfg.Walla lists each walla zone's seat zones;
--       the level is the zone's seated count over cfg.WallaFull of its seats, at most 1 (0 with no seats)
--   HouseRules.visits(open, sitting)   -- the tables a player sat down at since the last call, and those they left:
--       started, ended (lists of keys, sorted); open (a set) is updated to sitting
--   HouseRules.roomAt(point, rooms)    -- the key of the first of rooms ({ { key, rect = { x0, y0, x1, y1 } } }) whose
--       rect holds point (edges included), else nil: the private room a table stands in
--   HouseRules.floorAt(z, floors)      -- the key of the floor (floors = { [key] = { z = height } }) nearest height z
--   HouseRules.floorNear(z, floors, band) -- floorAt's key when height z is within band of that floor, else nil (a body
--       off every floor: fallen out of the house)
--   HouseRules.unblock(inDoor, aboard) -- a boarding guest as its party's hold on the lift's doors ends: nil when it
--       does not hold the doors (inDoor: Lifts' door-line test), else where it is set so no NPC holds them on: "Cab"
--       (its spot in the car) when its party counts it aboard, "Lobby" (its lobby point) when it is a straggler
--   HouseRules.retryWait(tries, elapsed, cfg) -- a walk whose tries-th try found no path, elapsed seconds after its
--       first: the seconds to wait before the next try (cfg.BlockedTime, doubled each try, at most what is left of
--       cfg.StuckTime), or nil once StuckTime has passed (it gives up; its caller sets the walker onto its place once)
--   HouseRules.walkBack(off, offFor, sinceBack, cfg) -- whether a dancer off its spot walks back now: off (flat studs
--       from it), offFor (seconds past SpotReach, nil while within it), sinceBack (seconds since its last walk back,
--       math.huge for never). Past WalkBackReach, or past SpotReach longer than SettleTime + DriftTimeout, at most once
--       every BlockedTime
--   HouseRules.lostOnReset(sinceSet, cfg) -- whether a walker whose walk gave up again, sinceSet seconds after its last
--       reset onto the same place (math.huge for never), is lost: under StuckTime (a walk that is truly stuck takes
--       StuckTime itself, so only a body with nowhere to walk from gives up twice that fast)
--   HouseRules.takeLook(count, uses, rng, near) -- a look index in 1..count, or nil when count is 0: the least worn
--       (uses[i]: how many wear look i now, nil for none), so every look is worn once before any twice; among those, the
--       least near (near[i]: how close look i's wearers are, 0 or nil for none or far, higher nearer), so a look worn
--       again goes where it is not seen with its twin; then at random (rng), or the lowest index with no rng
--   HouseRules.addWorn(uses, worn)     -- a copy of uses with worn's counts (look index -> wearers elsewhere) added
--   HouseRules.roster(looks, n, kindOf, rng) -- n looks from a pool, worn again past its size: each kind (kindOf(look),
--       such as the build's head) keeps its share of the pool in the n (largest remainders), and within a kind every
--       look is taken once before any twice (takeLook)
--   HouseRules.staffLooks(roster, poolSize, placeOf) -- per roster entry, the index of the look it wears in its
--       uniform's pool (entry.look; poolSize(key) its looks, 0 for none, giving nil): in roster order, each the least
--       worn of its uniform (takeLook with no rng), and among those the one whose wearers stand furthest off: placeOf(e)
--       gives an entry's { post, floor }, a wearer at the same post the nearest, on the same floor next
--   HouseRules.pickOther(weights, current, rng) -- a weighted pick that is not current when anything else has weight
--   HouseRules.warm(party, now, cfg, rng) -- a party whose seats are claimed, moved by the machine's own events to its
--       stay, with what is left of it drawn between cfg.StartMin (or the whole stay, if shorter) and the whole stay
--   HouseRules.rejoin(mine, seated, clubStay) -- a celebrity's star (or member) walked away from its party, or lent to
--       the club, coming back: "Party" when its want is no longer that walk's (mine false: its party gave it a newer
--       one, which it carries out), else "Seat" (its party seated with a seat for it), "Club" (its party staying in
--       the club: it dances again) or "Stand"
--   HouseRules.lentOver(lentAt, now, limit) -- whether a body lent to the club at lentAt (nil: not lent) has been lent
--       longer than limit seconds at now, so its party takes it back
--   HouseRules.lentToReclaim(members, now, limit) -- the members (records with a lent { at } or nil) lent past limit at
--       now, in order: the bodies Visit.reclaim takes back
--   HouseRules.ahead(post)             -- the plan point a stud ahead of post { x, y, yaw } (Plan's posts: yaw counter-
--       clockwise from north, FACE_N 0 and FACE_W 90): the point it faces, as a post's toward
--   HouseRules.clubRoom(members, free) -- a celebrity visit's places in its ECLIPSE leg: member k's set ("Vip", a
--       dance inlay tile; "Stand", a standing place on the VIP ledge; "Pit", a pit spot), given each member's
--       { guard, star } and how many of each set are free ({ Vip, Stand, Pit }): the dancers (no guards), stars
--       first, on tiles while any are free; the guards on standing places; the dancers left on standing places; the
--       guards left on tiles; whoever is left in the pit. Nil, with the shortfall, when even the pit has too few
--   HouseRules.lobbyPlaces(posts, spots, photo) -- where a visit's fans and photographer stand in the lobby (49):
--       member k's place (posts[k], its post: "Photo" for the photographer) in posts' order, the photographer's photo,
--       each fan's the at of the next of spots (Life's lobbyPoints records, { at, face }), one per fan in order; nil
--       for a fan past the last spot (a full hall: it stands where it is)
--   HouseRules.fansOf(spec)            -- a party whose people are given (Life's Visit.newFixedParty): the star party
--       a fans' and photographer's spec goes with (its starParty), or nil for a celebrity visit's own party. The visit's
--       record (CelebRuntime's) carries lobby, its fans' members, so the kind is never read from lobby
-- Mirror of studio/npc/HouseRules.luau in the project folder.
local HouseRules = {}

-- the machine: by instance in the place, by path in the offline tests
local Machine = require(if script then script.Parent.Machine else "./Machine")

function HouseRules.regroup(results: { any }, n: number, now: number, wait: number): string?
	local done, ok, first = 0, 0, math.huge
	for i = 1, n do
		local r = results[i]
		if r ~= nil then
			done += 1
			if r.ok then
				ok += 1
				first = math.min(first, r.at)
			end
		end
	end
	if done == n then
		return if ok > 0 or n == 0 then "Arrived" else "Failed"
	end
	if ok > 0 and now - first >= wait then
		return "Arrived"
	end
	return nil
end

function HouseRules.lateGuests(results: { any }, n: number, since: number, now: number, limit: number): { number }
	local out = {}
	if now - since < limit then
		return out
	end
	for i = 1, n do
		if results[i] == nil then
			table.insert(out, i)
		end
	end
	return out
end

function HouseRules.spread(centre: { number }, dir: { number }, n: number, gap: number, perRow: number): { { number } }
	local len = math.sqrt(dir[1] ^ 2 + dir[2] ^ 2)
	local fx, fy = dir[1] / len, dir[2] / len
	-- across: dir turned a quarter
	local ax, ay = -fy, fx
	local out = {}
	for i = 1, n do
		local row = (i - 1) // perRow
		local inRow = math.min(perRow, n - row * perRow)
		local col = (i - 1) % perRow
		local off = (col - (inRow - 1) / 2) * gap
		local back = row * gap
		table.insert(out, { centre[1] + fx * back + ax * off, centre[2] + fy * back + ay * off })
	end
	return out
end

function HouseRules.guardsBehind(
	guards: { boolean },
	centre: { number },
	dir: { number },
	gap: number,
	perRow: number
): { { number } }
	local others, guarded = 0, 0
	for _, isGuard in guards do
		if isGuard then
			guarded += 1
		else
			others += 1
		end
	end
	local front = HouseRules.spread(centre, dir, others, gap, perRow)
	local len = math.sqrt(dir[1] ^ 2 + dir[2] ^ 2)
	local back = math.ceil(others / perRow) * gap / len
	local behind =
		HouseRules.spread({ centre[1] + dir[1] * back, centre[2] + dir[2] * back }, dir, guarded, gap, perRow)
	local out, f, b = {}, 0, 0
	for i, isGuard in guards do
		if isGuard then
			b += 1
			out[i] = behind[b]
		else
			f += 1
			out[i] = front[f]
		end
	end
	return out
end

function HouseRules.clearStands<T>(stands: { [number]: T }, isClear: (T) -> boolean): ({ [number]: T }, { number })
	local kept, dropped = {}, {}
	for k, stand in stands do
		if isClear(stand) then
			kept[k] = stand
		else
			table.insert(dropped, k)
		end
	end
	table.sort(dropped)
	return kept, dropped
end

function HouseRules.post(
	rect: { number },
	side: string,
	gap: number,
	along: number?
): { at: { number }, toward: { number } }
	local t = along or 0.5
	local x0, y0, x1, y1 = rect[1], rect[2], rect[3], rect[4]
	local x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
	if side == "N" then
		return { at = { x, y1 + gap }, toward = { x, y1 } }
	elseif side == "S" then
		return { at = { x, y0 - gap }, toward = { x, y0 } }
	elseif side == "E" then
		return { at = { x1 + gap, y }, toward = { x1, y } }
	elseif side == "W" then
		return { at = { x0 - gap, y }, toward = { x0, y } }
	end
	error("HouseRules.post: unknown side " .. tostring(side))
end

function HouseRules.slot(k: number, n: number): number
	return k / (n + 1)
end

function HouseRules.slotApart(k: number, n: number, length: number, room: number): number
	if length / (n + 1) >= room then
		return HouseRules.slot(k, n)
	end
	return (k - 0.5) / n
end

function HouseRules.postRooms(gap: number, agentRadius: number, standRoom: number): { number }
	if gap >= agentRadius then
		return { 2 * agentRadius, standRoom }
	elseif gap >= standRoom / 2 then
		return { standRoom }
	end
	return {}
end

function HouseRules.greetSpot(plan, host: { number }, gap: number): ({ number }, { number })
	local door = (plan.CORE_DOOR[1] + plan.CORE_DOOR[2]) / 2
	return { (door + host[1]) / 2, plan.CORE[2] - gap }, { 0, -1 }
end

function HouseRules.liftHall(plan, key: string, kit, doors: { any }, at, lobbyPieces)
	local l, clad = plan.LOBBY, kit.LiftHall.CLAD_D
	local panels = {}
	for b in kit.Lifts.Banks do
		local d1, d2 = doors[(b - 1) * plan.LIFTS_PER_BANK + 1], doors[(b - 1) * plan.LIFTS_PER_BANK + 2]
		local mid, half = (d1.a1 + d2.a0) / 2, kit.Lifts.CallPanel.w / 2
		table.insert(panels, { axis = d1.axis, face = d1.face, inward = d1.inward, a0 = mid - half, a1 = mid + half })
	end
	-- the directory board (LiftBuild's directory), on every landing: between the architraves of its bank's doors
	-- Between and the next
	local dr = kit.Lifts.Directory
	local first = (dr.Bank - 1) * plan.LIFTS_PER_BANK + dr.Between
	local a, b, gap = doors[first], doors[first + 1], kit.Detail.LIFT_FRAME_W + dr.Margin
	table.insert(panels, { axis = a.axis, face = a.face, inward = a.inward, a0 = a.a1 + gap, a1 = b.a0 - gap })
	local pieces = {}
	local layout = kit.LiftHall.Console[key]
	if layout then
		for _, piece in lobbyPieces(layout) do
			table.insert(pieces, piece.rect)
		end
	end
	if key == kit.Lifts.MAIN then
		local s, half = plan.LOBBY_SPAWN, kit.Detail.SPAWN / 2
		table.insert(pieces, { s[1] - half, s[2] - half, s[1] + half, s[2] + half })
	end
	-- the staff teleport's landing, the same plan point on every floor: a player set down there meets no waiting body
	local t = kit.Lifts.Teleport
	table.insert(pieces, { t.x, t.y, t.x, t.y })
	return {
		rect = { l[1] + clad, l[2] + clad, l[3] - clad, l[4] - clad },
		doors = doors,
		at = at,
		lane = plan.CORE_DOOR,
		pieces = pieces,
		panels = panels,
	}
end

local function dist(p: { number }, q: { number }): number
	return math.sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2)
end

-- whether two doors (or a door and a panel) stand in the same wall
local function sameWall(a, b): boolean
	return a.axis == b.axis and a.face == b.face and a.inward == b.inward
end

-- the step back of a door's front row: cfg.Back, or further where a piece stands against its wall between its outermost
-- doors (a bench on a pier): the deepest such piece's depth plus Clear
local function rowBack(hall, d, cfg): number
	local at = hall.at
	local first, last = math.huge, -math.huge
	for _, e in hall.doors do
		if sameWall(e, d) then
			first, last = math.min(first, e.a0), math.max(last, e.a1)
		end
	end
	local back = cfg.Back
	for _, q in hall.pieces do
		local qu0, qv0 = table.unpack(at(d, q[1], q[2]))
		local qu1, qv1 = table.unpack(at(d, q[3], q[4]))
		local near = math.min((qu0 - d.face) * d.inward, (qu1 - d.face) * d.inward)
		local far = math.max((qu0 - d.face) * d.inward, (qu1 - d.face) * d.inward)
		if near >= 0 and near < cfg.Clear and math.max(qv0, qv1) > first and math.min(qv0, qv1) < last then
			back = math.max(back, far + cfg.Clear)
		end
	end
	return back
end

-- a door's jamb lines (v along its wall), each moved toward the door's middle until its body (cfg.Body each side) is
-- clear of every sign's span on this wall; none past the middle
local function jambLines(hall, d, cfg): { number }
	local out = {}
	for _, side in { { v = d.a0, dir = 1 }, { v = d.a1, dir = -1 } } do
		local v = side.v
		local moved = true
		while moved do
			moved = false
			for _, panel in hall.panels do
				if sameWall(panel, d) and v + cfg.Body > panel.a0 and v - cfg.Body < panel.a1 then
					v = if side.dir > 0 then panel.a1 + cfg.Body else panel.a0 - cfg.Body
					moved = true
				end
			end
		end
		if (v - d.mid) * side.dir <= 0 then
			table.insert(out, v)
		end
	end
	return out
end

-- a row of a door's spots u off its wall's line (along its normal), on the jamb lines vs: none when the row stands in
-- the hall's middle walking line (hall.lane) or within cfg.Clear of the hall's far wall; each spot within cfg.Clear of
-- the hall's end walls or of a piece left out; nearest the door's middle first, the lower along the wall on a tie
local function spotRow(
	hall,
	d,
	u: number,
	vs: { number },
	toward: { number },
	cfg
): { { at: { number }, toward: { number } } }
	local r, at = hall.rect, hall.at
	local out = {}
	local v0, v1 = if d.axis == "y" then r[1] else r[2], if d.axis == "y" then r[3] else r[4]
	local u0, u1 = if d.axis == "y" then r[2] else r[1], if d.axis == "y" then r[4] else r[3]
	if (u > hall.lane[1] and u < hall.lane[2]) or u < u0 + cfg.Clear or u > u1 - cfg.Clear then
		return out
	end
	local kept = {}
	for _, v in vs do
		local ok = v >= v0 + cfg.Clear and v <= v1 - cfg.Clear
		for _, q in hall.pieces do
			-- the piece's corners as (u, v): at swaps or keeps a plan point's two coordinates, its own inverse
			local qu0, qv0 = table.unpack(at(d, q[1], q[2]))
			local qu1, qv1 = table.unpack(at(d, q[3], q[4]))
			local du = math.max(math.min(qu0, qu1) - u, 0, u - math.max(qu0, qu1))
			local dv = math.max(math.min(qv0, qv1) - v, 0, v - math.max(qv0, qv1))
			ok = ok and math.sqrt(du * du + dv * dv) >= cfg.Clear
		end
		if ok then
			table.insert(kept, v)
		end
	end
	table.sort(kept, function(a, b)
		local oa, ob = math.abs(a - d.mid), math.abs(b - d.mid)
		if oa ~= ob then
			return oa < ob
		end
		return a < b
	end)
	for _, v in kept do
		table.insert(out, { at = at(d, u, v), toward = toward })
	end
	return out
end

function HouseRules.lobbySpots(
	hall,
	cfg
): {
	{
		toward: { number },
		spots: { { at: { number }, toward: { number } } },
	}
}
	local out = {}
	for i, d in hall.doors do
		local toward = hall.at(d, d.face, d.mid)
		local u = d.face + d.inward * rowBack(hall, d, cfg)
		local vs = jambLines(hall, d, cfg)
		out[i] = {
			toward = toward,
			spots = spotRow(hall, d, u, vs, toward, cfg),
		}
	end
	return out
end

function HouseRules.waitSpots(
	byDoor,
	door: number?,
	n: number,
	from: { number }?,
	free: (number, number) -> boolean
): { { door: number, k: number } }
	local function room(i: number): number
		local c = 0
		for k in byDoor[i].spots do
			if free(i, k) then
				c += 1
			end
		end
		return c
	end
	local function near(i: number): number
		return if from then dist(byDoor[i].toward, from) else 0
	end
	local home = door
	if home == nil then
		local bestRoom, bestNear = -1, math.huge
		for i in byDoor do
			local c, d = math.min(room(i), n), near(i)
			if c > bestRoom or (c == bestRoom and d < bestNear) then
				home, bestRoom, bestNear = i, c, d
			end
		end
	end
	if home == nil then
		return {}
	end
	-- every spot: the home door's in order, then the others' by their distance from the home door's middle
	local order = {}
	for k in byDoor[home].spots do
		table.insert(order, { door = home, k = k })
	end
	local doorAt = byDoor[home].toward
	local others = {}
	for i in byDoor do
		if i ~= home then
			for k, sp in byDoor[i].spots do
				table.insert(others, { door = i, k = k, d = dist(sp.at, doorAt) })
			end
		end
	end
	table.sort(others, function(a, b)
		if a.d ~= b.d then
			return a.d < b.d
		end
		if a.door ~= b.door then
			return a.door < b.door
		end
		return a.k < b.k
	end)
	for _, o in others do
		table.insert(order, { door = o.door, k = o.k })
	end
	local out = {}
	for _, o in order do
		if #out < n and free(o.door, o.k) then
			table.insert(out, o)
		end
	end
	return out
end

function HouseRules.regroupSpot(plan, gap: number): ({ number }, { number })
	return { plan.INT_X + plan.INT_WALL + gap, (plan.CLUB_DOOR[1] + plan.CLUB_DOOR[2]) / 2 }, { 1, 0 }
end

function HouseRules.area(zone: string, y: number, cfg): string
	local split = cfg.Areas and cfg.Areas[zone]
	if not split then
		return zone
	end
	return if y >= split.y then split.north else split.south
end

function HouseRules.covered(roster: { any }, empty: { [any]: boolean }?): { [string]: boolean }
	local out = {}
	for _, entry in roster do
		if empty ~= nil and empty[entry] then
			continue
		end
		for _, area in entry.zones or {} do
			out[area] = true
		end
	end
	return out
end

function HouseRules.interleave(a: { any }, b: { any }): { any }
	local out = {}
	for i = 1, math.max(#a, #b) do
		if a[i] ~= nil then
			table.insert(out, a[i])
		end
		if b[i] ~= nil then
			table.insert(out, b[i])
		end
	end
	return out
end

function HouseRules.walla(seated: { [string]: number }, seats: { [string]: number }, cfg): { [string]: number }
	local out = {}
	for name, zones in cfg.Walla do
		local s, cap = 0, 0
		for _, zone in zones do
			s += seated[zone] or 0
			cap += seats[zone] or 0
		end
		out[name] = if cap > 0 then math.min(1, s / (cap * cfg.WallaFull)) else 0
	end
	return out
end

local function sortedKeys(set: { [any]: any }): { any }
	local out = {}
	for k in set do
		table.insert(out, k)
	end
	table.sort(out, function(a, b)
		return tostring(a) < tostring(b)
	end)
	return out
end

function HouseRules.visits(open: { [any]: boolean }, sitting: { [any]: boolean }): ({ any }, { any })
	local started, ended = {}, {}
	for _, k in sortedKeys(sitting) do
		if not open[k] then
			table.insert(started, k)
		end
	end
	for _, k in sortedKeys(open) do
		if not sitting[k] then
			table.insert(ended, k)
		end
	end
	table.clear(open)
	for k in sitting do
		open[k] = true
	end
	return started, ended
end

function HouseRules.floorAt(z: number, floors: { [string]: { z: number } }): string?
	local best, bestD = nil, math.huge
	for _, key in sortedKeys(floors) do
		local d = math.abs(z - floors[key].z)
		if d < bestD then
			best, bestD = key, d
		end
	end
	return best
end

function HouseRules.floorNear(z: number, floors: { [string]: { z: number } }, band: number): string?
	local key = HouseRules.floorAt(z, floors)
	if key and math.abs(z - floors[key].z) <= band then
		return key
	end
	return nil
end

function HouseRules.retryWait(tries: number, elapsed: number, cfg): number?
	local left = cfg.StuckTime - elapsed
	if left <= 0 then
		return nil
	end
	return math.min(cfg.BlockedTime * 2 ^ (tries - 1), left)
end

function HouseRules.walkBack(off: number, offFor: number?, sinceBack: number, cfg): boolean
	local due = off > cfg.WalkBackReach
		or (offFor ~= nil and off > cfg.SpotReach and offFor > cfg.SettleTime + cfg.DriftTimeout)
	return due and sinceBack >= cfg.BlockedTime
end

function HouseRules.lostOnReset(sinceSet: number, cfg): boolean
	return sinceSet < cfg.StuckTime
end

function HouseRules.addWorn(uses: { [number]: number }, worn: { [number]: number }): { [number]: number }
	local out = table.clone(uses)
	for i, n in worn do
		out[i] = (out[i] or 0) + n
	end
	return out
end

function HouseRules.takeLook(count: number, uses: { [number]: number }, rng, near: { [number]: number }?): number?
	local best, bestUse, bestNear = {}, math.huge, math.huge
	for i = 1, count do
		local u, d = uses[i] or 0, near and near[i] or 0
		if u < bestUse or (u == bestUse and d < bestNear) then
			best, bestUse, bestNear = { i }, u, d
		elseif u == bestUse and d == bestNear then
			table.insert(best, i)
		end
	end
	if #best == 0 then
		return nil
	end
	return if rng then best[rng:NextInteger(1, #best)] else best[1]
end

function HouseRules.roster(looks: { any }, n: number, kindOf: (any) -> any, rng): { any }
	-- the pool by kind, in its order
	local kinds, byKind = {}, {}
	for _, look in looks do
		local k = kindOf(look)
		if not byKind[k] then
			byKind[k] = {}
			table.insert(kinds, k)
		end
		table.insert(byKind[k], look)
	end
	-- each kind's share of n: the whole parts, then the largest remainders (the earlier kind on a tie)
	local share, rest, given = {}, {}, 0
	for i, k in kinds do
		local exact = n * #byKind[k] / #looks
		share[k] = math.floor(exact)
		given += share[k]
		table.insert(rest, { k = k, r = exact - share[k], i = i })
	end
	table.sort(rest, function(a, b)
		if a.r ~= b.r then
			return a.r > b.r
		end
		return a.i < b.i
	end)
	for i = 1, n - given do
		share[rest[i].k] += 1
	end
	local out = {}
	for _, k in kinds do
		local pool, uses = byKind[k], {}
		for _ = 1, share[k] do
			local i = HouseRules.takeLook(#pool, uses, rng) :: number
			uses[i] = (uses[i] or 0) + 1
			table.insert(out, pool[i])
		end
	end
	return out
end

-- how near two staff places are, for staffLooks: the same post, else the same floor, else apart
local STAFF_NEAR = table.freeze({ post = 2, floor = 1, apart = 0 })

function HouseRules.staffLooks(
	roster: { any },
	poolSize: (string) -> number,
	placeOf: (any) -> { post: string, floor: string }
): { number? }
	local out, wearers, uses = {}, {}, {}
	for idx, e in roster do
		local key, size = e.look, if e.look then poolSize(e.look) else 0
		if size <= 0 then
			continue
		end
		wearers[key] = wearers[key] or {}
		uses[key] = uses[key] or {}
		local here, near = placeOf(e), {}
		for i, places in wearers[key] do
			for _, p in places do
				local d = if p.post == here.post
					then STAFF_NEAR.post
					elseif p.floor == here.floor then STAFF_NEAR.floor
					else STAFF_NEAR.apart
				near[i] = math.max(near[i] or STAFF_NEAR.apart, d)
			end
		end
		local i = HouseRules.takeLook(size, uses[key], nil, near) :: number
		uses[key][i] = (uses[key][i] or 0) + 1
		wearers[key][i] = wearers[key][i] or {}
		table.insert(wearers[key][i], here)
		out[idx] = i
	end
	return out
end

function HouseRules.pickOther(weights: { [any]: number }, current: any, rng): any
	local others = table.clone(weights)
	if current ~= nil then -- the first pick has nothing to avoid
		others[current] = nil
	end
	return Machine.pick(others, rng) or Machine.pick(weights, rng)
end

function HouseRules.warm(party, now: number, cfg, rng)
	for _, event in { "Arrived", "Greeted", "Found", "Arrived", "OrderTaken", "Served" } do
		Machine.handle(party, event, now, cfg, rng)
	end
	assert(party.state == "Stay", "HouseRules.warm: the party did not reach its stay (" .. party.state .. ")")
	local whole = party.deadline - now
	party.deadline = now + rng:NextNumber(math.min(cfg.StartMin, whole), whole)
end

function HouseRules.unblock(inDoor: boolean, aboard: boolean): string?
	if not inDoor then
		return nil
	end
	return if aboard then "Cab" else "Lobby"
end

function HouseRules.clubRoom(
	members: { { guard: boolean?, star: any? } },
	free: { [string]: number }
): ({ string }?, number?)
	local left = { Vip = free.Vip or 0, Stand = free.Stand or 0, Pit = free.Pit or 0 }
	local out = {}
	local function place(pick: (any) -> boolean, set: string)
		for k, m in members do
			if out[k] == nil and left[set] > 0 and pick(m) then
				out[k] = set
				left[set] -= 1
			end
		end
	end
	local function star(m)
		return not m.guard and m.star ~= nil
	end
	local function dancer(m)
		return not m.guard
	end
	local function guard(m)
		return m.guard == true
	end
	local function anyone()
		return true
	end
	place(star, "Vip")
	place(dancer, "Vip")
	place(guard, "Stand")
	place(dancer, "Stand")
	place(guard, "Vip")
	place(anyone, "Pit")
	local short = 0
	for k in members do
		if out[k] == nil then
			short += 1
		end
	end
	if short > 0 then
		return nil, short
	end
	return out, nil
end

function HouseRules.lobbyPlaces(posts: { string? }, spots: { { at: any, face: any } }, photo: any): { any }
	local out, i = {}, 0
	for k, post in posts do
		if post == "Photo" then
			out[k] = photo
		else
			i += 1
			local spot = spots[i]
			if spot ~= nil then
				out[k] = spot.at
			end
		end
	end
	return out
end

function HouseRules.fansOf(spec): any?
	return spec.starParty
end

function HouseRules.ahead(post: { number }): { number }
	local yaw = math.rad(post[3])
	return { post[1] - math.sin(yaw), post[2] + math.cos(yaw) }
end

function HouseRules.lentOver(lentAt: number?, now: number, limit: number): boolean
	return lentAt ~= nil and now - lentAt > limit
end

function HouseRules.lentToReclaim(members: { any }, now: number, limit: number): { any }
	local due = {}
	for _, m in members do
		local lent = m.lent
		if lent ~= nil and HouseRules.lentOver(lent.at, now, limit) then
			table.insert(due, m)
		end
	end
	return due
end

function HouseRules.rejoin(mine: boolean, seated: boolean, clubStay: boolean): string
	if not mine then
		return "Party"
	end
	return if seated then "Seat" elseif clubStay then "Club" else "Stand"
end

function HouseRules.roomAt(point: { number }, rooms: { { key: any, rect: { number } } }): any?
	for _, room in rooms do
		local r = room.rect
		if point[1] >= r[1] and point[1] <= r[3] and point[2] >= r[2] and point[2] <= r[4] then
			return room.key
		end
	end
	return nil
end

return HouseRules
