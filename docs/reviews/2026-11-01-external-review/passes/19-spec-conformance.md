# Pass 19: Spec conformance

I checked the code against the feature briefs 37, 38, 39, 36, 22, 24 and 34 and against `docs/DECISIONS.md`. Every scope inventory's spec checks are merged here, and I read the code myself for brief 37's player-visible answers that no reviewer covered. Most answers conform. The system passes already reported the known divergences (utensils, default dances, bottles on stand, MOON credit, muffle phase, trail in the club, brief 22 items 41, 43 and 44, the ghost tab). The new divergences share one root cause. Brief 37 was built against interfaces.md C1's spot set, but only the grill-table spots were ever written. So put back, the empty tag, the servers' tidy (at tablet places) and the scrap dish are unreachable. A few answers were never built at all: 5 as worded, 62's chopsticks, 68 and 103.

Abbreviations: SF = `studio/services/ServerScriptService/DalbitFood`, DF = `studio/services/ReplicatedStorage/DalbitFood`, Kit = `studio/build/Kit.luau`. "(scope)" means taken from that scope's inventory; "(X19)" means I read the code.

> Note from the review's editor: this pass originally carried three more findings (put back at tablet places and the rice bowl; the scrap dish; answer 103). The handoff triage reported the same defects in parallel as F1-17 and F1-60 in pass 1, the pass that owns the files, so those blocks were removed here and the table rows point to F1-17 and F1-60. X19-01 to X19-03 were renumbered from X19-03 to X19-05.

## Conformance tables

### Brief 37: food and drinks as tools (answers 1 to 146, items 1 to 6)

