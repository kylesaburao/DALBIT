# Director handoff

## Live: brief 85 fix session (2026-11-25)

The user: "Begin work on the fixes for lighting and lasers. Current scope is only to resolve those issues, and deploy
the new set of lighting and lasers to MOONLIGHT." Places open and connected: MOONLIGHT (34872), TestPlace2 (34873,
0eb986b00), TestPlace (34874, lent to lasers as a second Play place); serves and the main auto-pull started.
- Fable reviews done (9660ca26e): docs/reviews/85-review-{eclipse,hanmadang,verification}.md. They refute close-out
  leads 3 and 6 in part: the settings hook took, RUNWAY lasers and ECLIPSE's 0 pools were recipe faults, the LED strips
  were driven (CANOPY's 0.3 hold). Proven engine faults: one look per laser by plan order (CAROUSEL 12 of 32 beams),
  REDUCE MOTION's reduced forms never drawn (ECLIPSE gets no pattern), the ring-head cap under patterns.
- The user's rulings: items 26 (live with both flags on), 27 (patterns own all ring heads), 28 (ring lasers ride).
- Fix plan sent to lasers (one branch: flags-on offline harness red first, recipes calibrated on it, frame resolved
  once in the session step, looks by membership, a per-renderer contract; no fix for unproven causes). Then parallel
  Plays (ECLIPSE on TestPlace, HANMADANG on TestPlace2), then the MOONLIGHT turn (85-turn-expected.md beside the repo).
- To tell the user before landing: the regenerated head numerics change today's non-pattern head motion (verification
  finding 12); the Play covers one stretch of it.

## Close-out (2026-11-25, director session; brief 85's final Play FAILED)

The user's standing order, relayed by the lasers builder and confirmed by the user ("I have given a standing request
to lasers regarding close-out. Please follow it"): "If the playtest reports as FAIL, report back to main session to
request closeout. First action of next director is complete code review through Fable agents to identify faults.
"Step back from the issues and stop attempting patches on observed issues, and focus on the wider picture.""

- **Next director, first action:** a complete code review of brief 85 (branch `lasers-85` at 4ff37e394, against
  `docs/prompts/85-coordinated-firing.md` items 1 to 25 and the accepted spec `docs/detail-notes/85-coordinated-firing/`)
  through Fable agents, to find faults. No patching of observed Play failures first; look at the wider picture (the
  lasers builder's reading: the coord layer's live wiring (rig scripts, settings, streaming, sampling) is weakly covered
  offline).
- **The final Play** (TestPlace2 at 0eb986b00, playtest on Opus, 15 recipes): 9 PASS; FAIL eclipse/hanmadang
  kick_wave aims_still, eclipse riser_burst black_beat, eclipse_landing; NOT RUN eclipse_reduce_motion (the client's
  Setting_ReduceMotion stayed false: the settings hook didn't take, so hanmadang's REDUCE MOTION pass is unproven) and
  hanmadang_runway; the stadium LED strips are on the client but not driven. Every line is in `docs/builders/lasers.md`
  "Closeout (2026-11-25 ...)".
- **Nothing landed; MOONLIGHT unchanged** (no studio/ change on main since 2026-11-21; no write turn ran; no save due).
  `lasers-85` 4ff37e394 and `lasers-85-play` 0eb986b00 are pushed. The drafted ECLIPSE turn (`k-bbq-roblox-lasers/
  85-turn-expected.md`, `85-writer-brief.md`) must add ClubRig.client commits 9948cd1c2, a1f401216, f6d02d3a4.
- **Session rules in force:** every subagent at least Opus ("All subagents for this session at minimum are Opus 5.5");
  BUILDER.md "A pre-Play review" and "Play recipes follow the architecture" (both new).
- **Landed this session (docs and tooling only):** brief 85 and its spec; docs/ops/setup.md, onboarding.md and the
  `/moonlight-developer-install` and `/moonlight-onboarding` skills; the README's Developer setup; playtest rules (still
  the sky, the 4000-character cut); rojo.md's narrower size compare; accepted users in studio-mcp.md.
