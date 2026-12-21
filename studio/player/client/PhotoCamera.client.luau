--!strict
-- PHOTO owns the free camera, input and the hold on other HUD roots.
-- PhotoControls places the live overlay. The shot survives hiding controls.
local Fusion = require("../Packages/Fusion")
local Kit = require("../DalbitShared/Kit")
local Host = require("./HudHost")
local Photo = require("./PhotoSheet")
local Controls = require("./PhotoControls")
local Profile = require("./ProfileState")
local Tabs = require("./MoonTabs")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

-- the shared PlaceNames' type from its static path; the runtime require below waits for it by name
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))

local WARN = "DalbitPlayer.PhotoCamera: " -- this script's warnings start with its name

local player = Players.LocalPlayer
local folder = script.Parent
local JumpHold = require("./JumpHold")
local PlayerNames = require("./PlayerNames")
local Names = require("./PhotoNames")
local ROBLOX, SHARED = PlayerNames.Roblox, PlayerNames.Shared
local A, PROP = Names.Attr, Names.Prop
local PLACE = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local playerGui = player:WaitForChild(ROBLOX.PlayerGui)
local config = folder:WaitForChild(PlayerNames.Config.PhotoMode)
local display = ReplicatedStorage:WaitForChild(PLACE.Display)
local PhotoRules = require("./PhotoRules")
local PhotoHold = require("./PhotoHold")
local PhotoExtras = require("./PhotoExtras")
local PromptGate = require("./PromptGate")
local EdgeSlot = require("./EdgeSlot")
local HudLook = require("./HudLook")
local HudViewport = require("./HudViewport")
local HudNames = require("./HudNames")
local HudIcons = require("./HudIcons")
local EdgeDisc = require("./EdgeDisc")
local LOOK = HudLook.Name

local function cfg(name: string): any
	return config:GetAttribute(name)
end
local function look(name: string): any
	return display:GetAttribute(name)
end
-- the key Kit.PhotoMode names under `field`; a name that is no key stops the script, naming the field
local function keyCode(field: string): Enum.KeyCode
	local name = cfg(field)
	local code = Enum.KeyCode:FromName(name)
	if code == nil then
		error(WARN .. field .. " " .. tostring(name) .. " is not a KeyCode")
	end
	return code
end
local KEY = keyCode(A.Key)
local UP, DOWN = keyCode(A.Up), keyCode(A.Down)
local SLOWER, FASTER = keyCode(A.Slower), keyCode(A.Faster)
local PAD_UP, PAD_DOWN = keyCode(A.PadUp), keyCode(A.PadDown)
local ATTRIBUTE: string, LIFT: string = cfg(A.Attribute), cfg(A.LiftAttribute)
local PRESENCE: string = look(LOOK.EdgePresence)
local RADIUS: number, PITCH_MAX: number = cfg(A.Radius), math.rad(cfg(A.PitchMax))
local KEEP: { [string]: boolean } = {}
for _, name in string.split(cfg(A.Keep), ",") do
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

local MARKS: PhotoRules.Marks =
	{ line = cfg(A.HintLine), unit = cfg(A.HintUnit), open = cfg(A.KeyOpen), close = cfg(A.KeyClose) }
local leave: (boolean) -> ()
local scope = Fusion.scoped(Fusion)
local gui = scope:New("ScreenGui")({
	Name = Names.Inst.Gui,
	ResetOnSpawn = false,
	DisplayOrder = cfg(A.DisplayOrder),
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	ScreenInsets = Enum.ScreenInsets.None,
	Parent = playerGui,
}) :: ScreenGui
local active = false
local speed, fov = 0, 0
-- photo mode on (set below, with the state it records)
local enter: () -> ()
-- the PHOTO disc (EdgeDisc: the camera icon, its hover label ButtonText), placed by HudRail; a press turns
-- photo mode on
local disc = EdgeDisc.new(gui, {
	name = cfg(A.EdgeSelf),
	icon = HudIcons.Name.camera,
	label = cfg(A.ButtonText),
	eligible = function()
		return not active
	end,
	onActivated = function()
		enter()
	end,
})

