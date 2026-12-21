--!strict
-- The free mouse for house panels. In first person and shift-lock Roblox keeps the mouse at the screen's centre, so a
-- panel opened there can't be clicked and the wheel can't zoom. A visible GuiButton with Modal = true frees it. HudModal
-- owns one small ScreenGui holding one clear, tiny ImageButton (no text), shown while any key holds (HudModalRules).
--   HudModal.shared() -> Modal         the client's one free mouse, made on the first call and never torn down (its
--                                      ScreenGui doesn't reset on spawn); every panel holds its key on it
--   modal.hold(key, on)                a panel holds (on) or releases its free mouse; idempotent per key; a panel calls
--                                      it with its own name from its names table while it shows, and releases it on
--                                      every hide path and in its cleanup
-- State: the shared Modal (HudModal.shared), written only here; the keys it holds are each panel's own.
-- Client module at ReplicatedStorage.DalbitPlayer.HudModal. Mirror of studio/player/client/HudModal.luau.
local Players = game:GetService("Players")

local Fusion = require("../Packages/Fusion")
local HudModalRules = require("./HudModalRules")
local PlayerNames = require("./PlayerNames")

local HudModal = {}

local NAME = table.freeze({ Gui = "HudModal", Button = "FreeMouse" })
local DISPLAY_ORDER = 0
local BUTTON_SIZE = 1 -- px: the smallest hit area that still counts as visible

export type Modal = { hold: (key: string, on: boolean) -> () }

-- the free mouse and its ScreenGui, unparented: shared() parents it once the Modal is where other callers find it
local function make(): (Modal, ScreenGui)
	local scope = Fusion.scoped(Fusion)
	local gui = scope:New("ScreenGui")({
		Name = NAME.Gui,
		ResetOnSpawn = false,
		DisplayOrder = DISPLAY_ORDER,
	}) :: ScreenGui
	local button = scope:New("ImageButton")({
		Name = NAME.Button,
		BackgroundTransparency = 1,
		ImageTransparency = 1,
		Size = UDim2.fromOffset(BUTTON_SIZE, BUTTON_SIZE),
		AutoButtonColor = false,
		Modal = true,
		Selectable = false,
		Visible = false,
		Parent = gui,
	}) :: ImageButton

	local holds = HudModalRules.new()
	local modal = {} :: Modal
	function modal.hold(key: string, on: boolean)
		-- a panel releases on every render that doesn't show it, so a release of a key never held is expected here
		local changed = HudModalRules.hold(holds, key, on)
		if changed then
			button.Visible = HudModalRules.isFree(holds)
		end
	end
	return modal, gui
end

local made: Modal? = nil
function HudModal.shared(): Modal
	local modal = made
	if modal == nil then
		local gui
		modal, gui = make()
		made = modal -- set before the PlayerGui wait yields, so a second caller meanwhile gets this one
		gui.Parent = Players.LocalPlayer:WaitForChild(PlayerNames.Roblox.PlayerGui)
	end
	return modal :: Modal
end

return HudModal
