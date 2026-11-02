# Portable Show Control: complete architectural proposal

Version 1.0 · 2 November 2026. See [delivery status](STATUS.md) and [package guide](README.md).

# Portable Show Control: architectural proposal

Status: version 0.1 planning baseline, 2026-11-02. This describes virtual effects in video games. It is not a real venue controller, laser scanner driver, pyrotechnic system, or physical safety system.

## Decision

Build a reusable **show compiler and evaluator**, not a larger copy of the ECLIPSE rig script. Music analysis produces an engine-neutral musical score. Artistic profiles produce a venue-neutral show score. A venue compiler resolves that score into stable fixture assignments and constrained trajectories. A small runtime evaluates the compiled result at an authoritative song timestamp. Engine adapters render the result and enforce local accessibility and performance policies.

A preset says “opposed groups answer on consecutive beats while a perimeter wave rotates over eight bars,” not “flash fixtures 1 and 5.” It can bind to 2, 7, 12, 128 or thousands of heterogeneous elements. A scene may degrade to one suitable element or to no output when capabilities are absent. There is no promise of unlimited hardware capacity: *logical cardinality* is independent of a client's *rendered cardinality*.

## Scope carried forward

Music: MP3/PCM ingestion, repeatable DSP, beats/downbeats/meters/phrases, sections, band energy, onsets, dynamics, source separation as an option, mood/valence/arousal/tension, confidence, source identity, playback alignment and manual corrections.

Choreography: moving-head groups, mirror pairing, alternating banks, chases, fans, orbit/ellipse/eight/wave/braids/polygons, spatial target assignment, speed/acceleration/jerk constraints, dark travel, transition lookahead, laser arrays and independent projectors, halo/architectural pixels, persistent haze, jets, confetti and virtual spark fountains.

Direction: all previously named scene presets and creative profiles, primary/support/ambient/impact roles, counterpoint, rarity, budgets, scene history, deterministic variation, palette identity and negative space. Event context is not a command to maximize every effect.

Operations: authoritative playback, multiple venues, synchronized clients, pauses/seeks/loops/restarts/late joins, streaming, staff leases, permissions, fallbacks, reduced flash/motion/shake, quality tiers, pooling, telemetry, authoring, testing, migration and rollback. NPCs, DJs, dances, glowsticks and camera effects are independent consumers of semantic events, not owners of lighting.

## Non-negotiable invariants

| ID | Invariant |
|---|---|
| I01 | No fixed fixture count, laser-projector count, ray count, ring count, or stage layout in core logic. |
| I02 | Logical fixture IDs, topology coordinates and assignments come from a versioned manifest, not currently loaded Instances. |
| I03 | Every output channel has one final writer; contributing layers never independently mutate the same engine property. |
| I04 | Musical beats remain musical beats. Flash-rate policy changes effect subdivision, never BPM or downbeat numbering. |
| I05 | Scene decisions are compiled or checkpointed; joining at minute three cannot create a different scene history. |
| I06 | A seek evaluates persistent state but does not blindly replay old one-shot events. |
| I07 | Hard geometric limits, local accessibility and rendering constraints cannot be overridden by staff spectacle commands. |
| I08 | Unknown mood remains unknown. Missing confidence is not manufactured certainty. Silence stays dark/calm, not percentile-normalized into a climax. |
| I09 | A plan is identified by analysis, venue, preset-library and compiler versions plus a seed. |
| I10 | Rendering degradation changes representation, not logical fixture identity or group phase. |
| I11 | Runtime work is bounded by visible/active output and configured budgets; no all-pairs matching or ML inference in a render callback. |
| I12 | Unsupported or infeasible actions have explicit downgrade or rejection outcomes, never silent target clamping. |

## Architecture boundaries

The portable specification has no dependency on Roblox Instances, ECLIPSE names, Kit, global Lighting or a particular music provider. A Roblox Luau implementation is the first intended runtime. Python in this archive is an executable mathematical reference and testing oracle, not a requirement to run Python inside the game. Other engines implement the same manifest, transport and output contracts.

Keep the first release modest: known static rigs, published audio analyses, offline plan compilation, local rendering and a few complete scenes. Dynamic rigs, live-audio interpretation, constrained optimization for continuously moving boundaries and cross-server live events are explicitly staged extensions. Their contracts are specified so the first release does not preclude them.

## What is delivered versus proposed

Delivered: architectural documents, editable/rendered diagrams, JSON Schemas and synthetic configurations, tested Python reference algorithms, a local illustrative preview, source-evidence notes and implementation/acceptance plans.

Not delivered: a deployed Roblox package, a trained/validated mood model, a production MP3 decoding pipeline, measured stadium GPU capacity, a complete frame-by-frame photometric accessibility validator, or a certified optimal trajectory optimizer. See `../STATUS.md` and `20-reference-solvers.md` for exact boundaries. This distinction prevents the planning artifact from being mistaken for a completed engine.


---

# System and component architecture

![System](diagrams/01-system.svg)

## Compilation planes

**Audio asset pipeline.** Decode an authorized source, fingerprint the exact edit, extract descriptors, build beat/structure annotations, calibrate timestamps against the game asset, apply non-destructive human corrections, validate and publish `TrackAnalysis`. Audio files and model weights do not need to ship to clients merely because their analysis does.

**Venue pipeline.** Import stable IDs, capabilities, mount transforms, logical topology, zones, focus surfaces, palette policy and performance metadata. Validate geometry and mechanical envelopes. Compile group tables, phase coordinates, neighboring relationships and reachability candidates into `VenueIndex`. The import step knows the game; the compiled index does not.

**Artistic pipeline.** Resolve a creative profile and operating context; turn musical sections into scene choices, variation keys, family roles and special-effect reservations. This produces `ShowScore`: a portable description of intended experience without actual fixture IDs.

**Binding pipeline.** Combine `ShowScore` with `VenueIndex`. Negotiate capabilities, allocate fixture groups, assign formation slots, solve aim branches, schedule feasible transition lead-ins, create persistent curves and discrete events, and produce a versioned `BoundShowPlan`. Missing capabilities generate a report and selected fallback, not a partially valid plan.

**Runtime plane.** Resolve transport, find active cues, evaluate continuous targets, process event cursors, combine staff layers, enforce constraints, apply client accessibility, allocate rendering quality and call the adapter's single output writer. Ordinary frame evaluation does not choose a new scene.

## Core components and ownership

| Component | Owns | Input → output | When it executes |
|---|---|---|---|
| AnalysisImporter | Music identity and correction provenance | audio/features → analysis | Offline |
| VenueRegistry | Logical device definitions and revisions | manifest → immutable index | Load/change |
| TopologyCompiler | Spatial ordering, paths, zones, grouping hints | index → topology maps | Offline/load |
| ScenePlanner | Musical narrative, scarcity and compatible sequence | analysis+profile → ShowScore | Offline or bounded lookahead |
| CapabilityResolver | Required/optional effects and substitutions | score+capabilities → eligible roles | Bind |
| AssignmentSolver | Fixture-to-slot mapping | costs+constraints → stable assignments | Bind/phrase rebind |
| MotionCompiler | Reachability, axis branches, transitions | target paths+limits → validated motion | Bind |
| EffectCompiler | Laser fields, pixel fields, density envelopes, events | score+venue → compact generators | Bind |
| PlanStore | Immutable plan bytes, versions and hashes | bundle → cached plan | Publish/load |
| TransportService | Song session, epoch, authority and rate | accepted commands → snapshots | Server/control |
| CueEvaluator | Seekable logical fixture state | plan+song time → FixtureIntent | Client evaluation |
| EventScheduler | Crossing, late-event and replay policy | epoch+position → allowed transient IDs | Client/control |
| ChannelCompositor | One owner per property/channel | intents+leases → resolved state | Evaluation |
| ConstraintGuard | Reachability/ranges/restricted virtual volumes | state → bounded state/fallback | Compile and runtime |
| AccessibilityFilter | Local reduced-flash/motion/shake limits | state → player-safe-mode state | Every visible update |
| QualityAllocator | Bundle-preserving local representation | state+view+budgets → RenderPlan | Lower-rate allocation |
| EngineAdapter | Actual engine object writes and resource lifetime | RenderPlan → visuals/audio binding | Per render update |
| SemanticBus | Stable musical/show events for independent systems | analysis/plan → NPC/DJ/UI consumers | Event/low rate |

![Components](diagrams/02-components.svg)

## Runtime dependency direction

`CoreMath → Contracts → Analysis/Venue → Planning → Evaluation → EngineAdapter` is the allowed dependency direction. Pure math and planning never import game services. An engine adapter can call the core, but the core cannot look up objects in Workspace. Optional Roblox-specific registration is outside the core.

NPC logic may subscribe to `PeakStarted`, `PhraseChanged`, `EnergyChanged` and `SceneChanged`; it must not need laser models to exist. A DJ handover or dance tempo must not be calculated from a half-time strobe grid. Local camera shake is a separately consented consumer with its own bounded envelope.

## Multiple venues and multiple audio sources

A `VenueSession` binds one venue ID to a transport ID, plan revision and policy. Two venues may share a track and analysis but use different plans and palettes. A stadium can be one venue with many zones, or several independent venues with one higher-level coordinator. Do not accidentally treat every streamed stadium sector as an independent scene planner.

For DJ overlap, represent A/B transports and crossfade `w(t)`, then use one explicit choreography authority: A until a declared handover boundary, B afterward. Energy may blend as `(1-w)E_A+wE_B`, but beats from different tempi are not averaged into fictitious beats. If tracks are intentionally beatmatched, publish the playback-rate/time-warp mapping. A temporary free-time transition is preferable to conflicting beat pulses.

## Packaging and extension surface

Proposed packages: `psc-contracts`, `psc-core`, `psc-presets`, `psc-compiler`, `psc-roblox`, `psc-tools`. These are repository boundaries, not six independently deployed network services. Start as a monorepo with shared versioning. Plugins register typed generators and capability adapters through a vetted registry; plans are data, never arbitrary executable expressions. Presets declare required schema and generator versions.

A generator contract exposes `validate(parameters)`, `requirements()`, `evaluate(time, coordinate, features)`, `derivativeBounds()` where available, and `fallbacks()`. Deterministic generators cannot access a clock, mutable RNG, external network, renderer state or iteration order. Register different evaluator variants only under explicit versioned IDs.

## Failure isolation

A missing laser renderer disables that family, not the audio transport. An invalid scene falls back to an approved low-complexity scene. A stale plan hash never mixes silently with new IDs. A compiler failure keeps the last known-good bundle. An adapter error on one fixture quarantines its handle and emits diagnostics without throwing the entire frame. Error reports contain IDs/version/reason, not repeated unbounded logs.


---

# Contracts, units and data lifecycle

## Canonical units and coordinates

The portable frame is right-handed: +X, +Y up, +Z; a neutral optical beam points along **−Z**. Angles are radians, rates rad/s, acceleration rad/s² and jerk rad/s³. Canonical lengths are meters; an adapter specifies the conversion to engine units. Do not silently assume a Roblox stud equals one meter. A rigid mount maps local vectors by `v_world=R_mount v_local`; points additionally receive translation. Validate `RᵀR=I` and `det(R)=+1` within tolerance. Scaling belongs in import, not inside a direction vector.

Song time is seconds in the analyzed edit's playback coordinate. Beat indices are independent dimensionless musical coordinates. Every interval is `[start,end)` except explicitly documented event crossing `(previous,current]`. Configuration numbers must be finite; reject JSON NaN/Infinity and unsorted knots. Optional predictions use null plus a validity/confidence reason, not zero.

## VenueManifest

Required identity: `schema_version`, `venue_id`, `revision`, `units`, `fixtures`, `zones`, `policy`. Each fixture has an immutable stable ID, family, mount position/orientation, zone, capabilities, tags, logical topology coordinates and a render binding key. A compound element can have subchannels, for example `projector-id/ray-17` or `panel-id/cell-220`; both counts are configuration data.

Capabilities are explicit: intensity, color, pan, tilt, beam width, ray-array output, pixel field, persistent emission, burst emission, texture or aim target. Fixed lights do not gain pan/tilt merely by being grouped with moving heads. An RGB-only element approximates the authorized palette through its adapter; a fixed-color element participates only in compatible roles.

`motion` contains actual axis ranges, velocity/acceleration/optional jerk limits, pan wrap behavior and neutral/rest poses. `optics` contains maximum visual length, beam-angle range and ray count where appropriate. Costs distinguish beam segments, true lights, shadowed lights, pixel cells, particle emission and screen-overdraw estimates. These cost estimates are imported metadata, then calibrated by profiling.

Zone geometry includes named focus surfaces and volumes, parent zone, bounding box, topology path, audience exclusion volumes for virtual composition, and atmosphere connectivity. The conceptual venue schema is broader than the minimal example JSON Schema: optional moving mounts, arbitrary mesh focus surfaces and custom renderer data require a future compatible extension with its own schema, not ad hoc fields.

## TrackAnalysis

Identity includes source digest, game asset/edit ID, duration, analysis tool/model/config hashes, correction revision and timing calibration. Keep source and runtime asset identities distinct. Analysis channels include beat timestamps, meter/downbeat labels, phrase boundaries, sections with confidence, named curves and onset/event lists. Each curve has units, interpolation, native window/hop, smoothing and validity intervals.

Suggested ranges: energy/arousal/percussiveness/aggression/tension/atmosphericity `[0,1]`; valence `[-1,1]`; brightness as both spectral centroid Hz and a separately normalized descriptor. **Valence is not timbral brightness or “dark color.”** Acoustic spatiality and emotional calm are different features. Model confidence is calibrated quality, not automatically its highest softmax probability.

A curve can be sampled at 10–25 Hz while mood uses 1–2 Hz knots or section values. Onsets retain original timestamp resolution. These are storage starting points, not universal analysis limits. Twelve float32 channels at 20 Hz for 300 seconds use `12×20×300×4=288,000` payload bytes before metadata. Reduce slowly varying curves with error-bounded simplification; do not quantize event time to a low-rate curve grid.

## ShowScore and BoundShowPlan

`ShowScore` is musical intent: scene ID, span, profile, family roles, normalized spatial spread, motion/intensity parameters, target topology, semantic motifs, transitions, permitted special events and deterministic variation keys. It contains no concrete engine objects.

`BoundShowPlan` adds manifest hash, eligible groups, stable fixture-to-slot tables, focus transforms, realized motion paths or evaluator parameters, event IDs, atmosphere checkpoints, downgrade notes and validation results. Avoid giant per-frame arrays by storing analytic paths or spline coefficients; selectively bake difficult transitions. A 4,096-element rig at 60 Hz for 300 seconds with only 24 bytes per element-frame already needs about 1.77 GB uncompressed. A compact evaluator representation is the default.

## TransportSnapshot and ControlCommand

A snapshot carries session ID, epoch, revision, server anchor time, song anchor time, playback rate, paused flag, track/plan/manifest hashes, active leases and future effective transitions. Epoch changes mean discontinuity: seek, restart, track switch or loop iteration. Revision changes may be continuous: pause/rate update, staff scene change or scheduled rebind. Revisions are monotonically increasing within the authoritative session.

Commands have command ID, expected revision, requested effective boundary, operation, validated payload and optional lease duration. The server derives identity/permissions from the connection, not a client-supplied role. Idempotence uses command ID; stale revisions are rejected or explicitly rebased.

## Configuration precedence

Resolve values by a documented pipeline: factory defaults → venue style → context → profile → track corrections → selected scene → phrase variation → valid staff leases. Then apply **intersections of hard constraints**, accessibility and rendering budgets. A higher artistic priority cannot replace a hard cap. Never make “last table merged wins” the safety policy.

