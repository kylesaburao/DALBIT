# Validation strategy and acceptance criteria

## Test layers

Pure math tests cover beat inversion, hashing, assignment, reflection, inverse aim, ray clipping, quintic bounds, sinusoidal bounds, density integration/conservation, particles, scene planning, resource bundles and event semantics. Contract tests validate supplied JSON and semantic relationships. Engine adapter tests validate actual pivots, fixture IDs, property ownership, audio behavior and visual output. Full-show tests validate perception, performance and accessibility on target devices.

These layers are not interchangeable. A correct target solver can still be mounted backward. A CPU-efficient evaluator can still produce excessive transparent overdraw. A scene can be deterministic and aesthetically poor.

## Required rig matrix

Empty rig; one head; odd count; missing mirror partners; unequal projector ray counts; fixed-only venue; no haze; no laser; irregular orientation; nonuniform heights; disconnected zones; moving mount extension; duplicate IDs rejected; 4,096 logical-device stadium. Bind the same portable score to all supported cases and inspect downgrade reports. A legal no-output result is preferable to inventing capabilities.

## Required music matrix

Silence, constant tone, sparse percussion, sustained sub-bass, very compressed loud material, hardstyle, melodic breakdown/drop, syncopated DnB/breakbeat, variable tempo, 3/4 or 7/8, pickup bars, rubato/no stable beat, multiple drops, fake drop, different asset edit, leading silence and uncertain mood. Human-review labels are needed for subjective accuracy; synthetic tests alone cannot validate mood.

## Invariants and adversarial cases

| ID | Acceptance condition |
|---|---|
| A01 | Zero fixtures produces no exception and preserves transport/semantic events. |
| A02 | Odd counts never duplicate a fixture into two exclusive roles or create self-pairs. |
| A03 | Unloading/reloading renderer handles does not alter logical phase, group or scene. |
| A04 | Arbitrary seeks reconstruct continuous state within numeric tolerance, without replaying skipped bursts. |
| A05 | Pause/resume does not double-fire events; loop/new epoch can replay intentionally. |
| A06 | Every assigned trajectory is reachable and within velocity/acceleration/jerk/range constraints under its declared validation method. |
| A07 | Every output channel has exactly one final engine writer through automatic/manual/rollback transitions. |
| A08 | Hard caps and player settings survive all staff/event combinations. |
| A09 | No unsupported capability survives binding without an explicit fallback/rejection. |
| A10 | Beat/downbeat phase is independent of the selected flash subdivision. |
| A11 | Scene sequence and variation match across evaluation order and renderer availability. |
| A12 | Resource queues and event ledgers are bounded; stale cosmetic work is dropped. |
| A13 | Published bundle hashes and schemas agree on all clients; mismatch enters a defined fallback. |
| A14 | Audio alignment passes agreed residual tolerances on the actual game asset. |
| A15 | Target-device capture/performance testing supports the claimed quality tier. |
| A16 | Final-image flash/accessibility review covers combined scene effects and camera viewpoints. |
| A17 | Operator messages are validated, idempotent, scoped and revision-aware. |
| A18 | Fallback graph terminates; no unsupported scene causes infinite recursion. |

## Numeric tolerances

Proposed reference tolerances: vector-direction dot error ≤1e−8 for nondegenerate inverse/forward roundtrip; beat/time roundtrip ≤1e−9 seconds on reference doubles; replayed target values within 1e−6 engine-independent units before adapter quantization; bound checks include a documented numerical margin. Production tolerances depend on adapter numeric types and asset scale. Do not apply a meter-scale tolerance blindly to a million-unit world.

Sampled arbitrary-curve validation must state sample interval/adaptive criterion and remaining uncertainty. Analytic bounded profiles can claim analytic bounds; random sampling cannot prove global limits. Test extrema near singular aim and wrap boundaries deliberately.

## Golden traces and differential testing

Store input bundle hashes, selected scene IDs, group mappings, key variation values, representative poses/intensities and event IDs at landmark timestamps. Compare Python and Luau using shared golden vectors. The delivered Python tests are run; the Luau sketch remains pending actual Luau/Studio verification. Add 30/60/144 Hz, irregular frame-delta and out-of-order seek evaluation tests in the engine test suite.

## Performance methodology

Separate compile time, CPU evaluator cost and rendered performance. For the reference benchmark, record environment, input sizes, repetitions, median/observed maximum and exact work; estimate tail percentiles only with sufficient samples. For Roblox, use its profiling tools [S12](22-sources-and-evidence.md#s12), capture worst-case camera/particle/light loads, and test degraded tiers. Do not extrapolate Python ns/fixture into a Roblox FPS claim. Store baselines only after running the real adapter; never populate them with invented values.

## Release gates

Schema/semantic validation → mathematical unit/property tests → deterministic golden traces → adapter integration tests → original game's type/code-quality gates → target-device visual/performance captures → accessibility review → controlled rollout. Each gate has evidence, not a checkbox assertion. A failed gate blocks the relevant feature or selects a documented restricted fallback. No gate baseline is silently raised to accept new debt.

## Included execution results

See `../validation/solver-tests.txt`, `schema-validation.json`, `benchmark.json` and `artifact-audit.json` once generated. These reports describe only work actually run during artifact creation. `../STATUS.md` lists what was not run.
