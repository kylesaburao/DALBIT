-- An NPC's walking (phases 6a and 6e): paths, stepping round players and finding where to stand to take a seat,
-- shared by every NPC script on the server. It knows no place or Kit: values come from cfg, the npc record's own (or
-- passed in where there is no npc), so each caller sets its own.
--
--   NpcWalk.playerRoots(cfg)         -- every player character's HumanoidRootPart (NpcCast.playerRoots: from the
--                                    -- players' snapshot for cfg; taken now when cfg is nil)
--   NpcWalk.newPath(cfg)             -- a PathfindingService path for an NPC: no jumping or climbing
--   NpcWalk.sidestep(npc, toward)    -- a step aside from the nearest player just ahead, or nil (none, or the step
--                                    -- has no room: fits)
--   NpcWalk.walkTo(npc, goal, reach, through, points, keep, direct, opts) -- walk to goal (a floor point); true on
--                                    -- arrival within reach, else false, why (NpcWalk.Why: NoPath, Stuck, or
--                                    -- Halted: keep() came false) and, for NoPath or Stuck, its WalkFail.Fail
--                                    -- record (for a quiet walk's caller); through: arrive still walking; points: a
--                                    -- kept path's
--                                    -- waypoints to goal, followed instead of planning one; keep: asked every update,
--                                    -- the walk stops where it is once it answers false; direct: with no path, walk
--                                    -- straight to goal instead of giving up (unplanned); opts (optional table):
--                                    -- manners (default true; false for an exact scripted move: a booth slide's step,
--                                    -- lift boarding, a DJ's booth sidestep), party (a NpcWalk.party handle: walk
--                                    -- in its formation, below), quiet (true: warn no failure line; the caller
--                                    -- tries again and warns one through reportFail once it gives up: LifeWalk.go)
--                                    -- and legacy (true: walk as before brief 24, for an A/B Play run: no manners,
--                                    -- no sight gate, no room gate on a player sidestep, a new waypoint counted as
--                                    -- progress, no wider or narrower plan, step out or step back)
--   NpcWalk.reportFail(npc, goal, arrived, why, fail, tries, stepOut) -- warn the failure line (WalkFail) for a walk
--                                    -- that finally gave up after tries walkTo calls (WalkFail.outcome: nothing when
--                                    -- the last arrived or halted); stepOut: whether the caller stepped it out of a
--                                    -- pocket
--   NpcWalk.party(members, opts)     -- a handle for one walk a party takes together: members (npc records, the first
--                                    -- leads) each call walkTo with opts.party = it, from their own threads, to their
--                                    -- own goals (one table's seats, one set of spots); opts: seed (a number: the
--                                    -- party's id, so its jitter repeats), formation (false: no formation, each walks
--                                    -- alone with manners: a celebrity's entourage keeps its own follow rule)
--   NpcWalk.fits(p, refY, cfg)       -- whether a steered target p has room (a box Manners.Room wide clear of the
--                                    -- fixed geometry; the path agent's 2 * AgentRadius without manners) on a floor
--                                    -- within StandStep of refY (the plain point's height)
--   NpcWalk.fitsWith(p, refY, cfg, floorOf, roomAt) -- fits' rule over its floor and room queries (pure)
--   NpcWalk.advance(points, index, at, cfg, sees) -- the waypoint to head for from at (pure): on past each one within
--                                    -- WaypointLookahead whose next one sees(p) answers in sight, else held on it until
--                                    -- within WaypointReach; and whether it was held
--   NpcWalk.progressLegacy(st, index, d, cfg) -- the progress rule before brief 24 (pure): a new waypoint, or
--                                    -- ProgressMin closer to this one
--   NpcWalk.pocket(points, from, goal, cfg, fits) -- whether a path has a waypoint without a body's room (pure), past
--                                    -- WaypointLookahead from from and goal
--   NpcWalk.retryRadius(cfg), NpcWalk.plan(radius, widen, narrow, compute, isPocket), NpcWalk.Plan,
--   NpcWalk.finalLeg(goal, cfg, turn, q) -- a walk's plan past the cfg's radius, and the final leg to a goal no plan
--                                    -- reaches (NpcPlan's, pure: its header)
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
--   NpcWalk.stageFor(npc, goal)      -- the open floor to walk to for a goal no path reaches, for a straight walk in from
--                                    -- there (NpcApproach.stageFor, each candidate planned from where npc stands), or nil
--   NpcWalk.clear(p, cfg, room, pastPlayers) -- whether a body can stand at p (a floor point): no collidable part but
--                                    -- the caller's NPCs (and players' characters when pastPlayers) in a box room wide
--                                    -- (StandRoom when nil) from StandStep over the floor to AgentHeight, square to
--                                    -- the frame p stands on (NpcCast.bodyBox)
--   NpcWalk.stepClear(from, points, cfg) -- whether a body walks straight from floor point from through points in turn
--                                    -- (NpcCast.stepClear: a lift car's step, Lifts' stepOut and stepIn)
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
--   NpcWalk.wayOut(x, z, radius)     -- where the path agent's box stands for an approach at flat offset x, z from its
--                                    -- seat (NpcApproach.wayOut, pure)
--   NpcWalk.stepOut(npc)             -- out of a pocket narrower than the path agent to roomNear's point (stepOff),
--                                    -- counted as stepOuts; true when it stepped, false when it had room or none is
--                                    -- near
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
-- wider, kept when that finds a path (counted as widened). A plan that finds no path at the cfg's radius plans again
-- at the narrow agent's (retryRadius: UMBRA's, a 3-wide aisle's), kept when that finds one (counted as narrowPlans);
-- a cfg already that narrow does not. A walk (not direct) that still finds none takes the final leg (NpcPlan.finalLeg:
-- a path to the nearest stand point within legReach of goal whose straight leg in is clear, NpcCast.legClear, then goal
-- as its last waypoint; counted as finalLegs). A re-plan that finds no path (the walker pushed or steered
-- off the navmesh) first steps back onto the last waypoint it passed, once a walk, and plans again (stepBacks). It
-- gives up only when it is truly stuck: no path (a direct walk walks straight instead), or no progress for StuckTime
-- (one clock across its re-plans). However long a walk takes, a walker making progress keeps walking;
-- nothing here moves an NPC without walking except setOnto, which callers use only after a walk gave up and a step out
-- of a pocket uses when its short walk does not get there (stepOff), and slide, which moves a sitter along a bench. It
-- steps AvoidStep aside from the nearest player within AvoidRadius ahead of it
-- (the dot product over AvoidCone) when that step fits (else counted as sidestepRefused). It updates every Tick seconds;
-- its MoveTo target and WalkSpeed are written only on a change past cfg.Drive's tolerances, and an unchanged target
-- again every Drive.Refresh (NpcDrive), so a walker sends no near-equal write every update.
--
-- Manners (brief 24 item 5; cfg.Manners, Kit.Npc.Manners, its values; NpcManners, the rules): a walk with manners
-- (opts.manners not false, and a cfg carrying Manners) senses every SenseTick (NpcSense: two probes across its heading
-- for the free width, whether it stands in a crowd zone, and the bodies near it); cfg.CarryAttribute marks a carrier,
-- read on the walker's own model too. It then steers: its target is its waypoint moved across the path's line to NpcManners.lane plus
-- NpcManners.avoid's side (NpcManners.steer; faded to the line within FadeNear of goal, unless through), at avoid's
-- slow share of its WalkSpeed; a target off the line is taken only when it fits (Manners.Room, against the floor under
-- the waypoint) and the straight way to it is clear at Low over the floor, else the waypoint (counted as
-- sidestepRefused when a target turns to no room), checked at each sense and new waypoint. A steered walker with no
-- progress for PlainTime follows its plain path until its next waypoint (plain).
-- Per walker and update: at most Rays casts and box queries for the manners (two probes, the waypoint's floor, the
-- target's floor, room and way; a member in formation: two probes, its aim's floor, room and way, and the way to its
-- trail point), plus a sight ray for each waypoint it may move on past (one, a few at a tight corner).
--
-- Parties (brief 24 item 7; NpcParty, its rules): the leader walks its own path with manners, keeping the whole party
-- in its keep-right lane (lane's span) at the party's pace, leaving a trail and laying the slots out at each sense; a
-- member walks in its slot (NpcParty.follow) until it is released (counted as released), then walks its own path to its
-- goal with manners, by the same rules as any walk; its walk's stuck clock carries on from its last move in the
-- formation, so a member wedged there still gives up after StuckTime. A released member walking its own way rejoins
-- (NpcParty.mayRejoin; released again, it re-plans) at most once a BlockedTime: a party walking out of a lift lobby forms
-- up on the open floor. So each member's walkTo returns as any walk does, for its own goal.
--
-- Seats (NpcApproach): floorBy's points are found once per seat, offset and cfg against the fixed geometry alone, and an
-- approach with room for the path agent is preferred to one with a body's room alone. A walk that plans its first
-- path (no kept points, no waypoint passed yet) from a pocket narrower than the agent (roomNear finds a point: a
-- stool's side, a chair's end against a rail) first steps out of it to that point (stepOut, stepOff: walked for
-- StandTime, else set onto it, a step within StandRings of where it stood), counted as stepOuts, once a walk, so its
-- first plan starts with the agent's room. Waits that are meant (a curb, a lift lobby, a dancer's drift) happen
-- outside walkTo, so they are never counted slow.
--
-- A walk that finally gives up Stuck or NoPath warns one line (WalkFail.report through reportFail, at most once a
-- cfg.WalkFail.Gap per walker, for a cfg carrying WalkFail: Kit.Npc.WalkFail): the walker's plan point and the goal's,
-- the waypoint it headed for (index, count and plan point; none with no path), the bodies on its level within
-- WalkFail.Near of that point (the goal with no path; NpcSense.bodies), whether it led a formation or walked its own
-- way out of one, its floor, its retries and whether it stepped out of a pocket. walkTo warns it as it returns, unless
-- opts.quiet: a caller that tries again (LifeWalk.go) warns it through reportFail after its last try, so a walk its
-- retry recovers warns nothing.
--
-- stats (WalkStats owns the table): walkTicks (walk updates) and slowTicks (those of them, after a path's first, with the walker under MovingSpeed
-- short of its goal: stopped mid-walk, by a blocker or a stall), stuck and noPath (walks given up so), direct (plans
-- that found no path and walked straight to the goal instead, a walk's first or a re-plan); each of those five also
-- per group, as <name>_<group>, for a body whose spawner set npc.group ("street", "club", "house" or
-- "staff"); paths (ComputeAsync calls: a walk's first and each
-- re-plan, and waypoints'), pathHits (walks begun on a kept path instead), stepOuts (steps out of a pocket to
-- roomNear's point, stepOut's), raycasts (floorUnder's, floorBy's and roomNear's),
-- floorHits (floorBy calls answered from what was kept), overlaps (clear's box queries) and approaches (calls). The
-- manners' and parties' (each also per group): sidesteps, yields and follows (a walker starting to step round a body,
-- to give way to a carrier, or to slow behind a slower walker), crowd (senses in a crowd zone), plain (steering dropped
-- for the plain path), narrowed (a party's layout narrowing), released (members leaving the formation), stalls
-- (members wedged in the formation), widened, narrowPlans, finalLegs and stepBacks (above), sightHolds (a waypoint held for want of sight of the next) and sidestepRefused
-- (steered targets turning to no room, a member's aim losing its way, player sidesteps without room).
--
-- cfg: AgentRadius, AgentHeight, WaypointSpacing, WaypointLookahead, StuckTime, WaypointReach (a step off a seat's
-- arrival), ProgressMin, BlockedTime, Tick, AvoidRadius, AvoidCone, AvoidStep, MovingSpeed, ApproachGap (past a seat's
-- edge), FloorProbe (the floor raycast's depth under a point), FloorExclude (the instances the floor raycast and the
-- clearance check ignore: the caller's NPCs), BodyFolders (optional: every NPC body's Workspace folder, which the
-- raycasts past bodies exclude up front, CastFilter), StandRoom and StandStep (the clearance box), StandTime, StandRings and
-- StandDirs (the rings searched for a place to stand by a seat), SlideTime (seconds a slide along a bench takes),
-- SlidingAttribute (the body's mark while it slides), Tag (the NPCs' CollectionService tag, read by the manners),
-- Manners (optional: Kit.Npc.Manners), WalkFail (optional: Kit.Npc.WalkFail, the failure line's Near, Gap and Frame),
-- StandFrames (optional: Kit.Npc.StandFrames, the frames the clearance boxes and rings stand square to on each lift
-- floor frame's floors, NpcCast.turnAt; unturned when nil) and NpcBody's.
-- Mirror of studio/npc/NpcWalk.luau in the project folder.
-- Outside Roblox (the offline tests) there are no services: only the pure parts (count, choose, advance, progress,
-- fitsWith, pocket, unplanned) run there. Built from WalkStats (the counts), NpcCast (the place queries), NpcSense (what
-- a walker with manners senses), NpcApproach (where a body stands by a seat), NpcParty (a party's walk together),
-- NpcDrive (the MoveTo and WalkSpeed writes), NpcPlan (a plan past the cfg's radius) and WalkFail (the failure line); the names below that they own are theirs,
-- under NpcWalk's names.
local PathfindingService = if game then game:GetService("PathfindingService") else nil
local RunService = if game then game:GetService("RunService") else nil

local NpcApproach = require("./NpcApproach")
local NpcBody = require("./NpcBody")
local NpcCast = require("./NpcCast")
local NpcDrive = require("./NpcDrive")
local NpcManners = require("./NpcManners")
local NpcParty = require("./NpcParty")
local NpcPlan = require("./NpcPlan")
local NpcSense = require("./NpcSense")
local WalkFail = require("./WalkFail")
local WalkStats = require("./WalkStats")

local NpcWalk = {}

-- the instance names walking reads: the weld a Seat makes to its sitter
local NAMES = table.freeze({ SeatWeld = "SeatWeld" })

-- the count a step out of a pocket adds to (WalkStats.stats)
local STEP_OUTS = "stepOuts"
-- the count a walk on a final leg adds to (WalkStats.stats)
local FINAL_LEGS = "finalLegs"

-- walkTo's reasons (false and why); Halted and Arrived are also a formation member's ends (NpcParty.End)
local WHY = table.freeze({
	NoPath = "NoPath",
	Stuck = "Stuck",
	Halted = NpcParty.End.Halted,
	Arrived = NpcParty.End.Arrived,
})
NpcWalk.Why = WHY

-- the counts (WalkStats owns the table; the header lists them)
NpcWalk.stats = WalkStats.stats
NpcWalk.count = WalkStats.count

-- the place queries (NpcCast), a seat's approaches (NpcApproach) and a party's handle (NpcParty), under NpcWalk's names
NpcWalk.playerRoots = NpcCast.playerRoots
NpcWalk.floorUnder = NpcCast.floorUnder
NpcWalk.clear = NpcCast.clear
NpcWalk.stepClear = NpcCast.stepClear
NpcWalk.sees = NpcCast.sees
NpcWalk.fits = NpcCast.fits
NpcWalk.fitsWith = NpcCast.fitsWith
NpcWalk.floorBy = NpcApproach.floorBy
NpcWalk.retryRadius = NpcPlan.retryRadius
NpcWalk.plan = NpcPlan.plan
NpcWalk.Plan = NpcPlan.Plan
NpcWalk.finalLeg = NpcPlan.finalLeg
NpcWalk.choose = NpcApproach.choose
NpcWalk.approaches = NpcApproach.approaches
NpcWalk.wayOut = NpcApproach.wayOut
NpcWalk.roomNear = NpcApproach.roomNear
NpcWalk.party = NpcParty.party

local function flat(p)
	return Vector3.new(p.X, 0, p.Z)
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
	local weld = from:FindFirstChild(NAMES.SeatWeld)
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

function NpcWalk.stageFor(npc, goal)
	local cfg = npc.cfg
	return NpcApproach.stageFor(goal, cfg, function(p: Vector3): boolean
		return NpcWalk.waypoints(cfg, npc.root.Position, p) ~= nil
	end)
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
	for _, r in NpcWalk.playerRoots(cfg) do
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

-- ---------------------------------------------------------------- manners

-- the stats a new avoidance kind counts
local KIND_STAT = { sidestep = "sidesteps", yield = "yields", follow = "follows" }
-- no avoidance: before a walker's first sense
local NO_AVOID = { side = 0, slow = 1, kind = nil, oncoming = false }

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
		local feet = NpcSense.feetOf(npc)
		sv.left, sv.right = NpcSense.probe(feet, -across, cfg, M), NpcSense.probe(feet, across, cfg, M)
		budget -= 2
		sv.crowd = NpcSense.crowdAt(M, pos) ~= nil
		if sv.crowd then
			NpcWalk.count("crowd", npc.group)
		end
		local me = {
			x = pos.X,
			z = pos.Z,
			dx = dir.X,
			dz = dir.Z,
			speed = base,
			carry = npc.model:GetAttribute(cfg.CarryAttribute) == true,
		}
		sv.avoid = NpcManners.avoid(me, NpcSense.nearBodies(cfg, M, npc.model, pos), M, sv.crowd)
		local kind = sv.avoid.kind
		if kind and kind ~= sv.kind then
			NpcWalk.count(KIND_STAT[kind], npc.group)
		end
		sv.kind = kind
		if sv.leads then
			NpcParty.lay(
				party,
				npc,
				dir,
				M,
				{ left = sv.left, right = sv.right, crowd = sv.crowd, oncoming = sv.avoid.oncoming }
			)
		end
	end
	if sv.leads then
		NpcParty.mark(party, npc, M)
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
			sv.fit = budget >= 3
				and NpcWalk.fits(cand, sv.floorY, cfg)
				and NpcSense.clearLine(NpcSense.feetOf(npc), cand, cfg, M)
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
-- goal instead (NpcWalk.unplanned; counted as direct), heading for it every update, stepping round players, and
-- re-planning and giving up by the same progress rules, so a walk that finds a path again follows it and one that
-- is stuck still gives up after StuckTime. opts: manners and party (the header). The walk's pace is the body's own
-- speed (NpcBody.walkSpeed: one set during the walk holds after it), else its WalkSpeed, put back however it ends.
function NpcWalk.unplanned(goal, direct)
	if direct then
		return { { Position = goal } }
	end
	return nil
end

-- out of a pocket to roomNear's point (the header's stepOut): a walk's before its first plan, and a caller's
function NpcWalk.stepOut(npc): boolean
	local room = NpcWalk.roomNear(npc)
	if room == nil then
		return false
	end
	NpcWalk.count(STEP_OUTS, npc.group)
	NpcWalk.stepOff(npc, nil, room)
	return true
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
		local ok, res, moved = pcall(NpcParty.follow, npc, member, goal, reach, keep, M, since)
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
	local sv = if M
		then { M = M, next = -math.huge, party = if leads then party else nil, leads = leads, avoid = NO_AVOID }
		else nil
	local up = Vector3.new(0, NpcBody.rootHeight(npc), 0)
	-- the next waypoint is in sight from the root at the same height over it, past bodies, respecting CanCollide (a
	-- legacy walk moves on by distance alone)
	local function sees(p)
		if legacy then
			return true
		end
		local from = npc.root.Position
		return NpcCast.castFixed(from, p + up - from, cfg, true) == nil
	end
	-- the walk's paths by agent radius, each planned again on a re-plan (NpcWalk.plan's): the cfg's, a wider one round
	-- a pocket (a walk with manners) and the narrow agent's (not a legacy walk)
	local paths = {}
	local widen = if M then cfg.AgentRadius + M.Body else nil
	local narrow = if legacy then nil else NpcWalk.retryRadius(cfg)
	local function compute(radius: number, target)
		local path = paths[radius] or NpcWalk.newPath(cfg, radius)
		paths[radius] = path
		NpcWalk.stats.paths += 1
		local ok = pcall(path.ComputeAsync, path, npc.root.Position, target)
		if ok and path.Status == Enum.PathStatus.Success then
			return path:GetWaypoints(), path
		end
		return nil, nil
	end
	-- a path through a pocket narrower than a body (the strip behind the hall's vase plinths, which the navmesh's
	-- coarse voxels can pass) is planned again wider
	local function isPocket(found): boolean
		return NpcWalk.pocket(found, npc.root.Position, goal, cfg, function(p)
			return NpcWalk.fits(p, p.Y, cfg)
		end)
	end
	local function toGoal(radius: number)
		return compute(radius, goal)
	end
	-- the final leg to a goal no plan reaches (NpcPlan.finalLeg): a plan at the walk's radii to its stand point, then
	-- goal as the last waypoint, walked straight; nil when there is none
	local function finalLeg()
		local q = NpcCast.legQueries(cfg, function(to)
			local found, foundPath = NpcWalk.plan(cfg.AgentRadius, nil, narrow, function(radius: number)
				return compute(radius, to)
			end, isPocket)
			return found, foundPath
		end)
		local stand, found, foundPath = NpcWalk.finalLeg(goal, cfg, NpcCast.turnAt(goal, cfg), q)
		if stand == nil or found == nil then
			return nil, nil
		end
		table.insert(found, { Position = goal })
		return found, foundPath
	end
	-- the stuck clock: the last progress, kept across re-plans
	local progressed = os.clock()
	-- the last waypoint passed (on the navmesh), and whether the walk has stepped back onto one after a re-plan found no
	-- path (NpcWalk.stepBack)
	local lastOn, steppedBack = nil, false
	-- whether the walk has looked for a way out of a pocket before its first plan, and whether it stepped out
	local lookedOut, steppedOut = legacy, false
	while true do
		if keep and not keep() then
			h:MoveTo(npc.root.Position)
			return false, WHY.Halted
		end
		-- the path whose Blocked event counts: one planned here, not a kept or a straight walk
		local planned = nil
		if points == nil and not lookedOut and lastOn == nil then
			lookedOut = true
			steppedOut = NpcWalk.stepOut(npc)
		end
		local start = npc.root.Position
		if points then
			NpcWalk.stats.pathHits += 1
		else
			local found, foundPath, how = NpcWalk.plan(cfg.AgentRadius, widen, narrow, toGoal, isPocket)
			if found == nil and not legacy and not direct then
				found, foundPath = finalLeg()
				how = if found ~= nil then FINAL_LEGS else nil
			end
			if found ~= nil then
				points, planned = found, foundPath
				if how ~= nil then
					NpcWalk.count(how, npc.group)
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
					return false, WHY.NoPath, { formation = formation, stepOut = steppedOut }
				end
				NpcWalk.count("direct", npc.group)
			end
		end
		local index, blocked = math.min(2, #points), false
		local conn = planned
			and planned.Blocked:Connect(function(at)
				if at >= index then
					blocked = true
				end
			end)
		-- the plan's progress record (NpcWalk.progress); its first update sets the baselines
		local st, lastTime = {}, os.clock()
		-- the plan's MoveTo record: its first MoveTo is issued, then one on a change past cfg.Drive's (NpcDrive)
		local move = NpcDrive.newMove()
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
			if member and os.clock() >= rejoinAt and not sv.crowd and NpcParty.mayRejoin(npc, member, goal) then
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
				target, speed = steer(
					sv,
					npc,
					if index > 1 then points[index - 1].Position else start,
					wp,
					index,
					goal,
					reach,
					through,
					base
				)
				NpcDrive.speed(h, speed, cfg.Drive)
			end
			NpcDrive.moveTo(h, move, NpcWalk.sidestep(npc, target, legacy) or target, cfg.Drive, os.clock())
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
					{
						index = index,
						count = #points,
						waypoint = points[index].Position,
						formation = formation,
						stepOut = steppedOut,
					}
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

-- the walk-failure lines' limit: once a cfg.WalkFail.Gap per walker
local failLimit = WalkFail.limiter()

function NpcWalk.reportFail(
	npc,
	goal,
	arrived: boolean,
	why: string?,
	fail: WalkFail.Fail?,
	tries: number,
	stepOut: boolean
)
	local o = WalkFail.outcome(arrived, why, fail, tries, stepOut)
	if o ~= nil then
		WalkFail.report(npc, goal, o, NpcSense.bodies, failLimit)
	end
end

function NpcWalk.walkTo(npc, goal, reach, through, points, keep, direct, opts)
	local h = npc.humanoid
	local base = NpcBody.walkSpeed(npc, h.WalkSpeed) -- the body's own speed (setWalkSpeed's), else as it stands
	local model = npc.model
	NpcSense.setWalking(model, true)
	local ok, arrived, why, fail = pcall(walk, npc, goal, reach, through, points, keep, direct, opts, base)
	NpcSense.setWalking(model, false)
	local party = if opts ~= nil then opts.party else nil
	if party ~= nil and party.members[1] == npc then
		party.walking, party.done = false, true
	end
	h.WalkSpeed = NpcBody.walkSpeed(npc, base) -- one set during the walk (a tipsy level's) holds after it
	if not ok then
		error(arrived, 0)
	end
	if not (opts ~= nil and opts.quiet == true) then
		NpcWalk.reportFail(npc, goal, arrived, why, fail, 1, false)
	end
	return arrived, why, fail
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
	npc.model:PivotTo(
		CFrame.new(goal + Vector3.new(0, NpcBody.rootHeight(npc), 0)) * (face or npc.root.CFrame.Rotation)
	)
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
