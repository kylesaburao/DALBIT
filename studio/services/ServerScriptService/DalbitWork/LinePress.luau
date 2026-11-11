--!strict
-- LinePress: the pure parts of JobPress's THE LINE seam (LineHooks), on plain values with no Roblox API, so the offline test
-- drives them (tests/linehooks.luau). ModuleScript at ServerScriptService.DalbitWork.LinePress.
--
--   LinePress.holdStep(offers, offerVerb, offerId, stepVerb, inReach) -> string?   the step a hold-begin press names: the
--                        offer with that id and verb is a Step offer, names its step and is in reach; nil otherwise
--   LinePress.stamp(player, ticket, key)   the dish's mark (LineHooks.finished) written on ticket.payload under key, when a
--                        handler gives one: an NPC party's ticket (payload nil) gets a payload holding only the mark, which
--                        every payload reader takes as a party's (they read a basket, a gift or a kitchen name, never nil);
--                        a payload that is neither a table nor nil is left alone
-- Types: StepOffer, Ticket.
local LineHooks = require("./LineHooks")

export type StepOffer = { id: string, verb: string, step: string?, at: Vector3?, [string]: any }
export type Ticket = { id: number, payload: unknown }

local LinePress = {}

function LinePress.holdStep(
	offers: { StepOffer },
	offerVerb: unknown,
	offerId: unknown,
	stepVerb: string,
	inReach: (at: Vector3?) -> boolean
): string?
	if offerVerb ~= stepVerb then
		return nil
	end
	for _, o in offers do
		if o.id == offerId and o.verb == offerVerb then
			return if o.step ~= nil and inReach(o.at) then o.step else nil
		end
	end
	return nil
end

function LinePress.stamp(player: Player, ticket: Ticket, key: string)
	local mark = LineHooks.finished(player, ticket.id)
	if mark == nil then
		return
	end
	local payload = ticket.payload
	if payload == nil then
		ticket.payload = { [key] = mark }
	elseif type(payload) == "table" then
		(payload :: { [string]: unknown })[key] = mark
	end
end

return LinePress
