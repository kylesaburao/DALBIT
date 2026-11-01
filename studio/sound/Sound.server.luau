-- Starts the zone playlists and the ambience (phase 5d; Playlists and Ambience, the ModuleScripts beside it). Script
-- at ServerScriptService.DalbitSound.Sound. Mirror of studio/sound/Sound.server.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local N = require(ReplicatedStorage.DalbitSound.SoundNames)
local folder = script.Parent

local Playlists = require(folder:WaitForChild(N.Module.Playlists))
Playlists.start()
-- A Studio and staff test hook, on the server only: setting ReplicatedStorage.SoundSync's attribute
-- Kit.Sound.Staff.SeekAttribute .. <zone> (a number of seconds) from the Server command bar seeks that zone's track
-- (Playlists.seek: seconds in, or from the end when negative), and the attribute is cleared
do
	local prefix = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit")).Sound.Staff.SeekAttribute
	local config = ReplicatedStorage:WaitForChild(N.Inst.SoundSync)
	config.AttributeChanged:Connect(function(name)
		local seconds = config:GetAttribute(name)
		if string.sub(name, 1, #prefix) == prefix and type(seconds) == "number" then
			config:SetAttribute(name, nil)
			Playlists.seek(string.sub(name, #prefix + 1), seconds)
		end
	end)
end
require(folder:WaitForChild(N.Module.Ambience)).start()
