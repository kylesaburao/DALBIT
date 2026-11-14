--!strict
-- A street body's walk (phase 5o; brief 15 §1, item 5 of §1a and §1d; docs/detail-notes/5o-peds/README.md), for the
-- Streets script's pedestrians and the leaving guests that walk on as pedestrians. A body walks its legs in SegmentStep
-- pieces with NpcWalk.walkTo, on each piece's kept path (planned once, on the piece's first walk from its leg's start,
-- for every body after), each piece's end walked through (NpcWalk.walkTo's through) but a crossing's curb: there it
-- stops on a spot of its own, the start of a lane across that no other body holds (StreetRoute.lanes,
-- Kit.Streets.LaneStep apart across the crosswalk and the path agent's radius plus a bollard's inside its edges, the
-- rightmost free one), turns to face across and waits (StreetSignal.waitFor), turning smoothly with its facing
-- AlignOrientation, and crosses in its lane. The pieces walk with NpcWalk's manners (keep right, the wall buffer, giving
-- way), but those in a crossing's lane or to a curb spot, which walk without them (the lanes are the street's own
-- keep-right, and a curb spot is exact). On a direct leg (StreetRoute.direct: the plan gives it the path agent's and a
-- body's room each side) a piece that finds no path is walked straight to its end instead (NpcWalk.walkTo's direct,
-- counted as direct_street), so a gap in the navmesh on a clear deck or bridge costs no reset. A piece that gives up (no
-- path off a direct leg, or stuck) is the one reset: the body is set onto the piece's end on its leg's centre line
-- (StreetRoute.giveUp), the reason and the plan points warned (the piece's start and end and where the body stood); a
-- body that gave up in a lane walks the rest of that crossing on the centre line, so a bad lane spot costs one reset,
-- not one per piece. A walk that gives up just as its body is dropped (streamed out) is warned too, with the same
-- points. While the A/B knob Kit.Streets.MannersOff is true on the NPCs' stats folder, every street walk walks as
-- before brief 24 (StreetState.walkOpts). In rain (StreetUmbrellas) each piece's walking speed is StreetUmbrellas'
-- pace, and a walker at the end of a piece of its walk (not at or across a crossing) sometimes stops to watch the
-- playing busker (StreetPerformers' watch), facing it. A low sky car's order (Walker.dodge, the Streets script's
-- StreetDodgePass) is obeyed wherever the body is, walking, waiting at a curb or watching: it steps to the order's
-- point, stands there while the order stands and Kit.Streets.SkyCarDodge.AsideHold more, then walks the halted piece
-- again from where it stands (a curb waiter faces across again). A walking body's waypoint round a still sky car
-- (Walker.around) is walked through without stopping (stepAround), then the halted piece again. Sky-car (brief 69)
-- maintains this handling until the streets have an owner.
--
--   StreetWalk.new(st) -> Walk     -- the walk for the Streets script's state st (StreetState), which owns the object
--     .body(wk, gen)               -- walk wk's body along its route until it is gone (st.alive false, wk.gen past
--                                  -- gen, or its model removed)
-- State: the object owns the kept paths (StreetRoute.Pieces) and the crossings' lanes and their holders; nothing else
-- reads or writes them.
-- ModuleScript at ServerScriptService.DalbitStreets.StreetWalk. Mirror of studio/streets/StreetWalk.luau in the project
-- folder.
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local N = require("./StreetNames")
local StreetSignal = require("./StreetSignal")
local StreetRoute = require("./StreetRoute")
local StreetState = require("./StreetState")
-- other systems' modules, found at run time by StreetNames' names and typed from their static paths
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
type NpcBodyApi = typeof(require(ServerScriptService.DalbitNpcs.NpcBody))
type NpcWalkApi = typeof(require(ServerScriptService.DalbitNpcs.NpcWalk))
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi
local DalbitNpcs = ServerScriptService:WaitForChild(N.Module.Npcs)
local NpcBody = require(DalbitNpcs:WaitForChild(N.Module.NpcBody)) :: NpcBodyApi
local NpcWalk = require(DalbitNpcs:WaitForChild(N.Module.NpcWalk)) :: NpcWalkApi

type Npc = StreetState.Npc
type Lane = StreetState.Lane
type Walker = StreetState.Walker
type Holder = StreetState.Holder
export type Walk = { body: (wk: Walker, gen: number) -> () }

local S = Kit.Streets
local DODGE = S.SkyCarDodge
local walkOpts = StreetState.walkOpts
-- a piece's kept-path key in a lane: its place in the leg's stops, this, then the lane's index
local LANE_KEY_SEP = N.Key.LaneSep

local StreetWalk = {}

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

local function crossingKey(leg: StreetRoute.Leg): string
	return string.format("%g,%g>%g,%g", leg.a[1], leg.a[2], leg.b[1], leg.b[2])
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

-- obey a low sky car's order (wk.dodge, set by StreetDodgePass) if there is one: step to its point with a plain MoveTo
-- (to the edge of the car's projected footprint, the point's room checked when it was ordered), stand there while the
-- order stands (following its point as the car moves on), then stand DODGE.AsideHold seconds more unless a new order
-- comes; true when it stepped aside
local function stepAside(wk: Walker, npc: Npc, live: () -> boolean): boolean
	local going = wk.dodge
	if going == nil then
		return false
	end
	faceDone(npc)
	npc.humanoid:MoveTo(going)
	while live() do
		local order = wk.dodge
		if order == nil then
			break
		end
		if (order - going).Magnitude > S.Reach then
			going = order
			npc.humanoid:MoveTo(order)
		end
		NpcBody.animate(npc)
		task.wait(S.Tick)
	end
	local done = os.clock() + DODGE.AsideHold
	while live() and wk.dodge == nil and os.clock() < done do
		NpcBody.animate(npc)
		task.wait(S.Tick)
	end
	return true
end

-- walk through waypoint w round a still sky car (wk.around, StreetDodge.around) without stopping: an exact, quiet walk
-- (NpcWalk.walkTo through, straight when no path is found), so one that fails costs no reset: the halted piece is
-- walked again from where the body stands
local function stepAround(npc: Npc, w: Vector3, keep: () -> boolean)
	local ok, err: any = pcall(NpcWalk.walkTo, npc, w, S.Reach, true, nil, keep, true, walkOpts(false, true))
	if not ok then
		warn("Streets: " .. npc.model.Name .. " could not walk round a sky car: " .. tostring(err))
	end
end

function StreetWalk.new(st: StreetState.State): Walk
	local cfg, routes, worldOf, performers, umbrellas = st.cfg, st.routes, st.worldOf, st.performers, st.umbrellas
	local SIGNALS, SPEED = st.plan.SIGNALS, st.plan.WALK.speed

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
	local laneMargin = cfg.AgentRadius + st.plan.GROUND.D.bollard.r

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

	local function walkBody(wk: Walker, gen: number)
		local npc = wk.npc
		if npc == nil then
			warn("Streets: " .. wk.name .. " has no body to walk")
			return
		end
		local route = routes[wk.w.route]
		local function live(): boolean
			return st.alive and wk.gen == gen and npc.model.Parent ~= nil
		end
		-- live with no sky car's order standing: a walk or a watch stops for one (stepAside)
		local function onWay(): boolean
			return live() and wk.dodge == nil
		end
		-- on its way with no waypoint round a still sky car to walk through but the one it last walked through (passed)
		local passed: Vector3? = nil
		local function onCourse(): boolean
			local w = wk.around
			return onWay() and (w == nil or (passed ~= nil and (w - passed).Magnitude <= S.Reach))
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
				local across = worldOf(StreetRoute.shift(leg, leg.b, lane.off))
				face(npc, across)
				while
					live()
					and StreetSignal.waitFor(SIGNALS, S.WalkPhase, workspace:GetServerTimeNow(), leg.len, SPEED) > 0
				do
					if stepAside(wk, npc, live) then
						face(npc, across)
					end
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
				local endAt =
					StreetRoute.shift(leg, StreetRoute.at(route, { route = w.route, leg = w.leg, s = d }), off)
				-- a piece's kept path is per lane where its ends are in one
				local key: string | number = if laneIndex ~= nil then k .. LANE_KEY_SEP .. laneIndex else k
				if not through then
					-- to the curb: its own spot there, the start of its lane across
					local lane = takeLane(wk, gen, nextLeg)
					endAt = StreetRoute.shift(nextLeg, nextLeg.a, lane.off)
					key = k .. LANE_KEY_SEP .. lane.i
				end
				local goal = worldOf(endAt)
				-- a piece in a crossing's lane, or to its spot at a curb, walks without manners (NpcWalk.walkTo's opts): the
				-- lanes are the street's own keep-right (StreetRoute.lanes, the right-hand halves), and a curb spot is exact
				local exact = laneIndex ~= nil or not through
				local points: any, ok: boolean, arrived: any, why: any = nil, false, false, nil
				-- the piece is walked again from where the body stands after each time a sky car's order halts it
				local halted = false
				repeat
					local here = npc.root.Position
					points = nil
					if
						fromStart
						and Vector3.new(here.X - start.X, 0, here.Z - start.Z).Magnitude <= cfg.WaypointSpacing
					then
						points = StreetRoute.kept(pieces, w, key, function()
							return NpcWalk.waypoints(cfg, start, goal)
						end)
					end
					local carries = wk.carries
					if carries ~= nil then
						-- a pedestrian in rain (a handed-over guest keeps its own pace)
						npc.humanoid.WalkSpeed = umbrellas:pace(SPEED, carries)
					end
					wk.heading = goal
					ok, arrived, why = pcall(
						NpcWalk.walkTo,
						npc,
						goal,
						if through then cfg.WaypointLookahead else S.Reach,
						through,
						points,
						onCourse,
						StreetRoute.direct(leg, cfg),
						walkOpts(not exact)
					)
					wk.heading = nil
					if not ok then
						arrived, why = false, tostring(arrived)
					end
					-- halted while the body lives: only a sky car halts a walk then (an order to step aside, or a waypoint
					-- round a still one)
					halted = not arrived and why == N.Why.Halted and live()
					local way = wk.around
					if halted and not stepAside(wk, npc, live) and way ~= nil then
						passed = way
						stepAround(npc, way, onWay)
					end
				until not halted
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
					watchBusker(npc, onWay)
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

	return { body = walkBody }
end

return table.freeze(StreetWalk)
