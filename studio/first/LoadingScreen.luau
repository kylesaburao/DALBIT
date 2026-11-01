--!strict
-- The loading screen (phase 5q; Kit.Loading): the 달빛 MOONLIGHT wordmark in LED on a full-screen sheet of black glass,
-- over the whole screen and above every house GUI, from the client's first frame until the world has streamed in round
-- the spawn and the wordmark has held at full for Kit.Loading.HoldTime; then it fades out over Kit.Loading.FadeTime and
-- is gone.
--
-- The first frame. ReplicatedFirst runs before the rest of the game has replicated, so no Kit value can be on the
-- client yet. The script draws a plain black sheet at once (black is no look at all: the absence of the world),
-- removes Roblox's default loading screen under it, and only then waits for ReplicatedStorage.DalbitDisplay (Kit.Display)
-- and its child Loading (Kit.Loading), which ServerScriptService.DalbitDisplay.Display publishes, and for the screen
-- text helper ReplicatedStorage.DalbitPlayer.HudText. When they arrive it
-- lays the glass over the black (Kit.Display's Glass at GlassTransparency) and fades the wordmark in. Kit stays the one
-- source of every value: nothing is copied into ReplicatedFirst, so there is no generated copy to drift.
-- The wait for them is bounded by game:IsLoaded(), not a time: once the first replication is done they are there or the
-- server never published them, and without them the screen has nothing to show or hold for, so it goes at once, with a
-- warning naming which is missing.
-- Both waits poll each frame (task.wait()): this script runs before anything it could follow has replicated, and each
-- wait is bounded (IsLoaded, MaxWait).
--
-- The wordmark. Kit.Loading's Korean line over its Latin line, both through HudText: in Kit.Display's LabelFont (the
-- house's one UI typeface; the Hangul falls back to Roblox's Korean face), in capitals, in the Primary role, each
-- line TextScaled to its share of
-- a centred box. The box is MarkHeight of the screen's height and MarkAspect wide, shrunk to fit MarkWidth of the
-- screen's width when the screen is narrow (FitWithinMaxSize). The screen is the viewport (IgnoreGuiInset, no screen
-- insets), so the wordmark scales with the viewport on every device as the house HUDs' UIScale by height does.
--
-- Ready. The world has streamed in round the spawn when the game is loaded (game:IsLoaded()) and the local character
-- stands on a floor (its Humanoid's FloorMaterial is not Air). Workspace.StreamingEnabled is on (README section 20):
-- a part streams to the client before the character can stand on it, so standing means the floor round the spawn is
-- in. At most Kit.Loading.MaxWait seconds from this script's start: past it the screen fades whatever has streamed.
-- However soon it is ready, the wordmark first fades in and holds at full for Kit.Loading.HoldTime.
-- ModuleScript at ReplicatedFirst.LoadingScreen, returning the screen's run function; the LocalScript
-- ReplicatedFirst.Loading (studio/first/Loading.model.json) calls it at once. A LocalScript, so it runs from the
-- client's first frame and may remove the default loading screen: the project emits a .client.luau file as a Script
-- with RunContext Client, so the LocalScript is a model file. Mirror of studio/first/LoadingScreen.luau in the project
-- folder.
return function()
	local Players = game:GetService("Players")
	local ReplicatedFirst = game:GetService("ReplicatedFirst")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local TweenService = game:GetService("TweenService")
	type HudTextT = typeof(require(ReplicatedStorage.DalbitPlayer.HudText)) -- a type only, never run

	local start = os.clock()
	local player = Players.LocalPlayer
	local DISPLAY, LOADING = "DalbitDisplay", "Loading" -- the Configurations ServerScriptService.DalbitDisplay.Display makes
	local PLAYER, HUD_TEXT = "DalbitPlayer", "HudText" -- the folder holding the screen text helper, and the helper
	-- Roblox's names this script finds by: ReplicatedFirst runs before any names module has replicated
	local PLAYER_GUI, HUMANOID = "PlayerGui", "Humanoid"

	-- The first frame: a black sheet over the whole screen.
	local gui = Instance.new("ScreenGui")
	gui.Name = "Loading"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	local black = Instance.new("Frame")
	black.Name = "Black"
	black.Size = UDim2.fromScale(1, 1)
	black.BackgroundColor3 = Color3.new() -- black: the first frame's, before any Kit value is on the client
	black.BorderSizePixel = 0
	black.Parent = gui
	gui.Parent = player:WaitForChild(PLAYER_GUI)
	ReplicatedFirst:RemoveDefaultLoadingScreen()

	local function published(): Instance?
		local ui = ReplicatedStorage:FindFirstChild(DISPLAY)
		return if ui ~= nil then ui:FindFirstChild(LOADING) else nil
	end
	local function helper(): Instance?
		local folder = ReplicatedStorage:FindFirstChild(PLAYER)
		return if folder ~= nil then folder:FindFirstChild(HUD_TEXT) else nil
	end
	local loading, hudText = published(), helper()
	while (loading == nil or hudText == nil) and not game:IsLoaded() do
		task.wait()
		loading, hudText = published(), helper()
	end
	if loading == nil then
		loading = published()
	end
	if hudText == nil then
		hudText = helper()
	end
	if loading == nil or hudText == nil then
		warn(
			"LoadingScreen: the game loaded without ReplicatedStorage."
				.. (if loading == nil then DISPLAY .. "." .. LOADING else PLAYER .. "." .. HUD_TEXT)
				.. "; no wordmark, the screen goes at once"
		)
		gui:Destroy()
		return
	end
	local HudText = require(hudText :: ModuleScript) :: HudTextT
	local ui = (loading :: Instance).Parent :: Instance
	local kitLoading = loading :: Instance
	local function look(name: string): any
		return ui:GetAttribute(name)
	end
	local function kit(name: string): any
		return kitLoading:GetAttribute(name)
	end
	local fade = TweenInfo.new(kit("FadeTime"), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	gui.DisplayOrder = kit("DisplayOrder")

	-- The glass and the wordmark.
	local glass = Instance.new("Frame")
	glass.Name = "Glass"
	glass.Size = UDim2.fromScale(1, 1)
	glass.BackgroundColor3 = look("Glass")
	glass.BackgroundTransparency = look("GlassTransparency")
	glass.BorderSizePixel = 0
	glass.Parent = black

	local mark = Instance.new("Frame")
	mark.Name = "Wordmark"
	mark.AnchorPoint = Vector2.new(0.5, 0.5) -- centred on the screen
	mark.Position = UDim2.fromScale(0.5, 0.5)
	mark.Size = UDim2.fromScale(kit("MarkWidth"), kit("MarkHeight"))
	mark.BackgroundTransparency = 1
	mark.Parent = glass
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = kit("MarkAspect")
	aspect.AspectType = Enum.AspectType.FitWithinMaxSize
	aspect.Parent = mark

	local lines: { TextLabel } = {}
	-- A line of the wordmark: text TextScaled into a band of the box, share tall, top down from the box's top (shares).
	local function line(name: string, top: number, share: number)
		local l = HudText.new("TextLabel", nil, { text = kit(name), scaled = true })
		l.Name = name
		l.Position = UDim2.fromScale(0, top)
		l.Size = UDim2.fromScale(1, share)
		HudText.show(l, false) -- faded in below
		l.Parent = mark
		table.insert(lines, l)
	end
	line("Korean", 0, kit("KoreanShare"))
	line("Latin", 1 - kit("LatinShare"), kit("LatinShare"))
	for _, l in lines do
		HudText.show(l, true, fade)
	end

	-- Ready and held (faded in, then held at full), or MaxWait.
	local held = os.clock() + kit("FadeTime") + kit("HoldTime")
	local deadline = start + kit("MaxWait")
	local function standing(): boolean
		if not game:IsLoaded() then
			return false
		end
		local character = player.Character
		local humanoid = if character ~= nil then character:FindFirstChildOfClass(HUMANOID) :: Humanoid? else nil
		return humanoid ~= nil and humanoid.FloorMaterial ~= Enum.Material.Air
	end
	while (not standing() or os.clock() < held) and os.clock() < deadline do
		task.wait()
	end

	-- Fade out, then go.
	for _, l in lines do
		HudText.show(l, false, fade)
	end
	TweenService:Create(glass, fade, { BackgroundTransparency = 1 }):Play()
	local last = TweenService:Create(black, fade, { BackgroundTransparency = 1 })
	last:Play()
	last.Completed:Wait()
	gui:Destroy()
end
