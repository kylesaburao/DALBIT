# b3: ordering and tables

b3's durable state (docs/builders/README.md). The earlier b3 (player features and sound) is in git history at
1a32c7b6; that area is b2's this session.

- **Test place:** TestPlace3 (placeId 115358272845375, Rojo port 34875), served from the director-owned checkout
  `../k-bbq-roblox-testplace3`. Only the director moves it.
- **Written:** 2026-11-01, at the end of this session's step 1. TestPlace3 is at df0bcf51.

## The area (this session, 2026-11-01)
Ordering and tables: the Menu and order path (MenuServer, MenuRules, FoodHooks, FoodMeals' caps), gifts, CHECK and the
bill, tables and places (Tables, Setting, SettingSpots, PlaceRules), SWITCH (FoodMoves) and its kitchen batches
(studio/npc/Kitchen). b1 owns food (the hand, eating, the grill, the bottle tools, staff jobs); b2 owns MOON and
profile, rate limits, player, sound, club, lifts, sky and the gate tools.

## Step 1: the user's review picks in this area (done, 2026-11-01)
From docs/reviews/2026-11-01-external-review/PICKS.md, answers recorded there. No file under studio/ or plans/ had changed
since the review's read (9b0b363f), so all held. Each fix has an offline test that failed before it; each candidate ran
the full suite and the gate once.

| Finding | On main | What |
|---|---|---|
| F4-03 | 3164bef2 (b3-rv-batch) | Kitchen.rekey gives a moved ticket its own batch; drop lowers open per ticket; update tolerates a gone batch |
| F1-09, F1-08, F1-02 | 795c82a0 (b3-rv-orders) | an order on a checked meal reopens it; Setting.ordered only after the kitchen takes it; a standing member orders to their place's seat, a lead with no place to the led table's first free seat; a held place counts as a diner; at most Kit.Food.Menu.GiftMaxOpen (4) unfinished gifts per table (TOO MANY GIFTS THERE); gifts leave TABLE FULL's count |
| F1-01, F1-05, F1-22 | df0bcf51 (b3-rv-switch) | SettingSpots.move moves the four hand spots on SWITCH; PlaceRules.claim skips another diner's held seat, PlaceRules.placeSeatOf routes plateOf, the SOMEONE'S PLACE note (Kit.Food.Place.TakenText via the Player's PlaceTakenMat attributes); FoodGrill.takerSeat skips seats with no plate (b1 agreed); the SWITCH remote: PlaceRules.admit, Limiter at Kit.Food.Place.SwitchGap, and the offer check |

Play (TestPlace3 at df0bcf51, one Sonnet playtest): SWITCH in a table and across tables moves the four spots, the
limiter refuses a second SWITCH within the gap, re-order after CHECK reopens, the fifth gift is refused TooManyGifts. The
held-seat note was not run (it needs a second Player); it is covered by offline tests and read in code only.
Downward rebaseline: PlaceRules strict, its StyLua hunks 1 to 0.

## Open items
- Setting.luau is about 1,816 lines, over the 1,000-line split threshold.
- A grill piece a placeless player takes while on another diner's held seat is not laid (FoodGrill.onPlate warns);
  refusing that take would be better.
- Left as is (director): a placeless diner still on the seat when the hold ends inherits the laid place; NPC parties
  may take a held table once the player is past PlayerNear (b1's designed rule).
