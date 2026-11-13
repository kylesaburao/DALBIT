# Director handoff

## Live state (2026-11-12, late evening)

**DO NOT DISCONNECT ROJO** (the user, 2026-11-12): no `places.sh stop`, no serve restart, no checkout move that needs
one, no landing where a folder vanishes (folder check from the merge base prints nothing); nothing asks for a reconnect.

**Priority** (brief 66 answers 18 and 22): MOONLIGHT's floors into GUST first ("Please just focus on the moonlight
swap"). Turn 3 carries: gust-sky's building on the move's frame plus the G arrival (spawn, elevator hall, landing in an
otherwise empty ground hall), b6's step 4 (GUST's lifts out, house hall shell), b7's accepted J facade (spec on main
ab0e278c6, 2,475 parts, TowerClearGlass), Kit.Lifts.Closed = { Kit.Lifts.GARDEN } (the garden stop on 181, answer "Floors don't wait"). PAUSED: the interior hall and park (answer
21), MOONLIGHT walls as a room (2nd pass), gust-lobby's fit-out, brief 67 (Sky Garden). Step 3 = TestPlace2 test build +
Play, no captures (answer 19). Wind down outside the priority; half the stopped capacity assists it. **Usage cut** until
11pm except the move. **Replace a builder at 400k subagent_tokens without waiting** (director skill, cdd2cae1a).
Model rule (.claude/agents/builder.md): builders and implementers Opus, simple or mechanical code changes Sonnet implementers, Fable design only, Sonnet playtests/reads/judges. Cap 750,000.

**Places** (all connected): MOONLIGHT 34872 main (turn 1 live; 398,551 parts); TestPlace2 34873 at c9173f20d
(b5r-66-look: gust-sky's close + step3 fixes, b6 step 4 + J facade with GLAZING On, test data; built: Building turned,
GroundHall, Towers 89,135 with the facade, place 375,860 parts); TestPlace 34874 g2's; TestPlace3 34875 g4's.

**On main today (move):** step 1 frame, 1b E+F 3755b3110, J club runtime 3cc8fa045, g4's ECLIPSE playback d32d6d798,
b7 trim f9b97bcd9, facade spec ab0e278c6. Brief 66 answers 23 (MOONLIGHT's view out: nothing opaque on J's faces) and
24 (judge NPC paths at the NPCs' real size; fix the few tables, never skip them) and the director's step 3 calls.

**Turn 3's stack (all off main until the turn):** gust-sky-1b-close 6c2212b63 (H, I, tests); gust-sky-turn3-switch
98084a39a (Kit.Building on the move's frame, Arrival Gust, Closed GARDEN); gust-sky-step3 92140d29e (joints float32
rounding value, NPC G under Gust, NpcCast turned + 1.5 retry + step-in, path gate at the NPC radius + negative controls
0e8fbc987); gust-sky-switchtests 31d2ae6e1 (the 15 switch suites pass; fixture rule: Kit.Site by name, the math
identity by a named constant); b6-66-on cd562adbd (step 4, surface, jrows, gust-lobby's lights, GLAZING On, pages on the
move's frame; ready). Expected snapshot diff: 5,449 ±180 orientation, 2,893 position 0.0005, 7 orientation rounding,
Spawn row gone (b5's notes afc4ddf0f). MOONLIGHT check: exactly one SpawnLocation (LobbySpawn).

**Running:** gust-sky a2f5f6ab5c60180c3: implementer V on the lift exit (riders still in the car as doors close: 13 of
33 street guests stuck at G, 14 Greet NoPath from Lift5's car / the bare slab west of x 59; club vestibule #154 was the
flush door shutting); then one sha to b5. b5 a16684df59e8107ba: merges it, folder check to me, then the final replay of
checks 5 and 6 with scripted seating at #51, #85, #261 (bar: 0 NoPath at the NPC radius beyond identity's; the controls
ok; lift, Greet, HallRelease lines clean). b6 a836637d9c201d97d: done for turn 3. Idle: g4 (E6 after reset), b7,
gust-lobby, skygate-sky, g2, b4.

**Next for me:** gust-sky's sha -> b5's folder check -> clear the move and the replay; on PASS release turn 3 to a
moonlight-writer (land the stack from a worktree with the folder check from the merge base, sibling build on the move's
frame, Towers, GroundHall, gates, snapshot against the expected diff, Play).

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
