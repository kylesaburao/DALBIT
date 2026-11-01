--!strict
-- Starts the zone playlists, the ambience (phase 5d; Playlists and Ambience, the ModuleScripts beside it) and the
-- street's soundscape (brief 34; StreetAmbience, beside it). Script at ServerScriptService.DalbitSound.Sound.
-- Mirror of studio/sound/Sound.server.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local N = require(ReplicatedStorage.DalbitSound.SoundNames)
local StreetNames = require(ReplicatedStorage.DalbitSound.StreetSoundNames)
local folder = script.Parent :: Instance
-- the names this script needs before it has PlaceNames: the kit's folder (PlaceNames.Build owns it) and PlaceNames
local BOOT = table.freeze({
	Build = "DalbitBuild",
	PlaceNames = "PlaceNames",
})

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlaceNamesT = typeof(require(ServerStorage.DalbitBuild.PlaceNames))
type PlaylistsT = typeof(require(script.Parent.Playlists))
type AmbienceT = typeof(require(script.Parent.Ambience))
type StreetAmbienceT = typeof(require(script.Parent.StreetAmbience))

local Playlists = require(folder:WaitForChild(N.Module.Playlists)) :: PlaylistsT
Playlists.start()
-- A Studio and staff test hook, on the server only: setting ReplicatedStorage.SoundSync's attribute
-- Kit.Sound.Staff.SeekAttribute .. <zone> (a number of seconds) from the Server command bar seeks that zone's track
-- (Playlists.seek: seconds in, or from the end when negative), and the attribute is cleared; one holding anything but a
-- number is left as it is, with a warning
do
	local build = ServerStorage:WaitForChild(BOOT.Build)
	local P = require(build:WaitForChild(BOOT.PlaceNames)) :: PlaceNamesT
	local prefix = (require(build:WaitForChild(P.Kit)) :: KitT).Sound.Staff.SeekAttribute
	local config = ReplicatedStorage:WaitForChild(N.Inst.SoundSync)
	-- the server's lifetime: the hook stays as long as SoundSync does
	config.AttributeChanged:Connect(function(name: string)
		if string.sub(name, 1, #prefix) ~= prefix then
			return
		end
		local seconds = config:GetAttribute(name)
		if type(seconds) == "number" then
			config:SetAttribute(name, nil)
			Playlists.seek(string.sub(name, #prefix + 1), seconds)
		elseif seconds ~= nil then
			warn("DalbitSound.Sound: " .. name .. " needs a number of seconds, not " .. typeof(seconds) .. "; no seek")
		end
	end)
end
local Ambience = require(folder:WaitForChild(N.Module.Ambience)) :: AmbienceT
Ambience.start()
local StreetAmbience = require(folder:WaitForChild(StreetNames.Module.Ambience)) :: StreetAmbienceT
StreetAmbience.start()