-- the disc Unavailable (dimmed, no press) in a lift car, at rest elsewhere
local function dim()
	EdgeDisc.state(disc, if player:GetAttribute(LIFT) ~= nil then HudNames.State.Unavailable else HudNames.State.Rest)
end
dim()

-- ---------------------------------------------------------------- state
local saved: { [string]: any } = {} -- the camera's recorded fields, by name
local hold: PhotoHold.Hold? = nil -- the HUD held off while photo mode is on
local coreWas: { [Enum.CoreGuiType]: boolean } = {} -- each core UI type: on
local mouseWas, iconWas = Enum.MouseBehavior.Default, true
local heldRoot: BasePart? = nil -- the root photo mode anchored, and how it was
local anchoredWas = false
local jumper: Humanoid? = nil
local cameraWatch: RBXScriptConnection? = nil
local pos, yaw, pitch = Vector3.zero, 0, 0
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

-- PlayerGui's children photo mode leaves alone: its own GUI, Keep's, and any class PhotoNames.Held doesn't name
local function skip(g: Instance): boolean
	local held = g:IsA(Names.Held.ScreenGui) or g:IsA(Names.Held.BillboardGui)
	return g == gui or KEEP[g.Name] == true or not held
end

local extras = PhotoExtras.new({
	player = player,
	config = config,
	display = display,
	loadingName = PLACE.DisplayLoading,
	gui = gui,
})
table.insert(scope, extras.destroy)
local overlay = false
local choice: boolean? = nil
local readouts: () -> ()
local function showOverlay(on: boolean)
	overlay = on
	UserInputService.MouseIconEnabled = on
	readouts()
end
local function back()
	if choice ~= nil then
		choice = nil
		readouts()
	else
		leave(true)
	end
end
local function preview()
	showOverlay(false)
end
local function store()
	if Profile.view() ~= nil and Profile.canBuy() then
		leave(true)
		Tabs.openStore(Kit.PhotoMode.PassKey)
	end
end
local function overlayRows(touch: boolean, pad: boolean): Photo.Overlay?
	if not active or not overlay then
		return nil
	end
	if not extras.holder() then
		choice = nil
	end
	return Photo.overlay({
		shown = overlay,
		touch = touch,
		pass = player:GetAttribute(cfg(A.PassAttribute)) == true,
		staff = player:GetAttribute(cfg(A.StaffAttribute)) == true,
		speed = {
			name = cfg(A.SpeedText),
			value = speed,
			min = cfg(A.SpeedMin),
			max = cfg(A.SpeedMax),
			step = cfg(A.SpeedStep),
			set = function(value)
				speed = value
				readouts()
			end,
		},
		fov = {
			name = cfg(A.FovText),
			value = fov,
			min = cfg(A.FovMin),
			max = cfg(A.FovMax),
			step = cfg(A.FovStep),
			set = function(value)
				fov = value
				readouts()
			end,
		},
		hints = if pad
			then { "LEFT STICK FLY    RIGHT STICK LOOK", "R1/L1 UP/DOWN    X HIDE/SHOW    B BACK" }
			else Photo.lines(cfg(if touch then A.TouchHint else A.KeysHint), MARKS),
		exit = function()
			leave(true)
		end,
		filter = function()
			choice = true
			readouts()
		end,
		frame = function()
			choice = false
			readouts()
		end,
		stamp = function()
			extras.stamp()
			preview()
		end,
		stamped = extras.stamped(),
		store = if Profile.view() ~= nil and Profile.canBuy() then store else nil,
	})
end
readouts = Controls.mount(scope, {
	gui = gui,
	disc = disc.root,
	overlay = overlayRows,
	back = back,
	flying = flying,
	choice = function()
		if choice == nil then
			return nil
		end
		return extras.choices(choice, back, preview)
	end,
})
table.insert(scope, Profile.changed:Connect(readouts))
for _, key in { A.PassAttribute, A.StaffAttribute } do
	table.insert(scope, player:GetAttributeChangedSignal(cfg(key)):Connect(readouts))
