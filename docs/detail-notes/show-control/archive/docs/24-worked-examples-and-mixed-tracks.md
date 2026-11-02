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
