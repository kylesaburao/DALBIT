--!strict
-- One MusicRooms property on a streamed target. new returns its updater, owned by one zone.
-- It keeps one tween while the target and goal stand, then checks the actual property for drift.
-- Tested by studio/sound/tests/room_tween.luau.
local RoomTween = {}

-- A Roblox audio property may round its target to single precision (23 stored fraction bits).
local FLOAT_EPSILON = 2 ^ -23

function RoomTween.new<T, U>(
	read: (T) -> number,
	start: (T, number) -> U,
	playing: (U) -> boolean,
	cancel: (U) -> ()
): (target: T?, goal: number) -> ()
	local previous: T? = nil
	local requested: number? = nil
	local tween: U? = nil
	return function(target: T?, goal: number)
		local active = tween
		if active ~= nil and playing(active) then
			if previous == target and requested == goal then
				return
			end
			cancel(active)
		end
		tween = nil
		previous = target
		requested = goal
		if target ~= nil and math.abs(read(target) - goal) > math.abs(goal) * FLOAT_EPSILON then
			tween = start(target, goal)
		end
	end
end

return table.freeze(RoomTween)
