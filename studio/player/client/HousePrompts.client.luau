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
-- What (on ProximityPromptService.PromptShown, gone on PromptHidden and on the prompt's Destroying): a BillboardGui in
-- the PlayerGui on the prompt's part (its parent, an Attachment or BasePart, or a Model's PrimaryPart), always on top,
-- moved by the prompt's UIOffset, holding a glass pill (HudText.plate, fully round) at its scale: RowGap in on the top
-- and bottom, PillLargePaddingX on the right, and on the left RowGap before a key cap or PillLargePaddingX before the
-- touch word (HousePromptRules.padLeft), a row RowGap apart of the cap and a column Unit apart of the ActionText (the
-- chip text size, Primary) over the ObjectText (the label size, Secondary; none when empty).
-- Its scale and its row's floor (HousePromptRules.fit, read when it is drawn): the HUD scale (SettingsRules.scale), on
-- a phone at least the scale that draws its smallest text (the label size) at Kit.Display.LabelTextSize device px; on
-- every touch screen the row at least Kit.Display.TargetHeight device px tall (a UISizeConstraint, its content
-- centred), so a thumb has the house's target. The screen's height and touch are HudViewport's (the Studio override's
-- under one); its width is the camera's, as HudViewport has no width reading.
-- The billboard is its pill's size from its first frame: before it is parented the pill is measured from its content
-- (HousePromptRules.size: the cap's box, HousePromptRules.keyCap for a key cap, the words' widths by HudText.width and
-- their heights by Kit.Display's ChipTextSize and LabelTextSize, and the row's floor, at its scale), and the
-- billboard's Size and SizeOffset set from it; the pill's AbsoluteSize then follows as the correction, a 0 read (before
-- the billboard's first layout, HousePromptRules.settled) ignored. Measuring can yield, so a prompt hidden meanwhile is
-- not drawn. The cap (HousePromptRules.cap) is the KeyboardKeyCode's name in a HudChips key cap on a keyboard,
-- the gamepad button's on a gamepad, and Kit.Player.PromptTapWord as a word (the label size, Secondary) on touch. A
-- prompt's ActionText and ObjectText are followed while it is shown.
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
local HudChips = require("./HudChips")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudPulse = require("./HudPulse")
local HudText = require("./HudText")
local HudViewport = require("./HudViewport")
local PlayerNames = require("./PlayerNames")
local SettingsRules = require("./SettingsRules")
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
local CLEAR = 1 -- a fully clear face (Roblox's transparency scale)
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

-- a text as wide and tall as its words
local function words(parent: Instance, text: string, size: string, role: string, order: number): TextLabel
	local t: TextLabel = HudText.new("TextLabel", nil, { text = text, size = size, role = role })
	t.Size = UDim2.new()
	t.AutomaticSize = Enum.AutomaticSize.XY
	t.LayoutOrder = order
	t.Parent = parent
	return t
end

-- a clear Frame as big as its content, laid out by a UIListLayout `gap` apart in `direction`
local function stack(parent: Instance, direction: Enum.FillDirection, gap: number, order: number): Frame
	local f = Instance.new("Frame")
	f.Size = UDim2.new()
	f.AutomaticSize = Enum.AutomaticSize.XY
	f.BackgroundTransparency = CLEAR
	f.BorderSizePixel = 0
	f.LayoutOrder = order
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = direction
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, gap)
	layout.Parent = f
	f.Parent = parent
	return f
end

-- the pill's padding: RowGap on the top and bottom, PillLargePaddingX on the right, and HousePromptRules.padLeft's
-- on the left (RowGap before a key cap, PillLargePaddingX before a word)
local function pad(row: Frame, isKey: boolean)
	local gap, padX = HudLook.number(N.RowGap), HudLook.number(N.PillLargePaddingX)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, HousePromptRules.padLeft(isKey, gap, padX))
	p.PaddingTop, p.PaddingBottom = UDim.new(0, gap), UDim.new(0, gap)
	p.PaddingRight = UDim.new(0, padX)
	p.Parent = row
end

-- the pill's scale and its row's floor in unscaled px now (HousePromptRules.fit): the HUD scale at the screen's height,
-- raised on a phone, with the floor on touch; its smallest text is the label size (the tap word, a key cap's key, the
-- sub-line)
local function fitNow(): (number, number)
	local D = Kit.Display
	local camera = Workspace.CurrentCamera
	local viewH = HudViewport.height(D.ReferenceHeight)
	local viewW: number = if camera ~= nil then camera.ViewportSize.X else viewH -- no camera yet: a square screen
	local touch = HudViewport.touch(UserInputService.TouchEnabled)
	return HousePromptRules.fit(viewW, viewH, touch, SettingsRules.scale(viewH, D), D.LabelTextSize, D)
