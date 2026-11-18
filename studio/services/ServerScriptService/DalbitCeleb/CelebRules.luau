-- The celebrity visits' rules (phase 6b2, docs/detail-notes/6b-design.md decisions 48-51, 57, 69-74): who visits a
-- night and when, what the STAFF panel's VISIT row does, who comes in a party, where its bodyguards stand, how many
-- customers leave to make room, and when two stars meet. Pure functions over plain numbers and tables, so the offline
-- tests drive them; no Roblox API. A plan point is { x, y }; a rect { x0, y0, x1, y1 }. cfg is Kit.Celeb (passed in,
-- never required); rng has Random's NextNumber and NextInteger.
--
-- A who: { kind = "Star", act, stars, whole } for a named act (a solo star's id, or a group's key with the members
-- who came; whole when the whole group did), or { kind = "Vip", act = cfg.Vip.role, stars = {} } for an anonymous VIP.
-- An active party (the runtime's): { act, stars, ... }.
--
--   CelebRules.KINDS                     -- a who's kinds, the keys of cfg.Who: "Star" and "Vip"
--   CelebRules.rng(seed, night)          -- a deterministic generator for a night: the same seed and night give the
--                                        -- same draws (Park-Miller, 31 bits); CelebRules.SEED_MAX the largest seed
--   CelebRules.acts(cfg)                 -- the named acts, sorted: each star outside a group, and each group
--   CelebRules.members(group, cfg, rng)  -- who of a group comes (71): the whole line-up cfg.Groups[group].whole of the
--                                        -- time, else `few` of them at random, in line-up order
--   CelebRules.draw(cfg, rng, busy)      -- a who by cfg.Who: a named act not in busy (a set of acts), or a VIP (also
--                                        -- when every named act is busy)
--   CelebRules.night(seed, night, cfg)   -- the night's visits, { { at, who } } by at: cfg.PerNight of them, each at
--                                        -- a fraction of the night in cfg.Window, no named act twice (51)
--   CelebRules.canStart(active, cfg)     -- whether another party may come in: fewer than cfg.Overlap in (57),
--                                        -- counting only the visits not sent home (home) and not on their way out
--                                        -- (handle.leaving(), where the house has brought the visit in)
--   CelebRules.ACTION                    -- press's actions: Start, Home and Full
--   CelebRules.press(chip, active, cfg, rng) -- a STAFF VISIT chip pressed (70): { action = ACTION.Home, party } when
--                                        -- its act is in and not sent home (a second press sends it home),
--                                        -- { action = ACTION.Start, who } when it may come in (a visit of that act
--                                        -- already sent home, still on its way out, doesn't stop it; RANDOM's draw
--                                        -- skips only the acts in and not sent home), { action = ACTION.Full } at the
--                                        -- overlap cap
--   CelebRules.gaveUp(visit, t, cfg)     -- whether a visit waiting for a table (no handle, not sent home) that began
--                                        -- waiting at visit.since has waited cfg.WaitLimit seconds by time t
--   CelebRules.REASON                    -- the STAFF panel's answers (Kit.Celeb.ReasonText's keys): Started, SentHome,
--                                        -- Full, Unknown (a key no chip has) and Waiting (a visit waiting for a table)
--   CelebRules.party(who, cfg, rng)      -- the party (48, 49, 69, 71): { stars, vips, entourage (roles), lobby
--                                        -- (roles), size }; size (stars, VIPs and entourage) is what counts in the cap,
--                                        -- the lobby's fans and photographer never do
--   CelebRules.route(who, cfg, rng)      -- where it goes (51): { itinerary, zones } (zones: weighted Kit.Npc.Zones
--                                        -- keys for a star's table; nil for a VIP, who sits anywhere); a party with
--                                        -- a guest set's star (setStar) draws only the itineraries with the club in
--   CelebRules.formation(centre, heading, stars, guards, followers, cfg) -- the walking formation (48):
--                                        -- { stars = { point }, guards = { { slot, at } }, followers = { point } }:
--                                        -- the stars at centre (a group in rows behind it), the guards on the diamond's
--                                        -- cfg.Diamond.slots[guards] round them, the followers in rows behind the back
--   CelebRules.tableGuards(rect, n, cfg) -- where n bodyguards stand while the star eats (48): { { at, face } }, the
--                                        -- table's ends first, then its long sides, cfg.TableGap out, each facing out
--   CelebRules.toastKey(a, b)            -- the one key for a pair of acts, either order
--   CelebRules.meeting(passer, others, toasted, cfg) -- the meeting (57, 72): the first of others (seated parties:
--                                        -- { act, table = rect }) whose table the walking passer ({ act, at }) is within
--                                        -- cfg.MeetReach of, its pair not yet in toasted (a set of toastKeys); nil, or
--                                        -- that party and the pair's key
--   CelebRules.setStar(stars, cfg)       -- the star among stars who plays a guest set (56), or nil
--   CelebRules.railMembers(setStar, active, cfg) -- the stars in the house of the group setStar's guest set puts on
--                                        -- the VIP rail (72), in the order found
--   CelebRules.kitchenVisit(stars, cfg, rng) -- the star among stars who walks into the kitchen this visit (74), or nil
--   CelebRules.cast(who, party, looks, cfg, partyMax) -- the visit's people (48, 49, 71): { members, seated, lobby }.
--                                        -- members: { role, star (a star's id, or nil), look, guard } in order: the
--                                        -- stars (or the VIPs), the followers, then the guards; the first `seated`
--                                        -- sit (the stars or VIPs and the followers, at most partyMax: one table;
--                                        -- a whole group with sitRoles: its members and those roles, the followers
--                                        -- in cfg.Followers' order so they come first), the rest stand. lobby:
--                                        -- { role, look } for the fans and the photographer.
--                                        -- looks: CelebLookData (STARS by a star's look key, ENTOURAGE by role), a
--                                        -- role's looks worn in turn and again past the last; a group's fans also
--                                        -- carry its fanProp (71's lightsticks)
--   CelebRules.tableRect(points, inset)  -- a table's top from its seats' plan points: their box, inset each side
--                                        -- (to its middle line where the seats stand closer than that)
--   CelebRules.tableStands(rect, guards, extras, cfg) -- where the standing members stand at the table (48):
--                                        -- { guards = tableGuards', extras = { { at, face } } }: the followers with
--                                        -- no seat in a row a diamond's reach past the first guard's side, facing
--                                        -- the table
--   CelebRules.due(plan, fraction, fired) -- the indices of a night's plan (CelebRules.night's) whose `at` the night
--                                        -- has reached and that have not been fired (a set of indices), in order
--   CelebRules.sidestep(post, star, player, cfg) -- a guard's playful step into the way (52): with the player within
--                                        -- cfg.Sidestep.reach of the guard's post, the point up to cfg.Sidestep.step
--                                        -- from the post towards the player's line to the star, never nearer the
--                                        -- player than cfg.Sidestep.clear; nil when the player is out of reach or
--                                        -- no step keeps that clear
--   CelebRules.backOff(at, face, back)   -- a fan's step back (the security's HOLD BACK): the plan point back from at,
--                                        -- straight away from face (where the fans look); nil when at is face or back
--                                        -- is not positive
--   CelebRules.fires(had, opts)          -- whether giving a card fires CardGranted: the first time in the session
--                                        -- (had false) and not a restore (opts.restore; 6b2 interfaces 9)
local CelebRules = {}

-- the house's pure rules, shared: by instance in the place, by path in the offline tests
local npc = if script then script.Parent.Parent.DalbitNpcs else nil
local Machine = require(if npc then npc.Machine else "../../../npc/Machine")
local HouseRules = require(if npc then npc.HouseRules else "../../../npc/HouseRules")

-- a who's kinds: cfg.Who weighs them
local STAR, VIP = "Star", "Vip"
CelebRules.KINDS = table.freeze({ STAR, VIP })

-- press's actions
local ACTION = table.freeze({ Start = "Start", Home = "Home", Full = "Full" })
CelebRules.ACTION = ACTION

-- the STAFF panel's answers: a VISIT press's (the runtime's visit) and a visit waiting for a table
CelebRules.REASON = table.freeze({
	Started = "Started",
	SentHome = "SentHome",
	Full = "Full",
	Unknown = "Unknown",
	Waiting = "Waiting",
})

-- a visit as canStart counts it (the runtime's record): sent home, or brought in with the house's handle on its party
export type Handle = { leaving: (() -> boolean)? }
export type Counted = { act: string, home: boolean?, handle: Handle? }
export type Waiter = { handle: any?, home: boolean?, since: number }

-- Park-Miller's modulus and multiplier (the minimal standard generator), and a prime folding the night into the seed
local MODULUS, MULTIPLIER, NIGHT_STRIDE = 2147483647, 48271, 7919
CelebRules.SEED_MAX = MODULUS - 1 -- seeds 1 to SEED_MAX give rng distinct streams

function CelebRules.rng(seed: number, night: number)
	local state = (math.floor(seed) + math.floor(night) * NIGHT_STRIDE) % MODULUS
	if state <= 0 then
		state += MODULUS - 1
	end
	local r = {}
	local function nextUnit(): number
		state = (state * MULTIPLIER) % MODULUS
		return state / MODULUS
	end
	function r:NextNumber(lo: number?, hi: number?): number
		local a, b = lo or 0, hi or 1
		return a + (b - a) * nextUnit()
	end
	function r:NextInteger(lo: number, hi: number): number
		return math.min(hi, lo + math.floor((hi - lo + 1) * nextUnit()))
	end
	return r
end

function CelebRules.acts(cfg): { string }
	local out = {}
	for id, star in cfg.Stars do
		if not star.group then
			table.insert(out, id)
		end
	end
	for key in cfg.Groups do
		table.insert(out, key)
	end
	table.sort(out)
	return out
end

local function between(range: { number }, rng): number
	return rng:NextInteger(range[1], range[2])
end

function CelebRules.members(group: string, cfg, rng): { string }
	local g = cfg.Groups[group]
	assert(g, "CelebRules.members: no group " .. tostring(group))
	if rng:NextNumber() < g.whole then
		return table.clone(g.members)
	end
	local n = between(g.few, rng)
	-- n distinct members at random, kept in line-up order
	local pool, chosen = table.clone(g.members), {}
	for _ = 1, n do
		local i = rng:NextInteger(1, #pool)
		chosen[table.remove(pool, i)] = true
	end
	local out = {}
	for _, id in g.members do
		if chosen[id] then
			table.insert(out, id)
		end
	end
	return out
end

local function vip(cfg)
	return { kind = VIP, act = cfg.Vip.role, stars = {}, whole = false }
end

-- a named act's who: a group's members drawn, a solo star alone
local function named(act: string, cfg, rng)
	if cfg.Groups[act] then
		local stars = CelebRules.members(act, cfg, rng)
		return { kind = STAR, act = act, stars = stars, whole = #stars == #cfg.Groups[act].members }
	end
	assert(cfg.Stars[act], "CelebRules: no star or group " .. tostring(act))
	return { kind = STAR, act = act, stars = { act }, whole = false }
end

function CelebRules.draw(cfg, rng, busy: { [string]: boolean }?)
	if Machine.pick(cfg.Who, rng) == VIP then
		return vip(cfg)
	end
	local free = {}
	for _, act in CelebRules.acts(cfg) do
		if not (busy and busy[act]) then
			table.insert(free, act)
		end
	end
	if #free == 0 then
		return vip(cfg)
	end
	return named(free[rng:NextInteger(1, #free)], cfg, rng)
end

function CelebRules.night(seed: number, night: number, cfg): { { at: number, who: any } }
	local rng = CelebRules.rng(seed, night)
	local count = Machine.pick(cfg.PerNight, rng) or 0
	local out, busy = {}, {}
	for _ = 1, count do
		local at = rng:NextNumber(cfg.Window[1], cfg.Window[2])
		local who = CelebRules.draw(cfg, rng, busy)
		if who.kind == STAR then
			busy[who.act] = true
		end
		table.insert(out, { at = at, who = who })
	end
	table.sort(out, function(a, b)
		return a.at < b.at
	end)
	return out
end

-- whether a visit holds a slot under cfg.Overlap: not sent home and not on its way out
local function holdsSlot(p: Counted): boolean
	if p.home == true then
		return false
	end
	local h = p.handle
	return not (h ~= nil and h.leaving ~= nil and h.leaving())
end

function CelebRules.canStart(active: { any }, cfg): boolean
	local n = 0
	for _, p in active do
		if holdsSlot(p) then
			n += 1
		end
	end
	return n < cfg.Overlap
end

function CelebRules.gaveUp(visit: Waiter, t: number, cfg): boolean
	return visit.handle == nil and visit.home ~= true and t - visit.since >= cfg.WaitLimit
end

function CelebRules.press(chip, active: { any }, cfg, rng)
	local act = chip.star or chip.group
	if act then
		for _, p in active do
			if p.act == act and p.home ~= true then
				return { action = ACTION.Home, party = p }
			end
		end
	end
	if not CelebRules.canStart(active, cfg) then
		return { action = ACTION.Full }
	end
	if act then
		return { action = ACTION.Start, who = named(act, cfg, rng) }
	end
	local busy = {}
	for _, p in active do
		if p.home ~= true then
			busy[p.act] = true
		end
	end
	return { action = ACTION.Start, who = CelebRules.draw(cfg, rng, busy) }
end

-- each role's count drawn from its { min, max }, the roles in order
local function roles(order: { string }, counts: { [string]: { number } }, rng): { string }
	local out = {}
	for _, role in order do
		local range = counts[role]
		if range then
			for _ = 1, between(range, rng) do
				table.insert(out, role)
			end
		end
	end
	return out
end

local function sortedKeys(t: { [string]: any }): { string }
	local out = {}
	for k in t do
		table.insert(out, k)
	end
	table.sort(out)
	return out
end

function CelebRules.party(who, cfg, rng)
	local order = table.clone(cfg.Followers)
	table.insert(order, 1, cfg.Guard)
	if who.kind == VIP then
		local vips = between(cfg.Vip.size, rng)
		local entourage = roles(order, cfg.Vip.entourage, rng)
		return { stars = {}, vips = vips, entourage = entourage, lobby = {}, size = vips + #entourage }
	end
	local group = cfg.Groups[who.act]
	local counts = if group and who.whole then group.entourage else cfg.Entourage
	local entourage = roles(order, counts, rng)
	local lobby = roles(sortedKeys(cfg.Lobby), cfg.Lobby, rng)
	return {
		stars = table.clone(who.stars),
		vips = 0,
		entourage = entourage,
		lobby = lobby,
		size = #who.stars + #entourage,
	}
end

function CelebRules.route(who, cfg, rng)
	if who.kind == VIP then
		return { itinerary = string.split(Machine.pick(cfg.VipItineraries, rng), ">"), zones = nil }
	end
	-- a party with a guest set's star always goes on to the club (56: HEXA plays a set there on every visit): only
	-- the itineraries with the club's venue (cfg.GuestSet.venue), at their own weights
	local pool = cfg.StarItineraries
	if CelebRules.setStar(who.stars, cfg) then
		local club = {}
		for itinerary, w in pool do
			if table.find(string.split(itinerary, ">"), cfg.GuestSet.venue) then
				club[itinerary] = w
			end
		end
		assert(next(club), "CelebRules.route: no star itinerary reaches the club for a guest set")
		pool = club
	end
	return { itinerary = string.split(Machine.pick(pool, rng), ">"), zones = cfg.StarZones }
end

function CelebRules.formation(
	centre: { number },
	heading: { number },
	stars: number,
	guards: number,
	followers: number,
	cfg
)
	local d = cfg.Diamond
	local slots = d.slots[guards]
	assert(guards == 0 or slots, "CelebRules.formation: no diamond for " .. guards .. " guards")
	local len = math.sqrt(heading[1] ^ 2 + heading[2] ^ 2)
	-- no heading (a body looking straight up or down): north, so the points stay numbers
	local hx, hy = if len > 1e-9 then heading[1] / len else 0, if len > 1e-9 then heading[2] / len else 1
	local ax, ay = -hy, hx -- the heading's left
	local back = { -hx, -hy }
	-- the stars: the first row at centre, each next row a gap behind
	local starPts = HouseRules.spread(centre, back, stars, d.gap, d.row)
	local rows = math.max(1, math.ceil(stars / d.row))
	local depth = (rows - 1) * d.gap
	local halfWidth = (math.min(math.max(stars, 1), d.row) - 1) * d.gap / 2
	local mx, my = centre[1] - hx * depth / 2, centre[2] - hy * depth / 2
	local points = {
		Front = { centre[1] + hx * d.reach, centre[2] + hy * d.reach },
		Back = { centre[1] - hx * (depth + d.reach), centre[2] - hy * (depth + d.reach) },
		Left = { mx + ax * (halfWidth + d.reach), my + ay * (halfWidth + d.reach) },
		Right = { mx - ax * (halfWidth + d.reach), my - ay * (halfWidth + d.reach) },
	}
	local guardPts = {}
	for _, slot in slots or {} do
		table.insert(guardPts, { slot = slot, at = points[slot] })
	end
	-- the followers: rows behind the back point, a gap further back
	local behind = depth + d.reach + d.gap
	local followPts =
		HouseRules.spread({ centre[1] - hx * behind, centre[2] - hy * behind }, back, followers, d.gap, d.row)
	return { stars = starPts, guards = guardPts, followers = followPts }
end

-- a table's sides in the order its standers take them: the ends (the short sides) first
local function sidesOf(rect: { number }): { string }
	local wide = rect[3] - rect[1] >= rect[4] - rect[2]
	return if wide then { "W", "E", "S", "N" } else { "S", "N", "W", "E" }
end

function CelebRules.tableGuards(rect: { number }, n: number, cfg): { { at: { number }, face: { number } } }
	local sides = sidesOf(rect)
	assert(n <= #sides, "CelebRules.tableGuards: a table has " .. #sides .. " sides, not " .. n)
	local out = {}
	for i = 1, n do
		local post = HouseRules.post(rect, sides[i], cfg.TableGap)
		-- facing out: the point as far beyond the stand as the table's side is behind it
		local at, edge = post.at, post.toward
		table.insert(out, { at = at, face = { 2 * at[1] - edge[1], 2 * at[2] - edge[2] } })
	end
	return out
end

function CelebRules.toastKey(a: string, b: string): string
	return if a < b then a .. "|" .. b else b .. "|" .. a
end

-- flat distance from a point to a rect (0 inside it)
local function toRect(p: { number }, r: { number }): number
	local dx = math.max(r[1] - p[1], 0, p[1] - r[3])
	local dy = math.max(r[2] - p[2], 0, p[2] - r[4])
	return math.sqrt(dx * dx + dy * dy)
end

function CelebRules.meeting(passer, others: { any }, toasted: { [string]: boolean }, cfg): (any, string?)
	for _, other in others do
		if other.act ~= passer.act then
			local key = CelebRules.toastKey(passer.act, other.act)
			if not toasted[key] and toRect(passer.at, other.table) <= cfg.MeetReach then
				return other, key
			end
		end
	end
	return nil, nil
end

function CelebRules.setStar(stars: { string }, cfg): string?
	for _, id in stars do
		if cfg.Stars[id] and cfg.Stars[id].guestSet then
			return id
		end
	end
	return nil
end

function CelebRules.railMembers(setStar: string, active: { any }, cfg): { string }
	local set = cfg.Stars[setStar] and cfg.Stars[setStar].guestSet
	local group = set and set.rail and cfg.Groups[set.rail]
	local out = {}
	if not group then
		return out
	end
	for _, p in active do
		for _, id in p.stars do
			if table.find(group.members, id) then
				table.insert(out, id)
			end
		end
	end
	return out
end

function CelebRules.kitchenVisit(stars: { string }, cfg, rng): string?
	for _, id in stars do
		local chance = cfg.Stars[id] and cfg.Stars[id].kitchenChance
		if chance and rng:NextNumber() < chance then
			return id
		end
	end
	return nil
end

function CelebRules.cast(who, party, looks, cfg, partyMax: number)
	local turn = {} -- role -> looks of it given so far
	local function lookFor(role: string)
		local pool = looks.ENTOURAGE[role]
		assert(pool and #pool > 0, "CelebRules.cast: no looks for " .. role)
		turn[role] = (turn[role] or 0) + 1
		return pool[(turn[role] - 1) % #pool + 1]
	end
	local members = {}
	for _, id in party.stars do
		local look = looks.STARS[cfg.Stars[id].look]
		assert(look, "CelebRules.cast: no look for " .. id)
		table.insert(members, { role = "Star", star = id, look = look, guard = false })
	end
	for _ = 1, party.vips do
		table.insert(members, { role = cfg.Vip.role, look = lookFor(cfg.Vip.role), guard = false })
	end
	for _, role in party.entourage do
		if role ~= cfg.Guard then
			table.insert(members, { role = role, look = lookFor(role), guard = false })
		end
	end
	local seated = math.min(#members, partyMax)
	local group = cfg.Groups[who.act]
	if group and who.whole and group.sitRoles then
		seated = 0
		for _, m in members do
			if m.role == "Star" or group.sitRoles[m.role] then
				seated += 1
			end
		end
	end
	for _, role in party.entourage do
		if role == cfg.Guard then
			table.insert(members, { role = role, look = lookFor(role), guard = true })
		end
	end
	local prop = group and group.fanProp
	local lobby = {}
	for _, role in party.lobby do
		local look = lookFor(role)
		if prop and role == "Fan" then
			-- the group's fans carry its prop: the look again with the prop's garment added
			local garments = table.clone(look.garments or {})
			table.insert(garments, prop)
			look = table.clone(look)
			look.garments = garments
		end
		table.insert(lobby, { role = role, look = look })
	end
	return { members = members, seated = seated, lobby = lobby }
end

function CelebRules.tableRect(points: { { number } }, inset: number): { number }
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	for _, p in points do
		x0, y0 = math.min(x0, p[1]), math.min(y0, p[2])
		x1, y1 = math.max(x1, p[1]), math.max(y1, p[2])
	end
	local function shrink(lo: number, hi: number): (number, number)
		if hi - lo <= 2 * inset then
			local mid = (lo + hi) / 2
			return mid, mid
		end
		return lo + inset, hi - inset
	end
	x0, x1 = shrink(x0, x1)
	y0, y1 = shrink(y0, y1)
	return { x0, y0, x1, y1 }
end

function CelebRules.tableStands(rect: { number }, guards: number, extras: number, cfg)
	local out = { guards = CelebRules.tableGuards(rect, guards, cfg), extras = {} }
	if extras <= 0 then
		return out
	end
	local post = HouseRules.post(rect, sidesOf(rect)[1], cfg.TableGap + cfg.Diamond.reach)
	local at, edge = post.at, post.toward
	local d = cfg.Diamond
	local centre = { (rect[1] + rect[3]) / 2, (rect[2] + rect[4]) / 2 }
	for _, p in HouseRules.spread(at, { at[1] - edge[1], at[2] - edge[2] }, extras, d.gap, d.row) do
		table.insert(out.extras, { at = p, face = centre })
	end
	return out
end

function CelebRules.due(plan: { { at: number, who: any } }, fraction: number, fired: { [number]: boolean }): { number }
	local out = {}
	for i, v in plan do
		if not fired[i] and v.at <= fraction then
			table.insert(out, i)
		end
	end
	return out
end

local function dist(a: { number }, b: { number }): number
	return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
end

function CelebRules.sidestep(post: { number }, star: { number }, player: { number }, cfg): { number }?
	local S = cfg.Sidestep
	if dist(post, player) > S.reach then
		return nil
	end
	-- the nearest point to the post on the player's line to the star
	local dx, dy = star[1] - player[1], star[2] - player[2]
	local len2 = dx * dx + dy * dy
	local t = if len2 > 0 then math.clamp(((post[1] - player[1]) * dx + (post[2] - player[2]) * dy) / len2, 0, 1) else 0
	local target = { player[1] + dx * t, player[2] + dy * t }
	local d = dist(post, target)
	if d <= 0 then
		return nil
	end
	local ux, uy = (target[1] - post[1]) / d, (target[2] - post[2]) / d
	-- the longest step up to S.step that keeps S.clear from the player (halving till it does)
	local step = math.min(S.step, d)
	for _ = 1, 4 do
		local at = { post[1] + ux * step, post[2] + uy * step }
		if dist(at, player) >= S.clear then
			return at
		end
		step /= 2
	end
	return nil
end

function CelebRules.backOff(at: { number }, face: { number }, back: number): { number }?
	local d = dist(at, face)
	if d <= 0 or back <= 0 then
		return nil
	end
	return { at[1] + (at[1] - face[1]) / d * back, at[2] + (at[2] - face[2]) / d * back }
end

function CelebRules.fires(had: boolean, opts: { restore: boolean? }?): boolean
	return not had and not (opts and opts.restore)
end

return CelebRules
