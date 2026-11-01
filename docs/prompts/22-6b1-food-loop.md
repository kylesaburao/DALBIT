# 22: 6b1, the food loop at grill tables

Phase 6b1 of docs/ROADMAP.md. The design is the user's interview with design1
(`docs/detail-notes/6b-design.md`, decisions 1-23 and the answered open questions). Builder:
builder2. Directed by `k-bbq-roblox-93`.

The user, 2026-10-31: start the groundwork now on the decisions already made ("Start
groundwork now", rec), so the food work runs the moment design1's further interview ends.
This brief is in two stages; stage B's items are added here from design1's addendum.

```text
You are builder2 (director: k-bbq-roblox-93). Peers: builder1, builder3; design1 is the
user's design session (don't message it; questions go to the director).

Read first: docs/HANDOFF.md, docs/BUILDER.md, docs/ops/rules.md (Screen UI included),
docs/detail-notes/6b-design.md in full, then Workspace.README in full (grill tables, terrace
grills, private rooms, the kitchen, the service lift, NPCs, seats, the HUD). Also DECISIONS 6a
(NPC customers and staff, the uploaded animations) and the HUD's HudText rules.
Precondition: main clean at or after the commit adding this brief, after brief 19 item 17.

Stage A: groundwork now (offline and TestPlace2 only; NO MOONLIGHT writes)
Use only decisions already made (6b-design.md 1-23, b and e). Don't guess at the menu list,
the bar tablets, the place filters, new animations, the Sky Garden route or the panel's
final wording: those come with stage B.
A1. Grilling (decisions 2, 5, 6, 17): a server-authoritative grill model per grill: pieces
    with per-side doneness (raw, browning, done, burnt) visible on the meat, flips, charring
    and smoke, anyone places, flips or takes any piece (a taken piece goes on the taker's
    plate), staff help flips, NPC diners grill mostly well with occasional burns. Timings as
    named Kit constants. Offline tests for the state machine.
A2. Food models (decision 23): part-built, detailed, built-in materials only: marbled meat in
    layered parts that change colour as they cook, an earthenware stew pot with a bubbling
    surface, a sweating soju bottle, a glass, plates and banchan dishes that empty in
    visible stages (decision 8). Prototype in TestPlace2 with a few captures to the director.
A3. Kitchen and service (decisions 10, 11, 13): tickets print on the rail, cooks and the pass
    as NPC jobs, each step (cook a ticket, plate it, carry a tray) a job a 6c player can take
    later; the soft cap (a few open orders per table, more queue, no refusal) with players
    ahead of NPCs; drinks and banchan fast, meat sets in about 1-2 min; lower-floor trays by a
    real service-lift ride (runner loads, car rides down, a lower server serves). Build the
    job system and tests against 6a's NPC staff code; place nothing in MOONLIGHT yet.
A4. The tablet and MENU panel shell (decision 3): a 3D tablet per grill table with a prompt
    that opens a MENU panel in the lift-HUD language (HudText, one panel open at a time,
    upper case), driven by a menu data module whose items are placeholders until stage B.
A5. The live table setting (decision 7): swap the 15-part empty setting for a live one while
    a party is seated and put it back when the table clears.
A6. Eating, pouring and the toast (decisions 8, 9, e): hold then click to bite or sip with
    6a's uploaded Eat and Drink; pouring into another diner's glass; the group toast reuses
    the emote wheel's Toast with its own group action and a shared clink. Testable with a
    scripted second diner in Play (the user does no manual tests).
Report stage A to the director when it's done or when you'd otherwise have to guess.

Stage B: design1's addendum (6b-design.md decisions 24-46), 6b1's share
B1. The working service lift on 150 and 151 (26, 28): unlock and open ServiceLiftDoor (its
    lock class changes; record it), a small stainless service car, the passenger lifts'
    stationary ride and teleport (README §22: no shaft), call panels like the passenger lifts,
    anyone may ride; runners load trays on 151, lower servers unload on 150. The car's look,
    footprint and doors are settled (6b-design.md 60-61: a stainless freight car in SVC_LIFT,
    doors SVC_DOOR_MAIN west and SVC_DOOR_LOWER north, panel keys 150 and 151 now, 181 in 6b2);
    send a capture to the director before the MOONLIGHT build.
B2. The full menu (31-33, 36 STAGE CORN DOGS and LIGHTSTICK SODA included) as the menu data
    module, with the place filter (30) for the grill tables and the communal trench (6b1's
    places); propose a glyph per item and the K-pop items' category (design1 suggests
    SIGNATURE) to the director. Romanized name over an English line. No middle dot.
B3. The MENU panel (38), the table tablet (39), trays and ceramics (40), the check (41), the
    grill timings (42, as Kit constants), the live setting (43), the peak feel (45: lively, not
    frantic; a player's ticket visibly jumps the rail; no metrics driving it).
B4. Animations (44), 6b1's sets: core grill (tongs place, tongs flip, scissors cut, ssam wrap,
    chopsticks pick), service (tray set-down, plate clear, grate swap, check presentation, the
    two-handed pour, lift load and unload), reaction (burn laugh, fan the smoke, first-bite nod;
    the glass-while-dancing override waits for 6b2). Keyframed by Claude as .rbxmx to
    studio/anim/out in a subfolder the user names (ask the director); the user uploads.
B5. Alcohol stays real drinks (35); the user handles the maturity label.
Then the MOONLIGHT build at the grill tables (main floor, sobans, terrace, lower HWA tables,
private rooms, the communal trench) after the director releases MOONLIGHT (builder3's booths
and builder1's decor first). 6b2 (the 181 stop, the cart, the bar tablets, the champagne tower,
drink-in-hand dancing, UNBROKEN) is a later brief.

Rules
- Work in your worktree. Rojo is the director's and no place may be disconnected
  (docs/ops/rojo.md): try code in TestPlace2 by writing sources through MCP; never ask for a
  checkout move.
- Keep it fun, no player restrictions. Detail over low poly. No middle dot in any game text.
  Palette, Finish and Lighting changes need the user's yes through the director.
- Lean: offline tests, one Play run per stage with a scripted second diner and NPC staff,
  few captures (paths to the director), F9 clean, part cap. No FPS checks. Stop a simulation
  once it has answered its question.
- Record in DECISIONS (source: 6b-design.md and this brief), README current, commit, merge,
  push, report (docs/ops/merge-and-record.md, "The report").

Answers to builder2's stage A points (2026-10-31)
1. Merge policy (the director's call, rec): stage A stays on branch b2-food, pushed, not merged,
   until the director releases MOONLIGHT.
2. The empty setting (the director's call, rec): today's spreadSetting / pairSetting is "the
   empty setting": hidden (never destroyed) while a party sits, the number plate kept, put
   back when the table clears.
3. Cooked-meat colours (the user, against rec of mixing existing entries: "New Palette
   entries"): add food colours to the Palette (the user's yes to change the frozen Palette for
   this): raw, browning, done and burnt tones per meat class, as Palette entries with Finish
   or Kit.Food names reading them; record them in DECISIONS with the source.
4. The lower tray before B1 (the director's call, rec): a Carry job with a ride step behind a
   lift interface, timed like the passenger lifts' stationary ride, ending at today's
   ServiceLift pickup; B1 swaps in the car.
5. Grill timings (the director's call, rec): decision 42's values as Kit constants now, cook
   rates by class; flips play 6a's Grill animation until B4's tongs animations exist.
6. The communal trench stays out of stage A; it is part of 6b1's stage B build.

Expediting 6b (the user, 2026-10-31: "Split 6b1 three ways", "Animations first, in one batch",
both rec; 6b2 goes to design1 in brief 23)
7. Owners within 6b1. builder2 owns the core loop and integration (grill A1, kitchen A3, menu
   and panel A4 and B2-B3's panel, eating, pouring and the toast A6, the merge to main) and is
   the interface owner other builders build against.
   - builder3, after brief 20's booths: B1 (the working service lift and car on 150 and 151,
     decisions 26, 28, 60, 61, the lock change, call panels, with the car built to take 6b2's
     181 stop) and the communal trench's grill and setting.
   - builder1, after brief 21's decor: A5 and B3's live table setting (43), built from
     builder2's FoodModels pieces. The trays, ceramics and table tablet (39, 40) stay with
     builder2, whose A2 slice already builds them.
   (The user, 2026-10-31: design1 stays a design session; builder4 builds 6b2, brief 23.)
   - builder2 says which of these its running slices already cover; those stay with it.
8. Animations first: builder2 dispatches one subagent now to keyframe every 6b1 animation in
   decision 44 (core grill, service, reaction except the dancing override) as .rbxmx in
   studio/anim/out/Food (the user named the folder), merged to main as soon as they pass their
   offline import check, so the user uploads them in one pass early. 6b2's go in
   studio/anim/out/Celeb (brief 23).

9. Food detail (the user, 2026-10-31, on the A2 captures: "Increase the detail"; the
   director's specifics): every food model gets more parts and shape:
   - meat: irregular cut outlines (not rectangles), a fat cap and layered fat seams on pork
     belly, finer marbling flecks on beef, edges that curl as it cooks, grill-bar sear marks on
     the cooked side, a glossy glaze on marinated cuts (galbi, bulgogi, MOONRISE CUT);
   - banchan: real pieces (kimchi leaves and stems, bean-sprout strands, spinach with sesame,
     radish cubes, fish cake strips, a potato salad mound), not flat discs;
   - stew: tofu cubes, zucchini half-moons, scallion rings, a chili-oil sheen and a rim of
     bubbles in the ttukbaegi, steam;
   - drinks: the soju bottle with a cap, a label band and shoulders; the beer with a foam head
     and condensation; glasses with a visible rim and base;
   - plates, tray and tablet: rim profiles, the tray's walnut grain strips and brass corners.
   Keep within the part cap (sum the per-table cost and report it). Recapture after the fixes.
10. Lower-floor capacity (the user, 2026-10-31, rec: "Two trays a trip"): a server carries
   up to two trays a trip when both go to tables in the same area; no new NPCs.
11. Player priority (the director's call, keeping decisions 13 and 45): players' tickets always
   go ahead of NPCs' (the visible jump holds); no PlayerLead softening. Starvation is handled by
   item 10's capacity. Stop the evening simulation once item 10 is checked: it has answered its
   question.
12. A fourth lower-floor server (the user, 2026-10-31: "Add in the fourth lower-floor server",
   after the full-load check left 6 of 217 NPC parties without food at 40 player tables): add a
   fourth lower server to the staff roster (6a's look and uniform rules, the outfit look-check),
   alongside item 10's two trays a trip. One check at full load that no NPC party hits the Wait
   fallback, then stop.
```
13. 6c hooks (agreed by builder2 and builder5, within 6c-design 28; the director accepts the small
    scope addition):
    - Table flair: Setting.equip(player, slots) and Setting.flairBuilder(slot, fn); builder1 builds them in A5.
    - Gift orders: builder2 owns the menu's SEND chip, the ticket and the FROM <NAME> card, in the B3
      panel pass. 6c owns the rule through FoodBus.setGiftRule; gifts stay off until the rule is
      registered, and a GiftDelivered event goes to 6c.
14. Food part budget (the user, 2026-10-31, against the director's rec of client-side detail: "Keep
    detail, accept risk"): food keeps builder2's detail pass, with a fully set 6-top at about
    1,750 parts, built the same everywhere. A full house may pass the 250,000 part cap; the user
    accepts that risk. builder2's fixes still go ahead (spinach, bean sprouts, sear stripes, the
    empty banchan dish, the thin cut). Report the measured peak part count at a full house in the Play run.
15. A5's table centre (the user, as builder1 recommended): every grill table gets the same centre,
    with 6 banchan, the tongs and scissors on a rest, and the lettuce basket. The per-seat pieces
    scale with the seats. builder1 checks the fit at every table type, the 2-top included. The
    communal counter gets a place per stool and 3 banchan per 2 stools.
16. Duplicate Seats (a bug, assigned to builder1 by the director for its MOONLIGHT turn): four grill
    tables have two Seats at nearly the same spot and count 7 seats: GrillTable_208.5_39,
    GrillTable_40_229 and two more 11.8 x 1.3 tops. Find the code that places them, fix it, and
    rebuild only those zones. Report the cause.
17. B1's service lift doors (the user, as builder3 recommended): the freight-style doors that
    rise into the head stay. builder3 also fixes its minor open items before its turn: an offline
    test for LiftClient; the B2B DJ spawn at (52, 167), which a rider can see from the open car at 150
    (hide or move it out of sight); and the 0.8 x 8 reveal outside 150's leaves (close it, per the
    joints rule).
