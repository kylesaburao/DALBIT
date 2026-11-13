--!strict
-- The updraft (brief 30, README section 32), on the server. It publishes the fall edges and Kit.Updraft for the
-- clients, announces every carry's gust, and keeps the net.
--   Publish: ReplicatedStorage.DalbitPlayer.UpdraftConfig (Kit.Updraft.Config), a Configuration with NetBottom (the
--   highest head the street reaches, DistrictPlan GROUND_Z + REACH, which the net keeps a body's feet over), one
--   child Configuration per edge (UpdraftRules.edges from Plan, Kit.Detail, SKY GATE's park page,
--   DalbitContext.SkyGateParkPlan, and Kit.Room, whether the walls are built), its LiveAttribute true while its owner
--   (Kit.Updraft.OwnerBuilding or OwnerPark, a path under Workspace) is built, checked every Scan, and a child
--   Configuration per piece, per spared box and per court (its kind in its UpdraftRules.CHILD attribute), and the
--   Folder UpdraftNames.Instance.Frames holding each owner's frame (a Configuration named by its UpdraftRules.Owner
--   key, the frame as DalbitShared.FrameAttributes): the Building's Kit.Building, the park's the page's FRAME. With no
--   park page in the context it warns, and the park has no edges and no frame. The clients read Kit.Updraft from
--   their own Kit.
--   Gusts: the server alone announces them, through UpdraftRules.announce (one per carry): the character's
--   KindAttribute and GustAttribute (the server's time), from which every client plays the sound and the streaks.
--   Every Scan each player's body steps its fall (UpdraftFall, through UpdraftRules.Fall: airborne by its Humanoid's
--   state, which replicates from its client, else where its feet stand) and its root is placed among the zones
--   (UpdraftRules.zoneOf with that fall, as the client does: its place in each edge owner's plan terms, through that
--   owner's frame), so a court catches only a fall onto it, and a root that enters one is announced; the server's own
--   set-downs (their points and facing back in the world through the same frame) announce theirs. A client that
--   sets itself down directly (usually before any scan sees it in the net) fires the RemoteEvent
--   Kit.Updraft.GustRequest under the Configuration. The request is trusted for nothing: it passes
--   DalbitShared.Limiter (act GustRequest, gap GustRequestGap, per player, forgotten when the player leaves) and only
--   marks the player's record; a later scan plays its Direct gust only when a scan saw the root out past a live guard
--   (UpdraftRules.pastGuard) no earlier than SetDownWindow before the request and a scan since saw it on a set-down
--   row (UpdraftRules.atRow) no earlier than NetLatency before the request, both within NetLatency after it
--   (UpdraftRules.settle). Every announcement spends the
--   record, so one set-down plays one gust. A refused request is warned once per reason (DalbitShared.SayOnce), and so
--   is a settled request from a body no scan has ever seen airborne (every Direct set-down follows a fall, so the
--   Humanoid's state may not be reaching the server, which would lose its court catches and their gusts).
--   The net: a root still in the net NetGrace after it got there (NetLatency for one too far for a gust: Direct),
--   which its client would have lifted out by then, and NetLatency past the end of its gust's carry (never while
--   its client may still carry it), is set down by the server at its set-down point, standing and facing in, with a
--   Direct gust. The set-down is DalbitLifts' LiftBodies.place, the one shared step (freed first from whatever holds
--   the character, then stood, the place streamed in; its own warnings). A scan that errors is warned once per message
--   and the next scan runs.
-- Connections: the GustRequest's OnServerEvent and PlayerRemoving last the script's lifetime (the published
-- Configuration never changes).
-- Script (RunContext Legacy) at ServerScriptService.DalbitPlayer.Updraft. Mirror of studio/player/Updraft.server.luau
-- in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

