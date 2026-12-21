--!strict
-- The latest server-filtered announcement owns the top band until its original
-- deadline. Cover and photo mode hide it without restarting that clock.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Fusion = require("../Packages/Fusion")
local Kit = require("../DalbitShared/Kit")
local Surface = require("../DalbitPlayer/WorkSurface")
local Host = require("../DalbitPlayer/HudHost")
local Regions = require("../DalbitPlayer/HudRegions")
local HudLook = require("../DalbitPlayer/HudLook")
local HudNames = require("../DalbitPlayer/HudNames")
local HudText = require("../DalbitPlayer/HudText")
local HudType = require("../DalbitPlayer/HudType")
local HudTypes = require("../DalbitPlayer/HudTypes")
local Metrics = require("../DalbitPlayer/HudFontMetrics")
local N = require("./SkyNames")
local sync = ReplicatedStorage:WaitForChild(N.Inst.SkySync)
local player = Players.LocalPlayer
type Values = {
	Hold: number,
	Fade: number,
	DisplayOrder: number,
	MaxWidth: number,
	CoverAttribute: string,
	CoveredBy: string,
}
local B = sync:WaitForChild(N.Inst.Banner):GetAttributes() :: Values
local life = Fusion.scoped(Fusion)
local gui = Surface.gui(life, N.Inst.DalbitBanner, B.DisplayOrder)
local group = life:New("CanvasGroup")({
	Visible = false,
	BackgroundTransparency = 1,
	GroupTransparency = 1,
	Parent = gui,
}) :: CanvasGroup
local frame = life:New("Frame")({ Size = UDim2.fromScale(1, 1), Parent = group }) :: Frame
local edge = HudText.plate(frame, HudText.PlateRole.Panel)
local corner = HudLook.corner(frame)
local compact = life:Value(false)
local function message(words: string): HudTypes.TextSpec
	return { text = words, tier = HudNames.Tier.Action, keep = HudText.Keep.Typed }
end
local spec = life:Value(message(""))
local label = HudType.Label(life, { spec = spec, compact = compact, fit = {} })
label.Parent = frame
local active = false
table.insert(
	life,
	Host.claim(N.Inst.DalbitBanner, function(screen)
		if not active or not gui.Enabled then
			return nil
		end
		compact:set(screen.phone == true)
		local s = HudLook.screen(Fusion.peek(compact))
		local width = math.ceil(Metrics.width(Fusion.peek(spec).text, s.Action)) + 2 * s.Pad
		return {
			region = Regions.Region.Band,
			priority = Host.Priority.Banner,
			visible = true,
			size = {
				w = math.min(width, math.floor(B.MaxWidth * (screen.w - screen.safe.left - screen.safe.right))),
				h = s.Target,
			},
		}
	end, function(box)
		group.Visible = box ~= nil
		if not box then
			return
		end
		local s = HudLook.screen(Fusion.peek(compact))
		group.Position = UDim2.fromOffset(box.x, box.y)
		group.Size = UDim2.fromOffset(box.w, box.h)
		frame.BackgroundColor3 = s.Glass
		frame.BackgroundTransparency = s.GlassTransparency
		edge.Transparency = s.EdgeTransparency
		corner.CornerRadius = UDim.new(0, s.Radius)
		label.Position = UDim2.fromOffset(s.Pad, 0)
		label.Size = UDim2.new(1, -2 * s.Pad, 1, 0)
	end)
)
local function cover()
	gui.Enabled = player:GetAttribute(B.CoverAttribute) ~= B.CoveredBy
		and player:GetAttribute(Kit.PhotoMode.Attribute) ~= true
end
for _, attr in { B.CoverAttribute, Kit.PhotoMode.Attribute } do
	table.insert(life, player:GetAttributeChangedSignal(attr):Connect(cover))
end
table.insert(life, gui:GetPropertyChangedSignal("Enabled"):Connect(Host.invalidate))
cover()
local fade = TweenInfo.new(B.Fade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local showing = Fusion.scoped(Fusion)
local function show()
	local at, words = sync:GetAttribute(N.Attr.BannerAt), sync:GetAttribute(N.Attr.BannerText)
	if type(at) ~= "number" or type(words) ~= "string" then
		return
	end
	local left = at + B.Hold - workspace:GetServerTimeNow()
	Fusion.doCleanup(showing)
	showing = Fusion.scoped(Fusion)
	active = left > 0
	spec:set(message(words))
	Host.invalidate()
	if not active then
		return
	end
	local function transition(to: number)
		if player:GetAttribute(Kit.House.ReduceMotion) == true then
			group.GroupTransparency = to
			return
		end
		local tween = TweenService:Create(group, fade, { GroupTransparency = to })
		table.insert(showing, tween)
		tween:Play()
	end
	transition(0)
	local pending: thread? = nil
	pending = task.delay(left, function()
		transition(1)
		pending = task.delay(B.Fade, function()
			pending = nil
			active = false
			Host.invalidate()
		end)
	end)
	table.insert(showing, function()
		if pending then
			task.cancel(pending)
		end
	end)
end
table.insert(life, sync:GetAttributeChangedSignal(N.Attr.BannerAt):Connect(show))
table.insert(
	life,
	script.Destroying:Connect(function()
		Fusion.doCleanup(showing)
		Fusion.doCleanup(life)
	end)
)
show()