18. The 150 service door's casing (the user, as recommended): 150 gets the same door casing as 151,
    built with B1 in builder3's turn 3, through the joints rule. The same goes for 181's door, which builder4 adds in 6b2.
19. B2 menu data (the user, 2026-10-31, on builder2's proposal):
    - Icons: one drawn shape per item, as proposed (grate, board, plate, pot, glass, bottle, coupe,
      lightstick, scoop, and the crescent for the house signatures and STAGE CORN DOGS).
    - SIGNATURE lists the eight house showpieces as well as the two UNBROKEN items, and each stays in its own
      category too.
    - Places as proposed: grill tables and the trench get everything except the venue-only items.
      GlassBar, Umbra and the Cart get drinks, plates, stews, desserts and corn dogs. Eclipse gets
      drinks only. The Jeongja gets drinks, desserts and the PINE CLOUD TEA SET. The champagne tower
      is ECLIPSE only; UMBRA OLD FASHIONED and the four AFTER DARK drinks are UMBRA only.
    - REFILL BANCHAN is a menu item (the user, against the rec of a panel button): free, listed
      first in its category, orderable only where banchan are laid (grill tables and the trench).
      Ordering it runs the same refill job.
    - GYERAN-JJIM comes in the ttukbaegi pot (Stew).
20. The grill well (the user, 2026-10-31; capture docs/detail-captures/22-grill-ember-zfight.png: "z-fighting in
    the grill red section, with I assume a black piece underneath. It was there before but I would
    like it to be fixed. I would also like the red to be glowing"):
    - Z-fighting: the red bed under the grate fights a dark part on the same plane. Find both parts.
      They may be the Building's grill (Furniture) and a runtime DalbitGrill part, or two Building
      parts. Fix it at the owner so only one face shows (a set-down, not a nudge), and add the case to
      the joints/coplanar gate if that gate missed it.
    - Glow (the user's yes to change the frozen Palette here): the ember bed glows a hot orange-red
      instead of a dull red. Kit.Palette.Ember (Neon) brightens to rgb(200, 72, 28), which is
      Ember's one source, so it also covers the trench and any other ember. Keep the existing
      EmberLight and its flicker. One close capture to the director, so the user can judge the glow;
      tune it only if they ask.
    Owner: builder2 finds the cause during its MOONLIGHT check. A script or runtime fix lands in its
    merge. A Building fix (Furniture.grill) rides on builder1's turn 4, which rebuilds the dining
    zones; zones builder1 doesn't rebuild get their own short turn.
    - Fire animation (the user: "I would also like a subtle fire animation"). On each client:
      (a) the ember bed's colour drifts slowly between Ember and a deeper ember tone, with a
      random phase per grill so tables don't pulse in sync; (b) a sparse ParticleEmitter of tiny
      ember sparks rising a short way from the bed, a few a second, fading out under the grate's
      top; (c) a faint flicker on the existing EmberLight, which is the AmbientFlicker tag. With no
      flames above the grate, it stays subtle. It runs only while a grill is lit (a party is seated
      or it is cooking) and only near the player. REDUCE MOTION holds it still. Values in Kit,
      which is also the source for the trench sections.
21. 2-top centre (the user, against the rec of petite banchan: "3 standard banchan"): the 12
    two-tops each get 3 standard banchan with the tool tray and the lettuce basket. Every other table
    type keeps item 15's full centre.
22. Table detail near the player (the user, 2026-10-31, after builder1 measured a live setting at
    about 930 parts per 6-top before food; a full house would be about 330,000 parts against the
    250,000 cap. "Full detail near you", as recommended). This replaces item 14's accepted risk:
    - The server holds each table's state (setting, food, grill pieces, held items) as data and
      lightweight server parts only where gameplay needs them: grill pieces, held items and
      anything other players must see move. It does not build the decorative detail.
    - Each client builds the full-detail setting and food for tables within DetailRadius (50
      studs) on its own floor, and a simplified version for farther tables in view: plate discs,
      one part per banchan dish, one slab per meat piece, no cutlery. It swaps as the player moves,
      with hysteresis so nothing pops back and forth at the edge.
    - The values (DetailRadius, the hysteresis, the simplified recipes) live in Kit, owned in one
      place.
    - Owners: builder2 owns the system (a client TableDetail module over FoodModels and the server
      state) and the food. builder1 fits A5's setting to it (a full recipe and a simple recipe per
      piece). Agree the interface first. Then measure the server's part count at a full house and
      one client's peak, and report both.
23. Grill capacity (the user, 2026-10-31: "Mix"): pieces get slightly smaller so that each grill
    holds about 4 on a Small, 8 on a Large and 6 on a trench section, flat with no stacking. The
    capacities come from the fitted spot grid, the one source, and update decision 42's numbers.
    Near clients keep the detailed pieces at the new scale.
24. The well plate (the user, as recommended: "Darken it"): the table's WellPlate under the brass
    rim changes from bright brushed metal to a dark charcoal steel (a Finish change, with the user's
    yes), so the rim and the ember read against a dark top. It's a Building finish, so it rides
    on builder1's turn 4 rebuild of the grill zones, with the Cabinet set-down from item 20.
25. Server grill pieces (the director's call on item 22): each grill piece is ONE server Part,
    the slab. It carries the grill state, the flips and the clicks, and every player sees it move.
    It is also the far recipe. Near clients build the detailed meat on it and hide the slab
    locally.
26. Rojo-safe moves (the director, 2026-10-31): item 22 moved FoodModels and SettingModels from
    ServerScriptService/DalbitFood to ReplicatedStorage/DalbitFood. The old paths stay as one-line
    stubs that require the ReplicatedStorage modules, so the change reaches MOONLIGHT and the test
    places add-only. The stubs are deleted at 6c1's merge, under the one Rojo restart the user
    already agreed to (brief 25 answer 2).
27. One seat per diner (the user, 2026-10-31, a bug: "the same player switching seats at the same
    table populates new setting/cutlery. Rule: if a player sits at a table and that table is
    assigned to them, they are assigned on that table & seat until their dining is over"). The
    first seat a player takes at a table is their place for that sitting. If they sit in another
    seat at the same table, no new place is laid and nothing moves: their plate, glass,
    utensils, dish and food stay at their first seat, still theirs, and the new seat's empty
    setting stays as it was. The assignment ends when their dining is over: they pay the CHECK,
    or their sitting ends because they have been away from the table for SittingGrace. Then the
    usual clear runs, and sitting again starts a new sitting. NPC diners follow the same rule.
    Builder: builder1 (Setting is A5's), scripts, with an offline test and a short TestPlace
    check (sit, switch seats, stand, sit at another table), ahead of brief 29.
28. Telling a diner their table and seat (the user, 2026-10-31, with item 27). Everything here is
    client-only, seen by that player alone, and follows the world-display spacing rule
    (rules.md).
    - Seat numbers: clockwise from the seat nearest the table's in-world number plate, so the
      number on screen matches something you can see.
    - Holding a player's place (changes item 27's end): a player's place holds until they pay
      the CHECK, leave the server, or have been away from the table for 3 minutes (a named Kit
      value). NPC parties keep SittingGrace.
    - First-sit label (the user: in-world, not a screen banner, which would overlap the server
      and event text). A small black-glass label with the lift displays' brass hairline frame and
      cool-white type, English only, one row: TABLE 12 | SEAT 3. It floats about 1.5 studs above
      the tabletop, over the near edge of the place in front of the player's chair, facing their
      camera, about 3 studs wide. It fades in when they sit, holds 3 s and fades out.
    - Switch-seat note: sitting in another chair at their own table shows the same label over the
      new chair's place, reading YOUR PLACE IS SEAT 3. At the same moment their real place's
      hairline brightens once. Their setting does not move (item 27), and there is no MOVE button.
    - Lit place: a thin cool-white hairline round the player's own place mat while they dine.
    - Way-back disc: while they are away mid-meal, a small black-glass disc with a brass rim and
      their seat number floats over their chair until the place is released.
    - Menu panel header: the title row keeps MENU on the left, with TABLE 12 | SEAT 3
      right-aligned on the same row while they dine.
    Builder: builder1, with item 27, scripts. Offline tests for the numbering and the hold; one
    TestPlace check with captures of the first-sit label, the switch note, the lit place and the
    way-back disc.
29. Confirming a seat switch (the user, 2026-10-31: "I don't want a proximity prompt. I want a HUD
    prompt to confirm a seat switch"). When a player sits in another free seat at their own table
    during their sitting (say seat 5, their place being seat 3), a small black-glass card shows at
    the bottom centre of the screen. It sits above the jump-button zone and clear of the
    top-centre server and event text and the right-edge discs. It reads SWITCH TO SEAT 5? with two
    buttons, SWITCH and KEEP SEAT 3, in the HUD rules' style and Kit.Display spacing.
    - SWITCH carries the player's whole place (setting, food, glass, held items' home) to seat 5,
      which becomes their seat number (item 28's labels and hairline follow).
    - KEEP SEAT 3 leaves the place where it is, and item 28's YOUR PLACE IS SEAT 3 note shows.
    - The card closes on a choice, or after 10 s (a named Kit value) as KEEP.
    No proximity prompt is added; brief 28's hidden Sit prompts stand. Builder: builder1, with
    items 27-28; the card in the TestPlace check's captures.
30. Order limits the menu shows (the user, 2026-10-31: "The menu UI should also clearly
    communicate the total limit per player, and for the table"; answer "Open-items caps"). On top
    of the per-order limits (Kit.Food.Menu MaxPerItem, MaxLines, MaxPerOrder), two open-items
    caps apply. An item counts while it is sent, cooking or on its way, and frees up once
    delivered.
    - Per player: up to 24 open items (a named Kit value, e.g. MaxOpenPerPlayer).
    - Per table: up to 24 open items per seated diner (MaxOpenPerDiner; 144 at a full 6-top).
    MenuRules holds the server to both, and the panel stops at the same numbers. The menu shows
    both counters on the order row, one line, in the HUD rules' style: YOU 6 / 24 and
    TABLE 18 / 144. A counter at its cap is lit, and the ORDER button says why it is held
    (e.g. TABLE FULL, WAIT FOR DELIVERY). Item counters show n / 10. Builder: builder2, scripts,
    after the 181 hooks; offline tests on MenuRules; one capture of the panel near a cap.
31. The order's middle status by kind (the user, 2026-10-31, a bug: the menu shows COOKING for
    drinks; answer "By kind"). Each MenuData item carries the word for its kitchen step:
    - drinks: POURING;
    - raw grill cuts, sets (grilled at the table), desserts and the banchan refill: PREPARING;
    - hot plates and stews: COOKING.
    SENT and ON ITS WAY stay as they are. An order with mixed kinds shows the word of its slowest
    item, the one the kitchen finishes last. The words live in Kit.Food.Menu next to States, with
    no literals in the panel. Builder: builder2, scripts, with item 30.
32. The table tablet's prompt only for its diners (the user, 2026-10-31, a bug: "a table tablet
    prompt should not appear if you are not assigned to that table"). A table's tablet prompt
    shows only to players whose place is at that table under items 27-28 (seated, or away but
    still holding their place), and to players brief 29's party seating has led there. Everyone
    else sees no prompt. It's hidden on the client the way brief 28 hides Sit prompts, and the
    server refuses a press from anyone not assigned. Gifting to other tables stays on the
    player's own menu (the SEND chip). Builder: builder1, with items 27-29, scripts; agree the
    tablet prompt's owner file with builder2.
33. Lower tables get numbers (the user, 2026-10-31: "Number them"). The lower floor's tables (HWA,
    the communal trench sections, the private rooms, the soban room) get digits on their number
    plates, continuing after the main floor's and terrace's highest number, so every seat label
    reads TABLE n | SEAT n. The order comes from the plan, not hand-picked. It's a Build change for
    builder1's next MOONLIGHT turn (with brief 30's), diffed against live.
34. The lit place is not permanent (the user, 2026-10-31, on a capture of a seated player with the
    white outline round their place: "this white rectangle outline shouldn't literally be there
    permanently. It looks like a bug"). This changes item 28's lit place. The outline shows only
    with the in-world labels: it fades in with the first-sit label, holds the same 3 s and fades
    out. It also shows on a seat switch with the YOUR PLACE IS SEAT n note, and on returning to
    the place after being away. It is never on while the player simply sits and dines. Fade times
    come from the label's Kit values.
35. The menu closes when you leave your seat (the user, 2026-10-31, a bug: "There's also no way to
    close the order menu if you jump out. The order menu should automatically close if a player
    jumps out of the seat"). MenuPanel closes as soon as the local player's Humanoid leaves its
    seat by jumping, standing or being unseated, at every order point (grill and trench tables,
    bar tablets, lounge seats, the cart). Reopening goes through the tablet or seat prompt as
    usual, and an unsent order basket is kept for that sitting. Builder: builder2, scripts, in
    the commit already in flight.
36. An empty table holds only the cutlery set (the user, 2026-10-31: "the default unseated table
    state of a table should not contain food like meat, or drinks. It should only have the base
    cutlery"; answer "Cutlery set only"). An unseated table shows, per place, its place mat, an
    empty plate, chopsticks and spoon on their rest, and an empty glass, plus the table's number
    plate and its unlit grill. There are no raw meat plates, soju or drink bottles, banchan or any
    other food or drink. Those come only with diners (A5's centre at a sitting) or orders. This
    covers every table kind (grill tables, trench sections, sobans, terrace grills, rooms) in the
    built empty settings, any 5c table dressing props, and TableDetail's far recipes. Builder:
    builder1: find every source, fix the scripts, and hold any Build part removal for its next
    MOONLIGHT turn (with item 33 and brief 30), diffed against live.
37. Answers on item 35 and brief 26 (the user, 2026-10-31, all as recommended): unsent menu
    picks are kept until the meal ends. On the lift displays, the small text stays as it is (it
    reads at the door; the directory board serves the lobby), and the arrow keeps its slot on a
    standing car so the row never shifts.
38. Moving your place: one rule for seats and tables, alone or in a party (the user, 2026-10-31, a
    bug: "seating at another table while player already has assignment seems to automatically
    clear their old table assignment. Expected: the same confirmation prompt should be shown for
    switching tables ... You need to consider if the player is seating with an existing party ...
    generalize"). This replaces builder1's rule that a seat at another table ends the first place,
    and extends item 29.
    - Any move asks. Sitting in another seat, at your own table or another, while you hold a place
      shows item 29's bottom-centre card. It reads SWITCH TO SEAT 2? at your own table, SWITCH TO
      TABLE 14, SEAT 2? at an empty table, and JOIN TABLE 14, SEAT 2? where others sit. KEEP names
      your current place, and the card closes after 10 s as KEEP.
    - Personal things always move with you: your place setting (plate, cutlery, glass), the drinks
      you ordered, and whatever is in your hand.
    - Shared things belong to the table: everything on the grill, banchan, platters, stews and
      other table food, and the table's open food orders. They stay while anyone is still seated
      there.
    - If your move leaves the old table with nobody seated, its shared things follow you, up to
      what the new grill and table fit, and the old table resets to its empty setting. Exception:
      shared things never move onto a table where others are seated. In that case they stay at
      the old table and clear as usual.
    - Joining a table where others sit brings your personal things only, and you count toward that
      table's TABLE counter from then on.
    - KEEP leaves your place where it is. Nothing is laid at the new seat, and the note reads YOUR
      PLACE IS TABLE 12, SEAT 3.
    Builder: builder1, scripts, with builder2 for moving orders and food entries.
39. Menu spacing answers (the user, 2026-10-31, on builder2's spacing audit, all as builder2
    recommended):
    - On a short phone screen (844x390), the category chips sit in one horizontally scrolling row,
      so 2-3 item rows show.
    - A long open order reads its first item plus +N MORE on one line.
    - The gift card reads FROM on one row and the name on the row below, each padded.
    - Every ProximityPrompt we own uses upper-case ActionText and ObjectText (MENU, TABLET, SIT,
      POUR), matching the HUD.
    - While a tablet note shows, the tablet's faint menu rows behind it hide.

40. **Item 36 answers (the user, 2026-10-31, after builder1's TestPlace preview captures b22-36):**
    (a) Every non-food item on an empty table stays: the rice bowl and water cup at each place, the 2
    empty shot glasses, the napkin and utensil boxes, the call button, the menu card and the 2-tops' bud
    vase. (b) When a diner sits, only their own place changes from the empty setting to their full
    place. The table centre (banchan, dipping dish, lettuce, tool rest) is laid when the first diner
    sits. Every other empty place keeps its empty setting (plate, utensils, bowl and cup) until someone
    sits there. The preview showed the opposite: the whole table's empty setting hid on the first sit.
    When a diner leaves and the table still has diners, their place returns to the empty setting.

41. **Standing after CHECK ends the visit (the user, 2026-10-31; found by builder2's TestPlace2 run).** A diner
    who presses CHECK and stays seated starts a new place (Setting.release, then Setting.seat). Today,
    when they then stand, that new place holds for Place.Hold with the checked meal still on the table.
    The rule: a place re-taken after a CHECK, with no order since, ends when the diner stands, with no
    hold. The table returns to its empty setting (item 40) at once. Once the diner orders again, the
    usual hold applies. Owner: builder1 (Setting), with builder2's food clear.

42. **Bug: servers don't visibly carry a tray (the user, 2026-10-31; DOCUMENT ONLY, not yet assigned).**
    "Servers don't appear to be walking with tray of food. I thought I had asked for this." The design
    has it: the Carry job (A1), the tray and ceramics (B3, item 40 of the design) and the tray set-down
    service animation. In play, servers walk to the table with no tray in hand. Expected: a server on a
    Carry walks from the pickup to the table holding the tray, with the order's dishes on it, sets it
    down, and walks back empty. The same applies to two trays a trip (item 10) and the lower floor's
    ride-along trays. Owner when assigned: builder2 (food and service).
43. **Feature: pick up and eat at the table (the user, 2026-10-31; DOCUMENT ONLY, not yet assigned).**
    "Currently, it looks like clicking on the table seems to randomly pick something to eat." This
    replaces the hold-then-click in A6 and design decision 8 with explicit picks.
    - Seated at a grill table, you click a single item to pick it up. Anything in reach of your seat
      counts: your own drink and plate, and the shared dishes near you (banchan, cooked meat on the
      grill, stew). Clicking the table itself picks nothing.
    - With an item in hand, clicking it again plays a bite or sip (6a's Eat or Drink), and it empties
      in visible steps. Clicking another item puts the first one back in its spot and picks the new one.
    - **Food** you're holding goes back to its spot on the table when you leave your seat.
    - **Drinks are exempt:** a drink you're holding stays in your hand when you stand, as today. You can
      walk around with it and dance with it in ECLIPSE (design decision 22).
    Owner when assigned: builder2 (Eat, FoodModels), with builder1 for the place's spots.
    Interview answers (the user, 2026-10-31):
    - Hint: an item in your reach glows faintly while the mouse is over it. On a phone a tap works,
      with no glow.
    - Everyone sees it: other players see the item in your hand, each bite or sip, and the dish
      emptying.
    - Empties go back to their spot on the table, and a server clears them on the next visit. A refill
      is ordered from the menu.
    - What comes into your hand from a shared dish (banchan, stew, grill meat): open, the user will
      discuss.
    The hand (the user, 2026-10-31, in their words): "the player has chopsticks in their hand, and their
    hand moves with the mouse. When they click on a piece of meat, the player picks up with their
    chopstick and is able to move their hand around with the mouse. They can then place the meat on the
    grill to cook it ... Something similar should exist for other foods, and for drinks. A user which has
    something in their hand can place it back on the table, by clicking back on the relevant (hinted,
    only for dishes, not the entire table) spot like a plate/tray with space for meat, or the table for
    bowls and drinks." This supersedes "click again to bite" above.
    - Camera: the normal camera. While seated, the hand follows wherever the mouse points on the table.
    - Utensil, picked by the item: raw meat with tongs; cooked meat, banchan and rice with chopsticks;
      stew with a spoon; a drink is held by the glass.
    - Eating: move the hand onto your own character and click. You take the bite or sip, and the hand
      comes back with the empty utensil or glass.
    - Phone: tap only. Tap an item to pick it up and tap a spot to place it; the hand jumps there.
    - Placing: only valid spots glow while you hold something. That's a plate or tray with room, the grill
      for raw meat, the dipping dish, the lettuce, another diner's plate or glass, and the table spots
      for bowls and drinks. Never the whole table.
    - Cooking: the underside browns. Pick the piece up and place it back to flip it. When both sides are
      done it shows cooked; left too long it burns black, and a burnt piece can still be eaten.
    - Cutting: long meat on the grill is cut into pieces with the scissors before chopsticks can pick it.
    - Lettuce wrap: hold a lettuce leaf, place meat (and banchan if you like) on it, and eat it (multi-bite
      like all food: the user, 2026-10-31, brief 31 "Before dispatch").
    - Dip: touch a cooked piece to the dipping dish before eating.
    - Others: everyone sees your arm reach and move, smoothed. The first click wins a contested piece.
      You can put food on another diner's plate, pour into their glass from a bottle, and feed them by
      clicking on them with food in hand.
    - Lift whole: only your own rice bowl and drinks. From banchan, stew and grill meat you take a piece
      or a spoonful, and the dish stays.
    - Reward: +10 MOON "CHEF" at CHECK if you grilled at least 3 pieces and none burnt, one per meal (the
      6c earning table: MEAL 20, toast +5).
    - Reach: the whole table.
    - A click that isn't a valid spot does nothing, with a soft tick sound. Nothing drops.
    - Uncooked meat waits raw on its platter until a player grills it, and clears at the end of the meal.
      Servers never grill for players.
    - The grill holds a fixed number of pieces (about 8 on a 6-seat grill, 4 on a 2-seat). Full spots
      stop glowing.
    - Timing: about 20 s to brown each side; about 20 s more after both sides turns it burnt.
    - Portion: one grill order is 2 long strips, each cut into 4 bite pieces with the scissors.
    - Grate: after a few burnt pieces the grate darkens, and a server comes to swap in a clean one.
    - Sounds: a sizzle when meat touches the grill (louder on a flip); soft clinks putting down a glass,
      bowl or utensil, and a pour; a quiet crunch for a wrap and a sip for drinks.
    Grilling round (the user, 2026-10-31):
    - Utensils auto-swap at the tool rest. Your hand rests holding chopsticks; clicking raw meat swaps to
      the tongs, which go back on the rest when you next need chopsticks. Same for the scissors and the
      spoon.
    - Scissors: pick them up and click a strip on the grill. Each click cuts where your hand is, so 3
      clicks make 4 pieces.
    - Lettuce wrap: put a leaf from the basket on your plate, place meat (and banchan) on it, then click
      the leaf. It folds into a wrap in your hand.
    - Feeding another diner just happens, with no confirm.
    - Pouring (the user's words): "Hold the click over a glass to fill. If it spills, a waiter eventually
      comes up to clean. Spill too much -> lose moon points. Additional statement: you can directly
      drink from soju bottle, or pour soju bottle into a glass. Therefore, there should be glass cups on
      the table." So you hold the click over a glass and it fills while held. Overfilling spills, and a
      server comes to wipe it up. You can also drink straight from a soju bottle. Empty glasses sit on
      the table to pour into (the empty-setting shot glasses and water cups serve).
    - One thing in hand at a time; a carried drink takes the hand.
    - NPC diners visibly grill, flip, cut, wrap, pour and eat in a scripted routine, and occasionally burn
      a piece (10 to 30% of NPC parties).
    - A bar drink carried to a grill table stays in your hand when you sit, and can be put down at an
      empty drink spot.
    - Spills: the first two in a meal are just wiped up by a server. The 3rd costs 5 MOON ("-5 MOON
      SPILL"), once per meal, never below 0.
    - Fill speed: a shot glass in about 1 s, a beer glass in about 2 s. Holding about 0.5 s past full
      spills.
    - Glasses: every place's empty setting has its own shot glass beside the water cup. A beer order
      brings beer glasses with the bottle, and the table's 2 extra shot glasses stay for guests.
    - Somaek: a shot of soju poured into a beer glass makes a somaek, slightly paler, drunk like beer.
    - Portions: shot 1 sip, beer glass 3, a swig from the soju bottle uses 1 shot. Rice bowl 5 bites,
      stew pot 8 spoonfuls for the table, a banchan dish 6 pieces. A grill piece or a wrap is 1 bite.
    - Water: a steel water bottle on every table, poured like any bottle. When it empties, a server
      comes by to replace it. Its other uses are being asked.
    - Toast: you raise what you're holding. Glasses clink in the middle, and everyone who raised a drink
      sips after the clink. A diner with no drink raises an empty hand.
    - No teaching hints; the glow is enough.
    - Water's other uses: putting out a flare-up; thinning the stew (a splash brings it back and adds 2
      spoonfuls); a chaser, where a water sip within about 5 s of a soju shot plays a small relief
      animation (an exhale and a head shake).
    - Flare-ups: only fatty meats (pork belly, jowl, galbi), about once every 2 min of grilling. Flames
      show over that spot and pieces there burn twice as fast. Water puts it out, or it dies down after
      about 10 s.
    - Stew boils down on its burner, losing a spoonful a minute. When it runs dry the pot scorches dark,
      a server takes it away, and it can be reordered.
    - Grill sides: kimchi (a piece from the banchan), garlic and king oyster mushrooms can be grilled.
    - Garlic and king oyster mushrooms are both GRILL menu items: a dish of sliced garlic, and a plate of
      6 mushroom slices. Kimchi comes from the banchan.
    - Sides cook faster with no flip: kimchi and garlic in about 15 s; mushrooms flip like meat. All
      burn if left. They don't count toward CHEF.
    - Plates are open: any diner can take from any plate, and the grill and shared dishes are open too.
    - A cooked piece can be eaten straight off the grill; the plate is optional.
    - Standing up leaves the grill running: pieces keep cooking and can burn while you're away, and
      tablemates can tend them.
    - Doneness shows by look and sound only. The top starts raw pink and gets browned edges; a flip shows
      the browned side; cooked is golden on both sides; burnt is black with a smoke wisp. The sizzle
      softens when a side is done. No bars or numbers.
    - The hand plays everywhere food is served: lounge low tables, bar counters and the carts' seats use
      it for drinks and snacks (pick, eat, drink, pour, put down; no grill there).
    - Plates and desserts are shared, eaten like banchan, with the utensil chosen by dish: noodles and
      tteokbokki with chopsticks; bingsu, rice dishes and soups with the spoon. A plate is 6 bites.
    - CHEF credit: a burnt piece counts against whoever last placed or flipped it. A piece a tablemate
      rescued and finished counts for them.
    - A small scrap dish on every table takes burnt pieces and lettuce stems, and a server empties it.
    - Drinking has a tipsy effect (the user). Its details are being asked. A note for the maturity label,
      which the user handles (design decision 35): showing drinking with an effect is alcohol
      consumption, which the questionnaire asks about.
    - Tipsy look, all of: rosy cheeks (seen by everyone), a wobbly walk, occasional hiccups (a sound and
      a small shoulder hop), a gentle sway of your own camera, and a screen overlay and distortion. The
      camera sway and the overlay are off under REDUCE MOTION.
    - Tipsy level (the user's words): "3 shots, fades in 3 minutes. This should be treated more like a
      state machine that compounds faster the more a player drinks." Every 3 soju shots raise a level
      (a beer or somaek counts as 2 shots). Each level makes the effects stronger, and the more you've
      drunk, the faster the next level comes. Each 3 min without a drink lowers a level. Details of
      the levels are being asked.
    - Only alcoholic drinks count (soju, beer, somaek, alcoholic cocktails). Non-alcoholic drinks and
      water never count.
    - Tipsy levels, adding up, never beyond 4:
      1. TIPSY: rosy cheeks.
      2. MERRY: adds hiccups and a slight camera sway.
      3. WOBBLY: adds a wobbly walk and a soft blurred edge on the screen.
      4. SPINNING: everything stronger, plus a gentle swirl distortion.
    - Compounding: level 1 takes 3 shots, level 2 two more, level 3 two more, level 4 one more. Drinks
      within 30 s of each other count 1.5 each, so a fast round hits harder.
    - Others see only the look (cheeks, walk, hiccups). There's no label or icon, and the screen effects
      are only your own.
    - Level 4 adds nothing more. No falling, passing out or being sent home; it just fades.
    - NPC diners who drink alcohol can reach every tipsy level, the wobbly walk included (the user,
      against the recommendation to keep NPC paths clean). Their walking and lift rides must still
      arrive.
    Hand, pickup and hinting round (the user, 2026-10-31):
    - Click once to pick up and click again to place. Nothing is held down while you move.
    - Aim help: the hand snaps to the nearest pickable item within a small radius of the cursor, and that
      item glows, so a near-miss picks the one you meant.
    - To let go, right-click (the item returns to where it came from), or place it on any valid spot.
      Right-drag still turns the camera.
    - Over the table the mouse cursor hides and your hand and utensil are the cursor. The arrow comes
      back over any menu or button.
    - The hand hovers just above whatever is under it (table, plate, grill). It lifts over bowls and
      bottles without clipping through them, and dips briefly to pick or place.
    - It reaches the cursor in about 0.1 s with a slight ease. The arm bends from the shoulder and the body
      leans for far reaches.
    - The right hand reaches by default, with a LEFT-HANDED switch in SETTINGS.
    - While you hold something, every valid spot glows faintly. The one under your hand glows brighter,
      with a faint ghost of the item where it will land.
    - The glow is a thin warm brass outline with no fill, brighter on the one under your hand. It fades
      in over about 0.15 s and then holds steady, with no pulse.
    - With nothing in hand, only the item your hand would pick (after the snap) glows. The table never
      lights up all at once.
    - Glows and ghosts are only yours. Others see just your hand moving.
    - Core motion, confirmed by the user: moving the mouse moves the arm, and the hand with its chopsticks,
      tongs, spoon or glass follows the mouse over the table, all the time while you're seated.
    - Overlaps: the topmost piece under the hand is picked first, and the outline shows which one before
      you click.
    - Eating target: while you hold food or a drink, your own head gets the outline when the hand is near
      it. Moving the hand up to the table's near edge also counts as near your mouth.
    - Phone: tap your own character to eat; the tap area covers the head and upper body.
    - A missed grab, when a tablemate took the piece a moment earlier: your chopsticks snap shut on air with
      a tiny click. No message.
    - With the mouse off the table, the hand follows to the table's edge and waits there, holding what it
      has. It picks up again as soon as the mouse is back over the table.
    - With the mouse over a menu, the tablet or a HUD button, the hand freezes where it was and the normal
      arrow shows. Clicks go to the UI, never the table.
    - Animations are permitted for the actions (the user, 2026-10-31): for example the hiccup hop, the chaser
      relief, the scissors cut, the tipsy walk and the NPC routine, uploaded by the user. The hand's movement
      itself is an IK arm following the mouse, not an animation.

44. **Order by tapping a device on the table, with no prompts (the user, 2026-10-31; part of 6b3).** "Transition
    away from proximity prompt for food ordering (tablet), to a device on the table (in all zones) which can
    be clicked/tapped for ordering. It carries a similar glow effect in the physical world."
    - It replaces both prompts: the TABLET prompt at grill tables and the seat MENU prompt at lounges, bars
      and carts. Every place you can order has a device, and clicking or tapping it opens the one MENU.
    - The device is the grill tables' tablet, standing on a small brass stand where there's no grill
      table: one per lounge table, one per two bar seats, one on each cart counter, one on each lounger's
      side table.
    - Glow: while you can use it, its screen glows softly (seen only by you). With the hand or mouse over
      it, it gets the same thin warm brass outline as food.
    - Who can use a seated table's device: a diner with a place at that table. At a free table, clicking it
      takes you a place first, the same as sitting. Diners of other tables see no glow.
    - Standing tables (the 4 in the main hall by the DJ, which have no seats) are open and shared, with no
      places. Anyone within about 4 studs of the table's edge can click its tablet and order. The food is set
      on the table for whoever is there. The hand switches on for anyone standing still within reach, and
      walking switches it off (food goes back, a drink stays in hand). A server clears the table after 3 min
      with nobody near. The menu is everything except GRILL and SETS. Limits: YOU 24 as usual, TABLE 24.
    - With something in hand, clicking the tablet makes your free fingers tap the screen with a small reach.
      The MENU opens, and what you hold stays in your hand.
    - The tablet's screen shows the table number over MENU (for example TABLE 12 over MENU), then ON ITS WAY
      while an order is coming and THANK YOU after CHECK. Everyone nearby can read it.
    - Coverage (the user): every seating and standing area gets devices, including the long horizontal side
      tables, the lounges and every other area. The seated-or-standing rule is open: ECLIPSE's high tables
      don't all have stools ("don't assume"), so I'm taking an inventory of every surface before proposing
      a rule.
    - **Table classes (the user, 2026-10-31).** Every surface where people eat or drink is one of two
      classes. The user's words: "Bookable, Grill/Lounge (the semicircle table)" and "Open area seating, not
      bookable, standing tables with no seats". Named Assigned and Open here, so "book" stays for private
      rooms (names confirmed by the user).
      - **Assigned** (grill tables, the semicircle lounge tables): "they require you to be a member to
        order." Only a member (a diner with a place at that table, or a member of the party leading it) can
        use its ordering device. Places, holds, the switch card and party seating apply.
      - **Open** (open-area seating, side tables, standing tables): "anyone can access the ordering device."
        No places. Anyone within reach can order, the food is shared, and a server clears it after 3 min with
        nobody near.
      - Which class each surface is (the user's answers on the inventory of every surface, 2026-10-31):
        - **Assigned:** every grill table: main dining (27), east wing (16), terrace (6), the platform
          sobans (2), the private rooms (10 tables and the soban room), HWA open (2) and the communal
          counter's 11 grill sections. Also the bar lounge's 7 semicircle horseshoe booths.
        - **Open:** the 3 bar counters (glass bar, UMBRA, ECLIPSE's service bar; a tablet per 2 stools);
          the window ledges with stools (a tablet every few stools); all of UMBRA (8 clusters, 6 banquette
          tables, 3 booths); all of ECLIPSE (6 stool high tables, 3 standing tops, 8 banquette tables, 2
          sunken-lounge coffee tables, 2 VIP rail counters, 2 VIP booths); the cabanas, the lawn game
          table and the tea soban; the hall's 4 standing tables, the waiting lounge, the main lounge and
          the nook and HWA side tables and low tables.
        - **Bare ledges and rails with no seats** (ECLIPSE pit ledges, wall ledges and column rings, the
          garden lean rails, HWA's column-wrap and cross ledges) get no device. You can set a carried
          drink or plate down on them, and you order at a nearby tablet or bar.
        - Inventory facts: Plan.luau and studio/build/Build/init.luau; the subagent's table, from the
          director's session, 2026-10-31. Today only the grill kinds carry tablets (Kit.Food.Table.Kinds),
          and builder4's 23-builder4 adds the TabletPlace anchors for bars and loungers.
        - The loungers, the drinks cart and the pavilion on the water (builder4's 6b2) are Open too (the
          user).

45. **NPC staff speak in chat bubbles (the user, 2026-10-31; part of 6b3, task 6b3-E).** All NPC staff
    (servers, the host, bartenders, cooks and club staff) say short lines in Roblox's standard chat bubble over their heads, which everyone nearby sees.
    - What they say:
      - what they bring, said when they set it down ("Your samgyeopsal", "Two soju", "Kimchi jjigae,
        careful, it's hot");
      - service moments: taking an order, the bill, swapping the grate, wiping a spill, a water or banchan
        refill ("I'll change your grill", "Here's your bill, thank you");
      - greetings for arriving parties and goodbyes to leaving ones.

      No small talk.
    - English only, in normal sentence case, with no closing full stop (the user: "servers shouldn't use
      grammar like '.'"). The user: "Servers don't abide to the all caps rule obviously,
      they are speaking people. ALL CAPS is for UI." Speech is exempt from the upper-case screen-text rule
      and its gate.
    - One bubble per delivery or service action, rate-limited to at most one every few seconds per server
      (a named Kit value).
    - Lines live in a data table (Kit or the staff module's line table, one entry per action kind with an
      item placeholder), never as literals in code.

46. **Bug: the order limits count only orders in progress (the user, 2026-10-31, in the published game, with a
    capture of the MENU showing YOU 0 / 24 and TABLE 0 / 24 after delivery; logged at shutdown, not yet
    assigned).** The user: "I thought the limit was for items on the table, but it looks like limits just for
    in progress orders. That means, it's possible to just keep ordering more and more items."
    Item 30 counts an item only while it's sent, cooking or on its way, and frees it on delivery (its "open
    items" wording, which the user picked). As built, food piles up on the table without limit.
    The user's intended rule: the limits count what the table holds. An item counts from when it's ordered
    until it's eaten, finished or cleared, so delivered food still on the table counts. YOU counts the
    player's own items; TABLE counts everything at the table. Delivery doesn't free a slot. Finishing,
    clearing or a server taking empties away does.
    Confirm at assignment that "finished" means emptied (an empty plate or glass) and frees the slot even
    before a server clears it. Owner when assigned: builder2 (FoodRules, MenuRules, the MENU counters).
    It fits 6b3, which reworks eating and empties.

47. **Bug: the lower communal table's seats are all named SEAT 1 to SEAT 4 (the user, 2026-10-31: "all of
    the seats in the lower level long communal bbq table seem to be just named seats 1 through seat 4 even
    though there's dozens"; logged, unassigned; after 6b3 unless 6b3-B's places work fixes it).**
    The table (Plan COMMUNAL) has 21 stools a side (COMMUNAL_STOOLS) on each long side, so its seat labels
    repeat 1 to 4.
    Expected: every place at the communal table has its own label, unique within that table, wherever a seat
    number shows (the seat prompt, the tablet, the switch card, the party HUD).
    To check first: where the label comes from (Tables, Setting, the NPC SeatGroups' group of 4) and whether
    the communal table's places are numbered per group of 4 instead of across the table.
    Owner when assigned: the food owner (Tables, Setting) with the NPC owner if SeatGroups names them. Ask
    the director before choosing the numbering scheme if it isn't plain 1 to N.

48. **Bug: hotteok ordered in the Sky Garden arrives as empty plates (the user, 2026-10-31: "i ordered hotteok
    in the sky garden and I just got empty plates"; logged; maybe relevant for 6b3).**
    Lead (the director, from a grep): "hotteok" appears in MenuData but in no FoodRecipes or FoodModels
    entry, so the dish likely has a menu line and no model, and the plate is laid bare. Other menu items may
    share the gap.
    Expected: every orderable item arrives as its food model on its plate; an item with no model is caught
    by an offline test (every MenuData item has a recipe), never laid empty.
    Owner: b2 (FoodModels, FoodRecipes, MenuData under 6b3-F). Fold it into 6b3-F if b2 agrees it's the
    same gap.
