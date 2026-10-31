-- Photo mode (phase 5q, README section 28), on each client: a free camera for shots, with every screen UI hidden.
-- On and off. Kit.PhotoMode.Key or the PHOTO disc turns it on; the Key again or the overlay's EXIT turns it off, and so
-- do a death, the character leaving or a new one, the player boarding a lift (the LiftAttribute set; it can't start
-- in a car either), the camera taken by another script (its CameraType changed) or a new CurrentCamera.
-- On. It records the camera's FieldOfView, Focus, CFrame, CameraSubject and CameraType, each core UI type's state, and
-- every ScreenGui in PlayerGui that is on; then sets the camera Scriptable, turns the core UI off, and turns those
-- ScreenGuis off (all but its own and Keep's: the teleport's fade and Roblox's touch controls). Each frame it turns off
-- again any ScreenGui that has come on, recording it too. The proximity prompts are off (ProximityPromptService), the
-- mouse in its default behaviour, the character still: its HumanoidRootPart anchored locally (the client owns its
-- character, so everyone sees it hold) and the Humanoid's Jumping state off (which also hides the touch jump button).
-- The LocalPlayer's Attribute is true, which the dance HUD reads to leave its ScreenGui alone.
-- Off. Everything goes back as recorded: the recorded ScreenGuis on, each core UI type, the prompts, the mouse, the
-- root's Anchored, the jump, the attribute; the camera's fields last, CameraType last of them (not when another script
-- took the camera; the subject and CFrame not when the subject has left the game, a respawn's case).
-- The camera. Bound to the render step at Camera plus RenderAfter, after the lift rumble and ECLIPSE's shake, so it is
-- the CFrame drawn; it starts where the camera was, at its FieldOfView clamped to FovMin..FovMax. It flies level along
-- the Humanoid's MoveDirection at Speed: whatever control system runs (WASD and the arrows, a gamepad's left stick, the
-- touch thumbstick) moves the Humanoid relative to the current camera, this one, and MoveDirection carries that as a
-- world direction while the root is anchored. Up and Down, a gamepad's PadUp and PadDown, or the touch UP and DOWN keys
-- fly it straight up and down. A drag on empty screen (mouse, either button, or one finger) or a gamepad's right stick
-- turns it, at rates for LookFov scaled by the FieldOfView, the pitch within PitchMax. Its position stays within Radius
-- of the HumanoidRootPart, read each frame. The wheel, or the overlay's minus and plus, steps the FieldOfView by
-- FovStep; Slower and Faster, or the overlay's keys, step the speed by SpeedStep. No collision.
-- The UI, in the house UI kit's look (Kit.Display), every text through HudText (ReplicatedStorage.DalbitPlayer.HudText:
-- LabelFont, capitals, a text role and size). The PHOTO disc on the right edge, its word in the Secondary role at
-- LabelTextSize as the other discs', its place among the discs this player has from
-- ReplicatedStorage.DalbitPlayer.EdgeSlot, re-placed when the screen, the staff attribute or DanceShown (the dance disc
-- below it, shown only in the club) changes; hidden while photo mode is on; while the player is in a lift car
-- (LiftAttribute set) it stays in place dimmed, its word Disabled and its ring at DisabledTransparency, and takes no
-- press until they leave the car. While photo mode is on, one overlay: one plate of Kit.Display's black glass at
-- PlateTransparency with its GlassEdge line at PlateEdgeTransparency, ScreenMargin under the top middle, holding the
-- controls row (EXIT, SPEED and FOV with their minus and plus keys, each key ringed in Ring at KeyRingTransparency,
-- each as wide as its words) over the keyboard's or the touch screen's hint, and on touch UP over DOWN on a plate at
-- the bottom right. Every overlay text is in the Primary role (full Led) at HudText's Control size. A tap on empty
-- screen (moving under TapSlop, within TapTime) shows or hides it; the mouse pointer shows only with it. Sizes are px
-- at ReferenceHeight under a UIScale of the HUD scale (the viewport's height over ReferenceHeight, clamped to
-- MinScale..MaxScale).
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
local HudText = require(folder:WaitForChild("HudText"))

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
local DANCE_SHOWN = cfg("DanceShown")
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
local RING_WIDTH = look("RingWidth")
local KEY_H, GAP, PAD_X, UNIT = cfg("KeyHeight"), cfg("RowGap"), cfg("ChipPaddingX"), cfg("Unit")
local SIZE = "Control" -- HudText's size for every overlay text: Kit.Display.ControlTextSize
local ROLE = "Primary" -- every overlay text, keys at rest too: full Led

