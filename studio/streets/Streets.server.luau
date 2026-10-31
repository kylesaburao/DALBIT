-- The ground pedestrians (phase 5o; brief 15 §1, item 5 of §1a and §1d; docs/detail-notes/5o-peds/README.md): the
-- district's walkers on DistrictPlan's routes, crossing on the all-walk scramble, with R15 bodies only near players.
-- Routes, crossings, levels, the signal schedule and the walking speed are DistrictPlan's (WALK, SIGNALS, LEVELS, read
-- from ServerStorage.DalbitContext as they are); the street values are Kit.Streets'; bodies and walking are 6a's
-- (ServerScriptService.DalbitNpcs: NpcBody, NpcWalk) with Kit.Npc's values, so a pedestrian walks, steps round players
-- and is set onto its way only when truly stuck, as the house's NPCs are. Looks are the street pool (StreetLooks): the
-- k-th walker wears the k-th look, round again past the pool, none of them the house's. A few walkers (Kit.ClubLife.
-- ClubberStreetShare of them, by index) are the night's experienced clubbers: they wear ClubberLookData's looks and
-- take bodies only between dusk and dawn (NightCount's night on SkySync's clock); at dawn one keeps its body
-- until it streams out of view, then walks on as a position until the next night.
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
-- The house's leaving guests (StreetGuests): Life hands a guest's body over once its car has opened at the street
-- floor. Each pass takes the handed bodies into the folder; each walks out of the hall between its doors to the start of
-- the route nearest them (StreetRoute.exit) and on along it as a pedestrian does, and is removed (and counted out) once
-- no player is within the out radius, or once something else removed it.
--
-- Each pass and each body's walk runs in a pcall: one that errors is warned about and the rest go on. Destroying this
-- script removes the folder and every body.
-- Mirror of studio/streets/Streets.server.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local DalbitBuild = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(DalbitBuild:WaitForChild("Kit"))
local DistrictPlan = require(ServerStorage:WaitForChild("DalbitContext"):WaitForChild("DistrictPlan"))
local DalbitNpcs = ServerScriptService:WaitForChild("DalbitNpcs")
local NpcBody = require(DalbitNpcs:WaitForChild("NpcBody"))
local NpcWalk = require(DalbitNpcs:WaitForChild("NpcWalk"))
local Clubbers = require(DalbitNpcs:WaitForChild("Clubbers"))
local StreetSignal = require(script.Parent:WaitForChild("StreetSignal"))
local StreetRoute = require(script.Parent:WaitForChild("StreetRoute"))
local StreetStream = require(script.Parent:WaitForChild("StreetStream"))
local StreetLooks = require(script.Parent:WaitForChild("StreetLooks"))
local StreetGuests = require(script.Parent:WaitForChild("StreetGuests"))

local S = Kit.Streets
local SIGNALS, SPEED = DistrictPlan.SIGNALS, DistrictPlan.WALK.speed

local alive = true
local rng = Random.new()

local old = workspace:FindFirstChild(S.Folder)
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = S.Folder
folder.Parent = workspace

-- the house's body and walk values, at the plan's walking pace (its crossings are timed at it)
local cfg = table.clone(Kit.Npc)
cfg.WalkSpeed = SPEED
cfg.FloorExclude = { folder }

-- a street walk's NpcWalk.walkTo opts: with manners or without (manners), or as before brief 24 (legacy) while the
-- A/B knob Kit.Streets.MannersOff is true on the NPCs' stats folder (ServerStorage.<Kit.Npc.StatsFolder>, Life's),
-- read at each walk
local function walkOpts(manners: boolean)
	local stats = ServerStorage:FindFirstChild(Kit.Npc.StatsFolder)
	if stats and stats:GetAttribute(S.MannersOff) == true then
		return { legacy = true }
	end
	return { manners = manners }
end

local routes = StreetRoute.build(DistrictPlan, S)
local walkers = {}
for i, r in routes do
	for _, w in StreetRoute.spread(r, DistrictPlan.WALK.per_route, i) do
		table.insert(walkers, { w = w, gen = 0 })
	end
