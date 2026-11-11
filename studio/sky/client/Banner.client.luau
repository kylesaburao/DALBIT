--!strict
-- The staff's announcement banner (phase 5q, brief 18 §1 item 3; README section 15), on every client: when SkySync's
-- BannerAt changes (ServerScriptService.DalbitSky.Sky sets it with BannerText, the staff's message filtered for
-- broadcast), an LED strip at the top centre shows BannerText, fades in over the Banner Configuration's Fade, holds for
-- its Hold and fades out over Fade. A player who joins while one is up sees it for the time it has left; a new message
-- replaces the one shown.
-- Look: the HUD spec's LED announcement strip (design-system 5.16, panel 16), drawn by the shared
-- ReplicatedStorage.DalbitPlayer.HudLines (studio/player/client/HudLines.luau) and never here: its words in the staff's
-- own case (HudText.Keep.Typed) on one line, never wrapped, the strip at most MaxWidth of the screen wide (a
-- UISizeConstraint on its root). Its sizes are px at ReferenceHeight under a UIScale by the viewport's height, the
-- panel's, from SkySync's Banner Configuration (Kit.Atmosphere.Banner); Top px under the core UI's top bar. It takes
-- no input. While the MOON panel is open over the top of the screen the banner's GUI is off (brief 61 item 135): the
-- LocalPlayer's open edge panel (the Configuration's CoverAttribute, EdgeSlot's) naming CoveredBy (the MOON disc); its
-- timing runs on, so a banner with time left shows again when the panel closes.
-- The GUI is built in code (ResetOnSpawn false). Script (RunContext Client) at ReplicatedStorage.DalbitSky.Banner.
-- Mirror of studio/sky/client/Banner.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local N = require("./SkyNames")
local O = N.Other

local sync = ReplicatedStorage:WaitForChild(N.Inst.SkySync)
local player = ReplicatedStorage:WaitForChild(O.DalbitPlayer)
type HudTextApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudText))
local HudText = require(player:WaitForChild(O.HudText)) :: HudTextApi
type HudLinesApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudLines))
local HudLines = require(player:WaitForChild(O.HudLines)) :: HudLinesApi

-- the Banner Configuration's values (Kit.Atmosphere.Banner), published once
type BannerValues = {
	Hold: number,
	Fade: number,
	DisplayOrder: number,
	Top: number,
	ReferenceHeight: number,
	MinScale: number,
	MaxScale: number,
	MaxWidth: number,
	CoverAttribute: string,
	CoveredBy: string,
}
local B = sync:WaitForChild(N.Inst.Banner):GetAttributes() :: BannerValues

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

-- a CanvasGroup round the strip, so it fades whole, as large as the strip it holds
local group = Instance.new("CanvasGroup")
group.AnchorPoint = Vector2.new(0.5, 0)
group.Position = UDim2.new(0.5, 0, 0, B.Top)
group.AutomaticSize = Enum.AutomaticSize.XY
group.Size = UDim2.new()
group.BackgroundTransparency = 1
group.GroupTransparency = 1
group.Visible = false
group.Parent = gui

-- the strip itself: HudLines' LED strip, its words what the staff typed, kept in their case
local strip = HudLines.strip(group, { keep = HudText.Keep.Typed })
local widest = Instance.new("UISizeConstraint")
widest.Parent = strip.root

-- the UIScale by the viewport's height, and the strip's widest: MaxWidth of the screen, in the GUI's own units
local function rescale()
	local camera = workspace.CurrentCamera
	local viewH = if camera ~= nil then camera.ViewportSize.Y else B.ReferenceHeight
	uiScale.Scale = math.clamp(viewH / B.ReferenceHeight, B.MinScale, B.MaxScale)
	local screenW = gui.AbsoluteSize.X / uiScale.Scale
	widest.MaxSize = Vector2.new(math.max(0, B.MaxWidth * screenW), math.huge)
end
table.insert(connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale))
if workspace.CurrentCamera ~= nil then
	table.insert(connections, workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale))
end
rescale()

-- off while the panel named CoveredBy is open over the top of the screen
local localPlayer = Players.LocalPlayer :: Player
local function cover()
	gui.Enabled = localPlayer:GetAttribute(B.CoverAttribute) ~= B.CoveredBy
end
table.insert(connections, localPlayer:GetAttributeChangedSignal(B.CoverAttribute):Connect(cover))
cover()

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
	HudLines.text(strip, words)
	group.Visible = true
	TweenService:Create(group, fade, { GroupTransparency = 0 }):Play()
	task.delay(left, function()
		if shown ~= my then
			return -- a newer banner is up and keeps the strip shown
		end
		local out = TweenService:Create(group, fade, { GroupTransparency = 1 })
		local done: RBXScriptConnection? = nil
		done = out.Completed:Connect(function()
			if done ~= nil then
				done:Disconnect()
			end
			if shown == my then
				group.Visible = false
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
