--!strict
-- MixKnobAimRules: click-to-set on the mixer's knobs (brief 61 items 227 to 230), pure (values passed in, no Roblox API);
-- requires MixPanelClientConfig, MixPanelNames and MixPanelInputRules, whose knobAngleValue is the one angle mapping (the
-- drawn 270-degree sweep, the gap under it going to the nearer end) and whose knobDrag carries on from a jump. All lengths are px.
--   reach(radius, margin)                          how far from a knob's centre the pointer still aims at it
--   aim(cx, cy, x, y, radius, margin) -> number?   the value the knob's stem would point at under the pointer: nil past the reach
--                                                  or inside KnobAimDeadShare of the radius (the angle is noise there)
--   ghost(kind, aim, down) -> number?              the value to draw the ghost stem at: a mouse shows it while hovering (not while
--                                                  a button is down: the knob itself turns then), a touch only while the finger is down
--   tapSlop(radius)                                the travel under which a touch that lifts is a tap
--   isTap(radius, travel)                          whether a touch that moved `travel` px is a tap
--   pressValue(aim, fine)                          what a mouse press sets: the aim, or nil with fine held (a fine press does not jump)
--   drag(startValue, dx, dy, fine)                 the drag after the jump: MixPanelInputRules.knobDrag from the jumped value
-- Tested by tests/mix_knob_aim_rules.luau.
local MixPanelClientConfig = require("./MixPanelClientConfig")
local MixPanelInputRules = require("./MixPanelInputRules")
local MixPanelNames = require("./MixPanelNames")

local InputKind = MixPanelNames.InputKind
local Input = MixPanelClientConfig.Input

local MixKnobAimRules = {}

function MixKnobAimRules.reach(radius: number, margin: number): number
	return radius + margin
end

function MixKnobAimRules.aim(cx: number, cy: number, x: number, y: number, radius: number, margin: number): number?
	local dx, dy = x - cx, y - cy
	local distance = math.sqrt(dx * dx + dy * dy)
	if distance > MixKnobAimRules.reach(radius, margin) or distance <= Input.KnobAimDeadShare * radius then
		return nil
	end
	return MixPanelInputRules.knobAngleValue(cx, cy, x, y)
end

function MixKnobAimRules.ghost(kind: string, aim: number?, down: boolean): number?
	if kind == InputKind.Touch then
		return if down then aim else nil
	elseif kind == InputKind.Mouse then
		return if down then nil else aim
	end
	return nil
end

function MixKnobAimRules.tapSlop(radius: number): number
	return Input.KnobTapShare * radius
end

function MixKnobAimRules.isTap(radius: number, travel: number): boolean
	return travel < MixKnobAimRules.tapSlop(radius)
end

function MixKnobAimRules.pressValue(aim: number?, fine: boolean): number?
	if fine then
		return nil
	end
	return aim
end

function MixKnobAimRules.drag(startValue: number, dx: number, dy: number, fine: boolean): number
	return MixPanelInputRules.knobDrag(startValue, dx, dy, fine)
end

return table.freeze(MixKnobAimRules)
