--!strict
-- The swing doors' prompt words (brief 22 item 39, the user: prompt words in capitals): at run start every swing door in
-- the Workspace (an instance holding a clone of the DoorSwing template, Kit.SwingDoors.ScriptName) has each
-- ProximityPrompt in it set to Kit.SwingDoors.ActionText. The Building's doors are built with their own words
-- (Walls.swing); this sets the live ones from Kit, so they need no rebuild. Mirror of
-- studio/services/ServerScriptService/DoorWords.server.luau in the project folder.
local ServerStorage = game:GetService("ServerStorage")

-- ServerStorage's contents exist before a server script runs, so the kit is reached by its static path
local Kit = require(ServerStorage.DalbitBuild.Kit)

-- the classes this script looks for
local CLASS = table.freeze({
	Script = "Script",
	Prompt = "ProximityPrompt",
})

local swing = Kit.SwingDoors

for _, d in workspace:GetDescendants() do
	local door = d.Parent
	if d:IsA(CLASS.Script) and d.Name == swing.ScriptName and door ~= nil then
		for _, p in door:GetDescendants() do
			if p:IsA(CLASS.Prompt) then
				local prompt = p :: ProximityPrompt
				prompt.ActionText = swing.ActionText
			end
		end
	end
end