- TestPlace2 is at 0eb986b00, rebuilt, unsaved, in Edit. Rojo serves and the auto-pull are stopped at this close-out.
- **Possible leads for the Fable review** (the director's reading at close-out, unverified; the user asked them
  recorded as leads, not findings):
  1. *Intent produced, not applied.* Most live faults sit where the coord layer hands off to the existing renderers
     (REDUCE MOTION not reaching ECLIPSE's rig, strobes read from the wrong layer, heads in the session colour,
     moments taking the heads, LED strip rings present but undriven, landing lights with no pool, stadium RUNWAY lasers
     dark). No contract says, per renderer and venue, what the layer writes, what the renderer reads, and who wins
     against moments, staff cues, REDUCE MOTION and streaming. ECLIPSE is hit hardest: its ClubRig is a Building
     template, one more path.
  2. *Tests proved "nothing broke", not "it works".* Package suites ran on mocks; proofs and golden were SAME with the
     flags off. No offline run drives the real rig modules with the flags on and asserts the spec's observables per beat
     (black beat dark, 72 heads white), so each Play found only the next fault.
  3. *Recipes written against an imagined game.* Four recipe faults each cost a Play (fresh Playlists copy, backup rig by
     tag, server-written client setting, wrong clock); recipes were never first run against known-good behaviour, so a
     broken recipe looked like a broken engine. The settings hook not taking in the final Play suggests it persists.
  4. *The spec was checked against an idealised rig.* The designer's checker missed head speeds, tilt, headroom and the
     strip rings, giving about 15 mid-build rulings (brief 85 items 10 to 25).
  5. *Process amplified it:* Sonnet integration early, five parallel fix branches merged, a builder handover mid-build,
     and a patch per observed failure.
  6. *The open failures fit:* ECLIPSE's 12 lit in the black beat (12 heads, 12 lasers: one family ignoring it);
     12 landing lights with 0 pools; KICK WAVE beam ends moving (engine clearance clipping or smoothing the spec never
     modelled); REDUCE MOTION and RUNWAY not running (intent never applied).
  Suggested review order: the hand-off contract per renderer and venue; an offline flags-on harness over the real rig
  modules with recipes calibrated on known behaviour; one integration owner; the spec rechecked against the real
  manifests and Kit before more build work.

## Live: firing-pattern research (2026-11-24, director session)

Session rule (the user, 2026-11-24): "All subagents for this session at minimum are Opus 5.5": every agent, playtest
and studio-reader included, is started with model opus.

The user: "elaborate more visual improvements to the light lamp and laser firing patterns in ECLIPSE and HANMADANG";
"The idea is coordination over seemingly random visual spam"; picked all four directions (heads choreographed all night,
heads + lasers as one, strobes and washes, more laser shapes); wants real 3D landing light; "bump limit to 64 shadowed
lights. don't bother with playtest for performance"; the director drives the research unasked. No brief written yet
("elaborate": chat only). Work files in the session scratchpad `firing/` (survey/, research/, roblox-research/,
proposals/, JUDGE.md). Done: survey (47 diagrams), real-world and Roblox research, TestPlace light benches (SpotLight
floor patches step on a grid; PointLight smooth; shadows dim to ~2/3; discs read as stickers). Running: a Fable designer
(new patterns), pool-look-3 (SurfaceLight, wide spot, hovering PointLight look). Next: Sonnet judge loop on the proposals
(new judge per round; flag at 6 rounds). Proposals: RUNWAY, CAROUSEL, KICK WAVE, RISER, BURST, CANOPY on one
shared layer; round 1: BURST PASS, four MINOR, CANOPY FAIL; head look changes get dark windows at today's head speeds.
Main looks: the user chose "Add variants" (2 or 3 per main pattern, picked per track).
Head speed: the user, "make max head movement speed 1.5x" and "my intent is to permit faster transition and less mandatory dark time" (designs use 1.5x the Kit speed and
acceleration caps; moves go lit as coordinated sweeps where they can, dark only where needed).
Implementation (the user: "In parallel, get the roblox implementation started"): brief 85 (generic layer only) to the
builder lasers, started 2026-11-24, offline. The six proposals and the layer PASSED the judge loop in round 4
(firing/proposals/, src/patterns.py the single spec); waiting on the user's review and acceptance before they become
the build spec. Stale docs noted, not fixed: brief 55 says 10 flashes/s (code 20); README 33.3
says 72 stadium lasers (92); Kit ClubHead comment says Range cap 60 (now 120).

