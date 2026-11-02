# Brief 37: food and drinks as tools, and the plate bug (next session)

Status: answered, for the NEXT director session (the user, 2026-11-01: "Document pivot for next session"). Areas
(the next session's director routes them to whichever builders own these areas then): food and ordering
(DalbitFood: Hand, Eat, EatDrinks, TableItems, the hand client), the main part; NPCs and staff (`studio/npc`
Service) for the servers' tidying (answer 29); the ECLIPSE club and dance sessions for the dance hand-off (answer
22); player features (`studio/player`, emotes) for answers 87 and 88. Not started.

## The pivot (the user, 2026-11-01)

"Instead of clicking on character head to eat, picking up a directly consumable food item or drink, equips it as a
player ROBLOX gear/tool. A player can switch between the different food/drink tools to consume them. A player can
have at most 10 food/drink tools. Reuse existing roblox eating/drinking animations."

## The bug (the user, 2026-11-01)

"There is a bug where when clicking on the table with a picked up food item, the food item does not appear on the
plate."

## The user's answers (2026-11-01)

1. **Which items become tools:** ready food and drinks: cooked pieces, wraps, sides, morsels, rice, spoonfuls,
   glasses and cups (Hand.ITEM Piece, Wrap, Side, Morsel, Rice, Spoonful, Glass, Cup). Not tools, they stay
   hand-held as today: raw strips on the grill (tongs), lettuce leaves (wrapping), stems, the soju and beer
   bottles and the water bottle (pouring), dishes and photocards.
