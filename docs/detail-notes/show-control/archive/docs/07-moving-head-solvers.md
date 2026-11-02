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
