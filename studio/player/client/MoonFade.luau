--!strict
-- The MOON panel's scroll cues (README section 30; BC-MOON-18; the boards Shop, Owned, PhoneShop, PhoneOwned and every
-- phone board): a band of the panel's glass (Kit.Display's Glass at GlassTransparency, as the sky panel's fade) over a
-- scroller's edge, clear on the content's side, shown while more of the canvas lies past that edge (MoonParts.fades),
-- and every MOON scroller's bar. Each band and bar is a sibling of the scroller (a UIGradient fades only its own frame),
-- over it, taking no input; the bar stands over the bands.
--   MoonFade.bottom(lane, frame, px, right, D) -> { RBXScriptConnection }   a band px tall at the bottom of `lane`
--       (the slot index's lane), `right` px short of its right edge (the bar's lane), over the ScrollingFrame `frame`
--   MoonFade.ends(holder, frame, px, insetY, D) -> { RBXScriptConnection }   bands px wide at the left and right ends of
--       `holder` (the phone slot strip's, the compact tab track's window), insetY px in from its top and bottom, round
--       at their outer ends, over the ScrollingFrame `frame` scrolling across
--   MoonFade.bar(holder, frame, right, insetY) -> { RBXScriptConnection }   the one MOON scroller bar (the boards' bar on
--       every scroller): ScrollBarWidth wide, its thumb Led at RingTransparency (HudLayout.thumb's share and place,
--       ScrollThumbMin its least), its right edge `right` px in from `holder`'s right (MoonLayout.barInset), insetY px
--       in from its top and bottom, shown while the ScrollingFrame `frame`'s canvas is taller than its window
-- The connections are the scroller's (its CanvasPosition, AbsoluteCanvasSize and AbsoluteWindowSize); the caller holds
-- them for its box (MoonLook.connect), and the scroller's Destroy ends them too.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonFade. Mirror of studio/player/client/MoonFade.luau in the project
-- folder.
local HudLayout = require("./HudLayout")
local HudLook = require("./HudLook")
local MoonParts = require("./MoonParts")

local MoonFade = {}

local N = HudLook.Name
local CLEAR = 1
local DOWN = 90 -- degrees: a UIGradient turned to run top to bottom
local OVER = 2 -- the bands' ZIndex: over the scroller beside them
local BAR_OVER = OVER + 1 -- the bar's ZIndex: over the bands
-- a canvas this much taller than its window still counts as fitting (MoonParts.fades' half px of layout rounding)
local SLACK = 0.5
-- the scroller's readings a band follows
local PROPS: { string } = table.freeze({ "CanvasPosition", "AbsoluteCanvasSize", "AbsoluteWindowSize" })

-- a band of glass in `parent`, its transparency running from `from` to `to` along `rotation`
local function band(parent: Instance, rotation: number, from: number, to: number, D: any): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = D.Glass
	f.BackgroundTransparency = 0
	f.BorderSizePixel = 0
	f.ZIndex = OVER
	f.Interactable = false
	f.Visible = false
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Transparency = NumberSequence.new(from, to)
	gradient.Parent = f
	f.Parent = parent
	return f
end

-- `show` now and on each change of the scroller's readings
local function follow(frame: ScrollingFrame, show: () -> ()): { RBXScriptConnection }
	local list: { RBXScriptConnection } = {}
	for _, prop in PROPS do
		table.insert(list, frame:GetPropertyChangedSignal(prop):Connect(show))
	end
	show()
	return list
end

function MoonFade.bottom(lane: Frame, frame: ScrollingFrame, px: number, right: number, D: any): { RBXScriptConnection }
	local f = band(lane, DOWN, CLEAR, D.GlassTransparency, D)
	f.AnchorPoint = Vector2.new(0, 1)
	f.Position = UDim2.fromScale(0, 1)
	f.Size = UDim2.new(1, -right, 0, px)
	return follow(frame, function()
		local _, finish =
			MoonParts.fades(frame.CanvasPosition.Y, frame.AbsoluteCanvasSize.Y, frame.AbsoluteWindowSize.Y)
		f.Visible = finish
	end)
end

function MoonFade.ends(
	holder: Frame,
	frame: ScrollingFrame,
	px: number,
	insetY: number,
	D: any
): { RBXScriptConnection }
	local left = band(holder, 0, D.GlassTransparency, CLEAR, D)
	local right = band(holder, 0, CLEAR, D.GlassTransparency, D)
	for _, f in { left, right } do
		f.Size = UDim2.new(0, px, 1, -2 * insetY)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = f
	end
	left.Position = UDim2.fromOffset(0, insetY)
	right.AnchorPoint = Vector2.new(1, 0)
	right.Position = UDim2.new(1, 0, 0, insetY)
	return follow(frame, function()
		local start, finish =
			MoonParts.fades(frame.CanvasPosition.X, frame.AbsoluteCanvasSize.X, frame.AbsoluteWindowSize.X)
		left.Visible, right.Visible = start, finish
	end)
end

function MoonFade.bar(holder: GuiObject, frame: ScrollingFrame, right: number, insetY: number): { RBXScriptConnection }
	local bar = Instance.new("Frame")
	bar.BackgroundTransparency = CLEAR
	bar.BorderSizePixel = 0
	bar.AnchorPoint = Vector2.new(1, 0)
	bar.Position = UDim2.new(1, -right, 0, insetY)
	bar.Size = UDim2.new(0, HudLook.number(N.ScrollBarWidth), 1, -2 * insetY)
	bar.ZIndex = BAR_OVER
	bar.Interactable = false
	bar.Visible = false
	local thumb = Instance.new("Frame")
	thumb.BackgroundColor3 = HudLook.color(N.Led)
	thumb.BackgroundTransparency = HudLook.number(N.RingTransparency)
	thumb.BorderSizePixel = 0
	thumb.ZIndex = BAR_OVER
	HudLook.corner(thumb)
	thumb.Parent = bar
	bar.Parent = holder
	local least = HudLook.number(N.ScrollThumbMin)
	return follow(frame, function()
		local window, canvas = frame.AbsoluteWindowSize.Y, frame.AbsoluteCanvasSize.Y
		bar.Visible = canvas > window + SLACK
		-- HudLayout.thumb counts rows from 1: the scroll in px is the window's first "row" less one
		local height, top = HudLayout.thumb(window, canvas, frame.CanvasPosition.Y + 1, least)
		thumb.Size = UDim2.fromScale(1, height)
		thumb.Position = UDim2.fromScale(0, top)
	end)
end

return table.freeze(MoonFade)