local function stroke(parent: Instance, color: Color3, transparency: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Transparency = transparency
	s.Thickness = RING_WIDTH
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

-- the width a key or readout needs for the widest of `texts` at SIZE: ChipPaddingX each side, rounded up to Unit,
-- at least `least`
local function widthFor(texts: { string }, least: number): number
	local w = 0
	for _, t in texts do
		w = math.max(w, HudText.width(t, SIZE))
	end
	return math.max(least, math.ceil((w + 2 * PAD_X) / UNIT) * UNIT)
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

-- A flush key: the plate's glass a touch darker (Button), its words through HudText, a Ring at KeyRingTransparency;
-- lit() rings it in RingLit.
type Key = { button: TextButton, ring: UIStroke }
local function key(parent: Instance, text: string, width: number, order: number): Key
	local b = HudText.new("TextButton", nil, { text = text, role = ROLE, size = SIZE })
	b.Size = UDim2.fromOffset(width, KEY_H)
	b.LayoutOrder = order
	b.BackgroundColor3 = look("Button")
	b.BackgroundTransparency = look("ButtonTransparency")
	b.BorderSizePixel = 0
	b.Parent = parent
	return { button = b, ring = stroke(b, look("Ring"), cfg("KeyRingTransparency")) }
end
local function lit(k: Key, on: boolean)
	k.ring.Color = if on then look("RingLit") else look("Ring")
	k.ring.Transparency = if on then 0 else cfg("KeyRingTransparency")
end

-- ---------------------------------------------------------------- the GUI
local gui = Instance.new("ScreenGui")
gui.Name = "PhotoMode"
gui.ResetOnSpawn = false
gui.DisplayOrder = cfg("DisplayOrder")
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- the PHOTO disc: black glass, a ring, its word through HudText at LabelTextSize (times the HUD scale, as the other
-- discs' words), in the Secondary role at rest as theirs
local disc = HudText.new("TextButton")
disc.Name = "Disc"
disc.AnchorPoint = Vector2.new(1, 0.5)
disc.BackgroundColor3 = look("Glass")
disc.BackgroundTransparency = look("GlassTransparency")
disc.BorderSizePixel = 0
local discWord = HudText.new("TextLabel", disc, { text = cfg("ButtonText"), role = "Secondary", size = "Label" })
discWord.Size = UDim2.fromScale(1, 1)
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = disc
end
local discRing = stroke(disc, look("Ring"), look("RingTransparency"))
disc.Parent = gui

-- the disc dimmed and unresponsive in a lift car (its word Disabled, its ring at DisabledTransparency), at rest
-- elsewhere
local function dim()
	local role, ring, responds = PhotoRules.disc(
		player:GetAttribute(LIFT) ~= nil,
		{ role = "Secondary", ring = look("RingTransparency") },
		{ role = "Disabled", ring = cfg("DisabledTransparency") }
	)
	HudText.role(discWord, role)
	discRing.Transparency = ring
	disc.Interactable = responds
end
dim()

-- the overlay: each piece on the black glass plate, at the HUD scale
local overlay = Instance.new("Frame")
overlay.Name = "Overlay"
overlay.Size = UDim2.fromScale(1, 1)
overlay.BackgroundTransparency = 1
overlay.Visible = false
overlay.Parent = gui
-- a holder for a plate, padded by RingWidth so the plate's edge line (drawn outside it) lies inside the holder on
-- every side; nothing above it clips
local function holder(name: string, anchor: Vector2): (Frame, UIScale)
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = anchor
	f.AutomaticSize = Enum.AutomaticSize.XY
	f.BackgroundTransparency = 1
	f.ClipsDescendants = false
	f.Parent = overlay
	list(f, Enum.FillDirection.Vertical)
	local pad = Instance.new("UIPadding")
	local p = UDim.new(0, RING_WIDTH)
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = p, p, p, p
	pad.Parent = f
	local scale = Instance.new("UIScale")
	scale.Parent = f
	return f, scale
end

-- A plate: Kit.Display's black glass at PlateTransparency with its GlassEdge line at PlateEdgeTransparency, square as
-- the lift HUD's panel, sized to its content with RowGap inside; a press on it is not a tap on empty screen.
local function plate(parent: Instance, name: string, order: number, direction: Enum.FillDirection): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.LayoutOrder = order
	f.Active = true
	f.AutomaticSize = Enum.AutomaticSize.XY
	f.BackgroundColor3 = look("Glass")
	f.BackgroundTransparency = cfg("PlateTransparency")
	f.BorderSizePixel = 0
	stroke(f, look("GlassEdge"), cfg("PlateEdgeTransparency"))
	local pad = Instance.new("UIPadding")
	local p = UDim.new(0, GAP)
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = p, p, p, p
	pad.Parent = f
	list(f, direction)
	f.Parent = parent
	return f
end

-- the top: one plate at the top middle, the controls row over the hint
local top, topScale = holder("Top", Vector2.new(0.5, 0))
local topPlate = plate(top, "Plate", 1, Enum.FillDirection.Vertical)
local bar = Instance.new("Frame")
bar.Name = "Controls"
bar.LayoutOrder = 1
bar.AutomaticSize = Enum.AutomaticSize.XY
bar.BackgroundTransparency = 1
list(bar, Enum.FillDirection.Horizontal)
bar.Parent = topPlate

-- a readout's words: its name and its value
local function readoutText(name: string, value: number): string
	return string.format("%s %g", cfg(name), value)
end
-- the readouts as wide as their widest values; the minus and plus keys square, EXIT as wide as its word
local READOUT_W = widthFor({
	readoutText("SpeedText", cfg("SpeedMax")),
	readoutText("SpeedText", cfg("SpeedMin")),
	readoutText("FovText", cfg("FovMax")),
	readoutText("FovText", cfg("FovMin")),
}, KEY_H)
local STEP_W = widthFor({ cfg("MinusText"), cfg("PlusText") }, KEY_H)
local function readout(order: number): TextLabel
	local t = HudText.new("TextLabel", bar, { role = ROLE, size = SIZE })
	t.LayoutOrder = order
	t.Size = UDim2.fromOffset(READOUT_W, KEY_H)
	return t
end

local exitKey = key(bar, cfg("ExitText"), widthFor({ cfg("ExitText") }, KEY_H), 1)
local speedDown = key(bar, cfg("MinusText"), STEP_W, 2)
local speedText = readout(3)
local speedUp = key(bar, cfg("PlusText"), STEP_W, 4)
local fovDown = key(bar, cfg("MinusText"), STEP_W, 5)
local fovText = readout(6)
local fovUp = key(bar, cfg("PlusText"), STEP_W, 7)

local hint = HudText.new("TextLabel", topPlate, { role = ROLE, size = SIZE })
hint.Name = "Hint"
hint.LayoutOrder = 2
hint.Size = UDim2.new()
hint.AutomaticSize = Enum.AutomaticSize.XY

-- on touch: UP over DOWN at the bottom right, as wide as the wider word
local flyPad, padScale = holder("Fly", Vector2.new(1, 1))
local flyPlate = plate(flyPad, "Keys", 1, Enum.FillDirection.Vertical)
local FLY_W = widthFor({ cfg("UpText"), cfg("DownText") }, KEY_H)
local upKey = key(flyPlate, cfg("UpText"), FLY_W, 1)
local downKey = key(flyPlate, cfg("DownText"), FLY_W, 2)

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
		[cfg("EdgeDance")] = player:GetAttribute(DANCE_SHOWN) == true,
	}, gui.AbsoluteSize.Y, s, P)
	disc.Visible = slot ~= nil and not active
	if slot then
		disc.Size = UDim2.fromOffset(slot.size, slot.size)
		disc.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
	end
	discWord.TextSize = cfg("LabelTextSize") * s
	local margin = cfg("ScreenMargin") * s
	topScale.Scale, padScale.Scale = s, s
	top.Position = UDim2.new(0.5, 0, 0, margin)
	flyPad.Position = UDim2.new(1, -margin, 1, -margin)
