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
-- The wordmark (the HUD spec's panel 18). Kit.Loading's Korean line over its Latin line, LineGap apart, both through
-- HudText: in HudText's face (the HUD face; the Hangul falls back to Roblox's built-in Korean face), in capitals, in
-- the Primary role, each line TextScaled into a band its text size tall (KoreanTextSize, LatinTextSize). Behind each
-- line its glow, a faint second layer: the same words in the Disabled role in a band KoreanGlow or LatinGlow taller,
-- centred on it. Sizes are px at Kit.Display.ReferenceHeight in a centred box MarkAspect wide; the box's UIScale is the
-- screen's height over ReferenceHeight, less when the screen is narrow so the box fits MarkWidth of its width, and
-- follows the screen's size. The screen is the viewport (IgnoreGuiInset, no screen insets). Everything in the box is
-- drawn at DrawScale and the UIScale makes up the rest (Roblox caps a text's size at 100 px).
--
-- Ready (LoadingRules.ready). The world has streamed in round the spawn when the game is loaded (game:IsLoaded()) and
-- the local character's Humanoid stands on a floor (its FloorMaterial is not Air) or sits in a seat (its SeatPart is
-- set; a seated Humanoid's FloorMaterial reads Air). Workspace.StreamingEnabled is on (README section 20): a part
-- streams to the client before the character can stand or sit on it, so either means the floor round the spawn is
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
	local LoadingRules = require("./LoadingRules")

	local start = os.clock()
	local player = Players.LocalPlayer
	local DISPLAY, LOADING = "DalbitDisplay", "Loading" -- the Configurations ServerScriptService.DalbitDisplay.Display makes
	local PLAYER, HUD_TEXT = "DalbitPlayer", "HudText" -- the folder holding the screen text helper, and the helper
	-- Roblox's names this script finds by: ReplicatedFirst runs before any names module has replicated
	local PLAYER_GUI, HUMANOID = "PlayerGui", "Humanoid"
	local ABSOLUTE_SIZE = "AbsoluteSize" -- the ScreenGui's property the wordmark's scale follows
	-- Kit.Loading's and Kit.Display's names this script reads (the attributes Display publishes, by Kit's keys)
	local KEY = table.freeze({
		Korean = "Korean",
		Latin = "Latin",
		FadeTime = "FadeTime",
		HoldTime = "HoldTime",
		MaxWait = "MaxWait",
		DisplayOrder = "DisplayOrder",
		KoreanTextSize = "KoreanTextSize",
		LatinTextSize = "LatinTextSize",
		LineGap = "LineGap",
		MarkAspect = "MarkAspect",
		MarkWidth = "MarkWidth",
		KoreanGlow = "KoreanGlow",
		LatinGlow = "LatinGlow",
		DrawScale = "DrawScale",
		Glass = "Glass",
		GlassTransparency = "GlassTransparency",
		ReferenceHeight = "ReferenceHeight",
	})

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
	local fade = TweenInfo.new(kit(KEY.FadeTime), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	gui.DisplayOrder = kit(KEY.DisplayOrder)

	-- The glass and the wordmark.
	local glass = Instance.new("Frame")
	glass.Name = "Glass"
	glass.Size = UDim2.fromScale(1, 1)
	glass.BackgroundColor3 = look(KEY.Glass)
	glass.BackgroundTransparency = look(KEY.GlassTransparency)
	glass.BorderSizePixel = 0
	glass.Parent = black

	local draw: number = kit(KEY.DrawScale)
	local korean: number, latin: number, gap: number = kit(KEY.KoreanTextSize), kit(KEY.LatinTextSize), kit(KEY.LineGap)
	local boxH = korean + gap + latin
	local boxW = boxH * kit(KEY.MarkAspect)
	local mark = Instance.new("Frame")
	mark.Name = "Wordmark"
	mark.AnchorPoint = Vector2.new(0.5, 0.5) -- centred on the screen
	mark.Position = UDim2.fromScale(0.5, 0.5)
	mark.Size = UDim2.fromOffset(boxW * draw, boxH * draw)
	mark.BackgroundTransparency = 1
	local scale = Instance.new("UIScale")
	scale.Parent = mark
	mark.Parent = glass

	-- The box's scale on the screen: its height over ReferenceHeight, shrunk to fit MarkWidth of its width.
	local referenceH: number, widest: number = look(KEY.ReferenceHeight), kit(KEY.MarkWidth)
	local function fit()
		local screen = gui.AbsoluteSize
		if screen.X <= 0 or screen.Y <= 0 then
			return -- not laid out yet; the size signal brings it back
		end
		scale.Scale = math.min(screen.Y / referenceH, widest * screen.X / boxW) / draw
	end
	local resize = gui:GetPropertyChangedSignal(ABSOLUTE_SIZE):Connect(fit)
	fit()

	local lines: { TextLabel } = {}
	-- A text of the wordmark: `name`'s words TextScaled into a band `tall` px high (at ReferenceHeight) centred on
	-- `centre` px down the box, in `role`, above the others by `z`.
	local function band(name: string, centre: number, tall: number, role: string, z: number)
		local l = HudText.new("TextLabel", nil, { text = kit(name), scaled = true, role = role })
		l.Name = name
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.new(0.5, 0, 0, centre * draw)
		l.Size = UDim2.new(1, 0, 0, tall * draw)
		l.ZIndex = z
		HudText.show(l, false) -- faded in below
		l.Parent = mark
		table.insert(lines, l)
	end
	local GLOW_Z, LINE_Z = 1, 2 -- the glow under its line
	local koreanAt, latinAt = korean / 2, korean + gap + latin / 2
	band(KEY.Korean, koreanAt, korean + kit(KEY.KoreanGlow), HudText.Role.Disabled, GLOW_Z)
	band(KEY.Latin, latinAt, latin + kit(KEY.LatinGlow), HudText.Role.Disabled, GLOW_Z)
	band(KEY.Korean, koreanAt, korean, HudText.Role.Primary, LINE_Z)
	band(KEY.Latin, latinAt, latin, HudText.Role.Primary, LINE_Z)
	for _, l in lines do
		HudText.show(l, true, fade)
	end

	-- Ready and held (faded in, then held at full), or MaxWait.
	local held = os.clock() + kit(KEY.FadeTime) + kit(KEY.HoldTime)
	local deadline = start + kit(KEY.MaxWait)
	local function ready(): boolean
		local character = player.Character
		local humanoid = if character ~= nil then character:FindFirstChildOfClass(HUMANOID) :: Humanoid? else nil
		return LoadingRules.ready({
			loaded = game:IsLoaded(),
			hasHumanoid = humanoid ~= nil,
			onFloor = humanoid ~= nil and humanoid.FloorMaterial ~= Enum.Material.Air,
			seated = humanoid ~= nil and humanoid.SeatPart ~= nil,
		})
	end
	while (not ready() or os.clock() < held) and os.clock() < deadline do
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
	resize:Disconnect()
	gui:Destroy()
end
