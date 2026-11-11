--!strict
-- ProfileRequests: which of a client's Request messages the profile server acts on (review F3-02; docs/ops/rules.md
-- "Remotes trust nothing"). A message is (action, ...): its action must be text and one of Kit.Profile.Actions (Buy,
-- Gift, Equip, Hold, BuyRobux, FreeMoment, UnlockRole); anything else is dropped before the limiter, warned once per fixed reason (never the client's
-- value). An action then goes to the caller's limiter (DalbitShared.Limiter, keyed by the player, the act the action),
-- so a player's requests of one action apply at most one per gap: flipping Equip or Hold can't rebuild the wearables, the
-- table flair or the photocard faster. Pure Luau with no Roblox API: the limiter's allow and the warning are passed in,
-- so the offline tests drive it.
--
--   ProfileRequests.requestGaps(actions, gap, extra?) -> Gaps   the limiter's gaps: gap for each action and each name in
--                                       `extra` (actions another module names: ProfileResult.Names.GiftTargets), nothing else
--   ProfileRequests.requestAction(action, gaps) -> (string?, string?)   the action, or nil and why it is dropped (one
--                                       of Dropped): NotText when it is not a string, NoAction when it is a string with
--                                       no gap
--   ProfileRequests.admit(action, gaps, allow, say) -> (string?, string?)   the action to apply, or nil: a dropped
--                                       action is warned through say(reason, message) under its fixed reason and never
--                                       reaches allow; an action goes to allow(action) (the limiter, which records it when
--                                       it lets it through); one the limiter holds back is warned under Dropped.Limited
--                                       and named as the second value, so the server can answer it (ProfileResult)
--   ProfileRequests.Dropped             why a message is not applied: NotText, NoAction, Limited
-- Types: Actions, Gaps. Owner: the profile server (ServerScriptService.DalbitProfile.Profile). Offline test:
-- tests/profile_requests.luau.
-- ModuleScript at ServerScriptService.DalbitProfile.ProfileRequests. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/ProfileRequests.luau.
local ProfileRequests = {}

-- Kit.Profile.Actions: the Request remote's action names
export type Actions = {
	Buy: string,
	Gift: string,
	Equip: string,
	Hold: string,
	BuyRobux: string,
	FreeMoment: string,
	UnlockRole: string,
}
export type Gaps = { [string]: number }

ProfileRequests.Dropped = table.freeze({
	NotText = "NotText",
	NoAction = "NoAction",
	Limited = "Limited",
})

-- each drop's warning, said once per reason (the client's value is never in it)
local DROPPED_SAY: { [string]: string } = table.freeze({
	[ProfileRequests.Dropped.NotText] = "DalbitProfile: a Request whose action is not text is dropped",
	[ProfileRequests.Dropped.NoAction] = "DalbitProfile: a Request with no such action is dropped",
	[ProfileRequests.Dropped.Limited] = "DalbitProfile: a Request sent again within its action's gap is dropped",
})

function ProfileRequests.requestGaps(actions: Actions, gap: number, extra: { string }?): Gaps
	local gaps: Gaps = {
		[actions.Buy] = gap,
		[actions.Gift] = gap,
		[actions.Equip] = gap,
		[actions.Hold] = gap,
		[actions.BuyRobux] = gap,
		[actions.FreeMoment] = gap,
		[actions.UnlockRole] = gap,
	}
	if extra ~= nil then
		for _, name in extra do
			gaps[name] = gap
		end
	end
	return table.freeze(gaps)
end

function ProfileRequests.requestAction(action: unknown, gaps: Gaps): (string?, string?)
	if type(action) ~= "string" then
		return nil, ProfileRequests.Dropped.NotText
	end
	if gaps[action] == nil then
		return nil, ProfileRequests.Dropped.NoAction
	end
	return action, nil
end

function ProfileRequests.admit(
	action: unknown,
	gaps: Gaps,
	allow: (action: string) -> boolean,
	say: (reason: string, message: string) -> ()
): (string?, string?)
	local name, reason = ProfileRequests.requestAction(action, gaps)
	if name == nil then
		if reason ~= nil then
			say(reason, DROPPED_SAY[reason])
		end
		return nil, nil
	end
	if not allow(name) then
		local limited = ProfileRequests.Dropped.Limited
		say(limited, DROPPED_SAY[limited])
		return nil, name
	end
	return name, nil
end

return table.freeze(ProfileRequests)
