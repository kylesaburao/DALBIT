# Brief 21 notes: HWA lower decor (builder1)

## Live state (updated 2026-10-31)
- Phase / step: brief 21, plan stage. v3 plan (items 1-9) is drawn and the director has it; item 10 (A1
  lounge pocket) is being fitted and not yet drawn; items 11-12 (smoked-bronze bar glass, lit brass door
  frame) are recorded below and wait for the build stage.
- HEAD: see `git log -1` on branch brief21-b1-r3 (worktree ~/Documents/MOONLIGHT/k-bbq-roblox-19-builder1),
  pushed. It is main merged into the v3 plan (7cc2b6e) plus these notes. From here on merge main in, don't
  rebase: the earlier branches brief21-b1 (0844955) and brief21-b1-r2 are stale, kept because a force-push
  needs the user's yes.
- Place: nothing written. No MOONLIGHT or TestPlace writes yet this brief; MOONLIGHT waits for the
  director's release after builder3's booth build.
- Done this phase (all in plans/render_plan.py, both checks passing, Plan.luau exported):
  - Column wraps: B2 L benches in the four inside corners (legs COL_CROSS_BENCH_SET short of the arm ends),
    north-arm ledge; A1 bench -45..135 and ledge 135..315; B1 benches 5..55 and 110..135 and ledge
    210..315 (partial wrap: the user's OK, item 6).
  - 8 hanging art panels (COL_ART_PANELS) plus A2's (WEST_NOOK_PANEL), each with a picture light.
  - The tea alcove (TEA_ALCOVE, one riser): one soban (TEA_SOBAN, 5 x 8, long axis north-south) in the
    middle, 4 cushions east and west, 7.3 of platform behind each row (item 9: seating off the walls).
  - The art screen (ART_SCREEN) on the core's south face east of the core door.
  - The west nook at A2 (items 7-9): ledges east -30..30 and west 150..210, two high-tops in the south
    corners, two cognac reading chairs in the north corners WEST_NOOK_FLOAT (1.5) off the walls with side
    tables (discs) and lamps, library shelving on the south room wall only.
  - The aging cabinet and soju fridge moved to the core's south face west of the core door (item 8). The
    build's vitrine face for the aging cabinet must change from "S" to "N" (Build/init.luau ~2473, ~4188).
  - wraps_report (render_plan.py): furniture to every wrap bench or ledge >= CLEAR_AISLE, plus the alcove,
    screen and lane rows.
- Item 10 (A1 lounge pocket): two options drawn, both passing (A1_LOUNGE_OPTION in render_plan.py, "glass" in the
  file; set "pair" to render the other). Four chairs don't fit: the pocket's NE entrance aisle to the north shelves
  and CLEAR_COLUMN leave a strip about 6.5 wide east of A1, and a four-chair group needs about 12 square.
  - "glass": full bench; two chairs side by side 1.5 off the bar glass facing the bench (aisle 6.03), side table
    between, floor lamp.
  - "pair" (recommended to the director): bench 30..135, ledge -45..30; two chairs face to face across a round low
    table, 3 off the glass, 6 off the ledge; lamp on the table's glass side.
  - Crops sent to the director (scratchpad a1-glass.png, a1-pair.png). After the pick: delete the other branch of
    A1_LOUNGE_OPTION (keep the chosen constants), re-run checks, re-export.
- Waiting on: the user's A1 pick; then the director's MOONLIGHT release after builder3.
- After brief 21 (brief 22 item 7, main 2f8eeff): 6b1's live table setting (A5, decision 43) and the trays and
  ceramics (decision 40), built against builder2's interfaces. (builder4 has the cart and the 181 stop, brief 23.)
- Answers received not yet in DECISIONS (record at the build's merge; the source is brief 21 on main):
  - Items 1-5: the brief's answers.
  - Item 6: "Partial wrap is fine".
  - Item 7: "West side columns with nothing in this should be a sort of cozy nook for standing drinks",
    "And library seating".
  - Item 8: "Move cabinet and fridge".
  - Item 9: "In general, moving all furniture to hug the wall is bad form…" (now in rules.md).
  - Item 10: "The bottom left column is still empty".
  - Item 11: "Also darken the lower level bar glass walls", chose "Smoked bronze". Glass bar walls and door
    become warm smoked-bronze glass; the user's yes to change that glass's Finish or add a Palette entry.
    Build it with the decor; send one TestPlace capture before the MOONLIGHT build.
  - Item 12: "Also add an accent around the door frame, because it's easy to miss", chose "Lit brass
    frame". A brass portal frame round the glass bar's double door, a thin warm LED line in the inner
    reveal, and a small backlit BAR plaque above. In the same TestPlace capture as item 11.
- Next action: on the user's A1 pick, settle the option in the plan; on the release, build (items 11-12 first in
  TestPlace with one capture to the director).

## Tools (scratchpad, not in the repo)
zoom.py (lower-plan zoom renderer), dump.py (lower obstacles/targets in a box), scan.py (arc slice clearance),
walkmap.py (width-w walkability map) in the session scratchpad. Recreate them if they are lost: each is a few
lines importing render_plan.py.
