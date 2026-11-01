--!strict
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
-- ReplicatedStorage.DalbitPlayer.EdgeSlot, re-placed when the screen changes or a disc comes or goes
-- (Kit.Display.EdgePresence); hidden while photo mode is on; while the player is in a lift car
-- (LiftAttribute set) it stays in place dimmed, its word and its ring Disabled (Kit.Display's text and ring roles), and
-- takes no press until they leave the car. While photo mode is on, one overlay: one plate of Kit.Display's black glass
-- in the Solid plate role, ScreenMargin under the top middle, holding the controls row (EXIT, SPEED and FOV with their
-- minus and plus keys, each key's ring in the Strong ring role,
-- each as wide as its words) over the keyboard's or the touch screen's hint, and on touch UP over DOWN on a plate at
-- the bottom right. Every overlay text is in the Primary role (full Led) at HudText's Control size. A tap on empty
-- screen (moving under TapSlop, within TapTime) shows or hides it; the mouse pointer shows only with it. Sizes are px
-- at ReferenceHeight under a UIScale of the HUD scale (the viewport's height over ReferenceHeight, clamped to
-- MinScale..MaxScale).
-- Values: ReplicatedStorage.DalbitPlayer.PhotoMode (Kit.PhotoMode); the look: ReplicatedStorage.DalbitDisplay; the
-- names: PhotoNames.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.PhotoCamera. Mirror of
-- studio/player/client/PhotoCamera.client.luau in the project folder.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

-- the shared PlaceNames' type from its static path; the runtime require below waits for it by name
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))

local WARN = "DalbitPlayer.PhotoCamera: " -- this script's warnings start with its name

local player = Players.LocalPlayer
local folder = script.Parent
local PlayerNames = require("./PlayerNames")
local Names = require("./PhotoNames")
local ROBLOX, SHARED = PlayerNames.Roblox, PlayerNames.Shared
local PLACE = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local playerGui = player:WaitForChild(ROBLOX.PlayerGui)
local config = folder:WaitForChild(PlayerNames.Config.PhotoMode)
local display = ReplicatedStorage:WaitForChild(PLACE.Display)
local PhotoRules = require("./PhotoRules")
local EdgeSlot = require("./EdgeSlot")
local HudText = require("./HudText")

local function cfg(name: string): any
	return config:GetAttribute(name)
end
local function look(name: string): any
	return display:GetAttribute(name)
