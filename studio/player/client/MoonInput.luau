--!strict
-- MOON's page and preview shortcuts are live only while the sheet is open.
-- HudFocus owns Back and selection. HudViewport reserves the player's
-- movement controls independently of opening or closing the sheet.
local Sheet = require("./MoonSheet")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local MoonNames = require("./MoonNames")

export type Keys = { back: string, next: string, view: string }
export type Options = {
	keys: Keys,
	step: (by: number) -> (),
	view: () -> boolean,
	onPad: (on: boolean) -> (),
}
export type Input = {
	setOpen: (on: boolean) -> (),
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
	local back, nextKey = keyCode(opts.keys.back), keyCode(opts.keys.next)
	local view = keyCode(opts.keys.view)
	local function blocked(): boolean
		return not Sheet.shortcut(GuiService.MenuIsOpen, UserInputService:GetFocusedTextBox() ~= nil)
	end

	local function onTabs(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
		if blocked() then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			opts.step(if input.KeyCode == back then -1 else 1)
		end
		return Enum.ContextActionResult.Sink
	end

	local function onView(_: string, state: Enum.UserInputState): Enum.ContextActionResult
		if blocked() or state ~= Enum.UserInputState.Begin then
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
		ContextActionService:UnbindAction(ACTION.MoonView)
		if on then
			if view ~= nil then
				ContextActionService:BindActionAtPriority(ACTION.MoonView, onView, false, PRIORITY, view)
			end
			if back ~= nil and nextKey ~= nil then
				ContextActionService:BindActionAtPriority(ACTION.MoonTabs, onTabs, false, PRIORITY, back, nextKey)
			end
		end
	end

	function input.destroy()
		input.setOpen(false)
		padWatch:Disconnect()
	end

	return input
end

return table.freeze(MoonInput)
