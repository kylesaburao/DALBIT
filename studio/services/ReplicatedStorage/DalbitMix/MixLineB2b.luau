--!strict
-- MixLineB2b: back to back. Pure Luau, no Roblox API; requires MixConfig, MixLineNames and MixLineData. One invite is pending at a
-- time and expires; two declines block the pair for the turn; the guest may be anyone in the hall, and `may` (WorkAccess.may,
-- passed in) rides on GuestJoined so only a guest who may DJ is paid JOBs. A guest keeps their own line place. An invite refused
-- for the guest's state or the host's pending pair (Busy, NotInHall, Barred) names the guest as the Refused event's other, so
-- MixLineApply tells the host in the words about the guest.
--   invite(line, host, guest, now, may, events), accept(line, guest, now, events), decline(line, guest, events),
--   expire(line, now, events)
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLineB2b. Tested through tests/mix_line_rules.luau.
local MixConfig = require("./MixConfig")
local MixLineData = require("./MixLineData")
local MixLineNames = require("./MixLineNames")

type Line = MixLineData.Line
type Event = MixLineData.Event

local Kind, Refusal = MixLineNames.Kind, MixLineNames.Refusal
local B2bCfg = MixConfig.B2b
local emit, refuse = MixLineData.emit, MixLineData.refuse
local PAIR_KEY = "%d:%d"

local MixLineB2b = {}

local function pairKey(host: number, guest: number): string
	return string.format(PAIR_KEY, host, guest)
end

function MixLineB2b.invite(line: Line, host: number, guest: number, now: number, may: boolean, events: { Event })
	local t = line.turn
	if t == nil or t.dj ~= host then
		refuse(events, host, Refusal.NotDj)
	elseif t.handover or line.incoming ~= nil then
		refuse(events, host, Refusal.Handover)
	elseif guest == host then
		refuse(events, host, Refusal.Self)
	elseif t.guest ~= nil or t.invite ~= nil or MixLineData.awaitingVote(line, guest) then
		refuse(events, host, Refusal.Busy, guest)
	elseif not line.hall[guest] then
		refuse(events, host, Refusal.NotInHall, guest)
	elseif MixLineData.isBarred(line, guest, now) then
		refuse(events, host, Refusal.Barred, guest)
	elseif (t.declines[pairKey(host, guest)] or 0) >= B2bCfg.DeclinesBlock then
		refuse(events, host, Refusal.Blocked)
	else
		local expiresAt = now + B2bCfg.InviteSeconds
		t.invite = { guest = guest, may = may, expiresAt = expiresAt }
		emit(events, { kind = Kind.InviteSent, id = host, other = guest, may = may, expiresAt = expiresAt })
	end
end

function MixLineB2b.accept(line: Line, guest: number, now: number, events: { Event })
	local t = line.turn
	local invite = if t ~= nil then t.invite else nil
	if t == nil or invite == nil or invite.guest ~= guest then
		refuse(events, guest, Refusal.NoInvite)
	elseif line.candidate and MixLineData.isBarred(line, guest, now) then
		refuse(events, guest, Refusal.Barred)
	elseif line.candidate and MixLineData.awaitingVote(line, guest) then
		refuse(events, guest, Refusal.Busy)
	elseif now >= invite.expiresAt then
		refuse(events, guest, Refusal.Expired)
	elseif t.handover or line.incoming ~= nil then
		refuse(events, guest, Refusal.Handover)
	else
		t.guest, t.may, t.invite = guest, invite.may, nil
		emit(events, { kind = Kind.GuestJoined, id = guest, other = t.dj, may = invite.may })
	end
end

function MixLineB2b.decline(line: Line, guest: number, events: { Event })
	local t = line.turn
	local invite = if t ~= nil then t.invite else nil
	if t == nil or invite == nil or invite.guest ~= guest then
		refuse(events, guest, Refusal.NoInvite)
		return
	end
	local key = pairKey(t.dj, guest)
	local count = (t.declines[key] or 0) + 1
	t.declines[key] = count
	t.invite = nil
	emit(events, {
		kind = Kind.InviteDeclined,
		id = guest,
		other = t.dj,
		count = count,
		blocked = count >= B2bCfg.DeclinesBlock,
	})
end

function MixLineB2b.expire(line: Line, now: number, events: { Event })
	local t = line.turn
	if t ~= nil and t.invite ~= nil and now >= t.invite.expiresAt then
		emit(events, { kind = Kind.InviteExpired, id = t.dj, other = t.invite.guest })
		t.invite = nil
	end
end

return table.freeze(MixLineB2b)
