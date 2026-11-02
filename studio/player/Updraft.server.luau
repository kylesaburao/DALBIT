--!strict
-- The updraft (brief 30, README section 32), on the server. It publishes the fall edges and Kit.Updraft for the
-- clients, announces every carry's gust, and keeps the net.
--   Publish: ReplicatedStorage.DalbitPlayer.UpdraftConfig (Kit.Updraft.Config), a Configuration with NetBottom (the
--   highest head the street reaches, DistrictPlan GROUND_Z + REACH, which the net keeps a body's feet over) and one
--   child Configuration per edge (UpdraftRules.edges from Plan, Kit.Detail and SkyGardenPlan), its LiveAttribute true
--   while its owner (Kit.Updraft.OwnerBuilding or OwnerSkyGarden, a path under Workspace) is built, checked every
--   Scan, and a child Configuration per piece. The clients read Kit.Updraft from their own Kit.
--   Gusts: the server alone announces them, through UpdraftRules.announce (one per carry): the character's
--   KindAttribute and GustAttribute (the server's time), from which every client plays the sound and the streaks.
--   Every Scan each player's root is placed among the zones (UpdraftRules.zoneOf, as the client does) and a root that
--   enters one is announced; the server's own set-downs announce theirs. A client that sets itself down directly
--   (usually before any scan sees it in the net) fires the RemoteEvent Kit.Updraft.GustRequest under the
--   Configuration. The request is trusted for nothing: it passes DalbitShared.Limiter (act GustRequest, gap
--   GustRequestGap, per player, forgotten when the player leaves) and only marks the player's record; a later scan
--   plays its Direct gust only when a scan saw the root out past a live guard (UpdraftRules.pastGuard) no earlier than
--   SetDownWindow before the request and a scan sees it on a set-down row (UpdraftRules.atRow), both within NetLatency
--   of the request (UpdraftRules.settle). Every announcement spends the record, so one set-down plays one gust. A refused request
--   is warned once per reason (DalbitShared.SayOnce).
--   The net: a root still in the net NetGrace after it got there (NetLatency for one too far for a gust: Direct),
--   which its client would have lifted out by then, and NetLatency past the end of its gust's carry (never while
--   its client may still carry it), is set down by the server at its set-down point, standing and facing in, with a
--   Direct gust. A scan that errors is warned once per message and the next scan runs; a set-down whose streaming
--   request fails is warned once per message (the body is set down all the same).
-- Connections: the GustRequest's OnServerEvent and PlayerRemoving last the script's lifetime (the published
-- Configuration never changes).
-- Script (RunContext Legacy) at ServerScriptService.DalbitPlayer.Updraft. Mirror of studio/player/Updraft.server.luau
-- in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- the modules' types from their static paths; the runtime requires below wait for them by name (DalbitShared's
-- Limiter and SayOnce, required by their static paths, keep their own types)
type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type SkyGardenPlanT = typeof(require(ServerStorage.DalbitContext.SkyGardenPlan))
type DistrictPlanT = typeof(require(ServerStorage.DalbitContext.DistrictPlan))
type PlayerNamesT = typeof(require(ReplicatedStorage.DalbitPlayer.PlayerNames))
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
type UpdraftNamesT = typeof(require(ReplicatedStorage.DalbitPlayer.UpdraftNames))

-- the player system's folder in ReplicatedStorage and its names module, by their own names (written once here;
-- PlayerNames.Folder owns the first). The folder and UpdraftRules are found by literal names so the type checker
-- resolves UpdraftRules with its exported types (Rules.Zone); a name read from a table leaves them unknown.
local folder = ReplicatedStorage:WaitForChild("DalbitPlayer")
local PlayerNames = require(folder:WaitForChild("PlayerNames")) :: PlayerNamesT
local SHARED, MODULE = PlayerNames.Shared, PlayerNames.Module
local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local Kit = require(ServerStorage:WaitForChild(P.Build):WaitForChild(P.Kit)) :: KitT
local context = ServerStorage:WaitForChild(P.Context)
local SkyGardenPlan = require(context:WaitForChild(P.SkyGardenPlan)) :: SkyGardenPlanT
local DistrictPlan = require(context:WaitForChild(P.DistrictPlan)) :: DistrictPlanT
local Names = require(folder:WaitForChild(MODULE.UpdraftNames)) :: UpdraftNamesT
local Rules = require(folder:WaitForChild("UpdraftRules"))
local Limiter = require(ReplicatedStorage.DalbitShared.Limiter)
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local U = Kit.Updraft
local KIND = Rules.Kind
local VERDICT = Rules.Verdict