-- the modules' types from their static paths; the runtime requires below wait for them by name (DalbitShared's
-- Limiter and SayOnce, required by their static paths, keep their own types)
type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type BuildingFrameT = typeof(require(ServerStorage.DalbitBuild.BuildingFrame))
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
local build = ServerStorage:WaitForChild(P.Build)
local Kit = require(build:WaitForChild(P.Kit)) :: KitT
local BuildingFrame = require(build:WaitForChild(P.BuildingFrame)) :: BuildingFrameT
local context = ServerStorage:WaitForChild(P.Context)
local DistrictPlan = require(context:WaitForChild(P.DistrictPlan)) :: DistrictPlanT
local Names = require(folder:WaitForChild(MODULE.UpdraftNames)) :: UpdraftNamesT
local Rules = require(folder:WaitForChild("UpdraftRules"))
local Limiter = require(ReplicatedStorage.DalbitShared.Limiter)
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local FrameAttributes = require(ReplicatedStorage.DalbitShared.FrameAttributes)
-- the lifts' shared place step, by its static path (the server has the place's tree at start)
local LiftBodies = require(ServerScriptService.DalbitLifts.LiftBodies)
local U = Kit.Updraft
local KIND = Rules.Kind
local VERDICT = Rules.Verdict
local OWNER = Rules.Owner
type Frame = typeof(Kit.Building)
-- the park page's part read here: UpdraftRules.Park's fields and its FRAME, in park-local studs
type ParkT = Rules.Park & { FRAME: Frame }

-- the reasons a GustRequest is refused, each warned once (SayOnce's keys)
local REASON = table.freeze({
	Limited = "Updraft.request.limited",
	NoBody = "Updraft.request.noBody",
	Unseen = "Updraft.request.unseen",
	NotSetDown = "Updraft.request.notSetDown",
	Grounded = "Updraft.request.grounded",
})
local say = SayOnce.new(warn)
local limiter: Limiter.Limiter<Player> = Limiter.new({ [U.GustRequest] = U.GustRequestGap }, say)

local NET_BOTTOM = DistrictPlan.GROUND_Z + DistrictPlan.REACH

-- SKY GATE's park page (the park's edges and its frame), when the context holds one
local parkPage = context:FindFirstChild(P.SkyGateParkPlan)
local park: ParkT? = if parkPage ~= nil and parkPage:IsA("ModuleScript") then require(parkPage) :: ParkT else nil
if park == nil then
	warn("Updraft: no " .. P.SkyGateParkPlan .. " in " .. P.Context .. ", so SKY GATE's park has no updraft")
end
local edges = Rules.edges(Kit.Plan, Kit.Detail, park, U, Kit.Room)

-- each edge owner's frame: the Building's (Kit.Building) and, with its page, the park's (its FRAME)
local frames: { [string]: Frame } = { [OWNER.Building] = Kit.Building }
if park ~= nil then
	frames[OWNER.Park] = park.FRAME
end

-- a world point in an edge owner's plan terms, and back, and a plan direction as a world direction, by its frame
local function planOf(owner: string, v: Vector3): (number, number, number)
	return BuildingFrame.toPlate(frames[owner], v)
end
local function worldOf(owner: string, x: number, y: number, z: number): Vector3
	return BuildingFrame.toWorld(frames[owner], x, y, z)
end
local function worldVecOf(owner: string, x: number, y: number, z: number): Vector3
	return BuildingFrame.toWorldVector(frames[owner], x, y, z)
end

-- a root's place in each owner's terms (UpdraftRules.Places, refilled by placeOf), and the net's bottom in each
local places: Rules.Places = {}
for owner in frames do
	places[owner] = { 0, 0, 0 }
end
local function placeOf(v: Vector3): Rules.Places
	for owner, p in places do
		p[1], p[2], p[3] = planOf(owner, v)
	end
	return places
end
local netBottoms: Rules.Heights = {}
for owner in frames do
	local _, _, z = planOf(owner, Kit.world(0, 0, NET_BOTTOM))
	netBottoms[owner] = z
end

-- ---------------------------------------------------------------- publish
local old = folder:FindFirstChild(U.Config)
if old ~= nil then
	old:Destroy()
