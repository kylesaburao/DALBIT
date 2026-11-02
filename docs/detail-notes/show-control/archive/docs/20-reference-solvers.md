# Reference solver inventory and guarantees

The Python package under `reference/psc` is executable and uses the standard library. It is a mathematical/contract reference, not a deployed game engine or complete implementation of every production subsystem. Its algorithms are intentionally small enough to inspect and port. Run the tests from `reference/` with `python -m unittest discover -s tests -v`.

| Module | Implemented solver/reference | Guarantee / limitation |
|---|---|---|
| clock | Strict beat map, forward/inverse interpolation, transport anchor, event cursor, keyed variation | Deterministic within numeric assumptions; linear beat phase has derivative jumps. |
| geometry | Vector arithmetic, forward/inverse aim branches, reflection, ray/AABB, ring phase, equal-arclength ellipse samples | Nearest pose is local, not a globally continuous multi-cue IK path; ellipse arclength numerical. |
| topology | Opposed-side mirror pairing and graph distance | Optimal matching for the stated local linear costs; no global aesthetic optimality. |
| assignment | Rectangular Hungarian and dummy unassigned slots | Exact linear assignment for finite input costs; not quadratic crossing optimization. |
| motion | Rest-to-rest quintic, exact derivative-based duration bounds, sinusoid period bound | Proven bounds for these profiles; not general nonzero-boundary time-optimal control. |
| patterns | Orbit/eight/wave/pulses/fan/halo/noise building blocks | Generators, not full renderer or every catalogue composition. |
| atmosphere | Exact scalar density, preparation source, implicit zone mixing, optical proxy, ballistic/drag particle position | Small dense graph solver; artistic field, not CFD or physical ventilation. |
| planner | Phrase-level DP with energy/fluidity fit, transition exclusions, repeat cap and rare count | Exact for its small stated state; production includes richer features/constraints. |
| budget | Whole-bundle multidimensional greedy selection, flash-cluster timing guard | Heuristic allocation; flash count is not final-image accessibility validation. |
| compositor | Scalar replace/multiply/add/cap authority | Direction ownership and full engine leases remain specified integration work. |
| audio | FFT, RMS, bands, centroid, flux, normalization, correlation alignment | PCM features only; no MP3 decoder, mood weights, beat/section ML or LUFS. |

## Solvers specified but not fully implemented here

Full source-decoding/ML pipeline; calibrated mood-confidence estimation; phrase/downbeat inference; full capability-binding compiler; arbitrary mesh focus geometry; continuous IK branch optimization; general velocity/acceleration-boundary constrained spline/QP; interval proof for arbitrary trajectories; sparse large-zone atmosphere factorization; production multi-tier quality knapsack; final-image flash evaluator; complete Roblox/other-engine adapters; network transport and operator UI; cross-server coordinator.

These are not hidden behind no-op functions. Their requirements, equations, interfaces, fallbacks and acceptance tests are described in the corresponding documents. Shipping them requires implementation and engine validation. The runnable subset exists to reduce mathematical ambiguity and supply test oracles, not to falsely imply the entire product is complete.

## Porting rules

Keep radians/seconds/meters consistent; explicitly convert at adapter boundaries. Match interval conventions and edge cases. Preserve UTF-8 hash serialization, integer overflow semantics and tie-breaking. Never substitute Luau table iteration order for stable sorting. Retain separate logical and renderer IDs. Validate nonfinite input, zero lengths, singleton arrays, unreachable targets and missing capabilities.

`reference/luau/Contracts.luau` describes first-pass typed boundaries. `KeyedRandom.luau` shows exact 32-bit multiply decomposition to avoid double-precision loss in a direct 32-bit×large-prime product. Golden vectors are in `examples/hash-golden-vectors.json`. The Luau files are not reported as tested until run under the target toolchain.

## Reproducible checks

`tools/validate_artifact.py` validates schemas when jsonschema is installed, performs semantic checks with the standard library, checks local documentation links and reports artifact content. `tools/benchmark_reference.py` runs a scoped CPU math benchmark. `tools/render_diagrams.py` regenerates DOT images when Graphviz is installed. Rendered diagrams and test outputs are already bundled so the archive remains readable offline without these tools.
