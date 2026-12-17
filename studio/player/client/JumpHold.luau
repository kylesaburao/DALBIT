--!strict
-- JumpHold is the client's one writer of Humanoid Jumping. Each feature sets its reason on the
-- affected Humanoid, and releases that reason on exit. The last release restores the original flag.
-- new(read, write) supplies the same transitions to offline tests in studio/player/tests/jump_hold.luau.
local JumpHold = {}
export type Reason = "Cover" | "Photo" | "Ride"
JumpHold.Reason = table.freeze({
	Cover = "Cover" :: "Cover",
	Photo = "Photo" :: "Photo",
	Ride = "Ride" :: "Ride",
})
type Snapshot = { enabled: boolean, reasons: { [Reason]: boolean } }

function JumpHold.new<T>(read: (T) -> boolean, write: (T, boolean) -> ()): (T, Reason, boolean) -> ()
	local held: { [T]: Snapshot } = {}
	return function(character, reason, on)
		local snapshot = held[character]
		if snapshot == nil then
			if on then
				held[character] = { enabled = read(character), reasons = { [reason] = true } }
				write(character, false)
			end
			return
		end
		if on then
			snapshot.reasons[reason] = true
		else
			snapshot.reasons[reason] = nil
			if next(snapshot.reasons) == nil then
				held[character] = nil
				write(character, snapshot.enabled)
			end
		end
	end
end

JumpHold.set = JumpHold.new(function(h: Humanoid): boolean
	return h:GetStateEnabled(Enum.HumanoidStateType.Jumping)
end, function(h: Humanoid, enabled: boolean)
	h:SetStateEnabled(Enum.HumanoidStateType.Jumping, enabled)
end)

return table.freeze(JumpHold)
