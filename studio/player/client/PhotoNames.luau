--!strict
-- Photo mode's names (README section 28; Kit.PhotoMode): every name PhotoMode.server and PhotoCamera find, make or
-- require, so neither writes one as a literal. Pure Luau: no Roblox API, so the offline tests read it too.
--   PhotoNames.Config        the Configuration PhotoMode.server publishes beside it (Kit.PhotoMode as attributes)
--   PhotoNames.Module.<m>    the modules beside it PhotoCamera requires: Rules (PhotoRules), HudText, EdgeSlot
--   PhotoNames.Inst.<i>      what PhotoCamera makes: its ScreenGui, the PHOTO disc, the overlay and its pieces
--   PhotoNames.RenderStep    PhotoCamera's render step binding
--   PhotoNames.Roblox.<r>    Roblox's own names PhotoCamera finds: PlayerGui (a player's child), Humanoid (a class)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.PhotoNames. Mirror of studio/player/client/PhotoNames.luau in the
-- project folder.

local PhotoNames = {}

PhotoNames.Config = "PhotoMode"

PhotoNames.Module = table.freeze({
	Rules = "PhotoRules",
	HudText = "HudText",
	EdgeSlot = "EdgeSlot",
})

PhotoNames.Inst = table.freeze({
	Gui = "PhotoMode",
	Disc = "Disc",
	Overlay = "Overlay",
	Top = "Top",
	Plate = "Plate",
	Controls = "Controls",
	Hint = "Hint",
	Fly = "Fly",
	Keys = "Keys",
})

PhotoNames.RenderStep = "PhotoCamera"

PhotoNames.Roblox = table.freeze({
	PlayerGui = "PlayerGui",
	Humanoid = "Humanoid",
})

return table.freeze(PhotoNames)
