-- The ground pedestrians (phase 5o; brief 15 §1, item 5 of §1a and §1d; docs/detail-notes/5o-peds/README.md): the
-- district's walkers on DistrictPlan's routes, crossing on the all-walk scramble, with R15 bodies only near players.
-- Routes, crossings, levels, the signal schedule and the walking speed are DistrictPlan's (WALK, SIGNALS, LEVELS, read
-- from ServerStorage.DalbitContext as they are); the street values are Kit.Streets'; bodies and walking are 6a's
-- (ServerScriptService.DalbitNpcs: NpcBody, NpcWalk) with Kit.Npc's values, so a pedestrian walks, steps round players
-- and is set onto its way only when truly stuck, as the house's NPCs are. Looks are the street pool (StreetLooks): the
-- k-th walker wears the k-th look, none of them the house's.
--
-- Every walker is a position on the server (StreetRoute's walker: a route, a leg and the studs along it), spread evenly
-- round its route at start, WALK.per_route a route. Every Tick the walkers without bodies move on (StreetRoute.advance:
-- waiting at a crossing's curb for the walk, starting only with the time to finish it). Every StreamTick the walkers
-- within the client's streaming radius (workspace.StreamingTargetRadius) plus InMargin of a player gain bodies, and
-- those past that plus OutMargin lose them (StreetStream.want), so a body is made where no client streams it yet and
-- appears the way the district does.
--
-- A body is built from its look (it yields while the catalogue loads; the walker moves on meanwhile), set on the
-- floor under the walker's point facing along its leg, tagged Kit.Npc.Tag, in Workspace.<Kit.Streets.Folder>. It then
-- walks its legs in SegmentStep pieces with NpcWalk.walkTo; at a crossing's curb it turns to face across and waits
-- (StreetSignal.waitFor), turning smoothly with its facing AlignOrientation. A piece that gives up (no path, or stuck) is the one reset: the body is set onto the piece's
-- end, the reason warned. A body that loses its place in the stream is removed, and one whose walk errors or that
-- something else removed is let go; either way its walker carries on from the point of its leg nearest where it stood.
--
-- Each pass and each body's walk runs in a pcall: one that errors is warned about and the rest go on. Destroying this
-- script removes the folder and every body.
-- Mirror of studio/streets/Streets.server.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local DalbitBuild = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(DalbitBuild:WaitForChild("Kit"))
local Plan = require(DalbitBuild:WaitForChild("Plan"))
local DistrictPlan = require(ServerStorage:WaitForChild("DalbitContext"):WaitForChild("DistrictPlan"))
local DalbitNpcs = ServerScriptService:WaitForChild("DalbitNpcs")
local NpcBody = require(DalbitNpcs:WaitForChild("NpcBody"))
local NpcWalk = require(DalbitNpcs:WaitForChild("NpcWalk"))
local StreetSignal = require(script.Parent:WaitForChild("StreetSignal"))
local StreetRoute = require(script.Parent:WaitForChild("StreetRoute"))
local StreetStream = require(script.Parent:WaitForChild("StreetStream"))
local StreetLooks = require(script.Parent:WaitForChild("StreetLooks"))

local S = Kit.Streets
local SIGNALS, SPEED = DistrictPlan.SIGNALS, DistrictPlan.WALK.speed

local alive = true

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
cfg.AgentHeight = Plan.AVATAR_H
cfg.FloorExclude = { folder }

local routes = StreetRoute.build(DistrictPlan, S)
local walkers = {}
for i, r in routes do
	for _, w in StreetRoute.spread(r, DistrictPlan.WALK.per_route, i) do
		table.insert(walkers, { w = w, gen = 0 })
	end
end
local looks = StreetLooks.PEDESTRIANS
if #looks < #walkers then
	warn(string.format("Streets: %d looks for %d walkers; some walkers share a look", #looks, #walkers))
end
for k, wk in walkers do
	wk.name = "Pedestrian" .. k
	wk.look = looks[(k - 1) % #looks + 1]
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
			-- at the curb: face across and wait for the walk, with the time to finish
			face(npc, worldOf(leg.b))
			while live() and StreetSignal.waitFor(SIGNALS, S.WalkPhase, workspace:GetServerTimeNow(), leg.len, SPEED) > 0 do
				NpcBody.animate(npc)
				task.wait(S.Tick)
			end
			faceDone(npc)
		end
		for _, d in StreetRoute.stops(leg, w.s, S.SegmentStep) do
			if not live() then
				return
			end
			local goal = worldOf(StreetRoute.at(route, { route = w.route, leg = w.leg, s = d }))
			local ok, arrived, why = pcall(NpcWalk.walkTo, npc, goal, S.Reach)
			if not live() then
				return
			end
			if not ok then
				arrived, why = false, tostring(arrived)
			end
			if not arrived then
				warn("Streets: " .. wk.name .. " set onto its way: " .. tostring(why))
				NpcWalk.setOnto(npc, goal)
			end
			w.s = d
		end
		if live() then
			w.leg = w.leg % #route.legs + 1
			w.s = 0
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
		local npc, err = NpcBody.spawn(wk.look, StreetLooks.build, cfg)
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
	local inRadius = workspace.StreamingTargetRadius + S.InMargin
	local want = StreetStream.want(points, players, bodied, inRadius, inRadius + S.OutMargin)
	for k, wk in walkers do
		wk.wanted = want[k] == true
		if wk.wanted and not wk.npc and not wk.spawning and not wk.failed then
			giveBody(wk)
		elseif not wk.wanted and wk.npc then
			dropBody(wk)
		end
	end
end

script.Destroying:Connect(function()
	alive = false
	folder:Destroy()
end)

-- ---------------------------------------------------------------- the pass
local last = workspace:GetServerTimeNow()
local nextStream = 0
while alive do
	local ok, err = pcall(function()
		local now = workspace:GetServerTimeNow()
		local from = last
		last = now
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