| Brief / answer or item | What it asks (short) | Verdict | Code site | Finding ID |
|---|---|---|---|---|
| 37/1 | Ready food and glasses are tools; bottles, strips, leaves, dishes stay hand-held | conforms (1c, 1d) | DF/ToolNames.luau:28-43; SF/EatHand.luau:116-123 | — |
| 37/2, 23 | A bite or sip per click; an emptied glass stays as an empty tool | conforms; the coupe is the exception | SF/ToolActs.luau:367-388; DF/ToolRules.luau:82-89 | F1-46 |
| 37/3, 52, 100 | Tools come along everywhere: streets, lifts, Sky Garden, ECLIPSE, rides | conforms. No zone gate in ToolServer, ToolActs or HandTools (X19 grep); rides as 1d | SF/CarriedItems.luau:2-7; SF/ToolActs.luau:627-637 | — |
| 37/4, 60 | At most 10; the 11th gets HANDS FULL, also from a TAKE prompt | conforms | SF/ToolActs.luau:210-220; Kit:11841 | — |
| 37/5 | Bite and sip play Roblox's free eat and drink animations; Swig; ToastRaise | diverges: bite and sip play the game's seated 6a clips | Kit:11890-11897, 10945, 8749-8754 | X19-02 |
| 37/6 | Put back (superseded by 18) | superseded | — | — |
| 37/7 | Toast only; feeding removed | conforms on Remotes.Hand; the legacy Act still feeds | SF/Eat.luau:169-180 | F1-04, F1-41, F2-13 |
| 37/8 | The head click is gone | conforms in behaviour; dead code remains | DF/HandIntent.luau | F2-13 |
| 37/9, 26 | The game's own 10-slot hotbar, Roblox backpack hidden, shown only while carrying | conforms (2c) | DF/Hotbar.client.luau:9 | — |
| 37/10 | Tools kept through respawn | conforms with edges; whether slot order should survive is can't tell (Q2) | SF/ToolServer.luau:303-315 | F1-45, F1-57, F2-24 |
| 37/11 | Backspace drop | conforms | DF/HandTools.luau:495-496; Kit:11905 | — |
| 37/12, 48 | Anyone may TAKE a drop (E prompt); tidied after 2 min | conforms; Nit on a spilled drink's prompt | SF/ToolDrop.luau:155-196 | F1-65 |
| 37/13 | Pour into a held-out glass | conforms | SF/HandServer.luau:233-241, 332-342 | — |
| 37/14 | Carried tools don't count toward YOU or TABLE | conforms by reading (X19): a carried entry leaves the table folder, and TableHolds counts only the table's entries | SF/CarriedItems.luau:5-7; SF/TableHolds.luau:2-12 | — |
| 37/15, 46 | Piece, wrap, side or rice in chopsticks, seen by others | diverges | SF/ToolActs.luau:301-302 | F1-15 |
| 37/16 | One hotbar for all gear; only food and drink count | conforms | Kit:11841; studio/club/ClubStickTool.luau:121-128 | — |
| 37/17 | With a tool out, every click eats except on your own table | conforms | DF/ToolIntent.luau:239-242 | — |
| 37/18 | Tool click on your table puts it back on a free spot; the table glows | conforms at grill tables. Bare-top click eats: can't tell (Q1). No put back at any tablet place; rice never | DF/ToolIntent.luau:201-222; SF/SettingSpots.luau:215-223 | F1-17 |
| 37/19, 75, 77 | Never goes off; kept after CHECK; lost on leaving | conforms | SF/CarriedItems.luau:2-3; SF/ToolServer.luau:337-341 | — |
| 37/20 | Picks become tools everywhere: grill tables, bars, lounges, carts, Sky Garden | conforms per b2 Play (bug 1 PASS at carts, bars, jeongja); not traced per venue | SF/EatHand.luau:197-235 | — |
| 37/21 | Sips feed Tipsy; tool bites count to the MEAL | conforms (X19): one SipAt per bite; the drink hook fires | SF/EatFood.luau:388; SF/EatDrinks.luau:278, 308 | F1-32 (attribution) |
| 37/22 | A glass stays in hand while dancing; food goes back to the hotbar | diverges for the DANCE panel's default dances; respawn edge | studio/player/EmoteList.luau:45; SF/ToolActs.luau:595-625 | F6-03, F1-45 |
| 37/24 | Bottles go back on the table when you stand | diverges | SF/EatFood.luau:655 | F1-14 |
| 37/25 | One bite per animation | conforms except a first-load Length of 0 | DF/ToolAnimPlayer.luau:122-125 | F2-34 |
| 37/27 | A phone tap bites, or puts back on your table | conforms in logic; the tap position is shifted | DF/ToolIntent.luau:245-259 | F2-01 |
| 37/28 | Burnt pieces: grimace bite; can go in the scrap dish | grimace conforms (Kit:11897, GrillAnim.burn); scrap dish not built | SF/ToolActs.luau:453-472 | F1-17 |
| 37/29 | Servers collect empties on tables | conforms at grill tables (4c); unreachable at tablet places | studio/npc/LifeTidy.luau:194-212; SF/ToolActs.luau:426-427 | F1-17 |
| 37/30 | No give action | conforms: Eat.give is only the tower's server-side hand-over | SF/ToolActs.luau:652-670 | — |
| 37/31 | A drop over a table is loose | conforms | SF/ToolDrop.luau:199-211 | — |
| 37/32, 96 | Toast raises whatever is out; toasting anywhere | conforms; the LeftAlt extra is unreachable | SF/EatDrinks.luau:743-757; DF/FoodClient.client.luau:718-734 | F2-38 |
| 37/33, 54 | Clink or tap on pick-up and put-back, nothing on a switch; sounds only, no particles | put-back conforms; pick-up sound diverges | DF/HandTools.luau:447-479; DF/ToolAnim.luau:13-14 | F2-12 |
| 37/34-45 | Hotbar look: 56 px slots, bite ring, keys, hover name, equipped state, EMPTY, no count, no hints, turn on hover, order, gear ring, phone scroll | conforms (2c); the order resets | DF/HotbarRules.luau, HotbarRing.luau, HotbarSlot.luau | F2-24 |
| 37/47 | A drop falls with physics | conforms | SF/ToolDrop.luau:213-261 | — |
| 37/49 | HANDS FULL is a toast pill above the hotbar | conforms (2c) | Hotbar | — |
| 37/50 | A dropped drink spills (servers wipe it) and lies empty | the spill conforms; servers never finish a wipe | SF/EatDrinks.luau:653-668 | F1-03 |
| 37/51 | Put away by the number key or the slot | conforms seated; an on-foot right-click places the tool | DF/HandClient.client.luau:595-608 | F2-11 |
| 37/53 | Food shrinks in steps; the slot model follows | conforms | DF/HotbarModel.luau:2-8 | — |
| 37/55 | Pour hover glow for the pourer only | conforms | DF/HandTools.luau:241-253 | — |
| 37/56 | Hidden in photo mode; stays above an open panel | conforms; the other panels' EdgeBox is pending (known, b2.md open items) | DF/HandClient.client.luau:222-224 | known |
| 37/57 | The mouse wheel keeps zooming | conforms | DF/HotbarRules.luau:23-24 | — |
| 37/58 | Gamepad: D-pad, R2, B | conforms; no gamepad pick-up (known "Not now") | Kit:11952 | known |
| 37/59 | Seated, the bite plays on arms, neck and head only | diverges slightly: the clips key the waist | studio/anim/README.md:141-142 | X19-02 |
| 37/61, 135 | One thing in hand | conforms on your own table; fails off its top | DF/ToolIntent.luau:227-231; Emotes.server:417-455 | F2-02 |
| 37/62 | Tools use the equipped MOON chopsticks and cup | chopsticks diverge; cups can't tell (not traced) | SF/EatHeldModel.luau:352-378 | X19-01 |
| 37/63 | Somaek | conforms; access gap | SF/ToolServer.luau:199-210 | F1-16 |
| 37/64 | Rice: the whole bowl in chopsticks, 5 bites, the empty bowl vanishes | 5 bites conforms (Kit:10931); no chopsticks; can't be put back | SF/ToolActs.luau:301-302 | F1-15, F1-17 |
| 37/65 | A tower coupe is a full glass tool | give conforms; put back diverges | SF/ToolActs.luau:413-416 | F1-46 |
| 37/66, 67 | Falls to the street; at most 10 drops per player | conforms | Kit:11842; DF/DropRules.luau | — |
| 37/68 | NPC diners use tools too, with the same animations | diverges: not built | studio/npc/LifeWalkers.luau:224-235 | X19-03 |
| 37/69 | No staff spawning | conforms: no STAFF panel or chat action makes food | studio/sky (panel sections) | — |
| 37/70 | Fold into a wrap in the same slot | conforms; a refused fold destroys the tool | SF/ToolActs.luau:474-505 | F1-44 |
| 37/71 | The grill takes a piece back | conforms | SF/ToolActs.luau:433-451 | — |
| 37/72 | The scrap dish takes any food tool | not built | SF/SettingSpots.luau:156-189 | F1-17 |
| 37/73, 141 | Table glow while holding a tool, at every table | conforms at grill tables; no glow on foot at tablet places (known, b2.md:98) | DF/HandTools.luau:294-349 | known |
| 37/74 | Sips: shot 1, beer, somaek and champagne 3, water 2 | conforms | Kit:10935 | — |
| 37/76 | Standing leaves table food; only tools come along | conforms | SF/EatFood.luau:655 | — |
| 37/78, 83 (sway part) | At tipsy 3 and 4 a held drink sways; reduce motion turns it off | can't tell (Q3): no held-drink sway code. TipsySway moves the upper torso and the walk stays under reduce motion | Kit:11663-11666, 8789 | — |
| 37/79 | MOON meal credit goes to the seating the food came from | diverges | SF/FoodMeals.luau:244-253 | F1-32 |
| 37/80 | The away timer runs as now | conforms | SF/FoodMeals.luau:486-488 | — |
| 37/81 | Servers tidy everywhere food is served | diverges at tablet places: no player empty is ever laid there | SF/ToolActs.luau:417-427 | F1-17 |
| 37/82 | LEFT-HANDED mirrors | own hand conforms; others' arms go wrong after a switch | DF/HandClient.client.luau:874-876 | F2-15 |
| 37/83 (hotbar part) | Hotbar models don't turn under reduce motion; bites still play | conforms | DF/HotbarModel.luau:9-10 | — |
| 37/84 | Instant bite; the server corrects | conforms | DF/HandTools.luau:366-376 | — |
| 37/85, item 3 | The plate bug is general; an offline test that fails before the fix | can't tell: no test names it, and history isn't in the bundle | — | — |
| 37/86, 89 | Delivery is laid at its spots; bar drinks land on the counter | conforms ("as now"; the lounger first glass is brief 23 answer 11's) | SF/SeatServe.luau:215-234 | F1-17 (no set-down after a pick) |
| 37/87, 88 | Emotes stow food; CHEERS TO ALL raises the glass | conforms; edge | studio/player/Emotes.server.luau:315-415 | F6-13 |
| 37/90, 91, 92 | One slot per item; drops are free; no busy display | conforms | SF/ToolStore.luau:86-88 | — |
| 37/93 | Any matching pour refills a held vessel | partial | — | F1-39 |
| 37/94, 130 | HoldFoodChest pose (and the left one) | conforms (ids in Kit.Npc.Anim per b2.md); reloaded at every equip | Kit:11888 | F1-59 |
| 37/95, 99 | No equip motion; a put back appears at once | conforms | DF/HandClient.client.luau:588-590 | — |
| 37/97, 98, 104 | Shared table food; access as now; the hand works standing | conforms | SF/HandServer.luau:157-215 | — |
| 37/101 | Eat anywhere seated | diverges at a seat with no table | DF/HandScene.luau:145-168 | F2-10 |
| 37/102 | Fix the pick-up bug first | n/a (process) | — | — |
| 37/103 | Your own order is always reachable | not built | SF/EatHand.luau:216-218 | F1-60 |
| 37/105, 107, 109, 111, 114 | Muffle levels, echo, reduce motion, photo mode, hiccup | conforms (6d) | studio/player/client/TipsyMuffleRules.luau:54-83 | — |
| 37/106, 113 | Everything and voice chat muffle | conforms (6d's "diverges once F6-32 bites" is withdrawn; see Corrections) | studio/player/client/TipsyMuffle.luau:5-10 | — |
| 37/108 | A chaser clears it as fast as the level | can't tell (Q4): a chaser never changes the level | studio/player/TipsyTracker.server.luau:13-14 | — |
| 37/110, 112 | Same everywhere; staff muffled too | conforms by reading (X19): no zone or staff test | studio/player/client/TipsyMuffle.luau | — |
| 37/115 | The muffle breathes with the edge sway | diverges | — | F6-24 |
| 37/116-123, 127-129 | Tipsy indicator | conforms (6d) | TipsyIndicator.client.luau | — |
| 37/124, 125, 126 | Decay 30 s; build-up 3, 2, 2, 1; settle 90 s | conforms | Kit:11616, 11644, 11648 | — |
| 37/131 | Glowsticks become tools | conforms (7a) | studio/club/ClubStickTool.luau:121-128 | — |
| 37/132, 133 | Taken food credits the eater; puddles clear in 2 min | conforms | SF/FoodMeals.luau (creditOf); SF/EatDrinkWorld.luau:126-130 | — |
| 37/134 | Indicator on touch sits above the thumbstick | partly | — | F6-25 |
| 37/136 | Swig on a click on nothing | conforms; beer weight diverges | DF/HandIntent.luau:124-128 | F1-12 |
| 37/137 | A held record never locks the table | conforms | SF/ToolActs.luau:672-716 | — |
| 37/138 | Onto a full spot: nothing happens | conforms in effect; spills that are never wiped make spots full for good | DF/HandTarget.luau:125-141 | F1-03 |
| 37/139 | A quick right-click lets go of a bottle | conforms; a right-drag edge | — | F2-35 |
| 37/140, 143 | Full spot, or one that can't take the tool: nothing | conforms | DF/ToolIntent.luau:214-221 | — |
| 37/142 | A portion per pick, visibly | conforms | SF/ToolActs.luau:285-289; DF/FoodActRules.luau:281-301 | — |
| 37/144, 145 | Seated food shows in hand; a held portion is a real piece | conforms by code; the live look is per b2 Play only | SF/EatHeldModel.luau:8-11, 398-400 | — |
| 37/146 | A portion tool's slot shows the MENU picture | conforms | DF/HotbarModel.luau:5-7 | — |
| 37 items 1, 4, 5 | Pick gives a Tool; the server owns tools; offline tests | conforms | SF/ToolWorld.luau:366-384; SF/tests/tool_acts.luau | — |

### Brief 38: the booking trail

| Brief / answer or item | What it asks (short) | Verdict | Code site | Finding ID |
|---|---|---|---|---|
| 38/1 | Brass chevrons about 2 apart, a slow flowing wave, still under REDUCE MOTION | conforms (4b; Kit checked) | Kit:13398 (Spacing 2), 13415 (Color = Kit.Display.LabelFrame); npc/client/TrailClient.client.luau:151-160 | — |
| 38/2 | Only each party member sees their own | conforms | studio/npc/HostTrail.luau:107-111 | — |
| 38/3 | Redraws from the feet; ends on sit, RELEASE, CHECK or leaving; hides off the floor | conforms | studio/npc/TrailRules.luau:146-171; HostTrail.luau:239-275 | — |
| 38/4 | Once ended, stays ended | conforms | HostTrail.luau:260-262, 285-293 | — |
| 38/5 | Shows only on the floors between desk and room; hides in the club, outside, on the street | diverges in the club. "It starts at the desk" vs answer 3's "from your feet": can't tell (Q5) | HostTrail.luau:269-271; Kit:13434 | F4-22 |
| 38/6 | The party is the booker plus joined players | conforms | HostTrail.luau:329-348 | — |
| 38/7 | CHECK through the meal-complete event | conforms | HostTrail.luau:298-326 | — |
| 38 item 1 | Pure trail rule with tests | conforms | studio/npc/TrailRules.luau; studio/npc/tests/trail.luau | — |
| 38 item 2 | Values in Kit, the brass from Kit.Display | conforms (X19) | Kit:13388-13436 | — |
| 38 item 3 | Reuse HostDesk's booking state | conforms | HostTrail.luau:329-348 | — |
| 38 item 4 | Hidden in photo mode | conforms | TrailClient.client.luau:151-153 | — |
| 38 item 5 | One Play check | can't tell (process; DIRECTOR-HANDOFF: in MOONLIGHT, not yet published) | — | — |

### Brief 39: the build version in the STAFF header

| Brief / answer or item | What it asks (short) | Verdict | Code site | Finding ID |
|---|---|---|---|---|
| 39/1 | `BUILD <count>  <sha8>`, small and dim, at the right of the header | conforms (X19: two-space GAP, 8 hex) | studio/sky/client/VersionText.luau:17-38 | — |
| 39/2, item 1 | A gitignored txt that Rojo maps to a StringValue | conforms (X19: .gitignore:6; the client folder is mapped) | studio/sky/client/PanelVersion.luau:82 | — |
| 39/3 | Capitals are fine | conforms | HudText upper-cases | — |
| 39 item 2 | Pure parse, nil for missing, empty or malformed; follows Changed | conforms (9a) | VersionText.luau:22-38; PanelVersion.luau:53-87 | — |
| 39 item 3 | Kit values, BUILD in the names table, no literals | conforms (9a) | PanelUi.WORDS.Build; PanelVersion.luau:44 | — |

### Brief 36: the HUD pass

| Brief / answer or item | What it asks (short) | Verdict | Code site | Finding ID |
|---|---|---|---|---|
| 36/1, 2 | Builders; no Play runs | n/a (process) | — | — |
| 36/3 | Montserrat Medium on screen; LabelFont in-world | conforms (6a, 2d) | studio/player/client/HudText.luau:137-140 | — |
| 36/4, 13, 14 | GUI-shape icons, stroke 1.6, big figure 56, glow as a second ring | conforms (6a; X19 TitleTextSize) | Kit:370, 374; EdgeDisc.luau:204-211 | F6-23 (visual caveat) |
| 36/5 | Photo plate near-black #0A0B0C at 95% | conforms (Kit.Display.PlateSolid) | Kit:445 | — |
| 36/6 | Always MOONLIGHT, never DALBIT in game text | conforms (X19 grep: only identifiers and a district block id) | Kit.Loading; sky/client/DroneConfig.luau | — |
| 36/7 | Live data; no invented shop items | conforms (X19: no ECLIPSE SPIN, HEART or SHINE in Catalogue) | studio/build/Catalogue.luau | — |
| 36/8 | Resting text at 55% | conforms | Kit:414 | — |
| 36/9 | SWITCH and JOIN lit; the other choice is the cancel fill | conforms (2d; party card per HUD review) | DF/PlaceCard.luau:49-64 | — |
| 36/10, 17, 21, 27 | HOLD stays; 3D cards; FOR STAFF and notches; GIFT TO plain white | conforms (3m, 2b) | — | — |
| 36/11 | Disc hover labels, MOON breathe and pulse, house prompts, English line, rails, tablet screen | conforms (6a, 6b, 2b) | EdgeDisc.luau:241-259; HousePrompts | — |
| 36/12 | Kept controls: LEFT-HANDED, STORM, LIGHTS, THROW, POSES, SOBAN ROOM, away timer | conforms (6a, 6b, 7c, 9a) | — | — |
| 36/15 | One prompt script draws every prompt | conforms (6b) | HousePrompts | — |
| 36/16 | SHAKE under SPEED, ECLIPSE only | conforms (7c) | DanceHud.client.luau:340 | — |
| 36/18 | The tablet stays sideways | conforms (2b panel 12) | TabletScreen | — |
| 36/20 | Drone STOP | conforms (9a) | Sky.server.luau:878-896 | — |
| 36/22 | YOUR ORDERS shrinks first; desktop keeps one card row | conforms on desktop; the "whole rows" claim fails | — | F2-16 |
| 36/23 | Long names shrink onto one row | conforms (2b) | — | — |
| 36/24 | On phones YOUR ORDERS folds to its heading | conforms; the list is shorter than one card | — | F2-16 |
| 36/25 | Tag on the picture's corner; CHAMPAGNE TOWER; English lines | conforms (2b; X19 menu name) | DF/MenuRows.luau:203-208; DF/MenuData.luau:328 | — |
| 36/26 | Player names in capitals | diverges for the gift toast | studio/player/client/MoonToast.luau:81-86 | F6-18 |
| 36 panel 04 | STAFF sections | conforms; SHOWING runs 1 s long | studio/sky/client/Panel*.luau | F9-02 |
| 36 panel 09 | AFTER DARK ghost tab | diverges, citing an unrecorded answer (Q6) | DF/MenuTabs.luau:145-161 | F2-43 |
| 36 panel 10, 12 | Rails; the tablet screen | conforms (2b) | — | — |
| 36 panel 14 | Lift HUD: 64 px door discs, 16 apart | diverges | studio/lifts/client/LiftHud.luau:284-296 | F8-09 |
| 36 panel 16 | Banner as the LED strip, in capitals | the event-night banner is mixed case | studio/sky/client/Banner.client.luau:153 | F9-07 |
| 36 panel 18 | Wordmark 달빛 MOONLIGHT | conforms (6a) | Kit.Loading | — |

### Brief 22: the food loop (player-visible items)

| Brief / answer or item | What it asks (short) | Verdict | Code site | Finding ID |
|---|---|---|---|---|
| 22/5, 23 | Grill timings, capacity 8 and 4 | conforms (2c) | Kit:10069-10137; GrillPiece.luau:170-203 | — |
| 22/10, 11, 12 | Two trays a trip; players' tickets first; a fourth lower server | conforms by reading (X19) | Kit:10177 (CarryTrays 2), 8901 (ServerLowerD); studio/npc/Kitchen.luau:56, 102 | — |
| 22/20 | Fire animation near the player, held under REDUCE MOTION | conforms on the main floor; diverges on the 13 lower grills | studio/build/Build/init.luau:2342-2347 | F13-06 |
| 22/22 | Near and far detail swap | conforms; a mild divergence | DF/TableDetail | F2-09 |
| 22/25 | Server grill pieces and how cuts look | diverges in the cut look | — | F2-08 |
| 22/27 | One seat per diner | conforms except a placeless diner on a held seat | SF/PlaceRules.luau:36-43 | F1-05 |
| 22/28 | Telling a diner table and seat; 3 min hold | conforms (1a, 2b) | SF/Setting.luau:888-891; MenuPanel:246-283 | — |
| 22/29 | SWITCH carries the place | diverges for the hand spots; card words conform | SF/Setting.luau:1390-1451 | F1-01 |
| 22/30 | Limits shown in the menu | conforms; "+ stops" is silent | DF/OrderBarRules.luau:308-327 | F2-17 |
| 22/31, 37 | Step words; basket kept | conforms | DF/MenuOrderRules.luau:163-168 | — |
| 22/32 | The tablet only for its diners | conforms | SF/FoodTablets.luau:168; DF/PlaceClient.client.luau:539-556 | — |
| 22/33, 36 | Lower tables numbered; empty tables hold the cutlery set only | conforms per DIRECTOR-HANDOFF ("live and published"); not verified in Build | — | — |
| 22/34 | The lit place is not permanent | conforms | DF/PlaceClient.client.luau:327-366 | — |
| 22/35 | The menu closes on leaving the seat | conforms seated; diverges when opened standing | — | F2-37 |
| 22/38 | One rule for moving your place | conforms; "seated" is counted as owners | SF/Setting.luau:1508-1509 | F1-18 |
| 22/39 | Menu spacing; chips in one scrolling row at 844x390 | can't tell (Q7). Prompt words in capitals hold at runtime only | SF/DoorWords.server.luau:26 | F12-04 |
| 22/40 | Empty places stay set | conforms | Setting showPieces 363-378 | — |
| 22/41 | Standing after CHECK ends the visit; ordering again | ending conforms; ordering again after CHECK diverges | SF/FoodHooks.luau:100-160 | F1-09 |
| 22/42 | Servers visibly carry trays | can't tell (needs Play; known b1/b2 tray items) | — | known |
| 22/43 | Pick and eat; CHEF once per piece; water's uses; flare, grime and scorch looks; tipsy levels | mostly superseded by brief 37. CHEF, water and looks diverge; timings, stew model, swig and tipsy levels (Kit:11663) conform | SF/FoodGrillHand.luau:184-198; DF/Grill.luau:419-451 | F1-06, F1-13, F2-03 |
| 22/44 | Order by tapping the device, no prompts | not built; can't tell if superseded (Q8) | SF/FoodTablets.luau:133-223 | F1-10 |
| 22/45 | Staff chat bubbles | conforms (4c) | studio/npc/LifeSpeech.luau:54-60 | — |
| 22/46 | Limits count what the table holds | conforms; gifts interact | SF/FoodMeals.luau:286-327 | F1-02 |
| 22/47 | Counter seat numbers | conforms in code; DIRECTOR-HANDOFF still lists it open (doc) | SF/Setting.luau:907-930 | — |
| 22/48 | Hotteok arrives as plates | conforms | DF/FoodRecipes.luau:193-209 | — |
| 22/1-4, 6-9, 13-19, 21, 24, 26 | Process, merge policy, build and visual detail | not reached (process or Edit-time) | — | — |

### Brief 24: NPC walking and formation

| Brief / answer or item | What it asks (short) | Verdict | Code site | Finding ID |
|---|---|---|---|---|
| 24/1, 2 | Warm start in a lift car; NoPath set-ontos | can't tell (needs Play); retry intent diverges | studio/npc/LifeWalk.luau | F4-38 |
| 24/3, 4 | Stair-railing line; plinth wedging | can't tell (layout and Play); the steering class conforms (4d) | studio/npc/NpcCast.luau (fits); NpcWalk.luau:696-720 | — |
| 24/5 | Keep right, wall buffer, avoidance, crowd mode, plain fallback | conforms except the follow lock | studio/npc/NpcManners.luau | F4-08 |
| 24/6, 8 | Lift-hall spots, two per door, 3.5 back, panels clear | conforms by reading; counts not checked | studio/npc/HouseRules.luau (lobbySpots) | — |
| 24/7 | Formations, slowest member's pace, dropped in crowd mode, entourage diamond | layout conforms; pacing diverges | studio/npc/NpcFormation.luau; NpcParty.luau:94-98 | F4-08 |

### Brief 34: area features (b3, b4 and b5 design notes)

| Brief / answer or item | What it asks (short) | Verdict | Code site | Finding ID |
|---|---|---|---|---|
| b3/1, 2 | Seated poses, for NPC diners too | conforms (6b; X19 DinerPoses header) | SeatPoseRules; studio/npc/DinerPoses.luau | — |
| b3/3 | Street soundscape under AMBIENCE | conforms (10s) | StreetSoundConfig.luau:51-87 | — |
| b3/4, b5/9 | Thunder reach, none in the club, after a second or two | conforms (10s) | WeatherSoundConfig.luau:77-103 | — |
| b3/5 | Drone hum and busker | conforms (10s) | WeatherSound.server.luau:100-117 | — |
| b3/6, b5/11 | Wet footsteps outdoors in rain | conforms; the threshold differs | WetSteps.luau:79-98 | F10-08 |
| b4/1, 2 | Staff LIGHTS row, works on event nights | conforms (7a, 9a) | ClubLights.luau | — |
| b4/3, 4, 5 | CO2 on every peak; confetti on event peaks, white plus accent, particles that vanish | conforms by header (X19) and 7b's README blasts check | studio/club/client/ClubBlasts.luau:1-16 | — |
| b4/6 | Throw: club only, 3 s, 30 max, 60 s glow, NPC throws | conforms (7a) | ClubThrowConfig.luau:7-21 | — |
| b5/1-5 | Drone show: when, sequence, colours, size, two swarms | conforms; item 4 superseded by the user's 600 | DroneConfig.luau; SkyDrones.luau:44-45 | — |
| b5/7 | One rain night in three is a storm | conforms (X19) | studio/sky/client/WeatherConfig.luau:24 | — |
| b5/8, 10, 13 | Softer flashes under REDUCE MOTION; misty dawn; street sky greys | conforms (9b) | SkyCycle.client.luau:343-360 | — |
| b5/12 | Two thirds umbrellas | conforms (10s) | StreetLifeConfig.luau:27-30 | — |
| b5/14, 15 | Busker: dusk to late, moon-pool north edge | conforms (10s) | StreetLifeConfig.luau:47 | — |
| b5/16 | Market vendor | conforms; the sizzle sits on EFFECTS | StreetLifeConfig.luau:69-107 | F11-07 |
| b5/17, 18 and city-screen placement | 10 s rotation, three towers, Lotus Star stacked letters; tag, attrs, Front, BuildNames | conforms (9b; X19 contract) | ScreenConfig.luau:37-40; studio/context/CityScreens.luau:6-8; studio/build/BuildNames.luau:425-428 | — |
| 34 ownership rulings | Street emitters in studio/sound; crossing chime and countdown; THROW server side validated | conforms (10s, 13b, 7a) | CarMotion.client.luau:95-108 | — |
| b5/6, 19 | Telescopes left alone; lift floor count dropped | n/a | — | — |

### DECISIONS.md and other briefs the code cites (from the inventories, plus X19 spot checks)

| Citation | What it asks (short) | Verdict | Code site | Finding ID |
|---|---|---|---|---|
| DECISIONS brief 37 follow-ups 1-10 | Answers 137-146 restated | as the brief 37 rows | — | — |
| DECISIONS brief 37 follow-ups 11, 13 | YOUR SHARE IS FULL; ONLY AT YOUR OWN TABLE | conforms (X19) | Kit:10642, 10671 | — |
| b29-11, b29-13, b29-20 | JOIN lead; DESK closes on walk-away; party led to the room | diverges; partly; gap on RELEASE | studio/npc/HostDesk.luau | F4-23, F4-46, F4-24 |
| b30-1, 4, 5, 13; b30-16 | Updraft edges and net; gust once per carry | conforms; diverges under exploit | Updraft | F6-04 |
| 5d-19 | Staff are group members; the server checks every request | conforms; rank risk | Sky.server | F9-19 |
| 5d-4, 9, 20, 36; 5q-b3-1; 6a-33, 34 | Music sync, footsteps, playlists, crossings | conforms (10s) | studio/sound, studio/streets | F10-02 (design) |
| 5d-22, 24, 31, 37 | Sky clock, stars, CYCLE | conforms (9a, 9b) | — | — |
| 16-15, 6e-23, dj-7 | Speed and shake sliders; shake waits for the gear | conforms; label text stale | DanceHudView.luau:285-301 | — |
| dj-8, dj-12 | Gear values; id-0 steps left out | idle conforms; non-idle id-0 steps diverge | DjGear.client.luau:120-135 | F7-22 |
| 10b | Lasers never aim down | conforms (7b) | RaveRig:541-559 | — |
| 5o-33, 39, 41, 44, 45; b26-1 to 18 | Lifts | conforms; the fade and reduce-motion strip diverge | LiftDisplays.luau | F8-15, F8-10 |
| 6a-31, 32, 35; 24-2 | stepOut, retryWait | conforms (4d) | LifeWalk.go | — |
| 16-16 | Glowsticks file name | conforms (13c) | emit.py:27 | — |
| 5g-18 | Fresh-tree builds | diverges from the later user answer | studio/context/BuildRoot.luau:5-6 | F13-14 |
| 6c decisions 17, 18 | MEAL toast +5 | can't tell (Q9) | ProfileRules.luau:547-561 | — |
| 6c decision 22 | MOON at leave | diverges at leave | — | F3-01 |
| rules.md "Asset names" | Plain upload names | diverges in build_anims | studio/anim/build_anims.py:62-81 | F13-20 |
| Brief 18 items 14-51 (club), 25 (clubbers near booth) | Club life and show | conforms except booth places after the first stint | LifeClub.luau:242 | F4-16 |
| Brief 23 answer 11, item 14 | Lounger first glass; card held out | conforms | SeatServe.luau:215-234; CelebGrip | F1-51 (hand-over target) |
| Brief 25 answers 1, 3; item 9 | MOON rules | conforms; item 9 by design | ProfileRules | F3-11 (UX) |
| Brief 26, 27, 28 | Lift numbers, sticks wash, no sit prompts while seated | conforms | — | — |
| Brief 29 item 7, item 9, answers 5, 6 | Re-pick when the table is taken; RELEASE unassigns | 4a conforms; the walk isn't halted | LifeWalk.luau:344-374 | F4-49 |
| Brief 31 dip (items 19, 112) | Dipping | diverges since brief 37 | DF/ToolIntent.luau:201-222 | F2-36 |
| Brief 35 answers 1-8 | Hand selection by the cursor | conforms on desktop; tap and arm diverge | DF/HandClient.client.luau | F2-01 |

## Findings

### X19-01  Equipped MOON chopsticks never show on a held utensil (answer 62)
- Severity: Low
- Angle: Spec
- Confidence: Confirmed
- Where: studio/services/ServerScriptService/DalbitFood/EatHeldModel.luau:352-356, 362-381 (the utensil model is built from Kit sizes and finish only); SF/Setting.luau:111-112 (the flair lives as FlairId on the place's Utensils entry, which the hold never reads); SF/HeldUtensil.luau:1-7
- Scenario: A player buys titanium chopsticks in the MOON shop. They show on the table, where the place's Utensils entry wears the FlairId. When the player takes a morsel, wrap or spoonful as a tool, the utensil in hand is EatHeldModel's house pair, built from `Kit.Food.Eat.Chopsticks`. No FlairId reaches it, so neither the player nor anyone else sees the bought chopsticks (answer 62: "tools use the player's equipped MOON chopsticks ... everyone sees them"). Pieces, sides and rice have no utensil at all (F1-15). Whether a glass tool wears the CUP cosmetic depends on the carried copy keeping FlairId; I didn't trace that.
- Evidence: EatHeldModel.luau:353-355, 378
  ```
  		chopsticks = V.Chopsticks,
  		tools = Kit.Food.Hand.Tools,
  		bowl = Kit.Food.Setting.Pieces.Spoon,
  			local p = part(s.name, Vector3.new(W, W, L), base * CFrame.new(s.across, 0, -L / 2), finish[1], finish[2])
  ```
- Fix direction: Pass the owner's Chopsticks flair (Setting.flairOf) into the held utensil and build it through TableDetail.wear like the table piece; fix it together with F1-15.
- Related: F1-15; Catalogue.PartSlots CHOPSTICKS (studio/build/Catalogue.luau:66).

### X19-02  Tool bites and sips play the seated diners' table clips, not Roblox's own eat and drink animations (answer 5), and they move the waist (answer 59)
- Severity: Low
- Angle: Spec
- Confidence: Likely. The ids' source is confirmed in Kit; the clips' motion is from studio/anim/README.md, since the .rbxmx files aren't in the bundle.
- Where: studio/build/Kit.luau:11890-11897 (UseAnims Bite and Sip are Kit.Food.Eat.Anims'), :10945 (bite = "Eat", sip = "Drink"), :8749-8754 (Kit.Npc.Anim Eat and Drink are "the 6a animations ... uploaded by the user, group-owned"); studio/anim/README.md:141-142
- Scenario: Answer 5, confirmed in the second interview, says "a food bite plays Roblox's own free eat animation (by id, no upload ...); a sip from a glass or cup plays Roblox's free drink animation". The code plays the game's seated-diner clips instead. The Drink clip "takes a glass from the table, drinks with the head tipped back, sets it down", so a player sipping a glass tool on the street or in a lift reaches down to a table that isn't there. Both clips key the waist, where answer 59 says arms, neck and head only. No DECISIONS row records the change.
- Evidence: Kit.luau:11892, 11896-11897 and 8749
  ```
  	-- and the sip the diners' own (Kit.Food.Eat.Anims), a burnt piece the burnt-piece reaction; played at UsePriority,
  		Bite = Kit.Food.Eat.Anims.bite,
  		Sip = Kit.Food.Eat.Anims.sip,
  	-- the 6a animations (studio/anim/README.md, uploaded by the user, group-owned); an id of 0 is skipped. The club's
  ```
- Fix direction: Point UseAnims.Bite and Sip at Roblox-owned eat and drink ids, or a hand-held upper-body clip, as answer 5 says. Otherwise record the user's yes to the 6a clips.
- Related: F2-34 (the same clips' first-load Length).

### X19-03  NPC diners don't use tools (answer 68): a seated NPC's bite is an animation with nothing in hand
- Severity: Low
- Angle: Spec
- Confidence: Confirmed
- Where: studio/npc/LifeWalkers.luau:217-237 (guestIdle: the bite is `overlay(npc, anim)`); studio/npc/Machine.luau:340-344; there is no Tool or held-food code under studio/npc (grep). The NPC side calls only Eat's pick, drop and toast (F1-41).
- Scenario: Answer 68 says "NPC diners use tools too, with the same animations, so the room reads alike". Seated NPC guests play Eat, FirstBite or FedEat overlays at random activity picks, with no food or glass in hand and nothing leaving the table. A player eating a held piece beside an NPC party sees the NPCs mime chopsticks to an empty plate. b1.md and DIRECTOR-HANDOFF record answers 29 and 81 for the NPC area, but not 68, and no code cites it.
- Evidence: LifeWalkers.luau:232-235
  ```
  			elseif anim == N.Anim.Eat then
  				anim = C.FedEat[S.rng:NextInteger(1, #C.FedEat)]
  			end
  			overlay(npc, anim)
  ```
- Fix direction: Have an NPC's Eat or Drink pick lift a portion or its glass through Eat.pick, hold it for the clip and lay it back, or record answer 68 as deferred in b1.md.
- Related: F1-41 (Eat's stale NPC API), F6-26 (NPCs never drink through the tracker).

## Corrections to system findings

No system finding is wrong as far as I checked. Four corrections to the reviewers' working notes:
- **6d inventory, answers 106 and 113** ("diverge once F6-32 bites"): F6-32's High claim was REFUTED on re-check (MixerGraph holds the Wires strongly, MixerGraph.luau:112-127), and it is now Low and Speculative. With the chains alive, 106 and 113 conform.
- **4c inventory, answer 81** ("conforms by design"): overstated. At tablet places no player empty is ever tagged, so nothing reaches LifeTidy (F1-17).
- **2a inventory, answers 70-73** ("conforms"): true of the client branch only. No Scrap spot is ever written, so answer 72 can't happen (F1-17).
- **1c inventory, answer 64** ("conforms"): the 5 bites conform, but the bowl rides no chopsticks (F1-15) and can't be put back (F1-17). The 1d inventory's "diverges" is the right verdict.

## Questions for the maintainers

1. Answer 18 says a put back goes to "the spot under the cursor or else the nearest", and answer 140 says "to eat, click away from the table". With a tool out, should a click on a grill table's bare top (no spot) eat, as now (b2's call, no DECISIONS row), or go to the nearest free spot?
2. Answers 10 and 43: should hotbar slot order survive a respawn (F2-24)?
3. Answers 78 and 83: is the held-drink sway meant to be the TipsySway torso loop, and should it stop under REDUCE MOTION (the walk currently stays)?
4. Answer 108: a chaser never lowers the level (TipsyTracker.server.luau:13-14), so what should "clears it as fast as it clears the level" do?
5. Brief 38 answer 5's "it starts at the desk" against answer 3's "from your feet": should the trail show before the player reaches the desk?
6. Brief 36 panel 09: where is the user answer that hides AFTER DARK instead of ghosting it (F2-43)?
7. Brief 22 item 39's single scrolling chip row at 844x390: is it superseded by brief 36's menu-fit answers?
8. Brief 22 item 44 (tap the device, no prompts): still wanted, or superseded by README §31's prompts?
9. 6c decisions 17 and 18: should the toast +5 count only during a MEAL?
10. Answer 5: keep the game's 6a Eat and Drink clips for tool use, or switch to Roblox-owned clips?
11. Answer 68: is it deferred? Nothing records it.

## Coverage

- **Read in the code (X19):**
  - SF/SettingSpots.luau 1-231 (full)
  - DF/ToolIntent.luau 100-262
  - SF/ToolActs.luau 205-225 and 280-479
  - DF/Spots.luau 1-175
  - SF/EatHand.luau 195-235
  - SF/EatHeldModel.luau 1-45 and 348-442
  - DF/ToolHit.luau 1-40 and 100-140
  - SF/ToolHold.luau, HeldUtensil.luau, CarriedItems.luau, TableHolds.luau and DF/HotbarModel.luau, ToolAnim.luau (headers)
  - SF/EatFood.luau 678-692; SF/Setting.luau 107-114
  - studio/npc/LifeWalkers.luau 205-284; Machine.luau 336-344; DinerPoses.luau header; HostTrail.luau 260-275
  - studio/player/client/TipsyMuffle.luau header; studio/sky/client/VersionText.luau (full); WeatherConfig.luau:24; studio/club/client/ClubBlasts.luau header
  - studio/context/CityScreens.luau header; BuildNames.CityScreens; Catalogue slots; DalbitProfile ProfileFlair header; Profile.server.luau 800-812; DF/MenuData.luau:328
  - Kit sections: Food.Eat 10898-10945, Food.Tools 11841-11952, Npc.Anim 8749-8792, Tipsy 11616-11676, Party.Trail and Rooms 13360-13436, Spot.Capacity 11366-11372, Npc ActTime/JobRoles/StaffAct 9486-9502, Display 374/445, 10642-10682, CarryTrays 10177, ServerLower 8861-8901
  - .gitignore; default.project.json DalbitSky
- **Greps:** Scrap, ScrapDish and TableItems.spot writers; flair or FlairId in the food code; Tool use under studio/npc; sway, tipsy and held-drink coupling; citations of answers 62, 68, 78 and 103; DALBIT in game text; storm chance; TraysPerTrip; PlayerLead.
- **Docs read:** briefs 37, 38, 39, 36, 24, 34 (full); brief 22's item list plus items 10-12 and 33-43; the b3, b4 and b5 design-note item lists (b4 items 3-6 in full); interfaces.md C1 (495-520); DECISIONS "Brief 37 follow-ups" (2219-2260); b2.md 25-115; DIRECTOR-HANDOFF (full); b1.md brief 37 lines; studio/anim/README.md rows 141-145.
- **Taken from inventories without re-reading the code:** every row marked with a scope (1a-1d, 2a-2d, 3m, 4a-4d, 5, 6a, 6b, 6d, 7a-7c, 8a, 8b, 9a, 9b, 10s, 13a, 13b, 13c, 14) unless also marked X19. I spot-checked several such rows and all matched the code: HANDS FULL (ToolActs.luau:210-220), drop limit 10 (Kit:11842), Sips (Kit:10935), Rice 5 (Kit:10931), Decay 30 and Settle 90, trail Spacing 2 and Floors (Kit:13398, 13434), VersionText GAP.
- **The 10s and 13b inventories** were finished during this pass; both are included (brief 34's sound and street items, 13b's README and DECISIONS rows).
- **Not reached:**
  - brief 22's process and Edit-time items (1-4, 6-9, 13-19, 21, 24, 26) and the build-side check of items 33 and 36;
  - brief 24 items 1-4, which need Play;
  - brief 36 panels against their spec screenshots (visual);
  - whether the carried glass copy keeps the CUP FlairId (answer 62's cup half);
  - DECISIONS.md end to end: only the rows the code or the inventories cite;
  - briefs outside REVIEW_INSTRUCTIONS §4.3, except where an inventory cites them.
