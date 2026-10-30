-- Starts the zone playlists and the ambience (phase 5d; Playlists and Ambience, the ModuleScripts beside it). Script
-- at ServerScriptService.DalbitSound.Sound. Mirror of studio/sound/Sound.server.luau in the project folder.
require(script.Parent:WaitForChild("Playlists")).start()
require(script.Parent:WaitForChild("Ambience")).start()
