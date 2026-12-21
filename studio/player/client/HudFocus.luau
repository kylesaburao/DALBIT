--!strict
-- Roblox owns directional selection and pad A via Activated. Keyboard
-- acceptance follows the selected bound button, including GUI-processed Enter.
-- bind and exclude return scope cleanups. Each entered surface leaves by identity.
local Actions = game:GetService("ContextActionService")
local Chat = game:GetService("TextChatService")
local Gui = game:GetService("GuiService")
local Input = game:GetService("UserInputService")
local Players = game:GetService("Players")
local Rules = require("./HudFocusRules")
local PlayerNames = require("./PlayerNames")
local Viewport = require("./HudViewport")
local Scope = require("../DalbitShared/Scope")

local HudFocus = {}
type Control = { activate: () -> (), adjust: ((number) -> ())? }
type Surface = { panel: GuiObject, invoker: GuiButton?, back: () -> (), first: GuiObject? }
local controls: { [GuiObject]: Control } = {}
local exclusions: { [GuiObject]: boolean } = {}
local stack: { GuiObject } = {}
local surfaces: { [GuiObject]: Surface } = {}
local session = Scope.new()
local KEY = Enum.KeyCode
local PROP = table.freeze({ Selected = "SelectedObject", Preferred = "PreferredInput" })

local function blocked(): boolean
	local bar = Chat:FindFirstChildOfClass(Viewport.ChatClasses[2]) :: ChatInputBarConfiguration?
	return Rules.blocked(Gui.MenuIsOpen, Input:GetFocusedTextBox() ~= nil, bar ~= nil and bar.IsFocused)
end

local function available(object: GuiObject): boolean
	if not object.Selectable or not object:IsDescendantOf(game) then
		return false
	end
	local node: Instance? = object
	while node ~= nil do
		if node:IsA("GuiObject") and (not node.Visible or not node.Interactable or exclusions[node]) then
			return false
		end
		if node:IsA("ScreenGui") and not node.Enabled then
			return false
		end
		node = node.Parent
	end
	return true
end

local function reveal()
	local object = Gui.SelectedObject
	if object == nil or controls[object] == nil or not available(object) then
		return
	end
	local node = object.Parent
	while node ~= nil do
		if node:IsA("ScrollingFrame") then
			local offset = node.CanvasPosition
			local position = object.AbsolutePosition - node.AbsolutePosition
			local size, window, canvas = object.AbsoluteSize, node.AbsoluteWindowSize, node.AbsoluteCanvasSize
			node.CanvasPosition = Vector2.new(
				Rules.offset(position.X, size.X, offset.X, window.X, canvas.X),
				Rules.offset(position.Y, size.Y, offset.Y, window.Y, canvas.Y)
			)
		end
		node = node.Parent
	end
end

local function selectFirst(surface: Surface)
	local first = surface.first
	if first ~= nil and available(first) then
		Gui.SelectedObject = first
	else
		Gui:Select(surface.panel)
	end
end

local function navigating(): boolean
	return not blocked()
		and Rules.selectOnEntry(
			Input:GetLastInputType() == Enum.UserInputType.Keyboard,
			Input.PreferredInput == Enum.PreferredInput.Gamepad
		)
end

function HudFocus.enter(panel: GuiObject, invoker: GuiButton?, back: () -> (), first: GuiObject?)
	local surface: Surface = { panel = panel, invoker = invoker, back = back, first = first }
	Rules.enter(stack, panel)
	surfaces[panel] = surface
	if navigating() then
		selectFirst(surface)
	else
		Gui.SelectedObject = nil
	end
end

function HudFocus.leave(panel: GuiObject, discardInvoker: boolean?)
	local surface = surfaces[panel]
	surfaces[panel] = nil
	if surface == nil or not Rules.leave(stack, panel) then
		return
	end
	local target = surface.invoker
	if not discardInvoker and target ~= nil and available(target) and navigating() then
		Gui.SelectedObject = target
	elseif Gui.SelectedObject ~= nil and Gui.SelectedObject:IsDescendantOf(panel) then
		Gui.SelectedObject = nil
	end
end

