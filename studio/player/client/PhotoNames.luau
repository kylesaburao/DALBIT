--!strict
-- Photo mode's names (README section 28; Kit.PhotoMode): every name PhotoMode.server and PhotoCamera find or make, so
-- neither writes one as a literal. They require their modules by path (require("./PhotoRules")), which keeps the
-- modules' types. Pure Luau: no Roblox API, so the offline tests read it too. Its own names are the camera's GUI and
-- render step; the rest re-export PlayerNames' (the player system's shared names), under the keys its readers use.
--   PhotoNames.Config        the Configuration PhotoMode.server publishes beside it (Kit.PhotoMode as attributes):
--                            PlayerNames.Config.PhotoMode
--   PhotoNames.Inst.<i>      what PhotoCamera makes: its ScreenGui, the overlay and its pieces (the top plate, its
--                            controls row and SPEED and FOV groups, the hint, the touch plates); the PHOTO disc is
--                            EdgeDisc's, named by its Kit.Display.EdgeButtons name (EdgeSelf)
--   PhotoNames.RenderStep    PhotoCamera's render step binding
--   PhotoNames.Roblox.<r>    Roblox's own names PhotoCamera finds (PlayerNames.Roblox): PlayerGui (a player's child),
--                            Humanoid (a class)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.PhotoNames. Mirror of studio/player/client/PhotoNames.luau in the
-- project folder.

local PlayerNames = require("./PlayerNames")

local PhotoNames = {}

PhotoNames.Config = PlayerNames.Config.PhotoMode

PhotoNames.Inst = table.freeze({
	Gui = "PhotoMode",
	Overlay = "Overlay",
	Top = "Top",
	Plate = "Plate",
	Controls = "Controls",
	Speed = "Speed",
	Fov = "Fov",
	Hint = "Hint",
	Fly = "Fly",
	Keys = "Keys",
	TouchHint = "TouchHint",
})

PhotoNames.RenderStep = "PhotoCamera"

PhotoNames.Roblox = table.freeze({
	PlayerGui = PlayerNames.Roblox.PlayerGui,
	Humanoid = PlayerNames.Roblox.Humanoid,
})

return table.freeze(PhotoNames)