end

-- the pill's px size at its scale `s` with its row's floor `minH`, measured from the content `content` draws (yields
-- while a text is measured)
local function measure(
	prompt: ProximityPrompt,
	input: HousePromptRules.Input,
	s: number,
	minH: number
): (number, number)
	local D = Kit.Display
	local text, isKey =
		HousePromptRules.cap(input, prompt.KeyboardKeyCode.Name, prompt.GamepadKeyCode.Name, Kit.Player.PromptTapWord)
	local capW, capH = HudText.width(text, HudText.Size.Label), D.LabelTextSize
	if isKey then
		capW, capH = HousePromptRules.keyCap(capW, HudLook.number(N.KeyCapSize), HudLook.number(N.KeyPaddingX))
	end
	local line = HousePromptRules.subLine(prompt.ObjectText)
	return HousePromptRules.size({
		capW = capW,
		capH = capH,
		actionW = HudText.width(prompt.ActionText, HudText.Size.Chip),
		actionH = D.ChipTextSize,
		subW = if line ~= nil then HudText.width(line, HudText.Size.Label) else nil,
		subH = if line ~= nil then D.LabelTextSize else nil,
		padLeft = HousePromptRules.padLeft(isKey, HudLook.number(N.RowGap), HudLook.number(N.PillLargePaddingX)),
		gap = HudLook.number(N.RowGap),
		padRight = HudLook.number(N.PillLargePaddingX),
		unit = HudLook.number(N.Unit),
		minH = minH,
		scale = s,
	})
end

-- the glass pill and its hold fill, at scale `s`
local function pill(billboard: BillboardGui, s: number): (Frame, Frame)
	local face = Instance.new("Frame")
	face.Size = UDim2.new()
	face.AutomaticSize = Enum.AutomaticSize.XY
	HudText.plate(face, HudText.PlateRole.Panel)
	HudLook.corner(face)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = HudLook.color(N.Led)
	fill.BackgroundTransparency = HudLook.number(N.HighlightTransparency)
	fill.BorderSizePixel = 0
	HudLook.corner(fill)
	fill.Parent = face
	local scale = Instance.new("UIScale")
	scale.Scale = s
	scale.Parent = face
	face.Parent = billboard
	return face, fill
end

-- the pill's row: the cap, then the action over its sub-line, at least `minH` tall (centred in it, none when 0);
-- returns the action's and sub-line's texts
local function content(
	face: Frame,
	prompt: ProximityPrompt,
	input: HousePromptRules.Input,
	minH: number
): (TextLabel, TextLabel)
	local row = stack(face, Enum.FillDirection.Horizontal, HudLook.number(N.RowGap), 1)
	if minH > 0 then
		local floor = Instance.new("UISizeConstraint")
		floor.MinSize = Vector2.new(0, minH)
		floor.Parent = row
	end
	local text, isKey =
		HousePromptRules.cap(input, prompt.KeyboardKeyCode.Name, prompt.GamepadKeyCode.Name, Kit.Player.PromptTapWord)
	pad(row, isKey)
	if isKey then
		HudChips.key(row, text).root.LayoutOrder = 1
	else
		words(row, text, HudText.Size.Label, HudText.Role.Secondary, 1)
	end
	local column = stack(row, Enum.FillDirection.Vertical, HudLook.number(N.Unit), 2)
	local action = words(column, prompt.ActionText, HudText.Size.Chip, HudText.Role.Primary, 1)
	local sub = words(column, "", HudText.Size.Label, HudText.Role.Secondary, 2)
	return action, sub
end

-- the prompt's words now: the action, and the sub-line shown only when it has one
local function wordsOf(prompt: ProximityPrompt, action: TextLabel, sub: TextLabel)
	HudText.text(action, prompt.ActionText)
	local line = HousePromptRules.subLine(prompt.ObjectText)
	sub.Visible = line ~= nil
	HudText.text(sub, if line ~= nil then line else "")
end