A proposed numeric value retains provenance: e.g. intensity 0.7 came from scene X, reduced to 0.4 by local setting Y. This is indispensable in a complex stadium where “why is this group dark?” otherwise becomes guesswork.

## Versioning, hashes and migration

Publish immutable bundle bytes and hash those bytes once. Clients compare the distributed digest; they do not independently serialize floats and expect matching hashes. Stable algorithm keys use UTF-8 length-prefixed fields and a specified 32-bit variation hash. This is not a security hash. Artifact integrity uses SHA-256; authenticity additionally requires a trusted delivery channel or signatures.

Breaking contract changes increment the major schema version. Migrations are offline and retain the original bundle. Plans pin generator-library versions and capability adapter revision. Never silently reinterpret an old `tilt` field after changing axis signs. Missing mandatory fields fail validation; absent optional capabilities trigger explicit fallback.

The `schemas/` directory provides a practical v0.1 interchange subset, with synthetic instances in `examples/`. Cross-reference uniqueness, curve ordering, capability compatibility and geometry require semantic validation beyond JSON Schema.


---

# Offline musical analysis and uncertainty

![Audio pipeline](diagrams/03-audio-analysis.svg)

## Source and reproducibility

Use an authorized source file matching the exact game asset edit. Decode once to PCM; pin decoder version, sample rate, channel policy, encoder-delay handling, model weights and preprocessing. Hash source bytes and normalized PCM separately. Raw MP3 encoding delay, leading silence and different edits are reasons to verify alignment, not a universal fixed offset. Do not assume platform playback gives unrestricted access to original PCM.

Roblox's AudioAnalyzer exposes live RMS/peak/spectrum measurements [S01](docs/22-sources-and-evidence.md#s01). AudioPlayer also documents waveform analysis and mixer-time scheduled actions [S02](docs/22-sources-and-evidence.md#s02). A waveform summary is not a full spectral or harmonic signal and does not replace an authorized full-audio analysis input. Use the existing in-game feature logger as a limited fallback when only runtime audio is available.

## Low-level descriptors

For PCM `x[n]`, window `w[n]`, FFT size `N`, hop `H`:

\[
X[m,k]=\sum_{n=0}^{N-1} x[n+mH]w[n]e^{-j2\pi kn/N}.
\]

A Hann window reduces boundary discontinuity. Candidate starting values are a 2,048-sample FFT and 256/512 hop at 44.1 kHz; lower frequencies may need longer windows. Store timestamp convention explicitly: start or center. A centered 2,048-sample frame spans about 46.4 ms at 44.1 kHz; treating its center as its start introduces about 23.2 ms of bias.

\[
R_m=\sqrt{N^{-1}\sum_n x[n+mH]^2},\quad
P_{m,b}=\sum_{k:f_k\in b}|X[m,k]|^2,
\]
\[
C_m=\frac{\sum_k f_k|X[m,k]|}{\epsilon+\sum_k|X[m,k]|},\quad
F_m=\sum_k\max(0,\log(1+|X[m,k]|)-\log(1+|X[m-1,k]|))^2.
\]

`R` is RMS, `P` is band power, `C` is spectral centroid, `F` is one positive log-spectral-flux definition. Scale and window normalization must be consistent across a corpus. A band example is 20–150 Hz, 150–2,000 Hz, 2,000 Hz–Nyquist, but bass cutoff is a configuration, not a kick classifier. Sustained sub-bass can have high power without drum onsets.

Compute short/medium/long envelopes, crest factor, spectral rolloff/flatness, onset activity, tonal/chroma features and harmonic/percussive estimates. Preserve stereo features when useful while maintaining a deliberate mono analysis channel; naïve averaging can cancel anti-phase content. LUFS is not interchangeable with RMS; use a standards-compliant loudness implementation if claiming LUFS. The bundled RMS reference does not implement LUFS.

## Energy

Retain absolute calibrated loudness and within-track relative energy. Robust relative normalization is

\[
\hat f(t)=\operatorname{clip}\left(\frac{f(t)-Q_{0.1}}{Q_{0.9}-Q_{0.1}+\epsilon},0,1\right).
\]

Only estimate percentiles over valid nonsilent material. A constant or nearly silent input must not become “full energy.” A proposed composite is `E=gate(L_abs)×sigmoid(wᵀf+b)` or a bounded weighted sum of loudness, bass activity, onset density and spectral occupation. Weights are artistic/calibration choices, not objective truth. Preserve `energy_absolute`, `energy_relative` and confidence separately so a quiet ambient track is not forced into a stadium finale merely because it reaches its own maximum.

Use asymmetric attack/release smoothing `y←x+(y−x)e^(−Δt/τ)` with shorter attack than release for intensity. Offline smoothing can be zero phase, but avoid smearing a drop backward into an accidental early reveal. Mood smoothing should stop or weaken at genuine section boundaries. Transients remain separate event data.

## Beat, meter and phrase