## Live: session dir6 (2026-11-19)

Places open and connected: MOONLIGHT (34872), TestPlace (34874), TestPlace2 (34873), TestPlace3 (34875); serves and the
main auto-pull started. The user chose "test cuts first". Builders: **rust** (offline; first task the test-load cut,
then A; B after C7), **food** (offline; confirm 74c is on main, USER_REQUIRED_ACTIONS lines), **sky-car** (TestPlace2;
land C7), **npc-clock** (TestPlace; batch2 + one Play), **mb3** (TestPlace3; mb3-ids build + Play). Paused: quality,
lasers, meshes, gust.
- Landed: food's dup test 20ae7a8ea; mb3-ids ca08885dd; C7 c1c70a6f6; land.sh gate fix aeaec585e/6ebb58e4d.
- MOONLIGHT rebuild (C7, empty Building diff; mb3's 44 cosmetic templates built) passed; saved by the user 2026-11-19.
- 2026-11-20: brief 72 phase 2 templates landed (aee69e0ef); MOONLIGHT turn built ReplicatedStorage.DalbitFoodMeshes
  (591 templates, 591 MeshParts, 569 SurfaceAppearances, rerun built 0); saved by the user. Live builders: meshes (runtime
  switch, meshes-p2-rt; then a TestPlace Play), rust (new, brief 83 tools; gate cache prune patch for the user at
  gate-prune/), linux (new, brief 84 container + item 7 movable folder).
- Later 2026-11-20: brief 72 runtime switch + the eaten-up portion Tool fix landed (20e8c8c09), live in MOONLIGHT through
  Rojo; saved by the user. Pass 2 waits on the user's uploads (uploads/tools-74, uploads/reupload-uv; Creator CSV to
  idfill): meshes-p2-tools 3922b399b and e643047a9, then a template MOONLIGHT turn; recipes meshes-p2-recipes e8f877669
  unplayed; 2.9 empty setting turn held. Gate: cache prune b8cfca5c6, wrapper guards f7025eac0/7cd991e9e, lint threads
  915dc6302 (cold 159 s/7.2 GB to ~50 s/2.2 GB). Brief 83: idfill and mturn expected on main; mturn script at rust-83-script
  d6371d109 (keys 7bb7fa6cb) unlanded. Brief 84 paused (user: "just focus on moonlight delivery"); items 1-4, 6, 7 and
  Windows on main. Close-up batch: rust-land-trim/rust-watch, rust-83-land-sha d23544c21, then linux-84-land.
  TestPlace serve stopped.
- npc-clock: batch2 was already on main; floor-150 stuck not reproduced, closed (ccfb7fc29). Idle, as are food, sky-car.
- 2026-11-19 22:08 the computer crashed; resumed: serves MOONLIGHT (34872) and TestPlace (34874, at 20ae7a8ea) plus the
  auto-pull, connected. Live: rust (rust-check-scope trial landing), meshes (lanes; food-72 upload folder), lasers
  (brief 76 item 28 track analysis rewrite on Fable, WIP ed9e56082; then the Dark Techno Play in TestPlace).
  Landed since: test cuts, prebuilt tools, gate cache (user), pool 48, numerics generator in Rust.
- At the next close-up (the user, 2026-11-19, "At the next close-up"): after `places.sh stop`, land origin/rust-watch
  bd0ba0b06 (the land.sh trim 58afa5585, the watcher ccd9c57cd, implementer.md and the places.sh watcher start); it
  deletes the folder tools/rs/common/src/machine_lock/landing. Its dry run passed (trim); the watcher has 37 tests.
- Test serves restarted for the vanished tools/rs/gate/parity folder: TestPlace/TestPlace2 at 20ae7a8ea, TestPlace3 at mb3's.

## Close-up, session d2 (2026-11-18 00:20; the user's full closeout across both directors)