end
table.insert(
	scope,
	Host.claim(gui.Name, function(screen)
		extras.scale(screen.scale)
		return nil
	end, function() end)
)
HudViewport.confine(gui)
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
			return if input.Position.Magnitude > cfg(A.PadDeadzone) then input.Position else nil
		end
	end
	return nil
end

-- the look's rate for `degrees` per unit at LookFov, at the current FieldOfView
local function rate(degrees: number): number
	return math.rad(degrees) * fov / cfg(A.LookFov)
end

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
		yaw, pitch = PhotoRules.look(yaw, pitch, stick.X * dt, -stick.Y * dt, rate(cfg(A.PadLook)), PITCH_MAX)
	end
	local turn = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0)
	local move = humanoid.MoveDirection
	local dir = Vector3.new(PhotoRules.fly(move.X, move.Z, vertical()))
	local p, c = pos + dir * speed * dt, root.Position
	pos = Vector3.new(PhotoRules.clamp(p.X, p.Y, p.Z, c.X, c.Y, c.Z, RADIUS))
	camera.CFrame = CFrame.new(pos) * turn
	camera.Focus = CFrame.new(pos)
	camera.FieldOfView = fov
end

enter = function()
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
	Host.invalidate()
	saved = PhotoRules.save(camera, CAMERA)
	local cf = camera.CFrame
	local rx, ry = cf:ToEulerAnglesYXZ()
	pos, yaw, pitch = cf.Position, ry, math.clamp(rx, -PITCH_MAX, PITCH_MAX)
	-- the camera's own FieldOfView in whole degrees (the readout's width holds whole values), within range
	fov = math.clamp(math.round(camera.FieldOfView), cfg(A.FovMin), cfg(A.FovMax))
	speed = cfg(A.Speed)
	camera.CameraType = Enum.CameraType.Scriptable
	extras.enter(camera)
	cameraWatch = camera:GetPropertyChangedSignal(PROP.CameraType):Connect(function()
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			leave(false)
		end
	end)
	-- the UI
	coreWas = PhotoRules.coreOff(CORE, getCore, setCore, Enum.CoreGuiType.All)
	hold = PhotoHold.start(playerGui, skip)
	PromptGate.hold(PromptGate.Reason.PhotoMode)
	mouseWas, iconWas = UserInputService.MouseBehavior, UserInputService.MouseIconEnabled
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	-- the character
	heldRoot, anchoredWas = root, root.Anchored
	root.Anchored = true
	jumper = humanoid
	JumpHold.set(humanoid, JumpHold.Reason.Photo, true)
	player:SetAttribute(ATTRIBUTE, true)
	choice = nil
	showOverlay(true)

	RunService:BindToRenderStep(Names.RenderStep, Enum.RenderPriority.Camera.Value + cfg(A.RenderAfter), frame)
	edge.open()
end

leave = function(restoreCamera: boolean)
	if not active then
		return
	end
	active = false
	Host.invalidate()
	RunService:UnbindFromRenderStep(Names.RenderStep)
	if cameraWatch ~= nil then
		cameraWatch:Disconnect()
		cameraWatch = nil
	end
	drag = nil
	extras.leave()
	table.clear(flying)
	local holding = hold
	if holding ~= nil then
		hold = nil
		holding.stop()
	end
	PhotoRules.coreBack(coreWas, setCore)
	PromptGate.release(PromptGate.Reason.PhotoMode)
	UserInputService.MouseBehavior = mouseWas
	showOverlay(false)
	UserInputService.MouseIconEnabled = iconWas
	if heldRoot ~= nil then
		heldRoot.Anchored = anchoredWas
		heldRoot = nil
	end
	if jumper ~= nil then
		JumpHold.set(jumper, JumpHold.Reason.Photo, false)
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
	edge.close()
