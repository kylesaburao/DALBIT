-- The swing doors' prompt words (brief 22 item 39, the user: prompt words in capitals): at run start every swing door in
-- the Workspace (an instance holding a clone of the DoorSwing template, Kit.SwingDoors.ScriptName) has each
-- ProximityPrompt in it set to Kit.SwingDoors.ActionText. The Building's doors are built with their own words
-- (Walls.swing); this sets the live ones from Kit, so they need no rebuild. Mirror of
-- studio/services/ServerScriptService/DoorWords.server.luau in the project folder.
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local W = Kit.SwingDoors

for _, d in workspace:GetDescendants() do
	if d:IsA("Script") and d.Name == W.ScriptName and d.Parent then
		for _, p in d.Parent:GetDescendants() do
			if p:IsA("ProximityPrompt") then
				p.ActionText = W.ActionText
			end
		end
	end
end
