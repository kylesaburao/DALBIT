-- The ambience (phase 5d, README section 14; Kit.Sound), on the server: what the building's sound does while the
-- place runs, besides the playlists. Everything it sets is on Workspace.Dalbit.Building.Sound, built by Systems.Sound,
-- and replicates.
--   Walla (DECISIONS 5d-11): per Kit.Sound.Walla zone, its murmur's fader follows the number attribute WallaLevel
--     (0..1, set by 6a from the zone's seated count) on Sound_<zone>, eased between the floor (also while unset) and
--     full.
--   Rain (DECISIONS 5d-15): every Kit.Sound.Rain.interval seconds, the rain faders to the rain level, and the portal's
--     wind fader from its built (dry) volume up by level * windLift. The level is the sky's own function
--     (ReplicatedStorage.DalbitSky.RainLevel) on ReplicatedStorage.SkySync's RainStart and RainEnd, so sound and
--     visuals can't drift; 0 while either is missing.
--   One-shots (DECISIONS 5d-17): per oneShot zone with `every` (the lift ding, the kitchen bustle), one of its sounds
--     at random, every min..max seconds at random, unless that sound is still playing.
--   Chair scrape (DECISIONS 5d-17): whenever any Seat in the building gets an occupant, the next of the Scrape zone's
--     voices moves to the seat and plays one of its sounds.
--   Footsteps (DECISIONS 5d-9): Kit.Sound.Footsteps published for the clients (Footsteps, the client script) as
--     ReplicatedStorage.SoundSync.Footsteps, a Configuration: Interval, Probe, NpcTag and Npc<Name> per Npc value
--     (Mode by name); its child Materials, an attribute per material name holding its group's name; its child Groups,
--     a Configuration per group with Volume and Speed.
-- ModuleScript at ServerScriptService.DalbitSound.Ambience; the Script beside it calls start() after the playlists'.
-- Mirror of studio/sound/Ambience.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local S = Kit.Sound

local SCRAPE = "Scrape" -- the Kit.Sound.Zones entry whose voices sound where anyone sits

local Ambience = {}
local rng = Random.new()

local function walla(sound)
	local W = S.Walla
	local info = TweenInfo.new(W.ease, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	for zone, key in W.zones do
		local model = sound:WaitForChild("Sound_" .. zone)
		local fader = model:WaitForChild(key .. "Fader")
		local function apply()
			local set: any = model:GetAttribute(W.attribute)
			local level = if type(set) == "number" then math.clamp(set, 0, 1) else 0
			TweenService:Create(fader, info, { Volume = W.floor + level * (W.full - W.floor) }):Play()
		end
		model:GetAttributeChangedSignal(W.attribute):Connect(apply)
		apply()
	end
end

local function rain(sound)
	local R = S.Rain
	local faders, winds = {}, {}
	for zone, key in R.faders do
		table.insert(faders, sound:WaitForChild("Sound_" .. zone):WaitForChild(key .. "Fader"))
	end
	for zone, key in R.wind do
		local fader = sound:WaitForChild("Sound_" .. zone):WaitForChild(key .. "Fader")
		table.insert(winds, { fader = fader, dry = fader.Volume })
	end
	local rainLevel = require(ReplicatedStorage:WaitForChild("DalbitSky"):WaitForChild("RainLevel"))
	while true do
		local sync = ReplicatedStorage:FindFirstChild("SkySync")
		local level = if sync then rainLevel(sync, workspace:GetServerTimeNow()) else 0
		for _, fader in faders do
			fader.Volume = level
		end
		for _, w in winds do
			w.fader.Volume = w.dry + level * R.windLift
		end
		task.wait(R.interval)
	end
end

local function oneShots(sound)
	for name, zone in S.Zones do
		if zone.oneShot and zone.every then
			local model = sound:WaitForChild("Sound_" .. name)
			task.spawn(function()
				while true do
					task.wait(rng:NextNumber(zone.every[1], zone.every[2]))
					local player = model:FindFirstChild(zone.sounds[rng:NextInteger(1, #zone.sounds)])
					if player then
						-- a restart, whatever the server's playback state reads
						player:Stop()
						player.TimePosition = 0
						player:Play()
					end
				end
			end)
		end
	end
end

local function scrapes(sound, building)
	local zone = S.Zones[SCRAPE]
	local model = sound:WaitForChild("Sound_" .. SCRAPE)
	local voices = {}
	for i = 1, zone.voices do
		voices[i] = model:WaitForChild("Voice_" .. i)
	end
	local turn = 1
	local function sat(seat)
		local voice = voices[turn]
		turn = turn % #voices + 1
		voice.CFrame = CFrame.new(seat.Position)
		local player = voice:FindFirstChild(zone.sounds[rng:NextInteger(1, #zone.sounds)])
		if player then
			player:Stop()
			player.TimePosition = 0
			player:Play()
		end
	end
	local function watch(d)
		if d:IsA("Seat") then
			d:GetPropertyChangedSignal("Occupant"):Connect(function()
				if d.Occupant then
					sat(d)
				end
			end)
		end
	end
	for _, d in building:GetDescendants() do
		watch(d)
	end
	building.DescendantAdded:Connect(watch)
end

local function footsteps()
	local F = S.Footsteps
	local config = Instance.new("Configuration")
	config.Name = "Footsteps"
	config:SetAttribute("Interval", F.interval)
	config:SetAttribute("Probe", F.probe)
	config:SetAttribute("NpcTag", F.npcTag)
	for k, v in F.Npc do
		local value: any = v
		local kind = typeof(value)
		if kind == "EnumItem" then
			value = value.Name -- an attribute can't hold an Enum: the client looks it up by name
		end
		config:SetAttribute("Npc" .. k:sub(1, 1):upper() .. k:sub(2), value)
	end
	local materials = Instance.new("Configuration")
	materials.Name = "Materials"
	local groups = Instance.new("Configuration")
	groups.Name = "Groups"
	for name, g in F.Groups do
		local group = Instance.new("Configuration")
		group.Name = name
		group:SetAttribute("Volume", g.volume)
		group:SetAttribute("Speed", g.speed)
		group.Parent = groups
		for _, m in g.materials do
			materials:SetAttribute(m, name)
		end
	end
	materials.Parent = config
	groups.Parent = config
	config.Parent = ReplicatedStorage:WaitForChild("SoundSync")
end

function Ambience.start()
	footsteps()
	local building = workspace:WaitForChild("Dalbit"):WaitForChild("Building")
	local sound = building:WaitForChild("Sound")
	task.spawn(walla, sound)
	task.spawn(rain, sound)
	task.spawn(oneShots, sound)
	task.spawn(scrapes, sound, building)
end

return Ambience
