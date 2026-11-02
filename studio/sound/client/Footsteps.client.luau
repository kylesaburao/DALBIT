--!strict
-- Footsteps by floor material (phase 5d, DECISIONS 5d-9; README section 14), on each client, for every player's
-- character and every model tagged NpcTag (6a's NPCs). The footstep is Roblox's own: a player's is the Running sound
-- RbxCharacterSounds makes in its root part on each client (a Sound, or an AudioPlayer under the new character
-- sounds API); RbxCharacterSounds only starts and stops it, so this script sets its Volume and PlaybackSpeed. Every
-- Interval seconds it reads the material under each character (Humanoid.FloorMaterial, or while that reads Air a ray
-- Probe studs past the feet) and, when the material's group (SoundSync.Footsteps.Materials) changes, sets the sound
-- to that group's Volume and Speed times the sound's own, as first seen; a material in no group keeps the sound's
-- own. A tagged NPC has no RbxCharacterSounds, so it gets its own Running AudioPlayer from the engine's footstep file
-- (NpcAsset, NpcVolume, NpcSpeed) on an emitter in its root part (NpcMode, NpcNear, NpcFar), played while it moves
-- faster than NpcMoving over a floor and isn't seated (NpcMode is read on each NPC sound; a name Roblox has no mode for
-- warns once and keeps the emitter's default). The sound's own volume and speed are kept on it (OwnVolume, OwnSpeed)
-- the first time it is seen, so a record made again for the same sound starts from them, never from a scaled one. A
-- model's record lives while the model is in the round (FootstepRoster): each round drops the records of the models it
-- no longer walks over (a character respawned or gone, an NPC destroyed or streamed out). Nothing it sets replicates.
-- Values: Kit.Sound.Footsteps, published by the server (Ambience). It reads every Interval seconds (Kit's cadence: FloorMaterial reads Air
-- in flight, and an NPC's moving needs its speed, so it samples rather than follows events); a published value that
-- isn't a number stops it with a warning.
-- In rain (brief 34 item 6; WetSteps): a character on an outdoor floor with no roof over it steps in the wet group
-- (WetSteps.GROUP, its VOLUME and SPEED, in place of the material's group) over a quiet splash bed that plays while its
-- footstep plays; the rain starting or stopping changes the group as a new floor does.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSound.Footsteps. Mirror of
-- studio/sound/client/Footsteps.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- the names module's own name: the one name this script needs before it has the names
local SOUND_NAMES = "SoundNames"
type SoundNamesT = typeof(require(script.Parent.SoundNames))
local N = require((script.Parent :: Instance):WaitForChild(SOUND_NAMES)) :: SoundNamesT
local WetSteps = require("./WetSteps")
local FootstepRoster = require("./FootstepRoster")

local config = ReplicatedStorage:WaitForChild(N.Inst.SoundSync):WaitForChild(N.Inst.Footsteps)
local materials = config:WaitForChild(N.Inst.Materials)
local groups = config:WaitForChild(N.Inst.Groups)
local interval = config:GetAttribute(N.Attr.Interval)
local probe = config:GetAttribute(N.Attr.Probe)
local tag = config:GetAttribute(N.Attr.NpcTag)
local moving = config:GetAttribute(N.Attr.NpcMoving)
if type(interval) ~= "number" or type(probe) ~= "number" or type(tag) ~= "string" or type(moving) ~= "number" then
	warn(
		"DalbitSound.Footsteps: SoundSync.Footsteps lacks its Interval, Probe, NpcTag or NpcMoving; no footstep sounds"
	)
	return
end
local wet = WetSteps.new(config.Parent :: Instance)

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

-- one character model's footsteps: its humanoid, root, footstep sound (a player's Sound or AudioPlayer from
-- RbxCharacterSounds, or an NPC's own AudioPlayer: typed any, as the two classes share Volume and PlaybackSpeed but
-- not one type), the sound's own volume and speed, its group (WetSteps.GROUP while wet), whether the sound is this
-- script's (an NPC's), and its wet record
type Follow = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	own: boolean,
	sound: any,
	volume: number,
	speed: number,
	group: string?,
	wet: WetSteps.State,
}

-- per character model, while the model is in the round (swept after each round)
local states = FootstepRoster.new() :: FootstepRoster.Roster<Model, Follow>

-- the emitter's attenuation mode NpcMode names, read on each NPC sound so the Configuration can be tuned live; a name
-- Roblox lacks warns once and leaves the emitter's own default mode
local modeWarned = false
local function npcMode(): Enum.DistanceAttenuationMode?
	local name = config:GetAttribute(N.Attr.NpcMode)
	local mode = if type(name) == "string" then Enum.DistanceAttenuationMode:FromName(name) else nil
	if mode == nil and not modeWarned then
		modeWarned = true
		warn(
			"DalbitSound.Footsteps: SoundSync.Footsteps' NpcMode "
				.. tostring(name)
				.. " is no DistanceAttenuationMode; NPC footsteps keep the emitter's default"
		)
	end
	return mode
end

