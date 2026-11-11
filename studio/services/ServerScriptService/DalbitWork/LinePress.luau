--!strict
-- LinePress: the pure parts of JobPress's THE LINE seam (LineHooks), on plain values with no Roblox API, so the offline test
-- drives them (tests/linepress.luau). ModuleScript at ServerScriptService.DalbitWork.LinePress.
--
--   LinePress.holdStep(offers, offerVerb, offerId, stepVerb, inReach) -> string?   the step a hold-begin press names: the
--                        offer with that id and verb is a Step offer, names its step and is in reach; nil otherwise
--   LinePress.stamp(player, ticketId, payload, key)   the dish's mark (LineHooks.finished) written on the ticket's payload
--                        under key, when a handler gives one and the payload is a table
-- Types: StepOffer.
local LineHooks = require("./LineHooks")

export type StepOffer = { id: string, verb: string, step: string?, at: Vector3?, [string]: any }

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

function LinePress.stamp(player: Player, ticketId: number, payload: unknown, key: string)
	local mark = LineHooks.finished(player, ticketId)
	if mark ~= nil and type(payload) == "table" then
		(payload :: { [string]: unknown })[key] = mark
	end
end

return LinePress
