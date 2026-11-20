# Brief 74: eating with depth

## The user's request (2026-11-16)

"Go through the food feature/HUD and make suggestions. In particular perhaps focus on the HUD/UI"; "Right now eating
is quite \"boring\"". From the interviewer's suggestions the user picked all eight: each food reacts, grilling pays at
the bite, real wraps and a wrap book, fullness as a look, drinking etiquette, feeding a wrap, a meal summary at CHECK,
and hints with a bite flash.

## Owner

Interviewed by the interviewer session for the director (k-bbq-roblox-4e). Areas: food (`DalbitFood`: the tools,
eating, the hand, the grill, the tablet), the MOON profile (`DalbitProfile`: MOON grants, titles, the MOON panel), the
NPC diners and celebrities (`studio/npc`, `DalbitCeleb`), animations (`studio/anim`) and the HUD helpers. It fits the
food builder (briefs 71 and 73); brief 72's meshes give the finished-dish stages it can show.

## What exists (read before building)

- Eating today (brief 37): a picked food or drink becomes a Tool on the hotbar; with it out, a press anywhere not on a
  spot is a bite, sip or swig (`ToolIntent` rule 7). The head is no target (brief 37 answer 8). The hotbar ring shows
  the bites left (`HotbarRing`). Each bite plays one chew sound and one motion. `Workspace.README` section 31 "Eating"
  still describes the retired head click; correct it with this brief.
- Grilling (`Kit.Food.Grill`): each side cooks to done, holds a done window, then burns. CHEF (10 MOON at CHECK) needs
  3 pieces grilled and none burnt (`Kit.Profile.Chef`); `MealMoon` counts them.
- Wraps (`FoodActRules`): a leaf on a plate folds round every wrappable entry on that plate spot (a grill piece, a grill
  side, a banchan morsel). A dip marks the held piece or wrap `Dipped` (a boolean) at the two-well dipping dish
  (`SettingModels.dish`: sesame oil and salt, then ssamjang).
