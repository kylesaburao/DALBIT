--!strict
-- MixLineArgs: the line's client request, checked (docs/ops/rules.md "Remotes trust nothing"). Pure Luau, no Roblox API; requires
-- MixConfig, MixLineConfig and MixNames. The client's table is trusted for nothing but the verb it names and, for an invite, the
-- guest's user id: the sender, the hall, the DJ role and every state are the server's.
--   MixLineArgs.parse(payload) -> (Request?, string?)   the request, or nil and a MixNames.Reject reason (Shape for a payload that
--       is no table, Verb for a verb that is no line verb, Guest for an invite with no whole positive user id)
--   MixLineArgs.gapOf(verb) -> number                    the seconds between one player's requests of this verb's kind: JoinLine and
--       LeaveLine share MixConfig.Rate.JoinLeaveSeconds, Invite is MixConfig.Rate.InviteGapSeconds, the rest are
--       MixLineConfig.Rate.ActSeconds
--   MixLineArgs.actOf(verb) -> string                    the rate limit's act name of a verb (verbs of one kind share it)
--   MixLineArgs.gaps() -> { [act]: seconds }              the limiter's gaps (Limiter.new)
--   MixLineArgs.Act                                       the act names: JoinLeave, Invite, Act
-- Types: Request.
-- ModuleScript at ServerScriptService.DalbitMix.MixLineArgs. Tested through tests/mix_line.luau.
local MixConfig = require("../../ReplicatedStorage/DalbitMix/MixConfig")
local MixLineConfig = require("../../ReplicatedStorage/DalbitMix/MixLineConfig")
local MixNames = require("../../ReplicatedStorage/DalbitMix/MixNames")

export type Request = { verb: string, guest: number? }

local Verb, Field, Reject = MixNames.Verb, MixNames.Field, MixNames.Reject
local Act = table.freeze({ JoinLeave = "JoinLeave", Invite = "Invite", Act = "Act" })
local ACT_OF: { [string]: string } = {}
local JOIN_LEAVE: { string } = { Verb.JoinLine, Verb.LeaveLine }
for _, verb in JOIN_LEAVE do
	ACT_OF[verb] = Act.JoinLeave
end
ACT_OF[Verb.Invite] = Act.Invite
local PLAIN: { string } =
	{ Verb.TakeDecks, Verb.Leave, Verb.Accept, Verb.Decline, Verb.VoteStart, Verb.VoteYes, Verb.VoteNo }
for _, verb in PLAIN do
	ACT_OF[verb] = Act.Act
end
table.freeze(ACT_OF)
local GAPS: { [string]: number } = table.freeze({
	[Act.JoinLeave] = MixConfig.Rate.JoinLeaveSeconds,
	[Act.Invite] = MixConfig.Rate.InviteGapSeconds,
	[Act.Act] = MixLineConfig.Rate.ActSeconds,
})

local MixLineArgs = { Act = Act }

function MixLineArgs.actOf(verb: string): string
	return ACT_OF[verb] or Act.Act
end

function MixLineArgs.gapOf(verb: string): number
	return GAPS[MixLineArgs.actOf(verb)]
end

function MixLineArgs.gaps(): { [string]: number }
	return GAPS
end

local function requestOf(verb: string, guest: number?): Request
	return { verb = verb, guest = guest }
end

function MixLineArgs.parse(payload: unknown): (Request?, string?)
	if type(payload) ~= "table" then
		return nil, Reject.Shape
	end
	local fields = payload :: { [unknown]: unknown }
	local verb = fields[Field.Verb]
	if type(verb) ~= "string" or ACT_OF[verb] == nil then
		return nil, Reject.Verb
	end
	if verb ~= Verb.Invite then
		return requestOf(verb, nil), nil
	end
	local guest = fields[Field.Guest]
	if type(guest) ~= "number" or guest ~= guest or guest < 1 or guest % 1 ~= 0 or guest == math.huge then
		return nil, Reject.Guest
	end
	return requestOf(verb, guest), nil
end

return table.freeze(MixLineArgs)
