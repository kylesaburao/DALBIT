--!strict
-- ProfileLeave: the profile's saves when a player leaves or the server shuts down (review findings F3-01, X17-01). The
-- profile server keeps a leaver's state, and so keeps taking their grants, until this settles: MOON fired as the player
-- leaves (a meal that ends because its diner left fires MealComplete from the food's own PlayerRemoving handler, in an
-- order no script controls) still lands and is saved. Pure Luau with no Roblox API: the save, the unsaved test and the
-- wait are the caller's (world), so the offline tests drive it with fakes.
--
--   ProfileLeave.settle(world, leave) -> (ok, err?)
--       waits leave.grace seconds (the grants fired in the leave's frames land), then up to leave.rounds times: when
--       nothing is unsaved it is done (true); else world.save() writes what is unsaved now (the caller's write, itself
--       retried: StoreRetry.save over Kit.Profile.LeaveTries and LeaveGap), and a failed write ends it (false, its
--       error). A grant that lands while a write is in flight is caught by the next round. Unsaved after every round:
--       (false, REASON.Rounds).
-- World: { save: () -> (boolean, string?), pending: () -> boolean, wait: (seconds) -> () }. Leave: { grace, rounds },
-- from Kit.Profile.LeaveGrace and LeaveRounds.
-- Types: World, Leave. Owner: the profile server (ServerScriptService.DalbitProfile.Profile). Offline test:
-- tests/profile_leave.luau.
-- ModuleScript at ServerScriptService.DalbitProfile.ProfileLeave. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/ProfileLeave.luau.
local ProfileLeave = {}

export type World = {
	save: () -> (boolean, string?),
	pending: () -> boolean,
	wait: (seconds: number) -> (),
}
export type Leave = { grace: number, rounds: number }

ProfileLeave.REASON = table.freeze({ Rounds = "still unsaved after the leave's last write" })

function ProfileLeave.settle(world: World, leave: Leave): (boolean, string?)
	assert(leave.rounds >= 1, "ProfileLeave: rounds must be at least 1")
	world.wait(leave.grace)
	for _ = 1, leave.rounds do
		if not world.pending() then
			return true, nil
		end
		local ok, err = world.save()
		if not ok then
			return false, err
		end
	end
	if world.pending() then
		return false, ProfileLeave.REASON.Rounds
	end
	return true, nil
end

return table.freeze(ProfileLeave)
