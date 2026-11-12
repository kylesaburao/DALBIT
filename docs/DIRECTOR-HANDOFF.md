# Director handoff

## Live state (2026-11-12, 11:20, before compaction)

**DO NOT DISCONNECT ROJO** (the user, 2026-11-12 11:25: "DO NOT DISCONNECT ROJO. I will not be able to fix it for a few
hours"): no `places.sh stop`, no serve restart, no checkout move that needs one, and no landing of a range where a folder
vanishes (the folder check must print nothing; such a range waits for the user). Nothing may ask the user to reconnect.

**One director this session** (the user: gameplay "Fold it into this session"); M1-HANDOFF's gameplay is this seat's.
**Usage cut** (the user, 11:05, 54% of the window used: "Critical path only" until the 11pm reset): only item 30 runs.
**GUST first** after item 30 (the user: "Focus on the gust tower first since it carries MOONLIGHT").
**Model rule** (builder.md): builders and every implementer on Opus; Fable only as design subagents for fine physical
detail; Sonnet for playtests, studio reads, judges. Part cap 750,000 (rules.md).

**Places** (all connected; serves and auto-pull up): MOONLIGHT 34872 (main); TestPlace2 34873 b5's, at
b5r-64-doorsturn 8f46de1b6, building Stadium and Below for item 30's test; TestPlace 34874 g2's (437c09ff6); TestPlace3
34875 g4's (cdfaaee59). MOONLIGHT's Source-size check after E5 clean (only the old DalbitDistrict_Pre5o leftovers).

**Running (message by name; ids for after compaction):**
- ITEM 30 DONE and LIVE (2026-11-12, main a8927c925; writer turn: diffs as expected, gates PASS; place 398,551 parts;
  tower Play in MOONLIGHT 9/9 PASS). Next pass: NEEDLE lift call panel stand point (NoPath), gradeParts over the hall,
  the section stamp (build.md step 2, b4), the partial walks/guards, interface-parity.
- b6 ab5ce2de653d4d6f3 (was critical path): item 30 on b6-64-item30 (30.3 lifts turned, portals cut, service doors, pits;
  joint build from the accepted drawing, casings to the real column tops; check rows) -> towers --write and expected
  diff -> MOONLIGHT turn (with b5's Stadium and Below) -> tower Play in MOONLIGHT. Fitout skeleton (b6-64-fitout) lands
  if close; no fan-out.
- b5 af2b8aa1429b8c658: TestPlace2 Play PASSED (36 leaves at OpenPivot, three joints closed, NEEDLE service lift in the
  moved shaft, no errors); b5r-64-doorsturn afdb39e3d held for the one turn with b6; Below heads fact on main 346eb3026.
  GUST's service-lift group re-placed (the user: "Rebuild the lift area now", then "Accept the new spot"): fact on main
  3ee2c277b; turn branch b5r-64-doorsturn 9da0ba2a0 (joint closure, 36 leaves, both moved lifts, b3's doors runtime 65 B
  only); folder check from TestPlace2's HEAD prints nothing. Next: b6's final pages -> b5r-64-tp2 -> TestPlace2 build -> the
  Play I clear with captures of the Below openings (the user: "Show me first") -> the user's look -> the joint turn.
  Idle: Site Stage B waits on b6's facts/towers.json; PR2 (3b28f45c2, ready), P14b and the rest after the reset.
- Idle: g2 ae09cc290e56c466a (fix round 4 landed 065b6b7d6, ebea90022, 9c6028a15, 22a4d86cf; recapture and board-check
  plus leftovers in mb2.md 55b120f71, after the reset), g4 ac98cf172ce659048 (g4-stale 3ccecb116; E6 blocked: a scripted
  player fails MixVenue's playerOf; director's call after the reset: (a) a Studio-only test seam injected in TestPlace3
  for the run, never committed), b4 afb40a92f627a59af idle (gencheck f92f41986 and hold-rule doc c2f36124b landed; its area file update, run_suites refusing an empty --only list, and `apply` stamping each section's live commit (BuildCommit_<Section>, build.md step 2) wait for the reset), b7's merge DONE: branch
  b7-64-detail 01ce094a7 (worktree k-bbq-roblox-b7-64-detail; check.sh PASS, gate ALL PASS, towers --check 0 blocking; Towers
  73,214 -> 86,245). Not landed: it changes seoul-facades, so it lands after item 30's turn, by the new Opus b7 (report in
  task a5936568a4c5f3231's output). Open: T10 (4 parts in a 1-wide zone) is a look decision for the user.
- Fable design builders: gust-lobby done (plan d3f04f490, area file 45614adf5; 83,652 parts, below the 108,000 named;
  its last judge round found 0 blockers, 4 visible, 12 minor, all fixed but not re-judged: the Opus builder's first judge).
  needle-sky Opus a89749910545b128d (started 11:04 before the cut) asked to stop at a safe point and report. Done:
  needle-lobby (plan a83bf4015, area file 304f3477e), skygate-lobby (plan 49df0b7ff, area file c52b3fb61; below item
  36.1's density, asks whether to add enclosed rooms or a mezzanine: after the reset), gust-sky (move plan
  223534a98, area file 648ada385), needle-sky (89a8aa097), skygate-sky (7bd31aac6), b7 (03bf66ce0), tower-review.

- gust-sky Opus ac489864a5da2d422: brief 66 step 1 READY for turn 1 (gust-sky-66-frame 0542957a5; mock_snapshot SAME on
  five roots, numerics byte-identical, ECLIPSE proofs SAME; area file 79e222ab8 has the turn 1 checklist, the recipe text
  I land with it, and step 1b by owner). Stopped until turn 1 is released after the reset.

**After the reset:** new Opus builders of the same names from their area files (b6's Fitout skeleton is on main at
f5f97bf3e: Fitout kind, ids, five package stubs with no gust_sky, the pieces API with the bench, sign rows), GUST first: gust-sky (turn 1, brief
66 accepted; confirm its section 8 owners; the Sky Garden brief needs an owner and comes first), gust-lobby, b7; then
needle-lobby, needle-sky, skygate-lobby, skygate-sky. g2's recapture; g4's next. Item 193 (DJ controls local first, started by the user during the cut): g2's side on main (ee2dcba8f server, cbd74b79e
 MixLocal, 64067dcf3 client); g4's house readers on main (ba7b58d9a); g4's show-deck prediction on g4-193predict f1c2a9282
 lands after the proofs; the two-client Play with E6's seam measures it (g2's list in mb2.md 8b7964b1b).

**For the user:** the hook diff (scratchpad/gatekey/hooks-wrappers.diff; "Not now"; gate-slot Part A held); the old
DalbitDistrict_Pre5o folder in MOONLIGHT (optional removal).

## Pause (2026-11-12, about 00:40; the user: "start closing up")

**Done this session:** brief 64's Rust towers are LIVE in MOONLIGHT (main 95931259d + 173c6c0d9; 397,491 parts, Towers
73,214 in 2,033 elements, every writer gate PASS). towerfix2 live before it (f88c36a12). Python Seoul suites retired
(b9b99b6c6). Guards landed: tgt, tmpdir, tcap (30 GB target cap, land.sh deletes a worktree's target), onlymiss, the
user's Fusion exclusion (82b1d9f15) and `code_quality --check-new` (b9824b34e); implementers run `--check-new` before
hand-back and now have SendMessage (b82f8df46).

**Resume order (a new director reads both handoffs; gameplay's is docs/M1-HANDOFF.md):**
1. **Brief 64 item 30** (b6, docs/builders/b6-rust-facades.md): item 21 not delivered: the towers and the stadium join
   with no void, a closed stadium with a door per tower, the loose roof-seat blocks; the gaps in the ground round the
   towers; the Sky Garden lift box rotated. The user's captures were local; item 30 describes them.
2. **The deferred tower Play** (b6's checklist), by a new playtest subagent.
3. **Lift the holds:** b4 lands clash e837006d3 (one cold cargo build), sdef, caps; b4's `--check-new` diff is ALREADY
   applied (its pause record's resume line is stale). b5 resumes wave 0 on b5r-62-psskel, then P15, P16, P14b, PR2.
4. **A land.sh guard (b4):** builders keep running land.sh on docs-only commits (b3, b5 at this pause) though "Heavy
   runs" item 2 says not to; make land.sh take a docs-only range as a plain rebase and push, with no gate.
5. **Next-pass lists** in each area file (b2: NE_SERVICE_AT, stale worktrees, the DalbitDistrict_Pre5o backup in
   ServerStorage; b3: doors runtime b3-65-doors waits on b5's door leaves; item 29's five dark NEEDLE chamfer lines with
   the ArchLooks hash fix for the user).

**Builders at pause (historical ids; a new director starts new builders from the area files):** b2 a37eb2f2070960637
(7856fbfcf), b3 ab1abb97173399272 (490fb150e), b4 ae4c4dc994f982edd (b4e928c43), b5 aa1927a1bf980c927 (af7cffc43), b6
ada52adb5d183ca02 (39ecdd574); each record is at the top of docs/builders/<file>. Nothing running.

**The user saved MOONLIGHT after the pause** (2026-11-12), with the Rust towers in it.

**Left as is:** b6's package worktrees k-bbq-roblox-b6-* (remove next session), D1a parked at b6-64-d1a 346ae3d7c; in the
main checkout, docs/reviews/61-board-check.md (modified, not this seat's) and an untracked "Pasted ... .textClipping"
(the user's). No Studio backups left. Rojo serves and the auto-pull are stopped (`places.sh serve` restarts them).

## Earlier states

Every earlier live state, pause and close-up is in `DIRECTOR-HANDOFF-history.md` (newest first).