Areas from dir5: lasers, meshes, rust, gust (builders as subagents; each area file holds its paused state).
- **Landed today:** brief 76 (78809b4f7, live via Rojo), brief 79 park lighting (c1ef2d6b2, MOONLIGHT turn done, sky
  mask current), brief 81 (f93ed8886, live), the optimised Rust test build (0cecdb160), the simpler landing step
  (6b5675c4a), kit-sources S1 with freshness narrowed to show inputs (d2b37f142). The user was notified to save.
- **Pushes to main:** a builder's direct push is denied by the classifier; the director pushes a clean rebase from its
  own session. Commit by named file in the main checkout (never `commit -a`: 77a6ae589 swept in a local hook edit).
- **lasers:** brief 76 follow-up on lasers-24-hold (flash hold item 24, triplet first bar item 25, stadium catch-up,
  lone chase laser). 9 of 10 suites pass; laser_engine's 4 checks: drop the sliver rule, allow the off frame between
  bursts, loosen the 12/s bound to one frame. The user: "Skip the test play and just get it in" (no Play; d2 pushes).
  Then its test cuts.
- **rust:** next landings in order: check scoping, the brief 62 plan switch (2d0b46bad, approved patch for CLAUDE.md
  and agents), the gate patch for the user: READY (built and tested, reviewed, applies cleanly to rust's clean worktree
  b807da793). The user runs `zsh $MOONLIGHT_ROOT/gate-change/apply.sh`, which first undoes the user's
  local hook exception in the main checkout, then applies, tests and commits; the director then pushes it), then new land.sh and watcher, the prompt-text Rust check, its audit rows,
  automating the regenerated-page stop.
- **gust:** test cuts (Seoul, context, build on_frame rows), timing each suite alone first.
- **meshes:** brief 72 judge loops; japchae, seafood pancake and hotteok accepted (item 24); a 6th-round minor-only
  fail is accepted at once; per-view exposure for overhead renders in progress.
- **Test budget:** rust's audit (scratchpad audit.md, may be gone): owners cut their rows; the user's rule suites are
  cut to small checks (DECISIONS); time each suite alone before cutting.
- **Open with dir5:** about 90 unexplained top-level Models in MOONLIGHT Workspace; sky mask fetch slicing (sky area).

## Live: session dir5 (2026-11-17, resumed from the dir4 close-up below)