-- the reasons a GustRequest is refused, each warned once (SayOnce's keys)
local REASON = table.freeze({
	Limited = "Updraft.request.limited",
	NoBody = "Updraft.request.noBody",
	Unseen = "Updraft.request.unseen",
	NotSetDown = "Updraft.request.notSetDown",
})
local say = SayOnce.new(warn)
local limiter: Limiter.Limiter<Player> = Limiter.new({ [U.GustRequest] = U.GustRequestGap }, say)

local ORIGIN = Kit.world(0, 0, 0)
local EAST, NORTH, UP = Kit.world(1, 0, 0) - ORIGIN, Kit.world(0, 1, 0) - ORIGIN, Kit.world(0, 0, 1) - ORIGIN
local NET_BOTTOM = DistrictPlan.GROUND_Z + DistrictPlan.REACH
local edges = Rules.edges(Kit.Plan, Kit.Detail, SkyGardenPlan, U)

local function toPlan(v: Vector3): (number, number, number)
	local d = v - ORIGIN
	return d:Dot(EAST), d:Dot(NORTH), d:Dot(UP)
end

-- ---------------------------------------------------------------- publish
local old = folder:FindFirstChild(U.Config)
if old ~= nil then
	old:Destroy()
end
local config = Instance.new("Configuration")
config.Name = U.Config
config:SetAttribute(Names.Attr.NetBottom, NET_BOTTOM)
local edgeConfigs = {}
for _, e in edges do
	local c = Instance.new("Configuration")
	c.Name = e.name
	for _, k in Rules.STRINGS do
		c:SetAttribute(k, e[k])
	end
	for _, k in Rules.NUMBERS do
		c:SetAttribute(k, e[k])
	end
	for i, q in e.pieces do
		local pc = Instance.new("Configuration")
		pc.Name = Names.Instance.Piece .. i
		for _, k in Rules.PIECE do
			pc:SetAttribute(k, q[k])
		end
		pc.Parent = c
	end
	c.Parent = config
	edgeConfigs[e] = c
end

-- whether the model at `path` (names under Workspace, dot-separated) is there
local function built(path: string): boolean
	local inst: Instance? = workspace
	for _, name in string.split(path, ".") do
		inst = (inst :: Instance):FindFirstChild(name)
		if inst == nil then
			return false
		end
	end
	return true
end

local function refresh()
	for _, e in edges do
		local live = built(U[e.owner])
		if live ~= e.live then
			e.live = live
			edgeConfigs[e]:SetAttribute(U.LiveAttribute, live)
		end
	end
end
refresh()
local request = Instance.new("RemoteEvent")
request.Name = U.GustRequest
request.Parent = config
config.Parent = folder

-- ---------------------------------------------------------------- gusts and the net
local function gust(model: Model, kind: string)
	model:SetAttribute(U.KindAttribute, kind)
	model:SetAttribute(U.GustAttribute, workspace:GetServerTimeNow())
end

-- the server's set-down: standing on zone z's set-down point, facing in (as the client's Direct)
local streamWarned: { [string]: boolean } = {}
local function streamAround(p: Player, at: Vector3)
	local ok, err = pcall(p.RequestStreamAroundAsync, p, at)
	local msg = tostring(err)
	if not ok and not streamWarned[msg] then
		streamWarned[msg] = true
		warn("Updraft: a set-down's streaming request failed: " .. msg)
	end
end
local function stand(p: Player, model: Model, humanoid: Humanoid, root: BasePart, z: Rules.Zone)
	local e = z.edge
	local at = Kit.world(Rules.toPlan(e, z.ra, z.ro, z.rh + humanoid.HipHeight + root.Size.Y / 2))
	local inward = Kit.world(Rules.vecPlan(e, 0, -1, 0)) - ORIGIN
	model:PivotTo(CFrame.lookAt(at, at + inward) * root.CFrame:ToObjectSpace(model:GetPivot()))
	root.AssemblyLinearVelocity = Vector3.zero
	task.spawn(streamAround, p, at)
end

-- a player's scan state: inside a zone, since when it is in the net, and its announcement record
-- (UpdraftRules.Announcements: its gust's end, when it was last seen out past a guard, its pending request)
type Scan = { inZone: boolean, busyUntil: number, netSince: number?, outAt: number?, requested: number? }
local state: { [Player]: Scan } = {}

local function stateOf(p: Player): Scan
	local s = state[p]
	if s == nil then
		s = { inZone = false, busyUntil = 0 }
		state[p] = s
	end
	return s
end

-- a scan's look at p's pending Direct request (UpdraftRules.settle): its gust once the set-down is seen, else a
-- refusal warned once per reason
local function settleRequest(p: Player, model: Model, s: Scan, x: number, y: number, z: number, up: number, now: number)
	local out = Rules.pastGuard(edges, U, x, y, z, NET_BOTTOM, up)
	local row = Rules.atRow(edges, U, x, y, z, up)
	local verdict = Rules.settle(s, out, row, now, U)
	if verdict == VERDICT.Play then
		if Rules.announce(s, KIND.Direct, now, U) then
			gust(model, KIND.Direct)
		end
	elseif verdict == VERDICT.Unseen then
		say(
			REASON.Unseen,
			"Updraft: a GustRequest from " .. p.Name .. " came with no fall past a guard seen, so it is refused"
		)
	elseif verdict == VERDICT.NotSetDown then
		say(
			REASON.NotSetDown,
			"Updraft: a GustRequest from " .. p.Name .. " never stood on a set-down row, so it is refused"
		)
	end
end

local function scan()
	refresh()
	local now = os.clock()
	for _, p in Players:GetPlayers() do
		local model = p.Character
		local humanoid = if model ~= nil then model:FindFirstChildOfClass(Names.Class.Humanoid) :: Humanoid? else nil
		local root = if humanoid ~= nil then humanoid.RootPart else nil
		if model == nil or humanoid == nil or root == nil or humanoid.Health <= 0 then
			state[p] = nil
			continue
		end
		local s = stateOf(p)
		local x, y, z = toPlan(root.Position)
		local up = humanoid.HipHeight + root.Size.Y / 2
		settleRequest(p, model, s, x, y, z, up, now)
		local zone = Rules.zoneOf(edges, U, x, y, z, NET_BOTTOM, up)
		if zone == nil then
			s.inZone, s.netSince = false, nil
			continue
		end
		if not s.inZone and Rules.announce(s, zone.kind, now, U) then
			gust(model, zone.kind)
		end
		s.inZone = true
		if zone.kind == KIND.Band then
			s.netSince = nil
			continue
		end
		local since = if s.netSince ~= nil then s.netSince else now
		s.netSince = since
		local grace = if zone.kind == KIND.Direct then U.NetLatency else U.NetGrace
		if now - since >= grace and now >= s.busyUntil + U.NetLatency then
			stand(p, model, humanoid, root, zone)
			if Rules.announce(s, KIND.Direct, now, U) then
				gust(model, KIND.Direct)
			end
			s.netSince = nil
		end
	end
end

-- a client's own Direct set-down: rate-limited, then only marked for the scan to corroborate (settleRequest); the
-- event carries no arguments, and any it is sent are ignored (for the script's lifetime)
request.OnServerEvent:Connect(function(p: Player)
	local now = os.clock()
	if not limiter.allow(p, U.GustRequest, now) then
		say(REASON.Limited, "Updraft: GustRequests from " .. p.Name .. " came faster than GustRequestGap; refused")
		return
	end
	local model = p.Character
	local humanoid = if model ~= nil then model:FindFirstChildOfClass(Names.Class.Humanoid) :: Humanoid? else nil
	if humanoid == nil or humanoid.Health <= 0 then
		say(REASON.NoBody, "Updraft: a GustRequest from " .. p.Name .. " came with no living character; refused")
		return
	end
	stateOf(p).requested = now
end)

-- for the script's lifetime
Players.PlayerRemoving:Connect(function(p: Player)
	state[p] = nil
	limiter.forget(p)
end)

-- every Scan; a scan that errors is warned once per message
local warned: { [string]: boolean } = {}
local failure: string? = nil
local function caught(err: any)
	failure = tostring(err)
end
while true do
	task.wait(U.Scan)
	failure = nil
	xpcall(scan, caught)
	local msg = failure
	if msg ~= nil and not warned[msg] then
		warned[msg] = true
		warn("Updraft scan: " .. msg)
	end
end
