# Director handoff

## Priority one for the next session

The user put the [26 December engineering audit](reviews/astra-persistent-4437a1708-20261226T054101Z/summary.md)
ahead of the older open items below. [Brief 90](prompts/90-audit.md) is active.
Use the [finding register](reviews/astra-persistent-4437a1708-20261226T054101Z/remediation.tsv)
for decisions and evidence. A plan reference alone does not close a finding.
The accounts, operations and gameplay plans reference all 43 High findings
and all 362 bug and reliability rows. The follow-ups cover lower severities.
Read [independent validation](reviews/astra-persistent-4437a1708-20261226T054101Z/plan-validation.md)
before releasing a change. Keep settlement off. The one gate exception in
brief 90 was used for the formatter repair at 96f3c98b1.

The user confirmed “Published” on 26 December 2026 after MOONLIGHT synced
ca0bd6966. Later changes are separate from that publication. Live server
behavior has not been independently verified.

Through 95bb20cb5, 34 High and seven Medium findings have fixes on main.
Two additional High findings have partial fixes. SHOW-01 allows a fresh
ballot after rollover but retains the original settlement risks with SHOW-03.
For VD-12 wrap history survives a failed read, but a bite during
the outage still needs recovery. See the [code review](reviews/astra-persistent-4437a1708-20261226T054101Z/code-review.md)
for test scope and unresolved cases. For ACCOUNT-17 preserve incomplete
progress and honor the next legitimate completion once. Do not activate a
new writer while older writers can replace its evidence. The release excludes
the goal migration. The local, test-only proof at 4a3f543f6
passed 14 cases. It is separate from the runtime. Use the review's remaining
writer scenarios before integrating production code. Keep the current project
handoff process. The [performance ideas](reviews/astra-persistent-4437a1708-20261226T054101Z/performance-ideas.md)
cover all 99 performance findings. No measured gains are claimed.

Third batch from ee584a0e6. The sky builder investigated flight, the
accounts builder planned recovery and the gameplay builder planned dining.
The director holds MOONLIGHT and assigns each test independently.
TestPlace2 is for flight, TestPlace for dining and TestPlace3 for seating.
The four plan-*-third files and matching validation reports in the audit
folder cover the approved scopes. Keep compatible storage defaults and
settlement disabled. Never put the contact fixture in the delivery.

The first deliveries covered profile and work (TestPlace), repository tools
(offline), gameplay and HUD (TestPlace3). Reassign on resume. Rojo command
97069 serves 34872–34875 with auto-pull. All four connected through Rojo
7.8.1. Recheck before reuse. TestPlace3 retained six unmapped ScratchNeedle
modules. MOONLIGHT matched mapped script sizes at a73a90449. Save requested.
TestPlace passed dining turnover at dba9cef6f and a server shift,
kimchi placement, regrilling and hover preview at 3bcf62025.
Use TestPlace2 for the sky-car trial. It and MOONLIGHT have six tagged
pads and the car template. TestPlace3 has neither, even when its scripts
match. TestPlace3 remains at 9e5df6496. TestPlace2 passed the repeat Gust
flight at eb6ea7fe9. The tester saw a placement retry before a supported
exit. TestPlace2 passed the Gust seat follow-up at 95bb20cb5.
Street spawn returned NoSpot. See the third batch in code-review.md. Multiple
passengers and permanently blocked routes remain unverified.
The user said “Set a standing rule to
default to the newest ROJO version.” See docs/ops/rojo.md.

Start with the [verification record](reviews/astra-persistent-4437a1708-20261226T054101Z/verification.md)
and summary sections 6, 14 and 15. Recheck findings against current main since
the audit baseline was `4437a1708`. Track decisions and verification evidence
by original finding ID across the 525 consolidated findings. Distinguish
confirmed defects from cases that still need live evidence or profiling.

## Shut down (2026-11-27; the user: "shutdown session")

- Brief 86 items 1 to 7 all landed; nothing in flight, no branch unlanded. Builders sound, meshes and g4 stopped at
  safe points; area files on main (sound b3975e783, meshes 7e10d6ba7, mb4 10c4a3b15). Every Rojo serve and the main
  auto-pull stopped (`places.sh stop`). MOONLIGHT: saves were asked after items 1 and 4/5; confirm on resume.
- Next director: new builders from the area files (no builder survives its session); open items in the section below.

## Live: brief 86 bug fixes, items 1 to 7 done (2026-11-27)