-- a touch or click on the pill holds the prompt until that input is released, on the pill or anywhere else
-- (UserInputService.InputEnded, connected only while held, as HudInputs' drag), while ClickablePrompt is on
local function press(face: Frame, prompt: ProximityPrompt, scope: Scope.Scope)
	local button = Instance.new("ImageButton")
	button.Size = UDim2.fromScale(1, 1)
	button.BackgroundTransparency = CLEAR
	button.ImageTransparency = CLEAR
	button.AutoButtonColor = false
	button.Active = prompt.ClickablePrompt
	button.ZIndex = face.ZIndex + 1
	button.Parent = face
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
		if PRESS[input.UserInputType] == true and prompt.ClickablePrompt and held == nil then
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
local function pend(face: Frame, prompt: ProximityPrompt, scope: Scope.Scope)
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
			-- its own box over the face's content: the pill's plate already carries the one UIStroke a GuiObject draws
			local box = Instance.new("Frame")
			box.Size = UDim2.fromScale(1, 1)
			box.BackgroundTransparency = CLEAR
			box.BorderSizePixel = 0
			box.ZIndex = face.ZIndex + 2
			HudLook.corner(box)
			box.Parent = face
			local stop =
				HudPulse.outline(box, HudLook.color(N.Led), player:GetAttribute(Kit.House.ReduceMotion) == true)
			stopPulse = function()
				stop()
				box:Destroy()
			end
		end)
	end
	scope:add(prompt:GetAttributeChangedSignal(PENDING):Connect(sync))
	scope:add(clear)
	sync()
end

-- the billboard `w` by `h` px, moved by the prompt's UIOffset
local function place(billboard: BillboardGui, prompt: ProximityPrompt, w: number, h: number)
	billboard.Size = UDim2.fromOffset(w, h)
	local x, y = HousePromptRules.offset(prompt.UIOffset.X, prompt.UIOffset.Y, w, h)
	billboard.SizeOffset = Vector2.new(x, y)
end

-- the billboard's size follows the pill's once laid out; a 0 read keeps the measured size
local function fit(billboard: BillboardGui, face: Frame, prompt: ProximityPrompt, scope: Scope.Scope)
	local function resize()
		local size = face.AbsoluteSize
		if HousePromptRules.settled(size.X, size.Y) then
			place(billboard, prompt, size.X, size.Y)
		end
	end
	scope:add(face:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize))
	resize()
end

-- the follow-ups of a drawn prompt: its words, PromptOff and its end
local function follow(prompt: ProximityPrompt, action: TextLabel, sub: TextLabel, scope: Scope.Scope)
	wordsOf(prompt, action, sub)
	local function refresh()
		wordsOf(prompt, action, sub)
	end
	scope:add(prompt:GetPropertyChangedSignal("ActionText"):Connect(refresh))
	scope:add(prompt:GetPropertyChangedSignal("ObjectText"):Connect(refresh))
	scope:add(prompt:GetAttributeChangedSignal(OFF):Connect(function()
		if isOff(prompt) then
			hide(prompt)
		end
	end))
	scope:add(prompt.Destroying:Connect(function()
		hide(prompt)
	end))
end

-- puts a prompt this script can't draw back to Roblox's default style, for good, so Roblox draws it; warns once, as
-- the mark keeps the script from taking it again
local function giveBack(prompt: ProximityPrompt, why: string)
	hide(prompt)
	prompt.Style = DEFAULT
	prompt:SetAttribute(HOUSE, Mark.Returned)
	warn("HousePrompts: " .. prompt:GetFullName() .. " left to Roblox's own prompt: " .. why)
end

-- the prompt's billboard and pill on `part`, its Instances and connections in `scope`, at its measured size from the
-- first frame; returns whether it drew, false when the prompt was hidden while measuring (`clean` no longer its drawn
-- cleanup)
local function build(
	prompt: ProximityPrompt,
	part: Instance,
	input: HousePromptRules.Input,
	scope: Scope.Scope,
	clean: () -> ()
): boolean
	local s, minH = fitNow()
	local w, h = measure(prompt, input, s, minH)
	if drawn[prompt] ~= clean then
		return false
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = HousePromptRules.Name.Billboard
	billboard.Adornee = part
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.ResetOnSpawn = false
	billboard.Active = true
	billboard.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	scope:add(billboard)
	local face, fill = pill(billboard, s)
	local action, sub = content(face, prompt, input, minH)
	press(face, prompt, scope)
	hold(fill, prompt, scope)
	pend(face, prompt, scope)
	follow(prompt, action, sub, scope)
	place(billboard, prompt, w, h)
	billboard.Parent = playerGui
	fit(billboard, face, prompt, scope)
	return true
end

local function show(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	hide(prompt)
	if not HousePromptRules.draws(markOf(prompt) == Mark.Adopted, isOff(prompt), prompt.Style == CUSTOM) then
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
	local ok, result = pcall(build, prompt, part, input, scope, clean)
	if not ok then
		giveBack(prompt, "error building the pill: " .. tostring(result))
	end
end

-- the script's own connections, for its lifetime
local scriptScope = Scope.new()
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
