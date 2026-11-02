# Musical time, determinism and recovery

## Clock hierarchy

Use separate clocks for server authority, local audio mixer, audible playback position, canonical song position, beat coordinate and visual evaluation. They are related, not interchangeable. Roblox GetServerTimeNow provides an approximate shared server clock [S06](22-sources-and-evidence.md#s06); mixer-time scheduling is an audio scheduling coordinate, not automatically that same clock [S02](22-sources-and-evidence.md#s02). An adapter estimates their relationship and measures residual drift.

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

![Recovery](../diagrams/06-time-and-recovery.svg)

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