Beat estimation can combine onset autocorrelation/tempogram candidates with dynamic programming [S03](docs/22-sources-and-evidence.md#s03). A simplified score over beat sequence `t_i` is `Σ O(t_i)−λΣ(log((t_i−t_{i−1})/T))²`. This is a conceptual model, not a substitute for validating tempo changes. Learn or annotate downbeats separately; grouping every four detected beats does not prove a 4/4 bar. Store meter segments, pickup beats, variable tempo, confidence and hand corrections.

Find phrases using structural boundaries and repetition, not a universal “16 beats.” For uncertain rubato music, use free-time envelopes and slow trajectories rather than precise flashes on guessed beats. Genre may guide priors, not overrule evidence.

## Structure and event interpretation

Beat-synchronous vectors `z_i` can combine chroma, timbre and activity. A self-similarity kernel `S_ij=exp(−||z_i−z_j||²/σ²)` reveals repetitions. Novelty can convolve a checkerboard kernel near the diagonal; changes in instrumentation, harmony and activity reinforce boundaries. Recurrence matrices are available in librosa [S04](docs/22-sources-and-evidence.md#s04). For long tracks avoid a huge frame-level dense `T²` matrix: aggregate per beat and use sparse nearest-neighbor recurrence or bounded windows.

A structural boundary is not automatically a drop. A drop candidate may combine preceding low-frequency withdrawal, rising onset density/brightness, short silence, new bass onset and section novelty. Distinguish `build`, `breakdown`, `drop`, `impact`, `fill`, `outro` and `unknown`; a learned model or hand annotation may assign semantics. Tension can remain high in a quiet passage and release when energy rises. Do not equate tension with volume or define it as `1−energy`.

## Mood and musical character

Use a fixed pretrained music model for valence/arousal and optional mood labels; Essentia provides relevant model families [S05](docs/22-sources-and-evidence.md#s05). Treat aggression, atmosphericity and softness as separate derived or learned channels. Model-specific output ranges need explicit conversion, e.g. `(v−5)/4` for a documented 1–9 valence scale, not an assumed sigmoid.

Evaluate 3–10 second overlapping windows as a starting point, then pool/smooth within sections. Shorter windows gain localization at the cost of context; longer windows can blur transitions. Confidence should reflect calibration, disagreement, out-of-domain behavior, feature validity and annotation quality. High classifier probability is not proof that people will experience a passage similarly. Lyrics, irony and cultural context may defeat audio-only interpretation.

Use `f_used=c×f_predicted+(1−c)×f_neutral` for optional creative controls, with thresholding for strong scene changes. Neutral fallback must not imply a false emotional label. Confidence and correction provenance travel with the data. Model licenses and training/data limitations need review before distribution; no weights are bundled here.

Source separation is optional: drum/bass/vocal/other stems can improve role assignment, but artifacts and model cost must be measured. A stem transient is not guaranteed a correctly identified kick. Full-band onsets are a valid first release.

## Playback calibration

Find offset by normalized cross-correlation of comparable onset/energy envelopes. If `observed[i+lag]≈reference[i]`, positive `lag` means the playback timeline's feature occurs later. Record the convention. With several landmarks fit `t_game=a×t_analysis+b`; residuals expose edit mismatch or clock drift. A bounded piecewise monotone warp can represent known edits; never use a loose warp to conceal the wrong song.

The reference `correlation_offset` returns sample lag and correlation, not an automatic acceptance decision. Validate several landmarks across the track. Proposed initial timing target: median cue residual ≤20 ms and 95th percentile ≤40 ms for curated percussive tracks, subject to actual engine measurements. These are project acceptance targets, not achieved results or universal perceptual limits.

## Publishing and manual corrections

Store corrections as overlays: beat inserted/deleted, section relabeled, event retimed, mood confidence reduced. Never mutate generated files manually without provenance. Validation rejects non-monotone beat times, overlapping incompatible section spans, out-of-duration events, mismatched source hashes and invalid numeric ranges. Publish an analysis quality report. A live/no-lookahead mode uses fewer effect classes and cannot promise anticipation or reliable rare climaxes.


---

# Musical time, determinism and recovery

## Clock hierarchy

Use separate clocks for server authority, local audio mixer, audible playback position, canonical song position, beat coordinate and visual evaluation. They are related, not interchangeable. Roblox GetServerTimeNow provides an approximate shared server clock [S06](docs/22-sources-and-evidence.md#s06); mixer-time scheduling is an audio scheduling coordinate, not automatically that same clock [S02](docs/22-sources-and-evidence.md#s02). An adapter estimates their relationship and measures residual drift.

For an authoritative transport segment:

\[
t_{song}(s)=t_0+r(s-s_0),
\]

or `t_song=t0` while paused. On a rate change publish a new anchor at the change instant so position is continuous. A discontinuous seek increments epoch. Fractional playback rates alter both timestamp progression and instantaneous musical tempo; do not merely multiply motion speed.

Let beat knots be `(τ_k,b_k)` with usually `b_{k+1}=b_k+1`:

\[
b(t)=b_k+(b_{k+1}-b_k)\frac{t-\tau_k}{\tau_{k+1}-\tau_k}.
\]

Binary search provides `O(log B)` arbitrary seeks; a cursor gives amortized `O(1)` forward traversal. The reference interpolates consecutive beats. Meter/downbeats are explicit annotations; beat zero need not be the start of a complete bar. A period `P` in beats has phase `φ=(b(t)−b0)/P+φ_fixture`.

**Important derivative caveat:** piecewise-linear beat interpolation is continuous but its speed can jump at beat knots. For motor limits, evaluate `q̇=q_b ḃ`, `q̈=q_bb ḃ²+q_b b̈` in actual seconds. Smooth or bake phase transitions when musical tempo changes sharply; blindly checking a nominal BPM is insufficient.

## Three levels of repeatability

1. Semantic determinism: same bundle and control log give the same scenes, groups, variations and event IDs. This is mandatory and can be exact.
2. Geometric determinism: same timestamp gives the same target/pose within a stated float tolerance. This is mandatory for pure evaluators. Compile axis branch choices and use fixed operation order.
3. Raster/particle identity: engine shaders, device quality, particles and framerate need not match pixel-for-pixel. This is explicitly not promised.

Store authoritative decision values instead of recomputing threshold-sensitive floating-point optimizations differently on every device. Tie-break stable IDs, round costs to specified integer units when assignments are compiled in multiple implementations, and version any algorithm change.

## Stateless variation

A key consists of `(showSeed, trackDigest, sceneIndex, groupID, parameterID, variationIndex)`; it does not include render-frame number, wall-clock join time or order of scene loading. Use the documented `keyed_u32` function for small decorative variation. Its UTF-8 fields are length-prefixed to avoid ambiguous concatenation. For production integrity use SHA-256 or a trusted content hash, not FNV.

A `hash×sin` pseudo-random function is not a cross-platform determinism contract. Nor is a global PRNG advanced once per frame. A planner may use a seeded generator offline provided the resulting decisions are saved in the plan.

## Continuous versus event semantics

![Recovery](diagrams/06-time-and-recovery.svg)

Continuous output includes head pose, intensity, color, halo fields and current density. It is evaluated at the current time regardless of whether the entry cue was observed. A transient event uses a stable ID and fires only on a permitted crossing `(previous,current]` during ordinary forward playback.

Policies: `skip_on_join`, `skip_on_seek`, `late_within(seconds)`, `reconstruct_if_alive`, or `persistent_state`. Confetti can be skipped on join or reconstructed analytically only while alive; a long laser formation is persistent. A pause freezes song-locked events and poses; atmosphere may either freeze with show time or continue with physical visual time, but that choice is per preset and must be recorded. Default is song-time-consistent analytical density for replayability.

Do not infer seek solely from a large frame delta: a stalled client is different from an intentional jump. Transport explicitly marks discontinuity; late-window policy handles stalls. Deduplication is keyed by `(session,epoch,eventID)`. Discard old epoch event state rather than keeping an unbounded lifetime ledger. Loop iterations create new epochs and may intentionally repeat the same event IDs.

## Late joining and streamed fixtures

Subscribe to control updates before requesting a snapshot, then reconcile buffered revisions newer than that snapshot. Load/verify bundle hashes. Evaluate target state at current song position. Bind only available renderer handles. A newly streamed head either initializes directly to the analytic pose while invisible, or performs a bounded dark catch-up if a visible mechanical pose must be retained. Do not replay every missed pan step.

A logical fixture never disappears from the manifest just because its model streams out. Its group and phase remain unchanged. On return, sample the same plan. Actual venue edits create a new manifest revision and rebind at a declared boundary; they are not equivalent to streaming.

## Drift correction

Use a measured audio/transport residual `e=t_audio−t_authoritative`. Small residuals can be corrected through bounded clock slew, with derivative limits and logging. Large residuals use an explicit resync, preferably during a low-impact boundary; do not render a long chain of overdue flashes. The show is aligned to the audible asset coordinate, not merely an optimistic network start timestamp.

A proposed visual correction cap might be 5–20 ms/s for small drift, but must be tuned by listening and profiling; it is not a platform guarantee. Record raw timing error, applied correction and remaining residual. If the device is persistently late, prefer simpler effects over oscillating synchronization.

## Stateful models

The preferred head solution is an analytic/baked trajectory, not per-frame acceleration integration. A stateful emergency limiter can protect a live-edited fixture, but its actual pose becomes a local recovery state and cannot be advertised as bit-identical playback. For density graph simulations use deterministic fixed steps plus checkpoints and a bounded final substep, or analytic segment solutions. Never replay an entire ten-minute song on each join.


---

# Variable rigs, topology and capability binding

![Hierarchy](diagrams/04-venue-topology.svg)

## Logical hierarchy

`Venue → region → zone → cluster → fixture → subchannel` permits a stadium, concentric trusses, floor towers, roof rings, moving platforms, LED fascia and remote balconies. Parentage organizes budgets and transforms; it is not required to be the engine Instance hierarchy. A projector is one fixture with a variable ray array. A pixel panel is one fixture with a 1D/2D field, not tens of thousands of independently networked lights.

Each fixture has a stable semantic ID and logical coordinates. Each topology supplies one or more domains: path arclength `u∈[0,1]`, ring phase `θ∈[0,2π)`, surface UV, normalized 3D coordinates, or graph distance. Family policies may use different coordinates for the same object. Author-specified ordering wins when a deliberate stage asymmetry would confuse geometry inference.

## Spatial normalization

For a zone center `c`, orthonormal basis `R` and scale vector `s`, normalized position is `ξ=diag(s)⁻¹Rᵀ(p−c)`. A preset generates targets in this frame, then maps back with `p=c+R diag(s) ξ`. A single global stadium scale is insufficient for balcony heads; use zone focus surfaces and local extents.

Ring phase is `atan2(z−c_z,x−c_x)/(2π) mod 1`. A chase uses *spatial* phase when physically continuous motion is desired, or ordinal rank when equal-duration individual hits are desired. These are distinct settings. Uneven fixture spacing should not accidentally distort a traveling spatial wave. An elliptical formation needs arclength sampling if equal target spacing matters; equal angles cluster targets at high-curvature portions. The reference includes numerical arclength sampling.

For a path, `u_i=(Σ preceding segment lengths+local segment distance)/total_length`. A graph-wave delay can be `δ_i=d_graph(source,i)/v_wave`, with Dijkstra for nonnegative edge lengths. Ring counter-rotation uses opposite temporal signs, not reversed fixture discovery order.

## Stable grouping

Explicit authored groups are strongest. Otherwise deterministic geometry can form banks, mirrored pairs, radial sectors and neighboring clusters. Stable tie-breaking uses ID. Mirror a point about plane `(o,n)` with unit normal:

\[
p'=p-2n[n\cdot(p-o)].
\]

Partition fixtures into positive side, negative side and near-plane center group. Build a bipartite cost matrix only between compatible opposite-side elements. A cost combines reflected spatial distance, mount height/type mismatch and estimated movement cost. Match with dummy unmatched slots. An odd center fixture can be an accent, ambient singleton, or intentionally dark. It must not be assigned to itself as two independent lamps.

Mirror pairing is not appropriate for every rig. Fall back to spatial neighbors, sectors, complementary banks or a single synchronized group. Capability mismatch, missing partners and unreachable targets are reported in the bind report. More fixtures do not force every scene to activate more light.

## Formation slots and allocation

A formation declares a domain, required capability set, target trajectory and slot count policy. Select `K=min(eligible, cap)` with a density policy; `K` may be derived from area, scene budget or authored count, not only fixture percentage. For an enormous stadium, a 50% activation rule may still produce excessive density.

Match fixture `i` to slot `j` using

\[
c_{ij}=w_a\Delta q_{ij}^2+w_t T_{ij}+w_z Z_{ij}+w_o O_{ij}+w_h H_{ij}.
\]

Here angle cost is normalized by axis range, `T` is feasible transition time, `Z` is zone-role mismatch, `O` is approximate visual obstruction, and `H` penalizes changing a prior assignment. Hard incompatible edges are forbidden, not given an ordinary large but accidentally selectable score. The reference adds dummy columns with an explicit unassigned cost.

A rectangular minimum-cost assignment algorithm is appropriate for bounded clusters [S07](docs/22-sources-and-evidence.md#s07). Pairwise beam-crossing penalties are **not** a linear assignment objective: crossing between two chosen edges introduces quadratic coupling. Either allow aesthetically acceptable crossings, use a layered/local heuristic, or solve a small mixed-integer/quadratic problem offline. Do not claim that ordinary Hungarian matching globally avoids crossing beams.

## Stadium complexity

Global dense matching for thousands of fixtures is unnecessary and expensive. Partition by compatible family and spatial zone; prefilter candidate slots using reachability and nearest-neighbor queries. Match bounded groups, reuse assignment templates and cache results by manifest+scene+formation version. A dense `n×m` reference is `O(n²m)` for `n≤m`; the square case is cubic. Memory is `O(nm)`. A full matrix of 4,096 squared float64 entries alone is 128 MiB, before solver overhead.

A proposed cluster size of 16–64 is an initial engineering limit, not a proven optimum. Some formations can use direct order-preserving ring mappings in `O(N)` and need no optimizer. Compile movement-related matching on scene entry, never each render frame.

## Missing/extra equipment

| Available rig | Binding response |
|---|---|
| No fixtures | Valid empty show; audio and semantic consumers continue. |
| One movable light | Solo orbit/pendulum, no fabricated pair. |
| Odd moving-head count | Pair compatible heads, use center/leftover as ambient or accent. |
| No movable lights | Use fixed banks/pixels for rhythmic/ambient roles; omit motion. |
| One projector | Intra-array fan/chase; call-response uses subgroups or other families. |
| Many unequal projectors | Independent normalized ray coordinates, aggregate beam budget. |
| No haze | Preserve shaft renderer if available; no fake density state dependency. |
| No architectural pixels | Substitute fixed washes or leave the ambient role sparse. |
| Mobile mount | Use mount transform at evaluation; constrain derived motion or restrict compatible scenes. |
| Unreachable slot | Reassign, lower formation spread, substitute or omit; report chosen downgrade. |

A topology revision is transactional. Compile and validate the new binding before the switch, retain the old plan until an effective musical boundary, and use a transition that is feasible for surviving fixtures. The compiler must not wait indefinitely for unloaded renderer Instances.


---

# Show direction, scene selection and transition planning

## Separate operating state from artistic context

Operating state is `auto`, `baseline`, `manual_lease`, `hold`, `blackout`, `calibration` or `fault`. Artistic context is `normal`, `club`, `rave` or `event`; creative profile is `ambient`, `melodic`, `progressive`, `hypnotic`, `industrial`, `hardstyle`, `breakbeat` or `cinematic`. Reduced motion and reduced flash are **orthogonal local constraints**, not a global genre or operating state. Event expands eligible effect budgets; it does not bypass constraints.

A cue has four independent layers: formation/aim, intensity envelope, color role and atmosphere/impact scheduling. This composition avoids a new hardcoded animation for every combination. Holding a fan while pulsing is different from scanning while steadily lit; either can use the same target geometry.

## Musical feature-to-control mapping

Use normalized feature vector `f=(E, arousal, valence, tension, percussiveness, aggression, atmosphericity, timbralBrightness)` plus valid/confidence masks. The director derives controls `c=(fluidity,symmetry,spread,contrast,rhythmicEmphasis,complexity,density,anticipation,reserve)`. A linear or monotone piecewise mapping is initially easier to audit than a learned director. Example proposals:

`rhythmicEmphasis=clip(.6*percussiveness+.3*aggression+.1*E)`;
`fluidity=clip(.6*atmosphericity+.3*(1-aggression)+.1*(1-percussiveness))`;
`spread=baseSpread + releaseGain*(recentTension−currentTension)_+`.

These are tunable artistic rules, not scientific laws. Mood does not directly select an RGB value; venue palette constraints mediate color. Energy budgets and spectacle reserves are separate: an intense passage can remain visually restrained to preserve contrast.

## Scene utility and sequence objective

For phrase `k`, score scene `p` by feature fit, profile preference, motif continuity and uncertainty:

\[
U(p,k)= -\sum_d w_d c_d(f_{k,d}-\mu_{p,d})^2 + P(p,profile)+M(p,history)-R(p,history).
\]

Unavailable capabilities and infeasible transitions are hard exclusions. Optimize a phrase sequence:

\[
\max_{p_1\ldots p_K}\sum_k U(p_k,k)-\sum_{k>1}C(p_{k-1},p_k,k)
\]

subject to minimum dwell, repeat limits, rare-effect budgets, cooldowns and reserved peaks. A small dynamic program can include previous scene, consecutive repeat count and rare count; the reference implements exactly that subset. Longer cooldowns, multiple resource reserves and motifs expand the state; bound the horizon or use beam search, documenting approximation. Do not advertise a greedy per-phrase pick as globally optimal.

Use a deterministic tie-break or stored seeded variation. Do not let tiny noisy energy fluctuations switch the scene every frame. Choose at section/phrase boundaries, ordinarily dwelling 4–16 bars where musically appropriate, with shorter transitions for fills or sudden breaks. Meter-aware phrases override guessed bar counts.

## Composition roles

Each zone or super-zone designates primary performance, secondary accompaniment, ambient foundation and impact accents. Usually one primary family, optionally two when their geometry intentionally complements. The same family can play different roles in different zones. A stadium-wide impact may temporarily unify zones, followed by a return to independent accompaniment.

Follow shares phase/expansion. Counterpoint uses distinct periods or direction while retaining one musical anchor. Call-response alternates bounded spans. Reveal prepares one family while another dims. Isolation suppresses competitors. Escalation adds coherent zones/groups, not random individual fixtures. All relationships are declared, so local render degradation can preserve the dominant structure.

## Planning lookahead

Reserve a known peak before choosing preceding scenes. For each candidate transition, compute required time from current/boundary pose and fixture limits. The lookahead must cover the largest feasible transition plus fade/preparation margins, not a fixed one-beat gap. Haze preparation can start many seconds before mechanical dark travel. A single “lead” value cannot represent both.

If a peak is in `Δ` seconds and the required head move is longer, options are: choose a closer formation, begin the transition earlier, reduce participating heads, or reveal after the beat with an explicitly designed follow-on accent. Never teleport a visible head because the drop arrived.

## Transition catalogue

| Transition | Mathematical/control definition | Preconditions and fallback |
|---|---|---|
| Morph | `q(t)=blend(q_A,q_B,w(t))` in selected continuous joint branches; or a compiled target-space morph followed by IK. | Validate the whole path; incompatible topology uses crossfade. |
| Crossfade | Family envelopes `g_A=1−w`, `g_B=w`; linear light or perceptual exposure policy is explicit. | A final aggregate brightness/flash guard remains active. |
| Relay | Group `i` starts at `t0+iδ`, with `δ` in beats or seconds. | Total relay must fit cue span. |
| Dark travel | Fade out, run feasible trajectory, hold/reveal when aligned. | If dark gap insufficient, extend or reduce travel. |
| Collapse | Target radius/spread `r=r0(1−w)+r1w`, `r1<r0`. | Avoid near-fixture singularities and crowded focus points. |
| Expansion | Same as collapse with `r1>r0`. | Check range and visual-density budget. |
| Freeze | Decelerate into a pose with zero velocity; do not abruptly stop a moving evaluator. | General boundary-value trajectory required. |
| Acceleration | Change period through a smooth phase integral, `φ(t)=φ0+∫ω(s)ds`. | Never reset phase when the period changes. |
| Layer removal | Schedule masks by family/zone on explicit boundaries. | Ambient/egress gameplay requirements stay outside show blackout. |
| Blackout reveal | Cap selected show intensity at zero, preposition, release on exact event. | Does not alter unrelated game UI or required visibility. |

A transition is a first-class object with start/end, affected channels, boundary state, solver version, validated limits and interruption policy. Named presets can declare preferred entry/exit transitions without hardcoding where they occur in every song.

## Hold, override and release

`hold` has two variants: hold the resolved pose/intensity, or hold scene selection while time continues. They must be different commands. Manual blackout is a cap, not a scene that can be overwritten by a later additive burst. A staff lease expires or releases back to the *current* automatic plan, not the old cue from before the override. Re-entry may require a dark catch-up or crossfade.

For exclusive manual aim, capture pose/velocity and suppress automatic aim output while still evaluating the auto plan in the background locally. On release, compute a feasible transition from actual pose to current auto trajectory. This is synchronous runtime evaluation, not an offline task promise.

## Rarity and perceived contrast

Budget rare accents by event identity and musical importance. Examples: a maximum one `supernova` scene per four-minute synthetic demo, no adjacent large confetti bursts, and a minimum visual-rest interval before a finale. These are artistic policy examples, not fixed universal numbers. A later drop need not be brighter than an earlier one; it may shift the primary family, geometry or covered zones. The compiler emits a per-track effect ledger explaining why each rare effect was selected or withheld.


---

# Moving-head geometry, trajectories and mechanical limits

## Optical direction and inverse aim

In mount-local coordinates, neutral optical direction is −Z. Define positive pan toward +X and positive tilt upward:

\[
d(p,t)=(\sin p\cos t,\;\sin t,\;-\cos p\cos t).
\]

For world target `P`, fixture position `L` and mount rotation `R`, use `d_local=normalize(Rᵀ(P−L))`. Inverse solutions are

\[
p=atan2(d_x,-d_z),\quad t=atan2(d_y,\sqrt{d_x^2+d_z^2}),
\]

and `(p+π, π−t)` plus valid `2π` wraps. Enumerate only branches inside mechanical ranges, minimize travel/continuity cost, and preserve pan near vertical singularities. The reference solves nearest-pose branch selection. A production compiler selects a **continuous branch path** over the whole trajectory; independently choosing the nearest branch at each sample can create flips.

If the target equals the fixture position, direction is undefined. Reject it. If every branch is outside limits, return `unreachable`, not a clamped pose that deceptively points somewhere else. A fallback may intentionally choose an alternative target and record the substitution.

## Cardinality-independent target patterns

Let fixture/slot coordinate `u∈[0,1)`, beat phase `ψ=2π(b−b0)/P`, zone center `c`, horizontal basis `e1,e2`, radii `a,b_r`, and shape phase `φ=2πu`. Apply a focus height `h` separately. Every target pattern maps a normalized domain to a world point and is independent of the number of bound fixtures.

| Generator | Target or joint definition | Variation and edge cases |
|---|---|---|
| Orbit / ellipse | `c+a cos(ψ+φ)e1+b_r sin(ψ+φ)e2+h up` | Uniform angle or equal arclength slots; period in beats, validate in seconds. |
| Figure eight | `c+a sin(ψ+φ)e1+b_r sin(2ψ+2φ)e2` | Two lobes; offset center avoids fixture singularity. |
| Traveling wave | `c+a(2u−1)e1+b_r sin(ψ−2πκu)e2` | κ spatial cycles; sign controls propagation. |
| Fan | Slot bearing `α(u)=α0+(u−.5)spread`; target at radius `r` on focus surface. | N=1 uses u=.5; spread can breathe. |
| Mirror | Reflect base target about an authored plane. | A partner's mount transform still gets separate IK. |
| Converge/diverge | `P_i=(1−w)P_i,start+w P_common/slot,end` | Common focal point need not be on the floor. |
| Pendulum | `p_i=p0+A sin(ψ+φ_i)` with bounded tilt. | Smooth reversal; triangle waves need rounded corners. |
| Braided orbit | Orbit with alternating sign of ψ plus phase offsets. | Braiding is target choreography, not twisted physical beams. |
| Breathing crown | Orbit/fan with `r=r0+Δr(1−cos ψ)/2`. | Radius modulation derivative contributes to motor demand. |
| Ripple sweep | Common sweep evaluated at `b−delay(u)`. | Delay from path or graph distance. |
| Mechanical march | Discrete poses joined by constrained motion in dark or dim intervals. | A mathematical step is not a realizable motor trajectory. |
| Follow-the-leader | `P_i(t)=P_base(t−δ_i)` or beat-domain delay. | Defined outside cue by endpoint hold or prior segment. |
| Opposing pendulums | Opposed banks use `+sin ψ` and `−sin ψ`. | Pair count and bank size need not match. |
| Converging spiral | Orbit with smoothly shrinking radius. | Stop above a minimum safe geometric radius. |
| Tidal motion | Broad wave with slowly varying amplitude and phrase reversal. | Preserve phase through parameter changes. |
| Rotating polygon | Rotate K polygon vertices; distribute fixture groups to vertices. | K is formation size, not necessarily fixture count; duplicated targets deliberate. |
| Hold and reveal | Dark feasible joint trajectory then fixed pose/intensity reveal. | Reveal only when pose error is below configured tolerance. |
| Sparse drifting arcs | Sum of low-frequency, stateless smooth noise fields in target coordinates. | Filter/bound derivatives; do not integrate random walk. |

All trajectories require near/far distance, focus-surface, beam-length and virtual no-aim checks. Moving mounts add `L̇` and `Ṙ` to the required motion; a static-rig bound is invalid on a moving stage platform.

## Rest-to-rest quintic solver

Use `u=clip((t−t0)/T,0,1)` and

\[
s(u)=10u^3-15u^4+6u^5,\quad q=q_0+(q_1-q_0)s(u).
\]

Endpoint velocity and acceleration are zero. Exact derivative maxima on `[0,1]` are `max|s′|=15/8`, `max|s″|=10/√3`, `max|s‴|=60`. Therefore

\[
T\ge\max\left(\frac{15|\Delta q|}{8v_{max}},\sqrt{\frac{10|\Delta q|}{\sqrt3 a_{max}}},\sqrt[3]{\frac{60|\Delta q|}{j_{max}}}\right).
\]

Omit the jerk term only when the policy does not constrain jerk. For multiple axes take the maximum bound and use the common T so axes finish together. This duration is sufficient for **this profile**, not a globally minimum-time solution. The reference implements the exact profile and derivative bounds.

Without jerk constraints, a rest-to-rest acceleration-limited minimum-time scalar move is triangular when `d≤vmax²/amax`: `T=2√(d/amax)`. Otherwise it is trapezoidal: `T=d/vmax+vmax/amax`. Its acceleration changes abruptly, so the quintic may look better even when longer.

## Continuous-boundary transitions

A morph between two already-moving trajectories needs nonzero boundary velocity and often acceleration. Let `q(u)=Σ_{k=0}^5 a_k u^k`. Set `a0=q0`, `a1=v0T`, `a2=.5a0_acc T²`; solve the remaining three coefficients from end position, velocity and acceleration. Evaluate extrema using polynomial derivative roots; increase T until all limits and range constraints hold. Merely increasing T with fixed nonzero endpoint velocities can create overshoot, so also inspect path bounds and possibly use an intermediate stop/waypoint.

A constrained spline/QP or jerk-limited trajectory library is a production option. Its solver, tolerances, feasibility failure and deterministic compile environment must be pinned. This archive specifies the problem but does not claim to supply a complete general boundary-state optimizer.

## Periodic bounds and singularities

For scalar sinusoid `q=q0+A sin(2πt/T)`, maxima are `Aω`, `Aω²`, `Aω³`, so

`T≥max(2πA/vmax, 2π√(A/amax), 2π∛(A/jmax))`.

For an orbit target, angular beam speed scales roughly with target speed divided by distance, but that is **not a pan-axis speed bound near a vertical singularity**. A low beam-direction angular speed can still demand a large yaw change. Validate actual unwrapped joint trajectories and avoid singular crossings, or choose an equivalent branch deliberately.

Sampling alone can miss peaks. Production validation combines analytic derivative bounds where available with adaptive subdivision or interval bounds. A sampled preview is a diagnostic, not a mathematical proof of continuous constraint satisfaction. The reference tests the analytic quintic and sinusoid bounds; it does not certify arbitrary world-space curves.

## Intensity independence and exposure

Aim and intensity are separate functions. A paired-pulse look may hold aim. An orbit may remain steadily lit. A moving beam can be invisible during travel. Use pulse envelopes such as `I=I_base+(I_peak−I_base)sin²(πτ/width)` for `0≤τ<width`; otherwise base. An exponential decay pulse has an intentional jump at onset and needs global flash policy. Every light's true illumination, visible shaft and lens emissive material can have separate bounded gains so a distant beam remains legible without over-lighting the floor.

## Late binding and visual pose

Compiled pose is seekable. The adapter sets the current pose before enabling a newly bound renderer. If the game requires plausible visible mechanical catch-up, keep the beam dark and transition from the known pose. Stateful rate limiting is a recovery path, not the main deterministic evaluator. Expose requested target, solved pose, actual pose, residual angle and limit reason in diagnostics.


---

# Variable projector arrays and laser choreography

## Logical model

A laser fixture is a projector with `ray_count=K`, a mount transform, angular domain, per-ray intensity/color support and a rendering capability. K may be zero, one or any budgeted count; different projectors may have different K. The system does not assume two mirrored seven-ray units. Subchannel coordinate is `u_k=k/(K−1)` for K>1 and `u=.5` for K=1. Projector coordinate `v_j` comes from venue topology, not enumeration of currently loaded models.

A virtual laser ray is a straight line from a single emitter toward a direction or target. A tunnel is a bundle of rays arranged on a cone/target ring; it is not a physically curved beam or a guaranteed solid tunnel with a few emitters. Arbitrary projections/gobos or scan-traced artwork require additional renderer capabilities and are optional extensions.

## Angular field

Let normalized spread coordinate `x=2u−1`, beat phase `ψ=2π(b−b0)/P`, and base pan/tilt `(p0,t0)`. Each pattern returns `(p,t,I,colorRole)`. Direction follows the same optical convention as moving heads. Angular spread, intensity mask and color are independent fields. Clamp only normalized artistic parameters; a forbidden ray direction is disabled/replaced, not silently redirected into a different formation.

| Pattern | Field construction | Main parameters |
|---|---|---|
| Fan | `p=p0+A x`, `t=t0`; opening modulates A. | spread, opening curve, ray density |
| Cross / scissors | Opposed projector banks use `p=p0+sign(v)A sinψ+B x`. | bank sign, spread, period |
| Alternate | Geometry held; group intensity on when `floor(b/step) mod G=group`. | group count, gate width |
| Scan | `p=p0+A sin(ψ+φ_group)+B x`. | scan amplitude/phase, supporting static group |
| Stabs / rhythmic gate | Fixed or slow geometry, pulses on selected onset/beat events. | event mask, attack/decay, cluster cap |
| Chase | Moving active window around ray/group coordinate. | path order, width, period, wrap |
| Curtain | Nearly parallel or coplanar rays with slow common translation. | small spread, planar tilt, drift |
| Counter-sweep | Projector groups use opposite temporal signs. | direction groups, relative period |
| Tunnel | Target ring `P=c+r(cosα e1+sinα e2)`, ray=`normalize(P−L_j)`. | radius, ring plane, α phase, range |
| Lattice | Two or more planes/fans with deliberately different slopes/phases. | crossing angle, angular spacing |
| Pendulum | Common eased/sinusoidal sweep, long period. | amplitude, period, reversal softness |
| Wavefront | `p=p0+B x+A sin(ψ−κx−φ_projector)`. | spatial wavelength, propagation speed |
| Heartbeat | Two finite pulses at offsets 0 and δ, then a longer rest. | doublet spacing, width, group-safe schedule |
| Progressive stack | Visible when `u≤progress(b)`, with softened edge. | growth curve, start/end density |
| Collapse/bloom | `A=A_start+(A_end−A_start)s(progress)`. | width endpoints, reveal phase |
| Negative space | Sparse mask of stable spatial representatives; remaining rays dark. | count cap, center/edge preference |
| Call-response | One projector/zone window active, another answers later. | phrase windows, response delay |
| Frozen geometry | Pose evaluated at an anchor time; only I/color evolve. | frozen anchor, pulse role |
| Fragmented chase | Keyed permutation of small groups, quantized to allowed events. | seed, rhythm mask, sparsity |

A “triangular” motion waveform has velocity jumps at reversals. Use rounded corners or sinusoidal easing when the renderer represents a physical mechanism. A virtual shader-only scan may allow different motion semantics, but still needs visual comfort constraints.

## Independent projector roles

Relationships include identical, mirrored, inverted, counterphase and independent. Mirroring reflects world geometry about a declared plane; it is not always `yaw=-yaw`, because mounts may be rotated. One projector can hold a curtain while others answer kicks. Roles scale to many projectors by zone/bank phase, with a cap on simultaneous dominant formations.

A global active share is applied to stable coherent bundles. For a 64-projector stadium, using all rays at 40% each is not necessarily acceptable. Apply both per-projector and aggregate beam-count/coverage budgets. Select representative groups spatially so degradation retains a curtain or fan instead of random holes.

## Endpoints and occlusion

Ray `r(s)=L+s d`, `0≤s≤Rmax`. End at the nearest permitted scene hit or maximum length. The reference provides slab-based ray/AABB intersection. An engine adapter uses the game's raycasting with filters for fixture geometry, characters and intended occluders. A projector inside an occluder needs a deliberate origin/exit policy. Cached endpoints can update less often than intensity, with invalidation on direction change or moving occluders.

For virtual composition, angular halfspaces or forbidden focus volumes can restrict aim. These are art/gameplay constraints, not evidence that the system is suitable for physical audience laser exposure. A sweep between allowed endpoints may cross a forbidden volume; validate the trajectory, not just endpoints.

## Appearance versus illumination

Roblox Beam is a visible segment/curve renderer with width, transparency and other appearance controls [S08](docs/22-sources-and-evidence.md#s08). A visible shaft and a real light that illuminates surfaces are different components. Use straight beams for laser realism unless the chosen preset deliberately calls for a stylized effect. Haze-derived opacity is an artistic mapping. Do not assume a ParticleEmitter physically scatters a Beam or that a bright beam lights surrounding geometry.

A simple beam appearance proxy is `alpha=clip(gain×I×(1−exp(−κρL)),0,alpha_max)`. Distance thinning, bloom and exposure modify perception, so the same configured gain is not a calibrated luminance. Limit screen coverage and saturated red flashes through the final compositor and capture tests.


---

# Halo, pixel, screen and architectural lighting

## Generalize rings into sampled fields

A halo is a 1D closed path of emitters. An LED fascia is an open path or cylinder. A wall is a 2D surface. A stadium facade is a graph of panels. Treat all as domains sampled by a scalar/color field `F(coordinate,time)`; do not create a separate planner for each physical strip.

A panel fixture may contain many cells, and its renderer can draw a texture/mesh field instead of one light Instance per pixel. The semantic output is the field, not an engine-object count. The manifest retains logical coordinates even when a lower-quality renderer merges cells.

For a ring `u∈[0,1)`, circular distance is `d_c(u,v)=min(|u−v| mod1,1−(|u−v| mod1))`. A smooth lobe is `G=exp(−d_c(u,φ)²/(2σ²))`. Two rings can use separate radius coordinates and opposite phases. A surface wave uses `sin(2π(k_u u+k_v v−b/P))`; graph ripple uses distance from a source.

## Existing and expanded vocabulary

| Pattern | Field recipe |
|---|---|
| Chase | Moving narrow lobe or rectangular window with softened edges. |
| Counter | Sum/max of counter-rotating lobes with bounded combined brightness. |
| Spiral | Ring index/height shifts phase continuously, `φ=b/P+κr`. |
| Comet | Bright head and asymmetric exponential trail along path. |
| Ripple | Radial/graph-distance wave envelope centered on an event. |
| Scanner | Ping-pong phase with smooth reversal. |
| Barfill | Monotone threshold along open path, edge softened over one or more cells. |
| Halves/quarters | Region masks, optionally rotating only on musical boundaries. |
| Alternate | Even/odd logical banks, not current visible child indices. |
| Rings | Entire ring envelopes with inter-ring delay or hierarchy. |
| Sparkle | Sparse keyed cell-time impulses; no frame-random flicker. |
| Strobe | Whole/partial mask with centrally budgeted pulse times. |
| Lunar drift | One broad low-contrast lobe over a long period. |
| Counter-rotation | Ring-dependent sign of phase, shared section anchor. |
| Breathing halo | Uniform envelope `I0+A(1−cosψ)/2`. |
| Radial ripple | Corona/inner/outer domains sample a single expanding radius. |
| Clockwork | Quantized phase steps followed by short controlled interpolation. |
| Broken orbit | Moving lobe multiplied by a static or slowly evolving gap mask. |
| Phase lock | Phase derives from the primary formation, e.g. fan angle or orbit phase. |
| Falling embers | Spatially staggered decay impulses or analytic particles if supported. |
| Concentric impact | Event envelope across all rings with inward/outward delays. |
| Eclipse | Low ambient plus one small illuminated region; deliberate negative space. |
| Aurora | Sum of broad slowly drifting lobes, normalized to preserve brightness cap. |
| Hold/release | Freeze phase at anchor, resume with continuity correction. |

## Color handling

A palette is a venue constraint with named roles: base, accent A/B, impact white and ambient. ECLIPSE's approved colors belong in its adapter/profile, not portable core defaults. Another game can define a different palette. Mood modifies role balance, contrast and movement; it cannot escape a locked palette without a permitted profile change.

For interpolating RGB colors, decode display-referred sRGB to linear light, blend, then encode for the target adapter. Alternatively use a documented perceptual space with gamut mapping; it is a distinct policy, not interchangeable with linear-light mixing. For scalar intensity, `I_out=I_max g^γ` is an optional artistic response curve, with γ calibrated per renderer. Never call it physical luminance without measurement.

## Role hierarchy and exposure

Architectural lights usually support spatial orientation and mood while primary beams/lasers carry attention. Let ambient fields evolve over phrases, not every percussion transient. VIP floor/booth/facade accents may use slower subdivisions, or a call-response window. Required gameplay visibility, navigation UI and accessibility overlays are outside the show's blackout authority.

LED wall content can expose semantic parameters to an independently owned renderer: energy, palette roles, scene, beat phase and impact envelope. Video textures and authored media must be versioned; arbitrary user-supplied shader/code expressions are not allowed. A future media module can synchronize clip time to the same transport, including pauses and seeks.

## Stadium mapping

Use the same low-resolution logical field for distant panels, then sample more densely nearby. A phase-preserving proxy can reduce 64 cells to 8 without changing the whole ring's direction or tempo. Avoid recalculating u from the subset that survived culling. Graph or panel-coordinate aliases need an authored orientation so adjacent panels do not rotate/mirror textures inconsistently.


---

# Atmosphere, jets, confetti and virtual sparks

## Separate persistent field from transient plume

Haze is persistent concentration/visibility state. Fog blasts and CO₂-like jets are transient emitters. Confetti and spark fountains are particle families. None should be represented by a single “energy→particle rate” rule. Haze may rise during a quiet breakdown specifically to reveal sparse beams; a loud section may use less haze for contrast and performance.

Roblox ParticleEmitter emission rate affects future particles, while emitted particles have lifetimes and appearance properties [S09](docs/22-sources-and-evidence.md#s09). The portable model therefore distinguishes source rate from visible residual state. Global atmosphere rendering is adapter/world-level policy; a reusable local venue must not overwrite a whole game's Lighting/Atmosphere to create one room's fog.

## Single-zone density

An art-directed concentration satisfies

\[
\dot\rho=s(t)-\lambda\rho.
\]

For constant source over interval Δ:

\[
\rho(t+\Delta)=\rho(t)e^{-\lambda\Delta}+\frac{s}{\lambda}(1-e^{-\lambda\Delta}),
\]

and `rho+source×Δ` when λ=0. This analytic update composes exactly across intervals and supports seeking. To reach desired density `rho*` after Δ, solve

\[
s=\lambda\frac{\rho^* - \rho_0e^{-\lambda\Delta}}{1-e^{-\lambda\Delta}},
\]

then clamp to `[0,sourceCap]` and recompute the achievable density. A negative solution means desired clearing requires time/greater loss, not negative fog emission. `preparation_source` implements this bounded feed-forward calculation.

## Interconnected zones

Let concentration vector ρ, volumes V, losses λ and symmetric nonnegative conductance `g_ij`. Exchange mass, not raw density:

\[
V_i\dot\rho_i=V_i s_i-V_i\lambda_i\rho_i+\sum_jg_{ij}(\rho_j-\rho_i).
\]

With no sources/losses, total mass `Σ V_i ρ_i` is conserved. A backward-Euler update solves `(I−ΔA)ρ_next=ρ+Δs`. For this nonnegative mixing system the M-matrix structure supports nonnegative results; the dense reference is intended only for small zone graphs. Use sparse factorization/cached operators for larger graphs. Backward Euler is stable but numerically diffusive and first-order accurate; it is not an exact fluid simulation.

A real-time PDE with advection/diffusion is optional and unnecessary for the first release. If introduced, state units, grid, CFL/implicit scheme, boundary conditions and checkpoints. Do not choose a voxel simulation merely because the venue is large.

## Spatial density field and rendering

Use a low-order field `rho(x,t)=Σ_z w_z(x)rho_z(t)+Σ_l patch_l(x,t)`, with nonnegative partition-of-unity weights where zones overlap. Drifting patches use stateless analytic noise/trajectories or checkpointed state. Avoid doubling density where two zone volumes overlap unintentionally.

Beer–Lambert transmittance is `T=exp(−∫κ rho ds)`. `1−T` is a useful *artistic* visibility proxy, not full camera-dependent scattering. Real appearance includes view direction, light phase function, shadows and multiple scattering; the proposal deliberately uses cheaper approximations. Map density to emitter rate, patch opacity and beam visibility through calibrated adapter curves. Do not independently raise all three without an aggregate contrast/overdraw budget.

## Atmospheric presets

| Preset | Parameters and dynamics |
|---|---|
| Clear | Low target rho, source off/low; residual decays naturally. |
| Veil | Moderate stable target rho, uniform field, low drift. |
| Velvet | Broad low-frequency patches, low contrast, long response time. |
| Billow | Higher patch drift/amplitude without necessarily increasing average rho. |
| Silhouette | Spatial weights favor back/side zones behind focal performers. |
| Moon mist | Low-level local mist, palette-approved tint, low source. |
| Pressure | Feed-forward preparation for target density at a known future reveal. |
| Pulse clouds | Sparse event-driven plumes; independent of baseline haze. |
| Impact plume | Selected jet/plume burst at an eligible impact, with cooldown. |
| Residual | Stop extra sources; leave density/particles to decay. |
| Fade out | Smooth source reduction and deliberate return to baseline. |

Expose density multiplier, pit/zone bias, diffusion/falloff width, drift speed, mist share, accent strength, burst strength and transition seconds. Validate each against the renderer's tested range. A multiplier is relative to a venue calibration, not a universal particles-per-second setting. Smooth emission, not arbitrary deletion of active particles.

## Event scheduling and particle mathematics

An event identifies family, emitter/group IDs, start time, duration, intensity, seed, lifetime, replay/late policy, quality cost and cooldown key. Each nozzle can be independently scheduled for left-right, mirrored, radial or converging sequences. A group burst remains one coherent event even if quality mode reduces particle count.

For gravity/acceleration a and linear drag k:

\[
v(t)=a/k+(v_0-a/k)e^{-kt},\quad
p(t)=p_0+(a/k)t+(v_0-a/k)(1-e^{-kt})/k.
\]

For k=0 use `p=p0+v0t+.5at²`. These analytic trajectories support age-based reconstruction of illustrative jets/confetti/sparks. Engine-native particles may not reproduce identical seeds/poses; semantic timing, not pixel identity, is the guarantee. Only reconstruct particles younger than their finite lifetime and within a bounded budget; never replay an unlimited old burst log.

Confetti may add angular spin `θ=θ0+ωt` and a bounded flutter field. Virtual spark fountains use emissive particles and ballistic trajectories with appearance decay. These are game effects only; there is no interface to real combustion or stage hardware. Per-nozzle count, velocity distribution, source duration and lifespan are bounded configuration, not instructions for physical effects.

## Scarcity, pause and interruption

Use per-family, per-zone and per-song budgets. Jets can have short visual cooldowns; confetti and large fountains use longer rarity intervals. The operator can arm a peak but cannot exceed hard rendering/accessibility limits. A seek skips transient bursts by default. A blackout caps light/shaft visibility while residual haze may remain; turning every particle off instantaneously is a separate emergency local visual-suppression setting.

Pause behavior must be explicit: a theatrical freeze can stop analytic particles; natural residual mode can let them decay in a separate visual clock. Choose one per event/preset. The default reference is song-time evaluation; a production adapter documents any engine-particle discrepancy.


---

# Composition, authority, budgets and constraint enforcement

![Resolution pipeline](diagrams/05-evaluation-and-constraints.svg)

## Channel-level ownership

A fixture exposes channels such as aim, intensity, color role, beam width, shaft opacity, emission and event trigger. Each channel has one final owner in the adapter. Multiple artistic layers generate *intent*, not writes. Aim has one winning trajectory or an explicitly compiled transition; arbitrary vector summation can produce a zero vector or unexpected aim. Color/intensity blending policies are separately declared.

Scalar layers may `replace`, `multiply`, `add` or impose `cap`. Sort valid artistic layers by priority and stable ID. Caps accumulate by minimum and are applied after composition. Thus a blackout cap of zero survives a later additive accent. Local accessibility limits and mechanical/resource limits always remain active. A staff lease cannot set `IgnoreAccessibility=true`.

## Authority precedence

Hard venue limits and local accessibility define the feasible set. Inside it: emergency show blackout → exclusive authorized staff lease → additive authorized cue → context/event policy → automatic scene → baseline. A lease is scoped by venue/zone/family/channel, has an owner, issued/effective/expiry times and release transition. Overlapping equal-priority leases are rejected or deterministically resolved, never dependent on network arrival at different clients.

## Visual budget versus technical budget

Visual budgets constrain concurrent dominance, coverage, brightness contrast, number of independent motion fields, and rarity. Technical budgets constrain true lights, shadows, beam segments, particle rate/live count, raycasts, geometry writes and CPU work. A scene can be under the technical budget and still look incoherent. Keep both budgets explicit.

Let candidate bundle `i` have utility `u_i`, costs `c_ij` and inclusion `x_i∈{0,1}`:

\[
\max\sum_i u_i x_i\quad\text{subject to}\quad\sum_i c_{ij}x_i\le B_j.
\]

This multidimensional knapsack is not generally solved optimally by utility/cost sorting. The reference uses a deterministic greedy heuristic, preserving bundles such as mirror pairs or whole laser sectors. Offline planning can use exact optimization for small cases; runtime uses bounded heuristics. Document which is used.

Quality levels can be mutually exclusive alternatives for a bundle (full→proxy→off), so enforce `Σ_level x_i,level≤1`. The reference allocator models one level per candidate; a production tier allocator additionally enforces this exclusivity. Never accidentally render both full and proxy representations.

## Utility and hysteresis

Local rendering utility combines scene-role priority, screen-space importance, visibility, distance, age since representation change and whether the bundle is needed to preserve symmetry. View-dependent choices are allowed to differ by client. Group membership and choreography phase are not.

Reallocate at a bounded rate, with hysteresis. Promote only when benefit exceeds a threshold; demote promptly under hard resource pressure. Fade representation changes where possible. Temporal dithering of fixtures can become visible flashing, so “alternate which fixtures exist every frame” is not an acceptable quality strategy.

## Aggregate flash scheduling

A single cap per fixture does not bound the combined scene. Several lamps alternating can create many bright changes per second, and moving a bright beam across the camera can flash even with constant intensity. Central scheduling clusters intended impacts, chooses a permitted beat subdivision and suppresses excess accents. The reference counts cluster starts in rolling windows but **is not a complete screen-space flash evaluator**.

Reduced-flash mode removes strobe-like intensity modulation and high-contrast rapidly moving crossings where practical. Capture-based validation evaluates the final image including bloom, HDR, saturated red and camera viewpoint. W3C's threshold guidance considers flash rate, area and luminance/color criteria [S10](docs/22-sources-and-evidence.md#s10); a numeric “≤3 per fixture” claim is insufficient. See the separate accessibility specification.

## Graceful degradation order

Preserve the music clock, primary formation and stable ambient orientation first. Reduce shadows/true lights, secondary layers, ray counts, particle density and distant model detail before changing the primary choreography. Maintain whole symmetry bundles when feasible. If performance remains unacceptable, use a coherent low-motion low-flash scene or proxy representation. Do not lower quality by desynchronizing client clocks.

## Constraint intersections and fallback

Capability, geometry, motion, visual budget, permissions, accessibility and technical budget all apply. A proposed value carries rejection codes: unsupported channel, unreachable target, inadequate transition lead, palette violation, flash policy, lease conflict, resource budget, missing asset, stale revision or out-of-domain analysis.

Fallbacks form an explicit acyclic graph: e.g. braided orbit→orbit→pendulum→hold fan→ambient static→off. Validate that every required family has a terminal safe fallback. Unknown errors choose the venue baseline or off for the affected family; they do not run arbitrary last-known values indefinitely without a watchdog.


---

# Scene presets, profiles and parameter contract

All values below are proposed initial calibration, not measurements or universal artistic rules. `examples/presets.json` is the machine-readable counterpart. Motion periods are musical beats; durations are default preferences, not permission to cross structural boundaries. A fixture count is never hardcoded into a preset.

## Common parameter meanings

Intensity values are fractions of a fixture-specific calibrated maximum, not lumens. Active share is a ceiling *after* coherent grouping and aggregate budgets. Density multiplier scales venue-calibrated haze; it does not specify absolute particles. Period is distinct from pulse interval. A hold-fan can have a nominal geometry period while its brightness pulses on a separate beat/onset mask.

| Parameter | Domain | Evaluation / constraint |
|---|---|---|
| fluidity | 0–1 | Smoothness preference, not an override of motor caps. |
| symmetry | 0–1 | Preference for authored/geometric partners; odd leftovers allowed. |
| spread | 0–1 | Maps to a reachable zone-specific extent. |
| contrast | 0–1 | Changes ambient floor versus accents under screen-level policy. |
| rhythmic emphasis | 0–1 | Weights beat/onset envelopes, not every transient must flash. |
| motion complexity | 0–1 | Budget for simultaneous distinct fields. |
| visual density | 0–1 | Budget preference, not an unbounded fixture percentage. |
| anticipation | seconds / beats | Lead-in request; feasibility solver determines actual required time. |
| variation | 0–1 | Phrase-level candidate variation with a stored seed. |
| spectacle reserve | 0–1 | Penalizes early consumption of scarce effects. |

## Intensity envelope vocabulary

`steady` is constant over a cue, with entry/exit fades. `breathing` is a low-frequency raised cosine. `soft_pulse` adds bounded beat modulation above a nonzero floor. `paired_pulse` alternates stable matched groups. `alternating` uses spatial banks. `event_pulse` uses approved event masks. `rising`/`falling` are monotone phrase envelopes. `impact` is a brief high-contrast event subject to aggregate suppression. None of these modifies the underlying beat map.

For paired-pulse, set an independent pulse period (typically 1 beat), width (e.g. 0.22 beat) and peak/floor. At 150 BPM the beat is 0.4 seconds; this is a timing example, not a declaration that the resulting whole-screen effect is safe. If the combined cluster schedule exceeds policy, choose a slower subdivision without changing BPM.

## Complete scene catalogue

### REST

Steady fallback, without a dramatic event.

Feature center: energy 0.08, fluidity 0.9, tension 0.05. Preferred profiles: ambient. Primary: architecture; secondary: lasers; ambient: architecture.

Heads use **hold**, grouping `all`, geometry period 64 beats, `steady` illumination with floor 0.12 and peak 0.2. Active share is at most 0.25 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **negative_space**, `identical` projector relationship, period 64 beats and active-share ceiling 0. Architecture uses `breathing_halo` at intensity 0.15 and period 64 beats. Atmosphere uses `clear`, multiplier 0.5 and response target 8 seconds.

Preferred entry is `crossfade`, exit `crossfade`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `terminal baseline/off`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### NOCTURNE

Sparse mysterious introduction or vocal break.

Feature center: energy 0.18, fluidity 0.95, tension 0.25. Preferred profiles: ambient, cinematic. Primary: architecture; secondary: lasers; ambient: architecture.

Heads use **drifting_arcs**, grouping `distributed`, geometry period 64 beats, `steady` illumination with floor 0.1 and peak 0.25. Active share is at most 0.4 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **negative_space**, `independent` projector relationship, period 64 beats and active-share ceiling 0.08. Architecture uses `lunar_drift` at intensity 0.22 and period 64 beats. Atmosphere uses `velvet`, multiplier 0.8 and response target 12 seconds.

Preferred entry is `crossfade`, exit `morph`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `rest`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### ORBIT

Flowing coordinated orbits with staggered phase.

Feature center: energy 0.4, fluidity 0.95, tension 0.2. Preferred profiles: melodic, ambient. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **orbit**, grouping `distributed`, geometry period 32 beats, `breathing` illumination with floor 0.3 and peak 0.5. Active share is at most 0.75 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **curtain**, `counterphase` projector relationship, period 32 beats and active-share ceiling 0.25. Architecture uses `counter_rotation` at intensity 0.4 and period 32 beats. Atmosphere uses `veil`, multiplier 0.95 and response target 8 seconds.

Preferred entry is `morph`, exit `morph`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `nocturne`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### TIDAL

Broad overlapping waves and gradual expansion.

Feature center: energy 0.5, fluidity 0.9, tension 0.3. Preferred profiles: melodic, progressive. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **tidal**, grouping `spatial_banks`, geometry period 32 beats, `breathing` illumination with floor 0.35 and peak 0.6. Active share is at most 0.8 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **pendulum**, `counterphase` projector relationship, period 32 beats and active-share ceiling 0.3. Architecture uses `aurora` at intensity 0.45 and period 32 beats. Atmosphere uses `velvet`, multiplier 1.0 and response target 10 seconds.

Preferred entry is `morph`, exit `collapse`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `orbit`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### HYPNOSIS

Stable repetitive geometry with gradual evolution.

Feature center: energy 0.55, fluidity 0.65, tension 0.45. Preferred profiles: hypnotic. Primary: lasers; secondary: heads; ambient: architecture.

Heads use **pendulum**, grouping `spatial_banks`, geometry period 16 beats, `soft_pulse` illumination with floor 0.3 and peak 0.55. Active share is at most 0.6 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **counter_sweep**, `counterphase` projector relationship, period 16 beats and active-share ceiling 0.35. Architecture uses `counter_rotation` at intensity 0.4 and period 16 beats. Atmosphere uses `veil`, multiplier 0.95 and response target 8 seconds.

Preferred entry is `morph`, exit `crossfade`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `orbit`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### MACHINE

Angular organized pairs and crossing arrays.

Feature center: energy 0.78, fluidity 0.25, tension 0.6. Preferred profiles: industrial, hardstyle. Primary: lasers; secondary: heads; ambient: architecture.

Heads use **mechanical_march**, grouping `mirror_pairs`, geometry period 8 beats, `alternating` illumination with floor 0.12 and peak 0.75. Active share is at most 0.6 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **lattice**, `inverted` projector relationship, period 8 beats and active-share ceiling 0.45. Architecture uses `clockwork` at intensity 0.55 and period 8 beats. Atmosphere uses `veil`, multiplier 1 and response target 6 seconds.

Preferred entry is `dark_travel`, exit `freeze`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `hypnosis`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### HAMMER

Kick-driven pairs hold a decisive fan.

Feature center: energy 0.9, fluidity 0.12, tension 0.4. Preferred profiles: hardstyle, industrial. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **hold_fan**, grouping `mirror_pairs`, geometry period 8 beats, `paired_pulse` illumination with floor 0.12 and peak 0.95. Active share is at most 0.5 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **scissors**, `counterphase` projector relationship, period 8 beats and active-share ceiling 0.4. Architecture uses `alternate` at intensity 0.6 and period 8 beats. Atmosphere uses `veil`, multiplier 1 and response target 6 seconds.

Preferred entry is `dark_travel`, exit `morph`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `machine`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### FRACTURE

Sparse deterministic syncopated response.

Feature center: energy 0.8, fluidity 0.3, tension 0.6. Preferred profiles: breakbeat. Primary: lasers; secondary: heads; ambient: architecture.

Heads use **hold_fan**, grouping `neighbor_groups`, geometry period 8 beats, `event_pulse` illumination with floor 0.1 and peak 0.8. Active share is at most 0.5 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **fragmented_chase**, `independent` projector relationship, period 8 beats and active-share ceiling 0.35. Architecture uses `broken_orbit` at intensity 0.5 and period 8 beats. Atmosphere uses `pulse_clouds`, multiplier 0.95 and response target 7 seconds.

Preferred entry is `crossfade`, exit `crossfade`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `machine`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### CONVERGENCE

Tighten geometry and prepare a future release.

Feature center: energy 0.65, fluidity 0.45, tension 0.95. Preferred profiles: progressive, hardstyle, cinematic. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **converging_spiral**, grouping `distributed`, geometry period 16 beats, `rising` illumination with floor 0.2 and peak 0.75. Active share is at most 0.7 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **progressive_stack**, `mirrored` projector relationship, period 16 beats and active-share ceiling 0.5. Architecture uses `barfill` at intensity 0.65 and period 16 beats. Atmosphere uses `pressure`, multiplier 1.15 and response target 10 seconds.

Preferred entry is `collapse`, exit `dark_travel`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `tidal`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### VOID

Negative space and optional invisible repositioning.

Feature center: energy 0.08, fluidity 0.7, tension 0.95. Preferred profiles: cinematic, hardstyle. Primary: architecture; secondary: lasers; ambient: architecture.

Heads use **hold**, grouping `all`, geometry period 16 beats, `steady` illumination with floor 0 and peak 0.06. Active share is at most 0.1 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **negative_space**, `identical` projector relationship, period 16 beats and active-share ceiling 0.05. Architecture uses `eclipse` at intensity 0.08 and period 16 beats. Atmosphere uses `residual`, multiplier 1 and response target 12 seconds.

Preferred entry is `layer_removal`, exit `blackout_reveal`, nominal duration 8 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `rest`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### BLOOM

Expansive melodic release and smooth wide formations.

Feature center: energy 0.92, fluidity 0.85, tension 0.15. Preferred profiles: progressive, melodic. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **breathing_crown**, grouping `radial_sectors`, geometry period 16 beats, `soft_pulse` illumination with floor 0.65 and peak 0.95. Active share is at most 0.9 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **collapse_bloom**, `mirrored` projector relationship, period 16 beats and active-share ceiling 0.6. Architecture uses `radial_ripple` at intensity 0.8 and period 16 beats. Atmosphere uses `veil`, multiplier 1.1 and response target 8 seconds.

Preferred entry is `expansion`, exit `morph`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `tidal`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### IGNITION

Short impact reveal, then hand off to a sustained scene.

Feature center: energy 0.98, fluidity 0.35, tension 0.1. Preferred profiles: hardstyle, industrial, progressive. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **hold_fan**, grouping `all`, geometry period 4 beats, `impact` illumination with floor 0.3 and peak 1. Active share is at most 1 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **fan**, `mirrored` projector relationship, period 4 beats and active-share ceiling 0.65. Architecture uses `concentric_impact` at intensity 0.9 and period 4 beats. Atmosphere uses `impact_plume`, multiplier 1.1 and response target 6 seconds.

Preferred entry is `blackout_reveal`, exit `crossfade`, nominal duration 4 beats. Rare allocation: False. Jets: `selected_peak`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `bloom`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### SUPERNOVA

Reserved venue-wide climax, not a default drop.

Feature center: energy 1, fluidity 0.5, tension 0.05. Preferred profiles: progressive, hardstyle, cinematic. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **radial_crown**, grouping `radial_sectors`, geometry period 4 beats, `impact` illumination with floor 0.65 and peak 1. Active share is at most 1 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **tunnel**, `mirrored` projector relationship, period 8 beats and active-share ceiling 0.75. Architecture uses `concentric_impact` at intensity 1 and period 4 beats. Atmosphere uses `impact_plume`, multiplier 1.15 and response target 8 seconds.

Preferred entry is `blackout_reveal`, exit `layer_removal`, nominal duration 8 beats. Rare allocation: True. Jets: `selected_peak`; confetti: `event_peak`; virtual sparks: `selected_peak`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `bloom`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### AFTERGLOW

Slow residual movement after a climax.

Feature center: energy 0.35, fluidity 0.95, tension 0.15. Preferred profiles: melodic, ambient. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **tidal**, grouping `distributed`, geometry period 32 beats, `steady` illumination with floor 0.25 and peak 0.45. Active share is at most 0.55 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **curtain**, `independent` projector relationship, period 32 beats and active-share ceiling 0.15. Architecture uses `falling_embers` at intensity 0.35 and period 32 beats. Atmosphere uses `residual`, multiplier 0.9 and response target 12 seconds.

Preferred entry is `morph`, exit `crossfade`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `nocturne`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### COUNTERPOINT

One dominant family answered by a restrained second.

Feature center: energy 0.65, fluidity 0.7, tension 0.45. Preferred profiles: melodic, hypnotic, breakbeat. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **orbit**, grouping `distributed`, geometry period 32 beats, `steady` illumination with floor 0.25 and peak 0.6. Active share is at most 0.65 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **rhythmic_gate**, `independent` projector relationship, period 8 beats and active-share ceiling 0.3. Architecture uses `phase_lock` at intensity 0.4 and period 32 beats. Atmosphere uses `veil`, multiplier 0.95 and response target 8 seconds.

Preferred entry is `crossfade`, exit `crossfade`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `hypnosis`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### FINALE

Structured closing reveal or progressive layer removal.

Feature center: energy 0.55, fluidity 0.8, tension 0.1. Preferred profiles: cinematic, progressive. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **breathing_crown**, grouping `radial_sectors`, geometry period 32 beats, `falling` illumination with floor 0.2 and peak 0.8. Active share is at most 0.75 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **progressive_stack**, `mirrored` projector relationship, period 32 beats and active-share ceiling 0.35. Architecture uses `hold_release` at intensity 0.5 and period 32 beats. Atmosphere uses `fade_out`, multiplier 0.7 and response target 14 seconds.

Preferred entry is `expansion`, exit `layer_removal`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `afterglow`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

## Profile preferences

| Profile | Preferred progression / geometry |
|---|---|
| Ambient | Nocturne → Orbit → Afterglow; long curves, restrained contrasts. |
| Melodic | Orbit/Tidal → Convergence → Bloom; flowing broad release. |
| Progressive | Long Tidal builds, Void, Bloom, deliberate Finale. |
| Hypnotic | Hypnosis and Counterpoint; stable repeated geometry with slow variation. |
| Industrial | Machine, Hammer, Void, Ignition; angular contrast and precise banks. |
| Hardstyle | Hammer with kick masks, Convergence and selected impact reveals. |
| Breakbeat | Fracture, Machine, Counterpoint; deterministic syncopated masks. |
| Cinematic | Nocturne, Tidal, Void, Finale; tension and spatial composition before tempo. |

Genre is a prior. A hardstyle breakdown can select Orbit, and a high-energy melodic drop need not select Hammer. Track-level profile and per-section character are independent.

## Context and operating configuration

Normal limits spectacle and may retain baseline visuals. Club permits gentle advanced motion without requiring a rave classification. Rave enables broader family coordination. Event expands the rare-event envelope but retains darkness, quiet scenes, accessibility and performance limits. The portable implementation does not overload Normal to mean reduced-motion or manual control; those are separate state/policy dimensions.

Calibration exposes one fixture/group and its reach envelope without automatic event bursts. Blackout is a show-output cap. Hold-pose captures a resolved pose; hold-scene continues current scene timing without reselection. Manual control is a scoped expiring lease. Auto resumes the currently valid score through a feasible transition.

## Parameter randomization

Variation may choose orbit direction, phase offset, left/right leader, approved accent, spatial spread inside a validated range or alternative compatible transition. It must not randomize unconstrained frequencies every frame. Randomized parameters are resolved per cue/group using a keyed function and stored or reproducibly evaluated. Statistical variety is subordinate to motor feasibility, group coherence and rare-event reserves.


---

# Networking, transport and session authority

## Do not stream fixture frames

The server owns permission, transport anchors, plan identity, context and scoped control leases. Clients own cosmetic evaluation and rendering. Publish compact immutable plans ahead of playback or distribute bounded plan revisions. Ordinary runtime network cost is driven by snapshots/commands, not fixture count times framerate.

For comparison, 4,096 fixtures × 30 updates/s × 24 payload bytes is about **2.95 MB/s per receiving client**, before message/protocol overhead, if individual poses/intensities are sent. A design that needs that stream for cosmetic effects is the wrong default. Compact anchor/lease messages scale much more favorably; plan distribution still has a real cold-load cost.

## Messages

| Message | Authority | Semantics |
|---|---|---|
| BundleOffer | Server | IDs, hashes, schema/compiler versions, byte size and preload deadline. |
| BundleReady | Client | Readiness report only, not authority to start a different show. |
| SessionSnapshot | Server | Epoch, revision, anchors, track/plan/manifest, context and active leases. |
| ControlRequest | Authorized client | Requested operation with command ID and expected revision. |
| ControlAccepted/Rejected | Server | Effective boundary/revision or a stable reason code. |
| SessionDelta | Server | Sequenced change to transport/policy/lease. |
| ResyncRequest | Client | Last known revision/hash; bounded rate. |
| HealthReport | Client | Aggregated timing/quality counters; not trusted for permissions. |

Reliable control channels carry accepted commands and snapshots. High-rate cosmetic telemetry can be lossy or sampled. Do not use unreliable messages as the only record of a blackout or seek. Transport is a state machine, not an unordered list of RemoteEvents that each client interprets differently.

## Snapshot races and ordering

Subscribe first, buffer deltas, request a snapshot, verify its revision, apply only newer buffered revisions in order, then enter live evaluation. Duplicate command/event messages are idempotent. Missing revisions trigger resnapshot rather than guessing. Use stable command IDs for retries. A retransmitted `arm_climax` cannot consume two rarity tokens.

A snapshot is atomic in meaning: its anchor, paused flag, plan hash and epoch must agree. Several independently replicated attributes can temporarily represent mixed revisions. An adapter may carry a versioned serialized snapshot or a commit revision that is accepted only when all fields are present and consistent.

## Timeline operations

Start preloads content and schedules a future authoritative anchor. Pause publishes the exact held song time. Resume reanchors that time to a future/current server timestamp. Seek increments epoch and marks discontinuity. Playback-rate change preserves position and publishes a new segment. Loop increments epoch at wrap. Track end either enters an outro/baseline or switches to an already preloaded next plan.

A reconnect or late join never starts the song from zero merely because an audio asset finished loading late. It joins the current transport subject to readiness and explicit fallback. If audio cannot load, suppress confusing beat-critical effects or show a calm baseline; do not pretend a silent client hears the intended show.

## Audio versus visual agreement

Network-synchronized start is not sample-perfect audible synchronization across all devices. Device buffers, load delays and resampling need measured correction. Use mixer scheduling where available and a transport-to-mixer mapping, then track residual error. Keep the musical timeline invariant and adjust the local clock/representation, not the analysis data. Test with prerecorded calibration events and camera/audio capture when available.

## Multiple servers and stadium instances

A normal game server is the session authority for its players. Cross-server synchronized concerts need an additional authenticated event schedule, show/track version agreement and robust wall-clock mapping. That is an optional coordinator, not required for a reusable local stadium package. Do not make every client depend on an external service every frame. A server can operate with cached plans during coordinator outages under a defined policy.

## Dynamic topology and edits

Publish a complete new manifest/plan revision, not individual fixture moves that arrive in arbitrary order. The change has an effective boundary and transition. Until ready, clients retain the prior revision or a safe baseline. Local streaming is never broadcast as a topology edit. A destroyed game object can be marked unavailable by the host adapter, but role reallocation happens at a deliberate boundary rather than an unbounded cascade.

## Security

Validate the type, size, finite range, allowed operation, venue scope, ownership, expected revision and rate of every control request on the server. Limit uploaded bundles, decompression size, recursion, number of fixtures/events and allowed generator names. Plans cannot contain source code. Client-provided timestamps cannot authorize backdated events or bypass cooldowns. Roblox's server-boundary guidance emphasizes server validation of client requests [S11](docs/22-sources-and-evidence.md#s11).

Audit high-impact commands with actor, reason, accepted payload, revision and result. Local accessibility is not a command permission and should remain available without staff approval. An attacker modifying their own cosmetic renderer must not affect server gameplay, other players' settings or authoritative show state.


---

# Performance architecture and stadium-scale deployment

![Scaling](diagrams/07-stadium-scaling.svg)

## Scale along several axes

Track logical devices N, laser subrays R, pixel samples P, atmosphere zones Z, active particles A, visible render bundles V and simultaneously relevant scenes C. “Number of lights” alone is not a useful capacity metric. A logical head can be represented by emissive geometry without a shadow-casting light. A pixel panel can have thousands of logical cells sampled by one renderer. A projector can have many logical rays but only a coherent subset rendered.

The synthetic stadium manifest contains 4,096 devices: 2,048 moving heads, 64 projectors, 512 strobes, 128 haze emitters, 64 jets, 1,024 pixel panels and 256 fixed lights. Laser ray counts vary; pixel panels have 64 cells each. **This is a schema and algorithm scale fixture, not evidence that all devices can render at full quality at 60 FPS in Roblox.**

## Complexity budget

| Work | Expected complexity | Frequency |
|---|---|---|
| Manifest validation / ID index | O(N+R+P) for explicit samples | Import/load |
| Spatial sorting / index build | O(N log N) typical | Manifest change |
| Global all-pairs matrix | O(N²) memory | Avoid at stadium scale |
| Bounded cluster assignment | O(Σ n_cluster² m_cluster) | Bind/major formation change |
| Beat/cue random lookup | O(log B), O(log C) | Seek; cursors during playback |
| Shared pattern evaluation | O(active field count) | Evaluation tick |
| Per-visible fixture sample | O(V) | Quality-dependent rate |
| Pixel field proxy | O(rendered samples), not logical P | Render evaluation |
| Atmosphere dense reference | O(Z³) | Small offline/reference graphs only |
| Atmosphere production | Sparse/factorized graph solve | Fixed low rate / checkpoints |
| Occlusion raycasts | O(budgeted queries) | Independent lower rate |
| Network control | O(accepted changes+snapshots) | Not proportional to FPS×N |

Cache shared sin/cos and curve samples where mathematically valid; don't trade clarity for micro-optimization before profiling. Store hot numeric arrays in structure-of-arrays style where useful. Preallocate transient output buffers. Avoid per-frame hierarchy scans, allocation of Instances, table rebuilding or parsing of JSON.

## Multi-rate evaluation

A starting policy: transport resolution per frame; shared continuous fields 30–60 Hz; nearby pose presentation every render frame; distant pose update 5–15 Hz with interpolation; quality allocation 2–5 Hz; background density 5–10 Hz or analytic sampling; endpoint raycasts within a separate fixed budget. These are design starting points to profile, not measured settings.

Important impacts and intensity envelopes evaluate at the actual presentation timestamp even if geometry updates more slowly. A low-rate controller must not miss a narrow pulse entirely. Compute event-aware envelopes or integrate pulse exposure into the presentation interval when appropriate. Lowering update rate should not change the apparent musical tempo.

## Culling and representation

Frustum cull fixtures, but retain beams whose segment/bounds intersect the view even if their source is outside it. A source-only visibility test can wrongly hide a stadium beam crossing the camera. Evaluate approximate beam bounding volumes and zone relevance. Cache results with invalidation for large camera/target changes.

Quality levels: full mesh/shaft/selected real light, simplified shaft with no shadow, distant emissive/proxy field, or disabled secondary output. Use whole coherent groups where possible. Do not stream out or downgrade musical state. The renderer registry can contain unavailable handles without altering the logical manifest.

Shadow cost, transparency overdraw, bloom and particles often dominate before mathematical sinusoids do. Benchmark the full rendered scene, not just head-angle calculations. Roblox recommends profiling and moving nonessential visual effects to clients [S12](docs/22-sources-and-evidence.md#s12). Streaming dynamically loads/unloads Workspace content, requiring scripts to tolerate missing instances [S13](docs/22-sources-and-evidence.md#s13).

## Initial quality policies

The supplied low/balanced/high JSON files are **illustrative budget examples**, not platform limits. Each specifies true-light count, shadowed-light count, rendered beam segments, particle rate, raycasts/s and pose writes/s. Do not enable the high policy by device name alone; use profiling and runtime pressure signals. Quality shifts use hysteresis, minimum dwell and coherent fades.

A server does not need to simulate every head's cosmetic pan. For gameplay collision or physical interactions, retain server-authored mounts/geometry as needed, with the cosmetic mechanism decoupled. A giant club can keep architectural structures on the server while representing most effects client-side.

## Performance acceptance process

Define target devices and scenes before claiming capacity. Record CPU frame-time percentiles, GPU time where available, draw/transparent workload, memory, Lua allocation/GC, network bandwidth, active lights/shadows, beam segments, particle live count and timing error. Test a worst-case camera position inside the beams, not only a flattering distant view.

Proposed acceptance: on each agreed target device, the show stays inside an explicitly assigned CPU/GPU/memory budget while audio/visual sync remains within the chosen tolerance and semantic scene identity matches. Those budgets are project inputs. A “16.7 ms total frame” target for 60 FPS leaves only a fraction for this subsystem; it is not a 16.7 ms show budget.

## Runtime pressure and failure behavior

If budget is exceeded, lower shadow/real-light count, reduce secondary beams/particles, merge distant pixel fields and reduce distant pose rates. Preserve primary rhythm and group phase. If an adapter cannot keep up, enter a coherent low-intensity scene instead of accumulating stale work. Hard-cap queue size; discard obsolete cosmetic updates rather than replaying them late.

The bundled Python timing experiment measures reference math only on the present container. It is useful for identifying algorithmic scaling, not predicting Roblox framerate or GPU limits. See `validation/` for its scope and results.


---

# Operator controls, authoring and diagnostics

![Authority](diagrams/08-operator-authority.svg)

## Operator controls

Keep a small, understandable surface: creative profile, show intensity, hold scene, hold pose, next compatible look, arm climax, resume auto and show blackout. Preserve ECLIPSE's direct blackout-drop, strobe-burst, laser-sweep, fog-blast and confetti actions through typed compatible leases. Add per-zone targeting for a stadium, with a visible scope preview.

Intensity is a policy vector: active-family allowance, coverage, complexity, peak/floor contrast and rare budget. It is not a uniform brightness multiplier. “Arm climax” selects the next eligible annotated event within a timeout; it does not fire immediately on the next random loud transient. “Next look” switches at a defined musical boundary after feasibility preparation. Immediate commands may choose only transitions feasible immediately.

The UI displays current track position, beat/bar/phrase, active scene/profile, pending scene, selected scope, active lease owner/expiry, analysis quality, reduced-capability warnings and budget pressure. A button that cannot be honored shows why before submission when possible, but server validation remains authoritative.

## Authoring workflow

1. Import/validate venue geometry and IDs, assign zones/focus surfaces/palette, inspect mechanical ranges and logical topology.
2. Import/analyze a track, align it to the actual game asset, review beats/sections/mood confidence and apply overlays.
3. Compile the portable show score, inspect scene timeline and scarcity ledger, then bind to the venue.
4. Review formation reachability, transition durations, incompatible/missing fixture reports and screen-composition previews.
5. Run automated validation and target-engine performance/accessibility captures, approve and publish immutable versions.

A timeline editor should allow scrubbing arbitrary timestamps and selecting a fixture to inspect target, pose, channel owner, intensity components and rejection reason. Overlay the next transition path and show whether there is enough lead time. The same tool must inspect a small rig and a stadium without requiring thousands of manual timeline tracks.

## Test modes

Calibration runs a single fixture or coherent group through known poses at low intensity. Pattern audition evaluates a generator on a synthetic rig. Full-show preview respects transport, budgets and constraints. A/B comparison freezes the same timestamp and camera for two preset versions. Network simulation introduces delay/reordering/stalls, while streaming simulation toggles renderer availability without touching logical IDs.

A synthetic song is useful for validating exact boundaries, but it does not establish mood accuracy. Evaluate real tracks across hardstyle, melodic, ambient, syncopated, variable-tempo and non-4/4 material with human review before marketing broad musical understanding.

## Observability contract

Every compiled cue includes a decision record: eligible candidates, selected scene, confidence, dominant scoring terms, transition choice, resource reservations, fallback decisions and source versions. Runtime logs include epoch/revision, clock error, adapter availability, requested/rendered bundle counts, command acceptance and suppressed events.

Counters are aggregated, bounded and sampled. Do not log every ray every frame. A diagnostic ring buffer can retain a few seconds of selected fixture samples on demand. A reproducible bug report includes bundle hashes, transport/control log, client policy tier, fixture IDs, timestamp, camera transform and expected/actual result.

## Assets and licensing

Self-contained planning does not mean redistributing licensed music, third-party weights, fonts or a whole game repository. This archive contains synthetic music features and original reference code, with short source evidence excerpts. A production team must review asset and model licenses before use, retain attribution, and protect credentials. No cloud access is required to read the included plan or run the core solver tests.

## Publishing and rollback

Publish validated bundle bytes with digest and an explicit promotion record. Keep a last-known-good version. A rollout flag can select legacy, shadow-evaluation, one-family new adapter or full new adapter. Rollback changes ownership atomically; both old and new scripts must never continue writing the same channel after the switch. Retain logs for the rejected revision and report degradation rather than silently masking it.


---

# Accessibility and player comfort

## Scope and limits

Virtual lasers and sparks avoid the physical equipment issues of a real show, but flashing, moving contrast, camera shake and visual obstruction remain player-comfort concerns. This document defines product behavior and tests, not a medical guarantee or formal certification.

W3C's flash guidance is a useful reference, including aggregate visual area and general/red-flash conditions [S10](docs/22-sources-and-evidence.md#s10). It is written for web content and does not become a complete game assessment merely by copying a “three flashes per second” constant. The final rendered image, camera, bloom, display behavior and exposure matter.

## Player controls

Provide separate persistent settings for reduced flashes, reduced moving effects, camera shake off, lower haze/obscuration and lower visual intensity. A single reduced-motion toggle can map to a conservative combined mode for compatibility, but expose independent controls when practical. Defaults and prompts should not require a player to first endure an intense show before finding the setting.

Reduced flashes replace short high-contrast pulses with steady/slow envelopes, disable strobes and reduce rapid red/white alternation. Reduced moving effects hold or slow broad formations and reduce high-contrast beam crossings. Camera shake off completely disables that consumer, not merely reduces it. Lower haze changes local presentation without changing other players' logical show.

Settings apply immediately before rendering and cannot be overridden by staff, event mode or imported presets. They persist per player through venue changes. A local “suppress show visuals” action is a separate last-resort option; gameplay navigation and UI remain usable.

## Scheduling guards

Plan a shared impact-cluster stream rather than independent per-fixture flash schedules. Suppress excess onsets in a rolling window, cap contrast and avoid forcing saturated red flashes. A very brief pulse is still a flash; making it shorter is not a general safety solution. Simultaneous groups form one timed impact but may cover more of the view, so counting clusters is not sufficient either.

The reference `flash_schedule` tests timing only. Its documentation explicitly excludes luminance, red flash, area and moving-pattern analysis. Do not label its output “WCAG compliant.” Per-fixture rate, room-wide event rate and screen-space measured flashing are three different metrics.

## Capture validation

Record representative and adversarial cameras: inside a fan, close to a lens, looking through intersecting lasers, directly facing the LED wall, high stadium overview, sudden camera turns, first-person, third-person and photo mode. Include bloom/exposure/HDR configurations that will ship. Evaluate loops across clip boundaries and mode transitions, not only stable cue interiors.

Use a suitable final-image flash-analysis tool or qualified review for formal accessibility claims. Store capture conditions and findings. This archive does not bundle or implement that validator. The acceptance plan requires it before making such claims.

## Avoid secondary hazards to playability

Preserve enough visibility for navigation and interaction, especially during show blackout or high haze. Do not alter global camera/Lighting settings without a scoped host contract. UI and critical gameplay signals should not depend on music color or flash interpretation. NPC/dance behavior continues when visuals are reduced. Audio volume/muting is independent from semantic transport so a muted client does not lose all functionality, but the adapter may choose calmer visually beat-critical behavior when the player requests it.


---

# Engine adapters and ECLIPSE migration

![Packages](diagrams/09-package-boundaries.svg)
![Migration](diagrams/10-migration.svg)

## Engine adapter contract

`register(manifest,bindingConfig)` resolves stable logical IDs to optional renderer handles. `updateAvailability` reflects streaming without changing IDs. `applyFrame(RenderPlan)` is the sole property writer. `emit(EventRenderRequest)` handles permitted finite effects. `dispose()` disconnects signals and returns pooled objects. `getCapabilities()` declares supported representations. Transport/audio and renderer adapters are separate so the music provider can change independently of lights.

The core returns numeric pose/intensity/color-role/field data. It never receives raw engine Instances. Mount offsets and axis sign conventions are calibrated by the adapter and checked with forward/inverse golden tests. A game without movable model geometry can still render an aim-dependent beam, but must declare the missing mechanical representation.

## Roblox first implementation

Use stable fixture IDs and registration tags to discover available objects; maintain a complete data manifest separately. Resolve streamed handles lazily and disconnect on removal. Roblox streaming can remove content from a client, so unconditional WaitForChild chains across an entire stadium are inappropriate [S13](docs/22-sources-and-evidence.md#s13).

Moving-head output can apply anchored cosmetic transforms from known neutral pivots, using batched updates where the host supports them. A SpotLight or other light illuminates surfaces; a Beam/mesh visual represents the shaft [S08](docs/22-sources-and-evidence.md#s08). True light/shadow count is separately budgeted. Laser endpoint raycasts have independent rate and filters. Particle emitters use pooled objects and bounded emit counts [S09](docs/22-sources-and-evidence.md#s09). Do not set global Lighting/Atmosphere for every local venue.

Use a high-level authoritative transport snapshot and local audio binding. Audio readiness, pause/resume and scheduling are adapter responsibilities [S02,S06]. The core's beat grid remains the source for dance/NPC timing. Live AudioAnalyzer data is a fallback or local diagnostic, not a replacement for a known precomputed score [S01](docs/22-sources-and-evidence.md#s01).

The delivered Luau contracts and hash function are integration sketches with golden vectors. They have not been executed in Roblox Studio or type-checked with this game's pinned toolchain in this environment. Python solver tests do not establish Roblox adapter correctness.

## Verified baseline evidence

The source archive was re-inspected for this proposal. `evidence/source-excerpts.md` contains exact file/line snippets and hashes. Important facts:

* `RaveBus.luau` defines a single same-client table written by RaveRig and read by ClubRig, with per-head aim/levels and several global movement/opening values.
* `RaveMoments.luau` already describes circle/fan/eight special moments, dark prepositioning, and bounded movement.
* `Kit.luau` sets ordinary `Cones.Aim=false` and `Mirror=false`; these are established current preferences, not accidental missing code.
* `RaveClock.luau` can count fast tempo at half-time to enforce flash rate. The portable design deliberately separates musical time from flash policy.
* `RaveLasers.beam` mirrors even-indexed units. This is a parity rule in the implementation, not proof that the whole module only accepts exactly two projectors. A new adapter should replace compulsory parity behavior with explicit projector relationships.
* The rave test header states its script mock has no moving heads because their CFrame math is not mocked. Additional math tests elsewhere do not erase that integration-test gap.

These are static source observations. No live place behavior, visual quality or original Luau gate results were verified here. Previous conversational summaries are not treated as independent evidence.

## Incremental migration

| Stage | Existing integration | New behavior | Rollback boundary |
|---|---|---|---|
| Characterize | ClubRig/RaveRig and current music unchanged | Source inventory and captured golden cases | No output change |
| Manifest importer | Export existing IDs, geometry, Kit limits and palette | Portable logical index | Importer only |
| Shadow evaluator | New core reads transport but never writes | Target/scene diagnostics | Disable shadow |
| Head pilot | Existing ClubRig retains actual model movement ownership | New intent through explicit bus/adapter | Return bus ownership |
| Family migration | Laser/halo/atmosphere controllers migrate separately | One final writer per migrated channel | Per-family atomic flag |
| Shared musical time | Consumers read canonical beat/downbeat timeline | DJ/dancers stop inheriting lighting half-time | Versioned compatibility clock |
| Extracted package | ECLIPSE-specific import and staff bindings stay outside core | Second game/stadium adapter | Preserve old version |

Initially extend the bus rather than adding another script that rotates the same parts. Longer-term, extract the motor/renderer into a generic adapter with ECLIPSE-specific binding configuration. This reconciles two goals: avoid a risky rewrite now, but do not ship ClubRig and its venue assumptions as the portable product forever.

## Mapping current modules to proposed roles

| Current source area | Portable destination |
|---|---|
| ClubCues / cue maps / tempo attributes | Legacy analysis importer and fallback score source |
| RaveClock / DanceTempo / ClubLifeMusic | Canonical clock service plus compatibility views |
| ConePlaces | Venue topology importer or general grouping compiler |
| RaveCones / RaveLasers | Reference behaviors translated into parameterized generators |
| RaveMoments | General target generators, with strengthened joint-level validation |
| RaveBus / ClubRig hook | Interim single-writer bridge, later renderer adapter |
| HaloShow / RaveDj | Pixel/architectural field adapters and role bindings |
| RaveHaze / ClubBlasts | Persistent field and transient-event adapters |
| ClubLights / ClubLightsRules | Authorized scoped operator-command adapter |
| MusicSync / Transport | Audio/transport provider behind portable snapshots |
| ClubShake / dances / DJs / NPCs | Independent semantic subscribers with local policy |

Preserve the project's no-unapproved-palette-change rule and code-quality gates. Do not delete/rename served Rojo files as part of extraction without the project's explicit procedure. This artifact makes no source edits and does not bypass any original gate. The game's source is not bundled wholesale.

## Other engines

Unity, Unreal or a custom engine would implement the same IDs, mount transforms, transport and output capabilities, using their own light/particle/proxy systems. Handedness, unit scale, quaternion convention, time APIs and color pipeline belong in adapter tests. The current artifact does not contain production adapters for those engines and does not assume their rendering capacities match Roblox.


---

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

Separate compile time, CPU evaluator cost and rendered performance. For the reference benchmark, record environment, input sizes, repetitions, median/observed maximum and exact work; estimate tail percentiles only with sufficient samples. For Roblox, use its profiling tools [S12](docs/22-sources-and-evidence.md#s12), capture worst-case camera/particle/light loads, and test degraded tiers. Do not extrapolate Python ns/fixture into a Roblox FPS claim. Store baselines only after running the real adapter; never populate them with invented values.

## Release gates

Schema/semantic validation → mathematical unit/property tests → deterministic golden traces → adapter integration tests → original game's type/code-quality gates → target-device visual/performance captures → accessibility review → controlled rollout. Each gate has evidence, not a checkbox assertion. A failed gate blocks the relevant feature or selects a documented restricted fallback. No gate baseline is silently raised to accept new debt.

## Included execution results

See `../validation/solver-tests.txt`, `schema-validation.json`, `benchmark.json` and `artifact-audit.json` once generated. These reports describe only work actually run during artifact creation. `../STATUS.md` lists what was not run.


---

# Implementation roadmap, decisions and handoff

## Phase 0: establish the contract

Owner: platform/core engineer with venue engineer review. Deliver stable IDs, coordinate/units contract, capability schema, timing/epoch semantics, authority model and versioning. Import ECLIPSE without changing visuals. Build empty/solo/odd/irregular synthetic rigs. Exit: schema validation, no duplicate IDs, verified mount transforms and baseline rollback flag. No mood model is needed yet.

## Phase 1: portable mathematical vertical slice

Implement the core clock, scene evaluation, moving-head target fields, fixed banks and laser fan on hand-authored cues. Wire one final renderer owner. Demonstrate Hammer-like paired intensity, Orbit-like flowing aim and a feasible dark transition. Exit: seek/join/pause/stream tests and cross-language math vectors. Keep all other fixture families on baseline ownership.

## Phase 2: actual music data

Integrate authorized audio analysis, source identity, alignment and correction overlays. Start with beats, sections and energy; add mood only after confidence/validation workflows exist. Exit: actual asset cue residuals reviewed, variable-tempo and silence fallbacks pass, uncertainty represented honestly.

## Phase 3: full show direction

Compile portable ShowScore, capability-aware role binding, bounded assignment and transition plans. Add the full scene/profile catalogue, history, scarcity and deterministic variation. Exit: same score binds coherently to club/arena/stadium configurations; no frame-time scene reselection; all fallback chains terminate.

## Phase 4: architecture and atmosphere

Add halo/pixel fields, independent projector relationships, persistent density and scheduled transient effects. Preserve staff controls through scoped leases. NPC/DJ/dance/camera subscribers consume shared musical semantics. Exit: no conflicts between automatic and manual ownership, particles bounded, pause/seek policies verified.

## Phase 5: real scale and portability

Build the first second-game adapter and a target-device stadium test place. Implement coarse/distant proxies, culling, multi-rate evaluation and measured tier budgets. Exit: actual performance evidence, captures and no topology drift under streaming. Do not treat the synthetic 4,096-device JSON as completion of this phase.

## Phase 6: advanced authoring and optional features

Add arbitrary focus surfaces, dynamic mounts, more general boundary-value trajectory solving, cross-server scheduled concerts, live/no-lookahead analysis and additional media/particle capabilities only where demanded. Exit criteria are feature-specific; each must preserve core invariants. A live model must not quietly bypass versioned scene authority.

## Work breakdown and dependency order

Contracts/time precede pattern expansion. Mount calibration precedes motor validation. Correct continuous state precedes one-shot reconstruction. Group semantics precede rendering reduction. Known track features precede autonomous scene scoring. Target-device profiling precedes stadium capacity claims. Accessibility policy precedes aggressive presets. Extraction follows a working compatibility bridge, not the other way around.

Parallel implementation is possible after contracts stabilize: music pipeline, venue importer, mathematical core and renderer adapters can be separate workstreams with common golden fixtures. An integration owner reviews schema changes and scene/operator semantics. The handoff includes explicit acceptance evidence rather than a list of completed filenames.

## Major risks and mitigations

| Risk | Consequence | Mitigation |
|---|---|---|
| Source audio unavailable/mismatched | False mood or mistimed drops | Authorized exact edit, limited-feature fallback, calibration gate. |
| Stateful motor history hidden in renderer | Clients disagree after seek/join | Analytic/baked pose, explicit recovery state. |
| Global assignment at stadium size | Long stalls or memory spikes | Topology mapping, bounded clusters, offline caching. |
| Too many transparent beams/particles | GPU failure despite cheap math | Measured budgets, proxies, coherent quality bundles. |
| Competing legacy/new writers | Flicker, pose fighting, difficult rollback | Channel ownership bridge and atomic feature flags. |
| Misleading mood certainty | Inappropriate visuals | Confidence masks, neutral fallback, human overlays. |
| Unbounded preset growth | Hard-to-maintain combinations | Composable generators, typed parameter contracts, validated registry. |
| Per-fixture flash cap mistaken for safety | Harmful combined screen effect | Aggregate scheduling, reduced modes and final-image review. |
| Live venue edits perturb IDs | Phase/assignment jumps | Stable manifest revisions and boundary rebind. |
| Overbuilt distributed architecture | Unnecessary complexity | Monorepo/compiler + local evaluator before services. |

## Immediate build boundary

The first production increment is a complete portable core for **one known fixture adapter**, not every advanced effect at once: stable manifest, shared clock, simple scene binding, orbit, paired pulses, valid transitions, seeking and reduced modes. Laser/pixel/haze generators can follow once the same identity/time/ownership contract is proven. The archive's wider design prevents dead ends without making all extensions mandatory to start.


---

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


---

# Coverage and traceability

This matrix connects the discussion to the delivered artifact. “Specified” is not a claim that production code already exists. All unimplemented integration work remains visible in [STATUS](STATUS.md) and the implementation roadmap. Document numbers below refer to the [root index](README.md).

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


---

# Sources, evidence and attribution

External material was checked on 2026-11-02. These sources support specific API/algorithm statements, not a claim that the proposed complete system already exists. Equations, architecture, presets, schemas and reference examples are proposed design unless explicitly identified as a standard algorithm. No external paper/model/engine is bundled or required to read this archive.

<a id="s01"></a>
## S01 — Roblox AudioAnalyzer

Official API: https://create.roblox.com/docs/reference/engine/classes/AudioAnalyzer

Supports discussion of live RMS/peak/spectrum measurement and its configuration. It does not provide the proposed semantic mood/structure pipeline by itself.

<a id="s02"></a>
## S02 — Roblox AudioPlayer and audio mixer

Official APIs: https://create.roblox.com/docs/reference/engine/classes/AudioPlayer and https://create.roblox.com/docs/reference/engine/classes/SoundService

Supports audio readiness/playback and documented waveform/scheduled-action interfaces. Exact target-engine behavior must be tested; audio mixer time is not assumed identical to a shared server timestamp. Source integration uses documented current APIs, not invented method names from earlier discussion.

<a id="s03"></a>
## S03 — librosa beat tracking

Pinned documentation reference: https://librosa.org/doc/0.11.0/generated/librosa.beat.beat_track.html

Supports beat-tracking availability and dynamic-programming approach. This documentation version is a stable reference, not a claim that it is the newest release or that it solves meter/phrase interpretation automatically.

<a id="s04"></a>
## S04 — librosa recurrence matrices

https://librosa.org/doc/0.11.0/generated/librosa.segment.recurrence_matrix.html

Supports recurrence/self-similarity features used in structural analysis. The proposed semantic section and drop interpretation remains a separate design/model task.

<a id="s05"></a>
## S05 — Essentia model catalogue

https://essentia.upf.edu/models.html

Supports availability of mood and arousal/valence model families and model-specific output conventions. Models may have distinct licenses and calibration requirements; no model weights are distributed here. Model choice, exact weights and preprocessing remain deployment decisions.

<a id="s06"></a>
## S06 — Roblox shared server clock

https://create.roblox.com/docs/reference/engine/classes/Workspace

Documents GetServerTimeNow as a client's approximation of server time, useful for synchronization. It is not a guarantee of sample-perfect audible synchronization or identical raster output.

<a id="s07"></a>
## S07 — Linear assignment

https://docs.scipy.org/doc/scipy/reference/generated/scipy.optimize.linear_sum_assignment.html

Documents rectangular linear sum assignment and the distinction between that objective and more complex coupled costs. SciPy's implementation is a modified Jonker–Volgenant method; the archive's small standard-library implementation uses a Hungarian-style potential/augmenting-path algorithm. They are not claimed to be identical code or implementation.

<a id="s08"></a>
## S08 — Roblox Beam

https://create.roblox.com/docs/reference/engine/classes/Beam

Supports visible shaft/segment appearance controls. The proposed renderer's photometric behavior, haze interaction and performance still require calibration; a visible Beam is not automatically an environmental light.

<a id="s09"></a>
## S09 — Roblox particles and atmosphere

https://create.roblox.com/docs/reference/engine/classes/ParticleEmitter

https://create.roblox.com/docs/reference/engine/classes/Atmosphere

Supports particle emission/lifetime and appearance distinction. The local density graph and analytical particle formulas in this artifact are proposed approximations, not an assertion that Roblox exposes a fluid simulator or deterministic native particle playback.

<a id="s10"></a>
## S10 — W3C flash guidance

https://www.w3.org/WAI/WCAG22/Understanding/three-flashes-or-below-threshold.html

Supports aggregate flash/area/luminance/color considerations and the warning that a per-fixture rate cap is not a complete assessment. This plan does not claim formal game accessibility certification or medical safety.

<a id="s11"></a>
## S11 — Roblox client/server security

https://create.roblox.com/docs/scripting/security/client-server-boundary

Supports server-side validation of client-originated operations. The specific lease/command protocol is proposed architecture.

<a id="s12"></a>
## S12 — Roblox performance and profiling

https://create.roblox.com/docs/performance-optimization/improve

https://create.roblox.com/docs/performance-optimization/microprofiler/use-microprofiler

Supports profiling and appropriate client-side visual work. No device capacity or stadium frame-rate result is inferred from these pages.

<a id="s13"></a>
## S13 — Roblox instance streaming

https://create.roblox.com/docs/workspace/streaming

Supports handling runtime content availability. Stable logical fixture identity and manifest separation are proposed solutions to that integration concern.

## Repository evidence

See [source excerpts](evidence/source-excerpts.md) and [source index](evidence/source-index.json). These contain exact paths/lines and SHA-256 identities for targeted source observations. The original `CLAUDE.md` directs readers toward `docs/HANDOFF.md`, the architecture map, strict APIs, single ownership and unchanged quality gates. The design preserves those boundaries without copying the whole project.

## Research boundaries

No external diagrams or images were copied. Diagram sources are original Graphviz files. No MP3 was analyzed for this deliverable; the music example is explicitly synthetic. No production mood classifier, full-audio ingestion toolchain or Roblox Studio integration was run. Source URLs are included for inspection, but all core proposal content, synthetic fixtures, diagrams and reference solvers are available locally.


---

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


---

# Worked examples and multi-track operation

## 1. How far ahead must a head prepare?

Suppose a head must travel 120 degrees with limits 180 degrees/s, 360 degrees/s² and 1,440 degrees/s³. The same ratios apply after converting every quantity to radians. The rest-to-rest quintic bounds are:

- Velocity: `(15/8) × 120 / 180 = 1.250000 s`.
- Acceleration: `sqrt((10/sqrt(3)) × 120 / 360) = 1.387264 s`.
- Jerk: `cuberoot(60 × 120 / 1440) = 1.709976 s`.

The reference therefore returns **1.709976 seconds**. At 150 BPM, each beat is 0.4 seconds, so this move needs 4.2749 beats before adding settle/reveal margin. A four-beat preparation is too short; five beats would fit this mathematical profile before other constraints. At 120 BPM, four beats provide two seconds. The compiler uses the actual beat-time map, not an assumption that the same beat count always permits the same motor move.

This is a single-axis rest-to-rest example. For pan and tilt use the larger duration; for already-moving endpoints use the more general boundary-state transition, not this calculation unchanged.

## 2. An odd rig should not break pair choreography

Seven moving heads arranged with three compatible opposing pairs and one central head can execute six-head paired pulses while the center remains a steady ambient accent. A different irregular arrangement may have only two feasible pairs and three singles. The compiler records that result and chooses an allowed fallback; it does not manufacture a partner by assigning one fixture to two incompatible roles.

Unpaired optional slots get a declared cost in linear assignment. Set that cost in the same normalized units as travel and aesthetic penalties. “Unassigned” is a valid outcome, not a failed array index. If a preset requires three pairs but only two exist, fall back, reduce its required group count under a declared degradation policy, or reject the cue. Do not silently claim the original formation was achieved.

## 3. A stadium has device and subelement counts

The bundled stadium has 4,096 devices: 2,048 moving heads, 64 projectors, 512 strobes, 128 haze devices, 64 virtual jets, 1,024 pixel panels and 256 fixed lights. The 64 projectors have 2,032 logical rays in total. The panels contain 65,536 logical cells. A compiler must account for those subelements, not advertise 4,096 as the entire rendering workload.

A role such as “perimeter wave” binds to a ring coordinate, not a loop over camera-visible Instances. A low-detail client might represent a whole ring sector with a proxy while a powerful client resolves individual fixtures. Both sample the same field `F(u,t)`. The proxy must preserve its phase and average energy instead of becoming a different random show.

## 4. Haze preparation is limited by the achievable source

For `rho' = s - lambda*rho` with constant source and nonzero decay, `rho(T)=rho0*exp(-lambda*T)+s/lambda*(1-exp(-lambda*T))`. Rearranging gives the source required to reach a target in T. A maximum emitter source can make the requested target infeasible; the solver reports/clamps to achievable density, and the planner can begin earlier or reduce the requested look.

“Void” sets new emission lower but does not reset existing density to zero. Lower light intensity can make retained haze less visible without pretending the room instantly clears. Local particles and abstract density are calibrated appearances, not a real smoke simulation.

## 5. Two songs during a DJ transition

A reusable stadium system needs explicit policy for B2B handovers, crossfades and overlapping audio. A single beat phase is generally not well-defined when two tracks have different BPMs. Extend the transport with two independently calibrated track anchors and a crossfade envelope `a(t)`; do not overwrite the old clock with the incoming track before the audio actually changes.

For uncorrelated equal-loudness tracks, equal-power amplitude gains are `gA=cos(pi*a/2)` and `gB=sin(pi*a/2)`. These are proposed mix gains, not a guarantee of equal perceived loudness or a claim about how the host's mixer works. Energy-like features can blend by normalized squared gains. Signed mood descriptors can blend only when each estimate has adequate confidence. Confidence does not automatically rise just because two low-confidence estimates agree.

Choose a **rhythmic authority** explicitly: outgoing until a handover downbeat, incoming after it. Continuous ambience, haze and architecture may crossfade. Moving-head trajectories must transition with their own feasible boundary states. Event-driven climaxes have one owner at a time: a drop on the incoming track must not fire full jets while an outgoing peak is already consuming the same rarity/cooldown budget.

A beat-matched transition can expose a shared beat clock only when the playback-rate/time-warp relationship has been established and remains within acceptable calibration error. Playback-rate changes also change motor derivatives in seconds; revalidate or use a constrained fallback. Two unrelated simultaneously audible stages require two show sessions or explicit zone ownership, not one global scalar mood.

The v1 example transport schema intentionally models one active track. A production mixed-track extension needs a new version with source transport arrays, mix envelopes, authority-switch events, zone scopes and overlap budgets. Unknown fields must not be slipped into the current strict schema. Acceptance tests cover two unequal tempos, a paused incoming track, aborted transition, late join during overlap, and duplicated handover messages.

## 6. Physical distance versus artistic wave delay

A stadium wave may be intentionally delayed by location: `phase = b(t) - d(x)/v_b`, where `d` is path distance and `v_b` is meters per beat. This is a choreographic choice, not a claim to reproduce acoustic propagation. Distributed game sound emitters, attenuation and engine audio delays belong to the audio adapter. Any actual distance-based sound-delay feature needs a clear listener-relative policy; otherwise one globally timed light wave cannot align perfectly with different audible arrival times at every seat.

This distinction matters for giant venues: spatially expansive spectacle can be beat-aware without pretending every visual accent is acoustically simultaneous for all listeners.
