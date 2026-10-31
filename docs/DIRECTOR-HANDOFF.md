# Director handoff

The director's live state, so a new or compacted director session can carry
on. The role is described in `docs/DIRECTOR.md`. Update this file when the
user asks the director to stop, or before the session ends or compacts.

**Last updated:** 2026-10-31 afternoon, before the director's compaction (main at or after 7a2da830).

## Live state (2026-10-31): read this first

- **Sessions:** director `k-bbq-roblox-93` [35e13e]. builder1 [9b711a] (TestPlace, 34874, the checkout is detached on branch a5-b1 at abfa49b, so it moves forward only to commits containing a5-b1), builder2 [51b158] (TestPlace2, 34873), builder3 [468df0] (TestPlace3, 34875), builder4 [c5672b] (TestPlace4, 34876), builder5 [f08d06] (TestPlace5, 34877; the checkout is at e6bb7f22, origin/24-spots). design1 [5662cb] is design only.
- **MOONLIGHT:** saves done after the trench and after B1. Holder now: builder2's 6b1 follow-up (main 471b7d37 synced: B2 menu, B3 panel, the check, item 20 ember fire, item 23 spots, the DalbitShared symlinks, proven under rojo 7.7.1 on throwaway serves). builder2 re-runs Build.motion (a place write), then a read-only Play check, then **ask the user to save**. Next: builder1 turn 4 (branch b22-16-booster). It rebuilds Main/Dining, EastWing/Dining, Lower/Rooms, Lower/HwaOpen, Portal/Terrace, the root TerraceGrill_162_64, Lower/Communal (builder3's ember FlickerTag 9dc3f38c) and Lower/HwaDecor (scrolls), each trial diffed against live and swapped only if every difference is expected. It carries the booster seats (item 16), the scrolls (brief 21 items 14 and 17), the Cabinet/Pedestal pit cut (item 20 z-fight), Kit.Finish.GrillWell rgb(48,48,50) (item 24) and the soban SettingOf. Save. Then builder2's item 22 merge (TableItems and TableDetail, client-side detail; builder1's A5 SettingRecipes on a5-b1 8b7a12a), then 6b2 (builder4), then 6c1 (builder5: its merge deletes EventsHud; the director restarts 34872 and the user reconnects; the test places can't fast-forward past the delete, so raise reconnecting them then).
- **Live in MOONLIGHT:** brief 21 decor (review passed: no real defects); the trench (11 DalbitGrill sections); B1 service lift (rising doors, 150 casing, sills); 6b1 stage A food loop (check passed: 75 grills, real car, peak 210,648 parts before item 22); brief 24 items 1-2.
- **Briefs and answers since the last handoff:**
  - 21: items 14-17 (calligraphy fixed as real Hangul: 달빛아래, 밝은달밤, 달이뜬다, 보름달빛; the nook chairs at 1.5 accepted as an exception).
  - 22: items 13-25. 13: 6c hooks. 14: the cap risk accepted, now replaced by 22. 15: the A5 centre. 16: booster seats. 17: rising doors. 18: 150 casing. 19: the menu (icons, SIGNATURE plus 8 showpieces, places, REFILL BANCHAN as a free menu item, gyeran-jjim in a ttukbaegi). 20: grill z-fight, Ember rgb(200,72,28) and a subtle fire animation. 21: 2-tops get 3 banchan. 22: full detail near you (DetailRadius 50, one server slab per piece). 23: Mix capacity, 4/8/6, PieceScale 0.75. 24: dark well plate. 25: slab.
  - 23: answers 9-10 (LaserRed for UNBROKEN; card colours in Kit.Celeb.CardStyles).
  - 24: items 3-7 (stair-rail and plinth jams; manners: keep right, 2-stud wall buffer, avoidance, crowd mode in ECLIPSE, the lobby rows and bar queues; lift-hall waiting at the assigned car; group formations). builder5's full-Evening Play run is running in TestPlace5.
  - 25: answers 1-6. 1: EVENTS folds into the MOON panel. 2: delete EventsHud with a reconnect. 3: STAFF get everything free. 4: shop dances mixed into CLUB/HARD. 5: the boutique unit approved, the vitrine in the 151 NE corner. 6: the table runs north-south, about 15-16 x 3; builder5 is re-cropping.
  - 26 (builder3, scripts): lift car numbers 1-6 and S, 호기 and 층, the call LED above the buttons with a locked assignment, smooth rounded-triangle arrows, Lifts.assignedCar(floor, dir) for builder5. Both slices are running.
  - 27 (builder1, scripts): glowsticks follow ECLIPSE's wash colour inside, UvViolet outside.
- **User actions:** none open. Every animation id (Food, Celeb, Shop) and the UMBRA FOUND badge 272749317585306 are in USER_REQUIRED_ACTIONS.md Done. One LiftUnload duplicate upload (85477088676797) is unused.
- **Open:** the live Envelope.GlassLower* coplanar overlaps (154, a drift from main), to assign after 6b1. The 81 s lower tray wait, which builder2 is checking.
- **Rojo:** six serves connected (34872 main into MOONLIGHT plus the auto-pull loop; 34873-34877 test places); regen_tp.py loop in the director's scratchpad. Move test checkouts only after checking ancestor, no D/R, project unchanged, then curl 200. Builders never move checkouts.
- **Rules this run:** seating off walls; no manual user tests; propose, don't defer; no Rojo disconnects; no time estimates (BUILDER.md, memory); +2 subagents per builder granted; Build code merges to main only at the builder's MOONLIGHT turn (builder1 and builder3 each slipped once; no harm).

## Where the rest is

- How to take the role, the loop and the rules: [`DIRECTOR.md`](DIRECTOR.md).
- Procedures by topic (Rojo, the place, reviews, compaction, pause): [`ops/README.md`](ops/README.md).
- Earlier live states, the 2026-10-29 pause, the phase-by-phase log and past
  reviews: [`DIRECTOR-HANDOFF-history.md`](DIRECTOR-HANDOFF-history.md).

## Publish (2026-10-31)

The user published MOONLIGHT with main at d20c6985 synced. That includes 6b1, item 22's table detail, A5's
settings, the seat batch (brief 22 items 27-29, 32), briefs 24, 26 (items 1-8), 27 and 28, and the
seal, byeongpung and joints turns. Not in it: brief 26 items 9-11, brief 22 items 30-31 and 33,
briefs 29 and 30, 6b2, 6c1.
