--!strict
-- HUD overlap gate (docs/ops/ui-loop.md stage 4; run with execute_luau on the Play CLIENT; read-only): the engine's real
-- layout of the open screen as a pass or fail, run by every capture Play run at each viewport and state. The check is
-- the kit's, PlayKitHud.hudOverlap (its header is the contract: what a leaf, a pane and a fault are, and the reply
-- { verdict, lines }); the maths is HudOverlapRules (studio/player/tests/hud_overlap.luau). This paste calls it.
-- Needs the kit's client half staged first: on the server, PlayKit.open() then PlayKit.stageClient() (PlayKit's header).
-- Usage: paste this file into execute_luau on the Play client with its last line `return check` replaced by the call,
--   return check("<ScreenGui>")                      a ScreenGui in PlayerGui by name
--   return check("<ScreenGui>.<Frame>", { "<Name>" }) a root GuiObject by its path from PlayerGui as it stands then,
--                                                    skipping every subtree, at any depth, whose root is named <Name>
-- or call the staged module directly: return require(game:GetService("Players").LocalPlayer.PlayerGui.DalbitPlayKitClient.PlayKitHud).hudOverlap("<ScreenGui>")
type Hud = typeof(require(game.ServerStorage.DalbitPlayKit.PlayKitHud))

-- the staged folder's and module's names (PlayKitNames.ClientFolder, PlayKitNames.ClientModules) and PlayerGui's class:
-- a paste can't read PlayKitNames before it has found the folder that holds it
local PLAYER_GUI, STAGED_FOLDER, HUD_MODULE = "PlayerGui", "DalbitPlayKitClient", "PlayKitHud"

local playerGui = game:GetService("Players").LocalPlayer:FindFirstChildOfClass(PLAYER_GUI)
local staged = if playerGui ~= nil then playerGui:FindFirstChild(STAGED_FOLDER) else nil
local module = if staged ~= nil then staged:FindFirstChild(HUD_MODULE) else nil
if module == nil then
	error(
		"hud_overlap: the kit's client half is not staged; run PlayKit.open() and PlayKit.stageClient() on the server first"
	)
end
local hud = require(module :: ModuleScript) :: Hud

local check = hud.hudOverlap

return check