**Close-up, dir5 (2026-11-18 00:35; the user: "Target full closeout 12:35 AM ... All in progress work should be paused at next safe point for later resume").** No builder survives; restart each from its area file's pause record. Rojo serves and the auto-pull are stopped (`places.sh stop`). MOONLIGHT: briefs 82 and 81 are saved. Lasers 76, food's brief 74 fixes (8956a9d86), brief 79 park lighting and d2's closeout laser flash-hold fix are synced and saved by the user at close-up (00:2x, "Saved"; main 76fada1b1 includes the laser fix). Resume order:
- **food** (`docs/builders/food.md`): checklist-35 fully PASS on TestPlace at df9d78e76. `food-74c-land` 49afce1a3 (squash, on origin): rerun land.sh --dry-run, then dir5 pushes it with the user's approval, then MOONLIGHT size compare (DalbitFood deletes and adds; probes if stale). Then list the user's own-Play checks in USER_REQUIRED_ACTIONS.
- **sky-car** (`docs/builders/sky-car.md`): C7 `sky-car-70-kit` 7a25af806 (Play passed): rebase onto S1 (d2b37f142, on main), add its 24 kit_modules.txt lines, mock_snapshot, reached suites, gate, then dir5 pushes. `sky-car-budget` 6c87de369 lands. `sky-car-70-profile` 22a807147 can go now: food's Play has passed.
- **mb3** (`docs/builders/mb3.md`): `mb3-ids` d27c58fd2 (on origin): Edit-time cosmetic templates; rerun the 4 suites, then the gate, then the TestPlace6 build (expect 44 items) and Play.
- **npc-clock** (`docs/builders/npc-clock.md`): `npc-clock/test-budget` b39a9e055: rebase, then land.
- **quality**: idle at about 397k tokens; start it fresh on its next work.
- d2's areas (lasers, meshes, rust, gust): d2's handoff 26c7bad22. rust still owes the land.sh rewrite, the gate patch the user applies, and the prompt_text Rust check.
- Landed after the close-up (2026-11-18, the user: "Resume the almost-done for landing"): food's brief 74 items 30-41 (fdb4f2f81, MOONLIGHT size compare clean, saved by the user), the npc-clock (b61979a71) and sky-car (790f5339c) test cuts, and the user's gate change (2aa92b6ef: the gate ratchets against the merge-base, code_quality_baseline.json is retired, and raises go in code_quality_exceptions.txt). sky-car's Kit split (C7) moves to next session: rebase it past fdb4f2f81 and 2aa92b6ef and drop its baseline commit (docs/builders/sky-car.md). prepared_freshness fails on main (Kit.LaserEngine.Engine.Fire.OnBeats): lasers regenerates the scene data.
- **Next session, first task: cut the test load** (the user, 2026-11-18: "These tests are obscene and I suspect it's eating ~90% of development time. Add a task next session to cut this crap out"). Measure how much of a landing's wall time goes to checks versus building, then delete or shrink every check that doesn't protect what players see (Seoul tower check, the lasers suite on non-laser changes, whole-tree type checks), plus A and B below. Removing needs no ask; report what went.
- Next session, rust (the user chose A and B, 2026-11-18; "DO NOT START THIS THIS SESSION"): (A) branches reuse main's prebuilt Rust tools unless they change that tool's source; (B) after the Kit split lands, which_suites selects suites by the Kit sections a change touches.
- Next pass: sky mask fetch slicing, the 6 music ids ("Asset type does not match"), the stew spoonful look, the legacy EatHold morsel.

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
- Uploads are automatic (2026-11-20, `docs/ops/rules.md`): the 9 brief 72 textures and 5 animations (WorkShake,
  WorkPoint, SkyStep, Float, FireworkCheers; ids in `USER_REQUIRED_ACTIONS.md` Done) uploaded by the director. Not
  wired yet: the work gestures (`WorkGearConfig` Anim) and the premium emote and dances. Cosmetic folders still with
  blank ids (agents' job now, check before uploading, some rows reuse earlier ids): cosmetics-new 14, -shop-tongs 25,
  one each in -premium, -shop-chopsticks, -shop-face, -shop-hand. Approved upload dirs: `uploads/pass2-images`,
  `k-bbq-roblox/studio/anim/out` (others go to the user).
- Brief 72 pass 2 live and saved in MOONLIGHT (2026-11-20, main 13ec58374, area file afeb34adb): templates 594/594/572; Play
  passed 5 of 5 (service tray by live state, its capture too dark). 18 bulk-import leftover Models removed from
  Workspace's root (the user's yes). Untraced: console `rbxassetid://203785492` type mismatch (predates the turn).
- Brief 84 done through item 10 (main c9e57f4ea, 2026-11-20): the Windows desktop runs a visible Claude in WSL2 Ubuntu,
  e.g. session `windows` this time (sessions can start on any machine: `docs/ops/two-machines.md`), set up by `docker/wsl-setup.sh` (ALL PASS there), Studio MCP direct via
  `cmd.exe /c mcp.bat`, TestPlace4 served on 34876 and connected; TestPlace5 open there, not served. The Mac keeps
  MOONLIGHT and TestPlace1-3 (`docs/ops/two-machines.md`). 
- Brief 83 item 5 landed by the desktop (windows/recipes, main 1dad04a8a): 7 food play recipes PASS in TestPlace4
  (food.finish NOT RUN, needs a Profile grant), with the live glass-noodle held-bite fix (FoodMeshModels.meshedIn);
  MOONLIGHT saved after it. wsl-setup profile fix d3a382bd2 applied on the desktop.
- Shut down 2026-11-20 (the user: "Shut down"): Mac serves and auto-pull stopped (`places.sh stop`, ps clean); the
  desktop asked to stop its 34876/34877 serves. No builder or job running. Still unlanded: rust-land-trim/rust-watch,
  rust-83-script d6371d109 (keys 7bb7fa6cb). Next candidates: wire the 5 uploaded animations, the cosmetic
  blank ids, brief 83 item 6, brief 72's parked items.
