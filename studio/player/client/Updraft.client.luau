--!strict
-- The updraft (brief 30, README section 32), on each client. Two jobs:
--   The carry: the local player owns their character, so this client carries it. Every frame a root past a live fall
--   edge's guard (UpdraftRules.zoneOf: its band, or the net under it) starts a carry
--   (UpdraftRules.carry: out, hang, back) driven by a LinearVelocity on the root, capped at Strength (NetStrength for
--   the net's gust) body weights, its velocity the curve's plus Gain times the distance off it: a force, so the body
--   is carried, never stopped by a wall. A body in the net too far for a gust (Direct) is set down at once on its set-down point, and the client
--   asks the server (Kit.Updraft.GustRequest) to announce its gust, which it does once its scan has seen the body out
--   past the guard and then on the set-down row (the server announces every other gust itself). The carry lets go
--   at its end, with the body just over the floor, or when the body is CarryBreak off the curve (moved by something
--   else: the server's set-down), keeping no more than the curve's own speed (UpdraftRules.release), so a broken carry
--   never throws the body; a body still past the guard (caught on something) starts another. A seated body starts
--   none, and a sky car rider (Humanoid.SeatPart carrying one of Kit.Updraft.ExemptSeatTags, UpdraftRules.exempt)
--   is let go of any carry it is in, so the car carries it out past every guard. The edges include the stand boxes'
--   faces, which the server publishes like every edge.
--   The gusts: the server marks every character whose carry starts (the attributes GustAttribute and KindAttribute),
--   and this client plays each one at that character: the gust's sound (an AudioPlayer in its root, wired to an
--   emitter there, so 3D and in the Mixer's Effects group as a character's sound; swelling over the rise, rising in
--   pitch, fading over the set-down; once per carry) and the streaks (thin translucent cool-white parts rising round
--   the body, none while this player's own REDUCE MOTION is on). A gust whose character has no root part yet is not
--   played, with a warning (once).
-- Connections: the carry's Heartbeat, the streaks' RenderStepped and each edge's LiveAttribute last the script's lifetime
-- (the published edges never change); each character's gust watch is replaced with its character and ends when its
-- player leaves.
-- Values from Kit.Updraft (the client's copy of Kit, ReplicatedStorage.DalbitShared.Kit); the edges from
-- ReplicatedStorage.DalbitPlayer.UpdraftConfig (Kit.Updraft.Config), which ServerScriptService.DalbitPlayer.Updraft
-- publishes with NetBottom: one child Configuration per edge, its LiveAttribute true while its owner is built, with a
-- child Configuration per spared box, and each owner's frame (UpdraftNames.Instance.Frames: a
-- Configuration per owner, the frame as DalbitShared.FrameAttributes). A root's place in each edge owner's plan terms,
-- and the carry's and the set-down's plan points and directions back in the world, go through that owner's frame
-- (DalbitShared.BuildingFrame). An owner whose frame isn't whole, or an edge whose owner has no frame, is left out with
-- a warning. The gust's sound is preloaded.
-- LocalScript (RunContext Client) at ReplicatedStorage.DalbitPlayer.Updraft. Mirror of
-- studio/player/client/Updraft.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- the shared modules' types from their static paths; the runtime requires below wait for them by name
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type BuildingFrameT = typeof(require(ReplicatedStorage.DalbitShared.BuildingFrame))
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))

local folder = script.Parent
local PlayerNames = require("./PlayerNames")
local Names = require("./UpdraftNames")
local Rules = require("./UpdraftRules")
local INSTANCE = Names.Instance
local SHARED = PlayerNames.Shared
local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local shared = ReplicatedStorage:WaitForChild(P.Shared)
local Kit = require(shared:WaitForChild(P.Kit)) :: KitT
local BuildingFrame = require(shared:WaitForChild(P.BuildingFrame)) :: BuildingFrameT
local K = Kit.Updraft
local KIND = Rules.Kind
local FrameAttributes = require("../DalbitShared/FrameAttributes")
local config = folder:WaitForChild(K.Config)
local NET_BOTTOM: number = config:GetAttribute(Names.Attr.NetBottom) :: number
-- the site's axes (Kit.world's), round which a streak stands and along which it rises
local ORIGIN = Kit.world(0, 0, 0)
local EAST, NORTH, UP = Kit.world(1, 0, 0) - ORIGIN, Kit.world(0, 1, 0) - ORIGIN, Kit.world(0, 0, 1) - ORIGIN
local player = Players.LocalPlayer

