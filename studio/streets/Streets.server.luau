--!strict
-- The ground pedestrians (phase 5o; brief 15 §1, item 5 of §1a and §1d; docs/detail-notes/5o-peds/README.md): the
-- district's walkers on DistrictPlan's routes, crossing on the all-walk scramble, with R15 bodies only near players.
-- Routes, crossings, levels, the signal schedule and the walking speed are DistrictPlan's (WALK, SIGNALS, LEVELS, read
-- from ServerStorage.DalbitContext as they are); the street values are Kit.Streets'; bodies and walking are 6a's
-- (ServerScriptService.DalbitNpcs: NpcBody, NpcWalk) with Kit.Npc's values, so a pedestrian walks, steps round players
-- and is set onto its way only when truly stuck, as the house's NPCs are. Looks are the street pool (StreetLooks): the
-- k-th walker wears the k-th look, round again past the pool, none of them the house's. A few walkers (Kit.ClubLife.
-- ClubberStreetShare of them, by index) are the night's experienced clubbers: they wear ClubberLookData's looks and
-- take bodies only between dusk and dawn (SkyClock's night on SkySync); at dawn one keeps its body until it streams
-- out of view, then walks on as a position until the next night.
--
-- Every walker is a position on the server (StreetRoute's walker: a route, a leg and the studs along it), spread evenly
-- round its route at start, WALK.per_route a route. Every Tick the walkers without bodies move on (StreetRoute.advance:
-- waiting at a crossing's curb for the walk, starting only with the time to finish it). Every StreamTick the walkers
-- within the client's streaming radius (Kit.Streets.StreamRadius) plus InMargin of a player gain bodies, and
-- those past that plus OutMargin lose them (StreetStream.want), so a body is made where no client streams it yet and
-- appears the way the district does.
--
-- A body is built from its look (it yields while the catalogue loads; the walker moves on meanwhile), set on the
-- floor under the walker's point facing along its leg, tagged Kit.Npc.Tag, in Workspace.<Kit.Streets.Folder>. It then
-- walks its legs in SegmentStep pieces with NpcWalk.walkTo, on each piece's kept path (planned once, on the piece's
-- first walk from its leg's start, for every body after; walkBody), each piece's end walked through (NpcWalk.walkTo's
-- through) but a crossing's curb: there it stops on a spot of its own, the start of a lane across that no other body
-- holds (StreetRoute.lanes, Kit.Streets.LaneStep apart across the crosswalk and the path agent's radius plus a
-- bollard's inside its edges, the rightmost free one), turns to face across and waits (StreetSignal.waitFor), turning
-- smoothly with its facing AlignOrientation, and crosses in its lane. The pieces walk with NpcWalk's manners (keep
-- right, the wall buffer, giving way), but those in a crossing's lane or to a curb spot, which walk without them (the
-- lanes are the street's own keep-right, and a curb spot is exact). On a direct leg (StreetRoute.direct: the plan
-- gives it the path agent's and a body's room each side) a piece that finds no path is walked straight to its end
-- instead (NpcWalk.walkTo's direct, counted as direct_street), so a gap in the navmesh on a clear deck or bridge costs
-- no reset. A piece that gives up (no path off a direct leg, or stuck) is the one reset: the body is set onto the piece's end on its leg's centre line (StreetRoute.giveUp), the reason and the
-- plan points warned (the piece's start and end and where the body stood); a body that gave up in a lane walks the
-- rest of that crossing on the centre line, so a bad lane spot costs one reset, not one per piece. A walk that gives up
-- just as its body is dropped (streamed out) is warned too, with the same points. While the A/B knob
-- Kit.Streets.MannersOff is true on the NPCs' stats folder, every street walk walks as before brief 24 (NpcWalk's legacy).
-- A body that loses its place in the stream is removed, and one whose walk errors or that something else removed is let
-- go; either way its walker carries on from the point of its leg nearest where it stood. Bodies here are counted in
-- NpcWalk.stats as the "street" group.
--
-- Shopkeepers: one in each enterable shop (DistrictPlan.KEEPERS: its spot behind the counter, the point it faces and its
-- floor height), in its shop's look (StreetLooks.SHOPKEEPERS), anchored at the spot facing the counter, now and then
-- playing a work animation (Kit.Streets.KeeperWork). A keeper has a body by the pedestrians' rule (StreetStream.want on
-- its spot), so it is there whenever its shop streams in near a player.
--
-- The street life (brief 34): the busker by the moon pool and the market vendor are posted like the shopkeepers
-- (StreetPerformers' posts: each with its own work and a rule for when it may gain a body), and a walker at the end of
-- a piece of its walk (not at or across a crossing) sometimes stops to watch the playing busker (StreetPerformers'
-- watch), facing it. In rain at the street (StreetUmbrellas, every pass) the walkers StreetRain.carries picks hold
-- umbrellas and the rest hurry: each piece's walking speed is StreetUmbrellas' pace.
--
-- The house's leaving guests (StreetGuests): Life hands a guest's body over once its car has opened at the street
-- floor. Each pass takes the handed bodies (StreetGuests.take) into the folder; each first steps out of its car
-- straight (its step out, StreetGuests.stepOut: no planned path passes a lift doorway, which the navmesh's world-square
-- voxels can close on a turned landing) when a body's box passes it (NpcWalk.stepClear); then it walks out of the hall
-- between its doors to the start of the route nearest them (StreetRoute.exit) and on along it as a pedestrian does, and
-- is removed (and counted out, StreetGuests.out) once no player is within the out radius, or once something else
-- removed it. Where the street floor's lift hall stands off the site (StreetRoute.hallRelease: the G elevator hall in
-- GUST's ground hall, no street route near it), each walks out of the hall's core door to its release point
-- (Kit.Streets.HallRelease on the hall's frame) and is removed there, counted out.
--
-- Each pass and each body's walk runs in a pcall: one that errors is warned about and the rest go on. Destroying this
-- script removes the folder and every body.
-- Mirror of studio/streets/Streets.server.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local N = require(script.Parent.StreetNames)
local StreetSignal = require(script.Parent.StreetSignal)
local StreetRoute = require(script.Parent.StreetRoute)
local StreetStream = require(script.Parent.StreetStream)
local StreetLooks = require(script.Parent.StreetLooks)
local StreetGuests = require(script.Parent.StreetGuests)
local StreetRain = require("./StreetRain")
local StreetLifeConfig = require("./StreetLifeConfig")
local StreetUmbrellas = require("./StreetUmbrellas")
local StreetPerformers = require("./StreetPerformers")
-- other systems' modules, found at run time by StreetNames' names and typed from their static paths (DistrictPlan is
-- read through the slice below)
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
type BuildingFrameApi = typeof(require(ServerStorage.DalbitBuild.BuildingFrame))
type NpcBodyApi = typeof(require(ServerScriptService.DalbitNpcs.NpcBody))
type NpcWalkApi = typeof(require(ServerScriptService.DalbitNpcs.NpcWalk))
type ClubbersApi = typeof(require(ServerScriptService.DalbitNpcs.Clubbers))
type ClubberLookDataApi = typeof(require(ServerScriptService.DalbitClub.ClubberLookData))
type ClubLooksApi = typeof(require(ServerScriptService.DalbitClub.ClubLooks))
type SkyNamesApi = typeof(require(ReplicatedStorage.DalbitSky.SkyNames))
type SkyClockApi = typeof(require(ReplicatedStorage.DalbitSky.SkyClock))
local DalbitBuild = ServerStorage:WaitForChild(N.Module.Build)
local Kit = require(DalbitBuild:WaitForChild(N.Module.Kit)) :: KitApi
local BuildingFrame = require(DalbitBuild:WaitForChild(N.Module.BuildingFrame)) :: BuildingFrameApi
local DalbitNpcs = ServerScriptService:WaitForChild(N.Module.Npcs)
local NpcBody = require(DalbitNpcs:WaitForChild(N.Module.NpcBody)) :: NpcBodyApi
local NpcWalk = require(DalbitNpcs:WaitForChild(N.Module.NpcWalk)) :: NpcWalkApi
local Clubbers = require(DalbitNpcs:WaitForChild(N.Module.Clubbers)) :: ClubbersApi

type Look = StreetLooks.Look
type Lane = StreetRoute.Lane
type Npc = StreetGuests.Guest
-- a shop's keeper in DistrictPlan.KEEPERS: its spot, the point it faces (plan x, y) and its floor height
type KeeperSpot = { at: { number }, faces: { number }, z: number }
-- the slice of DistrictPlan this script reads beside StreetRoute's
type District = StreetRoute.Plan & {
	SIGNALS: StreetSignal.Signals,
	WALK: { speed: number, per_route: number },
	KEEPERS: { [string]: KeeperSpot },
	GROUND: { D: { bollard: { r: number } } },
}
-- a pedestrian or a handed-over guest: its walker (StreetRoute's), its look and body, and its stream state
type Walker = {
	name: string,
	w: StreetRoute.Walker,
	gen: number,
	look: Look?,
	build: ((Look) -> Model)?, -- a clubber's (ClubLooks.build), else StreetLooks.build
	night: boolean?, -- a night clubber: a body only at night
	npc: Npc?,
	spawning: boolean?,
	failed: boolean?,
	wanted: boolean?,
	lane: Lane?,
	carries: boolean?, -- a pedestrian's umbrella in rain (StreetRain.carries); nil for a handed-over guest
	out: { Vector3 }?, -- a handed-over guest's step out of its lift car (StreetGuests.stepOut), until walked
}
-- a shopkeeper (or a street-life post, with its own work and the rule for when it may gain a body): its look, spot and
-- facing point (plan { x, y, z }) and its stream state
type Keeper = {
	name: string,
	look: Look,
	at: { number },
	faces: { number },
	gen: number,
	npc: Npc?,
	spawning: boolean?,
	failed: boolean?,
	wanted: boolean?,
	work: ((Npc, () -> boolean) -> ())?,
	shown: (() -> boolean)?,
}
-- a lane's holder at a crossing: the walker, its body's generation and the lane it took
type Holder = { wk: Walker, gen: number, lane: Lane }

local DistrictPlan =
	require(ServerStorage:WaitForChild(N.Module.Context):WaitForChild(N.Module.DistrictPlan)) :: District

local S = Kit.Streets
local SIGNALS, SPEED = DistrictPlan.SIGNALS, DistrictPlan.WALK.speed

local alive = true
local rng = Random.new()

local old = workspace:FindFirstChild(S.Folder)
if old ~= nil then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = S.Folder
folder.Parent = workspace

-- the house's body and walk values, at the plan's walking pace (its crossings are timed at it)
local cfg: { [string]: any } = table.clone(Kit.Npc)
cfg.WalkSpeed = SPEED
cfg.FloorExclude = { folder }
cfg.WalkFail = Kit.Npc.WalkFailSite -- the streets are on the site: a walk-failure line's points in the site's plan terms

-- a street walk's NpcWalk.walkTo opts: with manners or without (manners), or as before brief 24 (legacy) while the
-- A/B knob Kit.Streets.MannersOff is true on the NPCs' stats folder (ServerStorage.<Kit.Npc.StatsFolder>, Life's),
-- read at each walk; quiet (walkTo's opts.quiet) for a caller that tries again and warns the failure line once itself
local function walkOpts(manners: boolean, quiet: boolean?): { legacy: boolean?, manners: boolean?, quiet: boolean? }
	local stats = ServerStorage:FindFirstChild(Kit.Npc.StatsFolder)
	if stats ~= nil and stats:GetAttribute(S.MannersOff) == true then
		return { legacy = true, quiet = quiet }
	end
	return { manners = manners, quiet = quiet }
end

local routes = StreetRoute.build(DistrictPlan, S)
local walkers: { Walker } = {}
for i, r in routes do
	for _, w in StreetRoute.spread(r, DistrictPlan.WALK.per_route, i) do
		table.insert(walkers, { name = N.Prefix.Pedestrian .. #walkers + 1, w = w, gen = 0 })
	end
end
local exitDoor, exitRoute = StreetRoute.exit(DistrictPlan, S)
-- the leaving guests' release point when the street floor's lift hall stands off the site (its world point), else nil
local release = StreetRoute.hallRelease(Kit.Lifts.Floors[Kit.Lifts.STREET], Kit.FRAME.Site, Kit.Frames, S.HallRelease)
local releaseAt = if release ~= nil then BuildingFrame.toWorld(release.frame, release.x, release.y, release.z) else nil
local keepers: { Keeper } = {}
for kind, k in DistrictPlan.KEEPERS do
	local look = StreetLooks.SHOPKEEPERS[kind]
	if look ~= nil then
		table.insert(keepers, {
			name = look.name,
			look = look,
			at = { k.at[1], k.at[2], k.z },
			faces = { k.faces[1], k.faces[2], k.z },
			gen = 0,
		})
	else
		warn("Streets: no shopkeeper look for " .. kind)
	end
end
local guests: { Walker } = {} -- the house's leaving guests on the street: walker records with a body from the start
-- the k-th walker wears the k-th look, round again past the pool: walkers are listed route by route, so every look is
-- worn once before any twice and a look worn again is on a later route, never twice on one (while a route has no more
-- walkers than there are looks, which is warned)
local looks = StreetLooks.PEDESTRIANS
if #looks < DistrictPlan.WALK.per_route then
	warn(
		string.format(
			"Streets: %d looks for %d walkers a route; a route has twins",
			#looks,
			DistrictPlan.WALK.per_route
		)
	)
end
for k, wk in walkers do
	wk.look = looks[(k - 1) % #looks + 1]
	wk.carries = StreetRain.carries(k, StreetLifeConfig.Rain.Share)
end

-- the night's clubbers (brief 18 item 25): the walkers Clubbers.isClubber picks at Kit.ClubLife.ClubberStreetShare
-- (an even spread over the routes) wear ClubberLookData's looks (ServerScriptService.DalbitClub, built by
-- ClubLooks.build), round again past the pool, and take bodies only at night (the sky's night: SkyClock's on the shared
-- clock, ReplicatedStorage.SkySync); none where the looks are absent
local clubberLooks: { Look }, clubberBuild: ((Look) -> Model)? = {}, nil
local club = ServerScriptService:FindFirstChild(N.Module.Club)
local clubberData = if club ~= nil then club:FindFirstChild(N.Module.ClubberLookData) else nil
local clubLooks = if club ~= nil then club:FindFirstChild(N.Module.ClubLooks) else nil
if
	clubberData ~= nil
	and clubLooks ~= nil
	and clubberData:IsA(N.Class.ModuleScript)
	and clubLooks:IsA(N.Class.ModuleScript)
then
	local ok, data = pcall(require, clubberData)
	local okBuild, built = pcall(require, clubLooks)
	if ok and okBuild then
		for k, look in (data :: ClubberLookDataApi).LOOKS do
			clubberLooks[k] = StreetLooks.wear(look)
		end
		clubberBuild = (built :: ClubLooksApi).build
	else
		warn("Streets: no night clubbers, the club's looks failed to load: " .. tostring(if ok then built else data))
	end
end
if #clubberLooks > 0 then
	local n = 0
	for k, wk in walkers do
		if Clubbers.isClubber(k, Kit.ClubLife.ClubberStreetShare) then
			n += 1
			wk.night, wk.look, wk.build = true, clubberLooks[(n - 1) % #clubberLooks + 1], clubberBuild
		end
	end
end
-- the sky's clock (ReplicatedStorage.DalbitSky.SkyClock, with the sky's names from its SkyNames), found on first use;
-- nil where it is absent, and then it is never night
type Sky = { names: SkyNamesApi, clock: SkyClockApi }
local sky: Sky?, skyLooked = nil, false
local function skyClock(): Sky?
	if skyLooked then
		return sky
	end
	local skyFolder = ReplicatedStorage:FindFirstChild(N.Module.Sky)
	local namesModule = if skyFolder ~= nil then skyFolder:FindFirstChild(N.Module.SkyNames) else nil
	if skyFolder == nil or namesModule == nil or not namesModule:IsA(N.Class.ModuleScript) then
		return nil
	end
	local okNames, names = pcall(require, namesModule)
	if not okNames then
		skyLooked = true
		warn("Streets: the sky's names failed to load, so it is never night: " .. tostring(names))
		return nil
	end
	local clockModule = skyFolder:FindFirstChild((names :: SkyNamesApi).Module.SkyClock)
	if clockModule == nil or not clockModule:IsA(N.Class.ModuleScript) then
		return nil
	end
	skyLooked = true
	local okClock, clock = pcall(require, clockModule)
	if okClock then
		sky = { names = names :: SkyNamesApi, clock = clock :: SkyClockApi }
	else
		warn("Streets: the sky's clock failed to load, so it is never night: " .. tostring(clock))
	end
	return sky
end
-- the seconds left of the sky's night now (SkyClock.read's untilDawn); nil by day or with no sky running (warned once
-- when SkySync is there but holds no clock, SkyClock.read's nil)
local unreadWarned = false
local function nightLeft(): number?
	local s = skyClock()
	local sync = if s ~= nil then ReplicatedStorage:FindFirstChild(s.names.Inst.SkySync) else nil
	if s == nil or sync == nil then
		return nil
	end
	local clock = s.clock.read(sync:GetAttributes(), Kit.Atmosphere, workspace:GetServerTimeNow())
	if clock == nil then
		if not unreadWarned then
			unreadWarned = true
			warn("Streets: SkySync holds no clock yet (SkyClock.read is nil), so it is not night until it does")
		end
		return nil
	end
	return clock.untilDawn
end

local function worldOf(p: { number }): Vector3
	local x, y, z = StreetRoute.world(DistrictPlan, p)
	return Vector3.new(x, y, z)
end

local umbrellas = StreetUmbrellas.new()
local performers = StreetPerformers.new({ worldOf = worldOf, nightLeft = nightLeft })
for _, post in performers.posts do
	table.insert(keepers, {
		name = post.name,
		look = post.look,
		at = post.at,
		faces = post.faces,
		gen = 0,
		work = post.work,
		shown = post.shown,
	})
end

local function pointOf(wk: Walker): Vector3
	return worldOf(StreetRoute.at(routes[wk.w.route], wk.w))
end

-- turn a body where it stands to face a point, smoothly (its facing AlignOrientation, AutoRotate off) until faceDone
local function face(npc: Npc, toward: Vector3)
	local feet = npc.root.Position - Vector3.new(0, NpcBody.rootHeight(npc), 0)
	local d = Vector3.new(toward.X - feet.X, 0, toward.Z - feet.Z)
	if d.Magnitude > 1e-3 then
		npc.humanoid.AutoRotate = false
		npc.align.CFrame = NpcBody.facing(feet, toward).Rotation
		npc.align.Enabled = true
	end
end

local function faceDone(npc: Npc)
	npc.align.Enabled = false
	npc.humanoid.AutoRotate = true
end

-- now and then a walker stops to watch the playing busker for a few seconds (StreetPerformers' watch), facing it
local function watchBusker(npc: Npc, live: () -> boolean)
	local busker, seconds = performers:watch(npc.root.Position)
	if busker == nil then
		return
	end
	npc.humanoid:MoveTo(npc.root.Position)
	face(npc, busker)
	local done = os.clock() + seconds
	while live() and os.clock() < done do
		NpcBody.animate(npc)
		task.wait(S.Tick)
	end
	faceDone(npc)
end

-- ---------------------------------------------------------------- a body's walk
-- each piece's path (StreetRoute.kept by route, leg and piece; NpcWalk.waypoints from the piece's start on the leg to
-- its end, nil when there is none): the routes are fixed, so a leg walked from its start walks the same pieces each
-- time and every body there follows the one path, planning afresh only when it is blocked (walkTo's re-plan). Kept
-- paths are found here at runtime, on a piece's first walk, never saved or precomputed, so the navmesh they are planned
-- on has every static prop in it. A piece whose walk gave up is found again next time.
local pieces: StreetRoute.Pieces = {}

-- the crossings' lanes (StreetRoute.lanes, Kit.Streets.LaneStep apart) and their holders: a crossing's key (its two
-- ends) -> lanes, and -> lane index -> { wk, gen, lane }. A body takes a lane on its way to a crossing's curb and keeps
-- it across; the lane is free again once its holder's body is gone (gen) or the holder has let it go (wk.lane). Every
-- lane keeps the path agent's radius plus a bollard's inside the crosswalk's edges, where the plan's bollards stand
local lanesOf: { [string]: { number } }, held: { [string]: { [number]: Holder } } = {}, {}
local laneMargin = cfg.AgentRadius + DistrictPlan.GROUND.D.bollard.r

-- a piece's kept-path key in a lane: its place in the leg's stops, this, then the lane's index
local LANE_KEY_SEP = "@"

local function crossingKey(leg: StreetRoute.Leg): string
	return string.format("%g,%g>%g,%g", leg.a[1], leg.a[2], leg.b[1], leg.b[2])
end

-- take a free lane of crossing leg cross for wk (the rightmost free one), as wk.lane = { key, i, off }
local function takeLane(wk: Walker, gen: number, cross: StreetRoute.Leg): Lane
	local key = crossingKey(cross)
	local lanes = lanesOf[key]
	if lanes == nil then
		lanes = StreetRoute.lanes(cross, S.LaneStep, laneMargin)
		lanesOf[key] = lanes
	end
	local row = held[key]
	if row == nil then
		row = {}
		held[key] = row
	end
	local i = StreetRoute.lane(function(j: number): boolean
		local h = row[j]
		return h == nil or h.wk.gen ~= h.gen or h.wk.lane ~= h.lane
	end, #lanes)
	local lane: Lane = { key = key, i = i, off = lanes[i] }
	row[i] = { wk = wk, gen = gen, lane = lane }
	wk.lane = lane
	return lane
end

-- wk's lane on crossing leg leg: its offset and its index (StreetRoute.CENTRE after a reset there), or 0 and nil when
-- it holds none there
local function laneOn(wk: Walker, leg: StreetRoute.Leg): (number, number?)
	local lane = wk.lane
	if lane ~= nil and leg.crossing and lane.key == crossingKey(leg) then
		return lane.off, lane.i
	end
	return 0, nil
end

local function walkBody(wk: Walker, gen: number)
	local npc = wk.npc
	if npc == nil then
		warn("Streets: " .. wk.name .. " has no body to walk")
		return
	end
	local route = routes[wk.w.route]
	local function live(): boolean
		return alive and wk.gen == gen and npc.model.Parent ~= nil
	end
	while live() do
		local w = wk.w
		local leg = route.legs[w.leg]
		if w.s <= 0 and leg.crossing then
			-- at the curb, in its lane (one taken here by a body new at the curb): face across and wait for the walk,
			-- with the time to finish
			local _, holds = laneOn(wk, leg)
			local kept = wk.lane
			local lane = if holds ~= nil and kept ~= nil then kept else takeLane(wk, gen, leg)
			face(npc, worldOf(StreetRoute.shift(leg, leg.b, lane.off)))
			while
				live()
				and StreetSignal.waitFor(SIGNALS, S.WalkPhase, workspace:GetServerTimeNow(), leg.len, SPEED) > 0
			do
				NpcBody.animate(npc)
				task.wait(S.Tick)
			end
			faceDone(npc)
		end
		-- it stops only at a crossing's curb; every other piece's end is walked through (NpcWalk.walkTo's through),
		-- handed on to the next piece within WaypointLookahead as a waypoint is
		local nextLeg = route.legs[w.leg % #route.legs + 1]
		local curb = nextLeg.crossing
		-- across a crossing, the body keeps to its lane: each piece's ends shifted by its offset
		local off, laneIndex = laneOn(wk, leg)
		-- a leg begun part-way (a body new mid-leg) has pieces of its own, planned as it walks them; so does a body
		-- further than a waypoint's gap from its piece's start (pushed aside)
		local fromStart = w.s <= 0
		for k, d in StreetRoute.stops(leg, w.s, S.SegmentStep) do
			if not live() then
				return
			end
			local through = not (curb and d >= leg.len)
			local start = worldOf(StreetRoute.shift(leg, StreetRoute.at(route, w), off))
			local endAt = StreetRoute.shift(leg, StreetRoute.at(route, { route = w.route, leg = w.leg, s = d }), off)
			-- a piece's kept path is per lane where its ends are in one
			local key: string | number = if laneIndex ~= nil then k .. LANE_KEY_SEP .. laneIndex else k
			if not through then
				-- to the curb: its own spot there, the start of its lane across
				local lane = takeLane(wk, gen, nextLeg)
				endAt = StreetRoute.shift(nextLeg, nextLeg.a, lane.off)
				key = k .. LANE_KEY_SEP .. lane.i
			end
			local goal = worldOf(endAt)
			local here = npc.root.Position
			local points: any = nil
			if fromStart and Vector3.new(here.X - start.X, 0, here.Z - start.Z).Magnitude <= cfg.WaypointSpacing then
				points = StreetRoute.kept(pieces, w, key, function()
					return NpcWalk.waypoints(cfg, start, goal)
				end)
			end
			-- a piece in a crossing's lane, or to its spot at a curb, walks without manners (NpcWalk.walkTo's opts): the
			-- lanes are the street's own keep-right (StreetRoute.lanes, the right-hand halves), and a curb spot is exact
			local exact = laneIndex ~= nil or not through
			local carries = wk.carries
			if carries ~= nil then
				-- a pedestrian in rain (a handed-over guest keeps its own pace)
				npc.humanoid.WalkSpeed = umbrellas:pace(SPEED, carries)
			end
			local ok, arrived, why = pcall(
				NpcWalk.walkTo,
				npc,
				goal,
				if through then cfg.WaypointLookahead else S.Reach,
				through,
				points,
				live,
				StreetRoute.direct(leg, cfg),
				walkOpts(not exact)
			)
			if not ok then
				arrived, why = false, tostring(arrived)
			end
			if not live() then
				-- the body was dropped (streamed out) or removed: its walk halts at once (keep is live), and only a walk
				-- that gave up before the drop warns, telling where
				if not arrived and why ~= nil and why ~= N.Why.Halted then
					local stood = npc.root.Position
					warn(
						string.format(
							"Streets: %s gave up on its way as its body went: %s (plan from %.1f, %.1f to %.1f, %.1f; stood at %.1f, %.1f)",
							wk.name,
							tostring(why),
							start.X,
							-start.Z,
							endAt[1],
							endAt[2],
							stood.X,
							-stood.Z
						)
					)
				end
				return
			end
			if not arrived then
				if points ~= nil then
					StreetRoute.forget(pieces, w, key)
				end
				-- the crossing whose lane the piece was in: the next one on the way to its curb, else this one across (none
				-- once the body is on its centre line)
				local cross = if not through
					then crossingKey(nextLeg)
					elseif laneIndex ~= nil and laneIndex ~= StreetRoute.CENTRE then crossingKey(leg)
					else nil
				local at, centre = StreetRoute.giveUp(route, w, d, cross)
				local stood = npc.root.Position
				warn(
					string.format(
						"Streets: %s set onto its way: %s (plan from %.1f, %.1f to %.1f, %.1f; stood at %.1f, %.1f)",
						wk.name,
						tostring(why),
						start.X,
						-start.Z,
						endAt[1],
						endAt[2],
						stood.X,
						-stood.Z
					)
				)
				NpcWalk.setOnto(npc, worldOf(at))
				if centre ~= nil then
					wk.lane, off, laneIndex = centre, centre.off, centre.i
				end
			end
			w.s = d
			if through and laneIndex == nil and not leg.crossing and live() then
				watchBusker(npc, live)
			end
		end
		if live() then
			local _, across = laneOn(wk, leg)
			if across ~= nil then
				-- across: its lane is free for the next body (one it took at the far curb, for a crossing next, is kept)
				wk.lane = nil
			end
			w.leg = w.leg % #route.legs + 1
			w.s = 0
		end
	end
end

-- ---------------------------------------------------------------- shopkeepers
-- a weighted pick from { [name] = weight }
local function pick(weights: { [string]: number }): string?
	local total = 0
	for _, w in weights do
		total += w
	end
	local r = rng:NextNumber() * total
	for name, w in weights do
		r -= w
		if r <= 0 then
			return name
		end
	end
	return (next(weights))
end

local function keeperWork(kp: Keeper, gen: number)
	local npc = kp.npc
	if npc == nil then
		warn("Streets: shopkeeper " .. kp.name .. " has no body to work")
		return
	end
	local own = kp.work
	if own ~= nil then
		own(npc, function(): boolean
			return alive and kp.gen == gen and npc.model.Parent ~= nil
		end)
		return
	end
	local work = S.KeeperWork
	local tracks = NpcBody.loadSet(npc, work.anims, Enum.AnimationPriority.Action, true)
	local warnedNoWork = false
	while alive and kp.gen == gen and npc.model.Parent ~= nil do
		local name = pick(work.weights)
		if name == nil and not warnedNoWork then
			warnedNoWork = true
			warn("Streets: shopkeeper " .. kp.name .. " has no work weights; it stands without an action")
		end
		NpcBody.setAction(npc, if name ~= nil then tracks[name] else nil)
		NpcBody.animate(npc)
		task.wait(rng:NextNumber(work.gap[1], work.gap[2]))
	end
end

local function giveKeeper(kp: Keeper)
	kp.spawning = true
	local gen = kp.gen
	task.spawn(function()
		local npc: Npc?, err: any = NpcBody.spawn(kp.look, StreetLooks.build, cfg)
		kp.spawning = false
		if npc == nil then
			warn("Streets: shopkeeper " .. kp.name .. " has no body: " .. tostring(err))
			kp.failed = true
			return
		end
		if not alive or kp.gen ~= gen or kp.wanted ~= true then
			npc.model:Destroy()
			return
		end
		npc.model.Name = kp.name
		CollectionService:AddTag(npc.model, Kit.Npc.Tag)
		local feet = worldOf(kp.at)
		local ok, enterErr: unknown = pcall(NpcBody.enter, npc, NpcBody.facing(feet, worldOf(kp.faces)), folder)
		if not ok then
			warn("Streets: shopkeeper " .. kp.name .. " could not enter: " .. tostring(enterErr))
			npc.model:Destroy()
			return
		end
		NpcBody.hold(npc, true)
		kp.npc = npc
		task.spawn(function()
			local worked: boolean, workErr: any = pcall(keeperWork, kp, gen)
			if not worked then
				warn("Streets: shopkeeper " .. kp.name .. ": " .. tostring(workErr))
			end
		end)
	end)
end

local function streamKeepers(players: { { number } }, inRadius: number)
	local points: { { number } }, bodied: { [number]: boolean } = {}, {}
	for k, kp in keepers do
		local npc = kp.npc
		if npc ~= nil and npc.model.Parent == nil then
			kp.gen += 1
			kp.npc = nil
		end
		local p = worldOf(kp.at)
		points[k] = { p.X, p.Y, p.Z }
		if kp.npc ~= nil or kp.spawning == true then
			bodied[k] = true
		end
	end
	local want = StreetStream.want(points, players, bodied, inRadius, inRadius + S.OutMargin)
	for k, kp in keepers do
		local wanted = want[k] == true
		kp.wanted = wanted
		local npc = kp.npc
		local shown = kp.shown
		if wanted and npc == nil and kp.spawning ~= true and kp.failed ~= true and (shown == nil or shown()) then
			giveKeeper(kp)
		elseif not wanted and npc ~= nil then
			kp.gen += 1
			npc.model:Destroy()
			kp.npc = nil
		end
	end
end

-- ---------------------------------------------------------------- the house's leaving guests
-- a way out's goal (world), its plan point (for the warnings: the hall's plate terms for a release point) and whether
-- it is walked through (a pedestrian's piece end) or reached (a crossing's curb, a release point)
type Way = { goal: Vector3, plan: { number }, through: boolean }

-- a handed-over guest's ways out: to the release point where the street floor's hall stands off the site
-- (hallRelease), else out of the hall between its doors and to its route's start, walked through but a crossing's curb
local function waysOut(wk: Walker): { Way }
	if release ~= nil and releaseAt ~= nil then
		return { { goal = releaseAt, plan = { release.x, release.y }, through = false } }
	end
	local first = routes[wk.w.route].legs[1]
	return {
		{ goal = worldOf(exitDoor), plan = exitDoor, through = true },
		{ goal = worldOf(first.a), plan = first.a, through = not first.crossing },
	}
end

-- a released guest at its release point: removed and counted out (one that something else removed is dropGuests')
local function releaseGuest(wk: Walker)
	local k = table.find(guests, wk)
	local npc = wk.npc
	if k == nil or npc == nil then
		return
	end
	wk.gen += 1
	npc.model:Destroy()
	table.remove(guests, k)
	StreetGuests.out()
end

-- a handed-over guest's step out of its lift car (wk.out, given once): each leg walked straight as a kept path of its
-- two ends, without manners, when a body's box passes every leg; the ways out go on from wherever it ends
local function stepOut(wk: Walker, npc: Npc, gen: number)
	local out = wk.out
	wk.out = nil
	local function feet(): Vector3
		return npc.root.Position - Vector3.new(0, NpcBody.rootHeight(npc), 0)
	end
	if out == nil or #out == 0 or not NpcWalk.stepClear(feet(), out, cfg) then
		return
	end
	local function live(): boolean
		return alive and wk.gen == gen and npc.model.Parent ~= nil
	end
	for _, p in out do
		local leg = { { Position = feet() }, { Position = p } }
		local ok, arrived =
			pcall(NpcWalk.walkTo, npc, p, S.Reach, false, leg, live, nil, { manners = false, quiet = true })
		if not ok then
			warn("Streets: guest " .. wk.name .. "'s step out of its lift car: " .. tostring(arrived))
		end
		if not ok or not arrived then
			return
		end
	end
end

-- a handed-over guest: its step out of its lift car (stepOut), its ways out (waysOut), then released at the release
-- point, or on along its route
local function walkGuest(wk: Walker, gen: number)
	local npc = wk.npc
	if npc == nil then
		warn("Streets: guest " .. wk.name .. " has no body to walk")
		return
	end
	stepOut(wk, npc, gen)
	for _, way in waysOut(wk) do
		local p, goal, through = way.plan, way.goal, way.through
		local reach = if through then cfg.WaypointLookahead else S.Reach
		-- the first path after the car's move down may find no navmesh yet (it rebuilds round the moved car): no path
		-- is tried again until StuckTime has passed. Its tries walk quiet, and the walk-failure line is warned once,
		-- after the last try (NpcWalk.reportFail, with the tries made and whether any stepped out of a pocket): a walk a
		-- retry recovers warns nothing
		local since, tries, stepped = os.clock(), 0, false
		-- the walk halts the moment its body is dropped (streamed out with no player near) or the walker is replaced
		local function live(): boolean
			return alive and wk.gen == gen and npc.model.Parent ~= nil
		end
		local ok: boolean, arrived: any, why: any, fail: any
		repeat
			ok, arrived, why, fail =
				pcall(NpcWalk.walkTo, npc, goal, reach, through, nil, live, nil, walkOpts(true, true))
			tries += 1
			if ok and fail ~= nil and fail.stepOut == true then
				stepped = true
			end
			if not ok then
				arrived, why = false, tostring(arrived)
			end
			if not live() then
				-- a try that gave up just before the body went is its last: its failure line, then where it stood
				NpcWalk.reportFail(npc, goal, arrived, why, fail, tries, stepped)
				if not arrived and why ~= nil and why ~= N.Why.Halted then
					local stood = npc.root.Position
					warn(
						string.format(
							"Streets: guest %s gave up on its way out as its body went: %s (plan to %.1f, %.1f; "
								.. "stood at %.1f, %.1f)",
							wk.name,
							tostring(why),
							p[1],
							p[2],
							stood.X,
							-stood.Z
						)
					)
				end
				return
			end
			local retry = not arrived and why == N.Why.NoPath and os.clock() - since < cfg.StuckTime
			if retry then
				task.wait(S.Tick)
			end
		until not retry
		NpcWalk.reportFail(npc, goal, arrived, why, fail, tries, stepped)
		if not arrived then
			local stood = npc.root.Position
			warn(
				string.format(
					"Streets: guest %s set onto its way out: %s (plan to %.1f, %.1f; stood at %.1f, %.1f)",
					wk.name,
					tostring(why),
					p[1],
					p[2],
					stood.X,
					-stood.Z
				)
			)
			NpcWalk.setOnto(npc, goal)
		end
	end
	if release ~= nil then
		releaseGuest(wk)
		return
	end
	walkBody(wk, gen)
end

local function takeGuests()
	for _, npc in StreetGuests.take() do
		local out = StreetGuests.stepOut(npc)
		if npc.model.Parent ~= nil then
			-- walked and counted as a pedestrian from here on
			npc.cfg, npc.group = cfg, N.Group.Street
			npc.model.Parent = folder
			local wk: Walker = { name = npc.model.Name, npc = npc, gen = 0, w = { route = exitRoute, leg = 1, s = 0 } }
			wk.out = out
			table.insert(guests, wk)
			task.spawn(function()
				local ok: boolean, err: any = pcall(walkGuest, wk, 0)
				if not ok then
					warn("Streets: guest " .. wk.name .. ": " .. tostring(err))
				end
			end)
		else
			StreetGuests.out()
		end
	end
end

-- guests no player is near (the pedestrians' out radius), or that something else removed, are removed and counted out
local function dropGuests(players: { { number } }, inRadius: number)
	local points: { { number } }, all: { [number]: boolean } = {}, {}
	for k, wk in guests do
		local p = (wk.npc :: Npc).root.Position -- a guest has its body from the start until it is removed here
		points[k] = { p.X, p.Y, p.Z }
		all[k] = true
	end
	local want = StreetStream.want(points, players, all, inRadius, inRadius + S.OutMargin)
	for k = #guests, 1, -1 do
		local wk = guests[k]
		local npc = wk.npc :: Npc
		if want[k] ~= true or npc.model.Parent == nil then
			wk.gen += 1
			npc.model:Destroy()
			table.remove(guests, k)
			StreetGuests.out()
		end
	end
end

-- ---------------------------------------------------------------- bodies in and out
-- remove the body; the walker carries on from the point of its leg nearest where the body stood
local function dropBody(wk: Walker)
	wk.gen += 1
	local npc = wk.npc
	wk.npc = nil
	if npc == nil then
		return
	end
	local leg = routes[wk.w.route].legs[wk.w.leg]
	local p = npc.root.Position
	local x, y = p.X, -p.Z -- plan x and y (StreetRoute.world's inverse)
	local along = ((x - leg.a[1]) * (leg.b[1] - leg.a[1]) + (y - leg.a[2]) * (leg.b[2] - leg.a[2])) / leg.len
	wk.w.s = math.clamp(along, 0, leg.len)
	npc.model:Destroy()
end

local function giveBody(wk: Walker)
	wk.spawning = true
	local gen = wk.gen
	task.spawn(function()
		local npc: Npc?, err: any = NpcBody.spawn(wk.look, wk.build or StreetLooks.build, cfg)
		wk.spawning = false
		if npc == nil then
			-- not tried again: one warning, and this walker stays a position
			warn("Streets: " .. wk.name .. " has no body: " .. tostring(err))
			wk.failed = true
			return
		end
		if not alive or wk.gen ~= gen or wk.wanted ~= true then
			npc.model:Destroy()
			return
		end
		local leg = routes[wk.w.route].legs[wk.w.leg]
		local p = pointOf(wk)
		local feet = NpcWalk.floorUnder(p, S.SpawnProbe, cfg) or p
		npc.model.Name = wk.name
		npc.group = N.Group.Street
		CollectionService:AddTag(npc.model, Kit.Npc.Tag)
		local toward = worldOf(leg.b)
		local cf = if (Vector3.new(toward.X, feet.Y, toward.Z) - feet).Magnitude > 1e-3
			then NpcBody.facing(feet, toward)
			else CFrame.new(feet)
		local ok, enterErr: unknown = pcall(NpcBody.enter, npc, cf, folder)
		if not ok then
			warn("Streets: " .. wk.name .. " could not enter: " .. tostring(enterErr))
			npc.model:Destroy()
			return
		end
		wk.npc = npc
		task.spawn(function()
			local walked: boolean, walkErr: any = pcall(walkBody, wk, gen)
			if not walked then
				warn("Streets: " .. wk.name .. ": " .. tostring(walkErr))
				if wk.gen == gen then
					dropBody(wk) -- its walker carries on as a position; the stream gives it a new body
				end
			end
		end)
	end)
end

local function stream()
	local points: { { number } }, bodied: { [number]: boolean } = {}, {}
	for k, wk in walkers do
		local had = wk.npc
		if had ~= nil and had.model.Parent == nil then
			-- removed by something else (a fall, a swap): its walker carries on as a position
			dropBody(wk)
		end
		local npc = wk.npc
		local p = if npc ~= nil then npc.root.Position else pointOf(wk)
		points[k] = { p.X, p.Y, p.Z }
		if npc ~= nil or wk.spawning == true then
			bodied[k] = true
		end
	end
	local players: { { number } } = {}
	for _, root in NpcWalk.playerRoots() do
		local p = root.Position
		table.insert(players, { p.X, p.Y, p.Z })
	end
	local inRadius = S.StreamRadius + S.InMargin
	dropGuests(players, inRadius)
	streamKeepers(players, inRadius)
	local want = StreetStream.want(points, players, bodied, inRadius, inRadius + S.OutMargin)
	local night = nightLeft() ~= nil
	for k, wk in walkers do
		local wanted = want[k] == true
		wk.wanted = wanted
		-- a night walker gains a body only at night; one it has at dawn it keeps till the stream lets it go (out of view)
		local hasBody = wk.npc ~= nil
		if wanted and not hasBody and wk.spawning ~= true and wk.failed ~= true and (night or wk.night ~= true) then
			giveBody(wk)
		elseif not wanted and hasBody then
			dropBody(wk)
		end
	end
end

local destroying: RBXScriptConnection
destroying = script.Destroying:Connect(function()
	destroying:Disconnect()
	alive = false
	StreetGuests.reset(false)
	folder:Destroy()
end)
StreetGuests.reset(true)

-- ---------------------------------------------------------------- the pass
local last = workspace:GetServerTimeNow()
local nextStream = 0
while alive do
	local ok, err = pcall(function()
		local now = workspace:GetServerTimeNow()
		local from = last
		last = now
		takeGuests()
		umbrellas:sync(now)
		for k, wk in walkers do
			local npc = wk.npc
			if npc == nil then
				StreetRoute.advance(routes[wk.w.route], wk.w, from, now - from, SIGNALS, S, SPEED)
			else
				umbrellas:apply(npc, k, wk.carries == true)
			end
		end
		if os.clock() >= nextStream then
			nextStream = os.clock() + S.StreamTick
			stream()
		end
	end)
	if not ok then
		warn("Streets: " .. tostring(err))
	end
	task.wait(S.Tick)
end
