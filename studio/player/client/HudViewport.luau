--!strict
-- The screen the HUD lays out for, with Studio's phone override (brief 61 item 164; docs/ops/ui-loop.md stage 4): Studio
-- can't switch its device emulator from a Play-test agent, so in Studio the LocalPlayer attribute
-- Kit.Display.ViewportOverrideAttribute, a Vector3 (width px, height px, touch 1 or 0), stands for the screen. Outside
-- Studio (RunService:IsStudio() false) the attribute is never read, nothing is connected and no instance is made: every
-- read below gives the real screen. The maths is HudViewportRules's (offline tests: studio/player/tests/hud_viewport.luau).
-- A HUD reads its screen through this module, never the camera or its GUI directly:
--   HudViewport.height(fallback) -> number   the screen's height in px: the override's, else the current camera's
--                                            ViewportSize.Y, else `fallback` (no camera yet)
--   HudViewport.touch(real) -> boolean        whether the screen is touch first: the override's touch, else `real` (the
--                                            caller's own reading of UserInputService)
--   HudViewport.area(gui) -> Vector2          a GUI's area: its AbsoluteSize, under the override the override less the
--                                            GUI's own insets (HudViewportRules.area)
--   HudViewport.safeRight(gui) -> number     the device's safe inset at a GUI's right in px: the real screen's width
--                                            past the GUI's right edge (0 for a GUI that spans the screen, or before
--                                            there is a camera); the override keeps the GUI's own insets, so it is the
--                                            real one (EdgeSlot.place and extent take it)
--   HudViewport.topbar() -> number            the depth of Roblox's topbar band from the screen's top in px (GuiService's
--                                            TopbarInset; the core UI is not confined, so the override keeps the real one)
--   HudViewport.watchTopbar(callback) -> RBXScriptConnection   callback() when the topbar band changes; the caller keeps it
--   HudViewport.watch(callback) -> { RBXScriptConnection }   callback() when the override changes (empty outside
--                                            Studio); the caller keeps the connections for its lifetime
--   HudViewport.watchCamera(callback) -> { RBXScriptConnection }   callback() when workspace.CurrentCamera changes and when the
--                                            current camera's ViewportSize changes (the camera's own connection is swapped
--                                            with the camera and ends with it); the caller keeps the returned connection
--                                            for its lifetime. For a HUD that scales from HudViewport.height
--   HudViewport.confine(gui)                  in Studio, from the first time the override is set, every GuiObject child of
--                                            `gui` (and each one added) sits in one Frame (ROOT_NAME) at the GUI's top
--                                            left, the size of HudViewport.area(gui) (under a UIScale on the GUI,
--                                            divided by its Scale) and clipped while the override is set, so right- and
--                                            bottom-anchored parts land at the override's edges. Cleared, the Frame
--                                            stays, as large as the GUI, unclipped, clear (no fill, no border) and not
--                                            Active, so the GUI draws and takes input as it did without it; it stays
--                                            because a HUD may hold a child's parent (TopStack.hide keeps a row's home),
--                                            which moving the children back would strand. Its connections end with the
--                                            GUI. Nothing outside Studio.
-- snapshot() reads full-screen geometry, movement reservations, scale and preferred input together.
-- localPoint converts a solved box to the given GUI root. jumpButton finds the live control watched by HudHost.
-- A capture is of the whole Studio viewport: the override's screen is its top-left width x height px, and the Studio
-- viewport must be at least that large. The core UI (chat, topbar), BillboardGuis and ProximityPrompts are not confined.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudViewport. Mirror of studio/player/client/HudViewport.luau in the
-- project folder.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local HudViewportRules = require("./HudViewportRules")
local Kit = require("../DalbitShared/Kit")

type Screen = HudViewportRules.Screen

local MODULE = "HudViewport"
local ATTRIBUTE = Kit.Display.ViewportOverrideAttribute
local ROOT_NAME = HudViewportRules.RootName -- the Frame confine() holds a GUI's content in
local VECTOR3 = "Vector3" -- the attribute's value type (typeof)
local ABSOLUTE_SIZE = "AbsoluteSize"
local GUI_OBJECT = "GuiObject"
local UI_SCALE, SCALE = "UIScale", "Scale" -- a GUI-wide UIScale and the property confine() follows
local IS_STUDIO = RunService:IsStudio()
local CURRENT_CAMERA, VIEWPORT_SIZE = "CurrentCamera", "ViewportSize" -- watchCamera's properties
local TOPBAR_PROPERTY = "TopbarInset" -- GuiService's: the topbar's box in screen px

local HudViewport = {}

local warned = false -- one warning for a value that is not a Vector3 with a positive size

-- the override in Studio (nil outside Studio, where the attribute is never read)
local function override(): Screen?
	if not IS_STUDIO then
		return nil
	end
	local value = Players.LocalPlayer:GetAttribute(ATTRIBUTE)
	if value == nil then
		return nil
	end
	local o = if typeof(value) == VECTOR3 then value :: Vector3 else nil
	local screen = if o ~= nil then HudViewportRules.override(o.X, o.Y, o.Z) else nil
	if screen == nil and not warned then
		warned = true
		warn(
			`{MODULE}: {ATTRIBUTE} is not a Vector3 (width, height, touch) with a positive size; the real screen is used`
		)
	end
	return screen
