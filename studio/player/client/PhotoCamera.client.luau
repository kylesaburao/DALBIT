-- Photo mode (phase 5q, README section 28), on each client: a free camera for shots, with every screen UI hidden.
-- On and off. Kit.PhotoMode.Key or the PHOTO disc turns it on; the Key again or the overlay's EXIT turns it off, and so
-- do a death, the character leaving or a new one, the player boarding a lift (the LiftAttribute set; it can't start
-- in a car either), the camera taken by another script (its CameraType changed) or a new CurrentCamera.
-- On. It records the camera's FieldOfView, Focus, CFrame, CameraSubject and CameraType, each core UI type's state,
-- and every ScreenGui in PlayerGui that is on; then sets the camera Scriptable, turns the core UI off, and turns those
-- ScreenGuis off (all but its own and Keep's: the teleport's fade and Roblox's touch controls). Each frame it turns off
-- again any ScreenGui that has come on, recording it too. The proximity prompts are off (ProximityPromptService), the
-- mouse in its default behaviour, the character still: the PlayerModule's ControlModule moves no one (its
-- moveFunction a no-op, one stop sent first) and the Humanoid's Jumping state is off (which also hides the touch jump
-- button). The LocalPlayer's Attribute is true, which the dance HUD reads to leave its ScreenGui alone.
-- Off. Everything goes back as recorded: the recorded ScreenGuis on, each core UI type, the prompts, the mouse, the
-- move function, the jump, the attribute; the camera's fields last, CameraType last of them (not when another script
-- took the camera; the subject and CFrame not when the subject has left the game, a respawn's case).
-- The camera. Bound to the render step at Camera plus RenderAfter, after the lift rumble and ECLIPSE's shake, so it is
-- the CFrame drawn; it starts where the camera was, at its FieldOfView clamped to FovMin..FovMax. The ControlModule's
-- move vector (WASD and the arrows, a gamepad's left stick, the touch thumbstick) flies it along the view at Speed; Up
-- and Down, a gamepad's PadUp and PadDown, or the touch UP and DOWN keys fly it straight up and down. A drag on empty
-- screen (mouse, either button, or one finger) or a gamepad's right stick turns it, at rates for LookFov scaled by the
-- FieldOfView, the pitch within PitchMax. Its position stays within Radius of the HumanoidRootPart, read each frame.
-- The wheel, or the overlay's minus and plus, steps the FieldOfView by FovStep; Slower and Faster, or the overlay's
-- keys, step the speed by SpeedStep. No collision.
-- The UI, in the house UI kit's look (Kit.Display, its LabelFont for every text). The PHOTO disc on the right edge, its
-- place among the discs this player has from ReplicatedStorage.DalbitPlayer.EdgeSlot, re-placed when the screen or the
-- staff attribute changes; hidden while photo mode is on; while the player is in a lift car (LiftAttribute set) it
-- stays in place dimmed, label and ring at DisabledTransparency, and takes no press until they leave the car. While
-- photo mode is on, one overlay at Faint: a black glass bar at the top middle (EXIT, SPEED and FOV with their minus and
-- plus keys), the keyboard's or the touch screen's hint under it, and on touch UP over DOWN at the bottom right. A tap
-- on empty screen (moving under TapSlop, within TapTime) shows or hides it; the mouse pointer shows only with it. Sizes
-- are px at ReferenceHeight under a UIScale of the HUD scale (the viewport's height over ReferenceHeight, clamped to
-- MinScale..MaxScale); the bar with its hint and the UP and DOWN pair are each a CanvasGroup at Faint.
-- Values: ReplicatedStorage.DalbitPlayer.PhotoMode (Kit.PhotoMode); the look: ReplicatedStorage.DalbitDisplay.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.PhotoCamera. Mirror of
-- studio/player/client/PhotoCamera.client.luau in the project folder.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local folder = script.Parent
local config = folder:WaitForChild("PhotoMode")
local display = ReplicatedStorage:WaitForChild("DalbitDisplay")
local PhotoRules = require(folder:WaitForChild("PhotoRules"))
local EdgeSlot = require(folder:WaitForChild("EdgeSlot"))

local function cfg(name: string): any
	return config:GetAttribute(name)
end
local function look(name: string): any
	return display:GetAttribute(name)
end
-- the values EdgeSlot reads by name (ScreenMargin, ButtonSize, ButtonGap)
local P = setmetatable({}, {
	__index = function(_, name)
		return cfg(name)
	end,
})

local KEY = Enum.KeyCode[cfg("Key")]
local UP, DOWN = Enum.KeyCode[cfg("Up")], Enum.KeyCode[cfg("Down")]
local SLOWER, FASTER = Enum.KeyCode[cfg("Slower")], Enum.KeyCode[cfg("Faster")]
local PAD_UP, PAD_DOWN = Enum.KeyCode[cfg("PadUp")], Enum.KeyCode[cfg("PadDown")]
local ATTRIBUTE, LIFT, STAFF = cfg("Attribute"), cfg("LiftAttribute"), cfg("StaffAttribute")
local RADIUS, PITCH_MAX = cfg("Radius"), math.rad(cfg("PitchMax"))
local STEP_NAME = "PhotoCamera" -- the render step binding's name
local KEEP = {}
for _, name in string.split(cfg("Keep"), ",") do
	KEEP[name] = true
end
-- the camera's fields photo mode records, in the order they are put back: CameraType last, so the camera's own
-- control starts from the recorded CFrame
local CAMERA = { "FieldOfView", "Focus", "CFrame", "CameraSubject", "CameraType" }
-- every core UI type but All
local CORE = {}
for _, t in Enum.CoreGuiType:GetEnumItems() do
	if t ~= Enum.CoreGuiType.All then
		table.insert(CORE, t)
	end
end
local function setCore(t: Enum.CoreGuiType, on: boolean)
	StarterGui:SetCoreGuiEnabled(t, on)
end
local function getCore(t: Enum.CoreGuiType): boolean
	return StarterGui:GetCoreGuiEnabled(t)
end

-- ---------------------------------------------------------------- the look (Kit.Display)
local LED, LED_DIM = look("Led"), look("LedDim")
local FONT = Font.new(look("LabelFont"), Enum.FontWeight[look("LabelFontWeight")])
local RING_WIDTH = look("RingWidth")
local CHIP_H, CHIP_TEXT, LABEL_TEXT = cfg("ChipHeight"), cfg("ChipTextSize"), cfg("LabelTextSize")
local GAP = cfg("RowGap")

local function stroke(parent: Instance, color: Color3, transparency: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Transparency = transparency
	s.Thickness = RING_WIDTH
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function textOf(inst: TextLabel | TextButton, value: string, size: number)
	inst.FontFace = FONT
	inst.TextSize = size
	inst.TextScaled = false
	inst.TextWrapped = false
	inst.TextColor3 = LED
	inst.Text = value
end

local function list(parent: Instance, direction: Enum.FillDirection): UIListLayout
	local l = Instance.new("UIListLayout")
	l.FillDirection = direction
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.Padding = UDim.new(0, GAP)
	l.Parent = parent
	return l
end

-- A flush key: the panel's glass a touch darker, a thin ring, its label at rest (LedDim); lit() rings it in RingLit
-- with its label at full Led.
type Key = { button: TextButton, ring: UIStroke }
local function key(parent: Instance, label: string, width: number, order: number): Key
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(width, CHIP_H)
	b.LayoutOrder = order
	b.AutoButtonColor = false
	b.BackgroundColor3 = look("Button")
	b.BackgroundTransparency = look("ButtonTransparency")
	b.BorderSizePixel = 0
	textOf(b, label, CHIP_TEXT)
	b.TextTransparency = LED_DIM
	b.Parent = parent
	return { button = b, ring = stroke(b, look("Ring"), look("RingTransparency")) }
end
local function lit(k: Key, on: boolean)
	k.ring.Color = if on then look("RingLit") else look("Ring")
	k.ring.Transparency = if on then 0 else look("RingTransparency")
	k.button.TextTransparency = if on then 0 else LED_DIM
end

-- ---------------------------------------------------------------- the GUI
local gui = Instance.new("ScreenGui")
gui.Name = "PhotoMode"
gui.ResetOnSpawn = false
gui.DisplayOrder = cfg("DisplayOrder")
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- the PHOTO disc: black glass, a ring, its label at rest
local disc = Instance.new("TextButton")
disc.Name = "Disc"
disc.AnchorPoint = Vector2.new(1, 0.5)
disc.AutoButtonColor = false
disc.BackgroundColor3 = look("Glass")
disc.BackgroundTransparency = look("GlassTransparency")
disc.BorderSizePixel = 0
textOf(disc, cfg("ButtonText"), LABEL_TEXT)
disc.TextTransparency = LED_DIM
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = disc
end
local discRing = stroke(disc, look("Ring"), look("RingTransparency"))
disc.Parent = gui

-- the disc dimmed and unresponsive in a lift car, at rest elsewhere
local function dim()
	local label, ring, responds = PhotoRules.disc(
		player:GetAttribute(LIFT) ~= nil,
		LED_DIM,
		look("RingTransparency"),
		cfg("DisabledTransparency")
	)
	disc.TextTransparency, discRing.Transparency = label, ring
	disc.Interactable = responds
end
dim()

-- the overlay: its pieces each a CanvasGroup at Faint, sized to its content (a group renders to a texture, so a
-- small one stays crisp)
local overlay = Instance.new("Frame")
overlay.Name = "Overlay"
overlay.Size = UDim2.fromScale(1, 1)
overlay.BackgroundTransparency = 1
overlay.Visible = false
overlay.Parent = gui
local function group(name: string, anchor: Vector2): CanvasGroup
	local g = Instance.new("CanvasGroup")
	g.Name = name
	g.AnchorPoint = anchor
	g.AutomaticSize = Enum.AutomaticSize.XY
	g.BackgroundTransparency = 1
	g.GroupTransparency = cfg("Faint")
	g.Parent = overlay
	return g
end

-- the top: the bar over the hint, at the top middle
local top = group("Top", Vector2.new(0.5, 0))
list(top, Enum.FillDirection.Vertical)
local topScale = Instance.new("UIScale")
topScale.Parent = top

local bar = Instance.new("Frame")
bar.Name = "Bar"
bar.LayoutOrder = 1
bar.Active = true -- a press on the bar is not a tap on empty screen
bar.AutomaticSize = Enum.AutomaticSize.XY
bar.BackgroundColor3 = look("Glass")
bar.BackgroundTransparency = look("GlassTransparency")
bar.BorderSizePixel = 0
stroke(bar, look("GlassEdge"), look("GlassEdgeTransparency"))
do
	local pad = Instance.new("UIPadding")
	local p = UDim.new(0, GAP)
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = p, p, p, p
	pad.Parent = bar
end
list(bar, Enum.FillDirection.Horizontal)
bar.Parent = top

local function readout(order: number): TextLabel
	local t = Instance.new("TextLabel")
	t.LayoutOrder = order
	t.Size = UDim2.fromOffset(cfg("ReadoutWidth"), CHIP_H)
	t.BackgroundTransparency = 1
	textOf(t, "", CHIP_TEXT)
	t.Parent = bar
	return t
end

local exitKey = key(bar, cfg("ExitText"), cfg("ExitWidth"), 1)
local speedDown = key(bar, cfg("MinusText"), cfg("StepWidth"), 2)
local speedText = readout(3)
local speedUp = key(bar, cfg("PlusText"), cfg("StepWidth"), 4)
local fovDown = key(bar, cfg("MinusText"), cfg("StepWidth"), 5)
local fovText = readout(6)
local fovUp = key(bar, cfg("PlusText"), cfg("StepWidth"), 7)

local hint = Instance.new("TextLabel")
hint.Name = "Hint"
hint.LayoutOrder = 2
hint.AutomaticSize = Enum.AutomaticSize.XY
hint.BackgroundTransparency = 1
textOf(hint, "", LABEL_TEXT)
hint.Parent = top

-- on touch: UP over DOWN at the bottom right
local flyPad = group("Fly", Vector2.new(1, 1))
list(flyPad, Enum.FillDirection.Vertical)
local padScale = Instance.new("UIScale")
padScale.Parent = flyPad
local upKey = key(flyPad, cfg("UpText"), cfg("FlyWidth"), 1)
local downKey = key(flyPad, cfg("DownText"), cfg("FlyWidth"), 2)

gui.Parent = playerGui

-- ---------------------------------------------------------------- the layout
local function hudScale(): number
	local camera = workspace.CurrentCamera
	local viewH = if camera then camera.ViewportSize.Y else cfg("ReferenceHeight")
	return math.clamp(viewH / cfg("ReferenceHeight"), cfg("MinScale"), cfg("MaxScale"))
end

local active = false

local function place()
	local s = hudScale()
	local slot = EdgeSlot.place(look("EdgeButtons"), cfg("EdgeSelf"), {
		[cfg("EdgeStaff")] = player:GetAttribute(STAFF) == true,
	}, gui.AbsoluteSize.Y, s, P)
	disc.Visible = slot ~= nil and not active
	if slot then
		disc.Size = UDim2.fromOffset(slot.size, slot.size)
		disc.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
	end
	disc.TextSize = LABEL_TEXT * s
	local margin = cfg("ScreenMargin") * s
	topScale.Scale, padScale.Scale = s, s
	top.Position = UDim2.new(0.5, 0, 0, margin)
	flyPad.Position = UDim2.new(1, -margin, 1, -margin)
end
player:GetAttributeChangedSignal(STAFF):Connect(place)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
local function watchViewport()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end
	place()
end
watchViewport()

-- ---------------------------------------------------------------- the character's controls
local controls = nil -- the PlayerModule's ControlModule, once loaded
task.spawn(function()
	local module = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")
	local ok, playerModule = pcall(require, module)
	if ok then
		controls = playerModule:GetControls()
	end
end)
local function stay() end -- the move function while photo mode is on

-- ---------------------------------------------------------------- state
local saved = {} -- the camera's recorded fields
local held = {} -- ScreenGui -> true: the ones photo mode turned off
local coreWas = {} -- CoreGuiType -> on
local promptsWere, mouseWas, iconWas = true, Enum.MouseBehavior.Default, true
local moveWas = nil
local jumper: Humanoid? = nil -- the Humanoid whose jump photo mode turned off, and how it was
local jumpWas = true
local cameraWatch: RBXScriptConnection? = nil
local pos, yaw, pitch, fov, speed = Vector3.zero, 0, 0, 0, 0
local drag = nil -- the press turning the view: { input, mouse, at, moved }
local flying = {} -- InputObject -> 1 or -1: touches holding UP or DOWN

local function skip(g: Instance): boolean
	return g == gui or not g:IsA("ScreenGui") or KEEP[g.Name] == true
end

local function readouts()
	speedText.Text = string.format("%s %g", cfg("SpeedText"), speed)
	fovText.Text = string.format("%s %g", cfg("FovText"), fov)
end

local function showOverlay(on: boolean)
	overlay.Visible = on
	UserInputService.MouseIconEnabled = on
end

local function rootOf(): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		return humanoid.RootPart
	end
	return nil
end

-- the vertical flight from the keys, a gamepad and the touch keys: 1 up, -1 down, 0 none
local function vertical(): number
	local v = 0
	if not UserInputService:GetFocusedTextBox() then
		if UserInputService:IsKeyDown(UP) then
			v += 1
		end
		if UserInputService:IsKeyDown(DOWN) then
			v -= 1
		end
	end
	if UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, PAD_UP) then
		v += 1
	end
	if UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, PAD_DOWN) then
		v -= 1
	end
	for _, d in flying do
		v += d
	end
	return math.clamp(v, -1, 1)
