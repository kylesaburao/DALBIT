--!strict
-- The shared HUD components' one pending pulse (docs/detail-notes/36/hud-components.md, "HudPulse"): a line that fades
-- about twice a second while a control waits on an answer. Every look value is Kit.Display's through HudLook.
-- API:
--   HudPulse.ring(ring, colour, still) -> stop: paints an existing UIStroke `colour` at RingLitTransparency and fades it
--     to PendingRingLowTransparency and back, over PendingPulsePeriod, looped, in one tween; `still` (reduce motion) holds
--     it at RingLitTransparency. stop ends the motion, is safe to call twice and leaves the stroke's paint to its owner.
--   HudPulse.outline(button, colour, still) -> (stop, stroke): a new RingWidth UIStroke inside the button's edge, so a
--     scroller can't clip it, under the same pulse. stop also destroys the stroke, and is safe after the button is
--     gone. The stroke's Color is the caller's to change; the pulse moves only its Transparency.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudPulse. Mirror of studio/player/client/HudPulse.luau in the project
-- folder.
local TweenService = game:GetService("TweenService")

local HudLook = require("./HudLook")

local N = HudLook.Name

local HudPulse = {}

function HudPulse.ring(ring: UIStroke, colour: Color3, still: boolean): () -> ()
	ring.Color = colour
	ring.Transparency = HudLook.number(N.RingLitTransparency)
	if still then
		return function() end
	end
	-- one way is half the period; a negative RepeatCount loops for good, reversing each time
	local info = TweenInfo.new(
		HudLook.number(N.PendingPulsePeriod) / 2,
		Enum.EasingStyle.Sine,
		Enum.EasingDirection.InOut,
		-1,
		true
	)
	local tween = TweenService:Create(ring, info, { Transparency = HudLook.number(N.PendingRingLowTransparency) })
	tween:Play()
	return function()
		tween:Cancel()
	end
end

function HudPulse.outline(button: GuiObject, colour: Color3, still: boolean): (() -> (), UIStroke)
	local stroke = HudLook.stroke(button, colour, HudLook.number(N.RingLitTransparency), HudLook.number(N.RingWidth))
	stroke.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	local stopPulse = HudPulse.ring(stroke, colour, still)
	return function()
		stopPulse()
		stroke:Destroy()
	end, stroke
end

return table.freeze(HudPulse)
