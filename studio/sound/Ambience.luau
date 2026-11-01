--!strict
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
--     at random, every min..max seconds at random, played from its start (a sound still playing restarts).
--   Nothing sounds when someone sits (DECISIONS 5d-20).
--   A WallaLevel that isn't a number, a missing SkySync and a one-shot sound its zone's model lacks each warn once
--   (per zone, or once for SkySync), naming what was skipped.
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
local N = require(ReplicatedStorage.DalbitSound.SoundNames)
local S = Kit.Sound

local Ambience = {}
local rng = Random.new()

-- each reason a skip or fallback warns for, warned once
local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if warned[key] == nil then
		warned[key] = true
		warn("DalbitSound.Ambience: " .. message)
	end
end

local function walla(sound: Instance)
	local W = S.Walla
	local info = TweenInfo.new(W.ease, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	for zone, key in W.zones do
		local model = sound:WaitForChild("Sound_" .. zone)
		local fader = model:WaitForChild(key .. "Fader")
		local function apply()
			local set = model:GetAttribute(W.attribute)
			if set ~= nil and type(set) ~= "number" then
				warnOnce(
					"walla " .. zone,
					model:GetFullName() .. "'s " .. W.attribute .. " is not a number; its murmur stays at the floor"
				)
			end
			local level = if type(set) == "number" then math.clamp(set, 0, 1) else 0
			TweenService:Create(fader, info, { Volume = W.floor + level * (W.full - W.floor) }):Play()
		end
		-- the server's lifetime: the zone's model is built once and never replaced while the place runs
		model:GetAttributeChangedSignal(W.attribute):Connect(apply)
		apply()
	end
end

type Wind = { fader: AudioFader, dry: number }

local function rain(sound: Instance)
	local R = S.Rain
	local faders: { AudioFader } = {}
	local winds: { Wind } = {}
	for zone, key in R.faders do
		table.insert(faders, sound:WaitForChild("Sound_" .. zone):WaitForChild(key .. "Fader") :: AudioFader)
	end
	for zone, key in R.wind do
		local fader = sound:WaitForChild("Sound_" .. zone):WaitForChild(key .. "Fader") :: AudioFader
		table.insert(winds, { fader = fader, dry = fader.Volume })
	end
	local rainLevel = require(ReplicatedStorage:WaitForChild("DalbitSky"):WaitForChild("RainLevel"))
	-- Kit.Sound.Rain.interval's cadence: the level is a function of the server clock, with no event to follow
	while true do
		local sync = ReplicatedStorage:FindFirstChild("SkySync")
		if sync == nil then
			warnOnce("skysync", "no ReplicatedStorage.SkySync; the rain stays silent until it is there")
		end
		local level = if sync ~= nil then rainLevel(sync, workspace:GetServerTimeNow()) else 0
		for _, fader in faders do
			fader.Volume = level
		end
		for _, w in winds do
			w.fader.Volume = w.dry + level * R.windLift
		end
		task.wait(R.interval)
	end
end

local function oneShots(sound: Instance)
	for name, zone in S.Zones do
		if zone.oneShot and zone.every ~= nil then
			local model = sound:WaitForChild("Sound_" .. name)
			task.spawn(function()
				-- a random wait of every[1]..every[2] seconds between plays: a timer, with no event to follow
				while true do
					task.wait(rng:NextNumber(zone.every[1], zone.every[2]))
					local key = zone.sounds[rng:NextInteger(1, #zone.sounds)]
					local player = model:FindFirstChild(key) :: AudioPlayer?
					if player ~= nil then
						-- a restart, whatever the server's playback state reads
						player:Stop()
						player.TimePosition = 0
						player:Play()
					else
						warnOnce(
							"oneshot " .. name .. " " .. key,
							model:GetFullName() .. " has no " .. key .. "; that one-shot is skipped"
						)
					end
				end
			end)
		end
	end
end

local function footsteps()
	local F = S.Footsteps
	local config = Instance.new("Configuration")
	config.Name = N.Inst.Footsteps
	config:SetAttribute(N.Attr.Interval, F.interval)
	config:SetAttribute(N.Attr.Probe, F.probe)
	config:SetAttribute(N.Attr.NpcTag, F.npcTag)
	for k, v in F.Npc do
		local value: any = v
		local kind = typeof(value)
		if kind == "EnumItem" then
			value = value.Name -- an attribute can't hold an Enum: the client looks it up by name
		end
		config:SetAttribute(N.npc(k), value)
	end
	local materials = Instance.new("Configuration")
	materials.Name = N.Inst.Materials
	local groups = Instance.new("Configuration")
	groups.Name = N.Inst.Groups
	for name, g in F.Groups do
		local group = Instance.new("Configuration")
		group.Name = name
		group:SetAttribute(N.Attr.Volume, g.volume)
		group:SetAttribute(N.Attr.Speed, g.speed)
		group.Parent = groups
		for _, m in g.materials do
			materials:SetAttribute(m, name)
		end
	end
	materials.Parent = config
	groups.Parent = config
	config.Parent = ReplicatedStorage:WaitForChild(N.Inst.SoundSync)
end

function Ambience.start()
	footsteps()
	local sound = workspace:WaitForChild("Dalbit"):WaitForChild("Building"):WaitForChild("Sound")
	task.spawn(walla, sound)
	task.spawn(rain, sound)
	task.spawn(oneShots, sound)
end

return Ambience
