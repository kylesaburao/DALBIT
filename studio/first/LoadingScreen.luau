--!strict
-- The loading screen (phase 5q; Kit.Loading): the 달빛 MOONLIGHT wordmark in LED on a full-screen sheet of black glass,
-- over the whole screen and above every house GUI, from the client's first frame until the world has streamed in round
-- the spawn and the wordmark has held at full for Kit.Loading.HoldTime; then it fades out over Kit.Loading.FadeTime and
-- is gone.
--
-- ReplicatedFirst maps the same KitLoading source as DalbitShared. LoadingRules starts the deadline before
-- waiting for PlayerGui. Only a mounted sheet replaces Roblox's loader. After game load the isolated
-- worker checks HudText's sibling modules before requiring it. A failed require would also affect later
-- HUDs. Timeout removes this run's sheet even if replication, require or a tween never completes.
--
-- The wordmark (the HUD spec's panel 18; its geometry and glow in LoadingRules). Kit.Loading's Korean line over its
-- Latin line, LineGap apart, both through HudText: in HudText's face (the HUD face; the Hangul falls back to Roblox's
-- built-in Korean face), in capitals, in the Primary role, each line TextScaled into a band its text size tall
-- (KoreanTextSize, LatinTextSize). Sizes are px at Kit.Loading.ReferenceHeight, the height the spec draws the whole
-- screen at, so the wordmark takes the spec's share of the screen. Its box is MarkAspect wide, its middle on the
-- screen's middle (AnchorPoint and Position), and its UIScale (about that middle) is the screen's height over
-- ReferenceHeight, less when the screen is narrow so the box fits MarkWidth of its width, following the screen's size.
-- The screen is the viewport (IgnoreGuiInset, no screen insets). Everything in the box is drawn at DrawScale and the
-- UIScale makes up the rest (Roblox caps a text's size at 100 px). A GuiObject's AbsolutePosition in this ScreenGui
-- reads the topbar's inset less than where it is drawn, so a measured box middle sits that inset above the screen's.
-- The glow (brief 36 answer 14: a faint second ring, no blur): behind each line GlowLayers round plates in Kit.Display's
-- TextPrimary colour, each a step wider, out to KoreanGlow or LatinGlow past the line's ink (its width read from the
-- label's TextBounds), together KoreanGlowPeak or LatinGlowPeak opaque where they all overlap: a soft haze round the
-- words at their own place, never a second copy of them.
--
-- Ready (LoadingRules.ready). The world has streamed in round the spawn when the game is loaded (game:IsLoaded()) and
-- the local character's Humanoid stands on a floor (its FloorMaterial is not Air) or sits in a seat (its SeatPart is
-- set; a seated Humanoid's FloorMaterial reads Air). Workspace.StreamingEnabled is on (README section 20): a part
-- streams to the client before the character can stand or sit on it, so either means the floor round the spawn is
-- in. At most Kit.Loading.MaxWait seconds from this script's start: past it the screen is gone whatever has streamed.
-- However soon it is ready, the wordmark first fades in and holds at full for Kit.Loading.HoldTime.
-- ModuleScript at ReplicatedFirst.LoadingScreen, returning the screen's run function; the LocalScript
-- ReplicatedFirst.Loading (studio/first/Loading.model.json) calls it at once. A LocalScript, so it runs from the
-- client's first frame and may remove the default loading screen: the project emits a .client.luau file as a Script
-- with RunContext Client, so the LocalScript is a model file. Mirror of studio/first/LoadingScreen.luau in the project
-- folder.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
type HudTextT = typeof(require(ReplicatedStorage.DalbitPlayer.HudText)) -- a type only, never run
local Bootstrap = require("./KitLoading")()
local LoadingRules = require("./LoadingRules")

local MODULE = "LoadingScreen"
local DISPLAY, LOADING = "DalbitDisplay", "Loading" -- the Configurations ServerScriptService.DalbitDisplay.Display makes
local PLAYER, HUD_TEXT = "DalbitPlayer", "HudText" -- the folder holding the screen text helper, and the helper
-- Roblox's names this script finds by and follows: ReplicatedFirst runs before any names module has replicated
local PLAYER_GUI, HUMANOID = "PlayerGui", "Humanoid"
local ABSOLUTE_SIZE, TEXT_BOUNDS = "AbsoluteSize", "TextBounds"
-- the names of what this script makes
local NAME = table.freeze({ Gui = "Loading", Black = "Black", Glass = "Glass", Wordmark = "Wordmark", Glow = "Glow" })
-- Kit.Loading's and Kit.Display's names this script reads (the attributes Display publishes, by Kit's keys)
local KEY = table.freeze({
	Korean = "Korean",
	Latin = "Latin",
	FadeTime = "FadeTime",
	HoldTime = "HoldTime",
	DisplayOrder = "DisplayOrder",
	ReferenceHeight = "ReferenceHeight",
	KoreanTextSize = "KoreanTextSize",
	LatinTextSize = "LatinTextSize",
	LineGap = "LineGap",
	MarkAspect = "MarkAspect",
	MarkWidth = "MarkWidth",
	KoreanGlow = "KoreanGlow",
	LatinGlow = "LatinGlow",
	KoreanGlowPeak = "KoreanGlowPeak",
	LatinGlowPeak = "LatinGlowPeak",
	GlowLayers = "GlowLayers",
	DrawScale = "DrawScale",
	Glass = "ScreenGlass",
	GlassTransparency = "ScreenGlassTransparency",
	ReduceMotion = "ScreenReduceMotion",
	TextPrimary = "TextPrimary",
})
local GLOW_Z, LINE_Z = 1, 2 -- the glow under its line
local CENTRE = Vector2.new(0.5, 0.5) -- an AnchorPoint at a box's middle
local ROUND = UDim.new(0.5, 0) -- a plate's corners: fully round on its shorter side

-- One line of the wordmark and its glow's plates.
type Line = {
	label: TextLabel,
	plates: { Frame },
	band: number, -- its band's height, px at ReferenceHeight
	reach: number, -- its glow's reach past its ink, px at ReferenceHeight
	transparency: number, -- each plate's
}

-- What the wordmark reads: Kit.Loading's attributes (kit), Kit.Display's (look), and HudText.
type Source = {
	kit: (name: string) -> any,
	look: (name: string) -> any,
	HudText: HudTextT,
}

-- The first frame: a black sheet over the whole screen, in place of Roblox's default loading screen.
local function firstFrame(gui: ScreenGui, parent: Instance): Frame
	gui.Name = NAME.Gui
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	local black = Instance.new("Frame")
	black.Name = NAME.Black
	black.Size = UDim2.fromScale(1, 1)
	black.BackgroundColor3 = Color3.new()
	black.BorderSizePixel = 0
	black.Parent = gui
	gui.Parent = parent
	ReplicatedFirst:RemoveDefaultLoadingScreen()
	return black
end

-- HudText and HudLook use relative requires. Do not start either against an incomplete sibling tree.
local SIBLINGS =
	table.freeze({ "HudFontMetrics", "HudLayout", "HudLook", "PlayerNames", "ButtonRoles", "HudNames", "HudTypes" })
local function source(): Source?
	local ui = ReplicatedStorage:FindFirstChild(DISPLAY)
	local loading = if ui ~= nil then ui:FindFirstChild(LOADING) else nil
	local folder = ReplicatedStorage:FindFirstChild(PLAYER)
	local hudText = if folder ~= nil then folder:FindFirstChild(HUD_TEXT) else nil
	if ui == nil or loading == nil or folder == nil or hudText == nil or not hudText:IsA("ModuleScript") then
		return nil
	end
	for _, name in SIBLINGS do
		local sibling = folder:FindFirstChild(name)
		if sibling == nil or not sibling:IsA("ModuleScript") then
			return nil
		end
	end
	local helper = require(hudText :: ModuleScript) :: HudTextT
	return {
		kit = function(name: string): any
			return loading:GetAttribute(name)
		end,
		look = function(name: string): any
			return ui:GetAttribute(name)
		end,
		HudText = helper,
	}
end

-- A line of the wordmark: `name`'s words TextScaled into a band `band` px high (at ReferenceHeight) centred on
-- `centre` px down the box, and its glow's plates, all clear (faded in by the caller).
local function line(
	src: Source,
	box: Frame,
	name: string,
	centre: number,
	band: number,
	glow: string,
	peak: string
): Line
	local draw: number, layers: number = src.kit(KEY.DrawScale), src.kit(KEY.GlowLayers)
	local at = UDim2.new(0.5, 0, 0, centre * draw)
	local label =
		src.HudText.new("TextLabel", nil, { text = src.kit(name), scaled = true, role = src.HudText.Role.Primary })
	label.Name = name
	label.AnchorPoint = CENTRE
	label.Position = at
	label.Size = UDim2.new(1, 0, 0, band * draw)
	label.ZIndex = LINE_Z
	src.HudText.show(label, false)
	label.Parent = box
	local plates: { Frame } = {}
	for _ = 1, layers do
		local plate = Instance.new("Frame")
		plate.Name = NAME.Glow
		plate.AnchorPoint = CENTRE
		plate.Position = at
		plate.BackgroundColor3 = src.look(KEY.TextPrimary)
		plate.BackgroundTransparency = 1
		plate.BorderSizePixel = 0
		plate.ZIndex = GLOW_Z
		local corner = Instance.new("UICorner")
		corner.CornerRadius = ROUND
		corner.Parent = plate
		plate.Parent = box
		table.insert(plates, plate)
	end
	local transparency = LoadingRules.glowTransparency(src.kit(peak), layers)
	return { label = label, plates = plates, band = band, reach = src.kit(glow), transparency = transparency }
end

-- Sizes a line's plates round its ink, from its label's TextBounds.
local function sizePlates(l: Line, draw: number)
	local bounds = l.label.TextBounds
	local ink = LoadingRules.inkWidth(bounds.X, bounds.Y, l.band)
	for layer, plate in l.plates do
		local w, h = LoadingRules.glowPlate(ink, l.band, l.reach, layer, #l.plates)
		plate.Size = UDim2.fromOffset(w * draw, h * draw)
	end
end

-- Fades a line and its glow in or out over `fade`.
local function play(tweens: { Tween }, frame: Frame, fade: TweenInfo, goal: { [string]: number })
	local tween = TweenService:Create(frame, fade, goal)
	table.insert(tweens, tween)
	tween:Play()
end

local function showLine(src: Source, l: Line, shown: boolean, fade: TweenInfo, tweens: { Tween })
	src.HudText.show(l.label, shown, fade)
	local goal = { BackgroundTransparency = if shown then l.transparency else 1 }
	for _, plate in l.plates do
		play(tweens, plate, fade, goal)
	end
end

-- The wordmark on the glass: its box, centred and scaled to the screen, and its two lines with their glows. Registers
-- each connection immediately so partial construction is safe to tear down.
local function wordmark(src: Source, gui: ScreenGui, glass: Frame, connections: { RBXScriptConnection }): { Line }
	local marks: LoadingRules.Marks = {
		korean = src.kit(KEY.KoreanTextSize),
		latin = src.kit(KEY.LatinTextSize),
		gap = src.kit(KEY.LineGap),
		aspect = src.kit(KEY.MarkAspect),
		markWidth = src.kit(KEY.MarkWidth),
		referenceHeight = src.kit(KEY.ReferenceHeight),
		drawScale = src.kit(KEY.DrawScale),
	}
	local boxW, boxH = LoadingRules.box(marks)
	local box = Instance.new("Frame")
	box.Name = NAME.Wordmark
	box.AnchorPoint = CENTRE -- its middle on the screen's middle
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromOffset(boxW * marks.drawScale, boxH * marks.drawScale)
	box.BackgroundTransparency = 1
	local scale = Instance.new("UIScale")
	scale.Parent = box
	box.Parent = glass

	local function fit()
		local s = LoadingRules.fit(marks, gui.AbsoluteSize.X, gui.AbsoluteSize.Y)
		if s ~= nil then -- nil: not laid out yet; the size signal brings it back
			scale.Scale = s
		end
	end
	table.insert(connections, gui:GetPropertyChangedSignal(ABSOLUTE_SIZE):Connect(fit))
	fit()

	local koreanAt, latinAt = LoadingRules.lineCentres(marks)
	local lines = {
		line(src, box, KEY.Korean, koreanAt, marks.korean, KEY.KoreanGlow, KEY.KoreanGlowPeak),
		line(src, box, KEY.Latin, latinAt, marks.latin, KEY.LatinGlow, KEY.LatinGlowPeak),
	}
	for _, l in lines do
		table.insert(
			connections,
			l.label:GetPropertyChangedSignal(TEXT_BOUNDS):Connect(function()
				sizePlates(l, marks.drawScale)
			end)
		)
		sizePlates(l, marks.drawScale)
	end
	return lines
end

-- Whether the world is in round the spawn (LoadingRules.ready on the local character).
local function ready(player: Player): boolean
	local character = player.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass(HUMANOID) :: Humanoid? else nil
	return LoadingRules.ready({
		loaded = game:IsLoaded(),
		hasHumanoid = humanoid ~= nil,
		onFloor = humanoid ~= nil and humanoid.FloorMaterial ~= Enum.Material.Air,
		seated = humanoid ~= nil and humanoid.SeatPart ~= nil,
	})
end

return function()
	local player = Players.LocalPlayer
	local parent: Instance? = nil
	local mounted: ScreenGui? = nil
	local black: Frame
	local glass: Frame
	local src: Source
	local lines: { Line }
	local connections: { RBXScriptConnection } = {}
	local tweens: { Tween } = {}
	-- ReplicatedFirst cannot depend on the settings client. Respect the platform preference
	-- and any house preference that has arrived by each transition.
	local function transition(): TweenInfo
		local reduced = GuiService.ReducedMotionEnabled or player:GetAttribute(src.look(KEY.ReduceMotion)) == true
		return TweenInfo.new(
			LoadingRules.fadeTime(src.kit(KEY.FadeTime), reduced),
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.Out
		)
	end
	LoadingRules.run({
		now = os.clock,
		after = function(seconds, fn)
			task.delay(seconds, fn)
		end,
		spawn = function(fn)
			task.spawn(fn)
		end,
		step = function()
			task.wait()
		end,
		playerGui = function()
			parent = player:FindFirstChild(PLAYER_GUI)
			return parent ~= nil
		end,
		mount = function()
			local gui = Instance.new("ScreenGui")
			mounted = gui
			assert(parent, "missing PlayerGui")
			black = firstFrame(gui, parent)
		end,
		loaded = function()
			return game:IsLoaded()
		end,
		load = function()
			local loaded = source()
			if loaded == nil then
				return false
			end
			src = loaded
			return true
		end,
		show = function()
			local gui = assert(mounted, "missing sheet")
			local fade = transition()
			gui.DisplayOrder = src.kit(KEY.DisplayOrder)

			glass = Instance.new("Frame")
			glass.Name = NAME.Glass
			glass.Size = UDim2.fromScale(1, 1)
			glass.BackgroundColor3 = src.look(KEY.Glass)
			glass.BackgroundTransparency = src.look(KEY.GlassTransparency)
			glass.BorderSizePixel = 0
			glass.Parent = black
			lines = wordmark(src, gui, glass, connections)
			for _, l in lines do
				showLine(src, l, true, fade, tweens)
			end

			return fade.Time + src.kit(KEY.HoldTime)
		end,
		ready = function()
			return ready(player)
		end,
		fade = function()
			local fade = transition()
			if fade.Time > 0 then
				for _, l in lines do
					showLine(src, l, false, fade, tweens)
				end
				play(tweens, glass, fade, { BackgroundTransparency = 1 })
				play(tweens, black, fade, { BackgroundTransparency = 1 })
			end
			return fade.Time
		end,
		destroy = function()
			for _, connection in connections do
				connection:Disconnect()
			end
			for _, tween in tweens do
				tween:Cancel()
			end
			if mounted ~= nil then
				mounted:Destroy()
			end
		end,
		report = function(reason)
			warn(MODULE .. ": " .. reason)
		end,
	}, Bootstrap.MaxWait)
end
