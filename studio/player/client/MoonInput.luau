--!strict
-- The MOON panel's input while it is open (brief 61; the Focus board's tab track, LB/RB and B rows; note n1
-- "Inputs"): a gamepad's LB and RB step to the previous and next tab and B steps back or closes, bound through
-- ContextActionService one step over Roblox's High priority and sunk, only while the panel is open; the touch controls
-- (the thumbstick and jump) are hidden while it is open and given back as they were on close; after a tab switch the
-- gamepad's selection lands on the tab's first focus (MoonLook.Draw's focus.first). On a desktop the panel's plate
-- sinks clicks (MoonPanel), never keys.
--   MoonInput.new(opts) -> Input   opts: keys { back, next, close } (Kit.MoonPanel's TabBackKey, TabNextKey, CloseKey:
--                                  Enum.KeyCode names), step(by) (by -1 or 1: the tab before or after the shown one),
--                                  close() (B: the caller steps back in the shown tab, or closes the panel)
--   input.setOpen(on)              binds or unbinds the keys, hides or gives back the touch controls
--   input.focus(first, fromPad)    the gamepad's selection to `first` after a tab switch, when the switch came from the
--                                  pad or the selection is already in a GUI; nothing for a nil `first`
--   input.destroy()                unbinds and gives the touch controls back
-- A key name that isn't an Enum.KeyCode warns once and binds nothing for it.
-- Names: MoonNames.Action. ModuleScript at ReplicatedStorage.DalbitPlayer.MoonInput. Mirror of
-- studio/player/client/MoonInput.luau in the project folder.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")

local MoonNames = require("./MoonNames")

export type Keys = { back: string, next: string, close: string }
export type Options = { keys: Keys, step: (by: number) -> (), close: () -> () }
export type Input = {
	setOpen: (on: boolean) -> (),
	focus: (first: GuiObject?, fromPad: boolean) -> (),
	destroy: () -> (),
}

local MODULE = "MoonInput"
local ACTION = MoonNames.Action
local PRIORITY = Enum.ContextActionPriority.High.Value + 1

local MoonInput = {}

local function keyCode(name: string): Enum.KeyCode?
	for _, code in Enum.KeyCode:GetEnumItems() do
		if code.Name == name then
			return code
		end
	end
	warn(MODULE .. ": no Enum.KeyCode " .. name .. "; nothing is bound to it")
	return nil
end

function MoonInput.new(opts: Options): Input
	local back, nextKey, close = keyCode(opts.keys.back), keyCode(opts.keys.next), keyCode(opts.keys.close)
	local touchBefore: boolean? = nil -- the touch controls as they were when the panel opened

	local function onTabs(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
		if state == Enum.UserInputState.Begin then
			opts.step(if input.KeyCode == back then -1 else 1)
		end
		return Enum.ContextActionResult.Sink
	end
	local function onClose(_: string, state: Enum.UserInputState): Enum.ContextActionResult
		if state == Enum.UserInputState.Begin then
			opts.close()
		end
		return Enum.ContextActionResult.Sink
	end

	local input = {} :: Input

	function input.setOpen(on: boolean)
		ContextActionService:UnbindAction(ACTION.MoonTabs)
		ContextActionService:UnbindAction(ACTION.MoonClose)
		if on then
			if back ~= nil and nextKey ~= nil then
				ContextActionService:BindActionAtPriority(ACTION.MoonTabs, onTabs, false, PRIORITY, back, nextKey)
			end
			if close ~= nil then
				ContextActionService:BindActionAtPriority(ACTION.MoonClose, onClose, false, PRIORITY, close)
			end
			if touchBefore == nil then
				touchBefore = GuiService.TouchControlsEnabled
				GuiService.TouchControlsEnabled = false
			end
		elseif touchBefore ~= nil then
			GuiService.TouchControlsEnabled = touchBefore
			touchBefore = nil
		end
	end

	function input.focus(first: GuiObject?, fromPad: boolean)
		if first ~= nil and (fromPad or GuiService.SelectedObject ~= nil) then
			GuiService.SelectedObject = first
		end
	end

	function input.destroy()
		input.setOpen(false)
	end

	return input
end

return table.freeze(MoonInput)
