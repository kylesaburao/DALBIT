--!strict
-- ProfileOwedRun: the profile server's side of the MOON owed back for dropped gifts (ReplicatedStorage.DalbitProfile's
-- ProfileOwed has the rules). After each landed save and each load of a player:
--   versioned giving records run through Store.settleGift. A matching live hold
--     requests delivery. Recovery requests cancellation and accepts a saved delivery.
--   the player as a giver (legacy): their stored `owedMoon` records, and the `giving` records of a gift an earlier session paid
--     and never settled, are settled (ProfileRules.settleOwed: a Refund entry each, once), the save is scheduled and
--     they see the line Kit.MoonPanel.Reason_Cancelled when a `giving` record was among them, else
--     Kit.MoonPanel.Reason_RecipientOwns;
--   the player as a recipient: each record in their stored `owedOut` is forwarded (Store.repay), one at a time per
--     record, on its own thread (a save's landed callback never yields). A giver live here is refunded at once and sees
--     Reason_RecipientOwns; any other gets the record their next load settles. A forward that didn't land is warned by
--     the store and tried again at the recipient's next landed save or load: the record stays stored until the giver's
--     write landed.
--
--   ProfileOwedRun.new(d) -> Run   d: Deps
--   run.check(player, s)           the two steps above for a player's state (its session loaded)
-- Types: Deps, Run. Owner: the profile server (ServerScriptService.DalbitProfile.Profile wires it). Offline test:
-- tests/store.luau (with the store, on two fake servers).
-- ModuleScript at ServerScriptService.DalbitProfile.ProfileOwedRun. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/ProfileOwedRun.luau.
local Payments = require("../../ReplicatedStorage/DalbitProfile/ProfilePayments")
local ProfileOwed = require("../../ReplicatedStorage/DalbitProfile/ProfileOwed")
local ProfileState = require("./ProfileState")

local ProfileOwedRun = {}

export type Deps<P> = {
	settleGift: (giver: number, paid: string, p: Payments.Payment, deliver: boolean) -> (boolean, boolean, boolean),
	giftResult: (g: any, delivered: boolean, owned: boolean) -> (),
	settleOwed: (session: any) -> { any }, -- ProfileRules.settleOwed
	repay: (recipientId: number, paid: string, rec: ProfileOwed.OwedOut) -> (boolean, boolean), -- Store.repay
	userIdOf: (player: P) -> number,
	liveState: (userId: number) -> (P?, ProfileState.State?), -- a loaded player here, not leaving
	changed: (player: P, s: ProfileState.State) -> (), -- the save scheduled and the State published
	toast: (player: P, words: string) -> (),
	lines: { owns: string, cancelled: string }, -- Kit.MoonPanel.Reason_RecipientOwns and Reason_Cancelled
	spawn: (fn: () -> ()) -> (),
	say: (reason: string, message: string) -> (), -- SayOnce's
}
export type Run<P> = { check: (player: P, s: ProfileState.State, held: { any }?) -> () }

function ProfileOwedRun.new<P>(d: Deps<P>): Run<P>
	local inFlight: { [string]: boolean } = {} -- the records being forwarded now, by paid id

	local function forward(recipientId: number, paid: string, rec: ProfileOwed.OwedOut)
		local ran, ok, live = pcall(d.repay, recipientId, paid, rec)
		inFlight[paid] = nil
		if not ran then
			d.say(
				"repay:" .. paid,
				"ProfileOwedRun: forwarding " .. paid .. " failed (" .. tostring(ok) .. "): kept to retry"
			)
		elseif ok and live then
			local giver = d.liveState(rec.giver)
			if giver ~= nil then
				d.toast(giver, d.lines.owns)
			end
		end
	end

	local function recover(giver: number, paid: string, p: Payments.Payment, g: any)
		local _, target = d.liveState(p.recipient)
		local deliver = g ~= nil and target ~= nil and target.session == g.recipient
		local ran, ok, delivered, owned = pcall(d.settleGift, giver, paid, p, deliver)
		inFlight[paid] = nil
		if not ran or not ok then
			d.say("settlement", "ProfileOwedRun: pending MOON gift " .. paid .. " kept to retry")
		elseif g ~= nil then
			d.giftResult(g, delivered, owned)
		end
	end

	local function check(player: P, s: ProfileState.State, held: { any }?)
		if not s.session.ledger.loaded then
			return
		end
		local settled = d.settleOwed(s.session)
		if #settled > 0 then
			d.changed(player, s)
			if not s.leaving then
				d.toast(player, if ProfileOwed.anyGiving(settled) then d.lines.cancelled else d.lines.owns)
			end
		end
		local stored = s.session.stored
		if stored == nil then
			return
		end
		local recipientId = d.userIdOf(player)
		for paid, p in stored.giving do
			if type(paid) == "string" and Payments.valid(p) and p.giver == recipientId and not inFlight[paid] then
				local gift = nil
				local gifts: { any } = held or {}
				for _, g in gifts do
					if g.paid == paid then
						gift = g
						break
					end
				end
				inFlight[paid] = true
				d.spawn(function()
					recover(recipientId, paid, p, gift)
				end)
			end
		end
		for paid, rec in stored.owedOut do
			if not inFlight[paid] then
				inFlight[paid] = true
				d.spawn(function()
					forward(recipientId, paid, rec)
				end)
			end
		end
	end

	return { check = check }
end

return table.freeze(ProfileOwedRun)
