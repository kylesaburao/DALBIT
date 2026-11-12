--!strict
-- The MOON panel's input while it is open (brief 61; the Focus board's tab track, LB/RB and B rows; note n1
-- "Inputs"): a gamepad's LB and RB step to the previous and next tab, B steps back or closes and Y toggles the preview's
-- views (passed on when there is nothing to toggle), bound through ContextActionService one step over Roblox's High
-- priority and sunk, only while the panel is open; whether the last input is a gamepad is reported as it changes
-- (BC-MOON-16: the tab track's LB and RB caps, the preview's RS TURN and Y hint); the touch controls
-- (the thumbstick and jump) are hidden while it is open and given back as they were on close; after a tab switch the
-- gamepad's selection lands on the tab's first focus (MoonLook.Draw's focus.first). On a desktop the panel's plate
-- sinks clicks (MoonPanel), never keys.
--   MoonInput.new(opts) -> Input   opts: keys { back, next, close, view } (Kit.MoonPanel's TabBackKey, TabNextKey,
--                                  CloseKey, ViewKey: Enum.KeyCode names), step(by) (by -1 or 1: the tab before or
--                                  after the shown one), close() (B: the caller steps back in the shown tab, or closes
--                                  the panel), view() -> boolean (Y: true when the views toggled), onPad(on) (now, and
--                                  each time the last input turns to or from a gamepad)
--   input.setOpen(on)              binds or unbinds the keys, hides or gives back the touch controls
--   input.focus(first, fromPad)    the gamepad's selection to `first` after a tab switch, when the switch came from the
--                                  pad or the selection is already in a GUI; nothing for a nil `first`
--   input.destroy()                unbinds, ends the last input's watch and gives the touch controls back
-- A key name that isn't an Enum.KeyCode warns once and binds nothing for it.
-- Names: MoonNames.Action. ModuleScript at ReplicatedStorage.DalbitPlayer.MoonInput. Mirror of
-- studio/player/client/MoonInput.luau in the project folder.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local MoonNames = require("./MoonNames")

export type Keys = { back: string, next: string, close: string, view: string }
export type Options = {
	keys: Keys,
	step: (by: number) -> (),
	close: () -> (),
	view: () -> boolean,
	onPad: (on: boolean) -> (),
}
export type Input = {
	setOpen: (on: boolean) -> (),
	focus: (first: GuiObject?, fromPad: boolean) -> (),
	destroy: () -> (),
}

local MODULE = "MoonInput"
local ACTION = MoonNames.Action
local PRIORITY = Enum.ContextActionPriority.High.Value + 1
-- the input types that are a gamepad's
local PAD: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.Gamepad1] = true,
	[Enum.UserInputType.Gamepad2] = true,
	[Enum.UserInputType.Gamepad3] = true,
	[Enum.UserInputType.Gamepad4] = true,
	[Enum.UserInputType.Gamepad5] = true,
	[Enum.UserInputType.Gamepad6] = true,
	[Enum.UserInputType.Gamepad7] = true,
	[Enum.UserInputType.Gamepad8] = true,
}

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
	local view = keyCode(opts.keys.view)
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

	local function onView(_: string, state: Enum.UserInputState): Enum.ContextActionResult
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		return if opts.view() then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
	end

	-- the last input: a gamepad or not, reported when it turns
	local isPad = PAD[UserInputService:GetLastInputType()] == true
	opts.onPad(isPad)
	local padWatch = UserInputService.LastInputTypeChanged:Connect(function(kind: Enum.UserInputType)
		local now = PAD[kind] == true
		if now ~= isPad then
			isPad = now
			opts.onPad(now)
		end
	end)

	local input = {} :: Input

	function input.setOpen(on: boolean)
		ContextActionService:UnbindAction(ACTION.MoonTabs)
		ContextActionService:UnbindAction(ACTION.MoonClose)
		ContextActionService:UnbindAction(ACTION.MoonView)
		if on then
			if view ~= nil then
				ContextActionService:BindActionAtPriority(ACTION.MoonView, onView, false, PRIORITY, view)
			end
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
		padWatch:Disconnect()
	end

	return input
end

return table.freeze(MoonInput)
