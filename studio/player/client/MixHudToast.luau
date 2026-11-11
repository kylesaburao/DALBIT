--!strict
-- MixHudToast: the set toast ("<NAME> PLAYED A GREAT SET"), one HudChips pill at the top of the screen, a ScreenGui of its
-- own (MixHudConfig.Gui) so any client in the deck's zone sees it, not only the DJ. One toast at a time: a new one replaces
-- the last. Its words come from the server (MixRules.words), upper case through HudText.
--   MixHudToast.new(ui, scope) -> Toast   ui the shift HUDs' WorkUi (the ScreenGui, the HUD scale); its ScreenGui the scope's
--   toast.show(words)   the pill with these words for MixHudConfig.Toast.Seconds
-- Types: Toast. ModuleScript at ReplicatedStorage.DalbitPlayer.MixHudToast. Mirror of
-- studio/player/client/MixHudToast.luau in the project folder.
local MixHudConfig = require("../DalbitMix/MixHudConfig")
local HudChips = require("./HudChips")
local HudNames = require("./HudNames")
local Scope = require("../DalbitShared/Scope")
local WorkUi = require("./WorkUi")

export type Toast = { show: (words: string) -> () }

local MixHudToast = {}

function MixHudToast.new(ui: WorkUi.Ui, scope: Scope.Scope): Toast
	local gui = ui.gui(MixHudConfig.Gui)
	scope:add(function()
		gui:Destroy()
	end)

	local pill: HudChips.Pill? = nil
	local shownAt = 0 -- the latest toast's number, so an older one's end leaves a newer one alone
	local function show(words: string)
		shownAt += 1
		local mine = shownAt
		if pill ~= nil then
			pill.root:Destroy()
		end
		local made = HudChips.pill(nil, { text = words, size = HudNames.PillSize.Large })
		made.root.AnchorPoint = Vector2.new(0.5, 0)
		local scale = Instance.new("UIScale")
		scale.Scale = ui.scale()
		scale.Parent = made.root
		made.root.Position = UDim2.new(0.5, 0, 0, ui.look.rowGap * MixHudConfig.Toast.Gap * scale.Scale)
		made.root.Parent = gui
		pill = made
		task.delay(MixHudConfig.Toast.Seconds, function()
			if shownAt == mine then
				made.root:Destroy()
				pill = nil
			end
		end)
	end
	return { show = show }
end

return table.freeze(MixHudToast)
