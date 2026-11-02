# Coverage and traceability

This matrix connects the discussion to the delivered artifact. “Specified” is not a claim that production code already exists. All unimplemented integration work remains visible in [STATUS](../STATUS.md) and the implementation roadmap. Document numbers below refer to the [root index](../README.md).

| Requirement or behavior | Documents | Concrete artifact / design | Delivery state |
|---|---|---|---|
| Portable game package; no fixed ECLIPSE counts | 00, 01, 17 | Engine boundary, capability manifest and importer | Architecture specified |
| Zero, singleton, odd and asymmetric fixtures | 05 | Seven venue examples; N=0/N=1 pattern and pairing tests | Reference + tests |
| Large venue, multiple floors/rings/trusses | 05, 14 | Hierarchical zones; stable ring/path/UV/graph coordinates | Reference primitives + production compiler specified |
| Arbitrary projectors and unequal rays per projector | 08 | Device/ray hierarchy; normalized sampling; laser_fan | Reference + pattern specification |
| Unequal LED/pixel counts and architectural surfaces | 09 | Coordinate fields independent of device enumeration | Field primitives + adapter specified |
| MP3 source, ownership and exact edit identity | 02, 03 | Authorized input; source/decode identity; no audio redistributed | Pipeline specified; no real audio processed |
| PCM FFT, RMS, bands, centroid, onset flux | 03 | audio.py; synthetic signal tests | Implemented reference |
| Integrated/short-term loudness and normalization | 03 | Relative/absolute separation; silence guard; LUFS external tool | RMS/normalization implemented; LUFS specified |
| Beats, downbeats, meter, phrases, tempo changes | 03, 04 | Beat/structure algorithms; explicit beat knots and meter segments | Interpolation implemented; inference integration specified |
| Chroma, recurrence and section/drop detection | 03 | Feature matrix, recurrence and novelty; confidence/correction | Specified |
| Stem estimates and instrument roles | 03, 06 | Optional source separation; uncertain events and weighted mapping | Specified; no weights bundled |
| Mood/valence/arousal/aggression/tension/atmosphere | 03, 06 | Continuous descriptors; model output calibration and confidence | Specified; not a trained model deliverable |
| Offline lookahead and analysis/playback alignment | 03, 04 | Offset correlation, affine calibration, upcoming-event preparation | Alignment reference + protocol |
| Song-relative vs catalog-relative intensity | 03 | Robust quantiles, absolute energy and intentional author override | Reference normalization + policy |
| Scene/profile versus context versus runtime state | 12, 15 | Independent axes, lease and quality policies | Fully specified |
| Normal / Club / Rave / Event migration | 12, 17 | Compatibility mapping without importing old ownership assumptions | Specified migration |
| Ambient / Melodic / Progressive / Hypnotic profiles | 12 | Profile preferences and 16 complete preset records | Data + specification |
| Industrial / Hardstyle / Breakbeat / Cinematic profiles | 12 | Same preset vocabulary with different scoring preferences | Data + specification |
| Nocturne / Orbit / Tidal / Hypnosis | 12 | Feature centers, heads, lasers, architecture, haze, fallback | Complete starting data |
| Machine / Hammer / Fracture | 12 | Staccato, paired and syncopated compositions | Complete starting data |
| Convergence / Void / Ignition | 12 | Anticipation, dark travel and release | Complete starting data |
| Bloom / Supernova / Afterglow | 12 | Expansion, rare impact and residual atmosphere | Complete starting data |
| Counterpoint / Finale / Rest | 12 | Layer independence, ending and no-drama baseline | Complete starting data |
| Aim separate from intensity and true light | 07, 11 | Target, pulse, shaft, lens and environment channels | Reference + adapter contract |
| Mirrors, banks, chases, adjacency and assignments | 05 | Pairing solver, Dijkstra, exact linear assignment with dummy slots | Implemented reference |
| Global crossing minimization distinction | 05 | Quadratic coupling; bounded local repair not Hungarian claim | Explicit limitation + proposed algorithm |
| Orbit / ellipse / equal arclength / figure eight | 07 | Parameterized target geometry and normalized phases | Implemented reference |
| Fan / converge / mirror / pendulum | 07 | Generators and transformation composition | Primitive reference + formulas |
| Braids / crown / ripple / mechanical march | 07 | Counter-rotation, radial modulation, delays, bounded joints | Formula specification |
| Follow leader / spiral / tidal / polygon / drift | 07 | Delayed fields and smooth target maps | Formula specification + noise primitive |
| Head pan/tilt inverse aim and mount coordinates | 07 | Branch enumeration, ranges, singularity and world/local transforms | Implemented local inverse aim; global continuity specified |
| Velocity/acceleration/jerk-limited head motion | 07 | Exact rest-to-rest quintic and sinusoidal bounds | Implemented + dense-sample tests |
| Continuous-boundary transition optimization | 07 | Quintic endpoint linear system, extrema, constrained fallback | Specified; not complete optimizer |
| Laser cross / fan / alternate / scan / stabs / chase | 08 | Ray parameter field + masks + envelopes | Primitives + exact construction recipes |
| Curtain / scissors / counter-sweep / tunnel / lattice | 08 | Independent projector transforms; beam geometry limits | Formula specification |
| Pendulum / wavefront / heartbeat / stack | 08 | Wave/phase/intensity expressions | Formula specification + pulse primitives |
| Collapse-bloom / gate / negative space / frozen | 08 | Geometric scale and sparse active masks | Formula specification |
| Call-response / fragmented chase / unit independence | 08 | Per-group delay and hash-scored masks | Specified + keyed variation |
| Laser visibility, clipping, occlusion, line count | 08, 14 | Ray-volume intersection, cached clipping and quality policy | Ray/AABB reference; engine raycast integration specified |
| Halo patterns: chase/counter/spiral/comet/ripple/scanner | 09 | Ring/path/surface phase fields | Reference lobe/wave + formula catalogue |
| Halo barfill/halves/alternate/quarters/rings/sparkle/strobe | 09 | Masks, harmonics and deterministic sparse fields | Formula catalogue |
| Halo lunar drift/clockwork/broken/phase lock/embers | 09 | Modular fields and shared spatial phase | Formula catalogue |
| Halo eclipse/aurora/hold-release/concentric impact | 09 | Envelopes, low-order harmonics and coordinated timing | Formula catalogue |
| LED wall, DJ face, VIP floor and architecture | 09, 17 | Generic pixel/architectural adapters, venue role tags | Specified |
| Haze clear/veil/velvet/billow/silhouette/moon mist | 10 | Persistent density, source, drift and spatial weighting | Catalogue + exact scalar/graph reference |
| Haze pressure/pulse clouds/impact/residual/fade | 10 | Source envelopes and lookahead; no instantaneous clearing | Catalogue + preparation solver |
| Density decay, preparation, diffusion and mass | 10 | Exact scalar ODE; volume-correct conservative implicit graph | Implemented reference + conservation tests |
| Optical haze and visible shafts versus physical light | 08, 10 | Optical proxy and separate adapter gains | Reference proxy; rendering calibration required |
| CO2-style virtual jets, confetti, virtual sparks | 10 | Per-nozzle phase schedules, cooldowns, budgets, virtual-only semantics | Scheduling spec + particle reference |
| Particle lifetime, deterministic reconstruction | 10, 04 | Analytical ballistic/drag trajectories; native particle limitation | Implemented equations; native rendering not deterministic |
| NPCs, DJs, dancers, glowsticks, camera shake | 01, 15, 17 | Semantic subscribers; optional comfort-gated host features | Specified contracts, not portable gameplay implementation |
| Primary/secondary/ambient/impact composition | 11 | Role allocation and coordinated families | Specified + whole-bundle budget primitive |
| Follow / counterpoint / response / reveal / isolation / escalation | 11 | Shared phase, gates, delays, family masks and staged joining | Specified |
| Energy is not spectacle; scarcity and contrast | 06, 11 | Feature-fit DP, rare budget, repetition, negative space | Small DP reference + richer production policy |
| Morph/crossfade/relay/dark travel/collapse/expand | 06, 07 | Boundary-aware transitions and feasible preparation | Specified; rest-to-rest solver implemented |
| Freeze/acceleration/layer removal/blackout reveal | 06, 07 | Trajectory derivative and layer-envelope policies | Specified |
| Genre does not override softer section character | 03, 06, 12 | Soft preference priors; local feature eligibility | Specified + score example |
| Staff direct effects and high-level profile controls | 15, 17 | Existing cue migration; leases and accepted future boundaries | Specified |
| Hold scene vs hold pose and AUTO restoration | 15 | Distinct semantics; expiry and current-state rejoin | Specified |
| Server validation, permissions and malicious plans | 13, 15 | Bounded schemas, generator whitelist, permissions, rate caps | Schema + security design; no live server implementation |
| One writer per channel and hard caps | 11 | replace/multiply/add/cap; leases cannot bypass caps | Scalar reference + ownership specification |
| Seek/pause/resume/loop/late join/restart/streaming | 04, 13 | Epoch/revision anchors; sample current pose; transient policy | Transport/event reference + protocol |
| Track transitions, B2B and crossfades | 24 | Separate clocks, energy blending, event authority handover | Explicit extension specification |
| Logical IDs independent of streamed render handles | 05, 13, 14 | Manifest is authority; stable phase and assignment | Specified; synthetic manifest tests |
| Authoritative show versus client-local LOD | 04, 14 | Semantic/pose/render determinism tiers; coherent bundles | Budget reference + runtime architecture |
| Multi-resource CPU/GPU/shadows/particles/bandwidth | 11, 14 | Bounded work, calibratable tier cost vectors | Heuristic reference; engine metrics required |
| Narrow render loop and preprocessing | 01, 14 | Precompute topology, assignments, curves and transitions | Specified |
| Separate flash cap from BPM and aggregate flashing | 04, 16 | Schedule guard + final-image thresholds and testing | Reference guard; no safety certification |
| Reduced flash/motion/haze, shake and peripheral comfort | 16 | Local non-bypassable overrides with stable scene semantics | Specified |
| Hash/version reproducibility and numerical tolerances | 02, 04, 20 | Golden vectors; content hashes; explicit tolerance tiers | Implemented reference + Luau port sketch |
| Debugging, authoring timeline and explainable selection | 15 | Reasons, target/actual pose, source confidence and budget traces | Specified |
| ECLIPSE ownership/Kit/palette preservation | 17 | Source-backed importer; no new competing instance writer | Migration proposal + exact source excerpts |
| Tests, benchmarks, release gates and rollback | 18, 19 | Unit/property tests; semantic checks; engine acceptance list | Executed reference checks; runtime gates remain open |
| No real-world hardware control | 00, 16 | Explicit scope; virtual effects only | Hard scope boundary |

## Remaining external decisions

Choose authorized audio sources and model licenses; set venue units and import transforms; define authoring ownership and user roles; select tested device classes and frame budgets; calibrate the renderer and final-image comfort limits; settle mixed-track transition rules; and approve any changes to ECLIPSE palette or frozen build properties. These decisions are explicit integration inputs, not assumptions hidden in the solver code.

## Avoiding false completeness

The archive covers every major capability mentioned in the discussion at architecture, contract, mathematical or implementation level. It does not assert that every renderer, classifier, optimizer and game-facing tool has been built. Tables of pattern formulas intentionally reuse shared primitives instead of presenting dozens of nearly duplicate scripts as a completed engine.
