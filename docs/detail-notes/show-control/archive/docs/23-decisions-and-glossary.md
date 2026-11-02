# Architecture decisions and glossary

## Decisions

**ADR-01: compile musical intent before rendering.** Chosen over direct audio-to-fixture mapping because whole-song anticipation, repeatability and heterogeneous rigs need persistent plans. Reactive fallback remains available but has fewer promises.

**ADR-02: separate ShowScore from BoundShowPlan.** The same song interpretation can bind to different venues without redoing audio analysis. A bound plan changes when geometry/capabilities change; the analysis need not.

**ADR-03: complete logical manifest, partial renderer availability.** Chosen to preserve identity under streaming and quality reduction. A client cannot infer global topology solely from loaded objects.

**ADR-04: topology fields before individual fixture scripts.** Spatial phase/UV/path/graph coordinates provide scalability and consistent formations. Explicit authored overrides remain necessary for deliberate irregular designs.

**ADR-05: independent movement and illumination channels.** Prevents a combinatorial explosion of hardcoded looks and supports dark travel, steady swirl and stationary rhythmic pulses.

**ADR-06: canonical musical beat, separate effect grid.** Prevents flash limits from changing dancer/DJ timing. Safe/reduced effects select subdivisions independently.

**ADR-07: stable offline decisions and local quality.** Scene/group semantics match across clients; cosmetic representation may differ. No false promise of cross-device bit-identical particles or pixels.

**ADR-08: scoped expiring authority with one property writer.** Preserves operator flexibility without controller conflicts or unbounded stale overrides.

**ADR-09: analytic/baked motion before frame-integrated motors.** Supports arbitrary seeking and late binding. Stateful recovery is an explicit exception with visible/dark catch-up policy.

**ADR-10: measured budgets and coherent degradation.** A 4,096-device manifest does not imply 4,096 real lights. Match implementation claims to measurements.

**ADR-11: first release does not require live ML, CFD or global optimization.** Known tracks, static rigs, bounded clusters and analytical atmosphere cover the central product. Richer solvers are optional extensions with explicit interfaces.

**ADR-12: preserve ECLIPSE while extracting.** Interim bus bridge avoids a risky rewrite; the final package uses an adapter so another game does not inherit Kit, names, palette or pit geometry.

## Open implementation decisions

Choose target devices and total frame/memory budgets; production audio source access and model licensing; exact PCM/feature preprocessing; model-confidence calibration; transport audio-sync tolerances measured in the target engine; authoring UI platform; whether native particles or analytical proxies are needed for replay; production general trajectory solver; visual flash-analysis tool; and engine-specific quality tiers. These are explicit inputs to implementation, not invented answers hidden inside the plan.

## Glossary

**Analysis**: observed or estimated musical data with provenance and uncertainty. **Score**: intended scene sequence, independent of venue. **Bound plan**: score resolved onto a particular manifest. **Manifest**: authoritative logical rig definition. **Fixture**: one logical controllable device. **Subchannel**: ray, cell or output within a fixture. **Renderer handle**: optional current engine object representing a logical output. **Zone**: spatial/semantic area with transforms and policy. **Topology**: ring/path/surface/graph relationships. **Formation slot**: a role/trajectory position assigned to a compatible fixture. **Intent**: desired channel output before authority/constraints. **Lease**: scoped temporary authority. **Epoch**: discontinuous playback identity. **Revision**: ordered state change within a session. **Continuous cue**: state evaluable at any timestamp. **Transient event**: one-shot with explicit crossing/replay policy. **Rarity budget**: allowance for special moments, independent of brightness. **Quality bundle**: coherent group whose representation degrades together. **Fallback**: approved simpler behavior for unsupported/infeasible output.
