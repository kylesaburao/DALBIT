--!strict
-- The house prompt look (docs/detail-notes/36/hud-components.md "The house prompt look"; brief 36 answer 15, the HUD
-- spec's panel 16 and design-system 5.9): every ProximityPrompt in the Workspace drawn in the spec's style, whoever
-- made it; the systems that make prompts change nothing, and a prompt's Enabled, RequiresLineOfSight,
-- MaxActivationDistance, keys and hold stay its maker's.
-- Which prompts (HousePromptRules.adopt): each found in the Workspace at start and on DescendantAdded (before it can
-- show) in Roblox's default style is set to Style Custom on this client and marked adopted with the client-side
-- attribute HudNames.Attr.PromptHouse (HousePromptRules.Mark.Adopted; the mark lives on the prompt, so it lasts as
-- long as the prompt); one already Custom when found (its maker draws or hides it), with HudNames.Attr.PromptOff true
-- or already marked is left alone. A shown prompt is drawn while it is marked adopted, still Custom and without
-- PromptOff (HousePromptRules.draws); PromptOff turning true hides it.
-- Failing open: a shown adopted prompt that can't be drawn (HousePromptRules.check: no part to stand on, no cap for the
-- input; or an error while building the pill, caught) is put back to Style Default and marked
-- HousePromptRules.Mark.Returned, with one warning naming the prompt and the reason, so Roblox draws it from then on.
-- Each shown prompt owns one Fusion HudPrompt on a BillboardGui, offset from its subject
-- by UIOffset. Its full-height end follows the preferred input without interrupting a hold.
-- HudHost supplies viewport changes. Roblox retains range, hold and key enforcement.
-- Input: a Custom prompt has no Roblox button, so while ClickablePrompt is on the pill is a button: a touch or a click
-- on it holds the prompt (InputHoldBegin) until that input is released, on the pill or off it (InputHoldEnd). Keys and
-- gamepad buttons stay Roblox's.
-- A prompt with a HoldDuration shows its hold as a fill (Led at HighlightTransparency) growing across the pill over
-- HoldDuration from PromptButtonHoldBegan, cleared on PromptButtonHoldEnded and Triggered.
-- A drawn prompt whose client-side attribute HudNames.Attr.PromptPending is true shows the house's pending look: after
-- HudLook's PendingDelay a HudPulse.outline on its own round box over the pill (the plate's stroke stays), in the Led colour (the glass faces' pending colour, as
-- HudTracks.pendingTab and pendingOption), steady while the LocalPlayer's Kit.House.ReduceMotion attribute is on. It ends
-- when the attribute goes false or nil, when the prompt hides or is destroyed; a prompt shown while already pending starts
-- its delay then. Whoever sets the attribute (MixLineHud, for TAKE THE DECKS) owns when it ends.
-- Every Instance and connection of a drawn prompt lives in its Scope, cleaned when it hides; the script's own end with
-- the script.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.HousePrompts. Mirror of
-- studio/player/client/HousePrompts.client.luau in the project folder.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local HousePromptRules = require("./HousePromptRules")
local Fusion = require("../Packages/Fusion")
local HudHost = require("./HudHost")
local HudPrompt = require("./HudPrompt")
local HudProps = require("./HudProps")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudPulse = require("./HudPulse")
local HudViewport = require("./HudViewport")
local PlayerNames = require("./PlayerNames")
local Scope = require("../DalbitShared/Scope")

