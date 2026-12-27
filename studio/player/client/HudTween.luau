--!strict
-- Stable HUD state and a target setter for number fades and Color3 tints.
-- Only a moving value needs Fusion's render-step clock.
local Fusion = require("../Packages/Fusion")
local HudProps = require("./HudProps")
local Life = require("./HudTweenLife")
local HudTween = {}

function HudTween.new<T>(scope: HudProps.Scope, initial: T, seconds: number): (Fusion.Value<T>, (T) -> ())
	local output = scope:Value(initial)

	local function start(): Life.Animation<T>
		local motion = Fusion.scoped(Fusion)
		local goal = motion:Value(Fusion.peek(output))
		local tween = motion:Tween(goal, TweenInfo.new(seconds))
		motion:Observer(tween):onChange(function()
			output:set(Fusion.peek(tween))
		end)
		return {
			retarget = function(target: T)
				goal:set(target)
			end,
			cleanup = function()
				Fusion.doCleanup(motion)
			end,
		}
	end

	-- Never remove a timer during Fusion's iteration over the live timers.
	local set, destroy = Life.new(initial, start, function(settle)
		task.delay(seconds, settle)
	end, function(target)
		output:set(target)
	end)
	table.insert(scope, destroy)
	return output, set
end

return table.freeze(HudTween)
