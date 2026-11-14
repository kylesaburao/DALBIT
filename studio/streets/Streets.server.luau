--!strict
-- The ground pedestrians (phase 5o; brief 15 §1, item 5 of §1a and §1d; docs/detail-notes/5o-peds/README.md): the
-- district's walkers on DistrictPlan's routes, crossing on the all-walk scramble, with R15 bodies only near players.
-- Routes, crossings, levels, the signal schedule and the walking speed are DistrictPlan's (WALK, SIGNALS, LEVELS, read
-- from ServerStorage.DalbitContext as they are); the street values are Kit.Streets'; bodies and walking are 6a's
-- (ServerScriptService.DalbitNpcs: NpcBody, NpcWalk) with Kit.Npc's values, so a pedestrian walks, steps round players
-- and is set onto its way only when truly stuck, as the house's NPCs are. This script is the wiring over its siblings:
--   StreetState     -- the run's state, set up at start: the folder, the routes and walkers with their looks (the street
--                   -- pool, and the night's clubbers), the shopkeepers and posts, the sky's night, the rain and the
--                   -- street life
--   StreetWalk      -- a body's walk along its route: pieces, kept paths, the crossings' lanes and the walk signal
--   StreetKeepers   -- the shopkeepers and the street life's posts, streamed in and out, and their work
--   StreetGuestWalk -- the house's leaving guests (StreetGuests): their step out, their way out, then on as pedestrians
--   StreetDodgePass -- every Tick, the street bodies' orders to step aside from a sky car low over them (StreetDodge's
--                   -- rule; brief 69 item 15, which sky-car maintains until the streets have an owner)
--
-- Every walker is a position on the server (StreetRoute's walker: a route, a leg and the studs along it), spread evenly
-- round its route at start, WALK.per_route a route. Every Tick the walkers without bodies move on (StreetRoute.advance:
-- waiting at a crossing's curb for the walk, starting only with the time to finish it). Every StreamTick the walkers
-- within the client's streaming radius (Kit.Streets.StreamRadius) plus InMargin of a player gain bodies, and
-- those past that plus OutMargin lose them (StreetStream.want), so a body is made where no client streams it yet and
-- appears the way the district does. A night clubber gains a body only between dusk and dawn; at dawn one keeps its
-- body until it streams out of view, then walks on as a position until the next night.
--
-- A body is built from its look (it yields while the catalogue loads; the walker moves on meanwhile), set on the
-- floor under the walker's point facing along its leg, tagged Kit.Npc.Tag, in Workspace.<Kit.Streets.Folder>, and then
-- walks (StreetWalk). A body that loses its place in the stream is removed, and one whose walk errors or that something
-- else removed is let go; either way its walker carries on from the point of its leg nearest where it stood. Bodies
-- here are counted in NpcWalk.stats as the "street" group. In rain at the street (StreetUmbrellas, every pass) the
-- walkers StreetRain.carries picks hold umbrellas and the rest hurry.
--
-- Each pass and each body's walk runs in a pcall: one that errors is warned about and the rest go on. Destroying this
-- script removes the folder and every body.
-- Mirror of studio/streets/Streets.server.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local N = require("./StreetNames")
local StreetRoute = require("./StreetRoute")
local StreetStream = require("./StreetStream")
local StreetLooks = require("./StreetLooks")
local StreetGuests = require("./StreetGuests")
local StreetState = require("./StreetState")
local StreetWalk = require("./StreetWalk")
local StreetKeepers = require("./StreetKeepers")
local StreetGuestWalk = require("./StreetGuestWalk")
local StreetDodgePass = require("./StreetDodgePass")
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

local S = Kit.Streets

local st = StreetState.new()
local cfg, folder, routes, walkers, worldOf, pointOf, nightLeft =
	st.cfg, st.folder, st.routes, st.walkers, st.worldOf, st.pointOf, st.nightLeft
local SIGNALS, SPEED, umbrellas = st.plan.SIGNALS, st.plan.WALK.speed, st.umbrellas
local walk = StreetWalk.new(st)
local walkBody = walk.body
local streamKeepers = StreetKeepers.new(st).stream
local guestWalk = StreetGuestWalk.new(st, walk)
local takeGuests, dropGuests = guestWalk.take, guestWalk.drop
local dodgePass = StreetDodgePass.new(st).pass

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
		if not st.alive or wk.gen ~= gen or wk.wanted ~= true then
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
	st.alive = false
	StreetGuests.reset(false)
	folder:Destroy()
end)
StreetGuests.reset(true)

-- ---------------------------------------------------------------- the pass
local last = workspace:GetServerTimeNow()
local nextStream = 0
while st.alive do
	local ok, err = pcall(function()
		local now = workspace:GetServerTimeNow()
		local from = last
		last = now
		takeGuests()
		dodgePass(now)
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