end
edge = EdgeSlot.panel(player, look(LOOK.EdgeOpenAttribute), PRESENCE, cfg(A.EdgeSelf), function(open: boolean)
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
-- UP and DOWN fly while a touch (or the mouse) holds them, lit meanwhile
local function released(input: InputObject)
	flying[input] = nil
end
local function isPress(t: Enum.UserInputType): boolean
	return t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.MouseButton2 or t == Enum.UserInputType.Touch
end

table.insert(
	scope,
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if active and input.KeyCode == Enum.KeyCode.ButtonX then
			showOverlay(not overlay)
		elseif input.KeyCode == KEY then
			toggle()
		elseif not active then
			return
		elseif input.KeyCode == SLOWER or input.KeyCode == FASTER then
			local by = if input.KeyCode == FASTER then cfg(A.SpeedStep) else -cfg(A.SpeedStep)
			speed = PhotoRules.step(speed, by, cfg(A.SpeedMin), cfg(A.SpeedMax))
			readouts()
		elseif isPress(input.UserInputType) and drag == nil then
			local mouse = input.UserInputType ~= Enum.UserInputType.Touch
			drag = { input = input, mouse = mouse, at = os.clock(), moved = 0 }
			if mouse then
				UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
			end
		end
	end)
)

table.insert(
	scope,
	UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
		if not active then
			return
		end
		local turning = drag
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseWheel and not processed then
			local by = if input.Position.Z > 0 then -cfg(A.FovStep) else cfg(A.FovStep) -- wheel up narrows the view
			fov = PhotoRules.step(fov, by, cfg(A.FovMin), cfg(A.FovMax))
			readouts()
		elseif
			turning ~= nil and ((turning.mouse and t == Enum.UserInputType.MouseMovement) or input == turning.input)
		then
			local d = input.Delta
			turning.moved += d.Magnitude
			local k = rate(cfg(if turning.mouse then A.MouseLook else A.TouchLook))
			yaw, pitch = PhotoRules.look(yaw, pitch, d.X, d.Y, k, PITCH_MAX)
		end
	end)
)

table.insert(
	scope,
	UserInputService.InputEnded:Connect(function(input: InputObject)
		released(input)
		local turning = drag
		if not active or turning == nil then
			return
		end
		local ends = if turning.mouse
			then input.UserInputType == turning.input.UserInputType
			else input == turning.input
		if ends then
			local tap = PhotoRules.isTap(turning.moved, os.clock() - turning.at, cfg(A.TapSlop), cfg(A.TapTime))
			if turning.mouse then
				UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			end
			drag = nil
			if tap then
				showOverlay(not overlay)
			end
		end
	end)
)

-- ---------------------------------------------------------------- what ends it
-- script-lifetime, as the player's and the workspace's signals below; a Humanoid's Died ends with its character
table.insert(
	scope,
	player:GetAttributeChangedSignal(LIFT):Connect(function()
		if player:GetAttribute(LIFT) ~= nil then
			leave(true)
		end
		dim()
	end)
)
local died: RBXScriptConnection? = nil
local function watchCharacter(character: Model)
	leave(true)
	local humanoid = character:WaitForChild(ROBLOX.Humanoid) :: Humanoid
	if character ~= player.Character then
		return
	end
	if died ~= nil then
		died:Disconnect()
	end
	died = humanoid.Died:Connect(function()
		leave(true)
	end)
end
table.insert(scope, player.CharacterAdded:Connect(watchCharacter))
table.insert(
	scope,
	player.CharacterRemoving:Connect(function()
		leave(true)
	end)
)
if player.Character ~= nil then
	task.spawn(watchCharacter, player.Character)
end
table.insert(
	scope,
	workspace:GetPropertyChangedSignal(PROP.CurrentCamera):Connect(function()
		leave(false)
	end)
)
for _, connection in edge.connections do
	table.insert(scope, connection)
end
table.insert(
	scope,
	script.Destroying:Connect(function()
		leave(true)
		if died ~= nil then
			died:Disconnect()
		end
		EdgeDisc.destroy(disc)
		Fusion.doCleanup(scope)
	end)
)
