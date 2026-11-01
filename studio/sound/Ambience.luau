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
--   Ambience.walla(zone, level) is the owner's API for the house's seated count (studio/npc's Life): it sets the
--     zone's WallaLevel to level clamped to 0..1 (WallaRules.level). It never yields. A zone Kit.Sound.Walla doesn't
--     name, or one whose Sound_<zone> isn't built, is skipped with a warning once per zone.
--   A WallaLevel that isn't a number, a missing SkySync and a one-shot sound its zone's model lacks each warn once
--   (per zone, or once for SkySync), naming what was skipped.
--   Footsteps (DECISIONS 5d-9): Kit.Sound.Footsteps published for the clients (Footsteps, the client script) as
--     ReplicatedStorage.SoundSync.Footsteps, a Configuration: Interval, Probe, NpcTag and Npc<Name> per Npc value
--     (Mode by name); its child Materials, an attribute per material name holding its group's name; its child Groups,
--     a Configuration per group with Volume and Speed.
--   Ambience.start()              -- the ambience's loops and the footsteps' config; the Script beside it calls it
--   Ambience.walla(zone, level)   -- a walla zone's level, 0..1 (Kit.Sound.Walla.zones' keys); for studio/npc
-- Names: the Building's tree from PlaceNames (Root, Building, SoundPrefix) and BuildNames.Sound (Folder, FaderSuffix);
-- the sky's RainLevel and SkySync from SkyNames. The curves and picks are AmbienceRules' (rain, wind, one-shots) and
-- WallaRules' (the walla's level and volume).
-- ModuleScript at ServerScriptService.DalbitSound.Ambience; the Script beside it calls start() after the playlists'.
-- Mirror of studio/sound/Ambience.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

-- the modules' types from their static paths; the runtime requires below wait for them by name
type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlaceNamesT = typeof(require(ServerStorage.DalbitBuild.PlaceNames))
type BuildNamesT = typeof(require(ServerStorage.DalbitBuild.BuildNames))
type SkyNamesT = typeof(require(ReplicatedStorage.DalbitSky.SkyNames))
type RainLevelT = typeof(require(ReplicatedStorage.DalbitSky.RainLevel))

-- the names this module needs before it has the names tables: the kit's folder and PlaceNames in it (PlaceNames.Build
-- owns the first), and the sky's folder and its names module (SkyNames.Folder owns the first)
local BOOT = table.freeze({
	Build = "DalbitBuild",
	PlaceNames = "PlaceNames",
	BuildNames = "BuildNames",
	Sky = "DalbitSky",
	SkyNames = "SkyNames",
})

local build = ServerStorage:WaitForChild(BOOT.Build)
local P = require(build:WaitForChild(BOOT.PlaceNames)) :: PlaceNamesT
local B = require(build:WaitForChild(BOOT.BuildNames)) :: BuildNamesT
local Kit = require(build:WaitForChild(P.Kit)) :: KitT
local N = require(ReplicatedStorage.DalbitSound.SoundNames)
local WallaRules = require("./WallaRules")
local AmbienceRules = require("./AmbienceRules")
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
		local model = sound:WaitForChild(P.SoundPrefix .. zone)
		local fader = model:WaitForChild(key .. B.Sound.FaderSuffix)
		local function apply()
			local set = model:GetAttribute(W.attribute)
			if not WallaRules.isLevel(set) then
				warnOnce(
					"walla " .. zone,
					model:GetFullName() .. "'s " .. W.attribute .. " is not a number; its murmur stays at the floor"
				)
			end
			local volume = WallaRules.volume(WallaRules.level(set), W.floor, W.full)
			TweenService:Create(fader, info, { Volume = volume }):Play()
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
		table.insert(
			faders,
			sound:WaitForChild(P.SoundPrefix .. zone):WaitForChild(key .. B.Sound.FaderSuffix) :: AudioFader
		)
	end
	for zone, key in R.wind do
		local fader = sound:WaitForChild(P.SoundPrefix .. zone):WaitForChild(key .. B.Sound.FaderSuffix) :: AudioFader
		table.insert(winds, { fader = fader, dry = fader.Volume })
	end
	local sky = ReplicatedStorage:WaitForChild(BOOT.Sky)
	local SkyNames = require(sky:WaitForChild(BOOT.SkyNames)) :: SkyNamesT
	local rainLevel = require(sky:WaitForChild(SkyNames.Module.RainLevel)) :: RainLevelT
	-- Kit.Sound.Rain.interval's cadence: the level is a function of the server clock, with no event to follow
	while true do
		local sync = ReplicatedStorage:FindFirstChild(SkyNames.Inst.SkySync)
		if sync == nil then
			warnOnce("skysync", "no ReplicatedStorage.SkySync; the rain stays silent until it is there")
		end
		local level =
			AmbienceRules.rainLevel(if sync ~= nil then rainLevel(sync, workspace:GetServerTimeNow()) else nil)
		for _, fader in faders do
			fader.Volume = level
		end
		for _, w in winds do
			w.fader.Volume = AmbienceRules.wind(w.dry, level, R.windLift)
		end
		task.wait(R.interval)
	end
end

local function oneShots(sound: Instance)
	for name, zone in S.Zones do
		local every = zone.every
		if AmbienceRules.isOneShot(zone) and every ~= nil then
			local model = sound:WaitForChild(P.SoundPrefix .. name)
			task.spawn(function()
				-- a random wait of every[1]..every[2] seconds between plays: a timer, with no event to follow
				while true do
					task.wait(AmbienceRules.oneShotWait(every, rng:NextNumber()))
					local key = AmbienceRules.oneShotPick(zone.sounds, rng:NextNumber())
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
	local sound = workspace:WaitForChild(P.Root):WaitForChild(P.Building):WaitForChild(B.Sound.Folder)
	task.spawn(walla, sound)
	task.spawn(rain, sound)
	task.spawn(oneShots, sound)
end

-- the zone's built model (Building.Sound.Sound_<zone>), found without yielding; nil while any of its tree is missing
local function wallaModel(zone: string): Instance?
	local root = workspace:FindFirstChild(P.Root)
	local building = if root ~= nil then root:FindFirstChild(P.Building) else nil
	local sound = if building ~= nil then building:FindFirstChild(B.Sound.Folder) else nil
	return if sound ~= nil then sound:FindFirstChild(P.SoundPrefix .. zone) else nil
end

function Ambience.walla(zone: string, level: number)
	local W = S.Walla
	if not WallaRules.isZone(W.zones, zone) then
		warnOnce("walla zone " .. zone, "no walla zone " .. zone .. " in Kit.Sound.Walla; its level is skipped")
		return
	end
	local model = wallaModel(zone)
	if model == nil then
		warnOnce(
			"walla model " .. zone,
			"no "
				.. table.concat({ P.Root, P.Building, B.Sound.Folder, P.SoundPrefix .. zone }, ".")
				.. "; its walla level is skipped"
		)
		return
	end
	model:SetAttribute(W.attribute, WallaRules.level(level))
end

return Ambience
