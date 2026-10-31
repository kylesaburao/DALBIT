-- The staff's announcement banner (phase 5q, brief 18 §1 item 3; README section 15), on every client: when SkySync's
-- BannerAt changes (ServerScriptService.DalbitSky.Sky sets it with BannerText, the staff's message filtered for
-- broadcast), an LED strip at the top centre shows BannerText, fades in over the Banner Configuration's Fade, holds for
-- its Hold and fades out over Fade. A player who joins while one is up sees it for the time it has left; a new message
-- replaces the one shown.
-- Look: the house UI kit's (ReplicatedStorage.DalbitDisplay, Kit.Display): a black-glass pill with a lit LED ring
-- (RingLit, RingWidth: a live message) and its words through HudText (studio/player/client/HudText.luau): in the
-- label font, in the Primary role, in the staff's own case, centred, wrapping onto more lines past MaxWidth of the
-- screen. Its sizes are px at ReferenceHeight under a UIScale by the viewport's height, the panel's,
-- from SkySync's Banner Configuration (Kit.Atmosphere.Banner); Top px under the core UI's top bar. It takes no input.
-- The GUI is built in code (ResetOnSpawn false). Script (RunContext Client) at ReplicatedStorage.DalbitSky.Banner.
-- Mirror of studio/sky/client/Banner.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local sync = ReplicatedStorage:WaitForChild("SkySync")
local values = sync:WaitForChild("Banner")
local look = ReplicatedStorage:WaitForChild("DalbitDisplay")
local HudText = require(ReplicatedStorage:WaitForChild("DalbitPlayer"):WaitForChild("HudText"))
local function cfg(name: string): any
	return values:GetAttribute(name)
end
local function kit(name: string): any
	return look:GetAttribute(name)
end

local hold: number, fadeTime: number = cfg("Hold"), cfg("Fade")
local fade = TweenInfo.new(fadeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local gui = Instance.new("ScreenGui")
gui.Name = "DalbitBanner"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = cfg("DisplayOrder")
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local uiScale = Instance.new("UIScale")
uiScale.Parent = gui

-- the strip: a CanvasGroup (so it fades whole) holding the glass sheet, inset by the ring's thickness (a CanvasGroup
-- clips what it holds, and the ring is drawn outside the sheet); the sheet as wide as its words plus PaddingX each
-- side
local stroke: number = kit("RingWidth")
local strip = Instance.new("CanvasGroup")
strip.AnchorPoint = Vector2.new(0.5, 0)
strip.Position = UDim2.new(0.5, 0, 0, cfg("Top"))
strip.AutomaticSize = Enum.AutomaticSize.XY
strip.Size = UDim2.new()
strip.BackgroundTransparency = 1
strip.GroupTransparency = 1
strip.Visible = false
strip.Parent = gui
local inset = Instance.new("UIPadding")
inset.PaddingLeft, inset.PaddingRight = UDim.new(0, stroke), UDim.new(0, stroke)
inset.PaddingTop, inset.PaddingBottom = UDim.new(0, stroke), UDim.new(0, stroke)
inset.Parent = strip

local sheet = Instance.new("Frame")
sheet.AutomaticSize = Enum.AutomaticSize.XY
sheet.Size = UDim2.new()
sheet.BackgroundColor3 = kit("Glass")
sheet.BackgroundTransparency = kit("GlassTransparency")
sheet.BorderSizePixel = 0
sheet.Parent = strip
local round = Instance.new("UICorner")
round.CornerRadius = UDim.new(0.5, 0) -- a full round: the house's pill
round.Parent = sheet
local ring = Instance.new("UIStroke")
ring.Color = kit("RingLit")
ring.Thickness = stroke
ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
ring.Parent = sheet
local pad = Instance.new("UIPadding")
pad.PaddingLeft, pad.PaddingRight = UDim.new(0, cfg("PaddingX")), UDim.new(0, cfg("PaddingX"))
pad.PaddingTop, pad.PaddingBottom = UDim.new(0, cfg("PaddingY")), UDim.new(0, cfg("PaddingY"))
pad.Parent = sheet

-- its words: what the staff typed, so in their own case (HudText.Keep.Typed), in the Primary role, at MessageTextSize
local text = HudText.new("TextLabel", nil, { keep = HudText.Keep.Typed, size = "Message" })
text.AutomaticSize = Enum.AutomaticSize.XY
text.Size = UDim2.new()
text.TextWrapped = true
text.TextXAlignment = Enum.TextXAlignment.Center
text.Parent = sheet
local widest = Instance.new("UISizeConstraint")
widest.Parent = text

-- the UIScale by the viewport's height, and the words' widest: MaxWidth of the screen less the padding, in the GUI's
-- own units
local function rescale()
	local camera = workspace.CurrentCamera
	local viewH = camera and camera.ViewportSize.Y or cfg("ReferenceHeight")
	uiScale.Scale = math.clamp(viewH / cfg("ReferenceHeight"), cfg("MinScale"), cfg("MaxScale"))
	local screenW = gui.AbsoluteSize.X / uiScale.Scale
	widest.MaxSize = Vector2.new(math.max(0, cfg("MaxWidth") * screenW - 2 * cfg("PaddingX")), math.huge)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end
rescale()

local shown = 0 -- counts the messages shown, so an older one's fade-out leaves a newer one up
local function show()
	local at, words = sync:GetAttribute("BannerAt"), sync:GetAttribute("BannerText")
	if type(at) ~= "number" or type(words) ~= "string" then
		return
	end
	local left = at + hold - workspace:GetServerTimeNow()
	if left <= 0 then
		return
	end
	shown += 1
	local my = shown
	HudText.text(text, words)
	strip.Visible = true
	TweenService:Create(strip, fade, { GroupTransparency = 0 }):Play()
	task.delay(left, function()
		if shown ~= my then
			return
		end
		local out = TweenService:Create(strip, fade, { GroupTransparency = 1 })
		out.Completed:Connect(function()
			if shown == my then
				strip.Visible = false
			end
		end)
		out:Play()
	end)
end
sync:GetAttributeChangedSignal("BannerAt"):Connect(show)
show()