- Feeding another diner exists (the food's press on a diner). Toasts exist (`Toast`, 5 MOON). Pouring into another
  diner's held-out glass exists (`ToolIntent`).
- MOON grants: `Kit.Profile.Earn` (Meal 20, Toast 5, Chef 10, Celeb 15 and the rest); titles in the MOON panel.

## The user's answers

Round 1, the bite (2026-11-16):

1. **Too hot:** "Hot for a few seconds, blow to cool (Rec)". A grilled piece is hot for about 5 s after it leaves the
   grill (a faint steam shows it). Eating it then plays the hot huff (the avatar fans its mouth). Holding the press
   with a hot piece as the tool in hand blows on it and cools it at once. No penalty.
2. **Quality words:** "Only PERFECT". A grilled piece taken off with both sides in the done window is PERFECT: eating it
   shows the word PERFECT over the eater for about 1.5 s, seen by everyone nearby. Other grades show no word; the
   avatar's reaction (item 4) tells them apart.
3. **MOON at the bite:** "1 MOON each, up to 10 a meal (Rec)". Each PERFECT bite pays 1 MOON on the spot, at most 10
   per meal, on top of CHEF at CHECK (a new `Kit.Profile.Earn` entry with its cap).
4. **Reactions:** "Full set by food type (Rec)". A sound and a short motion per food type: crunch (kimchi, wraps,
   lettuce), slurp (stew, noodles), chew and nod (meat), sip and exhale (drinks); plus the hot huff, a perfect nod and
   a burnt grimace (a piece eaten burnt), and steam from hot food. New motions are keyframed animations from
   `studio/anim` that the user uploads (plain asset names, rules.md "Asset names"); sounds are library picks.

Round 2, wraps (2026-11-16):

5. **Wrap rule:** "Anything goes, named by contents". Every wrap counts and is named from what is in it (for example
   PORK NECK, KIMCHI WRAP); there are no grades. Dipping records which well (sesame oil and salt, or ssamjang) on the
   piece or the wrap, replacing the `Dipped` boolean's meaning, so a wrap's sauce is known.
6. **The book:** "About 20 named classics (Rec)". The wrap book lists the classic wraps in item 18, each a locked
   silhouette until made. A wrap is a classic when its fillings and sauce match an entry exactly.
7. **Rewards:** "MOON per discovery + a title (Rec)". 5 MOON the first time a player makes each classic; the SSAM
   MASTER title when the book is complete, and a Roblox badge the user creates (`USER_REQUIRED_ACTIONS.md`).
8. **Where:** "MOON panel tab (Rec)". A WRAPS tab in the MOON panel beside the stats and titles; a toast NEW WRAP when a
   classic is first made.

Round 3, etiquette and feeding (2026-11-16):

9. **Etiquette:** "Three choices + automatic gestures (Rec)". The game recognises three choices made with today's
   actions: pouring for others rather than yourself; refilling an empty glass at your table within about 10 s; waiting
   for the table's first toast before your first drink. The respectful gestures play automatically: two hands when
   pouring for someone else, the head turned aside when drinking with others at the table.
10. **Table bond:** "Table bond, shared MOON (Rec)". Each table keeps a bond score for the meal: a polite act raises it,
    a breach (pouring your own glass with others seated, a glass left empty past the window) lowers it, and NPC diners
    react playfully (a raised eyebrow, a laugh). At CHECK everyone at the table gets MOON by the bond, at most 10, shown
    in the meal summary.
11. **Feeding a wrap:** "Straight away". Feeding a wrap to another diner (player or NPC) at your table plays a
    two-person feeding animation at once, with no accept card, as feeding works now.
12. **NPC asks:** "Sometimes, with a reward (Rec)". Now and then an NPC diner at your table, or a visiting celebrity,
    asks for a wrap (a speech bubble); feeding them plays the animation and a happy reaction. A celebrity's request
    lasts about 30 s.

Round 4, the meal and the HUD (2026-11-16):

13. **Meal summary:** "Tablet + card over the table (Rec)". At CHECK the tablet's THANK YOU screen becomes the summary,
    and a glass card floats over the table for about 20 s, seen by everyone nearby: dishes, PERFECT pieces, wraps (new
    classics marked), toasts, the table bond, spills, and each diner's MOON earned.
14. **Hints:** "Once ever, saved (Rec)". CLICK TO EAT (TAP TO EAT on a phone), FEED A FRIEND, BUILD A WRAP and BLOW
    TO COOL each show once per player ever, the first time each is useful, in the world beside what it is about; saved
    on the profile, with SHOW HINTS AGAIN in the settings.
15. **Fullness and the flash:** "Meal fills, look only; flash on wins (Rec)". Bites in a meal fill a hidden fullness;
    past a full meal (about 20 bites) the avatar now and then pats its belly or sighs contentedly while seated or idle,
    fading over about 5 minutes. Nothing is ever limited. The hotbar ring flashes lit on a PERFECT bite or a NEW WRAP
    and pulses softly on any other bite.
16. **The ask's reward:** "3 MOON, 10 from a celebrity (Rec)". Once per request.

## Build items

17. Every number above (hot seconds, word time, caps, MOON, windows, fullness bites and fade, card time, request time)
    is a Kit value. Screen and world text is upper case and English only (romanized Korean names allowed), with
    Kit.Display's spacing; no middle dot. Palette and Lighting are unchanged.
18. **The classic wraps** (the user's list, checked against Korean practice; see "The wrap list" below).
19. Pure rules (wrap naming and matching, the bond, PERFECT, hot, fullness, the hint triggers) in pure modules with
    offline tests; thin runtime and client scripts.
20. MOON grants go through the profile's one owner, with DOUBLE MOON and VIP multipliers as for any play grant; STAFF
    earn none.
21. Play check: a meal with a PERFECT piece (word, MOON, flash), a hot piece eaten and one blown cool, a classic wrap
    (toast, book, MOON) and a free wrap (its name), an etiquette pour and a breach (bond moves, NPC reacts), a wrap fed
    to an NPC that asked, the CHECK summary on the tablet and the card, each hint once, and the fullness look.

## The wrap list

The interviewer drafted 20 pairings from the menu and the table; at the user's request ("Get a sonnet agent to confirm
these options are actual accurate in Korean cuisine. Internet access permitted.") a Sonnet agent checked them against
Korean BBQ practice, and the user approved the list with its fixes ("Approve with the fixes"). Each entry: name, meat,
sauce (the dipping dish's well, or none), extras. A wrap matches when its fillings and sauce are exactly these. Lettuce
is the leaf throughout. Names are romanized Korean in upper case; an English line under each comes from the contents.

| # | Name | Meat | Sauce | Extras |
|---|---|---|---|---|
| 1 | SAMGYEOPSAL SSAM | pork belly | ssamjang | grilled garlic |
| 2 | KIMCHI SAMGYEOPSAL | pork belly | ssamjang | grilled kimchi |
| 3 | SAMGYEOPSAL GIREUMJANG | pork belly | sesame oil and salt | bean sprouts |
| 4 | THE CLASSIC TRIO | pork belly | ssamjang | grilled garlic, kimchi |
| 5 | MOKSAL SSAM | pork neck | ssamjang | grilled garlic, kimchi |
| 6 | MOKSAL GIREUMJANG | pork neck | sesame oil and salt | mushroom |
| 7 | HANGJEONGSAL SSAM | pork jowl | sesame oil and salt | mushroom |
| 8 | CHADOL SSAM | brisket (chadolbaegi) | sesame oil and salt | bean sprouts |
| 9 | CHADOL KIMCHI | brisket | ssamjang | kimchi |
| 10 | HANWOO RIBEYE SSAM | hanwoo ribeye | sesame oil and salt | grilled garlic |
| 11 | RIBEYE AND MUSHROOM | hanwoo ribeye | sesame oil and salt | mushroom |
| 12 | SAENG GALBI SSAM | hanwoo galbi (unmarinated) | ssamjang | grilled garlic |
| 13 | YANGNYEOM GALBI SSAM | yangnyeom galbi | none | kimchi |
| 14 | BULGOGI SSAM | bulgogi | none | spinach |
| 15 | BULGOGI AND SPROUTS | bulgogi | none | bean sprouts |
| 16 | HANGJEONGSAL MANEUL | pork jowl | ssamjang | grilled garlic |
| 17 | MOONRISE SSAM | Moonrise cut | none | grilled garlic, mushroom |
| 18 | MOONLIGHT SSAM | pork belly and brisket | ssamjang | none |
| 19 | NAMUL SSAM | none | ssamjang | spinach, bean sprouts, braised potato |
| 20 | MUSHROOM SSAM | none | ssamjang | mushroom, grilled garlic |

"Kimchi" is either the banchan's or grilled kimchi unless an entry says grilled. The checker's research was thin; its
notes: marinated meats take no dip; gireumjang is the sesame oil and salt dip's own name; "galbi" alone reads as
marinated, so the plain rib is saeng galbi.

## Round 5 (2026-11-16, food's questions through the director)

The food builder's design (`docs/detail-notes/74/eating-depth-design.md` section 7, branch food-74 2d9da5379) found
that players cannot feed today (brief 37 item 7 removed it) and cannot dip with a tool out.

22. **GRILL MASTER:** "Keep counting done pieces" (Rec). The profile's count keeps today's rule; PERFECT is its own
    reward at the bite.
23. **PERFECT pay:** "Meat only, once per piece" (Rec). PERFECT is for grilled meat pieces only, paid once per piece on
    its first bite (item 3's cap of 10 is 10 pieces); a wrap holding a perfect piece pays its eater.
24. **Feeding is cancelled:** "Cancel the cross-player feeding feature. Do not reintroduce." This replaces item 11:
    no feeding act, no two-person feeding animation, and no FEED A FRIEND hint (item 14 keeps CLICK TO EAT, BUILD A
    WRAP and BLOW TO COOL). Dipping with a tool out is still needed for item 5's sauce.
25. **NPC and celebrity asks:** "Drop the asks". Items 12 and 16 are removed.
26. **The bond's pay:** "Each CHECK pays the bond as it stands" (Rec). Each player's own CHECK pays the table's bond so
    far (0 to 10 MOON: +1 per polite act, -1 per breach); a diner alone earns it by refilling their own empty glass in
    time and by toasting.
27. **Privacy:** "Keep MOON private" (Rec; decision 23, "points stay private"). The floating card (item 13) shows the
    table's totals (PERFECT pieces, wraps, toasts, the bond, spills); each player sees their own MOON only on their
    tablet's summary.
28. **No per-bite toast:** "No toast, word and flash carry it" (Rec). The PERFECT word, the hotbar flash and the
    summary show the reward.
29. **The builder's readings, unopposed:** a classic wrap matches its ingredient set; the latest dip sets the sauce;
    hints are saved as settings flags; the gamepad hint is PRESS R2 TO EAT; reactions resolve Burnt, then Hot, then
    Perfect.

## Round 3 (2026-11-17, dir5)

30. **Hints removed:** the user, on seeing the CLICK TO EAT pill in Play: "Remove the \"Click to eat\" UI element. I never
    asked for that", then "Remove all hints (Recommended)". Item 14 is withdrawn: no CLICK TO EAT / TAP TO EAT / PRESS R2
    TO EAT, BUILD A WRAP or BLOW TO COOL hint, and no SHOW HINTS AGAIN setting; the saved hint flags go with them.
31. **No eat cue:** asked how a player knows to eat what they hold once the hints are gone (eating stays a click off
    the table's spots), the user chose "Leave it as is": no cursor change, button or other cue.
32. **Too hot dropped:** the user, 2026-11-17: "Drop the too hot blow to cool thing". Item 1 is withdrawn: a grilled
    piece is never hot, there is no blow to cool (the Blow act, its hold, BlowCool, the steam's HotUntil and the hot
    reaction go), and the reactions resolve Burnt, then Perfect (item 29). Dip stays.
33. **Cutting never blocks eating:** asked whether a done but uncut strip (or a one-side-done piece) may be eaten, the
    user said: "I can't pick up scissors. Cutting should not be a blocker to eat - it should simply make smaller
    pieces." A strip done on both sides is eaten from the hand or set on the plate, cut or not; an uncut strip takes
    more bites (its length over Kit.Food.Grill.Strip shares), and cutting only makes smaller pieces. One side done still
    goes back to the grill (the recommended reading; the user did not change it). The scissors not picking up is a bug.
34. **No flipping:** the user: "It's also unclear that meat is cooked on one side. It doesn't appear to ever flip", then
    chose "No flipping needed (Recommended)". Meat cooks through on its own, done in the time both sides take today
    (the two sides' seconds summed, from Kit), and still burns if left; no side state, no flip by re-placing. This
    replaces item 33's one-side-done rule: a piece or strip is eaten once done.
35. **Two seated tools:** the user: "It appears I can use scissors but it's incredibly unobvious. My thinking is when
    seated, chopstick and scissor become tools loaded and a player can use them on food items. Clicking food with a
    chopstick, or directly clicking on food \"loads it\" into the chopstick". Then, on the other utensils: "Chopsticks do
    it all (Recommended)". Seated, the hotbar holds CHOPSTICKS and SCISSORS as Tools. Clicking a food item (with the
    chopsticks out, or with no tool out) loads it into the chopsticks: raw meat, cooked food, banchan, rice and stew
    alike; no tongs and no spoon. With the scissors out, clicking a strip on the grill cuts it (item 33: cutting only
    makes smaller pieces). Placing and eating from the loaded chopsticks stay as today (a click on a spot places, a
    click off the spots bites). Standing up takes both tools away.
36. **Tongs cosmetics:** with tongs gone (item 35), the user chose "Become matching chopsticks (Recommended)": each
    TONGS-slot item (tongs_copper, tongs_moonstone, tongs_titanium, tongs_gilt, jade_tongs) becomes a CHOPSTICKS item in
    the same finish for everyone who owns it, and the TONGS slot leaves the shop.
37. **The meal card goes away:** the user: "the meal summary doesn't seem to ever disppear. Give it a maximum of a time
    sufficient to read + margin". The card over the table (item 13) shows for at most 12 s (about 8 s to read its six
    lines, plus margin; one Kit value), then fades and is removed; it is also a fixed world size over the table (the
    user's bug report the same day: it scaled with the camera).
38. **The tools are meshes:** the user, on item 35's tools: "Ensure the tools have meshes". The CHOPSTICKS and SCISSORS
    held models are Blender meshes through brief 72's mesh pipeline (meshes builder, a family of their own), with the
    CHOPSTICKS cosmetics (item 36's converted tongs included) as finishes on the one chopsticks mesh; the user uploads
    them. Until the ids exist the tools use part-built stand-ins behind the same switch as the table items.
39. **Item 35's open points** (food's contract, food-74-tools b1302924f):
    - (a) the user: "Loads it into the chopsticks (Recommended)": with the SCISSORS out, a click on any food that is not
      a strip on the grill loads it into the chopsticks and the hotbar switches back to them.
    - (c) the user: "Owners only": the five converted chopsticks (item 36) are kept by their owners and no longer sold
      (a Catalogue field marks an item owner-only).
    - Director, keeping today's build: (b) rice loads a spoonful-sized morsel on the chopsticks (corrected 2026-11-18: before item 35 rice lifted one spoonful on the spoon, never the whole bowl, so the spoonful amount is today's build); (d) the table's laid
      chopsticks hide while the hand holds the pair (one pair); (e) the staff grill tongs keep their jade look by
      finish, not by the retired item id; (g) seats with no grill get CHOPSTICKS only; (f) the district shop's TONGS
      vitrine is not regenerated now (district_plan.py is frozen Python): it keeps its built look until the district
      generator's Rust port, and nothing may fail on the renamed ids meanwhile.
40. **A natural seated arm:** the user: "Help elaborate better IK arm movement when eating/seated. It looks quite
    unnatural being able to contort the arm. Maybe the arm only moves when it hovers over something that could be
    picked up or when placing down?", then chose "On hover over something usable". Seated: (1) the arm rests (elbow low
    and in, the tool held lightly over the plate) while the cursor is on nothing usable; (2) it eases toward an item
    the hand may pick up, or, holding something, toward a valid spot, while the cursor is on it, and back to rest when
    it leaves; (3) natural limits: the elbow bends down and out, never backwards, the shoulder within a forward cone,
    nothing past arm's length (out of reach is not usable); (4) eased motion, no snapping; (5) a bite stays an
    animation, never IK. Every limit and time is a Kit value. This replaces "the arm follows the cursor". No Play check for the arm (the user: "skip the IK arm playtest"): it lands on its offline tests. Reach (the director, keeping today's reach): a larger lean (Kit LeanMax) lets the arm cover the diner's whole setting; past that the arm stays at rest and a click still acts, the server judging reach as today.
41. **NPCs leave grill room:** at a grill shared with a player, NPC diners stop adding meat when it would leave fewer
    than 2 free slots (a Kit value), so a player can always lay a side; the user: "NPCs leave 2 spaces free
    (Recommended)".