2. **Consuming:** each click (the tool's Activated) while the tool is out takes one bite or sip, keeping today's
   bite counts (Kit.Food.Eat.Bites). Finished food vanishes. An emptied glass or cup goes back on the player's
   table, empty, ready to refill.
3. **Leaving the table:** tools come with the player anywhere in the building (walk around eating and drinking).
4. **The limit:** at most 10 food and drink tools. Picking an 11th is refused with a short toast, HANDS FULL;
   eat something or put one back first.
5. **Animations** (the user: "Use whatever makes sense. Combine our animations with roblox animations"; the mix
   below confirmed in the second interview): a food bite plays Roblox's own free eat animation
   (by id, no upload; Roblox-owned, nothing for the user to upload); a sip from a glass or cup plays Roblox's free
   drink animation; the game's Swig stays for the bottle; the game's ToastRaise is the toast.
6. **Put back:** yes, superseded in its detail by answer 18.
7. **Feeding and the toast:** toast only. The toast (T) raises whatever tool is out. Feeding another diner is
   removed.
8. **The head click goes:** picking ready food or drink equips it as a tool at once; eating is the tool's click.
   The head and near-edge mouth target (brief 35's mouth) is removed.
9. **Hotbar:** the game's own, in the HUD look (brief 36's components): a row of up to 10 glass slots at the
   bottom, each with the item's turning 3D model (the MenuCard model path) and its bites left, keys 1 to 0;
   Roblox's default backpack is hidden.

## Second interview (the user, 2026-11-01)

10. **Respawn:** tools are kept through a reset, fall or respawn.
11. **Drop:** a food or drink tool can be dropped anywhere (Roblox's Backspace drop).
12. **A dropped item:** anyone can walk up and pick it up as their own tool (an E prompt, the house prompt look);
    left alone it's tidied away after 2 minutes.
13. **Pour into a held glass:** anyone holding a bottle at the table can click a diner's held-out glass tool to pour
    into it, as with a held glass today; an empty glass tool refills this way.
14. **Order limits:** carried tools don't count toward the YOU or TABLE limits; once picked up an item no longer
    counts.
15. **In hand:** with its utensil, as the hand holds them today: a piece, wrap, side or rice in chopsticks, a
    spoonful on a spoon, a glass or cup in the hand.
16. **One hotbar for all gear:** glowsticks and any other tools sit in the same glass hotbar (answer 9); only food
    and drink count toward the 10.
17. **The click with a tool out:** every click eats or drinks, except on the player's own table (answer 18). To
    pick another item with the hand, put the tool away first (its hotbar key or slot).
18. **Put back** (the user: "Exception to back on the table. Tool out can click on the table, and the table itself
    does the glow effect"): with a tool out, the cursor over the player's table makes the table glow (the hand's
    outline glow, brief 35), and a click there puts the tool back on a free spot that takes it, the one under the
    cursor or else the nearest; the tool leaves the backpack.
19. **Never goes off:** carried food and drinks keep until eaten, put back or dropped; they're lost only when the
    player leaves the game.
20. **Everywhere:** ready food or a drink picked anywhere (grill tables, bars, lounges, carts, the Sky Garden)
    becomes a tool, by the same rules.
21. **Unchanged:** sips still feed Tipsy, and tool bites and sips count toward the MOON meal (Kit.Food.Meal).

## Third interview (the user, 2026-11-01)

22. **Dancing:** a glass or cup stays in hand while dancing (the DANCE panel or ECLIPSE); food goes back to the
    hotbar until the dance ends.
23. **An emptied glass or cup stays as an empty tool** in the hotbar until it's refilled from a bottle (answer 13),
    put back on a table or dropped; at the player's table it can go straight back. This replaces answer 2's "goes
    back on the player's table".
24. **Bottles and the water bottle** (hand-held, not tools) go back on the table when the player stands.
25. **Pace:** one bite or sip per animation; a click during one is ignored, the next is taken once it ends.
26. **The hotbar shows only while the player carries something:** it appears with the first tool at the bottom
    centre and hides with none; it sits above the order bar when that's open, never over it.
27. **Phone:** a tap anywhere takes a bite or sip, except on the player's table, where it puts the tool back
    (answer 18); a tap on a hotbar slot switches or puts away.
28. **Burnt pieces** become tools like any piece, eaten with a grimace reaction instead of the usual bite (an
    existing animation or expression; no upload); they can still go in the scrap dish.
29. **Servers tidy:** NPC servers collect empty glasses and cups left on tables on their rounds (`studio/npc` Service);
    dropped items still clear after 2 minutes on their own.
30. **No giving:** to share, a player drops a tool near someone, who picks it up; there's no give action.
31. **A drop over any table** lands as a loose item (the E prompt, cleared after 2 minutes), never as that table's
    food.
32. **Toast:** the player raises whatever tool is out, even an empty glass or food; with nothing out, an empty hand.
33. **Sounds:** the game's existing soft sounds: a clink for glasses and cups, a tap for food on pick-up and put-back,
    nothing on a switch.

## Tool UI interview (the user, 2026-11-01)

The hotbar of answers 9 and 26, in the HUD spec's look (brief 36's components and Kit.Display values):

34. **Slots are 56 px rounded squares** of the house glass with 12 px corners (not the edge column's round discs).
35. **Bites left: a ring that empties.** The slot's 2 px ring is split into one segment per bite or sip; eaten
    ones drop to 20%.
36. **Key labels:** a small 12 px number (1 to 0) at the slot's top edge on keyboard; hidden on phone and gamepad.
37. **The name on hover**, as the discs: a 28 px glass pill above the slot on hover, and above the equipped slot for
    2 s after a switch.
38. **The equipped slot:** its remaining segments lit to full white; no movement, no fill. Others rest at 40%.
39. **An empty glass or cup:** the model at half strength, every segment at 20%, and a small EMPTY under it.
40. **No count readout:** nothing shows how many of the 10 are carried; only the HANDS FULL toast at 10.
41. **No control hints** while a food or drink is out.
42. **The model turns on hover only:** a still three-quarter view, turning while the cursor or a finger is over it,
    as the menu cards do.
43. **Order:** a new item takes the first free slot from the left; dragging a slot onto another swaps them.
44. **Gear:** glowsticks' slot ring is the DANCE violet; other gear the plain ring; gear has no bite segments.
45. **Phone:** the same 56 px, scaled by the HUD's usual UIScale; the bar shows as many slots as fit and scrolls
    sideways for the rest.

## Fifth interview (the user, 2026-11-01)

46. **Others see** the held tool with its utensil and the bite or sip animation; no name labels or bars over the
    player.
47. **A dropped item falls with physics** (it tumbles where it lands; no outline). This sets answer 12's look.
48. **Its prompt** reads E | TAKE plus its name (TAKE SOMAEK), in the house prompt look.
49. **HANDS FULL** is the house toast pill just above the hotbar, for 2 s, with the soft refusal tick.
50. **A dropped drink spills:** it leaves the game's existing spill puddle (servers wipe it) and lies there as an
    empty glass anyone can take.
51. **Putting away:** the same number key again or a click on its slot, as Roblox tools work; no extra key.
52. **Anywhere:** tools work everywhere the player can go: streets, lifts, the Sky Garden, ECLIPSE.
53. **Shrinks in steps:** food empties in steps as today and a glass's drink level drops with each sip; the slot's
    model shows the same.
54. **Bite feedback:** the game's existing soft bite and sip sounds only; no particles.
55. **Pour hover:** a held-out glass glows with the hand's soft outline for the pourer only.
56. **Hidden in photo mode** like every HUD; with a panel open the hotbar stays, above the order bar or panel bottom.
57. **The mouse wheel keeps zooming;** it doesn't cycle tools.
58. **Gamepad:** D-pad left and right step through the bar, the right trigger takes a bite or sip, B puts the tool
    away.
59. **Seated:** the bite or sip plays on the arms, neck and head only.
60. **At 10, a TAKE prompt still shows;** pressing it gives the HANDS FULL toast.
61. **One thing at a time:** picking a bottle puts any tool away; equipping a tool sets a held bottle back on the
    table.

## Sixth interview (the user, 2026-11-01)

62. **Cosmetics:** tools use the player's equipped MOON chopsticks and cup cosmetics; everyone sees them.
63. **Somaek:** with a full soju shot out, a click on a beer glass on the player's table, or one another diner holds
    out, drops the shot in and makes somaek; the empty shot glass stays in the hotbar. (An exception to answer 18:
    on a beer glass the click mixes rather than puts back.)
64. **Rice:** the tool is the whole bowl, carried with chopsticks, 5 bites; the empty bowl vanishes.
65. **Champagne tower:** a glass taken from the tower is a glass tool, full; the tower shows the gap.
66. **Falling off:** a dropped item that rolls off the junction falls all the way and lies on the ground district
    street, cleared after 2 minutes like any drop.
67. **Drop limit:** at most 10 dropped items per player lying around; an 11th removes that player's oldest.
68. **NPC diners use tools too,** with the same animations, so the room reads alike (the NPCs area).
69. **No staff spawning:** staff order and pick like everyone.

70. **Wraps:** with a cooked meat tool out, a click on a lettuce leaf on the player's plate folds them into a wrap,
    which becomes the equipped tool (3 bites) in the same slot.
71. **The grill takes a piece back:** with a cooked piece out, a click on the grill puts it back on; it carries on
    cooking and can burn.
72. **The scrap dish takes any food tool** clicked on it, which leaves the hotbar.
73. **The table glow:** with a tool out and the cursor over the table, the whole table top shows a faint outline and
    the spot where it will land glows bright with its ghost, as the hand does now.
74. **Sips:** a soju shot 1, a beer, somaek or champagne glass 3, a water cup 2.
75. **After CHECK** the player keeps carried tools; CHECK only clears the table.
76. **Standing up:** food left on the table's spots stays there; only picked tools come along.
77. **Leaving the game:** carried tools are lost and nothing is saved (as answer 19).

78. **Tipsy:** at tipsy 3 and 4 a held drink sways with the player; nothing spills on its own.
79. **MOON meal:** bites of food that came from the player's seating count toward its meal wherever they're eaten.
80. **Away timer:** runs as now; carried food doesn't hold the seat.
81. **Servers tidy everywhere food is served:** grill tables, bars, carts, lounges and the Sky Garden (extends
    answer 29).

82. **LEFT-HANDED:** tools and their animations mirror to the left hand, as the reaching arm does now.
83. **Reduce motion:** hotbar models don't turn on hover and the tipsy drink sway is off; bite animations still play.
84. **Instant bites:** the click plays the bite at once on the player's screen; the server checks and corrects in
    the rare case it refuses.
85. **The plate bug is general:** treat it as any table and any food; the fix covers all.

86. **Delivery stays on the table:** servers lay an order at its spots, as now; the player picks.
87. **Emotes:** as dancing (answer 22): a drink stays in hand, food is put away until the emote ends (the player
    features area).
88. **CHEERS TO ALL** with a drink out raises the real glass; without one, the empty-hand version.
89. **Bar seats:** the bartender's drink lands on the counter in front of the player, as now; the player picks it.

90. **One slot per item:** identical items never stack; each has its own slot and bites.
91. **Drops are free:** a dropped drink's puddle doesn't count toward the spill penalty; only pour overflows do.
92. **No busy display:** the slot shows nothing during a bite; its segment drops when the bite lands.
93. **Any matching pour refills a held vessel:** water into a cup, soju into a shot glass, beer into a beer glass,
    as on the table (extends answer 13).

94. **Hold pose:** relaxed at chest height, forearm bent and the item held loosely in front; not Roblox's
    straight-arm pose.
95. **No equip motion:** a tool appears in hand at once, as Roblox tools do.
96. **Toasting anywhere:** players toasting within a few studs of each other raise toward the middle and hear one
    clink, as the table toast does.
97. **The table's food is shared:** anyone seated at the table can pick any of its food or drinks, as now.

98. **Access as now:** today's table access rules carry over (Open tables within reach yes, other parties'
    Assigned tables no).
99. **Put back appears at once:** the tool leaves the hand and appears on the spot; no arm reach.
100. **Rides keep tools:** lift rides and the updraft keep whatever the player holds and carries.
101. **Eat anywhere seated:** loungers, benches, the club rail; the upper-body bite plays (answer 59).

102. **The pick-up bug is fixed first, on its own,** before this brief's work (DIRECTOR-HANDOFF.md, the deferred
     bug), so the tools start from picks that work at every serving spot.