end

-- a gamepad's right stick past the deadzone, or nil
local function rightStick(): Vector3?
	if not UserInputService:GetGamepadConnected(Enum.UserInputType.Gamepad1) then
		return nil
	end
	for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			return if input.Position.Magnitude > cfg("PadDeadzone") then input.Position else nil
		end
	end
	return nil
end

-- the look's rate for `degrees` per unit at LookFov, at the current FieldOfView
local function rate(degrees: number): number
	return math.rad(degrees) * fov / cfg("LookFov")
end

local leave: (boolean) -> ()

local function frame(dt: number)
	local camera = workspace.CurrentCamera
	local root = rootOf()
	if not (camera and root) then
		leave(true)
		return
	end
	local stick = rightStick()
	if stick then
		yaw, pitch = PhotoRules.look(yaw, pitch, stick.X * dt, -stick.Y * dt, rate(cfg("PadLook")), PITCH_MAX)
	end
	local turn = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0)
	local move = if controls then controls:GetMoveVector() else Vector3.zero
	local dir = turn:VectorToWorldSpace(Vector3.new(move.X, 0, move.Z)) + Vector3.new(0, vertical(), 0)
	if dir.Magnitude > 1 then
		dir = dir.Unit
	end
	local p, c = pos + dir * speed * dt, root.Position
	pos = Vector3.new(PhotoRules.clamp(p.X, p.Y, p.Z, c.X, c.Y, c.Z, RADIUS))
	camera.CFrame = CFrame.new(pos) * turn
	camera.Focus = CFrame.new(pos)
	camera.FieldOfView = fov
	PhotoRules.hold(held, playerGui:GetChildren(), skip)