function HudFocus.exclude(root: GuiObject): () -> ()
	exclusions[root] = true
	return function()
		exclusions[root] = nil
	end
end

function HudFocus.bind(button: GuiButton, activate: () -> (), adjust: ((number) -> ())?): () -> ()
	local left, right = button.NextSelectionLeft, button.NextSelectionRight
	controls[button] = { activate = activate, adjust = adjust }
	if adjust ~= nil then
		button.NextSelectionLeft = button
		button.NextSelectionRight = button
	end
	local connection = button.Activated:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Keyboard and (input.KeyCode ~= KEY.ButtonA or not blocked()) then
			activate()
		end
	end)
	return function()
		connection:Disconnect()
		controls[button] = nil
		if Gui.SelectedObject == button then
			Gui.SelectedObject = nil
		end
		if adjust ~= nil then
			button.NextSelectionLeft = left
			button.NextSelectionRight = right
		end
	end
end

-- Core selection can process Enter before InputAction.Pressed. Only the
-- live selected HUD control may handle that processed keyboard event.
local function accept(): boolean
	local button = Gui.SelectedObject
	if button == nil or blocked() or not available(button) then
		return false
	end
	local control = controls[button]
	if control == nil then
		return false
	end
	control.activate()
	return true
end

session:add(Input.InputBegan:Connect(function(input)
	if input.KeyCode == KEY.Return or input.KeyCode == KEY.KeypadEnter then
		accept()
	end
end))

-- Consume Space before character and seat actions only when a HUD press
-- owns this key. Remember ownership across a page replacement until key up.
local spaceHeld = false
local function space(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin then
		spaceHeld = accept()
	end
	local taken = spaceHeld
	if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		spaceHeld = false
	end
	return if taken then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
end
local SPACE_PRIORITY = Enum.ContextActionPriority.High.Value + 3 -- above the pilot seat exit
Actions:BindActionAtPriority("HudFocusSpace", space, false, SPACE_PRIORITY, KEY.Space)

local context = Instance.new("InputContext")
context.Name = "HudFocus"
context.Sink = false
context.Enabled = true
local function action(name: string, keys: { Enum.KeyCode }, run: (Control?, Surface?) -> ())
	local command = Instance.new("InputAction")
	command.Name = name
	command.Type = Enum.InputActionType.Bool
	command.Enabled = true
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = command
	end
	session:add(command.Pressed:Connect(function()
		if blocked() then
			return
		end
		local selected = Gui.SelectedObject
		if selected ~= nil and not available(selected) then
			return
		end
		run(if selected ~= nil then controls[selected] else nil, surfaces[stack[#stack]])
	end))
	command.Parent = context
end

action("Back", { KEY.ButtonB }, function(_, surface)
	if surface ~= nil then
		surface.back()
	end
end)
-- Pointer entry leaves selection clear. The first direction enters the
-- current group without activating or adjusting the newly focused control.
local function enterFromDirection(surface: Surface?)
	if surface ~= nil and Gui.SelectedObject == nil then
		selectFirst(surface)
	end
end

action("Navigate", { KEY.Up, KEY.Down, KEY.DPadUp, KEY.DPadDown }, function(_, surface)
	enterFromDirection(surface)
end)
local function step(delta: number): (Control?, Surface?) -> ()
	return function(control, surface)
		if control ~= nil and control.adjust ~= nil then
			control.adjust(delta)
		else
			enterFromDirection(surface)
		end
	end
end
action("Decrease", { KEY.Left, KEY.DPadLeft }, step(-1))
action("Increase", { KEY.Right, KEY.DPadRight }, step(1))
session:add(Gui:GetPropertyChangedSignal(PROP.Selected):Connect(reveal))
session:add(Input:GetPropertyChangedSignal(PROP.Preferred):Connect(function()
	local surface = surfaces[stack[#stack]]
	if
		surface ~= nil
		and not blocked()
		and Input.PreferredInput == Enum.PreferredInput.Gamepad
		and Gui.SelectedObject == nil
	then
		selectFirst(surface)
	end
end))
context.Parent = Players.LocalPlayer:WaitForChild(PlayerNames.Roblox.PlayerGui)
return table.freeze(HudFocus)
