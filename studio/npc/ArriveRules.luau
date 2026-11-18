--!strict
-- The arrival's deadline (pure Luau over plain values; studio/npc/tests/arriverules.luau): a party in Arrive is dropped
-- only when the stage it is in overruns that stage's own limit, so a slow lift never eats into the greeting walk.
-- The lift stage runs from the party's start (since) until its guests are out and the doors open (entered); the walk
-- stage runs from then (enteredAt) to the host desk. A party the sky car took has no lift stage and one limit for the
-- whole of Arrive (whole), counted from since.
--   ArriveRules.Stage                                  -- the names overrun returns: Lift, Walk, Whole
--   ArriveRules.overrun(since, enteredAt, now, limits, whole?) -- the stage that overran, or nil. limits =
--                                                      -- { Lift, Walk } (seconds, Kit.Npc.ArriveLiftLimit and
--                                                      -- ArriveWalkLimit); enteredAt nil while the party is still in the
--                                                      -- lift stage; whole (p.arriveLimit) replaces both stages
-- Mirror of studio/npc/ArriveRules.luau in the project folder.

export type Limits = { Lift: number, Walk: number }

local Stage = table.freeze({ Lift = "Lift", Walk = "Walk", Whole = "Whole" })

local ArriveRules = {}
ArriveRules.Stage = Stage

function ArriveRules.overrun(since: number, enteredAt: number?, now: number, limits: Limits, whole: number?): string?
	if whole ~= nil then
		return if now - since >= whole then Stage.Whole else nil
	end
	if enteredAt == nil then
		return if now - since >= limits.Lift then Stage.Lift else nil
	end
	return if now - enteredAt >= limits.Walk then Stage.Walk else nil
end

return ArriveRules
