-- An NPC's walking (phases 6a and 6e): paths, stepping round players and finding where to stand to take a seat,
-- shared by every NPC script on the server. It knows no place or Kit: values come from cfg, the npc record's own (or
-- passed in where there is no npc), so each caller sets its own.
--
--   NpcWalk.playerRoots()            -- every player character's HumanoidRootPart
--   NpcWalk.newPath(cfg)             -- a PathfindingService path for an NPC: no jumping or climbing
--   NpcWalk.sidestep(npc, toward)    -- a step aside from the nearest player just ahead, or nil (none, or the step
--                                    -- has no room: fits)
--   NpcWalk.walkTo(npc, goal, reach, through, points, keep, direct, opts) -- walk to goal (a floor point); true on
--                                    -- arrival within reach, else false and why (NpcWalk.Why: NoPath, Stuck, or
--                                    -- Halted: keep() came false); through: arrive still walking; points: a kept path's
--                                    -- waypoints to goal, followed instead of planning one; keep: asked every update,
--                                    -- the walk stops where it is once it answers false; direct: with no path, walk
--                                    -- straight to goal instead of giving up (unplanned); opts (optional table):
--                                    -- manners (default true; false for an exact scripted move: a booth slide's step,
--                                    -- lift boarding, a DJ's booth sidestep), party (a NpcWalk.party handle: walk
--                                    -- in its formation, below) and legacy (true: walk as before brief 24, for an A/B
--                                    -- Play run: no manners, no sight gate, no room gate on a player sidestep, a new
--                                    -- waypoint counted as progress, no wider plan or step back)
--   NpcWalk.party(members, opts)     -- a handle for one walk a party takes together: members (npc records, the first
--                                    -- leads) each call walkTo with opts.party = it, from their own threads, to their
--                                    -- own goals (one table's seats, one set of spots); opts: seed (a number: the
--                                    -- party's id, so its jitter repeats), formation (false: no formation, each walks
--                                    -- alone with manners: a celebrity's entourage keeps its own follow rule)
--   NpcWalk.fits(p, refY, cfg)       -- whether a steered target p has room (a box Manners.Room wide clear of the
--                                    -- fixed geometry; the path agent's 2 * AgentRadius without manners) on a floor
--                                    -- within StandStep of refY (the plain point's height)
--   NpcWalk.fitsWith(p, refY, cfg, floorAt, roomAt) -- fits' rule over its floor and room queries (pure)
--   NpcWalk.advance(points, index, at, cfg, sees) -- the waypoint to head for from at (pure): on past each one within
--                                    -- WaypointLookahead whose next one sees(p) answers in sight, else held on it until
--                                    -- within WaypointReach; and whether it was held
--   NpcWalk.progressLegacy(st, index, d, cfg) -- the progress rule before brief 24 (pure): a new waypoint, or
--                                    -- ProgressMin closer to this one
--   NpcWalk.pocket(points, from, goal, cfg, fits) -- whether a path has a waypoint without a body's room (pure), past
--                                    -- WaypointLookahead from from and goal
--   NpcWalk.stepBack(npc, p)         -- a plain walk onto a waypoint passed, StandTime at most
--   NpcWalk.progress(st, index, d, g, cfg) -- whether a walk update made progress (pure; st is the walk's record):
--                                    -- ProgressMin closer to its waypoint (d) since that waypoint's first update, or
--                                    -- ProgressMin closer to its goal (g) since the last progress; a new waypoint
--                                    -- alone is not progress
--   NpcWalk.unplanned(goal, direct)  -- the waypoints a walk follows when it finds no path: goal alone (walked
--                                    -- straight) when direct, else nil (it gives up, "NoPath")
--   NpcWalk.waypoints(cfg, from, to) -- a path's waypoints from from to to, for a caller to keep, or nil when none
--   NpcWalk.stats                    -- counts since the server started (below), for the Play run
--   NpcWalk.count(name, group)       -- one more of stats[name], and of stats[name .. "_" .. group] for a group
--   NpcWalk.publish(folder, period)  -- write stats onto folder's attributes every period seconds while it is parented
--   NpcWalk.walkBack(npc, goal, reach, face) -- walk back to a spot as a plain walk (a dancer pushed off its spot),
--                                    -- set onto it only when stuck; true when it walked there, else false and why
--   NpcWalk.setOnto(npc, goal, face) -- the reset: set onto goal (a floor point) facing face (a rotation), or as it is
--   NpcWalk.floorUnder(p, above, cfg) -- the floor under a point (cfg.FloorExclude ignored, a Seat not a floor), or nil
--   NpcWalk.roomNear(npc)            -- where to step out to when npc stands in a pocket narrower than the path agent
--                                    -- (a stool's side): the nearest floor point round it with the path agent's room,
--                                    -- in sight; nil when it has that room where it stands, or none is near (below)
--   NpcWalk.clear(p, cfg, room, pastPlayers) -- whether a body can stand at p (a floor point): no collidable part but
--                                    -- the caller's NPCs (and players' characters when pastPlayers) in a box room wide
--                                    -- (StandRoom when nil) from StandStep over the floor to AgentHeight
--   NpcWalk.sees(seat, p, cfg)       -- whether nothing tall (a wall, glass, a column) stands between seat and p, at a
--                                    -- standing body's middle (cfg.AgentHeight / 2) over each, against the fixed
--                                    -- geometry (cfg.FloorExclude, the players' characters and every body passed)
--   NpcWalk.floorBy(seat, off, cfg)  -- the floor point off (a flat offset) from seat where a body could stand to reach
--                                    -- it: below the seat's bottom, the way to the seat open; or nil. Found once per
--                                    -- seat, offset and cfg against the fixed geometry alone (below)
--   NpcWalk.approaches(seat, cfg, extra) -- where a body stands to take seat or after getting up from it: floorBy
--                                    -- points with room for a body (clear), at the offsets extra (flat, from the
--                                    -- seat: a curved bench's opening, SeatGroups.mouth) and past its front, either
--                                    -- side and its back, else the nearest on rings round it, those with room for the
--                                    -- path agent first (below); empty when there is none. Its floorBy points are
--                                    -- kept; the room is checked on every call
--   NpcWalk.choose(sides, rings, ring, fit) -- approaches' choice, pure: fit(c) is a candidate's point and its room (2
--                                    -- the path agent's, 1 a body's, 0 none); the sides' points with room, the path
--                                    -- agent's first, else the first ring's (ring(i), i = 1 to rings) with any, its
--                                    -- first with the path agent's room or else its first with a body's
--   NpcWalk.stepOff(npc, seat, point) -- off seat to point, the approach it walked up from (its first approach when
--                                    -- nil): walked for StandTime, else set onto it
--   NpcWalk.slide(npc, from, to, path) -- seated on from: slide along the bench to to (SeatGroups.bench) over
--                                    -- SlideTime, through the seats of path (the bench's, either way; nil: straight
--                                    -- to to), seated all the way, and sit in to; true when seated there, false at
--                                    -- once if it leaves from on the way (a player jumping off; npc may be any
--                                    -- { humanoid, cfg })
--
-- Walking uses PathfindingService (AgentRadius, AgentHeight and WaypointSpacing, no jumping). The walker heads for the
-- next waypoint once it is within WaypointLookahead of the current one and a ray from its root (respecting
-- CanCollide, past bodies) reaches the next one at the same height, so it walks through the path's waypoints without
-- stopping at any and never heads for one through a glass guard (counted as sightHolds; held, it moves on within
-- WaypointReach); only goal is reached within reach. A walker with no progress (NpcWalk.progress) for BlockedTime
-- re-plans. A walk with manners whose plan passes through a pocket narrower than a body (NpcWalk.pocket: the strip
-- behind the hall's vase plinths, which the navmesh's coarse voxels can pass) plans again with an agent Manners.Body
-- wider, kept when that finds a path (counted as widened). A re-plan that finds no path (the walker pushed or steered
-- off the navmesh) first steps back onto the last waypoint it passed, once a walk, and plans again (stepBacks). It
-- gives up only when it is truly stuck: no path (a direct walk walks straight instead), or no progress for StuckTime
-- (one clock across its re-plans). However long a walk takes, a walker making progress keeps walking;
-- nothing here moves an NPC without walking except setOnto, which callers use only after a walk gave up, and slide,
-- which moves a sitter along a bench. It steps AvoidStep aside from the nearest player within AvoidRadius ahead of it
-- (the dot product over AvoidCone) when that step fits (else counted as sidestepRefused). It updates every Tick seconds.
--
-- Manners (brief 24 item 5; cfg.Manners, Kit.Npc.Manners, its values; NpcManners, the rules): a walk with manners
-- (opts.manners not false, and a cfg carrying Manners) senses every SenseTick: two probes across its heading (Probe a
-- side, past bodies: a thin column from StandStep over its feet to AgentHeight swept sideways, so table tops and the
-- hall's vase plinths count as well as walls) for the free width, whether it stands in a crowd zone (Manners.Crowd, the boxes re-read every
-- ZoneRefresh), and the bodies near it (every model tagged cfg.Tag and every walker in a walkTo, bucketed by Cell once
-- per SenseTick for all walkers, so each walker reads its own and the eight round it). Seated bodies (Humanoid.Sit)
-- and those with cfg.BusyAttribute set stand still; cfg.CarryAttribute marks a carrier, read on the walker's own
-- model too. It then steers: its target is its waypoint moved across the path's line to NpcManners.lane plus
-- NpcManners.avoid's side (NpcManners.steer; faded to the line within FadeNear of goal, unless through), at avoid's
-- slow share of its WalkSpeed; a target off the line is taken only when it fits (Manners.Room, against the floor under
-- the waypoint) and the straight way to it is clear at Low over the floor, else the waypoint (counted as
-- sidestepRefused when a target turns to no room), checked at each sense and new waypoint. A steered walker with no
-- progress for PlainTime follows its plain path until its next waypoint (plain).
-- Per walker and update: at most Rays casts and box queries for the manners (two probes, the waypoint's floor, the
-- target's floor, room and way; a member in formation: two probes, its aim's floor, room and way, and the way to its
-- trail point), plus a sight ray for each waypoint it may move on past (one, a few at a tight corner).
--
-- Parties (brief 24 item 7; Manners.Formation, NpcFormation): the leader walks its own path with manners, keeping the
-- whole party in its keep-right lane (lane's span), at the party's pace (the slowest member's WalkSpeed when the handle
-- was made) times LeaderPace (LeaderWait while a member lags), leaving a trail of its feet every TrailStep, and lays
-- the slots out at each sense from the free width it measures (the open width when no wall is seen; less a Pass when a
-- walker comes the other way, so the party narrows rather than overlaps; counted as narrowed when it narrows). A
-- member waits its lag (and for the leader to start, StartWait at most), then walks to its slot: the trail's point its
-- slot's back behind the leader, moved across by its side within its own buffered band, heading a lookahead past it
-- when that point fits and the way to it is clear at Low, else to the trail's point itself when the way to that is
-- clear, hurrying when more than SlotSlack behind, slowing to AheadSlow when ahead. A member leaves the formation
-- (counted as released) and walks its own path to its goal with manners, by the same rules as any walk, once it is
-- within Release of its goal, the leader within Release of its own, the leader's walk has ended, it stands in a crowd
-- zone (no formation there), it is more than CatchUp off its slot, neither way is clear (a plinth between), or it has
-- not moved ProgressMin for BlockedTime (wedged; counted as stalls); its walk's stuck clock carries on from its last
-- move in the formation, so a member wedged there still gives up after StuckTime. A member whose leader never starts
-- walks alone. A released member walking its own way rejoins (released again, it re-plans) once the leader walks out of a
-- crowd zone with its slots laid out, both are further than Release from their goals, and it is within CatchUp of its
-- slot, at most once a BlockedTime: a party walking out of a lift lobby forms up on the open floor. So each member's
-- walkTo returns as any walk does, for its own goal.
--
-- A seat's floorBy points come from its furniture, floor and walls, which stay put, so each is found once (SeatMemo, per
-- seat, offset and cfg) and kept while the seat's CFrame and Size are unchanged; a moved seat's are found again, and a
-- new Building's seats are new instances, found afresh. Their raycasts see the fixed geometry alone: they pass
-- cfg.FloorExclude, every player's character and any other body (a model with a Humanoid: another script's NPCs) they
-- meet, so nothing that moves is kept. Bodies are checked live, by clear, each time.
--
-- An approach point with room for the path agent (a 2 * AgentRadius box clear, so it is on the navmesh) is preferred to
-- one with room for a body alone (StandRoom): a walk from a point in a pocket narrower than the agent (a stool's side
-- against a rail) finds no path. A walker that found none from such a pocket steps out of it to roomNear's point
-- (stepOff), counted as stepOuts, and plans again from there. Waits that are meant (a curb, a lift lobby, a dancer's drift) happen outside walkTo,
-- so they are never counted slow.
--
-- A walk that gives up Stuck or NoPath warns one line (WalkFail.line, at most once a cfg.WalkFail.Gap per walker, for a
-- cfg carrying WalkFail: Kit.Npc.WalkFail): the walker's plan point and the goal's, the waypoint it headed for (index,
-- count and plan point; none with no path), the bodies on its level within WalkFail.Near of that point (the goal with
-- no path) and whether it led a formation or walked its own way out of one.
--
-- stats: walkTicks (walk updates) and slowTicks (those of them, after a path's first, with the walker under MovingSpeed
-- short of its goal: stopped mid-walk, by a blocker or a stall), stuck and noPath (walks given up so), direct (plans
-- that found no path and walked straight to the goal instead, a walk's first or a re-plan); each of those five also
-- per group, as <name>_<group>, for a body whose spawner set npc.group ("street", "club", "house" or
-- "staff"); paths (ComputeAsync calls: a walk's first and each
-- re-plan, and waypoints'), pathHits (walks begun on a kept path instead), stepOuts (steps out of a pocket to
-- roomNear's point, a caller's), raycasts (floorUnder's, floorBy's and roomNear's),
-- floorHits (floorBy calls answered from what was kept), overlaps (clear's box queries) and approaches (calls). The
-- manners' and parties' (each also per group): sidesteps, yields and follows (a walker starting to step round a body,
-- to give way to a carrier, or to slow behind a slower walker), crowd (senses in a crowd zone), plain (steering dropped
-- for the plain path), narrowed (a party's layout narrowing), released (members leaving the formation), stalls
-- (members wedged in the formation), widened and stepBacks (above), sightHolds (a waypoint held for want of sight of the next) and sidestepRefused
-- (steered targets turning to no room, a member's aim losing its way, player sidesteps without room).
--
-- cfg: AgentRadius, AgentHeight, WaypointSpacing, WaypointLookahead, StuckTime, WaypointReach (a step off a seat's
-- arrival), ProgressMin, BlockedTime, Tick, AvoidRadius, AvoidCone, AvoidStep, MovingSpeed, ApproachGap (past a seat's
-- edge), FloorProbe (the floor raycast's depth under a point), FloorExclude (the instances the floor raycast and the
-- clearance check ignore: the caller's NPCs), StandRoom and StandStep (the clearance box), StandTime, StandRings and
-- StandDirs (the rings searched for a place to stand by a seat), SlideTime (seconds a slide along a bench takes),
-- SlidingAttribute (the body's mark while it slides), Tag (the NPCs' CollectionService tag, read by the manners),
-- Manners (optional: Kit.Npc.Manners), WalkFail (optional: Kit.Npc.WalkFail, the failure line's Near, Gap and World),
-- and NpcBody's.
-- Mirror of studio/npc/NpcWalk.luau in the project folder.
-- outside Roblox (the offline tests) there are no services: only the pure parts (count, choose, advance, progress,
-- fitsWith) run there
local PathfindingService = if game then game:GetService("PathfindingService") else nil
local Players = if game then game:GetService("Players") else nil
local RunService = if game then game:GetService("RunService") else nil
local CollectionService = if game then game:GetService("CollectionService") else nil

local NpcBody = require(if script then script.Parent:WaitForChild("NpcBody") else "./NpcBody")
local SeatMemo = require(if script then script.Parent:WaitForChild("SeatMemo") else "./SeatMemo")
local NpcManners = require(if script then script.Parent:WaitForChild("NpcManners") else "./NpcManners")
local NpcFormation = require(if script then script.Parent:WaitForChild("NpcFormation") else "./NpcFormation")
local WalkFail = require("./WalkFail")

local NpcWalk = {}

-- walkTo's reasons (false and why), and a formation member's ends (follow's) that walk reads
local WHY = table.freeze({ NoPath = "NoPath", Stuck = "Stuck", Halted = "Halted", Arrived = "Arrived" })
NpcWalk.Why = WHY

NpcWalk.stats = {
	walkTicks = 0,
	slowTicks = 0,
	stuck = 0,
	noPath = 0,
	direct = 0,
	paths = 0,
	pathHits = 0,
	raycasts = 0,
	floorHits = 0,
	overlaps = 0,
	approaches = 0,
	stepOuts = 0,
	sidesteps = 0,
	yields = 0,
	follows = 0,
	crowd = 0,
	plain = 0,
	narrowed = 0,
	released = 0,
	sightHolds = 0,
	sidestepRefused = 0,
	stalls = 0,
	widened = 0,
	stepBacks = 0,
}

-- every seat's floorBy points, as found
local nearby = SeatMemo.new()

function NpcWalk.count(name: string, group: string?)
	local stats = NpcWalk.stats
	stats[name] += 1
	if group then
		local key = name .. "_" .. group
		stats[key] = (stats[key] or 0) + 1
	end
end

local function flat(p)
	return Vector3.new(p.X, 0, p.Z)
end

function NpcWalk.playerRoots()
	local out = {}
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if root then
			table.insert(out, root)
		end
	end
	return out
end

-- a floor raycast's hit as a floor point: a Seat is not a floor
local function floorAt(hit)
	if hit and not hit.Instance:IsA("Seat") then
		return hit.Position
	end
	return nil
end

-- the floor under a point, or nil (cfg.FloorExclude ignored)
function NpcWalk.floorUnder(p, above, cfg)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = cfg.FloorExclude
	NpcWalk.stats.raycasts += 1
	local down = Vector3.new(0, -(above + cfg.FloorProbe), 0)
	return floorAt(workspace:Raycast(p + Vector3.new(0, above, 0), down, rayParams))
end

-- the body (a model with a Humanoid: a player's character or an NPC) a part belongs to, or nil
local function bodyOf(part)
	local m = part:FindFirstAncestorWhichIsA("Model")
	while m do
		if m:FindFirstChildOfClass("Humanoid") then
			return m
		end
		m = m:FindFirstAncestorWhichIsA("Model")
	end
	return nil
end

-- a raycast that sees the fixed geometry alone: past cfg.FloorExclude, every player's character and any other body it
-- meets (cast again without it), so what floorBy keeps does not depend on who was by the seat when it was found
local function castPast(cfg, respectCanCollide, cast)
	local skip = table.clone(cfg.FloorExclude)
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(skip, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = respectCanCollide
	while true do
		params.FilterDescendantsInstances = skip
		NpcWalk.stats.raycasts += 1
		local hit = cast(params)
		local body = hit and bodyOf(hit.Instance)
		if not body then
			return hit
		end
		table.insert(skip, body)
	end
end

local function castFixed(from, dir, cfg, respectCanCollide)
	return castPast(cfg, respectCanCollide, function(params)
		return workspace:Raycast(from, dir, params)
	end)
end

-- castFixed's rule for a box cast (Blockcast: a box of size at cf swept along dir), respecting CanCollide
local function castBlock(cf, size, dir, cfg)
	return castPast(cfg, true, function(params)
		return workspace:Blockcast(cf, size, dir, params)
	end)
end

function NpcWalk.clear(p, cfg, room: number?, pastPlayers: boolean?): boolean
	room = room or cfg.StandRoom
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = cfg.FloorExclude
	if pastPlayers then
		skip = table.clone(skip)
		for _, player in Players:GetPlayers() do
			if player.Character then
				table.insert(skip, player.Character)
			end
		end
	end
	params.FilterDescendantsInstances = skip
	params.RespectCanCollide = true
	local h = cfg.AgentHeight - cfg.StandStep
	local box = CFrame.new(p + Vector3.new(0, cfg.StandStep + h / 2, 0))
	NpcWalk.stats.overlaps += 1
	return #workspace:GetPartBoundsInBox(box, Vector3.new(room, h, room), params) == 0
end

-- whether nothing tall (a wall, glass, a column) stands between seat and p (a floor point), at the height of a standing
-- body's middle: a point behind a booth against the glass is outside the building
local function sees(seat, p, cfg)
	local up = Vector3.new(0, cfg.AgentHeight / 2, 0)
	local from = seat.Position + up
	return castFixed(from, p + up - from, cfg, true) == nil
end
NpcWalk.sees = sees

-- the floor point off (a flat offset) from seat where a body could stand to reach it: the floor there, below the seat's
-- bottom (a hit higher up is a table, counter or chair top, not a place to stand), with nothing tall between it and the
-- seat (a point behind a booth against the glass is outside the building); nil otherwise. Found once per seat, offset
-- and cfg, against the fixed geometry alone (SeatMemo, castFixed)
function NpcWalk.floorBy(seat, off, cfg)
	local p, kept = SeatMemo.get(nearby, seat, cfg, off.X .. "," .. off.Y .. "," .. off.Z, function()
		local above = seat.Size.Y
		local at = seat.Position + off
		local f = floorAt(castFixed(at + Vector3.new(0, above, 0), Vector3.new(0, -(above + cfg.FloorProbe), 0), cfg, false))
		if f and f.Y <= seat.Position.Y - seat.Size.Y / 2 and sees(seat, f, cfg) then
			return f
		end
		return nil
	end)
	if kept then
		NpcWalk.stats.floorHits += 1
	end
	return p
end

function NpcWalk.choose(sides, rings: number, ring, fit)
	local roomy, tight = {}, {}
	for _, c in sides do
		local p, room = fit(c)
		if room == 2 then
			table.insert(roomy, p)
		elseif room == 1 then
			table.insert(tight, p)
		end
	end
	if #roomy + #tight > 0 then
		table.move(tight, 1, #tight, #roomy + 1, roomy)
		return roomy
	end
	for i = 1, rings do
		local first = nil
		for _, c in ring(i) do
			local p, room = fit(c)
			if room == 2 then
				return { p }
			elseif room == 1 and not first then
				first = p
			end
		end
		if first then
			return { first }
		end
	end
	return {}
end

-- where a body stands to take a seat, or to step off it: the floorBy points where a body fits (NpcWalk.clear), at the
-- offsets extra (the caller's: a curved bench's opening) and ApproachGap past its front edge (its LookVector, the way
-- a sitter faces), either side and its back, in that order (a
-- front under a table, a side against the next chair or a back against the bench's own back has no room), those with
-- room for the path agent (a 2 * AgentRadius box) first; with none of those, the nearest ring round it with one
-- (StandRings of them, the first ApproachGap past its longest half-side, each next StandRoom further out, StandDirs
-- points each: a seat inside a bench or booth is reached from its open end), its first point with room for the path
-- agent, else its first with room for a body (NpcWalk.choose). Empty when there is none.
function NpcWalk.approaches(seat, cfg, extra)
	NpcWalk.stats.approaches += 1
	local cf, size = seat.CFrame, seat.Size
	local wide = 2 * cfg.AgentRadius
	local function fit(off)
		local p = NpcWalk.floorBy(seat, off, cfg)
		if not p or not NpcWalk.clear(p, cfg) then
			return nil, 0
		end
		return p, if NpcWalk.clear(p, cfg, wide) then 2 else 1
	end
	local sides = table.clone(extra or {})
	for _, q in { { cf.LookVector, size.Z }, { cf.RightVector, size.X }, { -cf.RightVector, size.X }, { -cf.LookVector, size.Z } } do
		local dir = flat(q[1])
		if dir.Magnitude > 0 then
			table.insert(sides, dir.Unit * (q[2] / 2 + cfg.ApproachGap))
		end
	end
	local reach = math.max(size.X, size.Z) / 2 + cfg.ApproachGap
	local function ring(i)
		local out = {}
		for k = 0, cfg.StandDirs - 1 do
			local angle = 2 * math.pi * k / cfg.StandDirs
			out[k + 1] = Vector3.new(math.cos(angle), 0, math.sin(angle)) * (reach + (i - 1) * cfg.StandRoom)
		end
		return out
	end
	return NpcWalk.choose(sides, cfg.StandRings, ring, fit)
end

-- where to step out to from a pocket narrower than the path agent, where a walk finds no path (a stool's side against
-- a rail or the next stool): nil when npc has room for the path agent (a 2 * AgentRadius box clear) where it stands, so
-- the pocket is not why; else the nearest floor point round it with that room, no higher than StandStep over its feet
-- and nothing tall between, on StandRings rings StandRoom apart from StandRoom out, StandDirs points each
-- (NpcWalk.choose: the first ring's first with that room), or nil when there is none
function NpcWalk.roomNear(npc)
	local cfg = npc.cfg
	local at = npc.root.Position
	local feet = at - Vector3.new(0, NpcBody.rootHeight(npc), 0)
	local wide = 2 * cfg.AgentRadius
	if NpcWalk.clear(feet, cfg, wide) then
		return nil
	end
	local up = Vector3.new(0, cfg.AgentHeight / 2, 0)
	local function ring(i)
		local out = {}
		for k = 0, cfg.StandDirs - 1 do
			local angle = 2 * math.pi * k / cfg.StandDirs
			out[k + 1] = Vector3.new(math.cos(angle), 0, math.sin(angle)) * (i * cfg.StandRoom)
		end
		return out
	end
	local function fit(off)
		local p = NpcWalk.floorUnder(feet + off, cfg.AgentHeight / 2, cfg)
		if p and p.Y <= feet.Y + cfg.StandStep and NpcWalk.clear(p, cfg, wide)
			and castFixed(at, p + up - at, cfg, true) == nil
		then
			return p, 2
		end
		return nil, 0
	end
	return NpcWalk.choose({}, cfg.StandRings, ring, fit)[1]
end

-- step off seat to point, the approach it walked up from (a path got it there, so the next one starts from it), or its
-- first approach when nil: walked for StandTime; a body that has not got there by then (on the furniture, or still
-- above the floor there) is set onto it, so the next walk starts on the floor. True when it walked there.
function NpcWalk.stepOff(npc, seat, point): boolean
	local cfg = npc.cfg
	point = point or NpcWalk.approaches(seat, cfg)[1]
	local level = point.Y + NpcBody.rootHeight(npc)
	if npc.humanoid.SeatPart then
		NpcBody.unseat(npc)
	end
	NpcBody.hold(npc, false)
	npc.humanoid:MoveTo(point)
	local t0 = os.clock()
	while os.clock() - t0 < cfg.StandTime do
		local at = npc.root.Position
		if (flat(at) - flat(point)).Magnitude <= cfg.WaypointReach and math.abs(at.Y - level) <= cfg.StandStep then
			NpcBody.animate(npc)
			return true
		end
		task.wait(cfg.Tick)
		NpcBody.animate(npc)
	end
	NpcWalk.setOnto(npc, point)
	return false
end

-- Slide a sitter on seat from along its bench to seat to (SeatGroups.bench) over SlideTime, through path's seats
-- (from to to, or to to from, both included; nil is straight from from to to): its seat weld's seat side eased along
-- the seats' frames in turn (each relative to from: a straight bench's a shift, a curved one's a turn too) at an even
-- pace by distance, so it stays seated the whole way and turns with a curved bench, then sat in to there. True when
-- seated in to; a sitter that leaves from on the way (its weld gone: a player jumping off) ends the slide there,
-- false, and is not sat in to. The body carries cfg.SlidingAttribute for the slide (the food's Setting claims no seat
-- for a diner on the way).
local function slideAlong(npc, from, to, path): boolean
	local weld = from:FindFirstChild("SeatWeld")
	if npc.humanoid.SeatPart ~= from or not weld then
		return false
	end
	local key = if weld.Part0 == from then "C0" else "C1"
	local base = weld[key]
	local way = path or { from, to }
	if way[1] ~= from then
		way = table.clone(way)
		for i = 1, #way // 2 do
			way[i], way[#way + 1 - i] = way[#way + 1 - i], way[i]
		end
	end
	-- each seat's frame relative to from, and the distance along the way to it
	local frames, at = {}, { 0 }
	for i, s in way do
		frames[i] = from.CFrame:ToObjectSpace(s.CFrame)
		if i > 1 then
			at[i] = at[i - 1] + (s.Position - way[i - 1].Position).Magnitude
		end
	end
	local total = at[#way]
	local t0 = os.clock()
	while true do
		if npc.humanoid.SeatPart ~= from or weld.Parent == nil then
			return false
		end
		local u = math.min((os.clock() - t0) / npc.cfg.SlideTime, 1)
		local d = total * (1 - math.cos(math.pi * u)) / 2
		local k = 1
		while k < #way - 1 and at[k + 1] < d do
			k += 1
		end
		local span = at[k + 1] - at[k]
		weld[key] = frames[k]:Lerp(frames[k + 1], if span > 0 then (d - at[k]) / span else 1) * base
		if u >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end
	-- off from and into to in one step, with no frame between for the body to drop
	NpcBody.unseat(npc)
	NpcBody.sitDown(npc, to)
	-- the seat hand-off settles a tick later, as every sit's does
	task.wait(npc.cfg.Tick)
	return npc.humanoid.SeatPart == to
end

function NpcWalk.slide(npc, from, to, path): boolean
	local body = npc.humanoid.Parent
	local mark = npc.cfg.SlidingAttribute
	body:SetAttribute(mark, true)
	local ok, seated = pcall(slideAlong, npc, from, to, path)
	body:SetAttribute(mark, nil)
	if not ok then
		error(seated, 0)
	end
	return seated
end

function NpcWalk.newPath(cfg, radius: number?)
	return PathfindingService:CreatePath({
		AgentRadius = radius or cfg.AgentRadius,
		AgentHeight = cfg.AgentHeight,
		WaypointSpacing = cfg.WaypointSpacing,
		AgentCanJump = false,
		AgentCanClimb = false,
	})
end

-- a path's waypoints from from to to (floor points), or nil when there is none: for a caller that walks the same way
-- again and keeps them (walkTo's points)
function NpcWalk.waypoints(cfg, from, to)
	local path = NpcWalk.newPath(cfg)
	NpcWalk.stats.paths += 1
	local ok = pcall(path.ComputeAsync, path, from, to)
	if not ok or path.Status ~= Enum.PathStatus.Success then
		return nil
	end
	return path:GetWaypoints()
end

-- a step aside from the nearest player within AvoidRadius ahead of the walker, or nil
function NpcWalk.sidestep(npc, toward, legacy: boolean?)
	local cfg = npc.cfg
	local pos = flat(npc.root.Position)
	local dir = flat(toward) - pos
	if dir.Magnitude < 1e-3 then
		return nil
	end
	dir = dir.Unit
	local best, bestD
	for _, r in NpcWalk.playerRoots() do
		local off = flat(r.Position) - pos
		local d = off.Magnitude
		if d < cfg.AvoidRadius and d > 1e-3 and off.Unit:Dot(dir) > cfg.AvoidCone and (not bestD or d < bestD) then
			best, bestD = off, d
		end
	end
	if not best then
		return nil
	end
	local side = Vector3.new(-dir.Z, 0, dir.X)
	if side:Dot(best) > 0 then
		side = -side
	end
	local target = npc.root.Position + side * cfg.AvoidStep + dir
	if not legacy and not NpcWalk.fits(target, npc.root.Position.Y - NpcBody.rootHeight(npc), cfg) then
		NpcWalk.count("sidestepRefused", npc.group)
		return nil
	end
	return target
end

-- whether a steered target p has room on a floor near refY (the plain point's floor height): the floor under it (cast
-- from AgentHeight / 2 over refY: not a Seat), within StandStep of refY (not a table top or the next level), with a
-- box clear of the fixed geometry there (players' characters passed: they move): Manners.Room wide with manners (a
-- body's width and a margin: a step aside lasts a moment, and a walk that finds no path from a pocket steps out of
-- it), else the path agent's 2 * AgentRadius (a player sidestep in a cfg without manners). A sidestep or a lane into a
-- gap narrower than that (between the hall's vase plinths, the strip behind them, behind a guard) is refused
function NpcWalk.fits(p, refY: number, cfg): boolean
	return NpcWalk.fitsWith(p, refY, cfg, function(x, y, z)
		return NpcWalk.floorUnder(Vector3.new(x, y, z), cfg.AgentHeight / 2, cfg)
	end, function(f, room)
		return NpcWalk.clear(f, cfg, room, true)
	end)
end

-- fits' rule over its two queries (pure, for the offline tests): floorAt(x, y, z), the floor point under (x, z) cast
-- from over height y, or nil; roomAt(f, room), whether a box room wide at floor point f is clear
function NpcWalk.fitsWith(p, refY: number, cfg, floorAt, roomAt): boolean
	local f = floorAt(p.X, refY, p.Z)
	local room = if cfg.Manners then cfg.Manners.Room else 2 * cfg.AgentRadius
	return f ~= nil and math.abs(f.Y - refY) <= cfg.StandStep and roomAt(f, room)
end

-- the flat distance between two points (anything with X and Z)
local function flatGap(a, b): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- the waypoint to head for from at (a point; points' Position need only X and Z, so the offline tests pass plain
-- tables): on past each waypoint within WaypointLookahead whose next one is in sight (sees), else held on it until
-- within WaypointReach of it; the index and whether it was held for sight
function NpcWalk.advance(points, index: number, at, cfg, sees): (number, boolean)
	while index < #points do
		local d = flatGap(at, points[index].Position)
		if d > cfg.WaypointLookahead then
			break
		end
		if d > cfg.WaypointReach and not sees(points[index + 1].Position) then
			return index, true
		end
		index += 1
	end
	return index, false
end

-- whether a walk update made progress (st: the plan's record, {} at its start): ProgressMin closer to its waypoint (d)
-- since that waypoint's first update or the last progress, or ProgressMin closer to its goal (g) since the plan's
-- first update or the last progress. A new waypoint only sets its baseline: a walker pressed on a guard whose index
-- moves on still reaches StuckTime
function NpcWalk.progress(st, index: number, d: number, g: number, cfg): boolean
	local gained = false
	if index ~= st.index then
		st.index, st.dist = index, d
	elseif d < st.dist - cfg.ProgressMin then
		st.dist, gained = d, true
	end
	if st.goal == nil then
		st.goal = g
	elseif g < st.goal - cfg.ProgressMin then
		st.goal, gained = g, true
	end
	return gained
end

-- the progress rule before brief 24 (a legacy walk's, for an A/B Play run): a new waypoint, or ProgressMin closer to
-- this one
function NpcWalk.progressLegacy(st, index: number, d: number, cfg): boolean
	if index ~= st.index then
		local first = st.index == nil
		st.index, st.dist = index, d
		return not first
	elseif d < st.dist - cfg.ProgressMin then
		st.dist = d
		return true
	end
	return false
end

-- whether a planned path passes through a pocket narrower than a body (pure; points' Position need only X, Y and Z):
-- a waypoint without room (fits(p) false), past WaypointLookahead from both the walk's start and its goal (a start
-- by a stool's side or a goal at a seat stands where only a body fits, by design)
function NpcWalk.pocket(points, from, goal, cfg, fits): boolean
	for i = 2, #points - 1 do
		local p = points[i].Position
		if flatGap(p, from) > cfg.WaypointLookahead and flatGap(p, goal) > cfg.WaypointLookahead and not fits(p) then
			return true
		end
	end
	return false
end

-- back onto a waypoint it passed (on the navmesh): a plain walk there for StandTime at most, then on as it stands
function NpcWalk.stepBack(npc, p)
	local cfg = npc.cfg
	npc.humanoid:MoveTo(p)
	local t0 = os.clock()
	while os.clock() - t0 < cfg.StandTime and flatGap(npc.root.Position, p) > cfg.WaypointReach do
		task.wait(cfg.Tick)
		NpcBody.animate(npc)
	end
end

-- ---------------------------------------------------------------- manners: the bodies and crowd zones near walkers

-- the models of the walkers in a walkTo now: seen by every walker's manners beside the tagged bodies
local walking = {}
-- the bodies near walkers, in cells Manners.Cell wide; read once per SenseTick for every walker
local near = { at = -math.huge, cells = {} }
-- the crowd zones' world boxes ({ name, min, max }); read once per ZoneRefresh
local zones = { at = -math.huge, list = {} }
-- where Lifts.start finds a lift lobby first (Kit.Lifts.Floors' paths are relative to it), else under Workspace
local BUILDING = { "Dalbit", "Building" }
-- the stats a new avoidance kind counts
local KIND_STAT = { sidestep = "sidesteps", yield = "yields", follow = "follows" }
-- no avoidance: before a walker's first sense
local NO_AVOID = { side = 0, slow = 1, kind = nil, oncoming = false }

local function cellKey(cx: number, cz: number): string
	return cx .. "," .. cz
end

-- every tagged body and walker by cell, as they stood at the last read (at most SenseTick old)
local function bodyCells(cfg, M)
	local now = os.clock()
	if now - near.at < M.SenseTick then
		return near.cells
	end
	near.at = now
	local cells, seen = {}, {}
	local function add(model)
		if seen[model] or not model:IsA("Model") then
			return
		end
		seen[model] = true
		local root = model:FindFirstChild("HumanoidRootPart")
		local h = model:FindFirstChildOfClass("Humanoid")
		if not (root and h) then
			return
		end
		local p, v = root.Position, root.AssemblyLinearVelocity
		local key = cellKey(math.floor(p.X / M.Cell), math.floor(p.Z / M.Cell))
		local list = cells[key]
		if not list then
			list = {}
			cells[key] = list
		end
		table.insert(list, {
			model = model, x = p.X, y = p.Y, z = p.Z, vx = v.X, vz = v.Z,
			still = h.Sit or model:GetAttribute(cfg.BusyAttribute) == true,
			carry = model:GetAttribute(cfg.CarryAttribute) == true,
		})
	end
	if cfg.Tag then
		for _, model in CollectionService:GetTagged(cfg.Tag) do
			add(model)
		end
	end
	for model in walking do
		add(model)
	end
	near.cells = cells
	return cells
end

-- the bodies within Look of p on its level (within AgentHeight), but self: its cell and the eight round it
local function nearBodies(cfg, M, self, p)
	local cells = bodyCells(cfg, M)
	local cx, cz = math.floor(p.X / M.Cell), math.floor(p.Z / M.Cell)
	local out = {}
	for i = -1, 1 do
		for j = -1, 1 do
			for _, b in cells[cellKey(cx + i, cz + j)] or {} do
				local dx, dz = b.x - p.X, b.z - p.Z
				if b.model ~= self and math.abs(b.y - p.Y) < cfg.AgentHeight and dx * dx + dz * dz < M.Look * M.Look then
					table.insert(out, b)
				end
			end
		end
	end
	return out
end

local function findPath(root, names)
	local node = root
	for _, name in names do
		node = node and node:FindFirstChild(name)
	end
	return node
end

-- a model's world box (min, max): the corners of its bounding box
local function boxOf(model)
	local cf, size = model:GetBoundingBox()
	local lo, hi = nil, nil
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local c = cf:PointToWorldSpace(Vector3.new(sx * size.X, sy * size.Y, sz * size.Z) / 2)
				lo = if lo then lo:Min(c) else c
				hi = if hi then hi:Max(c) else c
			end
		end
	end
	return lo, hi
end

-- the crowd zones (Manners.Crowd): a box function's box, or a lift lobby's model's; a zone not built yet is left out
-- until the next read
local function crowdZones(M)
	local now = os.clock()
	if now - zones.at < M.ZoneRefresh then
		return zones.list
	end
	zones.at = now
	local list = {}
	for _, z in M.Crowd do
		local ok, lo, hi = pcall(function()
			if z.box then
				return z.box()
			end
			local names = string.split(z.lobby, ".")
			local model = findPath(findPath(workspace, BUILDING), names) or findPath(workspace, names)
			if model and model:IsA("Model") then
				return boxOf(model)
			end
			return nil
		end)
		if ok and lo and hi then
			table.insert(list, { name = z.name, min = lo, max = hi })
		end
	end
	zones.list = list
	return list
end

-- the free distance from p along dir (flat, unit) to the first solid within Probe, past bodies; nil when none
-- the free distance from feet (a body's floor point) along dir (flat, unit) to the first solid within Probe, past
-- bodies: a column ProbeWidth across, from StandStep over the feet to AgentHeight, swept sideways, so the low furniture
-- a body's middle passes over (table tops, the hall's vase plinths, benches) counts as well as walls; nil when none
local function probe(feet, dir, cfg, M)
	local h = cfg.AgentHeight - cfg.StandStep
	local cf = CFrame.new(feet + Vector3.new(0, cfg.StandStep + h / 2, 0))
	local hit = castBlock(cf, Vector3.new(M.ProbeWidth, h, M.ProbeWidth), dir * M.Probe, cfg)
	return if hit then (flat(hit.Position) - flat(feet)).Magnitude else nil
end

-- whether a body's straight way from feet a to b (floor points) is clear at Low over them (a table top's middle: the
-- tables, plinths and benches a body's middle passes over, which a ray at its root's height clears), past bodies,
-- respecting CanCollide
local function clearLine(a, b, cfg, M)
	local up = Vector3.new(0, M.Low, 0)
	return castFixed(a + up, b - a, cfg, true) == nil
end

-- the walker's feet
local function feetOf(npc)
	return npc.root.Position - Vector3.new(0, NpcBody.rootHeight(npc), 0)
end

-- ---------------------------------------------------------------- parties

function NpcWalk.party(members, opts)
	opts = opts or {}
	local index, pace = {}, math.huge
	for i, npc in members do
		index[npc] = i
		pace = math.min(pace, npc.humanoid.WalkSpeed)
	end
	local M = members[1] and members[1].cfg.Manners
	local party = {
		members = members, index = index, seed = opts.seed or 0, pace = pace,
		on = opts.formation ~= false and #members > 1 and M ~= nil,
		walking = false, done = false, goal = nil, trail = {}, lagging = {}, lags = {}, reach = 0,
		slots = nil, prevSlots = nil, layoutAt = -math.huge, span = 0, bare = nil, heading = nil, crowd = false,
	}
	if party.on then
		local F = M.Formation
		-- the lags are drawn per member in order, the same at every width
		for i, s in NpcFormation.slots(#members, math.huge, party.seed, F) do
			party.lags[i] = s.lag
		end
		-- the trail kept: the furthest slot back, its jitter and a member's catch-up
		party.reach = (#members - 1) * math.max(F.Step, F.RowGap) + F.Jitter[2] + F.CatchUp
	end
	return party
end

-- the leader's trail: a point every TrailStep it walks, kept as far back as its members reach
local function mark(party, npc, M)
	local feet = feetOf(npc)
	local trail = party.trail
	local last = trail[#trail]
	if not last then
		table.insert(trail, { p = feet, s = 0 })
		return
	end
	local d = (flat(feet) - flat(last.p)).Magnitude
	if d >= M.TrailStep then
		local s = last.s + d
		table.insert(trail, { p = feet, s = s })
		while #trail > 2 and trail[2].s < s - party.reach do
			table.remove(trail, 1)
		end
	end
end

-- the point back studs behind the leader's feet along its trail, and the trail's heading there (flat, unit); at or
-- before the leader's feet when back is 0 or less
local function trailAt(party, back)
	local trail = party.trail
	local head = feetOf(party.members[1])
	local last = trail[#trail]
	local nextP, nextS = head, last.s + (flat(head) - flat(last.p)).Magnitude
	local want = nextS - math.max(back, 0)
	for i = #trail, 1, -1 do
		local q = trail[i]
		if q.s <= want then
			local span = nextS - q.s
			local u = if span > 1e-6 then (want - q.s) / span else 0
			local way = flat(nextP) - flat(q.p)
			return q.p:Lerp(nextP, u), if way.Magnitude > 1e-3 then way.Unit else party.heading
		end
		nextP, nextS = q.p, q.s
	end
	return trail[1].p, party.heading
end

-- the leader lays its party's slots out for the width it measured (sv's probes), less a Pass when a walker comes the
-- other way; the slots before a change are kept for the members' lags
local function lay(sv, npc, party, dir)
	local M = sv.M
	local F = M.Formation
	party.heading, party.crowd = dir, sv.crowd
	if sv.crowd then
		return
	end
	local width = (sv.left or M.Probe) + (sv.right or M.Probe)
	if sv.avoid.oncoming then
		width -= M.Pass
	end
	local n = #party.members
	local bare = NpcFormation.span((NpcFormation.layout(n, width, F)))
	if party.bare ~= bare then
		if party.bare and bare < party.bare then
			NpcWalk.count("narrowed", npc.group)
		end
		party.prevSlots, party.layoutAt = party.slots, os.clock()
		party.slots = NpcFormation.slots(n, width, party.seed, F)
		party.span, party.bare = NpcFormation.span(party.slots), bare
	end
end

-- a member's walk in its party's formation (the header's Parties): "Arrived" (within reach of its goal), "Halted"
-- (keep() came false) or "Released" (it walks its own way from here); and the last time it moved ProgressMin, since
-- when (its walk's last progress before the formation) when it never did: its walk's stuck clock carries on from there
local function follow(npc, party, goal, reach, keep, M, since)
	local cfg, F = npc.cfg, M.Formation
	local h = npc.humanoid
	local i = party.index[npc]
	local lag = party.lags[i] or 0
	local t0 = os.clock()
	while not (party.walking and party.slots and #party.trail > 0) do
		if keep and not keep() then
			return "Halted", since
		end
		if party.done or os.clock() - t0 > F.StartWait then
			return "Released", since
		end
		task.wait(cfg.Tick)
	end
	if lag > 0 then
		task.wait(lag)
	end
	local leader = party.members[1]
	local senseAt, left, right, way = -math.huge, nil, nil, nil
	-- the stall guard: where it last moved ProgressMin from, and when (this stint's start at first); and its last move
	local movedFrom, stallAt, movedAt = npc.root.Position, os.clock(), since
	while true do
		if keep and not keep() then
			return "Halted", movedAt
		end
		if not party.walking or party.crowd or not party.slots then
			return "Released", movedAt
		end
		local pos = npc.root.Position
		local now = os.clock()
		if (flat(pos) - flat(movedFrom)).Magnitude >= cfg.ProgressMin then
			movedFrom, stallAt, movedAt = pos, now, now
		elseif now - stallAt > cfg.BlockedTime then
			-- wedged short of its slot (a plinth's corner): its own path from here
			NpcWalk.count("stalls", npc.group)
			return "Released", movedAt
		end
		local g = (flat(pos) - flat(goal)).Magnitude
		if g <= reach then
			return "Arrived", movedAt
		end
		if g <= F.Release or (flat(leader.root.Position) - flat(party.goal)).Magnitude <= F.Release then
			return "Released", movedAt
		end
		local slots = if party.prevSlots and now - party.layoutAt < lag then party.prevSlots else party.slots
		local slot = slots[i]
		local tp, dir = trailAt(party, slot.back)
		local rx, rz = NpcManners.right(dir.X, dir.Z)
		local across = Vector3.new(rx, 0, rz)
		local s = (flat(pos) - flat(tp)):Dot(across)
		local sensed = now >= senseAt
		if sensed then
			senseAt = now + M.SenseTick
			if NpcManners.inZone(crowdZones(M), pos.X, pos.Y, pos.Z) then
				NpcWalk.count("crowd", npc.group)
				return "Released", movedAt
			end
			local feet = feetOf(npc)
			left, right = probe(feet, -across, cfg, M), probe(feet, across, cfg, M)
		end
		local lo, hi = NpcManners.band(s, left, right, M, true)
		local spot = tp + across * math.clamp(slot.side, lo, hi)
		if (flat(spot) - flat(pos)).Magnitude > F.CatchUp then
			return "Released", movedAt
		end
		-- head a lookahead past the slot along the way, so it walks on rather than stopping at it, when that point
		-- fits and the way to it is clear; else to its slot's own point on the trail (the leader walked it) when the way
		-- to that is clear; else (a plinth between) it walks its own path
		local lead = M.FadeNear
		local aim = spot + dir * lead
		if sensed then
			local feet = feetOf(npc)
			local was = way
			way = if NpcWalk.fits(aim, tp.Y, cfg) and clearLine(feet, aim, cfg, M) then "slot"
				elseif clearLine(feet, tp, cfg, M) then "trail"
				else nil
			if way ~= "slot" and was == "slot" then
				NpcWalk.count("sidestepRefused", npc.group)
			end
		end
		if way == "trail" then
			aim = tp
		elseif way == nil then
			return "Released", movedAt
		end
		local along = (flat(spot) - flat(pos)):Dot(dir)
		party.lagging[i] = if along > F.SlotSlack then true else nil
		h.WalkSpeed = party.pace * (if along > F.SlotSlack then 1 elseif along < -F.SlotSlack then F.AheadSlow else F.LeaderPace)
		h:MoveTo(aim)
		NpcBody.animate(npc)
		task.wait(cfg.Tick)
	end
end

-- whether a released member may rejoin its party's formation (pure arithmetic, no rays): the leader walking with
-- slots out of a crowd zone, both further than Release from their goals, and the member within CatchUp of its slot
local function mayRejoin(npc, party, goal)
	local F = npc.cfg.Manners.Formation
	if not (party.walking and party.slots and not party.crowd and #party.trail > 0) then
		return false
	end
	local pos = npc.root.Position
	if (flat(pos) - flat(goal)).Magnitude <= F.Release
		or (flat(party.members[1].root.Position) - flat(party.goal)).Magnitude <= F.Release
	then
		return false
	end
	local slot = party.slots[party.index[npc]]
	local tp, dir = trailAt(party, slot.back)
	local rx, rz = NpcManners.right(dir.X, dir.Z)
	local spot = tp + Vector3.new(rx, 0, rz) * slot.side
	return (flat(spot) - flat(pos)).Magnitude <= F.CatchUp
end

-- ---------------------------------------------------------------- the walk

-- a walk update's target and speed with manners (the header's Manners): from is the path's line's start (the last
-- waypoint, or where the plan began), wp the waypoint, base the walker's WalkSpeed; a walk through its goal (a piece of
-- a longer way) keeps its lane to the end
local function steer(sv, npc, from, wp, index, goal, reach, through, base)
	local cfg, M = npc.cfg, sv.M
	local pos = npc.root.Position
	local line = flat(wp) - flat(from)
	if line.Magnitude < 1e-3 then
		line = flat(wp) - flat(pos)
	end
	if line.Magnitude < 1e-3 then
		return wp, base
	end
	local dir = line.Unit
	local rx, rz = NpcManners.right(dir.X, dir.Z)
	local across = Vector3.new(rx, 0, rz)
	local s = (flat(pos) - flat(from)):Dot(across)
	local party = sv.party
	local now = os.clock()
	local budget = M.Rays
	local sensed = now >= sv.next
	if sensed then
		sv.next = now + M.SenseTick
		local feet = feetOf(npc)
		sv.left, sv.right = probe(feet, -across, cfg, M), probe(feet, across, cfg, M)
		budget -= 2
		sv.crowd = NpcManners.inZone(crowdZones(M), pos.X, pos.Y, pos.Z) ~= nil
		if sv.crowd then
			NpcWalk.count("crowd", npc.group)
		end
		local me = { x = pos.X, z = pos.Z, dx = dir.X, dz = dir.Z, speed = base,
			carry = npc.model:GetAttribute(cfg.CarryAttribute) == true }
		sv.avoid = NpcManners.avoid(me, nearBodies(cfg, M, npc.model, pos), M, sv.crowd)
		local kind = sv.avoid.kind
		if kind and kind ~= sv.kind then
			NpcWalk.count(KIND_STAT[kind], npc.group)
		end
		sv.kind = kind
		if sv.leads then
			lay(sv, npc, party, dir)
		end
	end
	if sv.leads then
		mark(party, npc, M)
	end
	local span = if sv.leads and not sv.crowd then party.span else 0
	local lane = NpcManners.lane(s, sv.left, sv.right, M, sv.crowd, span)
	local lo, hi = NpcManners.band(s, sv.left, sv.right, M, false)
	local t = NpcManners.steer(lane, sv.avoid.side, lo, hi)
	-- straight for the goal over the last FadeNear
	if not through then
		t *= math.clamp(((flat(pos) - flat(goal)).Magnitude - reach) / M.FadeNear, 0, 1)
	end
	if sv.plainIndex == index then
		t = 0
	end
	local target = wp
	if math.abs(t) > 1e-3 then
		if sensed or sv.checked ~= index then
			if sv.checked ~= index then
				-- the waypoint's own floor (a path's waypoint may stand off the floor's top): once per waypoint
				local f = NpcWalk.floorUnder(wp, cfg.AgentHeight / 2, cfg)
				sv.floorY = if f then f.Y else wp.Y
				budget -= 1
			end
			sv.checked = index
			local was = sv.fit
			local cand = wp + across * t
			sv.fit = budget >= 3 and NpcWalk.fits(cand, sv.floorY, cfg) and clearLine(feetOf(npc), cand, cfg, M)
			-- counted once as a target turns to no room (not at every check while it stays so)
			if not sv.fit and was ~= false then
				NpcWalk.count("sidestepRefused", npc.group)
			end
		end
		if sv.fit then
			target = wp + across * t
		end
	end
	local speed = base * sv.avoid.slow
	if sv.leads and not sv.crowd then
		local F = M.Formation
		speed = math.min(speed, party.pace * (if next(party.lagging) then F.LeaderWait else F.LeaderPace))
	end
	return target, speed
end

-- Walk to goal (a floor point) along a path; true on arrival within reach. Re-plans when blocked; false and "NoPath"
-- when no path is found, false and "Stuck" after StuckTime without progress. It never moves the walker without
-- walking. A seated walker is unseated (its seat's claim is the caller's to release). Arrival stops the walker, except
-- through: it walks on toward goal, so a caller walking on at once (the next piece of a longer way) never stops it.
-- points (a kept path to goal, NpcWalk.waypoints) is followed first instead of a planned path; having no live path, it
-- is re-planned only by the no-progress rule (BlockedTime), not by a path's Blocked event. keep (optional) is asked
-- before each plan and every update: once it answers false the walker stops where it stands, false and "Halted".
-- direct (the caller's: its way is clear, so a straight walk is safe): a plan that finds no path walks straight to
-- goal instead (NpcWalk.unplanned; counted as direct), re-issuing MoveTo every update, stepping round players, and
-- re-planning and giving up by the same progress rules, so a walk that finds a path again follows it and one that
-- is stuck still gives up after StuckTime. opts: manners and party (the header). The walk's pace is the body's own
-- speed (NpcBody.walkSpeed: one set during the walk holds after it), else its WalkSpeed, put back however it ends.
function NpcWalk.unplanned(goal, direct)
	if direct then
		return { { Position = goal } }
	end
	return nil
end

local function walk(npc, goal, reach, through, points, keep, direct, opts, base)
	local cfg = npc.cfg
	local h = npc.humanoid
	local legacy = opts ~= nil and opts.legacy == true
	local M = if legacy or (opts and opts.manners == false) then nil else cfg.Manners
	local party = opts and opts.party
	if not (M and party and party.on) then
		party = nil
	end
	if h.SeatPart then
		NpcBody.unseat(npc)
	end
	NpcBody.hold(npc, false)
	local leads = party ~= nil and party.members[1] == npc
	-- a member's party (it walks in the formation, or its own way after a release until it may rejoin)
	local member = if party and not leads then party else nil
	-- not before this may a released member rejoin (a release's BlockedTime later, so it does not thrash)
	local rejoinAt = -math.huge
	-- the member's turn in the formation: nil once released (counted), else its end, true on arrival or false and
	-- "Halted"
	local lastMove = os.clock()
	-- since: the walk's last progress before this stint
	local function inFormation(since)
		local ok, res, moved = pcall(follow, npc, member, goal, reach, keep, M, since)
		member.lagging[member.index[npc]] = nil
		h.WalkSpeed = base
		if not ok then
			error(res, 0)
		end
		if res == WHY.Halted then
			h:MoveTo(npc.root.Position)
			return false, WHY.Halted
		elseif res == WHY.Arrived then
			if not through then
				h:MoveTo(npc.root.Position)
			end
			NpcBody.animate(npc)
			return true
		end
		NpcWalk.count("released", npc.group)
		rejoinAt = os.clock() + cfg.BlockedTime
		lastMove = moved
		return nil
	end
	if member then
		local arrived, why = inFormation(os.clock())
		if arrived ~= nil then
			return arrived, why
		end
	end
	if leads then
		party.walking, party.done, party.goal, party.trail = true, false, goal, {}
	end
	-- how it walks, for a failure's line (WalkFail): a member is out of the formation whenever it walks its own path
	local formation = if leads
		then WalkFail.Formation.Leader
		elseif member then WalkFail.Formation.Released
		else WalkFail.Formation.Alone
	local sv = if M then { M = M, next = -math.huge, party = if leads then party else nil, leads = leads,
		avoid = NO_AVOID } else nil
	local up = Vector3.new(0, NpcBody.rootHeight(npc), 0)
	-- the next waypoint is in sight from the root at the same height over it, past bodies, respecting CanCollide (a
	-- legacy walk moves on by distance alone)
	local function sees(p)
		if legacy then
			return true
		end
		local from = npc.root.Position
		return castFixed(from, p + up - from, cfg, true) == nil
	end
	local path, widePath = nil, nil
	-- the stuck clock: the last progress, kept across re-plans
	local progressed = os.clock()
	-- the last waypoint passed (on the navmesh), and whether the walk has stepped back onto one after a re-plan found no
	-- path (NpcWalk.stepBack)
	local lastOn, steppedBack = nil, false
	while true do
		if keep and not keep() then
			h:MoveTo(npc.root.Position)
			return false, WHY.Halted
		end
		-- the path whose Blocked event counts: one planned here, not a kept or a straight walk
		local planned = nil
		local start = npc.root.Position
		if points then
			NpcWalk.stats.pathHits += 1
		else
			path = path or NpcWalk.newPath(cfg)
			NpcWalk.stats.paths += 1
			local ok = pcall(path.ComputeAsync, path, npc.root.Position, goal)
			if ok and path.Status == Enum.PathStatus.Success then
				points, planned = path:GetWaypoints(), path
				-- a path through a pocket narrower than a body (the strip behind the hall's vase plinths, which the
				-- navmesh's coarse voxels can pass) is planned again with a wider agent; kept when that finds one
				if M and NpcWalk.pocket(points, npc.root.Position, goal, cfg, function(p)
					return NpcWalk.fits(p, p.Y, cfg)
				end) then
					widePath = widePath or NpcWalk.newPath(cfg, cfg.AgentRadius + M.Body)
					NpcWalk.stats.paths += 1
					local wideOk = pcall(widePath.ComputeAsync, widePath, npc.root.Position, goal)
					if wideOk and widePath.Status == Enum.PathStatus.Success then
						points, planned = widePath:GetWaypoints(), widePath
						NpcWalk.count("widened", npc.group)
					end
				end
			else
				points = NpcWalk.unplanned(goal, direct)
				if not points then
					-- a re-plan from off the navmesh (pushed, or steered into a place the path agent has no room):
					-- back to the last waypoint it passed, once a walk, and plan again from there
					if lastOn and not steppedBack and not legacy then
						steppedBack = true
						NpcWalk.count("stepBacks", npc.group)
						NpcWalk.stepBack(npc, lastOn)
						continue
					end
					NpcWalk.count("noPath", npc.group)
					h:MoveTo(npc.root.Position)
					return false, WHY.NoPath, { formation = formation }
				end
				NpcWalk.count("direct", npc.group)
			end
		end
		local index, blocked = math.min(2, #points), false
		local conn = planned and planned.Blocked:Connect(function(at)
			if at >= index then
				blocked = true
			end
		end)
		-- the plan's progress record (NpcWalk.progress); its first update sets the baselines
		local st, lastTime = {}, os.clock()
		local arrived, first, heldAt = false, true, nil
		while not blocked do
			if keep and not keep() then
				if conn then
					conn:Disconnect()
				end
				h:MoveTo(npc.root.Position)
				return false, WHY.Halted
			end
			if (flat(npc.root.Position) - flat(goal)).Magnitude <= reach then
				arrived = true
				break
			end
			-- a released member (out of a crowd zone, past a door) back within reach of its slot rejoins; released
			-- again, it plans afresh from where it stands
			if member and os.clock() >= rejoinAt and not sv.crowd and mayRejoin(npc, member, goal) then
				if conn then
					conn:Disconnect()
					conn = nil
				end
				local done, why = inFormation(progressed)
				if done ~= nil then
					return done, why
				end
				-- the stuck clock carries on from its last move in the formation, so a member wedged there and
				-- rejoining again and again still gives up after StuckTime
				progressed = math.max(progressed, lastMove)
				break
			end
			NpcWalk.count("walkTicks", npc.group)
			if not first and flat(npc.root.AssemblyLinearVelocity).Magnitude < cfg.MovingSpeed then
				NpcWalk.count("slowTicks", npc.group)
			end
			first = false
			-- the next waypoint once within WaypointLookahead of this one and in sight (several at a tight corner);
			-- the last one only by the goal's reach above
			local held
			index, held = NpcWalk.advance(points, index, npc.root.Position, cfg, sees)
			if held and heldAt ~= index then
				heldAt = index
				NpcWalk.count("sightHolds", npc.group)
			end
			if index > 1 then
				lastOn = points[index - 1].Position
			end
			local wp = points[index].Position
			local target = wp
			if sv then
				local speed
				target, speed = steer(sv, npc, if index > 1 then points[index - 1].Position else start, wp, index, goal,
					reach, through, base)
				h.WalkSpeed = speed
			end
			h:MoveTo(NpcWalk.sidestep(npc, target, legacy) or target)
			NpcBody.animate(npc)
			-- progress (NpcWalk.progress, or a legacy walk's: a new waypoint counts); none for BlockedTime re-plans; a
			-- steered walker with none for PlainTime follows its plain path to its next waypoint
			local at = flat(npc.root.Position)
			local gained = if legacy
				then NpcWalk.progressLegacy(st, index, (at - flat(wp)).Magnitude, cfg)
				else NpcWalk.progress(st, index, (at - flat(wp)).Magnitude, (at - flat(goal)).Magnitude, cfg)
			if gained then
				lastTime, progressed = os.clock(), os.clock()
			elseif os.clock() - lastTime > cfg.BlockedTime then
				blocked = true
			elseif sv and sv.plainIndex ~= index and os.clock() - lastTime > M.PlainTime then
				sv.plainIndex = index
				NpcWalk.count("plain", npc.group)
			end
			if os.clock() - progressed > cfg.StuckTime then
				if conn then
					conn:Disconnect()
				end
				NpcWalk.count("stuck", npc.group)
				h:MoveTo(npc.root.Position)
				return false,
					WHY.Stuck,
					{ index = index, count = #points, waypoint = points[index].Position, formation = formation }
			end
			task.wait(cfg.Tick)
		end
		if conn then
			conn:Disconnect()
		end
		-- a re-plan plans afresh from where it stands
		points = nil
		if arrived then
			if not through then
				h:MoveTo(npc.root.Position)
			end
			NpcBody.animate(npc)
			return true
		end
	end
end

-- One line (WalkFail.line) for a walk that gave up (fail: walk's record of it), at most once a cfg.WalkFail.Gap per
-- walker: its points in plan through cfg.WalkFail.World (Kit.world), and the bodies on its level within
-- WalkFail.Near of the waypoint it headed for (of goal when it found no path): the tagged NPCs and walkers (bodyCells,
-- for a cfg with manners) and the players' characters, the walker itself left out. A cfg without WalkFail (a script
-- that does not set it) logs nothing here; its walk's result still goes to its caller
local failLimit = WalkFail.limiter()
local function reportFail(npc, goal: Vector3, why: string, fail)
	local cfg = npc.cfg
	local wf = cfg.WalkFail
	if wf == nil or not failLimit.allow(npc.model, os.clock(), wf.Gap) then
		return
	end
	local origin = wf.World(0, 0, 0)
	local east, north = wf.World(1, 0, 0) - origin, wf.World(0, 1, 0) - origin
	local function toPlan(v: Vector3): { number }
		local d = v - origin
		return { d:Dot(east), d:Dot(north) }
	end
	local around: Vector3 = if fail.waypoint ~= nil then fail.waypoint else goal
	local bodies = {}
	local function add(p: Vector3)
		if math.abs(p.Y - around.Y) < cfg.AgentHeight then
			table.insert(bodies, toPlan(p))
		end
	end
	if cfg.Manners then
		for _, list in bodyCells(cfg, cfg.Manners) do
			for _, b in list do
				if b.model ~= npc.model then
					add(Vector3.new(b.x, b.y, b.z))
				end
			end
		end
	end
	for _, root in NpcWalk.playerRoots() do
		add(root.Position)
	end
	warn(WalkFail.line({
		name = npc.model.Name,
		why = why,
		at = toPlan(npc.root.Position),
		goal = toPlan(goal),
		index = fail.index,
		count = fail.count,
		waypoint = if fail.waypoint ~= nil then toPlan(fail.waypoint) else nil,
		bodies = WalkFail.near(bodies, toPlan(around), wf.Near),
		reach = wf.Near,
		formation = fail.formation,
	}))
end

function NpcWalk.walkTo(npc, goal, reach, through, points, keep, direct, opts)
	local h = npc.humanoid
	local base = NpcBody.walkSpeed(npc, h.WalkSpeed) -- the body's own speed (setWalkSpeed's), else as it stands
	local model = npc.model
	walking[model] = true
	local ok, arrived, why, fail = pcall(walk, npc, goal, reach, through, points, keep, direct, opts, base)
	walking[model] = nil
	local party = if opts ~= nil then opts.party else nil
	if party ~= nil and party.members[1] == npc then
		party.walking, party.done = false, true
	end
	h.WalkSpeed = NpcBody.walkSpeed(npc, base) -- one set during the walk (a tipsy level's) holds after it
	if not ok then
		error(arrived, 0)
	end
	if fail ~= nil then
		reportFail(npc, goal, why, fail)
	end
	return arrived, why
end


function NpcWalk.publish(folder, period)
	task.spawn(function()
		while folder.Parent do
			for name, n in NpcWalk.stats do
				folder:SetAttribute(name, n)
			end
			task.wait(period)
		end
	end)
end

-- the reset: set onto goal (a floor point), facing face (a rotation) or as it stands; off any seat first
function NpcWalk.setOnto(npc, goal, face)
	NpcBody.unseat(npc)
	npc.model:PivotTo(CFrame.new(goal + Vector3.new(0, NpcBody.rootHeight(npc), 0)) * (face or npc.root.CFrame.Rotation))
end

-- Walk back to goal (a dancer's spot it was pushed or drifted off) on the navmesh as a plain walk: its facing
-- AlignOrientation off, AutoRotate on, at cfg.WalkSpeed, then all three as they were (the caller stops and restarts
-- its dance). Set onto goal facing face only when the walk gave up (truly stuck); true when it walked there, else
-- false and why. An error is raised again once its posture is restored.
function NpcWalk.walkBack(npc, goal, reach, face)
	local h = npc.humanoid
	local aligned, autoRotate, speed = npc.align.Enabled, h.AutoRotate, h.WalkSpeed
	npc.align.Enabled, h.AutoRotate, h.WalkSpeed = false, true, npc.cfg.WalkSpeed
	local ok, arrived, why = pcall(NpcWalk.walkTo, npc, goal, reach)
	npc.align.Enabled, h.AutoRotate, h.WalkSpeed = aligned, autoRotate, speed
	if not ok then
		error(arrived, 0)
	end
	if not arrived then
		NpcWalk.setOnto(npc, goal, face)
	end
	return arrived, why
end

return NpcWalk
