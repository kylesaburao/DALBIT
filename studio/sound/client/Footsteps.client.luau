-- Footsteps by floor material (phase 5d, DECISIONS 5d-9; README section 14), on each client, for every player's
-- character and every model tagged NpcTag (6a's NPCs). The footstep is Roblox's own: a player's is the Running sound
-- RbxCharacterSounds makes in its root part on each client (a Sound, or an AudioPlayer under the new character
-- sounds API); RbxCharacterSounds only starts and stops it, so this script sets its Volume and PlaybackSpeed. Every
-- Interval seconds it reads the material under each character (Humanoid.FloorMaterial, or while that reads Air a ray
-- Probe studs past the feet) and, when the material's group (SoundSync.Footsteps.Materials) changes, sets the sound
-- to that group's Volume and Speed times the sound's own, as first seen; a material in no group keeps the sound's
-- own. A tagged NPC has no RbxCharacterSounds, so it gets its own Running AudioPlayer from the engine's footstep file
-- (NpcAsset, NpcVolume, NpcSpeed) on an emitter in its root part (NpcMode, NpcNear, NpcFar), played while it moves
-- faster than NpcMoving over a floor and isn't seated. Nothing it sets replicates. Values: Kit.Sound.Footsteps,
-- published by the server (Ambience).
-- Script (RunContext Client) at ReplicatedStorage.DalbitSound.Footsteps. Mirror of
-- studio/sound/client/Footsteps.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local config = ReplicatedStorage:WaitForChild("SoundSync"):WaitForChild("Footsteps")
local materials = config:WaitForChild("Materials")
local groups = config:WaitForChild("Groups")
local interval = config:GetAttribute("Interval")
local probe = config:GetAttribute("Probe")
local tag = config:GetAttribute("NpcTag")
local moving = config:GetAttribute("NpcMoving")

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

-- per character model: its humanoid, root, footstep sound, the sound's own volume and speed, its group, and whether
-- the sound is this script's (an NPC's)
local states = setmetatable({}, { __mode = "k" })

-- an NPC's own running sound, wired to an emitter in its root part
local function npcSound(root)
	local player = Instance.new("AudioPlayer")
	player.Name = "Running"
	player.Asset = config:GetAttribute("NpcAsset")
	player.Volume = config:GetAttribute("NpcVolume")
	player.PlaybackSpeed = config:GetAttribute("NpcSpeed")
	player.Looping = true
	player.Parent = root
	local e = Instance.new("AudioEmitter")
	e.Name = "RunningEmitter"
	e.DistanceAttenuationMode = Enum.DistanceAttenuationMode[config:GetAttribute("NpcMode")]
	e.DistanceAttenuationBounds = NumberRange.new(config:GetAttribute("NpcNear"), config:GetAttribute("NpcFar"))
	e.Parent = root
	local w = Instance.new("Wire")
	w.SourceInstance = player
	w.TargetInstance = e
	w.Parent = player
	return player
end

local function follow(model, own)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not root then
		return nil
	end
	local c = states[model]
	if not c or c.root ~= root then
		c = { model = model, humanoid = humanoid, root = root, own = own }
		states[model] = c
	end
	if not (c.sound and c.sound.Parent == root) then
		-- RbxCharacterSounds makes a player's after the character spawns, and makes it again on a rebind
		c.sound, c.group = nil, nil
		local s = root:FindFirstChild("Running") or (own and npcSound(root))
		if s then
			c.sound, c.volume, c.speed = s, s.Volume, s.PlaybackSpeed
		end
	end
	return c.sound and c
end

local function floorMaterial(c)
	local m = c.humanoid.FloorMaterial
	if m ~= Enum.Material.Air then
		return m
	end
	params.FilterDescendantsInstances = { c.model }
	local reach = c.humanoid.HipHeight + c.root.Size.Y / 2 + probe
	local hit = workspace:Raycast(c.root.Position, Vector3.new(0, -reach, 0), params)
	return hit and hit.Material
end

local function step(c)
	local m = floorMaterial(c)
	if m then
		local group = materials:GetAttribute(m.Name)
		if group ~= c.group then
			c.group = group
			local g = group and groups:FindFirstChild(group)
			-- no group: the sound's own (a multiple of 1)
			c.sound.Volume = c.volume * (g and g:GetAttribute("Volume") or 1)
			c.sound.PlaybackSpeed = c.speed * (g and g:GetAttribute("Speed") or 1)
		end
	end
	if c.own then
		local v = c.root.AssemblyLinearVelocity
		local walking = m ~= nil and not c.humanoid.Sit and Vector3.new(v.X, 0, v.Z).Magnitude > moving
		if walking and not c.sound.IsPlaying then
			c.sound:Play()
		elseif not walking and c.sound.IsPlaying then
			c.sound:Stop()
		end
	end
end

while true do
	for _, player in Players:GetPlayers() do
		local c = player.Character and follow(player.Character, false)
		if c then
			step(c)
		end
	end
	for _, model in CollectionService:GetTagged(tag) do
		local c = model:IsA("Model") and follow(model, true)
		if c then
			step(c)
		end
	end
	task.wait(interval)
end