-- an NPC's own running sound, wired to an emitter in its root part
local function npcSound(root: BasePart): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Name = N.Inst.Running
	player.Asset = config:GetAttribute(N.Attr.NpcAsset)
	player.Volume = config:GetAttribute(N.Attr.NpcVolume)
	player.PlaybackSpeed = config:GetAttribute(N.Attr.NpcSpeed)
	player.Looping = true
	player.Parent = root
	local e = Instance.new("AudioEmitter")
	e.Name = N.Inst.RunningEmitter
	local mode = npcMode()
	if mode ~= nil then
		e.DistanceAttenuationMode = mode
	end
	e.DistanceAttenuationBounds =
		NumberRange.new(config:GetAttribute(N.Attr.NpcNear), config:GetAttribute(N.Attr.NpcFar))
	e.Parent = root
	local w = Instance.new("Wire")
	w.SourceInstance = player
	w.TargetInstance = e
	w.Parent = player
	return player
end

-- the sound's own volume and speed: kept on it the first time it is seen, so a record made again for the same sound
-- (its model back in the round) never reads the group's multiple as its own
local function ownValues(s: any): (number, number)
	local volume, speed = s:GetAttribute(N.Attr.OwnVolume), s:GetAttribute(N.Attr.OwnSpeed)
	if type(volume) == "number" and type(speed) == "number" then
		return volume, speed
	end
	s:SetAttribute(N.Attr.OwnVolume, s.Volume)
	s:SetAttribute(N.Attr.OwnSpeed, s.PlaybackSpeed)
	return s.Volume, s.PlaybackSpeed
end

local function follow(model: Model, own: boolean): Follow?
	-- touched first, so a model in the round keeps its record while its body isn't there yet
	local kept = FootstepRoster.touch(states, model)
	local humanoid = model:FindFirstChildOfClass(N.Class.Humanoid) :: Humanoid?
	local root = if humanoid ~= nil then humanoid.RootPart else nil
	if humanoid == nil or root == nil then
		return nil -- not spawned yet, or a model without a body: nothing to follow until it has one
	end
	local f: Follow
	if kept ~= nil and kept.root == root then
		f = kept
	else
		f = {
			model = model,
			humanoid = humanoid,
			root = root,
			own = own,
			sound = nil,
			volume = 1,
			speed = 1,
			group = nil,
			wet = WetSteps.state(),
		}
		FootstepRoster.set(states, model, f)
	end
	if not (f.sound ~= nil and f.sound.Parent == root) then
		-- RbxCharacterSounds makes a player's after the character spawns, and makes it again on a rebind
		f.sound, f.group = nil, nil
		local s: any = root:FindFirstChild(N.Inst.Running)
		if s == nil and own then
			s = npcSound(root)
		end
		if s ~= nil then
			f.sound = s
			f.volume, f.speed = ownValues(s)
			-- no group yet: the sound's own, until step sets the floor's
			s.Volume, s.PlaybackSpeed = f.volume, f.speed
		end
	end
	return if f.sound ~= nil then f else nil
end

local function floorMaterial(c: Follow): Enum.Material?
	local m = c.humanoid.FloorMaterial
	if m ~= Enum.Material.Air then
		return m
	end
	params.FilterDescendantsInstances = { c.model }
	local reach = c.humanoid.HipHeight + c.root.Size.Y / 2 + probe
	local hit = workspace:Raycast(c.root.Position, Vector3.new(0, -reach, 0), params)
	return if hit ~= nil then hit.Material else nil
end

-- the group's volume and speed multiples: the wet group's, a published group's, or nil for the sound's own
local function groupValues(group: string?): (any, any)
	if group == WetSteps.GROUP then
		return WetSteps.VOLUME, WetSteps.SPEED
	end
	local g = if group ~= nil then groups:FindFirstChild(group) else nil
	if g == nil then
		return nil, nil
	end
	return g:GetAttribute(N.Attr.Volume), g:GetAttribute(N.Attr.Speed)
end

local function step(c: Follow)
	local m = floorMaterial(c)
	local isWet = m ~= nil and wet.isWet(c.wet, c.model, c.root)
	if m ~= nil then
		local found = materials:GetAttribute(m.Name)
		local group = if isWet then WetSteps.GROUP elseif type(found) == "string" then found else nil
		if group ~= c.group then
			c.group = group
			-- no group: the sound's own (a multiple of 1)
			local volume, speed = groupValues(group)
			c.sound.Volume = c.volume * (if volume ~= nil then volume else 1)
			c.sound.PlaybackSpeed = c.speed * (if speed ~= nil then speed else 1)
		end
	end
	if c.own then
		local v = c.root.AssemblyLinearVelocity
		-- the horizontal speed, squared on both sides: no allocation per check
		local walking = m ~= nil and not c.humanoid.Sit and v.X * v.X + v.Z * v.Z > moving * moving
		if walking and not c.sound.IsPlaying then
			c.sound:Play()
		elseif not walking and c.sound.IsPlaying then
			c.sound:Stop()
		end
	end
	wet.layer(c.wet, c.root, isWet and c.sound.IsPlaying)
end

while true do
	wet.begin()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local c = if character ~= nil then follow(character, false) else nil
		if c ~= nil then
			step(c)
		end
	end
	for _, model in CollectionService:GetTagged(tag) do
		local c = if model:IsA("Model") then follow(model, true) else nil
		if c ~= nil then
			step(c)
		end
	end
	FootstepRoster.sweep(states)
	task.wait(interval)
end
