# Director handoff

## Live state (2026-11-12, about 20:00, before compaction)

**DO NOT DISCONNECT ROJO** (the user, 2026-11-12): no `places.sh stop`, no serve restart, no checkout move that needs
one, no landing where a folder vanishes (folder check from the merge base prints nothing); nothing asks for a reconnect.

**Priority** (brief 66 answers 18 and 22): MOONLIGHT's floors into GUST first ("Please just focus on the moonlight
swap"). Turn 3 carries: gust-sky's building on the move's frame plus the G arrival (spawn, elevator hall, landing in an
otherwise empty ground hall), b6's step 4 (GUST's lifts out, house hall shell), b7's accepted J facade (spec on main
ab0e278c6, 2,475 parts, TowerClearGlass), Kit.Lifts.Closed = { Kit.Lifts.GARDEN } (the garden stop on 181, answer "Floors don't wait"). PAUSED: the interior hall and park (answer
21), MOONLIGHT walls as a room (2nd pass), gust-lobby's fit-out, brief 67 (Sky Garden). Step 3 = TestPlace2 test build +
Play, no captures (answer 19). Wind down outside the priority; half the stopped capacity assists it. **Usage cut** until
11pm except the move. **Replace a builder at 400k subagent_tokens without waiting** (director skill, cdd2cae1a).
Model rule: builders/implementers Opus, Fable design only, Sonnet playtests/reads/judges. Cap 750,000.

**Places** (all connected): MOONLIGHT 34872 main (turn 1 live; 398,551 parts; Source sizes matched at 1864d7ba7, only
DalbitDistrict_Pre5o extra); TestPlace2 34873 at aa7d8caa1 (b5's, for step 3); TestPlace 34874 g2's; TestPlace3 34875 g4's.

**On main today (move):** step 1 frame (turn 1 live, 11503b4aa sums), 1b E+F 3755b3110, J club runtime 3cc8fa045, g4's
ECLIPSE playback in the frame d32d6d798 (proofs SAME), b7 trim f9b97bcd9 (Towers 86,668 on main pages, not yet live),
facade spec ab0e278c6, hook diff by the user 34e2d0c4c.

**Running (message by name; the names below are the replacements):**
- gust-sky a2f5f6ab5c60180c3: gust-sky-1b-close (H stamps + I G arrival, held 181 commit excluded) rebased at c1b2b9256
  with the pitFootprint turned test; proofs at tip; then send b5 the tip, Kit.ARRIVAL.Gust, `Build.GroundHall.build(workspace.Dalbit)`.
  H and I land only at turn 3.
- g4 a4ba400510561dc59: its floorY/scan-target turned test (helper a4ea2e357d6beaac8) goes onto the close branch; E6 after reset.
- b6 a836637d9c201d97d: step 4 rebase onto f9b97bcd9 (helper ad2c7390339178c75) -> b5; shared surface + facade build on
  b6-66-turn3 (helper a8e5c162291d45f2a; GLAZING Off until the frame moves; find the 0.04 mullion rise); then fan-out,
  gust-lobby takes the section 12 check test and 64 Soffit lights.
- b5 a16684df59e8107ba: step 3 (docs/detail-notes/66/b5-step3-look-plan.md): assembles b5r-66-look when gust-sky's and
  b6's shas arrive; folder check, checkout move, build and Play each on my clearance. Other b5 work held (area file).
- Idle: b7 ac4b6969d791143a0 (T10 look, hall design paused), gust-lobby a68eebd4792a513b8, skygate-sky aba4b07bf20b82225,
  g2, b4.

**Next for me:** b5's head -> folder check from aa7d8caa1, clear the move, Source-size check, the build helper, the
Sonnet playtest; then turn 3's release (writer: sibling build on the move's frame, Towers turn, gates, Play).

**After the reset:** g4 E6; b5 Stage B (rebase on 88ca3990d), Scripts row (fix the build mock's typeof), PR2, P14b; b4's
run_suites/apply items; paused GUST work per the priority list above.

**For the user:** DalbitDistrict_Pre5o removal (optional); gate-slot Part A (held); T10 trim look; SKY GATE lobby rooms.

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
