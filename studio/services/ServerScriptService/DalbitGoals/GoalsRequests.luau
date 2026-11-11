--!strict
-- GoalsRequests: which of a client's Request messages the retention server acts on (docs/ops/rules.md "Remotes trust
-- nothing"). A message is (action, slot?): the action must be text and one of GoalsNames.Action; SWAP's slot must be text and
-- one of GoalsConfig.SlotOrder; anything else is dropped before the limiter, warned once per reason (never the client's value).
-- An action that passes goes to the limiter (one per GoalsConfig.Request.Gap a player and action). Pure Luau, no Roblox
-- API: the rules, the limiter's allow and the warning are passed in. ModuleScript at
-- ServerScriptService.DalbitGoals.GoalsRequests.
--
--   GoalsRequests.gaps(rules) -> { [action]: seconds }   the limiter's gaps
--   GoalsRequests.admit(rules, action, slot, allow, say) -> (string?, string?)   the action and its slot (nil for HIDE) to
--                                  apply, or nil
--   GoalsRequests.Dropped          why a message is not applied: NotText, NoAction, NoSlot, Limited
local GoalsTypes = require("./GoalsTypes")

type Rules = GoalsTypes.Rules

local GoalsRequests = {}

GoalsRequests.Dropped = table.freeze({
	NotText = "NotText",
	NoAction = "NoAction",
	NoSlot = "NoSlot",
	Limited = "Limited",
})

local SAY: { [string]: string } = table.freeze({
	[GoalsRequests.Dropped.NotText] = "DalbitGoals: a Request whose action is not text is dropped",
	[GoalsRequests.Dropped.NoAction] = "DalbitGoals: a Request with no such action is dropped",
	[GoalsRequests.Dropped.NoSlot] = "DalbitGoals: a SWAP naming no TONIGHT slot is dropped",
	[GoalsRequests.Dropped.Limited] = "DalbitGoals: a Request sent again within its action's gap is dropped",
})

function GoalsRequests.gaps(rules: Rules): { [string]: number }
	local gaps: { [string]: number } = {}
	gaps[rules.Names.Action.Swap] = rules.Config.Request.Gap
	gaps[rules.Names.Action.Hide] = rules.Config.Request.Gap
	return gaps
end

local function isSlot(rules: Rules, slot: unknown): boolean
	return type(slot) == "string" and table.find(rules.Config.SlotOrder, slot) ~= nil
end

function GoalsRequests.admit(
	rules: Rules,
	action: unknown,
	slot: unknown,
	allow: (act: string) -> boolean,
	say: (reason: string, message: string) -> ()
): (string?, string?)
	local A = rules.Names.Action
	local drop = GoalsRequests.Dropped
	local why: string? = nil
	if type(action) ~= "string" then
		why = drop.NotText
	elseif action ~= A.Swap and action ~= A.Hide then
		why = drop.NoAction
	elseif action == A.Swap and not isSlot(rules, slot) then
		why = drop.NoSlot
	end
	if why == nil and type(action) == "string" and not allow(action) then
		why = drop.Limited
	end
	if why ~= nil then
		say(why, SAY[why])
		return nil, nil
	end
	local name = action :: string
	return name, if name == A.Swap then slot :: string else nil
end

return table.freeze(GoalsRequests)
