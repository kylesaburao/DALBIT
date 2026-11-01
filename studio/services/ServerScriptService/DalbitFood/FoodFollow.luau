--!strict
-- A diner's orders following them from a tablet place (bug triage 2026-10-31, bug 1, the user: "Follow + no silent
-- refusals"). A tablet place (the cart, the bars, the jeongja: Tables' places, no setting) holds no Setting place, so
-- Setting.onMoved never fires for it; this is the same move's rule for that case. When a player whose meal is at a
-- tablet place sits at another table (a grill's or another tablet place's) with orders still open there, the meal goes
-- with them as a SWITCH (brief 22 item 38): their own drinks' tickets follow (FoodRules.ticketMove, FoodBus.move), the
-- MENU panel follows (MenuServer.follow), and the player is told what followed and what stayed (FoodNotice). Pure, no
-- requires: FoodMeals asks follows, FoodMoves does the move and asks notices.
--
--   FoodFollow.follows(fromKey, toKey, fromIsPlace, open) -> boolean   whether the meal at fromKey follows the player
--       to toKey: another key, fromKey a tablet place (fromIsPlace), and `open` (the player's open items there, sent,
--       cooking or on its way) above 0. Otherwise the meal at fromKey ends as usual
--   FoodFollow.holdFor(fromIsPlace, open, grace, hold) -> number   seconds the meal at a table lasts after the player
--       last sat there: a grill's their place's hold (`hold`, Kit.Food.Place.Hold); a tablet place's `grace`
--       (Kit.Food.Table.SittingGrace), or `hold` while orders are open there (`open` above 0), so the walk to the next
--       table keeps them, as a place's hold keeps a grill's
--   FoodFollow.notices(moved, failed, stayed, R) -> { string }   the reasons to tell the player after a follow, in
--       order (R: FoodNotice.REASON): NotFollowed when a ticket that should have moved did not, FoodStays when a ticket
--       or a part of one (not a drink) stays at fromKey, Followed when any moved; none for none
local FoodFollow = {}

function FoodFollow.follows(fromKey: string, toKey: string, fromIsPlace: boolean, open: number): boolean
	return fromKey ~= toKey and fromIsPlace and open > 0
end

function FoodFollow.holdFor(fromIsPlace: boolean, open: number, grace: number, hold: number): number
	return if fromIsPlace and open <= 0 then grace else hold
end

function FoodFollow.notices(
	moved: number,
	failed: number,
	stayed: number,
	R: { NotFollowed: string, FoodStays: string, Followed: string }
): { string }
	local out = {}
	if failed > 0 then
		table.insert(out, R.NotFollowed)
	end
	if stayed > 0 then
		table.insert(out, R.FoodStays)
	end
	if moved > 0 then
		table.insert(out, R.Followed)
	end
	return out
end

return table.freeze(FoodFollow)
