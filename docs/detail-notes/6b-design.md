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

## Addendum: decisions 24-46 (design1's further interview, 2026-10-31)

Corrections the user made, which builders must not repeat:
- Passenger lifts are a stationary ride: the doors shut, a 4 or 9 s hum, then a PivotTo
  teleport of the car and riders (README §22). There is no shaft. The user: "there's no actual
  real shaft, it's more like a hidden teleport booth. Look again".
- The service lift today is only a locked ServiceLiftDoor on 150 and 151 that never opens,
  with no car; lower servers pick trays up at a post in front of it. Decision 11's "real
  service-lift ride" therefore needs it built as a working lift (26).

24. (c) All three lower bars get counter tablets: the glass bar (itself, the bar lounge, the
    communal counter's drinks), UMBRA's bar (UMBRA), ECLIPSE's service bar (the club and VIP
    booths). Each bartender makes their bar's drinks. Rec.
25. (c) Main-floor ordering for the hall lounge and the terrace: a new terrace drinks booth with
    its own NPC bartender. Against rec (tablets at lounge seats); the user asked for the options
    elaborated first, then picked it.
26. Lower-floor trays: make the service lift work. Its doors open (unlocked) onto a small
    stainless service car; a runner loads trays on 151, it does the passenger lifts' stationary
    ride and teleport, and a lower server unloads on 150. Rec. ServiceLiftDoor is LOCKed as
    fixed cladding today: the lock classification changes.
27. (h) Sky Garden route: the working service lift also stops at 181, with a new service door
    in the garden's 181 lobby via skygarden_plan.py and its checks; a server rides it with the
    tray to the jeongja. Against rec (a server riding a passenger car).
28. Anyone can ride the service lift, players included, with a call panel like the passenger
    lifts. Rec (no restrictions).
29. The booth is a 2100 pojangmacha cart: a brass and black stall under a warm canopy, a counter
    with the order tablet, glass-front soju and makgeolli fridges, tea urns, a few stools, one
    NPC bartender; it serves the terrace and the hall lounge, drinks brought to the seat. Rec.
    Needs a plan placement on the terrace with the walkability checks.
30. (d) Menu by place: grill tables and the communal trench get everything; bars, lounges and
    the cart get drinks, cooked plates, stews and desserts, no raw meat; ECLIPSE gets drinks
    only (plus the champagne tower, 34); the jeongja gets tea, drinks and desserts. Rec.
