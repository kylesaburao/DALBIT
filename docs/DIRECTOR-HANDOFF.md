# Director handoff

The director's live state, so a new or compacted director session can carry
on. The role is described in `docs/DIRECTOR.md`. Update this file when the
user asks the director to stop, or before the session ends or compacts.

**Last updated:** 2026-10-31 ~10:20, before the director's compaction (main 013bd91).

## Live state (2026-10-31): read this first

- **Sessions (this run):** director `k-bbq-roblox-93` [35e13e]. builder1 [9b711a] (TestPlace, 34874), builder2 [51b158] (TestPlace2, 34873), builder3 [468df0] (TestPlace3, 34875), builder4 [c5672b] (TestPlace4, 34876), builder5 [f08d06] (TestPlace5, 34877). `design1` [5662cb] is the user's design session (ran the 6b and 6c interviews; the user stopped it from building: it stays design only). The director subscribes to each builder's idle notice.
- **MOONLIGHT holder:** 6b1. Write order, revised by the director to expedite: (1) builder3 trench, done and saved; (2) builder3 B1 service lift, sill and 150 casing, holding now; (3) builder2 b2-food merge and runtime (no zone rebuilds); (4) builder1 A5 live setting, the scrolls (brief 21 items 14 and 17) and the booster seats (brief 22 item 16). Then 6b2 (builder4), then 6c (builder5; its merge deletes EventsHud, after which the director restarts 34872 and the user reconnects, brief 25 answer 2). Brief 26 (lift car numbers and smooth arrows) goes to builder3 as scripts. Brief 24 items 3-7 (builder5) are scripts. The user granted +2 subagents per builder (2026-10-31). No time estimates (BUILDER.md).
- **Saves:** the user saved after builder3's booths (brief 20). builder1's decor swap will need a save when it releases.
- **Briefs:** 19 done and reviewed (pass). 20 done (booths live, 9f01e08; NPC seating run passed; review pass). 21 (builder1, HWA lower decor, items 1-13: centre column L benches and ledge, A1 "pair" lounge, B1 partial wrap, west A2 standing-drinks nook plus library corner with the aging cabinet and soju fridge moved to the core's south wall, tea alcove 4 seats, byeongpung art screen, 8 art panels, smoked-bronze glass bar (new Palette SmokedBronze) and the lit brass door frame with a BAR plaque, user-approved in TestPlace) building now. 22 (6b1 food loop, builder2; stage A groundwork on branch b2-food; stage B from design1's addenda; items 7-12: split, Food animations, more food detail, two trays a trip, players always first, a fourth lower server ServerLowerD; 8 new Palette meat colours). 23 (6b2, builder4: celebrities, cart at x 179.9-191 y 36-46, bar tablets, 181 stop, champagne tower, GlassHold; items 7-8 approved). 24 (builder5, NPC NoPath: cause found in Lifts.arrive/Life arriveStep; fix on 24-builder5). 25 (6c, builder5: 6c1 saving and shop now, 6c2 shifts after 6b1's jobs).
- **6b1 split (brief 22 item 7):** builder2 core loop, trays, ceramics, tablet, interfaces owner; builder3 the working service lift and car (SVC_LIFT, lock change) and the communal trench (from builder4's notes, docs/detail-notes/6b1-service-lift-notes.md on 23-builder4); builder1 A5's live table setting after brief 21.
- **Designs:** docs/detail-notes/6b-design.md (decisions 1-74, all settled) and docs/detail-notes/6c-design.md (1-33).
- **User actions:** USER_REQUIRED_ACTIONS.md (the user's request). Ready now: the 15 Food animations (ServerStorage.DalbitAnims.Food; ids go to builder2). Coming: Celeb (builder4), Shop (builder5; the user named it), the UMBRA FOUND badge (builder5 needs its id).
- **Rojo:** six serves, all connected, no disconnects allowed (the user: "If a disconnect occurs, consider the ROJO connection lost"; docs/ops/rojo.md). 34872 main into MOONLIGHT plus the auto-pull loop (every 15 s); test places on 34873-34877 from detached checkouts ~/Documents/MOONLIGHT/k-bbq-roblox-testplace{,2,3,4,5}; they move only by fast-forward with no deletes or renames (check `git diff --name-status --diff-filter=DR`). The regen loop for testplace.project.json runs from the director's scratchpad regen_tp.py (all five places); a new director re-creates it (copy default.project.json with servePlaceIds pinned per place). These background processes belong to the old director session; if they died, restart serves only with the user's explicit yes.
- **New rules this run:** seating floats off walls (rules.md); no manual tests by the user (scripted second participants); propose, don't defer (no "builder proposes" leftovers); no Rojo disconnects.
- **The place is MOONLIGHT** (placeId 104997607967276; renamed by the user). Roman DALBIT became MOONLIGHT in game text and docs (DECISIONS rn-1, main 143a6ca, Kit.fitLine fix 1626efd); 달빛 and Dalbit-daero stay; code identifiers, the DALBIT group and the GitHub repo keep their names.
- **How the user works:** saves at Edit save points the director asks for, with a push notification for every reconnect, save or question; AskUserQuestion with one surface per question; lean gates; Play tests on Sonnet, but the user judges motion live; expedites by subagent budget; no needless simulation once a check has answered its question.

## Where the rest is

- How to take the role, the loop and the rules: [`DIRECTOR.md`](DIRECTOR.md).
- Procedures by topic (Rojo, the place, reviews, compaction, pause): [`ops/README.md`](ops/README.md).
- Earlier live states, the 2026-10-29 pause, the phase-by-phase log and past
  reviews: [`DIRECTOR-HANDOFF-history.md`](DIRECTOR-HANDOFF-history.md).
