--!strict
-- When the TAKE THE DECKS prompt's pending look starts and ends (pure; MixLineHud's decision, brief 86 item 6).
-- A press while the player's action is Take starts it, remembering what the player's line state was; it ends when the
-- role landed (the action left Take), the call was taken back (a new CalledEndsAt), a refusal came (a new notice), the server
-- answered a press it dropped (a new answered count) or the
-- offer is over (the server time reached CalledEndsAt).
-- API:
--   MixPendRules.begin(mine, take, pending) -> Held?   the snapshot to hold after a press, nil when the action is not
--                                                `take` (MixLineNames.Action.Take) or a press is already waiting (`pending`)
--   MixPendRules.ended(held, mine, now) -> boolean   whether the wait is over
--   MixPendRules.endsAt(held) -> number?         the server time the offer ends, to wake a check at
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixPendRules. Mirror of studio/player/client/MixPendRules.luau in the
-- project folder.
local MixPendRules = {}

-- the fields of MixLineView.Mine this reads
export type Line = { action: string, calledEndsAt: number?, notice: string?, answered: number? }
export type Held = { action: string, calledEndsAt: number?, notice: string?, answered: number? }

function MixPendRules.begin(mine: Line, take: string, pending: boolean): Held?
	if pending or mine.action ~= take then
		return nil
	end
	return { action = mine.action, calledEndsAt = mine.calledEndsAt, notice = mine.notice, answered = mine.answered }
end

function MixPendRules.ended(held: Held, mine: Line, now: number): boolean
	if mine.action ~= held.action or mine.calledEndsAt ~= held.calledEndsAt then
		return true
	end
	-- the server counts every press it handles, so a press it dropped is still answered
	if mine.answered ~= held.answered then
		return true
	end
	-- a notice cleared again is no answer; a new one is the refusal
	if mine.notice ~= nil and mine.notice ~= held.notice then
		return true
	end
	return held.calledEndsAt ~= nil and now >= held.calledEndsAt
end

function MixPendRules.endsAt(held: Held): number?
	return held.calledEndsAt
end

return table.freeze(MixPendRules)