-- the shared modules' types from their static paths; the runtime requires below wait for them by name
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
local SHARED = PlayerNames.Shared
local shared = ReplicatedStorage:WaitForChild(SHARED.Folder)
local P = require(shared:WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local Kit = require(shared:WaitForChild(P.Kit)) :: KitT

local this = script
local player = Players.LocalPlayer
local playerGui = player:WaitForChild(PlayerNames.Roblox.PlayerGui)

local N = HudLook.Name
local Input = HousePromptRules.Input
local OFF = HudNames.Attr.PromptOff
local HOUSE = HudNames.Attr.PromptHouse
local PENDING = HudNames.Attr.PromptPending
local Mark = HousePromptRules.Mark
local Parent = HousePromptRules.Parent
local CUSTOM = Enum.ProximityPromptStyle.Custom
local DEFAULT = Enum.ProximityPromptStyle.Default
local INPUT: { [Enum.ProximityPromptInputType]: HousePromptRules.Input } = {
	[Enum.ProximityPromptInputType.Keyboard] = Input.Keyboard,
	[Enum.ProximityPromptInputType.Gamepad] = Input.Gamepad,
	[Enum.ProximityPromptInputType.Touch] = Input.Touch,
}
-- the inputs that press the pill: a touch or the primary mouse button
local PRESS: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.Touch] = true,
	[Enum.UserInputType.MouseButton1] = true,
}

