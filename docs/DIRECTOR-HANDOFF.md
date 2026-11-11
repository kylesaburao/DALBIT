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

**At compaction (2026-11-11 late night).** Dashboard: http://127.0.0.1:34900/ (`places.sh dash`; every task checks in with
`mcheck`). Builders (subagents of this session; message by name or id): b2 (a37eb2f2070960637), b3 (a091dea1534c7a8b7),
b4 (a9d7ff3b8e764100b), b5 (a28ed945a9c35f14f), b6 (aedc4b3ca454db050, Rust tower facades, brief 64 items 17-18:
plan first, `docs/builders/b6-rust-facades.md`). The old b2, b3, b4 and b5 are replaced and stopped; never resume them.
Replace any builder at 400k `subagent_tokens` and stop the old one only after its helpers are finished or handed over.

- **towerfix2, one regeneration and one MOONLIGHT turn** (b2, local b2-sp-towerfix2 e4610b998 in k-bbq-roblox-b2-sp5):
  tower lock flags and chamfer samples (brief 60 director's calls); Production and Below locks folded; Site lock
  implementer running; b3's NEEDLE batch (brief 60 "NEEDLE through the stadium roof": rig portal columns lowered to the
  79.058 limit, 003 at the skin top 106.725, tower stone trimmed at the stadium envelope, roof closed, check
  towers.clear-stadium-envelope) and b3-65-dark (the stadium darkness zone, eda3572af) to fold. Then b2 asks me for the
  hold (`places.sh hold seoul_plan_check prepared_freshness --regen towerfix2`), regenerates (numerics too), lands,
  and sends the expected diff for Towers, Roof, Below, Site and Production; I release the turn (one writer, gates only).
  Then tell gameplay (Hanmadang DJ build waits for it, brief 61 items 146-148).
- **b3:** NEEDLE batch implementers running; brief 65 doors runtime offline (generator part waits for Rust Stadium);
  TestPlace3 at eda3572af.
- **b4 (new):** checking the old b4's three helpers (Kit narrowing, gate-key diff, run_suites) after I stopped the old
  b4; gate delete running. Gate-key diff goes to the user to apply (gates.md route). Queued: run_suites switch, then
  `--cache`/`--known-red` sign-off, process-script and tools/dash suites, brief 63 wiring.
- **b5:** Rust seoul integration pass 2 check.sh running (b5r-62-seoul b17cdae30); then oracle comparisons, landing
  (`land.sh --director`, cleared), curb/fin retirement, wave 2, the lattice as first timed family. Carries
  brief 65 glass and doors (brief 64, the Folder/Model item and the deploy driver moved to b6).
- **Brief 64 tower facades:** the 3D study is the design (artifact https://claude.ai/artifact/K8oX5hDCgqkYsWKr38NYLd,
  source scratchpad facade-3d.html). Fable agent adca99ad429740064 is revising it: NEEDLE calmer (item 15), then the
  colour comparison (item 16: ORIGINAL beside the proposal docs/detail-notes/64/colour-handoff.md, palettes 01-04).
  Republish (read the whole file first), then on the user's acceptance commit its source to
  docs/detail-notes/64/facade-3d.html as the spec (rules.md "An accepted design artifact is the spec").
- **Brief 65 Hanmadang dark:** zone rides towerfix2; glass and doors' geometry wait for the Rust Stadium.
- **Rules added tonight:** rules.md "Tooling is Rust" (all future work on Rust; algorithmic improvements in scope),
  gates.md fast gate and gate-code route, cache shared in the main checkout, BUILDER.md holds/stops/mwait/mcheck/hand
  landings, rules don't grow (DIRECTOR.md), accepted artifact is the spec, builder replacement stops the old agent.
- **Next session's list:** brief 61 item 140 venue DJ (gameplay leads), tower interiors, the Sky Garden move's runtime
  follow-on brief (brief 64 item 14).

## Earlier states

Every earlier live state, pause and close-up is in `DIRECTOR-HANDOFF-history.md` (newest first).
