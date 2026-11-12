# Director handoff

## Live state (2026-11-12 morning, new session)

**One director this session** (the user, 2026-11-12: gameplay "Fold it into this session"): this session directs the
towers, tooling and gameplay (brief 61, docs/M1-HANDOFF.md). g2 and g4 report here; M1-HANDOFF's "Waiting on the user"
list is this seat's to ask.

**Places** (all connected by the user; every test checkout moved to main 70326f4e7 with a serve restart, since
tools/hud vanished): MOONLIGHT 34872 (main, auto-pull on); TestPlace2 34873 b6; TestPlace 34874 g2; TestPlace3 34875
g4. No test place has the Rust towers built.

**Builders (new this session):** b6 (item 30: 30.3 Luau done on b6-64-item30-lifts 3a73c22fe, Rust on b6-64-item30
building; then the service-lift doors, shaft floors, check rows, integration, 30.1's tower side from the accepted joint
drawing, brief 64 item 34; the deferred tower Play in MOONLIGHT after the turn, with turned-door checks), b5 (item 30:
the seoul-site Rust port, S1 to S6, Stage A parity then B; the stadium closure and doors after b6's drawing lands; P15
and P16 land together), b4 (landed clash, sdef, caps, docland, capsland, mholdguard, docsimg; gate-slot Part A HELD:
the user said "Not now" to the hook diff, brief 62), g2 (MOON boards accepted and landed 6a5214a74; g2-goals189-r2
6a987a05b to land after proofs, then the TestPlace move and capture run), g4 (ECLIPSE E1 to E4 landed and dormant;
guest-set branch g4-guestset after proofs; then E5 with the enable, then E6, a two-client Play needing the user), b7
(detail pass, skeleton on main 5f5a8de6a, three packages building), six Fable fit-out builders in their judge loops
(item 33; docs/detail-notes/64/fitout-brief.md). Part cap 750,000 (rules.md). b2 and b3 paused.

**Order:** item 30 before the tower Play; b4's clash (cold cargo build) before b5 starts; Plays in MOONLIGHT one at a
time and never during a write turn, each cleared by this seat.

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
