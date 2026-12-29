# Brief 91 item 1 construction review

**Offline pass.** I found no reproducible player-facing blocker in `ff9fe28c8..022fb8a88` against item 1 and answers 3–7. This verdict covers the source and the checks below. Live acceptance remains open.

## What I verified

I reviewed the diff from the delivery checkout at `022fb8a88e1bb5ec011dcd9b17aa1e68505a1a7f`. `git diff --check ff9fe28c8..022fb8a88` was clean. The implementation keeps the house core on its measured bearing and places the hall on the upper axes. The façade generator finds the existing backing for each opening and trims matching room and glazing elements. The package switch controls the construction registry, new lift destinations and outlook cuts. Palette, Finish and Lighting definitions were untouched. The only gate-tree change is the approved detached union and pivot support in the offline mock.

I ran the rack and room tests directly with `luau`. I ran the other five named Luau tests through stdin using their header inputs, the repository's `kit_source.py` and an in-memory wrapper with relative requires resolved from each test directory. This kept the checkout read-only.

| Check | Result |
| --- | --- |
| `studio/build/tests/data_centre.luau` | Core corners and datums matched. All 16 piers passed the clearance check. Both 6- and 12-stud floods reached their specified targets. The 6-stud test also sampled both faces of every run and the engineering positions. |
| `data_centre_frame.luau` | 1,751 mock frame parts anchored and locked, post seats matched the tower page, five outlooks and the suspension checks passed. |
| `data_centre_decks.luau` | 28 linked surfaces including 21 walk rectangles, five lounge pans, apron and link. 101 exposed edge intervals. Four flights of nine rises each. Nominal clear widths of 12.73 studs on the walk and 12.53 on the stair, with 7.84 studs over the intermediate rest. |
| `data_centre_racks.luau` | 123 runs, 1,694 cabinets, 27,104 cabinet parts by template. |
| `data_centre_rooms.luau` | 113 lounge seats distributed 23/20/22/32/16 and five distinct appliances. The fixture fronts face the approach with over 2.2 m reserved ahead. |
| `studio/lifts/tests/liftfields.luau` | 24 passed, 0 failed. Includes six passenger seams, the walk landing, kitchen service isolation and the two-stop shuttle. |
| `studio/sky/tests/teleport.luau` | 18 passed, 0 failed. Includes filtering house chips and staff destinations to built lobbies. |

I ran `render_plan.build()`, `clearance_report()` and `walk_report()` with Python bytecode disabled. The SVG matched byte for byte. All 2,916 column pairs cleared the minimum and all 151 main and 183 lower targets were reachable. I compared `export_luau.main()` output in memory with the tracked Plan after the sandbox refused a file-descriptor output path. All bytes matched, covering 578 constants and 334 targets. These are the existing restaurant checks. The GUST checks above cover the separate study.

I traced the lobby paths through LiftBanks and the existing destination focus, client loading acknowledgement and bounded arrival wait in LiftCars. The six passenger cars serve 152 NARAE at Y 122. The local bank serves WALK and RACKS at Y 122 and Y 104. The stair uses collidable slopes under decorative treads. The local bank takes no NPC tickets. The terminals and drink machines are physical fixtures. No AI or ordering dependency was added.

## Evidence limits

I did not use Studio, inspect captures, run broad suites or rerun the delivery gate. The rectangle and mock checks cannot establish avatar passage through the angled sill, seat poses, actual union appearance, exterior sightlines, HUD fit, streaming timing or return rides. The union mock follows the first operand only. Live snapshot comparisons, locks, joints, anchoring outside the mocked frame, stray parts and the place-wide part cap remain outside this verdict. No live performance or publication claim follows from these counts.