end
player:GetAttributeChangedSignal(STAFF):Connect(place)
player:GetAttributeChangedSignal(DANCE_SHOWN):Connect(place)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
local function watchViewport()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end
	place()
end
watchViewport()

-- ---------------------------------------------------------------- state
local saved = {} -- the camera's recorded fields
local held = {} -- ScreenGui -> true: the ones photo mode turned off
local coreWas = {} -- CoreGuiType -> on
local promptsWere, mouseWas, iconWas = true, Enum.MouseBehavior.Default, true
local heldRoot: BasePart? = nil -- the root photo mode anchored, and how it was
local anchoredWas = false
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
	HudText.text(speedText, readoutText("SpeedText", speed))
	HudText.text(fovText, readoutText("FovText", fov))
end

local function showOverlay(on: boolean)
	overlay.Visible = on
	UserInputService.MouseIconEnabled = on
end

-- the living character's Humanoid and its root, or nil
local function bodyOf(): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 and humanoid.RootPart then
		return humanoid, humanoid.RootPart
	end
	return nil, nil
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
	local humanoid, root = bodyOf()
	if not (camera and humanoid and root) then
		leave(true)
		return
	end
	local stick = rightStick()
	if stick then
		yaw, pitch = PhotoRules.look(yaw, pitch, stick.X * dt, -stick.Y * dt, rate(cfg("PadLook")), PITCH_MAX)
	end
	local turn = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0)
	local move = humanoid.MoveDirection
	local dir = Vector3.new(PhotoRules.fly(move.X, move.Z, vertical()))
	local p, c = pos + dir * speed * dt, root.Position
	pos = Vector3.new(PhotoRules.clamp(p.X, p.Y, p.Z, c.X, c.Y, c.Z, RADIUS))
	camera.CFrame = CFrame.new(pos) * turn
	camera.Focus = CFrame.new(pos)
	camera.FieldOfView = fov
	PhotoRules.hold(held, playerGui:GetChildren(), skip)
end

local function enter()
	local camera = workspace.CurrentCamera
	local humanoid, root = bodyOf()
	if active or not (camera and humanoid and root) or player:GetAttribute(LIFT) ~= nil then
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
	heldRoot, anchoredWas = root, root.Anchored
	root.Anchored = true
	jumper, jumpWas = humanoid, humanoid:GetStateEnabled(Enum.HumanoidStateType.Jumping)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	player:SetAttribute(ATTRIBUTE, true)
	-- the overlay
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	HudText.text(hint, if touch then cfg("TouchHint") else cfg("KeysHint"))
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
	if heldRoot then
		heldRoot.Anchored = anchoredWas
		heldRoot = nil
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