end

local function enter()
	local camera = workspace.CurrentCamera
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if active or not (controls and camera and humanoid and rootOf()) or player:GetAttribute(LIFT) ~= nil then
		return
	end
	active = true
	saved = PhotoRules.save(camera, CAMERA)
	local cf = camera.CFrame
	local rx, ry = cf:ToEulerAnglesYXZ()
	pos, yaw, pitch = cf.Position, ry, math.clamp(rx, -PITCH_MAX, PITCH_MAX)
	fov = math.clamp(camera.FieldOfView, cfg("FovMin"), cfg("FovMax"))
	speed = cfg("Speed")
	camera.CameraType = Enum.CameraType.Scriptable
	cameraWatch = camera:GetPropertyChangedSignal("CameraType"):Connect(function()
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			leave(false)
		end
	end)
	-- the UI
	coreWas = PhotoRules.coreOff(CORE, getCore, setCore, Enum.CoreGuiType.All)
	PhotoRules.hold(held, playerGui:GetChildren(), skip)
	promptsWere = ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false
	mouseWas, iconWas = UserInputService.MouseBehavior, UserInputService.MouseIconEnabled
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	-- the character
	moveWas = controls.moveFunction
	controls.moveFunction = stay
	player:Move(Vector3.zero)
	jumper, jumpWas = humanoid, humanoid:GetStateEnabled(Enum.HumanoidStateType.Jumping)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	player:SetAttribute(ATTRIBUTE, true)
	-- the overlay
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	hint.Text = if touch then cfg("TouchHint") else cfg("KeysHint")
	flyPad.Visible = UserInputService.TouchEnabled
	readouts()
	place()
	showOverlay(true)
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + cfg("RenderAfter"), frame)
end