end
-- the values EdgeSlot reads (PhotoMode.server publishes them once, before the Configuration's Parent)
local P: EdgeSlot.Spacing = table.freeze({
	ScreenMargin = cfg("ScreenMargin"),
	ButtonSize = cfg("ButtonSize"),
	ButtonGap = cfg("ButtonGap"),
	RowGap = cfg("RowGap"),
})

-- the key Kit.PhotoMode names under `field`; a name that is no key stops the script, naming the field
local function keyCode(field: string): Enum.KeyCode
	local name = cfg(field)
	local code = Enum.KeyCode:FromName(name)
	if code == nil then
		error(WARN .. field .. " " .. tostring(name) .. " is not a KeyCode")
	end
	return code
end
local KEY = keyCode("Key")
local UP, DOWN = keyCode("Up"), keyCode("Down")
local SLOWER, FASTER = keyCode("Slower"), keyCode("Faster")
local PAD_UP, PAD_DOWN = keyCode("PadUp"), keyCode("PadDown")
local ATTRIBUTE: string, LIFT: string = cfg("Attribute"), cfg("LiftAttribute")
local PRESENCE: string = look("EdgePresence")
local RADIUS: number, PITCH_MAX: number = cfg("Radius"), math.rad(cfg("PitchMax"))
local KEEP: { [string]: boolean } = {}
for _, name in string.split(cfg("Keep"), ",") do
	KEEP[name] = true
end
table.freeze(KEEP)
-- the camera's fields photo mode records, in the order they are put back: CameraType last, so the camera's own
-- control starts from the recorded CFrame
local CAMERA = table.freeze({ "FieldOfView", "Focus", "CFrame", "CameraSubject", "CameraType" })
-- every core UI type but All
local CORE: { Enum.CoreGuiType } = {}
for _, t in Enum.CoreGuiType:GetEnumItems() do
	if t ~= Enum.CoreGuiType.All then
		table.insert(CORE, t)
	end
end
table.freeze(CORE)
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

-- A flush key: the plate's glass a touch darker (Button), its words through HudText, its ring in the Strong ring role;
-- lit() switches it to Lit.
type Key = { button: TextButton, ring: UIStroke }
local function key(parent: Instance, text: string, width: number, order: number): Key
	local b = HudText.new("TextButton", nil, { text = text, role = ROLE, size = SIZE })
	b.Size = UDim2.fromOffset(width, KEY_H)
	b.LayoutOrder = order
	b.BackgroundColor3 = look("Button")
	b.BackgroundTransparency = look("ButtonTransparency")
	b.BorderSizePixel = 0
	b.Parent = parent
	return { button = b, ring = HudText.ring(b, "Strong") }
end
local function lit(k: Key, on: boolean)
	HudText.ringRole(k.ring, if on then "Lit" else "Strong")
end

-- ---------------------------------------------------------------- the GUI
local gui = Instance.new("ScreenGui")
gui.Name = Names.Inst.Gui
gui.ResetOnSpawn = false
gui.DisplayOrder = cfg("DisplayOrder")
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- the PHOTO disc: black glass, a ring, its word through HudText at LabelTextSize (times the HUD scale, as the other
-- discs' words), in the Secondary role at rest as theirs
local disc = HudText.new("TextButton")
disc.Name = Names.Inst.Disc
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
local discRing = HudText.ring(disc, "Rest")
disc.Parent = gui

-- the disc dimmed and unresponsive in a lift car (its word and its ring Disabled), at rest elsewhere
local function dim()
	local role, ring, responds = PhotoRules.disc(
		player:GetAttribute(LIFT) ~= nil,
		{ role = "Secondary", ring = "Rest" },
		{ role = "Disabled", ring = "Disabled" }
	)
	HudText.role(discWord, role)
	HudText.ringRole(discRing, ring)
	disc.Interactable = responds
end
dim()

-- the overlay: each piece on the black glass plate, at the HUD scale
local overlay = Instance.new("Frame")
overlay.Name = Names.Inst.Overlay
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

-- A plate: Kit.Display's black glass in the Solid plate role, square as the lift HUD's panel, sized to its content
-- with RowGap inside; a press on it is not a tap on empty screen.
local function plate(parent: Instance, name: string, order: number, direction: Enum.FillDirection): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.LayoutOrder = order
	f.Active = true
	f.AutomaticSize = Enum.AutomaticSize.XY
	HudText.plate(f, "Solid")
	local pad = Instance.new("UIPadding")
	local p = UDim.new(0, GAP)
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = p, p, p, p
	pad.Parent = f
	list(f, direction)
	f.Parent = parent
	return f
end

-- the top: one plate at the top middle, the controls row over the hint
local top, topScale = holder(Names.Inst.Top, Vector2.new(0.5, 0))
local topPlate = plate(top, Names.Inst.Plate, 1, Enum.FillDirection.Vertical)
local bar = Instance.new("Frame")
bar.Name = Names.Inst.Controls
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

-- the hint: one or two lines (the keyboard's), as wide as its longest
local hint = HudText.new("TextLabel", topPlate, { role = ROLE, size = SIZE, lines = true })
hint.Name = Names.Inst.Hint
hint.LayoutOrder = 2
hint.Size = UDim2.new()
hint.AutomaticSize = Enum.AutomaticSize.XY

-- on touch: UP over DOWN at the bottom right, as wide as the wider word
local flyPad, padScale = holder(Names.Inst.Fly, Vector2.new(1, 1))
local flyPlate = plate(flyPad, Names.Inst.Keys, 1, Enum.FillDirection.Vertical)
local FLY_W = widthFor({ cfg("UpText"), cfg("DownText") }, KEY_H)
local upKey = key(flyPlate, cfg("UpText"), FLY_W, 1)
local downKey = key(flyPlate, cfg("DownText"), FLY_W, 2)

gui.Parent = playerGui

-- ---------------------------------------------------------------- the layout
local function hudScale(): number
	local camera = workspace.CurrentCamera
	local viewH = if camera ~= nil then camera.ViewportSize.Y else cfg("ReferenceHeight")
	return math.clamp(viewH / cfg("ReferenceHeight"), cfg("MinScale"), cfg("MaxScale"))
end

local active = false

local function place()
	local s = hudScale()
	local slot =
		EdgeSlot.place(look("EdgeButtons"), cfg("EdgeSelf"), EdgeSlot.shown(player, PRESENCE), gui.AbsoluteSize.Y, s, P)
	disc.Visible = slot ~= nil and not active
	if slot ~= nil then
		disc.Size = UDim2.fromOffset(slot.size, slot.size)
		disc.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
	end
	HudText.scale(discWord, s)
	local margin = cfg("ScreenMargin") * s
	topScale.Scale, padScale.Scale = s, s
	top.Position = UDim2.new(0.5, 0, 0, margin)
	flyPad.Position = UDim2.new(1, -margin, 1, -margin)
end
-- script-lifetime: the presence attributes and this script's own GUI (ResetOnSpawn off) live for the whole session
EdgeSlot.watch(player, PRESENCE, place)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
local viewportWatch: RBXScriptConnection? = nil -- the current camera's, replaced with the camera
local function watchViewport()
	if viewportWatch ~= nil then
		viewportWatch:Disconnect()
		viewportWatch = nil
	end
	local camera = workspace.CurrentCamera
	if camera ~= nil then
		viewportWatch = camera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end
	place()
end
watchViewport()

-- ---------------------------------------------------------------- state
local saved: { [string]: any } = {} -- the camera's recorded fields, by name
local held: { [ScreenGui]: boolean } = {} -- the ones photo mode turned off
local coreWas: { [Enum.CoreGuiType]: boolean } = {} -- each core UI type: on
local promptsWere, mouseWas, iconWas = true, Enum.MouseBehavior.Default, true
local heldRoot: BasePart? = nil -- the root photo mode anchored, and how it was
local anchoredWas = false
local jumper: Humanoid? = nil -- the Humanoid whose jump photo mode turned off, and how it was
local jumpWas = true
local cameraWatch: RBXScriptConnection? = nil
local pos, yaw, pitch, fov, speed = Vector3.zero, 0, 0, 0, 0
-- the press turning the view: the input, whether it is the mouse's, when it began and how far it has moved
type Drag = { input: InputObject, mouse: boolean, at: number, moved: number }
local drag: Drag? = nil
local flying: { [InputObject]: number } = {} -- 1 or -1: touches holding UP or DOWN

-- a reason photo mode couldn't start, warned once each
local warned: { [string]: boolean } = {}
local function warnOnce(reason: string)
	if warned[reason] == nil then
		warned[reason] = true
		warn(WARN .. reason)
	end
end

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
	local humanoid = if character ~= nil then character:FindFirstChildOfClass(ROBLOX.Humanoid) else nil
	if humanoid ~= nil and humanoid.Health > 0 and humanoid.RootPart ~= nil then
		return humanoid, humanoid.RootPart
	end
	return nil, nil
end

-- the vertical flight from the keys, a gamepad and the touch keys: 1 up, -1 down, 0 none
local function vertical(): number
	local v = 0
	if UserInputService:GetFocusedTextBox() == nil then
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
-- photo mode is one of the edge panels, one open at a time (EdgeSlot.panel, set below): turning it on closes another
-- disc's panel, and another disc's panel opening turns it off
local edge: EdgeSlot.Panel

local function frame(dt: number)
	local camera = workspace.CurrentCamera
	local humanoid, root = bodyOf()
	if camera == nil or humanoid == nil or root == nil then
		-- the character dead or gone (its own events end photo mode too) or no camera: photo mode ends
		leave(true)
		return
	end
	local stick = rightStick()
	if stick ~= nil then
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
	-- already on, or in a lift car (its disc dimmed, by design): nothing to start
	if active or player:GetAttribute(LIFT) ~= nil then
		return
	end
	if camera == nil or humanoid == nil or root == nil then
		warnOnce("photo mode needs a camera and a living character")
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
	RunService:BindToRenderStep(Names.RenderStep, Enum.RenderPriority.Camera.Value + cfg("RenderAfter"), frame)
	edge.open()
end

-- photo mode off; restoreCamera false leaves the camera to the script that took it
leave = function(restoreCamera: boolean)
	if not active then
		return
	end
	active = false
	RunService:UnbindFromRenderStep(Names.RenderStep)
	if cameraWatch ~= nil then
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
	if heldRoot ~= nil then
		heldRoot.Anchored = anchoredWas
		heldRoot = nil
	end
	if jumper ~= nil then
		jumper:SetStateEnabled(Enum.HumanoidStateType.Jumping, jumpWas)
		jumper = nil
	end
	player:SetAttribute(ATTRIBUTE, nil)
	local camera = workspace.CurrentCamera
	if restoreCamera and camera ~= nil then
		-- a subject that has left the game (a respawn) is not put back, nor the view it was seen in
		local subject: Instance? = saved.CameraSubject
		if subject ~= nil and not subject:IsDescendantOf(game) then
			saved.CameraSubject, saved.CFrame, saved.Focus = nil, nil, nil
		end
		PhotoRules.restore(camera, saved, CAMERA)
	end
	place()
	edge.close()
end
edge = EdgeSlot.panel(player, look("EdgeOpenAttribute"), PRESENCE, cfg("EdgeSelf"), function(open: boolean)
	if open then
		enter()
	else
		leave(true)
	end
end)

local function toggle()
	if active then
		leave(true)
	else
		enter()
	end
end

-- ---------------------------------------------------------------- input
-- Every input connection is script-lifetime: its GUI (ResetOnSpawn off) and UserInputService last the whole session.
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
	entry.k.button.InputBegan:Connect(function(input: InputObject)
		local t = input.UserInputType
		if active and (t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1) then
			flying[input] = entry.d
			lit(entry.k, true)
		end
	end)
end
local function released(input: InputObject)
	local d = flying[input]
	if d ~= nil then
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

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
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
	elseif isPress(input.UserInputType) and drag == nil then
		local mouse = input.UserInputType ~= Enum.UserInputType.Touch
		drag = { input = input, mouse = mouse, at = os.clock(), moved = 0 }
		if mouse then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		end
	end
end)

UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
	if not active then
		return
	end
	local turning = drag
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseWheel and not processed then
		local by = if input.Position.Z > 0 then -cfg("FovStep") else cfg("FovStep") -- wheel up narrows the view
		fov = PhotoRules.step(fov, by, cfg("FovMin"), cfg("FovMax"))
		readouts()
	elseif turning ~= nil and ((turning.mouse and t == Enum.UserInputType.MouseMovement) or input == turning.input) then
		local d = input.Delta
		turning.moved += d.Magnitude
		local k = rate(cfg(if turning.mouse then "MouseLook" else "TouchLook"))
		yaw, pitch = PhotoRules.look(yaw, pitch, d.X, d.Y, k, PITCH_MAX)
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	released(input)
	local turning = drag
	if not active or turning == nil then
		return
	end
	local ends = if turning.mouse then input.UserInputType == turning.input.UserInputType else input == turning.input
	if ends then
		local tap = PhotoRules.isTap(turning.moved, os.clock() - turning.at, cfg("TapSlop"), cfg("TapTime"))
		if turning.mouse then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
		drag = nil
		if tap then
			showOverlay(not overlay.Visible)
		end
	end
end)

-- ---------------------------------------------------------------- what ends it
-- script-lifetime, as the player's and the workspace's signals below; a Humanoid's Died ends with its character
player:GetAttributeChangedSignal(LIFT):Connect(function()
	if player:GetAttribute(LIFT) ~= nil then
		leave(true)
	end
	dim()
end)
local function watchCharacter(character: Model)
	leave(true)
	local humanoid = character:WaitForChild(ROBLOX.Humanoid) :: Humanoid
	humanoid.Died:Connect(function()
		leave(true)
	end)
end
player.CharacterAdded:Connect(watchCharacter)
player.CharacterRemoving:Connect(function()
	leave(true)
end)
if player.Character ~= nil then
	task.spawn(watchCharacter, player.Character)
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	leave(false)
	watchViewport()
end)
