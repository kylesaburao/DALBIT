--!strict
-- One animation per burst of target changes. The owner schedules settlement
-- outside the animation update and calls destroy when the mount is released.
local Life = {}

export type Animation<T> = {
	retarget: (T) -> (),
	cleanup: () -> (),
}

function Life.new<T>(
	initial: T,
	start: () -> Animation<T>,
	schedule: (() -> ()) -> (),
	commit: (T) -> ()
): ((T) -> (), () -> ())
	local goal = initial
	local generation = 0
	local destroyed = false
	local active: Animation<T>? = nil

	local function release()
		if active ~= nil then
			active.cleanup()
			active = nil
		end
	end

	local function set(target: T)
		if destroyed or goal == target then
			return
		end
		goal = target
		generation += 1
		local mine = generation
		local animation: Animation<T> = if active ~= nil then active else start()
		active = animation
		animation.retarget(target)
		schedule(function()
			if mine == generation then
				release()
				commit(target)
			end
		end)
	end

	local function destroy()
		destroyed = true
		generation += 1
		release()
	end

	return set, destroy
end

return table.freeze(Life)
