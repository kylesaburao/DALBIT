--!strict
-- The house's leaving guests on the street (phase 5o; brief 14 §5), for the Streets script: Life hands a guest's body
-- over (StreetGuests) once its car has opened at the street floor. Each pass takes the handed bodies (StreetGuests.take)
-- into the folder; each first steps out of its car straight (its step out, StreetGuests.stepOut: no planned path passes
-- a lift doorway, which the navmesh's world-square voxels can close on a turned landing) when a body's box passes it
-- (NpcWalk.stepClear); then it walks out of the hall between its doors to the start of the route nearest them
-- (StreetRoute.exit) and on along it as a pedestrian does (StreetWalk), and is removed (and counted out,
-- StreetGuests.out) once no player is within the out radius, or once something else removed it. Where the street
-- floor's lift hall stands off the site (StreetRoute.hallRelease: the G elevator hall in GUST's ground hall, no street
-- route near it), each walks out of the hall's core door to its release point (Kit.Streets.HallRelease on the hall's
-- frame) and is removed there, counted out. A guest's walk that errors is warned.
--
--   StreetGuestWalk.new(st, walk) -> GuestWalk -- the leaving guests for the Streets script's state st (StreetState),
--                                    -- walked on as pedestrians by walk (StreetWalk); the script owns the object
--     .take()                        -- take the handed-over guests into st.guests and start each one's walk
--     .drop(players, inRadius)       -- remove and count out the guests no player (world { x, y, z }) is within
--                                    -- inRadius plus Kit.Streets.OutMargin of, and those something else removed
-- State: none of its own; the guests' records are st.guests.
-- ModuleScript at ServerScriptService.DalbitStreets.StreetGuestWalk. Mirror of studio/streets/StreetGuestWalk.luau in
-- the project folder.
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local N = require("./StreetNames")
local StreetStream = require("./StreetStream")
local StreetGuests = require("./StreetGuests")
local StreetState = require("./StreetState")
local StreetWalk = require("./StreetWalk")
-- other systems' modules, found at run time by StreetNames' names and typed from their static paths
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
type NpcBodyApi = typeof(require(ServerScriptService.DalbitNpcs.NpcBody))
type NpcWalkApi = typeof(require(ServerScriptService.DalbitNpcs.NpcWalk))
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi
local DalbitNpcs = ServerScriptService:WaitForChild(N.Module.Npcs)
local NpcBody = require(DalbitNpcs:WaitForChild(N.Module.NpcBody)) :: NpcBodyApi
local NpcWalk = require(DalbitNpcs:WaitForChild(N.Module.NpcWalk)) :: NpcWalkApi

type Npc = StreetState.Npc
type Walker = StreetState.Walker

-- a way out's goal (world), its plan point (for the warnings: the hall's plate terms for a release point) and whether
-- it is walked through (a pedestrian's piece end) or reached (a crossing's curb, a release point)
type Way = { goal: Vector3, plan: { number }, through: boolean }
export type GuestWalk = { take: () -> (), drop: (players: { { number } }, inRadius: number) -> () }

local S = Kit.Streets
local walkOpts = StreetState.walkOpts

local StreetGuestWalk = {}

function StreetGuestWalk.new(st: StreetState.State, walk: StreetWalk.Walk): GuestWalk
	local cfg, routes, folder, guests, worldOf = st.cfg, st.routes, st.folder, st.guests, st.worldOf
	local exitDoor, exitRoute, release, releaseAt = st.exitDoor, st.exitRoute, st.release, st.releaseAt
	local walkBody = walk.body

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
			return st.alive and wk.gen == gen and npc.model.Parent ~= nil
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
				return st.alive and wk.gen == gen and npc.model.Parent ~= nil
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
				local wk: Walker =
					{ name = npc.model.Name, npc = npc, gen = 0, w = { route = exitRoute, leg = 1, s = 0 } }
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

	return { take = takeGuests, drop = dropGuests }
end

return table.freeze(StreetGuestWalk)
