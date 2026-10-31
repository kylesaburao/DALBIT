# 6b food loop: the design interview (2026-10-31)

The user's interview with the design session `design1`, reported to the director
(`k-bbq-roblox-93`) the same day. Quotes are the user's own words; otherwise the decision is
the option the user picked. "rec" and "against rec" refer to design1's recommendation. This is
the source for the 6b briefs; builders file these in DECISIONS at their record step.

## Decisions

1. Loop scope: everyone runs the full loop; NPC parties order, wait for trays, grill and eat
   too. The user: "Everyone runs it, players get priority in ordering and service". Against rec
   (a real loop for players, a visible one for NPCs).
2. Grilling: readable flip timing; each piece goes raw, browning, done, burnt, visible on the
   meat; flip to brown both sides; too long chars and smokes. A burnt piece is still edible, no
   penalty. Rec.
3. Ordering at grill tables: a 3D tablet on each table with a prompt that opens a MENU panel in
   the lift-HUD language (one panel at a time, upper case). Servers' tablet visits stay as a
   visual. Rec.
4. Menu size: full, about 30 items. Against rec (compact, about 16).
5. Who grills: diners, players and NPCs alike; a passing server or grill cook sometimes stops to
   flip or cut; a player can keep grilling regardless. Rec.
6. Shared grill: anyone places, flips or takes any piece; a taken piece goes on the taker's
   plate. Rec.
7. Table decor: the existing 15-part setting stays at empty tables; a live setting replaces it
   while a party is seated (plates that fill and empty, refillable banchan, glasses) and is put
   back when the table clears. Rec.
8. Eating: hold, then click to bite; take food with chopsticks from your plate or the grill, or
   pick up a glass; each click plays the uploaded Eat or Drink animation; food empties in
   visible stages; you can walk around holding a drink. Rec.
9. Pouring and toast: holding a bottle, pour into another diner's glass (NPCs pour for each
   other too); anyone with a glass starts a group toast and everyone at the table with a glass
   joins on cue with a shared clink. Testable with a scripted second diner in Play. Rec.
10. Staff in 6b: NPC staff only (cooks, the pass, servers on the ticket rail); each step (cook a
    ticket, plate it, carry a tray) is a job 6c's clocked-in player can take. The 6b gate is
    tested with NPC staff, replacing the roadmap's "NPC and player staff". Rec.
11. Lower-floor trays: a real service-lift ride; a runner loads trays at the kitchen, the car
    rides down, a lower server unloads and serves. Rec.
12. Reach: everywhere with a seat can order. Against rec (all grills, drinks only at the bars).
13. Pacing: drinks and banchan fast, meat sets in about 1-2 min through the real kitchen and
    servers. Soft cap: a few open orders per table, more queue on the rail with no refusal;
    players jump ahead of NPCs. Rec.
14. Extras, all four in 6b (a multi-select, no rec): the grate swap when charred; bussing, and
    NPC parties asking for the check on the tablet before leaving (food still free); scissors
    cutting and ssam (lettuce wrap) as an eat action; a kitchen you can watch (tickets print on
    the rail, cooks plate visible food, plates wait under the pass heat lamps).
15. Reach extends to the Sky Garden at 181: servers ride the lifts up. Against rec (Moonlight
    only).
16. Seats without a table tablet (lounges, bar stools, club, UMBRA): order at a bar counter
    tablet. Against rec (a MENU disc on the right edge while seated).
17. NPC grilling: mostly well, sometimes a burn (a puff of smoke, a laugh gesture, staff may
    swap the grate). Rec.
18. Sky Garden ordering point: a tablet at the jeongja tea table; nothing new built in the
    garden. Rec.
19. Bar-counter orders are brought to your seat; drinks by the bartender, food by the kitchen.
    Rec.
20. Phase split: two parts (below). Rec.
21. Menu shape: "Premium 2100 twist": a Seoul BBQ base plus Moonlight's own items (hanwoo
    omakase sets, a "moon" signature cut, a house cocktail or two, a black-sesame moon
    dessert). Against rec (a balanced Seoul BBQ list).
22. A drink stays in hand while dancing in ECLIPSE; a sip briefly interrupts the move. Rec.
23. Food models are detailed and built from parts and built-in materials: marbled meat in
    layered parts that change colour as they cook, bubbling stew in an earthenware pot, a
    sweating soju bottle. Rec (detail over low poly).

## Open questions (builders propose, the user approves)

a. The exact list of about 30 items and the signature items' names (21). No middle dot in
   any item name.
b. Answered (the user to the director, 2026-10-31, rec): the communal trench works as decision
   6: "Anyone, any piece".
c. Which bar counters take order tablets (glass bar, UMBRA, ECLIPSE service bar, any
   hall-lounge point), and which bar serves the hall lounge and the terrace garden seats.
d. How the menu filters by place: no raw meat where there is no grill; what the jeongja and the
   bars offer.
e. Answered (the user to the director, 2026-10-31, rec): the group toast reuses the emote
   wheel's Toast animation, with its own group action and clink.
f. New animations beyond 6a's (Eat, Drink, Toast, Pour, Grill, CarryTray, Tablet): probably a
   tongs flip, a scissors cut and a ssam wrap, through the user's Rojo upload flow.
g. NPC load: 47 customers ordering against the kitchen and servers at the soft cap; check the
   rail drains, without proxy metrics driving the design.
h. The Sky Garden delivery route: servers on passenger lifts (6a-28's lift interface).

The user (2026-10-31): the remaining questions go back to design1 for a further interview
rather than to the builders; the 6b1 brief waits (the user: "Wait", until the HWA booths
and decor are done).

## Phase split (decision 20)

- **6b1, the core loop at grill tables** (main floor, sobans, terrace, lower HWA tables,
  private rooms) for players and NPCs: tablet and menu panel, ticket rail and visible kitchen,
  trays, the service-lift ride, grilling (flip timing, burns, staff help, NPC burns), the live
  setting, eating by hold and click, pouring, the group toast, banchan refills, player priority
  and the soft cap, and 6c job hooks.
- **6b2, the reach and extras**: bar-counter tablets with seat delivery (bars, UMBRA, ECLIPSE
  with drink-in-hand dancing, lounges), the Sky Garden jeongja with lift delivery, the communal
  trench, scissors and ssam, the grate swap, bussing and the check.
- Gate for both: an automatable Play run with NPC staff and a scripted second diner for the
  toast. The user does no manual tests.