- Serves up: 34872 MOONLIGHT (+ auto-pull), 34873 TestPlace2, 34874 TestPlace, 34875 TestPlace3 (at 8c9bbcb93);
  all connected. Builders sound (`sound.md`), meshes (`meshes.md`), g4 (`mb4.md`), all idle, nothing in flight.
- Items 1 to 5 as before (hall music, table meshes turned, music slider, cosmetics turned, 15 uploads); MOONLIGHT
  writes for 1 and 4/5 done, saves asked. Item 6 (take the decks on the first press, pending outline) 83c75d688;
  item 7 (one refusal-notice path, the DJ role ends on leaving its venue, one leave path, items 7.1 to 7.8)
  10c4a3b15; both runtime, no MOONLIGHT write.
- Open, not briefed: the DECKS header notice never captured; LEAVE THE DECKS FIRST not reached live; the LEAVE THE
  DECKS? confirm takes no keyboard/gamepad focus; TestPlace3 hangs Play after each run (the user won't press Play or
  click: BUILDER.md); TestPlace2's sound settings; ContentId console lines.

## Live: brief 85 round 2 LIVE in MOONLIGHT and saved (2026-11-25; the user: "saved")

- Landed on main 1b9bf87ee (squash of lasers-85-r2 at 33dffa2c9; flags on, item 26). Plays: reruns at 18d6d0977 PASS
  at both venues (ECLIPSE TestPlace, HANMADANG TestPlace2), 0 console errors.
- MOONLIGHT Part 2 by writer-85: ClubRig unit grafted (Pan 180, Tilt 135), rows 58559 / 306959542, locks PASS, counts
  equal, Building SwapStamp d8572f61-8e47-4809-9070-701b1356b91e, sky mask sums unchanged, backups removed. Saved by the user.
- Rojo: two Rojo plugins were loaded in MOONLIGHT and doubled every add (61 duplicates, removed); serve 34872 restarted
  on the user's word, reconnected through one plugin (rojo.md quirk added).
- Builder lasers stopped at 416k tokens; its state and open items: docs/builders/lasers.md. Test place serves stopped;
  the user was asked to close TestPlace and TestPlace2.

## Close-up: brief 85 fix session (2026-11-25; the user: "I want to start close-up now.")

The user: "Begin work on the fixes for lighting and lasers. Current scope is only to resolve those issues, and deploy
the new set of lighting and lasers to MOONLIGHT." Rojo serves and the main auto-pull are stopped (`places.sh stop`, ps clean). TestPlace2 is at 0eb986b00, TestPlace at
4c4fb0f97; neither moved. MOONLIGHT unchanged, no save due.
- Fable reviews done (9660ca26e): docs/reviews/85-review-{eclipse,hanmadang,verification}.md. They refute close-out
  leads 3 and 6 in part: the settings hook took, RUNWAY lasers and ECLIPSE's 0 pools were recipe faults, the LED strips
  were driven (CANOPY's 0.3 hold). Proven engine faults: one look per laser by plan order (CAROUSEL 12 of 32 beams),
  REDUCE MOTION's reduced forms never drawn (ECLIPSE gets no pattern), the ring-head cap under patterns.
- The user's rulings: items 26 (live with both flags on), 27 (patterns own all ring heads), 28 (ring lasers ride).
- Fix plan sent to lasers (one branch: flags-on offline harness red first, recipes calibrated on it, frame resolved
  once in the session step, looks by membership, a per-renderer contract; no fix for unproven causes). Then parallel
  Plays (ECLIPSE on TestPlace, HANMADANG on TestPlace2), then the MOONLIGHT turn (85-turn-expected.md beside the repo).
- **Paused at close-up:** lasers-85-r2 at 97c6f3b29 (pushed; no runtime code changed yet). Steps 1 and 2 are WIP: the
  ECLIPSE harness is RED on REDUCE MOTION, the reduced lasers, the black beat, the hit, drop flashes and head lag; the
  stadium harness world runs, with no suite yet. The recipes are built, with calibration open. Step 3 is not started.
  Pause record and first resume action: docs/builders/lasers.md on lasers-85-r2. Play brief draft:
  k-bbq-roblox-lasers/85-r2-play-brief.md.
- **Next director, first action:** restart builder lasers from that area file (on lasers-85-r2) to finish the harnesses,
  then step 3. Open item to settle: ECLIPSE landing is 16 lights by spec (12 heads + 4 pars); LandingRig lights heads
  only (build to the spec).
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