103. **Your own order is always reachable:** what the player ordered can be picked from their seat however far it
     was laid; other items use today's reach.
104. **The hand works standing** at a counter or cart within reach, as at an Open table.

## Tipsy muffles audio (the user, 2026-11-01: "expand the drunk state to also start muffling the audio")

Areas: tipsy (`Tipsy.luau` and its effects, the NPCs and animation area; `TipsyTracker` in `studio/player`) and
sound (`studio/sound`, the mixer). Levels are Kit.Food.Tipsy's: TIPSY, MERRY, WOBBLY, SPINNING.

105. **From MERRY, stronger each level:** TIPSY no muffle; MERRY a slight dulling; WOBBLY clearly muffled;
     SPINNING heavily muffled, like hearing through a wall, still recognisable.
106. **Everything muffles:** every sound the player hears, UI clicks, toasts and their own bite and sip sounds
     included. Only the tipsy player hears it.
107. **A soft echo at SPINNING** joins the muffle; nothing else changes.
108. **Eases in and out** over a few seconds when the level changes; a chaser or water clears it as fast as it
     clears the level.

109. **Reduce motion turns the muffle off** (and the echo); no new switch.
110. **Same everywhere:** one muffle per level in every place.
111. **Photo mode clears it:** sound is clear while in photo mode, and the muffle eases back on leaving it.
112. **Staff are muffled** like everyone.

