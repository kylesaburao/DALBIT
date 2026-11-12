# Director handoff

## Live state (2026-11-12 morning, new session)

**One director this session** (the user, 2026-11-12: gameplay "Fold it into this session"): this session directs the
towers, tooling and gameplay (brief 61, docs/M1-HANDOFF.md). g2 and g4 report here; M1-HANDOFF's "Waiting on the user"
list is this seat's to ask.

**Places** (all connected by the user; every test checkout moved to main 70326f4e7 with a serve restart, since
tools/hud vanished): MOONLIGHT 34872 (main, auto-pull on); TestPlace2 34873 b6; TestPlace 34874 g2; TestPlace3 34875
g4. No test place has the Rust towers built.

**Usage cut (the user, 2026-11-12 11:05, at 54% of the window: "Critical path only" until the 11pm reset).** Only
item 30 runs: b6 (joint build, towers --write, the MOONLIGHT turn, the tower Play) and b5 (TestPlace2 doors build and
Play, Below heads fact, Site Stage B, its share of the turn). Everyone else finishes the step in flight and idles: g2
(fix round 4 then idle; the recapture after the reset), g4 (E6 Play then idle), b4 (gencheck then idle), b7's Opus merge
implementer a5936568a4c5f3231 (old Fable b7 idle at 03bf66ce0; its hand-back to the director, held for the new Opus b7).

**GUST first** (the user, 2026-11-12: "Focus on the gust tower first since it carries MOONLIGHT"): after item 30's turn
(which already carries GUST's fixes), GUST's work goes first: MOONLIGHT's move into GUST (brief 66, with the Sky Garden
brief it depends on), gust-lobby's ground hall (with the house's elevator hall and spawn), and b7's GUST detail; the
NEEDLE and SKY GATE fit-outs follow.

**Builders after the user's model rule** (builder.md: Opus orchestrates and builds, Fable design subagents for fine
detail): the Fable builders hand over at their design step's end; new Opus builders of the same names start from their
area files after the reset: b7 (03bf66ce0), needle-sky (89a8aa097), skygate-sky (7bd31aac6), and gust-lobby,
needle-lobby, skygate-lobby, gust-sky when their denser plans and the move plan land. The fit-out builds (brief 64 item
36: denser lobbies) and MOONLIGHT's move (brief 66, answered; build after item 30 and the Sky Garden brief) wait for the
reset. TestPlace2 is b5's for item 30; TestPlace g2's; TestPlace3 g4's.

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