-- photo mode off; restoreCamera false leaves the camera to the script that took it
leave = function(restoreCamera: boolean)
	if not active then
		return
	end
	active = false
	RunService:UnbindFromRenderStep(STEP_NAME)
	if cameraWatch then
		cameraWatch:Disconnect()
		cameraWatch = nil
	end
	drag = nil
	table.clear(flying)
	lit(upKey, false)
	lit(downKey, false)
	PhotoRules.release(held)
	PhotoRules.coreBack(coreWas, setCore)
	ProximityPromptService.Enabled = promptsWere
	UserInputService.MouseBehavior = mouseWas
	showOverlay(false)
	UserInputService.MouseIconEnabled = iconWas
	if controls then
		controls.moveFunction = moveWas
	end
	if jumper then
		jumper:SetStateEnabled(Enum.HumanoidStateType.Jumping, jumpWas)
		jumper = nil
	end
	player:SetAttribute(ATTRIBUTE, nil)
	local camera = workspace.CurrentCamera
	if restoreCamera and camera then
		-- a subject that has left the game (a respawn) is not put back, nor the view it was seen in
		local subject = saved.CameraSubject
		if subject and not subject:IsDescendantOf(game) then
			saved.CameraSubject, saved.CFrame, saved.Focus = nil, nil, nil
		end
		PhotoRules.restore(camera, saved, CAMERA)
	end
	place()