local request = config:WaitForChild(K.GustRequest) :: RemoteEvent

-- the gust's sound, loaded ahead as an audio instance carrying it (an id alone is asked for as the wrong type)
local preload = Instance.new("AudioPlayer")
preload.Asset = K.SoundAsset
task.spawn(function()
	local ok, err = pcall(ContentProvider.PreloadAsync, ContentProvider, { preload })
	if not ok then
		warn("Updraft: the gust's sound didn't preload (it loads on its first gust): " .. tostring(err))
	end
end)

local function reader(inst: Instance): (string) -> any
	return function(k: string): any
		return inst:GetAttribute(k)
	end
end

-- each edge owner's frame, as the server published it
local frames: { [string]: FrameAttributes.Frame } = {}
for _, c in config:WaitForChild(INSTANCE.Frames):GetChildren() do
	local whole, f = FrameAttributes.read(c)
	if whole and f ~= nil then
		frames[c.Name] = f
	else
		warn("Updraft: owner " .. c.Name .. "'s published frame isn't whole; its edges are left out")
	end
end

-- the edges, each live while the server says its owner is built
local edges: { Rules.Edge } = {}
for _, c in config:GetChildren() do
	if c:IsA("Configuration") then
		local children: { (string) -> any } = {}
		for _, q in c:GetChildren() do
			if q:IsA("Configuration") then
				table.insert(children, reader(q))
			end
		end
		local e = Rules.fromConfig(reader(c), children)
		if frames[e.owner] == nil then
			warn("Updraft: edge " .. c.Name .. "'s owner has no frame; it is left out")
			continue
		end
		e.live = c:GetAttribute(K.LiveAttribute) == true
		-- for the script's lifetime: the published edges never change
		c:GetAttributeChangedSignal(K.LiveAttribute):Connect(function()
			e.live = c:GetAttribute(K.LiveAttribute) == true
		end)
		table.insert(edges, e)
	end
end

-- a world point and a world direction in an edge owner's plan terms, by its frame
local function planOf(owner: string, v: Vector3): (number, number, number)
	return BuildingFrame.toPlate(frames[owner], v)
end
local function planVec(owner: string, v: Vector3): (number, number, number)
	return BuildingFrame.worldVectorToPlate(frames[owner], v.X, v.Y, v.Z)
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
-- an edge owner's plan point as a world point, and a plan direction as a world direction: planOf's and planVec's
-- forward side
local function world(owner: string, x: number, y: number, z: number): Vector3
	return BuildingFrame.toWorld(frames[owner], x, y, z)
end
local function worldVec(owner: string, x: number, y: number, z: number): Vector3
	return BuildingFrame.toWorldVector(frames[owner], x, y, z)
end

-- the root's height over the feet when standing
local function rootUp(humanoid: Humanoid, root: BasePart): number
	return humanoid.HipHeight + root.Size.Y / 2
end

-- ---------------------------------------------------------------- the carry
type Carry = {
	path: Rules.Path,
	edge: Rules.Edge,
	t0: number,
	lv: LinearVelocity,
	att: Attachment,
	root: BasePart,
}
local carry: Carry? = nil

local function stop()
	local c = carry
	if c ~= nil then
		c.lv:Destroy()
		c.att:Destroy()
		carry = nil
	end
end

-- set down at once on zone z's set-down point, standing, facing in
local function setDown(model: Model, humanoid: Humanoid, root: BasePart, z: Rules.Zone)
	local e = z.edge
	local at = world(e.owner, Rules.toPlan(e, z.ra, z.ro, z.rh + rootUp(humanoid, root)))
	local inward = worldVec(e.owner, Rules.vecPlan(e, 0, -1, 0))
	model:PivotTo(CFrame.lookAt(at, at + inward) * root.CFrame:ToObjectSpace(model:GetPivot()))
	root.AssemblyLinearVelocity = Vector3.zero
end

