# Director handoff

## Live state (2026-11-11, resumed; k-bbq-roblox-5c)

**Sessions.** k-bbq-roblox-5c directs buildings and construction (brief 60, the towers). It owns every Rojo serve and the
main auto-pull, and manages the shared places: regenerations, folder-vanishing ranges, project-file changes, MOONLIGHT
turns and checkout moves go through it (lean multi-director rules). The session "gameplay" directs the player gameplay and
DJ work (brief 61, `docs/M1-HANDOFF.md`).

**Places.** All five serves and the main auto-pull run under `tools/director/places.sh` (pids and logs in
`/private/tmp/moonlight-director/`; `places.sh status`). MOONLIGHT 34872 (main; Seoul
ea47fef26d93 in all six sections after brief 60, 404,612 parts, plus gameplay's hall turn); TestPlace2 34873 (b2, at 1d5c014ca);
TestPlace3 34875 (b3, at 8113b8179); TestPlace 34874 (gameplay's g1, at 5d4760e69); TestPlace4
34876 (gameplay's g2, at 5d4760e69). All connected by the user.

**Builders (subagents of this session, message by name).** b4 (from 2026-11-11, no test place) holds Rust tooling, brief 62
(`docs/builders/b4-rust.md`); tell it when b2's regeneration ends (it builds with CARGO_BUILD_JOBS=2 until then). b2 holds the kit, SKY GATE, the site and
roads, Below, the train and the deploy pack, plus GUST and Production (laser_aim_windows after the regeneration). b3
holds NEEDLE, the roof and the Stadium.

**At compaction (2026-11-11 evening, second).** Dashboard http://127.0.0.1:34900/ (`places.sh dash`). Builders
(message by id): b2 a37eb2f2070960637; replacing at the user's word (2026-11-11 night): b3 a091dea1534c7a8b7 -> ab1abb97173399272,
b4 a9d7ff3b8e764100b -> ae4c4dc994f982edd, b5 a28ed945a9c35f14f -> aa1927a1bf980c927, b6 aedc4b3ca454db050 ->
ada52adb5d183ca02 (the new ones ramp up read-only until each old one's area-file sha arrives, then take over; TaskStop
the old one at once). Replace at 400k `subagent_tokens` (b3 is at about 330k). Helper hand-backs often reach the director:
forward each to its builder. Machine load ran at 55: b5's implementers run at CARGO_BUILD_JOBS=2 with at most two
check.sh runs, and b4 runs one landing at a time, until towerfix2's regeneration ends.

- **towerfix2** (b2, local b2-sp-towerfix2 68b1583e6 in k-bbq-roblox-b2-sp5): the tower, Production, Below and Site
  locks plus the zone (b3-65-dark-r) are folded. Planting and lights are now locked too: everything under DalbitSeoul
  is locked (DIRECTOR.md). Waiting on:
  - b2's Towers-writer lock implementer ae5b1092680846aae;
  - b3's NEEDLE batch: A adafd06b3554e49b3 is dropping 003's cap plate (b3-rig-lower); B a9d1cfc7021f18210 is
    rebasing and probing (b3-needle-roof).

  Then b3 hands both to b2, and b2 runs timed `--only` suites and the gate and asks for the hold (`places.sh hold
  seoul_plan_check prepared_freshness --regen towerfix2`). The regeneration and the turn are timed as the Python
  baseline. The expected diff carries the stale Site page (6,161 against 7,257 rows) and 133 unexplained Site parts,
  which the writer names or stops on. b5 remakes its oracle dumps after. Then tell gameplay.
- **Brief 64, the Rust tower rebuild (b6):** items 17-22.
  - The study is the floor; its code is ported to `tools/rs/seoul-facades`, with parity on the study's `#export`, plus
    game detail and ground level. Palette 01. Spec: docs/detail-notes/64/facade-3d.html (34a610342).
  - Plan: b6-64-plan 7bf9bae0e. User answers in item 21: designed stadium terminations, GUST junction 92 (top stays
    3,000, which I told the user), walkable terraces with lift stops, floor 181's garden kept until its runtime moves.
  - A new Fable agent ab430ad1aa1b0a447 is revising the study to scratchpad/facade-3d-r2.html: STADIUM view at the
    real sites (turns GUST 29.072, NEEDLE 270, SKY GATE -209.037), terminations, junction 92, terrace lift doors,
    room grids in the export. When it reports: read the whole file, republish to
    https://claude.ai/artifact/K8oX5hDCgqkYsWKr38NYLd, and on acceptance commit it as the spec. Then b6 ports F4-F6.
  - b6 is running wave 0 from b5r-62-seoul-land and F1-F3, F7, F8.
  - b6's count-compare helper (scratchpad/b6/count-compare.md) answers the user's doubt about about 49,600 parts
    against 85,349 today. It covers today's classes, exact against estimated, today's classes with no plan line, and
    under-lowering (the glass floor lines by day). Bring it to the user.
- **b5:** landing b5r-62-seoul-land after b4's flush fix (a5f1eb658); one run, a failure reported, not rerun. Six
  implementers on P8-P12 and the retirement. Brief 65 glass and doors' leaves.
- **b4:**
  - the timing-assert sweep;
  - the wrapper-runs-another-worktree's-binary bug (one shared link step, the gate's as a user diff);
  - the known-red store fix;
  - the dash's cold /state;
  - wire-land.diff and wire-places.diff for me to apply after its Rust side lands (writer name `director-5c`).
- **Gate-key diff** (b4, scratchpad/gatekey/): reviewer a93cbb6b3f40961d1 is checking soundness (REVIEW.md). To the
  user only if sound, with .robloxrc added.
- **Brief 65:** the zone rides towerfix2. The doors runtime is at b3-65-doors a55ddbc3e, with Kit values confirmed
  (1ded5e6fa), waiting on b5's Rust Stadium leaves.
- **Rules added this session:**
  - tests are deterministic (BUILDER.md "Tests stay cheap");
  - no peer acknowledgements;
  - a hand landing runs which_suites' named suites;
  - a rule carried into a new area says why it holds;
  - generated roots lock whole;
  - an artifact is built as drawn, and a study is the floor.
- **Next session's list:** brief 61 item 140 venue DJ (gameplay leads), tower interiors, the Sky Garden runtime move
  (brief 64 item 14).

## Earlier states

Every earlier live state, pause and close-up is in `DIRECTOR-HANDOFF-history.md` (newest first).