113. **Voice chat muffles too,** still understandable at SPINNING.
114. **The hiccup muffles** like the rest.
115. **The muffle breathes with the tipsy edge:** it swells and eases slightly in time with the screen edge's sway
     (off with reduce motion, answer 109).

## Tipsy indicator (the user, 2026-11-01: "There should also be a subtle minor indicator for the tipsy/drunk state")

Area: player features (`studio/player`, the HUD beside the tipsy edge of brief 36 panel 17), reading the tipsy
level from the tipsy area. In the HUD spec's look (brief 36 components, Kit.Display values).

116. **A tiny glass glyph with 4 dots:** a drawn glass from the HUD icon set with four dots under it; one dot
     lights per level.
117. **Bottom-left corner,** at the screen margin, clear of the disc column, the hotbar and the order bar.
118. **Only while tipsy:** it appears at TIPSY (level 1) and fades out when the last level wears off.
119. **A thin draining ring** round the glyph drains over the decay period (Kit.Food.Tipsy.DecayPeriod) until the
     level drops, then refills for the next.
120. **Small and quiet:** an 18 px glyph at resting strength (55% white), 4 px dots, no glass panel behind it; lit
     dots full white.
121. **A brief brighten** to full for a second as a dot lights or goes out; no sound; off with reduce motion.
122. **Not interactive:** no hover or tap label.
123. **Hidden in photo mode** like every HUD.