local function begin(model: Model, humanoid: Humanoid, root: BasePart, z: Rules.Zone)
	if z.kind == KIND.Direct then
		setDown(model, humanoid, root, z)
		request:FireServer() -- the server announces its gust once its scan sees the set-down
		return
	end
	local e = z.edge
	local va, vo, vh = Rules.vecLocal(e, planVec(e.owner, root.AssemblyLinearVelocity))
	local path = Rules.carry(z, K, rootUp(humanoid, root), va, vo, vh)
	local att = Instance.new("Attachment")
	att.Name = INSTANCE.UpdraftAttachment
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Name = INSTANCE.Updraft
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.MaxForce = (if z.kind == KIND.Net then K.NetStrength else K.Strength) * root.AssemblyMass * workspace.Gravity
	lv.VectorVelocity = root.AssemblyLinearVelocity
	lv.Parent = root
	carry = { path = path, edge = e, t0 = os.clock(), lv = lv, att = att, root = root }
end

-- for the script's lifetime: the local player's carry, every frame
RunService.Heartbeat:Connect(function()
	local model = player.Character
	local humanoid = if model ~= nil then model:FindFirstChildOfClass(Names.Class.Humanoid) :: Humanoid? else nil
	local root = if humanoid ~= nil then humanoid.RootPart else nil
	if model == nil or humanoid == nil or root == nil or humanoid.Health <= 0 then
		stop()
		return
	end
	if carry ~= nil and carry.root ~= root then
		stop()
	end
	local seat = humanoid.SeatPart
	if carry ~= nil and seat ~= nil and Rules.exempt(CollectionService:GetTags(seat), K.ExemptSeatTags) then
		stop()
		return
	end
	local up = rootUp(humanoid, root)
	local at = placeOf(root.Position)
	local c = carry
	if c ~= nil then
		local t = os.clock() - c.t0
		local e = c.edge
		local a, o, h, va, vo, vh = Rules.sample(c.path, t)
		local vel = worldVec(e.owner, Rules.vecPlan(e, va, vo, vh))
		local off = world(e.owner, Rules.toPlan(e, a, o, h)) - root.Position
		if t >= c.path.duration then
			stop()
			root.AssemblyLinearVelocity = vel
		elseif off.Magnitude > K.CarryBreak then
			stop()
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = v * Rules.release(v.Magnitude, vel.Magnitude)
		else
			c.lv.VectorVelocity = vel + off * K.Gain
		end
		return
	end
	if root.Anchored or seat ~= nil then
		return
	end
	local zone = Rules.zoneOf(edges, K, at, netBottoms, up)
	if zone ~= nil then
		begin(model, humanoid, root, zone)
	end
end)

-- ---------------------------------------------------------------- the gusts: sound and streaks at every character
local streakFolder = Instance.new("Folder")
streakFolder.Name = K.StreakFolder
streakFolder.Parent = workspace
local MATERIAL = Enum.Material:FromName(K.StreakMaterial)
assert(MATERIAL ~= nil, "Updraft: Kit.Updraft.StreakMaterial names no Material")
local SOUND_MODE = Enum.DistanceAttenuationMode:FromName(K.SoundMode)
assert(SOUND_MODE ~= nil, "Updraft: Kit.Updraft.SoundMode names no DistanceAttenuationMode")
local rng = Random.new()
type Streak = { part: BasePart, t0: number, base: Vector3 }
type Playing = {
	root: BasePart,
	t0: number,
	g: Rules.Gust,
	audio: AudioPlayer,
	emitter: AudioEmitter,
	streaks: { Streak },
	owed: number,
}
local gusts: { [Model]: Playing } = {}
local warnedNoRoot = false

local function endGust(model: Model)
	local s = gusts[model]
	if s == nil then
		return
	end
	gusts[model] = nil
	s.audio:Destroy()
	s.emitter:Destroy()
	for _, k in s.streaks do
		k.part:Destroy()
	end
end

