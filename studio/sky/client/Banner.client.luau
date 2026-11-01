--!strict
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

local N = require("./SkyNames")
local O = N.Other

local sync = ReplicatedStorage:WaitForChild(N.Inst.SkySync)
type HudTextApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudText))
local HudText = require(ReplicatedStorage:WaitForChild(O.DalbitPlayer):WaitForChild(O.HudText)) :: HudTextApi

-- the Banner Configuration's values (Kit.Atmosphere.Banner) and the house UI kit's (Kit.Display), published once
type BannerValues = {
	Hold: number,
	Fade: number,
	DisplayOrder: number,
	Top: number,
	PaddingX: number,
	PaddingY: number,
	ReferenceHeight: number,
	MinScale: number,
	MaxScale: number,
	MaxWidth: number,
}
type Look = { RingWidth: number, Glass: Color3, GlassTransparency: number, RingLit: Color3 }
local B = sync:WaitForChild(N.Inst.Banner):GetAttributes() :: BannerValues
local K = ReplicatedStorage:WaitForChild(O.DalbitDisplay):GetAttributes() :: Look

local fade = TweenInfo.new(B.Fade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local connections: { RBXScriptConnection } = {}

local gui = Instance.new("ScreenGui")
gui.Name = N.Inst.DalbitBanner
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = B.DisplayOrder
gui.Parent = (Players.LocalPlayer :: Player):WaitForChild(O.PlayerGui)
local uiScale = Instance.new("UIScale")
uiScale.Parent = gui

-- the strip: a CanvasGroup (so it fades whole) holding the glass sheet, inset by the ring's thickness (a CanvasGroup
-- clips what it holds, and the ring is drawn outside the sheet); the sheet as wide as its words plus PaddingX each
-- side
local stroke = K.RingWidth
local strip = Instance.new("CanvasGroup")
strip.AnchorPoint = Vector2.new(0.5, 0)
strip.Position = UDim2.new(0.5, 0, 0, B.Top)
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
sheet.BackgroundColor3 = K.Glass
sheet.BackgroundTransparency = K.GlassTransparency
sheet.BorderSizePixel = 0
sheet.Parent = strip
local round = Instance.new("UICorner")
round.CornerRadius = UDim.new(0.5, 0) -- a full round: the house's pill
round.Parent = sheet
local ring = Instance.new("UIStroke")
ring.Color = K.RingLit
ring.Thickness = stroke
ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
ring.Parent = sheet
local pad = Instance.new("UIPadding")
pad.PaddingLeft, pad.PaddingRight = UDim.new(0, B.PaddingX), UDim.new(0, B.PaddingX)
pad.PaddingTop, pad.PaddingBottom = UDim.new(0, B.PaddingY), UDim.new(0, B.PaddingY)
pad.Parent = sheet

-- its words: what the staff typed, so in their own case (HudText.Keep.Typed), in the Primary role, at MessageTextSize
local text = HudText.new(N.Class.TextLabel, nil, { keep = HudText.Keep.Typed, size = N.Size.Message })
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
	local viewH = if camera ~= nil then camera.ViewportSize.Y else B.ReferenceHeight
	uiScale.Scale = math.clamp(viewH / B.ReferenceHeight, B.MinScale, B.MaxScale)
	local screenW = gui.AbsoluteSize.X / uiScale.Scale
	widest.MaxSize = Vector2.new(math.max(0, B.MaxWidth * screenW - 2 * B.PaddingX), math.huge)
end
table.insert(connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale))
if workspace.CurrentCamera ~= nil then
	table.insert(connections, workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale))
end
rescale()

local shown = 0 -- counts the messages shown, so an older one's fade-out leaves a newer one up
local function show()
	local at, words = sync:GetAttribute(N.Attr.BannerAt), sync:GetAttribute(N.Attr.BannerText)
	if type(at) ~= "number" or type(words) ~= "string" then
		return -- no banner sent yet: nothing to show
	end
	local left = at + B.Hold - workspace:GetServerTimeNow()
	if left <= 0 then
		return -- this banner's time is over: it was shown before this client joined
	end
	shown += 1
	local my = shown
	HudText.text(text, words)
	strip.Visible = true
	TweenService:Create(strip, fade, { GroupTransparency = 0 }):Play()
	task.delay(left, function()
		if shown ~= my then
			return -- a newer banner is up and keeps the strip
		end
		local out = TweenService:Create(strip, fade, { GroupTransparency = 1 })
		local done: RBXScriptConnection? = nil
		done = out.Completed:Connect(function()
			if done ~= nil then
				done:Disconnect()
			end
			if shown == my then
				strip.Visible = false
			end
		end)
		out:Play()
	end)
end
table.insert(connections, sync:GetAttributeChangedSignal(N.Attr.BannerAt):Connect(show))
show()

-- this script's connections end with it
table.insert(
	connections,
	script.Destroying:Connect(function()
		for _, c in connections do
			c:Disconnect()
		end
		gui:Destroy()
	end)
)