end

-- the current camera's screen, or nil before there is a camera
local function real(touch: boolean): Screen?
	local camera: Camera? = workspace.CurrentCamera
	if camera == nil then
		return nil
	end
	local size = camera.ViewportSize
	return { width = size.X, height = size.Y, touch = touch }
end

function HudViewport.height(fallback: number): number
	local base = real(false)
	local screen =
		HudViewportRules.screen(base or { width = 0, height = fallback, touch = false }, override(), IS_STUDIO)
	return screen.height
end

function HudViewport.touch(realTouch: boolean): boolean
	local screen = HudViewportRules.screen({ width = 0, height = 0, touch = realTouch }, override(), IS_STUDIO)
	return screen.touch
end

function HudViewport.area(gui: GuiBase2d): Vector2
	local size = gui.AbsoluteSize
	local base = real(false)
	if base == nil then
		return size
	end
	local w, h = HudViewportRules.area(size.X, size.Y, base, HudViewportRules.screen(base, override(), IS_STUDIO))
	return Vector2.new(w, h)
end

function HudViewport.safeRight(gui: GuiBase2d): number
	local base = real(false)
	if base == nil then
		return 0
	end
	return math.max(0, base.width - gui.AbsolutePosition.X - gui.AbsoluteSize.X)
end

function HudViewport.topbar(): number
	return GuiService.TopbarInset.Max.Y
end

function HudViewport.watchTopbar(callback: () -> ()): RBXScriptConnection
	return GuiService:GetPropertyChangedSignal(TOPBAR_PROPERTY):Connect(callback)
end

function HudViewport.watch(callback: () -> ()): { RBXScriptConnection }
	if not IS_STUDIO then
		return {}
	end
	return { Players.LocalPlayer:GetAttributeChangedSignal(ATTRIBUTE):Connect(callback) }
end

local function cameraWatch(callback: () -> ()): (RBXScriptConnection, () -> ())
	local sizeWatch: RBXScriptConnection? = nil -- the current camera's, replaced with the camera
	local function follow()
		if sizeWatch ~= nil then
			sizeWatch:Disconnect()
			sizeWatch = nil
		end
		local camera = workspace.CurrentCamera
		if camera ~= nil then
			sizeWatch = camera:GetPropertyChangedSignal(VIEWPORT_SIZE):Connect(callback)
		end
		callback()
	end
	local connection = workspace:GetPropertyChangedSignal(CURRENT_CAMERA):Connect(follow)
	follow()
	return connection,
		function()
			connection:Disconnect()
			if sizeWatch ~= nil then
				sizeWatch:Disconnect()
				sizeWatch = nil
			end
		end
end

function HudViewport.watchCamera(callback: () -> ()): { RBXScriptConnection }
	local connection = cameraWatch(callback)
	return { connection }
end

-- A shorter lifetime can end both the camera and viewport watches together.
function HudViewport.followCamera(callback: () -> ()): () -> ()
	local _, release = cameraWatch(callback)
	return release
end

-- a connection's end, when there is one
local function cut(connection: RBXScriptConnection?)
	if connection ~= nil then
		connection:Disconnect()
	end
end

function HudViewport.confine(gui: ScreenGui)
	if not IS_STUDIO then
		return
	end
	local root: Frame? = nil
	local adding: RBXScriptConnection? = nil -- once the root stands: each child added moves into it
	local scaled: UIScale? = nil -- a UIScale under the GUI scales the root too, so the root's size divides by it
	local scaling: RBXScriptConnection? = nil

	local function hold(child: Instance)
		local r = root
		if r ~= nil and child ~= r and child.Parent == gui and child:IsA(GUI_OBJECT) then
			child.Parent = r
		end
	end

	local function resize()
		local r = root
		if r == nil then
			return
		end
		local found = gui:FindFirstChildOfClass(UI_SCALE)
		local uiScale: UIScale? = if found ~= nil then found :: UIScale else nil
		if uiScale ~= scaled then
			cut(scaling)
			scaled = uiScale
			scaling = if uiScale ~= nil then uiScale:GetPropertyChangedSignal(SCALE):Connect(resize) else nil
		end
		local s = if uiScale ~= nil and uiScale.Scale > 0 then uiScale.Scale else 1
		local size = HudViewport.area(gui) / s
		r.Size = UDim2.fromOffset(size.X, size.Y)
	end

	local function apply()
		local set = override() ~= nil
		if root == nil then
			if not set then
				return
			end
			local made = Instance.new("Frame")
			made.Name = ROOT_NAME
			made.BackgroundTransparency = 1
			made.BorderSizePixel = 0
			made.Active = false -- it takes no input: a press reaches what it holds, or what is behind
			made.Parent = gui
			root = made
			for _, child in gui:GetChildren() do
				hold(child)
			end
			-- deferred: a child is moved once its own parenting has finished
			adding = gui.ChildAdded:Connect(function(child: Instance)
				task.defer(hold, child)
			end)
		end
		local r = root :: Frame
		r.ClipsDescendants = set
		resize()
	end

	local connections = HudViewport.watch(apply)
	table.insert(connections, gui:GetPropertyChangedSignal(ABSOLUTE_SIZE):Connect(apply))
	table.insert(
		connections,
		gui.Destroying:Connect(function()
			for _, c in connections do
				c:Disconnect()
			end
			cut(adding)
			cut(scaling)
		end)
	)
	apply()