local function startGust(model: Model)
	local humanoid = model:FindFirstChildOfClass(Names.Class.Humanoid) :: Humanoid?
	local root = if humanoid ~= nil then humanoid.RootPart else nil
	if root == nil then
		if not warnedNoRoot then
			warnedNoRoot = true
			warn("Updraft: a gust at " .. model.Name .. " isn't played: the character has no root part")
		end
		return
	end
	endGust(model)
	local audio = Instance.new("AudioPlayer")
	audio.Name = INSTANCE.UpdraftGust
	audio.Asset = K.SoundAsset
	audio.Volume = 0
	audio.PlaybackSpeed = K.SoundPitchFrom
	audio.Parent = root
	local emitter = Instance.new("AudioEmitter")
	emitter.Name = INSTANCE.UpdraftGustEmitter
	emitter.DistanceAttenuationMode = SOUND_MODE
	emitter.DistanceAttenuationBounds = NumberRange.new(K.SoundNear, K.SoundFar)
	emitter.Parent = root
	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = emitter
	wire.Parent = audio
	audio:Play()
	-- the announced kind; a missing one plays as a Band carry's, as UpdraftRules.gust reads any other
	local kind = model:GetAttribute(K.KindAttribute)
	gusts[model] = {
		root = root,
		t0 = os.clock(),
		g = Rules.gust(if type(kind) == "string" then kind else KIND.Band, K),
		audio = audio,
		emitter = emitter,
		streaks = {},
		owed = 0,
	}
end

local function streak(root: BasePart): Streak
	local part = Instance.new("Part")
	part.Name = INSTANCE.Streak
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = MATERIAL
	part.Color = K.StreakColor
	part.Transparency = 1
	part.Size = Vector3.new(K.StreakWidth, K.StreakLength, K.StreakWidth)
	local angle = rng:NextNumber(0, 2 * math.pi)
	local r = rng:NextNumber(K.StreakRadiusMin, K.StreakRadiusMax)
	local base = root.Position + EAST * (math.cos(angle) * r) + NORTH * (math.sin(angle) * r) - UP * K.StreakBelow
	part.CFrame = CFrame.new(base)
	part.Parent = streakFolder
	return { part = part, t0 = os.clock(), base = base }
end

-- for the script's lifetime: every gust's sound and streaks, every frame
RunService.RenderStepped:Connect(function(dt: number)
	local now = os.clock()
	local calm = player:GetAttribute(K.ReduceMotion) == true
	for model, s in gusts do
		local t = now - s.t0
		if t > s.g.total + K.StreakLife or not s.root.Parent then
			endGust(model)
			continue
		end
		local level, pitch = Rules.envelope(s.g, K, t)
		s.audio.Volume = K.SoundVolume * level
		s.audio.PlaybackSpeed = pitch
		if t <= s.g.total and not calm then
			s.owed += K.StreakRate * dt
			while s.owed >= 1 do
				s.owed -= 1
				table.insert(s.streaks, streak(s.root))
			end
		end
		for i = #s.streaks, 1, -1 do
			local k = s.streaks[i]
			local age = now - k.t0
			if age > K.StreakLife or calm then
				k.part:Destroy()
				table.remove(s.streaks, i)
			else
				local rise, transparency = Rules.streak(age, K)
				k.part.CFrame = CFrame.new(k.base + UP * rise)
				k.part.Transparency = transparency
			end
		end
	end
end)

-- each player's connections: its CharacterAdded and its current character's gust watch (replaced with the character)
type Watch = { added: RBXScriptConnection, gust: RBXScriptConnection? }
local watches: { [Player]: Watch } = {}
local function watch(p: Player, model: Model)
	local w = watches[p]
	if w == nil then
		return
	end
	if w.gust ~= nil then
		w.gust:Disconnect()
	end
	w.gust = model:GetAttributeChangedSignal(K.GustAttribute):Connect(function()
		startGust(model)
	end)
end
local function joined(p: Player)
	if watches[p] ~= nil then
		return
	end
	watches[p] = {
		added = p.CharacterAdded:Connect(function(model: Model)
			watch(p, model)
		end),
	}
	if p.Character ~= nil then
		watch(p, p.Character)
	end
end
local function left(p: Player)
	local w = watches[p]
	if w == nil then
		return
	end
	watches[p] = nil
	w.added:Disconnect()
	if w.gust ~= nil then
		w.gust:Disconnect()
	end
end
-- for the script's lifetime: players coming and going
Players.PlayerAdded:Connect(joined)
Players.PlayerRemoving:Connect(left)
for _, p in Players:GetPlayers() do
	joined(p)
end