31. (a) The menu (the user picked "More signatures", added every suggested signature over three
    rounds and asked to "Keep giving suggestions"), about 42 items:
    - GRILL: SAMGYEOPSAL, MOKSAL, HANGJEONGSAL, CHADOLBAEGI, HANWOO RIBEYE, HANWOO GALBI,
      YANGNYEOM GALBI, BULGOGI, BEEF TONGUE, MOONRISE CUT (hanwoo short-rib finger, soy and pear
      glaze), HANWOO OMAKASE (chef's five beef cuts in order), CULTIVATED WAGYU FLIGHT (2100
      lab-grown A5 in three marbling grades).
    - SETS: MOONLIGHT SET (pork and beef for the table), PORK SET, 600 M BOARD (a sharing board:
      cuts, ssam fixings, banchan, rice cakes stacked like the junction's towers).
    - PLATES AND STEWS: DOENJANG JJIGAE, KIMCHI JJIGAE, GYERAN-JJIM, MIDNIGHT NAENGMYEON (black
      buckwheat in an ice-cold broth, a pear-slice moon), JAPCHAE, KIMCHI FRIED RICE, HAEMUL
      PAJEON, STEAMED RICE, STAGE CORN DOGS (36).
    - DRINKS: SOJU (original, grapefruit, yuja), BEER, SOMAEK, MAKGEOLLI, BARLEY TEA, ECLIPSE
      (black soju highball, violet citrus), FULL MOON (yuja and honey highball), HALO
      (non-alcoholic: sparkling omija and pear), MOONWATER (non-alcoholic: yuja and
      butterfly-pea soda turning blue to violet as it's poured), UMBRA OLD FASHIONED (bourbon,
      jujube, black sugar; UMBRA's bar only; 6c's secret list can extend it), DALBIT CHAMPAGNE
      TOWER (34), LIGHTSTICK SODA (36).
    - DESSERTS: BLACK SESAME MOON, CLOUDLINE BINGSU (shaved milk ice heaped like the cloud deck,
      injeolmi, brass spoon), HOTTEOK, BLACKOUT CHOCOLATE (a dark chocolate dome that melts open
      when warm makgeolli caramel is poured at the table).
    - SKY GARDEN: PINE CLOUD TEA SET (pine-needle tea with yakgwa, jeongja only).
    - FREE: BANCHAN REFILL.
    design1's call, told to the user without objection: MIDNIGHT NAENGMYEON replaces plain mul
    naengmyeon, CLOUDLINE BINGSU replaces injeolmi bingsu. No middle dot anywhere.
32. Rejected (not on the menu): EMBER GALBI-JJIM, LANTERN DUMPLINGS, STREET CART EOMUK.
33. Item names: the romanized name with an English line under it in the secondary text role
    (e.g. SAMGYEOPSAL over PORK BELLY). Rec.
34. DALBIT CHAMPAGNE TOWER: an ECLIPSE VIP order, a stacked coupe tower brought to the booth;
    pouring it is a group action.
35. Alcohol: "Keep as real drinks". Against rec (check Roblox's content-maturity policy
    first). The user handles the maturity label.
36. K-pop items (the user: "Also add Kpop themed food items"): LIGHTSTICK SODA (a tall glass
    with a glowing stick stirrer in the fandom's colour, raised in the toast like a concert
    lightstick) and STAGE CORN DOGS (sugar-dusted mozzarella corn dogs plated like a stage
    lineup of five, one per member). Not chosen: COMEBACK SET, ENCORE DALGONA.
37. An original 2100 idol group behind them (the user: "An orginal 2100 group drawing from LE
    SSERAFIM"): UNBROKEN (the user's pick of four, against rec of HALCYON): five members, a
    fearless, athletic concept, colours graphite and signal red, fandom STEEL. Inspiration in
    style only: no real names, member likenesses, logos or song titles.
38. MENU panel: black glass; category chips GRILL, SETS, PLATES, DRINKS, DESSERTS, SIGNATURE; a
    scrolling list of rows (name, English line, a small vector glyph, a + chip with a count); a
    bottom ORDER bar with the count, REFILL BANCHAN and CHECK; under it your open orders with
    SENT, COOKING, ON ITS WAY. Rec.
39. Table tablet: slim black glass on a small brass stand at the table's end, matching the host
    desk's, with a faint glow; shows ORDER ON ITS WAY while a tray is coming. Rec.
40. Trays and ceramics: walnut trays with a brass edge; raw meat on grey stone plates; stews in
    black earthenware ttukbaegi that bubble; banchan in small cream ceramic dishes; glasses by
    drink (soju shot, beer glass, makgeolli bowl, coupe, tumbler). Rec.
41. Check: CHECK brings a server with a small walnut folder; the tablet shows THANK YOU and
    0 WON; a goodbye bow. Optional for players, and it also asks for the table to be cleared.
    NPC parties always do it before leaving. Rec.
42. Grill timing: brisk. Thin cuts (chadolbaegi, the wagyu flight) about 10 s a side, thick
    cuts (samgyeopsal, galbi) about 40 s; a generous done window, then it chars about 30 s
    later; smoke and sizzle rise as it nears done. Rec.
43. Live setting: per seat a plate, chopsticks and spoon, a glass and a dipping dish (sesame oil
    and salt, ssamjang); in the centre tongs and scissors on a rest, 6 banchan that empty and
    refill, a lettuce basket, and meat plates as they arrive. Scaled by seats; the communal
    trench gets one setting per stool with banchan every few stools. Rec.
44. (f) New animations for the user's Rojo upload flow, all four sets:
    - core grill (rec): tongs place, tongs flip, scissors cut, ssam wrap, chopsticks pick from
      the grill;
    - service (rec): tray set-down, plate clear, grate swap, check presentation with both hands,
      the two-handed pour, loading and unloading the service lift;
    - reaction (added by the user): burn laugh, fan the smoke, first-bite nod, holding a glass
      while dancing (an arm override on the dance moves, for 22);
    - cart bartender (added by the user): pouring at the cart, ladling broth, wiping the counter.
45. (g) Peak feel: "lively, not frantic": the rail half full most of the evening; cooks always
    doing something; servers walk briskly with a tray out about half the time; at peak a few
    tickets wait under the heat lamps; a player's ticket visibly moves to the front of the
    rail. Rec. Not driven by metrics.
46. (b) and (e) as recorded above.

Still open (small; the builder proposes, the user approves through the director): UNBROKEN's
five members' names and how the group appears (coasters, posters, screens); the cart's exact
terrace placement and how its bartender joins the 6a roster; the service car's look, size and
call panels, and ServiceLiftDoor's lock change; each item's menu glyph and the K-pop items'
category (design1 suggests SIGNATURE).

Phase split, updated: 6b1 adds the working service lift (150 and 151) with the service ride,
the full menu with its place filter, the tablets, trays, check and setting, and the core grill,
service and reaction animations. 6b2 adds the 181 service stop and the Sky Garden, the terrace
cart and its bartender set, the three lower bar tablets, the champagne tower, drink-in-hand
dancing, and UNBROKEN's look.

## Addendum 2: decisions 47-54, celebrity visits (design1, 2026-10-31)

The user, mid-interview: "I also want a feature where "celebrities" visit with a distinct
entourage". All of it is 6b2 (54), with the autograph saving in 6c.

47. Who: "Original roster including UNBROKEN, and Anonymous VIP types" (rec combined with
    another option): about 5-6 invented 2100 stars (UNBROKEN's members together or one alone,
    an actor, a chef, an esports pro, a racing driver) plus generic VIPs with no fixed identity.
    Every look goes through the outfit look-check. No real people.
48. Entourage: 2-3 black-suited bodyguards with earpieces in a diamond round the star, a
    manager with a tablet, a stylist with a garment bag; bodyguards stand at the table's edges
    while the star eats; the group moves as one formation. "Plus fans and paparazzi", against
    rec.
49. Fans and paparazzi: 2-4 fans and a photographer arrive a minute after the star and wait by
    the host desk and the lobby with flashes and excited gestures; the host keeps them out of
    the dining room; they leave with the star; never blocking player routes. Rec.
50. A visit: "Quiet surprise + staff can trigger": no banner (against rec of a server-wide
    banner, the host's deeper bow and diners murmuring); celebrities arrive now and then and
    players notice; the STAFF panel can trigger one, like the club event (part of the rec).
51. Frequency and seating: a named star or a VIP about once or twice per in-game night, at
    random; stars take a lower HWA private room or a terrace grill and often end in ECLIPSE's VIP
    booths; anonymous VIPs sit anywhere. Rec.
52. Player interaction: "Wave, Photo, Toast, Autograph collectible": prompts to wave back, a
    pose for photo mode, a toast if seated at their table or the next, and an autograph;
    bodyguards step in the way playfully but never block or push. Rec plus the autograph.
53. Autograph: a signed photocard you hold, one per star, that you can hold up; in 6b it lasts
    the session, and 6c's DataStore saves the collection in a card album. Rec.
54. Phase: 6b2, the autograph saving in 6c. Rec.

Open (builder proposes, the user approves): the named stars' names and looks (and UNBROKEN's
five members); the photocard's design; how the visit's NPCs fit 6a's population cap and seat
reserve; the STAFF panel chip's wording.

## Addendum 3: decisions 55-63, the remaining open items (design1, 2026-10-31)

The user chose to settle "All of it now".

55. UNBROKEN's line-up mirrors LE SSERAFIM's split, three Korean and two Japanese (the user:
    "Same Korea-Japanese split as LE SSERAFIM. Propose"): GAEUL, IRA, HANEUL (Korean) and
    KAEDE, SUZU (Japanese), against rec (SEORA, JIAN, HAYUL, AOI, NAGI). Roles: the builder
    proposes. No real idols' names, and none is Hina.
56. The named roster, all invented (the user: "Add a DJ and a model", beyond the rec of four):
    HAN SEOAH (film actress); CHEF ODA RYU (2100 star chef, may visit the kitchen); JAY
    "GLITCH" MOON (esports champion, hoodie and headphones); LENA KWON (hover-racing driver,
    team jacket); HEXA (a masked hardstyle DJ with a six-sided mask motif, who plays a guest set
    in ECLIPSE when visiting; the user rejected KILN, "change the name", and picked HEXA over
    rec RAVAGE); MARA JUNG (avant-garde streetwear model); plus UNBROKEN.
57. Visits can overlap: two celebrity parties at once, who might toast each other. Against rec
    (one at a time). Staff can still trigger visits (50).
58. Photocards carry no Moonlight branding (the user: "Propose a design which doesn't bind to the
    MOONLIGHT concept. The kpop group are their own entity"); each star's own card (rec, the
    second proposal): UNBROKEN a matte graphite card with a signal-red slash, the UNBROKEN
    wordmark, the member's name and a silver-ink signature, one per member; HAN SEOAH a cream
    film still; GLITCH MOON a holographic player card; LENA KWON a team-livery card; HEXA a black
    rave flyer; MARA JUNG a lookbook print; CHEF ODA RYU in his own style (the builder
    proposes). Replaces the rejected Moonlight-branded proposal.
59. The terrace pojangmacha cart (29) stands at the south end, just inside the south lounger
    group, its back to the planters, facing the loungers and the view, visible from the sliding
    opening; plan checks keep the lanes clear. Rec.
60. The service car (26, 27): a stainless freight car (brushed stainless walls, quilted padding
    blankets on hooks, a ribbed floor, a stainless trolley rack for trays, a caged light, a
    simple stainless panel whose buttons read the lift system's floor keys 150, 151, 181);
    doors on its west face (the kitchen on 151) and north face (the communal counter on 150);
    181's door face worked out from the garden lobby; plain stainless doors with STAFF ONLY
    signs kept outside. Rec.
61. The service lift's footprint is SVC_LIFT {46,151,62,162}, about 16 x 11 in the core, doors
    SVC_DOOR_MAIN (west face, y 152-160) and SVC_DOOR_LOWER (north face, x 48-56); both are
    structurally locked today, so the car needs the lock change (26) and a check that the space
    behind the doors is clear.
62. (from 52) The autograph is per star, so UNBROKEN gives five collectible cards.
63. Celebrity looks go through the outfit look-check like every NPC; HEXA's mask and the racer's
    team jacket are parts welded on where the catalogue lacks them (6a-14's rule).

Left for the builder to propose: UNBROKEN's members' roles and CHEF ODA RYU's card style.

## Addendum 4: decisions 64-74, the items left for builders (design1, 2026-10-31)

The user: "NO, you propose" and "Stop being lazy". Nothing in 6b is left for a builder to
propose; design1 proposed each item and the user approved ("Take all nine" for 66-74, rec).

64. UNBROKEN's roles: KAEDE leader and main dancer; HANEUL main vocal; GAEUL rapper; IRA lead
    vocal; SUZU the maknae. The user's pick of three line-ups, against rec (GAEUL as leader).
65. CHEF ODA RYU's photocard: a heavy washi-textured card in charcoal, his portrait in chef
    whites over a hand-inked dish sketch, the signature in brush ink, a vermilion hanko seal in
    the corner. Rec.
66. LIGHTSTICK SODA and STAGE CORN DOGS go under SIGNATURE with a small UNBROKEN wordmark chip;
    the soda's stick glows signal red.
67. Menu glyphs: one clean vector glyph per category, plus item glyphs for the soju bottle, the
    coupe (champagne tower), the lightstick, the ttukbaegi pot (stews) and a crescent for
    Moonlight's signatures. No pixel icons (rules.md Screen UI).
68. The cart bartender: a new roster NPC in HWA front-of-house black with a short charcoal
    apron, a white towel over one shoulder and a headband, behind the cart; walks drinks to the
    loungers and the hall lounge itself.
69. Visits and the NPC count: a star and entourage count toward Kit.Npc's cap (the house thins a
    party to make room); fans and the photographer don't (they stay in the lobby); a star never
    takes a seat-reserve table kept for players.
70. STAFF panel: a VISIT row with RANDOM, then a chip per star (UNBROKEN, SEOAH, ODA RYU,
    GLITCH, LENA, HEXA, MARA); a second press of a visiting star's chip sends them home. Upper
    case, Kit.Display chips.
71. UNBROKEN visits: half the time the whole group with a bigger entourage (4 bodyguards,
    2 managers), otherwise one or two members; their fans wave signal-red lightsticks.
72. Celebrities meeting: with two stars in, when one passes the other's table they toast; with
    HEXA and UNBROKEN both in, HEXA's ECLIPSE guest set has the members on the VIP rail.
73. Champagne tower (34): whoever ordered it starts the pour, and everyone in the booth holding
    a coupe joins the shared clink; it reuses the toast's group action (46e).
74. CHEF ODA RYU in the kitchen: on about half his visits he walks into the kitchen, nods at the
    line and plates one dish at the pass himself; that table's ticket shows CHEF'S PLATE.

No open items remain in 6b's design.
