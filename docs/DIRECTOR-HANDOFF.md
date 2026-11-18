# Director handoff

## Live: session d2 (2026-11-17, four areas from dir5; state before compaction)

d2 directs lasers, meshes, rust, gust (builders started this session; tokens ~300k max, none at 400k). dir5 owns serves,
the MOONLIGHT/Play queue and the Kit-landing order (BUILDER.md landing step 4). Saves never gate (the user: "Just get
changes in and stop waiting for my save"). TestPlace6 (34878) open for lasers' recheck Play.
- lasers: brief 76 landing (d2 runs `land.sh --director lasers-76-eng` from k-bbq-roblox-lasers/76-eng, dir5 cleared
  the show data); item 13 Play: one FAIL (stadium drop no bursts). Follow-up branch: drop/EclipseTechnoPulse chop fix +
  item 24 flash hold (ea29f267e) + item 7 white check, one regeneration, Kit turn, one TestPlace6 recheck.
- gust: lift hall turn LIVE (Towers 51d783e0b). Brief 81 landing (plain land.sh), then its writer (released 5470574bb;
  stop unless OwnTower live is 1859; JunctionMid +128 only; retake context.sums). Light-faces released (aba7ccf9b,
  groups A-E; items 15-17 of brief 79): rebase, CABS 0, pages, check.sh for --prove, Kit turn after food, writer.
- rust: S1 (kit_modules.txt, rust-62-kitsource) waits for lasers 76, then rebase+restamp, d2 runs --director. Crate
  selection + step-4 + baseline fix (rust-land-step4-overlap) coding; plan crate landing (unswitched); places probe
  after (dir5's answers).
- meshes: four renders (BUILDER.md); m9 makes the five item-36 chopsticks (food-74-tools fdb4e8529 specs).
- Open: about 90 top-level catalogue Models in MOONLIGHT Workspace, source unknown (not meshes); dir5 checking.

## Live: session dir5 (2026-11-17, resumed from the dir4 close-up below)

**State at compaction (2026-11-18):** live in MOONLIGHT and saved: briefs 82 (moving park lift) and 81 (closed floor). Live, save notified: brief 76 lasers (78809b4f7), food's brief 74 fixes (8956a9d86, pushed by dir5 with the user's approval; MOONLIGHT size compare fixed by probes), brief 79 park lighting (c1ef2d6b2, gust's turn done). Places: MOONLIGHT 34872, TestPlace 34874 (food-play3 df9d78e76: new food builder reruns checklist-35 items 5-6), TestPlace2 34873 (free; C7 passed at e2bb8dbe5), TestPlace6 34878 (mb3-ids 3bc53ef6b; mb3 building Edit-time cosmetic templates). Waiting: S1 (rust-62-kitsource, gate running, d2 pushes) then C7 lands (sky-car); food-play3 lands after the rerun (dir5 pushes: builder direct pushes are classifier-denied). Process decisions today (DECISIONS): simplified landing (clean rebase pushes), full suite only when required, show data only on show changes, Luau test budget 5 s, Plays in parallel, one builder per feature, never invent terms, remove waste unasked, user's gate patch pending from rust. quality builder ~397k (replace on next work); food replaced at 601k.

Places open: MOONLIGHT (34872), TestPlace (34874, 3464c6a55), TestPlace2 (34873, 361bbd95b), TestPlace3 (34875,
1d15d3b93); serves and the main auto-pull started, the user connected all four. TestPlace4-6 closed.
Builders started this session from their area files (the user chose all eight areas): **npc-clock** (TestPlace),
**sky-car** (TestPlace2), **quality** (TestPlace3), and offline **food**, **lasers**, **meshes**, **rust**, **gust**.
Plays for food (71+73 recheck), lasers (brief 76 item 13) and meshes wait for a place.
Lasers' open questions answered by the director, keeping today's build: no RoomShow means no gate; STAFF force at
room level draws (fix stepOf LEVELS); merged onset all-or-nothing and STAFF unchopped accepted; score follows brief 76.
Split (the user, 2026-11-17: "To reduce overhead in this session, handoff half of your builders to session \"d2\""):
**d2** takes lasers, meshes, rust, gust (handed at gust 407f3a3b4, rust 6faea281f, lasers 6737cc91a, meshes cd8445007; d2 restarted each);
dir5 keeps npc-clock, sky-car, quality, food, all four Rojo serves, the auto-pull, moves and the MOONLIGHT/Play queue
(d2 asks dir5 before any MOONLIGHT turn or Play). Cross-session dependencies go director to director.
TestPlace6 closed again 2026-11-17 (serve stopped; lasers-76 ad319c375 is several steps from its item 13 Play; d2 asks to reopen).
MOONLIGHT saved by the user 2026-11-17 after brief 82 (the moving park lift: gust's hall turn plus lifts-82 3816e2ade) and brief 81 (the closed floor, context at f93ed8886, sums 8c3e52ccf).
MOONLIGHT saved by the user 2026-11-17 after quality's turn70q (q70-ledge, q70-dupes, q70-buildperf; check Play PASS); Building, context and district live at 46edd91a5.
Place lending: TestPlace lent to food (a50192c6b) for the 71+73 recheck Play, then back to npc-clock; TestPlace2 at
d509e6437 (sky-car 75/80 + npc-clock skycar-desk, one Play covering both, since TestPlace lacks the bay stands).

## Close-up, session dir4 (2026-11-17; the user: "Begin closing up this session. We will resume all current work later.")

**No builder and no interviewer survives.** The interviewer peer session shut down at the user's request; do not assume
one exists. A new director asks every design question itself (AskUserQuestion), or starts a new interviewer only if
the user opens one (DIRECTOR.md "Who does what"). Each area's pause record (top of `docs/builders/<name>.md`) holds
its branches, shas, held work and its first resume action; start new builders from those files.

**MOONLIGHT:** saved by the user after npc-clock's E landed (brief 61 item 244). Since that save, main synced only
runtime fixes that passed their Play checks (quality's fix-dead, kit-core, fix-settings, fix-booth, and q70-batch: ten more
Play-passed fixes, landed at close-up, main 33983bd86). Nothing else was written. The user saved MOONLIGHT again at the close-up ("Saved"), after those fixes synced; no MOONLIGHT turn ran. Rojo serves and the auto-pull are stopped (`places.sh stop`, confirmed: no `rojo serve` left). At the stop the
director also stopped orphaned loops (sky-car and food log watchers) and rust's `rust-62-prodguard` check.sh run
(cargo test, unfinished: rerun it at resume). No job, lock or hold remains; all 32 pool slots free.

**Test places at the stop** (each holds unsaved test state; rebuild the Building before a Play that reads build output):
TestPlace 3464c6a55 (npc-clock desk fix) · TestPlace2 361bbd95b (sky-car caveats/75/80) · TestPlace3 1d15d3b93
(quality) · TestPlace4 a9ff5c826 (food 71+73, Building rebuilt) · TestPlace5 2a4e55974 (meshes, unused) · TestPlace6
832daf710 (lasers 77/78; fresh Building and Seoul root). The user opens places; ask which are open at resume.

**Areas and first resume actions** (detail in each area file's pause record):
- **npc-clock** (TestPlace): E live. Desk fix `npc-clock/skycar-desk` 3464c6a55: gate, TestPlace Play, land.
  Then F4-06 (`npc-clock/f4-06`), brief 72 item 17 NPC bites (`npc-clock/npc-bites`, after food's FoodBus.npcBite),
  npc debt, A1/B2/B3, F4-05/07, ledge clearing, SkyCarBodies.join after sky-car's caveats land.
- **sky-car** (TestPlace2): finish `sky-car-80-height` 527888fed (clearance on its own line; tests, gate), one
  TestPlace2 move, car template rebuild, one Play covering caveats 1+3, brief 75 and brief 80, land. Kit cleanup:
  C0d ready (`sky-car-70-train`), C10/C6c/shops/arch/values2 to re-prove and land as one batch; C7 waits for rust's
  Production guard; final empty-diff MOONLIGHT rebuild.
- **quality** (TestPlace3): q70-batch landed (33983bd86). Next Play (add an F6-06 check): q70-douse (server-laid stew pot)
  and q70-moon; then q70-pk (PlayKit tools); brief 74 Dip/Blow on q74-acts after food's skeleton. Held for a MOONLIGHT
  turn: q70-ledge, q70-dupes (street sound names), q70-buildperf (club/stadium rig gating).
- **food** (TestPlace4): gate on `food-play` 8402a5c75, move TestPlace4, recheck Play (Reduce Motion, detour 1.6),
  reviewer, land 71+73. Then brief 74 (`food-74` + s1/s3/s4 to merge), brief 72 item 18 drink vessels (parts recipes).
- **meshes** (TestPlace5): merge `meshes-72-gen` into `meshes-72`, check, restart one Opus-high modeller per family
  (m1-m7 branches), Sonnet judge loop (flag at 6 rounds), then the user's review sheet and uploads.
- **lasers** (TestPlace6): `lasers-77` (briefs 77+78) passed its TestPlace6 Play and reviewer (the director stopped its
  land.sh by mistake at close-up, before any push): rebase and land it first. Then merge the six brief 76 package
  branches onto `lasers-76` (cap first, fire last), suites and gate once, ask for the regeneration hold; six open
  questions for the user are in the pause record.
- **rust** (no place): land `rust-msizes-bin`; plan stage 3 then merge 2b+3 into `rust-62-plan`, stage 4
  (npc_approaches), FAIL parity, switch (CLAUDE.md/.claude/agents diff to the director); kit fix for the line-17234
  loop, then the Production guard (unblocks sky-car's C7). Note: land.sh's LANDED label may name the wrong branch when
  another landing is queued; check.
- **gust** (no place): brief 79: find why the park ceiling still reads orange with Soffits at 0.3 and shadows off
  (other ceiling lights? shadows-off not taking?), the pond needs its own light, then one read-only tuning Play in
  MOONLIGHT for the user's yes (it needs a new release: the released Plays were used this session). Brief 81
  (`gust-old-junction` 7c9afedfb) waits for q70-dupes and sky-car's Context split, then its context turn.

**Notes for the next director:** F6-06 (settings shutdown save, landed in q70-fix-settings) had no Play item, only
offline tests: add a check to quality's next Play. ROADMAP has no rows for briefs 70-81 yet: add them at resume. The
director skill's `msizes disk` line still names the PATH copy; point it at `tools/rs/bin/msizes` once
`rust-msizes-bin` lands. The stray scratchpad meshes worktrees (m4, m6, rs, rsgen) had uncommitted work, committed by
the director as "(WIP, paused)" and pushed. sky-car's `sky-car-70-shops` (f8abdb838, proven) grows Shops.luau to about 2,334 lines (StyLua), over the length rule:
split it when rust's boutique.py port lands; `sky-car-70-arch` and `-values2` still need their suites and gate. TestPlace6's checkout sha 832daf710 predates lasers-77's rebase (the branch
on origin holds the current work).

**Waiting on the user:** the GUST park look (after gust's next Play); the meshes review sheet and uploads; brief 74's
animation uploads; the F1-16 two-player test (USER_REQUIRED_ACTIONS); MOONLIGHT turn releases: quality (ledges, sound
names, rig gating), gust (park lights; brief 81 context turn), sky-car (final Kit rebuild).

**Briefs this session:** 70 (cleanups, PlayKit), 71-81 (written by the interviewer; answers recorded in each). Rules
added: rojo.md (test-place checkouts kept; stale Buildings rebuilt before Play; vanishing-folder move procedure;
symlink target edits need a probe), BUILDER.md (Play check before landing runtime; land in batches), implementer.md
(per-branch logs; report to the briefing builder; stop only your own pid), rules.md (proven-identical refactors land
early), captures.md (grey frames; reliable Play capture form), DECISIONS (no cross-player feeding; Q2 mesh exception).

## Earlier states

Every earlier live state, pause and close-up is in `DIRECTOR-HANDOFF-history.md` (newest first).
