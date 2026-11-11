--!strict
-- HostDeskVip: the VIP host's seams on the host desk (brief 61), built over the desk's own request book and sender.
-- HostDesk.vipBound and HostDesk.seatVip are the two functions `new` returns.
--
--   HostDeskVip.new(party, pending, request, drop, present, send, changed) -> (vipBound, seatVip)
--     party    Kit.Party (Verbs.Lead, MarkerLift, MarkerText, ArriveTimeout)
--     pending  () -> { Request }          the pending requests in arrival order (HostDesk.pending)
--     request  (id) -> Request?           the pending request of that id
--     drop     (Request) -> ()            ends the request: its members are free
--     present  (player) -> boolean        the player is still in the game
--     send     (player, ...) -> ()        a message on the Party remote to that player's client
--     changed  () -> ()                   fires HostDesk.Changed
--   vipBound(isVip) -> { Request }    the pending requests whose first player isVip (holds the VIP pass): the guests
--                                         bound for the VIP booths, in arrival order (HostRules.vipBound)
--   seatVip(id, key, at) -> (boolean, string?)
--       the VIP host's SEAT: request id is walked to a VIP booth (key names it, at its world point): each member's client
--       marks the booth as a table (ArriveTimeout), the request ends and its members are free. Nothing is claimed, moved
--       or released: the booth keeps VipBooths' hold, which lets a VIP pass holder sit and nobody seated is ever moved.
--       Reason "NoRequest" when no pending request has that id.
-- Types: Request, VipBound, SeatVip. Owner: HostDesk. Values: Kit.Party. Offline test: studio/npc/tests/hostdesk.luau (the rule).
-- ModuleScript at ServerScriptService.DalbitNpcs.HostDeskVip. Mirror of studio/npc/HostDeskVip.luau.
local HostRules = require("./HostRules")

local HostDeskVip = {}

-- the refusal reason of seatVip
HostDeskVip.Reason = table.freeze({ NoRequest = "NoRequest" })

export type VipBound = (isVip: (Player) -> boolean) -> { Request }
export type SeatVip = (id: number, key: string, at: Vector3) -> (boolean, string?)
export type Request = { id: number, players: { Player }, party: string, size: number, at: number }

function HostDeskVip.new(
	party: any,
	pending: () -> { Request },
	request: (id: number) -> Request?,
	drop: (r: Request) -> (),
	present: (player: any) -> boolean,
	send: (player: Player, ...any) -> (),
	changed: () -> ()
): (VipBound, SeatVip)
	local function vipBound(isVip: (Player) -> boolean): { Request }
		return HostRules.vipBound(pending(), isVip)
	end

	local function seatVip(id: number, key: string, at: Vector3): (boolean, string?)
		local r = request(id)
		if r == nil then
			return false, HostDeskVip.Reason.NoRequest
		end
		drop(r)
		for _, player in r.players do
			if present(player) then
				send(player, party.Verbs.Lead, key, at + Vector3.new(0, party.MarkerLift, 0), party.MarkerText)
				task.delay(party.ArriveTimeout, send, player, party.Verbs.Lead)
			end
		end
		changed()
		return true, nil
	end

	return vipBound, seatVip
end

return HostDeskVip