end

local function toggle()
	if active then
		leave(true)
	else
		enter()
	end
end

-- ---------------------------------------------------------------- input
disc.Activated:Connect(enter)
exitKey.button.Activated:Connect(function()
	leave(true)
end)
local function stepper(k: Key, by: () -> ())
	k.button.Activated:Connect(function()
		by()
		readouts()
	end)
end
stepper(speedDown, function()
	speed = PhotoRules.step(speed, -cfg("SpeedStep"), cfg("SpeedMin"), cfg("SpeedMax"))
end)
stepper(speedUp, function()
	speed = PhotoRules.step(speed, cfg("SpeedStep"), cfg("SpeedMin"), cfg("SpeedMax"))
end)
stepper(fovDown, function()
	fov = PhotoRules.step(fov, -cfg("FovStep"), cfg("FovMin"), cfg("FovMax"))
end)
stepper(fovUp, function()
	fov = PhotoRules.step(fov, cfg("FovStep"), cfg("FovMin"), cfg("FovMax"))
end)
-- UP and DOWN fly while a touch (or the mouse) holds them, lit meanwhile
for _, entry in { { k = upKey, d = 1 }, { k = downKey, d = -1 } } do
	entry.k.button.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if active and (t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1) then
			flying[input] = entry.d
			lit(entry.k, true)
		end
	end)
