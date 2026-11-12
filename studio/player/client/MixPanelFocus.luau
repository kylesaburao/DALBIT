--!strict
-- MixPanelFocus: the hall DJ panel's focus outline (brief 61 BC-DJ-12; the Main board's focused key and knob): a RingWidth
-- line in the control's Focus colour, Kit.Display.ButtonFocusGap outside the control at the panel's scale (MixPanelInk.
-- focusRect), over nothing else, so a focused lit control stays lit. Roblox glue; every look value is Kit.Display's through
-- HudLook. MixPanelView owns one outline per focused piece.
--   MixPanelFocus.show(host, outline?, colour, scale, radius?) -> Outline   the outline round host (made once, then moved
--                                       and repainted): radius the host's corner px at scale (nil: round)
--   MixPanelFocus.hide(outline?)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixPanelFocus. Mirror of studio/player/client/MixPanelFocus.luau.
local HudLook = require("./HudLook")
local MixPanelInk = require("../DalbitMix/MixPanelInk")

local Name = HudLook.Name
local CLEAR = 1
local ROUND = UDim.new(0.5, 0) -- fully round: half the shorter side, as HudLook.corner's default
local ORIGIN = table.freeze({ w = 0, h = 0 }) -- the outline's rect is the host's own size grown by these offsets

export type Outline = { frame: Frame, stroke: UIStroke, corner: UICorner }

local MixPanelFocus = {}

function MixPanelFocus.show(host: GuiObject, outline: Outline?, colour: Color3, scale: number, radius: number?): Outline
	local o = outline
	if o == nil then
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = CLEAR
		frame.BorderSizePixel = 0
		local stroke =
			HudLook.stroke(frame, colour, HudLook.number(Name.RingLitTransparency), HudLook.number(Name.RingWidth))
		o = { frame = frame, stroke = stroke, corner = HudLook.corner(frame) }
	end
	local made = o :: Outline
	local grow, corner = MixPanelInk.focusRect(ORIGIN, HudLook.number(Name.ButtonFocusGap) * scale, radius)
	made.frame.Position = UDim2.fromOffset(grow.x, grow.y)
	made.frame.Size = UDim2.new(1, grow.w, 1, grow.h)
	made.corner.CornerRadius = if corner ~= nil then UDim.new(0, corner) else ROUND
	made.stroke.Color = colour
	made.frame.Parent = host
	made.frame.Visible = true
	return made
end

function MixPanelFocus.hide(outline: Outline?)
	if outline ~= nil then
		outline.frame.Visible = false
	end
end

return table.freeze(MixPanelFocus)
