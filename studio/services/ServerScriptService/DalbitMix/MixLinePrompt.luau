--!strict
-- MixLinePrompt: the console's ProximityPrompt (docs/detail-notes/61/dj-workflow.md section 1: JOIN DJ LINE, LEAVE DJ LINE and
-- TAKE THE DECKS on the console front). Roblox glue; requires MixLineConfig, MixLineNames and MixNames. One invisible part at a
-- booth's prompt point (MixVenue: the JOIN point, and the decks where the booth has a deck prompt; at a standing player's middle),
-- one prompt on it named MixLineNames.Console.Prompt, made at run time (the built console is the place's own). The prompt is
-- shared by every player, so its ActionText is the join words; what a press does is the server's state for the presser
-- (MixLineAct.prompt), and each player's own words are the Player attribute MixLineNames.Mine.Action, which the client's line
-- HUD puts on every console prompt it shows that player.
--   MixLinePrompt.create(parent, name, at, onPress) -> () -> ()   the part named `name` (a MixLineNames.Console part name) at the
--       world position `at` under `parent`; onPress(player) on a press; returns the destroy
-- ModuleScript at ServerScriptService.DalbitMix.MixLinePrompt.
local MixLineConfig = require("../../ReplicatedStorage/DalbitMix/MixLineConfig")
local MixLineNames = require("../../ReplicatedStorage/DalbitMix/MixLineNames")
local MixNames = require("../../ReplicatedStorage/DalbitMix/MixNames")

local MixLinePrompt = {}

function MixLinePrompt.create(parent: Instance, name: string, at: Vector3, onPress: (player: Player) -> ()): () -> ()
	local size = MixLineConfig.Prompt.PartSize
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.new(size, size, size)
	part.Position = at
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = MixLineNames.Console.Prompt
	prompt.ActionText = MixNames.Words.JoinLine
	prompt.HoldDuration = MixLineConfig.Prompt.HoldSeconds
	prompt.MaxActivationDistance = MixLineConfig.Prompt.Distance
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	local connection = prompt.Triggered:Connect(onPress)
	part.Parent = parent
	return function()
		connection:Disconnect()
		part:Destroy()
	end
end

return table.freeze(MixLinePrompt)