end
local function released(input: InputObject)
	if flying[input] then
		local d = flying[input]
		flying[input] = nil
		local still = false
		for _, other in flying do
			still = still or other == d
		end
		if not still then
			lit(if d > 0 then upKey else downKey, false)
		end
	end
end

local function isPress(t: Enum.UserInputType): boolean
	return t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.MouseButton2 or t == Enum.UserInputType.Touch
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == KEY then
		toggle()
	elseif not active then
		return
	elseif input.KeyCode == SLOWER or input.KeyCode == FASTER then
		local by = if input.KeyCode == FASTER then cfg("SpeedStep") else -cfg("SpeedStep")
		speed = PhotoRules.step(speed, by, cfg("SpeedMin"), cfg("SpeedMax"))
		readouts()
	elseif isPress(input.UserInputType) and not drag then
		local mouse = input.UserInputType ~= Enum.UserInputType.Touch
		drag = { input = input, mouse = mouse, at = os.clock(), moved = 0 }
		if mouse then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		end
	end
end)

UserInputService.InputChanged:Connect(function(input, processed)
	if not active then
		return
	end
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseWheel and not processed then
		local by = if input.Position.Z > 0 then -cfg("FovStep") else cfg("FovStep") -- wheel up narrows the view
		fov = PhotoRules.step(fov, by, cfg("FovMin"), cfg("FovMax"))
		readouts()
	elseif drag and ((drag.mouse and t == Enum.UserInputType.MouseMovement) or input == drag.input) then
		local d = input.Delta
		drag.moved += d.Magnitude
		local k = rate(cfg(if drag.mouse then "MouseLook" else "TouchLook"))
		yaw, pitch = PhotoRules.look(yaw, pitch, d.X, d.Y, k, PITCH_MAX)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	released(input)
	if not (active and drag) then
		return
	end
	local ends = if drag.mouse then input.UserInputType == drag.input.UserInputType else input == drag.input
	if ends then
		local tap = PhotoRules.isTap(drag.moved, os.clock() - drag.at, cfg("TapSlop"), cfg("TapTime"))
		if drag.mouse then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
		drag = nil
		if tap then
			showOverlay(not overlay.Visible)
		end
	end
end)

-- ---------------------------------------------------------------- what ends it
player:GetAttributeChangedSignal(LIFT):Connect(function()
	if player:GetAttribute(LIFT) ~= nil then
		leave(true)
	end
	dim()
end)
local function watchCharacter(character: Model)
	leave(true)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Connect(function()
		leave(true)
	end)
end
player.CharacterAdded:Connect(watchCharacter)
player.CharacterRemoving:Connect(function()
	leave(true)
end)
if player.Character then
	task.spawn(watchCharacter, player.Character)
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	leave(false)
	watchViewport()
end)
