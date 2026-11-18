--!strict
-- Which pose a body's Pose slot holds and which end timer may stop it (pure; LifeCelebParty's Visit.pose). The slot
-- holds one pose at a time, so a newer pose replaces the held one: the replaced pose's timer, still pending, must not
-- stop the newer pose, and a stop for one pose name must not cut short a different pose that replaced it.
--
--   PoseHold.new()                     -- a hold with no pose
--   PoseHold.start(hold, name): number -- name is now held; the ticket its end timer carries
--   PoseHold.expire(hold, ticket): boolean -- its end timer fired: true (and nothing held) when ticket is still the
--                                      -- held pose's, false when a newer pose replaced it or it was stopped
--   PoseHold.stop(hold, name): boolean -- an early stop of name: true (and nothing held) when name is the held pose
-- Mirror of studio/npc/PoseHold.luau in the project folder.
local PoseHold = {}

export type Hold = { name: string?, ticket: number }

function PoseHold.new(): Hold
	return { name = nil, ticket = 0 }
end

function PoseHold.start(hold: Hold, name: string): number
	hold.ticket += 1
	hold.name = name
	return hold.ticket
end

function PoseHold.expire(hold: Hold, ticket: number): boolean
	if hold.name == nil or hold.ticket ~= ticket then
		return false
	end
	hold.name = nil
	return true
end

function PoseHold.stop(hold: Hold, name: string): boolean
	if hold.name ~= name then
		return false
	end
	hold.name = nil
	return true
end

return PoseHold
