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
--   FoodFollow.endsChecked(checked, key, seatKey)   an unreordered CHECK lasts until the diner leaves the visit
--   FoodFollow.holdFor(fromIsPlace, open, grace, hold) -> number   seconds the meal at a table lasts after the player
--       last sat there: a grill's their place's hold (`hold`, Kit.Food.Place.Hold); a tablet place's `grace`
--       (Kit.Food.Table.SittingGrace), or `hold` while orders are open there (`open` above 0), so the walk to the next
--       table keeps them, as a place's hold keeps a grill's
--   FoodFollow.notices(moved, failed, stayed, R) -> { string }   the reasons to tell the player after a follow, in
--       order (R: FoodNotice.REASON): NotFollowed when a ticket that should have moved did not, FoodStays when a ticket
--       or a part of one (not a drink) stays at fromKey, Followed when any moved; none for none
-- A grill meal and a tab (bug 1, the user's decision B, 2026-11-01: "the grill place's open orders stay at the grill and
-- are served there as if the player never left; the cart or bar order is a separate small tab; the MENU shows the table
-- you're at. Nothing is dropped."). While a player's grill place holds, sitting at a tablet place opens a tab there
-- beside the grill meal instead of ending it; FoodMeals asks these each pass:
--   FoodFollow.tableAt(seatKey, seatIsPlace, placeKey, standing?) -> string?   the table the player is at: seated at a grill, their
--       place's table (placeKey) when they have one, else the seat's; at a tablet place (seatIsPlace) its own key; the selected in-reach tablet
--       when standing, otherwise nil
--   FoodFollow.plan(p: PlanIn) -> Plan   which of the player's records is the table they are at, and what happens to
--       the tab first. PlanIn: { at, atIsPlace, placeKey, mealKey, mealIsPlace, hasTab } (at: tableAt's; mealKey the
--       meal's table or nil). Plan: { slot, promote, tabReturns }:
--       slot SLOT.Tab when they sit at a tablet place while their grill meal's place holds (placeKey == mealKey): the
--         tab is the table they are at (its orders go to the MENU) and the grill meal waits on its hold, tickets kept;
--         else SLOT.Meal, the one-meal rule above
--       promote: a tab with no meal beside it (the meal ended on its hold) or with the player seated at another table
--         than the meal's (its place released or gone): the meal ends as before and the tab becomes the meal
--       tabReturns: a tab while the player sits at the meal's table: it follows them there (follows) and joins the
--         meal (FoodState.fold), else it waits on its own hold (holdFor)
--   FoodFollow.SLOT                 the slot names: Meal, Tab
-- Types: Slot, PlanIn, Plan.
local FoodFollow = {}

export type Slot = "Meal" | "Tab"
export type PlanIn = {
	at: string?,
	atIsPlace: boolean,
	placeKey: string?,
	mealKey: string?,
	mealIsPlace: boolean,
	hasTab: boolean,
}
export type Plan = { slot: Slot, promote: boolean, tabReturns: boolean }

FoodFollow.SLOT = table.freeze({ Meal = "Meal" :: Slot, Tab = "Tab" :: Slot })

function FoodFollow.follows(fromKey: string, toKey: string, fromIsPlace: boolean, open: number): boolean
	return fromKey ~= toKey and fromIsPlace and open > 0
end

function FoodFollow.endsChecked(checked: boolean, key: string, seatKey: string?): boolean
	return checked and key ~= seatKey
end

function FoodFollow.holdFor(fromIsPlace: boolean, open: number, grace: number, hold: number): number
	return if fromIsPlace and open <= 0 then grace else hold
end

function FoodFollow.tableAt(seatKey: string?, seatIsPlace: boolean, placeKey: string?, standing: string?): string?
	if seatKey ~= nil and not seatIsPlace and placeKey ~= nil then
		return placeKey
	end
	return if seatKey ~= nil then seatKey else standing
end

function FoodFollow.plan(p: PlanIn): Plan
	local held = p.mealKey ~= nil and not p.mealIsPlace and p.placeKey == p.mealKey
	if p.at ~= nil and p.atIsPlace and held then
		return { slot = FoodFollow.SLOT.Tab, promote = false, tabReturns = false }
	end
	local promote = p.hasTab and (p.mealKey == nil or (p.at ~= nil and p.at ~= p.mealKey))
	return { slot = FoodFollow.SLOT.Meal, promote = promote, tabReturns = p.hasTab and not promote and p.at ~= nil }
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