end
local config = Instance.new("Configuration")
config.Name = U.Config
config:SetAttribute(Names.Attr.NetBottom, NET_BOTTOM)
local frameFolder = Instance.new("Folder")
frameFolder.Name = Names.Instance.Frames
for owner, f in frames do
	local c = Instance.new("Configuration")
	c.Name = owner
	FrameAttributes.write(c, f)
	c.Parent = frameFolder
end
frameFolder.Parent = config
local edgeConfigs = {}
-- a spared box's or a court's child Configuration under edge Configuration c: named its kind and number i, its fields
-- and its kind (UpdraftRules.CHILD) as attributes
local function box(c: Configuration, kind: string, i: number, fields: { string }, record: { [string]: number })
	local sc = Instance.new("Configuration")
	sc.Name = kind .. i
	for _, k in fields do
		sc:SetAttribute(k, record[k])
	end
	sc:SetAttribute(Rules.CHILD, kind)
	sc.Parent = c
end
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
		pc:SetAttribute(Rules.CHILD, Rules.Child.Piece)
		pc.Parent = c
	end
	for i, b in e.spared do
		box(c, Rules.Child.Spared, i, Rules.SPARED, b)
	end
	for i, b in e.courts do
		box(c, Rules.Child.Court, i, Rules.COURT, b)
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

-- the server's set-down: standing on zone z's set-down point, facing in (as the client's Direct), by LiftBodies.place
local function stand(p: Player, z: Rules.Zone)
	local e = z.edge
	local at = worldOf(e.owner, Rules.toPlan(e, z.ra, z.ro, z.rh))
	local inward = worldVecOf(e.owner, Rules.vecPlan(e, 0, -1, 0))
	LiftBodies.place(p, CFrame.lookAt(at, at + inward))
end

-- a player's scan state: its body's fall (UpdraftFall) and the root it is for, whether a scan has seen it airborne,
-- inside a zone, since when it is in the net, and its announcement record (UpdraftRules.Announcements: its gust's end,
-- when it was last seen out past a guard and on a set-down row, its pending request)
type Scan = {
	fall: Rules.Fall,
	root: BasePart?,
	airborneSeen: boolean,
	inZone: boolean,
	busyUntil: number,
	netSince: number?,
	outAt: number?,
	rowAt: number?,
	requested: number?,
}
local state: { [Player]: Scan } = {}

local function stateOf(p: Player): Scan
	local s = state[p]
	if s == nil then
		s = { fall = Rules.Fall.new(), airborneSeen = false, inZone = false, busyUntil = 0 }
		state[p] = s
	end
	return s
end

-- a scan's look at p's pending Direct request (UpdraftRules.settle): its gust once the set-down is seen, else a
-- refusal warned once per reason
local function settleRequest(p: Player, model: Model, s: Scan, at: Rules.Places, up: number, now: number)
	local out = Rules.pastGuard(edges, U, at, netBottoms, up, s.fall)
	local row = Rules.atRow(edges, U, at, up)
	local requested = s.requested
	local verdict = Rules.settle(s, out, row, now, U)
	if verdict ~= nil and requested ~= nil and not s.airborneSeen then
		say(
			REASON.Grounded,
			"Updraft: a GustRequest from "
				.. p.Name
				.. " came from a body no scan has seen airborne; the Humanoid's state may not reach the server"
		)
	end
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
		local at = placeOf(root.Position)
		local up = humanoid.HipHeight + root.Size.Y / 2
		if s.root ~= root then
			Rules.Fall.reset(s.fall)
			s.root = root
		end
		Rules.Fall.step(s.fall, Rules.Fall.isAirborne(humanoid:GetState().Name), at, up)
		s.airborneSeen = s.airborneSeen or s.fall.airborne
		settleRequest(p, model, s, at, up, now)
		local zone = Rules.zoneOf(edges, U, at, netBottoms, up, s.fall)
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
			stand(p, zone)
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