end

local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local LeftStackRules = require("./LeftStackRules")
local CHAT_ACTIVE = "ChatActive"
HudViewport.ChatClasses = table.freeze({ "ChatWindowConfiguration", "ChatInputBarConfiguration" })
local Input = game:GetService("UserInputService")
local EdgeSlot = require("./EdgeSlot")
local Names = require("./PlayerNames").Roblox
local SharedLayout = require("../DalbitShared/HudLayout")
local HudRegions = require("./HudRegions")
export type Snapshot = HudRegions.Screen & {
	chat: HudRegions.Rect?,
	origin: Vector2,
	input: Enum.PreferredInput,
	movement: { [string]: HudRegions.Rect },
}

function HudViewport.jumpButton(): GuiObject?
	local gui = Players.LocalPlayer:FindFirstChildOfClass(Names.PlayerGui)
	local controls = if gui ~= nil then gui:FindFirstChild(Names.TouchGui) else nil
	local button = if controls ~= nil then controls:FindFirstChild(Names.JumpButton, true) else nil
	return if button ~= nil and button:IsA(GUI_OBJECT) then button :: GuiObject else nil
end

local function chatBox(origin: Vector2): HudRegions.Rect?
	local window = TextChatService:FindFirstChildOfClass(HudViewport.ChatClasses[1]) :: ChatWindowConfiguration?
	local bar = TextChatService:FindFirstChildOfClass(HudViewport.ChatClasses[2]) :: ChatInputBarConfiguration?
	if window == nil or bar == nil then
		return nil
	end
	local ok, active = pcall(StarterGui.GetCore, StarterGui, CHAT_ACTIVE)
	local function box(p: Vector2, size: Vector2): HudRegions.Rect
		return { x = p.X - origin.X, y = p.Y - origin.Y, w = size.X, h = size.Y }
	end
	return LeftStackRules.chatBox(
		box(window.AbsolutePosition, window.AbsoluteSize),
		box(bar.AbsolutePosition, bar.AbsoluteSize),
		window.Enabled,
		if ok and type(active) == "boolean" then active else nil
	)
end

function HudViewport.snapshot(): Snapshot
	local full = GuiService:GetInsetArea(Enum.ScreenInsets.None)
	local core = GuiService:GetInsetArea(Enum.ScreenInsets.CoreUISafeInsets)
	local studio = override()
	local w, h = full.Width, full.Height
	local D = Kit.Display
	local touch = Input.TouchEnabled
	if studio ~= nil then
		w, h, touch = studio.width, studio.height, studio.touch
	end
	local movement: { [string]: HudRegions.Rect } = {}
	if touch then
		local jump = HudViewport.jumpButton()
		if studio == nil and jump ~= nil and jump.AbsoluteSize.Y > 0 then
			local p = jump.AbsolutePosition - full.Min
			movement.Jump = { x = p.X, y = p.Y, w = jump.AbsoluteSize.X, h = jump.AbsoluteSize.Y }
		else
			local rule = EdgeSlot.jumpRule(w - (full.Max.X - core.Max.X), h - (full.Max.Y - core.Max.Y), Kit.Player)
			movement.Jump = { x = rule.x, y = rule.y, w = rule.size, h = rule.size }
		end
		local stick = h * D.ThumbstickHeightShare
		movement.Stick = { x = 0, y = h - stick, w = w * D.ThumbstickWidthShare, h = stick }
	end
	return {
		w = w,
		h = h,
		origin = full.Min,
		chat = chatBox(full.Min),
		input = if studio ~= nil and studio.touch then Enum.PreferredInput.Touch else Input.PreferredInput,
		movement = movement,
		phone = EdgeSlot.phone(w, h, D.PhoneShortSide),
		touch = touch,
		scale = SharedLayout.scale(h, D),
		safe = {
			left = core.Min.X - full.Min.X,
			top = math.max(core.Min.Y - full.Min.Y, HudViewport.topbar()),
			right = full.Max.X - core.Max.X,
			bottom = full.Max.Y - core.Max.Y,
		},
	}
end

function HudViewport.localPoint(screen: Snapshot, gui: GuiBase2d, box: HudRegions.Rect): Vector2
	local origin, root = screen.origin, gui.AbsolutePosition
	return Vector2.new(HudViewportRules.translate(box.x, box.y, origin.X, origin.Y, root.X, root.Y))
end
return table.freeze(HudViewport)