-- the cleanup of each prompt drawn now (its Scope's); an entry leaves when the prompt hides or is destroyed
local drawn: { [ProximityPrompt]: () -> () } = {}

local function isOff(prompt: ProximityPrompt): boolean
	return prompt:GetAttribute(OFF) == true
end

-- the prompt's house mark: Mark.Adopted, Mark.Returned, or nil when this script hasn't marked it
local function markOf(prompt: ProximityPrompt): boolean?
	local mark = prompt:GetAttribute(HOUSE)
	return if type(mark) == "boolean" then mark else nil
end

local function consider(inst: Instance)
	if not inst:IsA("ProximityPrompt") then
		return
	end
	local prompt: ProximityPrompt = inst
	if HousePromptRules.adopt(isOff(prompt), prompt.Style == CUSTOM, markOf(prompt)) then
		prompt.Style = CUSTOM
		prompt:SetAttribute(HOUSE, Mark.Adopted)
	end
end

-- the kind of a prompt's parent, and whether it is a Model with a PrimaryPart
local function parentOf(prompt: ProximityPrompt): (HousePromptRules.Parent, boolean)
	local parent = prompt.Parent
	if parent == nil then
		return Parent.Other, false
	elseif parent:IsA("Attachment") then
		return Parent.Attachment, false
	elseif parent:IsA("BasePart") then
		return Parent.BasePart, false
	elseif parent:IsA("Model") then
		return Parent.Model, parent.PrimaryPart ~= nil
	end
	return Parent.Other, false
end

-- the part a prompt's billboard stands on: its parent Attachment or BasePart, or a Model's PrimaryPart
local function partOf(prompt: ProximityPrompt): Instance?
	local parent = prompt.Parent
	if parent ~= nil and parent:IsA("Model") then
		return parent.PrimaryPart
	end
	return parent
end

local function hide(prompt: ProximityPrompt)
	local clean = drawn[prompt]
	if clean ~= nil then
		drawn[prompt] = nil
		clean()
	end
end

-- a touch or click on the pill holds the prompt until that input is released, on the pill or anywhere else
-- (UserInputService.InputEnded, connected only while held, as HudInputs' drag), while ClickablePrompt is on
local function press(button: ImageButton, prompt: ProximityPrompt, scope: Scope.Scope)
	button.Active = prompt.ClickablePrompt
	local held: InputObject? = nil -- the touch or mouse button holding the prompt
	local ended: RBXScriptConnection? = nil
	local function release()
		if ended ~= nil then
			ended:Disconnect()
			ended = nil
		end
		if held ~= nil then
			held = nil
			prompt:InputHoldEnd()
		end
	end
	scope:add(button.InputBegan:Connect(function(input: InputObject)
		if PRESS[input.UserInputType] == true and prompt.Enabled and prompt.ClickablePrompt and held == nil then
			held = input
			ended = UserInputService.InputEnded:Connect(function(over: InputObject)
				local by = held
				local mouse = Enum.UserInputType.MouseButton1
				if
					by ~= nil
					and HousePromptRules.endsHold(over == by, by.UserInputType == mouse, over.UserInputType == mouse)
				then
					release()
				end
			end)
			prompt:InputHoldBegin()
		end
	end))
	scope:add(release)
	scope:add(UserInputService.WindowFocusReleased:Connect(release))
	scope:add(prompt:GetPropertyChangedSignal("ClickablePrompt"):Connect(function()
		button.Active = prompt.ClickablePrompt
		if not button.Active then
			release()
		end
	end))
end

-- the hold's fill across the pill over HoldDuration, cleared when the hold ends or the prompt fires
local function hold(fill: Frame, prompt: ProximityPrompt, scope: Scope.Scope)
	local growing: Tween? = nil
	local function clear()
		if growing ~= nil then
			growing:Cancel()
			growing = nil
		end
		fill.Size = UDim2.fromScale(0, 1)
	end
	scope:add(prompt.PromptButtonHoldBegan:Connect(function()
		clear()
		if prompt.HoldDuration > 0 then
			if player:GetAttribute(Kit.House.ReduceMotion) == true then
				fill.Size = UDim2.fromScale(1, 1)
				return
			end
			local t = TweenService:Create(fill, TweenInfo.new(prompt.HoldDuration), { Size = UDim2.fromScale(1, 1) })
			t:Play()
			growing = t
		end
	end))
	scope:add(prompt.PromptButtonHoldEnded:Connect(clear))
	scope:add(prompt.Triggered:Connect(clear))
	scope:add(clear)
end

-- the pending outline on the pill while PromptPending is true: after PendingDelay, pulsing (steady under reduce motion)
-- until the attribute goes false or nil or `scope` ends
local function pend(box: Frame, prompt: ProximityPrompt, scope: Scope.Scope)
	local current: {}? = nil -- the wait or pulse now running; a new one or a clear replaces it
	local stopPulse: (() -> ())? = nil
	local function clear()
		current = nil
		if stopPulse ~= nil then
			stopPulse()
			stopPulse = nil
		end
	end
	local function sync()
		clear()
		if prompt:GetAttribute(PENDING) ~= true then
			return
		end
		local mine = {}
		current = mine
		task.delay(HudLook.number(N.PendingDelay), function()
			if current ~= mine then
				return
			end
			stopPulse = HudPulse.outline(box, HudLook.color(N.Led), player:GetAttribute(Kit.House.ReduceMotion) == true)
		end)
	end
	scope:add(prompt:GetAttributeChangedSignal(PENDING):Connect(sync))
	scope:add(player:GetAttributeChangedSignal(Kit.House.ReduceMotion):Connect(sync))
	scope:add(clear)
	sync()
end

-- the billboard `w` by `h` px, moved by the prompt's UIOffset
local function place(billboard: BillboardGui, prompt: ProximityPrompt, w: number, h: number)
	billboard.Size = UDim2.fromOffset(w, h)
	local x, y = HousePromptRules.offset(prompt.UIOffset.X, prompt.UIOffset.Y, w, h)
	billboard.SizeOffset = Vector2.new(x, y)
end

-- puts a prompt this script can't draw back to Roblox's default style, for good, so Roblox draws it; warns once, as
-- the mark keeps the script from taking it again
local function giveBack(prompt: ProximityPrompt, why: string)
	hide(prompt)
	prompt.Style = DEFAULT
	prompt:SetAttribute(HOUSE, Mark.Returned)
	warn("HousePrompts: " .. prompt:GetFullName() .. " left to Roblox's own prompt: " .. why)
end

-- One subscription for every world-space billboard. No screen-space rectangle is reserved.
local live: { [ProximityPrompt]: (HudViewport.Snapshot) -> () } = {}
local function preferred(kind: Enum.PreferredInput): HousePromptRules.Input
	if kind == Enum.PreferredInput.Touch then
		return Input.Touch
	end
	if kind == Enum.PreferredInput.KeyboardAndMouse then
		return Input.Keyboard
	end
	return Input.Gamepad
end

local function build(prompt: ProximityPrompt, part: Instance, scope: Scope.Scope): boolean
	local ui: HudProps.Scope = Fusion.scoped(Fusion)
	scope:add(function()
		Fusion.doCleanup(ui)
	end)
	local billboard = ui:New("BillboardGui")({
		Name = HousePromptRules.Name.Billboard,
		Adornee = part,
		AlwaysOnTop = true,
		LightInfluence = 0,
		ResetOnSpawn = false,
		Active = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}) :: BillboardGui
	local pill = HudPrompt.Prompt(ui, billboard)
	local lastRoom: number? = nil
	local lastPhone: boolean? = nil
	local lastInput: Enum.PreferredInput? = nil
	local function render(screen: HudViewport.Snapshot)
		local room = screen.w - screen.safe.left - screen.safe.right
		if lastInput == screen.input and lastRoom == room and lastPhone == screen.phone then
			return
		end
		lastInput, lastRoom, lastPhone = screen.input, room, screen.phone
		local hint, isKey = HousePromptRules.cap(
			preferred(screen.input),
			prompt.KeyboardKeyCode.Name,
			prompt.GamepadKeyCode.Name,
			Kit.Player.PromptTapWord
		)
		local w, h =
			pill.update(screen.phone == true, room, if isKey then hint else nil, prompt.ActionText, prompt.ObjectText)
		place(billboard, prompt, w, h)
	end
	local function refresh()
		if not prompt.Enabled or isOff(prompt) or prompt.Style ~= CUSTOM then
			hide(prompt)
			return
		end
		lastInput = nil
		render(HudViewport.snapshot())
	end
	render(HudViewport.snapshot())
	live[prompt] = render
	scope:add(function()
		live[prompt] = nil
	end)
	for _, prop in { "ActionText", "ObjectText", "KeyboardKeyCode", "GamepadKeyCode", "UIOffset", "Enabled", "Style" } do
		scope:add(prompt:GetPropertyChangedSignal(prop):Connect(refresh))
	end
	scope:add(prompt:GetAttributeChangedSignal(OFF):Connect(refresh))
	scope:add(prompt.Destroying:Connect(function()
		hide(prompt)
	end))
	press(pill.button, prompt, scope)
	hold(pill.fill, prompt, scope)
	pend(pill.pending, prompt, scope)
	billboard.Parent = playerGui
	return true
end

local function show(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	hide(prompt)
	if
		not prompt.Enabled
		or not HousePromptRules.draws(markOf(prompt) == Mark.Adopted, isOff(prompt), prompt.Style == CUSTOM)
	then
		return
	end
	local kind: HousePromptRules.Parent, hasPrimaryPart: boolean = parentOf(prompt)
	local input: HousePromptRules.Input? = INPUT[inputType]
	local reason = HousePromptRules.check(kind, hasPrimaryPart, input ~= nil)
	local part = partOf(prompt)
	if reason ~= nil or part == nil or input == nil then
		giveBack(prompt, if reason ~= nil then reason else HousePromptRules.Reason.NoPart)
		return
	end
	local scope = Scope.new()
	local function clean()
		scope:clean()
	end
	drawn[prompt] = clean
	local ok, result = pcall(build, prompt, part, scope)
	if not ok then
		giveBack(prompt, "error building the pill: " .. tostring(result))
	end
end

-- the script's own connections, for its lifetime
local scriptScope = Scope.new()
scriptScope:add(HudHost.claim(script.Name, function()
	return nil
end, function(_, screen)
	for _, render in live do
		render(screen)
	end
end))
scriptScope:add(Workspace.DescendantAdded:Connect(consider))
scriptScope:add(ProximityPromptService.PromptShown:Connect(show))
scriptScope:add(ProximityPromptService.PromptHidden:Connect(hide))
scriptScope:add(function()
	for prompt in drawn do
		hide(prompt)
	end
end)
scriptScope:add(this.Destroying:Connect(function()
	scriptScope:clean()
end))
for _, inst in Workspace:GetDescendants() do
	consider(inst)
end
