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
-- A Studio and staff test hook, on the server only: ReplicatedStorage.SoundSync's attributes, set from the Server command
-- bar, act on the live Playlists and are then cleared:
--   Kit.Sound.Staff.SeekAttribute .. <zone> (a number of seconds) seeks that zone's track (Playlists.seek: seconds in,
--   or from the end when negative);
--   Kit.Sound.Staff.PickAttribute .. <zone> (a track key string) plays that track in the zone (Playlists.pick).
-- One holding anything else is left as it is, with a warning
do
	local build = ServerStorage:WaitForChild(BOOT.Build)
	local P = require(build:WaitForChild(BOOT.PlaceNames)) :: PlaceNamesT
	local staff = (require(build:WaitForChild(P.Kit)) :: KitT).Sound.Staff
	local seekPrefix, pickPrefix = staff.SeekAttribute, staff.PickAttribute
	local config = ReplicatedStorage:WaitForChild(N.Inst.SoundSync)
	-- the server's lifetime: the hook stays as long as SoundSync does
	config.AttributeChanged:Connect(function(name: string)
		local isSeek = string.sub(name, 1, #seekPrefix) == seekPrefix
		if not isSeek and string.sub(name, 1, #pickPrefix) ~= pickPrefix then
			return
		end
		local value = config:GetAttribute(name)
		if value == nil then
			return
		end
		if isSeek then
			if type(value) == "number" then
				config:SetAttribute(name, nil)
				Playlists.seek(string.sub(name, #seekPrefix + 1), value)
			else
				warn(
					"DalbitSound.Sound: " .. name .. " needs a number of seconds, not " .. typeof(value) .. "; no seek"
				)
			end
		elseif type(value) == "string" then
			config:SetAttribute(name, nil)
			Playlists.pick(string.sub(name, #pickPrefix + 1), value)
		else
			warn("DalbitSound.Sound: " .. name .. " needs a track key string, not " .. typeof(value) .. "; no pick")
		end
	end)
end
local Ambience = require(folder:WaitForChild(N.Module.Ambience)) :: AmbienceT
Ambience.start()
local StreetAmbience = require(folder:WaitForChild(StreetNames.Module.Ambience)) :: StreetAmbienceT
StreetAmbience.start()
