--!strict
-- The free mouse for house panels. In first person and shift-lock Roblox keeps the mouse at the screen's centre, so a
-- panel opened there can't be clicked and the wheel can't zoom. A visible GuiButton with Modal = true frees it. HudModal
-- owns one small ScreenGui holding one clear, tiny ImageButton (no text), shown while any key holds (HudModalRules).
--   HudModal.new(scope) -> Modal       the ScreenGui and its button, destroyed with `scope`
--   modal.hold(key, on)                a panel holds (on) or releases its free mouse; idempotent per key; a panel calls
--                                      it with its own name from its shown and releases it on every hide path
-- Client module at ReplicatedStorage.DalbitPlayer.HudModal. Mirror of studio/player/client/HudModal.luau.
local Players = game:GetService("Players")

local HudModalRules = require("./HudModalRules")
local PlayerNames = require("./PlayerNames")
local Scope = require("../DalbitShared/Scope")

local HudModal = {}

local NAME = table.freeze({ Gui = "HudModal", Button = "FreeMouse" })
local DISPLAY_ORDER = 0
local BUTTON_SIZE = 1 -- px: the smallest hit area that still counts as visible

export type Modal = { hold: (key: string, on: boolean) -> () }

function HudModal.new(scope: Scope.Scope): Modal
	local gui = Instance.new("ScreenGui")
	gui.Name = NAME.Gui
	gui.ResetOnSpawn = false
	gui.DisplayOrder = DISPLAY_ORDER
	local button = Instance.new("ImageButton")
	button.Name = NAME.Button
	button.BackgroundTransparency = 1
	button.ImageTransparency = 1
	button.Size = UDim2.fromOffset(BUTTON_SIZE, BUTTON_SIZE)
	button.AutoButtonColor = false
	button.Modal = true
	button.Visible = false
	button.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild(PlayerNames.Roblox.PlayerGui)
	scope:add(gui)

	local holds = HudModalRules.new()
	local modal = {} :: Modal
	function modal.hold(key: string, on: boolean)
		-- a panel releases on every render that doesn't show it, so a release of a key never held is expected here
		local changed = HudModalRules.hold(holds, key, on)
		if changed then
			button.Visible = HudModalRules.isFree(holds)
		end
	end
	return modal
end

return HudModal
