# Director handoff

## Live state (2026-11-12, about 16:30, before compaction)

**DO NOT DISCONNECT ROJO** (the user, 2026-11-12: "DO NOT DISCONNECT ROJO. I will not be able to fix it for a few
hours"): no `places.sh stop`, no serve restart, no checkout move that needs one, no landing of a range where a folder
vanishes (folder check from the merge base must print nothing). Nothing may ask the user to reconnect.

**One director** (gameplay folded in). **Priority** (brief 66 answer 18): MOONLIGHT's floors into GUST first; the user: "start winding down things outside
of the priority to conserve claude usage": only gust-sky, b6 (step 4, facade) and b7 (facade design, trim fix) work;
gust-lobby, skygate-sky, b5 wind down to a safe point and idle. Then the user: "Redirect the resources stopped in the non-priority to assist in the MOONLIGHT move (if halted X units of work, assist priority with 0.5X units)": gust-lobby fixes b7-64-detail's terrace Seats failure (b7 keeps only the facade design); b5 prepared step 3's TestPlace2 look (scratchpad/b5/look66-plan.md; branch b5r-66-look, never landed); g4 resumed for ECLIPSE playback in the frame; skygate-sky stays idle. **Usage cut** until the 11pm reset, except the GUST move: turn 1 is live, and the
user said "Proceed with the moonlight building swap" (brief 66 answer 14, d4da209c5): steps 1b, 2, 3 and step 4 offline run now. **GUST first** after the reset. **Model rule** (builder.md): builders and
implementers on Opus; Fable only for fine physical design subagents; Sonnet for playtests, reads, judges. Cap 750,000.

**Places** (all connected): MOONLIGHT 34872 main (a8927c925+, Source sizes match; only DalbitDistrict_Pre5o extra);
TestPlace2 34873 at b5r-64-tp2 aa7d8caa1 (item 30 build; stale sync healed with probes, 5 leftovers deleted);
TestPlace 34874 g2's (437c09ff6); TestPlace3 34875 g4's (cdfaaee59).

**Done today:** ITEM 30 LIVE (main a8927c925: joint, 54 door leaves on b3's doors runtime, turned lift lobbies, both moved
service lifts incl. GUST's rebuilt group, Below openings accepted by the user from daylight captures; writer diffs as
expected, gates PASS; place 398,551; tower Play in MOONLIGHT 9/9 PASS). Item 193 DJ local-first: g2's side on main
(ee2dcba8f, cbd74b79e, 64067dcf3); g4's house readers (ba7b58d9a) and show-deck prediction P (8cfb4066a; proofs SAME) on main; E6 two-client Play held to after the reset.

**Running (message by name or id):** REPLACED 2026-11-12 evening (context size, the user): new gust-sky a2f5f6ab5c60180c3 (from 535c64a99), new b5 a16684df59e8107ba (from a9ea6d464), new g4 a4ba400510561dc59 (from 2b565a69c); new b6 a836637d9c201d97d (from 47129fb2f). Old gust-sky and old g4 stopped; old b6 ab5ce2de653d4d6f3 idle until its facade-skeleton helper ae81cdd8d121f9424 finishes, then TaskStop. Answers 20-21 (b40ef0db1): facade accepted; storey becomes an interior hall with a park (b7 designs, b6 builds); the move waits for it. Replacement at 400k subagent_tokens without waiting (director skill).
- gust-sky Opus ac489864a5da2d422: step 1b, then the G elevator hall, lifts and spawn. Brief 66 TURN 1 LIVE (step 1 1864d7ba7, sums 11503b4aa; trial diff only the 2
  MusicDj rows; gates PASS; smoke Play 6/6 PASS incl. spawn-to-stair path; backup deleted; MOONLIGHT released). Step 1b
  (incl. the BuildingFrame symlink as a regular forwarder) after the reset.
- g4 ac98cf172ce659048: CRITICAL PATH (redirect): ECLIPSE prepared-show playback through Kit.Building (answer 8;
  move-plan.md:207), on gust-sky-1b-j's venue-frame API; proofs SAME at today's place. E6 still after the reset.
- b5 af2b8aa1429b8c658: idle. Brief 67 Scripts row table on b5r-67-scripts 3dcbc6984, unlanded: skyceiling_test and seat_facing_test fail (the gates build mock's typeof doesn't answer "EnumItem"; my call on resume: fix the mock, not kitAttrs, then rerun both). Site Stage B integrated and green on b5r-64-site-s7 90226fd37 (page 7,338 parts, 0 blocking,
  UNEXPLAINED 0, 0 Site parts in halls); area file on b5-area-1112b b02cf46fc;
  land, TestPlace2 look (show user NEEDLE court 158.4 long, Concrete east ground) and MOONLIGHT turn after the reset and gust-sky.
- Idle: b6 ab5ce2de653d4d6f3 (next-pass list in its area file), g2 ae09cc290e56c466a, b4 afb40a92f627a59af; b7's merged
  branch b7-64-detail 01ce094a7 waits for the new Opus b7 (now unblocked by item 30); fit-out designs done (area files).

- skygate-sky Opus aba4b07bf20b82225: brief 67 plan aed1b627e answered by the user (park tea attendant, 하늘정원 SKY GARDEN, hidden tinted lights, storey like the lower one); builds offline; turn 2 on my release.
- gust-lobby Opus a68eebd4792a513b8: the hall keep-out for the elevator hall and spawn, judge round, offline build.
- b6 ab5ce2de653d4d6f3: step 4 offline (GUST sky lobby out, J facade build, NEEDLE gradeParts fix).
- b7 Opus ac4b6969d791143a0: land b7-64-detail, then the J facade near-view design (Fable) for the user.

**After the reset:** GUST first: gust-sky step 1b and the Sky Garden brief (needs an owner), Opus gust-lobby (first a judge
round), Opus b7 (land b7-64-detail; T10 look for the user with a render); then needle-lobby, needle-sky (paused, drafts in
area file), skygate-lobby, skygate-sky. b4: run_suites refuses an empty --only; `apply` stamps each section's live commit
(build.md step 2: Towers/Below/Stadium are live from a8927c925 by the turn record). b5: PR2 3b28f45c2, P14b; Rust
replacement for seoul_plan_diff.py's 17-cell rows. g2: recapture and board-check of fix round 4. g4: E6 two-client Play with a
Studio-only seam in TestPlace3, also measuring item 193 (g2's list in mb2.md 8b7964b1b).

**For the user:** (the hook diff is applied by the user at 34e2d0c4c, 203 hook tests pass; gate-slot Part A still held) DalbitDistrict_Pre5o removal (optional); SKY GATE lobby rooms or mezzanine;
the T10 trim look.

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