end
local exitDoor, exitRoute = StreetRoute.exit(DistrictPlan, S)
local keepers = {}
for kind, k in DistrictPlan.KEEPERS do
	local look = StreetLooks.SHOPKEEPERS[kind]
	if look then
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
local guests = {} -- the house's leaving guests on the street: walker records with a body from the start
-- the k-th walker wears the k-th look, round again past the pool: walkers are listed route by route, so every look is
-- worn once before any twice and a look worn again is on a later route, never twice on one (while a route has no more
-- walkers than there are looks, which is warned)
local looks = StreetLooks.PEDESTRIANS
if #looks < DistrictPlan.WALK.per_route then
	warn(string.format("Streets: %d looks for %d walkers a route; a route has twins", #looks, DistrictPlan.WALK.per_route))
end
for k, wk in walkers do
	wk.name = "Pedestrian" .. k
	wk.look = looks[(k - 1) % #looks + 1]
end

-- the night's clubbers (brief 18 item 25): the walkers Clubbers.isClubber picks at Kit.ClubLife.ClubberStreetShare
-- (an even spread over the routes) wear ClubberLookData's looks (ServerScriptService.DalbitClub, built by
-- ClubLooks.build), round again past the pool, and take bodies only at night (the sky's night: NightCount's rule on
-- the shared clock, ReplicatedStorage.SkySync); none where the looks are absent
local clubberLooks, clubberBuild = {}, nil
local club = ServerScriptService:FindFirstChild("DalbitClub")
local clubberData = club and club:FindFirstChild("ClubberLookData")
local clubLooks = club and club:FindFirstChild("ClubLooks")
if clubberData and clubLooks then
	local ok, data = pcall(require, clubberData)
	local okBuild, built = pcall(require, clubLooks)
	if ok and okBuild then
		clubberLooks, clubberBuild = data.LOOKS, built.build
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
-- the sky's own night rule (ReplicatedStorage.DalbitSky.NightCount, b2's), found on first use; nil where it is absent,
-- and then it is never night
local nightCount, nightCountLooked = nil, false
local function nightRule()
	if not nightCountLooked then
		local sky = ReplicatedStorage:FindFirstChild("DalbitSky")
		local module = sky and sky:FindFirstChild("NightCount")
		if module then
			nightCountLooked = true
			local ok, m = pcall(require, module)
			nightCount = if ok then m else nil
		end
	end
	return nightCount
end
-- whether it is the sky's night now (Clubbers.nightLeft); false with no sky running
local function isNight(): boolean
	local sync = ReplicatedStorage:FindFirstChild("SkySync")
	return sync ~= nil
		and Clubbers.nightLeft(nightRule(), sync:GetAttributes(), workspace:GetServerTimeNow(), Kit.Atmosphere) ~= nil
end

local function worldOf(p: { number }): Vector3
	local x, y, z = StreetRoute.world(DistrictPlan, p)
	return Vector3.new(x, y, z)
end

local function pointOf(wk): Vector3
	return worldOf(StreetRoute.at(routes[wk.w.route], wk.w))
end

-- turn a body where it stands to face a point, smoothly (its facing AlignOrientation, AutoRotate off) until faceDone
local function face(npc, toward: Vector3)
	local feet = npc.root.Position - Vector3.new(0, NpcBody.rootHeight(npc), 0)
	local d = Vector3.new(toward.X - feet.X, 0, toward.Z - feet.Z)
	if d.Magnitude > 1e-3 then
		npc.humanoid.AutoRotate = false
		npc.align.CFrame = NpcBody.facing(feet, toward).Rotation
		npc.align.Enabled = true
	end
end

local function faceDone(npc)
	npc.align.Enabled = false
	npc.humanoid.AutoRotate = true
end

-- ---------------------------------------------------------------- a body's walk
-- each piece's path (StreetRoute.kept by route, leg and piece; NpcWalk.waypoints from the piece's start on the leg to
-- its end, nil when there is none): the routes are fixed, so a leg walked from its start walks the same pieces each
-- time and every body there follows the one path, planning afresh only when it is blocked (walkTo's re-plan). Kept
-- paths are found here at runtime, on a piece's first walk, never saved or precomputed, so the navmesh they are planned
-- on has every static prop in it. A piece whose walk gave up is found again next time.
local pieces = {}

-- the crossings' lanes (StreetRoute.lanes, Kit.Streets.LaneStep apart) and their holders: a crossing's key (its two
-- ends) -> lanes, and -> lane index -> { wk, gen, lane }. A body takes a lane on its way to a crossing's curb and keeps
-- it across; the lane is free again once its holder's body is gone (gen) or the holder has let it go (wk.lane). Every
-- lane keeps the path agent's radius plus a bollard's inside the crosswalk's edges, where the plan's bollards stand
local lanesOf, held = {}, {}
local laneMargin = cfg.AgentRadius + DistrictPlan.GROUND.D.bollard.r

local function crossingKey(leg): string
	return string.format("%g,%g>%g,%g", leg.a[1], leg.a[2], leg.b[1], leg.b[2])
end

-- take a free lane of crossing leg cross for wk (the rightmost free one), as wk.lane = { key, i, off }
local function takeLane(wk, gen, cross)
	local key = crossingKey(cross)
	local lanes = lanesOf[key]
	if not lanes then
		lanes = StreetRoute.lanes(cross, S.LaneStep, laneMargin)
		lanesOf[key] = lanes
	end
	local row = held[key]
	if not row then
		row = {}
		held[key] = row
	end
	local i = StreetRoute.lane(function(i)
		local h = row[i]
		return h == nil or h.wk.gen ~= h.gen or h.wk.lane ~= h.lane
	end, #lanes)
	local lane = { key = key, i = i, off = lanes[i] }
	row[i] = { wk = wk, gen = gen, lane = lane }
	wk.lane = lane
	return lane
end

-- wk's lane on crossing leg leg: its offset and its index (StreetRoute.CENTRE after a reset there), or 0 and nil when
-- it holds none there
local function laneOn(wk, leg): (number, number?)
	local lane = wk.lane
	if lane and leg.crossing and lane.key == crossingKey(leg) then
		return lane.off, lane.i
	end
	return 0, nil
end

local function walkBody(wk, gen)
	local npc = wk.npc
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
			local lane = if holds then wk.lane else takeLane(wk, gen, leg)
			face(npc, worldOf(StreetRoute.shift(leg, leg.b, lane.off)))
			while live() and StreetSignal.waitFor(SIGNALS, S.WalkPhase, workspace:GetServerTimeNow(), leg.len, SPEED) > 0 do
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
			local key = if laneIndex then k .. "@" .. laneIndex else k
			if not through then
				-- to the curb: its own spot there, the start of its lane across
				local lane = takeLane(wk, gen, nextLeg)
				endAt = StreetRoute.shift(nextLeg, nextLeg.a, lane.off)
				key = k .. "@" .. lane.i
			end
			local goal = worldOf(endAt)
			local here = npc.root.Position
			local points = nil
			if fromStart and Vector3.new(here.X - start.X, 0, here.Z - start.Z).Magnitude <= cfg.WaypointSpacing then
				points = StreetRoute.kept(pieces, w, key, function()
					return NpcWalk.waypoints(cfg, start, goal)
				end)
			end
			-- a piece in a crossing's lane, or to its spot at a curb, walks without manners (NpcWalk.walkTo's opts): the
			-- lanes are the street's own keep-right (StreetRoute.lanes, the right-hand halves), and a curb spot is exact
			local exact = laneIndex ~= nil or not through
			local ok, arrived, why = pcall(NpcWalk.walkTo, npc, goal, if through then cfg.WaypointLookahead else S.Reach,
				through, points, live, StreetRoute.direct(leg, cfg), walkOpts(not exact))
			if not ok then
				arrived, why = false, tostring(arrived)
			end
			if not live() then
				-- the body was dropped (streamed out) or removed: its walk halts at once (keep is live), and only a walk
				-- that gave up before the drop warns, telling where
				if not arrived and why ~= nil and why ~= "Halted" then
					local stood = npc.root.Position
					warn(string.format(
						"Streets: %s gave up on its way as its body went: %s (plan from %.1f, %.1f to %.1f, %.1f; stood at %.1f, %.1f)",
						wk.name, tostring(why), start.X, -start.Z, endAt[1], endAt[2], stood.X, -stood.Z))
				end
				return
			end
			if not arrived then
				if points then
					StreetRoute.forget(pieces, w, key)
				end
				-- the crossing whose lane the piece was in: the next one on the way to its curb, else this one across (none
				-- once the body is on its centre line)
				local cross = if not through
					then crossingKey(nextLeg)
					elseif laneIndex and laneIndex ~= StreetRoute.CENTRE then crossingKey(leg)
					else nil
				local at, centre = StreetRoute.giveUp(route, w, d, cross)
				local stood = npc.root.Position
				warn(string.format(
					"Streets: %s set onto its way: %s (plan from %.1f, %.1f to %.1f, %.1f; stood at %.1f, %.1f)",
					wk.name, tostring(why), start.X, -start.Z, endAt[1], endAt[2], stood.X, -stood.Z))
				NpcWalk.setOnto(npc, worldOf(at))
				if centre then
					wk.lane, off, laneIndex = centre, centre.off, centre.i
				end
			end
			w.s = d
		end
		if live() then
			if select(2, laneOn(wk, leg)) then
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
local function pick(weights)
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
	return next(weights)
end

local function keeperWork(kp, gen)
	local npc = kp.npc
	local work = S.KeeperWork
	local tracks = NpcBody.loadSet(npc, work.anims, Enum.AnimationPriority.Action, true)
	while alive and kp.gen == gen and npc.model.Parent do
		local name = pick(work.weights)
		NpcBody.setAction(npc, tracks[name])
		NpcBody.animate(npc)
		task.wait(rng:NextNumber(work.gap[1], work.gap[2]))
	end
end

local function giveKeeper(kp)
	kp.spawning = true
	local gen = kp.gen
	task.spawn(function()
		local npc, err = NpcBody.spawn(kp.look, StreetLooks.build, cfg)
		kp.spawning = false
		if not npc then
			warn("Streets: shopkeeper " .. kp.name .. " has no body: " .. tostring(err))
			kp.failed = true
			return
		end
		if not alive or kp.gen ~= gen or not kp.wanted then
			npc.model:Destroy()
			return
		end
		npc.model.Name = kp.name
		CollectionService:AddTag(npc.model, Kit.Npc.Tag)
		local feet = worldOf(kp.at)
		local ok, enterErr = pcall(NpcBody.enter, npc, NpcBody.facing(feet, worldOf(kp.faces)), folder)
		if not ok then
			warn("Streets: shopkeeper " .. kp.name .. " could not enter: " .. tostring(enterErr))
			npc.model:Destroy()
			return
		end
		NpcBody.hold(npc, true)
		kp.npc = npc
		task.spawn(function()
			local worked, workErr = pcall(keeperWork, kp, gen)
			if not worked then
				warn("Streets: shopkeeper " .. kp.name .. ": " .. tostring(workErr))
			end
		end)
	end)
end

local function streamKeepers(players, inRadius: number)
	local points, bodied = {}, {}
	for k, kp in keepers do
		if kp.npc and not kp.npc.model.Parent then
			kp.gen += 1
			kp.npc = nil
		end
		local p = worldOf(kp.at)
		points[k] = { p.X, p.Y, p.Z }
		if kp.npc or kp.spawning then
			bodied[k] = true
		end
	end
	local want = StreetStream.want(points, players, bodied, inRadius, inRadius + S.OutMargin)
	for k, kp in keepers do
		kp.wanted = want[k] == true
		if kp.wanted and not kp.npc and not kp.spawning and not kp.failed then
			giveKeeper(kp)
		elseif not kp.wanted and kp.npc then
			kp.gen += 1
			kp.npc.model:Destroy()
			kp.npc = nil
		end
	end
end

-- ---------------------------------------------------------------- the house's leaving guests
-- a handed-over guest: out of the hall between its doors, to its route's start, then along the route, walking through
-- both (a pedestrian's piece ends) but a crossing's curb
local function walkGuest(wk, gen)
	local npc = wk.npc
	local first = routes[wk.w.route].legs[1]
	for _, p in { exitDoor, first.a } do
		local goal = worldOf(p)
		local through = not (p == first.a and first.crossing)
		local reach = if through then cfg.WaypointLookahead else S.Reach
		-- the first path after the car's move down may find no navmesh yet (it rebuilds round the moved car): no path
		-- is tried again until StuckTime has passed
		local since = os.clock()
		-- the walk halts the moment its body is dropped (streamed out with no player near) or the walker is replaced
		local function live(): boolean
			return alive and wk.gen == gen and npc.model.Parent ~= nil
		end
		local ok, arrived, why
		repeat
			ok, arrived, why = pcall(NpcWalk.walkTo, npc, goal, reach, through, nil, live, nil, walkOpts(true))
			if not ok then
				arrived, why = false, tostring(arrived)
			end
			if not live() then
				if not arrived and why ~= nil and why ~= "Halted" then
					local stood = npc.root.Position
					warn(string.format("Streets: guest %s gave up on its way out as its body went: %s (plan to %.1f, %.1f; "
						.. "stood at %.1f, %.1f)", wk.name, tostring(why), p[1], p[2], stood.X, -stood.Z))
				end
				return
			end
			local retry = not arrived and why == "NoPath" and os.clock() - since < cfg.StuckTime
			if retry then
				task.wait(S.Tick)
			end
		until not retry
		if not arrived then
			local stood = npc.root.Position
			warn(string.format("Streets: guest %s set onto its way out: %s (plan to %.1f, %.1f; stood at %.1f, %.1f)",
				wk.name, tostring(why), p[1], p[2], stood.X, -stood.Z))
			NpcWalk.setOnto(npc, goal)
		end
	end
	walkBody(wk, gen)
end

local function takeGuests()
	while #StreetGuests.pending > 0 do
		local npc = table.remove(StreetGuests.pending, 1)
		if npc.model.Parent then
			-- walked and counted as a pedestrian from here on
			npc.cfg, npc.group = cfg, "street"
			npc.model.Parent = folder
			local wk = { name = npc.model.Name, npc = npc, gen = 0, w = { route = exitRoute, leg = 1, s = 0 } }
			table.insert(guests, wk)
			task.spawn(function()
				local ok, err = pcall(walkGuest, wk, 0)
				if not ok then
					warn("Streets: guest " .. wk.name .. ": " .. tostring(err))
				end
			end)
		else
			StreetGuests.count -= 1
		end
	end
end

-- guests no player is near (the pedestrians' out radius), or that something else removed, are removed and counted out
local function dropGuests(players, inRadius: number)
	local points, all = {}, {}
	for k, wk in guests do
		local p = wk.npc.root.Position
		points[k] = { p.X, p.Y, p.Z }
		all[k] = true
	end
	local want = StreetStream.want(points, players, all, inRadius, inRadius + S.OutMargin)
	for k = #guests, 1, -1 do
		local wk = guests[k]
		if not want[k] or not wk.npc.model.Parent then
			wk.gen += 1
			wk.npc.model:Destroy()
			table.remove(guests, k)
			StreetGuests.count -= 1
		end
	end
end

-- ---------------------------------------------------------------- bodies in and out
-- remove the body; the walker carries on from the point of its leg nearest where the body stood
local function dropBody(wk)
	wk.gen += 1
	local npc = wk.npc
	wk.npc = nil
	if not npc then
		return
	end
	local leg = routes[wk.w.route].legs[wk.w.leg]
	local p = npc.root.Position
	local x, y = p.X, -p.Z -- plan x and y (StreetRoute.world's inverse)
	local along = ((x - leg.a[1]) * (leg.b[1] - leg.a[1]) + (y - leg.a[2]) * (leg.b[2] - leg.a[2])) / leg.len
	wk.w.s = math.clamp(along, 0, leg.len)
	npc.model:Destroy()
end

local function giveBody(wk)
	wk.spawning = true
	local gen = wk.gen
	task.spawn(function()
		local npc, err = NpcBody.spawn(wk.look, wk.build or StreetLooks.build, cfg)
		wk.spawning = false
		if not npc then
			-- not tried again: one warning, and this walker stays a position
			warn("Streets: " .. wk.name .. " has no body: " .. tostring(err))
			wk.failed = true
			return
		end
		if not alive or wk.gen ~= gen or not wk.wanted then
			npc.model:Destroy()
			return
		end
		local leg = routes[wk.w.route].legs[wk.w.leg]
		local p = pointOf(wk)
		local feet = NpcWalk.floorUnder(p, S.SpawnProbe, cfg) or p
		npc.model.Name = wk.name
		npc.group = "street"
		CollectionService:AddTag(npc.model, Kit.Npc.Tag)
		local toward = worldOf(leg.b)
		local cf = if (Vector3.new(toward.X, feet.Y, toward.Z) - feet).Magnitude > 1e-3
			then NpcBody.facing(feet, toward)
			else CFrame.new(feet)
		local ok, enterErr = pcall(NpcBody.enter, npc, cf, folder)
		if not ok then
			warn("Streets: " .. wk.name .. " could not enter: " .. tostring(enterErr))
			npc.model:Destroy()
			return
		end
		wk.npc = npc
		task.spawn(function()
			local walked, walkErr = pcall(walkBody, wk, gen)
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
	local points, bodied = {}, {}
	for k, wk in walkers do
		if wk.npc and not wk.npc.model.Parent then
			-- removed by something else (a fall, a swap): its walker carries on as a position
			dropBody(wk)
		end
		local p = if wk.npc then wk.npc.root.Position else pointOf(wk)
		points[k] = { p.X, p.Y, p.Z }
		if wk.npc or wk.spawning then
			bodied[k] = true
		end
	end
	local players = {}
	for _, root in NpcWalk.playerRoots() do
		local p = root.Position
		table.insert(players, { p.X, p.Y, p.Z })
	end
	local inRadius = S.StreamRadius + S.InMargin
	dropGuests(players, inRadius)
	streamKeepers(players, inRadius)
	local want = StreetStream.want(points, players, bodied, inRadius, inRadius + S.OutMargin)
	local night = isNight()
	for k, wk in walkers do
		wk.wanted = want[k] == true
		-- a night walker gains a body only at night; one it has at dawn it keeps till the stream lets it go (out of view)
		if wk.wanted and not wk.npc and not wk.spawning and not wk.failed and (night or not wk.night) then
			giveBody(wk)
		elseif not wk.wanted and wk.npc then
			dropBody(wk)
		end
	end
end

script.Destroying:Connect(function()
	alive = false
	StreetGuests.ready = false
	folder:Destroy()
	table.clear(StreetGuests.pending)
	StreetGuests.count = 0
end)
StreetGuests.ready = true

-- ---------------------------------------------------------------- the pass
local last = workspace:GetServerTimeNow()
local nextStream = 0
while alive do
	local ok, err = pcall(function()
		local now = workspace:GetServerTimeNow()
		local from = last
		last = now
		takeGuests()
		for _, wk in walkers do
			if not wk.npc then
				StreetRoute.advance(routes[wk.w.route], wk.w, from, now - from, SIGNALS, S, SPEED)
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
