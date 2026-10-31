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
- In progress: item 10, A1's lounge pocket (four lounge chairs round a low table off the bench's open
  side, floor lamp, art panel, floating). Measured, nothing drawn:
  - The A1 pocket is x 5-42, y 5-38.5. The column is r 8 at (20,20), with the bench front at r 10.5 on
    its NE half.
  - The pocket's only entrance is the 6-wide gap x 36-42 at y 40, in its NE corner. The path from it runs
    down the east strip and along the north strip to the shelf targets (20.5, 35.5) and (9.5, 33.2).
  - A 4-chair club group (12.2 square), or even a compact one (8.8 square), can't stand 6 off the bench
    front (r >= 16.5) without blocking that entrance path. With no bench at all it still can't meet
    CLEAR_COLUMN (r >= 14) in the NE corner.
  - Best fit found: two CLUB chairs (4 x 4) side by side along the glass bar's west glass in the SE
    (x 36.5-40.5, float 1.5; the first a piece gap north of the planter at 40-42, 5-7, the second
    ending near y 19, r 16.5). They face west toward the bench across a 6 aisle, with a small side table
    and a floor lamp between them. That's 2 chairs, not 4.
  - Next: draw it, check it, crop it, and tell the director the 4-chair group doesn't fit (numbers above),
    offering this or other options.
- Waiting on: the user's OK on the A1 crop (item 10); then the director's MOONLIGHT release after
  builder3.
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
- Next action: draw the A1 option in render_plan.py, run both checks, crop A1 (x 0-46, y 0-44), and send
  the director the crop with the numbers.

## Tools (scratchpad, not in the repo)
zoom.py (lower-plan zoom renderer), dump.py (lower obstacles/targets in a box), scan.py (arc slice clearance),
walkmap.py (width-w walkability map) in the session scratchpad. Recreate them if they are lost: each is a few
lines importing render_plan.py.
