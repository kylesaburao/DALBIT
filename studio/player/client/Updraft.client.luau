-- The updraft (brief 30, README section 32), on each client. Two jobs:
--   The carry: the local player owns their character, so this client carries it. Every frame, a root past a live fall
--   edge's guard (UpdraftRules.zoneOf: its band, or the net under it) starts a carry (UpdraftRules.carry: out, hang,
--   back) driven by a LinearVelocity on the root, capped at Strength (NetStrength for the net's gust) body weights, its
--   velocity the curve's plus Gain times the distance off it: a force, so the body is carried, never stopped by a
--   wall. A body in the net too far for a gust (Direct) is set down at once on its set-down point, and the client
--   asks the server (Kit.Updraft.GustRequest) to announce its gust, as the server announces every other. The carry lets go
--   at its end, with the body just over the floor, or when the body is CarryBreak off the curve (moved by something
--   else: the server's set-down); a body still past the guard (caught on something) starts another.
--   The gusts: the server marks every character whose carry starts (the attributes GustAttribute and KindAttribute),
--   and this client plays each one at that character: the gust's sound (an AudioPlayer in its root, wired to an
--   emitter there, so 3D and in the Mixer's Effects group as a character's sound; swelling over the rise, rising in
--   pitch, fading over the set-down; once per carry) and the streaks (thin translucent cool-white parts rising round
--   the body, none while this player's own REDUCE MOTION is on).
-- Values from Kit.Updraft (the client's copy of Kit, ReplicatedStorage.DalbitShared.Kit, with Kit.world's mapping);
-- the edges from ReplicatedStorage.DalbitPlayer.UpdraftConfig (Kit.Updraft.Config), which
-- ServerScriptService.DalbitPlayer.Updraft publishes with NetBottom: one child Configuration per edge, its
-- LiveAttribute true while its owner is built, with a child Configuration per piece. The gust's sound is preloaded.
-- LocalScript (RunContext Client) at ReplicatedStorage.DalbitPlayer.Updraft. Mirror of
-- studio/player/client/Updraft.client.luau in the project folder.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local folder = script.Parent
local Names = require(folder:WaitForChild("UpdraftNames"))
local Rules = require(folder:WaitForChild("UpdraftRules"))
local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local K = Kit.Updraft
local KIND = Rules.Kind
local config = folder:WaitForChild(K.Config)
local NET_BOTTOM: number = config:GetAttribute(Names.Attr.NetBottom)
local ORIGIN = Kit.world(0, 0, 0)
local EAST, NORTH, UP = Kit.world(1, 0, 0) - ORIGIN, Kit.world(0, 1, 0) - ORIGIN, Kit.world(0, 0, 1) - ORIGIN
local player = Players.LocalPlayer

local request = config:WaitForChild(K.GustRequest)

-- the gust's sound, loaded ahead as an audio instance carrying it (an id alone is asked for as the wrong type)
local preload = Instance.new("AudioPlayer")
preload.Asset = K.SoundAsset
task.spawn(pcall, ContentProvider.PreloadAsync, ContentProvider, { preload })

local function reader(inst: Instance)
	return function(k: string)
		return inst:GetAttribute(k)
	end
end

-- the edges, each live while the server says its owner is built
local edges = {}
for _, c in config:GetChildren() do
	if c:IsA("Configuration") then
		local pieces = {}
		for _, q in c:GetChildren() do
			if q:IsA("Configuration") then
				table.insert(pieces, reader(q))
			end
		end
		local e = Rules.fromConfig(reader(c), pieces)
		e.live = c:GetAttribute(K.LiveAttribute) == true
		c:GetAttributeChangedSignal(K.LiveAttribute):Connect(function()
			e.live = c:GetAttribute(K.LiveAttribute) == true
		end)
		table.insert(edges, e)
	end
end

local function toPlan(v: Vector3): (number, number, number)
	local d = v - ORIGIN
	return d:Dot(EAST), d:Dot(NORTH), d:Dot(UP)
end
local function planVec(v: Vector3): (number, number, number)
	return v:Dot(EAST), v:Dot(NORTH), v:Dot(UP)
end
local function world(x: number, y: number, z: number): Vector3
	return ORIGIN + EAST * x + NORTH * y + UP * z
end
local function worldVec(x: number, y: number, z: number): Vector3
	return EAST * x + NORTH * y + UP * z
end

-- the root's height over the feet when standing
local function rootUp(humanoid: Humanoid, root: BasePart): number
	return humanoid.HipHeight + root.Size.Y / 2
end

-- ---------------------------------------------------------------- the carry
local carry -- { path, edge, t0, lv, att, root }

local function stop()
	if carry ~= nil then
		carry.lv:Destroy()
		carry.att:Destroy()
		carry = nil
	end
end

-- set down at once on zone z's set-down point, standing, facing in
local function setDown(model: Model, humanoid: Humanoid, root: BasePart, z)
	local e = z.edge
	local at = world(Rules.toPlan(e, z.ra, z.ro, z.rh + rootUp(humanoid, root)))
	local inward = worldVec(Rules.vecPlan(e, 0, -1, 0))
	model:PivotTo(CFrame.lookAt(at, at + inward) * root.CFrame:ToObjectSpace(model:GetPivot()))
	root.AssemblyLinearVelocity = Vector3.zero
end

local function begin(model: Model, humanoid: Humanoid, root: BasePart, z)
	if z.kind == KIND.Direct then
		setDown(model, humanoid, root, z)
		request:FireServer() -- the server announces its gust (no scan saw the body before it was set down)
		return
	end
	local e = z.edge
	local va, vo, vh = Rules.vecLocal(e, planVec(root.AssemblyLinearVelocity))
	local path = Rules.carry(z, K, rootUp(humanoid, root), va, vo, vh)
	local att = Instance.new("Attachment")
	att.Name = "UpdraftAttachment"
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Name = "Updraft"
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.MaxForce = (if z.kind == KIND.Net then K.NetStrength else K.Strength) * root.AssemblyMass * workspace.Gravity
	lv.VectorVelocity = root.AssemblyLinearVelocity
	lv.Parent = root
	carry = { path = path, edge = e, t0 = os.clock(), lv = lv, att = att, root = root }
end

RunService.Heartbeat:Connect(function()
	local model = player.Character
	local humanoid = if model ~= nil then model:FindFirstChildOfClass(Names.Class.Humanoid) else nil
	local root = if humanoid ~= nil then humanoid.RootPart else nil
	if model == nil or humanoid == nil or root == nil or humanoid.Health <= 0 then
		stop()
		return
	end
	if carry ~= nil and carry.root ~= root then
		stop()
	end
	if carry ~= nil then
		local t = os.clock() - carry.t0
		local e = carry.edge
		local a, o, h, va, vo, vh = Rules.sample(carry.path, t)
		local vel = worldVec(Rules.vecPlan(e, va, vo, vh))
		local off = world(Rules.toPlan(e, a, o, h)) - root.Position
		if t >= carry.path.duration then
			stop()
			root.AssemblyLinearVelocity = vel
		elseif off.Magnitude > K.CarryBreak then
			stop()
		else
			carry.lv.VectorVelocity = vel + off * K.Gain
		end
		return
	end
	if root.Anchored or humanoid.SeatPart then
		return
	end
	local x, y, z = toPlan(root.Position)
	local zone = Rules.zoneOf(edges, K, x, y, z, NET_BOTTOM, rootUp(humanoid, root))
	if zone ~= nil then
		begin(model, humanoid, root, zone)
	end
end)

-- ---------------------------------------------------------------- the gusts: sound and streaks at every character
local streakFolder = Instance.new("Folder")
streakFolder.Name = K.StreakFolder
streakFolder.Parent = workspace
local MATERIAL = Enum.Material[K.StreakMaterial]
local rng = Random.new()
local gusts = {} -- model -> { root, t0, g, audio, emitter, streaks = { { part, t0, base } }, owed }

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
	local humanoid = model:FindFirstChildOfClass(Names.Class.Humanoid)
	local root = if humanoid ~= nil then humanoid.RootPart else nil
	if root == nil then
		return
	end
	endGust(model)
	local audio = Instance.new("AudioPlayer")
	audio.Name = "UpdraftGust"
	audio.Asset = K.SoundAsset
	audio.Volume = 0
	audio.PlaybackSpeed = K.SoundPitchFrom
	audio.Parent = root
	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "UpdraftGustEmitter"
	emitter.DistanceAttenuationMode = Enum.DistanceAttenuationMode[K.SoundMode]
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

local function streak(root: BasePart)
	local part = Instance.new("Part")
	part.Name = "Streak"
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

RunService.RenderStepped:Connect(function(dt)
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

local function watch(model: Model)
	model:GetAttributeChangedSignal(K.GustAttribute):Connect(function()
		startGust(model)
	end)
end
local function joined(p: Player)
	p.CharacterAdded:Connect(watch)
	if p.Character ~= nil then
		watch(p.Character)
	end
end
Players.PlayerAdded:Connect(joined)
for _, p in Players:GetPlayers() do
	joined(p)
end