Revision (the user, 2026-11-01: "I want the ring to also be a tipsy level indicator rather than a pure timer
indicator. The ring shows the level of tipsy which degrades with time or increases with drinks"). Replaces 118 and
119:

127. **The ring is a continuous tipsy meter:** empty is sober, full is SPINNING; it rises with each counted drink and
     drains smoothly as levels wear off (and as shots below TIPSY settle), not a per-level timer.
128. **The 4 dots stay:** they mark the whole level reached (TIPSY to SPINNING); the ring shows the smooth amount.
129. **Shown from the first counted drink:** the indicator appears as the ring starts filling below TIPSY, and fades
     out when fully sober.

Second round (the user, 2026-11-01, all recommended):

130. **Hold pose:** a new keyframed hold animation, HoldFoodChest (and HoldFoodChestLeft for LEFT-HANDED), in
     `studio/anim/out/tools` (the folder the user named) for the user to upload.
131. **Glowsticks become tools** (the ECLIPSE club's work, after the hotbar lands) so they show in the hotbar with the
     violet DANCE ring.
132. **Taken food:** bites of another player's dropped food count toward the eater's MOON meal.
133. **Puddles** from drinks dropped away from any serving spot clear on the same 2-minute timer as dropped food.
134. **The tipsy indicator on touch screens** sits just above the thumbstick area; on desktop it stays bottom-left.
135. **One thing in hand** (the user, 2026-11-01): glowsticks or a drink, not both; taking out the glowstick tool
     puts a held drink back in the hotbar and the reverse, so answer 22's glass in hand while dancing holds only
     with glowsticks off.
136. **Swigging a held bottle** (the user, 2026-11-01): bottles stay hand-held, so with the head click gone, a click
     on nothing while holding a bottle takes a swig; a click on a glass still pours; other empty clicks stay silent.
137. **The seated "drink that isn't a tool" was a bottle** (the user, 2026-11-01, reporting "when I pick up a drink,
     it doesn't become a tool but my character is holding it ... I also can't interact with anything else on the
     table. I have to reset my character", in the published game, seated at their own table). Bottles stay hand-held
     (answer 1); the fix is the recovery so a held record without its Tool or hold can never lock the table.
138. **A held glass or bottle clicked onto a full spot: nothing happens** (the user, 2026-11-01: "Nothing happens -
     no refusal, no placement, no UI hint"). No tick, no auto-return, no hint.
139. **Letting go of a held bottle stays as is** (the user, 2026-11-01): a quick right-click puts it back; no R key,
     no new hint.
140. **A food or drink tool clicked onto a full spot of your own table: nothing happens** (the user, 2026-11-01: "Both
     do nothing"), for food and drink alike; not moved to the nearest free spot. To eat, click away from the table.
141. **The table shows the hover highlight while you hold food or a drink** (the user, 2026-11-01: "to make it clear
     that you should not click on the table when eating/drinking, the table should have the same highlight effect. The
     issue at least right now for the circle table downstairs is it never seems to have a visual indicator"). Hovering
     a table's spot or top while holding a tool highlights it the same way as other hover targets, at every table,
     the lower floor's circular table included.
142. **A plate or dessert is picked a portion at a time, visibly** (the user, 2026-11-01): each pick takes one
     portion and the plate visibly shrinks one step every pick (6 picks empty it); a stew pot gets a portion count so
     it runs out too.
143. **A tool clicked onto a free spot that can't take it does nothing** (the user, 2026-11-01), like a full spot.
144. **Seated food not appearing in the hand is general** (the user, 2026-11-01: "jjigae food item also doesn't appear
     in hand when seated, so it's a general issue"), with bingsu.
145. **A held portion is a real piece of the dish** (the user, 2026-11-01): a small piece built by the same recipe the
     table uses (noodles, a pajeon wedge, bingsu ice, stew) on the spoon or chopsticks, shrinking as it's eaten; never
     the utensil's steel finish.
146. **A portion tool's hotbar icon is the item's MENU picture** (the user, 2026-11-01), the same dish model the MENU
     shows.

## Tipsy timing (the user, 2026-11-01: "Explain the tipsy level durations I think it's too long right now")

124. **One level wears off in 30 s** without a counted drink (Kit.Food.Tipsy.DecayPeriod 30, was the user's "each 3
     min"): SPINNING to sober in 2 minutes. The indicator's draining ring (answer 119) follows it.
125. **The build-up stays:** Steps 3, 2, 2, 1 shots, the drink weights and the quick-drink factor unchanged.
126. **Drinks below TIPSY linger longer** (the user, 2026-11-01, asked because 30 s periods meant drinks more than
     30 s apart never built up): shots below TIPSY fade after a longer settle, about 90 s, so ordinary paced drinking
     still builds to TIPSY; each reached level still drops every 30 s, and SPINNING still clears in 2 minutes.

## Bottles become tools (the user, 2026-11-01, next session)

The user: "any drink that takes the form of a soju-like bottle does not become a tool on pick-up. It seems to abide to
the legacy behaviour of object in-hand that must be clicked on character head to consume. I want the drinks taking
the soju-bottle form to become tools, like the soju shots and beer glasses. Soju-like bottle is inconsistent and
following the wrong behaviour." These replace answers 1 (for these bottles), 24, 61, 136, 137 and 139 where they
differ.

147. **The soju and beer bottles are tools** (recipes SojuBottle and BrownBottle: Soju, Grapefruit Soju, Yuja Soju and
     the beer order's bottle). Picking one equips it as a tool, as a glass does. The steel water bottle stays hand-held,
     the table's pouring bottle.
148. **A bottle tool's click: swig or pour.** A click on nothing takes one swig with the game's Swig animation (answer
     5), stepping its fill down; a click on a diner's held-out glass tool pours into it (answer 13).
149. **An emptied bottle tool vanishes**, like finished food; nothing refills a bottle.
150. **Bottle tools work like glasses:** they come with the player when they stand, count toward the 10 (answer 4), and
     T raises them for the toast. Answers 24 (bottles go back on standing) and 61 (one thing at a time, for these
     bottles) no longer apply to them; their hand-held bottle paths are removed for these two recipes, not left live.
151. **A bottle tool clicked on a glass on the player's own table pours into it** (the user, 2026-11-01), with today's
     pour access rules, as well as into a diner's held-out glass (answer 148).
152. **A part-full bottle tool is put back like any tool** (the user, 2026-11-01): a click on a free drink spot of the
     player's own table sets it down (answer 18); a full spot does nothing (answer 140).
153. **A dropped part-full bottle tool spills and is gone** (the user, 2026-11-01): nothing is left on the floor,
     matching answer 149; answer 50's empty vessel to TAKE applies to glasses only.

## Items

1. Picking a tool item (answer 1) through the cursor hand gives the player a Tool for it and equips it; the
   hand is empty again.
2. Answers 2 to 125 as written (a later answer replaces an earlier one where they differ).
3. The plate bug: find why a held food clicked onto the table doesn't appear on the plate, fix it, and add an
   offline test that fails before the fix.
4. Server owns the tools (create, count, bites, return to table); the client never makes one.
5. Offline tests for the rules (which kinds are tools, the limit of 10, bites, put back, an emptied glass going
   back), the gate, the full suite, merge to main (runtime; Rojo carries it to MOONLIGHT).
6. One Play check per the session's rules then.

Standing rules: never change `HttpEnabled`, never load code over HTTP; no gate tampering; no `:: any`; plain asset
names; the name is always MOONLIGHT; no middle dot; no new symlinks, deletes or renames under mapped paths.
