--!strict
-- The weather sounds on each client (brief 34 items 4 and 5; README section 14): the thunder after each lightning
-- flash (ThunderSound), the drone show's swarm hum (DroneHum) and the busker's guitar (BuskerSound), wired here. Their
-- players, filter and output sit in a local folder under SoundService (Inst.ClientFolder), so the Mixer puts them in
-- the ambience group (its DefaultGroup); nothing here replicates. The places come from the server's SoundSync.Weather
-- (ServerScriptService.DalbitSound.WeatherSound) through WeatherPlace; it waits for them, warning once after
-- Config.PublishWait seconds. The listener is the character's root (SoundService.DefaultListenerLocation is the
-- character), else the camera. Every part lives as long as the client. The wet footsteps are the Footsteps script's
-- (WetSteps). Values: WeatherSoundConfig; names: WeatherSoundNames, and the sky's SkySync from SkyNames.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSound.WeatherSound. Mirror of
-- studio/sound/client/WeatherSound.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local SkyNames = require("../DalbitSky/SkyNames")
local Config = require("./WeatherSoundConfig")
local N = require("./WeatherSoundNames")
local WeatherPlace = require("./WeatherPlace")
local ThunderSound = require("./ThunderSound")
local DroneHum = require("./DroneHum")
local BuskerSound = require("./BuskerSound")

-- the sound system's names' type from its static path; the runtime require below waits for it by name
type SoundNamesT = typeof(require(ReplicatedStorage.DalbitSound.SoundNames))
-- the names module's own name: the one name this script needs before it has the names
local SOUND_NAMES = "SoundNames"
local SN = require((script.Parent :: Instance):WaitForChild(SOUND_NAMES)) :: SoundNamesT

local folder = Instance.new("Folder")
folder.Name = N.Inst.ClientFolder
folder.Parent = SoundService

local function listener(): Vector3?
	local character = Players.LocalPlayer.Character
	local root = if character ~= nil then character.PrimaryPart else nil
	if root ~= nil then
		return root.Position
	end
	local camera = workspace.CurrentCamera
	return if camera ~= nil then camera.CFrame.Position else nil
end

-- the busker needs nothing published
BuskerSound.start({ folder = folder })

local skySync = ReplicatedStorage:WaitForChild(SkyNames.Inst.SkySync)
local soundSync = ReplicatedStorage:WaitForChild(SN.Inst.SoundSync)
local place = WeatherPlace.new(soundSync)
ThunderSound.start({
	sync = skySync,
	folder = folder,
	areaAt = place.areaAt,
	roofedAt = place.roofedAt,
	listener = listener,
})

local weather = soundSync:WaitForChild(N.Inst.Weather, Config.PublishWait)
if weather == nil then
	warn(
		"DalbitSound.WeatherSound: SoundSync has no Weather after "
			.. Config.PublishWait
			.. " s; the drone hum waits for it"
	)
	weather = soundSync:WaitForChild(N.Inst.Weather)
end
DroneHum.start({ sync = skySync, hum = (weather :: Instance):WaitForChild(N.Inst.Hum), folder = folder })
